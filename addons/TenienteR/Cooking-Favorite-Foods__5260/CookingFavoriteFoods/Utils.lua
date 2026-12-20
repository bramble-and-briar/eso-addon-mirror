-- Utilidades generales.
local CFF = CookingFavoriteFoods

local BRAND_COLOR = "|c37D5FA"
local CHAT_PREFIX = BRAND_COLOR .. "[" .. CFF.title .. "]|r "

-- El comando en el color del addon, para que resalte dentro de un texto
CFF.COMMAND_TEXT = BRAND_COLOR .. "/cff|r"

--- Escribe un mensaje en el chat con el prefijo del addon
function CFF.Print(text)
    d(CHAT_PREFIX .. text)
end

--- Ruta de una textura del addon.
-- La carpeta cambia según la versión cargada (CookingFavoriteFoods o CookingFavoriteFoodsDev).
function CFF.GetTexturePath(fileName)
    local folderName = CFF.isDev and CFF.devName or CFF.name
    return string.format("%s/textures/%s.dds", folderName, fileName)
end

-- Separación entre el cuadro de una casilla y su texto
local CHECKBOX_LABEL_GAP = 4

--- Crea una casilla con la plantilla del juego.
-- El estado inicial se pone antes de asignar la función, para que no se dispare al crearla.
function CFF.CreateCheckBox(name, parent, labelText, isChecked, onToggle)
    local checkBox = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_CheckButton")
    ZO_CheckButton_SetLabelText(checkBox, labelText)
    ZO_CheckButton_SetCheckState(checkBox, isChecked)
    ZO_CheckButton_SetToggleFunction(checkBox, onToggle)
    return checkBox
end

--- Ancho que ocupa una casilla con su texto (cuadro + separación + texto)
function CFF.GetCheckBoxWidth(checkBox)
    local label = checkBox.label or checkBox:GetNamedChild("Label")
    local labelWidth = label and label:GetTextWidth() or 0
    return checkBox:GetWidth() + CHECKBOX_LABEL_GAP + labelWidth
end
