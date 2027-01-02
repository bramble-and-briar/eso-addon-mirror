local A = { name = "CZMapStyles", version = "1.3.19" }
CZMapStyles = A
local TAMRIEL_ID = 27
local defaults = { enabled=true, style="satellite", aurbisStyle="celestial", aurbisBackground="original", tamrielTexture="dense", fx=true, dragon=true, dragonMotion="legacy", ocean=true, clouds=true, volcano=true, lighting=true, daynightEnabled=false, timeSync=false, timePhase="noon", smoothSolar=true, cityLights=true, stars=true, meteors=true, tamrielClouds=true, aurbisClouds=true, cloudOpacity=38, language="auto" }
local styleList, styleById = {}, {}
-- Extend this registry with additional packaged, aligned 4x4 art themes.
-- A classic style has no texture prefix; only approved local paths are used.
local function registerStyle(entry)
    assert(not styleById[entry.id], "duplicate map style")
    styleList[#styleList+1]=entry
    styleById[entry.id]=entry
end
registerStyle({id="classic",en="Classic",zh="经典地图",effects=false})
registerStyle({id="satellite",en="Satellite",zh="卫星地图",prefix="CZMapStyles/art/tamriel_",effects=true})
A.styles=styleList
local aurbisStyles={
    {id="classic",en="Classic",zh="经典地图"},
    {id="celestial",en="Satellite",zh="卫星地图",texture="CZMapStyles/art/aurbis_foreground.dds"},
}
local aurbisById={}
for _,style in ipairs(aurbisStyles) do aurbisById[style.id]=style end
A.aurbisStyles=aurbisStyles
-- One shared artistic terrain choice for the satellite styles on both layers.
-- The native classic maps remain entirely independent.
local terrainVariants={
    original={id="original",prefix="CZMapStyles/art/tamriel_",globe="aurbis_foreground.dds"},
    dense={id="dense",prefix="CZMapStyles/art/tamriel_hd_dense_",globe="aurbis_foreground_hd_dense.dds"},
    regional={id="regional",prefix="CZMapStyles/art/tamriel_hd_regional_",globe="aurbis_foreground_hd_regional.dds"},
}
function A.terrainVariant()
    return terrainVariants[A.saved.tamrielTexture] or terrainVariants.dense
end
local function applyTamrielTexture()
    if not A.skinTiles then return end
    local terrain=A.terrainVariant()
    if A.skinTerrain==terrain.id then return end
    for i=0,15 do
        A.skinTiles[i]:SetTexture(terrain.prefix..i..".dds")
    end
    A.skinTerrain=terrain.id
end

local languageValues={auto=true,en=true,zh=true}
local function resolveLanguage(selected)
    if selected=="en" or selected=="zh" then return selected end
    return GetCVar("language.2"):lower():match("^zh") and "zh" or "en"
end
local function chinese() return A.activeLanguage=="zh" end
local function tr(en,zh) return chinese() and zh or en end
A.tr=tr
local function message(en,zh) d("|c5DCEB5"..tr("CZ Ultra-Realistic Map Overhaul","CZ 超级写实地图美化").."|r: "..tr(en,zh)) end
local function currentStyle() return styleById[A.saved.style] or styleById.satellite end
local function mapKind()
    if not SCENE_MANAGER:IsShowing("worldMap") then return nil end
    if GetMapType()==MAPTYPE_COSMIC then return "aurbis" end
    if GetCurrentMapId()==TAMRIEL_ID then return "tamriel" end
end
A.mapKind=mapKind
local function suffix(path)
    if type(path)~="string" then return nil end
    local idx=path:lower():gsub("\\","/"):match("tamriel/tamriel_(%d+)%.dds$")
    idx=tonumber(idx)
    if idx and idx>=0 and idx<=15 then return idx end
end
local function collectNative()
    local cols,rows=GetMapNumTiles()
    if cols~=4 or rows~=4 then return nil,"unexpected native tile grid" end
    local indices,tiles={},{}
    for i=1,16 do
        local idx=suffix(GetMapTileTexture(i))
        if not idx or indices[idx] then return nil,"unexpected native tile path" end
        indices[idx]=true
    end
    -- Anchor to the real per-tile controls (not an assumed screen position).
    for i=1,16 do
        local c=_G["ZO_WorldMapContainer"..i]
        if not c then return nil,"waiting for map controls" end
        local idx=suffix(c:GetTextureFileName())
        if not idx or tiles[idx] then return nil,"waiting for native Tamriel textures" end
        tiles[idx]=c
    end
    return tiles
end
local function hideTamriel()
    A.skinActive=false
    A.hover.stop()
    if A.skinRoot then A.skinRoot:SetHidden(true) end
end
local function buildSkin(tiles,style)
    local parent=ZO_WorldMapContainer
    local tile=tiles[0]
    local tier,layer,level=tile:GetDrawTier(),tile:GetDrawLayer(),tile:GetDrawLevel()+1
    if not A.skinRoot then
        A.skinRoot=WINDOW_MANAGER:CreateControl("CZMapStylesSkinRoot",parent,CT_CONTROL)
        A.skinRoot:SetAnchorFill(parent)
        A.skinRoot:SetDrawTier(tier);A.skinRoot:SetDrawLayer(layer);A.skinRoot:SetDrawLevel(level)
        A.skinRoot:SetMouseEnabled(false);A.skinRoot:SetHidden(true)
        A.skinTiles={}
        for i=0,15 do
            local c=WINDOW_MANAGER:CreateControl("CZMapStylesSkinTile"..i,A.skinRoot,CT_TEXTURE)
            c:SetMouseEnabled(false);c:SetPixelRoundingEnabled(false)
            A.skinTiles[i]=c
        end
    end
    for i=0,15 do
        local c=A.skinTiles[i]
        c:ClearAnchors();c:SetAnchorFill(tiles[i])
        c:SetDrawTier(tier);c:SetDrawLayer(layer);c:SetDrawLevel(level)
        c:SetHidden(false)
    end
    applyTamrielTexture()
    A.skinStyle=style.id
    A.skinRoot:SetHidden(false)
    A.skinActive=true
    A.reason="16 overlay tiles active"
end
local function hideAurbis()
    A.aurbisActive=false
    A.aurbis.hide()
end
local function hideSkin()
    hideTamriel();hideAurbis();A.daynight.hide()
end
local function buildAurbis(style)
    -- Native cosmic type and region interactions remain unmodified.
    local parent=ZO_WorldMapContainer
    local tile=ZO_WorldMapContainer1
    if not parent or not tile then A.reason="waiting for Aurbis controls";return false end
    A.aurbisActive=true
    A.aurbis.show(parent,tile,style)
    A.reason="satellite globe active"
    return true
end
function A.hasMapTextures() return A.skinActive and currentStyle().effects end

local function getStyle(kind)
    return kind=="aurbis" and A.saved.aurbisStyle or A.saved.style
end
local function getList(kind)
    return kind=="aurbis" and aurbisStyles or styleList
end
local function selectStyle(id,fromCombo,kind)
    kind=kind or mapKind() or "tamriel"
    if kind=="aurbis" then
        if not aurbisById[id] then return false end
        A.saved.aurbisStyle=id
    else
        if not styleById[id] then return false end
        A.saved.style=id;A.saved.enabled=id~="classic"
    end
    A.refresh()
    if A.combo and A.comboKind==kind and not fromCombo then
        for i,style in ipairs(getList(kind)) do
            if style.id==id then A.combo:SelectItemByIndex(i,true);break end
        end
    end
    return true
end
A.selectStyle=selectStyle

-- The second selector is contextual. Native classic maps have no satellite
-- controls, Tamriel only exposes terrain, Aurbis only exposes space background.
local terrainOrder={"original","dense","regional"}
local backgroundOrder={"original","bright"}
local function updateVariantSelector(kind)
    if not A.variantCombo then return end
    local available=kind~=nil and getStyle(kind)~="classic"
    -- The keyboard combo's popup is drawn by ESO in a separate shared window.
    -- Never raise/change that shared window (it belongs to other addons too).
    -- Temporarily conceal our lower controls while the primary popup is open
    -- so they cannot obscure its entries or capture clicks through the list.
    local visible=available and not A.combo:IsDropdownVisible()
    if A.variantAvailable~=available then
        A.panel:SetDimensions(224,available and 126 or 62)
        A.variantAvailable=available
    end
    if A.variantVisible~=visible then
        A.variantVisible=visible
        if not visible and A.variantCombo:IsDropdownVisible() then A.variantCombo:HideDropdown() end
        A.variantTitle:SetHidden(not visible)
        A.variantControl:SetHidden(not visible)
    end
    if not (CZMapStyles2 and CZMapStyles2.legacy==A) then A.daynight.updateControls(A,kind,available) else A.daynight.hideControls(A) end
    if not visible then return end
    local order=kind=="aurbis" and backgroundOrder or terrainOrder
    local selected=kind=="aurbis" and A.saved.aurbisBackground or A.terrainVariant().id
    if A.variantKind~=kind then
        local combo=A.variantCombo
        combo:HideDropdown();combo:ClearItems()
        A.variantKind=kind;A.variantValue=nil
        A.variantTitle:SetText(kind=="aurbis" and tr("Space Background","宇宙背景") or tr("Continent","大陆"))
        local labels=kind=="aurbis" and {tr("Original","原版背景"),tr("Softly brightened","柔和提亮背景")} or
            {tr("Original","原版卫星贴图"),tr("4K HD - Dense","4K 高清 · 茂密森林"),tr("4K HD - Regional","4K 高清 · 分区植被")}
        for i,id in ipairs(order) do
            local value=id
            combo:AddItem(combo:CreateItemEntry(labels[i],function()
                if mapKind()~=kind or getStyle(kind)=="classic" then return end
                if kind=="aurbis" then A.setAurbisBackground(value) else A.setTamrielTexture(value) end
            end))
        end
    end
    if A.variantValue~=selected then
        for i,id in ipairs(order) do
            if id==selected then
                A.variantCombo:SelectItemByIndex(i,true)
                A.variantValue=id
                return
            end
        end
    end
end
local function createSelector()
    if A.panel then return end
    local panel=WINDOW_MANAGER:CreateTopLevelWindow("CZMapStylesSelector")
    A.panel=panel
    panel:SetDimensions(224,62)
    panel:SetDrawTier(DT_HIGH);panel:SetDrawLayer(DL_OVERLAY);panel:SetDrawLevel(30)
    panel:SetClampedToScreen(true)
    panel:SetMouseEnabled(false);panel:SetHidden(true)
    local title=WINDOW_MANAGER:CreateControl("CZMapStylesSelectorTitle",panel,CT_LABEL)
    title:SetAnchor(TOPLEFT,panel,TOPLEFT,0,0)
    title:SetDrawTier(DT_HIGH)
    title:SetFont("ZoFontGame");title:SetColor(.88,.84,.69,1)
    A.selectorTitle=title
    title:SetText(tr("Map Style","地图样式"))
    local container=WINDOW_MANAGER:CreateControlFromVirtual("CZMapStylesSelectorCombo",panel,"ZO_ComboBox")
    container:SetAnchor(TOPLEFT,panel,TOPLEFT,0,25)
    container:SetDimensions(224,30)
    container:SetDrawTier(DT_HIGH)
    local combo=ZO_ComboBox_ObjectFromContainer(container)
    A.combo=combo;A.comboControl=container
    combo:SetSortsItems(false)

    local variantTitle=WINDOW_MANAGER:CreateControl("CZMapStylesVariantTitle",panel,CT_LABEL)
    variantTitle:SetAnchor(TOPLEFT,panel,TOPLEFT,0,65)
    variantTitle:SetDrawTier(DT_HIGH)
    variantTitle:SetFont("ZoFontGame");variantTitle:SetColor(.88,.84,.69,1)
    variantTitle:SetHidden(true)
    local variantControl=WINDOW_MANAGER:CreateControlFromVirtual("CZMapStylesVariantCombo",panel,"ZO_ComboBox")
    variantControl:SetAnchor(TOPLEFT,panel,TOPLEFT,0,90)
    variantControl:SetDimensions(224,30)
    variantControl:SetDrawTier(DT_HIGH);variantControl:SetHidden(true)
    local variantCombo=ZO_ComboBox_ObjectFromContainer(variantControl)
    A.variantTitle=variantTitle;A.variantControl=variantControl;A.variantCombo=variantCombo
    variantCombo:SetSortsItems(false)
    A.variantVisible=false;A.variantAvailable=false
    -- Keyboard dropdowns actually open on the global mouse-up, not the
    -- request to open. Observe the native lifecycle on this instance only:
    -- synchronously remove overlap on open, restore on dismissal/selection.
    -- The existing map refresh also reconciles visibility if another
    -- control claims the shared popup or the scene changes.
    ZO_PostHook(combo,"ShowDropdownOnMouseUp",function()
        updateVariantSelector(mapKind())
    end)
    ZO_PostHook(combo,"HideDropdownInternal",function()
        updateVariantSelector(mapKind())
    end)
    ZO_PostHook(variantCombo,"ShowDropdownOnMouseUp",function() updateVariantSelector(mapKind()) end)
    ZO_PostHook(variantCombo,"HideDropdownInternal",function() updateVariantSelector(mapKind()) end)
end

local function updateSelector(kind)
    if not kind then
        if A.panel then
            A.combo:HideDropdown();updateVariantSelector(nil)
            A.panel:SetHidden(true)
        end
        return
    end
    createSelector()
    if A.comboKind~=kind then
        local combo=A.combo
        combo:HideDropdown();combo:ClearItems()
        A.variantCombo:HideDropdown()
        A.comboKind=kind
        A.selectorTitle:SetText(kind=="aurbis" and tr("Aurbis Map Style","奥比斯地图样式") or tr("Tamriel Map Style","泰姆瑞尔地图样式"))
        local selected=2
        for i,style in ipairs(getList(kind)) do
            local id=style.id
            combo:AddItem(combo:CreateItemEntry(tr(style.en,style.zh),function() selectStyle(id,true,kind) end))
            if id==getStyle(kind) then selected=i end
        end
        combo:SelectItemByIndex(selected,true)
    end
    updateVariantSelector(kind)
    -- Anchor directly beneath the native zoom slider rather than the
    -- zoom fragment's (potentially stale) bounding rectangle or gap test.
    -- A top-level window prevents the full-screen map scene occluding it.
    local slider=ZO_WorldMapZoomSlider
    if slider and not slider:IsControlHidden() and slider:GetLeft()<GuiRoot:GetWidth()*.35 then
        if A.panelAnchor~=slider then
            A.panel:ClearAnchors()
            A.panel:SetAnchor(TOPLEFT,slider,BOTTOMLEFT,-20,18)
            A.panelAnchor=slider
        end
    elseif A.panelAnchor~=GuiRoot then
        A.panel:ClearAnchors()
        A.panel:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,24,126)
        A.panelAnchor=GuiRoot
    end
    A.panel:SetHidden(false)
