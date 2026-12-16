HRIE = HRIE or {}
local ADDON_NAME = "HodorReflexesIconExtension"

-- Read ## AddOnVersion (e.g., 10401) and split into "1.4.1"
local function GetFormattedAddOnVersion()
    local addOnManager = GetAddOnManager()
    for i = 1, addOnManager:GetNumAddOns() do
        local name = addOnManager:GetAddOnInfo(i)
        if name == ADDON_NAME then
            local rawVersion = addOnManager:GetAddOnVersion(i) or 0
            local major = math.floor(rawVersion / 10000)
            local minor = math.floor((rawVersion % 10000) / 100)
            local patch = rawVersion % 100
            return string.format("%d.%d.%d", major, minor, patch)
        end
    end
    return "0.0.0"
end

HRIE.name = ADDON_NAME
HRIE.author = "|c2046e5sshogrin|r"
HRIE.version = GetFormattedAddOnVersion()

-- Force active UI controls, Hodor Reflexes elements, and inline CP labels to re-evaluate textures on toggle
local function RefreshAffectedControls()
    if NOTIFICATIONS and NOTIFICATIONS.RefreshNotificationList then
        NOTIFICATIONS:RefreshNotificationList()
    end

    if MAIN_MENU_KEYBOARD and MAIN_MENU_KEYBOARD.categoryBar then
        ZO_MenuBar_UpdateButtons(MAIN_MENU_KEYBOARD.categoryBar)
    end

    -- Refresh World Map pins (Keep Ownership, Guild Traders, Alliance Capture)
    if ZO_WorldMap_RefreshAllPOIs then
        ZO_WorldMap_RefreshAllPOIs()
    end
    if ZO_WorldMap_RefreshKeeps then
        ZO_WorldMap_RefreshKeeps()
    end

    -- Refresh Group frames, Guild Roster, Friends List & Character Sheet (Class & Champion Icons)
    if GROUP_LIST and GROUP_LIST.RefreshData then
        GROUP_LIST:RefreshData()
    end
    if GUILD_ROSTER_MANAGER and GUILD_ROSTER_MANAGER.RefreshData then
        GUILD_ROSTER_MANAGER:RefreshData()
    end
    if FRIENDS_LIST and FRIENDS_LIST.RefreshData then
        FRIENDS_LIST:RefreshData()
    end
    if CHARACTER_WINDOW and CHARACTER_WINDOW.UpdateStats then
        CHARACTER_WINDOW:UpdateStats()
    end

        -- Refresh Character screen alliance badge texture directly
    if ZO_CharacterAlliance then
        local alliance = GetUnitAlliance("player")
        local iconPath = GetLargeAllianceSymbolIcon and GetLargeAllianceSymbolIcon(alliance) or GetAllianceSymbolIcon(alliance)
        if iconPath and iconPath ~= "" then
            ZO_CharacterAlliance:SetTexture(iconPath)
        end
    end
    -- Refresh target/group unit frame CP labels
    if UNIT_FRAMES and UNIT_FRAMES.UpdateUnit then
        UNIT_FRAMES:UpdateUnit("reticleover")
        for i = 1, GROUP_SIZE_MAX do
            UNIT_FRAMES:UpdateUnit("group" .. i)
        end
    end

    -- Refresh Hodor Reflexes player rows
    if HodorReflexes then
        if HodorReflexes.modules and HodorReflexes.modules.share and HodorReflexes.modules.share.UpdatePlayers then
            HodorReflexes.modules.share.UpdatePlayers()
        end
        if HodorReflexes.UpdatePlayers then
            HodorReflexes.UpdatePlayers()
        end
    end
end

