-- Start here (1.34.82): a first-time walkthrough, one step at a time, in LibFury's walkthrough
-- window. It opens once on a new install (when the report window first opens) and again with
-- the Start here button in the report window's title bar, /gt start, or the Start here button
-- in Guild Toolset settings. Until 1.34.81 Start here was a page inside the report window with
-- the same switches; Albert: one place for settings, and a guide that walks you through it.
--
-- Every switch here reads and writes the same saved setting as Guild Toolset settings; nothing
-- here is a second copy. Everything still starts turned off on a new install. When you close
-- Guild Toolset settings, or the walkthrough, with a change that needs a reload, a pop-up asks
-- to reload (with Cancel).

local GT = FurysGuildToolset
local U = GT.Util

local Setup = GT:RegisterModule("setup", {})

local VIDEO_URL = "https://www.youtube.com/live/IoDgDIp34fA"

local function Module(id)
    return GT:GetModule(id)
end

local function OpenPanel(panel)
    if panel then LibAddonMenu2:OpenToPanel(panel) end
end

-- Inactivity alerts are a setting of each guild. With no guild ticked yet, the switch shows what
-- a guild will start with.
local function InactiveOn()
    local members = Module("members")
    if GT:AnyAlertGuild() then return members:AnyInactiveOn() end
    return members.sv.inactiveEnabled
end

local function SetInactive(on)
    local members = Module("members")
    members.sv.inactiveEnabled = on   -- a guild you join later starts the same way
    -- Every guild, ticked or not, so a guild ticked afterwards matches what the page shows.
    for _, guildId in ipairs(U.GetGuildIds()) do
        members:G(guildId).inactiveEnabled = on
    end
end

local function SetHoppers(on)
    local hoppers = Module("hoppers")
    hoppers.sv.enabled = on
    hoppers:UpdateEventRegistration()
end

local function SetRecruit(on)
    local recruit = Module("recruit")
    recruit.sv.enabled = on
    if not on then recruit:StopTour() end
    recruit:Listen()
end

-- The Crier has its own settings page; it is paused while the standalone Fury's Guild Crier is on.
local function OpenCrierSettings()
    if GT.Crier.active then GT.Crier.OpenSettings() else GT.Settings:Open() end
end

