-- Datos de las favoritas: combinación puesta en las ranuras, guardado y orden de la lista.
local EFG = EnchantingFavoriteGlyphs

--- Tipo de glifo de una favorita, para filtrar la lista (nil = todas)
EFG.KIND = {
    WEAPON = "weapon",
    ARMOR = "armor",
    JEWELRY = "jewelry",
}

--- Estado de la combinación puesta en las ranuras
EFG.COMBINATION_STATUS = {
    READY = 1,      -- se puede guardar
    INCOMPLETE = 2, -- falta alguna runa
    UNKNOWN = 3,    -- el personaje aún no conoce todas las runas
}

--- Identificador de una combinación: potencia, esencia y aspecto, en ese orden.
-- Cada runa tiene su ranura fija, así que no hace falta ordenarlas.
-- No depende de la posición en el inventario.
local function GetCombinationKey(potencyLink, essenceLink, aspectLink)
    return string.format("%d:%d:%d",
        GetItemLinkItemId(potencyLink),
        GetItemLinkItemId(essenceLink),
        GetItemLinkItemId(aspectLink))
end

--- Identificador de una combinación con la forma { potency, essence, aspect, glyph }
function EFG.GetFavoriteKey(combination)
    return GetCombinationKey(combination.potency, combination.essence, combination.aspect)
end

--- Lee la combinación puesta en las ranuras de la mesa de encantamiento.
-- Devuelve la combinación (solo si se puede guardar) y su estado.
function EFG.GetCurrentCombination()
    -- IsCraftable solo es true en modo Creación y con las tres ranuras ocupadas
    if not ENCHANTING or not ENCHANTING:IsCraftable() then
        return nil, EFG.COMBINATION_STATUS.INCOMPLETE
    end

    -- Orden: potencia, esencia, aspecto (el mismo que piden las funciones de la API)
    local potencyBag, potencySlot, essenceBag, essenceSlot, aspectBag, aspectSlot = ENCHANTING:GetAllCraftingBagAndSlots()

    -- Solo se guardan las conocidas: así el nombre del glifo es siempre el correcto
    if not AreAllEnchantingRunesKnown(potencyBag, potencySlot, essenceBag, essenceSlot, aspectBag, aspectSlot) then
        return nil, EFG.COMBINATION_STATUS.UNKNOWN
    end

    local glyphLink = GetEnchantingResultingItemLink(
        potencyBag, potencySlot,
        essenceBag, essenceSlot,
        aspectBag, aspectSlot,
        LINK_STYLE_DEFAULT
    )

    -- La calidad (color del nombre) sale de aquí, igual que en el tooltip del juego
    local _, _, _, _, _, displayQuality = GetEnchantingResultingItemInfo(
        potencyBag, potencySlot,
        essenceBag, essenceSlot,
        aspectBag, aspectSlot
    )

    local combination = {
        potency = GetItemLink(potencyBag, potencySlot, LINK_STYLE_DEFAULT),
        essence = GetItemLink(essenceBag, essenceSlot, LINK_STYLE_DEFAULT),
        aspect = GetItemLink(aspectBag, aspectSlot, LINK_STYLE_DEFAULT),
        glyph = glyphLink,
        quality = displayQuality,
    }

    return combination, EFG.COMBINATION_STATUS.READY
end

--- Posición de la combinación en la lista guardada, o nil si no es favorita
local function FindFavoriteIndex(key)
    for index, favorite in ipairs(EFG.sv.favorites) do
        if EFG.GetFavoriteKey(favorite) == key then
            return index
        end
    end
end

function EFG.IsFavorite(combination)
    return FindFavoriteIndex(EFG.GetFavoriteKey(combination)) ~= nil
end

function EFG.AddFavorite(combination)
    if EFG.IsFavorite(combination) then
        return
    end

    -- El número solo sirve para ordenar; no se reutiliza al borrar otras favoritas
    EFG.sv.lastFavoriteId = EFG.sv.lastFavoriteId + 1

    EFG.sv.favorites[#EFG.sv.favorites + 1] = {
        id = EFG.sv.lastFavoriteId,
        potency = combination.potency,
        essence = combination.essence,
        aspect = combination.aspect,
        glyph = combination.glyph,
        quality = combination.quality,
    }
end

function EFG.RemoveFavorite(combination)
    local index = FindFavoriteIndex(EFG.GetFavoriteKey(combination))
    if index then
        table.remove(EFG.sv.favorites, index)
    end
end

--- Indica si las favoritas nuevas se muestran al principio de la lista
function EFG.IsNewestFirst()
    return EFG.sv.newestFirst
end

