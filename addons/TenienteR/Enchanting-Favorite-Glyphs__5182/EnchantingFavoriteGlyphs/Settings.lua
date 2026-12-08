-- Nombres, versión de SavedVariables y valores por defecto.
EnchantingFavoriteGlyphs = EnchantingFavoriteGlyphs or {}
local EFG = EnchantingFavoriteGlyphs

EFG.name = "EnchantingFavoriteGlyphs"
EFG.devName = EFG.name .. "Dev"
EFG.svName = EFG.name .. "_SV"
EFG.devSvName = EFG.devName .. "_SV"

-- Subir solo si cambia la estructura de los datos (la comparación es por igualdad)
EFG.svVersion = 1

EFG.defaults = {
    favorites = {},
    -- Contador que solo sube: da a cada favorita un número para ordenarlas, aunque se borren otras
    lastFavoriteId = 0,
    -- true: las nuevas van al principio de la lista; false: al final
    newestFirst = true,
    -- true: al enlazar un glifo en el chat se añade la traducción de cada runa
    includeTranslations = false,
    -- true: ya se enseñó el mensaje de bienvenida del chat (una vez por servidor)
    welcomeShown = false,
}
