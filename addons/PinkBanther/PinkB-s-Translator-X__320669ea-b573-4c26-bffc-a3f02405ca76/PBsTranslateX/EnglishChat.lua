-- Read the factored English grammar from the outside in. All data is immutable.
-- A match consumes the complete clause and the complete predicate. A miss leaves
-- the original tokens, user dictionary and ordinary sentence reader untouched.
local T = PBsTranslateX
local model = T.EnglishPatterns

local function substitute(template, value)
	local pos = template:find("@", 1, true)
	return template:sub(1, pos - 1) .. value .. template:sub(pos + 1)
end

local function read(rules, text, predicate, general)
	-- The compiler groups literals by the entire prefix through the last
	-- space. Prefer a detailed reading ("can you help me ...") over a short one.
	local positions, n = {0}, 1
	for pos in text:gmatch("() ") do
		if pos > 96 then break end
		if rules[text:sub(1, pos)] then
			n = n + 1
			positions[n] = pos
		end
	end
	for i = n, 1, -1 do
		local pos = positions[i]
		local bucket = rules[text:sub(1, pos)]
		if bucket then
			for _, rule in ipairs(bucket) do
				local tail, kind = rule[1], rule[2]
				local last = #text - #tail
				if last > pos and (tail == "" or text:sub(last + 1) == tail) then
					local span = text:sub(pos + 1, last)
					local value
					if kind == "act" then
						-- Leave terse one-verb chat to the existing reply / idiom
						-- reader, which also handles channel-specific meanings.
						if not (general and #text <= 22 and model.fixed.act[span]) then
							value = predicate(span, rule[4])
						end
					else
						value = model.objects[kind][span]
					end
					if value then return substitute(rule[3], value) end
				end
			end
		end
	end
end

local function predicate(text, form)
	local value = model.fixed.act[text] or read(model.predicates, text)
	if value then
		return value:sub(1, -2) .. model.endings[value:sub(-1)][form]
	end
end

-- Read two coordinated requests only if both verbs and their objects are known.
-- "until A and B" is a conjunction of prerequisites, not a second command.
local preconditions = {
	["when youre free"]="手が空いたら", ["when you get a chance"]="時間があるときに",
	["before we pull"]="戦闘を始める前に", ["before we start"]="始める前に",
	["if you have time"]="時間があれば", ["when you get back"]="戻ってきたら",
	["after this fight"]="この戦闘が終わったら", ["once youre done"]="終わったら",
}
local deadlines = {
	["everyone is inside"]="全員が中に入", ["everyone is in"]="全員が中に入",
	["the healer is ready"]="ヒーラーの準備ができ", ["the tank is ready"]="タンクの準備ができ",
	["the tank is back"]="タンクが戻", ["the healer is back"]="ヒーラーが戻",
	["everyone is here"]="全員が揃", ["everyone is ready"]="全員の準備ができ",
	["everyone has the quest"]="全員がクエストを受け", ["the adds are dead"]="雑魚を倒し終え",
	["i get back"]="私が戻", ["im back"]="私が戻",
}
local function event(text, final)
	local stem = deadlines[text]
	if stem then
		if stem:sub(-3) == "戻" or stem:sub(-3) == "入" then return stem .. (final and "る" or "って") end
		if stem:sub(-3) == "揃" then return stem .. (final and "う" or "って") end
		return stem .. (final and "る" or "て")
	end
end

local function combined(text)
	local bare = text:gsub("^please ", ""):gsub("^pls ", "")
	local act, left, right = bare:match("^dont (.-) until (.-) and (.+)$")
	if act then
		local first, second = event(left, false), event(right, true)
		local negative = predicate(act, 4)
		if first and second and negative then return first .. second .. "まで" .. negative .. "でください" end
	end
	local stop, before = bare:match("^dont (.-) before (.+)$")
	if before then
		local limit, negative = event(before, true), predicate(stop, 4)
		if limit and negative then return limit .. "まで" .. negative .. "でください" end
	end
	local lead, request = "", text
	for prefix, jp in pairs(preconditions) do
		if text:sub(1, #prefix) == prefix then
			local rest = text:match("^,? (.+)$", #prefix+1)
			if rest then lead, request = jp .. "、", rest; break end
		end
	end
	local body = request:match("^could you (.+)$") or request:match("^can you (.+)$")
	if body then
		local a, b = body:match("^(.-) and (.+)$")
		if a then
			local task, follow = predicate(a, 2), predicate(b, 2)
			if task and follow then return lead .. task .. "、" .. follow .. "もらえますか" end
		elseif lead ~= "" then
			local task = predicate(body, 2)
			if task then return lead .. task .. "もらえますか" end
		end
	end
end


function T.ReadEnglishPattern(text, general)
	if not text:find(" ", 1, true) then return end
	return read(model.frames, text, predicate, general) or combined(text)
end
