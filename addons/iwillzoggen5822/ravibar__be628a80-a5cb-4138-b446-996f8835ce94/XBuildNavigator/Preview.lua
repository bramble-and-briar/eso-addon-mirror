-- Isolated live layout preview. These controls are copies of the actual
-- registered HUD geometry, not game state. They never accept gameplay input.
local X=XBN
local function read(c,m,...)
    if not c or type(c[m])~="function" then return nil end
    local ok,a,b,d,e=pcall(c[m],c,...)
    if ok then return a,b,d,e end
end
local function place(c,parent,x,y)
    c:ClearAnchors();c:SetAnchor(TOPLEFT,parent,TOPLEFT,x or 0,y or 0)
end
local function sceneName()
    if not SCENE_MANAGER then return nil end
    local scene=read(SCENE_MANAGER,"GetCurrentScene")
    return read(scene,"GetName")
end
local function txt(c,s)if c then c:SetText(tostring(s or ""));c:SetHidden(false)end end
local function copyFont(source,c)
    c.baseFont=source.baseFont or 24;c.fontHeight=source.fontHeight
    c.maxFont=source.maxFont;c.isNumber=source.isNumber;c.xbnFrameId=source.xbnFrameId
    X.ApplyControlFont(c)
end
local function copyStyle(source,c)
    if source.xbnKind==CT_LABEL then
        copyFont(source,c)
        local r,g,b,a=read(source,"GetColor");if r then c:SetColor(r,g,b,a or 1)end
        local align=read(source,"GetHorizontalAlignment");if align~=nil then c:SetHorizontalAlignment(align) end
        local vertical=read(source,"GetVerticalAlignment");if vertical~=nil then c:SetVerticalAlignment(vertical) end
        if c.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS and (source.fontHeight or 0)<=45 then c:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)end
    elseif source.xbnKind==CT_TEXTURE then
        local path=source.lastFile or read(source,"GetTextureFileName") or source.xbnTexture
        if path and path~="" then c:SetTexture(path) end
        local r,g,b,a=read(source,"GetColor");if r then c:SetColor(r,g,b,a or 1)end
    elseif source.xbnKind==CT_BACKDROP then
        local r,g,b,a=read(source,"GetCenterColor")
        if r then c:SetCenterColor(r,g,b,a or 1)
        elseif source.xbnSurface then X.Surface(c,unpack(source.xbnSurface)) end
        local er,eg,eb,ea=read(source,"GetEdgeColor")
        if er then c:SetEdgeColor(er,eg,eb,ea or 1)else c:SetEdgeColor(0,0,0,0)end
        c:SetEdgeTexture("",1,1,1)
    end
end
local function createChild(source,parent)
    local c=WINDOW_MANAGER:CreateControl(nil,parent,source.xbnKind)
    local w,h=source:GetDimensions();c:SetDimensions(w,h)
    place(c,parent,source.xbnX,source.xbnY)
    c:SetMouseEnabled(false)
    local layer=read(source,"GetDrawLayer");local level=read(source,"GetDrawLevel")
    if layer~=nil and c.SetDrawLayer then c:SetDrawLayer(layer) end
    if level~=nil and c.SetDrawLevel then c:SetDrawLevel(level) end
    copyStyle(source,c)
    c:SetHidden(source:IsHidden()==true)
    if source.xbnKind==CT_LABEL then
        local v=read(source,"GetText") or source.lastText or source._resourceText or ""
        c:SetText(v~="" and v or "·")
    end
    return c
end
local function overlay(root,x,y,w,h,r,g,b,a)
    local c=WINDOW_MANAGER:CreateControl(nil,root,CT_BACKDROP);c:SetDimensions(w,h);place(c,root,x,y)
    c:SetCenterColor(r,g,b,a);c:SetEdgeColor(0,0,0,0);c:SetMouseEnabled(false)
    if c.SetDrawLayer then c:SetDrawLayer(DL_OVERLAY)end
    if c.SetDrawLevel then c:SetDrawLevel(180)end
    return c
