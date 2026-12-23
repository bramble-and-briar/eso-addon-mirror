-- Semantic composition for chat that the high precision readers left open.
-- Work on lexical tokens, before longest-match lookup turns a direction
-- into a verb or consumes a preposition needed by the next constituent.
local T = PBsTranslateX
local D = {}
T.Discourse = D

local function set(words)
	local t = {}
	for w in words:gmatch("%S+") do t[w] = true end
	return t
end
local be = set("am is are was were been be")
local aux = set("am is are was were do did does can could would will should have has had")
local outage=set("disconnected kicked booted")
local past = set("was were did had")
local det = set("a an the")
local indefinite=set("one ones others rest")
local owner = {our="味方の", their="敵の", my="私の", your="あなたの"}
local possessive = {ours="our", theirs="their", yours="your"}
local generalOwner = {our="私たちの",their="彼らの",my="私の",your="あなたの"}
local function prefixFor(w,who)
	return (w.cyro and owner or generalOwner)[who] or ""
end
local people = set("healer tank dps runner player players team group party friend friends leader")
local npc = set("guard guards merchant merchants vendor vendors captain soldier soldiers villager villagers prisoner prisoners refugee refugees scout scouts")
local persons = {i="私",we="私たち",you="あなた",he="彼",she="彼女",they="彼ら",it="それ",
	me="私",us="私たち",him="彼",her="彼女",them="彼ら",everyone="みんな",anyone="誰か",
	someone="誰か",who="誰",others="ほかの人たち",rest="残り",nobody="誰も"}
local adverbs = {still="まだ",already="もう",again="また",now="今",just="たった今",finally="ようやく",
	only="だけ",yet="まだ",also="も",probably="たぶん"}
local placePrep = {at="",["in"]="の中",inside="の中",outside="の外",near="の近く",by="のそば",
	behind="の裏",around="の周り",on=""}
local motion = {go={"行く","5"},head={"向かう","5"},move={"移動する","s"},run={"走る","5"},
	ride={"馬で向かう","5"},walk={"歩いて向かう","5"},come={"来る","k"},returning={"戻る","5"},
	leave={"立ち去る","5"},arrive={"着く","5"},reach={"着く","5"},stay={"残る","5"},
	wait={"待つ","5"},hide={"隠れる","1"},pass={"通り過ぎる","1"},follow={"ついていく","5"}}
motion["return"] = motion.returning
local particle = {back=true,up=true,ahead=true,away=true,off=true,past=true}
local compass={n="北",s="南",e="東",w="西",north="北",south="南",east="東",west="西",
	nw="北西",ne="北東",sw="南西",se="南東"}
local function span(w,a,b)
	return table.concat(w," ",a,b)
