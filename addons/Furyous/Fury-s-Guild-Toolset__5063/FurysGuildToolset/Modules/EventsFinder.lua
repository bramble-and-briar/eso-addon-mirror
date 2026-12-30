-- Events, Group Finder: fills in a listing from the sheet.

local GT = FurysGuildToolset
local U = GT.Util
local Events = GT.Events
local Trimmed = LibFury.Text.Trimmed
local ROLE_OF_KIND, NEED_WORDS, TRIAL_ALIASES = Events.ROLE_OF_KIND, Events.NEED_WORDS, Events.TRIAL_ALIASES
local Norm, Printable = Events.Norm, Events.Printable

local DRAFT = GROUP_FINDER_GROUP_LISTING_USER_TYPE_GROUP_LISTING_DRAFT

-- Picks the trial in the Group Finder that the post names (full name, or vSS / nSS style short names),
-- Veteran unless the post says normal. Sets the draft's category and options. Returns "Sunspire
-- (Normal)" or nil when no trial is named.
function Events.WantsVeteran(ev)
    local text = zo_strlower(ev.title .. "\n" .. table.concat(ev.desc, "\n"))
    -- Plain ifs: in game "(find(...) or ...) and true or false" gave a number.
    local veteran = true
    if text:find("normal", 1, true) then veteran = false end
    local aliases = {}
    for word in text:gmatch("%a+") do
        local prefix, rest = word:sub(1, 1), word:sub(2)
        if (prefix == "v" or prefix == "n") and TRIAL_ALIASES[rest] then
            aliases[#aliases + 1] = TRIAL_ALIASES[rest]
            if prefix == "n" then veteran = false end
        elseif #word >= 3 and TRIAL_ALIASES[word] then
            aliases[#aliases + 1] = TRIAL_ALIASES[word]
        end
    end
    return veteran, aliases
end

function Events:PickTrial(ev)
    local text = zo_strlower(ev.title .. "\n" .. table.concat(ev.desc, "\n"))
    local flat = Norm(text)
    local veteran, aliases = Events.WantsVeteran(ev)

    SetGroupFinderUserTypeGroupListingCategory(DRAFT, GROUP_FINDER_CATEGORY_TRIAL)
    UpdateGroupFinderUserTypeGroupListingOptions(DRAFT)
    -- Trials list the difficulty as the first choice (Normal, Veteran) and the trial second.
    local numDifficulties = GetGroupFinderUserTypeGroupListingNumPrimaryOptions(DRAFT)
    local difficulty = (veteran and numDifficulties >= 2) and 2 or 1
    -- The game's own words for Veteran and Normal, so it works in every game language.
    local wanted = zo_strlower(GetString(veteran and SI_DUNGEONDIFFICULTY2 or SI_DUNGEONDIFFICULTY1))
    for i = 1, numDifficulties do
        local name = zo_strlower(GetGroupFinderUserTypeGroupListingPrimaryOptionByIndex(DRAFT, i))
        if wanted ~= "" and name:find(wanted, 1, true) then difficulty = i end
    end
    -- The trial list needs an options update after the difficulty (without it found no trial). The
    -- difficulty is set again after the trial in case the update changed it.
    SetGroupFinderUserTypeGroupListingPrimaryOption(DRAFT, difficulty)
    UpdateGroupFinderUserTypeGroupListingOptions(DRAFT)
    self.listingDifficulty = difficulty

    local options = {}
    for i = 1, GetGroupFinderUserTypeGroupListingNumSecondaryOptions(DRAFT) do
        local name = GetGroupFinderUserTypeGroupListingSecondaryOptionByIndex(DRAFT, i)
        options[i] = { name = name, key = Norm((name:gsub("%b()", ""))) }
    end
    local pick
    for i, option in ipairs(options) do
        if not pick and #option.key >= 4 and flat:find(option.key, 1, true) then pick = i end
    end
    for _, alias in ipairs(aliases) do
        for i, option in ipairs(options) do
            if not pick and option.key:find(alias, 1, true) then pick = i end
        end
    end
    if not pick then return nil end
    SetGroupFinderUserTypeGroupListingSecondaryOption(DRAFT, pick)
    local _, difficultySet = GetGroupFinderUserTypeGroupListingPrimaryOptionByIndex(DRAFT, difficulty)
    if not difficultySet then
        SetGroupFinderUserTypeGroupListingPrimaryOption(DRAFT, difficulty)
        SetGroupFinderUserTypeGroupListingSecondaryOption(DRAFT, pick)
    end
    local primary = GetGroupFinderUserTypeGroupListingPrimaryOptionByIndex(DRAFT, difficulty)
    return string.format("%s (%s)", options[pick].name, primary ~= "" and primary
        or (veteran and (GetString(SI_DUNGEONDIFFICULTY2)) or GetString(SI_DUNGEONDIFFICULTY1)))
end

-- Players per role for the listing: the whole group, not the open slots. The Group Finder shows itself
-- who is there and what's still needed. Each role is the limit of its sign-up section; a trial with no
-- limit for a role gets 2 tanks, 2 healers, 8 DPS.
local TRIAL_ROLES = { tank = 2, heal = 2, dps = 8 }
function Events:ListingRoles(state, isTrial)
    local numRoles = GetGroupFinderUserTypeGroupListingNumRoles(DRAFT)
    local limit = {}
    for _, section in ipairs(state.ev.sections) do
        if ROLE_OF_KIND[section.kind] and section.max then
            limit[section.kind] = (limit[section.kind] or 0) + section.max
        end
    end
    if not isTrial and next(limit) == nil then return nil, numRoles end
    local desired, total = {}, 0
    for kind, role in pairs(ROLE_OF_KIND) do
        local want = limit[kind] or (isTrial and TRIAL_ROLES[kind]) or 0
        desired[role] = math.max(want, GetGroupFinderUserTypeGroupListingAttainedRoleCount(DRAFT, role))
        total = total + desired[role]
    end
    for _, role in ipairs({ LFG_ROLE_DPS, LFG_ROLE_HEAL, LFG_ROLE_TANK }) do
        local floor = GetGroupFinderUserTypeGroupListingAttainedRoleCount(DRAFT, role)
        while total > numRoles and desired[role] > floor do
            desired[role] = desired[role] - 1
            total = total - 1
        end
    end
    return desired, numRoles
end

-- The trial's playstyle from the post: "trainer" or "training" is Educational, "zerg" or "loot run" is
-- Speed Run, anything else Standard. Picked by the game's own names for the playstyles. Returns the
-- playstyle value and its name.
function Events:PickPlaystyle(ev)
    local text = zo_strlower(ev.title .. "\n" .. table.concat(ev.desc, "\n"))
    local want = "standard"
    if text:find("trainer") or text:find("training") then
        want = "educat"
    elseif text:find("zerg") or text:find("loot%s*run") then
        want = "speed"
    end
    for flag in ZO_FlagHelpers.FlagIterator(GROUP_FINDER_PLAYSTYLE_ITERATION_BEGIN, GROUP_FINDER_PLAYSTYLE_ITERATION_END) do
        local name = GetString("SI_GROUPFINDERPLAYSTYLE", flag)
        if zo_strlower(name):find(want, 1, true) then return flag, name end
    end
    return nil
end

-- "2 tanks, 2 healers, 8 DPS" for the listing's roles.
local function RolesText(desired)
    local parts = {}
    for _, kind in ipairs({ "tank", "heal", "dps" }) do
        local n = desired[ROLE_OF_KIND[kind]]
        parts[#parts + 1] = string.format("%d %s", n, NEED_WORDS[kind][n == 1 and 1 or 2])
    end
    return table.concat(parts, ", ")
end

-- Voice: a post with "learn" in it needs voice chat. The listing ticks Voice Chat Required and says
-- VOICE REQUIRED in the title and the description.
local VOICE = "VOICE REQUIRED"
local function NeedsVoice(ev)
    return zo_strlower(ev.title .. "\n" .. table.concat(ev.desc, "\n")):find("learn") ~= nil
end

-- The listing's description: the description from the sesh post. The Group Finder shows the roles
-- filled and needed itself. Paragraphs are joined; a list of short lines becomes "a, b, c"; a line
-- like "THERE ARE REQUIREMENTS" takes the list under it ("...: a, b").
function Events:ListingDescription(state)
    local ev = state.ev
    local paragraphs, current = {}, {}
    for _, line in ipairs(ev.desc) do
        line = Trimmed(Events.Shown(line))
        if line == "" then
            if #current > 0 then paragraphs[#paragraphs + 1] = current; current = {} end
        else
            current[#current + 1] = line
        end
    end
    if #current > 0 then paragraphs[#paragraphs + 1] = current end
    local first = paragraphs[1]
    if first and #first == 1 and first[1] == first[1]:upper() and first[1]:find("%a") then
        table.remove(paragraphs, 1)
    end

    local parts = {}
    local i = 1
    while i <= #paragraphs do
        local text = table.concat(paragraphs[i], ", ")
        local nextOne = paragraphs[i + 1]
        if #paragraphs[i] == 1 and nextOne and text:find(":$") then
            text = text .. " " .. table.concat(nextOne, ", ")
            i = i + 1
        elseif #paragraphs[i] == 1 and nextOne and zo_strlower(text):find("requir") and not text:find("[%.!%?]$") then
            text = text .. ": " .. table.concat(nextOne, ", ")
            i = i + 1
        end
        if not text:find("[%.!%?]$") then text = text .. "." end
        parts[#parts + 1] = text
        i = i + 1
    end
    local description = table.concat(parts, " ")
    local max = GROUP_FINDER_GROUP_LISTING_DESCRIPTION_MAX_LENGTH
    local voice = NeedsVoice(ev) and (VOICE .. ". ") or ""
    max = max - #voice
    local head = LibFury.Cut(description, max)
    if head ~= description then
        -- Cut after the last sentence or list item that fits; at a word if that leaves too little.
        local cut = head:match("^(.*[%.!%?,])%s")
            or ((#description == #head + 1 or description:sub(#head + 1, #head + 1) == " ") and head:match("^(.*[%.!%?,])$"))
        if not cut or #cut < #head / 2 then cut = description:sub(1, #head + 1):match("^(.*)%s") or head end
        description = Trimmed(cut):gsub("[,:;]$", "")
    end
    return voice .. description
end

-- A title the Group Finder takes: letters and spaces only (digits, emoji and symbols become spaces), single
-- spaces, cut at a word to the length limit, ending with a letter. The game allows "four hyphens, apostrophes,
-- or spaces at most" in a title, so five words. Too many words: day names go first, then words from the end.
local MAX_TITLE_WORDS = 5
local DAY_NAMES = { monday = true, tuesday = true, wednesday = true, thursday = true, friday = true, saturday = true, sunday = true }
local function FitWords(title, maxWords)
    local words = {}
    for word in title:gmatch("%S+") do words[#words + 1] = word end
    for i = #words, 1, -1 do
        if #words > maxWords and DAY_NAMES[zo_strlower(words[i])] then table.remove(words, i) end
    end
    while #words > maxWords do table.remove(words) end
    return table.concat(words, " ")
end

local function CleanTitle(text, max, maxWords)
    local title = Printable(text):gsub("[^%a%s]", " "):gsub("%s+", " ")
    title = FitWords(Trimmed(title), maxWords or MAX_TITLE_WORDS)
    max = max or GROUP_FINDER_GROUP_LISTING_TITLE_MAX_LENGTH
    if #title > max then
        local cut = title:sub(1, max + 1):match("^(.*)%s") or title:sub(1, max)
        title = Trimmed(cut)
    end
    return (title:gsub("[^%a]+$", ""))
end

local function WithVoiceTitle(title)
    if title:find(VOICE, 1, true) then return title end
    local base = CleanTitle(title, GROUP_FINDER_GROUP_LISTING_TITLE_MAX_LENGTH - #VOICE - 1, MAX_TITLE_WORDS - 2)
    return base ~= "" and (base .. " " .. VOICE) or VOICE
end

-- Text cut at a word to max characters.
local function CutAtWord(text, max)
    local head = LibFury.Cut(text, max)
    if head == text then return text end
    return Trimmed(text:sub(1, #head + 1):match("^(.*)%s") or head)
end

local function TitleOK(title)
    return title ~= "" and #title <= GROUP_FINDER_GROUP_LISTING_TITLE_MAX_LENGTH
        and #{ IsValidGroupFinderListingTitle(title) } == 0   -- count violations like ZOS does (select("#") counted a nil return as one)
end

function Events:AskListing()
    local state = self:State()
    if not state then U.Print(GetString(SI_FURYSGUILDTOOLSET_PASTE_A_SIGN_UP_SHEET_FIRST)); return end
    if HasGroupListingForUserType(GROUP_FINDER_GROUP_LISTING_USER_TYPE_CREATED_GROUP_LISTING) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_ALREADY_HAVE_A_GROUP_FINDER))
        return
    end
    if not IsUnitSoloOrGroupLeader("player") then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_ONLY_THE_GROUP_LEADER_CAN_CREATE))
        return
    end
    local ev = state.ev
    local trial = self:PickTrial(ev)
    if not trial then SetGroupFinderUserTypeGroupListingCategory(DRAFT, GROUP_FINDER_CATEGORY_CUSTOM) end
    local description = self:ListingDescription(state)
    local maxDesc = GROUP_FINDER_GROUP_LISTING_DESCRIPTION_MAX_LENGTH
    description = LibFury.Cut(description, maxDesc)
    local roles = self:ListingRoles(state, trial ~= nil)
    local _, playstyle = self:PickPlaystyle(ev)
    if trial and playstyle then trial = trial .. ", " .. playstyle end
    self:OpenInput({
        title = GetString(SI_FURYSGUILDTOOLSET_GROUP_FINDER_LISTING),
        hint = string.format(GetString(SI_FURYSGUILDTOOLSET_FIRST_LINE_THE_LISTING_S_TITLE),
            GROUP_FINDER_GROUP_LISTING_TITLE_MAX_LENGTH, maxDesc,
            trial and string.format(GetString(SI_FURYSGUILDTOOLSET_ACTIVITY_TRIAL), trial)
                or GetString(SI_FURYSGUILDTOOLSET_ACTIVITY_CUSTOM_NO_TRIAL_NAMED_IN),
            (ev.minCP or 0) > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_REQUIRES_CP), ev.minCP) or "",
            roles and string.format(GetString(SI_FURYSGUILDTOOLSET_GROUP_ROLES_THE_GROUP_FINDER_SHOWS), RolesText(roles)) or ""),
        okLabel = GetString(SI_FURYSGUILDTOOLSET_CREATE_LISTING),
        okTip = GetString(SI_FURYSGUILDTOOLSET_CREATES_THE_GROUP_FINDER_LISTING_ACCEPT),
        text = (NeedsVoice(ev) and WithVoiceTitle(ev.title) or CleanTitle(ev.title)) .. "\n" .. description,
        onOk = function(text) self:CreateListing(text) end,
    })
end

-- The Group Finder lists a trial at your own difficulty (the game's window switches it with
-- SetVeteranDifficulty when you pick Normal or Veteran), so switch it the same way and create the
-- listing once the game says it changed (or after 3 seconds).
function Events:SwitchDifficultyThen(veteran, fn)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_SWITCHING_YOUR_DIFFICULTY_TO_FOR_THE), veteran and (GetString(SI_DUNGEONDIFFICULTY2))
        or GetString(SI_DUNGEONDIFFICULTY1))
    local done = false
    local function Go()
        if done then return end
        done = true
        EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_EventsDifficulty", EVENT_VETERAN_DIFFICULTY_CHANGED)
        EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_EventsDifficulty", EVENT_GROUP_VETERAN_DIFFICULTY_CHANGED)
        fn()
    end
    local function Later() zo_callLater(Go, 300) end
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_EventsDifficulty", EVENT_VETERAN_DIFFICULTY_CHANGED, Later)
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_EventsDifficulty", EVENT_GROUP_VETERAN_DIFFICULTY_CHANGED, Later)
    zo_callLater(Go, 3000)
    SetVeteranDifficulty(veteran)
end

-- "Veteran" or "Normal": the group's difficulty, or yours when you are solo.
function Events.YourDifficulty()
    local veteran
    if IsUnitGrouped("player") then
        veteran = IsGroupUsingVeteranDifficulty()
    else
        veteran = IsUnitUsingVeteranDifficulty("player")
    end
    return veteran and "Veteran" or "Normal"
end

-- Tidies the title instead of refusing it: digits and symbols out, cut to the limit. If the game still
-- won't take it, falls back to the event's name, then the trial's. Returns the title (nil when the game
-- takes none of them) and the first one it refused.
local function ListingTitle(ev, typed, voice, pickedTrial)
    local names = { typed, CleanTitle(typed), CleanTitle(ev.title) }
    local title, refused
    local function Try(candidate)
        if title or candidate == "" then return end
        if TitleOK(candidate) then
            title = candidate
        elseif not refused then
            refused = candidate
        end
    end
    if voice then for _, name in ipairs(names) do Try(WithVoiceTitle(name)) end end
    for _, name in ipairs(names) do Try(name) end
    if pickedTrial then
        if voice then Try(WithVoiceTitle(CleanTitle(pickedTrial))) end
        Try(CleanTitle(pickedTrial))
    end
    return title, refused
end

-- A chat line when the title is not the one you typed, or "voice required" didn't fit in it.
local function SayTitle(title, typed, voice, refused)
    if title ~= typed then
        local why = string.format(GetString(SI_FURYSGUILDTOOLSET_THE_GROUP_FINDER_TAKES_LETTERS_AND), MAX_TITLE_WORDS,
            GROUP_FINDER_GROUP_LISTING_TITLE_MAX_LENGTH)
        if refused and #refused <= GROUP_FINDER_GROUP_LISTING_TITLE_MAX_LENGTH then
            why = string.format(GetString(SI_FURYSGUILDTOOLSET_THE_GAME_REFUSED), refused,
                ZO_GroupFinder_GetGroupTitleViolationString(refused))
        end
        U.Print(GetString(SI_FURYSGUILDTOOLSET_TITLE_CHANGED_TO), title, why)
    elseif voice and not title:find(VOICE, 1, true) and refused then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_DIDN_T_FIT_IN_THE_TITLE),
            VOICE, refused, #refused > GROUP_FINDER_GROUP_LISTING_TITLE_MAX_LENGTH and (GetString(SI_FURYSGUILDTOOLSET_TOO_LONG_2))
                or ZO_GroupFinder_GetGroupTitleViolationString(refused))
    end
