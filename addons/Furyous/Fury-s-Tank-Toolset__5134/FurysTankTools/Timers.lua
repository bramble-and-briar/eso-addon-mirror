-- Fury's Tank Toolset - Timers box. A small box of its own: your debuffs on the boss with the time
-- left, and the timed effects you keep up.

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

local win, box, hud, title, bossHead, setsHead, synHead, grip
local SYNERGY_CD = 20            -- seconds: a player can take the same synergy once every 20 seconds
local synergies = {}             -- synergy name -> second it can be taken again
local synOrder = {}
local areaAsked = false          -- the taunt list was told the Area taunt row is on

-- Called by the fight details when you take a synergy.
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

-- Worn sets: which proc sets you wear and their cooldown, read again when your gear changes.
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

-- One worn piece, counted under its set (a perfected set under the plain set).
local function CountPiece(found, order, slot, link)
    local hasSet, setName, numBonuses, _, _, setId = GetItemLinkSetInfo(link, true)
    if not hasSet then return end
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

local function ReadSets()
    setsDirty = false
    local found, order = {}, {}
    for _, slot in ipairs(WORN_SLOTS) do
        local link = GetItemLink(BAG_WORN, slot)
        if link ~= "" then CountPiece(found, order, slot, link) end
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
                cd = every or cd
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

-- Drawing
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

-- Each row remembers what it shows; a control is only called when its value changed. Colors are
-- compared as the theme's own color objects, so another theme paints again.
local function ShowRow(index, y, text, info, fraction, color, infoColor)
    local T = TT.Theme
    local row = RowControls(index)
    infoColor = infoColor or T.TEXT
    if row.y ~= y then row.y = y; PlaceRow(row, y) end
    if row.shown ~= true then
        row.shown = true
        row.back:SetHidden(false)
        row.name:SetHidden(false)
        row.info:SetHidden(false)
    end
    if row.text ~= text then row.text = text; row.name:SetText(text) end
    if row.infoText ~= info then row.infoText = info; row.info:SetText(info) end
    if row.nameColor ~= T.TEXT then row.nameColor = T.TEXT; T.Paint(row.name, T.TEXT) end
    if row.infoColor ~= infoColor then row.infoColor = infoColor; T.Paint(row.info, infoColor) end
    local width = zo_floor((WIDTH - 2 * PAD - 52) * zo_clamp(fraction, 0, 1))
    if row.width ~= width then
        row.width = width
        row.fill:SetHidden(width < 1)
        row.fill:SetWidth(math.max(width, 1))
    end
    if row.color ~= color then row.color = color; T.Paint(row.fill, color) end
end

local function HideRows(from)
    for index = from, #rowControls do
        local row = rowControls[index]
        if row.shown ~= false then
            row.shown = false
            row.width = nil   -- the fill is hidden here too; the next ShowRow sets it again
            row.back:SetHidden(true)
            row.fill:SetHidden(true)
            row.name:SetHidden(true)
            row.info:SetHidden(true)
        end
    end
end

-- A section heading at y: placed and shown only when that changes. Update hides the unused ones.
local headUsed = {}
local headY = {}
local function PlaceHead(head, y)
    headUsed[head] = true
    if headY[head] ~= y then
        headY[head] = y
        head:ClearAnchors()
        head:SetAnchor(TOPLEFT, box, TOPLEFT, PAD + 2, y)
        head:SetHidden(false)
    end
end
local function HideUnusedHeads(...)
    for i = 1, select("#", ...) do
        local head = select(i, ...)
        if not headUsed[head] and headY[head] ~= false then
            headY[head] = false
            head:SetHidden(true)
        end
        headUsed[head] = nil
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
-- One kept pair of numbers per name instead of a new table per debuff per tick.
local pairsKept = {}
local function Pair(name, left, total)
    local p = pairsKept[name]
    if not p then
        p = {}
        pairsKept[name] = p
    end
    p[1], p[2] = left, total
    return p
