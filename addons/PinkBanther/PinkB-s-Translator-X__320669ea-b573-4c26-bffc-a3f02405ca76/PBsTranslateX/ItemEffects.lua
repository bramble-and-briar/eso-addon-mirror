-- ESO tooltip effects. All numbers have already been protected by UIStrings.
-- Read each value together with the attribute(s) it governs, before splitting
-- coordinated clauses. No chat aliases, saved state or new UI hooks.
local A = PBS_TRANSLATE_X
if not A then return end
local T = A.engine

local stats = {
	["healing taken"]="被回復量", ["healing done"]="回復量", ["healing received"]="被回復量",
	["critical resistance"]="クリティカル耐性", ["critical damage"]="クリティカルダメージ",
	["critical healing"]="クリティカル回復量", ["offensive penetration"]="貫通力",
	["spell penetration"]="呪文貫通力", ["physical penetration"]="物理貫通力",
	["movement speed"]="移動速度", ["mounted speed"]="騎乗速度", ["sprint speed"]="ダッシュ速度",
	["weapon and spell damage"]="武器・呪文ダメージ", ["weapon and spell critical"]="武器・呪文クリティカル",
	["physical and spell penetration"]="物理・呪文貫通力", ["physical and spell resistance"]="物理耐性と呪文耐性",
	["mundus stone effects"]="ムンダス・ストーンの効果", ["chance to apply status effects"]="ステータス効果の発生率",
	["damage of this weapon"]="この武器のダメージ", ["this item's armor value"]="このアイテムの防御力",
	["this item's sell price"]="このアイテムの売却価格", ["experience gained from kills"]="敵を倒して得る経験値",
	["inspiration gained from deconstruction of this item"]="このアイテムの解体で得られるインスピレーション",
	["enchantment cooldown"]="付呪のクールダウン", ["weapon enchantment effect"]="武器の付呪効果",
	["armor enchantment effect"]="防具の付呪効果", ["jewelry enchantment effectiveness"]="宝飾品の付呪効果",
	["damage shield strength"]="ダメージシールドの強度", ["damage done to monsters"]="モンスターへの与ダメージ",
	["direct damage done to monsters"]="モンスターへの直接ダメージ", ["damage taken from monsters"]="モンスターからの被ダメージ",
	["damage taken from players"]="プレイヤーからの被ダメージ", ["damage from area attacks"]="範囲攻撃による被ダメージ",
	["damage taken from environmental traps"]="環境トラップによる被ダメージ",
	["the effectiveness of your weapon traits"]="武器の特性の効果",
	["the duration of your alchemical poisons"]="錬金毒の持続時間",
	["health"]="体力", ["magicka"]="マジカ", ["stamina"]="スタミナ",
	["armor"]="防御力", ["ultimate"]="アルティマ", ["maximum health"]="最大体力",
	["maximum stamina"]="最大スタミナ", ["maximum magicka"]="最大マジカ",
}
local actions = {
	block="防御", blocking="防御", sprint="ダッシュ", sprinting="ダッシュ", dodge="回避",
	["roll dodge"]="ロール回避", ["break free"]="打破", ["bash"]="バッシュ",
	["ultimate abilities"]="アルティメットアビリティ", ["core combat abilities"]="基本戦闘アビリティ",
	["magicka abilities"]="マジカアビリティ", ["stamina abilities"]="スタミナアビリティ",
	["class abilities"]="クラスアビリティ", ["weapon abilities"]="武器アビリティ",
	["ranged direct damage abilities"]="遠距離直接ダメージアビリティ",
	["physical and bleed damage abilities"]="物理・出血ダメージアビリティ",
}
local boons = {
	["major fortitude"]="不屈(強)", ["major endurance"]="耐久(強)", ["major intellect"]="知力(強)",
	["major defile"]="不浄(強)", ["major vulnerability"]="脆弱(強)", ["minor vitality"]="生命力(弱)", ["minor heroism"]="勇壮(弱)", ["minor aegis"]="アイギス(弱)", ["minor expedition"]="迅速(弱)", ["minor courage"]="勇気(弱)",
	["major protection"]="防護(強)", ["minor protection"]="防護(弱)", ["minor resolve"]="強固(弱)",
	["minor berserk"]="狂戦士(弱)", ["major berserk"]="狂戦士(強)", ["major courage"]="勇気(強)",
	["minor force"]="威力(弱)", ["major force"]="威力(強)", ["major vitality"]="生命力(強)",
	["minor evasion"]="回避(弱)", ["minor slayer"]="スレイヤー(弱)", ["major expedition"]="迅速(強)",
}
local function custom(key)
	local e=T.userLexicon[key]
	return e and e.ja
