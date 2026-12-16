-- Native keyboard recipe/template hover at all workbenches. Read-only economic
-- summary; no craft/action/camera/tooltip-C-method wrapper and no library scan.
local A=ALTHarvestItems
local function index(n) return type(n)=='number' and n>0 and n<math.huge and n==math.floor(n) end
function A:RecipeCraftingRow(list,recipe)
    if not index(list) or not index(recipe) then return end
    local _,_,ingredients=GetRecipeInfo(list,recipe)
    if type(ingredients)~='number' or ingredients<1 or ingredients==math.huge or ingredients~=math.floor(ingredients) then return end
    local link=GetRecipeResultItemLink(list,recipe,LINK_STYLE_DEFAULT)
    local id=link and self.ValidId(GetItemLinkItemId(link));if not id then return end
    local furniture=GetItemLinkFurnitureDataId(link)>0
    local kind=GetItemLinkItemType(link)
    if not furniture and kind~=ITEMTYPE_FOOD and kind~=ITEMTYPE_DRINK then return end
    return {id=id,link=link,name=self:RecipeDisplayName(GetItemLinkName(link)),mode=furniture and 'housing' or 'cooking',
        craftRecipe={list=list,index=recipe,ingredients=ingredients}}
end
function A:RecipeCraftingMouseEnter(control)
    if IsInGamepadPreferredMode() or GetCraftingInteractionType()==CRAFTING_TYPE_INVALID then return end
    local data=control.data;if type(data)~='table' then return end
    local row=self:RecipeCraftingRow(data.recipeListIndex,data.recipeIndex);if not row then return end
    -- Keep native requirement warnings when ESO already populated this tooltip.
    if not (control.enabled and (not control.meetsLevelReq or not control.meetsQualityReq)) then
        InitializeTooltip(InformationTooltip,control,RIGHT,-15,0)
    end
    InformationTooltip:AddLine(GetItemQualityColor(GetItemLinkDisplayQuality(row.link)):Colorize(row.name),'ZoFontWinH4')
    InformationTooltip:AddLine(self:T('INFO_TITLE'),'ZoFontWinH4',1,.82,.15)
    self:RecipeTradingPanel(InformationTooltip,row,self:RecipeEstimate(row))
end
local initialize=A.Initialize
function A:Initialize()
    initialize(self)
    if type(ZO_ProvisionerNavigationEntry_OnMouseEnter)=='function' then
        SecurePostHook(_G,'ZO_ProvisionerNavigationEntry_OnMouseEnter',function(control) self:RecipeCraftingMouseEnter(control) end)
    end
end