end
local function ReadBoss(tag, now)
    for key in pairs(now_debuffs) do now_debuffs[key] = nil end
    local offBalance, immune
    for index = 1, GetNumBuffs(tag) do
        local rawName, started, ending, _, _, _, _, _, _, _, abilityId, _, byMe = GetUnitBuffInfo(tag, index)
        local name = TT.PlainName(rawName)
        if abilityId == OFF_BALANCE_IMMUNE_ID or name == OFF_BALANCE_IMMUNE then
            immune = Pair("\1immune", ending - now, ending - started)
        elseif name == OFF_BALANCE then
            offBalance = Pair("\1off", ending - now, ending - started)
        elseif byMe and Counts(name) then
            now_debuffs[name] = Pair(name, ending - now, ending - started)
        end
    end
    return offBalance, immune
end

local names, namesOf, namesAt = {}, nil, -1
local function BySeen(a, b) return seen[a] < seen[b] end

local function BossRows(sv, now, index, y)
    local T = TT.Theme
    local tag = TT.TargetUnit()
    PlaceHead(bossHead, y)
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
    -- the list in first-seen order, made again only when a new name was seen (or a new fight)
    if namesOf ~= seen or namesAt ~= seenCount then
        namesOf, namesAt = seen, seenCount
        names = {}
        for name in pairs(seen) do names[#names + 1] = name end
        table.sort(names, BySeen)
    end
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
            ShowRow(index, y, string.format(GetString(SI_FURYSTANKTOOLS_EFFECT_IMMUNE), OFF_BALANCE), Seconds(left), left / total, T.EDGE,
                T.MUTED)
        end
        index, y = index + 1, y + ROW_H
    end
    return index, y
end

local function SetRows(now, index, y)
    local T = TT.Theme
    if setsDirty then ReadSets() end
    PlaceHead(setsHead, y)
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

-- One row for the area taunt: how many of your mobs it would take now, or the seconds until the next
-- one is ready. Nothing to show while you hold no mob.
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

-- One row per synergy you took in this fight: ready, or the seconds until you can take it again.
local function SynergyRows(now, index, y)
    local T = TT.Theme
    if #synOrder == 0 then return index, y end
    PlaceHead(synHead, y)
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
    PlaceHead(bossHead, y)
    y = y + HEAD_H
    ShowRow(index, y, GetString(SI_FURYSTANKTOOLS_MAJOR_BREACH), "14.3", 0.7, T.SELECT); index, y = index + 1, y + ROW_H
    ShowRow(index, y, GetString(SI_FURYSTANKTOOLS_OFF_BALANCE_IMMUNE), "6.0", 0.4, T.EDGE, T.MUTED); index, y = index + 1, y + ROW_H
    PlaceHead(setsHead, y)
    y = y + HEAD_H
    ShowRow(index, y, GetString(SI_FURYSTANKTOOLS_EXAMPLE_SET), GetString(SI_FURYSTANKTOOLS_READY_2), 1, T.STRIPE, T.GOOD); index,
        y = index + 1, y + ROW_H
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
    if sv.moving then
        index, y = Example(index, y)
    else
        if sv.timersBoss then index, y = BossRows(sv, now, index, y) end
        if sv.timersArea then index, y = AreaRow(now, index, y) end
        if sv.timersSets then index, y = SetRows(now, index, y) end
        if sv.timersSynergies then index, y = SynergyRows(now, index, y) end
    end
    HideRows(index)
    HideUnusedHeads(bossHead, setsHead, synHead)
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
        namesAt = -1   -- the kept list of names is made again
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
    grip = LibFury.RoleBox.SizeGrip(T, win, { low = 60, high = 250, step = 5, topLeft = true,
        get = function() return TT.SV().timersScale end,
        set = function(size)
            TT.SV().timersScale = size
            TT.RefreshTimers()
        end })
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
    grip:SetHidden(not sv.moving)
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
