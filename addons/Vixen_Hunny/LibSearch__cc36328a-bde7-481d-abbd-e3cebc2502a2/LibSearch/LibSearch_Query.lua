-- LibSearch_Query.lua
-- The short way to search one saved variable, or any other table:
--
--   local results, total, err = LibSearch(SV, "query")
--
-- Finds the entries whose key or value is similar to the query, best first.
-- Nothing has to be set up or indexed: the table is read as it is now.

local L = LibSearch
local Text = L.Text

local MAX_TEXT = 2000 -- only the start of a longer value is searched

-- The table ZO_SavedVars:New...() returns is a wrapper: the data is behind its
-- metatable, where next() does not see it. Returns the table with the data,
-- or nil and what is wrong.
local function DataOf(source)
	if type(source) == "string" then
		local name = source
		source = rawget(_G, name)
		if type(source) ~= "table" then
			return nil, "there is no saved variable named '" .. name .. "'"
		end
	end
	if type(source) ~= "table" then
		return nil, "expected a saved variable or its name, got " .. type(source)
	end
	local meta = getmetatable(source)
	if type(meta) ~= "table" then return source end
	-- __index alone can also mean default values on an ordinary table, so that
	-- counts as a wrapper only when the table itself is empty
	if meta.__newindex ~= nil or next(source) == nil then
		if type(meta.__index) == "table" then return meta.__index end
		if meta.__index ~= nil then
			return nil, "this table hides its data; pass the name after ## SavedVariables: as text instead"
		end
	end
	return source
end

local function Better(a, b)
	if a.score ~= b.score then return a.score > b.score end
	if a.pathText ~= b.pathText then return a.pathText < b.pathText end
	return #a.path < #b.path
end

-- Reads every entry of root. Pause() is called after each one.
local function FindEntries(root, terms, minScore, Pause)
	local found = {}
	local limits, known = {}, {}
	for i, term in ipairs(terms) do
		limits[i] = Text.AllowedTypos(term)
		known[i] = {} -- word -> score; the same words come back all the time
	end

	-- best score of term i among the words
	local function BestScore(i, words)
		local best, scores = 0, known[i]
		for j = 1, #words do
			local word = words[j]
			local score = scores[word]
			if not score then
				score = Text.WordScore(terms[i], word, limits[i])
				scores[word] = score
			end
			if score > best then best = score end
		end
		return best
	end

	local path, open = {}, {} -- open: tables being read, so a loop ends
	local function Read(tbl, pathScores)
		open[tbl] = true
		-- a copy of the keys, as the owner may change the table meanwhile
		local keys = {}
		for key in next, tbl do keys[#keys + 1] = key end
		for _, key in ipairs(keys) do
			local value = rawget(tbl, key)
			if value ~= nil then
				local isTable = type(value) == "table"
				local words = Text.Words(L.ValueToString(key))
				local keyWords = #words
				if not isTable then
					for _, word in ipairs(Text.Words(L.ValueToString(value):sub(1, MAX_TEXT))) do
						words[#words + 1] = word
					end
				end

				-- A word of the query may also be in the path, but at least one
				-- has to be in the entry itself
				local sum, direct = 0, false
				for i = 1, #terms do
					local score = BestScore(i, words)
					if score > 0 then direct = true end
					sum = sum + math.max(score, pathScores[i])
				end
				path[#path + 1] = key
				if direct then
					local score = Text.FinalScore(sum, #terms, #words)
					if score >= minScore then
						local copy, parts = {}, {}
						for i = 1, #path do
							copy[i] = path[i]
							parts[i] = L.ValueToString(path[i])
						end
						found[#found + 1] = {
							score = score,
							key = key,
							value = isTable and L.CountEntries(value) or value,
							isTable = isTable,
							path = copy,
							pathText = table.concat(parts, " > "),
							parent = tbl,
						}
					end
				end
				Pause()
				if isTable and not open[value] then
					local inner = {}
					for i = 1, #terms do
						inner[i] = math.max(pathScores[i], keyWords > 0 and BestScore(i, words) or 0)
					end
					Read(value, inner)
				end
				path[#path] = nil
			end
		end
		open[tbl] = nil
	end

	local none = {}
	for i = 1, #terms do none[i] = 0 end
	Read(root, none)
	return found
end

-- LibSearch(source, query, options, onDone)
--   source   a saved variable: the table from ZO_SavedVars, the global table,
--            or its name as text. Any other table works too.
--   options  { limit = 50, minScore = 0.25 }, may be left out
--   onDone   function(results, total, err), may be left out. With it the work
--            is spread over frames and a handle for LibSearch.Cancel is
--            returned; without it the results are returned right away.
-- Returns results, total, err:
--   results  { { score, key, value, isTable, path, pathText, parent }, ... }
--            value is the number of entries when isTable is true.
--            parent is the table that holds the entry: parent[key] is the
--            entry itself, and changing it changes the saved variable.
--   total    number of matches; results has at most options.limit of them
--   err      what went wrong, or nil. results is empty then, never nil.
function L.Query(source, query, options, onDone)
	if type(options) == "function" then options, onDone = nil, options end
	options = options or {}
	local limit = options.limit or L.DEFAULT_LIMIT
	local minScore = options.minScore or L.MIN_SCORE

	local function Finish(found)
		table.sort(found, Better)
		local results = {}
		for i = 1, math.min(limit, #found) do results[i] = found[i] end
		return results, #found
	end

	local root, err = DataOf(source)
	local terms = Text.UniqueWords(query or "")
	if not root or #terms == 0 then
		if onDone then onDone({}, 0, err) return nil end
		return {}, 0, err
	end
	if not onDone then
		return Finish(FindEntries(root, terms, minScore, function() end))
	end

	local found
	return L.RunJob(function()
		found = FindEntries(root, terms, minScore, coroutine.yield)
	end, function(jobError)
		if jobError then onDone({}, 0, jobError) else onDone(Finish(found)) end
	end)
end

-- Makes the library itself callable
setmetatable(L, { __call = function(_, ...) return L.Query(...) end })
