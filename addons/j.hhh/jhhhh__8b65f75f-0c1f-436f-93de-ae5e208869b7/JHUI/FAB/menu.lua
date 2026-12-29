-- JH embedded FAB: runtime fonts, offsets and scoped action-button visuals only.
--- @class (partial) FancyActionBar
local FancyActionBar = FancyActionBar
local LMP = LibMediaProvider
local SV
local ACTION_BAR = GetControl("ZO_ActionBar1")
local MIN_INDEX = 3          -- first ability index
local MAX_INDEX = 7          -- last ability index
local ULT_INDEX = 8          -- MAX_INDEX + 1
local QS_INDEX = 9           -- ULT_INDEX + 1
local SLOT_INDEX_OFFSET = 20 -- offset for backbar abilities indices
local COMPANION_INDEX_OFFSET = 30
local FAB_Fonts =
{
    ["ProseAntique"] = "$(ANTIQUE_FONT)",
    ["Consolas"] = "/EsoUI/Common/Fonts/consola.slug",
    ["Futura Condensed"] = "$(GAMEPAD_MEDIUM_FONT)",
    ["Futura Condensed Bold"] = "$(GAMEPAD_BOLD_FONT)",
    ["Futura Condensed Light"] = "$(GAMEPAD_LIGHT_FONT)",
    ["Skyrim Handwritten"] = "$(HANDWRITTEN_FONT)",
    ["Trajan Pro"] = "$(STONE_TABLET_FONT)",
    ["Univers 55"] = "$(CHAT_FONT)",
    ["Univers 57"] = "$(MEDIUM_FONT)",
    ["Univers 67"] = "$(BOLD_FONT)",
}

local function FormatOverlayFont(fontName, size, outline)
    local path = FAB_Fonts[fontName]
    if not path and LMP and fontName and fontName ~= "" then
        path = LMP:Fetch(LMP.MediaType.FONT, fontName)
        if path then
            FAB_Fonts[fontName] = path
        end
    end
    return (path or FAB_Fonts["Univers 67"]) .. "|" .. size .. "|" .. outline
end


---
--- @return string font
--- @return integer size
--- @return string outline
function FancyActionBar.GetCurrentFont()
    local c = FancyActionBar.constants.duration
    return c.font, c.size, c.outline
end

---
--- @return string font
--- @return integer size
--- @return string outline
function FancyActionBar.GetCurrentStackFont()
    local c = FancyActionBar.constants.stacks
    return c.font, c.size, c.outline
end

---
--- @return string font
--- @return integer size
--- @return string outline
function FancyActionBar.GetCurrentTargetFont()
    local c = FancyActionBar.constants.targets
    return c.font, c.size, c.outline
end

---
--- @return string font
--- @return integer size
--- @return string outline
--- @return string stackFont
--- @return integer stackSize
--- @return string stackOutline
function FancyActionBar.GetCurrentQuickSlotTimerFont()
    local c = FancyActionBar.constants.qs
    return c.font, c.size, c.outline, c.stackFont, c.stackSize, c.stackOutline
end

---
--- @return string font
--- @return integer size
--- @return string outline
function FancyActionBar.GetCurrentUltFont()
    local c = FancyActionBar.constants.ult.duration
    return c.font, c.size, c.outline
end

---
--- @return string font
--- @return integer size
--- @return string outline
function FancyActionBar.GetCurrentUltValueFont()
    local c = FancyActionBar.constants.ult.value
    return c.font, c.size, c.outline
end

local function sliderOffsetToAnchorY(offset)
    return offset == 0 and 0 or -offset
end

local function anchorUltValueControl(overlay, x, offsetY)
    if not overlay then
        return
    end
    local value = overlay:GetNamedChild("Value")
    if not value then
        return
    end
    local y = sliderOffsetToAnchorY(offsetY)
    -- Console: mirror the native Quickslot count's actual lower-right inset.
    -- Do not reposition Quickslot or use its control as a cross-slot anchor.
    if FancyActionBar.useGamepadActionBar then
        local qs = GetControl("QuickslotButton")
        local count = qs and qs:GetNamedChild("CountText")
        if count and count.GetAnchor then
            local valid, point, relative, relativePoint, qx, qy = count:GetAnchor(0)
            if valid and point == BOTTOMRIGHT and relativePoint == BOTTOMRIGHT
                and (relative == nil or relative == qs) then
                x, y = qx or 0, qy or 0
            end
        end
        -- JH: move three units right and down relative to the count inset.
        x, y = x + 3, y + 3
    end
    value:ClearAnchors()
    value:SetAnchor(BOTTOMRIGHT, overlay, BOTTOMRIGHT, x, y)
