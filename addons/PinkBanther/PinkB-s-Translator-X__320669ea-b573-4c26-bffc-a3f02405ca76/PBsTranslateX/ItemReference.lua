-- Noun attachment in item prose. A relative supplies one missing role.
-- Resolve only complete spans. Ordinary nouns are cached by span; the
-- head of "one" and its host are inherited from a particular argument.
local A=PBS_TRANSLATE_X
if not A then return end
local V,T=A.ItemVerbs,A.engine
local links={who=true,whom=true,that=true,which=true,whose=true}
local relation={under="の下",beneath="の下",below="の下",above="の上",on="",inside="の中",within="の中",
	["in"]="の中",behind="の裏",beside="の隣",near="の近く",before="の前",after="の後"}
local roles={across=true,through=true,["in"]=true,on=true,with=true,["for"]=true,from=true,to=true,under=true,beneath=true,inside=true}
local people={i="私",you="あなた",she="彼女",he="彼",they="彼ら",we="私たち",someone="誰か"}
local pronouns={it=true,them=true,him=true,her=true}
local function node(head,value,recalled)
	return {head=head.head,kind=head.kind,det=head.det,plural=head.plural,ja=value,attached=true,recalled=recalled}
end
local motion={escape="逃げる",pass="通る",flee="逃げる"}
local memory={remember={"覚えている","1"},know={"知っている","1"},meet={"会う","5","に"}}
local function event(word,patient)
	local base=V.lemma(word)
	local entry=base and (memory[base] or V.sense(base,patient))
	if not entry then return end
	if base=="lock" and (patient.head=="door" or patient.head=="chest") then entry={"鍵をかける","1"} end
	if base=="send" and patient.head=="letter" then entry={"出す","5"} end
	local _,past=V.root(word)
	return entry,past or word:find("ed$")~=nil,base
end
-- The referent of a pronoun in a relative can be its outer subject,
-- even when the relative is itself nested under a possessive ("of").
local function remembered(head,host,base,action,past,once)
	local lead=once and "かつて" or ""
	if base=="own" and once and past and head.kind=="person" then
		return lead.."の持ち主だった"
	end
	local state=base=="wear" or base=="hold" or base=="own"
	if head.head=="hand" or head.head=="finger" then
		if base=="hold" then action={"握る","5"}
		elseif base=="guide" then action,state={"操る","5"},true end
	end
	if base=="wear" and host.head=="mask" then action={"着ける","1"} end
	local verb=action[1]
	if past then verb=state and T.TeForm(verb,action[2]).."いた" or T.PlainPast(verb,action[2]) end
	return lead.."自分を"..verb
end
local function inflect(entry,past,form)
	local ja,class=entry[1],entry[2]
	if form and form.modal then ja,class=T.PotentialStem(ja,class).."る","1" end
	return T.PlainPredicate({ja=ja,class=class},{past=past,negative=form and form.neg~=nil})
end

-- Prepositions select a semantic role on the governing verb. A source is
-- distinct from the maker of a passive and a place need not modify the noun.
local complements={
	from={buy="から",steal="から",receive="から",borrow="から",take="から",remove="から"},
	to={sell="に",give="に",deliver="に",send="に",write="に",["return"]="に"},
	["in"]={hide="に",store="に",place="に",bury="に",leave="に",find="で",buy="で",
		make="で",forge="で",write="で",paint="で",build="に"},
	["for"]={make="のために",buy="のために",write="のために",forge="のために",paint="のために",craft="のために"},
	with={write="で",open="で",unlock="で",cut="で",kill="で",paint="で",draw="で",carve="で"},
}
local transitive={}
for _,mapping in pairs(complements) do
	for base in pairs(mapping) do transitive[base]=true end
end
function V.hasComplement(word)
	return transitive[V.lemma(word)]
end
-- Read the same argument slots in main clauses, relative clauses with an
-- object gap, and passives. Require a complete parse on both sides.
function V.complement(w,k,j,read,patient)
	local base=V.lemma(w[k])
	if not V.actions[base] then return end
	for p=k+(patient and 1 or 2),j-1 do
		local role=complements[w[p]]
		local case=role and role[base]
		if case and not T.userLexicon[w[p]] then
			local obj=patient or read(k+1,p-1)
			local other=obj and not obj.amount and read(p+1,j,patient)
			if other and not (other.site or other.amount) then
				return other.ja..case,obj,other
			end
		end
		if patient then break end
	end
