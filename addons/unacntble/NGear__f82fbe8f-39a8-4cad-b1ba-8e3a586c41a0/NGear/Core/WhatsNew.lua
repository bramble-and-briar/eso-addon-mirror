local WhatsNew = {}
NGear.WhatsNew = WhatsNew

local DIALOG_ID = "NGear_WHATS_NEW"
local RELEASE_VERSION = "42"
local FEEDBACK_EMAIL = "ngear@nesoaddons.dev"
local COMPACT_FONTS = {
    ru = "EsoUI/Common/Fonts/Univers57Cyrillic-Condensed.slug",
    jp = "EsoUI/Common/Fonts/ESO_FWNTLGUDC70-DB.slug",
    zh = "EsoUI/Common/Fonts/MYingHeiPRC-W5.slug",
}
local settings
local registered

local function AddonName(suffix)
    return "|cFF0000N|r|c007FFF" .. suffix .. "|r"
end

local function ReleaseNotes()
    return NGear.L("dialogs.whats_new.body")
end

local function FooterText()
    return table.concat({
        NGear.L("dialogs.whats_new.nqol", AddonName("QOL")),
        NGear.L("dialogs.whats_new.nprogress", AddonName("Progress")),
        NGear.L("dialogs.whats_new.feedback", FEEDBACK_EMAIL),
        NGear.L("dialogs.whats_new.thanks", "NGear"),
    }, "\n\n")
end

local function BuildSidebar()
    local sidebar = CreateControlFromVirtual("NGearWhatsNewSidebar", GuiRoot, "ZO_GenericGamepadDialogBase")
    local compactFont = "ZoFontGamepad27"
    if ZO_CreateFontString then
        local fontPath = COMPACT_FONTS[NGear.Lexicon.GetLanguage()] or NGear.Util.GetDefaultFont()
        compactFont = ZO_CreateFontString(fontPath, 27, FONT_STYLE_SOFT_SHADOW_THIN or FONT_STYLE_SHADOW or 1)
    end

    local footer = WINDOW_MANAGER:CreateControl(nil, sidebar, CT_LABEL)
    footer:SetFont(compactFont)
    footer:SetColor(ZO_NORMAL_TEXT:UnpackRGBA())
    footer:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    footer:SetAnchor(BOTTOMLEFT, sidebar, BOTTOMLEFT, ZO_GAMEPAD_CONTENT_INSET_X, -12)
    footer:SetAnchor(BOTTOMRIGHT, sidebar, BOTTOMRIGHT, -40, -12)

    local separator = CreateControlFromVirtual("NGearWhatsNewSeparator", sidebar, "ZO_GamepadHorizontalDivider")
    local separatorHeight = 3
    separator:ClearAnchors()
    separator:SetHeight(separatorHeight)
    separator:GetNamedChild("Left"):SetHeight(separatorHeight)
    separator:GetNamedChild("Right"):SetHeight(separatorHeight)
    separator:SetAnchor(BOTTOMLEFT, footer, TOPLEFT, 0, -16)
    separator:SetAnchor(BOTTOMRIGHT, footer, TOPRIGHT, 0, -16)

    local viewport = sidebar.container
    viewport:ClearAnchors()
    viewport:SetAnchor(TOPLEFT, sidebar.header, BOTTOMLEFT, 0, 34)
    viewport:SetAnchor(BOTTOMRIGHT, separator, TOPRIGHT, 0, -20)
    return sidebar, footer
end

local function Show(preview)
    if not (ZO_Dialogs_ShowGamepadDialog and ZO_Dialogs_RegisterCustomDialog and GAMEPAD_DIALOGS and GAMEPAD_DIALOGS.CUSTOM) then
        return
    end

    if not registered then
        local sidebar, footer = BuildSidebar()
        ZO_Dialogs_RegisterCustomDialog(DIALOG_ID, {
            canQueue = true,
            customControl = sidebar,
            gamepadInfo = { dialogType = GAMEPAD_DIALOGS.CUSTOM, allowShowOnNextScene = true },
            title = { text = function() return NGear.L("dialogs.whats_new.title", AddonName("Gear")) end },
            mainText = { text = ReleaseNotes },
            setup = function() footer:SetText(FooterText()) end,
            narrationText = function() return SCREEN_NARRATION_MANAGER:CreateNarratableObject(FooterText()) end,
            buttons = { {
                keybind = "DIALOG_PRIMARY",
                text = SI_OK,
                callback = function(dialog)
                    if not (dialog.data and dialog.data.preview) then
                        settings.whatsNew.lastSeenVersion = RELEASE_VERSION
                    end
                end,
            } },
        })
        registered = true
    end

    ZO_Dialogs_ShowGamepadDialog(DIALOG_ID, preview and { preview = true } or nil)
end

function WhatsNew.InitializeSavedVariables()
    settings = ZO_SavedVars:NewAccountWide(NGear.Settings.SAVED_VARIABLES_NAME, NGear.Settings.SAVED_VARIABLES_VERSION,
        nil, { whatsNew = { lastSeenVersion = "" } }, nil, "$InstallationWide")
end

function WhatsNew.ShowUnread()
    if settings.whatsNew.lastSeenVersion ~= RELEASE_VERSION then Show(false) end
end

function WhatsNew.Preview()
    SCENE_MANAGER:ShowBaseScene()
    zo_callLater(function() Show(true) end, 0)
end
