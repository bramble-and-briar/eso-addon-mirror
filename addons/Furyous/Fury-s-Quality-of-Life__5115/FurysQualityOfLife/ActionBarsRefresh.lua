-- Both bars: the game's own bar hidden or not, the redraw several times a second, and turning the feature on and off.
-- See ActionBars.lua.

local QOL = FurysQualityOfLife
local I = QOL.barsInner
local FIRST, ULT, BARS, SIZE, GAP, PTS_W, rows, Paint = I.FIRST, I.ULT, I.BARS, I.SIZE, I.GAP, I.PTS_W, I.rows, I.Paint
local Make, Seen, HideOnce, TextOnce, RefreshSkills = I.Make, I.Seen, I.HideOnce, I.TextOnce, I.RefreshSkills
local RefreshUltimate, RefreshQuickslot = I.RefreshUltimate, I.RefreshQuickslot

local UPDATE_NAME = QOL.name .. "ActionBars"
-- Timer look. "current" is the look the bar always had.
local TIMER_LOOKS = {
    current = { size = 22 },
    bright  = { size = 22, color = ZO_ColorDef:New(1, 0.95, 0, 1), pill = true },
    big     = { size = 28 },
    corner  = { size = 16, corner = true },
}

-- The bar grew PTS_W on the right for the points. Its saved place is still the center of the old
-- width, so your bar's left edge stays where you put it.
local function SavedCenterX(sv)
    return sv.barX + PTS_W / 2
end

-- Your ultimate points, once for both bars (it is the same number on both).
local function RefreshPoints(power, anyUltimate)
    local seen = Seen(I.points)
    local show = QOL.SV().barUltPoints and anyUltimate
    if show then TextOnce(seen, "power", I.points.value, tostring(power)) end
    HideOnce(seen, "valueHidden", I.points.value, not show)
    HideOnce(seen, "captionHidden", I.points.caption, not show)
end

-- The game's own buttons, so a hidden game bar can't show its hover tips through ours.
local function GameButtons()
    local list = {}
    for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        for index = FIRST, ULT do
            local button = ZO_ActionBar_GetButton(index, bar)
            if button then list[#list + 1] = button end
        end
    end
    local quickButton = ZO_ActionBar_GetButton(nil, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
    if quickButton then list[#list + 1] = quickButton end
    return list
end

-- Every part of the game's bar that answers the mouse (skill buttons, the weapon swap button
-- and the rest), remembered the first time so they can be given back as they were.
local gameMouse = {}

local function SetGameMouse(control, hide)
    -- some of the game's bar parts have empty child slots, so skip those
    if not control then return end
    if gameMouse[control] == nil then gameMouse[control] = control:IsMouseEnabled() end
    if gameMouse[control] then control:SetMouseEnabled(not hide) end
    for i = 1, control:GetNumChildren() do
        local child = control:GetChild(i)
        if child then SetGameMouse(child, hide) end
    end
end

-- `quick` is the ten-times-a-second call. It only keeps the game's bar invisible (the game fades it
-- back in by itself). Walking every part of the game's bar to switch its mouse off is done when the
-- setting is applied and then once a second, not ten times a second.
local MOUSE_EVERY_MS = 1000
local mouseAt = 0

local function HideGameBar(hide, quick)
    -- the game fades its own bar in and out, so this is set again on every refresh
    ZO_ActionBar1:SetAlpha(hide and 0 or 1)
    if quick then
        local now = GetFrameTimeMilliseconds()
        if now - mouseAt < MOUSE_EVERY_MS and now >= mouseAt then return end
    end
    mouseAt = GetFrameTimeMilliseconds()
    -- The once-a-second check only switches off the parts found the first time (about 250 of them),
    -- without walking the whole game bar again to find them.
    if quick and hide and next(gameMouse) then
        for control, wasOn in pairs(gameMouse) do
            if wasOn then control:SetMouseEnabled(false) end
        end
        return
    end
    -- invisible parts still answer the mouse (and show their tips through ours)
    SetGameMouse(ZO_ActionBar1, hide)
    for _, button in ipairs(GameButtons()) do
        if button.button then SetGameMouse(button.button, hide) end
    end
end

local arrowRow = false          -- the row the arrow points at (false: not placed yet)
local specialShown = false      -- a special bar (werewolf...) is in the top row

local function Refresh()
    if not I.body or I.body:IsHidden() then return end
    local sv = QOL.SV()
    local power = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE)
    local current = GetActiveHotbarCategory()
    local activeRow = nil
    local anyUltimate = false
    -- A special bar the game swaps in (werewolf form, Volendrung and other temporary weapon bars, the
    -- wisp in Lucent Citadel) shows in the top row while it is up, and the back row hides; when it
    -- ends, both rows come back. Before, both rows stayed on your normal skills, dimmed.
    local special = current ~= HOTBAR_CATEGORY_PRIMARY and current ~= HOTBAR_CATEGORY_BACKUP
    if special then
        special = false
        for index = FIRST, ULT do
            if IsSlotUsed(index, current) then
                special = true
                break
            end
        end
    end
    if special ~= specialShown then
        specialShown = special
        for i = 1, 5 do rows[2][i].control:SetHidden(special) end
        rows[2].ult.control:SetHidden(special)
    end
    for r, bar in ipairs(BARS) do
        if special then
            if r == 1 then bar = current end
        end
        if not (special and r == 2) then
            local active = bar == current
            if active then activeRow = r end
            -- hover tips follow the bar a row shows
            for i = 1, 5 do rows[r][i].bar = bar end
            rows[r].ult.bar = bar
            RefreshSkills(r, bar, active)
            if RefreshUltimate(r, bar, active, power) then anyUltimate = true end
        end
    end
    RefreshPoints(power, anyUltimate)
    -- the arrow points at the bar you are on (a special bar is in the top row); Moved only when you
    -- change bars
    if activeRow ~= arrowRow then
        arrowRow = activeRow
        if activeRow then
            I.arrow:ClearAnchors()
            I.arrow:SetAnchor(LEFT, I.body, TOPLEFT, SIZE + GAP - 2, rows[activeRow].y + SIZE / 2)
            I.arrow:SetHidden(false)
        else
            I.arrow:SetHidden(true)
        end
    end
    RefreshQuickslot()
    if sv.barHideGame then HideGameBar(true, true) end
