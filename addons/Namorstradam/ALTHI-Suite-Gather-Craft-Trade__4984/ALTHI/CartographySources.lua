-- Source classification uses interaction names, never yield or mere proximity.
-- Unknown is a real third state, not a synonym for an ordinary world node.
local A=ALTHarvestItems
local function clean(name)
    return zo_strlower((name or ''):gsub('%^.*',''):gsub('^[ \t\r\n]+',''):gsub('[ \t\r\n]+$',''))
end
local expected={alchemy='REAGENT',cloth='CLOTHIER_RAW_MATERIAL',wood='WOODWORKING_RAW_MATERIAL',
    metal='BLACKSMITHING_RAW_MATERIAL',jewelry='JEWELRYCRAFTING_RAW_MATERIAL'}
function A:IsCartographySurveyTrap(name)
    local node=clean(name)
    return node=='kürschnerfalle' or node=="furrier's trap" or node=='furrier’s trap'
end
function A:CartographyNameSource(name,items)
    local node=clean(name)
    if node=='' then return 'unknown' end
    local learned=self:CartographyState().surveyNodeNames
    if learned and learned[node] then return 'survey' end
    for id in pairs(items) do
        local native=GetItemLinkItemType(self.Link(id))
        local category=self:CategoryFor(id,native)
        local resource=expected[category] and native==_G['ITEMTYPE_'..expected[category]]
        local rune=category=='runes' and (native==ITEMTYPE_ENCHANTING_RUNE_ASPECT
            or native==ITEMTYPE_ENCHANTING_RUNE_ESSENCE or native==ITEMTYPE_ENCHANTING_RUNE_POTENCY)
        if resource or rune then
            if category=='cloth' and self:IsCartographySurveyTrap(node) then return 'survey' end
            if (category=='alchemy' or category=='cloth') and
                (node:match('^buschige[rnms]? ') or node:match('^lush ')) then return 'survey' end
            if (category=='metal' or category=='jewelry') and node:match('^rich ') then return 'survey' end
            if category=='wood' and node:match('^pristine ') then return 'survey' end
            if rune and node=='protean runestone' then return 'survey' end
            -- Only exact native names establish ordinary nodes, not absence of a prefix.
            if resource and node==clean(GetItemLinkName(self.Link(id))) then return 'world' end
            if category=='jewelry' then
                -- Native dust item names differ from the seam interaction name.
                -- Require the matching raw dust in this very receipt group.
                local dust=clean(GetItemLinkName(self.Link(id)))
                local german=dust:match('^(.+)staub$')
                local english=dust:match('^(.+) dust$')
                if german and node==german..'flöz' or english and node==english..' seam' then return 'world' end
            end
            if category=='cloth' then
                -- Plant interaction names omit the raw-material prefix.
                -- Keep an exact base-name match; arbitrary cloth loot is not a node.
                local raw=clean(GetItemLinkName(self.Link(id)))
                local base=raw:match('^rohe[rnms]? (.+)$') or raw:match('^raw (.+)$')
                if base and node==base then return 'world' end
            end
            if category=='wood' then
                local raw=clean(GetItemLinkName(self.Link(id)))
                local german=raw:match('^unbearbeitete[rnms]? (.+)$')
                local english=raw:match('^rough (.+)$')
                if german and node==german or english and node==english..' wood' then return 'world' end
            end
            if rune and (node=='runestone' or node=='runenstein') then return 'world' end
        end
    end
    return 'unknown'
end
function A:LearnCartographySurveyName(name,items)
    local node=clean(name); if node=='' then return end
    -- A consumption event identifies its visit, but must not globally turn an
    -- ordinary node name into a survey name if the observations contradict it.
    if not items or not next(items) or self:CartographyNameSource(name,items)=='world' then return end
    -- Wait for a primary resource receipt; a bycatch arriving first is not
    -- sufficient to validate a learned node-name rule.
    local primary=false
    for id in pairs(items) do
        local native=GetItemLinkItemType(self.Link(id)); local category=self:CategoryFor(id,native)
        if expected[category] and native==_G['ITEMTYPE_'..expected[category]] or category=='runes' then primary=true; break end
    end
    if not primary then return end
    local state=self:CartographyState()
    state.surveyNodeNames=state.surveyNodeNames or {}
    if state.surveyNodeNames[node] then return end
    state.surveyNodeNames[node]=true
    if self.QueueCartographyPins then self:QueueCartographyPins() end
end
function A:CartographySourceViews(cells)
    local result={}
    for key,cell in pairs(cells) do
        local remaining={}; for id,n in pairs(cell.items) do remaining[id]=n end
        local visits=cell.visits
        local function view(source,items,count,split)
            if count<=0 then return end
            local existing=result[key..':'..source]
            if existing then
                existing.visits=existing.visits+count
                for id,n in pairs(items) do existing.items[id]=(existing.items[id] or 0)+n end
                existing.itemFinds=nil; existing.itemFindsUnknown=nil
                return
            end
            local copy={}; for field,value in pairs(cell) do copy[field]=value end
            copy.source=source; copy.items={}; copy.visits=count
            for id,n in pairs(items) do copy.items[id]=n end
            if split then copy.itemFinds=nil; copy.itemFindsUnknown=nil end
            result[key..':'..source]=copy
        end
        -- Existing observed-consumption buckets can separate a mixed historical cell.
        local bucket=cell.sources and cell.sources.survey
        if bucket and bucket.visits and bucket.visits>0 and bucket.visits<=visits then
            local valid=true
            for id,n in pairs(bucket.items) do if n<0 or n>(remaining[id] or 0) then valid=false end end
            if bucket.visits==visits then
                for id,n in pairs(remaining) do if n~=(bucket.items[id] or 0) then valid=false end end
            end
            if valid then
                view('survey',bucket.items,bucket.visits,bucket.visits~=cell.visits)
                visits=visits-bucket.visits
                for id,n in pairs(bucket.items) do remaining[id]=(remaining[id] or 0)-n end
            end
        elseif cell.surveyVisits==cell.visits and cell.visits>0 then
            view('survey',cell.items,cell.visits,false); visits=0
        end
        if visits>0 then
            local items={}; for id,n in pairs(remaining) do if n>0 then items[id]=n end end
            local source=self:CartographyNameSource(cell.name,items)
            -- A legacy mixed cell without exact buckets must not be called ordinary.
            if source=='world' and (cell.surveyVisits or 0)>0 then source='unknown' end
            view(source,items,visits,visits~=cell.visits)
        end
    end
    return result
end