end

function A.refresh()
    local kind=mapKind()
    if not kind then
        hideSkin();A.reason="not on Tamriel or Aurbis"
        updateSelector(nil)
        A.effects.stop();return
    elseif kind=="aurbis" then
        hideTamriel();A.effects.stop()
        local style=aurbisById[A.saved.aurbisStyle] or aurbisById.celestial
        if not style.texture then hideAurbis();A.reason="classic Aurbis"
        elseif not A.aurbisActive then buildAurbis(style)
        else A.aurbis.refresh() end
    else
        hideAurbis()
        local style=currentStyle()
        if not style.prefix then
            hideTamriel();A.reason="classic native map"
        elseif not A.skinActive or A.skinStyle~=style.id then
            local tiles,reason=collectNative()
            if tiles then buildSkin(tiles,style)
            else hideTamriel();A.reason=reason end
        end
        if A.skinActive then applyTamrielTexture() end
        A.effects.refresh()
        A.hover.refresh()
    end
    A.daynight.refresh(kind)
    updateSelector(kind)
end

local function onScene(_,newState)
    if newState==SCENE_SHOWING or newState==SCENE_SHOWN then
        A.refresh()
        EVENT_MANAGER:UnregisterForUpdate(A.name.."_Visible")
        EVENT_MANAGER:RegisterForUpdate(A.name.."_Visible",200,A.refresh)
    elseif newState==SCENE_HIDING or newState==SCENE_HIDDEN then
        EVENT_MANAGER:UnregisterForUpdate(A.name.."_Visible")
        hideSkin();A.effects.stop()
        updateSelector(nil)
    end
