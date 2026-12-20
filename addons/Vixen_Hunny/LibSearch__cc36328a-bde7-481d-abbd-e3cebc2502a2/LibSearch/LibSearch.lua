-- LibSearch.lua
-- Library core: background jobs, and the search over saved variables.
-- LibSearch_Index.lua holds the search index for an addon's own data, and
-- LibSearch_Query.lua the short form LibSearch(SV, "query").
--
-- READ-ONLY BY DESIGN: nothing in this addon assigns to a table it inspects.
-- Tables are read with next/rawget only, so metatables (__index defaults) never
-- fire, and results hold text copies plus a key path, never the tables. Only
-- LibSearch(SV, "query") also returns the table an entry is in, for its owner.
-- The only saved variable written is LibSearch's own LibSearch_SV
-- (window position, text size and manually added names).

LibSearch = LibSearch or {}
local L = LibSearch

L.name = "LibSearch"
L.version = "1.3.0"
L.versionNumber = 10300
L.MAX_ROWS = 2000 -- matches kept per search; further matches are only counted

local FRAME_BUDGET_MS = 8

-- Saved variables whose name and layout give no hint of what they are
local KNOWN = {
	"AutoLuaCleaner", "CombatAlertsModules", "GreyskullSettings", "GroupLootHighscore_db",
	"GroupResources_Data", "IIfA_Companion", "IIfA_Data", "IIFA_DATABASE",
	"LibCharacterKnowledgeData", "LibChatMessageHistory", "LibDebugLoggerLog",
	"LibGroupBroadcast_Data", "LibGroupResources_Data", "LibSets_SV_Data",
	"LibSets_SV_DEBUG_Data", "LootLogHistory", "MP_ChestData", "MP_SavedGlobal",
	"MP_ThievesTrove", "OSIStore", "OwoSpeakDB", "OwoSpeakDBBlockedChannels",
	"SUPERSTAR", "SrendarrDB", "bugCatcherAddonDB", "shissuFramework", "shissuLUAMemory",
}

local NAME_PATTERNS = {
	"savedvar", "saved$", "_save$", "sv$", "_sv_", "_db$", "vars$", "variables$", "settings$",
}

---------------------------------------------------------------------------
-- Text helpers
---------------------------------------------------------------------------
local function Lower(text)
	return zo_strlower and zo_strlower(text) or string.lower(text)
end

function L.ValueToString(value)
	if type(value) == "number" and value == math.floor(value) and math.abs(value) < 1e15 then
		return string.format("%.0f", value)
	end
	return tostring(value)
end
L.Lower = Lower
local ToStr = L.ValueToString