end

-- Custom listings pick a size: the smallest that fits everyone the post asks for.
local function PickCustomSize(ev, groupCount)
    local wanted = 0
    for _, section in ipairs(ev.sections) do
        if section.kind ~= "standby" and section.kind ~= "out" then
            wanted = wanted + (section.max or #section.people)
        end
    end
    wanted = math.max(wanted, groupCount + 1)
    for size = GetGroupFinderUserTypeGroupSizeIterationBegin(DRAFT), GetGroupFinderUserTypeGroupSizeIterationEnd(DRAFT) do
        SetGroupFinderUserTypeGroupListingGroupSize(DRAFT, size)
        if GetGroupFinderUserTypeGroupListingNumRoles(DRAFT) >= wanted then break end
    end
end

local function SetListingRoles(desired, numRoles)
    SetGroupFinderUserTypeGroupListingEnforceRoles(DRAFT, desired ~= nil)
    if desired then
        local total = 0
        for _, role in ipairs({ LFG_ROLE_TANK, LFG_ROLE_HEAL, LFG_ROLE_DPS }) do
            SetGroupFinderUserTypeGroupListingRoleCount(DRAFT, role, desired[role])
            total = total + desired[role]
        end
        SetGroupFinderUserTypeGroupListingRoleCount(DRAFT, LFG_ROLE_INVALID, math.max(0, numRoles - total))
    end
end

-- Ticks the box first, then the points, the same order as the game's own window (points set before the box
-- didn't stick in game). Capped like the game's window caps it. Returns the points set.
local function SetListingCP(minCP)
    SetGroupFinderUserTypeGroupListingRequiresChampion(DRAFT, minCP > 0)
    if minCP > 0 then
        local maxCP = GetMaxSpendableChampionPointsInAttribute() * GetNumChampionDisciplines()
        if minCP > maxCP then minCP = maxCP end
        SetGroupFinderUserTypeGroupListingChampionPoints(DRAFT, minCP)
        local ticked = DoesGroupFinderUserTypeGroupListingRequireChampion(DRAFT)
        local points = GetGroupFinderCreateGroupListingChampionPoints(DRAFT)
        if not ticked or points ~= minCP then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_GAME_DIDN_T_TAKE_THE),
                minCP, ticked and tostring(points) or GetString(SI_FURYSGUILDTOOLSET_NONE))
        end
    end
    return minCP
