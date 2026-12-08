-- Ventana de consulta con los glifos favoritos (comando /efg).
-- Se registra como escena del juego: muestra el cursor, se cierra con ESC,
-- con el botón X y sola cuando el personaje se mueve.
local EFG = EnchantingFavoriteGlyphs

local WINDOW_WIDTH = 600
local WINDOW_HEIGHT = 700
-- Parte de la pantalla que la ventana puede ocupar como máximo (pantallas pequeñas)
local MAX_SCREEN_RATIO = 0.9
local TITLE_TOP_OFFSET = 16
-- Margen lateral del título para que no se superponga con el botón de cerrar
local TITLE_SIDE_MARGIN = 48
-- Tipo de dato de la lista de la ventana (es una lista propia, no comparte pool con la de la mesa)
local ROW_DATA_TYPE = 1
-- Fila de casillas entre el título y la lista
local CONTROLS_TOP_OFFSET = 54
local CONTROLS_SIDE_MARGIN = 24
local CHECKBOXES_GAP = 15
local LIST_TOP_OFFSET = 90
local LIST_SIDE_MARGIN = 20
local LIST_BOTTOM_MARGIN = 20

-- Nombre del atajo (Controles > Addons) que abre la ventana; la acción está en Bindings.xml
ZO_CreateStringId("SI_BINDING_NAME_ENCHANTING_FAVORITE_GLYPHS_OPEN_WINDOW", EFG.L("KEYBIND_OPEN_WINDOW"))

local list
local emptyLabel
local translationsCheckBox
-- Casillas de filtro de izquierda a derecha: { control, kind }
local kindCheckBoxes = {}
-- Filtro de la ventana: nil (todas) o un valor de EFG.KIND. No se guarda.
local windowKind

--- Ajusta tamaño y posición: siempre se abre centrada y cabe en la pantalla
local function ResetWindowLayout(window)
    local width = zo_min(WINDOW_WIDTH, GuiRoot:GetWidth() * MAX_SCREEN_RATIO)
    local height = zo_min(WINDOW_HEIGHT, GuiRoot:GetHeight() * MAX_SCREEN_RATIO)
    window:SetDimensions(width, height)

    -- Al arrastrar la ventana el juego cambia su ancla, hay que limpiarla antes
    window:ClearAnchors()
    window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
end

--- Texto de la opción: el del propio juego, así sale en el idioma del cliente
local function GetLinkInChatText()
    if SI_ITEM_ACTION_LINK_TO_CHAT then
        return GetString(SI_ITEM_ACTION_LINK_TO_CHAT)
    end
    return EFG.L("LINK_IN_CHAT")
end

--- Nombre de la runa; con la casilla marcada, también su traducción si el personaje la conoce.
-- Ejemplo: "Denara (Mayor)"
local function GetRuneShareName(runeName, runeLink)
    if not EFG.sv.includeTranslations then
        return runeName
    end

    local known, translation = GetItemLinkEnchantingRuneName(runeLink)
    if not known or not translation or translation == "" then
        return runeName
    end
    return string.format("%s (%s)", runeName, zo_strformat("<<1>>", translation))
end

--- Mensaje del chat: nombre del glifo y sus runas en el orden de las ranuras.
-- Ejemplo: "Glifo mayor de escarcha: Denara, Dekeipa, Denata"
local function BuildShareText(rowData)
    local runeLinks = EFG.GetFavoriteRuneLinks(rowData.favorite)
    local runeNames = {}
    for index, rune in ipairs(rowData.runes) do
        runeNames[index] = GetRuneShareName(rune.name, runeLinks[index])
    end
    return string.format("%s: %s", rowData.name, table.concat(runeNames, ", "))
end

--- Menú de una fila de la ventana, con una sola opción: dejar el glifo escrito en el chat
local function ShowRowMenu(rowControl)
    local rowData = rowControl.favoriteData

    ClearMenu()
    AddMenuItem(GetLinkInChatText(), function()
        -- Solo deja el texto escrito: el jugador elige el canal y pulsa Enter
        CHAT_SYSTEM:StartTextEntry(BuildShareText(rowData))
    end)
    ShowMenu(rowControl)
end

--- Los dos botones del ratón abren el mismo menú
local function OnRowMouseUp(rowControl, button)
    if button == MOUSE_BUTTON_INDEX_LEFT or button == MOUSE_BUTTON_INDEX_RIGHT then
        ShowRowMenu(rowControl)
    end
end

--- Dibuja una fila con el mismo aspecto que en la pestaña de la mesa
local function SetupRow(rowControl, data)
    -- Al hacer clic, las filas de la ventana no hacen lo mismo que las de la mesa
    rowControl.mouseUpHandler = OnRowMouseUp
    EFG.SetupFavoriteRow(rowControl, data)
end