end

-- Resolve agent and complement independently of their order. A source
-- introduced by "from" does not supply the agent of a passive.
function V.passiveRoles(w,k,j,read,patient)
	local base=V.lemma(w[k])
	if not transitive[base] or not V.actions[base] then return end
	local prefix,agent,role
	local p=k+1
	while p<=j do
		local prep=w[p]
		if T.userLexicon[prep] then return end
		-- A preposition in a relative belongs to the embedded verb. Try
		-- one complete argument before splitting off a second role.
		local item=read(p+1,j)
		local stop=j+1
		if not item then
			for q=j-1,p+2,-1 do
				if w[q]=="by" or complements[w[q]] then
					item=read(p+1,q-1)
					if item then stop=q;break end
				end
			end
		end
		if not item or item.amount or item.site then return end
		local case=complements[prep] and complements[prep][base]
		if prep=="by" and not agent and item.kind=="person" then agent=item.ja
		elseif case and not prefix then prefix,role=item.ja..(base=="find" and (item.head=="box" or item.head=="chest" or item.head=="bag") and "の中で" or case),prep
		else return end
		p=stop
	end
	if not prefix then return end
	local entry=V.sense(base,patient)
	if base=="find" and not agent then return prefix.."見つかった" end
	if role=="to" then
		if base=="give" then entry={"贈る","5"} end
		if base=="send" and patient.head=="letter" then entry={"出す","5"} end
		prefix=(agent and agent.."から" or "")..prefix
	elseif agent then
		return agent.."が"..prefix..T.PlainPast(entry[1],entry[2])
	end
	return prefix..T.PassiveStem(entry[1],entry[2]).."た"
end

