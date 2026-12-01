-- Guild Weekly Report - settings panel (LibAddonMenu-2.0)

local GWR = GuildWeeklyReport
local L = GWR.L
local LGWS = LibGuildWeekStats
local LAM = LibAddonMenu2

local PANEL_NAME = "GuildWeeklyReportSettings"
local panel

local GUILD_MODE_AUTO = "auto"
local GUILD_MODE_ON = "on"
local GUILD_MODE_OFF = "off"

local function GetGuildMode(guildId)
    local enabled = LGWS:GetGuildEnabledSetting(guildId)
    if enabled == nil then return GUILD_MODE_AUTO end
    return enabled and GUILD_MODE_ON or GUILD_MODE_OFF
end

local function SetGuildMode(guildId, mode)
    if mode == GUILD_MODE_ON then
        LGWS:SetGuildEnabled(guildId, true)
    elseif mode == GUILD_MODE_OFF then
        LGWS:SetGuildEnabled(guildId, false)
    else
        LGWS:SetGuildEnabled(guildId, nil)
    end
end

local function BuildPlaceholderHelp()
    local lines = {}
    for _, entry in ipairs(GWR.PLACEHOLDERS) do
        local names = {}
        for name in entry[1]:gmatch("[^%s/]+") do
            names[#names + 1] = "{" .. name .. "}"
        end
        lines[#lines + 1] = string.format("|cc5a35a%s|r - %s", table.concat(names, " "), entry[2])
    end
    return table.concat(lines, "\n")
end

function GWR.OpenSettings()
    if panel then LAM:OpenToPanel(panel) end
end

function GWR.InitializeSettings()
    if panel then return end
    local settings = GWR.sv.settings

    panel = LAM:RegisterAddonPanel(PANEL_NAME, {
        type = "panel",
        name = GWR.displayName,
        displayName = "|c3fa9f5Guild Weekly Report|r",
        author = GWR.author,
        version = GWR.version,
        slashCommand = "/gwrsettings",
        registerForRefresh = true,
        registerForDefaults = true,
    })

    local options = {}

    -- guilds
    options[#options + 1] = { type = "header", name = L.SETTINGS_GUILDS }
    options[#options + 1] = {
        type = "description",
        text = L.SETTINGS_GUILDS_DESCRIPTION,
    }
    for i = 1, GetNumGuilds() do
        local guildId = GetGuildId(i)
        options[#options + 1] = {
            type = "dropdown",
            name = GetGuildName(guildId),
            choices = { L.GUILD_MODE_AUTO, L.GUILD_MODE_ON, L.GUILD_MODE_OFF },
            choicesValues = { GUILD_MODE_AUTO, GUILD_MODE_ON, GUILD_MODE_OFF },
            getFunc = function() return GetGuildMode(guildId) end,
            setFunc = function(value) SetGuildMode(guildId, value) end,
            tooltip = L.GUILD_MODE_TOOLTIP,
            default = GUILD_MODE_AUTO,
        }
    end
    options[#options + 1] = {
        type = "slider",
        name = L.SETTINGS_RETENTION,
        tooltip = L.SETTINGS_RETENTION_TOOLTIP,
        min = 3, max = 52, step = 1,
        getFunc = function() return LGWS:GetRetentionWeeks() end,
        setFunc = function(value) LGWS:SetRetentionWeeks(value) end,
        default = 10,
    }

    -- calculation
    options[#options + 1] = { type = "header", name = L.SETTINGS_CALCULATION }
    options[#options + 1] = {
        type = "editbox",
        name = L.SETTINGS_EXCLUDE_DONORS,
        tooltip = L.SETTINGS_EXCLUDE_DONORS_TOOLTIP,
        isMultiline = false,
        getFunc = function() return settings.excludeDonors end,
        setFunc = function(value) settings.excludeDonors = value or "" end,
        default = "",
    }
    options[#options + 1] = {
        type = "slider",
        name = L.SETTINGS_TOP_COUNT,
        min = 1, max = 10, step = 1,
        getFunc = function() return settings.topCount end,
        setFunc = function(value) settings.topCount = value end,
        default = 3,
    }
    options[#options + 1] = {
        type = "checkbox",
        name = L.SETTINGS_AUTO_BANK,
        tooltip = L.SETTINGS_AUTO_BANK_TOOLTIP,
        getFunc = function() return settings.autoBankSnapshot end,
        setFunc = function(value)
            settings.autoBankSnapshot = value
            LGWS:SetAutoBankSnapshot(value)
        end,
        default = true,
    }
    options[#options + 1] = {
        type = "description",
        text = L.SETTINGS_PRICE_DESCRIPTION,
    }

    -- formatting
    options[#options + 1] = { type = "header", name = L.SETTINGS_FORMATTING }
    options[#options + 1] = {
        type = "dropdown",
        name = L.SETTINGS_SEPARATOR,
        choices = L.SETTINGS_SEPARATOR_CHOICES,
        choicesValues = { ".", ",", " ", "'" },
        getFunc = function() return settings.thousandsSeparator end,
        setFunc = function(value) settings.thousandsSeparator = value end,
        default = L.DEFAULT_THOUSANDS_SEPARATOR,
    }
    options[#options + 1] = {
        type = "dropdown",
        name = L.SETTINGS_DATE_FORMAT,
        choices = L.SETTINGS_DATE_CHOICES,
        choicesValues = { "%d.%m.%Y", "%d.%m.", "%Y-%m-%d", "%m/%d/%Y", "%d/%m/%Y" },
        getFunc = function() return settings.dateFormat end,
        setFunc = function(value) settings.dateFormat = value end,
        default = L.DEFAULT_DATE_FORMAT,
    }
    options[#options + 1] = {
        type = "dropdown",
        name = L.SETTINGS_CSV_DELIMITER,
        tooltip = L.SETTINGS_CSV_DELIMITER_TOOLTIP,
        choices = L.SETTINGS_CSV_DELIMITER_CHOICES,
        choicesValues = { ";", ",", "	" },
        getFunc = function() return settings.csvDelimiter end,
        setFunc = function(value) settings.csvDelimiter = value end,
        default = L.DEFAULT_CSV_DELIMITER,
    }
    options[#options + 1] = {
        type = "checkbox",
        name = L.SETTINGS_CONFIRM_MOTD,
        getFunc = function() return settings.confirmMotd end,
        setFunc = function(value) settings.confirmMotd = value end,
        default = true,
    }

    -- templates
    options[#options + 1] = { type = "header", name = L.SETTINGS_TEMPLATES }
    options[#options + 1] = {
        type = "editbox",
        name = L.SETTINGS_MOTD_TEMPLATE,
        tooltip = L.SETTINGS_TEMPLATE_TOOLTIP,
        isMultiline = true,
        isExtraWide = true,
        maxChars = 4000,
        getFunc = function() return settings.motdTemplate end,
        setFunc = function(value) settings.motdTemplate = value end,
        default = GWR.DEFAULT_MOTD_TEMPLATE,
    }
    options[#options + 1] = {
        type = "editbox",
        name = L.SETTINGS_CHAT_TEMPLATE,
        isMultiline = true,
        isExtraWide = true,
        maxChars = 1000,
        getFunc = function() return settings.chatTemplate end,
        setFunc = function(value) settings.chatTemplate = value end,
        default = GWR.DEFAULT_CHAT_TEMPLATE,
    }
    options[#options + 1] = {
        type = "button",
        name = L.SETTINGS_RESET_TEMPLATES,
        warning = L.SETTINGS_RESET_TEMPLATES_WARNING,
        func = function()
            settings.motdTemplate = GWR.DEFAULT_MOTD_TEMPLATE
            settings.chatTemplate = GWR.DEFAULT_CHAT_TEMPLATE
            CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", panel)
        end,
    }
    options[#options + 1] = {
        type = "submenu",
        name = L.SETTINGS_PLACEHOLDERS,
        controls = {
            { type = "description", text = BuildPlaceholderHelp() },
        },
    }

    LAM:RegisterOptionControls(PANEL_NAME, options)
end
