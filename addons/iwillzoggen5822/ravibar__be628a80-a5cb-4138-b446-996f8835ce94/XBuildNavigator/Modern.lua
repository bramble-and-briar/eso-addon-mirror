-- Nexus: new read-only presentation modules. No protected gameplay actions.
local X=XBN
local function text(c,s)
    s=tostring(s or "")
    if c.lastText~=s then c:SetText(s);c.lastText=s end
end
local function visible(id,show)
    local f=X.frames[id]
    if not f then return false end
    local p=X.Layout()[id]
    local on=X.db.hud and X.db.theme~="ESO" and p and X.FrameAllowed(id) and show
    f.root:SetHidden(not on);return on
end
local function color(c,r,g,b) c:SetColor(r,g,b,1) end
function X.CreateModern(label,texture,rect,anch,bar,updateBar)
    local f=X.frames.meter
    f.title:SetFont("$(GAMEPAD_BOLD_FONT)|26|soft-shadow-thick")
    f.dps=label(f.root,16,44,160,50,37)
    f.hps=label(f.root,185,44,160,50,37)
    f.dpsName=label(f.root,16,95,160,27,19);f.dpsName:SetText("DPS · 5 Sek.")
    f.hpsName=label(f.root,185,95,160,27,19);f.hpsName:SetText("HPS · 5 Sek.")
    color(f.dps,1,.78,.46);color(f.hps,.43,1,.73)
    f.crit=bar(f.root,16,126,328,30,.33,.62,.87)
    f.total=label(f.root,16,160,328,25,21)
    f.incoming=label(f.root,16,186,328,25,20)
    local plan=X.frames.plan
    plan.body:SetHidden(true)
    plan.gearLabel=label(plan.root,15,41,350,24,20);plan.gearLabel:SetText("Ausrüstung")
    plan.gearBar=bar(plan.root,15,65,350,31,.20,.63,.77)
    plan.materialLabel=label(plan.root,15,101,350,24,20);plan.materialLabel:SetText("Materialziele")
    plan.materialBar=bar(plan.root,15,125,350,31,.33,.67,.40)
    local a=X.frames.alert;a.title:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    a.title:SetDimensions(430,31)
    a.line=label(a.root,15,37,430,26,22);a.line:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    local q=X.frames.quickslot
    q.title:SetDimensions(156,27);q.title.baseFont=20
    q.icon=texture(q.root,14,39,62,62)
    q.value=label(q.root,84,38,86,34,25)
    q.timer=label(q.root,84,72,86,30,23)
    local r=X.frames.route
    r.icon=texture(r.root,12,39,50,50)
    r.name=label(r.root,68,35,240,32,23)
    r.info=label(r.root,68,67,240,26,19)
    local l=X.frames.loot;l.rows={}
    for i=1,3 do
        local y=37+(i-1)*29
        l.rows[i]={icon=texture(l.root,12,y+1,26,26),name=label(l.root,43,y,252,28,21),qty=label(l.root,297,y,53,28,22)}
    end
    local lex=X.frames.lexicon
    lex.summary=label(lex.root,15,42,610,33,23);lex.rows={}
    for i=1,6 do
        local y=81+(i-1)*53
        local bg=rect(lex.root,13,y,614,48,.025,.048,.075,.94)
        local icon=texture(lex.root,18,y+4,38,38)
        local name=label(lex.root,65,y+1,405,28,23)
        local info=label(lex.root,65,y+26,420,21,17)
        local qty=label(lex.root,485,y+2,130,44,24);qty:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        lex.rows[i]={bg=bg,icon=icon,name=name,info=info,qty=qty}
    end
    lex.footer=label(lex.root,15,408,610,31,20)
    X.modernBar=updateBar
    X.modernVisible=visible
end
-- Combat monitor from real combat events. Rolling 5s rate and bounded session totals.
local function has(v,...)
    if v==nil then return false end
    for i=1,select("#",...) do if v==select(i,...) then return true end end
    return false
end
local function newFight(now)
    return {start=now,last=now,damage=0,heal=0,incoming=0,hits=0,crits=0,buckets={},timeline={},pvp=X.IsPvPContext and X.IsPvPContext() or false,build=X.db.active,ended=nil}
end
function X.CombatState(_,inCombat)
    X.playerCombat=inCombat==true
    if inCombat then
        if X.db and X.db.combatMeter and (not X.fight or X.fight.ended) then X.fight=newFight(X.Now()) end
    elseif X.fight and not X.fight.ended then X.fight.ended=X.Now();if X.StoreFight then X.StoreFight(X.fight) end end
