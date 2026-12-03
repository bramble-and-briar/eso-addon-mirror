-- The nodes: kept in the saved variables as packed strings per zone, unpacked only for the zone the player is in.
--
-- A record is 13 characters: the kind (one base-64 digit), then x, y, z in decimetres as four base-64 digits each. A chunk holds
-- up to 146 records (1898 characters): longer strings are not safe in the saved variables. A zone's nodes are
-- sv.nodes[zoneId] = { chunk, chunk, ... } and node i lives in chunk floor((i - 1) / 146) + 1, so a change rewrites
-- one chunk. Optional two-digit offsets per record preserve whole world centimetres in X/Z.
local A = PBS_HARVESTMAP

local RECORD = 13
local PER_CHUNK = 146
local MAX_NODES = 6000 -- per zone
local OFFSET, LIMIT = 8388608, 16777215 -- decimetres: +-838 km
local MERGE_CM2 = 700 * 700 -- approximate sightings can include the player's interaction distance
A.PRECISE_CM = 125 -- allow aiming at different parts of the same object
local PRECISE_CM2 = A.PRECISE_CM^2
A.FLOOR_CM = 300 -- apply the same vertical tolerance when storing, matching and drawing
local PULL = 0.5 -- how far a repeated harvest pulls the node to where the player stood this time

local floor, abs = math.floor, math.abs
local byte, char = string.byte, string.char

local DIGITS = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_"
local encode, decode = {}, {}
for i = 1, 64 do
	local code = byte(DIGITS, i)
	encode[i - 1] = code
	decode[code] = i - 1
end

-- The zone the player is in, unpacked. One table for the session; `n` nodes are valid.
A.zone = { id = nil, n = 0, t = {}, x = {}, y = {}, z = {}, at = {}, fixed = {}, got = {} }

local function Word(text, i)
	local a, b, c, d = byte(text, i, i + 3)
	a, b, c, d = decode[a], decode[b], decode[c], decode[d]
	if not (a and b and c and d) then
		return nil
	end
	return (((a * 64 + b) * 64 + c) * 64 + d - OFFSET) * 10
end

local function Digits(cm)
	local coarse = floor(cm / 10 + 0.5)
	local v = coarse + OFFSET
	local remainder = (v >= 0 and v <= LIMIT) and cm - coarse * 10 or 0
	v = v < 0 and 0 or (v > LIMIT and LIMIT or v)
	local d = v % 64
	v = (v - d) / 64
	local c = v % 64
	v = (v - c) / 64
	local b = v % 64
	return encode[(v - b) / 64], encode[b], encode[c], encode[d], remainder
end

-- Older versions can edit the decimetre chunk. A checksum prevents its
-- previous centimetre offsets being applied to a different set of records.
local function Checksum(text)
	local hash = 5381
	for i = 1, #text do hash = (hash*33 + byte(text, i)) % 4294967296 end
	return hash
end

local parts, fixedParts, gotParts, offsets = {}, {}, {}, {}
local function WriteChunk(chunks, zone, chunk)
	local first = (chunk - 1) * PER_CHUNK + 1
	local last = math.min(zone.n, chunk * PER_CHUNK)
	local count, fixed, got = 0, 0, 0
	local hasOffsets = false
	for i = first, last do
		local x1, x2, x3, x4, dx = Digits(floor(zone.x[i]+0.5))
		local y1, y2, y3, y4 = Digits(zone.y[i])
		local z1, z2, z3, z4, dz = Digits(floor(zone.z[i]+0.5))
		count = count + 1
		offsets[count] = char(encode[dx+5], encode[dz+5])
		hasOffsets = hasOffsets or dx ~= 0 or dz ~= 0
		parts[count] = char(encode[zone.t[i]], x1, x2, x3, x4, y1, y2, y3, y4, z1, z2, z3, z4)
		if zone.fixed[i] then
			fixed = fixed + 1
			fixedParts[fixed] = parts[count]
		end
		if zone.got[i] then
			got = got + 1
			gotParts[got] = parts[count]
		end
	end
	chunks[chunk] = count > 0 and table.concat(parts, "", 1, count) or nil
	if hasOffsets then
		if type(chunks.xy) ~= "table" then chunks.xy = {} end
		chunks.xy[chunk] = { Checksum(chunks[chunk]), table.concat(offsets, "", 1, count) }
	elseif type(chunks.xy) == "table" then
		chunks.xy[chunk] = nil
	end
	-- Keep the original records readable by older versions. Coordinate keys
	-- also prevent a removed record's precision flag being given to its neighbour.
	if fixed > 0 then
		if type(chunks.fixed) ~= "table" then chunks.fixed = {} end
		chunks.fixed[chunk] = table.concat(fixedParts, "", 1, fixed)
	elseif type(chunks.fixed) == "table" then
		chunks.fixed[chunk] = nil
	end
	-- what the player found by doing something there (0.4.0); a gathered kind without it may be a guess of 0.2.0 to 0.3.0
	if got > 0 then
		if type(chunks.got) ~= "table" then chunks.got = {} end
		chunks.got[chunk] = table.concat(gotParts, "", 1, got)
	elseif type(chunks.got) == "table" then
		chunks.got[chunk] = nil
	end
