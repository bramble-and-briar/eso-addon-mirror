-- Aether: read-only character analysis and explicit, player-controlled navigation.
local X=XBN
local function text(c,s)
    s=tostring(s or "")
    if c.lastText~=s then c:SetText(s);c.lastText=s end
end
local function visible(id,show)
    local f=X.frames[id];if not f then return false end
    local p=X.Layout()[id];local on=X.db.hud and X.db.theme~="ESO" and p and X.FrameAllowed(id) and show
    f.root:SetHidden(not on);return on
end
local function normal(v) return type(v)=="number" and v==v and math.abs(v)<1e10 end
local function nowStamp() return GetTimeStamp and GetTimeStamp() or 0 end
local function stat(defs)
    if not GetPlayerStat or STAT_BONUS_OPTION_APPLY_BONUS==nil then return nil end
    for _,key in ipairs(defs) do
        if _G[key]~=nil then
            local ok,v=pcall(GetPlayerStat,_G[key],STAT_BONUS_OPTION_APPLY_BONUS)
            if ok and normal(v) then return v end
        end
    end
end
-- Current character only; values are authoritative sheet values as exposed by the game.
X.statDefs={
    {key="weapon",name="Waffenschaden",ids={"STAT_POWER","STAT_WEAPON_AND_SPELL_DAMAGE"}},
    {key="spell",name="Magieschaden",ids={"STAT_SPELL_POWER","STAT_WEAPON_AND_SPELL_DAMAGE"}},
    {key="physicalPen",name="Phys. Durchdringung",ids={"STAT_PHYSICAL_PENETRATION","STAT_OFFENSIVE_PENETRATION"}},
    {key="spellPen",name="Mag. Durchdringung",ids={"STAT_SPELL_PENETRATION","STAT_OFFENSIVE_PENETRATION"}},
    {key="physicalResist",name="Phys. Resistenz",ids={"STAT_PHYSICAL_RESIST"}},
    {key="spellResist",name="Mag. Resistenz",ids={"STAT_SPELL_RESIST"}},
    {key="critResist",name="Krit. Resistenz",ids={"STAT_CRITICAL_RESISTANCE"}},
    {key="critRating",name="Waffen-Krit. Wert",ids={"STAT_CRITICAL_STRIKE"}},
    {key="spellCritRating",name="Magie-Krit. Wert",ids={"STAT_SPELL_CRITICAL"}},
    {key="magickaRegen",name="Magicka-Reg.",ids={"STAT_MAGICKA_REGEN_COMBAT"}},
    {key="staminaRegen",name="Ausdauer-Reg.",ids={"STAT_STAMINA_REGEN_COMBAT"}},
    {key="healthRegen",name="Leben-Reg.",ids={"STAT_HEALTH_REGEN_COMBAT"}},
}
function X.ReadCharacterStats()
    local out={}
    for _,v in ipairs(X.statDefs) do
        local n=stat(v.ids)
        if normal(n) then out[v.key]=n end
    end
    return out
end
function X.SaveBuildSnapshot()
    local current=X.ReadCharacterStats()
    if not next(current) then X.Say("Charakterwerte sind über diese ESO-API nicht verfügbar.");return false end
    local b=X.Build()
    b.snapshot={values=current,character=GetUnitName and X.Clean(GetUnitName("player")) or "",bar=GetActiveHotbarCategory and GetActiveHotbarCategory() or 0,time=nowStamp()}
    X.Say("Aktuelle Charakterwerte im Build "..b.name.." gespeichert.");return true
