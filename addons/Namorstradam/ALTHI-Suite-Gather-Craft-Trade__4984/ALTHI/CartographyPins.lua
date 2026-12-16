-- Own observation pins. Native profession icons with an original ALTHI plaque.
local A=ALTHarvestItems
local pinType='ALTHarvestItemsResourceObservation'
local surveyPinType='ALTHarvestItemsSurveyObservation'
local professions={'alchemy','metal','wood','cloth','jewelry','runes'}
local function professionType(key) return 'ALTHarvestItemsResource_'..key end
local fallback='EsoUI/Art/Icons/poi/poi_crafting_complete.dds'
local resourceTypes={
    'BLACKSMITHING_RAW_MATERIAL','CLOTHIER_RAW_MATERIAL','WOODWORKING_RAW_MATERIAL',
    'JEWELRYCRAFTING_RAW_MATERIAL','REAGENT','POTION_BASE','POISON_BASE',
    'ENCHANTING_RUNE_ASPECT','ENCHANTING_RUNE_ESSENCE','ENCHANTING_RUNE_POTENCY',
}
local groupTitles={herbs='CARTO_HERBS',mushrooms='MUSHROOMS',water='CARTO_WATER',
    metal='CARTO_ORE',jewelry='JEWELRY',wood='CARTO_WOOD',cloth='CARTO_FIBERS',runes='CARTO_RUNES'}
local groupProfessions={herbs='alchemy',mushrooms='alchemy',water='alchemy',
    metal='metal',jewelry='jewelry',wood='wood',cloth='cloth',runes='runes'}
local function mergeReports(target,source)
    if not source.surveyReports then return end
    target.surveyReports=target.surveyReports or {}
    for id in pairs(source.surveyReports) do target.surveyReports[id]=true end
end
local function compatibleReports(a,b)
    if not next(a.surveyReports or {}) or not next(b.surveyReports or {}) then return true end
    for id in pairs(a.surveyReports) do if b.surveyReports[id] then return true end end
    return false
end
function A:CartographyResourceGroup(cell)
    local id=self:CartographyPinItem(cell)
    if not id then return 'unknown:'..(cell.name or '') end
    local kind=GetItemLinkItemType(self.Link(id)); local category=self:CategoryFor(id,kind)
    if category=='alchemy' then
        local tab=self:FilterTab({itemType=kind,category=category},id)
        return tab==3 and 'water' or tab==2 and 'mushrooms' or 'herbs'
    end
    return groupTitles[category] and category or 'unknown:'..(cell.name or '')
