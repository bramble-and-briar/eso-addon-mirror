-- Motor del addon: carga y SavedVariables.
local CFF = CookingFavoriteFoods

--- Muestra los mensajes de la versión Dev cuando el chat ya está listo.
-- Durante EVENT_ADD_ON_LOADED el chat aún no existe, por eso se espera a EVENT_PLAYER_ACTIVATED.
local function PrintDevLoadedMessage(svName)
    local eventName = CFF.name .. "DevLoaded"

    EVENT_MANAGER:RegisterForEvent(eventName, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(eventName, EVENT_PLAYER_ACTIVATED)
        CFF.Print(string.format(CFF.L("LOADED_DEV"), svName))
    end)
end

--- Completa los datos de las favoritas que este personaje sí puede leer. Así, al entrar con
-- quien conoce una receta, todos los demás pueden verla en /cff.
local function CompleteFavoritesOnLogin()
    local eventName = CFF.name .. "CompleteFavorites"

    EVENT_MANAGER:RegisterForEvent(eventName, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(eventName, EVENT_PLAYER_ACTIVATED)
        for _, favorite in ipairs(CFF.sv.favorites) do
            CFF.CompleteFavorite(favorite)
        end
    end)
end

local function Initialize(isDev)
    CFF.isDev = isDev

    -- Variable guardada distinta para la versión Dev y la estable.
    -- El perfil es el servidor (NA, EU, PTS) para que no se pisen.
    local svName = isDev and CFF.devSvName or CFF.svName
    CFF.sv = ZO_SavedVars:NewAccountWide(svName, CFF.svVersion, nil, CFF.defaults, GetWorldName())

    -- Ventana de consulta con las favoritas, se abre con /cff o con el nombre completo del addon
    CFF.InitWindow()
    SLASH_COMMANDS["/cff"] = CFF.ToggleWindow
    SLASH_COMMANDS["/cookingfavoritefoods"] = CFF.ToggleWindow
    CompleteFavoritesOnLogin()

    if isDev then
        PrintDevLoadedMessage(svName)
    end

    -- Al final: si el juego cambia su interfaz, el resto del addon ya quedó iniciado
    CFF.InstallHooks()
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= CFF.name and addonName ~= CFF.devName then
        return
    end

    EVENT_MANAGER:UnregisterForEvent(CFF.name, EVENT_ADD_ON_LOADED)
    Initialize(addonName == CFF.devName)
end

EVENT_MANAGER:RegisterForEvent(CFF.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
