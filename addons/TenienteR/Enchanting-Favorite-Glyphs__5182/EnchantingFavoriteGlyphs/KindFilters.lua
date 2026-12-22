-- Casillas "Armas", "Armaduras" y "Joyería" de la pestaña de favoritas.
-- Son excluyentes: el filtro es una sola variable (EFG.stationKind) con cuatro valores posibles:
-- nil (todas), EFG.KIND.WEAPON, EFG.KIND.ARMOR o EFG.KIND.JEWELRY. No se guarda: cada vez que
-- se vuelve a la pestaña de favoritas empieza en "todas".
local EFG = EnchantingFavoriteGlyphs

-- Posición de reserva respecto a "Solo misiones" (si no se encuentra la barra de pestañas)
local FALLBACK_FIRST_OFFSET_X = 180
local FALLBACK_SPACING_X = 110
-- Separación entre las casillas
local CHECKBOXES_GAP = 15

-- Casillas de izquierda a derecha
local kindCheckBoxes = {}

--- Alinea las casillas al borde derecho de la barra de pestañas (el borde del corazón)
local function AlignCheckBoxes(inventory)
    local tabs = inventory.control:GetNamedChild("Tabs")
    local anchor = inventory.questFilterCheckButton
    local right = tabs and tabs:GetRight() or 0
    local left = anchor:GetLeft()

    local offsets = {}
    if right > 0 and left > 0 then
        -- De derecha a izquierda: cada casilla termina donde empieza la siguiente, menos la separación
        local x = right - left
        for index = #kindCheckBoxes, 1, -1 do
            x = x - EFG.GetCheckBoxWidth(kindCheckBoxes[index].control)
            offsets[index] = x
            x = x - CHECKBOXES_GAP
        end
    else
        for index = 1, #kindCheckBoxes do
            offsets[index] = FALLBACK_FIRST_OFFSET_X + (index - 1) * FALLBACK_SPACING_X
        end
    end

    for index, kindCheckBox in ipairs(kindCheckBoxes) do
        kindCheckBox.control:ClearAnchors()
        kindCheckBox.control:SetAnchor(TOPLEFT, anchor, TOPLEFT, offsets[index], 0)
    end
end

--- Deja las casillas igual que el filtro
local function SyncCheckBoxes()
    for _, kindCheckBox in ipairs(kindCheckBoxes) do
        ZO_CheckButton_SetCheckState(kindCheckBox.control, EFG.stationKind == kindCheckBox.kind)
    end
end

local function SetKind(kind)
    EFG.stationKind = kind
    SyncCheckBoxes()
    EFG.RefreshFavoritesList()
end

local function CreateKindCheckBox(name, inventory, textKey, kind)
    local checkBox
    checkBox = EFG.CreateCheckBox(name, inventory.control, EFG.L(textKey), false, function()
        -- Marcar una desmarca las otras; desmarcar la activa vuelve a mostrar todas
        SetKind(ZO_CheckButton_IsChecked(checkBox) and kind or nil)
    end)
    checkBox:SetAnchor(TOPLEFT, inventory.questFilterCheckButton, TOPLEFT, 0, 0)

    -- Igual que "Solo misiones", se bloquean mientras se fabrica
    ZO_CraftingUtils_ConnectCheckBoxToCraftingProcess(checkBox)
    EFG.AddFavoritesTabControl(checkBox)

    kindCheckBoxes[#kindCheckBoxes + 1] = { control = checkBox, kind = kind }
end

function EFG.CreateKindFilters(inventory)
    if #kindCheckBoxes > 0 then
        return
    end

    CreateKindCheckBox("EnchantingFavoriteGlyphsWeaponOnly", inventory, "KIND_WEAPON_ONLY", EFG.KIND.WEAPON)
    CreateKindCheckBox("EnchantingFavoriteGlyphsArmorOnly", inventory, "KIND_ARMOR_ONLY", EFG.KIND.ARMOR)
    CreateKindCheckBox("EnchantingFavoriteGlyphsJewelryOnly", inventory, "KIND_JEWELRY_ONLY", EFG.KIND.JEWELRY)

    AlignCheckBoxes(inventory)
    -- El borde de la barra solo es fiable con la pestaña a la vista: se recalcula al entrar en ella
    local function OnTabChanged(self)
        if EFG.IsFavoritesTabActive() then
            AlignCheckBoxes(self)
        end
    end
    -- Se engancha la clase y no el objeto: así no se saltan los ganchos que otros addons
    -- (como Perfect Pixel) ponen en la clase
    ZO_PostHook(ZO_EnchantingInventory, "ChangeMode", OnTabChanged)

    -- Al salir de la pestaña de favoritas (o de Creación) el filtro se borra
    ZO_PostHook(ZO_EnchantingInventory, "ChangeFilter", function(self)
        OnTabChanged(self)
        if not EFG.IsFavoritesTabActive() and EFG.stationKind then
            EFG.stationKind = nil
            SyncCheckBoxes()
        end
    end)
end