end
local function createPreview()
    X.previewFrames={};X.previewCopy={}
    for _,def in ipairs(X.frameDefs)do
        local id=def[1];local f=X.frames[id]
        if not X.IsLayoutEditable or X.IsLayoutEditable(id) then
        local root=WINDOW_MANAGER:CreateTopLevelWindow("XBN_Editor_"..id)
        root:SetDimensions(f.w,f.h);root:SetMouseEnabled(false);root:SetHidden(true)
        if root.SetDrawTier and DT_MEDIUM then root:SetDrawTier(DT_MEDIUM)end
        local p={id=id,root=root,w=f.w,h=f.h,titleText=f.titleText}
        X.previewFrames[id]=p;X.previewCopy[f.root]=root
        -- Map preview has its own marked schematic, not a fictional live map.
        local excluded={}
        if id=="mini" then for _,c in ipairs(f.tiles)do excluded[c]=true end;for _,c in ipairs(f.mapMarkers)do excluded[c]=true end end
        for _,c in ipairs(X.previewNodes[id] or {}) do
            if not excluded[c] and X.previewCopy[c.xbnParent] then
                X.previewCopy[c]=createChild(c,X.previewCopy[c.xbnParent])
            end
        end
        p.skin=X.previewCopy[f.skin]
        if id=="mini" then
            p.ring=X.previewCopy[f.ring];p.plate=X.previewCopy[f.plate];p.clockPlate=X.previewCopy[f.clockPlate]
            local sample=WINDOW_MANAGER:CreateControl(nil,root,CT_TEXTURE)
            sample:SetDimensions(f.mapSize,f.mapSize);place(sample,root,27,42);sample:SetTexture(X.art.."preview_map.dds")
            if sample.SetDrawLayer then sample:SetDrawLayer(DL_CONTROLS) end
            if sample.SetDrawLevel then sample:SetDrawLevel(1)end
            sample:SetMouseEnabled(false);p.mapSample=sample
        end
        -- Outlines identify every frame, even a feature disabled in gameplay.
        p.outlines={overlay(root,0,0,f.w,3,1,.81,.38,1),overlay(root,0,f.h-3,f.w,3,1,.81,.38,1),
            overlay(root,0,0,3,f.h,1,.81,.38,1),overlay(root,f.w-3,0,3,f.h,1,.81,.38,1)}
        local marker=WINDOW_MANAGER:CreateControl(nil,root,CT_LABEL)
        marker:SetDimensions(f.w-20,28);place(marker,root,10,math.max(0,f.h-30));marker:SetFont("$(GAMEPAD_BOLD_FONT)|19|soft-shadow-thick")
        marker:SetColor(1,.9,.55,1);marker:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        if marker.SetDrawLayer then marker:SetDrawLayer(DL_OVERLAY)end
        if marker.SetDrawLevel then marker:SetDrawLevel(185)end
        marker:SetMouseEnabled(false);p.tag=marker
        -- If the real HUD window was active when entering, suppress it in the editor.
        f.root:SetHidden(true)
        end
    end
end
local function sample(source,value)
    local c=source and X.previewCopy[source]
    if c then txt(c,value) end
end
local function show(source,on)
    local c=source and X.previewCopy[source]
    if c then c:SetHidden(not on) end
end
local function icon(source,path)
    local c=source and X.previewCopy[source]
    if c then c:SetTexture(path or X.art.."gear.dds");c:SetHidden(false)end
