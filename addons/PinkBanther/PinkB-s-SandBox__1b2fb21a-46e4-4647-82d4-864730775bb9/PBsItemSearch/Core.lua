-- PB's Item Search
-- Author: PinkBanther
--
-- Finds where an item is among all of the account's characters: their inventories and equipment, the bank, the
-- craft bag and the storage in the houses.
--
-- ---------------------------------------------------------------------------------------
-- HOW IT KNOWS (all public game functions; see Store.lua)
-- ---------------------------------------------------------------------------------------
--
-- The game only lets an add-on read the bags of the character that is logged in. So every character is recorded
-- when it logs in (and again whenever its bags change), into the account-wide saved variables, and a search reads
-- those records. A character that has never logged in with this add-on on is not known.
--
--   inventory, equipment  BAG_BACKPACK, BAG_WORN                  the character logged in (always readable)
--   bank                  BAG_BANK + BAG_SUBSCRIBER_BANK          shared by the account; the client keeps it loaded
--                                                                 everywhere (its tooltips count it anywhere)
--   craft bag             BAG_VIRTUAL (GetNextVirtualBagSlotId)   shared; needs ESO Plus (HasCraftBagAccess)
--   house storage         BAG_HOUSE_BANK_ONE..TEN                 shared; read in an owned house, or while one is open
--   furnishing vault      BAG_FURNITURE_VAULT                     the same
--
-- Records are kept per server (GetWorldName): the NA and EU megaservers have different characters and banks.
--
-- ---------------------------------------------------------------------------------------
-- WHAT IS NOT KNOWN YET (nothing here has been run on a console)
-- ---------------------------------------------------------------------------------------
--
-- * Whether the bank and the craft bag are filled away from a banker on a PS5, the way they are on a PC.
-- * Whether the storage coffers are readable in an owned house without opening them.
-- * How Japanese typed in the console's text box arrives (what the search folds is listed at A.Fold).
-- /pbis status prints, for each place, the size the game reports and how many slots were read.
-- ---------------------------------------------------------------------------------------

PBS_ITEMSEARCH = {
	name = "PBsItemSearch",
	baseTitle = "PB’s Item Search",
	chatName = "PB’s Item Search",
	author = "PinkBanther",
	version = "0.1.0",
	slash = "/pbis",
	longSlash = "/pbitemsearch",
	savedVar = "PBsItemSearch_Data",
	-- Bags change in bursts (looting, a deposit, a craft): they are read again this long after the last change.
	SETTLE_MS = 1500,
	-- After a loading screen the client fills its bags; the first reading waits this long.
	ACTIVATED_MS = 2000,
	MAX_QUERY_CHARS = 60,
	CHAT_ITEMS = 10, -- items a search prints to the chat
	CHAT_PLACES = 6, -- places listed on one chat line
	defaults = {
		query = "",
	},
}
local A = PBS_ITEMSEARCH

-- The version comes from the manifest, the same way PB's other add-ons read it.
do
	local manager = GetAddOnManager and GetAddOnManager()
	if manager then
		for index = 1, manager:GetNumAddOns() do
			local name, title = manager:GetAddOnInfo(index)
			if name == A.name and title then
				local plain = title:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[ \t\r\n]+$", "")
				A.version = plain:match("(%d+[%d%.]*)$") or A.version
				break
			end
		end
	end
end
A.title = A.baseTitle .. " " .. A.version

A.errors = 0
A.lastError = nil

-- A handler that cannot raise: an error in an event handler would reach the game as an error screen.
function A.Guard(fn)
	return function(...)
		local ok, err = pcall(fn, ...)
		if not ok then
			A.errors = A.errors + 1
			A.lastError = tostring(err)
		end
	end
end

