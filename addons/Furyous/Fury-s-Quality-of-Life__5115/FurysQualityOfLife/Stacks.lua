-- Fury's Quality of Life - stack tracker
-- Idea from the Stack Tracker of Combat Metronome by Darianopolis and barny (credited in the
-- settings, README and ESOUI page). Our own code.
--
-- One small row per class stack you turned on: a square box per stack that lights up with the
-- skill's icon, filling in from the bottom as the stack comes in, framed gold when all are full.
-- A row shows while its skill is slotted on either bar (or while you have stacks). Optional:
-- the time left as a number and as a bar, a warning (red, pulsing, a sound) when it is about to
-- run out, and a pulse or a sound when the stacks are full. Movable and sizable.

local QOL = FurysQualityOfLife

local NAME = QOL.name .. "Stacks"
local PREFIX = "FurysQualityOfLife_Stacks"
local FIRST = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1  -- the first skill slot (3)

local SIZE = 30                                       -- one box
local GAP = 5
local ROW_GAP = 6
local BORDER = 2
local TIMER_W = 44
local BAR_H = 4                                       -- the timer bar under a row
local MOST = 5                                        -- the most boxes a row can have
local FILL_MS = 180                                   -- how long a new stack takes to fill in

-- Sounds the stack tracker can play: { SOUNDS key, name in the settings }.
QOL.STACK_SOUNDS = {
    { "ABILITY_ULTIMATE_READY", GetString(SI_LIBFURY_W_ULTIMATE_READY) },
    { "NEW_NOTIFICATION", GetString(SI_FURYSQUALITYOFLIFE_NOTIFICATION) },
    { "DUEL_START", GetString(SI_FURYSQUALITYOFLIFE_DUEL_HORN) },
    { "QUEST_COMPLETED", GetString(SI_FURYSQUALITYOFLIFE_QUEST_COMPLETE) },
}

-- The stacks we know. `buffs` and `abilities` give the most stacks for that buff or that
-- slotted skill (Relentless Focus fires at 4, the other Grim Focus morphs at 5).
local TRACKERS = {
    { key = "Crux", field = "stackCrux", color = "GOOD", most = 3,
      icon = "/esoui/art/icons/class_buff_arcanist_crux.dds",
      buffs = { [184220] = 3 } },                                     -- slotted: any skill that names crux
    { key = "BA", field = "stackBA", color = "BLUE", most = 4,
      icon = "/esoui/art/icons/ability_sorcerer_bound_armaments.dds",
      buffs = { [203447] = 4 }, abilities = { [24165] = 4 } },
    { key = "MW", field = "stackMW", color = "ORANGE", most = 3,
      icon = "/esoui/art/icons/ability_dragonknight_001_b.dds",
      buffs = { [122658] = 3 }, abilities = { [20805] = 3 } },
    { key = "GF", field = "stackGF", color = "BAD", most = 5,
      icon = "/esoui/art/icons/ability_nightblade_005.dds",
      buffs = { [122585] = 5, [122586] = 5, [122587] = 4 },
      abilities = { [61902] = 5, [61919] = 5, [61927] = 4 } },
    { key = "FS", field = "stackFS", color = "VIOLET", most = 2, wraps = true,   -- the 3rd cast is the big one
      icon = "/esoui/art/icons/ability_necromancer_001.dds",
      buffs = { [114131] = 2, [117638] = 2, [117625] = 2 },
      abilities = { [114108] = 2, [123683] = 2, [123685] = 2, [117637] = 2, [123718] = 2,
                    [123719] = 2, [117624] = 2, [123699] = 2, [123704] = 2 } },
    { key = "FI", field = "stackFI", color = "GOOD", most = 1, single = true,    -- the next cast is the big one
      icon = "/esoui/art/icons/ability_warden_014_a.dds",
      buffs = { [91416] = 1 }, abilities = { [86027] = 1 } },
}

local win
local inCombat = false
local running = false

local function Paint(control, color)
    control:SetColor(color:UnpackRGBA())
end

------------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------------

