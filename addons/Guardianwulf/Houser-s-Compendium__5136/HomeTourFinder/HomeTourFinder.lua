-- Houser's Compendium (addon folder: HomeTourFinder)
-- * Name Search: keyword search over every Home Tours listing this addon has seen.
-- * My Collections: unlimited, nested, user-named folders of homes you can visit any time.
-- * Contest Winners: ribboned results of housing contests, plus Import Results for any contest post.
-- Data lives in SavedVariables\HomeTourFinder.lua (catalog per megaserver; collections shared).
-- Rules learned the hard way: never iterate _G (ZOS private functions throw).

HomeTourFinder = HomeTourFinder or {}   -- the awards file (loaded first) may have created it
local HTF = HomeTourFinder
local NAME = "HomeTourFinder"
local VERSION = "1.4.0"
local GOLD = ZO_ColorDef:New("C8A050")
local LISTING_TYPES = { 0, 1, 2 } -- 0 recommended, 1 browse, 2 favorite (confirmed in-game)
local FAVORITE_TYPE = 2
local BROWSE_TYPE = 1
local MAX_INDEX = 2000
local DAY = 86400
HomeTourFinder.NEW_DAYS = 7          -- "NEW" = first seen within this many days
HomeTourFinder.UPDATED_DAYS = 14     -- "UPDATED" = furniture count changed within this many days

local root        -- whole saved-variables table
local sv          -- this server's data: catalog, favoriteKeys
local col         -- collections, shared across servers: folders, nextFolderId
local CURRENT_WORLD = "default"
local searchPanel, collPanel, awardPanel
local searchList, collList
local searchEdit, searchStatus
local selectedSearch

------------------------------------------------------------------------
-- helpers
------------------------------------------------------------------------
local function msg(text)
    d(GOLD:Colorize("[Houser's Compendium]") .. " " .. text)
end

local function alert(text)
    ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.NEGATIVE_CLICK, text)
end

local function safe(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, ...)
    if ok then return a end
    return nil
end

local function keyFor(owner, collectibleId)
    return tostring(owner) .. "|" .. tostring(collectibleId)
end

-- collections key includes the server, since the same @name can list on NA and EU
local function homeKey(world, owner, collectibleId)
    return tostring(world) .. "|" .. keyFor(owner, collectibleId)
end

local function shortWorld(w)
    w = tostring(w or "")
    if w:find("EU", 1, true) then return "EU" end
    if w:find("NA", 1, true) then return "NA" end
    if w:find("PTS", 1, true) then return "PTS" end
    return w
end

local function isHere(home)
    return (home.w or CURRENT_WORLD) == CURRENT_WORLD
end

local houseNameCache = {}
local function houseNameFor(collectibleId)
    if not collectibleId then return "" end
    local n = houseNameCache[collectibleId]
    if n then return n end
    n = safe(GetCollectibleName, collectibleId) or ""
    if n ~= "" and zo_strformat then n = zo_strformat("<<1>>", n) end
    houseNameCache[collectibleId] = n
    return n
end

