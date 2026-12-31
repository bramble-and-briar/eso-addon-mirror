-- Stack crystals: a row of round crystals on the game screen, one lit for every stack of a skill's effect. Both
-- designs. Two rows, each with its own window, settings and texture (scripts/build_crystals.py):
--
--   fury    Seething Fury (煮えたぎる激昂), Molten Whip's stacks: 3 molten crystals (assets/fury.dds)
--   bound   Bound Armaments (魔力の武具), the Sorcerer's bound weapons: 8 violet crystals in two groups of four, as
--           one cast fires up to four (assets/bound.dds)
--
--   a stack gained    its crystal lights up with a small swell and a glint; a full row lights all of them
--   a full row        the glow round them breathes
--   running out       under <key>Warn seconds left the lit crystals blink (0 = never)
--   none              the crystals fade out; with "empty sockets" on they stay, unlit, while the player is in a
--                     fight with the skill on either bar
--
-- ---------------------------------------------------------------------------------------
-- WHERE THE STACKS COME FROM (none of it measured on a PS5 yet: /pbca status, "seething fury" / "bound armaments")
-- ---------------------------------------------------------------------------------------
--
-- EVENT_EFFECT_CHANGED on the player (Watch.lua hands every one here): the effect's ability id (the ids
-- LuiExtended, FancyActionBar+ and CombatMetronome follow: 122658 Seething Fury, 203447 Bound Armaments' stacks)
-- or, should the id differ on a console or for a rank, an effect of that name in English or Japanese. Its
-- stackCount is the number of stacks (for the known id 0 is taken as 1; an effect only matched by its name needs a
-- count of at least 1, so a same-named effect without stacks lights nothing; never more than the row). FADED
-- removes it, and so does its end time passing. A scan of GetUnitBuffInfo after a loading screen and at the start
-- of a fight picks up what is already there.
--
-- The skill on the bars (for the empty sockets): GetSlotBoundId of the twelve slots is the skill's id (20805 Molten
-- Whip, 24165 Bound Armaments), or an ability of the same name as that id (GetAbilityName, the same function on
-- both sides, so the language does not matter). Read again only after a slot's content changed.
--
-- A row's update runs every TICK_MS ms only while a crystal is lit or something moves (fading, a swell, the
-- preview); unlit sockets alone stand still and cost nothing.

local A = PBS_COMBAT_ASSISTANT
local em = EVENT_MANAGER

local NS_BARS = A.name .. "CrystalBars"
local TICK_MS = 50
local TEX = 256 -- a texture's size in texels
-- the parts of a texture, in texels (scripts/build_crystals.py; the same in both)
local SOCKET = { 0, 0, 128, 128 }
local GEM = { 128, 0, 256, 128 }
local GLOW = { 0, 128, 128, 256 }
local GLINT = { 128, 128, 256, 256 }
local GLOW_SCALE = 1.8
local GLINT_SCALE = 0.8
local GLINT_AT = -0.22 -- the glint sits on the crystal's upper left (share of its size)
local CACHE_MAX = 300
local FADE_IN_S, FADE_OUT_S = 0.15, 0.3
local POP_S, POP = 0.3, 0.22 -- a crystal that lights up swells by this much
local GLINT_S = 0.45
local BLINK_HZ, BLINK_LOW = 2.5, 0.3
local BREATHE_HZ, BREATHE_DEPTH = 1.2, 0.35
local PREVIEW_UNIT = 1

