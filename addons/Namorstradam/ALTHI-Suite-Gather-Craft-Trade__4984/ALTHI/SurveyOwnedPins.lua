-- Display only exact identified reports held in the current backpack.
-- Historical profession/zone alone cannot identify numbered survey sites.
local A=ALTHarvestItems
function A:RememberSurveyPinReport(attempt)
    local id=attempt and attempt.surveyReportId
    local cell=attempt and attempt.cell
    if not self.ValidId(id) or not cell then return end
    local craft,_,closed=self:DescribeSurvey(id)
    if not craft or closed then return end
    cell.surveyReports=cell.surveyReports or {}
    if not cell.surveyReports[id] then
        cell.surveyReports[id]=true
        self:QueueCartographyPins()
    end
end
function A:HasOwnedSurveyForPin(cell)
    for id in pairs(cell.surveyReports or {}) do
        if (self.surveyBackpack and self.surveyBackpack[id] or 0)>0 then
            local craft,_,closed=self:DescribeSurvey(id)
            if craft and not closed then return true end
        end
    end
    return false
end
local record=A.RecordCartography
function A:RecordCartography(...)
    local result=record(self,...)
    if result then self:RememberSurveyPinReport(self.cartographyAttempt) end
    return result
end
local stock=A.UpdateSurveyStock
function A:UpdateSurveyStock(...)
    local previous=self.surveyBackpack
    local result=stock(self,...)
    self:RememberSurveyPinReport(self.cartographyAttempt)
    local current=self.surveyBackpack or {};local changed=not previous
    for id,count in pairs(previous or {}) do if count~=(current[id] or 0) then changed=true;break end end
    if not changed then for id,count in pairs(current) do if count~=(previous[id] or 0) then changed=true;break end end end
    if changed then self:QueueCartographyPins() end
    return result
end
local settings=A.SettingsGroups
function A:SettingsGroups()
    local groups=settings(self)
    for _,g in ipairs(groups) do
        if g.id=='cartography' then table.insert(g.controls,4,{type='description',text=self:T('SP_OWNED_HELP')}) end
    end
    return groups
end
