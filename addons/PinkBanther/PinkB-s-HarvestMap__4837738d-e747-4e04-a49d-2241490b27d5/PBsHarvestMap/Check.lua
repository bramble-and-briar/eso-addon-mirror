-- /pbhm check: one command that follows the way from "the add-on runs" to "an icon is on the screen" and says where it ends.
--
-- It puts up the test display, watches for 12 seconds of HUD time (the chat window counts as another screen), and then prints
-- one line per step. Read back from the controls themselves where that is possible, not from what the add-on believes.
local A, S = PBS_HARVESTMAP, PBS_HARVESTMAP_STRINGS

local WATCH_MS = 12000
local STEP_MS = 500
local LIMIT_MS = 120000

A.seen = { harvest = 0, loot = 0, lootOfHarvest = 0, prompts = 0 } -- since login, for the last lines

local function Try(object, method)
	if not object or type(object[method]) ~= "function" then
		return nil
	end
	local ok, a, b = pcall(object[method], object)
	if ok then
		return a, b
	end
	return nil
end

-- "64x64 loaded=true shown=true at 12,-30" of a control
local function Describe(control)
	local w, h = Try(control, "GetTextureFileDimensions")
	return string.format("%sx%s loaded=%s hidden=%s alpha=%s", tostring(w), tostring(h), tostring(Try(control, "IsTextureLoaded")),
		tostring(Try(control, "IsHidden")), tostring(Try(control, "GetAlpha")))
end

local function Look(c)
	local m, w = A.map, A.world
	c.icons, c.marks = math.max(c.icons, m.shown and m.inside or 0), math.max(c.marks, w.shown and w.used or 0)
	c.mapWhy, c.worldWhy = m.why, w.why
	if m.shown and m.inside > 0 then
		for i = 1, m.used do
			local pin = m.pins[i]
			if not pin.hidden then
				local x, y = Try(pin.control, "GetCenter")
				local cx, cy = Try(ZO_WorldMapScroll, "GetCenter")
				c.icon = Describe(pin.control) .. string.format(" at %s,%s from the middle, layer hidden=%s", x and cx and math.floor(x - cx) or "?",
					y and cy and math.floor(y - cy) or "?", tostring(Try(m.layer, "IsHidden")))
				break
			end
		end
	end
	if w.shown and w.used > 0 then
		local mark = w.marks[1]
		c.mark = Describe(mark.control) .. string.format(" 3D=%s size=%s window hidden=%s", tostring(Try(mark.control, "Has3DRenderSpace")),
			tostring(mark.size), tostring(Try(w.window, "IsHidden")))
	end
end

function A:CheckTick(now)
	local c = self.check
	if A.OnHud() then
		c.hud = c.hud + STEP_MS
		Look(c)
	end
	if c.hud >= WATCH_MS or now - c.startedAt >= LIMIT_MS then
		EVENT_MANAGER:UnregisterForUpdate(self.name .. "Check")
		c.done = true
		self:CheckReport()
	end
end

function A:CheckStart(now)
	local ok = self:StartTest(now)
	self.check = { startedAt = now, hud = 0, icons = 0, marks = 0, position = ok }
	EVENT_MANAGER:UnregisterForUpdate(self.name .. "Check")
	EVENT_MANAGER:RegisterForUpdate(self.name .. "Check", STEP_MS, function()
		local fine, err = pcall(A.CheckTick, A, GetGameTimeMilliseconds())
		if not fine then
			EVENT_MANAGER:UnregisterForUpdate(A.name .. "Check")
			A:Say("check: %s", tostring(err))
		end
	end)
	return ok
end

-- One letter for the map and one for the world: O = the add-on drew, X = it did not (the reason follows).
function A:CheckReport()
	local c = self.check
	if not c then
		self:Say("%s", S.checkNone)
		return
	end
	local n, d = self.seen, self.diag
	self:Say("check %s: map %s, 3D %s, HUD %d s, position %s, errors %d", self.version, c.icons > 0 and "O" or "X", c.marks > 0 and "O" or "X",
		math.floor(c.hud / 1000), c.position and "O" or "X", d.errors)
	self:Say("map: icons %d, %s, map %s type %s, scale %s (%s), %s", c.icons, tostring(c.mapWhy), tostring(self.map.mapId), tostring(GetMapType()),
		self.map.s and string.format("%.4g/m", self.map.s * 100) or "?", tostring(self.map.how), self.shape.kind)
	if c.icon then
		self:Say("icon: %s", c.icon)
	end
	self:Say("3D: markers %d, %s", c.marks, tostring(c.worldWhy))
	if c.mark then
		self:Say("marker: %s", c.mark)
	end
	self:Say("zone %s: %d places; harvests seen %d, loot %d (of a harvest %d), recorded %d, passed over %s", tostring(self.zone.id), self.zone.n, n.harvest,
		n.loot, n.lootOfHarvest, d.recorded, tostring(d.ignored))
	if d.mapError or d.worldError or d.lastError then
		self:Say("error: %s", tostring(d.mapError or d.worldError or d.lastError))
	end
end

A.loaded.Check = true
