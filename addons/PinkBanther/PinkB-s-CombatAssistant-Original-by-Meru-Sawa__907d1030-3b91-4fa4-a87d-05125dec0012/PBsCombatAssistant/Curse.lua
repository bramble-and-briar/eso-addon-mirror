-- The curse timer: after the player has cursed an enemy (the Sorcerer's Daedric Curse, Haunting Curse or Daedric
-- Prey), a tile with the skill's icon counts down to the explosion. Both designs.
--
--   counting down     a violet tile with the seconds to the next explosion, in tenths; yellow in the last second
--   the explosion     a violet flash round the tile; the number stands at 0.0 for a moment
--   Haunting Curse    explodes twice: two crystals beside the icon, one lit for every explosion still to come, and
--                     the number starts again for the second one
--   target dead, curse removed    the tile goes at once, without a flash: nothing will explode
--
-- ---------------------------------------------------------------------------------------
-- WHERE THE TIME COMES FROM (not measured on a PS5 yet: /pbca curse lists what the game told)
-- ---------------------------------------------------------------------------------------
--
-- EVENT_EFFECT_CHANGED for the curses' ability ids, filtered by the engine (one registration an id), with the
-- player as the source: another Sorcerer's curse is not ours. The curse is an effect on the enemy whose end is the
-- explosion. Haunting Curse is two effects one after the other: 24330 up to the first explosion, 89491 up to the
-- second (the ids LuiExtended and FancyActionBar+ follow; lengths from UESP's mined skills). 24330's own length is
-- given as 12 s there, the whole of it, so its end is never taken later than 3.5 s after its start.
--
-- Only one curse can be active at a time, so there is one state: the newest. A cast on another enemy replaces it;
-- the FADED of the old one (another unit, slot or id) is then not ours. Should no FADED come, the end time does it.

local A = PBS_COMBAT_ASSISTANT
local em = EVENT_MANAGER

local WINDOW_NAME = "PBsCombatAssistantCurse"
local TICK_NAME = A.name .. "Curse"
local NS = A.name .. "CurseEffect"
local TICK_MS = 50
-- seconds = how long the game's text says it takes (used when the event tells no end, and as 24330's limit);
-- lit = the explosions still to come, of = out of how many; icon = the ability whose icon is shown
local CURSES = {
	[24326] = { seconds = 6, lit = 1, of = 1, icon = 24326 }, -- Daedric Curse
	[24328] = { seconds = 6, lit = 1, of = 1, icon = 24328 }, -- Daedric Prey
	[24330] = { seconds = 3.5, lit = 2, of = 2, icon = 24330, limit = true }, -- Haunting Curse, to the first explosion
	[89491] = { seconds = 8.5, lit = 1, of = 2, icon = 24330 }, -- Haunting Curse, to the second
	[237876] = { seconds = 6, lit = 1, of = 1, icon = 237876 }, -- Daedric Curse of the Vengeance campaigns
}
local ORDER = { 24326, 24328, 24330, 89491, 237876 }
local FIRST, SECOND = 24330, 89491
A.CURSES = CURSES

local WARN_S = 1 -- the last second is yellow
local ON_TIME_S = 0.3 -- gone this close to the end = it exploded, earlier = it was removed
local SAME_S = 0.1 -- told again with the same end
local RECAST_S = 0.25 -- a FADED this soon after the cast is the old curse's, which the new one replaced
local HOLD_S = 0.6 -- the 0.0 stays this long after the explosion ...
local HOLD_FIRST_S = 1.0 -- ... and a little longer after Haunting Curse's first, until the second effect is told
local OUT_S = 0.25 -- the end of that: fading out
local FLASH_S = 0.5
local FLASH_FROM, FLASH_TO = 1.6, 2.8 -- the flash's size in tiles
local PIP_U, PIP_X, PIP_Y = 20, 16, 19 -- a crystal's size, its middle from the tile's side and top (units)
local ATLAS, TEX = A.name .. "/assets/bound.dds", 256
local SOCKET, GEM, GLOW = { 0, 0, 128, 128 }, { 128, 0, 256, 128 }, { 0, 128, 128, 256 }
local PREVIEW = { x = 742, y = 270 } -- from the right and the top edge: left of the crystals' previews
local DEMO_LOOP_S = 14
local LOG_MAX = 12

