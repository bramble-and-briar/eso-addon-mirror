-- Lethal PVP Insights - Proc Timers
-- An on-screen list of the procs THIS character has right now, with their cooldowns ("ready" in green):
--   * proc sets you wear whose active bonus says "once every X seconds" (the cooldown is read from the
--     game's own set text, so new sets work without changes); the timer starts when the proc hits
--   * charges: Molten Whip (Seething Fury, ready at 3) and Merciless Resolve / Grim Focus / Relentless Focus
--   * Class Flourish (scribing) on classes where it has a cooldown (Warden 8 s, Necromancer 3 s)
-- When something becomes ready, an optional alert (on screen and / or in chat).
local PDI = PVPDataInsight
local P = {}
PDI.Procs = P

local EM = EVENT_MANAGER
local NS = "LPIProcs"
local MIN_CD = 3                       -- shorter "once every" effects are not worth a timer
local MAX_ROWS = 12

-- stack procs: { skill names that enable it, buff that counts the stacks, stacks needed, max }
local STACKS = {
    { label = "Molten Whip", skills = { ["molten whip"] = true }, buff = "seething fury", need = 3, max = 3 },
    { label = "Merciless Resolve", skills = { ["merciless resolve"] = true }, buff = "merciless resolve", need = 5, max = 10 },
    { label = "Grim Focus", skills = { ["grim focus"] = true }, buff = "grim focus", need = 5, max = 10 },
    { label = "Relentless Focus", skills = { ["relentless focus"] = true }, buff = "relentless focus", need = 4, max = 10 },
}
-- Class Flourish cooldowns (the scribing signature script; classes without a cooldown are not listed)
local FLOURISH_CD = { [4] = 8, [5] = 3 }      -- Warden, Necromancer
-- proc names that differ from the set name (learned with /lpi procs learn): [proc name] = set name
P.ALIASES = { ["earthquake"] = "sellistrix" }
-- proc sets whose cooldown is known here (used when the set's text gives none LPI can read):
-- need = pieces for the proc; fade = the cooldown starts when this buff on you ends, not when it procs
P.KNOWN_SETS = {
    ["mechanical acuity"] = { cd = 25, need = 5, fade = "mechanical acuity" },   -- crit stacks, then 25 s lockout
    ["sellistrix"]        = { cd = 6,  need = 2 },
    ["dark convergence"]  = { cd = 25, need = 5 },
}

P.items = {}                           -- current list: { kind, key, label, cd, readyAt, ... }
P.byName = {}                          -- [lower proc / set name] = item
local learnUntil = 0

local function cfg()
    local s = PDI.sv.settings
    s.procs = s.procs or {}
    local c = s.procs
    if c.mode == nil then c.mode = "off" end       -- off | pvp | all (off by default)
    -- 1.12.7: off by default (1.12.0-1.12.6 switched it on for everyone), and a new default position
    if not c.v2 then
        c.v2 = true
        if c.mode == "all" then c.mode = "off" end
        c.x, c.y = nil, nil
    end
    if c.alert == nil then c.alert = "screen" end   -- off | screen | chat | both
    if c.locked == nil then c.locked = false end
    if c.alertSize == nil then c.alertSize = 36 end    -- font size of the on-screen "READY" alert
    return c
end

local function norm(s)
    s = string.lower(zo_strformat("<<1>>", s or ""))
    return zo_strtrim((s:gsub("^perfected ", "")))
end

local function now() return GetFrameTimeSeconds() end

-- "once every 10 seconds", "once every 1 minute"
local function parseCooldown(text)
    -- the game colours numbers in set texts: "once every |cffffff10|r seconds"
    local t = string.lower((text or ""):gsub("|[cC]%x%x%x%x%x%x", ""):gsub("|[rR]", ""))
    t = t:gsub("%s+", " ")
    local n, unit = t:match("once every (%d+%.?%d*) (%a+)")
    n = tonumber(n)
    if not n then return nil end
    if unit:find("^minute") then n = n * 60 end
    return n
end

---------------------------------------------------------------------------
-- What this character has
---------------------------------------------------------------------------
local WORN_SLOTS = {}
for _, k in ipairs({ "EQUIP_SLOT_HEAD", "EQUIP_SLOT_NECK", "EQUIP_SLOT_CHEST", "EQUIP_SLOT_SHOULDERS", "EQUIP_SLOT_MAIN_HAND",
    "EQUIP_SLOT_OFF_HAND", "EQUIP_SLOT_WAIST", "EQUIP_SLOT_LEGS", "EQUIP_SLOT_FEET", "EQUIP_SLOT_RING1", "EQUIP_SLOT_RING2",
    "EQUIP_SLOT_HAND", "EQUIP_SLOT_BACKUP_MAIN", "EQUIP_SLOT_BACKUP_OFF" }) do
    if _G[k] then WORN_SLOTS[#WORN_SLOTS + 1] = _G[k] end
end

local function wornProcSets()
    local out, seen = {}, {}
    P.skipped = {}
    for _, slot in ipairs(WORN_SLOTS) do
        local link = GetItemLink(BAG_WORN, slot)
        if link and link ~= "" then
            local hasSet, setName, numBonuses, numNormal, _, setId, numPerfected = GetItemLinkSetInfo(link, true)
            if hasSet and not seen[setId or setName] then
                seen[setId or setName] = true
                local have = (numNormal or 0) + (numPerfected or 0)
                local found = false
                for b = 1, numBonuses or 0 do
                    local numRequired, desc, isPerfectedBonus = GetItemLinkSetBonusInfo(link, true, b)
                    local active
                    if isPerfectedBonus then active = (numPerfected or 0) >= (numRequired or 99)
                    else active = have >= (numRequired or 99) end
                    local cd = active and parseCooldown(desc)
                    local known = P.KNOWN_SETS[norm(setName)]
                    if cd and cd >= MIN_CD and not (known and known.fade) then
                        local name = zo_strformat("<<1>>", setName):gsub("^Perfected ", "")
                        out[#out + 1] = { kind = "set", key = norm(name), label = name, cd = cd }
                        found = true
                        break
                    end
                end
                local known = P.KNOWN_SETS[norm(setName)]
                if not found and known and have >= known.need then
                    local name = zo_strformat("<<1>>", setName):gsub("^Perfected ", "")
                    out[#out + 1] = { kind = "set", key = norm(name), label = name, cd = known.cd, fade = known.fade }
                    found = true
                end
                if not found then
                    P.skipped[#P.skipped + 1] = string.format("%s (%d worn): no active bonus with a cooldown",
                        zo_strformat("<<1>>", setName), have)
                end
            end
        end
    end
    return out
end

-- slotted skills on both bars: [lower name] = true, and crafted (scribed) ability ids
local function slottedSkills()
    local names, crafted = {}, {}
    local cats = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }
    for _, cat in ipairs(cats) do
        if cat then
            for slot = 3, 8 do
                local ok, id = pcall(GetSlotBoundId, slot, cat)
                if ok and id and id > 0 then
                    local okT, ty = pcall(GetSlotType, slot, cat)
                    if okT and ACTION_TYPE_CRAFTED_ABILITY and ty == ACTION_TYPE_CRAFTED_ABILITY then
                        crafted[#crafted + 1] = { id = id, slot = slot, cat = cat }
                        local okA, aid = pcall(GetAbilityIdForCraftedAbilityId, id)
                        if okA and aid then names[norm(GetAbilityName(aid))] = true end
                    else
                        names[norm(GetAbilityName(id))] = true
                    end
                end
            end
        end
    end
    return names, crafted
end

-- the scribed skill with the Class Flourish (formerly Class Mastery) signature script, if any
local function flourishSkill(crafted)
    if not GetCraftedAbilityActiveScriptIds or not GetCraftedAbilityScriptDisplayName then return nil end
    for _, c in ipairs(crafted) do
        local ok, a, b, d = pcall(GetCraftedAbilityActiveScriptIds, c.id)
        if ok then
            for _, sid in ipairs({ a, b, d }) do
                local okN, n = pcall(GetCraftedAbilityScriptDisplayName, sid)
                n = okN and string.lower(zo_strformat("<<1>>", n or "")) or ""
                if n:find("class flourish") or n:find("class mastery") then
                    local okA, aid = pcall(GetAbilityIdForCraftedAbilityId, c.id)
                    return okA and aid and norm(GetAbilityName(aid)) or nil
                end
            end
        end
    end
end

function P:Rebuild()
    local old = {}
    for _, it in ipairs(self.items) do old[it.kind .. ":" .. it.key] = it end
    local items = {}
    for _, s in ipairs(wornProcSets()) do items[#items + 1] = s end
    local names, crafted = slottedSkills()
    for _, st in ipairs(STACKS) do
        for n in pairs(st.skills) do
            if names[n] then
                items[#items + 1] = { kind = "stack", key = st.buff, label = st.label, need = st.need, max = st.max }
                break
            end
        end
    end
    local cd = FLOURISH_CD[GetUnitClassId("player")]
    local fl = cd and flourishSkill(crafted)
    if fl then items[#items + 1] = { kind = "skill", key = fl, label = "Class Flourish", cd = cd } end
    -- keep running timers when the list is rebuilt (bar swap, gear change)
    self.byName = {}
    for _, it in ipairs(items) do
        local o = old[it.kind .. ":" .. it.key]
        if o then it.readyAt, it.stacks, it.wasReady, it.buffOn = o.readyAt, o.stacks, o.wasReady, o.buffOn end
        if it.kind ~= "stack" then self.byName[it.key] = it end
    end
    self.items = items
    self:Refresh()
end

---------------------------------------------------------------------------
-- Procs happening
---------------------------------------------------------------------------
local function start(it)
    local t = now()
    if (it.readyAt or 0) > t then return end         -- ticks of a running proc don't restart it
    it.readyAt = t + it.cd
    it.wasReady = false
end

local function findItem(name)
    local key = norm(name)
    local it = P.byName[key] or P.byName[P.ALIASES[key] or ""]
    if it then return it end
    -- "Maarselok" (proc) vs "Maarselok" (set), "Rush of Agony" ...: one name contains the other
    for k, v in pairs(P.byName) do
        if v.kind == "set" and #key >= 5 and (k:find(key, 1, true) or key:find(k, 1, true)) then return v end
    end
end

local LEARN_SKIP = {}
local function onCombat(_, result, isError, abilityName, _, _, _, sourceType, _, _, _, _, _, _, _, _, abilityId)
    if isError or not abilityName or abilityName == "" then return end
    local it = findItem(abilityName)
    if it and it.kind == "set" and not it.fade then start(it); return end
    if learnUntil > now() then
        local n = zo_strformat("<<1>>", abilityName)
        if not LEARN_SKIP[n] then
            LEARN_SKIP[n] = true
            PDI.Msg(string.format("|c999999proc? %s (id %s)|r", n, tostring(abilityId)))
        end
    end
end

-- Class Flourish: its cooldown starts when the scribed skill is cast
local function onSlotUsed(_, slot)
    local ok, id = pcall(GetSlotBoundId, slot)
    if not ok or not id or id == 0 then return end
    local okT, ty = pcall(GetSlotType, slot)
    local name
    if okT and ACTION_TYPE_CRAFTED_ABILITY and ty == ACTION_TYPE_CRAFTED_ABILITY then
        local okA, aid = pcall(GetAbilityIdForCraftedAbilityId, id)
        name = okA and aid and GetAbilityName(aid)
    else
        name = GetAbilityName(id)
    end
    local it = name and P.byName[norm(name)]
    if it and it.kind == "skill" then start(it) end
end

local function readStacks()
    local found = {}
    for i = 1, GetNumBuffs("player") do
        local name, _, _, _, stacks = GetUnitBuffInfo("player", i)
        if name and name ~= "" then
            local k = norm(name)
            found[k] = math.max(found[k] or 0, (stacks and stacks > 0) and stacks or 1)
        end
    end
    return found
end

---------------------------------------------------------------------------
-- The list on screen
---------------------------------------------------------------------------
local WM = WINDOW_MANAGER
local function shownHere()
    local m = cfg().mode
    if m == "off" then return false end
    if m == "pvp" then return PDI.InPvPArea() end
    return true
end

function P:CreateWindow()
    if self.win then return end
    local c = cfg()
    local win = WM:CreateTopLevelWindow("LPI_ProcTimers")
    win:SetDimensions(220, 30)
    win:SetClampedToScreen(true)
    win:SetMouseEnabled(true)
    win:SetMovable(not c.locked)
    if c.x and c.y then win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, c.x, c.y)
    else win:SetAnchor(CENTER, GuiRoot, CENTER, GuiRoot:GetWidth() * 0.25, 0) end   -- 75% across, mid height
    win:SetHandler("OnMoveStop", function(w) cfg().x, cfg().y = w:GetLeft(), w:GetTop() end)
    local bg = WM:CreateControl("LPI_ProcTimersBG", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetCenterColor(0, 0, 0, 0.45)
    bg:SetEdgeColor(0.88, 0.41, 0.31, 0.6)
    bg:SetEdgeTexture("", 1, 1, 1)
    self.bg = bg
    self.rows = {}
    for i = 1, MAX_ROWS do
        local name = WM:CreateControl("LPI_ProcTimersName" .. i, win, CT_LABEL)
        name:SetFont("ZoFontGameMedium")
        name:SetAnchor(TOPLEFT, win, TOPLEFT, 8, 4 + (i - 1) * 22)
        local val = WM:CreateControl("LPI_ProcTimersVal" .. i, win, CT_LABEL)
        val:SetFont("ZoFontGameMedium")
        val:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        val:SetAnchor(TOPRIGHT, win, TOPRIGHT, -8, 4 + (i - 1) * 22)
        self.rows[i] = { name = name, val = val }
    end
    self.win = win
    -- shown with the normal HUD only (not in menus)
    local frag = ZO_SimpleSceneFragment:New(win)
    self.fragment = frag
    HUD_SCENE:AddFragment(frag)
    HUD_UI_SCENE:AddFragment(frag)
end

local function alert(text)
    local m = cfg().alert
    if m == "off" then return end
    if m ~= "chat" and PDI.PvPTools and PDI.PvPTools.ShowScreenAlert then
        PDI.PvPTools.ShowScreenAlert(text, 0.4, 1, 0.4, 1.5, cfg().alertSize)
    end
    if m == "chat" or m == "both" then PDI.Msg("|c66FF66" .. text .. "|r") end
end

function P:Refresh()
    if not self.win then return end
    local show = shownHere() and #self.items > 0
    self.win:SetAlpha(show and 1 or 0)
    self.win:SetMouseEnabled(show)
    if not show then return end
    local t = now()
    local stacks = readStacks()
    for i, row in ipairs(self.rows) do
        local it = self.items[i]
        if it then
            local ready, val
            local active = false
            if it.kind == "stack" then
                local n = stacks[it.key] or 0
                ready = n >= it.need
                val = ready and "ready" or string.format("%d/%d", n, it.need)
            elseif it.fade and (stacks[it.fade] or 0) > 0 then
                -- the buff is on you (Mechanical Acuity's crit stacks): the cooldown starts when it ends
                it.buffOn, active, ready = true, true, false
                val = string.format("active %d", stacks[it.fade])
            else
                if it.fade and it.buffOn then
                    it.buffOn = false
                    it.readyAt = t + it.cd
                end
                local left = (it.readyAt or 0) - t
                ready = left <= 0
                val = ready and "ready" or (left >= 10 and string.format("%d s", math.ceil(left)) or string.format("%.1f s", left))
            end
            if ready and it.wasReady == false then alert(it.label .. " READY") end
            it.wasReady = ready
            row.name:SetText(it.label)
            row.name:SetColor(ready and 0.4 or 0.85, ready and 1 or 0.85, ready and 0.4 or 0.85, 1)
            row.val:SetText(val)
            if active then row.val:SetColor(1, 0.85, 0.3, 1)
            else row.val:SetColor(ready and 0.4 or 1, ready and 1 or 0.6, ready and 0.4 or 0.2, 1) end
            row.name:SetHidden(false); row.val:SetHidden(false)
        else
            row.name:SetHidden(true); row.val:SetHidden(true)
        end
    end
    -- as wide as the longest name + its value ("Black Gem Monstrosity  ready"), so they never overlap
    local w = 0
    for i = 1, math.min(#self.items, MAX_ROWS) do
        local row = self.rows[i]
        w = math.max(w, row.name:GetTextWidth() + row.val:GetTextWidth())
    end
    self.win:SetDimensions(math.max(160, w + 36), 8 + math.min(#self.items, MAX_ROWS) * 22)
end

---------------------------------------------------------------------------
function P:Init()
    cfg()
    self:CreateWindow()
    local rebuildSoon = function() zo_callLater(function() P:Rebuild() end, 300) end
    EM:RegisterForEvent(NS, EVENT_PLAYER_ACTIVATED, rebuildSoon)
    EM:RegisterForEvent(NS .. "Worn", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, rebuildSoon)
    EM:AddFilterForEvent(NS .. "Worn", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)   -- worn gear only
    for _, ev in ipairs({ "EVENT_ACTION_SLOTS_FULL_UPDATE", "EVENT_ACTION_SLOT_UPDATED", "EVENT_ACTIVE_WEAPON_PAIR_CHANGED",
                          "EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED", "EVENT_SKILL_BUILD_SELECTION_UPDATED" }) do
        if _G[ev] then EM:RegisterForEvent(NS .. ev, _G[ev], rebuildSoon) end
    end
    EM:RegisterForEvent(NS .. "Combat", EVENT_COMBAT_EVENT, onCombat)
    EM:AddFilterForEvent(NS .. "Combat", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    EM:RegisterForEvent(NS .. "Used", EVENT_ACTION_SLOT_ABILITY_USED, onSlotUsed)
    EM:RegisterForUpdate(NS .. "Tick", 100, function() P:Refresh() end)
end

-- /lpi procs : what is tracked;  /lpi procs learn : print your proc names for 30 s (for names LPI doesn't match)
function P:Slash(arg)
    if arg == "learn" then
        learnUntil = now() + 30
        PDI.Msg("For 30 s, every ability name you hit with is listed - send the proc names LPI misses to the author.")
        return
    end
    self:Rebuild()
    for _, line in ipairs(self.skipped or {}) do PDI.Msg("|c999999Proc timers - not tracked: " .. line .. "|r") end
    if #self.items == 0 then PDI.Msg("Proc timers: nothing found on this character.") return end
    for _, it in ipairs(self.items) do
        PDI.Msg(string.format("Proc timers: %s (%s)", it.label,
            it.kind == "stack" and ("ready at " .. it.need .. " stacks") or (it.cd .. " s cooldown")))
    end
end

function P:GetOptions()
    return {
        { type = "header", name = "Proc Timers" },
        {
            type = "description",
            text = "A list of the procs this character has, with their cooldowns - |c66FF66ready|r in green. " ..
                "LPI finds them by itself: proc sets you wear (the cooldown is read from the set's text), " ..
                "Molten Whip and Merciless Resolve charges, and Class Flourish (Warden, Necromancer). " ..
                "Drag the list to move it.",
        },
        {
            type = "dropdown", name = "Show the proc list",
            choices = { "Off", "In PvP areas", "Everywhere" }, choicesValues = { "off", "pvp", "all" },
            getFunc = function() return cfg().mode end,
            setFunc = function(v) cfg().mode = v; P:Refresh() end,
        },
        {
            type = "dropdown", name = "When a proc is ready",
            choices = { "Nothing", "On screen", "In chat", "On screen and in chat" },
            choicesValues = { "off", "screen", "chat", "both" },
            getFunc = function() return cfg().alert end,
            setFunc = function(v) cfg().alert = v end,
            disabled = function() return cfg().mode == "off" end,
        },
        {
            type = "slider", name = "Ready alert text size", min = 14, max = 72, step = 2,
            tooltip = "Size of the on-screen \"... READY\" text.",
            getFunc = function() return cfg().alertSize end,
            setFunc = function(v) cfg().alertSize = v end,
            disabled = function() return cfg().mode == "off" or cfg().alert == "off" or cfg().alert == "chat" end,
        },
        {
            type = "button", name = "Show a preview", width = "half",
            tooltip = "Shows the on-screen ready alert at this size.",
            func = function() PDI.PvPTools.ShowScreenAlert("Maarselok READY", 0.4, 1, 0.4, 2, cfg().alertSize) end,
            disabled = function() return cfg().mode == "off" or cfg().alert == "off" or cfg().alert == "chat" end,
        },
        {
            type = "checkbox", name = "Lock the list in place",
            getFunc = function() return cfg().locked end,
            setFunc = function(v) cfg().locked = v; if P.win then P.win:SetMovable(not v) end end,
            disabled = function() return cfg().mode == "off" end,
        },
        {
            type = "description",
            text = function()
                if #P.items == 0 then return "|c999999Found on this character: nothing yet.|r" end
                local t = {}
                for _, it in ipairs(P.items) do t[#t + 1] = it.label end
                return "Found on this character: |cFFFFFF" .. table.concat(t, ", ") .. "|r"
            end,
        },
    }
end
