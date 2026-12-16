-- Prospective area yields for already-validated creature/world loot.
-- This extends statistics only; never create creature/insect map pins.
local A=ALTHarvestItems
function A:ExtendedFarmEntry(entry)
    entry.extended=entry.extended or {seconds=0,gathers=0,items={}}
    return entry.extended
end
local accrue=A.AccrueTime
function A:AccrueTime()
    local cursor=self.farmRateCursor
    local zones=cursor and self:FarmRateState().worlds[cursor.world]
    local entry=zones and zones[cursor.zone]
    local before=entry and entry.seconds or 0
    accrue(self)
    entry=zones and zones[cursor.zone]
    if not entry and cursor then
        zones=self:FarmRateState().worlds[cursor.world]; entry=zones and zones[cursor.zone]
    end
    if entry and entry.seconds>before then
        local measured=self:ExtendedFarmEntry(entry)
        measured.seconds=measured.seconds+entry.seconds-before
    end
end
local source=A.RecordSource
function A:RecordSource(id,kind,target)
    source(self,id,kind,target)
    local receipt=self.extraFarmReceipt
    if receipt and (kind=='creature' or kind=='world' or kind=='normal') and self.db.catalog[id] then
        receipt.id,receipt.kind,receipt.target=id,kind,target
    end
end
local mark=A.MarkWorldNode
function A:MarkWorldNode(...)
    self.extraFarmVisit=nil
    return mark(self,...)
end
local opened=A.LootOpened
function A:LootOpened(...)
    self.extraFarmVisit=nil
    return opened(self,...)
end
local closed=A.LootClosed
function A:LootClosed(...)
    local result=closed(self,...)
    if self.extraFarmVisit then self.extraFarmVisit.untilTime=self.Now()+0.25 end
    return result
end
local loot=A.Loot
function A:Loot(event,who,link,count,sound,kind,isSelf,...)
    -- Let the existing provenance pipeline validate actual interaction/loot.
    local blocked=self.refiningPending or self.filletObservation or self.fishingActive
        or self.transferUntil and self.Now()<self.transferUntil
        or self.recentItemUseUntil and self.Now()<self.recentItemUseUntil
    local enabled=self:FarmRateState().enabled
    if blocked or not enabled or not isSelf or kind~=LOOT_TYPE_ITEM or type(count)~='number'
        or count<=0 or count~=math.floor(count) or count==math.huge then
        return loot(self,event,who,link,count,sound,kind,isSelf,...)
    end
    local zone,world=self:FarmRateZone()
    local generation=self.farmRateGeneration or 0
    local serial=self.farmRateReceiptSerial or 0
    local prior=self.extraFarmReceipt
    local receipt={}; self.extraFarmReceipt=receipt
    local result=loot(self,event,who,link,count,sound,kind,isSelf,...)
    self.extraFarmReceipt=prior
    if blocked or not enabled or not isSelf or kind~=LOOT_TYPE_ITEM or type(count)~='number'
        or count<=0 or count~=math.floor(count) or count==math.huge or not receipt.id then return result end
    if self.farmRatesLoading or self.refiningPending or self.filletObservation or self.fishingActive
        or self.transferUntil and self.Now()<self.transferUntil
        or self.recentItemUseUntil and self.Now()<self.recentItemUseUntil then return result end
    local afterZone,afterWorld=self:FarmRateZone()
    if not zone then zone,world=afterZone,afterWorld end -- accepted first loot can start the session
    if not zone or zone~=afterZone or world~=afterWorld or generation~=(self.farmRateGeneration or 0) then return result end
    local attempt=self.cartographyAttempt
    if attempt and attempt.surveyReportId then return result end
    local ordinary=serial~=(self.farmRateReceiptSerial or 0) and attempt and attempt.farmRateEntry
    local id=receipt.id
    if receipt.kind=='normal' and not ordinary then return result end
    self:AccrueTime()
    local entry=self:FarmRateEntry(world,zone)
    local extended=self:ExtendedFarmEntry(entry)
    extended.items[id]=(extended.items[id] or 0)+count
    -- This point is reached only for accepted ordinary/world/creature receipts.
    if self.DiaryRecordingFind then self:DiaryRecordingFind() end
    if ordinary then
        if attempt.extendedFarmEntry~=extended then extended.gathers=extended.gathers+1; attempt.extendedFarmEntry=extended end
        attempt.extendedFarmCredited=attempt.extendedFarmCredited or {}
        attempt.extendedFarmCredited[id]=(attempt.extendedFarmCredited[id] or 0)+count
        return result
    end
    entry.items[id]=(entry.items[id] or 0)+count
    entry.extraItems=entry.extraItems or {}; entry.extraItems[id]=(entry.extraItems[id] or 0)+count
    -- Group receipts by actual loot/interaction context, not item stacks.
    local now=self.Now()
    local context
    for _,field in ipairs({'observedLoot','interactionAttempt','creatureAttempt','containerLoot'}) do
        local candidate=self[field]
        if candidate and candidate.untilTime and candidate.untilTime>=now then context=candidate; break end
    end
    if not context then
        local visit=self.extraFarmVisit
        if not visit or visit.untilTime<now or visit.target~=receipt.target or visit.zone~=zone then
            visit={target=receipt.target,zone=zone,untilTime=now+1.5}; self.extraFarmVisit=visit
        end
        context=visit
    end
    if context.extraFarmEntry~=entry then
        entry.gathers=entry.gathers+1; context.extraFarmEntry=entry
        extended.gathers=extended.gathers+1
    end
    return result