-- Every feature on the page, in the order a new officer is likely to want them.
--   get / set   read and change the same saved setting the settings page does
--   reload      true when the change only takes effect after a reload
--   perGuild    true when it only works in guilds ticked in step 2 of the walkthrough
--   tab         the report tab it belongs to
--   settings    opens its settings
local FEATURES = {
    {
        id = "members", name = GetString(FURYSGUILDTOOLSET_MEMBERS_5), always = true, tab = "members",
        text = GetString(FURYSGUILDTOOLSET_EVERYONE_IN_YOUR_GUILDS_RANK_TIME),
        tip = GetString(FURYSGUILDTOOLSET_ALWAYS_ON_RIGHT_CLICK_A_MEMBER),
        settings = function() GT.Settings:OpenRules() end,
    },
    {
        id = "bank", suggested = true, name = GetString(FURYSGUILDTOOLSET_BANK_ALERTS), reload = true, perGuild = true, tab = "bank",
        text = GetString(FURYSGUILDTOOLSET_LISTS_MEMBERS_WHO_TAKE_MORE_FROM),
        tip = GetString(FURYSGUILDTOOLSET_YOU_DECIDE_WHAT_HAPPENS_WARN_DEMOTE),
        get = function() return Module("bank").sv.enabled end,
        set = function(on) Module("bank").sv.enabled = on end,
        settings = function() GT.Settings:OpenRules() end,
    },
    {
        id = "log", suggested = true, name = GetString(FURYSGUILDTOOLSET_HISTORY_LOG), reload = true, tab = "log",
        text = GetString(FURYSGUILDTOOLSET_KEEPS_A_SEARCHABLE_RECORD_OF_BANK),
        tip = GetString(FURYSGUILDTOOLSET_BANK_ALERTS_AND_BANK_HOPPERS_USE),
        get = function() return Module("log").sv.enabled end,
        set = function(on) Module("log").sv.enabled = on end,
        settings = function() GT.Settings:Open() end,
    },
    {
        id = "inactive", suggested = true, name = GetString(FURYSGUILDTOOLSET_INACTIVE_MEMBERS), perGuild = true, tab = "inactive",
        text = GetString(FURYSGUILDTOOLSET_LISTS_MEMBERS_WHO_HAVE_BEEN_OFFLINE),
        tip = GetString(FURYSGUILDTOOLSET_TURNS_INACTIVITY_ALERTS_ON_OR_OFF),
        get = InactiveOn,
        set = SetInactive,
        settings = function() GT.Settings:OpenRules() end,
    },
    {
        id = "hoppers", suggested = true, name = GetString(FURYSGUILDTOOLSET_BANK_HOPPERS), reload = true, perGuild = true, tab = "watchlist",
        text = GetString(FURYSGUILDTOOLSET_LISTS_PEOPLE_WHO_JOIN_A_GUILD),
        tip = GetString(FURYSGUILDTOOLSET_RIGHT_CLICK_A_HOPPER_TO_BLACKLIST),
        get = function() return Module("hoppers").sv.enabled end,
        set = SetHoppers,
        settings = function() GT.Settings:OpenRules() end,
    },
    {
        id = "capacity", suggested = true, name = GetString(FURYSGUILDTOOLSET_BANK_SPACE), perGuild = true, tab = "bank",
        text = GetString(FURYSGUILDTOOLSET_ALERTS_YOU_WHEN_A_GUILD_BANK),
        tip = GetString(FURYSGUILDTOOLSET_THE_GAME_ONLY_LETS_AN_ADDON),
        get = function() return Module("capacity").sv.enabled end,
        set = function(on) Module("capacity").sv.enabled = on; Module("capacity"):Listen() end,
        settings = function() GT.Settings:OpenRules() end,
    },
    {
        id = "trader", name = GetString(FURYSGUILDTOOLSET_TRADER_AND_SALES), reload = true, tab = "trader",
        text = GetString(FURYSGUILDTOOLSET_WEEKLY_TOTALS_WHAT_THE_GUILD_TRADER),
        tip = GetString(FURYSGUILDTOOLSET_FILLS_THE_TRADER_TAB_FROM_THE),
        get = function() return Module("trader").sv.enabled end,
        set = function(on) Module("trader").sv.enabled = on end,
        settings = function() GT.Settings:Open() end,
    },
    {
        id = "recruit", name = GetString(FURYSGUILDTOOLSET_RECRUITING), tab = "recruit",
        text = GetString(FURYSGUILDTOOLSET_ZONE_ADS_WITH_COOLDOWNS_AND_A),
        tip = GetString(FURYSGUILDTOOLSET_THIS_SWITCH_IS_FOR_AUTO_RECRUIT),
        get = function() return Module("recruit").sv.enabled end,
        set = SetRecruit,
        settings = function() OpenPanel(Module("recruit").panel) end,
    },
    {
        id = "events", name = GetString(FURYSGUILDTOOLSET_EVENTS_2), tab = "events",
        text = GetString(FURYSGUILDTOOLSET_PASTE_A_DISCORD_SIGN_UP_SHEET),
        tip = GetString(FURYSGUILDTOOLSET_WORKS_WITH_SESH_POSTS_OR_ANY),
        get = function() return Module("events").sv.enabled end,
        set = function(on) Module("events"):SetEnabled(on) end,
        settings = function() OpenPanel(Module("events").panel) end,
    },
    {
        id = "raffle", name = GetString(FURYSGUILDTOOLSET_RAFFLE_2), reload = true, tab = "raffle",
        text = GetString(FURYSGUILDTOOLSET_RUNS_A_GUILD_RAFFLE_TICKETS_BOUGHT),
        tip = GetString(FURYSGUILDTOOLSET_THE_PRIZE_TICKET_PRICE_AND_SALE),
        get = function() return Module("raffle").sv.enabled end,
        set = function(on) Module("raffle").sv.enabled = on end,
        settings = function() OpenPanel(Module("raffle").panel) end,
    },
    {
        id = "milestones", suggested = true, name = GetString(FURYSGUILDTOOLSET_MEMBER_ANNIVERSARIES), reload = true, perGuild = true, tab = "members",
        text = GetString(FURYSGUILDTOOLSET_WHEN_A_MEMBER_REACHES_30_90),
        tip = GetString(FURYSGUILDTOOLSET_USES_THE_JOIN_DATES_FROM_ROSTER),
        get = function() return Module("milestones").sv.enabled end,
        set = function(on) Module("milestones").sv.enabled = on end,
        settings = function() GT.Settings:Open() end,
    },
    {
        id = "bankjunk", name = GetString(FURYSGUILDTOOLSET_GUILD_BANK_JUNK),
        text = GetString(FURYSGUILDTOOLSET_RIGHT_CLICK_A_GUILD_BANK_ITEM),
        tip = GetString(FURYSGUILDTOOLSET_DECONSTRUCTABLE_ITEMS_WAIT_FOR_YOUR_NEXT),
        get = function() return Module("bankjunk").sv.enabled end,
        set = function(on) Module("bankjunk").sv.enabled = on; Module("bankjunk"):Listen() end,
        settings = function() GT.Settings:Open() end,
    },
    {
        id = "restack", name = GetString(FURYSGUILDTOOLSET_GUILD_BANK_RESTACK),
        text = GetString(FURYSGUILDTOOLSET_A_RESTACK_BUTTON_AT_THE_GUILD),
        tip = GetString(FURYSGUILDTOOLSET_EACH_MOVE_SHOWS_IN_GUILD_HISTORY),
        get = function() return Module("restack").sv.enabled end,
        set = function(on) Module("restack").sv.enabled = on; Module("restack"):Listen() end,
        settings = function() GT.Settings:Open() end,
    },
    {
        id = "crier", name = "Guild Crier", always = true, tab = "crier",
        text = GetString(FURYSGUILDTOOLSET_YOUR_SAVED_GUILD_ZONE_AND_WHISPER),
        tip = GetString(FURYSGUILDTOOLSET_ALWAYS_ON_OPEN_IT_FROM_THE),
        settings = OpenCrierSettings,
    },
}

