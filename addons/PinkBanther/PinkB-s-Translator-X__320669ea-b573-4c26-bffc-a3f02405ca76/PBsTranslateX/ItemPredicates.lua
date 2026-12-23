-- A relative clause, a main clause and a descriptive fragment can share
-- a predicate. Keep its arguments until the enclosing noun is known.
local A=PBS_TRANSLATE_X
if not A then return end
local T=A.engine
local actions={
	warm={"暖める","1"},want={"望む","5"},cool={"冷やす","5"},swallow={"飲み込む","5"},devour={"むさぼる","5"},
	burn={"燃やす","5"},lift={"持ち上げる","1"},fold={"折り畳む","5"},deliver={"届ける","1"},mend={"繕う","5"},
	bury={"埋める","1"},store={"保管する","s"},place={"置く","5"},
	["return"]={"返す","5"},take={"取る","5"},claim={"手に入れる","1"},spare={"見逃す","5"},survive={"生き延びる","1"},
	receive={"受け取る","5"},borrow={"借りる","1"},give={"与える","1"},build={"建てる","1"},ring={"鳴らす","5"},taste={"味わう","5"},forget={"忘れる","1"},
	lock={"施錠する","s"},sharpen={"研ぐ","5"},bind={"縛る","5"},tear={"破る","5"},
	cut={"切る","5"},destroy={"破壊する","s"},drink={"飲む","5"},spill={"こぼす","5"},
	see={"見る","1"},touch={"触れる","1"},hear={"聞く","5"},repair={"修理する","s"},
	close={"閉める","1"},light={"火をつける","1"},scratch={"引っかく","5"},erase={"消す","5"},
	remove={"取り除く","5"},draw={"描く","5"},clean={"掃除する","s"},wash={"洗う","5"},guide={"導く","5"},watch={"見つめる","1"},follow={"追う","5"},sweep={"掃く","5"},carry={"運ぶ","5"},cover={"覆う","5"},
	hold={"持つ","5"},unlock={"解錠する","s"},fill={"満たす","5"},polish={"磨く","5"},
	write={"書く","5","書き手"},send={"送る","5","差出人"},read={"読む","5","読者"},
	carve={"彫る","5","彫り手"},make={"作る","5","作り手"},craft={"作る","5","作り手"},
	paint={"描く","5","画家"},forge={"鍛える","1","鍛冶師"},own={"所有する","s","持ち主"},
	find={"見つける","1"},lose={"なくす","5"},sell={"売る","5"},buy={"買う","5"},
	wear={"身に着ける","1"},use={"使う","5"},keep={"保管する","s"},open={"開ける","1"},
	finish={"仕上げる","1"},sign={"署名する","s"},seal={"封をする","s"},hide={"隠す","5"},
	["break"]={"壊す","5"},drop={"落とす","5"},leave={"置き忘れる","1"},steal={"盗む","5"},
}
local activity={
	wait="待っている",rest="置かれている",sit="座っている",stand="立っている",sleep="眠っている",
	hang="掛かっている",lie="横たわっている",linger="残っている",shine="輝いている",
	glow="光っている",sparkle="きらめいている",burn="燃えている",ring="鳴っている",
	remain="残っている",work="動いている",shimmer="かすかに光っている",
}
local resemblance={look="に見える",feel="のように感じられる",sound="のように聞こえる",
	smell="の香りがする",taste="の味がする",resemble="に似ている"}
local passive={sent="送られ",made="作られ",used="使われ",worn="身に着けられ",read="読まれ",
	written="書かれ",hidden="隠され",stolen="盗まれ",forgotten="忘れ去られ",lost="失われ",
	painted="描かれ",forged="鍛えられ",carved="彫られ",sold="売られ",opened="開けられ",destroyed="破壊され"}
local irregular={tore="tear",swept="sweep",fled="flee",left="leave",lost="lose",hung="hang",lay="lie",sat="sit",stood="stand",rang="ring",hid="hide",
	painted="paint",carved="carve",forged="forge",crafted="craft",sealed="seal"}
local function root(word)
	if not word or T.userLexicon[word] then return end
	local _,form,base=T.LookupUI(word)
	local lemma=irregular[word] or base or word
	if word:sub(-1)=="s" and (activity[word:sub(1,-2)] or resemblance[word:sub(1,-2)]) then
		lemma=word:sub(1,-2)
	end
	if T.userLexicon[lemma] then return end
	return lemma,form=="past" or irregular[word]~=nil
