-- PB's Translate X: digits and signs that stand for words, and keep names cut down to two letters.
--
-- The model never sees numbers (they travel as markers), so "glade 4 our scroll" would reach it
-- as "glade <number> our scroll". Whether a "4" counts something or says "for" is settled here,
-- from the words on both sides of it. Lists only: nothing in this file guesses from meaning.

local T = PBsTranslateX
local Lower = T.Lower
local function Set(text)
	local set = {}
	for word in text:gmatch("%S+") do set[word] = true end
	return set
end

-- "wait 4 me", "go 4 scroll": words after which 4 is "for" unless something is being counted
local FOR_BEFORE = Set([[go going goin gone went wait waiting waitin w8 thx thanks thank ty tyvm ready time look looking lookin
run running come coming came stay staying fight fighting push pushing good bad great best better group grp raid open here there up sorry
pay paying paid ask asking asked save saving saved use hold holding care scroll camp heals healer siege party gg not much cheap free
work works working play playing fun nice perfect prep prepped head heading leave leaving left calling call vote port build gear set
keep check checking need_ search hunting farming farm hungry luck room is_ ok fine down worth enough voting try trying shoot]])
-- after these it is "for" whatever comes before
local FOR_AFTER = Set([[me my our the a an us u you your ur his her their them him it this that these those everyone everybody someone
anyone real sure free now today tonight fun scroll scrolls emp ap tick good ever life once pvp pve cyro cyrodiil lunch dinner bed work
def defense offense defending attacking sale hammer help backup reinforcements glory honor victory]])
-- after these it counts: "20 ep", "4 min", "4 more"
local COUNTED = Set([[min mins minute minutes sec secs second seconds hr hrs hour hours day days week weeks month months more of ppl people
person man men dps dd tank healer heal heals guy ep dc ad pact covenant dominion red blue yellow vs v x to or k m am pm percent pct left
right down up out at in on and keep stack tier star piece way times time deep dead alive]])
local NUMBER_BEFORE = Set([[lf need needs needed x at of only got have has had last next about like around over under all any another plus
top level lvl rank cp tier phase version update chapter wts wtb wtt sell selling buy buying in every than to by with and or just max min
least most vs v question number day week part group_ first another these those my our their]])
-- "me 2", "u 2", "2 late"
local TOO_AFTER = Set("late many much slow bad easy soon early far fast strong weak hard big small long old tired tanky laggy expensive close good")
local TO_BEFORE = Set([[go going goin come coming came run running ran back have has want wants need needs trying try tryna used got next head
heading headed omw otw port porting move moving able ready how where what nothing something listen talk talking take taking bring bringing send
sending ride riding rode close happy nice time supposed about glad added welcome lets start hard easy way down up over scroll]])
local VERB = Set([[go get be do take hold def defend push hit see play kill find make leave log eat sleep work run port help form win fight wait
say know buy sell use try keep stop come repair siege claim rez heal move flip cap save join burn die lose start talk tell ask give bring
carry stay stack split regroup scout check watch cover clear block attack retake finish level farm grind pvp pve drop pick grab guard
intercept escort protect follow lead respec swap change learn read have it him her them me us you u]])
-- "come 2 ram": after a word of movement 2 is "to" before any single thing
local MOTION = Set("go going goin come coming run running back head heading headed omw otw port porting ride riding move moving")
local THINGS = Set("siege heal heals camp ram treb")     -- "got 2 siege" counts
local COUNTS = Set("need needs got have has bring bringing take taking send want drop place")
local DETERMINER = Set("the my our your ur a an this that their his her all everyone zone")
local WHOLE = {
	w8 = "wait", w8ing = "waiting", w8in = "waiting", b4 = "before", gr8 = "great", m8 = "mate", m8s = "mates", l8r = "later", l8 = "late",
	h8 = "hate", str8 = "straight", n8 = "night", some1 = "someone", any1 = "anyone", every1 = "everyone", no1 = "no one",
	["2day"] = "today", ["2nite"] = "tonight", ["2night"] = "tonight", ["2morrow"] = "tomorrow", ["2moro"] = "tomorrow",
	g1 = "first group", g2 = "second group", g3 = "third group", grp1 = "first group", grp2 = "second group", grp3 = "third group",
	["4ever"] = "forever", ["4get"] = "forget", ["4got"] = "forgot", ["4u"] = "for you", ["4me"] = "for me",
}

