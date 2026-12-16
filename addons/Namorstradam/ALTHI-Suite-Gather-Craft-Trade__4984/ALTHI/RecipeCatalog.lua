-- Read-only catalogue over LibCharacterKnowledge's public ID/knowledge APIs.
local A=ALTHarvestItems
local ticker='ALTHarvestItemsRecipeCatalogBuild'
local function valid(n) return type(n)=='number' and n==n and n>=0 and n<math.huge end
local function title(link) return zo_strformat(SI_TOOLTIP_ITEM_NAME,GetItemLinkName(link)) end
function A:RecipeDisplayName(text)
    return (zo_strformat(SI_TOOLTIP_ITEM_NAME,text or ''):gsub('%^.*',''))
end
function A:RecipeCatalogState()
    self.recipeCatalog=self.recipeCatalog or {rows={},categories={},knowledge={},ready=false}
    return self.recipeCatalog
end
function A:RecipeCatalogOptions()
    self.db.ui.recipeCatalog=self.db.ui.recipeCatalog or {mode='housing',filter='all',category='all'}
    local options=self.db.ui.recipeCatalog
    if options.priceMode~='own' then options.priceMode='market' end
    -- Preserve old choices as their closest account-wide equivalent.
    if options.filter=='current' or options.filter=='other' then options.filter='learned'
    elseif options.filter~='all' and options.filter~='learned' and options.filter~='unknown' then options.filter='all' end
    return options
end
function A:RecipeCatalogLibraryReady()
    local lib=LibCharacterKnowledge
    return lib and type(lib.GetItemIdsForCategory)=='function' and type(lib.GetItemKnowledgeForCharacter)=='function'
        and type(lib.GetCharacterList)=='function'
end
function A:RecipeCatalogEntry(id,mode)
    local plan=self.Link(id);local result=GetItemLinkRecipeResultItemLink(plan,LINK_STYLE_DEFAULT)
    local resultId=result and self.ValidId(GetItemLinkItemId(result))
    if not resultId then return end
    local name=title(result);if name=='' then return end
    local group,label,parent
    if mode=='housing' then
        local furniture=GetItemLinkFurnitureDataId(result)
        local category,sub=GetFurnitureDataCategoryInfo(furniture)
        local leaf=sub and sub>0 and sub or category
        group=leaf and tostring(leaf) or 'other'
        label=leaf and GetFurnitureCategoryName(leaf) or self:T('RC_OTHER')
        parent=category and GetFurnitureCategoryName(category) or ''
        if not label or label=='' then label=self:T('RC_OTHER') end
    else
        local kind=GetItemLinkItemType(result)
        group=tostring(kind);label=GetString('SI_ITEMTYPE',kind)
        if not label or label=='' then label=self:T('RC_COOKING') end
    end
    return {id=resultId,planId=id,plans={id},plan=plan,link=result,name=name,search=zo_strlower(name..' '..title(plan)),
        category=group,categoryName=self:RecipeDisplayName(label),parentName=parent and self:RecipeDisplayName(parent),mode=mode,
        icon=GetItemLinkIcon(result),quality=GetItemLinkDisplayQuality(result)}
