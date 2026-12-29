GoldCap = GoldCap or {}
local GoldCap = GoldCap

local BASE_HEIGHT_NO_LOOT = 178
local LOOT_BOX_TOP_Y = 194
local LOOT_BOX_PADDING_Y = 5
local LOOT_ROW_HEIGHT = 18
local MAX_LOOT_ROWS = 10

local function CreateLootRow(parentBox, index)
    local rowName = parentBox:GetName() .. "Row" .. index
    local row = WINDOW_MANAGER:CreateControl(rowName, parentBox, CT_CONTROL)
    local yOffset = LOOT_BOX_PADDING_Y + (index - 1) * LOOT_ROW_HEIGHT
    row:SetHeight(LOOT_ROW_HEIGHT)
    row:SetAnchor(TOPLEFT, parentBox, TOPLEFT, 8, yOffset)
    row:SetAnchor(TOPRIGHT, parentBox, TOPRIGHT, -8, yOffset)
    row:SetHidden(true)

    local valueLabel = WINDOW_MANAGER:CreateControl(rowName .. "Value", row, CT_LABEL)
    valueLabel:SetFont("ZoFontGameSmall")
    valueLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    valueLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    valueLabel:SetAnchor(TOPRIGHT, row, TOPRIGHT, 0, 0)
    valueLabel:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, 0, 0)
    valueLabel:SetWidth(104)
    valueLabel:SetColor(0.85, 0.85, 0.85, 1)

    local itemLabel = WINDOW_MANAGER:CreateControl(rowName .. "Item", row, CT_LABEL)
    itemLabel:SetFont("ZoFontGameSmall")
    itemLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    itemLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    itemLabel:SetMaxLineCount(1)
    itemLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    itemLabel:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 0)
    itemLabel:SetAnchor(BOTTOMRIGHT, valueLabel, BOTTOMLEFT, -6, 0)

    row.itemLabel = itemLabel
    row.valueLabel = valueLabel
    return row
end

local function StyleTile(tile, centerRGBA, edgeRGBA, valueRGBA)
    local bg = tile:GetNamedChild("BG")
    bg:SetCenterColor(centerRGBA[1], centerRGBA[2], centerRGBA[3], centerRGBA[4])
    bg:SetEdgeTexture(nil, 1, 1, 1)
    bg:SetEdgeColor(edgeRGBA[1], edgeRGBA[2], edgeRGBA[3], edgeRGBA[4])

    local val = tile:GetNamedChild("Value")
    val:SetColor(valueRGBA[1], valueRGBA[2], valueRGBA[3], valueRGBA[4])
end

