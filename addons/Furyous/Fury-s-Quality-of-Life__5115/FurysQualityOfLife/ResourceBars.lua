-- Fury's Quality of Life - resource bars (2026.12.12.01)
-- Idea from Bandits User Interface by secretrob and Hoft (credited on the ESOUI page and in the
-- README). Our own code.
--
-- Your own frame: class icon, character name and champion points (gold) on top; then health,
-- magicka and stamina, always in that order, each with "current / max" on the left and the
-- percent on the right; under them a thin bar for your progress to the next champion point
-- (below level 50: to the next level). With "Hide the game's resource bars" on, ours are the only
-- ones on screen. Nothing runs while it is off.

local QOL = FurysQualityOfLife

local NAME = QOL.name .. "Resources"
local PREFIX = "FurysQualityOfLife_Resources"

-- 2026.12.12.24 (Albert: "the attribute bars need to be 25% smaller"): every size is 3/4 of before.
local W = 315
local HEAD_H = 20
local BAR_H = 22
local GAP = 2
local PROGRESS_W, PROGRESS_H = 165, 5
local PROGRESS_ROW_H = 14

local POWERS = {
    { type = COMBAT_MECHANIC_FLAGS_HEALTH,  name = "Health",  top = ZO_ColorDef:New("C43A52"), bottom = ZO_ColorDef:New("9B1E36") },
    { type = COMBAT_MECHANIC_FLAGS_MAGICKA, name = "Magicka", top = ZO_ColorDef:New("1F63E0"), bottom = ZO_ColorDef:New("0B3AA8") },
    { type = COMBAT_MECHANIC_FLAGS_STAMINA, name = "Stamina", top = ZO_ColorDef:New("1FAE2C"), bottom = ZO_ColorDef:New("0F7A1A") },
}
local CP_GOLD = ZO_ColorDef:New("F2C94C")
local PROGRESS_FILL = ZO_ColorDef:New("B8B02A")
local PROGRESS_BACK = ZO_ColorDef:New("1A1922")
local WHITE = ZO_ColorDef:New("FFFFFF")

local piece, classIcon, nameLabel, progressIcon, progressFill
local bars = {}          -- power type -> bar
local listening = false
local gameHidden = false

local function Label(name, parent, size, align)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(QOL.Theme.Font("$(ANTIQUE_FONT)|" .. size .. "|soft-shadow-thick"))
    label:SetDrawLevel(5)
    if align then label:SetHorizontalAlignment(align) end
    QOL.Theme.Paint(label, WHITE)
    return label
end

