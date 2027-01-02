-- Fury's Account Sync - the window (/fas)

local AS = FurysAccountSync

local TABS_HEIGHT = 78   -- the tabs and the "On now" line, above the rest of the window

local win, body, bodyText, combo
local shownTab = "sync"
local SYNC_ONLY = { "Sub", "Snapshot", "Preview", "Apply", "Body", "ReportBg", "Builds" }   -- not on the Profiles tab

-- What Load build puts on the character: one tickbox each, next to the Load build button.
local PARTS = {
    { sv = "buildParts", key = "skills", text = GetString(SI_FURYSACCOUNTSYNC_SKILL_BARS),    x = 130,
        tip = GetString(SI_FURYSACCOUNTSYNC_LOAD_THE_FIVE_SKILLS_AND_THE) },
    { sv = "buildParts", key = "cp",    text = GetString(SI_LIBFURY_W_CHAMPION_STARS), x = 260,
        tip = GetString(SI_FURYSACCOUNTSYNC_SLOT_THE_BUILD_S_CHAMPION_STARS) },
    { sv = "buildParts", key = "quick", text = GetString(SI_FURYSACCOUNTSYNC_QUICKSLOTS_2),     x = 420,
        tip = GetString(SI_FURYSACCOUNTSYNC_PUT_THE_BUILD_S_POTIONS_FOOD) },
    { sv = "buildParts", key = "gear",  text = GetString(SI_LIBFURY_W_GEAR),           x = 550,
        tip = GetString(SI_FURYSACCOUNTSYNC_PUT_ON_THE_BUILD_S_ARMOR) },
}
local PART_GAP = 16   -- room between one box's words and the next box
local chosenBuild
local deleteArmed = false
local replaceArmed       -- name of the build Save build asked about replacing
local reportShown = false   -- the report line's box sits under the buttons until the window closes
local note        -- one-off line shown above the preview (e.g. "the main's setup changed")


-- Start here: one page on how it works, the same window as every Fury addon.
local START = {
    { title = GetString(SI_FURYSACCOUNTSYNC_N1_PICK_YOUR_MAIN_ACCOUNT), lines = {
        GetString(SI_FURYSACCOUNTSYNC_EVERY_ACCOUNT_ON_THIS_PC_SHARES),
    } },
    { title = GetString(SI_FURYSACCOUNTSYNC_N2_TAKE_A_SNAPSHOT), lines = {
        GetString(SI_FURYSACCOUNTSYNC_PRESS_TAKE_SNAPSHOT_ON_THE_MAIN),
    } },
    { title = GetString(SI_FURYSACCOUNTSYNC_N3_COPY_IT_TO_YOUR_OTHER), lines = {
        GetString(SI_FURYSACCOUNTSYNC_LOG_IN_ON_ANOTHER_ACCOUNT_AND_3),
        GetString(SI_FURYSACCOUNTSYNC_THE_GAME_KEEPS_SETTINGS_KEYBINDS_AND_3),
        GetString(SI_FURYSACCOUNTSYNC_IT_ONLY_CHANGES_OTHER_ADDONS_SETTINGS),
    } },
    { title = GetString(SI_FURYSACCOUNTSYNC_N4_BUILDS), lines = {
        GetString(SI_FURYSACCOUNTSYNC_TURN_ON_CHARACTER_BUILDS_IN_ACCOUNT),
        GetString(SI_FURYSACCOUNTSYNC_CHARACTER_BUILDS_ARE_MOVING_TO_FURY_2),
    } },
    { title = GetString(SI_FURYSACCOUNTSYNC_N5_IF_SOMETHING_GOES_WRONG), lines = {
        GetString(SI_FURYSACCOUNTSYNC_COPYING_ADDON_SETTINGS_CAN_BREAK_AN_2),
        GetString(SI_FURYSACCOUNTSYNC_EVERYTHING_STARTS_TURNED_OFF_THE_GEAR),
    } },
    { title = GetString(SI_FURYSACCOUNTSYNC_P_TITLE), lines = {
        GetString(SI_FURYSACCOUNTSYNC_P_WHAT_IT_DOES),
        GetString(SI_FURYSACCOUNTSYNC_P_SYNC_WAITS),
    } },
}

