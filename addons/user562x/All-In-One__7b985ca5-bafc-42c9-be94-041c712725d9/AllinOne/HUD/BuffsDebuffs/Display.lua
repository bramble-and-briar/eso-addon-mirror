local ME = AllinOne
local VerticalBuffsDebuffs = ME.BuffsDebuffs
local Shared = VerticalBuffsDebuffs.share

--------------------------------------------------
-- Timer Color (percentage based)
--------------------------------------------------
local function GetTimerColor(remaining, totalDuration)
    if totalDuration <= 0 then
        return 0.2, 1.0, 0.2
    end

    local pct = remaining / totalDuration

    if pct <= Shared.RED_THRESHOLD then
        return 1.0, 0.2, 0.2
    elseif pct <= Shared.ORANGE_THRESHOLD then
        return 1.0, 0.55, 0.0
    else
        return 0.2, 1.0, 0.2
    end
end

--------------------------------------------------
-- Font / Size
--------------------------------------------------
function VerticalBuffsDebuffs:GetFont(size)
    local font = Shared.fontCache[size]
    if not font then
        font = string.format("EsoUI/Common/Fonts/univers67.otf|%d|soft-shadow-thick", size)
        Shared.fontCache[size] = font
    end
    return font
end

function VerticalBuffsDebuffs:GetNumberFont(iconSize)
    local font = Shared.numberFonts[iconSize]
    if not font then
        font = string.format(
            "EsoUI/Common/Fonts/univers67.otf|%d|outline",
            math.max(12, math.floor(iconSize * 0.5))
        )
        Shared.numberFonts[iconSize] = font
    end
    return font
end

local function GetTimerText(remaining)
    local tenths = math.floor(remaining * 10)
    if tenths < 0 then tenths = 0 end

    local text = Shared.timerTexts[tenths]
    if not text then
        text = string.format("%.1f", tenths / 10)
        Shared.timerTexts[tenths] = text
    end
    return text
end

function VerticalBuffsDebuffs:GetNameFontSize(size)
    return math.max(10, math.floor(size * Shared.NAME_SCALE))
end

function VerticalBuffsDebuffs:GetIconSize(size)
    return math.floor(size * 1.60)
end

function VerticalBuffsDebuffs:GetPanelSize(isDebuff)
    if isDebuff then
        return self.savedVariables.debuffSize
    end
    return self.savedVariables.buffSize
end

function VerticalBuffsDebuffs:GetPanelCap(isDebuff)
    if isDebuff then
        return self.savedVariables.debuffCap or 0
    end
    return self.savedVariables.buffCap or 0
end

function VerticalBuffsDebuffs:GetPanelShowText(isDebuff)
    if isDebuff then
        return self.savedVariables.showDebuffText
    end
    return self.savedVariables.showBuffText
end

--------------------------------------------------
-- Apply Panel Positions
--------------------------------------------------
function VerticalBuffsDebuffs:ApplyBuffPosition()
    self.buffPanel:ClearAnchors()
    self.buffPanel:SetAnchor(
        TOPLEFT, GuiRoot, TOPLEFT,
        self.savedVariables.buffPosX,
        self.savedVariables.buffPosY
    )
    ME:ApplyStretch(self.buffPanel, self.savedVariables.buffStretch, 0, 0.5)
end

function VerticalBuffsDebuffs:ApplyDebuffPosition()
    self.debuffPanel:ClearAnchors()
    self.debuffPanel:SetAnchor(
        TOPLEFT, GuiRoot, TOPLEFT,
        self.savedVariables.debuffPosX,
        self.savedVariables.debuffPosY
    )
    ME:ApplyStretch(self.debuffPanel, self.savedVariables.debuffStretch, 0, 0.5)
end

--------------------------------------------------
-- Create Panels
--------------------------------------------------
function VerticalBuffsDebuffs:CreatePanels()
    self.buffPanel = WINDOW_MANAGER:CreateTopLevelWindow("AllinOne_BuffsDebuffsBuffPanel")
    self.buffPanel:SetClampedToScreen(true)
    self.buffPanel:SetDrawLayer(DL_BACKGROUND)
    self.buffPanel:SetDrawTier(DT_LOW)
    self.buffPanel:SetHidden(true)
    self:ApplyBuffPosition()

    self.debuffPanel = WINDOW_MANAGER:CreateTopLevelWindow("AllinOne_BuffsDebuffsDebuffPanel")
    self.debuffPanel:SetClampedToScreen(true)
    self.debuffPanel:SetDrawLayer(DL_BACKGROUND)
    self.debuffPanel:SetDrawTier(DT_LOW)
    self.debuffPanel:SetHidden(true)
    self:ApplyDebuffPosition()
