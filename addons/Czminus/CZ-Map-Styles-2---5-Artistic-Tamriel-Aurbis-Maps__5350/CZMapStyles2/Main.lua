-- One independent addon namespace. The legacy addon is optional.
local A={name="CZMapStyles2",version="1.2.5",aurbis={}}
CZMapStyles2=A
local TAMRIEL_ID=27
local ART=A.name.."/art/"
local defaults={mode="palette",language="auto",fx=true,clouds=true,inkClouds=true,cloudOpacity=38,hover=true,pixelFx=true,pixelOcean=true,pixelLandFx=true}
local function tr(en,zh) return A.activeLanguage=="zh" and zh or en end
A.tr=tr
local function message(en,zh) d("|cB9A27ACZ Map Styles 2|r: "..tr(en,zh)) end
local function mapKind()
    if not SCENE_MANAGER:IsShowing("worldMap") then return nil end
    if GetMapType()==MAPTYPE_COSMIC then return "aurbis" end
    if GetCurrentMapId()==TAMRIEL_ID then return "tamriel" end
end
A.mapKind=mapKind

-- One selection controls both layers of each custom theme. The old addon's per-layer
-- style/terrain/background settings are never overwritten just to show ink.
local geometryKeys={"tamriel","aurbis","labelPoints","tamrielRows","aurbisRows"}
local function customStyle()
    local mode=A.saved.mode
    if mode=="ink" or mode=="nautical" or mode=="pixel" or mode=="palette" or mode=="glass" then return mode end
    if mode=="auto" then return "palette" end
end
A.customStyle=customStyle
function A.isCustomStyle(kind)
    return customStyle()~=nil
end
function A.getStyle(kind)
    local theme=customStyle()
    if theme then return theme end
    if A.legacy then
        return kind=="aurbis" and A.legacy.saved.aurbisStyle or A.legacy.saved.style
    end
    return "classic"