local floor, max, min = math.floor, math.max, math.min

local curse = {
	hud = false,
	preview = false,
	previewStart = nil,
	demoStart = nil,
	testPending = false,
	shown = false,
	ticking = false,
	-- the curse that runs, or the one that has just exploded
	id = nil,
	running = false,
	slot = nil,
	unitId = nil,
	castAt = nil,
	finish = nil, -- when it explodes / exploded
	flashAt = nil, -- the last explosion
	-- for /pbca status and /pbca curse
	seen = { own = 0, others = 0, faded = 0, removed = 0, stale = 0 },
	explosions = 0,
	frames = 0,
	log = {},
	view = {},
}
A.curse = curse
local view = curse.view

-- ---------------------------------------------------------------------------------------
-- Pure parts
-- ---------------------------------------------------------------------------------------

-- When the curse explodes, from what the event told.
function A.CurseFinish(id, begin, finish, now)
	local c = CURSES[id]
	if type(begin) ~= "number" or type(finish) ~= "number" or finish <= begin then
		return now + c.seconds
	end
	if c.limit then
		return min(finish, begin + c.seconds)
	end
	return finish
end

-- The tile's state and number (tenths of a second).
function A.CurseFace(left)
	left = max(0, left)
	return left < WARN_S and "warn" or "curse", min(99, floor(left * 10 + 1e-6))
end

-- The made-up Haunting Curse of the preview and the test: id, seconds left, seconds since the last explosion (nil =
-- none yet); nothing when it is over.
function A.CurseDemo(t)
	local first, second = CURSES[FIRST].seconds, CURSES[SECOND].seconds
	if t < first then
		return FIRST, first - t, nil
	elseif t < first + second then
		return SECOND, first + second - t, t - first
	elseif t < first + second + HOLD_S then
		return SECOND, 0, t - first - second
	end
	return nil
end

-- ---------------------------------------------------------------------------------------
-- The state
-- ---------------------------------------------------------------------------------------

local function Explode(at)
	curse.running = false
	curse.finish = at
	curse.flashAt = at
	curse.explosions = curse.explosions + 1
end

local function Forget()
	curse.id, curse.running, curse.slot, curse.unitId, curse.castAt, curse.finish, curse.flashAt = nil, false, nil, nil, nil, nil, nil
end

-- What is on the screen now: id, seconds left, seconds since the last explosion; nil = nothing.
local function Current(now)
	if curse.preview then
		return A.CurseDemo((now - curse.previewStart) % DEMO_LOOP_S)
	elseif curse.demoStart then
		return A.CurseDemo(now - curse.demoStart)
	end
	if not curse.id then
		return nil
	end
	if curse.running and now >= curse.finish then
		Explode(curse.finish)
	end
	local age = curse.flashAt and now - curse.flashAt or nil
	if curse.running then
		return curse.id, curse.finish - now, age
	end
	if age < (curse.id == FIRST and HOLD_FIRST_S or HOLD_S) then
		return curse.id, 0, age
	end
	Forget()
	return nil
end

-- ---------------------------------------------------------------------------------------
-- Drawing
-- ---------------------------------------------------------------------------------------

local function Texture(name, part, level)
	local c = WINDOW_MANAGER:CreateControl(name, view.root, CT_TEXTURE)
	c:SetTexture(ATLAS)
	c:SetTextureCoords(part[1] / TEX, part[3] / TEX, part[2] / TEX, part[4] / TEX)
	c:SetDrawLayer(DL_CONTROLS)
	c:SetDrawLevel(level)
	c:SetMouseEnabled(false)
	c:SetHidden(true)
	return c