end
function A:CartographyPinGroups(cells)
    -- Presentation-only clustering: retain every original observation in SavedVariables.
    -- Compare to a fixed anchor, not a moving average or transitive neighbor chain.
    local radius,height=600,250
    cells=self:CartographySourceViews(cells)
    local groups,buckets,keys={},{},{}
    for key in pairs(cells) do keys[#keys+1]=key end; table.sort(keys)
    for _,key in ipairs(keys) do
        local cell=cells[key]; local kind=self:CartographyResourceGroup(cell)
        local source=cell.source or 'unknown'
        local token=kind..':'..source
        local bx,bz=math.floor(cell.x/radius),math.floor(cell.z/radius)
        local bins=buckets[token] or {}; buckets[token]=bins
        local chosen,best
        for dx=-1,1 do for dz=-1,1 do
            for _,group in ipairs(bins[(bx+dx)..':'..(bz+dz)] or {}) do
                local distance=(cell.x-group.x)^2+(cell.z-group.z)^2
                if math.abs(cell.y-group.y)<=height and distance<=radius^2
                    and (source~='survey' or compatibleReports(cell,group)) and (not best or distance<best) then
                    chosen,best=group,distance
                end
            end
        end end
        if not chosen then
            chosen={x=cell.x,y=cell.y,z=cell.z,kind=kind,source=source,name=cell.name,visits=0,items={},itemFinds={},itemFindsUnknown={}}
            groups[#groups+1]=chosen
            local binKey=bx..':'..bz; bins[binKey]=bins[binKey] or {}; bins[binKey][#bins[binKey]+1]=chosen
        end
        chosen.visits=chosen.visits+cell.visits
        if source=='survey' then mergeReports(chosen,cell) end
        for id,n in pairs(cell.items) do
            chosen.items[id]=(chosen.items[id] or 0)+n
            local finds=cell.itemFinds and (cell.itemFinds[id] or 0) or 1
            chosen.itemFinds[id]=(chosen.itemFinds[id] or 0)+(finds or 0)
            if cell.itemFinds and cell.itemFindsUnknown and cell.itemFindsUnknown[id]
                or not cell.itemFinds and cell.visits>1 then chosen.itemFindsUnknown[id]=true end
        end
    end
    return groups
end
function A:CartographyPinItem(cell)
    local best,priority
    for id in pairs(cell.items) do
        local native=GetItemLinkItemType(self.Link(id)); local rank
        for _,suffix in ipairs(resourceTypes) do
            if _G['ITEMTYPE_'..suffix] and native==_G['ITEMTYPE_'..suffix] then rank=1; break end
        end
        if rank and (not best or rank<priority or rank==priority and id<best) then best,priority=id,rank end
    end
    return best
end
function A:CartographyPinTexture(cell)
    if cell.source=='survey' then
        local craft=groupProfessions[cell.kind]
        for _,spec in ipairs(self.professionSpecs) do
            if spec[1]==craft then return 'EsoUI/Art/'..spec[3],nil,'ALTHI/art/survey_pin_red.dds' end
        end
    end
    local id=self:CartographyPinItem(cell)
    local texture=id and GetItemLinkIcon(self.Link(id))
    return texture and texture~='' and texture or fallback
end
function A:CartographyPinText(cell)
    local id=self:CartographyPinItem(cell)
    local name=cell.kind and groupTitles[cell.kind] and self:T(groupTitles[cell.kind]) or (cell.name and cell.name:gsub('%^.*','') or '')
    if name=='' then name=id and zo_strformat(SI_TOOLTIP_ITEM_NAME,GetItemLinkName(self.Link(id))) or self:T('CARTO_NODE') end
    local source=cell.source or 'unknown'
    local labels={survey='CARTO_SOURCE_SURVEY',world='CARTO_SOURCE_WORLD',unknown='CARTO_SOURCE_UNKNOWN'}
    local lines={name..' · '..self:T(labels[source] or labels.unknown)..' · '..string.format(self:T('CARTO_PIN_VISITS'),cell.visits)}
    local ids={}; for itemId in pairs(cell.items) do ids[#ids+1]=itemId end; table.sort(ids)
    for _,itemId in ipairs(ids) do
        local link=self.Link(itemId); local label=zo_strformat(SI_TOOLTIP_ITEM_NAME,GetItemLinkName(link))
        if label=='' then label=tostring(itemId) end
        lines[#lines+1]=label..': '..self.Integer(cell.items[itemId])
    end
    return table.concat(lines,'\n')
end
function A:CartographyMapGroups(cells,zoneId)
    -- A map-display bundle, NOT a claim that these observations are one node
    -- or a proven survey site. Bound both map separation and world distance.
    local radius,worldRadius,height=0.035,3000,250
    local groups,buckets={},{}
    for _,cell in ipairs(self:CartographyPinGroups(cells)) do
        local x,y=GetNormalizedWorldPosition(zoneId,cell.x,cell.y,cell.z)
        if type(x)=='number' and type(y)=='number' and x>0 and y>0 and x<1 and y<1 then
            local bx,by=math.floor(x/radius),math.floor(y/radius)
            local token=cell.kind..':'..(cell.source or 'unknown')
            local bins=buckets[token] or {}; buckets[token]=bins
            local chosen,best
            for dx=-1,1 do for dy=-1,1 do
                for _,group in ipairs(bins[(bx+dx)..':'..(by+dy)] or {}) do
                    local distance=(x-group.mapX)^2+(y-group.mapY)^2
                    if distance<=radius^2 and math.abs(cell.y-group.y)<=height
                        and (cell.source~='survey' or compatibleReports(cell,group))
                        and (cell.x-group.x)^2+(cell.z-group.z)^2<=worldRadius^2
                        and (not best or distance<best) then chosen,best=group,distance end
                end
            end end
            if not chosen then
                chosen={x=cell.x,y=cell.y,z=cell.z,mapX=x,mapY=y,kind=cell.kind,source=cell.source,name=cell.name,visits=0,items={}}
                groups[#groups+1]=chosen
                local key=bx..':'..by; bins[key]=bins[key] or {}; bins[key][#bins[key]+1]=chosen
            end
            chosen.visits=chosen.visits+cell.visits
            if cell.source=='survey' then mergeReports(chosen,cell) end
            for id,n in pairs(cell.items) do chosen.items[id]=(chosen.items[id] or 0)+n end
        end
    end
    return groups
end
function A:DrawCartographyPins(part,craftFilter)
    local lib=self.cartographyPinLibrary; local state=self:CartographyState()
    if not lib or state.pins==false or not GetNormalizedWorldPosition or not GetCurrentMapZoneIndex or not GetZoneId then return end
    -- No whole-world pins: use only this map's zone and its native coordinates.
    if GetMapType then
        local mapType=GetMapType()
        if mapType~=MAPTYPE_ZONE and mapType~=MAPTYPE_SUBZONE then return end
    end
    local index=GetCurrentMapZoneIndex()
    local zoneId=index and index>0 and GetZoneId(index)
    local world=state.worlds[GetWorldName()]; local cells=zoneId and world and world[zoneId]
    cells=cells or {}
    local libraryPins,libraryIds={},{}
    if not craftFilter and (not part or part=='surveys') and self.LibrarySurveyPins then libraryPins,libraryIds=self:LibrarySurveyPins() end
    local visible={}
    for _,cell in ipairs(self:CartographyMapGroups(cells,zoneId)) do
        local profession=groupProfessions[cell.kind]
        if profession and visible[profession]==nil then
            local ids,selected=self:ProfessionSelection(profession)
            -- A partially enabled profession still shows all its resource locations.
            visible[profession]=#ids==0 or selected>0
        end
        local category=cell.source=='survey' and 'surveys' or 'resources'
        local allowed=true
        if category=='surveys' then
            allowed=self:HasOwnedSurveyForPin(cell)
            for id in pairs(cell.surveyReports or {}) do
                if libraryIds[id] then
                    allowed=false
                    for _,pin in ipairs(libraryPins) do if pin.reportId==id then
                        pin.visits=pin.visits+cell.visits
                        for itemId,n in pairs(cell.items) do pin.items[itemId]=(pin.items[itemId] or 0)+n end
                        break
                    end end
                    break -- one historical location is credited once, never per alias
                end
            end
        end
        if category=='resources' and self.cartographyProfessionPins then
            if craftFilter then allowed=profession==craftFilter and state.professionPins[craftFilter]~=false
            else allowed=not profession end
        end
        if allowed and (not part or part==category) and state[category..'Pins']~=false and (not profession or visible[profession]) then
            local target=self.cartographyDualPins and category=='surveys' and surveyPinType or craftFilter and professionType(craftFilter) or pinType
            lib:CreatePin(target,cell,cell.mapX,cell.mapY)
        end
    end
    if state.surveysPins~=false then for _,cell in ipairs(libraryPins) do
        local ids,selected=self:ProfessionSelection(cell.craft)
        if #ids==0 or selected>0 then
            lib:CreatePin(self.cartographyDualPins and surveyPinType or pinType,cell,cell.mapX,cell.mapY)
        end
    end end
end
function A:RefreshCartographyPinTypes()
    local lib=self.cartographyPinLibrary; if not lib then return end
    lib:RefreshPins(pinType)
    if self.cartographyDualPins then lib:RefreshPins(surveyPinType) end
    if self.cartographyProfessionPins then for _,key in ipairs(professions) do lib:RefreshPins(professionType(key)) end end
end
function A:SetCartographyMapFilter(category,value)
    local state=self:CartographyState(); state[category..'Pins']=value==true
    state.pins=state.resourcesPins~=false or state.surveysPins~=false
    self:RefreshCartographyPinTypes()
    if self.mainSettings then self:RefreshMainSettings() end
end
function A:SetCartographyProfessionFilter(key,value)
    local state=self:CartographyState();state.professionPins=state.professionPins or {};state.professionPins[key]=value==true
    self:RefreshCartographyPinTypes()
end
function A:QueueCartographyPins()
    if not self.cartographyPinLibrary or self.cartographyPinQueued or self:CartographyState().pins==false then return end
    self.cartographyPinQueued=true
    EVENT_MANAGER:RegisterForUpdate('ALTHarvestItemsCartographyPins',300,function()
        EVENT_MANAGER:UnregisterForUpdate('ALTHarvestItemsCartographyPins')
        self.cartographyPinQueued=nil
        self:RefreshCartographyPinTypes()
    end)
end
function A:SetCartographyPins(value)
    local state=self:CartographyState()
    state.pins=value==true; state.resourcesPins=value==true; state.surveysPins=value==true
    self:InitializeCartographyPins()
    if self.cartographyDualPins and self.cartographyPinLibrary.SetEnabled then
        self.cartographySettingAllPins=true
        self.cartographyPinLibrary:SetEnabled(pinType,value==true)
        self.cartographyPinLibrary:SetEnabled(surveyPinType,value==true)
        self.cartographySettingAllPins=nil
    end
    if self.cartographyPinLibrary then self:RefreshCartographyPinTypes()
    elseif value then self:Say(self:T('CARTO_PIN_DEPENDENCY')) end
    if self.mainSettings then self:RefreshMainSettings() end
end
function A:InitializeCartographyPins()
    if self.cartographyPinLibrary then return end
    local lib=LibMapPins
    if not lib or not lib.AddPinType or not lib.CreatePin or not lib.RefreshPins then return end
    self.cartographyPinLibrary=lib
    local state=self:CartographyState()
    if state.resourcesPins==nil then state.resourcesPins=state.pins~=false end
    if state.surveysPins==nil then state.surveysPins=state.pins~=false end
    self.cartographyDualPins=type(lib.AddPinFilter)=='function'
    self.cartographyProfessionPins=self.cartographyDualPins
    state.professionPins=state.professionPins or {}
    for _,key in ipairs(professions) do if state.professionPins[key]==nil then state.professionPins[key]=true end end
    local function register(kind,category,size,minSize,craft)
    lib:AddPinType(kind,function() self:DrawCartographyPins(self.cartographyDualPins and category or nil,craft) end,nil,
        {level=category=='surveys' and 60 or 45,size=size,minSize=minSize,texture=function(pin)
            local _,cell=pin:GetPinTypeAndTag(); return self:CartographyPinTexture(cell)
        end},
        {creator=function(pin)
            local _,cell=pin:GetPinTypeAndTag(); local text=self:CartographyPinText(cell)
            if IsInGamepadPreferredMode and IsInGamepadPreferredMode() and ZO_MapLocationTooltip_Gamepad then
                local tip=ZO_MapLocationTooltip_Gamepad
                local compact={}
                for key,value in pairs(tip.tooltip:GetStyle('mapLocationTooltipContentName')) do compact[key]=value end
                compact.fontSize=math.max(14,(tonumber(compact.fontSize) or 24)-2)
                tip:LayoutIconStringLine(tip.tooltip,nil,text,compact)
            else InformationTooltip:AddLine(text,'ZoFontGameSmall') end
        end,tooltip=ZO_MAP_TOOLTIP_MODE.INFORMATION})
    if self.cartographyDualPins then
        if craft then
            lib:AddPinFilter(kind,self:T('SET_MAP_'..string.upper(craft)),false,state.professionPins,craft)
        else lib:AddPinFilter(kind,self:T(category=='surveys' and 'CARTO_FILTER_SURVEYS' or 'CARTO_FILTER_RESOURCES'),false,state,category..'Pins') end
    end
    end
    register(pinType,'resources',20,16)
    if self.cartographyDualPins then register(surveyPinType,'surveys',32,28) end
    if self.cartographyProfessionPins then for _,key in ipairs(professions) do register(professionType(key),'resources',20,16,key) end end
    if self.cartographyDualPins and SecurePostHook and type(lib.SetEnabled)=='function' then
        -- Observe only our two registered types. Do not replace library methods
        -- or touch other addons' filters. SetEnabled is also used by gamepad UI.
        SecurePostHook(lib,'SetEnabled',function(_,kind,value)
            if self.cartographySettingAllPins then return end
            local category
            if kind==pinType or _G[pinType] and kind==_G[pinType] then category='resources'
            elseif kind==surveyPinType or _G[surveyPinType] and kind==_G[surveyPinType] then category='surveys' end
            if category then self:SetCartographyMapFilter(category,value~=false and value~=nil and value~=0)
            elseif self.cartographyProfessionPins then
                for _,key in ipairs(professions) do
                    local name=professionType(key)
                    if kind==name or _G[name] and kind==_G[name] then self:SetCartographyProfessionFilter(key,value~=false and value~=nil and value~=0);break end
                end
            end
        end)
    end
end
local record=A.RecordCartography
function A:RecordCartography(...)
    local changed=record(self,...)
    if changed then self:QueueCartographyPins() end
    return changed
end
local selectionChanged=A.SelectionChanged
function A:SelectionChanged(...)
    local result=selectionChanged(self,...)
    self:QueueCartographyPins()
    return result
end
local initialize=A.Initialize
function A:Initialize()
    initialize(self)
    self:InitializeCartographyPins()
end
local refresh=A.RefreshMainSettings
function A:RefreshMainSettings()
    refresh(self)
    if self.mainSettings.cartographyPins then
        self.mainSettings.cartographyPins:SetText(self:T('CARTO_MAP_PINS')..': '..self:T(self:CartographyState().pins~=false and 'ON' or 'OFF'))
    end
end