-- Letters left out, as people type them in the middle of a fight. Only spellings that are no other word.
local SPELL = {}
for short, full in ([[nt=not dnt=dont dont't=dont rght=right rite=right lft=left knw=know kno=know bck=back fght=fight fghting=fighting figth=fight
hlp=help hv=have hav=have abt=about jst=just cn=can cnt=cant wnt=want frm=from whn=when thn=then tht=that ths=this wht=what whts=whats whr=where
whos=whos gd=good gud=good nxt=next evry=every evryone=everyone evry1=everyone any1=anyone some1=someone sm1=someone sum1=someone no1=nobody
fer=for ded=dead pushin=pushing lockin=locking goin=going comin=coming sayin=saying doin=doing gettin=getting takin=taking runnin=running
fightin=fighting holdin=holding hittin=hitting lookin=looking tryin=trying playin=playing waitin=waiting killin=killing losin=losing winnin=winning
farmin=farming sittin=sitting standin=standing talkin=talking helpin=helping defendin=defending attackin=attacking campin=camping hidin=hiding
nothin=nothing somethin=something evrything=everything theyll=they'll itll=it'll youll=you'll prolly=probably probs=probably prob=probably
defo=definitely ppls=people peeps=people grps=groups grp=group resses=resources]]):gmatch("(%S-)=(%S+)") do SPELL[short] = full end
-- in Cyrodiil only
local THERE = { pk = "ep", hk = "home keep", hks = "home keeps", ["1b"] = "1 bar", ["2b"] = "2 bars", ["3b"] = "3 bars", ["4b"] = "4 bars", ress = "rss", bw = "back wall" }
-- "op" is an outpost in "sej op" and too strong in "so op"
local STRONG = Set("be is are was were so an super too pretty kinda how still really very the_ thats that's its it's im i'm ur youre u r pure just real as")

-- "gm" is good morning everywhere else; in Cyrodiil it is also Fort Glademist.
local PLACE_BEFORE = Set([[at to from near by inc def defend defending push pushing take taking took retake hit hitting hold holding lost lose
losing behind outside inside around under on off in into otw omw port porting head heading headed go going help need needs scroll back flip
flipped flipping then or our their leave leaving run running come coming is towards toward via past thru through save saving check ep dc ad
reds blues yellows red blue yellow for siege repair claim stack form regroup heals heal help camp raid ppl people bodies fight fights lets b4 before]])
local PLACE_AFTER = Set([[then or fd bd front back inner outer wall walls door rss resources farm mine mill lm lumber flagged flags ua under
down inc open is has needs lost clear safe gone empty flip flipped flipping bridge gate milegate unclaimed claimed next first now for camp
siege burning lit first after instead scroll tower rez port keep]])
local GREETED = Set("all everyone everybody guys guy zone friends peeps folks team fam gang yall y'all gamers people ppl pact covenant dominion sir mate bro and")
local TWO_LETTERS = { gm = "glademist" }

