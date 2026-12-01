local ADDON_NAME = "ESOHousing"
local MENU_NAME = "esohousingBrowser"
local BINDING_NAME = "ESOHOUSING_TOGGLE_BROWSER"
local NAVIGATION_LAYER = "ESOHousingNavigation"
local HUD_SCENE, CURSOR_SCENE = "hud", "hudui"

ESOHousing = { visible = false }
local Addon = ESOHousing

function Addon:UpdateWindow()
    local active = IsPlayerActivated() and IsGameCameraActive()
    local gameplay = active and SCENE_MANAGER:IsShowing(HUD_SCENE)
    local cursorHUD = active and SCENE_MANAGER:IsShowing(CURSOR_SCENE) and IsGameCameraUIModeActive()
    if self.hadCursor and not cursorHUD and not self.pendingOpen then self.browsing = false end
    self.hadCursor = cursorHUD
    if cursorHUD then self.pendingOpen = false end
    local visible = self.browsing == true and cursorHUD and not self.guideOpen
    self.browser.window:SetHidden(not visible)
    if self.visible ~= visible then
        self.visible = visible
        if visible then
            PushActionLayerByName(NAVIGATION_LAYER)
        else
            RemoveActionLayerByName(NAVIGATION_LAYER)
            self.browser:LoseFocus()
        end
    end
    self.guide:SetVisible(self.guideOpen and (gameplay or cursorHUD), cursorHUD)
    if self.markers then self.markers:Update() end
end

function Addon:Show()
    if not self.browser or not IsPlayerActivated() or not IsGameCameraActive() then return end
    self.browsing = true
    self.browser:FitToScreen()
    if not ESOHousingSettings.guideSeen and not ESOHousingSettings.guideDisabled then
        self:OpenGuide()
    end
    if not SCENE_MANAGER:IsShowing(CURSOR_SCENE) then
        self.pendingOpen = true
        SCENE_MANAGER:Show(CURSOR_SCENE)
        zo_callLater(function()
            if self.pendingOpen and self.browsing and IsPlayerActivated() and IsGameCameraActive()
                and SCENE_MANAGER:IsShowing(HUD_SCENE) then
                SCENE_MANAGER:Show(CURSOR_SCENE)
            end
            self.pendingOpen = false
        end, 100)
    end
    self:UpdateWindow()
end

function Addon:OpenGuide()
    if self.guideShown or ESOHousingSettings.guideDisabled then return end
    self.guideShown = true
    self.guideOpen = true
    ESOHousingSettings.guideSeen = true
end

function Addon:DismissGuide(disable, proceed)
    if disable then ESOHousingSettings.guideDisabled = true end
    self.guideOpen = false
    if proceed and IsPlayerActivated() and IsGameCameraActive() then
        self:Show()
    else
        self:UpdateWindow()
    end
end

function Addon:Close()
    self.propertyRequest = nil
    self.browsing = false
    self.pendingOpen = false
    self.guideOpen = false
    self:UpdateWindow()
    if IsPlayerActivated() and IsGameCameraActive() and SCENE_MANAGER:IsShowing(CURSOR_SCENE)
        and IsGameCameraUIModeActive() then
        SCENE_MANAGER:OnToggleHUDUIBinding()
    end
end

function Addon:Toggle()
    if not self.browser then return end
    if self.visible then self:Close() else self:Show() end
end

function Addon:Navigate(key, search)
    if self.visible and not ZO_GetChatSystem():IsTextEntryOpen() then
        self.browser:OnKeyDown(key, search)
    end
end

-- A future provider can supply a complete public snapshot before load or while the browser is open.
function Addon:SetCatalogSnapshot(snapshot)
    self.catalog = self.Catalog:New(snapshot)
    if self.browser then
        self.browser:SetCatalog(self.catalog)
    end
    if self.markers then self.markers:RefreshCatalog() end
end

