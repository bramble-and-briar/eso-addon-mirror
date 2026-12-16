-- Catalogue presentation/helpers. No changes to native item actions or quote selection.
local A=ALTHarvestItems
local dragNamespace='ALTHarvestItemsRecipeColumns'
local minimums={120,200,300}
local function clamp(n,lo,hi) return math.max(lo,math.min(hi,n)) end
function A:SetRecipeColumnCursor(active)
    if active then
        if self.recipePreviousCursor==nil then self.recipePreviousCursor=WINDOW_MANAGER:GetMouseCursor() end
        WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_RESIZE_EW)
    elseif self.recipePreviousCursor~=nil then
        if WINDOW_MANAGER:GetMouseCursor()==MOUSE_CURSOR_RESIZE_EW then WINDOW_MANAGER:SetMouseCursor(self.recipePreviousCursor) end
        self.recipePreviousCursor=nil
    end
end
function A:RecipeColumnWidths(width)
    local available=width-92;local shares=self:RecipeCatalogOptions().columnShares
    local widths
    if type(shares)=='table' and #shares==3 then
        local total=0
        for i=1,3 do local n=shares[i];if type(n)~='number' or n~=n or n<=0 or n==math.huge then shares=nil;break end;total=total+n end
        if total==math.huge or total<=0 then shares=nil end
        if shares then widths={available*shares[1]/total,available*shares[2]/total,available*shares[3]/total} end
    end
    widths=widths or {clamp(width*.16,120,210),clamp(width*.27,200,390),0}
    if widths[3]==0 then widths[3]=available-widths[1]-widths[2] end
    -- Transfer spare width, without writing adjusted screen-specific values to saved preferences.
    for i=1,3 do
        if widths[i]<minimums[i] then
            local missing=minimums[i]-widths[i]
            for j=1,3 do if i~=j then
                local take=math.min(missing,math.max(0,widths[j]-minimums[j]))
                widths[j]=widths[j]-take;widths[i]=widths[i]+take;missing=missing-take
            end end
        end
    end
    return widths
end
function A:EndRecipeColumnDrag()
    local active=self.recipeColumnDrag
    if active and active.update then active.update() end
    self.recipeColumnDrag=nil
    self:SetRecipeColumnCursor(false)
    EVENT_MANAGER:UnregisterForUpdate(dragNamespace);EVENT_MANAGER:UnregisterForEvent(dragNamespace,EVENT_GLOBAL_MOUSE_UP)
    -- Ending a column drag must not take ownership of the camera/UI mode.
end
function A:StartRecipeColumnDrag(index)
    local w=self.recipeCatalogWindow
    if not w or w:IsHidden() or self:RecipeCatalogOptions().minimized then return end
    self:EndRecipeColumnDrag();self:StopSuiteMouse(false)
    self:SetRecipeColumnCursor(true)
    local widths=w.columnWidths
    self.recipeColumnDrag={index=index,x=GetUIMousePosition(),widths={unpack(widths)}}
    local function update()
        local d=self.recipeColumnDrag;if not d then return end
        local x=GetUIMousePosition();local i=d.index
        local delta=clamp(x-d.x,minimums[i]-d.widths[i],d.widths[i+1]-minimums[i+1])
        local values={unpack(d.widths)};values[i]=values[i]+delta;values[i+1]=values[i+1]-delta
        local total=values[1]+values[2]+values[3]
        self:RecipeCatalogOptions().columnShares={values[1]/total,values[2]/total,values[3]/total}
        self:RefreshRecipeCatalog()
    end
    self.recipeColumnDrag.update=update
    EVENT_MANAGER:RegisterForUpdate(dragNamespace,16,update)
    EVENT_MANAGER:RegisterForEvent(dragNamespace,EVENT_GLOBAL_MOUSE_UP,function(_,button)
        if button==MOUSE_BUTTON_INDEX_LEFT then update();self:EndRecipeColumnDrag() end
    end)
end
function A:RecipeItemPriceLabel(row,source)
    local name=self:T(row.mode=='housing' and 'RC_FURNITURE_PRICE' or 'RF_UNIT_PRICE')
    local keys={ttcSales='RC_PRICE_TTC_SALE_MEAN',ttcAverage='RC_PRICE_TTC_OFFER_MEAN',
        ttcSuggested='RC_PRICE_TTC_SUGGESTION',att='RC_PRICE_ATT_MEAN',mm='RC_PRICE_MM_MEAN',
        own='RC_CONFIRMED_SHORT',manual='IP_MANUAL',ags='RC_PRICE_AGS_OFFER'}
    return name..' · '..self:T(keys[source] or 'IP_NONE')
