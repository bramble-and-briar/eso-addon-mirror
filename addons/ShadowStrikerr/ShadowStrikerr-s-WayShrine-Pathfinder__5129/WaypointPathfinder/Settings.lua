local addon = ShadowStrikerrWaypointPathfinder
local styles = { "Chevron", "Arrowhead", "Diamond", "FlatChevron", "DoubleChevron", "NeedleArrow", "WayshrineArrow", "EsoDefault" }

ZO_CreateStringId("SI_BINDING_NAME_SHADOWSTRIKERR_WPF_SETTINGS", "Open quick settings")
ZO_CreateStringId("SI_BINDING_NAME_SHADOWSTRIKERR_WPF_GUIDANCE", "Toggle waypoint guidance")
ZO_CreateStringId("SI_BINDING_NAME_SHADOWSTRIKERR_WPF_MOVE", "Move the distance panel or compact icon")
ZO_CreateStringId("SI_BINDING_NAME_SHADOWSTRIKERR_WPF_TARGET_WAYSHRINE", "Target hovered wayshrine")

function addon.RegisterSettings()
    local lam = LibAddonMenu2
    if not lam then return end
    local settings = addon.settings
    local preview
    local function slider(name, key, min, max, tip)
        return {
            type = "slider", name = name, min = min, max = max, step = 1, tooltip = tip,
            getFunc = function() return settings[key] end,
            setFunc = function(value)
                settings[key] = value
                addon.RefreshPanel()
            end,
        }
    end
    local function refreshPreview()
        if not preview then return end
        local color = settings.groundColors.near
        preview:SetTexture(addon.GetGroundTexture(settings.icon))
        preview:SetColor(color[1], color[2], color[3], 1)
    end
    local function checkbox(name, key, tip)
        return {
            type = "checkbox",
            name = name,
            tooltip = tip,
            getFunc = function() return settings[key] end,
            setFunc = function(value)
                settings[key] = value
                addon.Refresh()
            end,
        }
    end
    local function colorPicker(name, key)
        return {
            type = "colorpicker",
            name = name,
            getFunc = function()
                local color = settings.groundColors[key]
                return color[1], color[2], color[3]
            end,
            setFunc = function(r, g, b)
                settings.groundColors[key] = { r, g, b }
                refreshPreview()
                addon.Refresh()
            end,
        }
    end

    local panelId = "ShadowStrikerrWaypointPathfinderOptions"
    local dropdownId = panelId .. "GroundStyle"
    addon.settingsPanel = lam:RegisterAddonPanel(panelId, {
        type = "panel", name = "WayShrine Pathfinder", displayName = "WayShrine Pathfinder",
        author = "ShadowStrikerr", version = "0.1.16",
        website = "https://www.esoui.com/downloads/info5129-ShadowStrikerrsWayShrinePathfinder.html",
        registerForRefresh = true,
    })
    local function onControlsCreated(createdPanel)
        if createdPanel ~= addon.settingsPanel then return end
        CALLBACK_MANAGER:UnregisterCallback("LAM-PanelControlsCreated", onControlsCreated)
        local dropdown = _G[dropdownId]
        preview = WINDOW_MANAGER:CreateControl(nil, dropdown, CT_TEXTURE)
        preview:SetDimensions(36, 36)
        preview:SetAnchor(RIGHT, dropdown.combobox, LEFT, -6, 0)
        preview:SetDrawLayer(DL_OVERLAY)
        refreshPreview()
    end
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", onControlsCreated)
    function addon.OpenSettings()
        lam:OpenToPanel(addon.settingsPanel)
    end
    lam:RegisterOptionControls(panelId, {
        {
            type = "checkbox", name = "Show Pathfinder trails",
            tooltip = "Enable ground arrows and allow minimap dots when the AUI minimap option is enabled.",
            getFunc = function() return settings.groundTrail end,
            setFunc = addon.SetGroundArrows,
        },
        checkbox("Follow recorded walked paths", "followWalkedPaths",
            "Records your overland movement locally for future waypoint routes."),
        checkbox("Show arrows through terrain", "visibleThroughTerrain"),
        {
            type = "checkbox", name = "Show dots on AUI's minimap only",
            tooltip = "Requires AUI - Advanced UI and Show Pathfinder trails.",
            getFunc = function() return settings.minimapTrail end,
            setFunc = addon.SetMinimapTrail,
        },
        {
            type = "dropdown", name = "Ground trail icon", reference = dropdownId,
            tooltip = "The preview uses the very-close waypoint color.",
            choices = { "Chevron", "Arrowhead", "Diamond", "Flat chevron", "Double chevron", "Needle arrow",
                "Wayshrine Arrow", "ESO Default Wayshrine" },
            choicesValues = styles,
            getFunc = function() return settings.icon end,
            setFunc = function(value)
                settings.icon = value
                refreshPreview()
                addon.Refresh()
            end,
        },
        { type = "header", name = "Distance panel" },
        checkbox("Show distance panel (expanded)", "showPanel"),
        checkbox("Show collapsed waypoint icon", "showCompact"),
        { type = "header", name = "Ground trail colors" },
        colorPicker("Very close (0-100 m)", "near"),
        colorPicker("Nearby (over 100-500 m)", "middle"),
        colorPicker("Distant (over 500 m)", "far"),
        { type = "header", name = "Auto Wayshrines" },
        checkbox("Show discovered wayshrine trails", "autoWayshrines",
            "Guide to wayshrines your character has already discovered. A selected waypoint takes priority."),
        {
            type = "dropdown", name = "Maximum wayshrine trails",
            choices = { "1", "2", "3", "4", "5", "All" },
            choicesValues = { 1, 2, 3, 4, 5, "all" },
            tooltip = "All shows every eligible wayshrine on this map from the enabled discovery groups.",
            getFunc = function() return settings.autoWayshrineCount end,
            setFunc = function(value)
                settings.autoWayshrineCount = value
                addon.Refresh()
            end,
            disabled = function() return not (settings.autoWayshrines or settings.autoUndiscoveredWayshrines) end,
        },
        checkbox("Show undiscovered wayshrine trails", "autoUndiscoveredWayshrines",
            "Guide to undiscovered wayshrines when ESO exposes their position on this map."),
        { type = "header", name = "Panel appearance" },
        slider("Panel text size", "panelTextSize", 12, 30),
        slider("Panel background opacity", "panelOpacity", 0, 100),
        checkbox("Show panel frame", "panelFrame"),
        checkbox("Lock distance panel", "panelLocked"),
        checkbox("Minimize distance panel to title bar", "panelMinimized"),
        {
            type = "dropdown", name = "Distance units",
            choices = { "Meters and kilometers", "Feet and miles" },
            choicesValues = { "metric", "imperial" },
            getFunc = function() return settings.distanceUnits end,
            setFunc = function(value)
                settings.distanceUnits = value
                addon.RefreshPanel()
            end,
        },
        { type = "header", name = "Ground trail appearance" },
        slider("Lighten or deepen trail colors", "groundBrightness", -50, 50,
            "Default: 0, which uses your chosen colors. Negative values deepen the colors. Positive values lighten them."),
        slider("Ground trail opacity", "groundOpacity", 0, 100,
            "Default: 100%, the original visibility. At 0% the arrows are hidden. AUI minimap dots are controlled separately."),
        {
            type = "button", name = "Reset trail appearance",
            tooltip = "Restore color adjustment to 0 and opacity to 100%. Keeps your custom distance colors.",
            func = function()
                settings.groundBrightness, settings.groundOpacity = 0, 100
                addon.RefreshPanel()
            end,
        },
        { type = "header", name = "Pause and group rally" },
        {
            type = "dropdown", name = "Paused icon alignment",
            choices = { "Left", "Right" },
            getFunc = function() return settings.pausedIconAlignment end,
            setFunc = function(value)
                settings.pausedIconAlignment = value
                addon.RefreshPanel()
            end,
        },
        checkbox("Hide paused icon in combat", "hideCollapsedInCombat"),
        checkbox("Group auto-share and auto-follow", "autoFollowGroupRally",
            "Leaders share selected wayshrines. Group members can follow recognized rally points."),
        checkbox("Announce rally in group chat", "announceRallyInPartyChat",
            "Open a Party chat draft after the map closes. Press Enter yourself to send it."),
    })
end