-- This page is now "How it works" (last step of Start here, /fas guide).
function AS.ShowStart()
    AS.Theme.StartPage(FurysAccountSync_StartHere,
        zo_strformat(GetString(SI_FURYSACCOUNTSYNC_TITLE_VERSION_SET_UP_ONE_ACCOUNT), AS.title, AS.version), START)
    FurysAccountSync_StartHereTitle:SetText(GetString(SI_FURYSACCOUNTSYNC_HOW_IT_WORKS))
end

function AS.Tip(control, text)
    AS.Theme.ShowTip(control, text)   -- the Fury Night tip box
end

local function SetBodyText(text)
    bodyText:SetText(AS.Theme.Scrub(text))   -- hidden accounts read "Hidden" in Stealth mode
    ZO_Scroll_ResetToTop(body)
end

local function StatusLine()
    local sv = AS.SV()
    local me = GetDisplayName()
    if not sv.main then
        return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_ACCOUNT_NO_MAIN_ACCOUNT_CHOSEN_YET), me)
    end
    if AS.IsMain() then return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_ACCOUNT_MAIN_ACCOUNT), me) end
    local mode = AS.AccountRecord().mode
    local id = (mode == "auto" and SI_FURYSACCOUNTSYNC_ACCOUNT_COPIES_FROM_MAIN_BY_ITSELF)
            or (mode == "ask" and SI_FURYSACCOUNTSYNC_ACCOUNT_COPIES_FROM_MAIN_ASKS)
            or SI_FURYSACCOUNTSYNC_ACCOUNT_COPIES_FROM_MAIN_ONLY_APPLY
    return zo_strformat(GetString(id), me, sv.main)
end

local function FillCombo()
    combo:ClearItems()
    local names = AS.BuildNames()
    local found = false
    for _, name in ipairs(names) do
        local b = AS.SV().builds[name]
        local label = name .. "  |c" .. AS.Theme.HEX.MUTED .. "(" .. (b.class or "?") .. ", " .. (b.char or "?") .. ")|r"
        local entry = combo:CreateItemEntry(label, function()
            chosenBuild = name
            deleteArmed = false
            win:GetNamedChild("BuildsDelete"):SetText(GetString(SI_FURYSACCOUNTSYNC_DELETE))
        end)
        combo:AddItem(entry, ZO_COMBOBOX_SUPPRESS_UPDATE)
        if name == chosenBuild then found = true end
    end
    if not found then chosenBuild = names[1] end
    combo:UpdateItems()
    if chosenBuild then
        combo:SetSelectedItemText(chosenBuild)
    else
        combo:SetSelectedItemText(GetString(SI_FURYSACCOUNTSYNC_NO_BUILDS_SAVED_YET))
    end
end

-- Tick boxes: part.sv names the saved table a box stands in, part.key its place there.
function AS.SyncParts(list)
    for _, part in ipairs(list) do
        ZO_CheckButton_SetCheckState(part.box, AS.SV()[part.sv][part.key] == true)
    end
end

function AS.PartEnter(control)
    AS.Tip(control, control.furyPart.tip)
end

-- The words next to a box tick it too.
function AS.PartLabelClicked(label)
    local part = label.furyPart
    local parts = AS.SV()[part.sv]
    parts[part.key] = not parts[part.key]
    ZO_CheckButton_SetCheckState(part.box, parts[part.key])
    PlaySound(SOUNDS.DEFAULT_CLICK)
end

local function PartToggled(box, checked)
    AS.SV()[box.furyPart.sv][box.furyPart.key] = checked
end

-- One row of boxes in `parent`, y down from its top. A box that doesn't fit starts a new row. Returns the last row's y.
function AS.MakePartBoxes(parent, list, y)
    local prefix = parent:GetName() .. "Part"
    local free = 0   -- where the words of the box before end: a longer translation pushes the next box right
    for index, part in ipairs(list) do
        local box = WINDOW_MANAGER:CreateControlFromVirtual(prefix .. index, parent, "FurysAccountSync_PartBox")
        box.furyPart = part
        part.box = box
        ZO_CheckButton_SetToggleFunction(box, PartToggled)

        local label = WINDOW_MANAGER:CreateControlFromVirtual(prefix .. "Label" .. index, parent, "FurysAccountSync_PartLabel")
        label.furyPart = part
        label:SetFont(AS.Theme.Font(LibFury.FONT_18))
        label:SetColor(AS.Theme.TEXT:UnpackRGBA())
        label:SetText(part.text)
        label:SetAnchor(LEFT, box, RIGHT, 6, 0)
        local width = box:GetWidth() + 6 + zo_ceil(label:GetTextWidth())
        local x = zo_max(part.x, free)
        if x > 0 and x + width > parent:GetWidth() then
            x, y = 0, y + 28
        end
        box:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
        free = x + width + PART_GAP
    end
    return y
