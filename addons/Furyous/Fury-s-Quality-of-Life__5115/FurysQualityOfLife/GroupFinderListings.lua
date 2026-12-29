-- Fury's Quality of Life - Group finder window, the listings: what one of the game's listings holds,
-- its short code, marks and word filter, and whether it shows. Idea from GroupFinder+ by @Atharti
-- (credited on the ESOUI page only). Our own code, written from the game's own API.

local QOL = FurysQualityOfLife
local S = QOL.SV

local GF = {      -- what the Group finder files share
    NAME = QOL.name .. "GroupFinder",
    ROW_H = 18,
    ICON = 16,
    ROLES = { LFG_ROLE_TANK, LFG_ROLE_HEAL, LFG_ROLE_DPS },
    rows = {},              -- shown listings (data tables)
    hiddenNow = {},         -- "Hide this listing", until the next reload
    lastApply = 0,          -- when you last applied somewhere
    -- win: the window, made the first time it is needed
}
QOL.GF = GF

-- Short codes the initials would get wrong (English names; other languages use initials).
local SHORT = {
    ["cloudrest"] = "CR", ["sunspire"] = "SS", ["rockgrove"] = "RG", ["dreadsail reef"] = "DSR",
    ["kyne's aegis"] = "KA", ["sanity's edge"] = "SE", ["lucent citadel"] = "LC", ["ossein cage"] = "OC",
    ["dragonstar arena"] = "DSA", ["blackrose prison"] = "BRP", ["maelstrom arena"] = "MA",
    ["vateshran hollows"] = "VH",
}
local ROMAN = { i = "1", ii = "2", iii = "3", iv = "4" }

local stickerCache, stickerAt = nil, 0

-- Small helpers
function GF.Text(id, ...)
    if select("#", ...) > 0 then return zo_strformat(GetString(id), ...) end
    return GetString(id)
end

function GF.HasDifficulty(category)
    return category == GROUP_FINDER_CATEGORY_DUNGEON or category == GROUP_FINDER_CATEGORY_ARENA or category == GROUP_FINDER_CATEGORY_TRIAL
end

function GF.CategoryName(category)
    return GetString("SI_GROUPFINDERCATEGORY", category)
end

