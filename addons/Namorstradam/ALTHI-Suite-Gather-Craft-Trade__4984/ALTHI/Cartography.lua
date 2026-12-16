-- Private, event-driven observations. Player coordinates are NOT node centers.
local A=ALTHarvestItems
function A:CartographyState()
    if not self.db.cartography then
        self.db.cartography={schema=1,enabled=true,worlds={}}
    end
    return self.db.cartography
end
function A:SetCartographyEnabled(value)
    self:CartographyState().enabled=value==true
    self.cartographyAttempt=nil
    if self.mainSettings then self:RefreshMainSettings() end
end
function A:CartographySummary()
    local state=self:CartographyState(); local visits,cells,items=0,0,0
    for _,world in pairs(state.worlds) do
        for _,zone in pairs(world) do
            for _,cell in pairs(zone) do
                cells=cells+1; visits=visits+cell.visits
                for _,count in pairs(cell.items) do items=items+count end
            end
        end
    end
    self:Say(string.format(self:T('CARTO_SUMMARY'),visits,cells,items))
end
function A:CaptureCartography()
    if not self.db or not (self:CartographyState().enabled or self.surveyValueRun or self.SurveyValueAutomatic and self:SurveyValueAutomatic()) then return end
    if self.refiningPending or self.filletObservation then return end
    if self.transferUntil and self.Now()<self.transferUntil then return end
    if self.cartographyAttempt then return end
    local interaction=GetInteractionType()
    local trapName,trapType
    if interaction==INTERACTION_LOOT then trapName,trapType=GetLootTargetInfo() end
    local trap=interaction==INTERACTION_LOOT and trapType==INTERACT_TARGET_TYPE_OBJECT and self:IsCartographySurveyTrap(trapName)
    if interaction~=INTERACTION_HARVEST and not trap then return end
    if not GetUnitRawWorldPosition then return end
    local zone,x,y,z=GetUnitRawWorldPosition('player')
    if not zone or zone<=0 or type(x)~='number' or type(y)~='number' or type(z)~='number' then return end
    if x~=x or y~=y or z~=z or math.abs(x)==math.huge or math.abs(y)==math.huge or math.abs(z)==math.huge then return end
    local _,name=GetGameCameraInteractableActionInfo()
    self.cartographyAttempt={zone=zone,x=x,y=y,z=z,name=trap and trapName or name or '',at=self.Now(),source='unknown',trap=trap}
end
function A:RecordCartography(link,count,lootType,isSelf,itemId)
    self:CaptureCartography()
    local attempt=self.cartographyAttempt
    if not attempt or not (self:CartographyState().enabled or self.surveyValueRun or self.SurveyValueAutomatic and self:SurveyValueAutomatic()) or not isSelf or lootType~=LOOT_TYPE_ITEM then return end
    if type(count)~='number' or count<=0 or count==math.huge or count~=math.floor(count) then return end
    if attempt.closed and self.Now()>attempt.closed then return end
    if self.Now()-attempt.at>120 then return end
    if self.transferUntil and self.Now()<self.transferUntil then return end
    local interaction=GetInteractionType()
    if interaction~=INTERACTION_NONE and interaction~=INTERACTION_LOOT and interaction~=INTERACTION_HARVEST then return end
    local target,kind=GetLootTargetInfo()
    if kind==INTERACT_TARGET_TYPE_CLIENT_CHARACTER or kind==INTERACT_TARGET_TYPE_AOE_LOOT then return end
    if target and target~='' and attempt.name~='' and zo_strlower(target)~=zo_strlower(attempt.name) then return end
    local trap=attempt.trap and interaction==INTERACTION_LOOT and kind==INTERACT_TARGET_TYPE_OBJECT
        and target and self:IsCartographySurveyTrap(target) and zo_strlower(target)==zo_strlower(attempt.name)
    if not trap and not self:HarvestSource() then return end
    local id=self.ValidId(itemId) or self.ValidId(GetItemLinkItemId(link or ''))
    if not id then return end
    if self.ObserveSurveyValue then self:ObserveSurveyValue(attempt,id,count) end
    if not self:CartographyState().enabled then return end
    if attempt.surveyReportId then self:LearnCartographySurveyName(attempt.name,{[id]=count}) end
    local state=self:CartographyState(); local server=GetWorldName()
    state.worlds[server]=state.worlds[server] or {}; local world=state.worlds[server]
    world[attempt.zone]=world[attempt.zone] or {}; local zone=world[attempt.zone]
    -- A coordinate cell is only an approximate observation cluster, never a unique node claim.
    local key=math.floor(attempt.x/100)..':'..math.floor(attempt.y/100)..':'..math.floor(attempt.z/100)..':'..attempt.name
    local cell=zone[key]
    if not cell then
        cell={x=attempt.x,y=attempt.y,z=attempt.z,name=attempt.name,source='unknown',visits=0,items={},types={}}
        zone[key]=cell
    end
    if not cell.itemFinds then
        cell.itemFinds={}; cell.itemFindsUnknown={}
        for oldId in pairs(cell.items) do
            if cell.visits==1 then cell.itemFinds[oldId]=1
            elseif cell.visits>1 then cell.itemFinds[oldId]=1; cell.itemFindsUnknown[oldId]=true end
        end
    end
    if not attempt.recorded then
        cell.visits=cell.visits+1; cell.first=cell.first or GetTimeStamp(); attempt.recorded=true
    end
    attempt.cell=cell
    attempt.itemSeen=attempt.itemSeen or {}
    if not attempt.itemSeen[id] then
        cell.itemFinds[id]=(cell.itemFinds[id] or 0)+1; attempt.itemSeen[id]=true
    end
    attempt.items=attempt.items or {}; attempt.items[id]=(attempt.items[id] or 0)+count
    cell.sources=cell.sources or {}
    local source=attempt.surveyReportId and 'survey' or 'unknown'
    cell.sources[source]=cell.sources[source] or {visits=0,items={}}
    local bucket=cell.sources[source]
    if not attempt.bucket then bucket.visits=bucket.visits+1; attempt.bucket=source end
    bucket.items[id]=(bucket.items[id] or 0)+count
    cell.last=GetTimeStamp(); cell.items[id]=(cell.items[id] or 0)+count
    if attempt.surveyReportId and not attempt.surveyRecorded then
        cell.surveyVisits=(cell.surveyVisits or 0)+1; attempt.surveyRecorded=true
    end
    local item=self.db.catalog[id]
    if item and item.category then cell.types[item.category]=true end
    if GetItemLinkItemType then
        cell.itemTypes=cell.itemTypes or {}
        if not cell.itemTypes[id] then
            local nativeType,specialized=GetItemLinkItemType(self.Link(id))
            cell.itemTypes[id]={nativeType,specialized}
        end
    end
    return true
