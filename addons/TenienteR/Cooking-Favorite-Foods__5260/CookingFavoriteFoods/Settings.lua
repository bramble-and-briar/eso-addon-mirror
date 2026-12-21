-- Nombres, versión de SavedVariables y valores por defecto.
CookingFavoriteFoods = CookingFavoriteFoods or {}
local CFF = CookingFavoriteFoods

CFF.name = "CookingFavoriteFoods"
CFF.devName = CFF.name .. "Dev"
CFF.svName = CFF.name .. "_SV"
CFF.devSvName = CFF.devName .. "_SV"
CFF.title = "Cooking Favorite Foods"
CFF.version = "1.0.1"

-- Subir solo si cambia la estructura de los datos (la comparación es por igualdad)
CFF.svVersion = 1

CFF.defaults = {
    favorites = {},
    -- Contador que solo sube: da a cada favorita un número para ordenarlas, aunque se borren otras
    lastFavoriteId = 0,
    -- true: ya se enseñó el mensaje de bienvenida del chat (una vez por servidor)
    welcomeShown = false,
}