end

--------------------------------------------------
-- Create Effect Box
--------------------------------------------------
function VerticalBuffsDebuffs:CreateEffectBox(parent)
    Shared.boxCounter = Shared.boxCounter + 1

    local box = WINDOW_MANAGER:CreateControlFromVirtual(
        "AllinOne_BuffsDebuffsBox" .. Shared.boxCounter,
        parent,
        "AllinOne_BuffsDebuffsEffectBox"
    )

    box.frame     = box:GetNamedChild("Frame")
    box.radial    = box:GetNamedChild("Radial")
    box.inner     = box:GetNamedChild("Inner")
    box.icon      = box:GetNamedChild("Icon")
    box.number    = box:GetNamedChild("Number")
    box.nameLabel = box:GetNamedChild("Name")

    box.cdKey = nil
    box.cdEnd = 0

    box:SetHidden(true)
    return box
end

--------------------------------------------------
-- Size Effect Box
--------------------------------------------------
function VerticalBuffsDebuffs:SizeBox(box, iconSize, nameFont)
    local frameSize = iconSize + Shared.FRAME_PAD

    if box.sizedFor ~= iconSize then
        local ringSize = iconSize + Shared.RING_PAD

        box:SetDimensions(frameSize, frameSize)
        box.frame:SetDimensions(frameSize, frameSize)
        box.radial:SetDimensions(ringSize, ringSize)
        box.inner:SetDimensions(iconSize, iconSize)
        box.icon:SetDimensions(iconSize, iconSize)
        box.number:SetDimensions(iconSize, iconSize)
        box.number:SetFont(self:GetNumberFont(iconSize))

        box.sizedFor = iconSize
    end

    if box.sizedFont ~= nameFont then
        box.nameLabel:SetFont(nameFont)
        box.sizedFont = nameFont
    end

    return frameSize
end

--------------------------------------------------
-- Build Box Pools
--------------------------------------------------
function VerticalBuffsDebuffs:BuildBoxPools()
    for _, box in ipairs(Shared.buffBoxes) do
        box:SetHidden(true)
        box:ClearAnchors()
        box:SetParent(nil)
    end
    for _, box in ipairs(Shared.debuffBoxes) do
        box:SetHidden(true)
        box:ClearAnchors()
        box:SetParent(nil)
    end

    Shared.buffBoxes   = {}
    Shared.debuffBoxes = {}

    for i = 1, Shared.MAX_EFFECTS do
        Shared.buffBoxes[i]   = self:CreateEffectBox(self.buffPanel)
        Shared.debuffBoxes[i] = self:CreateEffectBox(self.debuffPanel)
    end
end

--------------------------------------------------
-- Render Box Pool
--------------------------------------------------
function VerticalBuffsDebuffs:RenderBoxes(boxPool, effectsList, isDebuff)
    local ringR, ringG, ringB = 0.2, 1.0, 0.2
    if isDebuff then
        ringR, ringG, ringB = 1.0, 0.2, 0.2
    end

    local now = GetGameTimeSeconds()

    local panelSize = self:GetPanelSize(isDebuff)
    local nameSize  = self:GetNameFontSize(panelSize)
    local fullFont  = self:GetFont(nameSize)
    local fullIcon  = self:GetIconSize(panelSize)

    local showText      = self:GetPanelShowText(isDebuff)
    local cap           = self:GetPanelCap(isDebuff)

    local visible = 0
    local yOffset = 0

    for i, box in ipairs(boxPool) do
        local entry = effectsList[i]
        if cap > 0 and i > cap then
            entry = nil
        end
        if entry then
            local frameSize = self:SizeBox(box, fullIcon, fullFont)

            box:ClearAnchors()
            box:SetAnchor(TOPLEFT, box:GetParent(), TOPLEFT, Shared.SIDE_MARGIN, yOffset)

            if entry.fx.icon then
                box.icon:SetTexture(entry.fx.icon)
                box.icon:SetHidden(false)
            else
                box.icon:SetHidden(true)
            end

            box.radial:SetFillColor(ringR, ringG, ringB, 1)

            if box.cdSlot ~= entry.slot or box.cdStamp ~= entry.stamp or now >= box.cdExpire then
                box.cdSlot  = entry.slot
                box.cdStamp = entry.stamp
                if entry.fx.isPermanent then
                    box.cdExpire = now + (Shared.PERMANENT_MS / 1000)
                    box.radial:StartCooldown(Shared.PERMANENT_MS, Shared.PERMANENT_MS, CD_TYPE_RADIAL, CD_TIME_TYPE_TIME_UNTIL, false)
                else
                    local remainingMs = math.max(entry.remaining, 0) * 1000
                    local totalMs     = math.max(entry.fx.totalDuration, entry.remaining) * 1000
                    box.cdExpire = now + math.max(entry.remaining, 0)
                    box.radial:StartCooldown(remainingMs, totalMs, CD_TYPE_RADIAL, CD_TIME_TYPE_TIME_UNTIL, false)
                end
            end

            if entry.fx.isPermanent then
                box.number:SetText("∞")
                box.number:SetColor(ringR, ringG, ringB, 1)
            else
                box.number:SetText(GetTimerText(entry.remaining))
                local tr, tg, tb = GetTimerColor(entry.remaining, entry.fx.totalDuration)
                box.number:SetColor(tr, tg, tb, 1)
            end

            if showText then
                box.nameLabel:SetText(entry.fx.name)
                box.nameLabel:SetColor(ringR, ringG, ringB, 1)
                box.nameLabel:SetHidden(false)
            else
                box.nameLabel:SetHidden(true)
            end

            box:SetHidden(false)
            visible = visible + 1
            yOffset = yOffset + frameSize + Shared.BOX_GAP
        else
            box.cdSlot   = nil
            box.cdStamp  = nil
            box.cdExpire = 0
            box:SetHidden(true)
        end
    end

    return visible, yOffset