local function Split(text)
	local list = {}
	for lead, word in text:gmatch("(%s*)(%S+)") do
		local a, core, z = word:match("^([%(\"]*)(.-)([%.,!%?;:%)\"]*)$")
		list[#list + 1] = { lead = lead, a = a, core = core, z = z, low = Lower(core) }
	end
	return list
end

local function Join(list)
	local out = {}
	for i, w in ipairs(list) do out[i] = w.gone and "" or w.lead .. w.a .. w.core .. w.z end
	return (table.concat(out):gsub("^%s+", ""))
end

-- Is this word (or the words from here on) the name of a keep?
local function Place(list, i)
	local w = list[i]
	local terms = T.NeuralTerms
	return w ~= nil and terms ~= nil and (terms.P[w.low] ~= nil or TWO_LETTERS[w.low] ~= nil) or false
end
local function Named(list, i)
	local w = list[i]
	local terms = T.NeuralTerms
	return w ~= nil and terms ~= nil and (terms.P[w.low] ~= nil or terms.I[w.low] ~= nil) or false
end

-- Cyrodiil only; both engines read the result.
function T.KeepShorthand(text)
	if not T.cyrodiilPriority or not Lower(text):find("%f[a-z0-9]gm%f[^a-z0-9]") or text:find("|", 1, true) then return text end
	local list = Split(text)
	for i, w in ipairs(list) do
		if TWO_LETTERS[w.low] then
			local before, after = list[i - 1], list[i + 1]
			local place
			if before and before.z == "" and (PLACE_BEFORE[before.low] or Place(list, i - 1) or before.low:find("^%d+%+?$")) then place = true
			elseif after and w.z == "" then place = PLACE_AFTER[after.low] and not GREETED[after.low]
			elseif #list == 1 then place = w.z:find("?", 1, true) ~= nil end
			if place then w.core = TWO_LETTERS[w.low] end
		end
	end
	return Join(list)
end

local BE_AFTER = Set("should will would could can cant wont shouldnt must might may gonna gotta to itll theyll ill well youll it'll they'll i'll we'll you'll dont never always")

local function Respell(text)
	local list, changed = Split(text), false
	for i, w in ipairs(list) do
		local prev, after = list[i - 1] and list[i - 1].low or "", list[i + 1]
		local full = SPELL[w.low] or T.cyrodiilPriority and THERE[w.low]
		if w.low == "n" and i > 1 and after and w.z == "" then full = "and"
		elseif w.low == "js" and w.z == "" and not after and (prev == "im" or prev == "i'm" or prev == "just") then full = "just saying"; if prev == "just" then full = "saying" end
		elseif w.low == "b" and i > 1 and after and BE_AFTER[prev] then full = "be"
		elseif w.low == "op" and i > 1 and not Place(list, i - 1) and (after and w.z == "" and (after.low == "group" or after.low == "grp") or STRONG[prev] or not after and prev ~= "the" and prev ~= "at" and prev ~= "our" and prev ~= "this" and prev ~= "that") then full = "overpowered" end
		if full then w.core, w.low, changed = full, full, true end
	end
	return changed and Join(list) or text
end

-- What the model reads instead of the digit or sign.
function T.Neural.Shorthand(text)
	if not text:find("|", 1, true) then text = Respell(text) end
	if not text:find("[248]") and not text:find("<3", 1, true) and not Lower(text):find("%f[a-z]imm?a%f[^a-z]")
		and not Lower(text):find("%a[13]%f[^a-z0-9]") then return text end
	if text:find("|", 1, true) then return text end
	local list = Split(text)
	for i, w in ipairs(list) do
		local before, after = list[i - 1], list[i + 1]
		local prev, nxt = before and before.low or "", after and after.low or ""
		if before and before.z ~= "" then prev = "" end
		if WHOLE[w.low] then w.core = WHOLE[w.low]
		elseif w.core == "<3" then
			if after and w.z == "" and (prev == "i" or prev == "we" or prev == "u" or prev == "you" or prev == "they" or prev == "just") then w.core = "love"
			elseif w.z == "" or not before then w.gone = i > 1 or after ~= nil else w.core = ""; w.lead = "" end
		elseif w.low == "ima" or w.low == "imma" then
			if after then w.core = (VERB[nxt] or nxt:find("^[a-z]+$") and Place(list, i + 1)) and "im gonna" or w.low == "imma" and "im gonna" or "im a" end
		elseif w.core == "4" and w.z == "" and after and (before or FOR_AFTER[nxt]) then
			local counted = COUNTED[nxt] or nxt:find("^%d")
			if FOR_AFTER[nxt] and not (nxt == "good" and prev == "need") then w.core = "for"
			elseif not counted then
				if FOR_BEFORE[prev] and not NUMBER_BEFORE[prev] and not (nxt:find("s$") and not Named(list, i + 1)) then w.core = "for"
				elseif Named(list, i + 1) and not NUMBER_BEFORE[prev] then w.core = "for" end
			end
		elseif w.core == "2" then
			if TOO_AFTER[nxt] and not NUMBER_BEFORE[prev] and w.z == "" then w.core = "too"
			elseif not after and (prev == "me" or prev == "you" or prev == "u" or prev == "us" or prev == "him" or prev == "them") then w.core = "too"
			elseif after and w.z == "" and TO_BEFORE[prev] and (DETERMINER[nxt] or Place(list, i + 1) or VERB[nxt])
				and not (COUNTS[prev] and (THINGS[nxt] or DETERMINER[nxt] and (prev == "have" or prev == "got"))) then w.core = "to"
			elseif after and w.z == "" and MOTION[prev] and nxt:find("^[a-z]+$") and not nxt:find("s$") and not COUNTED[nxt] then w.core = "to" end
		end
	end
	return Join(list)
end

-- The rule engine gets the keep names spelled out as well.
local translate = T.Translate
function T.Translate(text, ...)
	if type(text) == "string" then text = T.KeepShorthand(text) end
	return translate(text, ...)
end
