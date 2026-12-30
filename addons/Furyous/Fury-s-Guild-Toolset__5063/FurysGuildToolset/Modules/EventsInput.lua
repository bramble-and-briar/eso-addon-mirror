-- Events, the text window: one window for pasting the post, typing an account and checking the Group
-- Finder listing. Also the sheet templates and the Discord time codes.

local GT = FurysGuildToolset
local U = GT.Util
local Events = GT.Events
local Trimmed = LibFury.Text.Trimmed
local CHAT_EVENT_NAME, Norm = Events.CHAT_EVENT_NAME, Events.Norm

-- def.singleLine: a one-line box (Set account) in a short window instead of the big text box.
-- def.onShown runs a moment after the window opens (after the right-click menu has closed).
local INPUT_HEIGHT, INPUT_HEIGHT_LINE = 520, 230
local INPUT_HINT_TOP, INPUT_LINE_ROOM = 58, 120   -- hint starts 58 below the top; box + buttons need 120 under it

local function InputBox(def)
    if def and def.singleLine then return FurysGuildToolset_EventsInputLineBox end
    return FurysGuildToolset_EventsInputTextBox
end

function Events:OpenInput(def)
    self.input = def
    FurysGuildToolset_EventsInputTitle:SetText(def.title)
    FurysGuildToolset_EventsInputHint:SetText(def.hint or "")
    FurysGuildToolset_EventsInputOK:SetText(def.okLabel or "OK")
    FurysGuildToolset_EventsInputText:SetHidden(def.singleLine == true)
    FurysGuildToolset_EventsInputLine:SetHidden(def.singleLine ~= true)
    self:FitInput()
    FurysGuildToolset_EventsInputTemplate:SetHidden(def.tools ~= true)
    FurysGuildToolset_EventsInputTime:SetHidden(def.tools ~= true)
    self.inputPick:SetHidden(def.pick == nil)
    FurysGuildToolset_EventsInputLineBox:SetDefaultText(def.defaultText or "@account")
    local box = InputBox(def)
    box:SetText(def.text or "")
    U.ShowOnTop(FurysGuildToolset_EventsInput)
    box:TakeFocus()
    if def.onShown then
        zo_callLater(function() if self.input == def and not FurysGuildToolset_EventsInput:IsHidden() then def.onShown() end end, 100)
    end
end

-- The account window's hint wrapped to a third line that ran into the box. The box now sits above the
-- buttons and the window grows with the hint's lines.
function Events:FitInput()
    local def = self.input
    if not (def and def.singleLine) then
        FurysGuildToolset_EventsInput:SetHeight(INPUT_HEIGHT)
        return
    end
    local hintHeight = FurysGuildToolset_EventsInputHint:GetTextHeight()
    FurysGuildToolset_EventsInput:SetHeight(math.max(INPUT_HEIGHT_LINE, math.ceil(INPUT_HINT_TOP + hintHeight + INPUT_LINE_ROOM)))
end

function Events:CloseInput()
    FurysGuildToolset_EventsInputTextBox:LoseFocus()
    FurysGuildToolset_EventsInputLineBox:LoseFocus()
    SCENE_MANAGER:HideTopLevel(FurysGuildToolset_EventsInput)
end

