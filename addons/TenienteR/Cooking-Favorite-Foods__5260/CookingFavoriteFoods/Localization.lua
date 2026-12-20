-- Espacio de nombres del addon y acceso a los textos traducidos.
-- Se carga primero; los archivos de lang/ rellenan CFF.strings.
CookingFavoriteFoods = CookingFavoriteFoods or {}
local CFF = CookingFavoriteFoods

CFF.strings = CFF.strings or {}

--- Devuelve el texto traducido; si falta la clave, devuelve la clave misma
function CFF.L(key)
    return CFF.strings[key] or key
end