function Addon:OpenProperty(propertyId)
    if not self.browser or not self.catalog.propertyById[propertyId] or not IsPlayerActivated() then return end
    self.browser:Activate("gallery")
    self.browser.gallery:OpenProperty(propertyId)
    self.guideOpen, self.guideShown = false, true
    local request, attempts = {}, 0
    self.propertyRequest = request
    local function OpenWhenReady()
        if self.propertyRequest ~= request then return end
        if not IsPlayerActivated() then self.propertyRequest = nil; return end
        if IsGameCameraActive() and (SCENE_MANAGER:IsShowing(HUD_SCENE) or SCENE_MANAGER:IsShowing(CURSOR_SCENE)) then
            self.propertyRequest = nil
            self:Show()
            return
        end
        attempts = attempts + 1
        if attempts < 40 then zo_callLater(OpenWhenReady, 50)
        else
            self.propertyRequest = nil
            if d then d(self.Locale:Get("galleryOpenFailed")) end
        end
    end
    -- World-map scenes can leave the game camera active while their hide
    -- animation is still running. Always return to a HUD scene before opening.
    if not SCENE_MANAGER:IsShowing(HUD_SCENE) and not SCENE_MANAGER:IsShowing(CURSOR_SCENE) then SCENE_MANAGER:Show(HUD_SCENE) end
    OpenWhenReady()
end

local function RegisterMainMenu()
    if not LibMainMenu2 then
        return
    end

    LibMainMenu2:Init()
    LibMainMenu2:AddMenuItem(MENU_NAME, {
        binding = BINDING_NAME,
        categoryName = SI_BINDING_NAME_ESOHOUSING_TOGGLE_BROWSER,
        callback = function()
            Addon:Show()
        end,
        normal = "EsoUI/Art/Collections/collections_tabIcon_housing_up.dds",
        pressed = "EsoUI/Art/Collections/collections_tabIcon_housing_down.dds",
        highlight = "EsoUI/Art/Collections/collections_tabIcon_housing_over.dds",
        disabled = "EsoUI/Art/Collections/collections_tabIcon_housing_disabled.dds",
    })
end

local function Initialize(_, addonName)
    if addonName ~= ADDON_NAME then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    ESOHousingSettings = ESOHousingSettings or {}
    Addon.Locale:Restore(ESOHousingSettings)
    -- Defaults leave the player's saved bindings under ESO's normal control.
    if CreateDefaultActionBind then
        local bindings = {
            LEFT = KEY_LEFTARROW, RIGHT = KEY_RIGHTARROW, UP = KEY_UPARROW, DOWN = KEY_DOWNARROW,
            PREV = KEY_PAGEUP, NEXT = KEY_PAGEDOWN, SELECT = KEY_ENTER, BACK = KEY_ESCAPE,
            TAB = KEY_TAB, FAVORITE = KEY_F, STORY = KEY_R,
        }
        for action, key in pairs(bindings) do
            CreateDefaultActionBind("ESOHOUSING_NAV_" .. action, key, KEY_INVALID, KEY_INVALID, KEY_INVALID, KEY_INVALID)
        end
        CreateDefaultActionBind("ESOHOUSING_NAV_SEARCH", KEY_F, KEY_CTRL, KEY_INVALID, KEY_INVALID, KEY_INVALID)
    end
    if not Addon.catalog then
        Addon:SetCatalogSnapshot(Addon.SampleCatalog)
    end
    local browser = Addon.Browser:New(Addon.catalog, ESOHousingSettings)
    Addon.browser = browser
    Addon.guide = Addon.Welcome:New(function(disable, proceed) Addon:DismissGuide(disable, proceed) end)
    Addon.markers = Addon.HouseMarkers:New(Addon)
    local function UpdateWindow()
        Addon:UpdateWindow()
    end
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", UpdateWindow)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_GAME_CAMERA_UI_MODE_CHANGED, UpdateWindow)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, function(_, initial)
        Addon.markers:RefreshWorldOrigin()
        if initial then
            Addon.guideShown = false
            Addon:OpenGuide()
        end
        UpdateWindow()
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_DEACTIVATED, function()
        Addon.propertyRequest = nil
        Addon.browsing = false
        Addon.pendingOpen = false
        Addon.guideOpen = false
        UpdateWindow()
    end)
    SLASH_COMMANDS["/esohousing"] = function()
        zo_callLater(function() Addon:Toggle() end, 0)
    end
    SLASH_COMMANDS["/esohousingdebug"] = function()
        zo_callLater(function() if Addon.markers then Addon.markers:Debug() end end, 200)
    end
    SLASH_COMMANDS["/esohousinganchor"] = function(argument)
        local id, action = tostring(argument or ""):match("^%s*(%d+)%s*(%a*)%s*$")
        if not id or (action ~= "" and action ~= "reset") then if d then d(Addon.Locale:Get("anchorHelp")) end; return end
        zo_callLater(function() Addon.markers:SaveEntrance(tonumber(id), action == "reset") end, 200)
    end
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_SCREEN_RESIZED, function()
        browser:FitToScreen()
        Addon.guide:FitToScreen()
    end)
    RegisterMainMenu()
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, Initialize)
