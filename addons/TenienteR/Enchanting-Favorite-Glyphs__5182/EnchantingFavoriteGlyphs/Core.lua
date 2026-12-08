-- Motor del addon: carga, SavedVariables y lógica de favoritas.
local EFG = EnchantingFavoriteGlyphs

-- Inventarios donde el juego busca runas para la mesa de encantamiento
local INVENTORY_TYPES = { INVENTORY_BACKPACK, INVENTORY_CRAFT_BAG, INVENTORY_BANK }

--- Recorre las bolsas una sola vez y devuelve un mapa itemId -> { bagId, slotIndex }.
-- Si hay varias pilas del mismo objeto se queda con la primera que encuentra.
function EFG.BuildAvailableItems()
    local availableItems = {}

    for _, inventoryType in ipairs(INVENTORY_TYPES) do
        for _, bagId in ipairs(PLAYER_INVENTORY.inventories[inventoryType].backingBags) do
            for slotIndex in ZO_IterateBagSlots(bagId) do
                local itemId = GetItemId(bagId, slotIndex)
                if itemId ~= 0 and not availableItems[itemId] then
                    availableItems[itemId] = { bagId = bagId, slotIndex = slotIndex }
                end
            end
        end
    end

    return availableItems
end

local function GetItemDisplayName(itemLink)
    return zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(itemLink))
end

--- Texto del requisito que no cumple una runa, con los textos del juego
-- ("Requiere mejora de potencia 3."), o nil si el personaje puede usarla.
-- Mismo criterio que AddItemToCraft: el juego no deja colocar una runa que no pasa DoesRunePassRequirements.
local function GetRuneRequirementText(runeItem)
    local _, _, runeType, rankRequirement, rarityRequirement = GetItemCraftingInfo(runeItem.bagId, runeItem.slotIndex)
    if DoesRunePassRequirements(runeType, rankRequirement, rarityRequirement) then
        return nil
    end

    if runeType == ENCHANTING_RUNE_POTENCY then
        return zo_strformat(SI_ENCHANTING_REQUIRES_POTENCY_IMPROVEMENT, rankRequirement)
    end
    return zo_strformat(SI_ENCHANTING_REQUIRES_ASPECT_IMPROVEMENT, rarityRequirement)
end

