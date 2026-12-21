-- 8.4: native ESO scene integration, original controller-first XBuild interface.
-- No input injection or protected actions: directional input and keybind strip
-- belong to the scene and are released whenever it leaves.
local X=XBN
local NAME="XBN_Central84"
local KEYBOARD_NAME="XBN_Central84Keyboard"
local H={focus=1,scroll=1,page="home",window=nil,stack={},nextInput=0}
X.hub=H
local function call(obj,key,...)
    if not obj or type(obj[key])~="function"then return false end
    return pcall(obj[key],obj,...)
end
local function read(obj,key,...)
    local ok,a,b=call(obj,key,...);if ok then return a,b end
end
local function current()
    local scene=read(SCENE_MANAGER,"GetCurrentScene")
    return read(scene,"GetName")
end
local function scene(name)return read(SCENE_MANAGER,"GetScene",name)end
local function active()local n=current();return H.active and (n==NAME or n==KEYBOARD_NAME)end
function X.HubSceneShowing()return active()==true end
function X.HubOwnsFrame(id)return active()and (id=="menu"or id==H.window)end
local function gamepad()
    if type(IsInGamepadPreferredMode)~="function"then return false end
    local ok,v=pcall(IsInGamepadPreferredMode);return ok and v==true
end
local function allowed()
    return H.ready and X.hudReady and X.db and (gamepad() and H.scene or not gamepad() and H.keyboardScene) and X.NativeEnabled() and X.WantsNativeSkin("mainmenu") and not X.recoveryPause and not H.failed
end
local function shouldReplace()return allowed() and X.db.hubReplace end
local function text(c,s)
    s=tostring(s or "");if c.lastText~=s then c:SetText(s);c.lastText=s end
end
local function hide(c,v)if c then c:SetHidden(v)end end
local function click(control,fn)
    control:SetMouseEnabled(true)
    control:SetHandler("OnMouseUp",function(_,button,inside)
        if inside~=false and (not MOUSE_BUTTON_INDEX_LEFT or button==MOUSE_BUTTON_INDEX_LEFT)then fn()end
    end)
end
local windows={inventory={"inventoryOpen","UpdateInventory","Inventar-Analyse"},gear={"gearOpen","UpdateGear","Ausrüstungs-Labor"},
    dungeon={"dungeonOpen","UpdateDungeon","Dungeon & Set-Beute"},wishlist={"wishlistOpen","UpdateWishlist","Wunschliste"},
    session={"sessionOpen","UpdateSession","Sitzungsstatistik"},replay={"replayOpen","UpdateReplay","Kampfverlauf"},
    stats={"statsOpen","UpdateStatPanel","Charakterwerte"},checklist={"checklistOpen","UpdateChecklist","Build-Aufgaben"},
    report={"reportOpen","UpdateFightReport","Kampfbericht"},lexicon={"lexiconOpen","UpdateLexicon","Loot-Lexikon"}}
local function clearWindows()
    local old=H.window;H.window=nil
    for id,v in pairs(windows)do X.db[v[1]]=false;hide(X.frames[id] and X.frames[id].root,true)end
    if old and X.frames[old] then X.PositionFrame(X.frames[old],X.Layout()[old],GuiRoot:GetDimensions())end
end
local function base()
    if type(SCENE_MANAGER.ShowBaseScene)=="function"then SCENE_MANAGER:ShowBaseScene()
    else SCENE_MANAGER:Show("hud")end
end
local function originalName()
    if scene("mainMenuGamepad") and gamepad()then return "mainMenuGamepad"end
    for _,n in ipairs({"gameMenuInGame","gameMenu","mainMenuGamepad"})do if scene(n)then return n end end
end
function X.HubOriginalMenu()
    H.bypass=true
    local native=originalName()
    if native then local ok,result=call(SCENE_MANAGER,"Show",native);if ok and result~=false then return true end end
    if H.active then pcall(base)end
    return false