-- A square box: a frame, a dark inside, and the skill's icon that fills it in from the bottom
-- when the stack is there (a faint copy shows while it is empty).
local function MakeBox(name, parent, x, iconFile)
    local T = QOL.Theme
    local d = {}
    d.control = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    d.control:SetDimensions(SIZE, SIZE)
    d.control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, 0)
    d.frame = T.Rect(name .. "Frame", d.control, T.EDGE, DL_BACKGROUND, 1)
    d.frame:SetAnchorFill(d.control)
    local back = T.Rect(name .. "Back", d.control, T.VOID, DL_BACKGROUND, 2)
    back:SetAnchor(TOPLEFT, d.control, TOPLEFT, BORDER, BORDER)
    back:SetAnchor(BOTTOMRIGHT, d.control, BOTTOMRIGHT, -BORDER, -BORDER)
    d.ghost = WINDOW_MANAGER:CreateControl(name .. "Ghost", d.control, CT_TEXTURE)
    d.ghost:SetAnchor(TOPLEFT, d.control, TOPLEFT, BORDER, BORDER)
    d.ghost:SetAnchor(BOTTOMRIGHT, d.control, BOTTOMRIGHT, -BORDER, -BORDER)
    d.ghost:SetDrawLevel(3)
    d.ghost:SetDesaturation(1)
    d.ghost:SetAlpha(0.18)
    d.icon = WINDOW_MANAGER:CreateControl(name .. "Icon", d.control, CT_TEXTURE)
    d.icon:SetDrawLevel(4)
    d.icon:SetHidden(true)
    d.inner = SIZE - 2 * BORDER
    d.file = nil
    return d
end

local function SetIcon(d, iconFile)
    if d.file ~= iconFile then
        d.file = iconFile
        d.icon:SetTexture(iconFile)
        d.ghost:SetTexture(iconFile)
    end
end

-- How much of a box is lit: 0 (empty) to 1 (full), from the bottom up.
local function SetLevel(d, level)
    if level <= 0 then
        d.icon:SetHidden(true)
        return
    end
    local height = zo_max(1, zo_round(d.inner * level))
    d.icon:ClearAnchors()
    d.icon:SetAnchor(BOTTOMLEFT, d.control, BOTTOMLEFT, BORDER, -BORDER)
    d.icon:SetDimensions(d.inner, height)
    d.icon:SetTextureCoords(0, 1, 1 - height / d.inner, 1)
    d.icon:SetHidden(false)
end

local function PaintBox(d, color, lit)
    if lit then Paint(d.frame, color) else Paint(d.frame, QOL.Theme.EDGE) end
end

local function MakeRow(t)
    local T = QOL.Theme
    local name = PREFIX .. t.key
    local row = {}
    row.control = WINDOW_MANAGER:CreateControl(name, win, CT_CONTROL)
    row.control:SetHeight(SIZE)
    row.holder = WINDOW_MANAGER:CreateControl(name .. "Boxes", row.control, CT_CONTROL)
    row.holder:SetDimensions(MOST * (SIZE + GAP), SIZE)
    row.holder:SetAnchor(TOPLEFT, row.control, TOPLEFT, 0, 0)
    row.boxes = {}
    -- 2026.12.23.06: only as many boxes as this tracker can ever show (it made five for each)
    for n = 1, t.most do row.boxes[n] = MakeBox(name .. "Box" .. n, row.holder, (n - 1) * (SIZE + GAP)) end
    row.timer = WINDOW_MANAGER:CreateControl(name .. "Timer", row.control, CT_LABEL)
    row.timer:SetFont(QOL.Theme.Font("$(ANTIQUE_FONT)|18|thick-outline"))
    row.timer:SetDimensions(TIMER_W, SIZE)
    row.timer:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    row.timer:SetHidden(true)
    -- the timer bar under the boxes: a dark track and a fill that shrinks as time runs out
    row.track = T.Rect(name .. "Track", row.control, T.VOID, DL_BACKGROUND, 1)
    row.track:SetHeight(BAR_H)
    row.track:SetHidden(true)
    row.bar = T.Rect(name .. "Bar", row.control, T.GOOD, DL_BACKGROUND, 2)
    row.bar:SetHeight(BAR_H)
    row.bar:SetHidden(true)
    row.filling = {}
    return row
end

local function OnMoveStop()
    local sv = QOL.SV()
    local x = win:GetCenter()
    local cx = GuiRoot:GetCenter()
    sv.stackX, sv.stackY = zo_round(x - cx), zo_round(win:GetTop() - GuiRoot:GetBottom())
end

