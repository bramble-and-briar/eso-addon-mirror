-- Same compact colored text-button style as trader / resume-on-find switches.
local A=ALTHarvestItems
local status=A.RefreshStatusSwitches
function A:RefreshStatusSwitches()
    status(self)
    if not self.guildStatus then return end
    if not self.farmStatus then
        self.farmStatus=self:Button(self.window,'',110,function() self:SetNormalFarmMode(not self:FarmRateState().enabled) end)
        self.farmStatus:SetFont('ZoFontGameSmall')
        self.farmStatus:SetHandler('OnMouseEnter',function(control) self:ShowSuiteTip(control,TOP,self:T('FARM_HELP')) end)
        self.farmStatus:SetHandler('OnMouseExit',function() self:HideSuiteTip() end)
    end
    local running=self:FarmRateState().enabled
    local labels={self:T(self.db.options.guildTrader and 'GUILD_TRADER_ON' or 'GUILD_TRADER_OFF'),
        self:T(self.db.options.autoResume and 'AUTO_RESUME_STATUS_ON' or 'AUTO_RESUME_STATUS_OFF'),
        self:T('FARM_HEADER')..': '..self:T(running and 'ON' or 'OFF')}
    local controls={self.guildStatus,self.resumeStatus,self.farmStatus}
    local available=self.window:GetWidth()-36
    self.measure:SetFont('ZoFontGameSmall')
    local widths,total={},0
    for i,label in ipairs(labels) do widths[i]=self.measure:GetStringWidth(label)+10; total=total+widths[i] end
    local factor=math.min(1,math.max(1,available-86)/math.max(1,total))
    total=0; for i,w in ipairs(widths) do widths[i]=w*factor; total=total+widths[i] end
    local sw=math.max(1,available-total-18)
    self.status:ClearAnchors(); self.status:SetAnchor(TOPLEFT,self.window,TOPLEFT,18,60); self.status:SetDimensions(sw,20)
    local x=18+sw+6
    for i,control in ipairs(controls) do
        control:ClearAnchors(); control:SetAnchor(TOPLEFT,self.window,TOPLEFT,x,60); control:SetDimensions(widths[i],20)
        x=x+widths[i]+6
    end
    self.farmStatus:SetText((running and '|c44CC66' or '|cDD5555')..labels[3]..'|r')
end
local refresh=A.Refresh
function A:Refresh()
    refresh(self)
    if self.farmStatus then self.farmStatus:SetHidden(self.db.ui.activity~='resources' and self.db.ui.activity~='fishing') end
end
local mode=A.SetNormalFarmMode
function A:SetNormalFarmMode(value)
    mode(self,value)
    if self.window and (self.db.ui.activity=='resources' or self.db.ui.activity=='fishing') then self:RefreshStatusSwitches() end
end