--- Elige si las favoritas nuevas van al principio o al final.
-- No cambia lo guardado: solo el orden en que se muestran.
function EFG.SetNewestFirst(newestFirst)
    EFG.sv.newestFirst = newestFirst
end

-- Posición del aspecto en EFG.GetFavoriteRuneLinks
local ASPECT_RUNE_INDEX = 3

--- Enlaces de las runas de una favorita en el orden de las ranuras: potencia, esencia, aspecto
function EFG.GetFavoriteRuneLinks(favorite)
    return { favorite.potency, favorite.essence, favorite.aspect }
end

--- Nombre del objeto con el formato del juego
local function GetItemLinkDisplayName(itemLink)
    return zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(itemLink))
end

local function CreateRuneRow(itemLink)
    return {
        name = GetItemLinkDisplayName(itemLink),
        icon = GetItemLinkIcon(itemLink),
    }
end

--- Favoritas de la más antigua a la más reciente.
-- Las que no tienen número cuentan como las más antiguas y conservan entre sí el orden en que están guardadas.
local function GetFavoritesOldestFirst()
    local entries = {}
    for index, favorite in ipairs(EFG.sv.favorites) do
        entries[#entries + 1] = { favorite = favorite, id = favorite.id or 0, index = index }
    end

    table.sort(entries, function(a, b)
        if a.id ~= b.id then
            return a.id < b.id
        end
        return a.index < b.index
    end)

    local favorites = {}
    for _, entry in ipairs(entries) do
        favorites[#favorites + 1] = entry.favorite
    end
    return favorites
end

--- Fila de una favorita. Si availableItems es nil no se calculan los problemas
-- (la ventana de consulta no atenúa ni marca nada).
local function CreateFavoriteRow(favorite, availableItems)
    local problems = availableItems and EFG.GetFavoriteProblems(favorite, availableItems) or nil

    local runes = {}
    for index, runeLink in ipairs(EFG.GetFavoriteRuneLinks(favorite)) do
        local rune = CreateRuneRow(runeLink)
        -- Falta o el personaje aún no puede usarla
        rune.isUnavailable = problems ~= nil and problems.unavailableRunes[index] == true
        runes[index] = rune
    end
    -- El aspecto se pinta con el color de su calidad, como en el inventario: así se distinguen de un vistazo
    runes[ASPECT_RUNE_INDEX].displayQuality = GetItemLinkDisplayQuality(favorite.aspect)

    return {
        name = GetItemLinkDisplayName(favorite.glyph),
        icon = GetItemLinkIcon(favorite.glyph),
        displayQuality = favorite.quality or GetItemLinkDisplayQuality(favorite.glyph),
        runes = runes,
        favorite = favorite,
        -- nil si se puede preparar; si no, el motivo para atenuar la fila y mostrar el tooltip
        problems = (problems and problems.hasAny) and problems or nil,
    }
end

-- Tipo de objeto del glifo para cada filtro
local KIND_ITEM_TYPES = {
    [EFG.KIND.WEAPON] = ITEMTYPE_GLYPH_WEAPON,
    [EFG.KIND.ARMOR] = ITEMTYPE_GLYPH_ARMOR,
    [EFG.KIND.JEWELRY] = ITEMTYPE_GLYPH_JEWELRY,
}

--- Indica si la favorita es del tipo pedido. Sin tipo, entran todas.
local function MatchesKind(favorite, kind)
    if not kind then
        return true
    end
    return GetItemLinkItemType(favorite.glyph) == KIND_ITEM_TYPES[kind]
end

--- Devuelve las filas que muestran la pestaña de favoritas y la ventana de consulta.
-- Van de la más reciente a la más antigua, o al revés, según EFG.IsNewestFirst().
-- Opciones: skipProblems (no se miran las bolsas ni se calcula si se pueden preparar)
-- y kind (un valor de EFG.KIND; sin él salen todas).
function EFG.GetFavoriteRows(options)
    options = options or {}

    local favorites = {}
    for _, favorite in ipairs(GetFavoritesOldestFirst()) do
        if MatchesKind(favorite, options.kind) then
            favorites[#favorites + 1] = favorite
        end
    end

    -- Se recorren las bolsas una vez por refresco, no una por fila
    local availableItems = nil
    if not options.skipProblems then
        availableItems = EFG.BuildAvailableItems()
    end
    local rows = {}

    if EFG.IsNewestFirst() then
        for index = #favorites, 1, -1 do
            rows[#rows + 1] = CreateFavoriteRow(favorites[index], availableItems)
        end
    else
        for _, favorite in ipairs(favorites) do
            rows[#rows + 1] = CreateFavoriteRow(favorite, availableItems)
        end
    end

    return rows
end
