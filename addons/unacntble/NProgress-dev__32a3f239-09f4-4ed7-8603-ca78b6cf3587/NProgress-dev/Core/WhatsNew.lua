local WhatsNew = {}
NProgress.WhatsNew = WhatsNew

local RELEASE_VERSION = "1"
local DIALOG_ID = "NProgress_WHATS_NEW"
local FEEDBACK_EMAIL = "nprogress@nesoaddons.dev"
local saved
local dialogCreated = false

local function Brand(suffix)
    return "|cff0000N|r|c007fff" .. suffix .. "|r"
end

local function FooterText()
    return NProgress.L("dialogs.whats_new.nqol", Brand("QOL"))
        .. "\n\n" .. NProgress.L("dialogs.whats_new.ngear", Brand("Gear"))
        .. "\n\n" .. NProgress.L("dialogs.whats_new.feedback", FEEDBACK_EMAIL)
        .. "\n\n" .. NProgress.L("dialogs.whats_new.thanks", "NProgress")
end

local function BodyText()
    return NProgress.L("dialogs.whats_new.body")
end

local function CreateSidebar()
    local sidebar = CreateControlFromVirtual("NProgressWhatsNewSidebar", GuiRoot, "ZO_GenericGamepadDialogBase")
    local font = NProgress.Util.CreateFontString(NProgress.Util.GetDefaultFont(), 27, "ZoFontGamepad27")

    local footer = WINDOW_MANAGER:CreateControl(nil, sidebar, CT_LABEL)
    footer:SetFont(font)
    footer:SetColor(ZO_NORMAL_TEXT:UnpackRGBA())
    footer:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    footer:SetAnchor(BOTTOMLEFT, sidebar, BOTTOMLEFT, ZO_GAMEPAD_CONTENT_INSET_X, -12)
    footer:SetAnchor(BOTTOMRIGHT, sidebar, BOTTOMRIGHT, -40, -12)

    local divider = CreateControlFromVirtual("NProgressWhatsNewDivider", sidebar, "ZO_GamepadHorizontalDivider")
    divider:ClearAnchors()
    local dividerHeight = 3
    divider:SetHeight(dividerHeight)
    divider:GetNamedChild("Left"):SetHeight(dividerHeight)
    divider:GetNamedChild("Right"):SetHeight(dividerHeight)
    divider:SetAnchor(BOTTOMLEFT, footer, TOPLEFT, 0, -16)
    divider:SetAnchor(BOTTOMRIGHT, footer, TOPRIGHT, 0, -16)

    sidebar.container:ClearAnchors()
    sidebar.container:SetAnchor(TOPLEFT, sidebar.header, BOTTOMLEFT, 0, 34)
    sidebar.container:SetAnchor(BOTTOMRIGHT, divider, TOPRIGHT, 0, -20)

    ZO_Dialogs_RegisterCustomDialog(DIALOG_ID, {
        canQueue = true,
        customControl = sidebar,
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.CUSTOM, allowShowOnNextScene = true },
        title = { text = function() return NProgress.L("dialogs.whats_new.title", Brand("Progress")) end },
        mainText = { text = BodyText },
        setup = function() footer:SetText(FooterText()) end,
        narrationText = function() return SCREEN_NARRATION_MANAGER:CreateNarratableObject(FooterText()) end,
        buttons = { {
            keybind = "DIALOG_PRIMARY",
            text = SI_OK,
            callback = function(dialog)
                if not (dialog.data and dialog.data.preview) then
                    saved.whatsNew.lastSeenVersion = RELEASE_VERSION
                end
            end,
        } },
    })
end

local function Open(preview)
    if not (GAMEPAD_DIALOGS and GAMEPAD_DIALOGS.CUSTOM and ZO_Dialogs_RegisterCustomDialog and ZO_Dialogs_ShowGamepadDialog) then
        return
    end
    if not dialogCreated then
        CreateSidebar()
        dialogCreated = true
    end
    ZO_Dialogs_ShowGamepadDialog(DIALOG_ID, preview and { preview = true } or nil)
end

function WhatsNew.InitializeSavedVariables()
    saved = NProgress.Settings.NewAccountWide({ whatsNew = { lastSeenVersion = "" } }, "$InstallationWide")
end

function WhatsNew.ShowUnread()
    if saved.whatsNew.lastSeenVersion ~= RELEASE_VERSION then Open(false) end
end

function WhatsNew.Preview()
    SCENE_MANAGER:ShowBaseScene()
    zo_callLater(function() Open(true) end, 0)
end
