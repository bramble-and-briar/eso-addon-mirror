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
        id = "members", name = "Members", always = true, tab = "members",
        text = "Everyone in your guilds: rank, time in guild, time at rank, last online and note. Search, sort and export.",
        tip = "Always on. Right-click a member there to whisper, mail, set their rank or kick them (every change asks first).",
        settings = function() GT.Settings:OpenRules() end,
    },
    {
        id = "bank", suggested = true, name = "Bank alerts", reload = true, perGuild = true, tab = "bank",
        text = "Lists members who take more from a guild bank in one day than your limits allow.",
        tip = "You decide what happens: warn, demote, kick or dismiss, each with your click. Stacks put back whole don't count.\nLimits and who to ignore are set for each guild on the Guild rules page.",
        get = function() return Module("bank").sv.enabled end,
        set = function(on) Module("bank").sv.enabled = on end,
        settings = function() GT.Settings:OpenRules() end,
    },
    {
        id = "log", suggested = true, name = "History log", reload = true, tab = "log",
        text = "Keeps a searchable record of bank items, bank gold and roster changes in your ticked guilds, with export.",
        tip = "Bank alerts and Bank hoppers use this log when you click Rescan, so it is worth turning on with them.\nHow long events are kept is in the settings.",
        get = function() return Module("log").sv.enabled end,
        set = function(on) Module("log").sv.enabled = on end,
        settings = function() GT.Settings:Open() end,
    },
    {
        id = "inactive", suggested = true, name = "Inactive members", perGuild = true, tab = "inactive",
        text = "Lists members who have been offline longer than the limit for their rank, so you can free up slots.",
        tip = "Turns inactivity alerts on or off for all your guilds at once. Limits start at 30 days for officers, 21 for members and 14 for recruits.\nTo turn it on for one guild only, or to change a guild's limits, use the Guild rules page.",
        get = InactiveOn,
        set = SetInactive,
        settings = function() GT.Settings:OpenRules() end,
    },
    {
        id = "hoppers", suggested = true, name = "Bank hoppers", reload = true, perGuild = true, tab = "watchlist",
        text = "Lists people who join a guild and leave again soon after, often to empty the bank, on the Bad Guys tab with your watchlist and your guilds' blacklists.",
        tip = "Right-click a hopper to blacklist them or add them to your watchlist.\nHow soon counts as a hop (48 hours to start) is set for each guild on the Guild rules page.",
        get = function() return Module("hoppers").sv.enabled end,
        set = SetHoppers,
        settings = function() GT.Settings:OpenRules() end,
    },
    {
        id = "capacity", suggested = true, name = "Bank space", perGuild = true, tab = "bank",
        text = "Alerts you when a guild bank is nearly full.",
        tip = "The game only lets an addon count a guild bank while it is open, so open each guild bank once to get its first count.\nHow full counts as nearly full (90% to start) is set for each guild on the Guild rules page.",
        get = function() return Module("capacity").sv.enabled end,
        set = function(on) Module("capacity").sv.enabled = on; Module("capacity"):Listen() end,
        settings = function() GT.Settings:OpenRules() end,
    },
    {
        id = "trader", name = "Trader and sales", reload = true, tab = "trader",
        text = "Weekly totals: what the guild trader cost, every bid, sales tax earned, and what each member sold, gave or took.",
        tip = "Fills the Trader tab from the guild history LibHistoire has saved.",
        get = function() return Module("trader").sv.enabled end,
        set = function(on) Module("trader").sv.enabled = on end,
        settings = function() GT.Settings:Open() end,
    },
    {
        id = "recruit", name = "Recruiting", tab = "recruit",
        text = "Zone ads with cooldowns and a tour from zone to zone. The ad waits in your chat box for your Enter.",
        tip = "This switch is for Auto recruit: zone ads and the zone tour. Welcome messages, welcome mails and whisper leads are turned on separately on the Recruiting settings page.",
        get = function() return Module("recruit").sv.enabled end,
        set = SetRecruit,
        settings = function() OpenPanel(Module("recruit").panel) end,
    },
    {
        id = "events", name = "Events", tab = "events",
        text = "Paste a Discord sign-up sheet and see who is in your group, who is missing and which slots are open.",
        tip = "Works with sesh posts or any guild's own sign-up sheet. From the tab you can invite everyone online, advertise open slots and list the group in Group Finder.",
        get = function() return Module("events").sv.enabled end,
        set = function(on) Module("events"):SetEnabled(on) end,
        settings = function() OpenPanel(Module("events").panel) end,
    },
    {
        id = "raffle", name = "Raffle", reload = true, tab = "raffle",
        text = "Runs a guild raffle: tickets bought with gold put in a guild bank or mailed to you, and a winners draw.",
        tip = "The prize, ticket price and sale times are on the Raffle settings page.",
        get = function() return Module("raffle").sv.enabled end,
        set = function(on) Module("raffle").sv.enabled = on end,
        settings = function() OpenPanel(Module("raffle").panel) end,
    },
    {
        id = "milestones", suggested = true, name = "Member anniversaries", reload = true, perGuild = true, tab = "members",
        text = "When a member reaches 30, 90 or 365 days in the guild, a congratulation waits in guild chat for your Enter.",
        tip = "Uses the join dates from roster history (Time in guild on the Members tab). The milestones and the message are in the settings under Member anniversaries.",
        get = function() return Module("milestones").sv.enabled end,
        set = function(on) Module("milestones").sv.enabled = on end,
        settings = function() GT.Settings:Open() end,
    },
    {
        id = "bankjunk", name = "Guild bank junk",
        text = "Right-click a guild bank item to mark it as junk; a button at the guild bank takes every marked stack out and deconstructs, sells or destroys it.",
        tip = "Deconstructable items wait for your next crafting station, items a merchant buys are marked as junk in your bag, the rest is destroyed. Each stack taken out shows in guild history as a withdrawal by you.",
        get = function() return Module("bankjunk").sv.enabled end,
        set = function(on) Module("bankjunk").sv.enabled = on; Module("bankjunk"):Listen() end,
        settings = function() GT.Settings:Open() end,
    },
    {
        id = "restack", name = "Guild bank restack",
        text = "A Restack button at the guild bank puts part stacks of the same item back together, to free bank slots.",
        tip = "Each move shows in guild history as a withdrawal and a deposit by you; Bank alerts count a stack put back whole as returned. Items you carry stay yours.",
        get = function() return Module("restack").sv.enabled end,
        set = function(on) Module("restack").sv.enabled = on; Module("restack"):Listen() end,
        settings = function() GT.Settings:Open() end,
    },
    {
        id = "crier", name = "Guild Crier", always = true, tab = "crier",
        text = "Your saved guild, zone and whisper messages (click one to load it into chat; you press Enter), and the weekly guild mail.",
        tip = "Always on. Open it from the Communications tab, with /fcrier or with a keybind.",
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
local PAGE_NAMES = { rules = "Guild rules", recruit = "Recruiting", events = "Events", raffle = "Raffle", crier = "Guild Crier" }
local RULES_TABS = { members = true, inactive = true, bank = true, watchlist = true, capacity = true }

function Setup:SettingsPageForTab(tabId)
    local feature = FeatureForTab(tabId)
    if not feature then return "the main settings page" end
    local page = RULES_TABS[feature.tab] and PAGE_NAMES.rules or PAGE_NAMES[feature.tab]
    if page then return "the " .. page .. " settings page" end
    return "the main settings page"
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
    GT.Actions.Confirm("Reload to apply", "Reload the UI now (a few seconds) so what you changed starts? Your choices are already saved.",
        function() ReloadUI("ingame") end)
end

-- 1.34.82: closing Guild Toolset settings (or the walkthrough) with a change that only starts
-- after a reload asks once to reload. Cancel waits; it asks again only when something else changes.
function Setup:AskReload()
    if not self:NeedsReload() then return end
    local key = self:WaitingKey()
    if key == self.askedKey then return end
    self.askedKey = key
    GT.Actions.Confirm("Reload to apply",
        "These start or stop after a reload: " .. self:WaitingNames() .. ".\nReload the UI now (a few seconds)? Your choices are already saved. Cancel to reload later.",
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
local NOTE_FIRST = "This guide shows you every part of Guild Toolset, one step at a time. Back, Next and Skip are at the bottom. Every switch here is the real one: what you set here is set."
local NOTE_MIDDLE = "Rest your mouse on a switch to see what it does. Some only start after a reload: the last step has a Reload button for that."
local NOTE_GUILD = "These are only the basics. Each guild's full rules are on the Guild rules settings page; the next step shows what is there."
local NOTE_LAST = "You can open this guide again at any time with Start here in the report window's title bar, or by typing /fgt start."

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
            if f.perGuild then tip = tip .. "\nOnly in the guilds you ticked in step 2." end
            if f.reload then tip = tip .. "\nStarts or stops after a reload." end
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
        "Welcome, officer. This addon helps you run your guilds: it watches the bank and the roster, keeps your trader weeks, and helps you recruit, run events and raffles.",
        "Everything starts turned off. You pick what you want, one step at a time.",
        "Some switches say (suggested). Those make a good first setup for an officer. But nothing turns on unless you click it.",
        "Nothing ever happens to a member without your click. Chat text waits in your chat box until you press Enter.",
        "You work in the report window. Type /fgt to open it. Want a key for it? Press Esc, click Controls, then click Fury's Addons.",
    })
    controls[#controls + 1] = { type = "button", name = "Open the report window", width = "half",
        tooltip = "Opens the report window (/fgt) so you can look at it while you read.",
        func = function() GT.Report:Show() end }
    return { title = "Welcome to Fury's Guild Toolset", note = NOTE_FIRST, controls = controls }
