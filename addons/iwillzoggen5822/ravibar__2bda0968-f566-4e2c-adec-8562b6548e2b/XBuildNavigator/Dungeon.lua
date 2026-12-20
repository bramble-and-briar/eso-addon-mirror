-- ESO collection-driven dungeon and monster set browser. No guessed drop tables.
local X=XBN
local function read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c,d,e=pcall(fn,...);if ok then return a,b,c,d,e end
end
local function changed(c,s)
    s=tostring(s or "");if c.lastText~=s then c:SetText(s);c.lastText=s end
end
local function labelPath(category)
    local names,seen={},{}
    local leaf=""
    for _=1,8 do
        if type(category)~="number" or category<=0 or seen[category] then break end
        seen[category]=true
        local n=read(GetItemSetCollectionCategoryName,category)
        if type(n)=="string" and n~="" then n=X.Clean(n);if leaf==""then leaf=n end;table.insert(names,1,n) end
        category=read(GetItemSetCollectionCategoryParentId,category)
    end
    return leaf,table.concat(names," / ")
end
local function kindOf(id,path)
    local t=read(GetItemSetType,id)
    if ITEM_SET_TYPE_DUNGEON~=nil and t==ITEM_SET_TYPE_DUNGEON then return "Dungeon-Sets" end
    if ITEM_SET_TYPE_MONSTER~=nil and t==ITEM_SET_TYPE_MONSTER then return "Monster-Sets" end
    -- Older clients: use category metadata, never assume arbitrary regions are dungeons.
    if t==nil then
        if X.Contains(path,"monsterset") or X.Contains(path,"monster set") then return "Monster-Sets" end
        if X.Contains(path,"verlies") or X.Contains(path,"dungeon") or X.Contains(path,"prüfungen") or X.Contains(path,"trial") or X.Contains(path,"arena") then return "Dungeon-Sets" end
    end