end

-- No standalone menu or mover is enabled in JH UI.
function FancyActionBar.InMenu() return false end
function FancyActionBar.IsUnlocked() return false end
function FancyActionBar.BuildMenu(sv) SV = sv end

function FancyActionBar.HideHotkeys(hide)
    -- Fixed JH mode: suppress binding text regardless of the native gamepad template.
    local function hideLabel(label)
        if not label then return end
        label:SetHidden(true)
        label:SetAlpha(0)
        if ZO_Keybindings_UnregisterLabelForBindingUpdate then
            ZO_Keybindings_UnregisterLabelForBindingUpdate(label)
        end
    end
    local function hideButtonKeys(button)
        if not button then return end
        hideLabel(button.buttonText)
        if button.leftKey then button.leftKey:SetHidden(true);button.leftKey:SetAlpha(0) end
        if button.rightKey then button.rightKey:SetHidden(true);button.rightKey:SetAlpha(0) end
    end
    for i = MIN_INDEX, ULT_INDEX do hideButtonKeys(ZO_ActionBar_GetButton(i)) end
    hideButtonKeys(ZO_ActionBar_GetButton(ULT_INDEX, HOTBAR_CATEGORY_COMPANION))
    hideButtonKeys(ZO_ActionBar_GetButton(QS_INDEX, HOTBAR_CATEGORY_QUICKSLOT_WHEEL))
    for _, name in ipairs({"ActionButton8LeftKeybind","ActionButton8RightKeybind",
        "CompanionUltimateButtonLeftKeybind","CompanionUltimateButtonRightKeybind"}) do
        local key = _G[name]
        if key then key:SetHidden(true);key:SetAlpha(0) end
    end
end

function FancyActionBar.ConfigureFrames()
    if not FancyActionBar.style then
        FancyActionBar.UpdateStyle()
    end
    -- ZO_CenterScreenAnnouncementLine.smallCombinedIconFrame
    -- ZO_CenterScreenAnnouncementLine.iconControlFrame

    if BUI then -- revert all this nonsense with no options or global access to prevent it initially.
        for i = 3, 9 do
            local name = "ActionButton" .. i
            local frame = _G[name]
            if frame then
                local edge = _G[name .. "Edge"]
                if edge then
                    edge:SetHidden(true)
                    edge:SetAlpha(0)
                end

                local backdrop = frame:GetNamedChild("Backdrop")
                if backdrop then
                    backdrop:SetAlpha(1)
                end

                local bg = frame:GetNamedChild("BG")
                if bg then
                    bg:SetHidden(false)
                end

                if i == 8 then
                    backdrop = frame:GetNamedChild("Frame")
                    if backdrop then
                        backdrop:SetAlpha(1)
                    end
                end
            end
        end
    end

    local function HideFrames(hide)
        for i, overlay in pairs(FancyActionBar.overlays) do
            local frame = overlay:GetNamedChild("Frame")
            if frame then
                frame:SetHidden(hide)
            end
        end
        for i, overlay in pairs(FancyActionBar.ultOverlays) do
            local frame = overlay:GetNamedChild("Frame")
            if frame then
                frame:SetHidden(hide)
            end
        end
    end

    if FancyActionBar.style == 2 then
        HideFrames(true)
        if FancyActionBar.qsOverlay and FancyActionBar.qsOverlay.frame then
            FancyActionBar.qsOverlay.frame:SetHidden(true)
        end
    else
        if not SV.showFrames then
            HideFrames(true)
            if FancyActionBar.qsOverlay and FancyActionBar.qsOverlay.frame then
                FancyActionBar.qsOverlay.frame:SetHidden(true)
            end
        else
            HideFrames(false)
            if FancyActionBar.qsOverlay and FancyActionBar.qsOverlay.frame then
                FancyActionBar.qsOverlay.frame:SetHidden(false)
            end
            FancyActionBar.SetFrameColor()
        end
    end
    FancyActionBar.SetUltFrameAlpha()
    FancyActionBar.RefreshHotbarPresentation(nil, false)
