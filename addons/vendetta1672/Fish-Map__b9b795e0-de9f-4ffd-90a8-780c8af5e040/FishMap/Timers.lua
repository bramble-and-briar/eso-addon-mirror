-- Fish Map: BombTimer-style ability timer (single shared timer window).
-- Behavior follows the BombTimer addon: a self trigger (you cast the ability) or a group trigger (two other
-- group members cast it within the sensitivity window), a list of stage durations, combined or per-stage display,
-- a bar that closes in from both sides, a countdown number and a completion flash.
-- Differences: no animation objects or delayed callbacks. The bar is drawn from one start timestamp every 50 ms,
-- so stages cannot drift. Everything lives in FMAP.sv.bt (account-wide).

local FMAP = FMAP
local BT = {}
FMAP.BT = BT

local FONT       = "ZoFontGame"
local UPDATE     = "FMAP_BT"
local EVT        = "FishMapBT"
local LOCKOUT_S  = 2.5       -- BombTimer ignores group casts for 2.5 s after a restart

local tlw, bar, container, left, right, label
local timer = nil            -- the selected timer definition
local locked = true
local running = false
local registered = false

local st = {
	active = false, startMs = 0, dur = {}, total = 0, step = 1, flashAt = nil,
	lastRestart = -1, t1 = -1, t2 = -1,
}

local function NowMs() return GetGameTimeMilliseconds() end
local function cfg() return FMAP.sv.bt end

-- ---------------------------------------------------------------- colors
local function rgb2hsv(r, g, b)
	local max, min = math.max(r, g, b), math.min(r, g, b)
	local delta = max - min
	local h, s = 0, 0
	if max ~= 0 then s = delta / max end
	if delta ~= 0 then
		if r == max then h = (g - b) / delta
		elseif g == max then h = (b - r) / delta + 2
		else h = (r - g) / delta + 4 end
		h = h * 60
		if h < 0 then h = h + 360 end
	end
	return h, s, max
end

local function hsv2rgb(h, s, v)
	local i = math.floor(h * 6)
	local f = h * 6 - i
	local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
	i = i % 6
	if i == 0 then return v, t, p elseif i == 1 then return q, v, p elseif i == 2 then return p, v, t
	elseif i == 3 then return p, q, v elseif i == 4 then return t, p, v end
	return v, p, q
end

-- Foreground color of stage `step` out of `n`. The last stage keeps the chosen color, earlier stages are rotated.
local function StageColor(step, n)
	local c = cfg()
	if c.hueRotation ~= 0 and n > 1 then
		local h, s, v = rgb2hsv(c.fgR, c.fgG, c.fgB)
		return hsv2rgb(((h + (n - step) * c.hueRotation) % 360) / 360, s, v)
	end
	return c.fgR, c.fgG, c.fgB
end

-- ---------------------------------------------------------------- fonts
local STYLE_SCALE = { Small = 0.8, Medium = 1.25, Large = 1.8 }
BT.FONT_STYLES = { "Small", "Medium", "Large", "Small + Outline", "Medium + Outline", "Large + Outline" }

local function ApplyFont()
	if label == nil then return end
	local c = cfg()
	local base = string.gsub(c.fontStyle or "Medium", " %+ Outline", "")
	local outline = string.find(c.fontStyle or "", "Outline", 1, true) ~= nil
	local font = FONT
	if outline and rawget(_G, "ZoFontGameShadow") ~= nil then font = "ZoFontGameShadow" end
	label:SetFont(font)
	label:SetScale(STYLE_SCALE[base] or 1.25)
	label:SetColor(c.fontR, c.fontG, c.fontB, 1)
end

