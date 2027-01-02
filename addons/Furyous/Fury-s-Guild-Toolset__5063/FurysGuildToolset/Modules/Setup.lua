-- Start here: a short guide, one step at a time, in LibFury's guide window. It opens once on a new install
-- (when the report window first opens) and again with the Start here button in the report window's title bar,
-- /fgt start, or the Start here button in Guild Toolset settings.

local GT = FurysGuildToolset
local U = GT.Util

local Setup = GT:RegisterModule("setup", {})

local VIDEO_URL = "https://www.youtube.com/live/Mu5XLmR2MXA"

local function Module(id)
    return GT:GetModule(id)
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
        settings = function() GT.Settings:Open("bank") end,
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
        id = "hoppers", suggested = true, name = GetString(SI_FURYSGUILDTOOLSET_BANK_HOPPERS), reload = true, perGuild = true,
            tab = "watchlist",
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
        settings = function() GT.Settings:Open("members") end,
    },
    {
        id = "recruit", name = GetString(SI_FURYSGUILDTOOLSET_RECRUITING), tab = "recruit",
        text = GetString(SI_FURYSGUILDTOOLSET_ZONE_ADS_WITH_COOLDOWNS_AND_A),
        tip = GetString(SI_FURYSGUILDTOOLSET_THIS_SWITCH_IS_FOR_AUTO_RECRUIT),
        get = function() return Module("recruit").sv.enabled end,
        set = SetRecruit,
        settings = function() Module("recruit"):OpenSettings() end,
    },
    {
        -- The Applications log has its own switch on the Recruiting page; the guide shows it too.
        id = "applog", name = GetString(SI_FURYSGUILDTOOLSET_KEEP_A_LOG_OF_GUILD_APPLICATIONS), reload = true,
        text = GetString(SI_FURYSGUILDTOOLSET_KEEPS_EVERY_GUILD_APPLICATION_IN_A),
        get = function() return Module("recruit").sv.appLog end,
        set = function(on) local recruit = Module("recruit"); recruit.sv.appLog = on; recruit:ListenApps() end,
        settings = function() Module("recruit"):OpenSettings() end,
    },
    {
        id = "events", name = GetString(SI_FURYSGUILDTOOLSET_EVENTS_2), tab = "events",
        text = GetString(SI_FURYSGUILDTOOLSET_PASTE_A_DISCORD_SIGN_UP_SHEET),
        tip = GetString(SI_FURYSGUILDTOOLSET_WORKS_WITH_SESH_POSTS_OR_ANY),
        get = function() return Module("events").sv.enabled end,
        set = function(on) Module("events"):SetEnabled(on) end,
        settings = function() Module("events"):OpenSettings() end,
    },
    {
        id = "raffle", name = GetString(SI_FURYSGUILDTOOLSET_RAFFLE_2), reload = true, tab = "raffle",
        text = GetString(SI_FURYSGUILDTOOLSET_RUNS_A_GUILD_RAFFLE_TICKETS_BOUGHT),
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_PRIZE_TICKET_PRICE_AND_SALE),
        get = function() return Module("raffle").sv.enabled end,
        set = function(on) Module("raffle").sv.enabled = on end,
        settings = function() Module("raffle"):OpenSettings() end,
    },
    {
        id = "milestones", suggested = true, name = GetString(SI_FURYSGUILDTOOLSET_MEMBER_ANNIVERSARIES), reload = true, perGuild = true,
            tab = "members",
        text = GetString(SI_FURYSGUILDTOOLSET_WHEN_A_MEMBER_REACHES_30_90),
        tip = GetString(SI_FURYSGUILDTOOLSET_USES_THE_JOIN_DATES_FROM_ROSTER),
        get = function() return Module("milestones").sv.enabled end,
        set = function(on) Module("milestones").sv.enabled = on end,
        settings = function() GT.Settings:Open("members") end,
    },
    {
        id = "bankjunk", name = GetString(SI_FURYSGUILDTOOLSET_GUILD_BANK_JUNK),
        text = GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_A_GUILD_BANK_ITEM),
        tip = GetString(SI_FURYSGUILDTOOLSET_DECONSTRUCTABLE_ITEMS_WAIT_FOR_YOUR_NEXT),
        get = function() return Module("bankjunk").sv.enabled end,
        set = function(on) Module("bankjunk").sv.enabled = on; Module("bankjunk"):Listen() end,
        settings = function() GT.Settings:Open("bank") end,
    },
    {
        id = "restack", name = GetString(SI_FURYSGUILDTOOLSET_GUILD_BANK_RESTACK),
        text = GetString(SI_FURYSGUILDTOOLSET_A_RESTACK_BUTTON_AT_THE_GUILD),
        tip = GetString(SI_FURYSGUILDTOOLSET_EACH_MOVE_SHOWS_IN_GUILD_HISTORY),
        get = function() return Module("restack").sv.enabled end,
        set = function(on) Module("restack").sv.enabled = on; Module("restack"):Listen() end,
        settings = function() GT.Settings:Open("bank") end,
    },
    {
        id = "crier", name = GetString(SI_FURYSGUILDTOOLSET_SAVED_MESSAGES), always = true, tab = "crier",
        text = GetString(SI_FURYSGUILDTOOLSET_YOUR_SAVED_GUILD_ZONE_AND_WHISPER),
        tip = GetString(SI_FURYSGUILDTOOLSET_ALWAYS_ON_OPEN_IT_FROM_THE),
        settings = OpenCrierSettings,
    },
}

