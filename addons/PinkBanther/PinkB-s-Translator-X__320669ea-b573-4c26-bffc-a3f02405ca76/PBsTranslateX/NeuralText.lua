-- PB's Translate X: text in and out of the neural model (see Neural.lua).
--
-- Names, links, game terms and numbers never reach the model. Each becomes a marker the model
-- carries through to the right place in the Japanese sentence, and the marker is then replaced
-- with the player's name, the original link, the dictionary's own word for the keep or the
-- dungeon, or the number. The model decides grammar and word choice; it cannot misspell a keep.

local T = PBsTranslateX
local N = T.Neural

local byte, sub, find, gsub, match, lower = string.byte, string.sub, string.find, string.gsub, string.match, T.Lower
local concat, exp = table.concat, math.exp
local LIMIT = { P = 3, I = 4, N = 3, ["#"] = 6 }
local OPEN, CLOSE = "\226\159\166", "\226\159\167"          -- ⟦ ⟧
local MARKER = OPEN .. "([PIN#]%d)" .. CLOSE

-- ---- pieces ---------------------------------------------------------------------------
-- The source vocabulary is a table piece -> { id, score }; a word is cut into the pieces with
-- the best total score (Viterbi), the way SentencePiece does it.
local SPACE = "\226\150\129"                                 -- ▁