-- A game function's answer, or nil when the client does not have it or it raises.
function A.Call(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end
	local ok, a, b, c, d, e, f, g, h = pcall(fn, ...)
	if ok then
		return a, b, c, d, e, f, g, h
	end
	return nil
end

function A.Number(fn, ...)
	local value = tonumber((A.Call(fn, ...)))
	return value
end

-- ---------------------------------------------------------------------------------------
-- Text. Nothing here uses a Lua character class (%s %a %w ...) or lower()/upper(): those ask the C library, which
-- answers by its locale and may cut a Japanese character in half. Text is read byte by byte, as UTF-8.
-- ---------------------------------------------------------------------------------------

function A.LowerAscii(text)
	return (tostring(text or ""):gsub("[A-Z]", function(c)
		return string.char(c:byte() + 32)
	end))
end

-- The size of the UTF-8 character at i and its code point, or nil for a byte that does not start a valid one
-- (overlong forms, surrogates and anything above U+10FFFF are not valid).
function A.CharAt(text, i)
	local b1 = text:byte(i)
	if not b1 then
		return nil
	end
	if b1 < 0x80 then
		return 1, b1
	end
	local size, cp, min
	if b1 >= 0xC2 and b1 <= 0xDF then
		size, cp, min = 2, b1 - 0xC0, 0x80
	elseif b1 >= 0xE0 and b1 <= 0xEF then
		size, cp, min = 3, b1 - 0xE0, 0x800
	elseif b1 >= 0xF0 and b1 <= 0xF4 then
		size, cp, min = 4, b1 - 0xF0, 0x10000
	else
		return nil
	end
	for k = 1, size - 1 do
		local b = text:byte(i + k)
		if not b or b < 0x80 or b > 0xBF then
			return nil
		end
		cp = cp * 64 + (b - 0x80)
	end
	if cp < min or cp > 0x10FFFF or (cp >= 0xD800 and cp <= 0xDFFF) then
		return nil
	end
	return size, cp
end

function A.Encode(cp)
	if cp < 0x80 then
		return string.char(cp)
	elseif cp < 0x800 then
		return string.char(0xC0 + math.floor(cp / 64), 0x80 + cp % 64)
	elseif cp < 0x10000 then
		return string.char(0xE0 + math.floor(cp / 4096), 0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
	end
	return string.char(0xF0 + math.floor(cp / 262144), 0x80 + math.floor(cp / 4096) % 64, 0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
end

-- Characters a search does not look at: blanks (ASCII, no-break, ideographic) and the middle dots katakana names
-- are joined with ("・", half-width "･"). Control characters go too.
local function Skipped(cp)
	return cp <= 32 or cp == 127 or (cp >= 0x80 and cp <= 0x9F) or cp == 0xA0 or cp == 0x3000 or cp == 0x30FB or cp == 0xFF65
		or cp == 0x2028 or cp == 0x2029
end

-- The form a name and a search word are compared in, so that what a player types on a console keyboard finds the
-- name the game shows:
--   A-Z                -> a-z
--   full-width ！..～   -> the ASCII character (Ａ -> a, ３ -> 3)
--   katakana ァ..ヶ     -> hiragana ぁ..ゖ (a name in katakana is found by the same word typed in hiragana)
--   blanks, middle dots and control characters are dropped ("Daedra Heart" is found by "daedraheart")
-- A byte that does not start a valid character is kept as it is.
function A.Fold(text)
	text = tostring(text or "")
	local out, i, n = {}, 1, #text
	while i <= n do
		local size, cp = A.CharAt(text, i)
		if not size then
			out[#out + 1] = text:sub(i, i)
			i = i + 1
		else
			if cp >= 0xFF01 and cp <= 0xFF5E then
				cp = cp - 0xFEE0
			end
			if cp >= 65 and cp <= 90 then
				cp = cp + 32
			elseif cp >= 0x30A1 and cp <= 0x30F6 then
				cp = cp - 0x60
			end
			if not Skipped(cp) then
				out[#out + 1] = A.Encode(cp)
			end
			i = i + size
		end
	end
	return table.concat(out)
end

-- What was typed, made safe to keep and to show: whole characters only, control characters as blanks, blanks at
-- both ends trimmed, at most `limit` characters (counted as characters, not bytes).
function A.CleanText(text, limit)
	text = tostring(text or "")
	limit = limit or A.MAX_QUERY_CHARS
	local out, i, n, count = {}, 1, #text, 0
	while i <= n and count < limit do
		local size, cp = A.CharAt(text, i)
		if not size then
			i = i + 1
		else
			if cp < 32 or cp == 127 or (cp >= 0x80 and cp <= 0x9F) or cp == 0x2028 or cp == 0x2029 then
				out[#out + 1] = " "
			else
				out[#out + 1] = text:sub(i, i + size - 1)
			end
			count = count + 1
			i = i + size
		end
	end
	-- trim: ASCII blank, no-break space, ideographic space
	local first, last = 1, #out
	local function blank(piece)
		return piece == " " or piece == "\194\160" or piece == "\227\128\128"
	end
	while first <= last and blank(out[first]) do
		first = first + 1
	end
	while last >= first and blank(out[last]) do
		last = last - 1
	end
	return table.concat(out, "", first, last)
end

-- The words of a search: split at blanks (ASCII and the ideographic space a Japanese keyboard types), each folded.
-- Empty words are dropped.
function A.QueryWords(query)
	query = tostring(query or "")
	local words, i, n, from = {}, 1, #query, nil
	local function finish(to)
		if from then
			local word = A.Fold(query:sub(from, to))
			if word ~= "" then
				words[#words + 1] = word
			end
			from = nil
		end
	end
	while i <= n do
		local size, cp = A.CharAt(query, i)
		size = size or 1
		if cp and (cp == 32 or (cp >= 9 and cp <= 13) or cp == 0x3000 or cp == 0xA0) then
			finish(i - 1)
		elseif not from then
			from = i
		end
		i = i + size
	end
	finish(n)
	return words
end

-- Commands are cut at ASCII blanks only.
function A.SplitWords(input)
	input = tostring(input or "")
	local words, from = {}, nil
	for i = 1, #input + 1 do
		local b = input:byte(i)
		if b == nil or b == 32 or (b >= 9 and b <= 13) then
			if from then
				words[#words + 1] = input:sub(from, i - 1)
				from = nil
			end
		elseif not from then
			from = i
		end
	end
	return words
end

-- A name the game gives with its grammar markers ("Daedra Heart^n", "Mara^F") as it is shown.
function A.ShowName(raw, formatId)
	raw = tostring(raw or "")
	if raw == "" then
		return raw
	end
	if type(zo_strformat) == "function" then
		local format = formatId and A.Call(GetString, formatId)
		if type(format) ~= "string" or format == "" then
			format = "<<1>>"
		end
		local ok, text = pcall(zo_strformat, format, raw)
		if ok and type(text) == "string" and text ~= "" then
			return text
		end
	end
	local caret = raw:find("^", 1, true)
	return caret and raw:sub(1, caret - 1) or raw
end

-- How long ago a timestamp was, in words.
function A:Ago(stamp)
	local S = PBS_ITEMSEARCH_STRINGS
	stamp = tonumber(stamp)
	if not stamp or stamp <= 0 then
		return S.agoNever
	end
	local now = A.Number(GetTimeStamp) or stamp
	local seconds = math.max(0, now - stamp)
	if seconds < 60 then
		return S.agoNow
	elseif seconds < 3600 then
		return string.format(S.agoMinutes, math.floor(seconds / 60))
	elseif seconds < 86400 then
		return string.format(S.agoHours, math.floor(seconds / 3600))
	end
	return string.format(S.agoDays, math.floor(seconds / 86400))
end

PBS_ITEMSEARCH_MARK("Core")