end
function A.styleOptions(kind)
    local list={{id="classic",en="Classic",zh="经典地图"}}
    if A.legacy then
        list[#list+1]={id=kind=="aurbis" and "celestial" or "satellite",en="Satellite",zh="卫星地图"}
    end
    list[#list+1]={id="ink",en="Ink Wash",zh="水墨地图"}
    list[#list+1]={id="nautical",en="Nautical Chart",zh="航海地图"}
    list[#list+1]={id="pixel",en="Pixel Map",zh="像素地图"}
    list[#list+1]={id="palette",en="Palette Knife",zh="刮刀油画"}
    list[#list+1]={id="glass",en="Stained Glass",zh="教堂彩玻璃"}
    return list
end
local function geometryFor(theme)
    if not A.inkGeometry then
        A.inkGeometry={}
        for _,k in ipairs(geometryKeys) do A.inkGeometry[k]=A.hoverGeometry[k] end
    end
    local g=theme=="ink" and A.inkGeometry or A[theme.."Geometry"]
    if not g then return false end
    for _,k in ipairs(geometryKeys) do A.hoverGeometry[k]=g[k] end
    return true
end
function A.currentHoverTiles()
    local theme=A.renderedTheme or customStyle()
    if not theme then return nil end
    return theme=="ink" and A.hoverTiles or A[theme.."Tiles"]
end
function A.hoverArtPath(kind,key,index)
    local theme=A.renderedTheme or customStyle()
    local folder=theme=="ink" and "hover_tiles/" or (theme.."/hover/")
    return ART..folder..kind.."_"..key.."_"..index..".dds"
end
local function themeTexture(theme,kind,index)
    if theme=="ink" then return ART..(kind=="tamriel" and ("tamriel_ink_"..index..".dds") or "aurbis_ink.dds") end
    return ART..theme.."/"..(kind=="tamriel" and ("tamriel_"..index..".dds") or "aurbis.dds")
end
local function suffix(path)
    if type(path)~="string" then return nil end
    local idx=tonumber(path:lower():gsub("\\","/"):match("tamriel/tamriel_(%d+)%.dds$"))
    if idx and idx>=0 and idx<=15 then return idx end
end
local function collectNative()
    local cols,rows=GetMapNumTiles()
    if cols~=4 or rows~=4 then return nil end
    local indices,tiles={},{}
    for i=1,16 do
        local idx=suffix(GetMapTileTexture(i))
        if not idx or indices[idx] then return nil end
        indices[idx]=true
        local c=_G["ZO_WorldMapContainer"..i]
        if not c then return nil end
        idx=suffix(c:GetTextureFileName())
        if not idx or tiles[idx] then return nil end
        tiles[idx]=c
    end
    return tiles
end
local function hideTamriel()
    A.skinActive=false
    if A.skinRoot then A.skinRoot:SetHidden(true) end
end
local function hideAurbis()
    A.aurbisActive=false
    if A.aurbis.inkRoot then A.aurbis.inkRoot:SetHidden(true) end
end
local function hideInk()
    A.hover.stop()
    if A.navigation and (A.skinActive or A.aurbisActive) then A.navigation.reset() end
    A.inkEffects.stop()
    if A.pixelEffects then A.pixelEffects.stop() end
    hideTamriel();hideAurbis()
end
local function tierFor(native,ctrl)
    ctrl:SetDrawTier(native:GetDrawTier());ctrl:SetDrawLayer(native:GetDrawLayer())
    ctrl:SetDrawLevel(native:GetDrawLevel()+1)
end
local function showTamriel(tiles,theme)
    local parent,native=ZO_WorldMapContainer,tiles[0]
    if not parent or not native then return false end
    if not A.skinRoot then
        A.skinRoot=WINDOW_MANAGER:CreateControl(A.name.."SkinRoot",parent,CT_CONTROL)
        A.skinRoot:SetAnchorFill(parent);A.skinRoot:SetMouseEnabled(false)
        A.skinRoot:SetHidden(true);A.skinTiles={}
        for i=0,15 do
            local c=WINDOW_MANAGER:CreateControl(A.name.."SkinTile"..i,A.skinRoot,CT_TEXTURE)
            c:SetMouseEnabled(false);c:SetPixelRoundingEnabled(false)
            A.skinTiles[i]=c
        end
    end
    tierFor(native,A.skinRoot)
    for i=0,15 do
        local c=A.skinTiles[i]
        c:ClearAnchors();c:SetAnchorFill(tiles[i]);tierFor(native,c);c:SetHidden(false)
        if A.skinTextureTheme~=theme then c:SetTexture(themeTexture(theme,"tamriel",i)) end
    end
    A.skinTextureTheme=theme
    A.skinRoot:SetHidden(false);A.skinActive=true
    return true
end
local function showAurbis(theme)
    local parent,native=ZO_WorldMapContainer,ZO_WorldMapContainer1
    if not parent or not native then return false end
    local C=A.aurbis
    if not C.inkRoot then
        C.inkRoot=WINDOW_MANAGER:CreateControl(A.name.."AurbisInk",parent,CT_CONTROL)
        C.inkRoot:SetAnchorFill(parent);C.inkRoot:SetMouseEnabled(false)
        C.inkTexture=WINDOW_MANAGER:CreateControl(A.name.."AurbisInkTexture",C.inkRoot,CT_TEXTURE)
        C.inkTexture:SetAnchorFill(C.inkRoot);C.inkTexture:SetMouseEnabled(false)
        C.inkTexture:SetPixelRoundingEnabled(false)
    end
    if C.textureTheme~=theme then C.inkTexture:SetTexture(themeTexture(theme,"aurbis"));C.textureTheme=theme end
    tierFor(native,C.inkRoot);tierFor(native,C.inkTexture)
    C.inkRoot:SetHidden(false);A.aurbisActive=true
    return true
end
local function renderCustom(kind,theme)
    if A.renderedTheme~=theme then
        hideInk()
        if not geometryFor(theme) then return end
        A.renderedTheme=theme
    end
    if kind=="tamriel" then
        hideAurbis()
        if not A.skinActive then
            local tiles=collectNative()
            if tiles then showTamriel(tiles,theme) else hideTamriel() end
        end
    elseif kind=="aurbis" then
        hideTamriel()
        if not A.aurbisActive then showAurbis(theme) end
    else hideInk() end
    A.inkEffects.refresh(kind)
    A.pixelEffects.refresh(kind)
    A.hover.refresh(kind)
    if kind and A.navigation and A.navigation.installed then A.navigation.scan(kind) end
end

-- Preserve the realistic map renderer. Coordinate only when the actual
-- renderer, suspension and selector interfaces are compatible.
local function hideLegacyPanel()
    local L=A.legacy
    if not L or not L.panel then return end
    if L.combo and L.combo:IsDropdownVisible() then L.combo:HideDropdown() end
    if L.variantCombo and L.variantCombo:IsDropdownVisible() then L.variantCombo:HideDropdown() end
    if L.daynight then L.daynight.hideControls(L) end
    L.panel:SetHidden(true)
end
local function suspendLegacy()
    local L=A.legacy
    if not L then return end
    -- These are the published addon's own restore/stop paths. In
    -- particular, its native hover/alpha changes must be restored before
    -- showing ink. Do not change its saved style or preferences.
    if not A.legacySuspended or L.skinActive or L.aurbisActive or L.effects.running or L.hover.running or L.aurbis.running then
        L.effects.stop();L.hover.stop();L.aurbis.hide()
        L.skinActive=false;L.aurbisActive=false
        if L.skinRoot then L.skinRoot:SetHidden(true) end
        A.legacySuspended=true
    end
    if L.daynight then L.daynight.hide() end
    hideLegacyPanel()
end
function A.selectStyle(id,kind)
    if A.incompatible then return false end
    kind=kind or mapKind() or "tamriel"
    if id=="satellite" and kind=="aurbis" then id="celestial" end
    local valid=false
    for _,v in ipairs(A.styleOptions(kind)) do if v.id==id then valid=true;break end end
    if not valid then return false end
    if id=="ink" or id=="nautical" or id=="pixel" or id=="palette" or id=="glass" then
        A.saved.mode=id
        A.refresh()
    else
        A.saved.mode="legacy"
        if A.legacy then
            -- Set mode first: the old selectStyle calls its public refresh,
            -- now routed through the unified owner.
            A.legacy.selectStyle(id,false,kind)
        end
        A.refresh()
    end
    return true
end

local terrainOrder={"original","dense","regional"}
local backgroundOrder={"original","bright"}
local function variantChoices(kind)
    if kind=="aurbis" then return backgroundOrder,{tr("Original","原版背景"),tr("Softly brightened","柔和提亮背景")} end
    return terrainOrder,{tr("Original","原版卫星贴图"),tr("4K HD - Dense","4K 高清 · 茂密森林"),tr("4K HD - Regional","4K 高清 · 分区植被")}
end
A.variantChoices=variantChoices
function A.variantValue(kind)
    if not A.legacy then return nil end
    return kind=="aurbis" and A.legacy.saved.aurbisBackground or A.legacy.terrainVariant().id
end
function A.setVariant(kind,value)
    if not A.legacy then return end
    if kind=="aurbis" then A.legacy.setAurbisBackground(value) else A.legacy.setTamrielTexture(value) end
    A.refresh()
end
local function updateVariantSelector(kind)
    if not A.variantCombo then return end
    local available=kind~=nil and A.legacy~=nil and (A.getStyle(kind)=="satellite" or A.getStyle(kind)=="celestial")
    local visible=available and not A.combo:IsDropdownVisible()
    if A.variantAvailable~=available then
        A.panel:SetDimensions(224,available and 126 or 62);A.variantAvailable=available
    end
    if A.variantVisible~=visible then
        A.variantVisible=visible
        if not visible and A.variantCombo:IsDropdownVisible() then A.variantCombo:HideDropdown() end
        A.variantTitle:SetHidden(not visible);A.variantControl:SetHidden(not visible)
    end
    if A.legacy and A.legacy.daynight then A.legacy.daynight.updateControls(A,kind,available) end
    if not visible then return end
    local order,labels=variantChoices(kind)
    if A.variantKind~=kind then
        local combo=A.variantCombo
        combo:HideDropdown();combo:ClearItems();A.variantKind=kind;A.variantSelected=nil
        A.variantTitle:SetText(kind=="aurbis" and tr("Space Background","宇宙背景") or tr("Continent","大陆"))
        for i,id in ipairs(order) do
            local value=id
            combo:AddItem(combo:CreateItemEntry(labels[i],function()
                if mapKind()==kind and (A.getStyle(kind)=="satellite" or A.getStyle(kind)=="celestial") then
                    A.setVariant(kind,value)
                end
            end))
        end
    end
    local selected=A.variantValue(kind)
    if A.variantSelected~=selected then
        A.variantSelected=selected
        for i,id in ipairs(order) do if id==selected then A.variantCombo:SelectItemByIndex(i,true);break end end
    end
end
local function createSelector()
    if A.panel then return end
    local panel=WINDOW_MANAGER:CreateTopLevelWindow(A.name.."Selector")
    A.panel=panel;panel:SetDimensions(224,62);panel:SetDrawTier(DT_HIGH)
    panel:SetDrawLayer(DL_OVERLAY);panel:SetDrawLevel(30);panel:SetClampedToScreen(true)
    panel:SetMouseEnabled(false);panel:SetHidden(true)
    local title=WINDOW_MANAGER:CreateControl(A.name.."SelectorTitle",panel,CT_LABEL)
    title:SetAnchor(TOPLEFT,panel,TOPLEFT,0,0);title:SetDrawTier(DT_HIGH)
    title:SetFont("ZoFontGame");title:SetColor(.88,.84,.69,1);A.selectorTitle=title
    local control=WINDOW_MANAGER:CreateControlFromVirtual(A.name.."SelectorCombo",panel,"ZO_ComboBox")
    control:SetAnchor(TOPLEFT,panel,TOPLEFT,0,25);control:SetDimensions(224,30);control:SetDrawTier(DT_HIGH)
    A.combo=ZO_ComboBox_ObjectFromContainer(control);A.combo:SetSortsItems(false)
    local label=WINDOW_MANAGER:CreateControl(A.name.."VariantTitle",panel,CT_LABEL)
    label:SetAnchor(TOPLEFT,panel,TOPLEFT,0,65);label:SetDrawTier(DT_HIGH)
    label:SetFont("ZoFontGame");label:SetColor(.88,.84,.69,1);label:SetHidden(true)
    local variant=WINDOW_MANAGER:CreateControlFromVirtual(A.name.."VariantCombo",panel,"ZO_ComboBox")
    variant:SetAnchor(TOPLEFT,panel,TOPLEFT,0,90);variant:SetDimensions(224,30);variant:SetDrawTier(DT_HIGH);variant:SetHidden(true)
    A.variantTitle=label;A.variantControl=variant;A.variantCombo=ZO_ComboBox_ObjectFromContainer(variant)
    A.variantCombo:SetSortsItems(false);A.variantAvailable=false;A.variantVisible=false
    ZO_PostHook(A.combo,"ShowDropdownOnMouseUp",function() updateVariantSelector(mapKind()) end)
    ZO_PostHook(A.combo,"HideDropdownInternal",function() updateVariantSelector(mapKind()) end)
    ZO_PostHook(A.variantCombo,"ShowDropdownOnMouseUp",function() updateVariantSelector(mapKind()) end)
    ZO_PostHook(A.variantCombo,"HideDropdownInternal",function() updateVariantSelector(mapKind()) end)
end
local function updateSelector(kind)
    if not kind then
        if A.panel then
            A.combo:HideDropdown();updateVariantSelector(nil);A.panel:SetHidden(true)
        end
        return
    end
    createSelector()
    local list=A.styleOptions(kind)
    if A.comboKind~=kind then
        A.combo:HideDropdown();A.combo:ClearItems();A.variantCombo:HideDropdown()
        A.comboKind=kind;A.comboValue=nil
        A.selectorTitle:SetText(kind=="aurbis" and tr("Aurbis Map Style","奥比斯地图样式") or tr("Tamriel Map Style","泰姆瑞尔地图样式"))
        for _,entry in ipairs(list) do
            local id=entry.id
            A.combo:AddItem(A.combo:CreateItemEntry(tr(entry.en,entry.zh),function() A.selectStyle(id,kind) end))
        end
    end
    local selected=A.getStyle(kind)
    if A.comboValue~=selected then
        A.comboValue=selected
        for i,entry in ipairs(list) do if entry.id==selected then A.combo:SelectItemByIndex(i,true);break end end
    end
    updateVariantSelector(kind)
    local slider=ZO_WorldMapZoomSlider
    if slider and not slider:IsControlHidden() and slider:GetLeft()<GuiRoot:GetWidth()*.35 then
        if A.panelAnchor~=slider then
            A.panel:ClearAnchors();A.panel:SetAnchor(TOPLEFT,slider,BOTTOMLEFT,-20,18);A.panelAnchor=slider
        end
    elseif A.panelAnchor~=GuiRoot then
        A.panel:ClearAnchors();A.panel:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,24,126);A.panelAnchor=GuiRoot
    end
    A.panel:SetHidden(false)
end
function A.refresh()
    if not A.ready or A.incompatible or A.refreshing then return end
    A.refreshing=true
    local kind=mapKind()
    local theme=customStyle()
    if theme then
        suspendLegacy()
        renderCustom(kind,theme)
    else
        hideInk()
        if A.legacy then
            A.legacySuspended=false
            A.legacyRefresh()
            hideLegacyPanel()
        end
    end
    updateSelector(kind)
    A.refreshing=false
end
local function sceneChanged(_,state)
    if state==SCENE_SHOWING or state==SCENE_SHOWN then
        -- When paired, the realistic renderer already maintains the 200 ms visible
        -- refresh loop, and its callback calls the wrapped refresh.
        if not A.legacy then
            A.refresh()
            EVENT_MANAGER:UnregisterForUpdate(A.name.."Visible")
            EVENT_MANAGER:RegisterForUpdate(A.name.."Visible",200,A.refresh)
        else A.refresh() end
    elseif state==SCENE_HIDING or state==SCENE_HIDDEN then
        EVENT_MANAGER:UnregisterForUpdate(A.name.."Visible")
        hideInk();updateSelector(nil)
        if A.legacy then hideLegacyPanel() end
    end
end
local function styleCommand(arg)
    if arg=="nautical" or arg=="chart" or arg=="style nautical" then return "nautical" end
    if arg=="pixel" or arg=="mc" or arg=="style pixel" then return "pixel" end
    if arg=="palette" or arg=="oil" or arg=="style palette" then return "palette" end
    if arg=="glass" or arg=="stained glass" or arg=="style glass" then return "glass" end
    if arg=="ink" or arg=="aurbis ink" or arg=="tamriel ink" or arg=="style ink" then return "ink" end
    if arg=="classic" or arg=="off" or arg=="style classic" then return "classic" end
    if arg=="tamriel classic" then return "classic","tamriel" end
    if arg=="aurbis classic" then return "classic","aurbis" end
    if arg=="on" then return A.legacy and "satellite" or "palette" end
    if arg=="satellite" or arg=="style satellite" then return "satellite" end
    if arg=="tamriel satellite" then return "satellite","tamriel" end
    if arg=="aurbis satellite" or arg=="aurbis celestial" or arg=="celestial" or arg=="style celestial" then return "celestial","aurbis" end
end
function A.command(arg)
    arg=(arg or ""):lower():match("^%s*(.-)%s*$")
    local id,kind=styleCommand(arg)
    if id then
        if not A.selectStyle(id,kind) then message("That style needs a compatible CZMapStyles renderer.","该样式需要接口兼容的 CZMapStyles。") end
    elseif arg=="settings" then A.openSettings()
    elseif arg=="probe" then local info=A.navigation.probe();message(info,info)
    elseif arg=="status" then
        message("v"..A.version.." | mode="..A.saved.mode.." | legacy="..tostring(A.legacy and A.legacy.version or "none").." | custom map active="..tostring(A.skinActive or A.aurbisActive or false).." | clouds="..tostring(A.inkEffects.running).." | pixelFX="..tostring(A.pixelEffects.running).." | hover="..tostring(A.hover.target or "-"),
        "v"..A.version.." | 样式="..A.saved.mode.." | 原插件="..tostring(A.legacy and A.legacy.version or "无").." | 自定义地图="..tostring(A.skinActive or A.aurbisActive or false).." | 云="..tostring(A.inkEffects.running).." | 像素特效="..tostring(A.pixelEffects.running).." | 高亮="..tostring(A.hover.target or "-"))
    elseif arg=="clouds on" or arg=="clouds off" then A.saved.inkClouds=arg=="clouds on";A.refresh()
    else message("/czmap2 ink | nautical | pixel | palette | glass | classic | satellite (optional) | settings | status | clouds on/off","/czmap2 ink 水墨 | nautical 航海 | pixel 像素 | palette 刮刀油画 | glass 教堂彩玻璃 | classic 经典 | satellite 卫星（可选）| settings 设置 | status 状态 | clouds on/off 流云") end
end
-- Interface contract rather than a version allow-list. Do not call or
-- wrap an unknown renderer until every interface used by coordination is
-- present. DayNight is optional for older realistic-map builds, but an
-- active DayNight module must expose its stop and menu lifecycle.
local function methods(t, names)
    if type(t)~="table" then return false end
    for _, name in ipairs(names) do
        if type(t[name])~="function" then return false end
    end
    return true
end
local function supported(L)
    if type(L)~="table" or type(L.name)~="string" or type(L.saved)~="table" then return false end
    if type(L.saved.style)~="string" or type(L.saved.aurbisStyle)~="string"
        or type(L.saved.aurbisBackground)~="string" then return false end
    if not methods(L, {"selectStyle","refresh","terrainVariant","setTamrielTexture","setAurbisBackground"})
        or not methods(L.effects, {"stop"})
        or not methods(L.hover, {"stop"})
        or not methods(L.aurbis, {"hide"}) then return false end
    if L.daynight~=nil and not methods(L.daynight, {"hide","hideControls","updateControls"}) then return false end
    -- Check the selector shape without mutating saved settings. This getter
    -- is read-only in both currently supported renderer generations.
    local ok, terrain=pcall(L.terrainVariant)
    return ok and type(terrain)=="table" and type(terrain.id)=="string" or false
end
A.isLegacyCompatible=supported
local function init()
    if A.ready then return end
    local L=CZMapStyles
    A.saved=ZO_SavedVars:NewAccountWide("CZMapStyles2_Saved",1,nil,defaults,GetWorldName())
    if A.saved.hover==nil then A.saved.hover=true end
    if A.saved.pixelFx==nil then A.saved.pixelFx=true end
    if A.saved.pixelOcean==nil then A.saved.pixelOcean=true end
    if A.saved.pixelLandFx==nil then A.saved.pixelLandFx=true end
    if A.saved.mode~="ink" and A.saved.mode~="nautical" and A.saved.mode~="pixel" and A.saved.mode~="palette" and A.saved.mode~="glass" and A.saved.mode~="legacy" then A.saved.mode="palette" end
    A.saved.cloudOpacity=math.max(10,math.min(80,tonumber(A.saved.cloudOpacity) or 38))
    local lang=A.saved.language
    if lang~="en" and lang~="zh" then lang=GetCVar("language.2"):lower():match("^zh") and "zh" or "en" end
    A.activeLanguage=lang
    if L and not supported(L) then
        A.incompatible=true;A.ready=true;A.initSettings();SLASH_COMMANDS["/czmap2"]=A.command
        message("The installed CZMapStyles does not expose the required map integration interfaces. Update it or disable it to use standalone artistic maps. No map changes were made.","当前 CZMapStyles 缺少兼容所需接口。请更新写实地图或停用它以独立使用艺术地图。当前未修改地图。")
        return
    end
    if supported(L) then
        A.legacy=L;A.legacyRefresh=L.refresh
        -- The exact legacy renderer remains in charge of its own art and
        -- settings. Only the refresh entry point is coordinated in memory.
        L.refresh=function() A.refresh() end
        local originalSelect=L.selectStyle
        L.selectStyle=function(id,fromCombo,kind)
            if id=="classic" or id=="satellite" or id=="celestial" then A.saved.mode="legacy" end
            return originalSelect(id,fromCombo,kind)
        end
        local originalCommand=SLASH_COMMANDS["/czmap"]
        if originalCommand then
            SLASH_COMMANDS["/czmap"]=function(arg)
                local clean=(arg or ""):lower():match("^%s*(.-)%s*$")
                local id,kind=styleCommand(clean)
                if id then A.selectStyle(id,kind) else originalCommand(arg) end
            end
        end
    else
        CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged",function()
            hideInk();A.refresh()
        end)
    end
    A.ready=true
    local navigationReady=A.navigation.install()
    if not navigationReady then message("Native map click adapter unavailable on this UI. Use Classic for exact native navigation.","当前界面无法启用自定义地图点击校准，需要原生坐标时请切换经典地图。") end
    A.initSettings();SLASH_COMMANDS["/czmap2"]=A.command
    WORLD_MAP_SCENE:RegisterCallback("StateChange",sceneChanged)
    -- The legacy callback already hides its own skin when native tile
    -- controls are reused. The extra handler only invalidates ink art.
    if A.legacy then
        CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged",function() hideInk();A.refresh() end)
    end
    A.refresh()
    if SCENE_MANAGER:IsShowing("worldMap") then
        local name=A.legacy and (A.legacy.name.."_Visible") or (A.name.."Visible")
        EVENT_MANAGER:UnregisterForUpdate(name);EVENT_MANAGER:RegisterForUpdate(name,200,A.refresh)
    end
end
local function loaded(_,name)
    if name~=A.name then return end
    EVENT_MANAGER:UnregisterForEvent(A.name,EVENT_ADD_ON_LOADED)
    -- Optional dependency normally loads the realistic renderer first. Wait until player
    -- activation regardless, so disabled/missing/late addon load states
    -- are resolved before either selector or integration is created.
    EVENT_MANAGER:RegisterForEvent(A.name,EVENT_PLAYER_ACTIVATED,function()
        EVENT_MANAGER:UnregisterForEvent(A.name,EVENT_PLAYER_ACTIVATED);init()
    end)
end
EVENT_MANAGER:RegisterForEvent(A.name,EVENT_ADD_ON_LOADED,loaded)