--- Qué impide al personaje preparar una favorita ahora mismo.
-- Devuelve siempre una tabla; hasAny es false si se puede preparar.
-- unavailableRunes[n] es true si la runa n (1 = potencia, 2 = esencia, 3 = aspecto) falta
-- o el personaje aún no puede usarla.
function EFG.GetFavoriteProblems(favorite, availableItems)
    local problems = {
        missingNames = {},
        requirementLines = {},
        unavailableRunes = {},
    }

    for index, runeLink in ipairs(EFG.GetFavoriteRuneLinks(favorite)) do
        local runeItem = availableItems[GetItemLinkItemId(runeLink)]
        if not runeItem then
            problems.unavailableRunes[index] = true
            problems.missingNames[#problems.missingNames + 1] = GetItemDisplayName(runeLink)
        else
            local requirementText = GetRuneRequirementText(runeItem)
            if requirementText then
                problems.unavailableRunes[index] = true
                problems.requirementLines[#problems.requirementLines + 1] =
                    string.format("%s: %s", GetItemDisplayName(runeLink), requirementText)
            end
        end
    end

    problems.hasAny = #problems.missingNames > 0 or #problems.requirementLines > 0
    return problems
end

--- Textos de los problemas, uno por línea. Sirve para el tooltip de la fila y la alerta.
function EFG.GetProblemsText(problems)
    local lines = {}

    if #problems.missingNames > 0 then
        lines[#lines + 1] = string.format(EFG.L("MISSING_RUNES"), table.concat(problems.missingNames, ", "))
    end
    for _, requirementLine in ipairs(problems.requirementLines) do
        lines[#lines + 1] = requirementLine
    end

    return table.concat(lines, "\n")
end

local function ShowAlert(text)
    ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.NEGATIVE_CLICK, text)
end

--- Coloca en las ranuras las runas de una favorita.
-- Si algo lo impide no toca las ranuras y avisa del motivo.
function EFG.ApplyFavorite(favorite)
    -- Durante la fabricación el juego no deja cambiar las ranuras
    if ZO_CraftingUtils_IsPerformingCraftProcess() then
        return
    end

    local availableItems = EFG.BuildAvailableItems()
    local problems = EFG.GetFavoriteProblems(favorite, availableItems)
    if problems.hasAny then
        ShowAlert(EFG.GetProblemsText(problems))
        return
    end

    -- AddItemToCraft elige la ranura según el tipo de runa
    ENCHANTING:ClearSelections()
    for _, runeLink in ipairs(EFG.GetFavoriteRuneLinks(favorite)) do
        local runeItem = availableItems[GetItemLinkItemId(runeLink)]
        ENCHANTING:AddItemToCraft(runeItem.bagId, runeItem.slotIndex)
    end
end

--- Se llama al hacer clic en una fila de favorita
function EFG.OnFavoriteSelected(rowData)
    EFG.ApplyFavorite(rowData.favorite)
end

--- Muestra los mensajes de la versión Dev cuando el chat ya está listo.
-- Durante EVENT_ADD_ON_LOADED el chat aún no existe, por eso se espera a EVENT_PLAYER_ACTIVATED.
local function PrintDevLoadedMessage(svName)
    local eventName = EFG.name .. "DevLoaded"

    EVENT_MANAGER:RegisterForEvent(eventName, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(eventName, EVENT_PLAYER_ACTIVATED)
        EFG.Print(string.format(EFG.L("LOADED_DEV"), svName))

        if EFG.hooksError then
            EFG.Print(string.format(EFG.L("HOOKS_ERROR"), tostring(EFG.hooksError)))
        end
    end)
end

--- Mensaje de bienvenida, solo la primera vez: confirma que el addon funciona y da a conocer /efg.
-- Se espera a EVENT_PLAYER_ACTIVATED porque durante la carga el chat aún no existe.
local function PrintWelcomeMessage()
    if EFG.sv.welcomeShown then
        return
    end

    local eventName = EFG.name .. "Welcome"
    EVENT_MANAGER:RegisterForEvent(eventName, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(eventName, EVENT_PLAYER_ACTIVATED)
        EFG.Print(EFG.L("WELCOME_MESSAGE"))
        EFG.sv.welcomeShown = true
    end)
end

local function Initialize(isDev)
    EFG.isDev = isDev

    -- Variable guardada distinta para la versión Dev y la estable.
    -- El perfil es el servidor (NA, EU, PTS) para que no se pisen.
    local svName = isDev and EFG.devSvName or EFG.svName
    EFG.sv = ZO_SavedVars:NewAccountWide(svName, EFG.svVersion, nil, EFG.defaults, GetWorldName())

    -- Si el juego cambia algo de su interfaz, falla solo el gancho y no el resto del addon
    local installed, errorMessage = pcall(EFG.InstallHooks)
    if not installed then
        EFG.hooksError = errorMessage
    end

    -- Ventana de consulta con las favoritas, se abre con /efg o con el nombre completo del addon
    EFG.InitWindow()
    SLASH_COMMANDS["/efg"] = EFG.ToggleWindow
    SLASH_COMMANDS["/enchantingfavoriteglyphs"] = EFG.ToggleWindow
    PrintWelcomeMessage()

    if isDev then
        PrintDevLoadedMessage(svName)
    end
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= EFG.name and addonName ~= EFG.devName then
        return
    end

    EVENT_MANAGER:UnregisterForEvent(EFG.name, EVENT_ADD_ON_LOADED)
    Initialize(addonName == EFG.devName)
end

EVENT_MANAGER:RegisterForEvent(EFG.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