-- The report window's settings gear opens the settings of the tab you're on. Tabs that share a
-- feature's settings; any other tab opens the main settings page.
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
local PAGE_NAMES = { rules = GetString(SI_FURYSGUILDTOOLSET_GUILD_RULES), recruit = GetString(SI_FURYSGUILDTOOLSET_RECRUITING),
    events = GetString(SI_FURYSGUILDTOOLSET_EVENTS_2), raffle = GetString(SI_FURYSGUILDTOOLSET_RAFFLE_2),
    crier = GetString(SI_FURYSGUILDTOOLSET_SAVED_MESSAGES) }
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

-- Closing Guild Toolset settings (or the walkthrough) with a change that only starts after a reload
-- asks once to reload. Cancel waits; it asks again only when something else changes.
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

-- The walkthrough
-- The guild whose two limits the "Guard the guild bank" step shows: the one picked there, else the
-- first guild you get alerts from.
function Setup:WalkGuild()
    if self.walkGuild and GT:IsAlertGuild(self.walkGuild) then return self.walkGuild end
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) then return guildId end
    end
end

local function Refresh() GT.Report:RefreshIfShown() end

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

-- Any control with its plain line under it.
local function Hint(control, hint)
    control.hint = hint
    return control
end

local function Switch(id, hint) return Hint(FeatureSwitch(id), hint) end

-- A button that opens one tab of the report window. The guide comes back on the same step when it closes.
function Setup:TabButton(name, tabId, hint)
    return { type = "button", name = name, hint = hint,
        func = function()
            GT.Theme.WalkAway(self.walk, function() GT.Report:Show(tabId) end, GT.Report.control)
        end }
end

-- A button that closes the guide and opens something else.
function Setup:LeaveButton(name, hint, Open)
    return { type = "button", name = name, width = "half", hint = hint,
        func = function()
            self.walk:Hide()
            Open()
        end }
end

-- The guild the bank limits are for. Only ticked guilds are listed.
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
        hint = SI_FURYSGUILDTOOLSET_SH3_4,
        disabled = function() return self:WalkGuild() == nil end }
end

function Setup:StepWelcome()
    local G = GT.Theme.Guide
    return G.Welcome(SI_FURYSGUILDTOOLSET_WELCOME_TO_FURY_S_GUILD_TOOLSET, SI_FURYSGUILDTOOLSET_SH1_IDEA,
        { SI_FURYSGUILDTOOLSET_SH1_2_1, SI_FURYSGUILDTOOLSET_SH1_2_2, SI_FURYSGUILDTOOLSET_SH1_2_3, SI_FURYSGUILDTOOLSET_SH1_2_4 },
        { G.Know(SI_FURYSGUILDTOOLSET_SH1_3) })
end

