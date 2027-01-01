-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Report a bug or suggest something (/herald report). The window shows the whole report before
-- anything happens. Its button opens the form on the web, filled in, after the game has asked.
-- Nothing is ever sent by the addon itself, and no name of a character or an account goes along.
local HUD = BlackmoonHerald
local WM = WINDOW_MANAGER
local FORM = "https://operationblackmoon.com/report"
HUD.FORM_READY = true -- false takes the button away while there is no form on the web
local LONGEST_LINK = 1900 -- longer ones can get lost on the way from the game to the browser
local MOST_LETTERS, HEIGHT = 1500, 760
local GOLD, QUIET, BODY, SMALL = { 0.93, 0.74, 0.36 }, { 0.75, 0.72, 0.65 }, "$(BOLD_FONT)|18|soft-shadow-thin", "$(MEDIUM_FONT)|15|soft-shadow-thin"
local KINDS = { { "bug", "Report a bug", "What went wrong, and what were you doing just before?" }, { "suggestion", "Suggest something", "What would you like Blackmoon Herald to do?" } }
local window

-- An error text can hold a name, for example that of a window. Names are taken out.
local function WithoutNames(text)
    for _, name in ipairs({ GetDisplayName(), GetRawUnitName("player"), zo_strformat("<<1>>", GetRawUnitName("player")) }) do
        name = (name or ""):gsub("^@", "")
        if #name > 1 then
            local at = 1
            while true do
                local from, to = text:lower():find(name:lower(), at, true)
                if not from then break end
                text = text:sub(1, from - 1) .. "(name)" .. text:sub(to + 1)
                at = from + 6
            end
        end
    end
    return text
end