end

function FancyActionBar.SetFrameColor()
    if FancyActionBar.style == 2 then
        return
    end

    if FancyActionBar.style == 1 then
        for i, overlay in pairs(FancyActionBar.overlays) do
            local frame = overlay:GetNamedChild("Frame")
            frame:SetColor(unpack(SV.frameColor))
        end
        for i, overlay in pairs(FancyActionBar.ultOverlays) do
            local frame = overlay:GetNamedChild("Frame")
            frame:SetColor(unpack(SV.frameColor))
        end
        FancyActionBar.qsOverlay.frame:SetColor(unpack(SV.frameColor))
    end
end

function FancyActionBar.ApplyTimerFont()
    local name, size, outline = FancyActionBar.GetCurrentFont()
    local font = FormatOverlayFont(name, size, outline)

    for i = MIN_INDEX, MAX_INDEX do
        local overlay = FancyActionBar.overlays[i]
        local timer = overlay:GetNamedChild("Duration")

        timer:SetFont(font)
        timer:SetHidden(false)

        overlay = FancyActionBar.overlays[i + SLOT_INDEX_OFFSET]
        timer = overlay:GetNamedChild("Duration")

        timer:SetFont(font)
        timer:SetHidden(false)
    end
end

function FancyActionBar.AdjustTimerY()
    local y = sliderOffsetToAnchorY(FancyActionBar.constants.duration.y)
    local frontBarOffset = FancyActionBar.constants.duration.frontOffset or 0
    local backBarOffset = FancyActionBar.constants.duration.backOffset or 0
    local point = FancyActionBar.useGamepadActionBar and CENTER or BOTTOM

    for i = MIN_INDEX, MAX_INDEX do
        local overlay = FancyActionBar.overlays[i]
        local timer = overlay:GetNamedChild("Duration")

        timer:ClearAnchors()
        timer:SetAnchor(point, overlay, point, 0, y - frontBarOffset)

        overlay = FancyActionBar.overlays[i + SLOT_INDEX_OFFSET]
        timer = overlay:GetNamedChild("Duration")

        timer:ClearAnchors()
        timer:SetAnchor(point, overlay, point, 0, y - backBarOffset)
    end
end

function FancyActionBar.ApplyStackFont()
    local name, size, outline = FancyActionBar.GetCurrentStackFont()
    local font = FormatOverlayFont(name, size, outline)

    for i = MIN_INDEX, ULT_INDEX do
        local overlay = FancyActionBar.GetOverlay(i)
        local stack = overlay:GetNamedChild("Stacks")

        stack:SetFont(font)
        stack:SetHidden(false)

        overlay = FancyActionBar.GetOverlay(i + SLOT_INDEX_OFFSET)
        stack = overlay:GetNamedChild("Stacks")

        stack:SetFont(font)
        stack:SetHidden(false)
    end
end

function FancyActionBar.ApplyStackPosition()
    local stackX = FancyActionBar.constants.stacks.x
    local stackY = FancyActionBar.constants.stacks.y
    -- so moving slider in setting will move stack the same direction
    local x = stackX - 40

    for i = MIN_INDEX, ULT_INDEX do
        local overlay = FancyActionBar.GetOverlay(i)
        local stack = overlay:GetNamedChild("Stacks")

        stack:ClearAnchors()
        stack:SetAnchor(TOPRIGHT, overlay, TOPRIGHT, x, stackY)

        overlay = FancyActionBar.GetOverlay(i + SLOT_INDEX_OFFSET)
        stack = overlay:GetNamedChild("Stacks")

        stack:ClearAnchors()
        stack:SetAnchor(TOPRIGHT, overlay, TOPRIGHT, x, stackY)
    end
end

function FancyActionBar.ApplyTargetFont()
    local name, size, outline = FancyActionBar.GetCurrentTargetFont()
    local font = FormatOverlayFont(name, size, outline)

    for i = MIN_INDEX, ULT_INDEX do
        local overlay = FancyActionBar.GetOverlay(i)
        local target = overlay:GetNamedChild("Targets")

        target:SetFont(font)
        target:SetHidden(false)

        overlay = FancyActionBar.GetOverlay(i + SLOT_INDEX_OFFSET)
        target = overlay:GetNamedChild("Targets")

        target:SetFont(font)
        target:SetHidden(false)
    end
