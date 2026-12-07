NQOL = NQOL or {}

local WhatsNew = {}

local DIALOG_NAME = "NQOL_WHATS_NEW"
local FEEDBACK_EMAIL = "nqol@nesoaddons.dev"

local defaults = {
    whatsNew = {
        lastSeenVersion = "",
    },
}

local savedVariables
local dialogRegistered = false

local function GetContent()
    return NQOL.WhatsNewContent
end

local function GetSettings()
    local settings = NQOL.Settings.GetSection(savedVariables, defaults, "whatsNew")
    NQOL.Settings.Default(settings, defaults.whatsNew, "lastSeenVersion")
    return settings
end

local function GetContentVersion()
    local content = GetContent()
    if type(content) ~= "table" or type(content.version) ~= "string" or content.version == "" then
        return nil
    end

    return content.version
end

local function GetContentMessage()
    local content = GetContent()
    if type(content) ~= "table" or type(content.messages) ~= "table" then
        return ""
    end

    local language = NQOL.Lexicon.GetLanguage()
    return content.messages[language] or content.messages.en or ""
end

local function GetFooterText()
    local colorize = NQOL.Util.ColorizeAddonName
    return NQOL.L("dialogs.whats_new.other_addons.ngear", colorize("NGear"))
        .. "\n\n" .. NQOL.L("dialogs.whats_new.other_addons.nprogress", colorize("NProgress"))
        .. "\n\n" .. NQOL.L("dialogs.whats_new.feedback", FEEDBACK_EMAIL)
        .. "\n\n" .. NQOL.L("dialogs.whats_new.thanks")
end

local function GetFullMessage()
    return GetContentMessage() .. "\n\n" .. GetFooterText()
end

local function CreateGamepadDialog()
    local dialog = CreateControlFromVirtual("NQOL_WhatsNewDialog", GuiRoot, "ZO_GenericGamepadDialogBase")
    local smallFont = NQOL.Util.CreateFontString(NQOL.Util.GetDefaultFont(), 27, "ZoFontGamepad27")

    local footer = WINDOW_MANAGER:CreateControl(nil, dialog, CT_LABEL)
    footer:SetFont(smallFont)
    footer:SetColor(ZO_NORMAL_TEXT:UnpackRGBA())
    footer:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    footer:SetAnchor(BOTTOMLEFT, dialog, BOTTOMLEFT, ZO_GAMEPAD_CONTENT_INSET_X, -12)
    footer:SetAnchor(BOTTOMRIGHT, dialog, BOTTOMRIGHT, -40, -12)

    local divider = CreateControlFromVirtual("NQOL_WhatsNewAddonsDivider", dialog, "ZO_GamepadHorizontalDivider")
    local dividerHeight = 3
    divider:ClearAnchors()
    divider:SetHeight(dividerHeight)
    -- The center texture follows the height of the template's two end caps.
    divider:GetNamedChild("Left"):SetHeight(dividerHeight)
    divider:GetNamedChild("Right"):SetHeight(dividerHeight)
    divider:SetAnchor(BOTTOMLEFT, footer, TOPLEFT, 0, -16)
    divider:SetAnchor(BOTTOMRIGHT, footer, TOPRIGHT, 0, -16)

    -- Reserve space above the footer as its localized text wraps.
    dialog.container:ClearAnchors()
    dialog.container:SetAnchor(TOPLEFT, dialog.header, BOTTOMLEFT, 0, 34)
    dialog.container:SetAnchor(BOTTOMRIGHT, divider, TOPRIGHT, 0, -20)
    return dialog, footer
end

local function MarkSeen()
    local contentVersion = GetContentVersion()
    if contentVersion then
        GetSettings().lastSeenVersion = contentVersion
    end
end

local function RegisterDialog()
    if dialogRegistered or not ZO_Dialogs_RegisterCustomDialog then
        return
    end

    local dialogInfo = {
        canQueue = true,
        gamepadInfo = {
            dialogType = GAMEPAD_DIALOGS and GAMEPAD_DIALOGS.BASIC,
            allowShowOnNextScene = true,
        },
        title = {
            text = function()
                local addonName = NQOL.Util.ColorizeAddonName("NQOL")
                return NQOL.L("dialogs.whats_new.title", addonName)
            end,
        },
        mainText = {
            text = GetFullMessage,
        },
        buttons = {
            {
                keybind = "DIALOG_PRIMARY",
                text = SI_OK,
                callback = function(dialog)
                    if not (dialog and dialog.data and dialog.data.preview) then
                        MarkSeen()
                    end
                end,
            },
        },
    }

    if ZO_Dialogs_ShowGamepadDialog and GAMEPAD_DIALOGS and GAMEPAD_DIALOGS.CUSTOM and CreateControlFromVirtual then
        local control, footer = CreateGamepadDialog()
        dialogInfo.gamepadInfo.dialogType = GAMEPAD_DIALOGS.CUSTOM
        dialogInfo.customControl = control
        dialogInfo.mainText.text = GetContentMessage
        dialogInfo.setup = function()
            footer:SetText(GetFooterText())
        end
        dialogInfo.narrationText = function()
            return SCREEN_NARRATION_MANAGER:CreateNarratableObject(GetFooterText())
        end
    end

    ZO_Dialogs_RegisterCustomDialog(DIALOG_NAME, dialogInfo)
    dialogRegistered = true
end

local function ShowDialog(isPreview)
    RegisterDialog()

    local data = isPreview and { preview = true } or nil
    if ZO_Dialogs_ShowGamepadDialog then
        ZO_Dialogs_ShowGamepadDialog(DIALOG_NAME, data)
    elseif ZO_Dialogs_ShowPlatformDialog then
        ZO_Dialogs_ShowPlatformDialog(DIALOG_NAME, data)
    elseif ZO_Dialogs_ShowDialog then
        ZO_Dialogs_ShowDialog(DIALOG_NAME, data)
    elseif NQOL.Chat and NQOL.Chat.Message then
        NQOL.Chat.Message(GetFullMessage(), NQOL.L("dialogs.whats_new.feature_name"))
        if not isPreview then
            MarkSeen()
        end
    end
end

function WhatsNew.Preview()
    if GetContentVersion() then
        ShowDialog(true)
    end
end

function WhatsNew.InitializeSavedVariables()
    savedVariables = NQOL.Settings.NewAccountWide(defaults, "$InstallationWide")
end

function WhatsNew.Initialize(isFirstRun)
    if not GetContentVersion() then
        return
    end

    if isFirstRun then
        MarkSeen()
        return
    end

    local settings = GetSettings()
    if settings.lastSeenVersion == GetContentVersion() then
        return
    end

    ShowDialog()
end

function WhatsNew.ResetMessage()
    GetSettings().lastSeenVersion = ""
end

NQOL.WhatsNew = WhatsNew
