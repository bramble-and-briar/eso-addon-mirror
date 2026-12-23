-- PB's Translate X neural engine: runs a small English -> Japanese translation model in plain Lua.
--
-- The model is a transformer (see NEURAL.md) trained outside the game and shipped as
-- NeuralData.lua. Its weights are whole numbers between -31 and 31, and what they are
-- multiplied with is rounded to whole numbers between -63 and 63, so one Lua number (53 exact
-- bits) can carry three weights at once: w1 + w2 * 2^17 + w3 * 2^34. One multiplication then
-- does the work of three, and a weight costs a third of a table slot.
--
-- Nothing here blocks the game: every loop calls Tick, which yields from the coroutine once the
-- frame's share of time is used up. NeuralQueue.lua drives the coroutine.

local T = PBsTranslateX
local N = {}
T.Neural = N

local floor, sqrt, exp, byte, sub = math.floor, math.sqrt, math.exp, string.byte, string.sub
local yield = coroutine.yield
local S1, S2 = 2 ^ 17, 2 ^ 34

-- ---- time slicing ---------------------------------------------------------------------
-- cost is counted in packed multiplications; N.budget is refilled by whoever resumes us.
N.budget = math.huge
N.spent = 0
local function Tick(cost)
	local left = N.budget - cost
	N.spent = N.spent + cost
	if left <= 0 then yield(); left = N.budget end
	N.budget = left
end

-- ---- weight text ----------------------------------------------------------------------
-- One character per weight: codes 35..126 without the backslash, value -45..45.
local VALUE = {}
do
	local v = -45
	for code = 35, 126 do
		if code ~= 92 then VALUE[code] = v; v = v + 1 end
	end
end

local function Dot64(x, o, blocks, acc, g0, g1)
	local x1, x2, x3, x4, x5, x6, x7, x8, x9, x10, x11, x12, x13, x14, x15, x16,
		x17, x18, x19, x20, x21, x22, x23, x24, x25, x26, x27, x28, x29, x30, x31, x32,
		x33, x34, x35, x36, x37, x38, x39, x40, x41, x42, x43, x44, x45, x46, x47, x48,
		x49, x50, x51, x52, x53, x54, x55, x56, x57, x58, x59, x60, x61, x62, x63, x64 =
		x[o+1], x[o+2], x[o+3], x[o+4], x[o+5], x[o+6], x[o+7], x[o+8],
		x[o+9], x[o+10], x[o+11], x[o+12], x[o+13], x[o+14], x[o+15], x[o+16],
		x[o+17], x[o+18], x[o+19], x[o+20], x[o+21], x[o+22], x[o+23], x[o+24],
		x[o+25], x[o+26], x[o+27], x[o+28], x[o+29], x[o+30], x[o+31], x[o+32],
		x[o+33], x[o+34], x[o+35], x[o+36], x[o+37], x[o+38], x[o+39], x[o+40],
		x[o+41], x[o+42], x[o+43], x[o+44], x[o+45], x[o+46], x[o+47], x[o+48],
		x[o+49], x[o+50], x[o+51], x[o+52], x[o+53], x[o+54], x[o+55], x[o+56],
		x[o+57], x[o+58], x[o+59], x[o+60], x[o+61], x[o+62], x[o+63], x[o+64]
	for g = g0, g1 do
		local r = blocks[g]
		acc[g] = acc[g] + x1*r[1] + x2*r[2] + x3*r[3] + x4*r[4] + x5*r[5] + x6*r[6] + x7*r[7] + x8*r[8] +
			x9*r[9] + x10*r[10] + x11*r[11] + x12*r[12] + x13*r[13] + x14*r[14] + x15*r[15] + x16*r[16] +
			x17*r[17] + x18*r[18] + x19*r[19] + x20*r[20] + x21*r[21] + x22*r[22] + x23*r[23] + x24*r[24] +
			x25*r[25] + x26*r[26] + x27*r[27] + x28*r[28] + x29*r[29] + x30*r[30] + x31*r[31] + x32*r[32] +
			x33*r[33] + x34*r[34] + x35*r[35] + x36*r[36] + x37*r[37] + x38*r[38] + x39*r[39] + x40*r[40] +
			x41*r[41] + x42*r[42] + x43*r[43] + x44*r[44] + x45*r[45] + x46*r[46] + x47*r[47] + x48*r[48] +
			x49*r[49] + x50*r[50] + x51*r[51] + x52*r[52] + x53*r[53] + x54*r[54] + x55*r[55] + x56*r[56] +
			x57*r[57] + x58*r[58] + x59*r[59] + x60*r[60] + x61*r[61] + x62*r[62] + x63*r[63] + x64*r[64]
	end
