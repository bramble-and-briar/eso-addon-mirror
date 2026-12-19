local NWUI = NWInterfazPCConsole

local defaults = {
    positions = {},
    gridSize = 20,
    showGrid = true,
    snap = true,
    compatNoticeShown = false,
    lang = "auto",
    layoutRev = 10,  -- versión nueva: no necesita las migraciones de la de PC
    hud = {
        enabled = true,
        hideDefaultBars = true,
        barWidth = 360,
        healthHeight = 28,
        resourceHeight = 17,
        staminaColor = "nw",
        barPalette = 1,
        mountBar = true,   -- estamina de la montura encima de los objetos rápidos
        mountColor = 0,    -- 0 = el aguante de la paleta; 1..6 = el aguante de esa paleta
        showBarText = true,
        showLevel = true,
        levelSize = 18,
        showXP = true,
        healthEffects = true,
        barFont = "nw",
        moveActionBar = true,
        flatAbilities = true,
        abilitySize = 46,
        ultSize = 46,
        abilityGap = 4,
        backBar = true,
        weaponIcon = true,
        swapAnim = true,
        swapNW = true,
        swapSweep = true,
        swapSweepMs = 1000,
        consumablesEnabled = true,
        consumableCount = 4,
        consumableSize = 46,
        quickslotSize = 46,
        hideBanditsQuickslots = true,
        iconBorder = 2,
        barBorder = "dark",
    },
    minimap = {
        enabled = true,
        questActive = true,
        size = 250,
        zoom = 100,
    },
    group = {
        enabled = true,
        perGroup = 6,
        deathSound = 1,       -- 0 = apagado, 1..3 = intensidad
        deathSoundType = 1,
    },
    inv = {
        enabled = true,
        palette = 1,
        prewarm = true,
        iconSize = 50,
        iconsPerRow = 4,
        iconGap = 7,
        slotBgAlpha = 35,
        panelAlpha = 62,
        collapsed = {},
        sort = "quality",
        equipment = true,
        equipmentInBank = true,
        eqSize = 60,
        statsTextSize = 17,
        useGameMenu = true,
        hideBackgrounds = true,
        panelLocks = { backpack = true, bank = true, guild = true },
        showPrices = true,
        priceSource = "auto",
        priceType = "AVERAGE",
        priceMin = 10000,
        priceShowLow = true,
        priceStack = false,
        markLearn = true,
        markSet = true,
    },
}

local function InitModule(mod)
    mod.Init()
end

