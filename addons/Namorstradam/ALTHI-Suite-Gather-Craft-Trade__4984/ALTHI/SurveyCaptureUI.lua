-- Capture is a child of the survey overview, sharing its visibility and opacity.
local A=ALTHarvestItems
local titles={alchemy='ALCHEMY',wood='WOODWORKING_47A0D9',metal='BLACKSMITHING',
    jewelry='JEWELRY',cloth='CLOTHING',runes='ENCHANTING'}
local expanded,compact=160,84
function A:SurveyCaptureHeight()
    return self.db.ui.surveyCaptureMinimized and compact or expanded
end
function A:SurveyCaptureMetrics()
    self.surveyCaptureReserve=self:SurveyCaptureHeight()
    self.surveyCaptureCompactHeight=266+self.surveyCaptureReserve
    self.surveyCaptureMinimumHeight=502+self.surveyCaptureReserve
end
local function place(c,parent,x,y,w,h)
    c:ClearAnchors(); c:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y); c:SetDimensions(w,h)
end
function A:EnsureSurveyCaptureOverview()
    if not self.surveyWindow or not self.surveyRequestedVisible then
        self.surveyCaptureOpening=true; self:OpenSurveyOverview(); self.surveyCaptureOpening=nil
    end
end
function A:CreateSurveyCapturePanel()
    local parent=self.surveyWindow
    if self.surveyValueWindow then return self.surveyValueWindow end
    local w=WINDOW_MANAGER:CreateControl(nil,parent,CT_CONTROL); self.surveyValueWindow=w
    w.title=self:Label(w,'ZoFontWinH3'); w.progress=self:Label(w,'ZoFontGame')
    w.category=self:Label(w,'ZoFontGame'); w.value=self:Label(w,'ZoFontGame')
    w.note=self:Label(w,'ZoFontGameSmall'); w.note:SetMaxLineCount(2)
    w.minimize=self:MenuButton(w,'^',30,function() self:ToggleSurveyCaptureMinimized() end)
    w.line=WINDOW_MANAGER:CreateControl(nil,w,CT_TEXTURE); w.line:SetColor(0.65,0.65,0.6,0.45)
    w.action=self:Button(w,'',260,function()
        if self:SurveyValueAutomatic() then self:SetSurveyValueAutomatic(false) else self:ToggleSurveyValue() end
    end)
    w.cancel=self:Button(w,'',130,function()
        self:DiscardAutoSurveyValue(false); self.surveyValueRun=nil; self:RefreshSurveyCaptureDisplay()
    end)
    return w