-- onOk returning false keeps the window open (Set account shows why the name wasn't found).
function Events:SubmitInput()
    local def = self.input
    local text = InputBox(def):GetText() or ""
    if def and def.onOk(text) == false then return end
    if self.input == def then self:CloseInput() end
end

function Events:InputTip()
    return self.input and self.input.okTip or ""
end

function Events:AskPaste()
    self:OpenInput({
        title = GetString(SI_FURYSGUILDTOOLSET_PASTE_SIGN_UPS),
        hint = GetString(SI_FURYSGUILDTOOLSET_IN_DISCORD_SELECT_THE_SIGN_UP),
        okLabel = GetString(SI_FURYSGUILDTOOLSET_READ_SIGN_UPS),
        okTip = GetString(SI_FURYSGUILDTOOLSET_READS_THE_SHEET_AND_SHOWS_EACH),
        onOk = function(text) self:ReadPaste(text) end,
        tools = true,
    })
end

function Events:ReadPaste(text)
    local ev, reason = Events.Parse(text)
    if not ev then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_READ_THAT_POST), reason)
        return
    end
    self.sv.event = ev
    self.cache = nil
    local people = 0
    for _, section in ipairs(ev.sections) do people = people + #section.people end
    local readIn = people == 1
        and (#ev.sections == 1 and SI_FURYSGUILDTOOLSET_READ_IN_1_SIGN_UP_1_ROLE or SI_FURYSGUILDTOOLSET_READ_IN_1_SIGN_UP_N_ROLES)
        or (#ev.sections == 1 and SI_FURYSGUILDTOOLSET_READ_IN_N_SIGN_UPS_1_ROLE or SI_FURYSGUILDTOOLSET_READ_IN_N_SIGN_UPS_N_ROLES)
    U.Print(GetString(readIn), Events.ShownName(ev.title), people, #ev.sections, (ev.minCP or 0) > 0
        and string.format(GetString(SI_FURYSGUILDTOOLSET_CP_4), ev.minCP) or "")
    local start = Events.StartTime(ev.time)
    if start then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_STARTS_YOUR_TIME), Events.DateTime(start))
    elseif ev.time then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_READ_THE_TIME_WRITE), ev.time)
    else
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NO_TIME_ON_THE_SHEET_SO))
    end
    local state = self:State()
    if state then
        local matched = 0
        for _, info in ipairs(state.entries) do
            if info.account and info.status then matched = matched + 1 end
        end
        U.Print(GetString(SI_FURYSGUILDTOOLSET_OF_SIGN_UPS_MATCHED_TO_AN), matched, #state.entries)
    end
    GT.Report:Show("events")
end

-- Blank sign-up sheets to post in Discord. Line 1 is the title, tags have a colon, roles are "Name
-- (have / need)" with names under them. Several examples, one per page of the copy window, to pick
-- from.
local TEMPLATE_NAMES = { GetString(SI_FURYSGUILDTOOLSET_TRIAL_WITH_YOUR_OWN_ROLES), GetString(SI_FURYSGUILDTOOLSET_TRIAL),
    GetString(SI_FURYSGUILDTOOLSET_DUNGEON_OR_GROUP_OF_4), GetString(SI_FURYSGUILDTOOLSET_CLASS_OR_EVENT_WITH_NO_ROLES) }

function Events:TemplateTexts()
    local now = GetTimeStamp()
    -- The example time: next Saturday, 8 PM, in your own time zone.
    local days = (6 - tonumber(os.date("%w", now))) % 7
    if days == 0 then days = 7 end
    local when = "Time: " .. os.date("%a %b %d", now + days * 86400):gsub(" 0", " ") .. " 8:00 PM " .. Events.YourZoneName(now)
    return {
        table.concat({
            "Trial name", "A line or two about the run: what it is, what to bring.", when, "CP: 160",
            -- Example roles, any name before (have / need) works.
            "MT (0 / 1)", "OT (0 / 1)", "GH (0 / 1)", "KH (0 / 1)", "DPS (0 / 7)", "Portal (0 / 1)",
            "Standby", "Tentative", "Absent",
        }, "\n"),
        table.concat({
            "Trial name", "A line or two about the run: what it is, what to bring.", when, "CP: 160",
            "Tank (0 / 2)", "Healer (0 / 2)", "DPS (0 / 8)",
            "Standby", "Tentative", "Absent",
        }, "\n"),
        table.concat({
            "Dungeon name", "A line about the run: vet or normal, hard mode, what to bring.", when, "CP: 160",
            "Tank (0 / 1)", "Healer (0 / 1)", "DPS (0 / 2)",
            "Standby", "Tentative", "Absent",
        }, "\n"),
        table.concat({
            "Class name", "A line about the class or event: what it's about, where to meet.", when,
            "Attending (0 / 20)",
            "Tentative", "Absent",
        }, "\n"),
    }
end

-- Page 1 of the copy window: how a sheet is read. The examples follow.
local TEMPLATE_HELP = table.concat({
    GetString(SI_FURYSGUILDTOOLSET_HOW_A_SIGN_UP_SHEET_IS),
    GetString(SI_FURYSGUILDTOOLSET_CLICK_NEXT_PART_FOR_THE_EXAMPLES),
    "",
    GetString(SI_FURYSGUILDTOOLSET_LINE_1_IS_ALWAYS_THE_TITLE),
    "",
    GetString(SI_FURYSGUILDTOOLSET_LINES_UNDER_THE_TITLE_BEFORE_THE),
    "",
    GetString(SI_FURYSGUILDTOOLSET_TAGS_HAVE_A_COLON_AND_CAN),
    "  Time: Sat Nov 28 8:00 PM CT   (write the time zone: CT, ET, PT, CET, UTC+2 and others. Also 2026-11-28 20:00 CT, 28.11.2026 " ..
        "20:00 CET or a Discord time code from the Discord time button)",
    "  CP: 600",
    "  Duration: 2 hours",
    "",
    GetString(SI_FURYSGUILDTOOLSET_ROLES_ARE_A_NAME_WITH_HAVE),
    "  MT (1 / 1)",
    "  @Furyous",
    GetString(SI_FURYSGUILDTOOLSET_ANY_NAME_WORKS_AS_A_ROLE),
    GetString(SI_FURYSGUILDTOOLSET_NAMES_NAME_OR_NAME_ACCOUNT_WHEN),
    "",
    GetString(SI_FURYSGUILDTOOLSET_ATTENDING_0_20_IS_FOR_CLASSES),
    "",
    GetString(SI_FURYSGUILDTOOLSET_STANDBY_TENTATIVE_AND_ABSENT_ARE_NEVER),
    "",
    GetString(SI_FURYSGUILDTOOLSET_WAITLISTED_3_RIGHT_UNDER_A_ROLE),
    "",
    GetString(SI_FURYSGUILDTOOLSET_MIX_AND_MATCH_THE_EXAMPLES_ARE),
    "",
    GetString(SI_FURYSGUILDTOOLSET_LINES_THE_ADDON_DOESN_T_KNOW),
}, "\n")

function Events:CopyTemplate()
    local Report = GT.Report
    Report.exportParts = { TEMPLATE_HELP }
    Report.exportTitles = { GetString(SI_FURYSGUILDTOOLSET_SIGN_UP_SHEETS_HOW_THEY_RE) }
    for i, text in ipairs(self:TemplateTexts()) do
        Report.exportParts[#Report.exportParts + 1] = text
        Report.exportTitles[#Report.exportTitles + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_EXAMPLE_OF), i, #TEMPLATE_NAMES,
            TEMPLATE_NAMES[i])
    end
    Report.exportTitle = GetString(SI_FURYSGUILDTOOLSET_SIGN_UP_SHEET_EXAMPLES)
    Report.exportHint = GetString(SI_FURYSGUILDTOOLSET_PAGE_1_EXPLAINS_THE_LAYOUT_NEXT)
    Report.exportIndex = 1
    U.ShowOnTop(FurysGuildToolset_Export)
    Report:ShowExportPart(0)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_HOW_SIGN_UP_SHEETS_WORK_IS), #TEMPLATE_NAMES, table.concat(TEMPLATE_NAMES, "; "))
end

-- Discord time codes: a date and time becomes <t:...> codes that Discord shows in each reader's own
-- time zone.
function Events:AskDiscordTime()
    local ev = self.sv.event
    self:OpenInput({
        title = GetString(SI_FURYSGUILDTOOLSET_DISCORD_TIME),
        hint = GetString(SI_FURYSGUILDTOOLSET_PICK_THE_DAY_AND_TIME_ON),
        okLabel = GetString(SI_FURYSGUILDTOOLSET_MAKE_TIME_CODE),
        okTip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_DISCORD_TIME_CODES_TO_COPY),
        singleLine = true,
        defaultText = "Sat Nov 28 8:00 PM CT",
        text = ev and ev.time or "",
        onOk = function(text) return self:ShowDiscordTime(text) end,
        pick = function() self:PickDiscordTime() end,
    })