local function OnLoaded(_, addonName)
    if addonName ~= NWUI.name then return end
    EVENT_MANAGER:UnregisterForEvent(NWUI.name, EVENT_ADD_ON_LOADED)

    -- Ajustes por servidor (NA / EU / PTS). La primera vez en un servidor se
    -- copian los ajustes que ya tenías (de versiones anteriores, sin servidor).
    local world = GetWorldName()
    local raw = NWInterfazPCConsole_SV
    if type(raw) == "table" and world ~= "Default" then
        local acct = GetDisplayName()
        local old = raw.Default and raw.Default[acct] and raw.Default[acct]["$AccountWide"]
        local cur = raw[world] and raw[world][acct] and raw[world][acct]["$AccountWide"]
        if type(old) == "table" and cur == nil then
            raw[world] = raw[world] or {}
            raw[world][acct] = raw[world][acct] or {}
            raw[world][acct]["$AccountWide"] = ZO_DeepTableCopy(old)
        end
    end
    NWUI.sv = ZO_SavedVars:NewAccountWide("NWInterfazPCConsole_SV", 2, nil, defaults, world)
    NWUI.sv.positions = NWUI.sv.positions or {}
    -- 1.1.1: nueva disposición del equipo; se descartan posiciones viejas de esos bloques
    if (NWUI.sv.layoutRev or 0) < 3 then
        for _, k in ipairs({ "eq_armor", "eq_jewelry", "eq_stats", "eq_mundus" }) do NWUI.sv.positions[k] = nil end
        NWUI.sv.inv.eqSize = 60
        NWUI.sv.layoutRev = 3
    end
    -- 1.2.1: marcos externos en los iconos; más separación para que no se toquen
    if (NWUI.sv.layoutRev or 0) < 4 then
        if (NWUI.sv.hud.abilityGap or 0) < 8 then NWUI.sv.hud.abilityGap = 8 end
        NWUI.sv.layoutRev = 4
    end
    -- 1.2.2: Mundus debajo de Joyería
    if (NWUI.sv.layoutRev or 0) < 5 then
        NWUI.sv.positions["eq_mundus"] = nil
        NWUI.sv.layoutRev = 5
    end

    -- 1.3.5: las estadísticas vuelven junto a la armadura
    if (NWUI.sv.layoutRev or 0) < 6 then
        NWUI.sv.positions["eq_stats"] = nil
        NWUI.sv.layoutRev = 6
    end
    -- 1.4.1: barras del HUD un poco más altas (vida sigue siendo la mayor)
    if (NWUI.sv.layoutRev or 0) < 7 then
        local h = NWUI.sv.hud
        if (h.resourceHeight or 0) < 16 then h.resourceHeight = 16 end
        if (h.healthHeight or 0) < 28 then h.healthHeight = 28 end
        NWUI.sv.layoutRev = 7
    end
    -- 1.7.1: el marco va pegado al icono; habilidades más juntas
    if (NWUI.sv.layoutRev or 0) < 8 then
        local h = NWUI.sv.hud
        if (h.abilityGap or 0) >= 6 then h.abilityGap = 3 end
        NWUI.sv.layoutRev = 8
    end
    -- 1.9.0: magia/aguante 17 px, placa del nivel más chica, barra de experiencia
    if (NWUI.sv.layoutRev or 0) < 9 then
        local h = NWUI.sv.hud
        if (h.resourceHeight or 0) <= 16 then h.resourceHeight = 17 end
        if (h.levelSize or 0) >= 26 then h.levelSize = 18 end
        NWUI.sv.layoutRev = 9
    end

    -- 1.4.0 (P/C): propuesta B del HUD. Barras de 360 px, objetos rápidos y
    -- definitiva del mismo tamaño que las habilidades, 32 px a cada lado de
    -- las barras; Estadísticas alineada con Armadura y Mundus junto a Joyería.
    if (NWUI.sv.layoutRev or 0) < 10 then
        local h = NWUI.sv.hud
        if h.barWidth == 400 then h.barWidth = 360 end
        h.ultSize = h.abilitySize or 46
        if (h.abilityGap or 0) < 4 then h.abilityGap = 4 end
        if h.consumableSize == 40 then h.consumableSize = 46 end
        if h.quickslotSize == 50 then h.quickslotSize = 46 end
        if h.staminaColor == "eso" then h.barPalette = 2 end
        for _, k in ipairs({ "hud_abilities", "hud_consumables", "eq_stats", "eq_mundus" }) do NWUI.sv.positions[k] = nil end
        NWUI.sv.layoutRev = 10
    end
    NWUI.sv.hud.barPalette = NWUI.sv.hud.barPalette or 1
    NWUI.sv.inv.palette = NWUI.sv.inv.palette or 1
    -- paleta del inventario: antes de crear cualquier ventana
    NWUI.ApplyInvPalette()

    -- El menú de ajustes existe siempre (también en modo teclado)
    InitModule(NWUI.Settings)

    -- Funciona con teclado y con mando, y cambia sola al pasar de uno a otro
    -- (también con el modo de mando en "Automático"). Con NEW WORLD x ESO UI (PC)
    -- también activado, los dos moverían las mismas ventanas: solo avisa.
    if NWInterfaz ~= nil then
        NWUI.On("NWUIC_Both", "EVENT_PLAYER_ACTIVATED", function()
            EVENT_MANAGER:UnregisterForEvent("NWUIC_Both", EVENT_PLAYER_ACTIVATED)
            d("|cC9A35E[NEW WORLD x ESO UI P/C]|r " .. NWUI.T("both_active"))
        end)
        return
    end
    NWUI.started = true
    InitModule(NWUI.HUD)
    InitModule(NWUI.Group)
    InitModule(NWUI.Minimap)
    InitModule(NWUI.Inventory)
    InitModule(NWUI.Equipment)
    InitModule(NWUI.Pad)
    if not IsConsoleUI() then InitModule(NWUI.ScenesKB) end
    InitModule(NWUI.Scenes)
    InitModule(NWUI.Compat)
    -- al cambiar entre teclado y mando el juego recoloca su barra de acción;
    -- se vuelve a colocar todo en su sitio
    NWUI.On("NWUIC_PadMode", "EVENT_GAMEPAD_PREFERRED_MODE_CHANGED", function()
        if NWUI.HUD and NWUI.HUD.LayoutAll then NWUI.HUD.LayoutAll() end
    end)

    SLASH_COMMANDS["/nwuic"] = function(arg)
        arg = zo_strlower(zo_strtrim(arg or ""))
        if arg == "mover" or arg == "move" or arg == "edit" then
            NWUI.SetUnlocked(not NWUI.unlocked)
        elseif arg == "reset" then
            NWUI.ResetPositions()
        elseif arg == "menu" then
            d("|cC9A35E[NEW WORLD x ESO UI P/C]|r " .. NWUI.T(LibHarvensAddonSettings and "settings_where" or "need_lhas"))
        elseif arg == "raton" or arg == "mouse" then
            -- qué control está bajo el ratón (para encontrar qué tapa el panel)
            local c = WINDOW_MANAGER:GetMouseOverControl()
            local chain = {}
            while c and #chain < 8 do
                chain[#chain + 1] = (c.GetName and c:GetName() ~= "" and c:GetName()) or tostring(c)
                c = c.GetParent and c:GetParent() or nil
                if c == GuiRoot then break end
            end
            d("|cC9A35E[NEW WORLD x ESO UI P/C]|r " .. (#chain > 0 and table.concat(chain, "  <  ") or "(nada)"))
        elseif arg == "arma" or arg == "weapon" then
            if NWUI.HUD and NWUI.HUD.DiagWeapon then
                for _, line in ipairs(NWUI.HUD.DiagWeapon()) do d("|cC9A35E[NEW WORLD x ESO UI P/C]|r " .. line) end
            end
        elseif arg == "pilas" or arg == "stacks" then
            if NWUI.HUD and NWUI.HUD.DiagStacks then
                for _, line in ipairs(NWUI.HUD.DiagStacks()) do d("|cC9A35E[NEW WORLD x ESO UI P/C]|r " .. line) end
            end
        elseif arg == "minimapa" or arg == "minimap" then
            if NWUI.Minimap and NWUI.Minimap.Diag and NWUI.Minimap.root then
                for _, line in ipairs(NWUI.Minimap.Diag()) do d("|cC9A35E[NEW WORLD x ESO UI P/C]|r " .. line) end
            end
        elseif arg == "diag" then
            NWUI.PrintDiag()
        else
            d("|cC9A35E[NEW WORLD x ESO UI P/C]|r " .. NWUI.T("help"))
        end
    end
end

-- Diagnóstico (comando /nwuic diag y botón del menú de ajustes)
function NWUI.PrintDiag()
    d("|cC9A35E[NEW WORLD x ESO UI P/C]|r " .. NWUI.T("diag", NWUI.version))
    for _, mod in ipairs({ NWUI.Compat, NWUI.Scenes }) do
        if mod and mod.Diagnose then
            for _, line in ipairs(mod.Diagnose()) do d("  " .. line) end
        end
    end
    if NWUI.HUD and NWUI.HUD.DiagWeapon then
        for _, line in ipairs(NWUI.HUD.DiagWeapon()) do d("  " .. line) end
    end
end

EVENT_MANAGER:RegisterForEvent(NWUI.name, EVENT_ADD_ON_LOADED, OnLoaded)