end

local function Layout()
	local T = PBS_COMBAT_ASSISTANT_MERU.tile
	local unit = curse.preview and 1 or A.sv.curseSize / 100
	curse.unit = unit
	local w, h = T.w * unit, T.h * unit
	local window = view.window
	window:SetDimensions(w, h)
	window:ClearAnchors()
	if curse.preview then
		window:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -PREVIEW.x, PREVIEW.y)
	else
		window:SetAnchor(CENTER, GuiRoot, CENTER, A.sv.curseX, A.sv.curseY)
	end
	view.root:ClearAnchors()
	view.root:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
	view.root:SetDimensions(w, h)
	local tile = view.tile
	tile.root:ClearAnchors()
	tile.root:SetAnchor(TOPLEFT, view.root, TOPLEFT, 0, 0)
	tile.root:SetDimensions(w, h)
	tile.state, tile.value, tile.count, tile.scale = nil, nil, 0, 1
	A.MeruKit.Place(tile, unit, 1)
	view.flash:ClearAnchors()
	view.flash:SetAnchor(CENTER, view.root, CENTER, 0, 0)
	for i, pip in ipairs(view.pips) do
		local x = (i == 1 and PIP_X or T.w - PIP_X) * unit
		for _, c in ipairs({ pip.socket, pip.gem }) do
			c:ClearAnchors()
			c:SetAnchor(CENTER, view.root, TOPLEFT, x, PIP_Y * unit)
			c:SetDimensions(PIP_U * unit, PIP_U * unit)
		end
	end
	view.icon, view.lit, view.of, view.alpha, view.flashing = nil, nil, nil, nil, nil
end

local function ShowIcon(id)
	if view.icon == id then
		return
	end
	view.icon = id
	local path = GetAbilityIcon and GetAbilityIcon(id)
	local good = type(path) == "string" and path ~= ""
	if good then
		view.tile.icon:SetTexture(path)
	end
	view.tile.icon:SetHidden(not good)
end

-- Draws one frame; each control is written only when what it shows changes.
local function Render(id, left, age)
	local c = CURSES[id]
	ShowIcon(c.icon)
	local state, value = A.CurseFace(left)
	A.MeruKit.Show(view.tile, state, value, curse.unit)
	-- the crystals: the explosion that has just happened is no longer to come
	local lit = left > 0 and c.lit or c.lit - 1
	if view.lit ~= lit or view.of ~= c.of then
		view.lit, view.of = lit, c.of
		for i, pip in ipairs(view.pips) do
			pip.socket:SetHidden(c.of < 2)
			pip.gem:SetHidden(c.of < 2 or i > lit)
		end
	end
	-- the flash
	local flashing = age ~= nil and age < FLASH_S
	if flashing then
		local k = age / FLASH_S
		local size = PBS_COMBAT_ASSISTANT_MERU.tile.w * curse.unit * (FLASH_FROM + (FLASH_TO - FLASH_FROM) * k)
		view.flash:SetDimensions(size, size)
		view.flash:SetAlpha(1 - k)
	end
	if view.flashing ~= flashing then
		view.flashing = flashing
		view.flash:SetHidden(not flashing)
	end
	-- after the last explosion the tile fades out
	local alpha = 1
	if left <= 0 and id ~= FIRST then
		alpha = max(0, min(1, (HOLD_S - age) / OUT_S))
	end
	if view.alpha ~= alpha then
		view.alpha = alpha
		view.root:SetAlpha(alpha)
	end
end

local function Allowed()
	local sv = A.sv
	if not (sv and sv.enabled and sv.curse and view.window) then
		return false
	end
	return curse.preview or curse.hud
end

local function Hide()
	curse.shown = false
	view.root:SetHidden(true)
end

local function StopTicking()
	if curse.ticking then
		curse.ticking = false
		em:UnregisterForUpdate(TICK_NAME)
	end
