-- LibSearch_Index.lua
-- A search index for an addon's own data. A query returns the most similar
-- entries, best first: exact words, beginnings and parts of words, and words
-- with a typo or two.
--
--   local index = LibSearch.CreateIndex({ fields = { "name" } })
--   index:Add(1, { name = "Fire Rune" })
--   local results = index:Search("fier rune")  -- results[1].item.name == "Fire Rune"

local L = LibSearch
local Lower = L.Lower

local abs, min, max, floor = math.abs, math.min, math.max, math.floor

L.MIN_SCORE = 0.25 -- lowest score Search returns unless told otherwise
L.DEFAULT_LIMIT = 50

---------------------------------------------------------------------------
-- Words
---------------------------------------------------------------------------
-- Lower-case words of a text. Colour codes and grammar suffixes ("Bal^M") are
-- dropped, and so is 's ("Mother's" -> "mother"). Other apostrophes join.
-- Bytes above 127 count as letters, so accented and non-Latin names stay whole.
local function Words(text)
	text = tostring(text)
	if text:find("|", 1, true) then
		text = text:gsub("|[cC]%x%x%x%x%x%x", ""):gsub("|[rR]", "")
	end
	if text:find("^", 1, true) then text = text:gsub("%^%a+", "") end
	text = Lower(text)
	if text:find("'", 1, true) then
		text = text:gsub("'s$", ""):gsub("'s([^%w\128-\255])", "%1"):gsub("'", "")
	end
	local words = {}
	for word in text:gmatch("[%w\128-\255]+") do words[#words + 1] = word end
	return words
end

local function UniqueWords(text)
	local unique, seen = {}, {}
	for _, word in ipairs(Words(text)) do
		if not seen[word] then
			seen[word] = true
			unique[#unique + 1] = word
		end
	end
	return unique
end

---------------------------------------------------------------------------
-- Similarity of two words, 0 to 1
---------------------------------------------------------------------------
-- Typos accepted in a word of this length
local function AllowedTypos(term)
	local length = #term
	if length < 3 or term:find("^%d+$") then return 0 end
	return length < 6 and 1 or 2
end

-- Number of typos between two words (a swapped pair counts as one), or nil
-- when there are more than limit
local rowA, rowB, rowC = {}, {}, {}
local function CountTypos(a, b, limit)
	local lenA, lenB = #a, #b
	local before, previous, current = rowA, rowB, rowC
	for j = 0, lenB do previous[j] = j end
	local lastA
	for i = 1, lenA do
		local byteA = a:byte(i)
		current[0] = i
		local best, lastB = i, nil
		for j = 1, lenB do
			local byteB = b:byte(j)
			local cost = previous[j - 1] + (byteA == byteB and 0 or 1)
			if previous[j] + 1 < cost then cost = previous[j] + 1 end
			if current[j - 1] + 1 < cost then cost = current[j - 1] + 1 end
			if byteA == lastB and byteB == lastA and before[j - 2] + 1 < cost then
				cost = before[j - 2] + 1
			end
			current[j] = cost
			if cost < best then best = cost end
			lastB = byteB
		end
		if best > limit then return nil end
		lastA = byteA
		before, previous, current = previous, current, before
	end
	local typos = previous[lenB]
	return typos <= limit and typos or nil
end

-- Words with typos must still share their first or last letter. The index
-- relies on that to look at few words.
local function TypoScore(term, word, limit)
	local lenT, lenW = #term, #word
	if limit == 0 or abs(lenT - lenW) > limit then return 0 end
	if term:byte(1) ~= word:byte(1) and term:byte(-1) ~= word:byte(-1) then return 0 end
	local typos = CountTypos(term, word, limit)
	return typos and 0.75 * (1 - typos / max(lenT, lenW)) or 0
end

local function ContainScore(term, word, position)
	if #term == #word then return 1 end
	if position == 1 then return 0.8 + 0.15 * #term / #word end
	return #term > 1 and 0.6 + 0.15 * #term / #word or 0
end

local function WordScore(term, word, limit)
	local position = word:find(term, 1, true)
	if position then return ContainScore(term, word, position) end
	return TypoScore(term, word, limit)
end

-- A full match of a short name ranks above the same words in a longer one
local function FinalScore(sum, termCount, wordCount)
	return sum / termCount * (0.9 + 0.1 * min(1, termCount / wordCount))
end

-- True when a word of the text is spelled almost like the term
function L.HasSimilarWord(text, term)
	local limit = AllowedTypos(term)
	if limit == 0 then return false end
	for word in text:gmatch("[%w\128-\255]+") do
		if TypoScore(term, word, limit) > 0 then return true end
	end
	return false
end

-- For LibSearch_Query.lua
L.Text = {
	Words = Words, UniqueWords = UniqueWords, AllowedTypos = AllowedTypos,
	WordScore = WordScore, FinalScore = FinalScore,
}

-- How similar a text is to a query, 0 to 1. The same score index:Search gives
-- an index with one field, without an index. For many texts use an index.
local lastQuery, lastTerms
function L.Similarity(query, text)
	if query == nil or text == nil then return 0 end
	if query ~= lastQuery then lastQuery, lastTerms = query, UniqueWords(query) end
	local terms, words = lastTerms, Words(text)
	if #terms == 0 or #words == 0 then return 0 end
	local sum = 0
	for i = 1, #terms do
		local term, best = terms[i], 0
		local limit = AllowedTypos(term)
		for j = 1, #words do
			local score = WordScore(term, words[j], limit)
			if score > best then best = score end
		end
		sum = sum + best
	end
	return FinalScore(sum, #terms, #words)
end

---------------------------------------------------------------------------
-- Index
---------------------------------------------------------------------------
local Index = {}
Index.__index = Index

-- options.fields  names of the item fields to search: { "name", { "note", weight = 0.5 } }
--                 Not needed when the items are plain strings.
-- options.text    or a function(item) that returns the text to search
function L.CreateIndex(options)
	options = options or {}
	local index = setmetatable({ fields = {}, textOf = options.text }, Index)
	for i, field in ipairs(options.fields or {}) do
		if type(field) == "table" then
			index.fields[i] = { name = field[1], weight = field.weight or 1 }
		else
			index.fields[i] = { name = field, weight = 1 }
		end
	end
	index:Clear()
	return index
end

function Index:Clear()
	self.entries = {}   -- slot -> { id, item, wordCount, sortText }, false when removed
	self.slots = {}     -- id -> slot
	self.count = 0
	self.words = {}     -- word number -> word
	self.wordNumber = {}
	self.postings = {}  -- word number -> { slot, weight, slot, weight, ... }
	self.byFirst, self.byLast = {}, {} -- first / last byte -> length -> word numbers
	self.wordText = nil -- all words in one string, made by the next search
end

function Index:Count()
	return self.count
end

function Index:Get(id)
	local slot = self.slots[id]
	return slot and self.entries[slot].item or nil
end

local function AddToBucket(buckets, byte, length, number)
	local lengths = buckets[byte]
	if not lengths then lengths = {}; buckets[byte] = lengths end
	local bucket = lengths[length]
	if not bucket then bucket = {}; lengths[length] = bucket end
	bucket[#bucket + 1] = number
end

function Index:AddWords(text, weight, weights)
	local words = Words(text)
	for _, word in ipairs(words) do
		local number = self.wordNumber[word]
		if not number then
			number = #self.words + 1
			self.words[number] = word
			self.wordNumber[word] = number
			self.postings[number] = {}
			AddToBucket(self.byFirst, word:byte(1), #word, number)
			AddToBucket(self.byLast, word:byte(-1), #word, number)
			self.wordText = nil
		end
		if weight > (weights[number] or 0) then weights[number] = weight end
	end
	return #words
end

-- Adds an entry, or replaces the one with the same id. The text is read now:
-- call Add again after changing the item.
function Index:Add(id, item)
	assert(id ~= nil and item ~= nil, "LibSearch: index:Add(id, item) needs both")
	self:Remove(id)
	local weights, wordCount, sortText = {}, 0, nil
	if self.textOf or type(item) ~= "table" then
		sortText = self.textOf and self.textOf(item) or item
		wordCount = self:AddWords(sortText or "", 1, weights)
	else
		for _, field in ipairs(self.fields) do
			local text = item[field.name]
			if text ~= nil then
				local count = self:AddWords(text, field.weight, weights)
				if not sortText then sortText, wordCount = text, count end
			end
		end
	end
	local slot = #self.entries + 1
	self.entries[slot] = { id = id, item = item, wordCount = max(1, wordCount), sortText = Lower(tostring(sortText or "")) }
	self.slots[id] = slot
	self.count = self.count + 1
	for number, weight in pairs(weights) do
		local list = self.postings[number]
		list[#list + 1] = slot
		list[#list + 1] = weight
	end
end

-- Adds every id = item pair of a table, spread over frames so a large list
-- does not freeze the game. onDone(errorText or nil, elapsedMs) is optional.
-- Returns a handle for LibSearch.Cancel.
function Index:AddMany(items, onDone)
	local ids = {}
	for id in pairs(items) do ids[#ids + 1] = id end
	return L.RunJob(function()
		for _, id in ipairs(ids) do
			if items[id] ~= nil then self:Add(id, items[id]) end
			coroutine.yield()
		end
	end, onDone or function(err)
		if err then error(err, 0) end
	end)
end

-- Returns true when the id was in the index
function Index:Remove(id)
	local slot = self.slots[id]
	if not slot then return false end
	self.slots[id] = nil
	self.entries[slot] = false
	self.count = self.count - 1
	-- mostly removed entries: start over with the ones that are left
	if #self.entries > 200 and self.count < #self.entries / 2 then
		local old = self.entries
		self:Clear()
		for i = 1, #old do
			if old[i] then self:Add(old[i].id, old[i].item) end
		end
	end
	return true
end

-- All words in one string: a single find looks through them much faster than
-- a find per word.
function Index:BuildWordText()
	local starts, position = {}, 2
	for i, word in ipairs(self.words) do
		starts[i] = position
		position = position + #word + 1
	end
	self.starts = starts
	self.wordText = "\n" .. table.concat(self.words, "\n") .. "\n"
end

-- Scores of the words similar to a term: { [word number] = score }
function Index:SimilarWords(term)
	if not self.wordText then self:BuildWordText() end
	local scores = {}
	local text, starts, words = self.wordText, self.starts, self.words

	-- words that contain the term
	local needle = #term == 1 and "\n" .. term or term
	local number, from = 1, 1
	while true do
		local position = text:find(needle, from, true)
		if not position then break end
		if #term == 1 then position = position + 1 end
		local low, high = number, #starts
		while low < high do
			local middle = floor((low + high + 1) / 2)
			if starts[middle] <= position then low = middle else high = middle - 1 end
		end
		number = low
		scores[number] = ContainScore(term, words[number], position - starts[number] + 1)
		from = starts[number] + #words[number]
	end

	-- words with a typo
	local limit = AllowedTypos(term)
	if limit > 0 then
		local function Check(lengths)
			if not lengths then return end
			for length = #term - limit, #term + limit do
				local bucket = lengths[length]
				for i = 1, bucket and #bucket or 0 do
					local candidate = bucket[i]
					if scores[candidate] == nil then
						scores[candidate] = TypoScore(term, words[candidate], limit)
					end
				end
			end
		end
		Check(self.byFirst[term:byte(1)])
		Check(self.byLast[term:byte(-1)])
	end
	return scores
end

local function Better(a, b)
	if a.score ~= b.score then return a.score > b.score end
	if a.sortText ~= b.sortText then return a.sortText < b.sortText end
	return a.slot < b.slot
end

-- Most similar entries first.
--   options.limit     most results to return (50)
--   options.minScore  lowest score to return, 0 to 1 (0.25)
--   options.filter    function(item, id): return false to leave an entry out
-- Returns { { id, item, score }, ... }, total number found
function Index:Search(query, options)
	options = options or {}
	local limit = options.limit or L.DEFAULT_LIMIT
	local minScore = options.minScore or L.MIN_SCORE
	local filter = options.filter
	local entries = self.entries
	local terms = UniqueWords(query or "")
	if #terms == 0 then return {}, 0 end

	local sums = {}
	for _, term in ipairs(terms) do
		local best = {}
		for number, score in pairs(self:SimilarWords(term)) do
			if score > 0 then
				local list = self.postings[number]
				for i = 1, #list, 2 do
					local slot, value = list[i], score * list[i + 1]
					if value > (best[slot] or 0) then best[slot] = value end
				end
			end
		end
		for slot, value in pairs(best) do sums[slot] = (sums[slot] or 0) + value end
	end

	local found = {}
	for slot, sum in pairs(sums) do
		local entry = entries[slot]
		if entry then
			local score = FinalScore(sum, #terms, entry.wordCount)
			if score >= minScore and (not filter or filter(entry.item, entry.id) ~= false) then
				found[#found + 1] = { slot = slot, score = score, sortText = entry.sortText }
			end
		end
	end
	table.sort(found, Better)

	local results = {}
	for i = 1, min(limit, #found) do
		local entry = entries[found[i].slot]
		results[i] = { id = entry.id, item = entry.item, score = found[i].score }
	end
	return results, #found
end
