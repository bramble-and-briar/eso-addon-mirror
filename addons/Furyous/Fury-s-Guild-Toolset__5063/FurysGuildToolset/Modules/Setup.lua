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
        id = "members", name = GetString(SI_FURYSGUILDTOOLSET_MEMBERS_5), always = true, tab = "members",
        text = GetString(SI_FURYSGUILDTOOLSET_EVERYONE_IN_YOUR_GUILDS_RANK_TIME),
        tip = GetString(SI_FURYSGUILDTOOLSET_ALWAYS_ON_RIGHT_CLICK_A_MEMBER),
        settings = function() GT.Settings:OpenRules() end,
    },
    {
        id = "bank", suggested = true, name = GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS), reload = true, perGuild = true, tab = "bank",
        text = GetString(SI_FURYSGUILDTOOLSET_LISTS_MEMBERS_WHO_TAKE_MORE_FROM),
        tip = GetString(SI_FURYSGUILDTOOLSET_YOU_DECIDE_WHAT_HAPPENS_WARN_DEMOTE),
        get = function() return Module("bank").sv.enabled end,
        set = function(on) Module("bank").sv.enabled = on end,
        settings = function() GT.Settings:OpenRules() end,
    },
    {
        id = "log", suggested = true, name = GetString(SI_FURYSGUILDTOOLSET_HISTORY_LOG), reload = true, tab = "log",
        text = GetString(SI_FURYSGUILDTOOLSET_KEEPS_A_SEARCHABLE_RECORD_OF_BANK),
        tip = GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS_AND_BANK_HOPPERS_USE),
        get = function() return Module("log").sv.enabled end,
        set = function(on) Module("log").sv.enabled = on end,
        settings = function() GT.Settings:Open() end,
    },
    {
        id = "inactive", suggested = true, name = GetString(SI_FURYSGUILDTOOLSET_INACTIVE_MEMBERS), perGuild = true, tab = "inactive",
        text = GetString(SI_FURYSGUILDTOOLSET_LISTS_MEMBERS_WHO_HAVE_BEEN_OFFLINE),
        tip = GetString(SI_FURYSGUILDTOOLSET_TURNS_INACTIVITY_ALERTS_ON_OR_OFF),
        get = InactiveOn,
        set = SetInactive,
        settings = function() GT.Settings:OpenRules() end,
    },
    {
        id = "hoppers", suggested = true, name = GetString(SI_FURYSGUILDTOOLSET_BANK_HOPPERS), reload = true, perGuild = true, tab = "watchlist",
        text = GetString(SI_FURYSGUILDTOOLSET_LISTS_PEOPLE_WHO_JOIN_A_GUILD),
        tip = GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_A_HOPPER_TO_BLACKLIST),
        get = function() return Module("hoppers").sv.enabled end,
        set = SetHoppers,
        settings = function() GT.Settings:OpenRules() end,
    },
    {
        id = "capacity", suggested = true, name = GetString(SI_FURYSGUILDTOOLSET_BANK_SPACE), perGuild = true, tab = "bank",
        text = GetString(SI_FURYSGUILDTOOLSET_ALERTS_YOU_WHEN_A_GUILD_BANK),
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_GAME_ONLY_LETS_AN_ADDON),
        get = function() return Module("capacity").sv.enabled end,
        set = function(on) Module("capacity").sv.enabled = on; Module("capacity"):Listen() end,
        settings = function() GT.Settings:OpenRules() end,
    },
    {
        id = "trader", name = GetString(SI_FURYSGUILDTOOLSET_TRADER_AND_SALES), reload = true, tab = "trader",
        text = GetString(SI_FURYSGUILDTOOLSET_WEEKLY_TOTALS_WHAT_THE_GUILD_TRADER),
        tip = GetString(SI_FURYSGUILDTOOLSET_FILLS_THE_TRADER_TAB_FROM_THE),
        get = function() return Module("trader").sv.enabled end,
        set = function(on) Module("trader").sv.enabled = on end,
        settings = function() GT.Settings:Open() end,
    },
    {
        id = "recruit", name = GetString(SI_FURYSGUILDTOOLSET_RECRUITING), tab = "recruit",
        text = GetString(SI_FURYSGUILDTOOLSET_ZONE_ADS_WITH_COOLDOWNS_AND_A),
        tip = GetString(SI_FURYSGUILDTOOLSET_THIS_SWITCH_IS_FOR_AUTO_RECRUIT),
        get = function() return Module("recruit").sv.enabled end,
        set = SetRecruit,
        settings = function() OpenPanel(Module("recruit").panel) end,
    },
    {
        -- 2026.12.21.09: the Applications log has its own switch on the Recruiting page; the guide shows it too.
        id = "applog", name = GetString(SI_FURYSGUILDTOOLSET_KEEP_A_LOG_OF_GUILD_APPLICATIONS), reload = true,
        text = GetString(SI_FURYSGUILDTOOLSET_KEEPS_EVERY_GUILD_APPLICATION_IN_A),
        get = function() return Module("recruit").sv.appLog end,
        set = function(on) local recruit = Module("recruit"); recruit.sv.appLog = on; recruit:ListenApps() end,
        settings = function() OpenPanel(Module("recruit").panel) end,
    },
    {
        id = "events", name = GetString(SI_FURYSGUILDTOOLSET_EVENTS_2), tab = "events",
        text = GetString(SI_FURYSGUILDTOOLSET_PASTE_A_DISCORD_SIGN_UP_SHEET),
        tip = GetString(SI_FURYSGUILDTOOLSET_WORKS_WITH_SESH_POSTS_OR_ANY),
        get = function() return Module("events").sv.enabled end,
        set = function(on) Module("events"):SetEnabled(on) end,
        settings = function() OpenPanel(Module("events").panel) end,
    },
    {
        id = "raffle", name = GetString(SI_FURYSGUILDTOOLSET_RAFFLE_2), reload = true, tab = "raffle",
        text = GetString(SI_FURYSGUILDTOOLSET_RUNS_A_GUILD_RAFFLE_TICKETS_BOUGHT),
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_PRIZE_TICKET_PRICE_AND_SALE),
        get = function() return Module("raffle").sv.enabled end,
        set = function(on) Module("raffle").sv.enabled = on end,
        settings = function() OpenPanel(Module("raffle").panel) end,
    },
    {
        id = "milestones", suggested = true, name = GetString(SI_FURYSGUILDTOOLSET_MEMBER_ANNIVERSARIES), reload = true, perGuild = true, tab = "members",
        text = GetString(SI_FURYSGUILDTOOLSET_WHEN_A_MEMBER_REACHES_30_90),
        tip = GetString(SI_FURYSGUILDTOOLSET_USES_THE_JOIN_DATES_FROM_ROSTER),
        get = function() return Module("milestones").sv.enabled end,
        set = function(on) Module("milestones").sv.enabled = on end,
        settings = function() GT.Settings:Open() end,
    },
    {
        id = "bankjunk", name = GetString(SI_FURYSGUILDTOOLSET_GUILD_BANK_JUNK),
        text = GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_A_GUILD_BANK_ITEM),
        tip = GetString(SI_FURYSGUILDTOOLSET_DECONSTRUCTABLE_ITEMS_WAIT_FOR_YOUR_NEXT),
        get = function() return Module("bankjunk").sv.enabled end,
        set = function(on) Module("bankjunk").sv.enabled = on; Module("bankjunk"):Listen() end,
        settings = function() GT.Settings:Open() end,
    },
    {
        id = "restack", name = GetString(SI_FURYSGUILDTOOLSET_GUILD_BANK_RESTACK),
        text = GetString(SI_FURYSGUILDTOOLSET_A_RESTACK_BUTTON_AT_THE_GUILD),
        tip = GetString(SI_FURYSGUILDTOOLSET_EACH_MOVE_SHOWS_IN_GUILD_HISTORY),
        get = function() return Module("restack").sv.enabled end,
        set = function(on) Module("restack").sv.enabled = on; Module("restack"):Listen() end,
        settings = function() GT.Settings:Open() end,
    },
    {
        id = "crier", name = "Guild Crier", always = true, tab = "crier",
        text = GetString(SI_FURYSGUILDTOOLSET_YOUR_SAVED_GUILD_ZONE_AND_WHISPER),
        tip = GetString(SI_FURYSGUILDTOOLSET_ALWAYS_ON_OPEN_IT_FROM_THE),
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
local PAGE_NAMES = { rules = GetString(SI_FURYSGUILDTOOLSET_GUILD_RULES), recruit = GetString(SI_FURYSGUILDTOOLSET_RECRUITING), events = GetString(SI_FURYSGUILDTOOLSET_EVENTS_2), raffle = GetString(SI_FURYSGUILDTOOLSET_RAFFLE_2), crier = "Guild Crier" }
local RULES_TABS = { members = true, inactive = true, bank = true, watchlist = true, capacity = true }

function Setup:SettingsPageForTab(tabId)
    local feature = FeatureForTab(tabId)
    if not feature then return GetString(SI_FURYSGUILDTOOLSET_THE_MAIN_SETTINGS_PAGE) end
    local page = RULES_TABS[feature.tab] and PAGE_NAMES.rules or PAGE_NAMES[feature.tab]
    if page then return string.format(GetString(SI_FURYSGUILDTOOLSET_THE_PAGE_SETTINGS_PAGE), page) end
    return GetString(SI_FURYSGUILDTOOLSET_THE_MAIN_SETTINGS_PAGE)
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
    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_RELOAD_TO_APPLY), GetString(SI_FURYSGUILDTOOLSET_RELOAD_THE_UI_NOW_A_FEW),
        function() ReloadUI("ingame") end)