end
function A:BuildRecipeCatalog(force)
    local state=self:RecipeCatalogState();local mode=self:RecipeCatalogOptions().mode
    if state.loading or state.ready and state.mode==mode and not force then return end
    if not self:RecipeCatalogLibraryReady() then state.error='RC_LIBRARY';return end
    local lib=LibCharacterKnowledge
    local supplied=lib.GetItemIdsForCategory(mode=='housing' and lib.ITEM_CATEGORY_PLAN or lib.ITEM_CATEGORY_RECIPE)
    if #supplied==0 then state.error='RC_WAIT';return end
    local ids={};for _,id in ipairs(supplied) do ids[#ids+1]=id end -- never sort/mutate library data
    state.loading=true;state.error=nil
    local rows,seen,categories,cursor={},{},{},1
    EVENT_MANAGER:RegisterForUpdate(ticker,30,function()
        for i=cursor,math.min(cursor+23,#ids) do
            local row=self:RecipeCatalogEntry(ids[i],mode)
            if row and not seen[row.id] then
                seen[row.id]=row;rows[#rows+1]=row
                categories[row.category]={key=row.category,name=row.categoryName,parent=row.parentName}
            elseif row then
                local existing=seen[row.id]
                existing.plans[#existing.plans+1]=row.planId
                existing.search=existing.search..' '..row.search
            end
        end
        cursor=cursor+24
        if cursor>#ids then
            EVENT_MANAGER:UnregisterForUpdate(ticker)
            table.sort(rows,function(a,b) return a.name==b.name and a.id<b.id or a.name<b.name end)
            local groups={};for _,g in pairs(categories) do groups[#groups+1]=g end
            table.sort(groups,function(a,b) return a.name==b.name and a.key<b.key or a.name<b.name end)
            state.rows,state.categories,state.mode=rows,groups,mode
            state.ready,state.loading,state.knowledge=true,false,{}
            if self.RefreshRecipeCatalog then self:RefreshRecipeCatalog() end
        end
    end)
end
function A:SetRecipeCatalogMode(mode)
    if mode~='housing' and mode~='cooking' then return end
    EVENT_MANAGER:UnregisterForUpdate(ticker)
    local state=self:RecipeCatalogState();state.loading=false;state.ready=false
    state.rows={};state.categories={};state.knowledge={}
    local options=self:RecipeCatalogOptions();options.mode=mode;options.category='all';options.selected=nil
    self.recipeCategoryOffset=0;self.recipeOffset=0
    self:BuildRecipeCatalog(true);self:RefreshRecipeCatalog()
end
function A:RecipeKnowledge(row)
    local state=self:RecipeCatalogState()
    if state.knowledge[row.planId] then return state.knowledge[row.planId] end
    local known,plan=false,row.plan
    for _,id in ipairs(row.plans) do
        local candidate=self.Link(id)
        if IsItemLinkRecipeKnown(candidate) then known=true;plan=candidate;break end
    end
    local data={state=known and 'current' or 'unknown',plan=plan,names={},unscanned=0}
    local lib=LibCharacterKnowledge
    if self:RecipeCatalogLibraryReady() then
        local tracked=0
        for _,character in ipairs(lib.GetCharacterList()) do
            local own=character.account and zo_strlower(character.account)==zo_strlower(GetDisplayName())
            if own and tostring(character.id)~=tostring(GetCurrentCharacterId()) then
                tracked=tracked+1
                local status=lib.KNOWLEDGE_UNKNOWN
                for _,id in ipairs(row.plans) do
                    local value=lib.GetItemKnowledgeForCharacter(id,nil,character.id)
                    if value==lib.KNOWLEDGE_KNOWN then status=value;break end
                    if value==lib.KNOWLEDGE_NODATA or value==lib.KNOWLEDGE_INVALID then status=value end
                end
                if status==lib.KNOWLEDGE_KNOWN then data.names[#data.names+1]=character.name
                elseif status==lib.KNOWLEDGE_NODATA or status==lib.KNOWLEDGE_INVALID then data.unscanned=data.unscanned+1 end
            end
        end
        data.unscanned=data.unscanned+math.max(0,GetNumCharacters()-1-tracked)
    end
    table.sort(data.names)
    if not known then
        if #data.names>0 then data.state='other'
        elseif data.unscanned>0 then data.state='nodata' end
    end
    state.knowledge[row.planId]=data;return data
end
function A:RecipeKnowledgeText(row)
    local k=self:RecipeKnowledge(row)
    local text=k.state=='current' and self:T('RC_KNOWN_CURRENT')
        or k.state=='other' and string.format(self:T('RC_KNOWN_OTHER'),table.concat(k.names,', '))
        or k.state=='nodata' and self:T('RC_NO_CHAR_DATA') or self:T('RC_UNKNOWN')
    return (k.state=='current' and '|c8CE68C' or k.state=='other' and '|cEAB45C' or '|cBBBBBB')..text..'|r'
end
function A:RecipeCatalogRows()
    local options=self:RecipeCatalogOptions();local rows={}
    local query=zo_strlower(options.query or '')
    for _,row in ipairs(self:RecipeCatalogState().rows) do
        if (options.category=='all' or row.category==options.category) and self:RecipeMatchesEffect(row) and (query=='' or row.search:find(query,1,true)) then
            local f=options.filter;local k=f~='all' and self:RecipeKnowledge(row).state
            if f=='all' or f=='learned' and (k=='current' or k=='other') or f=='unknown' and k=='unknown' then rows[#rows+1]=row end
        end
    end
    local keys=options.mode=='cooking' and options.foodSort=='maximum' and self:RecipeMaximumEffectKeys() or {}
    local values={}
    for _,row in ipairs(rows) do
        local v={};values[row]=v
        for i,key in ipairs(keys) do v[i]=self:RecipeEffectMagnitude(row,key) end
    end
    table.sort(rows,function(a,b)
        for i=1,#keys do
            local av,bv=values[a][i],values[b][i]
            if av~=bv then
                if av==nil then return false end
                if bv==nil then return true end
                return av>bv
            end
        end
        return a.name==b.name and a.id<b.id or a.name<b.name
    end)
    return rows
end
function A:RecipeRequirements(row)
    local unmet,requirements={},{}
    local plan=self:RecipeKnowledge(row).plan
    for i=1,GetItemLinkRecipeNumTradeskillRequirements(plan) do
        local craft,rank=GetItemLinkRecipeTradeskillRequirement(plan,i)
        local level=GetNonCombatBonus(GetNonCombatBonusLevelTypeForTradeskillType(craft))
        local text=self:RecipeDisplayName(GetCraftingSkillName(craft))..': '..tostring(rank)
        requirements[#requirements+1]=text
        if level<rank then unmet[#unmet+1]=text end
    end
    local quality=GetItemLinkRecipeQualityRequirement(plan)
    if quality>0 and GetNonCombatBonus(NON_COMBAT_BONUS_PROVISIONING_RARITY_LEVEL)<quality then
        unmet[#unmet+1]=self:T('RC_QUALITY_REQUIRED')
    end
    return unmet,requirements
end
function A:RecipeRequirementRows(row)
    local plan=self:RecipeKnowledge(row).plan;local rows={}
    for i=1,GetItemLinkRecipeNumTradeskillRequirements(plan) do
        local craft,rank=GetItemLinkRecipeTradeskillRequirement(plan,i)
        rows[#rows+1]={text=self:RecipeDisplayName(GetCraftingSkillName(craft))..': '..rank,
            met=GetNonCombatBonus(GetNonCombatBonusLevelTypeForTradeskillType(craft))>=rank}
    end
    local quality=GetItemLinkRecipeQualityRequirement(plan)
    if quality>0 then rows[#rows+1]={text=self:T('RC_QUALITY_SKILL')..': '..quality,
        met=GetNonCombatBonus(NON_COMBAT_BONUS_PROVISIONING_RARITY_LEVEL)>=quality} end
    return rows
end
function A:RecipeEstimate(row)
    local e={ingredients={},cost=0,shopping=0,missingPrices=0,shoppingMissingPrices=0,missingMaterials=0,stockComplete=true,materialSale=0,missingSalePrices=0}
    local craft=row.craftRecipe
    local plan=not craft and self:RecipeKnowledge(row).plan
    local amounts,order={},{}
    local count=craft and craft.ingredients or GetItemLinkRecipeNumIngredients(plan)
    for i=1,count do
        local link,needed
        if craft then
            link=GetRecipeIngredientItemLink(craft.list,craft.index,i,LINK_STYLE_DEFAULT)
            needed=GetRecipeIngredientRequiredQuantity(craft.list,craft.index,i)
        else
            link=GetItemLinkRecipeIngredientItemLink(plan,i,LINK_STYLE_DEFAULT)
            local _,_,quantity=GetItemLinkRecipeIngredientInfo(plan,i);needed=quantity
        end
        local id=link and self.ValidId(GetItemLinkItemId(link))
        if id and valid(needed) and needed>0 then
            if not amounts[id] then amounts[id]={link=link,needed=0};order[#order+1]=id end
            amounts[id].needed=amounts[id].needed+needed
        else e.missingPrices=e.missingPrices+1;e.shoppingMissingPrices=e.shoppingMissingPrices+1;e.stockComplete=false end
    end
    if count==0 then e.missingPrices=e.missingPrices+1;e.shoppingMissingPrices=e.shoppingMissingPrices+1;e.stockComplete=false end
    for _,id in ipairs(order) do
        local material=amounts[id];local link=material.link
        -- Compare the current character's backpack, bank and craft bag only.
        -- Housing chests, other characters and furniture vault are not claimed.
        local bag,bank,craftBag=GetItemLinkStacks(link)
        local available=math.max(0,tonumber(bag) or 0)+math.max(0,tonumber(bank) or 0)+math.max(0,tonumber(craftBag) or 0)
        local missing=math.max(0,material.needed-available)
        local batches=math.floor(available/material.needed)
        e.materialBatches=e.materialBatches and math.min(e.materialBatches,batches) or batches
        local price,source=self:RecipeMarketQuote(link) -- acquisition costs never use own offers or sale fees
        local sale,saleSource=self:RecipeSaleQuote(link)
        if valid(sale) then e.materialSale=e.materialSale+sale*material.needed else e.missingSalePrices=e.missingSalePrices+1 end
        if not valid(price) then price=nil;e.missingPrices=e.missingPrices+1
            if missing>0 then e.shoppingMissingPrices=e.shoppingMissingPrices+1 end
        else e.cost=e.cost+price*material.needed;e.shopping=e.shopping+price*missing end
        e.missingMaterials=e.missingMaterials+missing
        e.ingredients[#e.ingredients+1]={id=id,link=link,name=title(link),needed=material.needed,
            available=available,missing=missing,price=price,source=source,sale=sale,saleSource=saleSource}
    end
    e.quantity=self:RecipeOutputQuantity(row,plan)
    if e.stockComplete and e.materialBatches and e.quantity then e.materialCapacity=e.materialBatches*e.quantity end
    local gross,source=self:RecipeSaleQuote(row.link,true)
    if valid(gross) then e.unit=gross;e.source=source end
    if e.unit and e.quantity then e.revenue=self:DisplayMaterialValue(e.unit*e.quantity) end
    if e.revenue and e.missingPrices==0 then e.profit=e.revenue-e.cost end
    if e.missingSalePrices==0 and e.stockComplete then e.materialRevenue=self:DisplayMaterialValue(e.materialSale) end
    if e.revenue and e.materialRevenue then e.saleDifference=e.revenue-e.materialRevenue end
    if e.revenue~=nil and e.shoppingMissingPrices==0 then e.afterShopping=e.revenue-e.shopping end
    return e
end
function A:InvalidateRecipeCatalog()
    self:RecipeCatalogState().knowledge={}
    if self.recipeCatalogWindow and not self.recipeCatalogWindow:IsHidden() then
        EVENT_MANAGER:RegisterForUpdate('ALTHarvestItemsRecipeCatalogRefresh',120,function()
            EVENT_MANAGER:UnregisterForUpdate('ALTHarvestItemsRecipeCatalogRefresh')
            if not self.recipeCatalogWindow:IsHidden() then self:RefreshRecipeCatalog() end
        end)
    end
end
function A:InitializeRecipeCatalog()
    local lib=LibCharacterKnowledge
    if self:RecipeCatalogLibraryReady() and lib.RegisterForCallback then
        lib.RegisterForCallback('ALTHarvestItemsRecipeCatalog',lib.EVENT_INITIALIZED,function()
            if self.recipeCatalogWindow and not self.recipeCatalogWindow:IsHidden() then self:BuildRecipeCatalog(true);self:RefreshRecipeCatalog() end
        end)
        lib.RegisterForCallback('ALTHarvestItemsRecipeCatalog',lib.EVENT_UPDATE_REFRESH,function() self:InvalidateRecipeCatalog() end)
    end
    EVENT_MANAGER:RegisterForEvent('ALTHarvestItemsRecipeLearned',EVENT_RECIPE_LEARNED,function() self:InvalidateRecipeCatalog() end)
    EVENT_MANAGER:RegisterForEvent('ALTHarvestItemsRecipeLearnedMany',EVENT_MULTIPLE_RECIPES_LEARNED,function() self:InvalidateRecipeCatalog() end)
    local refresh=function() self:InvalidateRecipeCatalog() end
    EVENT_MANAGER:RegisterForEvent('ALTHarvestItemsRecipeInventory',EVENT_INVENTORY_FULL_UPDATE,refresh)
    for _,bag in ipairs({BAG_BACKPACK,BAG_BANK,BAG_SUBSCRIBER_BANK,BAG_VIRTUAL}) do
        local name='ALTHarvestItemsRecipeBag'..bag
        EVENT_MANAGER:RegisterForEvent(name,EVENT_INVENTORY_SINGLE_SLOT_UPDATE,refresh)
        EVENT_MANAGER:AddFilterForEvent(name,EVENT_INVENTORY_SINGLE_SLOT_UPDATE,REGISTER_FILTER_BAG_ID,bag)
    end
end
local initialize=A.Initialize
function A:Initialize() initialize(self);self:InitializeRecipeCatalog() end
local prices=A.RefreshPrices
function A:RefreshPrices() prices(self);self:InvalidateRecipeCatalog() end