end
local effectKeys={fx=true,dragon=true,ocean=true,clouds=true,volcano=true,lighting=true,citylights="cityLights",stars=true,meteors=true,tamrielclouds="tamrielClouds",aurbisclouds="aurbisClouds"}
function A.setTamrielTexture(value)
    if not terrainVariants[value] then return false end
    A.saved.tamrielTexture=value
    -- Switch the texture files only. Do not rebuild anchors or restart any
    -- animation, hover logic, starfield, or atlas controls.
    applyTamrielTexture()
    A.aurbis.applyForeground()
    updateVariantSelector(mapKind())
    return true
end
function A.setAurbisBackground(value)
    if value~="original" and value~="bright" then return end
    A.saved.aurbisBackground=value
    A.aurbis.applyBackground()
    updateVariantSelector(mapKind())
end
function A.setEffect(key,value)
    A.saved[key]=value
    A.refresh()
end
function A.command(arg)
    arg=(arg or ""):lower():match("^%s*(.-)%s*$")
    if arg=="on" or arg=="satellite" then
        if mapKind()=="aurbis" then selectStyle("celestial",false,"aurbis") else selectStyle("satellite",false,"tamriel") end
    elseif arg=="celestial" then selectStyle("celestial",false,"aurbis")
    elseif arg=="aurbis classic" then selectStyle("classic",false,"aurbis")
    elseif arg=="aurbis celestial" or arg=="aurbis satellite" then selectStyle("celestial",false,"aurbis")
    elseif arg=="tamriel classic" then selectStyle("classic",false,"tamriel")
    elseif arg=="off" or arg=="classic" then selectStyle("classic")
    elseif arg:match("^style %a+$") then
        if not selectStyle(arg:sub(7)) then message("Unknown style.","未知地图样式。") end
    elseif arg=="settings" then
        A.openSettings()
    elseif arg:match("^%a+ %a+$") then
        local key,setting=arg:match("^(%a+) (%a+)$")
        if effectKeys[key] and (setting=="on" or setting=="off") then
            local k=effectKeys[key]==true and key or effectKeys[key]
            A.setEffect(k,setting=="on")
            message(key..": "..setting,key..": "..setting)
        else message("Use /czmap for available commands.","输入 /czmap 查看可用指令。") end
    elseif arg=="status" then
        local s="v"..A.version.." | "..A.saved.style.." / "..A.saved.aurbisStyle.." | terrain="..A.terrainVariant().id.." | "..(A.reason or "idle").." | FX="..tostring(A.effects.running).." | selector="..tostring(A.panel~=nil and not A.panel:IsHidden()).." | scale="..tostring(A.effects.scale or "-")
        local e,c=A.effects,A.aurbis
        s=s..string.format(" | ticks T/A=%d/%d | cloud T=%.4f,%.4f | stars V=%.4f | ash=%.3f | dragon=%.3f pose=%d",e.ticks or 0,c.ticks or 0,e.cloudU or 0,e.cloudV or 0,c.scrollV or 0,e.ashWisps and e.ashWisps[1].czPhase or 0,e.dragonPhase or 0,e.dragonPose or 0)
        s=s..string.format(" | fx=%s clouds=%s T=%s A=%s stars=%s meteors=%s opacity=%d",tostring(A.saved.fx),tostring(A.saved.clouds),tostring(A.saved.tamrielClouds),tostring(A.saved.aurbisClouds),tostring(A.saved.stars),tostring(A.saved.meteors),A.saved.cloudOpacity)
        s=s..string.format(" | daynight=%s daylight=%s sync=%s cityLights=%s hour=%.2f",tostring(A.saved.daynightEnabled),tostring(A.saved.timePhase),tostring(A.saved.timeSync),tostring(A.saved.cityLights),A.daynight.hour or -1)
        local h=A.hover
        s=s..string.format(" | region=%s source=%s target=%s id=%s",tostring(h.region or "-"),tostring(h.matchSource or "-"),tostring(h.targetName or "-"),tostring(h.targetID or "-"))
        message(s,s)
    else
        message("/czmap classic or satellite, /czmap aurbis classic or satellite, /czmap status, /czmap settings. Live effects: /czmap fx|clouds|ocean|volcano|dragon|lighting|citylights|stars|meteors on/off.",
                "/czmap classic 经典，/czmap satellite 卫星，/czmap aurbis classic 或 satellite 切换奥比斯，/czmap status 状态；/czmap settings 设置。实时特效：/czmap fx|clouds|ocean|volcano|dragon|lighting|citylights|stars|meteors on/off。")
    end
