local Addon = ChestAndSackTracker

function Addon.BuildSettingsMenu()
    local LAM = LibAddonMenu2
    if not LAM then return end

    local function GetTintedTitle()
        local sackHex = Addon.GetSackColorHex()
        local sackIcon = string.format("|t22:22:%s|t", Addon.sackIconPath)
        return string.format("|cFFD700Chest|r |c2046e5&|r %sSack|r |c2046e5Tracker|r %s", sackHex, sackIcon)
    end

    local plainSackIcon = string.format(" |t22:22:%s|t", Addon.sackIconPath)

    local panelData = {
        type = "panel",
        name = "Chest & Sack Tracker" .. plainSackIcon,
        displayName = GetTintedTitle,
        author = Addon.author,
        version = Addon.version,
        registerForRefresh = true,
        registerForDefaults = true,
    }

    local panelId = Addon.name .. "Options"
    local panelControl

    local function HookSidebarList()
        local addonList = LAM.addonList or LAMAddonSettingsWindowAddonList
        if not addonList or Addon.sidebarHooked then return end

        local dataType = ZO_ScrollList_GetDataTypeTable(addonList, 1)
        if dataType and dataType.setupCallback then
            ZO_PostHook(dataType, "setupCallback", function(control, data)
                if data and data.panel == panelControl then
                    control:SetText(GetTintedTitle())
                end
            end)
            Addon.sidebarHooked = true
        end
    end

    local function RefreshHeaderAndSidebar(panel)
        HookSidebarList()

        local target = panel or panelControl
        if target and target.data == panelData and target.label then
            target.label:SetText(GetTintedTitle())
        end

        local addonList = LAM.addonList or LAMAddonSettingsWindowAddonList
        if addonList then
            ZO_ScrollList_RefreshVisible(addonList)
        end
    end

    local chestChoices = {}
    local chestValues  = {}
    for _, item in ipairs(Addon.ChestIcons or {}) do
        local iconTag = Addon.FormatChestIcon(24, item.path, item.crop)
        table.insert(chestChoices, string.format("%s  %s", iconTag, item.name))
        table.insert(chestValues, item.path)
    end

    local optionsData = {
        {
            type = "header",
            name = "HUD Window Settings",
        },
        {
            type = "checkbox",
            name = "Show On-Screen Counter",
            tooltip = "Displays the live chest and heavy sack counter while inside a dungeon or trial.",
            getFunc = function() return Addon.sv.showHud end,
            setFunc = function(val)
                Addon.sv.showHud = val
                Addon.UpdateHud()
            end,
            default = Addon.defaults.showHud,
        },
        {
            type = "dropdown",
            name = "HUD Display Style",
            tooltip = "Choose whether the on-screen counter shows icons and text, icons only, or text only.",
            choices = { "Icons & Words", "Icons Only", "Words Only" },
            choicesValues = { "icons_and_text", "icons_only", "text_only" },
            getFunc = function() return Addon.sv.hudDisplayMode end,
            setFunc = function(val)
                Addon.sv.hudDisplayMode = val
                Addon.UpdateHud()
            end,
            default = Addon.defaults.hudDisplayMode,
        },
        {
            type = "dropdown",
            name = "Chest Icon",
            tooltip = "Choose which icon represents Treasure Chests in the HUD and chat alerts.",
            choices = chestChoices,
            choicesValues = chestValues,
            getFunc = function() return Addon.GetChestIconPath() end,
            setFunc = function(val)
                Addon.sv.chestIcon = val
                Addon.UpdateHud()
            end,
            default = Addon.defaults.chestIcon,
        },
        {
            type = "checkbox",
            name = "Lock HUD Position",
            tooltip = "Unlock to drag the counter window anywhere on your screen (also makes it visible outside dungeons).",
            getFunc = function() return Addon.sv.lockHud end,
            setFunc = function(val)
                Addon.SetHudLocked(val)
            end,
            default = Addon.defaults.lockHud,
        },
        {
            type = "colorpicker",
            name = "HUD Border Color",
            tooltip = "Customize the border color and opacity of the on-screen counter window.",
            getFunc = function()
                local c = Addon.sv.borderColor or Addon.defaults.borderColor
                return c[1], c[2], c[3], c[4] or 0.85
            end,
            setFunc = function(r, g, b, a)
                Addon.sv.borderColor = { r, g, b, a }
                Addon.UpdateHudBorder()
            end,
            default = {
                r = Addon.defaults.borderColor[1],
                g = Addon.defaults.borderColor[2],
                b = Addon.defaults.borderColor[3],
                a = Addon.defaults.borderColor[4],
            },
        },
        {
            type = "colorpicker",
            name = "Heavy Sack Color",
            tooltip = "Customize the tint and text color used for Heavy Sacks in the HUD and chat alerts.",
            getFunc = function()
                local c = Addon.sv.sackColor or Addon.defaults.sackColor
                return c[1], c[2], c[3]
            end,
            setFunc = function(r, g, b)
                Addon.sv.sackColor = { r, g, b }
                Addon.UpdateHud()
                RefreshHeaderAndSidebar()
            end,
            default = {
                r = Addon.defaults.sackColor[1],
                g = Addon.defaults.sackColor[2],
                b = Addon.defaults.sackColor[3],
            },
        },
        {
            type = "colorpicker",
            name = "HUD Background Shade (Grayscale)",
            tooltip = "Pick a background shade from pure black to white (automatically converted to grayscale).",
            getFunc = function()
                local c = Addon.sv.bgColor or Addon.defaults.bgColor
                return c[1], c[2], c[3]
            end,
            setFunc = function(r, g, b)
                -- Convert RGB to perceptual grayscale luminance
                local gray = (0.299 * r) + (0.587 * g) + (0.114 * b)
                Addon.sv.bgColor = { gray, gray, gray }
                Addon.UpdateHudAppearance()
            end,
            default = {
                r = Addon.defaults.bgColor[1],
                g = Addon.defaults.bgColor[2],
                b = Addon.defaults.bgColor[3],
            },
        },
        {
            type = "slider",
            name = "HUD Background Opacity",
            tooltip = "Adjust the transparency of the on-screen counter's dark background (0% = fully transparent).",
            min = 0,
            max = 100,
            step = 1,
            getFunc = function()
                local alpha = Addon.sv.bgAlpha ~= nil and Addon.sv.bgAlpha or Addon.defaults.bgAlpha
                return math.floor((alpha * 100) + 0.5)
            end,
            setFunc = function(val)
                Addon.sv.bgAlpha = val / 100
                Addon.UpdateHudAppearance()
            end,
            default = math.floor((Addon.defaults.bgAlpha * 100) + 0.5),
        },
                {
            type = "header",
            name = "Notifications & Tracking",
        },
        {
            type = "checkbox",
            name = "Chat Alerts on Pickup",
            tooltip = "Prints a personal message in chat each time a chest or heavy sack is found or looted.",
            getFunc = function() return Addon.sv.chatAlerts end,
            setFunc = function(val) Addon.sv.chatAlerts = val end,
            default = Addon.defaults.chatAlerts,
        },
        {
            type = "checkbox",
            name = "Post Finds to Group Chat (/p)",
            tooltip = "Announces in group chat whenever you discover a new chest or heavy sack.",
            getFunc = function() return Addon.sv.groupChatAlerts end,
            setFunc = function(val) Addon.sv.groupChatAlerts = val end,
            default = Addon.defaults.groupChatAlerts,
        },
        {
            type = "checkbox",
            name = "Run Summary on Exit",
            tooltip = "Prints your personal Looted/Found totals in chat when leaving a dungeon or trial.",
            getFunc = function() return Addon.sv.zoneSummary end,
            setFunc = function(val) Addon.sv.zoneSummary = val end,
            default = Addon.defaults.zoneSummary,
        },
        {
            type = "checkbox",
            name = "Post Run Summary to Group Chat (/p)",
            tooltip = "Posts the group's total chests and heavy sacks found to group chat when exiting a dungeon or trial (group leader only).",
            getFunc = function() return Addon.sv.groupZoneSummary end,
            setFunc = function(val) Addon.sv.groupZoneSummary = val end,
            default = Addon.defaults.groupZoneSummary,
        },
        {
            type = "checkbox",
            name = "Track Solo Dungeon Runs",
            tooltip = "Count chests and heavy sacks even when entering a dungeon or trial solo.",
            getFunc = function() return Addon.sv.soloDungeons end,
            setFunc = function(val)
                Addon.sv.soloDungeons = val
                Addon.UpdateHud()
            end,
            default = Addon.defaults.soloDungeons,
        },
        {
            type = "checkbox",
            name = "Group Sync (LibGroupBroadcast)",
            tooltip = "Share and receive chest/heavy sack locations and counts with group members running this addon.",
            getFunc = function() return Addon.sv.groupSync end,
            setFunc = function(val) Addon.sv.groupSync = val end,
            default = Addon.defaults.groupSync,
        },
        {
            type = "button",
            name = "Reset Current Run Counters",
            tooltip = "Resets the current chest and heavy sack counters to 0/0.",
            func = function() Addon.ResetCounts(false) end,
            width = "half",
        },
        {
            type = "button",
            name = "Sync With Group Now",
            tooltip = "Requests the current run's chest and heavy sack list from grouped teammates.",
            func = function()
                if Addon.RequestGroupSync then
                    Addon.RequestGroupSync()
                end
            end,
            width = "half",
        },
    }

        panelControl = LAM:RegisterAddonPanel(panelId, panelData)
    LAM:RegisterOptionControls(panelId, optionsData)

    HookSidebarList()
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", RefreshHeaderAndSidebar)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", RefreshHeaderAndSidebar)
end