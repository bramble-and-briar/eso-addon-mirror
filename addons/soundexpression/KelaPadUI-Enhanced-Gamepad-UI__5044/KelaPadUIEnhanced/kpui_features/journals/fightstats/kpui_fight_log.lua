-- KelaPadUI Fight Stats full fight log: an opt-in record of every event the
-- tally receives, saved with the fight so its numbers can be checked against
-- the raw events afterwards (`python _tools/sv_inspect.py --log <n>`).
--
-- Off by default ("Record full fight log"). While it is off, Add returns at
-- once and nothing is kept, so the tally counts as it always did.
--
-- Saved shape, kept small and safe for the saved variables:
--   * one text line per event: "<code>,<ms since the log began>,<arg>,<arg>...";
--     numbers as written by tostring, booleans as 1 or 0, nil as an empty
--     field, text with "," and ";" replaced, a table as "key=value" pairs;
--   * lines joined with ";" into chunks of at most CHUNK_BYTES, as Combat
--     Metrics does with its saved fight logs: the game cuts long saved strings,
--     and a few thousand string chunks keep the saved file far below the Lua
--     limit on constants in one loaded file;
--   * each fight's log stops at MAX_LOG_BYTES and says it was cut.
--
-- Codes: "L<n>" a LibCombat callback of type n (its arguments after the type),
-- "G" a hit on a group member, "D" a dodge, "E" a group member's effect change,
-- "S" your combat state (the game event's arguments after the event code).

local KelaPadUI = KelaPadUI

KelaPadUI.FightLog = {}

local CHUNK_BYTES = 1000
local MAX_FIELD_BYTES = 200
-- About 14 minutes of a full trial group (measured offline: ~590 KB a minute).
local MAX_LOG_BYTES = 8 * 1024 * 1024
local LOG_VERSION = 1

-- Read by the setting's help text.
KelaPadUI.FightLog.MAX_BYTES = MAX_LOG_BYTES

local recording = false
local current = nil

local function NewLog()
	return
	{
		version = LOG_VERSION,
		startMs = GetGameTimeMilliseconds(),
		events = 0, bytes = 0, truncated = false,
		chunks = {},
		pending = {}, pendingBytes = 0,
	}
end

local function Text(value)
	local text = string.gsub(value, "[,;]", "_")
	if #text > MAX_FIELD_BYTES then
		text = string.sub(text, 1, MAX_FIELD_BYTES)
	end
	return text
end

local function Scalar(value)
	local kind = type(value)
	if kind == "number" then
		return tostring(value)
	elseif kind == "boolean" then
		return value and "1" or "0"
	elseif kind == "string" then
		return Text(value)
	elseif value == nil then
		return ""
	end
	return kind
end

-- A table argument (LibCombat's group recap) as "key=value" pairs joined by
-- spaces, sorted by key; nested tables show as "table".
local function TableField(value)
	local keys = {}
	for key in pairs(value) do
		keys[#keys + 1] = tostring(key)
	end
	table.sort(keys)
	local pairsText = {}
	for index, key in ipairs(keys) do
		local item = value[key]
		if item == nil then
			item = value[tonumber(key)]
		end
		pairsText[index] = Text(key) .. "=" .. string.gsub(Scalar(item), " ", "_")
	end
	return Text(table.concat(pairsText, " "))
end

local function Field(value)
	if type(value) == "table" then
		return TableField(value)
	end
	return Scalar(value)
end

local function Flush(log)
	if log.pendingBytes > 0 then
		log.chunks[#log.chunks + 1] = table.concat(log.pending, ";")
		log.pending = {}
		log.pendingBytes = 0
	end
end

-- Adds one event. `code` names the stream; the rest are the handler's arguments
-- after the event code or callback type.
function KelaPadUI.FightLog.Add(code, ...)
	local log = current
	if not recording or not log or log.truncated then
		return
	end
	local fields = { code, tostring(GetGameTimeMilliseconds() - log.startMs) }
	for index = 1, select("#", ...) do
		fields[#fields + 1] = Field((select(index, ...)))
	end
	local line = table.concat(fields, ",")
	local size = #line + 1
	if log.bytes + size > MAX_LOG_BYTES then
		log.truncated = true
		return
	end
	if log.pendingBytes + size > CHUNK_BYTES then
		Flush(log)
	end
	log.pending[#log.pending + 1] = line
	log.pendingBytes = log.pendingBytes + size
	log.bytes = log.bytes + size
	log.events = log.events + 1
end

-- A handler that logs its call under `code`, then runs. Keep the returned
-- function: unregistering needs the same one.
function KelaPadUI.FightLog.Wrap(code, handler)
	return function(eventCode, ...)
		if recording then
			KelaPadUI.FightLog.Add(code, ...)
		end
		return handler(eventCode, ...)
	end
end

function KelaPadUI.FightLog.IsWanted()
	return KelaPadUI.GetSettingBool(KelaPadUI.Setting.SYSTEM, KelaPadUI.Setting.PANEL_FIGHT_STATS_LOG) == true
end

function KelaPadUI.FightLog.IsRecording()
	return recording
end

-- Starts a log for the next fight when the setting is on, or stops logging.
function KelaPadUI.FightLog.Start()
	recording = KelaPadUI.FightLog.IsWanted()
	current = recording and NewLog() or nil
end

function KelaPadUI.FightLog.Stop()
	recording = false
	current = nil
end

local function Finished(log)
	Flush(log)
	return
	{
		version = log.version,
		events = log.events, bytes = log.bytes, truncated = log.truncated,
		chunks = log.chunks,
	}
end

-- The log of the fight that just ended (nil when logging is off or nothing
-- was logged), and a new log for the next fight.
function KelaPadUI.FightLog.Take()
	local log = current
	KelaPadUI.FightLog.Start()
	if not log or log.events == 0 then
		return nil
	end
	return Finished(log)
end

-- Adds `from` after `into` (a battleground match keeps its fights' logs in
-- order) and returns the result. Each fight's lines keep their own times.
function KelaPadUI.FightLog.Append(into, from)
	if type(from) ~= "table" then
		return into
	end
	if type(into) ~= "table" then
		return from
	end
	if into.bytes + from.bytes > MAX_LOG_BYTES then
		into.truncated = true
		return into
	end
	-- The chunk each fight starts at, so a reader can tell the fights apart.
	into.fightStarts = into.fightStarts or { 1 }
	into.fightStarts[#into.fightStarts + 1] = #into.chunks + 1
	for _, chunk in ipairs(from.chunks) do
		into.chunks[#into.chunks + 1] = chunk
	end
	into.events = into.events + from.events
	into.bytes = into.bytes + from.bytes
	into.truncated = into.truncated or from.truncated
	return into
end
