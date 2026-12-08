-- Ganchos sobre la interfaz de encantamiento del teclado (ENCHANTING):
-- pestaña de favoritas y su lista de filas.
local EFG = EnchantingFavoriteGlyphs

-- Descriptor de la pestaña: no coincide con ningún tipo de runa del juego
local FAVORITES_FILTER = "EnchantingFavoriteGlyphsFavorites"
EFG.FAVORITES_FILTER = FAVORITES_FILTER
-- Tipo de dato de la lista; el juego usa 1 para las runas
local FAVORITE_DATA_TYPE = 100
local FAVORITE_ROW_TEMPLATE = "EnchantingFavoriteGlyphs_Row"
local FAVORITE_ROW_HEIGHT = 90
-- La ventana de consulta (Window.lua) usa las mismas filas
EFG.FAVORITE_ROW_TEMPLATE = FAVORITE_ROW_TEMPLATE
EFG.FAVORITE_ROW_HEIGHT = FAVORITE_ROW_HEIGHT
local DEFAULT_NAME_QUALITY = ITEM_DISPLAY_QUALITY_MAGIC or 2
-- Fila de una favorita que no se puede preparar, y color de la runa que falta o no se puede usar
local UNAVAILABLE_ROW_ALPHA = 0.5
local UNAVAILABLE_RUNE_COLOR = { 0.85, 0.3, 0.3 }

--- Indica si está abierta la pestaña de favoritas.
-- En Extracción, ChangeFilter no actualiza filterType: por eso se comprueba también el modo.
function EFG.IsFavoritesTabActive()
    local inventory = ENCHANTING and ENCHANTING.inventory
    return inventory ~= nil
        and ENCHANTING:GetEnchantingMode() == ENCHANTING_MODE_CREATION
        and inventory.filterType == FAVORITES_FILTER
end

local function CreateFavoritesTab(inventory)
    local favoritesTab = inventory:CreateNewTabFilterData(
        FAVORITES_FILTER,
        EFG.L("TAB_FAVORITES"),
        EFG.GetTexturePath("heart_up"),
        EFG.GetTexturePath("heart_down"),
        EFG.GetTexturePath("heart_over"),
        EFG.GetTexturePath("heart_disabled")
    )
    -- El título de la pestaña no cambia; solo el tooltip lleva la pista del comando
    favoritesTab.tooltipText = EFG.L("TAB_FAVORITES_TOOLTIP") .. "\n" .. EFG.L("COMMAND_HINT")
    return favoritesTab
end

--- Indica si la lista de pestañas es la del modo Creación (la única que trae la pestaña de aspecto)
local function IsCreationTabList(filterData)
    for _, data in ipairs(filterData) do
        if data.descriptor == ENCHANTING_RUNE_ASPECT then
            return true
        end
    end
    return false
end

