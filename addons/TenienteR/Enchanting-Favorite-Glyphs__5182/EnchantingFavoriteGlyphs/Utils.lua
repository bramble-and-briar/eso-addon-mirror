-- Utilidades generales.
local EFG = EnchantingFavoriteGlyphs

local CHAT_PREFIX = "[Enchanting Favorite Glyphs] "
-- Separación entre el cuadro de una casilla y su texto
local CHECKBOX_LABEL_GAP = 4

--- Escribe un mensaje en el chat con el prefijo del addon
function EFG.Print(text)
    d(CHAT_PREFIX .. text)
end

--- Ruta de una textura del addon.
-- La carpeta cambia según la versión cargada (EnchantingFavoriteGlyphs o EnchantingFavoriteGlyphsDev).
function EFG.GetTexturePath(fileName)
    local folderName = EFG.isDev and EFG.devName or EFG.name
    return string.format("%s/textures/%s.dds", folderName, fileName)
end

--- Crea una casilla con la plantilla del juego.
-- El estado inicial se pone antes de asignar la función, para que no se dispare al crearla.
function EFG.CreateCheckBox(name, parent, labelText, isChecked, onToggle)
    local checkBox = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_CheckButton")
    ZO_CheckButton_SetLabelText(checkBox, labelText)
    ZO_CheckButton_SetCheckState(checkBox, isChecked)
    ZO_CheckButton_SetToggleFunction(checkBox, onToggle)
    return checkBox
end

--- Ancho que ocupa una casilla con su texto (cuadro + separación + texto)
function EFG.GetCheckBoxWidth(checkBox)
    local label = checkBox.label or checkBox:GetNamedChild("Label")
    local labelWidth = label and label:GetTextWidth() or 0
    return checkBox:GetWidth() + CHECKBOX_LABEL_GAP + labelWidth
end

--- Texto de lista vacía según el filtro de tipo (nil: sin filtro)
function EFG.GetNoFavoritesText(kind)
    if kind == EFG.KIND.WEAPON then
        return EFG.L("NO_FAVORITE_WEAPON_GLYPHS")
    elseif kind == EFG.KIND.ARMOR then
        return EFG.L("NO_FAVORITE_ARMOR_GLYPHS")
    elseif kind == EFG.KIND.JEWELRY then
        return EFG.L("NO_FAVORITE_JEWELRY_GLYPHS")
    end
    return EFG.L("NO_FAVORITES")
end
