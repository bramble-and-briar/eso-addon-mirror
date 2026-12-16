-- Manually bounded six-node survey samples; reuse validated cartography receipts.
local A=ALTHarvestItems
local crafts={alchemy='ALCHEMY',wood='WOODWORKING_47A0D9',metal='BLACKSMITHING',
    jewelry='JEWELRY',cloth='CLOTHING',runes='ENCHANTING'}
local raw={alchemy='REAGENT',wood='WOODWORKING_RAW_MATERIAL',metal='BLACKSMITHING_RAW_MATERIAL',
    jewelry='JEWELRYCRAFTING_RAW_MATERIAL',cloth='CLOTHIER_RAW_MATERIAL'}
function A:SurveyValueHistory()
    self.db.surveyValues=self.db.surveyValues or {worlds={}}
    local worlds=self.db.surveyValues.worlds; local world=GetWorldName()
    worlds[world]=worlds[world] or {}
    return worlds[world]
end
function A:SurveyValueCategory(attempt,items)
    if attempt.surveyReportId then
        local craft=self:DescribeSurvey(attempt.surveyReportId)
        if crafts[craft] then return craft end
    end
    if self:CartographyNameSource(attempt.name,items)~='survey' then return end
    for id in pairs(items) do
        local native=GetItemLinkItemType(self.Link(id)); local craft=self:CategoryFor(id,native)
        if raw[craft] and native==_G['ITEMTYPE_'..raw[craft]] then return craft end
        if craft=='runes' and (native==ITEMTYPE_ENCHANTING_RUNE_ASPECT
            or native==ITEMTYPE_ENCHANTING_RUNE_ESSENCE or native==ITEMTYPE_ENCHANTING_RUNE_POTENCY) then return craft end
    end
end
function A:SurveyValueTotals(items)
    local total,missing,prices,sources=0,0,{},{}
    for id,n in pairs(items) do
        local price,source=self:GrossPrice(id)
        if type(price)=='number' and price==price and price>=0 and price<math.huge then
            prices[id]=price; sources[id]=source; total=total+n*price
        else missing=missing+1 end
    end
    return total,missing,prices,sources
end
function A:SurveyValueSummary(craft)
    local result={count=0,valued=0,total=0}
    local state=self.db.surveyValues
    local world=state and state.worlds[GetWorldName()]
    for _,entry in ipairs(world and world[craft] or {}) do
        result.count=result.count+1
        if entry.complete then
            result.valued=result.valued+1; result.total=result.total+entry.value
            result.low=math.min(result.low or entry.value,entry.value)
            result.high=math.max(result.high or entry.value,entry.value)
        end
    end
    if result.valued>0 then result.average=result.total/result.valued end
    return result
end
function A:SurveyPanelSummary(craft)
    local s=self:SurveyValueSummary(craft)
    return string.format(self:T('SV_PANEL_SUMMARY'),s.count,s.valued,
        s.average and self.Gold(self:DisplayMaterialValue(s.average)) or '—',s.low and self.Gold(self:DisplayMaterialValue(s.low)) or '—',s.high and self.Gold(self:DisplayMaterialValue(s.high)) or '—')..' · '..self:PriceFeeLabel()
end
function A:RefreshSurveyValueEntry(entry)
    local run=self.surveyValueRun
    if not run or entry.run~=run then return end
    local craft=self:SurveyValueCategory(entry.attempt,entry.items)
    if not craft then return end
    if run.category and craft~=run.category then
        if not entry.warned then self:Say(self:T('SV_WRONG_CATEGORY')); entry.warned=true end
        return
    end
    if not entry.included then
        if #run.nodes>=6 then return end
        run.category=craft; entry.included=true; run.nodes[#run.nodes+1]=entry
    end
    run.items={}
    for _,node in ipairs(run.nodes) do
        for id,n in pairs(node.items) do run.items[id]=(run.items[id] or 0)+n end
    end
    self:RefreshSurveyValueWindow()
end
function A:ObserveSurveyValue(attempt,id,count)
    local run=self.surveyValueRun
    if not run or attempt==run.initialAttempt or attempt.at<run.started then return end
    if self.refiningPending or self.filletObservation or self.fishingActive
        or self.recentItemUseUntil and self.Now()<self.recentItemUseUntil then return end
    if GetWorldName()~=run.world then return end
    local entry=attempt.surveyValueObservation
    if not entry or entry.run~=run then
        entry={run=run,attempt=attempt,items={}}; attempt.surveyValueObservation=entry
    end
    -- Keep at most six accepted nodes and the current pending interaction.
    run.pending=entry; entry.items[id]=(entry.items[id] or 0)+count
    run.lastAt=self.Now()
    self:RefreshSurveyValueEntry(entry)
end
function A:RefreshSurveyValueWindow()
    return self:RefreshSurveyCaptureDisplay()
end
function A:ToggleSurveyValue()
    local run=self.surveyValueRun
    if not run then
        self.surveyValueRun={world=GetWorldName(),started=self.Now(),initialAttempt=self.cartographyAttempt,nodes={},items={}}
        self:RefreshSurveyValueWindow(); return
    end
    if run.pending then self:RefreshSurveyValueEntry(run.pending) end
    if #run.nodes~=6 then self:Say(self:T('SV_NOT_READY')); return end
    if self.Now()-(run.lastAt or 0)<0.35 then self:Say(self:T('SV_WAIT')); return end
    if GetWorldName()~=run.world then return end
    local value,missing,prices,sources=self:SurveyValueTotals(run.items)
    local history=self:SurveyValueHistory(); history[run.category]=history[run.category] or {}
    history[run.category][#history[run.category]+1]={at=GetTimeStamp(),value=value,complete=missing==0,
        missing=missing,items=self.Copy(run.items),prices=prices,sources=sources,nodes=6,automatic=run.automatic==true}
    self.surveyValueLastResult={category=run.category,value=value,missing=missing}
    self.surveyValueRun=nil
    self:RefreshSurveyValueWindow()
    local w=self.surveyValueWindow
    w.progress:SetText(self:T(crafts[run.category])..' · '..self:T('SV_SAVED'))
    w.value:SetText(string.format(self:T('SV_VALUE'),self:DisplayMaterialValue(value))..' '..self.coin..' · '..self:PriceFeeLabel())
    w.note:SetText(self:SurveyPanelSummary(run.category))
    if missing>0 then self:Say(string.format(self:T('SV_MISSING'),missing)) end
end
local stock=A.UpdateSurveyStock
function A:UpdateSurveyStock(...)
    local result=stock(self,...)
    local run=self.surveyValueRun
    if run and run.pending then self:RefreshSurveyValueEntry(run.pending) end
    return result
end
local command=A.Command
function A:Command(text)
    if text:match('^%s*surveyvalue%s*$') then self:ToggleSurveyValue(); return end
    if text:match('^%s*surveystats%s*$') then
        for _,craft in ipairs({'alchemy','wood','metal','jewelry','cloth','runes'}) do
            local s=self:SurveyValueSummary(craft)
            self:Say(self:T(crafts[craft])..': '..string.format(self:T('SV_SUMMARY'),s.count,s.valued,s.total,s.average or 0))
        end
        return
    end
    return command(self,text)
end
local language=A.InitializeLanguage
function A:InitializeLanguage()
    language(self)
    ZO_CreateStringId('SI_BINDING_NAME_ALTHARVESTITEMS_SURVEY_VALUE',self:T('SV_BIND'))
end
