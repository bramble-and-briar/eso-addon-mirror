local GT = FurysGuildToolset
local U = GT.Util
local Settings = { lists = {}, notes = {}, ruleLists = {} }
GT.Settings = Settings

-- Big sections have settings pages of their own ("Fury's Guild Toolset - <title>"), like the Crier, so
-- the main page stays short. The main page keeps a small section with a button that opens each one.
function Settings:AddPage(id, title, controls, withDefaults)
    local LAM = LibAddonMenu2
    local name = "FurysGuildToolset_" .. id .. "Panel"
    local panel = LAM:RegisterAddonPanel(name, {
        type = "panel",
        name = "Fury's Guild Toolset - " .. title,
        displayName = "|c" .. GT.Theme.HEX.VIOLET .. "Fury's Guild Toolset: " .. title .. "|r",
        author = "Furyous",
        version = GT.version,
        website = GT.website,
        registerForRefresh = true,
        registerForDefaults = withDefaults,
    })
    -- The page's "Chat lines" box (Chat messages levels, LibFury)
    local chatFeature = ({ Events = "events", Raffle = "raffle", Recruit = "recruit" })[id]
    if chatFeature then
        controls[#controls + 1] = { type = "header", name = GetString(SI_LIBFURY_CHAT_LINES),
            tip = GetString(SI_FURYSGUILDTOOLSET_WHICH_OF_THIS_PAGE_S_CHAT) }
        controls[#controls + 1] = GT.Theme.ChatLines(chatFeature)
    end
    LAM:RegisterOptionControls(name, self:WithDoor(id, title, self:Boxes(controls)))   -- in boxes, the big button first
    GT.Theme.StylePanel(panel)   -- glyph and Prose Antique title
    return panel
end

-- Every feature sits in its own box that opens and closes (a LibAddonMenu submenu, closed at first),
-- the same look as every Fury addon.
function Settings:Boxes(options, keepOrder)
    return GT.Theme.Boxes(options, keepOrder)
end

-- A page's list for LibAddonMenu: the big button that opens the settings window, then its boxes. The boxes are
-- kept by the page's id, because the settings window shows the same ones (SettingsKinds.lua).
function Settings:WithDoor(id, title, boxed)
    self.lists[id] = boxed
    local out = { GT.Theme.DoorOption(function() self:ShowWindow(title) end, id) }
    for _, option in ipairs(boxed) do out[#out + 1] = option end
    return out
end

-- A section on the main page that points to a page of its own. State (optional) tells whether the
-- feature is on, so its box says "on" or "off".
function Settings:AddPointer(options, title, text, open, state)
    options[#options + 1] = { type = "submenu", name = title, state = state,
      tooltip = string.format(GetString(SI_FURYSGUILDTOOLSET_CLICK_TO_SHOW_OR_HIDE_THE_BOX), title), controls = {
        { type = "description", text = text },
        { type = "button", name = string.format(GetString(SI_FURYSGUILDTOOLSET_OPEN_SECTION_SETTINGS), title), width = "half",
          tooltip = string.format(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_SECTION_SETTINGS_PAGE), title), func = open },
    } }
end

-- An "Open Guild rules settings" button for main-page sections whose settings for each guild are on
-- the Guild rules page.
function Settings:RulesButton(tip)
    return { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_OPEN_GUILD_RULES_SETTINGS), width = "half", tooltip = tip,
        func = function() self:OpenRules() end }
end

-- One checkbox per guild for the global "Guilds to get alerts from" setting.
function Settings:AppendAlertGuildToggles(controls)
    controls[#controls + 1] = { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_GUILDS_TO_GET_ALERTS_FROM),
        tip = GetString(SI_FURYSGUILDTOOLSET_WHICH_OF_YOUR_GUILDS_THE_ALERTS) }
    controls[#controls + 1] = { type = "description",
        text = GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS_HOPPER_ALERTS_WATCHLIST_ALERTS) }
    for _, guildId in ipairs(U.GetGuildIds()) do
        local gid = guildId
        controls[#controls + 1] = {
            type = "checkbox",
            name = U.GuildName(gid),
            getFunc = function() return GT:IsAlertGuild(gid) end,
            setFunc = function(v)
                GT:SetAlertGuild(gid, v)
                GT.Report:RefreshIfShown()
            end,
            tooltip = GetString(SI_FURYSGUILDTOOLSET_TICKING_OR_UNTICKING_A_GUILD_ADDS),
            requiresReload = true,
            default = not GT.sv.alertGuildsOptIn,
        }
    end
