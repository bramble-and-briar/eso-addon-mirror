-- Read informal suggestions before punctuation splits an if-clause from
-- its question. All tokens must belong to the same proposal. A dependency
-- we can't resolve leaves the line to the existing readers.
local T = PBsTranslateX
local actors = {
	i="", we="みんなで", you="自分が", someone="誰かが", somebody="誰かが", anyone="誰かが",
	tank="タンクが", healer="ヒーラーが", runner="運搬役が", necro="ネクロマンサーが",
	necromancer="ネクロマンサーが", warden="ウォーデンが",
}
local speaker = {i="",we="自分たちは",he="彼は",she="彼女は",you="そっちは",they="彼らは"}
local offers = {healer="ヒーラー", tank="タンク", dps="火力役", dd="火力役", heals="回復",
	healing="回復", rez="蘇生", res="蘇生", help="手伝い"}
local attributes = {hp="体力", health="体力", mag="マジカ", magicka="マジカ", stam="スタミナ", stamina="スタミナ"}
local verbs = {
	have="have", had="have", has="have", got="have",
	go="change", went="change", goes="change", turn="change", turned="change",
	grab="take", grabbed="take", grabs="take", take="take", took="take", takes="take",
	pick="pick", picks="pick", picked="pick",
	synergize="synergy", synergized="synergy", synergise="synergy", synergised="synergy",
	activate="use", activated="use", used="use", uses="use", use="use",
	port="port", ported="port", teleport="port", teleported="port",
	jump="jump", jumped="jump", run="run", ran="run", swim="swim", swam="swim",
	block="block", blocked="block", dodge="dodge", dodged="dodge",
}
local forms = {goliath="骨の巨人", werewolf="ウェアウルフ", ["bone goliath"]="骨の巨人",
	["ravenous goliath"]="貪欲な巨人", ["pummeling goliath"]="怒りの巨人"}
local places = {lava="溶岩", water="水", river="川", keep="砦", tower="塔", bridge="橋", gate="門"}
local portals = {port=true, portal=true, gate=true}
local modals = {would=true, could=true, will=true, can=true}
local referents = {it=true, that=true, this=true}
local article = {a=true, an=true, the=true}
local function skipArticle(w,i)
	return article[w[i]] and i+1 or i
end