end
function X.MeasureCombat(_,result,isError,ability,_,_,_,sourceType,_,targetType,hit,_,_,_,_,_,abilityId)
    if not X.db or not X.db.combatMeter or isError or type(hit)~="number" or hit<=0 then return end
    local dmg=has(result,ACTION_RESULT_DAMAGE,ACTION_RESULT_CRITICAL_DAMAGE,ACTION_RESULT_DOT_TICK,ACTION_RESULT_DOT_TICK_CRITICAL)
    local heal=has(result,ACTION_RESULT_HEAL,ACTION_RESULT_CRITICAL_HEAL,ACTION_RESULT_HOT_TICK,ACTION_RESULT_HOT_TICK_CRITICAL)
    if not dmg and not heal then return end
    local player=COMBAT_UNIT_TYPE_PLAYER
    local outgoing=player~=nil and sourceType==player or COMBAT_UNIT_TYPE_PLAYER_PET~=nil and sourceType==COMBAT_UNIT_TYPE_PLAYER_PET
    local incoming=player~=nil and targetType==player
    if not outgoing and not (incoming and (dmg or heal)) then return end
    local now=X.Now();local f=X.fight
    if not f or f.ended or (now-f.last>8 and not X.InCombat()) then
        if f then f.ended=f.ended or f.last;if X.StoreFight then X.StoreFight(f) end end
        f=newFight(now);X.fight=f
    end
    f.last=now
    local sec=math.floor(now);local idx=sec%6+1
    local b=f.buckets[idx]
    if not b or b.sec~=sec then b={sec=sec,damage=0,heal=0};f.buckets[idx]=b end
    if dmg and outgoing and not incoming then
        f.damage=f.damage+hit;b.damage=b.damage+hit;f.hits=f.hits+1
        local critical=has(result,ACTION_RESULT_CRITICAL_DAMAGE,ACTION_RESULT_DOT_TICK_CRITICAL)
        if X.AddFightAbility then X.AddFightAbility(f,ability,hit,abilityId,"damage",critical,has(result,ACTION_RESULT_DOT_TICK,ACTION_RESULT_DOT_TICK_CRITICAL)) end
        if critical then f.crits=f.crits+1 end
    end
    if dmg and incoming then
        f.incoming=f.incoming+hit
        if X.AddFightAbility then X.AddFightAbility(f,ability,hit,abilityId,"incoming",has(result,ACTION_RESULT_CRITICAL_DAMAGE,ACTION_RESULT_DOT_TICK_CRITICAL),has(result,ACTION_RESULT_DOT_TICK,ACTION_RESULT_DOT_TICK_CRITICAL))end
    end
    if heal and outgoing then
        f.heal=f.heal+hit;b.heal=b.heal+hit
        if X.AddFightAbility then X.AddFightAbility(f,ability,hit,abilityId,"heal",has(result,ACTION_RESULT_CRITICAL_HEAL,ACTION_RESULT_HOT_TICK_CRITICAL),has(result,ACTION_RESULT_HOT_TICK,ACTION_RESULT_HOT_TICK_CRITICAL))end
    end
    if heal and incoming then f.receivedHeal=(f.receivedHeal or 0)+hit end
    if X.FightTimeline then X.FightTimeline(f,now,dmg and outgoing and not incoming and hit or 0,dmg and incoming and hit or 0,heal and incoming and hit or 0)end
end
function X.FightStats(now)
    local f=X.fight;if not f then local r=X.db.dpsLast;return r and r.damage and r or nil end
    now=now or X.Now()
    if not f.ended and not X.InCombat() and now-f.last>6 then f.ended=f.last end
    if f.ended and X.StoreFight then X.StoreFight(f) end
    local endpoint=f.ended or now
    local elapsed=math.max(1,endpoint-f.start)
    local damage,heal=0,0
    local sec=math.floor(endpoint)
    for _,v in pairs(f.buckets) do
        if v.sec<=sec and v.sec>sec-5 then damage=damage+v.damage;heal=heal+v.heal end
    end
    if f.ended then damage,heal=f.damage,f.heal end
    local denom=f.ended and elapsed or math.min(5,elapsed)
    return {dps=math.floor(damage/denom+.5),hps=math.floor(heal/denom+.5),
        average=math.floor(f.damage/elapsed+.5),incoming=f.incoming,damage=f.damage,heal=f.heal,
        hits=f.hits,crits=f.crits,seconds=math.floor(elapsed),ended=f.ended}
