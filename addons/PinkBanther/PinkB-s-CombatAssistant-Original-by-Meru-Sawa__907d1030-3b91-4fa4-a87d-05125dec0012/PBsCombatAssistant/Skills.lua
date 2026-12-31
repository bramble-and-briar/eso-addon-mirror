-- The skill tiles: a row of tiles in the Meru-Sawa look (Tiles.lua's pictures, colours and drawing, A.MeruKit),
-- one for each skill slot the player picked, with the slot's skill icon at the top and below it:
--
--   the longer (the default)  the longer of the skill's cooldown and its effect timer, so that recasting it keeps
--                             the effect up all the time: light blue, yellow with tenths under the limit
--                             (skillWarn), then "OK" in mint green = cast it now. The icon is greyed out while the
--                             cooldown is the longer one (the skill cannot be used yet), in colour otherwise.
--   effect                    only the effect timer, like a buff tile: light blue, yellow, OFF
--   an empty slot           a grey dash and no icon
--
-- The row is there in both designs, on the game screen only and (with "only in combat") only in a fight, like the
-- buff tiles; none picked = no row, and nothing runs. Its update runs every 100 ms while it is up and changes a
-- control only when what it shows changes.
--
-- WHERE THE NUMBERS COME FROM (the client's own action bar reads the same):
--   GetSlotCooldownInfo(slot, hotbar)  remain / duration in ms and whether it is only the global cooldown (that one
--                                      is left out: every skill has it for a second after any cast)
--   GetActionSlotEffectTimeRemaining   the effect timer of a slot, for either bar
--   GetSlotTexture / IsSlotUsed        the icon and whether a skill is slotted, read again when the bars change
-- Slots: the client counts ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1 .. + 5 for the five skills and
-- ACTION_BAR_ULTIMATE_SLOT_INDEX + 1 for the ultimate; HOTBAR_CATEGORY_PRIMARY / _BACKUP are the front and back bar.
-- Not measured on a console: whether the back bar's cooldown is answered while the front bar is up, and whether the
-- effect timer of a skill whose effect sits on an enemy (a DoT) is the one the slot answers.
--
-- THE PICKS FOLLOW THE SKILL SETUP: the tiles follow slots, but which slots are picked is remembered per setup of
-- the two bars (per character, A.csv.setups). A setup is known by what sits in its twelve slots (GetSlotBoundId,
-- joined: "id,id,...,id"). When the bars change (the Armory, PB's Equipment Changer, or by hand), the check waits
-- until they have been still for SETTLE_MS (the Equipment Changer slots one skill at a time), then:
--   a setup seen before   its picks are put back
--   a new setup           it starts with the picks as they are now
-- and a pick changed in the panel is saved for the setup on the bars. A morph or a rank changes a slot's ability
-- id, so the setup counts as new (it starts from the picks as they were). At most MAX_SETUPS are kept; the one
-- unused longest goes first. Empty bars (a loading screen) are not a setup. Unmeasured on a console: whether the
-- slots read right while the Armory swaps, and whether SETTLE_MS is long enough.

local A = PBS_COMBAT_ASSISTANT
local em = EVENT_MANAGER

local WINDOW_NAME = "PBsCombatAssistantSkills"
local TICK_NAME = A.name .. "Skills"
local NS_BARS = A.name .. "Bars"
local TICK_MS = 100
local MAX_TILES = 12
local PREVIEW_ANCHOR = { x = 60, y = 80 } -- from the right and the top edge of the screen: clear of the settings list
local PREVIEW_UNIT_MAX = 1.5
local PREVIEW_MAX_W = 800 -- the free area at the right of the settings panel
local DEMO_S = 14
local ICON_COOLING = 0.55 -- the brightness of a cooling skill's icon
local SETUP_NAME = A.name .. "Setup"
local SETTLE_MS = 1500
local MAX_SETUPS = 30
A.MAX_SETUPS = MAX_SETUPS

local floor, min, sin = math.floor, math.min, math.sin

local skills = {
	hud = false,
	preview = false,
	previewStart = nil,
	demoStart = nil,
	testPending = false,
	shown = false,
	ticking = false,
	iconsDirty = true, -- the bars changed: read the icons and the slots' emptiness again
	pool = {}, -- position -> tile (made when first needed, never more than MAX_TILES)
	order = {}, -- position -> the slot it follows (an entry of A.SKILL_SLOTS)
	count = 0,
	-- counted for /pbca status
	frames = 0,
	pops = 0,
	setupWaiting = false, -- the bars changed: the setup is checked once they are still
	setupsLoaded = 0, -- picks put back for a setup seen before
	setupsNew = 0, -- setups seen for the first time
}
A.skills = skills

local view = {}

-- ---------------------------------------------------------------------------------------
-- What a tile shows. Pure: the offline tests call it with made-up numbers.
-- ---------------------------------------------------------------------------------------

-- mode 1 = the longer of cooldown and effect, 2 = effect only; empty = no skill in the slot; left = seconds
-- (nil = nothing running);
-- limit = the seconds under which it turns yellow. Returns the state and the value, as A.TileFace does.
function A.SkillFace(mode, empty, left, limit)
	local K = A.MeruKit
	if empty then
		return "gone", K.DASH
	end
	if mode == 1 and (left == nil or left <= 0) then
		return "ready", K.READY
	end
	return A.TileFace(left, limit)
end

-- The made-up times of the preview and the test, per position: a cooldown runs down, then it is ready a while.
function A.SkillDemoLeft(position, t)
	local period = 9 + 2 * ((position - 1) % 3)
	local left = (period - 3) - ((t + 1.3 * (position - 1)) % period)
	if left <= 0 then
		return nil
	end
	return left
end

-- ---------------------------------------------------------------------------------------
-- The slots
-- ---------------------------------------------------------------------------------------

local function SlotIndex(slot)
	if slot.n then
		return (ACTION_BAR_FIRST_NORMAL_SLOT_INDEX or 2) + slot.n
	end
	return (ACTION_BAR_ULTIMATE_SLOT_INDEX or 7) + 1
end

local function Hotbar(slot)
	if slot.back then
		return HOTBAR_CATEGORY_BACKUP or 1
	end
	return HOTBAR_CATEGORY_PRIMARY or 0
end
A.SkillSlotIndex, A.SkillHotbar = SlotIndex, Hotbar -- Crystals.lua looks for Molten Whip and Bound Armaments on the bars

-- Seconds of cooldown left on the slot (the global cooldown left out), nil = none.
local function CooldownLeft(index, bar)
	if not GetSlotCooldownInfo then
		return nil
	end
	local remain, duration, global = GetSlotCooldownInfo(index, bar)
	if global or type(remain) ~= "number" or remain <= 0 or type(duration) ~= "number" or duration <= 0 then
		return nil
	end
	return remain / 1000
end

-- Seconds the slot's effect has left, nil = none.
local function EffectLeft(index, bar)
	if not GetActionSlotEffectTimeRemaining then
		return nil
	end
	local ms = GetActionSlotEffectTimeRemaining(index, bar)
	if type(ms) ~= "number" or ms <= 0 then
		return nil
	end
	return ms / 1000
end

-- What the tile counts down: mode 1 the longer of the cooldown and the effect, mode 2 the effect. The second
-- answer says whether the cooldown is what is counted (the skill cannot be used yet).
local function SlotLeft(slot, mode)
	local index, bar = SlotIndex(slot), Hotbar(slot)
	local effect = EffectLeft(index, bar)
	if mode == 2 then
		return effect, false
	end
	local cooldown = CooldownLeft(index, bar)
	if cooldown and (not effect or cooldown >= effect) then
		return cooldown, true
	end
	return effect, false
end

-- The icon and whether a skill is in the slot, read when the bars have changed (not every update).
local function ReadIcons()
	for position = 1, skills.count do
		local slot, tile = skills.order[position], skills.pool[position]
		local index, bar = SlotIndex(slot), Hotbar(slot)
		local used = true
		if IsSlotUsed then
			used = IsSlotUsed(index, bar) and true or false
		end
		local texture = used and GetSlotTexture and GetSlotTexture(index, bar) or ""
		if type(texture) ~= "string" or texture == "" then
			used = false
		end
		tile.empty = not used
		if used and texture ~= tile.iconPath then
			tile.icon:SetTexture(texture)
			tile.icon:SetTextureCoords(0, 1, 0, 1)
			tile.iconPath = texture
		end
		tile.icon:SetHidden(not used)
	end
	skills.iconsDirty = false
end

-- ---------------------------------------------------------------------------------------
-- The row
-- ---------------------------------------------------------------------------------------

local function TileAt(position)
	local tile = skills.pool[position]
	if not tile then
		tile = A.MeruKit.NewTile(WINDOW_NAME .. "Tile" .. position, view.box, position, nil)
		skills.pool[position] = tile
	end
	return tile
end

-- The slots picked, in A.SKILL_SLOTS order.
local function Picked()
	local n = 0
	for _, slot in ipairs(A.SKILL_SLOTS) do
		if A:Get(slot.key) and n < MAX_TILES then
			n = n + 1
			skills.order[n] = slot
		end
	end
	for i = #skills.order, n + 1, -1 do
		skills.order[i] = nil
	end
	skills.count = n
	return n
end

local function Unit()
	local u = (A.sv and A.sv.skillSize or 100) / 100
	if skills.preview then
		local T = PBS_COMBAT_ASSISTANT_MERU.tile
		local natural = skills.count * T.w + math.max(0, skills.count - 1) * A.MeruKit.GAP
		u = min(u, PREVIEW_UNIT_MAX, PREVIEW_MAX_W / math.max(1, natural))
	end
	return u
end

local function Layout()
	local window = view.window
	if not window then
		return
	end
	local unit = Unit()
	local T = PBS_COMBAT_ASSISTANT_MERU.tile
	local gap = A.MeruKit.GAP
	for position = 1, skills.count do
		local tile = TileAt(position)
		tile.root:SetHidden(false)
		tile.root:ClearAnchors()
		tile.root:SetAnchor(TOPLEFT, view.box, TOPLEFT, (position - 1) * (T.w + gap) * unit, 0)
		tile.root:SetDimensions(T.w * unit, T.h * unit)
		A.MeruKit.Place(tile, unit, 1)
	end
	for position = skills.count + 1, #skills.pool do
		skills.pool[position].root:SetHidden(true)
	end
	local w = math.max(1, skills.count * T.w + math.max(0, skills.count - 1) * gap) * unit
	local h = T.h * unit
	window:SetDimensions(w, h)
	window:ClearAnchors()
	if skills.preview then
		window:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -PREVIEW_ANCHOR.x, PREVIEW_ANCHOR.y)
	else
		window:SetAnchor(BOTTOM, GuiRoot, BOTTOM, A.sv.skillX, -A.sv.skillY)
	end
	view.box:ClearAnchors()
	view.box:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
	view.box:SetDimensions(w, h)
	skills.iconsDirty = true
end

local function Demo()
	return skills.preview or skills.demoStart ~= nil
end

-- A cooling skill's icon is greyed out; a ready one, or one whose effect is shown, is in colour.
local function TintIcon(tile, cooling)
	if tile.cooling == cooling then
		return
	end
	tile.cooling = cooling
	local icon = tile.icon
	if icon.SetDesaturation then
		icon:SetDesaturation(cooling and 1 or 0)
	end
	local k = cooling and ICON_COOLING or 1
	icon:SetColor(k, k, k, 1)
end

function A:SkillsRender(now)
	if skills.iconsDirty then
		ReadIcons()
	end
	local unit = Unit()
	local demo = Demo()
	local t = demo and (now - (skills.demoStart or skills.previewStart or now)) or 0
	local mode, limit = self.sv.skillMode or 1, self.sv.skillWarn or 5
	local K = A.MeruKit
	for position = 1, skills.count do
		local tile = skills.pool[position]
		local left, cooling = nil, false
		if demo then
			left = A.SkillDemoLeft(position, t)
			cooling = position % 2 == 0 -- the made-up times: every second tile counts a cooldown
		elseif not tile.empty then
			left, cooling = SlotLeft(skills.order[position], mode)
		end
		local state, value = A.SkillFace(mode, tile.empty, left, limit)
		-- running out, or ready again: the number swells once
		local before = tile.state
		if before ~= nil and before ~= state and (state == "warn" or (state == "ready" and before ~= "gone")) then
			tile.popAt = now
			skills.pops = skills.pops + 1
		end
		K.Show(tile, state, value, unit)
		TintIcon(tile, cooling and (state == "run" or state == "warn"))
		if tile.popAt then
			local k = (now - tile.popAt) / K.POP_S
			if k >= 1 then
				tile.popAt = nil
				K.Place(tile, unit, 1)
			else
				K.Place(tile, unit, 1 + K.POP_GROW * sin(math.pi * k))
			end
		end
	end
end

local function Wanted()
	local sv = A.sv
	if not (sv and sv.enabled and view.window) or skills.count == 0 then
		return false
	end
	if skills.preview then
		return true
	end
	if not skills.hud then
		return false
	end
	if skills.demoStart then
		return true
	end
	local watch = A.watch
	if watch and watch.dead then
		return false
	end
	return (watch and watch.inCombat) or not sv.combatOnly
end

local function Forget()
	for _, tile in pairs(skills.pool) do
		tile.state, tile.value, tile.popAt, tile.scale, tile.count, tile.cooling = nil, nil, nil, 1, 0, nil
	end
end

local function Tick()
	local now = A.Now()
	if skills.demoStart and now - skills.demoStart >= DEMO_S then
		skills.demoStart = nil
		A:SkillsUpdateState()
		if not skills.shown then
			return
		end
	end
	skills.frames = skills.frames + 1
	A:SkillsRender(now)
end

local function SafeTick()
	local ok, err = pcall(Tick)
	if not ok then
		A.errors = A.errors + 1
		A.lastError = "skills: " .. tostring(err)
		skills.demoStart = nil
		pcall(Forget)
	end
end

-- Shows or hides the row and starts or stops its update; called when something it depends on changes.
function A:SkillsUpdateState()
	if not view.window then
		return
	end
	Picked()
	local want = Wanted()
	if want then
		Layout()
		Forget()
		view.box:SetHidden(false)
		self:SkillsRender(A.Now())
	else
		view.box:SetHidden(true)
		skills.demoStart = nil
	end
	skills.shown = want
	if want and not skills.ticking then
		skills.ticking = true
		em:RegisterForUpdate(TICK_NAME, TICK_MS, SafeTick)
	elseif not want and skills.ticking then
		skills.ticking = false
		em:UnregisterForUpdate(TICK_NAME)
	end
end

function A:SkillsPreview(on)
	on = on and true or false
	if skills.preview == on or not view.window then
		return
	end
	skills.preview = on
	skills.previewStart = A.Now()
	view.window:SetHidden(not (on or skills.hud))
	self:SkillsUpdateState()
end

-- The test: the made-up times for a few seconds on the game screen (with the buff tiles' or Ember's test).
function A:SkillsTest()
	if skills.preview then
		return false
	end
	if not skills.hud then
		skills.testPending = true
		return false
	end
	skills.testPending = false
	skills.demoStart = A.Now()
	self:SkillsUpdateState()
	return true
end

-- ---------------------------------------------------------------------------------------
-- The picks per skill setup
-- ---------------------------------------------------------------------------------------

-- What sits in the twelve slots, as one string; nil = both bars empty (not a setup).
function A.SkillSetupKey()
	if not GetSlotBoundId then
		return nil
	end
	local parts, any = {}, false
	for i, slot in ipairs(A.SKILL_SLOTS) do
		local index, bar = SlotIndex(slot), Hotbar(slot)
		local id = GetSlotBoundId(index, bar)
		if type(id) ~= "number" then
			id = 0
		end
		if id ~= 0 then
			any = true
		end
		parts[i] = tostring(id)
	end
	if not any then
		return nil
	end
	return table.concat(parts, ",")
end

-- The picks as one string of twelve "0"/"1", in A.SKILL_SLOTS order, and back.
function A:SkillPicksString()
	local out = {}
	for i, slot in ipairs(A.SKILL_SLOTS) do
		out[i] = self:Get(slot.key) and "1" or "0"
	end
	return table.concat(out)
end

local function PutPicks(csv, picks)
	for i, slot in ipairs(A.SKILL_SLOTS) do
		csv[slot.key] = picks:sub(i, i) == "1"
	end
end

-- Saves the picks for the setup on the bars (called when a pick changes in the panel).
function A:SkillsSavePicks()
	local csv = self.csv
	if not csv or not csv.setup or not csv.setups then
		return
	end
	local entry = csv.setups[csv.setup]
	if entry then
		entry.picks = self:SkillPicksString()
	end
end

-- Drops the setups unused longest, down to MAX_SETUPS.
local function Prune(setups)
	local n = 0
	for _ in pairs(setups) do
		n = n + 1
	end
	while n > MAX_SETUPS do
		local oldKey, oldUsed
		for key, entry in pairs(setups) do
			if oldUsed == nil or entry.used < oldUsed or (entry.used == oldUsed and key < oldKey) then
				oldKey, oldUsed = key, entry.used
			end
		end
		setups[oldKey] = nil
		n = n - 1
	end
end

-- The bars are still: the setup on them gets its picks back, or is remembered with the picks as they are.
function A:SkillsCheckSetup()
	local csv = self.csv
	if not csv then
		return false
	end
	local key = A.SkillSetupKey()
	if not key then
		return false
	end
	csv.setups = csv.setups or {}
	csv.setupSeq = (csv.setupSeq or 0) + 1
	local entry = csv.setups[key]
	local changed = false
	if entry then
		entry.used = csv.setupSeq
		if key ~= csv.setup then
			if entry.picks ~= self:SkillPicksString() then
				PutPicks(csv, entry.picks)
				changed = true
			end
			skills.setupsLoaded = skills.setupsLoaded + 1
		end
	else
		csv.setups[key] = { picks = self:SkillPicksString(), used = csv.setupSeq }
		skills.setupsNew = skills.setupsNew + 1
		Prune(csv.setups)
	end
	csv.setup = key
	if changed then
		self:SkillsUpdateState()
		if self.panel and self.panel.UpdateControls and self.panel.selected then
			self.panel:UpdateControls()
		end
	end
	return changed
end

local function SetupSettled()
	em:UnregisterForUpdate(SETUP_NAME)
	skills.setupWaiting = false
	local ok, err = pcall(A.SkillsCheckSetup, A)
	if not ok then
		A.errors = A.errors + 1
		A.lastError = "skill setup: " .. tostring(err)
	end
end

-- The bars changed: (re)starts the wait; the check runs once they have been still for SETTLE_MS.
function A:SkillsBarsChanged()
	skills.setupWaiting = true
	em:RegisterForUpdate(SETUP_NAME, SETTLE_MS, SetupSettled)
end

-- For /pbca status.
function A:SkillsSetupLine()
	local csv = self.csv or {}
	local n = 0
	for _ in pairs(csv.setups or {}) do
		n = n + 1
	end
	return string.format("skill setups: %d remembered (at most %d); picks put back %d, new setups %d; waiting for the bars %s",
		n, MAX_SETUPS, skills.setupsLoaded, skills.setupsNew, skills.setupWaiting and "yes" or "no")
end

function A:InitSkills()
	local window = _G[WINDOW_NAME]
	if not window then
		error("the skill tile window is missing: PBsCombatAssistant.xml did not load")
	end
	view.window = window
	view.box = WINDOW_MANAGER:CreateControl(WINDOW_NAME .. "Box", window, CT_CONTROL)
	view.box:SetMouseEnabled(false)
	view.box:SetHidden(true)
	skills.box = view.box
	local fragment = ZO_SimpleSceneFragment:New(window)
	skills.fragment = fragment
	fragment:RegisterCallback("StateChange", function(_, newState)
		if newState == SCENE_FRAGMENT_SHOWN then
			skills.hud = true
			if skills.testPending then
				A:SkillsTest()
			end
		elseif newState == SCENE_FRAGMENT_HIDING or newState == SCENE_FRAGMENT_HIDDEN then
			skills.hud = false
		end
		A:SkillsUpdateState()
	end)
	HUD_SCENE:AddFragment(fragment)
	HUD_UI_SCENE:AddFragment(fragment)
	-- a skill slotted or taken off, the bars swapped: only a flag, the next update reads the icons; a slot's content
	-- changed: the setup is checked once the bars are still (swapping bars changes no content)
	local function dirty()
		skills.iconsDirty = true
	end
	local function content()
		skills.iconsDirty = true
		A:SkillsBarsChanged()
	end
	local handlers = {
		{ EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, content },
		{ EVENT_ACTION_SLOT_UPDATED, content },
		{ EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED, dirty },
	}
	for i, h in ipairs(handlers) do
		if h[1] then
			em:RegisterForEvent(NS_BARS .. i, h[1], h[2])
		end
	end
	self:SkillsUpdateState()
end

PBS_COMBAT_ASSISTANT_MARK("Skills")
