-- Resources near the player that nobody has harvested yet, from the game itself.
--
-- The compass has a pin type for harvest nodes, MAP_PIN_TYPE_HARVEST_NODE, which the client leaves unused. Switched on with
-- CompassDisplayControl:SetPinInfo, the game puts a pin on the compass for each node near by. Measured on a PS5 on 2026-12-01
-- (0.1.2's experiment, verdict A): the call is allowed, and the pin in the middle of the compass has a name and a distance.
-- The compass has no place of a node; it is worked out:
--
--   THE MIDDLE (measured): the pin under the middle of the compass lies straight ahead of the camera, at the distance the game
--     gives. With the player's place and the camera's heading that is a point.
--   THE REST (checks itself): the other pins are children of the compass control. Their size is told to fall with the distance
--     and their place along the bar gives the angle. Neither is known to hold on a console, so it is used only after the size
--     has agreed with the game's own distance a few times, and only near the middle until the angle has been learned
--     from nodes whose place is known.
--
-- THE PLACE OF A NODE. A bearing is only as good as the camera's heading (3 degrees are 3 m at 60 m), the game's distance is
-- reported in centimetres but can lag or include height. Cross-check ranges and bearings from several viewpoints. A sighting
-- belongs to a place when the DISTANCE fits it, not
-- just when it is near it: two nodes 8 m apart stay two. Distances are multiplied by the zone's ratio of world to compass
-- units, which is learned from walking towards nodes (it is 1 in most zones).
--
-- Places are refined by every sighting and dropped when the pin is gone. A node that was seen
-- from near by is recorded like a harvested one (an option). Height comes from readings at different elevations when possible,
-- otherwise from the ground the player walked on and recorded nodes nearby.
--
-- Chests and the like have no such pin.
local A, S = PBS_HARVESTMAP, PBS_HARVESTMAP_STRINGS

local TICK_MS = 100
local TEXTURE, TEXTURE_MARK = "PBsHarvestMap/assets/live.dds", "assets/live"
local DRAW_LEVEL = 200
-- How big a pin is made, and its scale near and far. The scale is what the distance is read from, so the more it changes the better:
-- FINE changes 12 times as much for a metre and looks the same. If a console rounds the scale to hundredths, 1000 m spread over
-- PLAIN's one whole is a step of 10 m. Whether a console takes FINE is found out (see Suits); PLAIN is what 0.2.9 used.
local FINE, PLAIN = { 2, 18, 6 }, { 24, 1.5, 0.5 }
local LINE_N, LINE_MAX, MISS_N, MISS_PART = 12, 60, 30, 3 -- readings that judge a pin style
local EMPTY_TICKS, TRIAL_MS, TRIAL_FAILS = 100, 1500, 2
local STEP_N, STEP_FAST, STEP_KEEP, STEP_LEAST = 8, 48, 16, 1e-5 -- sizes read before they are looked at for a step, looked at each time, kept
local MAX_PLACES, MAX_CHECKS, MAX_CHILDREN, MAX_NAMES = 60, 10, 300, 300
local MAX_TURN = 0.19 -- discard a camera snap between adjacent 100 ms samples
local SAME_RANGE_CM, SAME_RANGE_PART = 250, 0.015 -- a sighting is of a place when its distance fits this well ...
local SAME_CROSS_CM = 150 -- ... and its bearing within the width of the compass's middle, see Window
local WINDOW_FIRST, WINDOW_LOW, WINDOW_HIGH, WINDOW_SAMPLES = 0.15, 0.03, 0.25, 20
local SIDE_ANGLE = 0.09
local SHADOW_MS, SHADOW_CM = 10000, 1000
local MERGE_EVERY = 5 -- ticks between two looks for places that are one node
local MERGE_RANGE_CM, MERGE_RANGE_PART = 200, 0.012
local SOLVED_CM, GUESS_CM = 150, 300 -- how far off a worked out place may be, and a guess (and the middle's width more)
local SHOW_SEEN = 3 -- sightings before a place is shown
local ARM_CM = 500 -- interaction distance; even the centre's angular error is small this close
local STALE_MS, BLIP_MS, BLIP_SEEN = 60000, 15000, 4 -- a guess that is not seen again goes; a fleeting one sooner
local OBS_MAX, OBS_STEP_CM = 12, 175 -- distances kept per place, and how far apart the spots are
local SOLVE_BASE_CM, SOLVE_BASE_PART = 400, 0.12 -- the spots must lie this far apart, and this part of the distance
local SOLVE_RMS_CM = 150
local SIDE_SIGMA = 200
local MIRROR_PART, MIRROR_CM = 0.06, 150
local ADOPT_CM, NEIGHBOUR_CM, SAME_SPOT_CM, ALONE_CM, PRECISE_CM = 700, 1000, 150, 2500, 20
local RANGE_SIGMA, CROSS_SIGMA, CROSS_PART = 30, 100, 0.5
local UNIT_SAMPLES, UNIT_PLACES, UNIT_SPREAD, UNIT_PLAIN, UNIT_GAP_MS = 12, 2, 0.05, 0.05, 3000
local GONE_AFTER, GONE_MIN_CM, GONE_MAX_CM, GONE_TURN = 4, 1500, 12000, 0.1
local FORGET_MS = 600000
local RECORD_OBS, LOOSE_OBS = 4, 6 -- spots a place was worked out from before it is recorded
local LEARN_CM = 2000 -- a harvest is of the node whose estimate is this near
local SIZE_GOOD, SIZE_WRONG, SIZE_TOLERANCE, SIZE_TOLERANCE_CM = 3, 3, 0.02, 150
local K_FIRST, K_LOW, K_HIGH, K_SAMPLES = 1 / 1.2, 0.6, 1.1, 8 -- radians for one half of the bar
local UNKNOWN = A.UNKNOWN

local floor, sqrt, sin, cos, abs, max, min, pi = math.floor, math.sqrt, math.sin, math.cos, math.abs, math.max, math.min, math.pi
local asin = math.asin
local atan2 = math.atan2 or function(y, x)
	return math.atan(y, x)
end

A.live = {
	on = false, why = "not started", places = {}, checks = {}, zone = nil, ticks = 0, centred = 0, farthest = 0, shown = 0, shownMax = 0, errors = 0,
	sizeGood = 0, sizeBad = 0, stepN = 0, lastScale = {}, stepKept = {}, middleHit = 0, middleMiss = 0, empty = 0, dropped = 0, recorded = 0, heading = nil, range = nil, adopted = 0, merged = 0, windowN = 0, windowMax = 0, unitN = 0, unitSum = 0, unitSum2 = 0, unitPlaces = {},
}

-- ---------------------------------------------------------------------------------------
-- Switching the pin type on
-- ---------------------------------------------------------------------------------------

local function Configure(range, alpha)
	local style = A.live.plain and PLAIN or FINE
	local compass = ZO_CompassContainer
	if not compass then
		return "there is no compass control"
	end
	if MAP_PIN_TYPE_HARVEST_NODE == nil then
		return "this client has no MAP_PIN_TYPE_HARVEST_NODE"
	end
	if type(compass.SetPinInfo) ~= "function" then
		return "the compass has no SetPinInfo"
	end
	A.sv.probePending = true -- survives an error dialog: see Sanitize
	local ok, err = pcall(compass.SetPinInfo, compass, MAP_PIN_TYPE_HARVEST_NODE, style[1], TEXTURE, "", TEXTURE, TEXTURE, "", false, false, range,
		style[2], style[3], 0, range, alpha, alpha, 0, range, "", "", "", DL_OVERLAY, DRAW_LEVEL)
	A.sv.probePending = nil
	if not ok then
		return "SetPinInfo raised: " .. tostring(err)
	end
	if not A.live.plain and type(compass.GetScaleDropoffBehavior) == "function" then -- what did the game make of it?
		local told, near, far = pcall(compass.GetScaleDropoffBehavior, compass, MAP_PIN_TYPE_HARVEST_NODE)
		if told and A.IsNumber(near) and A.IsNumber(far) and (abs(near - style[2]) > 0.01 or abs(far - style[3]) > 0.01) then
			return string.format("the game made scales %.2f to %.2f of %.1f to %.1f", near, far, style[2], style[3])
		end
	end
	return nil
end

-- What the sizes were found to be holds for one range and one pin style.
local function ForgetSizes(l)
	l.sizeGood, l.sizeBad, l.sizeA, l.sizeB, l.sizeFit = 0, 0, nil, nil, nil
	l.step, l.stepN, l.lastScale, l.stepKept = nil, 0, {}, {}
	l.middleHit, l.middleMiss, l.empty = 0, 0, 0
end

-- The range the sizes were proved for, in the saved variables; negative for PLAIN.
local function SizeKey(l)
	return l.plain and -l.range or l.range
end

-- Puts the pins up in the one style or the other. `keep`: for good, and why.
local function Style(self, plain, keep)
	local l = self.live
	l.plain = plain
	if keep then
		self.sv.pinPlain, l.styleWhy = plain or nil, keep
	end
	ForgetSizes(l)
	local why = Configure(l.range, self.sv.compassIcons and 1 or 0)
	if why and not plain then
		return Style(self, true, why)
	end
	self:TrackReset()
	l.heading = nil -- the sizes of this tick may still be the old ones
	return why
end

-- Is FINE taken by this console? `seen`: pins were seen this tick; `middle`: one of ours stands in the very middle; `named`: the
-- game tells of one in the middle. True when the style was changed.
local function Suits(self, now, seen, middle, named)
	local l, sv = self.live, self.sv
	-- pins that cannot be seen at all: look with PLAIN, and once more with FINE
	if seen then
		l.empty = 0
		if not l.plain then
			sv.fineSeen, l.trial, l.trialFails = true, nil, 0
		elseif l.trial == "plain" then
			l.trial, l.trialAt = "fine", now
			Style(self, false)
			return true
		end
	elseif l.trial then
		if now - l.trialAt > TRIAL_MS then
			if l.trial == "fine" then
				l.trialFails = (l.trialFails or 0) + 1
				if l.trialFails >= TRIAL_FAILS then
					l.trial = nil
					Style(self, true, "pins were seen in the plain style only")
					return true
				end
				l.trial, l.trialAt = "plain", now
				Style(self, true)
				return true
			end
			l.trial = nil
			Style(self, false)
			return true
		end
	elseif not l.plain and not sv.fineSeen then
		l.empty = l.empty + 1
		if l.empty >= EMPTY_TICKS then
			l.trial, l.trialAt = "plain", now
			Style(self, true)
			return true
		end
	end
	-- the game's middle might be as wide as the pin was made
	if middle and not sv.middleAnyway then
		if named then
			l.middleHit = l.middleHit + 1
		else
			l.middleMiss = l.middleMiss + 1
		end
		if l.middleMiss >= MISS_N and l.middleMiss > MISS_PART * l.middleHit then
			if not l.plain then
				Style(self, true, "the middle told of no pin")
				l.middleTrial = true
				return true
			elseif l.middleTrial then -- no better with PLAIN: that was not the reason
				sv.middleAnyway, l.middleTrial = true, nil
				Style(self, false, "the middle tells of no pin in either style")
				return true
			end
		end
	end
	if l.plain or l.sizeB or l.sizeGood >= SIZE_GOOD then
		return false
	end
	-- sizes that follow no line: held below a limit
	local f = l.sizeFit
	if f and l.sizeBad >= SIZE_WRONG then
		local vs, vd = f.ss / f.n - (f.s / f.n) ^ 2, f.dd / f.n - (f.d / f.n) ^ 2
		if f.n >= LINE_N / 2 and vs < 1e-6 and vd > 300 ^ 2 or f.n >= LINE_N and vd > 1200 ^ 2 and l.sizeBad >= 6 or f.n >= LINE_MAX then
			Style(self, true, "the sizes do not follow the distance")
			return true
		end
	end
	return false
end

-- Do the last sizes read, of whichever pins, lie on a grid? Its step: the smallest difference between two of them, when all the
-- others are whole multiples of it. 0 when they are not: the game does not round them.
local function Grid(kept)
	local step
	for i = 2, #kept do
		for j = 1, i - 1 do
			local d = abs(kept[i] - kept[j])
			if d > STEP_LEAST and (not step or d < step) then
				step = d
			end
		end
	end
	for i = 2, step and #kept or 0 do
		local d = abs(kept[i] - kept[1]) / step
		if abs(d - floor(d + 0.5)) > 0.02 then
			return 0
		end
	end
	return step or 0
end

local function NoteStep(l, control, scale)
	if l.lastScale[control] == scale then
		return
	end
	l.lastScale[control] = scale
	l.stepN = l.stepN + 1
	l.stepKept[(l.stepN - 1) % STEP_KEEP + 1] = scale
	if l.stepN >= STEP_N and (l.stepN <= STEP_FAST or l.stepN % STEP_KEEP == 0) then
		l.step = Grid(l.stepKept)
	end
end

-- That step in centimetres of distance; 0 while it is not known.
local function StepCm(l)
	if not l.step then
		return 0
	end
	local style = l.plain and PLAIN or FINE
	return l.step * (l.sizeB and abs(l.sizeB) or l.range * 100 / (style[2] - style[3]))
end

local function Tick()
	local l = A.live
	local ok, err = pcall(A.LiveTick, A, GetGameTimeMilliseconds())
	if not ok then
		l.errors = l.errors + 1
		l.lastError = tostring(err)
		if l.errors >= 5 then
			EVENT_MANAGER:UnregisterForUpdate(A.name .. "Live")
			l.why = "stopped after errors: " .. l.lastError
		end
	end
end

-- Makes the state of the pin type and of the update match the settings.
function A:LiveApply()
	local l, sv = self.live, self.sv
	l.sweepAt = nil
	local want = sv.enabled and sv.live and self.active and not sv.probeBad
	EVENT_MANAGER:UnregisterForUpdate(self.name .. "Live")
	if not want then
		l.why = sv.probeBad and "not called: an earlier login ended in an error dialog (/pbhm live retry)" or "off"
		if l.on then
			l.on = false
			if not self.sv.live or not sv.enabled then
				Configure(1, 0)
			end
		end
		if #l.places > 0 then
			l.places = {}
			self:LiveChanged()
		end
		return
	end
	local alpha = sv.compassIcons and 1 or 0
	local plain = sv.pinPlain == true
	if l.range ~= sv.liveRange or l.plain ~= plain then -- the size that stands for a distance changes with them
		l.range, l.plain = sv.liveRange, plain
		ForgetSizes(l)
	end
	l.trial = nil
	local why = Configure(l.range, alpha)
	if why and not plain then
		why = Style(self, true, why)
	end
	if why then
		l.on, l.why = false, why
		return
	end
	l.on, l.why, l.errors, l.heading = true, "running", 0, nil
	self:TrackLoad()
	EVENT_MANAGER:RegisterForUpdate(self.name .. "Live", TICK_MS, Tick)
end

-- ---------------------------------------------------------------------------------------
-- What a node is, from its name
-- ---------------------------------------------------------------------------------------

-- Items whose names are in the names of the nodes that give them (the same in every language): a herb's node has the herb's
-- name, an ore's the ore's, and wood and fibre nodes the middle part of "Rough Maple" / "Raw Jute".
local ITEMS = {
	[A.ORE] = { 808, 5820, 23103, 23104, 23105, 4482, 23133, 23134, 23135, 71198, 135137, 135139, 135141, 135143, 135145 },
	[A.FIBRE] = { 812, 4464, 23129, 23130, 23131, 33217, 33218, 33219, 33220, 71200 },
	[A.WOOD] = { 802, 521, 23117, 23118, 23119, 818, 4439, 23137, 23138, 71199 },
	[A.MUSHROOM] = { 30148, 30149, 30151, 30152, 30153, 30154, 30155, 30156 },
	[A.FLOWER] = { 30157, 30158, 30159, 30160, 30161, 30162, 30163, 30164, 77590 },
	[A.WATERPLANT] = { 30165, 30166 },
	[A.CRIMSON] = { 150672 },
	[A.WATER] = { 883, 1187, 4570, 23265, 23266, 23267, 23268, 64500, 64501 },
}
-- nodes that are not called after what they give (only looked up for compass pins)
local NODES = { ["runestone"] = A.RUNE, ["aspect rune"] = A.RUNE, ["essence rune"] = A.RUNE, ["potency rune"] = A.RUNE, ["ルーンストーン"] = A.RUNE,
	["pure water"] = A.WATER }
local MIN_PART = 6 -- bytes: a shorter name is not looked for inside another (two Japanese letters)

local itemNames -- { name, kind }, made on first use

local function Plain(name)
	local mark = name:find("^", 1, true)
	return mark and name:sub(1, mark - 1) or name
end

local function ItemNames()
	if not itemNames then
		itemNames = {}
		for kind = 1, A.TYPES do
			for _, id in ipairs(ITEMS[kind] or {}) do
				local name = GetItemLinkName(string.format("|H0:item:%d:30:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h", id))
				if type(name) == "string" and name ~= "" then
					itemNames[#itemNames + 1] = { name = A.LowerName(Plain(name)), kind = kind }
				end
			end
		end
	end
	return itemNames
end

local kinds, kindCount = {}, 0 -- name -> kind, as worked out this session

function A:LiveKind(name)
	if not name then
		return UNKNOWN
	end
	local learned = self.sv.names[name]
	if learned then
		return learned
	end
	local kind = kinds[name]
	if kind then
		return kind
	end
	kind = A.KindOfName(name)
	if not kind then
		local lower = A.LowerName(Plain(name))
		local part = NODES[lower]
		for _, item in ipairs(ItemNames()) do
			if item.name == lower then
				kind = item.kind
				break
			elseif not part and #lower >= MIN_PART and item.name:find(lower, 1, true) then
				part = item.kind
			end
		end
		kind = kind or part or UNKNOWN
	end
	if kindCount < MAX_NAMES then
		kindCount = kindCount + 1
		kinds[name] = kind
	end
	return kind
end

local function LearnName(self, name, kind)
	local names = self.sv.names
	if names[name] == kind then
		return
	end
	if names[name] == nil then
		local n = 0
		for _ in pairs(names) do
			n = n + 1
		end
		if n >= MAX_NAMES then
			return
		end
	end
	names[name] = kind
	for _, q in ipairs(self.live.places) do
		if q.name == name then
			q.kind = kind
		end
	end
	self:LiveChanged()
end

-- ---------------------------------------------------------------------------------------
-- Places
-- ---------------------------------------------------------------------------------------

local function Drop(self, i)
	self:TrackDropped(table.remove(self.live.places, i))
	self.live.dropped = self.live.dropped + 1
	self:LiveChanged()
end

-- The height of the ground at a place: the compass tells none, and a marker at the wrong height looks beside its node from a
-- camera that looks down. Taken from where the player has walked lately and from the recorded nodes (their height is that
-- of a player who stood there), the nearest counting most; `y`, the player's own, when nothing is near.
local TRAIL_MAX, TRAIL_STEP_CM, GROUND_CM = 200, 300, 5000
local trail = { n = 0, next = 1, x = {}, y = {}, z = {}, zone = nil }

local function NoteGround(zone, x, y, z)
	if trail.zone ~= zone then
		trail.zone, trail.n, trail.next = zone, 0, 1
	end
	local last = trail.next == 1 and trail.n or trail.next - 1
	if last > 0 then
		local dx, dz = x - trail.x[last], z - trail.z[last]
		if dx * dx + dz * dz < TRAIL_STEP_CM * TRAIL_STEP_CM and abs(y - trail.y[last]) < A.FLOOR_CM then
			return
		end
	end
	local i = trail.next
	trail.x[i], trail.y[i], trail.z[i] = x, y, z
	trail.n = max(trail.n, i)
	trail.next = i % TRAIL_MAX + 1
end

local function GroundWeight(dx, dz, dy, close)
	local d2 = dx*dx + dz*dz
	if d2 < GROUND_CM^2 and (not close or abs(dy) <= A.FLOOR_CM) then
		return 1 / (d2 + 10000)^2
	end
	return 0
end

local function Ground(x, y, z, px, pz, place)
	-- At interaction distance the ground under the player is the best floor reference.
	-- A recorded node directly overhead otherwise outweighs even a very close trail sample.
	local close = (px - x) ^ 2 + (pz - z) ^ 2 <= ARM_CM ^ 2
	local w0 = GroundWeight(px - x, pz - z, 0, close)
	local sum, weights = y * w0, w0
	for i = 1, trail.n do
		local w = GroundWeight(trail.x[i]-x, trail.z[i]-z, trail.y[i]-y, close)
		sum, weights = sum + trail.y[i]*w, weights + w
	end
	local zone = A.zone
	if zone.id == trail.zone then
		for i = 1, zone.n do
			if abs(zone.x[i] - x) < GROUND_CM and abs(zone.z[i] - z) < GROUND_CM and not
				(place and place.recOwn and zone.x[i] == place.recX and zone.y[i] == place.recY and zone.z[i] == place.recZ) then
				local w = GroundWeight(zone.x[i]-x, zone.z[i]-z, zone.y[i]-y, close)
				if not zone.fixed[i] then
					w = w * 0.02 -- its height may be a guess itself
				end
				sum, weights = sum + zone.y[i]*w, weights + w
			end
		end
	end
	return weights > 0 and sum / weights or y
end

-- The distances of a place: spots at least OBS_STEP_CM apart; the oldest goes when there is no room.
local function Observe(q, px, pz, cm, py)
	for i = 1, q.no do
		local dx, dz = q.ox[i] - px, q.oz[i] - pz
		if dx * dx + dz * dz < OBS_STEP_CM * OBS_STEP_CM then
			return false
		end
	end
	if q.no >= OBS_MAX then
		for i = 2, q.no do
			q.ox[i - 1], q.oz[i - 1], q.od[i - 1] = q.ox[i], q.oz[i], q.od[i]
			q.oy[i - 1] = q.oy[i]
		end
		q.no = q.no - 1
	end
	q.no = q.no + 1
	q.ox[q.no], q.oz[q.no], q.od[q.no] = px, pz, cm
	q.oy[q.no] = py
	return true
end

-- Half the width of what the game takes for the middle of the compass, as an angle: learned from places that were worked out.
local function Window(l)
	if l.windowN < WINDOW_SAMPLES then
		return WINDOW_FIRST
	end
	return max(WINDOW_LOW, min(WINDOW_HIGH, l.windowMax * 1.3))
end

-- Subtracting squared slant ranges cancels the unknown target height if
-- the observer stays on one level. Reject narrow or inconsistent geometry.
local function SlantFix(q)
	local n = q.no
	if n < 4 then return end
	local mx, mz = 0, 0
	for i = 1, n do
		if abs(q.oy[i]-q.oy[1]) > 5 then return end
		mx, mz = mx+q.ox[i]/n, mz+q.oz[i]/n
	end
	local xx, xz, zz, gx, gz = 0, 0, 0, 0, 0
	for i = 1, n do
		local dx, dz = q.ox[i]-mx, q.oz[i]-mz
		local b = (dx*dx + dz*dz - q.od[i]^2)/2
		xx, xz, zz = xx+dx*dx, xz+dx*dz, zz+dz*dz
		gx, gz = gx+dx*b, gz+dz*b
	end
	local det = xx*zz-xz*xz
	local trace = xx+zz
	if trace <= 0 or det <= 0.0001*trace*trace then return end
	local width = sqrt(det/(n*trace))
	if width < max(30, 0.005*q.best) then return end
	local x, z = mx+(zz*gx-xz*gz)/det, mz+(xx*gz-xz*gx)/det
	if (x-q.bx)^2+(z-q.bz)^2 > (GUESS_CM + Window(A.live)*q.best)^2 then return end
	local height2 = 0
	for i = 1, n do
		height2 = height2 + (q.od[i]^2 - (x-q.ox[i])^2 - (z-q.oz[i])^2)/n
	end
	height2 = max(0, height2)
	local worst = 0
	for i = 1, n do
		local range = sqrt((x-q.ox[i])^2 + (z-q.oz[i])^2 + height2)
		worst = max(worst, abs(range-q.od[i]))
	end
	local errorCm = (worst+0.5)*q.best/(width*sqrt(n))
	if errorCm < 10 then return x, z, height2, errorCm end
end

-- Spots on one line fit two places, one on either side of it. Is the other side as good, going by the bearings?
local function Mirrored(q, x, z, nearest)
	local n = q.no
	local mx, mz = 0, 0
	for i = 1, n do
		mx, mz = mx + q.ox[i] / n, mz + q.oz[i] / n
	end
	local xx, xz, zz = 0, 0, 0
	for i = 1, n do
		local dx, dz = q.ox[i] - mx, q.oz[i] - mz
		xx, xz, zz = xx + dx * dx, xz + dx * dz, zz + dz * dz
	end
	-- the direction the spots lie along, and how far they are off it
	local along = 0.5 * atan2(2 * xz, xx - zz)
	local lx, lz = cos(along), sin(along)
	local off = sqrt(max(0, (xx * lz * lz - 2 * xz * lx * lz + zz * lx * lx) / n))
	if off >= MIRROR_PART * nearest then
		return false
	end
	local side = (x - mx) * lz - (z - mz) * lx
	if abs(side) < MIRROR_CM then
		return false
	end
	local ox, oz = x - 2 * side * lz, z + 2 * side * lx
	local px, pz = q.ox[n], q.oz[n]
	local b = atan2(q.bx - px, q.bz - pz)
	local here = abs((atan2(x-px, z-pz) - b + pi) % (2*pi) - pi)
	local there = abs((atan2(ox-px, oz-pz) - b + pi) % (2*pi) - pi)
	return there < 2 * here or there < Window(A.live)
end

-- Player X/Z, unit bearing X/Z, range, and the raw heading, bar position and turn rate.
local RAY_STRIDE, RAY_MAX = 8, 12
local function SupportsRays(q, x, z)
	local r = q.rays
	if not r or #r < 3*RAY_STRIDE then return true end
	local bias = A.live.offset or 0
	local c, s = cos(bias), sin(bias)
	local sum = 0
	for i = 1, #r, RAY_STRIDE do
		local dx, dz = x-r[i], z-r[i+1]
		local ux, uz = c*r[i+2]+s*r[i+3], c*r[i+3]-s*r[i+2]
		if dx*ux+dz*uz < 0 then return false end
		sum = sum + (dx*uz-dz*ux)^2 / max(100^2, dx*dx+dz*dz)
	end
	return sum/(#r/RAY_STRIDE) <= 0.065^2
end

-- On uneven ground a distance is a slant: 15 m up a hill, a node 20 m away is 13 m away on the map. Walking over the ground
-- gives distances from several heights, and those hold the node's height as well. The place and the height that fit the
-- distances best, how well that place is known in centimetres, the height (nil when the distances leave it open), and
-- by how much the distances miss it.
local HEIGHT_SIGMA, HEIGHT_KNOWN = 2500, 150

local function Solve3DFrom(q, n, seedX, seedZ, my, y0, px, py, w)
	local x, y, z = seedX, y0, seedZ
	local xx, xz, zz, xy, zy, yy, rss, last
	for pass = 1, 14 do
		xx, xz, zz, xy, zy, yy, rss = 0, 0, 0, 0, 0, py, 0
		local gx, gz, gy = px * (seedX - x), px * (seedZ - z), py * (my - y)
		for i = 1, n do
			local dx, dy, dz = x - q.ox[i], y - q.oy[i], z - q.oz[i]
			local d = sqrt(dx * dx + dy * dy + dz * dz)
			if d > 1 then
				local r = q.od[i] - d
				dx, dy, dz = dx / d, dy / d, dz / d
				rss = rss + r * r
				xx, xz, zz = xx + w * dx * dx, xz + w * dx * dz, zz + w * dz * dz
				xy, zy, yy = xy + w * dx * dy, zy + w * dz * dy, yy + w * dy * dy
				gx, gz, gy = gx + w * r * dx, gz + w * r * dz, gy + w * r * dy
			end
		end
		if last or pass == 14 then
			break
		end
		-- 3x3 by taking the height out first
		local cx, cz = xy / yy, zy / yy
		local hxx, hxz, hzz = xx + px - cx * xy, xz - cx * zy, zz + px - cz * zy
		local det = hxx * hzz - hxz * hxz
		if not (det > 0) then
			return nil
		end
		local rx, rz = gx - cx * gy, gz - cz * gy
		local sx, sz = (hzz * rx - hxz * rz) / det, (hxx * rz - hxz * rx) / det
		local sy = (gy - xy * sx - zy * sz) / yy
		local step = sqrt(sx * sx + sy * sy + sz * sz)
		if step > 500 then
			sx, sy, sz = sx * 500 / step, sy * 500 / step, sz * 500 / step
		end
		x, y, z = x + sx, y + sy, z + sz
		last = step < 0.5
	end
	return x, y, z, rss, xx, xz, zz, xy, zy, yy
end

local function Solve3D(q)
	local n = q.no
	local my, seedX, seedZ = 0, q.bx, q.bz -- it starts from what the bearings say, and stays near unless the distances say more
	for i = 1, n do
		my = my + q.oy[i] / n
	end
	local px = 1 / (CROSS_SIGMA + CROSS_PART * Window(A.live) * q.best) ^ 2
	local py, w = 1 / HEIGHT_SIGMA ^ 2, 1 / RANGE_SIGMA ^ 2
	local x, y, z, rss, xx, xz, zz, xy, zy, yy = Solve3DFrom(q, n, seedX, seedZ, my, q.fixY or my, px, py, w)
	if not x then
		return nil
	end
	-- Slant ranges have an up/down symmetry around the observer's mean height: test the mirrored valley too so we
	-- do not lock onto a reflected height and can tell whether the data truly separate above from below.
	local altRss
	local y1, y2
	if abs(y - my) > 100 then
		y1 = 2 * my - y
	else
		y1, y2 = my + 600, my - 600
	end
	for k = 1, y2 and 2 or 1 do
		local tx, ty, tz, trss, txx, txz, tzz, txy, tzy, tyy = Solve3DFrom(q, n, seedX, seedZ, my, k == 1 and y1 or y2, px, py, w)
		if tx then
			if trss < rss then
				if abs(ty - y) > 250 then
					altRss = altRss and min(altRss, rss) or rss
				end
				x, y, z, rss, xx, xz, zz, xy, zy, yy = tx, ty, tz, trss, txx, txz, tzz, txy, tzy, tyy
			elseif abs(ty - y) > 250 then
				altRss = altRss and min(altRss, trss) or trss
			end
		end
	end
	-- how far to the side of the worst direction the distances alone leave it
	local cx, cz = xy / yy, zy / yy
	local hxx, hxz, hzz = xx - cx * xy, xz - cx * zy, zz - cz * zy
	local half = (hxx + hzz) / 2
	local least = half - sqrt(max(0, half * half - (hxx * hzz - hxz * hxz)))
	if least <= 0 then
		return nil
	end
	local rms = sqrt(rss / n)
	local sigma = 1 / sqrt(least)
	local height
	-- Evaluate height uncertainty from the observations alone (without the height prior `py`),
	-- scaling by degrees-of-freedom residual so clean ranges resolve gentle slopes while noisy
	-- ranges require strong vertical geometry and clear separation from the mirrored valley.
	local yyo = yy - py
	if n >= 5 and yyo > 1e-12 then
		local cxo, czo = xy / yyo, zy / yyo
		local hxxo, hxzo, hzzo = xx - cxo * xy, xz - cxo * zy, zz - czo * zy
		local deto = hxxo * hzzo - hxzo * hxzo
		if deto > 0 and hxxo > 0 and hzzo > 0 then
			local variance = 1 / yyo + (cxo * cxo * hzzo - 2 * cxo * czo * hxzo + czo * czo * hxxo) / deto
			local sHat = sqrt(rss / (n - 3))
			local scale = max(0.08, sHat / RANGE_SIGMA)
			if variance > 0 and sqrt(variance) * scale < HEIGHT_KNOWN then
				local distinct = abs(y - my) <= 120
				if not distinct then
					if not altRss then
						local flipY = 2 * my - y
						local frss = 0
						for i = 1, n do
							local dx, dy, dz = x - q.ox[i], flipY - q.oy[i], z - q.oz[i]
							local r = q.od[i] - sqrt(dx * dx + dy * dy + dz * dz)
							frss = frss + r * r
						end
						altRss = frss
					end
					distinct = sqrt(altRss / n) > max(sHat * 1.6 + 3, sHat + 6)
				end
				if distinct then
					height = y
				end
			end
		end
	end
	return x, z, sigma, height, rms
end

-- Are the spots of one height, as far as the distances go?
local function Level(q)
	if q.oy and q.oy[1] then
		for i = 2, q.no do
			if abs(q.oy[i] - q.oy[1]) > 5 then
				return false
			end
		end
	end
	return true
end

-- The place that fits the distances best, near the one the bearings give. A third result: its height, when that is known.
local function Solve(q)
	local n = q.no
	if n < 3 then
		return nil
	end
	local level = Level(q)
	local base = 0
	local nearest = q.od[1]
	for i = 1, n do
		nearest = min(nearest, q.od[i])
		for j = i + 1, n do
			local dx, dz = q.ox[i] - q.ox[j], q.oz[i] - q.oz[j]
			base = max(base, dx * dx + dz * dz)
		end
	end
	base = sqrt(base)
	if base < SOLVE_BASE_CM or base < SOLVE_BASE_PART * nearest then
		return nil
	end
	local tolerance = GUESS_CM + Window(A.live) * q.best
	if not level then
		local x, z, sigma, height, rms = Solve3D(q)
		if not x or sigma > SIDE_SIGMA then
			return nil
		end
		if rms > SOLVE_RMS_CM or (x - q.bx) ^ 2 + (z - q.bz) ^ 2 > tolerance ^ 2 then
			return nil, true
		end
		if not SupportsRays(q, x, z) or Mirrored(q, x, z, nearest) then
			return nil
		end
		-- with a little more than the needed number of distances and a close fit the place is as good as a level one's
		local fix = (rms + 0.5) * sigma / RANGE_SIGMA
		return x, z, height, n >= 5 and fix < 10 and fix or nil
	end
	local x, z = q.bx, q.bz
	local prior = 1 / (CROSS_SIGMA + CROSS_PART * Window(A.live) * q.best) ^ 2
	local weight = 1 / (RANGE_SIGMA * RANGE_SIGMA)
	for _ = 1, 8 do
		-- normal equations of the linearised distances, with the bearings' place as a weak pull
		local hxx, hxz, hzz = prior, 0, prior
		local gx, gz = prior * (q.bx - x), prior * (q.bz - z)
		for i = 1, n do
			local dx, dz = x - q.ox[i], z - q.oz[i]
			local d = sqrt(dx * dx + dz * dz)
			if d > 1 then
				local ux, uz, r = dx / d, dz / d, q.od[i] - d
				hxx, hxz, hzz = hxx + weight * ux * ux, hxz + weight * ux * uz, hzz + weight * uz * uz
				gx, gz = gx + weight * r * ux, gz + weight * r * uz
			end
		end
		local det = hxx * hzz - hxz * hxz
		if not (det > 0) then
			return nil
		end
		local sx, sz = (hzz * gx - hxz * gz) / det, (hxx * gz - hxz * gx) / det
		local step = sqrt(sx * sx + sz * sz)
		if step > 500 then
			sx, sz = sx * 500 / step, sz * 500 / step
		end
		x, z = x + sx, z + sz
		if step < 1 then
			break
		end
	end
	local sum = 0
	local uxx, uxz, uzz = 0, 0, 0
	for i = 1, n do
		local dx, dz = x - q.ox[i], z - q.oz[i]
		local d = sqrt(dx * dx + dz * dz)
		local r = d - q.od[i]
		sum = sum + r * r
		if d > 1 then
			uxx, uxz, uzz = uxx + dx * dx / (d * d), uxz + dx * dz / (d * d), uzz + dz * dz / (d * d)
		end
	end
	-- Seen from nearly one direction only (walking straight at it), the distances leave open how far to the side it is.
	local half = (uxx + uzz) / 2
	local least = half - sqrt(max(0, half * half - (uxx * uzz - uxz * uxz)))
	if least <= 0 or RANGE_SIGMA / sqrt(least) > SIDE_SIGMA then
		return nil
	end
	if sqrt(sum / n) > SOLVE_RMS_CM then
		return nil, true
	end
	-- A range from a different pin can intersect two genuine ranges almost
	-- perfectly on the wrong side of the player. The solution still has to fit
	-- the positional uncertainty of the independent, near-weighted bearings.
	if (x - q.bx) ^ 2 + (z - q.bz) ^ 2 > tolerance ^ 2 then
		return nil, true
	end
	if not SupportsRays(q, x, z) then return nil end
	if Mirrored(q, x, z, nearest) then
		return nil
	end
	return x, z
end

-- How well a sighting (x, z), `cm` from (px, pz), fits a place: a figure of at most 1 is a match.
local function Match(q, px, pz, x, z, cm, width, py)
	local dx, dz = q.x - px, q.z - pz
	local d = sqrt(dx * dx + dz * dz)
	local vx, vz = px - q.vx, pz - q.vz
	local moved = min(1, sqrt(vx * vx + vz * vz) / cm)
	-- the error of a guess, which lies across the way it was seen, shows in the distance once the player has moved
	local guess = q.solved and 0 or width * q.best * min(1, 2 * moved)
	local delta = abs(d - cm)
	if q.fixY then
		delta = abs(sqrt(d*d + (py-q.fixY)^2) - cm)
	elseif q.height2 and q.height2 > 0 then
		-- A fix from one level allows an object above or below that level.
		local h, dy = sqrt(q.height2), py-q.observerY
		delta = min(abs(sqrt(d*d + (h-dy)^2)-cm), abs(sqrt(d*d + (h+dy)^2)-cm))
	end
	local range = delta / (SAME_RANGE_CM + SAME_RANGE_PART * cm + guess)
	-- across: the sighting's bearing against the place's
	local ux, uz = (x - px) / cm, (z - pz) / cm
	local cross = abs(dx * uz - dz * ux) / (SAME_CROSS_CM + width * cm * (q.solved and 1 or 1.6) + guess)
	if dx * ux + dz * uz < 0 and d > 300 then
		return 99
	end
	return max(range, cross)
end

local function RangeRms(q, x, y, z, height2)
	local n = q.no
	if n == 0 then
		return 0
	end
	local rss = 0
	for i = 1, n do
		local dx, dz = x - q.ox[i], z - q.oz[i]
		local d2 = dx * dx + dz * dz
		if y then
			local dy = y - q.oy[i]
			d2 = d2 + dy * dy
		elseif height2 then
			d2 = d2 + height2
		end
		local r = sqrt(d2) - q.od[i]
		rss = rss + r * r
	end
	return sqrt(rss / n)
end

local function SolveHeightFrom(q, n, y0)
	local y = y0
	local rss, iyy = 0, 0
	for pass = 1, 10 do
		rss, iyy = 0, 0
		local grad = 0
		for i = 1, n do
			local dx, dy, dz = q.x - q.ox[i], y - q.oy[i], q.z - q.oz[i]
			local d = sqrt(dx * dx + dy * dy + dz * dz)
			if d > 1 then
				local r = q.od[i] - d
				local j = dy / d
				rss = rss + r * r
				iyy = iyy + j * j
				grad = grad + j * r
			end
		end
		if pass == 10 or iyy < 1e-9 then
			break
		end
		local step = grad / (iyy + 1e-6)
		if step > 500 then
			step = 500
		elseif step < -500 then
			step = -500
		end
		y = y + step
		if abs(step) < 0.5 then
			break
		end
	end
	return y, rss, iyy
end

-- At different observer heights the two signs of a slant-range height can be distinguished.
-- Solve directly in range space (avoiding squared-range noise amplification at long distances)
-- and verify both Fisher uncertainty and separation from the up/down mirrored valley.
local function HeightFromRanges(q)
	local n = q.no
	if n < 4 or not (q.raySigma or q.rangeFix) then
		return nil
	end
	local my, cross, spread = 0, 0, 0
	for i = 1, n do
		my = my + q.oy[i] / n
	end
	for i = 1, n do
		local dy = q.oy[i] - my
		spread = spread + dy * dy
		cross = cross + dy * ((q.x - q.ox[i]) ^ 2 + (q.z - q.oz[i]) ^ 2 + dy * dy - q.od[i] ^ 2)
	end
	if spread < n * 80 ^ 2 then
		return nil
	end
	local yLin = my + max(-3000, min(3000, cross / (2 * spread)))
	local y, rss, iyy = SolveHeightFrom(q, n, yLin)
	local altRss
	local s1, s2
	if abs(y - my) > 150 then
		s1 = 2 * my - y
	else
		s1, s2 = my + 500, my - 500
	end
	for k = 1, s2 and 2 or 1 do
		local ty, trss, tiyy = SolveHeightFrom(q, n, k == 1 and s1 or s2)
		if trss < rss then
			if abs(ty - y) > 250 then
				altRss = altRss and min(altRss, rss) or rss
			end
			y, rss, iyy = ty, trss, tiyy
		elseif abs(ty - y) > 250 then
			altRss = altRss and min(altRss, trss) or trss
		end
	end
	local rms = sqrt(rss / n)
	if rms > 120 or iyy <= 1e-6 or (n < 5 and rms > 5) then
		return nil
	end
	local sHat = sqrt(rss / (n - 1))
	local hErr = min(q.raySigma or 100, q.rangeFix or 100)
	local errScale = max(2, sHat) + hErr * 0.25
	if errScale / sqrt(iyy) >= 90 then
		return nil
	end
	if abs(y - my) > 120 then
		local altRms
		if altRss then
			altRms = sqrt(altRss / n)
		else
			altRms = RangeRms(q, q.x, 2 * my - y, q.z)
		end
		if altRms <= max(sHat * 1.45 + 3, sHat + 6) then
			return nil
		end
	end
	return y
end

-- The stored node of a place follows it while it gets better.
local function Follow(self, q)
	if not q.recX or not q.solved or self.zone.id ~= self.live.zone then
		return
	end
	local dx, dz = q.x - q.recX, q.z - q.recZ
	local threshold = min(10, max(1, min(q.rangeFix or 10, q.raySigma or 10)))
	if dx * dx + dz * dz < threshold^2 and (not (q.recOwn or q.fixY) or abs(q.y - q.recY) < 10) then
		return
	end
	local i = self:NodeAt(q.recKind, q.recX, q.recY, q.recZ)
	if not i or self.zone.fixed[i] or self.zone.got[i] then
		q.recX = nil -- harvested or removed meanwhile, or found by the player: no estimate moves that
		return
	end
	-- the height of a harvested one is better than any guess
	q.recY = (q.recOwn or q.fixY) and q.y or self.zone.y[i]
	self:MoveNode(i, q.x, q.recY, q.z)
	q.recX, q.recZ = q.x, q.z
end

-- A place that was worked out from distances is the node's own; a recorded one near it is where a player stood beside it, or
-- an earlier guess. It is put right, and follows from now on.
local function Adopt(self, q)
	if q.recX or not q.solved or q.no < 4 or q.kind == UNKNOWN or self.zone.id ~= self.live.zone then
		return
	end
	if q.adoptX and (q.x - q.adoptX) ^ 2 + (q.z - q.adoptZ) ^ 2 < 100 ^ 2 then
		return
	end
	q.adoptX, q.adoptZ = q.x, q.z
	local zone = self.zone
	local i, iD
	for j = 1, zone.n do
		local d = (zone.x[j] - q.x) ^ 2 + (zone.z[j] - q.z) ^ 2
		if not zone.fixed[j] and not zone.got[j] and zone.t[j] == q.kind and (abs(zone.y[j] - q.y) <= self.FLOOR_CM or (q.rangeFix and d < SAME_SPOT_CM ^ 2)) then
			if not iD or d < iD then
				i, iD = j, d
			end
		end
	end
	if not i then
		return
	end
	local dx, dz = self.zone.x[i] - q.x, self.zone.z[i] - q.z
	if dx * dx + dz * dz > ADOPT_CM * ADOPT_CM then
		return
	end
	q.recorded, q.recOwn = true, false
	q.recX, q.recY, q.recZ, q.recKind = zone.x[i], zone.y[i], zone.z[i], q.kind
	self.live.adopted = self.live.adopted + 1
end

-- Others of its kind about a recorded place that was worked out are earlier guesses at the same node (0.2.0 to 0.2.2 recorded
-- guesses) unless another place on the compass is theirs. Should one of them have been real, it is recorded again when it is
-- seen.
local function ClearGuesses(self, q)
	local zone = self.zone
	if not q.recX or not q.solved or q.no < RECORD_OBS or zone.id ~= self.live.zone then
		return
	end
	for j = zone.n, 1, -1 do
		if not zone.fixed[j] and not zone.got[j] and zone.t[j] == q.kind and abs(zone.y[j] - q.recY) <= self.FLOOR_CM and not (abs(zone.x[j] - q.recX) < 10 and abs(zone.z[j] - q.recZ) < 10) then
			local ox, oz = zone.x[j] - q.x, zone.z[j] - q.z
			if ox * ox + oz * oz <= NEIGHBOUR_CM * NEIGHBOUR_CM then
				local claimed = false
				for _, p in ipairs(self.live.places) do
					if p ~= q then
						local px, pz = zone.x[j] - p.x, zone.z[j] - p.z
						if px * px + pz * pz <= ADOPT_CM * ADOPT_CM then
							claimed = true
						end
					end
				end
				if not claimed then
					self:RemoveNode(j)
				end
			end
		end
	end
end

-- Each calibrated texture supplies a line of sight as well as a range. A slant
-- range on a hill, or a range sampled one frame late, need not intersect the
-- other range circles at the node. The horizontal sight lines still cross there.
-- Keep a bounded set of independent viewpoints. Coordinates in the sums are
-- relative to the first viewpoint so large raw world coordinates cancel cleanly.
local offsets = {}
local function CompassOffset(l, now)
	if now < (l.offsetAt or 0) then return end
	l.offsetAt = now + 1000
	local n = 0
	local independent = 0
	for _, p in ipairs(l.places) do
		if p.angularOffset then independent = independent + 1 end
	end
	for _, p in ipairs(l.places) do
		local offset = p.angularOffset or (independent < 3 and p.offset)
		if offset then
			n = n + 1
			offsets[n] = offset
		end
	end
	for i = #offsets, n + 1, -1 do offsets[i] = nil end
	if n < 3 then return end
	table.sort(offsets)
	local median = offsets[floor((n + 1) / 2)]
	local agreeing, sum = 0, 0
	for i = 1, n do
		if abs(offsets[i] - median) < 0.012 then
			agreeing, sum = agreeing + 1, sum + offsets[i]
		end
	end
	if agreeing >= 3 and agreeing * 2 > n then
		l.offset = sum / agreeing
		l.angularConsensus = independent >= 3
	end
end

local function AddRay(q, px, pz, cm, rel, scale, l)
	local r = q.rays
	if not r then r = {}; q.rays = r end
	for i = 1, #r, RAY_STRIDE do
		if (r[i] - px) ^ 2 + (r[i+1] - pz) ^ 2 < OBS_STEP_CM ^ 2 then return false end
	end
	local i = q.nextRay or 1
	local lastRay = max(i, #r - RAY_STRIDE + 1)
	r[i], r[i+1], r[i+4] = px, pz, cm
	r[i+5], r[i+6], r[i+7] = l.heading + pi, rel, l.turnRate
	local lag = l.lag or 0
	-- A bearing observed before calibration still contains the original
	-- information. Apply the current scale and latency to the whole fit.
	local start, last = i, i
	if scale ~= q.rayScale or lag ~= q.rayLag then start, last = 1, lastRay end
	for j = start, last, RAY_STRIDE do
		local bearing = r[j+5] - r[j+6]*scale - r[j+7]*lag
		r[j+2], r[j+3] = sin(bearing), cos(bearing)
	end
	q.rayScale, q.rayLag = scale, lag
	q.nextRay = i + RAY_STRIDE > RAY_MAX * RAY_STRIDE and 1 or i + RAY_STRIDE
	return true
end

-- Resection from bearings alone. For a common heading correction a, rotate
-- the observer offsets into the raw bearing frame. Their components along
-- the normal are c*b0 + s*b1. Project each column onto the two position
-- coordinates and choose the angle with the smallest perpendicular residual.
local function BearingOffset(r, n, ox, oz)
	if n < 6 then return end
	local xx, xz, zz, x0, z0, x1, z1, e00, e01, e11 = 0,0,0,0,0,0,0,0,0,0
	for i = 1, #r, RAY_STRIDE do
		local ux, uz = r[i+2], r[i+3]
		local nx, nz = uz, -ux
		local dx, dz = r[i]-ox, r[i+1]-oz
		local b0, b1 = nx*dx+nz*dz, -ux*dx-uz*dz
		xx, xz, zz = xx+nx*nx, xz+nx*nz, zz+nz*nz
		x0, z0, x1, z1 = x0+nx*b0, z0+nz*b0, x1+nx*b1, z1+nz*b1
		e00, e01, e11 = e00+b0*b0, e01+b0*b1, e11+b1*b1
	end
	local det = xx*zz-xz*xz
	if det < 0.006*n*n then return end
	local ax, az = (zz*x0-xz*z0)/det, (xx*z0-xz*x0)/det
	local bx, bz = (zz*x1-xz*z1)/det, (xx*z1-xz*x1)/det
	e00, e01, e11 = e00-x0*ax-z0*az, e01-x0*bx-z0*bz, e11-x1*bx-z1*bz
	if e11-e00 < n*200^2 then return end
	local a = 0.5*atan2(-2*e01, e11-e00)
	local c, s = cos(a), sin(a)
	local error2 = max(0, c*c*e00 + 2*c*s*e01 + s*s*e11)
	if abs(a) < 0.12 and error2 < n*15^2 and (error2+4)/(e11-e00) < 0.006^2 then return a end
end

local function FitRays(l, q, now)
	local r = q.rays
	local n = #r / RAY_STRIDE
	if n < 3 then return end
	local ox, oz = r[1], r[2]
	local mx, mz, vx, vz, dot, cross, spread, vspread = 0, 0, 0, 0, 0, 0, 0, 0
	for i = 1, #r, RAY_STRIDE do
		local x, z = r[i] - ox, r[i+1] - oz
		local dx, dz = r[i+2] * r[i+4], r[i+3] * r[i+4]
		mx, mz, vx, vz = mx + x, mz + z, vx + dx, vz + dz
		spread, vspread = spread + x*x + z*z, vspread + dx*dx + dz*dz
		dot, cross = dot - x*dx - z*dz, cross - x*dz + z*dx
	end
	mx, mz, vx, vz = mx/n, mz/n, vx/n, vz/n
	spread = spread/n - mx*mx - mz*mz
	vspread = vspread/n - vx*vx - vz*vz
	dot, cross = dot/n + mx*vx + mz*vz, cross/n + mx*vz - mz*vx
	-- A stationary node seen from two places has opposite changes in player
	-- position and relative target vector. Their rotation measures heading bias
	-- independently of our estimated or saved position for that node.
	if n >= 4 and spread > 650 ^ 2 and dot > 0 then
		local angle = atan2(cross, dot)
		local residual = spread + vspread - 2 * sqrt(dot*dot + cross*cross)
		if abs(angle) < 0.12 and (residual < 35^2 or (n >= 6 and spread > 1200^2 and residual < 90^2)) then
			q.offset = angle
			q.offsetResidual = residual
			CompassOffset(l, now)
		end
	end
	local bearingOffset = BearingOffset(r, n, ox, oz)
	if bearingOffset then
		q.angularOffset = bearingOffset
		CompassOffset(l, now)
	end
	local angle = (l.angularConsensus and l.offset) or q.angularOffset or l.offset
		or (q.offsetResidual and q.offsetResidual < 5^2 and q.offset) or 0
	local c, s = cos(angle), sin(angle)
	-- Even nearly parallel rays constrain the cross-track coordinate. If the
	-- measured endpoints cluster, prefer their centroid over an older fix that
	-- demonstrably misses the new bearings or distances. A stable elevated fix
	-- can still satisfy both through its measured height difference.
	local scatter = sqrt(max(0, spread + vspread - 2*(c*dot + s*cross)))
	local sameLevel = not q.fixY
	if sameLevel then
		for i = 2, q.no do
			if abs(q.oy[i]-q.oy[1]) > 50 then sameLevel = false; break end
		end
	end
	if sameLevel and n >= 5 and spread > 400^2 and scatter < 100 then
		local tx, tz = ox+mx+c*vx+s*vz, oz+mz+c*vz-s*vx
		local offOld, offNew, rangeOld = 0, 0, 0
		for i = 1, #r, RAY_STRIDE do
			local dx, dz = q.x-r[i], q.z-r[i+1]
			local ux, uz = c*r[i+2]+s*r[i+3], c*r[i+3]-s*r[i+2]
			offOld = offOld + (dx*uz-dz*ux)^2/n
			offNew = offNew + ((tx-r[i])*uz-(tz-r[i+1])*ux)^2/n
			rangeOld = rangeOld + (sqrt(dx*dx+dz*dz+(q.height2 or 0))-r[i+4])^2/n
		end
		if (tx-q.x)^2 + (tz-q.z)^2 > (25 + scatter/sqrt(n))^2
			and (offOld > (15 + 1.5*sqrt(offNew))^2 or rangeOld > (20 + 1.5*scatter)^2) then
			q.x, q.z = tx, tz
			q.rangeFix, q.raySigma, q.height2, q.fixY = nil, nil, nil, nil
			q.bx, q.bz = tx, tz
		end
	end
	local xx, xz, zz, gx, gz = 0, 0, 0, 0, 0
	for i = 1, #r, RAY_STRIDE do
		-- Normal to the corrected ray; dot(normal, target - observer) = 0.
		local nx, nz = c*r[i+3] - s*r[i+2], -c*r[i+2] - s*r[i+3]
		local b = nx*(r[i] - ox) + nz*(r[i+1] - oz)
		xx, xz, zz = xx + nx*nx, xz + nx*nz, zz + nz*nz
		gx, gz = gx + nx*b, gz + nz*b
	end
	local det = xx*zz - xz*xz
	if det < 0.008*n*n then return end
	if spread < 200^2 then
		-- A near pin can have ample parallax over a short walk.
		if not (l.angularConsensus and l.turnScale and spread >= max(100, 0.10*q.best)^2 and det >= 0.025*n*n) then return end
	end
	local x, z = ox + (zz*gx - xz*gz)/det, oz + (xx*gz - xz*gx)/det
	local maxOff, maxRangeError, off2, oldOff2, heightSum, heightWeight = 0, 0, 0, 0, 0, 0
	for i = 1, #r, RAY_STRIDE do
		local dx, dz = x - r[i], z - r[i+1]
		local ux, uz = c*r[i+2] + s*r[i+3], c*r[i+3] - s*r[i+2]
		local along, off, range = dx*ux + dz*uz, abs(dx*uz - dz*ux), r[i+4]
		if along <= 0 or off > 30 + 0.012*range or along > range + 150 then return end
		maxOff = max(maxOff, off / range)
		maxRangeError = max(maxRangeError, abs(along - range))
		off2 = off2 + off*off
		oldOff2 = oldOff2 + ((q.x-r[i])*uz - (q.z-r[i+1])*ux)^2
		-- Squaring a noisy range amplifies its error in proportion to its length.
		local weight = 1/(range*range)
		heightSum = heightSum + weight*(range*range - dx*dx - dz*dz)
		heightWeight = heightWeight + weight
	end
	-- Prefer independent intersecting bearings when they really agree (including
	-- when a slant range is longer). Noisy nearly parallel bearings can intersect
	-- several metres short of otherwise accurate ranges.
	if maxOff < 0.004 or maxRangeError < 45 then
		local sigma = (3 + sqrt(off2/n))*sqrt(n/det)
		local calibrated = l.angularConsensus and l.turnScale and maxOff < 0.0015 and sigma < 20
		local worst = 0
		local height2 = max(0, heightSum / heightWeight)
		for i = 1, #r, RAY_STRIDE do
			local d = sqrt((x-r[i])^2 + (z-r[i+1])^2 + height2)
			worst = max(worst, abs(d-r[i+4]))
		end
		if maxRangeError > 200 then
			-- Three slightly delayed headings may cross many metres short of
			-- exact ranges. A large slant correction needs independent ranges
			-- from a wide baseline and agreement with the polar observations.
			local rangeTolerance = 50
			if n >= 6 and maxOff < 0.0015 and sigma < 20 then rangeTolerance = 125 end
			if calibrated then
				-- On a steep slope the horizontal endpoints inferred from slant
				-- ranges can all overshoot. Check independent angles and the
				-- reconstructed slant distances instead of imposing a flat prior.
				if worst > 125 or det < 0.025*n*n then return end
			elseif n < 5 or worst > rangeTolerance or det < 0.025*n*n
				or (x-q.bx)^2 + (z-q.bz)^2 > (300 + 0.04*q.best)^2 then
				return
			end
		end
		if maxOff >= 0.001 and worst > 125 and maxRangeError > 125 then return end
		local excludesOld = calibrated and n >= 6 and sqrt(oldOff2/n) > 25 + 3*sigma
		return x, z, sigma, worst < 60 and height2 or 0, maxOff, excludesOld
	end
end

-- Do the distances, or the bearings, pin a place down?
local function Precise(q)
	return q.rangeFix ~= nil or (q.raySigma ~= nil and q.raySigma < PRECISE_CM)
end

-- Is a place good enough to be written down? One that the distances or the bearings pin down is. One that only fits them is when
-- no other resource is near it: distances of two neighbours, taken for one node's, fit a place that is neither's.
local function Sure(l, q)
	if q.obs and not (A.sv.compassModel and A.track.proved) then
		return false -- what the compass measures from is not known yet
	elseif Precise(q) then
		return true
	elseif not q.solved or q.no < LOOSE_OBS then
		return false
	end
	for i = 1, #l.places do
		local p = l.places[i]
		if p ~= q and (p.x - q.x) ^ 2 + (p.z - q.z) ^ 2 < ALONE_CM ^ 2 then
			return false
		end
	end
	return true
end

-- Writes a place down when it is good enough.
local function Record(self, q)
	local l = self.live
	if self.sv.liveRecord and not q.recorded and not q.doubt and q.kind ~= UNKNOWN and q.no >= RECORD_OBS and Sure(l, q) and self.zone.id == l.zone then
		q.recorded = true
		-- a place that is already known is the better one: only new ones are added
		self.guessing = true
		local new = not self:FindNode(q.kind, q.x, q.y, q.z) and self:AddNode(q.kind, q.x, q.y, q.z)
		self.guessing = nil
		if new then
			q.recX, q.recY, q.recZ, q.recKind, q.recOwn = q.x, q.y, q.z, q.kind, true
			l.recorded = l.recorded + 1
		end
	end
end

-- A sighting at (x, z), `cm` away from (px, pz); name may be nil. Returns its place.
local function Sight(self, name, cm, px, pz, x, y, z, now, side, rel, scale)
	local l = self.live
	local width0 = Window(l)
	local width = side and SIDE_ANGLE or width0
	local best, bestFit
	for i = 1, #l.places do
		local q = l.places[i]
		local otherFloor = cm <= ARM_CM and q.best <= ARM_CM and abs(y - q.y) > self.FLOOR_CM
		if not otherFloor and not (name and q.name and q.name ~= name) and q.seenAt ~= now then -- one pin is one node: not two of a tick
			local fit = Match(q, px, pz, x, z, cm, width, y)
			if fit <= 1 and (not best or fit < bestFit) then
				best, bestFit = q, fit
			end
		end
	end
	local metres = max(cm / 100, 2)
	local weight = 1 / (metres * metres)
	if best then
		best.seenAt, best.vx, best.vz = now, px, pz
		if not side and best.solved then
			local dx, dz = best.x - px, best.z - pz
			local angle = abs(atan2(dx, dz) - atan2(x - px, z - pz))
			angle = min(angle, 2 * pi - angle)
			if cm > 1000 and angle < 0.3 then
				l.windowN = min(l.windowN + 1, 1000)
				l.windowMax = max(l.windowMax * 0.998, angle)
			end
		end
		if not side or side == "measured" then
			local step = weight / (best.weight + weight)
			best.bx, best.bz = best.bx + (x - best.bx) * step, best.bz + (z - best.bz) * step
			best.best = min(best.best, cm)
			local nearest = max(best.best / 100, 2)
			best.weight = min(best.weight + weight, 10 / (nearest * nearest))
		end
		best.n, best.at, best.missed = best.n + 1, now, 0
		local fresh = (not side or side == "measured") and Observe(best, px, pz, cm, y)
		local movedXY = false
		if fresh then
			if best.rangeFix and best.no >= 4 then
				local rmsNow = RangeRms(best, best.x, best.fixY, best.z, best.height2)
				if rmsNow > max(75, best.rangeFix * 5) then
					best.rangeFix = nil
				end
			end
			local sx, sz, height2, errorCm = SlantFix(best)
			if sx and (not best.rangeFix or errorCm <= best.rangeFix) and SupportsRays(best, sx, sz) then
				best.solved, best.x, best.z = true, sx, sz
				best.rangeFix, best.height2, best.observerY = errorCm, height2, y
				movedXY = true
			end
		end
		if fresh and not best.raySigma and not best.rangeFix then
			local sx, sz, height, fix = Solve(best)
			if sx then
				best.solved, best.x, best.z = true, sx, sz
				best.fixY = height or best.fixY
				best.rangeFix = fix
				movedXY = true
			elseif sz then -- the distances are not of one node: start over from the bearings
				best.no, best.solved, best.fixY = 0, false, nil
			end
		end
		if not best.solved then
			best.x, best.z = best.bx, best.bz
		end
		if rel and AddRay(best, px, pz, cm, rel, scale, l) then
			if best.raySigma then
				local calCons = l.angularConsensus and 1 or 0
				local calScale, calLag, calOff = l.turnScale or 0, l.lag or 0, l.offset or 0
				if calCons > (best.rayCalCons or 0)
					or abs(calScale - (best.rayCalScale or 0)) > 0.02
					or abs(calLag - (best.rayCalLag or 0)) > 0.008
					or abs(calOff - (best.rayCalOff or 0)) > 0.008 then
					best.raySigma = nil
				end
			end
			local rx, rz, sigma, height2, angularError, excludesOld = FitRays(l, best, now)
			if rx and (excludesOld or ((not best.rangeFix or (angularError < 0.0015 and sigma < best.rangeFix))
				and (not best.raySigma or sigma <= best.raySigma))) then
				best.x, best.z, best.solved = rx, rz, true
				if excludesOld then best.rangeFix = nil end
				best.raySigma, best.height2, best.observerY = sigma, height2, y
				best.rayCalCons = l.angularConsensus and 1 or 0
				best.rayCalScale, best.rayCalLag, best.rayCalOff = l.turnScale or 0, l.lag or 0, l.offset or 0
				movedXY = true
			end
		end
		if fresh or movedXY or (not side and cm <= ARM_CM and abs(best.y - y) > self.FLOOR_CM) then
			if fresh or movedXY then
				local hy = HeightFromRanges(best)
				if hy then
					best.fixY = hy
				elseif best.fixY and best.no >= 4 then
					local gy = Ground(best.x, y, best.z, px, pz, best)
					local rmsFix = RangeRms(best, best.x, best.fixY, best.z)
					local rmsGround = RangeRms(best, best.x, gy, best.z)
					if rmsFix > max(100, rmsGround + 25) then
						best.fixY = nil
					end
				end
			end
			best.y = best.fixY or Ground(best.x, y, best.z, px, pz, best)
		end
		if Precise(best) then
			best.err = min(SOLVED_CM, max(30, min(best.rangeFix or SOLVED_CM, best.raySigma or SOLVED_CM) * 2))
		else
			best.err = best.solved and SOLVED_CM or GUESS_CM + width0 * best.best
		end
		if not best.show and (best.solved or best.n >= SHOW_SEEN) then
			best.show = true
			self:LiveChanged()
		end
		if (A.LiveSettled(best) or false) ~= (best.settled or false) then
			best.settled = A.LiveSettled(best)
			self:LiveChanged()
		end
		if name and not best.name then
			best.name, best.kind = name, self:LiveKind(name)
			self:LiveChanged()
		end
		Adopt(self, best)
		Follow(self, best)
		if fresh then
			ClearGuesses(self, best)
		end
		if abs(best.x - best.drawnX) > 20 or abs(best.y - best.drawnY) > 20 or abs(best.z - best.drawnZ) > 20 then
			best.drawnX, best.drawnY, best.drawnZ = best.x, best.y, best.z
			self:LiveChanged()
		end
	elseif side and side ~= "measured" then
		return nil -- an uncalibrated side pin can only refresh an existing track
	elseif #l.places < MAX_PLACES then
		local ground = Ground(x, y, z, px, pz)
		best = { name = name, kind = self:LiveKind(name), x = x, y = ground, z = z, bx = x, bz = z, drawnX = x, drawnY = ground, drawnZ = z, best = cm, weight = weight, n = 1,
			at = now, seenAt = now, show = name ~= nil, err = GUESS_CM + width0 * cm, vx = px, vz = pz, missed = 0, solved = false, no = 0, ox = {}, oz = {}, od = {}, oy = {} }
		Observe(best, px, pz, cm, y)
		if rel then AddRay(best, px, pz, cm, rel, scale, l) end
		l.places[#l.places + 1] = best
		self:LiveChanged()
	else
		return nil
	end
	if not side then
		best.previousCenterAt, best.centerAt = best.centerAt, now
		best.centerX, best.centerZ, best.centerDistance = x, z, cm
	end
	Record(self, best)
	return best
end

-- Does place p explain everything that was seen of place q? Every distance must fit, and the bearing be within the middle's width.
local function Explains(p, q, width)
	for i = 1, q.no do
		local dx, dz = p.x - q.ox[i], p.z - q.oz[i]
		local dy = p.fixY and p.fixY - q.oy[i] or 0
		local d = sqrt(dx * dx + dz * dz + dy * dy)
		local vx, vz = q.ox[i] - p.vx, q.oz[i] - p.vz
		local moved = min(1, 2 * sqrt(vx * vx + vz * vz) / max(q.od[i], 1))
		local guess = p.solved and 0 or width * p.best * moved
		if abs(d - q.od[i]) > MERGE_RANGE_CM + MERGE_RANGE_PART * q.od[i] + guess then
			return false
		end
	end
	local ax, az, bx, bz = p.x - q.vx, p.z - q.vz, q.x - q.vx, q.z - q.vz
	local angle = abs(atan2(ax, az) - atan2(bx, bz))
	angle = min(angle, 2 * pi - angle)
	return angle * sqrt(bx * bx + bz * bz) <= SAME_CROSS_CM + 2 * width * max(q.best, sqrt(bx * bx + bz * bz))
end

local scratch = { ox = {}, oz = {}, od = {}, oy = {} }
-- Could the distances of both be those of one node? Returns its place.
local function Joint(p, q)
	local s = scratch
	s.no = 0
	for j = 1, 2 do
		local from = j == 1 and p or q
		for i = 1, from.no do
			s.no = s.no + 1
			s.ox[s.no], s.oz[s.no], s.od[s.no], s.oy[s.no] = from.ox[i], from.oz[i], from.od[i], from.oy[i]
		end
	end
	s.best = min(p.best, q.best)
	local w = p.weight + q.weight
	s.bx, s.bz = (p.bx * p.weight + q.bx * q.weight) / w, (p.bz * p.weight + q.bz * q.weight) / w
	return Solve(s)
end

-- Places that are one node become one: `p` is kept (the better one), `q` goes into it.
local function Absorb(p, q, x, z)
	local w = p.weight + q.weight
	p.bx, p.bz = (p.bx * p.weight + q.bx * q.weight) / w, (p.bz * p.weight + q.bz * q.weight) / w
	p.weight, p.n, p.best = w, p.n + q.n, min(p.best, q.best)
	p.at, p.show = max(p.at, q.at), p.show or q.show
	if not p.name and q.name then
		p.name, p.kind = q.name, q.kind
	end
	for i = 1, q.no do
		Observe(p, q.ox[i], q.oz[i], q.od[i], q.oy[i])
	end
	if x and not p.rangeFix and not p.raySigma and SupportsRays(p, x, z) and SupportsRays(q, x, z) then
		p.solved, p.x, p.z = true, x, z
	elseif not p.solved then
		p.x, p.z = p.bx, p.bz
	end
	if not p.recX and q.recX then
		p.recX, p.recY, p.recZ, p.recKind, p.recOwn, p.recorded = q.recX, q.recY, q.recZ, q.recKind, q.recOwn, true
	end
end

-- Two pins of one tick are two nodes, so their places stay two. But a place is not always of the same pin: where two guesses
-- that were once seen together turn out to lie on one spot, both are of the node that is there.
local function Apart(p, q)
	return p.apart == q or q.apart == p
end

local function Coincide(p, q)
	return Precise(p) and Precise(q) and (p.x - q.x) ^ 2 + (p.z - q.z) ^ 2 <= SAME_SPOT_CM ^ 2
end

-- A place that nobody has seen for a while, close to one of its name that was seen since: an earlier mistake about the same
-- node. (If it was a node of its own after all, it comes back when it is looked at.)
local function DropShadows(self, now)
	local l = self.live
	for i = #l.places, 1, -1 do
		local q = l.places[i]
		if now - q.at > SHADOW_MS then
			for j = 1, #l.places do
				local p = l.places[j]
				if p ~= q and p.at - q.at > SHADOW_MS and (not Apart(p, q) or q.no < RECORD_OBS) and not (p.name and q.name and p.name ~= q.name) and (p.solved or not q.solved) then
					local dx, dz = p.x - q.x, p.z - q.z
					local far2 = dx * dx + dz * dz
					-- its height is the ground's at most, or a mistake of its own (above taken for below)
					local level = abs(p.y - q.y) <= self.FLOOR_CM
						or (now - q.at > 2 * SHADOW_MS and not Precise(q)) or (now - q.at > STALE_MS and far2 <= SAME_SPOT_CM * SAME_SPOT_CM)
					if far2 <= SHADOW_CM * SHADOW_CM and level then
						if q.recX and q.recOwn and self.zone.id == l.zone then
							local k = self:NodeAt(q.recKind, q.recX, q.recY, q.recZ)
							if k and not self.zone.fixed[k] and not self.zone.got[k] and not (p.recX and abs(p.recX - q.recX) < 10 and abs(p.recZ - q.recZ) < 10 and abs(p.recY - q.recY) < 20) then
								self:RemoveNode(k)
							end
						end
						Drop(self, i)
						break
					end
				end
			end
		end
	end
end

local function Consolidate(self, now)
	local l = self.live
	local width = Window(l)
	DropShadows(self, now)
	for i = #l.places, 1, -1 do
		local q = l.places[i]
		if q then
			for j = i - 1, 1, -1 do
				local p = l.places[j]
				-- two pins of one tick are two nodes
				if abs(p.y - q.y) <= self.FLOOR_CM and not (p.name and q.name and p.name ~= q.name) and not (p.seenAt == q.seenAt) and (not Apart(p, q) or Coincide(p, q)) then
					local keep, gone = p, q
					if q.solved and not p.solved or (q.solved == p.solved and q.no > p.no) then
						keep, gone = q, p
					end
					if Explains(keep, gone, width) then
						local x, z = nil, nil
						local contradicts
						if not (keep.solved and gone.solved) then
							x, z = Joint(keep, gone)
							contradicts = not x and z
							-- A wide central name can overlap an unnamed side pin.
							-- Before transferring a name, require independent positions
							-- or a joint fix consistent with both sets of bearings.
							if not keep.name and gone.name then
								if x then
									contradicts = not (SupportsRays(keep, x, z) and SupportsRays(gone, x, z))
								else
									contradicts = contradicts or not keep.solved
								end
							end
						else
							local dx, dz = keep.x - gone.x, keep.z - gone.z
							contradicts = dx * dx + dz * dz > ADOPT_CM * ADOPT_CM
						end
						if not contradicts then
							Absorb(keep, gone, x, z)
							l.merged = l.merged + 1
							if keep == q then
								l.places[j] = q
							end
							table.remove(l.places, i)
							self:LiveChanged()
							break
						end
					end
				elseif p.seenAt == q.seenAt and p.seenAt == now then
					p.apart, q.apart = q, p
				end
			end
		end
	end
end

-- The ratio of world centimetres to the compass's (1 almost everywhere): walking straight towards a node, both change by the
-- same way. A wrong ratio puts every place wrong, so it takes many stretches that agree, towards several nodes, and one
-- stretch is of one PLACE seen again and again -- 0.2.2 went by the name, took two nodes of one name for one, and learned
-- nonsense.
local function EffectiveUnit(l, saved)
	return l.compassOverride or l.mapRatio or saved or l.ratio or 1
end

local function LearnUnit(self, q, cm, look, x, z, now)
	local l = self.live
	local u = q.walk
	if not u or now - u.at > UNIT_GAP_MS then
		q.walk = { cm = cm, x = x, z = z, at = now }
		return
	end
	u.at = now
	local dx, dz = x - u.x, z - u.z
	local way = sqrt(dx * dx + dz * dz)
	if way < 800 then
		return
	end
	local ahead = (dx * sin(look) + dz * cos(look)) / way
	local less = u.cm - cm
	u.cm, u.x, u.z = cm, x, z
	if ahead < 0.985 or way > 3000 or less < 200 or cm < 1500 then
		return
	end
	local ratio = way * ahead / less
	if ratio < 0.3 or ratio > 3 then
		return
	end
	l.unitN, l.unitSum, l.unitSum2 = l.unitN + 1, l.unitSum + ratio, l.unitSum2 + ratio * ratio
	l.unitPlaces[q] = true
	if l.unitN < UNIT_SAMPLES then
		return
	end
	local mean = l.unitSum / l.unitN
	local spread = sqrt(max(0, l.unitSum2 / l.unitN - mean * mean))
	local places = 0
	for _ in pairs(l.unitPlaces) do
		places = places + 1
	end
	l.unitN, l.unitSum, l.unitSum2, l.unitPlaces = 0, 0, 0, {}
	if spread > UNIT_SPREAD * mean or places < UNIT_PLACES then
		return
	end
	local unit = abs(mean - 1) < UNIT_PLAIN and 1 or mean
	if abs(unit / EffectiveUnit(l, self.sv.units[l.zone]) - 1) > 0.02 then
		self.sv.units[l.zone] = abs(unit / (l.ratio or 1) - 1) > 0.02 and unit or nil
		l.compassOverride = self.sv.units[l.zone]
		l.places = {} -- they were worked out with the other ratio
		self:LiveChanged()
	end
end

-- ---------------------------------------------------------------------------------------
-- The tick
-- ---------------------------------------------------------------------------------------

local ours, oursCount = {}, 0
local function IsOurs(child)
	if type(child.GetTextureFileName) ~= "function" then
		-- no picture to be asked for: by where it is drawn (what SetPinInfo was told)
		return type(child.GetDrawLayer) == "function" and type(child.GetDrawLevel) == "function" and type(child.GetScale) == "function"
			and child:GetDrawLayer() == DL_OVERLAY and child:GetDrawLevel() >= DRAW_LEVEL and child:GetDrawLevel() < DRAW_LEVEL + 100
	end
	local file = child:GetTextureFileName()
	if type(file) ~= "string" then
		return false
	end
	local is = ours[file] -- asked hundreds of times a second about the same few pictures
	if is == nil then
		is = file:lower():find(TEXTURE_MARK, 1, true) ~= nil
		if oursCount < 300 then
			oursCount = oursCount + 1
			ours[file] = is
		end
	end
	return is
end

local function ByScale(scale)
	local l = A.live
	if l.sizeB then
		return l.sizeA + l.sizeB * scale
	end
	local style = l.plain and PLAIN or FINE
	return (style[2] - scale) / (style[2] - style[3]) * l.range * 100
end

-- Where the sizes do not say what they were told to (the game may scale the bar as a whole), the line they do follow is found from the
-- middle's pins, whose distance the game tells. Only a line that fits them all is used.
local function LearnSizes(l, scale, cm)
	if l.sizeGood >= SIZE_GOOD or l.sizeB then
		return
	end
	local f = l.sizeFit
	if not f then
		f = { n = 0, s = 0, d = 0, ss = 0, sd = 0, dd = 0, last = 0 }
		l.sizeFit = f
	end
	if abs(cm - f.last) < 150 then
		return
	end
	f.last = cm
	f.n, f.s, f.d = f.n + 1, f.s + scale, f.d + cm
	f.ss, f.sd, f.dd = f.ss + scale * scale, f.sd + scale * cm, f.dd + cm * cm
	if f.n < 12 or l.sizeBad < 6 then
		return
	end
	local vs, vd, c = f.ss / f.n - (f.s / f.n) ^ 2, f.dd / f.n - (f.d / f.n) ^ 2, f.sd / f.n - f.s * f.d / (f.n * f.n)
	if vs > 1e-9 and vd > 1200 ^ 2 and c < 0 and vd - c * c / vs < 120 ^ 2 then
		l.sizeB = c / vs
		l.sizeA = f.d / f.n - l.sizeB * f.s / f.n
		l.sizeGood, l.sizeBad, l.sizeFit = SIZE_GOOD, 0, nil
		A.track.model = 2 -- by the middle's distances, and those are the player's
	elseif f.n >= 200 then
		l.sizeFit = nil
	end
end

-- The factor from the place on the bar to an angle, near the middle.
local function Angles(l)
	return l.turnScale or K_FIRST
end

-- When the observer turns in place, the change in a pin's bar coordinate
-- measures the compass scale directly, even if the pin's XYZ is still unknown.
local function MeasureTurn(l, q, rel, heading, x, z, now)
	if not q then return end
	if q.scaleAt and now - q.scaleAt <= 1000 and (x-q.scaleX)^2 + (z-q.scaleZ)^2 <= 4 then
		local delta = rel - q.scaleRel
		if abs(delta) < 0.12 then return end
		local turn = (heading - q.scaleHeading + pi) % (2*pi) - pi
		local ratio = turn / delta
		if ratio > K_LOW and ratio < K_HIGH then
			-- A delayed compass adds lag * angular velocity to the indicated
			-- heading. Changes of speed separate that term from the bar scale.
			local dv = l.turnRate - q.scaleRate
			local keep = 0.97
			l.rr = (l.rr or 0)*keep + delta*delta
			l.rv = (l.rv or 0)*keep + delta*dv
			l.vv = (l.vv or 0)*keep + dv*dv
			l.rh = (l.rh or 0)*keep + delta*turn
			l.vh = (l.vh or 0)*keep + dv*turn
			l.hh = (l.hh or 0)*keep + turn*turn
			local samples = l.turnSamples or {}
			l.turnSamples = samples
			samples[l.turnNext or 1] = ratio
			l.turnNext = (l.turnNext or 1) % 21 + 1
			if #samples >= K_SAMPLES then
				local ordered = l.turnSorted or {}
				l.turnSorted = ordered
				for i = 1, #samples do ordered[i] = samples[i] end
				table.sort(ordered)
				local n = #ordered
				if ordered[math.ceil(n*0.75)] - ordered[math.ceil(n*0.25)] < 0.035 then
					l.turnScale = ordered[math.ceil(n*0.5)]
				end
				local det = l.rr*l.vv - l.rv*l.rv
				if l.vv > 0.15 and det > 0.2*l.rr*l.vv then
					local scale = (l.rh*l.vv - l.vh*l.rv)/det
					local lag = (l.vh*l.rr - l.rh*l.rv)/det
					if scale > K_LOW and scale < K_HIGH and abs(lag) <= 0.10
						and l.hh - scale*l.rh - lag*l.vh < 0.0002*l.rr then
						l.turnScale, l.lag = scale, lag
					end
				end
			end
		end
	end
	q.scaleX, q.scaleZ, q.scaleAt, q.scaleHeading, q.scaleRel, q.scaleRate = x, z, now, heading, rel, l.turnRate
end

-- The angle to the right of the camera at which a point lies.
local function AngleOf(look, dx, dz)
	local angle = (look - atan2(dx, dz)) % (2 * pi)
	return angle > pi and angle - 2 * pi or angle
end

-- With no readable texture, a name says only that its bearing is somewhere
-- inside the centre window. At a fixed viewpoint the two edges of a full
-- sweep bracket that bearing. Interpolate each edge between the last absent
-- and first present sample (and vice versa at exit).
local function UpdateSweep(q, inside, look, previous, previousAt, px, pz, now)
	if q.solved or q.no ~= 1 or not q.name or q.ox[1] ~= px or q.oz[1] ~= pz then
		q.sweep = nil
		return
	end
	local turn = (look-previous+pi) % (2*pi) - pi
	local sweep = q.sweep
	if not sweep then
		if not inside or abs(turn) <= 0.001 or q.previousCenterAt == previousAt then return end
		sweep = {}
		q.sweep = sweep
	end
	if inside and not sweep.entry then
		if q.previousCenterAt == previousAt then return end -- entry was never observed
		sweep.entry, sweep.startAt, sweep.sign = previous + turn/2, now, turn
		sweep.ticks, sweep.distance = 0, 0
		sweep.valid = abs(turn) > 0.001
	end
	if not sweep.entry then return end
	if turn*sweep.sign <= 0 or now-sweep.startAt > 3000 then sweep.valid = false end
	if inside then
		sweep.ticks = sweep.ticks + 1
		sweep.distance = sweep.distance + q.centerDistance
		return
	end
	local span = (previous + turn/2 - sweep.entry + pi) % (2*pi) - pi
	if sweep.valid and sweep.ticks >= 2 and abs(span) > 0.02 and abs(span) < 2*WINDOW_HIGH then
		local mid = sweep.entry + span/2
		local speed = span/(now-sweep.startAt)
		-- Opposite passes shift in opposite directions if the heading lags.
		-- Interpolate their midpoints to zero turn speed.
		if speed > 0 then
			sweep.right, sweep.rightSpeed = mid, speed
		else
			sweep.left, sweep.leftSpeed = mid, speed
		end
		if sweep.left and sweep.right then
			local arc = (sweep.right-sweep.left+pi) % (2*pi) - pi
			mid = sweep.left - arc*sweep.leftSpeed/(sweep.rightSpeed-sweep.leftSpeed)
		end
		local cm = sweep.distance/sweep.ticks
		q.x, q.z = px + sin(mid)*cm, pz + cos(mid)*cm
		q.bx, q.bz = q.x, q.z
		A:LiveChanged()
	end
	sweep.entry = nil
end

-- Learn where each edge of the central name window actually falls. The
-- signed edge angle includes any compass bias. Its change with camera turn
-- speed measures the relative timing of the compass and the heading.
local function WindowEdge(l, sign, offset, rate, step, calibrate)
	local edges = l.edges
	if not edges then edges = {}; l.edges = edges end
	local e = edges[sign]
	if calibrate and abs(offset) < WINDOW_HIGH then
		if not e then
			e = { n = 0, w = 0, rate = 0, angle = 0, rr = 0, ra = 0, aa = 0 }
			edges[sign] = e
		end
		local w = 1/(0.01 + abs(step))^2
		local total = e.w*0.98 + w
		local dr, da = rate-e.rate, offset-e.angle
		e.rate, e.angle = e.rate + dr*w/total, e.angle + da*w/total
		e.rr = e.rr*0.98 + w*dr*(rate-e.rate)
		e.ra = e.ra*0.98 + w*dr*(offset-e.angle)
		e.aa = e.aa*0.98 + w*da*(offset-e.angle)
		e.w, e.n = total, min(1000, e.n+1)
	end
	if not e or e.n < 12 or e.rr < 0.1*e.w then return end
	local lag = e.ra/e.rr
	if abs(lag) <= 0.12 and e.aa-lag*e.ra < 0.035^2*e.w then
		return e.angle + lag*(rate-e.rate)
	end
end

local function CrossWindowEdge(l, q, now, x, z, heading, previousHeading, elapsed)
	local inside = q.centerAt == now
	local wasInside = q.centerAt == l.sweepAt or (inside and q.previousCenterAt == l.sweepAt)
	if inside == wasInside or not q.name or not q.centerDistance or q.centerDistance < 1000 then return end
	local turn = (heading-previousHeading+pi) % (2*pi) - pi
	local before = AngleOf(previousHeading+pi, q.x-l.sweepX, q.z-l.sweepZ)
	local after = AngleOf(heading+pi, q.x-x, q.z-z)
	local step = (after-before+pi) % (2*pi) - pi
	if abs(step) < 0.005 or abs(step) > 0.22 then return end
	local sign = (step > 0) == inside and -1 or 1
	local calibrated = min(q.rangeFix or 100, q.raySigma or 100) < 5 and q.no >= 4
	local edge = WindowEdge(l, sign, before+step/2, turn*1000/elapsed, step, calibrated)
	if not edge or q.solved or q.centerHadTexture or (q.sweep and q.sweep.left and q.sweep.right) then return end
	-- Intersect the bearing at the crossing with the range circle of the
	-- adjacent sample where the pin was visible, allowing for observer motion.
	local yaw = previousHeading + pi + turn/2 - edge
	local ux, uz = sin(yaw), cos(yaw)
	local dx, dz = (x-l.sweepX)/2, (z-l.sweepZ)/2
	local mx, mz = x-dx, z-dz
	if inside then dx, dz = -dx, -dz end
	local r2 = q.centerDistance^2 - (dx*uz-dz*ux)^2
	if r2 <= 0 then return end
	local along = sqrt(r2) - dx*ux - dz*uz
	local tx, tz = mx + ux*along, mz + uz*along
	local uncertainty = 30 + q.centerDistance*abs(step)/2
	if inside then
		q.entryX, q.entryZ, q.entryError, q.entryAt = tx, tz, uncertainty, now
	elseif q.entryX and now-q.entryAt <= 3000 then
		-- A spawn or a disappearing name can mimic a crossing. Independent
		-- entry and exit estimates must be compatible before moving the marker.
		if (tx-q.entryX)^2+(tz-q.entryZ)^2 <= (uncertainty+q.entryError)^2 then
			local w = q.entryError^2 / (q.entryError^2 + uncertainty^2)
			q.x, q.z = q.entryX + w*(tx-q.entryX), q.entryZ + w*(tz-q.entryZ)
			q.bx, q.bz = q.x, q.z
			q.windowConfirmed = true
			A:LiveChanged()
		end
		q.entryX = nil
	end
end

local children, rels, scales, levels, sizes = {}, {}, {}, {}, {} -- scratch: our pins on the bar

local function ReadChildren(l)
	local compass = ZO_CompassContainer
	local cx = compass:GetCenter()
	local half = compass:GetWidth() * 0.5
	local n = 0
	if half > 1 then
		for i = 1, min(compass:GetNumChildren(), MAX_CHILDREN) do
			local child = compass:GetChild(i)
			if child and IsOurs(child) and not child:IsHidden() then
				n = n + 1
				children[n], rels[n], scales[n] = child, (child:GetCenter() - cx) / half, child:GetScale()
				NoteStep(l, child, scales[n])
				levels[n] = type(child.GetDrawLevel) == "function" and child:GetDrawLevel() or nil
			end
		end
	end
	l.shown = n
	l.shownMax = max(l.shownMax, n)
	return n
end

local ranges, names = {}, {}

-- Raw world centimetres per centimetre of the game's own world: some zones have two scales, and the compass counts in the second (so
-- NodeDetection). Both positions can be read, and how far each moves tells it.
-- The two zone transforms provide a scale before the first step. Check both
-- directions to discard clipped map edges, unavailable maps and zero spans.
local function MapSpan(project, zone, x, y, z)
	local ax, az = project(zone, x-500, y, z-500)
	local bx, bz = project(zone, x, y, z)
	local cx, cz = project(zone, x+500, y, z+500)
	if not (A.IsNumber(ax) and A.IsNumber(az) and A.IsNumber(bx) and A.IsNumber(bz)
		and A.IsNumber(cx) and A.IsNumber(cz)) then return end
	if min(ax, az, bx, bz, cx, cz) <= 0 or max(ax, az, bx, bz, cx, cz) >= 1 then return end
	local dx, dz = cx-ax, cz-az
	local span = sqrt(dx*dx + dz*dz)
	if span > 1e-7 and abs((ax+cx)/2-bx) + abs((az+cz)/2-bz) < span*0.01 then return span end
end

local function ZoneScale(zone, x, y, z, wx, wy, wz)
	local raw = MapSpan(GetNormalizedWorldPosition, zone, x, y, z)
	local scaled = MapSpan(GetRawNormalizedWorldPosition, zone, wx, wy, wz)
	if raw and scaled then
		local ratio = scaled / raw
		if ratio >= 0.2 and ratio <= 5 then return abs(ratio-1) < 0.004 and 1 or ratio end
	end
end

local function MeasureRatio(l, x, y, z, now)
	if l.mapRatio then return end
	if type(GetUnitWorldPosition) ~= "function" then
		return
	end
	local zone, wx, wy, wz = GetUnitWorldPosition("player")
	if zone ~= l.zone or not (A.IsNumber(wx) and A.IsNumber(wy) and A.IsNumber(wz)) then
		return
	end
	if now >= (l.mapRatioAt or 0) and type(GetRawNormalizedWorldPosition) == "function" and type(GetNormalizedWorldPosition) == "function" then
		l.mapRatioAt = now + 3000
		local ok, ratio = pcall(ZoneScale, zone, x, y, z, wx, wy, wz)
		if ok and ratio then
			l.mapRatio, l.ratio = ratio, ratio
			return
		end
	end
	local f = l.ratioFrom
	if not f or f.zone ~= zone then
		l.ratioFrom = { zone = zone, x = x, z = z, wx = wx, wz = wz }
		return
	end
	local moved, world = sqrt((x - f.x) ^ 2 + (z - f.z) ^ 2), sqrt((wx - f.wx) ^ 2 + (wz - f.wz) ^ 2)
	if moved > 2000 or world > 2000 then
		if moved > 500 and world > 500 and moved < 10000 and world < 10000 then
			local ratio = moved / world
			l.ratio = abs(ratio - 1) < 0.004 and 1 or ratio > 0.2 and ratio < 5 and ratio or nil
		end
		f.x, f.z, f.wx, f.wz = x, z, wx, wz
	end
end

function A:LiveTick(now)
	local l = self.live
	local compass = ZO_CompassContainer
	if not l.on or not A.OnHud() or compass:IsHidden() then
		l.heading, l.sweepAt = nil, nil
		return
	end
	l.ticks = l.ticks + 1
	local zone, x, y, z = A.PlayerWorld()
	local heading = GetPlayerCameraHeading()
	if not zone or type(heading) ~= "number" or heading ~= heading then
		l.heading, l.sweepAt = nil, nil
		return
	end
	if zone ~= l.zone then
		l.zone, l.places = zone, {}
		l.offset, l.offsetAt, l.angularConsensus, l.sweepAt, l.edges = nil, nil, nil, nil, nil
		l.unitN, l.unitSum, l.unitSum2, l.unitPlaces = 0, 0, 0, {}
		l.ratio, l.ratioFrom, l.mapRatio, l.mapRatioAt, l.compassOverride = nil, nil, nil, nil, nil
		l.childrenOk, l.retryChildrenAt = nil, nil
		self:TrackReset()
		self:LiveChanged()
	end
	if l.heading and l.pollHeading == heading and l.px == x and l.py == y and l.pz == z and l.readAt and now - l.readAt < 200 then
		return
	end
	local elapsed = now - (l.readAt or now)
	l.pollHeading = heading
	local camX, camY, camZ, cameraLook = A.CameraWorld(x, y, z, true)
	if cameraLook then heading = cameraLook - pi end
	l.px, l.py, l.pz, l.readAt = x, y, z, now
	NoteGround(zone, x, y, z)
	local last = l.heading
	l.heading = heading
	if not last then
		return
	end
	local turn = (heading - last + pi) % (2 * pi) - pi
	local turned = abs(turn)
	l.turnRate = elapsed > 0 and turn*1000/elapsed or 0
	if turned > MAX_TURN then
		return
	end
	local look = heading + pi -- measured on a PS5 (PB's PlayerMarkerExtension)
	look = look - l.turnRate*(l.lag or 0)
	local bias = l.offset or 0
	look = look + bias
	local canSweep = l.sweepAt == now-elapsed and elapsed > 0 and elapsed <= 250
		and x == l.sweepX and y == l.sweepY and z == l.sweepZ
	MeasureRatio(l, x, y, z, now)
	local unit = EffectiveUnit(l, self.sv.units[zone])

	-- The centre API can work on a client where the compass's child controls
	-- cannot be inspected. Keep collecting its names and distances in that case.
	local n = 0
	if now >= (l.retryChildrenAt or 0) then
		local ok, count = pcall(ReadChildren, l)
		if ok then
			n = count
			l.childrenOk = l.childrenOk or count > 0
		else
			l.shown, l.retryChildrenAt, l.childrenOk = 0, now + 5000, nil
		end
	end
	local k = Angles(l)

	-- the middle
	local mine = 0
	for i = 1, compass:GetNumCenterOveredPins() do
		if compass:GetCenterOveredPinType(i) == MAP_PIN_TYPE_HARVEST_NODE then
			local cm = compass:GetCenterOveredPinDistance(i)
			if type(cm) == "number" and cm > 0 then
				mine = mine + 1
				ranges[mine], names[mine] = cm, compass:GetCenterOveredPinDescription(i)
			end
		end
	end
	-- with one pin in the middle, the child nearest to the middle is that pin: its place on the bar sharpens the angle, and its size
	-- is compared with the game's distance
	local middle
	for i = 1, n do
		if not middle or abs(rels[i]) < abs(rels[middle]) then
			middle = i
		end
	end
	local oneCm = ranges[1]
	if mine == 1 and middle and abs(rels[middle]) < 0.1 then
		if oneCm > 500 then
			local off = abs(ByScale(scales[middle]) - oneCm)
			if camX then -- the size may follow the distance from the camera
				local a = look - asin(max(-1, min(1, rels[middle] * K_FIRST)))
				local dx, dz = x + sin(a) * oneCm * unit - camX, z + cos(a) * oneCm * unit - camZ
				off = min(off, abs(ByScale(scales[middle]) - sqrt(dx * dx + dz * dz + (y - camY) ^ 2) / unit))
			end
			if off <= max(SIZE_TOLERANCE_CM, SIZE_TOLERANCE * oneCm) + StepCm(l) * 0.5 then
				l.sizeGood = min(l.sizeGood + 1, 20)
				if l.sizeGood >= SIZE_GOOD and not l.sizeB and self.sv.sizesOk ~= SizeKey(l) then
					self.sv.sizesOk = SizeKey(l)
				end
			else
				l.sizeBad = min(l.sizeBad + 1, 20)
				LearnSizes(l, scales[middle], oneCm)
				l.sizeGood = max(0, l.sizeGood - 1)
				if l.sizeBad >= 10 and l.sizeGood == 0 then
					self.sv.sizesOk = nil
				end
			end
		end
	end
	if Suits(self, now, n > 0 or mine > 0, middle and abs(rels[middle]) < 0.01, mine > 0) then
		return
	end
	-- the pins can be read and their sizes are the distances: each is followed for itself
	local track = self.track
	-- (from the start; only when the middle's distances say that the sizes are something else is it given up)
	track.proved = l.sizeGood >= SIZE_GOOD or self.sv.sizesOk == SizeKey(l)
	local was = track.on
	-- A centre name without any readable texture still carries a distance.
	-- Keep using it until a texture is actually observed again.
	if n == 0 and mine > 0 then l.childrenOk = nil end
	track.on = l.childrenOk and (track.proved or l.sizeBad < SIZE_WRONG) or false
	if was and not track.on then
		for i = #l.places, 1, -1 do
			local q = l.places[i]
			if not l.childrenOk and q.show and q.obs then
				-- Retain its last plotted position. The centre-only solver collects
				-- its own player ranges, independent of the old camera readings.
				self:TrackDropped(q)
				q.dead, q.obs, q.no, q.stale, q.rays, q.raySigma = nil, nil, 0, nil, nil, nil
				q.solved, q.bx, q.bz = q.rangeFix ~= nil, q.x, q.z
				q.weight = 1 / max(2, q.best/100)^2
			else
				Drop(self, i)
			end
		end
		self:TrackReset()
		self:LiveChanged()
	end
	track.why = not l.childrenOk and "no pin has been read" or "the sizes are not the distances"
	track.unit = unit
	if track.on then
		for i = 1, n do
			sizes[i] = ByScale(scales[i]) * unit
		end
		track.step = StepCm(l) * unit
		return self:TrackTick(now, zone, x, y, z, heading, l.turnRate, n, children, rels, levels, sizes, camX, camY, camZ)
	end
	if not A.TrackFromCamera() then camX = nil end
	for i = 1, mine do
		local name, cm = names[i], ranges[i]
		local child
		if mine == 1 and middle and abs(rels[middle]) < 0.1 then
			child = middle
		end
		local bearing = look
		if child then
			bearing = look - rels[child] * k
		end
		l.centred = l.centred + 1
		l.farthest = max(l.farthest, cm)
		name = type(name) == "string" and name ~= "" and name or nil
		local far = cm * unit
		local tx, tz = x + sin(bearing) * far, z + cos(bearing) * far
		if camX then -- the middle of the screen is the camera's, which stands beside the player
			local ux, uz = sin(bearing), cos(bearing)
			local wx, wz = camX - x, camZ - z
			local wu = wx * ux + wz * uz
			local along = sqrt(max(0, wu * wu - (wx * wx + wz * wz - far * far))) - wu
			tx, tz = camX + ux * along, camZ + uz * along
		end
		local q = Sight(self, name, far, x, z, tx, y, tz, now, false, child and rels[child], k)
		if q then q.centerHadTexture = child ~= nil end
		if q and name and not child and canSweep and n == 0 then
			UpdateSweep(q, true, look, l.sweepLook, l.sweepAt, x, z, now)
		elseif q then
			q.sweep = nil
		end
		if child then MeasureTurn(l, q, rels[child], heading, x, z, now) end
		if q and q.name and mine == 1 then
			LearnUnit(self, q, cm, bearing, x, z, now)
		end
	end

	if l.ticks % MERGE_EVERY == 0 then
		Consolidate(self, now)
	end

	-- what should be in the middle and is not there: harvested by someone, or never was
	local inner = 0.25 * Window(l)
	for i = #l.places, 1, -1 do
		local q = l.places[i]
		if q.sweep and q.seenAt ~= now then
			if canSweep and n == 0 then
				UpdateSweep(q, false, look, l.sweepLook, l.sweepAt, x, z, now)
			else
				q.sweep = nil
			end
		end
		if l.sweepAt == now-elapsed and elapsed > 0 and elapsed <= 250 then
			CrossWindowEdge(l, q, now, x, z, heading, last, elapsed)
		end
		local idle = now - q.at
		if idle > FORGET_MS or (not q.solved and (idle > STALE_MS and not q.windowConfirmed or (not q.name and idle > BLIP_MS and q.n < BLIP_SEEN))) then
			Drop(self, i)
		elseif q.seenAt ~= now and turned < GONE_TURN then
			local dx, dz = q.x - x, q.z - z
			local d = sqrt(dx * dx + dz * dz)
			if d > GONE_MIN_CM and d < min(GONE_MAX_CM, q.best * 1.3 + 1000) and abs(AngleOf(look, dx, dz)) < inner then
				q.missed = q.missed + 1
				if q.missed >= GONE_AFTER then
					Drop(self, i)
				end
			end
		end
	end
	l.sweepAt, l.sweepLook, l.sweepX, l.sweepY, l.sweepZ = now, look, x, y, z
end

-- Something was harvested by a player who stood at (px, pz), aiming near (x, z): which place was it? Returns the place's own
-- position (and solved height when known) when worked out from distances. Called before it is recorded.
function A:LiveHarvest(kind, x, y, z, now, px, pz)
	local l = self.live
	if not l.on or l.zone ~= self.zone.id then
		return nil
	end
	px, pz = px or x, pz or z
	local best, bestD
	local count = 0
	for i = 1, #l.places do
		local q = l.places[i]
		local dx, dz = q.x - x, q.z - z
		local d = sqrt(dx * dx + dz * dz)
		if d <= LEARN_CM and abs(q.y - y) <= self.FLOOR_CM and (q.kind == kind or q.kind == UNKNOWN) then
			count = count + 1
			if not best or d < bestD then
				best, bestD = i, d
			end
		end
	end
	if #l.checks >= MAX_CHECKS then
		table.remove(l.checks, 1)
	end
	if not best then
		l.checks[#l.checks + 1] = { kind = kind }
		return nil
	end
	local q = l.places[best]
	l.checks[#l.checks + 1] = { kind = kind, name = q.name, off = bestD, cm = q.best, solved = q.solved }
	if bestD > ARM_CM or (q.x - px) ^ 2 + (q.z - pz) ^ 2 > (ARM_CM + 150) ^ 2 or (count > 1 and q.kind == UNKNOWN) then
		return nil -- leave an unrelated pin and its name alone
	end
	if q.name then
		LearnName(self, q.name, kind)
	end
	local qx, qy, qz, solved = q.x, q.fixY, q.z, q.solved
	Drop(self, best)
	if q.obs then
		if (q.sigma or 999) > 200 then
			return nil
		end
		-- for good only when it is certain what the compass measures from
		return qx, qz, q.rangeFix ~= nil and A.sv.compassModel ~= nil and A.track.proved or false, qy
	end
	if solved then
		return qx, qz, true, qy
	end
	-- A centred reading from within reach is closer than the player's standing spot,
	-- but keep it refineable (not permanently locked as `fixed`).
	if q.centerAt and now - q.centerAt <= 3000 and q.centerDistance <= ARM_CM
		and (q.centerX - px) ^ 2 + (q.centerZ - pz) ^ 2 <= ARM_CM ^ 2 then
		return q.centerX, q.centerZ, false
	end
	return nil
end

-- ---------------------------------------------------------------------------------------
-- /pbhm live
-- ---------------------------------------------------------------------------------------

function A:LiveReport()
	local l = self.live
	self:Say("live %s: %s; places %d, joined %d, recorded %d, put right %d, gone %d, errors %d %s", self.version, tostring(l.why), #l.places, l.merged, l.recorded, l.adopted, l.dropped, l.errors, l.lastError or "")
	self:Say("middle %d times, farthest %.0f m; asked for %d m; pins on the bar %d (most %d)", l.centred, l.farthest / 100, l.range or 0, l.shown, l.shownMax)
	self:TrackReport()
	local cm = StepCm(l)
	self:Say("size = distance: %d good, %d bad; pins %s%s; step of the sizes %s (%d changes)", l.sizeGood, l.sizeBad, l.plain and "plain" or "fine",
		l.styleWhy and " (" .. l.styleWhy .. ")" or "", cm > 0 and string.format("%.5f = %.0f cm", l.step, cm) or l.step and "none" or "not known yet", l.stepN)
	local solved = 0
	for i = 1, #l.places do
		solved = solved + (l.places[i].solved and 1 or 0)
	end
	local held = { seen = 0, error = 0 }
	local drawn = 0
	for i = 1, #l.places do
		local q = l.places[i]
		local why = A.LiveHeld(q)
		if why then
			held[why] = held[why] + 1
		else
			drawn = drawn + 1
		end
	end
	self:Say("estimates drawn %d; held back: seen too few times %d, likely off by 4 m or more %d", drawn, held.seen, held.error)
	self:Say("placed by distances %d of %d; middle +-%.1f degrees (%d samples); world/compass ratio %.3f (read %.3f)", solved, #l.places, math.deg(Window(l)), l.windowN, EffectiveUnit(l, self.sv.units[l.zone]), l.ratio or 0)
	local names, seen = {}, {}
	for i = 1, #l.places do
		local q = l.places[i]
		if q.name and not seen[q.name] and #names < 10 then
			seen[q.name] = true
			names[#names + 1] = q.name .. "=" .. S["type" .. q.kind]
		end
	end
	self:Say("names: %s", #names > 0 and table.concat(names, ", ") or "-")
	for i = 1, #l.checks do
		local c = l.checks[i]
		if c.off then
			self:Say("harvest %s: \"%s\" off by %.1f m (seen from %.0f m, %s)", S["type" .. c.kind], tostring(c.name or "?"), c.off / 100, c.cm / 100,
				c.solved and "by distances" or "by bearing")
		else
			self:Say("harvest %s: no estimate within %d m", S["type" .. c.kind], LEARN_CM / 100)
		end
	end
end

function A:LiveCommand(word)
	if word == "retry" then
		self.sv.probeBad, self.sv.pinPlain, self.sv.fineSeen, self.sv.middleAnyway = nil, nil, nil, nil
		self:LiveApply()
		self:LiveReport()
	elseif word == "on" or word == "off" then
		self:Set("live", word == "on")
		self:LiveReport()
	else
		self:LiveReport()
	end
end

-- for Track.lua
A.LIVE_MAX_PLACES, A.LiveGround, A.LiveDrop = MAX_PLACES, Ground, Drop
function A:LiveKeep(q)
	Adopt(self, q)
	Follow(self, q)
	ClearGuesses(self, q)
	Record(self, q)
end
-- Is a place drawn where nothing was found by the player? 0.4.0 waited for three fits within a metre and an expected error of
-- 3 m, and a PS5 drew almost nothing (2026-12-03); the player asked for more places at some loss of accuracy. So a place is
-- drawn as soon as it is shown at all (0.3.0's rule): seen three times in the middle, twice along the bar with an expected error
-- under 4 m, or worked out from the distances. Near.lua draws it at a position that moves only when the place has moved 30 cm.
function A.LiveSettled(q)
	return q.show == true or q.solved == true
end
-- Why a place is not drawn yet, for /pbhm live: nil when it is
function A.LiveHeld(q)
	if A.LiveSettled(q) then
		return nil
	end
	return q.obs and (q.n or 0) >= 2 and "error" or "seen"
end

-- It was written down as another kind than it is.
function A:LiveUnwrite(q)
	if q.recX and q.recOwn and q.recKind ~= q.kind and self.zone.id == self.live.zone then
		local i = self:NodeAt(q.recKind, q.recX, q.recY, q.recZ)
		if i and not self.zone.fixed[i] and not self.zone.got[i] then
			self:RemoveNode(i)
		end
		q.recX, q.recOwn, q.recorded = nil, nil, nil
	end
end
A.LiveSolve, A.LiveConsolidate = Solve, Consolidate -- for the tests
A.loaded.Live = true
