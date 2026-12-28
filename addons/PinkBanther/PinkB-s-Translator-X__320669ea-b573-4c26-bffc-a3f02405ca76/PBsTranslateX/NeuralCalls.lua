-- PB's Translate X: the telegram style of the Cyrodiil zone chat.
--
-- "Brin fd", "5 dc Lessy lumber", "Inner door chal 60", "Nik g": names, numbers and a handful of
-- code words in any order, with nothing between them that would make a sentence. Real chat is
-- mostly this, and a model has to guess at every one of them. Here each word is sorted into who,
-- how many, where, which part and what is going on, and the line is said from those. One word that
-- fits nowhere and the whole line is left to the others: this file never translates half a line.

local T = PBsTranslateX
local Lower = T.Lower
local C = {}
T.NeuralCalls = C

local function Map(text)
	local map, longest = {}, 1
	for key, value in text:gmatch("([^\n=]+)=([^\n]+)") do
		for word in key:gmatch("[^|]+") do
			map[word] = value
			longest = math.max(longest, select(2, word:gsub(" ", " ")) + 1)
		end
	end
	return map, longest
end

local FACTION = Map([[
ad|dominion|aldmeri=ドミニオン
dc|covenant|daggerfall=カバナント
ep|pk|pact|ebonheart=パクト
red|reds=赤
blue|blues=青
yellow|yellows=黄
enemy|enemies=敵]])
local SIDE = { ad = 1, dominion = 1, aldmeri = 1, yellow = 1, yellows = 1, ep = 2, pk = 2, pact = 2, ebonheart = 2, red = 2, reds = 2,
	dc = 3, covenant = 3, daggerfall = 3, blue = 3, blues = 3 }
