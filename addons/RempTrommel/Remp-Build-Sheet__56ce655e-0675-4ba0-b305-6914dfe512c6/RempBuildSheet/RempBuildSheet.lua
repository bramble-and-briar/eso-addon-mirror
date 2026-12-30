-- Remp Build Sheet - standalone, gamepad-first.
-- No saved variables, no polling or callbacks for game data while closed.
local R = { name = "RempBuildSheet", sceneName = "rempBuildSheetScene", version = "0.1.26" }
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
    {"利き手",EQUIP_SLOT_MAIN_HAND,1}, {"逆手",EQUIP_SLOT_OFF_HAND,1}, {"毒",EQUIP_SLOT_POISON,1},
    {"利き手",EQUIP_SLOT_BACKUP_MAIN,2}, {"逆手",EQUIP_SLOT_BACKUP_OFF,2}, {"毒",EQUIP_SLOT_BACKUP_POISON,2},
    {"頭",EQUIP_SLOT_HEAD,3}, {"胴",EQUIP_SLOT_CHEST,3}, {"肩",EQUIP_SLOT_SHOULDERS,3},
    {"腰",EQUIP_SLOT_WAIST,3}, {"手",EQUIP_SLOT_HAND,3}, {"脚",EQUIP_SLOT_LEGS,3}, {"足",EQUIP_SLOT_FEET,3},
    {"首",EQUIP_SLOT_NECK,4}, {"指輪",EQUIP_SLOT_RING1,4}, {"指輪",EQUIP_SLOT_RING2,4},
}
local statDefs = {
    {"STAT_MAGICKA_MAX","STAT_MAGICKA_REGEN_COMBAT",C.blue,"最大マジカ","マジカ再生"},
    {"STAT_HEALTH_MAX","STAT_HEALTH_REGEN_COMBAT",C.red,"最大体力","体力再生"},
    {"STAT_STAMINA_MAX","STAT_STAMINA_REGEN_COMBAT",C.green,"最大スタミナ","スタミナ再生"},
    {"STAT_SPELL_POWER","STAT_POWER",nil,"呪文ダメージ","武器ダメージ"},
    {"STAT_SPELL_CRITICAL","STAT_CRITICAL_STRIKE",nil,"呪文クリティカル","武器クリティカル"},
    {"STAT_SPELL_PENETRATION","STAT_PHYSICAL_PENETRATION",nil,"呪文貫通","物理貫通"},
    {"STAT_SPELL_RESIST","STAT_PHYSICAL_RESIST",nil,"呪文耐性","物理耐性"},
    {"STAT_CRITICAL_RESISTANCE",nil,nil,"クリティカル耐性",""},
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
    local ar={[ARMORTYPE_LIGHT or -1]="軽",[ARMORTYPE_MEDIUM or -2]="中",[ARMORTYPE_HEAVY or -3]="重"}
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
            if weight then sub[#sub+1]=weight end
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
                    info={name=format(setName),max=0,shared=0,front=0,back=0,pshared=0,pfront=0,pback=0,bonuses={}}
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
                    a.desc=safe(GetCraftedAbilityDescription,id)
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
    local first,last=safe(GetAssignableChampionBarStartAndEndSlots)
    if type(first)~="number" or type(last)~="number" then return end
    local groups={}
    for slot=first,last do
        local id=safe(GetRequiredChampionDisciplineIdForSlot,slot,HOTBAR_CATEGORY_CHAMPION)
        local typ=id and safe(GetChampionDisciplineType,id)
        if id and typ then
            local group=groups[typ]
            if not group then
                group={name=format(safe(GetChampionDisciplineName,id)),color=disciplineColors[typ] or C.muted,items={}}
                groups[typ]=group; s.cp[#s.cp+1]=group
            end
            local skill=safe(GetSlotBoundId,slot,HOTBAR_CATEGORY_CHAMPION)
            local a={kind="cp",id=skill,empty=not skill or skill==0,name="",icon=cpIcons[typ],color=group.color}
            if not a.empty then
                a.name=format(safe(GetChampionSkillName,skill))
                a.points=safe(GetNumPointsSpentOnChampionSkill,skill)
                a.maxPoints=safe(GetChampionSkillMaxPoints,skill)
                a.desc=safe(GetChampionSkillDescription,skill,0)
            end
            group.items[#group.items+1]=a
        end
    end
    local order={[CHAMPION_DISCIPLINE_TYPE_WORLD or -1]=1,[CHAMPION_DISCIPLINE_TYPE_COMBAT or -2]=2,[CHAMPION_DISCIPLINE_TYPE_CONDITIONING or -3]=3}
    for typ,group in pairs(groups) do group.order=order[typ] or 4 end
    table.sort(s.cp,function(a,b) return a.order<b.order end)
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
local function collectEffects(s)
    local artificial={}
    if type(ZO_GetNextActiveArtificialEffectIdIter)=="function" then
        for id in ZO_GetNextActiveArtificialEffectIdIter do
            local name,icon,_,order,start,finish=safe(GetArtificialEffectInfo,id)
            if nz(name) then
                artificial[#artificial+1]={kind="effect",name=format(name),icon=icon,order=order or 0,
                    timed=type(start)=="number" and type(finish)=="number" and finish>start,
                    desc=safe(GetArtificialEffectTooltipText,id)}
            end
        end
        table.sort(artificial,function(a,b) return a.order<b.order end)
    end
    for _,a in ipairs(artificial) do s.effects[#s.effects+1]=a end
    local mundus={}
    if type(GetUnitActiveMundusStoneBuffIndices)=="function" then
        local ok,indices=pcall(function() return {GetUnitActiveMundusStoneBuffIndices("player")} end)
        if ok then for _,i in ipairs(indices) do mundus[i]=true end end
    end
    for i=1,(safe(GetNumBuffs,"player") or 0) do
        local name,start,finish,slot,stacks,icon,_,_,_,_,ability=safe(GetUnitBuffInfo,"player",i)
        if nz(name) and slot and slot>0 then
            local a={kind="effect",name=format(name),icon=icon,id=ability,
                timed=type(start)=="number" and type(finish)=="number" and finish>start,
                desc=safe(GetAbilityEffectDescription,slot)}
            if not nz(a.desc) and ability and ability>0 then a.desc=safe(GetAbilityDescription,ability,nil,"player") end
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
    if not nz(s.curse) then
        local curse=safe(GetPlayerCurseType)
        if curse and curse~=CURSE_TYPE_NONE then
            s.curse=loc("SI_CURSETYPE", "", curse)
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
    for _,task in ipairs({{"能力",collectStats},{"効果",collectEffects},{"装備",collectGear},{"スキル",collectSkills},{"CP",collectCP},{"クラス",collectClass}}) do
        local ok,err=pcall(task[2],s); if not ok then report(task[1],err) end
    end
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
local function compactRatioMetrics(left,right)
    local lw,rw=#left*9,#right*9
    local slashW=6
    return {left=left,right=right,lw=lw,rw=rw,slashW=slashW,countW=lw+slashW+rw}
end
function R:DrawCompactRatio(x,y,h,prefix,color)
    self:Text(x,y,prefix.lw+8,h,prefix.left,25,color,TEXT_ALIGN_LEFT,1)
    self:Text(x+prefix.lw,y,prefix.slashW+8,h,"/",20,color,TEXT_ALIGN_LEFT,1)
    self:Text(x+prefix.lw+prefix.slashW,y,prefix.rw+8,h,prefix.right,25,color,TEXT_ALIGN_LEFT,1)
end
function R:RatioMetrics(value)
    local l,r,before,after=ratioParts(value)
    if not l then return nil end
    local function width(v,size,fallback)
        local actual=self:MeasureTextWidth(v,size)
        return math.ceil(actual and actual>0 and actual or fallback)+2
    end
    local lw,sw,rw=width(l,25,#l*9),width("/",20,6),width(r,25,#r*9)
    return {l=l,r=r,lw=lw,sw=sw,rw=rw,before=before,after=after,w=lw+sw+rw+before+after}
end
function R:DrawRatio(x,y,w,h,value,align,metrics,color)
    color=color or C.white
    local m=metrics or self:RatioMetrics(value)
    if not m or m.w>w then
        self:Text(x,y,w,h,value,25,color,align,1)
        return
    end
    local left=align==TEXT_ALIGN_RIGHT and x+w-m.w or x
    self:Text(left,y,m.lw,h,m.l,25,color,TEXT_ALIGN_LEFT,1)
    self:Text(left+m.lw+m.before,y,m.sw,h,"/",20,color,TEXT_ALIGN_CENTER,1)
    self:Text(left+m.lw+m.before+m.sw+m.after,y,m.rw,h,m.r,25,color,TEXT_ALIGN_RIGHT,1)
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
-- Native PS5 keybind strip starts above our own footer.
local SKILL_BOTTOM=988
function R:DrawGear(s)
    local x,w=LEFT.x,LEFT.w
    self:Heading(x,HEADER_Y,w,"装備")
    local y=TOP
    local rows={}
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
        local section=({[1]="武器",[7]="防具",[14]="アクセサリー"})[i]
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
        self:Text(x+115,y+nameH,w-120,rowH-nameH,a.sub,17,C.muted)
        self:AddFocus(1,a,x,y,w,rowH)
        y=y+rowH
    end
end
function R:DrawSkills(s)
    local x,w=MID.x,MID.w
    self:Heading(x,HEADER_Y,w,"スキル")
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
        self:Text(x,y,w,26,loc("SI_HOTBARCATEGORY",i==1 and "主要武器" or "予備武器",i==1 and HOTBAR_CATEGORY_PRIMARY or HOTBAR_CATEGORY_BACKUP),21,C.muted)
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
    self:Heading(x,y,w,"クラス"); y=y+32
    for i=1,3 do
        local a=s.classLines[i]
        if a then
            self:Texture(x,y+math.floor((classRow-27)/2),27,27,a.icon)
            self:Text(x+36,y,w-36,classRow,tostring(a.rank).."  "..a.name,25,C.white)
        end
        y=y+classRow
    end
    y=y+10
    self:Heading(x,y,w,"クラスマスタリー"); y=y+32
    for i=1,2 do
        local a=s.mastery[i]
        if a then
            self:Texture(x,y+math.floor((classRow-27)/2),27,27,a.icon)
            self:Text(x+36,y,w-36,classRow,a.name,25,C.white)
            self:AddFocus(2,a,x,y,w,classRow)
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
        if section==1 and (is(a,"CRITICAL_DAMAGE") or contains(a,"クリティカルダメージ")
                or (prev and is(prev,"POISON_RESIST"))) then
            nextSection=2
        end
        if nextSection<=2 and (is(a,"COIN_BONUS") or contains(a,"ゴールド")) then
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
local function mundusStatValue(s,stat,value)
    if not stat or not s.mundusStats[stat] or not nz(value) or value=="—" then return value end
    local icon=type(ZO_STAT_MUNDUS_ICONS)=="table" and ZO_STAT_MUNDUS_ICONS[MUNDUS_STONE_INVALID]
    if not nz(icon) then return value end
    -- Native icon glyph and native size; the entire inline value stays right aligned.
    return safe(zo_iconTextFormatNoSpace,icon,24,24,value,true) or
        ("|t24:24:"..icon.."|t"..value)
end
function R:DrawStats(s)
    local x,w=RIGHT.x,RIGHT.w
    self:Heading(x,HEADER_Y,w,"能力")
    local attrs={"マジカ","体力","スタミナ"}
    local icons={
        "/esoui/art/characterwindow/Gamepad/gp_characterSheet_magickaIcon.dds",
        "/esoui/art/characterwindow/Gamepad/gp_characterSheet_healthIcon.dds",
        "/esoui/art/characterwindow/Gamepad/gp_characterSheet_staminaIcon.dds",
    }
    for i=1,3 do
        local xx=x+(i-1)*w/3
        local labelW=i==3 and 82 or (i==1 and 62 or 42)
        local groupW=32+5+labelW+4+24
        local start=xx+(w/3-groupW)/2
        self:Texture(start,92+BODY_SHIFT,32,32,icons[i])
        self:Text(start+37,90+BODY_SHIFT,labelW,36,attrs[i],22,C.muted)
        self:Text(start+37+labelW+4,90+BODY_SHIFT,24,36,s.attributes[i],26,C.white,TEXT_ALIGN_LEFT)
    end
    local setRows={}
    local cellW=w/3
    -- Each digit uses the normal stat font. A smaller slash is its own label.
    -- Use tight advances calibrated against the actual PS5 condensed numerals;
    -- extra control width protects the glyph without adding blank layout space.
    local prefixes={}
    for i,entry in ipairs(s.sets) do
        local left,right=str(entry.current),str(entry.max)
        local prefix=compactRatioMetrics(left,right)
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
        self:Text(x+232,y,90,rowH,mundusStatValue(s,a.leftType,a[2]),25,C.white,TEXT_ALIGN_RIGHT)
        self:Text(x+366,y,238,rowH,a[3],22,C.muted)
        self:Text(x+590,y,96,rowH,mundusStatValue(s,a.rightType,a[4]),25,C.white,TEXT_ALIGN_RIGHT)
        y=y+rowH
    end
    -- The last stat's center-to-divider distance matches the attributes above.
    y=y+(attrLine-attrCenter)-rowH/2
    self:Rect(x,y,w,1,C.line); y=y+13
    self:Heading(x,y,w,"チャンピオン"); y=y+40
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
    self:Heading(x,y,w,"装備セット")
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
    self:Heading(x,y,w/2-12,"ムンダス")
    self:Heading(x+w/2,y,w/2,"呪い")
    y=y+32
    for i,name in ipairs(s.mundus) do
        self:Text(x,y+(i-1)*32,w/2-12,32,name,25,C.white)
    end
    self:Text(x+w/2,y,w/2,32,s.curse,25,C.white)
end
function R:DrawAdvanced(s)
    local x,w=RIGHT.x,RIGHT.w
    self:Heading(x,HEADER_Y,w,"高度なスタッツ")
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
                self:Text(xx+colW-valW,yy,valW,rowH,a.value,25,C.white,TEXT_ALIGN_RIGHT,2)
            end
        end
        yy=yy+rowH
    end
    if self.advMax>0 then
        self:Text(x,BOTTOM-25,w,25,"右スティック  スクロール",17,C.muted,TEXT_ALIGN_RIGHT)
    end
end
function R:MakeEffectList(s)
    local list={}
    for _,group in ipairs(s.cp) do
        list[#list+1]={heading=group.name,color=group.color,h=27}
        for _,a in ipairs(group.items) do list[#list+1]={data=a,h=42} end
    end
    list[#list+1]={heading="有効な効果",color=C.gold,h=36}
    for _,a in ipairs(s.effects) do list[#list+1]={data=a,h=43} end
    self.effectRows=list
    self.effectItems={}
    for i,r in ipairs(list) do if r.data then self.effectItems[#self.effectItems+1]=i end end
end
function R:DrawEffects(s)
    local x,w=MID.x,MID.w; self:Heading(x,HEADER_Y,w,"チャンピオン・有効な効果")
    local y=TOP
    local first=self.effectOffset or 1
    for i=first,#self.effectRows do
        local r=self.effectRows[i]; if y+r.h>BOTTOM then break end
        if r.heading then
            self:Text(x,y,w,r.h,r.heading,22,r.color)
        else
            local a=r.data
            self:Icon(x,y+4,32,a,a.kind=="cp" and a.color or C.gray)
            local points=a.kind=="cp" and cpPointText(a)
            local pointW=points and 90 or 0
            local nameW=w-43-(points and pointW+8 or 0)
            self:Text(x+42,y,nameW,r.h,a.name,25,a.timed and C.green or C.white,TEXT_ALIGN_LEFT,2)
            if points then
                local left,right=ratioParts(points)
                if left then
                    local prefix=compactRatioMetrics(left,right)
                    self:DrawCompactRatio(x+w-1-prefix.countW,y,r.h,prefix,C.muted)
                else
                    self:Text(x+w-pointW-1,y,pointW,r.h,points,25,C.muted,TEXT_ALIGN_RIGHT,1)
                end
            end
            self:AddFocus(2,a,x,y,w,r.h); self.targets[2][#self.targets[2]].sourceIndex=i
        end
        y=y+r.h
    end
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
        if type(weapon)=="number" and weapon>0 then add("武器ダメージ",str(weapon))
        elseif type(armor)=="number" and armor>0 then add("防御力",str(armor)) end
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
                lines[#lines+1]="消費  "..str(actual or cost)..(nz(resource) and "  "..resource or "")
            end
            if nz(target) then lines[#lines+1]="対象  "..format(target) end
            if type(cast)=="number" then lines[#lines+1]="詠唱時間  "..(cast>0 and str(cast/1000).."秒" or "即時") end
            if type(range)=="number" and range>0 then lines[#lines+1]="射程  "..str(range/100).."m" end
            if type(duration)=="number" and duration>0 then lines[#lines+1]="持続時間  "..str(duration/1000).."秒" end
            add("",table.concat(lines,"\n"),C.muted)
        elseif a.kind=="cp" then
            local points=cpPointText(a)
            if points then add("使用ポイント",points) end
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
function R:ShowNativePointLabels(manager,slot,status,value)
    self:HideNativePointLabels()
    local l,r=ratioParts(value)
    if not l then return end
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
        if self.nativePointParent~=parent then
            self.nativePointParent=parent
            self.nativePointLabels={}
        end
        local labels=self.nativePointLabels
        local pieces={l,"/",r}
        local widths={}
        local total=0
        for i=1,3 do
            local c=labels[i]
            if not c then
                c=wm:CreateControl(nil,parent,CT_LABEL)
                c:SetHidden(true)
                labels[i]=c
            end
            c:SetFont(i==2 and smallFont or nativeFont)
            c:SetDimensions(available,height+4)
            c:SetText(pieces[i]); c:SetMaxLineCount(1)
            c:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE)
            c:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
            c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
            c:SetDrawLayer(DL_OVERLAY)
            local red,green,blue,alpha=parent:GetColor()
            c:SetColor(red,green,blue,alpha)
            local width=c:GetTextWidth()
            if type(width)~="number" or width<=0 then return end
            widths[i]=math.ceil(width)+2; total=total+widths[i]
        end
        if total>available then return end
        local x=0
        for i,c in ipairs(labels) do
            c:ClearAnchors()
            c:SetAnchor(BOTTOMLEFT,parent,BOTTOMLEFT,x,0)
            c:SetDimensions(widths[i],height+4)
            x=x+widths[i]
        end
        -- Only blank the native text through its normal API once all labels fit.
        manager:SetStatusLabelText(slot,status,"")
        for _,c in ipairs(labels) do c:SetHidden(false) end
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
    if a.empty or self.nativeDisabled or not self.open then return false end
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
                status=loc(SI_GAMEPAD_EQUIPPED_ITEM_HEADER,"装備")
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
            local number=a.slot==(ACTION_BAR_ULTIMATE_SLOT_INDEX or 7)+1 and loc(SI_BINDING_NAME_GAMEPAD_ACTION_BUTTON_8,"アルティメット") or a.slot-(ACTION_BAR_FIRST_NORMAL_SLOT_INDEX or 2)
            status=loc(SI_GAMEPAD_SKILLS_TOOLTIP_STATUS,"アビリティ")
            value=safe(zo_strformat,SI_GAMEPAD_SKILLS_TOOLTIP_STATUS_NUMBER,number) or str(number)
        elseif a.kind=="mastery" then
            local progression=SKILLS_DATA_MANAGER and safe(SKILLS_DATA_MANAGER.GetProgressionDataByAbilityId,SKILLS_DATA_MANAGER,a.id)
            if progression then
                manager:LayoutSkillProgression(slot,progression,false)
            elseif type(a.id)=="number" and a.id>0 then
                manager:LayoutSimpleAbility(slot,a.id)
            else
                manager:LayoutTitleAndDescriptionTooltip(slot,a.name,a.desc or "")
            end
            status="クラスマスタリー"
        elseif a.kind=="cp" then
            -- The read-only armory layout, not the interactive champion editor.
            local data=CHAMPION_DATA_MANAGER and safe(CHAMPION_DATA_MANAGER.GetChampionSkillData,CHAMPION_DATA_MANAGER,a.id)
            if data then
                manager:LayoutArmoryBuildChampionSkill(slot,data)
            else
                manager:LayoutTitleAndDescriptionTooltip(slot,a.name,a.desc or "")
            end
            status="チャンピオン"
            value=cpPointText(a)
        elseif a.kind=="effect" then
            -- Standard character-effects panel isn't a movable tooltip; use
            -- the game's generic title/description layout with its effect text.
            manager:LayoutTitleAndDescriptionTooltip(slot,a.name,a.desc or "")
            status="有効な効果"
        else
            return false
        end
        if not self.scene:HasFragment(self.nativeFragment) then return false end
        if status then manager:SetStatusLabelText(slot,status,value) end
        if a.kind=="cp" and value then self:ShowNativePointLabels(manager,slot,status,value) end
        self.nativeData=a
        return true
    end)
    if ok and result then return true end
    if self.nativeOwner then self:ReleaseNativeDetail() end
    if not ok then self.nativeDisabled=true; report("純正詳細の描画",result) end
    return false
end
function R:DrawDetail(a)
    if a.empty then self:ReleaseNativeDetail() end
    if a.empty then self.detailData=nil; self.detailMax=0; return end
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
    local status="詳細"
    if a.kind=="item" then status=loc(SI_GAMEPAD_EQUIPPED_ITEM_HEADER,"装備")
    elseif a.kind=="skill" then
        local number=a.slot==(ACTION_BAR_ULTIMATE_SLOT_INDEX or 7)+1 and loc(SI_BINDING_NAME_GAMEPAD_ACTION_BUTTON_8,"アルティメット") or a.slot-(ACTION_BAR_FIRST_NORMAL_SLOT_INDEX or 2)
        status=loc(SI_GAMEPAD_SKILLS_TOOLTIP_STATUS,"アビリティ").." "..str(safe(zo_strformat,SI_GAMEPAD_SKILLS_TOOLTIP_STATUS_NUMBER,number) or number)
    elseif a.kind=="cp" then status="チャンピオン"
    elseif a.kind=="effect" then status="有効な効果"
    elseif a.kind=="mastery" then status="クラスマスタリー" end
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
        if type(level)=="number" and level>0 then meta=meta.."   レベル "..level end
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
                if a.kind=="cp" and b.title=="使用ポイント" and ratioParts(b.body) then
                    self:DrawRatio(xx,y,ww,bh,b.body,TEXT_ALIGN_LEFT,nil,b.color)
                else
                    self:Text(xx,y,ww,bh,b.body,24,b.color,TEXT_ALIGN_LEFT,48):SetVerticalAlignment(TEXT_ALIGN_TOP)
                end
                y=y+bh
            end
        end
        y=y+10
    end
    if self.detailMax>1 then self:Text(xx,SKILL_BOTTOM-29,ww,27,"右スティック  スクロール",17,C.muted,TEXT_ALIGN_RIGHT) end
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
    self:Rect(38,53,1844,1,C.line)
    self:Rect(670,HEADER_Y,1,BOTTOM-HEADER_Y,C.line); self:Rect(1167,HEADER_Y,1,BOTTOM-HEADER_Y,C.line)
    self:DrawGear(s)
    if self.effectsOn then self:DrawEffects(s) else self:DrawSkills(s) end
    local before={}
    for kind,pool in pairs(self.pools) do before[kind]=pool.used end
    if self.advancedOn then self:DrawAdvanced(s) else self:DrawStats(s) end
    self.rightControls={}
    for kind,pool in pairs(self.pools) do
        for i=before[kind]+1,pool.used do self.rightControls[#self.rightControls+1]=pool.items[i] end
    end
    self:Rect(38,1018,1844,1,C.line)
    self:Text(1540,1022,342,46,"効果："..(self.effectsOn and "オン" or "オフ").."  スタッツ："..(self.advancedOn and "オン" or "オフ"),18,C.muted,TEXT_ALIGN_RIGHT)
    self:UpdateFocus()
end
function R:UpdateFocus()
    local mainPools=self.pools; self.pools=self.focusPools
    self:ResetPool()
    local focus=self.focusCol and self.targets[self.focusCol][self.focusIndex]
    if self.effectsOn and self.focusCol==2 and self.effectSelected then
        focus=nil
        local source=self.effectItems[self.effectSelected]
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
    self.focusCol=nil; self.focusIndex=nil; self.effectSelected=nil
    self.detailData=nil; self.detailBlocks=nil; self.detailMax=0; self.detailOffset=1
end
function R:ToggleEffects()
    if not self.open then return end
    self.effectsOn=not self.effectsOn
    self.effectOffset=1; self.previousOffset=1
    self:ResetSelection(); self:Render()
end
function R:ToggleAdvanced()
    if not self.open then return end
    self.advancedOn=not self.advancedOn
    self.advOffset=0; self.scrollNext=0
    self:ResetSelection(); self:Render()
end
local function wrap(index,delta,count)
    if count<=0 then return nil end
    return (index-1+delta)%count+1
end
function R:EnsureEffectVisible()
    local source=self.effectItems[self.effectSelected]; if not source then return end
    if self.effectSelected==1 then self.effectOffset=1
    elseif source<self.effectOffset then self.effectOffset=source end
    local h=0
    for i=self.effectOffset,source do h=h+self.effectRows[i].h end
    while h>BOTTOM-TOP and self.effectOffset<source do
        h=h-self.effectRows[self.effectOffset].h; self.effectOffset=self.effectOffset+1
    end
end
function R:Move(dx,dy,held)
    if not self.open then return end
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
            self.effectSelected=nil
            if self.effectsOn and other==2 then
                local idx=self.targets[2][best].sourceIndex
                for i,source in ipairs(self.effectItems) do if idx==source then self.effectSelected=i; break end end
            end
        else return end
    elseif dy~=0 then
        if self.effectsOn and self.focusCol==2 then
            if held and #self.effectItems>0 then
                local nextIndex=math.max(1,math.min(#self.effectItems,(self.effectSelected or 1)+dy))
                if nextIndex==self.effectSelected then return end
                self.effectSelected=nextIndex
            else
                self.effectSelected=wrap(self.effectSelected or 1,dy,#self.effectItems)
            end
            if not self.effectSelected then return end
            self:EnsureEffectVisible()
        else
            local n=#self.targets[self.focusCol]
            if n==0 then return end
            if held then
                local nextIndex=math.max(1,math.min(n,self.focusIndex+dy))
                if nextIndex==self.focusIndex then return end
                self.focusIndex=nextIndex
            else
                self.focusIndex=wrap(self.focusIndex,dy,n)
            end
        end
    end
    if self.effectsOn and self.focusCol==2 and self.previousOffset~=self.effectOffset then
        self.previousOffset=self.effectOffset; self:Render()
    else self:UpdateFocus() end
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
    self.effectsOn=false; self.advancedOn=false
    self.effectOffset=1; self.previousOffset=1; self.advOffset=0; self.dirKey=0; self.actionKey=0; self.stickKey=0; self.scrollNext=0; self.inputFailed=false
    self:ResetSelection(); self:Capture(); self:MakeEffectList(self.snapshot)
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
    self.snapshot=nil; self.effectRows=nil; self.effectItems=nil; self.targets=nil; self.rightControls=nil
end
function R:Install()
    if self.installed then return end
    if not ZO_MENU_ENTRIES or not MAIN_MENU_GAMEPAD or not SCENE_MANAGER then return end
    self.keys={
        alignment=KEYBIND_STRIP_ALIGN_LEFT,
        {name="有効な効果",keybind="UI_SHORTCUT_LEFT_TRIGGER",callback=function() self:ToggleEffects() end},
        {name="高度なスタッツ",keybind="UI_SHORTCUT_RIGHT_TRIGGER",callback=function() self:ToggleAdvanced() end},
        {name=loc(SI_GAMEPAD_BACK_OPTION,"戻る"),keybind="UI_SHORTCUT_NEGATIVE",callback=function() self:Back() end},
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
    local label="ビルドシート"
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