end
local function parts(s)
	local values={}
	s=s:gsub(", and ",", "):gsub(" and ",", ")
	for piece in s:gmatch("[^,]+") do values[#values+1]=piece:match("^ *(.-) *$") end
	return values
end
local function join(values)
	if #values==0 then return end
	return table.concat(values,#values==2 and "と" or "、")
end
local function actionList(s)
	s=s:gsub("^your ","")
	if custom(s) or actions[s] then return custom(s) or actions[s] end
	local names=parts(s)
	for i,key in ipairs(names) do
		local name=custom(key) or actions[key]
		if not name then return end
		names[i]=name
	end
	return join(names)
end

local function stat(v,key)
	local user=custom(key)
	if user then return user end
	local name=stats[key] or v.caption(key)
	if name and (stats[key] or key:find("damage") or key:find("chance") or key:find("resistance")
		or key:find("recovery") or key:find("max ") or key:find("critical")) then return name end
end
local function attribute(v,key,shared)
	key=key:gsub("^your ",""):gsub("^their ","")
	local simple=stat(v,key)
	if simple then return simple end
	local cost=key:match("^the cost of (.+)$")
	if cost then
		local name=actionList(cost)
		if name then return name.."の消費コスト" end
		return
	end
	local names=parts(key)
	if #names<2 then return end
	-- The leftmost "Max" and the rightmost "Recovery" may each have
	-- scope over a whole list. Do not cross a "by <amount>" boundary.
	local resources=true
	local maximum=key:match("^max ") or key:match("^maximum ")
	local recovery=key:match(" recovery$")
	for _,s in ipairs(names) do
		local base=s:gsub("^max ",""):gsub("^maximum ",""):gsub(" recovery$","")
		if base~="health" and base~="magicka" and base~="stamina" then resources=false end
	end
	for i,s in ipairs(names) do
		if resources and not s:find(" ") then
			if recovery and not maximum then s=s..recovery
			elseif maximum and not recovery and shared then s=maximum..s end
		end
		local name=stat(v,s)
		if not name then return end
		names[i]=name
	end
	if #names==3 and not resources then return table.concat(names,"と") end
	return join(names)
end

local timeUnits={second="秒",seconds="秒",sec="秒",secs="秒",minute="分",minutes="分",hour="時間",hours="時間",day="日",days="日"}
local function duration(text)
	local body,n,u=text:match("^(.-) for (#%d+#) (%a+)$")
	if n and timeUnits[u] then return body,n..timeUnits[u]..(timeUnits[u]=="時間" and "、" or "間、") end
	return text,""
end
local function groups(v,text)
	local pos,out=1,{}
	while pos<=#text do
		local a,b,value=text:find(" by (#%d+#)",pos)
		if not a or #out>=8 then return end
		local key=text:sub(pos,a-1)
		local name=attribute(v,key,pos>1)
		if not name then return end
		local unit=text:sub(b+1):match("^ (%a+)")
		if timeUnits[unit] then value=value..timeUnits[unit]; b=b+#unit+1 end
		out[#out+1]=name.."が"..value
		if b==#text then return table.concat(out,"、") end
		local sep=text:sub(b+1):match("^, and ") or text:sub(b+1):match("^ and ") or text:sub(b+1):match("^, ")
		if not sep then return end
		pos=b+#sep+1
	end
end
local function buff(v,key)
	local name=custom(key) or boons[key] or v.caption(key)
	if name and (key:find("^major ") or key:find("^minor ") or key=="empower") then return name end
end
local function scaled(v,key)
	local best=key:match("^the higher of your (.+)$")
	if best then
		local choices={
			["weapon or spell damage"]="武器ダメージと呪文ダメージ", ["max magicka or stamina"]="最大マジカと最大スタミナ",
			["max stamina or magicka"]="最大スタミナと最大マジカ", ["physical or spell resistance"]="物理耐性と呪文耐性",
		}
		if choices[best] then return choices[best].."のうち高い方に応じて変動する" end
	else
		local value=attribute(v,key)
		if value then return value.."に応じて変動する" end
	end
end
local function cooldown(v,s)
	-- Separate modal scope from the frequency. "Cannot occur" by itself
	-- is a prohibition, not a cooldown.
	local modal,verb,rest=s:gsub("^the effect ","this effect "):match("^this effect (%S+) (%a+) (.+)$")
	if verb~="occur" and verb~="trigger" and verb~="activate" then return end
	local limited=modal=="cannot" or modal=="can't"
	if limited then
		rest=rest:match("^more than (once every .+)$")
		if not rest then return end
	elseif modal~="can" then return end
	local n,u,tail=rest:gsub("^once every ","every "):match("^every ([#%a%d]+) (%a+)(.*)$")
	if n=="half" then n="0.5" elseif not n or not n:match("^#%d+#$") then return end
	if not n or not timeUnits[u] then return end
	local result="この効果は"..n..timeUnits[u].."につき最大1回"..(limited and "しか発動しない" or "発動する")
	if tail=="" then return result end
	local cap=tail:match("^ and can stack up to (#%d+#) times$")
	if cap then return result.."。最大"..cap.."回まで累積する" end
	if tail==" and the ultimate triples while in werewolf transformation" then return result.."。ウェアウルフへの変身中は獲得するアルティマが3倍になる" end
	local clause=tail:match("^,? and (.+)$")
	if not clause then return end
	local subject,scale=clause:match("^(.-)scales off (.+)$")
	local labels={[""]="効果量",["the damage "]="ダメージ",["the heal "]="回復量"}
	if labels[subject] then
		local value=scaled(v,scale)
		if value then return result.."。"..labels[subject].."は"..value end
	end
end
local conditions={
	["you enter combat"]="戦闘が始まる",["you leave combat"]="戦闘が終了する",
	["you deal damage"]="ダメージを与える", ["you take damage"]="ダメージを受ける",
	["you deal direct damage"]="直接ダメージを与える", ["you deal critical damage"]="クリティカルダメージを与える",
	["you deal damage with a light or heavy attack"]="軽攻撃か重攻撃でダメージを与える",
	["you take direct damage"]="直接ダメージを受ける", ["you take critical damage"]="クリティカルダメージを受ける",
	["you block"]="防御する", ["you block an attack"]="攻撃を防御する", ["you break free"]="打破する",
	["you taunt an enemy"]="敵を挑発する", ["you kill an enemy"]="敵を倒す", ["you use a potion"]="薬を使う",
	["you drink a potion"]="薬を飲む", ["you are healed"]="回復を受ける", ["you heal yourself"]="自身を回復する",
	["you activate a synergy"]="シナジーを発動する", ["you gain ultimate"]="アルティマを獲得する",
	["you cleanse a negative effect from yourself or an ally"]="自身か味方の弱体効果を解除する",
	["you complete a fully-charged heavy attack"]="重攻撃をフルチャージして放つ",
	["you heal a target"]="対象を回復する", ["you heal a group member"]="グループメンバーを回復する",
	["you heal yourself or an ally"]="自身か味方を回復する", ["you heal an ally"]="味方を回復する",
	["you cast an ultimate ability"]="アルティメットアビリティを発動する",
	["you use an ability that costs resources"]="リソースを消費するアビリティを使う",
}
local states={
	["in combat"]="戦闘中", ["you are in combat"]="戦闘中", ["you are bracing"]="防御中",
	["you are standing still"]="静止中", ["you are sneaking"]="隠密中", ["you are blocking"]="防御中",
	["you have a food buff active"]="食べ物の効果が有効な間", ["you have a drink buff active"]="飲み物の効果が有効な間",
}
local function state(s)
	if states[s] then return states[s] end
	s=s:gsub("^your health is (%a+) (#%d+#)$","%1 %2 health")
	local limit,resource=s:gsub("^you are ",""):match("^under (#%d+#) (%a+)$")
	if limit and (resource=="magicka" or resource=="stamina") then return stats[resource].."が"..limit.."未満の間" end
	local threshold=s:match("^your health is (#%d+#) or less$")
	if threshold then return "体力が"..threshold.."以下の間" end
	local dir,n=s:gsub("^you are ",""):match("^(%a+) (#%d+#) health$")
	if dir=="under" or dir=="below" then return "体力が"..n.."未満の間" end
	if dir=="above" or dir=="over" then return "体力が"..n.."を超えている間" end
end
local stackQuantifier={["the last"]="最後の",["your last"]="最後の",a="1",all="すべての",
	["all your"]="自分のすべての",the="",your="自分の",this="この",["all of your"]="自分のすべての"}
local function stackExpiry(s)
	local scope,action=s:match("^(.-) stacks? (%a+)$")
	local quantifier=stackQuantifier[scope]
	if quantifier and (action=="expires" or action=="expire") then return quantifier.."スタックが切れる" end
end
local function condition(s)
	local mode,term,body=s:match("^(%a+) (.-), (.+)$")
	if mode=="when" or mode=="if" then
		local lapse=stackExpiry(term)
		if lapse then return lapse.."と、",body end
	end
	if mode=="after" then
		local completed={["dodging an attack"]="攻撃を回避", ["blocking an attack"]="攻撃を防御", ["using a potion"]="薬を使用"}
		if completed[term] then return completed[term].."すると、",body end
	end
	if not mode then mode,term,body=s:match("^(when%a*) (.-) (you %a+ .+)$") end
	if mode=="while" and state(term) then return state(term).."、",body end
	if mode=="when" or mode=="whenever" or mode=="after" or mode=="if" then
		local cue,guard=term:match("^(.-) while (.+)$")
		local when=conditions[cue or term]
		if not when then
			local action,kind=(cue or term):match("^you (%a+) an? (.-) ability$")
			local ability=({healing="回復",damaging="ダメージ",defensive="防御",support="支援"})[kind]
			if ability and (action=="cast" or action=="use" or action=="activate") then when=ability.."アビリティを使う" end
		end
		if when and (not guard or state(guard)) then
			local prefix=guard and state(guard).."に" or ""
			return prefix..when..(mode=="after" and "と、その後" or "と、"),body
		end
	end
	local ending,guard=s:match("^(.-) while (.+)$")
	if guard and state(guard) then return state(guard).."、",ending end
	local stems={
		["blocking an attack "]="攻撃を防御すると、", ["activating a synergy "]="シナジーを発動すると、",
		["dealing critical damage "]="クリティカルダメージを与えると、",
		["dealing damage with a fully-charged heavy attack "]="フルチャージした重攻撃でダメージを与えると、",
		["dealing damage with a light or heavy attack "]="軽攻撃か重攻撃でダメージを与えると、",
	}
	for stem,prefix in pairs(stems) do
		if s:sub(1,#stem)==stem then return prefix,s:sub(#stem+1) end
	end
	return "",s
end
local changes={increase="増加",increases="増加",increasing="増加",reduces="減少",reduce="減少",reducing="減少",
	decreases="減少",decrease="減少",decreasing="減少"}
local glyphTiers={
	trifling="初歩",inferior="下級",petty="些細",slight="微弱",minor="小型",lesser="低位",
	moderate="中位",average="標準",strong="強力",major="大型",greater="上級",grand="偉大",
	splendid="壮麗",monumental="記念碑的",superb="最上",["truly superb"]="真に最上",
}
local enchants={
	["absorb magicka"]="マジカ吸収", ["absorb stamina"]="スタミナ吸収", ["absorb health"]="体力吸収",
	["life drain"]="生命力吸収", ["multi-effect"]="複合効果", ["prismatic defense"]="多面防御",
	["prismatic onslaught"]="多面攻撃", ["decrease health"]="体力減少", ["reduce spell cost"]="呪文消費減少",
	["reduce stamina cost"]="スタミナ消費減少", ["fiery weapon"]="炎の武器", ["frozen weapon"]="氷の武器",
	["charged weapon"]="雷の武器", ["poisoned weapon"]="毒の武器", ["befouled weapon"]="病気の武器",
	["disease resistance"]="病気耐性", ["flame resistance"]="炎耐性", ["cold resistance"]="氷結耐性",
	["shock resistance"]="雷撃耐性", ["poison resistance"]="毒耐性", ["shield-play"]="盾用",
	["alchemical amplification"]="錬金術強化", ["alchemical acceleration"]="錬金術促進",
	weakening="弱体化", crushing="粉砕", crusher="粉砕", hardening="硬化", fire="炎", frost="氷結", shock="雷撃",
}
local function title(key,v)
	local effect=key:match("^(.+) enchantment$")
	local tier,what=key:match("^(.-)glyph of (.+)$")
	if not effect and not what then return end
	local name=custom(effect or what) or enchants[effect or what] or stat(v,effect or what)
	if not name then return end
	if effect then return name.."付呪" end
	tier=tier:gsub(" $","")
	local strength=custom(tier) or glyphTiers[tier]
	if tier=="" or strength then return (strength and strength.."の" or "").."グリフ ("..name..")" end
end

local function targeted(v,body,time)
	local grant=body:match("^grant them (.+)$")
	if grant and buff(v,grant) then return time.."対象に"..buff(v,grant).."を付与する" end
	local meters,amount,seconds=body:match("^heal you and your group members within (#%d+#) meters of you for (#%d+#) health over (#%d+#) seconds?$")
	if meters then return time.."自身と周囲"..meters.."メートル以内のグループメンバーの体力を"..seconds.."秒かけて"..amount.."回復する" end
	local radius,n,kind,period=body:match("^cause all enemies within (#%d+#) meters of you to bleed for (#%d+#) (.+) over (#%d+#) seconds?$")
	if radius and v.caption(kind) then return time.."周囲"..radius.."メートル以内の敵全員に"..period.."秒かけて"..n.."の"..v.caption(kind).."を与える" end
	local range=body:match("^knockdown all enemies within (#%d+#) meters of you$")
	if range then return time.."周囲"..range.."メートル以内の敵全員をノックダウンさせる" end
	local debuff=body:match("^apply (.-) to the enemy$") or body:match("^apply (.-) to them$")
	if debuff and buff(v,debuff) then return time.."敵に"..buff(v,debuff).."を付与する" end
	if body=="remove all negative effects from them" then return time.."回復対象の弱体効果をすべて解除する" end
	local other=body:match("^also gain (#%d+#) of the other resource$")
	if other then return time.."もう一方のリソースも"..other.."回復する" end
	local high=body:match("^restore (#%d+#) magicka or stamina, whichever maximum is higher$")
	if high then return time.."マジカとスタミナのうち最大値が高い方を"..high.."回復する" end
end

-- Resolve quantity and distributive scope inside one predicate. A stack
-- has an implicit amount even when the UI contains no numeric span.
local status = {
	snare="移動速度低下",immobilization="移動不能",stun="気絶",silence="沈黙",
	fear="恐怖",poison="毒",disease="病気",knockback="ノックバック",
	["crowd control"]="行動妨害",["disabling effects"]="行動不能効果",
}
local function immunity(target)
	local list=parts(target)
	for i,e in ipairs(list) do
		list[i]=custom(e) or status[e] or status[(e:gsub("s$",""))]
		if not list[i] then return end
	end
	return join(list)
end

local counts={a="1",one="1",two="2",three="3",all="すべての"}
local stackNames={resolve="決意",power="力",strength="力",focus="集中",fury="憤怒",rage="怒り",precision="精密"}
local function stacks(text)
	local prefix=""
	local core,name=text:match("^(.- stacks?) of (.+)$")
	if name then
		local label=custom(name) or stackNames[name]
		if not label then return end
		prefix,text="「"..label.."」を",core
	end
	local event,number=text:match("^(%a+) ([%a#%d]+) stacks?$")
	if not event then
		local amount,aux,action=text:match("^([%a#%d]+) stacks? (%a+) (%a+)$")
		if (aux=="is" or aux=="are") and (action=="removed" or action=="lost" or action=="consumed") then
			event,number=action=="consumed" and "consume" or "lose",amount
		end
	end
	if not number then return end
	local n=counts[number] or number:match("^#%d+#$")
	local out=({gain="得る",gains="得る",lose="失う",consume="消費する"})[event]
	if n and out then return prefix..n.."スタック"..(prefix=="" and "を" or "")..out end
end

local perTarget={enemy="敵1体",ally="味方1人",target="対象1体",["group member"]="グループメンバー1人"}
local qualifiers={healed="回復した",hit="攻撃が命中した",damaged="ダメージを与えた",
	killed="倒した",affected="効果を受けた",nearby="周囲の",taunted="挑発した"}
local function distribute(text)
	local start,rest=text:match("^(.+) for each (.+)$")
	if start then
		if rest=="stack" then return start,"1スタックにつき" end
		local head,qualifier=rest:match("^(.-) (%a+)$")
		local target=perTarget[rest] or perTarget[head]
		local mod=perTarget[rest] and "" or qualifiers[qualifier]
		if target and mod then return start,mod..target.."につき" end
	end
	local core,n,unit=text:match("^(.-) every (#%d+#) (%a+)$")
	if core and timeUnits[unit] and core:find(" stack") then
		return core,n..timeUnits[unit].."ごとに"
	end
	return text,""
end


-- Resolve distributive quantities independently of the attribute and
-- its duration. The unit may be a subject or an adjunct on either side.
local measures={stack="1スタック",level="1レベル",ally="味方1人",enemy="敵1体"}
local function unitScope(text)
	local first,rest=text:match("^([%a ]-), (.+)$")
	local term=first and (first:match("^for each (%a+)$") or first:match("^per (%a+)$"))
	if not term then
		term,rest=text:match("^each (%a+) (.+)$")
		if not term then rest,term=text:match("^(.+) per (%a+)$") end
	end
	if term and measures[term] and not custom(term) then return rest,measures[term].."につき" end
	return text,""
end
-- A restrictive adverb can bind the gain verb or its count.
-- Consume only a complete stack limit with a known time unit.
local function stackLimit(text,period)
	if period=="" or not period:find("ごとに$") then return end
	local verb,count,unit,modal,only
	for word in text:gmatch("%S+") do
		if custom(word) then return end
		if not modal and not verb and (word=="can" or word=="may") then modal=word
		elseif not only and not count and word=="only" then only=true
		elseif not verb and word=="gain" then verb=word
		elseif verb and not count then
			count=counts[word] or word:match("^#%d+#$")
			if not count or count=="すべての" then return end
		elseif count and not unit and (word=="stack" or word=="stacks") then unit=true
		else return end
	end
	if modal and only and unit then
		return "スタックは"..period:gsub("ごとに$","につき")..count.."つしか得られない"
	end
end
local function basic(v,s)
	if custom(s) then return custom(s) end
	local core,unit=unitScope(s)
	local text,time=duration(core)
	if unit=="" then text,unit=unitScope(text) end
	time=unit..time
	local proc,other=text:match("^you have a[n]? (#%d+#) chance to (.+)$")
	if proc then time=proc.."の確率で"..time; text=other end
	text=text:gsub("^you ","")
	local cost=text:match("^your next ability costs (#%d+#) less$")
	if cost then return time.."次のアビリティの消費コストが"..cost.."減少する" end
	local chance,tail=text:match("^your attacks have a[n]? (#%d+#) chance to (.+)$")
	if chance then time="攻撃時、"..chance.."の確率で"..time; text=tail end
	local main,scope=distribute(text)
	local limit=stackLimit(main,scope)
	if limit then return time..limit end
	text,time=main,time..scope
	if text:find("^instantly ") or text:find("^immediately ") then
		text=text:gsub("^%a+ ","")
		time=time.."即座に"
	end
	if text:find(" stack",1,true) then
		local result=stacks(text)
		if result then return time..result end
	end
	local directed=targeted(v,text,time)
	if directed then return directed end
	local verb,rest=text:match("^(%a+) (.+)$")
	if not rest or custom(verb) then return end
	local subject,change,extra=text:match("^(.+) is (%a+) by (.+)$")
	if not subject then subject,change,extra=text:match("^(.+) are (%a+) by (.+)$") end
	if change=="increased" or change=="reduced" then
		rest=subject.." by "..extra
		verb=change=="increased" and "increase" or "reduce"
	end
	if verb=="gives" then
		local n,kind=rest:match("^you (#%d+#) (.-) rating$")
		local statName=kind and (stat(v,kind) or kind=="spell critical" and "呪文クリティカル")
		if statName then return time..statName.."が"..n.."増加する" end
	elseif changes[verb] then
		local attr,limit,amount=rest:match("^(.-) against enemies under (#%d+#) health by up to (#%d+#)$")
		local name=attr and attribute(v,attr)
		if name then return time.."体力が"..limit.."未満の敵に対し、"..name.."が最大"..amount..changes[verb].."する" end
		local ja=groups(v,rest)
		if ja then return time..ja..changes[verb].."する" end
	elseif verb=="adds" or verb=="add" or verb=="gain" or verb=="grants" or verb=="grant" then
		local target=rest:match("^immunity to (.+)$")
		if target then
			local list=immunity(target)
			if list then return time:gsub("間、$","間")..list.."を無効化する" end
			return
		end
		local extra=rest:match("^(#%d+#) additional ultimate$")
		if extra then return time.."アルティマを追加で"..extra.."獲得する" end
		local amount,what=rest:gsub("^an additional ",""):match("^(#%d+#) (.+)$")
		if amount then
			local attr,scope=what:match("^(.-) to your (.+)$")
			local label=scope and actionList(scope)
			if scope and not label then return end
			local ja=attribute(v,attr or what)
			if not ja then return end
			local target=(label and label.."の" or "")..ja
			if what=="ultimate" then return time.."アルティマを"..amount.."獲得する" end
			if verb=="adds" or verb=="add" then return time..target.."を"..amount.."追加" end
			return time..target.."が"..amount.."増加する"
		end
		local cap=rest:match("^a damage shield that absorbs up to (#%d+#) damage$")
		if cap then return time.."最大"..cap.."ダメージを吸収するダメージシールドを得る" end
		local shield=rest:match("^a damage shield that absorbs (#%d+#) damage$")
		if shield then return time..shield.."ダメージを吸収するダメージシールドを得る" end
		rest=rest:gsub("^you ","")
		local name=rest:match("^(.-) at all times$")
		local buffName=buff(v,name or rest)
		if buffName then
			return time..(name and "常に" or "")..buffName..(verb=="gain" and "を得る" or "を付与する")
		end
	elseif verb=="restore" or verb=="restores" or verb=="heal" or verb=="heals" then
		rest=rest:gsub("^you for ",""):gsub("^for ","")
		local n,key=rest:match("^(#%d+#) (.+)$")
		if not key then return end
		if key:find(" immediately$") then time=time.."即座に"; key=key:gsub(" immediately$","") end
		local interval=key:match(" every (#%d+#) seconds?$")
		if interval then
			time=time..interval.."秒ごとに"; key=key:gsub(" every #%d+# seconds?$","")
		elseif key:find(" per second$") or key:find(" every second$") then
			time=time.."毎秒"; key=key:gsub(" per second$",""):gsub(" every second$","")
		end
		local names=attribute(v,key)
		if names then return time..names.."を"..n.."回復する" end
	elseif verb=="deal" or verb=="deals" then
		local n,key=rest:match("^(#%d+#) (.+)$")
		local target=key and key:match("^(.-) to the target$")
		local kind=key and (target or key)
		if kind and kind:find("damage$") and v.caption(kind) then
			return time..(target and "対象に" or "")..n.."の"..v.caption(kind).."を与える"
		end
	elseif verb=="generate" then
		local n=rest:match("^(#%d+#) ultimate$")
		if n then return time.."アルティマを"..n.."獲得する" end
	end
end

-- Split only at verbs introducing a new effect. Attribute lists and shared
-- modifiers must stay intact. One unparsed clause rejects the whole reading.
local function read(v,key,depth)
	if depth>5 then return end
	local main,cap=key:match("^(.-), stacking up to (#%d+#) times$")
	if main then
		local value=read(v,main,depth+1)
		if value then return value.."。最大"..cap.."回まで累積する" end
	end
	local prefix,body=condition(key)
	if prefix~="" then
		local nested,rest=condition(body)
		if nested~="" then prefix,body=prefix..nested,rest end
	end
	local radius,boon=body:match("^you and group members within (#%d+#) meters of you gain (.+)$")
	local name=boon and buff(v,boon)
	if name then return prefix.."自身と周囲"..radius.."メートル以内のグループメンバーは"..name.."を得る" end
	local count,buffKey,seconds=body:match("^you give yourself and (#%d+#) group members (.-) for (#%d+#) seconds$")
	name=buffKey and buff(v,buffKey)
	if name then return prefix.."自身とグループメンバー"..count.."人に"..seconds.."秒間、"..name.."を付与する" end
	local stack=body:match("^this effect can stack up to (#%d+#) times$")
	if stack then return prefix.."この効果は最大"..stack.."回まで累積する" end
	local direct=basic(v,body)
	if direct then return prefix..direct end
	local first=body:match("^(.-), and gain additional refined material upon deconstruction of this item$")
	if first then
		local head=basic(v,first)
		if head then return prefix..head.."。解体時に精製済みの素材を追加で獲得する" end
	end
	if body:find(" this item takes ") then
		local first,n=body:match("^(.-) and this item takes (#%d+#) less durability damage$")
		local head=first and basic(v,first)
		if head then return prefix..head.."。このアイテムの耐久度の減少量が"..n.."少なくなる" end
	end
	local gift,mod=body:match("^grants? (.-) which (.+)$")
	if gift and buff(v,gift) then
		local tail=basic(v,mod)
		if tail then return prefix..buff(v,gift).."を付与し、"..tail end
	end
	local b,action,number=body:match("^(.-), (increasing .-) by (#%d+#)$")
	if not b then b,action,number=body:match("^(.-), (reducing .-) by (#%d+#)$") end
	if b then
		local start=read(v,b,depth+1)
		local finish=basic(v,action.." by "..number)
		if start and finish then
			if start:find("を付与する$") then return prefix..start:gsub("付与する$","付与し、")..finish end
			return prefix..start.."。"..finish
		end
	end
	for _,sep in ipairs({", and ",", "," and "}) do
		local pos=1
		while pos do
			local a,b=body:find(sep,pos,true)
			if not a then break end
			local nextWord=body:match("^(%a+) ",b+1)
			if changes[nextWord] or nextWord=="adds" or nextWord=="gain" or nextWord=="restore"
				or nextWord=="grant" or nextWord=="grants" or nextWord=="restores" or nextWord=="heal" or nextWord=="while" or nextWord=="when" then
				local left=basic(v,body:sub(1,a-1))
				if left then
					local right=read(v,body:sub(b+1),depth+1)
					if right then
						if left:find("回復する$") and (nextWord=="grant" or nextWord=="grants") then
							return prefix..left:gsub("する$","し、")..right
						end
						return prefix..left.."。"..right
					end
				end
			end
			pos=b+1
		end
	end
end

local constant={
	["this effect can occur once every half second"]="この効果は0.5秒につき最大1回発動する",
	["you can have two mundus stone boons at the same time"]="ムンダス・ストーンの恩恵を同時に2つ受けられる",
	["these effects are scaled based on your level"]="これらの効果は自身のレベルに応じて変動する",
	["this effect is scaled based on your level"]="この効果は自身のレベルに応じて変動する",
	["this effect scales with your level"]="この効果は自身のレベルに応じて変動する",
	["this does not affect ornate or intricate traits"]="特性の「装飾」と「複雑」には影響しない",
}
-- Until bounds the main action. A negative modal never negates the
-- terminating event. Reject an incomplete reading on either side.
local endpoints={["leave combat"]="戦闘を離れる",["enter combat"]="戦闘に入る",
	die="倒れる",["stop blocking"]="防御をやめる",["stop sneaking"]="隠密をやめる"}
local effectNames={this="この効果",the="効果",that="その効果"}
local timeUnits={second="秒",seconds="秒",minute="分",minutes="分",hour="時間",hours="時間"}
local function boundary(term)
	local first,second=term:match("^you (.-) or (.+)$")
	if first and endpoints[first] and endpoints[second] then
		return endpoints[first].."か"..endpoints[second],second=="enter combat" and "5" or "1"
	end
	local count,unit,aux=term:match("^(#%d+#) (%a+) (%a+) passed$")
	if timeUnits[unit] and (aux=="have" or aux=="has") then return count..timeUnits[unit].."が経過する","s" end
	local lapse=stackExpiry(term)
	if lapse then return lapse,"1" end
	local det,verb=term:match("^(%a+) effect (%a+)$")
	if effectNames[det] and (verb=="ends" or verb=="expires") then
		return effectNames[det]..(verb=="ends" and "が終了する" or "が切れる"),verb=="ends" and "s" or "1"
	end
	local key=term:match("^you (.+)$")
	return endpoints[key],key=="enter combat" and "5" or "1"
end
local modifiers={another="次の",a="1",any="",more="追加の",additional="追加の",["any more"]="追加の",["an additional"]="追加の"}
-- Separate the outer exception from the duration and endpoint. A
-- conjunction inside the exception never negates the endpoint.
local exceptionAction={block={"attack","防御する","s"},dodge={"attack","回避する","s"},
	interrupt={"attack","妨害する","s"},kill={"enemy","倒す","5"},defeat={"enemy","倒す","5"},
	heal={"ally","回復する","s"},resurrect={"ally","蘇生する","s"}}
local targetName={attack="攻撃",enemy="敵",ally="味方"}
local conditionEvents={dies={"person","倒れる","1"},falls={"person","倒れる","1"}}
local function exception(term)
	local state=effectNames[term:match("^(%a+) effect is active$")]
	if state then return state.."が有効でないと" end
	term=term:match("^you (.+)$")
	if not term then return end
	local parts,join,shared={},nil,nil
	while term do
		local phrase,link,tail
		-- Only split coordinators, never an article before the object.
		local p=term:find(" and ",1,true)
		local alt=term:find(" or ",1,true)
		if alt and (not p or alt<p) then p=alt end
		if p then
			phrase=term:sub(1,p-1)
			link,tail=term:sub(p):match("^ (%a+) (.+)$")
			if not link or join and join~=link or #parts>=3 then return end
			join=link
			term=tail:gsub("^you ","")
		else phrase,term=term,nil end
		local verb,det,noun=phrase:match("^(%a+) (%a+) (%a+)$")
		local action=exceptionAction[verb or phrase]
		local obj
		if (verb=="an" or verb=="the") and (det=="ally" or det=="enemy") and conditionEvents[noun] then
			-- A new overt subject closes the previous clause. It cannot
			-- silently fill a missing object in "block or an ally dies".
			if shared or #parts==0 then return end
			obj,action=targetName[det].."が",conditionEvents[noun]
		else
			if not action or shared and shared~=action[1] then return end
			-- In "block or dodge an attack" the final object fills every
			-- open slot. A different target or a dangling slot rejects the span.
			if verb then
				if action[1]~=noun or (det~="an" and det~="the") then return end
			elseif not term then return end
			obj=shared and "" or targetName[action[1]].."を"
			shared=not verb and action[1] or nil
		end
		if not term and join~="and" then
			parts[#parts+1]=obj..T.NaiStem(action[2],action[3]).."ない限り、"
		elseif term and link=="and" then
			parts[#parts+1]=obj..T.Stem(action[2],action[3]).."、かつ"
		else parts[#parts+1]=obj..action[2]..(term and "か" or "場合を除き、") end
	end
	return table.concat(parts)
end
local boundaries={["until"]=true,["while"]=true,unless=true,when=true,after=true}
local function splitLimits(s)
	local terms={}
	while true do
		local op=s:match("^(%a+) ")
		if not boundaries[op] then break end
		local part,rest=s:sub(#op+2):match("^(.-), (.+)$")
		if not rest or terms[op] then return end
		terms[op],s=part,rest
	end
	local start,mode,action=1,nil,nil
	for p,link,nextStart in s:gmatch("() (%a+)%f[%s]()") do
		if boundaries[link] then
			if terms[link] or mode==link then return end
			local part=s:sub(start,p-1):gsub(",$","")
			if mode then terms[mode]=part else action=part end
			start,mode=nextStart+1,link
		end
	end
	if mode then terms[mode]=s:sub(start) else action=s end
	return action,terms
end
local function boundedEffect(key)
	local action,terms=splitLimits(key)
	if not action or custom(action) then return end
	for _,term in pairs(terms) do if custom(term) then return end end
	for w in key:gmatch("[%a']+") do if custom(w) then return end end
	local during=not terms["until"]
	local start,limit,active,unless="","","",""
	if terms.unless then
		unless=exception(terms.unless)
		if not unless then return end
	end
	local onset=terms.when or terms.after
	if terms.when and terms.after then return end
	if onset then
		local event,class=boundary(onset)
		if not event then return end
		if onset:find("^your last ") then event="自分の"..event end
		start=(terms.when and event.."と" or T.PlainPast(event,class).."後").."、"
	end
	if terms["while"] then
		local name=effectNames[terms["while"]:match("^(%a+) effect is active$")]
		if not name then return end
		active=name.."が有効な間は"
	end
	if not during then
		local finish=boundary(terms["until"])
		if not finish then return end
		limit=finish.."まで"
	end
	local time
	action,time=duration(action)
	if onset and time=="" and during and not terms.unless then return end
	if time~="" and not during then return end
	limit=start..unless..active..limit..time:gsub("、$","")
	if limit=="" then return end
	local persistent=effectNames[action:match("^(%a+) effect persists$")]
	if persistent and not during and not terms.unless then return persistent.."は"..limit.."続く" end
	action=action:gsub(" can not "," cannot "):gsub(" can't "," cannot ")
	local who,modal,verb,rest=action:match("^(.-) (can%a*) (%a+) *(.*)$")
	if modal~="cannot" and modal~="can" then return end
	local negative=modal=="cannot"
	if terms.unless and not negative then return end
	if who=="you" and (verb=="gain" or verb=="earn") then
		local word=rest:match("^(.+) stacks?$")
		local amount=rest=="stacks" and "" or modifiers[word]
		if amount then
			local case=(during or terms.unless and amount=="") and "を" or "は"
			return limit..amount.."スタック"..(negative and case.."得られない" or "を得られる")
		end
	end
	local effect=effectNames[who:match("^(%a+) effect$")]
	if negative and effect and (verb=="occur" or verb=="trigger" or verb=="activate") and (rest=="" or rest=="again") then
		return limit..effect..(during and not terms.when and "が" or "は")..(rest=="again" and "再" or "").."発動しない"
	end
end
function A.ReadItemEffect(key,spans,v)
	if constant[key] then return constant[key] end
	if #key>650 then return end
	local bounded=key:find("unless ",1,true) or key:find(" for #",1,true) and (key:find("when ") or key:find("after ")) or key:find("until ",1,true) or key:find("effect is active",1,true)
	if not bounded and not key:find("#",1,true) and not key:find(" stack",1,true) and not key:find("immunity",1,true) then
		return title(key,v)
	end
	for i in key:gmatch("#(%d+)#") do
		local value=spans[tonumber(i)]
		if not value or not value:gsub("^|[cC]%x%x%x%x%x%x",""):match("^[+%-]?%d") then return end
	end
	if bounded then
		local value=boundedEffect(key)
		if value then return value end
	end
	if key:find("^this effect ") or key:find("^the effect ") then
		local cd=cooldown(v,key)
		if cd then return cd end
	end
	local max,n=key:match("^this effect can stack up to (#%d+#) times and can occur once every (#%d+#) seconds?$")
	if max then return "この効果は最大"..max.."回まで累積し、"..n.."秒に1回発動する" end
	local stage,delta=key:match("^if you are a vampire, .-, (%a+) your stage %a+ (#%d+#)$")
	if stage=="increasing" and key:find("tainted blood",1,true) and key:find("stage to ",1,true) then
		return "吸血鬼の場合、飲み物に含まれる穢れた血でステージが"..delta.."まで上がる"
	elseif stage=="reducing" and key:find("purify you",1,true) and key:find("stage by ",1,true) then
		return "吸血鬼の場合、飲み物に含まれる血で浄化され、ステージが"..delta.."下がる"
	end
	local first,second=key:match("^(adds #%d+# .-) and (#%d+# .+)$")
	if first then
		local a,b=basic(v,first),basic(v,"adds "..second)
		if a and b then return a.."。"..b end
	end
	return read(v,key,1)
end