end

function Setup:StepGuilds()
    local controls = {}
    local guildIds = U.GetGuildIds()
    if #guildIds == 0 then
        controls[1] = { type = "description", text = "You aren't in a guild on this account. Join one, then click Start here again." }
    end
    for _, guildId in ipairs(guildIds) do
        local gid = guildId
        controls[#controls + 1] = { type = "checkbox", name = U.GuildName(gid),
            tooltip = "Get alerts from this guild. Its history is read only while this is on.",
            getFunc = function() return GT:IsAlertGuild(gid) end,
            setFunc = function() self:ToggleGuild(gid) end }
    end
    controls[#controls + 1] = { type = "description", text = "Bank alerts, bank hoppers, inactive members and bank space only look at the guilds you tick here. The addon reads no history from the others, so it stays light." }
    return { title = "Pick your guilds",
        intro = "Tick the guilds you look after.",
        controls = controls }
end

function Setup:StepBank()
    local controls = {}
    Feature(controls, "bank")
    controls[#controls + 1] = { type = "description", text = "You decide what happens: warn, demote, kick or dismiss, each with your click. A stack put back whole doesn't count." }
    Feature(controls, "log")
    Feature(controls, "capacity")
    Feature(controls, "bankjunk")
    Feature(controls, "restack")
    return { title = "Watch the guild bank", note = NOTE_MIDDLE,
        intro = "Five switches for the guild bank. Bank alerts and the History log work best together.",
        controls = controls }
end

function Setup:StepPeople()
    local controls = {}
    Feature(controls, "inactive")
    Feature(controls, "hoppers")
    Feature(controls, "milestones")
    controls[#controls + 1] = { type = "description", text = "The Members tab is always on: your whole roster with rank, time in guild, last online and notes." }
    return { title = "Watch your members", note = NOTE_MIDDLE,
        intro = "Three switches for the people in your guilds.",
        controls = controls }
end

function Setup:StepTrader()
    local controls = {}
    Feature(controls, "trader")
    for _, control in ipairs(Lines({
        "Then open the Trader tab and use View to pick a list: your weeks, each trader's cost, top sellers, top items and more.",
        "Trader bidding (View: Bids): make your own list of traders and amounts. The addon checks that your bids went in as planned. Next trader takes you to the next one you still have to bid on.",
        "Member sales: what each member sold this week. Right-click a seller to thank them.",
    })) do controls[#controls + 1] = control end
    return { title = "Your guild trader", note = NOTE_MIDDLE,
        intro = "Weekly numbers for your guild trader and guild store.",
        controls = controls }
end

function Setup:StepCommunity()
    local controls = {}
    Feature(controls, "recruit")
    controls[#controls + 1] = { type = "description", text = "Welcome messages, welcome mails and the Applications list are on the Recruit tab and its settings page." }
    Feature(controls, "events")
    Feature(controls, "raffle")
    return { title = "Recruit, events and raffles", note = NOTE_MIDDLE,
        intro = "Three switches for growing your guild and keeping it busy.",
        controls = controls }
end

function Setup:StepAlwaysOn()
    return { title = "Always on: Guild tab and Communications",
        intro = "Two tabs need no switch. They work right away.",
        controls = Lines({
            "Guild tab: your message of the day and About us, your guild finder listing, and your ranks with every permission. Edit them right there. Every change asks first.",
            "Communications tab: the Guild Crier (your saved guild, zone and whisper messages: click one and it waits in chat for your Enter) and Guild mail (see every guild mail that is out, write a new one, or send the week's events).",
            "You can only change what your guild rank allows, the same as in the game.",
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
            if Off() then return "Tick a guild in step 2 first (Back)." end
            return "Pick the guild to set up. The others start the same way; set each one on the Guild rules page."
          end },
        { type = "dropdown", name = "Guild",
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
        { type = "header", name = "Inactive members" },
        { type = "checkbox", name = "Inactivity alerts", suggested = true, tooltip = "Lists members offline longer than the limit for their rank.",
          getFunc = function() return not Off() and M().inactiveEnabled == true end,
          setFunc = function(v) M().inactiveEnabled = v Refresh() end, disabled = Off },
        { type = "slider", name = "Officers: offline after (days)", min = 1, max = 180, step = 1,
          getFunc = function() return Off() and 30 or M().officerDays end,
          setFunc = function(v) M().officerDays = v Refresh() end, disabled = InactiveOff },
        { type = "slider", name = "Members: offline after (days)", min = 1, max = 180, step = 1,
          getFunc = function() return Off() and 21 or M().memberDays end,
          setFunc = function(v) M().memberDays = v Refresh() end, disabled = InactiveOff },
        { type = "slider", name = "Recruits: offline after (days)", min = 1, max = 180, step = 1,
          getFunc = function() return Off() and 14 or M().recruitDays end,
          setFunc = function(v) M().recruitDays = v Refresh() end, disabled = InactiveOff },
        { type = "header", name = "Bank alerts: stacks taken in one day" },
        { type = "slider", name = "Warn at (0 = never)", min = 0, max = 200, step = 1,
          tooltip = "Stacks a member takes from the guild bank in one day before you get a warning. Bank alerts must be on (step 3).",
          getFunc = function() return Off() and 0 or B().warnAt end,
          setFunc = function(v) B().warnAt = v end, disabled = Off },
        { type = "slider", name = "Demote at (0 = never)", min = 0, max = 200, step = 1,
          tooltip = "Stacks a member takes in one day before they are flagged for a demotion. Nothing happens without your click.",
          getFunc = function() return Off() and 0 or B().demoteAt end,
          setFunc = function(v) B().demoteAt = v end, disabled = Off },
    }
    return { title = "Set up one guild", note = NOTE_GUILD, controls = controls }
end

-- 1.34.84 (Albert: "a lot more about the per guild settings pages"): what is on the Guild
-- rules page, part by part, in the order the page shows them.
function Setup:StepRules()
    local parts = {
        { "Bank limits", "How many stacks, or how much gold, a member may take in a day before a warning, a demotion flag or a kick flag." },
        { "Bank: who to ignore", "Ranks and people the bank alerts never flag, such as officers and your bank alts." },
        { "Bank: actions and mail", "What Warn and Demote do, the texts they send, and auto-demote. Auto-demote is the only thing the toolset ever does by itself, and only if you turn it on." },
        { "Bank space", "How full counts as nearly full." },
        { "Bank hoppers and watchlist", "How soon after joining a leave counts as a hop." },
        { "Inactive members", "Days offline for each rank, and which ranks are not checked." },
        { "Contact texts and mails", "The whisper and mail texts for this guild, and the mail sent when you kick or blacklist." },
    }
    local controls = {}
    for _, part in ipairs(parts) do
        controls[#controls + 1] = { type = "description", title = part[1], text = part[2] }
    end
    controls[#controls + 1] = { type = "description", text = "Set one guild the way you like it, then use Copy rules from in the next guild's box. After changing bank limits, click Rescan alerts on that page." }
    controls[#controls + 1] = { type = "button", name = "Open Guild rules", width = "half",
        tooltip = "Opens the Guild rules settings page. Each guild you ticked has its own box there (a guild ticked just now gets its box after a reload).",
        func = function() GT.Settings:OpenRules() end }
    return { title = "Each guild has its own rules",
        intro = "What you just set is a small part of one guild's rules. Every guild you ticked has its own full set on the Guild rules settings page, so a strict trading guild and a relaxed social guild can run side by side. Here is what is on that page for each guild.",
        controls = controls }
end

function Setup:StepLibHistoire()
    local lines = {
        "1. Open the Guild window (G), then History. LibHistoire's window opens beside it.",
        "2. Click a guild, then the gear at the right end of a category's row, then Request Mode.",
        "3. In the guilds you look after: Roster, Bank Items, Bank Gold and Trader on Automatic.",
        "4. Unlocks, Customization and Alliance War: Force off.",
        "5. Guilds you don't look after: Force off, unless another addon of yours needs them.",
        "6. LibHistoire keeps these choices for each account: do it once on every account you play.",
    }
    local controls = {}
    for _, line in ipairs(lines) do controls[#controls + 1] = { type = "description", text = line } end
    return { title = "Set up LibHistoire (recommended)",
        intro = "LibHistoire fetches the guild history the toolset reads. It keeps up faster when it only fetches what you use. This part happens in LibHistoire's own window, so there are no switches here.",
        controls = controls }
end

-- 1.34.84: how to use the addon once it is set up.
function Setup:StepUse()
    return { title = "How to use the report window", intro = "The report window is where you work. Type /fgt to open it.",
        controls = Lines({
            "1. Each tab is one feature. A tab that isn't turned on has a dim name, and a Set up button inside.",
            "2. Right-click any row to see what you can do with that member: whisper, mail, set rank, kick. Every change asks first.",
            "3. Rest your mouse on any button, tab or row for a short tip.",
            "4. Export / copy on each tab copies the list, ready to paste into Excel, Google Sheets or Discord.",
            "5. The gear at the top right opens the settings of the tab you are on.",
            "6. Alerts come to you in chat and on screen while you play.",
            "7. A guild acting differently from the others? Its rules are different. Open Guild rules, then that guild's box.",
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
                text = "Nothing is on yet, so the toolset won't alert you about anything. The Members tab and the Guild Crier still work. Click Back to pick guilds and features, or come back later with Start here."
            elseif on == 0 then
                text = string.format("Alerts from %d %s, but no feature is on yet, so there is nothing to alert you about. Click Back to pick some.", guilds, guilds == 1 and "guild" or "guilds")
            else
                text = string.format("Alerts from %d %s. %d of %d features on: %s.", guilds, guilds == 1 and "guild" or "guilds", on, total, table.concat(names, ", "))
                if guilds == 0 then text = text .. "\n|cFFC857No guild is ticked, so the bank, hopper, inactivity and bank space alerts have nowhere to look. Click Back to step 2.|r" end
            end
            if self:NeedsReload() then
                return text .. "\n|cFFC857Waiting for a reload: " .. self:WaitingNames() .. ".|r"
            end
            return text .. "\nNothing is waiting for a reload."
          end },
        { type = "button", name = "Reload to apply", width = "half",
          tooltip = "Reloads the interface (a few seconds) so what you changed starts, after a pop-up that lets you cancel.",
          func = function() self:Reload() end, disabled = function() return not self:NeedsReload() end },
        { type = "button", name = "Open the report window", width = "half",
          tooltip = "Opens the report window (/fgt), where you work: one tab per feature.",
          func = function() GT.Report:Show() end },
        { type = "button", name = "Open settings", width = "half",
          tooltip = "Opens Guild Toolset settings, where every feature has its own box with all its details.",
          func = function() GT.Settings:Open() end },
        { type = "button", name = "Guild rules", width = "half",
          tooltip = "Opens the Guild rules settings page: each guild's own box with its bank limits, who to ignore, inactivity limits, mail texts and more.",
          func = function() GT.Settings:OpenRules() end },
        { type = "button", name = "Video tutorial", width = "half",
          tooltip = "Opens the video tutorial in your web browser. The game asks first.",
          func = function() RequestOpenUnsafeURL(VIDEO_URL) end },
        { type = "description", text = "Type /fgt help to see every chat command." },
    }
    return { title = "You're set", note = NOTE_LAST, controls = controls }
end

function Setup:ShowWalkthrough()
    if not self.walk then
        self.walk = GT.Theme.SettingsWindow(nil, {
            title = "Fury's Guild Toolset: Start here", version = GT.version,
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