end
-- A report disappearing during harvesting is evidence for this interaction only.
-- Other visits with the same name/position are NOT automatically reclassified.
local stock=A.UpdateSurveyStock
function A:UpdateSurveyStock()
    local previous=self.surveyBackpack
    stock(self)
    local attempt=self.cartographyAttempt
    if not attempt or not previous then return end
    local interaction=GetInteractionType()
    local name,kind=GetLootTargetInfo()
    local trap=attempt.trap and interaction==INTERACTION_LOOT and kind==INTERACT_TARGET_TYPE_OBJECT
        and self:IsCartographySurveyTrap(name) and zo_strlower(name)==zo_strlower(attempt.name)
    if interaction~=INTERACTION_HARVEST and not trap then return end
    for id,count in pairs(previous) do
        if count>(self.surveyBackpack[id] or 0) then
            local craft,_,closed=self:DescribeSurvey(id)
            if craft and not closed then
                attempt.surveyReportId=id
                self:LearnCartographySurveyName(attempt.name,attempt.items)
                if attempt.recorded and attempt.bucket=='unknown' then
                    local cell=attempt.cell; local old=cell.sources.unknown
                    cell.sources.survey=cell.sources.survey or {visits=0,items={}}
                    local confirmed=cell.sources.survey
                    old.visits=old.visits-1; confirmed.visits=confirmed.visits+1
                    for itemId,n in pairs(attempt.items) do
                        old.items[itemId]=old.items[itemId]-n
                        confirmed.items[itemId]=(confirmed.items[itemId] or 0)+n
                    end
                    attempt.bucket='survey'; attempt.surveyRecorded=true
                    cell.surveyVisits=(cell.surveyVisits or 0)+1
                end
                return
            end
        end
    end
end
local poll=A.PollInteraction
function A:PollInteraction()
    local current=GetInteractionType()
    if self.cartographyAttempt and (self.cartographyAttempt.closed and self.Now()>self.cartographyAttempt.closed
        or current~=INTERACTION_HARVEST and current~=INTERACTION_LOOT and current~=INTERACTION_NONE) then
        self.cartographyAttempt=nil
    end
    self:CaptureCartography()
    poll(self)
end
local mark=A.MarkWorldNode
function A:MarkWorldNode()
    -- An explicit fresh interaction separates repeat visits, including the same position.
    self.cartographyAttempt=nil
    mark(self)
end
local close=A.LootClosed
function A:LootClosed()
    if self.cartographyAttempt then self.cartographyAttempt.closed=self.Now()+0.25 end
    close(self)
end
local block=A.BlockTransfer
function A:BlockTransfer()
    self.cartographyAttempt=nil
    block(self)
end
local clear=A.ClearHarvest
function A:ClearHarvest()
    local attempt=self.cartographyAttempt
    self.cartographyAttempt=nil
    clear(self)
    -- The general tracker may reject a trap as an ordinary container. Retain
    -- this exact, still-open resource-object interaction across its receipts.
    if attempt and attempt.trap and GetInteractionType()==INTERACTION_LOOT then
        local name,kind=GetLootTargetInfo()
        if kind==INTERACT_TARGET_TYPE_OBJECT and self:IsCartographySurveyTrap(name)
            and zo_strlower(name)==zo_strlower(attempt.name) and (not attempt.closed or self.Now()<=attempt.closed) then
            self.cartographyAttempt=attempt
        end
    end
end
local loot=A.Loot
function A:Loot(event,by,link,count,sound,lootType,isSelf,pickpocket,icon,itemId,...)
    self:RecordCartography(link,count,lootType,isSelf,itemId)
    return loot(self,event,by,link,count,sound,lootType,isSelf,pickpocket,icon,itemId,...)
end
local command=A.Command
function A:Command(text)
    if text:match('^%s*cartography%s*$') then self:CartographySummary(); return end
    return command(self,text)
end
local refresh=A.RefreshMainSettings
function A:RefreshMainSettings()
    refresh(self)
    if self.mainSettings.cartography then
        self.mainSettings.cartography:SetText(self:T('CARTO_ENABLE')..': '..self:T(self:CartographyState().enabled and 'ON' or 'OFF'))
    end
end
