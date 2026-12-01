-- The nodes near the player: looked up once per MOVE_CM of movement (or when something changed), sorted by distance.
-- The map and the 3D part both draw from this list.
local A = PBS_HARVESTMAP

local MOVE_CM = 2500
local MOVE_CM2 = MOVE_CM * MOVE_CM
local MAX_RADIUS_CM = 400000 -- 4 km: wider than any minimap shows
local MAX_NEAR = 220 -- the most that can be drawn (mapCount goes to 200), and some to spare
local BUCKETS = 64
local LIVE_MS = 1000
local STORED_CM = 300 -- how far off a recorded place may be (a live one carries its own figure)
local FIXED_CM = 50
local KNOWN_CM = 450 -- a live place this near to a recorded one is the same; farther while it is a guess

A.near = {
	n = 0, t = {}, x = {}, y = {}, z = {}, e = {}, -- sorted, nearest first
	stale = true, liveStale = false, scannedAt = -1e9, zone = nil, cx = 0, cz = 0, radius = 0, expires = nil, version = 0,
}

local sort, floor = table.sort, math.floor
local index, dist, show, close = {}, {}, {}, {} -- scratch, reused

local function Closer(a, b)
	local da, db = dist[a], dist[b]
	if da == db then
		return a < b
	end
	return da < db
end

local sources, observed, matched = {}, {}, {} -- live observations and their nearest stored records
local function SameKind(a, b)
	return a == b or (a == A.UNKNOWN and b <= A.WATER) or (b == A.UNKNOWN and a <= A.WATER)
end

local function SeenApart(a, b)
	return a and b and a ~= b and (a.apart == b or b.apart == a or (a.centerAt and a.centerAt == b.centerAt))
end

-- The last guard, for both displays: of what stands on one spot (of one kind, or one of them of a kind not known) only the
-- surest is drawn. `e` is how far off each may be. Returns how many are left.
local function Thicken(near, n)
	local kept = 0
	for k = 1, n do
		local t, x, y, z, e = near.t[k], near.x[k], near.y[k], near.z[k], near.e[k]
		local source = sources[k]
		local twin
		for j = 1, kept do
			if SameKind(near.t[j], t) and math.abs(near.y[j] - y) <= A.FLOOR_CM then
				local dx, dz = near.x[j] - x, near.z[j] - z
				local reach = math.min(700, near.e[j] + e)
				if (t == A.CHEST or t == A.SAFEBOX or t == A.TROVE) and math.min(near.e[j], e) <= FIXED_CM then
					reach = math.min(reach, A.PRECISE_CM)
				end
				if dx * dx + dz * dz < reach * reach and not SeenApart(source, sources[j]) then
					twin = j
					break
				end
			end
		end
		if not twin then
			kept = kept + 1
			sources[kept] = source
			near.t[kept], near.x[kept], near.y[kept], near.z[kept], near.e[kept] = t, x, y, z, e
		elseif e < near.e[twin] and not (t == A.UNKNOWN and near.t[twin] ~= A.UNKNOWN) then
			sources[twin] = source
			near.t[twin], near.x[twin], near.y[twin], near.z[twin], near.e[twin] = t, x, y, z, e
		end
	end
	return kept
end
-- Sorting thousands would cost a frame: drop everything beyond the ring that completes MAX_NEAR.
local rings = {}
local function Thin(count, r2)
	for b = 1, BUCKETS do
		rings[b] = 0
	end
	for c = 1, count do
		local b = floor(dist[index[c]] / r2 * BUCKETS) + 1
		b = b > BUCKETS and BUCKETS or b
		rings[b] = rings[b] + 1
	end
	local sum, edge = 0, BUCKETS
	for b = 1, BUCKETS do
		sum = sum + rings[b]
		if sum >= MAX_NEAR then
			edge = b
			break
		end
	end
	local limit, kept = edge / BUCKETS * r2, 0
	for c = 1, count do
		local i = index[c]
		if dist[i] <= limit then
			kept = kept + 1
			index[kept] = i
		end
	end
	for c = count, kept + 1, -1 do
		index[c] = nil
	end
	return kept
