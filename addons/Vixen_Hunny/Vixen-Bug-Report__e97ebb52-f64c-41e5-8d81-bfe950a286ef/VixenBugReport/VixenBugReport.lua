-- Vixen Bug Report: pick an add-on, write what went wrong, send it.
--
-- An add-on can't talk to a server, it can only ask the game to open a link. So the report is put in a link
-- and the website keeps it. api/bugs.py reads the link and must match this:
--   BASE/api/bug/submit?a=<account>&t=<written>&p=<piece>&n=<pieces>&d=<data>
--   data  base64url of the report's text, cut into pieces
-- The link is not signed, so the website can't be sure the account name is real.
local VBR = VixenBugReport
local NAME, TITLE = "VixenBugReport", "Vixen Bug Report"
local BASE = "https://eso.demoness.site"
local MAX_URL = 1950
local MAX_CHARS = 1500            -- even in 3-byte letters this fits in the 5 pieces the website takes
local MIN_CHARS = 10
local CHOOSE = "Choose an addon"
local DIALOG = "VIXEN_BUG_REPORT_WRITE"

local sv
local nextPiece = 1
local status = "Nothing sent yet."

local function Trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

-- The first `bytes` bytes of s, without cutting a letter in half.
local function Cut(s, bytes)
    if #s <= bytes then return s end
    while bytes > 0 and s:byte(bytes + 1) >= 128 and s:byte(bytes + 1) < 192 do bytes = bytes - 1 end
    return s:sub(1, bytes) .. "..."
end

---------------------------------------------------------------------------
-- the report
---------------------------------------------------------------------------
-- A changed report is a new one; an unchanged one sent again is recognised by the website.
local function Set(key, value)
    if sv[key] == value then return end
    sv[key] = value
    sv.written, nextPiece = 0, 1
end

local function InstalledVersion(folder)
    local manager = GetAddOnManager()
    for i = 1, manager:GetNumAddOns() do
        if manager:GetAddOnInfo(i) == folder then return manager:GetAddOnVersion(i) end
    end
end

