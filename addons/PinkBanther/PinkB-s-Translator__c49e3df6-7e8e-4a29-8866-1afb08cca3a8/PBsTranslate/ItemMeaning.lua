-- Interpret roles before assigning Japanese case or splitting a coordination.
-- All spans refer to the current item. Never mutate the memoized noun nodes.
local A=PBS_TRANSLATE
if not A then return end
local T,V=A.engine,A.ItemVerbs
local ordinal={first="最初の",last="最後の",second="2",third="3",fourth="4"}
local counter={letter="通",page="ページ",coin="枚",sword="本",ring="個"}
local possessive={mine="私",yours="あなた",hers="彼女",his="彼",theirs="彼ら",ours="私たち"}
local exclude={but=true,except=true,save=true,excluding=true}
local quantifier={nothing=true,anything=true,all=true,every=true,each=true,no=true,none=true,nobody=true}
local age={time=true,year=true,century=true,decade=true,age=true}
local elements={weather=true,rain=true,sun=true,frost=true,wind=true,sea=true,heat=true,fire=true,war=true,battle=true}
local attitude={kind=1,gentle=1,unkind=-1,cruel=-1,harsh=-1}
local adverbs={carefully="丁寧に",neatly="きれいに",hastily="大急ぎで",roughly="乱暴に",badly="ひどく",
	skillfully="巧みに",tightly="固く",deeply="深く",finely="精巧に",delicately="繊細に",cleanly="きれいに"}
local function cause(actor)
	if actor.head=="sea" and actor.ja=="海" then return "潮" end
	if actor.head=="time" and actor.ja=="時" then return "時の流れ" end
	if actor.head=="year" and actor.plural and actor.ja=="年" then return "長い年月" end
	return actor.ja
end
local function stem(base,patient)
	local entry=V.sense(base,patient)
	if entry then return T.PotentialStem(entry[1],entry[2]) end
end

