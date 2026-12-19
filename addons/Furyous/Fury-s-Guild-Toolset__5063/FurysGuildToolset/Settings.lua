local GT = FurysGuildToolset
local U = GT.Util
local Settings = {}
GT.Settings = Settings

-- 1.10.0: big sections have settings pages of their own ("Fury's Guild Toolset - <title>"),
-- like the Crier, so the main page stays short. The main page keeps a small section with a
-- button that opens each one. Only where the controls are shown changes; the saved settings
-- stay the same.
function Settings:AddPage(id, title, controls, withDefaults)
    local LAM = LibAddonMenu2
    local name = "FurysGuildToolset_" .. id .. "Panel"
    local panel = LAM:RegisterAddonPanel(name, {
        type = "panel",
        name = "Fury's Guild Toolset - " .. title,
        displayName = "|cA08CFFFury's Guild Toolset: " .. title .. "|r",
        author = "Furyous",
        version = GT.version,
        website = GT.website,
        registerForRefresh = true,
        registerForDefaults = withDefaults,
    })
    -- 2026.12.11: the page's "Chat lines" box (Chat messages levels, LibFury)
    local chatFeature = ({ Events = "events", Raffle = "raffle", Recruit = "recruit" })[id]
    if chatFeature then
        controls[#controls + 1] = { type = "header", name = "Chat lines", tip = "Which of this page's chat lines show." }
        controls[#controls + 1] = GT.Theme.ChatLines(chatFeature)
    end
    LAM:RegisterOptionControls(name, self:Boxes(controls))   -- 1.34.32: in boxes
    GT.Theme.StylePanel(panel)   -- 1.34.48: glyph and Prose Antique title
    return panel
end

-- 1.34.32: every feature sits in its own box that opens and closes (a LibAddonMenu submenu,
-- closed at first), the same look as every Fury addon. 1.34.48: the work is done by the shared
-- file (LibFury, T.Boxes), which also sorts the boxes A to Z and adds "on" or "off" to the
-- name of a box whose feature has one main switch.
function Settings:Boxes(options, keepOrder)
    return GT.Theme.Boxes(options, keepOrder)
end

-- A section on the main page that points to a page of its own.
-- 1.34.84: state (optional) tells whether the feature is on, so its box says "on" or "off".
function Settings:AddPointer(options, title, text, open, state)
    options[#options + 1] = { type = "submenu", name = title, state = state,
      tooltip = "Click to show or hide the " .. title .. " box. Its settings are on a page of their own.", controls = {
        { type = "description", text = text },
        { type = "button", name = "Open " .. title .. " settings", width = "half",
          tooltip = "Opens the " .. title .. " settings page.", func = open },
    } }
end

-- 1.10.1: an "Open Guild rules settings" button for main-page sections whose settings for
-- each guild are on the Guild rules page.
function Settings:RulesButton(tip)
    return { type = "button", name = "Open Guild rules settings", width = "half", tooltip = tip,
        func = function() self:OpenRules() end }
end

-- One checkbox per guild for the global "Guilds to get alerts from" setting.
function Settings:AppendAlertGuildToggles(controls)
    controls[#controls + 1] = { type = "header", name = "Guilds to get alerts from", tip = "Which of your guilds the alerts watch." }
    controls[#controls + 1] = { type = "description",
        text = "Bank alerts, hopper alerts, watchlist alerts, inactivity, bank space and auto-demote only happen in the guilds ticked here. Guild history is read and logged only for the ticked guilds, so LibHistoire has less to download. Each ticked guild gets its own box on the Guild rules page (after a reload)." }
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
            tooltip = "Ticking or unticking a guild adds or removes its box on the Guild rules page after a reload.",
            requiresReload = true,
            default = not GT.sv.alertGuildsOptIn,
        }
    end
end

-- "Ranks: 1 Guild Master, 2 Officer, 3 Member", so rank numbers are easy to pick.
function Settings:DescribeGuildRanks(guildId)
    local ranks = {}
    for rankIndex = 1, GetNumGuildRanks(guildId) do
        ranks[#ranks + 1] = string.format("%d %s", rankIndex, GetFinalGuildRankName(guildId, rankIndex))
    end
    return "Ranks: " .. table.concat(ranks, ", ")
end

-- Per-guild modules, in the order their settings appear in a guild's Rules section.
local GUILD_SETTINGS_ORDER = { "bank", "log", "capacity", "hoppers", "members" }

-- 1.34.84: the same nine numbered parts in every guild's box, each starting with one plain line
-- on what it is for. A part whose feature is switched off says so and names the switch. The
-- parts are headings inside the guild's box (LibAddonMenu can't put a box inside a box).
--   text  what the part is for
--   off   module id whose main switch the part needs; box = that switch's box on the main page
local RULE_PARTS = {
    ["Bank limits"] = { name = "2. Bank limits", off = "bank", box = "Bank alerts",
        text = "How much a member may take from the guild bank in a day before you get a warning, a demotion flag or a kick flag. Nothing happens to a member without your click." },
    ["Bank: who to ignore"] = { name = "3. Bank: who to ignore", off = "bank", box = "Bank alerts",
        text = "Ranks and people the bank alerts never flag, such as officers and your bank alts." },
    ["Bank: actions and mail"] = { name = "4. Bank: actions and mail", off = "bank", box = "Bank alerts",
        text = "What Warn and Demote do, the texts they send, and auto-demote. Auto-demote is the only thing the toolset ever does by itself, and only if you turn it on here." },
    ["Bank: put back"] = { name = "5. Bank: put back", off = "log", box = "History log and export",
        text = "How long a member has to put a stack back before it counts as taken." },
    ["Bank space"] = { name = "6. Bank space", off = "capacity", box = "Bank space",
        text = "How full this guild's bank is when you get the nearly full alert." },
    ["Bank hoppers and watchlist"] = { name = "7. Bank hoppers and watchlist", off = "hoppers", box = "Bank hoppers and watchlist",
        text = "How soon after joining a leave counts as a hop, and what happens with the watchlist." },
    ["Inactive members"] = { name = "8. Inactive members",
        text = "Days offline before a member is listed as inactive, for each rank. The switch here is this guild's own." },
    ["Contact texts"] = { name = "9. Contact texts and mails",
        text = "The whisper and mail texts for this guild, and the mail sent when you kick or blacklist." },
}

local function PartText(part)
    if not part.off then return part.text end
    return function()
        local module = GT:GetModule(part.off)
        if module.sv.enabled then return part.text end
        return part.text .. "\n|cFFC857Off right now: this does nothing until you turn on Guild Toolset settings > " .. part.box .. ".|r"
    end
end

-- Numbers the headings the modules added and puts each part's line under its heading.
local function NumberParts(controls)
    local out = {}
    for _, control in ipairs(controls) do
        local part = control.type == "header" and RULE_PARTS[control.name]
        if part then
            out[#out + 1] = { type = "header", name = part.name }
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
        text = "Every guild you ticked has its own rules here, so a strict trading guild and a relaxed social guild can run side by side. Open a guild's box, set it up, then copy it to the next guild. Only ticked guilds show: Guild Toolset settings > 1. Guilds to get alerts from." }
    options[#options + 1] = { type = "button", name = "Start here", width = "half",
        tooltip = "Opens the short guide that gets you started (/fgt start). Its steps Set up one guild and Each guild has its own rules are about this page.",
        func = function() GT:GetModule("setup"):ShowWalkthrough() end }
    options[#options + 1] = { type = "button", name = "Open the report window", width = "half",
        tooltip = "Opens the report window (/fgt).", func = function() GT.Report:Show() end }
    options[#options + 1] = { type = "button", name = "Rescan alerts", width = "half",
        tooltip = "Rebuilds bank alerts and the hopper report from the History log using your current rules. No reload needed. Use it after changing limits or who to ignore.",
        func = function() GT:Rescan() end }
    if #monitored == 0 then
        options[#options + 1] = { type = "description", text = "No guild is ticked yet. Tick at least one in Guild Toolset settings > 1. Guilds to get alerts from, then reload, to set its rules here." }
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
        controls[#controls + 1] = { type = "header", name = "1. Copy rules from another guild" }
        if #others > 0 then
            controls[#controls + 1] = { type = "description", text = "Set one guild the way you like it, then give the next one the same rules here." }
            local copyFrom = otherIds[1]
            controls[#controls + 1] = { type = "dropdown", name = "Copy rules from", choices = others, choicesValues = otherIds,
                tooltip = "Pick a guild, then click Copy to give this guild the same settings.",
                getFunc = function() return copyFrom end, setFunc = function(v) copyFrom = v end, width = "half" }
            controls[#controls + 1] = { type = "button", name = "Copy", width = "half", isDangerous = true,
                tooltip = "Copies every setting in this box from the guild picked on the left, except the limit for each rank (ranks differ between guilds). Asks first.",
                warning = "Replaces this guild's settings with the other guild's. Click Rescan alerts afterwards.",
                func = function()
                    local from = copyFrom
                    GT.Actions.Confirm("Copy rules",
                        string.format("Replace the rules of %s with the rules of %s?\n\nThe limit for each rank is not copied. This can't be undone.", U.GuildName(gid), U.GuildName(from)),
                        function()
                            GT:CopyGuildSettings(from, gid)
                            CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", self.rulesPanel)
                            GT.Report:RefreshIfShown()
                            U.Print("Copied the rules from %s to %s.", U.GuildName(from), U.GuildName(gid))
                        end)
                end }
        else
            controls[#controls + 1] = { type = "description", text = "You get alerts from one guild only, so there is nothing to copy. Tick a second guild and its box gets a Copy button." }
        end
        for _, id in ipairs(GUILD_SETTINGS_ORDER) do
            local module = GT:GetModule(id)
            module:BuildGuildSettings(controls, gid)
        end
        options[#options + 1] = { type = "submenu", name = "Rules for " .. U.GuildName(gid), controls = NumberParts(controls),
            tooltip = "Click to show or hide the rules for " .. U.GuildName(gid) .. ". Nine numbered parts: copy, bank limits, who to ignore, actions and mail, put back, bank space, hoppers, inactive members, contact texts." }
    end
end

-- 1.34.84: the main page in four groups in place of one A to Z run of 14 boxes. The first group
-- is numbered, because you do it in that order; the others are A to Z. A box no group names
-- (a new module) lands in "More", so nothing can go missing.
local MAIN_GROUPS = {
    { name = "Set up first", numbered = true, boxes = { "Guilds to get alerts from", "First scan and rescan", "Chat messages" } },
    { name = "Bank", boxes = { "Automatic actions", "Bank alerts", "Bank hoppers and watchlist", "Bank space", "Guild bank junk", "Guild bank restack", "History log and export" } },
    { name = "Members and trader", boxes = { "Member anniversaries", "Members and inactivity", "Trader and sales" } },
    { name = "Pages of their own", boxes = { "Events", "Guild Crier", "Guild rules", "Raffle", "Recruiting" } },
}

function Settings:Group(top, boxed)
    local byName, used, out = {}, {}, {}
    for _, option in ipairs(top) do out[#out + 1] = option end
    for _, option in ipairs(boxed) do
        if option.type == "submenu" and type(option.furyPlain) == "string" then byName[option.furyPlain] = option end
    end
    for _, group in ipairs(MAIN_GROUPS) do
        out[#out + 1] = { type = "header", name = group.name }
        for index, name in ipairs(group.boxes) do
            local box = byName[name]
            if box then
                used[box] = true
                if group.numbered then box.name = index .. ". " .. name end
                out[#out + 1] = box
            end
        end
    end
    local more = false
    for _, option in ipairs(boxed) do
        if not used[option] then
            if not more then
                more = true
                out[#out + 1] = { type = "header", name = "More" }
            end
            out[#out + 1] = option
        end
    end
    return out
end

function Settings:Build()
    local LAM = LibAddonMenu2
    local panelData = {
        type = "panel",
        name = "Fury's Guild Toolset",
        displayName = "|cA08CFFFury's Guild Toolset|r",
        author = "Furyous",
        version = GT.version,
        website = GT.website,
        slashCommand = "/gtsettings",
        registerForRefresh = true,
        registerForDefaults = true,
    }
    self.panel = LAM:RegisterAddonPanel("FurysGuildToolset_Settings", panelData)
    -- 2026.12.13 (Albert, Z1/G3): f names for every slash command. The f name is only set when no other addon has it; the old name keeps working.
    if SLASH_COMMANDS["/fgtsettings"] == nil then SLASH_COMMANDS["/fgtsettings"] = function() LAM:OpenToPanel(self.panel) end end
    GT.Theme.StylePanel(self.panel)   -- 1.34.48: glyph and Prose Antique title

    local top = {
        { type = "description", text = "An officer's toolkit. /fgt opens the report window. Alerts come to you in chat and on screen while you play, and nothing happens to a member without your click. Each feature below sits in its own box: click a box to open it." },
        { type = "button", name = "Start here", width = "half",
          tooltip = "Opens a short guide that gets you started (/fgt start): your guilds, the features you want, one guild's basics, the Guild rules page and LibHistoire. Every choice there is also here.",
          func = function() GT:GetModule("setup"):ShowWalkthrough() end },
        { type = "button", name = "Open the report window", width = "half",
          tooltip = "Opens the report window (/fgt), where you work: one tab per feature.",
          func = function() GT.Report:Show() end },
    }
    local options = {}
    self:AppendAlertGuildToggles(options)
    options[#options + 1] = { type = "header", name = "First scan and rescan", tip = "How far back the first scan reads, and rebuilding the alerts." }
    options[#options + 1] = { type = "slider", name = "First run: look back (days)", min = 1, max = 365, step = 1,
        tooltip = "How far back to scan the first time a guild is checked (up to what LibHistoire has saved). Later logins pick up where the last session stopped, so changing it only affects guilds the toolset has not read yet. The Members tab always reads all saved roster history.",
        getFunc = function() return GT.sv.firstRunLookbackDays end, setFunc = function(v) GT.sv.firstRunLookbackDays = v end, default = 30 }
    options[#options + 1] = { type = "button", name = "Rescan alerts", width = "half",
        tooltip = "Rebuilds bank alerts and the hopper report from the History log using your current settings. No reload needed. Use it after changing thresholds or ignored ranks.",
        func = function() GT:Rescan() end }
    GT:ForEachModule("BuildSettings", options)
    for _, option in ipairs(GT.Theme.ChatOptions()) do options[#options + 1] = option end   -- 2026.12.11: Chat messages box
    -- 1.10.0: each guild's rules (limits, mails, auto-demote, inactivity, hoppers, bank space)
    -- moved to their own page.
    local rules = {}
    self:AppendGuildRules(rules)
    self.rulesPanel = self:AddPage("Rules", "Guild rules", rules, true)
    options[#options + 1] = { type = "header", name = "Guild rules", tip = "Each guild's own rules are on the Guild rules page; the button here opens it." }
    options[#options + 1] = { type = "description", text = "Each guild you ticked has its own box of rules on its own page, \"Fury's Guild Toolset - Guild rules\" in the Add-Ons list: bank limits, who to ignore, actions and mail, put back, bank space, hoppers, inactive members and contact texts." }
    options[#options + 1] = { type = "button", name = "Open Guild rules settings", width = "half",
        tooltip = "Opens the Guild rules settings page.", func = function() self:OpenRules() end }
    options = self:Boxes(options, true)
    -- 2026.12.11: a "Chat lines" drop-down at the end of each box whose feature prints chat lines.
    local CHAT_BOXES = { ["Automatic actions"] = "auto", ["Bank alerts"] = "bank", ["Member anniversaries"] = "anniv",
                         ["History log and export"] = "history", ["Bank hoppers and watchlist"] = "watch" }
    for _, option in ipairs(options) do
        local feature = option.type == "submenu" and CHAT_BOXES[option.furyPlain]
        if feature and option.controls then option.controls[#option.controls + 1] = GT.Theme.ChatLines(feature) end
    end
    options = self:Group(top, options)   -- 1.34.32: each feature in its own box; 1.34.84: in four groups
    GT.Theme.MoreOptions(options)   -- 1.31.2: the other Fury addons, at the very end (open)
    LAM:RegisterOptionControls("FurysGuildToolset_Settings", options)
end

function Settings:OpenRules()
    LibAddonMenu2:OpenToPanel(self.rulesPanel)
end

function Settings:Open()
    if self.panel then LibAddonMenu2:OpenToPanel(self.panel) end
end