end
local function tags(w,a,b)
	local id=a*64+b
	if w.tagged[id] then return w.tagged[id] end
	local tokens = {}
	for i=a,b do tokens[#tokens+1] = w.tokens[i] end
	w.tagged[id]=T.Tag(tokens,w.domain)
	return w.tagged[id]
end
local function copy(t)
	local result = {}
	for k,v in pairs(t or {}) do result[k]=v end
	return result
end
local function named(ja,key,kind)
	return {ja=ja,id=key,kind=kind}
end

-- Anaphora is restricted to a single accessible antecedent. Do not retain
-- other players' messages, infer an owner from a place, or reuse questions.
-- "farm" is normally a verb in chat and "mine" a pronoun. A
-- determiner or destination preposition licenses their place readings.
local uiPlaces=T.UIPlaces
local location
local function nominal(w,a,b,prior)
	if a>b or b-a>7 then return end
	local word=w[a]
	if (word=="ones" or word=="one") and prior and prior.head and a==b then return prior end
	if a==b and possessive[word] and prior and prior.head then
		local who=possessive[word]
		return named(prefixFor(w,who)..prior.head,word,prior.kind)
	end
	if a==b and word=="it" and prior and prior.kind~="people" then return prior end
	if det[word] and a<b then
		a=a+1; word=w[a]
		if w.domain and a==b and uiPlaces[word] then return named(uiPlaces[word],word,"place") end
	end
	if a==b and persons[word] then return named(persons[word],word,word=="it" and "thing" or "people") end
	if a==b and (word=="this" or word=="that") then return named(word=="this" and "これ" or "あれ",word,"thing") end
	if b==a+1 and w[b]=="else" and persons[word] then return named("ほかに"..persons[word],word,"people") end
	if indefinite[word] and a<b and placePrep[w[a+1]] then
		local at=location(w,a+1,b)
		if at then return named(at.."にいた人",word,"people") end
	end
	local own = owner[word] and word
	if own then a=a+1 end
	if a>b then return end
	local key=span(w,a,b)
	if not w.cyro and T.cyrodiilLexicon[key] then
		local common=w.domain and T.LookupUI(key) or T.lexicon[key]
		if not common or common.pos~="n" then return end
	end
	local label,kind
	if w.cyro then label,kind=T.CyroChat.Nominal(key) end
	if w.cyro and (key=="queue" or key=="q") then label,kind="入場待ち","queue" end
	if kind=="unit" then return not own and named(label,key,kind) or nil end
	if w.cyro and (key=="fc" or key=="camp" or key=="forward camp") then label,kind="前線キャンプ","camp" end
	if w.cyro and (key=="runner" or key=="scroll runner") then label,kind="運び手","people" end
	if not label then
		local items=tags(w,a,b)
		for _,it in ipairs(items) do
			if it.w=="'s" or it.w=="not" or it.w=="or" or it.w=="and" then return end
		end
		local np=T.ReadNominal(items,1,#items)
		if not np or not np.head or np.negative or np.gerund or np.adjective or np.ja:find("×",1,true) then return end
		label,kind=np.ja,(people[w[b]] or w.domain and npc[w[b]] or T.IsAnimateEntry(np.head)) and "people" or "thing"
	end
	local n=named(prefixFor(w,own)..label,(own or "")..key,kind)
	if own or kind=="people" or kind=="camp" then n.head=label end
	n.owner=own
	return n
end

location=function(w,a,b)
	if a>b then return end
	if a==b then
		if w[a]=="here" or w[a]=="there" then return w[a]=="here" and "ここ" or "そこ" end
		if w[a]=="inside" or w[a]=="outside" then return w[a]=="inside" and "中" or "外" end
	end
	local prep=placePrep[w[a]]
	if not prep or a==b then return end
	local n=nominal(w,a+1,b)
	if not n or n.kind=="unit" or persons[n.id] then return end
	return n.ja..prep,n.kind
end

-- A duration attaches to its governor, never to a preceding noun.
-- An unlabelled number can be a price, rank or count; require a unit.
local function duration(w,a,b)
	if a>b or not w[b]:find("%a") or T.Syntax.L.NUMWORD[w[b]] then return end
	return T.GroupChat.Duration(span(w,a,b))
end
local function predicate(n,ja,class,extra)
	n.verb={ja=ja,class=class}
	n.extra=extra or ""
	return n
end
local function target(w,a,b,prior)
	if a>b then return end
	if a==b then
		if w[a]=="here" or w[a]=="there" then return location(w,a,b) end
		if compass[w[a]] then return compass[w[a]] end
		if w.domain and uiPlaces[w[a]] then return uiPlaces[w[a]] end
	end
	local dest=nominal(w,a,b,prior)
	if dest and dest.kind~="unit" then return dest.ja end
end
local function lexeme(w)
	if w=="left" then return "leave","past" end
	if w=="came" then return "come","past" end
	local _,form,base=T.Lookup(w)
	return base or w,form
end

-- Complements choose the sense of a verb. "back" with a moving subject
-- changes the direction, while a verb in its own right can take an object.
local function travel(w,a,b,n,base,prior)
	local verb=motion[base]
	local part=a<=b and particle[w[a]] and w[a]
	if part=="back" then
		if base=="turn" then verb={"引き返す","5"}
		elseif base=="get" or base=="come" then verb={"戻ってくる","k"}
		elseif verb and base~="stay" and base~="wait" and base~="leave" then
			verb={base=="ride" and "馬で戻る" or "戻る","5"}
		else return end
	elseif part=="up" and base=="catch" then verb={"追いつく","5"}
	elseif part=="up" and base=="split" then verb={"散り散りになる","5"}
	elseif part=="past" and verb then
		local manner=({ride="馬で",run="走って",walk="歩いて"})[base]
		verb=manner and {manner..motion.pass[1],motion.pass[2]} or motion.pass
	elseif part=="ahead" and base=="go" then verb={"先に行く","5"}
	elseif (part=="away" or part=="off") and (base=="run" or base=="ride" or base=="go") then
		verb={base=="ride" and "馬で立ち去る" or base=="run" and "走り去る" or "立ち去る","5"}
	elseif part then return end
	if part then a=a+1; n.semantic=base~="split" end
	if base=="get" and a<=b and (w[a]=="here" or w[a]=="there" or w[a]=="to") then verb=motion.arrive end
	if not verb then return end
	local prefix=""
	if a<=b then
		local prep=w[a]
		local link
		if prep=="to" or prep=="toward" or prep=="towards" or prep=="into" then link="に"
		elseif prep=="from" then link="から"
		elseif prep=="without" then link="を待たずに"
		elseif prep=="for" and base=="wait" then link="を"
		elseif placePrep[prep] and not part then
			local place=location(w,a,b)
			if not place then return end
			prefix=place..((base=="stay" or base=="hide" or base=="arrive") and "に" or "で")
		end
		if prefix=="" then
			local goal=target(w,link and a+1 or a,b,prior)
			if not goal then return end
			if not link then
				if base=="leave" then
					if people[w[b]] then
						verb={"別れる","1"}
						link="と"
					else
						verb={"離れる","1"}
						link="を"
					end
				elseif base=="pass" or part=="past" then link="を"
				elseif base=="wait" and (prep=="here" or prep=="there") then link="で"
				elseif base=="reach" or base=="follow" or compass[prep] or prep=="here" or prep=="there" then link="に"
				else return end
			end
			prefix=goal..link
		end
	end
	n.action=base
	return predicate(n,verb[1],verb[2],prefix)
end

-- Units are decided by the head that governs a quantity. Keep the bare
-- amount unresolved until the adjacent clause supplies a domain.
local function quantity(w,a,b)
	if a>b then return end
	if a==b and w[a]=="both" then return "2" end
	if w[a]~="all" or a==b then return end
	local raw=span(w,a+1,b)
	local stop,n=T.GroupChat.NumberAt(raw,1)
	if stop==#raw+1 then return n end
end
local reduction=set("knock take shave cut deduct")
local priceNoun={total="合計",price="価格",amount="金額"}
local function concession(w,a,b,n,base)
	if not reduction[base] or a+2>b or w[a+2]~="off" or not w[a+1]:match("^%d+[kmg]$") then return end
	local gold=T.ReadGoldAmount(w[a+1])
	if not gold or n.negative then return end
	local obj=a+3
	if w[obj]=="the" then obj=obj+1 end
	local price=priceNoun[w[obj]]
	if not (obj==b and price or b==a+2) then return end
	n.discount,n.semantic=true,true
	return predicate(n,"引く","5",(price and price.."から" or "")..gold.."ゴールド")
end
local function elapsed(w,a,b)
	if w[b]~="ago" then return end
	for i=b-1,a+1,-1 do
		local t=duration(w,i,b-1)
		if t then
			if i>a and w[i-1]=="a" then i=i-1 end
			return i-1,t.."前"
		end
		if i==b-2 and w[i]=="a" and w[i+1]=="minute" then return i-1,"1分前" end
	end
end

-- Head and dependent analysis. Auxiliary inversion, ordinary order and
-- shared subjects all pass through this same function. The parse retains
-- polarity and tense until the parent clause chooses a Japanese form.
local function vp(w,a,b,subj,front,wh,prior,inherit)
	local original=a
	local n={subject=subj,wh=wh,advs="",score=1}
	local function auxiliary(key)
		if past[key] then n.past=true end
		if be[key] then n.copula=true
		elseif key=="can" or key=="could" then n.can=true
		elseif key=="will" or key=="would" then n.future=true
		elseif key=="should" then n.should=true
		elseif key=="have" or key=="has" or key=="had" then n.perfect=true end
	end
	if front then auxiliary(front) end
	if inherit then
		n.past,n.can,n.future,n.negative=inherit.past,inherit.can,inherit.future,inherit.negative
		n.should,n.perfect=inherit.should,inherit.perfect
		n.copula=inherit.copula and not inherit.action
		n.shared=true
	end
	if subj and subj.id=="nobody" then n.negative=true end
	while a<=b do
		local k=w[a]
		if k=="not" and not n.negative then n.negative=true
		elseif adverbs[k] then n.advs=n.advs..adverbs[k]
		elseif (k=="have" or k=="had" or k=="has") and (w[a+1]=="both" or w[a+1]=="all") then break
		elseif aux[k] or k=="been" or k=="be" then auxiliary(k)
		else break end
		a=a+1
	end
	if w[b]=="now" and b>a then n.advs="今"..n.advs; b=b-1 end
	if w[b]=="yet" and b>a then n.advs=n.advs.."まだ"; b=b-1 end
	if w[b]=="again" and b>a then n.advs="また"..n.advs; b=b-1 end
	-- Resolve a deictic temporal PP here, leaving finite complements
	-- for the clause reader. It modifies the event, not its object.
	if b>a+1 and (w[b]=="that" or w[b]=="then") then
		local order=({before="その前に",after="その後",since="それ以来",["until"]="それまで"})[w[b-1]]
		if order then n.advs=order..n.advs; b=b-2 end
	end
	local endOfEvent,ago=elapsed(w,a,b)
	if endOfEvent then b=endOfEvent; n.advs=ago.."に"..n.advs; n.past=true end
	-- A time PP can attach to a state or event, including a clause with
	-- an elided subject. Never consume an unmatched right-hand suffix.
	for i=b-1,a+1,-1 do
		if w[i]=="for" then
			local another=w[i+1]=="another"
			local t=duration(w,another and i+2 or i+1,b)
			if t then
				n.time=(another and "あと" or "")..t
				n.elapsed=n.perfect or (not front and not subj and n.copula)
				n.semantic=true
				b=i-1
			end
			break
		end
	end
	if a>b then
		if wh=="where" and subj and n.copula then
			n.state=true
			local animate=subj.kind=="people"
			return predicate(n,animate and "いる" or "ある",animate and "1" or "5")
		end
		-- "ours is still here but theirs isn't": share a state, never
		-- copy a motion event, modal, or the preceding negative.
		if prior and prior.action and prior.verb and not prior.link and not prior.op
			and subj and prior.subject and (w[original]=="do" or w[original]=="did" or w[original]=="does") then
			n.semantic=true
			return predicate(n,prior.verb.ja,prior.verb.class,prior.extra)
		end
		if prior and prior.state and n.copula and subj and prior.subject and subj.id~=prior.subject.id then
			n.semantic,n.state=true,true
			return predicate(n,prior.verb.ja,prior.verb.class,prior.extra)
		end
		return
	end
	local word=w[a]
	local tail=span(w,a,b)
	local actor=subj and subj.kind=="people" or wh=="count"
	if n.copula or (not front and subj and not inherit) then
		if n.elapsed and w.cyro then
			if word=="at" and b==a+1 and w[b]:match("^[1-9]%d?%d?%d?$") then
				n.advs=""
				return predicate(n,"入場待ちの"..w[b].."番目のまま","na")
			elseif word=="in" and (w[b]=="queue" or w[b]=="q") and (b==a+1 or b==a+2 and w[a+1]=="the") then
				n.advs=""
				return predicate(n,"待っている","1","入場を")
			end
		end
		local where,kind=location(w,a,b)
		if where then
			n.state,n.placeKind=true,kind
			local animate=actor or not subj or subj.kind=="unit"
			return predicate(n,animate and "いる" or "ある",animate and "1" or "5",where.."に")
		end
		if word=="left" and n.copula then
			local place=a<b and location(w,a+1,b)
			if a<b and not place then return end
			n.semantic,n.state=wh~=nil,true
			return predicate(n,"残っている","1",place and place.."に" or "")
		end
		if a==b then
			if word=="bugged" then
				n.semantic=subj and subj.kind=="queue"
				return predicate(n,"バグっている","1")
			end
			if word=="gone" then
				n.state=true
				if actor then n.negative=not n.negative; return predicate(n,"いる","1") end
				n.past=true
				return predicate(n,"なくなる","5")
			elseif word=="back" then
				n.state=true
				return predicate(n,"戻っている","1")
			elseif word=="in" then
				n.semantic=true
				return predicate(n,"入る","5")
			elseif subj and subj.kind=="camp" and (word=="up" or word=="down") then
				n.state=true
				return predicate(n,word=="up" and "使える" or "使えない",word=="up" and "1" or "i")
			end
		end
		if word=="short" and a<b then
			local need=nominal(w,a+1,b)
			if not need or need.kind~="people" then return end
			n.semantic,n.impersonal,n.shortage=true,true,true
			return predicate(n,"足りる","1",need.ja.."が")
		end
		if tail=="out of range" or tail=="in range" then
			n.state=true
			if n.advs=="たった今" then n.advs="単に" end
			return predicate(n,tail=="out of range" and "範囲外" or "範囲内","na")
		end
		if n.copula and (word=="our" or word=="their" or word=="my" or word=="your") then
			local identity=nominal(w,a,b)
			if identity then
				n.reference,n.identity=identity,true
				return predicate(n,identity.ja,"na")
			end
		end
	end
	local base,inf=lexeme(word)
	if n.perfect and word=="gone" then base,inf="go","participle" end
	if front and subj and subj.id=="you" and (front=="can" or front=="would" or front=="could") then
		local price=concession(w,a,b,n,base)
		if price then return price end
	end
	if base=="take" or base=="have" or base=="buy" then
		local amount=quantity(w,a+1,b)
		if amount and not n.negative then
			n.amount,n.action,n.past=amount,base,inf=="past" or n.past
			return predicate(n,base=="have" and "持っている" or base=="buy" and "買う" or "取る",
				base=="have" and "1" or "5",amount.."つ全部")
		end
	end
	if (base=="put" or base=="send" or base=="move") and a+3<=b and persons[w[a+1]] then
		-- A person displaced to the end is not assisting anyone.
		local prep=a+2
		if w[prep]=="back" then prep=prep+1 end
		local at=prep+1
		if w[at]=="the" then at=at+1 end
		if (w[prep]=="at" or w[prep]=="to") and (w[at]=="back" or w[at]=="end") then
			local of=at+1
			local explicit=w[of]=="of" and (w[b]=="queue" or w[b]=="q" or w[b]=="line")
				and (b==of+1 or b==of+2 and w[of+1]=="the")
			if (explicit or at==b and w.cyro) and subj and subj.id=="it" then
				n.semantic,n.impersonal=true,true
				return predicate(n,"戻される","1",(w[a+1]=="me" and "" or persons[w[a+1]].."が")..
					(explicit and "入場待ちの" or "").."最後尾に")
			end
		end
	end
	-- Progressive motion is distinct from an inverted past question.
	if (inf=="past" or n.perfect and not n.copula) and not n.copula and not n.future then n.past=true end
	if inf=="ing" or n.copula and word=="headed" then n.progress=true end
	if base=="split" and not n.progress and not n.should and not n.can and not n.future then n.ambiguousTense=true end
	if word=="stuck" and tail=="stuck in combat" then return predicate(n,"戦闘状態が解除されない","i") end
	if word=="stuck" or word=="waiting" then
		local queue=w[b]=="q" or w[b]=="queue"
		local place=location(w,a+1,b)
		if queue and w[a+1]=="in" and (a+2==b or a+3==b and w[a+2]=="the") then
			n.semantic=true
			return predicate(n,word=="stuck" and "身動きが取れない" or "待っている",
				word=="stuck" and "i" or "1","入場待ちで")
		end
		if word=="stuck" and place then
			n.semantic=true
			return predicate(n,"止まっている","1",place.."で")
		end
	end
	if a==b and outage[word] or
		(base=="get" and a+1==b and outage[w[b]]) then
		n.past=true
		return predicate(n,w[b]=="disconnected" and "回線が切れる" or "追い出される","1")
	end
	if base=="see" and a<b then
		local obj=nominal(w,a+1,b)
		if not obj then return end
		if n.advs=="だけ" and n.past and not n.negative then
			n.advs,n.past,n.semantic="",false,true
			return predicate(n,obj.ja.."だけ","na","見たのは")
		end
		return predicate(n,"見る","1",obj.ja.."を")
	end
	if base=="be" then return end
	-- Direction and destination also modify a path noun ("on our way
	-- back"), with the same return sense as the particle of a verb.
	if n.copula and a+3<=b and word=="on" and (owner[w[a+1]] or w[a+1]=="the") and w[a+2]=="way" and w[a+3]=="back" then
		n.progress=true
		return travel(w,a+3,b,n,"go")
	end
	if base=="get" and w[a+1]=="into" and a+2<=b then
		local goal=target(w,a+2,b)
		if goal then return predicate(n,"入る","5",goal.."に") end
	end
	if base=="keep" and a<b then
		local root,kind=lexeme(w[a+1])
		if kind=="ing" and root=="go" then
			local inner=travel(w,a+2,b,copy(n),root)
			if inner then return predicate(n,"そのまま進む","5",inner.extra) end
		end
		return
	end
	local movement=travel(w,a+1,b,copy(n),base,prior and prior.reference)
	if movement then return movement end
	-- Let the existing inflection dictionary supply intransitive verbs and
	-- phrasal predicates that were split for the attachment analysis.
	local items=tags(w,a,b)
	local item=items[1]
	if #items==1 and item.entry and item.entry.pos=="v" and item.entry.class then
		if item.base=="call it a night" then n.progress=false end
		return predicate(n,item.entry.ja,item.entry.class)
	end
end

-- In a perception complement the object of "see" is also the
-- subject of a non-finite event. Keep the matrix tense on the observer.
local function perception(w,a,b,prior)
	local see
	for i=a,math.min(b-2,a+6) do
		if w[i]=="see" or w[i]=="saw" or w[i]=="seen" then see=i; break end
	end
	if not see then return end
	local observer
	local start=a
	if persons[w[a]] then observer=nominal(w,a,a); start=a+1 end
	local ref=prior and prior.reference
	for i=see+2,math.min(b,see+8) do
		local root,form=lexeme(w[i])
		if (form==nil or form=="ing") and (motion[root] or root=="turn" or root=="get") then
			local who=nominal(w,see+1,i-1,ref)
			if who and (who.kind=="people" or who.kind=="unit") then
				local event=vp(w,i,b,who)
				local matrix=event and vp(w,start,i-1,observer)
				if matrix and matrix.verb.ja=="見る" and event.action and not matrix.time then
					-- Prefer two licensed predicates over one with a noun
					-- extended across the perception complement.
					matrix.score=matrix.score+event.score+6
					matrix.observed,matrix.reference=event,who
					matrix.semantic=event.semantic or event.progress
					return matrix
				end
			end
		end
	end
end

local function best(x,y)
	if not y or x and x.score>=y.score then return x end
	return y
end
local function clause(w,a,b,prior,shared)
	if a>b then return end
	local choice
	local wh
	if w[a]=="how" and a+1<=b and w[a+1]=="many" then wh="count"; a=a+2
	elseif w[a]=="who" then wh="who"
	elseif w[a]=="where" or w[a]=="when" or w[a]=="why" then wh=w[a]; a=a+1 end
	if a>b then return end
	local ref=prior and (prior.reference or prior.subject)
	if not wh and not shared then choice=perception(w,a,b,prior) end
	local function consider(start,actor,front,inherit,weight)
		local n=vp(w,start,b,actor,front,wh,prior,inherit)
		if not n then return end
		if n.shortage then n.negative=not n.negative end
		n.score=n.score+weight
		n.reference=n.reference or actor
		n.question=front~=nil
		if n.wh=="count" then
			-- An inverted copula followed by "left" has no overt
			-- subject. Do not turn that predicate into a direction.
			if actor and actor.kind~="people" then return end
			n.semantic=true
		end
		if actor and actor.owner and n.state then n.semantic=true end
		if actor and actor.id=="anyone" and actor.ja=="ほかに誰か" then n.semantic=true end
		if n.wh=="who" then n.semantic=false end
		if n.wh=="where" and n.action==nil and not n.state then return end
		choice=best(choice,n)
	end
	-- Enumerate competing NP boundaries. An extra word only belongs
	-- to the subject if it also leaves a well-formed predicate.
	local front=aux[w[a]] and w[a]
	if not wh and shared and shared.subject then
		-- An explicit auxiliary begins a fresh predicate. Only carry
		-- tense, negation and modality into a bare coordinated verb.
		if front then consider(a,shared.subject,nil,nil,3)
		else consider(a,shared.subject,nil,shared,4) end
	end
	-- A postpositive location can describe the subject rather than the
	-- event. Keep each attachment as a candidate until the predicate fits.
	if not front then
		for i=a+1,math.min(b-2,a+3) do
			if placePrep[w[i]] then
				local topic=nominal(w,a,i-1,ref)
				if topic and (topic.kind=="camp" or topic.kind=="people") then
					for last=i+1,math.min(b-1,i+5) do
						local at=location(w,i,last)
						if at then
							local modified=copy(topic)
							modified.ja=at.."の"..topic.ja
							consider(last+1,modified,nil,nil,4)
						end
					end
				end
			end
		end
	end
	if wh=="count" and w[a]=="of" then a=a+1 end
	if a>b then return end
	for i=a,math.min(b-1,a+6) do
		if i>a and (aux[w[i]] or w[i]=="not" or adverbs[w[i]]) then break end
		local np=nominal(w,a,i,ref)
		if np then consider(i+1,np,nil,nil,(np.kind=="people" or np.kind=="unit") and 5 or 3) end
	end
	if front then
		for i=a+1,math.min(b-1,a+7) do
			if i>a+1 and (aux[w[i]] or w[i]=="not" or adverbs[w[i]]) then break end
			local np=nominal(w,a+1,i,ref)
			if np then consider(i+1,np,front,nil,6) end
		end
	end
	local root,form=lexeme(w[a])
	if wh or w[a]=="been" or w[a]=="can" or w[a]=="go" or w[a]=="still" or w[a]=="waiting" or w[a]=="wait"
		or form=="ing" and motion[root] then
		consider(a,nil,nil,nil,1)
	end
	if choice and not choice.subject and not wh and (w[a]=="go" or w[a]=="wait") then choice.request=true end
	if choice and choice.subject and possessive[choice.subject.id] and ref then choice.semantic=true end
	return choice
end

-- Evidence verbs take an embedded proposition or an indirect question.
-- Negating the speaker's knowledge must not negate the embedded event.
local epistemic={know="know",think="think",thought="thought",guess="think",believe="think",
	sure="sure",tell="tell",wonder="wonder",remember="remember",idea="idea",clue="clue"}
local preamble=set("i we you do does did am are was were can could not no any pretty quite really anyone have still")
local function governor(w,a,b)
	local neg,question,degree,subject,earlier,still
	for i=a,math.min(a+5,b-1) do
		local k=w[i]
		if epistemic[k] then
			local op=epistemic[k]
			if (op=="idea" or op=="clue") and not (neg or question) then return end
			if op=="tell" and not (neg or question and subject=="you") then return end
			if subject=="you" and not question then return end
			return {op=op,negative=neg,question=question,degree=degree,subject=subject,past=earlier,still=still},i+1
		end
		if not preamble[k] then return end
		if k=="no" or k=="not" then neg=true end
		if past[k] then earlier=true end
		if k=="still" then still=true end
		if k=="pretty" or k=="quite" then degree=true end
		if persons[k] then
			if subject then return end
			subject=k
		end
		if i==a and (k=="any" or k=="anyone" or k=="do" or k=="does" or k=="are" or k=="can" or k=="did") then question=true end
	end
end

-- Use the normal syntax tree for clauses with no special semantic reading.
-- Never admit a partial tree or fall back to word substitution inside a scope.
local function native(w,a,b)
	if w.native<=0 or a>=b then return end
	w.native=w.native-1
	local items=tags(w,a,b)
	for _,item in ipairs(items) do
		if item.kind=="word" and not item.entry and not aux[item.w] and not det[item.w]
			and item.w~="not" and item.w~="to" and item.w~="of" then return end
	end
	local syntax=T.Syntax.Parse(items)
	if not syntax or #syntax.parts~=1 or not syntax.parts[1].clause then return end
	local c=syntax.parts[1].clause
	if c.kind=="decl" and c.subj and c.vg and (persons[w[a]] or owner[w[a]] or det[w[a]]) then
		return {native=c,score=1}
	end
end
local temporal=set("when once before after if unless until since because")
local connective=set("but and or so")
local function parse(w,a,b,prior,shared,depth)
	if a>b or depth>5 or w.left<=0 then return end
	w.left=w.left-1
	if w[a]=="maybe" or w[a]=="probably" then
		local body=parse(w,a+1,b,prior,shared,depth+1)
		if body and body.semantic then return {op="sure",degree=true,child=body,score=body.score+1,reference=body.reference,semantic=true} end
		return
	end
	local gov,start=governor(w,a,b)
	-- Punctuation and contrast normally close an evidential scope.
	if gov then
		for i=start,b do if w[i]=="," or w[i]=="but" or w[i]=="so" then gov=nil; break end end
	end
	if gov then
		local edge=w[start]
		if edge=="if" or edge=="whether" then gov.polar=true; start=start+1
		elseif edge=="that" and not be[w[start+1]] then start=start+1 end
		local stop=b
		if gov.polar and w[b-1]=="or" and w[b]=="not" then stop=b-2 end
		local body=parse(w,start,stop,prior,nil,depth+1)
		if body and not body.semantic then
			-- The established syntax reader already resolves simple
			-- copular "know where" requests and passive predicates.
			if body.wh=="when" or (gov.op=="know" and body.wh=="where" and body.copula) then return end
			if body.copula and not body.state and not body.progress and not body.identity then return end
		end
		-- Delegate complete explicit questions and statements to the
		-- standard reader. Use a native complement for fragmented chat.
		if body and body.native and (not gov.polar or gov.subject and gov.subject~="anyone" and not gov.negative) then return end
		if body and (body.wh or gov.polar or gov.op=="think" or gov.op=="thought" or gov.op=="sure") then
			gov.child,gov.score,gov.semantic=body,body.score+3,true
			gov.reference=body.reference
			return gov
		end
	end
	local function combine(link,first,last,reversed)
		if not first or not last then return end
		if link=="when" and first.ambiguousTense and last.past then first.past=true end
		if first.discount and last.amount and (last.action=="take" or last.action=="buy") and link=="if" then
			last=copy(last)
			last.purchase,last.extra,last.verb=true,(last.amount=="2" and "両方" or last.amount.."つ全部"),{ja="買う",class="5"}
		elseif w.cyro and first.action=="have" and first.amount=="3" and last.state
			and last.placeKind=="resource" then
			first=copy(first)
			first.extra,first.verb,first.semantic="3か所とも",{ja="確保している",class="1"},true
		end
		local feature=first.semantic or last.semantic or last.shared or (link=="or" and (first.question or last.question)) or link=="once"
			or first.ambiguousTense or (last.subject and possessive[last.subject.id])
		return {link=link,first=first,last=last,semantic=feature,score=first.score+last.score+1,
			question=first.question,wh=first.wh,reference=last.reference,subject=last.subject,reversed=reversed}
	end
	-- Coordination has wider scope than a temporal modifier. A modifier
	-- inside the second branch stays there, including in an inverted question.
	for i=a+1,b-1 do
		if connective[w[i]] or w[i]=="," then
			local link=w[i]
			local nextPos=i+1
			if link=="," and connective[w[nextPos]] then link=w[nextPos]; nextPos=nextPos+1 end
			local left=parse(w,a,i-1,prior,shared,depth+1)
			if left then
				local right=parse(w,nextPos,b,left,link~="," and left or nil,depth+1)
				-- Copular alternatives can omit both subject and verb.
				-- Normalize the second nominal against the first head.
				if not right and link=="or" and left.identity and nextPos==b and possessive[w[b]] then
					local alt=nominal(w,nextPos,b,left.reference)
					if alt then
						right=copy(left)
						right.shared,right.reference,right.semantic=true,alt,true
						predicate(right,alt.ja,"na")
					end
				end
				if right then return combine(link,left,right) end
			end
		end
	end
	if temporal[w[a]] then
		for i=a+2,b-1 do
			if w[i]=="," or persons[w[i]] or aux[w[i]] then
				local sub=clause(w,a+1,i-1,prior)
				if sub then
					local main=parse(w,w[i]=="," and i+1 or i,b,sub,nil,depth+1)
					if main then return combine(w[a],main,sub,true) end
				end
			end
		end
	end
	for i=a+1,b-1 do
		if temporal[w[i]] then
			local main=clause(w,a,i-1,prior,shared)
			if main then
				local sub=parse(w,i+1,b,main,nil,depth+1)
				if sub then return combine(w[i],main,sub) end
			end
		end
	end
	-- Participial adjuncts retain the main actor and do not imply that
	-- the attempted action succeeded.
	for i=a+1,b-2 do
		if w[i]=="trying" and w[i+1]=="to" then
			local main=clause(w,a,i-1,prior,shared)
			local attempt=main and vp(w,i+2,b,main.subject)
			if attempt and not attempt.negative and attempt.verb.class~="na" and attempt.verb.class~="i" then
				main.attempt,main.semantic=attempt,true
				return main
			end
		end
	end
	local value=clause(w,a,b,prior,shared)
	if not value and depth>1 and not shared then value=native(w,a,b) end
	return value
end

local function inflect(n,mode)
	local form={negative=n.negative,past=n.past,mode=n.can and "can" or n.should and "should" or nil}
	if n.discount and not mode then return T.TeForm(n.verb.ja,n.verb.class).."もらえます" end
	if n.request and not mode then return T.TeForm(n.verb.ja,n.verb.class).."ください" end
	if n.perfect and n.negative and not n.copula and n.action and motion[n.action] then
		form.aspect,form.past="progressive",false
	end
	if mode=="condition" and (n.shortage or n.purchase) then return T.PlainPredicate(n.verb,{negative=n.negative}).."なら" end
	if mode=="before" or mode=="until" then form.past=false end
	if mode=="after" or mode=="since" then form.past=true end
	if mode=="condition" then form.conditional=true end
	if n.progress and mode~="after" and mode~="before" and n.verb.class~="na" and n.verb.class~="i" then form.aspect="progressive" end
	if mode then
		if form.aspect then return T.PlainPredicate({ja=T.TeForm(n.verb.ja,n.verb.class).."いる",class="1"},form) end
		if n.verb.class=="na" and not form.past and not form.negative and not form.conditional then
			return n.verb.ja..(mode=="indirect" and "" or "だ")
		end
		if form.mode then
			form.plain=true
			local text=T.Predicate(n.verb,form)
			if mode=="indirect" then text=text:gsub("べきだ$","べき") end
			return text
		end
		return T.PlainPredicate(n.verb,form)
	end
	return T.Predicate(n.verb,form)
end

local function render(n,mode,implicit,ask,conditioned,contrast)
	if n.native then
		if mode=="condition" or mode=="before" or mode=="after" then return end
		-- The generator can reject a syntactically valid tree, e.g. a
		-- stranded preposition. Reject the candidate, not the chat line.
		local style=mode=="indirect" and "quote" or mode and "plain" or "polite"
		local ok,value=pcall(T.Syntax.G.Clause,n.native,{style=style,subordinate=mode~=nil,noSubject=implicit})
		if ok and value then
			if mode=="indirect" then value=value:gsub("必要だ$","必要") end
			return value
		end
		return
	end
	if n.child then
		local indirect=n.wh or n.child.wh or n.polar
		local premise=render(n.child,indirect and "indirect" or "embed")
		if not premise then return end
		if indirect then
			local link=n.polar and not n.child.wh and n.child.link~="or" and "かどうか" or "か"
			local result=n.op=="remember" and (n.negative and "覚えていません" or "覚えています")
				or n.op=="wonder" and "気になります" or n.op=="clue" and n.negative and "見当もつきません"
				or n.op=="sure" and n.negative and "分かりません" or n.negative and "分かりません"
				or n.subject=="anyone" and "分かる人います" or "分かります"
			if n.past then result=result:gsub("ません$","ませんでした"):gsub("ます$","ました") end
			return premise..link..(n.still and "まだ" or "")..result..(n.question and "か" or "")
		end
		if n.op=="sure" then
			return (n.degree and "たぶん" or "")..premise..(n.negative and "かどうか分かりません" or n.past and "と思っていました" or "と思います")
		end
		return premise..(n.negative and "とは" or "と")..T.Predicate({ja="思う",class="5"},{past=n.op=="thought",negative=n.negative})
	end
	if n.link then
		local x,y,link=n.first,n.last,n.link
		local same=x.subject and y.subject and x.subject.id==y.subject.id
		if temporal[link] then
			local condition=link=="if" or link=="unless" or link=="once"
			if link=="unless" and (y.native or y.child or y.link) then return end
			if link=="unless" then y=copy(y); y.negative=not y.negative end
			local before=render(y,condition and "condition" or link,same)
			local after=render(x,mode,implicit,ask,condition)
			if not before or not after then return end
			local join=condition and "、" or link=="before" and "前に" or link=="after" and "後で"
				or link=="since" and "ときから" or link=="until" and "まで" or link=="because" and "ので、" or "ときに"
			return before..join..after
		end
		local question=link=="or" and (ask or x.question or y.question)
		local different=(link=="but" or link=="," and x.negative~=y.negative) and x.subject and y.subject and not same
		local a=render(x,mode,implicit,question,nil,different)
		local b=render(y,mode,(same and link~=",") or y.shared,question or (ask and link==","),nil,different)
		if not a or not b then return end
		local join=link=="or" and (question and "？それとも" or "か、それとも")
			or link=="but" and "が、" or link=="so" and "。そのため、" or "。"
		return a..join..b
	end
	local s=n.subject
	local subject=""
	if s and not n.impersonal and not (implicit or n.shared) and (contrast or s.id~="i" and s.id~="we" and s.id~="you") then
		local marker=(mode or s.id=="who" or s.id=="anyone") and "が" or "は"
		subject=s.ja..((s.kind=="unit" or s.id=="nobody") and "" or marker)
	end
	local lead=n.advs
	if n.time then lead=lead..n.time..(n.elapsed and "も" or n.can and (conditioned and "ほど" or "なら") or "間") end
	if n.wh=="when" then lead=lead.."いつ" elseif n.wh=="why" then lead="なぜ"..lead
	elseif n.wh=="where" then
		local destination=n.state or n.extra=="" and motion[n.action] and n.action~="wait" and n.action~="leave"
		lead=lead..(destination and "どこに" or "どこで")
	end
	if n.wh=="count" and s and (s.id=="people" or s.id=="them") then subject=s.id=="them" and "そのうち" or "" end
	local extra=n.extra
	if n.observed then extra=render(n.observed,"embed").."のを" end
	if n.attempt then
		local goal=n.attempt
		local action=T.Volitional(goal.verb.ja,goal.verb.class)
		extra=goal.extra..action.."として、"..extra
	end
	local pred=inflect(n,mode)
	if ask and s and s.id=="anyone" and not mode and s.ja=="ほかに誰か" then
		return "ほかにも"..lead..extra..inflect(n,"embed").."人いますか"
	end
	local text=subject..lead..extra..(n.wh=="count" and "何人" or "")..pred
	if not mode and (n.question or ask) then text=text.."か" end
	return text
end

-- One bounded search per sentence. Branches share a hard work budget. No
-- account, URL, price notation or ESO link is segmented into words here.
local cue=set("back past ahead or once sure clue idea know tell wonder think thought remember ours theirs yours left stuck been else short still split off ago see saw seen trying")
local function Read(source,mark,previous,ui)
	if #source>300 or source:find("[@|:/%$%.]") then return end
	local tokens=T.Tokenize(source,ui and "ui" or nil)
	if #tokens<2 or #tokens>42 then return end
	local w={tokens=tokens,left=24,native=3,tagged={},domain=ui and "ui" or nil,cyro=not ui and T.cyrodiilPriority}
	local relevant=previous~=nil
	for i,t in ipairs(tokens) do
		local key=t.w or t.v
		if t.kind~="word" and t.kind~="num" and key~="," then return end
		w[i]=key
		if key=="'s" then w[i]="is" end
		if not ui and key=="your" and T.Lower(t.orig or "")=="ur" then w.ambiguous=i end
		if cue[key] then relevant=true end
	end
	if not relevant then return end
	-- Preserve phrase overrides and avoid substituting a PvP callout for
	-- an ordinary word while reading story text in a PvP zone.
	if ui then
		for _,item in ipairs(tags(w,1,#w)) do
			if item.entry then
				local key=item.w:gsub("^the ","")
				if T.userLexicon[key] or T.userLexicon[item.w] then return end
				if item.entry==T.cyrodiilLexicon[item.w] and not uiPlaces[key] then return end
			end
		end
	end
	local tree=parse(w,1,#w,previous,nil,1)
	-- The tokenizer normally reads "ur" as possessive. Try the other
	-- reading only when the syntax actually licenses a subject and copula.
	if not tree and w.ambiguous then
		local pos=w.ambiguous
		w[pos],w.tokens[pos]="you",{kind="word",w="you"}
		table.insert(w,pos+1,"are")
		table.insert(w.tokens,pos+1,{kind="word",w="are"})
		w.tagged={}
		tree=parse(w,1,#w,previous,nil,1)
	end
	if not tree or not tree.semantic then return end
	local result=render(tree,nil,nil,mark=="?")
	if result and result~="" then return result,tree end
end

function D.Read(source,mark,previous)
	return Read(source,mark,previous,false)
end

-- Share the clause parser, with UI tokenization and no chat antecedent.
function D.ReadUI(source,mark)
	return Read(source,mark,nil,true)
end

-- A comma between independent utterances is a recovery point. Never
-- split a condition, list, amount or unfinished complement. Only commit
-- if one side has an independent, high-confidence semantic reading.
function D.Recover(source)
	if #source>300 or source:find("[@|:/%$]") or source:find("%d,%d") then return end
	local a,b,mark=source:match("^([^,.!?]+), +([^,.!?]+)([.!?]*)$")
	if not a then return end
	for _,side in ipairs({a,b}) do
		local lead=T.Lower(side):match("^%a+")
		if temporal[lead] or connective[lead] or lead=="that" or lead=="unless" then return end
	end
	local first=D.Read(a,"")
	local last=D.Read(b,mark)
	if (first==nil)==(last==nil) then return end
	local translated,stats=T.Translate(first and b..mark or a,"sentence")
	if not translated or translated=="" or stats.unknown==0 then return end
	local parsed=first and a or b
	local known=0
	for _,item in ipairs(T.Tokenize(parsed)) do if item.kind=="word" then known=known+1 end end
	local stop=mark:sub(1,1)
	local ending=stop=="?" and "？" or stop=="!" and "！" or stop=="." and "。" or ""
	local result=first and first.."。"..translated or translated.."。"..last..ending
	return result,{known=stats.known+known,unknown=stats.unknown}
end
