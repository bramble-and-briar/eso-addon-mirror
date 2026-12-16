-- Compact, read-only material information for our rows and native bag tooltips.
local A=ALTHarvestItems
function A:MaterialAreaTotals(id)
    local state=self:CartographyState(); local world=state.worlds[GetWorldName()] or {}
    local language=self:ClientLanguage()
    local cache=self.materialAreaCache
    if not cache or cache.world~=world or cache.language~=language then
        cache={world=world,language=language,items={}}; self.materialAreaCache=cache
        for zone,cells in pairs(world) do
            local name=GetZoneNameById and GetZoneNameById(zone)
            if name and name~='' then
                name=zo_strformat('<<C:1>>',name)
                for _,cell in pairs(self:CartographySourceViews(cells)) do
                    if cell.source=='world' then
                        for itemId,count in pairs(cell.items) do
                            local zones=cache.items[itemId] or {}; cache.items[itemId]=zones
                            zones[zone]=zones[zone] or {zone=zone,name=name,count=0}
                            zones[zone].count=zones[zone].count+count
                        end
                    end
                end
            end
        end
    end
    local result={}
    for _,entry in pairs(cache.items[id] or {}) do if entry.count>0 then result[#result+1]=entry end end
    table.sort(result,function(a,b)
        if a.count~=b.count then return a.count>b.count end
        if a.name~=b.name then return a.name<b.name end
        return a.zone<b.zone
    end)
    return {result[1],result[2]}
end
function A:CompactMaterialOrigin(id)
    local entries=self.SourceData and self.SourceData.items[id]
    if not entries then
        local kind=GetItemLinkItemType(self.Link(id))
        for suffix,list in pairs(self.SourceData and self.SourceData.typeSources or {}) do
            if _G['ITEMTYPE_'..suffix]==kind then entries=list; break end
        end
    end
    local names,seen={},{}
    for _,entry in ipairs(entries or {}) do
        local label=self.sourceLabels[entry.kind]
        if label and not seen[label] then
            names[#names+1]=self:T(label); seen[label]=true
            if #names==2 then break end
        end
    end
    if #names==0 then
        local item=self.db.catalog[id]
        for _,kind in ipairs({'creature','normal','world'}) do
            if item and item.observed and item.observed[kind] then
                local label=self.sourceLabels[kind]
                if label then names[#names+1]=self:T('INFO_OBSERVED_SOURCE')..' '..self:T(label) end
                if #names>=2 then break end
            end
        end
    end
    return #names>0 and table.concat(names,', ') or self:T('CARTO_SOURCE_UNKNOWN')
end
function A:MaterialInfoLines(id)
    id=self.ValidId(id); if not id then return end
    local native=GetItemLinkItemType(self.Link(id))
    local item=self.db.catalog[id]
    if not self:CategoryFor(id,native) and not (item and item.category) and not (self.SourceData and self.SourceData.items[id]) then return end
    local price,source=self:Price(id)
    local selected=item and self:IsEnabled(id)
    local filter=item and self:T(selected and 'INFO_FILTER_ACTIVE' or 'INFO_FILTER_INACTIVE') or self:T('INFO_FILTER_UNLISTED')
    local lines={
        self:T(self.db.options.guildTrader and 'INFO_UNIT_NET' or 'INFO_UNIT_PRICE')..': '..(price~=nil and self.UnitGold(price) or self:T('CARTO_SOURCE_UNKNOWN')),
        self:T('INFO_PRICE_SOURCE')..': '..(source or self:T('CARTO_SOURCE_UNKNOWN')),
        self:T('INFO_ORIGIN')..': '..self:CompactMaterialOrigin(id),
        self:T('INFO_FILTER')..': '..filter,
    }
    local best=self:BestFarmArea(id)
    if best then
        lines[#lines+1]=self:T('FARM_BEST_AREA')
        lines[#lines+1]=self:FarmSampleText(best,string.format(self:T('FARM_RATE_LINE'),best.name,best.rate,self.Time(best.seconds))..' · '..self:T(best.ready and 'DIARY_READY' or 'DIARY_PROVISIONAL'))
    else lines[#lines+1]=self:T('FARM_RATE_PENDING') end
    return lines
end
function A:AppendMaterialInfo(tooltip,id)
    if not self.db or not tooltip or not tooltip.AddLine then return end
    local lines=self:MaterialInfoLines(id); if not lines then return end
    if tooltip.althiMaterialInfoId==id then return end
    tooltip.althiMaterialInfoId=id
    tooltip:AddLine(self:T('INFO_TITLE'),'ZoFontWinH4',1,0.82,0.15,CENTER,MODIFY_TEXT_TYPE_NONE,TEXT_ALIGN_CENTER,true)
    tooltip:AddLine('|t280:2:EsoUI/Art/Miscellaneous/horizontalDivider.dds|t','ZoFontGameSmall')
    for _,line in ipairs(lines) do
        tooltip:AddLine(line,'ZoFontGameSmall',1,1,1,LEFT,MODIFY_TEXT_TYPE_NONE,TEXT_ALIGN_LEFT,true)
    end
end
function A:MaterialTooltip(control,id)
    if not self:MaterialInfoLines(id) then return end
    InitializeTooltip(ItemTooltip,control,TOPRIGHT,0,0,TOPLEFT)
    ItemTooltip.althiMaterialInfoId=nil
    ItemTooltip:SetLink(self.Link(id))
    self:AppendMaterialInfo(ItemTooltip,id)
end
function A:InitializeMaterialInfo()
    if self.materialInfoHooks or not ZO_PostHook or not ZO_PreHook then return end
    local function install(tooltip,method,link)
        if not tooltip or type(tooltip[method])~='function' then return end
        ZO_PreHook(tooltip,method,function(control)
            control.althiMaterialInfoId=nil;control.althiSaleInfoKey=nil;return false
        end)
        -- Native TooltipControls are userdata; SecurePostHook's table overload
        -- cannot accept them. ESO's Lua helper supports their method access.
        ZO_PostHook(tooltip,method,function(control,...)
            local itemLink=link(...)
            local id=itemLink and GetItemLinkItemId(itemLink)
            if id and id>0 then
                self:AppendMaterialInfo(control,id)
                self:AppendInventorySaleInfo(control,itemLink)
            end
        end)
    end
    install(ItemTooltip,'SetBagItem',function(bag,slot) return GetItemLink(bag,slot,LINK_STYLE_DEFAULT) end)
    install(ItemTooltip,'SetLink',function(link) return link end)
    install(PopupTooltip,'SetLink',function(link) return link end)
    self.materialInfoHooks=true
end
local record=A.RecordCartography
function A:RecordCartography(...)
    local changed=record(self,...)
    if changed then self.materialAreaCache=nil end
    return changed
end
local stock=A.UpdateSurveyStock
function A:UpdateSurveyStock(...)
    local result=stock(self,...); self.materialAreaCache=nil; return result
end
local learn=A.LearnCartographySurveyName
function A:LearnCartographySurveyName(...)
    local result=learn(self,...); self.materialAreaCache=nil; return result
end
local initialize=A.Initialize
function A:Initialize()
    initialize(self); self.materialAreaCache=nil; self:InitializeMaterialInfo()
end
