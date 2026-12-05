-- Fish Map: group buff window (Major / Minor Expedition).
-- Shows every group member as a row and every tracked buff as a column. A cell lights up with the whole
-- seconds remaining while that member has the buff. Read-only: the game reports the buffs, we draw them.

local FMAP = FMAP
local BUFFS = FMAP.BUFFS

local POOL = 12
local MAX_COLS = 6
local FONT = "ZoFontGame"
local NAME_CHARS = 12   -- longest name shown; longer ones are cut so they never reach the buff columns
local nameW = 150
local CELL_W = 56
local ROW_H = 22
local TICK_NAME = "FMAP_BuffTick"

local tlw = nil
local rows = {}
local members = {}        -- ordered list of { tag, name, ends = { [buffId] = endTime } }
local nameToBuff = {}     -- lowercase English name -> buff key
local idToBuff = {}       -- ability ID -> buff key (seeded from data, grows as IDs are learned)
local registered = {}     -- ability IDs that already have an event filter
local lastActive = 0
local testUntil = 0
local ticking = false
local cols = {}           -- enabled buff keys in display order

local function Now()
	return GetGameTimeMilliseconds() / 1000
end

local function RefreshCols()
	local sv = FMAP.sv
	for i = #cols, 1, -1 do cols[i] = nil end
	for _, key in ipairs(FMAP.BUFF_ORDER) do
		if #cols < MAX_COLS and sv.buffEnabled[key] then cols[#cols + 1] = key end
	end
end

local function Register(id)
	if registered[id] then return end
	registered[id] = true
	local evName = "FishMapBuff" .. id
	EVENT_MANAGER:RegisterForEvent(evName, EVENT_EFFECT_CHANGED, FMAP.OnBuffEvent)
	EVENT_MANAGER:AddFilterForEvent(evName, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, id)
end

local function Learn(id, key)
	if idToBuff[id] == nil then
		idToBuff[id] = key
		FMAP.Dbg("learned buff id " .. id .. " = " .. key)
	end
	Register(id)
end

local function FindMember(tag)
	for i = 1, #members do
		if members[i].tag == tag then return members[i] end
	end
	return nil
end

-- Read one unit's buff list into its member record.
local function ScanUnit(tag)
	local m = FindMember(tag)
	if m == nil then return end
	local ends = m.ends
	for k in pairs(ends) do ends[k] = nil end
	if not DoesUnitExist(tag) then return end
	local n = GetNumBuffs(tag)
	if n == nil or n == 0 then return end
	local now = Now()
	for i = 1, n do
		local buffName, _, timeEnding, _, _, _, _, _, _, _, abilityId = GetUnitBuffInfo(tag, i)
		local key = idToBuff[abilityId]
		if key == nil and buffName ~= nil then
			key = nameToBuff[string.lower(buffName)]
			if key ~= nil then Learn(abilityId, key) end
		end
		if key ~= nil and timeEnding ~= nil and timeEnding > now then
			local cur = ends[key]
			if cur == nil or timeEnding > cur then ends[key] = timeEnding end
		end
	end
end

function FMAP.OnBuffEvent(_, _, _, _, unitTag)
	if not FMAP.IsTrackedTag(unitTag) then return end
	ScanUnit(unitTag)
	FMAP.BuffWake()
end