--- Rellena la lista con las favoritas, en el orden elegido en la pestaña de la mesa
local function RefreshList()
    ZO_ScrollList_Clear(list)
    emptyLabel:SetText(EFG.GetNoFavoritesText(windowKind))

    local data = ZO_ScrollList_GetDataList(list)
    -- Es una ventana de consulta: no importa si se puede preparar o no
    for _, favorite in ipairs(EFG.GetFavoriteRows({ skipProblems = true, kind = windowKind })) do
        data[#data + 1] = ZO_ScrollList_CreateDataEntry(ROW_DATA_TYPE, favorite)
    end

    ZO_ScrollList_Commit(list)
    emptyLabel:SetHidden(#data > 0)
end

--- Deja las casillas de filtro igual que la variable
local function SyncKindCheckBoxes()
    for _, kindCheckBox in ipairs(kindCheckBoxes) do
        ZO_CheckButton_SetCheckState(kindCheckBox.control, windowKind == kindCheckBox.kind)
    end
end

local function SetWindowKind(kind)
    windowKind = kind
    SyncKindCheckBoxes()
    RefreshList()
end

--- Crea una casilla de filtro; son excluyentes, como en la mesa
local function CreateKindCheckBox(name, window, textKey, kind)
    local checkBox
    checkBox = EFG.CreateCheckBox(name, window, EFG.L(textKey), false, function()
        SetWindowKind(ZO_CheckButton_IsChecked(checkBox) and kind or nil)
    end)
    kindCheckBoxes[#kindCheckBoxes + 1] = { control = checkBox, kind = kind }
end

--- Coloca la fila de casillas: "Añadir traducciones" a la izquierda y los filtros a la derecha
local function LayoutControlRow(window)
    translationsCheckBox:ClearAnchors()
    translationsCheckBox:SetAnchor(TOPLEFT, window, TOPLEFT, CONTROLS_SIDE_MARGIN, CONTROLS_TOP_OFFSET)

    -- De derecha a izquierda: cada casilla termina donde empieza la siguiente, menos la separación
    local x = window:GetWidth() - CONTROLS_SIDE_MARGIN
    for index = #kindCheckBoxes, 1, -1 do
        local control = kindCheckBoxes[index].control
        x = x - EFG.GetCheckBoxWidth(control)
        control:ClearAnchors()
        control:SetAnchor(TOPLEFT, window, TOPLEFT, x, CONTROLS_TOP_OFFSET)
        x = x - CHECKBOXES_GAP
    end
end

--- Crea la ventana y la registra como escena
function EFG.InitWindow()
    -- La Dev y la estable usan nombres distintos para no chocar si se cargan a la vez
    local baseName = EFG.isDev and EFG.devName or EFG.name
    EFG.sceneName = baseName

    local window = WINDOW_MANAGER:CreateTopLevelWindow(baseName .. "Window")
    window:SetMouseEnabled(true)
    window:SetMovable(true)
    -- La posición no se guarda y al reabrir vuelve al centro, así que se puede sacar de la pantalla
    window:SetClampedToScreen(false)
    window:SetHidden(true)
    ResetWindowLayout(window)

    -- Fondo con la plantilla del juego (sobresale 8 px de la ventana)
    WINDOW_MANAGER:CreateControlFromVirtual("$(parent)BG", window, "ZO_DefaultBackdrop")

    local title = WINDOW_MANAGER:CreateControl("$(parent)Title", window, CT_LABEL)
    title:SetFont("ZoFontWinH3")
    title:SetText(EFG.L("WINDOW_TITLE"))
    title:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    title:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    title:SetAnchor(TOPLEFT, window, TOPLEFT, TITLE_SIDE_MARGIN, TITLE_TOP_OFFSET)
    title:SetAnchor(TOPRIGHT, window, TOPRIGHT, -TITLE_SIDE_MARGIN, TITLE_TOP_OFFSET)

    -- Botón de cerrar con la plantilla del juego (ya se ancla arriba a la derecha)
    local closeButton = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)Close", window, "ZO_CloseButton")
    closeButton:SetHandler("OnClicked", function()
        SCENE_MANAGER:ShowBaseScene()
    end)

    translationsCheckBox = EFG.CreateCheckBox("$(parent)Translations", window, EFG.L("INCLUDE_TRANSLATIONS"),
        EFG.sv.includeTranslations, function()
            EFG.sv.includeTranslations = ZO_CheckButton_IsChecked(translationsCheckBox)
        end)
    CreateKindCheckBox("$(parent)WeaponOnly", window, "KIND_WEAPON_ONLY", EFG.KIND.WEAPON)
    CreateKindCheckBox("$(parent)ArmorOnly", window, "KIND_ARMOR_ONLY", EFG.KIND.ARMOR)
    CreateKindCheckBox("$(parent)JewelryOnly", window, "KIND_JEWELRY_ONLY", EFG.KIND.JEWELRY)
    LayoutControlRow(window)

    list = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)List", window, "ZO_ScrollList")
    list:SetAnchor(TOPLEFT, window, TOPLEFT, LIST_SIDE_MARGIN, LIST_TOP_OFFSET)
    list:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, -LIST_SIDE_MARGIN, -LIST_BOTTOM_MARGIN)
    ZO_ScrollList_AddDataType(list, ROW_DATA_TYPE, EFG.FAVORITE_ROW_TEMPLATE, EFG.FAVORITE_ROW_HEIGHT,
        SetupRow, nil, nil, EFG.ResetFavoriteRow)

    emptyLabel = WINDOW_MANAGER:CreateControl("$(parent)Empty", window, CT_LABEL)
    emptyLabel:SetFont("ZoFontGame")
    emptyLabel:SetText(EFG.L("NO_FAVORITES"))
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
            ZO_CheckButton_SetCheckState(translationsCheckBox, EFG.sv.includeTranslations)
            RefreshList()
        end
    end)

    local scene = ZO_Scene:New(EFG.sceneName, SCENE_MANAGER)
    scene:AddFragment(fragment)
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW_NO_KEYBIND_STRIP)

    EFG.window = window
    EFG.scene = scene
end

--- Abre la ventana; si ya está abierta, vuelve a la escena base
function EFG.ToggleWindow()
    SCENE_MANAGER:Toggle(EFG.sceneName)
end
