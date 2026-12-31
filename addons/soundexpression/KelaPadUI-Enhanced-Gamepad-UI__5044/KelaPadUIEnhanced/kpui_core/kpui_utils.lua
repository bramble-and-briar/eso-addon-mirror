local KelaPadUI = KelaPadUI

-- Text styling helpers.  KelaPadUI.Const.TextStyles is the single source of truth for
-- how KelaPadUI text looks, so modules pick a style rather than hardcoding a
-- font or a colour.
function KelaPadUI.ApplyTextStyle(label, style)
	if not label or not style then
		return
	end
	if style.font then
		label:SetFont(style.font)
	end
	if style.color then
		label:SetColor(style.color:UnpackRGBA())
	end
end

-- A text given as a string, a string id or a function that returns the text.
function KelaPadUI.ResolveText(value, ...)
	if type(value) == "function" then
		return value(...)
	elseif type(value) == "number" then
		return GetString(value)
	end
	return value or ""
end

-- Writes to LibDebugLogger when it is installed. `level` is "Debug", "Info", "Warn" or "Error"; the
-- message takes string.format arguments.
function KelaPadUI.LogMessage(level, message, ...)
	local logger = KelaPadUI.log
	if logger then
		logger[level](logger, message, ...)
	end
end

-- The controls of a full-screen gamepad screen: a top-level window and the parametric list in it.
function KelaPadUI.CreateScreenControls(name)
	local root = CreateTopLevelWindow(name .. "Root")
	root:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 0, 0)
	root:SetAnchor(BOTTOMRIGHT, GuiRoot, BOTTOMRIGHT, 0, 0)
	return root, CreateControlFromVirtual(name, root, "ZO_Gamepad_ParametricList_Screen")
end

-- The fragments every full-screen gamepad screen shares, after the screen's own.
function KelaPadUI.AddScreenFragments(scene, ...)
	-- select, not ipairs: a nil argument must not hide the ones after it.
	for index = 1, select("#", ...) do
		scene:AddFragment((select(index, ...)))
	end
	scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
	scene:AddFragmentGroup(FRAGMENT_GROUP.FRAME_TARGET_GAMEPAD_RIGHT)
	scene:AddFragment(GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT)
	scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
	scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
end

-- Used by the item tooltip's style line (kpui_info_tooltip.lua).
function KelaPadUI.GetStyleHeaderLine(styleIndex)
	local style = zo_strformat("<<1>>", GetItemStyleName(styleIndex))
	local color
		if styleIndex >= ITEMSTYLE_RACIAL_BRETON and styleIndex <= ITEMSTYLE_RACIAL_KHAJIIT then
			color = GetItemQualityColor(ITEM_QUALITY_ARCANE)
		elseif styleIndex == ITEMSTYLE_RACIAL_IMPERIAL
			or styleIndex == ITEMSTYLE_AREA_DWEMER
			or styleIndex == ITEMSTYLE_AREA_XIVKYN
			or styleIndex == ITEMSTYLE_GLASS then
			color = GetItemQualityColor(ITEM_QUALITY_LEGENDARY)
		else
			color = GetItemQualityColor(ITEM_QUALITY_ARTIFACT)
		end 

	return color, style
end

-- Data that belongs to one megaserver (NA, EU, PTS) is kept under KelaPadUIEnhanced_SV.servers[world],
-- not at the top of the account-wide saved variables, which every server shares: trade history and
-- guilds, companion progress and the daily reset time all differ between servers. Character ids are
-- unique across the account, so data keyed by character id does not need this.
function KelaPadUI.GetServerSaved()
	local servers = KelaPadUIEnhanced_SV.servers
	if type(servers) ~= "table" then
		servers = {}
		KelaPadUIEnhanced_SV.servers = servers
	end
	local world = GetWorldName()
	if type(world) ~= "string" or world == "" then
		world = "unknown"
	end
	local server = servers[world]
	if type(server) ~= "table" then
		server = {}
		servers[world] = server
	end
	return server
end

-- One table of the current server's data. legacyKey is where the data was kept before it was
-- per server: the table found there moves to the server the player is on the first time it is
-- asked for (the data was recorded on the server the player used, and the first load after this
-- change is on one), and the old key is cleared.
function KelaPadUI.GetServerSavedTable(key, legacyKey)
	local server = KelaPadUI.GetServerSaved()
	local value = server[key]
	if type(value) ~= "table" then
		local legacy = legacyKey and KelaPadUIEnhanced_SV[legacyKey]
		if type(legacy) == "table" then
			value = legacy
			KelaPadUIEnhanced_SV[legacyKey] = nil
		else
			value = {}
		end
		server[key] = value
	end
	return value
