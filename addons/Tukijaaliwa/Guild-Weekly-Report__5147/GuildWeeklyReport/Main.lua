-- Guild Weekly Report - main module

local GWR = GuildWeeklyReport
local L = GWR.L
local LGWS = LibGuildWeekStats

GWR.name = "GuildWeeklyReport"
GWR.displayName = "Guild Weekly Report"
GWR.author = "gboeer"
GWR.version = "1.2.0"

local DEFAULTS = {
    settings = {
        motdTemplate = GWR.DEFAULT_MOTD_TEMPLATE,
        chatTemplate = GWR.DEFAULT_CHAT_TEMPLATE,
        topCount = 3,
        thousandsSeparator = L.DEFAULT_THOUSANDS_SEPARATOR,
        dateFormat = L.DEFAULT_DATE_FORMAT,
        excludeDonors = "",
        autoBankSnapshot = true,
        confirmMotd = true,
        csvDelimiter = L.DEFAULT_CSV_DELIMITER,
    },
    -- [world][guildId][weekKey] = { text = "...", posted = timestamp }
    messages = {},
    window = {},
    bidWindow = {},
}

local function ApplyDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if target[key] == nil then
            if type(value) == "table" then
                target[key] = {}
                ApplyDefaults(target[key], value)
            else
                target[key] = value
            end
        elseif type(value) == "table" and type(target[key]) == "table" then
            ApplyDefaults(target[key], value)
        end
    end
end

function GWR.Print(text)
    CHAT_ROUTER:AddSystemMessage("|c3fa9f5[" .. L.CHAT_PREFIX .. "]|r " .. text)
end

---------------------------------------------------------------------------
-- Settings / helpers
---------------------------------------------------------------------------

function GWR.GetExcludedDonors()
    local result = {}
    local text = GWR.sv.settings.excludeDonors or ""
    for name in text:gmatch("[^,;%s]+") do
        if name:sub(1, 1) ~= "@" then name = "@" .. name end
        result[zo_strlower(name)] = true
    end
    return result
end

function GWR.GetReportOptions()
    return {
        topCount = GWR.sv.settings.topCount,
        excludeDonors = GWR.GetExcludedDonors(),
    }
end

local function GetMessageStore(guildId, create)
    local world = GetWorldName()
    local messages = GWR.sv.messages
    if not messages[world] then
        if not create then return nil end
        messages[world] = {}
    end
    if not messages[world][guildId] then
        if not create then return nil end
        messages[world][guildId] = {}
    end
    return messages[world][guildId]
end

function GWR.GetSavedMessage(guildId, weekKey)
    local store = GetMessageStore(guildId, false)
    return store and store[weekKey]
end

function GWR.SaveMessage(guildId, weekKey, text, posted)
    local store = GetMessageStore(guildId, true)
    local entry = store[weekKey] or {}
    entry.text = text
    if posted then entry.posted = GetTimeStamp() end
    store[weekKey] = entry
    return entry
end

function GWR.ClearSavedMessage(guildId, weekKey)
    local store = GetMessageStore(guildId, false)
    if store then store[weekKey] = nil end
end

function GWR.GetMotdMaxLength()
    return MAX_GUILD_MOTD_LENGTH
end

---------------------------------------------------------------------------
-- Message generation
---------------------------------------------------------------------------

--- Builds the report and calls callback(report, motdText, chatText, variables)
function GWR.GenerateMessage(guildId, weekStart, callback)
    LGWS:BuildWeekReport(guildId, weekStart, GWR.GetReportOptions(), function(report)
        local variables = GWR.Format.BuildVariables(report)
        local motd = GWR.Format.ApplyTemplate(GWR.sv.settings.motdTemplate, variables)
        local chat = GWR.Format.ApplyTemplate(GWR.sv.settings.chatTemplate, variables)
        callback(report, motd, chat, variables)
    end)
end

function GWR.SetGuildMotd(guildId, text, weekKey)
    if not DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_SET_MOTD) then
        GWR.Print(L.NO_MOTD_PERMISSION)
        return false
    end
    local maxLength = GWR.GetMotdMaxLength()
    if ZoUTF8StringLength(text) > maxLength then
        GWR.Print(string.format(L.MOTD_TOO_LONG, ZoUTF8StringLength(text), maxLength))
        return false
    end
    SetGuildMotD(guildId, text)
    if weekKey then GWR.SaveMessage(guildId, weekKey, text, true) end
    GWR.Print(string.format(L.MOTD_SET, GetGuildName(guildId)))
    return true
end

function GWR.GetGuildIndex(guildId)
    for i = 1, GetNumGuilds() do
        if GetGuildId(i) == guildId then return i end
    end
    return nil
end

