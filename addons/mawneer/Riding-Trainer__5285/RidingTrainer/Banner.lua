-- The line at the very top of the screen, above the compass (the target's frame is just below it).
-- It belongs to the HUD scenes, so it hides with the rest of the HUD while a menu is open.

local NS = RidingTrainer
NS.Banner = {}
local Banner = NS.Banner

local HEIGHT, ICON, PADDING = 28, 24, 10
local window, label, fragment

function Banner.Init()
    window = WINDOW_MANAGER:CreateTopLevelWindow("RidingTrainerBanner")
    window:SetAnchor(TOP, GuiRoot, TOP, 0, 6)
    window:SetHeight(HEIGHT)
    window:SetMouseEnabled(false)
    window:SetHidden(true)

    local back = WINDOW_MANAGER:CreateControl("RidingTrainerBannerBack", window, CT_BACKDROP)
    back:SetAnchorFill(window)
    back:SetCenterColor(0.05, 0.05, 0.04, 0.85)
    back:SetEdgeColor(0.54, 0.49, 0.3, 1)
    back:SetEdgeTexture("", 1, 1, 1)

    local icon = WINDOW_MANAGER:CreateControl("RidingTrainerBannerIcon", window, CT_TEXTURE)
    icon:SetDimensions(ICON, ICON)
    icon:SetAnchor(LEFT, window, LEFT, PADDING, 0)
    icon:SetTexture("EsoUI/Art/Mounts/ridingSkill_ready.dds")

    label = WINDOW_MANAGER:CreateControl("RidingTrainerBannerLabel", window, CT_LABEL)
    label:SetFont("ZoFontWinH4")
    label:SetColor(0.91, 0.89, 0.81, 1)
    label:SetAnchor(LEFT, icon, RIGHT, 6, 0)

    fragment = ZO_HUDFadeSceneFragment:New(window)
    fragment:SetHiddenForReason("noLesson", true)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

-- text nil: no banner.
function Banner.Set(text)
    if text == Banner.text then return end
    Banner.text = text
    if text then
        label:SetText(text)
        window:SetWidth(PADDING + ICON + 6 + label:GetTextWidth() + PADDING)
    end
    fragment:SetHiddenForReason("noLesson", text == nil)
end