end

-- The Discord time window has a calendar. It opens on the time typed in the box when that can be read,
-- else on the next quarter hour. The pick is written into the box as "2026-12-02 20:00" (no time zone:
-- your own time), so typing still works as before.
function Events:PickDiscordTime()
    local box = FurysGuildToolset_EventsInputLineBox
    local typed = Events.StartTime(box:GetText() or "")
    GT.DatePicker:Open({
        title = GetString(SI_FURYSGUILDTOOLSET_DISCORD_TIME),
        what = GetString(SI_FURYSGUILDTOOLSET_TIME),
        value = typed or (math.ceil(GetTimeStamp() / 900) * 900),
        okText = GetString(SI_FURYSGUILDTOOLSET_USE_THIS_TIME),
        okTip = GetString(SI_FURYSGUILDTOOLSET_WRITES_THIS_DATE_AND_TIME_YOUR),
        onPick = function(ts)
            if FurysGuildToolset_EventsInput:IsHidden() then return end
            box:SetText(os.date("%Y-%m-%d %H:%M", ts))
            box:TakeFocus()
        end,
    })
end

function Events:ShowDiscordTime(text)
    local ts, zone = Events.StartTime(text)
    if not ts then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_READ_AS_A_DATE), Trimmed(text))
        return false
    end
    local yours = GT.Theme.OsDate("%a %b %d, %Y ", ts):gsub(" 0", " ") .. GT.Theme.Time(ts)
    local Report = GT.Report
    Report.exportParts = { table.concat({
        string.format("Time: <t:%d:F> (<t:%d:R>)", ts, ts),
        "",
        string.format(GetString(SI_FURYSGUILDTOOLSET_DATE_AND_TIME_T_F), ts),
        string.format(GetString(SI_FURYSGUILDTOOLSET_SHORT_T_F), ts),
        string.format(GetString(SI_FURYSGUILDTOOLSET_COUNTDOWN_T_R), ts),
        string.format(GetString(SI_FURYSGUILDTOOLSET_TIME_ONLY_T_T), ts),
    }, "\n") }
    Report.exportTitle = GetString(SI_FURYSGUILDTOOLSET_DISCORD_TIME)
    Report.exportTitles = nil
    Report.exportHint = string.format(GetString(SI_FURYSGUILDTOOLSET_READ_AS_COPY_THE_LINE_YOU), yours,
        zone and zone ~= "Discord" and string.format(GetString(SI_FURYSGUILDTOOLSET_WRITTEN_IN_ZONE), zone)
            or GetString(SI_FURYSGUILDTOOLSET_YOUR_TIME_2))
    Report.exportIndex = 1
    U.ShowOnTop(FurysGuildToolset_Export)
    Report:ShowExportPart(0)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_DISCORD_TIME_FOR_YOUR_TIME_IS), yours)