--- Opens the chat input in the matching guild channel with the text (the player sends it with Enter)
function GWR.PrepareGuildChat(guildId, text)
    local index = GWR.GetGuildIndex(guildId)
    if not index then return end
    text = text:gsub("\r?\n+", " | ")
    if ZoUTF8StringLength(text) > 350 then
        GWR.Print(L.CHAT_TRUNCATED)
        text = text:sub(1, 350):gsub("[\192-\255][\128-\191]*$", "") -- no half UTF-8 character at the end
    end
    StartChatInput(text, CHAT_CHANNEL_GUILD_1 + index - 1)
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

local function PrintHelp()
    GWR.Print(L.HELP_TITLE)
    for _, line in ipairs(L.HELP_LINES) do
        d(line)
    end
end

local CATEGORY_LABELS = {}

local function PrintStatus()
    CATEGORY_LABELS[GUILD_HISTORY_EVENT_CATEGORY_TRADER] = L.STATUS_CATEGORY_TRADER
    CATEGORY_LABELS[GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY] = L.STATUS_CATEGORY_BANK
    GWR.Print(string.format(L.STATUS_MM_READY, LGWS:IsMasterMerchantReady() and L.YES or L.NO))
    for i = 1, GetNumGuilds() do
        local guildId = GetGuildId(i)
        local enabled = LGWS:IsGuildEnabled(guildId)
        local stateText = enabled and ("|c00ff00" .. L.STATUS_COLLECTED .. "|r") or ("|c999999" .. L.STATUS_NOT_COLLECTED .. "|r")
        local line = string.format("%s: %s", GetGuildName(guildId), stateText)
        if enabled then
            local parts = {}
            for category, status in pairs(LGWS:GetGuildCollectionStatus(guildId)) do
                local state = status.linked and L.STATUS_LINKED or ("|cffaa00" .. L.STATUS_GAP .. "|r")
                if status.pending and status.pending > 0 then
                    state = state .. string.format(L.STATUS_PENDING_EVENTS, status.pending)
                end
                parts[#parts + 1] = string.format("%s: %s", CATEGORY_LABELS[category] or tostring(category), state)
            end
            line = line .. " (" .. table.concat(parts, "; ") .. ")"
        end
        d(line)
    end
end

-- English command names plus German aliases
local COMMAND_ALIASES = {
    help = "help", hilfe = "help",
    bids = "bids", gebote = "bids",
    status = "status",
    location = "location", ort = "location",
    bank = "bank",
    export = "export", exportieren = "export",
    reset = "reset",
}

local function HandleSlash(args)
    args = args or ""
    local command, rest = args:match("^%s*(%S*)%s*(.-)%s*$")
    command = zo_strlower(command or "")
    if command ~= "" then command = COMMAND_ALIASES[command] or "help" end

    if command == "" then
        GWR.ToggleWindow()
    elseif command == "bids" then
        GWR.ToggleBidWindow()
    elseif command == "export" then
        GWR.ShowBidExport(GWR.GetSelectedGuildId())
    elseif command == "status" then
        PrintStatus()
    elseif command == "location" then
        local guildId = GWR.GetSelectedGuildId()
        local kioskName = guildId and LGWS:GetCurrentKioskName(guildId)
        if not kioskName then
            GWR.Print(L.NO_CURRENT_TRADER)
            return
        end
        LGWS:SetKioskLocation(kioskName, rest ~= "" and rest or nil)
        if rest ~= "" then
            GWR.Print(string.format(L.LOCATION_SET, kioskName, rest))
        else
            GWR.Print(string.format(L.LOCATION_REMOVED, kioskName))
        end
        GWR.RefreshWindow()
    elseif command == "bank" then
        if not LGWS:TakeBankSnapshot(function(_, snapshot)
            GWR.Print(string.format(L.BANK_VALUED, GWR.Format.Number(snapshot.value), snapshot.stacks))
        end) then
            GWR.Print(L.BANK_OPEN_FIRST)
        end
    elseif command == "reset" then
        local guildId = GWR.GetSelectedGuildId()
        if guildId then
            LGWS:ResetGuildData(guildId)
            GWR.Print(string.format(L.RESET_STARTED, GetGuildName(guildId)))
        end
    else
        PrintHelp()
    end
end

---------------------------------------------------------------------------
-- Initialization
---------------------------------------------------------------------------

local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(GWR.name .. "Activated", EVENT_PLAYER_ACTIVATED)
    GWR.InitializeSettings()
    GWR.InitializeKioskBidInfo()
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= GWR.name then return end
    EVENT_MANAGER:UnregisterForEvent(GWR.name, EVENT_ADD_ON_LOADED)

    GuildWeeklyReport_SV = GuildWeeklyReport_SV or {}
    GWR.sv = GuildWeeklyReport_SV
    ApplyDefaults(GWR.sv, DEFAULTS)

    LGWS:SetAutoBankSnapshot(GWR.sv.settings.autoBankSnapshot)

    GWR.CreateWindow()
    GWR.CreateBidWindow()

    SLASH_COMMANDS["/gwr"] = HandleSlash
    SLASH_COMMANDS["/wochenbericht"] = HandleSlash

    EVENT_MANAGER:RegisterForEvent(GWR.name .. "Activated", EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(GWR.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