-- The rows, top to bottom (the order of the settings sections, the status lines and the previews).
-- size / gap / groupGap: a crystal, the gap between two, the gap after every <group> of them (px at 100 %).
-- preview: from the right and the top edge of the screen, left of the crowd-control face's preview.
-- names: the effect's name, matched as plain bytes (see Core.lua, TEXT).
local SPECS = {
	{
		key = "fury", label = "seething fury", skill = "Molten Whip",
		buffId = 122658, skillId = 20805, names = { "Seething Fury", "煮えたぎる激昂" },
		max = 3, group = 3, size = 64, gap = 12, groupGap = 12,
		window = "PBsCombatAssistantFury", atlas = "fury.dds", preview = { x = 340, y = 250 },
		demo = {
			{ n = 1, s = 1.2, left = 10 },
			{ n = 2, s = 1.2, left = 10 },
			{ n = 3, s = 1.6, left = 10 },
			{ n = 3, s = 4.0, runs = true },
			{ n = 0, s = 1.2 },
		},
	},
	{
		key = "bound", label = "bound armaments", skill = "Bound Armaments",
		buffId = 203447, skillId = 24165, names = { "Bound Armaments", "魔力の武具" },
		max = 8, group = 4, size = 40, gap = 6, groupGap = 16,
		window = "PBsCombatAssistantBound", atlas = "bound.dds", preview = { x = 340, y = 332 },
		demo = {
			{ n = 1, s = 0.5, left = 10 }, { n = 2, s = 0.5, left = 10 }, { n = 3, s = 0.5, left = 10 },
			{ n = 4, s = 0.8, left = 10 }, { n = 5, s = 0.5, left = 10 }, { n = 6, s = 0.5, left = 10 },
			{ n = 7, s = 0.5, left = 10 }, { n = 8, s = 1.6, left = 10 },
			{ n = 8, s = 4.0, runs = true },
			{ n = 4, s = 0.8, left = 10 }, -- one cast fired four
			{ n = 0, s = 1.2 },
		},
	},
}
A.STACK_SPECS = {}
for _, spec in ipairs(SPECS) do
	A.STACK_SPECS[spec.key] = spec
end

local floor, max, min, sin, cos, pi = math.floor, math.max, math.min, math.sin, math.cos, math.pi

-- ---------------------------------------------------------------------------------------
-- Pure parts (the offline tests call them with made-up numbers)
-- ---------------------------------------------------------------------------------------

-- Is the effect the row's: by id, else by name.
function A.StacksIs(spec, abilityId, name)
	if abilityId == spec.buffId then
		return true
	end
	if type(name) ~= "string" or name == "" then
		return false
	end
	for _, word in ipairs(spec.names) do
		if name:find(word, 1, true) then
			return true
		end
	end
	return false
end

-- The game's stackCount as crystals: 1..top.
function A.StacksCount(raw, top)
	raw = tonumber(raw) or 0
	return max(1, min(top, floor(raw)))
end

-- The stacks running now, and the seconds left of the effect that carries them (nil = no end).
function A.StacksNow(entries, now)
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
function A.StacksBlink(left, warn, t)
	if not left or left > warn then
		return 1
	end
	return BLINK_LOW + (1 - BLINK_LOW) * (0.5 + 0.5 * cos(2 * pi * BLINK_HZ * t))
end

-- The x of each crystal's middle in a row, and the row's width (px at the given unit).
function A.StacksPlaces(spec, unit, out)
	out = out or {}
	local x = 0
	for i = 1, spec.max do
		out[i] = x + spec.size * unit / 2
		x = x + spec.size * unit
		if i < spec.max then
			x = x + ((i % spec.group == 0) and spec.groupGap or spec.gap) * unit
		end
	end
	return out, x
end

-- ---------------------------------------------------------------------------------------
-- One row
-- ---------------------------------------------------------------------------------------

local rows = {} -- in SPECS order
A.stacks = rows