end

function A:DataChanged()
	self.near.stale = true
end

-- The resources on the compass changed: looked at again, but at most once a second (they change all the time while walking).
function A:LiveChanged()
	self.near.liveStale = true
end

-- Is another look needed? `reach` = how far the displays can see, in centimetres.
function A:NeedScan(zone, x, z, reach, now)
	local near = self.near
	if near.stale or (near.liveStale and now - near.scannedAt >= LIVE_MS) or near.zone ~= zone or (near.expires and now >= near.expires) then
		return true
	end
	if reach > MAX_RADIUS_CM then
		reach = MAX_RADIUS_CM
	end
	if reach + MOVE_CM > near.radius * 1.2 then
		return true
	end
	local dx, dz = x - near.cx, z - near.cz
	return dx * dx + dz * dz > MOVE_CM2
end

function A:Scan(zone, x, z, reach, now)
	local near, data, sv = self.near, self.zone, self.sv
	if self.test then
		data = self.test
	end
	local radius = math.min(reach, MAX_RADIUS_CM) + MOVE_CM
	local r2 = radius * radius
	local hideMs = data.at and sv.hideMinutes * 60000 or 0
	local expires
	for kind = 1, self.TYPES do
		show[kind] = sv[self.TYPE_KEYS[kind]]
	end
	local nx, nz, nt, at = data.x, data.z, data.t, data.at
	local count = 0
	for i = 1, data.n do
		local dx, dz = nx[i] - x, nz[i] - z
		local d = dx * dx + dz * dz
		if d <= r2 then
			local t = nt[i]
			if show[t] then
				local harvested = hideMs > 0 and at[i]
				if harvested and now - harvested < hideMs then
					local e = harvested + hideMs
					if not expires or e < expires then
						expires = e
					end
				else
					count = count + 1
					index[count] = i
					dist[i] = d
				end
			end
		end
	end
	-- the resources the compass shows, unless a recorded place is drawn there already
	local base = data.n
	for i in pairs(observed) do
		observed[i] = nil
	end
	local liveCm = sv.liveRange * 100 + 4000 -- farther than the compass can tell of
	local liveCm2 = liveCm * liveCm
	local recorded = 0 -- the recorded ones that a live one could be
	for c = 1, count do
		if dist[index[c]] <= liveCm2 then
			recorded = recorded + 1
			close[recorded] = index[c]
		end
	end
	local places = not self.test and self.live.zone == zone and self.live.places or nil
	if places then
		for j = 1, #places do
			local q = places[j]
			matched[j] = nil
			local dx, dz = q.x - x, q.z - z
			local d = dx * dx + dz * dz
			if d <= r2 and q.show and show[q.kind] then
				local known, nearest
				local reach = q.solved and KNOWN_CM or math.min(700, KNOWN_CM + q.err)
				reach = reach * reach
				for c = 1, recorded do
					local i = close[c]
					local onSpot = q.obs and q.sigma and q.sigma < 200 and not ((q.fixY or q.best <= 800) and data.fixed and data.fixed[i]) and (nx[i] - q.x) ^ 2 + (nz[i] - q.z) ^ 2 <= (100 + q.sigma) ^ 2
					if SameKind(nt[i], q.kind) and (onSpot or math.abs(data.y[i] - q.y) <= self.FLOOR_CM
						or (q.recX and math.abs(nx[i] - q.recX) < 10 and math.abs(nz[i] - q.recZ) < 10 and math.abs(data.y[i] - q.recY) < 20)) then
						local ex, ez = nx[i] - q.x, nz[i] - q.z
						local off = ex * ex + ez * ez
						local limit = data.fixed and data.fixed[i] and (q.raySigma or q.rangeFix) and A.PRECISE_CM^2 or reach
						if off <= limit and (not nearest or off < nearest) then
							known, nearest = i, off
						end
					end
				end
				matched[j] = known or false
				dist[base + j] = d
				if known then
					local other = observed[known]
					if not other or nearest < (nx[known] - other.x) ^ 2 + (nz[known] - other.z) ^ 2 then
						observed[known] = q
					end
				end
			end
		end
		for j = 1, #places do
			local i = matched[j]
			if i == false or (i and SeenApart(places[j], observed[i])) then
				count = count + 1
				index[count] = base + j
			end
		end
	end
	for i = #index, count + 1, -1 do
		index[i] = nil
	end
	local found = count
	if count > 2 * MAX_NEAR then
		count = Thin(count, r2)
	end
	sort(index, Closer)
	local n = math.min(count, MAX_NEAR)
	for k = 1, n do
		local i = index[k]
		if i <= base then
			local q = observed[i]
			sources[k] = q
			local fixed = data.fixed and data.fixed[i]
			if not fixed and q and q.solved and (q.raySigma or q.rangeFix) then
				near.t[k], near.x[k], near.y[k], near.z[k] = nt[i], q.x, q.fixY or data.y[i], q.z
				near.e[k] = q.err
			else
				near.t[k], near.x[k], near.y[k], near.z[k] = nt[i], nx[i], data.y[i], nz[i]
				near.e[k] = fixed and FIXED_CM or STORED_CM
			end
		else
			local q = places[i - base]
			sources[k] = q
			near.e[k] = q.err
			near.t[k], near.x[k], near.y[k], near.z[k] = q.kind, q.x, q.y, q.z
		end
	end
	n = self.test and n or Thicken(near, n)
	near.n, near.found = n, found
	near.zone, near.cx, near.cz, near.radius = zone, x, z, radius
	near.expires, near.stale, near.liveStale, near.scannedAt = expires, false, false, now
	near.version = near.version + 1
	self.diag.scans = self.diag.scans + 1
