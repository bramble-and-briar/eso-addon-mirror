-- Fury's Tank Toolset - Timers box (2026.12.17.01)
-- A small box of its own with two parts:
--   On the boss  one bar per debuff YOU put on the boss (Major and Minor debuffs, Crusher, and the
--                debuffs of sets you wear), with the time left. A debuff you put up earlier in
--                this fight that has dropped shows red "off". Off Balance (from anyone) and its
--                immunity share one bar: violet while it is up, grey while the boss is immune.
--   Your sets    one row per proc set you wear: "ready" in green, or the seconds until it can
--                proc again. The cooldown comes from the set's own text ("once every N
--                seconds"); a set without that text is listed once two procs showed its gap.
-- The boss is the first boss, or your target when there is no boss (TT.TargetUnit). No lists of
-- mobs or mechanics: only your own effects and your worn sets. Written from scratch; the idea
-- comes from Hyper Tanking Tools by Hyperioxes.

local TT = FurysTankTools

local NAME = "FurysTankTools_Timers"
local TICK = 100
local ROW_H, WIDTH, PAD, BAR_H = 22, 260, 6, 18
local HEAD_H = 22
local LOW_AT = 3                 -- seconds: the bar turns orange in the last 3 seconds
local OFF_BALANCE = "Off Balance"
local OFF_BALANCE_IMMUNE_ID = 134599   -- Off Balance Immunity (also matched by its name)
local OFF_BALANCE_IMMUNE = "Off Balance Immunity"
local MAX_ROWS = 14

local win, box, hud, title, bossHead, setsHead, synHead
local SYNERGY_CD = 20            -- seconds: a player can take the same synergy once every 20 seconds
local synergies = {}             -- synergy name -> second it can be taken again
local synOrder = {}
local areaAsked = false          -- the taunt list was told the Area taunt row is on

-- 2026.12.21.05: called by the fight details when you take a synergy.
function TT.SynergyTaken(name)
    if not synergies[name] then synOrder[#synOrder + 1] = name end
    synergies[name] = GetFrameTimeSeconds() + SYNERGY_CD
end
local rowControls = {}
local running = false
local listening = 0             -- 0 nothing, 1 the boss part, 2 also your sets
local seen = {}                  -- debuff name -> order it was first seen this fight
local seenCount = 0
local setsDirty = true
local procSets = {}              -- set name -> { cd = seconds or nil, readyAt = seconds, last = seconds, learned = bool }
local procOrder = {}

------------------------------------------------------------------------------
-- Worn sets: which proc sets you wear and their cooldown, read again when your gear changes.
------------------------------------------------------------------------------
local WORN_SLOTS = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
    EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF,
}
local FRONT = { [EQUIP_SLOT_MAIN_HAND] = true, [EQUIP_SLOT_OFF_HAND] = true }
local BACK = { [EQUIP_SLOT_BACKUP_MAIN] = true, [EQUIP_SLOT_BACKUP_OFF] = true }

local function PlainText(text)
    return (string.gsub(string.gsub(text or "", "|c%x%x%x%x%x%x", ""), "|r", ""))
end

