-- Detección de la mordida y aviso visual.
-- Con la caña echada el juego ya está en INTERACTION_FISH, así que la mordida
-- se detecta por el consumo de cebo.
local POLL_NAME = "BiteAlertPoll"
local POLL_INTERVAL_MS = 100
local ICON_TEXTURE = "EsoUI/Art/Crafting/provisioner_indexIcon_fish_up.dds"
local ICON_SIZE = 64
local LABEL_WIDTH = 320
-- Zona de pantalla (centrada) por la que se puede mover el aviso
local RANGE_WIDTH_RATIO = 0.25
local RANGE_HEIGHT_RATIO = 0.75
BiteAlert.OFFSET_STEP = 5
local LABEL_HEIGHT = 32
local LABEL_GAP = 4

local L = BiteAlert.L

local isBiting = false
local SetBiting
local alert
local preview

-- Crea una ventana con icono y texto. Se usa para el aviso real y para la
-- vista previa del menú, que son dos ventanas independientes.
local function CreateAlertControls(windowName)
    local controls = {}

    -- Ventana propia, por encima de otros módulos
    controls.window = WINDOW_MANAGER:CreateTopLevelWindow(windowName)
    controls.window:SetDrawTier(DT_HIGH)
    controls.window:SetMouseEnabled(false)

    -- Contenedor que se muestra u oculta. La visibilidad de la ventana
    -- la gestiona el fragmento de escena, para no dibujar sobre menús.
    controls.content = WINDOW_MANAGER:CreateControl(windowName .. "Content", controls.window, CT_CONTROL)
    controls.content:SetAnchorFill(controls.window)
    controls.content:SetHidden(true)

    controls.icon = WINDOW_MANAGER:CreateControl(windowName .. "Icon", controls.content, CT_TEXTURE)
    controls.icon:SetTexture(ICON_TEXTURE)
    controls.icon:SetAnchor(TOP, controls.content, TOP, 0, 0)

    controls.label = WINDOW_MANAGER:CreateControl(windowName .. "Label", controls.content, CT_LABEL)
    controls.label:SetFont("ZoFontGameLargeBold")
    controls.label:SetDimensions(LABEL_WIDTH, LABEL_HEIGHT)
    controls.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    controls.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    controls.label:SetText(L("BITE_ALERT_TEXT"))
    controls.label:SetAnchor(TOP, controls.icon, BOTTOM, 0, LABEL_GAP)

    return controls
end

-- Límites del desplazamiento desde el centro, según el tamaño real de la pantalla
function BiteAlert.GetOffsetLimits()
    local step = BiteAlert.OFFSET_STEP
    local limitX = GuiRoot:GetWidth() * RANGE_WIDTH_RATIO / 2
    local limitY = GuiRoot:GetHeight() * RANGE_HEIGHT_RATIO / 2
    return zo_floor(limitX / step) * step, zo_floor(limitY / step) * step
end

-- Aplica la posición de las SavedVariables a las dos ventanas
function BiteAlert.ApplyLayout()
    local sv = BiteAlert.sv
    -- Si la posición guardada queda fuera del rango (otra pantalla o escala), se ajusta
    local limitX, limitY = BiteAlert.GetOffsetLimits()
    sv.offsetX = zo_min(zo_max(sv.offsetX, -limitX), limitX)
    sv.offsetY = zo_min(zo_max(sv.offsetY, -limitY), limitY)
    for _, controls in ipairs({ alert, preview }) do
        controls.window:SetDimensions(LABEL_WIDTH, ICON_SIZE + LABEL_GAP + LABEL_HEIGHT)
        controls.window:ClearAnchors()
        controls.window:SetAnchor(CENTER, GuiRoot, CENTER, sv.offsetX, sv.offsetY)
        controls.icon:SetDimensions(ICON_SIZE, ICON_SIZE)
    end
end

local function CreateAlert()
    alert = CreateAlertControls("BiteAlertWindow")
    -- Solo visible en la interfaz de juego (HUD), no en menús
    HUD_SCENE:AddFragment(ZO_SimpleSceneFragment:New(alert.window))

    -- La vista previa solo se muestra mientras el panel del menú está abierto
    preview = CreateAlertControls("BiteAlertPreviewWindow")
    preview.window:SetHidden(true)
    preview.content:SetHidden(false)

    BiteAlert.ApplyLayout()
end

function BiteAlert.SetPreviewShown(shown)
    preview.window:SetHidden(not shown)
end

function BiteAlert.IsPreviewShown()
    return not preview.window:IsHidden()
end

-- Mientras el aviso está visible se comprueba que la pesca siga activa.
-- Fuera de la mordida no hay sondeo, así que no se gasta rendimiento.
local function OnPoll()
    if GetInteractionType() ~= INTERACTION_FISH then
        SetBiting(false)
    end
end

-- Sonido de la mordida. Solo suena en la estación de cocina, así que no se
-- confunde con otros sonidos del juego al pescar.
function BiteAlert.PlayBiteSound()
    PlaySound(SOUNDS.PROVISIONING_FILLET)
end

SetBiting = function(newValue)
    if newValue == isBiting then return end
    isBiting = newValue
    alert.content:SetHidden(not isBiting)
    if isBiting then
        if BiteAlert.sv.soundEnabled then BiteAlert.PlayBiteSound() end
        EVENT_MANAGER:RegisterForUpdate(POLL_NAME, POLL_INTERVAL_MS, OnPoll)
    else
        EVENT_MANAGER:UnregisterForUpdate(POLL_NAME)
    end
end

function BiteAlert.HideAlert()
    SetBiting(false)
end

-- El juego consume una unidad de cebo justo cuando el pez muerde, al empezar
-- la animación de tirar de la caña. Ese descuento es la señal de la mordida.
local function OnInventorySlotUpdate(_, bagId, _, _, _, _, stackCountChange)
    if stackCountChange >= 0 then return end
    if bagId ~= BAG_BACKPACK and bagId ~= BAG_VIRTUAL then return end
    if GetInteractionType() ~= INTERACTION_FISH then return end
    if not BiteAlert.sv.enabled then return end
    SetBiting(true)
end

local function OnPlayerActivated()
    -- Al cargar pantalla se descarta cualquier estado anterior
    SetBiting(false)
end

local function OnAddOnLoaded(_, addonName)
    local svName = BiteAlert.ADDON_NAMES[addonName]
    if not svName then return end

    EVENT_MANAGER:UnregisterForEvent("BiteAlert", EVENT_ADD_ON_LOADED)

    BiteAlert.addonName = addonName
    BiteAlert.sv = ZO_SavedVars:NewAccountWide(svName, BiteAlert.svVersion, nil, BiteAlert.defaults, GetWorldName())
    CreateAlert()
    BiteAlert.CreateReference()

    -- Menu.lua define esta función; sin LibAddonMenu-2.0 no hace nada
    if BiteAlert.InitializeMenu then BiteAlert.InitializeMenu() end

    EVENT_MANAGER:RegisterForEvent("BiteAlert", EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EVENT_MANAGER:RegisterForEvent("BiteAlert", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnInventorySlotUpdate)
end

EVENT_MANAGER:RegisterForEvent("BiteAlert", EVENT_ADD_ON_LOADED, OnAddOnLoaded)