-- 1.31.0 (Albert): the report window's settings gear opens the settings of the tab you're on.
-- Tabs that share a feature's settings; any other tab opens the main settings page.
local TAB_SETTINGS_ALIAS = { sales = "trader", auto = "bank", group = "events" }

local function FeatureForTab(tabId)
    local want = TAB_SETTINGS_ALIAS[tabId] or tabId
    for _, feature in ipairs(FEATURES) do
        if feature.tab == want and feature.settings then return feature end
    end
end

function Setup:OpenSettingsForTab(tabId)
    local feature = FeatureForTab(tabId)
    if feature then feature.settings() else GT.Settings:Open() end
end

-- Name of the settings page the gear opens for a tab, for its hover tip.
local PAGE_NAMES = { rules = GetString(FURYSGUILDTOOLSET_GUILD_RULES), recruit = GetString(FURYSGUILDTOOLSET_RECRUITING), events = GetString(FURYSGUILDTOOLSET_EVENTS_2), raffle = GetString(FURYSGUILDTOOLSET_RAFFLE_2), crier = "Guild Crier" }
local RULES_TABS = { members = true, inactive = true, bank = true, watchlist = true, capacity = true }

function Setup:SettingsPageForTab(tabId)
    local feature = FeatureForTab(tabId)
    if not feature then return GetString(FURYSGUILDTOOLSET_THE_MAIN_SETTINGS_PAGE) end
    local page = RULES_TABS[feature.tab] and PAGE_NAMES.rules or PAGE_NAMES[feature.tab]
    if page then return GetString(FURYSGUILDTOOLSET_THE) .. page .. GetString(FURYSGUILDTOOLSET_SETTINGS_PAGE) end
    return GetString(FURYSGUILDTOOLSET_THE_MAIN_SETTINGS_PAGE)
end

function Setup:Initialize(sv)
    self.sv = sv
    -- What each reload-only switch was when the game loaded: a switch that differs now is waiting
    -- for a reload.
    self.loaded = {}
    for _, feature in ipairs(FEATURES) do
        if feature.reload then self.loaded[feature.id] = feature.get() == true end
    end
end

function Setup:OnPlayerActivated()
    -- The guild list is ready by now. A guild ticked or unticked since then gets (or loses) its
    -- Rules section on the Guild rules page after a reload.
    self.loadedGuilds = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        self.loadedGuilds[guildId] = GT:IsAlertGuild(guildId)
    end
    self:WatchSettings()
end

function Setup:FeatureWaits(feature)
    return feature.reload == true and (feature.get() == true) ~= self.loaded[feature.id]
end

function Setup:GuildWaits(guildId)
    return self.loadedGuilds ~= nil and self.loadedGuilds[guildId] ~= nil
        and self.loadedGuilds[guildId] ~= GT:IsAlertGuild(guildId)
end

function Setup:NeedsReload()
    for _, feature in ipairs(FEATURES) do
        if self:FeatureWaits(feature) then return true end
    end
    for _, guildId in ipairs(U.GetGuildIds()) do
        if self:GuildWaits(guildId) then return true end
    end
    return false
end

function Setup:ToggleGuild(guildId)
    GT:SetAlertGuild(guildId, not GT:IsAlertGuild(guildId))
    GT.Report:RefreshIfShown()
end

