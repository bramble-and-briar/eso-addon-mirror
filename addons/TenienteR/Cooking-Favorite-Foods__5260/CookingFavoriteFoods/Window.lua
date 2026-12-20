-- Ventana de consulta con las recetas favoritas (comando /cff).
-- Se registra como escena del juego: muestra el cursor, se cierra con ESC,
-- con el botón X y sola cuando el personaje se mueve o se abre otra escena.
local CFF = CookingFavoriteFoods

local WINDOW_WIDTH = 600
local WINDOW_HEIGHT = 700
-- Parte de la pantalla que la ventana puede ocupar como máximo (pantallas pequeñas)
local MAX_SCREEN_RATIO = 0.9
local TITLE_TOP_OFFSET = 16
-- Margen lateral del título para que no se superponga con el botón de cerrar
local TITLE_SIDE_MARGIN = 48
-- El alto de cada fila depende de sus ingredientes, con un mínimo para que quepa el icono
local MIN_ROW_HEIGHT = 72
local ROW_BOTTOM_PADDING = 8
-- Ingredientes en una columna, debajo del nombre
local INGREDIENT_LEFT = 74
local INGREDIENT_TOP = 34
local INGREDIENT_WIDTH = 458
local INGREDIENT_LINE_HEIGHT = 22
-- Fila de casillas entre el título y la lista
local CONTROLS_TOP_OFFSET = 54
local CONTROLS_SIDE_MARGIN = 24
local CHECKBOXES_GAP = 15
local LIST_TOP_OFFSET = 90
local LIST_SIDE_MARGIN = 20
local LIST_BOTTOM_MARGIN = 20
local INGREDIENT_TEXT = "|t22:22:%s|t %s %s"

-- Nombre del atajo (Controles > Addons) que abre la ventana; la acción está en Bindings.xml
ZO_CreateStringId("SI_BINDING_NAME_COOKING_FAVORITE_FOODS_OPEN_WINDOW", CFF.L("KEYBIND_OPEN_WINDOW"))

local list
local emptyLabel
-- Casillas de filtro de izquierda a derecha: { control, kind }
local kindCheckBoxes = {}
-- Filtro: nil (todas), ITEMTYPE_FOOD o ITEMTYPE_DRINK. No se guarda.
local windowKind

--- Alto de la fila de una receta con ese número de ingredientes
local function GetRowHeight(numIngredients)
    return zo_max(INGREDIENT_TOP + numIngredients * INGREDIENT_LINE_HEIGHT + ROW_BOTTOM_PADDING, MIN_ROW_HEIGHT)
end

--- La lista necesita un tipo de fila por cada alto; aquí, uno por número de ingredientes
local function GetRowDataType(numIngredients)
    return numIngredients + 1
end

--- Ajusta tamaño y posición: siempre se abre centrada y cabe en la pantalla
local function ResetWindowLayout(window)
    local width = zo_min(WINDOW_WIDTH, GuiRoot:GetWidth() * MAX_SCREEN_RATIO)
    local height = zo_min(WINDOW_HEIGHT, GuiRoot:GetHeight() * MAX_SCREEN_RATIO)
    window:SetDimensions(width, height)

    -- Al arrastrar la ventana el juego cambia su ancla, hay que limpiarla antes
    window:ClearAnchors()
    window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
end

--- Nombre de un objeto con el formato del juego (quita las marcas de género)
local function GetDisplayName(itemLink)
    return zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(itemLink))
end

--- Cantidad que tiene el jugador donde el juego busca ingredientes: mochila, banco y bolsa de materiales
local function GetOwnedCount(itemLink)
    local backpackCount, bankCount, craftBagCount = GetItemLinkStacks(itemLink)
    return backpackCount + bankCount + craftBagCount
end

--- Cantidad entre paréntesis; en rojo si no queda ninguno
local function GetOwnedCountText(itemLink)
    local count = GetOwnedCount(itemLink)
    local text = string.format("(%d)", count)
    if count == 0 then
        return ZO_ERROR_COLOR:Colorize(text)
    end
    return text
end

--- Etiqueta del ingrediente número index; se crea la primera vez que la fila la necesita
local function GetIngredientLabel(rowControl, index)
    local label = rowControl.ingredientLabels[index]
    if not label then
        label = WINDOW_MANAGER:CreateControl("$(parent)Ingredient" .. index, rowControl, CT_LABEL)
        label:SetFont("ZoFontGame")
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        label:SetDimensions(INGREDIENT_WIDTH, INGREDIENT_LINE_HEIGHT)
        label:SetAnchor(TOPLEFT, rowControl, TOPLEFT, INGREDIENT_LEFT,
            INGREDIENT_TOP + (index - 1) * INGREDIENT_LINE_HEIGHT)
        rowControl.ingredientLabels[index] = label
    end
    return label
end

