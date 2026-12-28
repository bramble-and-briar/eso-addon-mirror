-- PB's Translate X: which engine a line belongs to, and whether to trust the model's answer.
--
-- The rule engine knows the clipped language of the game: "inc ash 20+ ep", "wts x 200k",
-- "gg wp". The model knows sentences. So a line without any of the little words that make a
-- sentence stays with the rules when a whole phrase of theirs matched it, and everything else goes
-- to the model. Since 1.4.0 the model has learnt the call-outs of Cyrodiil as well ("scroll dropped",
-- "3 bars dc"), so a recognised line of two words or more is only kept by the rules when the model
-- is not sure enough. A single word says too little for the model and stays with the rules.

local T = PBsTranslateX
-- DOUBT, CLIPPED: how unsure the model may be about a sentence, and about a clipped line.
-- KNOWN: the same for a clipped line outside Cyrodiil that the rules had recognised.
local Route = { SHORT = 3, DOUBT = -0.95, CLIPPED = -0.45, KNOWN = -0.28 }
T.NeuralRoute = Route

local SENTENCE = {}
for word in ([[i im i'm ive i've ill i'll id i'd you u ur your youre you're we we're us our they them their theyre
they're he hes he's she shes she's his her him it its it's the a an is are am was were be been being do does did dont
don't doesnt doesn't didnt didn't have has had can cant can't could couldnt would wouldnt should shouldnt will wont
won't what whats why how when where who which if because that thats that's this these those there theres there's
anyone someone everyone nobody somebody anybody everybody my me than some so but]]):gmatch("%S+") do SENTENCE[word] = true end

local CALL = { inc = true }		-- single words the model says better, in Cyrodiil only
local TRADE = { wtb = true, wts = true, wtt = true }

local function Words(text)
	local words = {}
	for word in T.Lower(text):gmatch("[a-z0-9']+") do words[#words + 1] = word end
	return words
end

function T.NeuralWants(text, ruleJa, stats)
	stats = stats or {}
	if stats.call then return false end		-- read word by word already, nothing to guess
	local words = Words(text)
	if #words == 0 then return false end
	if T.NeuralUserOther then
		for _, word in ipairs(words) do if T.NeuralUserOther[word] then return false end end
	end
	local known = stats.whole or stats.frame
	if known and TRADE[words[1]] then return false end
	for _, word in ipairs(words) do if SENTENCE[word] then return true end end
	if known then return false end
	if #words > Route.SHORT or (stats.unknown or 0) > 0 then return true end
	if #words == 1 then return (T.cyrodiilPriority and CALL[words[1]]) or false end
	return true
end

-- A clipped line that the rules could read by themselves.
local function Recognised(text, stats)
	return #Words(text) <= Route.SHORT and ((stats or {}).unknown or 0) == 0
end

-- Buying must never be shown as selling, or the other way round.
local function WrongWay(text, ja)
	local lower = " " .. T.Lower(text) .. " "
	local buys = lower:find("%f[a-z0-9]wtb%f[^a-z0-9]") or lower:find("%f[a-z0-9]buying%f[^a-z0-9]") or lower:find("%f[a-z0-9]paying %d")
	local sells = lower:find("%f[a-z0-9]wts%f[^a-z0-9]") or lower:find("%f[a-z0-9]selling%f[^a-z0-9]")
	if buys and not sells then return ja:find("売りま") or ja:find("売りたい") or ja:find("売っていま") end
	if sells and not buys then return ja:find("買いま") or ja:find("買いたい") or ja:find("買い取") end
	-- "anyone selling x? paying 5k each": the asker is the buyer
	if buys and lower:find("%f[a-z0-9]paying %d") then return ja:find("ゴールドで売りま") end
	return false
end

-- Latin words the model may add by itself; any other must come from the line. "nmol" once came
-- back as "nmoll", and a garbled answer tends to repeat a stray letter.
local LATIN = {}
for word in ("dps pvp pve npc ok ui hp pc id"):gmatch("%S+") do LATIN[word] = 9 end

local function Invents(text, ja)
	local left = {}
	for word in T.Lower(text):gmatch("[a-z]+") do left[word] = (left[word] or 0) + 1 end
	for word in T.Lower(ja):gmatch("[a-z]+") do
		local count = left[word] or LATIN[word] or 0
		if count == 0 then return true end
		left[word] = count - 1
	end
	return false
end

local function Clipped(text)
	for _, word in ipairs(Words(text)) do if SENTENCE[word] then return false end end
	return true
end

-- Returns the line to show, whether the model made it, and otherwise why not.
function T.NeuralChoose(text, ruleJa, stats, ja, confidence, missing)
	if not ja or ja == "" then return ruleJa, false, type(confidence) == "string" and confidence or "empty" end
	if missing ~= 0 then return ruleJa, false, "name or number lost" end
	if confidence < Route.DOUBT then return ruleJa, false, string.format("unsure %.2f", confidence) end
	local bar = (T.cyrodiilPriority or not Recognised(text, stats)) and Route.CLIPPED or Route.KNOWN
	if confidence < bar and Clipped(text) then return ruleJa, false, string.format("clipped %.2f", confidence) end
	if WrongWay(text, ja) then return ruleJa, false, "buy or sell" end
	if Invents(text, ja) then return ruleJa, false, "stray letters" end
	return ja, true
end