end

-- 1.34.82: closing Guild Toolset settings (or the walkthrough) with a change that only starts
-- after a reload asks once to reload. Cancel waits; it asks again only when something else changes.
function Setup:AskReload()
    if not self:NeedsReload() then return end
    local key = self:WaitingKey()
    if key == self.askedKey then return end
    self.askedKey = key
    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_RELOAD_TO_APPLY),
        string.format(GetString(SI_FURYSGUILDTOOLSET_THESE_START_OR_STOP_AFTER_A_RELOAD), self:WaitingNames()),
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
-- 2026.12.18.01: rewritten in plain words, one subject per step.
-- 2026.12.21.09 (Albert: "like teaching a 12 year old"): one job per step, short numbered lines,
-- and a try-it button where there is something to open. The bank is two steps (catch theft,
-- keep it tidy), a guild's days and limits sit next to the switch they belong to, recruiting
-- has its own step, and LibHistoire and the keys are one line each on the last step.
------------------------------------------------------------------------------
local NOTE_FIRST = GetString(SI_FURYSGUILDTOOLSET_THIS_GUIDE_SHOWS_YOU_EVERY_PART)
local NOTE_MIDDLE = GetString(SI_FURYSGUILDTOOLSET_REST_YOUR_MOUSE_ON_A_SWITCH)
local NOTE_GUILD = GetString(SI_FURYSGUILDTOOLSET_THESE_ARE_THE_BASICS_FOR_ONE)
local NOTE_LAST = GetString(SI_FURYSGUILDTOOLSET_YOU_CAN_OPEN_THIS_GUIDE_AGAIN)