end

-- 64 characters into 64 places of an existing table: no table is made only to be thrown away.
local function Low(r, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24, a25, a26, a27, a28, a29, a30, a31, a32, a33, a34, a35, a36, a37, a38, a39, a40, a41, a42, a43, a44, a45, a46, a47, a48, a49, a50, a51, a52, a53, a54, a55, a56, a57, a58, a59, a60, a61, a62, a63, a64)
	r[1] = VALUE[a1]; r[2] = VALUE[a2]; r[3] = VALUE[a3]; r[4] = VALUE[a4]
	r[5] = VALUE[a5]; r[6] = VALUE[a6]; r[7] = VALUE[a7]; r[8] = VALUE[a8]
	r[9] = VALUE[a9]; r[10] = VALUE[a10]; r[11] = VALUE[a11]; r[12] = VALUE[a12]
	r[13] = VALUE[a13]; r[14] = VALUE[a14]; r[15] = VALUE[a15]; r[16] = VALUE[a16]
	r[17] = VALUE[a17]; r[18] = VALUE[a18]; r[19] = VALUE[a19]; r[20] = VALUE[a20]
	r[21] = VALUE[a21]; r[22] = VALUE[a22]; r[23] = VALUE[a23]; r[24] = VALUE[a24]
	r[25] = VALUE[a25]; r[26] = VALUE[a26]; r[27] = VALUE[a27]; r[28] = VALUE[a28]
	r[29] = VALUE[a29]; r[30] = VALUE[a30]; r[31] = VALUE[a31]; r[32] = VALUE[a32]
	r[33] = VALUE[a33]; r[34] = VALUE[a34]; r[35] = VALUE[a35]; r[36] = VALUE[a36]
	r[37] = VALUE[a37]; r[38] = VALUE[a38]; r[39] = VALUE[a39]; r[40] = VALUE[a40]
	r[41] = VALUE[a41]; r[42] = VALUE[a42]; r[43] = VALUE[a43]; r[44] = VALUE[a44]
	r[45] = VALUE[a45]; r[46] = VALUE[a46]; r[47] = VALUE[a47]; r[48] = VALUE[a48]
	r[49] = VALUE[a49]; r[50] = VALUE[a50]; r[51] = VALUE[a51]; r[52] = VALUE[a52]
	r[53] = VALUE[a53]; r[54] = VALUE[a54]; r[55] = VALUE[a55]; r[56] = VALUE[a56]
	r[57] = VALUE[a57]; r[58] = VALUE[a58]; r[59] = VALUE[a59]; r[60] = VALUE[a60]
	r[61] = VALUE[a61]; r[62] = VALUE[a62]; r[63] = VALUE[a63]; r[64] = VALUE[a64]