local hud
local function Make()
    win = WINDOW_MANAGER:CreateTopLevelWindow(PREFIX)
    win:SetDimensions(MOST * (SIZE + GAP) + TIMER_W, SIZE)
    win:SetClampedToScreen(true)
    win:SetHandler("OnMoveStop", OnMoveStop)
    -- 2026.12.23.06 (full review B11): a row is made the first time it has something to show
    -- (Layout). All six class rows were made at login, about 188 controls, though a character
    -- shows one.
    for _, t in ipairs(TRACKERS) do
        t.count, t.ending, t.shown = 0, 0, 0
    end
    -- 1.0.19: while it is unlocked, the shared "Unlocked: drag to move" frame (LibFury, T.Hud)
    local moveBox = WINDOW_MANAGER:CreateControl(PREFIX .. "MoveBox", win, CT_CONTROL)
    moveBox:SetAnchor(TOPLEFT, win, TOPLEFT, -4, -4)
    moveBox:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, 4, 4)
    hud = QOL.Theme.Hud(PREFIX, moveBox)
    QOL.Theme.Tip(win, GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_STACK))
    -- only on the game screen, never in menus
    local fragment = ZO_HUDFadeSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

------------------------------------------------------------------------------
-- What is slotted, and what shows
------------------------------------------------------------------------------

-- The most stacks for the slotted morph, or 0 when none of its skills is slotted.
local function Slotted(t)
    local most = 0
    for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        for index = FIRST, FIRST + 4 do
            local abilityId = QOL.SlotAbility(index, bar)
            if t.abilities then
                if t.abilities[abilityId] then
                    most = t.abilities[abilityId]
                    t.slottedIcon = GetAbilityIcon(abilityId)
                end
            elseif QOL.MentionsCrux(abilityId) then
                most = t.most
            end
        end
    end
    return most
end

local function PlayKey(key)
    local sound = SOUNDS[key]
    if sound then PlaySound(sound) end
end

local function Seconds(left)
    if left >= 10 then return string.format("%d", zo_floor(left)) end
    return string.format("%.1f", left)
end

local function Layout()
    local sv = QOL.SV()
    local T = QOL.Theme
    local y = 0
    local any = false
    for _, t in ipairs(TRACKERS) do
        local row = t.row
        local show = sv[t.field] and (sv.stackMove or t.count > 0 or t.slotted > 0)
        if show and sv.stackCombat and not (inCombat or sv.stackMove) then show = false end
        if show and not row then
            row = MakeRow(t)
            t.row = row
        end
        if row then row.control:SetHidden(not show) end
        if show then
            any = true
            local most = t.buffMost or (t.slotted > 0 and t.slotted) or t.most
            local count = zo_min(t.count, most)
            row.most = most
            local width = most * (SIZE + GAP) - GAP
            row.width = width
            row.control:SetWidth(width + GAP + TIMER_W)
            row.control:ClearAnchors()
            row.control:SetAnchor(TOP, win, TOP, (GAP + TIMER_W) / 2, y)
            row.timer:ClearAnchors()
            row.timer:SetAnchor(LEFT, row.control, LEFT, width + GAP, 0)
            row.track:ClearAnchors()
            row.track:SetAnchor(TOPLEFT, row.control, TOPLEFT, 0, SIZE + 2)
            row.track:SetWidth(width)
            row.bar:ClearAnchors()
            row.bar:SetAnchor(TOPLEFT, row.control, TOPLEFT, 0, SIZE + 2)
            Paint(row.bar, T[t.color])
            row.seen = nil   -- the 30-times-a-second pass below sends everything once more
            y = y + SIZE + ROW_GAP
            if sv.stackBar then y = y + BAR_H + 2 end
            local color = T[t.color]
            if count >= most then color = T.GOLD end
            local iconFile = t.icon
            if t.abilities and t.slottedIcon and t.key ~= "FI" then iconFile = t.slottedIcon end
            for n = 1, #row.boxes do
                local d = row.boxes[n]
                d.control:SetHidden(n > most)
                SetIcon(d, iconFile)
                PaintBox(d, color, n <= count)
                if n <= count and n > t.shown then
                    row.filling[n] = GetFrameTimeMilliseconds()
                    SetLevel(d, 0)
                elseif n > count then
                    row.filling[n] = nil
                    SetLevel(d, 0)
                elseif not row.filling[n] then
                    SetLevel(d, 1)
                end
            end
            row.holder:SetAlpha(1)
            t.shown = count
        end
    end
    win:SetHeight(zo_max(SIZE, y - ROW_GAP))
    return any
