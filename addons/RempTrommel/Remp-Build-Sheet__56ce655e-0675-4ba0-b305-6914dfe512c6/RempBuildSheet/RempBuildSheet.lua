-- Remp Build Sheet - standalone, gamepad-first.
-- No saved variables, no polling or callbacks for game data while closed.
local R = { name = "RempBuildSheet", sceneName = "rempBuildSheetScene", version = "0.1.53" }
RempBuildSheet = R
local W, H = 1920, 1080
local C = {
    white = {0.95,0.94,0.91,1}, muted = {0.70,0.70,0.68,1},
    gold = {0.88,0.77,0.52,1}, gray = {0.43,0.43,0.42,1},
    green = {0.47,0.82,0.38,1}, blue = {0.34,0.56,0.92,1},
    red = {0.82,0.34,0.35,1}, craft = {0.49,0.74,0.40,1},
    combat = {0.42,0.65,0.90,1}, fitness = {0.86,0.43,0.41,1},
    bg = {0.045,0.050,0.055,0.85}, line = {0.42,0.39,0.30,0.65},
    icon = {0.14,0.15,0.15,1}, gearIcon = {0,0,0,1}, focus = {0.75,0.64,0.42,0.9},
}
local function log(msg)
    if d then d("[RempBuildSheet] " .. tostring(msg)) end
end
local logged = {}
local function report(key, err)
    if not logged[key] then logged[key] = true; log(key .. ": " .. tostring(err)) end