-- What waits for a reload, as one text, so the pop-up asks again only when it changed.
function Setup:WaitingKey()
    local parts = {}
    for _, feature in ipairs(FEATURES) do
        if self:FeatureWaits(feature) then parts[#parts + 1] = feature.id end
    end
    for _, guildId in ipairs(U.GetGuildIds()) do
        if self:GuildWaits(guildId) then parts[#parts + 1] = tostring(guildId) end
    end
    return table.concat(parts, ",")
end

function Setup:WaitingNames()
    local names = {}
    for _, feature in ipairs(FEATURES) do
        if self:FeatureWaits(feature) then names[#names + 1] = feature.name end
    end
    for _, guildId in ipairs(U.GetGuildIds()) do
        if self:GuildWaits(guildId) then names[#names + 1] = U.GuildName(guildId) end
    end
    return table.concat(names, ", ")
end

function Setup:Reload()
    GT.Actions.Confirm(GetString(FURYSGUILDTOOLSET_RELOAD_TO_APPLY), GetString(FURYSGUILDTOOLSET_RELOAD_THE_UI_NOW_A_FEW),
        function() ReloadUI("ingame") end)
end

-- 1.34.82: closing Guild Toolset settings (or the walkthrough) with a change that only starts
-- after a reload asks once to reload. Cancel waits; it asks again only when something else changes.
function Setup:AskReload()
    if not self:NeedsReload() then return end
    local key = self:WaitingKey()
    if key == self.askedKey then return end
    self.askedKey = key
    GT.Actions.Confirm(GetString(FURYSGUILDTOOLSET_RELOAD_TO_APPLY),
        GetString(FURYSGUILDTOOLSET_THESE_START_OR_STOP_AFTER_A) .. self:WaitingNames() .. GetString(FURYSGUILDTOOLSET_RELOAD_THE_UI_NOW_A_FEW_2),
        function() ReloadUI("ingame") end)
end

local function IsOurPanel(panel)
    local name = panel and panel.data and panel.data.name
    return type(name) == "string" and zo_plainstrfind(name, "Fury's Guild Toolset")
end

function Setup:WatchSettings()
    if self.watching then return end
    self.watching = true
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", function(panel)
        if not IsOurPanel(panel) then return end
        -- Moving to another Guild Toolset page (Guild rules, Raffle...) is not closing.
        zo_callLater(function()
            local LAM = LibAddonMenu2
            if LAM.currentPanelOpened and IsOurPanel(LAM.currentAddonPanel) then return end
            self:AskReload()
        end, 200)
    end)
end

------------------------------------------------------------------------------
-- The walkthrough
-- 2026.12.18.01: rewritten in plain words, one subject per step. The features come in small
-- groups (the bank, your people, the trader, recruiting and events) instead of one long list,
-- and new steps show the report window, the Guild tab, guild mail and Trader bidding.
------------------------------------------------------------------------------
local NOTE_FIRST = GetString(FURYSGUILDTOOLSET_THIS_GUIDE_SHOWS_YOU_EVERY_PART)
local NOTE_MIDDLE = GetString(FURYSGUILDTOOLSET_REST_YOUR_MOUSE_ON_A_SWITCH)
local NOTE_GUILD = GetString(FURYSGUILDTOOLSET_THESE_ARE_ONLY_THE_BASICS_EACH)
local NOTE_LAST = GetString(FURYSGUILDTOOLSET_YOU_CAN_OPEN_THIS_GUIDE_AGAIN)

-- The guild the "Set up one guild" step shows: the one picked there, else the first guild you get alerts from.
function Setup:WalkGuild()
    if self.walkGuild and GT:IsAlertGuild(self.walkGuild) then return self.walkGuild end
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) then return guildId end
    end
end

local function Refresh() GT.Report:RefreshIfShown() end

local function Lines(lines)
    local controls = {}
    for _, line in ipairs(lines) do controls[#controls + 1] = { type = "description", text = line } end
    return controls
end

local function FeatureById(id)
    for _, feature in ipairs(FEATURES) do
        if feature.id == id then return feature end
    end
end

-- One switch for a feature in FEATURES: the same get and set as the settings page.
local function FeatureSwitch(id)
    local f = FeatureById(id)
    return { type = "checkbox", name = f.name, suggested = f.suggested,
        tooltip = function()
            local tip = f.text
            if f.perGuild then tip = tip .. GetString(FURYSGUILDTOOLSET_ONLY_IN_THE_GUILDS_YOU_TICKED) end
            if f.reload then tip = tip .. GetString(FURYSGUILDTOOLSET_STARTS_OR_STOPS_AFTER_A_RELOAD) end
            return tip
        end,
        getFunc = function() return f.get() == true end,
        setFunc = function(v) f.set(v) Refresh() end }
end

-- A feature switch with one plain line under it that says what it does.
local function Feature(controls, id)
    controls[#controls + 1] = FeatureSwitch(id)
    controls[#controls + 1] = { type = "description", text = FeatureById(id).text }
    return controls
end

function Setup:StepWelcome()
    local controls = Lines({
        GetString(FURYSGUILDTOOLSET_WELCOME_OFFICER_THIS_ADDON_HELPS_YOU),
        GetString(FURYSGUILDTOOLSET_EVERYTHING_STARTS_TURNED_OFF_YOU_PICK),
        GetString(FURYSGUILDTOOLSET_SOME_SWITCHES_SAY_SUGGESTED_THOSE_MAKE),
        GetString(FURYSGUILDTOOLSET_NOTHING_EVER_HAPPENS_TO_A_MEMBER),
        GetString(FURYSGUILDTOOLSET_YOU_WORK_IN_THE_REPORT_WINDOW),
    })
    controls[#controls + 1] = { type = "button", name = GetString(FURYSGUILDTOOLSET_OPEN_THE_REPORT_WINDOW), width = "half",
        tooltip = GetString(FURYSGUILDTOOLSET_OPENS_THE_REPORT_WINDOW_FGT_SO),
        func = function() GT.Report:Show() end }
    return { title = GetString(FURYSGUILDTOOLSET_WELCOME_TO_FURY_S_GUILD_TOOLSET), note = NOTE_FIRST, controls = controls }
end

function Setup:StepGuilds()
    local controls = {}
    local guildIds = U.GetGuildIds()
    if #guildIds == 0 then
        controls[1] = { type = "description", text = GetString(FURYSGUILDTOOLSET_YOU_AREN_T_IN_A_GUILD_2) }
    end
    for _, guildId in ipairs(guildIds) do
        local gid = guildId
        controls[#controls + 1] = { type = "checkbox", name = U.GuildName(gid),
            tooltip = GetString(FURYSGUILDTOOLSET_GET_ALERTS_FROM_THIS_GUILD_ITS),
            getFunc = function() return GT:IsAlertGuild(gid) end,
            setFunc = function() self:ToggleGuild(gid) end }
    end
    controls[#controls + 1] = { type = "description", text = GetString(FURYSGUILDTOOLSET_BANK_ALERTS_BANK_HOPPERS_INACTIVE_MEMBERS) }
    return { title = GetString(FURYSGUILDTOOLSET_PICK_YOUR_GUILDS),
        intro = GetString(FURYSGUILDTOOLSET_TICK_THE_GUILDS_YOU_LOOK_AFTER),
        controls = controls }
end

function Setup:StepBank()
    local controls = {}
    Feature(controls, "bank")
    controls[#controls + 1] = { type = "description", text = GetString(FURYSGUILDTOOLSET_YOU_DECIDE_WHAT_HAPPENS_WARN_DEMOTE_2) }
    Feature(controls, "log")
    Feature(controls, "capacity")
    Feature(controls, "bankjunk")
    Feature(controls, "restack")
    return { title = GetString(FURYSGUILDTOOLSET_WATCH_THE_GUILD_BANK), note = NOTE_MIDDLE,
        intro = GetString(FURYSGUILDTOOLSET_FIVE_SWITCHES_FOR_THE_GUILD_BANK),
        controls = controls }
end

function Setup:StepPeople()
    local controls = {}
    Feature(controls, "inactive")
    Feature(controls, "hoppers")
    Feature(controls, "milestones")
    controls[#controls + 1] = { type = "description", text = GetString(FURYSGUILDTOOLSET_THE_MEMBERS_TAB_IS_ALWAYS_ON) }
    return { title = GetString(FURYSGUILDTOOLSET_WATCH_YOUR_MEMBERS), note = NOTE_MIDDLE,
        intro = GetString(FURYSGUILDTOOLSET_THREE_SWITCHES_FOR_THE_PEOPLE_IN),
        controls = controls }
end

function Setup:StepTrader()
    local controls = {}
    Feature(controls, "trader")
    for _, control in ipairs(Lines({
        GetString(FURYSGUILDTOOLSET_THEN_OPEN_THE_TRADER_TAB_AND),
        GetString(FURYSGUILDTOOLSET_TRADER_BIDDING_VIEW_BIDS_MAKE_YOUR),
        GetString(FURYSGUILDTOOLSET_MEMBER_SALES_WHAT_EACH_MEMBER_SOLD),
    })) do controls[#controls + 1] = control end
    return { title = GetString(FURYSGUILDTOOLSET_YOUR_GUILD_TRADER), note = NOTE_MIDDLE,
        intro = GetString(FURYSGUILDTOOLSET_WEEKLY_NUMBERS_FOR_YOUR_GUILD_TRADER),
        controls = controls }
end

function Setup:StepCommunity()
    local controls = {}
    Feature(controls, "recruit")
    controls[#controls + 1] = { type = "description", text = GetString(FURYSGUILDTOOLSET_WELCOME_MESSAGES_WELCOME_MAILS_AND_THE) }
    Feature(controls, "events")
    Feature(controls, "raffle")
    return { title = GetString(FURYSGUILDTOOLSET_RECRUIT_EVENTS_AND_RAFFLES), note = NOTE_MIDDLE,
        intro = GetString(FURYSGUILDTOOLSET_THREE_SWITCHES_FOR_GROWING_YOUR_GUILD),
        controls = controls }
end

function Setup:StepAlwaysOn()
    return { title = GetString(FURYSGUILDTOOLSET_ALWAYS_ON_GUILD_TAB_AND_COMMUNICATIONS),
        intro = GetString(FURYSGUILDTOOLSET_TWO_TABS_NEED_NO_SWITCH_THEY),
        controls = Lines({
            GetString(FURYSGUILDTOOLSET_GUILD_TAB_YOUR_MESSAGE_OF_THE),
            GetString(FURYSGUILDTOOLSET_COMMUNICATIONS_TAB_THE_GUILD_CRIER_YOUR),
            GetString(FURYSGUILDTOOLSET_YOU_CAN_ONLY_CHANGE_WHAT_YOUR),
        }) }
end

function Setup:StepOneGuild()
    local members, bank = GT:GetModule("members"), GT:GetModule("bank")
    local function Off() return self:WalkGuild() == nil end
    local function M() return members:G(self:WalkGuild()) end
    local function B() return bank:G(self:WalkGuild()) end
    local function InactiveOff() return Off() or not M().inactiveEnabled end
    local controls = {
        { type = "description", text = function()
            if Off() then return GetString(FURYSGUILDTOOLSET_TICK_A_GUILD_IN_STEP_2) end
            return GetString(FURYSGUILDTOOLSET_PICK_THE_GUILD_TO_SET_UP)
          end },
        { type = "dropdown", name = GetString(FURYSGUILDTOOLSET_GUILD_2),
          choices = function()
              local names = {}
              for _, guildId in ipairs(U.GetGuildIds()) do
                  if GT:IsAlertGuild(guildId) then names[#names + 1] = U.GuildName(guildId) end
              end
              return names
          end,
          choicesValues = function()
              local ids = {}
              for _, guildId in ipairs(U.GetGuildIds()) do
                  if GT:IsAlertGuild(guildId) then ids[#ids + 1] = guildId end
              end
              return ids
          end,
          getFunc = function() return self:WalkGuild() end,
          setFunc = function(v) self.walkGuild = v end,
          disabled = Off },
        { type = "header", name = GetString(FURYSGUILDTOOLSET_INACTIVE_MEMBERS) },
        { type = "checkbox", name = GetString(FURYSGUILDTOOLSET_INACTIVITY_ALERTS), suggested = true, tooltip = GetString(FURYSGUILDTOOLSET_LISTS_MEMBERS_OFFLINE_LONGER_THAN_THE),
          getFunc = function() return not Off() and M().inactiveEnabled == true end,
          setFunc = function(v) M().inactiveEnabled = v Refresh() end, disabled = Off },
        { type = "slider", name = GetString(FURYSGUILDTOOLSET_OFFICERS_OFFLINE_AFTER_DAYS), min = 1, max = 180, step = 1,
          getFunc = function() return Off() and 30 or M().officerDays end,
          setFunc = function(v) M().officerDays = v Refresh() end, disabled = InactiveOff },
        { type = "slider", name = GetString(FURYSGUILDTOOLSET_MEMBERS_OFFLINE_AFTER_DAYS), min = 1, max = 180, step = 1,
          getFunc = function() return Off() and 21 or M().memberDays end,
          setFunc = function(v) M().memberDays = v Refresh() end, disabled = InactiveOff },
        { type = "slider", name = GetString(FURYSGUILDTOOLSET_RECRUITS_OFFLINE_AFTER_DAYS), min = 1, max = 180, step = 1,
          getFunc = function() return Off() and 14 or M().recruitDays end,
          setFunc = function(v) M().recruitDays = v Refresh() end, disabled = InactiveOff },
        { type = "header", name = GetString(FURYSGUILDTOOLSET_BANK_ALERTS_STACKS_TAKEN_IN_ONE) },
        { type = "slider", name = GetString(FURYSGUILDTOOLSET_WARN_AT_0_NEVER), min = 0, max = 200, step = 1,
          tooltip = GetString(FURYSGUILDTOOLSET_STACKS_A_MEMBER_TAKES_FROM_THE),
          getFunc = function() return Off() and 0 or B().warnAt end,
          setFunc = function(v) B().warnAt = v end, disabled = Off },
        { type = "slider", name = GetString(FURYSGUILDTOOLSET_DEMOTE_AT_0_NEVER), min = 0, max = 200, step = 1,
          tooltip = GetString(FURYSGUILDTOOLSET_STACKS_A_MEMBER_TAKES_IN_ONE),
          getFunc = function() return Off() and 0 or B().demoteAt end,
          setFunc = function(v) B().demoteAt = v end, disabled = Off },
    }
    return { title = GetString(FURYSGUILDTOOLSET_SET_UP_ONE_GUILD), note = NOTE_GUILD, controls = controls }
end

-- 1.34.84 (Albert: "a lot more about the per guild settings pages"): what is on the Guild
-- rules page, part by part, in the order the page shows them.
function Setup:StepRules()
    local parts = {
        { GetString(FURYSGUILDTOOLSET_BANK_LIMITS), GetString(FURYSGUILDTOOLSET_HOW_MANY_STACKS_OR_HOW_MUCH) },
        { GetString(FURYSGUILDTOOLSET_BANK_WHO_TO_IGNORE), GetString(FURYSGUILDTOOLSET_RANKS_AND_PEOPLE_THE_BANK_ALERTS) },
        { GetString(FURYSGUILDTOOLSET_BANK_ACTIONS_AND_MAIL), GetString(FURYSGUILDTOOLSET_WHAT_WARN_AND_DEMOTE_DO_THE) },
        { GetString(FURYSGUILDTOOLSET_BANK_SPACE), GetString(FURYSGUILDTOOLSET_HOW_FULL_COUNTS_AS_NEARLY_FULL) },
        { GetString(FURYSGUILDTOOLSET_BANK_HOPPERS_AND_WATCHLIST), GetString(FURYSGUILDTOOLSET_HOW_SOON_AFTER_JOINING_A_LEAVE) },
        { GetString(FURYSGUILDTOOLSET_INACTIVE_MEMBERS), GetString(FURYSGUILDTOOLSET_DAYS_OFFLINE_FOR_EACH_RANK_AND) },
        { GetString(FURYSGUILDTOOLSET_CONTACT_TEXTS_AND_MAILS), GetString(FURYSGUILDTOOLSET_THE_WHISPER_AND_MAIL_TEXTS_FOR) },
    }
    local controls = {}
    for _, part in ipairs(parts) do
        controls[#controls + 1] = { type = "description", title = part[1], text = part[2] }
    end
    controls[#controls + 1] = { type = "description", text = GetString(FURYSGUILDTOOLSET_SET_ONE_GUILD_THE_WAY_YOU) }
    controls[#controls + 1] = { type = "button", name = GetString(FURYSGUILDTOOLSET_OPEN_GUILD_RULES), width = "half",
        tooltip = GetString(FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_SETTINGS_PAGE),
        func = function() GT.Settings:OpenRules() end }
    return { title = GetString(FURYSGUILDTOOLSET_EACH_GUILD_HAS_ITS_OWN_RULES),
        intro = GetString(FURYSGUILDTOOLSET_WHAT_YOU_JUST_SET_IS_A),
        controls = controls }
end

function Setup:StepLibHistoire()
    local lines = {
        GetString(FURYSGUILDTOOLSET_N1_OPEN_THE_GUILD_WINDOW_G),
        GetString(FURYSGUILDTOOLSET_N2_CLICK_A_GUILD_THEN_THE),
        GetString(FURYSGUILDTOOLSET_N3_IN_THE_GUILDS_YOU_LOOK),
        GetString(FURYSGUILDTOOLSET_N4_UNLOCKS_CUSTOMIZATION_AND_ALLIANCE_WAR),
        GetString(FURYSGUILDTOOLSET_N5_GUILDS_YOU_DON_T_LOOK),
        GetString(FURYSGUILDTOOLSET_N6_LIBHISTOIRE_KEEPS_THESE_CHOICES_FOR),
    }
    local controls = {}
    for _, line in ipairs(lines) do controls[#controls + 1] = { type = "description", text = line } end
    return { title = GetString(FURYSGUILDTOOLSET_SET_UP_LIBHISTOIRE_RECOMMENDED),
        intro = GetString(FURYSGUILDTOOLSET_LIBHISTOIRE_FETCHES_THE_GUILD_HISTORY_THE),
        controls = controls }
end

-- 1.34.84: how to use the addon once it is set up.
function Setup:StepUse()
    return { title = GetString(FURYSGUILDTOOLSET_HOW_TO_USE_THE_REPORT_WINDOW), intro = GetString(FURYSGUILDTOOLSET_THE_REPORT_WINDOW_IS_WHERE_YOU),
        controls = Lines({
            GetString(FURYSGUILDTOOLSET_N1_EACH_TAB_IS_ONE_FEATURE),
            GetString(FURYSGUILDTOOLSET_N2_RIGHT_CLICK_ANY_ROW_TO),
            GetString(FURYSGUILDTOOLSET_N3_REST_YOUR_MOUSE_ON_ANY),
            GetString(FURYSGUILDTOOLSET_N4_EXPORT_COPY_ON_EACH_TAB),
            GetString(FURYSGUILDTOOLSET_N5_THE_GEAR_AT_THE_TOP),
            GetString(FURYSGUILDTOOLSET_N6_ALERTS_COME_TO_YOU_IN),
            GetString(FURYSGUILDTOOLSET_N7_A_GUILD_ACTING_DIFFERENTLY_FROM),
        }) }
end

function Setup:StepDone()
    local controls = {
        { type = "description", text = function()
            local guilds, on, total = 0, 0, 0
            for _, guildId in ipairs(U.GetGuildIds()) do
                if GT:IsAlertGuild(guildId) then guilds = guilds + 1 end
            end
            for _, feature in ipairs(FEATURES) do
                if not feature.always then
                    total = total + 1
                    if feature.get() == true then on = on + 1 end
                end
            end
            local names = {}
            for _, feature in ipairs(FEATURES) do
                if not feature.always and feature.get() == true then names[#names + 1] = feature.name end
            end
            local text
            if guilds == 0 and on == 0 then
                text = GetString(FURYSGUILDTOOLSET_NOTHING_IS_ON_YET_SO_THE)
            elseif on == 0 then
                text = string.format(GetString(FURYSGUILDTOOLSET_ALERTS_FROM_BUT_NO_FEATURE_IS), guilds, guilds == 1 and (GetString(FURYSGUILDTOOLSET_GUILD_4)) or GetString(FURYSGUILDTOOLSET_GUILDS_2))
            else
                text = string.format(GetString(FURYSGUILDTOOLSET_ALERTS_FROM_OF_FEATURES_ON), guilds, guilds == 1 and (GetString(FURYSGUILDTOOLSET_GUILD_4)) or GetString(FURYSGUILDTOOLSET_GUILDS_2), on, total, table.concat(names, ", "))
                if guilds == 0 then text = text .. GetString(FURYSGUILDTOOLSET_NO_GUILD_IS_TICKED_SO_THE) end
            end
            if self:NeedsReload() then
                return text .. GetString(FURYSGUILDTOOLSET_WAITING_FOR_A_RELOAD) .. self:WaitingNames() .. ".|r"
            end
            return text .. GetString(FURYSGUILDTOOLSET_NOTHING_IS_WAITING_FOR_A_RELOAD)
          end },
        { type = "button", name = GetString(FURYSGUILDTOOLSET_RELOAD_TO_APPLY), width = "half",
          tooltip = GetString(FURYSGUILDTOOLSET_RELOADS_THE_INTERFACE_A_FEW_SECONDS),
          func = function() self:Reload() end, disabled = function() return not self:NeedsReload() end },
        { type = "button", name = GetString(FURYSGUILDTOOLSET_OPEN_THE_REPORT_WINDOW), width = "half",
          tooltip = GetString(FURYSGUILDTOOLSET_OPENS_THE_REPORT_WINDOW_FGT_WHERE),
          func = function() GT.Report:Show() end },
        { type = "button", name = GetString(FURYSGUILDTOOLSET_OPEN_SETTINGS), width = "half",
          tooltip = GetString(FURYSGUILDTOOLSET_OPENS_GUILD_TOOLSET_SETTINGS_WHERE_EVERY),
          func = function() GT.Settings:Open() end },
        { type = "button", name = GetString(FURYSGUILDTOOLSET_GUILD_RULES), width = "half",
          tooltip = GetString(FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_SETTINGS_PAGE_2),
          func = function() GT.Settings:OpenRules() end },
        { type = "button", name = GetString(FURYSGUILDTOOLSET_VIDEO_TUTORIAL), width = "half",
          tooltip = GetString(FURYSGUILDTOOLSET_OPENS_THE_VIDEO_TUTORIAL_IN_YOUR),
          func = function() RequestOpenUnsafeURL(VIDEO_URL) end },
        { type = "description", text = GetString(FURYSGUILDTOOLSET_TYPE_FGT_HELP_TO_SEE_EVERY) },
    }
    return { title = GetString(FURYSGUILDTOOLSET_YOU_RE_SET), note = NOTE_LAST, controls = controls }
end

function Setup:ShowWalkthrough()
    if not self.walk then
        self.walk = GT.Theme.SettingsWindow(nil, {
            title = GetString(FURYSGUILDTOOLSET_FURY_S_GUILD_TOOLSET_START_HERE), version = GT.version,
            steps = { self:StepWelcome(), self:StepGuilds(), self:StepBank(), self:StepPeople(), self:StepOneGuild(), self:StepRules(),
                self:StepTrader(), self:StepCommunity(), self:StepAlwaysOn(), self:StepLibHistoire(), self:StepUse(), self:StepDone() },
            onDone = function()
                GT.sv.walkthroughPending = nil
                self:AskReload()
            end,
        })
    end
    GT.sv.walkthroughPending = nil
    self.walk:Show(1)
end

-- A change made elsewhere (Guild Toolset settings) shows in the open walkthrough.
function Setup:RefreshWalkthrough()
    if self.walk then self.walk:Refresh() end
end