local function NewRow(spec)
	local r = {
		spec = spec,
		entries = {}, -- abilityId (or name) -> { stacks, begin, finish, name }
		count = 0,
		cache = {}, -- abilityId -> true / false: is it the row's effect
		cacheSize = 0,
		skillOn = false, -- the skill is on a bar
		skillDirty = true,
		skillName = nil,
		hud = false,
		preview = false,
		previewStart = nil,
		demoStart = nil,
		testPending = false,
		shown = false,
		ticking = false,
		since = nil,
		fadeFrom = nil,
		rootA = nil,
		n = 0, -- the crystals lit now
		popAt = {}, -- crystal -> when it lit up
		unit = nil,
		tickName = A.name .. "Stacks" .. spec.key,
		-- counted for /pbca status
		seen = { id = 0, name = 0, faded = 0, ignored = 0 },
		highest = 0, -- the most stacks seen at once
		lastRaw = nil, -- the last stackCount the game sent
		lastName = nil,
		lastId = nil,
		shows = 0,
		frames = 0,
		view = { crystals = {}, places = {} }, -- the controls (the offline tests look at them)
	}
	rows[#rows + 1] = r
	A[spec.key] = r -- A.fury, A.bound
	return r
end

local function Setting(r, suffix)
	return A.sv and A.sv[r.spec.key .. suffix]
end

local function Known(r, abilityId, name)
	if abilityId == nil then
		return A.StacksIs(r.spec, nil, name)
	end
	local cached = r.cache[abilityId]
	if cached ~= nil then
		return cached
	end
	local is = A.StacksIs(r.spec, abilityId, name)
	if r.cacheSize >= CACHE_MAX then
		r.cache, r.cacheSize = {}, 0
	end
	r.cache[abilityId] = is
	r.cacheSize = r.cacheSize + 1
	return is
end

local function Drop(r, id)
	if r.entries[id] then
		r.entries[id] = nil
		r.count = r.count - 1
	end
end

local function Put(r, id, name, begin, finish, raw)
	r.lastRaw, r.lastName, r.lastId = raw, name, id
	-- matched by its name alone: only with a stack count (a same-named effect without stacks lights nothing)
	if id ~= r.spec.buffId and (tonumber(raw) or 0) < 1 then
		r.seen.ignored = r.seen.ignored + 1
		Drop(r, id)
		return
	end
	local e = r.entries[id]
	if not e then
		e = {}
		r.entries[id] = e
		r.count = r.count + 1
	end
	e.stacks = A.StacksCount(raw, r.spec.max)
	e.name = name
	e.begin = type(begin) == "number" and begin or 0
	e.finish = type(finish) == "number" and finish or e.begin
	if e.stacks > r.highest then
		r.highest = e.stacks
	end
	if id == r.spec.buffId then
		r.seen.id = r.seen.id + 1
	else
		r.seen.name = r.seen.name + 1
	end
end

local function Clear(r)
	for id in pairs(r.entries) do
		r.entries[id] = nil
	end
	r.count = 0
end

local function ReadSkill(r)
	r.skillDirty = false
	r.skillOn = false
	if not (GetSlotBoundId and A.SkillSlotIndex) then
		return
	end
	local want = r.spec.skillId
	if r.skillName == nil then
		r.skillName = GetAbilityName and GetAbilityName(want) or false
		if r.skillName == "" then
			r.skillName = false
		end
	end
	for _, slot in ipairs(A.SKILL_SLOTS) do
		local id = GetSlotBoundId(A.SkillSlotIndex(slot), A.SkillHotbar(slot))
		if id == want or (r.skillName and type(id) == "number" and id ~= 0 and GetAbilityName and GetAbilityName(id) == r.skillName) then
			r.skillOn = true
			return
		end
	end
end

local function SkillSlotted(r)
	if r.skillDirty then
		ReadSkill(r)
	end
	return r.skillOn
end

-- ---------------------------------------------------------------------------------------
-- Drawing a row
-- ---------------------------------------------------------------------------------------

local function Texture(name, parent, atlas, part, level)
	local c = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
	c:SetTexture(atlas)
	c:SetTextureCoords(part[1] / TEX, part[3] / TEX, part[2] / TEX, part[4] / TEX)
	c:SetDrawLayer(DL_CONTROLS)
	c:SetDrawLevel(level)
	c:SetMouseEnabled(false)
	return c
end

local function Demo(r)
	return r.preview or r.demoStart ~= nil
end

local function DemoLength(spec)
	local s = 0
	for _, d in ipairs(spec.demo) do
		s = s + d.s
	end
	return s
end

-- The made-up stacks of the preview and the test at t seconds: stacks and seconds left, or nil when it is over.
local function DemoAt(r, t)
	local demo = r.spec.demo
	if r.preview then
		t = t % DemoLength(r.spec)
	end
	local start = 0
	for _, d in ipairs(demo) do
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

local function Layout(r)
	local spec, view = r.spec, r.view
	local unit = r.preview and PREVIEW_UNIT or (Setting(r, "Size") or 100) / 100
	r.unit = unit
	local size = spec.size * unit
	local places, width = A.StacksPlaces(spec, unit, view.places)
	local window = view.window
	window:SetDimensions(width, size)
	window:ClearAnchors()
	if r.preview then
		window:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -spec.preview.x, spec.preview.y)
	else
		window:SetAnchor(CENTER, GuiRoot, CENTER, Setting(r, "X"), Setting(r, "Y"))
	end
	view.root:ClearAnchors()
	view.root:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
	view.root:SetDimensions(width, size)
	for i, c in ipairs(view.crystals) do
		local x = places[i]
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
local function Current(r, now)
	if Demo(r) then
		local start = r.demoStart or r.previewStart or now
		local n, left = DemoAt(r, now - start)
		return n, left, now - start
	end
	local n, left = A.StacksNow(r.entries, now)
	return n, left, now
