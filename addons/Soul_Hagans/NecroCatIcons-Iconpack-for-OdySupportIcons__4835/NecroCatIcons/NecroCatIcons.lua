NecroCatIcons = NecroCatIcons or {}
local NCI = NecroCatIcons

NCI.name = "NecroCatIcons"

local OSI = OSI
local string_lower = string.lower

-- 1. Список всех путей к текстурам
local ICONS = {
    ["Кошка"]        = "NecroCatIcons/imgs/Necrocat.dds",
    ["Кошка2"]       = "NecroCatIcons/imgs/Necrocat2.dds",
    ["Кошка3"]       = "NecroCatIcons/imgs/Necrocat3.dds",
    ["Кошка4"]       = "NecroCatIcons/imgs/Necrocat4.dds",
    ["Кошка5"]       = "NecroCatIcons/imgs/Necrocat_Chibi.dds",
    ["Praid"]        = "NecroCatIcons/imgs/Pra1d.dds",
    ["Praid2"]       = "NecroCatIcons/imgs/Pra1d2.dds",
    ["Praid3"]       = "NecroCatIcons/imgs/Pra1d3.dds",
    ["Pra1d4"]       = "NecroCatIcons/imgs/Pra1d4.dds",
    ["Julia"]        = "NecroCatIcons/imgs/Julia.dds",
    ["Julia2"]       = "NecroCatIcons/imgs/Julia2.dds",
    ["Julia3"]       = "NecroCatIcons/imgs/Julia3.dds",
    ["Julia4"]       = "NecroCatIcons/imgs/Julia4.dds",
    ["Julia5"]       = "NecroCatIcons/imgs/JuliaGoose.dds",
    ["Julia6"]       = "NecroCatIcons/imgs/Julia_Chibi.dds",
    ["Avi"]          = "NecroCatIcons/imgs/AviryNa.dds",
    ["Avi2"]         = "NecroCatIcons/imgs/AviryNa2.dds",
    ["Avi3"]         = "NecroCatIcons/imgs/AviryNa3.dds",
    ["StarIDNova"]   = "NecroCatIcons/imgs/StarIDNova.dds",
    ["StarIDNova2"]   = "NecroCatIcons/imgs/StarIDNova2.dds",
    ["Soul_Hagans"]  = "NecroCatIcons/imgs/SoulHagans.dds",
    ["Soul_Hagans2"] = "NecroCatIcons/imgs/SoulHagans2.dds",
    ["Soul_Hagans3"] = "NecroCatIcons/imgs/SoulHagans3.dds",
    ["Soul_Hagans4"] = "NecroCatIcons/imgs/Soul_Hagans_Chibi.dds",
    ["Tegaro"]       = "NecroCatIcons/imgs/Tegaro.dds",
    ["Moonrae"]      = "NecroCatIcons/imgs/Moonrae.dds",
    ["Crown"]        = "NecroCatIcons/imgs/Crown.dds",
    ["Tesoshnik"]    = "NecroCatIcons/imgs/Tesoshnik.dds",
    ["DontUp"]       = "NecroCatIcons/imgs/DontUp.dds",
    ["F"]            = "NecroCatIcons/imgs/F.dds",
    ["Loot"]         = "NecroCatIcons/imgs/Loot.dds",
    ["Trash"]         = "NecroCatIcons/imgs/Trash.dds",
    ["Tank"]         = "NecroCatIcons/imgs/Tank.dds",
    ["Tails"]        = "NecroCatIcons/imgs/tails.dds",
    ["Wildmile98"]   = "NecroCatIcons/imgs/Wildmile98.dds",
    ["Wildmile98(2)"]   = "NecroCatIcons/imgs/Wildmile98(2).dds",
    ["UrgonianStuffs"]      = "NecroCatIcons/imgs/UrgonianStuffs.dds",
    ["s0lnywko"]            = "NecroCatIcons/imgs/s0lnywko.dds",
    ["Kilert007"]           = "NecroCatIcons/imgs/Kilert007.dds",
    ["CrainDex"]           = "NecroCatIcons/imgs/CrainDex.dds",
    ["AvisWhite"]           = "NecroCatIcons/imgs/Avis.dds",
    ["andyvalua"]           = "NecroCatIcons/imgs/andyvalua.dds",
    ["oriOrihara"]           = "NecroCatIcons/imgs/oriOrihara.dds",
}