local function CutWord(vocab, word, out)
	local n = #word
	local best, from, piece = { [0] = 0 }, {}, {}
	for finish = 1, n do
		local top
		for start = math.max(0, finish - vocab.longest), finish - 1 do
			local base = best[start]
			if base then
				local id = vocab.id[sub(word, start + 1, finish)]
				if id then
					local score = base + vocab.score[id]
					if not top or score > top then top = score; from[finish] = start; piece[finish] = id end
				end
			end
		end
		-- a character the model has never seen: skip it at a price
		if not top and best[finish - 1] and (finish == n or byte(word, finish + 1) < 128 or byte(word, finish + 1) >= 192) then
			local start = finish - 1
			while start > 0 and byte(word, start + 1) >= 128 and byte(word, start + 1) < 192 do start = start - 1 end
			top = (best[start] or -1e6) - 30
			from[finish], piece[finish] = start, vocab.unk
		end
		best[finish] = top
	end
	local cut, at = {}, n
	while at > 0 and from[at] do cut[#cut + 1] = piece[at]; at = from[at] end
	for i = #cut, 1, -1 do out[#out + 1] = cut[i] end
end

-- ---- masking --------------------------------------------------------------------------
local function NewMasks()
	local masks = { count = {}, value = {} }
	-- markers the translation dropped (or repeated): the line is not to be trusted then
	function masks.Missing(japanese)
		local seen, wrong = {}, 0
		for name in string.gmatch(japanese, MARKER) do seen[name] = (seen[name] or 0) + 1 end
		for name in pairs(masks.value) do if not seen[name] then wrong = wrong + 1 end end
		return wrong
	end
	function masks.Add(kind, value, key)
		key = kind .. (key or value)
		if masks[key] then return masks[key] end
		local n = (masks.count[kind] or 0) + 1
		if n > LIMIT[kind] then return nil end
		masks.count[kind] = n
		local name = kind .. n
		masks.value[name] = value
		masks[key] = OPEN .. name .. CLOSE
		return masks[key]
	end
	return masks
end

local VALUE_OF = { k = 1e3, m = 1e6, mil = 1e6 }

-- "12k" -> 1.2万, "250k" -> 25万, "3" -> 3, "1,500" -> 1500
local function ShowNumber(digits, unit)
	local plain = gsub(digits, ",", "")
	local value = tonumber(plain)
	if not value or not unit or unit == "" then return digits end
	value = value * VALUE_OF[lower(unit)]
	local function Trim(v)
		local s = gsub(gsub(string.format("%.2f", v), "0+$", ""), "%.$", "")
		return s
	end
	if value >= 1e8 then return Trim(value / 1e8) .. "億" end
	if value >= 1e4 then return Trim(value / 1e4) .. "万" end
	return Trim(value)
end

-- In Cyrodiil these are keeps wherever they stand, unless the word in front makes them a thing
-- ("the car", "my fare"). Outside, and for the rest of the vague names, the neighbours decide.
local OURS, THING = {}, {}
for word in ("brin carm car fare bm blk crops farr nike bb"):gmatch("%a+") do OURS[word] = true end
for word in ("the a an my your ur his her their our this that new bus taxi"):gmatch("%a+") do THING[word] = true end

-- Cuts text into words and separators, looks the longest term up at each word.
local function MaskTerms(text, masks)
	local terms = T.NeuralTerms
	local cyrodiil = T.cyrodiilPriority
	local words, n = {}, 0
	-- a word may hold + ' and digits: vcr+3, coh2, mora's
	local at = 1
	while at <= #text do
		local a, b = find(text, "^[A-Za-z0-9][A-Za-z0-9'+%-]*", at)
		if not a then
			local m1, m2 = find(text, "^" .. MARKER, at)
			if m1 then a, b = m1, m2 else a, b = find(text, "^[^A-Za-z0-9\226]+", at) end
			if not a then a, b = at, at end
			n = n + 1; words[n] = { sep = sub(text, a, b) }
		else
			n = n + 1; words[n] = { word = sub(text, a, b) }
		end
		at = b + 1
	end
	local out, i = {}, 1
	while i <= n do
		local w = words[i]
		local done
		if w.word then
			local longest = terms.starts[lower(match(w.word, "^[A-Za-z0-9]+"))] or 0
			local user = T.NeuralUserStarts and T.NeuralUserStarts[lower(w.word)] or 0
			for len = math.max(longest, user), 1, -1 do
				local last, key, count, j = nil, {}, 0, i
				while j <= n and count < len do
					if words[j].word then
						key[#key + 1] = lower(words[j].word); count = count + 1; last = j
					elseif words[j].sep ~= " " then break end
					j = j + 1
				end
				if count == len then
					local name = concat(key, " ")
					local own = T.NeuralUserTerms and T.NeuralUserTerms[name]
					local place, item = terms.P[name], terms.I[name]
					if terms.vague[name] and not own then
						-- an everyday word that is also a keep's nickname ("ash", "king", "fare")
						local prev = i > 2 and words[i - 2].word and lower(words[i - 2].word) or ""
						local after = words[last + 1] and words[last + 1].sep == " " and words[last + 2] and words[last + 2].word
						local ours = OURS[name] and not (THING[prev] and name ~= "brin" and name ~= "carm" and name ~= "bm") and not (name == "bb" and i == 1)
						if not (cyrodiil and place and (ours or terms.before[prev] or after and terms.after and terms.after[lower(after)]
							or terms.alone and terms.alone[name] and (n == 1 or n == 2 and words[2].sep and find(words[2].sep, "^%?")
								or terms.near and (terms.near[prev] or prev ~= "the" and prev ~= "a" and prev ~= "my" and prev ~= "your" and after and (terms.near[lower(after)] or find(after, "^%d+$")))))) then place = nil end
						item = nil
					end
					if name == "crops" and place and i > 2 and find(out[#out - 1] or "", "^\226\159\166P") then
						out[#out + 1] = "farm"
						i, done = last + 1, true
						break
					end
					local mark
					if own then mark = masks.Add("I", own, name)
					elseif place then mark = masks.Add("P", place)
					elseif item then mark = masks.Add("I", item) end
					if mark then
						out[#out + 1] = mark
						i, done = last + 1, true
						break
					end
				end
			end
		end
		if not done then out[#out + 1] = w.word or w.sep; i = i + 1 end
	end
	return concat(out)
end

-- "12m" is twelve minutes unless the line talks about money or damage.
local MONEY = {}
for word in ("wtb wts wtt sold bought gold each ea worth obo ap gp dps parse stack mil"):gmatch("%a+") do MONEY[word] = true end
local function Minutes(text)
	for word in string.gmatch(lower(text), "[a-z]+") do
		if MONEY[word] or find(word, "^sell") or find(word, "^buy") or find(word, "^offer") or find(word, "^price")
			or find(word, "^cost") or find(word, "^pay") then return text end
	end
	return (gsub(" " .. text .. " ", "([^A-Za-z0-9.,$])(%d%d?)[mM]%f[^A-Za-z0-9]", "%1%2 min"):gsub("^ ", ""):gsub(" $", ""))
end

local function MaskNumbers(text, masks)
	local ok = true
	text = Minutes(text)
	local out, at = {}, 1
	while true do
		local a, b = find(text, "%d[%d.,]*", at)
		if not a then break end
		while b > a and find(sub(text, b, b), "[.,]") do b = b - 1 end
		local before = a > 1 and sub(text, a - 1, a - 1) or " "
		if sub(text, math.max(1, a - 4), a - 1):find(OPEN) then
			-- the digit inside a marker
			out[#out + 1] = sub(text, at, b)
		elseif find(before, "[A-Za-z]") then
			-- "h1", "lf2m", "rank5": part of a word
			out[#out + 1] = sub(text, at, b)
		else
			local digits, unit, gap = sub(text, a, b), "", 0
			local tail = lower(sub(text, b + 1, b + 4))
			if find(tail, "^mil%f[^a-z]") then unit = "mil"
			elseif find(lower(sub(text, b + 1, b + 8)), "^ mil%f[^a-z]") or find(lower(sub(text, b + 1, b + 9)), "^ million%f[^a-z]") then
				unit, gap = "mil", find(lower(sub(text, b + 1, b + 9)), "^ million") and 5 or 1
			elseif find(tail, "^[km]%f[^A-Za-z0-9]") or find(tail, "^[km]$") then unit = sub(tail, 1, 1) end
			local shown = ShowNumber(digits, unit)
			local mark = masks.Add("#", shown)
			if not mark then ok = false; break end
			out[#out + 1] = sub(text, at, a - 1) .. mark
			b = b + #unit + gap
		end
		at = b + 1
	end
	if not ok then return nil end
	out[#out + 1] = sub(text, at)
	return concat(out)
end

-- What the model was trained to read: lower case, plain quotes, no long runs of a character.
local function Plain(text)
	text = gsub(text, "\226\128[\152\153]", "'")
	text = gsub(text, "\226\128[\156\157]", "")
	text = gsub(text, "\226\128\166", "..")
	text = gsub(text, "\"", "")
	text = gsub(text, "[\1-\31]", " ")
	text = lower(text)
	-- "goooo" -> "goo" (Lua has no repetition of a back reference)
	local again
	repeat text, again = gsub(text, "([a-z])%1%1", "%1%1") until again == 0
	text = gsub(text, "%.%.+", "..")
	text = gsub(text, "!+", "!")
	text = gsub(text, "%?[?!]+", "?")
	text = gsub(text, "!%?", "?")
	text = gsub(text, " +", " ")
	return match(text, "^ ?(.-) ?$")
end

-- The ids the encoder reads, and what each marker stands for; nil when the line does not fit.
function N.Prepare(text)
	local masks = NewMasks()
	local full
	local function Keep(value)
		local mark = masks.Add("N", value)
		if not mark then full = true; return value end
		return mark
	end
	-- links, colours and textures first: their insides are not prose
	text = gsub(text, "|H%d+:([A-Za-z]+)[^|]*|h([^|]*)|h", function(kind, label)
		return nil
	end)
	text = gsub(text, "|H.-|h.-|h", function(link)
		local mark = masks.Add("I", link)
		if not mark then full = true; return "" end
		return mark
	end)
	text = gsub(gsub(text, "|[cC]%x%x%x%x%x%x", ""), "|r", "")
	text = gsub(text, "|[tT].-|[tT]", "")
	if T.PlayerNames then text = T.PlayerNames.Mask(text, "chat", Keep) end
	text = gsub(text, "[Hh][Tt][Tt][Pp][Ss]?://[^ ]+", Keep)
	if full then return nil end
	if T.KeepShorthand then text = N.Shorthand(T.KeepShorthand(text)) end
	text = MaskTerms(text, masks)
	text = MaskNumbers(text, masks)
	if not text then return nil end
	-- lower-case everything except the markers
	local pieces, at = {}, 1
	while true do
		local a, b = find(text, MARKER, at)
		if not a then break end
		pieces[#pieces + 1] = Plain(sub(text, at, a - 1))
		pieces[#pieces + 1] = sub(text, a, b)
		at = b + 1
	end
	pieces[#pieces + 1] = Plain(sub(text, at))
	return pieces, masks, concat(pieces, " ")
end

function N.Ids(vocab, pieces)
	local ids = {}
	for _, part in ipairs(pieces) do
		if part and part ~= "" then
			if vocab.id[part] and find(part, OPEN, 1, true) then
				ids[#ids + 1] = vocab.id[part]
			else
				for word in string.gmatch(part, "[^ ]+") do CutWord(vocab, SPACE .. word, ids) end
			end
		end
	end
	ids[#ids + 1] = vocab.eos
	return ids
end

function N.Restore(japanese, masks)
	return (gsub(japanese, MARKER, function(name) return masks.value[name] or "" end))
end

local Linear = N.Linear
local function Tick(cost) return N.Tick(cost) end

-- ---- whole lines ----------------------------------------------------------------------
-- Which output words this sentence may use: the always-allowed ones and, for each source
-- piece, the words it was seen translated to.
local function Shortlist(vocab, ids)
	local list, seen = {}, {}
	local function Take(text)
		for i = 1, #text, 2 do
			local id = (byte(text, i) - 35) * 91 + (byte(text, i + 1) - 35)
			if not seen[id] then seen[id] = true; list[#list + 1] = id end
		end
	end
	Take(vocab.always)
	for _, id in ipairs(ids) do
		if not seen["s" .. id] then seen["s" .. id] = true; Take(vocab.lexical[id + 1] or "") end
	end
	return list
end

-- A small model that loses its thread says the same thing twice: "enemies hold the enemies".
-- True when a stretch of four or more characters, two of them kanji or katakana, comes back.
local function Stutters(text)
	text = gsub(gsub(text, MARKER, " "), SPACE, " ")
	local chars = {}
	for c in string.gmatch(text, "[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = c end
	local seen = {}
	for i = 1, #chars - 3 do
		local heavy, broken = 0, false
		for j = i, i + 3 do
			local c = chars[j]
			if c == " " or c == "、" or c == "。" or c == "？" or c == "！" then broken = true break end
			local lead, second = byte(c, 1, 2)
			-- kanji E4..E9; katakana E3 82 A1 .. E3 83 BA
			if lead >= 228 and lead <= 233 or lead == 227 and (second == 131 or second == 130 and byte(c, 3) >= 161) then
				heavy = heavy + 1
			end
		end
		if not broken and heavy >= 2 then
			local key = concat(chars, "", i, i + 3)
			if seen[key] and i - seen[key] >= 4 then return true end
			seen[key] = seen[key] or i
		end
	end
	return false
end
N.Stutters = Stutters

-- Does the English itself name something twice?
local function Repeats(plain)
	local seen = {}
	for word in string.gmatch(plain, "[a-z]+") do
		if #word > 3 then
			if seen[word] then return true end
			seen[word] = true
		end
	end
	return false
end

-- Beam search. Returns the best output ids and its average log-probability. `need` holds the
-- output ids of the markers (names, numbers) in the sentence: each is used exactly once, and a
-- translation that has them all is preferred to a likelier one that lost one. `bad` tells a
-- garbled translation, which is only taken when the search finds no other.
local function Search(model, memory, choices, limit, width, need, marker, bad)
	local beams = { { ids = {}, last = 1, sum = 0, state = {} } }
	local finished, eos = nil, 2
	local list, scores = choices.ids, {}
	local function Missing(ids)
		local have, missing = {}, 0
		for _, id in ipairs(ids) do have[id] = true end
		for id in pairs(need) do if not have[id] then missing = missing + 1 end end
		return missing
	end
	local function Allowed(id, ids)
		if not marker[id] then return true end
		if not need[id] then return false end
		for _, used in ipairs(ids) do if used == id then return false end end
		return true
	end
	for t = 1, limit do
		local pool = {}
		for _, beam in ipairs(beams) do
			local x = N.Step(model, memory, beam.state, beam.last, t)
			Linear(choices, x, scores)
			local top = -math.huge
			for i = 1, #list do if scores[i] > top then top = scores[i] end end
			local sum = 0
			for i = 1, #list do sum = sum + exp(scores[i] - top) end
			local logsum = top + math.log(sum)
			-- the few best continuations of this beam
			local taken = 0
			for _ = 1, width + 6 do
				local best, at = -math.huge, nil
				for i = 1, #list do if scores[i] > best then best, at = scores[i], i end end
				if not at then break end
				local id = list[at]
				scores[at] = -math.huge
				if id == list[#list] then for i = 1, #list do if list[i] == id then scores[i] = -math.huge end end end
				if Allowed(id, beam.ids) then
					pool[#pool + 1] = { from = beam, id = id, sum = beam.sum + best - logsum }
					taken = taken + 1
					if taken == width then break end
				end
			end
			Tick(#list)
		end
		table.sort(pool, function(a, b) return a.sum > b.sum end)
		local nextBeams, used = {}, {}
		for _, p in ipairs(pool) do
			if #nextBeams >= width then break end
			if p.id == eos then
				local average, missing = p.sum / t, Missing(p.from.ids)
				if bad and bad(p.from.ids) then missing = missing + 0.5 end
				if not finished or missing < finished.missing or missing == finished.missing and average > finished.average then
					finished = { ids = p.from.ids, average = average, missing = missing }
				end
				if #nextBeams == 0 and missing == 0 then return finished.ids, finished.average end
			else
				local ids = {}
				for i, id in ipairs(p.from.ids) do ids[i] = id end
				ids[t] = p.id
				local state = p.from.state
				if used[state] then
					local copy = {}
					for l, s in ipairs(state) do
						local k, v = {}, {}
						for i = 1, t do k[i], v[i] = s.k[i], s.v[i] end
						copy[l] = { k = k, v = v }
					end
					state = copy
				end
				used[state] = true
				nextBeams[#nextBeams + 1] = { ids = ids, last = p.id, sum = p.sum, state = state }
			end
		end
		beams = nextBeams
		if not beams[1] then break end
		if finished and finished.missing == 0 and beams[1].sum / t < finished.average then break end
	end
	if finished then return finished.ids, finished.average end
	return beams[1] and beams[1].ids, beams[1] and beams[1].sum / limit - 1 or -99
end

local function One(text, width)
	local model, vocab = N.Load(), N.LoadVocab()
	if not model or not vocab then return nil, "no model" end
	local pieces, masks, plain = N.Prepare(text)
	if not pieces then return nil, "too many names or numbers" end
	local ids = N.Ids(vocab.source, pieces)
	if #ids > vocab.maxSource then return nil, "too long" end
	N.TakeBack()
	local memory = N.Encode(model, ids)
	local choices = N.Candidates(model, Shortlist(vocab, ids))
	local need = {}
	for name in pairs(masks.value) do need[vocab.marker[OPEN .. name .. CLOSE]] = true end
	local out, confidence = Search(model, memory, choices, math.min(vocab.maxTarget, #ids * 2 + 10), width or 1,
		need, vocab.isMarker, not Repeats(plain) and function(list)
			local parts = {}
			for i, id in ipairs(list) do parts[i] = vocab.target[id + 1] end
			return Stutters(concat(parts))
		end)
	if not out then return nil, "no output" end
	local words = {}
	for i, id in ipairs(out) do words[i] = vocab.target[id + 1] end
	local ja = concat(words)
	ja = gsub(ja, SPACE, " ")
	local missing = masks.Missing(ja)
	return N.Restore(ja, masks), confidence, missing, plain
end

-- A long line, or one that is half call and half sentence ("2 dc hitting carm, im on a healer"),
-- is easier sentence by sentence. Returns the pieces, or nil when the line is best left whole.
local MOST, LONG = 6, 13
local function Cut(text, commas)
	local parts, at, from = {}, 1, 1
	while true do
		local a, b = find(text, commas and "[%.!%?,]+[%)\"]* +" or "[%.!%?]+[%)\"]* +", from)
		if not a then break end
		local piece = sub(text, at, b)
		-- "e.g. ", "1. ", "vs. " and dots of hesitation do not end a sentence
		if find(piece, "%a%a") and not find(piece, "%.%.%.* *$") and not find(lower(piece), "%f[a-z]vs%. *$") and not find(lower(piece), "%f[a-z]mr%. *$") then
			parts[#parts + 1] = match(piece, "^ *(.-) *$"); at = b + 1
		end
		from = b + 1
	end
	local rest = match(sub(text, at), "^ *(.-) *$")
	if find(rest, "%w") then parts[#parts + 1] = rest elseif #parts > 0 then parts[#parts] = parts[#parts] .. rest end
	return parts
end

function N.Parts(text)
	if find(text, "|", 1, true) or not find(text, "[%.!%?,]+[%)\"]* ") then return nil end
	local calls = T.cyrodiilPriority and T.NeuralCalls
	if calls then
		for _, commas in ipairs({ false, true }) do
			local parts = Cut(text, commas)
			if #parts > 1 and #parts <= MOST then
				local read, any = {}, false
				for i, part in ipairs(parts) do read[i] = calls.Read(part); any = any or read[i] ~= nil end
				if any then return parts, read end
			end
		end
	end
	local _, words = gsub(text, "%S+", "")
	if words < LONG then return nil end
	local parts = Cut(text, false)
	if #parts < 2 then return nil end
	-- a crowd of short exclamations: neighbours share a turn
	while #parts > MOST do
		local best, size
		for i = 1, #parts - 1 do local n = #parts[i] + #parts[i + 1]; if not size or n < size then best, size = i, n end end
		parts[best] = parts[best] .. " " .. table.remove(parts, best + 1)
	end
	return parts, {}
end

-- English line in, Japanese line and confidence out; nil when the model has no business with it.
-- Runs inside a coroutine when N.budget is finite.
function N.Translate(text, width)
	-- ":)))" at the end came back as a lone bracket
	local bare = gsub(text, "%s+[:;=]%-?[%)%(DP]+%s*$", "")
	if find(bare, "%w") then text = bare end
	local parts, read = N.Parts(text)
	if not parts then return One(text, width) end
	local out, sum, weight, lost, plains = {}, 0, 0, 0, {}
	for i, part in ipairs(parts) do
		local ja, confidence, missing, plain = read[i], 0, 0, part
		if not ja then
			ja, confidence, missing, plain = One(part, width)
			if not ja then return nil, confidence end
			sum, weight = sum + confidence * #part, weight + #part
			lost = lost + missing
		end
		ja = gsub(ja, " +$", "")
		while sub(ja, -3) == "。" or sub(ja, -3) == "、" do ja = sub(ja, 1, -4) end
		if i < #parts and not find(ja, "[%?!]$") and sub(ja, -3) ~= "？" and sub(ja, -3) ~= "！" then ja = ja .. "。" end
		out[i], plains[i] = ja, plain
	end
	return concat(out), weight > 0 and sum / weight or 0, lost, concat(plains, " ")
end

-- The word lists arrive as text and are only cut up once, when the model is first needed.
function N.LoadVocab()
	if T.NeuralVocab then return T.NeuralVocab end
	local text = T.NeuralVocabText
	if not text then return nil end
	local vocab = { source = { id = {}, score = {}, longest = 0, unk = 1, eos = 2 }, target = {}, lexical = {}, marker = {}, isMarker = {},
		always = text.always, maxSource = text.maxSource, maxTarget = text.maxTarget }
	N.Stage("vocabulary")
	-- cut into chunks of whole lines; each chunk is dropped once it has been read
	local function Each(chunks, pattern, take)
		for i = 1, #chunks do
			for a, b in string.gmatch(chunks[i], pattern) do take(a, b) end
			chunks[i] = ""
			Tick(8000)
		end
	end
	local n = 0
	Each(text.source, "([^\n]+) (%-?[%d.]+)\n", function(piece, score)
		vocab.source.id[piece], vocab.source.score[n] = n, tonumber(score)
		if #piece > vocab.source.longest then vocab.source.longest = #piece end
		n = n + 1
	end)
	Each(text.target, "([^\n]+)\n", function(piece)
		vocab.target[#vocab.target + 1] = piece
		if find(piece, OPEN, 1, true) then
			vocab.marker[piece] = #vocab.target - 1
			vocab.isMarker[#vocab.target - 1] = true
		end
	end)
	Each(text.lexical, "([^\n]+)\n", function(list)
		vocab.lexical[#vocab.lexical + 1] = list ~= "-" and list or ""
	end)
	T.NeuralVocab, T.NeuralVocabText = vocab, nil
	return vocab
end
