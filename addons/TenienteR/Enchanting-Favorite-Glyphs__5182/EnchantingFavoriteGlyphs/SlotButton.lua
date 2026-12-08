-- Botón de favoritos en la barra de atajos de la mesa de encantamiento (entre "Crear" y "Eliminar selecciones").
-- Guarda la combinación puesta como favorita o la quita si ya lo es. Solo se ve en modo Creación.
local EFG = EnchantingFavoriteGlyphs

-- Acción definida en Bindings.xml; el jugador le asigna la tecla en Controles
local KEYBIND_ACTION = "ENCHANTING_FAVORITE_GLYPHS_TOGGLE"
-- Posición del botón en la barra: después de "Crear"/"Extraer", antes de "Eliminar selecciones"
local STRIP_INDEX = 2

-- Nombre de la acción en el menú de controles (debe existir antes de que el juego lea Bindings.xml)
ZO_CreateStringId("SI_BINDING_NAME_" .. KEYBIND_ACTION, EFG.L("KEYBIND_NAME"))

--- Devuelve la combinación actual, su estado y si ya es favorita
local function GetCurrentState()
    local combination, status = EFG.GetCurrentCombination()
    return combination, status, combination ~= nil and EFG.IsFavorite(combination)
end

local function GetButtonName()
    local combination, _, isFavorite = GetCurrentState()
    if combination and isFavorite then
        return EFG.L("SLOT_BUTTON_REMOVE")
    end
    return EFG.L("SLOT_BUTTON_ADD")
end

local function IsButtonVisible()
    return ENCHANTING:GetEnchantingMode() == ENCHANTING_MODE_CREATION
end

local function IsButtonEnabled()
    return GetCurrentState() ~= nil
end

local function OnButtonPressed()
    local combination, status, isFavorite = GetCurrentState()
    if not combination then
        local key = "SLOT_BUTTON_INCOMPLETE"
        if status == EFG.COMBINATION_STATUS.UNKNOWN then
            key = "SLOT_BUTTON_UNKNOWN"
        end
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.NEGATIVE_CLICK, EFG.L(key))
        return
    end

    PlaySound(SOUNDS.DEFAULT_CLICK)

    if isFavorite then
        EFG.RemoveFavorite(combination)
    else
        EFG.AddFavorite(combination)
    end

    EFG.UpdateSlotButton()
    EFG.RefreshFavoritesList()
end

--- Refresca el nombre y el estado (activo/inactivo) del botón en la barra
function EFG.UpdateSlotButton()
    local descriptor = ENCHANTING.keybindStripDescriptor
    if KEYBIND_STRIP:HasKeybindButtonGroup(descriptor) then
        KEYBIND_STRIP:UpdateKeybindButtonGroup(descriptor)
    end
end

--- Añade el botón al grupo de atajos de la mesa de encantamiento.
-- Se inserta en la tabla antes de que la escena la registre en la barra.
-- El mismo grupo sirve para Creación, Extracción y Recetas; visible lo limita a Creación.
function EFG.CreateSlotButton()
    if EFG.slotButtonDescriptor then
        return
    end

    EFG.slotButtonDescriptor = {
        name = GetButtonName,
        keybind = KEYBIND_ACTION,
        visible = IsButtonVisible,
        enabled = IsButtonEnabled,
        callback = OnButtonPressed,
    }
    table.insert(ENCHANTING.keybindStripDescriptor, STRIP_INDEX, EFG.slotButtonDescriptor)

    -- El juego avisa de cualquier cambio en las ranuras con OnSlotChanged
    ZO_PostHook(ENCHANTING, "OnSlotChanged", EFG.UpdateSlotButton)
end
