-- Re-Improved Death Recap, standalone: the slice of Common Works that DeathRecap.lua uses.
-- Built by dev/build-death-recap.py; Generated.lua (strings and defaults) loads first.

local CW = ReImprovedDeathRecap
local UI = CW.UI
local EM = EVENT_MANAGER
local WM = WINDOW_MANAGER

CW.name = "ReImprovedDeathRecap"
CW.inGameplay = true

UI.FONTS = { ["DM Sans SemiBold"] = "ReImprovedDeathRecap/fonts/DMSans-SemiBold.slug" }
function UI.RefreshFontChoices() end

-- No edge or insets: an exact solid rectangle.
function UI.CreateSolidBar(name, parent, drawLevel)
    local bar = WM:CreateControl(name, parent, CT_BACKDROP)
    bar:SetEdgeTexture("", 1, 1, 0, 0)
    bar:SetInsets(0, 0, 0, 0)
    bar:SetEdgeColor(0, 0, 0, 0)
    bar:SetDrawLayer(DL_OVERLAY)
    bar:SetDrawLevel(drawLevel)
    return bar
end

function UI.ApplyWidgetPosition(frame, key)
    local p = CW.SavedVars[key]
    frame:ClearAnchors()
    frame:SetAnchor(p.point, GuiRoot, p.relativePoint, p.x, p.y)
end

function UI.SaveWidgetPosition(frame, key)
    local _, point, _, relativePoint, offsetX, offsetY = frame:GetAnchor(0)
    CW.SavedVars[key] = { point = point, relativePoint = relativePoint, x = offsetX, y = offsetY }
end

local widget
function CW.RegisterHudWidget(setPlacementMode, applyVisibility)
    widget = { set = setPlacementMode, apply = applyVisibility }
end

function UI.SettingsPanelOpen() return CW.settingsOpen == true end
function CW.ShowSettingsAt() LibAddonMenu2:OpenToPanel(CW.settingsPanel) end

-- HUD_UI_SCENE hides just before HUD_SCENE shows; settle before reading either.
local function QueueGameplay()
    EM:RegisterForUpdate(CW.name .. "Scene", 50, function()
        EM:UnregisterForUpdate(CW.name .. "Scene")
        CW.inGameplay = HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()
        widget.apply()
    end)
end

EM:RegisterForEvent(CW.name, EVENT_ADD_ON_LOADED, function(_, addOnName)
    if addOnName ~= CW.name then return end
    EM:UnregisterForEvent(CW.name, EVENT_ADD_ON_LOADED)
    -- Common Works carries this same recap (OptionalDependsOn loads it first); two would
    -- record every death twice, so the keybind drives its copy instead.
    if CommonWorksUI then
        CW.ToggleDeathRecap = CommonWorksUI.ToggleDeathRecap
        return
    end
    CW.SavedVars = ZO_SavedVars:NewAccountWide("ReImprovedDeathRecap_SV", 1, nil, CW.defaults, GetWorldName())

    local LAM = LibAddonMenu2
    CW.settingsPanel = LAM:RegisterAddonPanel("RIDR_Settings", {
        type = "panel", name = CW.L.DR_TITLE, displayName = "|cEBE4B8" .. CW.L.DR_TITLE .. "|r",
        version = CW.version, website = CW.CWUI_URL, registerForRefresh = true, registerForDefaults = true,
    })
    local options = CW.DeathRecapOptions()
    table.insert(options, 2, { type = "description", text = CW.L.RIDR_PART_OF })
    LAM:RegisterOptionControls("RIDR_Settings", options)
    for event, on in pairs({ ["LAM-PanelOpened"] = true, ["LAM-PanelClosed"] = false }) do
        CALLBACK_MANAGER:RegisterCallback(event, function(p)
            if p ~= CW.settingsPanel then return end
            CW.settingsOpen = on
            widget.set(on)
        end)
    end

    HUD_SCENE:RegisterCallback("StateChange", QueueGameplay)
    HUD_UI_SCENE:RegisterCallback("StateChange", QueueGameplay)
    CW.UpdateDeathRecap()
end)
