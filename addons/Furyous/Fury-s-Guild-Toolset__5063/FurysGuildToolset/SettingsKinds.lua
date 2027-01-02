-- Fury's Guild Toolset: the settings window (LibFury, T.SettingsWindow with kinds of help). Every box of the six
-- settings pages is one short row here, and what repeats is a small button at the end of the row: On, On screen
-- and Chat for a feature, one button per guild for a guild rule. Made the first time it opens. It shows the same
-- option tables as the game's settings pages (Settings.lua keeps them in Settings.lists), so both change one value.

local GT = FurysGuildToolset
local U = GT.Util
local Settings = GT.Settings
local Text = GetString

local CRIER = Text(SI_FURYSGUILDTOOLSET_SAVED_MESSAGES)
local SHORT_NAME = 14   -- a guild name up to this long is written whole on its small button

-- Boxes whose first check box turns the feature on.
local SWITCH = {
    [Text(SI_FURYSGUILDTOOLSET_BANK_ALERTS)] = true, [Text(SI_FURYSGUILDTOOLSET_BANK_HOPPERS_AND_WATCHLIST)] = true,
    [Text(SI_FURYSGUILDTOOLSET_BANK_SPACE)] = true, [Text(SI_FURYSGUILDTOOLSET_GUILD_BANK_JUNK)] = true,
    [Text(SI_FURYSGUILDTOOLSET_GUILD_BANK_RESTACK)] = true, [Text(SI_FURYSGUILDTOOLSET_HISTORY_LOG_AND_EXPORT)] = true,
    [Text(SI_FURYSGUILDTOOLSET_MEMBER_ANNIVERSARIES)] = true, [Text(SI_FURYSGUILDTOOLSET_MEMBERS_AND_INACTIVITY)] = true,
    [Text(SI_FURYSGUILDTOOLSET_TRADER_AND_SALES)] = true, [Text(SI_FURYSGUILDTOOLSET_EVENTS_2)] = true,
    [Text(SI_FURYSGUILDTOOLSET_RAFFLE_2)] = true, [Text(SI_FURYSGUILDTOOLSET_DRAW_SHOW)] = true,
    [Text(SI_FURYSGUILDTOOLSET_TICKET_CONFIRMATIONS)] = true, [Text(SI_FURYSGUILDTOOLSET_APPLICATIONS_LOG)] = true,
    [Text(SI_FURYSGUILDTOOLSET_AUTO_RECRUIT)] = true, [Text(SI_FURYSGUILDTOOLSET_RECRUIT_SCOREBOARD)] = true,
}

-- Boxes whose notices can also show on screen: the kind of note (Settings:AppendNotes) their On screen button sets.
local SCREEN = {
    [Text(SI_FURYSGUILDTOOLSET_AUTOMATIC_ACTIONS)] = "auto", [Text(SI_FURYSGUILDTOOLSET_BANK_ALERTS)] = "bank",
    [Text(SI_FURYSGUILDTOOLSET_BANK_HOPPERS_AND_WATCHLIST)] = "watch", [Text(SI_FURYSGUILDTOOLSET_BANK_SPACE)] = "space",
    [Text(SI_FURYSGUILDTOOLSET_ROTATION_REMINDER)] = "crier", [Text(SI_FURYSGUILDTOOLSET_MEMBERS_AND_INACTIVITY)] = "inactive",
    [Text(SI_FURYSGUILDTOOLSET_RAFFLE_2)] = "raffle", [Text(SI_FURYSGUILDTOOLSET_TRADER_BIDDING)] = "bids",
}

-- The pages of their own, in the order of the menu. key: the word Settings:Open takes.
local PAGES = {
    { key = "recruit", id = "Recruit", title = Text(SI_FURYSGUILDTOOLSET_RECRUITING) },
    { key = "raffle", id = "Raffle", title = Text(SI_FURYSGUILDTOOLSET_RAFFLE_2) },
    { key = "events", id = "Events", title = Text(SI_FURYSGUILDTOOLSET_EVENTS_2) },
    { key = "crier", id = "Crier", title = CRIER },
}