local BAND = Map([[
zerg|zergs=大集団
raid|raids=レイド
group|grp|groups=集団
small group|small grp|small groups|smallman|small man|smallscale|smallscale group=小集団
big group|big grp|large group|big zerg|huge zerg|full raid=大集団
ball group|ballgroup|ball groups|ballgroups|ball grp|ball=密集集団
server|whole server|full server=全軍
emp|emperor=皇帝]])
local PART = Map([[
rss|ress|res|resource|resources|rez side=資源
farm|farms|crop=農場
mine|mines=鉱山
lumber|mill|lm|lumbermill|lumber mill|lumberyard=製材所
fd|front door|front|frontdoor|front gate|main door|main gate|main=正門
bd|back door|backdoor=裏門
door|doors|gate=門
inner|inner wall|inner keep=内壁
inner door|inner doors|id|ifd|inner fd|inner front door=内門
outer|outer wall|outers=外壁
wall|walls=壁
bw|back wall|backwall=裏の壁
side wall=横の壁
north wall|n wall=北の壁
south wall|s wall=南の壁
east wall|e wall=東の壁
west wall|w wall=西の壁
farm wall|farm side wall|farm side=農場側の壁
mine wall|mine side wall|mine side=鉱山側の壁
lumber wall|lumber side wall|lumber side|lm wall|lm side|mill wall|mill side=製材所側の壁
front wall=正面の壁
bridge=橋
milegate|mg|mile gate=マイルゲート
tower=塔
postern|side door=通用口
courtyard|cy=中庭
upstairs|top floor|2nd floor=上の階
downstairs=下の階
roof=屋上
flag|flags=旗]])
local BREAKS = Map("門|正門|裏門|内門|外壁|内壁|壁|裏の壁|横の壁|正面の壁|北の壁|南の壁|東の壁|西の壁|農場側の壁|鉱山側の壁|製材所側の壁=1")
local COUNT = Map([[
couple|a couple|couple of|a couple of=2、3人
few|a few=数人
lots|lots of|lot|a lot|a lot of|alot|alot of|many|tons|tons of|bunch|a bunch|a bunch of|loads|loads of=大勢
all|whole|entire=全員
one=1人
two=2人
three=3人
solo|lone=1人]])
-- what is going on at a place: said of the place itself
local STATE = Map([[
ua|under attack|lit|lit up|getting hit|being hit|being attacked|getting attacked|flagged|flagging|under siege|getting sieged|being sieged=@が攻撃されています
g|good|well|is well|gucci|fine|ok|okay|clear|cleared|safe|secure|secured|all good|all clear|is good|is clear|is safe|looks good=@は大丈夫です
911|sos|help|mayday|help now|help asap|help pls|help please|pls help|needs help|need help|needs bodies|need bodies|needs people|need people|needs ppl|need ppl|needs def|need def|needs defense|need defense|needs defenders|need defenders|need backup|needs backup|need reinforcements|urgent|emergency=@に至急応援をお願いします
asap|now|quick|hurry|rn=@に急いで来てください
gone|lost|fell|fallen|taken|flipped|down|dead|ded|is gone|we lost|is lost=@を取られました
goner|a goner|is a goner|done|cooked|toast|finished|going down|falling|about to fall|about to flip|flipping|gonna fall=@はもうすぐ落ちます
locked|is locked|locked down|locked out=@が封鎖されました
locking|lockin|is locking|locking down|about to lock|getting locked|gonna lock=@が封鎖されそうです
soon=@がもうすぐ攻撃されます
empty|is empty|unguarded|undefended=@はがら空きです
inc|incoming=@に敵が来ます
open=@が開いています
unclaimed|not claimed=@は未占有です
retaken|is back|back up=@を取り返しました
quiet|dead quiet|nothing=@に敵はいません
repaired|fixed|is repaired|is fixed=@を修理しました
needs repair|needs repairs|need repair|needs repairing|need repairs=@は修理が必要です
needs siege|need siege=@に攻城兵器が必要です
needs heals|needs healers|need heals|need healers|needs healer=@にヒーラーが必要です
pull up|on me|come|everyone|everybody|all ad|all hands=@に来てください
ours|is ours=@は味方の砦です
siege|sieges|siege up|siege set|siege down=@が攻城兵器で攻撃されています
cutting|being cut|being cut off|getting cut|getting cut off|about to be cut|about to be cut off|about to get cut=@に移動できなくなりそうです
cut|cut off|is cut|is cut off|got cut|got cut off=@に移動できなくなりました]])
-- the same words said of a part that can break
local PARTSTATE = Map([[
down|broken|busted|breached|open|gone|dead|popped|is down|opened=@が破られました
going down|breaking|almost down|about to break|nearly down|almost gone|falling|low|is low=@がもうすぐ破られます
up|is up|holding|still up=@はまだ無事です]])
-- a milegate and a bridge are broken and mended, never taken
local SPANSTATE = Map([[
down|broken|busted|destroyed|gone|is down|is broken|out|is out=@が壊されました
up|is up|fixed|repaired|is fixed|is repaired|back up|is back up=@は通れます]])
-- what someone is doing there
local DOING = Map([[
hitting|attacking|sieging|seiging|pushing|on|zerging|hit|hits=@を攻めています
going|going to|going for|going after|heading|heading to|headed to|headed|moving to|moving on|omw to|otw to|running to|coming to|marching on|port to|porting|porting to|to=@に向かっています
at|in|inside|camping|holding|sitting at|sitting in|all over|everywhere=@にいます
around|near|by|close to=@の近くにいます
outside|outside of=@の外にいます
behind=@の裏にいます
farming=@で狩りをしています
cutting|cutting off|trying to cut|trying to cut off=@を孤立させようとしています
took|taking|got|have|has|flipped|flipping|capping|capped=@を取っています
leaving|left=@から離れています
from|coming from|came from|inc from=@から来ます
inc|incoming|inc to|inc at=@に来ます
stacked at|stacking at|stacked|stacking=@に集まっています]])
local DONE = { took = "@を取りました", capped = "@を取りました", flipped = "@を取りました", left = "@から離れました" }
-- a call to do something; "@" is the place
local ORDER = Map([[
defend|def|defense|hold|save|protect|defending|defend at=@を防衛してください
hit|attack|siege|push|assault=@を攻めてください
take|get|grab|cap|flip|retake|get back|take back=@を取ってください
back to|return to|go back to|get back to=@に戻ってください
fall back to|fall back|fall bck to|fall bck|retreat to|pull back to=@まで後退してください
go|go to|lets go|lets go to|get to|move to|come to|head to|port to|port|ride to|rally at|rally|regroup at|regroup|stack|stack at|stack on|everyone to|all to|everyone|bodies to|to=@に来てください
check|scout|watch|eyes on|keep an eye on|look at|someone check|can someone check=@を確認してください
repair|fix|patch|repairs=@を修理してください
leave|forget|skip|ignore|drop=@は放っておきましょう
dont lose|do not lose=@を取られないでください
stay at|stay|stay in|hold at|wait at=@にとどまってください
help|help at|help on|sos=@に応援をお願いします]])
-- the speaker about themselves
local SELF = Map([[
omw|omw to|otw|otw to|on my way|on my way to|heading to|headed to|im omw|im omw to|porting to|porting|going to|coming to|going|moving|moving to|heading|headed=@に向かっています
im at|im in=@にいます]])
local NEED = Map("need help at|need help|need help on|help needed at|help needed|not enough|need more|needs more|more|need|needs|required|required at|needed|needed at|requested|want|we need|wanted=1")
local ASK = Map([[
hows|how's|how is|whats up with|hows it at=@はどうですか？
is anyone at|anyone at|anyone|anyone in|who at|whos at|who's at|who is at|any one at=@に誰かいますか？
how many at|how many|how many on|numbers at|how many in=@に何人いますか？
who has|who owns=@はどの陣営のものですか？
what happened to|what happened at|what about=@はどうなりましたか？
where is|wheres|where's=@はどこですか？
can we take|can we hit|can we get=@を取れますか？
can we hold=@を守れますか？]])
local ALONE = Map([[
911=至急応援をお願いします
911 911=至急応援をお願いします
mayday|mayday mayday|mayday mayday mayday|sos=至急応援をお願いします
back to 100|back at 100=100%に戻りました
killbox|kill box=殺し間です
lfdg|lf dg=ダンジョングループを探しています
home rss|home resources=自陣の資源です
home keeps=自陣の砦です
js|im js|i'm js|just sayin=言ってみただけです
getting repaired|being repaired=修理されています
merry christmas=メリークリスマス
merry christmas all|merry christmas everyone|merry christmas everybody|merry christmas ad|merry christmas dc|merry christmas ep|merry christmas yall|merry xmas all|merry xmas everyone=みなさん、メリークリスマス
merry xmas=メリークリスマス
happy new year=明けましておめでとうございます
happy new year all|happy new year everyone|happy new year ad=みなさん、明けましておめでとうございます
fall back|fall back fall back=後退してください
ram on|please ram on|pls ram on|plz ram on|ram on please|ram on pls|ram on plz|ram on ram on|get on ram|get on the ram|on the ram|people on ram|people on the ram|bodies on ram|more on ram|more on the ram|need more on ram|need more on the ram=破城槌に乗ってください
kk=了解です
lock in|lock in ad|lock in dc|lock in ep|lock in guys|lock in everyone=集中しましょう
full send=全力で行きましょう
bout right|about right|sounds about right=だいたいそんなところです
unreal=信じられません
embarrassing=恥ずかしいですね]])
local WAITING = Map([[
whats q|what's q|whats the q|what's the q|whats queue|what's queue|whats the queue|what's the queue|hows q|hows the q|hows queue|hows the queue|how long is q|how long is queue|how long is the queue=待ち人数はどれくらいですか？]])
-- "defend fare?": asking whether to
local SHALL = { ["防衛してください"] = "防衛しますか？", ["攻めてください"] = "攻めますか？", ["取ってください"] = "取りますか？", ["修理してください"] = "修理しますか？" }
local JOINT = { ["and"] = true, ["n"] = true, ["&"] = true, ["/"] = true, ["or"] = true, ["then"] = true }
local EMPTY = { ["the"] = true, ["guys"] = true, ["pls"] = true, ["plz"] = true, ["please"] = true, ["lol"] = true, ["lmao"] = true, ["asap"] = false, ["yall"] = true, ["again"] = true }
local BEFORE = Map([[
need siege|need siege at|needs siege=@に攻城兵器が必要です
need heals|need heals at|need healers|need healers at|need a healer at=@にヒーラーが必要です
lost|we lost|we just lost|just lost=@を取られました
911|sos=@に至急応援をお願いします
siege at|siege on|sieges at|sieges on=@が攻城兵器で攻撃されています
cutting|cutting off=@に移動できなくなりそうです
not by|nt by|not near|nt near=@の近くではありません
full send|full sent|full sending=@に全力で行きましょう]])
local AFTER_ALL = { gg = true, rip = true, ffs = true, smh = true, wtf = true, bruh = true, omg = true }
local URGE = { now = true, asap = true, quick = true, hurry = true, rn = true, fast = true, quickly = true }
local SIZE = { big = "大集団", huge = "大集団", large = "大集団", massive = "大集団", small = "小集団", tiny = "小集団" }
local WAY = { north = "北", south = "南", east = "東", west = "西" }
local WAYS = { "going", "ran", "running", "heading", "headed", "moving", "moved", "went", "riding", "coming", "pushing" }
local WENT = { ran = true, moved = true, went = true }