end
local function applySamples()
    local F=X.frames
    for _,def in ipairs(X.frameDefs)do
        local f=F[def[1]];sample(f.title,f.titleText)
        if f.id=="damage" then show(f.title,false) end
        if f.id=="mini" then show(f.title,false) end
    end
    for _,b in ipairs(X.bars)do
        local ratio=.72;local fill=X.previewCopy[b.fill];local trail=X.previewCopy[b.trail]
        show(b.base,true);show(b.text,true);show(b.typeLabel,true)
        if fill then fill:SetHidden(false);fill:SetDimensions(math.max(1,(b.w-4)*ratio),b.h-4)end
        if trail then trail:SetHidden(true) end
        local value="18.000 / 25.000";local pct="72%"
        if X.db.resourceText=="Nur Zahlen" then sample(b.text,value);sample(b.pct,"")
        elseif X.db.resourceText=="Nur Prozent" then sample(b.text,pct);sample(b.pct,"")
        else sample(b.text,b.split and value or value.."  "..pct);sample(b.pct,pct) end
    end
    sample(F.player.title,"Spieler · CP 160");sample(F.target.title,"Gegner · CP 160")
    sample(F.player.status,"BEREIT");sample(F.target.detail,"Feindlich · CP 160")
    for _,id in ipairs({"player","target"})do local f=F[id];sample(f.portrait.level,"CP 160");show(f.portrait.image,true);show(f.portrait.ring,true)end
    for _,id in ipairs({"front","back","buffs","debuffs"})do
        local f=F[id]
        for i,c in ipairs(f.cells)do
            show(c.box,true);show(c.border,true);show(c.shade,false);show(c.progress,false)
            local path=read(c.image,"GetTextureFileName")
            icon(c.image,path and path~="" and path or X.art..({"gear.dds","material.dds","mythic.dds","station.dds","loot.dds","dungeon.dds"})[(i-1)%6+1])
            sample(c.timer,i==1 and "2.4" or i==3 and "8" or "")
            sample(c.stack,i==4 and "2" or "")
            if id=="front" or id=="back" then sample(c.key,({"X","Y","B","LB","RB","LB+RB"})[i]);show(c.keyPlate,true)else sample(c.key,"");show(c.keyPlate,false)end
        end
        if f.ultimateValue then sample(f.ultimateValue,"ULT 120 / 200")end
    end
    for i,r in ipairs(F.group.members)do sample(r.name,"Gruppenmitglied "..i);show(r.hp.base,true);show(r.hp.text,true)end
    show(F.quest.body,false);show(F.quest.detailName,false);show(F.quest.detailStep,false);show(F.quest.detailFooter,false)
    for _,r in ipairs(F.quest.detailRows)do show(r.name,false);show(r.value,false)end
    for i,r in ipairs(F.quest.rows)do
        sample(r.title,({"◆  Die verlorene Klinge","◆  Vorräte für die Wache","✓  Die alte Ruine"})[i])
        sample(r.step,({"Sammle die Artefakte","Finde Erzvorkommen","Sprich mit dem Auftraggeber"})[i])
        sample(r.progress,i==3 and "Abgabebereit" or "2/5 (40%)");show(r.accent,true)
    end
    sample(F.npc.title,"!  Questgeber");sample(F.npc.body,"Mit dem NPC sprechen");show(F.npc.questIcon,true)
    sample(F.mini.zone,"Karte · Vorschau");sample(F.mini.coords,"50.0 / 50.0 · 3 Pins");sample(F.mini.clock,"12:34")
    for _,c in ipairs(F.mini.directions)do show(c,true) end
    show(F.mini.pointer,true);show(F.mini.pointerHalo,true);show(F.mini.ring,true);show(F.mini.plate,true);show(F.mini.clockPlate,true)
    local pointer=X.previewCopy[F.mini.pointer];local halo=X.previewCopy[F.mini.pointerHalo]
    local size=X.Clamp(X.db.miniPointerSize,32,72);local cx=27+F.mini.mapSize/2;local cy=42+F.mini.mapSize/2
    pointer:SetDimensions(size,size);place(pointer,X.previewFrames.mini.root,cx-size/2,cy-size/2)
    halo:SetDimensions(size+12,size+12);place(halo,X.previewFrames.mini.root,cx-(size+12)/2,cy-(size+12)/2)
    if pointer.SetDrawLevel then pointer:SetDrawLevel(100);halo:SetDrawLevel(90)end
    for i,r in ipairs(F.damage.pool)do
        local c=X.previewCopy[r.label];c:SetHidden(i>3)
        if i<=3 then txt(c,({"6.420","2.850"," +1.940"})[i]);place(c,X.previewFrames.damage.root,(i-1)*155,65+((i%2)*30));c:SetColor(i==3 and .3 or 1,i==3 and 1 or .82,.28,1)end
    end
    local fields={
        rotation={body="Nächster Skill · 2.4 s"},weapon={enchantLabel="Feuerverzauberung",poison="Gift · 60 übrig",effectStatus="Verzauberung aktiv"},
        meter={dps="28.450",hps="4.200",total="Schaden · 145.600",incoming="Erlitten · 12.350"},
        alert={line="Leben niedrig · 24%"},
        quickslot={value="42",timer="12 s"},route={name="Materialfund",info="Entfernung · 0,03 Karte"},
        lexicon={summary="6 bekannte Fundorte",footer="Seite 1 / 2"},inventory={meta="16 Gegenstände · 60/100",filter="Alle · Qualität · Name",quality="Episch",total="Menge · 3",itemName="Runenklinge",description="Gegenstand · Stufe 50",source="Setfundorte und Materialbedarf",hint="Auswahl und Details",footer="Seite 1 / 3"},
        menu={meta="Build · PvP   |   Rucksack 60/100",footer="Spielmenü · Auswahl"},
        dungeon={meta="Dungeons · Set-Sammlung",setName="Schattenwache",sources="Gebiet · Beispiel",collection="3/5 · Sammlung",detailTitle="Setboni",footer="Seite 1 / 2"},
        gear={meta="Ausrüstung · geplant / getragen",slot="Hauptwaffe",currentName="Runenklinge",currentInfo="Getragen · Episch",planName="Geplantes Set",planInfo="Ziel · Legendär",delta="Vergleich · Werte und Eigenschaften",footer="14 Ausrüstungsplätze"},
        wishlist={meta="Wunschliste · 5 Ziele",notice="Beobachtete Beute"},
        session={meta="Sitzung · 01:24:30",farm="Farm-Tour · 5 Ziele"},
        replay={meta="Letzter Kampf · 12.500 DPS",footer="Kampfverlauf · Beispiel"},
        dialog={kicker="Questgeber",body="In der alten Festung werden noch Artefakte vermisst. Hilfst du bei der Suche?",footer="Quest annehmen · ESO-Eingabe"},
        sceneinfo={build="Build: PvP",bag="Tasche 60/100",money="12.345 Gold"},notice={body="Quest angenommen · Die verlorene Klinge"}
    }
    for id,values in pairs(fields)do for k,v in pairs(values)do sample(F[id][k],v)end end
    icon(F.rotation.icon,X.art.."gear.dds");icon(F.quickslot.icon,X.art.."loot.dds");icon(F.route.icon,X.art.."route_arrow.dds")
    for _,id in ipairs({"inventory","loot","lexicon","wishlist","cooldowns","boss","replay"})do
        for i,r in ipairs(F[id].rows or {})do
            sample(r.name,({"Runenklinge","Erz","Schattensiegel","Heiltrank","Leder","Kristall"})[(i-1)%6+1])
            sample(r.title,"Gegenstand "..i);sample(r.info,"Ziel · 2/5");sample(r.qty,"×"..(i+2));sample(r.count,tostring(i+3))
            sample(r.timer,i.." s");sample(r.value,X.Number(i*1240));sample(r.marker,"Episch")
            if r.icon then icon(r.icon,X.art.."gear.dds")end
            show(r.bg,true)
            if id=="replay" then show(r.out,false);show(r.incoming,false);show(r.heal,false)end
        end
    end
    for i,r in ipairs(F.dungeon.groups)do sample(r.name,"Dungeon "..i);show(r.bg,true)end
    for i,r in ipairs(F.dungeon.sets)do sample(r.name,"Ausrüstungsset "..i);show(r.bg,true)end
    for i,r in ipairs(F.dungeon.rows)do sample(r.heading,i.." Teile");sample(r.body,"Bonus · Vorschau")end
    for _,r in ipairs(F.dungeon.bonusRows)do show(r.heading,false);show(r.body,false)end
    for i,r in ipairs(F.gear.cards)do icon(r.current,X.art.."gear.dds");icon(r.planned,X.art.."mythic.dds");sample(r.state,"2/5");show(r.bg,true)end
    for i,c in ipairs(F.session.lines)do sample(c,i*1240)end
    icon(F.inventory.largeIcon,X.art.."gear.dds")
