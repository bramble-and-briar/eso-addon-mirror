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
    local w=self.surveyValueWindow
    if not w then
        w=WINDOW_MANAGER:CreateTopLevelWindow('ALTHarvestItemsSurveyValue'); self.surveyValueWindow=w
        w:SetDimensions(420,190); w:SetAnchor(CENTER,GuiRoot,CENTER,0,180)
        w:SetDrawTier(DT_HIGH)
        w:SetMovable(true); w:SetMouseEnabled(true); w:SetClampedToScreen(true)
        local bg=WINDOW_MANAGER:CreateControl(nil,w,CT_BACKDROP); bg:SetAnchorFill(w)
        bg:SetDrawLayer(DL_BACKGROUND)
        bg:SetCenterColor(0.04,0.035,0.02,0.9); bg:SetEdgeTexture('',1,1,1); bg:SetEdgeColor(0.55,0.45,0.25,1)
        bg:SetMouseEnabled(false)
        w:SetHandler('OnMouseDown',function(control,button) if button==MOUSE_BUTTON_INDEX_LEFT then control:StartMoving() end end)
        w:SetHandler('OnMouseUp',function(control) control:StopMovingOrResizing() end)
        local function label(y,h,font)
            local l=self:Label(w,font); l:SetAnchor(TOPLEFT,w,TOPLEFT,12,y); l:SetDimensions(396,h); return l
        end
        w.title=label(8,28,'ZoFontWinH3'); w.progress=label(39,26,'ZoFontGame')
        w.value=label(68,28,'ZoFontGame'); w.note=label(99,48,'ZoFontGameSmall'); w.note:SetMaxLineCount(3)
        w.action=self:Button(w,self:T('SV_BIND'),260,function() self:ToggleSurveyValue() end)
        w.action:SetAnchor(BOTTOMLEFT,w,BOTTOMLEFT,10,-10)
        w.cancel=self:Button(w,self:T('SV_CANCEL'),130,function()
            self.surveyValueRun=nil; w:SetHidden(true)
        end); w.cancel:SetAnchor(BOTTOMRIGHT,w,BOTTOMRIGHT,-10,-10)
    end
    w:SetHidden(false); w.title:SetText(self:T('SV_TITLE'))
    local run=self.surveyValueRun
    if run then
        local value,missing=self:SurveyValueTotals(run.items)
        w.progress:SetText((run.category and self:T(crafts[run.category]) or self:T('SV_UNKNOWN'))..' · '..#run.nodes..'/6')
        w.value:SetText(string.format(self:T('SV_VALUE'),value)..' '..self.coin)
        w.note:SetText(missing>0 and string.format(self:T('SV_MISSING'),missing) or self:T('SV_HELP'))
        w.action:SetText(self:T('SV_BIND')); w.cancel:SetText(self:T('SV_CANCEL'))
    else
        w.action:SetText(self:T('SV_START')); w.cancel:SetText(self:T('DIARY_CLOSE'))
    end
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
        missing=missing,items=self.Copy(run.items),prices=prices,sources=sources,nodes=6}
    self.surveyValueRun=nil
    local summary=self:SurveyValueSummary(run.category)
    self:RefreshSurveyValueWindow()
    local w=self.surveyValueWindow
    w.progress:SetText(self:T(crafts[run.category])..' · '..self:T('SV_SAVED'))
    w.value:SetText(string.format(self:T('SV_VALUE'),value)..' '..self.coin)
    w.note:SetText(string.format(self:T('SV_SUMMARY'),summary.count,summary.valued,summary.total,summary.average or 0))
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