local function Errors()
    local lines = {}
    local function Add(key, text) lines[#lines + 1] = string.format("%s: %s", key, tostring(text):sub(1, 220):gsub("%s+", " ")) end
    for _, key in ipairs(HUD.ERROR_KEYS()) do
        local value = HUD.sv[key]
        if type(value) == "table" then for part, text in pairs(value) do Add(key .. " " .. tostring(part), text) end else Add(key, value) end
    end
    return #lines > 0 and table.concat(lines, "\n") or "none"
end

-- Every saved error of the addon ends in "Error" or "Errors".
function HUD.ERROR_KEYS()
    local keys, raw = {}, getmetatable(HUD.sv)
    raw = raw and type(raw.__index) == "table" and raw.__index or HUD.sv
    for _, source in ipairs({ raw, HUD.sv }) do
        for key in pairs(source) do if type(key) == "string" and key:find("Errors?$") then keys[key] = true end end
    end
    local list = {}
    for key in pairs(keys) do list[#list + 1] = key end
    table.sort(list)
    return list
end

local function Addons()
    local manager, names = GetAddOnManager(), {}
    for i = 1, manager:GetNumAddOns() do
        local name, _, _, _, enabled = manager:GetAddOnInfo(i)
        if enabled then names[#names + 1] = name end
    end
    return table.concat(names, ", ")
end

-- short: without the list of addons.
local function Report(short)
    local own = window.edit:GetText()
    local parts = {
        own ~= "" and own or "(nothing written yet)",
        "",
        "Blackmoon Herald " .. HUD.VERSION .. " (build " .. HUD.BUILD .. "), game " .. GetAPIVersion() .. ", language " .. GetCVar("language.2"),
        string.format("Screen %d x %d, layout %s", GuiRoot:GetWidth() * GetUIGlobalScale(), GuiRoot:GetHeight() * GetUIGlobalScale(), HUD.LayoutName(HUD.sv.layout or "32:9")),
    }
    if window.kind == "bug" then
        parts[#parts + 1] = "Saved errors: " .. Errors()
        parts[#parts + 1] = "Addons: " .. (short and "left out, the link would be too long" or Addons())
    end
    return WithoutNames(table.concat(parts, "\n"))
end

local function Encode(text)
    return (text:gsub("[^%w%-%._~]", function(letter) return string.format("%%%02X", letter:byte()) end))
end

-- The link and how much of the report is in it: "all", "short" or "none".
local function Link()
    for _, amount in ipairs({ "all", "short" }) do
        local link = FORM .. "#kind=" .. window.kind .. "&report=" .. Encode(Report(amount == "short"))
        if #link <= LONGEST_LINK then return link, amount end
    end
    return FORM .. "#kind=" .. window.kind, "none"
end
HUD.ReportLink = Link

local HINTS = {
    all = "The form opens with this report already in it. You still press Send there yourself.",
    short = "The form opens with this report in it, only without the list of addons.",
    none = "This one is too long for a link: click Copy, press Ctrl+C, open the form and paste with Ctrl+V.",
}
local function Refresh()
    window.shown:SetText(Report())
    window.shown:SetCursorPosition(0)
    local _, amount = Link()
    window.tip:SetText(HUD.FORM_READY and HUD.Words(HINTS[amount]) or "The form is not on the web yet. This window can only show and copy the report.")
    local empty = window.edit:GetText():gsub("%s", "") == ""
    window.send:SetHidden(empty or not HUD.FORM_READY)
    window.left:SetText(string.format("%d letters left", MOST_LETTERS - (window.edit.GetNumCharacters and window.edit:GetNumCharacters() or #window.edit:GetText())))
end

local function Box(name, x, y, width, height)
    local hole = WM:CreateControl("BlackmoonHeraldReport" .. name, window, CT_BACKDROP)
    hole:SetDimensions(width, height)
    hole:SetAnchor(TOPLEFT, window, TOPLEFT, x, y)
    hole:SetCenterColor(0.02, 0.018, 0.014, 1)
    hole:SetEdgeTexture("", 1, 1, 1)
    hole:SetEdgeColor(0.55, 0.4, 0.2, 1)
    return WM:CreateControlFromVirtual("BlackmoonHeraldReport" .. name .. "Edit", hole, "ZO_DefaultEditMultiLineForBackdrop")
end

local function Create()
    local Kit = HUD.Kit
    local x, width = Kit.RIGHT_X + 8, Kit.RIGHT_W - 8
    window = Kit.Window("BlackmoonHeraldReport", "Bugs and suggestions", "Nothing leaves the game before you click, and you see all of it first.", HEIGHT)
    window.question = HUD.Page.Text(window, "Question", BODY, x, 108, width, 26, TEXT_ALIGN_LEFT, 0.93, 0.84, 0.62)
    window.edit = Box("Own", x, 138, width, 170)
    window.edit:SetMaxInputChars(MOST_LETTERS)
    window.left = HUD.Page.Text(window, "LettersLeft", SMALL, x, 312, width, 22, TEXT_ALIGN_RIGHT, QUIET[1], QUIET[2], QUIET[3])
    HUD.Page.Text(window, "WholeTitle", BODY, x, 330, width, 26, TEXT_ALIGN_LEFT, GOLD[1], GOLD[2], GOLD[3]):SetText("The whole report, without any names of you or your characters")
    window.shown = Box("Shown", x, 360, width, 262)
    window.shown:SetMaxInputChars(20000)
    window.shown:SetEditEnabled(false)
    window.shown.padSkip = true
    window.tip = HUD.Page.Text(window, "Tip", SMALL, x, 630, width, 44, TEXT_ALIGN_LEFT, QUIET[1], QUIET[2], QUIET[3])
    window.edit:SetHandler("OnTextChanged", Kit.Guard(function() if window.kind then Refresh() end end))
    local copy = Kit.Button(window, window, "Copy", "Copy", 130, Kit.Guard(function()
        window.shown:TakeFocus()
        window.shown:SelectAll()
        window.tip:SetText("Everything is selected now. Press Ctrl+C to copy it.")
    end))
    copy:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, x, -24)
    window.send = Kit.Button(window, window, "Send", "Open the form", 200, Kit.Guard(function() RequestOpenUnsafeURL((Link())) end))
    window.send:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, x + 145, -24)
    Kit.Button(window, window, "Close", "Close", 130, function() HUD.HideWindow(window) end):SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, -48, -24)
    Kit.AddChoices(window, { KINDS[1][2], KINDS[2][2] }, Kit.Guard(function(number)
        window.kind = KINDS[number][1]
        window.question:SetText(KINDS[number][3])
        Refresh()
    end))
end

function HUD.ToggleReport(delay)
    local ok, message = pcall(function()
        if not window then Create() end
        HUD.Kit.Toggle(window, delay, function() window.Choose(window.chosen or 1) end)
    end)
    if not ok then
        HUD.sv.reportError = tostring(message)
        d("Blackmoon Herald: the report window could not open. The reason is saved for the next look at the addon.")
    end
end
