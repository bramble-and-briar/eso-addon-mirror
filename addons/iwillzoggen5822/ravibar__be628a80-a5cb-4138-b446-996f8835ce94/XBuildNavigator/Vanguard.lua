-- Vanguard: local, read-only character analysis and player-controlled planning.
local X=XBN
local function read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c,d,e,f,g=pcall(fn,...);if ok then return a,b,c,d,e,f,g end
end
local function num(v) return type(v)=="number" and v==v and math.abs(v)<1e12 end
local function nz(v) return num(v) and v or 0 end
local function text(c,s) s=tostring(s or "");if c.lastText~=s then c:SetText(s);c.lastText=s end end
local function count(t)local n=0;for _ in pairs(t or {})do n=n+1 end;return n end
local function visible(id,show)
    local f=X.frames[id];if not f then return false end
    local p=X.Layout()[id];local on=X.db.hud and X.db.theme~="ESO" and p and X.FrameAllowed(id) and X.HudShowing() and show
    f.root:SetHidden(not on);return on
end
local function optional() return not (X.db.combatFocus and X.InCombat()) end
local function clickable(c,fn)
    if c.SetHandler and c.SetMouseEnabled then c:SetMouseEnabled(true);c:SetHandler("OnMouseUp",function(_,button,inside)if inside~=false and (not MOUSE_BUTTON_INDEX_LEFT or button==MOUSE_BUTTON_INDEX_LEFT)then fn()end end)end
end
X.profileNames={"Standard","Erkundung","Kampf","PvE","PvP","Dungeon"}
function X.IsPvPContext() return read(IsPlayerInAvAWorld)==true or read(IsActiveWorldBattleground)==true end
function X.UpdateContext(force)
    if not X.db then return end
    local mode=X.db.layoutProfile or "Standard"
    if X.db.autoLayouts then
        if X.IsPvPContext() then mode="PvP"
        elseif read(IsUnitInDungeon,"player")==true then mode="Dungeon"
        elseif X.InCombat() then mode="Kampf"
        else mode="Erkundung" end
    end
    if X.activeLayoutProfile~=mode or force then
        X.activeLayoutProfile=mode
        X.Layout()
        if X.hudReady then X.ApplyLayout();X.SyncNativeHUD()end
    end
end
function X.ChooseLayoutProfile(mode)
    for _,v in ipairs(X.profileNames)do if v==mode then X.db.layoutProfile=mode;X.db.autoLayouts=false;X.UpdateContext(true);return true end end
    return false
end
function X.CopyLayoutTo(mode)
    if mode=="Standard" or mode==X.activeLayoutProfile then return false end
    local valid=false;for _,p in ipairs(X.profileNames)do if p==mode then valid=true end end
    if not valid then return false end
    local theme=X.db.theme;X.db.layoutProfiles[theme]=X.db.layoutProfiles[theme] or {}
    X.db.layoutProfiles[theme][mode]=X.Copy(X.Layout());return true
end
-- All large Vanguard windows are exclusive to prevent obstructed TV displays.
local windows={gear="gearOpen",wishlist="wishlistOpen",session="sessionOpen",replay="replayOpen"}
function X.CloseVanguardWindows()
    if not X.db then return end
    for id,key in pairs(windows)do X.db[key]=false;if X.frames[id]then X.frames[id].root:SetHidden(true)end end
end
function X.OpenVanguard(id)
    local key=windows[id];if not key then return end
    local before=X.db[key]
    X.CloseVanguardWindows();X.db.menuOpen=false;X.db.inventoryOpen=false;X.db.dungeonOpen=false
    X.db.statsOpen=false;X.db.checklistOpen=false;X.db.reportOpen=false;X.db.lexiconOpen=false
    X.db[key]=not before
    for _,name in ipairs({"menu","inventory","dungeon","stats","checklist","report","lexicon"})do if X.frames[name]then X.frames[name].root:SetHidden(true)end end
    X.UpdateVanguard()
