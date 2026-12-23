-- An operator belongs to one predicate. In particular, an object
-- quantifier must not negate a relative clause inside that object.
local A=PBS_TRANSLATE_X
if not A then return end
local T,V=A.engine,A.ItemVerbs
local have={has=true,have=true,had=true}
local modal={can=true,cannot=true,could=true}
local support={does=true,["do"]=true,did=true}
local negator={["not"]="not",never="never"}
local aspect={already="すでに",still="まだ",yet="まだ",just="たった今",recently="最近",
	once="一度",twice="2回",ever="これまでに",again="再び"}
local participles={wrapped="wrap",eaten="eat",buried="bury",worn="wear",torn="tear",seen="see",broken="break",written="write",drawn="draw",
	lost="lose",made="make",sent="send",sold="sell",found="find",stolen="steal",forgotten="forget",
	hidden="hide",left="leave",held="hold",bound="bind",built="build",given="give",rung="ring",cut="cut",read="read",lit="light",heard="hear",bought="buy"}
local intransitive={move={"動く","5"},dry={"乾く","5"},rust={"錆びる","1"},turn={"回る","5"},exist={"存在する","s"},open={"開く","5"},close={"閉まる","5"},
	shine={"輝く","5"},glow={"光る","5"},ring={"鳴る","5"},work={"動く","5"},
	burn={"燃える","1"},fade={"色あせる","1"},["return"]={"戻る","5"},remain={"残る","5"}}
local particles={
	give={back={"返す","5",restore=true}},leave={behind={"残す","5"}},sweep={away={"さらう","5"}},carry={away={"運び去る","5"}},
	wash={away={"流す","5"},off={"洗い落とす","5"}},paint={over={"上塗りする","s"}},cover={up={"覆い隠す","5"}},
	wear={away={"すり減る","5",result=true,erosion=true},off={"はがれる","1",result=true}},
	burn={down={"燃え尽きる","1",change=true},out={"燃え尽きる","1",change=true}},
	go={out={"消える","1",change=true}},
	fade={away={"色あせて消える","1",change=true}},
	eat={away={"むしばむ","5",erosion=true}},
	scratch={out={"削り取る","5"},off={"削り落とす","5"}},
	cross={out={"線で消す","5"}},rub={off={"こすり落とす","5"},out={"こすって消す","5"}},
	tear={up={"破り捨てる","1"},out={"破り取る","5"},off={"引きちぎる","5"}},wipe={away={"拭い去る","5"},off={"拭き取る","5"}},
}
local comparatives={older="old",newer="new",stronger="strong",weaker="weak",sharper="sharp",colder="cold",warmer="warm",
	darker="dark",brighter="bright",softer="soft",harder="hard",heavier="heavy",lighter="light"}
V.comparatives=comparatives
local relative={that=true,which=true,who=true}
local triggers={appear=true,appears=true,follow=true,follows=true,watch=true,watches=true,swept=true,covered=true,washed=true,washes=true,claimed=true,claims=true,spares=true,stole=true,drained=true,drains=true,forgot=true,whisper=true,whispered=true,swallowed=true,swallows=true,devoured=true,spared=true,robbed=true,whispers=true,steals=true,robs=true,strips=true,bears=true,leaves=true,knows=true,rusts=true,rust=true,unless=true,will=true,thirsts=true,hungers=true,except=true,excluding=true,save=true,every=true,each=true,but=true,takes=true,took=true,neither=true,hidden=true,buried=true,remember=true,remembers=true,remembered=true,must=true,might=true,may=true,cannot=true,could=true,no=true,never=true,["not"]=true,too=true,had=true,than=true,
	left=true,clings=true,cling=true,fit=true,fits=true,nobody=true,none=true,seems=true,seem=true}
-- Trace potentially nonliteral uses back to their verb, including
-- inflections that the general dictionary treats as plural nouns.
local figurative={drink=true,taste=true,draw=true,spill=true,swallow=true,devour=true,catch=true,hold=true}
local specialForms={opened="open",closed="close",moved="move",rang="ring",gave="give",kept="keep",returned="return",returns="return",dried="dry",fell="fall",falls="fall",tore="tear",swept="sweep",dries="dry",refuses="refuse",refused="refuse",refuse="refuse",robbed="rob",stripped="strip",whispers="whisper",rob="rob",robs="rob",consumed="consume",knows="know",rusts="rust",turns="turn",cuts="cut",contains="contain",opens="open",fits="fit",closes="close",unlocks="unlock",faded="fade",eats="eat",wears="wear",goes="go",went="go",gone="go",burns="burn",burned="burn",burnt="burn",
	remembers="remember",remembered="remember",caught="catch",swallowed="swallow",devoured="devour",spilt="spill"}
for root in pairs(figurative) do
	triggers[root]=true
	local plural=root..(root:match("ch$") and "es" or "s")
	specialForms[plural]=root
end
for word in pairs(specialForms) do triggers[word]=true end
A.ItemScopeWord=triggers

local function lemma(word)
	if not word or T.userLexicon[word] then return end
	local root=specialForms[word] or participles[word] or V.root(word)
	if not root then return end
	-- Some inflections also have an independent adjective entry.
	if word:sub(-2)=="ed" then
		local doubled=word:match("(%a)%1ed$")
		for _,base in ipairs({word:sub(1,-2),word:sub(1,-3),doubled and word:sub(1,-4)}) do
			if V.actions[base] or intransitive[base] or particles[base] then root=base;break end
		end
	end
	if T.userLexicon[root] then return end
	return root
end

local inference={must="に違いない",might="かもしれない",may="かもしれない",could="かもしれない"}
local function operator(w,i,j)
	local f={lead=""}
	if i<j and inference[w[i]] and (w[i+1]=="have" or (w[i+1]=="not" and w[i+2]=="have")) then
		if T.userLexicon[w[i]] then return end
		f.inference=inference[w[i]]
		f.possibility=w[i]=="could"
		i=i+1
	end
	while i<=j do
		local word=w[i]
		if T.userLexicon[word] then return end
		if modal[word] and not f.aux then
			f.aux,f.modal,f.past=true,true,word=="could"
			if word=="cannot" then f.neg="not" end
		elseif have[word] and not f.aux then
			f.aux,f.perfect,f.past=true,true,word=="had"
		elseif (support[word] or word=="will") and not f.aux then
			f.aux,f.past,f.support=true,word=="did",support[word]
		elseif not f.be and ((word=="been" and f.perfect) or (f.modal and word=="be") or (not f.aux and T.Syntax.L.BE[word])) then
			f.be,f.aux=true,true
			if not f.perfect and not f.modal then f.past=T.Syntax.L.BE[word].past end
		elseif negator[word] and not f.neg then
			f.neg=negator[word]
		elseif word=="no" and i<j and w[i+1]=="longer" and not f.neg then
			f.neg="ended";i=i+1
		elseif word=="long" and i<j and w[i+1]=="since" and f.perfect then
			f.lead=f.lead.."とうの昔に";i=i+1
		elseif aspect[word] then
			if word=="again" then f.again=true else f.lead=f.lead..aspect[word] end
		else break end
		i=i+1
	end
	while i<j and aspect[w[j]] do
		if T.userLexicon[w[j]] then return end
		if w[j]=="again" then f.again=true else f.lead=f.lead..aspect[w[j]] end
		j=j-1
	end
	if f.again then
		if f.neg=="never" then f.lead,f.neg=f.lead.."二度と","not"
		else f.lead=f.lead..aspect.again end
	end
	if i>j and not (f.perfect or f.be or f.support) then return end
	f.first,f.last=i,j
	return f