end

-- Per-guild modules, in the order their settings appear in a guild's Rules section.
local GUILD_SETTINGS_ORDER = { "bank", "log", "capacity", "hoppers", "members", "milestones" }

-- The same numbered parts (ten) in every guild's box, each starting with one plain line on what it is
-- for. A part whose feature is switched off says so and names the switch. The parts are headings
-- inside the guild's box (LibAddonMenu can't put a box inside a box).
local RULE_PARTS = {
    ["Bank limits"] = { name = GetString(SI_FURYSGUILDTOOLSET_N2_BANK_LIMITS), off = "bank",
        box = GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS),
        text = GetString(SI_FURYSGUILDTOOLSET_HOW_MUCH_A_MEMBER_MAY_TAKE) },
    ["Bank: who to ignore"] = { name = GetString(SI_FURYSGUILDTOOLSET_N3_BANK_WHO_TO_IGNORE), off = "bank",
        box = GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS),
        text = GetString(SI_FURYSGUILDTOOLSET_RANKS_AND_PEOPLE_THE_BANK_ALERTS) },
    ["Bank: actions and mail"] = { name = GetString(SI_FURYSGUILDTOOLSET_N4_BANK_ACTIONS_AND_MAIL), off = "bank",
        box = GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS),
        text = GetString(SI_FURYSGUILDTOOLSET_WHAT_WARN_AND_DEMOTE_DO_THE_2) },
    ["Bank: put back"] = { name = GetString(SI_FURYSGUILDTOOLSET_N5_BANK_PUT_BACK), off = "log",
        box = GetString(SI_FURYSGUILDTOOLSET_HISTORY_LOG_AND_EXPORT),
        text = GetString(SI_FURYSGUILDTOOLSET_HOW_LONG_A_MEMBER_HAS_TO) },
    ["Bank space"] = { name = GetString(SI_FURYSGUILDTOOLSET_N6_BANK_SPACE), off = "capacity",
        box = GetString(SI_FURYSGUILDTOOLSET_BANK_SPACE),
        text = GetString(SI_FURYSGUILDTOOLSET_HOW_FULL_THIS_GUILD_S_BANK) },
    ["Bank hoppers and watchlist"] = { name = GetString(SI_FURYSGUILDTOOLSET_N7_BANK_HOPPERS_AND_WATCHLIST), off = "hoppers",
        box = GetString(SI_FURYSGUILDTOOLSET_BANK_HOPPERS_AND_WATCHLIST),
        text = GetString(SI_FURYSGUILDTOOLSET_HOW_SOON_AFTER_JOINING_A_LEAVE_2) },
    ["Inactive members"] = { name = GetString(SI_FURYSGUILDTOOLSET_N8_INACTIVE_MEMBERS),
        text = GetString(SI_FURYSGUILDTOOLSET_DAYS_OFFLINE_BEFORE_A_MEMBER_IS) },
    ["Contact texts"] = { name = GetString(SI_FURYSGUILDTOOLSET_N9_CONTACT_TEXTS_AND_MAILS),
        text = GetString(SI_FURYSGUILDTOOLSET_THE_WHISPER_AND_MAIL_TEXTS_FOR) },
    ["Member anniversaries"] = { name = GetString(SI_FURYSGUILDTOOLSET_N10_MEMBER_ANNIVERSARIES), off = "milestones",
        box = GetString(SI_FURYSGUILDTOOLSET_MEMBER_ANNIVERSARIES),
        text = GetString(SI_FURYSGUILDTOOLSET_WHICH_DAYS_IN_THE_GUILD_THIS) },
}