end
local function High(r, scale, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24, a25, a26, a27, a28, a29, a30, a31, a32, a33, a34, a35, a36, a37, a38, a39, a40, a41, a42, a43, a44, a45, a46, a47, a48, a49, a50, a51, a52, a53, a54, a55, a56, a57, a58, a59, a60, a61, a62, a63, a64)
	r[1] = r[1] + VALUE[a1] * scale; r[2] = r[2] + VALUE[a2] * scale; r[3] = r[3] + VALUE[a3] * scale; r[4] = r[4] + VALUE[a4] * scale
	r[5] = r[5] + VALUE[a5] * scale; r[6] = r[6] + VALUE[a6] * scale; r[7] = r[7] + VALUE[a7] * scale; r[8] = r[8] + VALUE[a8] * scale
	r[9] = r[9] + VALUE[a9] * scale; r[10] = r[10] + VALUE[a10] * scale; r[11] = r[11] + VALUE[a11] * scale; r[12] = r[12] + VALUE[a12] * scale
	r[13] = r[13] + VALUE[a13] * scale; r[14] = r[14] + VALUE[a14] * scale; r[15] = r[15] + VALUE[a15] * scale; r[16] = r[16] + VALUE[a16] * scale
	r[17] = r[17] + VALUE[a17] * scale; r[18] = r[18] + VALUE[a18] * scale; r[19] = r[19] + VALUE[a19] * scale; r[20] = r[20] + VALUE[a20] * scale
	r[21] = r[21] + VALUE[a21] * scale; r[22] = r[22] + VALUE[a22] * scale; r[23] = r[23] + VALUE[a23] * scale; r[24] = r[24] + VALUE[a24] * scale
	r[25] = r[25] + VALUE[a25] * scale; r[26] = r[26] + VALUE[a26] * scale; r[27] = r[27] + VALUE[a27] * scale; r[28] = r[28] + VALUE[a28] * scale
	r[29] = r[29] + VALUE[a29] * scale; r[30] = r[30] + VALUE[a30] * scale; r[31] = r[31] + VALUE[a31] * scale; r[32] = r[32] + VALUE[a32] * scale
	r[33] = r[33] + VALUE[a33] * scale; r[34] = r[34] + VALUE[a34] * scale; r[35] = r[35] + VALUE[a35] * scale; r[36] = r[36] + VALUE[a36] * scale
	r[37] = r[37] + VALUE[a37] * scale; r[38] = r[38] + VALUE[a38] * scale; r[39] = r[39] + VALUE[a39] * scale; r[40] = r[40] + VALUE[a40] * scale
	r[41] = r[41] + VALUE[a41] * scale; r[42] = r[42] + VALUE[a42] * scale; r[43] = r[43] + VALUE[a43] * scale; r[44] = r[44] + VALUE[a44] * scale
	r[45] = r[45] + VALUE[a45] * scale; r[46] = r[46] + VALUE[a46] * scale; r[47] = r[47] + VALUE[a47] * scale; r[48] = r[48] + VALUE[a48] * scale
	r[49] = r[49] + VALUE[a49] * scale; r[50] = r[50] + VALUE[a50] * scale; r[51] = r[51] + VALUE[a51] * scale; r[52] = r[52] + VALUE[a52] * scale
	r[53] = r[53] + VALUE[a53] * scale; r[54] = r[54] + VALUE[a54] * scale; r[55] = r[55] + VALUE[a55] * scale; r[56] = r[56] + VALUE[a56] * scale
	r[57] = r[57] + VALUE[a57] * scale; r[58] = r[58] + VALUE[a58] * scale; r[59] = r[59] + VALUE[a59] * scale; r[60] = r[60] + VALUE[a60] * scale
	r[61] = r[61] + VALUE[a61] * scale; r[62] = r[62] + VALUE[a62] * scale; r[63] = r[63] + VALUE[a63] * scale; r[64] = r[64] + VALUE[a64] * scale