end
-- Gear editor: compare actual item-link ratings only, never simulate combat stats.
function X.GearSlot()
    local i=math.floor(X.Clamp(X.db.gearSelected or 1,1,#X.slotDefs));X.db.gearSelected=i
    return X.slotDefs[i],i
end
function X.SelectGear(i) X.db.gearSelected=math.floor(X.Clamp(i,1,#X.slotDefs));X.UpdateGear() end
function X.WornLink(def)
    local slot=def and _G[def[3]]
    if slot~=nil and BAG_WORN~=nil then return read(GetItemLink,BAG_WORN,slot,LINK_STYLE_DEFAULT) or "" end
    return ""
end
local function linkInfo(link)
    if type(link)~="string" or link=="" then return {name="Nicht vorhanden",link=""} end
    local trait=read(GetItemLinkTraitInfo,link)
    local traitName=trait and SI_ITEMTRAITTYPE and read(GetString,SI_ITEMTRAITTYPE,trait)
    local _,enchantment=read(GetItemLinkEnchantInfo,link)
    local condition=read(GetItemLinkCondition,link)
    local weapon=read(GetItemLinkWeaponPower,link);local armor=read(GetItemLinkArmorRating,link,false)
    local set=X.LinkSetId(link)
    return {link=link,name=X.LinkName(link),icon=read(GetItemLinkIcon,link),trait=traitName or "—",enchant=enchantment or "—",
        weapon=num(weapon) and weapon>0 and weapon or nil,armor=num(armor) and armor>0 and armor or nil,condition=num(condition) and condition or nil,set=set}
end
function X.GearComparison(def)
    local goal=X.Build().slots[def[1]]
    local current=linkInfo(X.WornLink(def));local planned=linkInfo(goal and goal.link)
    if goal and (not goal.link or goal.link=="") then planned.name=X.GoalName(goal);planned.trait=goal.trait~="" and goal.trait or "—";planned.enchant=goal.enchant~="" and goal.enchant or "—";planned.set=goal.id end
    if not goal then planned.name="Nicht geplant" end
    return {current=current,planned=planned,goal=goal,matched=goal and X.MatchesSlot(def[1],goal) or false}
end
function X.GearSelectGoal()
    local d=X.GearSlot();X.editor.slot=d[1]
    X.Say("Planungsplatz gewählt: "..d[2].." · XBuild 03 · Ausrüstung planen")
end
function X.GearTrack()
    local d=X.GearSlot();local g=X.Build().slots[d[1]]
    if not g then X.Say("Für diesen Platz fehlt ein Build-Ziel.");return false end
    X.db.search=X.GoalName(g);X.db.pins=true;X.Changed();return true
end
function X.GearPlanWorn()
    local d=X.GearSlot();local link=X.WornLink(d)
    if link=="" then X.Say("Kein ausgerüsteter Gegenstand an diesem Platz.");return false end
    local info=linkInfo(link)
    X.SetGoal(d[1],X.LinkSetId(link),link,X.LinkName(link),info.trait~="—"and info.trait or "",info.enchant~="—"and info.enchant or "");X.UpdateGear();return true
end
function X.GearBonuses()
    local d=X.GearSlot();local c=X.GearComparison(d)
    local id=c.goal and c.goal.id or c.current.set
    if id and id>0 then X.Say(X.SetName(id).."\n"..X.BonusText(id))else X.Say("Kein Set an diesem Platz gewählt.")end
end
function X.RoleTemplate(role)
    if role~="Tank" and role~="Heiler" and role~="Schaden" then return false end
    local name=role.." · Vorlage";if not X.CreateBuild(name)then X.Say("Vorlage existiert bereits oder Profil-Limit erreicht.");return false end
    local b=X.Build();b.role=role;b.notes=role=="Tank" and "Planungsfokus: Überleben, Ressourcen, Gruppenunterstützung." or role=="Heiler" and "Planungsfokus: Heilung, Ressourcen, Gruppenunterstützung." or "Planungsfokus: Schaden, Durchdringung, Ressourcen."
    return true
end
-- Wishlist stores goals and quantities received after the goal is created.
function X.WishRows()
    local a={};for key,w in pairs(X.db.wishes)do a[#a+1]={key=key,w=w}end
    table.sort(a,function(a,b)local an,bn=X.Normalize(a.w.name),X.Normalize(b.w.name);return an==bn and a.key<b.key or an<bn end);return a
end
function X.WishSelected()
    local a=X.WishRows();local i=math.floor(X.Clamp(X.db.wishSelected,1,math.max(1,#a)));X.db.wishSelected=i;return a[i],i,a
end
function X.WishSelect(delta)X.db.wishSelected=(X.db.wishSelected or 1)+delta;X.WishSelected();X.UpdateWishlist()end
function X.AddWish(name,setId,quantity)
    name=X.Trim(name):sub(1,140);setId=math.floor(nz(setId))
    if name=="" then return false end
    local key=setId>0 and ("set:"..setId)or ("item:"..X.Normalize(name))
    local old=X.db.wishes[key];if not old and count(X.db.wishes)>=150 then X.Say("Wunschlisten-Limit erreicht.");return false end
    X.db.wishes[key]={name=name,id=setId,quantity=math.floor(X.Clamp(quantity or 1,1,10000)),found=old and old.found or 0}
    X.Say("Wunschliste: "..name);return true
end
function X.WishInventory()
    local v=X.InventorySelection();if not v then return false end
    return X.AddWish(v.item.name,0,1)
end
function X.WishDungeon()
    local _,s=X.DungeonSelection();if not s then return false end
    return X.AddWish(s.name,s.id,1)
end
function X.WishTrack()
    local v=X.WishSelected();if not v then return false end
    X.db.search=v.w.name;X.db.pins=true;X.Changed();return true
end
function X.WishRemove()
    local v=X.WishSelected();if not v then return false end
    X.db.wishes[v.key]=nil;X.WishSelected();X.UpdateWishlist();return true
end
function X.ToggleItemFavorite()
    local v=X.InventorySelection();if not v then return false end
    local k=v.item.link;if not k or k==""then return false end
    if X.db.favorites[k] then X.db.favorites[k]=nil
    elseif count(X.db.favorites)<300 then X.db.favorites[k]=true else return false end
    X.inventoryCache=nil;X.UpdateInventory();return true
end
function X.ToggleLocationFavorite()
    local g=X.LexiconSelected();local loc=g and g.locations[X.db.lexiconLocation or 1]
    if not loc or not loc.p then X.Say("Eigene Fundstelle auswählen.");return false end
    loc.p.favorite=not loc.p.favorite;X.discoveryRevision=(X.discoveryRevision or 0)+1;X.Changed();X.Say(loc.p.favorite and "Fundstelle favorisiert." or "Favorit entfernt.");return true
end
X.materialKinds={"Alle","Schmieden","Schreinern","Schneidern","Schmuck","Alchemie","Verzaubern","Versorgen","Unbekannt"}
function X.MaterialKind(link)
    if type(link)~="string" or link=="" then return "Unbekannt" end
    local t=read(GetItemLinkItemType,link)
    local groups={
        Schmieden={"ITEMTYPE_BLACKSMITHING_RAW_MATERIAL","ITEMTYPE_BLACKSMITHING_MATERIAL"},
        Schreinern={"ITEMTYPE_WOODWORKING_RAW_MATERIAL","ITEMTYPE_WOODWORKING_MATERIAL"},
        Schneidern={"ITEMTYPE_CLOTHIER_RAW_MATERIAL","ITEMTYPE_CLOTHIER_MATERIAL"},
        Schmuck={"ITEMTYPE_JEWELRYCRAFTING_RAW_MATERIAL","ITEMTYPE_JEWELRYCRAFTING_MATERIAL"},
        Alchemie={"ITEMTYPE_REAGENT","ITEMTYPE_POTION_BASE","ITEMTYPE_POISON_BASE"},
        Verzaubern={"ITEMTYPE_ENCHANTING_RUNE_ASPECT","ITEMTYPE_ENCHANTING_RUNE_ESSENCE","ITEMTYPE_ENCHANTING_RUNE_POTENCY"},
        Versorgen={"ITEMTYPE_INGREDIENT"}
    }
    for k,names in pairs(groups)do for _,n in ipairs(names)do if _G[n]~=nil and t==_G[n]then return k end end end
    return "Unbekannt"
end
function X.SaveTour(name)
    name=X.Trim(name):sub(1,48);local tour=X.db.farmTour
    if name=="" or not tour or #tour.points==0 or (not X.db.savedTours[name] and count(X.db.savedTours)>=20) then return false end
    X.db.savedTours[name]=X.Copy(tour);X.db.savedTours[name].index=1;return true
end
function X.LoadTour(name)
    local t=X.db.savedTours[name];if not t then return false end
    X.db.farmTour=X.Copy(t);X.db.farmTour.index=1;X.Changed();X.pendingFarm="waypoint";return true
end
-- Session totals use real API events (not an estimate of all gameplay).
function X.NewSession() X.sessionData={start=X.Now(),items=0,materials=0,xp=0,damage=0,healing=0,incoming=0,receivedHeal=0,fights=0,pvpFights=0,death=0,byName={},byKind={}};X.recentDamage={} end
local function session() if not X.sessionData then X.NewSession()end;return X.sessionData end
function X.TrackSessionLoot(name,category,quantity,link)
    local s=session();quantity=math.floor(X.Clamp(quantity,1,100000))
    s.items=s.items+quantity
    if category=="Material" then
        s.materials=s.materials+quantity;local k=X.MaterialKind(link);s.byKind[k]=(s.byKind[k] or 0)+quantity
        if s.byName[name] or count(s.byName)<120 then s.byName[name]=(s.byName[name] or 0)+quantity end
    end
    local setId=link and X.LinkSetId(link) or 0
    local normalized=X.Normalize(name)
    for _,w in pairs(X.db.wishes)do
        if (w.id>0 and setId==w.id) or (w.id==0 and X.Normalize(w.name)==normalized) then
            local before=w.found or 0;w.found=before+quantity
            if before<w.quantity and w.found>=w.quantity then X.Say("Wunsch erfüllt: "..w.name)end
            X.wishNotice={name=name,untilAt=X.Now()+8}
        end
    end
end
function X.ExperienceGain(_,reason,level,previous,current)
    if num(previous) and num(current) and current>previous then local s=session();s.xp=s.xp+current-previous end
end
function X.WalletGold()
    if CURT_MONEY~=nil and CURRENCY_LOCATION_CHARACTER~=nil then return read(GetCurrencyAmount,CURT_MONEY,CURRENCY_LOCATION_CHARACTER) end
end
function X.RecordSessionFight(r)
    local s=session();s.fights=s.fights+1;s.damage=s.damage+r.damage;s.healing=s.healing+r.heal;s.incoming=s.incoming+r.incoming;s.receivedHeal=s.receivedHeal+(r.receivedHeal or 0)
    if r.pvp then s.pvpFights=s.pvpFights+1 end
end
function X.FightTimeline(f,now,damage,incoming,healing)
    if damage+incoming+healing<=0 then return end
    local offset=math.max(0,math.floor((now-f.start)/5)*5)
    local a=f.timeline or {};f.timeline=a
    local b=a[#a]
    if not b or b.offset~=offset then b={offset=offset,damage=0,incoming=0,healing=0};a[#a+1]=b;while #a>12 or a[1].offset<offset-55 do table.remove(a,1)end end
    b.damage=b.damage+damage;b.incoming=b.incoming+incoming;b.healing=b.healing+healing
end
local function isResult(v,...)
    if v==nil then return false end
    for i=1,select("#",...)do if v==select(i,...)then return true end end;return false
end
function X.ObserveCombat(_,result,isError,ability,_,_,_,sourceType,_,targetType,hit)
    if isError or not num(hit) or hit<=0 or COMBAT_UNIT_TYPE_PLAYER==nil or targetType~=COMBAT_UNIT_TYPE_PLAYER then return end
    local now=X.Now()
    if isResult(result,ACTION_RESULT_HEAL,ACTION_RESULT_CRITICAL_HEAL,ACTION_RESULT_HOT_TICK,ACTION_RESULT_HOT_TICK_CRITICAL)then
        X.receivedHealNotice={value=hit,untilAt=now+2};return
    end
    if not isResult(result,ACTION_RESULT_DAMAGE,ACTION_RESULT_CRITICAL_DAMAGE,ACTION_RESULT_DOT_TICK,ACTION_RESULT_DOT_TICK_CRITICAL)then return end
    local a=X.recentDamage or {};X.recentDamage=a
    a[#a+1]={time=now,name=X.Trim(ability):sub(1,100),value=hit,critical=isResult(result,ACTION_RESULT_CRITICAL_DAMAGE,ACTION_RESULT_DOT_TICK_CRITICAL)}
    while #a>24 or (#a>0 and now-a[1].time>20)do table.remove(a,1)end
end
function X.PlayerDied()
    local s=session();s.death=s.death+1
    local now=X.Now();local a={}
    for _,event in ipairs(X.recentDamage or {})do if now-event.time<=20 then a[#a+1]={ago=math.max(0,now-event.time),name=event.name,value=event.value,critical=event.critical}end end
    table.insert(X.db.deathHistory,1,{time=read(GetTimeStamp) or 0,events=a,pvp=X.IsPvPContext()})
    while #X.db.deathHistory>6 do table.remove(X.db.deathHistory)end;X.recentDamage={}
end
function X.ReplayStep(delta)
    if X.db.replayMode=="Todesanalyse" then X.deathIndex=math.floor(X.Clamp((X.deathIndex or 1)+delta,1,math.max(1,#X.db.deathHistory)))else X.ReportStep(delta)end
    X.UpdateReplay()
end
-- New HUD windows are painted with the same original theme assets as existing frames.
function X.CreateVanguard(label,texture,rect,anch,bar,updateBar)
    X.vanguardBar=updateBar
    local f=X.frames.gear
    f.meta=label(f.root,18,42,1044,34,25)
    f.cards={}
    for i,def in ipairs(X.slotDefs)do
        local x=18+((i-1)%4)*153;local y=88+math.floor((i-1)/4)*117
        local bg=rect(f.root,x,y,145,108,.05,.08,.105,.95)
        local title=label(f.root,x+7,y+3,131,27,19);title:SetText((({main="Waffe 1",off="Neben 1",main2="Waffe 2",off2="Neben 2"})[def[1]])or def[2])
        local current=texture(f.root,x+8,y+34,48,48)
        local arrow=label(f.root,x+59,y+37,25,42,23);arrow:SetText("›")
        local planned=texture(f.root,x+86,y+34,48,48)
        local state=label(f.root,x+7,y+83,131,24,18)
        f.cards[i]={bg=bg,title=title,current=current,planned=planned,state=state}
        local j=i;clickable(bg,function()X.SelectGear(j)end)
    end
    f.detailBg=rect(f.root,636,88,426,472,.025,.045,.065,.97)
    f.slot=label(f.root,649,100,399,36,28)
    f.currentName=label(f.root,649,143,399,53,24)
    f.currentInfo=label(f.root,649,202,399,95,21)
    f.planName=label(f.root,649,309,399,53,24)
    f.planInfo=label(f.root,649,368,399,95,21)
    f.delta=label(f.root,649,470,399,76,22)
    f.footer=label(f.root,18,578,1044,34,22)
    local w=X.frames.wishlist
    w.meta=label(w.root,16,42,608,34,23);w.rows={}
    for i=1,5 do
        local y=84+(i-1)*53;local bg=rect(w.root,16,y,608,48,.05,.08,.105,.95)
        local title=label(w.root,26,y,390,48,23)
        local info=label(w.root,422,y,191,48,23);info:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        w.rows[i]={bg=bg,title=title,info=info}
        local j=i;clickable(bg,function()local _,idx=X.WishSelected();X.db.wishSelected=math.floor((idx-1)/5)*5+j;X.WishSelected();X.UpdateWishlist()end)
    end
    w.notice=label(w.root,16,354,608,36,22)
    local s=X.frames.session
    s.meta=label(s.root,16,42,648,32,24);s.lines={}
    local names={"Spielzeit","Erfasste EP","Beute erhalten","Materialien","Materialien / Stunde","Gold (Charakter)","Kämpfe / PvP","Schaden / Heilung","Erlitten / erh. Heilung","Tode"}
    for i,name in ipairs(names)do
        local col=math.floor((i-1)/5);local y=82+((i-1)%5)*56;local x=16+col*325
        local bg=rect(s.root,x,y,313,50,.05,.08,.105,.94)
        local k=label(s.root,x+7,y,299,23,19);k:SetText(name)
        local v=label(s.root,x+7,y+22,299,28,(i==8 or i==9)and 20 or 25)
        s.lines[i]=v
    end
    s.farm=label(s.root,16,370,648,60,21)
    local r=X.frames.replay;r.meta=label(r.root,16,42,748,34,23)
    r.rows={}
    for i=1,8 do
        local y=83+(i-1)*43;local bg=rect(r.root,16,y,748,39,.047,.075,.102,.96)
        local l=label(r.root,24,y,495,39,22)
        local value=label(r.root,522,y,234,39,23);value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        local out=label(r.root,220,y,170,39,20);out:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        local incoming=label(r.root,402,y,170,39,20);incoming:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        local heal=label(r.root,584,y,172,39,20);heal:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        r.rows[i]={bg=bg,name=l,value=value,out=out,incoming=incoming,heal=heal}
    end
    r.footer=label(r.root,16,435,748,28,21)
    local b=X.frames.boss;b.rows={}
    for i=1,2 do
        local y=40+(i-1)*54
        local name=label(b.root,14,y,284,25,22)
        local cast=label(b.root,305,y,251,25,18);cast:SetHorizontalAlignment(TEXT_ALIGN_RIGHT);cast:SetColor(1,.72,.39,1)
        b.rows[i]={name=name,cast=cast,hp=bar(b.root,14,y+25,542,23,.9,.125,.18)}
    end
    local c=X.frames.cooldowns;c.rows={}
    for i=1,6 do
        local y=39+(i-1)*31
        local icon=texture(c.root,12,y+1,28,28)
        local name=label(c.root,47,y,213,29,20)
        local timer=label(c.root,262,y,85,29,21);timer:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        c.rows[i]={icon=icon,name=name,timer=timer}
    end
    for _,id in ipairs({"player","target"})do
        local f2=X.frames[id]
        f2.shieldStripBG=rect(f2.root,124,43,341,3,.04,.13,.17,1)
        f2.shieldStrip=rect(f2.root,124,43,1,3,.39,.82,1,1)
        f2.shieldStripBG:SetHidden(true);f2.shieldStrip:SetHidden(true)
    end
    for _,id in ipairs({"gear","wishlist","session","replay"})do
        local win=X.frames[id].root;if win.SetDrawTier and DT_HIGH then win:SetDrawTier(DT_HIGH)end
    end
end
local function icon(c,link,provided)
    local path=provided or (link and link~="" and read(GetItemLinkIcon,link))
    X.SetTextureCached(c,path and path~="" and path or X.PinTexture("Ausrüstung"))
end
local function itemDescription(info)
    local out={}
    if info.weapon then out[#out+1]="Waffenschaden (Item) "..X.Number(info.weapon)end
    if info.armor then out[#out+1]="Rüstungswert "..X.Number(info.armor)end
    if info.trait and info.trait~="—"then out[#out+1]=info.trait end
    if info.enchant and info.enchant~="—"then out[#out+1]=info.enchant end
    return #out>0 and table.concat(out,"\n")or "Keine konkreten Itemwerte"
end
function X.UpdateGear()
    local f=X.frames.gear;if not f or not f.cards or not visible("gear",X.db.gearOpen and optional())then return end
    local _,selected=X.GearSlot()
    local done,total=X.Progress()
    text(f.meta,X.db.active.."  ·  "..done.."/"..total.." Ausrüstungsziele")
    for i,def in ipairs(X.slotDefs)do
        local card=f.cards[i];local g=X.Build().slots[def[1]];local worn=X.WornLink(def)
        icon(card.current,worn);icon(card.planned,g and g.link)
        card.current:SetColor(1,1,1,worn~="" and 1 or .35);card.planned:SetColor(1,1,1,g and 1 or .35)
        local match=g and X.MatchesSlot(def[1],g)
        text(card.state,match and "ERFÜLLT" or g and "OFFEN" or "FREI")
        card.state:SetColor(match and .36 or g and 1 or .64,match and .94 or g and .65 or .70,.67,1)
        X.Surface(card.bg,i==selected and .14 or .05,i==selected and .23 or .08,i==selected and .26 or .105,.97)
    end
    local d=X.GearSlot();local c=X.GearComparison(d)
    text(f.slot,d[2]);text(f.currentName,"Getragen · "..c.current.name);f.currentName:SetColor(.68,.87,.96,1)
    text(f.planName,"Geplant · "..c.planned.name);f.planName:SetColor(.98,.85,.58,1)
    text(f.currentInfo,itemDescription(c.current));text(f.planInfo,itemDescription(c.planned))
    local lines={}
    if c.current.weapon and c.planned.weapon then lines[#lines+1]="Item-Waffenschaden Δ "..(c.planned.weapon>=c.current.weapon and "+"or "")..X.Number(c.planned.weapon-c.current.weapon)end
    if c.current.armor and c.planned.armor then lines[#lines+1]="Rüstung Δ "..(c.planned.armor>=c.current.armor and "+"or "")..X.Number(c.planned.armor-c.current.armor)end
    if #lines==0 then lines[1]=c.matched and "Ziel erfüllt" or "Vergleich nur mit konkretem Itemlink"end
    local id=c.goal and c.goal.id or c.current.set
    if id and id>0 then
        local yes,name,_,equipped,perfected=read(GetItemSetInfo,id)
        if yes then
            local one=X.PlannedSetCounts(X.Build(),1);local two=X.PlannedSetCounts(X.Build(),2)
            lines[#lines+1]=X.Clean(name).." · getragen "..X.Number(nz(equipped))
            lines[#lines+1]="Geplant: Leiste 1 "..(one[id] or 0).." · Leiste 2 "..(two[id] or 0)
        end
    end
    text(f.delta,table.concat(lines,"\n"))
    text(f.footer,"XBuild 03 · Visueller Editor  |  Setboni und Kartensuche für die Auswahl")
end
function X.UpdateWishlist()
    local f=X.frames.wishlist;if not f or not f.rows or not visible("wishlist",X.db.wishlistOpen and optional())then return end
    local _,idx,a=X.WishSelected();local start=math.floor((idx-1)/5)*5
    text(f.meta,#a==0 and "Keine Wünsche · erhalten seit Markierung" or #a.." Wünsche · "..(start+1).."-"..math.min(start+5,#a).." · erhalten seit Markierung")
    for i,row in ipairs(f.rows)do
        local v=a[start+i];for _,c in pairs(row)do c:SetHidden(not v)end
        if v then local w=v.w;X.Surface(row.bg,start+i==idx and .14 or .05,start+i==idx and .23 or .08,start+i==idx and .26 or .105,.96);text(row.title,w.name);text(row.info,X.Number(w.found or 0).."/"..X.Number(w.quantity));row.info:SetColor((w.found or 0)>=w.quantity and .36 or 1, (w.found or 0)>=w.quantity and .96 or .8,.6,1)end
    end
    text(f.notice,#a==0 and "Wünsche im Inventar, Dungeon-Browser oder XBuild 02 hinzufügen." or "Auswahl verfolgen · XBuild 02 · Wunschliste")
end
local function duration(sec)sec=math.max(0,math.floor(sec));return string.format("%02d:%02d:%02d",math.floor(sec/3600),math.floor(sec/60)%60,sec%60)end
function X.UpdateSession()
    local f=X.frames.session;if not f or not f.lines or not visible("session",X.db.sessionOpen and optional())then return end
    local s=session();local elapsed=X.Now()-s.start
    local rate=elapsed>=60 and X.Number(math.floor(s.materials*3600/elapsed+.5))or "nach 1 Minute"
    local g=X.WalletGold();local v={duration(elapsed),X.Number(s.xp),X.Number(s.items),X.Number(s.materials),rate,num(g)and X.Number(g)or "—",s.fights.." / "..s.pvpFights,X.Number(s.damage).." / "..X.Number(s.healing),X.Number(s.incoming).." / "..X.Number(s.receivedHeal),s.death}
    text(f.meta,"Diese Add-on-Sitzung · "..(X.IsPvPContext()and "PvP-Gebiet"or "PvE / Erkundung"))
    for i,c in ipairs(f.lines)do text(c,v[i])end
    local best={};for name,n in pairs(s.byName)do best[#best+1]={name=name,n=n}end;table.sort(best,function(a,b)return a.n>b.n end)
    local names={};for i=1,math.min(3,#best)do names[#names+1]=best[i].name.." ×"..best[i].n end
    text(f.farm,#names>0 and "Häufigste aufgezeichnete Materialien: "..table.concat(names," · ")or "Noch keine als Material erkannten Loot-Ereignisse.")
end
function X.UpdateReplay()
    local f=X.frames.replay;if not f or not f.rows or not visible("replay",X.db.replayOpen and optional())then return end
    local death=X.db.replayMode=="Todesanalyse";local a,meta={},nil
    if death then
        local i=math.floor(X.Clamp(X.deathIndex or 1,1,math.max(1,#X.db.deathHistory)));X.deathIndex=i
        local d=X.db.deathHistory[i]
        if d then
            meta="Tod "..i.."/"..#X.db.deathHistory.." · "..(d.pvp and "PvP"or "PvE").." · letzte 20 Sekunden"
            for j=#d.events,math.max(1,#d.events-7),-1 do local e=d.events[j];a[#a+1]={name=string.format("%.1fs zuvor · %s",e.ago,e.name),value=X.Number(e.value)..(e.critical and " !"or "")}end
        end
    else
        local r,i=X.ReportRecord()
        if r then
            meta="Kampf "..i.."/"..#X.db.combatHistory.." · "..r.duration.."s · "..(r.pvp and "PvP-Gebiet"or "PvE")
            local timeline=r.timeline or {}
            for j=math.max(1,#timeline-7),#timeline do local e=timeline[j];a[#a+1]={name=e.offset.."–"..(e.offset+5).."s",damage=e.damage,incoming=e.incoming,healing=e.healing}end
        end
    end
    text(f.meta,meta or (death and "Noch kein Tod aufgezeichnet."or "Noch kein Kampfverlauf aufgezeichnet."))
    for i,row in ipairs(f.rows)do
        local v=a[i];row.bg:SetHidden(not v);row.name:SetHidden(not v);row.value:SetHidden(not v or not death)
        for _,c in ipairs({row.out,row.incoming,row.heal})do c:SetHidden(not v or death)end
        if v then text(row.name,v.name);if death then text(row.value,v.value)
            else text(row.out,"+"..X.Number(v.damage));text(row.incoming,"−"..X.Number(v.incoming));text(row.heal,"♥ "..X.Number(v.healing));row.out:SetColor(1,.82,.59,1);row.incoming:SetColor(1,.45,.43,1);row.heal:SetColor(.41,.95,.64,1)end
        end
    end
    text(f.footer,death and "Neueste 8 Treffer · Vollständiger Verlauf im Chat"or "5s: + Schaden · − Erlitten · ♥ Heilung | /xbn replayinfo")
end
function X.ReplayChat()
    if X.db.replayMode=="Todesanalyse"then
        local d=X.db.deathHistory[X.deathIndex or 1];if not d then X.Say("Keine Todesanalyse verfügbar.");return end
        for _,e in ipairs(d.events)do X.Say(string.format("%.1fs zuvor · %s · %s",e.ago,e.name,X.Number(e.value)))end
    else
        local r=X.ReportRecord();if not r then X.Say("Kein Kampfbericht.");return end
        for _,e in ipairs(r.timeline or {})do X.Say(e.offset.."s · Schaden "..X.Number(e.damage).." · Erlitten "..X.Number(e.incoming).." · Erh. Heilung "..X.Number(e.healing))end
    end
end
function X.RecordObservedBoss(name)
    local now=X.Now();X.bossSeenSession=X.bossSeenSession or {};local last=X.bossSeenSession[name]
    if last and now-last<30 then return end
    if count(X.bossSeenSession)>240 then X.bossSeenSession={}end;X.bossSeenSession[name]=now
    local zone=read(GetPlayerActiveZoneName)
    if type(zone)~="string"or zone==""or type(name)~="string"or name==""then return end
    local difficulty=read(GetCurrentZoneDungeonDifficulty)
    local mode=difficulty~=nil and DUNGEON_DIFFICULTY_VETERAN~=nil and difficulty==DUNGEON_DIFFICULTY_VETERAN and "Veteran"or difficulty~=nil and DUNGEON_DIFFICULTY_NORMAL~=nil and difficulty==DUNGEON_DIFFICULTY_NORMAL and "Normal"or "Unbekannt"
    local key=X.Normalize(zone)..":"..X.Normalize(name)..":"..mode
    if not X.db.bossJournal[key] and count(X.db.bossJournal)<240 then
        X.db.bossJournal[key]={zone=zone,name=name,difficulty=mode};X.bossRevision=(X.bossRevision or 0)+1
    end
end
function X.DungeonNote()
    local g=X.DungeonSelection();return g and X.db.bossNotes[tostring(g.id)]or ""
end
function X.SaveDungeonNote(value)
    local g=X.DungeonSelection();if not g then return false end
    local k=tostring(g.id);if not X.db.bossNotes[k]and count(X.db.bossNotes)>=120 then return false end
    X.db.bossNotes[k]=X.Trim(value):sub(1,1800);X.bossRevision=(X.bossRevision or 0)+1;return true
end
function X.DungeonBossEntries()
    local g=X.DungeonSelection();local rows={}
    if not g then return rows end
    for _,v in pairs(X.db.bossJournal)do
        if X.Normalize(v.zone)==X.Normalize(g.name)then rows[#rows+1]={title=v.name,text="Selbst beobachtet · "..v.difficulty}end
    end
    table.sort(rows,function(a,b)return a.title<b.title end)
    local note=X.DungeonNote()
    if note~=""then table.insert(rows,1,{title="Eigene Mechanik-Notiz",text=note})end
    return rows
end
function X.UpdateBoss()
    local f=X.frames.boss;if not f or not f.rows then return end
    local found={}
    if X.db.bossHUD and X.HudShowing()and X.db.hud and X.db.theme~="ESO" then
        local flag=COMBAT_MECHANIC_FLAGS_HEALTH or POWERTYPE_HEALTH
        if flag~=nil then for i=1,6 do local tag="boss"..i
            if read(DoesUnitExist,tag)==true then
                local hp,max=read(GetUnitPower,tag,flag);local name=read(GetUnitName,tag)
                if num(hp)and hp>0 and num(max)and max>0 and type(name)=="string"and name~="" then found[#found+1]={tag=tag,hp=hp,max=max,name=X.Clean(name)};X.RecordObservedBoss(X.Clean(name));if #found==2 then break end end
            end
        end end
    end
    if not visible("boss",#found>0)then return end
    for i,row in ipairs(f.rows)do
        local v=found[i];row.name:SetHidden(not v);row.cast:SetHidden(not v);row.hp.base:SetHidden(not v);row.hp.text:SetHidden(not v)
        if v then if row.tag~=v.tag or row.lastName~=v.name then row.hp.current=nil;row.tag=v.tag;row.lastName=v.name end;text(row.name,v.name);text(row.cast,X.BossCastText and X.BossCastText(v.tag,v.name) or "");X.vanguardBar(row.hp,v.hp,v.max)end
    end
end
function X.UpdateCooldowns()
    local f=X.frames.cooldowns;if not f or not f.rows or not visible("cooldowns",X.db.cooldownHUD and not X.ReplacementReady("front"))then return end
    local cat=read(GetActiveHotbarCategory)
    local standard=cat~=nil and (cat==HOTBAR_CATEGORY_PRIMARY or cat==HOTBAR_CATEGORY_BACKUP)
    if not standard then f.root:SetHidden(true);return end
    for i,row in ipairs(f.rows)do
        local slot=i+2;local name=read(GetSlotName,slot,cat)
        local remain,total=read(GetSlotCooldownInfo,slot,cat)
        local used=type(name)=="string"and name~=""
        row.icon:SetHidden(not used);row.name:SetHidden(not used);row.timer:SetHidden(not used)
        if used then
            icon(row.icon,nil,read(GetSlotTexture,slot,cat));text(row.name,X.Clean(name))
            text(row.timer,num(remain)and (remain>0 and string.format("%.1fs",remain/1000)or "Bereit")or "—")
            row.timer:SetColor(num(remain)and remain>0 and 1 or .45,num(remain)and remain>0 and .73 or .95,.65,1)
        end
    end
end
function X.UpdateVanguardCombat()
    if not X.hudReady then return end
    local notice=X.receivedHealNotice
    if X.db.incomingHealing and notice and X.Now()<notice.untilAt and not X.frames.player.root:IsHidden()then
        text(X.frames.player.status,"+"..X.Number(notice.value));X.frames.player.status:SetColor(.37,1,.62,1)
    end
    for _,v in ipairs({{"player","player"},{"target","reticleover"}})do
        local f=X.frames[v[1]];if f.shieldStrip then
            local shield=not f.root:IsHidden()and X.db.shieldStrip and X.db.showShield and X.UnitShield(v[2])or nil
            local max=f.hp.max
            local ok=num(shield)and shield>0 and num(max)and max>0
            f.shieldStripBG:SetHidden(not ok);f.shieldStrip:SetHidden(not ok)
            if ok then local width=math.max(1,math.floor(341*X.Clamp(shield/max,0,1)));if width~=f.lastStripWidth then f.shieldStrip:SetDimensions(width,3);f.lastStripWidth=width end end
        end
    end
    X.UpdateBoss();X.UpdateCooldowns()
end
function X.UpdateVanguard()
    if not X.hudReady then return end
    X.Try("Layout-Kontext",X.UpdateContext);X.Try("Ausrüstungs-Labor",X.UpdateGear);X.Try("Wunschliste",X.UpdateWishlist);X.Try("Sitzungsstatistik",X.UpdateSession);X.Try("Kampfverlauf",X.UpdateReplay)
end
if ZO_CreateStringId then
    for _,v in ipairs({{"GEAR_TOGGLE","Ausrüstungs-Labor"},{"WISH_TOGGLE","Wunschliste"},{"SESSION_TOGGLE","Sitzungsstatistik"},{"REPLAY_TOGGLE","Kampfverlauf"},{"VANGUARD_NEXT","Nächste Auswahl"},{"VANGUARD_PREV","Vorige Auswahl"}})do ZO_CreateStringId("SI_BINDING_NAME_XBN_"..v[1],"XBuild: "..v[2])end
end
function X.VanguardMove(delta)
    if X.db.gearOpen then X.SelectGear((X.db.gearSelected or 1)+delta)
    elseif X.db.wishlistOpen then X.WishSelect(delta)
    elseif X.db.replayOpen then X.ReplayStep(delta)end
end