local function PartText(part)
    if not part.off then return part.text end
    return function()
        local module = GT:GetModule(part.off)
        if module.sv.enabled then return part.text end
        return part.text .. string.format(GetString(SI_FURYSGUILDTOOLSET_OFF_RIGHT_NOW_THIS_DOES_NOTHING_UNTIL), part.box)
    end
end

-- Numbers the headings the modules added and puts each part's line under its heading.
local function NumberParts(controls)
    local out = {}
    for _, control in ipairs(controls) do
        local part = control.type == "header" and RULE_PARTS[control.name]
        if part then
            out[#out + 1] = { type = "header", name = part.name, furyPart = true }
            out[#out + 1] = { type = "description", text = PartText(part) }
        else
            out[#out + 1] = control
        end
    end
    return out
end

-- One "Rules for <guild>" submenu for each guild you get alerts from. Guilds with alerts
-- off get none, since nothing in them uses these settings.
function Settings:AppendGuildRules(options)
    local monitored = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) then monitored[#monitored + 1] = guildId end
    end
    options[#options + 1] = { type = "description",
        text = GetString(SI_FURYSGUILDTOOLSET_EVERY_GUILD_YOU_TICKED_HAS_ITS) }
    options[#options + 1] = { type = "button", name = GetString(SI_LIBFURY_START_HERE), width = "half",
        tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_SHORT_GUIDE_THAT_GETS),
        func = function() GT:GetModule("setup"):ShowWalkthrough() end }
    options[#options + 1] = { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_OPEN_THE_REPORT_WINDOW), width = "half",
        tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_REPORT_WINDOW_FGT), func = function() GT.Report:Show() end }
    options[#options + 1] = { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_RESCAN_ALERTS), width = "half",
        tooltip = GetString(SI_FURYSGUILDTOOLSET_REBUILDS_BANK_ALERTS_AND_THE_HOPPER),
        func = function() GT:Rescan() end }
    if #monitored == 0 then
        options[#options + 1] = { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_NO_GUILD_IS_TICKED_YET_TICK) }
        return
    end
    for _, guildId in ipairs(monitored) do
        local gid = guildId
        local controls = {}
        local others, otherIds = {}, {}
        for _, otherId in ipairs(monitored) do
            if otherId ~= gid then
                others[#others + 1] = U.GuildName(otherId)
                otherIds[#otherIds + 1] = otherId
            end
        end
        controls[#controls + 1] = { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_N1_COPY_RULES_FROM_ANOTHER_GUILD),
            furyPart = true }
        if #others > 0 then
            controls[#controls + 1] = { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_SET_ONE_GUILD_THE_WAY_YOU_2) }
            local copyFrom = otherIds[1]
            controls[#controls + 1] = { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_COPY_RULES_FROM), choices = others,
                choicesValues = otherIds,
                tooltip = GetString(SI_FURYSGUILDTOOLSET_PICK_A_GUILD_THEN_CLICK_COPY),
                getFunc = function() return copyFrom end, setFunc = function(v) copyFrom = v end, width = "half" }
            controls[#controls + 1] = { type = "button", name = GetString(SI_LIBFURY_W_COPY), width = "half", isDangerous = true,
                tooltip = GetString(SI_FURYSGUILDTOOLSET_COPIES_EVERY_SETTING_IN_THIS_BOX),
                warning = GetString(SI_FURYSGUILDTOOLSET_REPLACES_THIS_GUILD_S_SETTINGS_WITH),
                func = function()
                    local from = copyFrom
                    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_COPY_RULES),
                        string.format(GetString(SI_FURYSGUILDTOOLSET_REPLACE_THE_RULES_OF_WITH_THE), U.GuildName(gid), U.GuildName(from)),
                        function()
                            GT:CopyGuildSettings(from, gid)
                            CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", self.rulesPanel)
                            GT.Report:RefreshIfShown()
                            U.Print(GetString(SI_FURYSGUILDTOOLSET_COPIED_THE_RULES_FROM_TO), U.GuildName(from), U.GuildName(gid))
                        end)
                end }
        else
            controls[#controls + 1] = { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_YOU_GET_ALERTS_FROM_ONE_GUILD) }
        end
        for _, id in ipairs(GUILD_SETTINGS_ORDER) do
            local module = GT:GetModule(id)
            module:BuildGuildSettings(controls, gid)
        end
        local numbered = NumberParts(controls)
        self.ruleLists[#self.ruleLists + 1] = { id = gid, controls = numbered }
        options[#options + 1] = { type = "submenu", name = string.format(GetString(SI_FURYSGUILDTOOLSET_RULES_FOR_GUILD), U.GuildName(gid)),
            controls = numbered,
            tooltip = string.format(GetString(SI_FURYSGUILDTOOLSET_CLICK_TO_SHOW_OR_HIDE_THE_RULES_FOR), U.GuildName(gid)) }
    end
end

-- The main page in four groups in place of one A to Z run of 14 boxes. The first group is numbered,
-- because you do it in that order; the others are A to Z. A box no group names (a new module) lands in
-- "More", so nothing can go missing.
local MAIN_GROUPS = {
    { name = GetString(SI_FURYSGUILDTOOLSET_SET_UP_FIRST), numbered = true,
        boxes = { GetString(SI_FURYSGUILDTOOLSET_GUILDS_TO_GET_ALERTS_FROM), GetString(SI_FURYSGUILDTOOLSET_FIRST_SCAN_AND_RESCAN),
            GetString(SI_LIBFURY_CHAT_MESSAGES), GetString(SI_FURYSGUILDTOOLSET_ONSCREEN_BOX) } },
    { name = GetString(SI_LIBFURY_W_BANK),
        boxes = { GetString(SI_FURYSGUILDTOOLSET_AUTOMATIC_ACTIONS), GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS),
            GetString(SI_FURYSGUILDTOOLSET_BANK_HOPPERS_AND_WATCHLIST), GetString(SI_FURYSGUILDTOOLSET_BANK_SPACE),
            GetString(SI_FURYSGUILDTOOLSET_GUILD_BANK_JUNK), GetString(SI_FURYSGUILDTOOLSET_GUILD_BANK_RESTACK),
            GetString(SI_FURYSGUILDTOOLSET_HISTORY_LOG_AND_EXPORT) } },
    { name = GetString(SI_FURYSGUILDTOOLSET_MEMBERS_AND_TRADER),
        boxes = { GetString(SI_FURYSGUILDTOOLSET_MEMBER_ANNIVERSARIES), GetString(SI_FURYSGUILDTOOLSET_MEMBERS_AND_INACTIVITY),
            GetString(SI_FURYSGUILDTOOLSET_TRADER_AND_SALES), GetString(SI_FURYSGUILDTOOLSET_TRADER_BIDDING) } },
    { name = GetString(SI_FURYSGUILDTOOLSET_PAGES_OF_THEIR_OWN),
        boxes = { GetString(SI_FURYSGUILDTOOLSET_EVENTS_2), GetString(SI_FURYSGUILDTOOLSET_GUILD_RULES),
            GetString(SI_FURYSGUILDTOOLSET_RAFFLE_2), GetString(SI_FURYSGUILDTOOLSET_RECRUITING),
            GetString(SI_FURYSGUILDTOOLSET_SAVED_MESSAGES) } },
}

Settings.MAIN_GROUPS = MAIN_GROUPS

function Settings:Group(top, boxed)
    local byName, used, out = {}, {}, {}
    for _, option in ipairs(top) do out[#out + 1] = option end
    for _, option in ipairs(boxed) do
        if option.type == "submenu" and type(option.furyPlain) == "string" then
            byName[option.furyPlain] = option
        end
    end
    for _, group in ipairs(MAIN_GROUPS) do
        out[#out + 1] = { type = "header", name = group.name }
        for index, name in ipairs(group.boxes) do
            local box = byName[name]
            if box and group.numbered then box.name = index .. ". " .. name end
            if box then
                used[box] = true
                out[#out + 1] = box
            end
        end
    end
    local more = false
    for _, option in ipairs(boxed) do
        if not used[option] then
            if not more then
                more = true
                out[#out + 1] = { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_MORE_2) }
            end
            out[#out + 1] = option
        end
    end
    return out
end

-- One switch for every notice that can pop up on screen by itself (LibFury's alert stack). Unticked =
-- that notice only goes to chat. Saved as GT.sv.notesOff[kind]; the kinds are the ones U.Alert and
-- U.OnScreen get. A to Z.
function Settings:AppendNotes(options)
    local kinds = {
        { "auto", GetString(SI_FURYSGUILDTOOLSET_AUTOMATIC_ACTIONS) },
        { "bank", GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS) },
        { "watch", GetString(SI_FURYSGUILDTOOLSET_BANK_HOPPERS_AND_WATCHLIST) },
        { "space", GetString(SI_FURYSGUILDTOOLSET_BANK_SPACE) },
        { "crier", GetString(SI_FURYSGUILDTOOLSET_ONSCREEN_CRIER) },
        { "inactive", GetString(SI_FURYSGUILDTOOLSET_ONSCREEN_INACTIVE) },
        { "raffle", GetString(SI_FURYSGUILDTOOLSET_RAFFLE_2) },
        { "returned", GetString(SI_FURYSGUILDTOOLSET_ONSCREEN_RETURNED) },
        { "bids", GetString(SI_FURYSGUILDTOOLSET_ONSCREEN_BIDS) },
    }
    table.sort(kinds, function(a, b) return a[2] < b[2] end)
    options[#options + 1] = { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_ONSCREEN_BOX),
        tip = GetString(SI_FURYSGUILDTOOLSET_ONSCREEN_DESC) }
    options[#options + 1] = { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_ONSCREEN_DESC) }
    for _, entry in ipairs(kinds) do
        local kind = entry[1]
        local get, set
        if kind == "inactive" then
            -- the same switch as Members and inactivity > On screen
            local members = GT.modules.members
            get = function() return members.sv.alertOnScreen ~= false end
            set = function(value) members.sv.alertOnScreen = value end
        else
            get = function() return U.OnScreen(kind) end
            set = function(value)
                if GT.sv.notesOff == nil then GT.sv.notesOff = {} end
                GT.sv.notesOff[kind] = (not value) or nil
            end
        end
        self.notes[kind] = { type = "checkbox", name = entry[2], getFunc = get, setFunc = set, default = true,
            tooltip = GetString(SI_FURYSGUILDTOOLSET_ONSCREEN_DESC) }
        options[#options + 1] = self.notes[kind]
    end
end

function Settings:Build()
    local LAM = LibAddonMenu2
    local panelData = {
        type = "panel",
        name = "Fury's Guild Toolset",
        displayName = "|c" .. GT.Theme.HEX.VIOLET .. "Fury's Guild Toolset|r",
        author = "Furyous",
        version = GT.version,
        website = GT.website,
        slashCommand = "/gtsettings",
        registerForRefresh = true,
        registerForDefaults = true,
    }
    self.panel = LAM:RegisterAddonPanel("FurysGuildToolset_Settings", panelData)
    -- F names for every slash command. The f name is only set when no other addon has it; the old name
    -- keeps working.
    if SLASH_COMMANDS["/fgtsettings"] == nil then SLASH_COMMANDS["/fgtsettings"] = function() LAM:OpenToPanel(self.panel) end end
    GT.Theme.StylePanel(self.panel)   -- glyph and Prose Antique title

    local top = {
        GT.Theme.DoorOption(function() self:ShowWindow() end, "Main"),
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_AN_OFFICER_S_TOOLKIT_FGT_OPENS) },
        { type = "button", name = GetString(SI_LIBFURY_START_HERE), width = "half",
          tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_A_SHORT_GUIDE_THAT_GETS),
          func = function() GT:GetModule("setup"):ShowWalkthrough() end },
        { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_OPEN_THE_REPORT_WINDOW), width = "half",
          tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_REPORT_WINDOW_FGT_WHERE),
          func = function() GT.Report:Show() end },
    }
    local options = {}
    self:AppendAlertGuildToggles(options)
    options[#options + 1] = { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_FIRST_SCAN_AND_RESCAN),
        tip = GetString(SI_FURYSGUILDTOOLSET_HOW_FAR_BACK_THE_FIRST_SCAN) }
    options[#options + 1] = { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_FIRST_RUN_LOOK_BACK_DAYS), min = 1, max = 365,
        step = 1,
        tooltip = GetString(SI_FURYSGUILDTOOLSET_HOW_FAR_BACK_TO_SCAN_THE),
        getFunc = function() return GT.sv.firstRunLookbackDays end, setFunc = function(v) GT.sv.firstRunLookbackDays = v end, default = 30 }
    options[#options + 1] = { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_RESCAN_ALERTS), width = "half",
        tooltip = GetString(SI_FURYSGUILDTOOLSET_REBUILDS_BANK_ALERTS_AND_THE_HOPPER_2),
        func = function() GT:Rescan() end }
    GT:ForEachModule("BuildSettings", options)
    for _, option in ipairs(GT.Theme.ChatOptions()) do options[#options + 1] = option end   -- Chat messages box
    self:AppendNotes(options)   -- On-screen notes
    for _, option in ipairs(GT.Theme.ThemeOptions()) do options[#options + 1] = option end   -- Theme (Fury's theme / ESO theme)
    -- Each guild's rules (limits, mails, auto-demote, inactivity, hoppers, bank space) moved to their
    -- own page.
    local rules = {}
    self:AppendGuildRules(rules)
    self.rulesPanel = self:AddPage("Rules", GetString(SI_FURYSGUILDTOOLSET_GUILD_RULES), rules, true)
    options[#options + 1] = { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_GUILD_RULES),
        tip = GetString(SI_FURYSGUILDTOOLSET_EACH_GUILD_S_OWN_RULES_ARE) }
    options[#options + 1] = { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_EACH_GUILD_YOU_TICKED_HAS_ITS) }
    options[#options + 1] = { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_OPEN_GUILD_RULES_SETTINGS), width = "half",
        tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_SETTINGS_PAGE_3), func = function() self:OpenRules() end }
    options = self:Boxes(options, true)
    -- A "Chat lines" drop-down at the end of each box whose feature prints chat lines.
    local CHAT_BOXES = { [GetString(SI_FURYSGUILDTOOLSET_AUTOMATIC_ACTIONS)] = "auto",
        [GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS)] = "bank", [GetString(SI_FURYSGUILDTOOLSET_MEMBER_ANNIVERSARIES)] = "anniv",
                         [GetString(SI_FURYSGUILDTOOLSET_HISTORY_LOG_AND_EXPORT)] = "history",
                             [GetString(SI_FURYSGUILDTOOLSET_BANK_HOPPERS_AND_WATCHLIST)] = "watch" }
    for _, option in ipairs(options) do
        local feature = option.type == "submenu" and CHAT_BOXES[option.furyPlain]
        if feature and option.controls then
            option.controls[#option.controls + 1] = GT.Theme.ChatLines(feature)
        end
    end
    self.lists.Main = options
    options = self:Group(top, options)   -- Each feature in its own box; in four groups
    GT.Theme.MoreOptions(options)   -- the other Fury addons, at the very end (open)
    LAM:RegisterOptionControls("FurysGuildToolset_Settings", options)
end

-- Settings:ShowWindow, Open and OpenRules are in SettingsKinds.lua: they open the settings window.

-- The game's own settings pages (Settings > Addons).
function Settings:OpenRulesPage()
    LibAddonMenu2:OpenToPanel(self.rulesPanel)
end

function Settings:OpenPage()
    if self.panel then LibAddonMenu2:OpenToPanel(self.panel) end
end
