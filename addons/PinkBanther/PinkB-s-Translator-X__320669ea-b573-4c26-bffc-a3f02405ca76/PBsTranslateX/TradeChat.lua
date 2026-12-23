local T = PBsTranslateX

-- After a separately posted item link "WTS 315k" quotes a price. Do not
-- copy an item from chat history (other sellers may be interleaved).
local function groupThousands(value)
	return (value:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end
local function goldAmount(value)
	local digits, unit = value:match("^([%d,.]+)([kmg])$")
	if not digits then
		digits, unit = value:match("^([%d,]+)$"), "g"
	end
	if not digits or #digits > 16 then return end
	local whole, fraction = digits:match("^([%d,]+)%.(%d+)$")
	whole, fraction = whole or digits, fraction or ""
	if whole:find(",", 1, true) then
		local ungrouped = whole:gsub(",", "")
		if not ungrouped:match("^%d+$") then return end
		if groupThousands(ungrouped) ~= whole then return end
		whole = ungrouped
	end
	local places = unit == "k" and 3 or unit == "m" and 6 or 0
	if not whole:match("^%d+$") or #fraction > places then return end
	-- Shift the decimal as text so a fractional k/m never rounds down.
	local amount = (whole .. fraction .. ("0"):rep(places - #fraction)):gsub("^0+", "")
	if amount ~= "" then return groupThousands(amount) end
end

T.ReadGoldAmount = goldAmount

local terms = T.ChatEngine.SlotMap("tradeterm")
local calls = T.ChatEngine.SlotMap("tradecall")
local whispers = {whisper=true, whisp=true, pst=true, pm=true, dm=true, msg=true, ["/w"]=true}
local function contact(text)
	if calls[text] then return calls[text] end
	local method = text:match("^(.-) if interested$") or text:match("^if interested (.+)$")
	local key = (method or text):gsub(" me$", "")
	if whispers[key] then return method and calls["pst if interested"] or calls["pm me"] end
	local offers = text:match("^(%a+) w/? offers?$") or text:match("^(%a+) with offers?$")
	if whispers[offers] then return calls.pmo end
end

-- Consume terms on word boundaries. "no cod" is a delivery restriction, not
-- a negation of the offer. Leave unmatched conditions for the normal reader.
local function conditions(text)
	local result = {}
	text = text:gsub("please$", "pls"):gsub("no lowballs pls$", "no lowballs"):gsub(" if int$", " if interested"):gsub(" if intrested$", " if interested")
	while text ~= "" and #result < 6 do
		local reply = contact(text)
		if reply then
			result[#result+1] = reply
			text = ""
		else
			local first
			for _, pair in ipairs(T.ChatPatterns.slots.tradeterm) do
				local word = pair[1]
				if text == word or text:sub(1, #word + 1) == word .. " " then first = word; break end
			end
			if not first then
				if text == "cod" then first = text else return end
			end
			result[#result+1] = terms[first] or terms["cod pls"]
			text = text:sub(#first + 2)
		end
	end
	if text == "" then return table.concat(result, "。") end
end

local materials = T.ChatEngine.SlotMap("mat")
local aliases = {wax="dreugh wax", roe="perfect roe", alloy="tempering alloy"}
function T.TradeMaterial(name)
	name = aliases[name] or name
	return materials[name] or T.EnglishPatterns.objects.material[name]
end
local function product(name, link)
	if name == "" then return "" end
	local qty, item = name:match("^(%d+) stacks? of (.+)$")
	local stack = qty ~= nil
	if not item then qty, item = name:match("^x?(%d+)x? (.+)$") end
	if not item then item, qty = name:match("^(.+) x(%d+)$") end
	item = item or name
	local label = item == "#" and link or T.TradeMaterial(item)
	if not label or (link and item ~= "#") or (qty and (#qty > 6 or tonumber(qty) == 0)) then return end
	if stack then return label .. "を" .. qty .. "スタック、" end
	return label .. (qty and qty .. "個" or "") .. "を"
end

local units = {
	{"per stack", "1スタック"}, {"a stack", "1スタック"}, {"for all", "まとめて"},
	{"all", "まとめて"}, {"for both", "まとめて"}, {"both", "まとめて"}, {"total", "まとめて"},
	{"each", "1個"}, {"per", "1個"}, {"ea", "1個"},
}
local function quote(text)
	local value, rest = text:match("^([%d.,]+[kmg]?) (.*)$")
	local amount = goldAmount(value or text)
	if not amount then return end
	rest = rest or ""
	for _, pair in ipairs(units) do
		local unit = pair[1]
		if rest == unit or rest:sub(1,#unit+1) == unit .. " " then
			return amount .. "ゴールド", pair[2], rest:sub(#unit + 2)
		end
	end
	return amount .. "ゴールド", "", rest
end

local action = {wts="売ります", wtb="買います", buying="買います", selling="売ります"}
-- Keep the display name, case, colour and item id outside the parser.
local tradeQuestions = {
	["would you trade"]=true, ["would you sell"]=true, ["will you sell"]=true,
	["can you sell"]=true, ["could you sell"]=true,
}
local function peelLink(text)
	local link = text:match("|H%d+:item:[^|]*|h[^|]*|h")
	if not link then return text end
	local a,b = text:find(link, 1, true)
	if a > 8 and text:sub(a-8,a-1):match("^|[cC]%x%x%x%x%x%x$") and text:sub(b+1,b+2) == "|r" then
		a,b = a-8,b+2
		link = text:sub(a,b)
	end
	return text:sub(1,a-1) .. "#" .. text:sub(b+1), link
end

function T.ReadTrade(text)
	if not text:find("^[WwBbSsLlPpCc]") or text:find("#", 1, true) then return end
	local source, link = peelLink(text)
	local wtt = source:find("^[Ww][Tt][Tt] ")
	local second
	if wtt then
		source, second = peelLink(source)
	end
	if source:find("|", 1, true) then return end
	local low = T.Lower(T.Trim(source)):gsub("%s+", " "):gsub(" pls%?$", " pls")
		:gsub("^want to buy ", "buying "):gsub("^want to sell ", "selling ")
	if wtt and second then
		local tail = low:gsub("[.!]+$", ""):match("^wtt # for #%s*(.*)$")
		local note = tail and conditions(tail)
		if note then return link .. "を" .. second .. "と交換希望です" .. (note ~= "" and "。" .. note or "") end
		return
	end
	if link then
		local question, raw, tail = low:gsub("%?$", ""):gsub(" u ", " you "):match("^(.-) # for ([%d.,]+[kmg])(.*)$")
		if tradeQuestions[question] and (tail == " instead" or tail == "") then
			local amount = goldAmount(raw)
			if amount then
				local prefix = tail == "" and "" or "代わりに"
				return prefix .. link .. "を" .. amount .. "ゴールドで譲ってもらえますか", low:find("%?$") and "？" or ""
			end
		end
		local request = low:gsub("^lf ", ""):gsub(" on #", " #"):gsub(" pls$", ""):gsub("%?$", "")
		if request == "price check #" or request == "pc #" then return link .. "の相場を教えてください", "" end
	end
	local op, raw = low:match("^(%a+) (.+)$")
	if not action[op] then return end
	raw = raw:gsub("[.!]+$", ""):gsub(", ", " "):gsub("%. ", " "):gsub(" @ ?(%d)", " %1"):gsub(" / ", " or ")
		:gsub("(%d+) x ", "%1x "):gsub("/ea%f[%A]", " ea"):gsub("/stack%f[%A]", " per stack")
	local name, prices = raw:match("^(.-) ([%d.,]+[kmg]%f[%A].*)$")
	if not name then name, prices = "", raw end
	local item = product(name:gsub(" for$", ""), link)
	if not item or (item == "" and link) then return end
	local amount, unit, rest = quote(prices)
	if not amount then return end

	-- The original shorthand reader owns compact material offers ("3k ea
	-- pst", "2k each COD") and linked items with a simple price.
	if item ~= "" and (op == "wtb" or op == "wts") and not low:find("[@/]") and
		not name:find(" x%d+$") and not name:find(" stack") and not name:find(" for$") then
		if link and name == "#" and unit == "" and (rest == "" or rest == "pst") then
			local compact = prices:match("^([%d.,]+[km])") or amount
			return item .. compact .. "で" .. (op == "wtb" and "買いたいです" or "売りたいです")
				.. (rest == "pst" and "、ささやいてください" or ""), ""
		end
		local legacyUnit = not link and prices:find(" ea ") and name:find("^%d+ ") and (rest == "pst" or rest == "cod")
		local standard = not prices:find("%d%.%d") and not prices:find(" per$")
			and (not prices:find(" per ") or prices:find(" per stack"))
			and (not link or not link:find("[\128-\255]")) and not aliases[name]
		if legacyUnit or (standard and (rest == "" or rest == "pst" or rest == "cod" or rest == "pmo")) then return end
		if rest:find("^or [%d.]+[kmg] for all$") and not prices:match("^%d+%.") then return end
	end
	local price = unit .. amount
	if rest:find("^or %d") and unit == "1個" then
		local total, mode, tail = quote(rest:sub(4))
		if mode ~= "まとめて" then return end
		price, rest = price .. "、まとめてなら" .. total, tail
	end
	local notes = conditions(rest)
	if not notes then return end
	return item .. price .. "で" .. action[op] .. (notes ~= "" and "。" .. notes or "")
end