function GoldCap:InitUI()
    local win = GoldCapWindow
    self.window = win

    -- Style outer frame and divider
    local bg = win:GetNamedChild("BG")
    bg:SetCenterColor(0.05, 0.06, 0.08, 0.86)
    bg:SetEdgeTexture(nil, 1, 1, 1)
    bg:SetEdgeColor(0.42, 0.35, 0.18, 0.85)

    -- Style header buttons
    local function StyleHeaderButton(btn)
        btn:SetFont("ZoFontGameSmall")
        btn:SetNormalFontColor(0.80, 0.80, 0.80, 1)
        btn:SetMouseOverFontColor(1, 0.84, 0.25, 1)
        btn:SetPressedFontColor(1, 1, 1, 1)
    end
    StyleHeaderButton(win:GetNamedChild("PauseBtn"))
    StyleHeaderButton(win:GetNamedChild("ResetBtn"))

    win:GetNamedChild("DividerTop"):SetColor(1, 0.84, 0.25, 0.30)

    -- Style header & tile titles
    win:GetNamedChild("Title"):SetColor(1, 0.84, 0.25, 1)
    win:GetNamedChild("Timer"):SetColor(0.70, 0.72, 0.76, 1)

    win:GetNamedChild("PotentialTitle"):SetColor(0.95, 0.85, 0.45, 1)
    win:GetNamedChild("RawTitle"):SetColor(0.82, 0.84, 0.88, 1)
    win:GetNamedChild("RateTitle"):SetColor(0.62, 0.78, 0.70, 1)
    win:GetNamedChild("ItemsTitle"):SetColor(0.68, 0.72, 0.78, 1)

    -- Style 2x2 primary tiles
    StyleTile(
        win:GetNamedChild("PotentialTile"),
        { 0.11, 0.10, 0.08, 0.92 },
        { 0.75, 0.60, 0.20, 0.85 },
        { 1.00, 0.86, 0.30, 1.00 }
    )
    StyleTile(
        win:GetNamedChild("RawTile"),
        { 0.09, 0.10, 0.13, 0.92 },
        { 0.48, 0.50, 0.56, 0.75 },
        { 0.94, 0.94, 0.96, 1.00 }
    )
    StyleTile(
        win:GetNamedChild("RateTile"),
        { 0.08, 0.10, 0.10, 0.88 },
        { 0.24, 0.46, 0.35, 0.65 },
        { 0.40, 0.92, 0.62, 1.00 }
    )
    StyleTile(
        win:GetNamedChild("ItemsTile"),
        { 0.08, 0.09, 0.11, 0.88 },
        { 0.32, 0.34, 0.38, 0.65 },
        { 0.84, 0.86, 0.90, 1.00 }
    )

    -- Style Recent Loot section
    win:GetNamedChild("LootHeaderLeft"):SetColor(0.75, 0.78, 0.82, 1)
    win:GetNamedChild("LootHeaderRight"):SetColor(0.58, 0.60, 0.65, 1)

    local lootBox = win:GetNamedChild("RecentLootBox")
    local lootBoxBG = lootBox:GetNamedChild("BG")
    lootBoxBG:SetCenterColor(0.08, 0.09, 0.11, 0.90)
    lootBoxBG:SetEdgeTexture(nil, 1, 1, 1)
    lootBoxBG:SetEdgeColor(0.30, 0.32, 0.36, 0.70)
    lootBox:GetNamedChild("EmptyLabel"):SetColor(0.50, 0.52, 0.56, 1)

    -- Create reusable recent loot rows inside RecentLootBox
    self.lootRows = {}
    for i = 1, MAX_LOOT_ROWS do
        self.lootRows[i] = CreateLootRow(lootBox, i)
    end

    -- Restore saved position and lock state
    win:ClearAnchors()
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, self.sv.offsetX or 120, self.sv.offsetY or 120)
    win:SetMovable(not self.sv.locked)

    -- Prepare HUD fragment for optional HUD-only mode
    self.fragment = ZO_SimpleSceneFragment:New(win)
    self.fragment:SetConditional(function()
        return self.sv.shown
    end)
    self.fragmentAttached = false

    self:UpdateVisibilityMode()
    self:UpdateUI()
end

function GoldCap:UpdateVisibilityMode()
    if not self.window then
        return
    end

    local showInMenus = self.sv.showInMenus ~= false
    if showInMenus then
        if self.fragmentAttached and self.fragment then
            HUD_SCENE:RemoveFragment(self.fragment)
            HUD_UI_SCENE:RemoveFragment(self.fragment)
            self.fragmentAttached = false
        end
        self.window:SetHidden(not self.sv.shown)
    else
        if not self.fragmentAttached and self.fragment then
            HUD_SCENE:AddFragment(self.fragment)
            HUD_UI_SCENE:AddFragment(self.fragment)
            self.fragmentAttached = true
        end
        if self.fragment then
            self.fragment:Refresh()
        end
        local currentScene = SCENE_MANAGER and SCENE_MANAGER:GetCurrentScene()
        local isHudScene = (currentScene == HUD_SCENE or currentScene == HUD_UI_SCENE)
        if not isHudScene or not self.sv.shown then
            self.window:SetHidden(true)
        end
    end
end

function GoldCap:OnWindowMoveStop(control)
    self.sv.offsetX = math.floor(control:GetLeft() + 0.5)
    self.sv.offsetY = math.floor(control:GetTop() + 0.5)
end

function GoldCap:ResetWindowPosition()
    self.sv.offsetX = self.DEFAULTS.offsetX
    self.sv.offsetY = self.DEFAULTS.offsetY
    if self.window then
        self.window:ClearAnchors()
        self.window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, self.sv.offsetX, self.sv.offsetY)
    end
