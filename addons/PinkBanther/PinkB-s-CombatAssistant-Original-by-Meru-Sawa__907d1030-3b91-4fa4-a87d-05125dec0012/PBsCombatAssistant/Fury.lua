-- Seething Fury (煮えたぎる激昂), Molten Whip's stacks: three round crystals on the game screen, one lit for every
-- stack (assets/fury.dds, made by scripts/build_fury.py). Both designs.
--
--   a stack gained    its crystal lights up with a small swell and a glint; the third lights all three
--   three stacks      the glow round them breathes
--   running out       under furyWarn seconds left the lit crystals blink (0 = never)
--   none              the crystals fade out; with "empty sockets" on they stay, unlit, while the player is in a
--                     fight with Molten Whip on either bar
--
-- ---------------------------------------------------------------------------------------
-- WHERE THE STACKS COME FROM (none of it measured on a PS5 yet: /pbca status, "seething fury")
-- ---------------------------------------------------------------------------------------
--
-- EVENT_EFFECT_CHANGED on the player (Watch.lua hands every one here): the effect Seething Fury, ability id
-- FURY_ID (the id LuiExtended, FancyActionBar+ and CombatMetronome follow), or, should the id differ on a console,
-- an effect of that name in English or Japanese. Its stackCount is the number of stacks (0 is taken as 1, more than
-- three as three); FADED removes it, and so does its end time passing (Molten Whip consumes the stacks, which
-- fades the effect). A scan of GetUnitBuffInfo after a loading screen and at the start of a fight picks up what is
-- already there.
--
-- Molten Whip on the bars (for the empty sockets): GetSlotBoundId of the twelve slots is WHIP_ID, or an ability
-- of the same name as WHIP_ID (GetAbilityName, the same function on both sides, so the language does not matter).
-- Read again only after a slot's content changed.
--
-- Its update runs every TICK_MS ms only while a crystal is lit or something moves (fading, a swell, the preview);
-- unlit sockets alone stand still and cost nothing.

local A = PBS_COMBAT_ASSISTANT
local em = EVENT_MANAGER

local WINDOW_NAME = "PBsCombatAssistantFury"
local TICK_NAME = A.name .. "Fury"
local NS_BARS = A.name .. "FuryBars"
local TICK_MS = 50
local ATLAS = A.name .. "/assets/fury.dds"
local TEX = 256 -- the texture's size in texels
-- the parts of the texture, in texels (scripts/build_fury.py)
local SOCKET = { 0, 0, 128, 128 }
local GEM = { 128, 0, 256, 128 }
local GLOW = { 0, 128, 128, 256 }
local GLINT = { 128, 128, 256, 256 }
local SIZE = 64 -- a crystal at 100 %
local GAP = 12
local GLOW_SCALE = 1.8
local GLINT_SCALE = 0.8
local GLINT_AT = -0.22 -- the glint sits on the crystal's upper left (share of its size)
local MAX_STACKS = 3
local FURY_ID = 122658
local WHIP_ID = 20805
-- the effect's name, matched as plain bytes (see Core.lua, TEXT)
local FURY_NAMES = { "Seething Fury", "煮えたぎる激昂" }
local CACHE_MAX = 300
local FADE_IN_S, FADE_OUT_S = 0.15, 0.3
local POP_S, POP = 0.3, 0.22 -- a crystal that lights up swells by this much
local GLINT_S = 0.45
local BLINK_HZ, BLINK_LOW = 2.5, 0.3
local BREATHE_HZ, BREATHE_DEPTH = 1.2, 0.35
local PREVIEW_ANCHOR = { x = 340, y = 290 } -- from the right and the top edge: left of the crowd-control face's preview
local PREVIEW_UNIT = 1
-- the test and the preview: one stack, two, three, three running out, then none
local DEMO = {
	{ n = 1, s = 1.2, left = 10 },
	{ n = 2, s = 1.2, left = 10 },
	{ n = 3, s = 1.6, left = 10 },
	{ n = 3, s = 4.0, runs = true },
	{ n = 0, s = 1.2 },
}