end
local function Scaled(r, o, s, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23, a24, a25, a26, a27, a28, a29, a30, a31, a32, a33, a34, a35, a36, a37, a38, a39, a40, a41, a42, a43, a44, a45, a46, a47, a48, a49, a50, a51, a52, a53, a54, a55, a56, a57, a58, a59, a60, a61, a62, a63, a64)
	r[o + 1] = VALUE[a1] * s; r[o + 2] = VALUE[a2] * s; r[o + 3] = VALUE[a3] * s; r[o + 4] = VALUE[a4] * s
	r[o + 5] = VALUE[a5] * s; r[o + 6] = VALUE[a6] * s; r[o + 7] = VALUE[a7] * s; r[o + 8] = VALUE[a8] * s
	r[o + 9] = VALUE[a9] * s; r[o + 10] = VALUE[a10] * s; r[o + 11] = VALUE[a11] * s; r[o + 12] = VALUE[a12] * s
	r[o + 13] = VALUE[a13] * s; r[o + 14] = VALUE[a14] * s; r[o + 15] = VALUE[a15] * s; r[o + 16] = VALUE[a16] * s
	r[o + 17] = VALUE[a17] * s; r[o + 18] = VALUE[a18] * s; r[o + 19] = VALUE[a19] * s; r[o + 20] = VALUE[a20] * s
	r[o + 21] = VALUE[a21] * s; r[o + 22] = VALUE[a22] * s; r[o + 23] = VALUE[a23] * s; r[o + 24] = VALUE[a24] * s
	r[o + 25] = VALUE[a25] * s; r[o + 26] = VALUE[a26] * s; r[o + 27] = VALUE[a27] * s; r[o + 28] = VALUE[a28] * s
	r[o + 29] = VALUE[a29] * s; r[o + 30] = VALUE[a30] * s; r[o + 31] = VALUE[a31] * s; r[o + 32] = VALUE[a32] * s
	r[o + 33] = VALUE[a33] * s; r[o + 34] = VALUE[a34] * s; r[o + 35] = VALUE[a35] * s; r[o + 36] = VALUE[a36] * s
	r[o + 37] = VALUE[a37] * s; r[o + 38] = VALUE[a38] * s; r[o + 39] = VALUE[a39] * s; r[o + 40] = VALUE[a40] * s
	r[o + 41] = VALUE[a41] * s; r[o + 42] = VALUE[a42] * s; r[o + 43] = VALUE[a43] * s; r[o + 44] = VALUE[a44] * s
	r[o + 45] = VALUE[a45] * s; r[o + 46] = VALUE[a46] * s; r[o + 47] = VALUE[a47] * s; r[o + 48] = VALUE[a48] * s
	r[o + 49] = VALUE[a49] * s; r[o + 50] = VALUE[a50] * s; r[o + 51] = VALUE[a51] * s; r[o + 52] = VALUE[a52] * s
	r[o + 53] = VALUE[a53] * s; r[o + 54] = VALUE[a54] * s; r[o + 55] = VALUE[a55] * s; r[o + 56] = VALUE[a56] * s
	r[o + 57] = VALUE[a57] * s; r[o + 58] = VALUE[a58] * s; r[o + 59] = VALUE[a59] * s; r[o + 60] = VALUE[a60] * s
	r[o + 61] = VALUE[a61] * s; r[o + 62] = VALUE[a62] * s; r[o + 63] = VALUE[a63] * s; r[o + 64] = VALUE[a64] * s
end

-- ---- layers ---------------------------------------------------------------------------
-- A matrix is { i = inputs, o = outputs, g = groups of three rows, s = row scales, b = bias,
-- [1..i/64] = blocks }, each block holding g tables of 64 packed weights.
local ZERO = string.rep("\0", 192)
-- `m`: a matrix of the same size whose tables are filled again. `keep`: the text is needed later.
local function Unpack(spec, text, m, keep)
	local inputs, groups, per = spec.i, spec.o / 3, spec.per
	local blocks = inputs / 64
	if not m then
		m = { i = inputs, o = spec.o, g = groups }
		for block = 1, blocks do m[block] = {} end
	end
	m.s, m.b = spec.s, spec.b
	for g = 1, groups do
		local which = floor((g - 1) / per) + 1       -- row-major text, cut into pieces of whole row triples
		local piece, at = text[which], ((g - 1) % per) * 3 * inputs
		for block = 1, blocks do
			local o, r = at + (block - 1) * 64, m[block][g]
			if not r then r = { byte(ZERO, 1, 64) }; m[block][g] = r end
			Low(r, byte(piece, o + 1, o + 64))
			High(r, S1, byte(piece, o + inputs + 1, o + inputs + 64))
			High(r, S2, byte(piece, o + 2 * inputs + 1, o + 2 * inputs + 64))
		end
		if not keep and g % per == 0 then text[which] = "" end   -- read: let go of it
		Tick(inputs * 3)
	end
	return m
end

