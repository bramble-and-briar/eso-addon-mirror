local A=ALTHarvestItems
local shrine='|t24:24:EsoUI/Art/Icons/poi/poi_wayshrine_complete.dds|t'
function A:RefreshSurveyAreaTravel()
    local w=self.surveyWindow
    if not w or w.key~='selected' or not w.areaTitle then return end
    if not w.areaTravel then
        w.areaTravel=self:Button(w,'',108,function(c) if c.area then self:RequestSurveyTravel(c.area) end end)
        w.areaTravel:SetHandler('OnMouseEnter',function(c)
            self.surveyTravelHovered=c; self.surveyQuoteTip=nil
            if c.area then self:ShowSuiteTip(c,TOP,self:SurveyTravelTip(c.area)) end
        end)
        w.areaTravel:SetHandler('OnMouseExit',function() self.surveyTravelHovered=nil; self.surveyQuoteTip=nil; self:HideSuiteTip() end)
    end
    local button=w.areaTravel; local area=self:SurveyCurrentArea(); local target=self:SurveyTravelTarget(area)
    w.areaTitle:SetWidth(math.max(1,w:GetWidth()-166))
    button:ClearAnchors(); button:SetAnchor(TOPLEFT,w,TOPLEFT,w:GetWidth()-142,138); button:SetDimensions(108,26)
    button:SetHidden(area=='')
    if area=='' then button.area=nil; button.quoteNode=nil; button:SetEnabled(false); return end
    if button.area~=area or button.areaTarget~=target or self.surveyShrineDirty then
        button.area=area; button.areaTarget=target
        self:CacheSurveyQuote(button)
        local node=not target and self:SurveyRecallNode(area)
        button:SetEnabled(target~=nil or node~=nil)
        button:SetText(target and shrine or node and (self.coin..' '..self:SurveyRecallCostText(node.cost)) or '—')
    end
end
local layout=A.LayoutSurveyWindow
function A:LayoutSurveyWindow()
    layout(self); self:RefreshSurveyAreaTravel()
end
local area=A.RefreshSurveyArea
function A:RefreshSurveyArea()
    area(self)
    if self:SurveyWindowActive() then self:RefreshSurveyAreaTravel() end
end
