-- Fury's Quality of Life - Group finder window (2026.12.20.01)
-- Albert 2026-12-20: "give me the works", fit to QoL and Fury's theme. Idea from GroupFinder+ by
-- @Atharti (credited on the ESOUI page only). Our own code, written from the game's own API.
--
-- A tiny window on the HUD that lists the game's group finder listings as they post, so you can
-- join without opening the group finder. No title bar, no backdrop: a top row of icons (category,
-- Normal/Veteran, your role, groups found, role column heads) and one 18 px row per group.
-- Double-click a row to apply (the game's own apply dialog), right-click for more.
--
-- The search is the game's own: the same filter and the same search manager the game's Group
-- Finder uses (nothing of the game's is hooked). While the game's Group Finder is open we leave the
-- search alone; when it closes we put our category back and search again.
-- Off means off: nothing is made or registered until the switch is first turned on.

local QOL = FurysQualityOfLife

local NAME = QOL.name .. "GroupFinder"
local ROW_H = 18
local ICON = 16
local FONT = LibFury.FONT_13
local TITLE_MAX = 210            -- widest a title may be before it is cut
local SEARCH_EVERY_MS = 30000    -- a fresh search this often while the window is up (live updates come between)
local TOAST_MS = 20000           -- how long a watch-list pop-up stays
local JOIN_WINDOW_S = 900        -- a group joined this long after applying counts as "joined from the group finder"
local BLINK_S = 1.2

local ROLES = { LFG_ROLE_TANK, LFG_ROLE_HEAL, LFG_ROLE_DPS }
local ROLE_COLOR = { [LFG_ROLE_TANK] = "5CC2FF", [LFG_ROLE_HEAL] = "5EE6A0", [LFG_ROLE_DPS] = "F09A5C" }
local DIM = "6E6A96"
local ROLE_ICON = {
    [LFG_ROLE_TANK] = "EsoUI/Art/LFG/LFG_icon_tank.dds",
    [LFG_ROLE_HEAL] = "EsoUI/Art/LFG/LFG_icon_healer.dds",
    [LFG_ROLE_DPS] = "EsoUI/Art/LFG/LFG_icon_dps.dds",
}

-- The game's own art for each category (its keyboard Group Finder has no per-category icons, so
-- these are the journal's quest-type icons, the same art the game uses for these kinds of places).
local CATEGORY_ICON = {
    [GROUP_FINDER_CATEGORY_ADVENTURE_ZONE] = "EsoUI/Art/Journal/journal_Quest_AdventureZone.dds",
    [GROUP_FINDER_CATEGORY_ARENA] = "EsoUI/Art/Icons/mapKey/mapKey_solo_dungeon.dds",
    [GROUP_FINDER_CATEGORY_CUSTOM] = "EsoUI/Art/LFG/LFG_indexIcon_groupFinder_up.dds",
    [GROUP_FINDER_CATEGORY_DUNGEON] = "EsoUI/Art/Journal/journal_Quest_Dungeon.dds",
    [GROUP_FINDER_CATEGORY_ENDLESS_DUNGEON] = "EsoUI/Art/Journal/journal_Quest_EndlessDungeon.dds",
    [GROUP_FINDER_CATEGORY_PVP] = "EsoUI/Art/Battlegrounds/Gamepad/gp_battlegrounds_tabIcon_deathmatch.dds",
    [GROUP_FINDER_CATEGORY_TRIAL] = "EsoUI/Art/Journal/journal_Quest_Trial.dds",
    [GROUP_FINDER_CATEGORY_ZONE] = "EsoUI/Art/Journal/journal_Quest_ZoneStory.dds",
}
local CATEGORY_FALLBACK = "EsoUI/Art/LFG/LFG_indexIcon_groupFinder_up.dds"
local NORMAL_ICON = "EsoUI/Art/LFG/LFG_normalDungeon_up.dds"
local VETERAN_ICON = "EsoUI/Art/LFG/LFG_veteranDungeon_up.dds"
local PLEDGE_ICON = "EsoUI/Art/Journal/journal_Quest_Repeat.dds"
local STICKER_ICON = "EsoUI/Art/Collections/collections_tabIcon_itemSets_up.dds"

-- Short codes the initials would get wrong (English names; other languages use initials).
local SHORT = {
    ["cloudrest"] = "CR", ["sunspire"] = "SS", ["rockgrove"] = "RG", ["dreadsail reef"] = "DSR",
    ["kyne's aegis"] = "KA", ["sanity's edge"] = "SE", ["lucent citadel"] = "LC", ["ossein cage"] = "OC",
    ["dragonstar arena"] = "DSA", ["blackrose prison"] = "BRP", ["maelstrom arena"] = "MA",
    ["vateshran hollows"] = "VH",
}
local ROMAN = { i = "1", ii = "2", iii = "3", iv = "4" }

local S                      -- QOL.SV()
local win                    -- the window, made the first time it is needed
local fragment
local active = false         -- events, callbacks and the search timer are in place
local paused = false         -- the game's own Group Finder is open: hands off the search
local rows = {}              -- shown listings (data tables)
local seen = {}              -- listing key -> true, per category, for the watch list
local seenReady = false      -- the first search of a category fills `seen` without alerts
local hiddenNow = {}         -- "Hide this listing", until the next reload
local lastApply = 0
local stickerCache, stickerAt = nil, 0

------------------------------------------------------------------------------
-- Small helpers
------------------------------------------------------------------------------
local function Text(id, ...)
    if select("#", ...) > 0 then return zo_strformat(GetString(id), ...) end
    return GetString(id)
end

local function HasDifficulty(category)
    return category == GROUP_FINDER_CATEGORY_DUNGEON or category == GROUP_FINDER_CATEGORY_ARENA or category == GROUP_FINDER_CATEGORY_TRIAL
end

local function CategoryName(category)
    return GetString("SI_GROUPFINDERCATEGORY", category)
end

-- Categories in the drop-down: the game's, A-Z, without the ones ticked off in the settings.
local function Categories()
    local list = {}
    for category = GROUP_FINDER_CATEGORY_ITERATION_BEGIN, GROUP_FINDER_CATEGORY_ITERATION_END do
        if not S.gfSkipCat[category] then list[#list + 1] = category end
    end
    table.sort(list, function(a, b) return CategoryName(a) < CategoryName(b) end)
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
            if lower == word and #word <= 3 then first = zo_strlower(first) end   -- "of" in Halls of Fabrication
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

local function HasWord(text, words)
    for _, word in ipairs(words) do
        if string.find(word, "[\128-\255]") then
            if string.find(text, word, 1, true) then return true end
        else
            local escaped = string.gsub(word, "[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
            if string.find(text, "%f[%w]" .. escaped .. "%f[%W]") then return true end
        end
    end
    return false
end

local function WordList()
    return S.gfWordList or GetString(SI_FURYSQUALITYOFLIFE_GF_WORDS_DEFAULT)
end

local function WhisperTemplate()
    return S.gfWhisperText or GetString(SI_FURYSQUALITYOFLIFE_GF_WHISPER_DEFAULT)
end

local function MyCP()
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

------------------------------------------------------------------------------
-- Reading the listings
------------------------------------------------------------------------------
local function ReadListing(i)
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
    for _, role in ipairs(ROLES) do
        local want, have = GetGroupFinderSearchListingRoleStatusCount(i, role)
        d.roles[role] = { want = want, have = have }
    end
    if DoesGroupFinderSearchListingRequireChampion(i) then d.needsCP = GetGroupFinderSearchListingChampionPointsByIndex(i) end
    d.key = d.leader .. "\t" .. d.title
    d.short = ShortCode(d.place)
    d.lowCP = d.needsCP > MyCP()
    d.joined = InMyGroup(d.leader)
    local words = zo_strlower(d.title .. " " .. d.desc)
    d.lastBoss = HasWord(words, Words(GetString(SI_FURYSQUALITYOFLIFE_GF_LAST_BOSS_WORDS)))
    d.filtered = S.gfWords and HasWord(words, Words(WordList()))
    if S.gfMarks and d.category == GROUP_FINDER_CATEGORY_DUNGEON and d.place ~= "" then
        d.pledge = IsPledge(d.place)
        local sets = QOL.StickerbookMissing(d.place, StickerSets())
        d.sticker = sets and (sets.normal > 0 or (S.gfVet and sets.helms > 0)) or false
    end
    return d
end

local function Shows(d)
    if d.joined or d.applied then return true end   -- your own group and your application always show
    if hiddenNow[d.key] then return false end
    if S.gfBlacklist[d.leader] or IsIgnored(d.leader) then return false end
    if d.place ~= "" and S.gfHidden[d.place] then return false end
    if d.filtered then return false end
    if S.gfHideCP and d.lowCP then return false end
    return true
end

------------------------------------------------------------------------------
-- Applying, whispering
------------------------------------------------------------------------------
local function Current(d)
    -- Listing numbers change with each search: make sure the row still means the same group.
    if d.index <= GetGroupFinderSearchNumListings() and GetGroupFinderSearchListingLeaderDisplayNameByIndex(d.index) == d.leader then
        return true
    end
    ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.GENERAL_ALERT_ERROR, GetString("SI_GROUPFINDERACTIONRESULT", GROUP_FINDER_ACTION_RESULT_FAILED_LISTING_NOT_AVAILABLE))
    return false
end

local function Apply(d)
    if not Current(d) then return end
    local result = GetGroupFinderSearchListingJoinabilityResult(d.index)
    if result ~= GROUP_FINDER_ACTION_RESULT_SUCCESS then
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.GENERAL_ALERT_ERROR, GetString("SI_GROUPFINDERACTIONRESULT", result))
        return
    end
    lastApply = GetFrameTimeSeconds()
    -- Auto-accept groups with no invite code join at once, unless you are in a group (the game's
    -- dialog says what happens to it). Everything else gets the game's own apply dialog.
    if d.auto and not d.code and not IsUnitGrouped("player") then
        result = RequestApplyToGroupListing(d.index, "")
        if result ~= GROUP_FINDER_ACTION_RESULT_SUCCESS then
            ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.GENERAL_ALERT_ERROR, GetString("SI_GROUPFINDERACTIONRESULT", result))
        end
        return
    end
    ZO_Dialogs_ShowPlatformDialog("GROUP_FINDER_APPLICATION_KEYBOARD", ZO_GroupListingSearchData:New(d.index))
end

local function Whisper(d)
    local role = GetString("SI_LFGROLE", GetSelectedLFGRole())
    local code = d.short ~= "" and d.short or d.place
    if HasDifficulty(d.category) and S.gfVet then code = "v" .. code end
    local text = WhisperTemplate()
    -- function replacements: a "%" in a title is plain text, never a pattern code
    text = string.gsub(text, "{role}", function() return role end)
    text = string.gsub(text, "{cp}", tostring(MyCP()))
    text = string.gsub(text, "{short}", function() return code end)
    text = string.gsub(text, "{title}", function() return d.title end)
    StartChatInput(text, CHAT_CHANNEL_WHISPER, d.leader)
end

------------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------------
local Refresh, Search, ApplyFilter, Paint  -- below

local function Label(parent, color)
    local label = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    label:SetFont(QOL.Theme.Font(FONT))
    label:SetColor(ZO_ColorDef:New(color or "ECEAF8"):UnpackRGBA())
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetHeight(ROW_H)
    return label
end

local function Icon(parent, texture, size)
    local icon = WINDOW_MANAGER:CreateControl(nil, parent, CT_TEXTURE)
    icon:SetDimensions(size or ICON, size or ICON)
    icon:SetTexture(texture)
    icon:SetMouseEnabled(true)
    icon:SetDrawLevel(2)
    return icon
end

local function Hover(control)
    control:SetHandler("OnMouseEnter", function() control:SetAlpha(1) end, "FuryHover")
    control:SetHandler("OnMouseExit", function() control:SetAlpha(0.85) end, "FuryHover")
    control:SetAlpha(0.85)
end

-- Where the window sits: a corner point and its x, y. With "grow away from the edge" the corner
-- nearest the screen edge stays put, so new rows grow toward the middle of the screen.
local function Place()
    local spot = S.gfSpot or { point = TOPLEFT, x = 40, y = 220 }
    win.top:ClearAnchors()
    win.top:SetAnchor(spot.point, GuiRoot, TOPLEFT, spot.x, spot.y)
end

local function SaveSpot()
    local top = win.top
    local left, upper, right, lower = top:GetLeft(), top:GetTop(), top:GetRight(), top:GetBottom()
    local point, x, y = TOPLEFT, left, upper
    if S.gfGrow then
        local bottomHalf = (upper + lower) / 2 > GuiRoot:GetHeight() / 2
        local rightHalf = (left + right) / 2 > GuiRoot:GetWidth() / 2
        if bottomHalf and rightHalf then point, x, y = BOTTOMRIGHT, right, lower
        elseif bottomHalf then point, x, y = BOTTOMLEFT, left, lower
        elseif rightHalf then point, x, y = TOPRIGHT, right, upper end
    end
    S.gfSpot = { point = point, x = zo_round(x), y = zo_round(y) }
    Place()
end

local function ShowCategoryMenu()
    ClearMenu()
    for _, category in ipairs(Categories()) do
        local icon = zo_iconFormat(CATEGORY_ICON[category] or CATEGORY_FALLBACK, 16, 16)
        local text = icon .. " " .. CategoryName(category)
        if category == S.gfCategory then text = QOL.Theme.VIOLET:Colorize(text) end
        AddMenuItem(text, function() QOL.GroupFinderCategory(category) end)
    end
    ShowMenu(win.cat)
end

local function ShowRoleMenu()
    if not CanUpdateSelectedLFGRole() then return end
    ClearMenu()
    for _, role in ipairs(ROLES) do
        AddMenuItem(zo_iconTextFormat(ZO_GetKeyboardRoleIcon(role), 20, 20, GetString("SI_LFGROLE", role)), function()
            UpdateSelectedLFGRole(role)
            Paint()
            if not S.gfAllRoles then Search() end
        end)
    end
    ShowMenu(win.role)
end

-- Achievement links in a listing's text: |H1:achievement:id:...|h|h
local function Achievements(text)
    local links = {}
    for link in string.gmatch(text, "|H%d:achievement:[^|]*|h[^|]*|h") do links[#links + 1] = link end
    return links
end

local function RowTip(d)
    local lines = {}
    if S.gfTipName and d.place ~= "" then
        local place = d.place
        if d.primary ~= "" and HasDifficulty(d.category) then place = string.format("%s (%s)", place, d.primary) end
        lines[#lines + 1] = QOL.Theme.VIOLET:Colorize(place)
    end
    lines[#lines + 1] = QOL.Theme.SUB:Colorize(string.format("%s \194\183 %s", d.leader, zo_strformat(SI_UNIT_NAME, d.char)))
    if d.desc ~= "" then lines[#lines + 1] = d.desc end
    -- 2026.12.20.04: what each linked achievement asks for, in full
    for _, link in ipairs(Achievements(d.title .. " " .. d.desc)) do
        local id = GetAchievementIdFromLink(link)
        if id and id ~= 0 then
            local name, description = GetAchievementInfo(id)
            lines[#lines + 1] = string.format("%s %s", QOL.Theme.VIOLET:Colorize(zo_strformat("<<1>>:", name)), zo_strformat("<<1>>", description))
        end
    end
    if d.needsCP > 0 then
        local cp = Text(SI_FURYSQUALITYOFLIFE_GF_NEEDS_CP, d.needsCP)
        lines[#lines + 1] = d.lowCP and QOL.Theme.WARN:Colorize(cp) or cp
    end
    if d.auto then lines[#lines + 1] = GetString(SI_GROUP_FINDER_FILTERS_AUTO_ACCEPT) end
    if d.code then lines[#lines + 1] = GetString(SI_GROUP_FINDER_FILTERS_INVITE_CODE) end
    if d.pledge then lines[#lines + 1] = zo_iconFormat(PLEDGE_ICON, 16, 16) .. " " .. GetString(SI_FURYSQUALITYOFLIFE_GF_PLEDGE_TODAY) end
    if d.sticker then lines[#lines + 1] = zo_iconFormat(STICKER_ICON, 16, 16) .. " " .. GetString(SI_FURYSQUALITYOFLIFE_GF_STICKER_MISSING) end
    if d.joined then
        lines[#lines + 1] = QOL.Theme.GOOD:Colorize(GetString(SI_FURYSQUALITYOFLIFE_GF_YOUR_GROUP))
    elseif d.applied then
        lines[#lines + 1] = QOL.Theme.WARN:Colorize(GetString(SI_FURYSQUALITYOFLIFE_GF_APPLIED))
    else
        lines[#lines + 1] = QOL.Theme.MUTED:Colorize(GetString(SI_FURYSQUALITYOFLIFE_GF_ROW_HINT))
    end
    return { title = d.title, text = table.concat(lines, "\n") }
end

local function RowMenu(row)
    local d = row.data
    if not d then return end
    ClearMenu()
    AddMenuItem(GetString(d.auto and SI_GROUP_FINDER_JOIN_KEYBIND or SI_GROUP_FINDER_APPLY_KEYBIND), function() Apply(d) end)
    AddMenuItem(Text(SI_FURYSQUALITYOFLIFE_GF_WHISPER, d.leader), function() Whisper(d) end)
    for _, link in ipairs(Achievements(d.title .. " " .. d.desc)) do
        local id = GetAchievementIdFromLink(link)
        local name = id and id ~= 0 and GetAchievementInfo(id)
        if name then
            AddMenuItem(string.format("[%s]", zo_strformat("<<1>>", name)), function() ZO_PopupTooltip_SetLink(link) end)
        end
    end
    if d.place ~= "" then
        if S.gfWatchList[d.place] then
            AddMenuItem(Text(SI_FURYSQUALITYOFLIFE_GF_UNWATCH, d.place), function() S.gfWatchList[d.place] = nil end)
        else
            AddMenuItem(Text(SI_FURYSQUALITYOFLIFE_GF_WATCH_PLACE, d.place), function() S.gfWatchList[d.place] = true end)
        end
    end
    AddMenuItem(GetString(SI_FURYSQUALITYOFLIFE_GF_HIDE_LISTING), function()
        hiddenNow[d.key] = true
        Refresh()
    end)
    if d.place ~= "" then
        AddMenuItem(Text(SI_FURYSQUALITYOFLIFE_GF_HIDE_PLACE, d.place), function()
            S.gfHidden[d.place] = true
            Refresh()
        end)
    end
    AddMenuItem(Text(SI_FURYSQUALITYOFLIFE_GF_BLACKLIST, d.leader), function()
        S.gfBlacklist[d.leader] = true
        Refresh()
    end)
    ShowMenu(row.control)
end

local function MakeRow(index)
    local T = QOL.Theme
    local control = WINDOW_MANAGER:CreateControl(NAME .. "Row" .. index, win.top, CT_CONTROL)
    control:SetHeight(ROW_H)
    control:SetMouseEnabled(true)
    local row = { control = control, counts = {} }
    row.bg = WINDOW_MANAGER:CreateControl(nil, control, CT_TEXTURE)
    row.bg:SetAnchorFill(control)
    row.bg:SetDrawLayer(DL_BACKGROUND)
    row.bg:SetColor(0, 0, 0, 0)
    row.marks = Label(control, "F7E2B0")
    row.code = Label(control, "B4B0D8")
    row.title = Label(control)
    row.title:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.title:SetMaxLineCount(1)
    for _, role in ipairs(ROLES) do
        local count = Label(control, ROLE_COLOR[role])
        count:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        count:SetWidth(ICON + 4)
        row.counts[role] = count
    end
    row.cp = Label(control, "FFC857")
    row.cp:SetText("CP")
    control:SetHandler("OnMouseEnter", function()
        if row.data then T.ShowTip(control, RowTip(row.data)) end
    end)
    control:SetHandler("OnMouseExit", T.HideTip)
    control:SetHandler("OnMouseDoubleClick", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and row.data then Apply(row.data) end
    end)
    control:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_RIGHT and upInside then RowMenu(row) end
    end)
    win.rows[index] = row
    return row
end

local function Toast()
    if win.toast then return win.toast end
    local toast = WINDOW_MANAGER:CreateControl(NAME .. "Toast", win.top, CT_CONTROL)
    toast:SetHeight(ROW_H + 4)
    toast:SetMouseEnabled(true)
    toast:SetHidden(true)
    local bg = WINDOW_MANAGER:CreateControl(nil, toast, CT_TEXTURE)
    bg:SetAnchorFill(toast)
    bg:SetColor(0.63, 0.55, 1, 0.35)
    local label = Label(toast)
    label:SetAnchor(LEFT, toast, LEFT, 6, 0)
    toast.label = label
    toast:SetHandler("OnMouseUp", function(_, button, upInside)
        if not upInside then return end
        toast:SetHidden(true)
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Toast")
        if button == MOUSE_BUTTON_INDEX_LEFT and toast.data then
            for _, d in ipairs(rows) do
                if d.key == toast.data.key then Apply(d) return end
            end
        end
    end)
    QOL.Theme.Tip(toast, GetString(SI_FURYSQUALITYOFLIFE_GF_TOAST_TIP))
    win.toast = toast
    return toast
end

local function Make()
    if win then return end
    local T = QOL.Theme
    win = { rows = {} }
    local top = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    win.top = top
    top:SetClampedToScreen(true)
    -- 2026.12.20.04: the window and the top row take no mouse; only the drag grip (below) and the
    -- icons do, side by side, so nothing sits under an icon to catch its clicks.
    top:SetMouseEnabled(false)
    top:SetDrawTier(DT_LOW)
    top:SetDrawLayer(DL_BACKGROUND)
    top:SetHidden(true)
    top:SetDimensions(200, ROW_H + 4)
    top:SetHandler("OnMoveStop", SaveSpot)

    -- Shade behind the whole window so the text reads over any ground; the soft edge sits
    -- mostly outside the text.
    local bg = WINDOW_MANAGER:CreateControl(NAME .. "Bg", top, CT_BACKDROP)
    bg:SetAnchor(TOPLEFT, top, TOPLEFT, -18, -14)
    bg:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, 18, 14)
    bg:SetEdgeTexture("EsoUI/Art/ChatWindow/chat_BG_edge.dds", 256, 256, 32)
    bg:SetCenterTexture("EsoUI/Art/ChatWindow/chat_BG_center.dds")
    bg:SetInsets(32, 32, -32, -32)
    bg:SetDrawLayer(DL_BACKGROUND)
    win.bg = bg

    -- Top row: category, Normal/Veteran, your role, groups found ... role column heads.
    local head = WINDOW_MANAGER:CreateControl(NAME .. "Head", top, CT_CONTROL)
    head:SetHeight(ROW_H + 2)
    head:SetAnchor(TOPLEFT, top, TOPLEFT, 0, 0)
    head:SetAnchor(TOPRIGHT, top, TOPRIGHT, 0, 0)
    head:SetMouseEnabled(false)
    win.head = head

    local cat = Icon(head, CATEGORY_FALLBACK)
    cat:SetAnchor(LEFT, head, LEFT, 2, 0)
    cat:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then ShowCategoryMenu() end
    end)
    T.Tip(cat, function() return Text(SI_FURYSQUALITYOFLIFE_GF_CATEGORY_TIP, CategoryName(S.gfCategory)) end)
    Hover(cat)
    win.cat = cat
    -- 2026.12.20.03: a texture, not a text arrow (Prose Antique has no ▼: it drew an empty box).
    local arrow = Icon(head, "EsoUI/Art/Miscellaneous/list_sortDown.dds", 12)
    arrow:SetAnchor(LEFT, cat, RIGHT, 0, 1)
    arrow:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then ShowCategoryMenu() end
    end)
    T.Tip(arrow, function() return Text(SI_FURYSQUALITYOFLIFE_GF_CATEGORY_TIP, CategoryName(S.gfCategory)) end)
    win.arrow = arrow

    local vet = Icon(head, NORMAL_ICON)
    vet:SetAnchor(LEFT, arrow, RIGHT, 4, -1)
    vet:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then QOL.GroupFinderDifficulty() end
    end)
    T.Tip(vet, function()
        return Text(SI_FURYSQUALITYOFLIFE_GF_DIFFICULTY_TIP, GetString("SI_DUNGEONDIFFICULTY", S.gfVet and DUNGEON_DIFFICULTY_VETERAN or DUNGEON_DIFFICULTY_NORMAL))
    end)
    Hover(vet)
    win.vet = vet

    local role = Icon(head, ROLE_ICON[LFG_ROLE_DPS])
    role:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then ShowRoleMenu() end
    end)
    T.Tip(role, function()
        local text = Text(SI_FURYSQUALITYOFLIFE_GF_ROLE_TIP, GetString("SI_LFGROLE", GetSelectedLFGRole()))
        if not CanUpdateSelectedLFGRole() then text = text .. "\n" .. GetString(SI_FURYSQUALITYOFLIFE_GF_ROLE_LOCKED) end
        return text
    end)
    Hover(role)
    win.role = role

    local found = Label(head, "B4B0D8")
    found:SetAnchor(LEFT, role, RIGHT, 5, 0)
    T.Tip(found, function() return Text(SI_FURYSQUALITYOFLIFE_GF_FOUND_TIP, #rows) end)
    found:SetMouseEnabled(true)
    win.found = found

    -- The drag grip: the empty part of the top row, from the groups-found number to the right edge
    -- (the role column heads there take no mouse).
    local grip = WINDOW_MANAGER:CreateControl(NAME .. "Grip", head, CT_CONTROL)
    grip:SetAnchor(TOPLEFT, found, TOPRIGHT, 4, 0)
    grip:SetAnchor(BOTTOMRIGHT, head, BOTTOMRIGHT, 0, 0)
    grip:SetMouseEnabled(true)
    grip:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and not S.gfLock then
            top:SetMovable(true)
            top:StartMoving()
        end
    end)
    grip:SetHandler("OnMouseUp", function()
        top:StopMovingOrResizing()
        top:SetMovable(false)
    end)
    T.Tip(grip, function()
        return S.gfLock and GetString(SI_FURYSQUALITYOFLIFE_GF_HEAD_TIP_LOCKED) or GetString(SI_FURYSQUALITYOFLIFE_GF_HEAD_TIP)
    end)
    win.grip = grip

    -- Role column heads, right-aligned over the count columns.
    win.heads = {}
    local previous
    for i = #ROLES, 1, -1 do
        local r = ROLES[i]
        local icon = Icon(head, ROLE_ICON[r], ICON - 2)
        icon:SetMouseEnabled(false)
        if previous then
            icon:SetAnchor(RIGHT, previous, LEFT, -6, 0)
        else
            icon:SetAnchor(RIGHT, head, RIGHT, -(3 + 22), 0)   -- room for the CP column
        end
        previous = icon
        win.heads[r] = icon
    end

    fragment = ZO_HUDFadeSceneFragment:New(top)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    Place()
end

-- The top row's icons follow what is chosen.
Paint = function()
    if not win then return end
    win.cat:SetTexture(CATEGORY_ICON[S.gfCategory] or CATEGORY_FALLBACK)
    local showVet = S.gfVetButton and HasDifficulty(S.gfCategory)
    win.vet:SetHidden(not showVet)
    win.vet:SetTexture(S.gfVet and VETERAN_ICON or NORMAL_ICON)
    win.role:ClearAnchors()
    win.role:SetAnchor(LEFT, showVet and win.vet or win.arrow, RIGHT, 4, 0)
    win.role:SetTexture(ROLE_ICON[GetSelectedLFGRole()] or ROLE_ICON[LFG_ROLE_DPS])
    win.found:SetText(tostring(#rows))
end

local blinking = false
local function Blink()
    local t = GetFrameTimeSeconds() % BLINK_S / BLINK_S
    local alpha = 0.45 * (0.5 + 0.5 * math.cos(t * 2 * math.pi))
    for _, row in ipairs(win.rows) do
        if row.blink and not row.control:IsHidden() then row.bg:SetColor(0.63, 0.55, 1, alpha) end
    end
end

local function SetBlink(on)
    if on == blinking then return end
    blinking = on
    if on then
        EVENT_MANAGER:RegisterForUpdate(NAME .. "Blink", 50, Blink)
    else
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Blink")
    end
end

-- Fills the rows and sizes the window to fit the longest one.
local function Draw()
    local n = zo_min(#rows, S.gfRows)
    local codeW, titleW, marksW = 0, 40, 0
    local anyCP, anyBlink = false, false
    for i = 1, n do
        local d = rows[i]
        local row = win.rows[i] or MakeRow(i)
        row.data = d
        row.code:SetText(d.short ~= "" and string.format("[%s]", d.short) or "")
        local marks = ""
        if d.pledge then marks = marks .. zo_iconFormat(PLEDGE_ICON, 14, 14) end
        if d.sticker then marks = marks .. zo_iconFormat(STICKER_ICON, 14, 14) end
        row.marks:SetText(marks)
        row.title:SetText(d.title)
        -- measured on their own (the labels may still be narrower from the last fill)
        local scale = GetUIGlobalScale()
        codeW = zo_max(codeW, zo_ceil(row.code:GetStringWidth(row.code:GetText()) / scale))
        marksW = zo_max(marksW, marks ~= "" and 14 * (d.pledge and d.sticker and 2 or 1) or 0)
        titleW = zo_max(titleW, zo_min(TITLE_MAX, zo_ceil(row.title:GetStringWidth(d.title) / scale) + 2))
        for _, role in ipairs(ROLES) do
            local r = d.roles[role]
            local count = row.counts[role]
            count:SetText(tostring(r.have))
            local full = r.have >= r.want
            count:SetColor(ZO_ColorDef:New(full and DIM or ROLE_COLOR[role]):UnpackRGBA())
        end
        row.cp:SetHidden(not d.lowCP)
        anyCP = anyCP or d.lowCP
        row.blink = S.gfBlink and d.lastBoss and not d.joined and not d.applied
        anyBlink = anyBlink or row.blink
        if d.joined then
            row.bg:SetColor(0.37, 0.9, 0.63, 0.22)
            row.title:SetColor(ZO_ColorDef:New("BFF5D8"):UnpackRGBA())
        elseif d.applied then
            row.bg:SetColor(0.94, 0.78, 0.45, 0.22)
            row.title:SetColor(ZO_ColorDef:New("F7E2B0"):UnpackRGBA())
        else
            row.bg:SetColor(0, 0, 0, 0)
            row.title:SetColor(ZO_ColorDef:New("ECEAF8"):UnpackRGBA())
        end
        row.control:SetHidden(false)
    end
    for i = n + 1, #win.rows do
        win.rows[i].control:SetHidden(true)
        win.rows[i].data = nil
        win.rows[i].blink = false
    end
    SetBlink(anyBlink)

    -- Columns: [marks][code] title .... T H D CP
    local countsW = 3 * (ICON + 4) + 4
    local cpW = 22
    local headW = 120
    local width = zo_max(headW, 4 + marksW + (marksW > 0 and 2 or 0) + codeW + 6 + titleW + 6 + countsW + cpW)
    for i = 1, n do
        local row = win.rows[i]
        row.control:ClearAnchors()
        row.control:SetAnchor(TOPLEFT, win.top, TOPLEFT, 0, (ROW_H + 2) + (i - 1) * ROW_H)
        row.control:SetWidth(width)
        row.marks:ClearAnchors()
        row.marks:SetAnchor(LEFT, row.control, LEFT, 4, 0)
        row.marks:SetWidth(marksW)
        row.code:ClearAnchors()
        row.code:SetAnchor(LEFT, row.control, LEFT, 4 + marksW + (marksW > 0 and 2 or 0), 0)
        row.code:SetWidth(codeW)
        row.title:ClearAnchors()
        row.title:SetAnchor(LEFT, row.code, RIGHT, 6, 0)
        row.title:SetWidth(titleW)
        local x = -cpW
        for k = #ROLES, 1, -1 do
            local count = row.counts[ROLES[k]]
            count:ClearAnchors()
            count:SetAnchor(RIGHT, row.control, RIGHT, x, 0)
            x = x - (ICON + 4)
        end
        row.cp:ClearAnchors()
        row.cp:SetAnchor(RIGHT, row.control, RIGHT, -2, 0)
    end
    -- line the role heads up over their counts
    local x = -cpW
    for k = #ROLES, 1, -1 do
        local icon = win.heads[ROLES[k]]
        icon:ClearAnchors()
        icon:SetAnchor(RIGHT, win.head, RIGHT, x - 3, 0)
        x = x - (ICON + 4)
    end
    local height = ROW_H + 2 + n * ROW_H
    if win.toast and not win.toast:IsHidden() then
        win.toast:ClearAnchors()
        win.toast:SetAnchor(TOPLEFT, win.top, TOPLEFT, 0, height + 2)
        win.toast:SetWidth(width)
        height = height + ROW_H + 6
    end
    win.top:SetDimensions(width, height)
    Paint()
end

------------------------------------------------------------------------------
-- Watch list
------------------------------------------------------------------------------
local function HideToast()
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Toast")
    if win.toast then
        win.toast:SetHidden(true)
        Draw()
    end
end

local function Watch(d)
    if not S.gfWatch then return end
    local wanted = (d.place ~= "" and S.gfWatchList[d.place]) or (S.gfWatchBoss and d.lastBoss)
    if not wanted or d.joined or d.applied then return end
    local toast = Toast()
    toast.data = d
    local code = d.short ~= "" and string.format("[%s] ", d.short) or ""
    toast.label:SetText(Text(SI_FURYSQUALITYOFLIFE_GF_TOAST, code .. d.title))
    toast:SetHidden(false)
    if S.queueSound ~= "NONE" then PlaySound(SOUNDS[S.queueSound]) end
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Toast")
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Toast", TOAST_MS, HideToast)
end

------------------------------------------------------------------------------
-- Searching
------------------------------------------------------------------------------
-- When the window may show: the switch, not hidden by key, not hosting a listing, not in a
-- battleground, level 10 or more, and (if picked) not inside a dungeon or trial.
local function Allowed()
    if not S.gf or not S.gfShown then return false end
    if HasGroupListingForUserType(GROUP_FINDER_GROUP_LISTING_USER_TYPE_CREATED_GROUP_LISTING) then return false end
    if GetCurrentBattlegroundId() ~= 0 then return false end
    if GetUnitLevel("player") < 10 then return false end
    if S.gfHideInstance and (IsUnitInDungeon("player") or IsPlayerInRaid()) then return false end
    return true
end

local function GameFinderOpen()
    return GROUP_FINDER_KEYBOARD_FRAGMENT:IsShowing()
end

-- 2026.12.23.04 (Albert, Q271): the board searches at login and every 30 seconds. When the server
-- answers one slowly, the game puts "This is an unusually long search." in its corner alerts, though
-- you never opened its Group Finder. While the board is on, that one line stays quiet unless the
-- game's own Group Finder is open. The game's handler is put back when the board is turned off.
local gameLongSearch
local function QuietLongSearch(on)
    local handlers = ZO_AlertText_GetHandlers()
    if on and not gameLongSearch then
        gameLongSearch = handlers[EVENT_GROUP_FINDER_LONG_SEARCH_WARNING]
        if gameLongSearch then
            handlers[EVENT_GROUP_FINDER_LONG_SEARCH_WARNING] = function(...)
                if GameFinderOpen() then return gameLongSearch(...) end
            end
        end
    elseif not on and gameLongSearch then
        handlers[EVENT_GROUP_FINDER_LONG_SEARCH_WARNING] = gameLongSearch
        gameLongSearch = nil
    end
end

ApplyFilter = function()
    SetGroupFinderFilterCategory(S.gfCategory, false)
    if HasDifficulty(S.gfCategory) and GetGroupFinderFilterNumPrimaryOptions() >= DUNGEON_DIFFICULTY_VETERAN then
        SetGroupFinderFilterPrimaryOptionByIndex(S.gfVet and DUNGEON_DIFFICULTY_VETERAN or DUNGEON_DIFFICULTY_NORMAL, true)
    end
    SetGroupFinderFilterEnforceRoles(not S.gfAllRoles)
end

Search = function()
    if paused or GameFinderOpen() then return end
    ApplyFilter()
    RequestSetGroupFinderExpectingUpdates(true)
    GROUP_FINDER_SEARCH_MANAGER:ExecuteSearch()
end

Refresh = function()
    if not win then return end
    -- While a search runs, or when the results are of a search the game's own Group Finder made for
    -- another category, the rows stay as they are.
    if GetGroupFinderFilterCategory() ~= S.gfCategory or not GROUP_FINDER_SEARCH_MANAGER:IsSearchStateReady() then
        Draw()
        return
    end
    local list = {}
    for i = 1, GetGroupFinderSearchNumListings() do
        local d = ReadListing(i)
        if d.category == S.gfCategory and Shows(d) then
            list[#list + 1] = d
            if not seen[d.key] then
                seen[d.key] = true
                if seenReady then Watch(d) end
            end
        end
    end
    seenReady = true
    -- Your group, then your application, then the rest in the game's order.
    table.sort(list, function(a, b)
        if a.joined ~= b.joined then return a.joined end
        if a.applied ~= b.applied then return a.applied end
        return a.index < b.index
    end)
    rows = list
    Draw()
end

-- The game can send several result updates in a row: they are drawn once, a quarter second later.
local function OnResults()
    if paused then return end
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Results", 250, function()
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Results")
        if not paused then Refresh() end
    end)
end

local function OnGameFinder(_, newState)
    if newState == SCENE_FRAGMENT_SHOWING then
        paused = true
    elseif newState == SCENE_FRAGMENT_HIDDEN then
        paused = false
        if active then Search() end
    end
end

local function OnApplyResult(_, result)
    if result == GROUP_FINDER_ACTION_RESULT_SUCCESS then lastApply = GetFrameTimeSeconds() end
    if active then Refresh() end
end

local function OnJoined(_, _, _, isLocalPlayer)
    if isLocalPlayer and S.gfGearCheck and lastApply > 0 and GetFrameTimeSeconds() - lastApply < JOIN_WINDOW_S then
        lastApply = 0
        QOL.GearCheckOnJoin()
    end
    if active then Refresh() end
end

local function Listen(on)
    local events = {
        [EVENT_GROUP_FINDER_APPLY_TO_GROUP_LISTING_RESULT] = OnApplyResult,
        [EVENT_GROUP_FINDER_REMOVE_GROUP_LISTING_APPLICATION] = function() Refresh() end,
        [EVENT_GROUP_MEMBER_LEFT] = function() Refresh() end,
    }
    for event, fn in pairs(events) do
        EVENT_MANAGER:UnregisterForEvent(NAME .. event, event)
        if on then EVENT_MANAGER:RegisterForEvent(NAME .. event, event, fn) end
    end
    if on then
        GROUP_FINDER_SEARCH_MANAGER:RegisterCallback("OnGroupFinderSearchResultsReady", OnResults)
        GROUP_FINDER_SEARCH_MANAGER:RegisterCallback("OnGroupFinderSearchResultsUpdated", OnResults)
        GROUP_FINDER_KEYBOARD_FRAGMENT:RegisterCallback("StateChange", OnGameFinder)
        EVENT_MANAGER:RegisterForUpdate(NAME .. "Search", SEARCH_EVERY_MS, Search)
        QuietLongSearch(true)
    else
        GROUP_FINDER_SEARCH_MANAGER:UnregisterCallback("OnGroupFinderSearchResultsReady", OnResults)
        GROUP_FINDER_SEARCH_MANAGER:UnregisterCallback("OnGroupFinderSearchResultsUpdated", OnResults)
        GROUP_FINDER_KEYBOARD_FRAGMENT:UnregisterCallback("StateChange", OnGameFinder)
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Search")
        QuietLongSearch(false)
        SetBlink(false)
        if not GameFinderOpen() then RequestSetGroupFinderExpectingUpdates(false) end
    end
end

-- Shows or hides the window and starts or stops the searching to match.
local function Update()
    local allowed = Allowed()
    if allowed then Make() end
    if win then
        if allowed then
            if not HUD_SCENE:HasFragment(fragment) then
                HUD_SCENE:AddFragment(fragment)
                HUD_UI_SCENE:AddFragment(fragment)
            end
        else
            HUD_SCENE:RemoveFragment(fragment)
            HUD_UI_SCENE:RemoveFragment(fragment)
            win.top:SetHidden(true)
        end
    end
    if allowed ~= active then
        active = allowed
        Listen(allowed)
        if allowed then
            paused = GameFinderOpen()
            Search()
            Refresh()
        end
    end
end

------------------------------------------------------------------------------
-- Listing tools (2026.12.20.04): a strip that floats beside the game's own Create / Edit panel of
-- the Group Finder (left of it, nothing put inside the game's window). Saved listings with
-- "Last listing" first, Fill in, Repost, Save, Delete, and color buttons for the title and the
-- description. Every listing you post is kept as the last listing; the Repost key posts it again.
------------------------------------------------------------------------------
local DRAFT = GROUP_FINDER_GROUP_LISTING_USER_TYPE_GROUP_LISTING_DRAFT
local CREATED = GROUP_FINDER_GROUP_LISTING_USER_TYPE_CREATED_GROUP_LISTING
local LAST = "\1last"     -- the drop-down id of "Last listing"
local tools               -- the strip, made the first time the game's Create panel opens
local toolsPick = LAST

local function Panel()
    return GROUP_FINDER_KEYBOARD.createGroupListingContent
end

local function Chosen(count, get)
    for i = 1, count do
        local _, isSet = get(i)
        if isSet then return i end
    end
    return nil
end

-- Everything a listing holds, read from one of the game's listing slots.
local function Snap(userType)
    local snap = {
        category = GetGroupFinderUserTypeGroupListingCategory(userType),
        size = GetGroupFinderUserTypeGroupListingGroupSize(userType),
        title = GetGroupFinderUserTypeGroupListingTitle(userType),
        desc = GetGroupFinderUserTypeGroupListingDescription(userType),
        playstyle = GetGroupFinderUserTypeGroupListingPlaystyle(userType),
        champion = DoesGroupFinderUserTypeGroupListingRequireChampion(userType),
        cp = GetGroupFinderCreateGroupListingChampionPoints(userType),
        voip = DoesGroupFinderUserTypeGroupListingRequireVOIP(userType),
        needsCode = DoesGroupFinderUserTypeGroupListingRequireInviteCode(userType),
        code = GetGroupFinderUserTypeGroupListingInviteCode(userType),
        auto = DoesGroupFinderUserTypeGroupListingAutoAcceptRequests(userType),
        enforce = DoesGroupFinderUserTypeGroupListingEnforceRoles(userType),
        roles = {},
    }
    snap.primary = Chosen(GetGroupFinderUserTypeGroupListingNumPrimaryOptions(userType), function(i)
        return GetGroupFinderUserTypeGroupListingPrimaryOptionByIndex(userType, i)
    end)
    snap.secondary = Chosen(GetGroupFinderUserTypeGroupListingNumSecondaryOptions(userType), function(i)
        return GetGroupFinderUserTypeGroupListingSecondaryOptionByIndex(userType, i)
    end)
    -- 2026.12.20.07: the picked place (a trial, a dungeon) by its name too: indexes can move.
    local _, secondaryName = GetGroupFinderUserTypeGroupListingOptionsSelectionText(userType)
    snap.secondaryName = secondaryName
    for _, role in ipairs(ROLES) do
        snap.roles[role] = GetGroupFinderUserTypeGroupListingDesiredRoleCount(userType, role)
    end
    return snap
end

-- Puts a kept listing into one of the game's listing slots (the draft, or the edit copy).
local function Put(snap, userType)
    if GetGroupFinderUserTypeGroupListingCategory(userType) ~= snap.category then
        SetGroupFinderUserTypeGroupListingCategory(userType, snap.category)
    end
    UpdateGroupFinderUserTypeGroupListingOptions(userType)
    if snap.primary then SetGroupFinderUserTypeGroupListingPrimaryOption(userType, snap.primary) end
    UpdateGroupFinderUserTypeGroupListingOptions(userType)
    SetGroupFinderUserTypeGroupListingGroupSize(userType, snap.size)
    UpdateGroupFinderUserTypeGroupListingOptions(userType)
    -- 2026.12.20.07: the place goes in last; setting the size and updating the options put it
    -- back to "Any Trial". Matched by name first, then by the kept index.
    local secondary = snap.secondary
    if snap.secondaryName and snap.secondaryName ~= "" then
        for i = 1, GetGroupFinderUserTypeGroupListingNumSecondaryOptions(userType) do
            if GetGroupFinderUserTypeGroupListingSecondaryOptionByIndex(userType, i) == snap.secondaryName then
                secondary = i
                break
            end
        end
    end
    if secondary then SetGroupFinderUserTypeGroupListingSecondaryOption(userType, secondary) end
    SetGroupFinderUserTypeGroupListingTitle(userType, snap.title)
    SetGroupFinderUserTypeGroupListingDescription(userType, snap.desc)
    SetGroupFinderUserTypeGroupListingPlaystyle(userType, snap.playstyle)
    SetGroupFinderUserTypeGroupListingRequiresChampion(userType, snap.champion)
    SetGroupFinderUserTypeGroupListingChampionPoints(userType, snap.cp)
    SetGroupFinderUserTypeGroupListingRequiresVOIP(userType, snap.voip)
    SetGroupFinderUserTypeGroupListingRequiresInviteCode(userType, snap.needsCode)
    if snap.needsCode then SetGroupFinderUserTypeGroupListingInviteCode(userType, snap.code) end
    SetGroupFinderUserTypeGroupListingAutoAcceptRequests(userType, snap.auto)
    SetGroupFinderUserTypeGroupListingEnforceRoles(userType, snap.enforce)
    local total = GetGroupFinderUserTypeGroupListingNumRoles(userType)
    local used = 0
    for _, role in ipairs(ROLES) do
        local count = zo_min(snap.roles[role] or 0, total - used)
        SetGroupFinderUserTypeGroupListingRoleCount(userType, role, count)
        used = used + count
    end
    SetGroupFinderUserTypeGroupListingRoleCount(userType, LFG_ROLE_INVALID, total - used)
end

local function Picked()
    if toolsPick == LAST then return S.gfLastListing end
    return S.gfSaved[toolsPick]
end

local function Hosting()
    return HasGroupListingForUserType(CREATED)
end

-- The slot the game's Create / Edit panel shows (the edit copy while you host).
local function FormSlot()
    return Panel().userTypeData:GetInternalUserType()
end

local function RefreshForm()
    local panel = Panel()
    if panel:GetFragment():IsShowing() then
        panel:UpdateUserType()
        panel:Refresh()
    end
end

local PaintTools  -- below

local function FillIn()
    local snap = Picked()
    if not snap then return end
    Put(snap, FormSlot())
    RefreshForm()
end

-- Posts a kept listing at once (the strip's Repost, and the Repost key).
local function Repost(snap)
    if not snap then
        PlaySound(SOUNDS.GENERAL_ALERT_ERROR); QOL.Theme.Note(GetString(SI_FURYSQUALITYOFLIFE_GF_LT_NO_LAST), "bad")
        return
    end
    if Hosting() then
        PlaySound(SOUNDS.GENERAL_ALERT_ERROR); QOL.Theme.Note(GetString(SI_FURYSQUALITYOFLIFE_GF_LT_HOSTING), "bad")
        return
    end
    Put(snap, DRAFT)
    RefreshForm()
    RequestCreateGroupListing()
end

local function SaveForm()
    local snap = Snap(FormSlot())
    if snap.title == "" then return end
    S.gfSaved[snap.title] = snap
    toolsPick = snap.title
    PaintTools()
    QOL.Msg(Text(SI_FURYSQUALITYOFLIFE_GF_LT_SAVED, snap.title))
end

local function DeletePicked()
    if toolsPick == LAST or not S.gfSaved[toolsPick] then return end
    local name = toolsPick
    QOL.Theme.Confirm(GetString(SI_LIBFURY_W_DELETE), Text(SI_FURYSQUALITYOFLIFE_GF_LT_DELETE_ASK, name), GetString(SI_LIBFURY_W_DELETE), function()
        S.gfSaved[name] = nil
        toolsPick = LAST
        PaintTools()
    end)
end

-- Title / description color: the whole text in one color (any old color code is taken off first).
local function Plain(text)
    text = string.gsub(text, "|c%x%x%x%x%x%x", "")
    return (string.gsub(text, "|r", ""))
end

-- 2026.12.20.06: colors go through the game's own edit boxes (SetText fires their OnTextChanged,
-- so the game stores the text itself), and an empty box says so instead of doing nothing.
local function FormEdit(which)
    local panel = Panel()
    if which == "title" then return panel.groupTitleEditControl end
    return panel.descriptionEditControl
end

local function ColorText(which)
    local edit = FormEdit(which)
    if Plain(edit:GetText()) == "" then
        PlaySound(SOUNDS.GENERAL_ALERT_ERROR); QOL.Theme.Note(GetString(SI_FURYSQUALITYOFLIFE_GF_LT_NO_TEXT), "bad")
        return
    end
    local start = ZO_ColorDef:New(S.gfColors[which] or "ECEAF8")
    SYSTEMS:GetObject("colorPicker"):Show(function(r, g, b)
        local hex = ZO_ColorDef:New(r, g, b):ToHex()
        S.gfColors[which] = hex
        edit:SetText(string.format("|c%s%s|r", hex, Plain(edit:GetText())))
    end, start:UnpackRGB())
end

local function ClearColor(which)
    local edit = FormEdit(which)
    edit:SetText(Plain(edit:GetText()))
end

PaintTools = function()
    if not tools then return end
    local choices = {}
    if S.gfLastListing then
        choices[#choices + 1] = { id = LAST, label = GetString(SI_FURYSQUALITYOFLIFE_GF_LT_LAST) }
    end
    local names = {}
    for name in pairs(S.gfSaved) do names[#names + 1] = name end
    table.sort(names, function(a, b) return zo_strlower(Plain(a)) < zo_strlower(Plain(b)) end)
    for _, name in ipairs(names) do choices[#choices + 1] = { id = name, label = Plain(name) } end
    if toolsPick ~= LAST and not S.gfSaved[toolsPick] then toolsPick = LAST end
    if #choices == 0 then
        choices[1] = { id = LAST, label = GetString(SI_FURYSQUALITYOFLIFE_GF_LT_NONE) }
    end
    QOL.Theme.SetDrop(tools.drop, { choices = choices, value = toolsPick, allId = false, min = 200,
        tip = GetString(SI_FURYSQUALITYOFLIFE_GF_LT_PICK_TIP),
        onPick = function(id)
            toolsPick = id
            PaintTools()
        end })
    tools.drop:SetWidth(200)
    local has = Picked() ~= nil
    tools.fill:SetEnabled(has)
    tools.repost:SetEnabled(has and not Hosting())
    tools.delete:SetEnabled(toolsPick ~= LAST and S.gfSaved[toolsPick] ~= nil)
end

local function MakeTools()
    if tools then return end
    local T = QOL.Theme
    local name = NAME .. "Tools"
    local top = WINDOW_MANAGER:CreateTopLevelWindow(name)
    top:SetDrawTier(DT_LOW)
    top:SetDrawLayer(DL_OVERLAY)
    top:SetMouseEnabled(true)
    top:SetHidden(true)
    top:SetDimensions(224, 300)
    local bg = WINDOW_MANAGER:CreateControl(name .. "Bg", top, CT_BACKDROP)
    bg:SetAnchorFill(top)
    bg:SetEdgeTexture("EsoUI/Art/ChatWindow/chat_BG_edge.dds", 256, 256, 32)
    bg:SetCenterTexture("EsoUI/Art/ChatWindow/chat_BG_center.dds")
    bg:SetInsets(32, 32, -32, -32)
    local r, g, b = T.PANEL:UnpackRGB()
    bg:SetCenterColor(r, g, b, 0.85)
    bg:SetEdgeColor(r, g, b, 0.85)
    tools = { top = top }
    local title = WINDOW_MANAGER:CreateControl(name .. "Title", top, CT_LABEL)
    title:SetFont(T.Font(LibFury.FONT_16))
    title:SetColor(T.VIOLET:UnpackRGBA())
    title:SetText(GetString(SI_FURYSQUALITYOFLIFE_GF_LT_TITLE))
    title:SetAnchor(TOPLEFT, top, TOPLEFT, 12, 10)
    local y = 36
    local function Place(control, h)
        control:SetAnchor(TOPLEFT, top, TOPLEFT, 12, y)
        control:SetWidth(200)
        y = y + (h or 30)
    end
    tools.drop = T.DropDown(name .. "Pick", top)
    Place(tools.drop, 34)
    tools.fill = T.Button(name .. "Fill", top, GetString(SI_FURYSQUALITYOFLIFE_GF_LT_FILL), FillIn, GetString(SI_FURYSQUALITYOFLIFE_GF_LT_FILL_TIP))
    Place(tools.fill)
    tools.repost = T.Button(name .. "Repost", top, GetString(SI_FURYSQUALITYOFLIFE_GF_LT_REPOST), function() Repost(Picked()) end, GetString(SI_FURYSQUALITYOFLIFE_GF_LT_REPOST_TIP))
    Place(tools.repost)
    tools.save = T.Button(name .. "Save", top, GetString(SI_FURYSQUALITYOFLIFE_GF_LT_SAVE), SaveForm, GetString(SI_FURYSQUALITYOFLIFE_GF_LT_SAVE_TIP))
    Place(tools.save)
    tools.delete = T.Button(name .. "Delete", top, GetString(SI_LIBFURY_W_DELETE), DeletePicked, GetString(SI_FURYSQUALITYOFLIFE_GF_LT_DELETE_TIP))
    Place(tools.delete, 40)
    tools.titleColor = T.Button(name .. "TitleColor", top, GetString(SI_FURYSQUALITYOFLIFE_GF_LT_TITLE_COLOR), function() ColorText("title") end, GetString(SI_FURYSQUALITYOFLIFE_GF_LT_COLOR_TIP))
    Place(tools.titleColor)
    tools.descColor = T.Button(name .. "DescColor", top, GetString(SI_FURYSQUALITYOFLIFE_GF_LT_DESC_COLOR), function() ColorText("desc") end, GetString(SI_FURYSQUALITYOFLIFE_GF_LT_COLOR_TIP))
    Place(tools.descColor)
    tools.clear = T.Button(name .. "Clear", top, GetString(SI_FURYSQUALITYOFLIFE_GF_LT_CLEAR_COLOR), function()
        ClearColor("title")
        ClearColor("desc")
    end, GetString(SI_FURYSQUALITYOFLIFE_GF_LT_CLEAR_COLOR_TIP))
    Place(tools.clear)
    top:SetHeight(y + 8)
end

local function OnCreatePanel(_, newState)
    if newState == SCENE_FRAGMENT_SHOWING then
        if not S.gfTools then return end
        MakeTools()
        tools.top:ClearAnchors()
        tools.top:SetAnchor(TOPRIGHT, Panel().control, TOPLEFT, -24, 0)
        PaintTools()
        tools.top:SetHidden(false)
    elseif newState == SCENE_FRAGMENT_HIDING and tools then
        tools.top:SetHidden(true)
    end
end

-- Every listing you post (or change) is kept as the last listing.
local function OnListingMade(_, result)
    if result == GROUP_FINDER_ACTION_RESULT_SUCCESS then
        S.gfLastListing = Snap(CREATED)
    end
    PaintTools()
end

local toolsOn = false
local function ToolsWatch(on)
    if on == toolsOn then return end
    toolsOn = on
    local fragment = Panel():GetFragment()
    if on then
        fragment:RegisterCallback("StateChange", OnCreatePanel)
        EVENT_MANAGER:RegisterForEvent(NAME .. "Made", EVENT_GROUP_FINDER_CREATE_GROUP_LISTING_RESULT, OnListingMade)
        EVENT_MANAGER:RegisterForEvent(NAME .. "Edited", EVENT_GROUP_FINDER_UPDATE_GROUP_LISTING_RESULT, OnListingMade)
    else
        fragment:UnregisterCallback("StateChange", OnCreatePanel)
        EVENT_MANAGER:UnregisterForEvent(NAME .. "Made", EVENT_GROUP_FINDER_CREATE_GROUP_LISTING_RESULT)
        EVENT_MANAGER:UnregisterForEvent(NAME .. "Edited", EVENT_GROUP_FINDER_UPDATE_GROUP_LISTING_RESULT)
        if tools then tools.top:SetHidden(true) end
    end
end

-- Key: post the last listing again.
function QOL.GroupFinderRepost()
    if not S.gf then return end
    Repost(S.gfLastListing)
end

-- Command Center tile: groups in the window for a watched place that still need your role.
function QOL.GroupFinderWatchedOpen()
    if not S or not S.gf or not active then return 0, {} end
    local mine = GetSelectedLFGRole()
    local lines = {}
    for _, d in ipairs(rows) do
        local r = d.roles[mine]
        if d.place ~= "" and S.gfWatchList[d.place] and r and r.have < r.want and not d.joined then
            local line = d.title
            if d.short ~= "" then line = string.format("[%s] %s", d.short, d.title) end
            lines[#lines + 1] = line
        end
    end
    return #lines, lines
end

-- Events that change whether the window may show. Registered while the switch is on.
local watching = false
local function WatchState(on)
    if on == watching then return end
    watching = on
    ToolsWatch(on)
    local function Again() Update() end
    local events = {
        EVENT_PLAYER_ACTIVATED, EVENT_GROUP_FINDER_CREATE_GROUP_LISTING_RESULT,
        EVENT_GROUP_FINDER_REMOVE_GROUP_LISTING_RESULT, EVENT_GROUP_FINDER_STATUS_UPDATED,
    }
    for _, event in ipairs(events) do
        EVENT_MANAGER:UnregisterForEvent(NAME .. "State" .. event, event)
        if on then EVENT_MANAGER:RegisterForEvent(NAME .. "State" .. event, event, Again) end
    end
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Level", EVENT_LEVEL_UPDATE)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Joined", EVENT_GROUP_MEMBER_JOINED)
    if on then
        EVENT_MANAGER:RegisterForEvent(NAME .. "Level", EVENT_LEVEL_UPDATE, Again)
        EVENT_MANAGER:AddFilterForEvent(NAME .. "Level", EVENT_LEVEL_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
        EVENT_MANAGER:RegisterForEvent(NAME .. "Joined", EVENT_GROUP_MEMBER_JOINED, OnJoined)
    end
end

------------------------------------------------------------------------------
-- Switches, buttons and keys
------------------------------------------------------------------------------
function QOL.RefreshGroupFinder()
    if not S.gf and not watching and not win then return end   -- never turned on: nothing made
    WatchState(S.gf)
    Update()
    if active then
        if win then Place() end
        Refresh()
    end
end

-- A filter switch changed: the next search uses it; the shown rows follow at once.
function QOL.GroupFinderResearch()
    if active then
        Search()
        Refresh()
    end
end

function QOL.GroupFinderCategory(category)
    if S.gfCategory ~= category then
        S.gfCategory = category
        seen, seenReady = {}, false
    end
    rows = {}
    if win then Draw() end
    if active then Search() end
end

-- Key: next category in the drop-down's order.
function QOL.GroupFinderNextCategory()
    if not S.gf then return end
    local list = Categories()
    if #list == 0 then return end
    local nextOne = list[1]
    for i, category in ipairs(list) do
        if category == S.gfCategory then nextOne = list[i % #list + 1] end
    end
    QOL.GroupFinderCategory(nextOne)
end

-- Key and the toggle icon: Normal or Veteran.
function QOL.GroupFinderDifficulty()
    if not S.gf or not HasDifficulty(S.gfCategory) then return end
    S.gfVet = not S.gfVet
    PlaySound(S.gfVet and SOUNDS.DUNGEON_DIFFICULTY_VETERAN or SOUNDS.DUNGEON_DIFFICULTY_NORMAL)
    seen, seenReady = {}, false
    rows = {}
    if win then Draw() end
    if active then Search() end
end

-- Key and /fgroupfinder: show or hide the window (turns the feature on if it was off).
-- 2026.12.21.07 (Albert): turning it on this way says so in chat, with where to turn it off.
function QOL.ToggleGroupFinder()
    if not S.gf then
        S.gf = true
        S.gfShown = true
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_GF_TURNED_ON_BY_KEY))
    else
        S.gfShown = not S.gfShown
    end
    QOL.RefreshGroupFinder()
end

function QOL.ResetGroupFinderSpot()
    S.gfSpot = nil
    if win then Place() end
end

-- For the settings: the lists kept by right-click (watched places, hidden places, blacklist).
function QOL.GroupFinderListChoices(field)
    local names = {}
    for name in pairs(S[field]) do names[#names + 1] = name end
    table.sort(names)
    return names
end

function QOL.GroupFinderCategoryChoices()
    local list = {}
    for category = GROUP_FINDER_CATEGORY_ITERATION_BEGIN, GROUP_FINDER_CATEGORY_ITERATION_END do
        list[#list + 1] = { id = category, name = CategoryName(category) }
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

function QOL.GroupFinderWords() return WordList() end
function QOL.SetGroupFinderWords(text)
    S.gfWordList = text
    if active then Refresh() end
end
function QOL.GroupFinderWhisper() return WhisperTemplate() end
function QOL.SetGroupFinderWhisper(text) S.gfWhisperText = text end

function QOL.InitGroupFinder()
    S = QOL.SV()
    S.gfSkipCat = S.gfSkipCat or {}
    S.gfWatchList = S.gfWatchList or {}
    S.gfHidden = S.gfHidden or {}
    S.gfBlacklist = S.gfBlacklist or {}
    S.gfSaved = S.gfSaved or {}
    S.gfColors = S.gfColors or {}
    S.gfCategory = S.gfCategory or GROUP_FINDER_CATEGORY_TRIAL
    QOL.Theme.Slash(QOL.ToggleGroupFinder, "/fgroupfinder")
    if S.gf then QOL.RefreshGroupFinder() end
end