end
local function safe(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok,a,b,c,e,f,g,h,i,j,k,l,m,n = pcall(fn,...)
    if ok then return a,b,c,e,f,g,h,i,j,k,l,m,n end
    return nil
end
-- Custom labels follow the game's text language; native API strings stay native.
local language = safe(GetCVar, "language.2")
local locale = type(language)=="string" and language:lower() or ""
local japanese = locale=="" or locale=="jp" or locale=="ja" or locale=="ja-jp"
local function L(jp,en) return japanese and jp or en end
local numberSize = japanese and 25 or 22
local slashSize = japanese and 20 or 18
local function nz(s) return type(s) == "string" and s ~= "" end
local function str(s) return s == nil and "" or tostring(s) end
local function format(s)
    if not nz(s) then return "" end
    return safe(zo_strformat, "<<1>>", s) or s
end
local function loc(id, fallback, ...)
    if type(id) == "number" or type(id) == "string" then
        local s = safe(GetString,id,...); if nz(s) then return s end
    end
    return fallback or ""
end
local function percent(v)
    if type(v) ~= "number" then return "—" end
    return safe(zo_strformat, SI_STAT_VALUE_PERCENT, v) or string.format("%.1f%%",v)
end
local function quality(link)
    local q=safe(GetItemLinkDisplayQuality,link)
    local color=q and safe(GetItemQualityColor,q)
    if color and color.UnpackRGBA then
        local r,g,b,a=color:UnpackRGBA(); return {r,g,b,a or 1}
    end
    return C.white
end
local slots = {
    {L("利き手","Main"),EQUIP_SLOT_MAIN_HAND,1}, {L("逆手","Off"),EQUIP_SLOT_OFF_HAND,1}, {L("毒","Poison"),EQUIP_SLOT_POISON,1},
    {L("利き手","Main"),EQUIP_SLOT_BACKUP_MAIN,2}, {L("逆手","Off"),EQUIP_SLOT_BACKUP_OFF,2}, {L("毒","Poison"),EQUIP_SLOT_BACKUP_POISON,2},
    {L("頭","Head"),EQUIP_SLOT_HEAD,3}, {L("胴","Chest"),EQUIP_SLOT_CHEST,3}, {L("肩","Shoulder"),EQUIP_SLOT_SHOULDERS,3},
    {L("腰","Waist"),EQUIP_SLOT_WAIST,3}, {L("手","Hands"),EQUIP_SLOT_HAND,3}, {L("脚","Legs"),EQUIP_SLOT_LEGS,3}, {L("足","Feet"),EQUIP_SLOT_FEET,3},
    {L("首","Neck"),EQUIP_SLOT_NECK,4}, {L("指輪","Ring"),EQUIP_SLOT_RING1,4}, {L("指輪","Ring"),EQUIP_SLOT_RING2,4},
}
local statDefs = {
    {"STAT_MAGICKA_MAX","STAT_MAGICKA_REGEN_COMBAT",C.blue,L("最大マジカ","Maximum Magicka"),L("マジカ再生","Magicka Recovery")},
    {"STAT_HEALTH_MAX","STAT_HEALTH_REGEN_COMBAT",C.red,L("最大体力","Maximum Health"),L("体力再生","Health Recovery")},
    {"STAT_STAMINA_MAX","STAT_STAMINA_REGEN_COMBAT",C.green,L("最大スタミナ","Maximum Stamina"),L("スタミナ再生","Stamina Recovery")},
    {"STAT_SPELL_POWER","STAT_POWER",nil,L("呪文ダメージ","Spell Damage"),L("武器ダメージ","Weapon Damage")},
    {"STAT_SPELL_CRITICAL","STAT_CRITICAL_STRIKE",nil,L("呪文クリティカル","Spell Critical"),L("武器クリティカル","Weapon Critical")},
    {"STAT_SPELL_PENETRATION","STAT_PHYSICAL_PENETRATION",nil,L("呪文貫通","Spell Penetration"),L("物理貫通","Physical Penetration")},
    {"STAT_SPELL_RESIST","STAT_PHYSICAL_RESIST",nil,L("呪文耐性","Spell Resistance"),L("物理耐性","Physical Resistance")},
    {"STAT_CRITICAL_RESISTANCE",nil,nil,L("クリティカル耐性","Critical Resistance"),""},
}
local disciplineColors = {[CHAMPION_DISCIPLINE_TYPE_WORLD or -1]=C.craft,
    [CHAMPION_DISCIPLINE_TYPE_COMBAT or -2]=C.combat,[CHAMPION_DISCIPLINE_TYPE_CONDITIONING or -3]=C.fitness}
local cpIcons={
    [CHAMPION_DISCIPLINE_TYPE_WORLD or -1]="EsoUI/Art/Champion/Gamepad/gp_quickmenu_world.dds",
    [CHAMPION_DISCIPLINE_TYPE_COMBAT or -2]="EsoUI/Art/Champion/Gamepad/gp_quickmenu_combat.dds",
    [CHAMPION_DISCIPLINE_TYPE_CONDITIONING or -3]="EsoUI/Art/Champion/Gamepad/gp_quickmenu_conditioning.dds",
}
local function collectGear(s)
    local seenSets,orderedSets={},{}
    local twoHand={}
    for _,key in ipairs({"WEAPONTYPE_BOW","WEAPONTYPE_FIRE_STAFF","WEAPONTYPE_FROST_STAFF",
        "WEAPONTYPE_LIGHTNING_STAFF","WEAPONTYPE_HEALING_STAFF","WEAPONTYPE_TWO_HANDED_AXE",
        "WEAPONTYPE_TWO_HANDED_HAMMER","WEAPONTYPE_TWO_HANDED_SWORD"}) do
        if _G[key] then twoHand[_G[key]]=true end
    end
    local ar={[ARMORTYPE_LIGHT or -1]=L("軽","L"),[ARMORTYPE_MEDIUM or -2]=L("中","M"),[ARMORTYPE_HEAVY or -3]=L("重","H")}
    for i,def in ipairs(slots) do
        local label,slot,group=def[1],def[2],def[3]
        local link=slot and safe(GetItemLink,BAG_WORN,slot,LINK_STYLE_DEFAULT) or ""
        local a={kind="item",slot=slot,group=group,label=label,name="",sub="",color=C.gray,empty=true}
        if nz(link) then
            a.empty=false; a.link=link; a.name=format(safe(GetItemLinkName,link))
            a.icon=safe(GetItemLinkIcon,link); a.color=quality(link)
            a.active=(group==s.activeBar)
            local sub={}
            local weight=ar[safe(GetItemLinkArmorType,link)]
            if weight then
                if japanese then sub[#sub+1]=weight else a.weight=weight end
            end
            local trait=safe(GetItemLinkTraitInfo,link)
            if trait and trait~=ITEM_TRAIT_TYPE_NONE then
                local name=loc("SI_ITEMTRAITTYPE", "", trait); if nz(name) then sub[#sub+1]=name end
            end
            local _,enchant=safe(GetItemLinkEnchantInfo,link)
            if nz(enchant) then sub[#sub+1]=format(enchant) end
            a.sub=table.concat(sub," | ")
            -- Count each weapon bar independently; poison is not a set slot.
            local hasSet,setName,n,_,maxEquipped,setId=safe(GetItemLinkSetInfo,link,false)
            if hasSet and nz(setName) and slot~=EQUIP_SLOT_POISON and slot~=EQUIP_SLOT_BACKUP_POISON then
                local baseId=setId and safe(GetItemSetUnperfectedSetId,setId)
                local perfected=type(baseId)=="number" and baseId>0 and baseId~=setId
                local key=perfected and baseId or (type(setId)=="number" and setId>0 and setId) or setName
                local info=seenSets[key]
                if not info then
                    info={name=format(setName),id=key,max=0,shared=0,front=0,back=0,pshared=0,pfront=0,pback=0,bonuses={}}
                    seenSets[key]=info
                    orderedSets[#orderedSets+1]=info
                end
                info.max=math.max(info.max,tonumber(maxEquipped) or 0)
                a.setInfo=info; a.setName=format(setName); a.setMax=maxEquipped
                a.setBonuses={}
                local weaponType=safe(GetItemLinkWeaponType,link)
                local weight=(group<=2 and twoHand[weaponType]) and 2 or 1
                local part=group==1 and "front" or group==2 and "back" or "shared"
                info[part]=info[part]+weight
                if perfected then info["p"..part]=info["p"..part]+weight end
                for j=1,(tonumber(n) or 0) do
                    local need,desc,isPerfected=safe(GetItemLinkSetBonusInfo,link,false,j)
                    if type(need)=="number" and need>0 then
                        info.max=math.max(info.max,need)
                        local bonus={need=need,desc=format(desc),perfected=isPerfected==true}
                        a.setBonuses[#a.setBonuses+1]=bonus
                        info.bonuses[#info.bonuses+1]=bonus
                    end
                end
            end
        end
        s.gear[#s.gear+1]=a
    end
    for _,info in ipairs(orderedSets) do
        for _,b in ipairs(info.bonuses) do
            local base=b.perfected and info.pshared or info.shared
            local front=b.perfected and info.pfront or info.front
            local back=b.perfected and info.pback or info.back
            if base+front>=b.need or base+back>=b.need then
                -- Show the larger independently achievable count, never add the two bars.
                local pieces=info.shared+math.max(info.front,info.back)
                local maximum=info.max
                s.sets[#s.sets+1]={name=info.name,current=math.min(pieces,maximum),max=maximum}
                break
            end
        end
    end
end
local function binding(slot,bar,index)
    local manager=ACTION_BAR_ASSIGNMENT_MANAGER
    local action
    if manager and manager.GetKeyboardAndGamepadActionNameForSlot then
        local _,a=safe(manager.GetKeyboardAndGamepadActionNameForSlot,manager,slot,bar); action=a
    end
    local key=action and safe(GetHighestPriorityActionBindingInfoFromName,action,true)
    local path,w,h
    if key then path,w,h=safe(GetGamepadIconPathForKeyCode,key,false) end
    if nz(path) then
        -- Honor the real binding, including combined shoulder buttons.
        local width=math.min(74, math.floor(28*(tonumber(w) or 32)/(tonumber(h) or 32)+0.5))
        return string.format("|t%d:28:%s|t",width,path)
    end
    return ({"□","△","○","L1","R1","L1+R1"})[index] or ""
end
-- Read the active scripts without modifying the game's selection override.
local function craftedDescription(id)
    local parts={}
    local base=safe(GetCraftedAbilityDescription,id)
    if nz(base) then parts[#parts+1]=base end
    local p,q,r=safe(GetCraftedAbilityActiveScriptIds,id)
    for _,script in ipairs({p or 0,q or 0,r or 0}) do
        if type(script)=="number" and script>0 then
            local text=safe(GetCraftedAbilityScriptDescription,id,script)
            if nz(text) then parts[#parts+1]=text end
        end
    end
    return table.concat(parts,"\n\n")
end
local function collectSkills(s)
    for i,bar in ipairs({HOTBAR_CATEGORY_PRIMARY,HOTBAR_CATEGORY_BACKUP}) do
        local list={}
        for n=1,6 do
            local slot=(ACTION_BAR_FIRST_NORMAL_SLOT_INDEX or 2)+n
            local id=safe(GetSlotBoundId,slot,bar)
            local ty=safe(GetSlotType,slot,bar)
            local a={kind="skill",id=id,bar=bar,slot=slot,name="",empty=true,binding=binding(slot,bar,n)}
            if id and id>0 and (ty==ACTION_TYPE_ABILITY or ty==ACTION_TYPE_CRAFTED_ABILITY) then
                a.empty=false
                a.icon=safe(GetSlotTexture,slot,bar)
                a.name=format(safe(GetSlotName,slot,bar))
                if ty==ACTION_TYPE_CRAFTED_ABILITY then
                    a.crafted=true
                    local p,q,r=safe(GetCraftedAbilityActiveScriptIds,id)
                    a.scripts={p or 0,q or 0,r or 0}
                    if not nz(a.name) then a.name=format(safe(GetCraftedAbilityDisplayName,id)) end
                    a.desc=craftedDescription(id)
                else
                    local rank=safe(GetAbilityProgressionRankFromAbilityId,id)
                    if not nz(a.name) then a.name=format(safe(GetAbilityName,id,"player")) end
                    if rank and rank>0 then a.name=a.name.." "..rank end
                    a.desc=safe(GetAbilityDescription,id,nil,"player")
                end
            end
            list[#list+1]=a
        end
        s.skills[i]=list
    end
end
local function cpPointText(a)
    if a.empty or type(a.points)~="number" then return nil end
    if type(a.maxPoints)=="number" and a.maxPoints>0 then
        return str(a.points).."/"..str(a.maxPoints)
    end
    return str(a.points)
end
local function collectCP(s)
    -- The overview and detail pages share this fixed blue/red/green order.
    local groups={}
    for _,def in ipairs({
        {CHAMPION_DISCIPLINE_TYPE_COMBAT or -2,L("戦闘","Warfare")},
        {CHAMPION_DISCIPLINE_TYPE_CONDITIONING or -3,L("体調","Fitness")},
        {CHAMPION_DISCIPLINE_TYPE_WORLD or -1,L("クラフト","Craft")},
    }) do
        local typ=def[1]
        local group={typ=typ,name=def[2],color=disciplineColors[typ],items={},passives={},seen={}}
        groups[typ]=group; s.cp[#s.cp+1]=group
    end
    local function groupFor(id)
        local group=id and groups[safe(GetChampionDisciplineType,id)]
        if group then
            local name=format(safe(GetChampionDisciplineName,id))
            if nz(name) then group.name=name end
        end
        return group
    end
    local function entry(skill,group,points)
        local empty=not skill or skill==0
        local a={kind="cp",id=skill,empty=empty,name="",icon=cpIcons[group.typ],color=group.color}
        if not empty then
            a.name=format(safe(GetChampionSkillName,skill))
            a.points=points or safe(GetNumPointsSpentOnChampionSkill,skill)
            a.maxPoints=safe(GetChampionSkillMaxPoints,skill)
            a.desc=safe(GetChampionSkillDescription,skill,a.points or 0)
        end
        return a
    end
    local first,last=safe(GetAssignableChampionBarStartAndEndSlots)
    if type(first)=="number" and type(last)=="number" then
        for slot=first,last do
            local group=groupFor(safe(GetRequiredChampionDisciplineIdForSlot,slot,HOTBAR_CATEGORY_CHAMPION))
            if group and #group.items<4 then
                local skill=safe(GetSlotBoundId,slot,HOTBAR_CATEGORY_CHAMPION)
                local a=entry(skill,group)
                group.items[#group.items+1]=a
                if not a.empty then group.seen[skill]=true end
            end
        end
    end
    -- The permanent passives must be purchased and have reached an effect
    -- threshold, not simply have some committed points. Exclude all slottables.
    for i=1,(safe(GetNumChampionDisciplines) or 0) do
        local group=groupFor(safe(GetChampionDisciplineId,i))
        if group then
            for j=1,(safe(GetNumChampionDisciplineSkills,i) or 0) do
                local skill=safe(GetChampionSkillId,i,j)
                if type(skill)=="number" and skill>0 and not group.seen[skill]
                    and safe(IsChampionSkillClusterRoot,skill)==false then
                    local typ=safe(GetChampionSkillType,skill)
                    local slottable=typ and safe(CanChampionSkillTypeBeSlotted,typ)
                    local points=safe(GetNumPointsSpentOnChampionSkill,skill)
                    if slottable==false and type(points)=="number" and points>0
                        and safe(WouldChampionSkillNodeBeUnlocked,skill,points)==true then
                        local reached=safe(DoesChampionSkillHaveJumpPoints,skill)==false
                        if not reached then
                            for _,threshold in ipairs({safe(GetChampionSkillJumpPoints,skill)}) do
                                if type(threshold)=="number" and threshold>0 and points>=threshold then
                                    reached=true; break
                                end
                            end
                        end
                        if reached then
                            local a=entry(skill,group,points)
                            if nz(a.name) then
                                group.passives[#group.passives+1]=a
                                group.seen[skill]=true
                            end
                        end
                    end
                end
            end
        end
    end
    for _,group in ipairs(s.cp) do
        while #group.items<4 do group.items[#group.items+1]=entry(0,group) end
        group.seen=nil
    end
end
-- GetClassInfo returns the native in-game gamepad icon in its eighth field.
local function classIcon(classId)
    if type(classId)~="number" or classId<=0 then return nil end
    local index=safe(GetClassIndexById,classId)
    if not index then return nil end
    local _,_,_,_,_,_,_,icon,normal=safe(GetClassInfo,index)
    return nz(icon) and icon or normal
end
local function collectClass(s)
    local count=safe(GetNumSkillLines,SKILL_TYPE_CLASS) or 0
    local mastery={}
    for i=1,count do
        local rank,_,active,_,_,_,isMastery=safe(GetSkillLineDynamicInfo,SKILL_TYPE_CLASS,i)
        local id=safe(GetSkillLineId,SKILL_TYPE_CLASS,i)
        if id and active then
            local isMaster=isMastery or safe(IsClassMasterySkillLine,id)
            if isMaster then
                for j=1,(safe(GetNumSkillAbilities,SKILL_TYPE_CLASS,i) or 0) do
                    local name,icon,_,passive,_,purchased=safe(GetSkillAbilityInfo,SKILL_TYPE_CLASS,i,j)
                    if passive and purchased and nz(name) then
                        local ability=safe(GetSkillAbilityId,SKILL_TYPE_CLASS,i,j,false)
                        mastery[#mastery+1]={kind="mastery",id=ability,name=format(name),icon=icon,
                            desc=ability and safe(GetAbilityDescription,ability,nil,"player")}
                    end
                end
            else
                local name=format(safe(GetSkillLineNameById,id))
                if nz(name) then
                    local classId=safe(GetSkillLineClassId,SKILL_TYPE_CLASS,i)
                    s.classLines[#s.classLines+1]={name=name,rank=rank or 0,
                        order=safe(GetSkillLineOrderingIndex,SKILL_TYPE_CLASS,i) or i,
                        icon=classIcon(classId),classId=classId}
                    local playerClass=safe(GetUnitClassId,"player")
                    if classId and playerClass and classId~=playerClass then s.subclass=true end
                end
            end
        end
    end
    table.sort(s.classLines,function(a,b) return a.order<b.order end)
    if not s.subclass then s.mastery=mastery end
end
-- Collect passive skills only on first opening their page in this scene.
-- Read the same ordered line data as the native skill menu when available.
local function collectPassives()
    local groups={}
    local manager=SKILLS_DATA_MANAGER
    local function collectLine(t,i,lineData)
        local _,_,active=safe(GetSkillLineDynamicInfo,t,i)
        if not active then return end
        local id=safe(GetSkillLineId,t,i)
        local title=format(lineData and safe(lineData.GetFormattedName,lineData) or safe(GetSkillLineNameById,id))
        if not nz(title) then return end
        local items={}
        for j=1,(safe(GetNumSkillAbilities,t,i) or 0) do
            local name,icon,_,passive,_,purchased,_,rank=safe(GetSkillAbilityInfo,t,i,j)
            if passive and nz(name) and (purchased or (type(rank)=="number" and rank>0 and safe(IsSkillAbilityAutoGrant,t,i,j))) then
                local skillData=manager and safe(manager.GetSkillDataByIndices,manager,t,i,j)
                local hidden=skillData and safe(skillData.IsHidden,skillData)
                if not hidden then
                    local current,max=safe(GetSkillAbilityUpgradeInfo,t,i,j)
                    if type(rank)~="number" or rank<=0 then rank=current end
                    if type(max)~="number" or max<=0 then max=safe(GetNumPassiveSkillRanks,t,i,j) end
                    if (type(rank)~="number" or rank<=0) and max==1 then rank=1 end
                    if type(rank)=="number" and rank>0 then
                        local ability=safe(GetSkillAbilityId,t,i,j,false)
                        local desc=type(ability)=="number" and ability>0 and safe(GetAbilityDescription,ability,nil,"player")
                        items[#items+1]={kind="passive",id=ability,name=format(name),icon=icon,
                            desc=desc,points=rank,maxPoints=max,lineName=title}
                    end
                end
            end
        end
        if #items>0 then groups[#groups+1]={name=title,items=items} end
    end
    local allowed={}
    local types={}
    for _,key in ipairs({"SKILL_TYPE_CLASS","SKILL_TYPE_WEAPON","SKILL_TYPE_ARMOR","SKILL_TYPE_WORLD",
        "SKILL_TYPE_GUILD","SKILL_TYPE_AVA","SKILL_TYPE_RACIAL","SKILL_TYPE_TRADESKILL"}) do
        local t=_G[key]
        if type(t)=="number" and not allowed[t] then allowed[t]=true; types[#types+1]=t end
    end
    if manager and type(manager.SkillTypeIterator)=="function" then
        local ok=pcall(function()
            for _,typeData in manager:SkillTypeIterator() do
                local t=typeData:GetSkillType()
                if allowed[t] then
                    local indices={}
                    for i=1,(safe(GetNumSkillLines,t) or 0) do
                        local id=safe(GetSkillLineId,t,i)
                        if id then indices[id]=i end
                    end
                    for _,lineData in typeData:SkillLineIterator() do
                        local i=indices[lineData:GetId()]
                        if i then collectLine(t,i,lineData) end
                    end
                end
            end
        end)
        if ok then return groups end
        groups={}
    end
    -- Documented read-only APIs as a fallback if the native manager is unavailable.
    table.sort(types)
    for _,t in ipairs(types) do
        local lines={}
        for i=1,(safe(GetNumSkillLines,t) or 0) do
            lines[#lines+1]={index=i,order=safe(GetSkillLineOrderingIndex,t,i) or i}
        end
        table.sort(lines,function(a,b)
            if a.order==b.order then return a.index<b.index end
            return a.order<b.order
        end)
        for _,line in ipairs(lines) do collectLine(t,line.index) end
    end
    return groups
end
-- A timer may have its own ability ID but no effect description. Only use
-- learned, active skill lines, and reject ambiguous name/icon matches.
local function hasEffectDescription(desc)
    return nz(desc) and desc:gsub("|[cC]%x%x%x%x%x%x",""):gsub("|[rR]",""):find("%S")~=nil
end
local function effectSkillKey(name,icon)
    if not nz(name) or not nz(icon) then return nil end
    local keyName=format(name)
    local keyIcon=icon:lower():gsub("\\","/"):gsub("^/+","")
    if not nz(keyName) or not nz(keyIcon) then return nil end
    return keyName.."\0"..keyIcon
end
local function validSkillIndex(v)
    return type(v)=="number" and v>0
end
local function learnedSkill(t,line,index)
    local name,icon,_,passive,_,purchased,_,rank=safe(GetSkillAbilityInfo,t,line,index)
    if not purchased then return nil end
    local id=safe(GetSkillAbilityId,t,line,index,false)
    if not validSkillIndex(id) then return nil end
    local currentKey=effectSkillKey(safe(GetAbilityName,id,"player"),safe(GetAbilityIcon,id))
    return {id=id,rank=not passive and validSkillIndex(rank) and rank or nil,
        key=currentKey or effectSkillKey(name,icon), passive=passive,
        name=format(name), currentName=format(safe(GetAbilityName,id,"player"))}
end
local function skillDescription(skill)
    if not skill then return nil end
    local desc=safe(GetAbilityDescription,skill.id,skill.rank,"player")
    if hasEffectDescription(desc) then return desc end
end
local function resolveEffectSkillDescriptions(missing)
    local wanted, wantedNames={},{}
    for _,effect in ipairs(missing) do
        local key=effectSkillKey(effect.name,effect.icon)
        -- Prefer a direct ID -> learned skill mapping. If the current ability
        -- differs (rank/morph), verify against the actual current name/icon.
        if validSkillIndex(effect.id) then
            local t,line,index=safe(GetSpecificSkillAbilityKeysByAbilityId,effect.id)
            if type(t)=="number" and t~=SKILL_TYPE_NONE and t~=SKILL_TYPE_CHAMPION
                and validSkillIndex(line) and validSkillIndex(index) then
                local _,_,active=safe(GetSkillLineDynamicInfo,t,line)
                if active then
                    local skill=learnedSkill(t,line,index)
                    if skill and (skill.id==effect.id or (key and key==skill.key)) then
                        effect.desc=skillDescription(skill)
                    end
                end
            end
        end
        if not hasEffectDescription(effect.desc) and key then
            if not wanted[key] then wanted[key]={} end
            wanted[key][#wanted[key]+1]=effect
        end
        if not hasEffectDescription(effect.desc) and nz(effect.name) then
            wantedNames[effect.name]=true
        end
    end
    if next(wanted)==nil and next(wantedNames)==nil then return end
    local matches, nameMatches={},{}
    local function recordName(name,skill)
        if not wantedNames[name] then return end
        local prev=nameMatches[name]
        if prev==nil then nameMatches[name]=skill
        elseif prev and prev.id~=skill.id then nameMatches[name]=false end
    end
    local function record(key,skill)
        if key and wanted[key] then
            local prev=matches[key]
            if prev==nil then matches[key]=skill
            elseif prev and prev.id~=skill.id then matches[key]=false end
        end
    end
    -- Build a temporary lookup only when there are unresolved descriptions.
    for _,typeName in ipairs({"SKILL_TYPE_CLASS","SKILL_TYPE_WEAPON","SKILL_TYPE_ARMOR",
        "SKILL_TYPE_WORLD","SKILL_TYPE_GUILD","SKILL_TYPE_AVA","SKILL_TYPE_RACIAL","SKILL_TYPE_TRADESKILL"}) do
        local t=_G[typeName]
        if t~=nil then
            for line=1,(safe(GetNumSkillLines,t) or 0) do
                local _,_,active=safe(GetSkillLineDynamicInfo,t,line)
                if active then
                    for index=1,(safe(GetNumSkillAbilities,t,line) or 0) do
                        local skill=learnedSkill(t,line,index)
                        if skill then
                            record(skill.key,skill)
                            recordName(skill.name,skill)
                            recordName(skill.currentName,skill)
                        end
                    end
                end
            end
        end
    end
    for key,effects in pairs(wanted) do
        local desc=skillDescription(matches[key])
        if desc then
            for _,effect in ipairs(effects) do effect.desc=desc end
        end
    end
    -- Name-only fallback is restricted to unique purchased passive skills.
    -- Active skills also count toward ambiguity, but cannot supply this fallback.
    for _,effect in ipairs(missing) do
        if not hasEffectDescription(effect.desc) then
            local skill=nameMatches[effect.name]
            if skill and skill.passive then effect.desc=skillDescription(skill) end
        end
    end
end
-- Mastery timers can use a different icon/ID from the purchased passive.
-- Only accept an exact, unique localized name among captured active mastery.
local function resolveMasteryEffectDescriptions(missing, mastery)
    for _,effect in ipairs(missing) do
        if not hasEffectDescription(effect.desc) then
            local match,ambiguous
            for _,skill in ipairs(mastery or {}) do
                if nz(skill.name) and skill.name==effect.name then
                    if match then ambiguous=true; break end
                    match=skill
                end
            end
            if match and not ambiguous and hasEffectDescription(match.desc) then
                effect.desc=match.desc
            end
        end
    end
end
local function collectEffects(s)
    local artificial={}
    if type(ZO_GetNextActiveArtificialEffectIdIter)=="function" then
        for id in ZO_GetNextActiveArtificialEffectIdIter do
            local name,icon,_,order,start,finish=safe(GetArtificialEffectInfo,id)
            if nz(name) then
                artificial[#artificial+1]={kind="effect",name=format(name),icon=icon,order=order or 0,
                    timed=type(start)=="number" and type(finish)=="number" and finish>start,
                    startedAt=type(start)=="number" and start or 0,
                    originalOrder=#artificial+1,desc=safe(GetArtificialEffectTooltipText,id)}
            end
        end
        table.sort(artificial,function(a,b)
            if a.order~=b.order then return a.order<b.order end
            return a.originalOrder<b.originalOrder
        end)
    end
    for _,a in ipairs(artificial) do s.effects[#s.effects+1]=a end
    local mundus={}
    local missing={}
    if type(GetUnitActiveMundusStoneBuffIndices)=="function" then
        local ok,indices=pcall(function() return {GetUnitActiveMundusStoneBuffIndices("player")} end)
        if ok then for _,i in ipairs(indices) do mundus[i]=true end end
    end
    for i=1,(safe(GetNumBuffs,"player") or 0) do
        local name,start,finish,slot,stacks,icon,_,_,_,_,ability=safe(GetUnitBuffInfo,"player",i)
        if nz(name) and slot and slot>0 then
            local a={kind="effect",name=format(name),icon=icon,id=ability,
                timed=type(start)=="number" and type(finish)=="number" and finish>start,
                startedAt=type(start)=="number" and start or 0,desc=safe(GetAbilityEffectDescription,slot)}
            if not hasEffectDescription(a.desc) and validSkillIndex(ability) then
                a.desc=safe(GetAbilityDescription,ability,nil,"player")
            end
            if not hasEffectDescription(a.desc) then
                a.desc=nil
                missing[#missing+1]=a
            end
            s.effects[#s.effects+1]=a
            if mundus[i] then
                s.mundus[#s.mundus+1]=a.name
                -- The native character sheet uses the ability's derived-stat list.
                -- Do not infer affected stats from translated boon names.
                if type(ability)=="number" and ability>0 then
                    local count=safe(GetAbilityNumDerivedStats,ability)
                    if type(count)=="number" then
                        for j=1,count do
                            local stat=safe(GetAbilityDerivedStatAndEffectByIndex,ability,j)
                            if type(stat)=="number" then s.mundusStats[stat]=true end
                        end
                    end
                end
            end
            if string.find(a.name,"吸血鬼",1,true) and string.find(a.name,"ステージ",1,true) then s.curse=a.name end
            if string.find(string.lower(a.name),"vampire stage",1,true) then s.curse=a.name end
        end
    end
    resolveEffectSkillDescriptions(missing)
    resolveMasteryEffectDescriptions(missing,s.mastery)
    -- Timed effects first, newest activation first. Preserve the original
    -- artificial-effect / normal-buff order for permanent effects and ties.
    for i,a in ipairs(s.effects) do a.originalOrder=i end
    table.sort(s.effects,function(a,b)
        if a.timed~=b.timed then return a.timed end
        if a.timed and a.startedAt~=b.startedAt then return a.startedAt>b.startedAt end
        return a.originalOrder<b.originalOrder
    end)
    if not nz(s.curse) then
        local curse=safe(GetPlayerCurseType)
        if curse and curse~=CURSE_TYPE_NONE then
            s.curse=loc("SI_CURSETYPE", "", curse)
        end
    end
end
-- Use the captured equipment and champion data, without extra game queries.
local function resolveEquipmentChampionEffects(s)
    local candidates={}
    local function add(name,desc)
        if not nz(name) or not hasEffectDescription(desc) then return end
        local old=candidates[name]
        if old==nil then candidates[name]=desc
        elseif old~=desc then candidates[name]=false end
    end
    local seen={}
    for _,item in ipairs(s.gear) do
        local info=item.setInfo
        if info and not seen[info] then
            seen[info]=true
            local part=s.activeBar==1 and "front" or s.activeBar==2 and "back" or nil
            local best,descs=0,{}
            for _,b in ipairs(info.bonuses) do
                local base=b.perfected and info.pshared or info.shared
                local count=base+(part and (info[(b.perfected and "p" or "")..part] or 0) or 0)
                if count>=b.need and not b.perfected and hasEffectDescription(b.desc) then
                    if b.need>best then best=b.need; descs={} end
                    if b.need==best then descs[b.desc]=true end
                end
            end
            for desc in pairs(descs) do add(info.name,desc) end
        end
    end
    for _,group in ipairs(s.cp) do
        for _,list in ipairs({group.items,group.passives}) do
            for _,a in ipairs(list) do
                if not a.empty then add(a.name,a.desc) end
            end
        end
    end
    for _,effect in ipairs(s.effects) do
        if not hasEffectDescription(effect.desc) then
            local desc=candidates[effect.name]
            if desc then effect.desc=desc end
            if not hasEffectDescription(effect.desc) and validSkillIndex(effect.id) then
                local crafted=safe(GetAbilityCraftedAbilityId,effect.id)
                if validSkillIndex(crafted) then
                    local text=craftedDescription(crafted)
                    if hasEffectDescription(text) then effect.desc=text end
                end
            end
        end
    end
end
local function getStat(key, fallback)
    local id=key and _G[key]
    if id==nil then return "", "" end
    local value=safe(GetPlayerStat,id,STAT_BONUS_OPTION_APPLY_BONUS)
    local name=loc("SI_DERIVEDSTATS",fallback,id)
    if value==nil then return name,"—" end
    if id==STAT_SPELL_CRITICAL or id==STAT_CRITICAL_STRIKE then
        return name,percent(safe(GetCriticalStrikeChance,value))
    end
    return name,tostring(value)
end
local function collectStats(s)
    for _,d in ipairs(statDefs) do
        local a,b=getStat(d[1],d[4]); local c,e=getStat(d[2],d[5])
        s.stats[#s.stats+1]={a,b,c,e,color=d[3],leftType=_G[d[1]],rightType=d[2] and _G[d[2]]}
    end
    s.attributes={safe(GetAttributeSpentPoints,ATTRIBUTE_MAGICKA) or 0,
        safe(GetAttributeSpentPoints,ATTRIBUTE_HEALTH) or 0,safe(GetAttributeSpentPoints,ATTRIBUTE_STAMINA) or 0}
    for category=1,(safe(GetNumAdvancedStatCategories) or 0) do
        local id=safe(GetAdvancedStatsCategoryId,category)
        if id then
            local _,n=safe(GetAdvancedStatCategoryInfo,id)
            for i=1,(n or 0) do
                local typ,name=safe(GetAdvancedStatInfo,id,i)
                if typ and nz(name) then
                    local fmt,flat,pct=safe(GetAdvancedStatValue,typ)
                    local v="—"
                    if fmt==ADVANCED_STAT_DISPLAY_FORMAT_FLAT then v=str(flat)
                    elseif fmt==ADVANCED_STAT_DISPLAY_FORMAT_PERCENT or fmt==ADVANCED_STAT_DISPLAY_FORMAT_FLAT_OR_PERCENT then v=percent(pct)
                    elseif fmt==ADVANCED_STAT_DISPLAY_FORMAT_FLAT_AND_PERCENT then v=str(flat).." / "..percent(pct)
                    elseif flat~=nil then v=str(flat) elseif pct~=nil then v=percent(pct) end
                    s.advanced[#s.advanced+1]={name=format(name),value=v,category=category,statType=typ}
                end
            end
        end
    end
end
function R:Capture()
    local s={gear={},sets={},skills={{},{}},cp={},classLines={},mastery={},mundus={},mundusStats={},effects={},stats={},advanced={},attributes={0,0,0}}
    s.name=format(safe(GetUnitName,"player")); s.race=format(safe(GetUnitRace,"player")); s.class=format(safe(GetUnitClass,"player"))
    s.level=safe(GetUnitLevel,"player") or 0; s.champion=safe(GetUnitChampionPoints,"player") or 0
    local bar=safe(GetActiveHotbarCategory)
    s.activeBar=bar==HOTBAR_CATEGORY_PRIMARY and 1 or bar==HOTBAR_CATEGORY_BACKUP and 2 or 0
    -- Capture all data once, before making any layout or tooltip.
    for _,task in ipairs({{L("能力","Stats"),collectStats},{L("クラス","Class"),collectClass},{"効果",collectEffects},{L("装備","Equipment"),collectGear},{L("スキル","Skills"),collectSkills},{"CP",collectCP}}) do
        local ok,err=pcall(task[2],s); if not ok then report(task[1],err) end
    end
    local ok,err=pcall(resolveEquipmentChampionEffects,s)
    if not ok then report("Effect descriptions",err) end
    self.snapshot=s
end

-- Reusable lightweight controls. No screens or controls allocated until first open.
local wm=WINDOW_MANAGER
local function rgba(ctrl,color) ctrl:SetColor(unpack(color)) end
local function anchor(ctrl,parent,x,y,w,h)
    ctrl:ClearAnchors(); ctrl:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y); ctrl:SetDimensions(w,h)
end
-- Reuse built-in console fonts, rather than allocating many new sizes.
local function font(size)
    if size<=18 then return "ZoFontGamepad18"
    elseif size<=20 then return "ZoFontGamepad20"
    elseif size<=23 then return "ZoFontGamepad22"
    elseif size<=26 then return "ZoFontGamepad25"
    elseif size<=30 then return "ZoFontGamepad27"
    else return "ZoFontGamepad34" end
end
function R:Control(kind)
    local pool=self.pools[kind]
    pool.used=pool.used+1
    local c=pool.items[pool.used]
    if not c then
        c=wm:CreateControl(nil,self.canvas,kind); pool.items[pool.used]=c
    end
    c:SetHidden(false)
    return c
end
function R:ResetPool()
    for _,pool in pairs(self.pools) do
        for i=1,pool.used do pool.items[i]:SetHidden(true) end
        pool.used=0
    end
end
function R:Text(x,y,w,h,value,size,color,align,lines)
    local c=self:Control(CT_LABEL)
    anchor(c,self.canvas,x,y,w,h)
    c:SetFont(font(size)); c:SetDrawLayer(DL_CONTROLS); c:SetText(str(value)); rgba(c,color or C.white)
    c:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT); c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    c:SetMaxLineCount(lines or 1); c:SetWrapMode(lines and lines>1 and TEXT_WRAP_MODE_TRUNCATE or TEXT_WRAP_MODE_ELLIPSIS)
    return c
end
-- Native label measurement only; no standard tooltip objects or style tables.
function R:Measure(value,w,size,lines)
    if not self.measureLabel then
        self.measureLabel=wm:CreateControl(nil,self.canvas,CT_LABEL)
        self.measureLabel:SetHidden(true)
    end
    local c=self.measureLabel
    anchor(c,self.canvas,0,0,w,1600)
    c:SetFont(font(size)); c:SetMaxLineCount(lines or 50)
    c:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE); c:SetText(str(value))
    return math.max(size,tonumber(safe(c.GetTextHeight,c)) or size)
end
function R:MeasureTextWidth(value,size)
    if not self.measureLabel then
        self.measureLabel=wm:CreateControl(nil,self.canvas,CT_LABEL)
        self.measureLabel:SetHidden(true)
    end
    local c=self.measureLabel
    anchor(c,self.canvas,0,0,4096,128)
    c:SetFont(font(size)); c:SetMaxLineCount(1)
    c:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE); c:SetText(str(value))
    return tonumber(safe(c.GetTextWidth,c))
end
-- Separate the slash without changing the digits' font. Keep any intentional spaces.
local function ratioParts(value)
    local l,r=str(value):match("^([^/]+)/([^/]+)$")
    if not l then return nil end
    local before=l:match("%s$") and 4 or 0
    local after=r:match("^%s") and 4 or 0
    return l:gsub("%s+$",""),r:gsub("^%s+",""),before,after
end
-- Tight advances calibrated for the PS5 condensed numeral font.
-- Extra control width prevents clipping without widening the visible spacing.
function R:CompactRatioMetrics(left,right)
    local lw,rw=#left*9,#right*9
    local slashW=6
    if not japanese then
        -- Measure real glyph advances instead of applying the Japanese
        -- fixed pitch. Leave a little clearance on both sides of the slash.
        local function advance(value,size,fallback)
            local actual=self:MeasureTextWidth(value,size)
            return math.ceil(actual and actual>0 and actual or fallback)+2
        end
        lw=advance(left,numberSize,#left*10)
        slashW=advance("/",slashSize,7)
        rw=advance(right,numberSize,#right*10)
    end
    return {left=left,right=right,lw=lw,rw=rw,slashW=slashW,countW=lw+slashW+rw}
end
function R:DrawCompactRatio(x,y,h,prefix,color)
    local extra=japanese and 8 or 0
    self:Text(x,y,prefix.lw+extra,h,prefix.left,numberSize,color,TEXT_ALIGN_LEFT,1)
    self:Text(x+prefix.lw,y,prefix.slashW+extra,h,"/",slashSize,color,TEXT_ALIGN_LEFT,1)
    self:Text(x+prefix.lw+prefix.slashW,y,prefix.rw+extra,h,prefix.right,numberSize,color,TEXT_ALIGN_LEFT,1)
end
function R:RatioMetrics(value)
    local l,r,before,after=ratioParts(value)
    if not l then return nil end
    local function width(v,size,fallback)
        local actual=self:MeasureTextWidth(v,size)
        return math.ceil(actual and actual>0 and actual or fallback)+(japanese and 2 or 1)
    end
    -- Native English glyphs are narrow; keep a small but consistent visual gap.
    if not japanese then before=before>0 and 1 or 0; after=after>0 and 1 or 0 end
    local lw,sw,rw=width(l,numberSize,#l*(japanese and 9 or 8)),width("/",slashSize,japanese and 6 or 5),width(r,numberSize,#r*(japanese and 9 or 8))
    return {l=l,r=r,lw=lw,sw=sw,rw=rw,before=before,after=after,w=lw+sw+rw+before+after}
end
function R:DrawRatio(x,y,w,h,value,align,metrics,color)
    color=color or C.white
    local m=metrics or self:RatioMetrics(value)
    if not m or m.w>w then
        self:Text(x,y,w,h,value,numberSize,color,align,1)
        return
    end
    local left=align==TEXT_ALIGN_RIGHT and x+w-m.w or x
    self:Text(left,y,m.lw,h,m.l,numberSize,color,TEXT_ALIGN_LEFT,1)
    self:Text(left+m.lw+m.before,y,m.sw,h,"/",slashSize,color,TEXT_ALIGN_CENTER,1)
    self:Text(left+m.lw+m.before+m.sw+m.after,y,m.rw,h,m.r,numberSize,color,TEXT_ALIGN_RIGHT,1)
end
function R:Rect(x,y,w,h,color)
    self.drawOrder=(self.drawOrder or 0)+1
    if not self.backdropFailed then
        local t
        local ok,err=pcall(function()
            t=self:Control(CT_BACKDROP); anchor(t,self.canvas,x,y,w,h)
            t:SetDrawLayer(DL_BACKGROUND); t:SetDrawLevel(self.drawOrder)
            t:SetCenterColor(unpack(color)); t:SetEdgeColor(0,0,0,0)
        end)
        if ok then return t end
        if t then t:SetHidden(true) end
        self.backdropFailed=true; report("背景",err)
    end
    local t=self:Control(CT_TEXTURE); anchor(t,self.canvas,x,y,w,h); t:SetDrawLayer(DL_BACKGROUND); t:SetDrawLevel(self.drawOrder); t:SetTexture("EsoUI/Art/Miscellaneous/white.dds"); rgba(t,color); return t
end
function R:Texture(x,y,w,h,path)
    if not nz(path) then return end
    local t=self:Control(CT_TEXTURE)
    anchor(t,self.canvas,x,y,w,h)
    t:SetDrawLayer(DL_CONTROLS)
    t:SetTexture(path); rgba(t,{1,1,1,1})
    return t
end
function R:Icon(x,y,size,a,frame)
    if a.kind=="passive" then
        local inner=math.floor(size*32/44+0.5)
        local inset=(size-inner)/2
        self:Texture(x+inset,y+inset,inner,inner,a.icon)
        local ring=self:Texture(x,y,size,size,"EsoUI/Art/Miscellaneous/Gamepad/gp_passiveFrame_44.dds")
        if ring then rgba(ring,C.gray); ring:SetDrawLayer(DL_OVERLAY) end
        return
    end
    self:Rect(x,y,size,size,frame or C.gray)
    self:Rect(x+2,y+2,size-4,size-4,a.kind=="item" and C.gearIcon or C.icon)
    if not a.empty and nz(a.icon) then
        local t=self:Control(CT_TEXTURE); anchor(t,self.canvas,x+2,y+2,size-4,size-4)
        t:SetDrawLayer(DL_BACKGROUND); self.drawOrder=(self.drawOrder or 0)+1; t:SetDrawLevel(self.drawOrder); t:SetTexture(a.icon); rgba(t,{1,1,1,1})
    end
end
function R:Heading(x,y,w,title)
    self:Text(x,y,w,31,title,27,C.gold)
end
function R:AddFocus(col,a,x,y,w,h)
    local list=self.targets[col]
    list[#list+1]={data=a,x=x,y=y,w=w,h=h}
end
local LEFT={x=38,w=620}; local MID={x=683,w=472}; local RIGHT={x=1180,w=702}
local HEADER_Y=66; local BODY_SHIFT=12; local TOP=104; local BOTTOM=1007
-- Native PS5 keybind strip supplies the only bottom boundary.
-- Match the 11 UI-unit gap between the top line and vertical dividers.
local DIVIDER_BOTTOM=983
local SKILL_BOTTOM=988
-- Keep the full effect row and focus border above the scroll cue and
-- the native keybind strip (upper boundary near y=994).
local EFFECT_BOTTOM=984
local ARROW_BOTTOM=986
local ARROW_WIDTH,ARROW_HEIGHT=18,6
function R:DrawGear(s)
    local x,w=LEFT.x,LEFT.w
    self:Heading(x,HEADER_Y,w,L("装備","Equipment"))
    local y=TOP
    local rows={}
    local weightW=0
    if not japanese then
        -- One shared column width, even for different H/M/L glyph advances.
        for _,letter in ipairs({"H","M","L"}) do
            weightW=math.max(weightW,self:MeasureTextWidth(letter,17) or 0)
        end
        weightW=math.ceil(math.max(weightW,8))+6
    end
    local total=15+3*20
    for i,a in ipairs(s.gear) do
        local name=self:Text(x+115,0,w-120,64,a.name,25,a.color,TEXT_ALIGN_LEFT,2)
        local nh=math.max(25,math.min(50,name:GetTextHeight()))
        local rh=math.max(49,nh+20)
        rows[i]={name=name,nh=nh,rh=rh}
        total=total+rh
    end
    local excess=math.max(0,total-(BOTTOM-TOP))
    for i,a in ipairs(s.gear) do
        if i==4 or i==7 or i==14 then y=y+5 end
        local section=({[1]=L("武器","Weapons"),[7]=L("防具","Armor"),[14]=L("アクセサリー","Accessories")})[i]
        if section then
            self:Text(x,y,w,20,section,21,C.gold)
            y=y+20
        end
        local row=rows[i]
        local rowH=row.rh
        if excess>0 and rowH>49 then
            local cut=math.min(excess,rowH-49); rowH=rowH-cut; excess=excess-cut
            if cut>0 then row.name:SetFont(font(20)) end
        end
        self:Text(x,y,60,rowH,a.label,18,C.muted,TEXT_ALIGN_RIGHT)
        self:Icon(x+65,y+math.floor((rowH-40)/2),40,a,a.active and C.gold or C.gray)
        local nameH=math.min(rowH-18,row.nh)
        anchor(row.name,self.canvas,x+115,y,w-120,nameH)
        if not japanese and a.weight then
            self:Text(x+115,y+nameH,weightW-4,rowH-nameH,a.weight,17,C.muted)
            self:Text(x+115+weightW,y+nameH,w-120-weightW,rowH-nameH,a.sub,17,C.muted)
        else
            self:Text(x+115,y+nameH,w-120,rowH-nameH,a.sub,17,C.muted)
        end
        self:AddFocus(1,a,x,y,w,rowH)
        y=y+rowH
    end
end
function R:DrawSkills(s)
    local x,w=MID.x,MID.w
    self:Heading(x,HEADER_Y,w,L("スキル","Skills"))
    local y=TOP
    local rows={{},{}}
    local total=0
    for i,bar in ipairs(s.skills) do
        for j,a in ipairs(bar) do
            local name=self:Text(x+54,0,w-134,56,a.name,25,C.white,TEXT_ALIGN_LEFT,2)
            local rh=math.max(42,math.min(56,name:GetTextHeight()+7))
            rows[i][j]={name=name,h=rh}
            total=total+rh
        end
    end
    -- Match normal skill spacing, using compact class rows only when required.
    local fixedBase=58+30+6+13+32+10+32
    local classRow=math.max(31,math.min(42,math.floor((SKILL_BOTTOM-TOP-fixedBase-total)/5)))
    local fixed=fixedBase+classRow*5
    local excess=math.max(0,total+fixed-(SKILL_BOTTOM-TOP))
    for i,bar in ipairs(s.skills) do
        self:Text(x,y,w,26,loc("SI_HOTBARCATEGORY",i==1 and L("主要武器","Primary") or L("予備武器","Backup"),i==1 and HOTBAR_CATEGORY_PRIMARY or HOTBAR_CATEGORY_BACKUP),21,C.muted)
        y=y+29
        for j,a in ipairs(bar) do
            local row=rows[i][j]
            local rh=row.h
            if excess>0 and rh>42 then
                local cut=math.min(excess,rh-42)
                rh=rh-cut; excess=excess-cut
                row.name:SetFont(font(20))
            end
            anchor(row.name,self.canvas,x+54,y,w-134,rh)
            self:Icon(x,y+3,36,a,C.gray)
            self:Text(x+w-76,y,74,rh,a.binding,20,C.white,TEXT_ALIGN_RIGHT)
            self:AddFocus(2,a,x,y,w,rh)
            y=y+rh
        end
        y=y+15
    end
    y=y+6
    self:Rect(x,y,w,1,C.line); y=y+13
    self:Heading(x,y,w,L("クラス","Class")); y=y+32
    for i=1,3 do
        local a=s.classLines[i]
        if a then
            self:Texture(x,y+math.floor((classRow-27)/2),27,27,a.icon)
            self:Text(x+36,y,w-36,classRow,tostring(a.rank).."  "..a.name,25,C.white)
        end
        y=y+classRow
    end
    y=y+10
    self:Heading(x,y,w,L("クラスマスタリー","Class Mastery")); y=y+32
    for i=1,2 do
        local a=s.mastery[i]
        if a then
            self:Texture(x,y+math.floor((classRow-27)/2),27,27,a.icon)
            self:Text(x+36,y,w-36,classRow,a.name,25,C.white)
            -- Mastery is overview-only; its detail is in the passive list.
        end
        y=y+classRow
    end
end
local function advancedRows(stats)
    local rows,section={},1
    local function is(a,key)
        local typ=_G["ADVANCED_STAT_DISPLAY_TYPE_"..key]
        return typ~=nil and a.statType==typ
    end
    local function contains(a,term)
        return a and string.find(a.name,term,1,true)~=nil
    end
    for i,a in ipairs(stats) do
        local prev=stats[i-1]
        local nextSection=section
        if section==1 and (is(a,"CRITICAL_DAMAGE") or (contains(a,"クリティカルダメージ") or contains(a,"Critical Damage"))
                or (prev and is(prev,"POISON_RESIST"))) then
            nextSection=2
        end
        if nextSection<=2 and (is(a,"COIN_BONUS") or (contains(a,"ゴールド") or contains(a,"Gold"))) then
            nextSection=3
        end
        local row=rows[#rows]
        if not row or #row.items==2 or nextSection~=section then
            row={items={},gap=nextSection~=section and #rows>0 and 28 or 0}
            rows[#rows+1]=row
        end
        section=nextSection
        row.items[#row.items+1]=a
    end
    return rows
end
local function statRowHeight(rows)
    return math.max(29,math.min(39,math.floor((BOTTOM-TOP-56)/math.max(1,#rows))))
end
function R:DrawStatValue(s,stat,x,y,w,h,value)
    local label=self:Text(x,y,w,h,value,numberSize,C.white,TEXT_ALIGN_RIGHT)
    if not stat or not s.mundusStats[stat] or not nz(value) or value=="—" then return end
    local icon=type(ZO_STAT_MUNDUS_ICONS)=="table" and ZO_STAT_MUNDUS_ICONS[MUNDUS_STONE_INVALID]
    if not nz(icon) then return end
    local width=safe(label.GetTextWidth,label)
    if type(width)=="number" and width>0 and width+18<=w then
        -- A separate label preserves the original texture baseline while
        -- shifting only the glyph upward. The number keeps its right anchor.
        self:Text(x+w-width-24,y-1,24,h,"|t18:18:"..icon.."|t",25,C.white,TEXT_ALIGN_RIGHT)
    else
        -- If measuring is unavailable, keep the correctly aligned inline value.
        label:SetText(safe(zo_iconTextFormatNoSpace,icon,18,18,value,true) or
            ("|t18:18:"..icon.."|t"..value))
    end
end
function R:DrawStats(s)
    local x,w=RIGHT.x,RIGHT.w
    self:Heading(x,HEADER_Y,w,L("能力","Stats"))
    local attrs={L("マジカ","Magicka"),L("体力","Health"),L("スタミナ","Stamina")}
    local icons={
        "/esoui/art/characterwindow/Gamepad/gp_characterSheet_magickaIcon.dds",
        "/esoui/art/characterwindow/Gamepad/gp_characterSheet_healthIcon.dds",
        "/esoui/art/characterwindow/Gamepad/gp_characterSheet_staminaIcon.dds",
    }
    for i=1,3 do
        local xx=x+(i-1)*w/3
        local labelW=i==3 and 82 or (i==1 and 62 or 42)
        local valueW=24
        if not japanese then
            local measured=self:MeasureTextWidth(attrs[i],22)
            local value=self:MeasureTextWidth(str(s.attributes[i]),22)
            if value and value>0 then valueW=math.ceil(value)+2 end
            -- Do not inherit the Japanese minimum widths: they cause
            -- uneven blank space between English names and their values.
            local fallback=({51,42,51})[i]
            labelW=math.min(w/3-41-valueW,math.ceil(measured and measured>0 and measured or fallback)+2)
        end
        local groupW=32+5+labelW+4+valueW
        local start=xx+(w/3-groupW)/2
        self:Texture(start,92+BODY_SHIFT,32,32,icons[i])
        self:Text(start+37,90+BODY_SHIFT,labelW,36,attrs[i],22,C.muted)
        self:Text(start+37+labelW+4,90+BODY_SHIFT,valueW,36,s.attributes[i],japanese and 26 or 22,C.white,TEXT_ALIGN_LEFT)
    end
    local setRows={}
    local cellW=w/3
    -- Each digit uses the normal stat font. A smaller slash is its own label.
    -- Use tight advances calibrated against the actual PS5 condensed numerals;
    -- extra control width protects the glyph without adding blank layout space.
    local prefixes={}
    for i,entry in ipairs(s.sets) do
        local left,right=str(entry.current),str(entry.max)
        local prefix=self:CompactRatioMetrics(left,right)
        prefix.nameW=cellW-12-prefix.countW-7
        prefixes[i]=prefix
    end
    -- Measure each row's content, then use ONE center-to-center pitch.
    -- A single wrapped name must not make only one inter-row gap wider.
    for i,entry in ipairs(s.sets) do
        local group=math.floor((i-1)/3)+1
        local h=math.max(25,math.ceil(self:Measure(entry.name,prefixes[i].nameW,22,2)))+4
        setRows[group]=math.max(setRows[group] or 32,h)
    end
    if #setRows==0 then setRows[1]=32 end
    local setPitch=32
    for i=2,#setRows do
        setPitch=math.max(setPitch,math.ceil((setRows[i-1]+setRows[i])/2))
    end
    local gridHeight=setRows[1]/2+(#setRows-1)*setPitch+setRows[#setRows]/2
    local mundusRows=math.max(1,#s.mundus)
    local mundusHeight=32+mundusRows*32
    local rowH=statRowHeight(advancedRows(s.advanced))
    -- Keep the lower sections available even with several wrapped names.
    -- The same pitch is reused by Advanced Stats for this snapshot.
    rowH=math.max(29,math.min(rowH,math.floor((SKILL_BOTTOM-354-gridHeight-25-mundusHeight)/11)))
    s.statRowH=rowH
    local attrCenter=90+BODY_SHIFT+18
    local attrLine=130+BODY_SHIFT
    self:Rect(x,attrLine,w,1,C.line)
    -- Equal center-to-divider spacing above and below the attribute separator.
    local y=attrLine+(attrLine-attrCenter)-rowH/2
    for i,a in ipairs(s.stats) do
        if i==4 or i==7 then y=y+14 end
        self:Text(x,y,246,rowH,a[1],22,C.muted)
        self:DrawStatValue(s,a.leftType,x+232,y,90,rowH,a[2])
        self:Text(x+366,y,238,rowH,a[3],22,C.muted)
        self:DrawStatValue(s,a.rightType,x+590,y,96,rowH,a[4])
        y=y+rowH
    end
    -- The last stat's center-to-divider distance matches the attributes above.
    y=y+(attrLine-attrCenter)-rowH/2
    self:Rect(x,y,w,1,C.line); y=y+13
    self:Heading(x,y,w,L("チャンピオン","Champion")); y=y+40
    local groupW=w/3
    local cpStep=rowH
    for idx,group in ipairs(s.cp) do
        local xx=x+(idx-1)*groupW
        self:Text(xx,y,groupW-8,28,group.name,21,group.color)
        for j,a in ipairs(group.items) do
            local yy=y+32+(j-1)*cpStep
            self:Icon(xx,yy+math.floor((cpStep-28)/2),28,a,group.color)
            local nameW=groupW-43
            local size=22
            -- GetStringWidth is in scaled native-layout units; the column is
            -- in UI units. Measure the full name on a wide hidden label instead.
            for _,smaller in ipairs({20,18}) do
                local actual=self:MeasureTextWidth(a.name,size)
                if type(actual)~="number" or actual<=nameW then break end
                size=smaller
            end
            self:Text(xx+35,yy,nameW,cpStep,a.name,size,C.white,TEXT_ALIGN_LEFT,1)
        end
    end
    y=y+32+4*cpStep+10
    self:Rect(x,y,w,1,C.line); y=y+13
    local count=#s.sets
    local setHeadingY=y
    self:Heading(x,y,w,L("装備セット","Item Sets"))
    y=y+32
    local limit=0
    local setCenter=y+setRows[1]/2
    local gridEnd=y+setRows[1]
    for row,h in ipairs(setRows) do
        local center=setCenter+(row-1)*setPitch
        local top=center-h/2
        if top+h+25+mundusHeight>SKILL_BOTTOM then break end
        for col=1,3 do
            local i=(row-1)*3+col
            if i<=count then
                local entry=s.sets[i]
                local xx=x+(col-1)*cellW
                local prefix=prefixes[i]
                self:DrawCompactRatio(xx,top,h,prefix,C.muted)
                self:Text(xx+prefix.countW+7,top,prefix.nameW,h,entry.name,22,C.white,TEXT_ALIGN_LEFT,2)
                limit=i
            end
        end
        gridEnd=top+h
    end
    y=gridEnd
    if limit<count then
        self:Text(x,setHeadingY,w,31,"+"..(count-limit),18,C.muted,TEXT_ALIGN_RIGHT)
    end
    y=y+12
    self:Rect(x,y,w,1,C.line); y=y+13
    self:Heading(x,y,w/2-12,L("ムンダス","Mundus"))
    self:Heading(x+w/2,y,w/2,L("呪い","Curse"))
    y=y+32
    for i,name in ipairs(s.mundus) do
        self:Text(x,y+(i-1)*32,w/2-12,32,name,25,C.white)
    end
    self:Text(x+w/2,y,w/2,32,s.curse,25,C.white)
end
function R:DrawAdvanced(s)
    local x,w=RIGHT.x,RIGHT.w
    self:Heading(x,HEADER_Y,w,L("高度なスタッツ","Advanced Stats"))
    local rows=advancedRows(s.advanced)
    -- Match the normal stat and champion row rhythm.
    local rowH=s.statRowH or statRowHeight(rows)
    local total=0
    for _,row in ipairs(rows) do total=total+rowH+row.gap end
    local maxEnd=BOTTOM
    self.advMax=0
    if total>BOTTOM-TOP then
        maxEnd=BOTTOM-28
        local h,first=0,#rows
        for i=#rows,1,-1 do
            local need=rowH+(i<#rows and rows[i+1].gap or 0)
            if h+need>maxEnd-TOP then break end
            h=h+need; first=i
        end
        self.advMax=math.max(0,first-1)
    end
    self.advOffset=math.max(0,math.min(self.advOffset or 0,self.advMax))
    local first=1+self.advOffset
    local yy=TOP
    for i=first,#rows do
        local row=rows[i]
        if i>first then yy=yy+row.gap end
        if yy+rowH>maxEnd then break end
        for j,a in ipairs(row.items) do
            local xx=x+(j-1)*366
            local colW=j==1 and 322 or 320
            -- Compact numeric fields based on their characters, not a fixed
            -- large reserve. Keep the common right edge and the stat font.
            -- The console's condensed numeric glyphs are about 9px wide.
            local m=self:RatioMetrics(a.value)
            local valW=math.max(38,math.min(180,#str(a.value)*10+7),m and math.min(180,m.w) or 0)
            self:Text(xx,yy,colW-valW-4,rowH,a.name,22,C.muted,TEXT_ALIGN_LEFT,2)
            if m then
                self:DrawRatio(xx+colW-valW,yy,valW,rowH,a.value,TEXT_ALIGN_RIGHT,m)
            else
                self:Text(xx+colW-valW,yy,valW,rowH,a.value,numberSize,C.white,TEXT_ALIGN_RIGHT,2)
            end
        end
        yy=yy+rowH
    end
    if self.advMax>0 then
        self:Text(x,BOTTOM-25,w,25,L("右スティック  スクロール","Right Stick  Scroll"),17,C.muted,TEXT_ALIGN_RIGHT)
    end
end
function R:IsMiddleList()
    return self.effectsOn or self.championOn or self.passivesOn
end
function R:MiddleListTop()
    -- Effects align with the first weapon row. Champion has a small gap
    -- beneath its discipline selector for the optional upward cue.
    return self.championOn and TOP+52 or TOP+20
end
function R:DrawListArrow(up,y)
    -- A flattened isosceles triangle in UI units; no custom texture or font.
    -- Six pooled horizontal strips preserve both the size and symmetry.
    local cx=MID.x+MID.w/2
    for i=1,ARROW_HEIGHT do
        local step=up and i or ARROW_HEIGHT+1-i
        local w=ARROW_WIDTH*step/ARROW_HEIGHT
        self:Rect(cx-w/2,y+i-1,w,1,C.muted)
    end
end
function R:MakeMiddleList(s)
    local list={}
    if self.championOn then
        local group=s.cp[self.championPage]
        if group then
            local function section(items,title)
                local started=false
                for _,a in ipairs(items) do
                    if not a.empty then
                        if not started then
                            list[#list+1]={heading=title,color=group.color,h=27}
                            started=true
                        end
                        list[#list+1]={data=a,h=42}
                    end
                end
            end
            section(group.items,L("セット中","Slotted"))
            section(group.passives,L("常時有効","Active Passives"))
        end
    elseif self.passivesOn then
        for _,group in ipairs(s.passives or {}) do
            list[#list+1]={heading=group.name,color=C.gold,h=27}
            for _,a in ipairs(group.items) do list[#list+1]={data=a,h=43} end
        end
    elseif self.effectsOn then
        for _,a in ipairs(s.effects) do list[#list+1]={data=a,h=43} end
    end
    self.listRows=list
    self.listItems={}
    for i,r in ipairs(list) do if r.data then self.listItems[#self.listItems+1]=i end end
end
function R:DrawMiddleList(s)
    local x,w=MID.x,MID.w
    self:Heading(x,HEADER_Y,w,self.championOn and L("チャンピオン","Champion") or self.passivesOn and L("パッシブスキル","Passive Skills") or L("有効な効果","Active Effects"))
    if self.championOn then
        local tabW=(w-42)/3
        self:Text(x,TOP,18,30,"‹",25,C.muted,TEXT_ALIGN_CENTER)
        self:Text(x+w-18,TOP,18,30,"›",25,C.muted,TEXT_ALIGN_CENTER)
        for i,group in ipairs(s.cp) do
            local xx=x+21+(i-1)*tabW
            local selected=i==self.championPage
            self:Text(xx,TOP,tabW,30,group.name,22,selected and group.color or C.muted,TEXT_ALIGN_CENTER)
            if selected then self:Rect(xx+12,TOP+31,tabW-24,2,group.color) end
        end
    end
    local y=self:MiddleListTop()
    if #self.listItems==0 then
        self:Text(x,y,w,43,self.championOn and L("有効なチャンピオンなし","No active Champion skills") or self.passivesOn and L("習得済みパッシブなし","No learned passive skills") or L("有効な効果なし","No active effects"),22,C.muted)
        return
    end
    local first=self.listOffset or 1
    local last=first-1
    for i=first,#self.listRows do
        local r=self.listRows[i]; if y+r.h>EFFECT_BOTTOM then break end
        if r.heading then
            self:Text(x,y,w,r.h,r.heading,22,r.color)
        else
            local a=r.data
            if a.kind=="passive" then self:Icon(x,y+3,36,a)
            else self:Icon(x,y+4,32,a,a.kind=="cp" and a.color or C.gray) end
            local points=(a.kind=="cp" or a.kind=="passive") and cpPointText(a)
            local pointW=points and 90 or 0
            local nameW=w-43-(points and pointW+8 or 0)
            self:Text(x+42,y,nameW,r.h,a.name,25,a.timed and C.green or C.white,TEXT_ALIGN_LEFT,2)
            if points then
                local left,right=ratioParts(points)
                if left then
                    local prefix=self:CompactRatioMetrics(left,right)
                    self:DrawCompactRatio(x+w-1-prefix.countW,y,r.h,prefix,C.muted)
                else
                    self:Text(x+w-pointW-1,y,pointW,r.h,points,numberSize,C.muted,TEXT_ALIGN_RIGHT,1)
                end
            end
            self:AddFocus(2,a,x,y,w,r.h); self.targets[2][#self.targets[2]].sourceIndex=i
        end
        y=y+r.h
        last=i
    end
    if first>1 then
        local gapTop=self.championOn and TOP+33 or HEADER_Y+31
        local arrowY=math.floor((gapTop+self:MiddleListTop()-ARROW_HEIGHT)/2)
        self:DrawListArrow(true,arrowY)
    end
    if last<#self.listRows then self:DrawListArrow(false,ARROW_BOTTOM) end
end
-- Independent detail band. Data is read via link/ability APIs, not tooltips.
function R:DetailBlocks(a)
    local blocks={}
    local function add(title,body,color)
        if nz(title) or nz(body) then blocks[#blocks+1]={title=title or "",body=body or "",color=color or C.white} end
    end
    if a.kind=="item" then
        local weapon=safe(GetItemLinkWeaponPower,a.link)
        local armor=safe(GetItemLinkArmorRating,a.link,true)
        if type(weapon)=="number" and weapon>0 then add(L("武器ダメージ","Weapon Damage"),str(weapon))
        elseif type(armor)=="number" and armor>0 then add(L("防御力","Armor"),str(armor)) end
        local _,enchant,desc=safe(GetItemLinkEnchantInfo,a.link)
        add(format(enchant),format(desc))
        local trait,traitDesc=safe(GetItemLinkTraitInfo,a.link)
        if trait and trait~=ITEM_TRAIT_TYPE_NONE then add(loc("SI_ITEMTRAITTYPE","",trait),format(traitDesc)) end
        local has,abilityHeader,abilityDesc=safe(GetItemLinkOnUseAbilityInfo,a.link)
        if has then add(format(abilityHeader),format(abilityDesc)) end
        if a.setInfo then
            local info=a.setInfo
            local bar=a.group<=2 and a.group or (self.snapshot.activeBar==2 and 2 or 1)
            local part=bar==2 and "back" or "front"
            local count=info.shared+info[part]
            local perfect=info.pshared+info["p"..part]
            if type(a.setMax)=="number" and a.setMax>0 then count=math.min(count,a.setMax) end
            add((a.setName or info.name).."  ("..count.."/"..str(a.setMax)..")","")
            for _,bonus in ipairs(a.setBonuses or {}) do
                add("",bonus.desc,(bonus.perfected and perfect or not bonus.perfected and count)>=bonus.need and C.white or C.muted)
            end
        end
        local flavor=safe(GetItemLinkFlavorText,a.link)
        if nz(flavor) then add("",format(flavor),C.muted) end
    else
        if a.kind=="skill" and not a.crafted then
            local cost,mechanic=safe(GetAbilityBaseCostInfo,a.id,nil,"player")
            local target=safe(GetAbilityTargetDescription,a.id,nil,"player")
            local _,cast=safe(GetAbilityCastInfo,a.id,nil,"player")
            local duration=safe(GetAbilityDuration,a.id,nil,"player")
            local _,range=safe(GetAbilityRange,a.id,nil,"player")
            local lines={}
            if type(cost)=="number" and cost>0 then
                local actual=mechanic and safe(GetAbilityCost,a.id,mechanic,nil,"player")
                local resource=loc("SI_COMBATMECHANICFLAGS","",mechanic)
                lines[#lines+1]=L("消費  ","Cost  ")..str(actual or cost)..(nz(resource) and "  "..resource or "")
            end
            if nz(target) then lines[#lines+1]=L("対象  ","Target  ")..format(target) end
            if type(cast)=="number" then lines[#lines+1]=L("詠唱時間  ","Cast Time  ")..(cast>0 and str(cast/1000)..L("秒"," sec") or L("即時","Instant")) end
            if type(range)=="number" and range>0 then lines[#lines+1]=L("射程  ","Range  ")..str(range/100).."m" end
            if type(duration)=="number" and duration>0 then lines[#lines+1]=L("持続時間  ","Duration  ")..str(duration/1000)..L("秒"," sec") end
            add("",table.concat(lines,"\n"),C.muted)
        elseif a.kind=="cp" or a.kind=="passive" then
            local points=cpPointText(a)
            if points then add(a.kind=="passive" and L("ランク","Rank") or L("使用ポイント","Points Spent"),points) end
        end
        add("",a.desc or "")
    end
    return blocks
end
-- Extra labels live only under the borrowed movable tooltip's value control.
-- Do not change the native value control's font, anchors, styles, or dimensions.
function R:HideNativePointLabels()
    for _,label in ipairs(self.nativePointLabels or {}) do safe(label.SetHidden,label,true) end
end
function R:ShowNativePointLabels(manager,slot,status,value,compactHeader)
    self:HideNativePointLabels()
    local l,r=ratioParts(value)
    if not l and not (compactHeader and nz(str(value))) then return end
    local ok=pcall(function()
        local container=manager:GetTooltipContainer(slot)
        local parent=container and container.statusLabelValue
        if not parent then return end
        local nativeFont=parent:GetFont()
        local nativeSize=parent:GetFontSize()
        local height=parent:GetFontHeight()
        local available=parent:GetWidth()
        if not nz(nativeFont) or type(height)~="number" or height<=0 or type(available)~="number" or available<=0 then return end
        local smallFont=nativeSize and nativeSize>=40 and "ZoFontGamepad34" or
            nativeSize and nativeSize>=32 and "ZoFontGamepad27" or "ZoFontGamepad22"
        local header=compactHeader and container.statusLabel or nil
        if compactHeader then
            -- Use a middle size between the stock heading (27) and value (42).
            -- Both ordinal skills and the Ultimate use the same value sizing.
            if not header then return end
            nativeFont="ZoFontGamepad34"
            smallFont="ZoFontGamepad27"
        end
        if self.nativePointParent~=parent then
            self.nativePointParent=parent
            self.nativePointLabels={}
        end
        local labels=self.nativePointLabels
        local pieces=l and {l,"/",r} or {str(value)}
        local widths={}
        local total=0
        local compactHeight=height
        for i=1,#pieces do
            local c=labels[i]
            if not c then
                c=wm:CreateControl(nil,parent,CT_LABEL)
                c:SetHidden(true)
                labels[i]=c
            end
            c:SetFont(i==2 and smallFont or nativeFont)
            if compactHeader and i==1 then
                local measured=c:GetFontHeight()
                if type(measured)=="number" and measured>0 then compactHeight=measured end
            end
            c:SetDimensions(available,height+4)
            c:SetText(pieces[i]); c:SetMaxLineCount(1)
            c:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE)
            c:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
            c:SetVerticalAlignment(compactHeader and i~=2 and TEXT_ALIGN_BOTTOM or TEXT_ALIGN_CENTER)
            c:SetDrawLayer(DL_OVERLAY)
            local red,green,blue,alpha=parent:GetColor()
            c:SetColor(red,green,blue,alpha)
            local width=c:GetTextWidth()
            if type(width)~="number" or width<=0 then return end
            widths[i]=math.ceil(width)+(compactHeader and 3 or 2); total=total+widths[i]
        end
        if total>available then return end
        local x=0
        for i=1,#pieces do
            local c=labels[i]
            c:ClearAnchors()
            if compactHeader then
                c:SetAnchor(BOTTOMLEFT,header,BOTTOMRIGHT,5+x,0)
                c:SetDimensions(widths[i],compactHeight+2)
            else
                c:SetAnchor(BOTTOMLEFT,parent,BOTTOMLEFT,x,0)
                c:SetDimensions(widths[i],height+4)
            end
            x=x+widths[i]
        end
        -- Only blank the native text through its normal API once all labels fit.
        manager:SetStatusLabelText(slot,status,"")
        for i=1,#pieces do labels[i]:SetHidden(false) end
        -- Preserve the original spoken value when narration is available.
        local tooltip=safe(manager.GetTooltip,manager,slot)
        if tooltip then safe(tooltip.SetStatusLabelNarrationText,tooltip,status,value,"") end
    end)
    if not ok then
        self:HideNativePointLabels()
        safe(manager.SetStatusLabelText,manager,slot,status,value)
    end
end
-- Borrow the game's existing movable tooltip for the focused entry.
-- Never create a tooltip, change its anchors/styles, or touch inventory tooltip slots.
function R:ReleaseNativeDetail()
    self:HideNativePointLabels()
    if not self.nativeOwner then return end
    local manager,slot,fragment,bg=self.nativeOwner,self.nativeSlot,self.nativeFragment,self.nativeBg
    self.nativeOwner=nil; self.nativeSlot=nil; self.nativeFragment=nil; self.nativeBg=nil
    self.nativeData=nil
    if safe(SCENE_MANAGER.GetCurrentScene,SCENE_MANAGER)==self.scene then
        local ok,err=pcall(function() manager:ClearTooltip(slot) end)
        if not ok then
            self.nativeDisabled=true
            report("純正詳細の終了",err)
        end
    end
    -- Also remove from OUR scene if a transition already changed the current scene.
    -- The standard fragment's hide handler releases its own contents.
    if fragment then safe(self.scene.RemoveTemporaryFragment,self.scene,fragment) end
    if bg then safe(self.scene.RemoveTemporaryFragment,self.scene,bg) end
end
function R:TryNativeDetail(a)
    if a.empty or (a.kind=="effect" and not hasEffectDescription(a.desc)) or self.nativeDisabled or not self.open then return false end
    if self.nativeData==a and self.nativeOwner then return true end
    local slot=GAMEPAD_MOVABLE_TOOLTIP
    local manager=GAMEPAD_TOOLTIPS
    if not slot or not manager or safe(SCENE_MANAGER.GetCurrentScene,SCENE_MANAGER)~=self.scene then return false end
    local ok,result=pcall(function()
        if not self.nativeOwner then
            local fragment=manager:GetTooltipFragment(slot)
            local bg=manager:GetTooltipBgFragment(slot)
            if not fragment or not bg or fragment:IsShowing() or bg:IsShowing() then return false end
            -- LayoutFunction manages its own scene fragments and scroll lifecycle.
            -- Do not borrow a tooltip that's currently used by another scene/addon.
            self.nativeOwner=manager; self.nativeSlot=slot
            self.nativeFragment=fragment; self.nativeBg=bg
        elseif self.nativeOwner~=manager or self.nativeSlot~=slot then
            return false
        end
        self:HideNativePointLabels()
        local status,value
        if a.kind=="item" then
            if not manager:LayoutBagItem(slot,BAG_WORN,a.slot,nil,{showSuppression=true}) then return false end
            if type(ZO_InventoryUtils_UpdateTooltipEquippedIndicatorText)=="function" then
                ZO_InventoryUtils_UpdateTooltipEquippedIndicatorText(slot,a.slot,GAMEPLAY_ACTOR_CATEGORY_PLAYER)
            else
                status=loc(SI_GAMEPAD_EQUIPPED_ITEM_HEADER,L("装備","Equipment"))
            end
        elseif a.kind=="skill" then
            -- Same slot-data route as the game's assignable action bar. It knows
            -- about crafted skills, morphs, effective IDs and the selected bar.
            local ab=ACTION_BAR_ASSIGNMENT_MANAGER
            local hotbar=ab and safe(ab.GetHotbar,ab,a.bar)
            local data=hotbar and safe(hotbar.GetSlotData,hotbar,a.slot)
            if data and type(data.LayoutGamepadTooltip)=="function" then
                data:LayoutGamepadTooltip(slot)
            else
                local id=a.id
                if a.crafted then id=safe(GetCraftedAbilityRepresentativeAbilityId,id,"player") end
                local progression=not a.crafted and SKILLS_DATA_MANAGER and safe(SKILLS_DATA_MANAGER.GetProgressionDataByAbilityId,SKILLS_DATA_MANAGER,id)
                if progression then
                    manager:LayoutAbilityWithSkillProgressionData(slot,id,progression)
                elseif type(id)=="number" and id>0 then
                    manager:LayoutSimpleAbility(slot,id)
                else
                    manager:LayoutTitleAndDescriptionTooltip(slot,a.name,a.desc or "")
                end
            end
            local number=a.slot==(ACTION_BAR_ULTIMATE_SLOT_INDEX or 7)+1 and loc(SI_BINDING_NAME_GAMEPAD_ACTION_BUTTON_8,L("アルティメット","Ultimate")) or a.slot-(ACTION_BAR_FIRST_NORMAL_SLOT_INDEX or 2)
            status=loc(SI_GAMEPAD_SKILLS_TOOLTIP_STATUS,L("アビリティ","Ability"))
            value=safe(zo_strformat,SI_GAMEPAD_SKILLS_TOOLTIP_STATUS_NUMBER,number) or str(number)
        elseif a.kind=="mastery" or a.kind=="passive" then
            local progression=SKILLS_DATA_MANAGER and safe(SKILLS_DATA_MANAGER.GetProgressionDataByAbilityId,SKILLS_DATA_MANAGER,a.id)
            if progression then
                manager:LayoutSkillProgression(slot,progression,false)
            elseif type(a.id)=="number" and a.id>0 then
                manager:LayoutSimpleAbility(slot,a.id)
            else
                manager:LayoutTitleAndDescriptionTooltip(slot,a.name,a.desc or "")
            end
            status=a.kind=="passive" and L("パッシブスキル","Passive Skills") or L("クラスマスタリー","Class Mastery")
            if a.kind=="passive" then value=cpPointText(a) end
        elseif a.kind=="cp" then
            -- The read-only armory layout, not the interactive champion editor.
            local data=CHAMPION_DATA_MANAGER and safe(CHAMPION_DATA_MANAGER.GetChampionSkillData,CHAMPION_DATA_MANAGER,a.id)
            if data then
                manager:LayoutArmoryBuildChampionSkill(slot,data)
            else
                manager:LayoutTitleAndDescriptionTooltip(slot,a.name,a.desc or "")
            end
            status=L("チャンピオン","Champion")
            value=cpPointText(a)
        elseif a.kind=="effect" then
            -- Standard character-effects panel isn't a movable tooltip; use
            -- the game's generic title/description layout with its effect text.
            manager:LayoutTitleAndDescriptionTooltip(slot,a.name,a.desc or "")
            status=L("有効な効果","Active Effects")
        else
            return false
        end
        if not self.scene:HasFragment(self.nativeFragment) then return false end
        if status then manager:SetStatusLabelText(slot,status,value) end
        if (a.kind=="cp" or a.kind=="passive") and value then
            self:ShowNativePointLabels(manager,slot,status,value,not japanese)
        elseif a.kind=="skill" and value and not japanese then
            self:ShowNativePointLabels(manager,slot,status,value,true)
        end
        self.nativeData=a
        return true
    end)
    if ok and result then return true end
    if self.nativeOwner then self:ReleaseNativeDetail() end
    if not ok then self.nativeDisabled=true; report("純正詳細の描画",result) end
    return false
end
function R:DrawDetail(a)
    -- Blank effect descriptions are not a detail view. Keep focus and the
    -- normal right column, but release any previous tooltip and scroll state.
    if a.empty or (a.kind=="effect" and not hasEffectDescription(a.desc)) then
        self:ReleaseNativeDetail()
        self.detailData=nil; self.detailBlocks=nil; self.detailOffset=1; self.detailMax=0
        return
    end
    if self:TryNativeDetail(a) then
        self.detailData=a; self.detailBlocks=nil; self.detailMax=0
        -- Leave the sheet visible behind the game's original tooltip.
        return
    end
    if self.detailData~=a or not self.detailBlocks then
        self.detailData=a; self.detailOffset=1; self.detailBlocks=self:DetailBlocks(a)
    end
    local x,w=RIGHT.x,RIGHT.w
    for _,ctl in ipairs(self.rightControls or {}) do ctl:SetHidden(true) end
    self:Rect(x-8,54,w+8,SKILL_BOTTOM-54,{0.025,0.028,0.03,0.96})
    local status=L("詳細","Details")
    if a.kind=="item" then status=loc(SI_GAMEPAD_EQUIPPED_ITEM_HEADER,L("装備","Equipment"))
    elseif a.kind=="skill" then
        local number=a.slot==(ACTION_BAR_ULTIMATE_SLOT_INDEX or 7)+1 and loc(SI_BINDING_NAME_GAMEPAD_ACTION_BUTTON_8,L("アルティメット","Ultimate")) or a.slot-(ACTION_BAR_FIRST_NORMAL_SLOT_INDEX or 2)
        status=loc(SI_GAMEPAD_SKILLS_TOOLTIP_STATUS,L("アビリティ","Ability")).." "..str(safe(zo_strformat,SI_GAMEPAD_SKILLS_TOOLTIP_STATUS_NUMBER,number) or number)
    elseif a.kind=="cp" then status=L("チャンピオン","Champion")
    elseif a.kind=="effect" then status=L("有効な効果","Active Effects")
    elseif a.kind=="mastery" then status=L("クラスマスタリー","Class Mastery")
    elseif a.kind=="passive" then status=L("パッシブスキル","Passive Skills") end
    local xx,ww=x+22,w-44
    self:Text(xx,62,ww,30,status,22,C.muted)
    self:Rect(xx,97,ww,1,C.line)
    if nz(a.icon) then self:Icon(xx,111,54,a,a.color or C.gray) end
    local nameX=xx+(nz(a.icon) and 70 or 0)
    local nameW=xx+ww-nameX
    self:Text(nameX,108,nameW,64,a.name or "",31,a.kind=="item" and a.color or C.white,TEXT_ALIGN_LEFT,2)
    local y=181
    if a.kind=="item" then
        local level=safe(GetItemLinkRequiredLevel,a.link)
        local cp=safe(GetItemLinkRequiredChampionPoints,a.link)
        local ty=safe(GetItemLinkWeaponType,a.link)
        local label=ty and loc("SI_WEAPONTYPE","",ty) or ""
        if not nz(label) or ty==WEAPONTYPE_NONE then label=a.label or "" end
        local meta=label
        if type(level)=="number" and level>0 then meta=meta..L("   レベル ","   Level ")..level end
        if type(cp)=="number" and cp>0 then meta=meta.."   CP "..cp end
        self:Text(xx,y,ww,31,meta,22,C.muted); y=y+35
    end
    self:Rect(xx,y,ww,1,C.line); y=y+15
    local blocks=self.detailBlocks or {}
    local avail=SKILL_BOTTOM-32-y
    local function height(b)
        return (nz(b.title) and 29 or 0)+(nz(b.body) and math.ceil(self:Measure(b.body,ww,24,48))+4 or 0)+10
    end
    local heights={}
    for i,b in ipairs(blocks) do heights[i]=height(b) end
    local used,first=0,math.max(1,#blocks)
    for i=#blocks,1,-1 do
        if used+heights[i]>avail and used>0 then break end
        used=used+heights[i]; first=i
    end
    self.detailMax=first
    self.detailOffset=math.max(1,math.min(self.detailOffset or 1,first))
    for i=self.detailOffset,#blocks do
        local b=blocks[i]
        if y+heights[i]>SKILL_BOTTOM-32 and i>self.detailOffset then break end
        if nz(b.title) then self:Text(xx,y,ww,29,b.title,23,C.gold); y=y+29 end
        if nz(b.body) then
            local bh=math.min(math.ceil(self:Measure(b.body,ww,24,48))+4,SKILL_BOTTOM-32-y)
            if bh>0 then
                if ((a.kind=="cp" and b.title==L("使用ポイント","Points Spent")) or (a.kind=="passive" and b.title==L("ランク","Rank"))) and ratioParts(b.body) then
                    self:DrawRatio(xx,y,ww,bh,b.body,TEXT_ALIGN_LEFT,nil,b.color)
                else
                    self:Text(xx,y,ww,bh,b.body,24,b.color,TEXT_ALIGN_LEFT,48):SetVerticalAlignment(TEXT_ALIGN_TOP)
                end
                y=y+bh
            end
        end
        y=y+10
    end
    if self.detailMax>1 then self:Text(xx,SKILL_BOTTOM-29,ww,27,L("右スティック  スクロール","Right Stick  Scroll"),17,C.muted,TEXT_ALIGN_RIGHT) end
end
function R:UpdateFooter()
    -- Private native-strip labels; fixed state widths keep both captions still.
    local strip=KEYBIND_STRIP and KEYBIND_STRIP.control
    if not strip then return end
    if not self.footerLabels then self.footerLabels={} end
    local labels=self.footerLabels
    local style=safe(KEYBIND_STRIP.GetStyle,KEYBIND_STRIP)
    local nameFont=style and style.nameFont or "ZoFontGamepad34"
    local on,off=L("オン","On"),L("オフ","Off")
    local texts={L("CP:","CP:"),self.championOn and on or off,
                 L("パッシブ:","Passives:"),self.passivesOn and on or off,
                 L("効果:","Effects:"),self.effectsOn and on or off,
                 L("スタッツ:","Stats:"),self.advancedOn and on or off}
    local widths={}
    for i,text in ipairs(texts) do
        local c=labels[i]
        if not c then
            c=wm:CreateControl(nil,strip,CT_LABEL); labels[i]=c
            rgba(c,C.muted); c:SetDrawLayer(DL_CONTROLS)
            c:SetHorizontalAlignment(TEXT_ALIGN_LEFT); c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
            c:SetMaxLineCount(1)
        end
        c:SetFont(nameFont); c:SetDimensions(640,64)
        local function width(value)
            c:SetText(value)
            return tonumber(safe(c.GetTextWidth,c)) or 150
        end
        local w
        if i%2==0 then w=math.max(width(on),width(off)) else w=width(text) end
        widths[i]=math.ceil(w)+2
        c:SetText(text)
        rgba(c,i%2==0 and text==on and C.gold or C.muted)
    end
    local x=style and style.rightAnchorOffset or -96
    local colonGap=japanese and 0 or 4
    for i=#texts,1,-1 do
        local c=labels[i]
        c:SetDimensions(widths[i],64)
        c:ClearAnchors(); c:SetAnchor(_G.RIGHT,strip,_G.RIGHT,x,0)
        c:SetHidden(not self.open)
        x=x-widths[i]-(i%2==1 and 24 or colonGap)
    end
end
function R:Render()
    -- Main and focus pools are separate; cursor movement does not rebuild the sheet.
    self:ResetPool()
    self.drawOrder=0
    local s=self.snapshot; if not s then return end
    self.targets={{},{}}
    self:Rect(0,0,W,H,C.bg)
    self:Text(38,17,620,35,"Remp Build Sheet",29,C.gold)
    local level=s.level>=50 and ("CP "..s.champion) or ("Lv "..s.level)
    self:Text(650,17,1232,35,table.concat({s.name,s.race,s.class,level},"  |  "),24,C.white,TEXT_ALIGN_RIGHT)
    self:Rect(38,53,1844,2,C.line)
    self:Rect(670,HEADER_Y,2,DIVIDER_BOTTOM-HEADER_Y,C.line); self:Rect(1167,HEADER_Y,2,DIVIDER_BOTTOM-HEADER_Y,C.line)
    self:DrawGear(s)
    if self:IsMiddleList() then self:DrawMiddleList(s) else self:DrawSkills(s) end
    local before={}
    for kind,pool in pairs(self.pools) do before[kind]=pool.used end
    if self.advancedOn then self:DrawAdvanced(s) else self:DrawStats(s) end
    self.rightControls={}
    for kind,pool in pairs(self.pools) do
        for i=before[kind]+1,pool.used do self.rightControls[#self.rightControls+1]=pool.items[i] end
    end
    self:UpdateFooter()
    self:UpdateFocus()
end
function R:UpdateFocus()
    local mainPools=self.pools; self.pools=self.focusPools
    self:ResetPool()
    local focus=self.focusCol and self.targets[self.focusCol][self.focusIndex]
    if self:IsMiddleList() and self.focusCol==2 and self.listSelected then
        focus=nil
        local source=self.listItems[self.listSelected]
        for i,t in ipairs(self.targets[2]) do if t.sourceIndex==source then self.focusIndex=i; focus=t; break end end
    end
    -- Only the current detail view or the normal right column is visible.
    for _,ctl in ipairs(self.rightControls or {}) do ctl:SetHidden(false) end
    if not focus then self:ReleaseNativeDetail(); self.detailData=nil; self.detailBlocks=nil; self.detailMax=0 end
    if focus then
        local x,y,w,h=focus.x,focus.y,focus.w,focus.h
        local function border(xx,yy,ww,hh)
            local t=self:Rect(xx,yy,ww,hh,C.focus); t:SetDrawLayer(DL_OVERLAY)
        end
        border(x-3,y+1,2,h-2); border(x-3,y,w+6,1)
        border(x-3,y+h-1,w+6,1); border(x+w+1,y+1,2,h-2)
        self:DrawDetail(focus.data)
    end
    self.pools=mainPools
end
function R:ResetSelection()
    self:ReleaseNativeDetail()
    self.focusCol=nil; self.focusIndex=nil; self.listSelected=nil
    self.detailData=nil; self.detailBlocks=nil; self.detailMax=0; self.detailOffset=1
end
function R:RefreshMiddleList()
    self.listOffset=1; self.previousOffset=1
    self:ResetSelection(); self:MakeMiddleList(self.snapshot); self:Render()
end
function R:ToggleEffects()
    if not self.open then return end
    -- L2 switches directly from Champion to active effects, never off.
    self.effectsOn=not self.effectsOn
    self.championOn=false; self.passivesOn=false
    self:RefreshMiddleList()
end
function R:ToggleChampion()
    if not self.open then return end
    self.championOn=not self.championOn
    self.effectsOn=false; self.passivesOn=false
    self:RefreshMiddleList()
end
function R:TogglePassives()
    if not self.open then return end
    self.passivesOn=not self.passivesOn
    self.championOn=false; self.effectsOn=false
    if self.passivesOn and not self.snapshot.passives then
        self.snapshot.passives=collectPassives()
    end
    self:RefreshMiddleList()
end
function R:ToggleAdvanced()
    if not self.open then return end
    -- R2 leaves Champion and enables advanced stats even if already on.
    -- Outside Champion, preserve the independent right-column toggle.
    local wasChampion=self.championOn or self.passivesOn
    self.advancedOn=wasChampion or not self.advancedOn
    self.advOffset=0; self.scrollNext=0
    if wasChampion then
        self.championOn=false; self.passivesOn=false
        self:RefreshMiddleList()
    else
        self:ResetSelection(); self:Render()
    end
end
local function wrap(index,delta,count)
    if count<=0 then return nil end
    return (index-1+delta)%count+1
end
function R:EnsureListVisible()
    local source=self.listItems[self.listSelected]; if not source then return end
    if self.listSelected==1 then self.listOffset=1
    elseif source<self.listOffset then self.listOffset=source end
    local h=0
    for i=self.listOffset,source do h=h+self.listRows[i].h end
    while h>EFFECT_BOTTOM-self:MiddleListTop() and self.listOffset<source do
        h=h-self.listRows[self.listOffset].h; self.listOffset=self.listOffset+1
    end
end
function R:ChangeChampionPage(dx)
    local hadFocus=self.focusCol==2
    self.championPage=wrap(self.championPage,dx,#self.snapshot.cp)
    self.listOffset=1; self.previousOffset=1
    self:ResetSelection(); self:MakeMiddleList(self.snapshot)
    if hadFocus and #self.listItems>0 then
        self.focusCol=2; self.focusIndex=1; self.listSelected=1
    end
    self:Render()
end
function R:Move(dx,dy,held)
    if not self.open then return end
    if self:IsMiddleList() then
        if dx~=0 and self.championOn then
            self:ChangeChampionPage(dx); return
        end
        if #self.listItems==0 then return end
        if not self.focusCol then
            self.focusCol=2; self.focusIndex=1; self.listSelected=1
            self:EnsureListVisible()
        elseif dy~=0 then
            local index=self.listSelected or 1
            local nextIndex=held and math.max(1,math.min(#self.listItems,index+dy)) or wrap(index,dy,#self.listItems)
            if nextIndex==index then return end
            self.listSelected=nextIndex; self:EnsureListVisible()
        else return end
        if self.previousOffset~=self.listOffset then
            self.previousOffset=self.listOffset; self:Render()
        else self:UpdateFocus() end
        return
    end
    if not self.focusCol then
        self.focusCol=1; self.focusIndex=1
    elseif dx~=0 then
        local other=self.focusCol+dx
        if other>=1 and other<=2 and #self.targets[other]>0 then
            local old=self.targets[self.focusCol][self.focusIndex]
            local best,bestD=1,math.huge
            for i,t in ipairs(self.targets[other]) do
                local dist=math.abs(t.y-(old and old.y or TOP))
                if dist<bestD then best,bestD=i,dist end
            end
            self.focusCol=other; self.focusIndex=best
        else return end
    elseif dy~=0 then
        local n=#self.targets[self.focusCol]
        if n==0 then return end
        if held then
            local nextIndex=math.max(1,math.min(n,self.focusIndex+dy))
            if nextIndex==self.focusIndex then return end
            self.focusIndex=nextIndex
        else self.focusIndex=wrap(self.focusIndex,dy,n) end
    end
    self:UpdateFocus()
end
function R:Back()
    if self.focusCol then self:ResetSelection(); self:UpdateFocus()
    else SCENE_MANAGER:HideCurrentScene() end
end
-- Scene-local input layer, with inherited bindings and no global rebinds.
local INPUT_LAYER="RempBuildSheetInputLayer"
function R:StopInputLayer()
    if not self.inputLayerOwned then return end
    local ok,err=pcall(RemoveActionLayerByName,INPUT_LAYER)
    if ok and safe(IsActionLayerActiveByName,INPUT_LAYER)==false then
        self.inputLayerOwned=false
    else
        report("専用入力解除",err or "入力レイヤーが残っています")
    end
end
function R:StartInputLayer()
    if not self.open or self.inputLayerOwned then return end
    local found=false
    local n=tonumber(safe(GetNumActionLayers)) or 0
    for i=1,n do
        if safe(GetActionLayerNameByIndex,i)==INPUT_LAYER then found=true; break end
    end
    if not found or type(PushActionLayerByName)~="function" or type(RemoveActionLayerByName)~="function"
        or safe(IsActionLayerActiveByName,INPUT_LAYER)~=false then return end
    local ok,err=pcall(PushActionLayerByName,INPUT_LAYER)
    self.inputLayerOwned=safe(IsActionLayerActiveByName,INPUT_LAYER)==true
    if not ok or not self.inputLayerOwned then
        self:StopInputLayer()
        if not ok then report("専用入力登録",err) end
    end
end
function R:LayerUp(up)
    if not self.open or not self.inputLayerOwned then return false end
    local ok,err=pcall(self.DirectionAction,self,0,-1,up)
    if not ok then report("専用上入力",err) end
    return true
end
-- Consume both edges of Triangle. No latched state survives a lost release;
-- the scene-local inherited binding bypasses native shortcut-strip dispatch.
function R:ChampionShortcut(up)
    if not self.open then return false end
    if not up then
        local ok,err=pcall(self.ToggleChampion,self)
        if not ok then report("チャンピオン入力",err) end
    end
    return true
end
function R:LayerChampion(up)
    if not self.open or not self.inputLayerOwned then return false end
    return self:ChampionShortcut(up)
end
function R:PassivesShortcut(up)
    if not self.open then return false end
    if not up then
        local ok,err=pcall(self.TogglePassives,self)
        if not ok then report("パッシブ入力",err) end
    end
    return true
end
function R:LayerPassives(up)
    if not self.open or not self.inputLayerOwned then return false end
    return self:PassivesShortcut(up)
end
-- Uses the game's existing directional input dispatcher; active only while our scene is shown.
function R:ApplyDirection(key,now)
    if key==0 then self.dirKey=0; return end
    local horizontal=math.abs(key)==3
    if key~=self.dirKey or (not horizontal and now>=(self.dirNext or 0)) then
        local held=key==self.dirKey
        self.dirNext=now+(held and 150 or 340); self.dirKey=key
        local dx=horizontal and (key>0 and 1 or -1) or 0
        local dy=horizontal and 0 or key
        self:Move(dx,dy,held)
    end
end
function R:DirectionAction(dx,dy,up)
    if not self.open then return end
    local key=dx*3+dy
    if up then
        if self.actionKey==key then
            self.actionKey=0
            if (self.stickKey or 0)~=key then self.dirKey=0 end
        end
        return
    end
    if self.actionKey==key then return end
    self.actionKey=key
    self:ApplyDirection(key,GetFrameTimeMilliseconds())
end
function R:ReadDirectionalInput()
    if not self.open then return end
    local x,y=DIRECTIONAL_INPUT:GetXY(ZO_DI_LEFT_STICK)
    x,y=tonumber(x) or 0,tonumber(y) or 0
    local dx,dy=0,0
    if math.abs(x)>math.abs(y) and math.abs(x)>.5 then dx=x>0 and 1 or -1
    elseif math.abs(y)>.5 then dy=y>0 and -1 or 1 end
    self.stickKey=dx*3+dy
    local now=GetFrameTimeMilliseconds()
    self:ApplyDirection(self.actionKey~=0 and self.actionKey or self.stickKey,now)
    if self.focusCol and (self.detailMax or 0)>1 then
        local ry=tonumber(DIRECTIONAL_INPUT:GetY(ZO_DI_RIGHT_STICK)) or 0
        if math.abs(ry)>.5 and now>=(self.scrollNext or 0) then
            self.scrollNext=now+130
            local offset=math.max(1,math.min(self.detailMax,self.detailOffset+(ry>0 and -1 or 1)))
            if offset~=self.detailOffset then self.detailOffset=offset; self:UpdateFocus() end
        end
    elseif self.advancedOn and not self.focusCol and (self.advMax or 0)>0 then
        local ry=DIRECTIONAL_INPUT:GetY(ZO_DI_RIGHT_STICK)
        ry=tonumber(ry) or 0
        if math.abs(ry)>.5 and now>=(self.scrollNext or 0) then
            self.scrollNext=now+130
            local offset=math.max(0,math.min(self.advMax,self.advOffset+(ry>0 and -1 or 1)))
            if offset~=self.advOffset then self.advOffset=offset; self:Render() end
        end
    end
end
function R:UpdateDirectionalInput()
    if self.inputFailed then return end
    local ok,err=pcall(self.ReadDirectionalInput,self)
    if not ok then self.inputFailed=true; report("方向入力",err) end
end
function R:CreateControls()
    if self.canvas then return end
    self.canvas=wm:CreateTopLevelWindow("RempBuildSheetCanvas")
    self.canvas:SetHidden(true); self.canvas:SetMouseEnabled(false)
    self.canvas:SetDimensions(W,H); self.canvas:SetAnchor(CENTER,GuiRoot,CENTER)
    self.canvas:SetDrawTier(DT_LOW); self.canvas:SetDrawLevel(1)
    -- An empty high-tier input owner outranks native scroll tooltips without changing visual layering.
    self.inputOwner=wm:CreateTopLevelWindow("RempBuildSheetInputOwner")
    self.inputOwner:SetMouseEnabled(false); self.inputOwner:SetDimensions(1,1)
    self.inputOwner:SetAnchor(CENTER,GuiRoot,CENTER)
    self.inputOwner:SetDrawTier(DT_HIGH or DT_LOW); self.inputOwner:SetDrawLevel(100)
    self.inputOwner:SetHidden(true)
    self.pools={[CT_TEXTURE]={used=0,items={}},[CT_BACKDROP]={used=0,items={}},[CT_LABEL]={used=0,items={}}}
    self.focusPools={[CT_TEXTURE]={used=0,items={}},[CT_BACKDROP]={used=0,items={}},[CT_LABEL]={used=0,items={}}}
end
function R:Show()
    self:CreateControls()
    local gw,gh=GuiRoot:GetDimensions()
    self.canvas:SetScale(math.min(gw/W,gh/H))
    self.effectsOn=false; self.championOn=false; self.passivesOn=false; self.championPage=1; self.advancedOn=false
    self.listOffset=1; self.previousOffset=1; self.advOffset=0; self.dirKey=0; self.actionKey=0; self.stickKey=0; self.scrollNext=0; self.inputFailed=false
    self:ResetSelection(); self:Capture(); self:MakeMiddleList(self.snapshot)
    self.open=true; self.canvas:SetHidden(false); self:Render()
    self.inputOwner:SetHidden(false)
    local ok,err=pcall(function() DIRECTIONAL_INPUT:Activate(self,self.inputOwner) end)
    if not ok then self.inputFailed=true; report("方向入力登録",err) end
    KEYBIND_STRIP:AddKeybindButtonGroup(self.keys)
    -- Use native shortcut actions instead of protected D-pad polling on console.
    local registered,why=pcall(KEYBIND_STRIP.AddKeybindButtonGroup,KEYBIND_STRIP,self.directionKeys)
    self.directionKeysRegistered=registered
    if not registered then
        safe(KEYBIND_STRIP.RemoveKeybindButtonGroup,KEYBIND_STRIP,self.directionKeys)
        report("十字キー登録",why)
    end
end
function R:Hide()
    if not self.open then return end
    self:StopInputLayer()
    self:ReleaseNativeDetail()
    self.open=false
    for _,c in ipairs(self.footerLabels or {}) do c:SetHidden(true) end
    safe(DIRECTIONAL_INPUT.Deactivate,DIRECTIONAL_INPUT,self)
    if self.inputOwner then self.inputOwner:SetHidden(true) end
    if self.directionKeysRegistered then
        safe(KEYBIND_STRIP.RemoveKeybindButtonGroup,KEYBIND_STRIP,self.directionKeys)
        self.directionKeysRegistered=false
    end
    KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keys)
    self:ResetSelection(); self.canvas:SetHidden(true)
    self:ResetPool()
    local pools=self.pools; self.pools=self.focusPools; self:ResetPool(); self.pools=pools
    self.snapshot=nil; self.listRows=nil; self.listItems=nil; self.targets=nil; self.rightControls=nil
end
function R:Install()
    if self.installed then return end
    if not ZO_MENU_ENTRIES or not MAIN_MENU_GAMEPAD or not SCENE_MANAGER then return end
    self.keys={
        alignment=KEYBIND_STRIP_ALIGN_LEFT,
        {name=loc(SI_GAMEPAD_BACK_OPTION,L("戻る","Back")),keybind="UI_SHORTCUT_NEGATIVE",gamepadOrder=2,callback=function() self:Back() end},
        {name=L("チャンピオン","Champion"),keybind="UI_SHORTCUT_TERTIARY",gamepadOrder=3,handlesKeyUp=true,callback=function(up) return self:ChampionShortcut(up) end},
        {name=L("パッシブスキル","Passive Skills"),keybind="UI_SHORTCUT_SECONDARY",gamepadOrder=4,handlesKeyUp=true,callback=function(up) return self:PassivesShortcut(up) end},
        {name=L("有効な効果","Active Effects"),keybind="UI_SHORTCUT_LEFT_TRIGGER",gamepadOrder=9,callback=function() self:ToggleEffects() end},
        {name=L("高度なスタッツ","Advanced Stats"),keybind="UI_SHORTCUT_RIGHT_TRIGGER",gamepadOrder=10,callback=function() self:ToggleAdvanced() end},
    }
    self.directionKeys={alignment=KEYBIND_STRIP_ALIGN_LEFT}
    local function direction(action,dx,dy)
        self.directionKeys[#self.directionKeys+1]={
            keybind=action,ethereal=true,handlesKeyUp=true,
            callback=function(up)
                if self.open then
                    local ok,err=pcall(self.DirectionAction,self,dx,dy,up)
                    if not ok then report("十字キー",err) end
                end
            end,
        }
    end
    direction("UI_SHORTCUT_INPUT_UP",0,-1)
    direction("UI_SHORTCUT_INPUT_DOWN",0,1)
    direction("UI_SHORTCUT_INPUT_LEFT",-1,0)
    direction("UI_SHORTCUT_INPUT_RIGHT",1,0)
    local scene=ZO_Scene:New(self.sceneName,SCENE_MANAGER)
    self.scene=scene
    -- Standard menu action layers keep touchpad exit and back navigation native.
    if FRAGMENT_GROUP and FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW then scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    else
        if GAMEPAD_UI_MODE_FRAGMENT then scene:AddFragment(GAMEPAD_UI_MODE_FRAGMENT) end
        if UI_SHORTCUTS_ACTION_LAYER_FRAGMENT then scene:AddFragment(UI_SHORTCUTS_ACTION_LAYER_FRAGMENT) end
    end
    -- Reuse camera fragments actually registered on the native main menu.
    -- No direct camera API calls or modifications to the native scene.
    local menuScene=safe(SCENE_MANAGER.GetScene,SCENE_MANAGER,"mainMenuGamepad")
    if menuScene and type(menuScene.fragments)=="table" then
        local cameraFragments={FRAME_PLAYER_FRAGMENT,FRAME_TARGET_STANDARD_RIGHT_PANEL_FRAGMENT,
            FRAME_TARGET_STANDARD_RIGHT_PANEL_MEDIUM_LEFT_PANEL_FRAGMENT,FRAME_TARGET_DISTANCE_GAMEPAD_FAR_FRAGMENT}
        for _,fragment in ipairs(menuScene.fragments) do
            for _,candidate in pairs(cameraFragments) do
                if fragment==candidate then
                    safe(scene.AddFragment,scene,fragment)
                    break
                end
            end
        end
    end
    if GAMEPAD_MENU_SOUND_FRAGMENT then scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT) end
    if MINIMIZE_CHAT_FRAGMENT then scene:AddFragment(MINIMIZE_CHAT_FRAGMENT) end
    scene:RegisterCallback("StateChange",function(_,new)
        if new==SCENE_SHOWING then
            local ok,err=pcall(function() self:Show() end)
            if not ok then report("表示",err); pcall(function() self:Hide() end); SCENE_MANAGER:HideCurrentScene() end
        elseif new==SCENE_SHOWN then self:StartInputLayer()
        elseif new==SCENE_HIDING then self:Hide()
        elseif new==SCENE_HIDDEN then self:StopInputLayer() end
    end)
    local label=L("ビルドシート","Build Sheet")
    local entry=ZO_GamepadEntryData:New(label,"EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_character.dds")
    entry:SetIconTintOnSelection(true); entry:SetIconDisabledTintOnSelection(true)
    entry.id=self.name; entry.data={name=label,scene=self.sceneName}
    local index=#ZO_MENU_ENTRIES+1
    for i,a in ipairs(ZO_MENU_ENTRIES) do
        if (ZO_MENU_MAIN_ENTRIES and a.id==ZO_MENU_MAIN_ENTRIES.CHARACTER) or (a.data and a.data.scene=="gamepad_stats_root") then index=i+1; break end
    end
    table.insert(ZO_MENU_ENTRIES,index,entry)
    self.installed=true
end
local function init(_,addonName)
    if addonName~=R.name then return end
    EVENT_MANAGER:UnregisterForEvent(R.name,EVENT_ADD_ON_LOADED)
    local ok,err=pcall(function() R:Install() end)
    if not ok then report("初期化",err) end
    if not R.installed then
        EVENT_MANAGER:RegisterForEvent(R.name,EVENT_PLAYER_ACTIVATED,function()
            EVENT_MANAGER:UnregisterForEvent(R.name,EVENT_PLAYER_ACTIVATED)
            local success,e=pcall(function() R:Install() end)
            if not success then report("初期化",e) elseif not R.installed then report("メニュー","登録先が見つかりません") end
        end)
    end
end
EVENT_MANAGER:RegisterForEvent(R.name,EVENT_ADD_ON_LOADED,init)