-- ---------------------------------------------------------------- window
function BT.ApplyLayout()
	if tlw == nil then return end
	local c = cfg()
	local w, h = c.width * 2, c.height * 2
	bar:ClearAnchors()
	bar:SetAnchor(CENTER, GuiRoot, CENTER, c.offsetX, c.offsetY)
	bar:SetScale(c.scale)
	bar:SetDimensions(w, h)
	container:ClearAnchors()
	container:SetAnchor(CENTER, bar, CENTER, 0, 0)
	container:SetDimensions(w, h)
	container:SetCenterColor(c.bgR, c.bgG, c.bgB, 1)
	left:ClearAnchors();  left:SetAnchor(LEFT, container, LEFT, 0, 0);   left:SetDimensions(0, h)
	right:ClearAnchors(); right:SetAnchor(RIGHT, container, RIGHT, 0, 0); right:SetDimensions(0, h)
	local r, g, b = StageColor(st.step or 1, math.max(#st.dur, 1))
	left:SetCenterColor(r, g, b, 1)
	right:SetCenterColor(r, g, b, 1)
	label:ClearAnchors()
	label:SetAnchor(CENTER, container, CENTER, 0, 0)
	ApplyFont()
end

function BT.Build()
	if tlw ~= nil then return end
	local wm = WINDOW_MANAGER
	tlw = wm:CreateTopLevelWindow("FishMapTimerTLW")
	tlw:SetMouseEnabled(false)
	bar = wm:CreateControl("FishMapTimerBar", tlw, CT_CONTROL)
	bar:SetHidden(true)
	container = wm:CreateControl("FishMapTimerContainer", bar, CT_BACKDROP)
	local function edge(c)
		c:SetEdgeColor(0, 0, 0, 1)
		pcall(function() c:SetEdgeTexture(nil, 1, 1, 0.1, 0.1) end)
	end
	edge(container)
	left = wm:CreateControl("FishMapTimerLeft", container, CT_BACKDROP);   edge(left)
	right = wm:CreateControl("FishMapTimerRight", container, CT_BACKDROP); edge(right)
	label = wm:CreateControl("FishMapTimerText", container, CT_LABEL)
	label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
	label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
	BT.ApplyLayout()
end

local function SetFill(px, r, g, b)
	local h = cfg().height * 2
	left:SetDimensions(px, h)
	right:SetDimensions(px, h)
	left:SetCenterColor(r, g, b, 1)
	right:SetCenterColor(r, g, b, 1)
end

local function Hide()
	if running then
		running = false
		EVENT_MANAGER:UnregisterForUpdate(UPDATE)
	end
	if bar ~= nil and locked then bar:SetHidden(true) end
end

-- Draw one frame from the start timestamp. Returns false when nothing is left to draw.
function BT.Update()
	local c = cfg()
	local now = NowMs()
	local half = c.width
	if st.active then
		local el = now - st.startMs
		if el >= st.total then
			st.active = false
			st.flashAt = st.startMs + st.total
			SetFill(0, StageColor(#st.dur, #st.dur))
			label:SetText("")
		else
			local n = #st.dur
			local step, stageStart = 1, 0
			while step < n and el >= stageStart + st.dur[step] do
				stageStart = stageStart + st.dur[step]
				step = step + 1
			end
			local frac, remain
			if c.combine then
				frac = el / st.total
				remain = st.total - el
			else
				frac = (el - stageStart) / st.dur[step]
				remain = st.dur[step] - (el - stageStart)
			end
			st.step = step
			SetFill(math.floor(half * frac), StageColor(step, n))
			label:SetText(c.countdown and string.format("%.1f", remain / 1000) or "")
			return true
		end
	end
	if st.flashAt ~= nil then
		local f = now - st.flashAt
		if f < 50 or (f >= 100 and f < 150) then
			container:SetCenterColor(c.flashR, c.flashG, c.flashB, 1)
			return true
		elseif f < 400 then
			container:SetCenterColor(c.bgR, c.bgG, c.bgB, 1)
			return true
		end
		st.flashAt = nil
		container:SetCenterColor(c.bgR, c.bgG, c.bgB, 1)
	end
	Hide()
	return false
end

local function Wake()
	bar:SetHidden(false)
	if not running then
		running = true
		EVENT_MANAGER:RegisterForUpdate(UPDATE, 50, BT.Update)
	end
end

-- ---------------------------------------------------------------- timer control
function BT.Restart(offsetMs)
	if timer == nil or #timer.durations == 0 then return end
	local total = 0
	for i, dur in ipairs(timer.durations) do
		st.dur[i] = dur
		total = total + dur
	end
	for i = #timer.durations + 1, #st.dur do st.dur[i] = nil end
	st.total = total
	st.step = 1
	st.flashAt = nil
	st.startMs = NowMs() - math.min(offsetMs or 0, total - 1)
	st.active = true
	container:SetCenterColor(cfg().bgR, cfg().bgG, cfg().bgB, 1)
	Wake()
	BT.Update()
end

-- Group trigger, as in BombTimer: two group casts within the sensitivity window start the timer.
local function OnGroupCast(beginTime)
	if st.lastRestart + LOCKOUT_S > beginTime then return end
	st.t2 = st.t1
	st.t1 = beginTime
	if st.t2 == -1 then return end
	if st.t1 - st.t2 <= (cfg().sensitivity / 1000.0) then
		BT.Restart((beginTime - st.t2) * 1000)
		st.t2, st.t1 = -1, -1
		st.lastRestart = beginTime
	end
end

function BT.OnEffectChanged(_, changeType, _, _, unitTag, beginTime, _, _, _, _, _, _, _, _, _, abilityId, sourceType)
	if timer == nil or abilityId ~= timer.ability then return end
	if changeType ~= EFFECT_RESULT_GAINED and changeType ~= EFFECT_RESULT_UPDATED then return end
	if timer.group then
		local GROUP = COMBAT_UNIT_TYPE_GROUP or 3
		if sourceType == GROUP and unitTag ~= nil and string.find(unitTag, "group", 1, true) then
			OnGroupCast(beginTime)
		end
	else
		local PLAYER = COMBAT_UNIT_TYPE_PLAYER or 1
		-- sourceType is what BombTimer uses. If a platform does not report it, fall back to the unit tag.
		if sourceType == PLAYER or (sourceType == nil and unitTag == "player") then
			BT.Restart(0)
		end
	end
end

-- Event registration follows the selected timer: one filtered registration, removed when disabled.
function BT.Register()
	if registered then
		EVENT_MANAGER:UnregisterForEvent(EVT, EVENT_EFFECT_CHANGED)
		registered = false
	end
	if cfg().enabled and timer ~= nil and timer.ability ~= nil then
		EVENT_MANAGER:RegisterForEvent(EVT, EVENT_EFFECT_CHANGED, BT.OnEffectChanged)
		EVENT_MANAGER:AddFilterForEvent(EVT, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, timer.ability)
		registered = true
	end
end

local function Find(name)
	for i, a in ipairs(cfg().activities) do
		if a.name == name then return a, i end
	end
	return nil
end

function BT.Select(name)
	local c = cfg()
	local a = Find(name)
	c.timerType = name
	timer = a
	st.active, st.flashAt, st.t1, st.t2 = false, nil, -1, -1
	Hide()
	BT.Register()
	if a ~= nil then d("[Fish Map] timer: " .. name) end
end

function BT.SetEnabled(on)
	cfg().enabled = on and true or false
	if not cfg().enabled then
		st.active, st.flashAt = false, nil
		Hide()
	end
	BT.Register()
end

function BT.SetLocked(on)
	locked = on and true or false
	if bar == nil then return end
	if locked then
		if not st.active and st.flashAt == nil then bar:SetHidden(true) end
	else
		bar:SetHidden(false)
		if not st.active then
			SetFill(cfg().width / 2, StageColor(1, 1))
			label:SetText("Fish Map")
		end
	end
end
function BT.IsLocked() return locked end

-- Add any preset that is not in the list yet (matched by name). Existing edits are kept.
function BT.LoadPresets()
	local list = cfg().activities
	local added = 0
	for _, p in ipairs(FMAP.BT_PRESETS) do
		if Find(p.name) == nil then
			local durs = {}
			for i, v in ipairs(p.durations) do durs[i] = v end
			list[#list + 1] = { name = p.name, ability = p.ability, group = p.group, durations = durs }
			added = added + 1
		end
	end
	return added
end

function BT.Names()
	local names = {}
	for i, a in ipairs(cfg().activities) do names[i] = a.name end
	return names
end

function BT.Init()
	local sv = FMAP.sv
	sv.bt = sv.bt or {}
	for k, v in pairs(FMAP.BT_DEFAULTS) do
		if sv.bt[k] == nil then sv.bt[k] = v end
	end
	if sv.bt.activities == nil then
		sv.bt.activities = {}
		sv.bt.presetVersion = FMAP.BT_PRESET_VERSION
		BT.LoadPresets()
	elseif (sv.bt.presetVersion or 1) < FMAP.BT_PRESET_VERSION then
		-- One-time update: from list version 1 drop the old default timers (keeping your own), then add new presets.
		if (sv.bt.presetVersion or 1) < 2 then
			local drop = {}
			for _, n in ipairs(FMAP.BT_OLD_PRESETS) do drop[n] = true end
			local list = sv.bt.activities
			for i = #list, 1, -1 do
				if drop[list[i].name] then table.remove(list, i) end
			end
		end
		sv.bt.presetVersion = FMAP.BT_PRESET_VERSION
		BT.LoadPresets()
		if Find(sv.bt.timerType) == nil then sv.bt.timerType = "Group Shalks Timer - Lead" end
	end
	BT.Build()
	timer = Find(sv.bt.timerType)
	BT.Register()
end

function BT.OnActivated()
	if locked and bar ~= nil and not st.active then bar:SetHidden(true) end
end

-- ---------------------------------------------------------------- create / edit / delete timers
-- These work on the saved timer list (FMAP.sv.bt.activities). The settings menu and the slash commands both use them.
local MAX_STAGES = 8
local listeners = {}

-- Called after the list changes, so the menu can refresh its drop-down items.
function BT.OnListChanged(fn) listeners[#listeners + 1] = fn end
local function Changed()
	for _, fn in ipairs(listeners) do pcall(fn) end
end

BT.NotifyChanged = Changed

local function Trim(text)
	return (string.gsub(string.gsub(text or "", "^%s+", ""), "%s+$", ""))
end

local function ParseDurations(text)
	local parts = {}
	for part in string.gmatch(text or "", "([^,]+)") do
		local n = tonumber(Trim(part))
		if n == nil or n <= 0 or n > 600000 then return nil end
		parts[#parts + 1] = n
		if #parts > MAX_STAGES then return nil end
	end
	if #parts == 0 then return nil end
	return parts
end
BT.ParseDurations = ParseDurations

-- Check the fields of a timer. ownName is the timer being edited, so keeping its own name is allowed.
local function Check(name, ability, group, durText, ownName)
	name = Trim(name)
	if name == "" then return nil, "The timer needs a name." end
	if name ~= ownName and Find(name) ~= nil then return nil, "A timer with this name already exists." end
	local id = tonumber(Trim(tostring(ability or "")))
	if id == nil or id <= 0 or id ~= math.floor(id) then return nil, "The ability ID must be a whole number." end
	local list = ParseDurations(durText)
	if list == nil then return nil, "Durations are milliseconds separated by commas, for example 6350, 2150." end
	return { name = name, ability = id, group = group and true or false, durations = list }
end

function BT.CreateTimer(name, ability, group, durText)
	local def, err = Check(name, ability, group, durText, nil)
	if def == nil then return false, err end
	local list = cfg().activities
	list[#list + 1] = def
	Changed()
	return true, "Added timer " .. def.name .. "."
end

function BT.UpdateTimer(oldName, name, ability, group, durText)
	local a = Find(oldName)
	if a == nil then return false, "Pick a timer to edit first." end
	local def, err = Check(name, ability, group, durText, oldName)
	if def == nil then return false, err end
	a.name, a.ability, a.group, a.durations = def.name, def.ability, def.group, def.durations
	if cfg().timerType == oldName then BT.Select(def.name) end
	Changed()
	return true, "Saved " .. def.name .. "."
end

function BT.DeleteTimer(name)
	local a, i = Find(name)
	if a == nil then return false, "Pick a timer first." end
	table.remove(cfg().activities, i)
	if cfg().timerType == name then BT.Select("") end
	Changed()
	return true, "Deleted " .. name .. "."
end

-- The edit form in the settings menu keeps its values here until a button is pressed.
BT.editor = { old = "", name = "", ability = "", group = false, durations = "" }

function BT.LoadEditor(name)
	local a = Find(name)
	if a == nil then return false end
	local e = BT.editor
	e.old, e.name, e.ability = a.name, a.name, tostring(a.ability)
	e.group = a.group and true or false
	e.durations = table.concat(a.durations, ", ")
	return true
end

function BT.EditorCreate()
	local e = BT.editor
	local ok, msg = BT.CreateTimer(e.name, e.ability, e.group, e.durations)
	if ok then e.old = Trim(e.name) end
	return ok, msg
end

function BT.EditorSave()
	local e = BT.editor
	local ok, msg = BT.UpdateTimer(e.old, e.name, e.ability, e.group, e.durations)
	if ok then e.old = Trim(e.name) end
	return ok, msg
end

function BT.EditorDelete()
	local e = BT.editor
	local ok, msg = BT.DeleteTimer(e.old)
	if ok then e.old, e.name, e.ability, e.durations, e.group = "", "", "", "", false end
	return ok, msg
end

-- /fishmap bt list | use NAME | del NAME | add NAME;ABILITYID;self|group;MS,MS | lock | unlock | sens MS
function BT.Slash(arg)
	local sub, rest = string.match(arg or "", "^(%S*)%s*(.*)$")
	local c = cfg()
	if sub == "list" then
		for i, a in ipairs(c.activities) do
			d(string.format("%d. %s  [%d] %s  %s", i, a.name, a.ability, a.group and "group" or "self",
				table.concat(a.durations, ",")))
		end
	elseif sub == "use" and rest ~= "" then
		if Find(rest) then BT.Select(rest) else d("[Fish Map] no timer called " .. rest) end
	elseif sub == "del" and rest ~= "" then
		local _, msg = BT.DeleteTimer(rest)
		d("[Fish Map] " .. msg)
	elseif sub == "add" then
		local name, ability, mode, durs = string.match(rest, "^(.-);(%d+);(%a+);(.+)$")
		if name == nil or (mode ~= "self" and mode ~= "group") then
			d("[Fish Map] usage: /fishmap bt add Name;abilityId;self|group;ms,ms")
		else
			local _, msg = BT.CreateTimer(name, ability, mode == "group", durs)
			d("[Fish Map] " .. msg)
		end
	elseif sub == "lock" then BT.SetLocked(true)
	elseif sub == "unlock" then BT.SetLocked(false)
	elseif sub == "sens" and tonumber(rest) then c.sensitivity = tonumber(rest)
	elseif sub == "test" then BT.Restart(0)
	elseif sub == "presets" then
		local n = BT.LoadPresets()
		Changed()
		d("[Fish Map] presets added: " .. n)
	else
		d("[Fish Map] /fishmap bt list | use NAME | del NAME | add Name;id;self|group;ms,ms | lock | unlock | sens MS | test | presets")
	end
end