local ACC, XQ = {}, {}
-- y = W x + b
local function Linear(m, x, y)
	local inputs, groups = m.i, m.g
	local top = 0
	for j = 1, inputs do
		local v = x[j]
		if v > top then top = v elseif -v > top then top = -v end
	end
	if top < 1e-9 then top = 1e-9 end
	local a = top / 63
	local inv = 1 / a
	local xq, acc = XQ, ACC
	for j = 1, inputs do xq[j] = floor(x[j] * inv + 0.5) end
	for g = 1, groups do acc[g] = 0 end
	for block = 1, inputs / 64 do
		local offset, blocks = (block - 1) * 64, m[block]
		for g0 = 1, groups, 64 do
			local g1 = g0 + 63
			if g1 > groups then g1 = groups end
			Dot64(xq, offset, blocks, acc, g0, g1)
			Tick((g1 - g0 + 1) * 64)
		end
	end
	local s, b, row = m.s, m.b, 0
	for g = 1, groups do
		local v = acc[g]
		local hi = floor(v / S2 + 0.5)
		v = v - hi * S2
		local mid = floor(v / S1 + 0.5)
		y[row + 1] = (v - mid * S1) * s[row + 1] * a + b[row + 1]
		y[row + 2] = mid * s[row + 2] * a + b[row + 2]
		y[row + 3] = hi * s[row + 3] * a + b[row + 3]
		row = row + 3
	end
	return y
end

local function Norm(n, x, y)
	local d = #n.w
	local mean = 0
	for j = 1, d do mean = mean + x[j] end
	mean = mean / d
	local var = 0
	for j = 1, d do local v = x[j] - mean; var = var + v * v end
	local k = 1 / sqrt(var / d + 1e-5)
	local w, b = n.w, n.b
	for j = 1, d do y[j] = (x[j] - mean) * k * w[j] + b[j] end
	return y
end

-- Vectors of the line being translated. They are lent out and all taken back when the next line
-- starts, so a busy chat does not leave megabytes behind for the collector.
local vectors, lent = {}, 0
local function Vector()
	lent = lent + 1
	local v = vectors[lent]
	if not v then v = { byte(ZERO, 1, 192) }; vectors[lent] = v end
	return v
end
N.KEEP = 260                                -- vectors kept between lines (about 3 KB each)
function N.TakeBack()
	lent = 0
	for i = #vectors, N.KEEP + 1, -1 do vectors[i] = nil end
end

-- Attention of one query over n keys; heads are slices of the vectors.
local WEIGHT = {}
local function Attend(q, keys, values, n, heads, d, out)
	local size = d / heads
	local scale = 1 / sqrt(size)
	local weight = WEIGHT
	for h = 0, heads - 1 do
		local from, to = h * size + 1, h * size + size
		local top = -math.huge
		for i = 1, n do
			local k, s = keys[i], 0
			for j = from, to, 4 do
				s = s + q[j] * k[j] + q[j + 1] * k[j + 1] + q[j + 2] * k[j + 2] + q[j + 3] * k[j + 3]
			end
			s = s * scale
			weight[i] = s
			if s > top then top = s end
		end
		local sum = 0
		for i = 1, n do local e = exp(weight[i] - top); weight[i] = e; sum = sum + e end
		for j = from, to do out[j] = 0 end
		for i = 1, n do
			local w = weight[i] / sum
			if w > 1e-4 then
				local v = values[i]
				for j = from, to, 4 do
					out[j] = out[j] + w * v[j]
					out[j + 1] = out[j + 1] + w * v[j + 1]
					out[j + 2] = out[j + 2] + w * v[j + 2]
					out[j + 3] = out[j + 3] + w * v[j + 3]
				end
			end
		end
	end
	Tick(n * d * 2)
	return out
end

local function Add(x, y, d) for j = 1, d do x[j] = x[j] + y[j] end end

local function FeedForward(layer, y, hidden, out)
	Linear(layer.f1, y, hidden)
	for j = 1, layer.f1.o do if hidden[j] < 0 then hidden[j] = 0 end end
	return Linear(layer.f2, hidden, out)
end

-- ---- loading --------------------------------------------------------------------------
-- The console gives all add-ons together one pool of memory, and the game goes down when it is
-- used up. So the model asks how much is left before it unpacks, and while it does.
N.NEED = 22                                 -- MB that must be free before loading: 12 for the model and its work, 10 to spare
N.SPARE = 10                                -- MB that must stay free afterwards
function N.Pool()
	if type(GetTotalUserAddOnMemoryPoolUsageMB) ~= "function" or type(GetTotalUserAddOnMemoryPoolCapacityMB) ~= "function" then return nil end
	local ok, used, all = pcall(function() return GetTotalUserAddOnMemoryPoolUsageMB(), GetTotalUserAddOnMemoryPoolCapacityMB() end)
	if ok and type(used) == "number" and type(all) == "number" and all > 0 then return used, all end
	return nil