local function Make()
    local T = QOL.Theme
    piece = QOL.HudPiece(PREFIX, { x = "resX", y = "resY", move = "resMove" }, { BOTTOM, BOTTOM, 0, -190 })
    local body = piece.body
    local height = HEAD_H + 3 * (BAR_H + GAP) + PROGRESS_ROW_H
    piece.win:SetDimensions(W, height)
    piece.DragFrom(body)
    T.Tip(piece.win, GetString(FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_RESOURCE))

    classIcon = WINDOW_MANAGER:CreateControl(PREFIX .. "Class", body, CT_TEXTURE)
    classIcon:SetDimensions(18, 18)
    classIcon:SetAnchor(TOPLEFT, body, TOPLEFT, 0, 0)
    nameLabel = Label(PREFIX .. "Name", body, 15)
    nameLabel:SetAnchor(LEFT, classIcon, RIGHT, 5, 0)
    T.Paint(nameLabel, T.TEXT)

    for i, power in ipairs(POWERS) do
        local bar = {}
        local y = HEAD_H + (i - 1) * (BAR_H + GAP)
        bar.control = WINDOW_MANAGER:CreateControl(PREFIX .. power.name, body, CT_CONTROL)
        bar.control:SetDimensions(W, BAR_H)
        bar.control:SetAnchor(TOPLEFT, body, TOPLEFT, 0, y)
        local frame = T.Rect(PREFIX .. power.name .. "Frame", bar.control, ZO_ColorDef:New("0A0A0F"), DL_BACKGROUND, 1)
        frame:SetAnchorFill(bar.control)
        local back = T.Rect(PREFIX .. power.name .. "Back", bar.control, T.VOID, DL_BACKGROUND, 2)
        back:SetAnchor(TOPLEFT, bar.control, TOPLEFT, 2, 2)
        back:SetAnchor(BOTTOMRIGHT, bar.control, BOTTOMRIGHT, -2, -2)
        bar.fill = WINDOW_MANAGER:CreateControl(PREFIX .. power.name .. "Fill", bar.control, CT_TEXTURE)
        bar.fill:SetDrawLayer(DL_BACKGROUND)
        bar.fill:SetDrawLevel(3)
        bar.fill:SetAnchor(TOPLEFT, back, TOPLEFT, 0, 0)
        bar.fill:SetHeight(BAR_H - 4)
        T.Fade(bar.fill, power.top, power.bottom)
        bar.width = W - 4
        bar.numbers = Label(PREFIX .. power.name .. "Numbers", bar.control, 14)
        bar.numbers:SetAnchor(LEFT, bar.control, LEFT, 9, 0)
        bar.percent = Label(PREFIX .. power.name .. "Percent", bar.control, 14, TEXT_ALIGN_RIGHT)
        bar.percent:SetAnchor(RIGHT, bar.control, RIGHT, -9, 0)
        bars[power.type] = bar
    end

    local progressY = HEAD_H + 3 * (BAR_H + GAP) + 1
    progressIcon = WINDOW_MANAGER:CreateControl(PREFIX .. "ProgressIcon", body, CT_TEXTURE)
    progressIcon:SetDimensions(14, 14)
    progressIcon:SetAnchor(TOPLEFT, body, TOPLEFT, 0, progressY)
    local progressBack = T.Rect(PREFIX .. "ProgressBack", body, PROGRESS_BACK, DL_BACKGROUND, 2)
    progressBack:SetDimensions(PROGRESS_W, PROGRESS_H)
    progressBack:SetAnchor(LEFT, progressIcon, RIGHT, 6, 0)
    progressFill = T.Rect(PREFIX .. "ProgressFill", body, PROGRESS_FILL, DL_BACKGROUND, 3)
    progressFill:SetHeight(PROGRESS_H)
    progressFill:SetAnchor(LEFT, progressBack, LEFT, 0, 0)
    local tip = WINDOW_MANAGER:CreateControl(PREFIX .. "ProgressTip", body, CT_CONTROL)
    tip:SetAnchor(TOPLEFT, progressIcon, TOPLEFT, 0, 0)
    tip:SetAnchor(BOTTOMRIGHT, progressBack, BOTTOMRIGHT, 0, 5)
    tip:SetMouseEnabled(true)
    T.Tip(tip, function()
        if CanUnitGainChampionPoints("player") then
            local need = GetNumChampionXPInChampionPoint(GetPlayerChampionPointsEarned())
            if not need then return GetString(FURYSQUALITYOFLIFE_CHAMPION_POINTS_ALL_EARNED) end
            return GetString(FURYSQUALITYOFLIFE_NEXT_CHAMPION_POINT) .. ZO_CommaDelimitNumber(GetPlayerChampionXP()) .. " / " .. ZO_CommaDelimitNumber(need) .. GetString(FURYSQUALITYOFLIFE_EXPERIENCE)
        end
        return GetString(FURYSQUALITYOFLIFE_NEXT_LEVEL) .. ZO_CommaDelimitNumber(GetUnitXP("player")) .. " / " .. ZO_CommaDelimitNumber(GetUnitXPMax("player")) .. GetString(FURYSQUALITYOFLIFE_EXPERIENCE)
    end)
    piece.DragFrom(tip)
end