end
local function loaded(_,name)
    if name~=A.name then return end
    EVENT_MANAGER:UnregisterForEvent(A.name,EVENT_ADD_ON_LOADED)
    A.saved=ZO_SavedVars:NewAccountWide("CZMapStyles_Saved",1,nil,defaults,GetWorldName())
    A.daynight.validate()
    A.saved.rain=nil -- retire old precipitation preference
    A.saved.ships=nil -- remove maritime decoration preference
    if not A.saved.enabled then A.saved.style="classic" end
    if not styleById[A.saved.style] then A.saved.style="satellite" end
    if not aurbisById[A.saved.aurbisStyle] then A.saved.aurbisStyle="celestial" end
    if A.saved.aurbisBackground~="bright" then A.saved.aurbisBackground="original" end
    if not terrainVariants[A.saved.tamrielTexture] then A.saved.tamrielTexture="dense" end
    A.saved.cloudOpacity=math.max(10,math.min(80,tonumber(A.saved.cloudOpacity) or 38))
    if not languageValues[A.saved.language] then A.saved.language="auto" end
    -- Apply language once per UI load; LAM handles the reload prompt.
    A.activeLanguage=resolveLanguage(A.saved.language)
    A.initSettings()
    SLASH_COMMANDS["/czmap"]=A.command
    CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged",function()
        -- Hide immediately before native pooled texture controls are reused.
        hideSkin();A.refresh()
    end)
    WORLD_MAP_SCENE:RegisterCallback("StateChange",onScene)
    A.refresh()
end
EVENT_MANAGER:RegisterForEvent(A.name,EVENT_ADD_ON_LOADED,loaded)
