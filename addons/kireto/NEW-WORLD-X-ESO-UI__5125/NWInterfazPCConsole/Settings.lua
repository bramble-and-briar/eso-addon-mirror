-- Panel de ajustes en Configuración > Add-ons (requiere LibHarvensAddonSettings,
-- la biblioteca de ajustes que funciona con mando y en consola).
-- Las opciones se escriben igual que en la versión de PC y se traducen al
-- formato de LibHarvensAddonSettings al registrarlas (ver Register).
local NWUI = NWInterfazPCConsole
local ST = {}
NWUI.Settings = ST

local function Relayout()
    if not NWUI.started then return end
    if NWUI.HUD and NWUI.HUD.LayoutAll then NWUI.HUD.LayoutAll() end
end

local function ResizeInventory()
    if not NWUI.started then return end
    if NWUI.Price and NWUI.Price.ClearCache then NWUI.Price.ClearCache() end
    if NWUI.Inventory and NWUI.Inventory.ResizeAll then NWUI.Inventory.ResizeAll() end
    if NWUI.Equipment and NWUI.Equipment.tlw and not NWUI.Equipment.tlw:IsHidden() then NWUI.Equipment.Refresh() end
end

local function root(name, key, onSet, tooltip)
    return {
        type = "checkbox", name = name, tooltip = tooltip,
        getFunc = function() return NWUI.sv[key] end,
        setFunc = function(v) NWUI.sv[key] = v; if onSet then onSet() end end,
    }
end

local function check(name, tbl, key, onSet, reload, tooltip)
    return {
        type = "checkbox", name = name, tooltip = tooltip,
        getFunc = function() return NWUI.sv[tbl][key] end,
        setFunc = function(v)
            NWUI.sv[tbl][key] = v
            if onSet then onSet() end
        end,
        needsReload = reload,
    }
end

local function slider(name, tbl, key, min, max, step, onSet)
    return {
        type = "slider", name = name, min = min, max = max, step = step or 1,
        getFunc = function() return NWUI.sv[tbl][key] end,
        setFunc = function(v)
            NWUI.sv[tbl][key] = v
            if onSet then onSet() end
        end,
    }
end

