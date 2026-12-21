-- Chronik 8.0: read-only combat decisions, precise gear state, route refinement.
local X=XBN
local function read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c,d,e,f,g,h,i,j,k,l,m=pcall(fn,...)
    if ok then return a,b,c,d,e,f,g,h,i,j,k,l,m end
end
local function number(n) return type(n)=="number" and n==n and math.abs(n)<1e12 end
local function count(t)local n=0;for _ in pairs(t or {})do n=n+1 end;return n end
local function text(c,s)s=tostring(s or "");if c and c.lastText~=s then c:SetText(s);c.lastText=s end end
-- Native per-slot charge and poison APIs, never infer an enchantment proc.
function X.ReadWeaponStatus(hand)
    local category=read(GetActiveHotbarCategory)
    if category~=HOTBAR_CATEGORY_PRIMARY and category~=HOTBAR_CATEGORY_BACKUP then return nil end
    local backup=category==HOTBAR_CATEGORY_BACKUP
    local slot
    if hand=="Nebenhand" then
        if backup then slot=EQUIP_SLOT_BACKUP_OFF else slot=EQUIP_SLOT_OFF_HAND end
    elseif backup then slot=EQUIP_SLOT_BACKUP_MAIN else slot=EQUIP_SLOT_MAIN_HAND end
    if slot==nil or BAG_WORN==nil then return nil end
    local link=read(GetItemLink,BAG_WORN,slot,LINK_STYLE_DEFAULT)
    local empty=type(link)~="string" or link==""
    if empty then link=""end
    local hasCharges,header,description
    local enchantId
    if not empty then hasCharges,header,description=read(GetItemLinkEnchantInfo,link);enchantId=read(GetItemLinkFinalEnchantId,link)end
    local current,maximum=read(GetChargeInfoForItem,BAG_WORN,slot)
    if not empty and (not number(current) or not number(maximum)) then current=read(GetItemLinkNumEnchantCharges,link);maximum=read(GetItemLinkMaxEnchantCharges,link) end
    if empty then current,maximum=nil,nil end
    local hasPoison,poisonCount,poisonName,poisonLink=read(GetItemPairedPoisonInfo,slot)
    local poisonAffected=read(IsItemAffectedByPairedPoison,slot)
    local maxStack=type(poisonLink)=="string" and poisonLink~="" and read(GetItemLinkMaxStackSize,poisonLink) or nil
    local unique=read(GetItemUniqueId,BAG_WORN,slot);if unique and Id64ToString then unique=read(Id64ToString,unique)end
    return {slot=slot,bar=backup and 2 or 1,empty=empty,link=link,identity=type(unique)=="string" and unique or link,name=X.LinkName(link),
        enchanted=hasCharges==true or type(header)=="string" and header~="" or number(enchantId) and enchantId>0,
        header=header,description=description,current=number(current) and current>=0 and current or nil,maximum=number(maximum) and maximum>0 and maximum or nil,
        poisonKnown=hasPoison~=nil,poisoned=hasPoison==true and number(poisonCount) and poisonCount>0,poisonCount=number(poisonCount) and poisonCount or nil,
        poisonName=poisonName,poisonLink=poisonLink,maxStack=number(maxStack) and maxStack>0 and maxStack or nil,poisonAffected=poisonAffected}
end
local observations={}
function X.ObserveWeaponStatus(v)
    if not v or v.empty then return nil end
    local old=observations[v.slot];local now=X.Now();local notice,at
    if old and old.identity==v.identity then
        notice,at=old.notice,old.at
        if number(v.current) and number(old.current) and v.current<old.current then
            notice="Ladungsverbrauch −"..X.Number(old.current-v.current);at=now
        end
        if type(v.poisonLink)=="string" and v.poisonLink~="" and v.poisonLink==old.poisonLink and number(v.poisonCount) and number(old.poisonCount) and v.poisonCount<old.poisonCount then
            notice="Giftbestand −"..X.Number(old.poisonCount-v.poisonCount);at=now
        end
    end
    observations[v.slot]={identity=v.identity,current=v.current,poisonLink=v.poisonLink,poisonCount=v.poisonCount,notice=notice,at=at}
    if notice and at and now-at<5 then return notice end
end
function X.WeaponStatusMessage(v)
    if not v then return "Sonderleiste / Waffen-API nicht verfügbar",false end
    if v.empty then return "Kein Gegenstand an diesem Platz",false end
    if X.db.weaponAlerts then
        if v.maximum and v.current and v.current<=0 and not v.poisoned then return "VERZAUBERUNG LEER",true end
        if v.poisonKnown and v.poisoned and v.poisonCount<=X.db.poisonWarning then return "GIFT NIEDRIG · "..X.Number(v.poisonCount),true end
        if v.maximum and v.current and 100*v.current/v.maximum<=X.db.chargeWarning and not v.poisoned then return "LADUNGEN NIEDRIG · "..math.floor(100*v.current/v.maximum+.5).."%",true end
    end
    if v.poisoned then return v.poisonAffected==true and "Gift aktiv für diese Waffe" or "Gift ausgerüstet",false end
    if v.enchanted then return "Glyphe ausgerüstet",false end
    return "Keine gemeldete Verzauberung",false