local unpack_ = unpack or table.unpack
local places, extra
-- Nicknames that are also words, but only a keep among such company. "king", "warden", "winter",
-- "fair", "blood", "ray", "wp" are left out: a line like "gg wp" or "warden lfg" is not about a keep.
-- these count when a part of a keep follows at once ("wp fd", "warden inner")
extra = { ro = "ローベック砦", bleaks = "侵入者の基地", dlow = "ドレイクロー砦", bleaker = "侵入者の基地" }
local NOT = { king = true, kings = true, warden = true, winter = true, fair = true, blood = true, ray = true, wp = true, ho = true, dragon = true, drag = true }
local CRY = { ua = true, lit = true, flagged = true, under = true }
local function Places()
	places = {}
	for name, japanese in pairs(T.NeuralTerms.P) do
		if (japanese:find("砦$") or japanese:find("基地$") or japanese:find("の街$")) and not NOT[name] then places[name] = japanese end
	end
	for name, japanese in pairs(extra) do places[name] = japanese end
	return places
end

-- 1 Aldmeri, 2 Ebonheart, 3 Daggerfall, as the game numbers them; nil when it cannot be asked
function C.OwnSide()
	if type(GetUnitAlliance) ~= "function" then return nil end
	local ok, side = pcall(GetUnitAlliance, "player")
	return ok and type(side) == "number" and side > 0 and side or nil