end
function X.CompareStats(current,base)
    local out={}
    for _,def in ipairs(X.statDefs) do
        local v=current and current[def.key];local o=base and base[def.key]
        out[#out+1]={key=def.key,name=def.name,value=v,baseline=o,delta=normal(v) and normal(o) and (v-o) or nil}
    end
    return out
end
function X.DuplicateBuild(name)
    name=X.Trim(name):sub(1,48)
    if name=="" or X.db.profiles[name] then return false end
    local n=0 for _ in pairs(X.db.profiles) do n=n+1 end
    if n>=30 then return false end
    local b=X.Copy(X.Build());b.name=name;X.db.profiles[name]=b;X.db.active=name;X.Changed();return true
end
function X.RenameBuild(name)
    name=X.Trim(name):sub(1,48);local old=X.db.active
    if name=="" or name==old or X.db.profiles[name] then return false end
    local b=X.Build();b.name=name;X.db.profiles[old]=nil;X.db.profiles[name]=b;X.db.active=name;if X.db.compareBuild==old then X.db.compareBuild=name end;X.Changed();return true
end
function X.MissingTasks()
    local out={}
    for _,def in ipairs(X.slotDefs) do
        local goal=X.Build().slots[def[1]]
        if goal and not X.MatchesSlot(def[1],goal) then
            out[#out+1]={key="slot:"..def[1],name=X.GoalName(goal),detail=def[2],current=0,max=1,category="Ausrüstung"}
        end
    end
    local materials={}
    for k,g in pairs(X.Build().materials) do
        local have=X.MaterialCount(g);local need=math.max(0,(g.quantity or 0)-have)
        if need>0 then materials[#materials+1]={key="material:"..k,name=g.name,detail="Fehlen: "..X.Number(need),current=have,max=g.quantity,category="Material"} end
    end
    table.sort(materials,function(a,b)return X.Normalize(a.name)<X.Normalize(b.name) end)
    for _,v in ipairs(materials) do out[#out+1]=v end
    return out
end
function X.TrackTask(key)
    for _,v in ipairs(X.MissingTasks()) do
        if v.key==key then X.db.search=v.name;X.db.pins=true;X.db.filters[v.category]=true;X.Changed();X.Say("Karte sucht: "..v.name);return true end
    end
    return false
end
-- Real loot/inventory status. Do not equate occupied bag slots with individual items.
function X.UtilityValues()
    local used,bag
    if BAG_BACKPACK~=nil and GetNumBagUsedSlots and GetBagSize then
        local ok,u=pcall(GetNumBagUsedSlots,BAG_BACKPACK);local ok2,b=pcall(GetBagSize,BAG_BACKPACK)
        if ok and ok2 and normal(u) and normal(b) and b>0 then used=u;bag=b end
    end
    local min,armorCount
    if BAG_WORN~=nil and GetItemCondition and DoesItemHaveDurability then
        armorCount=0
        for _,def in ipairs(X.slotDefs) do
            local slot=_G[def[3]]
            if slot~=nil then
                local ok,has=pcall(DoesItemHaveDurability,BAG_WORN,slot)
                if ok and has then
                    local good,c=pcall(GetItemCondition,BAG_WORN,slot)
                    if good and normal(c) and c>=0 and c<=100 then min=math.min(min or c,c);armorCount=armorCount+1 end
                end
            end
        end
    end
    local latency
    if GetLatency then local ok,v=pcall(GetLatency);if ok and normal(v) and v>=0 then latency=v end end
    return used,bag,min,armorCount,latency
end
function X.UnitShield(unit)
    local flag=COMBAT_MECHANIC_FLAGS_HEALTH or POWERTYPE_HEALTH
    if not GetUnitAttributeVisualizerEffectInfo or ATTRIBUTE_VISUAL_POWER_SHIELDING==nil or STAT_MITIGATION==nil or ATTRIBUTE_HEALTH==nil or flag==nil then return nil end
    local ok,v,max=pcall(GetUnitAttributeVisualizerEffectInfo,unit,ATTRIBUTE_VISUAL_POWER_SHIELDING,STAT_MITIGATION,ATTRIBUTE_HEALTH,flag)
    if ok and normal(v) and v>0 then return v,normal(max) and max or nil end
end
-- Historical report only from game-supplied events; bounded, never stores identities.
function X.AddFightAbility(f,ability,amount,abilityId,kind,critical,tick)
    if not f or not normal(amount) or amount<=0 then return end
    if not f.ability then f.ability={};f.abilityCount=0 end
    local name=X.Trim(ability):sub(1,100);if name=="" then name="Unbekannte Fähigkeit" end
    local key=type(abilityId)=="number" and abilityId>0 and ("id:"..abilityId) or ("name:"..name)
    if not f.ability[key] and f.abilityCount>=48 then key="other";name="Weitere Fähigkeiten" end
    if not f.ability[key] then
        f.ability[key]={name=name,id=type(abilityId)=="number" and abilityId or nil,damage=0,heal=0,incoming=0,hits=0,crits=0,dotHits=0,biggest=0,healHits=0,healCrits=0,incomingHits=0}
        f.abilityCount=f.abilityCount+1
    end
    local a=f.ability[key];kind=kind or "damage"
    if kind=="damage" then
        a.damage=a.damage+amount;a.hits=a.hits+1;a.biggest=math.max(a.biggest,amount)
        if critical then a.crits=a.crits+1 end;if tick then a.dotHits=a.dotHits+1 end
        f.biggest=math.max(f.biggest or 0,amount)
    elseif kind=="heal" then a.heal=a.heal+amount;a.healHits=a.healHits+1;if critical then a.healCrits=a.healCrits+1 end
    elseif kind=="incoming" then a.incoming=a.incoming+amount;a.incomingHits=a.incomingHits+1 end
end
function X.StoreFight(f)
    if not f or f.saved or not f.ended or (f.damage<=0 and f.heal<=0 and f.incoming<=0 and (f.receivedHeal or 0)<=0) or not X.db then return false end
    f.saved=true
    local duration=math.max(1,f.ended-f.start)
    local abilities={}
    for _,a in pairs(f.ability or {}) do abilities[#abilities+1]=X.Copy(a) end
    table.sort(abilities,function(a,b)return a.damage>b.damage or a.damage==b.damage and a.name<b.name end)
    local record={build=f.build or X.db.active,time=nowStamp(),duration=math.floor(duration+.5),damage=f.damage,heal=f.heal,incoming=f.incoming,hits=f.hits,crits=f.crits,biggest=f.biggest or 0,dps=math.floor(f.damage/duration+.5),hps=math.floor(f.heal/duration+.5),abilities=abilities,timeline=X.Copy(f.timeline or {}),receivedHeal=f.receivedHeal or 0,pvp=f.pvp==true}
    if X.RecordSessionFight then X.RecordSessionFight(record)end
    table.insert(X.db.combatHistory,1,record)
    while #X.db.combatHistory>100 do table.remove(X.db.combatHistory) end
    X.db.dpsLast={damage=record.damage,heal=record.heal,incoming=record.incoming,hits=record.hits,crits=record.crits,dps=record.dps,hps=record.hps,average=record.dps,seconds=record.duration,ended=true}
    local r=X.db.dpsRecords
    if (r.bestDPS or 0)>0 and record.dps>r.bestDPS and X.PlayCue then X.PlayCue("record")end
    r.count=(r.count or 0)+1;r.bestDPS=math.max(r.bestDPS or 0,record.dps);r.bestDamage=math.max(r.bestDamage or 0,record.damage);r.longest=math.max(r.longest or 0,record.duration)
    r.bestHit=math.max(r.bestHit or 0,record.biggest)
    local key=X.Trim(record.build):sub(1,48);local records=X.db.buildCombatRecords
    local count=0;for _ in pairs(records)do count=count+1 end
    if records[key] or count<60 then
        local v=records[key] or {fights=0,damage=0,heal=0,incoming=0,bestDPS=0,duration=0,bestHit=0};records[key]=v
        v.fights=v.fights+1;v.damage=v.damage+record.damage;v.heal=v.heal+record.heal;v.incoming=v.incoming+record.incoming
        v.duration=v.duration+record.duration;v.bestDPS=math.max(v.bestDPS,record.dps);v.bestHit=math.max(v.bestHit,record.biggest)
    end
    X.db.reportIndex=1;X.db.reportAbilityPage=1;return true
end
function X.LoadDPSRecords()
    local r=X.db.dpsRecords
    if r.migrated then return end
    for _,v in ipairs(X.db.combatHistory)do
        r.bestDPS=math.max(r.bestDPS or 0,v.dps or 0);r.bestDamage=math.max(r.bestDamage or 0,v.damage or 0)
        r.longest=math.max(r.longest or 0,v.duration or 0);r.bestHit=math.max(r.bestHit or 0,v.biggest or 0)
    end
    r.count=math.max(r.count or 0,#X.db.combatHistory);r.migrated=true
    local v=X.db.combatHistory[1]
    if v and not X.db.dpsLast.damage then X.db.dpsLast={damage=v.damage,heal=v.heal,incoming=v.incoming,hits=v.hits,crits=v.crits,dps=v.dps,hps=v.hps,average=v.dps,seconds=v.duration,ended=true} end
end
function X.ReportRecord()
    local a=X.db.combatHistory
    if #a==0 then return nil end
    local index=math.floor(X.Clamp(X.db.reportIndex or 1,1,#a));X.db.reportIndex=index
    return a[index],index
end
function X.ReportStep(delta)
    X.db.reportIndex=(X.db.reportIndex or 1)+delta;X.db.reportAbilityPage=1
    X.ReportRecord();X.UpdateFightReport()
end
-- Manual route planner. Coordinates and distance units belong to the normalized map.
function X.FarmTarget(map)
    local tour=X.db.farmTour
    if not tour or tour.map~=map then return nil end
    return tour.points[tour.index]
end
function X.StartFarmTour()
    local map,x,y=X.Position()
    if not map then X.Say("Spielerkarte nicht verfügbar.");return false end
    local points=X.GetPoints(map)
    local unique,seen={},{}
    for _,p in ipairs(points) do
        if X.ValidPosition(p.x,p.y) then
            local key=string.format("%.3f/%.3f",p.x,p.y)
            if not seen[key] then
                seen[key]=true;unique[#unique+1]={x=p.x,y=p.y,name=p.name,category=p.category,source=p.source}
            end
        end
    end
    local route=X.NearRoute(unique,x,y,math.floor(X.Clamp(X.db.tourLength or 10,2,20)))
    if #route==0 then X.Say("Keine passenden Fundstellen auf dieser Karte.");return false end
    if X.db.routeOptimize and X.RefineRoute then route=X.RefineRoute(route,x,y)end
    X.db.farmTour={map=map,index=1,points=route};X.Changed();X.Say("Farm-Tour: "..#route.." Ziele. Keine garantierten Spawns.")
    X.SetFarmWaypoint();return true
end
function X.SetFarmWaypoint()
    local map=X.Position();local p=map and X.FarmTarget(map)
    if not p then X.Say("Keine aktive Tour-Station auf dieser Karte.");return false end
    if not PingMap or MAP_PIN_TYPE_PLAYER_WAYPOINT==nil or MAP_TYPE_LOCATION_CENTERED==nil then X.Say("Wegpunkt-API nicht verfügbar.");return false end
    PingMap(MAP_PIN_TYPE_PLAYER_WAYPOINT,MAP_TYPE_LOCATION_CENTERED,p.x,p.y);return true
end
function X.AdvanceFarmTour()
    local t=X.db.farmTour;local map=X.Position()
    if not t or t.map~=map or not t.points[t.index] then X.Say("Keine aktive Tour auf dieser Spielerkarte.");return false end
    t.index=t.index+1;X.Changed()
    if t.index>#t.points then X.Say("Farm-Tour abgeschlossen.");return true end
    X.SetFarmWaypoint();return true
end
function X.ClearFarmTour()
    X.db.farmTour={map=0,index=1,points={}};X.Changed()
end
function X.Bearing(dx,dy)
    -- Map north points up. Return a clockwise compass angle and label, not a 3D-world bearing.
    local angle
    if dx==0 and dy==0 then return 0,"Hier" end
    if math.atan2 then angle=math.atan2(dx,-dy)
    elseif dy==0 then angle=dx>=0 and math.pi/2 or -math.pi/2
    else
        angle=math.atan(dx/(-dy))
        if -dy<0 then angle=angle+(dx>=0 and math.pi or -math.pi) end
    end
    local names={"N","NO","O","SO","S","SW","W","NW"}
    local index=math.floor(((angle%(2*math.pi))/(2*math.pi))*8+.5)%8+1
    return angle,names[index]
end
function X.CreateAdvanced(label,texture,rect,anch,bar,updateBar)
    local f=X.frames.stats
    f.info=label(f.root,16,41,598,26,21);f.rows={}
    for i,def in ipairs(X.statDefs) do
        local column=math.floor((i-1)/6);local row=(i-1)%6;local x=16+column*300;local y=82+row*55
        local bg=rect(f.root,x,y,286,49,.027,.045,.060,.92)
        local name=label(f.root,x+7,y,272,21,19);name:SetText(def.name)
        local val=label(f.root,x+7,y+20,167,29,25)
        local delta=label(f.root,x+175,y+20,102,29,22);delta:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        f.rows[i]={bg=bg,name=name,value=val,delta=delta}
    end
    f.footer=label(f.root,16,412,598,25,18)
    local c=X.frames.checklist
    c.meta=label(c.root,15,43,470,27,22);c.rows={}
    for i=1,5 do
        local y=78+(i-1)*49
        local icon=texture(c.root,14,y+3,38,38)
        local name=label(c.root,60,y,420,26,23)
        local detail=label(c.root,60,y+25,420,22,18)
        c.rows[i]={icon=icon,name=name,detail=detail}
    end
    local r=X.frames.report
    r.summary=label(r.root,16,42,538,32,23)
    r.values=label(r.root,16,76,538,30,22)
    r.rows={}
    for i=1,5 do
        local y=116+(i-1)*50
        local name=label(r.root,16,y,538,23,20)
        local progress=bar(r.root,16,y+24,538,23,.68,.49,.20)
        r.rows[i]={name=name,bar=progress}
    end
    r.footer=label(r.root,16,373,538,24,18)
    local u=X.frames.utility
    u.bag=bar(u.root,13,39,294,31,.27,.68,.63)
    u.armor=label(u.root,13,76,294,29,23)
    u.latency=label(u.root,13,111,294,28,21)
    local nav=X.frames.route
    nav.arrow=texture(nav.root,12,39,50,50,X.art.."route_arrow.dds");nav.arrow:SetHidden(true)
    local p=X.frames.player;local t=X.frames.target
    p.shield=label(p.root,344,9,119,35,20);p.shield:SetHorizontalAlignment(TEXT_ALIGN_RIGHT);p.shield:SetColor(.49,.84,1,1);p.shield:SetHidden(true)
    t.shield=label(t.root,344,9,119,35,20);t.shield:SetHorizontalAlignment(TEXT_ALIGN_RIGHT);t.shield:SetColor(.49,.84,1,1);t.shield:SetHidden(true)
    X.advUpdateBar=updateBar
end
function X.UpdateStatPanel()
    local f=X.frames.stats;if not f or not f.rows then return end
    if not visible("stats",X.HudShowing() and X.db.statsOpen and not (X.db.combatFocus and X.InCombat())) then return end
    local base=X.db.profiles[X.db.compareBuild or X.db.active];local snapshot=base and base.snapshot
    local values=X.ReadCharacterStats()
    text(f.info,snapshot and ("Vergleich: "..base.name.." · "..snapshot.character) or ("Aktuell: "..X.db.active.." · noch kein Referenzwert"))
    local rows=X.CompareStats(values,snapshot and snapshot.values)
    for i,row in ipairs(f.rows) do
        local v=rows[i]
        text(row.value,normal(v.value) and X.Number(v.value) or "—")
        if normal(v.delta) then
            local d=v.delta;text(row.delta,(d>0 and "+" or "")..X.Number(d))
            row.delta:SetColor(d>0 and .44 or d<0 and 1 or .73,d>0 and 1 or d<0 and .43 or .79,.63,1)
        else text(row.delta,"—");row.delta:SetColor(.72,.79,.84,1) end
    end
    text(f.footer,"Vergleich: eigene, vom Spiel gelieferte Werte · Buffs können sie verändern.")
end
function X.UpdateChecklist()
    local f=X.frames.checklist;if not f or not f.rows then return end
    if not visible("checklist",X.HudShowing() and X.db.checklistOpen and not (X.db.combatFocus and X.InCombat())) then return end
    local tasks=X.MissingTasks();local pages=math.max(1,math.ceil(#tasks/5))
    local page=math.floor(X.Clamp(X.db.taskPage or 1,1,pages));X.db.taskPage=page
    text(f.meta,X.db.active.." · "..#tasks.." offene Ziele · "..page.."/"..pages)
    for i,row in ipairs(f.rows) do
        local v=tasks[(page-1)*5+i]
        for _,control in pairs(row) do control:SetHidden(not v) end
        if v then X.SetTextureCached(row.icon,X.PinTexture(v.category));text(row.name,v.name);text(row.detail,v.detail.."  ·  "..X.Number(v.current).."/"..X.Number(v.max)) end
    end
end
function X.ChecklistStep(delta)
    X.db.taskPage=math.floor(X.Clamp((X.db.taskPage or 1)+delta,1,math.max(1,math.ceil(#X.MissingTasks()/5))));X.UpdateChecklist()
end
local metricKeys={Schaden="damage",Heilung="heal",Erlitten="incoming"}
function X.ReportAbilities(record)
    local metric=metricKeys[X.db.reportMetric] or "damage";local rows={}
    for _,a in ipairs(record and record.abilities or {})do if (a[metric] or 0)>0 then rows[#rows+1]=a end end
    table.sort(rows,function(a,b)local av,bv=a[metric] or 0,b[metric] or 0;return av==bv and a.name<b.name or av>bv end)
    return rows,metric
end
function X.ReportAbilityStep(delta)
    local rows=X.ReportAbilities(X.ReportRecord())
    X.db.reportAbilityPage=math.floor(X.Clamp((X.db.reportAbilityPage or 1)+delta,1,math.max(1,math.ceil(#rows/5))))
    X.UpdateFightReport()
end
function X.ShowAbilityBreakdown()
    local r=X.ReportRecord();if not r then X.Say("Kein gespeicherter Kampf.");return end
    local rows,metric=X.ReportAbilities(r)
    X.Say("Kampfbericht · "..(r.build or "Ältere Messung").." · "..X.db.reportMetric)
    for _,a in ipairs(rows)do
        local total=a[metric] or 0;local n=metric=="heal" and a.healHits or metric=="incoming" and a.incomingHits or a.hits
        local crit=metric=="heal" and a.healCrits or metric=="damage" and a.crits or nil
        local suffix=(n and n>0) and (" · "..n.." Treffer · Ø "..X.Number(total/n)..(crit and (" · Krit "..math.floor(100*crit/n+.5).."%") or "")) or ""
        X.Say(a.name.." · "..X.Number(total)..suffix)
    end
end
function X.ShowBuildCombatRecords()
    local v=X.db.buildCombatRecords[X.db.active]
    if not v then X.Say("Keine neuen Kampfmessungen für "..X.db.active..".");return end
    X.Say(X.db.active.." · "..v.fights.." Kämpfe · DPS-Rekord "..X.Number(v.bestDPS).." · Gesamtschaden "..X.Number(v.damage).." · größter Treffer "..X.Number(v.bestHit))
end
function X.UpdateFightReport()
    local f=X.frames.report;if not f or not f.rows then return end
    if not visible("report",X.HudShowing() and X.db.reportOpen and not (X.db.combatFocus and X.InCombat())) then return end
    local r,index=X.ReportRecord();local abilities,metric=X.ReportAbilities(r)
    local page=math.floor(X.Clamp(X.db.reportAbilityPage or 1,1,math.max(1,math.ceil(#abilities/5))));X.db.reportAbilityPage=page
    text(f.title,"Kampfbericht"..(r and (" · "..index.."/"..#X.db.combatHistory.." · "..X.db.reportMetric) or ""))
    text(f.summary,r and ("Ø DPS "..X.Number(r.dps).."  ·  Ø HPS "..X.Number(r.hps)) or "Noch kein abgeschlossener Kampf erfasst.")
    text(f.values,r and ((r.build or "Ältere Messung").." · "..r.duration.." s · Treffer "..X.Number(r.biggest)) or "")
    for i,row in ipairs(f.rows) do
        local a=abilities[(page-1)*5+i]
        row.name:SetHidden(not a);row.bar.base:SetHidden(not a);row.bar.text:SetHidden(not a)
        if row.bar.pct then row.bar.pct:SetHidden(not a) end
        if a then
            local crit=metric=="damage" and a.crits or metric=="heal" and a.healCrits or nil
            local hits=metric=="damage" and a.hits or metric=="heal" and a.healHits or a.incomingHits
            local suffix=crit and hits and hits>0 and (" · Krit "..math.floor(100*crit/hits+.5).."%") or ""
            text(row.name,a.name..suffix);X.advUpdateBar(row.bar,a[metric],r[metric] or 0)
        end
    end
    text(f.footer,r and ("Gesamt "..X.Number(r[metric] or 0).." · Fähigkeiten "..page.."/"..math.max(1,math.ceil(#abilities/5))) or "")
end
function X.UpdateUtility()
    local f=X.frames.utility;if not f or not f.bag then return end
    if not visible("utility",X.HudShowing() and X.db.utilityHUD) then return end
    local used,bag,armor,count,ping=X.UtilityValues()
    X.advUpdateBar(f.bag,used,bag)
    text(f.armor,armor and "Rüstung min. "..X.Number(armor).."%" or "Rüstung: —")
    f.armor:SetColor(armor and armor<=20 and 1 or .83,armor and armor<=20 and .45 or .91,.68,1)
    text(f.latency,ping and "Latenz  "..X.Number(ping).." ms" or "Latenz: —")
end
function X.UpdateShields()
    if not X.hudReady then return end
    for _,v in ipairs({{"player","player",342,222},{"target","reticleover",342,222}}) do
        local f=X.frames[v[1]]
        if f and f.shield then
            local value=not f.root:IsHidden() and X.db.showShield and X.UnitShield(v[2]) or nil
            f.shield:SetHidden(not value)
            if value then text(f.shield,"S "..X.Number(value)) end
            local w=value and v[4] or v[3]
            if f.shieldTitleWidth~=w then f.title:SetDimensions(w,35);f.shieldTitleWidth=w end
        end
    end
end
