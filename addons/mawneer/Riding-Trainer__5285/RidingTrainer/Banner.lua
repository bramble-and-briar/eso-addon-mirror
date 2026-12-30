-- The line at the top of the screen, above the compass (the target's frame is just below it), unless
-- it is moved in the settings. It belongs to the HUD scenes, so it hides with the rest of the HUD
-- while a menu is open; while its own settings are open it shows as a preview.

local NS = RidingTrainer
NS.Banner = {}
local Banner = NS.Banner

local HEIGHT, ICON, PADDING = 28, 24, 10
local EDGE = 6 -- kept free above and below
local window, label, fragment
local previewScene, normalTier -- while the settings are open

function Banner.Init()
    window = WINDOW_MANAGER:CreateTopLevelWindow("RidingTrainerBanner")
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

-- bannerX and bannerY are percentages of the free space, so the banner never leaves the screen.
local function place()
    local x = (NS.settings.bannerX - 50) / 100 * (GuiRoot:GetWidth() - window:GetWidth())
    local y = EDGE + NS.settings.bannerY / 100 * (GuiRoot:GetHeight() - HEIGHT - 2 * EDGE)
    window:ClearAnchors()
    window:SetAnchor(TOP, GuiRoot, TOP, x, y)
end

-- Applies the text, the settings and the combat state.
function Banner.Refresh()
    local text = Banner.text or (previewScene and NS.Say("preview"))
    if text then
        label:SetText(text)
        window:SetWidth(PADDING + ICON + 6 + label:GetTextWidth() + PADDING)
        place()
    end
    fragment:SetHiddenForReason("noLesson", not text)
    fragment:SetHiddenForReason("off", not NS.settings.banner)
    fragment:SetHiddenForReason("combat",
        NS.settings.bannerHideInCombat and not previewScene and IsUnitInCombat("player"))
end

-- text nil: no banner.
function Banner.Set(text)
    if text == Banner.text then return end
    Banner.text = text
    Banner.Refresh()
end

-- Shows the banner over the settings, even when no lesson is due.
function Banner.SetPreview(on)
    if on == (previewScene ~= nil) then return end
    if on then
        previewScene, normalTier = SCENE_MANAGER:GetCurrentScene(), window:GetDrawTier()
        window:SetDrawTier(DT_HIGH)
        Banner.Refresh()
        previewScene:AddTemporaryFragment(fragment)
    else
        previewScene:RemoveTemporaryFragment(fragment)
        previewScene = nil
        window:SetDrawTier(normalTier)
        Banner.Refresh()
    end
end