end

-- Takes the mark "measured" off what is gathered (0.2.8, see Sanitize); chests and the like were measured another way.
function A:ForgetMeasured(chunks)
	if type(chunks.fixed) ~= "table" then
		return
	end
	for c, keys in pairs(chunks.fixed) do
		local kept = ""
		if type(keys) == "string" then
			for k = 1, #keys - RECORD + 1, RECORD do
				local kind = decode[byte(keys, k)] or 0
				if kind > self.WATER then
					kept = kept .. keys:sub(k, k + RECORD - 1)
				end
			end
		end
		chunks.fixed[c] = kept ~= "" and kept or nil
	end
end

local function ChunkOf(i)
	return floor((i - 1) / PER_CHUNK) + 1
end

local function Save(zone, i)
	local all = A.sv.nodes
	local chunks = all[zone.id]
	if type(chunks) ~= "table" then
		chunks = {}
		all[zone.id] = chunks
	end
	local chunk = ChunkOf(i)
	WriteChunk(chunks, zone, chunk)
	if chunks[1] == nil then
		all[zone.id] = nil
	end
end

-- Unpacks a zone. A record that cannot be read is left out; the rest of the zone is kept.
function A:LoadZone(id)
	local zone = self.zone
	zone.id, zone.n = id, 0
	for i = #zone.t, 1, -1 do
		zone.t[i], zone.x[i], zone.y[i], zone.z[i] = nil, nil, nil, nil
		zone.fixed[i], zone.got[i] = nil, nil
	end
	for i in pairs(zone.at) do
		zone.at[i] = nil
	end
	local chunks = self.sv.nodes[id]
	local damaged = false
	if type(chunks) == "table" then
		for c = 1, #chunks do
			local text = chunks[c]
			if type(text) == "string" then
				local detail = type(chunks.xy) == "table" and chunks.xy[c]
				local xy = type(detail) == "table" and detail[2]
				if type(xy) ~= "string" or #xy * RECORD ~= 2 * #text or detail[1] ~= Checksum(text) then
					xy = nil
				end
				local function Keys(set)
					local keys = type(set) == "table" and set[c]
					local found
					if type(keys) == "string" then
						found = {}
						for k = 1, math.min(#keys, PER_CHUNK*RECORD) - RECORD + 1, RECORD do
							found[keys:sub(k, k+RECORD-1)] = true
						end
					end
					return found
				end
				local fixed, got = Keys(chunks.fixed), Keys(chunks.got)
				if #text % RECORD ~= 0 or (c < #chunks and #text ~= RECORD * PER_CHUNK) then
					damaged = true
				end
				for i = 1, #text - RECORD + 1, RECORD do
					local kind = decode[byte(text, i)] or 0
					local x, y, z = Word(text, i + 1), Word(text, i + 5), Word(text, i + 9)
					if kind >= 1 and kind <= self.TYPES and x and y and z and zone.n < MAX_NODES then
						if xy then
							local ix = 1 + 2*(i-1)/RECORD
							local a, b = byte(xy, ix, ix+1)
							local dx, dz = decode[a], decode[b]
							if dx and dz and dx < 10 and dz < 10 then x, z = x+dx-5, z+dz-5 end
						end
						local n = zone.n + 1
						zone.n = n
						zone.fixed[n] = fixed and fixed[text:sub(i, i+RECORD-1)]
						zone.got[n] = got and got[text:sub(i, i+RECORD-1)]
						zone.t[n], zone.x[n], zone.y[n], zone.z[n] = kind, x, y, z
					else
						damaged = true
					end
				end
			else
				damaged = true
			end
		end
	end
	if damaged then -- node i must be in chunk floor((i - 1) / 146) + 1: write the zone out again
		local fresh = {}
		for c = 1, ChunkOf(math.max(zone.n, 1)) do
			WriteChunk(fresh, zone, c)
		end
		self.sv.nodes[id] = fresh[1] and fresh or nil
	end
	self:CleanZone()
	self:DataChanged()
end

-- Once per zone (0.2.3): 0.2.0 to 0.2.2 recorded guesses, several of them about one node. Gathered kinds that stand within
-- 10 m of one of their kind become one. A real neighbour lost by that is recorded again when it is seen.
local CLEAN_CM2 = 1000 * 1000
function A:CleanZone()
	local zone, sv = self.zone, self.sv
	if sv.clean[zone.id] then
		return
	end
	sv.clean[zone.id] = true
	local i = 1
	while i <= zone.n do
		if zone.t[i] <= self.WATER and not zone.fixed[i] then
			local x0, z0, count = zone.x[i], zone.z[i], 1
			for j = zone.n, i + 1, -1 do
				if not zone.fixed[j] and zone.t[j] == zone.t[i] and abs(zone.y[j] - zone.y[i]) <= self.FLOOR_CM then
					local dx, dz = zone.x[j] - x0, zone.z[j] - z0
					if dx * dx + dz * dz <= CLEAN_CM2 then
						count = count + 1
						zone.x[i], zone.y[i], zone.z[i] = zone.x[i] + (zone.x[j] - zone.x[i]) / count, zone.y[i] + (zone.y[j] - zone.y[i]) / count,
							zone.z[i] + (zone.z[j] - zone.z[i]) / count
						self:RemoveNode(j)
						self.diag.cleaned = (self.diag.cleaned or 0) + 1
					end
				end
			end
		end
		i = i + 1
	end
	if zone.n > 0 then
		for c = 1, ChunkOf(zone.n) do
			Save(zone, (c - 1) * PER_CHUNK + 1)
		end
	end
end

-- The node of this type at this place, or nil.
function A:FindNode(kind, x, y, z, fixed)
	local zone = self.zone
	local best, bestD
	for i = 1, zone.n do
		if zone.t[i] == kind then
			local dx, dz = zone.x[i] - x, zone.z[i] - z
			local d = dx * dx + dz * dz
			local reach = fixed and zone.fixed[i] and PRECISE_CM2 or MERGE_CM2
			if d <= reach and abs(zone.y[i] - y) <= self.FLOOR_CM and (not best or d < bestD) then
				best, bestD = i, d
			end
		end
	end
	return best
end

-- Something was harvested (`now` = when), or only seen (`now` = nil), in the loaded zone. Returns the node's index, and true
-- when it is a new one.
-- `exact`: the place is the node's own (worked out), not where the player stood.
-- `nearFixed`: use the tighter match against known targets while keeping this observation adjustable.
function A:AddNode(kind, x, y, z, now, exact, nearFixed)
	local zone = self.zone
	local i, new = self:FindNode(kind, x, y, z, exact or nearFixed), false
	if i then
		local pull = exact and 1 or PULL
		if zone.fixed[i] and not exact then pull = 0 end
		zone.x[i] = zone.x[i] + (x - zone.x[i]) * pull
		zone.y[i] = zone.y[i] + (y - zone.y[i]) * pull
		zone.z[i] = zone.z[i] + (z - zone.z[i]) * pull
		self.diag.merged = self.diag.merged + 1
	elseif zone.n >= MAX_NODES then
		return nil
	else
		i, new = zone.n + 1, true
		zone.n = i
		zone.t[i], zone.x[i], zone.y[i], zone.z[i] = kind, x, y, z
		self.diag.recorded = self.diag.recorded + 1
	end
	if exact then zone.fixed[i] = true end
	if not self.guessing then zone.got[i] = true end
	if now then
		zone.at[i] = now
	end
	Save(zone, i)
	self:DataChanged()
	return i, new
end

-- The node that stands at exactly this place (it was put there earlier in this session), or nil.
function A:NodeAt(kind, x, y, z)
	local zone = self.zone
	for i = 1, zone.n do
		if zone.t[i] == kind and abs(zone.x[i] - x) < 10 and abs(zone.y[i] - y) < 10 and abs(zone.z[i] - z) < 10 then
			return i
		end
	end
	return nil
end

-- A better place for a node.
function A:MoveNode(i, x, y, z)
	local zone = self.zone
	zone.x[i], zone.y[i], zone.z[i] = x, y, z
	Save(zone, i)
	self:LiveChanged()
end

-- What stands at this place was taken just now.
function A:MarkTaken(kind, x, y, z, now)
	local i = self:FindNode(kind, x, y, z)
	if i then
		self.zone.at[i] = now
		self:DataChanged()
	end
end

function A:EnsureZone(id)
	if id ~= self.zone.id then
		self:LoadZone(id)
	end
end

function A:RemoveNode(i)
	local zone = self.zone
	local n = zone.n
	if not i or i < 1 or i > n then
		return false
	end
	zone.t[i], zone.x[i], zone.y[i], zone.z[i], zone.at[i] = zone.t[n], zone.x[n], zone.y[n], zone.z[n], zone.at[n]
	zone.fixed[i], zone.got[i] = zone.fixed[n], zone.got[n]
	zone.fixed[n], zone.got[n] = nil, nil
	zone.t[n], zone.x[n], zone.y[n], zone.z[n], zone.at[n] = nil, nil, nil, nil, nil
	zone.n = n - 1
	if i < n then
		Save(zone, i)
	end
	Save(zone, n)
	self:DataChanged()
	return true
end

function A:ClearZone()
	local id, count = self.zone.id, self.zone.n
	if id then
		self.sv.nodes[id] = nil
		self:LoadZone(id)
	end
	return count
end

-- zones, nodes: what the saved variables hold.
function A:Totals()
	local zones, nodes = 0, 0
	for _, chunks in pairs(self.sv.nodes) do
		if type(chunks) == "table" then
			zones = zones + 1
			for _, text in pairs(chunks) do
				if type(text) == "string" then
					nodes = nodes + floor(#text / RECORD)
				end
			end
		end
	end
	return zones, nodes
end

A.loaded.Store = true
