-- Ganchos sobre la interfaz de cocina del teclado (PROVISIONER):
-- pestaña de favoritos y su lista.
local CFF = CookingFavoriteFoods

-- Descriptor de la pestaña: es una cadena, no coincide con ningún tipo de receta del juego
local FAVORITES_FILTER = "CookingFavoriteFoodsFavorites"
CFF.FAVORITES_FILTER = FAVORITES_FILTER
-- Pista para que el jugador descubra la ventana
local COMMAND_HINT = string.format(CFF.L("COMMAND_HINT"), CFF.COMMAND_TEXT)

local function CreateFavoritesTab()
    return {
        activeTabText = CFF.L("TAB_FAVORITES"),
        -- El tooltip de las pestañas de cocina sale de categoryName
        categoryName = CFF.L("TAB_FAVORITES") .. "\n" .. COMMAND_HINT,

        descriptor = FAVORITES_FILTER,
        normal = CFF.GetTexturePath("heart_up"),
        pressed = CFF.GetTexturePath("heart_down"),
        highlight = CFF.GetTexturePath("heart_over"),
        disabled = CFF.GetTexturePath("heart_disabled"),
        callback = function(tabData) PROVISIONER:OnTabFilterChanged(tabData) end,
    }
end

--- Indica si la receta pasa las casillas "Tengo ingredientes" y "Tengo habilidades".
-- No se usa DoesRecipePassFilter del juego: rechaza todo si la pestaña no coincide con el tipo de receta.
-- "Solo misiones" no se aplica en esta pestaña.
local function PassesFilters(provisioner, recipe, requireIngredients, requireSkills)
    if requireIngredients and recipe.maxIterationsForIngredients == 0 then
        return false
    end
    if requireSkills then
        return provisioner:PassesTradeskillLevelReqs(recipe.tradeskillsLevelReqs)
            and provisioner:PassesQualityLevelReq(recipe.qualityReq)
    end
    return true
end

--- Indica si la receta es una comida o bebida favorita que se prepara en esta mesa
local function IsFavoriteRecipe(recipe, craftingType)
    return recipe.requiredCraftingStationType == craftingType
        and (recipe.specialIngredientType == PROVISIONER_SPECIAL_INGREDIENT_TYPE_SPICES
            or recipe.specialIngredientType == PROVISIONER_SPECIAL_INGREDIENT_TYPE_FLAVORING)
        and CFF.IsFavorite(recipe.resultItemId)
end

--- Texto de la lista vacía
local function GetEmptyListText(knowsAnyFavorite)
    if knowsAnyFavorite then
        return GetString(SI_PROVISIONER_NONE_MATCHING_FILTER)
    end
    if CFF.HasFavorites() then
        return CFF.L("NONE_KNOWN")
    end
    -- Sin ninguna favorita se aprovecha para dar la pista del comando
    return CFF.L("NO_FAVORITES") .. "\n" .. COMMAND_HINT
end

-- Recetas visibles en la pestaña de favoritos, en el orden en que se ven
local visibleRecipes = {}
-- Plato que hay que dejar seleccionado en el próximo refresco
local pendingSelection

--- Se llama antes de quitar una favorita: deja seleccionada la receta vecina.
-- Sin esto, el árbol del juego salta a la primera receta de la lista.
-- Prefiere la siguiente de la misma categoría, luego la anterior (aunque sea de otra categoría).
function CFF.SelectNeighborAfterRemoving(recipe)
    for index, visible in ipairs(visibleRecipes) do
        if visible.resultItemId == recipe.resultItemId then
            local nextRecipe = visibleRecipes[index + 1]
            local neighbor = visibleRecipes[index - 1] or nextRecipe
            if nextRecipe and nextRecipe.recipeListIndex == recipe.recipeListIndex then
                neighbor = nextRecipe
            end
            pendingSelection = neighbor and neighbor.resultItemId
            return
        end
    end
end

--- Lista de la pestaña de favoritos, con los mismos nodos que la del juego.
-- No usa el original porque, sin recetas, este reinicia las tres casillas del juego.
local function RefreshFavoritesList(provisioner)
    local tree = provisioner.recipeTree
    tree:Reset()
    visibleRecipes = {}
    local nodeToSelect

    local knowsAnyFavorite = false
    local hasVisibleRecipes = false
    local requireIngredients = ZO_CheckButton_IsChecked(provisioner.haveIngredientsCheckBox)
    local requireSkills = ZO_CheckButton_IsChecked(provisioner.haveSkillsCheckBox)
    local craftingType = GetCraftingInteractionType()

    for _, recipeList in pairs(PROVISIONER_MANAGER:GetRecipeListData(craftingType)) do
        local parent
        for _, recipe in ipairs(recipeList.recipes) do
            if IsFavoriteRecipe(recipe, craftingType) then
                knowsAnyFavorite = true
                if PassesFilters(provisioner, recipe, requireIngredients, requireSkills) then
                    parent = parent or tree:AddNode("ZO_ProvisionerNavigationHeader", {
                        recipeListIndex = recipeList.recipeListIndex,
                        name = recipeList.recipeListName,
                        upIcon = recipeList.upIcon,
                        downIcon = recipeList.downIcon,
                        overIcon = recipeList.overIcon,
                    })
                    local node = tree:AddNode("ZO_ProvisionerNavigationEntry", recipe, parent)
                    visibleRecipes[#visibleRecipes + 1] = recipe
                    if recipe.resultItemId == pendingSelection then
                        nodeToSelect = node
                    end
                    hasVisibleRecipes = true
                end
            end
        end
    end

    tree:Commit(nodeToSelect)
    pendingSelection = nil

    provisioner.noRecipesLabel:SetHidden(hasVisibleRecipes)
    if not hasVisibleRecipes then
        provisioner.noRecipesLabel:SetText(GetEmptyListText(knowsAnyFavorite))
        -- Sin receta seleccionada, oculta los ingredientes y el resultado
        provisioner:RefreshRecipeDetails()
    end

    ZO_CheckButton_SetEnableState(provisioner.haveIngredientsCheckBox, knowsAnyFavorite)
    ZO_CheckButton_SetEnableState(provisioner.haveSkillsCheckBox, knowsAnyFavorite)
    -- "Solo misiones" no se usa en esta pestaña
    provisioner.isQuestItemCheckbox:SetHidden(true)
end

--- Instala todos los ganchos. Se llama una sola vez al cargar el addon.
function CFF.InstallHooks()
    if CFF.hooksInstalled then
        return
    end

    local tabs = PROVISIONER and ZO_Provisioner.PROVISIONING_SETTINGS.tabs
    if not tabs then
        error("ZO_Provisioner.PROVISIONING_SETTINGS.tabs not found")
    end

    local baseRefreshRecipeList = PROVISIONER.RefreshRecipeList
    PROVISIONER.RefreshRecipeList = function(self)
        if self.filterType == FAVORITES_FILTER then
            return RefreshFavoritesList(self)
        end
        self.isQuestItemCheckbox:SetHidden(false)
        return baseRefreshRecipeList(self)
    end

    -- Al final de la tabla: la primera entrada es la que el juego abre al llegar a la mesa,
    -- y la barra se dibuja de izquierda a derecha, así que queda en el extremo derecho.
    -- No hace falta reconstruir la barra: el juego la crea al interactuar con la mesa.
    table.insert(tabs, CreateFavoritesTab())
    CFF.CreateKeybindButton()

    CFF.hooksInstalled = true
end