end

-- Draws one frame. Returns whether anything is still moving (the update must go on).
local function Render(r, now)
	local spec, view = r.spec, r.view
	local top = spec.max
	local n, left, t = Current(r, now)
	local moving = Demo(r)
	if n == nil then
		n = 0
	end
	-- lit up: each new crystal swells and glints; a full row makes all of them do it
	if n > r.n then
		for i = r.n + 1, n do
			r.popAt[i] = now
		end
		if n == top then
			for i = 1, top do
				r.popAt[i] = now
			end
		end
	end
	r.n = n
	local alpha = 1
	if r.fadeFrom then
		alpha = max(0, 1 - (now - r.fadeFrom) / FADE_OUT_S)
		moving = true
	elseif r.since and now - r.since < FADE_IN_S then
		alpha = (now - r.since) / FADE_IN_S
		moving = true
	end
	if r.rootA ~= alpha then
		r.rootA = alpha
		view.root:SetAlpha(alpha)
	end
	local blink = A.StacksBlink(left, Setting(r, "Warn") or 0, t)
	if blink < 1 then
		moving = true
	end
	local breathe = 1
	if n == top then
		breathe = 1 - BREATHE_DEPTH * (0.5 + 0.5 * sin(2 * pi * BREATHE_HZ * t))
		moving = true
	end
	local size = spec.size * r.unit
	for i, c in ipairs(view.crystals) do
		local lit = i <= n
		local since = r.popAt[i] and (now - r.popAt[i]) or nil
		local swell, glint = 1, 0
		if lit and since and since < GLINT_S then
			if since < POP_S then
				swell = 1 + POP * sin(pi * since / POP_S)
			end
			glint = sin(pi * since / GLINT_S)
			moving = true
		elseif since and since >= GLINT_S then
			r.popAt[i] = nil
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

local function Wanted(r, now)
	local sv = A.sv
	if not (sv and sv.enabled and Setting(r, "") and r.view.window) then
		return false
	end
	if r.preview then
		return true
	end
	if not r.hud then
		return false
	end
	if r.demoStart then
		return true
	end
	local watch = A.watch
	if watch and watch.dead then
		return false
	end
	if (A.StacksNow(r.entries, now)) > 0 then
		return true
	end
	return Setting(r, "Empty") and watch and watch.inCombat and SkillSlotted(r) or false
end

local function StopTicking(r)
	if r.ticking then
		r.ticking = false
		em:UnregisterForUpdate(r.tickName)
	end
end

local function Stop(r)
	r.view.root:SetHidden(true)
	r.shown, r.since, r.fadeFrom, r.n, r.rootA = false, nil, nil, 0, nil
	for i in pairs(r.popAt) do
		r.popAt[i] = nil
	end
	StopTicking(r)
end

-- Drops what has ended without a FADED.
local function Prune(r, now)
	for id, e in pairs(r.entries) do
		if e.finish > e.begin and e.finish <= now then
			r.entries[id] = nil
			r.count = r.count - 1
		end
	end
end