-- 'one "two words"' -> { "one", "two words" } (lower case)
function L.ParseQuery(text)
	local terms = {}
	text = Lower(text or "")
	text = text:gsub('"([^"]*)"', function(phrase)
		if phrase ~= "" then terms[#terms + 1] = phrase end
		return " "
	end)
	text = text:gsub('"', " ")
	for word in text:gmatch("%S+") do terms[#terms + 1] = word end
	return terms
end

-- Numbers first, then text
local function KeyLess(a, b)
	local na, nb = type(a) == "number", type(b) == "number"
	if na and nb then return a < b end
	if na ~= nb then return na end
	return tostring(a) < tostring(b)
end

function L.SortedKeys(tbl)
	local keys = {}
	for key in next, tbl do keys[#keys + 1] = key end
	table.sort(keys, KeyLess)
	return keys
end

function L.CountEntries(tbl)
	local n = 0
	for _ in next, tbl do n = n + 1 end
	return n
end

---------------------------------------------------------------------------
-- Background jobs
-- Every search is its own job, so addons never cancel each other's work. All
-- jobs share one time budget per frame and take turns.
---------------------------------------------------------------------------
local jobs = {}
local UPDATE_NAME = "LibSearch_Jobs"

local function StopUpdatesWhenIdle()
	if #jobs == 0 then EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME) end
end

-- Stops a job. Its callbacks are not called any more.
-- Returns true when the job was still running.
function L.Cancel(job)
	for i = 1, #jobs do
		if jobs[i] == job then
			table.remove(jobs, i)
			StopUpdatesWhenIdle()
			return true
		end
	end
	return false
end

local function RunJobs()
	local frameStart = GetGameTimeMilliseconds()
	for _ = 1, #jobs do
		local job = table.remove(jobs, 1)
		if not job then break end
		jobs[#jobs + 1] = job -- to the back, so the next job starts the next frame
		local start = GetGameTimeMilliseconds()
		local now, steps, ok, err = start, 0, true, nil
		repeat
			ok, err = coroutine.resume(job.thread)
			steps = steps + 1
			if steps % 50 == 0 then now = GetGameTimeMilliseconds() end
		until not ok or coroutine.status(job.thread) == "dead" or now - frameStart >= FRAME_BUDGET_MS
		job.elapsedMs = job.elapsedMs + GetGameTimeMilliseconds() - start
		if not ok or coroutine.status(job.thread) == "dead" then
			L.Cancel(job) -- first, so an error in the callback cannot repeat it
			job.onDone(not ok and tostring(err) or nil, job.elapsedMs)
		elseif job.onFrame then
			job.onFrame()
		end
		if GetGameTimeMilliseconds() - frameStart >= FRAME_BUDGET_MS then break end
	end
end

-- Runs work() spread over frames; it must call coroutine.yield() often.
-- onDone(errorText or nil, elapsedMs): elapsedMs counts working time only.
function L.RunJob(work, onDone, onFrame)
	local job = { thread = coroutine.create(work), onDone = onDone, onFrame = onFrame, elapsedMs = 0 }
	jobs[#jobs + 1] = job
	if #jobs == 1 then EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, 0, RunJobs) end
	return job
end

---------------------------------------------------------------------------
-- Discovery
-- The game has no function that lists saved variables and an addon cannot
-- read manifests or files, so the global tables are checked for the usual
-- layout (Default / @account / ...) and then for the usual names.
---------------------------------------------------------------------------
local function IsAccountKey(key)
	return type(key) == "string" and key:find("^[@$]%S") ~= nil
end

-- Saved variables can only hold plain data
local function IsPlainData(tbl, budget, seen)
	if getmetatable(tbl) ~= nil then return false end
	seen = seen or {}
	if seen[tbl] then return true end
	seen[tbl] = true
	for _, value in next, tbl do
		budget.left = budget.left - 1
		if budget.left <= 0 then return true end
		local kind = type(value)
		if kind == "table" then
			if not IsPlainData(value, budget, seen) then return false end
		elseif kind ~= "string" and kind ~= "number" and kind ~= "boolean" then
			return false
		end
	end
	return true
end

local function HasSavedVarsLayout(tbl)
	local checked = 0
	for key, value in next, tbl do
		checked = checked + 1
		if checked > 50 then return false end
		if type(value) == "table" then
			if IsAccountKey(key) then return true end
			if type(key) == "string" then
				if key:find("Megaserver", 1, true) then return true end
				local inner = 0
				for innerKey, innerValue in next, value do
					inner = inner + 1
					if inner > 50 then break end
					if IsAccountKey(innerKey) and type(innerValue) == "table" then return true end
				end
			end
		end
	end
	return false
end

local function HasSavedVarsName(name)
	local low = name:lower()
	if low:find("^zo_") or low:find("^si_") or low:find("default") then return false end
	for _, pattern in ipairs(NAME_PATTERNS) do
		if low:find(pattern) then return true end
	end
	return false
end

local function LooksLikeSavedVars(name, tbl)
	if not (HasSavedVarsLayout(tbl) or HasSavedVarsName(name)) then return false end
	return IsPlainData(tbl, { left = 500 })
end

local registry -- sorted array of names

local function GlobalTable(name)
	local value = rawget(_G, name)
	if type(value) == "table" then return value end
	return nil
end

-- Returns a sorted array of global names. Pass true to scan again.
function L.GetSavedVariables(rescan)
	if registry and not rescan then return registry end
	local names, seenTable = {}, {}

	local function Add(name)
		local tbl = GlobalTable(name)
		if tbl and not seenTable[tbl] then
			seenTable[tbl] = true
			names[#names + 1] = name
		end
	end

	for _, name in ipairs(KNOWN) do
		local tbl = GlobalTable(name)
		if tbl then
			local ok, plain = pcall(IsPlainData, tbl, { left = 500 })
			if ok and plain then Add(name) end
		end
	end
	for name in pairs(L.sv and L.sv.extraNames or {}) do Add(name) end

	-- plain pairs(_G) errors on the game's private functions
	local candidates = {}
	for name, value in (zo_insecurePairs or pairs)(_G) do
		if type(name) == "string" and type(value) == "table" and value ~= _G then
			local ok, result = pcall(LooksLikeSavedVars, name, value)
			if ok and result then candidates[#candidates + 1] = name end
		end
	end
	table.sort(candidates)
	for _, name in ipairs(candidates) do Add(name) end

	table.sort(names, function(a, b)
		local la, lb = a:lower(), b:lower()
		if la == lb then return a < b end
		return la < lb
	end)
	registry = names
	return names
end

-- Adds a global the scan missed. Only the name is remembered.
function L.AddName(name)
	if not GlobalTable(name) then return false end
	L.sv.extraNames[name] = true
	L.GetSavedVariables(true)
	return true
end

function L.RemoveName(name)
	if not L.sv.extraNames[name] then return false end
	L.sv.extraNames[name] = nil
	L.GetSavedVariables(true)
	return true
end

-- Follows a path of real keys from a saved variable. nil when it is gone.
function L.Resolve(name, path)
	local value = GlobalTable(name)
	for i = 1, #path do
		if type(value) ~= "table" then return nil end
		value = rawget(value, path[i])
	end
	return value
end

function L.PathToString(name, path)
	local parts = { name }
	for i = 1, #path do parts[#parts + 1] = ToStr(path[i]) end
	return table.concat(parts, " > ")
end

---------------------------------------------------------------------------
-- Search
-- Every term must match the entry or the path leading to it, and at least
-- one term must match the entry itself.
--   mode: "all" (keys and values), "keys", "values", "names"
-- With similar = true a term also matches words spelled almost like it.
---------------------------------------------------------------------------
local MAX_SIMILAR_TEXT = 300 -- longer values are only checked for exact text

local function Contains(text, term, similar)
	if text:find(term, 1, true) then return true end
	return similar and #text <= MAX_SIMILAR_TEXT and L.HasSimilarWord(text, term)
end

local function HasAll(terms, text, similar)
	for i = 1, #terms do
		if not Contains(text, terms[i], similar) then return false end
	end
	return true
end

-- frame.low is the path to the entry. Whether a term is in it is the same for
-- every entry of one table, so that is looked up once. extraPath is the part
-- of the path that differs per entry (the key, when only values are searched).
local function EntryMatches(terms, entryText, frame, extraPath, similar)
	local direct = false
	for i = 1, #terms do
		local term = terms[i]
		if Contains(entryText, term, similar) then
			direct = true
		else
			local inPath = frame.hits[i]
			if inPath == nil then
				inPath = Contains(frame.low, term, similar)
				frame.hits[i] = inPath
			end
			if not inPath and not (extraPath and Contains(frame.low .. " > " .. extraPath, term, similar)) then
				return false
			end
		end
	end
	return direct
end

-- L.Search(query, mode, onDone, onProgress) or L.Search(query, options, onDone, onProgress)
--   options = { mode = "all", similar = false, names = { "SomeAddon_SV" }, maxRows = 2000 }
--   names limits the search to those saved variables.
-- onDone(result):
--   result.groups = { { name, nameHit, count, rows = { { path, key, isTable, value } } } }
--   result.total, result.shown, result.entries, result.elapsedMs, result.error
--   (value is the number of entries when isTable is true)
-- onProgress(done, total) is optional. Work is spread over frames.
-- Returns a handle for L.Cancel.
function L.Search(query, options, onDone, onProgress)
	if type(options) ~= "table" then options = { mode = options } end
	local mode = options.mode or "all"
	local similar = options.similar == true
	local maxRows = options.maxRows or L.MAX_ROWS
	local terms = L.ParseQuery(query)
	local names = options.names or L.GetSavedVariables()
	local result = { groups = {}, total = 0, shown = 0, entries = 0, elapsedMs = 0, query = query }
	if #terms == 0 then
		onDone(result)
		return nil
	end

	local function SearchOne(name)
		local lowName = Lower(name)
		local group = { name = name, count = 0, rows = {} }
		group.nameHit = (mode == "all" or mode == "names") and HasAll(terms, lowName, similar)
		local root = GlobalTable(name)

		if root and mode ~= "names" then
			local seen = { [root] = true }
			local stack = { { tbl = root, keys = L.SortedKeys(root), i = 0, low = lowName, hits = {} } }
			while #stack > 0 do
				local frame = stack[#stack]
				frame.i = frame.i + 1
				local key = frame.keys[frame.i]
				if key == nil then
					stack[#stack] = nil
				else
					-- the owner may have changed the table between frames
					local value = rawget(frame.tbl, key)
					if value ~= nil then
						result.entries = result.entries + 1
						local isTable = type(value) == "table"
						local lowKey = Lower(ToStr(key))
						local matched
						if mode == "keys" or (isTable and mode == "all") then
							matched = EntryMatches(terms, lowKey, frame, nil, similar)
						elseif mode == "values" then
							matched = not isTable and EntryMatches(terms, Lower(ToStr(value)), frame, lowKey, similar)
						else
							matched = EntryMatches(terms, lowKey .. " = " .. Lower(ToStr(value)), frame, nil, similar)
						end
						if matched then
							group.count = group.count + 1
							result.total = result.total + 1
							if result.shown < maxRows then
								result.shown = result.shown + 1
								local path = {}
								for depth = 2, #stack do path[#path + 1] = stack[depth].key end
								path[#path + 1] = key
								group.rows[#group.rows + 1] = {
									path = path,
									key = key,
									isTable = isTable,
									value = isTable and L.CountEntries(value) or value,
								}
							end
						end
						if isTable and not seen[value] then
							seen[value] = true
							stack[#stack + 1] = {
								tbl = value, key = key, keys = L.SortedKeys(value), i = 0,
								low = frame.low .. " > " .. lowKey, hits = {},
							}
						end
					end
					coroutine.yield()
				end
			end
		end
		if group.nameHit or group.count > 0 then
			result.groups[#result.groups + 1] = group
		end
	end

	local done = 0
	return L.RunJob(function()
		for i = 1, #names do
			SearchOne(names[i])
			done = i
		end
	end, function(err, elapsedMs)
		result.error, result.elapsedMs = err, elapsedMs
		onDone(result)
	end, onProgress and function() onProgress(done, #names) end)
end

---------------------------------------------------------------------------
-- Load
---------------------------------------------------------------------------
local function Print(text)
	d("|c4FC3F7LibSearch:|r " .. text)
end

local function Trim(text)
	return (text or ""):match("^%s*(.-)%s*$")
end

EVENT_MANAGER:RegisterForEvent(L.name, EVENT_ADD_ON_LOADED, function(_, addonName)
	if addonName ~= L.name then return end
	EVENT_MANAGER:UnregisterForEvent(L.name, EVENT_ADD_ON_LOADED)

	L.sv = ZO_SavedVars:NewAccountWide("LibSearch_SV", 1, nil, { extraNames = {} })
	ZO_CreateStringId("SI_BINDING_NAME_LIBSEARCH_TOGGLE", "Toggle saved variable search")
	L.UI.Init()

	local function Open(text)
		text = Trim(text)
		if text == "" then L.UI.Toggle() else L.UI.Show(text) end
	end
	SLASH_COMMANDS["/libsearch"] = Open
	SLASH_COMMANDS["/svs"] = Open
	SLASH_COMMANDS["/svsize"] = function(text)
		if not tonumber(text) then
			Print("Usage: /svsize 1.2 (0.6 to 2.5)")
		else
			Print("Text size " .. L.UI.SetScale(text))
		end
	end
	SLASH_COMMANDS["/svsadd"] = function(text)
		local name = Trim(text)
		if name == "" then
			Print("Usage: /svsadd GlobalName (the name after ## SavedVariables: in the addon's manifest)")
		elseif L.AddName(name) then
			Print(name .. " added to the list.")
			L.UI.Refresh()
		else
			Print("No loaded saved variable is named '" .. name .. "'. Names are case sensitive.")
		end
	end
	SLASH_COMMANDS["/svsremove"] = function(text)
		local name = Trim(text)
		if L.RemoveName(name) then
			Print(name .. " removed from your added names. Its data was not touched.")
			L.UI.Refresh()
		else
			Print("'" .. name .. "' is not one of your added names.")
		end
	end
end)