end

function GoldCap:SetShown(shown)
    self.sv.shown = shown and true or false
    self:UpdateVisibilityMode()
    self:UpdateUI()
end

function GoldCap:SetLocked(locked)
    self.sv.locked = locked and true or false
    if self.window then
        self.window:SetMovable(not self.sv.locked)
    end
end

local function FormatTileGold(amount)
    if math.abs(amount or 0) >= 1000000 then
        return GoldCap:FormatGoldCompact(amount) .. " g"
    end
    return GoldCap:FormatGold(amount) .. " g"
end

function GoldCap:UpdateUI()
    local win = self.window
    if not win then
        return
    end

    local t = self:GetTotals()

    -- Header timer, TTC warning & pause button
    local timerText = self:FormatDuration(t.elapsed)
    if t.isPaused then
        timerText = timerText .. " |cFF8844(Paused)|r"
        win:GetNamedChild("PauseBtn"):SetText("Play")
    else
        win:GetNamedChild("PauseBtn"):SetText("Pause")
    end
    if not self:IsTTCAvailable() then
        timerText = timerText .. " |cFF5555[No TTC]|r"
    end
    win:GetNamedChild("Timer"):SetText(timerText)

    -- 2x2 Primary stat tiles
    win:GetNamedChild("PotentialTitle"):SetText(self.sv.deductTraderFee and "Potential Gold (-8%)" or "Potential Gold")
    win:GetNamedChild("PotentialTile"):GetNamedChild("Value"):SetText(FormatTileGold(t.potentialTotal))
    win:GetNamedChild("RawTile"):GetNamedChild("Value"):SetText(FormatTileGold(t.vendorTotal))
    win:GetNamedChild("RateTile"):GetNamedChild("Value"):SetText(self:FormatGoldCompact(t.potentialPerHour) .. " g/hr")
    win:GetNamedChild("ItemsTile"):GetNamedChild("Value"):SetText(self:FormatGold(t.itemCount))

    -- Recent Loot section
    local showLootSection = self.sv.showRecentLoot and (self.sv.maxRecentLoot or 5) > 0
    local lootBox = win:GetNamedChild("RecentLootBox")
    win:GetNamedChild("LootHeaderLeft"):SetHidden(not showLootSection)
    win:GetNamedChild("LootHeaderRight"):SetHidden(not showLootSection)
    lootBox:SetHidden(not showLootSection)

    if showLootSection then
        local recent = self.sv.session.recentLoot or {}
        local maxRows = math.min(self.sv.maxRecentLoot or 5, MAX_LOOT_ROWS)
        local visibleRows = math.min(#recent, maxRows)

        lootBox:GetNamedChild("EmptyLabel"):SetHidden(visibleRows > 0)

        for i = 1, MAX_LOOT_ROWS do
            local row = self.lootRows[i]
            if i <= visibleRows then
                local entry = recent[i]
                local prefix = (entry.source == "craft") and "|c66CCFF[+]|r " or ""
                local qtySuffix = entry.quantity > 1 and (" |cAAAAAAx" .. entry.quantity .. "|r") or ""
                row.itemLabel:SetText(prefix .. entry.itemLink .. qtySuffix)

                local potColor = entry.usedMarket and "|cFFD700" or "|cCCCCCC"
                local displayPotential = self:GetEntryDisplayPotential(entry)
                row.valueLabel:SetText(string.format("%s%s|r / |c999999%s|r",
                    potColor,
                    self:FormatGoldCompact(displayPotential),
                    self:FormatGoldCompact(entry.vendorTotal)))
                row:SetHidden(false)
            else
                row:SetHidden(true)
            end
        end

        local rowCount = math.max(1, visibleRows)
        local boxHeight = (rowCount * LOOT_ROW_HEIGHT) + (LOOT_BOX_PADDING_Y * 2)
        lootBox:SetHeight(boxHeight)
        win:SetHeight(LOOT_BOX_TOP_Y + boxHeight + 12)
    else
        win:SetHeight(BASE_HEIGHT_NO_LOOT)
    end
end
