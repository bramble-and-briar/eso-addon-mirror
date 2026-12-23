local NAME="HavocRessourcen"
local EM=EVENT_MANAGER
HavocRessourcen={}
local H=HavocRessourcen
local sv,active,lib,ready,manager,layout,lastSignature,mirror
local pins={}
local WORLD_ART="HavocRessourcen/MarkerArrow.dds"
local ART="HavocRessourcen/MarkerCrystal.dds"
local EMPTY="HavocRessourcen/Empty.dds"
local defaults={map=true,large=true,world=true,mapSize=14,largeSize=20,worldSize=52}
local function tr(de,en)return GetCVar("language.2")=="de" and de or en end
local function clamp(n,a,b)return math.max(a,math.min(b,n))end
local function oldRadarActive()return ResourceRadar and ResourceRadar.settings and ResourceRadar.settings.currentProfile end
local function world()
    if not sv or oldRadarActive() then return end
    local path=active.world and WORLD_ART or EMPTY
    SetFloatingMarkerInfo(MAP_PIN_TYPE_HARVEST_NODE,active.worldSize,path,path,false,false)
end
local function collect(size,large)
    local result={}
    if not ready then return result end
    local same=DoesCurrentMapMatchMapForPlayerLocation()
    if not same and not (large and GetCurrentMapZoneIndex()==GetUnitZoneIndex("player")) then return result end
    local source
    if HavocNodeFinder and HavocNodeFinder.ready then source=HavocNodeFinder:GetNodes()
    elseif lib and lib.detection then source=lib.detection.knownPositionCompassPins end
    if not source then return result end
    local zone=GetZoneId(GetUnitZoneIndex("player"))
    for _,node in pairs(source) do
        if type(node.worldX)=="number" and type(node.worldY)=="number" then
            local x,y=GetNormalizedWorldPosition(zone,node.worldX*100,0,node.worldY*100)
            if type(x)=="number" and type(y)=="number" and x>=0 and x<=1 and y>=0 and y<=1 then
                result[#result+1]={x=x,y=y,icon=ART,size=size}
            end
        end
    end
    return result
end
function H:GetPins()
    if not ready or not active or not active.map then return {} end
    return collect(active.mapSize,false)
end
local function largePins(pm)
    if not active.large or oldRadarActive() then return end
    for _,pin in ipairs(collect(active.largeSize,true)) do pm:CreatePin(HavocResourceMarker,pin,pin.x,pin.y) end
end
local function setupLarge()
    if manager or not ZO_WorldMap_GetPinManager then return end
    manager=ZO_WorldMap_GetPinManager();if not manager then return end
    layout={level=22,size=active.largeSize,texture=ART}
    manager:AddCustomPin("HavocResourceMarker",largePins,nil,layout)
    manager:SetCustomPinEnabled(HavocResourceMarker,true)
end
local function update()
    if not ready or not manager then return end
    if not ZO_WorldMap_IsWorldMapShowing or not ZO_WorldMap_IsWorldMapShowing() then lastSignature=nil;return end
    local markers=active.large and collect(active.largeSize,true) or {}
    local parts={}
    for _,p in ipairs(markers) do parts[#parts+1]=string.format("%.5f:%.5f",p.x,p.y) end
    table.sort(parts)
    local sig=tostring(GetCurrentMapId())..":"..tostring(active.large)..":"..active.largeSize..":"..table.concat(parts,",")
    if lastSignature~=sig then lastSignature=sig;manager:RefreshCustomPins(HavocResourceMarker)end
end
local function save(key,value)
    sv[key]=value
    if mirror then mirror[key]=value end
end
local function setMapEnabled(key,value)
    save(key,not not value)
    if active then active[key]=not not value end
    lastSignature=nil
end
local panel
local function settings()
    local LAM=LibAddonMenu2
    if not LAM or not LAM.RegisterAddonPanel then return end
    panel=LAM:RegisterAddonPanel(NAME.."Settings",{type="panel",name="HavocRessourcen",displayName="|cEFD08AHavocRessourcen|r",author="Havoc",version="0.3.2",registerForRefresh=true,registerForDefaults=true})
    LAM:RegisterOptionControls(NAME.."Settings",{
        {type="checkbox",name=tr("Sammelmarker Minimap","Minimap resource markers"),getFunc=function()return sv.map end,setFunc=function(v)setMapEnabled("map",v)end,default=true},
        {type="checkbox",name=tr("Sammelmarker grosse Karte","World map resource markers"),getFunc=function()return sv.large end,setFunc=function(v)setMapEnabled("large",v)end,default=true},
        {type="slider",name=tr("Minimap-Symbolgroesse","Minimap icon size"),min=6,max=36,step=1,getFunc=function()return sv.mapSize end,setFunc=function(v)save("mapSize",v);active.mapSize=v end,default=14},
        
        {type="slider",name=tr("Grosse Karte - Symbolgroesse","World map icon size"),min=8,max=48,step=1,getFunc=function()return sv.largeSize end,setFunc=function(v)save("largeSize",v)end,warning=tr("Aenderung wird nach /reloadui wirksam.","Change takes effect after /reloadui."),default=20},
        {type="checkbox",name=tr("Schwebendes Symbol","Floating marker"),getFunc=function()return sv.world end,setFunc=function(v)save("world",v)end,warning=tr("Aenderung wird nach /reloadui wirksam.","Change takes effect after /reloadui."),default=true},
        {type="slider",name=tr("Welt-Symbolgroesse","World marker size"),min=12,max=140,step=1,getFunc=function()return sv.worldSize end,setFunc=function(v)save("worldSize",v)end,warning=tr("Aenderung wird nach /reloadui wirksam.","Change takes effect after /reloadui."),default=52},
    })
end
EM:RegisterForEvent(NAME,EVENT_ADD_ON_LOADED,function(_,addon)
    if addon~=NAME then return end
    EM:UnregisterForEvent(NAME,EVENT_ADD_ON_LOADED)
        HavocRessourcenSettings=HavocRessourcenSettings or {}
    local name=GetDisplayName() or "default"
    HavocRessourcenSettings.profiles=HavocRessourcenSettings.profiles or {}
    local old=ZO_SavedVars:NewAccountWide("HavocRessourcenSettings",1,nil,defaults)
    if not HavocRessourcenSettings.profiles[name] then
        local profile={}
        for k,v in pairs(defaults) do
            if old[k]==nil then profile[k]=v else profile[k]=old[k] end
        end
        profile.simpleMarkerVersion=2
        HavocRessourcenSettings.profiles[name]=profile
    end
    sv=HavocRessourcenSettings.profiles[name]
    for k,v in pairs(defaults) do if sv[k]==nil then sv[k]=v end end
    if sv.simpleMarkerVersion~=2 then sv.worldSize=math.max(52,tonumber(sv.worldSize) or 52);sv.map=true;sv.large=true;sv.simpleMarkerVersion=2 end
        -- When the minimap is also installed, mirror preferences in its already-established SavedVariables.
    -- No dependency on HavocMinimap for the standalone resource display.
    if type(HavocMinimapSettings)=="table" then
        HavocMinimapSettings.HavocRessourcenProfiles=HavocMinimapSettings.HavocRessourcenProfiles or {}
        mirror=HavocMinimapSettings.HavocRessourcenProfiles[name]
        if not mirror then mirror={};HavocMinimapSettings.HavocRessourcenProfiles[name]=mirror end
        for k,v in pairs(defaults) do
            if mirror[k]~=nil then sv[k]=mirror[k] else mirror[k]=sv[k] end
        end
    end
    active={map=sv.map,large=sv.large,world=sv.world,mapSize=sv.mapSize,largeSize=sv.largeSize,worldSize=sv.worldSize}
    lib=LibNodeDetection;ready=not not ((HavocNodeFinder and HavocNodeFinder.ready) or (lib and lib.detection));H.ready=ready
    settings()
    EM:RegisterForEvent(NAME,EVENT_PLAYER_ACTIVATED,function()
        setupLarge();world();update();EM:UnregisterForUpdate(NAME);EM:RegisterForUpdate(NAME,400,update)
        if oldRadarActive() and d then d(tr("HavocRessourcen: Bitte ResourceRadar deaktivieren.","HavocRessourcen: Please disable ResourceRadar."))end
    end)
    EM:RegisterForEvent(NAME,EVENT_PLAYER_DEACTIVATED,function()EM:UnregisterForUpdate(NAME);pins={};lastSignature=nil end)
    SLASH_COMMANDS["/havocressourcen"]=function(arg)
        local k,n=(arg or ""):lower():match("^(%a+)%s+(%d+)$");n=tonumber(n)
        if k=="map" and n then save("mapSize",clamp(n,6,36));active.mapSize=sv.mapSize
        elseif k=="large" and n then save("largeSize",clamp(n,8,48))
        elseif k=="world" and n then save("worldSize",clamp(n,12,140));if d then d(tr("Weltmarker-Groesse gespeichert. Bitte /reloadui.","World marker size saved. Please /reloadui."))end
        elseif arg=="on" or arg=="off" then setMapEnabled("map",arg=="on");setMapEnabled("large",arg=="on");if d then d(tr("Beide Kartenmarker: ","Both map markers: ")..arg)end
        elseif arg=="map off" or arg=="map on" then setMapEnabled("map",arg=="map on");if d then d(tr("Minimap-Marker: ","Minimap markers: ")..(active.map and "ON" or "OFF"))end
        elseif arg=="large off" or arg=="large on" then setMapEnabled("large",arg=="large on");if d then d(tr("Grosse Karte: ","World map: ")..(active.large and "ON" or "OFF"))end
        elseif arg=="status" then if d then d(string.format("HavocRessourcen: Mini %s / Karte %s / %d",tostring(active.map),tostring(active.large),#H:GetPins()))end
        elseif panel and LibAddonMenu2 then LibAddonMenu2:OpenToPanel(panel)
        elseif d then d("/havocressourcen map 14 | large 20 | world 52")end
    end
end)