end

-- sorting helper for pairs
function KelaPadUI.SortedPairs(t, order)
    -- collect the keys
    local keys = {}
    for k in pairs(t) do keys[#keys+1] = k end

    -- if order function given, sort by it by passing the table and keys a, b,
    -- otherwise just sort the keys 
    if order then
        table.sort(keys, function(a,b) return order(t, a, b) end)
    else
        table.sort(keys)
    end

    -- return the iterator function
    local i = 0
    return function()
        i = i + 1
        if keys[i] then
            return keys[i], t[keys[i]]
        end
    end
end

-- Comparison key for an item link: the link type, item id, subtype and level
-- (the full field list for master writs, whose fields name the writ). The
-- link text and style (|H0: vs |H1:) are ignored, so the same item linked in
-- chat and in a store compares equal. Keys are cached because the trading
-- code compares one link against every saved sale and listing.
local linkKeyCache = {}
local linkKeyCacheSize = 0
local LINK_KEY_CACHE_LIMIT = 4000

local function KelaGetLinkKey(link)
	local key = linkKeyCache[link]
	if key then
		return key
	end
	local maxIndex = GetItemLinkItemType(link) == ITEMTYPE_MASTER_WRIT and 24 or 6
	local params = { ZO_LinkHandler_ParseLink(link) }
	key = table.concat(params, ":", 3, math.min(maxIndex, #params))
	if linkKeyCacheSize >= LINK_KEY_CACHE_LIMIT then
		linkKeyCache = {}
		linkKeyCacheSize = 0
	end
	linkKeyCache[link] = key
	linkKeyCacheSize = linkKeyCacheSize + 1
	return key
end

function KelaPadUI.CompareLink(l1, l2)
	if not l1 or not l2 then
		return false
	end
	return l1 == l2 or KelaGetLinkKey(l1) == KelaGetLinkKey(l2)
end

function KelaPadUI.LocalizedFormatNumber(number, decimal)
	if number == math.huge then
		return "∞"
	end
	if number then 
		if type(number) ~= "number" then return number end --number = tonumber(number) end
		local mult = 10 ^ (decimal or 0)
		local sep = GetString(KELA_THOUSANDS_SEPARATOR)
		local newNum = math.floor(number * mult + 0.5) / mult
		local i, j, minus, int, fraction = tostring(newNum):find('([-]?)(%d+)([.]?%d*)')
		if not decimal or decimal < 1 then
		    fraction = ""
		end
		-- Insert the separator before each group of three digits from the right,
		-- never before the first digit. "%" is escaped for the replacement string.
		local head = #int % 3
		if head == 0 then head = 3 end
		int = int:sub(1, head) .. int:sub(head + 1):gsub("(%d%d%d)", sep:gsub("%%", "%%%%") .. "%1")
		return minus .. int .. fraction
	end
	return "0"
end


-- Base-game alliance zones (zone IDs match LibSets_Data_Zones.lua).
local KELA_ZONE_ALLIANCE =
{
	[41] = ALLIANCE_EBONHEART_PACT, [57] = ALLIANCE_EBONHEART_PACT, [101] = ALLIANCE_EBONHEART_PACT, [103] = ALLIANCE_EBONHEART_PACT, [117] = ALLIANCE_EBONHEART_PACT,
	[3] = ALLIANCE_DAGGERFALL_COVENANT, [19] = ALLIANCE_DAGGERFALL_COVENANT, [20] = ALLIANCE_DAGGERFALL_COVENANT, [92] = ALLIANCE_DAGGERFALL_COVENANT, [104] = ALLIANCE_DAGGERFALL_COVENANT,
	[58] = ALLIANCE_ALDMERI_DOMINION, [108] = ALLIANCE_ALDMERI_DOMINION, [381] = ALLIANCE_ALDMERI_DOMINION, [382] = ALLIANCE_ALDMERI_DOMINION, [383] = ALLIANCE_ALDMERI_DOMINION,
}

function KelaPadUI.GetAlliance(zoneId)
	return KELA_ZONE_ALLIANCE[zoneId] or ALLIANCE_NONE
end