end

-- The first button does what this account needs: choose the main while there is none, take a
-- snapshot on the main, and on every other account choose what happens at login.
local function FirstRole()
    if not AS.SV().main then return "main" end
    if AS.IsMain() then return "snapshot" end
    return "mode"
end

local MODE_TEXT = { off = GetString(SI_FURYSACCOUNTSYNC_AT_LOGIN_OFF), ask = GetString(SI_FURYSACCOUNTSYNC_AT_LOGIN_ASK_ME),
    auto = GetString(SI_FURYSACCOUNTSYNC_AT_LOGIN_AUTOMATIC) }
local MODE_NEXT = { off = "ask", ask = "auto", auto = "off" }
local MODE_SAID = {
    off  = GetString(SI_FURYSACCOUNTSYNC_AT_LOGIN_THIS_ACCOUNT_NOW_DOES),
    ask  = GetString(SI_FURYSACCOUNTSYNC_AT_LOGIN_THIS_ACCOUNT_NOW_OPENS),
    auto = GetString(SI_FURYSACCOUNTSYNC_AT_LOGIN_THIS_ACCOUNT_NOW_COPIES),
}

function AS.FirstButton()
    local role = FirstRole()
    if role == "main" then
        AS.MakeMain()
    elseif role == "snapshot" then
        AS.TakeSnapshot()
    else
        local rec = AS.AccountRecord()
        rec.mode = MODE_NEXT[rec.mode] or "ask"
        AS.Msg(MODE_SAID[rec.mode])
        AS.RefreshWindow()
    end
end

-- Hover tips for the three buttons at the top. A greyed-out button says why it is greyed out.
function AS.ButtonTip(control, which)
    local sv = AS.SV()
    local text
    if which == "first" then
        local role = FirstRole()
        if role == "main" then
            text = GetString(SI_FURYSACCOUNTSYNC_THE_ACCOUNT_YOU_RE_ON_BECOMES_3)
        elseif role == "snapshot" then
            text = GetString(SI_FURYSACCOUNTSYNC_SAVES_THIS_ACCOUNT_S_GAME_SETTINGS)
        else
            text = GetString(SI_FURYSACCOUNTSYNC_WHAT_THIS_ACCOUNT_DOES_AT_LOGIN)
        end
    elseif which == "apply" then
        if not sv.main then
            text = GetString(SI_FURYSACCOUNTSYNC_GREYED_OUT_BECAUSE_NO_MAIN_ACCOUNT)
        elseif AS.IsMain() then
            text = GetString(SI_FURYSACCOUNTSYNC_GREYED_OUT_BECAUSE_THIS_IS_THE_2)
        elseif not sv.snapshot then
            text = zo_strformat(GetString(SI_FURYSACCOUNTSYNC_GREYED_OUT_BECAUSE_THERE_IS_NO_SNAPSHOT), sv.main)
        else
            text = GetString(SI_FURYSACCOUNTSYNC_COPIES_THE_MAIN_ACCOUNT_S_SETUP)
        end
    end
    AS.Tip(control, text)
end

local function Layout()
    for _, name in ipairs(SYNC_ONLY) do win:GetNamedChild(name):SetHidden(false) end
    local buildsOn = AS.BuildsShown()
    local builds = win:GetNamedChild("Builds")
    builds:SetHidden(not buildsOn)
    body:ClearAnchors()
    body:SetAnchor(TOPLEFT, win, TOPLEFT, 20, (reportShown and 166 or 134) + TABS_HEIGHT)
    body:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, buildsOn and -240 or -16)
    win:GetNamedChild("ReportBg"):SetHidden(not reportShown)

    local role = FirstRole()
    local first = win:GetNamedChild("Snapshot")
    if role == "main" then
        first:SetText(GetString(SI_FURYSACCOUNTSYNC_MAKE_THIS_ACCOUNT_THE_MAIN))
    elseif role == "snapshot" then
        first:SetText(GetString(SI_FURYSACCOUNTSYNC_TAKE_SNAPSHOT))
    else
        first:SetText(MODE_TEXT[AS.AccountRecord().mode] or MODE_TEXT.off)
    end
    win:GetNamedChild("Apply"):SetEnabled(role == "mode" and AS.SV().snapshot ~= nil)