-- The guild the "Catch bank theft" and "Who went quiet" steps show: the one picked there, else
-- the first guild you get alerts from.
function Setup:WalkGuild()
    if self.walkGuild and GT:IsAlertGuild(self.walkGuild) then return self.walkGuild end
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) then return guildId end
    end
end

local function Refresh() GT.Report:RefreshIfShown() end

local function Line(controls, text)
    controls[#controls + 1] = { type = "description", text = text }
    return controls
end

local function Lines(lines)
    local controls = {}
    for _, line in ipairs(lines) do Line(controls, line) end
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
            if f.perGuild then tip = tip .. GetString(SI_FURYSGUILDTOOLSET_ONLY_IN_THE_GUILDS_YOU_TICKED) end
            if f.reload then tip = tip .. GetString(SI_FURYSGUILDTOOLSET_STARTS_OR_STOPS_AFTER_A_RELOAD) end
            return tip
        end,
        getFunc = function() return f.get() == true end,
        setFunc = function(v) f.set(v) Refresh() end }
end

-- A feature switch with one plain line under it that says what it does.
local function Feature(controls, id, text)
    controls[#controls + 1] = FeatureSwitch(id)
    return Line(controls, text or FeatureById(id).text)
end

-- A button that opens one tab of the report window, so you can look at it while you read.
local function TabButton(controls, name, tabId)
    controls[#controls + 1] = { type = "button", name = name, width = "half",
        tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THAT_TAB_OF_THE_REPORT),
        func = function() GT.Report:Show(tabId) end }
    return controls