end

-- The stored node nearest to a place, and its distance in centimetres.
function A:Nearest(x, z)
	local zone = self.zone
	local best, bestD
	for i = 1, zone.n do
		local dx, dz = zone.x[i] - x, zone.z[i] - z
		local d = dx * dx + dz * dz
		if not best or d < bestD then
			best, bestD = i, d
		end
	end
	return best, best and math.sqrt(bestD)
end

-- ---------------------------------------------------------------------------------------
-- The test display: nodes that are not stored, around the player, for 60 seconds. Every kind near by (3D) and rings
-- out past the edge of the minimap (to see that nothing is drawn outside its shape).
-- ---------------------------------------------------------------------------------------

local TEST_MS = 60000

function A:StartTest(now)
	local zone, x, y, z = A.PlayerWorld()
	if not zone then
		return false
	end
	local halfWidth = self.map.halfWidthCm -- nil until the map has been drawn on once: CheckTest then builds it again
	local test = { n = 0, t = {}, x = {}, y = {}, z = {}, untilMs = now + TEST_MS, zone = zone, sized = halfWidth ~= nil }
	local function put(kind, angle, cm)
		local n = test.n + 1
		test.n = n
		test.t[n], test.x[n], test.y[n], test.z[n] = kind, floor(x + math.sin(angle) * cm), y, floor(z + math.cos(angle) * cm)
	end
	for kind = 1, A.TYPES do
		put(kind, kind * math.pi * 2 / A.TYPES, 1200)
	end
	-- at most 48 icons in all, so the rings reach the edge (view = what the minimap shows, half of its width)
	local view = math.max(3000, math.min(halfWidth or 6000, 50000))
	for ring = 1, 3 do
		for k = 1, 10 do
			put((k + ring) % A.TYPES + 1, k * math.pi * 2 / 10 + ring * 0.3, view * (0.55 + ring * 0.15))
		end
	end
	self.test = test
	self:DataChanged()
	return true
end

function A:CheckTest(zone, now)
	local test = self.test
	if test and (now >= test.untilMs or test.zone ~= zone) then
		self.test = nil
		self:DataChanged()
	elseif test and not test.sized and self.map.halfWidthCm then
		self:StartTest(test.untilMs - TEST_MS)
	end
end

A.loaded.Near = true
