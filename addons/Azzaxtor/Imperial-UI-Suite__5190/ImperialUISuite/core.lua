-- Imperial UI Suite: jezgro. Odlucuje koji delovi se ucitavaju.
ImperialUI = ImperialUI or {}
local UI = ImperialUI
UI.name = "ImperialUISuite"
UI.modules = {
    { "ImperialBars", "Bars (health, magicka, stamina, target)" },
    { "ImperialBossTimer", "World Boss Timer" },
    { "ImperialMinimap", "Minimap" },
    { "ImperialSkillTimer", "Skill Timer & DPS Meter" },
    { "ImperialChat", "Chat" },
    { "ImperialPrice", "Prices (TTC)" },
    { "ImperialGroupFrames", "Group" }
}

-- poseban (samostalni) Imperial addon koji je takodje ukljucen ima prednost
UI.standalone = {}
pcall(function()
    local m = GetAddOnManager()
    for i = 1, m:GetNumAddOns() do
        local name, _, _, _, enabled = m:GetAddOnInfo(i)
        if enabled and name ~= UI.name then UI.standalone[name] = true end
    end
end)

-- da li se kod dela uopste ucitava (provera pri ucitavanju fajla)
function UI.Use(name)
    return not UI.standalone[name]
end

-- da li je deo ukljucen (citamo posle ucitavanja podesavanja)
function UI.IsOn(name)
    if UI.standalone[name] then return false end
    local m = ImperialUI_Modules
    return not (type(m) == "table" and m[name] == false)
end

function UI.SetOn(name, on)
    ImperialUI_Modules = ImperialUI_Modules or {}
    ImperialUI_Modules[name] = on and true or false
end

local function Print(msg) d("|cC9A55A[Imperial UI Suite]|r " .. msg) end

EVENT_MANAGER:RegisterForEvent(UI.name, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= UI.name then return end
    EVENT_MANAGER:UnregisterForEvent(UI.name, EVENT_ADD_ON_LOADED)
    ImperialUI_Modules = ImperialUI_Modules or {}
end)

EVENT_MANAGER:RegisterForEvent(UI.name, EVENT_PLAYER_ACTIVATED, function()
    EVENT_MANAGER:UnregisterForEvent(UI.name, EVENT_PLAYER_ACTIVATED)
    local off = {}
    for _, m in ipairs(UI.modules) do
        if UI.standalone[m[1]] then
            Print(string.format("The separate add-on %s is also enabled, so Imperial UI Suite skips that part. Disable one of them in the Add-Ons list.", m[1]))
        elseif not UI.IsOn(m[1]) then
            table.insert(off, m[2])
        end
    end
    if #off > 0 then Print(string.format("Disabled parts: %s (turn them on in the /imperial menu).", table.concat(off, ", "))) end
end)