end

--------------------------------------------------
-- Refresh Display
--------------------------------------------------
local function SortByRemaining(a, b)
    return a.remaining < b.remaining
end

local function GetPreviewList()
    if not Shared.previewList then
        Shared.previewList = {}
        for i, fx in ipairs(Shared.PREVIEW_EFFECTS) do
            Shared.previewList[i] = {
                remaining = fx.duration - fx.elapsed,
                slot      = -i,
                stamp     = fx.duration,
                fx = {
                    name          = fx.name,
                    icon          = fx.icon,
                    isPermanent   = false,
                    totalDuration = fx.duration,
                },
            }
        end
    end
    return Shared.previewList
end

local function BuildActiveList(source, now, list)
    for i = #list, 1, -1 do
        Shared.entryPool[#Shared.entryPool + 1] = list[i]
        list[i] = nil
    end

    local count = 0
    for slot, fx in pairs(source) do
        local remaining = fx.endTime - now
        if remaining > 0 and remaining <= Shared.SHOW_THRESHOLD then
            local pooled = #Shared.entryPool
            local entry
            if pooled > 0 then
                entry = Shared.entryPool[pooled]
                Shared.entryPool[pooled] = nil
            else
                entry = {}
            end

            entry.remaining = remaining
            entry.slot      = slot
            entry.stamp     = fx.endTime
            entry.fx        = fx

            count = count + 1
            list[count] = entry
        end
    end

    table.sort(list, SortByRemaining)
    return list
end

function VerticalBuffsDebuffs:RefreshDisplay()
    local now = GetGameTimeSeconds()

    local sampleBuffs   = self.previewBuffs or (self.placing and self.savedVariables.showBuffs)
    local sampleDebuffs = self.previewDebuffs or (self.placing and self.savedVariables.showDebuffs)

    local buffsToShow
    if sampleBuffs then
        buffsToShow = GetPreviewList()
    else
        buffsToShow = BuildActiveList(Shared.activeBuffs, now, Shared.buffList)
    end

    local debuffsToShow
    if sampleDebuffs then
        debuffsToShow = GetPreviewList()
    else
        debuffsToShow = BuildActiveList(Shared.activeDebuffs, now, Shared.debuffList)
    end

    local buffVisible,   buffHeight   = self:RenderBoxes(Shared.buffBoxes,   buffsToShow,   false)
    local debuffVisible, debuffHeight = self:RenderBoxes(Shared.debuffBoxes, debuffsToShow, true)

    local onHud       = LibUser562:IsHudShowing()
    local showBuffs   = (self.savedVariables.showBuffs   and onHud) or sampleBuffs
    local showDebuffs = (self.savedVariables.showDebuffs and onHud) or sampleDebuffs

    self.buffPanel:SetHidden(not showBuffs or buffVisible == 0)
    if showBuffs and buffVisible > 0 then
        self.buffPanel:SetDimensions(400, buffHeight)
    end

    self.debuffPanel:SetHidden(not showDebuffs or debuffVisible == 0)
    if showDebuffs and debuffVisible > 0 then
        self.debuffPanel:SetDimensions(400, debuffHeight)
    end
end