end

-- Shared ordered samples for the compact tooltip and the diary.
function A:FarmAreaSamples(id,includeProvisional)
    self:AccrueTime()
    local zones=self:FarmRateState().worlds[GetWorldName()] or {}
    local ids=type(id)=='table' and id or {id}
    local needsExtended=false
    for _,entry in pairs(zones) do
        for _,itemId in ipairs(ids) do
            if entry.extraItems and (entry.extraItems[itemId] or 0)>0 then needsExtended=true; break end
        end
        if needsExtended then break end
    end
    local result={}
    for zone,entry in pairs(zones) do
        local measured=needsExtended and entry.extended or entry
        if needsExtended and not entry.extended then measured=nil end
        local count=0
        if measured then for _,itemId in ipairs(ids) do count=count+(measured.items[itemId] or 0) end end
        if measured and measured.seconds>0 and measured.gathers>0 and count>0
            and (includeProvisional or measured.seconds>=1800 and measured.gathers>=10) then
            local name=GetZoneNameById and GetZoneNameById(zone)
            if name and name~='' then result[#result+1]={zone=zone,name=zo_strformat('<<C:1>>',name),
                rate=count*3600/measured.seconds,seconds=measured.seconds,count=count,gathers=measured.gathers,
                ready=measured.seconds>=1800 and measured.gathers>=10} end
        end
    end
    table.sort(result,function(a,b)
        if a.ready~=b.ready then return a.ready end
        if a.rate~=b.rate then return a.rate>b.rate end
        if a.seconds~=b.seconds then return a.seconds>b.seconds end
        return a.zone<b.zone
    end)
    return result
end
function A:BestFarmArea(id)
    return self:FarmAreaSamples(id,true)[1]
end

local reject=A.RejectSurveyFarmRate
function A:RejectSurveyFarmRate(attempt)
    local measured=attempt.extendedFarmEntry
    if measured then
        for id,count in pairs(attempt.extendedFarmCredited or {}) do
            measured.items[id]=math.max(0,(measured.items[id] or 0)-count)
        end
        measured.gathers=math.max(0,measured.gathers-1)
        attempt.extendedFarmEntry=nil; attempt.extendedFarmCredited=nil
    end
    return reject(self,attempt)
end
