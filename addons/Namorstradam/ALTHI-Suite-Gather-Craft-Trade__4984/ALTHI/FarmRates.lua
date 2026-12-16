-- Prospective, explicitly selected ordinary farming. No historical time guesses.
local A=ALTHarvestItems
local minimumSeconds,minimumGathers=1800,10
function A:FarmRateState()
    local state=self:CartographyState()
    state.farmRates=state.farmRates or {enabled=false,worlds={}}
    return state.farmRates
end
function A:FarmRateZone()
    if not self:FarmRateState().enabled or not self:CartographyState().enabled
        or self.farmRatesLoading or self.db.session.state~='running' or self.fishingActive or self.refiningPending
        or self.menuSuppressed or self.InventoryOpen and self:InventoryOpen() then return end
    local interaction=GetInteractionType()
    if interaction~=INTERACTION_NONE and interaction~=INTERACTION_HARVEST and interaction~=INTERACTION_LOOT then return end
    local index=GetUnitZoneIndex and GetUnitZoneIndex('player')
    local zone=index and index>0 and GetZoneId and GetZoneId(index)
    if zone and zone>0 then return zone,GetWorldName() end
end
function A:FarmRateEntry(world,zone)
    local worlds=self:FarmRateState().worlds
    worlds[world]=worlds[world] or {}
    local zones=worlds[world]
    zones[zone]=zones[zone] or {seconds=0,gathers=0,items={}}
    return zones[zone]
end
function A:ResetFarmRateCursor()
    local zone,world=self:FarmRateZone()
    self.farmRateCursor=zone and {zone=zone,world=world,at=self.Now()} or nil
end
local accrue=A.AccrueTime
function A:AccrueTime()
    accrue(self)
    local previous=self.farmRateCursor
    local zone,world=self:FarmRateZone(); local now=self.Now()
    if previous and previous.zone==zone and previous.world==world then
        local delta=math.max(0,now-previous.at)
        if delta>0 then
            local entry=self:FarmRateEntry(world,zone); entry.seconds=entry.seconds+delta
        end
    end
    -- Drop the crossing interval on a zone/context change rather than guess its split.
    self.farmRateCursor=zone and {zone=zone,world=world,at=now} or nil
end
function A:SetNormalFarmMode(enabled)
    self:AccrueTime()
    self:FarmRateState().enabled=enabled==true
    self.farmRateGeneration=(self.farmRateGeneration or 0)+1
    self:ResetFarmRateCursor()
    self:Say(self:T('FARM_MODE')..': '..self:T(enabled and 'ON' or 'OFF'))
    if self.mainSettings then self:RefreshMainSettings() end
end
for _,method in ipairs({'Play','Pause','ResetSession'}) do
    local original=A[method]
    A[method]=function(self,...)
        local result=original(self,...); self:ResetFarmRateCursor(); return result
    end
end
local capture=A.CaptureCartography
function A:CaptureCartography()
    capture(self)
    local attempt=self.cartographyAttempt
    if attempt and attempt.farmRateGeneration==nil then
        attempt.farmRateGeneration=self.farmRateGeneration or 0
        attempt.farmRateEnabled=self:FarmRateState().enabled==true
    end
end
function A:RejectSurveyFarmRate(attempt)
    if attempt.farmRateEntry then
        local entry=attempt.farmRateEntry
        for id,n in pairs(attempt.farmRateCredited or {}) do entry.items[id]=math.max(0,(entry.items[id] or 0)-n) end
        entry.gathers=math.max(0,entry.gathers-1)
        attempt.farmRateEntry=nil; attempt.farmRateCredited=nil
    end
    if self:FarmRateState().enabled then
        self:SetNormalFarmMode(false)
        self:Say(self:T('FARM_SURVEY_STOP'))
    end
