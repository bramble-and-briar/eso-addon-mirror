-- Keep identities opaque before vocabulary lookup, typo correction and kana
-- conversion. Only the current session is used, never the saved dictionary.
local T = PBsTranslateX
local P = { revision = 0 }
T.PlayerNames = P
local recent, nextSlot, known, group = {}, 1, {}, {}
-- Only try to extend a word if some known name actually starts with it.
local starts = {}
local function index(name, delta)
	local first = name:match("^(%S+) ")
	if first then
		local count = (starts[first] or 0) + delta
		starts[first] = count > 0 and count or nil
	end
end
local function clean(value)
	if type(value) ~= "string" or #value > 128 then return end
	value = T.Trim(value:gsub("%^%a+$", ""):gsub("^@", ""))
	if #value >= 2 and not value:find("[|%c%[%]@#]") and T.IsValidUTF8(value) then return value end
end

function P.Remember(value)
	local name = clean(value)
	if not name or known[name] or group[name] then return end
	local old = recent[nextSlot]
	if old then known[old] = nil; index(old, -1) end
	index(name, 1)
	recent[nextSlot], known[name] = name, true
	nextSlot = nextSlot % 256 + 1
	P.revision = P.revision + 1
end

-- The game can temporarily withhold unit information, particularly while
-- switching scenes. Avoid fetching the group for every label on every scan.
local function get(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, value = pcall(fn, ...)
	if ok then return value end
	return nil
end

function P.Refresh()
	local members = {}
	local function add(value)
		local name = clean(value)
		if name then members[name] = true end
	end
	local function unit(tag)
		if not tag then return end
		add(get(GetUnitName, tag))
		add(get(GetUnitDisplayName, tag))
	end
	add(get(GetDisplayName))
	unit("player")
	for i = 1, math.min(tonumber(get(GetGroupSize)) or 0, 24) do
		unit(get(GetGroupUnitTagByIndex, i))
	end
	local changed = false
	for name in pairs(group) do
		if not members[name] then changed=true; index(name, -1) end
	end
	for name in pairs(members) do
		if not group[name] then changed=true; index(name, 1) end
	end
	group = members
	if changed then P.revision = P.revision + 1 end
end

function P.ObserveTarget()
	if get(IsUnitPlayer, "reticleover") then
		P.Remember(get(GetUnitName, "reticleover"))
		P.Remember(get(GetUnitDisplayName, "reticleover"))
	end
end

-- Match whole names only, preserving capitalization. A player named "Rose"
-- must not mask "rose" or "Rosemary". Try the longest matching identity.
local token = "[A-Za-z0-9_.'%-\128-\223]+"

local function nameAt(s, pos, first)
	if not starts[first] then
		local name = first:gsub("[.]+$", "")
		if known[name] or group[name] then return name end
		return
	end
	local best, candidate = nil, first
	while #candidate <= 128 do
		local name = candidate:gsub("[.]+$", "")
		if known[name] or group[name] then best = name end
		local more = s:match("^ " .. token, pos + #candidate)
		if not more or #name < #candidate then break end
		candidate = candidate .. more
	end
	return best
end

local movement = {tic=true,tics=true,inc=true,def=true,fight=true,meet=true,omw=true,
	port=true,going=true,headed=true,push=true,stack=true,group=true,meetup=true}
local function atPlace(s, pos, id)
	if id:find("[^a-z]") or known[id] or group[id] then return false end
	local last = s:sub(math.max(1,pos-16),pos-1):match("([a-zA-Z]+)%s+$")
	return last and movement[T.Lower(last)]
end

local function consoleID(word)
	-- Distinctive unlinked console handles. Leave ordinary hyphenated
	-- words, item quantities and short game abbreviations to the parser.
	return word:find("[A-Za-z]") and (word:find("_")
		or word:find("^[A-Za-z][A-Za-z]+%-%d+$")
		or word:find("^[A-Za-z]+%-[A-Za-z]+%d+$") or word:find("^[A-Z][a-z]+[A-Z][A-Za-z]+%d+$"))
end

local fields = {"playername","charactername","displayname","accountname","username","unitname",
	"gamertag","onlineid","playerid","accountid","userid","psnid","platformid","xboxliveid","esoid"}
function P.IsField(name)
	local key = T.Lower(name):gsub("[^a-z]", "")
	for _, field in ipairs(fields) do
		if key:find(field,1,true) then return true end
	end
	return false
end

function P.IsName(name)
	return known[name] or group[name] or name:find("^@") or consoleID(name) or name:find("^[A-Z][A-Z]+%-[A-Z][A-Z]+$")
end

-- For unlinked console chat, only infer a multi-word name in an
-- address position. Title case by itself is common in item and quest text.
local address = {heal=true,rez=true,res=true,invite=true,inv=true,whisper=true,pm=true,revive=true}
local greetings = {hello=true,hi=true,hey=true,thanks=true,ty=true,gj=true}
local function addressed(s,pos)
	local word = s:sub(math.max(1,pos-15),pos-1):match("([A-Za-z]+)%s+$")
	return word and T.Lower(word)
end
local function addressedName(s, pos, mention)
	local action = addressed(s,pos)
	-- An uppercase hyphenated word can also be a modifier ("NO-HIT RUN").
	local caps = s:match("^([A-Z][A-Z]+%-[A-Z][A-Z]+)%f[^A-Za-z0-9_%-]",pos)
	if caps and pos == 1 and #caps == #s then return caps end
	local name = caps or s:match("^([A-Z][a-z]+[ %-][A-Z][a-z]+)%f[^A-Za-z0-9_%-]",pos)
	if not name then return end
	local last = pos+#name
	if (mention or address[action] or greetings[action]) and
		(last>#s or s:find("^[?!.,]",last) or s:find("^ pl",last)) then return name end
	if (mention or pos==1) and (s:find("^, [Cc]an you ",last) or s:find("^ [Cc]an you ",last)) then return name end
end

local players = {display=true,character=true,player=true,unit=true,account=true}
-- Never scan inside unrelated links, textures, URL paths or colour codes.
-- UI callers supply the same span allocator they use for numbers and links.
function P.Mask(s, mode, protect)
	local ui = mode == "ui"
	local parts, cursor, pos = {}, 1, 1
	while pos <= #s do
		local c = s:sub(pos,pos)
		local skip, value
		if c == "|" then
			local link = s:match("^|H.-|h.-|h",pos)
			if link and players[link:match("^|H%d+:([a-zA-Z]+):")] then value = link
			else skip = link or s:match("^|[tT].-|[tT]",pos) or s:match("^|[cC]%x%x%x%x%x%x",pos) or s:match("^|r",pos) end
		elseif c == "@" then
			-- Do not consume adjacent Japanese speech or a trailing emoji.
			local id = s:match("^@([A-Za-z0-9_.%-\128-\223]+)",pos)
			if id then
				id = id:gsub("%.+$", "")
				if id ~= "" and not id:match("^%d+[ap]m$") and not id:match("^%d+$")
					and (ui or not atPlace(s,pos,id)) then
					value = "@" .. (nameAt(s,pos+1,id) or addressedName(s,pos+1,true) or id)
				end
			end
		elseif c:byte() >= 224 then
			-- Keep three- and four-byte characters outside the Latin ID
			-- scanner, including the continuation bytes.
			skip = s:sub(pos, pos + (c:byte() < 240 and 2 or 3))
		elseif c == "[" then
			local label = s:match("^%[([^%[%]|%c]+)%]",pos)
			if label and #label <= 128 then
				-- Brackets also enclose guild recruitment and items for sale.
				local tail = pos + #label + 2
				local verb = addressed(s,pos)
				local vocative = not ui and (address[verb] or greetings[verb] or s:match("^[,:]",tail)
					or s:match("^ [Cc]an you ",tail) or s:match("^ [Cc]ould you ",tail) or tail > #s and pos==1)
				if P.IsName(label) or vocative then
					value = "[" .. label .. "]"
				end
			end
		else
			local word = s:match("^"..token,pos)
			if word then
				if word:find("^[Hh][Tt][Tt][Pp][Ss]?$") and s:sub(pos+#word,pos+#word+2)=="://" or word:find("^[Ww][Ww][Ww]%.") then
					skip = s:match("^%S+",pos)
				else
					skip = word
					value = nameAt(s, pos, word)
					if not value and consoleID(word) then value = word:gsub("%.+$", "") end
					if not value and mode=="chat" and word:find("^[A-Z]") then value=addressedName(s,pos) end
					if not ui and word:find("[A-Za-z]") then
						local handle = value or word
						local suffix = s:match("^#%d%d%d%d?%f[^0-9]",pos+#handle)
						if suffix then value = handle .. suffix end
					end
				end
			end
		end
		if value then
			parts[#parts+1] = s:sub(cursor,pos-1)
			parts[#parts+1] = protect(value)
			cursor = pos + #value
			pos = cursor
		else pos = pos + (skip and #skip or 1) end
	end
	if cursor == 1 then return s end
	parts[#parts+1] = s:sub(cursor)
	return table.concat(parts)
end

-- An opaque noun survives Japanese word reordering. Check every occurrence
-- before returning the result, including repeated mentions of the same person.
function P.Chat(text, japanese)
	local prefix = japanese and "PBNameX" or "@PBNameX"
	while text:find(prefix,1,true) do prefix = prefix.."X" end
	local names = {}
	local masked = P.Mask(text, japanese and "ja" or "chat", function(value)
		names[#names+1] = value
		return prefix .. #names
	end)
	if not names[1] then return text end
	return masked, function(result)
		local seen, valid = {}, true
		local restored = result:gsub(prefix.."(%d+)", function(index)
			local id = tonumber(index)
			if not names[id] or seen[id] then valid = false; return "" end
			seen[id] = true
			return names[id]
		end)
		for i = 1, #names do if not seen[i] then return end end
		if valid then return restored end
	end
end