-- Convierte las opciones (formato de la versión de PC) a LibHarvensAddonSettings
local function Convert(LHAS, o)
    if o.type == "header" then
        return { type = LHAS.ST_SECTION, label = o.name }
    end
    local tip = o.tooltip
    if o.needsReload then
        tip = (tip and (tip .. "\n") or "") .. NWUI.T("o_reload")
    end
    if o.type == "checkbox" then
        return {
            type = LHAS.ST_CHECKBOX, label = o.name, tooltip = tip,
            getFunction = o.getFunc, setFunction = o.setFunc, default = o.default,
        }
    elseif o.type == "slider" then
        return {
            type = LHAS.ST_SLIDER, label = o.name, tooltip = tip,
            min = o.min, max = o.max, step = o.step or 1, format = "%d", unit = "",
            getFunction = o.getFunc, setFunction = o.setFunc, default = o.default,
        }
    elseif o.type == "dropdown" then
        local items, nameOf = {}, {}
        for i, text in ipairs(o.choices) do
            local value = o.choicesValues and o.choicesValues[i] or text
            items[#items + 1] = { name = text, data = value }
            nameOf[value] = text
        end
        return {
            type = LHAS.ST_DROPDOWN, label = o.name, tooltip = tip, items = items,
            getFunction = function() return nameOf[o.getFunc()] or items[1].name end,
            setFunction = function(_, _, item) o.setFunc(item.data) end,
            default = o.default and nameOf[o.default] or nil,
        }
    elseif o.type == "button" then
        return {
            type = LHAS.ST_BUTTON, label = o.name, tooltip = o.warning or tip,
            buttonText = o.name, clickHandler = function() o.func() end,
        }
    end
end

function ST.Init()
    local options = {
        {
            type = "dropdown", name = NWUI.T("o_lang"), tooltip = NWUI.T("o_lang_tip"),
            choices = { NWUI.T("o_lang_auto"), "Español", "English", "Português" },
            choicesValues = { "auto", "es", "en", "pt" },
            getFunc = function() return NWUI.sv.lang or "auto" end,
            setFunc = function(v) NWUI.sv.lang = v end,
            needsReload = true,
        },
        { type = "header", name = NWUI.T("h_bars") },
        check(NWUI.T("o_hud"), "hud", "enabled", nil, true),
        check(NWUI.T("o_hidebars"), "hud", "hideDefaultBars", nil, true),
        slider(NWUI.T("o_barw"), "hud", "barWidth", 200, 800, 10, Relayout),
        slider(NWUI.T("o_hph"), "hud", "healthHeight", 12, 48, 1, Relayout),
        slider(NWUI.T("o_resh"), "hud", "resourceHeight", 6, 30, 1, Relayout),
        {
            type = "dropdown", name = NWUI.T("o_barpal"), tooltip = NWUI.T("o_barpal_tip"),
            choices = { NWUI.T("bpal1"), NWUI.T("bpal2"), NWUI.T("bpal3"), NWUI.T("bpal4"), NWUI.T("bpal5"), NWUI.T("bpal6") },
            choicesValues = { 1, 2, 3, 4, 5, 6 },
            getFunc = function() return NWUI.sv.hud.barPalette or 1 end,
            setFunc = function(v)
                NWUI.sv.hud.barPalette = v
                Relayout()
                if NWUI.Equipment and NWUI.Equipment.RefreshVitals then NWUI.Equipment.RefreshVitals() end
            end,
            default = 1,
        },
        check(NWUI.T("o_mount"), "hud", "mountBar", Relayout, nil, NWUI.T("o_mount_tip")),
        {
            type = "dropdown", name = NWUI.T("o_mountcol"), tooltip = NWUI.T("o_mountcol_tip"),
            choices = { NWUI.T("o_mcol_same"), NWUI.T("bpal1"), NWUI.T("bpal2"), NWUI.T("bpal3"), NWUI.T("bpal4"), NWUI.T("bpal5"), NWUI.T("bpal6") },
            choicesValues = { 0, 1, 2, 3, 4, 5, 6 },
            getFunc = function() return NWUI.sv.hud.mountColor or 0 end,
            setFunc = function(v)
                NWUI.sv.hud.mountColor = v
                if NWUI.HUD and NWUI.HUD.UpdateMount then NWUI.HUD.UpdateMount() end
            end,
            default = 0,
        },
        check(NWUI.T("o_bartext"), "hud", "showBarText", Relayout),
        {
            type = "dropdown", name = NWUI.T("o_barborder"),
            choices = { NWUI.T("o_dark"), NWUI.T("o_gold") }, choicesValues = { "dark", "gold" },
            getFunc = function() return NWUI.sv.hud.barBorder end,
            setFunc = function(v) NWUI.sv.hud.barBorder = v; Relayout() end,
        },
        check(NWUI.T("o_level"), "hud", "showLevel", Relayout),
        slider(NWUI.T("o_levelsize"), "hud", "levelSize", 10, 40, 1, Relayout),
        check(NWUI.T("o_xpbar"), "hud", "showXP", Relayout),
        check(NWUI.T("o_hpfx"), "hud", "healthEffects", function()
            if NWUI.HUD and NWUI.HUD.UpdateHealthFX then NWUI.HUD.UpdateHealthFX() end
        end),
        {
            type = "dropdown", name = NWUI.T("o_barfont"),
            choices = { NWUI.T("barfont_nw"), NWUI.T("barfont_eso") }, choicesValues = { "nw", "eso" },
            getFunc = function() return NWUI.sv.hud.barFont end,
            setFunc = function(v) NWUI.sv.hud.barFont = v; Relayout() end,
            default = "nw",
        },

        { type = "header", name = NWUI.T("h_abil") },
        check(NWUI.T("o_moveab"), "hud", "moveActionBar", Relayout, true),
        check(NWUI.T("o_flat"), "hud", "flatAbilities", Relayout, true),
        slider(NWUI.T("o_abs"), "hud", "abilitySize", 36, 96, 1, Relayout),
        slider(NWUI.T("o_ult"), "hud", "ultSize", 36, 110, 1, Relayout),
        slider(NWUI.T("o_abgap"), "hud", "abilityGap", 0, 24, 1, Relayout),
        slider(NWUI.T("o_iconb"), "hud", "iconBorder", 0, 4, 1, Relayout),
        check(NWUI.T("o_backbar"), "hud", "backBar", Relayout),
        check(NWUI.T("o_weapicon"), "hud", "weaponIcon", Relayout),
        check(NWUI.T("o_swapanim"), "hud", "swapAnim"),
        check(NWUI.T("o_swapnw"), "hud", "swapNW", nil, nil, NWUI.T("o_swapnw_tip")),
        NWUI.BUILD_SWEEP and check(NWUI.T("o_sweep"), "hud", "swapSweep") or nil,
        NWUI.BUILD_SWEEP and slider(NWUI.T("o_sweepms"), "hud", "swapSweepMs", 300, 2000, 50) or nil,

        { type = "header", name = NWUI.T("h_cons") },
        check(NWUI.T("o_cons"), "hud", "consumablesEnabled", Relayout),
        slider(NWUI.T("o_consn"), "hud", "consumableCount", 1, 8, 1, Relayout),
        slider(NWUI.T("o_conss"), "hud", "consumableSize", 30, 80, 1, Relayout),
        slider(NWUI.T("o_qss"), "hud", "quickslotSize", 30, 90, 1, Relayout),

        { type = "header", name = NWUI.T("h_minimap") },
        check(NWUI.T("o_minimap"), "minimap", "enabled", nil, true, NWUI.T("o_minimap_tip")),
        {
            type = "slider", name = NWUI.T("o_mmsize"), min = 160, max = 400, step = 10,
            getFunc = function() return NWUI.sv.minimap.size end,
            setFunc = function(v)
                NWUI.sv.minimap.size = v
                if NWUI.started and NWUI.Minimap and NWUI.Minimap.Layout then NWUI.Minimap.Layout() end
            end,
            default = 250,
        },
        {
            type = "slider", name = NWUI.T("o_mmzoom"), min = 50, max = 200, step = 10,
            getFunc = function() return NWUI.sv.minimap.zoom end,
            setFunc = function(v)
                NWUI.sv.minimap.zoom = v
                if NWUI.started and NWUI.Minimap and NWUI.Minimap.Layout then NWUI.Minimap.Layout() end
            end,
            default = 100,
        },
        check(NWUI.T("o_mmq_active"), "minimap", "questActive", function() if NWUI.started and NWUI.Minimap.RefreshDyn then NWUI.Minimap.RefreshDyn() end end, nil, NWUI.T("o_mmq_active_tip")),

        { type = "header", name = NWUI.T("h_group") },
        check(NWUI.T("o_group"), "group", "enabled", nil, true, NWUI.T("o_group_tip")),
        {
            type = "slider", name = NWUI.T("o_pergroup"), tooltip = NWUI.T("o_pergroup_tip"),
            min = 2, max = 12, step = 2,
            getFunc = function() return NWUI.sv.group.perGroup end,
            setFunc = function(v)
                NWUI.sv.group.perGroup = v
                if NWUI.started and NWUI.Group and NWUI.Group.Layout then NWUI.Group.Layout() end
            end,
            default = 6,
        },
        {
            type = "dropdown", name = NWUI.T("o_dsnd"), tooltip = NWUI.T("o_dsnd_tip"),
            choices = { NWUI.T("o_dsnd1"), NWUI.T("o_dsnd2"), NWUI.T("o_dsnd3"), NWUI.T("o_dsnd4"), NWUI.T("o_dsnd5") },
            choicesValues = { 1, 2, 3, 4, 5 },
            getFunc = function()
                local v = NWUI.sv.group.deathSoundType or 1
                return (v >= 1 and v <= 5) and v or 1
            end,
            setFunc = function(v)
                NWUI.sv.group.deathSoundType = v
                if NWUI.Group then NWUI.Group.PlayDeathSound(true) end   -- se oye para elegir
            end,
            default = 1,
        },
        {
            type = "slider", name = NWUI.T("o_dvol"), tooltip = NWUI.T("o_dvol_tip"),
            min = 0, max = 3, step = 1,
            getFunc = function() return NWUI.sv.group.deathSound or 1 end,
            setFunc = function(v)
                NWUI.sv.group.deathSound = v
                if v > 0 and NWUI.Group then NWUI.Group.PlayDeathSound() end   -- prueba
            end,
            default = 1,
        },

        { type = "header", name = NWUI.T("h_inv") },
        check(NWUI.T("o_inv"), "inv", "enabled", nil, true),
        {
            type = "dropdown", name = NWUI.T("o_invpal"), tooltip = NWUI.T("o_invpal_tip"),
            choices = { NWUI.T("ipal1"), NWUI.T("ipal2"), NWUI.T("ipal3"), NWUI.T("ipal4"), NWUI.T("ipal5"), NWUI.T("ipal6") },
            choicesValues = { 1, 2, 3, 4, 5, 6 },
            getFunc = function() return NWUI.sv.inv.palette or 1 end,
            setFunc = function(v) NWUI.sv.inv.palette = v end,
            needsReload = true,
            default = 1,
        },
        { type = "button", name = NWUI.T("o_invpal_apply"), tooltip = NWUI.T("o_invpal_apply_tip"), func = function() ReloadUI("ingame") end },
        check(NWUI.T("o_prewarm"), "inv", "prewarm", nil, false, NWUI.T("o_prewarm_tip")),
        slider(NWUI.T("o_icons"), "inv", "iconSize", 40, 72, 1, ResizeInventory),
        slider(NWUI.T("o_perrow"), "inv", "iconsPerRow", 3, 6, 1, ResizeInventory),
        slider(NWUI.T("o_gap"), "inv", "iconGap", 2, 20, 1, ResizeInventory),
        slider(NWUI.T("o_slotalpha"), "inv", "slotBgAlpha", 10, 100, 5, ResizeInventory),
        slider(NWUI.T("o_panelalpha"), "inv", "panelAlpha", 20, 100, 5, function()
            if NWUI.Inventory and NWUI.Inventory.ApplyPanelAlpha then NWUI.Inventory.ApplyPanelAlpha() end
        end),
        slider(NWUI.T("o_eqsize"), "inv", "eqSize", 32, 90, 1, ResizeInventory),
        slider(NWUI.T("o_statsize"), "inv", "statsTextSize", 12, 24, 1, function()
            if NWUI.Equipment and NWUI.Equipment.LayoutStats then NWUI.Equipment.LayoutStats() end
        end),
        check(NWUI.T("o_eq"), "inv", "equipment", nil, true),
        check(NWUI.T("o_eqbank"), "inv", "equipmentInBank", nil, true),
        check(NWUI.T("o_marklearn"), "inv", "markLearn", ResizeInventory, false, NWUI.T("o_marklearn_tip")),
        check(NWUI.T("o_markset"), "inv", "markSet", ResizeInventory, false, NWUI.T("o_markset_tip")),

        { type = "header", name = NWUI.T("h_price") },
        check(NWUI.T("o_price"), "inv", "showPrices", ResizeInventory),
        {
            type = "dropdown", name = NWUI.T("o_psrc"),
            tooltip = NWUI.T("o_psrc_tip"),
            choices = { NWUI.T("o_psrc_auto"), NWUI.T("o_psrc_ttcsp"), NWUI.T("o_psrc_own") },
            choicesValues = { "auto", "ttcsp", "own" },
            getFunc = function() return NWUI.sv.inv.priceSource end,
            setFunc = function(v) NWUI.sv.inv.priceSource = v; ResizeInventory() end,
        },
        {
            type = "dropdown", name = NWUI.T("o_ptype"),
            choices = { NWUI.T("o_pavg"), NWUI.T("o_psug") }, choicesValues = { "AVERAGE", "TTC" },
            getFunc = function() return NWUI.sv.inv.priceType end,
            setFunc = function(v) NWUI.sv.inv.priceType = v; ResizeInventory() end,
        },
        slider(NWUI.T("o_pmin"), "inv", "priceMin", 1, 100000, 100, ResizeInventory),
        check(NWUI.T("o_plow"), "inv", "priceShowLow", ResizeInventory),
        check(NWUI.T("o_pstack"), "inv", "priceStack", ResizeInventory),

        { type = "header", name = NWUI.T("h_pos") },
        { type = "button", name = NWUI.T("o_reset"), func = NWUI.ResetPositions,
          warning = NWUI.T("o_reset_warn") },
        { type = "button", name = NWUI.T("o_alwaysbar"), tooltip = NWUI.T("o_alwaysbar_tip"), func = function()
            SetSetting(SETTING_TYPE_UI, UI_SETTING_SHOW_ACTION_BAR, tostring(ACTION_BAR_SETTING_CHOICE_ON))
        end },
        { type = "button", name = NWUI.T("o_diag"), func = function() NWUI.PrintDiag() end },
    }
    -- quita los huecos (opciones que no existen en esta versión)
    local maxi = 0
    for k in pairs(options) do if type(k) == "number" and k > maxi then maxi = k end end
    local list = {}
    for i = 1, maxi do
        if options[i] then list[#list + 1] = options[i] end
    end

    -- PC con teclado: lista de Configuración > Add-ons de LibAddonMenu
    local LAM = LibAddonMenu2
    if LAM then
        -- "requiere recargar" se avisa con el icono de aviso de LibAddonMenu y
        -- el botón propio: el botón de recarga de la librería falla cuando
        -- otro addon trae dentro una copia antigua de LibAddonMenu
        for _, o in ipairs(list) do
            if o.needsReload and not o.warning then o.warning = NWUI.T("o_reload") end
        end
        NWUI.settingsPanel = LAM:RegisterAddonPanel("NWInterfazPCConsolePanel", {
            type = "panel",
            name = NWUI.title,
            displayName = "|cC9A35ENEW WORLD|r x ESO UI P/C",
            author = "Kireto",
            version = NWUI.version,
            registerForRefresh = true,
        })
        LAM:RegisterOptionControls("NWInterfazPCConsolePanel", list)
    end

    -- Mando y consola: Configuración > Add-ons de LibHarvensAddonSettings
    local LHAS = LibHarvensAddonSettings
    if LHAS then
        local panel = LHAS:AddAddon(NWUI.title, { allowDefaults = false, allowRefresh = true })
        local settings = {}
        for _, o in ipairs(list) do
            local setting = Convert(LHAS, o)
            if setting then settings[#settings + 1] = setting end
        end
        panel:AddSettings(settings)
        NWUI.settingsPanelPad = panel
    end
end
