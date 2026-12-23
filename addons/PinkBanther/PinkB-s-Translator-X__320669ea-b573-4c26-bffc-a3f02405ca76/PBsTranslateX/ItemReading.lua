-- Structural analysis for item descriptions. Retain heads and modifiers
-- until attachment is known. Nodes are local to this read, never to chat.
local A=PBS_TRANSLATE_X
if not A then return end
local T=A.engine
local R={}
A.ItemReading=R

local classes,lemma={},{}
local function classify(kind,words)
	for word in words:gmatch("%S+") do classes[word]=kind end
end
classify("person","man woman boy girl bard child noble monk adventurer hero princess prince artisan")
classify("animal","hawk raven crow owl falcon eagle butterfly bird wolf bear serpent snake cat dog mouse fox lion dragon")
classify("image","painting statue portrait drawing sketch bust carving mural figurine image tapestry")
classify("instrument","bell chime flute whistle drum")
classify("vessel","cup goblet bowl plate dish mug platter")
classify("text","name signature word line initial page letter journal book diary parchment scroll inscription note writing text manuscript")
classify("pigment","ink dye paint blood stain")
classify("event","war battle siege coronation festival invasion")
classify("object","box ring coin mask vase amulet horn")
classify("weapon","dagger sword blade knife spear staff bow axe tip")
classify("part","arm neck back head hand eye shoulder wrist finger foot waist palm face leg lid cover edge hilt hinge handle key strap")
classify("fire","ember fire flame candle")
classify("binding","chain thread rope")
classify("produce","meat fish fruit apple bread food herb")
classify("light","moonlight starlight sunlight light firelight")
classify("location","city town cave forest village castle tower temple palace island shop room garden river ruins")

local function base(word) return lemma[word] or word end
function R.kind(word) return classes[base(word)] end
local function override(key)
	local entry=T.userLexicon[key]
	return entry and entry.ja
end
local function indexForms(objects,people)
	for who in pairs(people) do classes[who]="person" end
	-- Do not infer the part of speech of "marks" from the spelling alone.
	-- In a noun slot prefer an attested item noun over a third-person verb.
	for w in pairs(objects) do
		if w:match("^[a-z]+$") and not w:find("s$") then
			local plural=w.."s"
			if w:find("[^aeiou]y$") then plural=w:sub(1,-2).."ies"
			elseif w:find("[xz]$") or w:find("[cs]h$") then plural=w.."es" end
			lemma[plural]=w
		end
	end
	for w,b in pairs({men="man",women="woman",children="child",knives="knife",wolves="wolf",
		leaves="leaf",shelves="shelf",staves="staff",feet="foot"}) do lemma[w]=b end
	function R.headName(word) return override(word) or objects[word] end
	function R.plural(word)
		local single=lemma[word]
		if single then return override(single) or objects[single] end
	end
end