end

-- One step: what is to be shown, drawn; the update stops when there is nothing left to come.
local function Step()
	local id, left, age
	if Allowed() then
		id, left, age = Current(A.Now())
		if not id then
			curse.demoStart = nil
		end
	end
	if id then
		if not curse.shown then
			curse.shown = true
			Layout()
			view.root:SetHidden(false)
		end
		curse.frames = curse.frames + 1
		Render(id, left, age)
		return
	end
	if curse.shown then
		Hide()
	end
	if not (curse.preview and Allowed()) then
		StopTicking()
	end
end

local function Tick()
	local ok, err = pcall(Step)
	if not ok then
		A.errors = A.errors + 1
		A.lastError = "curse: " .. tostring(err)
		curse.demoStart = nil
		Forget()
		pcall(Hide)
		StopTicking()
	end
end

-- Something changed: drawn now, and the update runs while there is something to show.
function A:CurseUpdateState()
	if not view.window then
		return
	end
	if Allowed() and (curse.preview or curse.demoStart or curse.id) and not curse.ticking then
		curse.ticking = true
		em:RegisterForUpdate(TICK_NAME, TICK_MS, Tick)
	end
	Tick()
end

-- ---------------------------------------------------------------------------------------
-- The event
-- ---------------------------------------------------------------------------------------