A.FURY_ID, A.WHIP_ID = FURY_ID, WHIP_ID

local floor, max, min, sin, cos, pi = math.floor, math.max, math.min, math.sin, math.cos, math.pi

local fury = {
	entries = {}, -- abilityId -> { stacks, begin, finish, name }
	count = 0,
	cache = {}, -- abilityId -> true / false: is it Seething Fury
	cacheSize = 0,
	whip = false, -- Molten Whip is on a bar
	whipDirty = true,
	whipName = nil,
	-- the crystals
	hud = false,
	preview = false,
	previewStart = nil,
	demoStart = nil,
	testPending = false,
	shown = false,
	ticking = false,
	since = nil,
	fadeFrom = nil,
	n = 0, -- the crystals lit now
	popAt = {}, -- crystal -> when it lit up
	unit = nil,
	-- counted for /pbca status
	seen = { id = 0, name = 0, faded = 0 },
	highest = 0, -- the most stacks seen at once
	lastRaw = nil, -- the last stackCount the game sent
	lastName = nil,
	lastId = nil,
	shows = 0,
	frames = 0,
}
A.fury = fury

local view = { crystals = {} }
fury.view = view -- the controls (the offline tests look at them)

-- ---------------------------------------------------------------------------------------
-- Pure parts (the offline tests call them with made-up numbers)
-- ---------------------------------------------------------------------------------------

-- Is the effect Seething Fury: by id, else by name.
function A.FuryIs(abilityId, name)
	if abilityId == FURY_ID then
		return true
	end
	if type(name) ~= "string" or name == "" then
		return false
	end
	for _, word in ipairs(FURY_NAMES) do
		if name:find(word, 1, true) then
			return true
		end
	end
	return false
end

-- The game's stackCount as crystals: 1..3.
function A.FuryStacks(raw)
	raw = tonumber(raw) or 0
	return max(1, min(MAX_STACKS, floor(raw)))
end

-- The stacks running now, and the seconds left of the effect that carries them (nil = no end).
function A.FuryNow(entries, now)
	local n, left = 0, nil
	for _, e in pairs(entries) do
		local running = e.finish <= e.begin or e.finish > now
		if running and e.stacks >= n then
			local l = e.finish > e.begin and (e.finish - now) or nil
			if e.stacks > n or (l and (not left or l > left)) then
				left = l
			end
			n = e.stacks
		end
	end
	return n, left
end

-- 0..1: how bright the lit crystals are (they blink in the last warn seconds; warn 0 = never, as left > 0).
function A.FuryBlink(left, warn, t)
	if not left or left > warn then
		return 1
	end
	return BLINK_LOW + (1 - BLINK_LOW) * (0.5 + 0.5 * cos(2 * pi * BLINK_HZ * t))
end

-- ---------------------------------------------------------------------------------------
-- The effect
-- ---------------------------------------------------------------------------------------

local function Known(abilityId, name)
	if abilityId == nil then
		return A.FuryIs(nil, name)
	end
	local cached = fury.cache[abilityId]
	if cached ~= nil then
		return cached
	end
	local is = A.FuryIs(abilityId, name)
	if fury.cacheSize >= CACHE_MAX then
		fury.cache, fury.cacheSize = {}, 0
	end
	fury.cache[abilityId] = is
	fury.cacheSize = fury.cacheSize + 1
	return is
end

local function Put(abilityId, name, begin, finish, raw)
	local e = fury.entries[abilityId]
	if not e then
		e = {}
		fury.entries[abilityId] = e
		fury.count = fury.count + 1
	end
	e.stacks = A.FuryStacks(raw)
	e.name = name
	e.begin = type(begin) == "number" and begin or 0
	e.finish = type(finish) == "number" and finish or e.begin
	fury.lastRaw, fury.lastName, fury.lastId = raw, name, abilityId
	if e.stacks > fury.highest then
		fury.highest = e.stacks
	end
	if abilityId == FURY_ID then
		fury.seen.id = fury.seen.id + 1
	else
		fury.seen.name = fury.seen.name + 1
	end
