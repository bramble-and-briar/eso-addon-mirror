-- Events: sign-ups from a sesh (Discord bot) event post, checked against who is in your group. You
-- copy the sesh post in Discord and paste it into the Events tab (Ctrl+V). The tab reads the title,
-- time, CP requirement and every sign-up section with its count and limit, such as "Tank (1 / 2)",
-- "DPS (1 / 8)", "Waitlisted (3)" (that role's waitlist), "Standby (0)" or "Attendees (4)" for a class
-- with no limit.

local GT = FurysGuildToolset
local Events = GT:RegisterModule("events", {})
GT.Events = Events

local MAX_PASTE = 12000
local REFRESH_DELAY_MS = 500
local CHAT_EVENT_NAME = "FurysGuildToolset_EventsChat"
local ROLE_OF_KIND = { tank = LFG_ROLE_TANK, heal = LFG_ROLE_HEAL, dps = LFG_ROLE_DPS }

-- Short names people use for trials, so "vSS" in a post finds Sunspire in the Group Finder.
local TRIAL_ALIASES = {
    hrc = "helracitadel", aa = "aetherianarchive", so = "sanctumophidia", mol = "mawoflorkhaj",
    hof = "hallsoffabrication", as = "asylumsanctorium", cr = "cloudrest", ss = "sunspire",
    ka = "kynesaegis", rg = "rockgrove", dsr = "dreadsailreef", se = "sanitysedge",
    lc = "lucentcitadel", oc = "osseincage",
}

Events.defaults = {
    enabled = false,          -- off on a new install
    event = nil,              -- the last pasted sign-up post, parsed (see Events.Parse)
    map = {},                 -- [name key] = "@account": the account you picked for a Discord name
    adGuilds = {},            -- [guildId] = true: Advertise puts the ad in that guild's chat box
    whisperText = GetString(SI_FURYSGUILDTOOLSET_HI_NAME_EVENT_IS_FORMING_UP),
    mailSubject = GetString(SI_FURYSGUILDTOOLSET_EVENT_IS_STARTING),
    mailText = GetString(SI_FURYSGUILDTOOLSET_HI_NAME_YOU_SIGNED_UP_FOR),
    -- Once the group forms: the ad for replacements, join now.
    adText = GetString(SI_FURYSGUILDTOOLSET_SIGN_UP_FOR_EVENT_TIME_CP),
    -- Before the group forms, ads ask people to sign up for the slots nobody has taken.
    signupAdText = GetString(SI_FURYSGUILDTOOLSET_SIGN_UP_FOR_EVENT_TIME_CP_2),
    formUpMinutes = 15,       -- the group forms this many minutes before the start time
    -- Someone who types the invite code in a ticked guild's chat (or whispers it) gets a group invite
    -- (before the group forms too). Off on a new install.
    autoInvite = false,
    inviteCode = "X",        -- was "+trial"
    -- While Invite by code is on and you lead the group, group members who have been offline this many
    -- minutes are removed from the group. Off on a new install.
    kickOffline = false,
    kickOfflineMinutes = 10,
    -- Weekly mail (EventsMail.lua): view, guild, ranks, draft, templates, reminders and the last mail
    -- sent, per guild. Filled in by Events:MailSV.
    mail = {},
}

-- Ad texts that were the default in an earlier version. A saved text still equal to one of
-- them was never changed, so it moves to the new default.
local OLD_DEFAULTS = {
    adText = { "LFM {need} for {event}{cp}. Whisper {me} for an invite!" },
    signupAdText = { "Sign up for {event}, {time}{cp}! Still open: {need}. Sign up in our Discord or whisper {me}." },
    inviteCode = { "+trial" },
}

local Invite = LibFury.Invite   -- Auto invite lives in LibFury now

-- Text helpers

-- One Unicode code point as plain a-z / 0-9, or nil. Covers ASCII, the "fancy" math letters
-- Discord names often use (𝖩𝖮𝖤 is U+1D5A9...) and full-width letters.
local function AsciiFor(cp)
    if (cp >= 48 and cp <= 57) or (cp >= 97 and cp <= 122) then return string.char(cp) end
    if cp >= 65 and cp <= 90 then return string.char(cp + 32) end
    if cp >= 0x1D400 and cp <= 0x1D6A3 then return string.char(97 + ((cp - 0x1D400) % 52) % 26) end
    if cp >= 0x1D7CE and cp <= 0x1D7FF then return string.char(48 + (cp - 0x1D7CE) % 10) end
    if cp >= 0xFF21 and cp <= 0xFF3A then return string.char(97 + cp - 0xFF21) end
    if cp >= 0xFF41 and cp <= 0xFF5A then return string.char(97 + cp - 0xFF41) end
    if cp >= 0xFF10 and cp <= 0xFF19 then return string.char(48 + cp - 0xFF10) end
    return nil
end

-- "Marth Wolf" -> "marthwolf", "@Bmguyen18458" -> "bmguyen18458", "𝖩𝖮𝖤𝖲𝖲𝖠𝖭" -> "joessan". Used to
-- compare Discord names with account names. Each name's answer is remembered. A name always gives the
-- same answer, so nothing can go stale.
local normSeen, normCount = {}, 0
local function Norm(text)
    local s = tostring(text or "")
    local seen = normSeen[s]
    if seen then return seen end
    local out, i, n = {}, 1, #s
    while i <= n do
        local c = s:byte(i)
        local cp, len
        if c < 0x80 then
            cp, len = c, 1
        elseif c >= 0xF0 then
            cp = (c % 8) * 262144 + ((s:byte(i + 1) or 128) % 64) * 4096 + ((s:byte(i + 2) or 128) % 64) * 64 + (
                (s:byte(i + 3) or 128) % 64)
            len = 4
        elseif c >= 0xE0 then
            cp = (c % 16) * 4096 + ((s:byte(i + 1) or 128) % 64) * 64 + ((s:byte(i + 2) or 128) % 64)
            len = 3
        elseif c >= 0xC0 then
            cp = (c % 32) * 64 + ((s:byte(i + 1) or 128) % 64)
            len = 2
        else
            cp, len = 0, 1
        end
        local ch = AsciiFor(cp)
        if ch then out[#out + 1] = ch end
        i = i + len
    end
    local result = table.concat(out)
    if normCount >= 20000 then normSeen, normCount = {}, 0 end   -- a cap, so it can't grow forever
    normSeen[s], normCount = result, normCount + 1
    return result
end
Events.Norm = Norm

-- Drops characters the game font can't show (emoji and other 4-byte characters).
local function Printable(text)
    return (tostring(text or ""):gsub("[\240-\244][\128-\191][\128-\191][\128-\191]", ""))
end

-- Symbols of three bytes that the game font draws as an empty box: crossed swords, warning sign, star,
-- check mark, clock and the like, and the invisible marks that come with emoji.
local NO_GLYPH = { "\226[\140-\143][\128-\191]", "\226[\152-\158][\128-\191]", "\226[\172-\175][\128-\191]",
    "\226\128[\139-\141]", "\226\131\163", "\239\184[\128-\143]" }

-- Text from Discord as the game can draw it. Only for the screen, chat and mail in the game: what goes
-- back to Discord keeps its symbols.
function Events.Shown(text)
    local before = tostring(text or "")
    local shown = Printable(before):gsub("\226\128\145", "-")   -- a hyphen that forbids a line break
    for _, symbol in ipairs(NO_GLYPH) do shown = shown:gsub(symbol, "") end
    if shown == before then return before end
    -- The spaces that stood around a symbol.
    return (shown:gsub("  +", " "):gsub("\n ", "\n"):gsub(" \n", "\n"):gsub("^ ", ""):gsub(" $", ""))
end

-- A title or a name the same way. One made of symbols only stays as it is.
function Events.ShownName(text)
    local shown = Events.Shown(text)
    return shown ~= "" and shown or text
end

local function Fill(template, values)
    return (tostring(template or ""):gsub("{(%w+)}", function(key)
        local value = values[key]
        if value == nil then return "{" .. key .. "}" end
        return tostring(value)
    end))
end

-- The CP requirement in a text: "600 CP", "600cp", "CP 600", "CP: 1800+". 0 when none.
function Events.FindCP(text)
    local plain = " " .. tostring(text or ""):gsub("[\128-\255]+", " ") .. " "
    for number, after in plain:gmatch("(%d+)%s*[Cc][Pp](.)") do
        if not after:find("%a") then return tonumber(number) end
    end
    for before, number in plain:gmatch("(.)[Cc][Pp]%s*:?%s*(%d+)") do
        if not before:find("%a") then return tonumber(number) end
    end
    return 0
end

-- Settings and lifecycle

function Events:Initialize(sv)
    self.sv = sv
    -- Auto invite moved to LibFury (it starts turned off at every login there). These were only on for
    -- a run; the settings below are handed over once by InitInvite.
    sv.autoInvite, sv.codeSize, sv.codeDynamic = nil, nil, nil
    for key, olds in pairs(OLD_DEFAULTS) do
        local was = {}
        for _, old in ipairs(olds) do was[old] = true end
        if sv[key] ~= nil and was[sv[key]] then sv[key] = Events.defaults[key] end
    end
    self:RegisterTab()
    SCENE_MANAGER:RegisterTopLevel(FurysGuildToolset_EventsInput, false)
    -- A button that opens the calendar, for windows that ask for a date and time.
    self.inputPick = GT.Theme.Button("FurysGuildToolset_EventsInputPick", FurysGuildToolset_EventsInput,
        GetString(SI_FURYSGUILDTOOLSET_PICK_ON_A_CALENDAR),
        function() if self.input and self.input.pick then self.input.pick() end end,
        GetString(SI_FURYSGUILDTOOLSET_OPENS_A_CALENDAR_TO_CLICK_THE))
    self.inputPick:SetDimensions(210, 28)
    self.inputPick:SetAnchor(BOTTOMLEFT, FurysGuildToolset_EventsInput, BOTTOMLEFT, 16, -14)
    self.inputPick:SetHidden(true)
    FurysGuildToolset_EventsInputTextBox:SetMaxInputChars(MAX_PASTE)
    FurysGuildToolset_EventsInputTextBox:SetMultiLine(true)
    FurysGuildToolset_EventsInputTextBox:SetNewLineEnabled(true)
    self:RegisterWatch()
    self:InitInvite()
    self:InitializeMail()   -- Weekly mail (EventsMail.lua)
end

-- Group and online changes refresh the tab while it's showing. Only while the feature is on.
local WATCH_EVENTS = {
    EVENT_GROUP_MEMBER_JOINED, EVENT_GROUP_MEMBER_LEFT, EVENT_GROUP_MEMBER_ROLE_CHANGED, EVENT_GROUP_UPDATE,
    EVENT_GROUP_MEMBER_CONNECTED_STATUS, EVENT_GUILD_MEMBER_PLAYER_STATUS_CHANGED, EVENT_FRIEND_PLAYER_STATUS_CHANGED,
}

function Events:RegisterWatch()
    -- The Group Finder listing answer, only while Events is turned on.
    if self.sv.enabled then
        EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_EventsListing", EVENT_GROUP_FINDER_CREATE_GROUP_LISTING_RESULT,
            function(_, result) self:OnListingResult(result) end)
    else
        EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_EventsListing", EVENT_GROUP_FINDER_CREATE_GROUP_LISTING_RESULT)
    end
    for i, event in ipairs(WATCH_EVENTS) do
        local name = "FurysGuildToolset_EventsWatch" .. i
        EVENT_MANAGER:UnregisterForEvent(name, event)
        if self.sv.enabled then
            EVENT_MANAGER:RegisterForEvent(name, event, function() self:QueueRefresh() end)
        end
    end
end

function Events:QueueRefresh()
    if self.refreshQueued then return end
    self.refreshQueued = true
    zo_callLater(function()
        self.refreshQueued = false
        if GT.Report.currentTab == "events" then GT.Report:RefreshIfShown() end
    end, REFRESH_DELAY_MS)
end

function Events:SetEnabled(on)
    self.sv.enabled = on
    self:RegisterWatch()
    Invite:HostChanged()
    self:RegisterMailReminder()
    GT.Report:RefreshIfShown()
end

-- For the other events files.
Events.CHAT_EVENT_NAME, Events.ROLE_OF_KIND = CHAT_EVENT_NAME, ROLE_OF_KIND
Events.TRIAL_ALIASES, Events.Printable, Events.Fill = TRIAL_ALIASES, Printable, Fill