local TITLES = { bank = Text(SI_LIBFURY_W_BANK), members = Text(SI_FURYSGUILDTOOLSET_MEMBERS_AND_TRADER),
    rules = Text(SI_FURYSGUILDTOOLSET_GUILD_RULES) }
for _, page in ipairs(PAGES) do TITLES[page.key] = page.title end

local function FeatureColumns()
    return {
        { key = "on", title = Text(SI_CHECK_BUTTON_ON) },
        { key = "screen", title = Text(SI_FURYSGUILDTOOLSET_MEMBERS_ALERT_ON_SCREEN) },
        { key = "chat", title = Text(SI_LIBFURY_KIND_CHAT) },
    }
end

-- One box as a row: its switch, its On screen note and its Chat lines list become the small buttons, the rest
-- goes on the card. The hover text is the box's first note, or its first setting's.
local function FeatureRow(title, controls, state)
    local row = { title = title, chips = {}, controls = {}, state = state }
    local ownScreen = Text(SI_FURYSGUILDTOOLSET_MEMBERS_ALERT_ON_SCREEN)
    for _, option in ipairs(controls) do
        local kind = option.type
        if option.furyChatOn then
            row.chips.chat = GT.Theme.ToggleOf(option, title)
            row.controls[#row.controls + 1] = option   -- the list itself stays on the card
        elseif kind == "checkbox" and SWITCH[title] and not row.chips.on then
            row.chips.on = option
        elseif kind == "checkbox" and option.name == ownScreen then
            row.chips.screen = option
        else
            row.controls[#row.controls + 1] = option
        end
        row.tip = row.tip or (kind == "description" and option.text) or option.tooltip
    end
    row.chips.screen = row.chips.screen or Settings.notes[SCREEN[title]]
    return row
end

-- A group of the main page as a kind: one row per box, in the group's order.
local function MainKind(group, text, used)
    local kind = { title = group.name, text = text, columns = FeatureColumns(), rows = {} }
    local byName = {}
    for _, box in ipairs(Settings.lists.Main) do byName[box.furyPlain or ""] = box end
    for _, name in ipairs(group.boxes) do
        local box = byName[name]
        if box then
            used[box] = true
            kind.rows[#kind.rows + 1] = FeatureRow(name, box.controls, box.state)
        end
    end
    return kind
end

-- A page of its own as a kind: one row per box. What stands above the boxes (the page's main switch) and the
-- page's Chat lines box make the first row; the page's first note is the kind's intro.
local function PageKind(page)
    local list = Settings.lists[page.id]
    if not list then return end   -- the Crier's page is not made while the old standalone Crier is on
    local kind = { title = page.title, columns = FeatureColumns(), rows = {} }
    local loose, chat = {}, nil
    for _, option in ipairs(list) do
        local inner = option.controls or {}
        if option.type == "submenu" and #inner == 1 and inner[1].furyChatOn then
            chat = inner[1]
        elseif option.type == "submenu" then
            kind.rows[#kind.rows + 1] = FeatureRow(option.furyPlain or option.name, inner, option.state)
        elseif option.type == "description" and not kind.text then
            kind.text = option.text
        else
            loose[#loose + 1] = option
        end
    end
    loose[#loose + 1] = chat
    if #loose > 0 then table.insert(kind.rows, 1, FeatureRow(page.title, loose)) end
    return kind
end

-- Guild rules: every guild has the same list of rules, so each rule is one row with a small button per guild.

-- Takes the headings and notes at the end of a list off it: they belong to the switch that follows.
local function TakeTail(controls)
    local tail = {}
    while #controls > 0 and (controls[#controls].type == "header" or controls[#controls].type == "description") do
        table.insert(tail, 1, table.remove(controls))
    end
    return tail
end

-- One guild's rules cut into rows. A numbered part starts a row, and so does a switch marked furyRow (it takes
-- what follows it up to the next row, and the heading or note right before it).
local function RuleRows(guild)
    local rows, row, part = {}, nil, nil
    for _, option in ipairs(guild.controls) do
        if option.furyRow then
            -- a switch without a hover text of its own says what its part is for
            row = { key = option.name, switch = option, controls = row and TakeTail(row.controls) or {},
                tip = option.tooltip or (part and part.tip) }
            rows[#rows + 1] = row
        elseif option.furyPart then
            row = { key = option.name, controls = {} }
            part = row
            rows[#rows + 1] = row
        elseif row then
            row.tip = row.tip or (option.type == "description" and option.text) or nil
            row.controls[#row.controls + 1] = option
        end
    end
    return rows
end

-- A long guild name is its first letters on the small button ("The Gold Coast Traders" = TGCT); the hover text
-- and the card have the whole name.
local function ShortName(name)
    if #name <= SHORT_NAME then return name end
    local letters = {}
    for word in string.gmatch(name, "%a+") do letters[#letters + 1] = zo_strupper(string.sub(word, 1, 1)) end
    if #letters < 2 then return name end
    return table.concat(letters)
end

local function GuildSwitch(option, name)
    return { type = "checkbox", name = name, tooltip = option.tooltip, getFunc = option.getFunc, setFunc = option.setFunc,
        disabled = option.disabled, default = option.default }
end

local function AddRule(kind, byKey, part, guildId, name)
    if not part.switch and #part.controls == 0 then return end
    local row = byKey[part.key]
    if not row then
        local title = string.gsub(part.key, "^%d+%.%s*", "")   -- the page numbers its parts, the rows are not numbered
        row = { title = title, tip = part.tip, chips = {}, controls = {} }
        byKey[part.key] = row
        kind.rows[#kind.rows + 1] = row
    end
    if part.switch then row.chips[guildId] = GuildSwitch(part.switch, name) end
    if #part.controls > 0 then
        row.controls[#row.controls + 1] = { type = "submenu", name = name, controls = part.controls }
    end
end

local function RulesKind()
    local guilds = Settings.ruleLists
    local kind = { title = TITLES.rules, columns = {}, rows = {},
        text = Text(#guilds > 0 and SI_FURYSGUILDTOOLSET_KIND_RULES_TEXT or SI_FURYSGUILDTOOLSET_NO_GUILD_IS_TICKED_YET_TICK) }
    local byKey = {}
    for _, guild in ipairs(guilds) do
        local name = U.GuildName(guild.id)
        kind.columns[#kind.columns + 1] = { key = guild.id, title = ShortName(name), long = name }
        for _, part in ipairs(RuleRows(guild)) do AddRule(kind, byKey, part, guild.id, name) end
    end
    return kind
end

-- The window, made the first time it is asked for.
function Settings:Window()
    if self.window then return self.window end
    local T, groups, used = GT.Theme, self.MAIN_GROUPS, {}
    local kinds = {
        MainKind(groups[2], Text(SI_FURYSGUILDTOOLSET_KIND_BANK_TEXT), used),
        MainKind(groups[3], Text(SI_FURYSGUILDTOOLSET_KIND_MEMBERS_TEXT), used),
        RulesKind(),
    }
    for _, page in ipairs(PAGES) do kinds[#kinds + 1] = PageKind(page) end
    -- The boxes of the main page that are not a feature come after the kinds; the boxes that only point to a page
    -- of their own are left out, their page is a kind here.
    local pointer, rest = {}, {}
    for _, name in ipairs(groups[4].boxes) do pointer[name] = true end
    for _, box in ipairs(self.lists.Main) do
        if not used[box] and not pointer[box.furyPlain or ""] then rest[#rest + 1] = box end
    end
    T.MoreOptions(rest)
    self.window = T.SettingsWindow(rest, {
        panel = self.panel, title = "Fury's Guild Toolset", version = GT.version, kinds = kinds,
        start = function() GT:GetModule("setup"):ShowWalkthrough() end,
        startTip = Text(SI_FURYSGUILDTOOLSET_OPENS_A_SHORT_GUIDE_THAT_GETS),
        gear = function() self:OpenPage() end,
        gearTip = Text(SI_FURYSGUILDTOOLSET_KIND_GEAR_TIP),
    })
    return self.window
end

-- title (optional): the kind to open on, by its name in the menu.
function Settings:ShowWindow(title)
    self:Window():Show(title)
end

-- key (optional): "bank", "members", "rules", "recruit", "raffle", "events" or "crier".
function Settings:Open(key)
    self:ShowWindow(TITLES[key])
end

function Settings:OpenRules()
    self:Open("rules")
end