end
function A:RefreshSurveyCaptureDisplay()
    if not self.surveyWindow then
        if self.surveyCaptureOpening then return end
        self:EnsureSurveyCaptureOverview()
    end
    local w=self:CreateSurveyCapturePanel()
    local run,last=self.surveyValueRun,self.surveyValueLastResult
    local craft=run and run.category or last and last.category
    local value,missing=0,0
    if run then value,missing=self:SurveyValueTotals(run.items)
    elseif last then value,missing=last.value,last.missing end
    w.title:SetText(self:T('SV_TITLE'))
    w.category:SetText(craft and self:T(titles[craft]) or self:T('SV_UNKNOWN'))
    w.progress:SetText((craft and self:T(titles[craft]) or self:T('SV_UNKNOWN'))..' · '..
        (run and #run.nodes..'/6' or last and self:T('SV_SAVED') or self:T('SVC_READY')))
    w.value:SetText(string.format(self:T('SV_VALUE'),self:DisplayMaterialValue(value))..' '..self.coin..' · '..self:PriceFeeLabel())
    local auto=self:SurveyValueAutomatic()
    w.note:SetText(not run and last and self:SurveyPanelSummary(last.category)
        or missing>0 and string.format(self:T('SV_MISSING'),missing) or self:T('IP_SURVEY_HELP'))
    w.action:SetText(self:T(auto and 'SVA_DISABLE' or run and 'SV_BIND' or 'SV_START'))
    w.cancel:SetText(self:T('SV_CANCEL')); w.cancel:SetEnabled(run~=nil)
    self:LayoutSurveyCapturePanel()
end
function A:LayoutSurveyCapturePanel()
    local parent,w=self.surveyWindow,self.surveyValueWindow
    if not parent or not w then return end
    local mini=self.db.ui.surveyCaptureMinimized==true
    local h=self:SurveyCaptureHeight()
    local width=parent:GetWidth()-36
    place(w,parent,18,parent:GetHeight()-h,width,h)
    place(w.line,w,0,0,width,1); place(w.title,w,0,5,width-40,26)
    place(w.minimize,w,width-30,4,30,26); w.minimize:SetText(mini and 'v' or '^')
    place(w.category,w,0,31,width,24); place(w.progress,w,0,31,width,24)
    place(w.value,w,0,55,width,24); place(w.note,w,0,81,width,44)
    local bw=math.max(170,(width-12)*0.66)
    place(w.action,w,0,125,bw,30); place(w.cancel,w,bw+12,125,width-bw-12,30)
    w.category:SetHidden(not mini); w.progress:SetHidden(mini)
    w.note:SetHidden(mini); w.action:SetHidden(mini); w.cancel:SetHidden(mini)
    w:SetHidden(false)
end
local layout=A.LayoutSurveyWindow
function A:LayoutSurveyWindow()
    self:SurveyCaptureMetrics()
    layout(self)
    local w=self.surveyWindow; if not w then return end
    if not self.db.ui.surveyMinimized then
        local width,height=w:GetWidth(),w:GetHeight()
        -- Reserve capture space below all existing stock/open controls.
        for _,c in ipairs({w.info,w.closed,w.bankStatus,w.openAll,w.dividers[3]}) do
            local valid,point,relative,relativePoint,x,y=c:GetAnchor(0)
            if valid then c:ClearAnchors(); c:SetAnchor(point,relative,relativePoint,x,y-self:SurveyCaptureHeight()) end
        end
        place(w.scroll,w,width-22,208,12,math.max(1,height-390-self:SurveyCaptureHeight()))
    end
    if self.surveyValueWindow then self:LayoutSurveyCapturePanel() end
end
local capacity=A.SurveyRowCapacity
function A:SurveyRowCapacity()
    if self.surveyWindow.key=='selected' then
        return math.max(1,math.min(25,math.floor((self.surveyWindow:GetHeight()-390-self:SurveyCaptureHeight())/32)))
    end
    return capacity(self)
end
local draw=A.DrawSurveyList
function A:DrawSurveyList()
    draw(self)
    if self.surveyWindow then self:RefreshSurveyCaptureDisplay() end
end
local fold=A.ToggleSurveyMinimized
function A:ToggleSurveyMinimized()
    local w=self.surveyWindow; if not w then return end
    local ui=self.db.ui
    self:SurveyCaptureMetrics()
    local reserve=self:SurveyCaptureHeight()
    if ui.surveyMinimized then
        -- Underlying fold stores only the expanded height.
        fold(self)
        w:SetDimensionConstraints(480,self.surveyCaptureMinimumHeight,1200,1100)
        if w:GetHeight()<self.surveyCaptureMinimumHeight then w:SetHeight(self.surveyCaptureMinimumHeight) end
    else
        fold(self)
        local top,left=w:GetTop(),w:GetLeft()
        w:SetDimensionConstraints(480,266+reserve,1200,266+reserve)
        w:SetHeight(266+reserve)
        if ui.surveyFoldEdge=='bottom' then top=top-reserve end
        w:ClearAnchors(); w:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,left,math.max(0,top))
    end
    self:DrawSurveyList(); self:SaveSurveyPosition()
end
local open=A.OpenSurveyOverview
function A:OpenSurveyOverview()
    self:SurveyCaptureMetrics()
    if self.surveyWindow and self.db.ui.surveyMinimized then
        -- Reopen a folded HUD without feeding its fixed compact constraints
        -- through the expanded-window construction path.
        self.surveyWindow.key='selected'; self.surveyWindow.craftTitle='SURVEY_OVERVIEW'
        self.db.ui.surveyVisible=true; self.surveyRequestedVisible=true
        self:UpdateSurveyStock(); self:UpdateSurveyVisibility(); self:EnsureSurveyTicker(); self:DrawSurveyList()
        if not self.surveyRestoring then self:ReleaseSuiteMouse() end
        return
    end
    if not self.db.ui.surveyMinimized then self.db.ui.surveyHeight=math.max(self.surveyCaptureMinimumHeight,self.db.ui.surveyHeight or 710) end
    open(self)
    if not self.db.ui.surveyMinimized then
        self.surveyWindow:SetDimensionConstraints(480,self.surveyCaptureMinimumHeight,1200,1100)
        if self.surveyWindow:GetHeight()<self.surveyCaptureMinimumHeight then self.surveyWindow:SetHeight(self.surveyCaptureMinimumHeight) end
    end
    self:DrawSurveyList()
end
function A:ToggleSurveyCaptureMinimized()
    local w=self.surveyWindow; if not w then return end
    local top,left,height=w:GetTop(),w:GetLeft(),w:GetHeight()
    self.db.ui.surveyCaptureMinimized=not self.db.ui.surveyCaptureMinimized
    self:SurveyCaptureMetrics()
    if self.db.ui.surveyMinimized then
        local target=self.surveyCaptureCompactHeight
        w:SetDimensionConstraints(480,target,1200,target); w:SetHeight(target)
        if self.db.ui.surveyFoldEdge=='bottom' then top=top+height-target end
        w:ClearAnchors(); w:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,left,math.max(0,top))
    else
        w:SetDimensionConstraints(480,self.surveyCaptureMinimumHeight,1200,1100)
        if height<self.surveyCaptureMinimumHeight then w:SetHeight(self.surveyCaptureMinimumHeight) end
        self.db.ui.surveyHeight=w:GetHeight()
    end
    self:DrawSurveyList(); self:SaveSurveyPosition()
end