local function countTable(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

------------------------------------------------------------------------
-- catalog harvesting
------------------------------------------------------------------------
local function readListingType(listingType)
    local now = GetTimeStamp()
    local keys = {}
    for i = 1, MAX_INDEX do
        local owner = safe(GetHouseToursListingOwnerDisplayNameByIndex, listingType, i)
        if owner == nil or owner == "" then break end
        local c = safe(GetHouseToursListingCollectibleIdByIndex, listingType, i)
        local key = keyFor(owner, c)
        local entry = sv.catalog[key] or { fs = now }
        entry.o = owner
        entry.c = c
        entry.n = safe(GetHouseToursListingNicknameByIndex, listingType, i) or entry.n or ""
        local f = safe(GetHouseToursListingFurnitureCountByIndex, listingType, i)
        if f and entry.f and f ~= entry.f then
            entry.pf = entry.f      -- previous furniture count
            entry.fu = now          -- when the change was noticed (a remodel)
        end
        entry.f = f or entry.f
        entry.ls = now
        sv.catalog[key] = entry
        keys[#keys + 1] = key
    end
    return keys
end

local function normOwner(o)
    o = string.lower(zo_strtrim(tostring(o or "")))
    if o:sub(1, 1) ~= "@" then o = "@" .. o end
    return o
end

------------------------------------------------------------------------
-- friends and guildmates: who's who, read from your own friends list and guild rosters
------------------------------------------------------------------------
-- House-shaped marker, tinted with each guild's chat colour. /htf icons previews the choices.
local MARKER_ICONS = {
    "EsoUI/Art/Collections/collections_tabIcon_housing_up.dds",
    "EsoUI/Art/Icons/mapKey/mapKey_housing.dds",
    "EsoUI/Art/Collections/PrimaryHouse.dds",
}
-- friends: the game's own person silhouette (the icon Home Tours shows by your own name), untinted
local FRIEND_ICON = "EsoUI/Art/HouseTours/houseTours_listingIcon_localPlayer.dds"
local FRIEND_HEX = "7FD3D0"   -- tooltip text colour, close to the silhouette's teal
local roster = { friends = {}, guilds = {}, names = {}, colors = {}, built = false }

local function markerIcon()
    local i = (HomeTourFinder_SV and HomeTourFinder_SV.markerIcon) or 1
    return MARKER_ICONS[i] or MARKER_ICONS[1]
end

local function markersOn()
    return not (HomeTourFinder_SV and HomeTourFinder_SV.markersOff)
end

local function toHex(r, g, b)
    return string.format("%02X%02X%02X", math.floor((r or 1) * 255 + 0.5), math.floor((g or 1) * 255 + 0.5), math.floor((b or 1) * 255 + 0.5))
end

-- guild chat colours as set in your chat settings (falls back to soft defaults)
local DEFAULT_GUILD_COLORS = { "6FD66F", "6FB7FF", "FFB45A", "D78CFF", "FF7A7A" }
local function guildChatColor(i)
    local cats = { CHAT_CATEGORY_GUILD_1, CHAT_CATEGORY_GUILD_2, CHAT_CATEGORY_GUILD_3, CHAT_CATEGORY_GUILD_4, CHAT_CATEGORY_GUILD_5 }
    local cat = cats[i]
    if cat and type(GetChatCategoryColor) == "function" then
        local ok, r, g, b = pcall(GetChatCategoryColor, cat)
        if ok and r then return toHex(r, g, b), r, g, b end
    end
    local hex = DEFAULT_GUILD_COLORS[i] or "FFFFFF"
    return hex, tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

function HomeTourFinder.RebuildRoster()
    local friends, guilds, names, colors = {}, {}, {}, {}
    local me = string.lower(GetDisplayName() or "")
    local nf = (type(GetNumFriends) == "function" and GetNumFriends()) or 0
    for i = 1, nf do
        local ok, dn = pcall(GetFriendInfo, i)
        if ok and dn and dn ~= "" then friends[string.lower(dn)] = true end
    end
    local ng = (type(GetNumGuilds) == "function" and GetNumGuilds()) or 0
    for gi = 1, math.min(ng, 5) do
        local ok, gid = pcall(GetGuildId, gi)
        if ok and gid then
            names[gi] = (type(GetGuildName) == "function" and GetGuildName(gid)) or ("Guild " .. gi)
            local hex, r, g, b = guildChatColor(gi)
            colors[gi] = { hex = hex, r = r, g = g, b = b }
            local nm = (type(GetNumGuildMembers) == "function" and GetNumGuildMembers(gid)) or 0
            for mi = 1, nm do
                local ok2, dn = pcall(GetGuildMemberInfo, gid, mi)
                if ok2 and dn and dn ~= "" then
                    local k = string.lower(dn)
                    if k ~= me then
                        guilds[k] = guilds[k] or {}
                        table.insert(guilds[k], gi)
                    end
                end
            end
        end
    end
    roster.friends, roster.guilds, roster.names, roster.colors, roster.built = friends, guilds, names, colors, true
end

-- re-read only the colours (cheap; chat colours can change any time)
local function refreshRosterColors()
    for gi in pairs(roster.names) do
        local hex, r, g, b = guildChatColor(gi)
        roster.colors[gi] = { hex = hex, r = r, g = g, b = b }
    end
end

-- { friend = bool, guilds = { 1, 3 } } or nil
local function rosterInfo(owner)
    if not roster.built or not owner then return nil end
    local k = string.lower(zo_strtrim(tostring(owner)))
    if k:sub(1, 1) ~= "@" then k = "@" .. k end
    local f, g = roster.friends[k], roster.guilds[k]
    if not f and not g then return nil end
    return { friend = f and true or false, guilds = g or {} }
end

-- inline markers for our own lists: tinted house + guild number, friend icon
local function rosterMarkup(owner, size)
    if not markersOn() then return "" end
    local info = rosterInfo(owner)
    if not info then return "" end
    size = size or 18
    local out = {}
    if info.friend then
        out[#out + 1] = string.format("|t%d:%d:%s|t", size, size, FRIEND_ICON)
    end
    for _, gi in ipairs(info.guilds) do
        local c = roster.colors[gi] or { hex = "FFFFFF" }
        out[#out + 1] = string.format("|c%s|t%d:%d:%s:inheritcolor|t%d|r", c.hex, size, size, markerIcon(), gi)
    end
    return table.concat(out, "") .. " "
end

local function rosterTooltipLines(owner)
    local info = rosterInfo(owner)
    if not info then return {} end
    local lines = {}
    if info.friend then lines[#lines + 1] = "|c" .. FRIEND_HEX .. "On your friends list|r" end
    for _, gi in ipairs(info.guilds) do
        local c = roster.colors[gi] or { hex = "FFFFFF" }
        lines[#lines + 1] = string.format("|c%sGuild %d: %s|r", c.hex, gi, roster.names[gi] or "")
    end
    return lines
end

------------------------------------------------------------------------
-- 1.3.0: Houser's Ephemera marks. With Ephemera installed, homes where YOU found papers (and your own
-- homes with papers) get its parchment, like the game's star on homes you've recommended:
-- plain while papers are still to find, gold once you've found them all (your own homes are always gold).
-- Read from Ephemera's own saved data (HousersEphemera.sv): your record only, nothing is shared.
--   found["@owner/houseId"][n] = paper you found, seen[...] = papers that home has, mine[...] = papers you wrote
-- Ephemera's keys have no server; the same @name on NA and EU would share a mark (rare).
------------------------------------------------------------------------
HTF.EPH_GOLD = "FFD27F"
local ephIdx, ephBuilt = nil, -100000
local ephHouseIds = {}     -- collectible id -> house id

function HTF.EphemeraOn()
    return type(HousersEphemera) == "table" and type(HousersEphemera.sv) == "table" and not (root and root.ephOff)
end

function HTF.EphemeraIcon()
    local base = (type(HousersEphemera) == "table" and type(HousersEphemera.TEX) == "string") and HousersEphemera.TEX
        or "HousersEphemera/textures/"
    return base .. "icon_paper.dds"
end

local function ephCount(t)
    local n = 0
    if type(t) == "table" then for _ in pairs(t) do n = n + 1 end end
    return n
end

function HTF.BuildEphemeraIndex()
    ephIdx = {}
    ephBuilt = (GetFrameTimeMilliseconds and GetFrameTimeMilliseconds()) or 0
    if not HTF.EphemeraOn() then return end
    local esv = HousersEphemera.sv
    local me = normOwner(GetDisplayName())
    local function put(key, found, total, own)
        local o, h = tostring(key):match("^(.-)/(%d+)$")
        if not o or o == "" or o == "?" then return end
        local k = normOwner(o) .. "/" .. h
        local e = ephIdx[k] or { found = 0, total = 0 }
        if found > e.found then e.found = found; e.key = key end
        if total > e.total then e.total = total end
        if own then e.own = true end
        e.key = e.key or key
        ephIdx[k] = e
    end
    for key, f in pairs(esv.found or {}) do
        local n = ephCount(f)
        if n > 0 then put(key, n, ephCount(esv.seen and esv.seen[key]), false) end
    end
    for key, m in pairs(esv.mine or {}) do
        local n = ephCount(m)
        local o = tostring(key):match("^(.-)/%d+$")
        if n > 0 and o and normOwner(o) == me then put(key, 0, n, true) end
    end
end

-- { found, total, own, key } for an owner + house collectible, or nil
function HTF.EphemeraInfo(o, c)
    if not o or not c or not HTF.EphemeraOn() then return nil end
    local now = (GetFrameTimeMilliseconds and GetFrameTimeMilliseconds()) or 0
    if not ephIdx or now - ephBuilt > 5000 or now < ephBuilt then HTF.BuildEphemeraIndex() end
    local houseId = ephHouseIds[c]
    if houseId == nil then
        houseId = safe(GetCollectibleReferenceId, c) or 0
        ephHouseIds[c] = houseId
    end
    if houseId == 0 then return nil end
    return ephIdx[normOwner(o) .. "/" .. tostring(houseId)]
end

function HTF.EphemeraDone(e)
    return e ~= nil and (e.own or (e.total > 0 and e.found >= e.total))
end

-- inline icon for our own lists ("" when there's nothing to show)
function HTF.EphemeraMarkup(o, c, size)
    local e = HTF.EphemeraInfo(o, c)
    if not e then return "" end
    size = size or 18
    if HTF.EphemeraDone(e) then
        return string.format("|c%s|t%d:%d:%s:inheritcolor|t|r ", HTF.EPH_GOLD, size, size, HTF.EphemeraIcon())
    end
    return string.format("|t%d:%d:%s|t ", size, size, HTF.EphemeraIcon())
end

function HTF.EphemeraTooltipLines(o, c)
    local e = HTF.EphemeraInfo(o, c)
    if not e then return {} end
    local head = string.format("|t18:18:%s|t |c%sHouser's Ephemera:|r ", HTF.EphemeraIcon(), HTF.EPH_GOLD)
    if e.own then
        return { head .. string.format("your home has %d paper%s", e.total, e.total == 1 and "" or "s") }
    elseif e.total > 0 and e.found >= e.total then
        return { head .. string.format("|c%sall %d paper%s found|r", HTF.EPH_GOLD, e.total, e.total == 1 and "" or "s") }
    elseif e.total > 0 then
        return { head .. string.format("%d of %d papers found - more to find!", e.found, e.total) }
    end
    return { head .. string.format("%d paper%s found", e.found, e.found == 1 and "" or "s") }
end

-- right-click: open this home's papers in Ephemera's collection (homes where you've found some)
function HTF.AddEphemeraMenuItem(o, c)
    local e = HTF.EphemeraInfo(o, c)
    local C = type(HousersEphemera) == "table" and HousersEphemera.Collection
    if not e or e.own or e.found == 0 or not e.key or type(C) ~= "table" or type(C.OpenHome) ~= "function" then return end
    AddMenuItem("Reread this home's papers", function() pcall(C.OpenHome, e.key) end)
end

function HTF.RefreshEphemeraMarks()
    HTF.BuildEphemeraIndex()
    pcall(function()
        local r = HOUSE_TOURS_SEARCH_RESULTS_KEYBOARD
        if r and r.gridList and not r.control:IsHidden() then r:RefreshGridList() end
    end)
    pcall(function() if HTF.RefreshSearch then HTF.RefreshSearch() end end)
    pcall(function() if HTF.RefreshCollections then HTF.RefreshCollections() end end)
    pcall(function() if HTF.RefreshAwards then HTF.RefreshAwards() end end)
end

-- Markers on the game's own Home Tours tiles (Recommended / Browse / Favorites).
-- Each tile gets a row of small houses under the favorite heart: one per shared guild
-- (tinted with that guild's chat colour, guild number on it), plus the person silhouette
-- for friends. Everything is wrapped in pcall: if a game patch changes the tiles,
-- the markers just don't show - the Home Tours screen itself is never touched.
local TILE_MARK_SIZE = 30
local function tileSlot(control, i)
    control.htfMarks = control.htfMarks or {}
    local s = control.htfMarks[i]
    if s then return s end
    local base = control:GetName() .. "HTFMark" .. i
    local tex = WINDOW_MANAGER:CreateControl(base, control, CT_TEXTURE)
    tex:SetDimensions(TILE_MARK_SIZE, TILE_MARK_SIZE)
    tex:SetDrawLevel(12)
    local lbl = WINDOW_MANAGER:CreateControl(base .. "Num", tex, CT_LABEL)
    lbl:SetFont("ZoFontGameBold")
    lbl:SetAnchor(CENTER, tex, CENTER, 0, 3)
    lbl:SetDrawLevel(13)
    lbl:SetColor(1, 1, 1, 1)
    s = { tex = tex, lbl = lbl }
    control.htfMarks[i] = s
    return s
end

local function decorateTile(tile, data)
    local control = tile and tile.control
    if not control then return end
    local marks = {}
    if markersOn() and data and data.GetOwnerDisplayName then
        local info = rosterInfo(data:GetOwnerDisplayName())
        if info then
            -- friend first, then guilds in number order
            if info.friend then marks[#marks + 1] = { friend = true } end
            for _, gi in ipairs(info.guilds) do marks[#marks + 1] = { guild = gi } end
        end
    end
    local used = #marks
    -- up to 3 per row under the favorite heart; 4+ shrink a little and wrap to a second row
    local size = used > 3 and 24 or TILE_MARK_SIZE
    local perRow = 3
    for i = 1, math.max(used, control.htfMarks and #control.htfMarks or 0) do
        local s = tileSlot(control, i)
        local m = marks[i]
        if m then
            s.tex:SetDimensions(size, size)
            s.tex:ClearAnchors()
            local row = math.floor((i - 1) / perRow)
            local inRow = math.min(perRow, used - row * perRow)
            local col = (i - 1) % perRow
            -- each row reads left to right, right-aligned under the heart
            s.tex:SetAnchor(TOPRIGHT, control, TOPRIGHT, -10 - (inRow - 1 - col) * (size + 2), 46 + row * (size + 2))
            if m.friend then
                s.tex:SetTexture(FRIEND_ICON)
                s.tex:SetColor(1, 1, 1, 1)          -- the icon's own colour
                s.lbl:SetHidden(true)
            else
                local c = roster.colors[m.guild] or { r = 1, g = 1, b = 1 }
                s.tex:SetTexture(markerIcon())
                s.tex:SetColor(c.r, c.g, c.b, 1)
                s.lbl:SetText(tostring(m.guild))
                s.lbl:SetHidden(false)
            end
            s.tex:SetHidden(false)
        else
            s.tex:SetHidden(true)
        end
    end
    pcall(HTF.DecorateTileStatus, tile, data, used, size)
end

-- 1.2.0: your visit dot (red = visited, green = reworked since) or the skip arrow, to the left of the
-- friend/guild markers; skipped tiles are dimmed (never removed). Unvisited tiles get no dot, to keep Browse clean.
function HTF.DecorateTileStatus(tile, data, used, size)
    local control = tile.control
    local o = data and data.GetOwnerDisplayName and data:GetOwnerDisplayName()
    local c = data and data.GetCollectibleId and data:GetCollectibleId()
    local mine = o and normOwner(o) == normOwner(GetDisplayName())
    local skipped = (o and c and not mine and HTF.AnySkipped(CURRENT_WORLD)) and HTF.IsSkipped(CURRENT_WORLD, o, c) or false
    local st = (o and c and not mine and HTF.VisitStatus) and HTF.VisitStatus(CURRENT_WORLD, o, c) or "never"
    local dot = control.htfDot
    if (skipped or st ~= "never") and not dot then
        dot = WINDOW_MANAGER:CreateControl(control:GetName() .. "HTFDot", control, CT_TEXTURE)
        dot:SetDrawLevel(12)
        control.htfDot = dot
    end
    if dot then
        if skipped or st ~= "never" then
            local inRow = math.min(3, used or 0)
            -- the skip arrow is drawn on the tile, so it fades with it: make it big and bright to still read at 40%
            local ds = skipped and 40 or 20
            dot:SetDimensions(ds, ds)
            dot:ClearAnchors()
            dot:SetAnchor(TOPRIGHT, control, TOPRIGHT, -10 - inRow * ((size or TILE_MARK_SIZE) + 2), 46 + math.floor(((size or TILE_MARK_SIZE) - ds) / 2))
            if skipped then
                dot:SetTexture(HTF.SkipIcon())
                dot:SetColor(1, 0.9, 0.6, 1)
            else
                dot:SetTexture("EsoUI/Art/Buttons/radioButtonDown.dds")
                if st == "changed" then dot:SetColor(0.25, 0.82, 0.38, 1) else dot:SetColor(0.88, 0.25, 0.25, 1) end
            end
            dot:SetHidden(false)
        else
            dot:SetHidden(true)
        end
    end
    -- dim skipped tiles; only undo a dim we made ourselves, so the game's own fades are left alone
    if skipped then
        control:SetAlpha(0.4)
        control.htfDimmed = true
    elseif control.htfDimmed then
        control:SetAlpha(1)
        control.htfDimmed = nil
    end
    local dotW = (dot and not dot:IsHidden()) and dot:GetWidth() or 0
    local ok, ephLeft = pcall(HTF.DecorateTileEphemera, control, o, c, used, size, dotW)
    pcall(HTF.DecorateTileAward, control, o, c, used, size, dotW, ok and ephLeft or nil)
end

-- 1.3.0: the Ephemera parchment, left of the visit dot (or in its place), under the favorite heart
function HTF.DecorateTileEphemera(control, o, c, used, size, dotW)
    local e = (o and c) and HTF.EphemeraInfo(o, c) or nil
    local tex = control.htfEph
    if not e then
        if tex then tex:SetHidden(true) end
        return
    end
    if not tex then
        tex = WINDOW_MANAGER:CreateControl(control:GetName() .. "HTFEph", control, CT_TEXTURE)
        tex:SetDrawLevel(12)
        control.htfEph = tex
    end
    local sz = size or TILE_MARK_SIZE
    local s = 24
    local inRow = math.min(3, used or 0)
    local x = -10 - inRow * (sz + 2) - ((dotW or 0) > 0 and (dotW + 4) or 0)
    tex:SetDimensions(s, s)
    tex:ClearAnchors()
    tex:SetAnchor(TOPRIGHT, control, TOPRIGHT, x, 46 + math.floor((sz - s) / 2))
    tex:SetTexture(HTF.EphemeraIcon())
    if HTF.EphemeraDone(e) then tex:SetColor(1, 0.82, 0.5, 1) else tex:SetColor(1, 1, 1, 1) end
    tex:SetHidden(false)
    return x - s           -- its left edge, so the trophy can sit beside it
end

HTF.TROPHY_ICONS = {
    "EsoUI/Art/Journal/journal_tabIcon_leaderboard_up.dds",
    "EsoUI/Art/Campaign/campaignBrowser_indexIcon_specialEvents_up.dds",
    "EsoUI/Art/Journal/journal_tabIcon_achievements_up.dds",
}
function HTF.TrophyIcon()
    local i = root and root.trophyIcon or 1
    return HTF.TROPHY_ICONS[i] or HTF.TROPHY_ICONS[1]
end

-- 1.4.0: contest trophy on the game's own tiles, coloured by the best placing (gold, silver, bronze,
-- blue placed, purple special mention), left of the parchment / visit dot. /htf trophies turns it off.
function HTF.DecorateTileAward(control, o, c, used, size, dotW, leftOf)
    -- Houseborn gets a trophy cup; any other contest keeps the ribbon the addon's lists use
    local tier = (root and not root.trophyOff and o and c and HTF.AwardBest) and HTF.AwardBest(CURRENT_WORLD, o, c) or nil
    local hb = tier and HTF.AwardBestIn(CURRENT_WORLD, o, c, "houseborn")
    if hb then tier = hb end
    local tex = control.htfAward
    if not tier then
        if tex then tex:SetHidden(true) end
        return
    end
    if not tex then
        tex = WINDOW_MANAGER:CreateControl(control:GetName() .. "HTFAward", control, CT_TEXTURE)
        tex:SetDrawLevel(12)
        control.htfAward = tex
    end
    local sz = size or TILE_MARK_SIZE
    local s = 26
    local x = leftOf and (leftOf - 4)
        or (-10 - math.min(3, used or 0) * (sz + 2) - ((dotW or 0) > 0 and (dotW + 4) or 0))
    tex:SetDimensions(s, s)
    tex:ClearAnchors()
    tex:SetAnchor(TOPRIGHT, control, TOPRIGHT, x, 46 + math.floor((sz - s) / 2))
    tex:SetTexture(hb and HTF.TrophyIcon() or HTF.AwardTexture())
    local r, g, b = HTF.AwardColor(tier)
    tex:SetColor(r, g, b, 1)
    tex:SetHidden(false)
end

local function tileTooltipExtra(tile)
    if not tile or not tile.listingData or not tile:IsMousedOver() then return end
    local d = tile.listingData
    local o = d:GetOwnerDisplayName()
    local c = d.GetCollectibleId and d:GetCollectibleId()
    local lines = {}
    -- 1.2.1: the build's full title first - the tile itself cuts long titles off
    local title = d.GetNickname and d:GetNickname() or ""
    if title ~= "" then lines[#lines + 1] = '|cFFFFFF"' .. title .. '"|r' end
    if c and o and root and not root.trophyOff and HTF.AwardLines then
        for _, l in ipairs(HTF.AwardLines(CURRENT_WORLD, o, c) or {}) do lines[#lines + 1] = l end
    end
    if c and o and normOwner(o) ~= normOwner(GetDisplayName()) and HTF.VisitTooltipLines then
        for _, l in ipairs(HTF.VisitTooltipLines(CURRENT_WORLD, o, c)) do
            if l ~= "Not visited yet" then lines[#lines + 1] = l end
        end
    end
    if c and o then
        for _, l in ipairs(HTF.EphemeraTooltipLines(o, c)) do lines[#lines + 1] = l end
    end
    if markersOn() then
        for _, l in ipairs(rosterTooltipLines(o)) do lines[#lines + 1] = l end
    end
    for _, l in ipairs(lines) do
        InformationTooltip:AddLine(l, "", 1, 1, 1)
    end
end

------------------------------------------------------------------------
-- 1.4.0: skipped homes leave the game's own Recommended and Browse lists (not Favorites: you chose those).
-- They stay out until the home grows (item count goes up), then come back by themselves, the same
-- second chance the skip has always had. Optional: hide tiny listings too (/htf hidebelow 25).
--   root.hideSkipped  : nil/true = hide skipped homes (default), false = only dim them (the 1.2 look)
--   root.hideBelow    : nil = off, or a number of items; listings with fewer are hidden from those lists
------------------------------------------------------------------------
HTF.HIDE_IN = { [0] = true, [BROWSE_TYPE] = true }      -- 0 recommended, 1 browse (on HTF: the main chunk is near Lua's 200-local limit)
HTF.hiddenCount = 0

-- should this listing stay out of the game's Recommended / Browse list?
function HTF.HideFromBrowse(data)
    if not root or not data or not data.GetOwnerDisplayName then return false end
    local o = data:GetOwnerDisplayName()
    local c = data.GetCollectibleId and data:GetCollectibleId()
    if not o or not c or normOwner(o) == normOwner(GetDisplayName()) then return false end
    local f = data.GetFurnitureCount and data:GetFurnitureCount()
    if root.hideBelow and f and f < root.hideBelow then return true end
    if root.hideSkipped == false or not HTF.AnySkipped(CURRENT_WORLD) then return false end
    local s = HTF.SkipInfo(CURRENT_WORLD, o, c)
    if not s then return false end
    -- the catalog may not have caught up with this search yet: a home that has grown is back right away
    if f and s.fc and f > s.fc then return false end
    return true
end

function HTF.HookBrowseFilter()
    local m = HOUSE_TOURS_SEARCH_MANAGER
    if not m or HTF.browseFilterHooked or type(m.GetSortedSearchResults) ~= "function" then return end
    HTF.browseFilterHooked = true
    local original = m.GetSortedSearchResults
    m.GetSortedSearchResults = function(self, listingType, ...)
        local results = original(self, listingType, ...)
        if not HTF.HIDE_IN[listingType] or type(results) ~= "table" then return results end
        local ok, kept, hidden = pcall(function()
            local out, n = {}, 0
            for _, data in ipairs(results) do
                if HTF.HideFromBrowse(data) then n = n + 1 else out[#out + 1] = data end
            end
            return out, n
        end)
        if not ok then return results end        -- never break the game's list
        HTF.hiddenCount = hidden
        return kept
    end
end

-- redraw the game's list after a setting changes
function HTF.RefreshGameBrowse()
    local kb = HOUSE_TOURS_SEARCH_RESULTS_KEYBOARD
    if kb and kb.RefreshGridList then pcall(function() kb:RefreshGridList() end) end
end

local function hookTiles()
    local cls = ZO_HouseToursSearchResultsTile_Keyboard
    if not cls or HomeTourFinder.tilesHooked then return false end
    if type(cls.LayoutPlatform) ~= "function" then return false end
    ZO_PostHook(cls, "LayoutPlatform", function(self, data) pcall(decorateTile, self, data) end)
    if type(cls.RefreshMouseoverVisuals) == "function" then
        ZO_PostHook(cls, "RefreshMouseoverVisuals", function(self) pcall(tileTooltipExtra, self) end)
    end
    -- right-click a tile: our items go at the end of the game's own menu
    if type(cls.ShowContextMenu) == "function" then
        ZO_PostHook(cls, "ShowContextMenu", function(self)
            pcall(function()
                local d = self.listingData
                if not d or (d.IsOwnedByLocalPlayer and d:IsOwnedByLocalPlayer()) then return end
                local o, c = d:GetOwnerDisplayName(), d:GetCollectibleId()
                local n = d.GetNickname and d:GetNickname() or ""
                local anchor = self.control
                AddMenuItem("Send a sweetroll (tip optional)...", function() HTF.ShowThanksMenu(anchor, o, c, n, CURRENT_WORLD) end)
                AddMenuItem("Add to My Collections...", function()
                    zo_callLater(function() HTF.PickFolderAndAdd(anchor, { o = o, c = c, w = CURRENT_WORLD, n = n }) end, 50)
                end)
                local tile = self
                HTF.AddEphemeraMenuItem(o, c)
                HTF.AddSkipMenuItem(CURRENT_WORLD, o, c, n, function() pcall(decorateTile, tile, tile.listingData) end)
                ShowMenu(anchor)
            end)
        end)
    end
    HomeTourFinder.tilesHooked = true
    return true
end

-- The UserID the game's Browse search actually used, and that search's id.
local function browseFilterInfo()
    local m = HOUSE_TOURS_SEARCH_MANAGER
    if not m then return nil, nil end
    local name, sid
    pcall(function()
        local f = m:GetSearchFilters(BROWSE_TYPE)
        if f and f.GetDisplayName then name = f:GetDisplayName() end
    end)
    pcall(function() sid = m:GetSearchId(BROWSE_TYPE) end)
    return name, sid
end

------------------------------------------------------------------------
-- contest awards (HomeTourFinderAwards.lua + your own, stored in root.myAwards)
------------------------------------------------------------------------
-- Ribbon colour by placing: 1 gold, 2 silver, 3 bronze, 4-5 blue, special mention purple.
local AWARD_ICON = "EsoUI/Art/Journal/journal_tabIcon_achievements_up.dds"
local TIERS = {
    [1] = { col = "FFD24A", label = "Gold" },
    [2] = { col = "E2E6EE", label = "Silver" },
    [3] = { col = "D98A45", label = "Bronze" },
    [4] = { col = "5AA8FF", label = "Placed" },
    [5] = { col = "B47CFF", label = "Special mention" },
}
local TIER_MENTION, TIER_PLACED = 5, 4
local awardIndex = {}   -- [key] = { list = { {text, tier, contest} }, best = tier }
local awardOwners = {}  -- ["world|@owner"] = true: quick "could this builder have an award?" check

local function ordinal(n)
    local suf = "th"
    if n == 1 then suf = "st" elseif n == 2 then suf = "nd" elseif n == 3 then suf = "rd" end
    return n .. suf
end

-- house names compared loosely ("The Gorinir Estate" = "Gorinir Estate", "Wraithome" typos aside)
local function looseHouse(h)
    h = string.lower(zo_strtrim(h or ""))
    h = h:gsub("^the%s+", "")
    h = h:gsub("[^%w]", "")
    return h
end

local function awardKey(w, o, houseName)
    return tostring(w) .. "|" .. normOwner(o) .. "|" .. looseHouse(houseName)
end

local function tierForPlace(r)
    if r == 1 or r == 2 or r == 3 then return r end
    return TIER_PLACED
end

-- your own typed awards: guess the colour from the words
local function tierFromText(t)
    t = string.lower(t or "")
    if t:find("1st") or t:find("first") or t:find("winner") or t:find("gold") then return 1 end
    if t:find("2nd") or t:find("second") or t:find("silver") then return 2 end
    if t:find("3rd") or t:find("third") or t:find("bronze") then return 3 end
    if t:find("%dth") or t:find("fourth") or t:find("fifth") then return TIER_PLACED end
    return TIER_MENTION
end

local function addToIndex(k, text, tier, contest)
    local slot = awardIndex[k] or { list = {}, best = 99 }
    table.insert(slot.list, { text = text, tier = tier, contest = contest or "" })
    if tier < slot.best then slot.best = tier end
    awardIndex[k] = slot
end

local function awardIdKey(w, o, houseId)
    return tostring(w) .. "|" .. normOwner(o) .. "|#" .. tostring(houseId)
end

function HTF.BuildAwardIndex()
    awardIndex = {}
    for _, a in ipairs(HTF.awardsData or {}) do
        local id = a.id or (HTF.ResolveHouseId and HTF.ResolveHouseId(a))
        local k = id and awardIdKey(a.w, a.o, id) or awardKey(a.w, a.o, a.h)
        local tier, place
        if a.r then
            tier, place = tierForPlace(a.r), ordinal(a.r) .. " place"
        elseif a.m then
            tier, place = TIER_MENTION, a.m
        else
            tier, place = tierFromText(a.p), a.p or ""     -- older one-string entries
        end
        local parts = { a.a }
        if a.cat and a.cat ~= "" then parts[#parts + 1] = a.cat end
        if place ~= "" then parts[#parts + 1] = place end
        local text = table.concat(parts, ", ")
        if a.t and a.t ~= "" then text = text .. ' - "' .. a.t .. '"' end
        addToIndex(k, text, tier, a.a)
    end
    for _, contest in pairs((root and root.importedAwards) or {}) do
        for _, a in ipairs(contest.list or {}) do
            local k = awardIdKey(a.w, a.o, a.id or (HTF.ResolveHouseId and HTF.ResolveHouseId(a)))
            local place = a.r and (ordinal(a.r) .. " place") or (a.m or "")
            local parts = { contest.name }
            if a.cat and a.cat ~= "" then parts[#parts + 1] = a.cat end
            if place ~= "" then parts[#parts + 1] = place end
            local text = table.concat(parts, ", ")
            if a.t and a.t ~= "" then text = text .. ' - "' .. a.t .. '"' end
            addToIndex(k, text .. " (imported)", a.r and tierForPlace(a.r) or TIER_MENTION, contest.name)
        end
    end
    for k, list in pairs((root and root.myAwards) or {}) do
        for _, t in ipairs(list) do
            addToIndex(k, t .. " (added by you)", tierFromText(t), t)
        end
    end
    for _, slot in pairs(awardIndex) do
        table.sort(slot.list, function(x, y) return x.tier < y.tier end)
    end
    awardOwners = {}
    for k in pairs(awardIndex) do
        local wo = k:match("^(.-|@[^|]*)|")
        if wo then awardOwners[wo] = true end
    end
end

local function awardSlot(w, o, c)
    -- most builders have no award: skip the slower lookups for them (matters with big catalogs)
    if not awardOwners[tostring(w) .. "|" .. normOwner(o)] then return nil end
    local byName = awardIndex[awardKey(w, o, houseNameFor(c))]
    local houseId = safe(GetCollectibleReferenceId, c)
    local byId = houseId and awardIndex[awardIdKey(w, o, houseId)]
    if byId and byName then
        -- a house can have awards keyed both ways (e.g. 2026 by id, your own by name)
        local merged = { list = {}, best = math.min(byId.best, byName.best) }
        for _, x in ipairs(byId.list) do merged.list[#merged.list + 1] = x end
        for _, x in ipairs(byName.list) do merged.list[#merged.list + 1] = x end
        table.sort(merged.list, function(x, y) return x.tier < y.tier end)
        return merged
    end
    return byId or byName
end

------------------------------------------------------------------------
-- 1.2.0: "Hosted by" - which guild(s) ran a contest. Plain text, so Discord-only guilds
-- (e.g. The Real Endgame) work as well as in-game ones. Stored per contest name:
--   root.contestHosts["secret realm"] = "DDA"
-- Built-in defaults below; anything you set yourself wins.
------------------------------------------------------------------------
HTF.DEFAULT_HOSTS = {
    { pattern = "houseborn", host = "DDA & The Real Endgame" },
}
-- "dda, the real endgame" / "DDA + TRE" / "DDA & TRE" -> "DDA & The Real Endgame"-style tidy list
function HTF.NormalizeHost(text)
    local parts = {}
    for part in (tostring(text or "") .. ","):gmatch("([^,&+/]+)[,&+/]") do
        part = zo_strtrim(part):gsub("%s+", " ")
        if part ~= "" and part:lower() ~= "and" then parts[#parts + 1] = part end
    end
    return table.concat(parts, " & ")
end
function HTF.HostFor(contestName)
    if not contestName or contestName == "" then return nil end
    local k = string.lower(contestName)
    local h = root and root.contestHosts and root.contestHosts[k]
    if h ~= nil then return h ~= "" and h or nil end
    for _, d in ipairs(HTF.DEFAULT_HOSTS) do
        if k:find(d.pattern, 1, true) then return d.host end
    end
    return nil
end
function HTF.SetHost(contestName, text)
    root.contestHosts = root.contestHosts or {}
    root.contestHosts[string.lower(contestName)] = HTF.NormalizeHost(text)   -- "" = deliberately none
    if root.contestHosts[string.lower(contestName)] ~= "" then
        root.recentHosts = root.recentHosts or {}
        local h = root.contestHosts[string.lower(contestName)]
        for i = #root.recentHosts, 1, -1 do if root.recentHosts[i] == h then table.remove(root.recentHosts, i) end end
        table.insert(root.recentHosts, 1, h)
        while #root.recentHosts > 8 do table.remove(root.recentHosts) end
    end
end
-- an in-game guild matching a host name, by full name or by its initials ("Divine Design Alliance" = "DDA")
function HTF.GuildForHost(part)
    local p = string.lower(zo_strtrim(part or ""))
    if p == "" then return nil end
    if not roster.built then pcall(HomeTourFinder.RebuildRoster) end
    for gi, nm in pairs(roster.names or {}) do
        local full = string.lower(nm or "")
        local initials = full:gsub("(%w)%w*", "%1"):gsub("[^%w]", "")
        if full ~= "" and (p == full or p == initials) then return gi end
    end
    return nil
end
-- the host with each in-game guild tinted in its chat colour
function HTF.HostMarkup(host)
    if not host or host == "" then return "" end
    local out = {}
    for part in (host .. " & "):gmatch("(.-)%s&%s") do
        local gi = HTF.GuildForHost(part)
        local c = gi and roster.colors[gi]
        out[#out + 1] = c and string.format("|c%s%s|r", c.hex, part) or part
    end
    return table.concat(out, " & ")
end

-- award lines for an owner + house collectible on a server (nil if none)
local function awardsFor(w, o, c)
    local slot = awardSlot(w, o, c)
    if not slot then return nil end
    local out = {}
    for i, a in ipairs(slot.list) do
        local host = HTF.HostFor(a.contest)
        out[i] = string.format("|c%s%s|r  %s%s", TIERS[a.tier].col, TIERS[a.tier].label,
            host and (HTF.HostMarkup(host) .. " - ") or "", a.text)
    end
    return out
end

-- coloured ribbon for the best placing, or "" if none
local function awardIcon(w, o, c)
    local slot = awardSlot(w, o, c)
    if not slot then return "" end
    local t = TIERS[slot.best] or TIERS[TIER_MENTION]
    return string.format("|c%s|t22:22:%s:inheritcolor|t|r ", t.col, AWARD_ICON)
end

local function bestTier(w, o, c)
    local slot = awardSlot(w, o, c)
    return slot and slot.best or nil
end
-- 1.4.0: for the trophies on the game's own tiles (drawn by code above this point in the file)
HTF.AwardBest = function(w, o, c) return bestTier(w, o, c) end
HTF.AwardLines = function(w, o, c) return awardsFor(w, o, c) end
HTF.AwardTexture = function() return AWARD_ICON end
-- best placing in contests whose name contains `word` (e.g. "houseborn"), or nil
HTF.AwardBestIn = function(w, o, c, word)
    local slot = awardSlot(w, o, c)
    if not slot then return nil end
    local best
    for _, a in ipairs(slot.list) do
        if string.lower(a.contest or ""):find(word, 1, true) and (not best or a.tier < best) then best = a.tier end
    end
    return best
end
HTF.AwardColor = function(tier)
    local t = TIERS[tier] or TIERS[TIER_MENTION]
    local h = t.col
    return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255
end

local function hasContest(w, o, c, word)
    local slot = awardSlot(w, o, c)
    if not slot then return false end
    for _, a in ipairs(slot.list) do
        if string.lower(a.text):find(word, 1, true) then return true end
    end
    return false
end

local function addMyAward(w, o, c, text)
    text = zo_strtrim(text or "")
    if text == "" then return end
    root.myAwards = root.myAwards or {}
    local k = awardKey(w, o, houseNameFor(c))
    root.myAwards[k] = root.myAwards[k] or {}
    table.insert(root.myAwards[k], text)
    HTF.BuildAwardIndex()
    msg("award added: " .. text)
end

local function clearMyAwards(w, o, c)
    if root.myAwards then root.myAwards[awardKey(w, o, houseNameFor(c))] = nil end
    HTF.BuildAwardIndex()
end

local function hasMyAwards(w, o, c)
    return root.myAwards and root.myAwards[awardKey(w, o, houseNameFor(c))] ~= nil
end

------------------------------------------------------------------------
-- visited tracking (every time you load into someone else's house)
------------------------------------------------------------------------
-- status dots: empty = never visited, red = visited and unchanged,
-- green = visited but reworked since (furniture count changed)
local DOTS = {
    never   = "|c9A9A9A|t14:14:EsoUI/Art/Buttons/radioButtonUp.dds:inheritcolor|t|r ",
    same    = "|cE04040|t14:14:EsoUI/Art/Buttons/radioButtonDown.dds:inheritcolor|t|r ",
    changed = "|c40D060|t14:14:EsoUI/Art/Buttons/radioButtonDown.dds:inheritcolor|t|r ",
}

local function visitKey(w, o, c)
    return tostring(w) .. "|" .. normOwner(o) .. "|" .. tostring(c)
end

local function visitInfo(w, o, c)
    return root and root.visits and root.visits[visitKey(w, o, c)]
end

local function recordVisit()
    local houseId = safe(GetCurrentZoneHouseId) or 0
    if houseId == 0 then return end
    local owner = safe(GetCurrentHouseOwner) or ""
    if owner == "" or normOwner(owner) == normOwner(GetDisplayName()) then return end
    local c = safe(GetCollectibleIdForHouse, houseId)
    if not c then return end
    root.visits = root.visits or {}
    local k = visitKey(CURRENT_WORLD, owner, c)
    local now = GetTimeStamp()
    local v = root.visits[k] or { n = 0 }
    -- a /reloadui inside the same house isn't a new visit
    if not (v.last and now - v.last < 600) then v.n = v.n + 1 end
    v.first = v.first or now
    v.last = now
    local e = (CURRENT_WORLD and sv and sv.catalog) and sv.catalog[keyFor(owner, c)] or nil
    v.f = e and e.f or v.f      -- furniture count when you were there
    root.visits[k] = v
end
HTF.RecordVisit = recordVisit

local function visitLine(v)
    if not v then return nil end
    local ds = safe(GetDateStringFromTimestamp, v.last) or ""
    return string.format("Visited %d time%s%s", v.n, v.n == 1 and "" or "s", ds ~= "" and (", last " .. ds) or "")
end

-- "never", "same" or "changed" (+ change in items) for an owner/house on a server
local function visitStatus(w, o, c)
    local v = visitInfo(w, o, c)
    if not v then return "never", 0 end
    if w == CURRENT_WORLD and sv then
        local e = sv.catalog[keyFor(o, c)]
        if e and e.f and v.f and e.f ~= v.f then return "changed", e.f - v.f end
        if e and e.fu and e.fu > v.last then return "changed", (e.f or 0) - (e.pf or 0) end
    end
    return "same", 0
end

HTF.VisitStatus = visitStatus
HTF.VisitInfo = visitInfo

------------------------------------------------------------------------
-- private skip list (1.2.0): homes you don't want turning up in your searches.
-- Kept ONLY in your own SavedVariables (root.skipped) - never in copy text, shared lists,
-- exports or anything sent to anyone. Wording stays neutral: "skip", nothing else.
--   root.skipped[world]["@owner|collectibleId"] = { t = when, fc = item count when skipped, n = title }
--   Second chance: if the home's item count goes UP after you skipped it, the skip lifts by itself
--   and root.skipLifted[world][key] = { t = when, d = items added } feeds a friendly tooltip line.
------------------------------------------------------------------------
-- 1.2.0: saved homes with a photo link get a small picture icon in FRONT of the name
-- (the old "[photo]" tag after the name was cut off on long names). Real furnishing icons, so they exist in game.
HTF.PHOTO_ICONS = {
    "/esoui/art/icons/housing_sum_inc_paintingwood005.dds",            -- Painting of Summerset Coast, Refined
    "/esoui/art/icons/housing_sum_inc_paintingwood003.dds",            -- Painting of High Elf Tower, Refined
    "/esoui/art/icons/housing_bre_inc_painting_elegant007.dds",        -- Painting of Jungle, Sturdy
    "/esoui/art/icons/housing_uni_inc_housingpaintingbalfoyen001.dds", -- Painting: Arrival at Bal Foyen
}
function HTF.PhotoIcon()
    local i = root and root.photoIcon or 1
    return HTF.PHOTO_ICONS[i] or HTF.PHOTO_ICONS[1]
end
function HTF.HasPhoto(h) return h and h.photo and h.photo ~= "" end
function HTF.PhotoMarkup(h)
    if not HTF.HasPhoto(h) then return "" end
    return string.format("|t18:18:%s|t ", HTF.PhotoIcon())
end

HTF.SKIP_ICONS = {
    "EsoUI/Art/Inventory/inventory_tabIcon_bow_up.dds",
    "EsoUI/Art/Icons/ability_bow_001.dds",
    "EsoUI/Art/Miscellaneous/indicator_arrow.dds",
}
HTF.SKIP_HEX = "D0A060"
function HTF.SkipIcon()
    local i = root and root.skipIcon or 1
    return HTF.SKIP_ICONS[i] or HTF.SKIP_ICONS[1]
end
function HTF.SkipKey(o, c) return normOwner(o) .. "|" .. tostring(c) end
function HTF.SkipTable(w, make)
    if not root then return nil end
    if make then
        root.skipped = root.skipped or {}
        root.skipped[w] = root.skipped[w] or {}
    end
    return root.skipped and root.skipped[w]
end
function HTF.AnySkipped(w)
    local t = HTF.SkipTable(w or CURRENT_WORLD)
    return t ~= nil and next(t) ~= nil
end

-- the skip record, or nil. Lifts the skip (second chance) when the item count has gone up.
function HTF.SkipInfo(w, o, c)
    local t = HTF.SkipTable(w)
    if not t or not o or not c then return nil end
    local k = HTF.SkipKey(o, c)
    local s = t[k]
    if not s then return nil end
    if w == CURRENT_WORLD and sv then
        local e = sv.catalog[keyFor(o, c)]
        if e and e.f then
            if not s.fc then
                s.fc = e.f
            elseif e.f > s.fc then
                t[k] = nil
                root.skipLifted = root.skipLifted or {}
                root.skipLifted[w] = root.skipLifted[w] or {}
                root.skipLifted[w][k] = { t = GetTimeStamp(), d = e.f - s.fc }
                local title = (e.n and e.n ~= "") and ('"' .. e.n .. '" by ') or ""
                msg(string.format("a home you skipped, %s%s, has added %d items since - it's back in your searches.", title, o, e.f - s.fc))
                return nil
            end
        end
    end
    return s
end

function HTF.IsSkipped(w, o, c) return HTF.SkipInfo(w, o, c) ~= nil end

function HTF.SkipHome(w, o, c, title)
    if not o or not c then return end
    if normOwner(o) == normOwner(GetDisplayName()) then alert("That's your own home - nothing to skip.") return end
    local e = (w == CURRENT_WORLD and sv) and sv.catalog[keyFor(o, c)] or nil
    local t = HTF.SkipTable(w, true)
    local k = HTF.SkipKey(o, c)
    t[k] = { t = GetTimeStamp(), fc = e and e.f or nil, n = (title and title ~= "") and title or (e and e.n) or nil }
    if root.skipLifted and root.skipLifted[w] then root.skipLifted[w][k] = nil end
    msg(string.format("skipped %s - only you can see this. It's hidden from Name Search (type !skipped to see your list); right-click > Unskip to undo.", o))
    HTF.RefreshAfterSkip()
end

function HTF.UnskipHome(w, o, c)
    local t = HTF.SkipTable(w)
    local k = HTF.SkipKey(o, c)
    if not t or not t[k] then msg("that home isn't on your skip list.") return end
    t[k] = nil
    msg(string.format("%s is back in your searches.", o))
    HTF.RefreshAfterSkip()
end

function HTF.RefreshAfterSkip()
    pcall(function() if HTF.RefreshSearch then HTF.RefreshSearch() end end)
    pcall(function() if HTF.RefreshCollections then HTF.RefreshCollections() end end)
    pcall(function() if HTF.RefreshAwards then HTF.RefreshAwards() end end)
end

-- one menu line that skips or unskips, for every right-click menu
function HTF.AddSkipMenuItem(w, o, c, title, after)
    if not o or not c or normOwner(o) == normOwner(GetDisplayName()) then return end
    if HTF.IsSkipped(w, o, c) then
        AddMenuItem("Unskip (back in my searches)", function() HTF.UnskipHome(w, o, c); if after then after() end end)
    else
        AddMenuItem("Skip this home (private)", function() HTF.SkipHome(w, o, c, title); if after then after() end end)
    end
end

function HTF.SkippedCount(w)
    local n = 0
    for _ in pairs(HTF.SkipTable(w or CURRENT_WORLD) or {}) do n = n + 1 end
    return n
end

local function statusDot(w, o, c)
    if HTF.AnySkipped(w) and HTF.IsSkipped(w, o, c) then
        return string.format("|c%s|t16:16:%s:inheritcolor|t|r ", HTF.SKIP_HEX, HTF.SkipIcon())
    end
    return DOTS[(visitStatus(w, o, c))] or DOTS.same
end
HTF.StatusDot = statusDot

local function visitTooltipLines(w, o, c)
    local lines = {}
    local s = HTF.SkipInfo(w, o, c)
    if s then
        local ds = safe(GetDateStringFromTimestamp, s.t) or ""
        lines[#lines + 1] = string.format("|c%sSkipped (only you can see this)%s - right-click to unskip|r", HTF.SKIP_HEX, ds ~= "" and (", " .. ds) or "")
    else
        local lifted = root and root.skipLifted and root.skipLifted[w] and root.skipLifted[w][HTF.SkipKey(o, c)]
        if lifted then
            lines[#lines + 1] = string.format("Reworked since you skipped it (+%d items) - back in your searches", lifted.d or 0)
        end
    end
    local v = visitInfo(w, o, c)
    if not v then lines[#lines + 1] = "Not visited yet" return lines end
    lines[#lines + 1] = visitLine(v)
    local st, diff = visitStatus(w, o, c)
    if st == "changed" then
        lines[#lines + 1] = string.format("Reworked since your last visit (%s%d items) - worth another look!", diff >= 0 and "+" or "", diff)
    end
    return lines
end
HTF.VisitTooltipLines = visitTooltipLines

local function showAwardsTooltip(row, list, extraLines)
    local lines = {}
    if list then
        for _, t in ipairs(list) do lines[#lines + 1] = t end
    end
    for _, l in ipairs(extraLines or {}) do lines[#lines + 1] = l end
    if #lines > 0 then
        InitializeTooltip(InformationTooltip, row, RIGHT, -10, 0, LEFT)
        SetTooltipText(InformationTooltip, table.concat(lines, "\n\n"))
    end
end

-- Update saved homes from what the server just sent:
--  * any saved home seen in a listing -> listed again, name refreshed
--  * a fresh Browse search for one UserID returns that owner's complete current listings
--    -> their saved homes missing from it are unlisted (works even when they have none left)
-- Returns relisted, unlisted counts.
function HTF.ReconcileCollections(seen, ownerSearched, quiet)
    if not col then return 0, 0 end
    local target = ownerSearched and normOwner(ownerSearched) or nil
    local now, relisted, unlisted = GetTimeStamp(), 0, 0
    for _, f in pairs(col.folders) do
        for _, h in pairs(f.homes) do
            if (h.w or CURRENT_WORLD) == CURRENT_WORLD then
                local ck = keyFor(h.o, h.c)
                if seen[ck] then
                    local e = sv.catalog[ck]
                    if e and e.n and e.n ~= "" then h.n = e.n end
                    h.ls = now
                    if h.unlisted then relisted = relisted + 1 end
                    h.unlisted, h.unlistedSince = nil, nil
                elseif target and normOwner(h.o) == target and not h.unlisted then
                    h.unlisted, h.unlistedSince = true, now
                    unlisted = unlisted + 1
                end
            end
        end
    end
    if not quiet then
        if relisted > 0 then msg(string.format("%d saved home(s) are listed again.", relisted)) end
        if unlisted > 0 then msg(string.format("%d of %s's saved homes are no longer listed - kept and marked.", unlisted, ownerSearched)) end
    end
    if relisted + unlisted > 0 then HTF.RefreshCollections() end
    return relisted, unlisted
end

local lastBrowseSearchId
local check   -- running "Check My Collections" job, or nil
local grow    -- running "Grow Catalog" job, or nil
local scan    -- running deep grow / friends / guild scan job, or nil
local GROW_SEARCHES = 5     -- fresh Browse searches per press
local GROW_MIN_NEW = 40     -- stop early when a search brings fewer new homes than this

local function processSearchResults()
    -- read all three lists every time; cheap, and doesn't depend on event argument meaning
    local before = countTable(sv.catalog)
    local seen, browseOwners, browseCount = {}, {}, 0
    for _, lt in ipairs(LISTING_TYPES) do
        local keys = readListingType(lt)
        if lt == FAVORITE_TYPE and #keys > 0 then sv.favoriteKeys = keys end
        for _, k in ipairs(keys) do
            seen[k] = true
            if lt == BROWSE_TYPE then
                browseCount = browseCount + 1
                browseOwners[sv.catalog[k].o] = true
            end
        end
    end

    -- Was this a fresh Browse search for one UserID?
    local ownerSearched
    local filterName, sid = browseFilterInfo()
    local freshBrowse = false
    if sid ~= nil then
        local fresh = sid ~= lastBrowseSearchId
        freshBrowse = fresh
        lastBrowseSearchId = sid
        if fresh and filterName and zo_strtrim(filterName) ~= "" then ownerSearched = filterName end
    else
        -- fallback if the search manager isn't readable: infer from a single-owner result
        local n, only = 0, nil
        for o in pairs(browseOwners) do n = n + 1; only = o end
        if browseCount > 0 and n == 1 then ownerSearched = only end
    end

    local inCheck = check and ownerSearched and normOwner(ownerSearched) == normOwner(check.waitingFor)
    local relisted, unlisted = HTF.ReconcileCollections(seen, ownerSearched, inCheck)
    if inCheck then
        check.relisted = check.relisted + relisted
        check.unlisted = check.unlisted + unlisted
        check.token = check.token + 1          -- cancels this owner's timeout
        zo_callLater(function() HTF.CheckNext() end, 300)
    end
    local added = countTable(sv.catalog) - before
    sv.lastHarvest = GetTimeStamp()
    HTF.CatalogChanged()
    if grow and freshBrowse and not ownerSearched then
        grow.total = grow.total + added
        grow.last = added
        grow.token = grow.token + 1            -- cancels this search's timeout
        msg(string.format("grow %d/%d: +%d new homes (%d known).", grow.i, GROW_SEARCHES, added, countTable(sv.catalog)))
        zo_callLater(function() HTF.GrowNext() end, 300)
    elseif scan and freshBrowse then
        scan.added = scan.added + added
        scan.token = scan.token + 1            -- cancels this search's timeout
        if scan.i % 10 == 0 then
            msg(string.format("%s %d/%d: +%d new (%d known).", scan.label, scan.i, #scan.items, added, countTable(sv.catalog)))
        end
        zo_callLater(function() HTF.ScanNext() end, HTF.ScanDelay())
    elseif added > 0 then
        msg(string.format("added %d new homes to the catalog (%d known).", added, countTable(sv.catalog)))
    end
    if searchPanel and not searchPanel:IsHidden() then HTF.RefreshSearch() end
end

local function onSearchComplete()
    -- let the game's own search manager record the result first
    zo_callLater(processSearchResults, 150)
end

------------------------------------------------------------------------
-- Check My Collections: one UserID search per saved owner on this server
------------------------------------------------------------------------
local function copyList(t)
    local out = {}
    for i, v in ipairs(t or {}) do out[i] = v end
    return out
end

local function setCheckStatus(text)
    if HTF.checkStatus then HTF.checkStatus:SetText(text or "") end
end

function HTF.CheckCollections()
    if check then msg("already checking - " .. check.i .. " of " .. #check.owners .. " done.") return end
    if scan then msg("a scan is running - stop it from the Grow menu first.") return end
    if grow then msg("the catalog is growing right now - try again when it finishes.") return end
    local m = HOUSE_TOURS_SEARCH_MANAGER
    if not (m and m.GetSearchFilters and m.ExecuteSearch) then
        alert("Houser's Compendium: the game's Home Tours search isn't available right now.")
        return
    end
    local seenOwner, owners = {}, {}
    for _, f in pairs(col.folders) do
        for _, h in pairs(f.homes) do
            if (h.w or CURRENT_WORLD) == CURRENT_WORLD and h.o and h.o ~= "" then
                local k = normOwner(h.o)
                if not seenOwner[k] and k ~= normOwner(GetDisplayName()) then
                    seenOwner[k] = true
                    owners[#owners + 1] = h.o
                end
            end
        end
    end
    table.sort(owners, function(a, b) return a:lower() < b:lower() end)
    if #owners == 0 then
        msg("no saved homes from other owners on this server to check.")
        return
    end
    local f = m:GetSearchFilters(BROWSE_TYPE)
    check = {
        owners = owners, i = 0, relisted = 0, unlisted = 0, skipped = 0, token = 0,
        saved = { name = f:GetDisplayName() or "", tags = copyList(f:GetTags()),
                  houseIds = copyList(f:GetHouseIds()), cats = copyList(f:GetHouseCategoryTypes()) },
    }
    msg(string.format("checking %d owner(s) on this server - this takes a little while because of the game's search cooldown.", #owners))
    HTF.CheckNext()
end

function HTF.CheckNext()
    if not check then return end
    check.i = check.i + 1
    if check.i > #check.owners then HTF.FinishCheck() return end
    local m = HOUSE_TOURS_SEARCH_MANAGER
    local owner = check.owners[check.i]
    check.waitingFor = owner
    check.token = check.token + 1
    local tok = check.token
    setCheckStatus(string.format("Checking %d of %d: %s", check.i, #check.owners, owner))
    local ok = pcall(function()
        local f = m:GetSearchFilters(BROWSE_TYPE)
        f:SetTags({})
        f:SetHouseIds({})
        f:SetHouseCategoryTypes({})
        f:SetDisplayName(owner)
        m:ExecuteSearch(BROWSE_TYPE)   -- the game queues it if the cooldown is running
    end)
    if not check or check.token ~= tok then return end   -- already answered and moved on
    if not ok then
        check.skipped = check.skipped + 1
        zo_callLater(function() HTF.CheckNext() end, 300)
        return
    end
    zo_callLater(function()
        if check and check.token == tok then
            check.skipped = check.skipped + 1
            HTF.CheckNext()
        end
    end, 60000)
end

function HTF.FinishCheck()
    if not check then return end
    local c = check
    check = nil
    pcall(function()
        local m = HOUSE_TOURS_SEARCH_MANAGER
        local f = m:GetSearchFilters(BROWSE_TYPE)
        f:SetDisplayName(c.saved.name)
        f:SetTags(c.saved.tags)
        f:SetHouseIds(c.saved.houseIds)
        f:SetHouseCategoryTypes(c.saved.cats)
        m:ExecuteSearch(BROWSE_TYPE)   -- put your own Browse results back
    end)
    local parts = { string.format("check done: %d owner(s)", #c.owners) }
    parts[#parts + 1] = c.unlisted > 0 and string.format("%d home(s) newly marked unlisted", c.unlisted) or "nothing newly unlisted"
    if c.relisted > 0 then parts[#parts + 1] = string.format("%d listed again", c.relisted) end
    if c.skipped > 0 then parts[#parts + 1] = string.format("%d skipped (no answer)", c.skipped) end
    msg(table.concat(parts, ", ") .. ".")
    setCheckStatus(c.unlisted > 0 and string.format("Last check: %d unlisted", c.unlisted) or "Last check: all listed")
    HTF.RefreshCollections()
end

------------------------------------------------------------------------
-- Grow Catalog: a few fresh, unfiltered Browse searches (each returns a new random batch)
------------------------------------------------------------------------
function HTF.GrowCatalog()
    if grow then msg("already growing the catalog - " .. grow.i .. " of " .. GROW_SEARCHES .. " done.") return end
    if check then msg("a Check Listings run is in progress - try again when it finishes.") return end
    if scan then msg("a scan is running - stop it from the Grow menu first.") return end
    local m = HOUSE_TOURS_SEARCH_MANAGER
    if not (m and m.GetSearchFilters and m.ExecuteSearch) then
        alert("Houser's Compendium: the game's Home Tours search isn't available right now.")
        return
    end
    local f = m:GetSearchFilters(BROWSE_TYPE)
    grow = {
        i = 0, total = 0, last = nil, token = 0, start = countTable(sv.catalog),
        saved = { name = f:GetDisplayName() or "", tags = copyList(f:GetTags()),
                  houseIds = copyList(f:GetHouseIds()), cats = copyList(f:GetHouseCategoryTypes()) },
    }
    msg(string.format("growing the catalog: up to %d fresh Browse searches...", GROW_SEARCHES))
    HTF.GrowNext()
end

function HTF.GrowNext()
    if not grow then return end
    if grow.i >= GROW_SEARCHES or (grow.last ~= nil and grow.last < GROW_MIN_NEW) then
        HTF.FinishGrow()
        return
    end
    grow.i = grow.i + 1
    grow.token = grow.token + 1
    local tok = grow.token
    local m = HOUSE_TOURS_SEARCH_MANAGER
    local ok = pcall(function()
        local f = m:GetSearchFilters(BROWSE_TYPE)
        f:SetDisplayName("")
        f:SetTags({})
        f:SetHouseIds({})
        f:SetHouseCategoryTypes({})
        m:ExecuteSearch(BROWSE_TYPE)   -- queued by the game across the cooldown
    end)
    if not grow or grow.token ~= tok then return end   -- already answered and moved on
    if not ok then HTF.FinishGrow() return end
    zo_callLater(function()
        if grow and grow.token == tok then HTF.FinishGrow() end   -- no answer: stop quietly
    end, 60000)
end

function HTF.FinishGrow()
    if not grow then return end
    local g = grow
    grow = nil
    -- put your own Browse filters back (not re-run: the catalog already has this batch)
    pcall(function()
        local f = HOUSE_TOURS_SEARCH_MANAGER:GetSearchFilters(BROWSE_TYPE)
        f:SetDisplayName(g.saved.name)
        f:SetTags(g.saved.tags)
        f:SetHouseIds(g.saved.houseIds)
        f:SetHouseCategoryTypes(g.saved.cats)
    end)
    msg(string.format("catalog grown by %d homes in %d search(es) - %d known on this server.",
        g.total, g.i, countTable(sv.catalog)))
    if searchPanel and not searchPanel:IsHidden() then HTF.RefreshSearch() end
end

------------------------------------------------------------------------
-- Long scans, one Browse search at a time (the game queues each across its cooldown):
--  * Deep Grow: one search per house type - reaches far past the random Browse pool
--  * Scan friends / Scan guild N: one search per @name
-- Progress is saved, so a scan interrupted by logout picks up where it stopped.
------------------------------------------------------------------------
HTF.SCAN_SKIP_DAYS = 7      -- roster scans skip @names searched this recently

local function allHouseIds()
    local ids = {}
    for id = 1, 400 do
        local c = safe(GetCollectibleIdForHouse, id)
        if c and c ~= 0 then ids[#ids + 1] = id end
    end
    return ids
end

-- pace between scan searches: normal waits 0.3 s after each answer, gentle waits 3 s
function HTF.Gentle() return root.pace == "gentle" end
function HTF.ScanDelay() return HTF.Gentle() and 3000 or 300 end
function HTF.SetPace(p)
    root.pace = (p == "gentle") and "gentle" or nil
    msg(HTF.Gentle() and "scans now run at a gentle pace (about 3 seconds between searches)."
        or "scans now run at the normal pace (as fast as the game's search allows).")
end

local function busy()
    if check then msg("a Check Listings run is in progress - try again when it finishes.") return true end
    if grow then msg("the catalog is growing right now - try again when it finishes.") return true end
    if scan then msg(string.format("a scan is running (%s, %d of %d) - Stop it from the Grow menu first.", scan.label, scan.i, #scan.items)) return true end
    return false
end

local function searchManagerReady()
    local m = HOUSE_TOURS_SEARCH_MANAGER
    if not (m and m.GetSearchFilters and m.ExecuteSearch) then
        alert("Houser's Compendium: the game's Home Tours search isn't available right now.")
        return nil
    end
    return m
end

-- kind = "deep" | "friends" | "guild"; items = house ids or @names; resumeAt = first index to run
local function startScan(kind, label, items, resumeAt)
    if busy() then return end
    local m = searchManagerReady()
    if not m then return end
    if #items == 0 then msg("nothing to scan.") return end
    local f = m:GetSearchFilters(BROWSE_TYPE)
    scan = {
        kind = kind, label = label, items = items, i = (resumeAt or 1) - 1, added = 0, token = 0, skipped = 0,
        saved = { name = f:GetDisplayName() or "", tags = copyList(f:GetTags()),
                  houseIds = copyList(f:GetHouseIds()), cats = copyList(f:GetHouseCategoryTypes()) },
    }
    msg(string.format("%s: %d search(es) to go, at a %s pace. It runs in the background - keep playing. Stop any time from Grow Catalog... or with /htf stop%s.",
        label, #items - scan.i, HTF.Gentle() and "gentle" or "normal", kind == "deep" and " (Deep Grow picks up where it left off)" or ""))
    HTF.ScanNext()
end

function HTF.ScanNext()
    if not scan then return end
    scan.i = scan.i + 1
    if scan.kind == "deep" then sv.deepGrowNext = scan.i end
    if scan.i > #scan.items then HTF.FinishScan(true) return end
    local item = scan.items[scan.i]
    scan.token = scan.token + 1
    local tok = scan.token
    setCheckStatus(string.format("%s %d/%d", scan.label, scan.i, #scan.items))
    local m = HOUSE_TOURS_SEARCH_MANAGER
    local ok = pcall(function()
        local f = m:GetSearchFilters(BROWSE_TYPE)
        f:SetTags({})
        f:SetHouseCategoryTypes({})
        if scan.kind == "deep" then
            f:SetDisplayName("")
            f:SetHouseIds({ item })
        else
            f:SetHouseIds({})
            f:SetDisplayName(item)
            root.scanned = root.scanned or {}
            root.scanned[CURRENT_WORLD] = root.scanned[CURRENT_WORLD] or {}
            root.scanned[CURRENT_WORLD][normOwner(item)] = GetTimeStamp()
        end
        m:ExecuteSearch(BROWSE_TYPE)
    end)
    if not scan or scan.token ~= tok then return end
    if not ok then
        scan.skipped = scan.skipped + 1
        zo_callLater(function() HTF.ScanNext() end, HTF.ScanDelay())
        return
    end
    zo_callLater(function()
        if scan and scan.token == tok then
            scan.skipped = scan.skipped + 1
            HTF.ScanNext()
        end
    end, 60000)
end

function HTF.FinishScan(completed)
    if not scan then return end
    local s = scan
    scan = nil
    if s.kind == "deep" and completed then sv.deepGrowNext = nil; sv.deepGrowDone = GetTimeStamp() end
    pcall(function()
        local f = HOUSE_TOURS_SEARCH_MANAGER:GetSearchFilters(BROWSE_TYPE)
        f:SetDisplayName(s.saved.name)
        f:SetTags(s.saved.tags)
        f:SetHouseIds(s.saved.houseIds)
        f:SetHouseCategoryTypes(s.saved.cats)
    end)
    local done = math.min(s.i, #s.items)
    msg(string.format("%s %s: %d new homes from %d search(es)%s - %d known on this server.",
        s.label, completed and "finished" or "stopped", s.added, done,
        s.skipped > 0 and string.format(" (%d skipped, no answer)", s.skipped) or "", countTable(sv.catalog)))
    if not completed and s.kind == "deep" then msg("Deep Grow will pick up from here next time.") end
    setCheckStatus("")
    if searchPanel and not searchPanel:IsHidden() then HTF.RefreshSearch() end
end

function HTF.StopScan()
    if scan then HTF.FinishScan(false) else msg("no scan is running.") end
end

function HTF.DeepGrow()
    local ids = allHouseIds()
    local resume = sv.deepGrowNext
    if resume and resume > #ids then resume = nil end
    startScan("deep", resume and "Deep Grow (resumed)" or "Deep Grow", ids, resume)
end

local function scanNames(kind, label, names)
    local recent = (root.scanned and root.scanned[CURRENT_WORLD]) or {}
    local now, list, skipped = GetTimeStamp(), {}, 0
    local me = normOwner(GetDisplayName())
    for _, n in ipairs(names) do
        local k = normOwner(n)
        if k ~= me then
            if recent[k] and now - recent[k] < HTF.SCAN_SKIP_DAYS * DAY then skipped = skipped + 1
            else list[#list + 1] = n end
        end
    end
    if skipped > 0 then msg(string.format("skipping %d name(s) already scanned in the last %d days.", skipped, HTF.SCAN_SKIP_DAYS)) end
    if #list == 0 then msg("everyone here was scanned recently - nothing to do.") return end
    startScan(kind, label, list)
end

function HTF.ScanFriends()
    local names = {}
    for i = 1, (GetNumFriends and GetNumFriends() or 0) do
        local dn = GetFriendInfo(i)
        if dn and dn ~= "" then names[#names + 1] = dn end
    end
    scanNames("friends", "Scan friends", names)
end

function HTF.ScanGuild(gi)
    local gid = GetGuildId and GetGuildId(gi)
    if not gid or gid == 0 then alert("You're not in a guild number " .. tostring(gi) .. ".") return end
    local names = {}
    for mi = 1, (GetNumGuildMembers(gid) or 0) do
        local dn = GetGuildMemberInfo(gid, mi)
        if dn and dn ~= "" then names[#names + 1] = dn end
    end
    scanNames("guild", "Scan " .. (GetGuildName(gid) or ("guild " .. gi)), names)
end

------------------------------------------------------------------------
-- Clean Up Catalog: forget homes not seen listed for a while (this server only).
-- Never removes a home you've visited, saved in a folder, favorited, or that has an award.
------------------------------------------------------------------------
local function protectedKeys()
    local keep = {}
    for _, f in pairs(col.folders) do
        for _, h in pairs(f.homes) do
            if (h.w or CURRENT_WORLD) == CURRENT_WORLD then keep[keyFor(h.o, h.c)] = true end
        end
    end
    for _, k in ipairs(sv.favoriteKeys or {}) do keep[k] = true end
    return keep
end

-- returns the keys that would go, and how many old ones were kept because they matter to you
function HTF.CleanupCandidates(months)
    local cutoff = GetTimeStamp() - months * 30 * DAY
    local keep = protectedKeys()
    local gone, kept = {}, 0
    for k, e in pairs(sv.catalog) do
        if (e.ls or 0) < cutoff then
            if keep[k] or visitInfo(CURRENT_WORLD, e.o, e.c) or awardSlot(CURRENT_WORLD, e.o, e.c) then
                kept = kept + 1
            else
                gone[#gone + 1] = k
            end
        end
    end
    return gone, kept
end

function HTF.CleanCatalog(months)
    local gone, kept = HTF.CleanupCandidates(months)
    for _, k in ipairs(gone) do sv.catalog[k] = nil end
    HTF.CatalogChanged()
    msg(string.format("clean-up done: removed %d home(s) not seen in %d months%s - %d left on this server.",
        #gone, months, kept > 0 and string.format(" (kept %d you visited, saved, favorited or that won awards)", kept) or "",
        countTable(sv.catalog)))
    if searchPanel and not searchPanel:IsHidden() then HTF.RefreshSearch() end
end

------------------------------------------------------------------------
-- visiting
------------------------------------------------------------------------
function HTF.Visit(owner, collectibleId)
    local houseId = safe(GetCollectibleReferenceId, collectibleId)
    if not owner or not houseId or houseId == 0 then
        alert("Houser's Compendium: missing house information for that entry.")
        return
    end
    if type(CanJumpToHouseFromCurrentLocation) == "function" and not CanJumpToHouseFromCurrentLocation() then
        alert("You can't travel to a home from here right now.")
        return
    end
    if string.lower(owner) == string.lower(GetDisplayName()) then
        RequestJumpToHouse(houseId)
    else
        JumpToSpecificHouse(owner, houseId)
    end
    msg("traveling to " .. owner .. "'s " .. houseNameFor(collectibleId) .. "...")
end

function HTF.VisitHome(home)
    if not isHere(home) then
        alert("That home is on the " .. shortWorld(home.w) .. " server - log in there to visit it.")
        return
    end
    HTF.Visit(home.o, home.c)
end

------------------------------------------------------------------------
-- Send a sweetroll (tip optional): the Elder Scrolls way to say thank you.
-- Opens the game's mail window to the builder ("@You has sent you a sweetroll!") with the
-- build's details in the note, and optionally a gold tip in the attachment box.
-- The addon never sends anything itself - you check it and press Send.
------------------------------------------------------------------------
-- named tiers (bakery only, no alcohol themes). `a` = gold, `gift` = what the mail says you sent.
HTF.SWEETROLL_TIERS = {
    { label = "A sweetroll",                  a = 0,      gift = "a sweetroll" },
    { label = "A Sweetroll, Extra Frosting",  a = 5000,   gift = "a Sweetroll, Extra Frosting" },
    { label = "A Baker's Dozen Sweetrolls",   a = 13000,  gift = "a Baker's Dozen Sweetrolls" },
    { label = "The Jarl's Sweetroll Platter", a = 100000, gift = "the Jarl's Sweetroll Platter" },
}
function HTF.TierFor(amount)
    for _, t in ipairs(HTF.SWEETROLL_TIERS) do if t.a == (amount or 0) then return t end end
    return nil
end

function HTF.GoldText(n)
    local s = tostring(n)
    while true do
        local k
        s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
        if k == 0 then break end
    end
    return s
end

function HTF.SendThanks(o, c, title, w, amount)
    if not o or o == "" then alert("Pick a home first.") return end
    if normOwner(o) == normOwner(GetDisplayName()) then alert("That's your own home!") return end
    if w and w ~= CURRENT_WORLD then
        alert("That builder is on the " .. shortWorld(w) .. " server - log in there to send them mail.")
        return
    end
    if not (MAIL_SEND and MAIL_SEND.ComposeMailTo) then
        alert("Houser's Compendium: the game's mail window isn't available right now.")
        return
    end
    local house = houseNameFor(c)
    local me = GetDisplayName() or "Someone"
    local tier = HTF.TierFor(amount)
    local gift = tier and tier.gift or (amount and amount > 0 and "sweetrolls" or "a sweetroll")
    local subject = me .. " has sent you " .. gift .. "!"
    if #subject > 60 then subject = me .. " has sent you sweetrolls!" end
    if #subject > 60 then subject = subject:sub(1, 57) .. "..." end
    local build
    if title and title ~= "" then
        build = '"' .. title .. '"' .. (house ~= "" and (" (" .. house .. ")") or "")
    else
        build = "your " .. (house ~= "" and house or "home")
    end
    local body = string.format("Hi %s,\n\nHere's %s for %s on Home Tours. I visited and loved it - thank you for sharing it!\n\n- %s",
        o, gift, build, me)
    if amount and amount > 0 then
        local have = (GetCurrencyAmount and GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER)) or 0
        if amount > have then
            alert(string.format("You have %s gold on this character - pick a smaller tip.", HTF.GoldText(have)))
            return
        end
        body = body:gsub("\n\n%- [^\n]*$", "") ..
            string.format("\n\nThe %s gold is for your next furnishings.\n\n- %s", HTF.GoldText(amount), me)
    end
    MAIL_SEND:ComposeMailTo(o, subject)
    -- after the game has set up the window (its own setup clears the body and any gold)
    local function fill()
        pcall(function()
            MAIL_SEND.body:SetText(body)
            if amount and amount > 0 then
                MAIL_SEND:SetSendMoneyMode(true)
                QueueMoneyAttachment(amount)
                MAIL_SEND:UpdateMoneyAttachment()
            end
        end)
    end
    SCENE_MANAGER:CallWhen("mailSend", SCENE_SHOWN, function() zo_callLater(fill, 100) end)
    msg(amount and amount > 0
        and string.format("%s for %s is ready with %s gold - check it and press Send.", gift:gsub("^%l", string.upper), o, HTF.GoldText(amount))
        or string.format("your sweetroll for %s is ready - add a tip if you like, then press Send.", o))
    -- got real sweetrolls? suggest tucking one in (a whole stack can't be split by the addon)
    pcall(function()
        for slot = 0, (GetBagSize and GetBagSize(BAG_BACKPACK) or 0) - 1 do
            local n = GetItemName(BAG_BACKPACK, slot)
            if n and n ~= "" and zo_strformat("<<1>>", n):lower():find("sweetroll", 1, true) then
                msg("you have a real Sweetroll in your bag - split one off and drag it into the mail to send the genuine article!")
                break
            end
        end
    end)
end

-- second menu: note only, or with a tip
function HTF.ShowThanksMenu(anchor, o, c, title, w)
    zo_callLater(function()
        ClearMenu()
        for _, t in ipairs(HTF.SWEETROLL_TIERS) do
            local text = t.a > 0 and string.format("%s (%s gold)", t.label, HTF.GoldText(t.a)) or (t.label .. " (thank-you note)")
            AddMenuItem(text, function() HTF.SendThanks(o, c, title, w, t.a) end)
        end
        ShowMenu(anchor)
    end, 50)
end

------------------------------------------------------------------------
-- dialogs
------------------------------------------------------------------------
local function registerDialogs()
    ZO_Dialogs_RegisterCustomDialog("HTF_TEXT_INPUT", {
        title = { text = "<<1>>" },
        mainText = { text = "<<1>>" },
        editBox = { maxInputCharacters = 300 },
        buttons = {
            {
                text = SI_DIALOG_ACCEPT,
                callback = function(dialog)
                    local txt = ZO_Dialogs_GetEditBoxText(dialog)
                    if dialog.data and dialog.data.onAccept then dialog.data.onAccept(txt or "") end
                end,
            },
            { text = SI_DIALOG_CANCEL },
        },
    })
    ZO_Dialogs_RegisterCustomDialog("HTF_CONFIRM", {
        title = { text = "<<1>>" },
        mainText = { text = "<<1>>" },
        buttons = {
            {
                text = SI_DIALOG_ACCEPT,
                callback = function(dialog)
                    if dialog.data and dialog.data.onAccept then dialog.data.onAccept() end
                end,
            },
            { text = SI_DIALOG_CANCEL },
        },
    })
end

local function askText(title, prompt, initial, onAccept)
    ZO_Dialogs_ShowDialog("HTF_TEXT_INPUT", { onAccept = onAccept, initialEditText = initial },
        { titleParams = { title }, mainTextParams = { prompt } })
end

local function confirm(title, prompt, onAccept)
    ZO_Dialogs_ShowDialog("HTF_CONFIRM", { onAccept = onAccept },
        { titleParams = { title }, mainTextParams = { prompt } })
end

------------------------------------------------------------------------
-- collections (nested folders)
------------------------------------------------------------------------
local function newFolder(name, parentId)
    name = zo_strtrim(name or "")
    if name == "" then return nil end
    local id = col.nextFolderId
    col.nextFolderId = id + 1
    col.folders[id] = { name = name, parent = parentId or 0, open = true, homes = {} }
    if parentId and col.folders[parentId] then col.folders[parentId].open = true end
    return id
end

local function childFolders(parentId)
    local list = {}
    for id, f in pairs(col.folders) do
        if f.parent == parentId then list[#list + 1] = id end
    end
    table.sort(list, function(a, b) return col.folders[a].name:lower() < col.folders[b].name:lower() end)
    return list
end

local function deleteFolder(id)
    for _, child in ipairs(childFolders(id)) do deleteFolder(child) end
    col.folders[id] = nil
end

local function isDescendant(id, ancestorId)
    local f = col.folders[id]
    while f do
        if f.parent == ancestorId then return true end
        f = col.folders[f.parent]
    end
    return false
end

local function folderHomeCount(id)
    local n = countTable(col.folders[id].homes)
    for _, child in ipairs(childFolders(id)) do n = n + folderHomeCount(child) end
    return n
end

-- flattened, indented folder list for menus
local function folderPaths()
    local out = {}
    local function walk(parentId, depth)
        for _, id in ipairs(childFolders(parentId)) do
            out[#out + 1] = { id = id, depth = depth, name = col.folders[id].name }
            walk(id, depth + 1)
        end
    end
    walk(0, 0)
    return out
end

local function addHomeToFolder(folderId, home)
    local f = col.folders[folderId]
    if not f then return end
    local w = home.w or CURRENT_WORLD
    local key = homeKey(w, home.o, home.c)
    if f.homes[key] then
        msg("that home is already in " .. f.name .. ".")
        return
    end
    f.homes[key] = { o = home.o, c = home.c, w = w, n = home.n or "", cn = home.cn, note = home.note or "",
        unlisted = home.unlisted, unlistedSince = home.unlistedSince, added = GetTimeStamp() }
    local shown = (home.cn and home.cn ~= "" and home.cn) or (home.n ~= "" and home.n) or home.o
    msg("added " .. shown .. " to " .. f.name .. ".")
    HTF.RefreshCollections()
end

-- shows a context menu of every folder; onPick(folderId)
local function showFolderPicker(anchorControl, onPick, excludeId)
    ClearMenu()
    for _, p in ipairs(folderPaths()) do
        if not excludeId or (p.id ~= excludeId and not isDescendant(p.id, excludeId)) then
            AddMenuItem(string.rep("      ", p.depth) .. p.name, function() onPick(p.id) end)
        end
    end
    AddMenuItem("+ New folder...", function()
        askText("New Folder", "Name for the new folder:", "", function(txt)
            local id = newFolder(txt, 0)
            if id then onPick(id) end
        end)
    end)
    ShowMenu(anchorControl)
end

HTF.PickFolderAndAdd = function(anchor, home)
    showFolderPicker(anchor, function(id) addHomeToFolder(id, home) end)
end

local function currentHouse()
    local houseId = safe(GetCurrentZoneHouseId) or 0
    if houseId == 0 then return nil end
    local owner = safe(GetCurrentHouseOwner) or ""
    local c = safe(GetCollectibleIdForHouse, houseId)
    if owner == "" or not c then return nil end
    local known = sv.catalog[keyFor(owner, c)]
    local n = known and known.n or ""
    if n == "" then
        -- Your own homes aren't in the catalog (search skips them), so ask the game:
        -- the Home Tours listing nickname, else the house's collectible nickname.
        if safe(IsCurrentHouseListed) then n = safe(GetCurrentHouseTourListingNickname) or "" end
        if n == "" and owner == GetDisplayName() then n = safe(GetCollectibleNickname, c) or "" end
    end
    return { o = owner, c = c, w = CURRENT_WORLD, n = n }
end

------------------------------------------------------------------------
-- 1.2.0: "Send a sweetroll" on the F5 housing bar when visiting someone's home,
-- next to the game's own Favorite/Recommend. F5 mode only lets housing keys through, so the key
-- is our own action in the housing editor layer (Bindings.xml) - players bind it once in Controls.
------------------------------------------------------------------------
if type(ZO_CreateStringId) == "function" then
    pcall(ZO_CreateStringId, "SI_BINDING_NAME_HTF_SEND_SWEETROLL", "Send a sweetroll (while visiting a home)")
end
HTF.KEYBIND_SWEETROLL = "HTF_SEND_SWEETROLL"

-- the home you're standing in, if it's someone else's
function HTF.VisitedHome()
    local home = currentHouse()
    if not home or normOwner(home.o) == normOwner(GetDisplayName()) then return nil end
    return home
end

-- the bound key, or nil when the player hasn't set one yet
function HTF.SweetrollKeyBound()
    local ok, layer, cat, action = pcall(GetActionIndicesFromName, HTF.KEYBIND_SWEETROLL)
    if not ok or not layer then return nil end
    local ok2, key = pcall(GetActionBindingInfo, layer, cat, action, 1)
    return ok2 and key and key ~= 0 and key ~= KEY_INVALID and key or nil
end

-- pressed (key or button): leave F5 like the game's own Favorite/Recommend does, then the tier menu
function HTF.HousingSweetroll()
    local home = HTF.VisitedHome()
    if not home then return end
    pcall(HousingEditorRequestModeChange, HOUSING_EDITOR_MODE_DISABLED)
    zo_callLater(function()
        local ok = pcall(function()
            SCENE_MANAGER:SetInUIMode(true)
            HTF.ShowThanksMenu(GuiRoot, home.o, home.c, home.n, CURRENT_WORLD)
        end)
        if not ok then HTF.SendThanks(home.o, home.c, home.n, CURRENT_WORLD, 0) end
    end, 200)
end

function HTF.InitHousingSweetroll()
    local hud = HOUSING_EDITOR_SHARED
    if not hud or HTF.housingSweetrollReady then return false end
    local desc = {
        name = "Send a sweetroll",
        keybind = HTF.KEYBIND_SWEETROLL,
        visible = function() return HTF.VisitedHome() ~= nil end,
        callback = function() HTF.HousingSweetroll() end,
        order = 25,   -- right after Favorite/Recommend (20)
    }
    local added = 0
    for _, key in ipairs({ "selectionModeKeybindStripDescriptor", "selectionModeNoTargetKeybindStripDescriptor" }) do
        local group = hud[key]
        if type(group) == "table" then table.insert(group, desc); added = added + 1 end
    end
    HTF.housingSweetrollReady = added > 0
    -- one-time tip the first time you press F5 in someone else's home without a key bound
    if EVENT_HOUSING_EDITOR_MODE_CHANGED then
        EVENT_MANAGER:RegisterForEvent(NAME .. "HousingSweetroll", EVENT_HOUSING_EDITOR_MODE_CHANGED, function(_, oldMode, newMode)
            if newMode ~= HOUSING_EDITOR_MODE_SELECTION or root.sweetrollKeyTipShown then return end
            if HTF.VisitedHome() and not HTF.SweetrollKeyBound() then
                root.sweetrollKeyTipShown = true
                msg("tip: you can send this builder a sweetroll right from this bar - set a key for \"Send a sweetroll\" in Controls > Keybindings > Houser's Compendium (J works well - EHT uses Y).")
            end
        end)
    end
    return HTF.housingSweetrollReady
end

function HTF.AddCurrentHouse(anchorControl, folderId)
    local home = currentHouse()
    if not home then
        alert("Go inside a home first, then add it.")
        return
    end
    if folderId then
        addHomeToFolder(folderId, home)
    else
        showFolderPicker(anchorControl or collPanel, function(id) addHomeToFolder(id, home) end)
    end
end

function HTF.ImportFavorites()
    local keys = sv.favoriteKeys or {}
    if #keys == 0 then
        alert("Open Home Tours > Favorite Homes once, then press Import Favorites again.")
        return
    end
    local folderId
    for id, f in pairs(col.folders) do
        if f.parent == 0 and f.name == "Imported Favorites" then folderId = id end
    end
    folderId = folderId or newFolder("Imported Favorites", 0)
    local n = 0
    for _, key in ipairs(keys) do
        local e = sv.catalog[key]
        local hk = e and homeKey(CURRENT_WORLD, e.o, e.c)
        if e and not col.folders[folderId].homes[hk] then
            col.folders[folderId].homes[hk] = { o = e.o, c = e.c, w = CURRENT_WORLD, n = e.n or "", note = "", added = GetTimeStamp() }
            n = n + 1
        end
    end
    msg(string.format("imported %d favorites into \"Imported Favorites\".", n))
    HTF.RefreshCollections()
end

------------------------------------------------------------------------
-- UI building blocks
------------------------------------------------------------------------
local ROW_TYPE = 1

-- Column widths scale with the panel width (set by HTF.ApplyLayout).
local COLS = { name = 280, house = 200, owner = 150, count = 50, gap = 8 }
local headerLabels = {}   -- [panel] = { name, house, owner, count }
local wideLabels = {}     -- hint/empty labels that should wrap to panel width

local function computeCols(width)
    local usable = width - 30 - 3 * COLS.gap   -- room for scrollbar
    COLS.count = 70
    COLS.name = math.floor((usable - COLS.count) * 0.42)
    COLS.house = math.floor((usable - COLS.count) * 0.31)
    COLS.owner = (usable - COLS.count) - COLS.name - COLS.house
end

-- strip leading quotes/symbols so "Little Hideaway" sorts under L
local function sortKey(n)
    n = string.lower(n or "")
    local stripped = n:gsub("^[%p%s]+", "")
    if stripped == "" then return n end
    return stripped
end

local function makeLabel(name, parent, text, font, x, y)
    local l = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    l:SetFont(font or "ZoFontGame")
    l:SetText(text or "")
    l:SetAnchor(TOPLEFT, parent, TOPLEFT, x or 0, y or 0)
    return l
end

local function makeButton(name, parent, text, width, onClick)
    local b = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_DefaultButton")
    b:SetText(text)
    b:SetDimensions(width or 170, 28)
    b:SetHandler("OnClicked", onClick)
    return b
end

local function makePanel(name, title)
    local p = WINDOW_MANAGER:CreateTopLevelWindow(name)
    p:SetDimensions(720, 640)
    p:SetHidden(true)
    p:SetMouseEnabled(true)
    -- backdrop only used in stand-alone (fallback) mode
    local bg = WINDOW_MANAGER:CreateControlFromVirtual(name .. "BG", p, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(p)
    bg:SetHidden(true)
    p.bg = bg
    local t = makeLabel(name .. "Title", p, title, "ZoFontWinH2", 0, 0)
    t:SetColor(GOLD:UnpackRGBA())
    return p
end

local function makeHeaders(parent, y, lastTitle)
    local labels = {}
    for i, t in ipairs({ "NAME", "HOUSE", "OWNER", lastTitle or "ITEMS" }) do
        local l = makeLabel(parent:GetName() .. "Hdr" .. i, parent, t, "ZoFontGameSmall", 0, y)
        l:SetColor(GOLD:UnpackRGBA())
        labels[i] = l
    end
    labels.y = y
    headerLabels[parent] = labels
end

local function layoutHeaders(parent)
    local h = headerLabels[parent]
    if not h then return end
    local x = 6
    local widths = { COLS.name, COLS.house, COLS.owner, COLS.count }
    for i, l in ipairs(h) do
        l:ClearAnchors()
        if i == 4 then
            l:SetAnchor(TOPRIGHT, parent, TOPLEFT, x + widths[i], h.y)
        else
            l:SetAnchor(TOPLEFT, parent, TOPLEFT, x, h.y)
        end
        x = x + widths[i] + COLS.gap
    end
end

local function makeList(name, parent, top, bottom, setupFn)
    local list = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_ScrollList")
    list:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, top)
    list:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, 0, -bottom)
    ZO_ScrollList_AddDataType(list, ROW_TYPE, "HTF_Row", 28, setupFn)
    ZO_ScrollList_EnableHighlight(list, "ZO_ThinListHighlight")
    return list
end

local ROWCOL = { GREY = { 0.5, 0.5, 0.5, 1 }, WHITE = { 1, 1, 1, 1 }, LIGHT = { 0.8, 0.8, 0.8, 1 } }
local function fillRow(row, name, house, owner, count, depth, dim, strike, fullWidth)
    local nameLabel = row:GetNamedChild("Name")
    nameLabel:ClearAnchors()
    local indent = (depth or 0) * 22
    nameLabel:SetAnchor(LEFT, row, LEFT, 6 + indent, 0)
    local nameW = COLS.name
    if fullWidth then nameW = COLS.name + COLS.house + COLS.owner + COLS.count + 3 * COLS.gap end
    nameLabel:SetWidth(nameW - indent)
    nameLabel:SetText(name or "")
    -- House/Owner/Count sit at fixed column positions regardless of indent
    local houseL, ownerL, countL = row:GetNamedChild("House"), row:GetNamedChild("Owner"), row:GetNamedChild("Count")
    houseL:ClearAnchors(); houseL:SetAnchor(LEFT, row, LEFT, 6 + COLS.name + COLS.gap, 0); houseL:SetWidth(COLS.house)
    ownerL:ClearAnchors(); ownerL:SetAnchor(LEFT, houseL, RIGHT, COLS.gap, 0); ownerL:SetWidth(COLS.owner)
    countL:ClearAnchors(); countL:SetAnchor(LEFT, ownerL, RIGHT, COLS.gap, 0); countL:SetWidth(COLS.count)
    houseL:SetText(house or "")
    ownerL:SetText(owner or "")
    countL:SetText(count and tostring(count) or "")
    local line = row:GetNamedChild("Strike")
    if strike then
        local w = nameLabel:GetTextWidth() or 100
        local maxW = COLS.name - indent
        if w > maxW then w = maxW end
        line:SetDimensions(w, 2)
        line:SetColor(0.75, 0.75, 0.75, 1)
        line:SetHidden(false)
        dim = true
    else
        line:SetHidden(true)
    end
    local c = dim and ROWCOL.GREY or ROWCOL.LIGHT
    nameLabel:SetColor(unpack(dim and ROWCOL.GREY or ROWCOL.WHITE))
    row:GetNamedChild("House"):SetColor(unpack(c))
    row:GetNamedChild("Owner"):SetColor(unpack(c))
    row:GetNamedChild("Count"):SetColor(unpack(c))
end

-- tooltip header: the full build name (row text can get cut off), then builder and house
-- open a saved photo link: the game asks "leave the game to open this?" first.
-- Only web links (http/https) are opened.
function HTF.OpenPhoto(url)
    url = zo_strtrim(url or "")
    if not url:lower():match("^https?://") then
        alert("That photo link doesn't start with http:// or https:// - edit it with Change photo link...")
        return
    end
    if type(RequestOpenUnsafeURL) == "function" then
        RequestOpenUnsafeURL(url)
    else
        HTF.ShowTextList(function() return "Photo link - Ctrl+C, then paste into your browser", url, nil end)
    end
end

function HTF.TitleLine(o, c, n)
    local house = houseNameFor(c) or ""
    local who = (o or "") .. (house ~= "" and (", " .. house) or "")
    if n and n ~= "" then return string.format('|cFFFFFF"%s"|r\n%s', n, who) end
    return who
end

local function showHomeTooltip(row, home)
    local lines = { HTF.TitleLine(home.o, home.c, home.n) }
    for _, t in ipairs(awardsFor(home.w or CURRENT_WORLD, home.o, home.c) or {}) do
        lines[#lines + 1] = t
    end
    for _, l in ipairs(visitTooltipLines(home.w or CURRENT_WORLD, home.o, home.c)) do lines[#lines + 1] = l end
    for _, l in ipairs(HTF.EphemeraTooltipLines(home.o, home.c)) do lines[#lines + 1] = l end
    if not isHere(home) then
        lines[#lines + 1] = "On the " .. shortWorld(home.w) .. " server - log in there to visit."
    end
    if home.unlisted then
        local ds = home.unlistedSince and safe(GetDateStringFromTimestamp, home.unlistedSince)
        local since = ds and (" since " .. ds) or ""
        lines[#lines + 1] = "The owner has unlisted this home" .. since .. ". It stays here in case they re-list it - Visit may still work if their house is open to visitors."
    end
    for _, l in ipairs(rosterTooltipLines(home.o)) do lines[#lines + 1] = l end
    if home.hl and home.hl ~= "" then lines[#lines + 1] = "|cC8A050Highlight:|r " .. home.hl end
    if home.photo and home.photo ~= "" then lines[#lines + 1] = HTF.PhotoMarkup(home) .. "|cC8A050Photo link saved|r - right-click > Open photo in browser" end
    if home.note and home.note ~= "" then lines[#lines + 1] = home.note end
    if #lines > 0 then
        InitializeTooltip(InformationTooltip, row, RIGHT, -10, 0, LEFT)
        SetTooltipText(InformationTooltip, table.concat(lines, "\n\n"))
    end
end

------------------------------------------------------------------------
-- Copy for stream: ESO can't write the Windows clipboard, so show the text
-- pre-selected in a box and let the player press Ctrl+C.
------------------------------------------------------------------------
local copyWin, copyEdit, copyTravel

local function serverLabel(w)
    local sw = shortWorld(w or CURRENT_WORLD)
    if sw == "NA" or sw == "EU" then return "PC " .. sw end
    return sw
end

-- 1.2.0: plain-text award lines for Copy info (no colour codes, so they paste cleanly into stream overlays)
function HTF.AwardTextLines(w, o, c)
    local out = {}
    local slot = (o and c) and awardSlot(w or CURRENT_WORLD, o, c)
    if slot then
        for _, a in ipairs(slot.list) do
            -- "Secret Realm, Challenge, 1st place - "Title" (imported)" -> "Secret Realm, Challenge, 1st place"
            local t = tostring(a.text or ""):gsub("%s*%(imported%)%s*$", ""):gsub('%s*%-%s*"[^"]*"%s*$', "")
            local host = HTF.HostFor(a.contest)
            out[#out + 1] = host and (host .. " - " .. t) or t
        end
    end
    return out
end

-- returns the title line and the travel command (separate: ESO chat takes one line)
local function streamText(o, c, n, w)
    local house = houseNameFor(c)
    local title = (n and n ~= "") and ('"' .. n .. '" by ') or ""
    local line1
    if root and root.copyOneLine then
        line1 = string.format("%s%s - %s (%s)", title, o or "", house, serverLabel(w))
        local aw = HTF.AwardTextLines(w, o, c)
        if #aw > 0 then line1 = line1 .. " - " .. table.concat(aw, "; ") end
    else
        -- stacked, one piece of info per line (judge's preference for stream overlays)
        line1 = string.format("Builder: %s\nHouse: %s\nServer: %s", o or "", house, serverLabel(w))
        if n and n ~= "" then line1 = line1 .. "\nTitle: " .. n end
        for _, a in ipairs(HTF.AwardTextLines(w, o, c)) do line1 = line1 .. "\nAward: " .. a end
    end
    local houseId = safe(GetCollectibleReferenceId, c)
    local line2 = ""
    if houseId and houseId ~= 0 then
        line2 = string.format('/script JumpToSpecificHouse("%s", %d)', o or "", houseId)
    end
    return line1, line2
end

-- Deferred a moment: a button click (or the click that places the cursor)
-- would otherwise undo the selection right after we make it.
local function selectBox(box)
    zo_callLater(function()
        box:TakeFocus()
        box:SelectAll()
    end, 50)
end

-- Pop-up windows are registered with the game's scene manager, so opening one turns the
-- mouse cursor on (as if you'd pressed your cursor key) - also when opened from chat with
-- /htf copy. Closing one gives the camera back if nothing else needs the cursor.
local function registerPopup(win)
    SCENE_MANAGER:RegisterTopLevel(win, false)
    win.htfManaged = true
end

local function showPopup(win)
    if win.htfManaged and win:IsControlHidden() then
        SCENE_MANAGER:ShowTopLevel(win)
    else
        win:SetHidden(false)
        if not SCENE_MANAGER:IsInUIMode() then SCENE_MANAGER:SetInUIMode(true) end
    end
end

local function hidePopup(win)
    if not win then return end
    if win.htfManaged then SCENE_MANAGER:HideTopLevel(win) else win:SetHidden(true) end
end
HTF.HidePopup = hidePopup

local function makeCopyRow(name, label, y, height)
    local l = makeLabel(name .. "Label", copyWin, label, "ZoFontGameSmall", 14, y)
    l:SetColor(GOLD:UnpackRGBA())
    local bg = WINDOW_MANAGER:CreateControlFromVirtual(name .. "BG", copyWin, "ZO_EditBackdrop")
    bg:SetAnchor(TOPLEFT, copyWin, TOPLEFT, 14, y + 20)
    bg:SetDimensions(560, height or 28)
    local box = WINDOW_MANAGER:CreateControlFromVirtual(name, bg, height and "ZO_DefaultEditMultiLineForBackdrop" or "ZO_DefaultEditForBackdrop")
    box:SetMaxInputChars(500)
    box:SetHandler("OnEscape", function() hidePopup(copyWin) end)
    -- clicking into a line highlights all of it, ready for Ctrl+C
    box:SetHandler("OnMouseUp", function(self) zo_callLater(function() self:SelectAll() end, 10) end)
    box:SetHandler("OnFocusGained", function(self) zo_callLater(function() self:SelectAll() end, 10) end)
    local b = makeButton(name .. "Select", copyWin, "Select", 100, function() selectBox(box) end)
    b:SetAnchor(LEFT, bg, RIGHT, 12, 0)
    return box
end

local function buildCopyWindow()
    copyWin = WINDOW_MANAGER:CreateTopLevelWindow("HTF_CopyWindow")
    copyWin:SetDimensions(710, 310)
    copyWin:SetAnchor(CENTER, GuiRoot, CENTER, 0, -150)
    copyWin:SetHidden(true)
    copyWin:SetMouseEnabled(true)
    copyWin:SetMovable(true)
    copyWin:SetClampedToScreen(true)
    copyWin:SetDrawLayer(DL_OVERLAY)
    copyWin:SetDrawTier(DT_HIGH)
    local bg = WINDOW_MANAGER:CreateControlFromVirtual("HTF_CopyWindowBG", copyWin, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(copyWin)
    local title = makeLabel("HTF_CopyWindowTitle", copyWin, "Click a line (it highlights), then Ctrl+C. Tab switches boxes. Esc closes.", "ZoFontGameBold", 14, 10)
    title:SetColor(GOLD:UnpackRGBA())
    copyEdit = makeCopyRow("HTF_CopyEdit", "For stream overlay / Discord:", 40, 118)
    copyTravel = makeCopyRow("HTF_CopyTravel", "Travel command (paste into ESO chat on its own):", 194)
    -- Tab jumps between the two boxes (keyboard-only: Tab, Ctrl+C, Esc)
    copyEdit:SetHandler("OnTab", function() selectBox(copyTravel) end)
    copyTravel:SetHandler("OnTab", function() selectBox(copyEdit) end)
    local layout
    layout = makeButton("HTF_CopyLayout", copyWin, "", 170, function()
        root.copyOneLine = not root.copyOneLine
        layout:SetText(root.copyOneLine and "Layout: One line" or "Layout: Stacked")
        if copyWin.last then HTF.ShowCopy(unpack(copyWin.last)) end
    end)
    layout:SetText(root.copyOneLine and "Layout: One line" or "Layout: Stacked")
    layout:SetAnchor(BOTTOMLEFT, copyWin, BOTTOMLEFT, 14, -10)
    local close = makeButton("HTF_CopyClose", copyWin, "Close", 120, function() hidePopup(copyWin) end)
    close:SetAnchor(BOTTOMRIGHT, copyWin, BOTTOMRIGHT, -14, -10)
    registerPopup(copyWin)
end

function HTF.ShowCopy(o, c, n, w)
    if not o or not c then alert("Pick a home first.") return end
    if not copyWin then buildCopyWindow() end
    copyWin.last = { o, c, n, w }
    local line1, line2 = streamText(o, c, n, w)
    copyEdit:SetText(line1)
    copyTravel:SetText(line2)
    showPopup(copyWin)
    selectBox(copyEdit)
end

------------------------------------------------------------------------
-- Copy folder list: every home in a folder (and its sub-folders) in one block,
-- for contest posts and Discord announcements.
------------------------------------------------------------------------
local listWin, listEdit, listTitle
HTF.folderListBuilders = {}   -- filled in by the collections section (needs folder helpers)

local function buildListWindow()
    listWin = WINDOW_MANAGER:CreateTopLevelWindow("HTF_ListWindow")
    listWin:SetDimensions(720, 520)
    listWin:SetAnchor(CENTER, GuiRoot, CENTER, 0, -60)
    listWin:SetHidden(true)
    listWin:SetMouseEnabled(true)
    listWin:SetMovable(true)
    listWin:SetClampedToScreen(true)
    listWin:SetDrawLayer(DL_OVERLAY)
    listWin:SetDrawTier(DT_HIGH)
    local bg = WINDOW_MANAGER:CreateControlFromVirtual("HTF_ListWindowBG", listWin, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(listWin)
    listTitle = makeLabel("HTF_ListWindowTitle", listWin, "", "ZoFontGameBold", 14, 10)
    listTitle:SetColor(GOLD:UnpackRGBA())
    local hint = makeLabel("HTF_ListWindowHint", listWin,
        "Click the text (it highlights), then Ctrl+C. Paste into a forum post, Discord or Notepad. Esc closes.",
        "ZoFontGameSmall", 14, 36)
    local editBg = WINDOW_MANAGER:CreateControlFromVirtual("HTF_ListEditBG", listWin, "ZO_EditBackdrop")
    editBg:SetAnchor(TOPLEFT, listWin, TOPLEFT, 14, 62)
    editBg:SetAnchor(BOTTOMRIGHT, listWin, BOTTOMRIGHT, -14, -50)
    listEdit = WINDOW_MANAGER:CreateControlFromVirtual("HTF_ListEdit", editBg, "ZO_DefaultEditMultiLineForBackdrop")
    listEdit:SetMaxInputChars(30000)
    listEdit:SetHandler("OnEscape", function() hidePopup(listWin) end)
    listEdit:SetHandler("OnMouseUp", function(self) zo_callLater(function() self:SelectAll() end, 10) end)
    listEdit:SetHandler("OnFocusGained", function(self) zo_callLater(function() self:SelectAll() end, 10) end)
    local close = makeButton("HTF_ListClose", listWin, "Close", 120, function() hidePopup(listWin) end)
    close:SetAnchor(BOTTOMRIGHT, listWin, BOTTOMRIGHT, -14, -10)
    local layout
    layout = makeButton("HTF_ListLayout", listWin, "", 170, function()
        root.copyOneLine = not root.copyOneLine
        layout:SetText(root.copyOneLine and "Layout: One line" or "Layout: Stacked")
        if listWin.rebuild then listWin.rebuild() end
    end)
    layout:SetAnchor(BOTTOMLEFT, listWin, BOTTOMLEFT, 14, -10)
    listWin.layoutBtn = layout
    registerPopup(listWin)
end

-- shows any block of text in the list window; build() returns name, text, count
function HTF.ShowTextList(build)
    local name, text, count = build()
    if not name then return end
    if not listWin then buildListWindow() end
    listWin.rebuild = function() HTF.ShowTextList(build) end
    listWin.layoutBtn:SetText(root.copyOneLine and "Layout: One line" or "Layout: Stacked")
    listWin.layoutBtn:SetHidden(count == nil)
    if count then
        listTitle:SetText(string.format("%s  (%d home%s)", name, count, count == 1 and "" or "s"))
    else
        listTitle:SetText(name)
    end
    listEdit:SetText(text)
    showPopup(listWin)
    zo_callLater(function() listEdit:TakeFocus(); listEdit:SelectAll() end, 50)
end

function HTF.ShowFolderList(folderId)
    local build = HTF.folderListBuilders.build
    if not build then return end
    HTF.ShowTextList(function() return build(folderId) end)
end

------------------------------------------------------------------------
-- NEW / UPDATED badges
------------------------------------------------------------------------
-- NEW only means something once the addon has been collecting for a day;
-- before that, everything would look new.
local function isNew(e)
    if not e.fs or not root.since then return false end
    local now = GetTimeStamp()
    return e.fs >= root.since + DAY and (now - e.fs) <= HTF.NEW_DAYS * DAY
end

local function isUpdated(e)
    return e.fu ~= nil and (GetTimeStamp() - e.fu) <= HTF.UPDATED_DAYS * DAY
end

local function badges(e)
    local b = ""
    if isNew(e) then b = b .. "  |c7FD7FFNEW|r" end
    if isUpdated(e) then
        local diff = (e.f or 0) - (e.pf or 0)
        b = b .. string.format("  |cFFB84DUPDATED (%s%d)|r", diff >= 0 and "+" or "", diff)
    end
    return b
end

-- for !friends / !guild / !guild2 searches
local function rosterMatch(owner, wantFriend, wantGuild)
    local info = rosterInfo(owner)
    if not info then return false end
    if wantFriend and info.friend then return true end
    if wantGuild then
        for _, gi in ipairs(info.guilds) do
            if wantGuild == 0 or gi == wantGuild then return true end
        end
    end
    return false
end

local function newestKey(e)
    return math.max(e.fs or 0, e.fu or 0)
end

------------------------------------------------------------------------
-- Name Search panel
------------------------------------------------------------------------
local function searchRowSetup(row, data)
    local e = data.entry
    local shown = (e.n and e.n ~= "") and e.n or ("(" .. houseNameFor(e.c) .. ")")
    -- markers go in front of the name, so long names that end in "..." can't hide them
    shown = statusDot(CURRENT_WORLD, e.o, e.c) .. HTF.EphemeraMarkup(e.o, e.c, 16) .. awardIcon(CURRENT_WORLD, e.o, e.c) .. rosterMarkup(e.o, 16) .. shown
    shown = shown .. badges(e)
    fillRow(row, shown, houseNameFor(e.c), e.o, e.f, 0, false)
    row.data = data
    if not row.htfSearchInit then
        row.htfSearchInit = true
        row:SetHandler("OnMouseEnter", function(self)
            ZO_ScrollList_MouseEnter(searchList, self)
            local en = self.data.entry
            local extra = visitTooltipLines(CURRENT_WORLD, en.o, en.c)
            for _, l in ipairs(HTF.EphemeraTooltipLines(en.o, en.c)) do extra[#extra + 1] = l end
            for _, l in ipairs(rosterTooltipLines(en.o)) do extra[#extra + 1] = l end
            local aw = { HTF.TitleLine(en.o, en.c, en.n) }
            for _, t in ipairs(awardsFor(CURRENT_WORLD, en.o, en.c) or {}) do aw[#aw + 1] = t end
            showAwardsTooltip(self, aw, extra)
        end)
        row:SetHandler("OnMouseExit", function(self)
            ZO_ScrollList_MouseExit(searchList, self)
            ClearTooltip(InformationTooltip)
        end)
        row:SetHandler("OnMouseDoubleClick", function(self)
            HTF.Visit(self.data.entry.o, self.data.entry.c)
        end)
        row:SetHandler("OnMouseUp", function(self, button, upInside)
            if not upInside then return end
            selectedSearch = self.data.entry
            ZO_ScrollList_SelectData(searchList, self.data)
            if button == MOUSE_BUTTON_INDEX_RIGHT then
                local entry = self.data.entry
                ClearMenu()
                AddMenuItem("Visit", function() HTF.Visit(entry.o, entry.c) end)
                AddMenuItem("Copy info for stream", function() HTF.ShowCopy(entry.o, entry.c, entry.n, CURRENT_WORLD) end)
                AddMenuItem("Send a sweetroll (tip optional)...", function() HTF.ShowThanksMenu(self, entry.o, entry.c, entry.n, CURRENT_WORLD) end)
                AddMenuItem("Add to collection...", function()
                    zo_callLater(function()
                        showFolderPicker(self, function(id) addHomeToFolder(id, entry) end)
                    end, 50)
                end)
                AddMenuItem("Add award...", function()
                    askText("Add Award", "Contest and placing, e.g. \"Houseborn 2025, Challenge, 1st\":", "", function(txt)
                        addMyAward(CURRENT_WORLD, entry.o, entry.c, txt); HTF.RefreshSearch(); HTF.RefreshCollections()
                    end)
                end)
                if hasMyAwards(CURRENT_WORLD, entry.o, entry.c) then
                    AddMenuItem("Clear my awards", function()
                        clearMyAwards(CURRENT_WORLD, entry.o, entry.c); HTF.RefreshSearch(); HTF.RefreshCollections()
                    end)
                end
                HTF.AddEphemeraMenuItem(entry.o, entry.c)
                HTF.AddSkipMenuItem(CURRENT_WORLD, entry.o, entry.c, entry.n)
                ShowMenu(self)
            end
        end)
    end
end

local sortKeyCache = setmetatable({}, { __mode = "k" })   -- entry -> { name, sort key }
local textCache = setmetatable({}, { __mode = "k" })      -- entry -> { name, trimmed, lower name, lower owner }

-- The whole catalog, kept sorted; rebuilt only when the catalog or the sort order changes.
-- Searches then just filter it in order, so typing stays quick even with tens of thousands of homes.
local sortedCache
function HTF.CatalogChanged() sortedCache = nil end

local function sortedCatalog()
    if sortedCache and sortedCache.newest == (HTF.sortNewest and true or false) and sortedCache.sv == sv then
        return sortedCache.list
    end
    local list = {}
    for _, e in pairs(sv.catalog) do
        local nm = (e.n and e.n ~= "") and e.n or houseNameFor(e.c)
        local cached = sortKeyCache[e]
        if not cached or cached[1] ~= nm then cached = { nm, sortKey(nm) }; sortKeyCache[e] = cached end
        e._sk = cached[2]
        list[#list + 1] = e
    end
    if HTF.sortNewest then
        table.sort(list, function(a, b)
            local ka, kb = newestKey(a), newestKey(b)
            if ka == kb then return a._sk < b._sk end
            return ka > kb
        end)
    else
        table.sort(list, function(a, b)
            if a._sk == b._sk then return (a.o or "") < (b.o or "") end
            return a._sk < b._sk
        end)
    end
    for _, e in ipairs(list) do e._sk = nil end
    sortedCache = { list = list, newest = HTF.sortNewest and true or false, sv = sv }
    return list
end

function HTF.RefreshSearch()
    if not searchList or not searchStatus then return end
    local query = string.lower(searchEdit and searchEdit:GetText() or "")
    local words, onlyAwards, onlyNew, onlyUpdated, onlyVisited, onlyUnvisited, onlyRevisit = {}, false, false, false, false, false, false
    local maxTier, contestWord, onlyFriends, onlyGuild, onlySkipped
    local onlyPapers, onlyUnfinished = false, false
    for w in query:gmatch("%S+") do
        if w == "!award" or w == "!awards" or w == "!winner" or w == "!winners" then
            onlyAwards = true
        elseif w == "!gold" or w == "!1st" then
            onlyAwards, maxTier = true, 1
        elseif w == "!podium" or w == "!top3" then
            onlyAwards, maxTier = true, 3
        elseif w == "!houseborn" then
            onlyAwards, contestWord = true, "houseborn"
        elseif w == "!new" then
            onlyNew = true
        elseif w == "!updated" then
            onlyUpdated = true
        elseif w == "!visited" then
            onlyVisited = true
        elseif w == "!unvisited" or w == "!notvisited" then
            onlyUnvisited = true
        elseif w == "!revisit" or w == "!reworked" then
            onlyRevisit = true
        elseif w == "!friend" or w == "!friends" then
            onlyFriends = true
        elseif w == "!papers" or w == "!paper" or w == "!ephemera" then
            onlyPapers = true
        elseif w == "!unfinished" or w == "!morepapers" then
            onlyUnfinished = true
        elseif w == "!skipped" or w == "!skip" then
            onlySkipped = true
        elseif w == "!guild" or w == "!guilds" then
            onlyGuild = 0
        elseif w:match("^!guild[1-5]$") then
            onlyGuild = tonumber(w:sub(7))
        else
            words[#words + 1] = w
        end
    end

    -- Search the builder's listing name only; words starting with @ search the owner.
    -- Listings the builder never named are left out (nothing to search on).
    local results, named, unnamed = {}, 0, 0
    -- private skip list: skipped homes are hidden unless you ask for them with !skipped
    local skipT = HTF.AnySkipped(CURRENT_WORLD) and HTF.SkipTable(CURRENT_WORLD) or nil
    local hiddenSkipped = 0
    for _, e in ipairs(sortedCatalog()) do
        -- trimmed + lowercased name/owner, worked out once per entry and kept while the name is unchanged
        local tc = textCache[e]
        if not tc or tc[1] ~= e.n then
            local trimmed = zo_strtrim(e.n or "")
            tc = { e.n, trimmed, trimmed:lower(), (e.o or ""):lower() }
            textCache[e] = tc
        end
        local nick = tc[2]
        local awarded = awardSlot(CURRENT_WORLD, e.o, e.c) ~= nil
        local skipped = false
        if skipT and skipT[HTF.SkipKey(e.o, e.c)] then skipped = HTF.IsSkipped(CURRENT_WORLD, e.o, e.c) end
        if onlySkipped and not skipped then
            if nick ~= "" then named = named + 1 end
        elseif skipped and not onlySkipped then
            hiddenSkipped = hiddenSkipped + 1
        elseif nick == "" and not awarded and not onlySkipped then
            unnamed = unnamed + 1
        elseif (onlyAwards and not awarded)
            or (maxTier and (bestTier(CURRENT_WORLD, e.o, e.c) or 99) > maxTier)
            or (contestWord and not hasContest(CURRENT_WORLD, e.o, e.c, contestWord)) or (onlyNew and not isNew(e)) or (onlyUpdated and not isUpdated(e))
            or (onlyVisited and not visitInfo(CURRENT_WORLD, e.o, e.c))
            or (onlyUnvisited and visitInfo(CURRENT_WORLD, e.o, e.c))
            or (onlyRevisit and visitStatus(CURRENT_WORLD, e.o, e.c) ~= "changed")
            or ((onlyFriends or onlyGuild) and not rosterMatch(e.o, onlyFriends, onlyGuild))
            or (onlyPapers and not HTF.EphemeraInfo(e.o, e.c))
            or (onlyUnfinished and HTF.EphemeraDone(HTF.EphemeraInfo(e.o, e.c) or { found = 1, total = 1 })) then
            if nick ~= "" then named = named + 1 end
        else
            named = named + 1
            local nameL, ownerL = tc[3], tc[4]
            local ok = true
            for _, w in ipairs(words) do
                local hay = (w:sub(1, 1) == "@") and ownerL or nameL
                if not hay:find(w, 1, true) then ok = false break end
            end
            if ok then results[#results + 1] = e end
        end
    end
    -- results are already in order (they come from the sorted catalog)

    ZO_ScrollList_Clear(searchList)
    local dataList = ZO_ScrollList_GetDataList(searchList)
    for _, e in ipairs(results) do
        dataList[#dataList + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, { entry = e })
    end
    ZO_ScrollList_Commit(searchList)
    if next(sv.catalog) == nil then
        searchStatus:SetText("No builds yet - open Browse Homes, or press Grow Catalog")
    else
        searchStatus:SetText(string.format("%d match  /  %d builds%s", #results, named,
            hiddenSkipped > 0 and string.format("  (%d skipped - !skipped)", hiddenSkipped) or ""))
    end
end

-- Clean Up: pick an age, see the count, confirm
function HTF.ShowCleanupChoice(months)
    local gone, kept = HTF.CleanupCandidates(months)
    if #gone == 0 then
        msg(string.format("nothing to clean: no homes unseen for %d months%s.", months,
            kept > 0 and string.format(" (apart from %d you visited, saved, favorited or that won awards - those always stay)", kept) or ""))
        return
    end
    confirm("Clean Up Catalog", string.format(
        "Remove %d home(s) on this server that haven't been seen listed in %d months?\n\nHomes you visited, saved in a folder, favorited or that won awards always stay%s. Removed homes come back automatically if they show up in Browse again.",
        #gone, months, kept > 0 and string.format(" (%d of them)", kept) or ""), function() HTF.CleanCatalog(months) end)
end

function HTF.ShowGrowMenu(anchor)
    ClearMenu()
    if scan then
        AddMenuItem(string.format("Stop %s (%d of %d)", scan.label, scan.i, #scan.items), function() HTF.StopScan() end)
    else
        AddMenuItem("Quick grow (5 random Browse searches)", function() HTF.GrowCatalog() end)
        AddMenuItem(sv.deepGrowNext and string.format("Deep Grow - resume at house %d", sv.deepGrowNext) or "Deep Grow - search every house type", function() HTF.DeepGrow() end)
        AddMenuItem("Scan my friends' listings", function() HTF.ScanFriends() end)
        for gi = 1, math.min(GetNumGuilds and GetNumGuilds() or 0, 5) do
            local gid = GetGuildId(gi)
            local c = roster.colors[gi]
            local nm = (GetGuildName and GetGuildName(gid)) or ("Guild " .. gi)
            AddMenuItem(string.format("Scan guild %d: %s%s%s", gi, c and ("|c" .. c.hex) or "", nm, c and "|r" or ""), function() HTF.ScanGuild(gi) end)
        end
    end
    AddMenuItem(HTF.Gentle() and "Pace: gentle - switch to normal" or "Pace: normal - switch to gentle",
        function() HTF.SetPace(HTF.Gentle() and "normal" or "gentle") end)
    AddMenuItem("Clean up: not seen in 3 months...", function() HTF.ShowCleanupChoice(3) end)
    AddMenuItem("Clean up: not seen in 6 months...", function() HTF.ShowCleanupChoice(6) end)
    AddMenuItem("Clean up: not seen in 12 months...", function() HTF.ShowCleanupChoice(12) end)
    ShowMenu(anchor)
end

local function buildSearchPanel()
    searchPanel = makePanel("HTF_SearchPanel", "Name Search")

    local editBg = WINDOW_MANAGER:CreateControlFromVirtual("HTF_SearchEditBG", searchPanel, "ZO_EditBackdrop")
    editBg:SetAnchor(TOPLEFT, searchPanel, TOPLEFT, 0, 42)
    editBg:SetDimensions(300, 28)
    searchEdit = WINDOW_MANAGER:CreateControlFromVirtual("HTF_SearchEdit", editBg, "ZO_DefaultEditForBackdrop")
    -- search a moment after you stop typing, not on every letter (big catalogs)
    local typingToken = 0
    searchEdit:SetHandler("OnTextChanged", function()
        typingToken = typingToken + 1
        local tok = typingToken
        zo_callLater(function() if tok == typingToken then HTF.RefreshSearch() end end, 250)
    end)
    if searchEdit.SetDefaultText then searchEdit:SetDefaultText("name, @owner, !award, !gold, !houseborn, !new") end

    local sortBtn
    sortBtn = makeButton("HTF_SearchSort", searchPanel, "Sort: A-Z", 140, function()
        HTF.sortNewest = not HTF.sortNewest
        root.sortNewest = HTF.sortNewest
        sortBtn:SetText(HTF.sortNewest and "Sort: Newest" or "Sort: A-Z")
        HTF.RefreshSearch()
    end)
    sortBtn:SetAnchor(LEFT, editBg, RIGHT, 10, 0)
    HTF.sortBtn = sortBtn

    searchStatus = makeLabel("HTF_SearchStatus", searchPanel, "", "ZoFontGameSmall", 0, 0)
    searchStatus:ClearAnchors()
    searchStatus:SetAnchor(LEFT, sortBtn, RIGHT, 10, 0)

    makeHeaders(searchPanel, 80, "ITEMS")
    searchList = makeList("HTF_SearchList", searchPanel, 102, 90, searchRowSetup)
    ZO_ScrollList_EnableSelection(searchList, "ZO_ThinListHighlight", function(prev, sel)
        selectedSearch = sel and sel.entry or nil
    end)

    local visit = makeButton("HTF_SearchVisit", searchPanel, "Visit", 100, function()
        if selectedSearch then HTF.Visit(selectedSearch.o, selectedSearch.c) else alert("Pick a home in the list first.") end
    end)
    visit:SetAnchor(BOTTOMLEFT, searchPanel, BOTTOMLEFT, 0, -48)
    local add = makeButton("HTF_SearchAdd", searchPanel, "Add to Collection", 175, function(self)
        if selectedSearch then
            local entry = selectedSearch
            showFolderPicker(self, function(id) addHomeToFolder(id, entry) end)
        else
            alert("Pick a home in the list first.")
        end
    end)
    add:SetAnchor(LEFT, visit, RIGHT, 10, 0)
    local copyBtn = makeButton("HTF_SearchCopy", searchPanel, "Copy Info", 120, function()
        if selectedSearch then
            HTF.ShowCopy(selectedSearch.o, selectedSearch.c, selectedSearch.n, CURRENT_WORLD)
        else
            alert("Pick a home in the list first.")
        end
    end)
    copyBtn:SetAnchor(LEFT, add, RIGHT, 10, 0)
    local growBtn = makeButton("HTF_SearchGrow", searchPanel, "Grow Catalog...", 150, function(self) HTF.ShowGrowMenu(self) end)
    growBtn:SetAnchor(LEFT, copyBtn, RIGHT, 10, 0)

    local hint = makeLabel("HTF_SearchHint", searchPanel,
        "Dots: empty = not visited, red = visited, green = reworked. Houses = your guilds, person = friend. Search: @owner !award !gold !podium !houseborn !new !updated !visited !unvisited !revisit !friends !guild !guild2 !skipped !papers !unfinished",
        "ZoFontGameSmall", 0, 0)
    hint:ClearAnchors()
    hint:SetAnchor(BOTTOMLEFT, searchPanel, BOTTOMLEFT, 0, -2)
    wideLabels[#wideLabels + 1] = hint

    searchPanel:SetHandler("OnEffectivelyShown", function() HTF.RefreshSearch() end)
end

------------------------------------------------------------------------
-- My Collections panel
------------------------------------------------------------------------
local folderRowMenu, homeRowMenu

local function homeName(h)
    if h.cn and h.cn ~= "" then return h.cn end
    if h.n and h.n ~= "" then return h.n end
    return "(" .. houseNameFor(h.c) .. ")"
end

-- text for a whole folder: sub-folders become headings (== one level down ==, === two levels ===).
-- The first line names the list, so a friend can paste it into Import -> A shared list.
local SHARE_HEADER = "Houser's Compendium list: "
HTF.folderListBuilders.build = function(folderId)
    local top = col.folders[folderId]
    if not top then return nil end
    local out, count = { "", SHARE_HEADER .. top.name }, 0
    local function walk(id, depth)
        local f = col.folders[id]
        if depth > 0 then
            local eq = string.rep("=", depth + 1)
            out[#out + 1] = ""
            out[#out + 1] = eq .. " " .. f.name .. " " .. eq
        end
        local homes = {}
        for _, h in pairs(f.homes) do homes[#homes + 1] = h end
        table.sort(homes, function(a, b) return sortKey(homeName(a)) < sortKey(homeName(b)) end)
        for _, h in ipairs(homes) do
            local listingName = (h.n and h.n ~= "") and h.n or h.cn
            local line1, line2 = streamText(h.o, h.c, listingName, h.w)
            if h.unlisted then line1 = line1 .. (root.copyOneLine and "  (unlisted)" or "\n(currently unlisted)") end
            if h.hl and h.hl ~= "" then line1 = line1 .. "\nHighlight: " .. h.hl end
            if h.photo and h.photo ~= "" then line1 = line1 .. "\nPhoto: " .. h.photo end
            out[#out + 1] = ""
            out[#out + 1] = line1
            if line2 ~= "" then out[#out + 1] = line2 end
            count = count + 1
        end
        for _, child in ipairs(childFolders(id)) do walk(child, depth + 1) end
    end
    walk(folderId, 0)
    table.remove(out, 1)   -- leading blank line
    return top.name, table.concat(out, "\n"), count
end

local function collRowSetup(row, data)
    row.data = data
    if data.kind == "folder" then
        local f = col.folders[data.id]
        local arrow = f.open and "|t16:16:EsoUI/Art/Buttons/tree_open_up.dds|t " or "|t16:16:EsoUI/Art/Buttons/tree_closed_up.dds|t "
        fillRow(row, arrow .. f.name .. "  |c999999(" .. folderHomeCount(data.id) .. ")|r", "", "", nil, data.depth, false, false, true)
        row:GetNamedChild("Name"):SetColor(GOLD:UnpackRGBA())
    else
        local h = data.home
        local nick = homeName(h)
        nick = statusDot(h.w or CURRENT_WORLD, h.o, h.c) .. HTF.EphemeraMarkup(h.o, h.c, 16) .. awardIcon(h.w or CURRENT_WORLD, h.o, h.c) .. rosterMarkup(h.o, 16) .. HTF.PhotoMarkup(h) .. nick
        if isHere(h) then
            local e = sv.catalog[keyFor(h.o, h.c)]
            if e and isUpdated(e) then nick = nick .. badges({ f = e.f, pf = e.pf, fu = e.fu }) end
        end
        if h.hl and h.hl ~= "" then nick = nick .. "  |c999999(highlight)|r" end
        if h.note and h.note ~= "" then nick = nick .. "  |c999999(note)|r" end
        fillRow(row, nick, houseNameFor(h.c), h.o, shortWorld(h.w or CURRENT_WORLD), data.depth, not isHere(h), h.unlisted)
    end
    if not row.htfCollInit then
        row.htfCollInit = true
        row:SetHandler("OnMouseEnter", function(self)
            ZO_ScrollList_MouseEnter(collList, self)
            if self.data.kind == "home" then showHomeTooltip(self, self.data.home) end
        end)
        row:SetHandler("OnMouseExit", function(self)
            ZO_ScrollList_MouseExit(collList, self)
            ClearTooltip(InformationTooltip)
        end)
        row:SetHandler("OnMouseDoubleClick", function(self)
            if self.data.kind == "home" then HTF.VisitHome(self.data.home) end
        end)
        row:SetHandler("OnMouseUp", function(self, button, upInside)
            if not upInside then return end
            if button == MOUSE_BUTTON_INDEX_RIGHT then
                if self.data.kind == "folder" then folderRowMenu(self) else homeRowMenu(self) end
            elseif self.data.kind == "folder" then
                local f = col.folders[self.data.id]
                f.open = not f.open
                HTF.RefreshCollections()
            end
        end)
    end
end

function folderRowMenu(row)
    local id = row.data.id
    local f = col.folders[id]
    ClearMenu()
    AddMenuItem("Add the house I'm in here", function() HTF.AddCurrentHouse(row, id) end)
    AddMenuItem("Copy folder list (for posts)", function() HTF.ShowFolderList(id) end)
    AddMenuItem("New folder inside...", function()
        askText("New Folder", "New folder inside \"" .. f.name .. "\":", "", function(txt)
            if newFolder(txt, id) then HTF.RefreshCollections() end
        end)
    end)
    AddMenuItem("Rename...", function()
        askText("Rename Folder", "New name for \"" .. f.name .. "\":", f.name, function(txt)
            txt = zo_strtrim(txt)
            if txt ~= "" then f.name = txt; HTF.RefreshCollections() end
        end)
    end)
    AddMenuItem("Move into another folder...", function()
        zo_callLater(function()
            ClearMenu()
            AddMenuItem("(top level)", function() f.parent = 0; HTF.RefreshCollections() end)
            for _, p in ipairs(folderPaths()) do
                if p.id ~= id and not isDescendant(p.id, id) then
                    AddMenuItem(string.rep("      ", p.depth) .. p.name, function()
                        f.parent = p.id; col.folders[p.id].open = true; HTF.RefreshCollections()
                    end)
                end
            end
            ShowMenu(row)
        end, 50)
    end)
    AddMenuItem("Delete folder", function()
        confirm("Delete Folder", "Delete \"" .. f.name .. "\" and everything inside it (" ..
            folderHomeCount(id) .. " homes)?", function()
            deleteFolder(id); HTF.RefreshCollections()
        end)
    end)
    ShowMenu(row)
end

function homeRowMenu(row)
    local folderId, key, h = row.data.folderId, row.data.key, row.data.home
    ClearMenu()
    AddMenuItem(isHere(h) and "Visit" or ("Visit (log into " .. shortWorld(h.w) .. " first)"), function() HTF.VisitHome(h) end)
    AddMenuItem("Copy info for stream", function()
        local listingName = (h.n and h.n ~= "") and h.n or h.cn
        HTF.ShowCopy(h.o, h.c, listingName, h.w)
    end)
    AddMenuItem("Send a sweetroll (tip optional)...", function()
        HTF.ShowThanksMenu(row, h.o, h.c, (h.n and h.n ~= "") and h.n or h.cn, h.w or CURRENT_WORLD)
    end)
    AddMenuItem("Rename entry...", function()
        askText("Rename Entry", "Your name for this home (leave empty to use the listing name):", h.cn or "", function(txt)
            h.cn = zo_strtrim(txt or ""); if h.cn == "" then h.cn = nil end
            HTF.RefreshCollections()
        end)
    end)
    AddMenuItem("Edit note...", function()
        askText("Note", "Note for " .. homeName(h) .. ":", h.note or "", function(txt)
            h.note = txt; HTF.RefreshCollections()
        end)
    end)
    AddMenuItem("Edit highlight...", function()
        askText("Highlight", "What to look for in " .. homeName(h) .. " (e.g. \"cobbled clock tower by the east stairs\"). Shared with the list:", h.hl or "", function(txt)
            h.hl = zo_strtrim(txt or ""); if h.hl == "" then h.hl = nil end
            HTF.RefreshCollections()
        end)
    end)
    AddMenuItem(h.photo and "Change photo link..." or "Add photo link...", function()
        askText("Photo Link", "Paste a link to a screenshot (Discord, Imgur...) with Ctrl+V. Leave empty to remove:", h.photo or "", function(txt)
            h.photo = zo_strtrim(txt or ""); if h.photo == "" then h.photo = nil end
            HTF.RefreshCollections()
        end)
    end)
    if h.photo then
        AddMenuItem("Open photo in browser", function() HTF.OpenPhoto(h.photo) end)
        AddMenuItem("Copy photo link", function()
            HTF.ShowTextList(function() return "Photo link - Ctrl+C, then paste into your browser", h.photo, nil end)
        end)
    end
    AddMenuItem("Add award...", function()
        askText("Add Award", "Contest and placing, e.g. \"Houseborn 2025, Challenge, 1st\":", "", function(txt)
            addMyAward(h.w or CURRENT_WORLD, h.o, h.c, txt); HTF.RefreshCollections(); HTF.RefreshSearch()
        end)
    end)
    if hasMyAwards(h.w or CURRENT_WORLD, h.o, h.c) then
        AddMenuItem("Clear my awards", function()
            clearMyAwards(h.w or CURRENT_WORLD, h.o, h.c); HTF.RefreshCollections(); HTF.RefreshSearch()
        end)
    end
    AddMenuItem("Also add to another folder...", function()
        zo_callLater(function()
            showFolderPicker(row, function(id) addHomeToFolder(id, h) end, nil)
        end, 50)
    end)
    AddMenuItem("Move to another folder...", function()
        zo_callLater(function()
            showFolderPicker(row, function(id)
                if id ~= folderId then
                    addHomeToFolder(id, h)
                    col.folders[folderId].homes[key] = nil
                    HTF.RefreshCollections()
                end
            end, nil)
        end, 50)
    end)
    AddMenuItem(h.unlisted and "Mark as listed again" or "Mark as unlisted", function()
        if h.unlisted then h.unlisted, h.unlistedSince = nil, nil
        else h.unlisted, h.unlistedSince = true, GetTimeStamp() end
        HTF.RefreshCollections()
    end)
    AddMenuItem("Remove from this folder", function()
        col.folders[folderId].homes[key] = nil
        HTF.RefreshCollections()
    end)
    HTF.AddEphemeraMenuItem(h.o, h.c)
    HTF.AddSkipMenuItem(h.w or CURRENT_WORLD, h.o, h.c, h.n)
    ShowMenu(row)
end

function HTF.RefreshCollections()
    if not collList then return end
    ZO_ScrollList_Clear(collList)
    local dataList = ZO_ScrollList_GetDataList(collList)
    -- Photos only (idea board): just the homes with a photo link, in their folders, every folder open
    local photosOnly = HTF.photosOnly
    local function hasPhotoBelow(id)
        for _, h in pairs(col.folders[id].homes) do if HTF.HasPhoto(h) then return true end end
        for _, cid in ipairs(childFolders(id)) do if hasPhotoBelow(cid) then return true end end
        return false
    end
    local function walk(parentId, depth)
        for _, id in ipairs(childFolders(parentId)) do
          if not photosOnly or hasPhotoBelow(id) then
            dataList[#dataList + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, { kind = "folder", id = id, depth = depth })
            local f = col.folders[id]
            if f.open or photosOnly then
                walk(id, depth + 1)
                local homes = {}
                for key, h in pairs(f.homes) do
                    if not photosOnly or HTF.HasPhoto(h) then homes[#homes + 1] = { key = key, h = h } end
                end
                table.sort(homes, function(a, b) return sortKey(homeName(a.h)) < sortKey(homeName(b.h)) end)
                for _, item in ipairs(homes) do
                    dataList[#dataList + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE,
                        { kind = "home", folderId = id, key = item.key, home = item.h, depth = depth + 1 })
                end
            end
          end
        end
    end
    walk(0, 0)
    ZO_ScrollList_Commit(collList)
    if HTF.collEmpty then HTF.collEmpty:SetHidden(next(col.folders) ~= nil) end
end

function HTF.TogglePhotosOnly(on)
    if on == nil then on = not HTF.photosOnly end
    HTF.photosOnly = on and true or nil
    if HTF.photosBtn then HTF.photosBtn:SetText(HTF.photosOnly and "Show all" or "Photos only") end
    HTF.RefreshCollections()
    if HTF.photosOnly then
        local n = 0
        for _, f in pairs(col.folders) do for _, h in pairs(f.homes) do if HTF.HasPhoto(h) then n = n + 1 end end end
        msg(n == 0 and "no saved homes have a photo link yet - right-click a saved home > Add photo link..."
            or string.format("showing only the %d saved home%s with a photo - right-click > Open photo in browser. Press Show all to go back.", n, n == 1 and "" or "s"))
    end
end

local function buildCollectionsPanel()
    collPanel = makePanel("HTF_CollPanel", "My Collections")

    local newBtn = makeButton("HTF_CollNew", collPanel, "New Folder", 125, function()
        askText("New Folder", "Name for the new folder:", "", function(txt)
            if newFolder(txt, 0) then HTF.RefreshCollections() end
        end)
    end)
    newBtn:SetAnchor(TOPLEFT, collPanel, TOPLEFT, 0, 42)
    local addHere = makeButton("HTF_CollAddHere", collPanel, "Add This House", 145, function(self)
        HTF.AddCurrentHouse(self)
    end)
    addHere:SetAnchor(LEFT, newBtn, RIGHT, 10, 0)
    local import = makeButton("HTF_CollImport", collPanel, "Import...", 150, function(self)
        ClearMenu()
        AddMenuItem("My Home Tours favorites", function() HTF.ImportFavorites() end)
        AddMenuItem("A shared list (paste from Discord)...", function() HTF.ShowImport("list") end)
        ShowMenu(self)
    end)
    import:SetAnchor(LEFT, addHere, RIGHT, 10, 0)
    local checkBtn = makeButton("HTF_CollCheck", collPanel, "Check Listings", 145, function() HTF.CheckCollections() end)
    checkBtn:SetAnchor(LEFT, import, RIGHT, 10, 0)
    HTF.photosBtn = makeButton("HTF_CollPhotos", collPanel, "Photos only", 110, function() HTF.TogglePhotosOnly() end)
    -- on the title row, next to "My Collections": the button row is already as wide as the visible panel
    HTF.photosBtn:SetAnchor(LEFT, collPanel:GetNamedChild("Title"), RIGHT, 30, 2)

    HTF.checkStatus = makeLabel("HTF_CollCheckStatus", collPanel, "", "ZoFontGameSmall", 0, 0)
    HTF.checkStatus:ClearAnchors()
    HTF.checkStatus:SetAnchor(TOPRIGHT, collPanel, TOPRIGHT, -10, 10)

    makeHeaders(collPanel, 80, "SERVER")
    collList = makeList("HTF_CollList", collPanel, 102, 44, collRowSetup)

    HTF.collEmpty = makeLabel("HTF_CollEmpty", collPanel,
        "No folders yet. Press New Folder to start - e.g. \"Holidays\", then right-click it to add \"Christmas\" inside.",
        "ZoFontGame", 0, 110)
    wideLabels[#wideLabels + 1] = HTF.collEmpty

    local hint = makeLabel("HTF_CollHint", collPanel,
        "Click a folder to open/close. Right-click for options (Copy folder list to share it on Discord). Double-click to visit. Import > A shared list reads a friend's copied list.",
        "ZoFontGameSmall", 0, 0)
    hint:ClearAnchors()
    hint:SetAnchor(BOTTOMLEFT, collPanel, BOTTOMLEFT, 0, -2)
    wideLabels[#wideLabels + 1] = hint

    collPanel:SetHandler("OnEffectivelyShown", function() HTF.RefreshCollections() end)
end

------------------------------------------------------------------------
-- Contest Winners panel: built from HomeTourFinderAwards.lua + imported results
------------------------------------------------------------------------
-- "☠️🏆 CHALLENGE MODE WINNERS ❖" -> "Challenge". ESO's %w can count emoji bytes as
-- letters, so non-ASCII bytes are removed explicitly first.
local function cleanHeading(h)
    h = tostring(h or ""):gsub("[\128-\255]", " ")
    h = h:gsub("[^%a%d%s']", " ")
    h = " " .. h:lower() .. " "
    for _, w in ipairs({ "winners", "winner", "mode", "contest", "mentions", "mention", "special" }) do
        h = h:gsub("%s" .. w .. "%s", " ")
    end
    h = zo_strtrim(h:gsub("%s+", " "))
    h = h:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end)
    return h
end
HTF.CleanHeading = cleanHeading

local awardList
local houseIdByName   -- loose house name -> house id (built on first use)

local function houseIdForName(name)
    if not houseIdByName then
        houseIdByName = {}
        for id = 1, 400 do
            local c = safe(GetCollectibleIdForHouse, id)
            if c and c ~= 0 then
                local n = safe(GetCollectibleName, c)
                if n and n ~= "" then houseIdByName[looseHouse(zo_strformat and zo_strformat("<<1>>", n) or n)] = id end
            end
        end
    end
    return houseIdByName[looseHouse(name)]
end

-- 1.3.1: contest entries with no house (seen Dec 8 2026: an imported DDA list had "Surprise Awakening"
-- by @nooientjie with the house column empty). Find the house ourselves, in this order:
--   1. a house you picked for this entry (right-click > "This is ..."), kept in root.houseFix
--   2. the entry's house name
--   3. the owner's Home Tours listing whose name matches the entry's title (from the catalog this addon keeps)
function HTF.LooseTitle(t) return (string.lower(tostring(t or "")):gsub("[^%w]", "")) end
function HTF.FixKey(a) return normOwner(a.o) .. "|" .. HTF.LooseTitle(a.t) end

-- the owner's listings this addon has seen on this server: { { c = collectible, n = listing name }, ... }
function HTF.OwnerListings(o)
    local out, want = {}, normOwner(o)
    for _, e in pairs((sv and sv.catalog) or {}) do
        if e.c and normOwner(e.o) == want then out[#out + 1] = { c = e.c, n = e.n or "" } end
    end
    table.sort(out, function(x, y) return (x.n or "") < (y.n or "") end)
    return out
end

function HTF.ResolveHouseId(a)
    if a.id then return a.id, "list" end
    local fix = root and root.houseFix and root.houseFix[HTF.FixKey(a)]
    if fix then return fix, "picked" end
    if fix == false then return nil end          -- you said the found home was wrong: wait for your pick
    if a.h and a.h ~= "" then
        local id = houseIdForName(a.h)
        if id then return id, "name" end
    end
    if a.t and a.t ~= "" and (not a.w or a.w == CURRENT_WORLD) then
        local want, found = HTF.LooseTitle(a.t), nil
        if want == "" then return nil end
        for _, l in ipairs(HTF.OwnerListings(a.o)) do
            local n = HTF.LooseTitle(l.n)
            if n ~= "" and (n == want or (#want >= 6 and n:find(want, 1, true)) or (#n >= 6 and want:find(n, 1, true))) then
                if found and found ~= l.c then return nil end      -- two listings match: let the user pick
                found = l.c
            end
        end
        if found then
            local id = safe(GetCollectibleReferenceId, found)
            if id and id ~= 0 then return id, "found" end
        end
    end
    return nil
end

function HTF.RefreshAfterFix()
    HTF.BuildAwardIndex(); HTF.RefreshAwards(); HTF.RefreshSearch(); HTF.RefreshCollections()
end
function HTF.PickHouseFor(a, houseId)
    root.houseFix = root.houseFix or {}
    root.houseFix[HTF.FixKey(a)] = houseId
    HTF.RefreshAfterFix()
end
function HTF.ForgetHouseFor(a)
    if root.houseFix then root.houseFix[HTF.FixKey(a)] = nil end
    HTF.RefreshAfterFix()
end

-- ask Home Tours for this owner's listings, then look again
function HTF.SearchOwnerFor(a)
    local m = HOUSE_TOURS_SEARCH_MANAGER
    local ok = m and pcall(function()
        local f = m:GetSearchFilters(BROWSE_TYPE)
        f:SetTags({})
        f:SetHouseIds({})
        f:SetHouseCategoryTypes({})
        f:SetDisplayName(a.o)
        m:ExecuteSearch(BROWSE_TYPE)
    end)
    if not ok then msg("couldn't search Home Tours right now - open Home Tours once and try again.") return end
    msg("searching Home Tours for " .. tostring(a.o) .. "'s homes...")
    zo_callLater(function()
        HTF.RefreshAfterFix()
        local id = HTF.ResolveHouseId(a)
        if id then msg("found it: " .. tostring(a.t) .. ".")
        elseif #HTF.OwnerListings(a.o) > 0 then msg("found " .. tostring(a.o) .. "'s homes - right-click the entry to pick which one it is.")
        else msg("no Home Tours listings for " .. tostring(a.o) .. " on this server.") end
    end, 4000)
end

-- one flat list of winners: { contest, cat, r, m, o, w, id, h, t, imported }
local function allWinners()
    local out = {}
    for _, a in ipairs(HTF.awardsData or {}) do
        local id, how = HTF.ResolveHouseId(a)
        out[#out + 1] = { contest = a.a, cat = a.cat, r = a.r, m = a.m, o = a.o, w = a.w,
            id = id, how = how, h = a.h, t = a.t }
    end
    for key, contest in pairs(root.importedAwards or {}) do
        for _, a in ipairs(contest.list or {}) do
            local id, how = HTF.ResolveHouseId(a)
            out[#out + 1] = { contest = contest.name, cat = a.cat, r = a.r, m = a.m, o = a.o, w = a.w,
                id = id, how = how, h = a.h, t = a.t, imported = key }
        end
    end
    return out
end

local function winnerC(e)
    return e.id and safe(GetCollectibleIdForHouse, e.id) or nil
end

local function winnerHouse(e)
    local c = winnerC(e)
    local n = c and houseNameFor(c) or ""
    if n == "" then n = e.h or "" end
    return n
end

local function awardGroupOpen(key)
    root.awardOpen = root.awardOpen or {}
    return root.awardOpen[key] == true
end

-- groups: contest (newest first) -> category in posted order, mentions last
local function awardTree()
    local contests, order = {}, {}
    for _, e in ipairs(allWinners()) do
        local ct = contests[e.contest]
        if not ct then
            ct = { name = e.contest, groups = {}, gorder = {}, imported = e.imported, n = 0 }
            contests[e.contest] = ct
            order[#order + 1] = e.contest
        end
        local cat = e.cat
        if e.imported and cat then cat = cleanHeading(cat) end
        local g = e.m and "Special Mentions" or (cat and cat ~= "" and cat or "Winners")
        if not ct.groups[g] then ct.groups[g] = {}; ct.gorder[#ct.gorder + 1] = g end
        table.insert(ct.groups[g], e)
        ct.n = ct.n + 1
    end
    table.sort(order, function(a, b) return a:lower() > b:lower() end)
    for _, ct in pairs(contests) do
        -- others keep their posted order, mentions go last
        local reordered, hasMentions = {}, false
        for _, g in ipairs(ct.gorder) do
            if g == "Special Mentions" then hasMentions = true else reordered[#reordered + 1] = g end
        end
        if hasMentions then reordered[#reordered + 1] = "Special Mentions" end
        ct.gorder = reordered
        for _, list in pairs(ct.groups) do
            table.sort(list, function(x, y)
                if (x.r or 99) ~= (y.r or 99) then return (x.r or 99) < (y.r or 99) end
                if (x.m or "") ~= (y.m or "") then return (x.m or "") < (y.m or "") end
                return (x.o or ""):lower() < (y.o or ""):lower()
            end)
        end
    end
    return contests, order
end

local function winnerLines(e)
    local c = winnerC(e)
    local title = e.t
    if c then return streamText(e.o, c, title, e.w) end
    local l1 = root.copyOneLine and string.format('"%s" by %s - %s (%s)', title or "", e.o, e.h or "", serverLabel(e.w))
        or string.format("Builder: %s\nHouse: %s\nServer: %s\nTitle: %s", e.o, e.h or "", serverLabel(e.w), title or "")
    return l1, ""
end

local function contestListText(ct)
    local out = {}
    for _, g in ipairs(ct.gorder) do
        out[#out + 1] = ""
        out[#out + 1] = "== " .. g .. " =="
        for _, e in ipairs(ct.groups[g]) do
            local l1, l2 = winnerLines(e)
            out[#out + 1] = ""
            out[#out + 1] = (e.r and ordinal(e.r) or e.m or "")
            out[#out + 1] = l1
            if l2 ~= "" then out[#out + 1] = l2 end
        end
    end
    table.remove(out, 1)
    return ct.name, table.concat(out, "\n"), ct.n
end

function HTF.RefreshAwards()
    if not awardList then return end
    ZO_ScrollList_Clear(awardList)
    local dataList = ZO_ScrollList_GetDataList(awardList)
    local contests, order = awardTree()
    for _, name in ipairs(order) do
        local ct = contests[name]
        local ckey = "c|" .. name
        dataList[#dataList + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, { kind = "contest", key = ckey, ct = ct, depth = 0 })
        if awardGroupOpen(ckey) then
            for _, g in ipairs(ct.gorder) do
                local gkey = ckey .. "|" .. g
                dataList[#dataList + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, { kind = "group", key = gkey, name = g, n = #ct.groups[g], depth = 1 })
                if awardGroupOpen(gkey) then
                    for _, e in ipairs(ct.groups[g]) do
                        dataList[#dataList + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, { kind = "winner", e = e, depth = 2 })
                    end
                end
            end
        end
    end
    ZO_ScrollList_Commit(awardList)
    if HTF.awardEmpty then HTF.awardEmpty:SetHidden(#order > 0) end
end

-- Contest Winners columns: title gets the room the server column ("NA") doesn't need,
-- plus a third of the house column.
local function awardCols()
    local shift = math.floor(COLS.house * 0.35)
    local serverW = 34
    local extra = COLS.count - serverW
    return {
        nameW = COLS.name + shift + extra,
        houseX = 6 + COLS.name + COLS.gap + shift + extra,
        houseW = COLS.house - shift,
        ownerW = COLS.owner,
        serverW = serverW,
    }
end

local function layoutAwardHeaders()
    local h = headerLabels[awardPanel]
    if not h then return end
    local g = awardCols()
    for _, l in ipairs(h) do l:ClearAnchors() end
    h[1]:SetAnchor(TOPLEFT, awardPanel, TOPLEFT, 6, h.y)
    h[2]:SetAnchor(TOPLEFT, awardPanel, TOPLEFT, g.houseX, h.y)
    h[3]:SetAnchor(TOPLEFT, awardPanel, TOPLEFT, g.houseX + g.houseW + COLS.gap, h.y)
    h[4]:SetAnchor(TOPRIGHT, awardPanel, TOPLEFT, g.houseX + g.houseW + COLS.gap + g.ownerW + COLS.gap + g.serverW, h.y)
end
HTF.LayoutAwardHeaders = layoutAwardHeaders

local function arrow(open)
    return open and "|t16:16:EsoUI/Art/Buttons/tree_open_up.dds|t " or "|t16:16:EsoUI/Art/Buttons/tree_closed_up.dds|t "
end

local function winnerAsHome(e)
    return { o = e.o, c = winnerC(e), w = e.w, n = e.t or "" }
end

local function awardRowMenu(row)
    local d = row.data
    ClearMenu()
    if d.kind == "winner" then
        local e, c = d.e, winnerC(d.e)
        if c then
            local here = (e.w == CURRENT_WORLD)
            AddMenuItem(here and "Visit" or ("Visit (log into " .. shortWorld(e.w) .. " first)"), function()
                HTF.VisitHome(winnerAsHome(e))
            end)
            AddMenuItem("Copy info for stream", function() HTF.ShowCopy(e.o, c, e.t, e.w) end)
            AddMenuItem("Send a sweetroll (tip optional)...", function() HTF.ShowThanksMenu(row, e.o, c, e.t, e.w) end)
            AddMenuItem("Add to collection...", function()
                zo_callLater(function() showFolderPicker(row, function(id) addHomeToFolder(id, winnerAsHome(e)) end) end, 50)
            end)
            HTF.AddEphemeraMenuItem(e.o, c)
            HTF.AddSkipMenuItem(e.w, e.o, c, e.t)
            if e.how == "picked" or e.how == "found" then
                AddMenuItem("Wrong home? Pick again", function() HTF.PickHouseFor(e, false) end)
            end
        else
            -- no house known: offer this owner's homes we've seen, or a Home Tours search for them
            local here = (not e.w or e.w == CURRENT_WORLD)
            local listings = here and HTF.OwnerListings(e.o) or {}
            for k = 1, math.min(#listings, 8) do
                local l = listings[k]
                local label = (l.n ~= "" and l.n or houseNameFor(l.c)) .. " (" .. houseNameFor(l.c) .. ")"
                AddMenuItem("This is: " .. label, function()
                    local id = safe(GetCollectibleReferenceId, l.c)
                    if id and id ~= 0 then HTF.PickHouseFor(e, id) end
                end)
            end
            if here then
                AddMenuItem("Search Home Tours for " .. tostring(e.o) .. "'s homes", function() HTF.SearchOwnerFor(e) end)
            else
                AddMenuItem("(no house known - log into " .. shortWorld(e.w) .. " to find it)", function() end)
            end
        end
    elseif d.kind == "contest" then
        local ct = d.ct
        AddMenuItem("Copy contest list (for posts)", function() HTF.ShowTextList(function() return contestListText(ct) end) end)
        AddMenuItem((HTF.HostFor(ct.name) and "Change" or "Set") .. " host guild(s)...", function()
            askText("Hosted By", "Guild(s) that ran \"" .. ct.name .. "\", e.g. DDA, The Real Endgame (leave empty for none):",
                HTF.HostFor(ct.name) or "", function(txt)
                HTF.SetHost(ct.name, txt)
                HTF.BuildAwardIndex(); HTF.RefreshAwards(); HTF.RefreshSearch(); HTF.RefreshCollections()
            end)
        end)
        if ct.imported then
            AddMenuItem("Rename...", function()
                askText("Rename Contest", "New name for \"" .. ct.name .. "\":", ct.name, function(txt)
                    txt = zo_strtrim(txt or "")
                    if txt == "" or txt == ct.name then return end
                    local old = root.importedAwards[ct.imported]
                    if not old then return end
                    local newKey = string.lower(txt)
                    root.importedAwards[ct.imported] = nil
                    local target = root.importedAwards[newKey]
                    if target and target ~= old then
                        -- a contest with that name exists: merge into it
                        for _, a in ipairs(old.list) do target.list[#target.list + 1] = a end
                    else
                        old.name = txt
                        root.importedAwards[newKey] = old
                    end
                    -- the host travels with the new name
                    if root.contestHosts and root.contestHosts[string.lower(ct.name)] and not (root.contestHosts[newKey]) then
                        root.contestHosts[newKey] = root.contestHosts[string.lower(ct.name)]
                    end
                    root.awardOpen = root.awardOpen or {}
                    root.awardOpen["c|" .. txt] = true
                    if HTF.lastImportName == ct.name then HTF.lastImportName = txt end
                    HTF.BuildAwardIndex(); HTF.RefreshAwards(); HTF.RefreshSearch(); HTF.RefreshCollections()
                end)
            end)
            AddMenuItem("Remove this imported contest", function()
                confirm("Remove Contest", "Remove the imported \"" .. ct.name .. "\" results? (Re-import any time.)", function()
                    root.importedAwards[ct.imported] = nil
                    HTF.BuildAwardIndex(); HTF.RefreshAwards(); HTF.RefreshSearch(); HTF.RefreshCollections()
                end)
            end)
        end
    end
    ShowMenu(row)
end

local function awardRowSetup(row, data)
    row.data = data
    if data.kind == "contest" then
        local tag = data.ct.imported and "  |c999999(imported)|r" or ""
        local host = HTF.HostFor(data.ct.name)
        local hostTxt = host and ("  |cB0B0B0- hosted by|r " .. HTF.HostMarkup(host)) or ""
        -- count and tag first, host last: on long names only the end of the host gets trimmed
        fillRow(row, arrow(awardGroupOpen(data.key)) .. data.ct.name .. "  |c999999(" .. data.ct.n .. ")|r" .. tag .. hostTxt, "", "", nil, 0, false, false, true)
        row:GetNamedChild("Name"):SetColor(GOLD:UnpackRGBA())
    elseif data.kind == "group" then
        fillRow(row, arrow(awardGroupOpen(data.key)) .. data.name .. "  |c999999(" .. data.n .. ")|r", "", "", nil, 1, false, false, true)
        row:GetNamedChild("Name"):SetColor(GOLD:UnpackRGBA())
    else
        local e = data.e
        local tier = e.r and tierForPlace(e.r) or TIER_MENTION
        local t = TIERS[tier]
        local icon = string.format("|c%s|t18:18:%s:inheritcolor|t|r", t.col, AWARD_ICON)
        local place = e.r and ordinal(e.r) or e.m
        local name = icon .. "|c" .. t.col .. place .. "|r " .. ((e.t and e.t ~= "") and e.t or "(untitled)")
        local c = winnerC(e)
        -- markers in front, as in the other lists: status dot, friend/guild markers, then the ribbon
        if e.w == CURRENT_WORLD then name = rosterMarkup(e.o, 16) .. name end
        if c then name = HTF.EphemeraMarkup(e.o, c, 16) .. name end
        if c then name = statusDot(e.w, e.o, c):gsub(" $", "") .. name end
        fillRow(row, name, winnerHouse(e), e.o, shortWorld(e.w), 1, e.w ~= CURRENT_WORLD, false)
        local g = awardCols()
        local nameL, houseL = row:GetNamedChild("Name"), row:GetNamedChild("House")
        local ownerL, countL = row:GetNamedChild("Owner"), row:GetNamedChild("Count")
        nameL:SetWidth(g.nameW - 22)
        houseL:ClearAnchors(); houseL:SetAnchor(LEFT, row, LEFT, g.houseX, 0); houseL:SetWidth(g.houseW)
        ownerL:SetWidth(g.ownerW)
        countL:SetWidth(g.serverW)
    end
    if not row.htfAwardInit then
        row.htfAwardInit = true
        row:SetHandler("OnMouseEnter", function(self)
            ZO_ScrollList_MouseEnter(awardList, self)
            local d = self.data
            if d.kind == "contest" then
                -- full contest name and every host, one per line (long multi-guild lists get trimmed on the row)
                local lines = { d.ct.name .. string.format("  (%d winner%s)", d.ct.n, d.ct.n == 1 and "" or "s") }
                local host = HTF.HostFor(d.ct.name)
                if host then
                    -- one block (the tooltip puts a blank line between entries)
                    local block = { "Hosted by:" }
                    for part in (host .. " & "):gmatch("(.-)%s&%s") do block[#block + 1] = "   " .. HTF.HostMarkup(part) end
                    lines[#lines + 1] = table.concat(block, "\n")
                else
                    lines[#lines + 1] = "No host set - right-click > Set host guild(s)..."
                end
                showAwardsTooltip(self, nil, lines)
            end
            if d.kind == "winner" then
                local c = winnerC(d.e)
                local e = d.e
                local head = string.format('%s - "%s"\n%s, %s', e.r and (ordinal(e.r) .. " place") or e.m, e.t or "", e.o, winnerHouse(e))
                local lines = { head }
                if c then for _, l in ipairs(visitTooltipLines(e.w, e.o, c)) do lines[#lines + 1] = l end end
                if c then for _, l in ipairs(HTF.EphemeraTooltipLines(e.o, c)) do lines[#lines + 1] = l end end
                if e.w == CURRENT_WORLD then for _, l in ipairs(rosterTooltipLines(e.o)) do lines[#lines + 1] = l end end
                if d.e.w ~= CURRENT_WORLD then lines[#lines + 1] = "On the " .. shortWorld(d.e.w) .. " server - log in there to visit." end
                if not c then lines[#lines + 1] = "No house known for this entry yet. Right-click to find it." end
                showAwardsTooltip(self, nil, lines)
            end
        end)
        row:SetHandler("OnMouseExit", function(self)
            ZO_ScrollList_MouseExit(awardList, self)
            ClearTooltip(InformationTooltip)
        end)
        row:SetHandler("OnMouseDoubleClick", function(self)
            if self.data.kind == "winner" and winnerC(self.data.e) then HTF.VisitHome(winnerAsHome(self.data.e)) end
        end)
        row:SetHandler("OnMouseUp", function(self, button, upInside)
            if not upInside then return end
            if button == MOUSE_BUTTON_INDEX_RIGHT then
                awardRowMenu(self)
            elseif self.data.kind ~= "winner" then
                root.awardOpen = root.awardOpen or {}
                root.awardOpen[self.data.key] = not awardGroupOpen(self.data.key)
                HTF.RefreshAwards()
            end
        end)
    end
end

------------------------------------------------------------------------
-- Import results: paste a results post (Discord/forum). Reads each
--   /script JumpToSpecificHouse("@name", 110)
-- line as one winner, using the lines above it for placing, server, house, title,
-- category ("... WINNERS" headings) and special mentions ("Mention: ...").
------------------------------------------------------------------------

function HTF.ParseResults(text)
    local list = {}
    local cat, mention, place, lastPlace, server, house, title
    for raw in (text .. "\n"):gmatch("([^\n]*)\n") do
        local line = zo_strtrim(raw)
        local lower = line:lower()
        local o, id = line:match('JumpToSpecificHouse%s*%(%s*"(@[^"]+)"%s*,%s*(%d+)%s*%)')
        if o then
            local r = nil
            if not mention then r = place or ((lastPlace or 0) + 1) end
            list[#list + 1] = { o = o, id = tonumber(id), w = server or CURRENT_WORLD, h = house, t = title,
                cat = (not mention) and cat or nil, r = r, m = mention }
            if r then lastPlace = r end
            place, server, house, title = nil, nil, nil, nil
        elseif lower:find("mention") and #line < 80 then
            if line:find(":") then
                -- "Mention: Rising Stars" -> "Rising Star"
                mention = cleanHeading(line:match(":%s*(.+)$") or "")
                mention = mention:gsub("s$", "")
            else
                -- "HONOURABLE MENTIONS" -> "Honourable Mention"
                mention = cleanHeading(line)
                mention = (mention ~= "") and (mention .. " Mention") or ""
            end
            if mention == "" then mention = "Special Mention" end
        elseif lower:find("winners") then
            local h = cleanHeading(line)
            if h ~= "" then cat = h end
            mention, lastPlace = nil, nil
        elseif line:match('^["\226]') and not title and line:match('^["\226\128\156]+(.-)["\226\128\157]') then
            -- "Sky Pirates" plus any emoji after the closing quote
            title = line:match('^["\226\128\156]+(.-)["\226\128\157]')
        elseif line:upper():match("%f[%a]PC%s*[/%-]?%s*[NE][AU]%f[%A]") or line:upper():match("^[NE][AU]%f[%A]") or line:upper():match("%s[NE][AU]$") then
            -- "PC NA Merryvine Estate", "Highhallow Hold PC EU", "PC/EU ...", "... EU"
            local up = line:upper()
            local sv = up:match("PC%s*[/%-]?%s*([NE][AU])%f[%A]") or up:match("^([NE][AU])%f[%A]") or up:match("%s([NE][AU])$")
            server = (sv == "EU") and "EU Megaserver" or "NA Megaserver"
            local rest = line:gsub("[Pp][Cc]%s*[/%-]?%s*[NnEe][AaUu]%f[%A]", ""):gsub("^%s*[NnEe][AaUu]%f[%A]", ""):gsub("%s[NnEe][AaUu]$", "")
            rest = zo_strtrim(rest:gsub("%s+", " "))
            if rest ~= "" then house = rest end
        elseif line:match("^%d+") and #line < 12 then
            place = tonumber(line:match("^(%d+)"))
        elseif line:find("\240\159\148\159", 1, true) then   -- keycap 10 emoji
            place = 10
        end
    end
    return list
end

------------------------------------------------------------------------
-- 1.2.0: winner ANNOUNCEMENT posts (no /script lines), e.g.
--   🥇 @Trasse "Dagothwave"
--   🥈 Tied - @nooientjie "Surprise Awakening" and @Wynsday Mourning "Unit 13"
--   ❄️ @Guardianwulf "A little fixer-upper" - Unique/Inspirational   (under "Special Categories")
-- Houses are looked up in your catalog by build title (Discord names aren't always ESO @names).
------------------------------------------------------------------------
local MEDALS = { ["\240\159\165\135"] = 1, ["\240\159\165\136"] = 2, ["\240\159\165\137"] = 3,
                 [":first_place:"] = 1, [":second_place:"] = 2, [":third_place:"] = 3 }
function HTF.NormTitle(t)
    t = string.lower(zo_strtrim(tostring(t or ""))):gsub("[\128-\255]", ""):gsub("^the%s+", "")
    return (t:gsub("[^%w]", ""))
end
local function normName(o)   -- "@Wynsday Mourning" -> "wynsdaymourning"
    return (string.lower(tostring(o or "")):gsub("[^%w_%.%-]", ""))
end
-- your own homes aren't in the catalog: match their nicknames instead
local function findOwnByTitle(nt)
    for id = 1, 400 do
        local c = safe(GetCollectibleIdForHouse, id)
        if c and c ~= 0 and (safe(IsCollectibleUnlocked, c) ~= false) then
            local nick = safe(GetCollectibleNickname, c)
            if nick and nick ~= "" and HTF.NormTitle(nick) == nt then return id end
        end
    end
    return nil
end
-- -> ESO @owner, house id (or nil, nil)
function HTF.FindByTitle(title, ownerHint, byTitle)
    local nt = HTF.NormTitle(title)
    local hint = normName(ownerHint)
    local me = normName(GetDisplayName())
    if hint ~= "" and hint == me then
        local id = findOwnByTitle(nt)
        if id then return GetDisplayName(), id end
    end
    local cands = (byTitle and byTitle[nt]) or {}
    local pick
    if #cands == 1 then pick = cands[1]
    else
        for _, e in ipairs(cands) do if normName(e.o) == hint then pick = e break end end
    end
    if not pick and hint ~= "" then
        -- title differs from the listing name: fall back to the builder's only listing
        local only, count = nil, 0
        for _, e in pairs(sv.catalog) do
            if normName(e.o) == hint then only = e; count = count + 1; if count > 1 then break end end
        end
        if count == 1 then pick = only end
    end
    if pick then return pick.o, safe(GetCollectibleReferenceId, pick.c) end
    return nil, nil
end
function HTF.TitleIndex()
    local idx = {}
    for _, e in pairs(sv.catalog) do
        local nt = HTF.NormTitle(e.n)
        if nt ~= "" then idx[nt] = idx[nt] or {}; table.insert(idx[nt], e) end
    end
    return idx
end

-- returns list (same shape as ParseResults) and the entries whose house wasn't found
function HTF.ParseAnnouncement(text)
    local list, missing = {}, {}
    local special, cat, lastPlace = false, nil, 0
    local byTitle = HTF.TitleIndex()
    for raw in (text .. "\n"):gmatch("([^\n]*)\n") do
        local line = zo_strtrim(raw)
        local lower = line:lower()
        local entries = {}
        -- every  @name ... "Title"  pair on the line (a tie has two)
        for who, title in line:gmatch('(@[^"\226]-)%s*["\226\128\156]+([^"\226]+)["\226\128\157]+') do
            entries[#entries + 1] = { who = zo_strtrim(who), title = zo_strtrim(title) }
        end
        if #entries == 0 then
            if line ~= "" and not line:find("@", 1, true) and #line < 60 then
                -- a section heading: "Favourites", "Special Categories", "Honourable Mentions"...
                special = (lower:find("special") or lower:find("categor") or lower:find("mention")) and true or false
                local h = cleanHeading(line)
                cat = (not special and h ~= "") and h or nil
                lastPlace = 0
            end
        else
            local place
            for k, r in pairs(MEDALS) do if line:find(k, 1, true) then place = r end end
            if not place then place = tonumber(line:match("^%D-(%d+)[snrt][tdh]")) end
            -- ESO's edit box drops emoji, so medals are often gone: count lines instead.
            -- Everyone on one line ("Tied - @a "x" and @b "y"") shares that line's place.
            if not place and not special then place = lastPlace + 1 end
            -- category text after the last title: '"Hall of Souls" - Most Serene Sanctuary'
            local after = line:match('["\226\128\157]%s*[%-\226\128\147:]+%s*([^"\226]+)$')
            after = after and zo_strtrim(after) or nil
            for _, en in ipairs(entries) do
                -- "@CrimsonPhoenix2018 (@onyxorb)": the name in brackets is the ESO one
                local hint = en.who:match("%((@[^%)]+)%)") or en.who:gsub("%b()", "")
                local o, id = HTF.FindByTitle(en.title, hint, byTitle)
                local a = { o = o or zo_strtrim(hint), id = id, w = CURRENT_WORLD, t = en.title }
                if special or (after and after ~= "" and not place) then
                    a.m = (after and after ~= "") and after or "Special Mention"
                else
                    a.r = place or (lastPlace + 1)
                    a.cat = cat
                end
                if a.r then lastPlace = math.max(lastPlace, a.r) end
                list[#list + 1] = a
                if not id then missing[#missing + 1] = string.format('"%s" (%s)', en.title, a.o) end
            end
        end
    end
    return list, missing
end

-- Read a shared folder list (from Copy folder list) back into homes.
-- Returns listName (from the first line, if present) and a list of
-- { o, id, w, t, hl, photo, path = { "Sub", "SubSub" } }.
function HTF.ParseShareList(text)
    local homes, listName = {}, nil
    local path = {}
    local server, title, hl, photo
    for raw in (text .. "\n"):gmatch("([^\n]*)\n") do
        local line = zo_strtrim(raw)
        local o, id = line:match('JumpToSpecificHouse%s*%(%s*"(@[^"]+)"%s*,%s*(%d+)%s*%)')
        if o then
            local p = {}
            for i, v in ipairs(path) do p[i] = v end
            homes[#homes + 1] = { o = o, id = tonumber(id), w = server or CURRENT_WORLD, t = title, hl = hl, photo = photo, path = p }
            server, title, hl, photo = nil, nil, nil, nil
        elseif line:sub(1, #SHARE_HEADER) == SHARE_HEADER then
            listName = zo_strtrim(line:sub(#SHARE_HEADER + 1))
        elseif line:match("^(=+)%s.-%s=+$") then
            local eq, name = line:match("^(=+)%s+(.-)%s+=+$")
            local depth = #eq - 1
            for i = #path, depth, -1 do path[i] = nil end
            path[depth] = name
            for i = depth + 1, #path do path[i] = nil end
        elseif line:match("^Title:%s") then
            title = zo_strtrim(line:match("^Title:%s*(.*)$"))
        elseif line:match("^Highlight:%s") then
            hl = zo_strtrim(line:match("^Highlight:%s*(.*)$"))
        elseif line:match("^Photo:%s") then
            photo = zo_strtrim(line:match("^Photo:%s*(.*)$"))
        elseif line:match("^Server:%s") then
            server = line:upper():find("EU", 1, true) and "EU Megaserver" or "NA Megaserver"
        elseif line:match('^".-" by @') then
            -- one-line layout: "Title" by @name - House (PC NA)
            title = line:match('^"(.-)" by @')
            local sv2 = line:upper():match("%(PC%s*([NE][AU])%)%s*")
            if sv2 then server = (sv2 == "EU") and "EU Megaserver" or "NA Megaserver" end
        elseif line:match("^@[^%s]+ %- .-%(PC%s*[NE][AU]%)") then
            local sv2 = line:upper():match("%(PC%s*([NE][AU])%)")
            server = (sv2 == "EU") and "EU Megaserver" or "NA Megaserver"
        end
    end
    return listName, homes
end

local importWin, importEdit, importName, importTitle, importNameLabel, importHint
local function buildImportWindow()
    importWin = WINDOW_MANAGER:CreateTopLevelWindow("HTF_ImportWindow")
    importWin:SetDimensions(720, 560)
    importWin:SetAnchor(CENTER, GuiRoot, CENTER, 0, -40)
    importWin:SetHidden(true)
    importWin:SetMouseEnabled(true)
    importWin:SetMovable(true)
    importWin:SetClampedToScreen(true)
    importWin:SetDrawLayer(DL_OVERLAY)
    importWin:SetDrawTier(DT_HIGH)
    local bg = WINDOW_MANAGER:CreateControlFromVirtual("HTF_ImportWindowBG", importWin, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(importWin)
    importTitle = makeLabel("HTF_ImportTitle", importWin, "Import contest results", "ZoFontGameBold", 14, 10)
    importTitle:SetColor(GOLD:UnpackRGBA())
    importNameLabel = makeLabel("HTF_ImportNameLabel", importWin, "Contest name (e.g. \"DDA Monthly March 2027\"):", "ZoFontGameSmall", 14, 40)
    local nbg = WINDOW_MANAGER:CreateControlFromVirtual("HTF_ImportNameBG", importWin, "ZO_EditBackdrop")
    nbg:SetAnchor(TOPLEFT, importWin, TOPLEFT, 14, 60)
    nbg:SetDimensions(400, 28)
    importName = WINDOW_MANAGER:CreateControlFromVirtual("HTF_ImportName", nbg, "ZO_DefaultEditForBackdrop")
    importName:SetMaxInputChars(80)
    -- 1.2.0: Hosted by (contest mode only)
    HTF.importHostLabel = makeLabel("HTF_ImportHostLabel", importWin, "Hosted by (guilds, comma-separated, e.g. DDA, The Real Endgame):", "ZoFontGameSmall", 14, 94)
    HTF.importHostBG = WINDOW_MANAGER:CreateControlFromVirtual("HTF_ImportHostBG", importWin, "ZO_EditBackdrop")
    HTF.importHostBG:SetAnchor(TOPLEFT, importWin, TOPLEFT, 14, 114)
    HTF.importHostBG:SetDimensions(400, 28)
    HTF.importHost = WINDOW_MANAGER:CreateControlFromVirtual("HTF_ImportHost", HTF.importHostBG, "ZO_DefaultEditForBackdrop")
    HTF.importHost:SetMaxInputChars(80)
    HTF.importHostPick = makeButton("HTF_ImportHostPick", importWin, "Pick...", 90, function(self) HTF.ShowHostPicker(self) end)
    HTF.importHostPick:SetAnchor(LEFT, HTF.importHostBG, RIGHT, 10, 0)
    importHint = makeLabel("HTF_ImportHint", importWin,
        "Paste one results post below (Ctrl+V). Several threads? Import each with the same contest name - they add up.",
        "ZoFontGameSmall", 14, 150)
    local ebg = WINDOW_MANAGER:CreateControlFromVirtual("HTF_ImportEditBG", importWin, "ZO_EditBackdrop")
    ebg:SetAnchor(TOPLEFT, importWin, TOPLEFT, 14, 174)
    ebg:SetAnchor(BOTTOMRIGHT, importWin, BOTTOMRIGHT, -14, -50)
    importEdit = WINDOW_MANAGER:CreateControlFromVirtual("HTF_ImportEdit", ebg, "ZO_DefaultEditMultiLineForBackdrop")
    importEdit:SetMaxInputChars(30000)
    importEdit:SetHandler("OnEscape", function() hidePopup(importWin) end)
    local close = makeButton("HTF_ImportClose", importWin, "Cancel", 120, function() hidePopup(importWin) end)
    close:SetAnchor(BOTTOMRIGHT, importWin, BOTTOMRIGHT, -14, -10)
    local go = makeButton("HTF_ImportGo", importWin, "Import", 140, function() HTF.DoImport() end)
    go:SetAnchor(RIGHT, close, LEFT, -10, 0)
    registerPopup(importWin)
end

function HTF.SetHostBoxShown(on)
    for _, c in ipairs({ HTF.importHostLabel, HTF.importHostBG, HTF.importHostPick }) do if c then c:SetHidden(not on) end end
end
-- Pick...: your in-game guilds plus hosts you've typed before; picking adds it to the box
function HTF.ShowHostPicker(anchor)
    ClearMenu()
    local seen = {}
    local function add(name)
        if not name or name == "" or seen[name:lower()] then return end
        seen[name:lower()] = true
        AddMenuItem(name, function()
            local cur = zo_strtrim(HTF.importHost:GetText() or "")
            HTF.importHost:SetText(HTF.NormalizeHost(cur == "" and name or (cur .. ", " .. name)))
        end)
    end
    for _, h in ipairs(root.recentHosts or {}) do add(h) end
    if not roster.built then pcall(HomeTourFinder.RebuildRoster) end
    for gi = 1, 5 do add(roster.names and roster.names[gi]) end
    add("The Real Endgame")
    ShowMenu(anchor)
end

-- mode "contest" (default) or "list" (a shared folder list from Discord)
function HTF.ShowImport(mode)
    if not importWin then buildImportWindow() end
    importWin.mode = mode or "contest"
    if importWin.mode == "list" then
        importTitle:SetText("Import a shared list into My Collections")
        importNameLabel:SetText("Folder name (leave empty to use the list's own name):")
        importHint:SetText("Paste a list made with \"Copy folder list\" below (Ctrl+V). Long list in several posts? Import each into the same folder name - they add up.")
        importName:SetText("")
        HTF.SetHostBoxShown(false)
    else
        importTitle:SetText("Import contest results")
        importNameLabel:SetText("Contest name (e.g. \"DDA Monthly March 2027\"):")
        importHint:SetText("Paste one results post below (Ctrl+V). Several threads? Import each with the same contest name - they add up.")
        importName:SetText(HTF.lastImportName or "")
        HTF.SetHostBoxShown(true)
        HTF.importHost:SetText(HTF.HostFor(HTF.lastImportName) or "")
    end
    importEdit:SetText("")
    showPopup(importWin)
    zo_callLater(function() importName:TakeFocus() end, 50)
end

local function findChildFolder(parentId, name)
    for id, f in pairs(col.folders) do
        if f.parent == parentId and f.name:lower() == name:lower() then return id end
    end
    return nil
end

function HTF.DoImportList()
    local listName, homes = HTF.ParseShareList(importEdit:GetText() or "")
    local name = zo_strtrim(importName:GetText() or "")
    if name == "" then name = listName or "" end
    if name == "" then alert("Give the folder a name first (this paste has no list name line).") return end
    if #homes == 0 then
        alert("No homes found - a shared list has /script JumpToSpecificHouse(\"@name\", number) lines.")
        return
    end
    local topId = findChildFolder(0, name) or newFolder(name, 0)
    local added, updated, noHouse = 0, 0, 0
    for _, a in ipairs(homes) do
        local folderId = topId
        for _, sub in ipairs(a.path) do
            folderId = findChildFolder(folderId, sub) or newFolder(sub, folderId)
        end
        local c = safe(GetCollectibleIdForHouse, a.id)
        if not c or c == 0 then
            noHouse = noHouse + 1
        else
            local f = col.folders[folderId]
            local key = homeKey(a.w, a.o, c)
            local h = f.homes[key]
            if h then
                updated = updated + 1
            else
                h = { o = a.o, c = c, w = a.w, n = "", note = "", added = GetTimeStamp() }
                f.homes[key] = h
                added = added + 1
            end
            if a.t and a.t ~= "" then h.n = a.t end
            if a.hl and a.hl ~= "" then h.hl = a.hl end
            if a.photo and a.photo ~= "" then h.photo = a.photo end
        end
    end
    col.folders[topId].open = true
    hidePopup(importWin)
    HTF.RefreshCollections()
    msg(string.format("imported %d home(s) into \"%s\"%s%s (%d in total).", added, name,
        updated > 0 and string.format(", %d already there (details refreshed)", updated) or "",
        noHouse > 0 and string.format(", %d skipped (unknown house number)", noHouse) or "",
        folderHomeCount(topId)))
end

function HTF.DoImport()
    if importWin and importWin.mode == "list" then HTF.DoImportList() return end
    local name = zo_strtrim(importName:GetText() or "")
    if name == "" then alert("Give the contest a name first.") return end
    HTF.lastImportName = name
    local list = HTF.ParseResults(importEdit:GetText() or "")
    local missing = {}
    if #list == 0 then
        -- no /script lines: read it as a winner announcement, finding houses by build title
        list, missing = HTF.ParseAnnouncement(importEdit:GetText() or "")
    end
    if #list == 0 then
        alert("No winners found - paste a results post with /script JumpToSpecificHouse lines, or an announcement with @name \"Build title\" lines.")
        return
    end
    root.importedAwards = root.importedAwards or {}
    local key = string.lower(name)
    local contest = root.importedAwards[key]
    local added, skipped = 0, 0
    if contest then
        -- add to the contest (one thread at a time), skipping repeats
        -- same winner again: refresh their details (fixes e.g. a wrong server); new winners are added
        -- same entry = same build title + placing (so a re-import can fill in houses found since),
        -- or same owner + house + placing when there's no title
        local function entryKey(a)
            local nt = HTF.NormTitle(a.t)
            if nt ~= "" then return "t:" .. nt .. "|" .. tostring(a.m or a.r) end
            return normOwner(a.o) .. "|" .. tostring(a.id) .. "|" .. tostring(a.m or a.r)
        end
        local at = {}
        for i, a in ipairs(contest.list) do at[entryKey(a)] = i end
        for _, a in ipairs(list) do
            local k = entryKey(a)
            if at[k] then contest.list[at[k]] = a; skipped = skipped + 1
            else contest.list[#contest.list + 1] = a; at[k] = #contest.list; added = added + 1 end
        end
    else
        root.importedAwards[key] = { name = name, list = list, added = GetTimeStamp() }
        added = #list
    end
    if HTF.importHost then
        local h = zo_strtrim(HTF.importHost:GetText() or "")
        if h ~= "" or HTF.HostFor(name) then HTF.SetHost(name, h) end
    end
    root.awardOpen = root.awardOpen or {}
    root.awardOpen["c|" .. name] = true
    hidePopup(importWin)
    HTF.BuildAwardIndex()
    HTF.RefreshAwards(); HTF.RefreshSearch(); HTF.RefreshCollections()
    local total = #root.importedAwards[key].list
    msg(string.format("imported %d winners for \"%s\"%s (%d in total).", added, name,
        skipped > 0 and string.format(", %d updated", skipped) or "", total))
    if #missing > 0 then
        msg(string.format("couldn't find the house for %d: %s. They're listed without a house - Grow Catalog, then re-import the same post to fill them in (or right-click a home > Add award...).",
            #missing, table.concat(missing, ", ")))
    end
end

local function buildAwardPanel()
    awardPanel = makePanel("HTF_AwardPanel", "Contest Winners")
    local imp = makeButton("HTF_AwardImport", awardPanel, "Import Results", 160, function() HTF.ShowImport() end)
    imp:SetAnchor(TOPLEFT, awardPanel, TOPLEFT, 0, 42)
    makeHeaders(awardPanel, 80, "SERVER")
    awardList = makeList("HTF_AwardList", awardPanel, 102, 44, awardRowSetup)
    HTF.awardEmpty = makeLabel("HTF_AwardEmpty", awardPanel, "No contest results yet. Press Import Results to paste a results post.", "ZoFontGame", 0, 110)
    wideLabels[#wideLabels + 1] = HTF.awardEmpty
    local hint = makeLabel("HTF_AwardHint", awardPanel,
        "Click a contest or category to open it. Double-click a winner to visit. Right-click for Copy info, Add to collection, or Copy contest list.",
        "ZoFontGameSmall", 0, 0)
    hint:ClearAnchors()
    hint:SetAnchor(BOTTOMLEFT, awardPanel, BOTTOMLEFT, 0, -2)
    wideLabels[#wideLabels + 1] = hint
    awardPanel:SetHandler("OnEffectivelyShown", function() HTF.RefreshAwards() end)
end

------------------------------------------------------------------------
-- Group & Activity Finder menu entries (under HOME TOURS)
------------------------------------------------------------------------
-- Place the panels where Home Tours shows its own results: right of the category list,
-- top level with the UserID header, as wide as the screen allows (max 720).
local function anchorPanelsToMenu()
    local gm = GROUP_MENU_KEYBOARD
    local cats = gm and gm.categoriesControl
    local header = gm and gm.headerControl
    for _, p in ipairs({ searchPanel, collPanel, awardPanel }) do
        p:ClearAnchors()
        if cats then
            local left = (cats:GetRight() or 0) + 30
            local top = header and header:GetTop() or cats:GetTop() or 100
            local bottom = cats:GetBottom() or (GuiRoot:GetHeight() - 80)
            local width = GuiRoot:GetWidth() - left - 30
            if width > 720 then width = 720 end
            if width < 480 then width = 480 end
            p:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, left, top)
            p:SetDimensions(width, bottom - top)
        else
            p:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
        end
    end
    HTF.ApplyLayout(searchPanel:GetWidth() or 720)
end

function HTF.ApplyLayout(width)
    computeCols(width)
    layoutHeaders(searchPanel)
    layoutHeaders(collPanel)
    layoutHeaders(awardPanel)
    layoutAwardHeaders()
    for _, l in ipairs(wideLabels) do l:SetWidth(width - 10) end
    if searchPanel and not searchPanel:IsHidden() then HTF.RefreshSearch() end
    if collPanel and not collPanel:IsHidden() then HTF.RefreshCollections() end
    if awardPanel and not awardPanel:IsHidden() then HTF.RefreshAwards() end
end
HTF.AnchorPanels = anchorPanelsToMenu

local function insertMenuEntries()
    if HTF.menuReady then return true end
    local gm = GROUP_MENU_KEYBOARD
    if not gm or type(gm.nodeList) ~= "table" or not gm.navigationTree then return false end

    HTF.searchFragment = ZO_FadeSceneFragment:New(searchPanel)
    HTF.collFragment = ZO_FadeSceneFragment:New(collPanel)
    HTF.awardFragment = ZO_FadeSceneFragment:New(awardPanel)

    local names, parent = {}, nil
    for _, node in ipairs(gm.nodeList) do
        local nm = tostring(node.name or "")
        names[#names + 1] = nm
        if not parent and node.children and nm:lower():find("tour", 1, true) then parent = node end
    end
    root.diag = root.diag or {}
    root.diag.menu = { topLevel = names, foundHomeTours = parent ~= nil }

    local searchEntry = { name = "Name Search", categoryFragment = HTF.searchFragment }
    local collEntry = { name = "My Collections", categoryFragment = HTF.collFragment }
    local awardEntry = { name = "Contest Winners", categoryFragment = HTF.awardFragment }

    if parent then
        local maxP = 0
        for _, c in ipairs(parent.children) do
            if type(c.priority) == "number" and c.priority > maxP then maxP = c.priority end
        end
        searchEntry.priority = maxP + 1
        collEntry.priority = maxP + 2
        awardEntry.priority = maxP + 3
        table.insert(parent.children, searchEntry)
        table.insert(parent.children, collEntry)
        table.insert(parent.children, awardEntry)
        HTF.menuReady = true   -- entries exist from here on, even if the rebuild below hiccups
        -- Some addon categories (e.g. AutoInvite) have no priority, which crashes ZO's
        -- rebuild when it compares priorities. Give them one, and clear the stale lookup.
        local function fixPriorities(list, base)
            for i, node in ipairs(list) do
                if type(node.priority) ~= "number" then node.priority = base + i end
                if node.children then fixPriorities(node.children, base) end
            end
        end
        fixPriorities(gm.nodeList, 100000)
        gm.categoryFragmentToNodeLookup = {}
        gm.navigationTree:Reset()
        gm:AddCategoryTreeNodes(gm.nodeList)
        gm.navigationTree:Commit()
    else
        searchEntry.priority, collEntry.priority, awardEntry.priority = 1, 2, 3
        gm:AddCategory({
            name = "Houser's Compendium",
            priority = 100000,
            normalIcon = "EsoUI/Art/Collections/collections_tabIcon_housing_up.dds",
            pressedIcon = "EsoUI/Art/Collections/collections_tabIcon_housing_down.dds",
            mouseoverIcon = "EsoUI/Art/Collections/collections_tabIcon_housing_over.dds",
            children = { searchEntry, collEntry, awardEntry },
        })
    end
    HTF.menuReady = true
    return true
end

-- stand-alone fallback if the menu could not be extended
local function toggleStandalone(panel)
    for _, p in ipairs({ searchPanel, collPanel, awardPanel }) do
        if p ~= panel then p:SetHidden(true) end
    end
    panel.bg:SetHidden(false)
    panel:ClearAnchors()
    panel:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    panel:SetMovable(true)
    local show = panel:IsHidden()
    panel:SetHidden(not show)
    if show then SetGameCameraUIMode(true) end
end

local function open(which)
    local panel, fragment = searchPanel, HTF.searchFragment
    if which == "collections" then panel, fragment = collPanel, HTF.collFragment end
    if which == "awards" then panel, fragment = awardPanel, HTF.awardFragment end
    if HTF.menuReady and fragment and GROUP_MENU_KEYBOARD then
        GROUP_MENU_KEYBOARD:ShowCategory(fragment)
    else
        toggleStandalone(panel)
    end
end

------------------------------------------------------------------------
-- What's new: a short chat message once after an update (or a welcome on first install).
-- /htf new shows it again.
------------------------------------------------------------------------
HTF.WHATS_NEW = {
    "|cFFD24ANew:|r homes you skip no longer turn up in the game's Recommended and Browse lists. They come back by themselves once they grow (more items). /htf hideskipped switches back to dimming.",
    "Optional: |cFFFFFF/htf hidebelow 25|r hides homes with fewer than 25 items until they grow. /htf hidden shows what's being kept out.",
    "|cFFD24ANew:|r Houseborn trophies on the game's own Home Tours tiles, coloured by placing (gold 1st, silver 2nd, bronze 3rd, blue placed, purple special awards); other contests show their ribbon. Hover for the awards. /htf trophies turns them off.",
}

function HTF.ShowWhatsNew(fresh)
    if fresh then
        msg("thanks for installing! Open Group & Activity Finder > Home Tours > Name Search, or type /htf. " ..
            "Tip: Grow Catalog... > Deep Grow fills your catalog with tens of thousands of homes in a few minutes.")
        return
    end
    msg("updated to " .. VERSION .. "! What's new (type /htf new to see this again):")
    for _, line in ipairs(HTF.WHATS_NEW) do d("   " .. line) end
end

------------------------------------------------------------------------
-- startup
------------------------------------------------------------------------
-- rebuild the friends/guild lookup (a moment after roster changes, so bursts collapse into one)
local rosterPending = false
local function scheduleRoster()
    if rosterPending then return end
    rosterPending = true
    zo_callLater(function()
        rosterPending = false
        pcall(HTF.RebuildRoster)
        -- redraw the game's tiles if Home Tours is open
        pcall(function()
            local r = HOUSE_TOURS_SEARCH_RESULTS_KEYBOARD
            if r and r.gridList and not r.control:IsHidden() then r:RefreshGridList() end
        end)
        if searchPanel and not searchPanel:IsHidden() then HTF.RefreshSearch() end
        if collPanel and not collPanel:IsHidden() then HTF.RefreshCollections() end
    end, 2000)
end
HTF.ScheduleRoster = scheduleRoster

local function onPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Activated", EVENT_PLAYER_ACTIVATED)
    scheduleRoster()
    -- once per update: give chat a moment to be ready at login
    if HTF.versionChange then
        local fresh = HTF.versionChange == "fresh"
        HTF.versionChange = nil
        zo_callLater(function() HTF.ShowWhatsNew(fresh) end, 5000)
    end
    zo_callLater(function()
        local ok, err = pcall(insertMenuEntries)
        if not ok then
            root.diag = root.diag or {}
            root.diag.menuError = tostring(err)
            if not HTF.menuReady then
                msg("couldn't add the Home Tours menu entries - use /htf instead, and tell Claude.")
            end
        end
        pcall(anchorPanelsToMenu)
        if KEYBOARD_GROUP_MENU_SCENE and not HTF.sceneHooked then
            HTF.sceneHooked = true
            KEYBOARD_GROUP_MENU_SCENE:RegisterCallback("StateChange", function(_, newState)
                if newState == SCENE_SHOWING then
                    pcall(anchorPanelsToMenu)
                    pcall(HTF.RebuildRoster)     -- rosters can load late; also picks up chat colour changes
                    pcall(HTF.BuildEphemeraIndex)    -- 1.3.0: papers found since last time
                end
            end)
        end
    end, 1500)
end

local function onLoaded(_, addonName)
    if addonName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)

    HomeTourFinder_SV = HomeTourFinder_SV or {}
    root = HomeTourFinder_SV
    CURRENT_WORLD = GetWorldName() or "default"
    root.worlds = root.worlds or {}
    root.collections = root.collections or {}
    col = root.collections
    col.folders = col.folders or {}
    col.nextFolderId = col.nextFolderId or 1

    -- migrate the v1.0 layout (one table per server, folders inside it)
    local oldKeys = {}
    for k, v in pairs(root) do
        if type(v) == "table" and k ~= "worlds" and k ~= "collections" and k ~= "diag" and v.catalog then
            oldKeys[#oldKeys + 1] = k
        end
    end
    for _, w in ipairs(oldKeys) do
        local old = root[w]
        root.worlds[w] = root.worlds[w] or { catalog = old.catalog, favoriteKeys = old.favoriteKeys }
        local idMap = {}
        for oldId, f in pairs(old.folders or {}) do
            idMap[oldId] = col.nextFolderId
            col.nextFolderId = col.nextFolderId + 1
        end
        for oldId, f in pairs(old.folders or {}) do
            local homes = {}
            for _, h in pairs(f.homes or {}) do
                h.w = h.w or w
                homes[homeKey(h.w, h.o, h.c)] = h
            end
            col.folders[idMap[oldId]] = { name = f.name, open = f.open, homes = homes,
                parent = (f.parent and f.parent ~= 0 and idMap[f.parent]) or 0 }
        end
        root[w] = nil
    end

    root.worlds[CURRENT_WORLD] = root.worlds[CURRENT_WORLD] or {}
    sv = root.worlds[CURRENT_WORLD]
    sv.catalog = sv.catalog or {}

    HTF.awardsData = HTF.Awards or {}
    HTF.BuildAwardIndex()
    -- remember whether this is a first install or an update (for the What's new message)
    if root.version == nil and next(sv.catalog) == nil and next(col.folders) == nil then
        HTF.versionChange = "fresh"
    elseif root.version ~= VERSION then
        HTF.versionChange = "update"
    end
    root.version = VERSION
    root.diag = nil
    -- when this addon started collecting (earliest first-seen), for the NEW badge
    if not root.since then
        local earliest = GetTimeStamp()
        for _, wd in pairs(root.worlds) do
            for _, e in pairs(wd.catalog or {}) do
                if e.fs and e.fs < earliest then earliest = e.fs end
            end
        end
        root.since = earliest
    end
    HTF.sortNewest = root.sortNewest and true or false

    registerDialogs()
    buildSearchPanel()
    if HTF.sortBtn then HTF.sortBtn:SetText(HTF.sortNewest and "Sort: Newest" or "Sort: A-Z") end
    buildCollectionsPanel()
    buildAwardPanel()
    HTF.ApplyLayout(720)

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_HOUSE_TOURS_SEARCH_COMPLETE, onSearchComplete)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Activated", EVENT_PLAYER_ACTIVATED, onPlayerActivated)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Visit", EVENT_PLAYER_ACTIVATED, function() pcall(recordVisit) end)

    -- friends / guildmates markers
    pcall(hookTiles)
    pcall(HTF.HookBrowseFilter)
    pcall(HTF.InitHousingSweetroll)
    for i, ev in ipairs({ EVENT_FRIEND_ADDED, EVENT_FRIEND_REMOVED, EVENT_GUILD_MEMBER_ADDED, EVENT_GUILD_MEMBER_REMOVED,
                         EVENT_GUILD_SELF_JOINED_GUILD, EVENT_GUILD_SELF_LEFT_GUILD }) do
        if ev then EVENT_MANAGER:RegisterForEvent(NAME .. "Roster" .. i, ev, scheduleRoster) end
    end
end

local function slash(arg)
    arg = string.lower(zo_strtrim(arg or ""))
    if arg == "c" or arg == "col" or arg == "collections" then
        open("collections")
    elseif arg == "w" or arg == "winners" or arg == "awards" then
        open("awards")
    elseif arg == "import" then
        HTF.ShowImport()
    elseif arg == "add" then
        HTF.AddCurrentHouse(collPanel)
    elseif arg == "check" then
        HTF.CheckCollections()
    elseif arg == "grow" then
        HTF.GrowCatalog()
    elseif arg == "deep" or arg == "grow deep" or arg == "deepgrow" then
        HTF.DeepGrow()
    elseif arg == "scan friends" or arg == "friends" then
        HTF.ScanFriends()
    elseif arg:match("^scan guild%s*[1-5]$") then
        HTF.ScanGuild(tonumber(arg:match("([1-5])$")))
    elseif arg:match("^scan") then
        msg("use /htf scan friends, or /htf scan guild 1 (to 5).")
    elseif arg == "new" or arg == "news" or arg == "whatsnew" then
        HTF.ShowWhatsNew(false)
    elseif arg == "stop" then
        HTF.StopScan()
    elseif arg:match("^pace") then
        local p = arg:match("^pace%s+(%a+)")
        if p == "gentle" or p == "normal" then HTF.SetPace(p)
        else msg(string.format("scan pace is %s. Use /htf pace gentle or /htf pace normal.", HTF.Gentle() and "gentle" or "normal")) end
    elseif arg:match("^clean") then
        local months = tonumber(arg:match("(%d+)")) or 6
        HTF.ShowCleanupChoice(months)
    elseif arg == "skip" or arg == "unskip" then
        local home = currentHouse()
        if not home then
            alert("Go inside someone's home first - /htf " .. arg .. " works on the house you're in.")
        elseif arg == "skip" then
            HTF.SkipHome(CURRENT_WORLD, home.o, home.c, home.n)
        else
            HTF.UnskipHome(CURRENT_WORLD, home.o, home.c)
        end
    elseif arg == "skipped" or arg == "skiplist" then
        local n = HTF.SkippedCount(CURRENT_WORLD)
        msg(string.format("%d home%s on your private skip list. Showing them in Name Search - right-click one to unskip.", n, n == 1 and "" or "s"))
        open("search")
        if searchEdit then searchEdit:SetText("!skipped"); HTF.RefreshSearch() end
    elseif arg == "photos" then
        open("collections"); HTF.TogglePhotosOnly()
    elseif arg == "photoicons" then
        for i, tex in ipairs(HTF.PHOTO_ICONS) do
            msg(string.format("photo icon %d: |t32:32:%s|t%s", i, tex, (root.photoIcon or 1) == i and "  <- current" or ""))
        end
        msg(string.format("pick one with /htf photoicon 1 to %d.", #HTF.PHOTO_ICONS))
    elseif arg:match("^photoicon%s*%d$") then
        local i = tonumber(arg:match("(%d)$"))
        if HTF.PHOTO_ICONS[i] then root.photoIcon = i; msg("photo icon set to " .. i .. "."); HTF.RefreshCollections()
        else msg(string.format("there are %d photo icons - /htf photoicons shows them.", #HTF.PHOTO_ICONS)) end
    elseif arg == "trophies" or arg == "trophy" then
        root.trophyOff = not root.trophyOff or nil
        msg(root.trophyOff and "contest trophies on Home Tours tiles are off." or "contest trophies on Home Tours tiles are on.")
        HTF.RefreshGameBrowse()
    elseif arg == "trophyicons" then
        for i, tex in ipairs(HTF.TROPHY_ICONS) do
            msg(string.format("trophy %d: |cFFD24A|t32:32:%s:inheritcolor|t|r%s", i, tex, (root.trophyIcon or 1) == i and "  <- current" or ""))
        end
        msg(string.format("pick one with /htf trophyicon 1 to %d (a blank one means that picture isn't in the game).", #HTF.TROPHY_ICONS))
    elseif arg:match("^trophyicon%s*%d$") then
        local i = tonumber(arg:match("(%d)$"))
        if HTF.TROPHY_ICONS[i] then root.trophyIcon = i; msg("trophy icon set to " .. i .. "."); HTF.RefreshGameBrowse()
        else msg(string.format("there are %d trophy icons - /htf trophyicons shows them.", #HTF.TROPHY_ICONS)) end
    elseif arg == "hideskipped" then
        root.hideSkipped = (root.hideSkipped == false) and true or false
        if root.hideSkipped then msg("skipped homes are hidden from Recommended and Browse until they grow.")
        else msg("skipped homes show in Recommended and Browse again, dimmed.") end
        HTF.RefreshGameBrowse()
    elseif arg == "hidden" then
        msg(string.format("%d home(s) hidden from the last list you opened. Skipped homes: %s. Tiny homes: %s.",
            HTF.hiddenCount or 0, root.hideSkipped == false and "shown, dimmed" or "hidden until they grow",
            root.hideBelow and ("under " .. root.hideBelow .. " items hidden") or "shown"))
    elseif arg:match("^hidebelow") then
        local n = tonumber(arg:match("(%d+)"))
        if not n or n <= 0 then
            root.hideBelow = nil
            msg("tiny homes show in Recommended and Browse again. (/htf hidebelow 25 hides homes with fewer than 25 items)")
        else
            root.hideBelow = math.min(n, 700)
            msg(string.format("homes with fewer than %d items are hidden from Recommended and Browse. They come back once they pass it. /htf hidebelow off to stop.", root.hideBelow))
        end
        HTF.RefreshGameBrowse()
    elseif arg == "skipicons" then
        for i, tex in ipairs(HTF.SKIP_ICONS) do
            msg(string.format("skip icon %d: |c%s|t32:32:%s:inheritcolor|t|r%s", i, HTF.SKIP_HEX, tex, (root.skipIcon or 1) == i and "  <- current" or ""))
        end
        msg(string.format("pick one with /htf skipicon 1 to %d (a blank one means that picture isn't in the game).", #HTF.SKIP_ICONS))
    elseif arg:match("^skipicon%s*%d$") then
        local i = tonumber(arg:match("(%d)$"))
        if HTF.SKIP_ICONS[i] then
            root.skipIcon = i
            msg("skip icon set to " .. i .. ".")
            HTF.RefreshAfterSkip()
        else
            msg(string.format("there are %d skip icons - /htf skipicons shows them.", #HTF.SKIP_ICONS))
        end
    elseif arg == "ephemera" or arg == "papers" then
        if not (type(HousersEphemera) == "table" and type(HousersEphemera.sv) == "table") then
            msg("Houser's Ephemera isn't installed or turned on - its parchment marks need it.")
        else
            root.ephOff = not root.ephOff or nil
            msg(root.ephOff and "Ephemera parchment marks are off." or "Ephemera parchment marks are on.")
            HTF.RefreshEphemeraMarks()
        end
    elseif arg == "markers" then
        root.markersOff = not root.markersOff
        msg(root.markersOff and "friend/guild markers are off." or "friend/guild markers are on.")
        scheduleRoster()
    elseif arg == "icons" then
        pcall(refreshRosterColors)
        for i, tex in ipairs(MARKER_ICONS) do
            local parts = {}
            for gi = 1, 5 do
                local hex = (roster.colors[gi] and roster.colors[gi].hex) or (guildChatColor(gi))
                parts[#parts + 1] = string.format("|c%s|t28:28:%s:inheritcolor|t%d|r", hex, tex, gi)
            end
            parts[#parts + 1] = string.format("  |t28:28:%s|t friend", FRIEND_ICON)
            msg(string.format("icon %d: %s%s", i, table.concat(parts, " "), (root.markerIcon or 1) == i and "  <- current" or ""))
        end
        msg("pick one with /htf icon 1, 2 or 3.")
    elseif arg:match("^icon%s*[1-3]$") then
        root.markerIcon = tonumber(arg:match("([1-3])$"))
        msg("marker icon set to " .. root.markerIcon .. ".")
        scheduleRoster()
    elseif arg:match("^thank") or arg:match("^tip") or arg:match("^sweetroll") then
        local home = currentHouse()
        if not home then
            alert("Go inside someone's home first - /htf sweetroll sends one to the builder of the house you're in.")
        else
            local amount = tonumber((arg:gsub(",", "")):match("(%d+)")) or 0
            HTF.SendThanks(home.o, home.c, home.n, CURRENT_WORLD, amount)
        end
    elseif arg == "copy" then
        local home = currentHouse()
        if home then
            HTF.ShowCopy(home.o, home.c, home.n, CURRENT_WORLD)
        else
            alert("Go inside a home first - /htf copy copies the house you're standing in.")
        end
    else
        open("search")
    end
end

SLASH_COMMANDS["/htf"] = slash
SLASH_COMMANDS["/compendium"] = slash

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, onLoaded)