local function Step(r)
	local now = A.Now()
	r.frames = r.frames + 1
	if r.demoStart and DemoAt(r, now - r.demoStart) == nil then
		r.demoStart = nil
	end
	Prune(r, now)
	local want = Wanted(r, now)
	if not want and not r.fadeFrom and r.shown then
		r.fadeFrom = now
	elseif want and r.fadeFrom then
		r.fadeFrom = nil -- back before it had faded out
		r.since = now
	end
	local moving = Render(r, now)
	if r.fadeFrom and now - r.fadeFrom >= FADE_OUT_S then
		Stop(r)
	elseif not moving then
		StopTicking(r)
	end
end

local function Tick(r)
	local ok, err = pcall(Step, r)
	if not ok then
		A.errors = A.errors + 1
		A.lastError = r.spec.key .. " crystals: " .. tostring(err)
		r.demoStart = nil
		pcall(Stop, r)
	end
end

local function StartTicking(r)
	if not r.ticking then
		r.ticking = true
		em:RegisterForUpdate(r.tickName, TICK_MS, r.tick)
	end
end

-- Shows the row when it is wanted and starts its update when something moves.
local function UpdateState(r)
	if not r.view.window then
		return
	end
	local now = A.Now()
	local want = Wanted(r, now)
	if want and not r.shown then
		r.shown, r.since, r.fadeFrom, r.n, r.rootA = true, now, nil, 0, nil
		r.shows = r.shows + 1
		Layout(r)
		r.view.root:SetHidden(false)
		Render(r, now)
		StartTicking(r)
	elseif r.shown and not (r.preview or r.hud) then
		-- a menu: gone at once
		Stop(r)
	elseif r.shown then
		-- a change: drawn now, and the update goes on while it moves (and fades out when no longer wanted)
		StartTicking(r)
		Tick(r)
	end
end

local function Relayout(r)
	if not r.view.window then
		return
	end
	if r.shown then
		if Wanted(r, A.Now()) then
			Layout(r)
			Render(r, A.Now())
		else
			Stop(r)
		end
	end
	UpdateState(r)
end

local function Preview(r, on)
	if r.preview == on or not r.view.window then
		return
	end
	r.preview = on
	r.previewStart = A.Now()
	Stop(r)
	r.view.window:SetHidden(not (on or r.hud))
	UpdateState(r)
end

local function Test(r)
	if r.preview or not Setting(r, "") then
		return false
	end
	if not r.hud then
		r.testPending = true
		return false
	end
	r.testPending = false
	Stop(r)
	r.demoStart = A.Now()
	UpdateState(r)
	return true
end

local function Line(r)
	local key = r.spec.key
	local sv = A.sv
	local n, left = A.StacksNow(r.entries, A.Now())
	return string.format("%s: on %s, empty sockets %s, blink under %d s, size %d%%, x %d, y %d; stacks now %d%s; %s on a bar %s; events by id %d, by name %d, ignored %d, faded %d; most stacks %d, last raw count %s (\"%s\", id %s); shown %s, preview %s, test %s, %d frames, %d times",
		r.spec.label, sv[key] and "yes" or "no", sv[key .. "Empty"] and "yes" or "no", sv[key .. "Warn"], sv[key .. "Size"], sv[key .. "X"], sv[key .. "Y"],
		n, left and string.format(" (%.1f s left)", left) or "", r.spec.skill, SkillSlotted(r) and "yes" or "no",
		r.seen.id, r.seen.name, r.seen.ignored, r.seen.faded, r.highest, tostring(r.lastRaw), tostring(r.lastName), tostring(r.lastId),
		r.shown and "yes" or "no", r.preview and "yes" or "no", r.demoStart and "yes" or "no", r.frames, r.shows)
end