end

local function Tokens(text)
	text = Lower(text):gsub("\226\128\153", "'"):gsub("(%d)%s+%+", "%1+"):gsub("%s*/%s*", " / "):gsub("&", " & ")
	-- "1dc", "20ep", "20xdc"
	text = (" " .. text .. " "):gsub("(%s)(%d+%+?)x?(%a+)", function(gap, digits, word)
		if FACTION[word] then return gap .. digits .. " " .. word end
	end)
	-- "ep20+", "dc12"
	text = text:gsub("(%s)(%a+)(%d+%+?)(%s)", function(gap, word, digits, rest)
		if FACTION[word] then return gap .. word .. " " .. digits .. rest end
	end)
	local list = {}
	for word in text:gmatch("%S+") do list[#list + 1] = word end
	return list
end

-- The longest entry of `map` that starts at word i.
local function At(map, words, i, longest)
	for len = math.min(longest or 5, #words - i + 1), 1, -1 do
		local value = map[table.concat(words, " ", i, i + len - 1)]
		if value then return value, i + len, table.concat(words, " ", i, i + len - 1) end
	end
end

local function Say(form, where) return (form:gsub("@", function() return where end)) end

-- One clause without punctuation -> Japanese, or nil.
local function Clause(words, question)
	if #words == 0 or #words > 10 then return nil end
	if #words == 2 and (words[2] == "pls" or words[2] == "plz" or words[2] == "please") and places[words[1]] then return places[words[1]] .. "をお願いします" end
	local whole = table.concat(words, " ")
	if ALONE[whole] and not question then return ALONE[whole] end
	if WAITING[whole] then return WAITING[whole] end
	-- "roe for now", "chal needs to", "is roe safe": cut off, or a question without its mark
	local last = words[#words]
	while #words > 1 and AFTER_ALL[last] do words[#words] = nil; last = words[#words] end
	if words[1] == "is" and #words > 2 then table.remove(words, 1); question = true end
	if last == "to" or last == "for" or last == "at" or last == "in" or last == "on" or last == "of" or words[1] == "is" then return nil end
	if whole:find(" for now$") or whole:find("^y'?all ") or whole:find("^you ") then return nil end
	local got = { place = {}, part = {} }
	local i = 1
	local function Once(slot, value) if got[slot] ~= nil then return false end got[slot] = value return true end
	-- what a line opens with decides how the rest is read
	local ask, nextAt = At(ASK, words, 1)
	if ask then got.ask, i = ask, nextAt end
	while i <= #words do
		local word = words[i]
		local value, after, key = nil, nil, nil
		local placed = #got.place > 0
		local function Take(map) value, after, key = At(map, words, i); return value end
		if (word == "911" or word == "sos") and placed and not got.state then got.state, got.stateKey, i = STATE["911"], word, i + 1
			if words[i] == "911" then i = i + 1 end
		elseif (word == "rn" or word == "now" or word == "atm") and i == #words and (got.faction or got.band) then got.now, i = true, i + 1
		elseif word == "also" and i == 1 then i = i + 1
		elseif word:find("^%d+%+?%%?$") then
			if got.number then return nil end
			got.number, i = word, i + 1
			if words[i] == "or" and words[i + 1] and words[i + 1]:find("^%d+%+?$") then return nil end
		elseif #word == 1 and (words[i + 1] == "wall" or words[i + 1] == "walls") and PART[word .. " wall"] then
			if #got.part >= 2 then return nil end
			got.part[#got.part + 1], i = PART[word .. " wall"], i + 2
		elseif JOINT[word] then
			local other = FACTION[words[i + 1] or ""]
			if other and got.faction and got.faction ~= other and not got.with and not placed then
				got.faction, got.side, got.with, i = got.faction .. "と" .. other, nil, true, i + 2
			else
				local before, behind = placed and i > 1, At(places, words, i + 1)
				if not before or not behind then return nil end
				got.joint, i = word, i + 1
			end
		elseif (word == "vs" or word == "v") and got.faction and not got.with and FACTION[words[i + 1] or ""] and not placed then
			got.faction, got.side, got.with, got.versus, i = got.faction .. "と" .. FACTION[words[i + 1]], nil, true, true, i + 2
		elseif not placed and i == 1 and Take(BEFORE) and At(places, words, after) then
			got.state, got.stateKey, i = value, "before", after
		elseif NOT[word] and T.NeuralTerms.P[word] and (PART[words[i + 1] or ""] or CRY[words[i + 1] or ""]) and not placed then
			got.place[1], i = T.NeuralTerms.P[word], i + 1
		elseif Take(places) then
			-- "stay in the car", "my fare"
			local before = words[i - 1]
			if (key == "car" or key == "fare" or key == "crops" or key == "claw" or key == "ash") and (before == "the" or before == "a" or before == "my" or before == "your") then return nil end
			-- "lessy crops" is the farm of Alessia, "back to crops" the town of Cropsford
			if key == "crops" and placed then
				got.part[#got.part + 1] = "農場"
			else
				if #got.place >= 3 or got.dest then return nil end
				if placed and not got.joint then
					if (got.faction or got.band) and (got.little == "to" or got.doing == DOING.going) then got.dest = value
					elseif At(places, words, i - 1) then got.loose = true
					else return nil end
				end
				if not got.dest then got.place[#got.place + 1] = value end
			end
			i = after
		elseif not got.ask and #got.place == 0 and i == 1 and Take(SELF) and not (FACTION[words[1]]) then got.self, i = value, after
		elseif not got.ask and i == 1 and Take(ORDER) then got.order, got.orderKey, i = value, key, after
		elseif Take(NEED) and not STATE[key .. " " .. tostring(words[after])] then
			if not Once("need", true) then return nil end
			i = after
		elseif Take(FACTION) then
			if got.faction then return nil end
			got.faction, got.side, i = value, SIDE[key], after
		elseif placed and not got.faction and not got.count and (word == "got" or word == "has") and At(COUNT, words, i + 1) and words[i + 1] ~= "all" and not words[i + 4] then i = i + 1
		elseif got.order and URGE[word] and i == #words and placed then got.urge, i = true, i + 1
		elseif got.order and word == "back" and (got.order == ORDER.take) and placed then got.order, i = "@を取り返してください", i + 1
		elseif (placed or #got.part > 0 and BREAKS[got.part[1]] and At(places, words, i + 1)) and not got.faction and not got.band and Take(STATE)
			and not (words[after] and FACTION[words[after]] and key ~= "inc" and key ~= "incoming") then
			if got.state then return nil end
			got.state, got.stateKey, i = value, key, after
		elseif Take(COUNT) and (key ~= "a" ) and (words[after] == nil or FACTION[words[after]] or BAND[words[after]] or At(places, words, after) or placed) then
			if got.count then return nil end
			got.count, i = value, after
		elseif SIZE[word] and (BAND[words[i + 1] or ""] or FACTION[words[i + 1] or ""] and BAND[words[i + 2] or ""]) then got.size, i = SIZE[word], i + 1
		elseif (got.faction or got.band) and (word == "on") and (words[i + 1] == "me" or words[i + 1] == "us") and i + 1 == #words then
			got.onMe, i = true, i + 2
		elseif Take(BAND) then
			if got.band then return nil end
			got.band, i = value, after
		elseif Take(PART) then
			if #got.part >= 2 then return nil end
			got.part[#got.part + 1], i = value, after
			if key == "res" and not placed then return nil end
		elseif (got.faction or got.band) and Take(DOING) then
			local direction = WAY[words[after] or ""]
			if direction then value, after = "@から" .. direction .. "へ向かって" .. (WENT[key] and "いきました" or "います"), after + 1 end
			if got.doing then
				-- "ep on bm rss ran north": the second one says more
				if (got.doing == DOING.at or got.doing == DOING.on or got.doing == DOING.left) and value == DOING.going and placed then got.little = "to"
				elseif got.doing ~= DOING.on or not direction then return nil end
			end
			got.doing, got.doingKey, i = value, key, after
		elseif word == "at" or word == "to" or word == "on" or word == "in" or word == "for" or word == "of" or word == "is" then
			got.little, i = word, i + 1
		elseif word == "outside" or word == "behind" or word == "from" or word == "near" then
			if got.side_ then return nil end
			got.side_, i = word, i + 1
		elseif word == "a" and PART[words[i + 1] or ""] then got.one, i = true, i + 1
		elseif word == "ram" or word == "rams" then
			if got.thing then return nil end
			got.thing, i = "破城槌", i + 1
		elseif (word == "siege" or word == "sieges" or word == "seige") and (got.number or got.faction) and not got.state and got.thing == nil then
			got.thing, i = "攻城兵器", i + 1
		elseif word == "camp" then
			if got.thing then return nil end
			got.thing, i = "前線キャンプ", i + 1
			if words[i] == "up" or words[i] == "is" and words[i + 1] == "up" then i = i + (words[i] == "up" and 1 or 2) end
		elseif placed and not got.state and not got.faction and not got.band and (got.part[1] == "マイルゲート" or got.part[1] == "橋") and Take(SPANSTATE) then got.state, got.stateKey, i = value, key, after
		elseif EMPTY[word] then i = i + 1
		else
			-- "ran north", "going south"
			local moves
			for _, way in ipairs(WAYS) do if word == way and WAY[words[i + 1] or ""] then moves = way end end
			if not moves or not (got.faction or got.band) then return nil end
			got.doing, got.doingKey, i = "@から" .. WAY[words[i + 1]] .. "へ向か" .. (WENT[moves] and "いました" or "っています"), moves, i + 2
		end
	end
	-- the place, with its part
	if got.onMe then
		if #got.place > 0 or #got.part > 0 or got.state or got.order or got.need or got.ask then return nil end
		local digits = got.number and got.number:match("^%d+")
		return (got.faction or "敵") .. (got.band and "の" .. got.band or "") .. (digits and digits .. "人" .. (got.number:find("+", 1, true) and "以上" or "") or got.count or "") .. "に狙われています"
	end
	local where
	if got.loose and not (got.state and got.state ~= STATE.inc) then return nil end
	if #got.place == 1 then where = got.place[1]
	elseif #got.place > 1 then where = table.concat(got.place, (got.joint == "or" or got.joint == "/") and not got.state and "か" or "と") end
	if #got.part == 2 then
		-- "dc farm roe" is one part; "roe farm tower" two of them
		if not where or got.part[1] == got.part[2] then return nil end
		where = where .. "の" .. got.part[1] .. "の" .. got.part[2]
	elseif #got.part == 1 then
		if where then where = where .. "の" .. got.part[1] end
	end
	local part = got.part[#got.part]
	if not where and not part then return nil end
	if not where and (got.faction or got.band or got.thing or got.self or got.ask) and #words < 2 then return nil end
	if not where then
		-- a part alone: "door 25", "inner down"
		if part and BREAKS[part] and got.number and not got.faction and not got.count and not got.order then
			return part .. "は残り" .. got.number:gsub("%%", "") .. "%です"
		end
		if part and part ~= "旗" and not got.need and (got.faction or got.thing or got.order and part ~= "資源" and got.order ~= ORDER.go and got.order ~= ORDER["dont lose"] and got.order ~= ORDER.leave) then where = part else return nil end
	end
	local count = got.count
	if got.number then
		local digits, more = got.number:match("^(%d+)(%+?)")
		if part and BREAKS[part] and not got.faction and not got.band then
			if got.state or got.order or got.need or got.ask then return nil end
			return where .. "は残り" .. digits .. "%です"
		end
		if count or got.number:find("%%") then return nil end
		if not got.faction and not got.band and more == "" and got.thing ~= "攻城兵器" then return nil end
		count = digits .. "人" .. (more ~= "" and "以上" or "")
	end
	if got.side_ then
		local add = ({ outside = "の外", behind = "の裏", near = "の近く" })[got.side_]
		if add then where = where .. add
		elseif not (got.faction or got.band) then
			if got.order or got.state or got.need or got.ask then return nil end
			return where .. "から来ます"
		else got.doing = got.doing or DOING.from end
	end
	local who = got.faction
	if got.size and got.band and (got.band == "集団" or got.band == "レイド") then got.band = got.size end
	if got.state and who and (got.stateKey == "inc" or got.stateKey == "incoming") then got.state, got.doing, got.doingKey = nil, DOING.inc, "inc" end
	if got.state and count and got.number and (got.stateKey == "inc" or got.stateKey == "incoming") then got.state, got.doing, got.doingKey = nil, DOING.inc, "inc" end
	if got.band then who = (who and who .. "の" or "") .. got.band
		if got.band == "皇帝" and got.faction == nil then who = "皇帝" end end
	if got.ask then
		if got.order or got.state or got.need or got.thing or got.doing or got.number or got.count then return nil end
		if who then return got.ask == ASK["how many"] and where .. "に" .. who .. "は何人いますか？" or nil end
		return Say(got.ask, where)
	end
	if question then
		if got.order and not (who or count or got.need or got.state or got.self or got.doing or got.thing) then
			for told, asked in pairs(SHALL) do
				if got.order:sub(-#told) == told then return Say(got.order:sub(1, -#told - 1), where) .. asked end
			end
		end
		if got.order or got.need or got.self or got.doing or got.thing then return nil end
		if got.state then
			if who or count or not (got.state:find("です$") or got.state:find("ます$") or got.state:find("ました$")) then return nil end
			return Say(part and BREAKS[part] and PARTSTATE[got.stateKey] or got.state, where) .. "か？"
		end
		if who then return where .. "に" .. who .. "がいますか？" end
		if count then return nil end
		return where .. "はどうですか？"
	end
	if got.need then
		if got.order or got.state or got.doing or got.self then return nil end
		if who then return where .. "に" .. who .. "の応援が必要です" end
		if got.thing then return where .. "に" .. got.thing .. "が必要です" end
		if count then return nil end
		return where .. "に応援が必要です"
	end
	if got.thing == "攻城兵器" then
		if got.order or got.state or got.self or got.doing or got.band then return nil end
		return (who and who .. "の" or "") .. "攻城兵器が" .. (count and count:gsub("人", "台") .. "、" or "") .. where .. "にあります"
	end
	if got.thing then
		if got.order or got.state or got.self then return nil end
		if who then return (got.doing == nil) and where .. "に" .. who .. "の" .. got.thing .. "があります" or nil end
		if got.thing == "前線キャンプ" then return where .. "に前線キャンプがあります" end
		return where .. "に破城槌です"
	end
	if got.self then
		if who or got.state or got.order or count then return nil end
		return Say(got.self, where)
	end
	if got.order then
		if count and not got.one then return nil end
		if got.state then return nil end
		if got.side_ and got.order ~= ORDER.go and got.order ~= ORDER.check and got.order ~= ORDER.stay then return nil end
		if who then
			-- "defend brin ad": the own side is being spoken to, or an enemy is being named
			local own = C.OwnSide()
			if got.band or not own or got.side ~= own then return nil end
			return who .. "のみなさん、" .. Say(got.order, where)
		end
		if part == "旗" then return nil end
		if got.order == ORDER.take and part and BREAKS[part] then got.order = "@を壊してください" end
		if got.urge then return "急いで" .. Say(got.order, where) end
		if got.one and got.order == ORDER.take then return where .. "を1つ取ってください" end
		return Say(got.order, where)
	end
	-- "sej 911 ep": either the own side is called, or the enemy there is named
	if who and got.state == STATE["911"] and (got.stateKey == "911" or got.stateKey == "sos") and not got.doing and not got.joint then
		if not got.band and not count and C.OwnSide() == got.side then return who .. "のみなさん、" .. Say(got.state, where) end
		return where .. "に" .. who .. "が" .. (count or "") .. "います。至急応援をお願いします"
	end
	if who or count then
		local subject = who or "敵"
		if got.state then return nil end
		local doing = got.doing or DOING.at
		if DONE[got.doingKey or ""] and got.doing == DOING[got.doingKey] then doing = DONE[got.doingKey] end
		-- "ad hit brk" from one's own side is a call to go there
		if got.faction and not got.band and not count and C.OwnSide() == got.side and (got.doingKey == "hit" or got.doingKey == "to") then
			return who .. "のみなさん、" .. Say(got.doingKey == "hit" and ORDER.hit or ORDER.go, where)
		end
		if count and not got.doing and part == "旗" then doing = "@に乗っています" end
		-- on a wall, a bridge or a roof one stands; a keep or its farm is what one attacks
		if got.doingKey == "on" and doing == DOING.on and part and (BREAKS[part] or not (part == "資源" or part == "農場" or part == "鉱山" or part == "製材所")) then doing = DOING.at end
		if got.dest then
			if got.now or got.side_ or got.joint then return nil end
			return subject .. "が" .. (count and count .. "、" or "") .. where .. "から" .. got.dest .. "に向かっています"
		end
		if got.versus then if got.doing and got.doing ~= DOING.at or count or got.band then return nil end return where .. "で" .. subject .. "が戦っています" end
		if got.now then subject = "今" .. subject end
		if count then return subject .. "が" .. count .. "、" .. Say(doing, where) end
		return subject .. "が" .. Say(doing, where)
	end
	if got.doing then return nil end
	if got.state then
		if part and BREAKS[part] then
			local broken = PARTSTATE[got.stateKey]
			if broken then return Say(broken, where) end
		end
		if part == "マイルゲート" or part == "橋" then
			local span = SPANSTATE[got.stateKey]
			if span then return Say(span, where) end
		end
		if part and got.stateKey == "up" then return nil end
		return Say(got.state, where)
	end
	-- told by a player of the campaign: both "flags brk" and "bw roe" are cries for help
	if part == "旗" then return Say(STATE.ua, got.place[1]) end
	if part == "裏の壁" then return where .. "が攻撃されています" end
	if part == "資源" and #got.part == 1 and not got.side_ then return where .. "が取られそうです" end
	if part then return where .. "です" end
	if got.little == "at" then return where .. "です" end
	return nil		-- a bare name is the rule engine's
end

-- "flag lessy pk at kc": two calls typed in one breath. Only when both halves name a keep, both are
-- understood and there is a single place to cut.
local function Two(words, question)
	if question or #words < 4 or #words > 12 then return nil end
	local found
	for cut = 2, #words - 2 do
		local a, b = {}, {}
		for i, word in ipairs(words) do if i <= cut then a[#a + 1] = word else b[#b + 1] = word end end
		local function Names(list) local n = 0 for i = 1, #list do if places[list[i]] then n = n + 1 end end return n end
		-- the second call has to stand by itself: "going sej" would still be about the first one
		local free = not (At(SELF, b, 1) or At(ORDER, b, 1) or At(DOING, b, 1) or JOINT[b[1]] or b[1] == "at" or b[1] == "for" or b[1] == "to" or b[1] == "is")
		if free and Names(a) == 1 and Names(b) == 1 then
			local x = Clause(a, false)
			local y = x and Clause(b, false)
			if y then
				if found then return nil end
				found = x .. "。" .. y
			end
		end
	end
	return found
end

-- The whole line, clause by clause; nil unless every clause was understood.
function C.Read(text)
	if type(text) ~= "string" or #text > 90 or text:find("|", 1, true) then return nil end
	places = places or Places()
	-- "AA for group", "x for inv": the sign to type for an invitation
	local sign = text:gsub("^%s*[Tt]ype%s+", ""):match("^%s*(%S+)%s+[Ff][Oo][Rr]%s+%a+[%s!%.]*$")
	local what = sign and Lower(text):match("for%s+(%a+)[%s!%.]*$")
	if what and #sign <= 5 and (what == "group" or what == "grp" or what == "inv" or what == "invite" or what == "raid") then
		local first = sign:sub(1, 1)
		local rest = sign:gsub("%d$", "")
		if first:find("[%w%+]") and (sign:gsub(first == "+" and "%+" or first, "") == "" or #rest > 0 and Lower(rest):gsub(Lower(first), "") == "" and not first:find("[%+%d]")) then
			return sign .. "と打てばグループに招待します"
		end
	end
	if T.KeepShorthand then text = T.KeepShorthand(text) end
	text = text:gsub("[%s]+", " "):gsub("[!%.]+%s*$", ""):gsub("%s*[:;=][%)DpP%]]+%s*$", ""):gsub("^%s+", "")
	local out = {}
	for clause, mark in (text .. "\n"):gmatch("([^,%.!%?\n]*)([,%.!%?\n]+)") do
		if clause:find("%S") then
			local words = Tokens(clause)
			if T.NeuralUserTerms then for _, word in ipairs(words) do if T.NeuralUserTerms[word] then return nil end end end
			local ask = mark:find("?", 1, true) ~= nil
			local copy = { unpack_(words) }
			local said = Clause(words, ask) or Two(copy, ask)
			if not said then return nil end
			out[#out + 1] = said
			if #out > 3 then return nil end
		end
	end
	if #out == 0 then return nil end
	return (table.concat(out, "。"):gsub("？。", "？"))
end

-- In front of the rule engine; the answer counts as a set phrase, so the model is not asked.
local translate = T.Translate
function T.Translate(text, domain, ...)
	if T.cyrodiilPriority and domain ~= "ui" then
		local ok, said = pcall(C.Read, text)
		if ok and said then return said, { whole = true, call = true, known = select(2, text:gsub("%S+", "")), unknown = 0 } end
	end
	return translate(text, domain, ...)
end