end
function X.RefreshPreviewStyle()
    if not X.layoutPreview or not X.previewFrames then return end
    for source,c in pairs(X.previewCopy)do
        if source.xbnKind then copyStyle(source,c)end
    end
    -- CopyStyle may update actual source textures; sample icons are restored here.
    applySamples()
    X.RefreshPreviewLayout()
end
function X.RefreshPreviewLayout(only,fontChanged)
    if not X.layoutPreview or not X.previewFrames then return end
    local sw,sh=GuiRoot:GetDimensions();local layout=X.Layout()
    local selected=X.editor and X.editor.layout or "player"
    for id,f in pairs(X.previewFrames)do
        local p=layout[id]
        if not only or only==id then
        X.PositionFrame(f,p,sw,sh)
        local emphasized=id==selected
        -- All frames remain visible. Dimming others helps identify overlaps.
        local alpha=X.Clamp(p.opacity,15,100)/100
        f.root:SetAlpha(emphasized and alpha or (X.db.previewDim and math.max(.22,alpha*.50) or alpha))
        if f.root.SetDrawLevel then f.root:SetDrawLevel(emphasized and 1000 or 0)end
        if f.root.SetDrawTier and DT_MEDIUM then f.root:SetDrawTier(emphasized and (DT_HIGH or DT_MEDIUM) or DT_MEDIUM)end
        for _,c in ipairs(f.outlines)do c:SetCenterColor(emphasized and 1 or .72,emphasized and .85 or .62,emphasized and .32 or .46,emphasized and 1 or .72);c:SetHidden(false)end
        f.tag:SetText((emphasized and "▶ " or "")..f.titleText.." · "..math.floor(p.scale*100+.5).."%"..(X.replacementKeys[id] and not X.ReplacementReady(id) and " · ESO" or p.show and "" or " · AUS"))
        f.tag:SetHidden(not emphasized)
        f.root:SetHidden(false)
        end
    end
    if not only or fontChanged then for source,c in pairs(X.previewCopy)do if source.xbnKind==CT_LABEL and (not only or source.xbnFrameId==only) then copyFont(source,c)end end end
