-- Sealed equipment contracts. Templates in a seal are not item IDs.
-- Each row follows station pattern order: template, CP150 cost, research
-- line, then weapon type or (equip slot, armor weight).
local W,bag=WritLedger,BAG_BACKPACK
local heavy,light,medium=ARMORTYPE_HEAVY,ARMORTYPE_LIGHT,ARMORTYPE_MEDIUM
local chest,feet,hands,head=EQUIP_TYPE_CHEST,EQUIP_TYPE_FEET,EQUIP_TYPE_HAND,EQUIP_TYPE_HEAD
local legs,shoulders,waist=EQUIP_TYPE_LEGS,EQUIP_TYPE_SHOULDERS,EQUIP_TYPE_WAIST
local templates,weapons,armor={},{},{}
local function register(craft,rows)
    for i,row in ipairs(rows) do
        local template,n,line,kind,weight=row[1],row[2],row[3],row[4],row[5]
        local material=craft=="blacksmithing" and 64489 or craft=="woodworking" and 64502
            or craft=="jewelry" and 135146 or weight==light and 64504 or 64506
        templates[template]={craft=craft,n=n,line=line,pattern=i+#rows,material=material}
        if not weight then weapons[kind]=template
        else
            armor[weight]=armor[weight] or {}
            armor[weight][kind]=template
        end
    end
end
register("blacksmithing",{
    {53,11,1,WEAPONTYPE_AXE},{56,11,2,WEAPONTYPE_HAMMER},{59,11,3,WEAPONTYPE_SWORD},
    {68,14,4,WEAPONTYPE_TWO_HANDED_AXE},{69,14,5,WEAPONTYPE_TWO_HANDED_HAMMER},
    {67,14,6,WEAPONTYPE_TWO_HANDED_SWORD},{62,10,7,WEAPONTYPE_DAGGER},
    {46,15,8,chest,heavy},{50,13,9,feet,heavy},{52,13,10,hands,heavy},
    {44,13,11,head,heavy},{49,14,12,legs,heavy},{47,13,13,shoulders,heavy},{48,13,14,waist,heavy}
})
register("clothier",{
    {28,15,1,chest,light},{75,15,1,chest,light},{32,13,2,feet,light},{34,13,3,hands,light},
    {26,13,4,head,light},{31,14,5,legs,light},{29,13,6,shoulders,light},{30,13,7,waist,light},
    {37,15,8,chest,medium},{41,13,9,feet,medium},{43,13,10,hands,medium},
    {35,13,11,head,medium},{40,14,12,legs,medium},{38,13,13,shoulders,medium},{39,13,14,waist,medium}
})
register("woodworking",{
    {70,12,1,WEAPONTYPE_BOW},{65,14,6,WEAPONTYPE_SHIELD},{72,12,2,WEAPONTYPE_FIRE_STAFF},
    {73,12,3,WEAPONTYPE_FROST_STAFF},{74,12,4,WEAPONTYPE_LIGHTNING_STAFF},{71,12,5,WEAPONTYPE_HEALING_STAFF}
})
register("jewelry",{{24,10,2,EQUIP_TYPE_RING,ARMORTYPE_NONE},{18,15,1,EQUIP_TYPE_NECK,ARMORTYPE_NONE}})

local function itemId(link)
    return link and link~="" and GetItemLinkItemId(link) or 0
end
local function key(template,set,trait,style,quality)
    return table.concat({"gear",template,set,trait,style,quality},"/")
end
local function research(station,line,trait)
    local name,_,count=GetSmithingResearchLineInfo(station,line)
    for i=1,count or 0 do
        local t,_,known=GetSmithingResearchLineTraitInfo(station,line,i)
        if t==trait then return name,known end
    end
end
local function traitIndex(trait)
    for i=1,GetNumSmithingTraitItems() do
        if GetSmithingTraitItemInfo(i)==trait then return i end
    end
end
function W.equipmentSpec(craft,f)
    local template,tier,quality,set,trait,style=f[7],f[8],f[9],f[10],f[11],f[12]
    local row=templates[template]
    if not row or row.craft~=craft or not tier or tier<=0 then return nil,"Check equipment pattern" end
    if not set or set<=0 or not trait or trait<=0 or not style or style<0 or
        (craft=="jewelry")~=(style==0) then return nil,"Check set, trait or style" end
    if quality~=4 and quality~=5 and not (craft=="jewelry" and quality==3) then
        return nil,"Check equipment quality"
    end
    local station=W.crafts[craft].station
    local setName=GetItemSetName(set)
    if not setName or setName=="" then return nil,"Unknown equipment set" end
    local name,known=research(station,row.line,trait)
    local index=traitIndex(trait)
    if not name or not index then return nil,"Invalid research trait for pattern" end
    local stone=itemId(GetSmithingTraitItemLink(index,LINK_STYLE_DEFAULT))
    if stone<=0 then return nil,"Check trait material" end
    local spec={gear=true,key=key(template,set,trait,style,quality),yield=1,known=known,
        template=template,quality=quality,set=set,trait=trait,style=style,traitIndex=index,
        pattern=row.pattern,material=row.material,amount=row.n,station=station,setName=setName,
        title=setName.." / "..name,parts={{id=row.material,n=row.n},{id=stone,n=1}},boosters={}}
    if not known then spec.warning="Research "..name.." / "..W.material(stone).name end
    if style>0 then
        if style>GetHighestItemStyleId() then return nil,"Unknown equipment style" end
        local id=itemId(GetItemStyleMaterialLink(style,LINK_STYLE_DEFAULT))
        if id<=0 then return nil,"Check style material" end
        spec.parts[3]={id=id,n=1}
    end
    -- Improvement index 1 upgrades white to green. Use this character's
    -- actual passives, including the current jewelry plating costs.
    for q=1,quality-1 do
        local id=itemId(GetSmithingImprovementItemLink(station,q,LINK_STYLE_DEFAULT))
        local n=GetSmithingGuaranteedImprovementItemAmount(station,q)
        if id<=0 or not n or n<1 then return nil,"Check improvement supplies" end
        local part={id=id,n=n,from=q}
        spec.boosters[q]=part
        spec.parts[#spec.parts+1]=part
    end
    return spec
end

local function gearKey(link)
    if not link or link=="" or GetItemLinkRequiredChampionPoints(link)~=150 then return end
    local has,_,_,_,_,set=GetItemLinkSetInfo(link,false)
    if not has or not set or set<=0 then return end
    local equip=GetItemLinkEquipType(link)
    local template=(equip==EQUIP_TYPE_RING and 24) or (equip==EQUIP_TYPE_NECK and 18)
        or weapons[GetItemLinkWeaponType(link)]
    if not template then
        local slots=armor[GetItemLinkArmorType(link)]
        template=slots and slots[equip]
    end
    if not template then return end
    local trait=GetItemLinkTraitType(link)
    if template==75 then
        -- Robes and jerkins share one research line and equip slot.
        local id=itemId(link)
        local _,_,robe=GetSmithingPatternInfoForItemSet(28,set,64504,trait)
        local _,_,jerkin=GetSmithingPatternInfoForItemSet(75,set,64504,trait)
        if id==robe and id~=jerkin then template=28
        elseif id~=jerkin or id==robe then
            if GetCVar("language.2")~="en" then return end
            local name=string.lower(GetItemLinkName(link))
            if name:find("robe",1,true) then template=28
            elseif not name:find("jerkin",1,true) then return end
        end
    end
    local style=templates[template].craft=="jewelry" and 0 or GetItemLinkItemStyle(link)
    return key(template,set,trait,style,GetItemLinkFunctionalQuality(link))
end
local function atQuality(spec,q)
    return key(spec.template,spec.set,spec.trait,spec.style,q)
end
function W.scanGear(s,slot,player,excluded)
    local raw=GetItemUniqueId(bag,slot)
    if not raw then return end
    local uid=Id64ToString(raw)
    s.uids[uid]=true
    if excluded then return end
    local link=GetItemLink(bag,slot,LINK_STYLE_DEFAULT)
    if not IsItemLinkCrafted(link) then return end
    local k=gearKey(link)
    if not k then return end
    local maker=string.lower((GetItemCreatorName(bag,slot) or ""):gsub("%^.*",""))
    if maker~="" and maker~=player then return end
    local piece={slot=slot,uid=uid,key=k,id=itemId(link),quality=GetItemLinkFunctionalQuality(link)}
    s.gear[uid]=piece
    local receipt=W.sv.workpieces[uid]
    if maker~="" or (receipt and receipt.item==k) then
        s.products[k]=(s.products[k] or 0)+1
    end
end
function W.assignGear(s)
    local seals={}
    for _,w in ipairs(s.writs) do
        if w.spec and w.spec.gear then seals[w.uid]=w end
    end
    for uid,r in pairs(W.sv.workpieces) do
        local piece,w=s.gear[uid],seals[r.seal]
        if r.item==r.key and not s.uids[uid] and not W.inFlight then
            W.sv.workpieces[uid]=nil
        elseif piece and w and r.key==w.key and piece.quality<w.spec.quality and
            piece.key==atQuality(w.spec,piece.quality) then
            w.piece=piece
        elseif w and r.key==w.key and r.item~=r.key and not piece then
            w.pause="Return or unlock the unfinished "..w.spec.title
        end
    end
end
function W.planGear(p,g,w,reserve)
    local spec,piece=g.spec,w.piece
    local warning=w.pause or (not piece and spec.warning)
    if warning then p.warnings[#p.warnings+1]=warning end
    if w.pause then return end
    for _,part in ipairs(spec.parts) do
        if not piece or (part.from and part.from>=piece.quality) then
            reserve(g,part.id,part.n,piece~=nil)
        end
    end
    if piece or spec.known then p.jobs[#p.jobs+1]={group=g,writ=w,count=1} end
end

local function supplies(spec,s,piece)
    local needs={}
    for _,part in ipairs(spec.parts) do
        if not piece or (part.from and part.from>=piece.quality) then
            needs[part.id]=(needs[part.id] or 0)+part.n
        end
    end
    for id,n in pairs(needs) do
        if s.excluded[id] then return "Move protected "..W.material(id).name.." first." end
        if (s.stock[id] or 0)<n then return "Need "..n.." "..W.material(id).name.." for "..spec.setName end
    end
end
local function improve(spec,piece)
    local slot,q,station=piece.slot,piece.quality,spec.station
    local nextPart=spec.boosters[q]
    if not nextPart or Id64ToString(GetItemUniqueId(bag,slot))~=piece.uid
        or gearKey(GetItemLink(bag,slot,LINK_STYLE_DEFAULT))~=atQuality(spec,q)
        or not CanItemBeSmithingImproved(bag,slot,station) then return nil,"Check unfinished item." end
    local n=nextPart.n
    if (GetSmithingImprovementChance(bag,slot,n,station) or 0)<100 then return nil,"Upgrade is not guaranteed." end
    local link=GetSmithingImprovedItemLink(bag,slot,station,LINK_STYLE_DEFAULT)
    if gearKey(link)~=atQuality(spec,q+1) then return nil,"Upgrade preview mismatch." end
    return {call="ImproveSmithingItem",args={bag,slot,n},uid=piece.uid,q=q+1,id=itemId(link)}
end
-- Set pattern order varies. Preview each candidate with the target's
-- material count. Never craft from the slot number alone.
local function patternAction(spec,pattern)
    local mat,n=40,spec.amount
    local style,index=spec.style,spec.traitIndex
    local _,_,_,maxMat,required,known=GetSmithingPatternInfo(pattern)
    if not maxMat or mat>maxMat or not known or not required or known<required or not IsSmithingTraitKnownForPattern(pattern,spec.trait)
        or not IsSmithingTraitItemValidForPattern(pattern,index) then return nil,"Research traits for "..spec.title end
    if style>0 and (not IsSmithingStyleKnown(style,pattern) or
        not CanSmithingStyleBeUsedOnPattern(style,pattern,mat,n)) then return nil,"Learn "..GetItemStyleName(style).." / "..spec.title end
    if itemId(GetSmithingPatternMaterialItemLink(pattern,mat,LINK_STYLE_DEFAULT))~=spec.material then
        return nil,"Check CP150 material."
    end
    local preview=GetSmithingPatternResultLink(pattern,mat,n,style,index,LINK_STYLE_DEFAULT)
    local actual=gearKey(preview)
    if actual~=atQuality(spec,1) then
        local detail="empty preview"
        if preview and preview~="" then
            local _,_,_,_,_,set=GetItemLinkSetInfo(preview,false)
            if set~=spec.set then detail="wrong set"
            elseif GetItemLinkRequiredChampionPoints(preview)~=150 then detail="wrong CP"
            elseif GetItemLinkTraitType(preview)~=spec.trait then detail="wrong trait"
            elseif style>0 and GetItemLinkItemStyle(preview)~=style then detail="wrong style"
            elseif GetItemLinkFunctionalQuality(preview)~=1 then detail="wrong quality"
            else detail="wrong pattern" end
        end
        return nil,spec.title.." / "..detail,true
    end
    if (GetMaxIterationsPossibleForSmithingItem(pattern,mat,n,style,index,false) or 0)<1 then
        return nil,"Check materials and crafting passives."
    end
    return {call="CraftSmithingItem",args={pattern,mat,n,style,index,false,1},q=1,id=itemId(preview)}
end
local function create(spec)
    if GetNumBagFreeSlots(bag)<1 then return nil,"Free a backpack slot." end
    if GetCraftingInteractionMode()==CRAFTING_INTERACTION_MODE_CONSOLIDATED_STATION then
        if not IsConsolidatedSmithingItemSetIdUnlocked(spec.set) then return nil,"Unlock "..spec.setName end
        if GetActiveConsolidatedSmithingItemSetId()~=spec.set then
            for i=1,GetNumConsolidatedSmithingSets() do
                if GetConsolidatedSmithingItemSetIdByIndex(i)==spec.set then
                    return {switch=i,setName=spec.setName,set=spec.set}
                end
            end
            return nil,"Select "..spec.setName
        end
    end
    if not CanSpecificSmithingItemSetPatternBeCraftedHere(spec.set) then
        return nil,"Visit "..spec.setName,GetCraftingInteractionMode()==CRAFTING_INTERACTION_MODE_CONSOLIDATED_STATION
    end
    local count=GetNumSmithingPatterns()
    local native=GetSmithingPatternInfoForItemSet(spec.template,spec.set,spec.material,spec.trait)
    local candidates={spec.pattern}
    -- Some sets, including Shattered Fate, put necklace before ring.
    if spec.station==CRAFTING_TYPE_JEWELRYCRAFTING then candidates[2]=7-spec.pattern end
    if native and native>0 and native<=count and native~=spec.pattern and native~=candidates[2] then
        candidates[#candidates+1]=native
    end
    local reason,retry
    for _,i in ipairs(candidates) do
        if i<=count then
            local action,why,stale=patternAction(spec,i)
            if action then return action end
            reason=reason or why
            retry=retry or stale
        end
    end
    return nil,reason or "Check set station.",retry or not reason
end
-- An accepted writ can reserve the same piece, but it should not
-- prevent the queue from making unrelated sealed equipment.
local function activeTarget(quest)
    if not quest then return end
    local _,_,_,quality,template,set,trait,style=GetQuestConditionMasterWritInfo(quest,1,1)
    if template and template>0 and set and set>0 then
        return function(spec)
            return template==spec.template and set==spec.set and
                (not trait or trait==0 or trait==spec.trait) and
                (not style or style==0 or style==spec.style) and
                (not quality or quality==0 or quality==spec.quality)
        end
    end
end
function W.prepareGear(p,s,k,visit)
    local reason,switch,wait
    local conflicts=activeTarget(p.active and W.writQuest(false,k))
    -- Finish verified work in progress before starting another seal.
    for pass=1,2 do
        for _,job in ipairs(p.jobs) do
            local w=job.writ
            if w and w.craft==k and (w.piece~=nil)==(pass==1)
                and not visit.skipped[w.uid] and (w.piece or not visit.unavailable[w.spec.set]) then
                local spec=w.spec
                local why=conflicts and conflicts(spec) and "Finish the active "..spec.title or supplies(spec,s,w.piece)
                local action,stale
                if not why and W.sameContract(w) then
                    if w.piece then action,why=improve(spec,w.piece)
                    else action,why,stale=create(spec) end
                end
                if action then
                    if action.switch then switch=switch or action
                    else
                        action.gear,action.before,action.skill,action.quantity=true,s,spec.station,1
                        action.seal,action.key,action.expected=w.uid,w.key,atQuality(spec,action.q)
                        return action
                    end
                elseif stale and (visit.retries[w.uid] or 0)<2 then
                    visit.retries[w.uid]=(visit.retries[w.uid] or 0)+1
                    wait=true
                elseif why then
                    -- Skip only this seal, even if others use the same set.
                    visit.skipped[w.uid]=why
                    visit.reason=visit.reason or why
                    reason=reason or why
                end
            end
        end
    end
    if wait then return {wait=true} end
    if not switch and not reason and not visit.reason then
        for _,w in ipairs(p.writs) do
            if w.craft==k then reason=reason or w.pause or w.reason or (w.spec and w.spec.warning) end
        end
    end
    return switch,reason or visit.reason or "Check equipment writs."
end
function W.confirmGear(r,s)
    local found
    for uid,piece in pairs(s.gear) do
        if piece.key==r.expected and piece.id==r.id and
            (uid==r.uid or (not r.before.uids[uid] and (not r.uid or not s.uids[r.uid]))) then
            if found then return false,"Multiple matching items. Check backpack." end
            found=uid
        end
    end
    if not found then return false end
    if r.uid and found~=r.uid then W.sv.workpieces[r.uid]=nil end
    W.sv.workpieces[found]={seal=r.seal,key=r.key,item=r.expected}
    return true
end