--- Añade la pestaña de favoritas cada vez que el juego crea las pestañas del modo Creación.
-- ZO_EnchantingInventory:ChangeMode las vuelve a crear en cada cambio de modo. La de favoritas va
-- la primera: el menú se ancla a la derecha, así que queda en el extremo derecho.
-- Después ChangeMode llama a SetActiveFilterByDescriptor(filterType), que recuerda la pestaña elegida.
local function InstallTabs(inventory)
    local baseSetFilters = inventory.SetFilters
    inventory.SetFilters = function(self, filterData)
        if IsCreationTabList(filterData) then
            local tabs = { CreateFavoritesTab(self) }
            for _, data in ipairs(filterData) do
                tabs[#tabs + 1] = data
            end
            filterData = tabs
        end
        return baseSetFilters(self, filterData)
    end
end

--- Dibuja una fila de favorita con los datos de EFG.GetFavoriteRows()
local function SetupFavoriteRow(rowControl, data)
    rowControl.favoriteData = data

    rowControl.icon:SetTexture(data.icon)
    rowControl.name:SetText(data.name)
    local nameRed, nameGreen, nameBlue = GetInterfaceColor(INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS,
        data.displayQuality or DEFAULT_NAME_QUALITY)
    rowControl.name:SetColor(nameRed, nameGreen, nameBlue, 1)

    rowControl:SetAlpha(data.problems and UNAVAILABLE_ROW_ALPHA or 1)

    local textRed, textGreen, textBlue = GetInterfaceColor(INTERFACE_COLOR_TYPE_ITEM_TOOLTIP, ITEM_TOOLTIP_COLOR_ACCENT)
    for index, label in ipairs(rowControl.runeLabels) do
        local rune = data.runes[index]
        if rune then
            label:SetHidden(false)
            label:SetText(rune.name)
            if rune.isUnavailable then
                label:SetColor(UNAVAILABLE_RUNE_COLOR[1], UNAVAILABLE_RUNE_COLOR[2], UNAVAILABLE_RUNE_COLOR[3], 1)
            elseif rune.displayQuality then
                label:SetColor(GetInterfaceColor(INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS, rune.displayQuality))
            else
                label:SetColor(textRed, textGreen, textBlue, 1)
            end
            label.icon:SetTexture(rune.icon)
        else
            label:SetHidden(true)
        end
    end
end

EFG.SetupFavoriteRow = SetupFavoriteRow

--- Limpia la fila cuando el juego la devuelve al pool.
--- Al pasar un reset propio, el juego ya no aplica el suyo, así que hay que ocultar la fila aquí
local function ResetFavoriteRow(rowControl)
    if rowControl.isShowingTooltip then
        rowControl.isShowingTooltip = false
        ClearTooltip(InformationTooltip)
    end

    rowControl:SetHidden(true)
    rowControl.favoriteData = nil
    rowControl.highlight:SetHidden(true)
end
EFG.ResetFavoriteRow = ResetFavoriteRow

--- Texto de la lista vacía: depende del filtro de tipo
local function GetEmptyListText()
    local text = EFG.GetNoFavoritesText(EFG.stationKind)
    if EFG.stationKind == nil then
        -- Sin filtro: de verdad no hay ninguna favorita, se aprovecha para dar la pista del comando
        return text .. "\n" .. EFG.L("COMMAND_HINT")
    end
    return text
end

-- Filtro que no añade ninguna runa a la lista (solo interesa la lista de runas disponibles)
local function RejectAllItems()
    return false
end

--- Sustituye Refresh y SortData de la lista solo mientras está activa la pestaña de favoritas
local function InstallListOverrides(inventory)
    local baseRefresh = inventory.Refresh
    inventory.Refresh = function(self, data)
        if not EFG.IsFavoritesTabActive() then
            return baseRefresh(self, data)
        end

        -- Lo mismo que hace el Refresh del juego con las ranuras: si una runa colocada se ha agotado
        -- (por ejemplo al fabricar), OnInventoryUpdate la quita de su ranura y actualiza
        -- el tooltip de resultado y la multifabricación
        local validItemIds = self:EnumerateInventorySlotsAndAddToScrollData(ZO_Enchanting_IsEnchantingItem,
            RejectAllItems, nil, {})
        self.owner:OnInventoryUpdate(validItemIds)
        self.owner:UpdateQuestPins(self.questRunes, self.hasRecipesForQuest)

        for _, favorite in ipairs(EFG.GetFavoriteRows({ kind = EFG.stationKind })) do
            data[#data + 1] = ZO_ScrollList_CreateDataEntry(FAVORITE_DATA_TYPE, favorite)
        end

        self:SetNoItemLabelText(GetEmptyListText())
        self:SetNoItemLabelHidden(#data > 0)
    end

    -- El orden de las favoritas lo decide EFG.GetFavoriteRows, no el criterio de orden del juego
    local baseSortData = inventory.SortData
    inventory.SortData = function(self)
        if not EFG.IsFavoritesTabActive() then
            return baseSortData(self)
        end
    end
end

--- Vuelve a dibujar la lista si está abierta la pestaña de favoritas (tras añadir o quitar una)
function EFG.RefreshFavoritesList()
    if EFG.IsFavoritesTabActive() then
        ENCHANTING.inventory:HandleDirtyEvent()
    end
end

--- Muestra el tooltip de la fila: el texto completo de la etiqueta si está cortado
-- y los motivos por los que no se puede preparar. Si no hay nada que decir, no muestra nada.
local function ShowRowTooltip(rowControl, label)
    local lines = {}

    if label and label:WasTruncated() then
        lines[#lines + 1] = label:GetText()
    end

    local problems = rowControl.favoriteData and rowControl.favoriteData.problems
    if problems then
        lines[#lines + 1] = EFG.GetProblemsText(problems)
    end

    if #lines == 0 then
        return
    end

    -- A la izquierda de la fila: la lista está a la derecha de la pantalla
    rowControl.isShowingTooltip = true
    InitializeTooltip(InformationTooltip, rowControl, RIGHT, -10, 0)
    SetTooltipText(InformationTooltip, table.concat(lines, "\n\n"))
end

--- label es la etiqueta bajo el ratón, o nil si el ratón está sobre la fila
function EFG.OnFavoriteRowMouseEnter(rowControl, label)
    rowControl.highlight:SetHidden(false)
    ShowRowTooltip(rowControl, label)
end

function EFG.OnFavoriteRowMouseExit(rowControl)
    rowControl.highlight:SetHidden(true)

    if rowControl.isShowingTooltip then
        rowControl.isShowingTooltip = false
        ClearTooltip(InformationTooltip)
    end
end

--- Quita una favorita de la lista y refresca la pantalla
local function RemoveFavoriteFromList(favorite)
    EFG.RemoveFavorite(favorite)
    EFG.RefreshFavoritesList()
    EFG.UpdateSlotButton()
end

--- Menú del clic derecho sobre una fila: permite quitarla de favoritos
local function ShowFavoriteRowMenu(rowControl)
    local favorite = rowControl.favoriteData.favorite

    ClearMenu()
    AddMenuItem(EFG.L("SLOT_BUTTON_REMOVE"), function()
        RemoveFavoriteFromList(favorite)
    end)
    ShowMenu(rowControl)
end

function EFG.OnFavoriteRowMouseUp(rowControl, button, upInside)
    if not upInside or not rowControl.favoriteData then
        return
    end

    -- Las filas de la ventana de consulta traen su propio manejador
    if rowControl.mouseUpHandler then
        rowControl.mouseUpHandler(rowControl, button, upInside)
        return
    end

    if button == MOUSE_BUTTON_INDEX_LEFT then
        EFG.OnFavoriteSelected(rowControl.favoriteData)
    elseif button == MOUSE_BUTTON_INDEX_RIGHT then
        ShowFavoriteRowMenu(rowControl)
    end
end

--- Instala todos los ganchos. Se llama una sola vez al cargar el addon.
function EFG.InstallHooks()
    if EFG.hooksInstalled then
        return
    end

    local inventory = ENCHANTING and ENCHANTING.inventory
    if not inventory then
        error("ENCHANTING.inventory not found")
    end

    InstallTabs(inventory)
    ZO_ScrollList_AddDataType(inventory.list, FAVORITE_DATA_TYPE, FAVORITE_ROW_TEMPLATE, FAVORITE_ROW_HEIGHT,
        SetupFavoriteRow, nil, nil, ResetFavoriteRow)
    InstallListOverrides(inventory)
    EFG.CreateOrderToggle(inventory)
    EFG.CreateKindFilters(inventory)
    EFG.CreateSlotButton()

    EFG.hooksInstalled = true
end