-- "k" normally stands for OK. Only consume it as a magnitude between
-- a number and a resource, and do the decimal shift without rounding.
local function resource(w,i)
	local amount = w[i]
	if not amount then return end
	local k = amount:sub(-1)=="k"
	if k then amount=amount:sub(1,-2) end
	i=i+1
	if not k and w[i]=="k" then k,i=true,i+1 end
	local stat = attributes[w[i]]
	if not stat then return end
	local whole,fraction = amount:match("^(%d+)%.(%d+)$")
	if not whole then whole,fraction=amount:match("^(%d+)$"),"" end
	if not whole or #whole>7 or #fraction>3 or (not k and fraction~="") then return end
	local value = tonumber(k and (whole..fraction..("0"):rep(3-#fraction)) or whole)
	local high,low=math.floor(value/10000),value%10000
	return stat, (high>0 and high.."万" or "")..((low>0 or high==0) and low or ""), i+1
end

-- Use a common verb group in a subordinate event and in a modal question.
-- Prefer a phrasal verb over its first word. Keep the end index so that
-- the next adverb stays in the clause that owns it.
local events={
	die={ja="倒れる",class="1"},arrive={ja="着く",class="5"},
	respawn={ja="復活する",class="s"},leave={ja="去る",class="5"},
	["get in"]={ja="入る",class="5"},["get out"]={ja="出る",class="1"},
	["get through"]={ja="通り抜ける",class="1"},escape={ja="逃げる",class="1"},
	["sneak back"]={ja="戻る",class="5",manner="こっそり"},
	["sneak in"]={ja="忍び込む",class="5"},["sneak out"]={ja="抜け出す",class="5",manner="こっそり"},
	["make it back"]={ja="戻る",class="5"},["fall back"]={ja="退く",class="5"},
	["show up"]={ja="来る",class="k"},["get back"]={ja="戻る",class="5"},
	["come back"]={ja="戻ってくる",class="k"},["return"]={ja="戻る",class="5"},
	appear={ja="現れる",class="1"},["turn up"]={ja="現れる",class="1"},
	recover={ja="回復する",class="s"},attack={ja="攻撃する",class="s"},
	fall={ja="落ちる",class="1"},["wake up"]={ja="目を覚ます",class="5"},
}
local inflected={died="die",dies="die",left="leave",came="come",got="get",fell="fall",woke="wake",made="make"}
local function event(w,i,last)
	if i>last then return end
	local root=inflected[w[i]] or w[i]
	if not events[root] and root:find("s$") then root=root:sub(1,-2) end
	local extended=i+2<=last and events[root.." "..w[i+1].." "..w[i+2]]
	if extended then return extended,i+3 end
	local compound=i<last and events[root.." "..w[i+1]]
	if compound then return compound,i+2 end
	if events[root] then return events[root],i+1 end
end

local participants={guard="衛兵が",guards="衛兵が",enemy="敵が",enemies="敵が",
	boss="ボスが",bosses="ボスが",reinforcements="援軍が",allies="味方が",they="相手が"}
local detection={spot=true,spots=true,see=true,sees=true,notice=true,notices=true}
-- Non-finite clauses can have an explicit observer ("guards seeing us")
-- or share the main subject ("being seen"). A missing observer is not
-- an assertion that the guards, or any particular faction, are present.
local perception={hearing="物音を聞かれずに",heard="物音を聞かれずに",seeing="見つからずに",spotting="見つからずに",noticing="気づかれずに",detecting="見つからずに",
	seen="見つからずに",spotted="見つからずに",noticed="気づかれずに",detected="見つからずに",caught="捕まらずに"}
local function observer(w,i)
	i=skipArticle(w,i)
	local word=w[i]
	if word=="anyone" or word=="anybody" then return "誰にも",i+1 end
	if word=="them" then return "相手に",i+1 end
	local who=participants[word] or actors[word]
	if who and who:find("が$") then return who:gsub("が$","に"),i+1 end
end
local objectives={scroll="星霜の書",relic="遺物",flag="旗"}
local function objective(w,i)
	i=skipArticle(w,i)
	local owned=w[i]=="our"
	if owned then i=i+1 end
	if w[i]=="elder" and w[i+1]=="scroll" then i=i+1 end
	if objectives[w[i]] then return (owned and "自軍の" or "")..objectives[w[i]].."を",i+1 end
end
local report={gone="なくなった",missing="なくなっている",stolen="盗まれた",lost="失われた"}
local cognition={notice=true,notices=true,realize=true,realizes=true,realise=true,realises=true}
local reported={took="取った",grabbed="取った",lost="失った",dropped="落とした",stole="盗んだ"}
local function perceived(w,i,last,theme)
	if w[i]=="that" then i=i+1 end
	if theme and w[i]=="it" and w[i+1]=="is" and i+2<=last and report[w[i+2]] then
		return report[w[i+2]].."と",i+3
	end
	local v=w[i+1]=="ever" and i+2 or i+1
	if v<last and (w[i]=="we" or w[i]=="i") and reported[w[v]] then
		local obj,k=objective(w,v+1)
		if w[v+1]=="it" and theme then obj,k=theme,v+2 end
		if obj then return obj..reported[w[v]].."と",k,obj end
	end
	local object,k=objective(w,i)
	if object and k<last and w[k]=="is" and report[w[k+1]] then
		return object:gsub("を$","が")..report[w[k+1]].."と",k+2
	end
end
local avoided={losing="失わずに",dropping="落とさずに",taking="取らずに"}
local function without(w,i,last,theme)
	i=i+1
	local token=w[i]
	if avoided[token] then
		local obj,nextIndex=objective(w,i+1)
		if obj then return obj..avoided[token],nextIndex end
		return
	end
	if token=="being" or token=="getting" then
		local form=w[i+1]
		local verb=perception[form]
		if not verb or form:find("ing$") then return end
		i=i+2
		local who=""
		if w[i]=="by" then
			who,i=observer(w,i+1)
			if not who then return end
		end
		return who..verb,i
	end
	if token=="alerting" or token=="aggroing" then
		local who,nextIndex=observer(w,i+1)
		if who then return who..(token=="alerting" and "気づかれずに" or "狙われずに"),nextIndex end
		return
	end
	local who,k=observer(w,i)
	if not who or k>last then return end
	if w[k]=="knowing" or w[k]=="realizing" or w[k]=="realising" or w[k]=="noticing" and theme then
		local report,finish,topic=perceived(w,k+1,last,theme)
		if report and topic then
			local agent=w[i]=="them" and "" or who
			if agent~="" then return report:gsub("と$","ことを")..agent.."知られずに",finish,topic end
			return report:gsub("と$","ことに").."気づかれずに",finish,topic
		end
	end
	local verb=perception[w[k]]
	if not verb or not w[k]:find("ing$") then return end
	if w[k+1]=="us" or w[k+1]=="me" then return who..verb,k+2 end
	if w[k]=="noticing" then
		local state,p=perceived(w,k+1,last)
		if state then return state..who..verb,p end
		return who..verb,k+1
	end
end
local function whenClause(w,i,last,theme)
	local link=w[i]
	if link~="before" and link~="after" then return end
	local j=skipArticle(w,i+1)
	local who=actors[w[j]] or participants[w[j]]
	local verb,finish=event(w,j+1,last)
	local discover=(w[j+1]=="find" or w[j+1]=="finds") and w[j+2]=="out"
	local know=w[j+1]=="knows" or w[j+1]=="know"
	local state,k,actionReport=perceived(w,discover and j+3 or j+2,last,theme)
	if who and (discover or know or cognition[w[j+1]]) and state then
		local agent=w[j]=="they" and "" or w[j]=="anyone" and "誰かに" or who:gsub("が$","に")
		local indirect=discover and actionReport
		who=(indirect and state:gsub("と$","のが") or state)..agent
		verb,finish={ja=indirect and "ばれる" or know and "知られる" or "気づかれる",class="1"},k
	elseif who and j+2<=last and detection[w[j+1]] and (w[j+2]=="us" or w[j+2]=="me") then
		verb,finish={ja="見つかる",class="5"},j+3
		who=w[j]=="they" and "" or who:gsub("が$","に")
	-- A separable phrasal verb can surround its object.
	elseif who and j+3<=last and (w[j+1]=="cut" or w[j+1]=="cuts") and w[j+3]=="off"
		and (w[j+2]=="us" or w[j+2]=="me") then
		verb,finish={ja="退路を断たれる",class="1"},j+4
		who=w[j]=="they" and "" or who:gsub("が$","に")
	end
	if not who or not verb then return end
	local time=link=="before" and (verb.ja.."前に") or (T.PlainPast(verb.ja,verb.class).."後に")
	return who..time,finish,actionReport
end

local manner={["in time"]="時間内に",["on time"]="時間どおりに",safely="無事に",quickly="急いで",together="一緒に"}

local function action(w,i,last,theme,question)
	local initial=w[i]
	local op=verbs[initial]
	local motion,finish=event(w,i,last)
	-- A particle can precede a full noun, but not an object pronoun.
	-- With no following objective, "get back" remains motion.
	local front=(initial=="take" or initial=="get") and w[i+1]=="back" and objective(w,i+2)
	if front then motion,finish,op=nil,i+2,"take"
	elseif not motion and initial=="get" then op="take" end
	local pending=false
	if not op and not motion then return end
	i=finish or i+1
	local obj,ja,class="",nil,"5"
	if motion then ja,class=motion.ja,motion.class
	elseif op=="change" then
		if w[i]=="into" then i=i+1 end
		local name=forms[w[i]]
		if not name and i<last then
			name=forms[w[i].." "..w[i+1]]
			if name then i=i+1 end
		end
		if not name then return end
		obj,ja,class,i=name.."に","変身する","s",i+1
	elseif op=="take" or op=="pick" then
		if op=="pick" then
			if w[i]~="up" then return end
			i=i+1
		end
		if question and (initial=="take" or initial=="get") and w[i]=="it" and w[i+1]=="back" then
			obj,i=theme or "",i+1
			pending=not theme
		else obj,i=objective(w,i) end
		if not obj then return end
		ja=(initial=="get" or question and op=="take") and "取る" or "拾う"
	elseif op=="synergy" or op=="use" then
		i=skipArticle(w,i)
		local synergy=op=="synergy"
		if w[i]=="synergy" then
			if w[i+1]~="on" then return end
			synergy,i=true,skipArticle(w,i+2)
		end
		if w[i]=="warden" or w[i]=="wardens" then
			obj,i="ウォーデンの",i+1
			if w[i]=="'s" then i=i+1 end
		end
		if not portals[w[i]] or (obj=="" and w[i]~="portal") then return end
		i=i+1
		if w[i]=="synergy" then synergy,i=true,i+1 end
		if not synergy and obj=="" then obj,ja="ポータルを","使う"
		else
			obj=obj.."ポータル"..(synergy and "のシナジー" or "").."で"
			ja,class="転移する","s"
		end
	elseif op=="port" and w[i]=="to" and w[i+1]=="warden" and T.cyrodiilPriority then
		obj,ja,class,i="ウォーデン砦に","移動する","s",i+2
	elseif op=="jump" then ja="飛び込む"
	elseif op=="run" then ja="走る"
	elseif op=="swim" then ja="泳ぐ"
	elseif op=="block" then ja,class="防御する","s"
	elseif op=="dodge" then ja,class="回避する","s"
	else return end

	local recovering=front or op=="take" and w[i]=="back" and (initial=="get" or initial=="take")
	if recovering then
		if not pending then theme=obj end
		ja="取り戻す"
		if not front then i=i+1 end
	end
	local how,where,time,adv,avoid,reportedTheme
	while i<=last do
		local prep=w[i]
		local phrase=i<last and manner[prep.." "..w[i+1]]
		if not adv and (phrase or manner[prep]) then
			adv=phrase or manner[prep]
			i=i+(phrase and 2 or 1)
		elseif (prep=="before" or prep=="after") and not time then
			time,i,reportedTheme=whenClause(w,i,last,theme)
			if not time then return end
			if pending and reportedTheme then theme=reportedTheme end
			if recovering and reportedTheme==obj then obj="" end
		elseif prep=="without" and not avoid then
			local topic
			avoid,i,topic=without(w,i,last,theme)
			if not avoid then return end
			if topic then
				if pending then theme=topic end
				if recovering and obj==topic then obj="" end
			end
		elseif prep=="with" and not how then
			local aid=w[i+1]
			if aid=="heals" or aid=="healing" then how="回復を受けながら"
			elseif aid=="shields" then how="シールドを張って"
			else return end
			i=i+2
		elseif (prep=="in" or prep=="from" or prep=="into" or prep=="near") and not where then
			i=skipArticle(w,i+1)
			local noun=places[w[i]]
			if not noun then return end
			local post=({["in"]="の中で", from="の中から",into="に",near="の近くで"})[prep]
			if op=="jump" and prep=="in" then post="に" end
			where,i=noun..post,i+1
		else break end
	end
	if op=="jump" and not where or pending and not theme then return end
	return {ja=ja,class=class,recovering=recovering,reportedTheme=reportedTheme,theme=recovering and theme or (op=="take" or op=="pick") and obj,time=time or "",avoid=avoid,adjunct=(avoid or "")..(adv or "")..(motion and motion.manner or "")..(how or "")..(where or "")..obj},i
end

local outcomes={survive="生き残れる",escape="逃げ切れる",win="勝てる",die="倒れる",wipe="全滅する"}
local function question(w,n)
	if modals[w[n-2]] and referents[w[n-1]] and w[n]=="work" then
		return n-3,"、うまくいくかな？"
	end
	-- Separate a second, overt subject in an ability question from the
	-- hypothetical situation. The modal governs that predicate only.
	for p=4,n-2 do
		if modals[w[p]] then
			local j=skipArticle(w,p+1)
			if not actors[w[j]] then return end
			local start=j+1
			if start==n and outcomes[w[n]] then
				return p-1,"、"..outcomes[w[n]].."かな？",w[j]
			end
			if w[start]=="be" and w[start+1]=="able" and w[start+2]=="to" then
				start=start+3
			elseif w[p]~="could" and w[p]~="can" then return end
			local node,after=action(w,start,n)
			if not node or after~=n+1 then return end
			local possible=T.PotentialStem(node.ja,node.class).."るかな？"
			return p-1,"、"..node.time..node.adjunct..possible,w[j]
		end
	end
end
local function render(w,n)
	-- A question with no auxiliary or punctuation is common in zone chat.
	-- Explicitly punctuated requests retain the engine's polite register.
	if (w[1]=="anyone" or w[1]=="anybody") and not w.mark then
		local i=w[2]=="still" and 3 or 2
		if w[i]=="need" or w[i]=="needs" then
			local j=skipArticle(w,i+1)
			if n==j and offers[w[j]] then
				return (i==3 and "まだ" or "")..offers[w[j]].."が必要な人いる？"
			end
		end
	end
	local stat,amount,after=resource(w,1)
	if stat and after>n and not w.mark then return stat..amount end
	if speaker[w[1]] and (verbs[w[2]]=="have" or w[2]=="need") and w.mark~="?" then
		local p=w[3]=="got" and 4 or 3
		local attribute,value,finish=resource(w,p)
		if attribute and finish>n then
			local predicate=w[2]=="had" and "あった" or w[2]=="need" and "必要" or "ある"
			return speaker[w[1]]..attribute.."が"..value..predicate
		end
	end
	local think=w[1]=="think" and 1 or w[1]=="do" and w[2]=="you" and w[3]=="think" and 3
	local modal,actor,start=1,2,3
	if think then actor,modal,start=think+1,think+2,think+3 end
	if (w[modal]=="can" or w[modal]=="could") and (w[actor]=="we" or w[actor]=="i") and n>=start+2 then
		-- Keep the modifier on the action that consumed it. A single
		-- question can coordinate several actions under one modal.
		local parts={}
		local pos,theme=start,nil
		while pos<=n and #parts<4 do
			local node,finish=action(w,pos,n,theme,true)
			if not node then break end
			local prefix=node.time..node.adjunct
			if #parts>0 and theme and node.reportedTheme==theme then prefix=prefix:sub(#theme+1) end
			if finish==n+1 then
				if node.avoid or #parts>0 or node.time~="" and (node.recovering or event(w,pos,n)) then
					parts[#parts+1]=prefix..T.PotentialStem(node.ja,node.class)..(think and "ると思う？" or "るかな？")
					return table.concat(parts,"、")
				end
				break
			end
			if w[finish]~="and" or finish<=pos then break end
			parts[#parts+1]=prefix..T.TeForm(node.ja,node.class)
			pos,theme=finish+1,node.theme
		end
	end
	local last,ending,asked=question(w,n)
	if last==0 then return "それでうまくいくかな？" end
	local start,preface=1,""
	if w[1]=="just" and (w[2]=="a" or w[2]=="an") and (w[3]=="thought" or w[3]=="idea") then
		start,preface=4,"ふと思ったんだけど、"
	end
	if w[start]=="what" and not ending then
		last,ending,start=n,"どうかな？",start+1
	end
	if w[start]~="if" or not last then return end
	local i=skipArticle(w,start+1)
	local who=w[i]
	local subject=actors[who]
	if subject==nil then return end
	i=i+1
	local tree={}
	local state,current,actor="",who,""
	local countCondition
	while i<=last do
		if #tree>7 then return end
		if verbs[w[i]]=="have" and not countCondition and #tree==0 then
			local attribute,value,nextPos=resource(w,i+1)
			if not attribute then return end
			countCondition=attribute.."が"..value
			if who=="someone" or who=="somebody" or who=="anyone" then
				subject=countCondition.."ある人が"
			elseif who=="i" then state=countCondition.."ある状態で"
			else state=attribute..value.."で" end
			i=nextPos
		else
			local node,nextPos=action(w,i,last)
			if not node or nextPos>last+1 then return end
			node.subject=actor
			tree[#tree+1]=node
			actor=""
			i=nextPos
		end
		if i<=last and (w[i]=="and" or w[i]=="then") then
			i=i+1
			if w[i]=="then" then i=i+1 end
			local j=skipArticle(w,i)
			if actors[w[j]] and (verbs[w[j+1]] or event(w,j+1,last)) then
				if w[j]~=current then
					actor=w[j]=="i" and "私が" or actors[w[j]]
					current=w[j]
				end
				i=j+1
			end
			if i>last then return end
		end
	end
	if asked and asked~=current then ending="、"..actors[asked]..ending:sub(#"、"+1) end
	if #tree==0 then
		if countCondition and asked and current==who and subject==actors[who] then
			return preface..subject..countCondition.."あれば"..ending
		end
		return
	end
	if asked==current and asked==who and who=="we" then subject="" end
	local result={}
	for index,node in ipairs(tree) do
		local verb
		if index<#tree then verb=T.TeForm(node.ja,node.class)
		elseif asked then
			local row=node.class=="5" and T.GODAN[node.ja:sub(-3)]
			verb=node.ja:sub(1,-4)..(row and row[3] or "れ").."ば"
		else verb=T.PlainPredicate(node,{conditional=true}) end
		local subjectHere=index==1 and (subject..state) or node.subject
		result[index]=node.time..subjectHere..node.adjunct..verb
	end
	return preface..table.concat(result,"、")..ending
end

function T.ReadProposal(tokens)
	local n=#tokens
	if n<2 or n>68 then return end
	local lead=tokens[1].w
	if tokens[1].kind~="num" and not (speaker[lead] and n<=7 or lead=="what" or lead=="if" or lead=="just" or lead=="anyone"
		or lead=="anybody" or lead=="think" or lead=="do" or modals[lead] or (lead and lead:match("^%d+k$"))) then return end
	local w={}
	for _,token in ipairs(tokens) do
		local raw=T.Lower(token.orig or token.v or token.w or "")
		if T.userLexicon[raw] then return end
		if token.kind=="word" or token.kind=="num" then
			-- The general tokenizer may read the contraction in "it's gone"
			-- as perfect have. Retain the surface copula for a state report.
			local copula=raw=="is" and w[#w]=="it"
			w[#w+1]=(raw=="k" or copula) and raw or token.w or token.v
			w.mark=nil
		elseif token.v=="?" or token.v=="." or token.v=="," then w.mark=token.v
		else return end
	end
	return render(w,#w)
end

-- Keep the same senses in longer, unrelated sentences. Only join a
-- contiguous token span. No changes to the global vocabulary, trade prices,
-- standalone "k" or the Cyrodiil destination "port to Warden".
local comparison = {under=true,over=true,below=true,above=true,like=true,about=true,around=true,almost=true,
	roughly=true,than=true,least=true,most=true,nearly=true}
function T.BindChatTerms(items)
	local function key(j)
		local t=items[j]
		if not t then return end
		return (t.orig=="k" or t.orig=="K") and "k" or t.w or t.v
	end
	local i=1
	while i<=#items do
		local w=key(i)
		local length,value
		if (items[i].kind=="num" and key(i+1)=="k") or (items[i].kind=="word" and w:match("^%d+k$")) then
			local stat,n,after=resource({w,key(i+1),key(i+2)},1)
			if stat and not T.userLexicon.k then
				if comparison[key(i-1)] then
					-- Comparison predicates read the number and the unit separately.
					if after==4 then
						local compound=w.."k"
						items[i]={kind="word",w=compound,orig=compound,base=compound}
						table.remove(items,i+1)
					end
				else length,value=after-1,stat..n end
			end
		elseif w=="warden" or w=="wardens" then
			local j=key(i+1)=="'s" and i+2 or i+1
			if key(j)=="portal" or key(j)=="port" or
				(key(j)=="gate" and (key(j+1)=="synergy" or key(i-1)=="use" or key(i-1)=="synergize")) then
				local synergy=key(j+1)=="synergy"
				length=j-i+(synergy and 2 or 1)
				value="ウォーデンのポータル"..(synergy and "のシナジー" or "")
			end
		end
		if length then
			local words={}
			for k=i,i+length-1 do words[#words+1]=key(k) end
			local phrase=table.concat(words," ")
			if not T.userLexicon[phrase] then
				items[i]={kind="word",w=phrase,orig=phrase,base=phrase,entry={pos="n",ja=value}}
				for _=2,length do table.remove(items,i+1) end
			end
		end
		i=i+1
	end
end