end

-- Clears the pasted event. The Discord name to @account matches stay.
function Events:ClearEvent()
    local ev = self.sv.event
    if not ev then U.Print(GetString(SI_FURYSGUILDTOOLSET_THERE_S_NO_EVENT_TO_CLEAR)); return end
    self.sv.event = nil
    self.cache = nil
    self.adQueue = nil
    EVENT_MANAGER:UnregisterForEvent(CHAT_EVENT_NAME, EVENT_CHAT_MESSAGE_CHANNEL)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_CLEARED_YOUR_MATCHED_ACCOUNTS_ARE_KEPT), Events.ShownName(ev.title))
    GT.Report:RefreshIfShown()
end

-- Looks a typed @account up in everything the game lets an addon see: the members of all your guilds,
-- your friend list, your group and the game's recent contacts (recent).
function Events:LookupAccount(account)
    local list = self.accountList or self:AccountCandidates()
    local found = list[zo_strlower(account)]
    if found then return found end
    local close = {}
    for _, entry in ipairs(self:AccountMatches(account)) do
        if #close < 4 then close[#close + 1] = entry.name end
    end
    return nil, close
end

-- Suggestions as you type: the game's own autocomplete, fed with @accounts only (guild members,
-- friends, group, recent contacts).

local MAX_SUGGESTIONS = 8