end
function N.Free()
	local used, all = N.Pool()
	return used and all - used or math.huge
end

function N.Available()
	local data, text = T.NeuralData, T.NeuralVocabText
	return data ~= nil and data.parts == data.expect and (T.NeuralVocab ~= nil or text ~= nil and text.parts == text.expect)
end

-- An unpacked weight takes more than five times the room of its character. The encoder is two
-- thirds of the weights but runs only once per line, one layer after the other, so its layers stay
-- text and take turns in one set of tables. The decoder needs all its layers at every word.
local ENCODER = { "aq", "ak", "av", "ao", "f1", "f2" }
local DECODER = { "aq", "ak", "av", "ao", "cq", "ck", "cv", "co", "f1", "f2" }
local open = {}
local function Open(layer)
	for _, name in ipairs(ENCODER) do open[name] = Unpack(layer[name].spec, layer[name].text, open[name], true) end
	return open
end

-- Lets go of everything the model holds. It cannot be loaded again before the next /reloadui.
function N.Drop(why)
	N.model, T.NeuralData, T.NeuralVocab, T.NeuralVocabText = nil, nil, nil, nil
	N.dropped = why
	vectors, lent, open, N.choices = {}, 0, {}, nil
	pcall(collectgarbage, "collect")
end

local function Collect() pcall(collectgarbage, "step", 200) end
local function Stage(name) if N.onStage then pcall(N.onStage, name) end end

-- Turns the decoder's text into tables, a slice at a time, then lets go of that text.
function N.Load()
	if N.model then return N.model end
	local data = T.NeuralData
	if not data then return nil end
	-- Three products share one number, which needs all 53 bits of a double.
	local wide = 65535 + 65534 * 2 ^ 17 + 65533 * 2 ^ 34
	if wide + 1 == wide or (wide - floor(wide / 2 ^ 34) * 2 ^ 34) % 2 ^ 17 ~= 65535 then
		T.NeuralData = nil
		error("numbers are not double precision here")
	end
	local function Mats(prefix, names, unpacked)
		local out = {}
		for _, name in ipairs(names) do
			local spec, text = data.matrix[prefix .. name], data.text[prefix .. name]
			out[name] = unpacked and Unpack(spec, text) or { spec = spec, text = text }
			data.text[prefix .. name], data.matrix[prefix .. name] = nil, nil
			Collect()
			if N.Free() < N.SPARE then
				N.Drop("add-on memory ran low while loading")
				error("add-on memory ran low while loading")
			end
			if N.budget ~= math.huge then yield() end   -- let the queue look at the clock
		end
		for name, norm in pairs(data.norm[prefix]) do out[name] = norm end
		return out
	end
	local model = { cfg = data.cfg, enc = {}, dec = {}, en = data.norm[""].en, dn = data.norm[""].dn, bias = data.bias,
		sp = data.sp, tp = data.tp, se = data.text.se, te = data.text.te, ses = data.ses, tes = data.tes }
	Stage("encoder")
	for i = 1, data.cfg.ne do model.enc[i] = Mats("e" .. i, ENCODER) end
	Stage("decoder")
	for i = 1, data.cfg.nd do model.dec[i] = Mats("d" .. i, DECODER, true) end
	N.model, T.NeuralData = model, nil
	return model
end

-- Row `id` (from 0) of an embedding table, times its scale.
local function Row(model, which, id, factor, row)
	local d, per = model.cfg.d, model.cfg.per
	local piece = model[which][floor(id / per) + 1]
	local o = (id % per) * d
	local s = model[which .. "s"][id + 1] * factor
	for from = 1, d, 64 do
		Scaled(row, from - 1, s, byte(piece, o + from, o + from + 63))
	end
	Tick(d)
	return row
end