end

local function Drop(abilityId)
	if fury.entries[abilityId] then
		fury.entries[abilityId] = nil
		fury.count = fury.count - 1
	end
end

-- From Watch.lua's effect handler: every effect on the player.
function A:FuryEffect(changeType, name, beginTime, endTime, stackCount, abilityId)
	if not Known(abilityId, name) then
		return
	end
	local id = abilityId or name
	if changeType == EFFECT_RESULT_FADED then
		Drop(id)
		fury.seen.faded = fury.seen.faded + 1
	else
		Put(id, name, beginTime, endTime, stackCount)
	end
	self:FuryUpdateState()
end

-- Reads what the player has now (after a loading screen, at the start of a fight).
function A:FuryScan()
	for id in pairs(fury.entries) do
		fury.entries[id] = nil
	end
	fury.count = 0
	if GetNumBuffs and GetUnitBuffInfo then
		for index = 1, GetNumBuffs("player") do
			local name, started, finish, _, stacks, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", index)
			if Known(abilityId, name) then
				Put(abilityId or name, name, started, finish, stacks)
			end
		end
	end
	self:FuryUpdateState()
end

-- Death: the stacks are gone.
function A:FuryClear()
	for id in pairs(fury.entries) do
		fury.entries[id] = nil
	end
	fury.count = 0
	self:FuryUpdateState()
end

-- ---------------------------------------------------------------------------------------
-- Molten Whip on the bars
-- ---------------------------------------------------------------------------------------

local function ReadWhip()
	fury.whipDirty = false
	fury.whip = false
	if not (GetSlotBoundId and A.SkillSlotIndex) then
		return
	end
	if fury.whipName == nil then
		fury.whipName = GetAbilityName and GetAbilityName(WHIP_ID) or false
		if fury.whipName == "" then
			fury.whipName = false
		end
	end
	for _, slot in ipairs(A.SKILL_SLOTS) do
		local id = GetSlotBoundId(A.SkillSlotIndex(slot), A.SkillHotbar(slot))
		if id == WHIP_ID or (fury.whipName and type(id) == "number" and id ~= 0 and GetAbilityName and GetAbilityName(id) == fury.whipName) then
			fury.whip = true
			return
		end
	end
end

function A:FuryWhipSlotted()
	if fury.whipDirty then
		ReadWhip()
	end
	return fury.whip
end

-- ---------------------------------------------------------------------------------------
-- The crystals
-- ---------------------------------------------------------------------------------------

local function Texture(name, parent, part, level)
	local c = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
	c:SetTexture(ATLAS)
	c:SetTextureCoords(part[1] / TEX, part[3] / TEX, part[2] / TEX, part[4] / TEX)
	c:SetDrawLayer(DL_CONTROLS)
	c:SetDrawLevel(level)
	c:SetMouseEnabled(false)
	return c
end

local function Demo()
	return fury.preview or fury.demoStart ~= nil
end

local function DemoLength()
	local s = 0
	for _, d in ipairs(DEMO) do
		s = s + d.s
	end
	return s
end

-- The made-up stacks of the preview and the test at t seconds: stacks and seconds left, or nil when it is over.
local function DemoAt(t)
	if fury.preview then
		t = t % DemoLength()
	end
	local start = 0
	for _, d in ipairs(DEMO) do
		if t < start + d.s then
			if d.runs then
				return d.n, start + d.s - t
			end
			return d.n, d.left
		end
		start = start + d.s
	end
	return nil
end

local function Unit()
	if fury.preview then
		return PREVIEW_UNIT
	end
	return (A.sv and A.sv.furySize or 100) / 100
end