end

local function inflect(f,entry)
	local ja,class=entry[1],entry[2]
	if f.modal then
		local stem=ja=="見る" and "見え" or ja=="聞く" and "聞こえ" or T.PotentialStem(ja,class)
		local prefix=f.neg=="ended" and "もう" or f.neg=="never" and "決して" or ""
		return prefix..T.PlainPredicate({ja=stem.."る",class="1"},{past=f.past,negative=f.neg~=nil})
	end
	if f.be and not entry.result then ja,class=T.PassiveStem(ja,class).."る","1" end
	if f.inference then
		if f.possibility and f.neg=="not" then return T.PlainPast(ja,class).."はずがない" end
		local past=T.PlainPredicate({ja=ja,class=class},{past=true,negative=f.neg~=nil})
		return (f.neg=="never" and "一度も" or "")..past..f.inference
	end
	if f.perfect and f.neg=="never" then
		return "一度も"..T.PlainPast(ja,class).."ことが"..(f.past and "なかった" or "ない")
	end
	if f.completed and f.perfect and not f.be and not f.neg then return T.PlainPast(ja,class) end
	if f.perfect or f.be and not f.past and not f.neg then ja,class=T.TeForm(ja,class).."いる","1" end
	local lead=f.neg=="never" and "一度も" or f.neg=="ended" and "今はもう" or ""
	return lead..T.PlainPredicate({ja=ja,class=class},{past=f.past,negative=f.neg~=nil})
end

local function sense(base,obj)
	if base=="break" and obj.head=="seal" then return {"破る","5"} end
	if base=="wear" and (obj.head=="crown" or obj.head=="helm") then return {"かぶる","5"} end
	if base=="fit" then return {"合う","5","に"} end
	if base=="touch" then return {"触れる","1","に"} end
	if base=="draw" then
		if obj.head=="bow" then return {"引く","5"} end
		if obj.kind=="weapon" then return {"抜く","5"} end
	end
	return V.actions[base]
end

V.sense,V.lemma,V.operator,V.intransitive=sense,lemma,operator,intransitive
function V.participle(word)
	return participles[word] and not T.userLexicon[word]
end
function V.particle(word,part)
	local entry=particles[lemma(word)]
	return entry and not T.userLexicon[part] and entry[part]
end
local layers={wrap="巻かれ",cover="覆われ",line="張られ",adorn="飾られ"}
local containers={box=true,chest=true,bag=true,bottle=true,jar=true,pouch=true}
local results={blank="白紙の",intact="無傷の",open="開けた",closed="閉じた",empty="空の",unfinished="未完成の",unlocked="鍵をかけない"}
local function resultState(actor,word)
	if word=="unfinished" and (actor.head=="artist" or actor.head=="painter") then return "描きかけの" end
	return results[word]
end

-- Keep a literal reading unless both semantic roles support the metaphor.
local function metaphor(base,actor,obj)
	if not obj or not actor or not figurative[base] then return end
	if actor.kind~="person" and actor.kind~="animal" then
		if obj.kind=="light" then
			if base=="swallow" or base=="drink" or base=="devour" then return {"吸い込む","5"} end
			if base=="catch" then return {"受けて輝く","5"} end
		end
		if obj.head=="secret" and base=="hold" then return {"秘める","1"} end
	end
	if actor.kind=="weapon" and (obj.head=="blood" or obj.kind=="pigment" and obj.ja:find("血",1,true)) then
		if base=="drink" or base=="taste" then return {"吸う","5"} end
		if base=="draw" or base=="spill" then return {"流させる","1"} end
	end
end

-- Split complements by role only after binding the verb and its particle.
-- A duration can modify the event on either side of its location.
local intervals={years="長年",months="何カ月も",days="何日も",weeks="何週間も",
	hours="何時間も",decades="何十年も",centuries="何世紀も",generations="何世代も"}
local periods={year="年間",month="カ月間",week="週間",day="日間",hour="時間",century="世紀"}
local numbers={a=1,one=1,two=2,three=3,four=4,five=5,six=6,seven=7,eight=8,nine=9,ten=10}

local positions={under="の下に",beneath="の下に",behind="の裏に",inside="の中に",
	["in"]="の中に",on="の上に",near="の近くに",within="の中に"}
local placed={hide=true,bury=true,store=true,place=true,seal=true,keep=true,leave=true,lock=true}

