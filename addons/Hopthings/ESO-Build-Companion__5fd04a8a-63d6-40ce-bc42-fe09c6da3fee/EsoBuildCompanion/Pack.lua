-- Packing the export so it takes fewer QR codes: compressed (raw DEFLATE, RFC 1951, with the
-- fixed Huffman codes) and written in base 45 (RFC 9285), the 45 characters a QR code stores
-- most compactly. Plain Lua 5.1 arithmetic only: the game's Lua has no bit library.
-- The app's side is frontend/src/sync/unpack.js.

local pack = {}
EsoBuildCompanionPack = pack

local byte, char, concat, floor, min = string.byte, string.char, table.concat, math.floor, math.min

local WINDOW = 32768 -- how far back a repeat may point
local MAX_MATCH = 258
local CHAIN = 48 -- earlier places tried for each repeat
local GOOD = 32 -- a repeat this long is taken without looking for a better one
local FAR = 4096 -- a three-byte repeat from further back costs more than it saves

local LEN_BASE = { 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258 }
local LEN_EXTRA = { 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0 }
local DIST_BASE = { 1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577 }
local DIST_EXTRA = { 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13 }

-- A Huffman code goes out highest bit first, everything else lowest first: turn it round once.
local function reversed(code, bits)
	local r = 0
	for _ = 1, bits do
		r = r * 2 + code % 2
		code = floor(code / 2)
	end
	return r
end

-- The fixed code of each literal and length symbol (0 to 287), ready to write: { bits, count }.
local SYMBOL = {}
for s = 0, 287 do
	local code, bits
	if s < 144 then
		code, bits = 48 + s, 8
	elseif s < 256 then
		code, bits = 400 + s - 144, 9
	elseif s < 280 then
		code, bits = s - 256, 7
	else
		code, bits = 192 + s - 280, 8
	end
	SYMBOL[s] = { reversed(code, bits), bits }
end
local DISTANCE = {}
for d = 0, 29 do
	DISTANCE[d] = reversed(d, 5)
end
-- Which length symbol a repeat of each length uses (an index into LEN_BASE).
local LEN_INDEX = {}
do
	local at = 1
	for length = 3, MAX_MATCH do
		while at < #LEN_BASE and LEN_BASE[at + 1] <= length do
			at = at + 1
		end
		LEN_INDEX[length] = at
	end
end

-- The text as raw DEFLATE: one final block with the fixed Huffman codes.
function pack.Deflate(text)
	local size = #text
	local b = {}
	for i = 1, size do
		b[i] = byte(text, i)
	end

	local out, n = {}, 0
	local hold, held = 0, 0
	local function put(value, count)
		hold = hold + value * 2 ^ held
		held = held + count
		while held >= 8 do
			local low = hold % 256
			n = n + 1
			out[n] = char(low)
			hold = (hold - low) / 256
			held = held - 8
		end
	end
	local function symbol(s)
		local code = SYMBOL[s]
		put(code[1], code[2])
	end

	-- Where each run of three bytes was last seen, and before that.
	local head, prev = {}, {}
	local function remember(i)
		if i + 2 <= size then
			local key = b[i] * 65536 + b[i + 1] * 256 + b[i + 2]
			prev[i] = head[key]
			head[key] = i
		end
	end
	-- The longest repeat of what starts at i: its length and how far back, or 0.
	local function longest(i)
		if i + 2 > size then
			return 0, 0
		end
		local most = min(MAX_MATCH, size - i + 1)
		local best, bestBack = 0, 0
		local from = head[b[i] * 65536 + b[i + 1] * 256 + b[i + 2]]
		local tried = 0
		while from and tried < CHAIN and i - from <= WINDOW do
			local length = 3
			while length < most and b[from + length] == b[i + length] do
				length = length + 1
			end
			if length > best then
				best, bestBack = length, i - from
				if length >= most then
					break
				end
			end
			from = prev[from]
			tried = tried + 1
		end
		if best == 3 and bestBack > FAR then
			return 0, 0
		end
		return best, bestBack
	end

	put(1, 1) -- the last block
	put(1, 2) -- fixed Huffman codes
	local i = 1
	while i <= size do
		local length, back = longest(i)
		remember(i)
		if length >= 3 and length < GOOD and i < size then
			-- A longer repeat may start one byte on: then this byte goes out on its own.
			if longest(i + 1) > length then
				length = 0
			end
		end
		if length >= 3 then
			local index = LEN_INDEX[length]
			symbol(256 + index)
			put(length - LEN_BASE[index], LEN_EXTRA[index])
			local d = #DIST_BASE
			while DIST_BASE[d] > back do
				d = d - 1
			end
			put(DISTANCE[d - 1], 5)
			put(back - DIST_BASE[d], DIST_EXTRA[d])
			for at = i + 1, i + length - 1 do
				remember(at)
			end
			i = i + length
		else
			symbol(b[i])
			i = i + 1
		end
	end
	symbol(256) -- the end of the block
	if held > 0 then
		put(0, 8 - held)
	end
	return concat(out)
end

local ALPHABET = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:"
local DIGIT = {}
for i = 1, #ALPHABET do
	DIGIT[i - 1] = ALPHABET:sub(i, i)
end

-- Bytes as base 45: every two bytes as three characters, a last odd byte as two.
function pack.Base45(bytes)
	local out, n = {}, 0
	local size = #bytes
	for i = 1, size - 1, 2 do
		local v = byte(bytes, i) * 256 + byte(bytes, i + 1)
		n = n + 1
		out[n] = DIGIT[v % 45] .. DIGIT[floor(v / 45) % 45] .. DIGIT[floor(v / 2025)]
	end
	if size % 2 == 1 then
		local v = byte(bytes, size)
		n = n + 1
		out[n] = DIGIT[v % 45] .. DIGIT[floor(v / 45)]
	end
	return concat(out)
end