local function Layout()
	local unit = Unit()
	fury.unit = unit
	local size, gap = SIZE * unit, GAP * unit
	local window = view.window
	window:SetDimensions(MAX_STACKS * size + (MAX_STACKS - 1) * gap, size)
	window:ClearAnchors()
	if fury.preview then
		window:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -PREVIEW_ANCHOR.x, PREVIEW_ANCHOR.y)
	else
		window:SetAnchor(CENTER, GuiRoot, CENTER, A.sv.furyX, A.sv.furyY)
	end
	view.root:ClearAnchors()
	view.root:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
	view.root:SetDimensions(MAX_STACKS * size + (MAX_STACKS - 1) * gap, size)
	for i, c in ipairs(view.crystals) do
		local x = (i - 1) * (size + gap) + size / 2
		for _, part in ipairs({ c.glow, c.socket, c.gem }) do
			part:ClearAnchors()
			part:SetAnchor(CENTER, view.root, LEFT, x, 0)
		end
		c.glow:SetDimensions(size * GLOW_SCALE, size * GLOW_SCALE)
		c.socket:SetDimensions(size, size)
		c.gem:SetDimensions(size, size)
		c.glint:ClearAnchors()
		c.glint:SetAnchor(CENTER, view.root, LEFT, x + GLINT_AT * size, GLINT_AT * size)
		c.swell, c.gemA, c.glowA, c.glintA, c.glintS = nil, nil, nil, nil, nil
	end
end

-- Written only when the value changes, so a steady picture costs no engine calls.
local function Alpha(c, field, control, a)
	a = floor(a * 100 + 0.5) / 100
	if c[field] ~= a then
		c[field] = a
		control:SetAlpha(a)
		control:SetHidden(a <= 0)
	end
end

-- What is shown now: the stacks and the seconds left, and the clock the blinking runs on.
local function Current(now)
	if Demo() then
		local start = fury.demoStart or fury.previewStart or now
		local n, left = DemoAt(now - start)
		return n, left, now - start
	end
	local n, left = A.FuryNow(fury.entries, now)
	return n, left, now
end

-- Draws one frame. Returns whether anything is still moving (the update must go on).
function A:FuryRender(now)
	local n, left, t = Current(now)
	local moving = Demo()
	if n == nil then
		n = 0
	end
	-- lit up: each new crystal swells and glints; the third makes all three do it
	if n > fury.n then
		for i = fury.n + 1, n do
			fury.popAt[i] = now
		end
		if n == MAX_STACKS then
			for i = 1, MAX_STACKS do
				fury.popAt[i] = now
			end
		end
	end
	fury.n = n
	local alpha = 1
	if fury.fadeFrom then
		alpha = max(0, 1 - (now - fury.fadeFrom) / FADE_OUT_S)
		moving = true
	elseif fury.since and now - fury.since < FADE_IN_S then
		alpha = (now - fury.since) / FADE_IN_S
		moving = true
	end
	if fury.rootA ~= alpha then
		fury.rootA = alpha
		view.root:SetAlpha(alpha)
	end
	local warn = A.sv and A.sv.furyWarn or 0
	local blink = A.FuryBlink(left, warn, t)
	if blink < 1 then
		moving = true
	end
	local breathe = 1
	if n == MAX_STACKS then
		breathe = 1 - BREATHE_DEPTH * (0.5 + 0.5 * sin(2 * pi * BREATHE_HZ * t))
		moving = true
	end
	local size = SIZE * fury.unit
	for i, c in ipairs(view.crystals) do
		local lit = i <= n
		local since = fury.popAt[i] and (now - fury.popAt[i]) or nil
		local swell, glint = 1, 0
		if lit and since and since < GLINT_S then
			if since < POP_S then
				swell = 1 + POP * sin(pi * since / POP_S)
			end
			glint = sin(pi * since / GLINT_S)
			moving = true
		elseif since and since >= GLINT_S then
			fury.popAt[i] = nil
		end
		Alpha(c, "gemA", c.gem, lit and blink or 0)
		Alpha(c, "glowA", c.glow, lit and blink * breathe or 0)
		Alpha(c, "glintA", c.glint, glint)
		if c.swell ~= swell then
			c.swell = swell
			c.gem:SetDimensions(size * swell, size * swell)
		end
		local gs = floor(glint * 20 + 0.5)
		if glint > 0 and c.glintS ~= gs then
			c.glintS = gs
			local w = size * GLINT_SCALE * (0.5 + 0.5 * glint)
			c.glint:SetDimensions(w, w)
		end
	end
	if n > 0 then
		moving = true -- its time runs out: the blinking and the end are watched
	end
	return moving
