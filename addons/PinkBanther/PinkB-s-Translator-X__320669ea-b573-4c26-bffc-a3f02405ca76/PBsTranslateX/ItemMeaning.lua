-- Interpret roles before assigning Japanese case or splitting a coordination.
-- All spans refer to the current item. Never mutate the memoized noun nodes.
local A=PBS_TRANSLATE_X
if not A then return end
local T,V=A.engine,A.ItemVerbs
local ordinal={first="最初の",last="最後の",second="2",third="3",fourth="4"}
local counter={letter="通",page="ページ",coin="枚",sword="本",ring="個"}
local possessive={mine="私",yours="あなた",hers="彼女",his="彼",theirs="彼ら",ours="私たち"}
local exclude={but=true,except=true,save=true,excluding=true}
local quantifier={nothing=true,anything=true,all=true,every=true,each=true,no=true,none=true,nobody=true}
local age={time=true,year=true,century=true,decade=true,age=true}
local elements={winter=true,summer=true,autumn=true,spring=true,water=true,storm=true,snow=true,sunlight=true,flame=true,weather=true,rain=true,sun=true,frost=true,wind=true,sea=true,heat=true,fire=true,war=true,battle=true}
local attitude={kind=1,gentle=1,unkind=-1,cruel=-1,harsh=-1}
local adverbs={carefully="丁寧に",neatly="きれいに",hastily="大急ぎで",roughly="乱暴に",badly="ひどく",
	skillfully="巧みに",tightly="固く",deeply="深く",finely="精巧に",delicately="繊細に",cleanly="きれいに"}
local superlative={sharpest="sharp",strongest="strong",heaviest="heavy",lightest="light",brightest="bright",
	oldest="old",darkest="dark",softest="soft",hardest="hard",coldest="cold",warmest="warm",thickest="thick"}
local loss={steal="from",take="from",rob="of",strip="of",drain="from"}
local context={sun="日なた",rain="雨の中",dark="暗闇",darkness="暗闇",shade="日陰",water="水の中"}
local qualities={color=true,colour=true,voice=true,edge=true,name=true,hue=true,warmth=true,light=true,life=true,
	hope=true,beauty=true,joy=true,strength=true,sound=true,memory=true,power=true,magic=true}
local function cause(actor)
	if actor.head=="sea" and actor.ja=="海" then return "潮" end
	if actor.head=="time" and actor.ja=="時" then return "時の流れ" end
	if actor.head=="year" and actor.plural and actor.ja=="年" then return "長い年月" end
	return actor.ja
end
-- A natural force may act on a village, book or person. Use the
-- same event in the main clause and when the patient is a relative gap.
local water={sea=true,water=true,wave=true,tide=true,ocean=true,river=true,flood=true}
local lethal={war=true,battle=true,storm=true,siege=true,plague=true}
local changes={sweep=true,carry=true,cover=true,swallow=true,devour=true,consume=true,take=true,claim=true,spare=true,wash=true}
-- Return the predicate of the affected entity, the case assigned to the
-- cause and, when appropriate, its non-literal reading.

function V.environment(actor,base,obj,part)
	if not actor or not obj or T.userLexicon[actor.head] then return end
	local destructive=actor.head=="fire" or actor.head=="flame"
	if (base=="take" or base=="claim") and obj.kind=="person" and
		(water[actor.head] or lethal[actor.head] or destructive) then
		return "命を奪われる","に",nil,"命を奪う"
	end
	if base=="take" or base=="claim" then
		if age[actor.head] and (qualities[obj.head] or obj.kind=="part") or actor.head=="storm" then
			return "奪われる","に",nil,"奪う"
		elseif water[actor.head] and obj.head~="toll" and obj.kind~="event" then
			return "さらわれる","に",nil,"さらう"
		end
	end
	if base=="spare" then
		if destructive or lethal[actor.head] or actor.head=="flood" then return "免れる","を" end
		if water[actor.head] and actor.head~="sea" then return "流されずに済む","に",nil,nil,"5" end
		if age[actor.head] or elements[actor.head] then
			return "免れる","の影響を",age[actor.head] and "年月" or cause(actor)
		end
	end
	local current=water[actor.head] or actor.head=="rain" or actor.head=="storm"
	if base=="wash" and (part=="away" or part=="off") and current then
		return "洗い流される","に",nil,"洗い流す"
	end
	if (base=="sweep" or base=="carry") and part=="away" and (current or actor.head=="wind") then
		return "さらわれる","に",nil,"さらう"
	end
	if base=="cover" and (elements[actor.head] or actor.head=="mist" or actor.head=="fog") then return "覆われる","に" end
	if base=="swallow" or base=="devour" or base=="consume" then
		if actor.kind=="fire" then return "焼き尽くされる" end
		if water[actor.head] then return "飲み込まれる" end
		if actor.head=="darkness" or actor.head=="mist" or actor.head=="fog" then return "包まれる" end
	end
