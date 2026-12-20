-- Opción en el menú del clic derecho sobre el enlace de una comida o bebida (por ejemplo en el chat):
-- permite añadirla a favoritos o quitarla sin estar en la mesa.
local CFF = CookingFavoriteFoods

--- ID del objeto si el enlace es de una comida o bebida que se fabrica en la mesa de cocina;
-- nil en otro caso (las de tienda o recompensa nunca saldrían en la mesa)
local function GetDishItemId(link, linkType)
    if linkType ~= ITEM_LINK_TYPE then
        return nil
    end

    local itemType = GetItemLinkItemType(link)
    if itemType ~= ITEMTYPE_FOOD and itemType ~= ITEMTYPE_DRINK then
        return nil
    end

    -- Responde también para recetas que el personaje no conoce
    local itemId = GetItemLinkItemId(link)
    if GetRecipeInfoFromItemId(itemId) ~= CRAFTING_TYPE_PROVISIONING then
        return nil
    end
    return itemId
end

--- Refresca lo que pueda estar a la vista tras cambiar las favoritas
local function RefreshViews()
    PROVISIONER:DirtyRecipeList()
    KEYBIND_STRIP:UpdateKeybindButtonGroup(PROVISIONER.mainKeybindStripDescriptor)
    CFF.RefreshWindow()
end

-- El juego arma su menú en este mismo aviso y se registró antes: aquí solo se le añade una opción
local function OnLinkNotHandled(link, button, _, _, linkType)
    if button ~= MOUSE_BUTTON_INDEX_RIGHT then
        return
    end

    local itemId = GetDishItemId(link, linkType)
    if not itemId then
        return
    end

    if CFF.IsFavorite(itemId) then
        AddMenuItem(CFF.L("REMOVE_FAVORITE"), function()
            CFF.RemoveFavorite(itemId)
            RefreshViews()
        end)
    else
        AddMenuItem(CFF.L("ADD_FAVORITE"), function()
            CFF.AddFavorite(itemId, link)
            RefreshViews()
        end)
    end
    ShowMenu()
end

LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_NOT_HANDLED_EVENT, OnLinkNotHandled)