end

-- 1.0.10: what the pass below last sent to a row, so a row that looks the same sends nothing.
local function Seen(row)
    local seen = row.seen
    if not seen then
        seen = {}
        row.seen = seen
    end
    return seen
end

local function HideOnce(seen, key, control, hidden)
    if seen[key] == hidden then return end
    seen[key] = hidden
    control:SetHidden(hidden)
end

local function PaintOnce(seen, key, control, color)
    if seen[key] == color then return end
    seen[key] = color
    Paint(control, color)
end

local function AlphaOnce(seen, key, control, alpha)
    if seen[key] == alpha then return end
    seen[key] = alpha
    control:SetAlpha(alpha)
end

-- Fills, timers and pulses, while anything shows.
local function Tick()
    local sv = QOL.SV()
    local T = QOL.Theme
    local nowMs = GetFrameTimeMilliseconds()
    local now = GetFrameTimeSeconds()
    local wave = 0.6 + 0.4 * math.cos(nowMs / 120)
    for _, t in ipairs(TRACKERS) do
        local row = t.row
        if row and not row.control:IsHidden() then
            local seen = Seen(row)
            for n = 1, #row.boxes do
                local start = row.filling[n]
                if start then
                    local level = (nowMs - start) / FILL_MS
                    if level >= 1 then
                        level = 1
                        row.filling[n] = nil
                    end
                    SetLevel(row.boxes[n], level)
                end
            end
            local left = t.ending - now
            local timed = t.count > 0 and t.ending > 0 and left > 0
            local warning = timed and sv.stackWarn and left <= sv.stackWarnSec
            if sv.stackBar and timed and t.length and t.length > 0 then
                local share = zo_min(1, left / t.length)
                local barWidth = zo_max(1, zo_round(row.width * share))
                if seen.barWidth ~= barWidth then
                    seen.barWidth = barWidth
                    row.bar:SetWidth(barWidth)
                end
                if warning then PaintOnce(seen, "barColor", row.bar, T.BAD) else PaintOnce(seen, "barColor", row.bar, T[t.color]) end
                HideOnce(seen, "trackHidden", row.track, false)
                HideOnce(seen, "barHidden", row.bar, false)
            else
                HideOnce(seen, "trackHidden", row.track, true)
                HideOnce(seen, "barHidden", row.bar, true)
            end
            if sv.stackTimer and timed then
                -- the number is written again only when the figure on screen changes
                local step = left >= 10 and zo_floor(left) or -zo_floor(left * 10 + 0.5) - 1
                if seen.step ~= step then
                    seen.step = step
                    row.timer:SetText(Seconds(left))
                end
                if warning then
                    PaintOnce(seen, "timerColor", row.timer, T.BAD)
                    AlphaOnce(seen, "timerAlpha", row.timer, wave)
                else
                    PaintOnce(seen, "timerColor", row.timer, T.TEXT)
                    AlphaOnce(seen, "timerAlpha", row.timer, 1)
                end
                HideOnce(seen, "timerHidden", row.timer, false)
            else
                HideOnce(seen, "timerHidden", row.timer, true)
            end
            if warning and not t.warned then
                t.warned = true
                if sv.stackWarnSound then PlayKey(sv.stackSound) end
            end
            -- a pulse while full, or while about to run out
            if (sv.stackFullPulse and t.count >= (row.most or t.most)) or warning then
                AlphaOnce(seen, "holderAlpha", row.holder, wave)
            else
                AlphaOnce(seen, "holderAlpha", row.holder, 1)
            end
        end
    end
end

local function Refresh()
    local sv = QOL.SV()
    local on = false
    for _, t in ipairs(TRACKERS) do
        if sv[t.field] then on = true end
    end
    if not on then
        if win then
            win:SetHidden(true)
            win:SetMouseEnabled(false)
            -- the game screen shows the window again by itself: with every tracker off no row may be left on it
            for _, t in ipairs(TRACKERS) do
                if t.row and t.row.control then t.row.control:SetHidden(true) end
            end
        end
        if running then
            EVENT_MANAGER:UnregisterForUpdate(NAME)
            running = false
        end
        return
    end
    if not win then Make() end
    win:ClearAnchors()
    win:SetAnchor(TOP, GuiRoot, BOTTOM, sv.stackX, sv.stackY)
    win:SetScale((sv.stackScale or 100) / 100)
    win:SetMovable(sv.stackMove)
    win:SetMouseEnabled(sv.stackMove)
    hud.Set(false, sv.stackMove)
    local any = Layout()
    win:SetHidden(not any)
    if any and not running then
        EVENT_MANAGER:RegisterForUpdate(NAME, 33, Tick)
        running = true
    elseif not any and running then
        EVENT_MANAGER:UnregisterForUpdate(NAME)
        running = false
    end
