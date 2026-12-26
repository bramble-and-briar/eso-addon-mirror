-- Only committed choices. Do not query pending changes from the respec UI.
-- Categories are TCH3 constants, independent of ESO's numeric enum order.
local T=TamrielChronicleSync
local function optional(fn,...)
    if type(fn)~="function" then return nil end
    if type(pcall)~="function" then return fn(...) end
    local ok,value=pcall(fn,...)
    if ok then return value end
end

local function skillName(s)
    if type(s)~="string" then return "" end
    return (s:gsub("%^[a-zA-Z:]+$",""):gsub("\194\160"," "))
end

local function readAbility(t,l,i)
    local purchased=IsSkillAbilityPurchased(t,l,i)
    local max=GetNumPassiveSkillRanks(t,l,i)
    if type(purchased)~="boolean" or not max or max<1 or max>31 then return nil end
    local rank=0
    if purchased then
        -- Like ZO_PassiveSkillData, single-rank passives may have no upgrade.
        local upgrade=GetSkillAbilityUpgradeInfo(t,l,i)
        rank=(upgrade and upgrade>0) and upgrade or 1
        if rank>max then return nil end
    end
    local id=GetSpecificSkillAbilityInfo(t,l,i,MORPH_SLOT_BASE or 0,math.max(1,rank))
    if not id or id<=0 then id=optional(GetSkillAbilityId,t,l,i,false) end
    if not id or id<=0 then return nil end
    local name=skillName(optional(GetAbilityName,id))
    if name=="" then name=skillName(optional(GetSkillAbilityInfo,t,l,i)) end
    return {id=id,name=name,rank=rank,max=max,auto=IsSkillAbilityAutoGrant(t,l,i)}
end

local function readLine(t,group,l)
    local id=GetSkillLineId(t,l)
    if not id or id<=0 then return nil,false end
    if GAMEPLAY_ACTOR_CATEGORY_COMPANION and optional(GetSkillLineGameplayActorCategory,id)==GAMEPLAY_ACTOR_CATEGORY_COMPANION then return nil,true end
    local rank,_,active,discovered,_,_,mastery=GetSkillLineDynamicInfo(t,l)
    if group==1 and mastery==nil then mastery=optional(IsClassMasterySkillLine,id) end
    if group==1 and mastery==nil then return nil,false end
    if mastery then
        -- The native UI also exposes the player's own mastery line when its
        -- raw active flag is false. Only a purchase counts as a selection.
        local classId=optional(GetSkillLineClassId,t,l)
        local own=optional(GetUnitClassId,"player")
        if classId and classId>0 and own then
            if classId~=own then return nil,true end
        elseif not active and not optional(IsPlayerClassSkillLineById,id) then
            return nil,false
        end
    elseif not active or not discovered then
        return nil,type(active)=="boolean" and type(discovered)=="boolean"
    end
    local line={id=id,name=skillName(optional(GetSkillLineNameById,id)),rank=rank or 0,
        group=mastery and 9 or group,skills={},learned=0}
    if mastery then
        line.points=optional(GetNumClassMasteryPointsBySkillLineId,id)
        line.cost=optional(GetClassMasteryCostBySkillLineId,id)
    end
    local complete=true
    for i=1,GetNumSkillAbilities(t,l) do
        local passive=IsSkillAbilityPassive(t,l,i)
        if passive then
            local row=readAbility(t,l,i)
            if row then
                line.skills[#line.skills+1]=row
                if row.rank>0 then line.learned=line.learned+1 end
                if row.name=="" then complete=false end
            else complete=false end
        elseif passive==nil then complete=false end
    end
    if #line.skills==0 then return nil,complete and not mastery end
    return line,complete
end

function T.ReadPassives()
    local result={status=0,lines={},learned=0,chosen=0}
    local api={GetNumSkillLines,GetSkillLineId,GetSkillLineDynamicInfo,GetNumSkillAbilities,
        IsSkillAbilityPassive,IsSkillAbilityPurchased,GetNumPassiveSkillRanks,GetSkillAbilityUpgradeInfo,
        GetSpecificSkillAbilityInfo,IsSkillAbilityAutoGrant}
    for i=1,10 do if type(api[i])~="function" then return result end end
    local types={SKILL_TYPE_CLASS,SKILL_TYPE_WEAPON,SKILL_TYPE_ARMOR,SKILL_TYPE_RACIAL,
        SKILL_TYPE_WORLD,SKILL_TYPE_GUILD,SKILL_TYPE_AVA,SKILL_TYPE_TRADESKILL}
    local seen,complete={},true
    for group=1,8 do
        local t=types[group]
        local count=t and optional(GetNumSkillLines,t)
        if type(count)~="number" or (group==1 and count<1) then complete=false
        else
            for l=1,count do
                local ok,line,full
                if type(pcall)=="function" then ok,line,full=pcall(readLine,t,group,l)
                else ok,line,full=true,readLine(t,group,l) end
                if not ok or not full then complete=false end
                if ok and line and not seen[line.id] then
                    seen[line.id]=true
                    result.lines[#result.lines+1]=line
                    if line.group==9 then result.chosen=result.chosen+line.learned
                    else result.learned=result.learned+line.learned end
                end
            end
        end
    end
    if #result.lines>0 then result.status=complete and 2 or 1 end
    return result
end

-- Separate label dictionary. For a known id/name pair only its reference
-- is written. Other languages and new abilities travel verbatim.
function T.WritePassives(result,num,text)
    num(result.status)
    num(#result.lines)
    for _,line in ipairs(result.lines) do
        num(line.group)
        num(line.id)
        num(line.rank)
        local key=T.LineWord(line.name)
        num(key or 0)
        if not key then text(line.name) end
        if line.group==9 then
            num(line.points and line.points>=0 and line.points+1 or 0)
            num(line.cost and line.cost>0 and line.cost or 0)
        end
        num(#line.skills)
        for _,skill in ipairs(line.skills) do
            local token=T.PassiveWord(skill.id,skill.name)
            num(token or 0)
            if not token then num(skill.id) text(skill.name) end
            num((skill.max-1)*64+skill.rank*2+(skill.auto and 1 or 0))
        end
    end
end

-- Only descriptions of selected masteries. Read once after both captures,
-- because an ability tooltip can change with the active weapon.
function T.WriteMasteryText(result,text)
    for _,line in ipairs(result.lines) do
        if line.group==9 then
            for _,skill in ipairs(line.skills) do
                if skill.rank>0 then
                    local s=optional(GetAbilityDescription,skill.id)
                    if type(s)~="string" or #s>1024 then s="" end
                    text((s:gsub("|[tT][^|]-|[tT]"," ")))
                end
            end
        end
    end
end
