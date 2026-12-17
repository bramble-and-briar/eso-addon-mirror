local EBC = ESOBulkCOD
local T = {}
EBC.TTCAdapter = T
local fields = {SUGGESTED="SuggestedPrice",AVERAGE="Avg",MINIMUM="Min",SALE_AVERAGE="SaleAvg"}
local function positive(v)
    return type(v)=="number" and v>0 and v<=EBC.maxPricingGold
end
function T.IsMode(mode) return type(mode)=="string" and fields[mode]~=nil end
function T.IsPrice(v) return positive(v) end
function T.Available()
    local p=TamrielTradeCentrePrice
    return type(p)=="table" and type(p.GetPriceInfo)=="function"
end
-- Read-only public TTC API. No retained reference to TTC's mutable price table.
function T.Read(link, mode)
    if not T.IsMode(mode) then return nil,"INVALID_PRICE_MODE" end
    if type(link)~="string" or link=="" then return nil,"INVALID_ITEM_LINK" end
    if not T.Available() then return nil,"TTC_UNAVAILABLE" end
    local ok, result=pcall(function()
        local data=TamrielTradeCentrePrice:GetPriceInfo(link)
        if data==nil then return {status="NO_TTC_DATA"} end
        if type(data)~="table" then return {status="INVALID_TTC_DATA"} end
        local price=data[fields[mode]]
        if not positive(price) then return {status="MISSING_TTC_PRICE"} end
        local count=data[mode=="SALE_AVERAGE" and "SaleEntryCount" or "EntryCount"]
        if type(count)~="number" or count<0 or count>9007199254740991 or count~=math.floor(count) then count=nil end
        if count==0 then return {status="MISSING_TTC_PRICE"} end
        return {unitPrice=price,source="TTC_"..mode,entryCount=count,observedAt=GetTimeStamp()}
    end)
    if not ok then return nil,"TTC_READ_FAILED" end
    if result.status then return nil,result.status end
    return result
end