end

local function Wanted(now)
	local sv = A.sv
	if not (sv and sv.enabled and sv.fury and view.window) then
		return false
	end
	if fury.preview then
		return true
	end
	if not fury.hud then
		return false
	end
	if fury.demoStart then
		return true
	end
	local watch = A.watch
	if watch and watch.dead then
		return false
	end
	if (A.FuryNow(fury.entries, now)) > 0 then
		return true
	end
	return sv.furyEmpty and watch and watch.inCombat and A:FuryWhipSlotted() or false
end

local function StopTicking()
	if fury.ticking then
		fury.ticking = false
		em:UnregisterForUpdate(TICK_NAME)
	end
end

local function Stop()
	view.root:SetHidden(true)
	fury.shown, fury.since, fury.fadeFrom, fury.n, fury.rootA = false, nil, nil, 0, nil
	for i in pairs(fury.popAt) do
		fury.popAt[i] = nil
	end
	StopTicking()
end

-- Drops what has ended without a FADED.
local function Prune(now)
	for id, e in pairs(fury.entries) do
		if e.finish > e.begin and e.finish <= now then
			fury.entries[id] = nil
			fury.count = fury.count - 1
		end
	end
end

local Tick

local function StartTicking()
	if not fury.ticking then
		fury.ticking = true
		em:RegisterForUpdate(TICK_NAME, TICK_MS, Tick)
	end
end

local function Step()
	local now = A.Now()
	fury.frames = fury.frames + 1
	if fury.demoStart and DemoAt(now - fury.demoStart) == nil then
		fury.demoStart = nil
	end
	Prune(now)
	local want = Wanted(now)
	if not want and not fury.fadeFrom and fury.shown then
		fury.fadeFrom = now
	elseif want and fury.fadeFrom then
		fury.fadeFrom = nil -- back before it had faded out
		fury.since = now
	end
	local moving = A:FuryRender(now)
	if fury.fadeFrom and now - fury.fadeFrom >= FADE_OUT_S then
		Stop()
	elseif not moving then
		StopTicking()
	end
end

Tick = function()
	local ok, err = pcall(Step)
	if not ok then
		A.errors = A.errors + 1
		A.lastError = "fury: " .. tostring(err)
		fury.demoStart = nil
		pcall(Stop)
	end
end

-- Shows the crystals when they are wanted and starts the update when something moves; called when the stacks, the
-- bars, the fight, the screen or a setting change.
function A:FuryUpdateState()
	if not view.window then
		return
	end
	local now = A.Now()
	local want = Wanted(now)
	if want and not fury.shown then
		fury.shown, fury.since, fury.fadeFrom, fury.n, fury.rootA = true, now, nil, 0, nil
		fury.shows = fury.shows + 1
		Layout()
		view.root:SetHidden(false)
		self:FuryRender(now)
		StartTicking()
	elseif fury.shown and not (fury.preview or fury.hud) then
		-- a menu: gone at once
		Stop()
	elseif fury.shown then
		-- a change: drawn now, and the update goes on while it moves (and fades out when no longer wanted)
		StartTicking()
		Tick()
	end
end

