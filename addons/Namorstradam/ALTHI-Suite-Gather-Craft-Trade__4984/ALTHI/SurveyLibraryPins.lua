-- Public LibTreasure v24 map-local lookup; third-party positions are not finds.
local A=ALTHarvestItems
local kinds={alchemy='herbs',metal='metal',wood='wood',cloth='cloth',jewelry='jewelry',runes='runes'}
local function coordinate(n) return type(n)=='number' and n==n and n>0 and n<1 end
function A:LibrarySurveyPins()
    if type(LibTreasure_GetMapIdData)~='function' then return {},{} end
    local mapId=GetCurrentMapId()
    local ok,data=pcall(LibTreasure_GetMapIdData,mapId) -- optional library boundary
    if not ok or type(data)~='table' then return {},{} end
    local pins,seen={},{}
    for _,entry in ipairs(data) do
        local id=type(entry)=='table' and self.ValidId(entry.itemId)
        if id and not seen[id] and entry.mapId==mapId and entry.pinType=='survey' and coordinate(entry.x) and coordinate(entry.y)
            and (self.surveyBackpack and self.surveyBackpack[id] or 0)>0 then
            local craft,_,closed=self:DescribeSurvey(id)
            if kinds[craft] and not closed then
                seen[id]=true
                pins[#pins+1]={librarySurvey=true,reportId=id,surveyReports={[id]=true},kind=kinds[craft],craft=craft,
                    source='survey',name=self:RecipeDisplayName(GetItemLinkName(self.Link(id))),
                    mapX=entry.x,mapY=entry.y,visits=0,items={}}
            end
        end
    end
    table.sort(pins,function(a,b) return a.reportId<b.reportId end)
    return pins,seen
end
local text=A.CartographyPinText
function A:CartographyPinText(cell)
    if not cell.librarySurvey then return text(self,cell) end
    return cell.name..'\n'..string.format(self:T('SL_BACKPACK'),self.surveyBackpack[cell.reportId] or 0)
end