end

local gameBarHidden = false

local stylesWatched = false

function QOL.RefreshActionBars()
    local sv = QOL.SV()
    -- Picking another skill style (or any collectible change) looks styles up again. Only once Skill
    -- bars is on (it was listening with the feature off).
    if sv.barWidget and not stylesWatched then
        stylesWatched = true
        ZO_COLLECTIBLE_DATA_MANAGER:RegisterCallback("OnCollectibleUpdated", QOL.ClearSkillStyles)
        ZO_COLLECTIBLE_DATA_MANAGER:RegisterCallback("OnCollectionUpdated", QOL.ClearSkillStyles)
    end
    EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
    -- give the game's bar back once we no longer hide it
    if gameBarHidden and not (sv.barWidget and sv.barHideGame) then
        HideGameBar(false)
        gameBarHidden = false
    end
    if not sv.barWidget then
        if I.body then
            I.body:SetHidden(true)
            I.win:SetMouseEnabled(false)
            -- Stop the animations; they start again when the bar comes back
            local function Stop(slot)
                if slot.loop then
                    slot.loop.timeline:Stop()
                    slot.loop:SetHidden(true)
                end
                if slot.seen then slot.seen.toggleOn, slot.seen.ultLoop = nil, nil end
            end
            local function StopRow(row)
                for i = 1, 5 do Stop(row[i]) end
                Stop(row.ult)
            end
            StopRow(rows[1])
            StopRow(rows[2])
        end
        return
    end
    if not I.win then Make() end
    I.win:ClearAnchors()
    I.win:SetAnchor(CENTER, GuiRoot, BOTTOM, SavedCenterX(sv), sv.barY)
    I.win:SetScale((sv.barScale or 100) / 100)
    I.win:SetMovable(sv.barMove)
    I.win:SetMouseEnabled(sv.barMove)
    I.hud.Set(false, sv.barMove)
    -- hover tips on our slots, always (while moving, a drag on a slot moves the bar)
    I.quick.control:SetMouseEnabled(true)
    for r = 1, 2 do
        for i = 1, 5 do rows[r][i].control:SetMouseEnabled(true) end
        rows[r].ult.control:SetMouseEnabled(true)
    end
    I.body:SetHidden(false)
    I.quick.control:SetHidden(not sv.barQuickslot)
    -- Timer look, and skill styles looked up again (the switch may have changed)
    QOL.ClearSkillStyles()
    local look = TIMER_LOOKS[sv.barTimerLook] or TIMER_LOOKS.current
    local function Look(slot)
        slot.timer:SetFont(QOL.Theme.Font("$(ANTIQUE_FONT)|" .. look.size .. "|thick-outline"))
        slot.timer:ClearAnchors()
        if look.corner then
            slot.timer:SetAnchor(TOPLEFT, slot.control, TOPLEFT, 5, 2)
        else
            slot.timer:SetAnchor(CENTER, slot.control, CENTER, 0, 0)
        end
        Paint(slot.timer, look.color or QOL.Theme.TEXT)
        slot.pill:SetHidden(not look.pill)
        if slot.seen then slot.seen.texture = nil end   -- set the icon again (styles on or off)
    end
    Look(I.quick)
    for r = 1, 2 do
        for i = 1, 5 do Look(rows[r][i]) end
        Look(rows[r].ult)
    end
    -- the game shows and hides key labels itself when you rebind, so ours fade instead
    local keyAlpha = sv.barKeys and 1 or 0
    I.quick.key:SetAlpha(keyAlpha)
    for i = 1, 5 do rows[2][i].key:SetAlpha(keyAlpha) end
    rows[2].ult.key:SetAlpha(keyAlpha)
    gameBarHidden = sv.barHideGame
    mouseAt = 0   -- walk the game's bar on the next refresh
    EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, 100, Refresh)
    Refresh()
end

function QOL.InitActionBars()
    QOL.RefreshActionBars()
end