-- ---- encoder --------------------------------------------------------------------------
local Y, O, HIDDEN, Q1 = {}, {}, {}, {}     -- scratch, overwritten at every use
function N.Encode(model, ids)
	local d, heads = model.cfg.d, model.cfg.h
	local n, root = #ids, sqrt(d)
	local x = {}
	for i = 1, n do
		local row, pos = Row(model, "se", ids[i], root, Vector()), model.sp[i]
		for j = 1, d do row[j] = row[j] + pos[j] end
		x[i] = row
	end
	local y, o, hidden = Y, O, HIDDEN
	local q, k, v = {}, {}, {}
	for i = 1, n do q[i], k[i], v[i] = Vector(), Vector(), Vector() end
	for _, packed in ipairs(model.enc) do
		local layer = Open(packed)
		for i = 1, n do
			Norm(packed.n1, x[i], y)
			Linear(layer.aq, y, q[i]); Linear(layer.ak, y, k[i]); Linear(layer.av, y, v[i])
		end
		for i = 1, n do
			Attend(q[i], k, v, n, heads, d, o)
			Add(x[i], Linear(layer.ao, o, y), d)
		end
		for i = 1, n do
			Norm(packed.n2, x[i], y)
			Add(x[i], FeedForward(layer, y, hidden, o), d)
		end
	end
	for i = 1, n do Norm(model.en, x[i], x[i]) end
	-- the decoder asks for the same keys and values at every step
	local memory = { n = n }
	for l, layer in ipairs(model.dec) do
		local k, v = {}, {}
		for i = 1, n do k[i], v[i] = Linear(layer.ck, x[i], Vector()), Linear(layer.cv, x[i], Vector()) end
		memory[l] = { k = k, v = v }
	end
	return memory
end

-- One decoder step: token `id` at position `t` (from 1); `state` holds the earlier keys/values.
local X = {}
function N.Step(model, memory, state, id, t)
	local d, heads = model.cfg.d, model.cfg.h
	local x, pos = Row(model, "te", id, sqrt(d), X), model.tp[t]
	for j = 1, d do x[j] = x[j] + pos[j] end
	local y, o, hidden = Y, O, HIDDEN
	for l, layer in ipairs(model.dec) do
		local s = state[l]
		if not s then s = { k = {}, v = {} }; state[l] = s end
		Norm(layer.n1, x, y)
		s.k[t], s.v[t] = Linear(layer.ak, y, Vector()), Linear(layer.av, y, Vector())
		Attend(Linear(layer.aq, y, Q1), s.k, s.v, t, heads, d, o)
		Add(x, Linear(layer.ao, o, y), d)
		Norm(layer.n2, x, y)
		Attend(Linear(layer.cq, y, Q1), memory[l].k, memory[l].v, memory.n, heads, d, o)
		Add(x, Linear(layer.co, o, y), d)
		Norm(layer.n3, x, y)
		Add(x, FeedForward(layer, y, hidden, o), d)
	end
	return Norm(model.dn, x, x)
end

-- The output words worth scoring for this sentence, packed like a weight matrix.
function N.Candidates(model, list)
	local d, per = model.cfg.d, model.cfg.per
	local blocks = d / 64
	local m = N.choices                      -- the previous line's tables, used again
	if not m then
		m = { i = d, s = {}, b = {} }
		for block = 1, blocks do m[block] = {} end
		N.choices = m
	end
	m.ids = list
	while #list % 3 ~= 0 do list[#list + 1] = list[1] end
	m.o, m.g = #list, #list / 3
	local pieces, offsets = {}, {}
	for g = 1, m.g do
		for r = 1, 3 do
			local id = list[(g - 1) * 3 + r]
			pieces[r], offsets[r] = model.te[floor(id / per) + 1], (id % per) * d
			m.s[(g - 1) * 3 + r], m.b[(g - 1) * 3 + r] = model.tes[id + 1], model.bias[id + 1]
		end
		for block = 1, blocks do
			local o = (block - 1) * 64
			local r = m[block][g]
			if not r then r = { byte(ZERO, 1, 64) }; m[block][g] = r end
			Low(r, byte(pieces[1], offsets[1] + o + 1, offsets[1] + o + 64))
			High(r, S1, byte(pieces[2], offsets[2] + o + 1, offsets[2] + o + 64))
			High(r, S2, byte(pieces[3], offsets[3] + o + 1, offsets[3] + o + 64))
		end
		Tick(d * 3)
	end
	return m
end

N.Linear, N.Tick, N.Stage = Linear, Tick, Stage
