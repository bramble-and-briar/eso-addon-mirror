--[[
    DarkMode Attribute Bars
    Preserves original ESO resource colors using a dark overlay.
]]

DarkMode = DarkMode or {}
DarkMode.AttributeBars = DarkMode.AttributeBars or {}

local MODULE_NAME = "DarkMode_AttributeBars"
local hookedBarGroup

local function SetColor(control, color)
    if control and control.SetColor then
        control:SetColor(unpack(color))
    end
end

local function ApplyOverlay(statusBar)
    if not statusBar then
        return
    end

    local overlay = statusBar.darkModeOverlay

    if not overlay then
        overlay = WINDOW_MANAGER:CreateControl(nil, statusBar, CT_TEXTURE)
        overlay:SetTexture("EsoUI/Art/Miscellaneous/white.dds")
        overlay:SetAnchorFill()
        overlay:SetDrawLayer(DL_OVERLAY)

        statusBar.darkModeOverlay = overlay
    end

    SetColor(overlay, DarkMode.Theme.ATTRIBUTE_OVERLAY)
    overlay:SetHidden(false)
end

local function ApplyChildColors(parent, childNames, color)
    if not parent then
        return
    end

    for _, name in ipairs(childNames) do
        SetColor(parent:GetNamedChild(name), color)
    end
end

local function ApplyBarStyle(attributeBar)
    local control = attributeBar.control

    for _, statusBar in ipairs(attributeBar.barControls) do
        ApplyOverlay(statusBar)

        local gloss = statusBar:GetNamedChild("Gloss")
        if gloss then
            gloss:SetHidden(true)
        end
    end

    local background = control:GetNamedChild("BgContainer")

    -- Standard bars use individual background textures.
    ApplyChildColors(
        background,
        { "BgLeft", "BgRight", "BgCenter" },
        DarkMode.Theme.BLACK
    )

    -- Small bars use a single background texture.
    SetColor(background, DarkMode.Theme.BLACK)

    -- Standard and small frame variants.
    ApplyChildColors(
        control,
        { "FrameLeft", "FrameRight", "FrameCenter" },
        DarkMode.Theme.BLACK
    )

    SetColor(control:GetNamedChild("Frame"), DarkMode.Theme.BLACK)
end

local function ApplyStyles(barGroup)
    if not barGroup or not barGroup.bars then
        return
    end

    for _, attributeBar in ipairs(barGroup.bars) do
        ApplyBarStyle(attributeBar)
    end
end

local function OnPlayerActivated()
    local barGroup = PLAYER_ATTRIBUTE_BARS
    if not barGroup then
        return
    end

    if not hookedBarGroup and SecurePostHook then
        SecurePostHook(barGroup, "ApplyStyle", function()
            ApplyStyles(barGroup)
        end)

        hookedBarGroup = barGroup
    end

    ApplyStyles(barGroup)
end

function DarkMode.AttributeBars.Initialize()
    EVENT_MANAGER:RegisterForEvent(
        MODULE_NAME,
        EVENT_PLAYER_ACTIVATED,
        OnPlayerActivated
    )
end
