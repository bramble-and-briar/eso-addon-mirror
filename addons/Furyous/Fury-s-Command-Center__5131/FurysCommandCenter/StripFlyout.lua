-- The list that opens under a grouped button of the strip. See Strip.lua.

local CC = FurysCommandCenter
local T = CC.Theme
local I = CC.stripInner
local FALLBACK_GLYPH, LEVEL_COLOR, AddonMenu, Button = I.FALLBACK_GLYPH, I.LEVEL_COLOR, I.AddonMenu, I.Button
local ClickHint = I.ClickHint

-- The grouped strip (Settings > Addons > Fury's Command Center > The strip > "One icon per addon"; off
-- until turned on).
local BUILTIN_GLYPH = "EsoUI/Art/MainMenu/menuBar_character_up.dds"   -- the Command Center's own tiles: you

-- The hover list
local FLY_W, FLY_ROW, FLY_MOST = 440, 30, 8
local fly, flyOwner
local flyRows = {}

-- Is the cursor over this control (or within `pad` of it)?
local function Over(control, pad)
    local x, y = GetUIMousePosition()
    return x >= control:GetLeft() - pad and x <= control:GetRight() + pad
        and y >= control:GetTop() - pad and y <= control:GetBottom() + pad
end

local function HideFlyout()
    if not fly or fly:IsHidden() then return end
    EVENT_MANAGER:UnregisterForUpdate("FurysCommandCenterFly")
    fly:SetHidden(true)
    flyOwner = nil
end

local function FlyClicked(self)
    local tile = self:GetParent().furyTile
    HideFlyout()
    CC.RunTile(tile)
end

local function FlyButtonEntered(self)
    local tile = self:GetParent().furyTile
    local tip = tile.action and tile.action.tip or CC.TileTip(tile)
    T.ShowTipAt(self, (tip and tip ~= "") and tip or zo_strformat(GetString(SI_FURYSCOMMANDCENTER_OPENS_NAME), tile.name), LEFT, self,
        RIGHT,
        8, 0)
end

local function FlyRow(i)
    local row = flyRows[i]
    if row then return row end
    row = WINDOW_MANAGER:CreateControl("FurysCommandCenterFlyRow" .. i, fly, CT_CONTROL)
    row:SetDimensions(FLY_W - 24, FLY_ROW)
    row:SetAnchor(TOPLEFT, fly, TOPLEFT, 12, 40 + (i - 1) * FLY_ROW)
    local icon = WINDOW_MANAGER:CreateControl("$(parent)Icon", row, CT_TEXTURE)
    icon:SetDimensions(20, 20)
    icon:SetAnchor(LEFT, row, LEFT, 0, 0)
    local word = WINDOW_MANAGER:CreateControl("$(parent)Word", row, CT_LABEL)
    word:SetFont(T.FONT_SMALL)
    word:SetAnchor(LEFT, icon, RIGHT, 4, 0)
    local button = T.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual("$(parent)Do", row, "ZO_DefaultButton"))
    button:SetDimensions(72, 26)
    button:SetAnchor(RIGHT, row, RIGHT, 0, 0)
    button:SetHandler("OnClicked", FlyClicked)
    button:SetHandler("OnMouseEnter", FlyButtonEntered)
    button:SetHandler("OnMouseExit", T.HideTip)
    local text = WINDOW_MANAGER:CreateControl("$(parent)Text", row, CT_LABEL)
    text:SetFont(T.FONT_BODY)
    T.Paint(text, T.TEXT)
    text:SetAnchor(LEFT, row, LEFT, 86, 0)
    text:SetAnchor(RIGHT, row, RIGHT, -80, 0)
    text:SetMaxLineCount(1)
    text:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.furyIcon, row.furyWord, row.furyDo, row.furyTextLabel = icon, word, button, text
    flyRows[i] = row
    return row
end

