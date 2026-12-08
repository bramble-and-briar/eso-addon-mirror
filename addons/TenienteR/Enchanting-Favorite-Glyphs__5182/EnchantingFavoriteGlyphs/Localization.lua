-- Espacio de nombres del addon y acceso a los textos traducidos.
-- Se carga primero; los archivos de lang/ rellenan EFG.strings.
EnchantingFavoriteGlyphs = EnchantingFavoriteGlyphs or {}
local EFG = EnchantingFavoriteGlyphs

EFG.strings = EFG.strings or {}

--- Devuelve el texto traducido; si falta la clave, devuelve la clave misma
function EFG.L(key)
    return EFG.strings[key] or key
end
