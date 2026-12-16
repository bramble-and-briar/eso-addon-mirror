ScryWatch = ScryWatch or {}
local SW = ScryWatch

SW.name = "ScryWatch"
SW.favoritesOnly = false
SW.pinFilterMode = "all" -- "all", "pinned", "unpinned"
SW.zoneFilterMode = nil -- nil, "current_zone", "coldharbour", "craglorn", "eyevea", or exact zone name string
SW.sortMode = "default" -- "default", "expire_asc", "expire_desc", "alpha_asc", "alpha_desc"
SW.reminderEditMode = false
SW.hudEditMode = false
SW.pendingRemovals = {}
SW.searchText = ""   -- what the player typed (trimmed)
SW.searchQuery = ""  -- lower-cased version used for matching

-- Runs fn in protected mode. An error is printed to chat once per tag, so a
-- single failure cannot silently break the whole addon (or spam the chat).
local function SafeCall(tag, fn, ...)
    local ok, a, b = pcall(fn, ...)
    if not ok then
        SW._reportedErrors = SW._reportedErrors or {}
        if not SW._reportedErrors[tag] then
            SW._reportedErrors[tag] = true
            if type(d) == "function" then
                d(string.format("[ScryWatch] Error in %s: %s", tostring(tag), tostring(a)))
            end
        end
        return false
    end
    return true, a, b
end

local function SafeHandler(tag, fn)
    return function(...)
        SafeCall(tag, fn, ...)
    end
end

-- Base-game UI texts that ScryWatch looks for. Everything language dependent is
-- kept in this one table so other languages can be added here (one place).
local GAME_TEXT = {
    filterBy = { "filter by" },                -- lower-case
    allAntiquities = { "all antiquities" },    -- lower-case
    zoneHeaderPrefixes = {                     -- UPPER-CASE
        "SCRYABLE:", "DLC AREAS:", "ALDMERI DOMINION:", "DAGGERFALL COVENANT:", "EBONHEART PACT:",
    },
    currentZoneHeader = { "SCRYABLE: CURRENT ZONE" }, -- UPPER-CASE
    typePrefix = { "Type:" },
    -- notice the game shows when the character cannot scry (lower-case phrases)
    scryRequirement = { "requires the scrying", "scrying skill line", "acquirable in" },
}

local function EscapePattern(text)
    return (string.gsub(tostring(text), "[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

local function ContainsAny(text, list)
    if type(text) ~= "string" or text == "" then return false end
    for _, needle in ipairs(list) do
        if string.find(text, needle, 1, true) then
            return true
        end
    end
    return false
end

local function MatchTypePrefix(clean)
    for _, prefix in ipairs(GAME_TEXT.typePrefix) do
        local m = string.match(clean, "^" .. EscapePattern(prefix) .. "%s*([^|]+)")
        if m then return m end
    end
    return nil
end

-- Version of the data layout inside the saved variables (separate from the
-- ZO_SavedVars version, which must stay 1 so existing data is kept).
local SAVED_VARS_DATA_VERSION = 1

local function MigrateSavedVars(sv)
    if type(sv) ~= "table" then return end
    if (tonumber(sv.dataVersion) or 0) >= SAVED_VARS_DATA_VERSION then return end
    if type(sv.favorites) ~= "table" then sv.favorites = {} end
    if type(sv.favoriteOrder) ~= "table" then sv.favoriteOrder = {} end
    if type(sv.pinnedFavorites) ~= "table" then sv.pinnedFavorites = {} end
    sv.dataVersion = SAVED_VARS_DATA_VERSION
end

local defaults = {
    favorites = {},
    favoriteOrder = {},
    pinnedFavorites = {},
    favoritesOnly = false,
    pinFilterMode = "all",
    sortMode = "default",
    alertPositionLocked = false,
    alertExtraHeightPx = 0,
    zoneAlertEnabled = true,
    zoneAlertDurationSec = 9,
    hudModeActive = false,
    hudPositionLocked = false,
    hudExtraHeightPx = 0,
    setNotificationEnabled = true,
    setNotificationLocked = false,
    setNotificationDurationSec = 9,
}

local PIN_NORMAL_TEX = "EsoUI/Art/Buttons/pinned_normal.dds"
local PIN_OVER_TEX = "EsoUI/Art/Buttons/pinned_mouseover.dds"
local STAR_PIN_TEX = "EsoUI/Art/Buttons/pinned_mouseover.dds"
local ICON_FRAME_TEX = "EsoUI/Art/ActionBar/actionBar_slot_mouseover.dds"
local PIECE_UNKNOWN_TEX = "EsoUI/Art/Icons/icon_missing.dds"
local DRAG_THRESHOLD_PX = 4
local EXIT_HYSTERESIS_PX = 14
local ROW_SPACING = 12
local PIECE_SIZE = 32
local PIECE_GAP = 6
local PIECES_PER_ROW = 7
local REMOVE_CONFIRM_HEIGHT = 54
local ZONE_ALERT_DURATION_MS = 9000
local ZONE_ALERT_FADE_DURATION_MS = 2500
local ZONE_ALERT_BASE_ROW_HEIGHT = 34
local ZONE_ALERT_ROW_GAP = 4
local ZONE_ALERT_BG_BASE_ALPHA = 0.72
local ZONE_ALERT_BG_SEGMENTS = 24
local ZONE_ALERT_MIN_EXTRA_PX = -10
local ZONE_ALERT_MAX_EXTRA_PX = 30
local ZONE_ALERT_MIN_DURATION_SEC = 5
local ZONE_ALERT_MAX_DURATION_SEC = 20
local ZONE_ALERT_DEFAULT_DURATION_SEC = 9
local ZONE_ALERT_DEFAULT_ANCHOR_POINT = TOP
local ZONE_ALERT_DEFAULT_REL_POINT = TOP
local ZONE_ALERT_DEFAULT_X = 0
local ZONE_ALERT_DEFAULT_Y = 148
local ZONE_ALERT_NORMAL_ROW_Y = 26
local ZONE_ALERT_EDIT_ROW_Y = 82

local ROW_HEIGHT_BASE = 76
local ROW_HEIGHT_REMOVE_CONFIRM = 60
local ROW_HEIGHT_WITH_LEAD = 102
local SET_GRID_TOP_PADDING = 12
local OPEN_REFRESH_DELAY_MS = 60
local OPEN_REFRESH_LATE_DELAY_MS = 120
local ATTACH_REFRESH_DELAY_MS = 100
local ZONE_ALERT_FIRST_DELAY_MS = 400
local ZONE_ALERT_RETRY_DELAY_MS = 1100
local ZONE_EVENT_DELAY_MS = 300
local ZONE_FALLBACK_POLL_MS = 15000

-- Favorites list layout
local FAV_ROW_WIDTH = 560          -- width of one favorite row
local PIN_OFFSET_X = -17           -- pin icon: distance from the row's right edge (more negative = further left)
local PIN_OFFSET_Y = 8             -- pin icon: distance from the row's top edge
local SEARCH_WIDTH = 220
local SEARCH_HEIGHT = 26
local SEARCH_MAX_CHARS = 40
-- Search bar: right edge sits this many px to the left of the favorite rows' right
-- edge, which is where the dark panel ends. Raise it to move the bar further left.
local SEARCH_RIGHT_INSET_PX = 19
local BG_DEBUG = false             -- true: prints what the "ScryWatch New" background looks like
local MENU_DEBUG = false           -- true: prints what the right-click menu received (set pieces / map)
local SEARCH_DEBUG = false         -- set to true to print search focus/typing events to chat

local function SearchDebug(msg)
    if SEARCH_DEBUG and type(d) == "function" then
        d("[ScryWatch search] " .. tostring(msg))
    end
end

-- Search bar colours (r, g, b, a): dark box, muted gold border like the rest of the panel
local SEARCH_BG_COLOR = { 0.030, 0.032, 0.038, 0.90 }
local SEARCH_EDGE_COLOR = { 0.34, 0.31, 0.24, 0.70 }
local SEARCH_EDGE_FOCUS_COLOR = { 0.78, 0.67, 0.36, 0.95 }
local SEARCH_EDGE_HOVER_COLOR = { 0.62, 0.54, 0.34, 0.92 }
local SEARCH_BG_HOVER_COLOR = { 0.060, 0.064, 0.074, 0.94 }
local SEARCH_TEXT_COLOR = { 0.92, 0.90, 0.84, 1.0 }
local SEARCH_PLACEHOLDER_COLOR = { 0.52, 0.50, 0.45, 0.85 }

local STRAY_LABEL_MIN_CHARS = 19   -- only notices are considered "stray" game labels

local CATEGORY_HEADER_NAMES = {
    "scryable",
    "current zone",
    "all active leads",
    "aldmeri dominion",
    "daggerfall covenant",
    "ebonheart pact",
    "coldharbour",
    "craglorn",
    "eyevea",
    "dlc areas",
}

local function StripColorCodes(text)
    if type(text) ~= "string" then return "" end
    local s = string.gsub(text, "|c%x%x%x%x%x%x", "")
    s = string.gsub(s, "|r", "")
    return s
end

local function IsEffectivelyShown(ctrl, stopAt)
    local cur = ctrl
    for _ = 1, 40 do
        if not cur then return true end
        if type(cur.IsHidden) == "function" and cur:IsHidden() then return false end
        if cur == stopAt then return true end
        cur = type(cur.GetParent) == "function" and cur:GetParent() or nil
    end
    return true
end

local function LowerText(text)
    text = tostring(text or "")
    if type(zo_strlower) == "function" then
        return zo_strlower(text)
    end
    return string.lower(text)
end

-- 1 = starts with query, 2 = a word starts with it, 3 = found inside a word/number, nil = no match
local function SearchRankForText(text, query)
    if type(text) ~= "string" and type(text) ~= "number" then return nil end
    local raw = tostring(text)
    if raw == "" or raw == "-" then return nil end
    local lowered = LowerText(raw)
    local best = nil
    local init = 1
    while true do
        local pos = string.find(lowered, query, init, true)
        if not pos then break end
        local rank
        if pos == 1 then
            rank = 1
        elseif string.sub(lowered, pos - 1, pos - 1) == " " then
            rank = 2
        else
            rank = 3
        end
        if not best or rank < best then best = rank end
        if best == 1 then break end
        init = pos + 1
    end
    return best
end

-- Combines match rank (1/2/3) with field priority (name -> zone -> difficulty -> expire -> found/lead)
local function SearchRankForItem(detail, query)
    if not detail or query == "" then return nil end

    local best = nil
    local function Consider(text, fieldWeight)
        local r = SearchRankForText(text, query)
        if r then
            local score = (r * 10) + fieldWeight
            if not best or score < best then
                best = score
            end
        end
    end

    Consider(detail.name, 0)
    Consider(detail.zoneText, 1)
    Consider(detail.difficultyText, 2)
    Consider(detail.leadText, 3)

    local foundCount = tonumber(detail.foundCount) or 0
    Consider(tostring(foundCount), 4)
    Consider("found " .. tostring(foundCount), 4)
    Consider("found: " .. tostring(foundCount), 4)

    if detail.isSet then
        Consider(string.format("%d / %d", tonumber(detail.piecesFound) or 0, tonumber(detail.piecesTotal) or 0), 4)
        for _, piece in ipairs(detail.pieces or {}) do
            Consider(piece.name, 0)
            Consider(piece.zoneText, 1)
            Consider(piece.leadText, 3)
            local pFound = tonumber(piece.foundCount) or 0
            Consider(tostring(pFound), 4)
            Consider("found " .. tostring(pFound), 4)
            Consider(piece.hasLead and "have" or "missing", 4)
        end
    else
        Consider(detail.hasLead and "have" or "missing", 4)
    end

    return best
end

local FALLBACK_REAL_ICONS = {
    "/esoui/art/icons/antiquities_dwemer_01.dds",
    "/esoui/art/icons/antiquities_akaviri_01.dds",
    "/esoui/art/icons/antiquities_daedric_01.dds",
    "/esoui/art/icons/antiquities_nord_01.dds",
    "/esoui/art/icons/antiquities_altmer_01.dds",
    "/esoui/art/icons/gear_heavy_chest_01.dds",
    "/esoui/art/icons/gear_heavy_legs_01.dds",
}

local realIconCache = {}
local antiquityIconPool = nil

local function BuildAntiquityIconPool()
    if antiquityIconPool then return antiquityIconPool end
    local pool = {}
    if type(GetAntiquityIcon) == "function" then
        local function Consider(aid)
            local ok, ic = pcall(GetAntiquityIcon, aid)
            if ok and type(ic) == "string" and ic ~= "" and not string.find(string.lower(ic), "icon_missing", 1, true) then
                pool[#pool + 1] = ic
            end
        end
        if type(GetNextAntiquityId) == "function" then
            local aid = nil
            for _ = 1, 2000 do
                local ok, nextId = pcall(GetNextAntiquityId, aid)
                if not ok or type(nextId) ~= "number" or nextId == aid then break end
                aid = nextId
                Consider(aid)
            end
        end
        if #pool == 0 then
            for aid = 1, 250 do
                Consider(aid)
            end
        end
    end
    if #pool > 0 then
        antiquityIconPool = pool -- only cache a real result
    end
    return pool
end

local function ResolveRealEsoIcon(index)
    index = tonumber(index) or 1
    if realIconCache[index] then return realIconCache[index] end
    local pool = BuildAntiquityIconPool()
    if #pool > 0 then
        local icon = pool[((index - 1) * 3) % #pool + 1]
        realIconCache[index] = icon
        return icon
    end
    return FALLBACK_REAL_ICONS[((index - 1) % #FALLBACK_REAL_ICONS) + 1] or PIECE_UNKNOWN_TEX
end

local function BuildDemoReminderItems()
    return {
        {
            name = "Ebon Dwarven Wolf Skull",
            icon = ResolveRealEsoIcon(1),
            r = 0.64,
            g = 0.36,
            b = 0.88,
            leadText = "14d 06h",
            leadRemainingSec = 14 * 86400 + 6 * 3600,
        },
        {
            name = "Ancestral Akaviri Greaves",
            icon = ResolveRealEsoIcon(2),
            r = 0.25,
            g = 0.58,
            b = 0.96,
            leadText = "42d 18h",
            leadRemainingSec = 42 * 86400 + 18 * 3600,
        },
        {
            name = "Dwarven Wolf Collar",
            icon = ResolveRealEsoIcon(3),
            r = 0.96,
            g = 0.80,
            b = 0.28,
            leadText = "168d 11h",
            leadRemainingSec = 168 * 86400 + 11 * 3600,
        },
    }
end

local OPTIONS_POPUP_ITEMS = {
    { id = "hud", label = "HUD" },
    { id = "reminder", label = "Reminder" },
    { id = "set_notification", label = "Set Notification" },
    { id = "pinned", label = "Pinned Only" },
    { id = "unpinned", label = "Unpinned Only" },
    { id = "zones", label = "Zones  >" },
    { id = "sort_by", label = "Sort By  >" },
}

local SORT_MENU_STRUCTURE = {
    { id = "expire_asc", label = "Expire", arrowDir = "up" },
    { id = "expire_desc", label = "Expire", arrowDir = "down" },
    { id = "alpha_asc", label = "A > Z" },
    { id = "alpha_desc", label = "Z > A" },
}

local VALID_SORT_MODES = { expire_asc = true, expire_desc = true, alpha_asc = true, alpha_desc = true }

local function IsExpireSortMode(mode)
    return mode == "expire_asc" or mode == "expire_desc"
end

local function IsAlphaSortMode(mode)
    return mode == "alpha_asc" or mode == "alpha_desc"
end

-- text of the "Clear" badge next to Options for the alphabetical modes
local SORT_BADGE_TEXT = {
    alpha_asc = "Clear: A > Z",
    alpha_desc = "Clear: Z > A",
}

local ZONE_MENU_STRUCTURE = {
    { id = "current_zone", label = "Current Zone", hasSubmenu = false },
    {
        id = "aldmeri_dominion",
        label = "Aldmeri Dominion",
        hasSubmenu = true,
        zones = {
            "Khenarthi's Roost",
            "Auridon",
            "Grahtwood",
            "Greenshade",
            "Malabal Tor",
            "Reaper's March",
        },
    },
    {
        id = "daggerfall_covenant",
        label = "Daggerfall Covenant",
        hasSubmenu = true,
        zones = {
            "Stros M'Kai",
            "Betnikh",
            "Glenumbra",
            "Stormhaven",
            "Rivenspire",
            "Alik'r Desert",
            "Bangkorai",
        },
    },
    {
        id = "ebonheart_pact",
        label = "Ebonheart Pact",
        hasSubmenu = true,
        zones = {
            "Bleakrock Isle",
            "Bal Foyen",
            "Stonefalls",
            "Deshaan",
            "Shadowfen",
            "Eastmarch",
            "The Rift",
        },
    },
    { id = "coldharbour", label = "Coldharbour", hasSubmenu = false },
    { id = "craglorn", label = "Craglorn", hasSubmenu = false },
    { id = "eyevea", label = "Eyevea", hasSubmenu = false },
    {
        id = "dlc_areas",
        label = "DLC Areas",
        hasSubmenu = true,
        zones = {
            "Wrothgar",
            "Hew's Bane",
            "Gold Coast",
            "Vvardenfell",
            "Clockwork City",
            "Summerset",
            "Artaeum",
            "Murkmire",
            "Northern Elsweyr",
            "Southern Elsweyr",
            "Western Skyrim",
            "The Reach",
            "Blackwood",
            "The Deadlands",
            "High Isle",
            "Galen",
            "Telvanni Peninsula",
            "Apocrypha",
            "West Weald",
            "Solstice",
        },
    },
}

local KNOWN_ZONE_HEADER_NAMES = {
    "COLDHARBOUR",
    "CRAGLORN",
    "EYEVEA",
}

local function FindCodexRoot()
    return _G["ZO_AntiquityJournal_Keyboard_TopLevel"]
end

local function FindFilterByLabel(root)
    if not root or not root.GetNumChildren then return nil end

    local function Scan(ctrl)
        if not ctrl then return nil end
        if type(ctrl.GetText) == "function" then
            local txt = tostring(ctrl:GetText() or "")
            if ContainsAny(string.lower(txt), GAME_TEXT.filterBy) then
                return ctrl
            end
        end
        if ctrl.GetNumChildren then
            local n = ctrl:GetNumChildren()
            for i = 1, n do
                local found = Scan(ctrl:GetChild(i))
                if found then return found end
            end
        end
        return nil
    end

    return Scan(root)
end

local function IsKnownZoneTitle(upperText)
    if not upperText or upperText == "" then return false end
    if ContainsAny(upperText, GAME_TEXT.zoneHeaderPrefixes) then
        return true
    end
    for _, zName in ipairs(KNOWN_ZONE_HEADER_NAMES) do
        if upperText == zName or string.find(upperText, zName, 1, true) then
            return true
        end
    end
    return false
end

local function FindCurrentZoneHeaderLabel(root)
    if not root or not root.GetNumChildren then return nil end

    local screenW = GuiRoot and GuiRoot:GetDimensions() or 1920
    local minHeaderLeft = math.floor(screenW * 0.35)
    local bestLabel = nil
    local bestTop = math.huge

    local function Scan(ctrl)
        if not ctrl then return end
        if ctrl == SW.favHeader or ctrl == SW.favOptionsBtn or ctrl == SW.favOptionsLabel or ctrl == SW.favClearFilterBtn or ctrl == SW.favClearFilterLabel or ctrl == SW.favSearchBg or ctrl == SW.favSearchEdit or ctrl == SW.favSearchPlaceholder or ctrl == SW.favSearchClearBtn or ctrl == SW.favSearchClearLabel or ctrl == SW.favOptionsPopup or ctrl == SW.favZonesPopup or ctrl == SW.favZoneSubPopup or ctrl == SW.favSortPopup or ctrl == SW.favEmptyLabel or ctrl == SW.favPanel or ctrl == SW.rightBg or ctrl == SW.favScrollContainer or ctrl == SW.favScrollChild or ctrl == SW.zoneAlertBanner or ctrl == SW.editInteractionBlocker or ctrl == SW.miniEditTooltip then return end
        if type(ctrl.GetText) == "function" then
            local raw = tostring(ctrl:GetText() or "")
            local txt = string.upper(string.gsub(raw, "^%s*(.-)%s*$", "%1"))
            local left = type(ctrl.GetLeft) == "function" and ctrl:GetLeft() or nil
            local top = type(ctrl.GetTop) == "function" and ctrl:GetTop() or nil
            if IsKnownZoneTitle(txt) and (type(left) ~= "number" or left >= minHeaderLeft) then
                if type(top) == "number" and top < bestTop then
                    bestTop = top
                    bestLabel = ctrl
                elseif not bestLabel then
                    bestLabel = ctrl
                end
            end
        end
        if ctrl.GetNumChildren then
            local n = ctrl:GetNumChildren()
            for i = 1, n do
                Scan(ctrl:GetChild(i))
            end
        end
    end

    Scan(root)
    return bestLabel
end

local function IsCurrentZoneHeaderActive(zoneLabel)
    if not zoneLabel or type(zoneLabel.GetText) ~= "function" then
        return false
    end
    local txt = string.upper(tostring(zoneLabel:GetText() or ""))
    return ContainsAny(txt, GAME_TEXT.currentZoneHeader)
end

local function FindAllAntiquitiesComboBox(root)
    if not root or not root.GetNumChildren then return nil end

    local function Scan(ctrl)
        if not ctrl then return nil end
        if type(ctrl.GetText) == "function" then
            local txt = tostring(ctrl:GetText() or "")
            if ContainsAny(string.lower(txt), GAME_TEXT.allAntiquities) then
                local cur = ctrl
                for _ = 1, 6 do
                    if not cur or cur == root then break end
                    local cname = type(cur.GetName) == "function" and string.lower(tostring(cur:GetName() or "")) or ""
                    if string.find(cname, "combo", 1, true) or string.find(cname, "dropdown", 1, true) then
                        return cur
                    end
                    cur = cur:GetParent()
                end
                return ctrl:GetParent() or ctrl
            end
        end
        if ctrl.GetNumChildren then
            local n = ctrl:GetNumChildren()
            for i = 1, n do
                local found = Scan(ctrl:GetChild(i))
                if found then return found end
            end
        end
        return nil
    end

    return Scan(root)
end

local function FindAntiquityEntryList(root)
    if not root then return nil end

    local names = {
        "ZO_AntiquityJournal_KeyboardList",
        "ZO_AntiquityJournal_Keyboard_ScrollList",
        "ZO_AntiquityJournal_KeyboardScrollList",
    }
    for _, name in ipairs(names) do
        if _G[name] then
            return _G[name]
        end
    end

    local function Scan(ctrl)
        if not ctrl or not ctrl.GetNumChildren then return nil end
        local count = ctrl:GetNumChildren()
        for i = 1, count do
            local child = ctrl:GetChild(i)
            if child then
                local cname = type(child.GetName) == "function" and tostring(child:GetName() or "") or ""
                if string.find(cname, "AntiquityJournal") and string.find(string.lower(cname), "list") then
                    return child
                end
                local found = Scan(child)
                if found then return found end
            end
        end
        return nil
    end

    return Scan(root)
end

local function CleanLabelText(val)
    if type(val) ~= "string" then return nil end
    local s = string.gsub(val, "|c%x%x%x%x%x%x", "")
    s = string.gsub(s, "|r", "")
    s = string.gsub(s, "^%s+", "")
    s = string.gsub(s, "%s+$", "")
    if s == "" or s == "-" then return nil end
    return s
end

local function IsZoneLikeText(val, zoneText)
    local clean = CleanLabelText(val)
    if not clean then return false end
    local low = string.lower(clean)
    if zoneText and zoneText ~= "-" and string.lower(zoneText) == low then
        return true
    end
    if string.find(low, "vvardenfell", 1, true)
        or string.find(low, "coldharbour", 1, true)
        or string.find(low, "deshaan", 1, true)
        or string.find(low, "grahtwood", 1, true)
        or string.find(low, "stros m'kai", 1, true)
        or string.find(low, "craglorn", 1, true)
        or string.find(low, "eyev", 1, true) then
        return true
    end
    return false
end

local function CacheAntiquityMetadataFromData(cacheKey, data, ctrl)
    if not cacheKey then return end
    SW._antiquityCache = SW._antiquityCache or {}
    local key = tostring(cacheKey)
    local cached = SW._antiquityCache[key] or {}

    if type(data) == "table" then
        local tVal = data.typeText or data.antiquityTypeName or data.typeName
        if not tVal and type(data.GetAntiquityType) == "function" then
            tVal = data:GetAntiquityType()
        elseif not tVal and type(data.GetType) == "function" then
            tVal = data:GetType()
        elseif not tVal then
            tVal = data.antiquityType or data.type
        end

        if type(tVal) == "number" and type(GetString) == "function" then
            local s = GetString("SI_ANTIQUITYTYPE", tVal)
            if s and s ~= "" then
                tVal = zo_strformat("<<C:1>>", s)
            end
        elseif type(tVal) == "string" then
            tVal = CleanLabelText(tVal)
            if tVal and type(zo_strformat) == "function" then
                tVal = zo_strformat("<<C:1>>", tVal)
            end
        end

        if type(tVal) == "string" and tVal ~= "" and tVal ~= "-" and not IsZoneLikeText(tVal, cached.zoneText) then
            cached.typeText = tVal
        end
    end

    if (not cached.typeText or cached.typeText == "-") and ctrl and ctrl.GetNumChildren then
        local function ScanTypeLabels(c)
            if not c then return nil end
            if type(c.GetText) == "function" then
                local raw = tostring(c:GetText() or "")
                local clean = CleanLabelText(raw)
                if clean then
                    local matched = MatchTypePrefix(clean)
                    if matched then
                        matched = CleanLabelText(matched)
                        if matched and not IsZoneLikeText(matched, cached.zoneText) then
                            return matched
                        end
                    end
                end
            end
            if c.GetNumChildren then
                local n = c:GetNumChildren()
                for i = 1, n do
                    local found = ScanTypeLabels(c:GetChild(i))
                    if found then return found end
                end
            end
            return nil
        end

        local foundType = ScanTypeLabels(ctrl)
        if foundType then
            cached.typeText = foundType
        end
    end

    SW._antiquityCache[key] = cached
end

local function ExtractAntiquityInfoFromControl(ctrl)
    local rootCtrl = ctrl
    local cur = ctrl
    for _ = 1, 6 do
        if not cur then break end

        local data = cur.data or cur.antiquityData or cur.entryData
        if type(data) == "table" then
            local isSet = false
            local setId = data.antiquitySetId or (type(data.GetAntiquitySetId) == "function" and data:GetAntiquitySetId())
            if not setId and type(data.GetNumAntiquities) == "function" and type(data.GetId) == "function" then
                setId = data:GetId()
                isSet = true
            elseif setId and not data.antiquityId then
                isSet = true
            end

            if isSet and type(setId) == "number" and setId > 0 then
                local sname = data.name or data.formattedName
                if type(data.GetName) == "function" then
                    sname = data:GetName()
                elseif type(GetAntiquitySetName) == "function" then
                    local liveName = GetAntiquitySetName(setId)
                    if liveName and liveName ~= "" then
                        sname = zo_strformat("<<C:1>>", liveName)
                    end
                end
                CacheAntiquityMetadataFromData("set:" .. tostring(setId), data, rootCtrl)
                return setId, sname or ("Set #" .. tostring(setId)), true
            end

            local aid = data.antiquityId or data.id or (type(data.GetId) == "function" and data:GetId())
            local aname = data.name or data.antiquityName or data.formattedName
            if aid then
                CacheAntiquityMetadataFromData(aid, data, rootCtrl)
                if type(GetAntiquityName) == "function" and type(aid) == "number" then
                    local liveName = GetAntiquityName(aid)
                    if liveName and liveName ~= "" then
                        aname = zo_strformat("<<C:1>>", liveName)
                    end
                end
                return aid, aname or ("Antiquity #" .. tostring(aid)), false
            end
        end

        if cur.antiquitySetId and type(cur.antiquitySetId) == "number" and cur.antiquitySetId > 0 then
            local setId = cur.antiquitySetId
            local sname = cur.name
            if type(GetAntiquitySetName) == "function" then
                local liveName = GetAntiquitySetName(setId)
                if liveName and liveName ~= "" then
                    sname = zo_strformat("<<C:1>>", liveName)
                end
            end
            CacheAntiquityMetadataFromData("set:" .. tostring(setId), cur, rootCtrl)
            return setId, sname or ("Set #" .. tostring(setId)), true
        end

        if cur.antiquityId then
            local aid = cur.antiquityId
            local aname = cur.antiquityName
            CacheAntiquityMetadataFromData(aid, cur, rootCtrl)
            if type(GetAntiquityName) == "function" and type(aid) == "number" then
                local liveName = GetAntiquityName(aid)
                if liveName and liveName ~= "" then
                    aname = zo_strformat("<<C:1>>", liveName)
                end
            end
            return aid, aname or ("Antiquity #" .. tostring(aid)), false
        end

        if type(cur.GetParent) == "function" then
            cur = cur:GetParent()
        else
            break
        end
    end

    return nil, nil, false
end

local function ResolveAntiquityZoneText(aid)
    if type(aid) == "number" and type(GetAntiquityZoneId) == "function" then
        local zoneId = GetAntiquityZoneId(aid)
        if type(zoneId) == "number" and zoneId > 0 and type(GetZoneNameById) == "function" then
            local zName = GetZoneNameById(zoneId)
            if zName and zName ~= "" then
                return zo_strformat("<<C:1>>", zName)
            end
        end
    end
    return "-"
end

local function ResolveAntiquityTypeText(aid, antData, zoneText, cacheKey)
    local cached = SW._antiquityCache and SW._antiquityCache[tostring(cacheKey or aid)]
    if cached and cached.typeText and cached.typeText ~= "" and cached.typeText ~= "-" and not IsZoneLikeText(cached.typeText, zoneText) then
        return cached.typeText
    end

    local tEnum = nil
    if antData then
        if type(antData.GetAntiquityType) == "function" then
            tEnum = antData:GetAntiquityType()
        elseif type(antData.GetType) == "function" then
            tEnum = antData:GetType()
        elseif type(antData.antiquityType) == "number" then
            tEnum = antData.antiquityType
        elseif type(antData.type) == "number" then
            tEnum = antData.type
        end
    end

    if not tEnum and type(GetAntiquityType) == "function" then
        tEnum = GetAntiquityType(aid)
    end

    if type(tEnum) == "number" and type(GetString) == "function" then
        local tStr = GetString("SI_ANTIQUITYTYPE", tEnum)
        if tStr and tStr ~= "" then
            local formatted = zo_strformat("<<C:1>>", tStr)
            if not IsZoneLikeText(formatted, zoneText) then
                return formatted
            end
        end
    end

    if type(aid) == "number" and type(GetAntiquityRewardItemLink) == "function" then
        local itemLink = GetAntiquityRewardItemLink(aid, LINK_STYLE_BRACKETS)
        if itemLink and itemLink ~= "" and type(GetItemLinkItemType) == "function" then
            local itemType = GetItemLinkItemType(itemLink)
            if type(itemType) == "number" and itemType ~= ITEMTYPE_NONE and type(GetString) == "function" then
                local iStr = GetString("SI_ITEMTYPE", itemType)
                if iStr and iStr ~= "" then
                    local formatted = zo_strformat("<<C:1>>", iStr)
                    if not IsZoneLikeText(formatted, zoneText) then
                        return formatted
                    end
                end
            end
        end
    end

    return "-"
end

local function SW_GetLeadRemainingInfo(aid)
    if type(aid) ~= "number" then
        return false, nil, nil
    end
    local hasLead = (type(DoesAntiquityHaveLead) == "function" and DoesAntiquityHaveLead(aid)) or false
    if hasLead then
        if type(GetAntiquityLeadTimeRemainingSeconds) == "function" then
            local sec = GetAntiquityLeadTimeRemainingSeconds(aid) or 0
            if sec > 0 then
                local days = math.floor(sec / 86400)
                local hours = math.floor((sec % 86400) / 3600)
                return true, string.format("%dd %dh", days, hours), sec
            end
        end
        return true, nil, nil
    end
    return false, nil, nil
end

local function GetLeadExpiryColorHex(leadText, remainingSec)
    local days = type(remainingSec) == "number" and (remainingSec / 86400) or nil
    if not days then
        local dMatch = string.match(tostring(leadText or ""), "(%d+)d")
        days = tonumber(dMatch) or 0
    end

    if days > 100 then
        return "|c6BC478"
    elseif days >= 30 then
        return "|cD9B85C"
    end
    return "|cD46A6A"
end

local function RGBToHex(r, g, b)
    local rr = math.floor(math.max(0, math.min(1, tonumber(r) or 0.95)) * 255 + 0.5)
    local gg = math.floor(math.max(0, math.min(1, tonumber(g) or 0.90)) * 255 + 0.5)
    local bb = math.floor(math.max(0, math.min(1, tonumber(b) or 0.72)) * 255 + 0.5)
    return string.format("|c%02X%02X%02X", rr, gg, bb)
end

local function FormatLeadExpiresColored(leadText, remainingSec)
    if not leadText then return nil end
    local colorHex = GetLeadExpiryColorHex(leadText, remainingSec)
    return string.format("|cC4BCA4Lead Expires In:|r %s%s|r", colorHex, tostring(leadText))
end

local function FormatLeadStatusPrefix(hasLead)
    if hasLead then
        return "|cC4BCA4Lead:|r |c6BC478Have|r"
    end
    return "|cC4BCA4Lead:|r |cD46A6AMissing|r"
end

local function BuildSetPieceList(setId, setData)
    local pieces = {}
    local total = 0

    if setData and type(setData.GetNumAntiquities) == "function" then
        total = setData:GetNumAntiquities() or 0
    elseif type(GetNumAntiquitySetAntiquities) == "function" then
        total = GetNumAntiquitySetAntiquities(setId) or 0
    end

    for idx = 1, total do
        local pieceId = nil
        if setData and type(setData.GetAntiquityId) == "function" then
            pieceId = setData:GetAntiquityId(idx)
        elseif type(GetAntiquitySetAntiquityId) == "function" then
            pieceId = GetAntiquitySetAntiquityId(setId, idx)
        end

        if type(pieceId) == "number" and pieceId > 0 then
            local pName = ("Lead #" .. tostring(pieceId))
            if type(GetAntiquityName) == "function" then
                local n = GetAntiquityName(pieceId)
                if n and n ~= "" then
                    pName = zo_strformat("<<C:1>>", n)
                end
            end

            local pIcon = PIECE_UNKNOWN_TEX
            if type(GetAntiquityIcon) == "function" then
                local ic = GetAntiquityIcon(pieceId)
                if ic and ic ~= "" then
                    pIcon = ic
                end
            end

            local pR, pG, pB = 0.95, 0.90, 0.72
            if type(GetAntiquityQuality) == "function" then
                local pq = GetAntiquityQuality(pieceId)
                if type(pq) == "number" then
                    if type(GetAntiquityQualityColor) == "function" then
                        local pcol = GetAntiquityQualityColor(pq)
                        if pcol and pcol.UnpackRGB then
                            pR, pG, pB = pcol:UnpackRGB()
                        end
                    elseif type(GetItemQualityColor) == "function" then
                        local ir, ig, ib = GetItemQualityColor(pq)
                        if type(ir) == "number" then
                            pR, pG, pB = ir, ig, ib
                        end
                    end
                end
            end

            local found = 0
            if type(GetNumAntiquitiesRecovered) == "function" then
                found = GetNumAntiquitiesRecovered(pieceId) or 0
            end

            local hasLead, leadText, leadSec = SW_GetLeadRemainingInfo(pieceId)
            local zoneText = ResolveAntiquityZoneText(pieceId)

            table.insert(pieces, {
                id = pieceId,
                name = pName,
                icon = pIcon,
                r = pR,
                g = pG,
                b = pB,
                foundCount = found,
                hasLead = hasLead,
                leadText = leadText,
                leadRemainingSec = leadSec,
                zoneText = zoneText,
            })
        end
    end

    return pieces
end

local function SW_GetSetDetails(setId, fallbackName)
    local info = {
        id = setId,
        isSet = true,
        name = fallbackName or ("Set #" .. tostring(setId)),
        icon = PIECE_UNKNOWN_TEX,
        r = 0.95, g = 0.90, b = 0.72,
        typeText = "-",
        foundCount = 0,
        piecesFound = 0,
        piecesTotal = 0,
        pieces = {},
        difficultyText = "-",
        zoneText = "-",
        hasLead = false,
        leadText = nil,
        leadRemainingSec = nil,
    }

    if type(setId) ~= "number" then
        return info
    end

    local setData = ANTIQUITY_DATA_MANAGER and type(ANTIQUITY_DATA_MANAGER.GetAntiquitySetData) == "function" and ANTIQUITY_DATA_MANAGER:GetAntiquitySetData(setId) or nil

    if setData and type(setData.GetName) == "function" then
        local n = setData:GetName()
        if n and n ~= "" then
            info.name = zo_strformat("<<C:1>>", n)
        end
    elseif type(GetAntiquitySetName) == "function" then
        local n = GetAntiquitySetName(setId)
        if n and n ~= "" then
            info.name = zo_strformat("<<C:1>>", n)
        end
    end

    if setData and type(setData.GetIcon) == "function" then
        local ic = setData:GetIcon()
        if ic and ic ~= "" then
            info.icon = ic
        end
    elseif type(GetAntiquitySetIcon) == "function" then
        local ic = GetAntiquitySetIcon(setId)
        if ic and ic ~= "" then
            info.icon = ic
        end
    end

    local q = nil
    if setData and type(setData.GetQuality) == "function" then
        q = setData:GetQuality()
    elseif type(GetAntiquitySetQuality) == "function" then
        q = GetAntiquitySetQuality(setId)
    end

    if type(q) == "number" then
        if type(GetAntiquityQualityColor) == "function" then
            local color = GetAntiquityQualityColor(q)
            if color and color.UnpackRGB then
                info.r, info.g, info.b = color:UnpackRGB()
            end
        elseif type(GetItemQualityColor) == "function" then
            local r, g, b = GetItemQualityColor(q)
            if type(r) == "number" then
                info.r, info.g, info.b = r, g, b
            end
        end
    end

    if setData and type(setData.GetNumRecovered) == "function" then
        info.foundCount = setData:GetNumRecovered() or 0
    elseif type(GetNumAntiquitySetRecovered) == "function" then
        info.foundCount = GetNumAntiquitySetRecovered(setId) or 0
    end

    local pieces = BuildSetPieceList(setId, setData)
    info.pieces = pieces
    info.piecesTotal = #pieces

    local recoveredPieces = 0
    local anyLead = false
    for _, p in ipairs(pieces) do
        if (p.foundCount or 0) > 0 then
            recoveredPieces = recoveredPieces + 1
        end
        if p.hasLead then
            anyLead = true
        end
    end
    info.piecesFound = recoveredPieces
    info.hasLead = anyLead

    local cached = SW._antiquityCache and SW._antiquityCache["set:" .. tostring(setId)]
    if cached and cached.typeText and cached.typeText ~= "" then
        info.typeText = cached.typeText
    elseif type(GetAntiquitySetRewardItemLink) == "function" then
        local itemLink = GetAntiquitySetRewardItemLink(setId, LINK_STYLE_BRACKETS)
        if itemLink and itemLink ~= "" and type(GetItemLinkItemType) == "function" then
            local itemType = GetItemLinkItemType(itemLink)
            if type(itemType) == "number" and itemType ~= ITEMTYPE_NONE and type(GetString) == "function" then
                local iStr = GetString("SI_ITEMTYPE", itemType)
                if iStr and iStr ~= "" then
                    info.typeText = zo_strformat("<<C:1>>", iStr)
                end
            end
        end
    end

    return info
end

local function SW_GetAntiquityDetails(aid, fallbackName, isSet)
    if isSet then
        return SW_GetSetDetails(aid, fallbackName)
    end

    local info = {
        id = aid,
        isSet = false,
        name = fallbackName or ("Antiquity #" .. tostring(aid)),
        icon = PIECE_UNKNOWN_TEX,
        r = 0.95, g = 0.90, b = 0.72,
        typeText = "-",
        foundCount = 0,
        difficultyText = "-",
        zoneText = "-",
        hasLead = false,
        leadText = nil,
        leadRemainingSec = nil,
    }

    if type(aid) ~= "number" then
        return info
    end

    local antData = ANTIQUITY_DATA_MANAGER and type(ANTIQUITY_DATA_MANAGER.GetAntiquityData) == "function" and ANTIQUITY_DATA_MANAGER:GetAntiquityData(aid) or nil

    if type(GetAntiquityName) == "function" then
        local n = GetAntiquityName(aid)
        if n and n ~= "" then
            info.name = zo_strformat("<<C:1>>", n)
        end
    end

    if type(GetAntiquityIcon) == "function" then
        local ic = GetAntiquityIcon(aid)
        if ic and ic ~= "" then
            info.icon = ic
        end
    end

    local q = nil
    if antData and type(antData.GetQuality) == "function" then
        q = antData:GetQuality()
    elseif type(GetAntiquityQuality) == "function" then
        q = GetAntiquityQuality(aid)
    end

    if type(q) == "number" then
        if type(GetAntiquityQualityColor) == "function" then
            local color = GetAntiquityQualityColor(q)
            if color and color.UnpackRGB then
                info.r, info.g, info.b = color:UnpackRGB()
            end
        elseif type(GetItemQualityColor) == "function" then
            local r, g, b = GetItemQualityColor(q)
            if type(r) == "number" then
                info.r, info.g, info.b = r, g, b
            end
        end
    end

    info.zoneText = ResolveAntiquityZoneText(aid)
    info.typeText = ResolveAntiquityTypeText(aid, antData, info.zoneText, aid)

    if type(GetNumAntiquitiesRecovered) == "function" then
        info.foundCount = GetNumAntiquitiesRecovered(aid) or 0
    end

    if type(GetAntiquityDifficulty) == "function" then
        local d = GetAntiquityDifficulty(aid)
        if type(d) == "number" and type(GetString) == "function" then
            local dStr = GetString("SI_ANTIQUITYDIFFICULTY", d)
            if dStr and dStr ~= "" then
                info.difficultyText = zo_strformat("<<C:1>>", dStr)
            end
        end
    end

    info.hasLead, info.leadText, info.leadRemainingSec = SW_GetLeadRemainingInfo(aid)

    return info
end

local function NormalizeZoneCompareName(name)
    if type(name) ~= "string" then return "" end
    local s = CleanLabelText(name) or name
    s = string.lower(s)
    s = string.gsub(s, "%s+", " ")
    return s
end

local function GetCurrentPlayerZoneName()
    if type(GetPlayerActiveZoneIndex) == "function" and type(GetZoneNameByIndex) == "function" then
        local zIdx = GetPlayerActiveZoneIndex()
        if type(zIdx) == "number" and zIdx > 0 then
            local zName = GetZoneNameByIndex(zIdx)
            if zName and zName ~= "" then
                return zo_strformat("<<C:1>>", zName)
            end
        end
    end
    if type(GetUnitZone) == "function" then
        local uZone = GetUnitZone("player")
        if uZone and uZone ~= "" then
            return zo_strformat("<<C:1>>", uZone)
        end
    end
    return nil
end

function SW:GetEffectiveZoneFilterTarget()
    local mode = self.zoneFilterMode
    if not mode or mode == "" then
        return nil
    end
    if mode == "current_zone" then
        return GetCurrentPlayerZoneName()
    end
    return tostring(mode)
end

function SW:DoesItemMatchZoneFilter(detail)
    local targetZone = self:GetEffectiveZoneFilterTarget()
    if not targetZone or targetZone == "" then
        return true
    end
    local normTarget = NormalizeZoneCompareName(targetZone)
    if normTarget == "" then
        return true
    end

    if detail and detail.isSet then
        for _, p in ipairs(detail.pieces or {}) do
            if NormalizeZoneCompareName(p.zoneText) == normTarget then
                return true
            end
        end
        return false
    end

    return detail and NormalizeZoneCompareName(detail.zoneText) == normTarget
end

function SW:GetAlertExtraHeightPx()
    local val = self.sv and tonumber(self.sv.alertExtraHeightPx)
    if type(val) ~= "number" then
        val = 0
    end
    return math.max(ZONE_ALERT_MIN_EXTRA_PX, math.min(ZONE_ALERT_MAX_EXTRA_PX, math.floor(val + 0.5)))
end

function SW:GetEffectiveAlertRowHeight()
    return math.max(20, ZONE_ALERT_BASE_ROW_HEIGHT + self:GetAlertExtraHeightPx())
end

function SW:IsAlertPositionLocked()
    return not not (self.sv and self.sv.alertPositionLocked)
end

function SW:SetAlertPositionLocked(locked)
    if not self.sv then return end
    self.sv.alertPositionLocked = not not locked
    if self.sv.alertPositionLocked then
        self:StopZoneAlertDrag()
    end
    self:UpdateReminderEditorVisuals()
end

function SW:IsZoneAlertEnabled()
    if not self.sv or self.sv.zoneAlertEnabled == nil then
        return true
    end
    return not not self.sv.zoneAlertEnabled
end

function SW:SetZoneAlertEnabled(enabled)
    if not self.sv then return end
    self.sv.zoneAlertEnabled = not not enabled
    self:UpdateZoneAlertToggleVisuals()
end

function SW:GetZoneAlertDurationSec()
    local val = self.sv and tonumber(self.sv.zoneAlertDurationSec)
    if type(val) ~= "number" then
        val = ZONE_ALERT_DEFAULT_DURATION_SEC
    end
    return math.max(ZONE_ALERT_MIN_DURATION_SEC, math.min(ZONE_ALERT_MAX_DURATION_SEC, math.floor(val + 0.5)))
end

function SW:GetZoneAlertDurationMs()
    return self:GetZoneAlertDurationSec() * 1000
end

function SW:CollectMatchingFavoriteLeadsForZone(zoneName)
    local normZone = NormalizeZoneCompareName(zoneName)
    if normZone == "" or not self.sv or not self.sv.favorites then
        return {}
    end

    self:SyncFavoriteOrder()
    local matches = {}

    for _, key in ipairs(self.sv.favoriteOrder or {}) do
        local entry = self.sv.favorites[key]
        if entry then
            local isSet = (type(entry) == "table" and entry.isSet) or (string.sub(tostring(key), 1, 4) == "set:")
            local aid = (type(entry) == "table" and entry.id) or tonumber(string.match(tostring(key), "%d+")) or key
            local fallbackName = (type(entry) == "table" and entry.name) or tostring(key)
            local detail = SW_GetAntiquityDetails(aid, fallbackName, isSet)

            if detail.isSet then
                for _, p in ipairs(detail.pieces or {}) do
                    if p.hasLead and NormalizeZoneCompareName(p.zoneText) == normZone then
                        table.insert(matches, {
                            name = tostring(p.name),
                            icon = p.icon or PIECE_UNKNOWN_TEX,
                            r = p.r or 0.95,
                            g = p.g or 0.90,
                            b = p.b or 0.72,
                            leadText = p.leadText,
                            leadRemainingSec = p.leadRemainingSec,
                        })
                    end
                end
            else
                if detail.hasLead and NormalizeZoneCompareName(detail.zoneText) == normZone then
                    table.insert(matches, {
                        name = tostring(detail.name),
                        icon = detail.icon or PIECE_UNKNOWN_TEX,
                        r = detail.r or 0.95,
                        g = detail.g or 0.90,
                        b = detail.b or 0.72,
                        leadText = detail.leadText,
                        leadRemainingSec = detail.leadRemainingSec,
                    })
                end
            end
        end
    end

    return matches
end

function SW:SaveZoneAlertPosition(banner)
    if not banner or not self.sv then return end
    local left = type(banner.GetLeft) == "function" and banner:GetLeft() or nil
    local top = type(banner.GetTop) == "function" and banner:GetTop() or nil
    if type(left) ~= "number" or type(top) ~= "number" then return end

    local screenW, screenH = GuiRoot and GuiRoot:GetDimensions() or 1920, 1080
    local w = type(banner.GetWidth) == "function" and banner:GetWidth() or 300
    local h = type(banner.GetHeight) == "function" and banner:GetHeight() or 72

    local clampedLeft = math.max(0, math.min(math.max(0, screenW - w), left))
    local clampedTop = math.max(0, math.min(math.max(0, screenH - h), top))

    local editToNormalYOffset = self.reminderEditMode and (ZONE_ALERT_EDIT_ROW_Y - ZONE_ALERT_NORMAL_ROW_Y) or 0
    local savedX = math.floor(clampedLeft + 0.5)
    local savedY = math.floor(clampedTop + editToNormalYOffset + 0.5)

    self.sv.alertPosition = {
        point = TOPLEFT,
        relPoint = TOPLEFT,
        x = savedX,
        y = savedY,
    }

    banner:ClearAnchors()
    banner:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, savedX, math.floor(clampedTop + 0.5))
end

function SW:ApplyZoneAlertPosition(banner)
    if not banner then return end
    banner:ClearAnchors()

    local pos = self.sv and self.sv.alertPosition
    if type(pos) == "table" and type(pos.x) == "number" and type(pos.y) == "number" then
        local pt = pos.point or TOPLEFT
        local rpt = pos.relPoint or TOPLEFT
        local applyY = pos.y
        if self.reminderEditMode then
            applyY = math.max(0, pos.y - (ZONE_ALERT_EDIT_ROW_Y - ZONE_ALERT_NORMAL_ROW_Y))
        end
        banner:SetAnchor(pt, GuiRoot, rpt, pos.x, applyY)
    else
        banner:SetAnchor(ZONE_ALERT_DEFAULT_ANCHOR_POINT, GuiRoot, ZONE_ALERT_DEFAULT_REL_POINT, ZONE_ALERT_DEFAULT_X, ZONE_ALERT_DEFAULT_Y)
    end
end

function SW:StopZoneAlertDrag()
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_ZoneAlertDragLoop")
    self._zoneAlertDrag = nil
end

function SW:BeginZoneAlertDrag(banner)
    if not banner or self:IsAlertPositionLocked() then return end
    self:StopZoneAlertDrag()

    local mx, my = self:ReadMousePosition(banner)
    local left = type(banner.GetLeft) == "function" and banner:GetLeft() or 0
    local top = type(banner.GetTop) == "function" and banner:GetTop() or 0

    if type(mx) ~= "number" or type(my) ~= "number" then return end

    self._zoneAlertDrag = {
        startMouseX = mx,
        startMouseY = my,
        startLeft = left,
        startTop = top,
        moved = false,
    }

    EVENT_MANAGER:RegisterForUpdate(SW.name .. "_ZoneAlertDragLoop", 10, function()
        if self:IsAlertPositionLocked() then
            self:StopZoneAlertDrag()
            return
        end

        local drag = self._zoneAlertDrag
        if not drag or not self.zoneAlertBanner or self.zoneAlertBanner:IsHidden() then
            self:StopZoneAlertDrag()
            return
        end

        if type(IsMouseButtonDown) == "function" and not IsMouseButtonDown(MOUSE_BUTTON_INDEX_LEFT) then
            local didMove = drag.moved
            self:StopZoneAlertDrag()
            if didMove then
                self:SaveZoneAlertPosition(self.zoneAlertBanner)
            end
            return
        end

        local curX, curY = self:ReadMousePosition(self.zoneAlertBanner)
        if type(curX) == "number" and type(curY) == "number" then
            local dx = curX - drag.startMouseX
            local dy = curY - drag.startMouseY
            if not drag.moved and (math.abs(dx) >= DRAG_THRESHOLD_PX or math.abs(dy) >= DRAG_THRESHOLD_PX) then
                drag.moved = true
            end
            if drag.moved then
                self.zoneAlertBanner:ClearAnchors()
                self.zoneAlertBanner:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, drag.startLeft + dx, drag.startTop + dy)
            end
        end
    end)
end

function SW:SetEditModeWorldInteractionLocked(locked)
    if locked then
        if self._editInteractionLocked then return end
        self._editInteractionLocked = true

        if type(SetGameCameraInteractive) == "function" then
            local prevInteractive = true
            if type(IsGameCameraInteractive) == "function" then
                prevInteractive = IsGameCameraInteractive() and true or false
            end
            self._prevCameraInteractive = prevInteractive
            pcall(SetGameCameraInteractive, false)
        end

        if ACTION_LAYER_MANAGER and type(ACTION_LAYER_MANAGER.SetLayerActive) == "function" then
            self._disabledActionLayers = self._disabledActionLayers or {}
            local layersToDisable = { "Movement", "Hotbar", "Siege", "Mount", "RadialMenus" }
            for _, layerName in ipairs(layersToDisable) do
                local isActive = type(ACTION_LAYER_MANAGER.IsLayerActiveByName) == "function" and ACTION_LAYER_MANAGER:IsLayerActiveByName(layerName)
                if isActive == nil or isActive then
                    self._disabledActionLayers[layerName] = true
                    pcall(ACTION_LAYER_MANAGER.SetLayerActive, ACTION_LAYER_MANAGER, layerName, false)
                end
            end
        end
    else
        if not self._editInteractionLocked then return end
        self._editInteractionLocked = false

        if type(SetGameCameraInteractive) == "function" and self._prevCameraInteractive ~= nil then
            pcall(SetGameCameraInteractive, self._prevCameraInteractive)
            self._prevCameraInteractive = nil
        end

        if ACTION_LAYER_MANAGER and type(ACTION_LAYER_MANAGER.SetLayerActive) == "function" and self._disabledActionLayers then
            for layerName, wasDisabled in pairs(self._disabledActionLayers) do
                if wasDisabled then
                    pcall(ACTION_LAYER_MANAGER.SetLayerActive, ACTION_LAYER_MANAGER, layerName, true)
                end
            end
            self._disabledActionLayers = nil
        end
    end
end

function SW:EnsureEditInteractionBlocker()
    if self.editInteractionBlocker then return self.editInteractionBlocker end

    local wm = WINDOW_MANAGER
    local blocker = wm:CreateControl("ScryWatchEditInteractionBlocker", GuiRoot, CT_TOPLEVELCONTROL)
    blocker:SetAnchorFill(GuiRoot)
    blocker:SetDrawTier(DT_HIGH)
    blocker:SetDrawLayer(DL_BACKGROUND)
    blocker:SetDrawLevel(200)
    blocker:SetMouseEnabled(true)
    if type(blocker.SetKeyboardEnabled) == "function" then
        blocker:SetKeyboardEnabled(true)
    end
    blocker:SetHidden(true)

    blocker:SetHandler("OnMouseDown", function() end)
    blocker:SetHandler("OnMouseUp", function() end)
    if type(blocker.SetHandler) == "function" then
        blocker:SetHandler("OnKeyDown", function() return true end)
    end

    self.editInteractionBlocker = blocker
    return blocker
end

function SW:SetEditModeBackgroundLock(active)
    local blocker = self:EnsureEditInteractionBlocker()
    if blocker then
        blocker:SetHidden(not active)
    end

    self:SetEditModeWorldInteractionLocked(not not active)
    self._suppressCodexHooks = not not active
    local root = FindCodexRoot()

    if active then
        -- remember whether the Codex was really on screen: an editor started from the HUD (Codex
        -- closed) must not pop the Codex up when it ends
        local codexShown = root and type(root.IsHidden) == "function" and not root:IsHidden()
        self._editStartedWithCodexOpen = not not codexShown
        if root and type(root.SetHidden) == "function" then
            root:SetHidden(true)
        end
        self:SetRightBackgroundVisible(false)
        if self.favPanel then
            self.favPanel:SetHidden(true)
        end
        self:SetOptionsPopupOpen(false)
    else
        local shouldReopenFav = self._reopenFavoritesAfterEdit
        self._reopenFavoritesAfterEdit = false

        local startedOpen = self._editStartedWithCodexOpen
        self._editStartedWithCodexOpen = nil
        if startedOpen == false then
            return   -- the Codex was closed when the editor started: leave it closed
        end

        if root and type(root.SetHidden) == "function" then
            root:SetHidden(false)
        end

        if shouldReopenFav then
            self.favoritesOnly = true
            if self.sv then
                self.sv.favoritesOnly = true
            end
            self:UpdateFavoriteIconVisual()
            self:AttachToCodex()
            self:SetRightBackgroundVisible(true)
            self:RefreshFavoritesView()
        else
            self:AttachToCodex()
            self:RefreshFavoritesView()
        end
    end
end

function SW:UpdateSliderThumbFromValue(banner, extraPx)
    if not banner or not banner.sliderThumb or not banner.sliderTrack then return end
    local trackW = banner.sliderTrackWidth or 140
    local thumbW = banner.sliderThumbWidth or 12
    local usableW = math.max(10, trackW - thumbW)
    local ratio = (extraPx - ZONE_ALERT_MIN_EXTRA_PX) / (ZONE_ALERT_MAX_EXTRA_PX - ZONE_ALERT_MIN_EXTRA_PX)
    ratio = math.max(0, math.min(1, ratio))
    local thumbX = math.floor((ratio * usableW) + 0.5)
    banner.sliderThumb:ClearAnchors()
    banner.sliderThumb:SetAnchor(LEFT, banner.sliderTrack, LEFT, thumbX, 0)
end

function SW:UpdateDurationSliderThumbFromValue(banner, durationSec)
    if not banner or not banner.durationSliderThumb or not banner.durationSliderTrack then return end
    local trackW = banner.durationSliderTrackWidth or 140
    local thumbW = banner.durationSliderThumbWidth or 12
    local usableW = math.max(10, trackW - thumbW)
    local ratio = (durationSec - ZONE_ALERT_MIN_DURATION_SEC) / (ZONE_ALERT_MAX_DURATION_SEC - ZONE_ALERT_MIN_DURATION_SEC)
    ratio = math.max(0, math.min(1, ratio))
    local thumbX = math.floor((ratio * usableW) + 0.5)
    banner.durationSliderThumb:ClearAnchors()
    banner.durationSliderThumb:SetAnchor(LEFT, banner.durationSliderTrack, LEFT, thumbX, 0)
end

function SW:CreateLockIcon(button, prefix, drawLevel)
    local icon = {}
    local function Part(name, width, height)
        local texture = WINDOW_MANAGER:CreateControl(prefix .. name, button, CT_TEXTURE)
        texture:SetDimensions(width, height)
        texture:SetDrawTier(DT_HIGH)
        texture:SetDrawLayer(DL_OVERLAY)
        texture:SetDrawLevel(drawLevel)
        texture:SetMouseEnabled(false)
        texture:SetHidden(true)
        return texture
    end
    icon.body = Part("Body", 12, 9)
    icon.body:SetAnchor(BOTTOMLEFT, button, BOTTOMLEFT, 1, -4)
    icon.left = Part("Left", 2, 6)
    icon.left:SetAnchor(BOTTOMLEFT, icon.body, TOPLEFT, 2, 0)
    icon.right = Part("Right", 2, 6)
    icon.right:SetAnchor(BOTTOMRIGHT, icon.body, TOPRIGHT, -2, 0)
    icon.top = Part("Top", 8, 2)
    icon.top:SetAnchor(BOTTOMLEFT, icon.left, TOPLEFT, 0, 0)
    icon.hole = Part("Hole", 2, 3)
    icon.hole:SetAnchor(CENTER, icon.body, CENTER, 0, 0)
    return icon
end

function SW:UpdateLockIcon(icon, locked, hovering, visible)
    if not icon then return end
    local r, g, b = 0.83, 0.83, 0.83
    if locked then r, g, b = 0.42, 0.77, 0.47 end
    if hovering then
        if locked then r, g, b = 0.70, 1.0, 0.74 else r, g, b = 1.0, 0.93, 0.55 end
    end
    for name, part in pairs(icon) do
        if name == "hole" then
            part:SetColor(0.05, 0.05, 0.06, 0.95)
        else
            part:SetColor(r, g, b, 1.0)
        end
        part:SetHidden(not visible)
    end
    icon.right:SetHidden(not visible or not locked)
    icon.top:SetWidth(locked and 8 or 5)
end

function SW:UpdateZoneAlertToggleVisuals()
    local banner = self.zoneAlertBanner
    if not banner or not banner.zoneAlertToggleLabel then return end
    local label = banner.zoneAlertToggleLabel
    local hovering = not not banner._zoneAlertHovering
    if self:IsZoneAlertEnabled() then
        label:SetText(hovering and "|cB2FFBE[Enabled]|r" or "|c6BC478[Enabled]|r")
        if hovering then label:SetColor(0.70, 1.0, 0.75, 1.0)
        else label:SetColor(0.42, 0.77, 0.47, 1.0) end
    else
        label:SetText(hovering and "|cFFA0A0[Disabled]|r" or "|cD46A6A[Disabled]|r")
        if hovering then label:SetColor(1.0, 0.63, 0.63, 1.0)
        else label:SetColor(0.83, 0.42, 0.42, 1.0) end
    end
    label:SetAlpha(hovering and 1.0 or 0.92)
    local textWidth = label:GetTextWidth()
    if type(textWidth) == "number" and textWidth > 0 then
        local width = math.ceil(textWidth)
        if banner.zoneAlertRow:GetWidth() ~= width then
            banner.zoneAlertRow:SetWidth(width)
            banner.zoneAlertToggleBtn:SetWidth(width)
        end
    end
end

function SW:UpdateReminderEditorVisuals()
    local banner = self.zoneAlertBanner
    if not banner then return end

    local inEdit = not not self.reminderEditMode
    local locked = self:IsAlertPositionLocked()
    local extraPx = self:GetAlertExtraHeightPx()

    if banner.editBorder then
        banner.editBorder:SetHidden(not inEdit)
    end
    if banner.editBadge then
        banner.editBadge:SetHidden(not inEdit)
    end
    if banner.confirmBtn and banner.confirmLabel then
        banner.confirmBtn:SetHidden(not inEdit)
        if not banner._confirmHovering then
            banner.confirmLabel:SetText("|c6BC478[Confirm]|r")
            banner.confirmLabel:SetColor(0.42, 0.77, 0.47, 1.0)
            banner.confirmLabel:SetAlpha(0.92)
        end
    end
    if banner.lockBtn then
        banner.lockBtn:SetHidden(not inEdit)
        self:UpdateLockIcon(banner.lockIcon, locked, banner._lockHovering, inEdit)
    end
    if banner.zoneAlertRow and banner.zoneAlertToggleLabel then
        banner.zoneAlertRow:SetHidden(not inEdit)
        self:UpdateZoneAlertToggleVisuals()
    end
    if banner.heightControls then
        banner.heightControls:SetHidden(not inEdit)
    end
    if banner.heightValueLabel then
        local sign = extraPx > 0 and "+" or ""
        banner.heightValueLabel:SetText(string.format("Scale (%s%dpx)", sign, extraPx))
    end
    if not self._heightSliderDragging then
        self:UpdateSliderThumbFromValue(banner, extraPx)
    end

    local durationSec = self:GetZoneAlertDurationSec()
    if banner.durationControls then
        banner.durationControls:SetHidden(not inEdit)
    end
    if banner.durationValueLabel then
        banner.durationValueLabel:SetText(string.format("Duration: %ds", durationSec))
    end
    if not self._durationSliderDragging then
        self:UpdateDurationSliderThumbFromValue(banner, durationSec)
    end
end

function SW:SetAlertExtraHeightPx(newPx)
    if not self.sv then return end
    local rounded = math.floor((tonumber(newPx) or 0) + 0.5)
    local clamped = math.max(ZONE_ALERT_MIN_EXTRA_PX, math.min(ZONE_ALERT_MAX_EXTRA_PX, rounded))
    if self.sv.alertExtraHeightPx == clamped then
        self:UpdateReminderEditorVisuals()
        return
    end
    self.sv.alertExtraHeightPx = clamped
    self:UpdateReminderEditorVisuals()

    if self.reminderEditMode then
        self:RenderZoneAlertEntries(BuildDemoReminderItems(), true, false)
    elseif self.zoneAlertBanner and not self.zoneAlertBanner:IsHidden() then
        self:ShowZoneAlertForCurrentZone()
    end
end

function SW:StopHeightSliderDrag()
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_HeightSliderDragLoop")
    if self._heightSliderDragging then
        self._heightSliderDragging = false
        self:UpdateReminderEditorVisuals()
    end
end

function SW:SetZoneAlertDurationSec(newSec)
    if not self.sv then return end
    local rounded = math.floor((tonumber(newSec) or ZONE_ALERT_DEFAULT_DURATION_SEC) + 0.5)
    local clamped = math.max(ZONE_ALERT_MIN_DURATION_SEC, math.min(ZONE_ALERT_MAX_DURATION_SEC, rounded))
    if self.sv.zoneAlertDurationSec == clamped then
        self:UpdateReminderEditorVisuals()
        return
    end
    self.sv.zoneAlertDurationSec = clamped
    self:UpdateReminderEditorVisuals()
end

function SW:StopDurationSliderDrag()
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_DurationSliderDragLoop")
    if self._durationSliderDragging then
        self._durationSliderDragging = false
        self:UpdateReminderEditorVisuals()
    end
end

function SW:BeginDurationSliderDrag(banner)
    if not banner or not banner.durationSliderTrack then return end
    self:StopDurationSliderDrag()
    self._durationSliderDragging = true

    local trackLeft = banner.durationSliderTrack:GetLeft()
    local trackW = banner.durationSliderTrackWidth or banner.durationSliderTrack:GetWidth() or 140
    local thumbW = banner.durationSliderThumbWidth or 12
    local usableW = math.max(10, trackW - thumbW)
    local lastSteppedVal = nil

    local function UpdateFromMouse()
        if type(trackLeft) ~= "number" then
            trackLeft = banner.durationSliderTrack:GetLeft()
        end
        if type(trackLeft) ~= "number" then return end

        local mx = self:ReadMousePosition(banner.durationSliderTrack)
        if type(mx) ~= "number" then return end

        local rawOffset = (mx - trackLeft) - (thumbW * 0.5)
        local clampedOffset = math.max(0, math.min(usableW, rawOffset))
        local ratio = clampedOffset / usableW
        local exactVal = ZONE_ALERT_MIN_DURATION_SEC + (ratio * (ZONE_ALERT_MAX_DURATION_SEC - ZONE_ALERT_MIN_DURATION_SEC))
        local steppedVal = math.floor(exactVal + 0.5)

        if banner.durationSliderThumb then
            banner.durationSliderThumb:ClearAnchors()
            banner.durationSliderThumb:SetAnchor(LEFT, banner.durationSliderTrack, LEFT, math.floor(clampedOffset + 0.5), 0)
        end

        if steppedVal ~= lastSteppedVal then
            lastSteppedVal = steppedVal
            self:SetZoneAlertDurationSec(steppedVal)
        end
    end

    UpdateFromMouse()

    EVENT_MANAGER:RegisterForUpdate(SW.name .. "_DurationSliderDragLoop", 15, function()
        if not self._durationSliderDragging then
            self:StopDurationSliderDrag()
            return
        end
        if type(IsMouseButtonDown) == "function" and not IsMouseButtonDown(MOUSE_BUTTON_INDEX_LEFT) then
            self:StopDurationSliderDrag()
            return
        end
        UpdateFromMouse()
    end)
end

function SW:BeginHeightSliderDrag(banner)
    if not banner or not banner.sliderTrack then return end
    self:StopHeightSliderDrag()
    self._heightSliderDragging = true

    local trackLeft = banner.sliderTrack:GetLeft()
    local trackW = banner.sliderTrackWidth or banner.sliderTrack:GetWidth() or 140
    local thumbW = banner.sliderThumbWidth or 12
    local usableW = math.max(10, trackW - thumbW)
    local lastSteppedVal = nil

    local function UpdateFromMouse()
        if type(trackLeft) ~= "number" then
            trackLeft = banner.sliderTrack:GetLeft()
        end
        if type(trackLeft) ~= "number" then return end

        local mx = self:ReadMousePosition(banner.sliderTrack)
        if type(mx) ~= "number" then return end

        local rawOffset = (mx - trackLeft) - (thumbW * 0.5)
        local clampedOffset = math.max(0, math.min(usableW, rawOffset))
        local ratio = clampedOffset / usableW
        local exactVal = ZONE_ALERT_MIN_EXTRA_PX + (ratio * (ZONE_ALERT_MAX_EXTRA_PX - ZONE_ALERT_MIN_EXTRA_PX))
        local steppedVal = math.floor(exactVal + 0.5)

        if banner.sliderThumb then
            banner.sliderThumb:ClearAnchors()
            banner.sliderThumb:SetAnchor(LEFT, banner.sliderTrack, LEFT, math.floor(clampedOffset + 0.5), 0)
        end

        if steppedVal ~= lastSteppedVal then
            lastSteppedVal = steppedVal
            self:SetAlertExtraHeightPx(steppedVal)
        end
    end

    UpdateFromMouse()

    EVENT_MANAGER:RegisterForUpdate(SW.name .. "_HeightSliderDragLoop", 15, function()
        if not self._heightSliderDragging then
            self:StopHeightSliderDrag()
            return
        end
        if type(IsMouseButtonDown) == "function" and not IsMouseButtonDown(MOUSE_BUTTON_INDEX_LEFT) then
            self:StopHeightSliderDrag()
            return
        end
        UpdateFromMouse()
    end)
end

function SW:EnsureMiniEditTooltip()
    if self.miniEditTooltip then return self.miniEditTooltip end

    local wm = WINDOW_MANAGER
    local tip = wm:CreateControl("ScryWatchMiniEditTooltip", GuiRoot, CT_TOPLEVELCONTROL)
    tip:SetDimensions(332, 48)
    tip:SetDrawTier(DT_HIGH)
    tip:SetDrawLayer(DL_OVERLAY)
    tip:SetDrawLevel(450)
    tip:SetMouseEnabled(false)
    tip:SetHidden(true)

    local bg = wm:CreateControl("ScryWatchMiniEditTooltipBg", tip, CT_BACKDROP)
    bg:SetAnchorFill(tip)
    bg:SetCenterColor(0.08, 0.08, 0.09, 0.95)
    bg:SetEdgeColor(0.55, 0.55, 0.58, 0.90)
    bg:SetEdgeTexture("", 1, 1, 1, 0)
    bg:SetDrawTier(DT_HIGH)
    bg:SetDrawLayer(DL_OVERLAY)
    bg:SetDrawLevel(451)

    local label = wm:CreateControl("ScryWatchMiniEditTooltipLabel", tip, CT_LABEL)
    label:SetFont("ZoFontGameSmall")
    label:SetColor(0.88, 0.88, 0.90, 1.0)
    label:SetAnchor(TOPLEFT, tip, TOPLEFT, 9, 7)
    label:SetAnchor(BOTTOMRIGHT, tip, BOTTOMRIGHT, -9, -7)
    label:SetDrawTier(DT_HIGH)
    label:SetDrawLayer(DL_OVERLAY)
    label:SetDrawLevel(452)

    tip.label = label
    self.miniEditTooltip = tip
    return tip
end

function SW:ShowMiniEditTooltip(anchorCtrl, text)
    if not anchorCtrl or not text or not self.reminderEditMode then return end
    local tip = self:EnsureMiniEditTooltip()
    tip.label:SetText(text)

    tip:ClearAnchors()
    tip:SetAnchor(BOTTOMLEFT, anchorCtrl, TOPLEFT, 0, -6)
    tip:SetHidden(false)
end

function SW:HideMiniEditTooltip()
    if self.miniEditTooltip then
        self.miniEditTooltip:SetHidden(true)
    end
end

-- Small text tooltip (same look as the Reminder editor tips) that works outside edit mode too.
-- where: "right" of the anchor (default), "below" it or "above" it.
function SW:ShowInfoTooltip(anchorCtrl, text, where)
    if not anchorCtrl or not text then return end
    local tip = self:EnsureMiniEditTooltip()
    tip.label:SetText(text)
    tip:ClearAnchors()
    if where == "below" then
        tip:SetAnchor(TOPLEFT, anchorCtrl, BOTTOMLEFT, 0, 6)
    elseif where == "above" then
        tip:SetAnchor(BOTTOMLEFT, anchorCtrl, TOPLEFT, 0, -6)
    else
        tip:SetAnchor(TOPLEFT, anchorCtrl, TOPRIGHT, 10, 0)
    end
    tip:SetHidden(false)
end

function SW:HideInfoTooltip()
    self:HideMiniEditTooltip()
end

function SW:EnsureZoneAlertBanner()
    if self.zoneAlertBanner then return self.zoneAlertBanner end

    local wm = WINDOW_MANAGER
    local banner = wm:CreateControl("ScryWatchZoneLeadAlert", GuiRoot, CT_TOPLEVELCONTROL)
    banner:SetDimensions(390, 174)
    banner:SetDrawTier(DT_HIGH)
    banner:SetDrawLayer(DL_OVERLAY)
    banner:SetDrawLevel(300)
    banner:SetMouseEnabled(true)
    banner:SetMovable(false)
    banner:SetHidden(true)

    local editBorder = wm:CreateControl("ScryWatchZoneLeadAlertEditBorder", banner, CT_BACKDROP)
    editBorder:SetAnchorFill(banner)
    editBorder:SetCenterColor(0.05, 0.06, 0.08, 0.82)
    editBorder:SetEdgeColor(0.88, 0.74, 0.28, 0.92)
    editBorder:SetEdgeTexture("", 1, 1, 1, 0)
    editBorder:SetDrawTier(DT_HIGH)
    editBorder:SetDrawLayer(DL_BACKGROUND)
    editBorder:SetDrawLevel(1)
    editBorder:SetMouseEnabled(false)
    editBorder:SetHidden(true)

    local editBadge = wm:CreateControl("ScryWatchZoneLeadAlertEditBadge", banner, CT_LABEL)
    editBadge:SetFont("ZoFontGameBold")
    editBadge:SetAnchor(BOTTOM, banner, TOP, 0, -2)
    editBadge:SetColor(1.0, 0.82, 0.28, 1.0)
    editBadge:SetDrawTier(DT_HIGH)
    editBadge:SetDrawLayer(DL_OVERLAY)
    editBadge:SetDrawLevel(315)
    editBadge:SetText("[EDIT MODE]")
    editBadge:SetHidden(true)

    local titleLabel = wm:CreateControl("ScryWatchZoneLeadAlertTitle", banner, CT_LABEL)
    titleLabel:SetFont("ZoFontWinH4")
    titleLabel:SetAnchor(TOPLEFT, banner, TOPLEFT, 10, 6)
    titleLabel:SetColor(0.95, 0.88, 0.52, 1.0)
    titleLabel:SetDrawTier(DT_HIGH)
    titleLabel:SetDrawLayer(DL_OVERLAY)
    titleLabel:SetDrawLevel(320)
    titleLabel:SetText("ScryWatch")

    local confirmBtn = wm:CreateControl("ScryWatchZoneLeadAlertConfirmBtn", banner, CT_CONTROL)
    confirmBtn:SetDimensions(74, 22)
    confirmBtn:SetAnchor(LEFT, titleLabel, RIGHT, 8, 0)
    confirmBtn:SetDrawTier(DT_HIGH)
    confirmBtn:SetDrawLayer(DL_OVERLAY)
    confirmBtn:SetDrawLevel(325)
    confirmBtn:SetMouseEnabled(true)
    confirmBtn:SetHidden(true)

    local confirmLabel = wm:CreateControl("ScryWatchZoneLeadAlertConfirmLabel", confirmBtn, CT_LABEL)
    confirmLabel:SetFont("ZoFontGameBold")
    confirmLabel:SetAnchor(LEFT, confirmBtn, LEFT, 0, 0)
    confirmLabel:SetDrawTier(DT_HIGH)
    confirmLabel:SetDrawLayer(DL_OVERLAY)
    confirmLabel:SetDrawLevel(326)
    confirmLabel:SetText("|c6BC478[Confirm]|r")

    confirmBtn:SetHandler("OnMouseEnter", function()
        banner._confirmHovering = true
        confirmLabel:SetText("|cB2FFBE[Confirm]|r")
        confirmLabel:SetColor(0.70, 1.0, 0.75, 1.0)
        confirmLabel:SetAlpha(1.0)
    end)
    confirmBtn:SetHandler("OnMouseExit", function()
        banner._confirmHovering = false
        self:UpdateReminderEditorVisuals()
    end)
    confirmBtn:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
            self:ConfirmReminderEditMode()
        end
    end)

    local lockBtn = wm:CreateControl("ScryWatchZoneLeadAlertLockBtn", banner, CT_CONTROL)
    lockBtn:SetDimensions(16, 22)
    lockBtn:SetAnchor(TOPRIGHT, banner, TOPRIGHT, -10, 6)
    lockBtn:SetDrawTier(DT_HIGH)
    lockBtn:SetDrawLayer(DL_OVERLAY)
    lockBtn:SetDrawLevel(325)
    lockBtn:SetMouseEnabled(true)
    lockBtn:SetHidden(true)

    local lockIcon = self:CreateLockIcon(lockBtn, "ScryWatchZoneLeadAlertLockIcon", 327)

    lockBtn:SetHandler("OnMouseEnter", function()
        banner._lockHovering = true
        self:UpdateReminderEditorVisuals()
        local text = self:IsAlertPositionLocked()
            and "Position locked. Click to unlock, then drag the reminder to move it."
            or "Position unlocked. Drag the reminder to move it, click to lock."
        self:ShowMiniEditTooltip(lockBtn, text)
    end)
    lockBtn:SetHandler("OnMouseExit", function()
        banner._lockHovering = false
        self:UpdateReminderEditorVisuals()
        self:HideMiniEditTooltip()
    end)
    lockBtn:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
            self:SetAlertPositionLocked(not self:IsAlertPositionLocked())
            self:HideMiniEditTooltip()
        end
    end)

    local zoneAlertRow = wm:CreateControl("ScryWatchZoneLeadAlertEnableRow", banner, CT_CONTROL)
    zoneAlertRow:SetDimensions(84, 20)
    zoneAlertRow:SetAnchor(LEFT, titleLabel, RIGHT, 8, 0)
    zoneAlertRow:SetDrawTier(DT_HIGH)
    zoneAlertRow:SetDrawLayer(DL_OVERLAY)
    zoneAlertRow:SetDrawLevel(325)
    zoneAlertRow:SetMouseEnabled(true)
    zoneAlertRow:SetHidden(true)

    local zoneAlertToggleBtn = wm:CreateControl("ScryWatchZoneLeadAlertEnableBtn", zoneAlertRow, CT_CONTROL)
    zoneAlertToggleBtn:SetDimensions(84, 20)
    zoneAlertToggleBtn:SetAnchor(LEFT, zoneAlertRow, LEFT, 0, 0)
    zoneAlertToggleBtn:SetDrawTier(DT_HIGH)
    zoneAlertToggleBtn:SetDrawLayer(DL_OVERLAY)
    zoneAlertToggleBtn:SetDrawLevel(326)
    zoneAlertToggleBtn:SetMouseEnabled(true)

    local zoneAlertToggleLabel = wm:CreateControl("ScryWatchZoneLeadAlertEnableLabel", zoneAlertToggleBtn, CT_LABEL)
    zoneAlertToggleLabel:SetFont("ZoFontGameBold")
    zoneAlertToggleLabel:SetAnchor(LEFT, zoneAlertToggleBtn, LEFT, 0, 0)
    zoneAlertToggleLabel:SetDrawTier(DT_HIGH)
    zoneAlertToggleLabel:SetDrawLayer(DL_OVERLAY)
    zoneAlertToggleLabel:SetDrawLevel(327)
    zoneAlertToggleLabel:SetText("|c6BC478[Enabled]|r")
    confirmBtn:ClearAnchors()
    confirmBtn:SetAnchor(LEFT, zoneAlertToggleLabel, RIGHT, 6, 0)

    local ZONE_ALERT_INFO_TEXT = "If enabled, this alert pops up when you enter a zone with a favorited lead."

    zoneAlertRow:SetHandler("OnMouseEnter", function()
        self:ShowMiniEditTooltip(zoneAlertRow, ZONE_ALERT_INFO_TEXT)
    end)
    zoneAlertRow:SetHandler("OnMouseExit", function()
        if not banner._zoneAlertHovering then
            self:HideMiniEditTooltip()
        end
    end)

    zoneAlertToggleBtn:SetHandler("OnMouseEnter", function()
        banner._zoneAlertHovering = true
        self:UpdateZoneAlertToggleVisuals()
        self:ShowMiniEditTooltip(zoneAlertRow, ZONE_ALERT_INFO_TEXT)
    end)
    zoneAlertToggleBtn:SetHandler("OnMouseExit", function()
        banner._zoneAlertHovering = false
        self:UpdateZoneAlertToggleVisuals()
        self:HideMiniEditTooltip()
    end)
    zoneAlertToggleBtn:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
            self:SetZoneAlertEnabled(not self:IsZoneAlertEnabled())
        end
    end)

    local heightControls = wm:CreateControl("ScryWatchZoneLeadAlertHeightBox", banner, CT_CONTROL)
    heightControls:SetDimensions(370, 22)
    heightControls:SetAnchor(TOPLEFT, titleLabel, BOTTOMLEFT, 0, 4)
    heightControls:SetDrawTier(DT_HIGH)
    heightControls:SetDrawLayer(DL_OVERLAY)
    heightControls:SetDrawLevel(325)
    heightControls:SetMouseEnabled(false)
    heightControls:SetHidden(true)

    local heightValueLabel = wm:CreateControl("ScryWatchZoneLeadAlertHeightLabel", heightControls, CT_LABEL)
    heightValueLabel:SetFont("ZoFontGame")
    heightValueLabel:SetDimensions(112, 20)
    heightValueLabel:SetAnchor(LEFT, heightControls, LEFT, 0, 0)
    heightValueLabel:SetColor(0.92, 0.90, 0.82, 1.0)
    heightValueLabel:SetDrawTier(DT_HIGH)
    heightValueLabel:SetDrawLayer(DL_OVERLAY)
    heightValueLabel:SetDrawLevel(326)
    heightValueLabel:SetText("Scale (0px)")

    local minPxLabel = wm:CreateControl("ScryWatchZoneLeadAlertMinPx", heightControls, CT_LABEL)
    minPxLabel:SetFont("ZoFontGame")
    minPxLabel:SetDimensions(42, 20)
    minPxLabel:SetAnchor(LEFT, heightValueLabel, RIGHT, 4, 0)
    minPxLabel:SetColor(0.75, 0.75, 0.78, 1.0)
    minPxLabel:SetDrawTier(DT_HIGH)
    minPxLabel:SetDrawLayer(DL_OVERLAY)
    minPxLabel:SetDrawLevel(326)
    minPxLabel:SetText(tostring(ZONE_ALERT_MIN_EXTRA_PX) .. "px")

    local trackW = 140
    local thumbW = 12
    local sliderTrack = wm:CreateControl("ScryWatchZoneLeadAlertSliderTrack", heightControls, CT_BACKDROP)
    sliderTrack:SetDimensions(trackW, 8)
    sliderTrack:SetAnchor(LEFT, minPxLabel, RIGHT, 6, 0)
    sliderTrack:SetCenterColor(0.16, 0.16, 0.19, 0.95)
    sliderTrack:SetEdgeColor(0.55, 0.50, 0.36, 0.90)
    sliderTrack:SetEdgeTexture("", 1, 1, 1, 0)
    sliderTrack:SetDrawTier(DT_HIGH)
    sliderTrack:SetDrawLayer(DL_OVERLAY)
    sliderTrack:SetDrawLevel(326)
    sliderTrack:SetMouseEnabled(true)

    local sliderThumb = wm:CreateControl("ScryWatchZoneLeadAlertSliderThumb", sliderTrack, CT_TEXTURE)
    sliderThumb:SetDimensions(thumbW, 14)
    sliderThumb:SetAnchor(LEFT, sliderTrack, LEFT, 0, 0)
    sliderThumb:SetColor(0.95, 0.82, 0.34, 1.0)
    sliderThumb:SetDrawTier(DT_HIGH)
    sliderThumb:SetDrawLayer(DL_OVERLAY)
    sliderThumb:SetDrawLevel(328)
    sliderThumb:SetMouseEnabled(false)

    local maxPxLabel = wm:CreateControl("ScryWatchZoneLeadAlertMaxPx", heightControls, CT_LABEL)
    maxPxLabel:SetFont("ZoFontGame")
    maxPxLabel:SetDimensions(44, 20)
    maxPxLabel:SetAnchor(LEFT, sliderTrack, RIGHT, 6, 0)
    maxPxLabel:SetColor(0.75, 0.75, 0.78, 1.0)
    maxPxLabel:SetDrawTier(DT_HIGH)
    maxPxLabel:SetDrawLayer(DL_OVERLAY)
    maxPxLabel:SetDrawLevel(326)
    maxPxLabel:SetText("+" .. tostring(ZONE_ALERT_MAX_EXTRA_PX) .. "px")

    sliderTrack:SetHandler("OnMouseEnter", function()
        sliderTrack:SetCenterColor(0.24, 0.25, 0.30, 1.0)
        sliderTrack:SetEdgeColor(1.0, 0.86, 0.38, 1.0)
        sliderThumb:SetColor(1.0, 0.92, 0.52, 1.0)
    end)
    sliderTrack:SetHandler("OnMouseExit", function()
        if not self._heightSliderDragging then
            sliderTrack:SetCenterColor(0.16, 0.16, 0.19, 0.95)
            sliderTrack:SetEdgeColor(0.55, 0.50, 0.36, 0.90)
            sliderThumb:SetColor(0.95, 0.82, 0.34, 1.0)
        end
    end)
    sliderTrack:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            self:BeginHeightSliderDrag(banner)
        end
    end)
    sliderTrack:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            self:StopHeightSliderDrag()
            sliderTrack:SetCenterColor(0.16, 0.16, 0.19, 0.95)
            sliderTrack:SetEdgeColor(0.55, 0.50, 0.36, 0.90)
            sliderThumb:SetColor(0.95, 0.82, 0.34, 1.0)
        end
    end)

    local durationControls = wm:CreateControl("ScryWatchZoneLeadAlertDurationBox", banner, CT_CONTROL)
    durationControls:SetDimensions(370, 22)
    durationControls:SetAnchor(TOPLEFT, heightControls, BOTTOMLEFT, 0, 4)
    durationControls:SetDrawTier(DT_HIGH)
    durationControls:SetDrawLayer(DL_OVERLAY)
    durationControls:SetDrawLevel(325)
    durationControls:SetMouseEnabled(false)
    durationControls:SetHidden(true)

    local durationValueLabel = wm:CreateControl("ScryWatchZoneLeadAlertDurationLabel", durationControls, CT_LABEL)
    durationValueLabel:SetFont("ZoFontGame")
    durationValueLabel:SetDimensions(112, 20)
    durationValueLabel:SetAnchor(LEFT, durationControls, LEFT, 0, 0)
    durationValueLabel:SetColor(0.92, 0.90, 0.82, 1.0)
    durationValueLabel:SetDrawTier(DT_HIGH)
    durationValueLabel:SetDrawLayer(DL_OVERLAY)
    durationValueLabel:SetDrawLevel(326)
    durationValueLabel:SetText("Duration: 9s")

    local minSecLabel = wm:CreateControl("ScryWatchZoneLeadAlertMinSec", durationControls, CT_LABEL)
    minSecLabel:SetFont("ZoFontGame")
    minSecLabel:SetDimensions(42, 20)
    minSecLabel:SetAnchor(LEFT, durationValueLabel, RIGHT, 4, 0)
    minSecLabel:SetColor(0.75, 0.75, 0.78, 1.0)
    minSecLabel:SetDrawTier(DT_HIGH)
    minSecLabel:SetDrawLayer(DL_OVERLAY)
    minSecLabel:SetDrawLevel(326)
    minSecLabel:SetText(tostring(ZONE_ALERT_MIN_DURATION_SEC) .. "s")

    local durationSliderTrack = wm:CreateControl("ScryWatchZoneLeadAlertDurationTrack", durationControls, CT_BACKDROP)
    durationSliderTrack:SetDimensions(trackW, 8)
    durationSliderTrack:SetAnchor(LEFT, durationValueLabel, RIGHT, 52, 0)
    durationSliderTrack:SetCenterColor(0.16, 0.16, 0.19, 0.95)
    durationSliderTrack:SetEdgeColor(0.55, 0.50, 0.36, 0.90)
    durationSliderTrack:SetEdgeTexture("", 1, 1, 1, 0)
    durationSliderTrack:SetDrawTier(DT_HIGH)
    durationSliderTrack:SetDrawLayer(DL_OVERLAY)
    durationSliderTrack:SetDrawLevel(326)
    durationSliderTrack:SetMouseEnabled(true)

    local durationSliderThumb = wm:CreateControl("ScryWatchZoneLeadAlertDurationThumb", durationSliderTrack, CT_TEXTURE)
    durationSliderThumb:SetDimensions(thumbW, 14)
    durationSliderThumb:SetAnchor(LEFT, durationSliderTrack, LEFT, 0, 0)
    durationSliderThumb:SetColor(0.95, 0.82, 0.34, 1.0)
    durationSliderThumb:SetDrawTier(DT_HIGH)
    durationSliderThumb:SetDrawLayer(DL_OVERLAY)
    durationSliderThumb:SetDrawLevel(328)
    durationSliderThumb:SetMouseEnabled(false)

    local maxSecLabel = wm:CreateControl("ScryWatchZoneLeadAlertMaxSec", durationControls, CT_LABEL)
    maxSecLabel:SetFont("ZoFontGame")
    maxSecLabel:SetDimensions(44, 20)
    maxSecLabel:SetAnchor(LEFT, durationSliderTrack, RIGHT, 6, 0)
    maxSecLabel:SetColor(0.75, 0.75, 0.78, 1.0)
    maxSecLabel:SetDrawTier(DT_HIGH)
    maxSecLabel:SetDrawLayer(DL_OVERLAY)
    maxSecLabel:SetDrawLevel(326)
    maxSecLabel:SetText(tostring(ZONE_ALERT_MAX_DURATION_SEC) .. "s")

    local function AlignDurationLimits()
        local minWidth = minPxLabel:GetTextWidth()
        local maxWidth = maxPxLabel:GetTextWidth()
        if type(minWidth) == "number" and minWidth > 0 then minSecLabel:SetWidth(minWidth) end
        if type(maxWidth) == "number" and maxWidth > 0 then maxSecLabel:SetWidth(maxWidth) end
        minSecLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        maxSecLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    end
    AlignDurationLimits()
    zo_callLater(SafeHandler("AlignReminderDurationLimits", AlignDurationLimits), 60)

    durationSliderTrack:SetHandler("OnMouseEnter", function()
        durationSliderTrack:SetCenterColor(0.24, 0.25, 0.30, 1.0)
        durationSliderTrack:SetEdgeColor(1.0, 0.86, 0.38, 1.0)
        durationSliderThumb:SetColor(1.0, 0.92, 0.52, 1.0)
    end)
    durationSliderTrack:SetHandler("OnMouseExit", function()
        if not self._durationSliderDragging then
            durationSliderTrack:SetCenterColor(0.16, 0.16, 0.19, 0.95)
            durationSliderTrack:SetEdgeColor(0.55, 0.50, 0.36, 0.90)
            durationSliderThumb:SetColor(0.95, 0.82, 0.34, 1.0)
        end
    end)
    durationSliderTrack:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            self:BeginDurationSliderDrag(banner)
        end
    end)
    durationSliderTrack:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            self:StopDurationSliderDrag()
            durationSliderTrack:SetCenterColor(0.16, 0.16, 0.19, 0.95)
            durationSliderTrack:SetEdgeColor(0.55, 0.50, 0.36, 0.90)
            durationSliderThumb:SetColor(0.95, 0.82, 0.34, 1.0)
        end
    end)

    banner:SetHandler("OnMouseDown", function(ctrl, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            if not self:IsAlertPositionLocked() then
                self:BeginZoneAlertDrag(ctrl)
            end
        elseif button == MOUSE_BUTTON_INDEX_RIGHT then
            self:StopZoneAlertDrag()
            if not self.reminderEditMode then
                self:HideZoneAlertBanner()
            end
        end
    end)

    banner:SetHandler("OnMouseUp", function(ctrl, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            local drag = self._zoneAlertDrag
            local didMove = drag and drag.moved
            self:StopZoneAlertDrag()
            if didMove and not self:IsAlertPositionLocked() then
                self:SaveZoneAlertPosition(ctrl)
            end
        elseif button == MOUSE_BUTTON_INDEX_RIGHT and upInside then
            self:StopZoneAlertDrag()
            if not self.reminderEditMode then
                self:HideZoneAlertBanner()
            end
        end
    end)

    banner.editBorder = editBorder
    banner.titleLabel = titleLabel
    banner.editBadge = editBadge
    banner.confirmBtn = confirmBtn
    banner.confirmLabel = confirmLabel
    banner.lockBtn = lockBtn
    banner.lockIcon = lockIcon
    banner.zoneAlertRow = zoneAlertRow
    banner.zoneAlertToggleBtn = zoneAlertToggleBtn
    banner.zoneAlertToggleLabel = zoneAlertToggleLabel
    banner.heightControls = heightControls
    banner.heightValueLabel = heightValueLabel
    banner.sliderTrack = sliderTrack
    banner.sliderTrackWidth = trackW
    banner.sliderThumb = sliderThumb
    banner.sliderThumbWidth = thumbW
    banner.durationControls = durationControls
    banner.durationValueLabel = durationValueLabel
    banner.durationSliderTrack = durationSliderTrack
    banner.durationSliderTrackWidth = trackW
    banner.durationSliderThumb = durationSliderThumb
    banner.durationSliderThumbWidth = thumbW
    banner.rowControls = {}
    self.zoneAlertBanner = banner
    self:ApplyZoneAlertPosition(banner)
    self:UpdateReminderEditorVisuals()
    return banner
end

local BADGE_PREFIX_FULL = "Clear: "
local BADGE_PREFIX_COMPACT = "\195\151 "   -- "x" sign, used when three badges are shown at once
local SORT_BADGE_NAME = { alpha_asc = "A > Z", alpha_desc = "Z > A" }
local ROW_BG_ALPHA = 0.42          -- darkness of the black row background (lower = lighter)
local ROW_BG_TEXT_START = 40       -- icon + gap: where the text starts inside a row
local ROW_BG_FADE_STEP_PX = 5      -- width of one fade step
local ROW_BG_FADE_STEPS_MAX = 48

-- Black background behind a lead row (Reminder, New lead, HUD). It is solid up to the middle of the
-- text and then fades out evenly so that it is 0% exactly where the text ends. Every piece starts where
-- the previous one ends (whole pixels, no overlap), which avoids vertical stripes.
function SW:HideRowBg(row)
    if not row then return end
    if row.bgBody then row.bgBody:SetHidden(true) end
    for _, seg in ipairs(row.bgSegments or {}) do
        seg:SetHidden(true)
    end
end

function SW:ApplyRowHorizontalFadeBg(row, rowFadeEndX, rowTotalWidth)
    local wm = WINDOW_MANAGER
    local rawWidth = tonumber(rowTotalWidth) or (row.GetWidth and row:GetWidth()) or 360
    local totalWidth = math.max(180, rawWidth)
    local rowH = math.max(20, tonumber(row.GetHeight and row:GetHeight()) or self:GetEffectiveAlertRowHeight())
    local fadeEnd = math.floor(math.max(120, math.min(totalWidth, tonumber(rowFadeEndX) or totalWidth)) + 0.5)
    row._bgFadeEnd, row._bgTotalW = fadeEnd, totalWidth

    local textEnd = fadeEnd - 12
    local fadeStart = math.floor((ROW_BG_TEXT_START + textEnd) / 2)
    fadeStart = math.max(ROW_BG_TEXT_START, math.min(fadeStart, fadeEnd - 24))
    local fadeW = math.max(1, fadeEnd - fadeStart)
    local steps = math.max(6, math.min(ROW_BG_FADE_STEPS_MAX, math.floor(fadeW / ROW_BG_FADE_STEP_PX + 0.5)))

    local bgParent = row._bgParent or row
    local bgLayer = DL_CONTROLS
    local bgLevel = row._bgParent and 5 or 310

    local body = row.bgBody
    if not body then
        body = wm:CreateControl(row:GetName() .. "BgBody", bgParent, CT_TEXTURE)
        body:SetDrawTier(DT_HIGH)
        body:SetDrawLayer(bgLayer)
        body:SetDrawLevel(bgLevel)
        body:SetMouseEnabled(false)
        row.bgBody = body
    end
    body:ClearAnchors()
    body:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 0)
    body:SetDimensions(fadeStart, rowH)
    body:SetColor(0, 0, 0, ROW_BG_ALPHA)
    body:SetHidden(false)

    row.bgSegments = row.bgSegments or {}
    for sIdx = 1, steps do
        local seg = row.bgSegments[sIdx]
        if not seg then
            seg = wm:CreateControl(row:GetName() .. "BgSeg" .. sIdx, bgParent, CT_TEXTURE)
            seg:SetDrawTier(DT_HIGH)
            seg:SetDrawLayer(bgLayer)
            seg:SetDrawLevel(bgLevel)
            seg:SetMouseEnabled(false)
            row.bgSegments[sIdx] = seg
        end

        local x0 = fadeStart + math.floor((sIdx - 1) * fadeW / steps + 0.5)
        local x1 = fadeStart + math.floor(sIdx * fadeW / steps + 0.5)
        local alpha = ROW_BG_ALPHA * (1.0 - (sIdx - 0.5) / steps)

        seg:ClearAnchors()
        seg:SetAnchor(TOPLEFT, row, TOPLEFT, x0, 0)
        seg:SetDimensions(math.max(1, x1 - x0), rowH)
        seg:SetColor(0, 0, 0, alpha)
        seg:SetHidden(false)
    end
    for sIdx = steps + 1, #row.bgSegments do
        row.bgSegments[sIdx]:SetHidden(true)
    end
end

function SW:EnsureZoneAlertRow(banner, idx)
    banner.rowControls = banner.rowControls or {}
    if banner.rowControls[idx] then
        return banner.rowControls[idx]
    end

    local wm = WINDOW_MANAGER
    local row = wm:CreateControl("ScryWatchZoneLeadAlertRow" .. idx, banner, CT_CONTROL)
    row:SetDimensions(360, self:GetEffectiveAlertRowHeight())
    row:SetDrawTier(DT_HIGH)
    row:SetDrawLayer(DL_OVERLAY)
    row:SetDrawLevel(320)
    row:SetMouseEnabled(false)

    local icon = wm:CreateControl("ScryWatchZoneLeadAlertIcon" .. idx, row, CT_TEXTURE)
    icon:SetDimensions(26, 26)
    icon:SetAnchor(LEFT, row, LEFT, 6, 0)
    icon:SetDrawTier(DT_HIGH)
    icon:SetDrawLayer(DL_OVERLAY)
    icon:SetDrawLevel(325)

    local textLabel = wm:CreateControl("ScryWatchZoneLeadAlertText" .. idx, row, CT_LABEL)
    textLabel:SetFont("ZoFontWinH4")
    textLabel:SetAnchor(LEFT, icon, RIGHT, 10, 0)
    textLabel:SetMaxLineCount(1)
    textLabel:SetDrawTier(DT_HIGH)
    textLabel:SetDrawLayer(DL_OVERLAY)
    textLabel:SetDrawLevel(325)

    row.icon = icon
    row.textLabel = textLabel
    banner.rowControls[idx] = row
    return row
end

function SW:StopZoneAlertFadeOut()
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_ZoneAlertFade")
    if self.zoneAlertBanner then
        self.zoneAlertBanner:SetAlpha(1.0)
    end
end

function SW:StartZoneAlertFadeOut()
    if self.reminderEditMode or not self.zoneAlertBanner or self.zoneAlertBanner:IsHidden() then
        return
    end
    self:StopZoneAlertFadeOut()

    local startTime = (type(GetFrameTimeMilliseconds) == "function" and GetFrameTimeMilliseconds())
        or (type(GetGameTimeMilliseconds) == "function" and GetGameTimeMilliseconds())
        or 0
    local elapsed = 0

    EVENT_MANAGER:RegisterForUpdate(SW.name .. "_ZoneAlertFade", 30, function()
        if self.reminderEditMode or not self.zoneAlertBanner or self.zoneAlertBanner:IsHidden() then
            self:StopZoneAlertFadeOut()
            return
        end

        local now = (type(GetFrameTimeMilliseconds) == "function" and GetFrameTimeMilliseconds())
            or (type(GetGameTimeMilliseconds) == "function" and GetGameTimeMilliseconds())
            or 0
        if now > startTime and startTime > 0 then
            elapsed = now - startTime
        else
            elapsed = elapsed + 30
        end

        local progress = elapsed / ZONE_ALERT_FADE_DURATION_MS
        if progress >= 1.0 then
            self:HideZoneAlertBanner()
        else
            self.zoneAlertBanner:SetAlpha(1.0 - progress)
        end
    end)
end

function SW:HideZoneAlertBanner()
    local wasEditMode = not not self.reminderEditMode
    self:StopZoneAlertDrag()
    self:StopHeightSliderDrag()
    self:StopDurationSliderDrag()
    self:HideMiniEditTooltip()
    self.reminderEditMode = false
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_ZoneAlertHide")
    self:StopZoneAlertFadeOut()
    if self.zoneAlertBanner then
        self:UpdateReminderEditorVisuals()
        self.zoneAlertBanner:SetHidden(true)
    end
    if wasEditMode then
        self:SetEditModeBackgroundLock(false)
    end
end

function SW:ConfirmReminderEditMode()
    if not self.reminderEditMode then return end
    if self.zoneAlertBanner and not self:IsAlertPositionLocked() then
        self:SaveZoneAlertPosition(self.zoneAlertBanner)
    end
    self:HideZoneAlertBanner()
end

function SW:EnterReminderEditMode()
    self._reopenFavoritesAfterEdit = not not (self.favoritesOnly or (self.sv and self.sv.favoritesOnly))
    self.favoritesOnly = false
    if self.sv then
        self.sv.favoritesOnly = false
    end
    self:UpdateFavoriteIconVisual()
    self:SetOptionsPopupOpen(false)
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_ZoneAlertHide")
    self.reminderEditMode = true
    self:SetEditModeBackgroundLock(true)
    local ok = SafeCall("EnterReminderEditMode", function()
        self:RenderZoneAlertEntries(BuildDemoReminderItems(), true, true)
    end)
    if not ok then
        -- never leave the player locked out of movement/camera after an error
        self:HideZoneAlertBanner()
    end
end

function SW:RenderZoneAlertEntries(matches, keepOpen, resetPosition)
    if not matches or #matches == 0 then
        if not keepOpen then
            self:HideZoneAlertBanner()
        end
        return
    end

    local banner = self:EnsureZoneAlertBanner()
    banner.titleLabel:ClearAnchors()
    banner.titleLabel:SetAnchor(TOPLEFT, banner, TOPLEFT, 10, 6)
    banner.titleLabel:SetText("ScryWatch")
    self:UpdateReminderEditorVisuals()

    for _, r in ipairs(banner.rowControls or {}) do
        r:SetHidden(true)
    end

    local rowH = self:GetEffectiveAlertRowHeight()
    local iconSize = math.max(18, math.min(34, rowH - 8))
    local startY = self.reminderEditMode and ZONE_ALERT_EDIT_ROW_Y or ZONE_ALERT_NORMAL_ROW_Y
    local sidePad = 10
    local minEditRowW = 366
    local minAlertRowW = 280
    local maxRowW = self.reminderEditMode and minEditRowW or minAlertRowW
    local rowFadeEnds = {}

    for idx, m in ipairs(matches) do
        local row = self:EnsureZoneAlertRow(banner, idx)
        local rowY = startY + (idx - 1) * (rowH + ZONE_ALERT_ROW_GAP)
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, banner, TOPLEFT, sidePad, rowY)
        row:SetHeight(rowH)

        row.icon:SetDimensions(iconSize, iconSize)
        row.icon:SetTexture(m.icon or ResolveRealEsoIcon(idx))

        local nameHex = RGBToHex(m.r, m.g, m.b)
        if m.leadText then
            local expHex = GetLeadExpiryColorHex(m.leadText, m.leadRemainingSec)
            row.textLabel:SetText(string.format("%s%s|r %s(%s)|r", nameHex, tostring(m.name), expHex, tostring(m.leadText)))
        else
            row.textLabel:SetText(string.format("%s%s|r |c6BC478(Active)|r", nameHex, tostring(m.name)))
        end

        local rawTextW = row.textLabel.GetTextWidth and row.textLabel:GetTextWidth() or 0
        local textWidth = (type(rawTextW) == "number" and rawTextW > 40) and rawTextW or 240
        local rowFadeEndX = math.max(minAlertRowW, 6 + iconSize + 10 + textWidth + 12)
        rowFadeEnds[idx] = rowFadeEndX
        row._bgTextEndX = 6 + iconSize + 10 + textWidth + 12

        local effectiveRowW = self.reminderEditMode and math.max(minEditRowW, rowFadeEndX) or rowFadeEndX
        if effectiveRowW > maxRowW then
            maxRowW = effectiveRowW
        end

        row:SetHidden(false)
    end

    for idx in ipairs(matches) do
        local row = banner.rowControls[idx]
        -- (IsHidden() also reports a hidden parent: the banner is still hidden while its first rows are laid out)
        if row then
            row:SetWidth(maxRowW)
            self:ApplyRowHorizontalFadeBg(row, row._bgTextEndX or rowFadeEnds[idx], maxRowW)
        end
    end

    local totalW = math.max(self.reminderEditMode and 386 or 300, maxRowW + (sidePad * 2))
    local totalH = startY + (#matches * (rowH + ZONE_ALERT_ROW_GAP)) + 8
    banner:SetDimensions(totalW, totalH)

    if resetPosition then
        self:ApplyZoneAlertPosition(banner)
    end
    self:StopZoneAlertFadeOut()
    banner:SetAlpha(1.0)
    banner:SetHidden(false)

    if not self.reminderEditMode and self.newLeadBanner and not self.newLeadBanner:IsHidden() then
        self:PositionNewLeadBanner(self.newLeadBanner)
    end

    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_ZoneAlertHide")
    if not keepOpen then
        EVENT_MANAGER:RegisterForUpdate(SW.name .. "_ZoneAlertHide", self:GetZoneAlertDurationMs(), function()
            EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_ZoneAlertHide")
            if not self.reminderEditMode then
                self:StartZoneAlertFadeOut()
            end
        end)
    end
end

function SW:ShowZoneAlertForCurrentZone()
    if self.reminderEditMode then
        self:RenderZoneAlertEntries(BuildDemoReminderItems(), true, false)
        return
    end

    if not self:IsZoneAlertEnabled() then
        self:HideZoneAlertBanner()
        return
    end

    local zoneName = GetCurrentPlayerZoneName()
    if not zoneName or zoneName == "" then
        self:HideZoneAlertBanner()
        return
    end

    local matches = self:CollectMatchingFavoriteLeadsForZone(zoneName)
    if #matches == 0 then
        self:HideZoneAlertBanner()
        return
    end

    self:RenderZoneAlertEntries(matches, false, true)
end

function SW:CheckPlayerZoneChange()
    if self.reminderEditMode then return end
    if not self:IsZoneAlertEnabled() then return end
    local zoneName = GetCurrentPlayerZoneName()
    if not zoneName then return end
    local normZone = NormalizeZoneCompareName(zoneName)
    if normZone ~= "" and normZone ~= self._currentTrackedZoneNorm then
        self._currentTrackedZoneNorm = normZone
        self:ShowZoneAlertForCurrentZone()
    end
end

-- The background of the "ScryWatch New" rows lives in a small window of its own that sits right
-- behind the banner (a hair lower in the draw order), instead of inside the banner.
function SW:EnsureNewLeadBgWindow()
    if self.newLeadBgWindow then return self.newLeadBgWindow end
    local win = WINDOW_MANAGER:CreateControl("ScryWatchNewLeadAlertBgWindow", GuiRoot, CT_TOPLEVELCONTROL)
    win:SetDrawTier(DT_HIGH)
    win:SetDrawLayer(DL_OVERLAY)
    win:SetDrawLevel(299)
    win:SetMouseEnabled(false)
    win:SetHidden(true)
    self.newLeadBgWindow = win
    return win
end

function SW:EnsureNewLeadBanner()
    if self.newLeadBanner then return self.newLeadBanner end

    local wm = WINDOW_MANAGER
    local banner = wm:CreateControl("ScryWatchNewLeadAlert", GuiRoot, CT_TOPLEVELCONTROL)
    banner:SetDimensions(390, 72)
    banner:SetDrawTier(DT_HIGH)
    banner:SetDrawLayer(DL_OVERLAY)
    banner:SetDrawLevel(300)
    banner:SetMouseEnabled(true)
    banner:SetMovable(false)
    banner:SetHidden(true)

    local titleLabel = wm:CreateControl("ScryWatchNewLeadAlertTitle", banner, CT_LABEL)
    titleLabel:SetFont("ZoFontWinH4")
    titleLabel:SetAnchor(TOPLEFT, banner, TOPLEFT, 10, 6)
    titleLabel:SetColor(0.95, 0.88, 0.52, 1.0)
    titleLabel:SetDrawTier(DT_HIGH)
    titleLabel:SetDrawLayer(DL_OVERLAY)
    titleLabel:SetDrawLevel(320)
    titleLabel:SetText("ScryWatch New")

    banner:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_RIGHT and upInside then
            self:HideNewLeadBanner()
        end
    end)

    banner.titleLabel = titleLabel
    banner.rowControls = {}
    self.newLeadBanner = banner
    return banner
end

function SW:EnsureNewLeadRow(banner, idx)
    banner.rowControls = banner.rowControls or {}
    if banner.rowControls[idx] then
        return banner.rowControls[idx]
    end

    local wm = WINDOW_MANAGER
    local row = wm:CreateControl("ScryWatchNewLeadAlertRow" .. idx, banner, CT_CONTROL)
    row._bgParent = self:EnsureNewLeadBgWindow()   -- background drawn by the window behind the banner
    row:SetDimensions(360, self:GetEffectiveAlertRowHeight())
    row:SetDrawTier(DT_HIGH)
    row:SetDrawLayer(DL_OVERLAY)
    row:SetDrawLevel(320)
    row:SetMouseEnabled(false)

    local icon = wm:CreateControl("ScryWatchNewLeadAlertIcon" .. idx, row, CT_TEXTURE)
    icon:SetDimensions(26, 26)
    icon:SetAnchor(LEFT, row, LEFT, 6, 0)
    icon:SetDrawTier(DT_HIGH)
    icon:SetDrawLayer(DL_OVERLAY)
    icon:SetDrawLevel(325)

    local textLabel = wm:CreateControl("ScryWatchNewLeadAlertText" .. idx, row, CT_LABEL)
    textLabel:SetFont("ZoFontWinH4")
    textLabel:SetAnchor(LEFT, icon, RIGHT, 10, 0)
    textLabel:SetMaxLineCount(1)
    textLabel:SetDrawTier(DT_HIGH)
    textLabel:SetDrawLayer(DL_OVERLAY)
    textLabel:SetDrawLevel(325)

    row.icon = icon
    row.textLabel = textLabel
    banner.rowControls[idx] = row
    return row
end

function SW:StopNewLeadFadeOut()
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_NewLeadFade")
    if self.newLeadBanner then
        self.newLeadBanner:SetAlpha(1.0)
    end
    if self.newLeadBgWindow then
        self.newLeadBgWindow:SetAlpha(1.0)
    end
end

function SW:StartNewLeadFadeOut()
    if not self.newLeadBanner or self.newLeadBanner:IsHidden() then
        return
    end
    self:StopNewLeadFadeOut()

    local startTime = (type(GetFrameTimeMilliseconds) == "function" and GetFrameTimeMilliseconds())
        or (type(GetGameTimeMilliseconds) == "function" and GetGameTimeMilliseconds())
        or 0
    local elapsed = 0

    EVENT_MANAGER:RegisterForUpdate(SW.name .. "_NewLeadFade", 30, function()
        if not self.newLeadBanner or self.newLeadBanner:IsHidden() then
            self:StopNewLeadFadeOut()
            return
        end

        local now = (type(GetFrameTimeMilliseconds) == "function" and GetFrameTimeMilliseconds())
            or (type(GetGameTimeMilliseconds) == "function" and GetGameTimeMilliseconds())
            or 0
        if now > startTime and startTime > 0 then
            elapsed = now - startTime
        else
            elapsed = elapsed + 30
        end

        local progress = elapsed / ZONE_ALERT_FADE_DURATION_MS
        if progress >= 1.0 then
            self:HideNewLeadBanner()
        else
            self.newLeadBanner:SetAlpha(1.0 - progress)
            if self.newLeadBgWindow then
                self.newLeadBgWindow:SetAlpha(1.0 - progress)
            end
        end
    end)
end

function SW:HideNewLeadBanner()
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_NewLeadHide")
    self:StopNewLeadFadeOut()
    self._activeNewLeads = {}
    if self.newLeadBanner then
        self.newLeadBanner:SetHidden(true)
    end
    if self.newLeadBgWindow then
        self.newLeadBgWindow:SetHidden(true)
    end
end

function SW:PositionNewLeadBanner(banner)
    if not banner then return end
    if self.zoneAlertBanner and not self.zoneAlertBanner:IsHidden() and not self.reminderEditMode then
        banner:ClearAnchors()
        banner:SetAnchor(TOPLEFT, self.zoneAlertBanner, BOTTOMLEFT, 0, 8)
    else
        self:ApplyZoneAlertPosition(banner)
    end
end

function SW:ShowNewLeadAlert(antiquityId)
    if self.reminderEditMode or type(antiquityId) ~= "number" or antiquityId <= 0 then
        return
    end

    local detail = SW_GetAntiquityDetails(antiquityId, nil, false)
    if not detail then return end

    self._activeNewLeads = self._activeNewLeads or {}
    local entry = {
        id = antiquityId,
        name = tostring(detail.name),
        icon = detail.icon or PIECE_UNKNOWN_TEX,
        r = detail.r or 0.95,
        g = detail.g or 0.90,
        b = detail.b or 0.72,
        leadText = detail.leadText,
        leadRemainingSec = detail.leadRemainingSec,
    }

    local updated = false
    for idx, existing in ipairs(self._activeNewLeads) do
        if existing.id == antiquityId then
            self._activeNewLeads[idx] = entry
            updated = true
            break
        end
    end
    if not updated then
        table.insert(self._activeNewLeads, entry)
    end

    local banner = self:EnsureNewLeadBanner()
    banner.titleLabel:ClearAnchors()
    banner.titleLabel:SetAnchor(TOPLEFT, banner, TOPLEFT, 10, 6)
    banner.titleLabel:SetText("ScryWatch New")

    for _, r in ipairs(banner.rowControls or {}) do
        r:SetHidden(true)
        self:HideRowBg(r)
    end

    local rowH = self:GetEffectiveAlertRowHeight()
    local iconSize = math.max(18, math.min(34, rowH - 8))
    local startY = 26
    local sidePad = 10
    local minAlertRowW = 280
    local maxRowW = minAlertRowW
    local rowFadeEnds = {}

    for idx, m in ipairs(self._activeNewLeads) do
        local row = self:EnsureNewLeadRow(banner, idx)
        local rowY = startY + (idx - 1) * (rowH + ZONE_ALERT_ROW_GAP)
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, banner, TOPLEFT, sidePad, rowY)
        row:SetHeight(rowH)

        row.icon:SetDimensions(iconSize, iconSize)
        row.icon:SetTexture(m.icon or ResolveRealEsoIcon(idx))

        local nameHex = RGBToHex(m.r, m.g, m.b)
        if m.leadText then
            local expHex = GetLeadExpiryColorHex(m.leadText, m.leadRemainingSec)
            row.textLabel:SetText(string.format("%s%s|r %s(%s)|r", nameHex, tostring(m.name), expHex, tostring(m.leadText)))
        else
            row.textLabel:SetText(string.format("%s%s|r |c6BC478(New)|r", nameHex, tostring(m.name)))
        end

        local rawTextW = row.textLabel.GetTextWidth and row.textLabel:GetTextWidth() or 0
        local textWidth = (type(rawTextW) == "number" and rawTextW > 40) and rawTextW or 240
        local rowFadeEndX = math.max(minAlertRowW, 6 + iconSize + 10 + textWidth + 12)
        rowFadeEnds[idx] = rowFadeEndX
        row._bgTextEndX = 6 + iconSize + 10 + textWidth + 12

        if rowFadeEndX > maxRowW then
            maxRowW = rowFadeEndX
        end

        row:SetHidden(false)
    end

    for idx in ipairs(self._activeNewLeads) do
        local row = banner.rowControls[idx]
        -- (IsHidden() also reports a hidden parent: the banner is still hidden while its first rows are laid out)
        if row then
            row:SetWidth(maxRowW)
            self:ApplyRowHorizontalFadeBg(row, row._bgTextEndX or rowFadeEnds[idx], maxRowW)
        end
    end

    local totalW = math.max(300, maxRowW + (sidePad * 2))
    local totalH = startY + (#self._activeNewLeads * (rowH + ZONE_ALERT_ROW_GAP)) + 8
    banner:SetDimensions(totalW, totalH)

    self:PositionNewLeadBanner(banner)
    self:StopNewLeadFadeOut()
    banner:SetAlpha(1.0)
    banner:SetHidden(false)

    local bgWin = self:EnsureNewLeadBgWindow()
    bgWin:ClearAnchors()
    bgWin:SetAnchorFill(banner)
    bgWin:SetAlpha(1.0)
    bgWin:SetHidden(false)

    -- the rows were just resized: redraw their background once the layout has settled
    zo_callLater(function()
        local b = self.newLeadBanner
        if not b or b:IsHidden() then return end
        for idx = 1, #(self._activeNewLeads or {}) do
            local r = b.rowControls and b.rowControls[idx]
            if r and r._bgFadeEnd then
                self:ApplyRowHorizontalFadeBg(r, r._bgFadeEnd, r._bgTotalW)
            end
        end
        if BG_DEBUG and type(d) == "function" then
            local r1 = b.rowControls and b.rowControls[1]
            local body = r1 and r1.bgBody
            d(string.format("[ScryWatch bg] banner hidden=%s alpha=%s | body=%s hidden=%s w=%s h=%s left=%s top=%s",
                tostring(b:IsHidden()), tostring(b:GetAlpha()), tostring(body ~= nil),
                tostring(body and body:IsHidden()), tostring(body and body:GetWidth()), tostring(body and body:GetHeight()),
                tostring(body and body:GetLeft()), tostring(body and body:GetTop())))
        end
    end, 60)

    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_NewLeadHide")
    EVENT_MANAGER:RegisterForUpdate(SW.name .. "_NewLeadHide", self:GetZoneAlertDurationMs(), function()
        EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_NewLeadHide")
        self:StartNewLeadFadeOut()
    end)
end

-- ---------------------------------------------------------------------------
-- Keybind / slash command: show the zone-lead popup again for the current zone.
-- Bindings.xml calls ScryWatch.OnShowZoneAlertKeybind(); /swalert does the same.
-- ---------------------------------------------------------------------------
if type(ZO_CreateStringId) == "function" then
    ZO_CreateStringId("SI_BINDING_NAME_SCRYWATCH_SHOW_ZONE_ALERT", "Show Favorite Lead Alert")
end

function SW:TriggerZoneAlertManually()
    if self.reminderEditMode then return end -- the position editor is open

    local zoneName = GetCurrentPlayerZoneName()
    local matches = {}
    if zoneName and zoneName ~= "" then
        matches = self:CollectMatchingFavoriteLeadsForZone(zoneName)
    end

    if #matches == 0 then
        self:HideZoneAlertBanner()
        local msg = "ScryWatch: no favorite leads for this zone."
        local shown = false
        if type(ZO_Alert) == "function" and UI_ALERT_CATEGORY_ALERT and SOUNDS and SOUNDS.NONE then
            shown = pcall(ZO_Alert, UI_ALERT_CATEGORY_ALERT, SOUNDS.NONE, msg)
        end
        if not shown and type(d) == "function" then
            d(msg)
        end
        return
    end

    -- same popup, duration and position as the automatic alert
    -- (works even when the automatic zone alert is switched off)
    self:RenderZoneAlertEntries(matches, false, true)
end

function SW.OnShowZoneAlertKeybind()
    SafeCall("ShowZoneAlertKeybind", function()
        SW:TriggerZoneAlertManually()
    end)
end

if type(SLASH_COMMANDS) == "table" then
    SLASH_COMMANDS["/swalert"] = function()
        SW.OnShowZoneAlertKeybind()
    end
end

function SW:IsFavoritePinned(key)
    if not self.sv or not self.sv.pinnedFavorites or not key then return false end
    return not not self.sv.pinnedFavorites[tostring(key)]
end

function SW:GetPinnedCount()
    if not self.sv or not self.sv.pinnedFavorites then return 0 end
    local count = 0
    for k, rank in pairs(self.sv.pinnedFavorites) do
        if rank and self.sv.favorites and self.sv.favorites[tostring(k)] then
            count = count + 1
        end
    end
    return count
end

function SW:SetFavoritePinned(key, pinned)
    if not self.sv or not key then return false end
    local skey = tostring(key)
    self.sv.pinnedFavorites = self.sv.pinnedFavorites or {}
    local order = self:SyncFavoriteOrder()

    if pinned then
        if self.sv.pinnedFavorites[skey] then
            return true
        end

        local maxPinRank = 0
        for k, rank in pairs(self.sv.pinnedFavorites) do
            if rank and self.sv.favorites and self.sv.favorites[tostring(k)] then
                if type(rank) == "number" and rank > maxPinRank then
                    maxPinRank = rank
                elseif maxPinRank == 0 then
                    maxPinRank = 1
                end
            end
        end
        self.sv.pinnedFavorites[skey] = maxPinRank + 1

        for i = #order, 1, -1 do
            if order[i] == skey then
                table.remove(order, i)
            end
        end

        local insertAfterIdx = 0
        for idx, k in ipairs(order) do
            if self.sv.pinnedFavorites[k] then
                insertAfterIdx = idx
            end
        end
        table.insert(order, insertAfterIdx + 1, skey)
        self.sv.favoriteOrder = order
    else
        self.sv.pinnedFavorites[skey] = nil
    end

    return true
end

function SW:RemoveFavoriteKeyImmediately(key)
    if not self.sv or not key then return end
    local skey = tostring(key)
    self.pendingRemovals[skey] = nil
    if self.sv.favorites then
        self.sv.favorites[skey] = nil
    end
    if self.sv.pinnedFavorites then
        self.sv.pinnedFavorites[skey] = nil
    end
    if self.sv.favoriteOrder then
        for i = #self.sv.favoriteOrder, 1, -1 do
            if tostring(self.sv.favoriteOrder[i]) == skey then
                table.remove(self.sv.favoriteOrder, i)
            end
        end
    end
end

function SW:NormalizePinPartitionOrder()
    if not self.sv then return {} end
    self.sv.pinnedFavorites = self.sv.pinnedFavorites or {}
    local order = self:SyncFavoriteOrder()

    local pinnedList = {}
    local unpinnedList = {}

    for _, k in ipairs(order) do
        if self.sv.pinnedFavorites[k] then
            table.insert(pinnedList, k)
        else
            table.insert(unpinnedList, k)
        end
    end

    table.sort(pinnedList, function(a, b)
        local ra = tonumber(self.sv.pinnedFavorites[a]) or 999999
        local rb = tonumber(self.sv.pinnedFavorites[b]) or 999999
        return ra < rb
    end)

    local normalized = {}
    for idx, k in ipairs(pinnedList) do
        self.sv.pinnedFavorites[k] = idx
        table.insert(normalized, k)
    end
    for _, k in ipairs(unpinnedList) do
        table.insert(normalized, k)
    end

    self.sv.favoriteOrder = normalized
    return normalized
end

function SW:SyncFavoriteOrder()
    if not self.sv then return {} end
    self.sv.favorites = self.sv.favorites or {}
    self.sv.favoriteOrder = self.sv.favoriteOrder or {}
    self.sv.pinnedFavorites = self.sv.pinnedFavorites or {}

    local seen = {}
    local cleanedOrder = {}

    for _, k in ipairs(self.sv.favoriteOrder) do
        local key = tostring(k)
        if self.sv.favorites[key] and not seen[key] then
            seen[key] = true
            table.insert(cleanedOrder, key)
        end
    end

    local addedNew = false
    for key in pairs(self.sv.favorites) do
        local skey = tostring(key)
        if not seen[skey] then
            seen[skey] = true
            table.insert(cleanedOrder, skey)
            addedNew = true
        end
    end

    if addedNew then
        table.sort(cleanedOrder, function(a, b)
            local ea = self.sv.favorites[a]
            local eb = self.sv.favorites[b]
            local na = string.lower(tostring((type(ea) == "table" and ea.name) or a))
            local nb = string.lower(tostring((type(eb) == "table" and eb.name) or b))
            return na < nb
        end)
    end

    for k in pairs(self.sv.pinnedFavorites) do
        if not self.sv.favorites[tostring(k)] then
            self.sv.pinnedFavorites[k] = nil
        end
    end

    self.sv.favoriteOrder = cleanedOrder
    return cleanedOrder
end

function SW:MoveFavoriteKeyToIndex(key, targetIdx)
    if not self.sv or not key or not targetIdx then return false end
    local skey = tostring(key)
    local order = self:NormalizePinPartitionOrder()

    local fromIdx = nil
    for i, k in ipairs(order) do
        if k == skey then
            fromIdx = i
            break
        end
    end

    if not fromIdx then return false end

    local isDraggedPinned = self:IsFavoritePinned(skey)
    local pinnedCount = self:GetPinnedCount()

    if isDraggedPinned then
        return false
    end

    local minAllowedIdx = pinnedCount + 1
    if targetIdx < minAllowedIdx then
        targetIdx = minAllowedIdx
    end
    if targetIdx < 1 then targetIdx = 1 end
    if targetIdx > #order then targetIdx = #order end
    if fromIdx == targetIdx then return false end

    local moved = table.remove(order, fromIdx)
    table.insert(order, targetIdx, moved)
    self.sv.favoriteOrder = order
    return true
end

function SW:EnsureDragGhost()
    if self.dragGhost then return self.dragGhost end

    local wm = WINDOW_MANAGER
    local ghost = wm:CreateControl("ScryWatchFavDragGhost", GuiRoot, CT_TOPLEVELCONTROL)
    ghost:SetDimensions(280, 40)
    ghost:SetDrawTier(DT_HIGH)
    ghost:SetDrawLayer(DL_OVERLAY)
    ghost:SetDrawLevel(500)
    ghost:SetMouseEnabled(false)
    ghost:SetAlpha(0.88)
    ghost:SetHidden(true)

    local bg = wm:CreateControl("ScryWatchFavDragGhostBg", ghost, CT_BACKDROP)
    bg:SetAnchorFill(ghost)
    bg:SetCenterColor(0.08, 0.16, 0.20, 0.92)
    bg:SetEdgeColor(0.32, 0.90, 0.96, 0.95)
    bg:SetEdgeTexture("", 1, 1, 1, 0)
    bg:SetDrawTier(DT_HIGH)
    bg:SetDrawLayer(DL_OVERLAY)

    local icon = wm:CreateControl("ScryWatchFavDragGhostIcon", ghost, CT_TEXTURE)
    icon:SetDimensions(28, 28)
    icon:SetAnchor(LEFT, ghost, LEFT, 6, 0)
    icon:SetDrawTier(DT_HIGH)
    icon:SetDrawLayer(DL_OVERLAY)

    local label = wm:CreateControl("ScryWatchFavDragGhostLabel", ghost, CT_LABEL)
    label:SetFont("ZoFontWinH4")
    label:SetAnchor(LEFT, icon, RIGHT, 8, 0)
    label:SetAnchor(RIGHT, ghost, RIGHT, -8, 0)
    label:SetMaxLineCount(1)
    label:SetDrawTier(DT_HIGH)
    label:SetDrawLayer(DL_OVERLAY)

    ghost.bg = bg
    ghost.icon = icon
    ghost.label = label
    self.dragGhost = ghost
    return ghost
end

function SW:EnsureDropSlotIndicator()
    if self.dropSlotBar then return self.dropSlotBar end
    local containerParent = self.favScrollChild or self.favPanel
    if not containerParent then return nil end

    local wm = WINDOW_MANAGER
    local bar = wm:CreateControl("ScryWatchFavDropSlot", containerParent, CT_BACKDROP)
    bar:SetHeight(4)
    bar:SetDrawTier(DT_HIGH)
    bar:SetDrawLayer(DL_OVERLAY)
    bar:SetDrawLevel(50)
    bar:SetMouseEnabled(false)
    bar:SetCenterColor(0.32, 0.90, 0.96, 0.95)
    bar:SetEdgeColor(0.32, 0.90, 0.96, 0.65)
    bar:SetEdgeTexture("", 1, 1, 1, 0)
    bar:SetHidden(true)

    self.dropSlotBar = bar
    return bar
end

function SW:ReadMousePosition(row)
    if type(GetUIMousePosition) == "function" then
        local mx, my = GetUIMousePosition()
        if type(mx) == "number" and type(my) == "number" then
            return mx, my
        end
    end
    if row then
        local left = row:GetLeft()
        local top = row:GetTop()
        local w = row:GetWidth() or 200
        local h = row:GetHeight() or 76
        if type(left) == "number" and type(top) == "number" then
            return left + math.min(120, w * 0.3), top + (h * 0.5)
        end
    end
    return nil, nil
end

local function IsPointInsideControl(ctrl, x, y)
    if not ctrl or (type(ctrl.IsHidden) == "function" and ctrl:IsHidden()) then
        return false
    end
    if type(x) ~= "number" or type(y) ~= "number" then
        return false
    end
    local left = type(ctrl.GetLeft) == "function" and ctrl:GetLeft() or nil
    local right = type(ctrl.GetRight) == "function" and ctrl:GetRight() or nil
    local top = type(ctrl.GetTop) == "function" and ctrl:GetTop() or nil
    local bottom = type(ctrl.GetBottom) == "function" and ctrl:GetBottom() or nil
    if type(left) == "number" and type(right) == "number" and type(top) == "number" and type(bottom) == "number" then
        return x >= left and x <= right and y >= top and y <= bottom
    end
    return false
end

function SW:ApplyRowHoverVisual(ctrl)
    if not ctrl or ctrl:IsHidden() then return end
    if ctrl.favKey and self.pendingRemovals and self.pendingRemovals[ctrl.favKey] then return end
    if ctrl.bg then
        ctrl.bg:SetColor(0.24, 0.24, 0.26, 0.52)
    end
    if ctrl.iconOuterBorder then
        ctrl.iconOuterBorder:SetHidden(false)
    end
    if ctrl.iconGlow then
        ctrl.iconGlow:SetHidden(false)
    end
    if ctrl.iconBg then
        ctrl.iconBg:SetEdgeColor(0.32, 0.90, 0.96, 1.0)
        ctrl.iconBg:SetCenterColor(0.18, 0.62, 0.68, 0.96)
    end
    if ctrl.nameLabel and ctrl.nameR then
        ctrl.nameLabel:SetColor(math.min(1, ctrl.nameR + 0.14), math.min(1, ctrl.nameG + 0.14), math.min(1, ctrl.nameB + 0.14), 1.0)
    end
end

function SW:ResetRowHoverVisual(ctrl)
    if not ctrl then return end
    if ctrl.bg then
        ctrl.bg:SetColor(0.02, 0.02, 0.025, 0.42)
    end
    if ctrl.iconOuterBorder then
        ctrl.iconOuterBorder:SetHidden(true)
    end
    if ctrl.iconGlow then
        ctrl.iconGlow:SetHidden(true)
    end
    if ctrl.iconBg then
        ctrl.iconBg:SetEdgeColor(0.55, 0.48, 0.30, 0.90)
        ctrl.iconBg:SetCenterColor(0.02, 0.02, 0.03, 0.92)
    end
    if ctrl.nameLabel and ctrl.nameR then
        ctrl.nameLabel:SetColor(ctrl.nameR, ctrl.nameG, ctrl.nameB, 1.0)
    end
end

function SW:ReapplyHoverStateIfNeeded()
    if not self.favoritesOnly or not self.favPanel or self.favPanel:IsHidden() then return end
    if self.dragState and self.dragState.active then return end

    local mx, my = self:ReadMousePosition(nil)
    if type(mx) ~= "number" or type(my) ~= "number" then return end

    for _, row in ipairs(self.favRows or {}) do
        if row and not row:IsHidden() then
            local hoveredPiece = nil
            for _, slot in ipairs(row.pieceSlots or {}) do
                if slot and not slot:IsHidden() and IsPointInsideControl(slot, mx, my) then
                    slot.hovering = true
                    hoveredPiece = slot
                elseif slot then
                    slot.hovering = false
                end
            end

            if IsPointInsideControl(row, mx, my) then
                self:ApplyRowHoverVisual(row)
                if hoveredPiece and hoveredPiece.pieceData then
                    self:ShowPieceTooltip(hoveredPiece, hoveredPiece.pieceData)
                elseif row.antiquityId then
                    self:ShowAntiquityTooltip(row.iconBg or row, row.antiquityId, row.itemData)
                end
                return
            end
        end
    end
end

function SW:PositionGhostAt(mx, my)
    if not self.dragGhost or type(mx) ~= "number" or type(my) ~= "number" then return end
    self.dragGhost:ClearAnchors()
    self.dragGhost:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, mx + 14, my + 12)
    self.dragGhost:SetHidden(false)
end

function SW:GetVisibleFavoriteRows()
    local visibleRows = {}
    for _, row in ipairs(self.favRows or {}) do
        if row and not row:IsHidden() and row.favKey then
            table.insert(visibleRows, row)
        end
    end
    return visibleRows
end

function SW:GetPinnedRowCount(visibleRows)
    local rows = visibleRows or self:GetVisibleFavoriteRows()
    local count = 0
    for _, r in ipairs(rows) do
        if r.favKey and self:IsFavoritePinned(r.favKey) then
            count = count + 1
        end
    end
    return count
end

function SW:ComputeDropTargetIndex(mouseY, currentTargetIdx, draggedKey)
    local visibleRows = self:GetVisibleFavoriteRows()
    if #visibleRows == 0 then return 1 end

    local isDraggedPinned = draggedKey and self:IsFavoritePinned(draggedKey)
    local pinnedCount = self:GetPinnedRowCount(visibleRows)
    local minAllowedIdx = isDraggedPinned and 1 or math.min(#visibleRows, pinnedCount + 1)

    if not isDraggedPinned and pinnedCount > 0 then
        local lastPinnedRow = visibleRows[pinnedCount]
        if lastPinnedRow then
            local pTop = lastPinnedRow.baseTop or lastPinnedRow:GetTop() or 0
            local pH = lastPinnedRow.rowHeight or lastPinnedRow:GetHeight() or 76
            if mouseY <= (pTop + pH) then
                return minAllowedIdx
            end
        end
    end

    if type(currentTargetIdx) == "number" and currentTargetIdx >= minAllowedIdx and visibleRows[currentTargetIdx] then
        local curRow = visibleRows[currentTargetIdx]
        local top = (curRow.baseTop or curRow:GetTop() or 0) - EXIT_HYSTERESIS_PX
        local h = curRow.rowHeight or curRow:GetHeight() or 76
        local bottom = (curRow.baseTop or curRow:GetTop() or 0) + h + EXIT_HYSTERESIS_PX
        if mouseY >= top and mouseY <= bottom then
            return currentTargetIdx
        end
    end

    for idx = minAllowedIdx, #visibleRows do
        local row = visibleRows[idx]
        local top = row.baseTop or row:GetTop() or 0
        local h = row.rowHeight or row:GetHeight() or 76
        local bottom = top + h
        if mouseY <= bottom then
            return idx
        end
    end

    return math.max(minAllowedIdx, #visibleRows)
end

function SW:ApplyLiveReorderPreview(draggedKey, targetIdx)
    local containerParent = self.favScrollChild or self.favPanel
    if not containerParent then return end
    local visibleRows = self:GetVisibleFavoriteRows()
    if #visibleRows == 0 then return end

    local fromIdx = nil
    for i, row in ipairs(visibleRows) do
        if row.favKey == draggedKey then
            fromIdx = i
            break
        end
    end
    if not fromIdx then return end

    local isDraggedPinned = self:IsFavoritePinned(draggedKey)
    if isDraggedPinned then
        return
    end

    local pinnedCount = self:GetPinnedRowCount(visibleRows)
    local minAllowedIdx = math.min(#visibleRows, pinnedCount + 1)
    if targetIdx < minAllowedIdx then targetIdx = minAllowedIdx end
    if targetIdx > #visibleRows then targetIdx = #visibleRows end

    local previewOrder = {}
    for i, row in ipairs(visibleRows) do
        if i ~= fromIdx then
            table.insert(previewOrder, row)
        end
    end
    table.insert(previewOrder, targetIdx, visibleRows[fromIdx])

    local yOffset = 4
    local targetRowBottomY = nil

    for pos, row in ipairs(previewOrder) do
        local h = row.rowHeight or row:GetHeight() or 76
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, containerParent, TOPLEFT, 0, yOffset)

        if pos == targetIdx then
            targetRowBottomY = yOffset + h
        end

        if row.favKey == draggedKey then
            row:SetAlpha(0.28)
            if row.bg then
                row.bg:SetColor(0.10, 0.24, 0.28, 0.45)
            end
        else
            row:SetAlpha(1.0)
            if row.bg then
                row.bg:SetColor(0.02, 0.02, 0.025, 0.42)
            end
        end

        yOffset = yOffset + h + ROW_SPACING
    end

    local bar = self:EnsureDropSlotIndicator()
    if bar and targetRowBottomY then
        bar:ClearAnchors()
        bar:SetWidth(560)
        bar:SetAnchor(TOPLEFT, containerParent, TOPLEFT, 0, targetRowBottomY + 4)
        bar:SetHidden(false)
    end
end

function SW:ResetRowOffsetsAndPreview()
    if self.dropSlotBar then
        self.dropSlotBar:SetHidden(true)
    end
    local containerParent = self.favScrollChild or self.favPanel
    if not containerParent then return end

    local yOffset = 4
    for _, row in ipairs(self.favRows or {}) do
        if row and not row:IsHidden() then
            local h = row.rowHeight or row:GetHeight() or 76
            row:SetAlpha(1.0)
            if row.bg then
                row.bg:SetColor(0.02, 0.02, 0.025, 0.42)
            end
            row:ClearAnchors()
            row:SetAnchor(TOPLEFT, containerParent, TOPLEFT, 0, yOffset)
            yOffset = yOffset + h + ROW_SPACING
        end
    end
end

function SW:StopDragTracking()
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_DragLoop")
    EVENT_MANAGER:UnregisterForEvent(SW.name .. "_GlobalMouseUp", EVENT_GLOBAL_MOUSE_UP)
    if self.dragGhost then
        self.dragGhost:SetHidden(true)
    end
    if self.dropSlotBar then
        self.dropSlotBar:SetHidden(true)
    end
    if self.dragState and self.dragState.sourceRow then
        self.dragState.sourceRow:SetAlpha(1.0)
    end
end

function SW:FinishDragNow(dropY)
    local ds = self.dragState
    if not ds then return false end

    local wasDragging = ds.active
    local draggedKey = ds.favKey
    local sourceRow = ds.sourceRow
    local finalY = dropY or ds.lastY
    local finalTargetIdx = ds.previewTargetIdx

    local curX, curY = self:ReadMousePosition(sourceRow)
    if type(curY) == "number" then
        finalY = curY
    end

    self.dragState = nil
    self:StopDragTracking()

    if not wasDragging then
        if sourceRow then
            self:ResetRowHoverVisual(sourceRow)
        end
        self:ReapplyHoverStateIfNeeded()
        return false
    end

    if self:IsFavoritePinned(draggedKey) then
        self:ResetRowOffsetsAndPreview()
        self:ReapplyHoverStateIfNeeded()
        return true
    end

    local targetIdx = finalTargetIdx or self:ComputeDropTargetIndex(finalY or 0, nil, draggedKey)
    if self:MoveFavoriteKeyToIndex(draggedKey, targetIdx) then
        self:RefreshFavoritesView()
    else
        self:ResetRowOffsetsAndPreview()
    end

    self:ReapplyHoverStateIfNeeded()
    return true
end

function SW:BeginFavoriteDrag(row)
    if not row or not row.favKey then return end
    if (self.searchQuery or "") ~= "" then return end
    if (self.sortMode or "default") ~= "default" then return end
    if self:IsFavoritePinned(row.favKey) then
        return
    end
    if self.pendingRemovals and self.pendingRemovals[row.favKey] then
        return
    end
    self:StopDragTracking()

    local visibleRows = self:GetVisibleFavoriteRows()
    local initialIdx = nil
    for idx, r in ipairs(visibleRows) do
        r.baseTop = r:GetTop()
        if r == row then
            initialIdx = idx
        end
    end

    local mx, my = self:ReadMousePosition(row)
    local startX = mx or 0
    local startY = my or 0
    local ghost = self:EnsureDragGhost()

    if row.itemData then
        ghost.icon:SetTexture(row.itemData.icon or PIECE_UNKNOWN_TEX)
        ghost.label:SetColor(row.itemData.r or 0.95, row.itemData.g or 0.90, row.itemData.b or 0.72, 1.0)
        ghost.label:SetText(row.itemData.name or "")
    end

    self.dragState = {
        favKey = row.favKey,
        sourceRow = row,
        startX = startX,
        startY = startY,
        lastX = startX,
        lastY = startY,
        active = false,
        justStarted = true,
        previewTargetIdx = initialIdx,
    }

    if type(EVENT_GLOBAL_MOUSE_UP) == "number" then
        EVENT_MANAGER:RegisterForEvent(SW.name .. "_GlobalMouseUp", EVENT_GLOBAL_MOUSE_UP, function(_, button)
            if button == MOUSE_BUTTON_INDEX_LEFT and self.dragState and not self.dragState.justStarted then
                self:FinishDragNow()
            end
        end)
    end

    EVENT_MANAGER:RegisterForUpdate(SW.name .. "_DragLoop", 10, function()
        local ds = self.dragState
        if not ds then
            self:StopDragTracking()
            return
        end

        if type(IsMouseButtonDown) == "function" and not IsMouseButtonDown(MOUSE_BUTTON_INDEX_LEFT) then
            self:FinishDragNow()
            return
        end

        local curX, curY = self:ReadMousePosition(ds.sourceRow)
        if type(curX) == "number" and type(curY) == "number" then
            ds.lastX = curX
            ds.lastY = curY

            if not ds.active then
                local dx = math.abs(curX - ds.startX)
                local dy = math.abs(curY - ds.startY)
                if dx >= DRAG_THRESHOLD_PX or dy >= DRAG_THRESHOLD_PX then
                    ds.active = true
                    self:HideAntiquityTooltip()
                    for _, r in ipairs(self.favRows or {}) do
                        self:ResetRowHoverVisual(r)
                    end
                end
            end

            if ds.active then
                self:PositionGhostAt(curX, curY)
                local targetIdx = self:ComputeDropTargetIndex(curY, ds.previewTargetIdx, ds.favKey)
                if targetIdx ~= ds.previewTargetIdx then
                    ds.previewTargetIdx = targetIdx
                    self:ApplyLiveReorderPreview(ds.favKey, targetIdx)
                end
            end
        end

        ds.justStarted = false
    end)
end

function SW:ShowPieceTooltip(anchorCtrl, piece)
    if self.dragState and self.dragState.active then return end
    if not anchorCtrl or not piece then return end

    if InformationTooltip and type(InformationTooltip.AddLine) == "function" then
        if type(ClearTooltip) == "function" then
            ClearTooltip(InformationTooltip)
        end
        InitializeTooltip(InformationTooltip, anchorCtrl, RIGHT, -12, 0, LEFT)
        local titleColorR, titleColorG, titleColorB = 0.72, 0.72, 0.75
        if (piece.foundCount or 0) > 0 then
            titleColorR, titleColorG, titleColorB = 0.95, 0.90, 0.72
        elseif piece.hasLead then
            titleColorR, titleColorG, titleColorB = 1.0, 0.92, 0.45
        end
        InformationTooltip:AddLine(string.upper(tostring(piece.name or "")), "ZoFontWinH3", titleColorR, titleColorG, titleColorB)

        local statusText = "Not Found"
        if (piece.foundCount or 0) > 0 then
            statusText = string.format("Found (%d)", tonumber(piece.foundCount or 0))
        elseif piece.hasLead then
            statusText = "Active Lead"
        end
        InformationTooltip:AddLine(string.format("Status: %s | Zone: %s", statusText, tostring(piece.zoneText or "-")), "ZoFontGame", 0.90, 0.88, 0.80)

        if piece.leadText then
            InformationTooltip:AddLine(FormatLeadExpiresColored(piece.leadText, piece.leadRemainingSec), "ZoFontGame", 0.92, 0.90, 0.84)
        end
    end
end

function SW:ShowAntiquityTooltip(anchorCtrl, aid, itemInfo)
    if self.dragState and self.dragState.active then return end
    if not anchorCtrl or not aid then return end

    if InformationTooltip and type(InformationTooltip.AddLine) == "function" then
        ClearTooltip(InformationTooltip)
        InitializeTooltip(InformationTooltip, anchorCtrl, RIGHT, -12, 0, LEFT)
        if itemInfo then
            InformationTooltip:AddLine(string.upper(tostring(itemInfo.name or "")), "ZoFontWinH2", itemInfo.r, itemInfo.g, itemInfo.b)
            InformationTooltip:AddLine(string.format("Type: %s | Found: %d", tostring(itemInfo.typeText or "-"), tonumber(itemInfo.foundCount or 0)), "ZoFontGame", 0.90, 0.88, 0.80)
            if itemInfo.isSet then
                InformationTooltip:AddLine(string.format("Pieces Found: %d / %d", tonumber(itemInfo.piecesFound or 0), tonumber(itemInfo.piecesTotal or 0)), "ZoFontGame", 0.90, 0.88, 0.80)
            else
                InformationTooltip:AddLine(string.format("Difficulty: %s | Zone: %s", tostring(itemInfo.difficultyText or "-"), tostring(itemInfo.zoneText or "-")), "ZoFontGame", 0.90, 0.88, 0.80)
                if itemInfo.leadText then
                    InformationTooltip:AddLine(FormatLeadExpiresColored(itemInfo.leadText, itemInfo.leadRemainingSec), "ZoFontGame", 0.92, 0.90, 0.84)
                end
            end
        end
    end
end

function SW:HideAntiquityTooltip()
    if AntiquityTooltip and type(ClearTooltip) == "function" then
        ClearTooltip(AntiquityTooltip)
    end
    if ItemTooltip and type(ClearTooltip) == "function" then
        ClearTooltip(ItemTooltip)
    end
    if InformationTooltip and type(ClearTooltip) == "function" then
        ClearTooltip(InformationTooltip)
    end
end

function SW:ScrySelectedAntiquity(aid, isSet)
    if not aid or isSet then return end
    if type(ScryForAntiquity) == "function" then
        ScryForAntiquity(aid)
        return
    end
    if ANTIQUITY_JOURNAL_MANAGER and type(ANTIQUITY_JOURNAL_MANAGER.ScryForAntiquity) == "function" then
        ANTIQUITY_JOURNAL_MANAGER:ScryForAntiquity(aid)
        return
    end
    if ZO_AntiquityJournal_Keyboard and type(ZO_AntiquityJournal_Keyboard.ScryForAntiquity) == "function" then
        ZO_AntiquityJournal_Keyboard:ScryForAntiquity(aid)
    end
end

local function ResolveLinkFromRewardId(rewardId, depth)
    if type(rewardId) ~= "number" or rewardId <= 0 or (depth or 0) > 2 then
        return nil
    end

    local link = nil
    local rewardType = type(GetRewardType) == "function" and GetRewardType(rewardId) or nil

    if REWARD_ENTRY_TYPE_COLLECTIBLE and rewardType == REWARD_ENTRY_TYPE_COLLECTIBLE then
        if type(GetCollectibleRewardCollectibleId) == "function" and type(GetCollectibleLink) == "function" then
            local collectibleId = GetCollectibleRewardCollectibleId(rewardId)
            if type(collectibleId) == "number" and collectibleId > 0 then
                link = GetCollectibleLink(collectibleId, LINK_STYLE_BRACKETS)
            end
        end
    elseif REWARD_ENTRY_TYPE_ITEM and rewardType == REWARD_ENTRY_TYPE_ITEM then
        if type(GetItemRewardItemLink) == "function" then
            link = GetItemRewardItemLink(rewardId, 1)
        end
    end

    if (not link or link == "") and type(GetItemRewardItemLink) == "function" then
        link = GetItemRewardItemLink(rewardId, 1)
    end

    if (not link or link == "") and type(GetCollectibleRewardCollectibleId) == "function" and type(GetCollectibleLink) == "function" then
        local collectibleId = GetCollectibleRewardCollectibleId(rewardId)
        if type(collectibleId) == "number" and collectibleId > 0 then
            link = GetCollectibleLink(collectibleId, LINK_STYLE_BRACKETS)
        end
    end

    if (not link or link == "") and REWARDS_MANAGER and type(REWARDS_MANAGER.GetInfoForReward) == "function" then
        local rewardData = REWARDS_MANAGER:GetInfoForReward(rewardId, 1)
        if type(rewardData) == "table" then
            link = rewardData.itemLink or (type(rewardData.GetItemLink) == "function" and rewardData:GetItemLink())
            if (not link or link == "") and type(rewardData.collectibleId) == "number" and rewardData.collectibleId > 0 and type(GetCollectibleLink) == "function" then
                link = GetCollectibleLink(rewardData.collectibleId, LINK_STYLE_BRACKETS)
            end
            if (not link or link == "") and type(rewardData.rewardId) == "number" and rewardData.rewardId > 0 and rewardData.rewardId ~= rewardId then
                link = ResolveLinkFromRewardId(rewardData.rewardId, (depth or 0) + 1)
            end
        end
    end

    if type(link) == "string" and link ~= "" then
        link = string.gsub(link, "^|H%d+:", "|H1:")
        if string.find(link, "|h|h", 1, true) and type(GetItemLinkName) == "function" then
            local itemName = GetItemLinkName(link)
            if type(itemName) == "string" and itemName ~= "" then
                link = string.gsub(link, "|h|h", "|h" .. zo_strformat("<<C:1>>", itemName) .. "|h", 1)
            end
        end
        return link
    end

    return nil
end

local function ResolveAntiquityRewardLink(aid, isSet)
    if type(aid) ~= "number" or aid <= 0 then return nil end

    local rewardId = 0

    if isSet then
        if type(GetAntiquitySetRewardId) == "function" then
            rewardId = GetAntiquitySetRewardId(aid) or 0
        end
        if (type(rewardId) ~= "number" or rewardId <= 0) and ANTIQUITY_DATA_MANAGER and type(ANTIQUITY_DATA_MANAGER.GetAntiquitySetData) == "function" then
            local setData = ANTIQUITY_DATA_MANAGER:GetAntiquitySetData(aid)
            if setData and type(setData.GetRewardId) == "function" then
                rewardId = setData:GetRewardId() or 0
            end
        end
    else
        if type(GetAntiquityRewardId) == "function" then
            rewardId = GetAntiquityRewardId(aid) or 0
        end
        if (type(rewardId) ~= "number" or rewardId <= 0) and ANTIQUITY_DATA_MANAGER and type(ANTIQUITY_DATA_MANAGER.GetAntiquityData) == "function" then
            local antData = ANTIQUITY_DATA_MANAGER:GetAntiquityData(aid)
            if antData then
                if type(antData.GetRewardId) == "function" then
                    rewardId = antData:GetRewardId() or 0
                end
                if (type(rewardId) ~= "number" or rewardId <= 0) and type(antData.GetAntiquitySetData) == "function" then
                    local setData = antData:GetAntiquitySetData()
                    if setData and type(setData.GetRewardId) == "function" then
                        rewardId = setData:GetRewardId() or 0
                    end
                end
            end
        end
        if (type(rewardId) ~= "number" or rewardId <= 0) and type(GetAntiquitySetId) == "function" then
            local setId = GetAntiquitySetId(aid)
            if type(setId) == "number" and setId > 0 then
                if type(GetAntiquitySetRewardId) == "function" then
                    rewardId = GetAntiquitySetRewardId(setId) or 0
                end
                if (type(rewardId) ~= "number" or rewardId <= 0) and ANTIQUITY_DATA_MANAGER and type(ANTIQUITY_DATA_MANAGER.GetAntiquitySetData) == "function" then
                    local setData = ANTIQUITY_DATA_MANAGER:GetAntiquitySetData(setId)
                    if setData and type(setData.GetRewardId) == "function" then
                        rewardId = setData:GetRewardId() or 0
                    end
                end
            end
        end
    end

    if type(rewardId) == "number" and rewardId > 0 then
        return ResolveLinkFromRewardId(rewardId, 0)
    end

    return nil
end

function SW:LinkAntiquityInChat(aid, isSet)
    if type(aid) ~= "number" then return end
    local link = ResolveAntiquityRewardLink(aid, isSet)

    if not link or link == "" then
        if isSet then
            if type(GetAntiquitySetName) == "function" then
                local setName = GetAntiquitySetName(aid)
                if setName and setName ~= "" then
                    link = "[" .. zo_strformat("<<C:1>>", setName) .. "]"
                end
            end
        elseif type(GetAntiquityName) == "function" then
            local name = GetAntiquityName(aid)
            if name and name ~= "" then
                link = "[" .. zo_strformat("<<C:1>>", name) .. "]"
            end
        end
    end

    if link and link ~= "" and CHAT_SYSTEM then
        if self.searchEditBox and type(self.searchEditBox.LoseFocus) == "function" then
            self.searchEditBox:LoseFocus()
        end

        local isOpen = false
        if type(CHAT_SYSTEM.IsTextEntryOpen) == "function" then
            isOpen = CHAT_SYSTEM:IsTextEntryOpen()
        elseif CHAT_SYSTEM.textEntry and type(CHAT_SYSTEM.textEntry.IsOpen) == "function" then
            isOpen = CHAT_SYSTEM.textEntry:IsOpen()
        end

        if isOpen and type(ZO_LinkHandler_InsertLink) == "function" then
            local ok = ZO_LinkHandler_InsertLink(link)
            if ok then return end
        end

        if type(CHAT_SYSTEM.StartTextEntry) == "function" then
            local existingText = ""
            if isOpen and CHAT_SYSTEM.textEntry and type(CHAT_SYSTEM.textEntry.GetText) == "function" then
                existingText = CHAT_SYSTEM.textEntry:GetText() or ""
            end
            if existingText ~= "" then
                local sep = string.sub(existingText, -1) == " " and "" or " "
                CHAT_SYSTEM:StartTextEntry(existingText .. sep .. link .. " ")
            else
                CHAT_SYSTEM:StartTextEntry(link .. " ")
            end
        elseif type(ZO_LinkHandler_InsertLink) == "function" then
            ZO_LinkHandler_InsertLink(link)
        end
    end
end

-- Zone of an antiquity, for the map. Set pieces often report no zone of their own, so the set and
-- the other pieces of the set are asked as well.
function SW:ResolveAntiquityMapZoneId(aid, setIdHint)
    local function ZoneOf(id)
        local z = 0
        if type(GetAntiquityZoneId) == "function" then
            local ok, v = pcall(GetAntiquityZoneId, id)
            if ok and type(v) == "number" then z = v end
        end
        if z <= 0 and ANTIQUITY_DATA_MANAGER and type(ANTIQUITY_DATA_MANAGER.GetAntiquityData) == "function" then
            local ok, antData = pcall(ANTIQUITY_DATA_MANAGER.GetAntiquityData, ANTIQUITY_DATA_MANAGER, id)
            if ok and antData and type(antData.GetZoneId) == "function" then
                local ok2, v = pcall(antData.GetZoneId, antData)
                if ok2 and type(v) == "number" then z = v end
            end
        end
        return z
    end

    local z = ZoneOf(aid)
    if z > 0 then return z end

    local setId = setIdHint
    if not setId and type(GetAntiquitySetId) == "function" then
        local ok, v = pcall(GetAntiquitySetId, aid)
        if ok and type(v) == "number" and v > 0 then setId = v end
    end
    if not setId then return 0 end

    if ANTIQUITY_DATA_MANAGER and type(ANTIQUITY_DATA_MANAGER.GetAntiquitySetData) == "function" then
        local ok, setData = pcall(ANTIQUITY_DATA_MANAGER.GetAntiquitySetData, ANTIQUITY_DATA_MANAGER, setId)
        if ok and setData and type(setData.GetZoneId) == "function" then
            local ok2, v = pcall(setData.GetZoneId, setData)
            if ok2 and type(v) == "number" and v > 0 then return v end
        end
    end

    -- the other pieces of the set: use their zone when all of those that know one agree
    local setDetail = SW_GetAntiquityDetails(setId, "", true)
    local agreed = 0
    if setDetail and type(setDetail.pieces) == "table" then
        for _, p in ipairs(setDetail.pieces) do
            if p.id and p.id ~= aid then
                local pz = ZoneOf(p.id)
                if pz > 0 then
                    if agreed == 0 then
                        agreed = pz
                    elseif agreed ~= pz then
                        return 0
                    end
                end
            end
        end
    end
    return agreed
end

function SW:ShowAntiquityOnMap(aid, isSet, setIdHint)
    if isSet or type(aid) ~= "number" then return end
    local zoneId = self:ResolveAntiquityMapZoneId(aid, setIdHint)
    local mapIndex = (zoneId > 0 and type(GetMapIndexByZoneId) == "function") and GetMapIndexByZoneId(zoneId) or nil

    if mapIndex and WORLD_MAP_MANAGER and type(WORLD_MAP_MANAGER.SetMapByIndex) == "function" then
        if SCENE_MANAGER and type(SCENE_MANAGER.Show) == "function" then
            SCENE_MANAGER:Show("worldMap")
        end
        WORLD_MAP_MANAGER:SetMapByIndex(mapIndex)
        return
    end

    -- the game does not know a map location for this one: say so instead of doing nothing
    local msg = string.format("ScryWatch: no map location found for this lead (id %s).", tostring(aid))
    local shown = false
    if type(ZO_Alert) == "function" and UI_ALERT_CATEGORY_ALERT and SOUNDS and SOUNDS.NONE then
        shown = pcall(ZO_Alert, UI_ALERT_CATEGORY_ALERT, SOUNDS.NONE, msg)
    end
    if not shown and type(d) == "function" then
        d(msg)
    end
end

function SW:UpdateFavoriteIconVisual(hovering)
    if not self.favIconTex then return end
    if hovering ~= nil then self.favIconHovered = hovering end
    local on = not not self.favoritesOnly
    hovering = not not self.favIconHovered
    local brightness = (on or hovering) and 1 or 0.72
    self.favIconTex:SetColor(brightness, brightness, brightness, 1)
    if self.favIconGlow then
        self.favIconGlow:SetHidden(not on and not hovering)
        self.favIconGlow:SetColor(1, 1, 1, on and 1 or 0.6)
    end
end

-- width of one space in the font of the "Filter By" label
local filterSpaceMeasure = nil
local filterSpaceByFont = {}
local function MeasureSpaceWidthForLabel(label)
    local font = (label and type(label.GetFont) == "function") and label:GetFont() or nil
    if font and filterSpaceByFont[font] then return filterSpaceByFont[font] end
    local w = 5
    pcall(function()
        if not filterSpaceMeasure then
            filterSpaceMeasure = WINDOW_MANAGER:CreateControl("ScryWatchFilterSpaceMeasure", GuiRoot, CT_LABEL)
            filterSpaceMeasure:SetAlpha(0)
            filterSpaceMeasure:SetMouseEnabled(false)
        end
        if font then filterSpaceMeasure:SetFont(font) end
        filterSpaceMeasure:SetText("a a")
        local w1 = filterSpaceMeasure:GetTextWidth()
        filterSpaceMeasure:SetText("aa")
        local w2 = filterSpaceMeasure:GetTextWidth()
        if type(w1) == "number" and type(w2) == "number" and w1 > w2 then
            w = math.floor(w1 - w2 + 0.5)
        end
    end)
    if w < 3 or w > 14 then w = 5 end
    if font then filterSpaceByFont[font] = w end
    return w
end

function SW:PositionFavoriteIcon(root)
    if not self.favIconBtn or not root then return end
    self.favIconBtn:ClearAnchors()
    local filterLabel = FindFilterByLabel(root)
    if filterLabel then
        self.favIconBtn:SetParent(filterLabel:GetParent() or root)
        -- exactly one space after "Filter By", on the same line as the text
        self.favIconBtn:SetAnchor(LEFT, filterLabel, RIGHT, MeasureSpaceWidthForLabel(filterLabel), -1)
    else
        self.favIconBtn:SetParent(root)
        self.favIconBtn:SetAnchor(TOPLEFT, root, TOPLEFT, 104, 115)
    end
end

function SW:CreateFilterIconButton(parent)
    if self.favIconBtn or not parent then return end

    local wm = WINDOW_MANAGER

    local btn = wm:CreateControl("ScryWatchFavoritesPinBtn", parent, CT_CONTROL)
    btn:SetDimensions(26, 26)
    btn:SetDrawTier(DT_HIGH)
    btn:SetDrawLayer(DL_OVERLAY)
    btn:SetMouseEnabled(true)
    btn:SetHidden(false)

    local function IconPart(name, size, level, texture)
        local t = wm:CreateControl("ScryWatchFavoritesIcon" .. name, btn, CT_TEXTURE)
        t:SetDimensions(size, size)
        t:SetAnchor(CENTER, btn, CENTER, 0, 0)
        t:SetDrawTier(DT_HIGH)
        t:SetDrawLayer(DL_OVERLAY)
        t:SetDrawLevel(level)
        t:SetTexture(texture)
        t:SetMouseEnabled(false)
        return t
    end
    local glow = IconPart("Glow", 38, 1, "EsoUI/Art/TreeIcons/journal_tabicon_antiquities_over.dds")
    if type(glow.SetBlendMode) == "function" and TEX_BLEND_MODE_ADD then
        glow:SetBlendMode(TEX_BLEND_MODE_ADD)
    end
    glow:SetHidden(true)
    local tex = IconPart("Outer", 32, 2, "EsoUI/Art/TreeIcons/journal_tabicon_antiquities_down.dds")

    btn:SetHandler("OnMouseEnter", function(ctrl)
        self:UpdateFavoriteIconVisual(true)
        if ZO_Tooltips_ShowTextTooltip then
            ZO_Tooltips_ShowTextTooltip(ctrl, TOP, "ScryWatch")
        end
    end)

    btn:SetHandler("OnMouseExit", function()
        if ZO_Tooltips_HideTextTooltip then
            ZO_Tooltips_HideTextTooltip()
        end
        self:UpdateFavoriteIconVisual(false)
    end)

    btn:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
            self.favoritesOnly = not self.favoritesOnly
            if self.sv then
                self.sv.favoritesOnly = self.favoritesOnly
            end
            self:UpdateFavoriteIconVisual()
            self:RefreshFavoritesView()
        end
    end)

    self.favIconBtn = btn
    self.favIconTex = tex
    self.favIconGlow = glow
    self:PositionFavoriteIcon(parent)
    self:UpdateFavoriteIconVisual()
end

function SW:LayoutRightBackground()
    if not self.rightBg then return end
    local screenW, screenH = GuiRoot:GetDimensions()

    local leftX = math.floor(screenW * 0.510)
    local topY = 104
    local bottomMargin = 57
    local width = math.max(300, screenW - leftX)
    local height = math.max(240, screenH - topY - bottomMargin)

    self.rightBg:ClearAnchors()
    self.rightBg:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, leftX, topY)
    self.rightBg:SetDimensions(width, height)
    self:PositionSearchBox()
end

function SW:SetRightBackgroundVisible(visible)
    if not self.rightBg then return end
    self:LayoutRightBackground()
    self.rightBg:SetHidden(not visible)
end

-- true for anything that belongs to ScryWatch itself (never hidden by the stray-label scan)
function SW:IsOwnUiControl(ctrl, root)
    local cur = ctrl
    for _ = 1, 40 do
        if not cur or cur == root then return false end
        if cur == self.favPanel or cur == self.rightBg or cur == self.zoneAlertBanner or cur == self.newLeadBanner
            or cur == self.favOptionsPopup or cur == self.favZonesPopup or cur == self.favZoneSubPopup or cur == self.favSortPopup
            or cur == self.dragGhost or cur == self.dropSlotBar or cur == self.editInteractionBlocker
            or cur == self.miniEditTooltip or cur == self.favIconBtn then
            return true
        end
        cur = type(cur.GetParent) == "function" and cur:GetParent() or nil
    end
    return false
end

local function IsCategoryTreeLabel(ctrl, root)
    if not ctrl then return false end
    local screenW = GuiRoot and GuiRoot:GetDimensions() or 1920
    local left = type(ctrl.GetLeft) == "function" and ctrl:GetLeft() or nil
    if type(left) == "number" and left < math.floor(screenW * 0.45) then
        return true
    end

    local cname = type(ctrl.GetName) == "function" and string.lower(tostring(ctrl:GetName() or "")) or ""
    if string.find(cname, "category", 1, true) or string.find(cname, "navigation", 1, true) or string.find(cname, "tree", 1, true) then
        return true
    end

    local cur = type(ctrl.GetParent) == "function" and ctrl:GetParent() or nil
    for _ = 1, 8 do
        if not cur or cur == root then break end
        local pname = type(cur.GetName) == "function" and string.lower(tostring(cur:GetName() or "")) or ""
        if string.find(pname, "category", 1, true) or string.find(pname, "navigation", 1, true) or string.find(pname, "tree", 1, true) then
            return true
        end
        cur = type(cur.GetParent) == "function" and cur:GetParent() or nil
    end

    return false
end

local function IsEmptyListLabel(ctrl)
    if not ctrl or type(ctrl.GetText) ~= "function" then return false end
    local rawText = ctrl:GetText()
    if type(rawText) ~= "string" then return false end
    local cleanText = StripColorCodes(rawText)
    local lowered = LowerText(cleanText)
    return string.find(lowered, "this list is empty", 1, true) ~= nil
        or (string.find(lowered, "list is empty", 1, true) ~= nil and string.len(cleanText) <= 40)
end

function SW:IsEntryListNonEmpty()
    if not self.entryList then
        self.entryList = FindAntiquityEntryList(FindCodexRoot())
    end
    if self.entryList then
        if type(ZO_ScrollList_GetDataList) == "function" then
            local ok, dataList = pcall(ZO_ScrollList_GetDataList, self.entryList)
            if ok and type(dataList) == "table" and #dataList > 0 then
                return true
            end
        end
        if type(self.entryList.data) == "table" and #self.entryList.data > 0 then
            return true
        end
        if type(self.entryList.activeControls) == "table" and next(self.entryList.activeControls) ~= nil then
            return true
        end
    end

    local journal = _G["ZO_AntiquityJournal_Keyboard"]
    if type(journal) == "table" then
        if type(journal.antiquityList) == "table" and type(journal.antiquityList.GetNumChildren) == "function" then
            for i = 1, journal.antiquityList:GetNumChildren() do
                local ch = journal.antiquityList:GetChild(i)
                if ch and type(ch.IsHidden) == "function" and not ch:IsHidden() then
                    return true
                end
            end
        end
    end

    local root = FindCodexRoot()
    if root and root.GetNumChildren then
        local foundVisibleRow = false
        local function ScanRows(ctrl)
            if foundVisibleRow or not ctrl then return end
            if not self:IsOwnUiControl(ctrl, root) and type(ctrl.IsHidden) == "function" and not ctrl:IsHidden() then
                local aid = ExtractAntiquityInfoFromControl(ctrl)
                if aid then
                    foundVisibleRow = true
                    return
                end
            end
            if ctrl.GetNumChildren then
                local n = ctrl:GetNumChildren()
                for i = 1, n do
                    ScanRows(ctrl:GetChild(i))
                    if foundVisibleRow then return end
                end
            end
        end
        ScanRows(root)
        if foundVisibleRow then
            return true
        end
    end

    return false
end

-- A label of the base game that is drawn on top of or behind the favorites list, e.g. the
-- "Requires the Scrying skill line, acquirable in ..." notice of a character that cannot scry.
function SW:ShouldHideStrayLabel(ctrl, root)
    if type(ctrl.GetText) ~= "function" or type(ctrl.IsHidden) ~= "function" then return false end
    if ctrl:IsHidden() then return false end
    local rawText = ctrl:GetText()
    if type(rawText) ~= "string" then return false end
    local cleanText = StripColorCodes(rawText)
    if cleanText == "" then return false end
    if self:IsOwnUiControl(ctrl, root) then return false end
    if IsCategoryTreeLabel(ctrl, root) then return false end
    if not IsEffectivelyShown(ctrl, root) then return false end

    local lowered = LowerText(cleanText)
    for _, hName in ipairs(CATEGORY_HEADER_NAMES) do
        if lowered == hName then
            return false
        end
    end

    if IsEmptyListLabel(ctrl) then
        return self.favoritesOnly == true or self:IsEntryListNonEmpty()
    end

    if string.len(cleanText) < STRAY_LABEL_MIN_CHARS then return false end

    if ContainsAny(lowered, GAME_TEXT.scryRequirement) then
        return true
    end

    -- Fallback: a notice whose centre lies over the favorites panel or right codex area
    if type(ctrl.GetLeft) == "function" and type(ctrl.GetRight) == "function"
        and type(ctrl.GetTop) == "function" and type(ctrl.GetBottom) == "function" then
        local cl, cr, ct, cb = ctrl:GetLeft(), ctrl:GetRight(), ctrl:GetTop(), ctrl:GetBottom()
        if type(cl) == "number" and type(cr) == "number" and type(ct) == "number" and type(cb) == "number" then
            local cx, cy = (cl + cr) / 2, (ct + cb) / 2
            local panel = self.favPanel
            if panel and type(panel.GetLeft) == "function" then
                local pl, pr, pt, pb = panel:GetLeft(), panel:GetRight(), panel:GetTop(), panel:GetBottom()
                if type(pl) == "number" and type(pr) == "number" and type(pt) == "number" and type(pb) == "number" then
                    if cx >= pl and cx <= pr and cy >= pt and cy <= pb then
                        return true
                    end
                end
            end
            local screenW = GuiRoot and GuiRoot:GetDimensions() or 1920
            if cx >= math.floor(screenW * 0.48) and cy >= 95 then
                return true
            end
        end
    end
    return false
end

function SW:SyncEmptyListLabelsVisibility(root)
    if not root or not root.GetNumChildren then return end
    if self.favoritesOnly then return end
    local listHasItems = self:IsEntryListNonEmpty()

    local function Scan(ctrl)
        if not ctrl then return end
        if not self:IsOwnUiControl(ctrl, root) and type(ctrl.GetType) == "function" and ctrl:GetType() == CT_LABEL then
            if IsEmptyListLabel(ctrl) and type(ctrl.SetHidden) == "function" then
                if listHasItems then
                    ctrl:SetHidden(true)
                end
            end
        end
        if ctrl.GetNumChildren then
            local n = ctrl:GetNumChildren()
            for i = 1, n do
                Scan(ctrl:GetChild(i))
            end
        end
    end

    Scan(root)
end

function SW:RestoreStrayLabels()
    if not self._hiddenStrayLabels then return end
    local listHasItems = self:IsEntryListNonEmpty()
    for ctrl, wasHidden in pairs(self._hiddenStrayLabels) do
        if ctrl and type(ctrl.SetHidden) == "function" then
            if IsEmptyListLabel(ctrl) then
                if listHasItems then
                    ctrl:SetHidden(true)
                elseif wasHidden ~= nil then
                    ctrl:SetHidden(not not wasHidden)
                end
            else
                ctrl:SetHidden(false)
            end
        end
    end
    self._hiddenStrayLabels = {}
end

function SW:SetFavoritesHeaderExtrasHidden(root, hide)
    if not root then return end

    self._hiddenFavExtras = self._hiddenFavExtras or {}
    self._hiddenStrayLabels = self._hiddenStrayLabels or {}
    if not hide then
        self:RestoreStrayLabels()
    end

    local function IsProtectedCtrl(ctrl)
        if not ctrl then return true end
        if ctrl == self.favPanel or ctrl == self.favHeader or ctrl == self.favOptionsBtn or ctrl == self.favOptionsLabel or ctrl == self.favClearFilterBtn or ctrl == self.favClearFilterLabel or ctrl == self.favSearchBg or ctrl == self.favSearchEdit or ctrl == self.favSearchPlaceholder or ctrl == self.favSearchClearBtn or ctrl == self.favSearchClearLabel or ctrl == self.favOptionsPopup or ctrl == self.favZonesPopup or ctrl == self.favZoneSubPopup or ctrl == self.favSortPopup or ctrl == self.favEmptyLabel or ctrl == self.rightBg or ctrl == self.dropSlotBar or ctrl == self.dragGhost or ctrl == self.favScrollContainer or ctrl == self.favScrollChild or ctrl == self.zoneAlertBanner or ctrl == self.editInteractionBlocker or ctrl == self.miniEditTooltip then
            return true
        end
        for _, r in ipairs(self.favRows or {}) do
            if ctrl == r then return true end
        end
        return false
    end

    local function ShowCtrlChain(ctrl)
        local cur = ctrl
        for _ = 1, 5 do
            if not cur or cur == root or IsProtectedCtrl(cur) then break end
            if type(cur.SetHidden) == "function" then
                cur:SetHidden(false)
            end
            cur = cur:GetParent()
        end
    end

    local combo = FindAllAntiquitiesComboBox(root)
    local zoneLabel = FindCurrentZoneHeaderLabel(root)
    local isCurrentZone = IsCurrentZoneHeaderActive(zoneLabel)
    local zLeft = zoneLabel and type(zoneLabel.GetLeft) == "function" and zoneLabel:GetLeft() or nil
    local zTop = zoneLabel and type(zoneLabel.GetTop) == "function" and zoneLabel:GetTop() or nil
    local zBottom = zoneLabel and type(zoneLabel.GetBottom) == "function" and zoneLabel:GetBottom() or nil

    if not zBottom and type(zTop) == "number" then
        zBottom = zTop + 28
    end

    local screenW, screenH = GuiRoot:GetDimensions()
    local refLeft = zLeft or math.floor(screenW * 0.40)
    local refTop = zTop or 100
    local refBottom = zBottom or 135

    if hide or isCurrentZone then
        if combo and not IsProtectedCtrl(combo) and type(combo.IsHidden) == "function" and type(combo.SetHidden) == "function" then
            if self._hiddenFavExtras[combo] == nil then
                self._hiddenFavExtras[combo] = combo:IsHidden()
            end
            combo:SetHidden(true)
        end

        local function ScanBarsHide(ctrl)
            if not ctrl then return end
            local ctype = type(ctrl.GetType) == "function" and ctrl:GetType() or nil
            local top = type(ctrl.GetTop) == "function" and ctrl:GetTop() or nil
            local left = type(ctrl.GetLeft) == "function" and ctrl:GetLeft() or nil
            local right = type(ctrl.GetRight) == "function" and ctrl:GetRight() or nil

            if ctype == CT_STATUSBAR
                and not IsProtectedCtrl(ctrl)
                and type(top) == "number" and top >= 0 and top <= (screenH * 0.35)
                and top >= (refTop - 16) and top <= (refBottom + 60)
                and (not left or math.abs(left - refLeft) < 180 or (right and right > refLeft)) then
                if self._hiddenFavExtras[ctrl] == nil and type(ctrl.IsHidden) == "function" then
                    self._hiddenFavExtras[ctrl] = ctrl:IsHidden()
                end
                if type(ctrl.SetHidden) == "function" then
                    ctrl:SetHidden(true)
                end
            end

            if hide and ctype == CT_LABEL and self:ShouldHideStrayLabel(ctrl, root) then
                if self._hiddenStrayLabels[ctrl] == nil then
                    self._hiddenStrayLabels[ctrl] = ctrl:IsHidden()
                end
                ctrl:SetHidden(true)
            end

            if ctrl.GetNumChildren then
                local n = ctrl:GetNumChildren()
                for i = 1, n do
                    ScanBarsHide(ctrl:GetChild(i))
                end
            end
        end

        ScanBarsHide(root)
    else
        if combo and type(combo.SetHidden) == "function" then
            ShowCtrlChain(combo)
            combo:SetHidden(false)
        end

        for ctrl in pairs(self._hiddenFavExtras) do
            if ctrl and type(ctrl.SetHidden) == "function" then
                ShowCtrlChain(ctrl)
                ctrl:SetHidden(false)
            end
        end

        local function ScanBarsShow(ctrl)
            if not ctrl then return end
            local ctype = type(ctrl.GetType) == "function" and ctrl:GetType() or nil
            local top = type(ctrl.GetTop) == "function" and ctrl:GetTop() or nil
            local left = type(ctrl.GetLeft) == "function" and ctrl:GetLeft() or nil
            local right = type(ctrl.GetRight) == "function" and ctrl:GetRight() or nil

            if ctype == CT_STATUSBAR
                and not IsProtectedCtrl(ctrl)
                and type(top) == "number" and top >= 0 and top <= (screenH * 0.35)
                and top >= (refTop - 16) and top <= (refBottom + 60)
                and (not left or math.abs(left - refLeft) < 180 or (right and right > refLeft)) then
                ShowCtrlChain(ctrl)
                if type(ctrl.SetHidden) == "function" then
                    ctrl:SetHidden(false)
                end
            end

            if ctrl.GetNumChildren then
                local n = ctrl:GetNumChildren()
                for i = 1, n do
                    ScanBarsShow(ctrl:GetChild(i))
                end
            end
        end

        ScanBarsShow(root)
        self._hiddenFavExtras = {}
        self:SyncEmptyListLabelsVisibility(root)
    end
end

function SW:UpdateCurrentZoneHeaderVisibility(root, hideHeader)
    if not root then
        root = FindCodexRoot()
    end
    local shouldHide = not not hideHeader
    local zoneLabel = FindCurrentZoneHeaderLabel(root)
    if zoneLabel and type(zoneLabel.SetHidden) == "function" then
        zoneLabel:SetHidden(shouldHide)
    end
    self:SetFavoritesHeaderExtrasHidden(root, shouldHide)
end

local function IsZoneSpecActive(spec, zoneFilterMode)
    if not spec or not zoneFilterMode then return false end
    if not spec.hasSubmenu then
        return NormalizeZoneCompareName(spec.id) == NormalizeZoneCompareName(zoneFilterMode)
    end
    local normFilter = NormalizeZoneCompareName(zoneFilterMode)
    for _, zName in ipairs(spec.zones or {}) do
        if NormalizeZoneCompareName(zName) == normFilter then
            return true
        end
    end
    return false
end

-- (defined here, above its first use: a local function used earlier in the file is nil there)
local function CreateSimpleSortArrow(wm, parent, namePrefix, direction)
    local arrow = wm:CreateControl(namePrefix, parent, CT_CONTROL)
    arrow:SetDimensions(8, 12)
    arrow:SetMouseEnabled(false)

    local parts = {}
    local function AddPart(w, h, point, relPoint, x, y)
        local tex = wm:CreateControl(namePrefix .. "P" .. (#parts + 1), arrow, CT_TEXTURE)
        tex:SetDimensions(w, h)
        tex:SetAnchor(point, arrow, relPoint, x, y)
        tex:SetDrawTier(DT_HIGH)
        tex:SetDrawLayer(DL_OVERLAY)
        tex:SetDrawLevel(93)
        tex:SetMouseEnabled(false)
        parts[#parts + 1] = tex
    end

    if direction == "up" then
        AddPart(2, 4, TOP, TOP, 0, 0)
        AddPart(4, 3, TOP, TOP, 0, 1)
        AddPart(6, 2, TOP, TOP, 0, 2)
        AddPart(8, 1, TOP, TOP, 0, 3)
        AddPart(2, 8, TOP, TOP, 0, 4)
    else
        AddPart(2, 9, TOP, TOP, 0, 0)
        AddPart(2, 4, BOTTOM, BOTTOM, 0, 0)
        AddPart(4, 3, BOTTOM, BOTTOM, 0, -1)
        AddPart(6, 2, BOTTOM, BOTTOM, 0, -2)
        AddPart(8, 1, BOTTOM, BOTTOM, 0, -3)
    end

    function arrow:SetArrowColor(r, g, b, a)
        for _, tex in ipairs(parts) do
            tex:SetColor(r, g, b, a)
        end
    end

    arrow:SetArrowColor(1.0, 0.97, 0.84, 0.92)
    return arrow
end

local function ApplyMatteGoldBadgeStyle(labelCtrl, arrowCtrl, text, hovering, closeCtrl)
    if not labelCtrl then return end
    -- with closeCtrl the "]" is its own label placed after the arrow: [Clear: Expire <arrow>]
    local closer = closeCtrl and "" or "]"
    if hovering then
        labelCtrl:SetColor(1.0, 0.94, 0.58, 1.0)
        labelCtrl:SetAlpha(1.0)
        labelCtrl:SetText("|cFFF078[" .. text .. closer .. "|r")
        if closeCtrl then
            closeCtrl:SetColor(1.0, 0.94, 0.58, 1.0)
            closeCtrl:SetAlpha(1.0)
            closeCtrl:SetText("|cFFF078]|r")
        end
        if arrowCtrl and arrowCtrl.SetArrowColor then
            arrowCtrl:SetArrowColor(1.0, 0.92, 0.45, 1.0)
        end
    else
        labelCtrl:SetColor(0.84, 0.72, 0.36, 1.0)
        labelCtrl:SetAlpha(0.92)
        labelCtrl:SetText("|cD6B85C[" .. text .. closer .. "|r")
        if closeCtrl then
            closeCtrl:SetColor(0.84, 0.72, 0.36, 1.0)
            closeCtrl:SetAlpha(0.92)
            closeCtrl:SetText("|cD6B85C]|r")
        end
        if arrowCtrl and arrowCtrl.SetArrowColor then
            arrowCtrl:SetArrowColor(0.84, 0.72, 0.36, 0.92)
        end
    end
end

-- width of one space in the badge font (used as the gap between the two badges)
local badgeSpaceWidth = nil
local function GetBadgeSpaceWidth(parent)
    if badgeSpaceWidth then return badgeSpaceWidth end
    local w = 5
    if parent then
        pcall(function()
            local m = WINDOW_MANAGER:CreateControl("ScryWatchFavSpaceMeasure", parent, CT_LABEL)
            m:SetFont("ZoFontWinH4")
            m:SetAlpha(0)
            m:SetMouseEnabled(false)
            m:SetText("a a")
            local w1 = m:GetTextWidth()
            m:SetText("aa")
            local w2 = m:GetTextWidth()
            if type(w1) == "number" and type(w2) == "number" and w1 > w2 then
                w = math.floor(w1 - w2 + 0.5)
            end
        end)
    end
    if w < 3 or w > 12 then w = 5 end
    badgeSpaceWidth = w
    return w
end

function SW:LayoutOptionsAndClearFilterRow()
    if not self.favOptionsBtn or not self.favOptionsLabel or not self.favClearFilterBtn or not self.favClearFilterLabel then
        return
    end

    local optTextW = self.favOptionsLabel.GetTextWidth and self.favOptionsLabel:GetTextWidth() or 54
    local optBtnW = math.max(44, math.ceil(optTextW) + 2)
    self.favOptionsBtn:SetWidth(optBtnW)

    local hasActiveZoneFilter = not not (self.zoneFilterMode and tostring(self.zoneFilterMode) ~= "")
    local hasActiveSort = (VALID_SORT_MODES[self.sortMode or ""] == true)
    local hasActivePin = (self.pinFilterMode == "pinned" or self.pinFilterMode == "unpinned")
    local spaceW = GetBadgeSpaceWidth(self.favPanel)
    local anchorTarget = self.favOptionsLabel

    -- badges follow each other: Options, [pinned], [zone], [sort]; one space between badges
    local function Chain(btn, width)
        btn:SetWidth(width)
        btn:ClearAnchors()
        local gap = (anchorTarget == self.favOptionsLabel) and 8 or spaceW
        btn:SetAnchor(LEFT, anchorTarget, RIGHT, gap, 0)
        anchorTarget = btn
    end

    if self.favClearPinBtn and self.favClearPinLabel then
        self.favClearPinBtn:SetHidden(not hasActivePin)
        if hasActivePin then
            local w = self.favClearPinLabel.GetTextWidth and self.favClearPinLabel:GetTextWidth() or 90
            Chain(self.favClearPinBtn, math.max(40, math.ceil(w)))
        else
            self.favClearPinBtn.hovering = false
        end
    end

    self.favClearFilterBtn:SetHidden(not hasActiveZoneFilter)
    if hasActiveZoneFilter then
        local clearTextW = self.favClearFilterLabel.GetTextWidth and self.favClearFilterLabel:GetTextWidth() or 92
        Chain(self.favClearFilterBtn, math.max(40, math.ceil(clearTextW)))
    else
        self.favClearFilterBtn.hovering = false
    end

    if self.favClearSortBtn and self.favClearSortLabel then
        self.favClearSortBtn:SetHidden(not hasActiveSort)
        if hasActiveSort then
            local labelTextW = self.favClearSortLabel.GetTextWidth and self.favClearSortLabel:GetTextWidth() or 92
            local arrowVisible = not not (self.favClearSortArrow and not self.favClearSortArrow:IsHidden())
            local closeW = (self.favClearSortCloseLabel and self.favClearSortCloseLabel.GetTextWidth and self.favClearSortCloseLabel:GetTextWidth()) or 6
            local sortBtnW
            if arrowVisible then
                -- text + 6px to the arrow + arrow (8px) + 2px + closing bracket
                sortBtnW = math.max(64, math.ceil(labelTextW) + 6 + 8 + 2 + math.ceil(closeW))
            else
                -- alphabetical: the closing bracket is part of the text
                sortBtnW = math.max(40, math.ceil(labelTextW))
            end
            Chain(self.favClearSortBtn, sortBtnW)
        else
            self.favClearSortBtn.hovering = false
        end
    end
end

function SW:UpdateClearFilterButtonVisual()
    if not self.favClearFilterBtn or not self.favClearFilterLabel then return end
    local hasActiveZoneFilter = not not (self.zoneFilterMode and tostring(self.zoneFilterMode) ~= "")
    local hasActiveSort = (VALID_SORT_MODES[self.sortMode or ""] == true)
    local pinMode = self.pinFilterMode
    local hasActivePin = (pinMode == "pinned" or pinMode == "unpinned")

    -- every badge starts with a small x sign ("x Zone", "x Pinned", "x Expire"): clicking it clears that filter
    local prefix = BADGE_PREFIX_COMPACT

    if self.favClearPinBtn and self.favClearPinLabel then
        if not hasActivePin then
            self.favClearPinBtn.hovering = false
            self.favClearPinBtn:SetHidden(true)
        else
            local pinName = (pinMode == "pinned") and "Pinned" or "Unpinned"
            ApplyMatteGoldBadgeStyle(self.favClearPinLabel, nil, prefix .. pinName, not not self.favClearPinBtn.hovering)
        end
    end

    if not hasActiveZoneFilter then
        self.favClearFilterBtn.hovering = false
        self.favClearFilterBtn:SetHidden(true)
    else
        ApplyMatteGoldBadgeStyle(self.favClearFilterLabel, nil, prefix .. "Zone", not not self.favClearFilterBtn.hovering)
    end

    if self.favClearSortBtn and self.favClearSortLabel then
        if not hasActiveSort then
            self.favClearSortBtn.hovering = false
            self.favClearSortBtn:SetHidden(true)
            if self.favClearSortArrows then
                for _, arrowCtrl in pairs(self.favClearSortArrows) do
                    arrowCtrl:SetHidden(true)
                end
            end
        else
            local sortHovering = not not self.favClearSortBtn.hovering
            if IsExpireSortMode(self.sortMode) then
                local arrowDir = (self.sortMode == "expire_asc") and "up" or "down"
                -- both arrows exist from the start; just show the one that matches the sort direction
                if self.favClearSortArrows then
                    for dir, arrowCtrl in pairs(self.favClearSortArrows) do
                        arrowCtrl:SetHidden(dir ~= arrowDir)
                    end
                    self.favClearSortArrow = self.favClearSortArrows[arrowDir]
                    self.favClearSortArrowDir = arrowDir
                    if self.favClearSortCloseLabel and self.favClearSortArrow then
                        self.favClearSortCloseLabel:ClearAnchors()
                        self.favClearSortCloseLabel:SetAnchor(LEFT, self.favClearSortArrow, RIGHT, 2, 0)
                    end
                end
                if self.favClearSortCloseLabel then
                    self.favClearSortCloseLabel:SetHidden(false)
                end
                ApplyMatteGoldBadgeStyle(self.favClearSortLabel, self.favClearSortArrow, prefix .. "Expire", sortHovering, self.favClearSortCloseLabel)
            else
                -- alphabetical modes: no arrow, "]" is part of the label text
                if self.favClearSortArrows then
                    for _, arrowCtrl in pairs(self.favClearSortArrows) do
                        arrowCtrl:SetHidden(true)
                    end
                end
                self.favClearSortArrow = nil
                if self.favClearSortCloseLabel then
                    self.favClearSortCloseLabel:SetHidden(true)
                end
                ApplyMatteGoldBadgeStyle(self.favClearSortLabel, nil, prefix .. (SORT_BADGE_NAME[self.sortMode] or "Sort"), sortHovering, nil)
            end
        end
    end

    self:LayoutOptionsAndClearFilterRow()
end

function SW:UpdatePopupBreadcrumbHighlights()
    local zonesPopupOpen = not not (self.favZonesPopup and not self.favZonesPopup:IsHidden())
    local sortPopupOpen = not not (self.favSortPopup and not self.favSortPopup:IsHidden())
    local activeCategoryId = self._activeZoneCategoryId
    local activePinMode = self.pinFilterMode or "all"
    local activeZoneMode = self.zoneFilterMode
    local activeSortMode = self.sortMode or "default"

    if self.favOptionsPopup and self.favOptionsPopup.rows then
        for _, row in ipairs(self.favOptionsPopup.rows) do
            if row and row.itemId and row.itemLabel and row.itemBg then
                local isZonesBranchActive = (row.itemId == "zones") and (zonesPopupOpen or (activeZoneMode ~= nil))
                local isSortBranchActive = (row.itemId == "sort_by") and (sortPopupOpen or (activeSortMode ~= "default"))
                local isPinFilterActive = (row.itemId == "pinned" and activePinMode == "pinned")
                    or (row.itemId == "unpinned" and activePinMode == "unpinned")
                local isHudActive = (row.itemId == "hud") and self:IsHudModeActive()

                if row.hovering or isZonesBranchActive or isSortBranchActive or isPinFilterActive or isHudActive then
                    row.itemBg:SetCenterColor(0.26, 0.24, 0.18, 0.85)
                    row.itemLabel:SetText("|cFFE566" .. row.baseTitle .. "|r")
                else
                    row.itemBg:SetCenterColor(0.18, 0.18, 0.22, 0.0)
                    row.itemLabel:SetText("|cFFF7D6" .. row.baseTitle .. "|r")
                end
            end
        end
    end

    if self.favZonesPopup and self.favZonesPopup.rows then
        for _, cRow in ipairs(self.favZonesPopup.rows) do
            if cRow and cRow.spec and cRow.rLabel and cRow.rBg then
                local suffix = cRow.spec.hasSubmenu and "  >" or ""
                local isParentOfSubmenu = cRow.spec.hasSubmenu and (activeCategoryId == cRow.spec.id)
                local isSelectedZone = IsZoneSpecActive(cRow.spec, activeZoneMode)
                if cRow.hovering or isParentOfSubmenu or isSelectedZone then
                    cRow.rBg:SetCenterColor(0.26, 0.24, 0.18, 0.85)
                    cRow.rLabel:SetText("|cFFE566" .. cRow.spec.label .. suffix .. "|r")
                else
                    cRow.rBg:SetCenterColor(0.26, 0.24, 0.18, 0.0)
                    cRow.rLabel:SetText("|cFFF7D6" .. cRow.spec.label .. suffix .. "|r")
                end
            end
        end
    end

    if self.favZoneSubPopup and self.favZoneSubPopup.zoneRows then
        local normFilter = NormalizeZoneCompareName(activeZoneMode)
        for _, zRow in ipairs(self.favZoneSubPopup.zoneRows) do
            if zRow and not zRow:IsHidden() and zRow.label and zRow.bg then
                local isSelectedSubZone = normFilter ~= "" and (NormalizeZoneCompareName(zRow.zoneName) == normFilter)
                if zRow.hovering or isSelectedSubZone then
                    zRow.bg:SetCenterColor(0.26, 0.24, 0.18, 0.85)
                    zRow.label:SetText("|cFFE566" .. tostring(zRow.zoneName or "") .. "|r")
                else
                    zRow.bg:SetCenterColor(0.26, 0.24, 0.18, 0.0)
                    zRow.label:SetText("|cFFF7D6" .. tostring(zRow.zoneName or "") .. "|r")
                end
            end
        end
    end

    if self.favSortPopup and self.favSortPopup.rows then
        for _, sRow in ipairs(self.favSortPopup.rows) do
            if sRow and sRow.spec and sRow.sLabel and sRow.sBg then
                local isSelectedSort = (sRow.spec.id == activeSortMode)
                if sRow.hovering or isSelectedSort then
                    sRow.sBg:SetCenterColor(0.26, 0.24, 0.18, 0.85)
                    sRow.sLabel:SetText("|cFFE566" .. sRow.spec.label .. "|r")
                    if sRow.arrowIcon and sRow.arrowIcon.SetArrowColor then
                        sRow.arrowIcon:SetArrowColor(1.0, 0.90, 0.40, 1.0)
                    end
                else
                    sRow.sBg:SetCenterColor(0.26, 0.24, 0.18, 0.0)
                    sRow.sLabel:SetText("|cFFF7D6" .. sRow.spec.label .. "|r")
                    if sRow.arrowIcon and sRow.arrowIcon.SetArrowColor then
                        sRow.arrowIcon:SetArrowColor(1.0, 0.97, 0.84, 0.92)
                    end
                end
            end
        end
    end
end

function SW:UpdateOptionsPopupVisuals()
    self:UpdateClearFilterButtonVisual()
    self:UpdatePopupBreadcrumbHighlights()
end

function SW:SetPinFilterMode(mode)
    local nextMode = (mode == "pinned" or mode == "unpinned") and mode or "all"
    if self.pinFilterMode == nextMode then
        nextMode = "all"
    end

    self.pinFilterMode = nextMode
    if self.sv then
        self.sv.pinFilterMode = self.pinFilterMode
    end

    self:UpdateOptionsPopupVisuals()
    self:RefreshFavoritesView()
end

function SW:ClearZoneFilterMode()
    if self.zoneFilterMode == nil then
        self:UpdateOptionsPopupVisuals()
        return
    end
    self.zoneFilterMode = nil
    if self.sv then
        self.sv.zoneFilterMode = nil
    end
    self:UpdateOptionsPopupVisuals()
    self:RefreshFavoritesView()
end

function SW:ClearSortMode()
    if (self.sortMode or "default") == "default" then
        self:UpdateOptionsPopupVisuals()
        return
    end
    self.sortMode = "default"
    if self.sv then
        self.sv.sortMode = "default"
    end
    self:UpdateOptionsPopupVisuals()
    self:RefreshFavoritesView()
end

function SW:SetZoneFilterMode(zoneValue)
    if not zoneValue or zoneValue == "" then
        if self.zoneFilterMode == nil then
            return false
        end
        self.zoneFilterMode = nil
    else
        local nextVal = tostring(zoneValue)
        if type(self.zoneFilterMode) == "string"
            and NormalizeZoneCompareName(self.zoneFilterMode) == NormalizeZoneCompareName(nextVal) then
            return false
        end
        self.zoneFilterMode = nextVal
    end

    if self.sv then
        self.sv.zoneFilterMode = self.zoneFilterMode
    end

    self:UpdateOptionsPopupVisuals()
    self:RefreshFavoritesView()
    return true
end

function SW:SetSortMode(mode)
    local nextMode = VALID_SORT_MODES[mode or ""] and mode or "default"
    if self.sortMode == nextMode then
        self:UpdateOptionsPopupVisuals()
        return false
    end

    self.sortMode = nextMode
    if self.sv then
        self.sv.sortMode = self.sortMode
    end

    self:UpdateOptionsPopupVisuals()
    self:RefreshFavoritesView()
    return true
end

function SW:HideAllSortMenus()
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_SortMenuHoverCheck")
    if self.favSortPopup then
        self.favSortPopup:SetHidden(true)
    end
    self:UpdatePopupBreadcrumbHighlights()
end

function SW:StartSortMenuHoverWatch()
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_SortMenuHoverCheck")
    EVENT_MANAGER:RegisterForUpdate(SW.name .. "_SortMenuHoverCheck", 80, function()
        if not self.favSortPopup or self.favSortPopup:IsHidden() then
            EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_SortMenuHoverCheck")
            self:UpdatePopupBreadcrumbHighlights()
            return
        end

        local mx, my = self:ReadMousePosition(nil)
        if type(mx) ~= "number" or type(my) ~= "number" then return end

        local sortRow = self.favOptionsSortRow
        local onSortRow = IsPointInsideControl(sortRow, mx, my)
        local onSortPopup = IsPointInsideControl(self.favSortPopup, mx, my)

        if not onSortRow and not onSortPopup then
            self:HideAllSortMenus()
        end
    end)
end

function SW:OpenSortMainPopup(sortRow)
    if not sortRow then return end

    local wm = WINDOW_MANAGER
    if not self.favSortPopup then
        local sRowH = 28
        local sPadY = 6
        local sW = 148
        local sH = (#SORT_MENU_STRUCTURE * sRowH) + (sPadY * 2)

        local sPopup = wm:CreateControl("ScryWatchFavSortPopup", GuiRoot, CT_TOPLEVELCONTROL)
        sPopup:SetDimensions(sW, sH)
        sPopup:SetDrawTier(DT_HIGH)
        sPopup:SetDrawLayer(DL_OVERLAY)
        sPopup:SetDrawLevel(90)
        sPopup:SetMouseEnabled(true)
        sPopup:SetHidden(true)

        local sBg = wm:CreateControl("ScryWatchFavSortPopupBg", sPopup, CT_BACKDROP)
        sBg:SetAnchorFill(sPopup)
        sBg:SetCenterColor(0.05, 0.05, 0.06, 1.0)
        sBg:SetEdgeColor(0.62, 0.54, 0.34, 1.0)
        sBg:SetEdgeTexture("", 1, 1, 1, 0)
        sBg:SetDrawTier(DT_HIGH)
        sBg:SetDrawLayer(DL_OVERLAY)
        sBg:SetDrawLevel(88)

        sPopup.rows = {}

        for idx, spec in ipairs(SORT_MENU_STRUCTURE) do
            local rBtn = wm:CreateControl("ScryWatchFavSortPopupRow" .. idx, sPopup, CT_CONTROL)
            rBtn:SetDimensions(sW - 12, sRowH)
            rBtn:SetAnchor(TOPLEFT, sPopup, TOPLEFT, 6, sPadY + ((idx - 1) * sRowH))
            rBtn:SetDrawTier(DT_HIGH)
            rBtn:SetDrawLayer(DL_OVERLAY)
            rBtn:SetDrawLevel(92)
            rBtn:SetMouseEnabled(true)
            rBtn.spec = spec

            local rBg = wm:CreateControl("ScryWatchFavSortPopupRowBg" .. idx, rBtn, CT_BACKDROP)
            rBg:SetAnchorFill(rBtn)
            rBg:SetCenterColor(0.26, 0.24, 0.18, 0.0)
            rBg:SetEdgeColor(0, 0, 0, 0)
            rBg:SetEdgeTexture("", 1, 1, 1, 0)
            rBg:SetDrawTier(DT_HIGH)
            rBg:SetDrawLayer(DL_OVERLAY)
            rBg:SetDrawLevel(91)
            rBtn.sBg = rBg

            local rLabel = wm:CreateControl("ScryWatchFavSortPopupRowLabel" .. idx, rBtn, CT_LABEL)
            rLabel:SetFont("ZoFontGameBold")
            rLabel:SetColor(1.0, 0.97, 0.84, 1.0)
            rLabel:SetAnchor(LEFT, rBtn, LEFT, 8, 0)
            rLabel:SetMaxLineCount(1)
            rLabel:SetDrawTier(DT_HIGH)
            rLabel:SetDrawLayer(DL_OVERLAY)
            rLabel:SetDrawLevel(93)
            rLabel:SetText("|cFFF7D6" .. spec.label .. "|r")
            rBtn.sLabel = rLabel

            if spec.arrowDir then
                local arrowIcon = CreateSimpleSortArrow(wm, rBtn, "ScryWatchFavSortPopupRowArrow" .. idx, spec.arrowDir)
                arrowIcon:SetAnchor(LEFT, rLabel, RIGHT, 7, 0)
                rBtn.arrowIcon = arrowIcon
            end

            rBtn:SetHandler("OnMouseEnter", function(c)
                c.hovering = true
                self:UpdatePopupBreadcrumbHighlights()
            end)

            rBtn:SetHandler("OnMouseExit", function(c)
                c.hovering = false
                self:UpdatePopupBreadcrumbHighlights()
            end)

            rBtn:SetHandler("OnMouseUp", function(_, button, upInside)
                if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
                    self:SetSortMode(spec.id)
                    self:HideAllSortMenus()
                    self:SetOptionsPopupOpen(false)
                end
            end)

            sPopup.rows[idx] = rBtn
        end

        self.favSortPopup = sPopup
    end

    self.favSortPopup:ClearAnchors()
    self.favSortPopup:SetAnchor(TOPLEFT, sortRow, TOPRIGHT, 6, -6)
    self.favSortPopup:SetHidden(false)
    self:UpdatePopupBreadcrumbHighlights()
    self:StartSortMenuHoverWatch()
end

function SW:HideAllZoneMenus()
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_ZoneMenuHoverCheck")
    if self.favZoneSubPopup then
        self.favZoneSubPopup:SetHidden(true)
    end
    if self.favZonesPopup then
        self.favZonesPopup:SetHidden(true)
    end
    self._activeZoneCategoryId = nil
    self:UpdatePopupBreadcrumbHighlights()
end

function SW:PositionSubMenuSafely(subPopup, categoryRow, subW, padY)
    if not subPopup or not categoryRow then return end
    subPopup:ClearAnchors()
    subPopup:SetAnchor(TOPLEFT, categoryRow, TOPRIGHT, 6, -padY)
end

function SW:OpenZoneSubMenu(categoryRow, categorySpec)
    if not self.favZoneSubPopup or not categoryRow or not categorySpec or not categorySpec.zones then
        return
    end

    local subPopup = self.favZoneSubPopup
    local zones = categorySpec.zones
    local rowH = 26
    local padY = 6
    local subW = 176
    local subH = (#zones * rowH) + (padY * 2)

    subPopup:SetDimensions(subW, subH)
    self:PositionSubMenuSafely(subPopup, categoryRow, subW, padY)

    subPopup.zoneRows = subPopup.zoneRows or {}
    local wm = WINDOW_MANAGER

    for idx, zName in ipairs(zones) do
        local zRow = subPopup.zoneRows[idx]
        if not zRow then
            zRow = wm:CreateControl("ScryWatchFavZoneSubRow" .. idx, subPopup, CT_CONTROL)
            zRow:SetDrawTier(DT_HIGH)
            zRow:SetDrawLayer(DL_OVERLAY)
            zRow:SetDrawLevel(96)
            zRow:SetMouseEnabled(true)

            zRow.bg = wm:CreateControl("ScryWatchFavZoneSubRowBg" .. idx, zRow, CT_BACKDROP)
            zRow.bg:SetAnchorFill(zRow)
            zRow.bg:SetCenterColor(0.26, 0.24, 0.18, 0.0)
            zRow.bg:SetEdgeColor(0, 0, 0, 0)
            zRow.bg:SetEdgeTexture("", 1, 1, 1, 0)
            zRow.bg:SetDrawTier(DT_HIGH)
            zRow.bg:SetDrawLayer(DL_OVERLAY)
            zRow.bg:SetDrawLevel(95)

            zRow.label = wm:CreateControl("ScryWatchFavZoneSubRowLabel" .. idx, zRow, CT_LABEL)
            zRow.label:SetFont("ZoFontGameBold")
            zRow.label:SetColor(1.0, 0.97, 0.84, 1.0)
            zRow.label:SetAnchor(LEFT, zRow, LEFT, 8, 0)
            zRow.label:SetMaxLineCount(1)
            zRow.label:SetDrawTier(DT_HIGH)
            zRow.label:SetDrawLayer(DL_OVERLAY)
            zRow.label:SetDrawLevel(97)

            zRow:SetHandler("OnMouseEnter", function(c)
                c.hovering = true
                self:UpdatePopupBreadcrumbHighlights()
            end)

            zRow:SetHandler("OnMouseExit", function(c)
                c.hovering = false
                self:UpdatePopupBreadcrumbHighlights()
            end)

            zRow:SetHandler("OnMouseUp", function(c, button, upInside)
                if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
                    local changed = self:SetZoneFilterMode(c.zoneName)
                    if changed then
                        self:HideAllZoneMenus()
                        self:SetOptionsPopupOpen(false)
                    else
                        self:UpdatePopupBreadcrumbHighlights()
                    end
                end
            end)

            subPopup.zoneRows[idx] = zRow
        end

        zRow.zoneName = zName
        zRow:SetDimensions(subW - 12, rowH)
        zRow:ClearAnchors()
        zRow:SetAnchor(TOPLEFT, subPopup, TOPLEFT, 6, padY + ((idx - 1) * rowH))
        zRow.label:SetText("|cFFF7D6" .. zName .. "|r")
        zRow:SetHidden(false)
    end

    for idx = #zones + 1, #subPopup.zoneRows do
        subPopup.zoneRows[idx]:SetHidden(true)
    end

    self._activeZoneCategoryId = categorySpec.id
    subPopup:SetHidden(false)
    self:UpdatePopupBreadcrumbHighlights()
end

function SW:StartZoneMenuHoverWatch()
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_ZoneMenuHoverCheck")
    EVENT_MANAGER:RegisterForUpdate(SW.name .. "_ZoneMenuHoverCheck", 80, function()
        if not self.favZonesPopup or self.favZonesPopup:IsHidden() then
            EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_ZoneMenuHoverCheck")
            self._activeZoneCategoryId = nil
            self:UpdatePopupBreadcrumbHighlights()
            return
        end

        local mx, my = self:ReadMousePosition(nil)
        if type(mx) ~= "number" or type(my) ~= "number" then return end

        local zonesRow = self.favOptionsZonesRow
        local onZonesRow = IsPointInsideControl(zonesRow, mx, my)
        local onZonesPopup = IsPointInsideControl(self.favZonesPopup, mx, my)
        local onSubPopup = IsPointInsideControl(self.favZoneSubPopup, mx, my)

        if not onZonesRow and not onZonesPopup and not onSubPopup then
            self:HideAllZoneMenus()
            return
        end

        if onZonesPopup and not onSubPopup then
            local hoveredCat = nil
            for _, cRow in ipairs(self.favZonesPopup.rows or {}) do
                if cRow and not cRow:IsHidden() and IsPointInsideControl(cRow, mx, my) then
                    hoveredCat = cRow
                    break
                end
            end

            if hoveredCat and hoveredCat.spec and hoveredCat.spec.hasSubmenu then
                if self._activeZoneCategoryId ~= hoveredCat.spec.id then
                    self:OpenZoneSubMenu(hoveredCat, hoveredCat.spec)
                end
            elseif hoveredCat and (not hoveredCat.spec or not hoveredCat.spec.hasSubmenu) then
                if self.favZoneSubPopup and not self.favZoneSubPopup:IsHidden() then
                    self.favZoneSubPopup:SetHidden(true)
                    self._activeZoneCategoryId = nil
                    self:UpdatePopupBreadcrumbHighlights()
                end
            end
        end
    end)
end

function SW:OpenZonesMainPopup(zonesRow)
    if not zonesRow then return end

    local wm = WINDOW_MANAGER
    if not self.favZonesPopup then
        local zRowH = 28
        local zPadY = 6
        local zW = 196
        local zH = (#ZONE_MENU_STRUCTURE * zRowH) + (zPadY * 2)

        local zPopup = wm:CreateControl("ScryWatchFavZonesPopup", GuiRoot, CT_TOPLEVELCONTROL)
        zPopup:SetDimensions(zW, zH)
        zPopup:SetDrawTier(DT_HIGH)
        zPopup:SetDrawLayer(DL_OVERLAY)
        zPopup:SetDrawLevel(90)
        zPopup:SetMouseEnabled(true)
        zPopup:SetHidden(true)

        local zBg = wm:CreateControl("ScryWatchFavZonesPopupBg", zPopup, CT_BACKDROP)
        zBg:SetAnchorFill(zPopup)
        zBg:SetCenterColor(0.05, 0.05, 0.06, 1.0)
        zBg:SetEdgeColor(0.62, 0.54, 0.34, 1.0)
        zBg:SetEdgeTexture("", 1, 1, 1, 0)
        zBg:SetDrawTier(DT_HIGH)
        zBg:SetDrawLayer(DL_OVERLAY)
        zBg:SetDrawLevel(88)

        zPopup.rows = {}

        for idx, spec in ipairs(ZONE_MENU_STRUCTURE) do
            local rBtn = wm:CreateControl("ScryWatchFavZonesPopupRow" .. idx, zPopup, CT_CONTROL)
            rBtn:SetDimensions(zW - 12, zRowH)
            rBtn:SetAnchor(TOPLEFT, zPopup, TOPLEFT, 6, zPadY + ((idx - 1) * zRowH))
            rBtn:SetDrawTier(DT_HIGH)
            rBtn:SetDrawLayer(DL_OVERLAY)
            rBtn:SetDrawLevel(92)
            rBtn:SetMouseEnabled(true)
            rBtn.spec = spec

            local rBg = wm:CreateControl("ScryWatchFavZonesPopupRowBg" .. idx, rBtn, CT_BACKDROP)
            rBg:SetAnchorFill(rBtn)
            rBg:SetCenterColor(0.26, 0.24, 0.18, 0.0)
            rBg:SetEdgeColor(0, 0, 0, 0)
            rBg:SetEdgeTexture("", 1, 1, 1, 0)
            rBg:SetDrawTier(DT_HIGH)
            rBg:SetDrawLayer(DL_OVERLAY)
            rBg:SetDrawLevel(91)
            rBtn.rBg = rBg

            local rLabel = wm:CreateControl("ScryWatchFavZonesPopupRowLabel" .. idx, rBtn, CT_LABEL)
            rLabel:SetFont("ZoFontGameBold")
            rLabel:SetColor(1.0, 0.97, 0.84, 1.0)
            rLabel:SetAnchor(LEFT, rBtn, LEFT, 8, 0)
            rLabel:SetAnchor(RIGHT, rBtn, RIGHT, -6, 0)
            rLabel:SetMaxLineCount(1)
            rLabel:SetDrawTier(DT_HIGH)
            rLabel:SetDrawLayer(DL_OVERLAY)
            rLabel:SetDrawLevel(93)
            rLabel:SetText("|cFFF7D6" .. spec.label .. (spec.hasSubmenu and "  >" or "") .. "|r")
            rBtn.rLabel = rLabel

            rBtn:SetHandler("OnMouseEnter", function(c)
                c.hovering = true
                if spec.hasSubmenu then
                    self:OpenZoneSubMenu(c, spec)
                elseif self.favZoneSubPopup then
                    self.favZoneSubPopup:SetHidden(true)
                    self._activeZoneCategoryId = nil
                end
                self:UpdatePopupBreadcrumbHighlights()
            end)

            rBtn:SetHandler("OnMouseExit", function(c)
                c.hovering = false
                self:UpdatePopupBreadcrumbHighlights()
            end)

            rBtn:SetHandler("OnMouseUp", function(_, button, upInside)
                if button == MOUSE_BUTTON_INDEX_LEFT and upInside and not spec.hasSubmenu then
                    local changed = self:SetZoneFilterMode(spec.id)
                    if changed then
                        self:HideAllZoneMenus()
                        self:SetOptionsPopupOpen(false)
                    else
                        self:UpdatePopupBreadcrumbHighlights()
                    end
                end
            end)

            zPopup.rows[idx] = rBtn
        end

        local subPopup = wm:CreateControl("ScryWatchFavZoneSubPopup", GuiRoot, CT_TOPLEVELCONTROL)
        subPopup:SetDimensions(176, 120)
        subPopup:SetDrawTier(DT_HIGH)
        subPopup:SetDrawLayer(DL_OVERLAY)
        subPopup:SetDrawLevel(94)
        subPopup:SetMouseEnabled(true)
        subPopup:SetHidden(true)

        local subBg = wm:CreateControl("ScryWatchFavZoneSubPopupBg", subPopup, CT_BACKDROP)
        subBg:SetAnchorFill(subPopup)
        subBg:SetCenterColor(0.05, 0.05, 0.06, 1.0)
        subBg:SetEdgeColor(0.62, 0.54, 0.34, 1.0)
        subBg:SetEdgeTexture("", 1, 1, 1, 0)
        subBg:SetDrawTier(DT_HIGH)
        subBg:SetDrawLayer(DL_OVERLAY)
        subBg:SetDrawLevel(93)

        self.favZonesPopup = zPopup
        self.favZoneSubPopup = subPopup
    end

    self.favZonesPopup:ClearAnchors()
    self.favZonesPopup:SetAnchor(TOPLEFT, zonesRow, TOPRIGHT, 6, -6)
    self.favZonesPopup:SetHidden(false)
    self:UpdatePopupBreadcrumbHighlights()
    self:StartZoneMenuHoverWatch()
end

function SW:StopOptionsPopupOutsideClickWatch()
    EVENT_MANAGER:UnregisterForEvent(SW.name .. "_OptPopupGlobalDown", EVENT_GLOBAL_MOUSE_DOWN)
    EVENT_MANAGER:UnregisterForEvent(SW.name .. "_OptPopupGlobalUp", EVENT_GLOBAL_MOUSE_UP)
end

function SW:StartOptionsPopupOutsideClickWatch()
    self:StopOptionsPopupOutsideClickWatch()

    local function HandleGlobalClick(_, button)
        if button ~= MOUSE_BUTTON_INDEX_LEFT and button ~= MOUSE_BUTTON_INDEX_RIGHT then
            return
        end
        if not self.favOptionsPopup or self.favOptionsPopup:IsHidden() then
            self:StopOptionsPopupOutsideClickWatch()
            return
        end
        if self._justToggledOptionsPopup then
            return
        end

        local mx, my = self:ReadMousePosition(nil)
        if type(mx) ~= "number" or type(my) ~= "number" then
            return
        end

        local insidePopup = IsPointInsideControl(self.favOptionsPopup, mx, my)
        local insideOptBtn = IsPointInsideControl(self.favOptionsBtn, mx, my)
        local insideZonesPopup = IsPointInsideControl(self.favZonesPopup, mx, my)
        local insideSubPopup = IsPointInsideControl(self.favZoneSubPopup, mx, my)
        local insideSortPopup = IsPointInsideControl(self.favSortPopup, mx, my)

        if not insidePopup and not insideOptBtn and not insideZonesPopup and not insideSubPopup and not insideSortPopup then
            self:SetOptionsPopupOpen(false)
        end
    end

    if type(EVENT_GLOBAL_MOUSE_DOWN) == "number" then
        EVENT_MANAGER:RegisterForEvent(SW.name .. "_OptPopupGlobalDown", EVENT_GLOBAL_MOUSE_DOWN, HandleGlobalClick)
    end
    if type(EVENT_GLOBAL_MOUSE_UP) == "number" then
        EVENT_MANAGER:RegisterForEvent(SW.name .. "_OptPopupGlobalUp", EVENT_GLOBAL_MOUSE_UP, HandleGlobalClick)
    end
end

function SW:SetOptionsPopupOpen(open)
    if not self.favOptionsPopup then return end
    local isOpen = not not open
    self.favOptionsPopup:SetHidden(not isOpen)
    if not isOpen then
        self:HideInfoTooltip()
    end

    if isOpen then
        self:UpdateOptionsPopupVisuals()
        self._justToggledOptionsPopup = true
        zo_callLater(function()
            self._justToggledOptionsPopup = false
        end, 40)
        self:StartOptionsPopupOutsideClickWatch()
    else
        self._justToggledOptionsPopup = false
        self:HideAllZoneMenus()
        self:HideAllSortMenus()
        self:StopOptionsPopupOutsideClickWatch()
    end

    if self.favOptionsLabel then
        if isOpen then
            self.favOptionsLabel:SetColor(1.0, 0.90, 0.45, 1.0)
            self.favOptionsLabel:SetText("|cFFE566Options|r")
        else
            self.favOptionsLabel:SetColor(1.0, 1.0, 1.0, 1.0)
            self.favOptionsLabel:SetText("|cFFFFFFOptions|r")
        end
    end
    self:LayoutOptionsAndClearFilterRow()
end

function SW:CreateFavoritesOptionsControls(panel, header)
    if self.favOptionsBtn or not panel or not header then return end

    local wm = WINDOW_MANAGER

    local optBtn = wm:CreateControl("ScryWatchFavOptionsBtn", panel, CT_CONTROL)
    optBtn:SetDimensions(64, 22)
    optBtn:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 2)
    optBtn:SetDrawTier(DT_HIGH)
    optBtn:SetDrawLayer(DL_OVERLAY)
    optBtn:SetDrawLevel(25)
    optBtn:SetMouseEnabled(true)

    local optLabel = wm:CreateControl("ScryWatchFavOptionsLabel", optBtn, CT_LABEL)
    optLabel:SetFont("ZoFontWinH4")
    optLabel:SetColor(1.0, 1.0, 1.0, 1.0)
    optLabel:SetAnchor(LEFT, optBtn, LEFT, 0, 0)
    optLabel:SetMaxLineCount(1)
    optLabel:SetDrawTier(DT_HIGH)
    optLabel:SetDrawLayer(DL_OVERLAY)
    optLabel:SetDrawLevel(26)
    optLabel:SetText("|cFFFFFFOptions|r")

    local clearBtn = wm:CreateControl("ScryWatchFavClearFilterBtn", panel, CT_CONTROL)
    clearBtn:SetDimensions(96, 22)
    clearBtn:SetAnchor(LEFT, optLabel, RIGHT, 7, 0)
    clearBtn:SetDrawTier(DT_HIGH)
    clearBtn:SetDrawLayer(DL_OVERLAY)
    clearBtn:SetDrawLevel(25)
    clearBtn:SetMouseEnabled(true)
    clearBtn:SetHidden(true)

    local clearLabel = wm:CreateControl("ScryWatchFavClearFilterLabel", clearBtn, CT_LABEL)
    clearLabel:SetFont("ZoFontWinH4")
    clearLabel:SetColor(1.0, 1.0, 1.0, 1.0)
    clearLabel:SetAnchor(LEFT, clearBtn, LEFT, 0, 0)
    clearLabel:SetMaxLineCount(1)
    clearLabel:SetDrawTier(DT_HIGH)
    clearLabel:SetDrawLayer(DL_OVERLAY)
    clearLabel:SetDrawLevel(26)
    clearLabel:SetText("|cFFFFFF[Clear: Zone]|r")

    clearBtn:SetHandler("OnMouseEnter", function(c)
        c.hovering = true
        self:UpdateClearFilterButtonVisual()
    end)

    clearBtn:SetHandler("OnMouseExit", function(c)
        c.hovering = false
        self:UpdateClearFilterButtonVisual()
    end)

    clearBtn:SetHandler("OnMouseUp", function(c, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
            c.hovering = false
            self:ClearZoneFilterMode()
        end
    end)

    local clearPinBtn = wm:CreateControl("ScryWatchFavClearPinBtn", panel, CT_CONTROL)
    clearPinBtn:SetDimensions(100, 22)
    clearPinBtn:SetAnchor(LEFT, optLabel, RIGHT, 8, 0)
    clearPinBtn:SetDrawTier(DT_HIGH)
    clearPinBtn:SetDrawLayer(DL_OVERLAY)
    clearPinBtn:SetDrawLevel(25)
    clearPinBtn:SetMouseEnabled(true)
    clearPinBtn:SetHidden(true)

    local clearPinLabel = wm:CreateControl("ScryWatchFavClearPinLabel", clearPinBtn, CT_LABEL)
    clearPinLabel:SetFont("ZoFontWinH4")
    clearPinLabel:SetColor(0.84, 0.72, 0.36, 1.0)
    clearPinLabel:SetAnchor(LEFT, clearPinBtn, LEFT, 0, 0)
    clearPinLabel:SetMaxLineCount(1)
    clearPinLabel:SetDrawTier(DT_HIGH)
    clearPinLabel:SetDrawLayer(DL_OVERLAY)
    clearPinLabel:SetDrawLevel(26)
    clearPinLabel:SetText("|cD6B85C[Clear: Pinned]|r")

    clearPinBtn:SetHandler("OnMouseEnter", function(c)
        c.hovering = true
        self:UpdateClearFilterButtonVisual()
    end)
    clearPinBtn:SetHandler("OnMouseExit", function(c)
        c.hovering = false
        self:UpdateClearFilterButtonVisual()
    end)
    clearPinBtn:SetHandler("OnMouseUp", function(c, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
            c.hovering = false
            -- choosing the active pin filter again switches it off
            self:SetPinFilterMode(self.pinFilterMode)
        end
    end)

    local clearSortBtn = wm:CreateControl("ScryWatchFavClearSortBtn", panel, CT_CONTROL)
    clearSortBtn:SetDimensions(116, 22)
    clearSortBtn:SetAnchor(LEFT, clearBtn, RIGHT, 8, 0)
    clearSortBtn:SetDrawTier(DT_HIGH)
    clearSortBtn:SetDrawLayer(DL_OVERLAY)
    clearSortBtn:SetDrawLevel(25)
    clearSortBtn:SetMouseEnabled(true)
    clearSortBtn:SetHidden(true)

    local clearSortLabel = wm:CreateControl("ScryWatchFavClearSortLabel", clearSortBtn, CT_LABEL)
    clearSortLabel:SetFont("ZoFontWinH4")
    clearSortLabel:SetColor(0.84, 0.72, 0.36, 1.0)
    clearSortLabel:SetAnchor(LEFT, clearSortBtn, LEFT, 0, 0)
    clearSortLabel:SetMaxLineCount(1)
    clearSortLabel:SetDrawTier(DT_HIGH)
    clearSortLabel:SetDrawLayer(DL_OVERLAY)
    clearSortLabel:SetDrawLevel(26)
    clearSortLabel:SetText("|cD6B85C[Clear: Expire|r")

    local clearSortArrowUp = CreateSimpleSortArrow(wm, clearSortBtn, "ScryWatchFavClearSortArrow_up", "up")
    clearSortArrowUp:SetAnchor(LEFT, clearSortLabel, RIGHT, 6, 0)
    clearSortArrowUp:SetHidden(true)

    local clearSortArrowDown = CreateSimpleSortArrow(wm, clearSortBtn, "ScryWatchFavClearSortArrow_down", "down")
    clearSortArrowDown:SetAnchor(LEFT, clearSortLabel, RIGHT, 6, 0)
    clearSortArrowDown:SetHidden(true)

    -- closing bracket, placed after the arrow so the arrow sits inside:  [Clear: Expire ^]
    local clearSortClose = wm:CreateControl("ScryWatchFavClearSortCloseLabel", clearSortBtn, CT_LABEL)
    clearSortClose:SetFont("ZoFontWinH4")
    clearSortClose:SetColor(0.84, 0.72, 0.36, 1.0)
    clearSortClose:SetAnchor(LEFT, clearSortArrowUp, RIGHT, 2, 0)
    clearSortClose:SetMaxLineCount(1)
    clearSortClose:SetDrawTier(DT_HIGH)
    clearSortClose:SetDrawLayer(DL_OVERLAY)
    clearSortClose:SetDrawLevel(26)
    clearSortClose:SetText("|cD6B85C]|r")

    clearSortBtn:SetHandler("OnMouseEnter", function(c)
        c.hovering = true
        self:UpdateClearFilterButtonVisual()
    end)

    clearSortBtn:SetHandler("OnMouseExit", function(c)
        c.hovering = false
        self:UpdateClearFilterButtonVisual()
    end)

    clearSortBtn:SetHandler("OnMouseUp", function(c, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
            c.hovering = false
            self:ClearSortMode()
        end
    end)

    local popupW = 148
    local rowH = 26
    local padY = 6
    local popupH = (#OPTIONS_POPUP_ITEMS * rowH) + (padY * 2)

    local popup = wm:CreateControl("ScryWatchFavOptionsPopup", panel, CT_CONTROL)
    popup:SetDimensions(popupW, popupH)
    popup:SetAnchor(TOPLEFT, optBtn, BOTTOMLEFT, 0, 8)
    popup:SetDrawTier(DT_HIGH)
    popup:SetDrawLayer(DL_OVERLAY)
    popup:SetDrawLevel(80)
    popup:SetMouseEnabled(true)
    popup:SetHidden(true)

    local popupBg = wm:CreateControl("ScryWatchFavOptionsPopupBg", popup, CT_BACKDROP)
    popupBg:SetAnchorFill(popup)
    popupBg:SetCenterColor(0.05, 0.05, 0.06, 1.0)
    popupBg:SetEdgeColor(0.62, 0.54, 0.34, 1.0)
    popupBg:SetEdgeTexture("", 1, 1, 1, 0)
    popupBg:SetDrawTier(DT_HIGH)
    popupBg:SetDrawLayer(DL_OVERLAY)
    popupBg:SetDrawLevel(78)

    popup.rows = {}

    for idx, itemSpec in ipairs(OPTIONS_POPUP_ITEMS) do
        local itemId = itemSpec.id
        local itemTitle = itemSpec.label

        local itemBtn = wm:CreateControl("ScryWatchFavOptionsPopupRow" .. idx, popup, CT_CONTROL)
        itemBtn:SetDimensions(popupW - 12, rowH)
        itemBtn:SetAnchor(TOPLEFT, popup, TOPLEFT, 6, padY + ((idx - 1) * rowH))
        itemBtn:SetDrawTier(DT_HIGH)
        itemBtn:SetDrawLayer(DL_OVERLAY)
        itemBtn:SetDrawLevel(82)
        itemBtn:SetMouseEnabled(true)
        itemBtn.itemId = itemId
        itemBtn.baseTitle = itemTitle

        local itemBg = wm:CreateControl("ScryWatchFavOptionsPopupRowBg" .. idx, itemBtn, CT_BACKDROP)
        itemBg:SetAnchorFill(itemBtn)
        itemBg:SetCenterColor(0.18, 0.18, 0.22, 0.0)
        itemBg:SetEdgeColor(0, 0, 0, 0)
        itemBg:SetEdgeTexture("", 1, 1, 1, 0)
        itemBg:SetDrawTier(DT_HIGH)
        itemBg:SetDrawLayer(DL_OVERLAY)
        itemBg:SetDrawLevel(81)
        itemBtn.itemBg = itemBg

        local itemLabel = wm:CreateControl("ScryWatchFavOptionsPopupRowLabel" .. idx, itemBtn, CT_LABEL)
        itemLabel:SetFont("ZoFontGameBold")
        itemLabel:SetColor(1.0, 0.97, 0.84, 1.0)
        itemLabel:SetAnchor(LEFT, itemBtn, LEFT, 8, 0)
        itemLabel:SetMaxLineCount(1)
        itemLabel:SetDrawTier(DT_HIGH)
        itemLabel:SetDrawLayer(DL_OVERLAY)
        itemLabel:SetDrawLevel(83)
        itemLabel:SetText("|cFFF7D6" .. itemTitle .. "|r")
        itemBtn.itemLabel = itemLabel

        itemBtn:SetHandler("OnMouseEnter", function(c)
            c.hovering = true
            self:UpdatePopupBreadcrumbHighlights()
            if itemId == "hud" then
                self:ShowInfoTooltip(c, "Shows your favorite leads as a movable list on screen, following the current filters and sort.", "right")
            end
        end)

        itemBtn:SetHandler("OnMouseExit", function(c)
            c.hovering = false
            self:UpdatePopupBreadcrumbHighlights()
            if itemId == "hud" then
                self:HideInfoTooltip()
            end
        end)

        itemBtn:SetHandler("OnMouseUp", function(_, button, upInside)
            if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
                if itemId == "reminder" then
                    self:EnterReminderEditMode()
                elseif itemId == "hud" then
                    self:SetHudModeActive(true, true)
                elseif itemId == "set_notification" then
                    self:EnterSetNotificationEditMode()
                elseif itemId == "pinned" then
                    self:SetPinFilterMode("pinned")
                    self:SetOptionsPopupOpen(false)
                elseif itemId == "unpinned" then
                    self:SetPinFilterMode("unpinned")
                    self:SetOptionsPopupOpen(false)
                elseif itemId == "zones" then
                    if self.zoneFilterMode ~= nil then
                        self:ClearZoneFilterMode()
                        self:SetOptionsPopupOpen(false)
                    else
                        self:HideAllSortMenus()
                        self:OpenZonesMainPopup(itemBtn)
                    end
                elseif itemId == "sort_by" then
                    if (self.sortMode or "default") ~= "default" then
                        self:SetSortMode("default")
                        self:SetOptionsPopupOpen(false)
                    else
                        self:HideAllZoneMenus()
                        self:OpenSortMainPopup(itemBtn)
                    end
                else
                    self:SetOptionsPopupOpen(false)
                end
            end
        end)

        if itemId == "zones" then
            self.favOptionsZonesRow = itemBtn
            itemBtn:SetHandler("OnMouseEnter", function(c)
                c.hovering = true
                self:HideAllSortMenus()
                self:OpenZonesMainPopup(c)
                self:UpdatePopupBreadcrumbHighlights()
            end)
        elseif itemId == "sort_by" then
            self.favOptionsSortRow = itemBtn
            itemBtn:SetHandler("OnMouseEnter", function(c)
                c.hovering = true
                self:HideAllZoneMenus()
                self:OpenSortMainPopup(c)
                self:UpdatePopupBreadcrumbHighlights()
            end)
        else
            itemBtn:SetHandler("OnMouseEnter", function(c)
                c.hovering = true
                self:HideAllZoneMenus()
                self:HideAllSortMenus()
                self:UpdatePopupBreadcrumbHighlights()
            end)
        end

        popup.rows[idx] = itemBtn
    end

    optBtn:SetHandler("OnMouseEnter", function()
        optLabel:SetColor(1.0, 0.92, 0.52, 1.0)
        optLabel:SetText("|cFFE566Options|r")
        self:LayoutOptionsAndClearFilterRow()
    end)

    optBtn:SetHandler("OnMouseExit", function()
        local isOpen = popup and not popup:IsHidden()
        if isOpen then
            optLabel:SetColor(1.0, 0.90, 0.45, 1.0)
            optLabel:SetText("|cFFE566Options|r")
        else
            optLabel:SetColor(1.0, 1.0, 1.0, 1.0)
            optLabel:SetText("|cFFFFFFOptions|r")
        end
        self:LayoutOptionsAndClearFilterRow()
    end)

    optBtn:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
            local currentlyOpen = popup and not popup:IsHidden()
            self:SetOptionsPopupOpen(not currentlyOpen)
        end
    end)

    self.favOptionsBtn = optBtn
    self.favOptionsLabel = optLabel
    self.favClearFilterBtn = clearBtn
    self.favClearFilterLabel = clearLabel
    self.favClearPinBtn = clearPinBtn
    self.favClearPinLabel = clearPinLabel
    self.favClearSortBtn = clearSortBtn
    self.favClearSortLabel = clearSortLabel
    self.favClearSortArrows = { up = clearSortArrowUp, down = clearSortArrowDown }
    self.favClearSortArrow = clearSortArrowUp
    self.favClearSortArrowDir = "up"
    self.favClearSortCloseLabel = clearSortClose
    self.favOptionsPopup = popup
    self:UpdateOptionsPopupVisuals()
end

function SW:UpdateSearchClearButton(rawText)
    if not self.favSearchClearBtn or not self.favSearchClearLabel then return end
    local text = rawText
    if text == nil then
        text = (self.favSearchEdit and self.favSearchEdit:GetText()) or self.searchText or ""
    end
    local hasAnyInput = tostring(text) ~= ""
    self.favSearchClearBtn:SetHidden(not hasAnyInput)
    if not hasAnyInput then
        self.favSearchClearBtn.hovering = false
        self.favSearchClearLabel:SetColor(0.75, 0.73, 0.68, 0.92)
    elseif self.favSearchClearBtn.hovering then
        self.favSearchClearLabel:SetColor(1.0, 0.88, 0.35, 1.0)
    else
        self.favSearchClearLabel:SetColor(0.92, 0.90, 0.84, 0.95)
    end
end

function SW:UpdateSearchPlaceholder()
    if not self.favSearchPlaceholder or not self.favSearchEdit then return end
    local text = self.favSearchEdit:GetText() or ""
    local focused = type(self.favSearchEdit.HasFocus) == "function" and self.favSearchEdit:HasFocus()
    self.favSearchPlaceholder:SetHidden(text ~= "" or not not focused)
    self:UpdateSearchClearButton(text)
end

-- border turns gold while the box has the keyboard, so it is obvious it is active
function SW:UpdateSearchBoxVisual(focused)
    if not self.favSearchBg then return end
    if focused == nil then
        focused = self.favSearchEdit and type(self.favSearchEdit.HasFocus) == "function" and self.favSearchEdit:HasFocus()
    end
    local edge, fill = SEARCH_EDGE_COLOR, SEARCH_BG_COLOR
    if focused then
        edge = SEARCH_EDGE_FOCUS_COLOR
    elseif self._searchHover then
        edge, fill = SEARCH_EDGE_HOVER_COLOR, SEARCH_BG_HOVER_COLOR
    end
    self.favSearchBg:SetEdgeColor(edge[1], edge[2], edge[3], edge[4])
    self.favSearchBg:SetCenterColor(fill[1], fill[2], fill[3], fill[4])
end

function SW:BlurSearchBox()
    local edit = self.favSearchEdit
    if edit and type(edit.HasFocus) == "function" and edit:HasFocus() then
        edit:LoseFocus()
    end
end

function SW:SyncSearchInputState()
    if not self.favSearchEdit then return end
    local savedText = tostring(self.searchText or "")
    local currentBoxText = tostring(self.favSearchEdit:GetText() or "")
    if savedText ~= "" and currentBoxText == "" then
        self.favSearchEdit:SetText(savedText)
    end
    local raw = tostring(self.favSearchEdit:GetText() or "")
    local trimmed = (string.gsub(raw, "^%s*(.-)%s*$", "%1"))
    self.searchText = trimmed
    self.searchQuery = LowerText(trimmed)
    self:UpdateSearchPlaceholder()
end

function SW:RestoreSearchFocus()
    local edit = self.favSearchEdit
    if not edit then return end
    edit:TakeFocus()
    if type(edit.SetCursorPosition) == "function" then
        local text = edit:GetText() or ""
        local len = (type(zo_strlen) == "function") and zo_strlen(text) or string.len(text)
        edit:SetCursorPosition(len)
    end
end

function SW:ClearSearch()
    self.searchText = ""
    self.searchQuery = ""
    if self.favSearchEdit then
        self.favSearchEdit:SetText("")
    end
    self:UpdateSearchPlaceholder()
    self:RefreshFavoritesView()
    self:RestoreSearchFocus() -- keep typing after pressing the X
end

-- Called on every keystroke: the favorites list is rebuilt instantly.
function SW:OnSearchTextChanged(rawText)
    local text = tostring(rawText or "")
    local trimmed = (string.gsub(text, "^%s*(.-)%s*$", "%1"))
    local query = LowerText(trimmed)
    self:UpdateSearchPlaceholder()
    if query == (self.searchQuery or "") and trimmed == (self.searchText or "") then
        return
    end
    SearchDebug("text changed: '" .. trimmed .. "'")
    self.searchText = trimmed
    self.searchQuery = query

    local edit = self.favSearchEdit
    local hadFocus = edit and type(edit.HasFocus) == "function" and edit:HasFocus()

    -- While typing only the list is rebuilt. Re-anchoring panels or toggling other
    -- controls on every key press could pull the keyboard focus out of the box.
    self._searchTyping = true
    local ok, err = pcall(self.RefreshFavoritesView, self)
    self._searchTyping = false

    if hadFocus and edit and not edit:HasFocus() then
        SearchDebug("focus was lost during the refresh, restoring it")
        self:RestoreSearchFocus()
    end
    if not ok then error(err, 0) end
end

-- Anchored to the "Options" button, so it always follows the favorites panel and
-- stays on the same line. The anchors never change, so they are set only once
-- (re-anchoring on every refresh could pull the keyboard focus out of the box).
function SW:PositionSearchBox()
    if not self.favSearchBg or not self.favOptionsBtn then return end
    if self._searchBoxAnchored then return end

    self.favSearchBg:ClearAnchors()
    self.favSearchBg:SetDimensions(SEARCH_WIDTH, SEARCH_HEIGHT)
    self.favSearchBg:SetAnchor(RIGHT, self.favOptionsBtn, LEFT, FAV_ROW_WIDTH - SEARCH_RIGHT_INSET_PX, 0)
    self._searchBoxAnchored = true
end

function SW:CreateFavoritesSearchBox(panel)
    if self.favSearchBg or not panel or not self.favOptionsBtn then return end

    local wm = WINDOW_MANAGER

    -- plain backdrop keeps padding/alignment predictable inside the right pane
    local bg = wm:CreateControl("ScryWatchFavSearchBg", panel, CT_BACKDROP)
    bg:SetCenterColor(SEARCH_BG_COLOR[1], SEARCH_BG_COLOR[2], SEARCH_BG_COLOR[3], SEARCH_BG_COLOR[4])
    bg:SetEdgeColor(SEARCH_EDGE_COLOR[1], SEARCH_EDGE_COLOR[2], SEARCH_EDGE_COLOR[3], SEARCH_EDGE_COLOR[4])
    bg:SetEdgeTexture("", 1, 1, 1, 0)
    bg:SetDimensions(SEARCH_WIDTH, SEARCH_HEIGHT)
    bg:SetDrawTier(DT_HIGH)
    bg:SetDrawLayer(DL_OVERLAY)
    bg:SetDrawLevel(24)
    bg:SetMouseEnabled(true)

    -- the game's own edit-box template gives reliable click-to-focus, caret and
    -- selection; a plain edit box is only the fallback
    local edit = nil
    pcall(function()
        edit = wm:CreateControlFromVirtual("ScryWatchFavSearchEdit", bg, "ZO_DefaultEdit")
    end)
    if not edit then
        edit = wm:CreateControl("ScryWatchFavSearchEditPlain", bg, CT_EDITBOX)
    end
    edit:SetFont("ZoFontGame")
    edit:SetColor(SEARCH_TEXT_COLOR[1], SEARCH_TEXT_COLOR[2], SEARCH_TEXT_COLOR[3], SEARCH_TEXT_COLOR[4])
    edit:ClearAnchors()
    edit:SetAnchor(TOPLEFT, bg, TOPLEFT, 8, 2)
    edit:SetAnchor(BOTTOMRIGHT, bg, BOTTOMRIGHT, -24, -2)
    edit:SetMaxInputChars(SEARCH_MAX_CHARS)
    edit:SetMouseEnabled(true)
    if type(edit.SetEditEnabled) == "function" then
        edit:SetEditEnabled(true)
    end
    edit:SetDrawTier(DT_HIGH)
    edit:SetDrawLayer(DL_OVERLAY)
    edit:SetDrawLevel(26)

    local placeholder = wm:CreateControl("ScryWatchFavSearchPlaceholder", bg, CT_LABEL)
    placeholder:SetFont("ZoFontGame")
    placeholder:SetColor(SEARCH_PLACEHOLDER_COLOR[1], SEARCH_PLACEHOLDER_COLOR[2], SEARCH_PLACEHOLDER_COLOR[3], SEARCH_PLACEHOLDER_COLOR[4])
    placeholder:SetText("Search")
    placeholder:SetAnchor(LEFT, bg, LEFT, 10, 0)
    placeholder:SetMouseEnabled(false)
    placeholder:SetDrawTier(DT_HIGH)
    placeholder:SetDrawLayer(DL_OVERLAY)
    placeholder:SetDrawLevel(27)

    local clearBtn = wm:CreateControl("ScryWatchFavSearchClearBtn", bg, CT_CONTROL)
    clearBtn:SetDimensions(18, 18)
    clearBtn:SetAnchor(RIGHT, bg, RIGHT, -4, 0)
    clearBtn:SetDrawTier(DT_HIGH)
    clearBtn:SetDrawLayer(DL_OVERLAY)
    clearBtn:SetDrawLevel(28)
    clearBtn:SetMouseEnabled(true)
    clearBtn:SetHidden(true)

    local clearLabel = wm:CreateControl("ScryWatchFavSearchClearLabel", clearBtn, CT_LABEL)
    clearLabel:SetFont("ZoFontGameBold")
    clearLabel:SetColor(0.92, 0.90, 0.84, 0.95)
    clearLabel:SetAnchor(CENTER, clearBtn, CENTER, 0, 0)
    clearLabel:SetMaxLineCount(1)
    clearLabel:SetDrawTier(DT_HIGH)
    clearLabel:SetDrawLayer(DL_OVERLAY)
    clearLabel:SetDrawLevel(29)
    clearLabel:SetText("X")

    clearBtn:SetHandler("OnMouseEnter", function(c)
        c.hovering = true
        self:UpdateSearchClearButton()
    end)
    clearBtn:SetHandler("OnMouseExit", function(c)
        c.hovering = false
        self:UpdateSearchClearButton()
    end)
    clearBtn:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            self:ClearSearch()
        end
    end)

    edit:SetHandler("OnTextChanged", SafeHandler("SearchTextChanged", function(ctrl)
        self:OnSearchTextChanged(ctrl:GetText())
    end))
    edit:SetHandler("OnFocusGained", SafeHandler("SearchFocusGained", function()
        SearchDebug("focus gained")
        placeholder:SetHidden(true)
        self:UpdateSearchBoxVisual(true)
        self:UpdateSearchClearButton()
    end))
    edit:SetHandler("OnFocusLost", SafeHandler("SearchFocusLost", function(ctrl)
        SearchDebug("focus lost")
        self:UpdateSearchBoxVisual(false)
        placeholder:SetHidden((ctrl:GetText() or "") ~= "")
        self:UpdateSearchClearButton(ctrl:GetText())
    end))
    edit:SetHandler("OnEffectivelyHidden", function(ctrl)
        if type(ctrl.HasFocus) == "function" and ctrl:HasFocus() then
            ctrl:LoseFocus()
        end
    end)
    edit:SetHandler("OnEnter", function(ctrl) ctrl:LoseFocus() end)
    edit:SetHandler("OnEscape", function(ctrl) ctrl:LoseFocus() end)
    -- hover: the border lights up so it is clear the box can be clicked
    local function OnSearchHover(entering)
        if entering then
            self._searchHover = true
        else
            self._searchHover = (type(MouseIsOver) == "function" and MouseIsOver(bg)) and true or false
        end
        self:UpdateSearchBoxVisual()
    end
    bg:SetHandler("OnMouseEnter", function() OnSearchHover(true) end)
    bg:SetHandler("OnMouseExit", function() OnSearchHover(false) end)
    edit:SetHandler("OnMouseEnter", function() OnSearchHover(true) end)
    edit:SetHandler("OnMouseExit", function() OnSearchHover(false) end)

    bg:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            edit:TakeFocus()
        end
    end)
    bg:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside and type(edit.HasFocus) == "function" and not edit:HasFocus() then
            edit:TakeFocus()
        end
    end)

    -- a click anywhere else takes the keyboard focus away from the search box
    EVENT_MANAGER:RegisterForEvent(SW.name .. "_SearchBlur", EVENT_GLOBAL_MOUSE_DOWN, SafeHandler("SearchBlur", function()
        local e = self.favSearchEdit
        if e and e:HasFocus() then
            local mx, my = GetUIMousePosition()
            if not IsPointInsideControl(self.favSearchBg, mx, my) then
                e:LoseFocus()
            end
        end
    end))

    self.favSearchBg = bg
    self.favSearchEdit = edit
    self.favSearchPlaceholder = placeholder
    self.favSearchClearBtn = clearBtn
    self.favSearchClearLabel = clearLabel
    self:LayoutRightBackground()
    self:PositionSearchBox()
    self:UpdateSearchBoxVisual(false)
    self:SyncSearchInputState()
end

function SW:PositionFavoritesPanel(root)
    if not self.favPanel or not root then return end
    self.favPanel:ClearAnchors()

    local zoneLabel = FindCurrentZoneHeaderLabel(root)
    if zoneLabel then
        self.favPanel:SetAnchor(TOPLEFT, zoneLabel, TOPLEFT, 0, 0)
    else
        self.favPanel:SetAnchor(TOPLEFT, root, TOPLEFT, 380, 36)
    end
    self.favPanel:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, -24, -64)
    self:LayoutRightBackground()
    self:PositionSearchBox()
end

function SW:CreateFavoritesPanel(parent)
    if self.favPanel or not parent then return end

    local wm = WINDOW_MANAGER

    local rightBg = wm:CreateControl("ScryWatchCodexRightBg", parent, CT_TEXTURE)
    rightBg:SetColor(0.025, 0.025, 0.030, 0.70)
    rightBg:SetDrawTier(DT_LOW)
    rightBg:SetDrawLayer(DL_BACKGROUND)
    rightBg:SetDrawLevel(0)
    rightBg:SetMouseEnabled(false)
    rightBg:SetHidden(false)

    local panel = wm:CreateControl("ScryWatchFavoritesPanel", parent, CT_CONTROL)
    panel:SetDrawTier(DT_HIGH)
    panel:SetDrawLayer(DL_CONTROLS)
    panel:SetMouseEnabled(true)
    panel:SetHidden(true)

    local header = wm:CreateControl("ScryWatchFavHeader", panel, CT_LABEL)
    header:SetFont("ZoFontWinH2")
    header:SetColor(1.0, 1.0, 1.0, 1.0)
    header:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, 0)
    header:SetText("|cD6B85CSCRYWATCH:|r FAVORITES")

    self.rightBg = rightBg
    self:LayoutRightBackground()
    self:CreateFavoritesOptionsControls(panel, header)
    self:CreateFavoritesSearchBox(panel)

    local emptyLabel = wm:CreateControl("ScryWatchFavEmpty", panel, CT_LABEL)
    emptyLabel:SetFont("ZoFontGameBold")
    emptyLabel:SetColor(0.82, 0.80, 0.75, 1.0)
    emptyLabel:SetAnchor(TOPLEFT, self.favOptionsBtn or header, BOTTOMLEFT, 0, 14)
    emptyLabel:SetText("No favorite antiquities yet. Right-click an antiquity to add it.")

    local scrollContainer = wm:CreateControlFromVirtual("ScryWatchFavScrollContainer", panel, "ZO_ScrollContainer")
    scrollContainer:SetAnchor(TOPLEFT, self.favOptionsBtn or header, BOTTOMLEFT, 0, 10)
    scrollContainer:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, 0, 0)

    local scrollChild = scrollContainer:GetNamedChild("ScrollChild")
    if scrollChild then
        scrollChild:SetWidth(580)
    end

    self.favPanel = panel
    self.favHeader = header
    self.favEmptyLabel = emptyLabel
    self.favScrollContainer = scrollContainer
    self.favScrollChild = scrollChild or panel
    self.favRows = {}
    self:PositionFavoritesPanel(parent)
    self:LayoutRightBackground()
end

function SW:ShowAntiquityContextMenu(antiquityId, antiquityName, isSet, pieceData)
    if not antiquityId then return end
    if MENU_DEBUG and type(d) == "function" then
        d(string.format("[ScryWatch menu] id=%s isSet=%s piece=%s zone=%s", tostring(antiquityId), tostring(isSet),
            tostring(pieceData and pieceData.id), tostring(pieceData and pieceData.id and self:ResolveAntiquityMapZoneId(pieceData.id, antiquityId))))
    end

    ClearMenu()
    local key = isSet and ("set:" .. tostring(antiquityId)) or tostring(antiquityId)
    local isFav = not not (self.sv and self.sv.favorites and self.sv.favorites[key])
    local favActionText = isFav and "Remove from ScryWatch" or "Add Favorites"

    AddMenuItem(favActionText, function()
        if not self.sv then return end
        self.sv.favorites = self.sv.favorites or {}
        self.sv.favoriteOrder = self.sv.favoriteOrder or {}
        self.sv.pinnedFavorites = self.sv.pinnedFavorites or {}

        if isFav then
            if self.favoritesOnly then
                self.pendingRemovals[key] = true
                self:RefreshFavoritesView()
            else
                self:RemoveFavoriteKeyImmediately(key)
            end
        else
            self.pendingRemovals[key] = nil
            self.sv.favorites[key] = {
                id = antiquityId,
                isSet = not not isSet,
                name = antiquityName or ("Antiquity #" .. key),
            }
            local exists = false
            for _, k in ipairs(self.sv.favoriteOrder) do
                if tostring(k) == key then
                    exists = true
                    break
                end
            end
            if not exists then
                table.insert(self.sv.favoriteOrder, key)
            end
            if self.favoritesOnly then
                self:RefreshFavoritesView()
            end
            self:QueueHudRefresh()
        end
    end)

    if isFav and not self.pendingRemovals[key] then
        local isPinned = self:IsFavoritePinned(key)
        local pinActionText = isPinned and "Unpin" or "Pin"
        AddMenuItem(pinActionText, function()
            if not self.sv then return end
            self:SetFavoritePinned(key, not isPinned)
            if self.favoritesOnly then
                self:RefreshFavoritesView()
            end
        end)
    end

    -- (a piece of a set is NOT a set. "x and false or y" always gives y in Lua, which made every
    -- piece look like a set and hid "Show on Map")
    local isPieceTarget = (pieceData and type(pieceData.id) == "number") and true or false
    local targetId = isPieceTarget and pieceData.id or antiquityId
    local targetIsSet = (not isPieceTarget) and (not not isSet)

    if type(targetId) == "number" then
        AddMenuItem("Link in Chat", function()
            self:LinkAntiquityInChat(targetId, targetIsSet)
        end)
    end

    if not targetIsSet and type(targetId) == "number" then
        -- a piece of a set always gets the entry (the set itself has no map spot of its own)
        local isPiece = (pieceData and type(pieceData.id) == "number") and true or false
        local setHint = isPiece and antiquityId or nil
        local zoneId = self:ResolveAntiquityMapZoneId(targetId, setHint)
        if isPiece or zoneId > 0 then
            AddMenuItem("Show on Map", function()
                self:ShowAntiquityOnMap(targetId, false, setHint)
            end)
        end
    end

    AddMenuItem("Cancel", function()
        ClearMenu()
    end)

    ShowMenu()
end

function SW:CloseFavoritesFromCategoryClick()
    if not self.favoritesOnly then return end
    if self._restoringFavoritesOnOpen then return end
    self.dragState = nil
    self:StopDragTracking()
    self:SetOptionsPopupOpen(false)
    self.favoritesOnly = false
    if self.sv then
        self.sv.favoritesOnly = false
    end
    self:UpdateFavoriteIconVisual()
    self:RefreshFavoritesView()
    zo_callLater(function()
        if not self.favoritesOnly then
            self:RefreshFavoritesView()
            self:SyncEmptyListLabelsVisibility(FindCodexRoot())
        end
    end, 60)
end

local function IsLeftCategoryOrZoneControl(ctrl, root)
    if not ctrl or ctrl == root or ctrl == SW.favIconBtn or ctrl == SW.favIconTex or ctrl == SW.favPanel or ctrl == SW.rightBg then
        return false
    end
    if ctrl == SW.entryList then
        return false
    end

    local left = ctrl:GetLeft()
    local screenW = GuiRoot and GuiRoot:GetDimensions() or 1920
    local leftBoundary = math.floor(screenW * 0.45)

    local cname = type(ctrl.GetName) == "function" and string.lower(tostring(ctrl:GetName() or "")) or ""
    if string.find(cname, "category") or string.find(cname, "tree") or string.find(cname, "navigation") then
        return true
    end

    if type(left) == "number" and left >= 0 and left < leftBoundary then
        local hasText = type(ctrl.GetText) == "function" and tostring(ctrl:GetText() or "") ~= ""
        local isMouseEnabled = type(ctrl.IsMouseEnabled) == "function" and ctrl:IsMouseEnabled()
        if hasText or isMouseEnabled then
            return true
        end
    end

    return false
end

function SW:HookJournalCategoryFunctions()
    if self._journalCategoryHooked then return end
    local journal = _G["ZO_AntiquityJournal_Keyboard"]
    if type(journal) == "table" then
        if type(journal.ShowCategory) == "function" then
            local origShowCategory = journal.ShowCategory
            journal.ShowCategory = function(jSelf, ...)
                local res = origShowCategory(jSelf, ...)
                if SW._suppressCodexHooks then return res end
                if SW._restoringFavoritesOnOpen then
                    if SW.favoritesOnly then
                        SW:RefreshFavoritesView()
                    end
                    return res
                end
                if SW.favoritesOnly then
                    SW:CloseFavoritesFromCategoryClick()
                else
                    SW:UpdateCurrentZoneHeaderVisibility(FindCodexRoot(), false)
                end
                return res
            end
        end
        if type(journal.OnCategorySelected) == "function" then
            local origOnCatSel = journal.OnCategorySelected
            journal.OnCategorySelected = function(jSelf, ...)
                local res = origOnCatSel(jSelf, ...)
                if SW._suppressCodexHooks then return res end
                if SW._restoringFavoritesOnOpen then
                    if SW.favoritesOnly then
                        SW:RefreshFavoritesView()
                    end
                    return res
                end
                if SW.favoritesOnly then
                    SW:CloseFavoritesFromCategoryClick()
                else
                    SW:UpdateCurrentZoneHeaderVisibility(FindCodexRoot(), false)
                end
                return res
            end
        end
        self._journalCategoryHooked = true
    end
end

function SW:HookLeftCategoryControls(root)
    if not root or not root.GetNumChildren then return end
    self:HookJournalCategoryFunctions()

    local function TriggerCloseIfActive()
        if self._suppressCodexHooks or self._restoringFavoritesOnOpen then return end
        if self.favoritesOnly then
            self:CloseFavoritesFromCategoryClick()
        else
            self:UpdateCurrentZoneHeaderVisibility(root, false)
        end
    end

    local function AttachCategoryHandler(ctrl)
        if not ctrl or ctrl._scryWatchCategoryHooked then return end
        if not IsLeftCategoryOrZoneControl(ctrl, root) then return end

        local hookedAny = false

        if type(ctrl.GetHandler) == "function" and type(ctrl.SetHandler) == "function" then
            local prevDown = ctrl:GetHandler("OnMouseDown")
            ctrl:SetHandler("OnMouseDown", function(c, button, ...)
                if button == MOUSE_BUTTON_INDEX_LEFT then
                    TriggerCloseIfActive()
                end
                if type(prevDown) == "function" then
                    return prevDown(c, button, ...)
                end
            end)

            local prevUp = ctrl:GetHandler("OnMouseUp")
            ctrl:SetHandler("OnMouseUp", function(c, button, upInside, ...)
                if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
                    TriggerCloseIfActive()
                end
                if type(prevUp) == "function" then
                    return prevUp(c, button, upInside, ...)
                end
            end)
            hookedAny = true
        end

        if type(ctrl.GetScript) == "function" and type(ctrl.SetScript) == "function" then
            local prevClicked = ctrl:GetScript("OnClicked")
            if type(prevClicked) == "function" then
                ctrl:SetScript("OnClicked", function(c, ...)
                    local res = prevClicked(c, ...)
                    TriggerCloseIfActive()
                    return res
                end)
                hookedAny = true
            end
        end

        if hookedAny then
            ctrl._scryWatchCategoryHooked = true
        end
    end

    local function ScanLeftTree(ctrl)
        if not ctrl or not ctrl.GetNumChildren then return end
        local n = ctrl:GetNumChildren()
        for i = 1, n do
            local child = ctrl:GetChild(i)
            if child then
                AttachCategoryHandler(child)
                ScanLeftTree(child)
            end
        end
    end

    ScanLeftTree(root)
end

function SW:HookListControls(root)
    if not root then return end

    if not self.entryList then
        self.entryList = FindAntiquityEntryList(root)
    end

    local function AttachRowHandler(ctrl)
        if not ctrl then return end
        if ctrl._scryWatchRightClickHooked then return end
        local aid = ExtractAntiquityInfoFromControl(ctrl)
        if not aid then return end

        if type(ctrl.GetHandler) == "function" and type(ctrl.SetHandler) == "function" then
            local prevHandler = ctrl:GetHandler("OnMouseUp")
            ctrl:SetHandler("OnMouseUp", function(c, button, upInside, ...)
                if button == MOUSE_BUTTON_INDEX_RIGHT and upInside then
                    local curId, curName, curIsSet = ExtractAntiquityInfoFromControl(c)
                    if curId then
                        self:ShowAntiquityContextMenu(curId, curName, curIsSet)
                        return
                    end
                end
                if type(prevHandler) == "function" then
                    return prevHandler(c, button, upInside, ...)
                end
            end)
            ctrl._scryWatchRightClickHooked = true
        end
    end

    local function ScanChildren(ctrl)
        if not ctrl or not ctrl.GetNumChildren then return end
        local n = ctrl:GetNumChildren()
        for i = 1, n do
            local child = ctrl:GetChild(i)
            if child then
                local cname = type(child.GetName) == "function" and tostring(child:GetName() or "") or ""
                if cname ~= "ScryWatchFavoritesPanel" and cname ~= "ScryWatchCodexRightBg" then
                    AttachRowHandler(child)
                    ScanChildren(child)
                end
            end
        end
    end

    ScanChildren(root)
    self:HookLeftCategoryControls(root)

    if self.entryList and type(self.entryList.activeControls) == "table" then
        for _, activeCtrl in pairs(self.entryList.activeControls) do
            AttachRowHandler(activeCtrl)
        end
    end
end

function SW:EnsureRowPieceSlots(row, rowIdx, count)
    row.pieceSlots = row.pieceSlots or {}
    local wm = WINDOW_MANAGER

    for pIdx = #row.pieceSlots + 1, count do
        local slot = wm:CreateControl("ScryWatchFavRow" .. rowIdx .. "Piece" .. pIdx, row, CT_BACKDROP)
        slot:SetDimensions(PIECE_SIZE, PIECE_SIZE)
        slot:SetDrawTier(DT_HIGH)
        slot:SetDrawLayer(DL_CONTROLS)
        slot:SetDrawLevel(20)
        slot:SetCenterColor(0.05, 0.05, 0.06, 0.90)
        slot:SetEdgeColor(0.35, 0.33, 0.28, 0.85)
        slot:SetEdgeTexture("", 1, 1, 1, 0)
        slot:SetMouseEnabled(true)

        slot.icon = wm:CreateControl("ScryWatchFavRow" .. rowIdx .. "PieceIcon" .. pIdx, slot, CT_TEXTURE)
        slot.icon:SetDimensions(PIECE_SIZE - 6, PIECE_SIZE - 6)
        slot.icon:SetAnchor(CENTER, slot, CENTER, 0, 0)
        slot.icon:SetDrawTier(DT_HIGH)
        slot.icon:SetDrawLayer(DL_CONTROLS)
        slot.icon:SetDrawLevel(21)
        slot.icon:SetMouseEnabled(false)

        slot:SetHandler("OnMouseEnter", function(c)
            if self.dragState and self.dragState.active then return end
            c.hovering = true
            c:SetEdgeColor(0.32, 0.90, 0.96, 1.0)
            c:SetCenterColor(0.16, 0.28, 0.32, 0.96)
            if c.icon then
                c.icon:SetAlpha(1.0)
            end
            if c.pieceData then
                self:ShowPieceTooltip(c, c.pieceData)
            end
        end)

        slot:SetHandler("OnMouseExit", function(c)
            c.hovering = false
            c:SetEdgeColor(c.baseEdgeR or 0.35, c.baseEdgeG or 0.33, c.baseEdgeB or 0.28, 0.85)
            c:SetCenterColor(c.baseCenterR or 0.05, c.baseCenterG or 0.05, c.baseCenterB or 0.06, 0.90)
            if c.icon and type(c.baseIconAlpha) == "number" then
                c.icon:SetAlpha(c.baseIconAlpha)
            end
            self:HideAntiquityTooltip()
        end)

        slot:SetHandler("OnMouseDown", function(c, button)
            if button == MOUSE_BUTTON_INDEX_LEFT and row.antiquityId then
                self:BeginFavoriteDrag(row)
            end
        end)

        slot:SetHandler("OnMouseUp", function(c, button, upInside)
            if button == MOUSE_BUTTON_INDEX_LEFT then
                local handledDrag = self:FinishDragNow()
                if not handledDrag and upInside and c.pieceData and (c.pieceData.hasLead or (c.pieceData.foundCount or 0) > 0) then
                    self:ScrySelectedAntiquity(c.pieceData.id, false)
                end
            elseif button == MOUSE_BUTTON_INDEX_RIGHT and upInside and row.antiquityId then
                row._suppressRightClickUntil = (type(GetFrameTimeMilliseconds) == "function" and GetFrameTimeMilliseconds() or 0) + 120
                self:ShowAntiquityContextMenu(row.antiquityId, row.antiquityName, row.isSet, c.pieceData)
            end
        end)

        row.pieceSlots[pIdx] = slot
    end
end

function SW:LayoutSetPiecesOnRow(row, rowIdx, pieces)
    if not row.pieceSlots then return end

    for _, slot in ipairs(row.pieceSlots) do
        slot:SetHidden(true)
    end

    if not pieces or #pieces == 0 then return end

    self:EnsureRowPieceSlots(row, rowIdx, #pieces)

    for idx, piece in ipairs(pieces) do
        local slot = row.pieceSlots[idx]
        local col = (idx - 1) % PIECES_PER_ROW
        local gridRow = math.floor((idx - 1) / PIECES_PER_ROW)
        local x = col * (PIECE_SIZE + PIECE_GAP)
        local yOffsetFromLine2 = 8 + gridRow * (PIECE_SIZE + PIECE_GAP)

        slot.pieceData = piece
        slot:ClearAnchors()
        slot:SetAnchor(TOPLEFT, row.line2, BOTTOMLEFT, x, yOffsetFromLine2)

        local isFound = (piece.foundCount or 0) > 0
        local hasActiveLead = not not piece.hasLead

        if isFound then
            slot.icon:SetTexture(piece.icon or PIECE_UNKNOWN_TEX)
            slot.icon:SetColor(1.0, 1.0, 1.0, 1.0)
            slot.icon:SetDesaturation(0)
            slot.baseIconAlpha = 1.0
            slot.baseCenterR, slot.baseCenterG, slot.baseCenterB = 0.08, 0.09, 0.11
            slot:SetCenterColor(0.08, 0.09, 0.11, 0.95)
            slot.baseEdgeR, slot.baseEdgeG, slot.baseEdgeB = 0.72, 0.62, 0.34
            slot:SetEdgeColor(0.72, 0.62, 0.34, 0.95)
        elseif hasActiveLead then
            slot.icon:SetTexture(piece.icon or PIECE_UNKNOWN_TEX)
            slot.icon:SetColor(1.0, 0.94, 0.68, 0.92)
            slot.icon:SetDesaturation(0.35)
            slot.baseIconAlpha = 0.92
            slot.baseCenterR, slot.baseCenterG, slot.baseCenterB = 0.14, 0.12, 0.05
            slot:SetCenterColor(0.14, 0.12, 0.05, 0.92)
            slot.baseEdgeR, slot.baseEdgeG, slot.baseEdgeB = 0.95, 0.78, 0.25
            slot:SetEdgeColor(0.95, 0.78, 0.25, 0.95)
        else
            slot.icon:SetTexture(piece.icon or PIECE_UNKNOWN_TEX)
            slot.icon:SetColor(0.45, 0.45, 0.48, 0.55)
            slot.icon:SetDesaturation(1)
            slot.baseIconAlpha = 0.55
            slot.baseCenterR, slot.baseCenterG, slot.baseCenterB = 0.04, 0.04, 0.05
            slot:SetCenterColor(0.04, 0.04, 0.05, 0.85)
            slot.baseEdgeR, slot.baseEdgeG, slot.baseEdgeB = 0.28, 0.28, 0.30
            slot:SetEdgeColor(0.28, 0.28, 0.30, 0.80)
        end

        slot:SetHidden(false)
    end
end

local function IsMouseOverAnyPieceSlot(row)
    if not row or not row.pieceSlots or type(GetUIMousePosition) ~= "function" then
        return false
    end
    local mx, my = GetUIMousePosition()
    if type(mx) ~= "number" or type(my) ~= "number" then
        return false
    end
    for _, slot in ipairs(row.pieceSlots) do
        if slot and not slot:IsHidden() and slot.hovering then
            return true
        end
    end
    return false
end

function SW:EnsureRowRemoveConfirmBox(row, rowIdx)
    if row.removeConfirmBox then return row.removeConfirmBox end
    local wm = WINDOW_MANAGER

    local box = wm:CreateControl("ScryWatchFavRow" .. rowIdx .. "RemoveBox", row, CT_BACKDROP)
    box:SetDimensions(210, REMOVE_CONFIRM_HEIGHT)
    box:SetCenterColor(0.10, 0.06, 0.06, 0.92)
    box:SetEdgeColor(0.76, 0.38, 0.38, 0.95)
    box:SetEdgeTexture("", 1, 1, 1, 0)
    box:SetDrawTier(DT_HIGH)
    box:SetDrawLayer(DL_OVERLAY)
    box:SetDrawLevel(32)
    box:SetMouseEnabled(true)
    box:SetHidden(true)

    local prompt = wm:CreateControl("ScryWatchFavRow" .. rowIdx .. "RemovePrompt", box, CT_LABEL)
    prompt:SetFont("ZoFontGameBold")
    prompt:SetColor(0.95, 0.88, 0.72, 1.0)
    prompt:SetAnchor(TOPLEFT, box, TOPLEFT, 10, 6)
    prompt:SetDrawTier(DT_HIGH)
    prompt:SetDrawLayer(DL_OVERLAY)
    prompt:SetDrawLevel(33)
    prompt:SetText("Are you sure?")

    local undoBtn = wm:CreateControl("ScryWatchFavRow" .. rowIdx .. "UndoBtn", box, CT_CONTROL)
    undoBtn:SetDimensions(62, 22)
    undoBtn:SetAnchor(BOTTOMLEFT, box, BOTTOMLEFT, 10, -6)
    undoBtn:SetDrawTier(DT_HIGH)
    undoBtn:SetDrawLayer(DL_OVERLAY)
    undoBtn:SetDrawLevel(34)
    undoBtn:SetMouseEnabled(true)

    local undoLabel = wm:CreateControl("ScryWatchFavRow" .. rowIdx .. "UndoLabel", undoBtn, CT_LABEL)
    undoLabel:SetFont("ZoFontGameBold")
    undoLabel:SetAnchor(LEFT, undoBtn, LEFT, 0, 0)
    undoLabel:SetDrawTier(DT_HIGH)
    undoLabel:SetDrawLayer(DL_OVERLAY)
    undoLabel:SetDrawLevel(35)
    undoLabel:SetText("|c6BC478[Undo]|r")

    undoBtn:SetHandler("OnMouseEnter", function()
        undoLabel:SetText("|cE0FFE6[Undo]|r")
        undoLabel:SetAlpha(1.0)
    end)
    undoBtn:SetHandler("OnMouseExit", function()
        undoLabel:SetText("|c6BC478[Undo]|r")
        undoLabel:SetAlpha(0.92)
    end)
    undoBtn:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside and row.favKey then
            self.pendingRemovals[row.favKey] = nil
            self:RefreshFavoritesView()
        end
    end)

    local removeBtn = wm:CreateControl("ScryWatchFavRow" .. rowIdx .. "ConfirmRemoveBtn", box, CT_CONTROL)
    removeBtn:SetDimensions(78, 22)
    removeBtn:SetAnchor(LEFT, undoBtn, RIGHT, 8, 0)
    removeBtn:SetDrawTier(DT_HIGH)
    removeBtn:SetDrawLayer(DL_OVERLAY)
    removeBtn:SetDrawLevel(34)
    removeBtn:SetMouseEnabled(true)

    local removeLabel = wm:CreateControl("ScryWatchFavRow" .. rowIdx .. "ConfirmRemoveLabel", removeBtn, CT_LABEL)
    removeLabel:SetFont("ZoFontGameBold")
    removeLabel:SetAnchor(LEFT, removeBtn, LEFT, 0, 0)
    removeLabel:SetDrawTier(DT_HIGH)
    removeLabel:SetDrawLayer(DL_OVERLAY)
    removeLabel:SetDrawLevel(35)
    removeLabel:SetText("|cD46A6A[Remove]|r")

    removeBtn:SetHandler("OnMouseEnter", function()
        removeLabel:SetText("|cFFD0D0[Remove]|r")
        removeLabel:SetAlpha(1.0)
    end)
    removeBtn:SetHandler("OnMouseExit", function()
        removeLabel:SetText("|cD46A6A[Remove]|r")
        removeLabel:SetAlpha(0.92)
    end)
    removeBtn:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside and row.favKey then
            self:RemoveFavoriteKeyImmediately(row.favKey)
            self:RefreshFavoritesView()
        end
    end)

    box.prompt = prompt
    box.undoBtn = undoBtn
    box.removeBtn = removeBtn
    row.removeConfirmBox = box
    return box
end

local function GetEffectiveExpireSeconds(detail, sortMode)
    if not detail then return nil end
    if detail.isSet then
        local bestSec = nil
        for _, p in ipairs(detail.pieces or {}) do
            if p.hasLead and type(p.leadRemainingSec) == "number" and p.leadRemainingSec > 0 then
                if sortMode == "expire_desc" then
                    if not bestSec or p.leadRemainingSec > bestSec then
                        bestSec = p.leadRemainingSec
                    end
                else
                    if not bestSec or p.leadRemainingSec < bestSec then
                        bestSec = p.leadRemainingSec
                    end
                end
            end
        end
        return bestSec
    end
    if detail.hasLead and type(detail.leadRemainingSec) == "number" and detail.leadRemainingSec > 0 then
        return detail.leadRemainingSec
    end
    return nil
end

function SW:RefreshFavoritesView()
    self:RefreshFavoritesViewCore()
    self:SyncHudWithFavoritesView()
end

function SW:RefreshFavoritesViewCore()
    self:UpdateFavoriteIconVisual()
    self:UpdateClearFilterButtonVisual()

    if self.reminderEditMode then
        if self.favPanel then
            self.favPanel:SetHidden(true)
        end
        self:BlurSearchBox()
        self:SetRightBackgroundVisible(false)
        return
    end

    local root = FindCodexRoot()
    local codexOpen = root and not root:IsHidden()

    local typing = self._searchTyping == true

    if not typing then
        self:SetRightBackgroundVisible(codexOpen)
    end

    if not self.favPanel then return end

    if not typing then
        self:PositionFavoritesPanel(root)
        self:SyncSearchInputState()
    end

    if not self.favoritesOnly then
        self:SetOptionsPopupOpen(false)
        self:BlurSearchBox()
        self.favPanel:SetHidden(true)
        self:HideAntiquityTooltip()
        self:UpdateCurrentZoneHeaderVisibility(root, false)
        if self.entryList then
            self.entryList:SetHidden(false)
        end
        return
    end

    if self.entryList then
        self.entryList:SetHidden(true)
    end
    if not typing then
        self:UpdateCurrentZoneHeaderVisibility(root, true)
    end
    self.favPanel:SetHidden(false)

    for _, row in ipairs(self.favRows) do
        row:SetHidden(true)
    end

    local wm = WINDOW_MANAGER
    local containerParent = self.favScrollChild or self.favPanel
    local orderedKeys = self:NormalizePinPartitionOrder()
    local filterMode = self.pinFilterMode or "all"
    local hasZoneFilter = self:GetEffectiveZoneFilterTarget() ~= nil
    local sortMode = self.sortMode or "default"
    local searchQuery = self.searchQuery or ""
    local items = {}

    for _, key in ipairs(orderedKeys) do
        local entry = self.sv and self.sv.favorites and self.sv.favorites[key]
        if entry then
            local isPinned = self:IsFavoritePinned(key)
            local passesPinFilter = (filterMode == "all")
                or (filterMode == "pinned" and isPinned)
                or (filterMode == "unpinned" and not isPinned)

            if passesPinFilter then
                local isSet = (type(entry) == "table" and entry.isSet) or (string.sub(tostring(key), 1, 4) == "set:")
                local aid = (type(entry) == "table" and entry.id) or tonumber(string.match(tostring(key), "%d+")) or key
                local fallbackName = (type(entry) == "table" and entry.name) or tostring(key)
                local detail = SW_GetAntiquityDetails(aid, fallbackName, isSet)

                if self:DoesItemMatchZoneFilter(detail) then
                    detail.favKey = tostring(key)
                    detail.isPinned = isPinned
                    local include = true
                    if searchQuery ~= "" then
                        detail.searchRank = SearchRankForItem(detail, searchQuery)
                        include = detail.searchRank ~= nil
                    end
                    if include then
                        detail.searchIdx = #items + 1
                        table.insert(items, detail)
                    end
                end
            end
        end
    end

    if IsAlphaSortMode(sortMode) and #items > 1 then
        for _, detail in ipairs(items) do
            detail._sortName = LowerText(tostring(detail.name or ""))
        end
        table.sort(items, function(a, b)
            if a._sortName ~= b._sortName then
                if sortMode == "alpha_asc" then
                    return a._sortName < b._sortName
                end
                return a._sortName > b._sortName
            end
            if searchQuery ~= "" and a.searchRank ~= b.searchRank then
                return a.searchRank < b.searchRank
            end
            return a.searchIdx < b.searchIdx
        end)
    elseif (sortMode == "expire_asc" or sortMode == "expire_desc") and #items > 1 then
        for _, detail in ipairs(items) do
            detail._sortExpireSec = GetEffectiveExpireSeconds(detail, sortMode)
        end
        table.sort(items, function(a, b)
            local ea, eb = a._sortExpireSec, b._sortExpireSec
            local hasA, hasB = ea ~= nil, eb ~= nil
            if hasA ~= hasB then
                return hasA
            end
            if hasA and hasB and ea ~= eb then
                if sortMode == "expire_asc" then
                    return ea < eb
                else
                    return ea > eb
                end
            end
            if searchQuery ~= "" and a.searchRank ~= b.searchRank then
                return a.searchRank < b.searchRank
            end
            return a.searchIdx < b.searchIdx
        end)
    elseif searchQuery ~= "" and #items > 1 then
        -- best matches first (pinned favorites stay on top)
        table.sort(items, function(a, b)
            local pa, pb = not not a.isPinned, not not b.isPinned
            if pa ~= pb then return pa end
            if a.searchRank ~= b.searchRank then return a.searchRank < b.searchRank end
            return a.searchIdx < b.searchIdx
        end)
    end

    if #items == 0 then
        self.favEmptyLabel:SetHidden(false)
        local activeZoneTarget = self:GetEffectiveZoneFilterTarget()
        if searchQuery ~= "" then
            self.favEmptyLabel:SetText(string.format("No favorites match \"%s\".", tostring(self.searchText or "")))
        elseif hasZoneFilter and activeZoneTarget then
            if filterMode == "pinned" then
                self.favEmptyLabel:SetText(string.format("No pinned favorite antiquities in %s.", activeZoneTarget))
            elseif filterMode == "unpinned" then
                self.favEmptyLabel:SetText(string.format("No unpinned favorite antiquities in %s.", activeZoneTarget))
            else
                self.favEmptyLabel:SetText(string.format("No favorite antiquities in %s.", activeZoneTarget))
            end
        elseif filterMode == "pinned" then
            self.favEmptyLabel:SetText("No pinned favorite antiquities.")
        elseif filterMode == "unpinned" then
            self.favEmptyLabel:SetText("No unpinned favorite antiquities.")
        else
            self.favEmptyLabel:SetText("No favorite antiquities yet. Right-click an antiquity to add it.")
        end
        if self.favScrollContainer then
            self.favScrollContainer:SetHidden(true)
        end
        return
    end

    self.favEmptyLabel:SetHidden(true)
    if self.favScrollContainer then
        self.favScrollContainer:SetHidden(false)
    end

    local yOffset = 4

    for i, item in ipairs(items) do
        local row = self.favRows[i]
        if not row then
            row = wm:CreateControl("ScryWatchFavRow" .. i, containerParent, CT_CONTROL)
            row:SetDimensions(FAV_ROW_WIDTH, 84)
            row:SetMouseEnabled(true)

            row.bg = wm:CreateControl("ScryWatchFavRowBg" .. i, row, CT_TEXTURE)
            row.bg:SetAnchor(TOPLEFT, row, TOPLEFT, 0, -5)
            row.bg:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, 0, 5)
            row.bg:SetColor(0.02, 0.02, 0.025, 0.42)
            row.bg:SetDrawLayer(DL_BACKGROUND)

            row.iconOuterBorder = wm:CreateControl("ScryWatchFavRowIconOuter" .. i, row, CT_BACKDROP)
            row.iconOuterBorder:SetDimensions(60, 60)
            row.iconOuterBorder:SetAnchor(TOPLEFT, row, TOPLEFT, 2, 2)
            row.iconOuterBorder:SetCenterColor(0.03, 0.04, 0.04, 0.96)
            row.iconOuterBorder:SetEdgeColor(0.03, 0.04, 0.04, 1.0)
            row.iconOuterBorder:SetEdgeTexture("", 1, 1, 1, 0)
            row.iconOuterBorder:SetHidden(true)

            row.iconBg = wm:CreateControl("ScryWatchFavRowIconBg" .. i, row, CT_BACKDROP)
            row.iconBg:SetDimensions(54, 54)
            row.iconBg:SetAnchor(CENTER, row.iconOuterBorder, CENTER, 0, 0)
            row.iconBg:SetCenterColor(0.02, 0.02, 0.03, 0.92)
            row.iconBg:SetEdgeColor(0.55, 0.48, 0.30, 0.90)
            row.iconBg:SetEdgeTexture("", 1, 1, 1, 0)

            row.icon = wm:CreateControl("ScryWatchFavRowIcon" .. i, row.iconBg, CT_TEXTURE)
            row.icon:SetDimensions(48, 48)
            row.icon:SetAnchor(CENTER, row.iconBg, CENTER, 0, 0)

            row.iconGlow = wm:CreateControl("ScryWatchFavRowIconGlow" .. i, row.iconBg, CT_TEXTURE)
            row.iconGlow:SetDimensions(58, 58)
            row.iconGlow:SetAnchor(CENTER, row.iconBg, CENTER, 0, 0)
            row.iconGlow:SetDrawTier(DT_HIGH)
            row.iconGlow:SetDrawLayer(DL_OVERLAY)
            row.iconGlow:SetTexture(ICON_FRAME_TEX)
            row.iconGlow:SetColor(0.26, 0.88, 0.94, 0.85)
            row.iconGlow:SetHidden(true)

            row.pinStar = wm:CreateControl("ScryWatchFavRowPinStar" .. i, row, CT_TEXTURE)
            row.pinStar:SetDimensions(24, 24)
            row.pinStar:SetAnchor(TOPRIGHT, row.bg, TOPRIGHT, PIN_OFFSET_X, PIN_OFFSET_Y)
            row.pinStar:SetDrawTier(DT_HIGH)
            row.pinStar:SetDrawLayer(DL_OVERLAY)
            row.pinStar:SetDrawLevel(30)
            row.pinStar:SetTexture(STAR_PIN_TEX)
            row.pinStar:SetColor(1.0, 0.86, 0.18, 1.0)
            row.pinStar:SetAlpha(1.0)
            row.pinStar:SetHidden(true)

            row.nameLabel = wm:CreateControl("ScryWatchFavRowName" .. i, row, CT_LABEL)
            row.nameLabel:SetFont("ZoFontWinH4")
            row.nameLabel:SetAnchor(TOPLEFT, row.iconBg, TOPRIGHT, 14, -2)

            row.line1 = wm:CreateControl("ScryWatchFavRowLine1" .. i, row, CT_LABEL)
            row.line1:SetFont("ZoFontGameBold")
            row.line1:SetColor(0.92, 0.90, 0.84, 1.0)
            row.line1:SetAnchor(TOPLEFT, row.nameLabel, BOTTOMLEFT, 0, 2)

            row.line2 = wm:CreateControl("ScryWatchFavRowLine2" .. i, row, CT_LABEL)
            row.line2:SetFont("ZoFontGameBold")
            row.line2:SetColor(0.92, 0.90, 0.84, 1.0)
            row.line2:SetAnchor(TOPLEFT, row.line1, BOTTOMLEFT, 0, 2)

            row.line3 = wm:CreateControl("ScryWatchFavRowLine3" .. i, row, CT_LABEL)
            row.line3:SetFont("ZoFontGameBold")
            row.line3:SetColor(0.92, 0.90, 0.84, 1.0)
            row.line3:SetAnchor(TOPLEFT, row.line2, BOTTOMLEFT, 0, 2)

            row.pieceSlots = {}

            row:SetHandler("OnMouseEnter", function(ctrl)
                if self.dragState and self.dragState.active then return end
                self:ApplyRowHoverVisual(ctrl)
                if not IsMouseOverAnyPieceSlot(ctrl) then
                    self:ShowAntiquityTooltip(ctrl.iconBg, ctrl.antiquityId, ctrl.itemData)
                end
            end)
            row:SetHandler("OnMouseExit", function(ctrl)
                self:ResetRowHoverVisual(ctrl)
                if not IsMouseOverAnyPieceSlot(ctrl) then
                    self:HideAntiquityTooltip()
                end
            end)
            row:SetHandler("OnMouseDown", function(ctrl, button)
                if button == MOUSE_BUTTON_INDEX_LEFT and ctrl.antiquityId then
                    self:BeginFavoriteDrag(ctrl)
                end
            end)
            row:SetHandler("OnMouseUp", function(ctrl, button, upInside)
                if button == MOUSE_BUTTON_INDEX_LEFT then
                    local handledDrag = self:FinishDragNow()
                    if not handledDrag and upInside and ctrl.antiquityId then
                        self:ScrySelectedAntiquity(ctrl.antiquityId, ctrl.isSet)
                    end
                elseif button == MOUSE_BUTTON_INDEX_RIGHT and upInside and ctrl.antiquityId then
                    local nowMs = type(GetFrameTimeMilliseconds) == "function" and GetFrameTimeMilliseconds() or 0
                    if (ctrl._suppressRightClickUntil or 0) > nowMs then
                        return
                    end
                    local hoveredPiece = nil
                    for _, slot in ipairs(ctrl.pieceSlots or {}) do
                        if slot and not slot:IsHidden() and slot.hovering and slot.pieceData then
                            hoveredPiece = slot.pieceData
                            break
                        end
                    end
                    self:ShowAntiquityContextMenu(ctrl.antiquityId, ctrl.antiquityName, ctrl.isSet, hoveredPiece)
                end
            end)

            self.favRows[i] = row
        end

        row.favKey = item.favKey
        row.itemData = item
        row.antiquityId = item.id
        row.antiquityName = item.name
        row.isSet = not not item.isSet
        row.nameR, row.nameG, row.nameB = item.r, item.g, item.b
        row:SetAlpha(1.0)
        self:ResetRowHoverVisual(row)

        if row.pinStar then
            row.pinStar:SetTexture(STAR_PIN_TEX)
            row.pinStar:SetColor(1.0, 0.86, 0.18, 1.0)
            row.pinStar:SetAlpha(1.0)
            row.pinStar:SetHidden(not item.isPinned)
        end

        row.icon:SetTexture(item.icon)
        row.nameLabel:SetColor(item.r, item.g, item.b, 1.0)
        row.nameLabel:SetText(item.name)

        local isPendingRemove = not not (self.pendingRemovals and self.pendingRemovals[item.favKey])
        local rowHeight = ROW_HEIGHT_BASE

        if isPendingRemove then
            row.iconBg:SetAlpha(0.45)
            row.nameLabel:SetHidden(true)
            row.line1:SetHidden(true)
            row.line2:SetHidden(true)
            row.line3:SetHidden(true)
            if row.pieceSlots then
                for _, slot in ipairs(row.pieceSlots) do
                    slot:SetHidden(true)
                end
            end
            local box = self:EnsureRowRemoveConfirmBox(row, i)
            box:ClearAnchors()
            box:SetAnchor(TOPLEFT, row.iconBg, TOPRIGHT, 14, 0)
            box:SetAlpha(1.0)
            box:SetHidden(false)
            rowHeight = ROW_HEIGHT_REMOVE_CONFIRM
        else
            row.iconBg:SetAlpha(1.0)
            row.nameLabel:SetAlpha(1.0)
            row.nameLabel:SetHidden(false)
            if row.removeConfirmBox then
                row.removeConfirmBox:SetHidden(true)
            end
            row.line1:SetHidden(false)
            row.line2:SetHidden(false)
            if item.isSet then
                row.line1:SetText(string.format("|cC4BCA4Found:|r |cFFFFFF%d|r", item.foundCount))
                row.line2:SetText(string.format("|cC4BCA4Pieces Found:|r |cFFFFFF%d / %d|r", item.piecesFound or 0, item.piecesTotal or 0))
                row.line3:SetHidden(true)
                self:LayoutSetPiecesOnRow(row, i, item.pieces or {})

                local pieceCount = #(item.pieces or {})
                local gridRows = pieceCount > 0 and math.ceil(pieceCount / PIECES_PER_ROW) or 0
                local gridHeight = gridRows > 0 and (SET_GRID_TOP_PADDING + gridRows * (PIECE_SIZE + PIECE_GAP)) or 0
                rowHeight = ROW_HEIGHT_BASE + gridHeight
            else
                local leadPrefix = FormatLeadStatusPrefix(item.hasLead)
                row.line1:SetText(string.format("%s   |cC4BCA4Found:|r |cFFFFFF%d|r", leadPrefix, item.foundCount))
                row.line2:SetText(string.format("|cC4BCA4Difficulty:|r |cFFFFFF%s|r   |cC4BCA4Zone:|r |cFFFFFF%s|r", item.difficultyText, tostring(item.zoneText or "-")))
                if row.pieceSlots then
                    for _, slot in ipairs(row.pieceSlots) do
                        slot:SetHidden(true)
                    end
                end
                if item.leadText then
                    row.line3:SetText(FormatLeadExpiresColored(item.leadText, item.leadRemainingSec))
                    row.line3:SetHidden(false)
                    rowHeight = ROW_HEIGHT_WITH_LEAD
                else
                    row.line3:SetHidden(true)
                    rowHeight = ROW_HEIGHT_BASE
                end
            end
        end

        row.rowHeight = rowHeight
        row:SetHeight(rowHeight)
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, containerParent, TOPLEFT, 0, yOffset)
        row:SetHidden(false)

        yOffset = yOffset + rowHeight + ROW_SPACING
    end

    if self.favScrollChild and self.favScrollChild ~= self.favPanel then
        self.favScrollChild:SetHeight(math.max(100, yOffset + 8))
    end
    if self.favScrollContainer and type(ZO_Scroll_UpdateScrollBar) == "function" then
        ZO_Scroll_UpdateScrollBar(self.favScrollContainer)
    end
end

function SW:RestorePersistedFavoritesViewState()
    if self.reminderEditMode then return end
    if self.sv and self.sv.favoritesOnly ~= nil then
        self.favoritesOnly = not not self.sv.favoritesOnly
    end
    self:UpdateFavoriteIconVisual()
end

function SW:EnforcePersistedFavoritesOnCodexOpen()
    if self._suppressCodexHooks or self.reminderEditMode then return end
    self:RestorePersistedFavoritesViewState()
    if not self.favoritesOnly then return end

    self._restoringFavoritesOnOpen = true
    self:AttachToCodex()
    self:UpdateCurrentZoneHeaderVisibility(FindCodexRoot(), true)
    self:SyncSearchInputState()
    self:RefreshFavoritesView()

    zo_callLater(function()
        if self._suppressCodexHooks or self.reminderEditMode then
            self._restoringFavoritesOnOpen = false
            return
        end
        local curRoot = FindCodexRoot()
        if curRoot and not curRoot:IsHidden() and self.favoritesOnly then
            self:UpdateCurrentZoneHeaderVisibility(curRoot, true)
            self:SyncSearchInputState()
            self:RefreshFavoritesView()
        end
        zo_callLater(function()
            self._restoringFavoritesOnOpen = false
            local lateRoot = FindCodexRoot()
            if lateRoot and not lateRoot:IsHidden() and self.favoritesOnly and not self.reminderEditMode then
                self:UpdateCurrentZoneHeaderVisibility(lateRoot, true)
                self:SyncSearchInputState()
                self:RefreshFavoritesView()
            end
        end, OPEN_REFRESH_LATE_DELAY_MS)
    end, OPEN_REFRESH_DELAY_MS)
end

function SW:AttachToCodex()
    if self._suppressCodexHooks then return end
    local root = FindCodexRoot()
    if not root then return end

    self:RestorePersistedFavoritesViewState()
    self:CreateFilterIconButton(root)
    self:PositionFavoriteIcon(root)
    self:CreateFavoritesPanel(root)
    self:HookListControls(root)
    self:SetRightBackgroundVisible(not self.reminderEditMode)

    zo_callLater(function()
        if self._suppressCodexHooks then return end
        self:RestorePersistedFavoritesViewState()
        self:PositionFavoriteIcon(root)
        self:SyncSearchInputState()
        self:RefreshFavoritesView()
        self:SetRightBackgroundVisible(not self.reminderEditMode)
    end, ATTACH_REFRESH_DELAY_MS)
end

-- ============================================================================
-- ScryWatch HUD Mode (6-row scrollable overlay + Edit/Lock/Scale)
-- ============================================================================
local HUD_DEFAULT_X = 48
local HUD_DEFAULT_Y = 240
local HUD_MIN_EXTRA_PX = -6
local HUD_MAX_EXTRA_PX = 16
local HUD_BASE_ROW_HEIGHT = 28
local HUD_ROW_GAP = 4
local HUD_VISIBLE_ROWS = 6
local HUD_DRAG_THRESHOLD_PX = 4

function SW:GetHudExtraHeightPx()
    local val = self.sv and tonumber(self.sv.hudExtraHeightPx)
    if type(val) ~= "number" then
        val = 0
    end
    return math.max(HUD_MIN_EXTRA_PX, math.min(HUD_MAX_EXTRA_PX, math.floor(val + 0.5)))
end

function SW:GetEffectiveHudRowHeight()
    return math.max(20, HUD_BASE_ROW_HEIGHT + self:GetHudExtraHeightPx())
end

function SW:IsHudPositionLocked()
    return not not (self.sv and self.sv.hudPositionLocked)
end

function SW:SetHudPositionLocked(locked)
    if not self.sv then return end
    self.sv.hudPositionLocked = not not locked
    if self.sv.hudPositionLocked then
        self:StopHudDrag()
    end
    self:UpdateHudVisuals()
end

function SW:IsHudModeActive()
    return not not (self.sv and self.sv.hudModeActive)
end

function SW:SaveHudPosition(panel)
    if not panel or not self.sv then return end
    local left = type(panel.GetLeft) == "function" and panel:GetLeft() or nil
    local top = type(panel.GetTop) == "function" and panel:GetTop() or nil
    if type(left) ~= "number" or type(top) ~= "number" then return end

    local screenW, screenH = GuiRoot and GuiRoot:GetDimensions() or 1920, 1080
    local w = type(panel.GetWidth) == "function" and panel:GetWidth() or 320
    local h = type(panel.GetHeight) == "function" and panel:GetHeight() or 220

    local clampedLeft = math.floor(math.max(0, math.min(math.max(0, screenW - w), left)) + 0.5)
    local clampedTop = math.floor(math.max(0, math.min(math.max(0, screenH - h), top)) + 0.5)

    self.sv.hudPosition = {
        point = TOPLEFT,
        relPoint = TOPLEFT,
        x = clampedLeft,
        y = clampedTop,
    }

    panel:ClearAnchors()
    panel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, clampedLeft, clampedTop)
end

-- While the Codex (J) is open, a HUD that would lie on top of it moves to just left of the Codex
-- frame. Nothing is saved: closing the Codex puts the HUD back where it was.
function SW:ComputeHudDockedLeft(panel)
    if not self._hudCodexOpen or self.hudEditMode or not panel then return nil end
    local pos = self.sv and self.sv.hudPosition
    local savedLeft = (type(pos) == "table" and type(pos.x) == "number") and pos.x or HUD_DEFAULT_X
    local w = type(panel.GetWidth) == "function" and panel:GetWidth() or 320
    if type(w) ~= "number" or w <= 0 then w = 320 end

    local screenW = GuiRoot and GuiRoot:GetDimensions() or 1920
    local root = FindCodexRoot()
    local codexLeft = (root and type(root.GetLeft) == "function") and root:GetLeft() or nil
    if type(codexLeft) ~= "number" or codexLeft < screenW * 0.2 then
        codexLeft = screenW * 0.425   -- the Codex frame starts a little right of the middle
    end

    if savedLeft + w <= codexLeft then return nil end   -- already clear of the Codex
    return math.max(0, math.floor(codexLeft - w - 12))
end

function SW:ApplyHudPosition(panel)
    if not panel then return end
    panel:ClearAnchors()
    local pos = self.sv and self.sv.hudPosition
    local x, y = HUD_DEFAULT_X, HUD_DEFAULT_Y
    if type(pos) == "table" and type(pos.x) == "number" and type(pos.y) == "number" then
        x, y = pos.x, pos.y
    end

    local dockedLeft = self:ComputeHudDockedLeft(panel)
    if dockedLeft then
        panel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, dockedLeft, y)
    elseif type(pos) == "table" and type(pos.x) == "number" and type(pos.y) == "number" then
        panel:SetAnchor(pos.point or TOPLEFT, GuiRoot, pos.relPoint or TOPLEFT, pos.x, pos.y)
    else
        panel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, HUD_DEFAULT_X, HUD_DEFAULT_Y)
    end
end

function SW:UpdateHudForCodexState(codexOpen)
    self._hudCodexOpen = not not codexOpen
    if self.hudPanel and self:IsHudModeActive() then
        self:ApplyHudPosition(self.hudPanel)
    end
end

function SW:StopHudDrag()
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_HudDragLoop")
    self._hudDrag = nil
end

function SW:BeginHudDrag(panel)
    if not panel or self:IsHudPositionLocked() then return end
    self:StopHudDrag()

    local mx, my = self:ReadMousePosition(panel)
    local left = type(panel.GetLeft) == "function" and panel:GetLeft() or 0
    local top = type(panel.GetTop) == "function" and panel:GetTop() or 0
    if type(mx) ~= "number" or type(my) ~= "number" then return end

    self._hudDrag = {
        startMouseX = mx,
        startMouseY = my,
        startLeft = left,
        startTop = top,
        moved = false,
    }

    EVENT_MANAGER:RegisterForUpdate(SW.name .. "_HudDragLoop", 10, function()
        if self:IsHudPositionLocked() then
            self:StopHudDrag()
            return
        end
        local drag = self._hudDrag
        if not drag or not self.hudPanel or self.hudPanel:IsHidden() then
            self:StopHudDrag()
            return
        end
        if type(IsMouseButtonDown) == "function" and not IsMouseButtonDown(MOUSE_BUTTON_INDEX_LEFT) then
            local didMove = drag.moved
            self:StopHudDrag()
            if didMove then
                self:SaveHudPosition(self.hudPanel)
            end
            return
        end
        local curX, curY = self:ReadMousePosition(self.hudPanel)
        if type(curX) == "number" and type(curY) == "number" then
            local dx = curX - drag.startMouseX
            local dy = curY - drag.startMouseY
            if not drag.moved and (math.abs(dx) >= HUD_DRAG_THRESHOLD_PX or math.abs(dy) >= HUD_DRAG_THRESHOLD_PX) then
                drag.moved = true
            end
            if drag.moved then
                self.hudPanel:ClearAnchors()
                self.hudPanel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, drag.startLeft + dx, drag.startTop + dy)
            end
        end
    end)
end

function SW:StopHudScaleDrag()
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_HudScaleDragLoop")
    self._hudScaleDragging = false
end

function SW:UpdateHudScaleFromCursor(panel)
    if not panel or not panel.scaleTrack then return end
    local trackLeft = panel.scaleTrack:GetLeft()
    local trackW = panel.scaleTrackWidth or 128
    local mx = self:ReadMousePosition(panel.scaleTrack)
    if type(trackLeft) ~= "number" or type(mx) ~= "number" or trackW <= 0 then return end

    local ratio = math.max(0, math.min(1, (mx - trackLeft) / trackW))
    local extraPx = math.floor(HUD_MIN_EXTRA_PX + ratio * (HUD_MAX_EXTRA_PX - HUD_MIN_EXTRA_PX) + 0.5)
    if self.sv then
        self.sv.hudExtraHeightPx = extraPx
    end
    self:RefreshHudList()
end

function SW:BeginHudScaleDrag(panel)
    self:StopHudScaleDrag()
    self._hudScaleDragging = true
    self:UpdateHudScaleFromCursor(panel)

    EVENT_MANAGER:RegisterForUpdate(SW.name .. "_HudScaleDragLoop", 15, function()
        if not self._hudScaleDragging or not self.hudPanel or self.hudPanel:IsHidden() then
            self:StopHudScaleDrag()
            return
        end
        if type(IsMouseButtonDown) == "function" and not IsMouseButtonDown(MOUSE_BUTTON_INDEX_LEFT) then
            self:StopHudScaleDrag()
            return
        end
        self:UpdateHudScaleFromCursor(self.hudPanel)
    end)
end

function SW:ShowHudWarning(msg)
    if not msg or msg == "" then return end
    local shown = false
    if type(ZO_Alert) == "function" and UI_ALERT_CATEGORY_ALERT and SOUNDS and SOUNDS.NONE then
        shown = pcall(ZO_Alert, UI_ALERT_CATEGORY_ALERT, SOUNDS.NONE, msg)
    end
    if not shown and type(d) == "function" then
        d(msg)
    end
end

function SW:TryScryFromHudEntry(entry)
    if not entry or type(entry.id) ~= "number" or entry.id <= 0 then return end

    local playerZone = GetCurrentPlayerZoneName()
    local normPlayerZone = NormalizeZoneCompareName(playerZone)
    local normLeadZone = NormalizeZoneCompareName(entry.zoneText)

    if normLeadZone == "" or normPlayerZone == "" or normPlayerZone ~= normLeadZone then
        local targetZoneLabel = (entry.zoneText and entry.zoneText ~= "" and entry.zoneText ~= "-") and entry.zoneText or "the correct zone"
        self:ShowHudWarning(string.format("ScryWatch: You must be in %s to scry %s.", targetZoneLabel, tostring(entry.name or "this lead")))
        return
    end

    if type(CanScryForAntiquity) == "function" and not CanScryForAntiquity(entry.id) then
        self:ShowHudWarning(string.format("ScryWatch: Cannot scry %s right now.", tostring(entry.name or "this lead")))
        return
    end

    if type(ScryForAntiquity) == "function" then
        pcall(ScryForAntiquity, entry.id)
    end
end

-- The favorites exactly as the favorites screen shows them right now: pin filter, zone filter, search
-- text and sort order. The HUD is built from this, so it follows whatever is selected there.
function SW:CollectFilteredFavoriteDetails()
    local items = {}
    if not self.sv or not self.sv.favorites then return items end

    local orderedKeys = self:NormalizePinPartitionOrder()
    local filterMode = self.pinFilterMode or "all"
    local sortMode = self.sortMode or "default"
    local searchQuery = self.searchQuery or ""

    for _, key in ipairs(orderedKeys) do
        local entry = self.sv.favorites[key]
        if entry and not self.pendingRemovals[key] then
            local isPinned = self:IsFavoritePinned(key)
            local passesPinFilter = (filterMode == "all")
                or (filterMode == "pinned" and isPinned)
                or (filterMode == "unpinned" and not isPinned)

            if passesPinFilter then
                local isSet = (type(entry) == "table" and entry.isSet) or (string.sub(tostring(key), 1, 4) == "set:")
                local aid = (type(entry) == "table" and entry.id) or tonumber(string.match(tostring(key), "%d+")) or key
                local fallbackName = (type(entry) == "table" and entry.name) or tostring(key)
                local detail = SW_GetAntiquityDetails(aid, fallbackName, isSet)

                if detail and self:DoesItemMatchZoneFilter(detail) then
                    detail.favKey = tostring(key)
                    detail.isPinned = isPinned
                    local include = true
                    if searchQuery ~= "" then
                        detail.searchRank = SearchRankForItem(detail, searchQuery)
                        include = detail.searchRank ~= nil
                    end
                    if include then
                        detail.searchIdx = #items + 1
                        table.insert(items, detail)
                    end
                end
            end
        end
    end

    if IsAlphaSortMode(sortMode) and #items > 1 then
        for _, detail in ipairs(items) do
            detail._sortName = LowerText(tostring(detail.name or ""))
        end
        table.sort(items, function(a, b)
            if a._sortName ~= b._sortName then
                if sortMode == "alpha_asc" then
                    return a._sortName < b._sortName
                end
                return a._sortName > b._sortName
            end
            if searchQuery ~= "" and a.searchRank ~= b.searchRank then
                return a.searchRank < b.searchRank
            end
            return a.searchIdx < b.searchIdx
        end)
    elseif (sortMode == "expire_asc" or sortMode == "expire_desc") and #items > 1 then
        for _, detail in ipairs(items) do
            detail._sortExpireSec = GetEffectiveExpireSeconds(detail, sortMode)
        end
        table.sort(items, function(a, b)
            local ea, eb = a._sortExpireSec, b._sortExpireSec
            local hasA, hasB = ea ~= nil, eb ~= nil
            if hasA ~= hasB then
                return hasA
            end
            if hasA and hasB and ea ~= eb then
                if sortMode == "expire_asc" then
                    return ea < eb
                else
                    return ea > eb
                end
            end
            if searchQuery ~= "" and a.searchRank ~= b.searchRank then
                return a.searchRank < b.searchRank
            end
            return a.searchIdx < b.searchIdx
        end)
    elseif searchQuery ~= "" and #items > 1 then
        table.sort(items, function(a, b)
            local pa, pb = not not a.isPinned, not not b.isPinned
            if pa ~= pb then return pa end
            if a.searchRank ~= b.searchRank then return a.searchRank < b.searchRank end
            return a.searchIdx < b.searchIdx
        end)
    end

    return items
end

-- Rebuild the HUD when something that decides what the favorites screen shows has changed.
-- which favorites exist, which are pinned or waiting to be removed, and in what order
function SW:GetFavoritesSignature()
    local parts = {}
    for _, k in ipairs((self.sv and self.sv.favoriteOrder) or {}) do
        local key = tostring(k)
        parts[#parts + 1] = key
            .. (self.pendingRemovals[key] and "!" or "")
            .. (self:IsFavoritePinned(key) and "*" or "")
    end
    return table.concat(parts, ",")
end

function SW:GetHudViewSignature()
    return table.concat({
        tostring(self.pinFilterMode or "all"),
        tostring(self:GetEffectiveZoneFilterTarget() or ""),
        tostring(self.sortMode or "default"),
        tostring(self.searchQuery or ""),
        self:GetFavoritesSignature(),
    }, "|")
end

-- rebuild the HUD in a moment (many changes in a row become one rebuild)
function SW:QueueHudRefresh()
    if not self:IsHudModeActive() or self._hudSyncQueued then return end
    self._hudSyncQueued = true
    zo_callLater(function()
        self._hudSyncQueued = false
        if self:IsHudModeActive() then
            SafeCall("HudSync", function() self:RefreshHudList() end)
        end
    end, 60)
end

function SW:SyncHudWithFavoritesView()
    local sig = self:GetHudViewSignature()
    if sig == self._hudViewSig then return end
    self._hudViewSig = sig
    self:QueueHudRefresh()
end

-- removing, pinning and reordering can happen without the favorites screen being refreshed
for _, fnName in ipairs({ "RemoveFavoriteKeyImmediately", "SetFavoritePinned", "MoveFavoriteKeyToIndex" }) do
    local original = SW[fnName]
    if type(original) == "function" then
        SW[fnName] = function(self, ...)
            local r1, r2, r3 = original(self, ...)
            self:QueueHudRefresh()
            return r1, r2, r3
        end
    end
end

function SW:CollectHudLeadItems()
    local items = {}
    if not self.sv or not self.sv.favorites then return items end

    local zoneTarget = self:GetEffectiveZoneFilterTarget()
    local normZone = (zoneTarget and zoneTarget ~= "") and NormalizeZoneCompareName(zoneTarget) or ""

    for _, detail in ipairs(self:CollectFilteredFavoriteDetails()) do
        if detail then
            if detail and detail.isSet then
                for _, p in ipairs(detail.pieces or {}) do
                    if p.hasLead and (normZone == "" or NormalizeZoneCompareName(p.zoneText) == normZone) then
                        table.insert(items, {
                            id = p.id,
                            name = tostring(p.name),
                            icon = p.icon or PIECE_UNKNOWN_TEX,
                            r = p.r or 0.95,
                            g = p.g or 0.90,
                            b = p.b or 0.72,
                            zoneText = p.zoneText,
                        })
                    end
                end
            elseif detail and detail.hasLead then
                table.insert(items, {
                    id = detail.id,
                    name = tostring(detail.name),
                    icon = detail.icon or PIECE_UNKNOWN_TEX,
                    r = detail.r or 0.95,
                    g = detail.g or 0.90,
                    b = detail.b or 0.72,
                    zoneText = detail.zoneText,
                })
            end
        end
    end

    return items
end

local hudSpaceWidth = nil
local function GetHudSpaceWidth(parent)
    if hudSpaceWidth then return hudSpaceWidth end
    local w = 4
    if parent then
        pcall(function()
            local m = WINDOW_MANAGER:CreateControl("ScryWatchHudSpaceMeasure", parent, CT_LABEL)
            m:SetFont("ZoFontGameBold")
            m:SetAlpha(0)
            m:SetMouseEnabled(false)
            m:SetText("a a")
            local w1 = m:GetTextWidth()
            m:SetText("aa")
            local w2 = m:GetTextWidth()
            if type(w1) == "number" and type(w2) == "number" and w1 > w2 then
                w = math.floor(w1 - w2 + 0.5)
            end
        end)
    end
    if w < 3 or w > 10 then w = 4 end
    hudSpaceWidth = w
    return w
end

function SW:UpdateHudVisuals()
    local panel = self.hudPanel
    if not panel then return end

    local isLocked = self:IsHudPositionLocked()
    local lockHot = not not self._hudLockHover
    local iconMode = not self.hudEditMode   -- HUD mode shows a padlock, the editor keeps the word
    if panel.lockLabel then
        if isLocked then
            panel.lockLabel:SetText(lockHot and "|cB2FFBE[Lock]|r" or "|c6BC478[Lock]|r")
            panel.lockLabel:SetColor(0.42, 0.77, 0.47, 1.0)
        else
            panel.lockLabel:SetText(lockHot and "|cFFFFFF[Lock]|r" or "|cD4D4D4[Lock]|r")
            panel.lockLabel:SetColor(0.83, 0.83, 0.83, 1.0)
        end
        panel.lockLabel:SetHidden(iconMode)
    end

    self:UpdateLockIcon(panel.lockIcon, isLocked, lockHot, iconMode)

    local spaceW = GetHudSpaceWidth(panel)

    -- header:  HUD mode ->  HUD [padlock] Edit      editor ->  ScryWatch [Lock] [Confirm]
    if panel.titleLabel then
        panel.titleLabel:SetHidden(iconMode)
    end
    if panel.modeLabel then
        local hot = panel.modeBtn and panel.modeBtn.hovering
        panel.modeLabel:SetText(hot and "|cFFFFFFHUD|r" or "|cD6B85CHUD|r")
    end
    if panel.editLabel then
        local hot = panel.editBtn and panel.editBtn.hovering
        panel.editLabel:SetText(hot and "|cFFFFFFEdit|r" or "|cD6B85CEdit|r")
    end
    if panel.modeBtn and panel.modeLabel then
        local w = panel.modeLabel.GetTextWidth and panel.modeLabel:GetTextWidth() or 30
        panel.modeBtn:SetWidth(math.max(24, math.ceil(w)))
        panel.modeBtn:ClearAnchors()
        panel.modeBtn:SetAnchor(LEFT, panel.titleLabel, LEFT, 0, 0)
    end
    if panel.editBtn and panel.editLabel then
        local w = panel.editLabel.GetTextWidth and panel.editLabel:GetTextWidth() or 30
        panel.editBtn:SetWidth(math.max(24, math.ceil(w)))
    end
    if panel.lockBtn and panel.lockLabel then
        panel.lockBtn:ClearAnchors()
        if iconMode then
            panel.lockBtn:SetWidth(14)
            panel.lockBtn:SetAnchor(LEFT, panel.modeBtn, RIGHT, 8, 0)
        else
            local lockTextW = panel.lockLabel.GetTextWidth and panel.lockLabel:GetTextWidth() or 42
            panel.lockBtn:SetWidth(math.max(36, math.ceil(lockTextW)))
            panel.lockBtn:SetAnchor(LEFT, panel.titleLabel, RIGHT, 10, 0)
        end
    end
    if panel.editBtn and panel.lockBtn then
        panel.editBtn:ClearAnchors()
        panel.editBtn:SetAnchor(LEFT, panel.lockBtn, RIGHT, 8, 0)
    end
    if panel.confirmBtn and panel.lockLabel then
        panel.confirmBtn:ClearAnchors()
        panel.confirmBtn:SetAnchor(LEFT, panel.lockLabel, RIGHT, spaceW, 0)
    end

    if panel.editBorder then
        panel.editBorder:SetHidden(not self.hudEditMode)
    end
    if panel.confirmBtn then
        panel.confirmBtn:SetHidden(not self.hudEditMode)
    end
    if panel.modeBtn then
        panel.modeBtn:SetHidden(not not self.hudEditMode)
    end
    if panel.editBtn then
        panel.editBtn:SetHidden(not not self.hudEditMode)
    end
    if panel.scaleControls then
        panel.scaleControls:SetHidden(not self.hudEditMode)
    end

    local extraPx = self:GetHudExtraHeightPx()
    if panel.scaleValueLabel then
        local sign = extraPx > 0 and "+" or ""
        panel.scaleValueLabel:SetText(string.format("Scale (%s%dpx)", sign, extraPx))
    end
    if panel.scaleThumb and panel.scaleTrack then
        local trackW = panel.scaleTrackWidth or 128
        local thumbW = panel.scaleThumbWidth or 12
        local ratio = (extraPx - HUD_MIN_EXTRA_PX) / math.max(1, (HUD_MAX_EXTRA_PX - HUD_MIN_EXTRA_PX))
        local offsetX = math.max(0, math.min(trackW - thumbW, ratio * (trackW - thumbW)))
        panel.scaleThumb:ClearAnchors()
        panel.scaleThumb:SetAnchor(LEFT, panel.scaleTrack, LEFT, offsetX, 0)
    end
end

function SW:EnsureHudPanel()
    if self.hudPanel then return self.hudPanel end

    local wm = WINDOW_MANAGER
    local panel = wm:CreateControl("ScryWatchHudPanel", GuiRoot, CT_TOPLEVELCONTROL)
    panel:SetDimensions(346, 240)
    panel:SetDrawTier(DT_HIGH)
    panel:SetDrawLayer(DL_OVERLAY)
    panel:SetDrawLevel(280)
    panel:SetMouseEnabled(true)
    panel:SetClampedToScreen(true)
    panel:SetHidden(true)

    local editBorder = wm:CreateControl("ScryWatchHudEditBorder", panel, CT_BACKDROP)
    editBorder:SetAnchorFill(panel)
    editBorder:SetCenterColor(0.05, 0.06, 0.08, 0.78)
    editBorder:SetEdgeColor(0.88, 0.74, 0.28, 0.92)
    editBorder:SetEdgeTexture("", 1, 1, 1, 0)
    editBorder:SetDrawTier(DT_HIGH)
    editBorder:SetDrawLayer(DL_BACKGROUND)
    editBorder:SetDrawLevel(1)
    editBorder:SetMouseEnabled(false)
    editBorder:SetHidden(true)

    local titleLabel = wm:CreateControl("ScryWatchHudTitle", panel, CT_LABEL)
    titleLabel:SetFont("ZoFontWinH4")
    titleLabel:SetAnchor(TOPLEFT, panel, TOPLEFT, 10, 6)
    titleLabel:SetColor(0.95, 0.88, 0.52, 1.0)
    titleLabel:SetDrawTier(DT_HIGH)
    titleLabel:SetDrawLayer(DL_OVERLAY)
    titleLabel:SetDrawLevel(290)
    titleLabel:SetText("ScryWatch")

    local lockBtn = wm:CreateControl("ScryWatchHudLockBtn", panel, CT_CONTROL)
    lockBtn:SetDimensions(56, 22)
    lockBtn:SetAnchor(LEFT, titleLabel, RIGHT, 10, 0)
    lockBtn:SetDrawTier(DT_HIGH)
    lockBtn:SetDrawLayer(DL_OVERLAY)
    lockBtn:SetDrawLevel(295)
    lockBtn:SetMouseEnabled(true)

    local lockLabel = wm:CreateControl("ScryWatchHudLockLabel", lockBtn, CT_LABEL)
    lockLabel:SetFont("ZoFontGameBold")
    lockLabel:SetAnchor(LEFT, lockBtn, LEFT, 0, 0)
    lockLabel:SetDrawTier(DT_HIGH)
    lockLabel:SetDrawLayer(DL_OVERLAY)
    lockLabel:SetDrawLevel(296)
    lockLabel:SetText("|cD4D4D4[Lock]|r")

    local lockIcon = self:CreateLockIcon(lockBtn, "ScryWatchHudLockIcon", 297)

    lockBtn:SetHandler("OnMouseEnter", function()
        self._hudLockHover = true
        self:UpdateHudVisuals()
        if self.hudPanel and not self.hudEditMode then
            local tipText = self:IsHudPositionLocked()
                and "Position locked. Click to unlock, then drag the HUD to move it."
                or "Position unlocked. Drag the HUD to move it, click to lock."
            self:ShowInfoTooltip(lockBtn, tipText, "below")
        end
    end)
    lockBtn:SetHandler("OnMouseExit", function()
        self._hudLockHover = false
        self:UpdateHudVisuals()
        self:HideInfoTooltip()
    end)
    lockBtn:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
            self:SetHudPositionLocked(not self:IsHudPositionLocked())
            self:HideInfoTooltip()
        end
    end)

    local confirmBtn = wm:CreateControl("ScryWatchHudConfirmBtn", panel, CT_CONTROL)
    confirmBtn:SetDimensions(68, 22)
    confirmBtn:SetAnchor(LEFT, lockBtn, RIGHT, 6, 0)
    confirmBtn:SetDrawTier(DT_HIGH)
    confirmBtn:SetDrawLayer(DL_OVERLAY)
    confirmBtn:SetDrawLevel(295)
    confirmBtn:SetMouseEnabled(true)
    confirmBtn:SetHidden(true)

    local confirmLabel = wm:CreateControl("ScryWatchHudConfirmLabel", confirmBtn, CT_LABEL)
    confirmLabel:SetFont("ZoFontGameBold")
    confirmLabel:SetAnchor(LEFT, confirmBtn, LEFT, 0, 0)
    confirmLabel:SetDrawTier(DT_HIGH)
    confirmLabel:SetDrawLayer(DL_OVERLAY)
    confirmLabel:SetDrawLevel(296)
    confirmLabel:SetText("|c6BC478[Confirm]|r")

    confirmBtn:SetHandler("OnMouseEnter", function()
        confirmLabel:SetText("|cB2FFBE[Confirm]|r")
    end)
    confirmBtn:SetHandler("OnMouseExit", function()
        confirmLabel:SetText("|c6BC478[Confirm]|r")
    end)
    confirmBtn:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
            self:FinishHudEditMode()
        end
    end)

    local modeBtn = wm:CreateControl("ScryWatchHudModeBtn", panel, CT_CONTROL)
    modeBtn:SetDimensions(48, 22)
    modeBtn:SetAnchor(LEFT, titleLabel, LEFT, 0, 0)
    modeBtn:SetDrawTier(DT_HIGH)
    modeBtn:SetDrawLayer(DL_OVERLAY)
    modeBtn:SetDrawLevel(295)
    modeBtn:SetMouseEnabled(true)

    local modeLabel = wm:CreateControl("ScryWatchHudModeLabel", modeBtn, CT_LABEL)
    modeLabel:SetFont("ZoFontGameBold")
    modeLabel:SetAnchor(LEFT, modeBtn, LEFT, 0, 0)
    modeLabel:SetColor(1.0, 0.90, 0.45, 1.0)
    modeLabel:SetDrawTier(DT_HIGH)
    modeLabel:SetDrawLayer(DL_OVERLAY)
    modeLabel:SetDrawLevel(296)
    modeLabel:SetText("|cD6B85CHUD|r")

    -- "HUD" turns the HUD off
    modeBtn:SetHandler("OnMouseEnter", function()
        modeBtn.hovering = true
        self:UpdateHudVisuals()
        self:ShowInfoTooltip(modeBtn, "Turns the HUD off.", "below")
    end)
    modeBtn:SetHandler("OnMouseExit", function()
        modeBtn.hovering = false
        self:UpdateHudVisuals()
        self:HideInfoTooltip()
    end)
    modeBtn:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
            if self._hudDrag and self._hudDrag.moved then return end
            modeBtn.hovering = false
            self:HideInfoTooltip()
            self:SetHudModeActive(false)
        end
    end)

    -- "Edit" opens the HUD editor right away
    local editBtn = wm:CreateControl("ScryWatchHudEditBtn", panel, CT_CONTROL)
    editBtn:SetDimensions(34, 22)
    editBtn:SetAnchor(LEFT, lockBtn, RIGHT, 8, 0)
    editBtn:SetDrawTier(DT_HIGH)
    editBtn:SetDrawLayer(DL_OVERLAY)
    editBtn:SetDrawLevel(295)
    editBtn:SetMouseEnabled(true)

    local editLabel = wm:CreateControl("ScryWatchHudEditLabel", editBtn, CT_LABEL)
    editLabel:SetFont("ZoFontGameBold")
    editLabel:SetAnchor(LEFT, editBtn, LEFT, 0, 0)
    editLabel:SetDrawTier(DT_HIGH)
    editLabel:SetDrawLayer(DL_OVERLAY)
    editLabel:SetDrawLevel(296)
    editLabel:SetText("|cD6B85CEdit|r")

    editBtn:SetHandler("OnMouseEnter", function()
        editBtn.hovering = true
        self:UpdateHudVisuals()
        self:ShowInfoTooltip(editBtn, "Move and resize the HUD.", "below")
    end)
    editBtn:SetHandler("OnMouseExit", function()
        editBtn.hovering = false
        self:UpdateHudVisuals()
        self:HideInfoTooltip()
    end)
    editBtn:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
            if self._hudDrag and self._hudDrag.moved then return end
            editBtn.hovering = false
            self:HideInfoTooltip()
            self:SetHudModeActive(true, true)
        end
    end)

    local scaleControls = wm:CreateControl("ScryWatchHudScaleBox", panel, CT_CONTROL)
    scaleControls:SetDimensions(320, 22)
    scaleControls:SetAnchor(TOPLEFT, titleLabel, BOTTOMLEFT, 0, 6)
    scaleControls:SetDrawTier(DT_HIGH)
    scaleControls:SetDrawLayer(DL_OVERLAY)
    scaleControls:SetDrawLevel(295)
    scaleControls:SetHidden(true)

    local scaleValueLabel = wm:CreateControl("ScryWatchHudScaleLabel", scaleControls, CT_LABEL)
    scaleValueLabel:SetFont("ZoFontGame")
    scaleValueLabel:SetDimensions(104, 20)
    scaleValueLabel:SetAnchor(LEFT, scaleControls, LEFT, 0, 0)
    scaleValueLabel:SetColor(0.92, 0.90, 0.82, 1.0)
    scaleValueLabel:SetDrawTier(DT_HIGH)
    scaleValueLabel:SetDrawLayer(DL_OVERLAY)
    scaleValueLabel:SetDrawLevel(296)
    scaleValueLabel:SetText("Scale (0px)")

    local minPxLabel = wm:CreateControl("ScryWatchHudMinPx", scaleControls, CT_LABEL)
    minPxLabel:SetFont("ZoFontGame")
    minPxLabel:SetDimensions(34, 20)
    minPxLabel:SetAnchor(LEFT, scaleValueLabel, RIGHT, 4, 0)
    minPxLabel:SetColor(0.75, 0.75, 0.78, 1.0)
    minPxLabel:SetDrawTier(DT_HIGH)
    minPxLabel:SetDrawLayer(DL_OVERLAY)
    minPxLabel:SetDrawLevel(296)
    minPxLabel:SetText(tostring(HUD_MIN_EXTRA_PX) .. "px")

    local trackW = 128
    local thumbW = 12
    local scaleTrack = wm:CreateControl("ScryWatchHudSliderTrack", scaleControls, CT_BACKDROP)
    scaleTrack:SetDimensions(trackW, 8)
    scaleTrack:SetAnchor(LEFT, minPxLabel, RIGHT, 4, 0)
    scaleTrack:SetCenterColor(0.16, 0.16, 0.19, 0.95)
    scaleTrack:SetEdgeColor(0.55, 0.50, 0.36, 0.90)
    scaleTrack:SetEdgeTexture("", 1, 1, 1, 0)
    scaleTrack:SetDrawTier(DT_HIGH)
    scaleTrack:SetDrawLayer(DL_OVERLAY)
    scaleTrack:SetDrawLevel(296)
    scaleTrack:SetMouseEnabled(true)

    local scaleThumb = wm:CreateControl("ScryWatchHudSliderThumb", scaleTrack, CT_TEXTURE)
    scaleThumb:SetDimensions(thumbW, 14)
    scaleThumb:SetAnchor(LEFT, scaleTrack, LEFT, 0, 0)
    scaleThumb:SetColor(0.95, 0.82, 0.34, 1.0)
    scaleThumb:SetDrawTier(DT_HIGH)
    scaleThumb:SetDrawLayer(DL_OVERLAY)
    scaleThumb:SetDrawLevel(298)
    scaleThumb:SetMouseEnabled(false)

    local maxPxLabel = wm:CreateControl("ScryWatchHudMaxPx", scaleControls, CT_LABEL)
    maxPxLabel:SetFont("ZoFontGame")
    maxPxLabel:SetDimensions(38, 20)
    maxPxLabel:SetAnchor(LEFT, scaleTrack, RIGHT, 6, 0)
    maxPxLabel:SetColor(0.75, 0.75, 0.78, 1.0)
    maxPxLabel:SetDrawTier(DT_HIGH)
    maxPxLabel:SetDrawLayer(DL_OVERLAY)
    maxPxLabel:SetDrawLevel(296)
    maxPxLabel:SetText("+" .. tostring(HUD_MAX_EXTRA_PX) .. "px")

    -- brighter while the mouse is over the slider (same as the Reminder slider)
    local function PaintScaleSlider(hot)
        if hot then
            scaleTrack:SetCenterColor(0.24, 0.25, 0.30, 1.0)
            scaleTrack:SetEdgeColor(1.0, 0.86, 0.38, 1.0)
            scaleThumb:SetColor(1.0, 0.92, 0.52, 1.0)
        else
            scaleTrack:SetCenterColor(0.16, 0.16, 0.19, 0.95)
            scaleTrack:SetEdgeColor(0.55, 0.50, 0.36, 0.90)
            scaleThumb:SetColor(0.95, 0.82, 0.34, 1.0)
        end
    end
    scaleTrack:SetHandler("OnMouseEnter", function()
        PaintScaleSlider(true)
    end)
    scaleTrack:SetHandler("OnMouseExit", function()
        if not self._hudScaleDragging then
            PaintScaleSlider(false)
        end
    end)
    scaleTrack:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            self:BeginHudScaleDrag(panel)
        end
    end)
    scaleTrack:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            self:StopHudScaleDrag()
            if not (type(MouseIsOver) == "function" and MouseIsOver(scaleTrack)) then
                PaintScaleSlider(false)
            end
        end
    end)

    local scrollContainer = wm:CreateControlFromVirtual("ScryWatchHudScrollContainer", panel, "ZO_ScrollContainer")
    scrollContainer:SetAnchor(TOPLEFT, panel, TOPLEFT, 10, 32)
    scrollContainer:SetDimensions(326, 190)
    scrollContainer:SetDrawTier(DT_HIGH)
    scrollContainer:SetDrawLayer(DL_OVERLAY)
    scrollContainer:SetDrawLevel(285)
    local scrollChild = GetControl(scrollContainer, "ScrollChild")

    panel:SetHandler("OnMouseDown", function(ctrl, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and not self:IsHudPositionLocked() then
            self:BeginHudDrag(ctrl)
        end
    end)
    panel:SetHandler("OnMouseUp", function(ctrl, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            local drag = self._hudDrag
            local didMove = drag and drag.moved
            self:StopHudDrag()
            if didMove and not self:IsHudPositionLocked() then
                self:SaveHudPosition(ctrl)
            end
        end
    end)

    panel.editBorder = editBorder
    panel.titleLabel = titleLabel
    panel.lockBtn = lockBtn
    panel.lockLabel = lockLabel
    panel.lockIcon = lockIcon
    panel.confirmBtn = confirmBtn
    panel.confirmLabel = confirmLabel
    panel.modeBtn = modeBtn
    panel.modeLabel = modeLabel
    panel.editBtn = editBtn
    panel.editLabel = editLabel
    panel.scaleControls = scaleControls
    panel.scaleValueLabel = scaleValueLabel
    panel.scaleTrack = scaleTrack
    panel.scaleTrackWidth = trackW
    panel.scaleThumb = scaleThumb
    panel.scaleThumbWidth = thumbW
    panel.scrollContainer = scrollContainer
    panel.scrollChild = scrollChild
    panel.rowControls = {}

    self.hudPanel = panel
    self:ApplyHudPosition(panel)
    self:UpdateHudVisuals()
    return panel
end

function SW:ApplyHudRowHoverBg(row, rowW, rowH)
    if not row then return end
    local wm = WINDOW_MANAGER
    local totalWidth = math.max(180, tonumber(rowW) or (row.GetWidth and row:GetWidth()) or 306)
    local height = math.max(20, tonumber(rowH) or (row.GetHeight and row:GetHeight()) or self:GetEffectiveHudRowHeight())
    local segW = totalWidth / ZONE_ALERT_BG_SEGMENTS
    local isHovering = not not row._hovering

    row.hoverBgSegments = row.hoverBgSegments or {}
    for sIdx = 1, ZONE_ALERT_BG_SEGMENTS do
        local seg = row.hoverBgSegments[sIdx]
        if not seg then
            seg = wm:CreateControl(row:GetName() .. "HoverBgSeg" .. sIdx, row, CT_TEXTURE)
            seg:SetDrawTier(DT_HIGH)
            seg:SetDrawLayer(DL_CONTROLS)
            seg:SetDrawLevel(312)
            seg:SetMouseEnabled(false)
            row.hoverBgSegments[sIdx] = seg
        end

        local xPos = math.floor((sIdx - 1) * segW + 0.5)
        local wPos = math.max(1, math.floor(sIdx * segW + 0.5) - xPos)
        local t = sIdx / ZONE_ALERT_BG_SEGMENTS
        local alpha = (sIdx >= ZONE_ALERT_BG_SEGMENTS) and 0 or (0.28 * math.pow(math.max(0, 1.0 - t), 1.85))
        seg._hoverAlpha = alpha

        seg:ClearAnchors()
        seg:SetAnchor(TOPLEFT, row, TOPLEFT, xPos, 0)
        seg:SetDimensions(wPos, height)
        seg:SetColor(0.90, 0.72, 0.26, alpha)
        seg:SetHidden((not isHovering) or alpha <= 0.01)
    end

    if not row.hoverAccentLine then
        local line = wm:CreateControl(row:GetName() .. "HoverAccentLine", row, CT_TEXTURE)
        line:SetDrawTier(DT_HIGH)
        line:SetDrawLayer(DL_CONTROLS)
        line:SetDrawLevel(315)
        line:SetMouseEnabled(false)
        line:SetColor(0.98, 0.82, 0.34, 0.95)
        row.hoverAccentLine = line
    end

    row.hoverAccentLine:ClearAnchors()
    row.hoverAccentLine:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 0)
    row.hoverAccentLine:SetDimensions(2, height)
    row.hoverAccentLine:SetHidden(not isHovering)
end

function SW:SetHudRowHoverVisual(row, hovering)
    if not row then return end
    row._hovering = not not hovering

    if row.hoverBgSegments then
        for _, seg in ipairs(row.hoverBgSegments) do
            if seg then
                seg:SetHidden((not row._hovering) or (seg._hoverAlpha or 0) <= 0.01)
            end
        end
    end

    if row.hoverAccentLine then
        row.hoverAccentLine:SetHidden(not row._hovering)
    end
end

function SW:EnsureHudRow(panel, idx)
    panel.rowControls = panel.rowControls or {}
    if panel.rowControls[idx] then
        return panel.rowControls[idx]
    end

    local wm = WINDOW_MANAGER
    local row = wm:CreateControl("ScryWatchHudRow" .. idx, panel.scrollChild, CT_CONTROL)
    row:SetDimensions(306, self:GetEffectiveHudRowHeight())
    row:SetDrawTier(DT_HIGH)
    row:SetDrawLayer(DL_OVERLAY)
    row:SetDrawLevel(290)
    row:SetMouseEnabled(true)

    local icon = wm:CreateControl("ScryWatchHudRowIcon" .. idx, row, CT_TEXTURE)
    icon:SetDimensions(22, 22)
    icon:SetAnchor(LEFT, row, LEFT, 6, 0)
    icon:SetDrawTier(DT_HIGH)
    icon:SetDrawLayer(DL_OVERLAY)
    icon:SetDrawLevel(295)

    local textLabel = wm:CreateControl("ScryWatchHudRowText" .. idx, row, CT_LABEL)
    textLabel:SetFont("ZoFontWinH4")
    textLabel:SetAnchor(LEFT, icon, RIGHT, 8, 0)
    textLabel:SetMaxLineCount(1)
    textLabel:SetDrawTier(DT_HIGH)
    textLabel:SetDrawLayer(DL_OVERLAY)
    textLabel:SetDrawLevel(295)

    row:SetHandler("OnMouseEnter", function(ctrl)
        self:SetHudRowHoverVisual(ctrl, true)
    end)

    row:SetHandler("OnMouseExit", function(ctrl)
        self:SetHudRowHoverVisual(ctrl, false)
    end)

    row:SetHandler("OnMouseUp", function(ctrl, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
            if self._hudDrag and self._hudDrag.moved then return end
            self:TryScryFromHudEntry(ctrl.entryData)
        end
    end)

    row.icon = icon
    row.textLabel = textLabel
    panel.rowControls[idx] = row
    return row
end

function SW:RefreshHudList()
    local panel = self:EnsureHudPanel()
    local items = self:CollectHudLeadItems()
    local rowH = self:GetEffectiveHudRowHeight()
    local iconSize = math.max(16, math.min(30, rowH - 6))
    local startY = self.hudEditMode and 60 or 32
    local maxRowW = 306
    local iconPad, textGap, endPad = 6, 8, 14
    local maxTextW = maxRowW - (iconPad + iconSize + textGap + endPad)

    for _, r in ipairs(panel.rowControls or {}) do
        self:SetHudRowHoverVisual(r, false)
        r:SetHidden(true)
    end

    -- pass 1: texts, and how wide every row really needs to be (a long name ends with "...")
    local needed = {}
    local widest = 0
    for idx, entry in ipairs(items) do
        local row = self:EnsureHudRow(panel, idx)
        row.entryData = entry

        row.icon:SetDimensions(iconSize, iconSize)
        row.icon:SetTexture(entry.icon or PIECE_UNKNOWN_TEX)

        row.textLabel:SetWidth(maxTextW)
        if type(row.textLabel.SetWrapMode) == "function" and TEXT_WRAP_MODE_ELLIPSIS then
            row.textLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        end
        local nameHex = RGBToHex(entry.r, entry.g, entry.b)
        row.textLabel:SetText(string.format("%s%s|r", nameHex, tostring(entry.name)))

        local tw = row.textLabel.GetTextWidth and row.textLabel:GetTextWidth() or maxTextW
        if type(tw) ~= "number" then tw = maxTextW end
        tw = math.min(maxTextW, math.max(10, tw))
        needed[idx] = iconPad + iconSize + textGap + tw + endPad
        widest = math.max(widest, needed[idx])
    end
    local minRowW = self.hudEditMode and 306 or 190
    local rowW = math.max(minRowW, math.min(maxRowW, math.ceil(widest)))

    -- pass 2: positions and backgrounds
    for idx in ipairs(items) do
        local row = panel.rowControls[idx]
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, panel.scrollChild, TOPLEFT, 0, (idx - 1) * (rowH + HUD_ROW_GAP))
        row:SetDimensions(rowW, rowH)
        self:ApplyRowHorizontalFadeBg(row, needed[idx], rowW)
        self:ApplyHudRowHoverBg(row, rowW, rowH)
        row:SetHidden(false)
    end

    local visibleCount = math.min(HUD_VISIBLE_ROWS, math.max(1, #items))
    local scrollH = visibleCount * (rowH + HUD_ROW_GAP)
    panel.scrollContainer:ClearAnchors()
    panel.scrollContainer:SetAnchor(TOPLEFT, panel, TOPLEFT, 10, startY)
    panel.scrollContainer:SetDimensions(rowW + 20, scrollH)
    panel.scrollChild:SetDimensions(rowW, math.max(scrollH, #items * (rowH + HUD_ROW_GAP)))
    panel:SetDimensions(rowW + 40, startY + scrollH + 10)

    if type(ZO_Scroll_UpdateScrollBar) == "function" then
        ZO_Scroll_UpdateScrollBar(panel.scrollContainer)
    end
    self:UpdateHudVisuals()
    if self._hudCodexOpen then
        self:ApplyHudPosition(panel)
    end
end

function SW:FinishHudEditMode()
    if not self.hudEditMode then return end
    if self.hudPanel and not self:IsHudPositionLocked() then
        self:SaveHudPosition(self.hudPanel)
    end
    self.hudEditMode = false
    self:StopHudDrag()
    self:StopHudScaleDrag()
    self:SetEditModeBackgroundLock(false)
    if self:IsHudModeActive() then
        self:EnsureHudPanel():SetHidden(false)
        self:RefreshHudList()
    end
end

function SW:SetHudModeActive(active, editMode)
    if self.sv then
        self.sv.hudModeActive = not not active
    end
    self.hudEditMode = not not (active and editMode)
    self:SetOptionsPopupOpen(false)

    if active then
        if self.hudEditMode then
            self._reopenFavoritesAfterEdit = not not (self.favoritesOnly or (self.sv and self.sv.favoritesOnly))
            self:SetEditModeBackgroundLock(true)
        else
            self:SetEditModeBackgroundLock(false)
        end
        self:EnsureHudPanel():SetHidden(false)
        self:RefreshHudList()
    else
        local wasEditMode = not not self.hudEditMode
        self.hudEditMode = false
        self:StopHudDrag()
        self:StopHudScaleDrag()
        if wasEditMode or self._editInteractionLocked then
            self:SetEditModeBackgroundLock(false)
        end
        if self.hudPanel then
            self.hudPanel:SetHidden(true)
        end
    end
end

-- Set notifications have their own editor and saved settings; the Reminder is not changed.
function SW:ApplySetNotificationPosition(banner, editing)
    banner:ClearAnchors()
    local pos = self.sv and self.sv.setNotificationPosition
    if type(pos) == "table" and type(pos.x) == "number" and type(pos.y) == "number" then
        banner:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos.x, math.max(0, pos.y - (editing and 66 or 0)))
    else
        banner:SetAnchor(TOP, GuiRoot, TOP, 0, editing and 82 or 148)
    end
end

function SW:SaveSetNotificationPosition()
    local banner = self.setNotificationBanner
    if not banner or not self.sv then return end
    local left, top = banner:GetLeft(), banner:GetTop()
    if type(left) ~= "number" or type(top) ~= "number" then return end
    local screenW, screenH = GuiRoot:GetDimensions()
    local x = math.max(0, math.min(math.max(0, screenW - banner:GetWidth()), left))
    local y = math.max(0, math.min(math.max(0, screenH - 70), top + 66))
    self.sv.setNotificationPosition = { x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
end

function SW:StopSetNotificationDrag()
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_SetNotificationDrag")
    self._setNotificationDrag = nil
end

function SW:StopSetNotificationDurationDrag()
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_SetNotificationDurationDrag")
    self._setNotificationDurationDragging = false
    local banner = self.setNotificationBanner
    if banner and banner.durationSliderTrack and banner.durationSliderThumb
        and not (type(MouseIsOver) == "function" and MouseIsOver(banner.durationSliderTrack)) then
        banner.durationSliderTrack:SetCenterColor(0.16, 0.16, 0.19, 0.95)
        banner.durationSliderTrack:SetEdgeColor(0.55, 0.50, 0.36, 0.90)
        banner.durationSliderThumb:SetColor(0.95, 0.82, 0.34, 1.0)
    end
end

function SW:BeginSetNotificationDurationDrag(banner)
    if not self.setNotificationEditMode or not banner or not banner.durationSliderTrack then return end
    self:StopSetNotificationDurationDrag()
    self._setNotificationDurationDragging = true
    local track = banner.durationSliderTrack
    local trackWidth = banner.durationSliderTrackWidth
    local thumbWidth = banner.durationSliderThumbWidth
    local usableWidth = trackWidth - thumbWidth
    local function UpdateFromMouse()
        local left = track:GetLeft()
        local mouseX = self:ReadMousePosition(track)
        if type(left) ~= "number" or type(mouseX) ~= "number" then return end
        local offset = math.max(0, math.min(usableWidth, mouseX - left - thumbWidth * 0.5))
        local seconds = ZONE_ALERT_MIN_DURATION_SEC
            + offset / usableWidth * (ZONE_ALERT_MAX_DURATION_SEC - ZONE_ALERT_MIN_DURATION_SEC)
        self.sv.setNotificationDurationSec = math.floor(seconds + 0.5)
        self:UpdateSetNotificationEditor()
    end
    UpdateFromMouse()
    EVENT_MANAGER:RegisterForUpdate(SW.name .. "_SetNotificationDurationDrag", 15,
        SafeHandler("SetNotificationDurationDrag", function()
            if not self.setNotificationEditMode or not self._setNotificationDurationDragging
                or (type(IsMouseButtonDown) == "function" and not IsMouseButtonDown(MOUSE_BUTTON_INDEX_LEFT)) then
                self:StopSetNotificationDurationDrag()
                return
            end
            UpdateFromMouse()
        end))
end

function SW:BeginSetNotificationDrag(banner)
    if not self.setNotificationEditMode or self.sv.setNotificationLocked then return end
    local mx, my = self:ReadMousePosition(banner)
    local left, top = banner:GetLeft(), banner:GetTop()
    if type(mx) ~= "number" or type(my) ~= "number" or type(left) ~= "number" or type(top) ~= "number" then return end
    self:StopSetNotificationDrag()
    self._setNotificationDrag = { mx = mx, my = my, left = left, top = top, moved = false }
    EVENT_MANAGER:RegisterForUpdate(SW.name .. "_SetNotificationDrag", 10, SafeHandler("SetNotificationDrag", function()
        local drag = self._setNotificationDrag
        if not drag or not self.setNotificationEditMode or self.sv.setNotificationLocked then
            self:StopSetNotificationDrag()
            return
        end
        if type(IsMouseButtonDown) == "function" and not IsMouseButtonDown(MOUSE_BUTTON_INDEX_LEFT) then
            if drag.moved then self:SaveSetNotificationPosition() end
            self:StopSetNotificationDrag()
            return
        end
        local x, y = self:ReadMousePosition(banner)
        if type(x) ~= "number" or type(y) ~= "number" then return end
        local dx, dy = x - drag.mx, y - drag.my
        if math.abs(dx) >= DRAG_THRESHOLD_PX or math.abs(dy) >= DRAG_THRESHOLD_PX then
            drag.moved = true
        end
        if drag.moved then
            banner:ClearAnchors()
            banner:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, drag.left + dx, drag.top + dy)
        end
    end))
end

function SW:UpdateSetNotificationEditor()
    local banner = self.setNotificationBanner
    if not banner then return end
    local editing = not not self.setNotificationEditMode
    banner.editBorder:SetHidden(not editing)
    banner.editBadge:SetHidden(not editing)
    banner.editor:SetHidden(not editing)
    banner:SetMouseEnabled(true)
    if editing then
        local enabled = self.sv.setNotificationEnabled ~= false
        local enabledHover = banner.enabledBtn.hovering
        banner.enabledLabel:SetText(enabled
            and (enabledHover and "|cB2FFBE[Enabled]|r" or "|c6BC478[Enabled]|r")
            or (enabledHover and "|cFFA0A0[Disabled]|r" or "|cD46A6A[Disabled]|r"))
        banner.confirmLabel:SetText(banner.confirmBtn.hovering and "|cB2FFBE[Confirm]|r" or "|c6BC478[Confirm]|r")
        self:UpdateLockIcon(banner.lockIcon, self.sv.setNotificationLocked, banner.lockBtn.hovering, true)
        banner.durationLabel:SetText(string.format("Duration: %ds", self.sv.setNotificationDurationSec))
        self:UpdateDurationSliderThumbFromValue(banner, self.sv.setNotificationDurationSec)
    end
end

function SW:EnsureSetNotificationBanner()
    if self.setNotificationBanner then return self.setNotificationBanner end
    local wm = WINDOW_MANAGER
    local banner = wm:CreateControl("ScryWatchSetNotification", GuiRoot, CT_TOPLEVELCONTROL)
    banner:SetDimensions(400, 136)
    banner:SetDrawTier(DT_HIGH)
    banner:SetDrawLayer(DL_OVERLAY)
    banner:SetDrawLevel(300)
    banner:SetHidden(true)

    local border = wm:CreateControl("ScryWatchSetNotificationEditBorder", banner, CT_BACKDROP)
    border:SetAnchorFill(banner)
    border:SetCenterColor(0.05, 0.06, 0.08, 0.82)
    border:SetEdgeColor(0.88, 0.74, 0.28, 0.92)
    border:SetEdgeTexture("", 1, 1, 1, 0)
    border:SetDrawTier(DT_HIGH)
    border:SetDrawLayer(DL_BACKGROUND)
    border:SetDrawLevel(1)
    border:SetMouseEnabled(false)
    banner.editBorder = border

    local editBadge = wm:CreateControl("ScryWatchSetNotificationEditBadge", banner, CT_LABEL)
    editBadge:SetFont("ZoFontGameBold")
    editBadge:SetAnchor(BOTTOM, banner, TOP, 0, -2)
    editBadge:SetColor(1.0, 0.82, 0.28, 1.0)
    editBadge:SetDrawTier(DT_HIGH)
    editBadge:SetDrawLayer(DL_OVERLAY)
    editBadge:SetDrawLevel(315)
    editBadge:SetText("[EDIT MODE]")
    editBadge:SetHidden(true)
    banner.editBadge = editBadge

    local editor = wm:CreateControl("ScryWatchSetNotificationEditor", banner, CT_CONTROL)
    editor:SetAnchor(TOPLEFT, banner, TOPLEFT, 10, 5)
    editor:SetDimensions(380, 56)
    editor:SetDrawTier(DT_HIGH)
    editor:SetDrawLayer(DL_OVERLAY)
    editor:SetDrawLevel(325)
    banner.editor = editor

    local title = wm:CreateControl("ScryWatchSetNotificationEditorTitle", editor, CT_LABEL)
    title:SetAnchor(TOPLEFT, editor, TOPLEFT, 0, 0)
    title:SetFont("ZoFontGameBold")
    title:SetText("|cF2D585Set Notification|r")
    title:SetDrawTier(DT_HIGH)
    title:SetDrawLayer(DL_OVERLAY)
    title:SetDrawLevel(326)

    local function MakeButton(name, text, width, callback, tooltip)
        local btn = wm:CreateControl("ScryWatchSetNotification" .. name, editor, CT_CONTROL)
        btn:SetDimensions(width, 22)
        btn:SetDrawTier(DT_HIGH)
        btn:SetDrawLayer(DL_OVERLAY)
        btn:SetDrawLevel(327)
        btn:SetMouseEnabled(true)
        local label = wm:CreateControl("ScryWatchSetNotification" .. name .. "Label", btn, CT_LABEL)
        label:SetAnchor(LEFT, btn, LEFT, 0, 0)
        label:SetFont("ZoFontGameBold")
        label:SetText(text)
        label:SetDrawTier(DT_HIGH)
        label:SetDrawLayer(DL_OVERLAY)
        label:SetDrawLevel(328)
        btn:SetHandler("OnMouseEnter", function()
            btn.hovering = true
            self:UpdateSetNotificationEditor()
            self:ShowInfoTooltip(btn, tooltip, "below")
        end)
        btn:SetHandler("OnMouseExit", function()
            btn.hovering = false
            self:UpdateSetNotificationEditor()
            self:HideInfoTooltip()
        end)
        btn:SetHandler("OnMouseUp", SafeHandler("SetNotification" .. name, function(_, button, inside)
            if button == MOUSE_BUTTON_INDEX_LEFT and inside then
                self:HideInfoTooltip()
                callback()
            end
        end))
        return btn, label
    end

    local enabledBtn, enabledLabel = MakeButton("Enabled", "[Enabled]", 82, function()
        self.sv.setNotificationEnabled = self.sv.setNotificationEnabled == false
        self:UpdateSetNotificationEditor()
    end, "Turns set notifications on or off.")
    enabledBtn:SetAnchor(LEFT, title, RIGHT, 6, 0)
    banner.enabledBtn, banner.enabledLabel = enabledBtn, enabledLabel

    local confirmBtn, confirmLabel = MakeButton("Confirm", "[Confirm]", 74, function()
        self:CloseSetNotification()
    end, "Closes the preview and keeps these settings.")
    confirmBtn:SetAnchor(LEFT, enabledLabel, RIGHT, 6, 0)
    banner.confirmBtn, banner.confirmLabel = confirmBtn, confirmLabel

    local lockBtn = wm:CreateControl("ScryWatchSetNotificationLock", editor, CT_CONTROL)
    lockBtn:SetDimensions(16, 22)
    lockBtn:SetAnchor(TOPRIGHT, editor, TOPRIGHT, 0, 0)
    lockBtn:SetDrawTier(DT_HIGH)
    lockBtn:SetDrawLayer(DL_OVERLAY)
    lockBtn:SetDrawLevel(327)
    lockBtn:SetMouseEnabled(true)
    banner.lockBtn = lockBtn
    banner.lockIcon = self:CreateLockIcon(lockBtn, "ScryWatchSetNotificationLockIcon", 328)
    lockBtn:SetHandler("OnMouseEnter", function()
        lockBtn.hovering = true
        self:UpdateSetNotificationEditor()
        local text = self.sv.setNotificationLocked
            and "Position locked. Click to unlock, then drag the notification to move it."
            or "Position unlocked. Drag the notification to move it, click to lock."
        self:ShowInfoTooltip(lockBtn, text, "below")
    end)
    lockBtn:SetHandler("OnMouseExit", function()
        lockBtn.hovering = false
        self:UpdateSetNotificationEditor()
        self:HideInfoTooltip()
    end)
    lockBtn:SetHandler("OnMouseUp", SafeHandler("SetNotificationLock", function(_, button, inside)
        if button ~= MOUSE_BUTTON_INDEX_LEFT or not inside then return end
        if self._setNotificationDrag and self._setNotificationDrag.moved then
            self:SaveSetNotificationPosition()
        end
        self:StopSetNotificationDrag()
        self.sv.setNotificationLocked = not self.sv.setNotificationLocked
        self:UpdateSetNotificationEditor()
        self:HideInfoTooltip()
    end))

    banner.durationLabel = wm:CreateControl("ScryWatchSetNotificationDurationLabel", editor, CT_LABEL)
    banner.durationLabel:SetAnchor(TOPLEFT, editor, TOPLEFT, 0, 30)
    banner.durationLabel:SetDimensions(112, 20)
    banner.durationLabel:SetFont("ZoFontGame")
    banner.durationLabel:SetColor(0.92, 0.90, 0.82, 1.0)
    banner.durationLabel:SetDrawTier(DT_HIGH)
    banner.durationLabel:SetDrawLayer(DL_OVERLAY)
    banner.durationLabel:SetDrawLevel(328)

    local minSec = wm:CreateControl("ScryWatchSetNotificationMinSec", editor, CT_LABEL)
    minSec:SetDimensions(42, 20)
    minSec:SetAnchor(LEFT, banner.durationLabel, RIGHT, 4, 0)
    minSec:SetFont("ZoFontGame")
    minSec:SetColor(0.75, 0.75, 0.78, 1.0)
    minSec:SetDrawTier(DT_HIGH)
    minSec:SetDrawLayer(DL_OVERLAY)
    minSec:SetDrawLevel(328)
    minSec:SetText(tostring(ZONE_ALERT_MIN_DURATION_SEC) .. "s")

    local track = wm:CreateControl("ScryWatchSetNotificationDurationTrack", editor, CT_BACKDROP)
    track:SetDimensions(140, 8)
    track:SetAnchor(LEFT, minSec, RIGHT, 6, 0)
    track:SetCenterColor(0.16, 0.16, 0.19, 0.95)
    track:SetEdgeColor(0.55, 0.50, 0.36, 0.90)
    track:SetEdgeTexture("", 1, 1, 1, 0)
    track:SetDrawTier(DT_HIGH)
    track:SetDrawLayer(DL_OVERLAY)
    track:SetDrawLevel(328)
    track:SetMouseEnabled(true)
    local thumb = wm:CreateControl("ScryWatchSetNotificationDurationThumb", track, CT_TEXTURE)
    thumb:SetDimensions(12, 14)
    thumb:SetAnchor(LEFT, track, LEFT, 0, 0)
    thumb:SetColor(0.95, 0.82, 0.34, 1.0)
    thumb:SetDrawTier(DT_HIGH)
    thumb:SetDrawLayer(DL_OVERLAY)
    thumb:SetDrawLevel(330)
    thumb:SetMouseEnabled(false)

    local maxSec = wm:CreateControl("ScryWatchSetNotificationMaxSec", editor, CT_LABEL)
    maxSec:SetDimensions(44, 20)
    maxSec:SetAnchor(LEFT, track, RIGHT, 6, 0)
    maxSec:SetFont("ZoFontGame")
    maxSec:SetColor(0.75, 0.75, 0.78, 1.0)
    maxSec:SetDrawTier(DT_HIGH)
    maxSec:SetDrawLayer(DL_OVERLAY)
    maxSec:SetDrawLevel(328)
    maxSec:SetText(tostring(ZONE_ALERT_MAX_DURATION_SEC) .. "s")
    banner.durationSliderTrack, banner.durationSliderThumb = track, thumb
    banner.durationSliderTrackWidth, banner.durationSliderThumbWidth = 140, 12

    local function PaintDurationSlider(hovering)
        if hovering then
            track:SetCenterColor(0.24, 0.25, 0.30, 1.0)
            track:SetEdgeColor(1.0, 0.86, 0.38, 1.0)
            thumb:SetColor(1.0, 0.92, 0.52, 1.0)
        else
            track:SetCenterColor(0.16, 0.16, 0.19, 0.95)
            track:SetEdgeColor(0.55, 0.50, 0.36, 0.90)
            thumb:SetColor(0.95, 0.82, 0.34, 1.0)
        end
    end
    track:SetHandler("OnMouseEnter", function()
        PaintDurationSlider(true)
        self:ShowInfoTooltip(track, "Sets how long the set notification stays visible (5-20 seconds).", "above")
    end)
    track:SetHandler("OnMouseExit", function()
        if not self._setNotificationDurationDragging then PaintDurationSlider(false) end
        self:HideInfoTooltip()
    end)
    track:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then self:BeginSetNotificationDurationDrag(banner) end
    end)
    track:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            self:StopSetNotificationDurationDrag()
            PaintDurationSlider(type(MouseIsOver) == "function" and MouseIsOver(track))
        end
    end)

    local row = wm:CreateControl("ScryWatchSetNotificationRow", banner, CT_CONTROL)
    row:SetDimensions(380, 66)
    row:SetDrawTier(DT_HIGH)
    row:SetDrawLayer(DL_OVERLAY)
    row:SetDrawLevel(320)
    row:SetMouseEnabled(false)
    banner.row = row

    local iconFrame = wm:CreateControl("ScryWatchSetNotificationIconFrame", row, CT_BACKDROP)
    iconFrame:SetDimensions(54, 54)
    iconFrame:SetAnchor(TOPLEFT, row, TOPLEFT, 4, 6)
    iconFrame:SetCenterColor(0.05, 0.05, 0.06, 0.9)
    iconFrame:SetEdgeColor(0.72, 0.62, 0.34, 0.95)
    iconFrame:SetEdgeTexture("", 1, 1, 1, 0)
    iconFrame:SetDrawTier(DT_HIGH)
    iconFrame:SetDrawLayer(DL_OVERLAY)
    iconFrame:SetDrawLevel(324)
    local icon = wm:CreateControl("ScryWatchSetNotificationIcon", iconFrame, CT_TEXTURE)
    icon:SetDimensions(50, 50)
    icon:SetAnchor(CENTER, iconFrame, CENTER, 0, 0)
    icon:SetDrawTier(DT_HIGH)
    icon:SetDrawLayer(DL_OVERLAY)
    icon:SetDrawLevel(325)
    banner.icon = icon

    local name = wm:CreateControl("ScryWatchSetNotificationName", row, CT_LABEL)
    name:SetAnchor(TOPLEFT, row, TOPLEFT, 68, 2)
    name:SetWidth(300)
    name:SetFont("ZoFontWinH4")
    name:SetMaxLineCount(1)
    name:SetDrawTier(DT_HIGH)
    name:SetDrawLayer(DL_OVERLAY)
    name:SetDrawLevel(325)
    banner.nameLabel = name
    banner.pieces = {}

    banner:SetHandler("OnMouseDown", SafeHandler("SetNotificationMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then self:BeginSetNotificationDrag(banner) end
    end))
    banner:SetHandler("OnMouseUp", SafeHandler("SetNotificationMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            if self._setNotificationDrag and self._setNotificationDrag.moved then self:SaveSetNotificationPosition() end
            self:StopSetNotificationDrag()
        elseif button == MOUSE_BUTTON_INDEX_RIGHT and upInside and not self.setNotificationEditMode then
            self:CloseSetNotification()
        end
    end))
    self.setNotificationBanner = banner
    return banner
end

function SW:EnsureSetNotificationPiece(banner, index)
    if banner.pieces[index] then return banner.pieces[index] end
    local wm = WINDOW_MANAGER
    local slot = wm:CreateControl("ScryWatchSetNotificationPiece" .. index, banner.row, CT_BACKDROP)
    slot:SetDimensions(PIECE_SIZE, PIECE_SIZE)
    slot:SetDrawTier(DT_HIGH)
    slot:SetDrawLayer(DL_OVERLAY)
    slot:SetDrawLevel(325)
    slot:SetEdgeTexture("", 1, 1, 1, 0)
    slot:SetMouseEnabled(false)
    local icon = wm:CreateControl("ScryWatchSetNotificationPieceIcon" .. index, slot, CT_TEXTURE)
    icon:SetAnchor(CENTER, slot, CENTER, 0, 0)
    icon:SetDimensions(PIECE_SIZE - 6, PIECE_SIZE - 6)
    icon:SetDrawTier(DT_HIGH)
    icon:SetDrawLayer(DL_OVERLAY)
    icon:SetDrawLevel(326)
    slot.icon = icon
    local glow = wm:CreateControl("ScryWatchSetNotificationPieceGlow" .. index, slot, CT_TEXTURE)
    glow:SetDimensions(50, 50)
    glow:SetAnchor(CENTER, slot, CENTER, 0, 0)
    glow:SetTexture(ICON_FRAME_TEX)
    glow:SetDrawTier(DT_HIGH)
    glow:SetDrawLayer(DL_OVERLAY)
    glow:SetDrawLevel(327)
    glow:SetMouseEnabled(false)
    if type(glow.SetBlendMode) == "function" and TEX_BLEND_MODE_ADD then
        glow:SetBlendMode(TEX_BLEND_MODE_ADD)
    end
    glow:SetHidden(true)
    slot.glow = glow
    banner.pieces[index] = slot
    return slot
end

function SW:RenderSetNotification(detail, highlightedId)
    local banner = self:EnsureSetNotificationBanner()
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_SetNotificationFade")
    local editing = not not self.setNotificationEditMode
    local pieces = detail.pieces or {}
    local rows = math.max(1, math.ceil(#pieces / PIECES_PER_ROW))
    local rowHeight = math.max(66, 30 + rows * (PIECE_SIZE + PIECE_GAP))
    banner:SetDimensions(400, rowHeight + (editing and 66 or 0) + 6)
    banner.row:ClearAnchors()
    banner.row:SetAnchor(TOPLEFT, banner, TOPLEFT, 10, editing and 66 or 0)
    banner.row:SetHeight(rowHeight)
    banner.icon:SetTexture(detail.icon or PIECE_UNKNOWN_TEX)
    banner.nameLabel:SetText(RGBToHex(detail.r, detail.g, detail.b) .. tostring(detail.name) .. "|r")
    self:ApplyRowHorizontalFadeBg(banner.row, 365, 380)

    for _, slot in ipairs(banner.pieces) do slot:SetHidden(true) end
    banner.highlightedPiece = nil
    for i, piece in ipairs(pieces) do
        local slot = self:EnsureSetNotificationPiece(banner, i)
        slot:ClearAnchors()
        slot:SetAnchor(TOPLEFT, banner.row, TOPLEFT,
            68 + ((i - 1) % PIECES_PER_ROW) * (PIECE_SIZE + PIECE_GAP),
            28 + math.floor((i - 1) / PIECES_PER_ROW) * (PIECE_SIZE + PIECE_GAP))
        slot.icon:SetTexture(piece.icon or PIECE_UNKNOWN_TEX)
        local found = (piece.foundCount or 0) > 0 or piece.id == highlightedId
        local active = not not piece.hasLead
        slot.icon:SetDesaturation(found and 0 or (active and 0.35 or 1))
        slot.icon:SetColor(found and 1 or (active and 1 or 0.45),
            found and 1 or (active and 0.94 or 0.45),
            found and 1 or (active and 0.68 or 0.48),
            found and 1 or (active and 0.92 or 0.55))
        slot:SetCenterColor(0.05, 0.05, 0.06, 0.9)
        slot.glow:SetHidden(piece.id ~= highlightedId)
        if piece.id == highlightedId then
            banner.highlightedPiece = slot
            slot:SetEdgeColor(1, 0.85, 0.32, 1)
        elseif found then
            slot:SetEdgeColor(0.42, 0.77, 0.47, 0.95)
        elseif active then
            slot:SetEdgeColor(0.95, 0.78, 0.25, 0.95)
        else
            slot:SetEdgeColor(0.28, 0.28, 0.30, 0.80)
        end
        slot:SetHidden(false)
    end
    self:UpdateSetNotificationEditor()
    self:ApplySetNotificationPosition(banner, editing)
    banner:SetAlpha(1)
    banner:SetHidden(false)
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_SetNotificationGlow")
    local tick = 0
    EVENT_MANAGER:RegisterForUpdate(SW.name .. "_SetNotificationGlow", 70, SafeHandler("SetNotificationGlow", function()
        if not self.setNotificationBanner or self.setNotificationBanner:IsHidden() then
            EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_SetNotificationGlow")
            return
        end
        local slot = self.setNotificationBanner.highlightedPiece
        if slot then
            tick = tick + 1
            local glow = (math.sin(tick * 0.24) + 1) / 2
            slot:SetEdgeColor(1, 0.72 + glow * 0.28, 0.18 + glow * 0.6, 0.65 + glow * 0.35)
            slot:SetCenterColor(0.15 + glow * 0.28, 0.12 + glow * 0.22, 0.02, 0.9)
            slot.glow:SetColor(1.0, 0.82, 0.30, 0.40 + glow * 0.60)
        end
    end))
end

function SW:CloseSetNotification()
    local wasEditing = not not self.setNotificationEditMode
    if wasEditing and self._setNotificationDrag and self._setNotificationDrag.moved then
        self:SaveSetNotificationPosition()
    end
    self:StopSetNotificationDrag()
    self:StopSetNotificationDurationDrag()
    self:HideInfoTooltip()
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_SetNotificationHide")
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_SetNotificationGlow")
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_SetNotificationFade")
    self.setNotificationEditMode = false
    if self.setNotificationBanner then
        local banner = self.setNotificationBanner
        banner.enabledBtn.hovering = false
        banner.confirmBtn.hovering = false
        banner.lockBtn.hovering = false
        banner.durationSliderTrack:SetCenterColor(0.16, 0.16, 0.19, 0.95)
        banner.durationSliderTrack:SetEdgeColor(0.55, 0.50, 0.36, 0.90)
        banner.durationSliderThumb:SetColor(0.95, 0.82, 0.34, 1.0)
        banner:SetHidden(true)
    end
    if wasEditing then self:SetEditModeBackgroundLock(false) end
end

function SW:EnterSetNotificationEditMode()
    self:CloseSetNotification()
    self._reopenFavoritesAfterEdit = not not (self.favoritesOnly or (self.sv and self.sv.favoritesOnly))
    self.setNotificationEditMode = true
    local ok = SafeCall("EnterSetNotificationEdit", function()
        self:SetEditModeBackgroundLock(true)
        local detail
        for key, entry in pairs(self.sv.favorites or {}) do
            if type(entry) == "table" and entry.isSet and type(entry.id) == "number" then
                local candidate = SW_GetSetDetails(entry.id, entry.name)
                if #candidate.pieces > 0 then detail = candidate; break end
            end
        end
        if not detail then
            detail = { name = "Example Antiquity Set", icon = ResolveRealEsoIcon(1), pieces = {} }
            for i = 1, 5 do
                detail.pieces[i] = { id = i, icon = ResolveRealEsoIcon(i), foundCount = i < 3 and 1 or 0, hasLead = i == 4 }
            end
        end
        self:RenderSetNotification(detail, detail.pieces[math.min(3, #detail.pieces)].id)
    end)
    if not ok then self:CloseSetNotification() end
end

function SW:ShowSetNotification(setId, pieceId)
    if self.setNotificationEditMode or self.sv.setNotificationEnabled == false then return end
    local detail = SW_GetSetDetails(setId)
    local matched = false
    for _, piece in ipairs(detail.pieces) do
        if piece.id == pieceId then matched = true; break end
    end
    if not matched then
        if type(d) == "function" then d("[ScryWatch] Could not find the excavated piece in its set.") end
        return
    end
    self:RenderSetNotification(detail, pieceId)
    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_SetNotificationHide")
    EVENT_MANAGER:RegisterForUpdate(SW.name .. "_SetNotificationHide", self.sv.setNotificationDurationSec * 1000,
        SafeHandler("SetNotificationHide", function()
            EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_SetNotificationHide")
            local elapsed = 0
            EVENT_MANAGER:RegisterForUpdate(SW.name .. "_SetNotificationFade", 30, SafeHandler("SetNotificationFade", function()
                if self.setNotificationEditMode or not self.setNotificationBanner or self.setNotificationBanner:IsHidden() then
                    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_SetNotificationFade")
                    return
                end
                elapsed = elapsed + 30
                if elapsed >= 1500 then
                    self:CloseSetNotification()
                else
                    self.setNotificationBanner:SetAlpha(1 - elapsed / 1500)
                end
            end))
        end))
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= SW.name then return end
    EVENT_MANAGER:UnregisterForEvent(SW.name, EVENT_ADD_ON_LOADED)

    SW.sv = ZO_SavedVars:NewAccountWide("ScryWatchSavedVars", 1, nil, defaults)
    MigrateSavedVars(SW.sv)
    SW.favoritesOnly = not not SW.sv.favoritesOnly
    SW.pinFilterMode = (SW.sv.pinFilterMode == "pinned" or SW.sv.pinFilterMode == "unpinned") and SW.sv.pinFilterMode or "all"
    SW.zoneFilterMode = (type(SW.sv.zoneFilterMode) == "string" and SW.sv.zoneFilterMode ~= "") and SW.sv.zoneFilterMode or nil
    SW.sortMode = VALID_SORT_MODES[SW.sv.sortMode or ""] and SW.sv.sortMode or "default"
    SW.sv.setNotificationDurationSec = math.max(5, math.min(20, math.floor((tonumber(SW.sv.setNotificationDurationSec) or 9) + 0.5)))
    SW:SyncFavoriteOrder()

    if type(EVENT_ANTIQUITY_DIGGING_GAME_OVER) == "number"
        and type(EVENT_STOP_ANTIQUITY_DIGGING) == "number"
        and type(ANTIQUITY_DIGGING_GAME_OVER_FLAGS_VICTORY) == "number"
        and type(GetDigSpotAntiquityId) == "function"
        and type(GetAntiquitySetId) == "function" then
        EVENT_MANAGER:RegisterForEvent(SW.name .. "_SetDiggingResult", EVENT_ANTIQUITY_DIGGING_GAME_OVER,
            SafeHandler("SetDiggingResult", function(_, result)
                SW._pendingSetNotification = nil
                if result ~= ANTIQUITY_DIGGING_GAME_OVER_FLAGS_VICTORY or SW.sv.setNotificationEnabled == false then return end
                local pieceId = GetDigSpotAntiquityId()
                if type(pieceId) ~= "number" or pieceId <= 0 then return end
                local setId = GetAntiquitySetId(pieceId)
                if type(setId) == "number" and setId > 0 then
                    SW._pendingSetNotification = { setId = setId, pieceId = pieceId }
                end
            end))
        EVENT_MANAGER:RegisterForEvent(SW.name .. "_SetDiggingExit", EVENT_STOP_ANTIQUITY_DIGGING,
            SafeHandler("SetDiggingExit", function()
                local pending = SW._pendingSetNotification
                SW._pendingSetNotification = nil
                if not pending then return end
                local generation = SW._setNotificationGeneration or 0
                zo_callLater(SafeHandler("SetDiggingExitDelay", function()
                    if generation == (SW._setNotificationGeneration or 0) then
                        SW:ShowSetNotification(pending.setId, pending.pieceId)
                    end
                end), 300)
            end))
    elseif type(d) == "function" then
        d("[ScryWatch] Set Notification cannot detect excavation: required game API is unavailable.")
    end

    EVENT_MANAGER:RegisterForEvent(SW.name .. "_PlayerActivated", EVENT_PLAYER_ACTIVATED, SafeHandler("PlayerActivated", function()
        zo_callLater(SafeHandler("ZoneAlertFirst", function()
            SW._currentTrackedZoneNorm = NormalizeZoneCompareName(GetCurrentPlayerZoneName())
            SW:ShowZoneAlertForCurrentZone()
        end), ZONE_ALERT_FIRST_DELAY_MS)

        zo_callLater(SafeHandler("ZoneAlertRetry", function()
            if not SW.reminderEditMode and SW.zoneAlertBanner and not SW.zoneAlertBanner:IsHidden() then
                SW:ShowZoneAlertForCurrentZone()
            end
        end), ZONE_ALERT_RETRY_DELAY_MS)

        if SW:IsHudModeActive() then
            SW:EnsureHudPanel():SetHidden(false)
            SW:RefreshHudList()
        end
    end))

    if type(EVENT_ANTIQUITY_LEAD_ACQUIRED) == "number" then
        EVENT_MANAGER:RegisterForEvent(SW.name .. "_LeadAcquired", EVENT_ANTIQUITY_LEAD_ACQUIRED, SafeHandler("LeadAcquired", function(_, antiquityId)
            zo_callLater(SafeHandler("LeadAcquiredDelay", function()
                SW:ShowNewLeadAlert(antiquityId)
                if SW.hudPanel and not SW.hudPanel:IsHidden() then
                    SW:RefreshHudList()
                end
            end), 150)
        end))
    end

    -- Zone changes fire an event, so there is no need to poll every 2 seconds.
    EVENT_MANAGER:RegisterForEvent(SW.name .. "_ZoneChanged", EVENT_ZONE_CHANGED, SafeHandler("ZoneChanged", function()
        zo_callLater(SafeHandler("ZoneChangedCheck", function()
            SW:CheckPlayerZoneChange()
        end), ZONE_EVENT_DELAY_MS)
    end))

    -- Very slow safety net in case an event is ever missed.
    EVENT_MANAGER:RegisterForUpdate(SW.name .. "_ZoneWatch", ZONE_FALLBACK_POLL_MS, SafeHandler("ZoneWatch", function()
        SW:CheckPlayerZoneChange()
    end))

    -- If the player leaves the world (logout, reload, disconnect) while the
    -- reminder editor is open, always release the movement/camera lock.
    EVENT_MANAGER:RegisterForEvent(SW.name .. "_PlayerDeactivated", EVENT_PLAYER_DEACTIVATED, SafeHandler("PlayerDeactivated", function()
        SW:BlurSearchBox()
        SW._pendingSetNotification = nil
        SW._setNotificationGeneration = (SW._setNotificationGeneration or 0) + 1
        SW:CloseSetNotification()
        if SW.reminderEditMode then
            SW:HideZoneAlertBanner()
        end
        if SW.hudEditMode then
            SW:FinishHudEditMode()
        end
        if SW._editInteractionLocked then
            SW:SetEditModeWorldInteractionLocked(false)
        end
    end))

    local root = FindCodexRoot()
    if root then
        root:SetHandler("OnEffectivelyShown", SafeHandler("OnEffectivelyShown", function()
            SW:UpdateHudForCodexState(true)
            if SW._suppressCodexHooks or SW.reminderEditMode then
                return
            end
            SW:EnforcePersistedFavoritesOnCodexOpen()
            if not SW.favoritesOnly then
                SW:AttachToCodex()
                SW:RefreshFavoritesView()
            end

            EVENT_MANAGER:RegisterForUpdate(SW.name .. "_ScanRows", 500, SafeHandler("ScanRows", function()
                local curRoot = FindCodexRoot()
                if SW._suppressCodexHooks or SW.reminderEditMode then
                    return
                end
                if not curRoot or curRoot:IsHidden() then
                    EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_ScanRows")
                    SW:SetOptionsPopupOpen(false)
                    SW:HideAntiquityTooltip()
                    SW:UpdateCurrentZoneHeaderVisibility(curRoot, false)
                    SW:SetRightBackgroundVisible(false)
                    return
                end
                SW:SetRightBackgroundVisible(true)
                SW:UpdateCurrentZoneHeaderVisibility(curRoot, SW.favoritesOnly)
                if not SW.favoritesOnly then
                    SW:SyncEmptyListLabelsVisibility(curRoot)
                end
                SW:HookListControls(curRoot)
            end))
        end))

        root:SetHandler("OnEffectivelyHidden", SafeHandler("OnEffectivelyHidden", function()
            SW:UpdateHudForCodexState(false)
            if SW._suppressCodexHooks or SW.reminderEditMode then return end
            SW._restoringFavoritesOnOpen = false
            SW.dragState = nil
            SW:StopDragTracking()
            SW:SetOptionsPopupOpen(false)
            SW:BlurSearchBox()
            if SW.sv then
                SW.sv.favoritesOnly = not not SW.favoritesOnly
                SW:SyncFavoriteOrder()
            end
            EVENT_MANAGER:UnregisterForUpdate(SW.name .. "_ScanRows")
            SW:HideAntiquityTooltip()
            SW:UpdateCurrentZoneHeaderVisibility(root, false)
            SW:SetRightBackgroundVisible(false)
        end))

        if not root:IsHidden() and not SW.reminderEditMode then
            SW:EnforcePersistedFavoritesOnCodexOpen()
            if not SW.favoritesOnly then
                SW:AttachToCodex()
            end
        end
    end
end

EVENT_MANAGER:RegisterForEvent(SW.name, EVENT_ADD_ON_LOADED, SafeHandler("OnAddOnLoaded", OnAddOnLoaded))