local function ReportText()
    local folder
    for _, addon in ipairs(VBR.ADDONS) do
        if addon[1] == sv.addon then folder = addon[2] end
    end
    local body = Trim(sv.text)
    local lines = { sv.addon .. ": " .. Cut(body:match("^[^\r\n]+"), 70) }
    local function Info(key, value)
        if value and value ~= "" then lines[#lines + 1] = key .. "=" .. tostring(value) end
    end
    Info("v", folder and InstalledVersion(folder))
    Info("client", GetESOVersionString())
    Info("api", GetAPIVersion())
    Info("lang", GetCVar("language.2"))
    Info("server", GetWorldName())
    Info("zone", zo_strformat("<<1>>", GetPlayerActiveZoneName()))
    return table.concat(lines, "\n") .. "\n\n" .. body
end

function VBR.BuildLinks()
    local account = GetDisplayName()
    if account:sub(1, 1) ~= "@" then account = "@" .. account end
    if sv.written == 0 then sv.written = GetTimeStamp() end
    local format = "%s/api/bug/submit?a=%s&t=%d&p=%d&n=%d&d=%s"
    local function Link(piece, pieces, data)
        return format:format(BASE, VBR.UrlEncode(account), sv.written, piece, pieces, data)
    end
    local data = VBR.Base64Url(ReportText())
    local size = MAX_URL - #Link(1, 1, "")
    local count, links = math.ceil(#data / size), {}
    for i = 1, count do
        links[i] = Link(i, count, data:sub((i - 1) * size + 1, i * size))
    end
    return links
end

---------------------------------------------------------------------------
-- the settings tab
---------------------------------------------------------------------------
local function Refresh()
    local LAM = LibAddonMenu2
    local console = LAM.LHASConversion and LAM.LHASConversion.settingTables[NAME]
    if console then
        console:UpdateControls()
    elseif VBR.panel then
        CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", VBR.panel)
    end
end

local function Say(text, isError)
    status = text
    ZO_Alert(isError and UI_ALERT_CATEGORY_ERROR or UI_ALERT_CATEGORY_ALERT, nil, text)
    Refresh()
end

function VBR.Send()
    if sv.addon == CHOOSE then return Say("Choose which add-on the bug is in first.", true) end
    if #Trim(sv.text) < MIN_CHARS then return Say("Write a little more about the bug first.", true) end
    local links = VBR.BuildLinks()
    local piece = nextPiece
    RequestOpenUnsafeURL(links[piece])
    if piece < #links then
        nextPiece = piece + 1
        Say(("Part %d of %d opened. Come back and press Send again for the next part."):format(piece, #links))
    else
        nextPiece = 1
        Say("Opened in your browser. The web page tells you if the report arrived.")
    end
end

function VBR.Clear()
    Set("addon", CHOOSE)
    Set("text", "")
    Say("Cleared.")
end

-- The game's own multi-line box for controllers: LibAddonMenu's box has only one line on console.
local function RegisterWriteDialog()
    ZO_Dialogs_RegisterCustomDialog(DIALOG, {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
        title = { text = TITLE },
        mainText = { text = "What happened, what did you expect, and how can I make it happen again?" },
        setup = function(dialog) dialog:setupFunc() end,
        parametricList = {
            {
                template = "ZO_Gamepad_GenericDialog_Parametric_TextFieldItem_Multiline",
                templateData = {
                    setup = function(control, data, selected)
                        control.highlight:SetHidden(not selected)
                        local edit = control.editBoxControl
                        edit.textChangedCallback = nil
                        edit:SetMaxInputChars(MAX_CHARS)
                        edit:SetDefaultText("Describe the bug")
                        edit:SetText(sv.text)
                        edit.textChangedCallback = function(box) Set("text", box:GetText()) end
                        data.control = control
                    end,
                    callback = function(dialog)
                        dialog.entryList:GetTargetData().control.editBoxControl:TakeFocus()
                    end,
                    narrationText = ZO_GetDefaultParametricListEditBoxNarrationText,
                },
            },
            {
                template = "ZO_GamepadTextFieldSubmitItem",
                templateData = {
                    text = "Done",
                    setup = ZO_SharedGamepadEntry_OnSetup,
                    callback = function() ZO_Dialogs_ReleaseDialogOnButtonPress(DIALOG) end,
                },
            },
        },
        blockDialogReleaseOnPress = true,
        buttons = {
            {
                keybind = "DIALOG_PRIMARY",
                text = SI_GAMEPAD_SELECT_OPTION,
                callback = function(dialog)
                    local target = dialog.entryList:GetTargetData()
                    if target and target.callback then target.callback(dialog) end
                end,
            },
            {
                keybind = "DIALOG_NEGATIVE",
                text = SI_GAMEPAD_BACK_OPTION,
                callback = function() ZO_Dialogs_ReleaseDialogOnButtonPress(DIALOG) end,
            },
        },
        finishedCallback = Refresh,
    })
end

local function CreatePanel()
    local choices = { CHOOSE }
    for _, addon in ipairs(VBR.ADDONS) do choices[#choices + 1] = addon[1] end

    local options = {
        {
            type = "description",
            text = "Found a bug in one of my add-ons? Choose the add-on, describe the bug and press Send. Your browser opens to deliver it.",
        },
        {
            type = "dropdown",
            name = "Add-on",
            tooltip = "Which add-on is the bug in?",
            choices = choices,
            getFunc = function() return sv.addon end,
            setFunc = function(value) Set("addon", value) end,
            scrollable = true,
            width = "full",
        },
    }
    local function Add(option) options[#options + 1] = option end

    if IsKeyboardUISupported() then
        Add({
            type = "editbox",
            name = "What went wrong?",
            tooltip = "What happened, what you expected, and how to make it happen again.",
            isMultiline = true,
            isExtraWide = true,
            maxChars = MAX_CHARS,
            getFunc = function() return sv.text end,
            setFunc = function(value) Set("text", value) end,
            width = "full",
        })
    else
        RegisterWriteDialog()
        Add({
            type = "button",
            name = "Write your report",
            tooltip = "Opens a text box with several lines.",
            func = function() ZO_Dialogs_ShowGamepadDialog(DIALOG) end,
        })
        Add({
            type = "description",
            text = function()
                local text = Trim(sv.text)
                return "Your report: " .. (text == "" and "(empty)" or (Cut(text, 200):gsub("|", "||")))
            end,
        })
    end

    Add({
        type = "button",
        name = "Send",
        tooltip = "Sends your report with your account name, the add-on's version, game version, language, server and current zone.",
        func = VBR.Send,
    })
    Add({ type = "description", text = function() return "Status: " .. status end })
    Add({ type = "button", name = "Clear", tooltip = "Empties the report so you can write a new one.", func = VBR.Clear })

    local LAM = LibAddonMenu2
    VBR.panel = LAM:RegisterAddonPanel(NAME, {
        type = "panel",
        name = TITLE,
        displayName = TITLE,
        author = "Vixen Hunny",
        version = "1.0.0",
        registerForRefresh = IsKeyboardUISupported(),      -- console: Refresh() does it
    })
    LAM:RegisterOptionControls(NAME, options)
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("VixenBugReport_SV", 1, nil, { addon = CHOOSE, text = "", written = 0 })
    sv.key = nil        -- older versions saved a website key here
    local known = false
    for _, addon in ipairs(VBR.ADDONS) do known = known or addon[1] == sv.addon end
    if not known then sv.addon = CHOOSE end        -- it was renamed or removed from the list
    CreatePanel()
end)