local function ReadSets()
    setsDirty = false
    local found, order = {}, {}
    for _, slot in ipairs(WORN_SLOTS) do
        local link = GetItemLink(BAG_WORN, slot)
        if link ~= "" then
            local hasSet, setName, numBonuses, _, _, setId = GetItemLinkSetInfo(link, true)
            if hasSet then
                local base = GetItemSetUnperfectedSetId(setId)
                local key = setId
                local name = setName
                if base > 0 then
                    key = base
                    name = GetItemSetName(base)
                end
                local f = found[key]
                if not f then
                    f = { link = link, bonuses = numBonuses, n = { body = 0, front = 0, back = 0 },
                          name = TT.PlainName(name) }
                    found[key] = f
                    order[#order + 1] = f
                end
                local weight = GetItemLinkEquipType(link) == EQUIP_TYPE_TWO_HAND and 2 or 1
                local part = FRONT[slot] and "front" or BACK[slot] and "back" or "body"
                f.n[part] = f.n[part] + weight
            end
        end
    end
    local old = procSets
    procSets, procOrder = {}, {}
    for _, f in ipairs(order) do
        local count = f.n.body + math.max(f.n.front, f.n.back)
        local cd, active = nil, false
        for index = 1, f.bonuses do
            local need, text = GetItemLinkSetBonusInfo(f.link, true, index)
            if count >= need then
                active = true
                local every = tonumber(string.match(PlainText(text), "once every (%d+%.?%d*) second"))
                if every then cd = every end
            end
        end
        if active then
            local was = old[f.name]
            local set = { cd = cd, readyAt = was and was.readyAt or 0, last = was and was.last or nil,
                          gap = was and was.gap or nil }
            procSets[f.name] = set
            procOrder[#procOrder + 1] = f.name
        end
    end
end

local function OnWornChanged()
    setsDirty = true
end

-- A proc: a combat event or an effect from you that carries the set's name.
local MERGE = 1.0                -- seconds: hits of one proc count once
local function Proc(rawName)
    if setsDirty then ReadSets() end
    local name = TT.PlainName(rawName)
    local set = procSets[name]
    if not set then return end
    local now = GetFrameTimeSeconds()
    if set.last and now - set.last < MERGE then
        set.last = now
        return
    end
    -- Learned gap, for a set whose text gives no cooldown: the shortest gap seen between procs.
    if not set.cd and set.start then
        local gap = now - set.start
        if gap >= 3 and (not set.gap or gap < set.gap) then set.gap = gap end
    end
    set.start = now
    set.last = now
    local cd = set.cd or set.gap
    if cd then set.readyAt = now + cd end
end

local function OnCombatEvent(_, _, isError, abilityName)
    if isError then return end
    Proc(abilityName)
end

local function OnEffect(_, changeType, _, effectName)
    if changeType ~= EFFECT_RESULT_GAINED then return end
    Proc(effectName)
end

------------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------------
local function RowControls(index)
    local row = rowControls[index]
    if row then return row end
    local T = TT.Theme
    local prefix = NAME .. "Row" .. index
    row = {}
    row.back = T.Rect(prefix .. "Back", box, T.STRIPE, DL_BACKGROUND, 2)
    row.back:SetDimensions(WIDTH - 2 * PAD - 52, BAR_H)
    row.fill = T.Rect(prefix .. "Fill", box, T.SELECT, DL_BACKGROUND, 3)
    row.fill:SetHeight(BAR_H)
    row.fill:SetAnchor(TOPLEFT, row.back, TOPLEFT, 0, 0)
    row.name = WINDOW_MANAGER:CreateControl(prefix .. "Name", box, CT_LABEL)
    row.name:SetFont(TT.Theme.Font(LibFury.FONT_15))
    row.name:SetDrawLayer(DL_TEXT)
    row.name:SetAnchor(LEFT, row.back, LEFT, 5, 0)
    row.name:SetDimensionConstraints(0, 0, WIDTH - 2 * PAD - 62, 0)
    row.name:SetMaxLineCount(1)
    row.info = WINDOW_MANAGER:CreateControl(prefix .. "Info", box, CT_LABEL)
    row.info:SetFont(TT.Theme.Font(LibFury.FONT_16_THICK))
    row.info:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    row.info:SetDrawLayer(DL_TEXT)
    row.info:SetAnchor(RIGHT, box, TOPRIGHT, -PAD, 0)
    rowControls[index] = row
    return row
end

local function PlaceRow(row, y)
    row.back:ClearAnchors()
    row.back:SetAnchor(TOPLEFT, box, TOPLEFT, PAD, y)
    row.info:ClearAnchors()
    row.info:SetAnchor(RIGHT, box, TOPRIGHT, -PAD, y + BAR_H / 2)
end

local function ShowRow(index, y, text, info, fraction, color, infoColor)
    local T = TT.Theme
    local row = RowControls(index)
    PlaceRow(row, y)
    row.back:SetHidden(false)
    row.name:SetHidden(false)
    row.info:SetHidden(false)
    row.name:SetText(text)
    row.info:SetText(info)
    T.Paint(row.name, T.TEXT)
    T.Paint(row.info, infoColor or T.TEXT)
    local width = (WIDTH - 2 * PAD - 52) * zo_clamp(fraction, 0, 1)
    row.fill:SetHidden(width < 1)
    row.fill:SetWidth(math.max(width, 1))
    T.Paint(row.fill, color)
end

local function HideRows(from)
    for index = from, #rowControls do
        local row = rowControls[index]
        row.back:SetHidden(true)
        row.fill:SetHidden(true)
        row.name:SetHidden(true)
        row.info:SetHidden(true)
    end
end

local function Seconds(left)
    if left >= 10 then return string.format("%d", zo_round(left)) end
    return TT.Theme.Fmt("%.1f", left)
end

-- Counted debuffs: Major/Minor, Crusher, and your worn sets' names.
local counted = {}
local function Counts(name)
    if procSets[name] then return true end
    local known = counted[name]
    if known == nil then
        known = string.find(name, "^Major ") ~= nil or string.find(name, "^Minor ") ~= nil or name == "Crusher"
        counted[name] = known
    end
    return known
end

-- The boss's debuffs this moment: { name = { left, total } }, Off Balance and its immunity.
local now_debuffs = {}
local function ReadBoss(tag, now)
    for key in pairs(now_debuffs) do now_debuffs[key] = nil end
    local offBalance, immune
    for index = 1, GetNumBuffs(tag) do
        local rawName, started, ending, _, _, _, _, _, _, _, abilityId, _, byMe = GetUnitBuffInfo(tag, index)
        local name = TT.PlainName(rawName)
        if abilityId == OFF_BALANCE_IMMUNE_ID or name == OFF_BALANCE_IMMUNE then
            immune = { ending - now, ending - started }
        elseif name == OFF_BALANCE then
            offBalance = { ending - now, ending - started }
        elseif byMe and Counts(name) then
            now_debuffs[name] = { ending - now, ending - started }
        end
    end
    return offBalance, immune
end

local function BossRows(sv, now, index, y)
    local T = TT.Theme
    local tag = TT.TargetUnit()
    bossHead:SetHidden(false)
    bossHead:ClearAnchors()
    bossHead:SetAnchor(TOPLEFT, box, TOPLEFT, PAD + 2, y)
    y = y + HEAD_H
    if not tag then
        return index, y
    end
    local offBalance, immune = ReadBoss(tag, now)
    for name in pairs(now_debuffs) do
        if not seen[name] then
            seenCount = seenCount + 1
            seen[name] = seenCount
        end
    end
    local names = {}
    for name in pairs(seen) do names[#names + 1] = name end
    table.sort(names, function(a, b) return seen[a] < seen[b] end)
    for _, name in ipairs(names) do
        if index > MAX_ROWS then break end
        local d = now_debuffs[name]
        if d then
            local left, total = math.max(d[1], 0), d[2]
            if total <= 0 then
                ShowRow(index, y, name, GetString(SI_FURYSTANKTOOLS_ON), 1, T.SELECT)
            else
                ShowRow(index, y, name, Seconds(left), left / total, left <= LOW_AT and T.ORANGE or T.SELECT)
            end
        else
            ShowRow(index, y, name, GetString(SI_FURYSTANKTOOLS_OFF), 0, T.STRIPE, T.BAD)
        end
        index, y = index + 1, y + ROW_H
    end
    if index <= MAX_ROWS and (offBalance or immune) then
        if offBalance and offBalance[1] > 0 then
            local left, total = offBalance[1], math.max(offBalance[2], 0.1)
            ShowRow(index, y, OFF_BALANCE, Seconds(left), left / total, T.SELECT)
        elseif immune then
            local left, total = math.max(immune[1], 0), math.max(immune[2], 0.1)
            ShowRow(index, y, string.format(GetString(SI_FURYSTANKTOOLS_EFFECT_IMMUNE), OFF_BALANCE), Seconds(left), left / total, T.EDGE, T.MUTED)
        end
        index, y = index + 1, y + ROW_H
    end
    return index, y
end

local function SetRows(now, index, y)
    local T = TT.Theme
    if setsDirty then ReadSets() end
    setsHead:SetHidden(false)
    setsHead:ClearAnchors()
    setsHead:SetAnchor(TOPLEFT, box, TOPLEFT, PAD + 2, y)
    y = y + HEAD_H
    for _, name in ipairs(procOrder) do
        if index > MAX_ROWS then break end
        local set = procSets[name]
        local cd = set.cd or set.gap
        if cd then
            local left = set.readyAt - now
            if left <= 0 then
                ShowRow(index, y, name, GetString(SI_FURYSTANKTOOLS_READY_2), 1, T.STRIPE, T.GOOD)
            else
                ShowRow(index, y, name, Seconds(left), 1 - left / cd, T.SELECT)
            end
            index, y = index + 1, y + ROW_H
        end
    end
    return index, y
end

-- 2026.12.21.05: one row for the area taunt: how many of your mobs it would take now, or the
-- seconds until the next one is ready. Nothing to show while you hold no mob.
local function AreaRow(now, index, y)
    local T = TT.Theme
    if index > MAX_ROWS then return index, y end
    local ready, wait = TT.AreaReady()
    if ready > 0 then
        ShowRow(index, y, GetString(SI_FURYSTANKTOOLS_AREA_TAUNT), string.format(GetString(SI_FURYSTANKTOOLS_N_READY), ready),
            1, T.STRIPE, T.GOOD)
    elseif wait then
        ShowRow(index, y, GetString(SI_FURYSTANKTOOLS_AREA_TAUNT), Seconds(wait), 1 - zo_clamp(wait / 10, 0, 1), T.SELECT)
    else
        return index, y
    end
    return index + 1, y + ROW_H
end

-- 2026.12.21.05: one row per synergy you took in this fight: ready, or the seconds until you can
-- take it again.
local function SynergyRows(now, index, y)
    local T = TT.Theme
    if #synOrder == 0 then return index, y end
    synHead:SetHidden(false)
    synHead:ClearAnchors()
    synHead:SetAnchor(TOPLEFT, box, TOPLEFT, PAD + 2, y)
    y = y + HEAD_H
    for _, name in ipairs(synOrder) do
        if index > MAX_ROWS then break end
        local left = synergies[name] - now
        if left <= 0 then
            ShowRow(index, y, name, GetString(SI_FURYSTANKTOOLS_READY_2), 1, T.STRIPE, T.GOOD)
        else
            ShowRow(index, y, name, Seconds(left), 1 - left / SYNERGY_CD, T.SELECT)
        end
        index, y = index + 1, y + ROW_H
    end
    return index, y
end

local function Example(index, y)
    local T = TT.Theme
    bossHead:SetHidden(false)
    bossHead:ClearAnchors()
    bossHead:SetAnchor(TOPLEFT, box, TOPLEFT, PAD + 2, y)
    y = y + HEAD_H
    ShowRow(index, y, GetString(SI_FURYSTANKTOOLS_MAJOR_BREACH), "14.3", 0.7, T.SELECT); index, y = index + 1, y + ROW_H
    ShowRow(index, y, GetString(SI_FURYSTANKTOOLS_OFF_BALANCE_IMMUNE), "6.0", 0.4, T.EDGE, T.MUTED); index, y = index + 1, y + ROW_H
    setsHead:SetHidden(false)
    setsHead:ClearAnchors()
    setsHead:SetAnchor(TOPLEFT, box, TOPLEFT, PAD + 2, y)
    y = y + HEAD_H
    ShowRow(index, y, GetString(SI_FURYSTANKTOOLS_EXAMPLE_SET), GetString(SI_FURYSTANKTOOLS_READY_2), 1, T.STRIPE, T.GOOD); index, y = index + 1, y + ROW_H
    return index, y
end

local shownHeight = 0

local function Update()
    local sv = TT.SV()
    local inCombat = IsUnitInCombat("player")
    local show = sv.moving or (sv.timersOn and (inCombat or not sv.timersCombatOnly)
        and TT.RoleOk("timersTankOnly"))
    if not show then
        box:SetHidden(true)
        return
    end
    local now = GetFrameTimeSeconds()
    local index, y = 1, PAD + 22
    bossHead:SetHidden(true)
    setsHead:SetHidden(true)
    synHead:SetHidden(true)
    if sv.moving then
        index, y = Example(index, y)
    else
        if sv.timersBoss then index, y = BossRows(sv, now, index, y) end
        if sv.timersArea then index, y = AreaRow(now, index, y) end
        if sv.timersSets then index, y = SetRows(now, index, y) end
        if sv.timersSynergies then index, y = SynergyRows(now, index, y) end
    end
    HideRows(index)
    local height = y + PAD
    if height ~= shownHeight then
        shownHeight = height
        box:SetHeight(height)
        win:SetHeight(height * sv.timersScale / 100)
    end
    box:SetHidden(false)
end

local function StartLoop()
    if running then return end
    running = true
    EVENT_MANAGER:RegisterForUpdate(NAME, TICK, Update)
end

local function StopLoop()
    if not running then return end
    running = false
    EVENT_MANAGER:UnregisterForUpdate(NAME)
end

local function OnCombat(_, inCombat)
    if inCombat then
        for key in pairs(seen) do seen[key] = nil end
        seenCount = 0
        -- A new fight: synergies that are ready again leave the box until you take them again.
        local nowS = GetFrameTimeSeconds()
        for index = #synOrder, 1, -1 do
            local name = synOrder[index]
            if synergies[name] <= nowS then
                synergies[name] = nil
                table.remove(synOrder, index)
            end
        end
    end
    TT.RefreshTimers()
end

-- Events only while the box is on (off means off); the proc events only while "Your sets" is on.
local function Listen(want)
    if want == listening then return end
    TT.FeedOff(NAME .. "Combat", "combat")
    TT.FeedOff(NAME .. "Worn", "worn")
    TT.FeedOff(NAME .. "Proc", "playerHit")
    TT.FeedOff(NAME .. "Effect", "playerEffect")
    listening = want
    if want >= 1 then
        TT.Feed(NAME .. "Combat", "combat", OnCombat)
        TT.Feed(NAME .. "Worn", "worn", OnWornChanged)
        setsDirty = true
    end
    if want == 2 then
        TT.Feed(NAME .. "Proc", "playerHit", OnCombatEvent)
        TT.Feed(NAME .. "Effect", "playerEffect", OnEffect)
    end
end

local function OnMoveStop()
    local sv = TT.SV()
    local cx, cy = GuiRoot:GetCenter()
    sv.timersX, sv.timersY = zo_round(win:GetLeft() - cx), zo_round(win:GetTop() - cy)
end

local function Build()
    local T = TT.Theme
    win = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    win:SetClampedToScreen(true)
    win:SetWidth(WIDTH)
    win:SetHeight(100)
    win:SetHandler("OnMoveStop", OnMoveStop)
    -- The window itself is never scaled (so its place on screen stays put); the box inside it is.
    box = WINDOW_MANAGER:CreateControl(NAME .. "Box", win, CT_CONTROL)
    box:SetAnchor(TOPLEFT, win, TOPLEFT, 0, 0)
    box:SetDimensions(WIDTH, 100)
    hud = T.Hud(NAME, box)
    title = WINDOW_MANAGER:CreateControl(NAME .. "Title", box, CT_LABEL)
    title:SetFont(T.FONT_HEADER)
    T.Paint(title, T.VIOLET)
    title:SetText(GetString(SI_FURYSTANKTOOLS_TIMERS))
    title:SetAnchor(TOPLEFT, box, TOPLEFT, PAD + 2, PAD)
    bossHead = WINDOW_MANAGER:CreateControl(NAME .. "BossHead", box, CT_LABEL)
    bossHead:SetFont(TT.Theme.Font(LibFury.FONT_14))
    T.Paint(bossHead, T.MUTED)
    bossHead:SetText(GetString(SI_LIBFURY_BOX_DEBUFFS))   -- "Enemy debuffs", the name all role toolsets use
    setsHead = WINDOW_MANAGER:CreateControl(NAME .. "SetsHead", box, CT_LABEL)
    setsHead:SetFont(TT.Theme.Font(LibFury.FONT_14))
    T.Paint(setsHead, T.MUTED)
    setsHead:SetText(GetString(SI_LIBFURY_BOX_SETS))      -- "Set timers"
    synHead = WINDOW_MANAGER:CreateControl(NAME .. "SynHead", box, CT_LABEL)
    synHead:SetFont(TT.Theme.Font(LibFury.FONT_14))
    T.Paint(synHead, T.MUTED)
    synHead:SetText(GetString(SI_FURYSTANKTOOLS_SYNERGIES))
    box:SetHidden(true)
    local fragment = ZO_HUDFadeSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

function TT.RefreshTimers()
    local sv = TT.SV()
    Listen(sv.timersOn and (sv.timersSets and 2 or 1) or 0)
    TT.RefreshSynergyWatch()   -- the Synergies part needs the synergy watch, also with fight tracking off
    -- The Area taunt row needs the taunt bookkeeping: tell the taunt list when that changed.
    local wantArea = sv.timersOn and sv.timersArea
    wantArea = wantArea == true
    if wantArea ~= areaAsked then
        areaAsked = wantArea
        TT.RefreshTaunts()
    end
    if not win then
        if not (sv.timersOn or sv.moving) then return end
        Build()
    end
    local scale = sv.timersScale / 100
    box:SetScale(scale)
    win:SetWidth(WIDTH * scale)
    shownHeight = 0
    win:ClearAnchors()
    win:SetAnchor(TOPLEFT, GuiRoot, CENTER, sv.timersX, sv.timersY)
    win:SetMouseEnabled(sv.moving)
    win:SetMovable(sv.moving)
    hud.Set(sv.meterBg, sv.moving)
    local needed = sv.moving or (sv.timersOn and (not sv.timersCombatOnly or IsUnitInCombat("player")))
    if needed then StartLoop() else StopLoop() end
    Update()
end

-- True while this box is showing that part (LibFury.RoleBox: another role toolset's Enemy
-- debuffs or Set timers box stays away while this one shows the same thing).
local function Showing(part)
    local sv = TT.SV()
    return sv.timersOn == true and sv[part] == true and (IsUnitInCombat("player") or not sv.timersCombatOnly)
        and TT.RoleOk("timersTankOnly")
end

function TT.InitTimers()
    LibFury.RoleBox.Claim("debuffs", "tank", function() return Showing("timersBoss") end)
    LibFury.RoleBox.Claim("sets", "tank", function() return Showing("timersSets") end)
    TT.RefreshTimers()
end