function Setup:StepGuilds()
    local controls = {}
    local guildIds = U.GetGuildIds()
    if #guildIds == 0 then
        controls[1] = { type = "description", text = SI_FURYSGUILDTOOLSET_YOU_AREN_T_IN_A_GUILD_2 }
    end
    for _, guildId in ipairs(guildIds) do
        controls[#controls + 1] = { type = "checkbox", name = U.GuildName(guildId), recap = false,
            tooltip = GetString(SI_FURYSGUILDTOOLSET_GET_ALERTS_FROM_THIS_GUILD_ITS),
            getFunc = function() return GT:IsAlertGuild(guildId) end,
            setFunc = function() self:ToggleGuild(guildId) end }
    end
    controls[#controls + 1] = GT.Theme.Guide.Know(SI_FURYSGUILDTOOLSET_SH2_2)
    return { title = SI_FURYSGUILDTOOLSET_PICK_YOUR_GUILDS, idea = SI_FURYSGUILDTOOLSET_SH2_IDEA, controls = controls }
end

-- The sliders are the same saved values as Guild rules > 2. Bank limits, under the same names. With no guild
-- ticked they show what a guild starts with.
function Setup:LimitSlider(field, name, tooltip, hint)
    local bank = GT:GetModule("bank")
    local function Off() return self:WalkGuild() == nil end
    local function Limits() return Off() and bank.defaults or bank:G(self:WalkGuild()) end
    return { type = "slider", name = GetString(name), min = 0, max = 200, step = 1, tooltip = GetString(tooltip), hint = hint,
        getFunc = function() return Limits()[field] end,
        setFunc = function(v) bank:G(self:WalkGuild())[field] = v end,
        disabled = Off }
end

function Setup:StepBank()
    return { title = SI_FURYSGUILDTOOLSET_SH3_TITLE, idea = SI_FURYSGUILDTOOLSET_SH3_IDEA, controls = {
        Switch("bank", SI_FURYSGUILDTOOLSET_SH3_1),
        Switch("log", SI_FURYSGUILDTOOLSET_SH3_2),
        Switch("hoppers", SI_FURYSGUILDTOOLSET_SH3_3),
        self:GuildPicker(),
        self:LimitSlider("warnAt", SI_FURYSGUILDTOOLSET_ITEMS_WARN_AT_0_NEVER, SI_FURYSGUILDTOOLSET_STACKS_A_MEMBER_TAKES_FROM_THE,
            SI_FURYSGUILDTOOLSET_SH3_5),
        self:LimitSlider("demoteAt", SI_FURYSGUILDTOOLSET_ITEMS_DEMOTE_AT_0_NEVER, SI_FURYSGUILDTOOLSET_STACKS_A_MEMBER_TAKES_IN_ONE,
            SI_FURYSGUILDTOOLSET_SH3_6),
        GT.Theme.Guide.Know(SI_FURYSGUILDTOOLSET_SH3_7),
        GT.Theme.Guide.Know(function()
            return string.format(GetString(SI_FURYSGUILDTOOLSET_SH3_9), GetString(SI_FURYSGUILDTOOLSET_N4_BANK_ACTIONS_AND_MAIL))
        end),
        self:TabButton(SI_FURYSGUILDTOOLSET_OPEN_BANK_TAB, "bank", SI_FURYSGUILDTOOLSET_SH3_8),
    } }
end

function Setup:StepMembers()
    return { title = SI_FURYSGUILDTOOLSET_SH4_TITLE, idea = SI_FURYSGUILDTOOLSET_SH4_IDEA, controls = {
        Switch("inactive", SI_FURYSGUILDTOOLSET_SH4_1),
        Switch("milestones", SI_FURYSGUILDTOOLSET_SH4_2),
        GT.Theme.Guide.Know(SI_FURYSGUILDTOOLSET_SH4_3),
        self:TabButton(SI_FURYSGUILDTOOLSET_OPEN_THE_MEMBERS_TAB, "members", SI_FURYSGUILDTOOLSET_SH4_4),
    } }
end

function Setup:StepGrow()
    return { title = SI_FURYSGUILDTOOLSET_SH5_TITLE, idea = SI_FURYSGUILDTOOLSET_SH5_IDEA, controls = {
        Switch("recruit", SI_FURYSGUILDTOOLSET_SH5_1),
        Switch("applog", SI_FURYSGUILDTOOLSET_SH5_2),
        Switch("events", SI_FURYSGUILDTOOLSET_SH5_3),
        Switch("raffle", SI_FURYSGUILDTOOLSET_SH5_4),
        { type = "button", name = SI_FURYSGUILDTOOLSET_REHEARSE_DRAW_SHOW, hint = SI_FURYSGUILDTOOLSET_SH5_5,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_PLAYS_THE_DRAW_SHOW_WITH_PRETEND),
          func = function()
              local raffle = Module("raffle")
              raffle:RehearseShow(raffle:Cur())
          end },
    } }
end

