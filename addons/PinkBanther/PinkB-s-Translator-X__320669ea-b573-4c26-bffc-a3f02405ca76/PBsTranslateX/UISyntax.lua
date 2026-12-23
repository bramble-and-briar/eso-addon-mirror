-- Structural readings for UI fragments. Token boundaries, including commas
-- and unexpanded possessives, survive until a head has assigned its dependents.
-- A successful analysis must account for the entire sentence. No UI vocabulary
-- or temporary readings are installed in the chat dictionary.
local addon = PBS_TRANSLATE_X
if not addon then return end
local T = addon.engine

local itemContexts = {tooltip=true, shop=true, crown=true, equipmentSlot=true}
local articles = {a=true, an=true, the=true}
local slots = {
	chest="胴装備", torso="胴装備", body="胴装備", head="頭装備", shoulder="肩装備",
	leg="脚装備", hand="手装備", waist="腰装備", foot="足装備", feet="足装備",
}
-- Keep compound readings for the general clause parser too. In a
-- sentence about armor, "chest armor" must remain one constituent.
for word,ja in pairs(slots) do
	for _,tail in ipairs({" armor"," piece"," pieces"}) do
		T.uiNouns[word..tail]={pos="n",ja=ja}
	end
end
local terms = {
	["silken leisure"]="絹のくつろぎ", ["hearts week"]="ハートウィーク", mara="マーラ",
	parcel="小包", parcels="小包", impresario="イベント商人の支配人",
	["style page"]="スタイルページ", ["outfit style page"]="衣装スタイルページ",
	["event ticket"]="イベントチケット", ["event tickets"]="イベントチケット",
	["treasure chest"]="宝箱", ["treasure chests"]="宝箱", chest="宝箱", chests="宝箱",
	["daily quests"]="デイリークエスト", ["quest rewards"]="クエスト報酬",
	["reward box"]="報酬箱", ["reward boxes"]="報酬箱", ["reward coffer"]="報酬箱",
	["reward coffers"]="報酬箱", ["event merchant"]="イベント商人",
	["witches festival"]="魔女祭り", ["new life festival"]="ニューライフ・フェスティバル",
	["live event"]="期間限定イベント", outfit="衣装", outfits="衣装",
	["outfit style"]="衣装スタイル", ["style pages"]="スタイルページ",
}
function addon.UIEquipmentSlot(key)
	local part = key:match("^(%a+) pieces?$") or key:match("^(%a+) armor$") or key
	return slots[part] or slots[part:gsub("s$","")]
end

local function custom(key)
	local entry = T.userLexicon[key]
	return entry and entry.ja
end