-- Categories in the drop-down: the game's, A-Z, without the ones ticked off in the settings.
function GF.Categories()
    local list = {}
    for category = GROUP_FINDER_CATEGORY_ITERATION_BEGIN, GROUP_FINDER_CATEGORY_ITERATION_END do
        if not S().gfSkipCat[category] then list[#list + 1] = category end
    end
    table.sort(list, function(a, b) return GF.CategoryName(a) < GF.CategoryName(b) end)
    return list
end

-- First letter of a word, also for words in other alphabets.
local function FirstChar(word)
    return string.match(word, "^[%z\1-\127\194-\244][\128-\191]*") or ""
end

-- [SE], [FG2], [HoF]: initials of the place, roman numerals as digits.
local function ShortCode(place)
    if not place or place == "" then return "" end
    local key = QOL.PledgeKey(place)
    if SHORT[key] then return SHORT[key] end
    local code = ""
    for word in string.gmatch(zo_strformat("<<1>>", place), "[^%s%-]+") do
        local lower = zo_strlower(word)
        if ROMAN[lower] and code ~= "" then
            code = code .. ROMAN[lower]
        elseif lower ~= "the" then
            local first = FirstChar(word)
            -- "of" in Halls of Fabrication
            if lower == word and #word <= 3 then
                first = zo_strlower(first)
            end
            code = code .. first
        end
    end
    return code
end

-- Word lists from the settings: "WTS, carry, selling" -> { "wts", "carry", "selling" }
local function Words(text)
    local list = {}
    for word in string.gmatch(text or "", "[^,]+") do
        word = zo_strlower(zo_strtrim(word))
        if word ~= "" then list[#list + 1] = word end
    end
    return list
end

-- A text without its color codes.
function GF.Plain(text)
    text = string.gsub(text, "|c%x%x%x%x%x%x", "")
    return (string.gsub(text, "|r", ""))
end

-- Whole words only, but "+gold" and "150k+" have no word edge at their sign. The letters beside the hit are
-- read by hand: ESO's Lua doesn't match %f, so a pattern with it never found a word in game.
local function FindsWord(text, word)
    local openStart, openEnd = not string.find(word, "^%w"), not string.find(word, "%w$")
    local first, last = string.find(text, word, 1, true)
    while first do
        local before, after = string.sub(text, first - 1, first - 1), string.sub(text, last + 1, last + 1)
        local starts = openStart or not string.find(before, "%w")
        local ends = openEnd or not string.find(after, "%w")
        if starts and ends then return true end
        first, last = string.find(text, word, first + 1, true)
    end
    return false
end

local function HasWord(text, words)
    for _, word in ipairs(words) do
        if string.find(word, "[\128-\255]") then
            if string.find(text, word, 1, true) then return true end
        elseif FindsWord(text, word) then
            return true
        end
    end
    return false
end

function GF.WordList()
    return S().gfWordList or GetString(SI_FURYSQUALITYOFLIFE_GF_WORDS_DEFAULT)
end

function GF.WhisperTemplate()
    return S().gfWhisperText or GetString(SI_FURYSQUALITYOFLIFE_GF_WHISPER_DEFAULT)
end

function GF.MyCP()
    return GetPlayerChampionPointsEarned()
end

local function InMyGroup(displayName)
    if not IsUnitGrouped("player") then return false end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and GetUnitDisplayName(tag) == displayName then return true end
    end
    return false
end

-- Stickerbook marks: Set Collection pieces still missing, read at most once a minute.
local function StickerSets()
    local now = GetFrameTimeSeconds()
    if not stickerCache or now - stickerAt > 60 then
        stickerCache, stickerAt = QOL.StickerbookSets(), now
    end
    return stickerCache
end

local function IsPledge(place)
    local key = QOL.PledgeKey(place)
    for _, name in ipairs(QOL.TodaysPledges()) do
        if QOL.PledgeKey(name) == key then return true end
    end
    return false
end

-- Reading the listings
function GF.ReadListing(i)
    local primary, place = GetGroupFinderSearchListingOptionsSelectionTextByIndex(i)
    local d = {
        index = i,
        category = GetGroupFinderSearchListingCategoryByIndex(i),
        primary = primary or "",
        place = place or "",
        title = GetGroupFinderSearchListingTitleByIndex(i),
        desc = GetGroupFinderSearchListingDescriptionByIndex(i),
        leader = GetGroupFinderSearchListingLeaderDisplayNameByIndex(i),
        char = GetGroupFinderSearchListingLeaderCharacterNameByIndex(i),
        needsCP = 0,
        auto = DoesGroupFinderSearchListingAutoAcceptRequests(i),
        code = DoesGroupFinderSearchListingRequireInviteCode(i),
        applied = IsGroupFinderSearchListingActiveApplication(i),
        joinable = GetGroupFinderSearchListingJoinabilityResult(i),
        roles = {},
    }
    for _, role in ipairs(GF.ROLES) do
        local want, have = GetGroupFinderSearchListingRoleStatusCount(i, role)
        d.roles[role] = { want = want, have = have }
    end
    if DoesGroupFinderSearchListingRequireChampion(i) then
        d.needsCP = GetGroupFinderSearchListingChampionPointsByIndex(i)
    end
    d.key = d.leader .. "\t" .. d.title
    d.short = ShortCode(d.place)
    d.lowCP = d.needsCP > GF.MyCP()
    d.joined = InMyGroup(d.leader)
    local words = zo_strlower(GF.Plain(d.title .. " " .. d.desc))
    d.lastBoss = HasWord(words, Words(GetString(SI_FURYSQUALITYOFLIFE_GF_LAST_BOSS_WORDS)))
    d.filtered = S().gfWords and HasWord(words, Words(GF.WordList()))
    if S().gfMarks and d.category == GROUP_FINDER_CATEGORY_DUNGEON and d.place ~= "" then
        d.pledge = IsPledge(d.place)
        local sets = QOL.StickerbookMissing(d.place, StickerSets())
        d.sticker = sets and (sets.normal > 0 or (S().gfVet and sets.helms > 0)) or false
    end
    return d
end

function GF.Shows(d)
    if d.joined or d.applied then return true end   -- your own group and your application always show
    if GF.hiddenNow[d.key] then return false end
    if S().gfBlacklist[d.leader] or IsIgnored(d.leader) then return false end
    if d.place ~= "" and S().gfHidden[d.place] then return false end
    if d.filtered then return false end
    if S().gfHideCP and d.lowCP then return false end
    return true
end