end
function X.DungeonGroups()
    local sig=table.concat({tostring(X.catalogRevision or 0),X.db.dungeonSearch,X.db.dungeonType},"|")
    if X.dungeonCache and X.dungeonCache.sig==sig then return X.dungeonCache.groups end
    local revision=X.catalogRevision or 0
    if not X.dungeonIndex or X.dungeonIndex.revision~=revision then
        local index={revision=revision,sets={}};local paths={}
        for _,set in ipairs(X.catalog or {}) do
            local cat=read(GetItemSetCollectionCategoryId,set.id);local pathKey=cat or 0
            if not paths[pathKey] then local name,path=labelPath(cat);paths[pathKey]={name=name,path=path} end
            local info=paths[pathKey]
            local k=kindOf(set.id,info.path)
            if k then index.sets[#index.sets+1]={set=set,cat=cat,name=info.name,path=info.path,kind=k}end
        end
        X.dungeonIndex=index
    end
    local map={}
    for _,entry in ipairs(X.dungeonIndex.sets) do
        local set,cat,name,path,k=entry.set,entry.cat,entry.name,entry.path,entry.kind
        if X.db.dungeonType=="Alle" or k==X.db.dungeonType then
            local q=X.db.dungeonSearch
            if q=="" or X.Contains(name,q) or X.Contains(path,q) or X.Contains(set.name,q) then
                local id=type(cat)=="number" and cat>0 and cat or (k=="Monster-Sets" and -2 or -1)
                local g=map[id]
                if not g then g={id=id,name=name~="" and name or "Nicht zugeordnet · "..k,path=path,sets={}};map[id]=g end
                g.sets[#g.sets+1]={id=set.id,name=set.name,kind=k}
            end
        end
    end
    local out={}
    for _,g in pairs(map)do
        table.sort(g.sets,function(a,b)return X.Normalize(a.name)<X.Normalize(b.name)end);out[#out+1]=g
    end
    table.sort(out,function(a,b)return X.Normalize(a.name)<X.Normalize(b.name)end)
    X.dungeonCache={sig=sig,groups=out};return out
end
function X.DungeonSelection()
    local g,s,gi,si
    local groups=X.DungeonGroups()
    for i,v in ipairs(groups)do if v.id==X.db.dungeonGroup then g=v;gi=i;break end end
    if not g then g=groups[1];gi=1 end
    if g then
        X.db.dungeonGroup=g.id
        for i,v in ipairs(g.sets)do if v.id==X.db.dungeonSet then s=v;si=i;break end end
        if not s then s=g.sets[1];si=1 end
        X.db.dungeonSet=s and s.id or 0
    else X.db.dungeonGroup=0;X.db.dungeonSet=0 end
    return g,s,gi or 1,si or 1
end
function X.SelectDungeonGroup(id)
    X.db.dungeonGroup=id;X.db.dungeonSet=0;X.db.dungeonPage=1;X.DungeonSelection();X.UpdateDungeon()
end
function X.SelectDungeonSet(id)
    X.db.dungeonSet=id;X.db.dungeonPage=1;X.DungeonSelection();X.UpdateDungeon()
end
function X.DungeonMove(delta,groups)
    local g,s,gi,si=X.DungeonSelection()
    if not g then return end
    local list=groups and X.DungeonGroups() or g.sets
    local i=math.floor(X.Clamp((groups and gi or si)+delta,1,#list))
    if groups then X.SelectDungeonGroup(list[i].id) else X.SelectDungeonSet(list[i].id) end
end
function X.DungeonDetails(id)
    local yes,name,n=read(GetItemSetInfo,id)
    local out={name=type(name)=="string" and name or X.SetName(id),bonuses={},pieces={}}
    if yes and type(n)=="number" then
        for i=1,math.min(30,n) do
            local required,desc,perfected=read(GetItemSetBonusInfo,id,i)
            if type(required)=="number" and type(desc)=="string" and desc~="" then
                out.bonuses[#out.bonuses+1]={title=required.." Teile"..(perfected and " · Perfektioniert" or ""),text=X.Clean(desc)}
            end
        end
    end
    local count=read(GetNumItemSetCollectionPieces,id)
    out.count=type(count)=="number" and count or nil
    out.unlocked=read(GetNumItemSetCollectionSlotsUnlocked,id)
    local seen={}
    for i=1,math.min(200,out.count or 0)do
        local piece,slot=read(GetItemSetCollectionPieceInfo,id,i)
        local link=piece and read(GetItemSetCollectionPieceItemLink,piece,LINK_STYLE_DEFAULT,ITEM_TRAIT_TYPE_NONE)
        if type(link)=="string" and link~="" and not seen[link] then
            seen[link]=true
            local unlocked=slot~=nil and read(IsItemSetCollectionSlotUnlocked,id,slot)
            out.pieces[#out.pieces+1]={title=X.LinkName(link),text=unlocked==true and "In Sammlung" or unlocked==false and "Noch nicht gesammelt" or "Sammlungsstatus unbekannt",link=link}
        end
    end
    local src=X.SetSources(id);local names,seenNames={},{}
    for _,v in ipairs(src.names or {})do local clean=X.Clean(v);if clean~="" and not seenNames[clean]then names[#names+1]=clean;seenNames[clean]=true end end
    out.sources=names
    return out
end
function X.DungeonSelectedDetails()
    local _,s=X.DungeonSelection()
    if not s then return nil end
    local signature=tostring(s.id)..":"..tostring(X.catalogRevision or 0)..":"..tostring(X.inventoryRevision or 0)
    if not X.dungeonDetailCache or X.dungeonDetailCache.sig~=signature then X.dungeonDetailCache={sig=signature,data=X.DungeonDetails(s.id)} end
    return X.dungeonDetailCache.data
end
local function detailEntries()
    local d=X.DungeonSelectedDetails()
    if not d then return {},nil end
    if X.db.dungeonMode=="Boss-Notizen" and X.DungeonBossEntries then return X.DungeonBossEntries(),d end
    if X.db.dungeonMode=="Beute" then return d.pieces,d else return d.bonuses,d end
end
function X.DungeonPage(delta)
    local rows=detailEntries()
    local size=X.db.dungeonMode=="Beute" and 5 or 2
    X.db.dungeonPage=math.floor(X.Clamp(X.db.dungeonPage+delta,1,math.max(1,math.ceil(#rows/size))))
    X.UpdateDungeon()
end
function X.DungeonTrack()
    local _,s=X.DungeonSelection();if not s then return end
    X.db.search=s.name;X.db.pins=true;X.db.filters.Dungeon=true;X.db.filters.Reiseziel=true;X.Changed();X.Say("Kartensuche: "..s.name.." · nur belegte Reise-/Fundhinweise")
end
function X.DungeonAddGoal(slot)
    local _,set=X.DungeonSelection()
    if not set or not slot then return end
    X.SetGoal(slot,set.id,"",set.name,"","");X.Say("Build-Ziel hinzugefügt: "..set.name)
end
function X.DungeonChat()
    local g,s=X.DungeonSelection();if not s then X.Say("Kein Set verfügbar.");return end
    local d=X.DungeonSelectedDetails()
    X.Say(s.name.." · "..g.name.."\n"..(#d.sources>0 and table.concat(d.sources,", ") or "Keine zusätzlichen Fundorte"))
    for _,b in ipairs(d.bonuses)do X.Say(b.title..": "..b.text)end
    if #d.bonuses==0 then X.Say("Setboni nicht verfügbar.")end
end
local function clickable(c,fn)
    if c.SetHandler and c.SetMouseEnabled then c:SetMouseEnabled(true);c:SetHandler("OnMouseUp",function(_,button,inside)if inside~=false and (not MOUSE_BUTTON_INDEX_LEFT or button==MOUSE_BUTTON_INDEX_LEFT) then fn()end end) end
end
function X.CreateDungeon(label,texture,rect,anch,bar,updateBar)
    local f=X.frames.dungeon
    f.meta=label(f.root,16,42,1088,32,24)
    f.groupHeader=label(f.root,18,79,338,28,21);f.groupHeader:SetText("SAMMLUNGS-GEBIETE")
    f.groups={}
    for i=1,5 do
        local y=111+(i-1)*47;local bg=rect(f.root,18,y,338,42,.06,.10,.13,.98)
        local name=label(f.root,26,y,320,42,22);f.groups[i]={bg=bg,name=name}
        local j=i;clickable(bg,function()local row=f.groups[j];if row.id then X.SelectDungeonGroup(row.id)end end)
    end
    f.setHeader=label(f.root,18,350,338,29,21);f.setHeader:SetText("SETS & LOOT")
    f.sets={}
    for i=1,5 do
        local y=384+(i-1)*42;local bg=rect(f.root,18,y,338,37,.06,.10,.13,.98)
        local name=label(f.root,26,y,320,37,21);f.sets[i]={bg=bg,name=name}
        local j=i;clickable(bg,function()local row=f.sets[j];if row.id then X.SelectDungeonSet(row.id)end end)
    end
    f.detailBg=rect(f.root,375,82,727,523,.025,.045,.065,.97)
    f.setName=label(f.root,390,95,695,40,30)
    f.sources=label(f.root,390,141,695,75,22)
    f.collection=label(f.root,390,221,695,35,22)
    f.detailTitle=label(f.root,390,259,695,31,24);f.rows={}
    for i=1,5 do
        local heading=label(f.root,390,304+(i-1)*52,695,27,22)
        local body=label(f.root,390,331+(i-1)*52,695,26,19)
        f.rows[i]={heading=heading,body=body}
    end
    -- Large bonus text is separate to permit multiple lines and full chat output.
    f.bonusRows={}
    for i=1,2 do
        local y=304+(i-1)*145
        local heading=label(f.root,390,y,695,30,24)
        local body=label(f.root,390,y+33,695,108,22)
        f.bonusRows[i]={heading=heading,body=body}
    end
    f.footer=label(f.root,18,615,1084,34,22)
end
function X.UpdateDungeon()
    local f=X.frames.dungeon;if not f or not f.rows then return end
    local l=X.Layout().dungeon
    local visible=X.HudShowing() and X.db.hud and X.db.theme~="ESO" and X.FrameAllowed("dungeon") and X.db.dungeonOpen and not X.db.menuOpen and not X.db.inventoryOpen and not (X.db.combatFocus and X.InCombat())
    f.root:SetHidden(not visible);if not visible then return end
    local groups=X.DungeonGroups();local g,s,gi,si=X.DungeonSelection()
    changed(f.meta,#groups.." Gebiete  ·  "..X.db.dungeonType..(X.db.dungeonSearch~="" and "  ·  "..X.db.dungeonSearch or ""))
    local function fill(rows,list,index)
        local start=math.floor((index-1)/5)*5
        for i,row in ipairs(rows)do
            local v=list[start+i];row.id=v and v.id or nil
            row.bg:SetHidden(not v);row.name:SetHidden(not v)
            if v then changed(row.name,v.name..(v.sets and " ("..#v.sets..")" or ""));row.bg:SetCenterColor(start+i==index and .15 or .06,start+i==index and .23 or .10,start+i==index and .25 or .13,1)end
        end
    end
    fill(f.groups,groups,gi);fill(f.sets,g and g.sets or {},si)
    local rows,d=detailEntries()
    changed(f.setName,s and s.name or "Keine passenden Dungeon-Sets")
    changed(f.sources,d and ("Sammlung: "..(g.path~="" and g.path or g.name)..(#d.sources>0 and "\nFundhinweis: "..table.concat(d.sources,", ") or "\nKeine weiteren Funddaten")) or "Verfügbare ESO-Sammlungsdaten werden verwendet.")
    changed(f.collection,d and ("Sammlung: "..(d.unlocked or "—").." freigeschaltete Plätze · "..(d.count or "—").." mögliche Teile") or "")
    local loot=X.db.dungeonMode=="Beute";local size=loot and 5 or 2
    local pages=math.max(1,math.ceil(#rows/size));local page=math.floor(X.Clamp(X.db.dungeonPage,1,pages));X.db.dungeonPage=page
    changed(f.detailTitle,X.db.dungeonMode.."  ·  "..page.."/"..pages..(#rows==0 and "  ·  Keine Daten" or ""))
    local function entries(controls,active)
        for i,row in ipairs(controls)do
            local v=active and rows[(page-1)*size+i]
            row.heading:SetHidden(not v);row.body:SetHidden(not v)
            if v then changed(row.heading,v.title);changed(row.body,v.text)end
        end
    end
    entries(f.rows,loot);entries(f.bonusRows,not loot)
    changed(f.footer,"Erweiterungen > XBuild 04 · Dungeon-Browser   |   Boni vollständig: /xbn dungeoninfo")
end
function X.ToggleDungeon()
    if X.CloseVanguardWindows then X.CloseVanguardWindows()end;X.db.dungeonOpen=not X.db.dungeonOpen;X.db.inventoryOpen=false;X.db.menuOpen=false;X.UpdateDungeon();X.UpdateInventory();X.UpdateMenu()
end

if ZO_CreateStringId then
    for _,v in ipairs({{"DUNGEON_TOGGLE","Dungeon-Browser öffnen"},{"DUNGEON_NEXT_GROUP","Nächstes Sammlungsgebiet"},{"DUNGEON_PREVIOUS_GROUP","Voriges Sammlungsgebiet"},{"DUNGEON_NEXT_PAGE","Nächste Dungeon-Detailseite"}})do
        ZO_CreateStringId("SI_BINDING_NAME_XBN_"..v[1],"XBuild: "..v[2])
    end
end
