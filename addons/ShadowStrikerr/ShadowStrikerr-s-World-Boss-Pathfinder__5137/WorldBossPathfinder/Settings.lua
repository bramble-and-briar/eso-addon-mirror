local addon = WorldBossPathfinder
local styleNames = { "Crystal Chevron", "Broad Arrowhead", "Faceted Shard", "Flat Chevron", "Double Chevron", "Needle Arrow", "ESO Default" }
local groundStyles = { "chevron", "arrowhead", "shard", "flat-chevron", "double-chevron", "needle-arrow", "eso" }
local mapStyleNames = { "ESO Default", "Crystal Chevron", "Broad Arrowhead", "Faceted Shard",
    "Ringed Diamond", "Beacon Crystal", "Delve Marker" }
local mapStyles = { "ESO", "Chevron", "Arrowhead", "Shard", "RingedDiamond", "BeaconCrystal", "DelveMarker" }
local groundDropdown = "WorldBossPathfinderGroundStyleDropdown"
local mapDropdown = "WorldBossPathfinderMapStyleDropdown"

local function createPreview(dropdown, offset)
    local preview = WINDOW_MANAGER:CreateControl(nil, dropdown, CT_TEXTURE)
    preview:SetDimensions(36, 36)
    preview:SetAnchor(RIGHT, dropdown.combobox, LEFT, offset, 0)
    preview:SetDrawLayer(DL_OVERLAY)
    return preview
end

local function colorPicker(label, colors, key, onChange, disabled)
    return {
        type = "colorpicker",
        name = label,
        disabled = disabled,
        getFunc = function()
            local rgb = colors[key]
            return rgb[1], rgb[2], rgb[3], 1
        end,
        setFunc = function(r, g, b)
            colors[key] = { r, g, b }
            if onChange then onChange(key) end
        end,
    }
end

local function openKeybindings()
    if IsInGamepadPreferredMode and IsInGamepadPreferredMode() and KEYBINDINGS_SCENE_GAMEPAD then
        SCENE_MANAGER:Push("keybindings_gamepad")
        return
    end

    local controlsName = GetString(SI_GAME_MENU_CONTROLS)
    local keybindingsName = GetString(SI_GAME_MENU_KEYBINDINGS)
    local attempts = 0
    local function selectKeybindings()
        if not SCENE_MANAGER:IsShowing("gameMenuInGame") then return end
        local menu = ZO_GameMenu_InGame and ZO_GameMenu_InGame.gameMenu
        local tree = menu and menu.navigationTree
        local standard, addonPanel
        if tree and tree.ExecuteOnSubTree and tree.SelectNode then
            tree:ExecuteOnSubTree(nil, function(node)
                local data = node.data
                if data and data.categoryName == controlsName then
                    if data.name == keybindingsName then standard = node end
                    if libAddonKeybinds and data.name == "Addon Keybinds" then addonPanel = node end
                end
            end)
        end
        local target = addonPanel or standard
        if target then
            tree:SelectNode(target)
            local keybinder = VOTANS_KEYBINDER
            if keybinder and keybinder.searchBox and keybinder.FilterTextChanged then
                keybinder.searchBox:SetText("World Boss Pathfinder")
                keybinder:FilterTextChanged()
            end
        elseif attempts < 9 then
            attempts = attempts + 1
            zo_callLater(selectKeybindings, 100)
        else
            d("[World Boss Pathfinder] Open Controls > Keybindings and find World Boss Pathfinder.")
        end
    end

    SCENE_MANAGER:Show("gameMenuInGame")
    zo_callLater(selectKeybindings, 100)
end

