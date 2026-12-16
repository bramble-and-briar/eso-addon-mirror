-- Both unopened envelopes and revealed maps resolve through DescribeSurvey.
local A=ALTHarvestItems
local append=A.AppendMaterialInfo
function A:AppendMaterialInfo(tooltip,id)
    local craft=self.db and self:DescribeSurvey(id)
    if not craft then return append(self,tooltip,id) end
    if not tooltip or not tooltip.AddLine or tooltip.althiSurveyValueId==id then return end
    tooltip.althiSurveyValueId=id
    local summary=self:SurveyValueSummary(craft)
    tooltip:AddLine(self:T('INFO_TITLE'),'ZoFontWinH4',1,0.82,0.15,CENTER,MODIFY_TEXT_TYPE_NONE,TEXT_ALIGN_CENTER,true)
    tooltip:AddLine('|t280:2:EsoUI/Art/Miscellaneous/horizontalDivider.dds|t','ZoFontGameSmall')
    local lines={}
    if summary.average then
        lines[#lines+1]=string.format(self:T('SV_TOOLTIP_VALUE'),self.Gold(self:DisplayMaterialValue(summary.average)))
        lines[#lines+1]=string.format(self:T('SV_TOOLTIP_RANGE'),self.Gold(self:DisplayMaterialValue(summary.low)),self.Gold(self:DisplayMaterialValue(summary.high)))
        lines[#lines+1]=string.format(self:T('IP_SURVEY_SAMPLE'),summary.valued)..' · '..self:PriceFeeLabel()
    else lines[#lines+1]=self:T('SV_TOOLTIP_EMPTY') end
    if summary.count>summary.valued then
        lines[#lines+1]=string.format(self:T('SV_TOOLTIP_UNPRICED'),summary.count-summary.valued)
    end
    for _,line in ipairs(lines) do
        tooltip:AddLine(line,'ZoFontGameSmall',1,1,1,LEFT,MODIFY_TEXT_TYPE_NONE,TEXT_ALIGN_LEFT,true)
    end
end
function A:AppendSurveyOfferProfit(tooltip,id,index)
    if not GetTradingHouseSearchResultItemInfo then return end
    local craft=self:DescribeSurvey(id); if not craft then return end
    local summary=self:SurveyValueSummary(craft); if not summary.average then return end
    local _,_,_,count,_,_,total,currency=GetTradingHouseSearchResultItemInfo(index)
    if currency~=CURT_MONEY or type(count)~='number' or count<=0 or count~=math.floor(count)
        or count==math.huge or type(total)~='number' or total~=total or total<0 or total==math.huge then return end
    local unit=total/count
    local profit=self:DisplayMaterialValue(summary.average)-unit
    tooltip:AddLine(string.format(self:T('SV_OFFER_UNIT'),self.Gold(unit)),
        'ZoFontGameSmall',1,1,1,LEFT,MODIFY_TEXT_TYPE_NONE,TEXT_ALIGN_LEFT,true)
    local sign=profit>0 and '+' or profit<0 and '−' or ''
    local color=profit<0 and 'DD5555' or profit>0 and '44CC66' or 'FFFFFF'
    tooltip:AddLine('|c'..color..string.format(self:T('IP_SURVEY_PROFIT'),sign..self.Gold(math.abs(profit)))..' · '..self:PriceFeeLabel()..'|r',
        'ZoFontGameSmall',1,1,1,LEFT,MODIFY_TEXT_TYPE_NONE,TEXT_ALIGN_LEFT,true)
end
function A:InitializeSurveyValueTooltip()
    if self.surveyValueTooltipHooks or not ZO_PreHook or not ZO_PostHook then return end
    local function install(tooltip,method,link)
        if not tooltip or type(tooltip[method])~='function' then return end
        ZO_PreHook(tooltip,method,function(control) control.althiSurveyValueId=nil; return false end)
        ZO_PostHook(tooltip,method,function(control,...)
            local itemLink=link(...)
            local id=itemLink and GetItemLinkItemId(itemLink)
            if id and id>0 then
                self:AppendMaterialInfo(control,id)
                if method=='SetTradingHouseItem' then self:AppendSurveyOfferProfit(control,id,...) end
            end
        end)
    end
    for _,tooltip in ipairs({ItemTooltip,PopupTooltip}) do
        install(tooltip,'SetLink',function(link) return link end)
        install(tooltip,'SetBagItem',function(bag,slot) return GetItemLink(bag,slot,LINK_STYLE_DEFAULT) end)
        if GetTradingHouseSearchResultItemLink then
            install(tooltip,'SetTradingHouseItem',function(index) return GetTradingHouseSearchResultItemLink(index,LINK_STYLE_DEFAULT) end)
        end
        if GetTradingHouseListingItemLink then
            install(tooltip,'SetTradingHouseListing',function(index) return GetTradingHouseListingItemLink(index,LINK_STYLE_DEFAULT) end)
        end
    end
    self.surveyValueTooltipHooks=true
end
local initialize=A.Initialize
function A:Initialize()
    initialize(self); self:InitializeSurveyValueTooltip()
end
