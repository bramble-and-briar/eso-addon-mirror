-- Additional English grammar for alliance chat. Only entered from the
-- chat reader in Cyrodiil / Imperial City, after the user's dictionary guard.
local T = PBsTranslateX
local model = T.CyroPatterns
local C = {}
T.CyroChat = C

local function ends(value, suffix)
	return value:sub(-#suffix) == suffix
end
local function maps(key)
	local byWord = {}
	for _, pair in ipairs(model.slots[key]) do byWord[pair[1]] = pair[2] end
	return byWord
end
local sides = maps("side")
local resources = maps("resource")
local parts = {
	bridge="橋", tower="塔", milegate="マイルゲート", river="川", gate="門", road="道",
	fd="正門", mg="正門", ["front door"]="正門", ["front gate"]="正門", ["main gate"]="正門",
	bd="裏門", ["back door"]="裏門", ["back gate"]="裏門", postern="通用門",
	outer="外壁", inner="内門", ["inner wall"]="内壁", ["outer wall"]="外壁", ["outer door"]="外門",
	["inner door"]="内門", ifd="内郭の扉", rss="資源拠点", resources="資源拠点",
	lumber="製材所", lumbermill="製材所", fs="農場側", ls="製材所側", ms="鉱山側",
}
for word, name in pairs(resources) do parts[word] = name end
local directions = {
	n="北", s="南", w="西", e="東", north="北", south="南", west="西", east="東",
	nw="北西", ne="北東", sw="南西", se="南東", northwest="北西", northeast="北東",
	southwest="南西", southeast="南東",
}
local function direction(key)
	return directions[(key:gsub("^the ", ""))]
end

-- Resolve full names, short names and a possible sub-location. The dictionary
-- loads after this file, so look it up at translation time. Never transliterate
-- an unknown location or mistake a regular noun for a proper name.
local function location(key)
	local entry = T.cyrodiilLexicon[key]
	if not entry then
		local name = key:match("^(.+) keep$")
		local keep = name and T.cyrodiilLexicon[name]
		if keep and ends(keep.ja,"砦") then return keep.ja end
	end
	if entry and (ends(entry.ja, "砦") or ends(entry.ja, "基地") or ends(entry.ja, "の街")
		or key == "alessia bridge") then return entry.ja end
end
local function site(key)
	if key:sub(1,4) == "the " then key = key:sub(5) end
	local main = location(key)
	if main then return main end
	local parent, sub = key:match("^(.+) (%a+ %a+)$")
	if parent and parts[sub] and location(parent) then return location(parent) .. "の" .. parts[sub] end
	parent, sub = key:match("^(.+) (%a+)$")
	if parent and parts[sub] and location(parent) then return location(parent) .. "の" .. parts[sub] end
	return parts[key]
end

-- Try at most five words ("blue road keep front door"), longest first.
local function placeAt(text, pos, includeDirection)
	local finish, value
	local start = pos
	for _ = 1, 5 do
		local a, b = text:find("^[a-z]+", start)
		if not a then break end
		local key = text:sub(pos,b)
		local label = site(key) or (includeDirection and direction(key))
		if label then finish, value = b + 1, label end
		if text:sub(b+1,b+1) ~= " " then break end
		start = b + 2
	end
	return finish, value
end

-- "Roe farm" and "the farm at Roe" name the same objective. A reference
-- to the other two will only make sense after a resource has been identified.
local function resourceAt(text, pos)
	local first = text:match("^the ()",pos) or pos
	local name, nextPos = text:match("^(%a+) at ()", first)
	if resources[name] then
		local finish, place = placeAt(text, nextPos)
		if finish then return finish, place .. "の" .. resources[name] end
		return
	end
	local finish, place = placeAt(text, pos)
	if finish then
		local last = text:sub(pos,finish-1):match("(%a+)$")
		if resources[last] or last == "lumbermill" then return finish, place end
	end
end

-- Spoken estimates share the same grammar as digits, e.g. "half a dozen".
-- Keep numeric counts open-ended; the examples are not a list of valid sizes.
local spokenCounts = {}
for _, term in ipairs(model.slots.force) do
	if not term[1]:find("%d") then
		local key = term[1]:match("^%a+")
		spokenCounts[key] = spokenCounts[key] or {}
		table.insert(spokenCounts[key], term)
	end
end
local estimates = {"id say ", "i reckon ", "i think ", "probably ", "prolly ", "guessing ", "maybe "}
local estimateStarts = {}
for _, prefix in ipairs(estimates) do
	local word = prefix:match("^%a+")
	estimateStarts[word] = estimateStarts[word] or {}
	table.insert(estimateStarts[word], prefix)
end
local function estimatePrefix(text, pos, word)
	local options = estimateStarts[word]
	if not options then return end
	for _, prefix in ipairs(options) do
		if text:sub(pos,pos+#prefix-1) == prefix then return prefix end
	end
end
-- Keep collective counts available in each numerical role, including
-- comparisons and corrections. Dates, queue positions and prices stay separate.
local function headcount(text, pos)
	local finish = text:match("^half a dozen()",pos)
	if finish then return finish, "6" end
	finish = text:match("^a dozen()",pos)
	if finish then return finish, "12" end
	local last, n = T.GroupChat.NumberAt(text,pos)
	if not last then return end
	local dozen = text:match("^ dozen()",last)
	if dozen and tonumber(n) <= 12 then return dozen, tostring(12*tonumber(n)) end
	return last, n
end
local function forceAt(text, pos)
	-- Read hedges and both endpoints in the count slot, not by rewriting
	-- arbitrary "to"/"and" in the message (destinations and prices use them too).
	local word, start = text:match("^(%a+) ()", pos)
	local guessed = estimatePrefix(text, pos, word)
	-- Some idioms already carry their own equivalent ("maybe a dozen").
	if guessed and guessed ~= "maybe " then
		pos = pos + #guessed
		pos = text:match("^there are ()",pos) or text:match("^theres ()",pos) or pos
		word, start = text:match("^(%a+) ()", pos)
	end
	local options = spokenCounts[word]
	if options then
		for _, term in ipairs(options) do
			local last = pos + #term[1] - 1
			if text:sub(pos,last) == term[1] and not text:sub(last+1,last+1):find("%a") then
				local count = term[2]
				if guessed and count:match("^%d+人$") then count = count .. "ほど" end
				return last + 1, count
			end
		end
	end
	local approx = word == "about" or word == "around" or word == "roughly"
	local minimum = text:match("^at least ()", pos)
	if minimum then start = minimum
	elseif not (approx or word == "maybe") then start = pos end
	local between = text:match("^between ()",start)
	start = between or start
	if text:sub(start,start) == "x" then start = start + 1 end
	local rest, a = headcount(text,start)
	if not a then return end
	if not (between or minimum) and text:sub(rest,rest+2) == "ish" then return rest+3, "約" .. a .. "人" end
	-- A count can be revised mid-report. Unlike a range the second
	-- estimate can go down. Leave following text for the host frame.
	if not (between or minimum) then
		local revision = text:match("^,? maybe closer to ()",rest) or text:match("^,? maybe more like ()",rest)
			or text:match("^,? possibly closer to ()",rest)
		if revision then
			local after, b = headcount(text,revision)
			if b then
				return text:match("^,()",after) or after, a .. "人くらい、もしかすると" .. b .. "人近く"
			end
			return
		end
	end
	local nextPos
	if between then
		nextPos = text:match("^ and ()",rest)
		if not nextPos then return end
	else
		nextPos = text:match("^ to ()",rest) or text:match("^ ?%- ?()",rest) or text:match("^ ?– ?()",rest)
	end
	local b
	if nextPos then
		rest, b = headcount(text,nextPos)
		if not b or minimum or tonumber(b) <= tonumber(a) then return end
	end
	local more = text:sub(rest,rest) == "+"
	if more and b then return end
	local amount = (approx and "約" or "") .. a .. (b and "〜" .. b or "") .. "人"
	local suffix = (more or minimum) and "以上" or guessed and not approx and "ほど" or ""
	return more and rest+1 or rest, amount .. suffix
end

-- A complete preposition phrase, e.g. "between Blue Road Keep and
-- the mine". Both endpoints must be known, including any sub-location.
local function vicinityAt(text, pos, hiding)
	local start = text:match("^somewhere ()", pos) or pos
	local close = text:match("^just ()",start) or text:match("^right ()",start)
	local beside = text:match("^next to ()",close or start)
	if beside then
		local last, place = placeAt(text, beside)
		if last then return last, place .. (close and "のすぐそば" or "のそば") end
		return
	end
	local word, after = text:match("^(%a+) ()",close or start)
	if not word then return end
	if word == "behind" and hiding and not close then
		local last, place = placeAt(text, after)
		if last then return last, place .. "の裏" end
	elseif word == "between" and not close then
		local mid, first = placeAt(text, after)
		if not mid or text:sub(mid,mid+4) ~= " and " then return end
		local last, second = placeAt(text, mid+5)
		if last then return last, first .. "と" .. second .. "の間" end
	elseif word == "at" or word == "near" or word == "by" then
		local last, place = placeAt(text, after)
		if last then
			if close then return last, place .. "のすぐそば" end
			if hiding and word == "by" then return last, place .. "のそば" end
			return last, place .. (word == "at" and "" or "付近")
		end
	elseif directions[word] and text:sub(after,after+2) == "of " then
		local last, place = placeAt(text, after+3)
		if last then return last, place .. (close and "のすぐ" or "の") .. directions[word] end
	end
end

-- Queue rank is one-based. Never convert it into the number of people
-- ahead or the length of the entire queue.
local suffixes = { "st", "nd", "rd" }
local ordinal = {first="1", second="2", third="3", fourth="4", fifth="5",
	sixth="6", seventh="7", eighth="8", ninth="9", tenth="10"}
local function rankAt(text, pos)
	local word = text:match("^%a+",pos)
	if ordinal[word] then return pos+#word, ordinal[word] end
	local hash, digits, after = text:match("^(#?)([1-9]%d?%d?%d?)()",pos)
	if not digits then return end
	if hash == "#" then return after, digits end
	local n = tonumber(digits)
	local teens = n % 100 >= 11 and n % 100 <= 13
	local suffix = not teens and suffixes[n % 10] or "th"
	if text:sub(after,after+1) == suffix then return after+2, digits end
end

-- A faction and a count can describe people, groups, or the size of
-- one group. Parse this once per report, independently of the route.
local function columnAt(text,pos)
	local group = text:match("^a group of ()",pos) or text:match("^group of ()",pos)
		or text:match("^a grp of ()",pos) or text:match("^grp of ()",pos)
	local last, count = forceAt(text,group or pos)
	if not last then return end
	local groups = not group and (text:match("^ groups? of ()",last) or text:match("^ grps? of ()",last))
	local some = not group and text:match("^ of them()",last)
	if some then return some, "そのうち" .. count .. "が" end
	local side, finish = text:match("^(%a+)()",groups or last+1)
	if text:sub(last,last) ~= " " or not sides[side] then return end
	if groups then
		local n = count:match("^(%d+)人$")
		if n then return finish, sides[side] .. "の" .. n .. "グループが" end
	elseif group then
		return finish, sides[side] .. "の" .. count .. (count:find("^%d+人$") and "組が" or "のグループが")
	else
		return finish, sides[side] .. "が" .. count
	end
end

-- Reuse the same identities in the general clause reader. A full
-- constituent must match, never just the first word of a longer name.
function C.Nominal(text)
	if not T.cyrodiilPriority then return end
	local name = site(text)
	if name then return name, resourceAt(text,1)==#text+1 and "resource" or "place" end
	local faction = sides[text:gsub("^the ", "")]
	if faction then return faction, "people" end
	local last, unit = columnAt(text,1)
	if last == #text+1 then return unit, "unit" end
end

local function readSlot(text, pos, key)
	if key == "column" then return columnAt(text,pos) end
	if key == "whereabouts" then
		local outside = text:match("^outside ()",pos)
		local inside = text:match("^inside ()",pos)
		if outside or inside then
			local finish, place = placeAt(text,outside or inside)
			if place then return finish, place .. (outside and "の外" or "の中") end
			return
		end
		return vicinityAt(text,pos)
	end
	if key == "section" then
		local last, n = T.GroupChat.NumberAt(text,pos)
		local stop = last and (text:match("^ groups?()",last) or text:match("^ grps?()",last))
		if stop then return stop, n .. "グループ" end
	end
	if key == "done" or key == "todo" then return T.GroupChat.NumberAt(text,pos) end
	if key == "headcount" or key == "latest" then return headcount(text,pos) end
	if key == "observedcount" then
		local start = text:match("^the ()",pos) or pos
		local last, count = headcount(text,start)
		if last then
			local riding = text:match("^ on horseback()",last) or text:match("^ on horses()",last)
			local foot = text:match("^ on foot()",last)
			local modifier = riding and "馬に乗った" or foot and "徒歩の" or ""
			return riding or foot or last, modifier .. count .. "人"
		end
		if text:sub(pos,pos+7) == "a couple" then return pos+8, "2人ほど" end
		return forceAt(text,pos)
	end
	if key == "shelter" then
		if text:sub(pos) == "there" then return #text+1, "そこ" end
		local start = text:match("^in ()",pos) or text:match("^inside ()",pos)
		if not start then return vicinityAt(text,pos,true) end
		local keep = text:match("^the keep()",start)
		if keep then return keep, "砦の中" end
		local last, place = placeAt(text,start)
		if last then return last, place .. "の中" end
		return
	end
	if key == "rank" or key == "nowrank" then return rankAt(text,pos) end
	if key == "vicinity" or key == "hideout" then return vicinityAt(text,pos,key == "hideout") end
	if key == "resourceplace" or key == "remainingplace" then return resourceAt(text,pos) end
	if key == "landmark" then
		local after, place = placeAt(text,pos)
		if after then return after, place end
	end
	if key == "offset" then
		local point = text:match("^%a+",pos)
		if directions[point] then return pos+#point, directions[point] end
	end
	if key == "site" and text:find("^the %a+ at ",pos) then
		local last, goal = resourceAt(text,pos)
		if last then return last, goal end
	end
	if key == "site" or key == "origin" or key == "wrong" then return placeAt(text, pos, key == "origin") end
	if key == "num" then
		local digits = text:match("^%d%d?%d?%d?", pos)
		if digits then return pos + #digits, digits end
		return
	end
	if key == "other" then key = "side" end
	if key == "lost" or key == "second" then key = "resource" end
	if key == "force" or key == "secondforce" then return forceAt(text,pos) end
	if key == "direction" then
		local word = text:match("^%a+",pos)
		if directions[word] then return pos + #word, directions[word] end
		return
	end
	for _, term in ipairs(model.slots[key]) do
		local after = pos + #term[1]
		if text:sub(pos, after-1) == term[1] then return after, term[2] end
	end
end

-- Index phrase starts once. A named location and a count have an open
-- vocabulary; only those frames are tried outside their first-word bucket.
local frames, named, numbered, formations = {}, {}, {}, {}
local function add(word, frame)
	local bucket = frames[word] or {}
	if bucket[#bucket] ~= frame then bucket[#bucket+1] = frame end
	frames[word] = bucket
end
for _, frame in ipairs(model.frames) do
	local tokens = frame[1]
	local first = tokens[1]:match("^%w+")
	if first then add(first, frame)
	elseif tokens[2] == "column" then formations[#formations+1] = frame
	elseif tokens[2] == "whereabouts" then
		for _, word in ipairs({"at","near","by","between","inside","outside"}) do add(word,frame) end
	elseif tokens[2] == "site" or tokens[2] == "origin" or tokens[2] == "resourceplace" or tokens[2] == "landmark" then
		named[#named+1] = frame
	elseif tokens[2] == "force" or tokens[2] == "num" or tokens[2] == "rank" or tokens[2] == "done" then numbered[#numbered+1] = frame
	else
		for _, pair in ipairs(model.slots[tokens[2]]) do add(pair[1]:match("^%w+"), frame) end
		if tokens[2] == "section" then numbered[#numbered+1] = frame end
	end
end
local function tryFrames(bucket, text, matchFrame, reader)
	if not bucket then return end
	for _, frame in ipairs(bucket) do
		local ja, fields = matchFrame(text, frame, reader or readSlot)
		if ja then
			if frame[3] == "hiding" and fields.force == "2人" and text:find("%f[%a]a couple ") then
				ja = "まだ" .. fields.force .. "ほど" .. fields.hideout .. "に隠れています"
			end
			if frame[3] == "queueprior" and fields.rank == "1" then ja = "先頭で待っていました" end
			return ja, frame[3], fields
		end
	end
end
local function learned(text, matchFrame)
	local first = text:match("^#?(%w+)")
	if not first then return end
	local result, kind, fields = tryFrames(frames[first], text, matchFrame)
	if result then return result, kind, fields end
	if first:match("^x?%d") or ordinal[first] or spokenCounts[first] or T.Syntax.L.NUMWORD[first] or first == "at" or first == "between"
		or first == "group" or first == "grp" or estimatePrefix(text,1,first) then
		local ja, tag, slots = tryFrames(numbered, text, matchFrame)
		if tag == "movement" then ja = ja:gsub("ほど、","ほど",1) end
		if ja then return ja, tag, slots end
		local last, column = columnAt(text,1)
		if last then
			return tryFrames(formations,text,matchFrame,function(s, pos, key)
				if key == "column" then return last, column end
				return readSlot(s, pos, key)
			end)
		end
		return
	end
	if parts[first] or T.cyrodiilLexicon[first] or first == "another" or first == "the" or first == "blue" or first == "fort" or first == "castle"
		or first == "black" or first == "winters" then return tryFrames(named, text, matchFrame) end
end

-- Players move the marker, faction, head count and place around freely.
-- "from" and "to" bind the next place. Reject duplicate or unconsumed fields.
local function incoming(text, extended)
	text = text:gsub("%f[%a]incoming%f[%A]", "inc"):gsub(" coming from ", " inc from ")
	if not text:find("%f[%a]inc%f[%A]") then return end
	local seen, side, size, from, to
	-- Accept "AD inc from south, 12+" only if the last field is a
	-- complete count. Otherwise comma-separated clauses are read below.
	local body, count = text:match("^(.-), (.+)$")
	if count then
		local after, amount = forceAt(count,1)
		if after ~= #count+1 then return end
		size, text = amount, body
	end
	local pos = 1
	for _ = 1, 5 do
		local word, after = text:match("^(%a+)()", pos)
		if word and after <= #text and text:sub(after,after) ~= " " then word = nil end
		if word == "inc" and not seen then
			seen = true
		elseif sides[word] and not side and not text:find("^blue road%f[%A]", pos) then
			side = sides[word]
		elseif word == "from" and not from then
			after, from = placeAt(text, after+1, true)
		elseif word == "at" or word == "to" then
			if to then return end
			after, to = placeAt(text, after+1)
		else
			local n, amount = forceAt(text,pos)
			if amount and not size then after, size = n, amount
			elseif not (to or from) then after, to = placeAt(text,pos)
			else return end
		end
		if not after then return end
		if after == #text+1 then
			if not seen or not (to or from) then return end
			if not (from or size or extended) and (not side or text:find(" inc at ",1,true)) then return end
			return (from and from .. "から" or "") .. (to and to .. "に" or "") ..
				(side or "敵") .. "が" .. (size or "") .. "接近中"
		end
		if text:sub(after,after) ~= " " then return end
		pos = after + 1
	end
end

-- Only accept an observed motion if both its actor and destination
-- are known. Keep the speaker's evidence separate from a direct report.
local function sightedMotion(text)
	local pos, spot = readSlot(text,1,"spot")
	if not pos or text:sub(pos,pos) ~= " " then return end
	local last, who = columnAt(text,pos+1)
	if not last or text:sub(last,last) ~= " " then return end
	local tail, verb = readSlot(text,last+1,"motion")
	if not tail or text:sub(tail,tail) ~= " " then return end
	local target = text:sub(tail+1)
	local dest = directions[target] or site(target:match("^to (.+)$") or target:match("^towards? (.+)$") or "")
	if not dest then return end
	local action = verb:gsub("ています$", "ている"):gsub("移動中です$", "移動している"):gsub("向かいました$", "向かった")
	return who .. "、" .. dest .. "へ" .. action .. "のを" .. spot
end

local calls, follow = maps("call"), maps("follow")
local carriers = maps("carrier")
local uncertainty = maps("uncertain")

local ownership = {resource=true, control=true, remainder=true, needsone=true, needstwo=true}

function C.SaveSpot(text)
	local pos, value = readSlot(text,1,"saveplace")
	if pos == #text+1 then return value end
end

local function condition(key)
	local target = key:match("^if you cant port to (.+)$") or key:match("^if we cant port to (.+)$")
	if target and site(target) then return site(target) .. "にテレポートできなければ、" end
	local flagged = key:match("^if (.-) is still flagged$") or key:match("^if (.-) is still lit$")
	if flagged and site(flagged) then return site(flagged) .. "がまだ攻撃されているなら、" end
	local sub, where = key:match("^if we lose the (.-) at (.-) too$")
	if resources[sub] and location(where) then return location(where) .. "の" .. resources[sub] .. "まで取られると、" end
end

local function conditional(text, matchFrame)
	if not text:find("if ",1,true) then return end
	local key, tail = text:match("^(if .-), (.+)$")
	if not key and text:find("^if ") then
		local pos = 0
		for _ = 1, 12 do
			pos = text:find(" ",pos+1,true)
			if not pos then break end
			local candidate = text:sub(1,pos-1)
			local when = condition(candidate)
			if when then
				local rest = text:sub(pos+1)
				local value = learned(rest, matchFrame) or calls[rest] or follow[rest]
				if value then return when .. value end
			end
		end
	end
	if not key then tail, key = text:match("^(.-) (if .+)$") end
	local when = key and condition(key)
	if when then
		local result = learned(tail, matchFrame) or calls[tail] or follow[tail]
		if result then return when .. result end
	end
end

-- A compact list of status readings is accepted only if every location
-- and percentage is valid. A single reading stays with the classic reader.
local function readings(text)
	local out, pos = {}, 1
	while pos <= #text and #out < 5 do
		local nextPos, name = placeAt(text,pos)
		if not nextPos then return end
		local percent, after = text:match("^ (%d%d?%d?)%%()", nextPos)
		if not percent or tonumber(percent) > 100 then return end
		out[#out+1] = name .. "は残り" .. percent .. "%"
		if after > #text and #out > 1 then return table.concat(out,"。") end
		if text:sub(after,after) ~= " " then return end
		pos = after+1
	end
end

local function objectiveReport(key)
	local area, hp, urgent = key:match("^(.-) (%d+)%% need reps(.*)$")
	if hp and tonumber(hp) <= 100 and site(area) and (urgent == "" or urgent == " now" or urgent == " asap") then
		return site(area) .. "が残り" .. hp .. "%、" .. (urgent == "" and "" or "今すぐ") .. "修理が必要です"
	end
	local sideTaking, resource = key:match("^(%a+) just took the (%a+)$")
	if sides[sideTaking] and parts[resource] then return sides[sideTaking] .. "が今" .. parts[resource] .. "を取りました" end
	local lost = key:match("^if we lose the (%a+) too, we wont be able to port back$")
	if parts[lost] then return parts[lost] .. "まで取られるとテレポートで戻れません" end
	local action, start, condition, nextAction = key:match("^(.-) (%a+) until (.-) then (.+)$")
	if action and (action == "we need to defend" or action == "hold" or action == "defend") and location(start)
		and (condition == "reinforcements arrive" or condition == "help arrives") then
		local goal = nextAction:match("^we can push (.+)$") or nextAction:match("^push (.+)$")
		if goal and location(goal) then
			return "援軍が来るまで" .. location(start) .. "を防衛して、それから" .. location(goal) .. "を攻めましょう"
		end
	end
end

-- Link two events by their English roles. Keep "lost him" ambiguous
-- unless a movement event and its subject support the sighting reading.
local timing = {
	{"as soon as", "途端に"}, {"the moment", "途端に"}, {"the second", "途端に"},
	{"just after", "直後に"}, {"right after", "直後に"},
	{"just before", "直前に", true}, {"right before", "直前に", true},
	{"after", "後で"}, {"before", "前に", true}, {"when", "ときに"},
}
local subjectOf = {him="彼", her="彼女", them="彼ら", em="彼ら"}
local function lostSubject(loss, traveler)
	local verb, obj = loss:match("^(.-) (%a+)$")
	if not subjectOf[obj] or traveler ~= subjectOf[obj] then return false end
	verb = verb:gsub("^we ", ""):gsub("^i ", "")
	return verb == "lost" or verb == "lost sight of" or verb == "lost track of"
end

-- Preserve the aspect of the observed event. A witness can lose sight
-- of someone without knowing whether they ever finished crossing.
local function lastSeen(text, matchFrame)
	local normalized = text:gsub("^last time ", "last ")
	local event = normalized:match("^last i saw,? (.+)$") or normalized:match("^last we saw,? (.+)$")
	local who
	if event then
		local token, rest = event:match("^(%a+),? (.+)$")
		who = subjectOf[token]
		if who then event = rest end
	end
	local prefix = event and "最後に見たとき、" or ""
	event = event or text
	local action, loss = event:match("^(.-),? then (.+)$")
	local link = "が、その後"
	if action then
		action = action:gsub(",? and$", "")
	else
		action, loss = event:match("^(.-),? but (.+)$")
		link = "が、"
	end
	local during
	if not action then
		action, loss = event:match("^(.-) when (.+)$")
		during = action ~= nil
	end
	if not action and prefix == "" then return end
	local value, kind, fields = learned(action or event, matchFrame)
	if kind ~= "crossing" and kind ~= "inprogress" and kind ~= "traveling" then return end
	if who and fields.traveler ~= who then return end
	if not loss then return prefix .. value, fields end
	if not lostSubject(loss, fields.traveler) then return end
	if during then
		if fields.stage ~= "渡っていました" then return end
		local toward = fields.site and fields.site .. "に向かって" or ""
		return prefix .. fields.traveler .. "が" .. toward .. fields.obstacle .. "を渡っている途中で見失いました"
	end
	return prefix .. value .. link .. "見失いました"
end
local function eventPair(text, connector)
	local event, loss = text:match("^" .. connector .. " (.-), (.+)$")
	if not event then event, loss = text:match("^" .. connector .. " (.-) (i lost .+)$") end
	if not event then event, loss = text:match("^" .. connector .. " (.-) (we lost .+)$") end
	if not event then loss, event = text:match("^(.-),? " .. connector .. " (.+)$") end
	return event, loss
end
local function sighting(text, matchFrame)
	if not text:find("lost ",1,true) then return end
	-- Use the same direction and subject fields as "I couldn't tell
	-- which way ...", with the temporal relation supplied by "before".
	if text:find(" could ",1,true) and text:find("before ",1,true) then
		local event, loss = eventPair(text, "before")
		if event then
			local question = event:match("^i could tell (.+)$") or event:match("^we could tell (.+)$")
				or event:match("^i could see (.+)$") or event:match("^we could see (.+)$")
			if not question then return end
			local _, kind, f = learned("i couldnt tell " .. question, matchFrame)
			if kind == "bearing" and lostSubject(loss, f.traveler) then
				local pause = text:find(",",1,true) and "、" or ""
				return f.which .. f.routeverb .. "か分かる前に" .. pause .. f.traveler .. "を見失いました"
			end
		end
	end
	for _, link in ipairs(timing) do
		local event, loss = eventPair(text, link[1])
		if event then
			local _, kind, fields = learned(event, matchFrame)
			if kind ~= "crossing" and kind ~= "turn" then return end
			local ending, tag = learned(loss, matchFrame)
			if tag ~= "loss" then
				if not lostSubject(loss, fields.traveler) then return end
				ending = "見失いました"
			end
			local where = fields.site and fields.site .. "に向かって" or ""
			local verb = link[3] and "渡る" or "渡った"
			if kind == "turn" then
				verb = fields.turned == "曲がってきました" and (link[3] and "曲がってくる" or "曲がってきた")
					or (link[3] and "曲がる" or "曲がった")
			end
			return fields.traveler .. "が" .. where .. (fields.obstacle or fields.bend) .. "を" .. verb .. link[2] .. ending
		end
	end
end

-- A rank after "back at" needs the earlier position. A smaller number
-- means a better position even if the player wrote "all the way back".
local function trimQueue(text)
	return (text:gsub(" in the queue$",""):gsub(" in queue$",""):gsub(" in q$",""):gsub(" in line$",""))
end
local function currentRank(text, prior)
	local rest = text:match("^now im (.+)$") or text:match("^now (.+)$")
	if not rest then return end
	rest = trimQueue(rest)
	local back = rest:match("^back at (.+)$") or rest:match("^back to (.+)$")
		or rest:match("^all the way back at (.+)$") or rest:match("^all the way back to (.+)$")
	local token = back or rest:match("^at (.+)$") or rest
	local last, rank = rankAt(token,1)
	if last ~= #token+1 then return end
	local worse = back and tonumber(rank) > tonumber(prior)
	return "今は" .. rank .. (worse and "番目まで戻されました" or "番目です")
end

local dropped = maps("dropped")
local function queueChange(text, matchFrame)
	if not (text:find("^i was ") or text:find("^was ")) then return end
	-- Preserve later connectors inside the consequence ("got disconnected
	-- and went back ...") by splitting on the first boundary only.
	local boundary
	for _, sep in ipairs({", ", " but ", " and ", " then ", " when ", " now "}) do
		local at = text:find(sep,1,true)
		if at and (not boundary or at < boundary) then boundary = at end
	end
	if not boundary then return end
	local left = text:sub(1,boundary-1)
	local right = text:sub(boundary):gsub("^,? ",""):gsub("^but ",""):gsub("^and ","")
		:gsub("^then ",""):gsub("^when ",""):gsub(" and now im ", ", now im ")
	local before, kind, prior = learned(left, matchFrame)
	if kind ~= "queueprior" then return end
	local after, nextKind, fields = learned(right, matchFrame)
	if nextKind == "setback" then
		local rank = prior.rank or "1"
		if tonumber(fields.nowrank) <= tonumber(rank) then
			-- Inconsistent "back to": preserve both numbers without inventing a demotion.
			return before .. "が、" .. fields.disconnect .. "今は" .. fields.nowrank .. "番目です"
		end
		local was = rank == "1" and "先頭で待っていた" or "入場待ちの" .. rank .. "番目だった"
		return was .. "のに、" .. after
	end
	if nextKind == "newrank" then return before .. "が、" .. after end
	local position = currentRank(right, prior.rank or "1")
	if position then return before .. "が、" .. position end
	-- A short disconnect reason may separate the two positions.
	local reason, now = right:match("^(.-),? (now .+)$")
	if dropped[reason] then
		position = currentRank(now, prior.rank or "1")
		if position then return before .. "が、" .. dropped[reason] .. "、" .. position end
	end
end

-- Ordinals can also describe competition results. Require an explicit
-- queue or outage before interpreting a change as a waiting position.
local function positionChange(value, fields)
	local from, to = fields.rank, fields.nowrank
	if tonumber(to) > tonumber(from) then return value end
	if from == to then
		local reason = fields.outage and fields.outage:gsub("て$", "ましたが、") or ""
		return reason .. "入場待ちの順位は" .. from .. "番目のままです"
	end
	local reason = fields.outage and fields.outage .. "、" or ""
	return reason .. "入場待ちの" .. from .. "番目から" .. to .. "番目に進みました"
end

local function interruption(text, matchFrame)
	local left, right = text:match("^(.-),? (now .+)$")
	if left then left = left:gsub(",? and$", "") end
	-- "Kicked at first" can mean "initially". Demand an ordinal with
	-- digits, a queue cue or a second rank for a spelled-out position.
	local original = left or text
	local key = trimQueue(original)
	if not right and key == original and not key:find("%d") then return end
	local value, kind, f = learned(key, matchFrame)
	if kind ~= "interrupted" then return end
	if not right then return value, kind, f end
	local now = currentRank(right, f.rank)
	if now then return "入場待ちの" .. f.rank .. "番目で" .. f.interruption .. "て、" .. now end
end

-- The back of the line is a relative position. Do not invent a number
-- or report a disconnect for "back in queue" without an interruption.
local function queueTail(text)
	local event = text:match("^i was almost in,? (.+)$") or text:match("^was almost in,? (.+)$")
		or text:match("^almost got in,? (.+)$") or text:match("^i almost got in,? (.+)$")
	local key = (event or text):gsub("^but ", ""):gsub("^then ", ""):gsub("^and ", "")
	local pos, cause = readSlot(key,1,"interruption")
	if not pos then return end
	local tail = key:sub(pos):gsub("^ and now im ", " "):gsub("^ and im ", " "):gsub("^,? now ", " ")
		:gsub("^ to the ", " "):gsub("^ at the ", " "):gsub("^ back at the ", " ")
		:gsub(" of the ", " of "):gsub(" of q%f[%A]", " of queue")
	local again = tail:find(" again$") and "また" or ""
	tail = tail:gsub(" again$", "")
	if tail ~= " back of queue" and tail ~= " end of queue" and tail ~= " back of line" then return end
	return (event and "もう少しで入れるところで" or "") .. cause .. "て、" .. again .. "入場待ちの最後尾です"
end

local function report(text, matchFrame, combined, previous)
	if text:find(" of ",1,true) and (text:find("back of ",1,true) or text:find("end of ",1,true)) then
		local tail = queueTail(text)
		if tail then return tail end
	end
	if text:find(" how many ",1,true) or text:find(" where the ",1,true) then
		text = text:gsub(" how many (%a+) are at ", " how many %1 at "):gsub(" where the ", " where ")
	end
	if text:find(" down ",1,true) then
		local pos = T.GroupChat.NumberAt(text,1)
		if pos and text:sub(pos,pos+5) == " down " then text = text:gsub(" down ", " down, ", 1) end
	end
	if text:find("^at first ") then
		text = text:gsub("^at first (it looked like .-), ", "%1 at first, ")
	end
	if text:find("went from ",1,true) then
		local reason, change = text:match("^after (.-),? (i went from .+)$")
		if not reason then reason, change = text:match("^after (.-),? (went from .+)$") end
		if not reason then
			reason, change = text:match("^(.-) and (went from .+)$")
			if reason then reason = reason:gsub("^got ", "i got ") end
		end
		if reason then text = change .. " after " .. reason end
		text = text:gsub(" in the queue", " in queue"):gsub(" in the q%f[%A]", " in queue")
			:gsub(" in q%f[%A]", " in queue"):gsub(" in line%f[%A]", " in queue")
			:gsub(" in queue after ", " after ")
	end
	if text:find(" cross",1,true) or text:find(" was heading ",1,true) or text:find(" were heading ",1,true) then
		text = text:gsub(" towards ", " toward ")
		if text:find("^last ") or text:find(" lost ",1,true) then
			local observation, observed = lastSeen(text, matchFrame)
			if observation then return observation, observed and "observed", observed end
		end
	end
	if text:find(" back$") then
		text = text:gsub(" out of ", " of ")
		if text:find(" and ",1,true) then
			local verb, items = text:gsub("^we ", ""):match("^(%a+) ([a-z ]- and [a-z ]+) back$")
			if verb == "took" or verb == "got" then
				text = "we got back " .. items:gsub("^both ", "")
			end
		end
	end
	if (text:find("^try ") and previous == "nospace") or text:find("^can you move ") or text:find("^could you move ")
		or text:find("^can you back up ") or text:find("^could you back up ") then
		text = text:gsub(" pls$", ""):gsub(" please$", "")
	end
	-- Separable phrasal verbs. Keep the object, including "another", intact.
	if text:find("camp",1,true) or text:find("%f[%a]fcs?%f[%A]") then
		text = text:gsub("^other ", "the other "):gsub("(camp)s too ", "%1 is too "):gsub("(fc)s too ", "%1 is too ")
			:gsub("^([^,]-camp) too ", "%1 is too "):gsub("^([^,]-fc) too ", "%1 is too ")
			:gsub("%f[%a]put ([a-z ]-) up ", "put up %1 ")
			:gsub(" please ", " "):gsub(" please$", " pls")
		if text:find("^can ") or text:find("^could ") then text = text:gsub(" pls$", "") end
	end
	if text:find("^looks like ") then
		text = text:gsub("^looks like theres ", "looks like "):gsub("^looks like there are ", "looks like ")
			:gsub("^looks like about ", "about "):gsub("^looks like (%d)", "about %1")
	end
	if text:find(" crossed ",1,true) then
		text = text:gsub("( crossed [a-z ]-) to ", "%1 toward ")
	end
	if text:find("^was ") then
		text = text:gsub(" in the queue$", " in q"):gsub(" in queue$", " in q")
	end
	if text:find(" in ",1,true) then
		text = text:gsub(" in the queue for ", " in q for "):gsub(" in queue for ", " in q for ")
			:gsub(" in the q for ", " in q for "):gsub(" people ahead of me in ", " ahead of me in ")
	end
	if text:find("rode past ",1,true) then
		text = text:gsub(", heading ", " heading "):gsub(" heading towards ", " heading to ")
	end
	if text:find("^the .+ and the .+ are still ") then
		text = text:gsub(" and the ", " and ", 1)
	end
	if text:find("port to ",1,true) or text:find("took all ",1,true) then
		text = text:gsub(" because all ", ", all "):gsub("all three resources are ", "all 3 rss are ")
			:gsub("all 3 resources are ", "all 3 rss are "):gsub("all three rss are ", "all 3 rss are ")
			:gsub("took all 3 rss at ", "took all three resources at "):gsub("took all 3 resources at ", "took all three resources at ")
	end
	text = text:gsub("^lf group ", "lfg "):gsub("^(we have 1) group at ", "%1 groups at ")
		:gsub("^still in queue for ", "still in q for "):gsub("^im on cooldown for (%d+) minutes$", "im on cooldown for %1 mins")
		:gsub("^last seen at (.-) heading to ", "last seen at %1 heading towards ")
	-- Losing track of a runner does not imply losing possession of a scroll.
	local runner = text:match("^lost (.-runner)%f[%A]") or text:match("^we lost (.-runner)%f[%A]")
		or text:match("^i lost (.-runner)%f[%A]")
	if carriers[runner] then
		text = text:gsub("^we lost ", "we lost sight of "):gsub("^i lost ", "i lost sight of ")
			:gsub("^lost ", "lost track of ")
	end
	if text:find(" at ",1,true) then
		local pos = readSlot(text,1,"interruption")
		if pos and text:sub(pos,pos+3) == " at " then return interruption(text, matchFrame) end
	end
	local value, kind, fields = learned(text, matchFrame)
	if value then
		if kind == "rankchange" then return positionChange(value, fields), kind end
		if kind == "captured" and fields.resourceplace == fields.remainingplace then return end
		if kind == "progress" and (tonumber(fields.done) >= 10 or tonumber(fields.todo) >= 10) then
			value = fields.done .. "件終わりました。残りは" .. fields.todo .. "件です"
		end
		if kind == "witnessed" and ends(fields.observedcount,"ほど") then
			value = fields.depart .. "のを" .. fields.onlysaw .. fields.observedcount .. "です"
		end
		-- An explicit tally can also constrain the next sentence.
		if kind == "tally" then kind = fields.taken == "2" and "needsone" or "needstwo" end
		if kind == "outstanding" or kind == "missing" then
			if fields.remainingplace == fields.resourceplace then return end
			if previous == "needsone" or previous == "needstwo" then
				if (previous == "needstwo") ~= (fields.remainingplace ~= nil) then return end
				if kind == "missing" then
					local rest = fields.remainingplace and "と" .. fields.remainingplace or "だけ"
					value, kind = "あとは" .. fields.resourceplace .. rest .. "です", "outstanding"
				end
			end
		end
		if kind == "remainder" and previous ~= "resource" and not text:find("rss",1,true)
			and not text:find("resources",1,true) then return end
		if kind == "control" and resourceAt(text,1) then kind = "resource" end
		return value, kind, fields
	end
	if text:find("^theres ") or text:find("^there are ") then
		local bare = text:gsub("^theres ", ""):gsub("^there are ", "")
		local reading, role = learned(bare,matchFrame)
		if role == "positioned" then return reading end
		if role == "presence" then return reading .. "います" end
	end
	if text:find(" from ",1,true) then
		local last, who = columnAt(text,1)
		local origin = last and text:match("^ coming from (.+)$",last)
		if origin and site(origin) then return site(origin) .. "から" .. who .. "接近中" end
	end
	value = sighting(text, matchFrame) or queueChange(text, matchFrame) or sightedMotion(text)
		or conditional(text, matchFrame) or objectiveReport(text)
	if value then return value end
	if text:find("spot",1,true) then
		local reserve = C.SaveSpot((text:gsub("^any chance you can ", "can you "):gsub("^could you ", "can you ")))
		if reserve then return reserve end
	end
	local short = calls[text] or follow[text]
	if short and (combined or text == "camp is up" or not T.cyrodiilLexicon[text] and not T.lexicon[text]) then return short end
	local base, note = text:match("^(.-) (need help asap)$")
	local inc = incoming(base or text, note or combined)
	if inc then return inc .. (note and "。至急応援お願いします" or "") end
	if text:find("%%.-%%") then return readings(text) end
	local where, percent = text:match("^(.-) at (%d+)%%$")
	if not where then where, percent = text:match("^(.-) (%d+)%%$") end
	if combined and where and site(where) and tonumber(percent) <= 100 then
		return site(where) .. "は残り" .. percent .. "%"
	end
	if combined then
		local target = text:match("^(.-) ua$") or text:match("^(.-) lit$")
		if target and site(target) then return site(target) .. "が攻撃されています" end
	end
end

-- "FC near Ash still up?" is a question, while the same call without
-- a question mark is usually a report. Only try this for complete questions.
function C.CampQuestion(text, matchFrame)
	if text:find("^fc ") or text:find("^camp ") or text:find("^the camp ") or text:find("^the fc ") then
		local question = text:gsub(" is still up", " still up", 1):gsub(" is down$", " down")
		return learned("is " .. question, matchFrame)
	end
end

-- Match a pair of complete statements before treating punctuation as a
-- list. Only compatible roles license an omitted predicate or subject.
local boundaries = {" but ", " while ", " and ", " so ", " rest ", " the rest ", " try ", " just need ", " only need ",
	" not sure about ", " no idea about ", " dunno about ", " turns out ", " actually ", " still need ", " just the "}
local function joined(text, matchFrame, previous)
	local left, link, right = text:match("^(.-)(,) (.+)$")
	if not left and text:find(" and ",1,true) then
		-- A resource pair may contain "and" within the first clause.
		local at = text:find(" just ",1,true) or text:find(" only ",1,true)
		if at then left, link, right = text:sub(1,at-1), ",", text:sub(at+1) end
	end
	if not left then
		local start
		-- Also accept an omitted delimiter before a new clause. A full
		-- role check below is still required on both sides.
		for _, sep in ipairs(boundaries) do
			local at = text:find(sep,1,true)
			if at and (not start or at < start) then start = at end
		end
		if not start then return end
		left, link, right = text:sub(1,start-1), ",", text:sub(start+1)
	end
	local word, rest = right:match("^(%a+) (.+)$")
	if word == "but" or word == "while" or word == "and" or word == "so" then link, right = word, rest end
	local before, kind, fields = report(left, matchFrame, true, previous)
	-- A named remainder can supply the omitted noun in "got 2/3 back".
	-- Only use this reading if the reported counts add up.
	local implicit = not before and left:find(" back$")
	if implicit then
		local explicit = left:gsub(" back$", " rss back")
		before, kind, fields = report(explicit, matchFrame, true)
		if kind ~= "needsone" and kind ~= "needstwo" then return end
		before = fields.total .. "か所のうち" .. fields.taken .. "か所は" .. fields.secured
	end
	if not before then return end
	local after, other, detail = report(right, matchFrame, true, kind)
	if not after and kind == "outbound" then
		-- "One went west and the other east" shares the movement verb.
		local pos, section = readSlot(right,1,"section")
		local point = pos and right:sub(pos,pos) == " " and directions[right:sub(pos+1)]
		if point then after, other = section .. "は" .. point .. "へ" .. fields.went, kind end
	end
	if not after or implicit and other ~= "outstanding" then return end
	if kind == "captured" and (other == "outstanding" or other == "missing") then
		if detail.remainingplace or detail.resourceplace == fields.resourceplace or detail.resourceplace == fields.remainingplace then return end
		return before .. "。あとは" .. detail.resourceplace .. "だけです", other
	end
	if kind == "witnessed" and other == "uncertain" and not ends(fields.observedcount,"ほど") then
		return fields.depart .. "のを" .. fields.onlysaw .. fields.observedcount .. "だけで、" .. after, other
	end
	if kind == "rethink" and other == "correction" then
		local amount = detail.force:gsub("^(%d+人)以上$", "少なくとも%1")
		return fields.force .. "かと思ったら、" .. detail.site .. "に" .. (detail.side and detail.side .. "が" or "") .. amount .. "います", other
	end
	if (kind == "witnessed" or kind == "departed") and other == "possible" and link == "but" then
		return before .. "。ただ、" .. after, other
	end
	if kind == "nospace" and other == "placement" and (link == "," or link == "so") then
		return fields.here .. "は" .. fields.supply .. "出す場所がないので、" .. after, other
	end
	if other == "outstanding" and (link == "," or link == "and") then return before .. "。" .. after, other end
	if link == "but" and (ownership[kind] and ownership[other] or kind == "departure" and other == "hiding") then
		return before .. "が、" .. after, other
	end
	if kind == "outbound" and (other == "outbound" or other == "returntrip") and link ~= "but" and link ~= "so" then
		return fields.section .. "は" .. (fields.direction or fields.site) .. "へ、" .. after, other
	end
end

-- A tally can describe objectives or people. Resolve it only against
-- whole adjacent clauses in this message. A conflict keeps the generic
-- rendering, even if one neighbor is a recognizable place.
local revival = {["need a rez"]=true, ["need a res"]=true, ["i need a rez"]=true,
	["rez me"]=true, ["res me"]=true, ["rez the healer first"]=true, ["rez the tank first"]=true}

local function evidence(part, score)
	if not part or not part.key or part.mark:find("?",1,true) then return end
	if part.kind == "revival" or revival[part.key] then return "players" end
	local f = part.fields
	if not f or tonumber(score.done) + tonumber(score.todo) ~= 3 then return end
	if part.kind == "rally" then
		local pos = readSlot(part.key,1,"meet")
		if f.resourceplace or pos and resourceAt(part.key,pos+1) == #part.key+1 then return "objective" end
	elseif part.kind == "resource" and (f.reclaim or f.controlchange) == "取り返しました" then
		return "objective"
	elseif part.kind == "missing" or part.kind == "outstanding" then
		return tonumber(score.todo) == (f.remainingplace and 2 or 1) and "objective" or "conflict"
	end
end

local movements = {observed=true, turn=true, crossing=true, inprogress=true, traveling=true}
local function tracked(part)
	if part and movements[part.kind] and part.fields and not part.mark:find("?",1,true) then
		return part.fields.traveler
	end
end

-- Candidate readings stay local to a single post. Do not infer a subject
-- through a question, an unrelated sentence or a conflicting pronoun.
function C.Refine(parts, punctuation)
	for i, part in ipairs(parts) do
		local before, after = parts[i-1], parts[i+1]
		local stop = punctuation[part.mark:sub(1,1)] or ""
		if part.kind == "progress" and part.fields and not part.mark:find("?",1,true) then
			local f = part.fields
			local left, right = evidence(before, f), evidence(after, f)
			local chosen = left or right
			if left and right and left ~= right then chosen = nil end
			if chosen == "objective" then
				part.translation = f.done .. "か所は取りました。残りは" .. f.todo .. "か所です" .. stop
				if right and after.kind == "rally" and after.key:find("^meet at ") then
					after.translation = (after.fields.resourceplace or after.fields.site) .. "で集合しましょう" .. (punctuation[after.mark:sub(1,1)] or "")
				end
			elseif chosen == "players" then
				part.translation = f.done .. "人倒れました。残りは" .. f.todo .. "人です" .. stop
			end
		elseif before and before.kind == "interrupted" and before.fields and part.key
			and not before.mark:find("?",1,true) and not part.mark:find("?",1,true) then
			local position = currentRank(part.key, before.fields.rank)
			if position then part.translation = position .. stop end
		elseif part.key and part.key:find("lost ",1,true) and not part.mark:find("?",1,true) then
			local prior = tracked(before)
			local later = after and after.kind == "observed" and tracked(after)
			local traveler = prior or later
			if traveler and (not prior or not later or prior == later) and lostSubject(part.key, traveler) then
				part.translation = (prior and "その後、" or "") .. traveler .. "を見失いました" .. stop
			end
		end
	end
end

function C.Read(text, matchFrame, mark, previous)
	local answer, kind, fields = report(text, matchFrame, false, previous)
	if answer then
		if kind == "presence" and mark == "." then return answer .. "います" end
		return answer, kind, fields
	end
	local first, rest = text:match("^(.-), (.+)$")
	if not first and text:find(" how many ",1,true) then first, rest = text:match("^(.- how many) (.+)$") end
	if not uncertainty[first] and text:find(" but ",1,true) then first, rest = text:match("^(.-),? but (.+)$") end
	if uncertainty[first] then
		rest = rest:gsub("^but ", "")
		local count = forceAt(rest, 1)
		local value = count and report(rest, matchFrame, true)
		if value then return uncertainty[first] .. "、" .. value end
	end
	answer, kind = joined(text, matchFrame, previous)
	if answer then return answer, kind end
	if not text:find(", ",1,true) then return end
	-- Commas also delimit a revised estimate or an eyewitness aside.
	-- Prefer the longest complete unit (up to three fragments). Keep the
	-- five-fragment budget and never emit a partially understood report.
	local chunks, out, units = {}, {}, {}
	for clause in (text .. ", "):gmatch("(.-), ") do
		if #chunks == 5 or clause == "" then return end
		chunks[#chunks+1] = clause
	end
	local start = 1
	while start <= #chunks do
		local value, subject, slots
		for last = math.min(#chunks, start+2), start, -1 do
			local unit = table.concat(chunks, ", ", start, last)
			value, subject, slots = report(unit, matchFrame, true, previous)
			if not value and unit ~= text then value, subject = joined(unit, matchFrame, previous) end
			if not value and unit == "need another asap" and out[#out] and out[#out]:find("前線キャンプ",1,true) then
				value = "至急新しい前線キャンプが必要です"
			end
			if value then
				units[#units+1] = { key = unit, kind = subject, mark = "", fields = slots }
				start = last + 1
				break
			end
		end
		if not value then return end
		if previous == "captured" and (subject == "outstanding" or subject == "missing") then return end
		if #out > 0 and previous == "presence" then out[#out] = out[#out] .. "います" end
		previous = subject
		out[#out+1] = value
	end
	if #out > 1 then
		if text:find(" down",1,true) then
			C.Refine(units, {})
			for i, unit in ipairs(units) do out[i] = unit.translation or out[i] end
		end
		return table.concat(out, "。"), previous
	end
end

-- A short question may refer to the immediately preceding report. Track the
-- kind of report only. Do not guess which group, faction, or keep is meant.
function C.Subject(ja)
	if type(ja) ~= "string" then return end
	if ja:find("星霜の書",1,true) then return "scroll" end
	if ja:find("前線キャンプ",1,true) then return "camp" end
	if ja:find("テレポート",1,true) then return "port" end
	if ja:find("入場待ち",1,true) or ja:find("人待ち",1,true) then return "queue" end
	if ja:find("接近中",1,true) or ja:find("インカミング",1,true)
		or ja:find("攻撃されています",1,true) then return "incoming" end
end

local questions = {
	incoming = {
		["how many"]="敵は何人ですか？", ["how many of them"]="敵は何人ですか？",
		["still there"]="敵はまだそこにいますか？", ["which side"]="どちら側ですか？",
		["where from"]="どこから来ていますか？", ["which faction"]="どの陣営ですか？",
		["need more"]="もっと応援が必要ですか？", ["numbers"]="敵は何人ですか？",
	},
	scroll = {
		["who has it"]="星霜の書を持っているのは誰ですか？", ["which one"]="どの星霜の書ですか？",
		["which way"]="星霜の書はどちらに向かっていますか？", ["where now"]="星霜の書は今どこですか？",
	},
	camp = {
		["still up"]="前線キャンプはまだ使えますか？", ["where"]="前線キャンプはどこですか？",
		["any left"]="前線キャンプはまだ残っていますか？",
	},
	port = {
		["still cut"]="まだテレポートできませんか？", ["back up"]="テレポートは復旧しましたか？",
		["still down"]="テレポートはまだ使えませんか？",
	},
	queue = {
		["how many"]="何人待ちですか？", ["how long"]="待ち時間はどのくらいですか？",
		["still waiting"]="まだ入場待ちですか？",
	},
}
function C.Question(subject, key)
	local phrase = key:match("^(.-)%?+$")
	local choices = questions[subject]
	return choices and choices[phrase]
end
