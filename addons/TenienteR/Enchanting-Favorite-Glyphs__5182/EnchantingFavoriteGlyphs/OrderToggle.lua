-- Controles propios de la pestaña de favoritas: casilla "Añadir al principio / al final"
-- (ocupa el sitio de "Solo misiones", que ahí no hace nada) y las casillas de KindFilters.lua.
-- Solo se ven en esa pestaña.
local EFG = EnchantingFavoriteGlyphs

local TOGGLE_NAME = "EnchantingFavoriteGlyphsOrderToggle"

-- Controles que solo se ven en la pestaña de favoritas
local favoritesTabControls = {}

local function GetToggleLabel(isNewestFirst)
    return EFG.L(isNewestFirst and "ORDER_NEWEST_FIRST" or "ORDER_NEWEST_LAST")
end

--- Registra un control que solo debe verse en la pestaña de favoritas
function EFG.AddFavoritesTabControl(control)
    control:SetHidden(true)
    favoritesTabControls[#favoritesTabControls + 1] = control
end

--- Enseña los controles propios en la pestaña de favoritas y "Solo misiones" en las demás.
-- "Solo misiones" solo se toca en Creación: en Extracción el juego la oculta y debe seguir oculta.
function EFG.UpdateFilterControls(inventory)
    if not EFG.orderToggle then
        return
    end

    local isFavoritesTab = EFG.IsFavoritesTabActive()
    if ENCHANTING:GetEnchantingMode() == ENCHANTING_MODE_CREATION then
        inventory.questFilterCheckButton:SetHidden(isFavoritesTab)
    end
    for _, control in ipairs(favoritesTabControls) do
        control:SetHidden(not isFavoritesTab)
    end
end

function EFG.CreateOrderToggle(inventory)
    if EFG.orderToggle then
        return
    end

    local toggle
    toggle = EFG.CreateCheckBox(TOGGLE_NAME, inventory.control, GetToggleLabel(EFG.IsNewestFirst()),
        EFG.IsNewestFirst(), function()
            local isNewestFirst = ZO_CheckButton_IsChecked(toggle)
            EFG.SetNewestFirst(isNewestFirst)
            ZO_CheckButton_SetLabelText(toggle, GetToggleLabel(isNewestFirst))
            EFG.RefreshFavoritesList()
        end)
    -- Misma posición que "Solo misiones"
    toggle:SetAnchor(TOPLEFT, inventory.questFilterCheckButton, TOPLEFT, 0, 0)

    -- Igual que "Solo misiones", se bloquea mientras se fabrica
    ZO_CraftingUtils_ConnectCheckBoxToCraftingProcess(toggle)

    EFG.AddFavoritesTabControl(toggle)
    EFG.orderToggle = toggle

    -- Al cambiar de pestaña o de modo el juego vuelve a mostrar u ocultar "Solo misiones".
    -- ChangeMode llama a ChangeFilter y después muestra "Solo misiones": por eso hacen falta los dos.
    -- Se engancha la clase y no el objeto: así no se saltan los ganchos que otros addons
    -- (como Perfect Pixel) ponen en la clase
    ZO_PostHook(ZO_EnchantingInventory, "ChangeFilter", EFG.UpdateFilterControls)
    ZO_PostHook(ZO_EnchantingInventory, "ChangeMode", EFG.UpdateFilterControls)
    EFG.UpdateFilterControls(inventory)
end
