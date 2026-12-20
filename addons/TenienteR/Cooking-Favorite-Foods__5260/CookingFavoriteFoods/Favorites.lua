-- Datos de las favoritas: añadir, quitar y consultar.
-- La clave es el ID del plato o bebida resultante (resultItemId): no cambia entre personajes,
-- a diferencia de los índices de la receta.
local CFF = CookingFavoriteFoods

--- Posición del plato en la lista guardada, o nil si no es favorito
local function FindFavoriteIndex(itemId)
    for index, favorite in ipairs(CFF.sv.favorites) do
        if favorite.itemId == itemId then
            return index
        end
    end
end

function CFF.IsFavorite(itemId)
    return FindFavoriteIndex(itemId) ~= nil
end

function CFF.HasFavorites()
    return #CFF.sv.favorites > 0
end

--- Guarda el enlace del plato y los de sus ingredientes, para mostrarlos sin estar en la mesa
-- ni conocer la receta. Si ya los tiene o no se pueden leer, no hace nada.
function CFF.CompleteFavorite(favorite)
    if favorite.ingredients then
        return
    end

    local _, recipeListIndex, recipeIndex = GetRecipeInfoFromItemId(favorite.itemId)
    if not recipeListIndex then
        return
    end

    local link = GetRecipeResultItemLink(recipeListIndex, recipeIndex, LINK_STYLE_BRACKETS)
    local _, _, numIngredients = GetRecipeInfo(recipeListIndex, recipeIndex)
    local ingredients = {}
    for index = 1, numIngredients do
        ingredients[index] = GetRecipeIngredientItemLink(recipeListIndex, recipeIndex, index, LINK_STYLE_DEFAULT)
    end

    -- Sin conocer la receta el juego puede devolver datos vacíos: no se guardan a medias
    if link == "" or numIngredients == 0 or ingredients[1] == "" then
        return
    end
    favorite.link = link
    favorite.ingredients = ingredients
end

--- link es opcional: el enlace del plato cuando se añade desde un enlace
function CFF.AddFavorite(itemId, link)
    if CFF.IsFavorite(itemId) then
        return
    end

    -- El número solo sirve para ordenar; no se reutiliza al borrar otras favoritas
    CFF.sv.lastFavoriteId = CFF.sv.lastFavoriteId + 1
    local favorite = { id = CFF.sv.lastFavoriteId, itemId = itemId, link = link }
    CFF.CompleteFavorite(favorite)
    CFF.sv.favorites[#CFF.sv.favorites + 1] = favorite
end

function CFF.RemoveFavorite(itemId)
    local index = FindFavoriteIndex(itemId)
    if index then
        table.remove(CFF.sv.favorites, index)
    end
end
