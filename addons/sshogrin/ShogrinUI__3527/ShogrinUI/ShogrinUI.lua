SUI = SUI or {}
local ADDON_NAME = "ShogrinUI"

-- Read ## AddOnVersion (e.g., 10108) and split into "1.1.8"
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

SUI.name = ADDON_NAME
SUI.author = "|c2046e5sshogrin|r"
SUI.version = GetFormattedAddOnVersion()

-- Force active UI controls and inline text labels to re-evaluate textures on toggle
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

    -- Refresh Group frames, Guild Roster, Friends List & Character Sheet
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

    -- Force Character screen Alliance & Class controls to drop their cached handle and re-lookup
    local allianceControl = ZO_CharacterAlliance or (ZO_Character and ZO_Character:GetNamedChild("Alliance"))
    if allianceControl then
        local alliance = GetUnitAlliance("player")
        local allianceIcon = (GetAllianceBannerIcon and GetAllianceBannerIcon(alliance))
            or (GetLargeAllianceSymbolIcon and GetLargeAllianceSymbolIcon(alliance))
            or GetAllianceSymbolIcon(alliance)
        if allianceIcon and allianceIcon ~= "" then
            allianceControl:SetTexture("")
            allianceControl:SetTexture(allianceIcon)
        end
    end

    local classControl = ZO_CharacterClass or (ZO_Character and ZO_Character:GetNamedChild("Class"))
    if classControl then
        local classIcon = GetClassIcon(GetUnitClassId("player"))
        if classIcon and classIcon ~= "" then
            classControl:SetTexture("")
            classControl:SetTexture(classIcon)
        end
    end

    -- Refresh target/group unit frame labels
    if UNIT_FRAMES and UNIT_FRAMES.UpdateUnit then
        UNIT_FRAMES:UpdateUnit("reticleover")
        for i = 1, GROUP_SIZE_MAX do
            UNIT_FRAMES:UpdateUnit("group" .. i)
        end
    end
end

-- Create one dedicated TextureControl + inline-icon Label per vanilla texture so ESO64.exe
-- uploads EVERY texture to both VRAM and the C++ inline text glyph cache simultaneously.
local function PreloadAllVanillaTextures(redirectGroups, prefix, onComplete)
    if not redirectGroups then return end

    local pool = {}
    local idx = 0

    -- Pre-bake inline |t...|t text icons into the C++ font glyph cache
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

function SUI.ApplyRedirectGroup(group)
    local isEnabled = SUI.savedVars.enabledGroups[group.id]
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

function SUI.ApplyAllRedirects()
    if not SUI.RedirectGroups then return end
    for _, group in ipairs(SUI.RedirectGroups) do
        SUI.ApplyRedirectGroup(group)
    end
end

function SUI.CreateSettingsMenu()
    local LAM = LibAddonMenu2
    if not LAM or not SUI.RedirectGroups then return end

    local panelData = {
        type = "panel",
        name = "ShogrinUI",
        displayName = "|c2046e5ShogrinUI|r",
        author = SUI.author,
        version = SUI.version,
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

    for _, group in ipairs(SUI.RedirectGroups) do
        table.insert(optionsTable, {
            type = "checkbox",
            name = group.name,
            tooltip = group.tooltip,
            getFunc = function()
                return SUI.savedVars.enabledGroups[group.id]
            end,
            setFunc = function(value)
                SUI.savedVars.enabledGroups[group.id] = value
                SUI.ApplyRedirectGroup(group)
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

    LAM:RegisterAddonPanel(SUI.name .. "Options", panelData)
    LAM:RegisterOptionControls(SUI.name .. "Options", optionsTable)
end

function SUI.OnAddOnLoaded(_, addonName)
    if addonName ~= SUI.name then return end
    EVENT_MANAGER:UnregisterForEvent(SUI.name, EVENT_ADD_ON_LOADED)

    local defaults = { enabledGroups = {} }
    if SUI.RedirectGroups then
        for _, group in ipairs(SUI.RedirectGroups) do
            defaults.enabledGroups[group.id] = true
        end
    end

    SUI.savedVars = ZO_SavedVars:NewAccountWide("ShogrinUISavedVars", 1, nil, defaults)
    SUI.CreateSettingsMenu()

    if not SUI.RedirectGroups then return end

    PreloadAllVanillaTextures(SUI.RedirectGroups, ADDON_NAME, function()
        SUI.ApplyAllRedirects()
    end)
end

EVENT_MANAGER:RegisterForEvent(SUI.name, EVENT_ADD_ON_LOADED, SUI.OnAddOnLoaded)