------------------------------------------------------------------------------
-- Painting
------------------------------------------------------------------------------
local function PaintPower(powerType, current, max)
    local bar = bars[powerType]
    if not bar then return end
    if not current then current, max = GetUnitPower("player", powerType) end
    local pct = (max and max > 0) and zo_clamp(current / max, 0, 1) or 0
    bar.fill:SetWidth(zo_max(bar.width * pct, 0.01))
    bar.numbers:SetText(ZO_CommaDelimitNumber(current) .. " / " .. ZO_CommaDelimitNumber(max or 0))
    bar.percent:SetText(zo_round(pct * 100) .. "%")
end

local function PaintHead()
    local classId = GetUnitClassId("player")
    local icon = ZO_GetClassIcon(classId)
    classIcon:SetHidden(icon == nil)
    if icon then classIcon:SetTexture(icon) end
    local name = zo_strformat("<<1>>", GetUnitName("player"))
    if CanUnitGainChampionPoints("player") then
        name = name .. " " .. CP_GOLD:Colorize("(" .. GetPlayerChampionPointsEarned() .. ")")
    else
        name = name .. " " .. CP_GOLD:Colorize(GetString(FURYSQUALITYOFLIFE_LV_2) .. GetUnitLevel("player") .. ")")
    end
    nameLabel:SetText(name)
end

local function PaintProgress()
    local current, max
    if CanUnitGainChampionPoints("player") then
        progressIcon:SetTexture(ZO_GetChampionPointsIcon())
        current, max = GetPlayerChampionXP(), GetNumChampionXPInChampionPoint(GetPlayerChampionPointsEarned())
    else
        progressIcon:SetTexture(ZO_GetClassIcon(GetUnitClassId("player")))
        current, max = GetUnitXP("player"), GetUnitXPMax("player")
    end
    local pct = (max and max > 0) and zo_clamp(current / max, 0, 1) or 1
    progressFill:SetWidth(zo_max(PROGRESS_W * pct, 0.01))
end

local function PaintAll()
    PaintHead()
    for _, power in ipairs(POWERS) do PaintPower(power.type) end
    PaintProgress()
end

------------------------------------------------------------------------------
-- Events (only while it is on)
------------------------------------------------------------------------------
local function OnPower(_, _, _, powerType, value, max)
    PaintPower(powerType, value, max)
end

local function OnHead()
    PaintHead()
    PaintProgress()
end

local function Listen(on)
    if on == listening then return end
    listening = on
    local E = EVENT_MANAGER
    if on then
        E:RegisterForEvent(NAME, EVENT_POWER_UPDATE, OnPower)
        E:AddFilterForEvent(NAME, EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
        E:RegisterForEvent(NAME .. "Xp", EVENT_EXPERIENCE_UPDATE, PaintProgress)
        E:AddFilterForEvent(NAME .. "Xp", EVENT_EXPERIENCE_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
        E:RegisterForEvent(NAME, EVENT_CHAMPION_POINT_GAINED, OnHead)
        E:RegisterForEvent(NAME .. "Level", EVENT_LEVEL_UPDATE, OnHead)
        E:AddFilterForEvent(NAME .. "Level", EVENT_LEVEL_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
        E:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, PaintAll)
    else
        E:UnregisterForEvent(NAME, EVENT_POWER_UPDATE)
        E:UnregisterForEvent(NAME .. "Xp", EVENT_EXPERIENCE_UPDATE)
        E:UnregisterForEvent(NAME, EVENT_CHAMPION_POINT_GAINED)
        E:UnregisterForEvent(NAME .. "Level", EVENT_LEVEL_UPDATE)
        E:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
    end
end

function QOL.RefreshResourceBars()
    local sv = QOL.SV()
    local hide = sv.resBars and sv.resHideGame
    if hide or gameHidden then
        PLAYER_ATTRIBUTE_BARS_FRAGMENT:SetHiddenForReason(QOL.name, hide)
        gameHidden = hide
    end
    Listen(sv.resBars)
    if not sv.resBars then
        if piece then piece.Show(false) end
        return
    end
    if not piece then Make() end
    piece.Place()
    piece.body:SetMouseEnabled(piece.Moving())
    PaintAll()
    piece.Show(true)
end

function QOL.InitResourceBars()
    if QOL.SV().resBars then QOL.RefreshResourceBars() end
end
