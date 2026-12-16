-- Automatic six-interaction batches reuse only confirmed own survey receipts.
local A=ALTHarvestItems
local ticker='ALTHarvestItemsSurveyValueAuto'
local finish=A.ToggleSurveyValue
function A:SurveyValueAutomatic()
    return self.db.options.surveyValueAutomatic~=false
end
function A:DiscardAutoSurveyValue(notify)
    local run=self.surveyValueRun
    if run and run.automatic then
        for _,entry in ipairs(run.nodes) do entry.attempt.surveyAutoCommitted=true end
        self.surveyValueRun=nil
        if notify and #run.nodes>0 then self:Say(self:T('SVA_DISCARDED')) end
    end
    EVENT_MANAGER:UnregisterForUpdate(ticker)
end
function A:SetSurveyValueAutomatic(value)
    self.db.options.surveyValueAutomatic=value==true
    self:DiscardAutoSurveyValue(false)
    self.surveyValueRun=nil -- Explicit mode changes discard only the current draft.
    self:Say(self:T(value and 'SVA_ON' or 'SVA_OFF'))
    if self.surveyValueWindow then self:RefreshSurveyValueWindow() end
end
local function separated(run,entry,craft)
    local a,b=run.origin,entry.attempt
    if run.category~=craft or run.world~=GetWorldName() or a.zone~=b.zone then return true end
    if b.at-(run.lastAt or run.started)>300 then return true end
    -- Player positions are approximate. Never combine distant survey sites.
    local dx,dy,dz=a.x-b.x,a.y-b.y,a.z-b.z
    return dx*dx+dy*dy+dz*dz>10000*10000
end
function A:TryFinishAutoSurveyValue()
    local run=self.surveyValueRun
    if not run or not run.automatic or #run.nodes~=6 then return end
    local last=run.nodes[6].attempt
    if not last.closed or self.Now()<last.closed or self.Now()-(run.lastAt or 0)<0.5 then return end
    local pending=run.after
    finish(self)
    if self.surveyValueRun==run then return end
    for _,entry in ipairs(run.nodes) do entry.attempt.surveyAutoCommitted=true end
    EVENT_MANAGER:UnregisterForUpdate(ticker)
    self:Say(string.format(self:T('SVA_SAVED'),self:T(({alchemy='ALCHEMY',wood='WOODWORKING_47A0D9',metal='BLACKSMITHING',
        jewelry='JEWELRY',cloth='CLOTHING',runes='ENCHANTING'})[run.category])))
    if pending then self:AcceptAutoSurveyValue(pending) end
end
function A:AcceptAutoSurveyValue(entry)
    local attempt=entry.attempt
    if attempt.surveyAutoCommitted or not self:SurveyValueAutomatic() then return end
    local craft=self:SurveyValueCategory(attempt,entry.items)
    if not craft then return end
    local run=self.surveyValueRun
    if run and not run.automatic then return end
    if run and #run.nodes==6 and entry.run~=run then
        run.after=entry; self:TryFinishAutoSurveyValue(); return
    end
    if run and separated(run,entry,craft) then self:DiscardAutoSurveyValue(true); run=nil end
    if run and attempt.surveyReportId and not entry.included and run.reportAttempt and run.reportAttempt~=attempt then
        self:DiscardAutoSurveyValue(true); run=nil
    end
    if not run then
        run={automatic=true,world=GetWorldName(),origin=attempt,started=attempt.at,nodes={},items={}}
        self.surveyValueRun=run
        EVENT_MANAGER:RegisterForUpdate(ticker,250,function()
            local active=self.surveyValueRun
            if not active or not active.automatic then EVENT_MANAGER:UnregisterForUpdate(ticker); return end
            if self.Now()-(active.lastAt or active.started)>300 then self:DiscardAutoSurveyValue(true); return end
            self:TryFinishAutoSurveyValue()
        end)
    end
    if attempt.surveyReportId then run.reportAttempt=attempt end
    entry.run=run; run.pending=entry; run.lastAt=self.Now()
    self:RefreshSurveyValueEntry(entry)
end
local observe=A.ObserveSurveyValue
function A:ObserveSurveyValue(attempt,id,count)
    if not self:SurveyValueAutomatic() or self.surveyValueRun and not self.surveyValueRun.automatic then
        return observe(self,attempt,id,count)
    end
    if self.refiningPending or self.filletObservation or self.fishingActive
        or self.recentItemUseUntil and self.Now()<self.recentItemUseUntil then return end
    if attempt.surveyAutoCommitted then return end
    local entry=attempt.surveyAutoObservation
    if not entry then entry={attempt=attempt,items={}}; attempt.surveyAutoObservation=entry end
    entry.items[id]=(entry.items[id] or 0)+count
    self:AcceptAutoSurveyValue(entry)
end
local stock=A.UpdateSurveyStock
function A:UpdateSurveyStock(...)
    local result=stock(self,...)
    local attempt=self.cartographyAttempt
    local entry=attempt and attempt.surveyAutoObservation
    if entry then self:AcceptAutoSurveyValue(entry) end
    return result
end
function A:ToggleSurveyValue()
    self:EnsureSurveyCaptureOverview()
    if self:SurveyValueAutomatic() then self:RefreshSurveyValueWindow(); return end
    return finish(self)
end
local command=A.Command
function A:Command(text)
    local mode=text:match('^%s*surveyauto%s+(%a+)%s*$')
    if mode=='on' or mode=='off' then self:SetSurveyValueAutomatic(mode=='on'); return end
    return command(self,text)
end
local initialize=A.Initialize
function A:Initialize()
    initialize(self)
    EVENT_MANAGER:RegisterForEvent(ticker,EVENT_PLAYER_DEACTIVATED,function() self:DiscardAutoSurveyValue(true) end)
end