end
function A:RecipeComparisonValue(r,withoutSuffix)
    if r.text then return r.text end
    if r.value==nil then return self:T('RC_INCOMPLETE') end
    local value=r.signed and ((r.value>0 and '+ ' or r.value<0 and '− ' or '')..self.Gold(math.abs(r.value))) or self.Gold(r.value)
    value=r.red and '|cFF7777'..value..'|r' or r.green and '|c8CE68C'..value..'|r' or value
    if r.gold then value=self:GoldText(value) end
    return value..(r.suffix and not withoutSuffix and ' ('..r.suffix..')' or '')
end
function A:RecipePreferredText(key)
    local text=self:T(key)
    local preferred,other=text:match('^(.-) > (.*)$')
    return preferred and self:GoldText(preferred)..' > '..other or self:GoldText(text)
end
function A:RecipeComparisonRows(row,e)
    e=e or self:RecipeEstimate(row)
    local itemGross=e.unit and e.quantity and e.unit*e.quantity
    local rows={
        {label=self:T('RC_COSTS'),value=e.shoppingMissingPrices==0 and e.shopping or nil},
        {label=self:RecipeItemPriceLabel(row,e.source),value=row.mode=='cooking' and e.unit or itemGross},
        {label=self:T(row.mode=='cooking' and 'RF_BATCH_BALANCE' or 'RC_SALDO'),value=e.afterShopping,signed=true,green=e.afterShopping and e.afterShopping>0,red=e.afterShopping and e.afterShopping<0,
            suffix=self:T(self.db.options.guildTrader and 'RC_SALDO_AFTER' or 'RC_SALDO_BEFORE')},
    }
    local comparison=self:T('RC_COMPARE_OPEN')
    if e.saleDifference then
        if math.abs(e.saleDifference)<.000001 then comparison=self:T(row.mode=='cooking' and 'RF_COMPARE_EQUAL' or 'RC_COMPARE_EQUAL')
        elseif e.saleDifference>0 then comparison=self:RecipePreferredText(row.mode=='cooking' and 'RF_COMPARE_ITEM' or 'RC_COMPARE_ITEM')..' · + '..self.Gold(e.saleDifference)
        else comparison=self:RecipePreferredText(row.mode=='cooking' and 'RF_COMPARE_MATERIAL' or 'RC_COMPARE_MATERIAL')..' · + '..self.Gold(-e.saleDifference) end
    end
    rows[#rows+1]={label=self:T('RC_COMPARE'),text=comparison}
    if row.mode=='housing' then
        local material=e.missingSalePrices==0 and e.stockComplete and e.quantity and e.materialSale/e.quantity or nil
        local materialWins=material~=nil and e.unit~=nil and material>e.unit
        local furnitureWins=material~=nil and e.unit~=nil and e.unit>material
        rows[#rows+1]={label=materialWins and self:GoldText(self:T('RC_GOODS_MATERIAL')) or self:T('RC_GOODS_MATERIAL'),value=material,gold=materialWins}
        rows[#rows+1]={label=furnitureWins and self:GoldText(self:T('RC_GOODS_FURNITURE')) or self:T('RC_GOODS_FURNITURE'),value=e.unit,gold=furnitureWins}
    elseif e.quantity then
        rows[#rows+1]={label=self:T('RF_BATCH_COUNT'),text=tostring(e.quantity)}
        rows[#rows+1]={label=self:T('RF_UNIT_COST'),value=e.missingPrices==0 and e.cost/e.quantity or nil}
    end
    return rows
end
function A:RecipeSummaryLines(row,e)
    e=e or self:RecipeEstimate(row)
    local lines={}
    for _,r in ipairs(self:RecipeComparisonRows(row,e)) do
        lines[#lines+1]=r.label..': '..self:RecipeComparisonValue(r)
    end
    for _,text in ipairs(self:RecipeSalesInfoLines(row)) do lines[#lines+1]=text end
    local sources,seen={},{}
    local function source(key)
        local text=self:RecipePriceSource(key)
        if not seen[text] then sources[#sources+1]=text;seen[text]=true end
    end
    source(e.source);for _,m in ipairs(e.ingredients) do source(m.saleSource) end
    lines[#lines+1]=self:T(self:RecipeCatalogOptions().priceMode=='own' and 'RC_PRICE_OWN' or 'RC_PRICE_MARKET')..' · '..table.concat(sources,' / ')
    if row.mode=='housing' then lines[#lines+1]=self:T('RC_GOODS_BASIS') end
    return lines
end
-- One presentation model for the catalogue and guild-store tooltip.
function A:RecipeCostLines(row,e)
    e=e or self:RecipeEstimate(row)
    local lines={{text=self:T('RC_INGREDIENTS'),heading=true},
        {cells={self:T('RC_MAT_NAME'),self:T('RC_NEED'),self:T('RC_PURCHASE_COST')},header=true}}
    for _,m in ipairs(e.ingredients) do
        local color=m.available>=m.needed and '|c8CE68C' or '|cFF7777'
        lines[#lines+1]={cells={color..m.name..'|r',color..self.Integer(m.needed)..'/'..self.Integer(m.available)..'|r',
            m.missing==0 and self.Gold(0) or m.price~=nil and self.Gold(m.price*m.missing) or '—'},material=m}
    end
    local comparison=self:RecipeComparisonRows(row,e)
    for _,r in ipairs(comparison) do
        local value=self:RecipeComparisonValue(r,true)
        if r.text then lines[#lines+1]={text=r.label..': '..value,wrap=true}
        else lines[#lines+1]={cells={r.label..(r.suffix and ' ('..r.suffix..')' or ''),value},summary=true} end
    end
    local summary=self:RecipeSummaryLines(row,e)
    for i=#comparison+1,#summary do lines[#lines+1]={text=summary[i],wrap=true} end
    return lines
end
local function apiCall(api,key,...)
    if type(api[key])~='function' then return end
    local ok,value=pcall(api[key],...);if ok then return value end -- optional third-party boundary
end
function A:RecipePlanOrigin(row)
    local api=LibFurnitureCatalogue and LibFurnitureCatalogue.API
    local unknown=self:T('RC_ORIGIN_UNKNOWN')
    if not api then return self:T('RC_ORIGIN_NO_LIBRARY') end
    if type(api.IsReady)~='function' or type(api.GetSourceDetails)~='function' or type(api.GetContainer)~='function' then return self:T('RC_ORIGIN_API') end
    if not apiCall(api,'IsReady') then return self:T('RC_ORIGIN_NOT_READY') end
    local plans={};for _,id in ipairs(row.plans) do plans[id]=true end
    local records=apiCall(api,'GetSourceDetails',row.link)
    if type(records)~='table' then return unknown end
    for _,record in ipairs(records) do
        local source=type(record)=='table' and record.source
        local container=type(source)=='table' and (source.partOf or source.container)
        if type(container)=='number' and container>0 then
            local contents=apiCall(api,'GetContainer',container);local proven=false
            if type(contents)=='table' and type(contents.contents)=='table' then
                for _,id in ipairs(contents.contents) do if plans[id] then proven=true;break end end
            end
            if proven then
                local name=self:RecipeDisplayName(GetItemLinkName(self.Link(container)))
                if name~='' then
                    local text=self:T('RC_ORIGIN')..': '..name
                    local offers=apiCall(api,'GetSourceDetails',container)
                    for _,offer in ipairs(type(offers)=='table' and offers or {}) do
                        local origin=type(offer)=='table' and offer.source
                        if type(origin)=='table' and type(origin.vendor)=='number' and origin.vendor>0 then
                            local vendor=GetString(origin.vendor)
                            if vendor~='' then
                                text=text..' · '..self:RecipeDisplayName(vendor)
                                local cost=offer.cost
                                if type(cost)=='table' and type(cost.amount)=='number' and cost.amount==cost.amount
                                    and cost.amount>=0 and cost.amount<math.huge and type(cost.currency)=='number'
                                    and cost.currency==math.floor(cost.currency) and cost.currency>0 then
                                    local currency=GetCurrencyName(cost.currency,cost.amount==1,false)
                                    if currency~='' then text=text..'\n'..string.format(self:T('RC_ORIGIN_COST'),self.Integer(cost.amount),currency) end
                                end
                                break
                            end
                        end
                    end
                    return text
                end
            end
        end
    end
    -- Furniture acquisition must never be presented as blueprint acquisition.
    return unknown
end
local initialize=A.Initialize
function A:Initialize()
    initialize(self)
    local api=LibFurnitureCatalogue and LibFurnitureCatalogue.API
    if api and type(api.OnReady)=='function' then
        apiCall(api,'OnReady',function() if self.recipeCatalogWindow then self:RefreshRecipeCatalog() end end)
    end
    EVENT_MANAGER:RegisterForEvent(dragNamespace,EVENT_PLAYER_DEACTIVATED,function() self:EndRecipeColumnDrag() end)
end