end

------------------------------------------------------------------------------
-- Keeping count
------------------------------------------------------------------------------

local function Count(t, buffId, stacks)
    if t.single then return 1 end
    stacks = stacks or 0
    if t.wraps and stacks > t.buffs[buffId] then return 0 end
    return stacks
end

local function SetCount(t, count, buffId, ending, started)
    local was = t.count
    if ending and started and ending > started then t.length = ending - started end
    t.count = count
    t.buffMost = count > 0 and t.buffs[buffId] or nil
    if ending ~= t.ending then t.warned = false end
    t.ending = ending or 0
    local most = t.buffMost or t.most
    if count >= most and was < most and QOL.SV().stackFullSound then PlayKey(QOL.SV().stackSound) end
end

local function Scan()
    for _, t in ipairs(TRACKERS) do
        t.count, t.ending, t.buffMost = 0, 0, nil
        t.slottedIcon = nil
        t.slotted = Slotted(t)
    end
    for i = 1, GetNumBuffs("player") do
        local _, started, ending, _, stacks, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", i)
        for _, t in ipairs(TRACKERS) do
            if t.buffs[abilityId] then
                t.count = Count(t, abilityId, stacks)
                t.buffMost = t.buffs[abilityId]
                if ending > started then
                    t.ending = ending
                    t.length = ending - started
                else
                    t.ending = 0
                end
            end
        end
    end
end

local function OnSlots()
    if not win then return end
    for _, t in ipairs(TRACKERS) do
        t.slottedIcon = nil
        t.slotted = Slotted(t)
    end
    Refresh()
end

local function OnCombat(_, combat)
    inCombat = combat
    Refresh()
end

local registered = {}

local function Watch(t, on)
    for buffId in pairs(t.buffs) do
        local name = NAME .. buffId
        if on and not registered[name] then
            EVENT_MANAGER:RegisterForEvent(name, EVENT_EFFECT_CHANGED,
                function(_, changeType, _, _, _, started, ending, stackCount)
                    if changeType == EFFECT_RESULT_FADED then
                        SetCount(t, 0, buffId, 0)
                    else
                        local timed = 0
                        if ending > started then timed = ending end
                        SetCount(t, Count(t, buffId, stackCount), buffId, timed, started)
                    end
                    Refresh()
                end)
            EVENT_MANAGER:AddFilterForEvent(name, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, buffId,
                REGISTER_FILTER_UNIT_TAG, "player")
            registered[name] = true
        elseif not on and registered[name] then
            EVENT_MANAGER:UnregisterForEvent(name, EVENT_EFFECT_CHANGED)
            registered[name] = nil
        end
    end
end

local listening = false

function QOL.RefreshStacks()
    local sv = QOL.SV()
    local on = false
    for _, t in ipairs(TRACKERS) do
        Watch(t, sv[t.field])
        if sv[t.field] then on = true end
    end
    if on and not listening then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, OnCombat)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED, OnSlots)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, OnSlots)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOT_UPDATED, OnSlots)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
            inCombat = IsUnitInCombat("player")
            Scan()
            Refresh()
        end)
        listening = true
    elseif not on and listening then
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ACTION_SLOT_UPDATED)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
        listening = false
    end
    if on then
        if not win then Make() end
        inCombat = IsUnitInCombat("player")
        Scan()
    end
    Refresh()
end

-- Plays the chosen sound once, for the settings' Try button.
function QOL.TryStackSound()
    PlayKey(QOL.SV().stackSound)
end

function QOL.InitStacks()
    local sv = QOL.SV()
    -- 0.6.29 test builds had a crux bar of its own: carry it over to the crux row
    if sv.cruxBar ~= nil then
        if sv.cruxBar then sv.stackCrux = true end
        if sv.cruxMove then sv.stackMove = true end
        sv.cruxBar, sv.cruxMove, sv.cruxX, sv.cruxY = nil, nil, nil, nil
    end
    QOL.RefreshStacks()
end