function A.CreateItemMeaning(w,np,property,genitive)
	local M={cause=cause,manner=adverbs}
	function M.isSelector(word) return ordinal[word]~=nil end
	-- Recover the head, never the first referent's quantifier, ownership
	-- or polarity. The antecedent must come from the same argument slot.
	function M.recover(i,j,prior)
		if i>j or not prior or not prior.head or T.userLexicon[w[j]] then return end
		local noun=A.ItemReading.headName(prior.head)
		if not noun then return end
		local owner=i==j and possessive[w[j]] or w[j]:find("'s$") and genitive(i,j)
		if i+1==j and w[j]=="own" and w[i]=="its" then owner="自分" end
		local ja
		if owner then ja=owner.."の"..noun
		elseif i+1==j and w[i]=="the" and ordinal[w[j]] then
			local n=ordinal[w[j]]
			if not tonumber(n) then ja=n..noun
			elseif counter[prior.head] then ja=n..counter[prior.head].."目"
			else ja=n.."つ目の"..noun end
		end
		if ja then return {head=prior.head,kind=prior.kind,ja=ja} end
	end

	-- A quantifier licenses a local exception. Parse both noun spans in
	-- full so a finite "but the lock is ..." stays a contrast.
	local function alternatives(i,j,group)
		local names={}
		for p=i,j+1 do
			if p==j+1 or w[p]=="and" or w[p]=="or" then
				if i>=p or #names==4 then return end
				local item=M.recover(i,p-1,group) or np(i,p-1)
				if not item or item.site or item.amount then return end
				names[#names+1]=item.ja
				i=p+1
			end
		end
		return table.concat(names,"と")
	end
	function M.set(i,j,negative)
		local op=w[i]
		if i+2>j or not quantifier[op] or T.userLexicon[op] then return end
		local a=i+1
		if w[a]=="of" then a=a+1 end
		for k=a,j-1 do
			if exclude[w[k]] and not T.userLexicon[w[k]] then
				local b=k+1
				if w[k]=="except" and w[b]=="for" or op~="no" and w[k]=="but" and w[b]=="not" then b=b+1 end
				if b>j then return end
				local people=op=="nobody" and a==k or op=="no" and w[a]=="one" and a+1==k
				local things=a==k and (op=="nothing" or negative and op=="anything")
				local group=people and {kind="person",ja="人"} or things and {ja="物"} or np(a,k-1)
				if not group or group.amount or group.site then return end
				local single=b==j and w[b]=="one"
				local value=single and "1つ" or alternatives(b,j,group)
				if not value then return end
				return {head=group.head,kind=group.kind,ja=group.ja,except=value,
					only=things or op=="no" or op=="none" or op=="nobody",single=single,people=people}
			end
		end
	end
	function M.exceptObject(base,actor,obj)
		local target=obj.except
		local potential=stem(base,obj)
		if base=="contain" or base=="hold" then
			local state=actor.kind=="text" and "記されている" or "入っている"
			if obj.only then return target.."しか"..state:sub(1,-4).."ない","には" end
			return target.."以外のすべての"..obj.ja.."が"..state,"には"
		end
		if not potential then return end
		if base=="fit" then
			if obj.only then return target.."にしか合わない" end
			return target.."以外ならどの"..obj.ja.."にでも合う"
		end
		local case=base=="touch" and "に" or ""
		if obj.only then return target..case.."しか"..potential.."ない" end
		local any=case=="に" and "にでも" or "でも"
		return target..(obj.single and "を除いてどの" or "以外ならどの")..obj.ja..any..potential.."る"
	end

	-- A surface subject may express the cause of a change to the object.
	-- Keep literal interpersonal kindness and a literal toll out of this path.
	function M.change(actor,f,i,j)
		if f.modal or f.inference or actor.neg or actor.partial or actor.focus or f.relative
			or not (age[actor.head] or elements[actor.head]) or T.userLexicon[w[i]] then return end
		local sign=attitude[w[i]]
		-- Abstract causes leave traces rather than abandoning property.
		if (w[i]=="left" or w[i]=="leaves" or w[i]=="leave") and not f.be and not f.neg then
			local p=i+1
			if w[p]=="its" or w[p]=="their" or w[p]=="a" then p=p+1 end
			if (w[p]=="mark" or w[p]=="marks" or w[p]=="scars") and w[p+1]=="on" and not T.userLexicon[w[p]] then
				local target=np(p+2,j)
				if target and not target.amount and not target.site then
					local source=age[actor.head] and "年月" or cause(actor)
					local trace=w[p]=="scars" and "傷痕" or "跡"
					return source.."の"..trace.."が"..f.lead..(f.past and "残っていた" or "残っている"),
						{head=target.head,kind=target.kind,ja=target.ja,case="には",prep="on",contrast="跡が残っていない"}
				end
			end
		end
		if w[i]=="spared" and f.perfect and not f.be and not f.neg and f.lead=="" then
			local obj=np(i+1,j)
			if obj and not obj.amount and not obj.site then
				local node={head=obj.head,kind=obj.kind,ja=obj.ja,contrast="そうはいかなかった"}
				return cause(actor).."の影響を免れた",node
			end
		end
		local start
		if f.be and sign and (w[i+1]=="to" or w[i+1]=="on") and not T.userLexicon[w[i+1]] then
			start=i+2
		elseif not f.be and (w[i]=="taken" or w[i]=="took" or w[i]=="takes" or w[i]=="take") then
			local p=i+1
			if w[p]=="its" or w[p]=="their" or w[p]=="a" then p=p+1 end
			if w[p]=="toll" and w[p+1]=="on" and not T.userLexicon.toll then start,sign=p+2,-1 end
		end
		if not start or start>j then return end
		for p=i,start-1 do if T.userLexicon[w[p]] then return end end
		local patient=np(start,j)
		if not patient or patient.amount or patient.site then return end
		if f.neg and f.neg~="not" then return end
		local harm=f.neg and sign==1 or not f.neg and sign==-1
		local alive=patient.kind=="person" or patient.kind=="animal"
		local state
		if age[actor.head] then
			if alive then state=harm and "すっかり年を取っている" or "今も若々しい"
			else state=harm and "年月を経てすっかり傷んでいる" or "今もよく保存されている" end
		else
			local effect=alive and "弱っている" or "傷んでいる"
			state=cause(actor).."で"..(harm and effect or effect:sub(1,-4).."ない")
		end
		if f.past or w[i]=="took" then state=state:gsub("いる$","いた"):gsub("ない$","なかった"):gsub("若々しい$","若々しかった") end
		local node={ja=patient.ja,head=patient.head,kind=patient.kind,prep=w[start-1]}
		if not alive and not f.past then node.contrast=harm and "傷んでいない" or "傷んでいる" end
		return f.lead..state,node
	end
	-- Some nominal complements denote a state or a process. Require
	-- compatible heads as well as a supporting verb to choose that reading.
	function M.concept(actor,f,i,j)
		if f.be or f.inference or f.modal or f.relative or actor.neg or actor.partial or actor.focus then return end
		local v=w[i]
		if f.perfect and (v=="stood" or v=="withstood" or v=="passed") and i<j then
			local task=np(i+1,j)
			if task and task.head=="test" and task.of=="time" and not (T.userLexicon.test or T.userLexicon.time) then
				return f.lead.."長い年月に"..T.PlainPredicate({ja="耐えてくる",class="k"},{past=true,negative=f.neg~=nil})
			end
		end
		if actor.kind~="weapon" and actor.kind~="animal" and actor.kind~="person" then return end
		local start=f.perfect and i or (v=="thirsts" or v=="hungers") and i
		if start and not f.neg then
			if w[start]=="a" or w[start]=="an" then start=start+1 end
			local need=w[start]
			if (need=="thirst" or need=="hunger" or need=="thirsts" or need=="hungers")
				and w[start+1]=="for" and not T.userLexicon[need] then
				local goal=np(start+2,j)
				if goal and not goal.site and not goal.amount then
					actor.theme=goal
					return f.lead..goal.ja.."に飢えて"..((f.past and "いた") or "いる")
				end
			end
		end
	end
	function M.condition(i,j,antecedent,negative)
		local be=j-1
		if w[be]=="not" then be=be-1 end
		if be<=i or not T.Syntax.L.BE[w[be]] or T.Syntax.L.BE[w[be]].past then return end
		local same=antecedent and i+1==be and (w[i]=="it" or w[i]=="they")
		local subject=same and antecedent or np(i,be-1)
		if not subject or subject.amount or subject.site then return end
		local value=property(subject,w[j],false,be==j-1)
		if value then
			local ending=value:gsub("ではない$","でない").."と"
			if not negative and value:find("ない$") then ending=value:sub(1,-7).."なければ" end
			return (same and "" or subject.ja.."が")..ending
		end
	end
	function M.degree(actor,f,i,j)
		if i+3>j or w[i+1]~="enough" or w[i+2]~="to" or f.neg and f.neg~="not" or f.modal or f.perfect
			or T.userLexicon.enough or T.userLexicon.to then return end
		local quality=property(actor,w[i],f.past)
		local base=V.root(w[i+3])
		local obj=i+3<j and np(i+4,j)
		if not quality or i+3<j and (not obj or obj.site or obj.amount) then return end
		local potential=stem(base,obj or actor)
		if not potential then return end
		local target=obj and obj.ja.."を" or base=="cut" and "物を" or ""
		if f.neg then
			if not quality:find("い$") or f.past then return end
			quality=quality:sub(1,-4).."くはない"
		end
		return f.lead..target..potential.."るほど"..quality
	end
	-- A restrictive focus and a negated set with an exception describe
	-- the same participants but require different Japanese polarity.
	function M.restrict(i,j,patient)
		if i+2>j or w[j-1]~="can" or T.userLexicon.can or T.userLexicon[w[j]] then return end
		local potential=stem(V.root(w[j]),patient)
		if not potential then return end
		if w[i]=="only" and not T.userLexicon.only then
			local who=np(i+1,j-2)
			if who and not who.amount and not who.site then return who.ja.."だけが"..potential.."る" end
		else
			local who=M.set(i,j-2)
			if who and who.only and who.people then return who.except.."しか"..potential.."ない" end
		end
	end
	-- Gapping leaves two remnants per clause (agent and patient).
	-- Re-resolve the verb sense for each object instead of copying Japanese.
	function M.pair(i,k,j,link)
		local a=link and k+1 or k
		if a>=j or k-i<3 or link and link~="and" and link~="but" and link~="yet" then return end
		for v=i+1,k-2 do
			local base,past=V.root(w[v])
			if base and V.actions[base] and not T.userLexicon[w[v]] then
				local left,object=np(i,v-1),np(v+1,k-1)
				if left and object and not (left.site or object.site or left.amount or object.amount) then
					for p=a+1,j do
						local other=M.recover(a,p-1,left) or np(a,p-1)
						local target=other and (M.recover(p,j,object) or np(p,j))
						if target and not (other.amount or other.site or target.amount or target.site) then
							local x,y=V.sense(base,object),V.sense(base,target)
							local function topic(subject,obj,verb)
								return subject.ja.."は"..obj.ja..(verb[3]=="に" and "に" or "を")
							end
							local contrast=link=="but" or link=="yet"
							local join=contrast and (past and T.PlainPast(x[1],x[2]) or x[1]).."が" or T.Stem(x[1],x[2])
							return topic(left,object,x)..join.."、"..topic(other,target,y)..(past and T.PlainPast(y[1],y[2]) or y[1]),other
						end
					end
				end
			end
		end
	end
	return M
end