function A.CreateItemScope(w,commas,np,property,meaning)
	local remaining=48
	local function argument(i,j)
		if i>j then return end
		local obj=np(i,j)
		if obj and not obj.site then return obj end
	end

	-- Object relatives have a gap. Bind it locally rather than letting
	-- the matrix quantifier escape into "you have ever seen".
	local function object(i,j,quantified)
		-- Keep "no [lock] [in the city]" separate from "no [city]".
		-- Japanese puts the location outside the quantified head.
		if quantified then
			for k=i+1,j-1 do
				if w[k]=="in" or w[k]=="on" then
					local item,place=argument(i,k-1),argument(k+1,j)
					if item and place and not item.amount and not place.amount then
						return {head=item.head,kind=item.kind,ja=item.ja,domain=place.ja.."の"}
					end
				end
			end
		end
		local obj=argument(i,j)
		if obj and obj.relative and obj.noun then return {head=obj.head,ja=obj.noun,relative=obj.relative} end
		if obj then return obj end
		for k=i+1,j-1 do
			local p=relative[w[k]] and k+1 or k
			if w[p]=="you" or w[p]=="i" or w[p]=="we" then
				local noun=argument(i,k-1)
				local f=operator(w,p+1,j)
				if noun and f and not f.be and f.first==f.last then
					local entry=sense(lemma(w[f.first]),noun)
					if not entry then return end
					local ja=f.perfect and not f.neg and T.PlainPast(entry[1],entry[2]) or inflect(f,entry)
					return {head=noun.head,ja=noun.ja,relative=f.lead..ja}
				end
			end
		end
	end

	local function duration(i,j)
		if i>=j or w[i]~="for" or T.userLexicon[w[i]] or T.userLexicon[w[i+1]] then return end
		local length=w[i+1]
		if intervals[length] then return intervals[length],i+1 end
		if i+2>j or T.userLexicon[w[i+2]] then return end
		local unit=w[i+2]
		if length=="many" then return intervals[unit],i+2 end
		local count=numbers[length] or length:match("^#%d+#$") or length:match("^%d+$")
		local ending=periods[(unit:gsub("s$",""))]
		if count and ending then return count..ending,i+2 end
	end
	local function adjuncts(f,i,j,base)
		local span,finish=duration(i,j)
		local location
		if span then i=finish+1
		else
			for k=math.max(i,j-2),j-1 do
				local amount,last=duration(k,j)
				if amount and last==j then span=amount;j=k-1;break end
			end
		end
		if i<=j and placed[base] and positions[w[i]] and not T.userLexicon[w[i]] then
			local point=argument(i+1,j)
			if point and not point.amount then
				location=point.ja..positions[w[i]]
				if base=="lock" and containers[point.head] and (w[i]=="in" or w[i]=="inside" or w[i]=="within")
					and f.be and not (f.neg or f.inference or f.modal) then
					f.container=true
					location=point.ja.."にしまわれ、"
				end
				if (w[i]=="under" or w[i]=="beneath") and point.ja=="床" then location="床下に" end
				i=j+1
			end
		end
		if i<=j then return end
		if span and f.relative and not f.inference then f.past=true end
		return (span or "")..(location or "")
	end

	local function predicate(i,j,actor,prior,join,rel,intensity)
		remaining=remaining-1
		if remaining<0 or i>j then return end
		local f=operator(w,i,j)
		if not f then return end
		f.relative=rel
		if intensity then f.lead=f.lead..intensity end
		f.completed=actor.question
		i,j=f.first,f.last
		-- A trailing time adjunct belongs to the event, outside any particle.
		if j>=i+2 and w[j]=="ago" and intervals[w[j-1]] and not (f.be or f.modal or f.perfect or f.inference or T.userLexicon.ago or T.userLexicon[w[j-1]]) then
			f.lead=f.lead..(w[j-1]=="years" and "何年も" or intervals[w[j-1]]).."前に"
			f.past,actor.dated=true,true
			j=j-2
		end
		local adverb=meaning.manner[w[i]]
		if adverb and i<j and not T.userLexicon[w[i]] then f.lead=f.lead..adverb;i=i+1 end
		if i<=j and not f.aux and not T.userLexicon[w[i]] and (participles[w[i]] or w[i]:find("ed$")) then
			if rel=="reduced" then
				f.aux,f.be,f.perfect=true,true,true
			elseif prior and prior.voice and not join and not rel and not actor.neg and not actor.partial then
				f.aux,f.be,f.perfect,f.past=true,true,prior.voice.perfect,prior.voice.past
				actor.sharedVoice=true
			end
		end
		if i>j then
			if join or actor.neg or actor.partial or f.modal then return end
			if prior and f.be and not f.perfect then
				if prior.basis then return prior.basis..(f.neg and "ではない" or "だ") end
				if prior.attr=="gone" and f.neg=="not" and not f.past then return "残っている" end
				if prior.attr and not f.neg then
					actor.attr=prior.attr
					return property(actor,prior.attr,f.past,actor.neg)
				end
			end
			if prior and prior.memory then return meaning.memoryGap(prior,f) end
			if prior and prior.activeEvent and (f.perfect or f.support) and not f.be and not f.inference then
				if prior.activeEvent==intransitive.fade and actor.head=="word" and actor.plural and not (T.userLexicon.words or T.userLexicon.word) then actor.ja=actor.ja:gsub("言葉$","文字") end
				actor.activeEvent=prior.activeEvent
				return f.lead..inflect(f,actor.activeEvent)
			end
			if prior and prior.event and (f.perfect or f.be and prior.voice) then
				actor.resumed=true
				f.be=true
				return f.lead..inflect(f,prior.event)
			end
			return
		end
		if prior and prior.event and f.perfect and not f.be and i==j and w[i]=="too" and not f.neg and not f.inference then
			f.be,actor.resumed=true,true
			return f.lead..inflect(f,prior.event),"も"
		end
		if f.modal and not f.be and not (actor.only or actor.anonymous or actor.neg or f.neg or i<j and (w[i+1]=="all" or w[i+1]=="every" or w[i+1]=="each")) then return end
		if actor.neg then
			if f.neg then return end
			f.neg="none"
			if f.lead=="これまでに" and not actor.anonymous then f.lead="これまで" end
		end
		local word=w[i]
		if actor.neg and f.neg=="none" and not (f.aux or f.lead~="" or join) then
			local narrow=meaning.postposed(actor,i+1,j,lemma(word))
			if narrow then return narrow,nil,"",nil,true end
		end
		if not join and not (actor.neg or actor.partial or actor.focus) then
			local perceived=meaning.appearance(actor,f,i,j)
			if perceived then return perceived end
			local concept,prefix=meaning.concept(actor,f,i,j)
			if concept then return concept,nil,prefix end
			local state,patient=meaning.change(actor,f,i,j)
			if state then return state,nil,patient.ja..(patient.case or "は"),nil,true,patient end
			if f.be and not f.modal and not f.perfect then
				if i+2<=j and (word~="empty" or w[i+1]=="but" or actor.kind=="text") and (w[i+1]=="except" or w[i+1]=="save" or w[i+1]=="but" and w[i+2]=="for") and not T.userLexicon[w[i+1]] then
					local exception=argument(w[i+2]=="for" and i+3 or i+2,j)
					local value=property(actor,word,f.past,f.neg)
					if not exception then
						local start=w[i+2]=="for" and i+3 or i+2
						for p=start+1,j-1 do
							if w[p]=="and" then
								local a=argument(start,p-1)
								local b=a and meaning.recover(p+1,j,a)
								if b and not a.amount then exception={ja=a.ja.."と"..b.ja} end
							end
						end
					end
					if exception and not exception.amount and value then
						if exception.single and actor.kind=="text" and word=="empty" and not f.neg and not f.past then
							if exception.head=="line" and exception.of and exception.ja:find("の行$") then
								return exception.ja:gsub("の行$","").."で1行だけ書かれている","には"
							end
							return exception.ja.."が1つだけ書かれている","には"
						end
						if exception.single and word=="blank" and not f.neg and f.lead=="" then
							if exception.head=="word" then return "一語を除いて"..value end
							return exception.ja.."が1つあるだけで、あとは"..value
						end
						if word=="empty" and not f.neg then return exception.ja.."が入っているだけ"..(f.past and "だった" or "だ"),"には" end
						return exception.ja.."以外は"..f.lead..value
					end
				end
				local degree=meaning.degree(actor,f,i,j)
				if degree then
					if prior and actor.det=="its" then actor.ja="その"..actor.ja end
					return degree
				end
				if word=="visible" and (w[i+1]=="on" or w[i+1]=="in") and not rel and not actor.implicit then
					local place=argument(i+2,j)
					local sight=property(actor,word,f.past,f.neg)
					if sight and place and not place.amount then
						local name=actor.det=="its" and "その"..actor.ja or actor.ja
						return name.."が"..sight,nil,place.ja.."には"..f.lead,nil,true
					end
				end
			end
		end
		if word=="bears" and not f.aux and not f.neg and not rel then
			local mark=argument(i+1,j) or np(i+1,j,1,actor)
			local value=mark and not mark.site and A.ItemReading.bearing[mark.head]
			if value and not mark.amount then
				if actor.kind=="text" and (mark.head=="name" or mark.head=="initial") then value="記されている" end
				local lead=f.lead=="まだ" and "今も" or f.lead
				return lead..mark.ja.."が"..value,"には"
			end
		end
		if word=="stained" and f.be and w[i+1]=="with" and not f.modal and not f.inference and not actor.neg and not f.neg then
			local material=argument(i+2,j)
			if material and not material.amount then return material.ja.."の染みが"..f.lead..(f.past and "付いていた" or "付いている"),"には" end
		end
		if actor.head=="seal" and word=="intact" and f.be and i==j and not f.perfect and not f.modal and not T.userLexicon.seal then
			local state=property(actor,word,f.past,f.neg)
			if state then actor.ja=actor.ja:gsub("^印章$","封印");return f.lead..state end
		end
		if actor.head=="seal" and actor.ja and actor.ja:find("印章$") and word=="broken" and f.be and not actor.partial and not T.userLexicon.seal then
			actor.ja=actor.ja:gsub("印章$","封印")
			if not f.perfect and not f.modal and i==j and (not f.neg or f.neg=="not" or f.neg=="none") then
				return f.lead..T.PlainPredicate({ja="破れている",class="1"},{negative=f.neg~=nil,past=f.past})
			end
		end
		-- "long" locates the onset of a resulting state in the distant past.
		if f.be and not (f.modal or f.perfect or f.neg or f.inference or actor.partial or join) and i+1==j and word=="long" and not T.userLexicon[w[j]] then
			local state=w[j]
			local result=state=="dead" and actor.kind=="person" and "亡くなって"
				or state=="gone" and (actor.kind=="person" and "姿を消して" or "なくなって")
				or state=="forgotten" and "忘れ去られて" or state=="lost" and "失われて"
			if result then return f.lead.."とうの昔に"..result..(f.past and "いた" or "いる") end
		end
		-- For a property, negate the state itself. A partial quantifier
		-- instead scopes over the complete affirmative proposition.
		if f.be and not f.modal and not f.perfect and i==j and not join then
			if actor.except and not f.neg then
				local state=property(actor,word,f.past)
				if state then return f.lead..state end
			elseif actor.partial and not f.neg then
				local state=property(actor,word,f.past)
				if state then return f.lead..state:gsub("だ$","な").."わけではない" end
			elseif f.neg=="not" or f.neg=="none" then
				local state=property(actor,word,f.past,true)
				if state then actor.attr=word;return f.lead..state end
			end
		end
		if actor.partial and not (f.be and f.perfect and not f.neg) then return end
		if join and (not f.be or not f.perfect or join~=i+1) then return end
		local adj=word=="as" and i+1 or i
		if f.be and not f.perfect and not f.modal and adj+2<=j and w[adj+1]=="as" then
			local quality=property(actor,w[adj],f.past,f.neg)
			if not quality then return end
			local ref=argument(adj+2,j)
			local basis=ref and ref.ja
			if adj+3==j and w[adj+2]=="it" and (w[j]=="looks" or w[j]=="seems") then basis="見た目" end
			if basis then actor.simile=true;return f.lead..basis..(f.neg and "ほど" or "のように")..quality end
		end
		if f.be and not f.perfect and not f.modal and comparatives[word] and w[i+1]=="than" then
			local other=meaning.recover(i+2,j,actor) or argument(i+2,j)
			local quality=property(actor,comparatives[word],f.past,f.neg)
			if other and quality then
				if other.attached or actor.attached then return other.ja.."よりも"..f.lead..quality end
				return f.lead..quality,"のほうが",other.ja.."より"
			end
		end
		local base=lemma(word)
		if not base then return end
		if not f.aux and not f.past then
			local _,past=V.root(word)
			f.past=past or participles[word] and word~="read" or word:find("ed$")~=nil
		end
		if base=="fall" or base=="return" then
			local adjunct,motion=meaning.motion(actor,f,base,i,j,prior)
			if motion then return f.lead..adjunct..inflect(f,motion) end
		end
		if (base=="look" or base=="seem") and w[i+1]=="like" and not f.aux and not f.neg then
			local likeness=argument(i+2,j)
			if likeness and not likeness.amount then
				actor.basis=likeness.ja
				return f.lead..likeness.ja..(f.past and "に見えた" or "に見える")
			end
		end
		if base=="seem" and i+3==j and w[i+1]=="to" and w[i+2]=="be" and not f.aux and not f.neg then
			local adj=property(actor,w[j])
			if adj then return f.lead..adj:gsub("だ$","な").."ようだ" end
		end
		local entry
		if not (f.be or actor.neg or actor.partial or actor.focus or join) and i+3<=j then
			local complement,obj=V.complement(w,i,j,argument)
			if complement then
				local action=sense(base,obj)
				if base=="send" and obj.head=="letter" then action={"出す","5"} end
				return f.lead..complement..obj.ja.."を"..inflect(f,action)
			end
		end
		local particle=particles[base]
		if particle and i<j then
			if particle[w[i+1]] and not T.userLexicon[w[i+1]] then entry=particle[w[i+1]];i=i+1
			elseif particle[w[j]] and not T.userLexicon[w[j]] then entry=particle[w[j]];j=j-1 end
		end
		if f.be then
			if actor.head=="seal" and (base=="cut" or base=="tear") and not T.userLexicon.seal then
				actor.ja=actor.ja:gsub("^印章$","封印")
			end
			if f.past and i+2<=j and not (entry or join or f.perfect or f.neg or f.modal or f.inference or actor.neg
				or actor.partial or actor.focus or actor.except) and (participles[word] or word:find("ed$")) then
				local result=V.passiveRoles(w,i,j,argument,actor)
				if result then return f.lead..result end
			end
			if entry and entry.change then return end
			if base=="wash" and entry and (f.neg or i==j) and w[i]=="away" then entry={"洗い流す","5"} end
			-- Simple copulas may describe a state, e.g. a broken lock.
			local by=w[i+1]=="by"
			local nobody=by and (i+2==j and w[j]=="nobody" or i+3==j and w[i+2]=="no" and w[j]=="one")
			-- A written mark can be on a surface, or made with a medium.
			-- Only a surface licenses the resulting state in a simple passive.
			if base=="write" and not entry and (w[i+1]=="in" or w[i+1]=="on") and i+2<=j
				and not (f.modal or f.inference or actor.partial or actor.neg or T.userLexicon[w[i+1]]) then
				local surface=argument(i+2,j)
				if surface and (surface.kind=="text" or surface.kind=="weapon" or surface.head=="stone" or surface.head=="wall")
					and not (surface.amount or surface.site) then
					local lead=f.lead=="まだ" and "今も" or f.lead
					local state=T.PlainPredicate({ja="記されている",class="1"},{negative=f.neg~=nil,past=f.past})
					return lead..surface.ja.."に"..state
				end
			end
			local explicitPlace=placed[base] and i<j and positions[w[i+1]]
			-- A material is the layer surrounding an object, not the
			-- location where an action was performed.
			if not f.neg and not f.modal and not f.inference and not actor.partial and not actor.focus
				and not rel and (w[i+1]=="in" or w[i+1]=="with") then
				local layer=layers[base]
				local material=layer and argument(i+2,j)
				if material and not material.amount and (participles[word] or word:find("ed$")) then
					local ending=f.past and "ていた" or "ている"
					if base=="cover" or base=="adorn" then
						return f.lead..material.ja..(base=="cover" and "に" or "で")..layer..ending
					end
					return material.ja.."が"..f.lead..layer..ending,"には"
				end
			end
			if base=="wear" and word=="worn" and i==j and not entry and (actor.kind=="text" or actor.head=="map" or actor.head=="cover") then
				return f.lead..T.PlainPredicate({ja="すり切れている",class="1"},{past=f.past,negative=f.neg~=nil})
			end
			if not f.perfect and not f.neg and not f.modal and not nobody and not entry and not actor.sharedVoice and not explicitPlace and not (f.past and i==j and commas[j] and (participles[word] or word:find("ed$"))) then return end
			if not entry and not (participles[word] or word:find("ed$")) then return end
			if base=="leave" and i+1==j and not f.neg and not f.inference and resultState(actor,w[j]) then
				local state=resultState(actor,w[j])
				local event=w[j]=="blank" and "まま残され" or "ままになっ"
				return f.lead..state..event..(f.past and "ていた" or "ている")
			end
			entry=entry or sense(base,actor)
			if not entry then return end
			if actor.head=="word" and base=="write" and not T.userLexicon.words then actor.ja=actor.ja:gsub("言葉$","文字") end
			if actor.partial then
				if i~=j or f.neg or f.modal then return end
				local past=T.PassiveStem(entry[1],entry[2]).."た"
				return f.lead..past.."わけでは"..(f.past and "なかった" or "ない")
			end
			if (i<j and w[i+1]=="or") or join then
				if i+2>j or not f.perfect or not (participles[w[i+2]] or w[i+2]:find("ed$")) then return end
				local other=lemma(w[i+2])
				local second=other and sense(other,actor)
				if not second then return end
				local earlier=T.PassiveStem(entry[1],entry[2])
				if entry.result or f.inference then return end
				if not join and f.neg=="not" and i+2==j then
					return f.lead..earlier.."ても"..T.PassiveStem(second[1],second[2]).."ても"..(f.past and "いなかった" or "いない")
				end
				if not join and f.neg=="never" and i+2==j then
					return "一度も"..earlier.."たり"..T.PassiveStem(second[1],second[2]).."たりしたことが"..(f.past and "なかった" or "ない")
				end
				if join and not f.neg then
					if i+2==j then return f.lead..earlier.."、"..inflect(f,second) end
					if i+4==j and w[j-1]=="many" and w[j]=="times" then
						return f.lead.."何度も"..earlier.."ては"..inflect(f,second)
					end
				end
				return
			end
			local agent=adjuncts(f,i+1,j,base)
			if not agent then
				local case=({by="に",["in"]="で",with="で",on="に",from="から"})[w[i+1]]
				if nobody and not f.neg then
					agent,f.neg="誰にも","none"
				else
					local only=by and not f.neg and meaning.set(i+2,j)
					if only and only.only and only.people and f.perfect and not f.inference then
						return only.except.."しか"..f.lead..T.PlainPast(entry[1],entry[2]).."ことが"..(f.past and "なかった" or "ない")
					end
					local ob=argument(i+2,j)
					if not case or not ob or ob.amount or nobody then return end
					if by and f.relative and ob.kind=="person" and f.inference and not f.neg then
						f.be=false
						return ob.ja.."が"..f.lead..inflect(f,entry)
					end
					if by and entry.erosion then
						agent=meaning.cause(ob)..case
						if base=="wear" then entry={"削る","5"} end
					end
					if by and base=="wash" and ob.kind~="person" then
						if actor.kind=="pigment" and f.perfect and not (f.inference or f.past or f.neg or f.modal) then
							local effect=V.impact(ob,base,actor,true,f.lead,w[i])
							if effect then return effect end
						end
						case="で"
					end
					if f.neg and by and (ob.head=="anyone" or ob.head=="anybody") then
						agent="誰にも"
					elseif not agent then agent=ob.ja..case end
				end
			end
			if actor.except and base=="seal" and not actor.neg and not f.inference then
				return agent..f.lead.."封がされて"..(f.past and "いた" or "いる"),"に"
			end
			if f.container then entry={"鍵をかける","1"} end
			actor.event=entry
			actor.locative=placed[base]
			actor.voice={past=f.past,perfect=f.perfect,neg=f.neg}
			return agent..f.lead..inflect(f,entry)
		end
		if not entry and base~="remember" and base~="forget" and not f.be and not actor.neg and not f.past and not join and f.lead==""
			and (not f.aux and not f.neg or f.modal and (not f.neg or f.neg=="not" and w[i+1]=="anything")) then
			local set=meaning.set(i+1,j,f.neg,actor)
			if set then return meaning.exceptObject(base,actor,set,rel) end
		end
		if entry and entry.restore and not (actor.neg or actor.partial or f.inference or f.modal or join) then
			local target=argument(i+1,j)
			if target and not target.amount then
				if not (f.neg or f.perfect) then actor.restore,actor.past=entry,f.past end
				return f.lead..target.ja.."を"..inflect(f,entry)
			end
		end
		if entry and entry.change and i==j then
			actor.change=true
			if not (actor.neg or f.modal or f.inference) then actor.activeEvent=entry end
			if actor.dated and actor.ja=="炎" and actor.head=="fire" and base=="go" and not T.userLexicon.fire then actor.ja="火" end
			if (actor.head=="torch" or actor.head=="candle") and base=="go" then actor.ja=actor.ja.."の火" end
			if f.neg=="never" and not f.perfect and not f.past and not f.modal then
				f.neg="not"
				return f.lead.."決して"..inflect(f,entry)
			end
			return f.lead..inflect(f,entry)
		end
		if base=="know" and actor.only and not f.perfect and not f.modal then
			local target=argument(i+1,j)
			if target and not target.amount then return target.ja.."を知ら"..(f.past and "なかった" or "ない") end
		end
		if base=="forget" or base=="remember" then
			local memory=meaning.memory(actor,f,base,i+1,j,prior)
			if memory then return memory end
		end
		if entry and entry.erosion and i<j and not actor.neg and not actor.focus then
			local target=argument(w[i+1]=="at" and i+2 or i+1,j)
			if not target or target.amount or actor.kind=="person" or actor.kind=="animal" then return end
			local cause=meaning.cause(actor)
			f.be=true
			local action=base=="wear" and {"削る","5"} or entry
			return cause.."に"..f.lead..inflect(f,action),nil,target.ja.."は",nil,true
		end
		if i==j and intransitive[base] and (f.past or f.neg or f.perfect or actor.neg or
			(base=="open" or base=="close" or base=="turn" or base=="rust") and not f.modal) then
			if base=="exist" and f.neg=="ended" and not rel then f.neg="not";f.lead=f.lead.."もう" end
			if f.neg=="never" and not f.perfect and not f.past and not f.modal and base=="rust" then f.neg="not";f.lead=f.lead.."決して" end
			if actor.neg and actor.head=="trace" and base=="remain" then return "少しも"..T.PlainPredicate({ja="残っている",class="1"},{negative=true,past=f.past}) end
			if not (actor.neg or f.modal or f.inference) then actor.activeEvent=intransitive[base] end
			if base=="fade" and actor.head=="paint" and actor.ja=="塗料" and f.perfect and not (f.modal or f.neg or f.past or f.inference or actor.implicit or T.userLexicon.paint) then
				actor.picture="絵の具は"..f.lead..T.PlainPast(intransitive[base][1],intransitive[base][2])
			end
			return f.lead..inflect(f,intransitive[base])
		end
		if entry and entry.change then return end
		if not (entry or f.neg or f.perfect or actor.neg or w[i+1]=="no" or base=="leave" or base=="cling" or figurative[base]) then return end
		local start=i+1
		local none=w[start]=="no"
		local any=f.neg and w[start]=="any"
		if none or any then start=start+1 end
		if none and base=="make" then return end
		if base=="cling" and w[start]=="to" and actor.amount and not f.aux and not f.neg then
			local place=argument(start+1,j)
			if place then return actor.amount.."だけ残っている","が",place.ja.."には" end
		end
		if base=="leave" and not entry and not f.aux and not f.neg and not none then
			local obj=argument(start,j-1)
			if not obj then return end
			local state=resultState(actor,w[j])
			if state then return f.lead..obj.ja.."を"..state.."ままに"..(word=="left" and "した" or "する") end
		end
		local obj=object(start,j,none or any)
		if not obj and actor.theme and not (none or any) then
			local bound=np(start,j,1,actor.theme)
			if bound and bound.attached then obj=bound; f.lead="、"..f.lead end
		end
		-- An inanimate object pronoun can refer to the preceding verb's
		-- theme rather than its subject. Require agreement and a licensed
		-- sense. Never repeat an item link or numeric placeholder.
		if prior and prior.theme and start==j and w[start]=="it" and not T.userLexicon.it
			and not prior.theme.plural and not prior.theme.ja:find("#",1,true)
			and metaphor(base,actor,prior.theme) then obj=prior.theme end
		if not obj or obj.amount or none and f.neg or entry and entry.erosion then return end
		if base=="see" and obj.ja=="日の光" and actor.kind~="person" and actor.kind~="animal" and f.perfect and f.neg=="never" then
			return inflect(f,{"日の目を見る","1"})
		end
		if base=="see" and obj.ja=="よい時代" and f.perfect and not f.neg then
			local change=actor.kind=="person" and "すっかり年を取った" or "すっかり傷んでいる"
			return "今では"..change,"も"
		end
		if base=="lose" and obj.det=="its" and f.perfect and not (f.inference or f.neg or f.past or actor.focus) then
			local value=actor.kind=="instrument" and obj.head=="voice" and not T.userLexicon.voice and "音" or obj.ja
			actor.transitive={"失う","5"}
			return f.lead..value.."を失った"
		end
		local figure=metaphor(base,actor,obj)
		if base=="hold" and (containers[actor.head] or actor.kind=="vessel") and not (obj.relative or f.aux or f.neg or none) then
			return f.lead..obj.ja.."が"..(f.past and "入っていた" or "入っている"),"には"
		end
		if not figure and figurative[base] and not f.aux and not f.neg and not none then return end
		entry=entry or figure or sense(base,obj)
		if not entry then return end
		if none or actor.neg then f.neg="none" end
		local case=entry[3]=="に" and "に" or "を"
		if none or any then case=case=="に" and "にも" or "も" end
		local target=(obj.domain or obj.relative or "")..((none or any) and "どの" or "")..obj.ja..case
		if actor.only and actor.people and f.past and not (f.perfect or f.modal or f.aux) then
			return f.lead..target..T.PlainPast(entry[1],entry[2]).."のは"..actor.except.."だけだ",nil,"",nil,true
		end
		if actor.only and f.perfect and not f.inference and (f.lead=="これまで" or f.lead=="") then
			return target..T.PlainPast(entry[1],entry[2]).."ことが"..(f.past and "なかった" or "ない")
		end
		if actor.anonymous and f.perfect and f.lead=="これまでに" then
			return obj.ja.."は誰も"..T.PlainPast(entry[1],entry[2]).."ことが"..(f.past and "なかった" or "ない")
		end
		if f.neg=="never" and f.perfect and figure then
			return "一度も"..target..T.PlainPast(entry[1],entry[2]).."ことが"..(f.past and "なかった" or "ない")
		end
		if f.neg=="ended" then
			f.neg="not"
			return "今はもう"..target..inflect(f,entry)
		end
		return f.lead..target..inflect(f,entry),nil,nil,none and obj.relative
	end

	-- Paired degrees have a shared implicit subject. Keep the negative
	-- potential on each infinitive, then join the non-final predicates.
	local function excess(i,j)
		local parts={}
		while i<=j do
			if w[i]~="too" or w[i+2]~="to" or i+3>j then return end
			local adj,base=w[i+1],lemma(w[i+3])
			if not base or T.userLexicon[adj] then return end
			local quality=property({},adj)
			local action=sense(base,{})
			if not quality or not action or not quality:find("い$") then return end
			local effect=T.PotentialStem(action[1],action[2]).."ない"
			-- An attractive quality discourages a destructive or costly
			-- action. It does not make the action physically impossible.
			if (adj=="beautiful" or adj=="precious" or adj=="valuable") and
				(base=="sell" or base=="break" or base=="destroy" or base=="use") then
				effect=action[1].."気にもなれない"
			end
			local ja=quality:sub(1,-4).."すぎて"..effect
			i=i+4
			if i<=j then
				if w[i]=="and" or w[i]=="but" then i=i+1
				elseif not commas[i-1] then return end
				if i>j then return end
				ja=ja:sub(1,-7).."ず"
			end
			parts[#parts+1]=ja
		end
		return table.concat(parts,"、")
	end
	local function existential(i,j)
		local be=T.Syntax.L.BE[w[i+1]]
		if not be then return end
		local start=i+2
		local still=w[start]=="still"
		if still then start=start+1 end
		local neg=w[start]=="no"
		if neg then start=start+1 end
		for k=start+1,j-1 do
			if w[k]=="on" or w[k]=="in" then
				local obj,place=argument(start,k-1),argument(k+1,j)
				if obj and place then
					local noun=obj.head=="word" and "文字" or obj.ja
					local result=neg and (be.past and "なかった" or "ない")
						or still and (be.past and "残っていた" or "残っている") or (be.past and "あった" or "ある")
					return place.ja.."には"..(still and "まだ" or "")..noun.."が"..(obj.amount or "")..result,obj
				end
			end
		end
	end

	-- The noun node is memoized. Keep quantifiers, chosen sense and
	-- ellipsis support on a local copy so a failed split cannot leak.
	local function actorAt(i,j,prior)
		if i>j then return end
		if i==j and (w[i]=="it" or w[i]=="they") then
			if prior then return {head=prior.head,kind=prior.kind,ja=prior.ja,plural=prior.plural,implicit=true} end
			return {head=w[i],ja=w[i]=="it" and "これ" or "これら"}
		end
		local op=w[i]
		if op=="except" or op=="save" or op=="excluding" then
			for k=i+1,j-2 do
				if commas[k] and (w[k+1]=="every" or w[k+1]=="all" or w[k+1]=="each") then
					local left=argument(w[i+1]=="for" and i+2 or i+1,k)
					local obj=argument(k+2,j)
					if left and obj and not (left.amount or obj.amount or T.userLexicon[op]) then
						return {ja=left.ja.."以外の"..obj.ja.."はすべて",kind=obj.kind,head=obj.head,exception=true,plural=true}
					end
				end
			end
		end
		local group=meaning.set(i,j)
		if group then
			if group.only then
				group.ja,group.neg=group.except.."しか",true
			elseif group.single then
				if not group.except:find("つ$") then
					group.ja=group.except.."を除いて"..group.ja.."はすべて"
					group.single=false
				else group.ja=group.except.."を除いてすべての"..group.ja end
			else group.ja=group.except.."以外はどの"..group.ja.."も" end
			group.exception=not group.single
			return group
		end
		if prior and i+3<=j and w[j]=="it" and not T.userLexicon.it and positions[w[j-1]] and placed[lemma(w[j-2])] then
			local item=argument(i,j-3)
			local action=item and sense(lemma(w[j-2]),item)
			if action and not item.amount then
				local position=positions[w[j-1]]:gsub("^の","")
				return {head=item.head,kind=item.kind,ja=position..T.PassiveStem(action[1],action[2]).."た"..item.ja}
			end
		end
		if op=="one" and i<j and not T.userLexicon.one then
			local item=argument(i+1,j)
			if item and not (item.amount or item.plural or item.kind=="person" or item.kind=="animal") then
				return {head=item.head,kind=item.kind,ja="一つの"..item.ja,singleMember=true}
			end
		end
		local ellipsis=meaning.recover(i,j,prior)
		if ellipsis then return ellipsis end
		if op=="all" and w[i+1]=="but" and not T.userLexicon[op] and not T.userLexicon.but then
			local except=argument(i+2,j)
			if except and not except.amount then return {ja=except.ja.."を除いてすべて",exception=true,plural=true} end
			return
		end
		if prior and i+1==j and op=="the" and (w[j]=="first" or w[j]=="last") and prior.head then
			local noun=argument(i,j)
			if not noun and prior.ja:find("の",1,true) then
				local tail=prior.ja:match("^最初の(.+)$") or prior.ja:match("^最後の(.+)$")
				if tail then return {head=prior.head,kind=prior.kind,ja=(w[j]=="last" and "最後の" or "最初の")..tail} end
			end
		end
		if op=="neither" and not T.userLexicon.neither then
			for k=i+2,j-1 do
				if w[k]=="nor" and not T.userLexicon.nor then
					local left,right=argument(i+1,k-1),argument(k+1,j)
					if left and right and not left.amount and not right.amount then
						return {head=left.head,kind=left.kind==right.kind and left.kind or nil,
							ja=left.ja.."も"..right.ja,neg=true,plural=true}
					end
				end
			end
			return
		end
		if op=="nobody" and i==j or op=="no" and w[i+1]=="one" and i+1==j then
			return {ja="誰",kind="person",anonymous=true,neg=true}
		end
		local partial=op=="not" and (w[i+1]=="all" or w[i+1]=="every")
		local single=op=="not" and w[i+1]=="one"
		local none=op=="no" or op=="none" or single
		if partial or single then i=i+2 elseif none or op=="only" then i=i+1 end
		if (partial or single or op=="none") and w[i]=="of" then i=i+1 end
		local noun=argument(i,j)
		if not noun then return end
		local lead=partial and "すべての" or none and noun.head~="trace" and "どの" or ""
		local name=lead..noun.ja
		if (partial or none) and noun.det=="these" then
			name=noun.ja..(partial and "すべて" or "のどれ")
		end
		return {head=noun.head,kind=noun.kind,ja=name,amount=noun.amount,det=noun.det,attached=noun.attached,theme=noun.theme,
			neg=none,partial=partial,focus=op=="only",plural=noun.plural}
	end

	-- Supply the same predicate analysis to embedded questions without a
	-- topic marker. The embedding reader assigns the subject particle.
	local function embedded(i,j,prior,who)
		if who then
			if have[w[i]] and w[i+1]~="been" then
				local person={kind="person",ja="誰",question=true}
				local result,case,prefix,attr=predicate(i,j,person,prior)
				if result and not (case or prefix or attr) then return person,result end
			end
			return
		end
		if prior and prior.sentence and i+1==j and (w[i]=="it" and not prior.plural or w[i]=="they" and prior.plural)
			and not T.userLexicon[w[i]] then
			local base,past=V.root(w[j])
			local verb=base=="go" and {"行く","5"} or V.intransitive[base]
			if verb and past then
				return {locative=base=="go",implicit=true},T.PlainPast(verb[1],verb[2]),true
			end
		end
		for k=i+1,j do
			if have[w[k]] or modal[w[k]] or negator[w[k]] or triggers[w[k]] or support[w[k]] then
				local noun=actorAt(i,k-1,prior)
				if noun and not noun.neg and not noun.focus and not noun.partial then
					local result,case,prefix,attr=predicate(k,j,noun,prior)
					if result and not (case or prefix or attr) then return noun,result,noun.implicit end
				end
			end
		end
	end
	local function scope(i,j,prior,join,intensity)
		if remaining<=0 or i>=j then return end
		if not join then
			if w[i]=="no" then
				local missing,subject=meaning.absent(i,j)
				if missing then return missing,subject end
			end
			if w[i]=="there" then return existential(i,j) end
			local continued,nextItem=meaning.continuation(prior,i,j)
			if continued then return continued,nextItem end
			if prior and prior.memory and not prior.sentence then
				local op=operator(w,i,j)
				local base=op and op.first<=j and lemma(w[op.first])
				if base=="remember" or base=="forget" then
					local actor={head=prior.head,kind=prior.kind,ja=prior.ja,plural=prior.plural,implicit=true}
					local value=predicate(i,j,actor,prior)
					if value then return value,actor end
				end
			end
			if prior and prior.attr=="gone" and w[i]=="not" and not T.userLexicon[w[i]] then
				local obj=argument(i+1,j)
				if obj and not obj.amount then return obj.ja.."は残っている",obj end
			end
			if prior and prior.transitive and w[i]=="not" and not T.userLexicon[w[i]] then
				local obj=argument(i+1,j)
				if obj and not obj.amount then
					local noun=obj.det=="its" and obj.ja:gsub("^その","") or obj.ja
					return noun.."は"..T.TeForm(prior.transitive[1],prior.transitive[2]).."いない",prior
				end
			end
			if prior and prior.force and V.lemma(w[i])=="spare" and not T.userLexicon[w[i]] then
				local obj=argument(i+1,j)
				if obj and not obj.amount then
					local name=obj.head=="seal" and not T.userLexicon.seal and "封印" or obj.ja
					return name.."は無事だった",obj
				end
			end
			if prior and prior.contrast and w[i]=="not" then
				local obj=argument(prior.prep and w[i+1]==prior.prep and i+2 or i+1,j)
				if obj and not obj.amount then return obj.ja.."は"..prior.contrast,obj end
			end
			if w[i]=="too" then return excess(i,j) end
			-- Ellipsis can strand the negative before or after its argument.
			-- Only "nor" carries over the preceding negative operator.
			if prior and prior.event and prior.voice and not T.userLexicon[w[i]] then
				local nor=w[i]=="nor" and have[w[i+1]] and prior.voice.neg
				local a,b
				if nor then a,b=i+2,j
				elseif w[i]=="not" then a,b=i+1,j
				elseif w[j]=="not" and not T.userLexicon[w[j]] then a,b=i,j-1 end
				local obj=a and actorAt(a,b,prior)
				if obj and not (obj.neg or obj.focus or obj.partial or obj.implicit or obj.amount) then
					local f={be=true,perfect=prior.voice.perfect,past=prior.voice.past,neg=nor or "not"}
					obj.resumed,obj.inverted=true,nor
					return obj.ja..(nor and "も" or "は")..inflect(f,prior.event),obj
				end
			end
			if prior and w[i]=="not" and not T.userLexicon[w[i]] then
				local value=meaning.degree(prior,{neg="not",lead=""},i+1,j)
				if value then return value,prior end
			end
			if prior and prior.event and negator[w[i]] then
				-- "has been opened but never used": share the auxiliaries,
				-- not the polarity of the preceding description.
				local f=operator(w,i,j)
				if f and f.first==f.last and (participles[w[j]] or w[j]:find("ed$")) then
					local entry=sense(lemma(w[j]),prior)
					if entry then
						f.be,f.perfect=true,true
						return f.lead..inflect(f,entry),prior
					end
				end
			end
			for k=i+1,j-1 do
				if w[k]=="nobody" or w[k]=="anyone" or w[k]=="no" and w[k+1]=="one" then
					local noun=argument(i,relative[w[k-1]] and k-2 or k-1)
					local f=operator(w,k+(w[k]=="no" and 2 or 1),j)
					if noun and f and f.perfect and not f.be and not f.neg and f.first==f.last then
						local entry=sense(lemma(w[j]),noun)
						if entry then
							f.neg=w[k]~="anyone" and "never" or nil
							return (f.neg and "誰も" or "誰でも")..T.PlainPast(entry[1],entry[2]).."ことが"..(f.neg and "ない" or "ある")..noun.ja,noun
						end
					end
				end
				if (w[i]=="a" or w[i]=="an") and participles[w[k]] and placed[participles[w[k]]] and
					(positions[w[k+1]] or w[k+1]=="for") then
					local noun=actorAt(i,k-1)
					local rel=noun and predicate(k,j,noun,nil,nil,"reduced")
					if rel then return rel..noun.ja,noun end
				end
				if (relative[w[k]] or w[k]=="nobody" or w[k]=="no" or w[k]=="only") and w[j-1]=="can" then
					local noun=argument(i,k-1)
					local restriction=noun and meaning.restrict(relative[w[k]] and k+1 or k,j,noun)
					if restriction then return restriction..noun.ja,noun end
				end
				if relative[w[k]] then
					local noun=actorAt(i,k-1)
					local rel=noun and predicate(k+1,j,noun,nil,nil,true)
					if rel then return rel..noun.ja,noun end
				end
			end
		end
		for k=i+1,j do
			local tok=w[k]
			if have[tok] or not join and (k<j-2 and V.hasComplement(tok) or support[tok] or modal[tok] or tok=="looks" or T.Syntax.L.BE[tok] or negator[tok] or tok=="no"
				or triggers[tok] or aspect[tok] and triggers[w[k+1]] or prior and prior.voice and (meaning.manner[tok] or participles[tok] or tok:find("ed$")) or w[k+1]=="no" or w[i]=="no" or w[i]=="none" or w[i]=="neither") then
				local actor=actorAt(i,k-1,prior)
				if actor then
					local ja,case,prefix,attributive,inverted,patient=predicate(k,j,actor,prior,join,nil,intensity)
					if ja then
						if inverted then return prefix..ja,patient or actor end
						if attributive then return ja..actor.ja.."だ",actor end
						if actor.anonymous and ja:find("誰も",1,true) then return ja,actor end
						local indefinite=actor.head=="someone" or actor.head=="somebody" or actor.det=="a" or actor.det=="an"
						local particle=actor.exception and "" or actor.partial and "が" or actor.focus and "だけが" or actor.neg and (actor.head=="trace" and "は" or "も") or case or indefinite and "が" or "は"
						local topic=actor.implicit and "" or actor.ja..particle
						return (prefix or "")..topic..ja,actor
					end
				end
			end
		end
	end
	return scope,embedded,duration
end