end

function FancyActionBar.ApplyTargetPosition()
    local targetX = FancyActionBar.constants.targets.x
    local targetY = FancyActionBar.constants.targets.y
    -- so moving slider in setting will move target the same direction

    for i = MIN_INDEX, ULT_INDEX do
        local overlay = FancyActionBar.GetOverlay(i)
        local target = overlay:GetNamedChild("Targets")

        target:ClearAnchors()
        target:SetAnchor(TOPLEFT, overlay, TOPLEFT, targetX, targetY)

        overlay = FancyActionBar.GetOverlay(i + SLOT_INDEX_OFFSET)
        target = overlay:GetNamedChild("Targets")

        target:ClearAnchors()
        target:SetAnchor(TOPLEFT, overlay, TOPLEFT, targetX, targetY)
    end
end

function FancyActionBar:AdjustQuickSlotTimer()
    local qs = self.constants.qs
    local qsOverlay = self.qsOverlay
    local d = qsOverlay:GetNamedChild("Duration")
    d:ClearAnchors()
    d:SetAnchor(CENTER, qsOverlay, CENTER, qs.x, sliderOffsetToAnchorY(qs.y))
end

function FancyActionBar.ApplyQuickSlotFont()
    local name, size, type, stackName, stackSize, stackType = FancyActionBar.GetCurrentQuickSlotTimerFont()

    if FancyActionBar.qsOverlay then
        FancyActionBar.qsOverlay:GetNamedChild("Duration"):SetFont(FormatOverlayFont(name, size, type))
    end

    local QSB = GetControl("QuickslotButton")
    QSB:GetNamedChild("CountText"):SetFont(FormatOverlayFont(stackName, stackSize, stackType))
    QSB:GetNamedChild("CountText"):SetColor(unpack(FancyActionBar.useGamepadActionBar and SV.qsStackColorGP or SV.qsStackColorKB))
end

function FancyActionBar.AdjustUltTimer()
    local duration = FancyActionBar.constants.ult.duration
    local x = duration.x
    local y = sliderOffsetToAnchorY(duration.y)

    for i, overlay in pairs(FancyActionBar.ultOverlays) do
        if overlay then
            local durationControl = overlay:GetNamedChild("Duration")
            durationControl:ClearAnchors()
            durationControl:SetAnchor(CENTER, overlay, CENTER, x, y)
        end
    end
end

function FancyActionBar.ApplyUltFont()
    local name, size, outline = FancyActionBar.GetCurrentUltFont()
    local font = FormatOverlayFont(name, size, outline)

    for i, overlay in pairs(FancyActionBar.ultOverlays) do
        if overlay then
            overlay:GetNamedChild("Duration"):SetFont(font)
        end
    end

end

function FancyActionBar.AdjustUltValue()
    local valueCfg = FancyActionBar.constants.ult.value
    for i, overlay in pairs(FancyActionBar.ultOverlays) do
        if overlay and i < 30 then
            anchorUltValueControl(overlay, valueCfg.x, valueCfg.y)
        end
    end
end

function FancyActionBar.AdjustCompanionUltValue()
    local companionCfg = FancyActionBar.constants.ult.companion
    anchorUltValueControl(FancyActionBar.ultOverlays[ULT_INDEX + COMPANION_INDEX_OFFSET], companionCfg.x, companionCfg.y)
end

function FancyActionBar.ApplyUltValueFont()
    local name, size, outline = FancyActionBar.GetCurrentUltValueFont()
    local font = FormatOverlayFont(name, size, outline)

    for i, overlay in pairs(FancyActionBar.ultOverlays) do
        if overlay then
            local l = overlay:GetNamedChild("Value")
            if l then
                l:SetFont(font)
            end
        end
    end
end

function FancyActionBar.ApplyUltValueColor()
    local color = FancyActionBar.constants.ult.value.color

    for i, overlay in pairs(FancyActionBar.ultOverlays) do
        if overlay then
            overlay:GetNamedChild("Value"):SetColor(unpack(color))
        end
    end
end

function FancyActionBar.UpdateScale(scale)
    ACTION_BAR:SetScale(scale)
end