local function BuildFlyout()
    fly = WINDOW_MANAGER:CreateTopLevelWindow("FurysCommandCenterFly")
    fly:SetHidden(true)
    fly:SetMouseEnabled(true)
    fly:SetClampedToScreen(true)
    fly:SetDrawTier(DT_HIGH)
    fly:SetWidth(FLY_W)
    local bg = WINDOW_MANAGER:CreateControl("$(parent)Bg", fly, CT_BACKDROP)
    bg:SetAnchorFill(fly)
    bg:SetEdgeTexture("", 1, 1, 1, 0)
    bg:SetCenterColor(T.PANEL.r, T.PANEL.g, T.PANEL.b, 0.96)
    bg:SetEdgeColor(T.EDGE:UnpackRGBA())
    local name = WINDOW_MANAGER:CreateControl("$(parent)Name", fly, CT_LABEL)
    name:SetFont(T.FONT_HEADER)
    T.Paint(name, T.BLUE)
    name:SetAnchor(TOPLEFT, fly, TOPLEFT, 12, 10)
    local state = WINDOW_MANAGER:CreateControl("$(parent)State", fly, CT_LABEL)
    state:SetFont(T.FONT_SMALL)
    state:SetAnchor(TOPRIGHT, fly, TOPRIGHT, -12, 13)
    local foot = WINDOW_MANAGER:CreateControl("$(parent)Foot", fly, CT_LABEL)
    foot:SetFont(T.FONT_SMALL)
    T.Paint(foot, T.MUTED)
    foot:SetAnchor(BOTTOMLEFT, fly, BOTTOMLEFT, 12, -8)
    foot:SetWidth(FLY_W - 24)
    fly.furyName, fly.furyState, fly.furyFoot = name, state, foot
end

local function FillFlyout(entry)
    local lines = I.GroupLines(entry)
    local needs, worst = I.GroupCount(entry)
    fly.furyName:SetText(entry.name)
    if needs > 0 then
        fly.furyState:SetText(needs == 1 and (GetString(SI_FURYSCOMMANDCENTER_N1_NEEDS_YOU))
            or zo_strformat(GetString(SI_FURYSCOMMANDCENTER_N_NEED_YOU), tostring(needs)))
        T.Paint(fly.furyState, LEVEL_COLOR[worst] or T.WARN)
    else
        fly.furyState:SetText(#CC.CardTiles(entry) > 0 and (GetString(SI_FURYSCOMMANDCENTER_ALL_CLEAR)) or "")
        T.Paint(fly.furyState, T.GOOD)
    end
    local shown = zo_min(#lines, FLY_MOST)
    for i = 1, zo_max(shown, #flyRows) do
        local row = FlyRow(i)
        local line = lines[i]
        if i > shown then
            row:SetHidden(true)
        else
            local level = CC.LEVEL[line.level]
            row.furyTile = line.tile
            row.furyIcon:SetTexture(level.icon)
            T.Paint(row.furyIcon, level.color)
            row.furyWord:SetText(level.word)
            T.Paint(row.furyWord, level.color)
            row.furyTextLabel:SetText(CC.TileLine(line.tile))
            row.furyDo:SetText(CC.ActionName(line.tile))
            row:SetHidden(false)
        end
    end
    local hint = ClickHint(entry)
    if #lines > shown then
        hint = zo_strformat(GetString(SI_FURYSCOMMANDCENTER_AND_N_MORE_IN_THE_COMMAND_CENTER_WINDOW), tostring(#lines - shown), hint)
    end
    fly.furyFoot:SetText(hint)
    fly:SetHeight(40 + shown * FLY_ROW + 10 + fly.furyFoot:GetTextHeight() + 8)
end

local function ShowFlyout(button)
    if not fly then BuildFlyout() end
    T.HideTip()
    flyOwner = button
    FillFlyout(button.furyEntry)
    fly:ClearAnchors()
    if CC.saved.across then
        fly:SetAnchor(TOPLEFT, button, BOTTOMLEFT, -4, 6)
    else
        fly:SetAnchor(TOPLEFT, button, TOPRIGHT, 6, -4)
    end
    fly:SetHidden(false)
    -- it stays while the cursor is on the icon or on the list (the small gap between them counts)
    EVENT_MANAGER:RegisterForUpdate("FurysCommandCenterFly", 150, function()
        if not flyOwner or I.strip:IsHidden() or flyOwner:IsHidden() or not (Over(flyOwner, 8) or Over(fly, 8)) then
            HideFlyout()
        end
    end)
end

local function GroupButton(entry)
    local button, new = Button("group:" .. entry.name, entry.builtin and BUILTIN_GLYPH or entry.glyph or FALLBACK_GLYPH)
    button.furyEntry = entry
    button.furyGroup = true
    if not new then return button end
    button:SetHandler("OnClicked", function(self, mouse)
        local entry = self.furyEntry
        HideFlyout()
        if IsShiftKeyDown() or (mouse == MOUSE_BUTTON_INDEX_RIGHT and (entry.menu or not entry.settings)) then
            AddonMenu(self, entry)
        elseif mouse == MOUSE_BUTTON_INDEX_RIGHT then
            entry.settings()
        else
            entry.open()
        end
    end)
    button:SetHandler("OnMouseEnter", ShowFlyout)
    return button
end

I.HideFlyout, I.GroupButton = HideFlyout, GroupButton
