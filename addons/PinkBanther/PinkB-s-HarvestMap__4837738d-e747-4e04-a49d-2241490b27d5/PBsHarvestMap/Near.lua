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
-- How HarvestMap does it (0.4.0): what the player took or opened is drawn where it was written down, and a resource the compass
-- shows within 7 m of such a place is that place: nothing else is drawn for it. A resource that is known only from the compass is
-- drawn once it has been worked out to a metre, and then stays put. Places written down from the compass by 0.2.0 to 0.3.0 may be
-- guesses: they are drawn only while the compass shows a resource there.
local SNAP_CM = 700
local CONFIRM_CM = 300 -- a guess written down before 0.4.0 is confirmed by a resource on the compass this near
local DRIFT_CM = 30 -- a place drawn from the compass moves only when its estimate has moved this far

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

local sources, observed, matched, offs, trust = {}, {}, {}, {}, {} -- live observations and their nearest stored records

-- Known from the player's own doing: taken, opened, measured on the spot, or a kind the compass does not show.
local function Trusted(data, i)
	local t = data.t[i]
	return (t > A.WATER and t ~= A.UNKNOWN) or (data.got and data.got[i]) or (data.fixed and data.fixed[i]) or false
end

-- Where a place known from the compass is drawn: where it was first worked out, until the estimate has moved on by DRIFT_CM.
local function Drawn(q)
	if not q.dispX or (q.x - q.dispX) ^ 2 + (q.z - q.dispZ) ^ 2 > DRIFT_CM * DRIFT_CM or math.abs(q.y - q.dispY) > DRIFT_CM then
		q.dispX, q.dispY, q.dispZ = q.x, q.y, q.z
	end
	return q.dispX, q.dispY, q.dispZ
end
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
	local count, doubtful = 0, 0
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
					trust[i] = self.test ~= nil or Trusted(data, i)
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
	-- the doubtful ones leave the list: they come back only with a resource on the compass
	local kept = 0
	for c = 1, count do
		local i = index[c]
		if trust[i] then
			kept = kept + 1
			index[kept] = i
		end
	end
	doubtful, count = count - kept, kept
	local places = not self.test and self.live.zone == zone and self.live.places or nil
	if places then
		local snap2 = SNAP_CM * SNAP_CM
		for j = 1, #places do
			local q = places[j]
			matched[j] = nil
			local dx, dz = q.x - x, q.z - z
			local d = dx * dx + dz * dz
			if d <= r2 and q.show and show[q.kind] then
				local confirm = math.max(CONFIRM_CM, math.min(SNAP_CM, q.err or SNAP_CM))
				confirm = confirm * confirm
				local known, nearest
				for c = 1, recorded do
					local i = close[c]
					local own = q.recX and math.abs(nx[i] - q.recX) < 10 and math.abs(nz[i] - q.recZ) < 10 and math.abs(data.y[i] - q.recY) < 20
					if SameKind(nt[i], q.kind) and (own or math.abs(data.y[i] - (q.fixY or q.y)) <= self.FLOOR_CM) then -- not on another floor
						local off = 0 -- the one it wrote down itself
						if not own then
							local ex, ez = nx[i] - q.x, nz[i] - q.z
							off = ex * ex + ez * ez
						end
						if off <= (trust[i] and snap2 or confirm) and (not nearest or off < nearest) then
							known, nearest = i, off
						end
					end
				end
				matched[j] = known or false
				dist[base + j] = d
				if known then
					local other = observed[known]
					if not other or nearest < offs[known] then
						observed[known], offs[known] = q, nearest
					end
				end
			end
		end
		for c = 1, recorded do -- a doubtful record that the compass confirms
			local i = close[c]
			if not trust[i] and observed[i] then
				count = count + 1
				index[count] = i
			end
		end
		for j = 1, #places do
			local i = matched[j]
			local q = places[j]
			if (i == false or (i and SeenApart(q, observed[i]))) and A.LiveSettled(q) then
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
			if not trust[i] and q and A.LiveSettled(q) then -- a guess of old, now known better from the compass
				local dx, dy, dz = Drawn(q)
				near.t[k], near.x[k], near.y[k], near.z[k] = nt[i], dx, q.fixY or dy, dz
				near.e[k] = q.err
			else
				near.t[k], near.x[k], near.y[k], near.z[k] = nt[i], nx[i], data.y[i], nz[i]
				near.e[k] = fixed and FIXED_CM or STORED_CM
			end
		else
			local q = places[i - base]
			sources[k] = q
			near.e[k] = q.err
			local dx, dy, dz = Drawn(q)
			near.t[k], near.x[k], near.y[k], near.z[k] = q.kind, dx, dy, dz
		end
	end
	n = self.test and n or Thicken(near, n)
	near.n, near.found, near.doubtful = n, found, doubtful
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