end

-- The window opens where it was last left.
function AS.SaveWindowPlace()
    AS.SV().window = { x = math.floor(win:GetLeft()), y = math.floor(win:GetTop()) }
end

-- Shows the given text in the body, or the preview of what Apply would change when there is none.
local function Refresh(report)
    if report or note or reportShown then shownTab = "sync" end   -- a report is on the Sync tab
    AS.DrawTabs(win, shownTab)
    if shownTab == "profiles" then
        for _, name in ipairs(SYNC_ONLY) do win:GetNamedChild(name):SetHidden(true) end
        return
    end
    win:GetNamedChild("Sub"):SetText(AS.Theme.Scrub(StatusLine()))
    Layout()
    if AS.BuildsShown() then
        FillCombo()
        AS.SyncParts(PARTS)
    end
    local text = report or AS.PreviewText()
    if note then text = "|c" .. AS.Theme.HEX.WARN .. note .. "|r\n\n" .. text end
    note = nil
    SetBodyText(text)
end

function AS.RefreshWindow(report)
    if not win or win:IsHidden() then return end
    Refresh(report)
end

-- "sync" or "profiles".
function AS.ShowTab(tab)
    shownTab = tab
    reportShown = false
    if SCENE_MANAGER:IsShowing(AS.SCENE) then Refresh() else AS.OpenWindow() end
end

function AS.ShowReport(text)
    if not win then return end
    shownTab = "sync"
    if win:IsHidden() then
        SCENE_MANAGER:Show(AS.SCENE)
    end
    Refresh()
    SetBodyText(text)
end

function AS.OpenWindow(message)
    note = message
    SCENE_MANAGER:Show(AS.SCENE)
    -- a report that was kept across the UI reload after a copy is shown once
    local rec = AS.AccountRecord()
    local report = rec.report
    rec.report = nil
    if type(report) == "table" then report = table.concat(report, "\n") end
    Refresh(report)
    AS.WalkthroughIfPending()   -- Start here, the first time on a new install
end

function AS.CloseWindow()
    reportShown = false
    if SCENE_MANAGER:IsShowing(AS.SCENE) then SCENE_MANAGER:Hide(AS.SCENE) end
end

-- Opens the window with the report line in a box under the buttons, selected for Ctrl+C.
function AS.ShowReportBox()
    reportShown = true
    AS.OpenWindow(GetString(SI_FURYSACCOUNTSYNC_THE_REPORT_LINE_IS_IN_THE))
    local edit = win:GetNamedChild("ReportBgEdit")
    edit:SetText(AS.ReportLine())
    edit:SelectAll()
    edit:TakeFocus()
end

function AS.ToggleWindow()
    if SCENE_MANAGER:IsShowing(AS.SCENE) then
        AS.CloseWindow()
    else
        AS.OpenWindow()
    end
end

-- Builds buttons
function AS.SaveBuildFromWindow()
    local edit = win:GetNamedChild("BuildsNameBgEdit")
    local button = win:GetNamedChild("BuildsSave")
    local name = zo_strtrim(edit:GetText())
    -- A name that is already taken asks before it replaces that build.
    if AS.SV().builds[name] and replaceArmed ~= name then
        replaceArmed = name
        button:SetText(GetString(SI_FURYSACCOUNTSYNC_REPLACE_CLICK_AGAIN))
        AS.Msg(string.format(GetString(SI_FURYSACCOUNTSYNC_THERE_IS_ALREADY_A_BUILD_CALLED_NAME), name))
        return
    end
    replaceArmed = nil
    button:SetText(GetString(SI_FURYSACCOUNTSYNC_SAVE_BUILD))
    if AS.SaveBuild(name) then
        chosenBuild = name
        edit:SetText("")
        edit:LoseFocus()
        FillCombo()
    end
end