local function Log(now, what, id, slot, unitId, unitName, unitTag, begin, finish, sourceType)
	local log = curse.log
	local entry = #log >= LOG_MAX and table.remove(log, 1) or {}
	entry.at, entry.what, entry.id, entry.slot, entry.unitId, entry.unitName, entry.unitTag, entry.source = now, what, id, slot, unitId, unitName, unitTag, sourceType
	entry.length = type(begin) == "number" and type(finish) == "number" and finish - begin or nil
	log[#log + 1] = entry
end

-- (eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType,
--  effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)
local function OnCurse(_, changeType, slot, _, unitTag, begin, finish, _, _, _, _, _, _, unitName, unitId, id, sourceType)
	local now = A.Now()
	if sourceType ~= COMBAT_UNIT_TYPE_PLAYER then
		curse.seen.others = curse.seen.others + 1
		Log(now, "someone else's", id, slot, unitId, unitName, unitTag, begin, finish, sourceType)
		return
	end
	local seen = curse.seen
	if changeType == EFFECT_RESULT_FADED then
		seen.faded = seen.faded + 1
		Log(now, "faded", id, slot, unitId, unitName, unitTag, begin, finish, sourceType)
		if not (curse.running and curse.id == id and curse.unitId == unitId and curse.slot == slot) or now - curse.castAt < RECAST_S then
			seen.stale = seen.stale + 1
			return
		end
		if now >= curse.finish - ON_TIME_S then
			Explode(min(now, curse.finish))
		else
			seen.removed = seen.removed + 1
			Forget()
		end
		A:CurseUpdateState()
		return
	end
	seen.own = seen.own + 1
	Log(now, "on", id, slot, unitId, unitName, unitTag, begin, finish, sourceType)
	local ends = A.CurseFinish(id, begin, finish, now)
	if ends <= now then
		return
	end
	if curse.running and curse.id == id and curse.unitId == unitId and math.abs(curse.finish - ends) < SAME_S then
		curse.slot = slot
		return -- told again
	end
	if id == SECOND then
		-- the first explosion, if the clock had not come to it yet
		if curse.running and curse.id == FIRST then
			Explode(now)
		end
	else
		curse.flashAt = nil
	end
	curse.id, curse.running, curse.slot, curse.unitId, curse.castAt, curse.finish = id, true, slot, unitId, now, ends
	A:CurseUpdateState()
end

-- ---------------------------------------------------------------------------------------
-- Called from Watch.lua, Ember.lua, Settings.lua, Main.lua
-- ---------------------------------------------------------------------------------------

-- Death, a loading screen: nothing is known to explode any more.
function A:CurseClear()
	Forget()
	self:CurseUpdateState()
end

-- The settings changed.
function A:CurseLayout()
	if curse.shown then
		Hide() -- laid out anew when shown again, at once if it still is wanted
	end
	self:CurseUpdateState()
end

function A:CursePreview(on)
	on = on and true or false
	if curse.preview == on or not view.window then
		return
	end
	curse.preview = on
	curse.previewStart = A.Now()
	view.window:SetHidden(not (on or curse.hud))
	self:CurseLayout()
end

function A:CurseTest()
	if curse.preview or not self.sv.curse then
		return false
	end
	if not curse.hud then
		curse.testPending = true
		return false
	end
	curse.testPending = false
	curse.demoStart = A.Now()
	self:CurseUpdateState()
	return true
end

-- /pbca status
function A:CurseLine()
	local sv, seen = self.sv, curse.seen
	return string.format("curse timer: on %s, size %d%%, x %d, y %d; running %s; curses told %d, faded %d (removed early %d, not the running one %d), someone else's %d, explosions %d; shown %s, preview %s, test %s, %d frames",
		sv.curse and "yes" or "no", sv.curseSize, sv.curseX, sv.curseY,
		curse.running and string.format("%d (%.1f s left)", curse.id, curse.finish - A.Now()) or "none",
		seen.own, seen.faded, seen.removed, seen.stale, seen.others, curse.explosions,
		curse.shown and "yes" or "no", curse.preview and "yes" or "no", curse.demoStart and "yes" or "no", curse.frames)
end

-- /pbca curse: the last events, oldest first.
function A:CurseLines()
	local lines, now = {}, A.Now()
	for i, e in ipairs(curse.log) do
		lines[i] = string.format("%.2f s ago: curse %s, id %s, length %s, on \"%s\" (unit %s, slot %s, tag \"%s\"), source %s", now - e.at, e.what, tostring(e.id),
			e.length and string.format("%.2f s", e.length) or "none", tostring(e.unitName), tostring(e.unitId), tostring(e.slot), tostring(e.unitTag), tostring(e.source))
	end
	return lines
end

function A:InitCurse()
	local window = _G[WINDOW_NAME]
	if not window then
		error("the curse window is missing: PBsCombatAssistant.xml did not load")
	end
	local root = WINDOW_MANAGER:CreateControl(WINDOW_NAME .. "Root", window, CT_CONTROL)
	root:SetMouseEnabled(false)
	root:SetHidden(true)
	view.root = root
	view.flash = Texture(WINDOW_NAME .. "Flash", GLOW, 9)
	view.tile = A.MeruKit.NewTile(WINDOW_NAME .. "Tile", root, "curse", nil)
	view.pips = {}
	for i = 1, 2 do
		view.pips[i] = { socket = Texture(WINDOW_NAME .. "Socket" .. i, SOCKET, 12), gem = Texture(WINDOW_NAME .. "Gem" .. i, GEM, 13) }
	end
	view.window = window
	local fragment = ZO_SimpleSceneFragment:New(window)
	fragment:RegisterCallback("StateChange", function(_, newState)
		if newState == SCENE_FRAGMENT_SHOWN then
			curse.hud = true
			if curse.testPending then
				A:CurseTest()
			end
		elseif newState == SCENE_FRAGMENT_HIDING or newState == SCENE_FRAGMENT_HIDDEN then
			curse.hud = false
			curse.demoStart = nil -- a test stops when the game screen goes
		end
		A:CurseUpdateState()
	end)
	HUD_SCENE:AddFragment(fragment)
	HUD_UI_SCENE:AddFragment(fragment)
	for _, id in ipairs(ORDER) do
		em:RegisterForEvent(NS .. id, EVENT_EFFECT_CHANGED, A.Guard(OnCurse))
		em:AddFilterForEvent(NS .. id, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, id)
	end
end

PBS_COMBAT_ASSISTANT_MARK("Curse")