end

-- What the chat line says about the listing. Keeps the difficulty's name for OnListingResult.
function Events:ListingDetails(trial, minCP)
    local details = { minCP > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_CP_5), minCP)
        or GetString(SI_FURYSGUILDTOOLSET_NO_CP_REQUIREMENT_IN_THE_POST) }
    if trial then
        local primaryText, secondaryText = GetGroupFinderUserTypeGroupListingOptionsSelectionText(DRAFT)
        table.insert(details, 1,
            string.format(GetString(SI_FURYSGUILDTOOLSET_POST_LISTING_YOUR_DIFFICULTY), trial, primaryText, secondaryText,
                Events.YourDifficulty()))
        self.listingDifficultyName = (GetGroupFinderUserTypeGroupListingPrimaryOptionByIndex(DRAFT, self.listingDifficulty))
    else
        table.insert(details, 1, GetString(SI_FURYSGUILDTOOLSET_NO_TRIAL_FOUND_IN_THE_POST))
    end
    return details
end

function Events:CreateListing(text, switched)
    local state = self:State()
    if not state then return end
    local ev = state.ev
    if not switched and self:PickTrial(ev) then
        local veteran = Events.WantsVeteran(ev)
        if (Events.YourDifficulty() == "Veteran") ~= veteran then
            self:SwitchDifficultyThen(veteran, function() self:CreateListing(text, true) end)
            return
        end
    end
    local typed, description = text:match("^([^\n]*)\n?(.*)$")
    typed = Trimmed(typed)
    description = LibFury.Cut(Trimmed(description), GROUP_FINDER_GROUP_LISTING_DESCRIPTION_MAX_LENGTH)
    local voice = NeedsVoice(ev)
    local pickedTrial = self:PickTrial(ev)
    local title, refused = ListingTitle(ev, typed, voice, pickedTrial)
    if voice and not description:find(VOICE, 1, true) then
        description = VOICE .. ". " .. CutAtWord(description, GROUP_FINDER_GROUP_LISTING_DESCRIPTION_MAX_LENGTH - #VOICE - 2)
    end
    if not title then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_GROUP_FINDER_WON_T_TAKE), typed, ZO_GroupFinder_GetGroupTitleViolationString(typed))
        return
    end
    SayTitle(title, typed, voice, refused)
    local trial = self:PickTrial(ev)
    if not trial then
        SetGroupFinderUserTypeGroupListingCategory(DRAFT, GROUP_FINDER_CATEGORY_CUSTOM)
        UpdateGroupFinderUserTypeGroupListingOptions(DRAFT)
        PickCustomSize(ev, state.groupCount)
    end
    if trial then
        local playstyle = self:PickPlaystyle(ev)
        if playstyle then SetGroupFinderUserTypeGroupListingPlaystyle(DRAFT, playstyle) end
    end
    SetGroupFinderUserTypeGroupListingRequiresVOIP(DRAFT, voice)
    SetGroupFinderUserTypeGroupListingTitle(DRAFT, title)
    SetGroupFinderUserTypeGroupListingDescription(DRAFT, description)
    SetListingRoles(self:ListingRoles(state, trial ~= nil))
    -- CP last, as in the game's own window.
    local minCP = SetListingCP(ev.minCP or 0)
    self.listingPending = true
    self.listingCP = minCP
    self.listingTrial = trial ~= nil
    RequestCreateGroupListing()
    local details = self:ListingDetails(trial, minCP)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_ASKING_THE_GAME_TO_CREATE_THE), title, table.concat(details, "; "))
end

function Events:OnListingResult(result)
    if not self.listingPending then return end
    self.listingPending = false
    if result == GROUP_FINDER_ACTION_RESULT_SUCCESS then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_GROUP_FINDER_LISTING_IS_UP))
        local created = GROUP_FINDER_GROUP_LISTING_USER_TYPE_CREATED_GROUP_LISTING
        if (self.listingCP or 0) > 0 and not DoesGroupFinderUserTypeGroupListingRequireChampion(created) then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_GAME_DROPPED_THE_CP_REQUIREMENT), self.listingCP)
        end
        if self.listingTrial then
            -- Compare the names: the isSet flag said no for a listing that was Veteran as asked.
            local primaryText, secondaryText = GetGroupFinderUserTypeGroupListingOptionsSelectionText(created)
            if primaryText ~= self.listingDifficultyName then
                U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_GAME_LISTED_IT_AS_NOT), primaryText, secondaryText, self.listingDifficultyName
                    or GetString(SI_FURYSGUILDTOOLSET_THE_POST_S), Events.YourDifficulty())
            end
        end
    else
        U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_GROUP_FINDER_LISTING_WASN_T), GetString("SI_GROUPFINDERACTIONRESULT", result))
    end
end
