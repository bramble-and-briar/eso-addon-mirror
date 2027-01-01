-- Arclight Taunt | LibAddonMenu panel, controls and settings actions
-- Loaded in manifest order; requires Core.lua and uses its shared namespace.
local A = ArclightTaunt
local T = A.T
local ALERT_SOUNDS = A.ALERT_SOUNDS
local ALERT_SOUND_CHOICES = A.ALERT_SOUND_CHOICES
local C = A.C
local FiniteBoundedNumber = A.FiniteBoundedNumber
local MAX_PER_COLUMN = A.MAX_PER_COLUMN
local MEDIA_BAR_DEFAULT = A.MEDIA_BAR_DEFAULT
local MEDIA_BAR_FLAT = A.MEDIA_BAR_FLAT
local MEDIA_FONT_DEFAULT = A.MEDIA_FONT_DEFAULT
local MEDIA_TIMER_INHERIT = A.MEDIA_TIMER_INHERIT
local defaults = A.defaults

local function ListDisplayMode(settings)
    if settings.showTauntList == false then return "hidden" end
    return settings.bossListOnly and "bosses" or "all"
end

local function WarningSoundMode(settings)
    if settings.bossAlertSound then return settings.bossEarlySound and "both" or "expired" end
    return settings.bossEarlySound and "early" or "off"
end

local function Colored(text, color)
    local hex = color
    if type(color) == "table" then
        hex = string.format("%02X%02X%02X", math.floor(color[1] * 255 + 0.5),
            math.floor(color[2] * 255 + 0.5), math.floor(color[3] * 255 + 0.5))
    end
    return "|c" .. hex .. text .. "|r"
end