end
function V.impact(actor,base,obj,done,lead,part,form)
	local effect,case,who,active,class=V.environment(actor,base,obj,part)
	class=class or "1"
	if not effect then return end
	if form and form.neg then
		if form.neg=="never" then lead="一度も"..lead
		elseif form.neg=="ended" then lead="もう"..lead end
		local ja=form.perfect and T.TeForm(effect,class).."いる" or effect
		local verb=T.PlainPredicate({ja=ja,class=form.perfect and "1" or class},{past=form.perfect and form.past or not form.perfect and done,negative=true})
		return (who or actor.ja)..(case or "に")..lead..verb
	end
	if actor.reflexive then
		if active then return "自らが"..lead..(done and T.PlainPast(active,"5") or active) end
		return
	end
	return (who or actor.ja)..(case or "に")..lead..(done and T.PlainPast(effect,class) or effect)
end
local function stem(base,patient)
	local entry=V.sense(base,patient)
	if entry then return T.PotentialStem(entry[1],entry[2]) end
end

function A.CreateItemMeaning(w,np,property,genitive,substitute)
	local M={cause=cause,manner=adverbs}
	function M.isSelector(word) return ordinal[word]~=nil end
	-- Recover the head, never the first referent's quantifier, ownership
	-- or polarity. The antecedent must come from the same argument slot.
	function M.recover(i,j,prior,host)
		if i>j or not prior or not prior.head or T.userLexicon[w[j]] then return end
		local noun=A.ItemReading.headName(prior.head)
		if not noun then return end
		local ref=substitute(i,j,prior,host)
		if ref then return ref end
		local owner=i==j and possessive[w[j]] or w[j]:find("'s$") and genitive(i,j)
		if i+1==j and w[j]=="own" and w[i]=="its" then owner="自分" end
		local ja
		if owner then ja=owner.."の"..noun
		elseif i+1==j and w[i]=="the" and w[j]=="other" and prior.singleMember then
			ja="もう一つの"..noun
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
	local function alternatives(i,j,group,host)
		local names,purpose,join={},false,nil
		for p=i,j+1 do
			if p==j+1 or w[p]=="and" or w[p]=="or" then
				if i>=p or #names==4 then return end
				if p<=j then
					if join and join~=w[p] or T.userLexicon[w[p]] then return end
					join=w[p]
				end
				local item=M.recover(i,p-1,group,host) or np(i,p-1)
				if not item and #names>0 and i==p-1 and ordinal[w[i]] and not T.userLexicon[w[i]] then
					local head=A.ItemReading.headName(group.head)
					local rank=ordinal[w[i]]
					if head then item={ja=(tonumber(rank) and rank.."つ目の" or rank)..head} end
				end
				if not item or item.site or item.amount then return end
				purpose=item.purpose
				names[#names+1]=item.ja
				i=p+1
			end
		end
		return table.concat(names,join=="or" and "か" or "と"),#names==1 and purpose
	end
	-- A postponed exception can restrict the subject instead of the
	-- closer noun ("no key fits ... except ..."). Require a complete
	-- argument before attaching it to the subject.
	function M.postposed(actor,i,j,base)
		if not actor.neg or actor.except or actor.partial or not actor.head then return end
		local verb=base=="fit" and "に合う" or base=="open" and "を開ける" or base=="unlock" and "を解錠する"
		if not verb then return end
		for p=i+1,j-1 do
			if exclude[w[p]] and not T.userLexicon[w[p]] then
				local target=np(i,p-1)
				if target and not target.site and not target.amount then
					local items=alternatives(p+(w[p+1]=="for" and 2 or 1),j,actor)
					local noun=A.ItemReading.headName(actor.head)
					if items and items~="" and noun then return target.ja..verb..noun.."は"..items.."だけだ" end
				end
			end
		end
	end
	function M.set(i,j,negative,host)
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
				local value,purpose
				if single then value="1"..(counter[group.head] or "つ")
				else value,purpose=alternatives(b,j,group,host) end
				if not value then return end
				return {head=group.head,kind=group.kind,ja=group.ja,except=value,purpose=purpose,
					only=things or op=="no" or op=="none" or op=="nobody",single=single,people=people}
			end
		end
	end
	-- A domain restricts the negative existential, not the predicate
	-- inside its object (no key in the house opens the box he kept).
	function M.absent(i,j)
		if T.userLexicon.no or j-i<5 then return end
		for at=i+2,j-3 do
			if w[at]=="in" and not T.userLexicon["in"] then
				local set=np(i+1,at-1)
				if not set or set.site or set.amount or set.plural then return end
				for k=at+2,j-1 do
					local base=V.lemma(w[k])
					local verb=base=="open" and "を開ける" or base=="fit" and "に合う" or base=="unlock" and "を解錠する"
					if verb and w[k]:find("s$") then
						local where,patient=np(at+1,k-1),np(k+1,j)
						if where and where.kind=="location" and patient and not (patient.site or patient.amount) then
							local unit=set.kind=="person" and "一人" or "一つ"
							return where.ja.."には"..patient.ja..verb..set.ja.."が"..unit.."もない",set
						end
					end
				end
			end
		end
	end
	function M.exceptObject(base,actor,obj,relative)
		local target=obj.except
		local potential=stem(base,obj)
		if base=="contain" or base=="hold" then
			local state=actor.kind=="text" and "記されている" or "入っている"
			if obj.only then return target.."しか"..state:sub(1,-4).."ない","には" end
			return target.."以外のすべての"..obj.ja.."が"..state,"には"
		end
		if not potential then return end
		if obj.purpose and not obj.only and relative then
			if base=="fit" then return "どの"..obj.ja.."にでも合うのに、"..target.."だけには合わない" end
			return "どの"..obj.ja.."でも"..potential.."るのに、"..target.."だけは"..potential.."ない"
		end
		if base=="fit" then
			if obj.only then return target.."にしか合わない" end
			return target.."以外ならどの"..obj.ja.."にでも合う"
		end
		local case=base=="touch" and "に" or ""
		if obj.only then return target..case.."しか"..potential.."ない" end
		local any=case=="に" and "にでも" or "でも"
		return target..(obj.single and "を除いてどの" or "以外ならどの")..obj.ja..any..potential.."る"
	end

	-- Bind the affected object and the quality separately. A verb like
	-- "rob" and one like "steal" assign the roles in opposite orders.
	local function lossOf(actor,f,i,j)
		local base=V.lemma(w[i])
		local prep=loss[base]
		if not prep or f.be or f.neg then return end
		for p=i+2,j-1 do
			if w[p]==prep and not T.userLexicon[prep] then
				local item,quality=np(i+1,p-1),np(p+1,j)
				if prep=="from" then item,quality=quality,item end
				if not item or not quality or not qualities[quality.head] or item.amount or item.site
					or quality.amount or quality.site then return end
				local part=quality.ja
				if quality.head=="edge" and item.kind=="weapon" and not T.userLexicon.edge then part="切れ味" end
				local agent=cause(actor)
				local _,past=V.root(w[i])
				local completed=f.perfect or past or w[i]:find("ed$")
				local patient={ja=item.ja,head=item.head,kind=item.kind,case=item.former and "も、" or "は",
					prep=prep=="from" and prep,contrast=part.."を失っていない"}
				if age[actor.head] and (prep=="of" or actor.plural) then
					return agent.."のうちに"..f.lead..part.."を"..(completed and "失った" or "失う"),patient
				end
				return agent.."に"..f.lead..part.."を"..(completed and "奪われた" or "奪われる"),patient
			end
		end
	end
	-- Keep the experiencer and theme separate from tense and polarity.
	-- A contrast may supply a new theme or a new experiencer, not both.
	local function memoryVerb(base,f)
		if base=="forget" and f.perfect and not f.neg then
			return f.past and "忘れてしまっていた" or "忘れてしまった"
		end
		if base=="forget" and f.perfect and f.neg=="never" then
			return "一度も忘れたことが"..(f.past and "なかった" or "ない")
		end
		local verb=base=="remember" and "覚えている" or f.perfect and "忘れている" or "忘れる"
		local prefix=f.neg=="never" and "決して" or ""
		return prefix..T.PlainPredicate({ja=verb,class="1"},{past=f.past,negative=f.neg~=nil})
	end
	function M.memory(actor,f,base,i,j,prior)
		if i>j or f.be or f.modal or f.inference or actor.neg or actor.partial or actor.focus or T.userLexicon[w[i]] then return end
		local every=w[i]=="every" or w[i]=="each"
		if every and f.neg then return end
		local set=every and M.set(i,j,false,actor)
		local obj,theme
		if set and not set.purpose then
			local exception=set.except=="1つ" and "一つ" or set.except
			if set.kind=="person" then
				if set.single then exception="一人" end
				theme=exception.."を除いて"..(set.single and set.ja or "").."全員を"
			else theme=exception.."を除いてすべての"..set.ja.."を" end
			obj=set
		elseif i==j and w[i]=="it" and prior and prior.memory and not prior.plural and prior.kind~="person"
			and actor.head==prior.memory.theme and not prior.ja:find("#",1,true) then
			obj=prior
			theme=prior.ja.."を"
		else
			local start=every and i+1 or i
			if start>j then return end
			if actor.kind~="person" and not actor.plural then
				local host={head=actor.head,kind=actor.kind,ja=actor.ja,reflexive=true}
				obj=np(start,j,1,host)
			end
			obj=obj or np(start,j)
			if not obj or obj.site or obj.amount then return end
			if every and obj.recalled then theme=obj.ja..(obj.kind=="person" and "全員を" or "をすべて")
			else
				local owner=obj.det=="her" and "彼女の" or obj.det=="his" and "彼の" or ""
				theme=(every and "すべての" or owner)..obj.ja.."を"
			end
		end
		if not f.neg then actor.memory={base=base,theme=obj.head,past=f.past,perfect=f.perfect} end
		local lead=f.lead=="まだ" and not f.neg and "今も" or f.lead
		local verb=memoryVerb(base,f)
		if f.neg=="ended" then return lead.."もう"..theme..verb end
		return lead..theme..verb
	end
	function M.memoryGap(prior,f)
		local event=prior.memory
		if event and not f.be and not f.inference and (f.support or f.perfect) then
			-- With no overt object the intended referent may be ambiguous.
			-- Japanese permits the same omission.
			return f.lead..memoryVerb(event.base,f)
		end
	end
	-- A Japanese passive makes the patient the topic. The next English
	-- conjunct can still have the original cause as its implicit subject.
	function M.continuation(prior,i,j)
		if not prior or T.userLexicon[w[i]] then return end
		if prior.memory and w[i]=="not" and not prior.sentence then
			local obj=np(i+1,j)
			if not obj or obj.amount or obj.site then return end
			local event=prior.memory
			local noun=(obj.det=="its" and "その" or "")..obj.ja
			return noun.."は"..memoryVerb(event.base,{neg="not",past=event.past,perfect=event.perfect}),obj
		end
		if not (prior.loss or prior.restore) then return end
		local start=i
		if w[start]=="it" and prior.loss and (prior.kind=="person" or w[start+1]=="left") then start=start+1 end
		if start>=j or T.userLexicon[w[start]] then return end
		local negative=w[start]=="not"
		local base=V.lemma(w[start])
		if not negative and (not prior.loss or base~="leave") and (not prior.restore or base~="keep") then return end
		local a,b=start+1,j
		if base=="leave" then
			if V.particle(w[start],w[a]) then a=a+1
			elseif V.particle(w[start],w[b]) then b=b-1
			else return end
		end
		local obj=np(a,b)
		if not obj or obj.site or obj.amount or T.userLexicon[obj.det] then return end
		local noun=(obj.det=="its" and "その" or "")..obj.ja
		if prior.restore then
			local effect=prior.restore
			local scope=T.PlainPredicate({ja=effect[1],class=effect[2]},{negative=true,past=prior.past})
			return noun.."は"..scope,obj
		end
		if negative then return noun.."は残った",obj end
		if w[start]~="left" then return end
		if prior.sentence and prior.kind=="person" and (obj.det=="his" or obj.det=="her") then
			return "後に残ったのは"..prior.ja.."の"..noun.."だった",obj
		end
		return noun.."は残された",obj
	end
	-- A surface subject may express the cause of a change to the object.
	-- Keep literal interpersonal kindness and a literal toll out of this path.
	function M.change(actor,f,i,j)
		if f.modal or f.inference or actor.neg or actor.partial or actor.focus or f.relative
			or T.userLexicon[w[i]] then return end
		local base=V.lemma(w[i])
		if changes[base] and not f.be then
			local start,last,part=i+1,j
			if V.particle(w[i],w[start]) then part,start=w[start],start+1
			elseif V.particle(w[i],w[last]) then part,last=w[last],last-1 end
			local _,past=V.root(w[i])
			local done=f.past or past or f.perfect or w[i]:find("ed$")
			-- In "wash X off Y", the surface is a source rather than a
			-- second patient. Keep it attached when the voice changes.
			if base=="wash" and not part and not f.neg then
				for p=start+1,last-1 do
					if w[p]=="off" and not T.userLexicon.off then
						local obj,source=np(start,p-1),np(p+1,last)
						local effect=V.environment(actor,base,obj,"off")
						if effect and source and not (obj.site or obj.amount or source.site or source.amount) then
							local noun=obj.head=="word" and not T.userLexicon.word and not T.userLexicon.words and "文字" or obj.ja
							return source.ja.."の"..noun.."が"..f.lead..(done and T.PlainPast(effect,"1") or effect),
								{head=actor.head,ja=actor.ja,case="で"}
						end
					end
				end
			end
			-- Project the complement of a depleted set onto what remains.
			-- Never infer a survivor from a negative, an ongoing event or
			-- a nondestructive action.
			if done and not f.neg then
				local set=M.set(start,last,false,actor)
				local effect=set and not set.only and V.environment(actor,base,set,part)
				if effect and not set.people then
					local topic={head=set.head,kind=set.kind,ja=set.ja}
					if base=="cover" and not set.single then
						topic.ja,topic.case=set.except.."を除いてすべて",""
						return actor.ja.."に"..f.lead..T.PlainPast(effect,"1"),topic
					end
					if set.single and base~="cover" and base~="spare" and set.kind~="person" then
						local unit=set.head=="ship" and "1隻" or set.except=="1つ" and "一つ" or set.except
						topic.ja=actor.ja.."に"..f.lead..T.Stem(effect,"1").."、"..set.ja
						return unit.."しか残っていない",topic
					end
				end
			end
			local obj=np(start,last)
			local impact=V.impact(actor,base,obj,done,f.lead,part,f)
			if impact and not (obj.amount or obj.site) then
				local patient={head=obj.head,kind=obj.kind,ja=obj.ja,force=actor.head}
				if f.neg then return impact,patient end
				if done and (base=="take" or base=="claim" or base=="sweep" or base=="carry" or base=="swallow") then
					patient.loss=true
				end
				if base=="spare" then patient.contrast="そうはいかなかった" end
				if base=="wash" then
					patient.contrast="残っている"
					if w[j+1]=="but" and w[j+2]=="not" then
						-- Focus the two contrasting objects under the same cause.
						local effect=V.environment(actor,base,obj,part)
						patient.ja=actor.ja.."に"..obj.ja
						impact=f.lead..(done and T.PlainPast(effect,"1") or effect)
					end
				end
				return impact,patient
			end
		end
		if not (age[actor.head] or elements[actor.head]) then return end
		if not (f.be or f.neg) and (base=="erase" or base=="destroy" or base=="steal") then
			local set=M.set(i+1,j,false,actor)
			if set and not set.only then
				local action=V.sense(base,set)
				local _,past=V.root(w[i])
				local verb=T.PlainPredicate({ja=action[1],class=action[2]},{past=past or f.perfect or w[i]:find("ed$")})
				local patient={ja=cause(actor),case="が",head=actor.head,kind=actor.kind}
				return f.lead..set.except..(set.single and "を除いて"..set.ja or "以外").."をすべて"..verb,patient
			end
		end
		local result,item=lossOf(actor,f,i,j)
		if result then return result,item end
		if actor.head=="wind" and base=="whisper" and w[i+1]=="through" and not (f.aux or f.neg) then
			local path=np(i+2,j)
			if path and not path.site and not path.amount then
				local _,past=V.root(w[i])
				return f.lead.."ささやくように"..(past and "吹き抜けた" or "吹き抜ける"),
					{ja=path.ja.."の間を"..actor.ja,head=actor.head,case="が"}
			end
		end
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
	-- The subject of a raising verb belongs to the lower event. Use its
	-- semantic role for the viewpoint, but leave negation on its own verb.
	local gaze={eye=true,gaze=true,face=true,reflection=true}
	function M.appearance(actor,f,i,j)
		if f.be or f.inference or f.perfect or f.modal or f.neg or actor.neg then return end
		local root,past=V.root(w[i])
		local raised=root=="seem" or root=="appear"
		if raised then
			if w[i+1]~="to" or T.userLexicon.to then return end
			i=i+2
		end
		local form=V.operator(w,i,j)
		if not form or form.inference or form.modal or form.perfect or form.neg or form.last~=j then return end
		local k=form.first
		if w[k]=="be" and not T.userLexicon.be and w[k+1] and w[k+1]:find("ing$") then k=k+1 end
		if k>=j then return end
		local action=V.lemma(w[k])
		if action~="follow" and action~="watch" and action~="see" then return end
		local viewer=w[k+1]=="you" and k+1==j and not T.userLexicon.you
		local obj=not viewer and np(k+1,j)
		if not viewer and (not obj or obj.amount or obj.site) then return end
		local visual=actor.kind=="image" or gaze[actor.head] or actor.head=="mirror"
		if not (visual or raised) then return end
		local target=viewer and (visual and "こちら" or "あなた") or obj.ja
		local verb=action=="watch" and "見つめている" or action=="see" and "見ている" or viewer and visual and "追ってくる" or "追っている"
		local lead=f.lead=="まだ" and "今も" or f.lead
		if not raised and past then verb=T.PlainPast(verb,verb=="追ってくる" and "k" or "1") end
		local modal=raised and (past and "ようだった" or "ようだ") or ""
		return lead..target.."を"..form.lead..verb..modal
	end
	-- The same motion changes interpretation with the roles at its ends.
	-- A vessel carries passengers, a traveler carries gear, and a shadow
	-- falling across a surface describes a state, not a downward journey.
	function M.motion(actor,f,base,i,j,prior)
		if i+2>j or f.be or f.relative or actor.neg or actor.partial or actor.focus
			or T.userLexicon[w[i+1]] or T.userLexicon[actor.head] then return end
		local prep=w[i+1]
		if base=="return" and prep=="without" then
			local missing=np(i+2,j)
			if not missing or missing.site or missing.amount then return end
			local person=missing.kind=="person" or missing.head=="crew"
			if actor.head=="ship" or actor.head=="boat" then
				return missing.ja..(person and "を乗せずに" or "を積まずに"),V.intransitive[base]
			elseif actor.kind=="person" then
				if person then return missing.ja.."を連れずに",V.intransitive[base] end
				if missing.kind=="weapon" or missing.kind=="object" or missing.kind=="text" then
					return missing.ja.."を持たずに",V.intransitive[base]
				end
			end
		elseif base=="fall" and (prep=="across" or prep=="on" or prep=="upon" or prep=="over")
			and (actor.kind=="light" or actor.head=="shadow") then
			local surface=np(i+2,j)
			if not surface or surface.site or surface.amount then return end
			if actor.det=="its" and prior and not T.userLexicon.its then actor.ja="その"..actor.ja end
			if f.lead=="まだ" and not f.neg then f.lead="今も" end
			local state=not (f.past or f.perfect or f.modal or f.inference)
			if actor.kind=="light" then return surface.ja.."を",state and {"照らしている","1"} or {"照らす","5"} end
			return surface.ja.."に",state and {"落ちている","1"} or {"落ちる","1"}
		end
	end
	-- Some nominal complements denote a state or a process.
	function M.concept(actor,f,i,j)
		if f.be or f.inference or f.modal or f.relative or actor.neg or actor.partial or actor.focus then return end
		local v=w[i]
		if f.perfect and (v=="stood" or v=="withstood" or v=="passed") and i<j then
			local task=np(i+1,j)
			if task and task.head=="test" and task.of=="time" and not (T.userLexicon.test or T.userLexicon.time) then
				return f.lead.."長い年月に"..T.PlainPredicate({ja="耐えてくる",class="k"},{past=true,negative=f.neg~=nil})
			end
		end
		if i+2<=j and not f.neg and not f.perfect and V.lemma(v)=="refuse" and w[i+1]=="to" and not T.userLexicon.to then
			-- Volition with an inanimate subject expresses resistance to
			-- a change. Do not infer an intention for a literal speaker.
			local action=V.intransitive[V.lemma(w[i+2])]
			if action and actor.kind~="person" and actor.kind~="animal" then
				local place=""
				if j>i+2 then
					if w[i+3]~="even" or w[i+4]~="in" then return end
					local site=np(i+5,j)
					if not site or site.amount or site.site or not context[site.head] or T.userLexicon[site.head] then return end
					place=context[site.head].."でも、"
				end
				local _,past=V.root(v)
				return f.lead.."どうしても"..T.NaiStem(action[1],action[2])..(past and "なかった" or "ない"),place
			end
		end
		-- With a figurative experiencer, conjuncts can have different
		-- senses. Coordinate the experiences under one negative.
		if actor.kind=="weapon" and not f.neg and f.perfect and V.lemma(v)=="taste" and w[i+1]=="neither" then
			for p=i+3,j-1 do
				if w[p]=="nor" and not (T.userLexicon.neither or T.userLexicon.nor) then
					local function experience(a,b)
						local obj=np(a,b)
						if not obj or obj.site or obj.amount then return end
						if obj.head=="blood" then return obj.ja.."の味" end
						if obj.kind=="event" or obj.head=="victory" then return obj.ja end
					end
					local one,two=experience(i+2,p-1),experience(p+1,j)
					if one and two then return f.lead..one.."も"..two.."も知ら"..(f.past and "なかった" or "ない") end
				end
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
	-- Even + a maximum degree concedes a property of the subject.
	-- Keep the modal's negative scope on the verb, not the property.
	function M.concession(i,j)
		if w[i]~="even" or T.userLexicon.even then return end
		local a=w[i+1]=="the" and i+2 or i+1
		local adj=superlative[w[a]]
		if not adj then
			for p=a+1,j-2 do
				if w[p]=="could" or w[p]=="can" or w[p]=="cannot" then
					local f=V.operator(w,p,j)
					local actor=f and f.modal and not f.be and f.neg=="not" and np(i+1,p-1)
					local obj=actor and not actor.site and not actor.amount and np(f.first+1,j)
					local entry=obj and not obj.site and not obj.amount and V.sense(V.lemma(w[f.first]),obj)
					if entry then
						local case=entry[3]=="に" and "に" or "を"
						return actor.ja.."でさえ、"..f.lead..obj.ja..case..entry[1].."ことはでき"..(f.past and "なかった" or "ない"),actor
					end
				end
			end
			return
		end
		if T.userLexicon[w[a]] then return end
		for p=a+2,j-2 do
			if w[p]=="cannot" or w[p]=="can" and w[p+1]=="not" then
				local v=w[p]=="can" and p+2 or p+1
				local actor,obj=np(a+1,p-1),np(v+1,j)
				local quality=actor and property(actor,adj)
				local base=V.lemma(w[v])
				local potential=obj and stem(base,obj)
				if not quality or not potential or actor.site or obj.site or actor.amount or obj.amount then return end
				if base=="hold" and (obj.head=="shadow" or obj.head=="wind" or obj.head=="light") then potential="捕らえられ" end
				return "どれほど"..quality:gsub("だ$","な")..actor.ja.."でも"..obj.ja.."は"..potential.."ない",actor
			end
		end
	end
	local function activitySense(base,actor)
		if base=="rise" and actor.head=="sun" then return {"昇る","5"} end
		if base=="blow" and actor.head=="wind" then return {"吹く","5"} end
		if base=="close" and actor.head=="book" then return {"閉じる","1"} end
		if base=="work" and actor.head=="key" then return {"使える","1"} end
		if base=="fade" and actor.kind=="text" then return {"薄れる","1"} end
		return V.intransitive[base]
	end
	local watch={watching="見ている",looking="見ている",listening="聞いている",sleeping="眠っている"}
	local function attributive(value)
		if value=="満月だ" then return "満月の" end
		if value:find("空だ$") then return (value:gsub("空だ$","空の")) end
		return (value:gsub("だ$","な"))
	end
	local function stateClause(subject,value,same)
		if subject.ja=="月" and value=="いっぱいだ" then return "満月だ" end
		return (same and "" or subject.ja.."が")..value
	end
	function M.condition(i,j,antecedent,negative,mode)
		local time=mode~=nil and mode~="unless"
		if time then
			local nobody=w[i]=="nobody" and i+1 or w[i]=="no" and w[i+1]=="one" and i+2
			local activity=watch[w[j]]
			if activity and not T.userLexicon[w[j]] and w[j-1]=="is" and not T.userLexicon.is then
				if nobody==j-1 and not T.userLexicon[w[i]] then return "誰も"..T.NaiStem(activity,"1").."ない" end
				local subject=np(i,j-2)
				if subject and not subject.site and not subject.amount then return subject.ja.."が"..activity end
			end
			local base=V.lemma(w[j])
			if (base=="rise" or base=="blow" or V.intransitive[base]) and not T.Syntax.L.BE[w[j-1]] then
				local who=np(i,j-1)
				local act=who and not (who.amount or who.site) and activitySense(base,who)
				if act then
					local name=base=="rise" and who.ja=="太陽" and "日" or who.ja
					local _,past=V.root(w[j])
					return name.."が"..((past or w[j]:find("ed$")) and T.PlainPast(act[1],act[2]) or act[1]),true
				end
			end
		end
		-- Bind a count to the passive patient. Retain simultaneity when
		-- rendering the condition as a Japanese active predicate.
		if (negative or time) and w[i]=="both" and not T.userLexicon.both then
			local together=w[j]=="together" or w[j]=="simultaneously" or w[j-1]=="at" and w[j]=="once"
			local endVerb=together and (w[j]=="once" and j-2 or j-1) or j
			local p=endVerb-1
			if p>=i+2 and w[p]=="are" and not T.userLexicon.are then
				local obj=np(i+1,p-1)
				local action=V.lemma(w[endVerb])
				local entry=action=="turn" and {"回す","5"} or obj and V.sense(action,obj)
				if obj and obj.plural and entry and not (obj.site or obj.amount) and
					(V.participle(w[endVerb]) or w[endVerb]:find("ed$")) then
					local units=obj.head=="key" and "本" or counter[obj.head] or "つ"
					return "2"..units.."の"..obj.ja.."を"..(together and "同時に" or "両方とも")..
						(time and T.PlainPast(entry[1],entry[2]) or T.NaiStem(entry[1],entry[2]).."ないと")
				end
			end
		end
		-- A shared copula can distribute one property over two subjects.
		if (w[i]=="both" or w[i]=="either") and i+4<j and T.Syntax.L.BE[w[j-1]]
			and not (T.userLexicon[w[i]] or T.Syntax.L.BE[w[j-1]].past) then
			local joint=w[i]=="both"
			for k=i+2,j-3 do
				if w[k]==(joint and "and" or "or") then
					local a,b=np(i+1,k-1),np(k+1,j-2)
					local quality=a and property(a,w[j])
					if quality and b and not a.amount and not b.amount and quality==property(b,w[j]) then
						local subject=a.ja..(joint and "と" or "か")..b.ja..(joint and "の両方" or "のどちらか")
						if time then return subject.."が"..attributive(quality) end
						return subject.."が"..quality:gsub("だ$","な")..(negative and "場合にしか" or "場合を除き、")
					end
				end
			end
		end
		-- Scope "unless" over the complete coordination. Japanese must
		-- not leave the first conjunct outside the condition.
		local parts,join,start,short={},nil,i,false
		for p=i,j+1 do
			if w[p]=="and" or w[p]=="or" or p==j+1 then
				if not join and p==j+1 then break end
				local be=p-2
				local neg=w[be]=="not"
				if neg then be=be-1 end
				if be<=start or not T.Syntax.L.BE[w[be]] or T.Syntax.L.BE[w[be]].past then return end
				local who=np(start,be-1)
				local value=who and property(who,w[p-1],false,neg)
				if not value or who.site or who.amount then return end
				if p<=j and (join and join~=w[p] or T.userLexicon[w[p]]) then return end
				join=join or w[p]
				value=stateClause(who,value)
				short=short or #value<=9
				if p<=j and join=="and" then
					if value:find("い$") then value=value:sub(1,-4).."く"
					elseif value:find("だ$") then value=value:sub(1,-4).."で"
					elseif value:find("いる$") then value=value:sub(1,-7).."いて"
					else return end
				else value=attributive(value) end
				parts[#parts+1]=value
				start=p+1
			end
		end
		if join then
			local body=table.concat(parts,join=="or" and "か、" or time and short and "" or "、")
			if time then return body end
			return body..(negative and "場合にしか" or "場合を除き、")
		end
		local be=j-1
		if w[be]=="not" then be=be-1 end
		if be<=i or not T.Syntax.L.BE[w[be]] or T.Syntax.L.BE[w[be]].past then return end
		local same=antecedent and i+1==be and (w[i]=="it" or w[i]=="they")
		local both=w[i]=="both" and not T.userLexicon.both
		local subject=same and antecedent or np(both and i+1 or i,be-1)
		if not subject or subject.amount or subject.site then return end
		local value=property(subject,w[j],false,(be==j-1)~=time)
		if value then
			local prefix=same and "" or subject.ja.."が"
			if both then
				if not subject.plural then return end
				prefix="2"..(counter[subject.head] or "つ").."の"..subject.ja.."が両方とも"
			end
			if w[j]=="locked" and not same and not both then prefix=subject.ja.."に" end
			if time then
				if not both and w[j]~="locked" then return attributive(stateClause(subject,value,same)) end
				return prefix..attributive(value)
			end
			if mode=="unless" and subject.kind=="location" and value=="空ではない" then return prefix.."空にならないと" end
			local ending=value:gsub("ではない$","でない").."と"
			if not negative and value:find("ない$") then ending=value:sub(1,-7).."なければ" end
			return prefix..ending
		end
	end
	-- A focus particle belongs to an adjunct, not to the closest noun.
	-- Build the same predicate for an overt subject and a relative gap.
	local markers={when="とき",["while"]="間",["if"]="場合に",unless=true}
	local function activity(actor,i,j,relative)
		if i>j or not actor or actor.amount or actor.site then return end
		local f=V.operator(w,i,j)
		if not f or f.be or f.perfect or f.inference or f.modal or f.last~=j then return end
		local k=f.first
		local base=V.lemma(w[k])
		local refusal=base=="refuse" and k+2==j and w[k+1]=="to" and not T.userLexicon.to
		if refusal then
			if f.neg or actor.kind=="person" or actor.kind=="animal" then return end
			base=V.lemma(w[j])
		elseif k~=j then return end
		local verb=activitySense(base,actor)
		if not verb then return end
		local _,past=V.root(w[k])
		local opts={past=f.past or not f.aux and (past or w[k]:find("ed$")~=nil),negative=refusal or f.neg~=nil}
		local lead=f.lead..(f.neg=="never" and "決して" or f.neg=="ended" and "もう" or "")
		if refusal then
			if relative then verb={T.Volitional(verb[1],verb[2]).."とする","s"} else lead=lead.."どうしても" end
		end
		return lead..T.PlainPredicate({ja=verb[1],class=verb[2]},opts),opts.negative,base
	end
	function M.qualify(i,j,head,commas)
		local focus=w[i]=="only" and not T.userLexicon.only
		local front=focus and i+1 or i
		local first,last=i,j
		local marker,a,b,subjectFocus
		if not head and markers[w[front]] then
			marker,a=w[front],front+1
			for p=a+1,j-2 do
				if commas[p] or focus and (w[p+1]=="does" or w[p+1]=="do") and not T.userLexicon[w[p+1]] then
					b,first=p,p+(commas[p] and 1 or 2)
					break
				end
			end
			if not b then return end
		else
			if focus and not head then subjectFocus=true; first=i+1 end
			for p=j-1,i+1,-1 do
				local word=w[p]
				if markers[word] or (word=="at" or word=="in") and w[p-1]=="only" then
					marker,a,b=word,p+1,j
					focus=w[p-1]=="only" and not T.userLexicon.only
					last=p-(focus and 2 or 1)
					break
				end
			end
		end
		if not marker then
			if head and V.lemma(w[i])=="refuse" then return activity(head,i,j,true) end
			return
		end
		if T.userLexicon[marker] or marker=="unless" and focus then return end
		local actor,verb,negative,base
		for p=head and first or math.max(first+1,last-3),last do
			actor=head or np(first,p-1)
			local restricted=w[p]=="only" and not T.userLexicon.only
			verb,negative,base=activity(actor,restricted and p+1 or p,last,head)
			if verb then
				if restricted then focus=true end
				break
			end
			if head then return end
		end
		if not verb then return end
		local topic=head and "" or actor.ja..(subjectFocus and "だけが" or "は")
		if base=="rise" and actor.ja=="太陽" and not head and not subjectFocus then topic="日が" end
		if marker=="at" or marker=="in" then
			local site=np(a,b)
			if not site or site.site or site.amount then return end
			if marker=="at" then return topic..site.ja.."だけ"..verb,actor end
			local where=not T.userLexicon[site.head] and context[site.head] or site.ja
			if not negative and verb=="使える" then return topic..where.."でしか使えない",actor end
			return topic..where.."でだけ"..verb,actor
		end
		if marker=="unless" and not negative then return end
		local state,event=M.condition(a,b,actor,negative,marker)
		if not state then return end
		if marker=="unless" then return state..topic..verb,actor end
		if base=="fade" and actor.head=="word" and not T.userLexicon.words then topic=topic:gsub("言葉は$","文字は") end
		local suffix=event and marker=="when" and not focus and "と" or markers[marker]
		local condition=state..suffix..(focus and "だけ" or "")
		if head then return condition..verb end
		if event and not focus then return condition..topic..verb,actor end
		return condition..(focus and "" or "、")..topic..verb,actor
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
