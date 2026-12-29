-- Events, reading a sign-up sheet. Any guild's sheet, not only sesh posts.
--   Line 1 is the title (unless it's already a sign-up line).

local GT = FurysGuildToolset
local Events = GT.Events
local Trimmed = LibFury.Text.Trimmed
local Norm, Printable = Events.Norm, Events.Printable

-- A line with leading symbols (emoji, bullets) removed, for spotting headers like "Tank (1 / 2)".
local function Bare(line)
    line = Printable(line):gsub("%[%+%]", "")
    line = line:gsub("^[^%w@%(]+", "")
    return Trimmed(line)
end
local LABELS = { time = true, duration = true, ["repeat"] = true, ["repeats"] = true, ["when"] = true }

local TAGS = {
    time = "time", when = "time", start = "time", starts = "time", ["start time"] = "time", ["date and time"] = "time",
    date = "date", day = "date",
    cp = "cp", ["min cp"] = "cp", ["minimum cp"] = "cp", ["cp required"] = "cp", ["cp requirement"] = "cp", ["champion points"] = "cp",
    duration = "duration", length = "duration", ["repeat"] = "repeat", repeats = "repeat",
    leader = "leader", lead = "leader", ["raid lead"] = "leader", ["raid leader"] = "leader", host = "leader",
    ["hosted by"] = "leader", ["run by"] = "leader", organizer = "leader", organiser = "leader", contact = "leader",
    whisper = "leader", dm = "leader", msg = "leader", ping = "leader",
}

-- First word of a role name, short forms included ("MT", "GH", "DD3", "Off-Heal").
local ROLE_WORDS = {
    tank = "tank", tanks = "tank", mt = "tank", ot = "tank", maintank = "tank", offtank = "tank",
    heal = "heal", heals = "heal", healer = "heal", healers = "heal", gh = "heal", kh = "heal", offheal = "heal",
    dps = "dps", dd = "dps", dds = "dps", parse = "dps", parses = "dps", damage = "dps", mdps = "dps", rdps = "dps",
}
-- With a number after it only: "H1", "T2".
local NUMBERED_ROLE_WORDS = { h = "heal", t = "tank", d = "dps" }
-- Never roles.
local RESERVED_WORDS = {
    standby = "standby", tentative = "standby", maybe = "standby", bench = "standby", reserve = "standby",
    reserves = "standby", backup = "standby", backups = "standby", fill = "standby", fills = "standby",
    filler = "standby", fillers = "standby", late = "standby", sub = "standby", subs = "standby",
    absent = "out", declined = "out", decline = "out",
    -- Sesh's "Waitlisted (3)" under a role column is that role's waitlist.
    waitlist = "standby", waitlisted = "standby", waitlists = "standby", waiting = "standby",
}
local SIDE_WORDS = { l = true, r = true, left = true, right = true }

local function LabelWords(label)
    local text = Printable(label):gsub("%b()", " "):gsub("%b[]", " ")
    local words = {}
    for word in text:gmatch("[%w%-']+") do
        if word:find("%w") then words[#words + 1] = word end
    end
    return words
end

-- "R Plar (MA/PA)" -> "Plar": the role name without side markers, numbers and notes.
local function CleanLabel(label)
    local words = {}
    for _, word in ipairs(LabelWords(label)) do
        if not SIDE_WORDS[zo_strlower(word)] and not word:match("^%d+$") then words[#words + 1] = word end
    end
    local text = table.concat(words, " ")
    if #text > 30 then text = text:sub(1, 30) end
    return text
end

-- The kind of a role name: "tank", "heal", "dps", "standby", "out", or nil for the sheet's own
-- roles. Also the section name to show ("DD" for "DD3", "MT", "Plar").
local function RoleOf(label)
    local words = LabelWords(label)
    for _, word in ipairs(words) do
        local reserved = RESERVED_WORDS[zo_strlower(word)]
        if reserved then return reserved, word end
    end
    local i = 1
    while words[i] and (SIDE_WORDS[zo_strlower(words[i])] or words[i]:match("^%d+$")) do i = i + 1 end
    local word = words[i]
    if word then
        local stem, digits = zo_strlower(word):gsub("[%-']", ""):match("^(%a+)(%d*)$")
        local kind = stem and (ROLE_WORDS[stem] or (digits ~= "" and NUMBERED_ROLE_WORDS[stem]))
        if kind then return kind, (word:gsub("%d+$", "")) end
    end
    local low = zo_strlower(table.concat(words, " "))
    if low:find("tank") then return "tank", CleanLabel(label) end
    if low:find("heal") then return "heal", CleanLabel(label) end
    if low:find("dps") then return "dps", CleanLabel(label) end
    return nil
end

-- A sesh-style section name's kind ("Tanks", "Damage Dealers", "Can't make it").
local function KindOf(name)
    local kind = RoleOf(name)
    if kind then return kind end
    local low = zo_strlower(name)
    if low:find("^dd") or low:find("damage") then return "dps" end
    if low:find("standby") or low:find("wait") or low:find("bench") or low:find("reserve") or low:find("tentative") or low:find("maybe")
        or low:find("backup") or low:find("fill") then return "standby" end
    if low:find("absent") or low:find("declin") or low:find("can'?t") or low:find("cannot") or low:find("not ")
        or low == "no" then return "out" end
    return "any"
end

local BARE_HEADERS = {
    standby = true, bench = true, reserve = true, reserves = true, tentative = true, maybe = true,
    late = true, backup = true, backups = true, absent = true, declined = true, fills = true,
    waitlist = true, waitlisted = true, waiting = true,
    -- Classes and other events with no roles, just sign-ups.
    attending = true, attendees = true,
}

-- "Tank (1 / 2)" -> "Tank", 1, 2. "Attendees (4)" -> "Attendees", 4, nil. "Tanks:" -> "Tanks".
-- Otherwise nil.
local function Header(line)
    local bare = Bare(line)
    local name, count, max = bare:match("^(.-)%s*%(%s*(%d+)%s*/%s*(%d+)%s*%)$")
    if not name then
        name, count = bare:match("^(.-)%s*%(%s*(%d+)%s*%)$")
    end
    if not name then
        local plain = zo_strtrim((bare:gsub(":$", "")))
        -- Sesh leaves the count off an empty section at the end ("Standby").
        if BARE_HEADERS[zo_strlower(plain)] then return plain, nil, nil end
        -- "Tanks:" alone on a line, names below.
        if bare:find(":$") and #plain <= 20 and RoleOf(plain) then return plain, nil, nil end
        return nil
    end
    if name == "" or #name > 40 or not name:find("%a") then return nil end
    return name, tonumber(count), max and tonumber(max) or nil
end

-- "Time: Sat 8 PM CT" -> "time", "Sat 8 PM CT". nil when the label isn't a known tag.
local function Tag(line)
    local label, value = Bare(line):match("^([^:]-)%s*:%s*(.-)$")
    if not label then return nil end
    local tag = TAGS[zo_strlower(Trimmed(label:gsub("%*", "")))]
    if not tag then return nil end
    return tag, Trimmed(Printable(value):gsub("%*", ""))
end

local PRONOUNS = {
    he = true, him = true, his = true, she = true, her = true, hers = true, they = true, them = true,
    theirs = true, it = true, its = true, xe = true, xem = true, ze = true, zir = true, any = true, all = true,
}
local function IsPronouns(parens)
    local inner = zo_strlower(parens:sub(2, -2))
    local any = false
    for word in inner:gmatch("[^/%s]+") do
        if not PRONOUNS[word] then return false end
        any = true
    end
    return any and inner:find("/") ~= nil
end

-- "Furyous" -> { raw =, base = "Furyous", nick = "Albert", key = "furyous" } "@The Last Minute
-- (@MinuteHook)" -> account = "@MinuteHook"; "[Lion]" group tags and pronouns "(he/they)" dropped;
-- "Staff | ewilliam" and "barzel or sabayor" try each part too.
local function Person(raw)
    raw = Trimmed(Printable(raw))
    raw = raw:gsub("%b[]", "")
    raw = raw:gsub("%s*%b()", function(parens) if IsPronouns(parens) then return "" end end)
    raw = Trimmed(raw:gsub("%s%s+", " "))
    raw = raw:gsub("^%d+[%.%)]%s+", "")
    raw = raw:gsub("^[%-%*]%s+", "")
    raw = Trimmed((raw:gsub("^\226\128\162%s*", "")))
    local base, nick = raw:match("^(.-)%s*%((.-)%)$")
    base = Trimmed(base or raw)
    -- "sshogrin, barcabeagle, (sho)": one sign-up whose Discord name lists several names.
    --  The first is the name, the others are tried for the account too.
    local alts = {}
    if base:find(",", 1, true) then
        local parts = {}
        for part in (base .. ","):gmatch("([^,]*),") do
            part = Trimmed(part)
            if part ~= "" then parts[#parts + 1] = part end
        end
        base = parts[1] or ""
        for i = 2, #parts do alts[#alts + 1] = Norm(parts[i]) end
    end
    if base:find("|", 1, true) then
        for part in base:gmatch("[^|]+") do alts[#alts + 1] = Norm(part) end
    end
    local low = zo_strlower(base)
    if low:find(" or ", 1, true) then
        local s = 1
        while true do
            local a, b = low:find(" or ", s, true)
            alts[#alts + 1] = Norm(base:sub(s, (a or 0) - 1))
            if not a then break end
            s = b + 1
        end
    end
    local account
    if nick and nick:match("^@[^%s]+$") then account = nick end
    local key = Norm(base)
    if key == "" then key = zo_strlower(base) end
    return { raw = raw, base = base, nick = nick and Trimmed(nick) or nil, key = key, alts = alts, account = account }
end

-- "@Revan (Cantgetright86), @Suki" -> { "@Revan (Cantgetright86)", "@Suki" }: a new name starts at
-- each @ or comma outside brackets.
local function SplitNames(text)
    local names, current, depth = {}, {}, 0
    local function Push()
        local name = Trimmed(table.concat(current))
        if name ~= "" and name:find("[%w\128-\255]") then names[#names + 1] = name end
        current = {}
    end
    for i = 1, #text do
        local c = text:sub(i, i)
        if c == "(" or c == "[" then
            depth = depth + 1
        elseif (c == ")" or c == "]") and depth > 0 then
            depth = depth - 1
        end
        if depth == 0 and c == "@" and Trimmed(table.concat(current)) ~= "" then Push() end
        if depth == 0 and c == "," then Push() else current[#current + 1] = c end
    end
    Push()
    return names
end

-- A free-form sign-up line: "MT: @Briar", "DD @Rumple", "R Plar: @Revan", or a role alone ("DD",
-- an open slot). Returns the role label, the text after it (names), and the kind (nil = the
-- sheet's own role). nil when the line isn't one.
local function RoleLine(line, afterRoles)
    if Trimmed(line):sub(1, 1) == "/" then return nil end   -- "/w @leader x"
    local text = Bare(line)
    if text == "" then return nil end
    -- "Label: names"
    local label, rest = text:match("^([^:@]-)%s*:%s*(.*)$")
    if label and label ~= "" and #label <= 40 and label:find("%a") then
        local kind = RoleOf(label)
        if rest:sub(1, 1) == "@" then
            if kind or #LabelWords(label) <= 4 then return label, rest, kind end
            return nil
        end
        if kind then return label, rest, kind end
        return nil
    end
    -- "Label @name"
    local pre, names = text:match("^([^@]-)%s*(@.*)$")
    if pre and pre ~= "" and #pre <= 40 and pre:find("%a") then
        local kind = RoleOf(pre)
        if kind or #LabelWords(pre) <= 4 then return pre, names, kind end
        return nil
    end
    -- A role alone, after other sign-up lines: an open slot ("DD", "MT (LE/PW/Naz)", "1 DD [Wama]").
    if afterRoles and not text:find("@") and #LabelWords(text) <= 4 then
        local kind = RoleOf(text)
        local words = LabelWords(text)
        local i = 1
        while words[i] and (SIDE_WORDS[zo_strlower(words[i])] or words[i]:match("^%d+$")) do i = i + 1 end
        local first = words[i] and zo_strlower(words[i]):gsub("[%-']", ""):match("^(%a+)%d*$")
        if kind and first and (ROLE_WORDS[first] or NUMBERED_ROLE_WORDS[first]) then return text, "", kind end
    end
    return nil
end

local function NextFilled(lines, from)
    for j = from, #lines do
        if lines[j] ~= "" then return j end
    end
    return nil
end

-- The value line under a sesh label (Time, Duration, Repeat).
local function SetSeshValue(ev, label, raw)
    local value = Trimmed(Printable(raw):gsub("%[%+%]", ""):gsub("%s*%(in [^%)]*%)", ""))
    if label == "time" or label == "when" then ev.time = ev.time or value
    elseif label == "duration" then ev.duration = value
    else ev.repeatText = value end
    ev.sesh = true
end

-- A section header. Sesh nests "Waitlisted (N)" under a role column, so it's the waitlist for the
-- role above it ("DPS waitlist"). Like Standby it isn't a slot: not counted as missing, not invited.
-- Standby itself is for people who can play any role.
local function MakeSection(prev, name, count, max)
    local section = { name = name, kind = KindOf(name), count = count, max = max, people = {}, lines = {} }
    if zo_strlower(name):find("wait") then
        section.kind, section.max = "standby", nil
        if prev and not prev.waitFor and prev.kind ~= "standby" and prev.kind ~= "out" then
            section.wait, section.waitFor = prev.kind, prev.name
            section.name = prev.name .. " waitlist"
        else
            section.name = "Waitlist"
        end
    elseif section.kind == "standby" then
        section.flex = true
    end
    return section
end

-- One sign-up line of a section as its parts: split at commas only when asked.
local function Parts(line, split)
    if not split then return { line } end
    local parts = {}
    for part in (line .. ","):gmatch("([^,]+),") do parts[#parts + 1] = part end
    return parts
end

local function AddPeople(sec, line, split)
    for _, part in ipairs(Parts(line, split)) do
        local person = Person(part)
        if person.base ~= "" and person.base ~= "-" then sec.people[#sec.people + 1] = person end
    end
end

-- One free-form sign-up line that counts, added to the section of its role.
local function AddSlot(ev, byName, slot)
    local kind, roleName = slot.kind, nil
    if kind then
        local _, shown = RoleOf(slot.label)
        roleName = shown
    end
    roleName = roleName or CleanLabel(slot.label)
    if roleName == "" then roleName = "Sign-up" end
    local sec = byName[zo_strlower(roleName)]
    if not sec then
        sec = { name = roleName, kind = kind or "any", people = {}, max = 0, freeform = true }
        byName[zo_strlower(roleName)] = sec
        ev.sections[#ev.sections + 1] = sec
    end
    for _, raw in ipairs(slot.names) do
        local person = Person(raw)
        if person.base ~= "" then sec.people[#sec.people + 1] = person end
    end
    sec.max = sec.max + math.max(1, #slot.names)
end

-- The free-form sign-up lines of a sheet, read into sections.
local function ReadSlots(ev, slots, blockNamed)
    local usesAt = false
    for _, slot in ipairs(slots) do
        slot.names = {}
        if slot.rest:find("@") then usesAt = true end
    end
    local anyNamed = false
    for _, slot in ipairs(slots) do
        local rest = Trimmed(slot.rest)
        if rest:find("@") then
            slot.names = SplitNames(rest:sub((rest:find("@"))))
        elseif not usesAt and rest ~= "" then
            slot.names = SplitNames(rest)
        end
        if #slot.names > 0 then
            anyNamed = true
            blockNamed[slot.block] = true
        end
    end
    -- A role word alone ("DD") is an open slot only for a role that has names elsewhere on
    -- the sheet; otherwise it's a note ("parse" under a name).
    local namedRole = {}
    for _, slot in ipairs(slots) do
        if #slot.names > 0 and slot.kind then
            local _, shown = RoleOf(slot.label)
            namedRole[zo_strlower(shown)] = true
        end
    end
    local byName = {}
    for _, slot in ipairs(slots) do
        local counts = #slot.names > 0 or not anyNamed or blockNamed[slot.block]
        if counts and #slot.names == 0 and slot.alone and anyNamed then
            local _, shown = RoleOf(slot.label)
            counts = shown ~= nil and namedRole[zo_strlower(shown)] == true
        end
        if counts then AddSlot(ev, byName, slot) end
    end
    for _, sec in ipairs(ev.sections) do
        if sec.freeform then
            if sec.kind == "standby" or sec.kind == "out" then sec.max = nil end
            sec.count = #sec.people
        end
    end
    ev.freeform = true
end

-- The line where a sesh post's description ends: its first label (Time), when a sign-up list with a
-- count follows. "Main Tank: boss control" above it is text, not a sign-up. 0 when there is no such
-- list, or when the text above names people itself ("MT: @Briar").
local function DescriptionEnd(lines, first)
    local last
    for i = first, #lines do
        if not last then
            local _, names, kind = RoleLine(lines[i], false)
            if kind and names:sub(1, 1) == "@" then return 0 end
            if LABELS[zo_strlower(Bare(lines[i]))] then last = i end
        else
            local name, count = Header(lines[i])
            local kind = count and KindOf(name)
            if kind and kind ~= "standby" and kind ~= "out" then return last end
        end
    end
    return 0
end

-- sesh: Time, Duration and Repeat are a label line followed by the value. Returns the lines that are such
-- a value.
local function SeshValues(ev, lines, first)
    local valueLine = {}
    for i = first, #lines do
        local label = zo_strlower(Bare(lines[i]))
        local j = LABELS[label] and NextFilled(lines, i + 1)
        if j then
            valueLine[j] = true
            SetSeshValue(ev, label, lines[j])
        end
    end
    return valueLine
end

-- Sorts the lines into tags, sections (into ev), description (into ev) and free-form sign-up lines.
local function ReadLines(ev, lines, start, descEnd, valueLine)
    local tags = {}
    local section             -- the sesh-style section names go into
    local seenRoles = false   -- a section or sign-up line has been read: no more description
    local slots = {}          -- free-form sign-up lines: { label, kind, names, block }
    local block, blockNamed = 1, {}
    for i = start, #lines do
        local line = lines[i]
        local bare = Bare(line)
        local name, count, max = nil, nil, nil
        if i > descEnd and not valueLine[i] and not LABELS[zo_strlower(bare)] then
            name, count, max = Header(line)
        end
        local tag, value = nil, nil
        if not name and not valueLine[i] then tag, value = Tag(line) end
        if valueLine[i] or LABELS[zo_strlower(bare)] then
            -- sesh label or its value: read above
        elseif tag then
            if value ~= "" then tags[tag] = tags[tag] or value end
        elseif name then
            section = MakeSection(section, name, count, max)
            ev.sections[#ev.sections + 1] = section
            seenRoles = true
        elseif bare == "" then
            block = block + 1
        elseif section then
            if line ~= "-" then section.lines[#section.lines + 1] = line end
        else
            local label, rest, kind = nil, nil, nil
            if i > descEnd then label, rest, kind = RoleLine(line, seenRoles) end
            if not label and not seenRoles then ev.desc[#ev.desc + 1] = Printable(line) end
            if label then
                slots[#slots + 1] = { label = label, rest = rest, kind = kind, block = block, alone = not Bare(line):find("[:@]") }
                seenRoles = true
            else
                block = block + 1   -- a heading like "Portal 1/Right Slayer" or "Chimera"
            end
        end
    end
    return tags, slots, blockNamed
end

-- What the tags say about the event ("Time: 8 PM", "Lead: @name").
local function UseTags(ev, tags)
    if tags.time then
        ev.time = tags.date and (tags.date .. " " .. tags.time) or tags.time
    elseif tags.date then
        ev.time = tags.date
    end
    ev.duration = ev.duration or tags.duration
    ev.repeatText = ev.repeatText or tags["repeat"]
    ev.leader = tags.leader
    ev.cpTag = tags.cp and Events.FindCP("CP " .. tags.cp) or nil
    if ev.cpTag == 0 then ev.cpTag = nil end
end

-- Requirements: the short lines under a line that says "required" or "requirements".
local function ReadRequirements(ev)
    local inList = false
    for _, line in ipairs(ev.desc) do
        local low = zo_strlower(line)
        if low:find("requir") then
            inList = true
        elseif inList then
            local bare = Bare(line)
            local ends = bare == "" or #bare > 40
            if ends and #ev.requirements > 0 then
                inList = false
            elseif not ends and not bare:find("%d+%s*[Cc][Pp]") then
                ev.requirements[#ev.requirements + 1] = bare
            end
        end
    end
end

-- Reads a pasted sign-up sheet. Returns the event table, or nil and a reason.
function Events.Parse(text)
    local lines = {}
    for line in (tostring(text or ""):gsub("\r", "") .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = Trimmed(line) end

    local ev = { sections = {}, desc = {}, requirements = {}, pastedAt = GetTimeStamp() }
    local first
    for i, line in ipairs(lines) do
        if Bare(line) ~= "" then first = i; break end
    end
    if not first then return nil, GetString(SI_FURYSGUILDTOOLSET_THE_TEXT_IS_EMPTY) end

    local valueLine = SeshValues(ev, lines, first)

    -- Line 1 is the title, unless it's already a sign-up line ("OT: @vamprave").
    local start = first + 1
    local descEnd = DescriptionEnd(lines, first)
    if first < descEnd then
        ev.title = Bare(lines[first])
    elseif Header(lines[first]) or RoleLine(lines[first], false) or Tag(lines[first]) then
        ev.title = "Sign-up sheet"
        start = first
    else
        ev.title = Bare(lines[first])
    end

    local tags, slots, blockNamed = ReadLines(ev, lines, start, descEnd, valueLine)

    -- sesh-style sections: one sign-up per line. A line is split at commas into several people only
    -- when the section's count says there are more people than lines ("sshogrin, barcabeagle, (sho)"
    -- is one tank in "Tank (2 / 2)").
    for _, sec in ipairs(ev.sections) do
        local split = not sec.count or #sec.lines < sec.count
        for _, line in ipairs(sec.lines) do AddPeople(sec, line, split) end
        sec.lines = nil
    end

    -- Free-form sign-up lines. When the sheet writes names with @, text after a role without
    -- an @ is a note ("DD ZK"), not a name. A block of role lines with no names at all, in a
    -- sheet that has names, is the same group again for a later boss: not counted.
    if #slots > 0 then ReadSlots(ev, slots, blockNamed) end

    if #ev.sections == 0 then
        return nil, GetString(SI_FURYSGUILDTOOLSET_NO_SIGN_UPS_FOUND_COPY_THE)
    end

    UseTags(ev, tags)

    -- CP: the CP: tag, or "160 CP", "CP 160", "CP: 1800+" in the description. No %f patterns (the game
    -- read "600 CP" as no CP), and odd spaces or symbols (Discord's non-breaking spaces, emoji) count
    -- as spaces.
    ev.minCP = ev.cpTag or Events.FindCP(table.concat(ev.desc, "\n"))

    ReadRequirements(ev)
    return ev
end