-- [lower @name] = { name, places = { "nUber", ... }, online }
function Events:AccountCandidates()
    local list = {}
    local function Add(name, place, online)
        if not name or name == "" or name:sub(1, 1) ~= "@" then return end
        local key = zo_strlower(name)
        local entry = list[key]
        if not entry then
            entry = { name = name, norm = Norm(name), places = {}, online = false }
            list[key] = entry
        end
        if place and not entry.places[place] then
            entry.places[place] = true
            entry.places[#entry.places + 1] = place
        end
        if online then entry.online = true end
    end
    for _, guildId in ipairs(U.GetGuildIds()) do
        local guildName = U.GuildName(guildId)
        for i = 1, GetNumGuildMembers(guildId) do
            local name, _, _, status = GetGuildMemberInfo(guildId, i)
            Add(name, guildName, status ~= PLAYER_STATUS_OFFLINE)
        end
    end
    for i = 1, GetNumFriends() do
        local name, _, status = GetFriendInfo(i)
        Add(name, "friend", status ~= PLAYER_STATUS_OFFLINE)
    end
    for _, member in pairs(self:BuildGroup()) do
        Add(member.name, "group", member.online)
    end
    local recent = {}
    ZO_AutoComplete.FlagHandlers[AUTO_COMPLETE_FLAG_RECENT](recent, "", false, true)
    for _, name in pairs(recent) do Add(name, nil, false) end
    list[zo_strlower(GetDisplayName())] = nil
    return list
end

local function SuggestionLabel(entry)
    local where = #entry.places > 0 and table.concat(entry.places, ", ") or GetString(SI_FURYSGUILDTOOLSET_RECENT_CONTACT)
    local label = string.format("%s  |c" .. GT.Theme.HEX.MUTED .. "%s|r", entry.name, where)
    if entry.online then label = label .. GetString(SI_FURYSGUILDTOOLSET_ONLINE) end
    return label
end

-- The best names for what's typed: names starting with it, then containing it, then the same
-- letters ignoring dots, dashes and fancy letters, then the game's fuzzy match. With nothing
-- typed yet: names that look like the Discord name.
function Events:AccountMatches(text, person)
    local list = self.accountList or {}
    local typed = zo_strlower(Trimmed(text or "")):gsub("^@", "")
    local found, seen = {}, {}
    local function Take(entry)
        if entry and #found < MAX_SUGGESTIONS and not seen[entry.name] then
            seen[entry.name] = true
            found[#found + 1] = entry
        end
    end
    local function Pass(test)
        local hits = {}
        for key, entry in pairs(list) do
            if not seen[entry.name] and test(key:sub(2), entry) then hits[#hits + 1] = entry end
        end
        table.sort(hits, function(a, b)
            if a.online ~= b.online then return a.online end
            return zo_strlower(a.name) < zo_strlower(b.name)
        end)
        for _, entry in ipairs(hits) do Take(entry) end
    end
    if typed == "" then
        if not person then return found end
        local keys = { person.key }
        if person.nick then keys[#keys + 1] = Norm(person.nick) end
        for _, alt in ipairs(person.alts or {}) do keys[#keys + 1] = alt end
        for _, key in ipairs(keys) do
            if #key >= 3 then
                Pass(function(_, entry) local n = entry.norm return n:find(key, 1, true) ~= nil
                    or (#n >= 4 and key:find(n, 1, true) ~= nil) end)
            end
        end
    else
        local plain = Norm(typed)
        Pass(function(name) return name:sub(1, #typed) == typed end)
        Pass(function(name) return name:find(typed, 1, true) ~= nil end)
        if #plain >= 2 then Pass(function(_, entry) return entry.norm:find(plain, 1, true) ~= nil end) end
        if #found < MAX_SUGGESTIONS and #typed >= 3 then
            local byLower = {}
            for key in pairs(list) do byLower[key] = key end
            for _,
                    key in ipairs(GetTopMatchesByLevenshteinSubStringScore(byLower, "@" .. typed, 1, MAX_SUGGESTIONS)
                        or {}) do Take(list[key]) end
        end
    end
    return found
end

-- Puts the matches in the drop-down under the box (the game's own list under a text box).
function Events:ShowAccountSuggestions(text)
    local complete = self.accountComplete
    local def = self.input
    if not complete or not def or not def.person then return end
    local labels = {}
    self.accountLabels = {}
    for _, entry in ipairs(self:AccountMatches(text, def.person)) do
        local label = SuggestionLabel(entry)
        self.accountLabels[label] = entry.name
        labels[#labels + 1] = label
    end
    if not complete:ApplyAutoCompletionResults(unpack(labels)) then complete:Hide() end
end

function Events:SetUpAccountComplete()
    if self.accountComplete then return end
    local box = FurysGuildToolset_EventsInputLineBox
    local complete = ZO_AutoComplete:New(box, nil, nil, AUTO_COMPLETION_ONLINE_OR_OFFLINE, MAX_SUGGESTIONS, AUTO_COMPLETION_MANUAL_MODE)
    complete:SetUseCallbacks(true)
    complete:RegisterCallback(ZO_AutoComplete.ON_ENTRY_SELECTED, function(label)
        local name = self.accountLabels and self.accountLabels[label]
        if name then
            -- Setting the text would show the list again; this pick is done.
            self.accountPicking = true
            box:SetText(name)
            box:SetCursorPosition(#name)
            self.accountPicking = false
        end
    end)
    ZO_PreHookHandler(box, "OnTextChanged", function()
        if not self.accountPicking and self.input and self.input.person and box:HasFocus() then
            self:ShowAccountSuggestions(box:GetText())
        end
    end)
    self.accountComplete = complete
end

function Events:AskAccount(person, current)
    self:SetUpAccountComplete()
    self.accountList = self:AccountCandidates()
    local def
    def = {
        title = string.format(GetString(SI_FURYSGUILDTOOLSET_ACCOUNT_FOR_NAME), person.base),
        hint = string.format(GetString(SI_FURYSGUILDTOOLSET_TYPE_THE_ESO_ACCOUNT_OF_NAMES), person.raw),
        okLabel = GetString(SI_FURYSGUILDTOOLSET_SAVE_ACCOUNT),
        okTip = GetString(SI_FURYSGUILDTOOLSET_CHECKS_THE_ACCOUNT_AND_REMEMBERS_IT),
        text = current or "@",
        singleLine = true,
        person = person,
        onOk = function(text) return self:CheckAccount(person, text, def) end,
        onShown = function() self:ShowAccountSuggestions(FurysGuildToolset_EventsInputLineBox:GetText()) end,
    }
    self:OpenInput(def)
end

-- Saves a typed account once it's found in your guilds, friends or group, with the game's
-- spelling. Not found: the window stays open and says so, with close names; pressing
-- "Save anyway" on the same name keeps it.
function Events:CheckAccount(person, text, def)
    local account = U.NormalizeName(Trimmed((text:gsub("[\r\n].*", ""))))
    if account == "" or account == "@" then
        self:SetAccount(person, "")
        return true
    end
    local found, close = self:LookupAccount(account)
    if found then
        local note = GetString(SI_FURYSGUILDTOOLSET_CHECKED_A_RECENT_CONTACT)
        if #found.places > 0 then
            note = string.format(GetString(SI_FURYSGUILDTOOLSET_CHECKED_IN), table.concat(found.places, ", "), found.online
                and (GetString(SI_FURYSGUILDTOOLSET_ONLINE_2)) or GetString(SI_FURYSGUILDTOOLSET_OFFLINE_2))
        end
        self:SetAccount(person, found.name, note)
        return true
    end
    if def.unchecked == zo_strlower(account) then
        self:SetAccount(person, account, GetString(SI_FURYSGUILDTOOLSET_NOT_CHECKED_NOT_IN_YOUR_GUILDS))
        return true
    end
    def.unchecked = zo_strlower(account)
    local hint = string.format(GetString(SI_FURYSGUILDTOOLSET_ISN_T_IN_ANY_OF_YOUR), account)
    if #close > 0 then
        hint = hint .. string.format(GetString(SI_FURYSGUILDTOOLSET_DID_YOU_MEAN_ACCOUNTS), table.concat(close, ", "))
    end
    hint = hint .. GetString(SI_FURYSGUILDTOOLSET_FIX_THE_NAME_OR_PRESS_SAVE)
    FurysGuildToolset_EventsInputHint:SetText(hint)
    self:FitInput()
    FurysGuildToolset_EventsInputOK:SetText(GetString(SI_FURYSGUILDTOOLSET_SAVE_ANYWAY))
    def.okTip = GetString(SI_FURYSGUILDTOOLSET_KEEPS_THIS_ACCOUNT_AS_TYPED_WITHOUT)
    return false
end