function Setup:StepExtras()
    return { title = SI_FURYSGUILDTOOLSET_SH6_TITLE, idea = SI_FURYSGUILDTOOLSET_SH6_IDEA, controls = {
        Switch("capacity", SI_FURYSGUILDTOOLSET_SH6_1),
        Switch("trader", SI_FURYSGUILDTOOLSET_SH6_2),
        Switch("restack", SI_FURYSGUILDTOOLSET_SH6_3),
        Switch("bankjunk", SI_FURYSGUILDTOOLSET_SH6_4),
        GT.Theme.Guide.Know(SI_FURYSGUILDTOOLSET_SH6_5),
    } }
end

-- How many ticked guilds, which features are on, and what waits for a reload.
function Setup:SummaryText()
    local guilds, total, names = 0, 0, {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) then guilds = guilds + 1 end
    end
    for _, feature in ipairs(FEATURES) do
        if not feature.always then
            total = total + 1
            if feature.get() == true then names[#names + 1] = feature.name end
        end
    end
    local on = #names
    local text
    if guilds == 0 and on == 0 then
        text = GetString(SI_FURYSGUILDTOOLSET_NOTHING_IS_ON_YET_SO_THE)
    elseif on == 0 then
        text = string.format(GetString(guilds == 1 and SI_FURYSGUILDTOOLSET_ALERTS_FROM_1_GUILD_BUT_NO_FEATURE
                or SI_FURYSGUILDTOOLSET_ALERTS_FROM_N_GUILDS_BUT_NO_FEATURE),
            guilds)
    else
        text = string.format(GetString(guilds == 1 and SI_FURYSGUILDTOOLSET_ALERTS_FROM_1_GUILD_FEATURES_ON
                or SI_FURYSGUILDTOOLSET_ALERTS_FROM_N_GUILDS_FEATURES_ON),
            guilds, on, total, table.concat(names, ", "))
        if guilds == 0 then text = text .. GetString(SI_FURYSGUILDTOOLSET_NO_GUILD_IS_TICKED_SO_THE) end
    end
    if self:NeedsReload() then
        text = text .. string.format(GetString(SI_FURYSGUILDTOOLSET_WAITING_FOR_A_RELOAD_NAMES), self:WaitingNames())
    end
    return text
end

function Setup:StepDone(steps)
    local G = GT.Theme.Guide
    local reload = self:LeaveButton(SI_FURYSGUILDTOOLSET_RELOAD_TO_APPLY, SI_FURYSGUILDTOOLSET_SH7_4, function() self:Reload() end)
    local Leave = reload.func
    function reload.func()
        self.askedKey = self:WaitingKey()   -- closing the guide would ask the same question
        Leave()
    end
    reload.disabled = function() return not self:NeedsReload() end
    return { title = SI_LIBFURY_W_YOURE_SET, idea = SI_LIBFURY_SH_GOOD_WORK, controls = {
        { type = "description", text = function() return self:SummaryText() end },
        G.Recap(steps),
        G.Heads(SI_FURYSGUILDTOOLSET_SH7_3),
        reload,
        G.Remember(SI_FURYSGUILDTOOLSET_SH7_5_1, SI_FURYSGUILDTOOLSET_SH7_5_2, SI_FURYSGUILDTOOLSET_SH7_5_3),
        self:LeaveButton(SI_FURYSGUILDTOOLSET_OPEN_THE_REPORT_WINDOW, SI_FURYSGUILDTOOLSET_SH7_6, function() GT.Report:Show() end),
        self:LeaveButton(SI_FURYSGUILDTOOLSET_OPEN_GUILD_RULES, SI_FURYSGUILDTOOLSET_SH7_7, function() GT.Settings:OpenRules() end),
        self:LeaveButton(SI_LIBFURY_W_OPEN_SETTINGS, SI_FURYSGUILDTOOLSET_SH7_8, function() GT.Settings:Open() end),
    } }
end

function Setup:ShowWalkthrough()
    if not self.walk then
        -- Step 2 is named in texts ("Tick a guild in step 2 first", "Click Back to step 2"): keep StepGuilds second.
        local steps = { self:StepWelcome(), self:StepGuilds(), self:StepBank(), self:StepMembers(), self:StepGrow(), self:StepExtras() }
        steps[#steps + 1] = self:StepDone(steps)
        self.walk = GT.Theme.SettingsWindow(nil, {
            title = GetString(SI_FURYSGUILDTOOLSET_FURY_S_GUILD_TOOLSET_START_HERE), version = GT.version,
            dots = true, video = VIDEO_URL, steps = steps,
            onDone = function()
                GT.sv.walkthroughPending = nil
                self:AskReload()
            end,
        })
    end
    GT.sv.walkthroughPending = nil
    self.walk:Show(1)
end