-- Create one dedicated TextureControl + inline-icon Label per vanilla texture so ESO64.exe
-- uploads EVERY texture to both VRAM and the C++ inline text glyph cache simultaneously.
local function PreloadAllVanillaTextures(redirectGroups, prefix, onComplete)
    if not redirectGroups then return end

    local pool = {}
    local idx = 0

    -- Also pre-bake inline |t...|t text icons (like champion_icon_32.dds) into the C++ font cache
    local glyphLabel = WINDOW_MANAGER:CreateControl(prefix .. "_GlyphPreload", GuiRoot, CT_LABEL)
    glyphLabel:SetFont("ZoFontGame")
    glyphLabel:SetHidden(false)
    glyphLabel:SetAlpha(0)
    glyphLabel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 0, 0)
    local inlineTags = {}

    for _, group in ipairs(redirectGroups) do
        for _, pair in ipairs(group.redirects) do
            idx = idx + 1
            local tex = WINDOW_MANAGER:CreateControl(prefix .. "_Preload_" .. idx, GuiRoot, CT_TEXTURE)
            tex:SetHidden(false)
            tex:SetAlpha(0)
            tex:SetDimensions(1, 1)
            tex:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 0, 0)
            tex:SetTexture(pair[1])
            pool[idx] = tex

            inlineTags[idx] = string.format("|t16:16:%s|t", pair[1])
        end
    end

    glyphLabel:SetText(table.concat(inlineTags, ""))

    -- Wait 100ms so the render thread commits all textures and glyph atlases to VRAM
    zo_callLater(function()
        for _, tex in ipairs(pool) do
            tex:SetTexture("")
            tex:SetHidden(true)
        end
        glyphLabel:SetText("")
        glyphLabel:SetHidden(true)
        if onComplete then
            onComplete()
        end
    end, 100)
end

function HRIE.ApplyRedirectGroup(group)
    local isEnabled = HRIE.savedVariables.enabledGroups[group.id]
    for _, pair in ipairs(group.redirects) do
        local originalPath, customPath = pair[1], pair[2]
        if isEnabled then
            RedirectTexture(originalPath, customPath)
        else
            RedirectTexture(originalPath, originalPath)
        end
    end

    RefreshAffectedControls()
end

function HRIE.ApplyAllRedirects()
    if not HRIE.RedirectGroups then return end
    for _, group in ipairs(HRIE.RedirectGroups) do
        HRIE.ApplyRedirectGroup(group)
    end
end

function HRIE.CreateSettingsMenu()
    local LAM = LibAddonMenu2
    if not LAM or not HRIE.RedirectGroups then return end

    local panelData = {
        type = "panel",
        name = "HodorReflexes Icon Extension",
        displayName = "HodorReflexes Icon Extension",
        author = HRIE.author,
        version = HRIE.version,
        registerForRefresh = true,
        registerForDefaults = true,
    }

    local optionsTable = {
        {
            type = "description",
            text = "Toggle custom icon replacements on or off. Changes apply immediately without logging out.",
        },
        {
            type = "header",
            name = "Icon Categories",
        },
    }

    for _, group in ipairs(HRIE.RedirectGroups) do
        table.insert(optionsTable, {
            type = "checkbox",
            name = group.name,
            tooltip = group.tooltip,
            getFunc = function()
                return HRIE.savedVariables.enabledGroups[group.id]
            end,
            setFunc = function(value)
                HRIE.savedVariables.enabledGroups[group.id] = value
                HRIE.ApplyRedirectGroup(group)
            end,
            default = true,
        })
    end

    --[[table.insert(optionsTable, {
        type = "button",
        name = "Reload UI",
        tooltip = "Reloads the UI so all active icons immediately redraw their textures.",
        func = function()
            ReloadUI("ingame")
        end,
        width = "half",
    })]]

    LAM:RegisterAddonPanel(HRIE.name .. "Options", panelData)
    LAM:RegisterOptionControls(HRIE.name .. "Options", optionsTable)
end

function HRIE.OnAddOnLoaded(_, addonName)
    if addonName ~= HRIE.name then return end

    EVENT_MANAGER:UnregisterForEvent(HRIE.name, EVENT_ADD_ON_LOADED)

    local defaults = { enabledGroups = {} }
    if HRIE.RedirectGroups then
        for _, group in ipairs(HRIE.RedirectGroups) do
            defaults.enabledGroups[group.id] = true
        end
    end

    HRIE.savedVariables = ZO_SavedVars:NewCharacterIdSettings("HodorReflexesIconExtensionSavedVariables", 1, GetWorldName(), defaults)
    HRIE.CreateSettingsMenu()

    if not HRIE.RedirectGroups then return end

    PreloadAllVanillaTextures(HRIE.RedirectGroups, ADDON_NAME, function()
        HRIE.ApplyAllRedirects()
    end)
end

EVENT_MANAGER:RegisterForEvent(HRIE.name, EVENT_ADD_ON_LOADED, HRIE.OnAddOnLoaded)