local function Rebuild()
	local old = {}
	for i = 1, #members do old[members[i].tag] = members[i] end
	local list = {}
	local size = GetGroupSize()
	if size == nil or size == 0 then
		list[1] = { tag = "player" }
	else
		for i = 1, size do
			local tag = GetGroupUnitTagByIndex(i)
			if tag ~= nil and DoesUnitExist(tag) then list[#list + 1] = { tag = tag } end
		end
	end
	local count = math.min(#list, POOL)
	for i = #members, 1, -1 do members[i] = nil end
	for i = 1, count do
		local e = list[i]
		local m = old[e.tag] or { tag = e.tag, ends = {} }
		m.name = string.sub(FMAP.UnitLabel(e.tag), 1, NAME_CHARS)
		members[i] = m
	end
end

local function AnyActive(now)
	for i = 1, #members do
		for _, key in ipairs(cols) do
			local e = members[i].ends[key]
			if e ~= nil and e > now then return true end
		end
	end
	return false
end

function FMAP.ApplyBuffLayout()
	if tlw == nil then return end
	local sv = FMAP.sv
	RefreshCols()
	nameW = math.floor(NAME_CHARS * 7.5 * (sv.textScale or 1) + 20)
	local w = nameW + CELL_W * math.max(#cols, 1)
	tlw:ClearAnchors()
	tlw:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.buffX, sv.buffY)
	tlw:SetScale(sv.buffScale)
	tlw:SetDimensions(w, (POOL + 1) * (ROW_H + 2))
	for i = 0, POOL do
		local row = rows[i]
		local y = i * (ROW_H + 2)
		row.bg:ClearAnchors()
		row.bg:SetAnchor(TOPLEFT, tlw, TOPLEFT, 0, y)
		row.bg:SetDimensions(w, ROW_H)
		row.bg:SetCenterColor(0, 0, 0, sv.bgAlpha or 0.55)
		row.name:SetScale(sv.textScale or 1)
		row.str = nil
		row.name:ClearAnchors()
		row.name:SetAnchor(LEFT, row.bg, LEFT, 6, 0)
		for c = 1, MAX_COLS do
			local cell = row.cells[c]
			cell.bg:ClearAnchors()
			cell.bg:SetAnchor(TOPLEFT, tlw, TOPLEFT, nameW + (c - 1) * CELL_W, y)
			cell.bg:SetDimensions(CELL_W - 2, ROW_H)
			cell.text:SetScale(sv.textScale or 1)
			cell.text:ClearAnchors()
			cell.text:SetAnchor(CENTER, cell.bg, CENTER, 0, 0)
			cell.shown = nil
			cell.str = nil
		end
	end
end

function FMAP.BuildBuffUI()
	if tlw ~= nil then return end
	local wm = WINDOW_MANAGER
	tlw = wm:CreateTopLevelWindow("FishMapBuffTLW")
	tlw:SetMouseEnabled(false)
	tlw:SetHidden(true)
	for i = 0, POOL do   -- row 0 is the header
		local row = { cells = {} }
		row.bg = wm:CreateControl(nil, tlw, CT_BACKDROP)
		row.bg:SetEdgeColor(0, 0, 0, 0)
		row.name = wm:CreateControl(nil, tlw, CT_LABEL)
		row.name:SetFont(FONT)
		row.name:SetColor(1, 1, 1, 1)
		for c = 1, MAX_COLS do
			local cell = {}
			cell.bg = wm:CreateControl(nil, tlw, CT_BACKDROP)
			cell.bg:SetEdgeColor(0, 0, 0, 0)
			cell.bg:SetCenterColor(0, 0, 0, 0.35)
			cell.text = wm:CreateControl(nil, tlw, CT_LABEL)
			cell.text:SetFont(FONT)
			cell.text:SetColor(1, 1, 1, 1)
			row.cells[c] = cell
		end
		rows[i] = row
	end
	FMAP.ApplyBuffLayout()
	for i = 0, POOL do
		rows[i].bg:SetHidden(true)
		rows[i].name:SetHidden(true)
		for c = 1, MAX_COLS do
			rows[i].cells[c].bg:SetHidden(true)
			rows[i].cells[c].text:SetHidden(true)
		end
	end
end

local function SetCell(cell, shown, text, r, g, b, a)
	if cell.shown ~= shown then
		cell.shown = shown
		cell.bg:SetHidden(not shown)
		cell.text:SetHidden(not shown)
	end
	if not shown then return end
	if cell.str ~= text then
		cell.text:SetText(text)
		cell.str = text
	end
	cell.bg:SetCenterColor(r, g, b, a)
end

local function SetRowShown(row, shown)
	if row.shown == shown then return end
	row.shown = shown
	row.bg:SetHidden(not shown)
	row.name:SetHidden(not shown)
	if not shown then
		for c = 1, MAX_COLS do SetCell(row.cells[c], false) end
	end
end

local function Stop()
	if ticking then
		ticking = false
		EVENT_MANAGER:UnregisterForUpdate(TICK_NAME)
	end
	if tlw ~= nil then tlw:SetHidden(true) end
	for i = 0, POOL do SetRowShown(rows[i], false) end
end

function FMAP.BuffTick()
	local sv = FMAP.sv
	local now = Now()
	if not sv.buffWindow then Stop() return end
	if AnyActive(now) then
		lastActive = now
	elseif now - lastActive > sv.buffLinger then
		Stop()
		return
	end
	tlw:SetHidden(false)

	-- Header row.
	local head = rows[0]
	SetRowShown(head, true)
	head.bg:SetCenterColor(0, 0, 0, 0.8)
	if head.str ~= "Buffs" then head.name:SetText("Buffs"); head.str = "Buffs" end
	for c = 1, MAX_COLS do
		local key = cols[c]
		if key ~= nil then
			local def = BUFFS[key]
			SetCell(head.cells[c], true, def.tag, def.color[1], def.color[2], def.color[3], 0.85)
		else
			SetCell(head.cells[c], false)
		end
	end

	for i = 1, POOL do
		local row = rows[i]
		local m = members[i]
		if m ~= nil then
			SetRowShown(row, true)
			row.bg:SetCenterColor(0, 0, 0, sv.bgAlpha or 0.55)
			if row.str ~= m.name then row.name:SetText(m.name); row.str = m.name end
			for c = 1, MAX_COLS do
				local key = cols[c]
				if key ~= nil then
					local def = BUFFS[key]
					local e = m.ends[key]
					if e ~= nil and e > now then
						SetCell(row.cells[c], true, tostring(math.ceil(e - now)),
							def.color[1], def.color[2], def.color[3], 0.85)
					else
						SetCell(row.cells[c], true, "-", 0.25, 0.25, 0.25, 0.5)
					end
				else
					SetCell(row.cells[c], false)
				end
			end
		else
			SetRowShown(row, false)
		end
	end
end

function FMAP.BuffWake()
	if tlw == nil or not FMAP.sv.buffWindow then return end
	lastActive = Now()
	if not ticking then
		ticking = true
		EVENT_MANAGER:RegisterForUpdate(TICK_NAME, 250, FMAP.BuffTick)
	end
end

-- About twice a second: refresh the roster and rescan everyone. Cheap, and it repairs missed events.
function FMAP.BuffPoll()
	if tlw == nil or not FMAP.sv.buffWindow then return end
	if Now() < testUntil then return end
	Rebuild()
	for i = 1, #members do ScanUnit(members[i].tag) end
	if AnyActive(Now()) then FMAP.BuffWake() end
end

function FMAP.InitBuffs()
	for key, def in pairs(BUFFS) do
		for _, n in ipairs(def.names) do nameToBuff[string.lower(n)] = key end
		for id in pairs(def.ids) do Learn(id, key) end
	end
	RefreshCols()
end

function FMAP.BuffReset()
	for i = #members, 1, -1 do members[i] = nil end
	Stop()
end

function FMAP.StartBuffTest()
	Rebuild()
	local now = Now()
	local fake = { "Alpha", "Bravo", "Charlie", "Delta" }
	for i = 1, #fake do
		local m = members[i]
		if m == nil then
			m = { tag = "test" .. i, ends = {} }
			members[i] = m
		end
		m.name = fake[i]
		for k in pairs(m.ends) do m.ends[k] = nil end
		if i % 2 == 1 then m.ends.MAJ_EXP = now + 12 end
		if i <= 3 then m.ends.MIN_EXP = now + 18 + i end
	end
	testUntil = now + 20
	FMAP.BuffWake()
end