end
-- Current cost from the ability slot, not a simulation of a player's build.
local mechanics={{"COMBAT_MECHANIC_FLAGS_MAGICKA","M",.41,.74,1},{"COMBAT_MECHANIC_FLAGS_STAMINA","A",.64,.96,.46},{"COMBAT_MECHANIC_FLAGS_HEALTH","L",1,.43,.42},{"COMBAT_MECHANIC_FLAGS_ULTIMATE","U",1,.82,.39}}
function X.SlotResourceCosts(slot,cat)
    local out={}
    if not GetSlotAbilityCost then return out end
    for _,m in ipairs(mechanics)do
        local flag=_G[m[1]]
        local cost=flag and read(GetSlotAbilityCost,slot,flag,cat)
        if number(cost) and cost>0 then
            local current=read(GetUnitPower,"player",flag)
            out[#out+1]={cost=cost,kind=m[2],r=m[3],g=m[4],b=m[5],enough=number(current) and current>=cost or nil}
            if number(current) and current<cost then out[#out].enough=false end
        end
    end
    return out
end
function X.SlotAdvice(slot,cat)
    local name=read(GetSlotName,slot,cat)
    if not name or name=="" or read(IsSlotUsed,slot,cat)==false then return nil end
    local cd=read(GetSlotCooldownInfo,slot,cat);local remaining=read(GetActionSlotEffectTimeRemaining,slot,cat)
    local duration=read(GetActionSlotEffectDuration,slot,cat)
    local usable=read(IsSlotUsable,slot,cat)
    local costs=X.SlotResourceCosts(slot,cat)
    local lacking=false;for _,p in ipairs(costs)do if p.enough==false then lacking=true end end
    local ready=number(cd) and cd<=0 and usable~=false and not lacking
    local monitored=number(remaining) and number(duration) and duration>0
    local refresh=monitored and remaining<=X.db.rotationRefresh*1000
    local reason
    if lacking then reason="Ressourcen fehlen"
    elseif number(cd) and cd>0 then reason=string.format("CD %.1fs",cd/1000)
    elseif usable==false then reason="Nicht verfügbar"
    elseif not ready then reason="Status unbekannt"
    elseif monitored and remaining>0 then reason=string.format("Effekt %.1fs",remaining/1000)
    else reason="Bereit" end
    return {slot=slot,name=X.Clean(name),ready=ready,monitored=monitored,remaining=remaining,refresh=refresh,reason=reason,costs=costs}
end
function X.RecommendRotation(slots,index,cat)
    if not slots or #slots==0 then return nil end
    index=math.floor(X.Clamp(index or 1,1,#slots))
    local first,ordinary,expiring,lasting;local advice={}
    for offset=0,#slots-1 do
        local i=(index+offset-1)%#slots+1
        local v=advice[slots[i]];if v==nil then v=X.SlotAdvice(slots[i],cat) or false;advice[slots[i]]=v end
        if v then v=X.Copy(v)end
        if v then
            v.index=i;first=first or v
            if v.ready then
                if v.refresh and not expiring then expiring=v
                elseif not v.monitored and not ordinary then ordinary=v
                elseif not lasting then lasting=v end
            end
        end
        if X.db.rotationMode=="Reihenfolge" then return first end
    end
    return expiring or ordinary or lasting or first
end
-- Bounded 2-opt optimization of a straight-line path in normalized map units.
-- No terrain or walking-time claims, no automated movement.
function X.RouteLength(route,x,y)
    local length=0
    for _,p in ipairs(route)do length=length+math.sqrt(X.Distance2(x,y,p.x,p.y));x,y=p.x,p.y end
    return length
end
function X.RefineRoute(route,x,y)
    local out={};for i,p in ipairs(route or {})do out[i]=p end
    local n=#out
    for _=1,4 do
        local improved=false
        for i=1,n-1 do
            local px,py=x,y;if i>1 then px,py=out[i-1].x,out[i-1].y end
            for j=i+1,n do
                local a,b=out[i],out[j]
                local old=math.sqrt(X.Distance2(px,py,a.x,a.y))
                local new=math.sqrt(X.Distance2(px,py,b.x,b.y))
                if j<n then local c=out[j+1];old=old+math.sqrt(X.Distance2(b.x,b.y,c.x,c.y));new=new+math.sqrt(X.Distance2(a.x,a.y,c.x,c.y))end
                if new+1e-8<old then
                    local lo,hi=i,j;while lo<hi do out[lo],out[hi]=out[hi],out[lo];lo=lo+1;hi=hi-1 end
                    improved=true
                end
            end
        end
        if not improved then break end
    end
    return out
end
-- Count planned set pieces separately for the two weapon bars. Only concrete
-- two-handed links count twice; unspecified weapons make the plan incomplete.
function X.PlannedSetCounts(build,bar)
    local slots=build and build.slots or {};local result={};local conflicts={}
    local function add(key,weight)
        local g=slots[key];if not g or not number(g.id) or g.id<=0 then return end
        result[g.id]=(result[g.id] or 0)+weight
    end
    for _,def in ipairs(X.slotDefs)do if def[1]~="main" and def[1]~="off" and def[1]~="main2" and def[1]~="off2"then add(def[1],1)end end
    local main=bar==2 and "main2" or "main";local off=bar==2 and "off2" or "off"
    local g=slots[main];local equip=g and g.link and g.link~="" and read(GetItemLinkEquipType,g.link)
    local two=EQUIP_TYPE_TWO_HAND~=nil and equip==EQUIP_TYPE_TWO_HAND
    add(main,two and 2 or 1)
    if not two then add(off,1) elseif slots[off] then conflicts[#conflicts+1]="Zweihandwaffe und Nebenhand gleichzeitig geplant"end
    if g and (not equip or equip==0) then conflicts[#conflicts+1]="Hauptwaffentyp nicht festgelegt; nur ein Teil gezählt"end
    return result,conflicts
end
function X.ShowPlannedSets()
    for bar=1,2 do
        local counts,notes=X.PlannedSetCounts(X.Build(),bar)
        X.Say("Geplante Setboni · Waffenleiste "..bar)
        local ids={};for id in pairs(counts)do ids[#ids+1]=id end;table.sort(ids)
        if #ids==0 then X.Say("Keine Setziele geplant.")end
        for _,id in ipairs(ids)do
            X.Say(X.SetName(id).." · "..counts[id].." geplante Teile")
            local has,_,n=read(GetItemSetInfo,id)
            if has and GetItemSetBonusInfo then
                for i=1,math.min(tonumber(n) or 0,15)do
                    local required,desc,perfect=read(GetItemSetBonusInfo,id,i)
                    if number(required) and type(desc)=="string" then X.Say((counts[id]>=required and not perfect and "[Geplant] " or perfect and "[Perfektionierung prüfen] " or "[Fehlt] ")..required.." · "..desc)end
                end
            end
        end
        for _,note in ipairs(notes)do X.Say(note)end
    end
end
-- Boss mechanic observation: only actual delivered cast-start events, never
-- predict a mechanic or present a cast duration from an assumed hitValue.
function X.ObserveBossCast(_,result,isError,ability,_,_,sourceName,sourceType,_,_,_,_,_,_,_,_,abilityId)
    if not X.db or not X.db.bossMechanics or isError or ACTION_RESULT_BEGIN==nil or result~=ACTION_RESULT_BEGIN or not X.InCombat() or not X.HudShowing() then return end
    if type(sourceName)~="string" or sourceName=="" or type(ability)~="string" or ability=="" or sourceType==COMBAT_UNIT_TYPE_PLAYER or sourceType==COMBAT_UNIT_TYPE_PLAYER_PET then return end
    local source=X.Normalize(sourceName);local tag
    for i=1,6 do local candidate="boss"..i;if read(DoesUnitExist,candidate)==true and X.Normalize(read(GetUnitName,candidate))==source then tag=candidate;break end end
    if not tag then return end
    local name=X.Clean(ability):sub(1,100);local now=X.Now()
    X.bossCast=X.bossCast or {}
    local prev=X.bossCast[tag]
    if prev and prev.name==name and now-prev.at<.2 then return end
    X.bossCast[tag]={name=name,source=source,at=now}
    local zone=read(GetPlayerActiveZoneName)
    if type(zone)~="string" or zone=="" then return end
    local key=X.Normalize(zone)..":"..source
    local log=X.db.bossCombatLog
    if not log[key] and count(log)>=120 then return end
    local entry=log[key] or {zone=zone,boss=X.Clean(sourceName),abilities={}};log[key]=entry
    local id=number(abilityId) and abilityId>0 and tostring(abilityId) or X.Normalize(name)
    if not entry.abilities[id] and count(entry.abilities)>=40 then return end
    local a=entry.abilities[id] or {name=name,count=0};entry.abilities[id]=a;a.count=a.count+1
end
function X.BossCastText(tag,name)
    local a=X.bossCast and X.bossCast[tag]
    if not X.db.bossMechanics or not a or a.source~=X.Normalize(name) or X.Now()-a.at>4 or not X.InCombat() then return "" end
    return a.name
end
function X.ShowBossMechanics()
    local g=X.DungeonSelection()
    if not g then X.Say("Dungeon auswählen.");return end
    local found=false
    for _,entry in pairs(X.db.bossCombatLog)do
        if X.Normalize(entry.zone)==X.Normalize(g.name) then
            found=true;X.Say(entry.boss.." · beobachtete Fähigkeiten")
            local rows={};for _,a in pairs(entry.abilities)do rows[#rows+1]=a end
            table.sort(rows,function(a,b)return a.count>b.count or a.count==b.count and a.name<b.name end)
            for _,a in ipairs(rows)do X.Say(a.name.." · "..a.count.."× gemeldet")end
        end
    end
    if not found then X.Say("Noch keine in diesem Dungeon gemeldete Boss-Fähigkeit gespeichert.")end
end
