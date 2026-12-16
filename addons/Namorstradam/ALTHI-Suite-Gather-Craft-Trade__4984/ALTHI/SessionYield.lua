-- Current-session value summary. Event-driven only; no change to Live or hourly rates.
local A=ALTHarvestItems
function A:SessionYieldTotals()
    local raw,refined,missing=0,0,0
    for id,n in pairs(self.db.session.counts) do
        local remaining=math.max(0,n-((self.db.session.refinedConsumed or {})[id] or 0))
        if remaining>0 then
            local price=self:Price(id)
            if price then raw=raw+remaining*price else missing=missing+1 end
        end
    end
    local refiningMissing=0
    for _,craft in pairs(self:RefiningState().current.crafts) do
        for id,n in pairs(craft.outputs) do
            if n>0 then
                local price=self:Price(id)
                if price then refined=refined+n*price else refiningMissing=refiningMissing+1 end
            end
        end
    end
    return raw+refined,missing+refiningMissing,refined,refiningMissing
end
function A:SessionYieldText()
    local value,missing=self:SessionYieldTotals()
    return self:T('SESSION_YIELD_VALUE')..': '..(missing>0 and self:T('PARTIAL') or '')..self.Gold(value)
end
local refresh=A.Refresh
function A:Refresh()
    refresh(self)
    if not self.window then return end
    local resources=self.db.ui.activity=='resources'
    self.sessionTotal:SetFont(resources and 'ZoFontGameSmall' or 'ZoFontWinT2')
    self.sessionTotal:SetWidth(resources and math.max(180,self.window:GetWidth()-230) or self.window:GetWidth()-36)
    if resources then self.sessionTotal:SetText(self:SessionYieldText()) end
end