--- Muestra los ingredientes y oculta las etiquetas que sobran de una fila reutilizada
local function SetIngredients(rowControl, ingredients)
    for index, ingredientLink in ipairs(ingredients) do
        local label = GetIngredientLabel(rowControl, index)
        label:SetText(string.format(INGREDIENT_TEXT, GetItemLinkIcon(ingredientLink), GetDisplayName(ingredientLink),
            GetOwnedCountText(ingredientLink)))
        label:SetHidden(false)
    end
    for index = #ingredients + 1, #rowControl.ingredientLabels do
        rowControl.ingredientLabels[index]:SetHidden(true)
    end
end

local function SetupRow(rowControl, data)
    local favorite = data.favorite
    rowControl.favorite = favorite
    rowControl:SetHeight(GetRowHeight(favorite.ingredients and #favorite.ingredients or 0))

    -- Sin enlace: este personaje no pudo leer los datos del plato
    if not favorite.link then
        rowControl.icon:SetTexture("EsoUI/Art/Icons/icon_missing.dds")
        rowControl.name:SetText(CFF.L("RECIPE_NO_DATA"))
        rowControl.name:SetColor(ZO_NORMAL_TEXT:UnpackRGBA())
        rowControl.message:SetText(CFF.L("LOG_IN_TO_LOAD"))
        SetIngredients(rowControl, {})
        return
    end

    rowControl.icon:SetTexture(GetItemLinkIcon(favorite.link))
    rowControl.name:SetText(GetDisplayName(favorite.link))
    rowControl.name:SetColor(GetInterfaceColor(INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS,
        GetItemLinkDisplayQuality(favorite.link)))
    -- Añadida desde un enlace sin conocer la receta: hay plato, pero faltan los ingredientes
    if favorite.ingredients then
        rowControl.message:SetText("")
    else
        rowControl.message:SetText(CFF.L("INGREDIENTS_PENDING"))
    end
    SetIngredients(rowControl, favorite.ingredients or {})
end

--- Limpia la fila cuando el juego la devuelve al pool
local function ResetRow(rowControl)
    rowControl:SetHidden(true)
    rowControl.highlight:SetHidden(true)
    rowControl.favorite = nil
end

local function GetEmptyListText()
    if windowKind == ITEMTYPE_FOOD then
        return CFF.L("NO_FAVORITE_FOODS")
    elseif windowKind == ITEMTYPE_DRINK then
        return CFF.L("NO_FAVORITE_DRINKS")
    end
    return CFF.L("NO_FAVORITES")
end

--- Rellena la lista, de la favorita más reciente a la más antigua
local function RefreshList()
    ZO_ScrollList_Clear(list)

    local data = ZO_ScrollList_GetDataList(list)
    for index = #CFF.sv.favorites, 1, -1 do
        local favorite = CFF.sv.favorites[index]
        CFF.CompleteFavorite(favorite)
        if not windowKind or (favorite.link and GetItemLinkItemType(favorite.link) == windowKind) then
            local numIngredients = favorite.ingredients and #favorite.ingredients or 0
            data[#data + 1] = ZO_ScrollList_CreateDataEntry(GetRowDataType(numIngredients), { favorite = favorite })
        end
    end

    ZO_ScrollList_Commit(list)
    emptyLabel:SetText(GetEmptyListText())
    emptyLabel:SetHidden(#data > 0)
end

--- Menú de una fila: enlazar el plato en el chat o quitarlo de favoritos
local function ShowRowMenu(rowControl)
    local favorite = rowControl.favorite

    ClearMenu()
    if favorite.link then
        AddMenuItem(GetString(SI_ITEM_ACTION_LINK_TO_CHAT), function()
            -- Solo deja el enlace escrito: el jugador elige el canal y pulsa Enter
            ZO_LinkHandler_InsertLink(zo_strformat(SI_TOOLTIP_ITEM_NAME, favorite.link))
        end)
    end
    AddMenuItem(CFF.L("REMOVE_FAVORITE"), function()
        CFF.RemoveFavorite(favorite.itemId)
        -- La pestaña de la mesa puede seguir dibujada con la receta quitada
        PROVISIONER:DirtyRecipeList()
        RefreshList()
    end)
    ShowMenu(rowControl)
end

--- Los dos botones del ratón abren el mismo menú
function CFF.OnFavoriteRowMouseUp(rowControl, button, upInside)
    if not upInside or not rowControl.favorite then
        return
    end
    if button == MOUSE_BUTTON_INDEX_LEFT or button == MOUSE_BUTTON_INDEX_RIGHT then
        ShowRowMenu(rowControl)
    end
end

--- Deja las casillas de filtro igual que la variable
local function SyncKindCheckBoxes()
    for _, kindCheckBox in ipairs(kindCheckBoxes) do
        ZO_CheckButton_SetCheckState(kindCheckBox.control, windowKind == kindCheckBox.kind)
    end
end

--- Crea una casilla de filtro; son excluyentes y sin ninguna marcada salen todas
local function CreateKindCheckBox(name, window, labelText, kind)
    local checkBox
    checkBox = CFF.CreateCheckBox(name, window, labelText, false, function()
        windowKind = ZO_CheckButton_IsChecked(checkBox) and kind or nil
        SyncKindCheckBoxes()
        RefreshList()
    end)
    kindCheckBoxes[#kindCheckBoxes + 1] = { control = checkBox, kind = kind }
end

--- Coloca las casillas alineadas a la derecha
local function LayoutControlRow(window)
    -- De derecha a izquierda: cada casilla termina donde empieza la siguiente, menos la separación
    local x = window:GetWidth() - CONTROLS_SIDE_MARGIN
    for index = #kindCheckBoxes, 1, -1 do
        local control = kindCheckBoxes[index].control
        x = x - CFF.GetCheckBoxWidth(control)
        control:ClearAnchors()
        control:SetAnchor(TOPLEFT, window, TOPLEFT, x, CONTROLS_TOP_OFFSET)
        x = x - CHECKBOXES_GAP
    end
end

--- Crea la ventana y la registra como escena
function CFF.InitWindow()
    -- La Dev y la estable usan nombres distintos para no chocar si se cargan a la vez
    local baseName = CFF.isDev and CFF.devName or CFF.name
    CFF.sceneName = baseName

    local window = WINDOW_MANAGER:CreateTopLevelWindow(baseName .. "Window")
    window:SetMouseEnabled(true)
    window:SetMovable(true)
    -- La posición no se guarda y al reabrir vuelve al centro, así que se puede sacar de la pantalla
    window:SetClampedToScreen(false)
    window:SetHidden(true)
    ResetWindowLayout(window)

    -- Fondo con la plantilla del juego
    WINDOW_MANAGER:CreateControlFromVirtual("$(parent)BG", window, "ZO_DefaultBackdrop")

    local title = WINDOW_MANAGER:CreateControl("$(parent)Title", window, CT_LABEL)
    title:SetFont("ZoFontWinH3")
    title:SetText(CFF.L("WINDOW_TITLE"))
    title:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    title:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    title:SetAnchor(TOPLEFT, window, TOPLEFT, TITLE_SIDE_MARGIN, TITLE_TOP_OFFSET)
    title:SetAnchor(TOPRIGHT, window, TOPRIGHT, -TITLE_SIDE_MARGIN, TITLE_TOP_OFFSET)

    -- Botón de cerrar con la plantilla del juego (ya se ancla arriba a la derecha)
    local closeButton = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)Close", window, "ZO_CloseButton")
    closeButton:SetHandler("OnClicked", function()
        SCENE_MANAGER:ShowBaseScene()
    end)

    CreateKindCheckBox("$(parent)FoodOnly", window,
        GetString("SI_PROVISIONERSPECIALINGREDIENTTYPE", PROVISIONER_SPECIAL_INGREDIENT_TYPE_SPICES), ITEMTYPE_FOOD)
    CreateKindCheckBox("$(parent)DrinkOnly", window,
        GetString("SI_PROVISIONERSPECIALINGREDIENTTYPE", PROVISIONER_SPECIAL_INGREDIENT_TYPE_FLAVORING), ITEMTYPE_DRINK)
    LayoutControlRow(window)

    list = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)List", window, "ZO_ScrollList")
    list:SetAnchor(TOPLEFT, window, TOPLEFT, LIST_SIDE_MARGIN, LIST_TOP_OFFSET)
    list:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, -LIST_SIDE_MARGIN, -LIST_BOTTOM_MARGIN)
    for numIngredients = 0, GetMaxRecipeIngredients() do
        ZO_ScrollList_AddDataType(list, GetRowDataType(numIngredients), "CookingFavoriteFoods_Row",
            GetRowHeight(numIngredients), SetupRow, nil, nil, ResetRow)
    end

    emptyLabel = WINDOW_MANAGER:CreateControl("$(parent)Empty", window, CT_LABEL)
    emptyLabel:SetFont("ZoFontGame")
    emptyLabel:SetAnchor(CENTER, list, CENTER, 0, 0)
    emptyLabel:SetHidden(true)

    -- El fragmento muestra y oculta la ventana; el grupo activa el cursor y el modo UI
    local fragment = ZO_SimpleSceneFragment:New(window)
    fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            ResetWindowLayout(window)
            LayoutControlRow(window)
            -- El filtro no se guarda: cada vez que se abre muestra todas
            windowKind = nil
            SyncKindCheckBoxes()
            RefreshList()
        end
    end)

    local scene = ZO_Scene:New(CFF.sceneName, SCENE_MANAGER)
    scene:AddFragment(fragment)
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW_NO_KEYBIND_STRIP)
end

--- Vuelve a dibujar la lista si la ventana está abierta
function CFF.RefreshWindow()
    if SCENE_MANAGER:IsShowing(CFF.sceneName) then
        RefreshList()
    end
end

--- Abre la ventana; si ya está abierta, vuelve a la escena base
function CFF.ToggleWindow()
    SCENE_MANAGER:Toggle(CFF.sceneName)
end
