-- Alerts: what needs you right now. One catalogue; the Alerts box, the target warning (an icon by the
-- crosshair) and the combat warning (a big word) each pick their lines from it, for every role apart.

local L = LibFury
local Roles, Hud = L.Roles, L.Roles.Pieces
local FR, N, S = L.Fight, Roles.Now, Roles.Skills

local TICK = 200
local KEEP_MS = 150              -- what was found is used again this long: three boxes can ask for it
local DROP_MS, DROP_MIN = 3000, 6000   -- "about to drop" from 3 seconds left; effects under 6 seconds are left out
local OFF_MS = 30000             -- an effect that ran out is named this long
local HEAVY_MAX = 10000          -- longer "casts" are channels and the like, not a hit coming
local CLEANSE_MS = 600           -- between two looks at the effects on your group
local LEVEL_COLOR = { bad = "BAD", warn = "WARN", info = "BLUE", note = "VIOLET", good = "GOLD" }

local function Say(id, ...) return string.format(GetString(id), ...) end
local function Seconds(ms) return Say(SI_LIBFURY_SECONDS_SHORT, tostring(zo_round(math.max(ms, 0) / 100) / 10)) end
local function Fighting() return IsUnitInCombat("player") end

-- The living group: fn(tag, you) for each member in heal range; also how many are out of it, and the dead.
local function EachNear(fn)
    local away, dead = 0, {}
    for _, tag in ipairs(FR.GroupTags()) do
        local you = tag == "player" or AreUnitsEqual(tag, "player")
        local here = DoesUnitExist(tag) and IsUnitOnline(tag)
        local fallen = here and IsUnitDead(tag)
        if fallen and not you then
            dead[#dead + 1] = tag
        elseif here and not fallen and (you or IsUnitInGroupSupportRange(tag)) then
            fn(tag, you)
        elseif here and not fallen then
            away = away + 1
        end
    end
    return away, dead
end
local function Nothing() end

local function IsTank(tag) return GetGroupMemberSelectedRole(tag) == LFG_ROLE_TANK end

-- Heavy hits: an enemy starts a long cast at you or a group member
local heavy = {}                 -- { key, id, text, endsAt, you }
local heavyFns = {}              -- toolset key -> fn(you, ms): does that role want this one

local function NameOf(A, name)
    for _, tag in ipairs(FR.GroupTags()) do
        if zo_strformat("<<1>>", GetUnitName(tag)) == name then return A.Who(tag) end
    end
    return name
end

local NOT_ENEMY = { [COMBAT_UNIT_TYPE_PLAYER] = true, [COMBAT_UNIT_TYPE_PLAYER_PET] = true, [COMBAT_UNIT_TYPE_GROUP] = true,
    [COMBAT_UNIT_TYPE_PLAYER_COMPANION] = true }
local function OnBegin(_, isError, abilityName, _, _, _, sourceType, targetName, targetType, ms, _, _, _, _, targetId, abilityId)
    if isError or ms > HEAVY_MAX or NOT_ENEMY[sourceType] then return end
    local you = targetType == COMBAT_UNIT_TYPE_PLAYER
    if not you and targetType ~= COMBAT_UNIT_TYPE_GROUP then return end
    local A
    for _, Wants in pairs(heavyFns) do A = A or Wants(you, ms) end
    if not A then return end
    local now = GetFrameTimeMilliseconds()
    -- The name can be empty; the same attack is told apart by the target's unit id, which is always there.
    local key = abilityId .. ":" .. targetId
    for _, hit in ipairs(heavy) do
        if hit.key == key and hit.endsAt > now then return end
    end
    local attack, target = zo_strformat(SI_ABILITY_NAME, abilityName), zo_strformat("<<1>>", targetName)
    local text = zo_strformat(GetString(SI_LIBFURY_HEAVY_ON_GROUP), attack)
    if you then
        text = Say(SI_LIBFURY_HEAVY_ON_YOU, attack)
    elseif target ~= "" then
        text = Say(SI_LIBFURY_HEAVY_ON_OTHER, attack, NameOf(A, target))
    end
    heavy[#heavy + 1] = { key = key, text = text, endsAt = now + ms, you = you, startedAt = now }
    if A.SV().heavySound then Hud.Play(A.SV().heavySoundKey) end
end

local heavyOn = false
local function ListenHeavy()
    local want = next(heavyFns) ~= nil
    if want == heavyOn then return end
    heavyOn = want
    if want then
        FR.On("LibFury_Alerts", "castBegin", OnBegin)
    else
        FR.Off("LibFury_Alerts", "castBegin")
        heavy = {}
    end
end

local function HeavyFor(you)
    return function(A, now, Add)
        for i = #heavy, 1, -1 do
            if heavy[i].endsAt <= now then table.remove(heavy, i) end
        end
        for _, hit in ipairs(heavy) do
            if hit.you == you and hit.endsAt - hit.startedAt >= A.SV().heavyMinMs then
                Add(hit.key, hit.text .. "  " .. Seconds(hit.endsAt - now), "warn", you and 0 or 1)
            end
        end
    end
end

-- Effects on your group that a cleanse takes off, looked up again every 0.6 seconds.
local harmful, harmfulAt = {}, -CLEANSE_MS
local function Harmful(now)
    if now - harmfulAt < CLEANSE_MS then return harmful end
    harmful, harmfulAt = {}, now
    local seconds = GetFrameTimeSeconds()
    EachNear(function(tag, you)
        for _, e in ipairs(FR.Buffs(tag)) do
            if e.effectType == BUFF_EFFECT_TYPE_DEBUFF and e.statusType ~= STATUS_EFFECT_TYPE_NONE
                and e.ending > e.started and e.ending - seconds >= 2 then
                harmful[#harmful + 1] = { tag = tag, you = you, name = e.name }
                return
            end
        end
    end)
    return harmful
end

local function PotionReady()
    local slot = GetCurrentQuickslot()
    local link = GetSlotItemLink(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
    if link == "" or GetItemLinkItemType(link) ~= ITEMTYPE_POTION then return false end
    return GetSlotCooldownInfo(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL) <= 0
end

-- The enemy you fight that the finisher line is about: under your crosshair, else the boss.
local function TargetShare()
    local tag = FR.Target()
    if not tag then return nil end
    local health, max = GetUnitPower(tag, POWERTYPE_HEALTH)
    return max > 0 and health / max or nil
end

local ultSince                   -- when your ultimate became ready
local POWERS = { { POWERTYPE_MAGICKA, SI_LIBFURY_MAGICKA_AT }, { POWERTYPE_STAMINA, SI_LIBFURY_STAMINA_AT } }

-- Find(A, now, Add): Add(id, text, level, order) for each thing that is so now; the lowest order is the most
-- urgent.
local function NotTaunted(_, _, Add)
    if not Roles.Taunts.TargetFree() then return end
    Add("free", Say(SI_LIBFURY_ALERT_NOT_TAUNTED_NOW, zo_strformat("<<1>>", GetUnitName("reticleover"))), "warn", 1.5)
end

local function TauntEnds(A, now, Add)
    for _, mob in ipairs(Roles.Taunts.Mobs(A.SV().listPriority)) do
        local left = mob.endMs - now
        if not mob.lostAt and not mob.fadedAt and mob.immuneEnd <= now and left > 0 and left <= Roles.Taunts.WARN_AT then
            Add(mob, Say(SI_LIBFURY_ALERT_TAUNT_NOW, mob.name, Seconds(left)), "warn", 1.2)
        end
    end
end

local function Cleanse(A, now, Add)
    if A.SV().cleanseNeedSkill and not S.Cached().hasCleanse then return end
    for _, one in ipairs(Harmful(now)) do
        local text = one.you and Say(SI_LIBFURY_YOU_HAVE, one.name) or Say(SI_LIBFURY_WHO_HAS, A.Who(one.tag), one.name)
        Add(one.tag, GetString(SI_LIBFURY_ALERT_CLEANSE) .. ": " .. text, "info", 3)
    end
end

local LINES = {
    { key = "low", name = SI_LIBFURY_ALERT_LOW, tip = SI_LIBFURY_ALERT_LOW_TIP, Find = function(A, _, Add)
        if not Fighting() then return end
        local sv = A.SV()
        EachNear(function(tag, you)
            local health, max = GetUnitPower(tag, POWERTYPE_HEALTH)
            local share, tank = max > 0 and health / max or 1, not you and IsTank(tag)
            if share * 100 >= (you and sv.lowSelf or tank and sv.lowTank or sv.lowOther) then return end
            local who = you and GetString(SI_LIBFURY_PAGE_YOU) or A.Who(tag)
            if tank then who = Say(SI_LIBFURY_WHO_TANK, who) end
            Add(tag, Say(SI_LIBFURY_AT_HEALTH, who, zo_round(share * 100)), "bad", 2 + (you and 0 or tank and 0.3 or 0.6) + share / 10)
        end)
    end },
    { key = "dead", name = SI_LIBFURY_ALERT_DEAD, tip = SI_LIBFURY_ALERT_DEAD_TIP, Find = function(A, _, Add)
        local _, dead = EachNear(Nothing)
        for _, tag in ipairs(dead) do Add(tag, Say(SI_LIBFURY_IS_DEAD, A.Who(tag)), "bad", 4) end
    end },
    { key = "drop", name = SI_LIBFURY_ALERT_DROP, tip = SI_LIBFURY_ALERT_DROP_TIP, needs = { "keep" }, Find = function(_, now, Add)
        if not Fighting() then return end
        for _, row in ipairs(N.Skills().rows) do
            local left = S.Left(row, now)
            if (row.kind == "hot" or row.kind == "buff") and row.dur >= DROP_MIN and left > 0 and left <= DROP_MS then
                Add(row.key, Say(SI_LIBFURY_DROPS_IN, row.name, Seconds(left)), "note", 6)
            end
        end
    end },
    { key = "off", name = SI_LIBFURY_ALERT_OFF, tip = SI_LIBFURY_ALERT_OFF_TIP, needs = { "keep" }, Find = function(_, now, Add)
        if not Fighting() then return end
        local up = N.Fight().nowUp or {}
        for _, info in ipairs(N.Skills().timed) do
            local gone = now - info.untilMs
            if info.untilMs > 0 and gone > 0 and gone < OFF_MS and not up[info.key] then
                Add(info.key, Say(SI_LIBFURY_ALERT_OFF_NOW, info.name) .. "  " .. Seconds(gone), "bad", 5)
            end
        end
    end },
    { key = "ult", name = SI_LIBFURY_W_ULTIMATE_READY, tip = SI_LIBFURY_ALERT_ULT_TIP, Find = function(_, now, Add)
        local cost = S.Cached().ultCost
        if cost <= 0 or GetUnitPower("player", POWERTYPE_ULTIMATE) < cost then
            ultSince = nil
            return
        end
        ultSince = ultSince or now
        if not Fighting() then return end
        Add("ult", GetString(SI_LIBFURY_W_ULTIMATE_READY) .. "  " .. Seconds(now - ultSince), "good", 6.5)
    end },
    -- As a damage dealer only the bigger pool counts: the other one is there to be used up.
    { key = "dry", name = SI_LIBFURY_RUNNING_DRY, tip = SI_LIBFURY_ALERT_DRY_TIP, Find = function(A, _, Add)
        if not Fighting() or IsUnitDead("player") then return end
        local _, magicka = GetUnitPower("player", POWERTYPE_MAGICKA)
        local _, stamina = GetUnitPower("player", POWERTYPE_STAMINA)
        for _, power in ipairs(POWERS) do
            local current, max = GetUnitPower("player", power[1])
            local counts = A.about.key ~= "dps" or max >= math.max(magicka, stamina)
            if counts and max > 0 and current * 100 / max < A.SV().dryPct then
                Add(power[1], Say(power[2], zo_round(current * 100 / max)), "warn", 5.5)
            end
        end
    end },
    { key = "potion", name = SI_LIBFURY_POTION_READY, tip = SI_LIBFURY_ALERT_POTION_TIP, Find = function(_, _, Add)
        if Fighting() and PotionReady() then Add("potion", GetString(SI_LIBFURY_POTION_READY), "info", 8) end
    end },
    { key = "heavySelf", name = SI_LIBFURY_HEAVY_SELF, tip = SI_LIBFURY_HEAVY_SELF_TIP, Find = HeavyFor(true) },
    { key = "nottaunted", role = "tank", name = SI_LIBFURY_ALERT_NOT_TAUNTED, tip = SI_LIBFURY_ALERT_NOT_TAUNTED_TIP,
        Find = NotTaunted },
    { key = "taunt", role = "tank", name = SI_LIBFURY_ALERT_TAUNT, tip = SI_LIBFURY_ALERT_TAUNT_TIP, needs = { "taunts" },
        Find = TauntEnds },
    { key = "cleanse", role = "healer", name = SI_LIBFURY_ALERT_CLEANSE, tip = SI_LIBFURY_ALERT_CLEANSE_TIP,
        Find = Cleanse },
    { key = "range", role = "healer", name = SI_LIBFURY_ALERT_RANGE, tip = SI_LIBFURY_ALERT_RANGE_TIP, Find = function(_, _, Add)
        local away = Fighting() and EachNear(Nothing) or 0
        if away > 0 then Add("range", Say(SI_LIBFURY_OUT_OF_RANGE, away), "note", 7) end
    end },
    { key = "heavyGroup", role = "healer", name = SI_LIBFURY_HEAVY_GROUP, tip = SI_LIBFURY_HEAVY_GROUP_TIP, Find = HeavyFor(false) },
    { key = "finisher", role = "dps", name = SI_LIBFURY_ALERT_FINISHER, tip = SI_LIBFURY_ALERT_FINISHER_TIP, Find = function(_, _, Add)
        local line, share = S.Cached().line, Fighting() and TargetShare()
        if line and share and share > 0 and share * 100 < line then
            Add("finisher", GetString(SI_LIBFURY_ALERT_FINISHER_NOW) .. "  " .. zo_round(share * 100) .. "%", "good", 4.5)
        end
    end },
}

for _, line in ipairs(Hud.ALERTS_MORE) do LINES[#LINES + 1] = line end

-- What the lines of a box find now, most urgent first: { id, text, level, order } each. A line that two boxes
-- have is looked up once.
local function Finder(A)
    local found = {}             -- line key -> { at, list }
    local function Find(line, now)
        local seen = found[line.key]
        if seen and now - seen.at < KEEP_MS then return seen.list end
        local list = {}
        line.Find(A, now, function(id, text, level, order)
            list[#list + 1] = { id = line.key .. tostring(id), text = text, level = level, order = order }
        end)
        found[line.key] = { at = now, list = list }
        return list
    end
    return function(key, now)
        local out = {}
        for _, line in ipairs(LINES) do
            if A.LineOn(key, line.key) then
                for _, entry in ipairs(Find(line, now)) do out[#out + 1] = entry end
            end
        end
        table.sort(out, function(a, b) return a.order < b.order end)
        return out
    end
end

local BOXES = { "alerts", "cross", "warn" }
local function AddFinder(A)
    if A.FindAlerts then return end
    A.FindAlerts = Finder(A)
    -- Heavy hits are listened for only while a box of this role shows them.
    A.OnRefresh(function()
        local sv = A.SV()
        local lines = { [true] = {}, [false] = {} }
        for _, key in ipairs(BOXES) do
            if sv[key .. "On"] and A.LineOn(key, "heavySelf") then table.insert(lines[true], key) end
            if sv[key .. "On"] and A.LineOn(key, "heavyGroup") then table.insert(lines[false], key) end
        end
        local any = #lines[true] + #lines[false] > 0
        heavyFns[A.about.key] = any and function(you, ms)
            if ms < sv.heavyMinMs then return nil end
            for _, key in ipairs(lines[you]) do
                if A.BoxShows(key) then return A end
            end
        end or nil
        ListenHeavy()
    end)
end

-- The Alerts box: lines of text, in the middle of the box, with no title.
local ROWS, ROW_H, WIDTH, PAD = 8, 24, 420, 6
local alertsBox = {
    key = "alerts", title = SI_LIBFURY_ALERTS, tip = SI_LIBFURY_ALERTS_TIP, lines = LINES, first = { -210, -430 },
    start = { tank = { "taunt", "low" }, healer = { "low", "cleanse", "dead", "drop", "range" }, dps = { "finisher", "off", "ult" } },
    walk = { "lowSelf", "lowOther" },
    defaults = { lowSelf = 35, lowTank = 50, lowOther = 40, cleanseNeedSkill = true, dryPct = 20, heavyMinMs = 1000, heavySound = false,
        heavySoundKey = Hud.SOUND },
}

function alertsBox.Make(A)
    AddFinder(A)
    local name = A.name .. "_Hud_alerts"
    local b
    local rows = {}
    A.LiveBox("alerts", TICK, function()
        b = A.MakeBox(name, "alerts")
        for i = 1, ROWS do
            local label = A.Label(name .. i, b.box, 18, A.Theme.WARN, TEXT_ALIGN_CENTER)
            label:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD, PAD + (i - 1) * ROW_H)
            label:SetDimensions(WIDTH - 2 * PAD, ROW_H)
            label:SetMaxLineCount(1)
            rows[i] = label
        end
        return b
    end, function()
        if not A.BoxShows("alerts") then return b.Show(false) end
        local T = A.Theme
        local list = A.FindAlerts("alerts", GetFrameTimeMilliseconds())
        local empty = #list == 0
        if empty and A.SV().moving then
            list = { { text = GetString(SI_LIBFURY_ALERTS), level = "note" } }
        end
        for i, label in ipairs(rows) do
            local entry = list[i]
            label:SetHidden(entry == nil)
            if entry then
                label:SetText(entry.text)
                T.Paint(label, T[LEVEL_COLOR[entry.level]])
            end
        end
        b.Size(WIDTH, 2 * PAD + zo_clamp(#list, 1, ROWS) * ROW_H)
        b.Show(not empty)
    end)
end

-- The limits and the sound are about the lines, so the other two warnings use them too.
function alertsBox.Settings(A, off)
    local names, keys = Hud.Sounds()
    local function Percent(field, name, tip) return A.Slider(field, GetString(name), GetString(tip), 5, 95, 5, off) end
    local sound = A.Choice("heavySoundKey", GetString(SI_LIBFURY_W_WHICH_SOUND),
        GetString(SI_LIBFURY_W_WHICH_GAME_SOUND_PLAYS_PICKING_ONE), names, keys, A.Off("heavySound"))
    sound.setFunc = function(key)
        A.SV().heavySoundKey = key
        Hud.Play(key)
    end
    return { groups = {
        { heading = GetString(SI_LIBFURY_ALERT_LIMITS), tip = GetString(SI_LIBFURY_ALERT_LIMITS_TIP),
          Percent("lowSelf", SI_LIBFURY_LOW_SELF, SI_LIBFURY_LOW_SELF_TIP),
          Percent("lowTank", SI_LIBFURY_LOW_TANK, SI_LIBFURY_LOW_TANK_TIP),
          Percent("lowOther", SI_LIBFURY_LOW_OTHER, SI_LIBFURY_LOW_OTHER_TIP),
          Percent("dryPct", SI_LIBFURY_DRY_PCT, SI_LIBFURY_DRY_PCT_TIP),
          A.Switch("cleanseNeedSkill", GetString(SI_LIBFURY_CLEANSE_NEED_SKILL), GetString(SI_LIBFURY_CLEANSE_NEED_SKILL_TIP)) },
        { heading = GetString(SI_LIBFURY_HEAVY_HITS), tip = GetString(SI_LIBFURY_HEAVY_INTRO),
          A.Slider("heavyMinMs", GetString(SI_LIBFURY_HEAVY_MIN), GetString(SI_LIBFURY_HEAVY_MIN_TIP), 500, 3000, 100),
          A.Switch("heavySound", GetString(SI_LIBFURY_HEAVY_SOUND), GetString(SI_LIBFURY_HEAVY_SOUND_TIP)), sound },
    } }
end

Hud.Add(alertsBox)

-- The target warning: an icon by the crosshair
local SHAPES = { shield = "EsoUI/Art/LFG/LFG_tank_up.dds", warning = "EsoUI/Art/Miscellaneous/ESO_Icon_Warning.dds", square = "" }
local ICON = 40
local crossBox = {
    key = "cross", title = SI_LIBFURY_CROSS_TITLE, tip = SI_LIBFURY_CROSS_TIP, lines = LINES, first = { 0, -70 }, middle = true,
    low = 40, high = 320, start = { tank = { "nottaunted" }, healer = { "low" }, dps = { "finisher" } },
    defaults = { crossShape = "shield", crossColor = { 1, 0.25, 0.3, 1 } }, walk = { "crossShape" },
}

function crossBox.Make(A)
    AddFinder(A)
    local b, icon
    A.LiveBox("cross", TICK, function()
        b = A.MakeBox(A.name .. "_Hud_cross", "cross")
        b.plain = true
        b.Size(ICON, ICON)
        icon = WINDOW_MANAGER:CreateControl(A.name .. "_Hud_crossIcon", b.box, CT_TEXTURE)
        icon:SetAnchorFill(b.box)
        return b
    end, function()
        if not A.BoxShows("cross") then return b.Show(false) end
        local sv = A.SV()
        icon:SetTexture(SHAPES[sv.crossShape] or SHAPES.shield)
        icon:SetColor(unpack(sv.crossColor))
        b.Show(#A.FindAlerts("cross", GetFrameTimeMilliseconds()) > 0)
    end)
end

function crossBox.Settings(A, off)
    return { look = {
        A.Choice("crossShape", GetString(SI_LIBFURY_SHAPE), GetString(SI_LIBFURY_SHAPE_TIP),
            { GetString(SI_LIBFURY_W_TANK_SHIELD), GetString(SI_LIBFURY_WARNING_SIGN), GetString(SI_LIBFURY_PLAIN_SQUARE) },
            { "shield", "warning", "square" }, off),
        A.Option("crossColor", { type = "colorpicker", name = GetString(SI_LIBFURY_W_COLOR),
            tooltip = GetString(SI_LIBFURY_ICON_COLOR_TIP), disabled = off, default = { r = 1, g = 0.25, b = 0.3, a = 1 },
            getFunc = function() return unpack(A.SV().crossColor) end,
            setFunc = function(...)
                A.SV().crossColor = { ... }
                A.RefreshAll()
            end }),
    } }
end

Hud.Add(crossBox)

-- The combat warning: a big word. It says the game's own combat tips (Block, Dodge...) or what the alerts find.
local MAX_SHOW, FADE_SHOW, TEST_SHOW = 4000, 600, 2500   -- ms a word stays: at most, after its tip ends, a test
local WARN_W, WARN_H = 520, 96
local WARN_LINES = { { key = "tips", name = SI_LIBFURY_WARN_TIPS, tip = SI_LIBFURY_WARN_TIPS_TIP } }
for _, line in ipairs(LINES) do WARN_LINES[#WARN_LINES + 1] = line end

-- Whether the game's combat tips setting lets tips through (Off sends none).
function Hud.GameTipsOn() return tonumber(GetSetting(SETTING_TYPE_ACTIVE_COMBAT_TIP, 0)) ~= ACT_SETTING_OFF end

local tipFns, tipsHooked = {}, false   -- toolset key -> { Shows(), Show(id), Remove(id) } while its warning shows the tips
local function TipOwner()
    for _, fns in pairs(tipFns) do
        if fns.Shows() then return fns end
    end
end
local function ListenTips(key, fns)
    tipFns[key] = fns
    if not fns or tipsHooked then return end
    tipsHooked = true
    -- The game's own small tip stays away while a big one says the same.
    ZO_PreHook(ACTIVE_COMBAT_TIP_SYSTEM, "OnDisplayActiveCombatTip", function() return TipOwner() ~= nil end)
    EVENT_MANAGER:RegisterForEvent("LibFury_Warn", EVENT_DISPLAY_ACTIVE_COMBAT_TIP, function(_, id)
        local owner = TipOwner()
        if owner then owner.Show(id) end
    end)
    EVENT_MANAGER:RegisterForEvent("LibFury_Warn", EVENT_REMOVE_ACTIVE_COMBAT_TIP, function(_, id)
        for _, each in pairs(tipFns) do each.Remove(id) end
    end)
end

local warnBox = {
    key = "warn", title = SI_LIBFURY_WARN_TITLE, tip = SI_LIBFURY_WARN_TIP, lines = WARN_LINES, first = { 0, 120 }, middle = true,
    low = 50, high = 300, start = { tank = { "tips" }, healer = { "tips" }, dps = { "tips" } },
    defaults = { warnSound = Hud.GAME_SOUND, warnTimes = 1 }, walk = { "warnSound", "warnTimes" },
}

function warnBox.Make(A, _, o)
    AddFinder(A)
    local name = A.name .. "_Hud_warn"
    local b, word, line
    local shown = { untilMs = 0 }    -- { id, untilMs }: the word on the screen
    local seen = {}                  -- the alerts that were there the last time

    local function Build()
        if b then return b end
        b = A.MakeBox(name, "warn")
        b.plain = true
        b.Size(WARN_W, WARN_H)
        word = A.Label(name .. "Word", b.box, 54, A.Theme.WARN, TEXT_ALIGN_CENTER)
        word:SetFont(A.Theme.Font("$(ANTIQUE_FONT)|54|soft-shadow-thick"))
        word:SetAnchor(TOP, b.box, TOP, 0, 0)
        line = A.Label(name .. "Line", b.box, 18, A.Theme.SUB, TEXT_ALIGN_CENTER)
        line:SetAnchor(TOP, word, BOTTOM, 0, 0)
        return b
    end
    local function SetWord(id, text, under, ms)
        word:SetText(text)
        line:SetText(under or "")
        shown.id, shown.untilMs = id, GetFrameTimeMilliseconds() + ms
        Hud.Play(A.SV().warnSound, A.SV().warnTimes)
    end

    local function NewAlert(now)
        local there, first = {}, nil
        for _, entry in ipairs(A.FindAlerts("warn", now)) do
            there[entry.id] = true
            if not seen[entry.id] then first = first or entry end
        end
        seen = there
        if first then SetWord(first.id, first.text, nil, MAX_SHOW) end
    end

    local tips = { Shows = function() return A.BoxShows("warn") end }

    function tips.Show(id)
        local text, under = GetActiveCombatTipInfo(id)
        Build()
        SetWord(id, zo_strformat("<<1>>", text), under ~= text and zo_strformat("<<1>>", under) or nil, MAX_SHOW)
        b.Show(true)
    end

    function tips.Remove(id)
        if id == shown.id then shown.untilMs = GetFrameTimeMilliseconds() + FADE_SHOW end
    end

    A.LiveBox("warn", TICK, Build, function()
        local now = GetFrameTimeMilliseconds()
        if shown.id == "test" then
            b.box:SetHidden(now >= shown.untilMs)
            if now >= shown.untilMs then shown.id = nil end
            return
        end
        if not A.BoxShows("warn") then return b.Show(false) end
        if A.SV().moving then
            word:SetText(GetString(SI_LIBFURY_WARN_BLOCK))
            line:SetText(GetString(SI_LIBFURY_WARN_DRAG))
        else
            NewAlert(now)
        end
        b.Show(now < shown.untilMs)
    end, function(on)
        ListenTips(o.key, on and A.LineOn("warn", "tips") and tips or nil)
    end)

    -- The settings' Test button. The settings show no game screen, so they close first.
    function A.TestWarn()
        Build()
        SCENE_MANAGER:ShowBaseScene()
        b.Place()
        SetWord("test", GetString(SI_LIBFURY_WARN_BLOCK), GetString(SI_LIBFURY_WARN_TESTING), TEST_SHOW)
        b.box:SetHidden(false)
        zo_callLater(function()
            if shown.id == "test" then b.box:SetHidden(true) end
        end, TEST_SHOW)
    end
end

local function TipsText() return GetString(Hud.GameTipsOn() and SI_LIBFURY_TIPS_ON or SI_LIBFURY_TIPS_OFF) end

function warnBox.Settings(A, off)
    local names, keys = Hud.Sounds(true)
    local sound = A.Choice("warnSound", GetString(SI_LIBFURY_W_WHICH_SOUND), GetString(SI_LIBFURY_WARN_SOUND_TIP), names, keys, off)
    sound.setFunc = function(key)
        A.SV().warnSound = key
        Hud.Play(key, A.SV().warnTimes)
    end
    return {
        shows = { { type = "description", text = TipsText } },
        groups = { { heading = GetString(SI_LIBFURY_W_SOUND), sound,
            A.Slider("warnTimes", GetString(SI_LIBFURY_SOUND_TIMES), GetString(SI_LIBFURY_SOUND_TIMES_TIP), 1, 3, 1, off),
            { type = "button", name = GetString(SI_LIBFURY_W_TEST), tooltip = GetString(SI_LIBFURY_WARN_TEST_TIP), width = "half",
                func = function() A.TestWarn() end } } },
    }
end

Hud.Add(warnBox)