function addon.RegisterIconSettings(settings, selectStyle, updateTrail)
    local library = LibAddonMenu2
    if not library then return end

    local panelId = "WorldBossPathfinderOptions"
    local panel = library:RegisterAddonPanel(panelId, {
        type = "panel",
        name = "World Boss Pathfinder",
        displayName = "World Boss Pathfinder",
        author = "ShadowStrikerr",
        version = "0.1.48",
        website = "https://www.esoui.com/downloads/info5137-ShadowStrikerrsWorldBossPathfinder.html",
        registerForRefresh = true,
    })
    local groundPreview, confirmationPreview, undefeatedPreview, defeatedPreview
    function addon.UpdateGroundIconPreview()
        if not groundPreview then return end
        local texture = addon.GetIconTexture(settings.icon)
        local near = settings.groundColors.near
        local defeated = settings.groundColors.defeated
        groundPreview:SetTexture(texture)
        groundPreview:SetColor(near[1], near[2], near[3], 1)
        confirmationPreview:SetTexture(texture)
        confirmationPreview:SetColor(defeated[1], defeated[2], defeated[3], 1)
    end
    local function updateMapPreviews()
        if not undefeatedPreview then return end
        local texture, r, g, b = addon.GetMapPinAppearance(settings, false)
        undefeatedPreview:SetTexture(texture)
        undefeatedPreview:SetColor(r, g, b, 1)
        texture, r, g, b = addon.GetMapPinAppearance(settings, true)
        defeatedPreview:SetTexture(texture)
        defeatedPreview:SetColor(r, g, b, 1)
    end
    local function createPreviews(createdPanel)
        if createdPanel ~= panel then return end
        CALLBACK_MANAGER:UnregisterCallback("LAM-PanelControlsCreated", createPreviews)
        local groundRow = _G[groundDropdown]
        groundPreview = createPreview(groundRow, -46)
        confirmationPreview = createPreview(groundRow, -6)
        addon.UpdateGroundIconPreview()
        local row = _G[mapDropdown]
        undefeatedPreview = createPreview(row, -46)
        defeatedPreview = createPreview(row, -6)
        updateMapPreviews()
    end
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", createPreviews)

    local function mapAppearanceChanged(colorKey)
        updateMapPreviews()
        addon.RefreshMapPins(settings, colorKey)
    end

    local function usesNativeIcons()
        return settings.mapIcon == "ESO"
    end

    local function mapSlider(name, key, min, max, tooltip)
        return {
            type = "slider", name = name, min = min, max = max, step = 1, tooltip = tooltip,
            getFunc = function() return settings[key] end,
            setFunc = function(value)
                if settings[key] == value then return end
                settings[key] = value
                addon.RefreshMapPins(settings)
            end,
        }
    end

    local options = {
        {
            type = "button",
            name = "Quick settings",
            func = function() addon.ToggleQuickSettings() end,
        },
        {
            type = "button",
            name = "Keybindings",
            tooltip = "Open ESO's keybinding settings to assign Pathfinder shortcuts.",
            func = openKeybindings,
        },
        { type = "header", name = "Distance panel" },
        {
            type = "slider", name = "Panel text size", min = 12, max = 30, step = 1, default = 18,
            tooltip = "Set the size of the panel title, buttons, distances, and route notes.",
            getFunc = function() return settings.panelTextSize end,
            setFunc = function(value) settings.panelTextSize = value end,
        },
        {
            type = "dropdown", name = "Distance units",
            choices = { "Meters and kilometers", "Feet and miles" },
            choicesValues = { "metric", "imperial" }, default = "imperial",
            getFunc = function() return settings.distanceUnits end,
            setFunc = function(value) settings.distanceUnits = value end,
        },
        {
            type = "dropdown", name = "Panel frame",
            choices = { "Cyan outline", "Muted outline", "No border" },
            choicesValues = { "cyan", "muted", "none" }, default = "cyan",
            getFunc = function() return settings.panelFrame end,
            setFunc = function(value) settings.panelFrame = value end,
        },
        {
            type = "slider", name = "Background opacity", min = 0, max = 100, step = 1, default = 100,
            tooltip = "Set the opacity of the panel background. Text and controls stay visible.",
            getFunc = function() return settings.panelOpacity end,
            setFunc = function(value) settings.panelOpacity = value end,
        },
        {
            type = "checkbox", name = "Lock panel position and size", default = false,
            tooltip = "Prevent dragging and resizing the panel and moving the compact button.",
            getFunc = function() return settings.panelLocked end,
            setFunc = function(value) settings.panelLocked = value end,
        },
        {
            type = "checkbox",
            name = "Show distance panel (expanded)",
            tooltip = "Show the distance and destination panel during gameplay.",
            default = true,
            getFunc = function() return settings.showDistancePanel ~= false end,
            setFunc = function(value) settings.showDistancePanel = value end,
        },
        {
            type = "checkbox",
            name = "Show collapsed World Boss icon",
            tooltip = "Show a clickable World Boss icon while guidance is paused. Use your chat command with panel to resume when the icon is hidden.",
            default = true,
            getFunc = function() return settings.showCollapsedIcon ~= false end,
            setFunc = function(value)
                settings.showCollapsedIcon = value
                addon.RefreshResumeIcon()
            end,
        },
        {
            type = "checkbox", name = "Show only the crystal on the collapsed button", default = true,
            getFunc = function() return settings.collapsedLogoOnly end,
            setFunc = function(value)
                settings.collapsedLogoOnly = value
                addon.RefreshResumeIcon()
            end,
        },
        {
            type = "dropdown",
            name = "Paused icon alignment",
            tooltip = "Place the paused icon at the left edge of the panel or over the pause button on the right.",
            choices = { "Left", "Right" },
            choicesValues = { "left", "right" },
            default = "right",
            getFunc = function() return settings.collapsedIconAlignment end,
            setFunc = function(value)
                settings.collapsedIconAlignment = value
                addon.RefreshResumeIcon()
            end,
        },
        {
            type = "checkbox", name = "Hide collapsed button in combat", default = false,
            getFunc = function() return settings.hideCollapsedInCombat end,
            setFunc = function(value)
                settings.hideCollapsedInCombat = value
                addon.RefreshResumeIcon()
            end,
        },
        { type = "header", name = "Shortcuts and chat" },
        {
            type = "editbox",
            name = "Chat command (default /wbp)",
            reference = "WorldBossPathfinderSlashCommandEditBox",
            tooltip = "Enter your preferred command with or without a slash. Clear the box to restore /wbp.",
            getFunc = function() return settings.slashCommand end,
            setFunc = function(value)
                addon.SetSlashCommand(value)
                local control = WorldBossPathfinderSlashCommandEditBox
                if control and control.editbox then control.editbox:SetText(settings.slashCommand) end
            end,
        },
        {
            type = "checkbox",
            name = "Announce selected targets in chat",
            tooltip = "Print the destination and boss location name when you select a target.",
            default = true,
            getFunc = function() return settings.announceTargets ~= false end,
            setFunc = function(value) settings.announceTargets = value end,
        },
        {
            type = "checkbox",
            name = "Auto-follow group rally",
            tooltip = "This controls the rally flag. Leaders share the clicked boss. Members automatically follow the boss rally.",
            default = true,
            getFunc = function() return settings.autoFollowGroupRally end,
            setFunc = addon.SetAutoFollowGroupRally,
        },
        {
            type = "checkbox",
            name = "Announce rally in group chat",
            tooltip = "When you rally as group leader, the Party draft opens after you close the world map. Press Enter to send it. This setting is independent of the rally flag.",
            default = true,
            getFunc = function() return settings.announceRallyInPartyChat end,
            setFunc = function(value) settings.announceRallyInPartyChat = value end,
        },
        { type = "header", name = "Ground navigation" },
        {
            type = "checkbox",
            name = "Show ground trail",
            tooltip = "Guide to nearby eligible World Boss locations on your current map.",
            getFunc = function() return settings.autoTrail end,
            setFunc = function(value)
                if settings.autoTrail == value then return end
                settings.autoTrail = value
                updateTrail()
            end,
        },
        {
            type = "checkbox", name = "Show world arrows", default = true,
            tooltip = "Toggle overland ground arrows and pause AUI minimap dots while arrows are off. The distance panel stays visible.",
            getFunc = function() return settings.showWorldArrows end,
            setFunc = function(value) addon.SetWorldArrowsEnabled(settings, value) end,
        },
        {
            type = "checkbox",
            name = "Keep arrows visible through terrain",
            tooltip = "Prevents rocks and slopes from hiding arrows. Turn off to let terrain cover arrows behind it.",
            getFunc = function() return settings.visibleThroughTerrain end,
            setFunc = function(value) settings.visibleThroughTerrain = value end,
        },
        {
            type = "checkbox",
            name = "Follow walked paths",
            tooltip = "Use connected recorded walks where available on your current map.",
            getFunc = function() return settings.followWalkedPaths end,
            setFunc = function(value)
                settings.followWalkedPaths = value
                updateTrail()
            end,
        },
        {
            type = "checkbox", name = "Learn paths while walking", default = true,
            tooltip = "Record walks locally while guidance is active. Turning this off keeps previously learned paths.",
            getFunc = function() return settings.learnWalkedPaths end,
            setFunc = function(value) settings.learnWalkedPaths = value end,
        },
        {
            type = "checkbox",
            name = "Allow direct arrows beyond walked paths",
            tooltip = "Allow arrows to point straight toward a boss location where a recorded walk is unavailable. A straight bearing may cross an obstacle.",
            getFunc = function() return settings.allowDirectFallback end,
            setFunc = function(value) settings.allowDirectFallback = value end,
            disabled = function() return not settings.followWalkedPaths end,
        },
        {
            type = "checkbox",
            name = "Show colored trail dots on AUI minimap",
            tooltip = "Shows Pathfinder trails on AUI's minimap when available. AUI is optional.",
            getFunc = function() return settings.minimapTrail end,
            setFunc = function(value)
                settings.minimapTrail = value
                if not value then addon.HideMinimapTrail() end
            end,
        },
        {
            type = "checkbox",
            name = "Directional arrows only (no trail dots)",
            tooltip = "Keep the ground arrows while hiding Pathfinder's trail dots, map pins, and distance panel. Turn this off to restore your previous pin settings.",
            getFunc = function() return settings.arrowsOnly end,
            setFunc = function(value)
                if settings.arrowsOnly == value then return end
                settings.arrowsOnly = value
                addon.UpdateMapPinVisibility(settings)
            end,
        },
        {
            type = "dropdown",
            name = "Ground trail destinations",
            tooltip = "Nearby bearings share a trail. Each destination has its own direct distance.",
            choices = { "All eligible", "Nearest only", "Nearest 3", "Nearest 5" },
            choicesValues = { 0, 1, 3, 5 },
            getFunc = function() return settings.trailLimit end,
            setFunc = function(value) settings.trailLimit = value end,
        },
        {
            type = "dropdown",
            name = "Maximum World Boss trail distance",
            tooltip = "Filter ground arrows, minimap trail dots, and the distance panel by straight-line distance to the World Boss.",
            choices = { "All", "Max 100m", "Max 500m" },
            choicesValues = { 0, 100, 500 },
            default = 0,
            getFunc = function() return settings.trailMaxDistance or 0 end,
            setFunc = function(value) settings.trailMaxDistance = value end,
        },
        {
            type = "checkbox",
            name = "Count ESO completion for boss guidance",
            tooltip = "Count bosses ESO shows as cleared when filtering trails and Pathfinder map pins. Turn off to use only Pathfinder's records on this character.",
            default = true,
            getFunc = function() return settings.useESOCompletionForGuidance end,
            setFunc = function(value)
                if settings.useESOCompletionForGuidance == value then return end
                settings.useESOCompletionForGuidance = value
                addon.InvalidateTrailCandidates()
                addon.RefreshMapPins(settings)
            end,
        },
        {
            type = "checkbox",
            name = "Include undefeated World Bosses in trails",
            tooltip = "Controls automatic trails. The map pin setting controls pin visibility separately.",
            getFunc = function() return settings.includeUndefeatedInTrails end,
            setFunc = function(value)
                settings.includeUndefeatedInTrails = value
                addon.InvalidateTrailCandidates()
            end,
        },
        {
            type = "checkbox",
            name = "Include defeated World Bosses in trails",
            tooltip = "Turn on when leading a World Boss run to guide players to bosses you've already defeated.",
            getFunc = function() return settings.includeDefeatedInTrails end,
            setFunc = function(value)
                if settings.includeDefeatedInTrails == value then return end
                settings.includeDefeatedInTrails = value
                updateTrail()
            end,
        },
        {
            type = "dropdown",
            name = "Ground trail icon",
            reference = groundDropdown,
            tooltip = "Left previews the very-close color. Right previews the collection confirmation color.",
            choices = styleNames,
            choicesValues = groundStyles,
            default = "eso",
            getFunc = function() return settings.icon end,
            setFunc = selectStyle,
        },
        {
            type = "dropdown",
            name = "World-map pin style",
            reference = mapDropdown,
            tooltip = "The left preview is undefeated. The right preview is defeated.",
            choices = mapStyleNames,
            choicesValues = mapStyles,
            default = "ESO",
            getFunc = function() return settings.mapIcon end,
            setFunc = function(style)
                if settings.mapIcon == style then return end
                settings.mapIcon = style
                mapAppearanceChanged()
            end,
        },
        mapSlider("Map pin size", "pinSize", 20, 70, "Adjust the size of Pathfinder pins."),
        mapSlider("Map pin layer", "pinLayer", 10, 200, "Higher layers draw above more map symbols."),
        colorPicker("Undefeated map pin color", settings, "undefeatedColor", mapAppearanceChanged, usesNativeIcons),
        colorPicker("Defeated map pin color", settings, "defeatedColor", mapAppearanceChanged, usesNativeIcons),
        {
            type = "checkbox",
            name = "Show undefeated World Bosses on the map",
            getFunc = function() return settings.showUndefeated end,
            setFunc = function(value)
                if settings.showUndefeated == value then return end
                settings.showUndefeated = value
                addon.UpdateMapPinVisibility(settings)
            end,
        },
        {
            type = "checkbox",
            name = "Show defeated World Bosses on the map",
            tooltip = "Controls defeated Pathfinder pins independently of automatic trails.",
            getFunc = function() return settings.showDefeated end,
            setFunc = function(value)
                if settings.showDefeated == value then return end
                settings.showDefeated = value
                addon.UpdateMapPinVisibility(settings)
            end,
        },
        { type = "header", name = "Ground trail colors" },
        colorPicker("Very close (0-100 m)", settings.groundColors, "near", addon.UpdateGroundIconPreview),
        colorPicker("Nearby (over 100-500 m)", settings.groundColors, "middle"),
        colorPicker("Distant (over 500 m)", settings.groundColors, "far"),
        colorPicker("Recently defeated (brief flash)", settings.groundColors, "defeated", addon.UpdateGroundIconPreview),
    }
    library:RegisterOptionControls(panelId, options)
    function addon.OpenSettings()
        library:OpenToPanel(panel)
    end
    addon.RegisterQuickSettings(options, addon.OpenSettings, openKeybindings, settings.quickSettingsPosition)
end
