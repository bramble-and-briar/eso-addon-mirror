-- Fish Map: on-screen bars.
-- A row pool is built once and reused. The update loop only runs while at least one timer is active.

local FMAP = FMAP
local GROUPS = FMAP.GROUPS

local POOL = 24            -- rows created up front
local LINGER = 0.4         -- seconds a bar stays at 0.0 after impact
local FONT = "ZoFontGame"  -- the font that rendered correctly in console-flow testing
local UPDATE_NAME = "FMAP_UI"

local tlw = nil
local rows = {}
local list = {}
local prevN = 0
local running = false

local function ByRemainingDesc(a, b)
	return a.rem > b.rem
end

local function ResetRowCache(row)
	row.w = nil
	row.group = nil
	row.tenth = nil
	row.name = nil
end

function FMAP.ApplyLayout()
	if tlw == nil then return end
	local sv = FMAP.sv
	local rowW, rowH = sv.rowW, sv.rowH
	local gap = 2
	tlw:ClearAnchors()
	tlw:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.x, sv.y)
	tlw:SetScale(sv.scale)
	tlw:SetDimensions(rowW, POOL * (rowH + gap))
	for i = 1, POOL do
		local row = rows[i]
		local y = (i - 1) * (rowH + gap)
		row.bg:ClearAnchors()
		row.bg:SetAnchor(TOPLEFT, tlw, TOPLEFT, 0, y)
		row.bg:SetDimensions(rowW, rowH)
		row.fill:ClearAnchors()
		row.fill:SetAnchor(TOPLEFT, tlw, TOPLEFT, 0, y)
		row.fill:SetDimensions(rowW, rowH)
		row.bg:SetCenterColor(0, 0, 0, sv.bgAlpha or 0.55)
		row.left:SetScale(sv.textScale or 1)
		row.right:SetScale(sv.textScale or 1)
		row.left:ClearAnchors()
		row.left:SetAnchor(LEFT, row.bg, LEFT, 6, 0)
		row.right:ClearAnchors()
		row.right:SetAnchor(RIGHT, row.bg, RIGHT, -6, 0)
		ResetRowCache(row)
	end
end

function FMAP.BuildUI()
	if tlw ~= nil then return end
	local wm = WINDOW_MANAGER
	tlw = wm:CreateTopLevelWindow("FishMapTLW")
	tlw:SetMouseEnabled(false)
	tlw:SetHidden(true)
	for i = 1, POOL do
		local row = {}
		row.bg = wm:CreateControl(nil, tlw, CT_BACKDROP)
		row.bg:SetCenterColor(0, 0, 0, 0.55)
		row.bg:SetEdgeColor(0, 0, 0, 0)
		row.fill = wm:CreateControl(nil, tlw, CT_BACKDROP)
		row.fill:SetCenterColor(1, 1, 1, 0.9)
		row.fill:SetEdgeColor(0, 0, 0, 0)
		row.left = wm:CreateControl(nil, tlw, CT_LABEL)
		row.left:SetFont(FONT)
		row.left:SetColor(1, 1, 1, 1)
		row.right = wm:CreateControl(nil, tlw, CT_LABEL)
		row.right:SetFont(FONT)
		row.right:SetColor(1, 1, 1, 1)
		row.shown = true
		rows[i] = row
	end
	FMAP.ApplyLayout()
	for i = 1, POOL do
		local row = rows[i]
		row.bg:SetHidden(true)
		row.fill:SetHidden(true)
		row.left:SetHidden(true)
		row.right:SetHidden(true)
		row.shown = false
	end
end

local function SetRowShown(row, shown)
	if row.shown == shown then return end
	row.shown = shown
	row.bg:SetHidden(not shown)
	row.fill:SetHidden(not shown)
	row.left:SetHidden(not shown)
	row.right:SetHidden(not shown)
end

local function Stop()
	if running then
		running = false
		EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
	end
	for i = 1, POOL do SetRowShown(rows[i], false) end
	if tlw ~= nil then tlw:SetHidden(true) end
end

function FMAP.UIUpdate()
	local sv = FMAP.sv
	local now = FMAP.Now()
	local n = 0
	for _, t in pairs(FMAP.timers) do
		if t.active then
			local rem = t.impact - now
			if rem < -LINGER then
				t.active = false
			else
				n = n + 1
				list[n] = t
				t.rem = rem
			end
		end
	end
	for i = n + 1, prevN do list[i] = nil end
	prevN = n

	if n == 0 then
		Stop()
		return
	end
	table.sort(list, ByRemainingDesc)

	local shownRows = math.min(n, math.min(sv.maxRows, POOL))
	local rowW, rowH, axis = sv.rowW, sv.rowH, sv.axis
	for i = 1, POOL do
		local row = rows[i]
		if i <= shownRows then
			local t = list[i]
			local rem = t.rem
			if rem < 0 then rem = 0 end
			SetRowShown(row, true)
			local tenth = math.floor(rem * 10 + 0.5)
			if row.tenth ~= tenth or row.name ~= t.name then
				row.left:SetText(string.format("%.1f  %s", tenth / 10, t.name))
				row.tenth = tenth
				row.name = t.name
			end
			if row.group ~= t.group then
				local g = GROUPS[t.group]
				row.fill:SetCenterColor(g.color[1], g.color[2], g.color[3], 0.9)
				row.right:SetText(sv.showTags and g.tag or "")
				row.group = t.group
			end
			local frac = rem / axis
			if frac > 1 then frac = 1 end
			local w = math.floor(rowW * frac)
			if w < 1 then w = 1 end
			if row.w ~= w then
				row.fill:SetDimensions(w, rowH)
				row.w = w
			end
		else
			SetRowShown(row, false)
		end
	end
end

-- Called whenever a timer becomes active.
function FMAP.Wake()
	if tlw == nil then return end
	tlw:SetHidden(false)
	if not running then
		running = true
		EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, 50, FMAP.UIUpdate)
	end
end