end
local colors={red="赤",blue="青",green="緑",white="白",black="黒"}
-- The same inflections and lexical roles are used in nested and main clauses.
A.ItemVerbs={actions=actions,root=root}
local temporal={once="かつては",formerly="以前は",originally="元は",now="今では",today="今では"}
local aspect={still="今でも",always="いつも",never="結局",finally="ついに",once="かつて",already="すでに"}
local intensity={almost="ほとんど",completely="完全に",quite="かなり",still="まだ",barely="かろうじて"}
local limit={only="ただの",just="ただの",merely="単なる",actually="実は",really="実は"}
local questions={why="なぜ",where="どこで",when="いつ",how="どうやって"}
local memory={knows="知らない",remembers="覚えていない"}
local relative={who=true,whose=true,that=true,which=true}
local pronoun={it="これ",them="これら"}
local function copula(past,negative)
	if negative then return past and "ではなかった" or "ではない" end
	return past and "だった" or "だ"
end

function A.IsItemPredicate(word)
	local singular=word:gsub("s$","")
	return activity[word] or activity[singular] or resemblance[word] or resemblance[singular]
end
function A.ItemPredicates(w,commas,subject,property,grammar,embedded,timeAt)
	local budget=42
	local function argument(i,j)
		if i>j then return end
		local node,same=subject(i,j)
		if node and not same then return node end
	end
	-- Only take a pronoun to refer to an earlier object if that object
	-- was actually bound in this analysis.
	local function verb(i,j,actor,object)
		budget=budget-1
		if budget<0 or i>j then return end
		local adverb=aspect[w[i]]
		local negative=w[i]=="never"
		if adverb then i=i+1 end
		if i>j then return end
		local base,past=root(w[i])
		if not base then return end
		local lead=adverb or ""
		if (base=="seem" or base=="appear") and w[i+1]=="to" and w[i+2]=="be" and not negative then
			local obj=argument(i+3,j)
			if obj then return lead..obj.ja..(past and "に見えた" or "に見える"),obj end
		end
		if activity[base] and not negative then
			local loc=""
			if i<j then
				local place=argument(i+2,j)
				if not place then return end
				loc=grammar.location(w[i+1],place)
				if not loc then return end
			end
			local state=activity[base]
			if base=="lie" and actor and actor.kind~="person" and actor.kind~="animal" then state="置かれている" end
			if past then state=T.PlainPast(state,"1") end
			return lead..loc..state
		end
		if resemblance[base] and not negative then
			local prep=w[i+1]
			local senses=base=="smell" or base=="taste"
			if base~="resemble" and prep~="like" and not (senses and prep=="of") then return end
			local obj=argument(i+(base=="resemble" and 1 or 2),j)
			if not obj then return end
			local ja=resemblance[base]
			if past then ja=T.PlainPast(ja,senses and "s" or "1") end
			return lead..obj.ja..ja,obj
		end
		local action=actions[base]
		if not action then return end
		if base=="make" and i+2==j and w[i+1]=="no" and not negative then
			local silence={sound="音がしない",noise="物音がしない",sense="意味が通らない"}
			local result=silence[w[j]]
			if result then return lead..(past and result:gsub("ない$","なかった") or result) end
		end
		local referent=object and i+1==j and pronoun[w[j]]
		local obj=referent and object or argument(i+1,j)
		if not obj then return end
		local ja=action[1]
		if base=="send" and obj.head=="letter" then ja="出す" end
		local case=base=="sign" and "に" or "を"
		local result=T.PlainPredicate({ja=ja,class=action[2]},{negative=negative,past=past})
		if negative and not past then lead="決して" end
		return lead..(referent or obj.ja)..case..result,obj,action[3]
	end

	local function pred(i,j,actor,object)
		if i>j then return end
		local be=T.Syntax.L.BE[w[i]]
		if w[i]=="has" or w[i]=="have" then
			if w[i+1]=="been" and i+2==j then
				return property(actor,w[j])
			end
			if w[i+1]=="never" then
				local base=root(w[i+2])
				local obj=argument(i+3,j)
				if not obj then return end
				local action=actions[base]
				if base=="taste" and obj.head=="blood" and actor.kind=="weapon" then action={"吸う","5"} end
				if not action then return end
				return "一度も"..obj.ja.."を"..T.PlainPast(action[1],action[2]).."ことがない"
			end
			if i+3==j and w[i+2]=="beyond" then
				local extents={recognition="判別できないほど",repair="修復できないほど"}
				local extent=extents[w[j]]
				local state=property(actor,w[i+1])
				if extent and state then return extent..state end
			end
			return
		end
		if not be then return verb(i,j,actor,object) end
		i=i+1
		local time=temporal[w[i]]
		if time then i=i+1 end
		local negative=w[i]=="not" or w[i]=="never"
		local never=w[i]=="never"
		if negative then i=i+1 end
		if i==j and passive[w[i]] and not T.userLexicon[w[i]] then
			local suffix=negative and (be.past and "なかった" or "ない") or (be.past and "た" or "ている")
			return (time or "")..(never and "一度も" or "")..passive[w[i]]..suffix
		end
		if never then return end
		if i>j or w[i]=="available" or w[i]=="unavailable" or w[i]=="obtainable" then return end
		local adverb=i+1==j and intensity[w[i]]
		if (i==j or adverb) and actor then
			local adj=property(actor,w[j],be.past,negative)
			if adj then return (time or "")..(adverb or "")..adj end
		end
		if w[i]=="as" and w[i+2]=="as" and actor and not negative then
			local like=argument(i+3,j)
			local adj=property(actor,w[i+1],be.past)
			if like and adj then return (time or "")..like.ja.."のように"..adj end
		end
		if w[i]=="empty" and w[i+1]=="except" and not negative and not time then
			local start=i+(w[i+2]=="for" and 3 or 2)
			local one=w[start]=="a" and w[start+1]=="single"
			local thing=argument(one and start+2 or start,j)
			if thing then
				local counters={feather="枚",letter="通",coin="枚",page="枚",key="本",ring="個",gem="個"}
				local count=one and "1"..(counters[thing.head] or "個") or ""
				return thing.ja.."が"..count.."入っているだけ"..copula(be.past),nil,nil,"には"
			end
		end
		if w[i]:match("ing$") and i<j and not T.As(T.LookupUI(w[i]),"n") then return end
		if not time and w[i]=="too" and w[i+2]=="to" and i+3==j and actor and not negative and not be.past then
			return grammar.degree(actor.head,w[i+1],w[j],"")
		end
		local focus=limit[w[i]]
		if focus then i=i+1 end
		local obj=argument(i,j)
		if not obj then return end
		local when=time=="かつては" and "かつて" or time or ""
		return when..(focus or "")..obj.ja..copula(be.past,negative)
	end

	-- A headless relative supplies a person (whoever) or an object
	-- (what). Do not accept a split unless both predicates consume all
	-- their arguments. A creator noun is valid only for a past action.
	local function free(i,j)
		local person=w[i]=="whoever"
		for split=i+2,j-1 do
			local inner,obj,role=pred(i+1,split-1,{kind=person and "person" or "object"})
			if inner then
				if inner:find("だ$") then inner=inner:sub(1,-4).."な" end
				local h={kind=person and "person" or "object",ja=inner..(person and "者" or "もの")}
				local _,past=root(w[i+1])
				if person and role and obj and past then h.ja=obj.ja.."の"..role end
				local outer=pred(split,j,h,obj)
				if outer then return h.ja..(w[split]=="never" and "は、" or "は")..outer,h end
			end
		end
	end

	local function state(i,j,actor)
		if i>j then return end
		local still=w[i]=="still"
		if still then i=i+1 end
		if i>j then return end
		local result=property(actor,w[i])
		if not result then return end
		if i+3==j and w[i+1]=="to" and w[i+2]=="the" and w[j]=="touch" then
			return (still and "まだ" or "").."触れると"..result
		end
		if still then result="まだ"..result end
		if i==j then return result end
		local k=i+1
		if w[k]=="even" then k=k+1 end
		if w[k]~="when" and w[k]~="if" then return end
		local condition=grammar.imposed[w[k+1]]
		if not condition or T.userLexicon[w[k+1]] then return end
		local place=""
		if k+1<j then
			if w[k+2]~="in" and w[k+2]~="into" then return end
			local ob=argument(k+3,j)
			if not ob then return end
			place=ob.ja.."に"
		end
		local contrary=k==i+2 or result:find("ない$")
		if contrary then return place..condition.."も"..result end
		local completed=condition:gsub("て$","た"):gsub("で$","だ")
		return place..completed.."とき"..result
	end

	-- Keep the actor and the bare predicate separate. Embedded questions,
	-- possessives and detached adjectives need a different particle.
	local function finite(i,j,prior)
		for k=i,j do
			local base,past=root(w[k])
			local be=T.Syntax.L.BE[w[k]]
			local perfect=w[k]=="has" or w[k]=="have"
			if be or perfect or actions[base] or activity[base] or resemblance[base] then
				local first=k>i and aspect[w[k-1]] and k-1 or k
				local actor,same=subject(i,first-1,prior)
				if first==i then actor,same=prior,true end
				-- A bare verb after a singular material can be a homograph
				-- ("silver ring"). Require agreement for finite descriptions.
				local nominal=base=="ring" and actor and actor.kind~="instrument" and not same
				if actor and not nominal and (be or perfect or past or actor.plural or w[k]:sub(-1)=="s") then
					local value,particle
					if be and not be.past and first==k and k+1<j then value=state(k+1,j,actor) end
					if not value then
						local phrase,_,_,case=pred(first,j,actor)
						value,particle=phrase,case
					end
					if value then return actor,value,same,particle end
				end
			end
		end
	end

	local function indirect(i,j,prior)
		local k=w[i]=="nobody" and i+1 or w[i]=="no" and w[i+1]=="one" and i+2
		if not k or not memory[w[k]] then return end
		local q=w[k+1]
		local inner
		if q=="what" and w[k+2]=="happened" and w[k+3]=="to" then
			local obj=argument(k+4,j)
			if obj then return obj.ja.."がどうなったのかは誰も"..memory[w[k]] end
		elseif q=="who" then
			local _,result=embedded(k+2,j,prior,true)
			if not result then result=verb(k+2,j,nil,prior) end
			if result then
				if prior and pronoun[w[j]] then result=result:gsub("^これらを",""):gsub("^これを","") end
				inner="誰が"..result
			end
		elseif questions[q] then
			if k+1==j and prior then
				if prior.sentence and q=="why" and w[k]=="knows" then return "なぜかは誰も知らない" end
				local omitted={why="その理由",when="いつのことか",where="その場所",how="その方法"}
				return omitted[q].."は誰も"..memory[w[k]]
			end
			-- A trailing time phrase usually modifies the event being asked
			-- about, not the time at which the narrator knows the answer.
			local when=""
			for n=k+3,j-1 do
				if w[n]=="before" or w[n]=="after" or w[n]=="during" then
					local time=timeAt(n,j)
					if time then when,j=time,n-1;break end
				end
			end
			local actor,value,same=embedded(k+2,j,prior)
			if not actor then actor,value,same=finite(k+2,j,prior) end
			if actor then
				local place=q=="where" and actor.locative
				if when~="" and value:find("^今でも") then
					when=when:gsub("に$","").."も"
					value=value:gsub("^今でも","")
				end
				inner=(place and "どこに" or questions[q])..(same and "" or actor.ja.."が")..when..value
			end
		end
		if inner then return inner..(prior and prior.sentence and "か" or "のか")..(prior and "は" or "、").."誰も"..memory[w[k]] end
	end

	return function(i,j,prior)
		if budget<0 or i>=j then return end
		if w[i]=="no" or w[i]=="nobody" then return indirect(i,j,prior) end
		if w[i]=="what" or w[i]=="whoever" then return free(i,j) end
		for k=i+1,j-1 do
			if commas[k] and temporal[w[i]] and temporal[w[k+1]] then
				local a,b=argument(i+1,k),argument(k+2,j)
				if a and b then return temporal[w[i]]..a.ja.."、"..temporal[w[k+1]]..b.ja.."だ",b end
			end
			if commas[k] and (w[i]=="though" or w[i]=="although" or temporal[w[i]]) then
				local actor,value=finite(k+1,j)
				if actor then
					local adj=state(i+1,k,actor)
					if temporal[w[i]] then
						local color=i+2==k and w[i+1]=="bright" and colors[w[k]]
						local past=color and "鮮やかな"..color.."だった" or i+1==k and property(actor,w[k],true)
						if past then return temporal[w[i]]..past..actor.ja.."も"..value,actor end
					elseif adj then return adj.."が、"..actor.ja.."は"..value,actor end
				end
			end
			if commas[k] or relative[w[k+1]] then
				local actor=argument(i,k)
				if actor then
					local value
					-- With a picture of a person, the relative subject is
					-- normally the person, not the picture.
					local referent=actor
					if actor.kind=="image" and relative[w[k+1]] then
						for pos=k-1,i+1,-1 do
							if w[pos]=="of" then
								local inner=argument(pos+1,k)
								if inner and (inner.kind=="person" or inner.kind=="animal") then referent=inner;break end
							end
						end
					end
					if w[k+1]=="whose" then
						local part,statement=finite(k+2,j)
						if part then value=part.ja..(statement:find("れた$") and "を" or "が")..statement end
					elseif relative[w[k+1]] then value=pred(k+2,j,referent)
					else value=state(k+1,j,actor) end
					if value then
						if value:find("行方不明だ$") then value=value:sub(1,-4).."の"
						elseif value:find("だ$") then value=value:sub(1,-4).."な" end
						return value..actor.ja,actor
					end
				end
			end
		end
		local actor,value,same,particle=finite(i,j,prior)
		if actor then
			local title=actor.ja
			if prior and prior.kind=="person" and (actor.det=="his" or actor.det=="her") then
				if actor.head=="dog" or actor.head=="cat" then title="飼い"..title
				else title=(actor.det=="his" and "彼の" or "彼女の")..title end
			end
			return (same and "" or title..(particle or "は"))..value,actor
		end
	end
end