local function tokens(words, spans, vocabulary)
	if #words > 640 or words:find("[^A-Za-z0-9# ,':%-]") then return end
	local w = {raw={}, spans=spans, vocab=vocabulary, replacements={}}
	for token in words:gsub("([,:])"," %1 "):gmatch("%S+") do
		if #w >= 64 then return end
		w.raw[#w+1] = token
		w[#w+1] = T.Lower(token)
	end
	return w
end

local function span(w,a,b)
	return table.concat(w," ",a,b)
end
local function skipArticle(w,a)
	return articles[w[a]] and a+1 or a
end
local function equipment(vocab,key)
	local grip,base=key:match("^(%a+)[ %-]handed (%a+)$")
	local name=base or key
	local part = vocab.equipment[name] or vocab.equipment[name:gsub("s$","")]
	if grip then
		if grip~="one" and grip~="two" then return end
		if part and (part=="剣" or part=="斧" or part=="メイス") then
			part=(grip=="one" and "片手" or "両手")..part
		else return end
	end
	if key=="staves" then part=vocab.equipment.staff end
	return part and (custom(key) or part)
end

-- Slot, container, style and source are distinct roles, even for the same
-- spelling. Resolve an explicit term first, then a complete noun phrase.
local function noun(w,a,b,role,depth)
	depth = (depth or 0)+1
	if a>b or b-a>=12 or depth>4 then return end
	local v = w.vocab
	local key = span(w,a,b)
	local override = custom(key)
	if override then return override end
	a = skipArticle(w,a)
	if a>b then return end
	key = span(w,a,b)
	override = custom(key)
	if override then return override end
	if a==b and key:match("^#%d+#$") then
		local color = w.spans.colors and w.spans.colors[key]
		if color then
			local inner = tokens(color.text:gsub("’","'"),{},v)
			local ja = inner and noun(inner,1,#inner,role,depth)
			if not ja then return end
			w.replacements[tonumber(key:match("%d+"))] = color.open..ja.."|r"
		elseif role=="slot" then return end
		return key
	end
	if role=="slot" then
		return addon.UIEquipmentSlot(key) or equipment(v,key)
	end
	if key:find("[#,:]") then return end
	if terms[key] then return terms[key] end
	if role=="place" and T.UIPlaces[key] then return T.UIPlaces[key] end
	if role=="style" then
		if v.materials[key] then return v.materials[key] end
		if a<b and w[a]=="ancient" then
			local group=noun(w,a+1,b,role,depth)
			if group then return (custom("ancient") or "古代").."の"..group end
		end
	end
	local direct = v.caption(key)
	if direct then return direct end
	for i=a,b-1 do
		if w[i]:sub(-2)=="'s" then
			local owner = span(w,a,i):sub(1,-3)
			local who = custom(owner) or terms[owner] or v.noun(table.concat(w.raw," ",a,i):sub(1,-3))
			local what = noun(w,i+1,b,role,depth)
			if who and what then
				local name=who.."の"..what
				return role=="source" and "「"..name.."」" or name
			end
			return
		end
	end
	-- Full noun parses handle inflection, modifiers and multiword terms.
	-- Reject a verb, conjunction or a partial parse masquerading as a name.
	local raw = table.concat(w.raw," ",a,b)
	local items = T.Tag(T.Tokenize(raw,"ui"),"ui")
	for _,it in ipairs(items) do
		if it.w=="not" or it.w=="and" or it.w=="or" or it.w=="if" then return end
	end
	local np = T.ReadNominal(items,1,#items)
	if np and np.head and not np.negative and not np.gerund and not np.adjective then return np.ja end
	-- ESO often capitalizes the entire title. Restore word case only
	-- inside a licensed name, never for a standalone acronym.
	raw = raw:gsub("[A-Z][A-Z][A-Z][A-Z]+",function(s) return s:sub(1,1)..T.Lower(s:sub(2)) end)
	local name=v.noun(raw)
	if name then return name end
	-- Unknown proper names can remain a name without changing the
	-- surrounding structure. Do not gloss ordinary prose as a style.
	if (role=="style" or role=="event") and b-a<5 then
		local parts={}
		for word in raw:gmatch("%S+") do
			if not word:match("^[A-Z][a-z'-]+$") then return end
			parts[#parts+1]=custom(T.Lower(word)) or v.term(word) or word
		end
		return table.concat(parts,"・")
	end
end

-- Read coordinated constituents under one governor. A second preposition
-- can be repeated ("from A and from B") or elided ("from A and B").
local function list(w,a,b,read,separator,alternative)
	local values,first = {},a
	for i=a,b+1 do
		if i>b or w[i]=="," or w[i]=="and" or w[i]=="or" then
			if first<i then
				local value = read(w,first,i-1)
				if not value then return end
				values[#values+1] = value
			elseif i>b or w[i-1]~="," or (w[i]~="and" and w[i]~="or") then
				return
			end
			if i<=b and w[i]=="or" then separator=alternative or "または" end
			first=i+1
		end
	end
	return table.concat(values,separator)
end
local function slot(w,a,b)
	return noun(w,a,b,"slot")
end
local function style(w,a,b)
	local title = noun(w,a,b,"style")
	if title then return "〈"..title.."〉" end
end

-- A determiner and an attributive noun license nominal "look". In "look
-- for a chest" without an appearance head, the phrasal verb stays intact.
local function appearance(w)
	local a,b = skipArticle(w,1),#w
	local prefix = w[a]=="outfit" or w[a]=="armor" or w[a]=="weapon"
	if prefix then a=a+1 end
	if not (w[a]=="appearance" or w[a]=="look" or w[a]=="style" and prefix) then return end
	if not prefix and a==1 and w[a]=="look" then return end
	local start,part,theme=a+1
	while start<=b do
		local prep=w[start]
		local last=start+1
		while last<b and w[last+1]~="for" and w[last+1]~="in" do last=last+1 end
		if prep=="for" and not part then
			part=list(w,start+1,last,slot,"と")
			if not part then return end
		elseif prep=="in" and not theme then
			local first=skipArticle(w,start+1)
			if w[first]=="style" and w[first+1]=="of" then
				theme=style(w,first+2,last)
			elseif w[last]=="style" then theme=style(w,start+1,last-1) end
			if not theme then return end
		else return end
		start=last+1
	end
	if part and theme then return part.."の外見を"..theme.."スタイルに変更できる" end
	if part then return part.."用の衣装スタイル" end
end

-- A title may have its own classifier (e.g. "Style Page:") and a
-- multi-word equipment head. Keep the qualifier attached to that head.
local function gear(w,first,b)
	if first>b then return end
	local i,head=b
	for start=math.max(first,b-2),b do
		head=equipment(w.vocab,span(w,start,b))
		if head then i=start; break end
	end
	if not head then return end
	if i==first then return head end
	local last=w[i-1]=="style" and i-2 or i-1
	local key=span(w,first,last)
	if w.vocab.materials[key] then return (custom(key) or w.vocab.materials[key]).."の"..head end
	if not terms[key] and not custom(key) then
		for k=first,last do
			if not w.raw[k]:match("^[A-Z]") and not w[k]:match("^#%d+#$") then return end
		end
	end
	local theme=style(w,first,last)
	if theme then return theme.."の"..head end
end
local function title(w)
	local b=#w
	local key=span(w,1,b)
	if terms[key] then return terms[key] end
	for i=2,math.min(b-1,4) do
		if w[i]==":" then
			local label=span(w,1,i-1)
			if label=="slot" or label=="armor" or label=="armor slot" or label=="equipment slot" then
				local part=slot(w,i+1,b)
				if part then return "装備部位: "..part end
			elseif terms[label] then
				local name=gear(w,i+1,b) or style(w,i+1,b)
				if name then return (custom(label) or terms[label])..": "..name end
			end
			return
		end
	end
	if w[b]=="armor" or w[b]=="piece" then
		local part=slot(w,1,b-1)
		if part then return part end
	end
	if w[b]=="page" and w[b-1]=="style" and b>2 then
		local theme=style(w,1,b-2)
		if theme then return theme.."のスタイルページ" end
	end
	if w[b]=="parcel" or w[b]=="parcels" then return noun(w,1,b,"title") end
	return gear(w,1,b)
end

-- Organize availability text as a predicate with a source, means, cost,
-- place and time. Modifiers are independent of their position in English.
local verbs = {
	acquire="入手", obtain="入手", get="入手", earn="獲得", receive="入手", collect="入手",
	find="発見", purchase="購入", buy="購入", unlock="解除", gain="獲得",
}
local irregular = {
	available="入手", obtainable="入手", awarded="獲得", granted="獲得", rewarded="獲得",
}
local gerunds = {
	complete="クリアする", defeat="倒す", open="開ける", collect="集める",
	use="使う", purchase="購入する", finish="完了する", visit="訪れる",
}
local subjects = {
	item="アイテム", collectible="コレクション", style="スタイル", ["style page"]="スタイルページ",
	page="ページ", appearance="外見", costume="衣装", mount="騎乗動物", pet="ペット",
	outfit="衣装", ["outfit style"]="衣装スタイル", reward="報酬", skin="スキン",
}
local function subject(w,a,b)
	if a>b then return "" end
	if w[a]=="it" and a==b then return "これは" end
	local this=w[a]=="this"
	if this or articles[w[a]] then a=a+1 end
	if a>b then return end
	local key=span(w,a,b)
	local name=custom(key) or subjects[key]
	if name then return (this and "この" or "")..name.."は" end
end
local auxiliaries = {can=true, be=true, is=true, are=true, cannot=true, only=true, ["not"]=true}
local function predicate(w,a)
	for i=a,math.min(#w-1,a+9) do
		local word=w[i]
		local _,form,base=T.LookupUI(word)
		local verb=irregular[word] or verbs[base or word]
		if verb and not custom(word) then
			local start,only,negative,modal,expired=i
			while start>a do
				local aux=w[start-1]
				if aux=="longer" and start>=a+2 and w[start-2]=="no" then
					start,negative,expired=start-2,true,true
				elseif auxiliaries[aux] then
					start=start-1
					if aux=="only" then only=true end
					if aux=="can" or aux=="cannot" then modal=true end
					if aux=="not" or aux=="cannot" then negative=true end
				else break end
			end
			local active=w[a]=="you" and start==a+1 and modal
			local topic = active and "" or subject(w,a,start-1)
			if not topic then return end
			if active or irregular[word] or form=="past" or form=="pp" then
				return {verb=verb, topic=topic, only=only, negative=negative, active=active, expired=expired},i
			end
		end
	end
end

local function source(w,a,b)
	if w[a]=="from" then a=a+1 end
	return noun(w,a,b,"source")
end
local periods={combat="戦闘中",battle="戦闘中",day="日中",night="夜間"}
local function period(w,a,b)
	a=skipArticle(w,a)
	if a>b then return end
	local key=span(w,a,b)
	if periods[key] then return periods[key] end
	local named = w[b]=="event"
	if not named and w[b]~="festival" and w[b]~="week" and w[b]~="jubilee" and w[b]~="celebration" then return end
	if named then b=b-1 end
	if named and w[b]=="live" then b=b-1 end
	if b<a then return "イベント期間中" end
	local name=noun(w,a,b,"event")
	if name then return (named and "イベント" or "").."「"..name.."」の開催期間中" end
end
local function action(w,a,b)
	if w[a]=="by" or w[a]=="through" then a=a+1 end
	if a>=b then return end
	local _,form,base=T.LookupUI(w[a])
	local verb=gerunds[base]
	if form~="ing" or not verb then return end
	local target=noun(w,a+1,b,"object")
	if target then return target.."を"..verb end
end
local function price(w,a,b)
	if not w[a] or not w[a]:match("^#%d+#$") or a>=b then return end
	local unit=span(w,a+1,b)
	local currency=custom(unit) or terms[unit] or w.vocab.caption(unit)
	if not currency then return end
	if unit=="event ticket" or unit=="event tickets" then return currency..w[a].."枚" end
	return w[a]..currency
end
local prepRole = {
	from="source", during="time", ["until"]="deadline", ["in"]="place", at="place", throughout="region", by="means",
	without="restriction",
	through="means", ["for"]="cost", with="cost",
}
local containers={chest=true,chests=true,box=true,boxes=true,coffer=true,coffers=true,
	parcel=true,parcels=true,crate=true,crates=true}
local function attach(w,tree,prep,a,b)
	local role=prepRole[prep]
	-- A box is a source; a following region is still a separate location.
	if prep=="in" and containers[w[b]] and not tree.source then role="source" end
	if prep=="at" and a==b and periods[w[a]] then role="time" end
	if not role or tree[role] or a>b then return end
	local value
	if role=="source" then
		value=list(w,a,b,source,"または")
	elseif role=="time" then
		value=period(w,a,b)
	elseif role=="deadline" then
		a=skipArticle(w,a)
		if w[a]=="end" and w[a+1]=="of" then
			local event=noun(w,a+2,b,"event")
			if event then value=event.."が終わるまで" end
		end
	elseif role=="restriction" then
		local _,form,base=T.LookupUI(w[a])
		if a==b and form=="ing" and base=="die" then value="一度も死亡せずに" end
	elseif role=="cost" then
		value=price(w,a,b)
	elseif role=="place" or role=="region" then
		value=noun(w,a,b,"place")
	elseif role=="means" then
		value=list(w,a,b,action,"ことと","か、")
	end
	if not value then return end
	if role=="source" and tree.verb=="発見" then tree.verb="入手" end
	tree[role]=value
	return true
end

local function acquisition(w)
	local a,b=1,#w
	local before
	if w[1]=="during" then
		for i=2,b-1 do
			if w[i]=="," then before=i-1; a=i+1; break end
		end
		if not before then return end
	end
	local tree,head=predicate(w,a)
	if not tree then return end
	if before and not attach(w,tree,"during",2,before) then return end
	local i=head+1
	if w[i]=="only" and prepRole[w[i+1]] then tree.only=prepRole[w[i+1]]; i=i+1 end
	if tree.active then
		local first=i
		while i<=b and not prepRole[w[i]] do i=i+1 end
		if not (i==first+1 and w[first]=="it") then
			tree.object=noun(w,first,i-1,"object")
			if not tree.object then return end
		end
	end
	-- Repeated source prepositions belong to a single coordinated list.
	-- A comma alone is not a reason to break the sentence.
	while i<=b do
		local prep=w[i]
		if not prepRole[prep] then return end
		local first=i+1
		i=first
		while i<=b do
			local repeated=prepRole[w[i]]==prepRole[prep] and (prep=="from" or prepRole[prep]=="means")
			if prepRole[w[i]] and not (repeated and
				(w[i-1]=="," or w[i-1]=="and" or w[i-1]=="or")) then break end
			i=i+1
		end
		local last=i-1
		if i<=b and w[last]=="only" then
			tree.only=prepRole[w[i]]
			last=last-1
		end
		if i<=b and (w[last]=="or" or w[last]=="and") then
			-- A coordinated alternative can have a different role. Preserve
			-- "from X or by doing Y" instead of making Y a condition on X.
			if (prepRole[prep]=="source" and prepRole[w[i]]=="means")
				or (prepRole[prep]=="means" and prepRole[w[i]]=="source") then
				tree.alternative=true
			elseif w[last]=="or" or prepRole[w[i]]~="time" then return end
			last=last-1
		end
		if i<=b and w[last]=="," then last=last-1 end
		if not attach(w,tree,prep,first,last) then return end
	end
	if not (tree.place or tree.region or tree.source or tree.time or tree.means or tree.cost or tree.deadline) then return end
	return tree
end

local function render(t)
	local result=t.topic
	if t.time then
		local suffix=(t.only==true or t.only=="time") and "のみ" or t.negative and "は" or "に"
		result=result..t.time..suffix..((t.place or t.region or t.source or t.means or t.cost or t.object) and "、" or "")
	end
	if t.deadline then result=result..t.deadline end
	if t.expired then result=result.."もう" end
	if t.restriction then result=result..t.restriction end
	if t.region then result=result..t.region.."各地で" end
	if t.place then
		result=result..t.place..(t.cost and not t.source and "にて" or "で")
		if t.only=="place" then result=result.."のみ" end
	end
	if t.source then
		local store=t.source=="クラウンストア" or t.source=="ギルドストア"
		result=result..t.source..(store and (t.cost and "にて" or "で") or "から")
		if t.only=="source" then result=result.."のみ" end
	end
	if t.alternative then result=result.."、または" end
	if t.means then result=result..t.means.."ことで" end
	if t.cost then result=result..t.cost.."で" end
	if t.only==true and not t.time or t.only=="means" or t.only=="cost" then result=result.."のみ" end
	if t.object then result=result..t.object.."を" end
	return result..t.verb..(t.negative and "できない" or "できる")
end

-- The amount can govern the whole list of attributes, or each attribute
-- can carry its own amount. Never copy a protected value into another slot.
local changes = {increase="増加", decrease="減少", reduce="減少", restore="回復", add="追加"}
local attributes = {
	health=true, magicka=true, stamina=true, armor=true, damage=true, resistance=true, recovery=true,
	["critical chance"]=true, ["healing received"]=true, ["damage done"]=true, ["damage taken"]=true,
}
local function attribute(w,a,b)
	if w[a]=="your" then a=a+1 end
	if a>b or not (attributes[w[b]] or attributes[span(w,a,b)]) then return end
	local key=span(w,a,b)
	return custom(key) or terms[key] or w.vocab.caption(key)
end
local function measured(w,a,b)
	if not w[a] or not w[a]:match("^#%d+#$") then return end
	local stat=attribute(w,a+1,b)
	if stat then return stat.."を"..w[a] end
end
local function damage(w,a,b)
	if w[b]~="damage" or not w[a]:match("^#%d+#$") then return end
	local stat=attribute(w,a+1,b)
	if stat then return w[a].."の"..stat end
end
local function changeEffect(w,first,last)
	local _,_,base=T.LookupUI(w[first])
	local change=changes[base or w[first]]
	if not change and base~="deal" then return end
	local time=""
	local prep=w[last-2]
	if (prep=="for" or prep=="over") and w[last-1]:match("^#%d+#$") and w.vocab.units[w[last]] then
		time=w[last-1]..w.vocab.units[w[last]]..(prep=="over" and "かけて" or "間、")
		last=last-3
	end
	if base=="deal" then
		local damages=list(w,first+1,last,damage,"と")
		if damages then return time..damages.."を与える" end
	elseif w[last-1]=="by" and w[last]:match("^#%d+#$") then
		local stats=list(w,first+1,last-2,attribute,"と")
		if stats then return time..stats.."が"..w[last]..change.."する" end
	else
		local amounts=list(w,first+1,last,measured,"、")
		if amounts then return time..amounts..change.."する" end
	end
end

-- A participial clause modifies the preceding buff. Its amount belongs to
-- the attribute phrase, while the duration belongs to the whole effect.
local function effect(w)
	local _,_,head=T.LookupUI(w[1])
	-- Passive effects put the attribute before the verb. Keep a preceding
	-- state as the scope of the effect instead of modifying its amount.
	local last=#w
	if w[last-1]=="by" and w[last]:match("^#%d+#$") and (w[last-3]=="is" or w[last-3]=="are") then
		local _,form,base=T.LookupUI(w[last-2])
		local change=changes[base]
		if form~="past" and form~="pp" or not change then return end
		local first,scope=1,""
		if w[1]=="while" then
			for i=5,last-5 do
				if w[i]=="," and w[i-1]=="active" and w[i-2]=="is" then
					local subject=noun(w,2,i-3,"object")
					if not subject then return end
					first,scope=i+1,subject.."が有効な間、"
					break
				end
			end
		end
		local stats=list(w,first,last-4,attribute,"と")
		if stats then return scope..stats.."が"..w[last]..change.."する" end
		return
	end
	if head~="grant" then return changeEffect(w,1,#w) end
	local nextClause
	for i=3,#w-1 do
		if w[i]=="," then nextClause=i+1; break end
	end
	if not nextClause then return end
	local last=nextClause-2
	local result=""
	if w[last-2]=="for" and w[last-1]:match("^#%d+#$") and w.vocab.units[w[last]] then
		result=w[last-1]..w.vocab.units[w[last]].."間、"
		last=last-3
	end
	local buff=w.vocab.caption(span(w,2,last))
	if not buff then return end
	result=result..buff.."を付与"
	local _,form=T.LookupUI(w[nextClause])
	if form~="ing" then return end
	local sub=changeEffect(w,nextClause,#w)
	if sub then return result.."し、"..sub end
end

-- Separate the transferred object from a recipient, even with a particle
-- between them. A leading condition is parsed by the general clause reader.
local transfers={
	bring={"持ってくる","持ってきてください"}, take={"届ける","届けてください"},
	deliver={"届ける","届けてください"}, give={"渡す","渡してください"},
	["return"]={"返す","返してください"}, hand={"手渡す","手渡してください"},
}
local function transfer(w,quest)
	local start=1
	if w[1]=="if" or w[1]=="when" or w[1]=="once" then
		for i=3,#w-3 do
			if w[i]=="," then start=i+1; break end
		end
	end
	local verb=transfers[w[start]]
	if not verb or custom(w[start]) then return end
	local first=start+1
	local particle=(w[start]=="bring" or w[start]=="take") and "back" or w[start]=="hand" and "over"
	if w[first]==particle then first=first+1 end
	for i=first+1,#w-1 do
		if w[i]=="to" then
			local last=w[i-1]==particle and i-2 or i-1
			local pronoun=first==last and (w[first]=="it" or w[first]=="them")
			local object=pronoun and (start==1 and "それ" or "") or noun(w,first,last,"object")
			local recipient=span(w,i+1,#w)
			local speaker=recipient=="me" or recipient=="us"
			local person=speaker and (recipient=="me" and "私" or "私たち")
			if speaker and (w[start]=="bring" or w[start]=="take") then person=person.."のところ" end
			if not speaker and w[start]=="bring" then verb=transfers.deliver end
			local dest=custom(recipient) or person or noun(w,i+1,#w,"recipient")
			if not object or not dest then return end
			local condition=""
			if start>1 then
				local clause,stats=T.Translate(table.concat(w.raw," ",1,start-2),"ui",w.vocab.term)
				if stats.unknown~=0 or not addon.ContainsJapanese(clause) then return end
				condition=clause:gsub("^もし","").."、"
			end
			return condition..(object=="" and "" or object.."を")..dest.."に"..verb[quest and 1 or 2]
		end
	end
end

-- A search takes a target ("look for") or the container being inspected
-- ("search"). An objective and an NPC request use different endings.
local function objective(w,quest)
	local first,verb
	if w[1]=="look" and w[2]=="for" then first,verb=3,"探す"
	elseif w[1]=="search" and w[2]=="for" then first,verb=3,"探す"
	elseif w[1]=="search" then first,verb=2,"調べる"
	elseif w[1]=="open" then first,verb=2,"開ける"
	else return end
	if not quest and (verb~="調べる" or not containers[w[#w]]) then return end
	local b,where=#w,""
	for i=first+1,b-1 do
		if w[i]=="for" and verb=="調べる" then
			local place=noun(w,first,i-1,"place")
			if not place then return end
			where,first,verb=place.."で",i+1,"探す"
			break
		elseif w[i]=="in" or w[i]=="at" or w[i]=="near" then
			local place=noun(w,i+1,b,"place")
			if not place then return end
			where,b=place..(w[i]=="near" and "の近くで" or "で"),i-1
			break
		end
	end
	first=skipArticle(w,first)
	local missing=w[first]=="missing"
	local object=noun(w,missing and first+1 or first,b,"object")
	if object then
		return where..(missing and "失われた" or "")..object.."を"..(quest and verb or "調べてください")
	end
end

function addon.ReadUIStructure(words,context,ending,spans,vocabulary)
	if itemContexts[context] and not ending then
		local part,kind=T.Lower(words):match("^(%a+) %((%a+) armor%)$")
		local armor=kind and vocabulary.caption(kind.." armor")
		local slotName=part and (custom(part) or addon.UIEquipmentSlot(part))
		if slotName and armor then return slotName.."（"..armor.."）" end
	end
	local w=tokens(words,spans,vocabulary)
	if not w or #w==0 then return end
	local result
	if itemContexts[context] and ending~="?" then
		result=appearance(w)
		if not result and words:find("#",1,true) and
			(T.Lower(words):find(" and ",1,true) or words:find(",",1,true)
				or w[#w-1]=="by" and (w[#w-3]=="is" or w[#w-3]=="are")) then
			result=effect(w)
		end
		if not result and #w>=3 then
			local tree=acquisition(w)
			if tree then result=render(tree) end
		end
		if not result and not ending then result=title(w) end
	elseif not itemContexts[context] and not words:find("#",1,true) then
		if ending~="?" then
			result=objective(w,context=="quest") or transfer(w,context=="quest")
		end
		if not result then result=T.Discourse.ReadUI(words,ending) end
	end
	if result then
		for i,value in pairs(w.replacements) do spans[i]=value end
		return result
	end
end