end
local leave
local function fail(err)
    X.Report("Zentrale",err);H.failed=true
    if leave then pcall(leave)end
    if H.keysActive then call(KEYBIND_STRIP,"RemoveKeybindButtonGroup",H.keys)end
    if H.direction then call(DIRECTIONAL_INPUT,"Deactivate",H)end
    H.keysActive=false;H.direction=false;H.active=false;H.editing=nil;H.requestAt=nil
    pcall(clearWindows);X.db.menuOpen=false;pcall(hide,X.frames.menu and X.frames.menu.root,true)
    X.HubOriginalMenu()
end
local function safe(fn,...)
    local ok,a=pcall(fn,...);if not ok then fail(a);return false end;return a
end
local function title(s)return {label=s,type="section"}end
local function action(s,t,fn)return {label=s,tooltip=t,type="button",clickHandler=fn}end
local function enter(page)
    H.stack[#H.stack+1]={page=H.page,focus=H.focus,scroll=H.scroll}
    H.page=page;H.focus=1;H.scroll=1;H.message=nil;X.HubRender()
end
local function showWindow(id)
    local v=windows[id];if not v or not X.frames[id]then return end
    if X.layoutPreview then X.EndLayoutPreview(true)end
    clearWindows();H.window=id;X.db.menuOpen=false;X.db[v[1]]=true
    X.HubFit(X.frames[id],GuiRoot:GetDimensions())
    local fn=X[v[2]]
    if type(fn)=="function"then fn()else X.UpdateVanguard()end
    X.HubRender()
end
local function goNative(names)
    for _,name in ipairs(names)do
        if scene(name) and (name:lower():find("gamepad",1,true)~=nil)==gamepad()then
            local ok,result
            if SCENE_MANAGER.Push then ok,result=call(SCENE_MANAGER,"Push",name)else ok,result=call(SCENE_MANAGER,"Show",name)end
            if ok and result~=false then return end
        end
    end
    H.message="Native Funktion nicht direkt erreichbar. ESO-Menü wird geöffnet."
    X.Say(H.message);X.HubOriginalMenu()
end
local native={
    {"Inventar & Ausrüstung","Gegenstände anlegen, benutzen, verwalten",{"gamepad_inventory_root","inventory"}},
    {"Charakter","Attribute, Charakter und Ausrüstung",{"gamepad_character","stats"}},
    {"Fähigkeiten","Fähigkeiten und Fertigkeitspunkte",{"gamepad_skills_root","gamepad_skills","skills"}},
    {"Weltkarte","Reisen und Welt-Entdecker-Pins",{"gamepad_worldMap","worldMap"}},
    {"Quests / Journal","Native Quests und Journal",{"gamepad_quest_journal","gamepadQuestJournal","questJournal"}},
    {"Sammlungen","Reittiere, Begleiter und Sammlungen",{"gamepadCollectionsBook","gamepadCollections","collectionsBook"}},
    {"Champion","Championpunkte verwalten",{"gamepad_championPerks","gamepadChampionPerks","championPerks"}},
    {"Gruppen & Aktivitäten","Native Dungeon-Suche und Gruppenfunktionen",{"gamepad_groupList","gamepad_groupFinder","gamepad_activity_finder_root"}},
    {"Gilden & Sozial","Gilden und soziale Funktionen",{"gamepad_guild_hub","gamepad_friends","gamepadFriends"}},
    {"Post","Nachrichten lesen und verschicken",{"gamepadMail","gamepad_mail","mailInbox"}},
}
local groupTitles={hud={"HUD & Design","UI-Stile, HUD-Module und Lesbarkeit"},inventory={"Inventar & Ausrüstung","Bestandsfilter, Ausrüstungsplanung, Wunschliste"},build={"Build-Planer","Ausrüstung, Sets, Skills, Materialien, Profile"},map={"Karte & Farmen","Entdecker, Lexikon, Touren und Dungeon-Loot"},combat={"Kampfsystem","Kampfzahlen, Rotation, DPS und Rekorde"},layout={"Layout & Diagnose","Skala, Position, Vorschau, Profile und Reparatur"},scenes={"Quests & Dialoge","Kamera, Symbole, Quests und Gruppen-HUD"},graphics={"Grafik & Farblook","Farbprofile und UI-Filter"},maintenance={"Auto-Wartung","Ladungen, Reparatur und Vorgaben"}}
local home={
    action("Spielmenüs","Originale ESO-Funktionen im neuen Design öffnen.",function()enter("native")end),
    action("XBuild-Funktionen","Direkter Zugriff auf alle XBuild-Werkzeuge.",function()enter("tools")end),
    action("Build-Planer","Ausrüstung, Fähigkeiten, Materialien und Profile bearbeiten.",function()enter("build")end),
    action("Karte & Farmen","Welt-Entdecker, Loot-Suche, Touren und Dungeon-Loot.",function()enter("map")end),
    action("Kampf & Statistik","Schadenszahlen, Kampfbericht, Rekorde und Rotation.",function()enter("combat")end),
    action("HUD & Einstellungen","Alle Design-, Layout-, Dialog- und Wartungsoptionen.",function()enter("config")end),
    action("ESO-Originalmenü","Vollständiger Zugriff auf ESO, System, Shop und Abmelden.",X.HubOriginalMenu),
    action("Zurück ins Spiel","Zentrale schließen.",function()base()end),
}
local windowOrder={"inventory","gear","dungeon","wishlist","session","replay","stats","checklist","report","lexicon"}
local function rows()
    if H.page=="home"then return home end
    local r={}
    if H.page=="native"then
        for _,n in ipairs(native)do local spec=n;r[#r+1]=action(n[1],n[2],function()goNative(spec[3])end)end
        r[#r+1]=action("Alle ESO-Funktionen","Originalmenü öffnen.",X.HubOriginalMenu)
    elseif H.page=="tools"then
        for _,id in ipairs(windowOrder)do local key=id;local v=windows[key];r[#r+1]=action(v[3],"Direkte interaktive XBuild-Ansicht öffnen.",function()showWindow(key)end)end
        r[#r+1]=action("Farm-Tour starten","Berechnet die Tour bei Rückkehr ins Spiel.",function()X.pendingFarm="start";base()end)
    elseif H.page=="config"then
        for _,key in ipairs(X.hubGroupOrder or {})do local k=key;local desc=groupTitles[k];r[#r+1]=action(desc[1],desc[2],function()enter(k)end)end
    else
        local section
        for _,d in ipairs(X.hubSettings and X.hubSettings[H.page] or {})do
            if d.type=="section"then section=d.label
            else
                if section then r[#r+1]={type="section",label=section};section=nil end
                r[#r+1]=d
            end
        end
    end
    return r
end
local function selected()
    local list=rows();H.focus=math.floor(X.Clamp(H.focus,1,math.max(1,#list)))
    return list[H.focus],list
end
local function value(d)
    if not d or not d.getFunction then return end
    local ok,v=pcall(d.getFunction);if ok then return v end
end
local function valueText(d)
    if d.type=="button"then return "Öffnen  ›"end
    if d.type=="section"then return ""end
    local v=value(d)
    if d.type=="toggle"then return v==true and "AN" or v==false and "AUS" or "—"end
    if d.type=="slider"then return v~=nil and tostring(v)..(d.unit or "") or "—"end
    return v~=nil and tostring(v) or "—"
end
local function choices(d)
    local out=d.items
    if type(out)=="function"then local ok,v=pcall(out);out=ok and v end
    return type(out)=="table"and out or {}
end
local function apply(d,delta)
    if not d or not d.setFunction then return end
    local v=value(d)
    if d.type=="toggle"then d.setFunction(not v)
    elseif d.type=="slider" and type(v)=="number"then d.setFunction(X.Clamp(v+delta*(d.step or 1),d.min,d.max))
    elseif d.type=="pick"then
        local list=choices(d);if #list==0 then return end
        local i=0;for index,item in ipairs(list)do if item.name==v then i=index;break end end
        local nextItem=list[(i-1+delta)%#list+1]
        d.setFunction(nil,nextItem.name,nextItem)
    end
end
local function cancelEdit(save)
    local d=H.editing;if not d then return end
    H.editing=nil
    local edit=H.controls.edit
    local value=read(edit,"GetText")
    call(edit,"LoseFocus");hide(edit,true);hide(H.controls.editBG,true)
    if save and value~=nil then d.setFunction(value)end
end
local function startEdit(d)
    if not H.controls.edit then H.message="Texteingabe auf diesem Client nicht verfügbar.";return end
    H.editing=d
    local e=H.controls.edit
    e:SetText(tostring(value(d) or ""));hide(H.controls.editBG,false);hide(e,false)
    if not call(e,"TakeFocus")then cancelEdit(false);H.message="Native Texteingabe nicht verfügbar."end
end
local function windowMove(dir,side)
    local id=H.window
    if id=="inventory"then X.InventoryMove(dir*(side and 1 or 4))
    elseif id=="dungeon"then X.DungeonMove(dir,not side)
    elseif id=="gear"or id=="wishlist"or id=="replay"then X.VanguardMove(dir)
    elseif id=="report"then if side then X.ReportAbilityStep(dir)else X.db.reportIndex=math.floor(X.Clamp(X.db.reportIndex+dir,1,math.max(1,#X.db.combatHistory)));X.UpdateFightReport()end
    elseif id=="checklist"then X.ChecklistStep(dir)
    elseif id=="lexicon"then X.LexiconPage(dir)end
end
local windowSettings={inventory="inventory",gear="build",dungeon="map",wishlist="inventory",session="inventory",replay="combat",stats="build",checklist="build",report="combat",lexicon="map"}
local function windowOptions()
    local page=windowSettings[H.window]
    if page then clearWindows();X.db.menuOpen=true;enter(page)end
end
local function windowAction()
    if H.window=="inventory"then X.InventoryTrack()
    elseif H.window=="dungeon"then X.DungeonTrack()
    elseif H.window=="wishlist"then X.WishTrack()
    elseif H.window=="stats"then X.SaveBuildSnapshot()
    elseif H.window=="gear"then X.GearTrack()
    elseif H.window=="report"then X.ReportAbilityStep(1)
    elseif H.window=="checklist"then X.ChecklistStep(1)
    elseif H.window=="lexicon"then clearWindows();enter("map")
    elseif H.window=="session"then windowOptions()
    elseif H.window=="replay"then X.VanguardMove(1)end
end
function X.HubMove(delta,horizontal)
    if not active()or H.editing then return end
    if H.window then windowMove(delta,horizontal);return end
    local d,list=selected()
    if horizontal then apply(d,delta);for _,id in ipairs(windowOrder)do if X.db[windows[id][1]]then showWindow(id);break end end else
        local i=H.focus
        repeat i=i+delta until i<1 or i>#list or list[i].type~="section"
        if i>=1 and i<=#list then H.focus=i end
    end
    X.HubRender()
end
function X.HubSelect()
    if not active()then return end
    if H.editing then cancelEdit(true)
    elseif H.window then windowAction()
    else
        local d=selected()
        if d then
            if d.type=="button"then d.clickHandler()
            elseif d.type=="edit"then startEdit(d)
            else apply(d,1)end
        end
        if active() and not H.window then
            for _,id in ipairs(windowOrder)do
                if X.db[windows[id][1]]then showWindow(id);break end
            end
        end
    end
    if active()then X.HubRender()end
end
function X.HubBack()
    if H.editing then cancelEdit(false)
    elseif H.window then clearWindows();H.window=nil;X.db.menuOpen=true
    elseif #H.stack>0 then
        if X.layoutPreview then X.EndLayoutPreview(true)end
        local old=table.remove(H.stack);H.page=old.page;H.focus=old.focus;H.scroll=old.scroll
    else base();return end
    X.HubRender()
end
function H:UpdateDirectionalInput()
    if not active()or H.editing then return end
    local x,y=read(DIRECTIONAL_INPUT,"GetXY",ZO_DI_LEFT_STICK,ZO_DI_DPAD)
    if type(x)~="number"or type(y)~="number"then return end
    local axis,delta
    if math.abs(x)>math.abs(y)and math.abs(x)>.45 then axis="x";delta=x>0 and 1 or -1
    elseif math.abs(y)>.45 then axis="y";delta=y>0 and -1 or 1 end
    if not axis then H.lastAxis=nil;H.nextInput=0;return end
    local signature=axis..delta;local now=X.Now()
    if signature~=H.lastAxis or now>=H.nextInput then
        H.nextInput=now+(signature==H.lastAxis and .11 or .30);H.lastAxis=signature
        safe(X.HubMove,delta,axis=="x")
    end
end
function X.HubFit(f,sw,sh)
    if not f or not sw or not sh or sw<=0 or sh<=0 then return end
    local h=f.liveH or f.h
    local scale=math.min(sw*.92/f.w,sh*.82/h,3.5)
    if X.layoutPreview and f.id=="menu"then scale=math.min(scale,sw*.52/f.w,sh*.72/h)end
    local x=(sw-f.w*scale)*.5
    if X.layoutPreview and f.id=="menu"then x=sw-f.w*scale-sw*.015 end
    f.root:SetScale(scale);f.root:ClearAnchors();f.root:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,(sh-h*scale)*.43)
    f.root:SetAlpha(1)
    if f.skin then f.skin:SetAlpha(1)end
end
function X.CreateHubControls(label,texture,rect,anch)
    local f=X.frames.menu;local c={rows={},all={}};H.controls=c
    local function add(o)c.all[#c.all+1]=o;o:SetHidden(true);return o end
    c.header=add(label(f.root,24,44,990,38,28))
    c.section=add(label(f.root,28,92,620,28,22))
    c.detailBG=add(rect(f.root,682,92,330,388,.046,.054,.062,.98))
    c.detailTitle=add(label(f.root,700,110,294,76,27))
    c.detail=add(label(f.root,700,194,294,210,21))
    c.detailValue=add(label(f.root,700,412,294,53,24))
    c.minusBG=add(rect(f.root,700,415,56,41,.17,.13,.08,1))
    c.plusBG=add(rect(f.root,938,415,56,41,.17,.13,.08,1))
    c.minus=add(label(f.root,712,418,34,32,28));text(c.minus,"−")
    c.plus=add(label(f.root,950,418,34,32,28));text(c.plus,"+")
    click(c.minusBG,function()safe(X.HubMove,-1,true)end);click(c.plusBG,function()safe(X.HubMove,1,true)end)
    for i=1,8 do
        local y=127+(i-1)*43
        local bg=add(rect(f.root,23,y,640,40,.055,.07,.085,.97))
        local rail=add(rect(f.root,23,y,5,40,.73,.60,.39,1))
        local name=add(label(f.root,38,y+2,430,36,23))
        local val=add(label(f.root,474,y+2,175,36,21));val:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        c.rows[i]={bg=bg,rail=rail,name=name,val=val}
        local index=i;click(bg,function()if active()then H.focus=H.scroll+index-1;safe(X.HubSelect)end end)
    end
    c.backBG=add(rect(f.root,23,486,190,43,.12,.13,.14,1))
    c.back=add(label(f.root,35,489,168,35,23));text(c.back,"‹  Zurück")
    click(c.backBG,function()safe(X.HubBack)end)
    c.guide=add(label(f.root,227,486,785,44,20))
    if CT_EDITBOX~=nil then
        local ok,e=pcall(WINDOW_MANAGER.CreateControl,WINDOW_MANAGER,nil,f.root,CT_EDITBOX)
        if ok and e and e.TakeFocus and e.GetText then
            c.editBG=add(rect(f.root,692,399,309,61,.03,.045,.055,1))
            c.edit=add(e);e:SetDimensions(293,49);anch(e,f.root,700,405);e:SetFont("ZoFontGamepadBold34")
            if e.SetMaxInputChars then e:SetMaxInputChars(160)end
            if e.SetVirtualKeyboardType and VIRTUAL_KEYBOARD_TYPE_DEFAULT then e:SetVirtualKeyboardType(VIRTUAL_KEYBOARD_TYPE_DEFAULT)end
            e:SetMouseEnabled(true)
            e:SetHandler("OnEnter",function()safe(cancelEdit,true);X.HubRender()end)
            e:SetHandler("OnEscape",function()safe(cancelEdit,false);X.HubRender()end)
            e:SetHandler("OnFocusLost",function()end)
        end
    end
end
local function legacyVisible(v)
    local f=X.frames.menu
    hide(f.meta,not v);hide(f.footer,not v)
    for _,r in ipairs(f.cards or {})do for _,c in pairs(r)do hide(c,not v)end end
end
function X.HubRender()
    if not active()or not H.controls then return end
    local f=X.frames.menu;local c=H.controls
    legacyVisible(false)
    local win=H.window~=nil
    hide(f.title,win);hide(f.skin,win);hide(f.bg,win)
    for _,o in ipairs(c.all)do if not H.editing or (o~=c.edit and o~=c.editBG)then hide(o,true)end end
    f.root:SetHidden(false)
    if win then
        if H.keysActive then call(KEYBIND_STRIP,"UpdateKeybindButtonGroup",H.keys)end
        local w=X.frames[H.window]
        if w then X.HubFit(w,GuiRoot:GetDimensions());local v=windows[H.window];if v and X[v[2]] then X[v[2]]()else X.UpdateVanguard()end end
        return
    end
    X.db.menuOpen=true;X.HubFit(f,GuiRoot:GetDimensions())
    text(f.title,"XBUILD NAVIGATOR  /  ZENTRALE")
    local d,list=selected()
    if d and d.type=="section"then
        for i=H.focus+1,#list do if list[i].type~="section"then H.focus=i;d=list[i];break end end
    end
    H.scroll=math.floor(X.Clamp(H.scroll,1,math.max(1,#list-7)))
    if H.focus<H.scroll then H.scroll=H.focus elseif H.focus>H.scroll+7 then H.scroll=H.focus-7 end
    for _,o in ipairs({c.header,c.section,c.detailBG,c.detailTitle,c.detail,c.detailValue,c.backBG,c.back,c.guide})do hide(o,false)end
    text(c.header,X.Clean(GetUnitName and GetUnitName("player")or "").."   ·   "..X.db.active.."   ·   "..X.ClockText())
    text(c.section,(groupTitles[H.page]and groupTitles[H.page][1]or H.page=="tools"and "XBuild-Funktionen"or H.page=="native"and "ESO-Spielmenüs"or H.page=="config"and "Einstellungen"or "Hauptmenü").."     "..H.focus.."/"..#list)
    for i,r in ipairs(c.rows)do
        local idx=H.scroll+i-1;local entry=list[idx]
        if entry then
            for _,o in pairs(r)do hide(o,false)end
            local focus=idx==H.focus
            X.Surface(r.bg,focus and .23 or .055,focus and .19 or .075,focus and .12 or .09,.98)
            X.Surface(r.rail,focus and 1 or .35,focus and .78 or .30,focus and .40 or .22,1)
            text(r.name,entry.label);text(r.val,valueText(entry))
            r.name:SetColor(entry.type=="section"and .73 or 1,entry.type=="section"and .64 or .94,entry.type=="section"and .42 or .78,1)
        end
    end
    text(c.detailTitle,d and d.label or "Keine Optionen")
    text(c.detail,H.message or d and d.tooltip or "")
    text(c.detailValue,d and valueText(d)or "")
    local adjust=d and (d.type=="slider" or d.type=="pick") and not H.editing
    if adjust then
        c.detailValue:SetDimensions(174,49);c.detailValue:ClearAnchors();c.detailValue:SetAnchor(TOPLEFT,f.root,TOPLEFT,760,412)
        c.detailValue:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        for _,o in ipairs({c.minusBG,c.plusBG,c.minus,c.plus})do hide(o,false)end
    else
        c.detailValue:SetDimensions(294,53);c.detailValue:ClearAnchors();c.detailValue:SetAnchor(TOPLEFT,f.root,TOPLEFT,700,412)
    end
    text(c.guide,H.editing and "Texteingabe  ·  A Speichern  ·  B Abbrechen"or gamepad() and "Steuerkreuz / Stick: Auswahl   ·   Links/Rechts: Wert   ·   A: Öffnen"or "Maus: auswählen / öffnen   ·   + / −: Wert ändern")
    if H.editing then hide(c.editBG,false);hide(c.edit,false);hide(c.detailValue,true)end
    if H.keysActive then call(KEYBIND_STRIP,"UpdateKeybindButtonGroup",H.keys)end
end
leave=function()
    H.active=false
    if H.editing then cancelEdit(false)end
    if X.layoutPreview then X.EndLayoutPreview(true)end
    if H.keysActive then call(KEYBIND_STRIP,"RemoveKeybindButtonGroup",H.keys)end
    if H.direction then call(DIRECTIONAL_INPUT,"Deactivate",H)end
    H.keysActive=false;H.direction=false;H.active=false
    clearWindows();X.db.menuOpen=false
    local f=X.frames.menu;for _,o in ipairs(H.controls.all)do hide(o,true)end
    legacyVisible(true);hide(f.skin,false);hide(f.bg,false);hide(f.title,false);hide(f.root,true)
    X.PositionFrame(f,X.Layout().menu,GuiRoot:GetDimensions())
end
local function onShown()
    H.requestAt=nil
    if H.active then return end
    if not allowed()then X.HubOriginalMenu();return end
    H.active=true;H.inputGamepad=gamepad();H.window=nil;H.page="home";H.stack={};H.focus=1;H.scroll=1
    clearWindows();X.db.menuOpen=true
    X.RestoreNativeHUD("ESO: Menü")
    for id,f in pairs(X.frames)do if id~="menu"then hide(f.root,true)end end
    X.HubRender()
    H.keysActive=true
    local ok,result=call(KEYBIND_STRIP,"AddKeybindButtonGroup",H.keys)
    if not ok or result==false then error("Native Menü-Tasten konnten nicht aktiviert werden")end
    H.keysActive=true
    if gamepad()then
        H.direction=true
        local good,ret=call(DIRECTIONAL_INPUT,"Activate",H,X.frames.menu.root)
        if not good or ret==false then error("Controller-Navigation nicht verfügbar")end
        H.direction=true
    end
end
function X.ShowHub()
    local name=gamepad()and NAME or KEYBOARD_NAME
    local expected=gamepad() and H.scene or H.keyboardScene
    if not allowed() or not expected or scene(name)~=expected then return false end
    H.requestAt=X.Now()
    local ok,result=call(SCENE_MANAGER,"Show",name)
    if not ok or result==false then H.requestAt=nil;return false end
    return true
end
function X.HubToggle()
    if active()then safe(base);return true end
    return X.ShowHub()
end
function X.HubWatchdog()
    if H.requestAt and X.Now()-H.requestAt>2 then H.requestAt=nil;if not active()and (X.HudShowing() or current()==NAME or current()==KEYBOARD_NAME)then X.HubOriginalMenu()end end
    if H.bypass and X.HudShowing() and not H.requestAt then H.bypass=false end
    if H.active and not active() then safe(leave)
    elseif active()then
        if not allowed() or H.inputGamepad~=gamepad()then X.HubOriginalMenu();return end
        if H.window and X.frames[H.window].root:IsHidden()then clearWindows();X.db.menuOpen=true;safe(X.HubRender)
        elseif X.frames.menu.root:IsHidden()then safe(X.HubRender)end
    end
end
function X.InitHub()
    if H.ready then return true end
    if H.failed then return false end
    if not X.hudReady or not H.controls or not X.hubSettings or not ZO_Scene or not ZO_FadeSceneFragment or
        not SCENE_MANAGER or not SCENE_MANAGER.GetScene or not SCENE_MANAGER.Show or not KEYBIND_STRIP or
        not KEYBIND_STRIP.AddKeybindButtonGroup or not KEYBIND_STRIP.RemoveKeybindButtonGroup or
        not DIRECTIONAL_INPUT or not DIRECTIONAL_INPUT.Activate or not DIRECTIONAL_INPUT.Deactivate or not DIRECTIONAL_INPUT.GetXY or
        not GAMEPAD_UI_MODE_FRAGMENT or not KEYBIND_STRIP_GAMEPAD_FRAGMENT then return false end
    local original=scene("mainMenuGamepad")
    if not original or not original.RegisterCallback then return false end
    local root=X.frames.menu.root
    if root.SetDrawTier and DT_HIGH then root:SetDrawTier(DT_HIGH)end
    H.scene=ZO_Scene:New(NAME,SCENE_MANAGER)
    H.scene:AddFragment(ZO_FadeSceneFragment:New(root))
    H.scene:AddFragment(GAMEPAD_UI_MODE_FRAGMENT)
    H.scene:AddFragment(KEYBIND_STRIP_GAMEPAD_FRAGMENT)
    local captions={inventory="Fundort suchen",gear="Build-Ziel suchen",dungeon="Set suchen",wishlist="Fundort suchen",session="Optionen",stats="Werte speichern",checklist="Nächstes Ziel",report="Fähigkeiten blättern",lexicon="Kartenoptionen",replay="Nächster Kampf"}
    H.keys={alignment=KEYBIND_STRIP_ALIGN_LEFT,
        {name=function()return H.editing and "Speichern"or H.window and captions[H.window]or "Öffnen / Ändern"end,keybind="UI_SHORTCUT_PRIMARY",callback=function()safe(X.HubSelect)end},
        {name="Zurück",keybind="UI_SHORTCUT_NEGATIVE",callback=function()safe(X.HubBack)end},
        {name="ESO-Menü",keybind="UI_SHORTCUT_SECONDARY",callback=function()safe(X.HubOriginalMenu)end},
        {name="Werkzeug-Optionen",keybind="UI_SHORTCUT_TERTIARY",visible=function()return H.window~=nil end,callback=function()safe(windowOptions)end},
    }
    local function stateChange(_,state)
        if state==SCENE_SHOWN or state=="shown"then safe(onShown)
        elseif state==SCENE_HIDING or state=="hiding"or state==SCENE_HIDDEN or state=="hidden"then
            if H.active then safe(leave)end
        end
    end
    H.scene:RegisterCallback("StateChange",stateChange)
    -- Separate mouse scene: only register it when the native mouse UI and
    -- shortcut fragments are actually exported by this client.
    local keyboardOriginal
    for _,n in ipairs({"gameMenuInGame","gameMenu"})do if scene(n) then keyboardOriginal=n;break end end
    if keyboardOriginal and MOUSE_UI_MODE_FRAGMENT and KEYBIND_STRIP_FADE_FRAGMENT and UI_SHORTCUTS_ACTION_LAYER_FRAGMENT then
        local ok,k=pcall(function()
            local k=ZO_Scene:New(KEYBOARD_NAME,SCENE_MANAGER)
            k:AddFragment(ZO_FadeSceneFragment:New(root));k:AddFragment(MOUSE_UI_MODE_FRAGMENT)
            k:AddFragment(KEYBIND_STRIP_FADE_FRAGMENT);k:AddFragment(UI_SHORTCUTS_ACTION_LAYER_FRAGMENT)
            k:RegisterCallback("StateChange",stateChange)
            return k
        end)
        if ok then
            H.keyboardScene=k
            scene(keyboardOriginal):RegisterCallback("StateChange",function(_,state)
                if (state==SCENE_SHOWN or state=="shown") and not gamepad() and shouldReplace() and not H.bypass and zo_callLater then
                    zo_callLater(function()if current()==keyboardOriginal and not gamepad() and shouldReplace() and not H.bypass then X.ShowHub()end end,0)
                end
            end)
        end
    end
    H.ready=true
    -- First try the native entry point: only from real HUD and only in
    -- gamepad mode. Never intercept native submenus or their back stack.
    if ZO_PreHook and MAIN_MENU_GAMEPAD and type(MAIN_MENU_GAMEPAD.ShowLastCategory)=="function"then
        pcall(ZO_PreHook,MAIN_MENU_GAMEPAD,"ShowLastCategory",function()
            if shouldReplace()and X.HudShowing()and not H.bypass then return X.ShowHub()end
            return false
        end)
    end
    -- Fallback for clients entering the main root by a different path.
    original:RegisterCallback("StateChange",function(_,state)
        if (state==SCENE_SHOWN or state=="shown")and gamepad() and shouldReplace() and not H.bypass then
            if zo_callLater then zo_callLater(function()if current()=="mainMenuGamepad"and gamepad()and shouldReplace()and not H.bypass then X.ShowHub()end end,0)end
        end
    end)
    return true
end