end
function X.UpdateMeter()
    local f=X.frames.meter;if not f or not f.dps then return end
    if not X.db.combatMeter or not X.HudShowing() or not X.FrameWanted("meter") then visible("meter",false);return end
    local now=X.Now();local stats=X.FightStats(now)
    if not visible("meter",stats~=nil) then return end
    local elapsed=string.format("%02d:%02d",math.floor(stats.seconds/60),stats.seconds%60)
    text(f.title,(stats.ended and "Letzter Kampf" or "Kampfmonitor").." · "..elapsed)
    text(f.dps,X.Number(stats.dps));text(f.hps,X.Number(stats.hps))
    X.modernBar(f.crit,stats.crits,stats.hits)
    text(f.dpsName,stats.ended and "DPS · Ø" or "DPS · 5 Sek.");text(f.hpsName,stats.ended and "HPS · Ø" or "HPS · 5 Sek.")
    text(f.total,"Schaden "..X.Number(stats.damage).." · Ø "..X.Number(stats.average))
    text(f.incoming,"Erlitten "..X.Number(stats.incoming).." · Best "..X.Number(X.db.dpsRecords.bestDPS))
end
function X.ResetMeter() if X.fight and not X.fight.ended then X.fight.ended=X.Now();if X.StoreFight then X.StoreFight(X.fight)end end;X.fight=nil end
function X.UpdateAlert()
    local f=X.frames.alert;if not f or not f.line then return end
    local me=X.frames.player;if not me or not me.hp then return end
    local active
    for _,v in ipairs({{me.hp,"LEBEN",1,.36,.28},{me.mp,"MAGICKA",.31,.68,1},{me.sp,"AUSDAUER",.75,.92,.35}}) do
        local b=v[1]
        if b.max and b.max>0 and b.current/b.max*100<=X.db.warningThreshold then active=v;break end
    end
    if not visible("alert",X.db.lowWarning and X.HudShowing() and active~=nil) then return end
    local b=active[1]
    color(f.title,active[3],active[4],active[5])
    text(f.title,active[2].." NIEDRIG")
    text(f.line,X.Number(b.current).." / "..X.Number(b.max).."  ·  "..math.floor(100*b.current/b.max+.5).."%")
end
function X.UpdateQuickslot()
    local f=X.frames.quickslot;if not f or not f.icon then return end
    local slot=GetCurrentQuickslot and GetCurrentQuickslot();local cat=HOTBAR_CATEGORY_QUICKSLOT_WHEEL
    local image=slot and cat and GetSlotTexture and GetSlotTexture(slot,cat)
    local ok=type(image)=="string" and image~=""
    if not visible("quickslot",X.HudShowing() and ok) then return end
    X.SetTextureCached(f.icon,image)
    local count=GetSlotItemCount and GetSlotItemCount(slot,cat)
    local remain=GetSlotCooldownInfo and GetSlotCooldownInfo(slot,cat) or 0
    text(f.value,count and X.Number(count).."×" or "—")
    local usable=not IsSlotUsable or IsSlotUsable(slot,cat)
    text(f.timer,(remain or 0)>0 and string.format("%.1fs",remain/1000) or usable and "Bereit" or "Leer")
    color(f.timer,(remain or 0)>0 and 1 or .42,(remain or 0)>0 and .72 or 1,.57)