local det={a=true,an=true,the=true,this=true,these=true,its=true,his=true,her=true,their=true}
local possessive={his=true,her=true,their=true,its=true}
local bodyActions={
	shoulder={animal="乗せた",weapon="担いだ",default="掛けた"},
	hand={default="持った"},palm={animal="乗せた",default="載せた"},arm={animal="乗せた",default="抱えた"},
	head={animal="乗せた",default="かぶった"},wrist={default="着けた"},finger={default="はめた"},
	back={default="背負った"},waist={default="下げた"},neck={default="掛けた"},face={default="着けた"},
}
local relation={
	["in the shape of"]="shape", ["in the form of"]="shape", ["shaped like"]="shape",
	["shaped as"]="shape", ["in the likeness of"]="shape", ["resembling"]="likeness",
	["with"]="with", ["of"]="of", ["on"]="on", ["in"]="in", ["around"]="around",
	["over"]="over", ["under"]="under", ["at"]="at", ["across"]="across", ["containing"]="contains",
}
-- Keep measure phrases separate from the object so the case particle
-- precedes the quantity. A participle can govern both a shape and a noun.
local amounts={handful="ひとつかみ",pinch="ひとつまみ",drop="一滴",pair="一対"}
local processes={
	carved="彫られ",forged="鍛えられ",crafted="作られ",made="作られ",cut="切り抜かれ",
	molded="成形され",cast="鋳造され",fashioned="作られ",painted="描かれ",engraved="刻まれ",
}
local features={crack="走った",scratch="付いた",stain="付いた",mark="付いた",scar="残る"}
local function attach(left,rel,right,process)
	if not left or not right or left.site or left.amount or (right.site and rel~="with") then return end
	if right.amount and rel~="contains" then return end
	local ja=left.ja
	if rel=="shape" and process then
		ja=right.ja.."の形に"..process.."た"..ja
	elseif rel=="contains" then
		ja=right.ja.."が"..(right.amount or "").."入った"..ja
	elseif rel=="shape" or rel=="likeness" then
		ja=right.ja..(rel=="shape" and "の形をした" or "によく似た")..ja
	elseif rel=="of" then
		ja=right.ja.."の"..ja
	elseif rel=="with" then
		if not right.site then return end
		local site=right.site
		if site.det=="its" and features[right.head] and not override(right.head) then
			ja=site.ja.."に"..right.ja.."が"..features[right.head]..ja
		elseif left.kind=="person" or left.kind=="animal" then
			local choices=bodyActions[site.head]
			if not choices or not possessive[site.det] or site.det=="its" and left.kind=="person" then return end
			local action=choices[right.kind] or choices.default
			local body=site.head=="back" and not override("back") and "背中" or site.ja
			ja=body.."に"..right.ja.."を"..action..ja
		else return end
	else
		-- Retain the location for the governing head. Do not flatten
		-- "bird on her shoulder" into the same compound as "bird's shoulder".
		if possessive[right.det] then
			return {head=left.head,kind=left.kind,ja=ja,site=right,relation=rel}
		end
		if rel~="on" and rel~="in" then return end
		ja=right.ja.."の"..ja
	end
	return {head=left.head,kind=left.kind,ja=ja,det=left.det}
end

-- Nominal, verbal and adjectival predicates have different conjunctive
-- forms. Retain the selected sense through tense, negation and coordination.
local states={
	thin="薄い",thick="厚い",smooth="滑らかだ",rough="ざらざらしている",
	asleep="眠っている",awake="目覚めている",weak="弱い",gone={person="いなくなった",animal="いなくなった",default="なくなった"},
	forgotten="忘れ去られた",lost="失われた",stolen="盗まれた",destroyed="破壊された",
	missing={default="なくなっている",person="行方不明だ",animal="行方不明だ"},
	fresh={default="新鮮だ",pigment="新しい",text="新しい"},
	old={default="古い",person="年老いている"},soft="柔らかい",sharp="鋭い",hard="硬い",
	wet={default="濡れている",pigment="乾いていない"},dry="乾いている",locked="鍵がかかっている",unfinished="未完成だ",flawless="完璧だ",blank="白紙だ",cold={location="寒い",person="寒い",default="冷たい"},warm={location="暖かい",default="温かい"},
	faded="色あせている",empty="空だ",full="いっぱいだ",torn="破れている",faint="かすかだ",
	sealed="封がされている",broken="壊れている",cracked="ひびが入っている",rusted="錆びている",rusty="錆びている",
	visible="見える",strong={binding="丈夫だ",default="強い"},legible="読める",readable="読める",unreadable="読めない",intact="無傷だ",
	dark="暗い",dull={default="くすんでいる",weapon="鈍い"},heavy="重い",light="軽い",
	clean="きれいだ",dirty="汚れている",open="開いている",closed="閉じている",
	red="赤い",blue="青い",black="黒い",white="白い",yellow="黄色い",green="緑色だ",
	new="新しい",bright="明るい",beautiful="美しい",silent={instrument="音がしない",default="静かだ"},clear={text="はっきりしている",default="澄んでいる"},alive="生きている",dead="死んでいる",
}
local verbs={remain="残っている",remains="残っている",shine="輝いている",shines="輝いている",
	glow="光っている",glows="光っている",burn="燃えている",burns="燃えている"}
local sequence={["and"]="、",but="が、",yet="が、",though="が、",although="が、",["while"]="一方、"}
local function connect(ja)
	if ja:find("ない$") then return (ja:gsub("ない$","なく")) end
	if ja:find("だ$") then return (ja:gsub("だ$","で")) end
	if ja:find("い$") then return (ja:gsub("い$","くて")) end
	if ja:find("る$") then return T.TeForm(ja,ja:find("する$") and "s" or "1") end