end
function X.BeginLayoutPreview(source)
    if not X.hudReady or not X.db then return false end
    if X.layoutPreview then return true end
    if X.RestoreQuestWindow then X.RestoreQuestWindow() end
    X.layoutPreview=true;X.previewSource=source or "settings";X.previewScene=sceneName()
    X.db.preview=false
    if X.RestoreNativeHUD then X.RestoreNativeHUD("ESO: Layout-Vorschau")end
    local ok,err=pcall(function()
        if not X.previewFrames then createPreview()end
        for _,f in pairs(X.frames)do f.root:SetHidden(true)end
        X.RefreshPreviewStyle()
    end)
    if not ok then
        X.Report("Layout-Vorschau",err)
        X.EndLayoutPreview(true);return false
    end
    return true
end
function X.EndLayoutPreview(suppress)
    X.layoutPreview=false;X.previewSource=nil;X.previewScene=nil;X.db.preview=false
    if suppress then X.previewSuppressed=true end
    for _,f in pairs(X.previewFrames or {})do pcall(f.root.SetHidden,f.root,true)end
    if X.SyncNativeHUD then X.SyncNativeHUD()end
    if X.RefreshHUDNow then X.RefreshHUDNow()end
end
function X.PreviewPanelAccess()
    -- The settings library invokes getters when it displays the layout panel.
    -- Do not open an overlay during library registration or in normal gameplay.
    if X.settingsReady and X.hudReady and not X.HudShowing() and not X.previewSuppressed and not X.recoveryPause then
        X.BeginLayoutPreview("settings")
    end
end
function X.PreviewSelect(id)
    if not X.Layout()[id] or X.IsLayoutEditable and not X.IsLayoutEditable(id) then return end
    if X.editor then X.editor.layout=id end
    X.previewSuppressed=false
    X.BeginLayoutPreview(X.HudShowing() and "manual" or "settings")
    X.RefreshPreviewLayout()
end
function X.PreviewTick()
    if X.HudShowing() then X.previewSuppressed=false end
    if not X.layoutPreview then return false end
    local scene=sceneName()
    if X.previewSource=="settings" and (X.HudShowing() or (scene and X.previewScene and scene~=X.previewScene)) then X.EndLayoutPreview(false);return false end
    if X.previewSource=="manual" and not X.HudShowing() then X.EndLayoutPreview(false);return false end
    for _,f in pairs(X.frames)do f.root:SetHidden(true)end
    return true
end