local function Init(r)
	local spec, view = r.spec, r.view
	local window = _G[spec.window]
	if not window then
		error("the " .. spec.label .. " window is missing: PBsCombatAssistant.xml did not load")
	end
	view.window = window
	local atlas = A.name .. "/assets/" .. spec.atlas
	local root = WINDOW_MANAGER:CreateControl(spec.window .. "Root", window, CT_CONTROL)
	root:SetMouseEnabled(false)
	root:SetHidden(true)
	view.root = root
	r.root = root
	for i = 1, spec.max do
		local base = spec.window .. i
		local c = {
			glow = Texture(base .. "Glow", root, atlas, GLOW, 10),
			socket = Texture(base .. "Socket", root, atlas, SOCKET, 11),
			gem = Texture(base .. "Gem", root, atlas, GEM, 12),
			glint = Texture(base .. "Glint", root, atlas, GLINT, 13),
		}
		c.glow:SetHidden(true)
		c.gem:SetHidden(true)
		c.glint:SetHidden(true)
		view.crystals[i] = c
	end
	local fragment = ZO_SimpleSceneFragment:New(window)
	r.fragment = fragment
	fragment:RegisterCallback("StateChange", function(_, newState)
		if newState == SCENE_FRAGMENT_SHOWN then
			r.hud = true
			if r.testPending then
				Test(r)
			end
		elseif newState == SCENE_FRAGMENT_HIDING or newState == SCENE_FRAGMENT_HIDDEN then
			r.hud = false
		end
		UpdateState(r)
	end)
	HUD_SCENE:AddFragment(fragment)
	HUD_UI_SCENE:AddFragment(fragment)
end

for _, spec in ipairs(SPECS) do
	local r = NewRow(spec)
	r.tick = function()
		Tick(r)
	end
end

-- ---------------------------------------------------------------------------------------
-- All rows (Watch.lua, Ember.lua, Settings.lua, Main.lua call these)
-- ---------------------------------------------------------------------------------------

-- From Watch.lua's effect handler: every effect on the player.
function A:StacksEffect(changeType, name, beginTime, endTime, stackCount, abilityId)
	for _, r in ipairs(rows) do
		if Known(r, abilityId, name) then
			local id = abilityId or name
			if changeType == EFFECT_RESULT_FADED then
				Drop(r, id)
				r.seen.faded = r.seen.faded + 1
			else
				Put(r, id, name, beginTime, endTime, stackCount)
			end
			UpdateState(r)
		end
	end
end

-- Reads what the player has now (after a loading screen, at the start of a fight).
function A:StacksScan()
	for _, r in ipairs(rows) do
		Clear(r)
	end
	if GetNumBuffs and GetUnitBuffInfo then
		for index = 1, GetNumBuffs("player") do
			local name, started, finish, _, stacks, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", index)
			for _, r in ipairs(rows) do
				if Known(r, abilityId, name) then
					Put(r, abilityId or name, name, started, finish, stacks)
				end
			end
		end
	end
	self:StacksUpdateState()
end

-- Death: the stacks are gone.
function A:StacksClear()
	for _, r in ipairs(rows) do
		Clear(r)
	end
	self:StacksUpdateState()
end

-- The stacks, the bars, the fight, the screen changed.
function A:StacksUpdateState()
	for _, r in ipairs(rows) do
		UpdateState(r)
	end
end

-- The settings changed (size, place, the switches).
function A:StacksLayout()
	for _, r in ipairs(rows) do
		Relayout(r)
	end
end

function A:StacksPreview(on)
	on = on and true or false
	for _, r in ipairs(rows) do
		Preview(r, on)
	end
end

-- The test: every row fills up, runs out and goes, on the game screen.
function A:StacksTest()
	for _, r in ipairs(rows) do
		Test(r)
	end
end

-- Is the row's skill on a bar (read again only after a slot's content changed).
function A:StacksSkillSlotted(key)
	return SkillSlotted(A[key])
end

-- /pbca status: one line a row.
function A:StacksLines()
	local lines = {}
	for i, r in ipairs(rows) do
		lines[i] = Line(r)
	end
	return lines
end

function A:InitStacks()
	for _, r in ipairs(rows) do
		Init(r)
	end
	-- a slot's content changed: the skills are looked for again when next asked (swapping bars changes nothing)
	local function changed()
		for _, r in ipairs(rows) do
			r.skillDirty = true
		end
		A:StacksUpdateState()
	end
	local events = { EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, EVENT_ACTION_SLOT_UPDATED }
	for i, event in ipairs(events) do
		if event then
			em:RegisterForEvent(NS_BARS .. i, event, A.Guard(changed))
		end
	end
end

PBS_COMBAT_ASSISTANT_MARK("Crystals")