end
local function property(head,word,past,negative)
	local sense=states[word]
	if type(sense)=="table" then sense=sense[head.kind] or sense.default end
	if sense and sense:find("た$") and (past or negative) then return end
	if not sense then
		-- Availability and acquisition belong to UISyntax (shop restrictions).
		if word=="available" or word=="unavailable" or word=="obtainable" then return end
		local adj=T.As(T.LookupUI(word),"a")
		if not adj or (adj.class~="i" and adj.class~="na") then return end
		sense=adj.ja..(adj.class=="na" and "だ" or "")
	end
	if override(word) then return end
	if not past and not negative then return sense end
	if negative and sense:find("ない$") then return end
	local class=sense:find("だ$") and "na" or sense:find("い$") and "i" or "1"
	if class=="na" then sense=sense:sub(1,-4) end
	return T.PlainPredicate({ja=sense,class=class},{past=past,negative=negative})
end

local selectors={last="最後の",first="最初の",rest="残りの",all="すべての"}
local function makeReader(v,s,noun,objects)
	local raw,w,commas={},{},{}
	for word in s:gmatch("%S+") do
		if #w==44 then return end
		if word:sub(-1)=="," then commas[#raw+1]=true end
		raw[#raw+1]=word:gsub(",$","")
		w[#w+1]=T.Lower(raw[#raw])
	end
	local capacity,memo=96,{}
	local function np(i,j,depth)
		depth=depth or 1
		if i>j or depth>7 or capacity<=0 then return end
		local id=i*64+j
		if memo[id]~=nil then return memo[id] or nil end
		capacity=capacity-1
		local phrase=table.concat(raw," ",i,j)
		local form=det[w[i]] and w[i]
		if w[j]=="itself" and j>i and not override("itself") then
			local inner=np(i,j-1,depth+1)
			if inner and not inner.amount and not inner.site then
				local value={head=inner.head,kind=inner.kind,det=form,ja=inner.ja.."そのもの"}
				memo[id]=value
				return value
			end
		end
		local start=form and i+1 or i
		local custom=override(T.Lower(phrase))
		local ja=custom
		local node
		if start<=j and not ja then
			-- Use lexical compounds before trying either side as a clause.
			if possessive[form] then
				local key=table.concat(w," ",start,j)
				ja=override(key) or objects[key] or R.plural(key)
			end
			if not ja then ja=noun(v,phrase) end
		end
		local amount,selector=amounts[w[start]],selectors[w[start]]
		if not custom and start+2<=j and (amount or selector) and w[start+1]=="of" and not override(w[start]) then
			local counted=np(start+2,j,depth+1)
			if counted and not counted.site and not counted.amount then
				local ja=w[start]=="rest" and counted.ja.."の残り" or (selector or "")..counted.ja
				node={head=counted.head,kind=counted.kind,ja=ja,
					amount=amount,inclusive=w[start]=="last"}
			end
		end
		if node then memo[id]=node;return node end
		if ja then
			local h,of=base(w[j])
			for k=start+1,j-1 do if w[k]=="of" then h,of=base(w[k-1]),h;break end end
			node={head=h,of=of,kind=R.kind(h),ja=ja,det=form,plural=lemma[w[j]]~=nil}
		else
			for k=start+1,j-1 do
				local length,rel
				for size=math.min(4,j-k),1,-1 do
					rel=relation[table.concat(w," ",k,k+size-1)]
					if rel then length=size;break end
				end
				if rel then
					local process=rel=="shape" and not override(w[k-1]) and processes[w[k-1]]
					local left=np(i,process and k-2 or k-1,depth+1)
					if left then
						node=attach(left,rel,np(k+length,j,depth+1),process)
						if node then break end
					end
				end
			end
		end
		memo[id]=node or false
		return node
	end
	local function genitive(i,j)
		local name=table.concat(raw," ",i,j):match("^(.+)'[sS]$")
		return name and noun(v,name)
	end
	return w,raw,np,commas,genitive
end

local modifiers={long="ずっと",shortly="すぐ",just="すぐ",well="かなり"}
local function timePhrase(w,np,i,j)
	local adverb=modifiers[w[i]]
	if adverb then i=i+1 end
	local rel=w[i]
	if rel~="before" and rel~="after" and rel~="during" then return end
	local event=np(i+1,j)
	if not event or event.site or event.amount then return end
	if not adverb and (event.head=="sunset" or event.head=="sunrise") and not override(event.head) then
		if rel=="after" or rel=="before" then
			return (event.head=="sunset" and "日没" or "日の出")..(rel=="after" and "後に" or "前に")
		end
	end
	local start=event.kind=="event" and "が始まる" or "の"
	local finish=event.kind=="event" and "が終わった" or "の"
	if rel=="during" and not adverb then return event.ja.."の間に" end
	if rel=="before" then
		return event.ja..start..(adverb=="すぐ" and "直前に" or (adverb or "").."前に")
	elseif rel=="after" then
		return event.ja..finish..(adverb=="すぐ" and "直後に" or (adverb or "").."後に")
	end
end

local subjects={it=true,they=true,he=true,she=true}
local manner={beautifully="美しく",finely="精巧に",carefully="丁寧に",roughly="粗く",well="見事に"}
local perception={["make out"]="読み取れる",read="読める",see="見える",decipher="解読できる",recognize="見分けられる"}
local transition={went=true,turned=true,became=true,grew=true,got=true}
local temporal={["long ago"]="とうの昔に",["years ago"]="何年も前に",["recently"]="最近",["yesterday"]="昨日"}
local function change(who,state)
	if who.kind=="fire" and state=="cold" then return "消えた" end
	local ja=property(who,state)
	if not ja then return end
	if ja:find("い$") then return ja:sub(1,-4).."くなった" end
	if ja:find("だ$") then return ja:sub(1,-4).."になった" end
	if ja:find("ている$") or ja:find("でいる$") then return ja:sub(1,-10)..(ja:find("ている$") and "た" or "だ") end
	return ja.."ようになった"
end
local degree={barely="かろうじて",scarcely="かろうじて",clearly="はっきりと",faintly="かすかに",
	nearly="ほとんど",partially="部分的に",now="今は",still="まだ",already="すでに",almost="ほとんど",completely="完全に",once="かつて"}
local resultative={faded=true,cracked=true,rusted=true,torn=true,broken=true}
local function analyze(v,w,raw,np,scene,describe,commas,grammar,genitive,previous)
	local operators={}
	local resolve,substitute=A.ItemReferences(w,np,property,operators)
	np=resolve
	local meaning=A.CreateItemMeaning(w,np,property,genitive,substitute)
	operators.qualify=meaning.qualify
	local function text(i,j) return table.concat(raw," ",i,j) end
	local function subject(i,j,prior)
		if i>j then return end
		if i==j and subjects[w[i]] then return prior,true end
		local node=prior and meaning.recover(i,j,prior) or np(i,j)
		if node and not node.site and not node.amount then return node end
	end
	local scope,embedded,duration=A.CreateItemScope(w,commas,np,property,meaning)
	local function timeAt(i,j) return timePhrase(w,np,i,j) end
	local predicate=A.ItemPredicates(w,commas,subject,property,grammar,embedded,timeAt)
	local function simple(i,j,prior,when)
		if i>j then return end
		-- The viewer is normally left implicit in Japanese. Only accept
		-- this reading when the object of perception is fully understood.
		if w[i]=="you" and w[i+1]=="can" then
			local start=i+2
			local still=w[start]=="still"
			if still then start=start+1 end
			for n=math.min(2,j-start),1,-1 do
				local key=table.concat(w," ",start,start+n-1)
				local sight=perception[key]
				if sight and not override(key) then
					local target=subject(start+n,j)
					if target then return (when or "")..(still and "まだ" or "")..target.ja.."が"..sight,target end
				end
			end
			return
		end
		local focus=w[i]=="only"
		if focus then i=i+1 end
		local be,perfect
		for k=i,j-1 do
			if transition[w[k]] and not focus and not override(w[k]) then
				local item,same=subject(i,k-1,prior)
				if k==i then item,same=prior,true end
				local time=k+1==j and "" or temporal[table.concat(w," ",k+2,j)]
				local result=item and time and change(item,w[k+1])
				if not result then return end
				local title=same and "" or item.ja..(item.inclusive and "も" or "は")
				return title..(when or "")..time..result,item
			end
			local aux=w[k]=="has" or w[k]=="have"
			if (aux or T.Syntax.L.BE[w[k]]) and (k==i or subject(i,k-1,prior)) then
				be,perfect=k,aux;break
			end
		end
		local who,implicit,past
		if be then
			if be==i then who,implicit=prior,true
			else who,implicit=subject(i,be-1,prior) end
			if not who then return end
			past=not perfect and T.Syntax.L.BE[w[be]].past
			i=be+1
		elseif prior then
			who,implicit=prior,true
			if subjects[w[i]] then i=i+1 end
		end
		local lead,negative="",false
		if i<j and degree[w[i]] then lead=degree[w[i]];i=i+1 end
		if i<j and w[i]=="not" then negative=true;i=i+1
		elseif i+1<j and w[i]=="no" and w[i+1]=="longer" then
			lead,negative,i="もう",true,i+2
		end
		if not be and focus and not negative and verbs[w[j]] then
			local item=subject(i,j-1)
			if item then return item.ja.."だけが"..(when or "")..verbs[w[j]],item end
		end
		if focus and (implicit or negative or not who) then return end
		if perfect and not resultative[w[j]] then return end
		local adv=i+1==j and manner[w[i]]
		if who and (adv or i==j) and processes[w[j]] and not override(w[j]) and not negative and not focus then
			local topic=implicit and "" or who.ja.."は"
			local process=processes[w[j]]..(past and "た" or "ている")
			return topic..(when or "")..lead..(adv or "")..process,who
		end
		if who and i==j then
			local attr=w[i]
			if prior and prior.attr and be and (attr=="not" or attr=="too") then
				negative=attr=="not"
				if not negative then lead=lead.."同じく" end
				attr=prior.attr
			end
			local ja=property(who,attr,past,negative or focus)
			if ja then
				local missing=attr=="missing" and (who.kind=="text" or who.kind=="part")
				local part=focus and "しか" or missing and "が" or (attr=="cracked" or attr=="sealed" or attr=="locked") and "には" or "は"
				local title=who.ja
				if who.head=="eye" and who.plural and prior and prior.kind=="image" and not override("eyes") and not override("eye") then
					title=title:gsub("目$","両目")
				end
				if who.head=="word" and prior and (prior.kind=="pigment" or prior.kind=="text") and attr=="clear" and not override("words") and not negative and not past then
					title,ja="文字","はっきりと読める"
				end
				if who.head=="letter" and who.plural and not override("letters") and (w[j]=="faded" or w[j]=="legible" or w[j]=="readable") then
					title=title:gsub("手紙$","文字")
				end
				-- Keep an understood complement for a later "is not" or "is too".
				local context={head=who.head,kind=who.kind,ja=who.ja,plural=who.plural,attr=attr}
				return (implicit and "" or title..part)..(when or "")..lead..ja,context
			end
		end
		if be or negative or focus then return end
		if verbs[w[j]] then
			local noun,same=subject(i,j-1,prior)
			if i==j then noun,same=who,true end
			if noun then
				local owns=prior and (noun.det=="its" or prior.kind=="person" and (noun.det=="his" or noun.det=="her")) and not override(noun.det)
				local topic=same and "" or (owns and "その" or "")..noun.ja.."は"
				return topic..(when or "")..lead..verbs[w[j]],noun
			end
		end
		if who and implicit and w[i] and w[i]:find("s$") and w[i+1]=="of" then
			local obj=np(i+2,j)
			if obj and not obj.site and not obj.amount then
				if w[i]=="smells" then return lead..obj.ja.."の香りがする",who end
				if w[i]=="tastes" then return lead..obj.ja.."の味がする",who end
			end
		end
	end
	local function timed(i,j,when)
		if not when then return end
		local k
		for pos=i+1,j-2 do
			if w[pos]=="belonged" and w[pos+1]=="to" then k=pos;break end
		end
		if k then
			local item,owner=np(i,k-1),np(k+2,j)
			if item and owner and not item.site and not owner.site and not owner.amount and not item.amount then
				local who=owner.det=="a" and owner.kind=="person" and "ある" or ""
				return item.ja.."は"..when..who..owner.ja.."が持っていた",item
			end
		end
		local core=text(i,j)
		local result,head=scope(i,j)
		if result then return when.."、"..result,head end
		result,head=simple(i,j,nil,when)
		if result then return result,head end
		result,head=predicate(i,j)
		if result then return when.."、"..result,head end
		local ja=scene(v,core,T.Lower(core)) or describe(v,core,1)
		if ja then return when.."、"..ja end
	end

	-- A contrast can leave out either a copula or the entire property.
	-- Re-evaluate the property for the new subject and its own polarity.
	local madeOf={silver="銀製だ",gold="金製だ",wood="木製だ",iron="鉄製だ",steel="鋼製だ",bronze="青銅製だ"}
	local function parallel(i,k,j,link)
		local be
		for n=i+1,k-1 do if T.Syntax.L.BE[w[n]] then be=n;break end end
		if not be or be>=k-1 then return end
		local focus=w[i]=="only"
		local first=subject(focus and i+1 or i,be-1)
		if not first then return end
		local past=T.Syntax.L.BE[w[be]].past
		local function describePart(actor,a,b,neg)
			if a>b then return end
			if w[a]=="too" and b==a+3 and w[a+2]=="to" and not (past or neg) then
				return grammar.degree(actor.head,w[a+1],w[b],"")
			end
			if a==b then
				if not (neg or past or override(w[a])) and madeOf[w[a]] then return madeOf[w[a]] end
				return property(actor,w[a],past,neg)
			end
			if a+1==b and w[b]=="still" and not (past or neg or override(w[a]) or override(w[b])) then
				local root=A.ItemVerbs.comparatives[w[a]]
				local value=root and property(actor,root)
				if value then return "さらに"..value end
			end
			if a+1==b and degree[w[a]] then
				local value=property(actor,w[b],past,neg)
				return value and degree[w[a]]..value
			end
			if w[a]=="as" then a=a+1 end
			if a+2>b or w[a+1]~="as" then return end
			local adj=property(actor,w[a],past,neg)
			local basis=subject(a+2,b)
			if adj and basis then return basis.ja..(neg and "ほど" or "のように")..adj end
		end
		if k==be+3 and w[be+1]=="not" and link=="but" and k+1==j and not (past or focus or override(w[j]) or override(w[k-1])) then
			local denied,asserted=madeOf[w[k-1]],madeOf[w[j]]
			if denied and asserted then return first.ja.."は"..denied:sub(1,-4).."ではなく、"..asserted,first end
		end
		local left=describePart(first,be+1,k-1)
		if not left then return end
		local start=link and k+1 or k
		local negative=w[start]=="not"
		if negative then
			-- Some words (e.g. colours) can be nouns or adjectives. With
			-- no determiner, try the contrasting property first.
			if not focus and start+1==j then
				local alternative=property(first,w[j],past,true)
				local joined=alternative and connect(left)
				if joined then return first.ja.."は"..joined.."、"..alternative,first end
			end
			local other=subject(start+1,j)
			local value=other and describePart(other,be+1,k-1,true)
			if not value then return end
			local attr=left:gsub("だ$","な")
			return attr.."のは"..first.ja..(focus and "だけで、" or "で、")..other.ja.."は"..value,other
		end
		if focus then return end
		-- Both comparisons can share a subject as well as a copula.
		if link=="and" and start+2<=j and (w[start]=="as" or w[start+1]=="as") then
			local right=describePart(first,start,j)
			local joined=left:find("い$") and left:sub(1,-4).."く" or connect(left)
			if right and joined then return first.ja.."は"..joined.."、"..right,first end
		end
		-- Each comma may license another pair with the same copula.
		-- Require an overt subject or a recoverable head for every pair.
		local parts,actor={},first
		for boundary=start+1,j do
			if boundary==j or commas[boundary] or sequence[w[boundary+1]] then
				local other,right
				for n=start+1,boundary do
					if T.Syntax.L.BE[w[n]] then return end
					other=meaning.recover(start,n-1,first) or subject(start,n-1)
					right=other and describePart(other,n,boundary)
					if right then break end
				end
				if not right then return end
				if link=="but" or link=="yet" then left=left.."が"
				elseif link and link~="and" then return
				elseif left:find("ない$") then left=left:sub(1,-7).."ず"
				elseif left:find("い$") then left=left:sub(1,-4).."く"
				else left=connect(left) end
				if not left then return end
				parts[#parts+1]=actor.ja.."は"..left
				left,actor,start=right,other,boundary+1
				link=sequence[w[start]] and w[start]
				if link then start=start+1 end
			end
		end
		parts[#parts+1]=actor.ja.."は"..left
		return table.concat(parts,"、"),actor
	end
	-- A degree can govern a full result clause. Bind its adverb to
	-- the event, then translate the result with a fresh polarity.
	local function intensity(i,k,prior)
		local manner=meaning.manner[w[k+1]]
		if manner then
			local text,actor=scope(i,k-1,prior,nil,"とても"..manner)
			if text and actor and actor.voice then return connect(text),actor end
		elseif k>i+1 and T.Syntax.L.BE[w[k-1]] then
			local item,same=subject(i,k-2,prior)
			local quality=item and property(item,w[k+1],T.Syntax.L.BE[w[k-1]].past)
			local value=quality and connect(quality)
			if value then return (same and "" or item.ja.."は").."あまりに"..value,item end
		end
	end
	local budget=16
	local function clause(i,j,prior,depth)
		budget=budget-1
		if i>j or depth>4 or budget<0 then return end
		if (w[i]=="though" or w[i]=="although") and not override(w[i]) then
			for k=i+2,j-2 do
				if commas[k] then
					local a=clause(i+1,k,prior,depth+1)
					local b,actor=clause(k+1,j,prior,depth+1)
					if a and b then return a:gsub("だ$","な").."のに、"..b,actor end
					break
				end
			end
		end
		if w[i]=="even" then
			local result,actor=meaning.concession(i,j)
			if result then return result,actor end
		end
		if w[i]=="unless" and not override("unless") then
			for k=i+3,j-1 do
				if commas[k] then
					local result,actor=clause(k+1,j,prior,depth+1)
					local condition=result and meaning.condition(i+1,k,nil,result:find("ない$"))
					if condition then return condition..result,actor end
					break
				end
			end
		end
		if w[i]=="for" then
			local span,finish=duration(i,j)
			if span and commas[finish] then
				local inner,item=clause(finish+1,j,prior,depth+1)
				if inner then return span.."、"..inner,item end
			end
		end
		for k=i+1,j-1 do
			if w[k]=="unless" and not override("unless") then
				local result,head=clause(i,k-1,prior,depth+1)
				local condition=result and meaning.condition(k+1,j,head,result:find("ない$"))
				if condition then return condition..result,head end
			end
			if w[k]=="so" and k+3<=j and w[k+2]=="that" and not (override("so") or override(w[k+1]) or override("that")) then
				local left,actor=intensity(i,k,prior)
				if left then
					local right,nextActor=clause(k+3,j,actor,depth+1)
					if right then return left.."、"..right,nextActor or actor end
				end
			end
			local link=sequence[w[k]]
			if w[k]=="but" or w[k]=="except" and commas[k-1] or w[k]=="and" and (w[k-1]:find("'s$") or w[k-1]=="mine") then
				local value,actor=scope(i,j,prior)
				if value then return value,actor end
			end
			if w[k]=="but" and k==i+1 and w[i]=="all" then link=nil end
			if link or (commas[k-1] and not sequence[w[k-1]]) then
				local pair,actor=parallel(i,k,j,link and w[k])
				if pair then return pair,actor end
				pair,actor=meaning.pair(i,k,j,link and w[k])
				if pair then return pair,actor end
				-- In a comma splice, only share voice after finding a
				-- definite passive on the left and a participle on the right.
				if not link and k+1<=j and (det[w[k]] or w[k]=="nor" or w[k]:find("'s$")) then
					local left,context=scope(i,k-1,prior)
					if not left and w[j]=="not" and T.Syntax.L.BE[w[j-1]] then
						left,context=simple(i,k-1,prior)
						if left and context and context.attr then
							local right,other=simple(k,j,context)
							if right and other and other.attr==context.attr then return left.."が、"..right,other end
						end
					end
					if left and context and context.voice then
						local right,other=scope(k,j,context)
						if right and other and other.resumed then
							if other.inverted and left:find("ない$") then return connect(left).."、"..right,other end
							return left.."が、"..right,other
						end
						if right and other and other.sharedVoice then
							if left:find("れている$") then return left:sub(1,-10).."、"..right,other end
							if left:find("た$") then return left.."が、"..right,other end
						end
					end
				end
			end
			if link then
				-- One auxiliary can govern two participles. Test that reading
				-- before making the second half a clause with a new subject.
				if w[k]=="and" then
					local joined,head=scope(i,j,prior,k)
					if joined then return joined,head end
				end
				local a,subj=clause(i,k-1,prior,depth+1)
				if a then
					local b,other=clause(k+1,j,subj,depth+1)
					if b then
						if (w[k]=="though" or w[k]=="although") and other and other.dated and not other.implicit then return b.."のに、"..a,subj end
						-- The second subject can disambiguate the medium of the first.
						if subj and subj.picture and other and (other.kind=="image" or other.head=="eye" or other.head=="face") then a=subj.picture end
						if w[k]=="and" and other and other.attr and w[j]=="not" then link="が、"
						elseif w[k]=="and" then
							if other and (other.sharedVoice or other.resumed) and a:find("れている$") then a=a:sub(1,-10)
							elseif subj and subj.change and a:find("ない$") then a=a:sub(1,-7).."ず"
							else a=connect(a) end
						end
						if w[k]=="yet" and subj and subj.simile and other and other.head==subj.head and a and a:find("い$") then link="のに、" end
						if a then return a..link..b,other or subj end
					end
				end
			end
		end
		for k=i,j-1 do
			if w[k]=="before" or w[k]=="after" or w[k]=="during" then
				if w[i]=="nobody" or w[i]=="no" and w[i+1]=="one" then
					local question=predicate(i,j,prior)
					if question then return question end
				end
				local start=modifiers[w[k-1]] and k-1 or k
				if start==i then
					for boundary=k+1,j-1 do
						local ja,head=timed(boundary+1,j,timeAt(start,boundary))
						if ja then return ja,head end
					end
				else
					local ja,head=timed(i,start-1,timeAt(start,j))
					if ja then return ja,head end
				end
			end
		end
		local result,head=scope(i,j,prior)
		if result then return result,head end
		result,head=simple(i,j,prior)
		if result then return result,head end
		-- Let the existing scene reader resolve nested depictions and
		-- instrumental readings before treating a complement as a noun.
		if depth>1 or not next(commas) and (w[i]=="a" or w[i]=="an" or w[i]=="the" or w[i]=="this" or w[i]=="these") then
			local core=text(i,j)
			local ja=scene(v,core,T.Lower(core)) or describe(v,core,1)
			if ja then return ja end
		end
		return predicate(i,j,prior)
	end
	-- Reopen only slots licensed by a pronoun or a stranded auxiliary.
	local aux=w[#w]=="not" and not override("not") and w[#w-1] or w[#w]
	local gap=aux=="did" or aux=="does" or aux=="do" or aux=="has" or aux=="have" or T.Syntax.L.BE[aux]
	local prior=previous and (subjects[w[1]] or possessive[w[1]] or gap or w[1]=="the" and meaning.isSelector(w[2]) or w[1]=="nobody" or w[1]=="no") and previous
	-- Use the outer noun only after accounting for its entire modifier.
	local whole=np(1,#w)
	if whole and whole.attached then return whole.ja,whole end
	local qualified,actor=meaning.qualify(1,#w,nil,commas)
	if qualified then return qualified,actor end
	return clause(1,#w,prior,1)
end

function R.create(objects,people,noun,scene,describe,imposed,location,degreeReader)
	indexForms(objects,people)
	local grammar={imposed=imposed,location=location,degree=degreeReader}
	return function(v,raw,key,previous)
		local nominal=key:find(" shape ",1,true) or key:find(" form of ",1,true)
			or key:find(" shaped ",1,true) or key:find(" resembling ",1,true)
			or key:find(" containing ",1,true) or key:find(" with ",1,true)
		local predicate=key:find(" is ") or key:find(" are ") or key:find(" was ") or key:find(" were ")
			or key:find(", ") or key:find(" that ") or key:find(" which ")
			or key:find(" only ") or key:find(" when ") or key:find("^when ") or key:find(" whose ") or key:find(" who ") or key:find(" why ") or key:find(" where ")
			or key:find("^whoever ") or key:find("^what ") or key:find(" has ") or key:find(" have ") or key:find(" can ")
			or key:find(" before ") or key:find(" after ") or key:find(" during ")
			or key:find("^before ") or key:find("^after ") or key:find("^during ")
		if previous and (previous.activeEvent or previous.memory or key:find(" not$")) then predicate=true end
		if not predicate then
			for word in key:gmatch("%S+") do if transition[word] or A.IsItemPredicate(word) or A.ItemScopeWord[word] or A.ItemVerbs.hasComplement(word) then predicate=true;break end end
		end
		-- A final finite verb can close a relative without "that".
		if not predicate and key:find(" %a+ %a+ %a+") then
			local last=key:match("(%a+)$")
			local root=last and A.ItemVerbs.lemma(last)
			predicate=root and A.ItemVerbs.actions[root]
		end
		if not (nominal or predicate) then return end
		local w,words,np,commas,genitive=makeReader(v,raw,noun,objects)
		if not w then return end
		if nominal or not next(commas) and lemma[w[#w]] then
			-- A complete item name (e.g. "silver rings") wins over a possible finite verb.
			local node=np(1,#w)
			if node and not node.site and not node.amount then return node.ja end
		end
		if predicate then return analyze(v,w,words,np,scene,describe,commas,grammar,genitive,previous) end
	end
end