end
local loot=A.Loot
function A:Loot(...)
    local receipt=self.farmRateReceiptSerial or 0
    local result=loot(self,...)
    if receipt==(self.farmRateReceiptSerial or 0) then return result end
    local attempt=self.cartographyAttempt
    if not attempt or not attempt.recorded then return result end
    local source=attempt.surveyReportId and 'survey' or self:CartographyNameSource(attempt.name,attempt.items or {})
    if source=='survey' then self:RejectSurveyFarmRate(attempt); return result end
    if source~='world' or not attempt.farmRateEnabled or attempt.farmRateGeneration~=(self.farmRateGeneration or 0) then return result end
    local zone,world=self:FarmRateZone()
    if zone~=attempt.zone then return result end
    self:AccrueTime()
    local entry=self:FarmRateEntry(world,zone)
    if not attempt.farmRateEntry then entry.gathers=entry.gathers+1; attempt.farmRateEntry=entry end
    attempt.farmRateCredited=attempt.farmRateCredited or {}
    for id,n in pairs(attempt.items) do
        local previous=attempt.farmRateCredited[id] or 0
        if n>previous then entry.items[id]=(entry.items[id] or 0)+n-previous; attempt.farmRateCredited[id]=n end
    end
    return result
end
local record=A.RecordCartography
function A:RecordCartography(...)
    local changed=record(self,...)
    if changed then self.farmRateReceiptSerial=(self.farmRateReceiptSerial or 0)+1 end
    return changed
end
local stock=A.UpdateSurveyStock
function A:UpdateSurveyStock(...)
    local result=stock(self,...)
    local attempt=self.cartographyAttempt
    if attempt and attempt.surveyReportId then self:RejectSurveyFarmRate(attempt) end
    return result
end
function A:BestFarmArea(id)
    self:AccrueTime()
    local best
    for zone,entry in pairs(self:FarmRateState().worlds[GetWorldName()] or {}) do
        local count=entry.items[id] or 0
        if entry.seconds>=minimumSeconds and entry.gathers>=minimumGathers and count>0 then
            local rate=count*3600/entry.seconds
            if not best or rate>best.rate or rate==best.rate and entry.seconds>best.seconds
                or rate==best.rate and entry.seconds==best.seconds and zone<best.zone then
                local name=GetZoneNameById and GetZoneNameById(zone)
                if name and name~='' then best={zone=zone,name=zo_strformat('<<C:1>>',name),rate=rate,seconds=entry.seconds} end
            end
        end
    end
    return best
end
local command=A.Command
function A:Command(text)
    local mode=text:match('^%s*farm%s*(.-)%s*$')
    if mode~=nil then
        if mode=='' then self:SetNormalFarmMode(not self:FarmRateState().enabled)
        elseif mode=='on' then self:SetNormalFarmMode(true)
        elseif mode=='off' then self:SetNormalFarmMode(false)
        else self:Say(self:T('FARM_HELP')) end
        return
    end
    return command(self,text)
end
local refresh=A.RefreshMainSettings
function A:RefreshMainSettings()
    refresh(self)
    if self.mainSettings.farmMode then
        self.mainSettings.farmMode:SetText(self:T('FARM_MODE')..': '..self:T(self:FarmRateState().enabled and 'ON' or 'OFF'))
    end
end
local initialize=A.Initialize
function A:Initialize()
    self.farmRateCursor=nil; self.farmRateGeneration=0; self.farmRatesLoading=true
    initialize(self)
    self.farmRatesLoading=nil; self:ResetFarmRateCursor()
    EVENT_MANAGER:RegisterForEvent('ALTHarvestItemsFarmRateExit',EVENT_PLAYER_DEACTIVATED,function()
        self:AccrueTime()
        self.farmRateCursor=nil; self.farmRatesLoading=true
    end)
    EVENT_MANAGER:RegisterForEvent('ALTHarvestItemsFarmRateEnter',EVENT_PLAYER_ACTIVATED,function()
        self.farmRatesLoading=nil; self:ResetFarmRateCursor()
    end)
end
