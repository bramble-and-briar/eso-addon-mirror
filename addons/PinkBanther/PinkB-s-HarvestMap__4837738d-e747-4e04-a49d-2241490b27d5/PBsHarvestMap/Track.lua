-- Where the resources on the compass are, when the compass's pins can be read.
--
-- A pin is a control, and it stays one resource's for as long as it is on the bar. So nothing has to be guessed about which
-- reading belongs to which resource: the control says so. Each reading gives a bearing (from the pin's place on the bar) and a
-- distance (from its size). What the game measures these FROM is what makes or breaks the place:
--
--   * the bar is not even: a pin stands at BAR * sin(angle) (the bar's half is 1). Readings that HarvestMap's author took on a PC
--     (its NodeDetection library) fit this to a tenth of a percent; a bar that is even in the angle is 8 degrees wrong at its end;
--   * the angle is seen from the CAMERA, which stands metres behind the player, and the size too is told to follow the distance
--     from the camera. That is NodeDetection's way. The middle's distance is documented as the player's. Which of them
--     it is on a console is not taken on trust: every way is tried on the readings, and the one that fits them is used (Compete).
--
-- A place is worked out from all readings of its pin at once: the point (and height) that agrees best with the bearings and
-- the distances from wherever the player has been (Fit). The bar's scale, a fixed error of the heading and a lag of it are
-- learned from places that are known well (Calibrate).
local A = PBS_HARVESTMAP

local BAR = 1.2
local EDGE = 0.985 -- a pin at the very end of the bar may be held there
local STRIDE, MAX_OBS = 12, 16 -- player x y z, camera x y z, look, place on the bar, range, turn rate, and the bearing as a vector
local SPOT_CM, SPOT_PART = 150, 0.02 -- two readings are of two spots when they lie this far apart (or this part of the distance)
local CROSS_CM, CROSS_PART, CROSS_TURN = 10, 0.005, 0.03 -- how far off a bearing may be: cm, per cm of distance, per rad/s of turn
local RANGE_CM, RANGE_PART = 20, 0.004
local ROUND = 0.3 -- how far a rounded size is off, as a part of the step it is rounded to
local HUBER = 2
local HEIGHT_CM, HEIGHT_PART = 200, 0.2 -- how far the height may be from the ground's: more, the farther off the place was passed
local HEIGHT_KNOWN = 120
local SURE_CM, SURE_OBS, BASE_CM, BASE_PART = 60, 4, 400, 0.12 -- a place is precise from here on
local STEADY_CM = 100 -- two fits in a row this near agree (A.LiveSettled)
local GATE, RELINK, LOST = 3, 2.2, 3
local JUMP_CM, JUMP_PART, JUMP_MS = 200, 0.03, 350 -- a pin does not move in the world: farther than this between two ticks is another one
local SPOILT, STRIKES = 2.2, 3
local ARM_CM = 500 -- a pin this near may be going because the player takes it: the harvest wants to know where it was
local REFITS = 4 -- a tick
local GONE_AFTER, GONE_BAR = 5, 0.85
local STALE_MS, FORGET_MS, MERGE_MS = 60000, 600000, 400
local COMPETE_MS, CALIBRATE_MS = 500, 3000
local RIVAL_PLACES, RIVAL_SURE, RIVAL_PART, RIVAL_EARLY = 4, 8, 0.7, 0.35 -- a rival model is believed on this many places, when it leaves this part over
local NAME_MS = 300

local floor, sqrt, sin, cos, abs, max, min, pi = math.floor, math.sqrt, math.sin, math.cos, math.abs, math.max, math.min, math.pi
local asin = math.asin
local atan2 = math.atan2 or function(y, x)
	return math.atan(y, x)
end

-- what the bearing is measured from (camera or player), and the size (the camera, the player, the player without the height)
local CAMERA, PLAYER, FLAT = 1, 2, 3
local MODELS = {
	{ true, CAMERA }, { true, PLAYER }, { true, FLAT }, { false, PLAYER }, { false, CAMERA }, { false, FLAT },
}
A.TRACK_MODELS = { "camera/camera", "camera/player", "camera/flat", "player/player", "player/camera", "player/flat" }

local t = { on = false, model = 1, bar = BAR, bias = 0, lag = 0, step = 0, version = 1, byControl = {}, scores = {}, scored = 0, changed = 0, competeAt = 0, calibrateAt = 0, mergeAt = 0, fits = 0, links = 0 }
A.track = t

-- ---------------------------------------------------------------------------------------
-- The camera
-- ---------------------------------------------------------------------------------------

local eye, retryCameraAt
local function ReadCamera(withHeading)
	if not eye then
		eye = WINDOW_MANAGER:CreateControl("PBsHarvestMapEye", GuiRoot, CT_CONTROL)
		eye:Create3DRenderSpace()
	end
	Set3DRenderSpaceToCurrentCamera("PBsHarvestMapEye")
	local ox, oy, oz = eye:Get3DRenderSpaceOrigin()
	local cx, cy, cz = GuiRender3DPositionToWorldPosition(ox, oy, oz)
	local look
	if withHeading and A.IsNumber(cx) and A.IsNumber(cz) and eye.Get3DRenderSpaceForward then
		local fx, fy, fz = eye:Get3DRenderSpaceForward()
		if A.IsNumber(fx) and A.IsNumber(fy) and A.IsNumber(fz) then
			-- A long virtual ray keeps integer world-coordinate rounding below
			-- a tenth of a degree. Use its horizontal projection in world space.
			local wx, _, wz = GuiRender3DPositionToWorldPosition(ox+20*fx, oy+20*fy, oz+20*fz)
			if A.IsNumber(wx) and A.IsNumber(wz) and (wx-cx)^2 + (wz-cz)^2 > 200^2 then
				look = atan2(wx-cx, wz-cz)
			end
		end
	end
	return cx, cy, cz, look
end

-- Where the camera is (raw world centimetres); nil when the client does not tell, or tells nonsense.
function A.CameraWorld(x, y, z, withHeading)
	if (retryCameraAt and GetGameTimeMilliseconds() < retryCameraAt) or not (Set3DRenderSpaceToCurrentCamera and GuiRender3DPositionToWorldPosition) then
		return nil
	end
	local ok, cx, cy, cz, look = pcall(ReadCamera, withHeading)
	if not ok then
		retryCameraAt = GetGameTimeMilliseconds() + 2000
		return nil
	end
	if not (A.IsNumber(cx) and A.IsNumber(cy) and A.IsNumber(cz)) or (cx - x) ^ 2 + (cy - y) ^ 2 + (cz - z) ^ 2 > 3000 ^ 2 then
		return nil
	end
	retryCameraAt = nil
	return cx, cy, cz, look
end

function A:TrackReset()
	t.byControl, t.scores, t.scored, t.begun = {}, {}, 0, nil
end

-- What was learned about the compass holds at the next login.
function A:TrackLoad()
	local model = self.sv.compassModel
	t.model = MODELS[model] and model or 1
	local bar = self.sv.compassBar
	t.bar, t.bias, t.lag = A.IsNumber(bar) and bar > 0.85 and bar < 1.65 and bar or BAR, 0, 0
	t.version = t.version + 1
	self:TrackReset()
end

-- ---------------------------------------------------------------------------------------
-- One place from its readings
-- ---------------------------------------------------------------------------------------

local function Vectors(q)
	if q.rayVersion == t.version then
		return
	end
	q.rayVersion = t.version
	local o = q.obs
	for i = 1, #o, STRIDE do
		local b = o[i + 6] + t.bias - t.lag * o[i + 9] - asin(max(-1, min(1, o[i + 7] / t.bar)))
		o[i + 10], o[i + 11] = sin(b), cos(b)
	end
end

-- From where the size and the bearing of reading i are measured, under a model.
local function From(o, i, model)
	local m = MODELS[model]
	local bx, bz, rx, ry, rz
	if m[1] then
		bx, bz = o[i + 3], o[i + 5]
	else
		bx, bz = o[i], o[i + 2]
	end
	if m[2] == CAMERA then
		rx, ry, rz = o[i + 3], o[i + 4], o[i + 5]
	else
		rx, ry, rz = o[i], o[i + 1], o[i + 2]
	end
	return bx, bz, rx, ry, rz
end

-- The least squares step from (x, y, z). Returns the place, the cost per reading, and the matrix of the last step.
local function Descend(q, model, x, y, z, ground, sh, passes)
	local o = q.obs
	local flat = MODELS[model][2] == FLAT
	local xx, xz, zz, xy, zy, yy, cost, chi
	local py = 1 / (sh * sh)
	local axx, axz, azz -- the bearings' share
	for pass = 1, passes do
		xx, xz, zz, xy, zy, yy = 1e-9, 0, 1e-9, 0, 0, py
		axx, axz, azz = 1e-9, 0, 1e-9
		local gx, gz, gy = 0, 0, py * (ground - y)
		cost, chi = 0, 0
		for i = 1, #o, STRIDE do
			local bx, bz, rx, ry, rz = From(o, i, model)
			local ux, uz, range, turn = o[i + 10], o[i + 11], o[i + 8], o[i + 9]
			-- across the bearing
			local dx, dz = x - bx, z - bz
			local off = dx * uz - dz * ux
			local along = dx * ux + dz * uz
			if along < 0 then
				off = (off < 0 and -1 or 1) * sqrt(dx * dx + dz * dz)
			end
			local s = CROSS_CM + (CROSS_PART + CROSS_TURN * abs(turn)) * range
			local e = abs(off) / s
			local w = 1 / (s * s)
			if e > HUBER then
				w = w * HUBER / e
				cost = cost + HUBER * (2 * e - HUBER)
			else
				cost = cost + e * e
			end
			chi = chi + w * off * off
			axx, axz, azz = axx + w * uz * uz, axz - w * uz * ux, azz + w * ux * ux
			gx, gz = gx - w * off * uz, gz + w * off * ux
			-- along it
			dx, dz = x - rx, z - rz
			local dy = flat and 0 or y - ry
			local d = sqrt(dx * dx + dy * dy + dz * dz)
			if d > 1 then
				local r = range - d
				s = RANGE_CM + RANGE_PART * range + ROUND * t.step
				e = abs(r) / s
				w = 1 / (s * s)
				if e > HUBER then
					w = w * HUBER / e
					cost = cost + HUBER * (2 * e - HUBER)
				else
					cost = cost + e * e
				end
				chi = chi + w * r * r
				dx, dy, dz = dx / d, dy / d, dz / d
				xx, xz, zz = xx + w * dx * dx, xz + w * dx * dz, zz + w * dz * dz
				xy, zy, yy = xy + w * dx * dy, zy + w * dz * dy, yy + w * dy * dy
				gx, gz, gy = gx + w * r * dx, gz + w * r * dz, gy + w * r * dy
			end
		end
		xx, xz, zz = xx + axx, xz + axz, zz + azz
		cost = cost + py * (y - ground) ^ 2
		if pass == passes then
			break
		end
		local fx, fz = xy / yy, zy / yy
		local hxx, hxz, hzz = xx - fx * xy, xz - fx * zy, zz - fz * zy
		local det = hxx * hzz - hxz * hxz
		if not (det > 0) then
			return nil
		end
		local ax, az = gx - fx * gy, gz - fz * gy
		local sx, sz = (hzz * ax - hxz * az) / det, (hxx * az - hxz * ax) / det
		local sy = (gy - xy * sx - zy * sz) / yy
		local step = sqrt(sx * sx + sy * sy + sz * sz)
		if step > 1500 then
			sx, sy, sz = sx * 1500 / step, sy * 1500 / step, sz * 1500 / step
		end
		x, y, z = x + sx, y + sy, z + sz
		if step < 1 then
			passes = pass + 1
		end
	end
	return x, y, z, cost, chi, xx, xz, zz, xy, zy, yy, axx, axz, azz
end

-- Where one reading alone puts the pin, at the height `y`.
local function Point(o, i, model, y)
	local bx, bz, rx, ry, rz = From(o, i, model)
	local ux, uz, range = o[i + 10], o[i + 11], o[i + 8]
	local h2 = range * range
	if MODELS[model][2] ~= FLAT then
		h2 = max(h2 * 0.04, h2 - (y - ry) ^ 2)
	end
	local wx, wz = bx - rx, bz - rz
	local wu = wx * ux + wz * uz
	local along = sqrt(max(0, wu * wu - (wx * wx + wz * wz - h2))) - wu
	return bx + ux * along, bz + uz * along
end

-- Works a place out. The bowl has a twin: on level ground above and below look alike, so both are tried when one fits badly.
local function Solve(q, model, ground)
	local n = #q.obs / STRIDE
	local sh = HEIGHT_CM + HEIGHT_PART * q.best
	local x, y, z, cost, chi, xx, xz, zz, xy, zy, yy, axx, axz, azz = Descend(q, model, q.x, q.fixY or ground, q.z, ground, sh, 8)
	if n >= 4 and (not x or cost > 0.8 * n) then
		for side = -1, 1, 2 do
			local x2, y2, z2, cost2, chi2, a, b, c, d, e, f, g, h, i = Descend(q, model, q.x, ground + side * sh, q.z, ground, sh, 10)
			if x2 and (not x or cost2 < cost - 1) then
				x, y, z, cost, chi, xx, xz, zz, xy, zy, yy, axx, axz, azz = x2, y2, z2, cost2, chi2, a, b, c, d, e, f, g, h, i
			end
		end
	end
	return x, y, z, cost, chi, xx, xz, zz, xy, zy, yy, axx, axz, azz, sh
end

-- A ground-height prior can pull a pin sideways on a slope. Independent
-- compass directions constrain X/Z without making any assumption about Y.
local function IntersectBearings(q, oldX, oldZ)
	local o, model = q.obs, t.model
	local ox, oz = From(o, 1, model)
	local xx, xz, zz, gx, gz, energy = 0, 0, 0, 0, 0, 0
	for i = 1, #o, STRIDE do
		local px, pz = From(o, i, model)
		local nx, nz = o[i+11], -o[i+10]
		local b = (px-ox)*nx + (pz-oz)*nz
		local w = 1 / (2 + o[i+8]*(0.001 + 0.003*abs(o[i+9])))^2
		xx, xz, zz = xx + w*nx*nx, xz + w*nx*nz, zz + w*nz*nz
		gx, gz, energy = gx + w*nx*b, gz + w*nz*b, energy + w*b*b
	end
	local det, trace = xx*zz-xz*xz, xx+zz
	if det < 0.0025*trace^2 then return end
	local dx, dz = (zz*gx-xz*gz)/det, (xx*gz-xz*gx)/det
	local rms = sqrt(max(0, energy-dx*gx-dz*gz) / (#o/STRIDE-2))
	local sigma = max(1, rms)*sqrt(trace/det)
	if rms > 1.5 or sigma > 40 then return end
	local x, z = ox+dx, oz+dz
	if (x-oldX)^2 + (z-oldZ)^2 > (200 + 0.15*q.best)^2 then return end
	-- A control may have been recycled. All rays must point forwards and
	-- the candidate must be reachable within their measured slant ranges.
	for i = 1, #o, STRIDE do
		local bx, bz, rx, _, rz = From(o, i, model)
		local range = o[i+8]
		if (x-bx)*o[i+10] + (z-bz)*o[i+11] <= 0 or
			(x-rx)^2 + (z-rz)^2 > (range + 55 + 0.01*range + t.step)^2 then return end
	end
	return x, z, sigma
end

local function Fit(self, q, py)
	local o = q.obs
	local n = #o / STRIDE
	Vectors(q)
	local ground = self.LiveGround(q.x, py, q.z, t.px, t.pz, q)
	if n == 1 then
		q.x, q.z = Point(o, 1, t.model, ground)
		ground = self.LiveGround(q.x, py, q.z, t.px, t.pz, q)
	end
	t.fits = t.fits + 1
	local x, y, z, cost, chi, xx, xz, zz, xy, zy, yy, axx, axz, azz, sh = Solve(q, t.model, ground)
	if not x then
		return
	end
	local fx, fz = xy / yy, zy / yy
	local hxx, hxz, hzz = xx - fx * xy, xz - fx * zy, zz - fz * zy
	local half, det = (hxx + hzz) / 2, hxx * hzz - hxz * hxz
	local least = half - sqrt(max(0, half * half - det))
	if not (least > 0) then
		return
	end
	local misfit = max(1, sqrt(chi / max(1, 2 * n - 3)))
	q.x, q.z, q.no, q.misfit = x, z, n, misfit
	-- the height: what the readings say of it without the ground
	local own, known = yy - 1 / (sh * sh), false
	if n >= SURE_OBS and own > 0 then
		local variance = 1 / own + (det > 0 and (fx * fx * hzz - 2 * fx * fz * hxz + fz * fz * hxx) / det or 0)
		known = misfit * sqrt(max(0, variance)) < HEIGHT_KNOWN
	end
	local sigma = misfit / sqrt(least)
	if not known and MODELS[t.model][2] ~= FLAT then
		-- a height that nobody knows makes the distances too long; the bearings alone do not care
		local slant = sh * sh / (2 * max(q.best, sh))
		sigma = sqrt(sigma * sigma + slant * slant)
		local ahalf = (axx + azz) / 2
		local aleast = ahalf - sqrt(max(0, ahalf * ahalf - (axx * azz - axz * axz)))
		if aleast > 0 then
			sigma = min(sigma, misfit / sqrt(aleast))
		end
	end
	if n >= 3 and t.camera and self.sv.compassModel == t.model then
		local bx, bz, errorCm = IntersectBearings(q, x, z)
		if bx and errorCm < sigma then
			q.x, q.z, sigma = bx, bz, errorCm
		end
	end
	q.sigma = max(5, sigma)
	-- HarvestMap takes a place only once three estimates in a row agree; so does A.LiveSettled
	if q.fitX and (q.x - q.fitX) ^ 2 + (q.z - q.fitZ) ^ 2 <= STEADY_CM * STEADY_CM then
		q.steady = (q.steady or 0) + 1
	else
		q.steady = 0
	end
	q.fitX, q.fitZ = q.x, q.z
	-- how far apart the readings were taken
	local base, nearest = 0, 1e9
	local origin = MODELS[t.model][1] and 4 or 1
	for i = 1, #o, STRIDE do
		nearest = min(nearest, o[i + 8])
		base = max(base, (o[i+origin-1] - o[origin])^2 + (o[i+origin+1] - o[origin+2])^2)
	end
	base = sqrt(base)
	local wide = base >= max(BASE_CM, BASE_PART * nearest)
	q.wide = wide
	q.solved = q.sigma < 150 and n >= 2
	q.rangeFix = wide and n >= SURE_OBS and q.sigma < SURE_CM and misfit < 2.5 and q.sigma or nil
	q.fixY = known and q.sigma < 150 and y or nil
	q.y = n >= SURE_OBS and abs(y - ground) < 3 * sh and y or ground -- the ground's where the readings say nothing of it
	q.err = max(30, min(400, 2 * q.sigma))
	q.ground = ground
	q.fresh = true
	if misfit > SPOILT and n >= 4 and self.sv.compassModel then
		-- readings of two resources: start again from the next ones
		q.strikes = (q.strikes or 0) + 1
		if q.strikes >= STRIKES then
			q.strikes, q.obs, q.fixY, q.rangeFix, q.solved, q.sigma, q.no = 0, {}, nil, nil, false, 150, 0
			q.doubt = q.name ~= nil -- whose name is it?
			q.steady, q.fitX, q.firm = 0, nil, nil
		end
	else
		q.strikes = 0
	end
end

-- Something was learned: every place is worked out again, a few a tick.
local function Stale(places)
	for i = 1, #places do
		places[i].stale = places[i].obs ~= nil and #places[i].obs > 0
	end
end

-- Takes a reading down. Readings of one spot are one; when there is no room the one that tells least goes: the one whose
-- neighbour is nearest, compared with the distance.
local function AddReading(q, px, py, pz, cx, cy, cz, look, rel, range, turn)
	local o = q.obs
	local n = #o
	local spot2 = max(SPOT_CM, SPOT_PART * range) ^ 2
	local at
	for i = 1, n, STRIDE do
		if (o[i]-px)^2 + (o[i+1]-py)^2 + (o[i+2]-pz)^2 < spot2
			and (o[i+3]-cx)^2 + (o[i+4]-cy)^2 + (o[i+5]-cz)^2 < spot2 then
			if abs(turn) + 0.15 > abs(o[i + 9]) then
				return false
			end
			at = i
			break
		end
	end
	if not at and n >= MAX_OBS * STRIDE then
		local worst
		for i = 1, n, STRIDE do
			local nearest = max((o[i]-px)^2 + (o[i+1]-py)^2 + (o[i+2]-pz)^2,
				(o[i+3]-cx)^2 + (o[i+4]-cy)^2 + (o[i+5]-cz)^2)
			for j = 1, n, STRIDE do
				if j ~= i then
					nearest = min(nearest, max((o[i]-o[j])^2 + (o[i+1]-o[j+1])^2 + (o[i+2]-o[j+2])^2,
						(o[i+3]-o[j+3])^2 + (o[i+4]-o[j+4])^2 + (o[i+5]-o[j+5])^2))
				end
			end
			local worth = nearest / (o[i + 8] * o[i + 8])
			if not worst or worth < worst then
				worst, at = worth, i
			end
		end
	end
	at = at or n + 1
	o[at], o[at + 1], o[at + 2], o[at + 3], o[at + 4], o[at + 5] = px, py, pz, cx, cy, cz
	o[at + 6], o[at + 7], o[at + 8], o[at + 9] = look, rel, range, turn
	o[at + 10], o[at + 11] = 0, 0
	q.rayVersion = nil
	return true
end

-- ---------------------------------------------------------------------------------------
-- What the compass measures from
-- ---------------------------------------------------------------------------------------

-- Each model works out a place that has been seen from well apart; what is left over tells how well it explains the readings.
local function Compete(self, now)
	local places = self.live.places
	local best, most
	for i = 1, #places do
		local q = places[i]
		if q.obs and q.fresh and #q.obs >= 6 * STRIDE and q.sigma and (not most or (q.scoredAt or 0) < most) then
			best, most = q, q.scoredAt or 0
		end
	end
	if not best then
		return
	end
	local q = best
	q.scoredAt, q.fresh = now, nil
	local n = #q.obs / STRIDE
	local score = t.scores[q]
	if not score then
		score = {}
		t.scores[q] = score
	end
	Vectors(q)
	local ground = q.ground or q.y
	for model = 1, #MODELS do
		local x, _, _, cost = Solve(q, model, ground)
		score[model] = x and min(cost / n, 50) or 50
	end
	local totals, count = t.totals or {}, 0
	t.totals = totals
	for model = 1, #MODELS do
		totals[model] = 0
	end
	for place, s in pairs(t.scores) do
		if place.dead and count >= 30 then
			t.scores[place] = nil
		else
			count = count + 1
			for model = 1, #MODELS do
				totals[model] = totals[model] + s[model]
			end
		end
	end
	t.scored = count
	local winner = t.model
	for model = 1, #MODELS do
		if totals[model] < totals[winner] then
			winner = model
		end
	end
	if count >= RIVAL_PLACES and winner == t.model then
		self.sv.compassModel = winner -- it has proved right: places may be written down
	end
	if winner ~= t.model and count >= RIVAL_PLACES and totals[winner] < (count < RIVAL_SURE and RIVAL_EARLY or RIVAL_PART) * totals[t.model] - 0.3 then
		t.model, t.changed = winner, t.changed + 1
		self.sv.compassModel = winner
		Stale(places)
	end
end

-- Is it clear what the bearings are measured from? (Where the camera cannot be read the models are one and the same.)
local function Clear()
	if not t.totals or t.scored < 5 then
		return false
	end
	local own, other = nil, nil
	for model = 1, #MODELS do
		local total = t.totals[model]
		if MODELS[model][1] == MODELS[t.model][1] then
			own = min(own or total, total)
		else
			other = min(other or total, total)
		end
	end
	return own < 0.7 * other or (not t.camera and own <= other)
end

-- The bar's scale, a fixed error and a lag of the heading, from the places that are known well: the bearings' errors as a sum
-- of the three. Weak pulls towards 1.2, 0 and 0 keep what the readings do not tell where it is.
local function Calibrate(self)
	local a11, a12, a13, a22, a23, a33 = 0, 0, 0, 0, 0, 0
	local g1, g2, g3, count, wide = 0, 0, 0, 0, 0
	local places = self.live.places
	for p = 1, #places do
		local q = places[p]
		if q.obs and q.wide and q.sigma < 400 and #q.obs >= 6 * STRIDE then
			Vectors(q)
			local o = q.obs
			for i = 1, #o, STRIDE do
				local bx, bz = From(o, i, t.model)
				local dx, dz = q.x - bx, q.z - bz
				local d = sqrt(dx * dx + dz * dz)
				if d > 800 then
					local e = (atan2(dx, dz) - atan2(o[i + 10], o[i + 11]) + pi) % (2 * pi) - pi
					if abs(e) < 0.12 then
						local s = max(-0.98, min(0.98, o[i + 7] / t.bar))
						local tan = s / sqrt(1 - s * s)
						local turn = o[i + 9]
						local sigma = 0.004 + (10 + min(60, q.sigma)) / d
						local w = 1 / (sigma * sigma)
						-- bearing = look + bias - lag * turn - asin(rel / bar): one more bias, one less lag * turn, tan / bar more bar
						local b1, b2, b3 = 1, -turn, tan / t.bar
						a11, a12, a13 = a11 + w * b1 * b1, a12 + w * b1 * b2, a13 + w * b1 * b3
						a22, a23, a33 = a22 + w * b2 * b2, a23 + w * b2 * b3, a33 + w * b3 * b3
						g1, g2, g3 = g1 + w * b1 * e, g2 + w * b2 * e, g3 + w * b3 * e
						count = count + 1
					end
				end
			end
			wide = wide + 1
		end
	end
	if count < 30 or wide < 3 or not Clear() then
		return
	end
	local p1, p2, p3 = 1 / 0.04 ^ 2, 1 / 0.02 ^ 2, 1 / 0.012 ^ 2
	a11, a22, a33 = a11 + p1, a22 + p2, a33 + p3
	g1, g2, g3 = g1 - p1 * t.bias, g2 - p2 * t.lag, g3 - p3 * (t.bar - (self.sv.compassBar or BAR))
	local c11, c12, c13 = a22 * a33 - a23 * a23, a13 * a23 - a12 * a33, a12 * a23 - a13 * a22
	local det = a11 * c11 + a12 * c12 + a13 * c13
	if not (abs(det) > 1e-12) then
		return
	end
	local c22, c23, c33 = a11 * a33 - a13 * a13, a12 * a13 - a11 * a23, a11 * a22 - a12 * a12
	local s1 = (c11 * g1 + c12 * g2 + c13 * g3) / det
	local s2 = (c12 * g1 + c22 * g2 + c23 * g3) / det
	local s3 = (c13 * g1 + c23 * g2 + c33 * g3) / det
	if abs(s1) < 0.0008 and abs(s2) < 0.002 and abs(s3) < 0.004 then
		return
	end
	t.bias = max(-0.12, min(0.12, t.bias + 0.7 * s1))
	t.lag = max(-0.1, min(0.1, t.lag + 0.7 * s2))
	t.bar = max(0.9, min(1.6, t.bar + 0.7 * s3))
	t.version = t.version + 1
	Stale(places)
end

-- The bar's scale from turning: a pin that stays where it is wanders along the bar as the camera turns, and how far it wanders
-- tells the scale whatever its place is. Every scale of a row is tried on the same wanderings, once as seen from the camera (which
-- swings round the player as it turns) and once from the player. The known scale goes only when both say so.
local ROW_FIRST, ROW_STEP, ROW_N = 0.86, 0.02, 38
local rows = { {}, {} }
local wanderings = 0
local function Best(row)
	local best = 1
	for k = 2, ROW_N do
		if row[k] < row[best] then
			best = k
		end
	end
	return best
end

local function Wander(self, q, rel, range, x, z, cx, cz, look, turn)
	local at = q.wander
	if at and abs(turn) > 0.25 and abs(rel - at.rel) > 0.02 and abs(rel) < 0.85 and abs(at.rel) < 0.85 and range > 2500 then
		wanderings = wanderings + 1
		for side = 1, 2 do
			local row = rows[side]
			local fx, fz = side == 1 and at.cx - cx or at.x - x, side == 1 and at.cz - cz or at.z - z
			for k = 1, ROW_N do
				local bar = ROW_FIRST + ROW_STEP * k
				local e = 0.05
				if abs(rel) < bar and abs(at.rel) < bar then
					local b = at.look - asin(at.rel / bar)
					local now = atan2(fx + sin(b) * range, fz + cos(b) * range)
					e = min(0.05, abs((look - asin(rel / bar) - now + pi) % (2 * pi) - pi))
				end
				row[k] = (row[k] or 0) * 0.995 + e
			end
		end
		if wanderings % 20 == 0 and wanderings >= 60 then
			local mine = max(1, min(ROW_N, floor((t.bar - ROW_FIRST) / ROW_STEP + 0.5)))
			local one, two = Best(rows[1]), Best(rows[2])
			if rows[1][one] < 0.6 * rows[1][mine] and rows[2][two] < 0.6 * rows[2][mine] and abs(one - mine) > 1 and abs(two - mine) > 1 then
				local best = rows[1][one] < rows[2][two] and one or two
				t.bar, t.version = ROW_FIRST + ROW_STEP * best, t.version + 1
				self.sv.compassBar = t.bar
				t.scores, t.scored = {}, 0
				Stale(self.live.places)
			end
		end
	end
	at = at or {}
	q.wander = at
	at.rel, at.look, at.x, at.z, at.cx, at.cz = rel, look, x, z, cx, cz
end

-- ---------------------------------------------------------------------------------------
-- The tick
-- ---------------------------------------------------------------------------------------

local lastTurner
local scratch = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }

-- How badly the reading in `scratch` fits a place: 1 = as far off as may be expected.
local function Misfit(q)
	local o = scratch
	local bx, bz, rx, ry, rz = From(o, 1, t.model)
	local ux, uz, range, turn = o[11], o[12], o[9], o[10]
	local dx, dz = q.x - bx, q.z - bz
	if dx * ux + dz * uz < 0 then
		return 99
	end
	local own = min(q.sigma or 150, 250)
	local cross = abs(dx * uz - dz * ux) / (40 + own + (2 * CROSS_PART + 2 * CROSS_TURN * abs(turn)) * range)
	dx, dz = q.x - rx, q.z - rz
	local dy = MODELS[t.model][2] ~= FLAT and q.y - ry or 0
	local off = abs(sqrt(dx * dx + dy * dy + dz * dz) - range)
	-- an unknown height shows in the distance, the more the nearer the pin is
	local sh = HEIGHT_CM + HEIGHT_PART * q.best
	local slant = q.fixY and 0 or min(range * 0.5, sh * sh / (2 * range))
	return max(cross, off / (60 + own + slant + 2 * RANGE_PART * range + 0.5 * t.step))
end

local function NewPlace(self, now, px, pz, range, y)
	local places = self.live.places
	if #places >= self.LIVE_MAX_PLACES then
		return nil
	end
	local o = scratch
	local x, z = Point(o, 1, t.model, y)
	local q = { kind = self.UNKNOWN, x = x, y = y, z = z, bx = x, bz = z, drawnX = x, drawnY = y, drawnZ = z, best = range, weight = 1, n = 0,
		at = now, seenAt = now, show = false, err = 200, vx = px, vz = pz, missed = 0, solved = false, no = 0,
		ox = {}, oz = {}, od = {}, oy = {}, obs = {}, farthest = range, bad = 0 }
	places[#places + 1] = q
	self:LiveChanged()
	return q
end

local function Unlink(q)
	if q.control and t.byControl[q.control] == q then
		t.byControl[q.control] = nil
	end
	q.control = nil
end

function A:TrackDropped(q)
	q.dead = true
	Unlink(q)
end

-- The names of the pins in the middle: a name belongs to the pin of its draw level, if just one has it, or the one whose distance
-- it is. A single reading may be wrong; a name that says otherwise three times is believed.
local function Names(self, now, n, kids, levels)
	local compass = ZO_CompassContainer
	local l = self.live
	for i = 1, compass:GetNumCenterOveredPins() do
		if compass:GetCenterOveredPinType(i) == MAP_PIN_TYPE_HARVEST_NODE then
			local cm, name = compass:GetCenterOveredPinDistance(i), compass:GetCenterOveredPinDescription(i)
			if type(cm) == "number" and cm > 0 then
				l.centred = l.centred + 1
				l.farthest = max(l.farthest, cm)
			end
			if type(cm) == "number" and cm > 0 and type(name) == "string" and name ~= "" then
				local level
				if type(compass.GetCenterOveredPinLayerAndLevel) == "function" then
					local _, found = compass:GetCenterOveredPinLayerAndLevel(i)
					level = found
				end
				cm = cm * t.unit
				local best, bestOff, second, same, sameCount = nil, nil, nil, nil, 0
				for j = 1, n do
					local q = t.byControl[kids[j]]
					if q and q.seenAt == now and abs(q.rel) < 0.35 then
						local dx, dz = q.x - t.px, q.z - t.pz
						local flat = dx * dx + dz * dz
						-- the player's distance: with the height or without it
						local off = min(abs(sqrt(flat + (q.y - t.py) ^ 2) - cm), abs(sqrt(flat) - cm))
						if off <= 200 + 2 * (q.sigma or 100) + 0.015 * cm then
							if not bestOff or off < bestOff then
								best, bestOff, second = q, off, bestOff
							elseif not second or off < second then
								second = off
							end
							if level and levels[j] == level then
								same, sameCount = q, sameCount + 1
							end
						end
					end
				end
				local q = sameCount == 1 and same or (best and (not second or second > 2 * bestOff + 100) and best) or nil
				if q then
					if not q.name then
						q.name, q.kind, q.against = name, self:LiveKind(name), 0
						q.show = true
						self:LiveChanged()
					elseif q.name == name then
						q.against, q.doubt = 0, nil
					elseif now - (q.againstAt or 0) >= NAME_MS then
						q.against, q.againstAt = (q.against or 0) + 1, now
						if q.against >= 3 or q.doubt then
							q.name, q.kind, q.against, q.doubt = name, self:LiveKind(name), 0, nil
							self:LiveUnwrite(q)
							self:LiveChanged()
						end
					end
				end
			end
		end
	end
end

local function Merge(self, now)
	local places = self.live.places
	for i = #places, 1, -1 do
		local q = places[i]
		if not q.control and now - q.at > 250 then
			for j = 1, #places do
				local p = places[j]
				if p ~= q and p.at > q.at and p.obs and not (p.name and q.name and p.name ~= q.name) then
					local reach = 100 + 2 * min(150, q.sigma or 150) + 2 * min(150, p.sigma or 150)
					if (p.x - q.x) ^ 2 + (p.z - q.z) ^ 2 <= reach * reach and (abs(p.y - q.y) <= self.FLOOR_CM or not (p.fixY and q.fixY)) and q.seenWith ~= p then
						if not p.name and q.name then
							p.name, p.kind = q.name, q.kind
						end
						if not p.recX and q.recX then
							p.recX, p.recY, p.recZ, p.recKind, p.recOwn, p.recorded = q.recX, q.recY, q.recZ, q.recKind, q.recOwn, true
						end
						self.live.merged = self.live.merged + 1
						self:LiveDrop(i)
						break
					end
				end
			end
		end
	end
end

-- n pins of ours are on the bar: kids (the controls), rels, levels, ranges (raw world centimetres).
function A:TrackTick(now, zone, x, y, z, heading, turn, n, kids, rels, levels, sizes, cx, cy, cz)
	local l = self.live
	local places = l.places
	if t.usedUnit and abs(t.unit / t.usedUnit - 1) > 0.005 then -- the readings were taken with another measure
		for i = 1, #places do
			places[i].dead, places[i].control = true, nil
		end
		l.places, places = {}, nil
		places = l.places
		self:TrackReset()
		self:LiveChanged()
	end
	t.usedUnit = t.unit
	if not t.begun then -- what was only guessed before the pins could be followed goes
		t.begun = true
		for i = #places, 1, -1 do
			if not places[i].obs and not (places[i].solved and places[i].no >= SURE_OBS) then
				self:LiveDrop(i)
			end
		end
	end
	t.camera = cx ~= nil
	if not cx then
		cx, cy, cz = x, y, z
	end
	t.px, t.py, t.pz = x, y, z
	local look = heading + pi
	local o = scratch
	o[1], o[2], o[3], o[4], o[5], o[6], o[7], o[10] = x, y, z, cx, cy, cz, look, turn
	local turner
	for round = 1, 2 do -- the pins that have a place already come first
		for j = 1, n do
			local control, rel, range = kids[j], rels[j], sizes[j]
			local q = t.byControl[control]
			if abs(rel) < EDGE and range > 150 and range < l.range * 97 * t.unit and (round == 1) == (q ~= nil and q.seenAt ~= now) and not (round == 2 and q) then
				local b = look + t.bias - t.lag * turn - asin(max(-1, min(1, rel / t.bar)))
				o[8], o[9], o[11], o[12] = rel, range, sin(b), cos(b)
				if q and q.pointAt and now - q.pointAt <= JUMP_MS then
					local jx, jz = Point(o, 1, t.model, q.pointY)
					if (jx - q.pointX) ^ 2 + (jz - q.pointZ) ^ 2 > (JUMP_CM + JUMP_PART * range + t.step) ^ 2 then
						Unlink(q) -- the control is another resource's now
						q = nil
					end
				end
				if q then
					if Misfit(q) > GATE then
						q.bad = q.bad + 1
						if q.bad >= LOST then -- the control is another resource's now
							Unlink(q)
							q.bad = 0
						end
						q = nil
					end
				end
				if not q and not t.byControl[control] then
					-- one that was on the bar before, or a new one
					local best
					for i = 1, #places do
						local p = places[i]
						if not p.control and p.seenAt ~= now then
							local fit = Misfit(p)
							if fit <= RELINK and (not best or fit < best) then
								q, best = p, fit
							end
						end
					end
					q = q or NewPlace(self, now, x, z, range, self.LiveGround(x + o[11] * range, y, z + o[12] * range, x, z))
					if q then
						if not q.obs then -- from before the pins could be read
							q.obs, q.farthest, q.bad, q.sigma, q.rangeFix, q.raySigma = {}, range, 0, nil, nil, nil
						end
						q.control = control
						t.byControl[control] = q
						t.links = t.links + 1
					end
				end
				if q then
					q.pointY = q.y
					q.pointX, q.pointZ = Point(o, 1, t.model, q.y)
					q.pointAt = now
					if turner == nil or abs(rel) < abs(turner.rel) then
						turner = q
					end
					q.bad, q.rel, q.range = 0, rel, range
					q.seenAt, q.at, q.missed, q.vx, q.vz = now, now, 0, x, z
					q.n = q.n + 1
					q.best, q.farthest = min(q.best, range), max(q.farthest, range)
					if AddReading(q, x, y, z, cx, cy, cz, look, rel, range, turn) then
						Fit(self, q, y)
						self:LiveKeep(q)
					elseif not q.recorded and q.n % 4 == 0 then
						self:LiveKeep(q)
					end
					if not q.show and q.n >= 2 and q.sigma and q.sigma < 400 then
						q.show = true
						self:LiveChanged()
					end
					if abs(q.x - q.drawnX) > 10 or abs(q.y - q.drawnY) > 20 or abs(q.z - q.drawnZ) > 10 then
						q.drawnX, q.drawnY, q.drawnZ = q.x, q.y, q.z
						self:LiveChanged()
					end
					if A.LiveSettled(q) ~= (q.settled or false) then
						q.settled = A.LiveSettled(q)
						self:LiveChanged()
					end
				end
			end
		end
	end
	if turner then -- one pin a tick: the one nearest to the middle
		if lastTurner ~= turner then
			turner.wander = nil
			lastTurner = turner
		end
		Wander(self, turner, turner.rel, turner.range, x, z, cx, cz, look, turn)
	else
		lastTurner = nil
	end
	for j = 1, n do -- a control that shows something is nobody else's
		local q = t.byControl[kids[j]]
		if q then
			q.kidAt = now
		end
	end
	Names(self, now, n, kids, levels)

	for i = #places, 1, -1 do
		local q = places[i]
		if q.control and q.kidAt ~= now then
			Unlink(q)
		end
		local idle = now - q.at
		if idle > FORGET_MS or (idle > 800 and q.obs and (q.sigma or 999) > 500) or (idle > STALE_MS and not (q.solved and q.rangeFix)) and (not q.name or (q.sigma or 999) > 200) then
			self:LiveDrop(i)
		elseif q.seenAt ~= now and q.obs and abs(turn) < 0.6 then
			-- it should be on the bar and is not: taken by somebody
			local m = MODELS[t.model]
			local dx, dz = q.x - (m[1] and cx or x), q.z - (m[1] and cz or z)
			local d = sqrt(dx * dx + dz * dz)
			local b = (look + t.bias - atan2(dx, dz) + pi) % (2 * pi) - pi
			if abs(b) < 1.2 and abs(sin(b)) * t.bar < GONE_BAR and d > 400 and (q.x - x) ^ 2 + (q.z - z) ^ 2 > ARM_CM ^ 2 and (d < 0.95 * q.farthest or (x - q.vx) ^ 2 + (z - q.vz) ^ 2 < 100 ^ 2) and (q.sigma or 999) < 0.1 * d + 100 then
				q.missed = q.missed + 1
				if q.missed >= GONE_AFTER then
					self:LiveDrop(i)
				end
			end
		end
	end
	local refits = 0
	for i = 1, #places do
		local q = places[i]
		if q.stale and refits < REFITS then
			q.stale, refits = nil, refits + 1
			if #q.obs > 0 then
				Fit(self, q, y)
				if abs(q.x - q.drawnX) > 10 or abs(q.y - q.drawnY) > 20 or abs(q.z - q.drawnZ) > 10 then
					q.drawnX, q.drawnY, q.drawnZ = q.x, q.y, q.z
					self:LiveChanged()
				end
				if A.LiveSettled(q) ~= (q.settled or false) then
					q.settled = A.LiveSettled(q)
					self:LiveChanged()
				end
			end
		end
	end
	if now >= t.mergeAt then
		t.mergeAt = now + MERGE_MS
		Merge(self, now)
	end
	if now >= t.competeAt then
		t.competeAt = now + COMPETE_MS
		Compete(self, now)
	end
	if now >= t.calibrateAt then
		t.calibrateAt = now + CALIBRATE_MS
		Calibrate(self)
	end
end

function A:TrackReport()
	local linked, precise, sum = 0, 0, 0
	for _, q in ipairs(self.live.places) do
		if q.control then
			linked = linked + 1
		end
		if q.rangeFix then
			precise = precise + 1
			sum = sum + q.rangeFix
		end
	end
	local totals = {}
	for model = 1, #MODELS do
		totals[model] = t.totals and string.format("%.2f", t.totals[model] / max(1, t.scored)) or "-"
	end
	self:Say("pins: %s; camera %s; on the bar now %d, precise %d (+-%.0f cm), links %d", t.on and "followed one by one" or "not followed (" .. tostring(t.why) .. ")",
		t.camera and "read" or "NOT read", linked, precise, precise > 0 and sum / precise or 0, t.links)
	self:Say("measured from %s (changed %d times; misfit of %s over %d places: %s)", A.TRACK_MODELS[t.model], t.changed, table.concat(A.TRACK_MODELS, ", "), t.scored, table.concat(totals, ", "))
	self:Say("bar %.3f, heading %.2f degrees off, %.0f ms late; unit %.3f", t.bar, math.deg(t.bias), t.lag * 1000, t.unit or 1)
end

function A.TrackFromCamera()
	return MODELS[t.model][1]
end

A.TrackFit = Fit -- for the tests
A.loaded.Track = true