end
function X.UpdateRouteHUD()
    local f=X.frames.route;if not f or not f.name then return end
    if not X.db.routeHUD or not X.HudShowing() or not X.FrameWanted("route") then visible("route",false);return end
    local map,x,y=X.Position()
    if not map then visible("route",false);return end
    local best,dist
    local locked=X.FarmTarget and X.FarmTarget(map)
    if locked then best=locked;dist=X.Distance2(best.x,best.y,x,y)
    else
        for _,p in ipairs(X.GetPoints(map)) do
            local d=X.Distance2(p.x,p.y,x,y)
            if not dist or d<dist then best=p;dist=d end
        end
    end
    if not visible("route",best~=nil) then return end
    local angle,compass
    if X.Bearing then angle,compass=X.Bearing(best.x-x,best.y-y) end
    if f.arrow and angle then
        f.icon:SetHidden(true);f.arrow:SetHidden(false);f.arrow:SetTextureRotation(angle,.5,.5)
    else f.icon:SetHidden(false);if f.arrow then f.arrow:SetHidden(true) end;X.SetTextureCached(f.icon,X.PinTexture(best.category)) end
    local tour=X.db.farmTour
    text(f.title,locked and ("Farm-Tour · "..tour.index.."/"..#tour.points) or "Nächstes Karten-Ziel")
    text(f.name,best.name)
    text(f.info,string.format("%s · %.1f / %.1f",compass or "",best.x*100,best.y*100))
end
-- Session loot log: real received items, independent from the persistent observation database.
function X.PushLoot(name,category,quantity,link)
    X.recentLoot=X.recentLoot or {}
    table.insert(X.recentLoot,1,{name=name,category=category,quantity=quantity,link=link,at=X.Now()})
    if #X.recentLoot>3 then table.remove(X.recentLoot,4) end
end
function X.UpdateLootFeed()
    local f=X.frames.loot;if not f or not f.rows then return end
    local now=X.Now();local recent=X.recentLoot or {}
    if not visible("loot",X.db.lootFeed and X.HudShowing() and not (X.db.combatFocus and X.InCombat()) and recent[1]~=nil and now-recent[1].at<12) then return end
    for i,row in ipairs(f.rows) do
        local p=recent[i];local on=p and now-p.at<12
        for _,c in pairs(row) do c:SetHidden(not on) end
        if on then
            local icon=p.link and GetItemLinkIcon and GetItemLinkIcon(p.link)
            X.SetTextureCached(row.icon,icon and icon~="" and icon or X.PinTexture(p.category))
            local wish=X.wishNotice and now<X.wishNotice.untilAt and X.wishNotice.name==p.name
            text(row.name,(wish and "★ "or "")..p.name);row.name:SetColor(wish and 1 or 1,wish and .81 or 1,wish and .35 or 1,1);text(row.qty,"+"..X.Number(p.quantity))
        end
    end
end
-- Searchable loot lexicon, built only from recorded observations, never a fake loot database.
function X.LexiconKey(p)
    return (p.itemId and p.itemId>0 and "id:"..p.itemId or "name:"..X.Normalize(p.name)).."|"..p.category
end
function X.MapLabel(id)
    X.mapLabels=X.mapLabels or {}
    if not X.mapLabels[id] then
        local result=GetMapNameById and X.Try("Kartengebiet",GetMapNameById,id)
        X.mapLabels[id]=result and result~="" and X.Clean(result) or "Karte "..tostring(id)
    end
    return X.mapLabels[id]
end
function X.LexiconResults()
    local sig=table.concat({X.db.lexiconMode,X.db.lexiconSearch,X.db.lexiconCategory,tostring(X.db.lexiconRecent),tostring(X.discoveryRevision or 0),tostring(X.catalogRevision or 0)},"|")
    if X.lexCache and X.lexCache.sig==sig then return X.lexCache.rows end
    if X.db.lexiconMode=="Sets" then
        local rows={}
        for _,set in ipairs(X.catalog or {}) do
            if X.db.lexiconSearch=="" or X.Contains(set.name,X.db.lexiconSearch) then
                rows[#rows+1]={key="set:"..set.id,id=set.id,name=set.name,category="Ausrüstung",locations={},quantity=0,observations=0,kind="set"}
            end
        end
        table.sort(rows,function(a,b)return X.Normalize(a.name)<X.Normalize(b.name) end)
        X.lexCache={sig=sig,rows=rows};return rows
    end
    local groups={}
    for map,list in pairs(X.db.discoveries or {}) do
        for _,p in ipairs(list) do
            if (X.db.lexiconCategory=="Alle" or X.db.lexiconCategory==p.category) and
                (X.db.lexiconSearch=="" or X.Contains(p.name,X.db.lexiconSearch) or X.Contains(X.MapLabel(map),X.db.lexiconSearch)) then
                local key=X.LexiconKey(p);local g=groups[key]
                if not g then g={key=key,name=p.name,category=p.category,link=p.link,locations={},observations=0,quantity=0,last=0};groups[key]=g end
                g.locations[#g.locations+1]={map=map,p=p};g.observations=g.observations+(p.count or 1)
                g.quantity=g.quantity+(p.quantity or 0);g.last=math.max(g.last,p.last or 0)
                if not g.link and p.link then g.link=p.link end
            end
        end
    end
    local rows={}
    for _,g in pairs(groups) do
        table.sort(g.locations,function(a,b) return (a.p.last or 0)>(b.p.last or 0) end)
        rows[#rows+1]=g
    end
    table.sort(rows,function(a,b)
        if X.db.lexiconRecent and a.last~=b.last then return a.last>b.last end
        if a.name==b.name then return a.key<b.key end
        return X.Normalize(a.name)<X.Normalize(b.name)
    end)
    X.lexCache={sig=sig,rows=rows};return rows
end
function X.LexiconSelected()
    local key=X.db.lexiconSelected
    for _,g in ipairs(X.LexiconResults()) do if g.key==key then return g end end
end
function X.SelectLexicon(key)
    X.db.lexiconSelected=key;X.db.lexiconLocation=1
    local g=X.LexiconSelected()
    if g then X.db.search=g.name;X.Changed();X.Say("Kartenfilter: "..g.name) end
end
function X.NavigateLexicon()
    local g=X.LexiconSelected()
    if not g then X.Say("Zuerst einen Lexikon-Fund auswählen.");return false end
    if g.kind=="set" then
        local map,x,y=X.Position()
        if not map then return false end
        local matches={}
        for _,p in ipairs(X.GetPoints(map)) do if X.Contains(p.name,g.name) then matches[#matches+1]=p end end
        local route=X.NearRoute(matches,x,y,1)
        if route[1] and PingMap and MAP_PIN_TYPE_PLAYER_WAYPOINT and MAP_TYPE_LOCATION_CENTERED then
            PingMap(MAP_PIN_TYPE_PLAYER_WAYPOINT,MAP_TYPE_LOCATION_CENTERED,route[1].x,route[1].y);X.Say("Set-Reisehinweis: "..route[1].name);return true
        end
        X.Say("Kein belegter Kartenhinweis für dieses Set auf der aktuellen Karte.");return false
    end
    local map=X.Position()
    local loc=g.locations[math.floor(X.Clamp(X.db.lexiconLocation or 1,1,#g.locations))]
    if not loc then return false end
    if loc.map~=map then X.Say("Fund: "..X.MapLabel(loc.map)..string.format(" · %.1f / %.1f. Wechsle zuerst auf diese Spielerkarte.",loc.p.x*100,loc.p.y*100));return false end
    if not PingMap or not MAP_PIN_TYPE_PLAYER_WAYPOINT or not MAP_TYPE_LOCATION_CENTERED then X.Say("Wegpunkt-API nicht verfügbar.");return false end
    PingMap(MAP_PIN_TYPE_PLAYER_WAYPOINT,MAP_TYPE_LOCATION_CENTERED,loc.p.x,loc.p.y)
    X.Say("Wegpunkt: "..g.name);return true
end
function X.ShowLexiconSources()
    local g=X.LexiconSelected()
    if not g then X.Say("Zuerst einen Lexikon-Eintrag auswählen.");return end
    if g.kind=="set" then
        local src=X.SetSources(g.id);local names={}
        for _,name in ipairs(src.names) do if #names<15 then names[#names+1]=name end end
        for id in pairs(src.zones) do
            local name=GetZoneNameById and GetZoneNameById(id)
            if name and #names<20 then names[#names+1]=X.Clean(name) end
        end
        X.Say(g.name..": "..(#names>0 and table.concat(names,", ") or "Keine Ortsdaten verfügbar").." (Gebiets-/Reisehinweise, keine garantierten Drop-Koordinaten)")
    else
        X.Say(g.name.." — "..#g.locations.." aufgezeichnete Fundstellen")
        for i,v in ipairs(g.locations) do if i<=12 then X.Say(X.MapLabel(v.map)..string.format(" · %.1f / %.1f",v.p.x*100,v.p.y*100)) end end
    end
end
function X.LexiconPage(delta)
    local max=math.max(1,math.ceil(#X.LexiconResults()/6))
    X.db.lexiconPage=math.floor(X.Clamp((X.db.lexiconPage or 1)+delta,1,max))
    X.UpdateLexicon()
end
function X.UpdateLexicon()
    local f=X.frames.lexicon;if not f or not f.rows then return end
    if not visible("lexicon",X.HudShowing() and X.db.lexiconOpen and not (X.db.combatFocus and X.InCombat())) then return end
    local results=X.LexiconResults();local pages=math.max(1,math.ceil(#results/6))
    local page=math.floor(X.Clamp(X.db.lexiconPage,1,pages));X.db.lexiconPage=page
    text(f.summary,#results.." Einträge  ·  Seite "..page.."/"..pages)
    for i,row in ipairs(f.rows) do
        local g=results[(page-1)*6+i]
        for _,c in pairs(row) do c:SetHidden(not g) end
        if g then
            local icon=g.link and GetItemLinkIcon and GetItemLinkIcon(g.link)
            X.SetTextureCached(row.icon,icon and icon~="" and icon or X.PinTexture(g.category))
            text(row.name,g.name)
            if g.kind=="set" then text(row.info,"Set-Katalog · Fundgebiete in den Einstellungen") else text(row.info,#g.locations.." Orte · "..g.observations.." Fundbeob. · "..X.MapLabel(g.locations[1].map)) end
            text(row.qty,g.quantity>0 and X.Number(g.quantity).."×" or "—")
        end
    end
    text(f.footer,#results==0 and "Keine passenden Lexikon-Einträge." or "Auswahl und Wegpunkt: Erweiterungen > Loot-Lexikon")
end
