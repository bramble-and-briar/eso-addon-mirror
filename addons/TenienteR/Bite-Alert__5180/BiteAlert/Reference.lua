-- Referencia visual del cuadro de pesca del juego ("Pescar (cebo)" y "Mantener
-- pulsado para seleccionar cebo"). Solo se muestra desde el menú, para colocar el
-- aviso respecto a él. Es una copia propia: no toca el cuadro real del juego.
BiteAlert = BiteAlert or {}

local L = BiteAlert.L

-- Posición y espaciados del cuadro del retículo del juego, respecto al centro de la pantalla
local PROMPT_OFFSET_X = 45
local PROMPT_OFFSET_Y = 40
local KEYBIND_OFFSET_X = 20
local LINE_GAP = 6
local CONTEXT_MAX_WIDTH = 380

local window
local keybind
local context
local additionalInfo
local isShown = false

-- Mismo texto que arma el juego para un punto de pesca, con el cebo elegido
local function RefreshText()
    local action = GetString(SI_GAMECAMERAACTIONTYPE16)
    local lureIndex = GetFishingLure()
    local text
    if lureIndex and lureIndex > 0 then
        local lureName = GetFishingLureInfo(lureIndex)
        text = zo_strformat(SI_GAME_CAMERA_TARGET_ADDITIONAL_INFO_BAIT, action, lureName)
    else
        text = zo_strformat(SI_GAME_CAMERA_TARGET_ADDITIONAL_INFO, action, GetString(SI_NO_BAIT_OR_LURE_SELECTED))
    end
    context:SetText(L("REFERENCE_HOLE_NAME"))
    keybind:SetText(text)
    additionalInfo:SetText(GetString(SI_HOLD_TO_SELECT_BAIT))
end

function BiteAlert.CreateReference()
    window = WINDOW_MANAGER:CreateTopLevelWindow("BiteAlertReferenceWindow")
    window:SetDrawTier(DT_HIGH)
    window:SetMouseEnabled(false)
    window:SetAnchorFill(GuiRoot)
    window:SetHidden(true)

    local interact = WINDOW_MANAGER:CreateControl("BiteAlertReferenceInteract", window, CT_CONTROL)
    interact:SetDimensions(200, 50)
    interact:SetAnchor(LEFT, window, CENTER, PROMPT_OFFSET_X, PROMPT_OFFSET_Y)

    context = WINDOW_MANAGER:CreateControl("BiteAlertReferenceContext", interact, CT_LABEL)
    context:SetFont("ZoInteractionPrompt")
    context:SetDimensionConstraints(0, 0, CONTEXT_MAX_WIDTH, 0)
    context:SetAnchor(BOTTOMLEFT, interact, BOTTOMLEFT, 0, 0)

    keybind = WINDOW_MANAGER:CreateControlFromVirtual("BiteAlertReferenceKeybind", interact, "ZO_KeybindButton")
    keybind:SetupStyle(KEYBIND_STRIP_STANDARD_STYLE)
    keybind:SetKeybind("GAME_CAMERA_INTERACT")
    keybind:SetMouseEnabled(false)
    keybind:SetAnchor(TOPLEFT, context, BOTTOMLEFT, KEYBIND_OFFSET_X, LINE_GAP)

    additionalInfo = WINDOW_MANAGER:CreateControl("BiteAlertReferenceAdditionalInfo", interact, CT_LABEL)
    additionalInfo:SetFont("ZoInteractionPrompt")
    additionalInfo:SetColor(ZO_CONTRAST_TEXT:UnpackRGBA())
    additionalInfo:SetAnchor(TOPLEFT, keybind:GetNamedChild("NameLabel"), BOTTOMLEFT, 0, LINE_GAP)
end

function BiteAlert.SetReferenceShown(shown)
    isShown = shown
    if shown then RefreshText() end
    window:SetHidden(not shown)
end

function BiteAlert.IsReferenceShown()
    return isShown
end