-- The settings changed (size, place, the switches).
function A:FuryLayout()
	if not view.window then
		return
	end
	if fury.shown then
		if Wanted(A.Now()) then
			Layout()
			self:FuryRender(A.Now())
		else
			Stop()
		end
	end
	self:FuryUpdateState()
end

function A:FuryPreview(on)
	on = on and true or false
	if fury.preview == on or not view.window then
		return
	end
	fury.preview = on
	fury.previewStart = A.Now()
	Stop()
	view.window:SetHidden(not (on or fury.hud))
	self:FuryUpdateState()
end

-- The test: one stack, two, three, three running out, on the game screen.
function A:FuryTest()
	if fury.preview or not (A.sv and A.sv.fury) then
		return false
	end
	if not fury.hud then
		fury.testPending = true
		return false
	end
	fury.testPending = false
	Stop()
	fury.demoStart = A.Now()
	self:FuryUpdateState()
	return true
end

-- /pbca status
function A:FuryLine()
	local sv = self.sv
	local n, left = A.FuryNow(fury.entries, A.Now())
	return string.format("seething fury: on %s, empty sockets %s, blink under %d s, size %d%%, x %d, y %d; stacks now %d%s; Molten Whip on a bar %s; events by id %d, by name %d, faded %d; most stacks %d, last raw count %s (\"%s\", id %s); shown %s, preview %s, test %s, %d frames, %d times",
		sv.fury and "yes" or "no", sv.furyEmpty and "yes" or "no", sv.furyWarn, sv.furySize, sv.furyX, sv.furyY,
		n, left and string.format(" (%.1f s left)", left) or "", self:FuryWhipSlotted() and "yes" or "no",
		fury.seen.id, fury.seen.name, fury.seen.faded, fury.highest, tostring(fury.lastRaw), tostring(fury.lastName), tostring(fury.lastId),
		fury.shown and "yes" or "no", fury.preview and "yes" or "no", fury.demoStart and "yes" or "no", fury.frames, fury.shows)
end

function A:InitFury()
	local window = _G[WINDOW_NAME]
	if not window then
		error("the Seething Fury window is missing: PBsCombatAssistant.xml did not load")
	end
	view.window = window
	local root = WINDOW_MANAGER:CreateControl(WINDOW_NAME .. "Root", window, CT_CONTROL)
	root:SetMouseEnabled(false)
	root:SetHidden(true)
	view.root = root
	fury.root = root
	for i = 1, MAX_STACKS do
		local base = WINDOW_NAME .. i
		local c = {
			glow = Texture(base .. "Glow", root, GLOW, 10),
			socket = Texture(base .. "Socket", root, SOCKET, 11),
			gem = Texture(base .. "Gem", root, GEM, 12),
			glint = Texture(base .. "Glint", root, GLINT, 13),
		}
		c.glow:SetHidden(true)
		c.gem:SetHidden(true)
		c.glint:SetHidden(true)
		view.crystals[i] = c
	end

	local fragment = ZO_SimpleSceneFragment:New(window)
	fury.fragment = fragment
	fragment:RegisterCallback("StateChange", function(_, newState)
		if newState == SCENE_FRAGMENT_SHOWN then
			fury.hud = true
			if fury.testPending then
				A:FuryTest()
			end
		elseif newState == SCENE_FRAGMENT_HIDING or newState == SCENE_FRAGMENT_HIDDEN then
			fury.hud = false
		end
		A:FuryUpdateState()
	end)
	HUD_SCENE:AddFragment(fragment)
	HUD_UI_SCENE:AddFragment(fragment)

	-- a slot's content changed: Molten Whip is looked for again when next asked (swapping bars changes nothing)
	local function changed()
		fury.whipDirty = true
		A:FuryUpdateState()
	end
	local events = { EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, EVENT_ACTION_SLOT_UPDATED }
	for i, event in ipairs(events) do
		if event then
			em:RegisterForEvent(NS_BARS .. i, event, A.Guard(changed))
		end
	end
end

PBS_COMBAT_ASSISTANT_MARK("Fury")
