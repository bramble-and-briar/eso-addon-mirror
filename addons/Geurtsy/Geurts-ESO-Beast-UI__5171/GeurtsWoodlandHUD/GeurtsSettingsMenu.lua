-- Ship the same file with each add-on so any enabled Geurts add-on can create the menu.
local beast = GeurtsESOBeast
if beast.settingsMenu then return end

local PANEL_ID = "GeurtsSettingsPanel"
local addonNames = {
    GeurtsBuildSnapshot = "Build Snapshot",
    GeurtsWoodlandHUD = "Geurts ESO Beast UI",
    GeurtsXPChat = "XP Chat",
}
local options, sections = {}, {}
local settingsButtons = {}
local panel, pendingSection, controlsCreated

local function SetSection(addonId, name, controls)
    local section = sections[addonId]
    if not section then
        section = { type = "submenu", name = name, reference = PANEL_ID .. addonId,
            tooltip = "Open the settings and actions for " .. name .. "." }
        sections[addonId] = section
        options[#options + 1] = section
    end
    section.controls = controls
end

local function AddInstalledSections()
    local manager = GetAddOnManager()
    for index = 1, manager:GetNumAddOns() do
        local addonId = manager:GetAddOnInfo(index)
        local name = addonNames[addonId]
        if name then
            SetSection(addonId, name, {
                { type = "description", text = "Enable this add-on and reload the UI to use its settings." },
            })
        end
    end
end

local function CollectDefaults(controls, defaults)
    for _, option in ipairs(controls) do
        if option.default ~= nil and option.setFunc then defaults[#defaults + 1] = option end
        if option.type == "submenu" then CollectDefaults(option.controls, defaults) end
    end
end

local function AddResetOption(name, controls)
    local defaults = {}
    CollectDefaults(controls, defaults)
    if #defaults == 0 then return end

    controls[#controls + 1] = {
        type = "button", name = "Reset defaults", isDangerous = true,
        tooltip = "Restore the default preferences for " .. name .. ".",
        warning = "Restore the default settings for " .. name .. "?",
        func = function()
            for _, option in ipairs(defaults) do option.setFunc(option.default) end
        end,
    }
end

local function OpenPendingSection()
    if not controlsCreated or not pendingSection then return end
    local submenu = _G[pendingSection.reference]
    if submenu and submenu.label and not submenu.open then
        local click = submenu.label:GetHandler("OnMouseUp")
        if click then click(submenu.label, MOUSE_BUTTON_INDEX_LEFT, true) end
    end
    pendingSection = nil
end

local settingsMenu = {}
beast.settingsMenu = settingsMenu

function settingsMenu.BevelButton(button, addonId, wide)
    local bevel = WINDOW_MANAGER:CreateControl(nil, button, CT_TEXTURE)
    bevel:SetAnchorFill(button)
    bevel:SetMouseEnabled(false)
    bevel:SetDrawLayer(DL_OVERLAY)
    bevel:SetTexture("/" .. addonId .. "/ButtonBevel.dds")
    if wide then
        bevel:SetTextureCoords(0, 1, 0.5, 0.75)
    else
        bevel:SetTextureCoords(0, 0.5, 0, 0.5)
    end
    return bevel
end

function settingsMenu.Register(addonId, controls)
    local menu = LibAddonMenu2
    if not menu then return end
    if not panel then AddInstalledSections() end

    local name = addonNames[addonId]
    AddResetOption(name, controls)
    for index, option in ipairs(controls) do
        if option.type == "button" then
            option.reference = option.reference or PANEL_ID .. addonId .. "Button" .. index
            settingsButtons[option.reference] = addonId
        end
    end
    SetSection(addonId, name, controls)
    table.sort(options, function(left, right) return left.name < right.name end)
    if panel then return end

    panel = menu:RegisterAddonPanel(PANEL_ID, {
        type = "panel", name = "! Geurts", displayName = "Geurts",
        keywords = "Geurts Build Snapshot ESO Beast UI Woodland HUD XP Chat",
        registerForRefresh = true,
    })
    menu:RegisterOptionControls(PANEL_ID, options)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function(createdPanel)
        if createdPanel ~= panel then return end
        for reference, addonId in pairs(settingsButtons) do
            local control = _G[reference]
            if control and control.button then settingsMenu.BevelButton(control.button, addonId, true) end
        end
    end)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(openedPanel)
        if openedPanel == panel then
            controlsCreated = true
            OpenPendingSection()
        end
    end)
end

function settingsMenu.Open(addonId)
    if not panel or not sections[addonId] then return false end
    pendingSection = sections[addonId]
    LibAddonMenu2:OpenToPanel(panel)
    if not panel:IsHidden() then OpenPendingSection() end
    return true
end