-- Format only when the settings panel requests the numbers. Fixed-point
-- formatting keeps large counters out of scientific notation in Lua 5.1.
local function FormatTotal(value)
    local separator = A.language == "de" and "." or A.language == "en" and "," or " "
    local digits = string.format("%.0f", value)
    local first = (#digits - 1) % 3 + 1
    return digits:sub(1, first) .. digits:sub(first + 1):gsub("(%d%d%d)", separator .. "%1")
end

local function StatsSince()
    local date = tostring(A.tauntTotals.since)
    local year, month, day = date:sub(1, 4), date:sub(5, 6), date:sub(7, 8)
    local separator = (A.language == "de" or A.language == "ru") and "." or "/"
    local formatted = A.language == "en" and year .. "-" .. month .. "-" .. day
        or day .. separator .. month .. separator .. year
    return Colored(string.format(T("Since %s"), formatted), "AEBCCA")
end

-- One collapsible footer. Neither the layout nor its text is updated in combat.
local function RefreshStatistics(row)
    A.SetHidden(row, not A.saved.statisticsEnabled)
    if not A.saved.statisticsEnabled then return end
    local stats = A.tauntTotals
    if row.lastEnemies ~= stats.enemies then
        row.lastEnemies = stats.enemies
        row.enemies:SetText(Colored(T("Enemies taunted"), "2FE6C4") .. "\n" .. FormatTotal(stats.enemies))
    end
    if row.lastBosses ~= stats.bosses then
        row.lastBosses = stats.bosses
        row.bosses:SetText(Colored(T("Of which bosses"), "FBE5B8") .. "\n" .. FormatTotal(stats.bosses))
    end
    if row.lastSince ~= stats.since then
        row.lastSince = stats.since
        row.since:SetText(StatsSince())
    end
end
local function CreateStatistics(row)
    local width = row:GetWidth()
    local function Column(x)
        local label = A.WM:CreateControl(nil, row, CT_LABEL)
        label:SetFont("ZoFontGame")
        label:SetWidth(width / 2 - 4)
        label:SetAnchor(TOPLEFT, row, TOPLEFT, x, 0)
        return label
    end
    row.enemies, row.bosses = Column(0), Column(width / 2)
    row.since = A.WM:CreateControl(nil, row, CT_LABEL)
    row.since:SetFont("ZoFontGameSmall")
    row.since:SetAnchor(TOPLEFT, row.enemies, BOTTOMLEFT, 0, 3)
    RefreshStatistics(row)
end

local function TargetMarkerLabel()
    local label = T("ESO target markers")
    for _, name in ipairs({"TARGET_MARKER_TYPE_ONE", "TARGET_MARKER_TYPE_TWO", "TARGET_MARKER_TYPE_THREE"}) do
        local texture = A.GetTargetMarkerTexture(_G[name])
        local icon = A.InlineTargetMarker(texture, 16)
        if icon then label = label .. " " .. icon end
    end
    return label
end

-- All settings live in Settings > Add-ons > Arclight Taunt (LibAddonMenu-2.0).
-- The integration does not package or modify the third-party library.
-- Native ESO buttons in one supported LAM custom row. Equal widths and a
-- bounded font fit keep translated actions aligned without patching LAM.
local function ActionRow(actions, maxButtonWidth, managesRefresh)
    local buttons = {}
    local layout
    local function Name(action)
        if type(action.name) == "function" then return action.name() end
        return action.name
    end
    local function Disabled(action)
        if type(action.disabled) == "function" then return action.disabled() end
        return action.disabled == true
    end
    local function RefreshButtons()
        local changed = false
        for i, button in ipairs(buttons) do
            local name = Name(actions[i])
            if button.lastActionName ~= name then
                button:SetText(name)
                button.lastActionName, changed = name, true
            end
            local enabled = not Disabled(actions[i])
            if button.lastActionEnabled ~= enabled then
                button:SetEnabled(enabled)
                button.lastActionEnabled = enabled
            end
        end
        if changed and layout then layout(true) end
    end
    return {
        type = "custom", width = "full", minHeight = 40, maxHeight = 40,
        actions = actions,
        refreshFunc = RefreshButtons,
        createFunc = function(row)
            local measure = A.WM:CreateControl(nil, row, CT_LABEL)
            measure:SetDimensions(10000, 1000)
            A.SetHidden(measure, true)
            for i = 1, #actions do
                local action = actions[i]
                local button = A.WM:CreateControlFromVirtual(nil, row, "ZO_DefaultButton")
                button.lastActionName = Name(action)
                button:SetText(button.lastActionName)
                button:SetClickSound("Click")
                button.data = {tooltipText = action.tooltip}
                button:SetHandler("OnMouseEnter", ZO_Options_OnMouseEnter)
                button:SetHandler("OnMouseExit", ZO_Options_OnMouseExit)
                button:SetHandler("OnClicked", function()
                    if Disabled(action) then return end
                    action.func()
                    if not managesRefresh then
                        RefreshButtons()
                        local util = LibAddonMenu2 and LibAddonMenu2.util
                        if util and util.RequestRefreshIfNeeded then util.RequestRefreshIfNeeded(row) end
                    end
                end)
                button:GetLabelControl():SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
                buttons[i] = button
            end
            local lastWidth
            layout = function(force)
                local width = row:GetWidth()
                if not force and width == lastWidth then return end
                lastWidth = width
                local gap = 12
                local buttonWidth = math.max(1, (width - gap * (#buttons - 1)) / #buttons)
                buttonWidth = math.min(buttonWidth, maxButtonWidth or buttonWidth)
                local start = (width - buttonWidth * #buttons - gap * (#buttons - 1)) / 2
                for i, button in ipairs(buttons) do
                    button:SetDimensions(buttonWidth, 28)
                    button:ClearAnchors()
                    button:SetAnchor(TOPLEFT, row, TOPLEFT, start + (i - 1) * (buttonWidth + gap), 6)
                    local font
                    for size = 18, 14, -1 do
                        font = "$(BOLD_FONT)|" .. size .. "|soft-shadow-thin"
                        measure:SetFont(font)
                        measure:SetText(button.lastActionName)
                        if measure:GetTextDimensions() <= buttonWidth - 16 then break end
                    end
                    button:SetFont(font)
                end
            end
            row:SetHandler("OnSizeChanged", function() layout() end)
            layout()
            RefreshButtons()
        end,
    }
end

local function ProfileSection()
    local profiles = A.saved.settingsProfiles
    local dropdownName = A.ADDON .. "ProfileChoice"
    local nameDialog = "ARCLIGHT_TAUNT_PROFILE_NAME"
    local deleteDialog = "ARCLIGHT_TAUNT_PROFILE_DELETE"
    local selected = profiles.active
    local choice = {
        type = "dropdown", name = T("Saved profiles"), width = "full", reference = dropdownName,
        tooltip = T("Select a profile to load, duplicate, rename or delete."),
        scrollable = 8,
        getFunc = function() return selected end,
        setFunc = function(id)
            if A.FindSettingsProfile(id) then selected = id end
        end,
    }
    local favorite = {
        type = "dropdown", name = T("Favorite profile"), width = "full", reference = A.ADDON .. "FavoriteProfileChoice",
        tooltip = T("Choose the profile loaded by the favorite hotkey."),
        scrollable = 8,
        getFunc = function() return profiles.favorite or 0 end,
        setFunc = A.SetFavoriteSettingsProfile,
    }
    local function RefreshChoices()
        local labels, ids = {}, {}
        local names = {}
        for i, profile in ipairs(profiles.entries) do
            names[profile.name] = (names[profile.name] or 0) + 1
            ids[i] = profile.id
        end
        for i, profile in ipairs(profiles.entries) do
            labels[i] = names[profile.name] > 1 and string.format("%s (#%d)", profile.name, profile.id) or profile.name
        end
        choice.choices, choice.choicesValues = labels, ids
        local control = _G[dropdownName]
        if control then control:UpdateChoices(labels, ids) end
        local favoriteLabels, favoriteIds = {T("No favorite")}, {0}
        for i, label in ipairs(labels) do
            favoriteLabels[i + 1], favoriteIds[i + 1] = label, ids[i]
        end
        favorite.choices, favorite.choicesValues = favoriteLabels, favoriteIds
        local favoriteControl = _G[favorite.reference]
        if favoriteControl then favoriteControl:UpdateChoices(favoriteLabels, favoriteIds) end
    end
    local loadRow = ActionRow({
        {name = T("Load profile"), disabled = function() return selected == profiles.active end,
            tooltip = T("Apply the selected profile immediately."),
            func = function() A.LoadSettingsProfile(selected) end},
        {name = T("Create"), tooltip = T("Save your current settings under a new name and activate it."),
            func = function() ZO_Dialogs_ShowDialog(nameDialog, {}) end},
        {name = T("Duplicate"), tooltip = T("Copy the selected profile without loading it."),
            func = function()
                local name = A.SuggestSettingsProfileCopyName(selected)
                if name then ZO_Dialogs_ShowDialog(nameDialog, {id = selected, duplicate = true}, {initialEditText = name}) end
            end},
    }, nil, true)
    local manageRow = ActionRow({
        {name = T("Rename"), tooltip = T("Rename the selected profile."),
            func = function()
                local profile = A.FindSettingsProfile(selected)
                if profile then ZO_Dialogs_ShowDialog(nameDialog, {id = selected}, {initialEditText = profile.name}) end
            end},
        {name = T("Delete"), tooltip = T("Delete the selected profile. Switch away before deleting the active profile."),
            disabled = function() return not A.CanDeleteSettingsProfile(selected) end,
            func = function()
                local profile = A.FindSettingsProfile(selected)
                if profile then ZO_Dialogs_ShowDialog(deleteDialog, {id = selected}, {mainTextParams = {profile.name}}) end
            end},
    }, 170, true)

    local cancel = {text = T("Cancel"), keybind = "DIALOG_NEGATIVE"}
    ZO_Dialogs_RegisterCustomDialog(nameDialog, {
        title = {text = T("Profile name")},
        mainText = {text = T("Enter a profile name.")},
        editBox = {maxInputCharacters = 128, selectAll = true},
        buttons = {
            {text = function(dialog)
                    if dialog.data.duplicate then return T("Duplicate") end
                    return dialog.data.id and T("Rename") or T("Create")
                end,
                keybind = "DIALOG_PRIMARY", noReleaseOnClick = true, callback = function(dialog)
                    local id, name = dialog.data.id, ZO_Dialogs_GetEditBoxText(dialog)
                    local applied
                    if dialog.data.duplicate then applied = A.DuplicateSettingsProfile(id, name)
                    elseif id then applied = A.RenameSettingsProfile(id, name)
                    else applied = A.CreateSettingsProfile(name) end
                    if applied then ZO_Dialogs_ReleaseDialogOnButtonPress(dialog) end
                end},
            cancel,
        },
    })
    ZO_Dialogs_RegisterCustomDialog(deleteDialog, {
        title = {text = T("Delete profile")},
        mainText = {text = T("Permanently delete the profile <<1>>?")},
        buttons = {
            {text = T("Delete"), keybind = "DIALOG_PRIMARY", callback = function(dialog)
                A.DeleteSettingsProfile(dialog.data.id)
            end},
            cancel,
        },
    })
    function A.RefreshProfileControls(catalogChanged, selectedId)
        if selectedId then selected = selectedId end
        if catalogChanged then RefreshChoices() end
        if A.settingsOpen then A.RefreshSettingsPanel() end
    end
    RefreshChoices()
    return {
        type = "submenu", name = T("Profiles"), width = "full", reference = A.ADDON .. "MenuProfiles",
        controls = {
            {type = "description", width = "full", text = function()
                local profile = A.FindSettingsProfile(profiles.active)
                return string.format(T("Active profile: %s"), profile.name)
                    .. "\n" .. T("Changes are saved automatically. Defaults only resets the active profile.")
            end},
            choice,
            loadRow,
            manageRow,
            favorite,
            {type = "checkbox", name = T("Show profile notifications"), width = "full",
                getFunc = function() return A.saved.showProfileNotifications end,
                setFunc = A.SetProfileNotifications,
                tooltip = T("Show a short message when a profile is activated.")},
            {type = "description", width = "full", text = T("Assign hotkeys in ESO Controls under Arclight Taunt.")},
        },
    }
end

local function MakeSettings()
    local LAM = LibAddonMenu2
    if not LAM then return end -- manifest dependency should normally guarantee it

    local panelName = "ArclightTauntSettings"
    local function FinishListDrag()
        if not A.dragActive then return end
        A.SavePosition()
        A.dragActive = false
    end
    local resettingDefaults
    local function ResetDefaults()
        if resettingDefaults then return end
        resettingDefaults = true
        local ok, err = pcall(A.ResetActiveProfileSettings)
        resettingDefaults = false
        if not ok then error(err, 0) end
    end
    local panelData = {
        type = "panel",
        -- LAM deliberately strips markup from the LEFT addon list; only the
        -- panel title and author are reliably colourable without patching LAM.
        name = "Arclight Taunt",
        displayName = "|c2FE6C4Arclight Taunt|r",
        author = "|cF7B95BtareN|r",
        version = "1.6.0",
        website = "https://www.esoui.com/downloads/info5008-ArclightTauntMulti-TargetTankHUD.html",
        feedback = "https://www.esoui.com/downloads/info5008-ArclightTauntMulti-TargetTankHUD.html#comments",
        registerForRefresh = true,
        registerForDefaults = true,
        resetFunc = ResetDefaults,
    }
    local panel = LAM:RegisterAddonPanel(panelName, panelData)
    -- LAM's native confirmation invokes this registered panel method.
    -- Keep that dialog and its final refresh, but skip per-widget setters.
    -- LAM can register alternate, non-keyboard options without a panel object.
    if panel then
        function panel:ForceDefaults()
            if resettingDefaults then return end
            ResetDefaults()
            CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", self)
        end
    end
    A.RefreshSettingsPanel = function()
        if panel and not resettingDefaults then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", panel) end
    end
    local totalsHelp = T("Track enemies once per fight for this character. Only ESO-confirmed bosses count. Turning this off pauses and hides statistics for all characters without deleting them.")
    local resetTitle = T("Reset statistics")
    local resetWarning = T("Reset both counters and the start date for this character? This cannot be undone. Other characters and profiles are unaffected.")
    local function ResetTotals()
        A.ResetTauntTotals()
        A.RefreshSettingsPanel()
    end

    local function DisplayMediaChoices(keys)
        local labels = {}
        for i, key in ipairs(keys) do labels[i] = A.TStored(key) end
        return labels
    end
    local soundChoices = {}
    for i, key in ipairs(ALERT_SOUND_CHOICES) do soundChoices[i] = A.TStored(key) end
    local selectionKeys = {pinBosses = true, bossListOnly = true, columns = true, limit = true, showExpired = true}
    local function UpdateSaved(key, value)
        if key == "barDisplay" or key == "width" then FinishListDrag() end
        local saved = A.saved
        local reselect = saved[key] ~= value and (selectionKeys[key]
            or (key == "bossMode" and (saved.pinBosses or saved.bossListOnly)))
        saved[key] = value
        if key == "reticleBossOnly" then
            A.reticleDirty = true
        end
        A.Tick(reselect)
    end
    local function ChangeBossLossChannels(textEnabled, soundEnabled)
        local saved = A.saved
        if saved.bossAlertText ~= textEnabled or saved.bossAlertSound ~= soundEnabled then
            A.CaptureBossLossChannels(saved.bossAlertText, saved.bossAlertSound)
            saved.bossAlertText, saved.bossAlertSound = textEnabled, soundEnabled
        end
    end
    local function UpdateLayout(key, value)
        if key == "x" or key == "y" or key == "scale" or key == "width" then FinishListDrag() end
        A.saved[key] = value
        A.screenX, A.screenY = nil, nil
        if key == "scale" then A.renderScale = nil end
        A.Layout()
        if key == "scale" then A.ApplyMedia() end -- recalculate physical bar pixels
        A.Tick()
    end
    -- Only plain saved controls use these helpers. Tracking resets, warning
    -- dismissal and other special actions remain explicit in their own setters.
    local function Checkbox(key, data)
        data.type = "checkbox"
        data.getFunc = function() return A.saved[key] end
        data.setFunc = function(value) UpdateSaved(key, value) end
        data.default = defaults[key]
        return data
    end
    local function UrgencyPicker(key, name)
        local hex=defaults[key]
        return {
            type="colorpicker", name=T(name), width="half",
            tooltip=T("Custom fill and stripe colors. Numeric text may be lightened for readability."),
            disabled=function() return A.saved.colorProfile~="custom" end,
            getFunc=function() return A.GetCustomUrgencyColor(key) end,
            setFunc=function(r,g,b) A.SetCustomUrgencyColor(key,r,g,b) end,
            default={r=tonumber(hex:sub(1,2),16)/255,g=tonumber(hex:sub(3,4),16)/255,b=tonumber(hex:sub(5,6),16)/255,a=1},
        }
    end
    local function ValueDropdown(key, data)
        data.type = "dropdown"
        data.getFunc = function() return A.saved[key] end
        data.setFunc = function(value)
            if A.ChoicePresent(data.choicesValues, value) then UpdateSaved(key, value) end
        end
        data.default = defaults[key]
        return data
    end
    local mediaSpecs = {}
    local function MediaDropdown(key, spec, data)
        local keys = A.BuildMediaChoices(spec.kind, spec.first, spec.alternative, A.saved[key])
        data.type, data.reference = "dropdown", A.ADDON .. spec.reference
        data.choices, data.choicesValues = DisplayMediaChoices(keys), keys
        data.getFunc = function()
            return A.ChoicePresent(data.choicesValues, A.saved[key]) and A.saved[key] or defaults[key]
        end
        data.setFunc = function(value)
            if not A.ChoicePresent(data.choicesValues, value) then return end
            A.saved[key] = value
            A.ApplyMedia()
            A.Tick()
        end
        data.default = defaults[key]
        spec.savedKey, spec.option = key, data
        mediaSpecs[data.reference] = spec
        return data
    end
    -- Compact native actions avoid LAM's separate label/value checkbox lines.
    -- Names expose current state; each click toggles the same existing setting.
    local function QuickToggle(label, data)
        data.settingName = label
        data.tooltip = label .. "\n" .. data.tooltip
        data.func = function() data.setFunc(not data.getFunc()) end
        return data
    end
    local previewAction = QuickToggle(T("Show preview"), {
        name = function() return A.demo and T("Hide preview") or T("Show preview") end,
        tooltip = T("Shows a varied combat preview of the taunt list. Pause it to adjust your setup."),
        getFunc = function() return A.demo end,
        setFunc = function(value)
            if (A.demo == true) == (value == true) then return end
            A.SetDemoEnabled(value); A.Tick()
        end,
        default = false,
    })
    local pauseAction = QuickToggle(T("Pause preview"), {
        name = function() return A.demoPausedAt and T("Resume") or T("Pause") end,
        tooltip = T("Freezes preview timers and arrivals. Resume without restarting; ending preview clears pause."),
        disabled = function() return not A.demo end,
        getFunc = function() return A.demoPausedAt ~= nil end,
        setFunc = function(value)
            if not A.demo then return end
            A.SetDemoPaused(value); A.Tick()
        end,
        default = false,
    })
    local lockAction = QuickToggle(T("Lock position"), {
        name = function() return A.saved.lockPosition ~= false and T("Position: locked") or T("Position: unlocked") end,
        tooltip = T("Locked by default. Unlock to drag visible displays; previews and combat tracking keep running."),
        getFunc = function() return A.saved.lockPosition ~= false end,
        setFunc = function(value) A.SetPositionLocked(value) end,
        default = defaults.lockPosition,
    })
    local barAction = QuickToggle(T("Full-row bars"), {
        name = function() return A.saved.barDisplay == "full" and T("Bars: full row") or T("Bars: narrow") end,
        tooltip = T("Narrow: countdown below the name. Full row: a colored fill drains with the timer. Names and urgency stay visible."),
        getFunc = function() return A.saved.barDisplay == "full" end,
        setFunc = function(value)
            if type(value) ~= "boolean" then return end
            UpdateSaved("barDisplay", value and "full" or "compact")
        end,
        default = defaults.barDisplay == "full",
    })
    local contrastAction = QuickToggle(T("High contrast"), {
        name = function()
            return A.saved.highContrast and Colored(T("Contrast: on"), "FFFFFF")
                or Colored(T("Contrast: off"), "AEBCCA")
        end,
        tooltip = T("Vivid colors and shaded surfaces in both styles. Fonts stay unchanged; focus remains outside the row. Disabling restores your saved appearance."),
        getFunc = function() return A.saved.highContrast end,
        setFunc = function(value)
            A.saved.highContrast = value == true
            A.ApplyMedia(); A.Tick()
        end,
        default = defaults.highContrast,
    })
    local highlightAction = QuickToggle(T("Highlight current target"), {
        name = function()
            return A.saved.highlightTarget and Colored(T("Highlight: on"), "D4F0FF")
                or Colored(T("Highlight: off"), "AEBCCA")
        end,
        tooltip = T("Highlights your current tracked target. Choose Subtle or Strong under Appearance & readability."),
        getFunc = function() return A.saved.highlightTarget end,
        setFunc = function(value)
            A.saved.highlightTarget = value == true
            A.Tick()
        end,
        default = defaults.highlightTarget,
    })
    local options = {
        { type = "header", name = T("Quick settings"), width = "full" },
        ActionRow({previewAction, pauseAction, lockAction}),
        ActionRow({barAction, contrastAction, highlightAction}),
        ProfileSection(),
        {
            type = "submenu", name = T("Taunt list"), width = "full", reference = A.ADDON .. "MenuLayout",
            controls = {
                {
                    type = "dropdown", name = T("List display"), width = "full",
                    tooltip = T("Shows all tracked enemies, the boss-detection selection, or hides the list. Preview, tracking and warnings remain available."),
                    choices = {T("All tracked enemies"), T("Boss detection selection"), T("Hidden")},
                    choicesValues = {"all", "bosses", "hidden"},
                    getFunc = function() return ListDisplayMode(A.saved) end,
                    setFunc = function(value)
                        if value ~= "all" and value ~= "bosses" and value ~= "hidden" then return end
                        A.ClearTauntListVisibilityOverride()
                        local saved = A.saved
                        saved.showTauntList = value ~= "hidden"
                        if saved.showTauntList then UpdateSaved("bossListOnly", value == "bosses") else A.Tick() end
                    end,
                    default = ListDisplayMode(defaults),
                },
                Checkbox("pinBosses", {
                        name = T("Pin bosses to top"), width = "full",
                        tooltip = T("Pins highlighted bosses and strong enemies above other targets, expired first. Active entries sort by time. Default: off."),
                    }),
                { type = "header", name = Colored(T("Size & spacing"), "AEBCCA"), width = "full" },
                {
                    type = "slider", name = T("List size (%)"), width = "half",
                    min = 70, max = 160, step = 5,
                    getFunc = function() return math.floor(A.saved.scale * 100 + 0.5) end,
                    setFunc = function(value) UpdateLayout("scale", value / 100) end,
                    default = math.floor(defaults.scale * 100 + 0.5),
                },
                {
                        type = "slider", name = T("Column width (pixels)"), width = "half",
                        tooltip = T("Wider rows leave more space for long names. With two columns, each has this width."),
                        min = 240, max = 360, step = 10,
                        getFunc = function() return A.saved.width end,
                        setFunc = function(value) UpdateSaved("width", math.floor(value)) end,
                        default = defaults.width,
                    },
                {
                        type = "slider", name = T("Extra row height (px)"), width = "half",
                        tooltip = T("Extra height above the font/bar minimum, 1 UI pixel per step. Zero is the compact readable minimum; fonts and bar thickness stay unchanged."),
                        min = 0, max = 40, step = 1,
                        getFunc = function() return A.saved.rowHeightExtra or 0 end,
                        setFunc = function(value)
                            UpdateSaved("rowHeightExtra", math.floor(FiniteBoundedNumber(value, 0, 0, 40) + 0.5))
                        end,
                        default = function()
                            local full = A.saved.barDisplay == "full"
                            return math.max(0, (full and A.ROW_HEIGHT or A.COMPACT_ROW_HEIGHT) - A.MinimumRowHeight(full))
                        end,
                    },
                {
                        type = "slider", name = T("Enemy row spacing (pixels)"), width = "half",
                        tooltip = T("Row spacing; target focus reserves at least 2 px without changing this setting. Default: 2 px."),
                        min = 0, max = 8, step = 1,
                        getFunc = function() return A.saved.rowGap end,
                        setFunc = function(value) UpdateSaved("rowGap", math.floor(value)) end,
                        default = defaults.rowGap,
                    },
                ValueDropdown("columns", {
                        name = T("Columns"), width = "half",
                        tooltip = T("One column saves width; two columns save height."),
                        choices = {T("One column"), T("Two columns")}, choicesValues = {1, 2},
                    }),
                {
                        type = "slider", name = T("Rows per column"), width = "half",
                        tooltip = T("Hidden entries: +N. Active taunts sort by expiry; pinned bosses keep priority."),
                        min = 4, max = MAX_PER_COLUMN, step = 1,
                        getFunc = function() return A.saved.limit end,
                        setFunc = function(value) UpdateSaved("limit", math.floor(value)) end,
                        default = defaults.limit,
                    },
                Checkbox("mirrorTauntList", {
                        name = T("Mirror taunt list"), width = "full",
                        tooltip = T("Timers left, names right, skulls fixed beside the right stripe. Bars empty left to right; columns mirror too. Text and sorting stay unchanged."),
                    }),
                {
                        type = "checkbox", name = T("Grow list upward"), width = "full",
                        tooltip = T("New rows grow upward from a fixed bottom edge. Switching tries to preserve the visible position."),
                        getFunc = function() return A.saved.growUp end,
                        setFunc = function(value)
                            if value == A.saved.growUp then return end
                            FinishListDrag()
                            local y = value and A.root:GetBottom() or A.root:GetTop()
                            A.saved.y = math.floor(y + 0.5)
                            A.saved.growUp = value
                            A.screenX, A.screenY = nil, nil
                            A.Layout()
                            A.Tick()
                        end,
                        default = defaults.growUp,
                    },
                { type = "header", name = Colored(T("Position & visibility"), "AEBCCA"), width = "full" },
                Checkbox("hideInMenus", {
                        name = T("Hide list in menus"), width = "full",
                        tooltip = T("Hides the list in menus. Preview stays visible."),
                    }),
                Checkbox("fitToScreen", {
                        name = T("Shrink list to fit"), width = "full",
                        tooltip = T("Automatically shrinks the list to fit the screen. Position always stays on screen; your saved size and position are preserved."),
                    }),
                {
                        type = "slider", name = T("Position X (pixels)"), width = "half",
                        tooltip = T("Horizontal distance from screen left; alternatively drag the HUD."),
                        min = 0, max = 3840, step = 1,
                        getFunc = function() return A.saved.x end,
                        setFunc = function(value) UpdateLayout("x", math.floor(value)) end,
                        default = defaults.x,
                    },
                {
                        type = "slider", name = T("Position Y (pixels)"), width = "half",
                        tooltip = T("Position of the list anchor from the screen top: upper edge normally, lower edge when growing upward."),
                        min = 0, max = 2160, step = 1,
                        getFunc = function() return A.saved.y end,
                        setFunc = function(value) UpdateLayout("y", math.floor(value)) end,
                        default = defaults.y,
                    },
                ActionRow({{
                        name=T("Reset position"),
                        tooltip=T("Reset only the HUD position to its default."),
                        func=function()
                            FinishListDrag()
                            A.saved.x,A.saved.y=defaults.x,defaults.y;A.screenX,A.screenY=nil,nil
                            A.Layout();A.Tick()
                        end,
                    }}, 280),
            },
        },
        {
            type = "submenu", name = T("Boss warnings"), width = "full", reference = A.ADDON .. "MenuBosses",
            controls = {
                ActionRow({
                    {
                        name = function() return A.IsBossWarningPreviewActive() and T("Stop warning test") or T("Test warning") end,
                        tooltip = T("Runs early, expiry, then both with enabled sounds. Click again to stop. Real warnings take priority."),
                        disabled = function() return not A.IsBossWarningPreviewActive() and not A.CanPreviewBossWarnings() end,
                        func = function() A.ToggleBossWarningPreview(); A.Tick() end,
                    },
                }, 280),
                {
                    type="checkbox",name=Colored(T("Boss warning banner"),C.alertEdge),width="full",
                    tooltip=T("Banner on boss taunt expiry. Default: on. No alert after a re-taunt or combat end."),
                    getFunc=function() return A.saved.bossAlertText end,
                    setFunc=function(value)
                        ChangeBossLossChannels(value, A.saved.bossAlertSound)
                        A.Tick()
                        if not value then A.HideBossWarning("expired") end
                    end,
                    default=defaults.bossAlertText,
                },
                {
                    type="checkbox",name=Colored(T("Boss taunt early warning"),C.safe),width="full",
                    tooltip=T("Early warning before boss taunt expiry, below the expiration banner when needed. Clears on expiry, re-taunt or recognized death. Default: on; audio optional."),
                    getFunc=function() return A.saved.bossEarlyWarning end,
                    setFunc=function(value) UpdateSaved("bossEarlyWarning",value);if not value then A.HideBossWarning("early") end end,
                    default=defaults.bossEarlyWarning,
                },
                Checkbox("bossAlertElites", {
                        name = T("Also show banners for strong enemies"), width = "full",
                        tooltip = T("Include strong enemies selected under Targets & markers in your enabled boss warnings and sounds."),
                        disabled = function() return A.saved.bossMode == "strict" end,
                    }),
                {
                    type="dropdown",name=T("Play warning sound"),width="full",
                    tooltip=T("Sound on expiry, early warning, both or off. Early audio requires early warnings. Expiration has priority; cooldowns are separate."),
                    choices={T("Off"),T("Only on expiry"),T("Only for early warning"),T("Both warnings")},
                    choicesValues={"off","expired","early","both"},
                    getFunc=function() return WarningSoundMode(A.saved) end,
                    setFunc=function(value)
                        if value~="off" and value~="expired" and value~="early" and value~="both" then return end
                        ChangeBossLossChannels(A.saved.bossAlertText, value=="expired" or value=="both")
                        A.saved.bossEarlySound=value=="early" or value=="both"
                        A.Tick()
                    end,
                    default=WarningSoundMode(defaults),
                },
                {
                    type="dropdown",name=Colored(T("Expiry warning sound"),C.alertEdge),width="half",
                    reference=A.ADDON.."ExpirySoundChoice",
                    tooltip=T("Native ESO sounds. Test playback with Test warning; a listed sound may be silent on your client."),
                    scrollable=true,
                    disabled=function() return not A.saved.bossAlertSound end,
                    choices=soundChoices,choicesValues=ALERT_SOUND_CHOICES,
                    getFunc=function() return A.saved.bossAlertSoundKey end,
                    setFunc=function(value) if ALERT_SOUNDS[value] then UpdateSaved("bossAlertSoundKey",value) end end,
                    default=defaults.bossAlertSoundKey,
                },
                {
                    type="dropdown",name=Colored(T("Early warning sound"),C.safe),width="half",
                    reference=A.ADDON.."EarlySoundChoice",
                    scrollable=true,
                    tooltip=T("Default: Duel boundary warning. The test plays it if early audio is enabled and no real expiration warning has priority."),
                    disabled=function() return not A.saved.bossEarlyWarning or not A.saved.bossEarlySound end,
                    choices=soundChoices,choicesValues=ALERT_SOUND_CHOICES,
                    getFunc=function() return A.saved.bossEarlySoundKey end,
                    setFunc=function(value) if ALERT_SOUNDS[value] then UpdateSaved("bossEarlySoundKey",value) end end,
                    default=defaults.bossEarlySoundKey,
                },
                { type = "header", name = Colored(T("Warning layout & timing"), "AEBCCA"), width = "full" },
                {
                    type="slider",name=T("Early warning lead time (s)"),width="half",min=1,max=4,step=0.5,decimals=1,
                    disabled=function() return not A.saved.bossEarlyWarning end,
                    getFunc=function() return A.saved.bossEarlySeconds end,
                    setFunc=function(value) UpdateSaved("bossEarlySeconds",math.floor(value*2+0.5)/2) end,
                    default=defaults.bossEarlySeconds,
                },
                {
                    type="slider",name=T("Expiry warning duration (s)"),width="half",min=1,max=4,step=0.5,decimals=1,
                    tooltip=T("Expiration warning duration. The test uses the early lead time and keeps the expiration banner for at least 2 s."),
                    disabled=function() return not A.saved.bossAlertText end,
                    getFunc=function() return A.saved.bossAlertDuration end,
                    setFunc=function(value) UpdateSaved("bossAlertDuration",math.floor(FiniteBoundedNumber(value,defaults.bossAlertDuration,1,4)*2+0.5)/2) end,
                    default=defaults.bossAlertDuration,
                },
                {
                        type = "slider", name = T("Warning opacity (%)"), width = "half",
                        tooltip = T("Adjusts the banner background; text and countdown stay unchanged."),
                        min = 60, max = 100, step = 1,
                        getFunc = function() return A.saved.bossAlertOpacity end,
                        setFunc = function(value)
                            A.saved.bossAlertOpacity = value
                            for kind, alert in pairs(A.bossAlerts) do
                                if alert.backgroundControl then
                                    A.ApplyAlertPalette(kind, alert)
                                end
                            end
                        end,
                        default = defaults.bossAlertOpacity,
                    },
                {
                        type = "slider", name = T("Warning offset from top"), width = "half",
                        tooltip = T("Only moves the boss warning; independent of the enemy list."),
                        min = 50, max = 600, step = 5,
                        getFunc = function() return A.saved.bossAlertOffsetY end,
                        setFunc = function(value)
                            A.saved.bossAlertOffsetY = value
                            A.PositionBossAlerts()
                        end,
                        default = defaults.bossAlertOffsetY,
                    },
            },
        },
        {
            type = "submenu", name = T("Crosshair"), width = "full", reference = A.ADDON .. "MenuCrosshair",
            controls = {
                {
                    type = "checkbox", name = T("Crosshair indicator"), width = "full",
                    tooltip = T("Shows your confirmed taunt in combat as a circle or bar. Use its own preview to set it up."),
                    getFunc = function() return A.saved.reticleStyle ~= "off" end,
                    setFunc = A.SetReticleEnabled,
                    default = defaults.reticleStyle ~= "off",
                },
                {
                    type = "dropdown", name = T("Indicator style"), width = "full",
                    choices = {T("Circle"), T("Bar")}, choicesValues = {"circle", "bar"},
                    disabled = function() return A.saved.reticleStyle == "off" end,
                    getFunc = function() return A.saved.reticleLastStyle end,
                    setFunc = A.SelectReticleShape,
                    default = defaults.reticleLastStyle,
                },
                {
                    type = "checkbox", name = T("Show indicator preview"), width = "full",
                    tooltip = T("Repeats a taunt countdown through all urgency stages, independently of the list. Ends when settings close or combat begins."),
                    disabled = function() return A.saved.reticleStyle == "off" end,
                    getFunc = function() return A.reticlePreview == true end,
                    setFunc = A.SetReticlePreviewEnabled,
                    default = false,
                },
                {
                    type = "dropdown", name = T("Preview crosshair"), width = "full",
                    tooltip = T("ESO's small or large crosshair as a placement reference during indicator preview and dragging. Does not change the game's crosshair."),
                    choices = {T("Small"), T("Large")}, choicesValues = {"small", "large"},
                    disabled = function()
                        return A.saved.reticleStyle == "off" or not (A.reticlePreview or A.IsReticleMoving())
                    end,
                    getFunc = function() return A.reticlePreviewCrosshair or "large" end,
                    setFunc = A.SetReticlePreviewCrosshair,
                    default = "large",
                },
                Checkbox("reticleBossOnly", {
                    name = T("Filter by boss detection"), width = "full",
                    tooltip = T("Uses the enemy selection under Targets & markers. The list filter and crosshair preview are independent."),
                    disabled = function() return A.saved.reticleStyle == "off" end,
                }),
                Checkbox("showUnconfirmedReticle", {
                    name=T("Show unconfirmed symbol"), width="full",
                    tooltip=T("When no own taunt is confirmed, show [!]. This does not prove the enemy is untaunted or aggro has changed."),
                    disabled=function() return A.saved.reticleStyle=="off" end,
                }),
                { type = "header", name = Colored(T("Size & appearance"), "AEBCCA"), width = "full" },
                {
                    type = "slider", name = T("Indicator size (pixels)"), width = "full",
                    tooltip = T("Circle frame size; the bar is twice as wide. Size stays constant as urgency changes."),
                    min = 16, max = 40, step = 1,
                    disabled = function() return A.saved.reticleStyle == "off" end,
                    getFunc = function() return A.saved.reticleSize end,
                    setFunc = function(value) A.SetReticleGeometry("reticleSize", math.floor(value)) end,
                    default = function() return A.ReticleProfileDefaults().size end,
                },
                {
                    type = "slider", name = T("Indicator thickness"), width = "half",
                    tooltip = T("Bar: height in pixels. Circle: relative line weight, scaled with its size. Each shape remembers its own value."),
                    min = 2, max = 8, step = 0.5, decimals = 1,
                    disabled = function() return A.saved.reticleStyle == "off" end,
                    getFunc = function() return A.saved[A.ReticleThicknessKey()] end,
                    setFunc = A.SetReticleThickness,
                    default = function() return defaults[A.ReticleThicknessKey()] end,
                },
                {
                    type = "slider", name = T("Track opacity (%)"), width = "half",
                    tooltip = T("Opacity of the empty circle or bar track. Countdown fill and light edge stay unchanged."),
                    min = 0, max = 100, step = 1,
                    disabled = function() return A.saved.reticleStyle == "off" end,
                    getFunc = function() return A.saved.reticleTrackOpacity end,
                    setFunc = function(value) A.SetReticleGeometry("reticleTrackOpacity", math.floor(A.Clamp(value, 0, 100) + 0.5)) end,
                    default = defaults.reticleTrackOpacity,
                },
                { type = "header", name = Colored(T("Position"), "AEBCCA"), width = "full" },
                {
                    type = "slider", name = T("Horizontal offset (px)"), width = "half",
                    tooltip = T("From screen center: negative moves left, positive right. Drag the indicator or enter an exact value."),
                    min = -10000, max = 10000, step = 1,
                    disabled = function() return A.saved.reticleStyle == "off" end,
                    getFunc = function() return A.saved.reticleOffsetX end,
                    setFunc = function(value) A.SetReticleGeometry("reticleOffsetX", math.floor(A.Clamp(value, -10000, 10000))) end,
                    default = function() return A.ReticleProfileDefaults().x end,
                },
                {
                    type = "slider", name = T("Vertical offset (px)"), width = "half",
                    tooltip = T("From screen center: negative moves up, positive down. Each shape keeps its own position."),
                    min = -10000, max = 10000, step = 1,
                    disabled = function() return A.saved.reticleStyle == "off" end,
                    getFunc = function() return A.saved.reticleOffsetY end,
                    setFunc = function(value) A.SetReticleGeometry("reticleOffsetY", math.floor(A.Clamp(value, -10000, 10000))) end,
                    default = function() return A.ReticleProfileDefaults().y end,
                },
                ActionRow({{
                    name = T("Center circle"),
                    tooltip = T("Centers the circle on ESO's crosshair and sets its size to 40 pixels. Adjust size or drag it afterwards if needed; it does not follow later reticle changes."),
                    disabled = function() return A.saved.reticleStyle ~= "circle" end,
                    func = function() A.CenterReticleCircle() end,
                }, {
                    name = T("Reset placement"),
                    tooltip = T("Restores only this indicator's position. Size and appearance stay unchanged."),
                    disabled = function() return A.saved.reticleStyle == "off" end,
                    func = A.ResetReticlePosition,
                }}),
                ActionRow({{
                    name = T("Reset crosshair settings"),
                    tooltip = T("Restores size, thickness, background opacity and position of the selected shape. Activation, the other shape and boss settings stay unchanged."),
                    func = A.ResetReticleSettings,
                }}, 280),
            },
        },
        {
            type = "submenu", name = T("Appearance & text"), width = "full", reference = A.ADDON .. "MenuAppearance",
            controls = {
                MediaDropdown("barKey", {reference="BarChoice", kind="statusbar",
                    first=MEDIA_BAR_DEFAULT, alternative=MEDIA_BAR_FLAT}, {
                        name = T("Bar texture"), width = "full",
                        disabled = function() return A.saved.barDisplay == "full" or A.saved.highContrast end,
                        tooltip = T("Narrow bars: Signature (default), segmented Signal or Flat. More via LibMediaProvider. High contrast uses Signature without changing your selection."),
                    }),
                {
                        type = "slider", name = T("Bar thickness (pixels)"), width = "half",
                        disabled = function() return A.saved.barDisplay == "full" end,
                        tooltip = T("Narrow bars: 2–6 px; high contrast uses at least 5 px without changing your setting. Full-row fills use the entire row height."),
                        min = 2, max = 6, step = 1,
                        getFunc = function() return A.saved.barHeight end,
                        setFunc = function(value)
                            A.saved.barHeight = math.floor(value)
                            A.ApplyMedia()
                            A.Tick()
                        end,
                        default = defaults.barHeight,
                    },
                {
                        type = "slider", name = T("Background opacity (%)"), width = "half",
                        disabled = function() return A.saved.highContrast end,
                        min = 25, max = 100, step = 5,
                        getFunc = function() return math.floor(A.saved.opacity * 100 + 0.5) end,
                        setFunc = function(value) UpdateSaved("opacity", value / 100) end,
                        default = math.floor(defaults.opacity * 100 + 0.5),
                    },
                {
                        type = "checkbox", name = T("Bright bar track"), width = "half",
                        disabled = function() return A.saved.highContrast or A.saved.barDisplay == "full" end,
                        tooltip = T("Brightens the empty narrow-bar track. Off: plain dark track."),
                        getFunc = function() return A.saved.texturedTrack end,
                        setFunc = function(value)
                            A.saved.texturedTrack = value
                            A.ApplyMedia()
                            A.Tick()
                        end,
                        default = defaults.texturedTrack,
                    },
                Checkbox("subtleWarningBg", {
                        disabled = function() return A.saved.highContrast or A.saved.barDisplay == "full" end,
                        name = T("Tint near expiry"), width = "half",
                        tooltip = T("Subtle urgency-colored row backgrounds near expiry. Timer and stripe keep their urgency colors."),
                    }),
                {
                    type = "dropdown", name = T("Highlight strength"), width = "full",
                    tooltip = T("Subtle: pale outline and light sweep. Strong: wider outline and a brief reflection on target changes."),
                    choices = {T("Subtle"), T("Strong")}, choicesValues = {"subtle", "strong"},
                    disabled = function() return not A.saved.highlightTarget end,
                    getFunc = function() return A.saved.targetHighlightStyle end,
                    setFunc = function(value)
                        if value ~= "subtle" and value ~= "strong" then return end
                        A.saved.targetHighlightStyle = value
                        A.ApplyMedia(); A.Tick()
                    end,
                    default = defaults.targetHighlightStyle,
                },
                {
                        type = "checkbox", name = T("Reduce animations"), width = "full",
                        tooltip = T("Stops row transitions, light effects and banner fades. Countdown bars stay smooth; warnings and sounds stay active."),
                        getFunc = function() return A.saved.reduceAnimations end,
                        setFunc = function(value)
                            A.saved.reduceAnimations = value == true
                            A.RefreshAnimationMode()
                        end,
                        default = defaults.reduceAnimations,
                    },
                { type = "header", name = Colored(T("Fonts"), "AEBCCA"), width = "full" },
                MediaDropdown("fontKey", {reference="FontChoice", kind="font", first=MEDIA_FONT_DEFAULT}, {
                        name = T("Font"), width = "full",
                        tooltip = T("Font for enemy names and warning banners. Default: ESO font; custom font support varies by language."),
                    }),
                MediaDropdown("timerFontKey", {reference="TimerFontChoice", kind="font",
                    first=MEDIA_TIMER_INHERIT, alternative=MEDIA_FONT_DEFAULT}, {
                        name = T("Countdown font"), width = "full",
                        tooltip = T("Separate LibMediaProvider font for timers. Default: enemy-name font. Narrow or monospaced digits can improve readability."),
                    }),
                {
                        type = "slider", name = T("Font size (%)"), width = "full",
                        tooltip = T("Text size for the list and warning banners. Long names may be shortened; minimum row height follows the font."),
                        min = 85, max = 115, step = 5,
                        getFunc = function() return A.saved.fontSize end,
                        setFunc = function(value)
                            A.saved.fontSize = math.floor(value)
                            A.ApplyMedia()
                            A.Tick()
                        end,
                        default = defaults.fontSize,
                    },
                ActionRow({
                  {
                    name = T("Test language & fonts"),
                    disabled = function() return not A.CanPreviewBossWarnings() end,
                    tooltip = T("Multi-boss banner and font sample. Russian uses ESO fonts; saved choices are preserved."),
                    func = function()
                        if not A.CanPreviewBossWarnings() then return end
                        A.ShowBossWarning(21, nil, true, "early")
                        local sample = A.language == "ru"
                            and "Аа Бб Жж Йй Щщ Ыы Ьь Ээ Юю Яя Ёё 0123456789"
                            or "Aa Zz ÄÖÜ äöü ß éèê ñ ç 0123456789"
                        A.SetAlertText("early", A.bossAlerts.early.titleText, sample)
                    end,
                  },
                }, 280),
                { type="header", name=Colored(T("Custom colors"),"AEBCCA"), width="full" },
                {
                    type="checkbox", name=T("Use custom colors"), width="full",
                    tooltip=T("Apply your colors to the list, crosshair and boss warnings. Boss names, target highlights and ESO markers keep their colors."),
                    getFunc=function() return A.saved.colorProfile=="custom" end,
                    setFunc=function(value) A.SetColorProfile(value and "custom" or "arclight") end,
                    default=defaults.colorProfile=="custom",
                },
                UrgencyPicker("customSafeColor","Safe color"),
                UrgencyPicker("customWarningColor","Warning color"),
                UrgencyPicker("customDangerColor","Urgent color"),
                {type="button",name=T("Reset custom colors"),width="half",
                    disabled=function() return A.saved.colorProfile~="custom" end,func=A.ResetCustomUrgencyColors},
            },
        },
        {
            type = "submenu", name = T("Targets & markers"), width = "full", reference = A.ADDON .. "MenuTracking",
            controls = {
                {
                    type = "checkbox", name = TargetMarkerLabel(), width = "full",
                    tooltip = T("Shows last observed ESO target markers beside names. Updates use direct identification or an unambiguous own taunt. Boss skulls stay separate; Arclight never places markers."),
                    getFunc = function() return A.saved.showTargetMarkers end,
                    setFunc = A.SetTargetMarkersEnabled,
                    default = defaults.showTargetMarkers,
                },
                {
                        type="checkbox",name=T("Track taunts on players"),width="full",
                        tooltip=T("Off: exclude confirmed player targets. On: also show your taunts on players. Unknown types stay until identified; only your own taunts are tracked."),
                        getFunc=function() return A.saved.trackPlayerTargets end,
                        setFunc=function(value)
                            A.saved.trackPlayerTargets=value==true;A.PrunePlayerTargets();A.Tick()
                        end,
                        default=defaults.trackPlayerTargets,
                    },
                {
                    type = "header", name = Colored(T("Boss detection"), "AEBCCA"), width = "full",
                },
                ValueDropdown("bossMode", {
                        name = T("Enemies to highlight"), width = "full",
                        tooltip = T("Boss bars identify bosses. The broader option also highlights enemies ESO rates as hard or deadly; they are not necessarily bosses. Requires a valid unit observation."),
                        choices = {T("Only enemies with ESO boss bars"), T("Bosses and strong enemies")},
                        choicesValues = {"strict", "comprehensive"},
                    }),
                Checkbox("highlightBossNames", {
                        name = Colored(T("Highlight boss names"), C.bossName), width = "full",
                        tooltip = T("Champagne names for enemies selected by boss detection. Skull icons are configured separately."),
                    }),
                Checkbox("showBossIcon", {
                        name = T("Boss skull icons") .. " |t24:21:" .. A.BOSS_ICON_TEXTURE .. "|t", width = "full",
                        tooltip = T("Skulls mark the enemies selected by boss detection, including strong enemies in broader mode."),
                    }),
            },
        },
        {
            type = "submenu", name = T("Countdown & cleanup"), width = "full", reference = A.ADDON .. "MenuText",
            controls = {
                Checkbox("smartTime", {
                        name = T("Smart countdown display"), width = "full",
                        tooltip = T("On: whole seconds above 5 s, tenths at 5 s or less. Off: always tenths. Warning thresholds stay independent."),
                    }),
                {
                        type = "slider", name = Colored(T("Warning threshold (seconds)"), C.warning), width = "half",
                        tooltip = T("Countdown and status indicator enter the warning stage at this remaining time. Default: 7 seconds."),
                        min = 5, max = 12, step = 1,
                        getFunc = function() return A.saved.warningAt end,
                        setFunc = function(value)
                            local previous = A.saved.dangerAt
                            A.saved.warningAt = math.floor(value)
                            A.saved.dangerAt = math.min(A.saved.dangerAt, A.saved.warningAt - 1)
                            A.Tick(previous ~= A.saved.dangerAt)
                        end,
                        default = defaults.warningAt,
                    },
                {
                        type = "slider", name = Colored(T("Urgent threshold (seconds)"), C.danger), width = "half",
                        tooltip = T("The taunt enters the urgent stage at this remaining time. Default: 4 seconds."),
                        min = 1, max = 8, step = 1,
                        getFunc = function() return A.saved.dangerAt end,
                        setFunc = function(value)
                            local threshold = math.floor(value)
                            local reselect = A.saved.dangerAt ~= threshold
                            A.saved.dangerAt = threshold
                            A.saved.warningAt = math.max(A.saved.warningAt, A.saved.dangerAt + 1)
                            A.Tick(reselect)
                        end,
                        default = defaults.dangerAt,
                    },
                { type = "header", name = Colored(T("Cleanup"), "AEBCCA"), width = "full" },
                Checkbox("showExpired", {
                        name = T("Keep expired taunts"), width = "full",
                        tooltip = T("Off: show zero for 2 s. On: keep zero until re-taunt or combat end; recognized death removes it only when Remove dead enemies is enabled. Expired entries have limited slots."),
                    }),
                {
                    type = "checkbox", name = T("Remove dead enemies"), width = "full",
                    tooltip = T("Removes each enemy by its ID when ESO reports death. Some deaths are not reported; combat end clears remaining entries."),
                    getFunc = function() return A.saved.removeDead end,
                    setFunc = A.SetRemoveDead,
                    default = defaults.removeDead,
                },
                {
                    type = "checkbox", name = T("Track statistics"), width = "full",
                    tooltip = totalsHelp, getFunc = function() return A.saved.statisticsEnabled end,
                    setFunc = A.SetStatisticsEnabled,
                },
                ActionRow({{
                    name = resetTitle, tooltip = resetWarning,
                    disabled = function() return not A.saved.statisticsEnabled end,
                    func = function() LAM.util.ShowConfirmationDialog(resetTitle, resetWarning, ResetTotals) end,
                }}, 280, true),
            },
        },
        { type = "custom", width = "full", minHeight = 0, maxHeight = 120,
            createFunc = CreateStatistics, refreshFunc = RefreshStatistics },
    }
    function A.RefreshMediaChoices(mediaType)
        for reference, spec in pairs(mediaSpecs) do
            if not mediaType or mediaType == spec.kind then
                local fresh = A.BuildMediaChoices(spec.kind, spec.first, spec.alternative, A.saved[spec.savedKey])
                local previous = spec.option.choicesValues
                local changed = #previous ~= #fresh
                if not changed then
                    for i, key in ipairs(fresh) do
                        if previous[i] ~= key then changed = true; break end
                    end
                end
                if changed then
                    local labels = DisplayMediaChoices(fresh)
                    spec.option.choices, spec.option.choicesValues = labels, fresh
                    local control = _G[reference]
                    if control and type(control.UpdateChoices) == "function" then
                        control:UpdateChoices(labels, fresh)
                        control:UpdateValue()
                    end
                end
            end
        end
    end
    LAM:RegisterOptionControls(panelName, options)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", function(closed)
        if closed ~= panel then return end
        A.settingsOpen = false
        A.FinishPositionDrags()
        local moving = A.reticleMoving
        if moving then A.SetReticleMoveMode(false, true) end
        if A.reticlePreview then A.SetReticlePreviewEnabled(false)
        elseif moving then A.Tick() end
    end)
    -- Native resize-to-fit padding adds only four transparent pixels
    -- between our main sections, without spacer rows or LAM overrides.
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function(opened)
        if opened ~= panel then return end
        for _, suffix in ipairs({"Profiles", "Layout", "Bosses", "Crosshair", "Appearance", "Tracking"}) do
            local control = _G[A.ADDON .. "Menu" .. suffix]
            if control then control:SetResizeToFitPadding(0, 4) end
        end
    end)
    local function AlignSoundControls(opened)
        if opened ~= panel then return end
        for _, suffix in ipairs({"ExpirySoundChoice", "EarlySoundChoice"}) do
            local control = _G[A.ADDON .. suffix]
            if control and control.label then
                control.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
                if control.container then
                    control.container:ClearAnchors()
                    control.container:SetAnchor(TOP, control.label, BOTTOM, 0, 2)
                end
            end
        end
    end
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", AlignSoundControls)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(opened)
        if panel and opened == panel then
            A.settingsOpen = true
            AlignSoundControls(opened)
            A.RefreshMediaChoices()
            A.Tick()
        end
    end)
end

-- Public entry points used across modules.
A.MakeSettings = MakeSettings