function AS.LoadBuildFromWindow()
    if chosenBuild then
        AS.LoadBuild(chosenBuild)
    else
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_NO_BUILD_CHOSEN))
    end
end

-- Puts the chosen build into the text box as one line, selected, ready for Ctrl+C.
function AS.ShowBuildText()
    local edit = win:GetNamedChild("BuildsTextBgEdit")
    if not chosenBuild then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_PICK_A_BUILD_IN_THE_LIST))
        return
    end
    edit:SetText(AS.BuildToText(chosenBuild))
    edit:SelectAll()
    edit:TakeFocus()
    AS.Msg(string.format(GetString(SI_FURYSACCOUNTSYNC_THE_TEXT_OF_BUILD_IS_IN_THE_BOX), chosenBuild))
end

-- Adds the build whose text was pasted into the text box. A name that is taken gets a number.
function AS.AddBuildFromText()
    local edit = win:GetNamedChild("BuildsTextBgEdit")
    local name, build = AS.BuildFromText(edit:GetText())
    if not name then
        AS.Msg(build)
        return
    end
    local builds = AS.SV().builds
    local final, n = name, 2
    while builds[final] do
        final = name .. " (" .. n .. ")"
        n = n + 1
    end
    builds[final] = build
    chosenBuild = final
    edit:SetText("")
    edit:LoseFocus()
    AS.Msg(string.format(GetString(SI_FURYSACCOUNTSYNC_ADDED_BUILD_FROM_TEXT), final))
    FillCombo()
end

function AS.DeleteBuildFromWindow()
    local button = win:GetNamedChild("BuildsDelete")
    if not chosenBuild then return end
    if not deleteArmed then
        deleteArmed = true
        button:SetText(GetString(SI_FURYSACCOUNTSYNC_CLICK_TO_CONFIRM))
        return
    end
    deleteArmed = false
    button:SetText(GetString(SI_FURYSACCOUNTSYNC_DELETE))
    AS.DeleteBuild(chosenBuild)
    chosenBuild = nil
    FillCombo()
end

-- Setup
function AS.InitWindow()
    win = FurysAccountSync_Window
    AS.Theme.OnStealth(function() AS.RefreshWindow() end)   -- Stealth mode turned on or off
    body = win:GetNamedChild("Body")
    local child = body:GetNamedChild("ScrollChild")
    bodyText = WINDOW_MANAGER:CreateControl("FurysAccountSync_WindowBodyText", child, CT_LABEL)
    bodyText:SetAnchor(TOPLEFT, child, TOPLEFT, 0, 0)
    bodyText:SetWidth(700)
    bodyText:SetFont(AS.Theme.Font(LibFury.FONT_18))
    bodyText:SetColor(AS.Theme.TEXT:UnpackRGBA())

    combo = ZO_ComboBox_ObjectFromContainer(win:GetNamedChild("BuildsCombo"))
    combo:SetSortsItems(false)
    AS.MakePartBoxes(win:GetNamedChild("Builds"), PARTS, 138)

    local scene = ZO_Scene:New(AS.SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    scene:AddFragment(ZO_SimpleSceneFragment:New(win))

    AS.Theme.Window(win)
    AS.Theme.KeepSize(win, { sides = "height" })   -- taller only: the rows have fixed widths
    AS.Theme.SkinAll(win, { [win:GetNamedChild("Apply")] = "main" })   -- Fury Night buttons and text boxes
    -- The same header as every Fury addon (LibFury): title and version, Start here after them, the
    -- gear and close button at the right, each with a hover tip.
    AS.Theme.SetTitle(win, AS.title, AS.version)
    AS.Theme.StartButton(win, AS.ShowWalkthrough,
        GetString(SI_FURYSACCOUNTSYNC_NEW_HERE_A_SHORT_GUIDE_THROUGH))
    AS.Theme.CloseTip(win:GetNamedChild("Close"))
    -- The other Fury addons, one click each, in the title bar (LibFury).
    AS.Theme.TitleIcons(win, win:GetNamedChild("Settings"))

    local place = AS.SV().window
    if type(place) == "table" and type(place.x) == "number" and type(place.y) == "number" then
        win:ClearAnchors()
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, place.x, place.y)
    end
    AS.Theme.Paint(win:GetNamedChild("BuildsHeader"), AS.Theme.TEXT)
end