end

-- The guild a step sets up (steps 3 and 5 share the choice). Only ticked guilds are listed.
function Setup:GuildPicker()
    local function Ticked(names)
        local out = {}
        for _, guildId in ipairs(U.GetGuildIds()) do
            if GT:IsAlertGuild(guildId) then out[#out + 1] = names and U.GuildName(guildId) or guildId end
        end
        return out
    end
    return { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_GUILD_2),
        choices = function() return Ticked(true) end,
        choicesValues = function() return Ticked(false) end,
        getFunc = function() return self:WalkGuild() end,
        setFunc = function(v) self.walkGuild = v end,
        disabled = function() return self:WalkGuild() == nil end }
end

function Setup:StepWelcome()
    local controls = Lines({
        GetString(SI_FURYSGUILDTOOLSET_WELCOME_OFFICER_THIS_ADDON_HELPS_YOU),
        GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_STARTS_TURNED_OFF_YOU_PICK),
        GetString(SI_FURYSGUILDTOOLSET_SOME_SWITCHES_SAY_SUGGESTED_THOSE_MAKE),
        GetString(SI_FURYSGUILDTOOLSET_NOTHING_HAPPENS_UNLESS_YOU_SWITCH_IT),
        GetString(SI_FURYSGUILDTOOLSET_THE_REPORT_WINDOW_IS_WHERE_YOU),
        GetString(SI_FURYSGUILDTOOLSET_N1_RIGHT_CLICK_A_ROW_TO),
    })
    controls[#controls + 1] = { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_OPEN_THE_REPORT_WINDOW), width = "half",
        tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_REPORT_WINDOW_FGT_SO),
        func = function() GT.Report:Show() end }
    return { title = GetString(SI_FURYSGUILDTOOLSET_WELCOME_TO_FURY_S_GUILD_TOOLSET), note = NOTE_FIRST, controls = controls }
end

function Setup:StepGuilds()
    local controls = {}
    local guildIds = U.GetGuildIds()
    if #guildIds == 0 then
        controls[1] = { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_YOU_AREN_T_IN_A_GUILD_2) }
    end
    for _, guildId in ipairs(guildIds) do
        local gid = guildId
        controls[#controls + 1] = { type = "checkbox", name = U.GuildName(gid),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_GET_ALERTS_FROM_THIS_GUILD_ITS),
            getFunc = function() return GT:IsAlertGuild(gid) end,
            setFunc = function() self:ToggleGuild(gid) end }
    end
    Line(controls, GetString(SI_FURYSGUILDTOOLSET_ALERTS_ONLY_COME_FROM_THE_GUILDS))
    return { title = GetString(SI_FURYSGUILDTOOLSET_PICK_YOUR_GUILDS),
        intro = GetString(SI_FURYSGUILDTOOLSET_TICK_THE_GUILDS_YOU_LOOK_AFTER),
        controls = controls }