-- 2. Привязка иконок к аккаунтам по умолчанию
local DEFAULT_USERS = {
    ["@NecroCat_Crimson"]   = ICONS["Кошка3"],
    ["@horusgor"]           = ICONS["Кошка2"],
    ["@Gonzo-Cat"]          = ICONS["Кошка2"],
    ["@Praid_Crimson"]      = ICONS["Praid3"],
    ["@Chio-Cill"]          = ICONS["Julia"],
    ["@AviryNa"]            = ICONS["Avi"],
    ["@Star_ID.Nova"]       = ICONS["StarIDNova"],
    ["@Soul_Hagans"]        = ICONS["Soul_Hagans3"],
    ["@Tegaro"]             = ICONS["Tegaro"],
    ["@Moonrae"]            = ICONS["Moonrae"],
    ["@TESOSHNIK"]          = ICONS["Tesoshnik"],
    ["@TESOSHNIK_REBIRTH"]  = ICONS["Tesoshnik"],
    ["@Primo_Kilert007"]    = ICONS["Tails"],
    ["@Jerry_Russo"]        = ICONS["Tails"],
    ["@SoulBeast"]          = ICONS["Tails"],
    ["@Wildmile98"]         = ICONS["Wildmile98(2)"],
    ["@ArgonianStuffs"]     = ICONS["UrgonianStuffs"],
    ["@upuckiss"]           = ICONS["s0lnywko"],
    ["@Kilert007"]          = ICONS["Kilert007"],
    ["@CrainDex"]          = ICONS["CrainDex"],
    ["@Jengette"]          = ICONS["CrainDex"],
    ["@Jillian-Jay"]          = ICONS["CrainDex"],
    ["@normton"]          = ICONS["CrainDex"],
    ["@AvisWhite"]          = ICONS["AvisWhite"],
    ["@AndyValua25"]          = ICONS["andyvalua"],
    ["@oriOrihara"]          = ICONS["oriOrihara"],
}

-- 3. Регистрация в OSI
local function ApplyIconsToOSI()
    local activeUsers = {}
    for account, path in pairs(DEFAULT_USERS) do
        if not NCI.sv.hidden[string_lower(account)] then
            activeUsers[account] = path
        end
    end
    OSI.AddUniqueIconPack(activeUsers)

    local customIcons = {}
    for _, path in pairs(ICONS) do
        table.insert(customIcons, path)
    end
    OSI.AddCustomIconPack(customIcons)

    OSI.RefreshData()
end

function NCI.IsKnownAccount(accountName)
    if not accountName or accountName == "" then return false end
    return NCI.lowerToAccount[string_lower(accountName)] ~= nil
end

function NCI.IsHidden(accountName)
    if not accountName or accountName == "" then return false end
    return NCI.sv.hidden[string_lower(accountName)] == true
end

function NCI.SetHidden(accountName, isHidden)
    if not accountName or accountName == "" then return end
    local lower = string_lower(accountName)
    local canonical = NCI.lowerToAccount[lower]
    if not canonical then return end

    if isHidden then
        NCI.sv.hidden[lower] = true
        OSI.AddUniqueIconPack({ [canonical] = false })
    else
        NCI.sv.hidden[lower] = nil
        OSI.AddUniqueIconPack({ [canonical] = DEFAULT_USERS[canonical] })
    end

    OSI.RefreshData()

    if NCI.RefreshUI then
        NCI.RefreshUI()
    end
end

function NCI.ToggleHidden(accountName)
    NCI.SetHidden(accountName, not NCI.IsHidden(accountName))
end

function NCI.ResetAllHidden()
    NCI.sv.hidden = {}
    OSI.AddUniqueIconPack(DEFAULT_USERS)
    OSI.RefreshData()

    if NCI.RefreshUI then
        NCI.RefreshUI()
    end
end

function NCI.HideAll()
    local hiddenPack = {}
    for account in pairs(DEFAULT_USERS) do
        NCI.sv.hidden[string_lower(account)] = true
        hiddenPack[account] = false
    end
    OSI.AddUniqueIconPack(hiddenPack)
    OSI.RefreshData()

    if NCI.RefreshUI then
        NCI.RefreshUI()
    end
end

-- 4. Запуск при загрузке
local function OnAddOnLoaded(event, addonName)
    if addonName ~= NCI.name then return end

    EVENT_MANAGER:UnregisterForEvent(NCI.name, EVENT_ADD_ON_LOADED)

    NCI.defaults = DEFAULT_USERS
    NCI.lowerToAccount = {}
    for account in pairs(DEFAULT_USERS) do
        NCI.lowerToAccount[string_lower(account)] = account
    end

    NCI.sv = ZO_SavedVars:NewAccountWide("NecroCatIconsVars", 1, nil, { hidden = {}, windowHeight = 540 }, GetWorldName())

    ApplyIconsToOSI()

    NCI.InitUI()
    NCI.InitContextMenu()

    SLASH_COMMANDS["/ncicons"] = function()
        NCI.ToggleUI()
    end
end

EVENT_MANAGER:RegisterForEvent(NCI.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)