function A.ItemReferences(w,lexical,property,operators)
	local read
	local remaining,memo=96,{}
	local function argument(i,j,depth,host)
		if i>j then return end
		if i==j and people[w[i]] and not T.userLexicon[w[i]] then
			return {head=w[i],kind="person",ja=people[w[i]]}
		end
		local obj=read(i,j,depth+1,host)
		if obj and not (obj.site or obj.amount) then return obj end
	end
	local function location(i,j,depth)
		if w[i]=="next" and w[i+1]=="to" and i+2==j and pronouns[w[j]] and not T.userLexicon.next then return "隣の" end
		if not relation[w[i]] or i>=j or T.userLexicon[w[i]] then return end
		if i+1==j and pronouns[w[j]] and not T.userLexicon[w[j]] then
			return "その"..relation[w[i]]:gsub("^の","")..(relation[w[i]]=="" and "" or "の")
		end
		local loc=argument(i+1,j,depth)
		if loc then return loc.ja..relation[w[i]].."の" end
	end

	local function extra(k,j,depth,patient)
		if k+2>j or depth>=4 then return end
		return V.complement(w,k,j,function(a,b,prior)
			local host=prior and {head=prior.head,kind=prior.kind,plural=prior.plural,explicit=true}
			return argument(a,b,depth,host)
		end,patient)
	end
	-- Accept a passive relative with or without an overt auxiliary. Bind
	-- the prepositional argument to the embedded predicate only.
	local function passive(head,i,j,depth)
		local f=V.operator(w,i,j)
		if not f or f.neg or f.inference or f.modal or f.aux and not f.be or f.last~=j then return end
		local k=f.first
		if k>j then return end
		local entry,past,base=event(w[k],head)
		if not entry or not (past or V.participle(w[k])) or memory[base] then return end
		local last=k
		local particle=k<j and V.particle(w[k],w[k+1])
		if particle and not (particle.change or particle.result) then entry,last=particle,k+1 end
		local prefix=f.lead
		if last<j then
			local prep=w[last+1]
			if not roles[prep] and prep~="by" or T.userLexicon[prep] then return end
			if not f.perfect and depth<4 and not particle then
				local result=V.passiveRoles(w,k,j,function(a,b) return argument(a,b,depth) end,head)
				if result then return prefix..result end
			end
			local complement=extra(last,j,depth,head)
			if complement then
				if base=="find" then return complement..prefix..(f.perfect and "見つかっている" or "見つかった") end
				return complement..prefix..T.PassiveStem(entry[1],entry[2])..(f.perfect and "ている" or "た")
			end
			local obj=argument(last+2,j,depth)
			if not obj then return end
			if prep=="by" then
				local impact=V.impact(obj,base,head,true,prefix,particle and w[last])
				if impact then return impact end
				if obj.kind~="person" then return end
				return obj.ja.."が"..prefix..T.PlainPast(entry[1],entry[2])
			end
			if prep=="for" then prefix=obj.ja.."のために"..prefix
			elseif prep=="in" or prep=="inside" then prefix=obj.ja.."で"..prefix
			else return end
		elseif not f.be then return end
		return prefix..T.PassiveStem(entry[1],entry[2])..(f.perfect and "ている" or "た")
	end

	-- A fronted or stranded preposition takes the head as its complement.
	-- A passive purpose can refer back to the tool, not to a new maker.
	local function modifier(head,i,j,depth,link,role,host)
		if i>j or depth>4 or remaining<=0 or T.userLexicon[w[i]] or T.userLexicon[role] or T.userLexicon[link] then return end
		remaining=remaining-1
		if not role and roles[w[j]] and not T.userLexicon[w[j]] then role=w[j];j=j-1 end
		if i>j then return end
		if not role and not link then
			local place=location(i,j,depth)
			if place then return node(head,place..head.ja) end
		end
		if role=="for" and i+2<=j and w[i]=="it" and host and not T.userLexicon[role] then
			local f=V.operator(w,i+1,j)
			if f and f.be and not (f.neg or f.modal or f.inference) and f.first==j and f.lead=="" then
				local base=V.lemma(w[j])
				if base=="make" or base=="forge" or base=="craft" then
					local result=node(head,"本来の"..head.ja)
					result.purpose=true
					return result
				end
			end
		end

		if link and link~="whose" and not role and (T.Syntax.L.BE[w[i]] or w[i]=="has" or w[i]=="have" or w[i]=="had") then
			local voice=passive(head,i,j,depth)
			if voice then return node(head,voice..head.ja) end
		end
		if link and link~="whose" and not role and operators and operators.qualify then
			local result=operators.qualify(i,j,head)
			if result then return node(head,result..head.ja) end
		end
		if role=="through" or role=="across" then
			if i>=j then return end
			local move=motion[V.lemma(w[j])]
			local actor=move and argument(i,j-1,depth)
			if actor then
				local _,past=V.root(w[j])
				local path=role=="across" and "渡って" or ""
				return node(head,actor.ja.."が"..path..(past and T.PlainPast(move,move=="通る" and "5" or "1") or move)..head.ja)
			end
			return
		end

		-- An inanimate subject of an object relative can be an instrument
		-- introduced by the preceding clause. Never guess from the nearest
		-- noun alone. Require agreement and an attested tool/action pair.
		if host and not role and link~="whose" and i+1==j and host.ja and not host.ja:find("#",1,true)
			and (w[i]=="it" and not host.plural or w[i]=="they" and host.plural) then
			local verb=V.lemma(w[j])
			local noun=A.ItemReading.headName(host.head)
			local lock=head.head=="door" or head.head=="chest" or head.head=="lock" or head.head=="box"
			local key=host.head=="key" or host.head=="lockpick"
			if key and lock and noun then
				local _,past=V.root(w[j])
				if verb=="open" or verb=="unlock" then
					return node(head,"その"..noun.."で"..(past and "開いた" or "開く")..head.ja)
				elseif verb=="fit" then
					return node(head,"その"..noun.."が"..(past and "合った" or "合う")..head.ja)
				end
			end
		end
		-- Coordinated predicates share the external object but may have
		-- different subjects, auxiliaries and senses.
		if link and not role and depth<4 then
			for p=i+2,j-2 do
				if (w[p]=="and" or w[p]=="but") and not T.userLexicon[w[p]] then
					local a=modifier(head,i,p-1,depth+1,link,nil,host)
					local b=a and a.relative and modifier(head,p+1,j,depth+1,link,nil,host)
					if b and b.relative and (w[p]=="but" or a.join) then
						local prefix=(w[p]=="but" and a.relative.."が" or a.join).."、"..b.relative
						local group=node(head,prefix..head.ja)
						group.relative,group.noun=prefix,head.ja
						return group
					end
				end
			end
		end
		-- Object gap. Resolve the complete subject, including any inner
		-- relative, before assigning tense and voice to the outer verb.
		if not role and link~="whose" and i<j then
			for k=i+1,j-2 do
				if complements[w[k+1]] then
					local entry,past=event(w[k],head)
					local complement=entry and extra(k,j,depth,head)
					if complement then
						for p=k,i+1,-1 do
							local f=V.operator(w,p,k)
							local actor=f and f.first==k and not (f.be or f.inference or f.neg=="ended") and argument(i,p-1,depth,head)
							if actor then
								local tense=f.past or f.perfect or (not f.aux and past)
								local verb=inflect(entry,tense,f)
								if f.neg=="never" then
									verb=f.perfect and "一度も"..T.PlainPast(entry[1],entry[2]).."ことのない" or (tense and "とうとう" or "決して")..verb
								end
								return node(head,actor.ja.."が"..complement..f.lead..verb..head.ja)
							end
						end
					end
				end
			end
			local last=j
			local particle=j>i+1 and V.particle(w[j-1],w[j])
			if particle and not (particle.change or particle.result) then last=j-1 else particle=nil end
			local entry,past,base=event(w[last],head)
			if particle then entry=particle end
			if entry then
				local nobody=w[i]=="nobody" and i+1 or w[i]=="no" and w[i+1]=="one" and i+2
				if nobody then
					local f=V.operator(w,nobody,last)
					if f and f.first==last and not (f.neg or f.be or f.inference) then
						local verb=f.perfect and T.PlainPast(entry[1],entry[2]).."ことのない" or inflect(entry,past,{neg="not",modal=f.modal})
						local lead=f.perfect and f.lead=="これまでに" and "" or f.lead
						return node(head,"誰も"..lead..verb..head.ja)
					end
				end
				-- In a controlled infinitive the missing object belongs to
				-- the lower verb, while tense belongs to the controller.
				local control=last>=i+3 and w[last-1]=="to" and not T.userLexicon.to and V.lemma(w[last-2])
				if control=="forget" or control=="fail" then
					local actor=argument(i,last-3,depth,head)
					if actor then
						local _,before=V.root(w[last-2])
						if control=="fail" then
							local effect,_,_,active=V.environment(actor,base,head,particle and w[j])
							local verb=active and {active,"5"} or entry
							if effect and not active then return end
							return node(head,actor.ja..(effect and "でも" or "が")..inflect(verb,before,{modal=true,neg="not"})..head.ja)
						end
						return node(head,actor.ja.."が"..T.Stem(entry[1],entry[2])..(before and "忘れた" or "忘れる")..head.ja)
					end
				end
				for p=last,i+1,-1 do
					local f=V.operator(w,p,last)
					if f and f.first==last and not (f.be or f.inference or f.neg=="ended") then
						local actor=argument(i,p-1,depth,head)
						if not actor and host and host.reflexive and p==i+1 and w[i]=="it" and not host.plural then actor=host end
						if actor then
							local tense=past
							if f.aux then tense=f.perfect or f.past end
							local lead=f.neg=="never" and "一度も" or f.lead
							local verb=inflect(entry,tense,f)
							if (f.perfect or past) and f.neg=="never" then verb=T.PlainPast(entry[1],entry[2]).."ことのない" end
							local prefix=(actor.head=="you" and "" or actor.ja.."が")..lead..verb
							local effect=V.impact(actor,base,head,tense,f.lead,particle and w[j],f)
							if actor.reflexive and actor.head=="mirror" and base=="see" then
								effect=(f.perfect and "これまでに" or "")..(tense and "映した" or "映す")
							end
							if actor.reflexive and (not effect or f.modal or f.neg) then return end
							if effect and not f.modal then prefix=effect end
							local group=node(head,prefix..head.ja,actor.reflexive)
							group.relative,group.noun=prefix,head.ja
							if not (f.neg or f.modal or effect) then group.join=(actor.head=="you" and "" or actor.ja.."が")..lead..T.Stem(entry[1],entry[2]) end
							return group
						end
					end
				end
			end
		end

		-- Subject gap, or an overt actor when the gap is a location,
		-- instrument or beneficiary. These arguments can have relatives too.
		if link or role then
			local once=not role and link~="whose" and w[i]=="once" and not T.userLexicon.once
			if once then i=i+1 end
			for k=i,j-1 do
				local actor
				if role or link=="whose" then actor=argument(i,k-1,depth) end
				if link=="whose" and actor and T.Syntax.L.BE[w[k]] and k+2==j then
					local verb=V.particle(w[k+1],w[j])
					if verb and not (verb.change or verb.result) then
						local prefix=T.PassiveStem(verb[1],verb[2])..(T.Syntax.L.BE[w[k]].past and "た" or "ている")
						return node(head,actor.ja.."が"..prefix..head.ja)
					end
				elseif link=="whose" and actor and T.Syntax.L.BE[w[k]] and k+1==j then
					local voice=passive(actor,k,j,depth)
					if voice then
						local noun=actor.head=="seal" and not T.userLexicon.seal and actor.ja:gsub("印章$","封印") or actor.ja
						local case=head.kind=="person" and "を" or "が"
						if w[j]=="forgotten" then voice="忘れ去られた" end
						return node(head,noun..case..voice..head.ja)
					end
					local value=property(actor,w[j],T.Syntax.L.BE[w[k]].past)
					if value then return node(head,actor.ja.."が"..value:gsub("だ$","な")..head.ja) end
				elseif (role and actor or not role and k==i and link~="whose") and V.actions[V.lemma(w[k])] then
					local ref=w[j]
					local bound=host and not role and k+1==j and pronouns[ref] and not T.userLexicon[ref]
						and (ref=="them" and host.plural or ref=="it" and not host.plural and host.kind~="person"
							or (ref=="him" or ref=="her") and host.kind=="person" and not host.plural)
					local complement,patient
					if not role then complement,patient=extra(k,j,depth) end
					local target=patient or bound and host or argument(k+1,j,depth)
					if target then
						local action,past=event(w[k],target)
						local prefix=actor and actor.ja.."が" or ""
						if bound then
							if host.reflexive then return node(head,remembered(head,host,V.lemma(w[k]),action,past,once)..head.ja,true) end
							if host.explicit then
								local noun=A.ItemReading.headName(host.head)
								if noun then return node(head,"その"..noun.."を"..inflect(action,past)..head.ja) end
							end
							local state=V.lemma(w[k])=="wear" or V.lemma(w[k])=="own"
							return node(head,(once and "かつて" or "")..(past and (state and T.TeForm(action[1],action[2]).."いた" or T.PlainPast(action[1],action[2])) or action[1])..head.ja)
						end
						local case=action[3]=="に" and "に" or "を"
						local object=target.ja..case
						local verb=inflect(action,past)
						if past and V.lemma(w[k])=="wear" and target.det=="this" then verb=T.TeForm(action[1],action[2]).."いた" end
						if once then prefix="かつて"..prefix end
						if prefix~="" and target.attached then prefix,object=object..prefix,"" end
						local result=node(head,prefix..(complement or "")..object..verb..head.ja)
						result.theme=target
						return result
					end
				end
			end
		end
	end
	local function extended(i,j,depth,host)
		-- Quantify the set after applying the restriction. "Every sailor
		-- the sea took" does not quantify the subject of the relative.
		if (w[i]=="every" or w[i]=="each") and not T.userLexicon[w[i]] then
			local group=argument(i+1,j,depth,host)
			if group and group.attached and not group.plural then
				return node(group,group.kind=="person" and group.ja.."全員" or "すべての"..group.ja,group.recalled)
			end
		end
		if w[i]=="what" and not T.userLexicon.what then
			return modifier({ja="こと",head="what"},i+1,j,depth,"that",nil,host)
		end
		if i+2==j and w[i]=="how" and w[i+1]=="to" and not T.userLexicon.how then
			local base=V.lemma(w[j])
			local action=base=="sing" and {"歌う","5"} or V.actions[base]
			if action then return {head="how",ja=T.Stem(action[1],action[2]).."方",infinitive=true} end
		end
		for k=i+1,j-1 do
			local link=links[w[k]] and w[k]
			local role=link and roles[w[k-1]] and w[k-1]
			if (w[k]=="of" or w[k]=="to") and not T.userLexicon[w[k]] then
				local left=lexical(i,k-1)
				if left and not (left.site or left.amount) and (w[k]=="of" or left.head=="key") then
					local right=argument(k+1,j,depth,host)
					if right and right.attached then return node(left,right.ja.."の"..left.ja,right.recalled) end
				end
			elseif (w[k]=="by" or complements[w[k]]) and k>=i+2 then
				local patient=lexical(i,k-2)
				if patient and not (patient.site or patient.amount) then
					local voice=passive(patient,k-1,j,depth)
					if voice then return node(patient,voice..patient.ja) end
				end
			end
			-- With no relative pronoun the embedded subject must still
			-- be overt. Never infer a head from an isolated "one".
			if link or w[k]=="the" or w[k]=="no" or w[k]=="nobody" or people[w[k]] or host and (w[k]=="it" or w[k]=="they") then
				local h=role and k-2 or k-1
				local head=lexical(i,h)
				if head and not (head.site or head.amount or T.userLexicon[w[k]]) then
					local result=modifier(head,link and k+1 or k,j,depth,link,role,host)
					if result then return result end
				end
			end
		end
	end
	function read(i,j,depth,host)
		if i>j then return end
		depth=depth or 1
		if depth>4 or not w[i] or not w[j] then return end
		local id=i*64+j
		if not host and memo[id]~=nil then return memo[id] or nil end
		local item=lexical(i,j)
		if i+2<=j and w[i]=="a" and w[i+1]=="single" and not T.userLexicon.single then
			local noun=lexical(i+2,j)
			if noun and not noun.site and not noun.amount then
				item=node(noun,noun.ja)
				item.single,item.of=true,noun.of
			end
		end
		local det=w[i]=="a" or w[i]=="an" or w[i]=="the" or w[i]=="this"
		local p=det and i+1 or i
		if p+2<=j and w[p]=="once" and not T.userLexicon.once then
			local noun=lexical(p+2,j)
			local quality=noun and property(noun,w[p+1],true)
			if quality and not noun.site and not noun.amount then
				if w[p+1]=="bright" and noun.kind~="light" then quality="鮮やかだった" end
				item=node(noun,"かつては"..quality..(w[i]=="this" and "この" or "")..noun.ja)
				item.former=true
			end
		end
		if not item and i+2<=j and remaining>0 then
			remaining=remaining-1
			item=extended(i,j,depth,host)
		end
		if not host and (item or depth==1) then memo[id]=item or false end
		return item
	end
	local function substitute(i,j,prior,host)
		if w[i]=="the" and not T.userLexicon.the then i=i+1 end
		if i>=j or w[i]~="one" and w[i]~="ones" or T.userLexicon[w[i]] then return end
		local ja=prior and prior.head and A.ItemReading.headName(prior.head)
		if not ja then return end
		local head={head=prior.head,kind=prior.kind,ja=ja,plural=w[i]=="ones"}
		local entry,past=event(w[i+1],head)
		if entry and past and roles[w[i+2]] and i+3<=j then
			local target=argument(i+3,j,1)
			if target and (w[i+2]=="for" or w[i+2]=="in") then
				local prep=w[i+2]=="for" and "のために" or "で"
				return node(head,target.ja..prep..T.PassiveStem(entry[1],entry[2]).."た"..head.ja)
			end
		end
		local start=i+1
		local role=roles[w[start]] and links[w[start+1]] and w[start]
		if role then start=start+1 end
		local link=links[w[start]] and w[start]
		return modifier(head,link and start+1 or start,j,1,link,role,host)
	end
	return read,substitute
end