end

-- Step 3: the two switches that catch theft, then one guild's two limits. The sliders are the
-- same saved values as Guild rules > 2. Bank limits, under the same names.
function Setup:StepTheft()
    local bank = GT:GetModule("bank")
    local function Off() return self:WalkGuild() == nil end
    local function B() return bank:G(self:WalkGuild()) end
    local controls = {}
    Line(controls, GetString(SI_FURYSGUILDTOOLSET_N1_TURN_ON_BANK_ALERTS_AND))
    controls[#controls + 1] = FeatureSwitch("bank")
    controls[#controls + 1] = FeatureSwitch("log")
    Line(controls, function()
        if Off() then return GetString(SI_FURYSGUILDTOOLSET_TICK_A_GUILD_IN_STEP_2) end
        return GetString(SI_FURYSGUILDTOOLSET_N2_PICK_A_GUILD_SET_HOW)
    end)
    controls[#controls + 1] = self:GuildPicker()
    -- With no guild ticked the sliders show what a guild starts with (demote at 50, no warning).
    controls[#controls + 1] = { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_ITEMS_WARN_AT_0_NEVER), min = 0, max = 200, step = 1,
        tooltip = GetString(SI_FURYSGUILDTOOLSET_STACKS_A_MEMBER_TAKES_FROM_THE),
        getFunc = function() return Off() and bank.defaults.warnAt or B().warnAt end,
        setFunc = function(v) B().warnAt = v end, disabled = Off }
    controls[#controls + 1] = { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_ITEMS_DEMOTE_AT_0_NEVER), min = 0, max = 200, step = 1,
        tooltip = GetString(SI_FURYSGUILDTOOLSET_STACKS_A_MEMBER_TAKES_IN_ONE),
        getFunc = function() return Off() and bank.defaults.demoteAt or B().demoteAt end,
        setFunc = function(v) B().demoteAt = v end, disabled = Off }
    Line(controls, GetString(SI_FURYSGUILDTOOLSET_N3_A_MEMBER_OVER_A_LIMIT))
    Line(controls, GetString(SI_FURYSGUILDTOOLSET_YOUR_BANKERS_ARE_SKIPPED_THE_TOP))
    return { title = GetString(SI_FURYSGUILDTOOLSET_CATCH_BANK_THEFT), note = NOTE_GUILD,
        intro = GetString(SI_FURYSGUILDTOOLSET_SEE_WHO_TAKES_TOO_MUCH_FROM),
        controls = controls }
end

function Setup:StepTidy()
    local controls = {}
    Feature(controls, "capacity", GetString(SI_FURYSGUILDTOOLSET_TELLS_YOU_WHEN_A_GUILD_BANK))
    Feature(controls, "restack", GetString(SI_FURYSGUILDTOOLSET_ADDS_A_RESTACK_BUTTON_AT_THE))
    Feature(controls, "bankjunk", GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_A_GUILD_BANK_ITEM_2))
    return { title = GetString(SI_FURYSGUILDTOOLSET_KEEP_THE_BANK_TIDY), note = NOTE_MIDDLE,
        intro = GetString(SI_FURYSGUILDTOOLSET_HELPERS_FOR_THE_GUILD_BANK_TURN),
        controls = controls }
end

-- Step 5: one guild's Inactivity alerts switch and its three day limits, the same saved values
-- and names as Guild rules > 8. Inactive members.
function Setup:StepQuiet()
    local members = GT:GetModule("members")
    local function Off() return self:WalkGuild() == nil end
    local function M() return members:G(self:WalkGuild()) end
    local function InactiveOff() return Off() or not M().inactiveEnabled end
    local function Days(name, key)
        return { type = "slider", name = name, min = 1, max = 180, step = 1,
            getFunc = function() return Off() and members.defaults[key] or M()[key] end,
            setFunc = function(v) M()[key] = v Refresh() end, disabled = InactiveOff }
    end
    local controls = {}
    Line(controls, function()
        if Off() then return GetString(SI_FURYSGUILDTOOLSET_TICK_A_GUILD_IN_STEP_2) end
        return GetString(SI_FURYSGUILDTOOLSET_N1_PICK_A_GUILD)
    end)
    controls[#controls + 1] = self:GuildPicker()
    Line(controls, GetString(SI_FURYSGUILDTOOLSET_N2_TURN_ON_INACTIVITY_ALERTS_FOR))
    controls[#controls + 1] = { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_INACTIVITY_ALERTS), suggested = true,
        tooltip = GetString(SI_FURYSGUILDTOOLSET_LISTS_MEMBERS_OFFLINE_LONGER_THAN_THE),
        getFunc = function() return not Off() and M().inactiveEnabled == true end,
        setFunc = function(v) M().inactiveEnabled = v Refresh() end, disabled = Off }
    Line(controls, GetString(SI_FURYSGUILDTOOLSET_N3_SET_HOW_MANY_DAYS_OFFLINE))
    controls[#controls + 1] = Days(GetString(SI_FURYSGUILDTOOLSET_OFFICER_LIMIT_DAYS_OFFLINE), "officerDays")
    controls[#controls + 1] = Days(GetString(SI_FURYSGUILDTOOLSET_MEMBER_LIMIT_DAYS_OFFLINE), "memberDays")
    controls[#controls + 1] = Days(GetString(SI_FURYSGUILDTOOLSET_RECRUIT_LIMIT_DAYS_OFFLINE), "recruitDays")
    Line(controls, GetString(SI_FURYSGUILDTOOLSET_THEY_SHOW_ON_THE_INACTIVE_TAB))
    return { title = GetString(SI_FURYSGUILDTOOLSET_WHO_WENT_QUIET), note = NOTE_GUILD,
        intro = GetString(SI_FURYSGUILDTOOLSET_LISTS_MEMBERS_WHO_HAVE_BEEN_OFFLINE),
        controls = controls }
end

function Setup:StepPeople()
    local controls = {}
    Feature(controls, "hoppers", GetString(SI_FURYSGUILDTOOLSET_HOPPERS_JOIN_EMPTY_THE_BANK_AND))
    Feature(controls, "milestones")
    Line(controls, GetString(SI_FURYSGUILDTOOLSET_PEOPLE_WHO_LEFT_ARE_ON_THE))
    TabButton(controls, GetString(SI_FURYSGUILDTOOLSET_OPEN_THE_MEMBERS_TAB), "members")
    return { title = GetString(SI_FURYSGUILDTOOLSET_WHO_COMES_AND_GOES), note = NOTE_MIDDLE, controls = controls }
end

-- The Guild rules page in three lines and a button (the page explains each of its ten parts itself).
function Setup:StepRules()
    local controls = Lines({
        GetString(SI_FURYSGUILDTOOLSET_N1_EVERY_GUILD_YOU_TICKED_HAS),
        GetString(SI_FURYSGUILDTOOLSET_N2_SET_ONE_GUILD_THE_WAY),
        GetString(SI_FURYSGUILDTOOLSET_AUTO_DEMOTE_IS_IN_PART_4),
    })
    controls[#controls + 1] = { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_OPEN_GUILD_RULES), width = "half",
        tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_SETTINGS_PAGE),
        func = function() GT.Settings:OpenRules() end }
    return { title = GetString(SI_FURYSGUILDTOOLSET_EACH_GUILD_HAS_ITS_OWN_RULES), controls = controls }
end

function Setup:StepTrader()
    local controls = {}
    Feature(controls, "trader", GetString(SI_FURYSGUILDTOOLSET_WEEKLY_SALES_TAX_AND_WHAT_THE))
    Line(controls, GetString(SI_FURYSGUILDTOOLSET_N1_OPEN_THE_TRADER_TAB_N2))
    Line(controls, GetString(SI_FURYSGUILDTOOLSET_VIEW_BIDS_IS_YOUR_OWN_BID))
    TabButton(controls, GetString(SI_FURYSGUILDTOOLSET_OPEN_THE_TRADER_TAB), "trader")
    return { title = GetString(SI_FURYSGUILDTOOLSET_YOUR_GUILD_TRADER), note = NOTE_MIDDLE, controls = controls }
end

function Setup:StepRecruit()
    local controls = {}
    Feature(controls, "recruit")
    Feature(controls, "applog")
    Line(controls, GetString(SI_FURYSGUILDTOOLSET_WELCOME_MESSAGES_WHISPER_INVITES_AND_THE))
    controls[#controls + 1] = { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_OPEN_RECRUITING_SETTINGS), width = "half",
        tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_RECRUITING_SETTINGS_PAGE),
        func = function() OpenPanel(Module("recruit").panel) end }
    return { title = GetString(SI_FURYSGUILDTOOLSET_RECRUITING), note = NOTE_MIDDLE, controls = controls }
end

function Setup:StepEvents()
    local controls = {}
    Feature(controls, "events")
    Feature(controls, "raffle", GetString(SI_FURYSGUILDTOOLSET_TICKETS_FOR_GOLD_THEN_A_WINNERS))
    Line(controls, GetString(SI_FURYSGUILDTOOLSET_TRY_THE_DRAW_SHOW_IT_PLAYS))
    controls[#controls + 1] = { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_REHEARSE_DRAW_SHOW), width = "half",
        tooltip = GetString(SI_FURYSGUILDTOOLSET_PLAYS_THE_DRAW_SHOW_WITH_PRETEND),
        func = function()
            local raffle = Module("raffle")
            raffle:RehearseShow(raffle:Cur())
        end }
    return { title = GetString(SI_FURYSGUILDTOOLSET_EVENTS_AND_RAFFLES), note = NOTE_MIDDLE, controls = controls }
end

function Setup:StepAlwaysOn()
    local controls = Lines({
        GetString(SI_FURYSGUILDTOOLSET_GUILD_TAB_YOUR_MESSAGE_OF_THE),
        GetString(SI_FURYSGUILDTOOLSET_COMMUNICATIONS_TAB_YOUR_SAVED_MESSAGES_AND),
        GetString(SI_FURYSGUILDTOOLSET_BANK_REPORT_RIGHT_CLICK_ANY_MEMBER),
        GetString(SI_FURYSGUILDTOOLSET_YOU_CAN_ONLY_CHANGE_WHAT_YOUR),
    })
    TabButton(controls, GetString(SI_FURYSGUILDTOOLSET_OPEN_THE_GUILD_TAB), "guild")
    -- The Crier menu is paused while the standalone Fury's Guild Crier is on.
    controls[#controls + 1] = { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_OPEN_THE_CRIER_MENU), width = "half",
        tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GUILD_CRIER_MENU_YOUR),
        func = function() GT.Crier.KeyToggleMenu() end,
        disabled = function() return not (GT.Crier and GT.Crier.active) end }
    return { title = GetString(SI_FURYSGUILDTOOLSET_ALWAYS_ON_NO_SWITCH_NEEDED),
        intro = GetString(SI_FURYSGUILDTOOLSET_THESE_WORK_RIGHT_AWAY),
        controls = controls }
end

function Setup:StepDone()
    local controls = {
        { type = "description", text = function()
            local guilds, total = 0, 0
            for _, guildId in ipairs(U.GetGuildIds()) do
                if GT:IsAlertGuild(guildId) then guilds = guilds + 1 end
            end
            -- What is on and what is off, by name.
            local names, offNames = {}, {}
            for _, feature in ipairs(FEATURES) do
                if not feature.always then
                    total = total + 1
                    if feature.get() == true then names[#names + 1] = feature.name else offNames[#offNames + 1] = feature.name end
                end
            end
            local on = #names
            local text
            if guilds == 0 and on == 0 then
                text = GetString(SI_FURYSGUILDTOOLSET_NOTHING_IS_ON_YET_SO_THE)
            elseif on == 0 then
                text = string.format(GetString(guilds == 1 and SI_FURYSGUILDTOOLSET_ALERTS_FROM_1_GUILD_BUT_NO_FEATURE or SI_FURYSGUILDTOOLSET_ALERTS_FROM_N_GUILDS_BUT_NO_FEATURE), guilds)
            else
                text = string.format(GetString(guilds == 1 and SI_FURYSGUILDTOOLSET_ALERTS_FROM_1_GUILD_FEATURES_ON or SI_FURYSGUILDTOOLSET_ALERTS_FROM_N_GUILDS_FEATURES_ON), guilds, on, total, table.concat(names, ", "))
                if #offNames > 0 then text = text .. string.format(GetString(SI_FURYSGUILDTOOLSET_OFF_NAMES), table.concat(offNames, ", ")) end
                if guilds == 0 then text = text .. GetString(SI_FURYSGUILDTOOLSET_NO_GUILD_IS_TICKED_SO_THE) end
            end
            if self:NeedsReload() then
                return text .. string.format(GetString(SI_FURYSGUILDTOOLSET_WAITING_FOR_A_RELOAD_NAMES), self:WaitingNames())
            end
            return text .. GetString(SI_FURYSGUILDTOOLSET_NOTHING_IS_WAITING_FOR_A_RELOAD)
          end },
        { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_RELOAD_TO_APPLY), width = "half",
          tooltip = GetString(SI_FURYSGUILDTOOLSET_RELOADS_THE_INTERFACE_A_FEW_SECONDS),
          func = function() self:Reload() end, disabled = function() return not self:NeedsReload() end },
        { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_OPEN_THE_REPORT_WINDOW), width = "half",
          tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_REPORT_WINDOW_FGT_WHERE),
          func = function() GT.Report:Show() end },
        { type = "button", name = GetString(SI_LIBFURY_W_OPEN_SETTINGS), width = "half",
          tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_GUILD_TOOLSET_SETTINGS_WHERE_EVERY),
          func = function() GT.Settings:Open() end },
        { type = "button", name = GetString(SI_LIBFURY_W_VIDEO_TUTORIAL), width = "half",
          tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_VIDEO_TUTORIAL_IN_YOUR),
          func = function() RequestOpenUnsafeURL(VIDEO_URL) end },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_HISTORY_LOADS_FASTER_WHEN_LIBHISTOIRE_ONLY) },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_WANT_KEYS_PRESS_ESC_CLICK_CONTROLS) },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_TYPE_FGT_HELP_TO_SEE_EVERY) },
    }
    return { title = GetString(SI_LIBFURY_W_YOURE_SET), note = NOTE_LAST, controls = controls }
end

function Setup:ShowWalkthrough()
    if not self.walk then
        self.walk = GT.Theme.SettingsWindow(nil, {
            title = GetString(SI_FURYSGUILDTOOLSET_FURY_S_GUILD_TOOLSET_START_HERE), version = GT.version,
            -- Step 2 is named in texts ("Tick a guild in step 2 first", "Click Back to step 2"): keep StepGuilds second.
            steps = { self:StepWelcome(), self:StepGuilds(), self:StepTheft(), self:StepTidy(), self:StepQuiet(), self:StepPeople(),
                self:StepRules(), self:StepTrader(), self:StepRecruit(), self:StepEvents(), self:StepAlwaysOn(), self:StepDone() },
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
