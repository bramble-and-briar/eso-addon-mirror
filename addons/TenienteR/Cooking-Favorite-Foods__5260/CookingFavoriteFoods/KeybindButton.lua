-- Botón de favoritos en la barra de atajos de la mesa de cocina (después de "Fabricar").
-- Guarda la receta seleccionada como favorita o la quita si ya lo es.
local CFF = CookingFavoriteFoods

-- Acción definida en Bindings.xml; el jugador le asigna la tecla en Controles
local KEYBIND_ACTION = "COOKING_FAVORITE_FOODS_TOGGLE"
-- Posición del botón en la barra: después de "Fabricar"
local STRIP_INDEX = 2

-- Nombre de la acción en el menú de controles (debe existir antes de que el juego lea Bindings.xml)
ZO_CreateStringId("SI_BINDING_NAME_" .. KEYBIND_ACTION, CFF.L("KEYBIND_TOGGLE"))

--- El botón solo tiene sentido en comida, bebida y favoritos (no en pescado ni mobiliario)
local function IsButtonVisible()
    local filterType = PROVISIONER.filterType
    return filterType == PROVISIONER_SPECIAL_INGREDIENT_TYPE_SPICES
        or filterType == PROVISIONER_SPECIAL_INGREDIENT_TYPE_FLAVORING
        or filterType == CFF.FAVORITES_FILTER
end

--- Receta seleccionada que se puede marcar, o nil
local function GetSelectedRecipe()
    if not IsButtonVisible() then
        return nil
    end
    return PROVISIONER:GetRecipeData()
end

local function GetButtonName()
    local recipe = GetSelectedRecipe()
    if recipe and CFF.IsFavorite(recipe.resultItemId) then
        return CFF.L("REMOVE_FAVORITE")
    end
    return CFF.L("ADD_FAVORITE")
end

local function IsButtonEnabled()
    -- Durante la fabricación no se cambia la lista
    return not ZO_CraftingUtils_IsPerformingCraftProcess() and GetSelectedRecipe() ~= nil
end

local function OnButtonPressed()
    local recipe = GetSelectedRecipe()
    if not recipe or ZO_CraftingUtils_IsPerformingCraftProcess() then
        return
    end

    PlaySound(SOUNDS.DEFAULT_CLICK)

    if CFF.IsFavorite(recipe.resultItemId) then
        if PROVISIONER.filterType == CFF.FAVORITES_FILTER then
            CFF.SelectNeighborAfterRemoving(recipe)
        end
        CFF.RemoveFavorite(recipe.resultItemId)
    else
        CFF.AddFavorite(recipe.resultItemId)
    end

    if PROVISIONER.filterType == CFF.FAVORITES_FILTER then
        -- La lista cambia: el juego la vuelve a dibujar y actualiza la barra
        PROVISIONER:DirtyRecipeList()
    else
        KEYBIND_STRIP:UpdateKeybindButtonGroup(PROVISIONER.mainKeybindStripDescriptor)
    end
end

--- Añade el botón al grupo de atajos de la mesa de cocina.
-- Se inserta en la tabla antes de que la escena la registre en la barra.
function CFF.CreateKeybindButton()
    table.insert(PROVISIONER.mainKeybindStripDescriptor, STRIP_INDEX, {
        name = GetButtonName,
        keybind = KEYBIND_ACTION,
        visible = IsButtonVisible,
        enabled = IsButtonEnabled,
        callback = OnButtonPressed,
    })

    -- Al cambiar de pestaña se vuelve a evaluar si el botón se muestra
    ZO_PostHook(ZO_Provisioner, "OnTabFilterChanged", function()
        KEYBIND_STRIP:UpdateKeybindButtonGroup(PROVISIONER.mainKeybindStripDescriptor)
    end)
end
