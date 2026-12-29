-- Fury's Quality of Life - Group finder window, one row: its text, colors, tooltip and right-click
-- menu, and what a click does (apply, whisper, watch, hide).

local QOL = FurysQualityOfLife
local GF = QOL.GF
local S = QOL.SV
local Text = GF.Text

local NAME, ROW_H, ICON, ROLES = GF.NAME, GF.ROW_H, GF.ICON, GF.ROLES

local FONT = LibFury.FONT_13
local TITLE_MAX = 210            -- widest a title may be before it is cut
local CP_WIDTH = 22              -- the "CP" column at the right edge
local COUNT_WIDTH = ICON + 4     -- one role column
GF.ROLES_WIDTH = CP_WIDTH + #ROLES * COUNT_WIDTH   -- all of them, with the CP column
local DIM = "6E6A96"
local JOINED_BG, JOINED_TEXT = ZO_ColorDef:New(0.37, 0.9, 0.63, 0.22), ZO_ColorDef:New("BFF5D8")
local APPLIED_BG, APPLIED_TEXT = ZO_ColorDef:New(0.94, 0.78, 0.45, 0.22), ZO_ColorDef:New("F7E2B0")
local ROW_TEXT = ZO_ColorDef:New("ECEAF8")
local ROLE_COLOR = { [LFG_ROLE_TANK] = "5CC2FF", [LFG_ROLE_HEAL] = "5EE6A0", [LFG_ROLE_DPS] = "F09A5C" }
local PLEDGE_ICON = "EsoUI/Art/Journal/journal_Quest_Repeat.dds"
local STICKER_ICON = "EsoUI/Art/Collections/collections_tabIcon_itemSets_up.dds"

-- Applying, whispering
-- Applying, whispering
local function Current(d)
    -- Listing numbers change with each search: make sure the row still means the same group.
    if d.index <= GetGroupFinderSearchNumListings() and GetGroupFinderSearchListingLeaderDisplayNameByIndex(d.index) == d.leader then
        return true
    end
    ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.GENERAL_ALERT_ERROR,
        GetString("SI_GROUPFINDERACTIONRESULT", GROUP_FINDER_ACTION_RESULT_FAILED_LISTING_NOT_AVAILABLE))
    return false
end

-- The game's apply dialog keeps a listing by its number, and a search gives the numbers out anew.
local APPLY_DIALOG = "GROUP_FINDER_APPLICATION_KEYBOARD"
local asked   -- the listing that dialog was opened for

function GF.Asking()
    return asked ~= nil and ZO_Dialogs_IsShowing(APPLY_DIALOG)
end

-- Results that came in anyway: the question goes away when its number is another group now.
function GF.DropOldQuestion()
    if GF.Asking() and not Current(asked) then ZO_Dialogs_ReleaseDialog(APPLY_DIALOG) end
end

function GF.Apply(d)
    if not Current(d) then return end
    local result = GetGroupFinderSearchListingJoinabilityResult(d.index)
    if result ~= GROUP_FINDER_ACTION_RESULT_SUCCESS then
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.GENERAL_ALERT_ERROR, GetString("SI_GROUPFINDERACTIONRESULT", result))
        return
    end
    GF.lastApply = GetFrameTimeSeconds()
    -- Auto-accept groups with no invite code join at once, unless you are in a group (the game's
    -- dialog says what happens to it). Everything else gets the game's own apply dialog.
    if d.auto and not d.code and not IsUnitGrouped("player") then
        result = RequestApplyToGroupListing(d.index, "")
        if result ~= GROUP_FINDER_ACTION_RESULT_SUCCESS then
            ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.GENERAL_ALERT_ERROR, GetString("SI_GROUPFINDERACTIONRESULT", result))
        end
        return
    end
    asked = d
    ZO_Dialogs_ShowPlatformDialog(APPLY_DIALOG, ZO_GroupListingSearchData:New(d.index))
end

local function Whisper(d)
    local role = GetString("SI_LFGROLE", GetSelectedLFGRole())
    local code = d.short ~= "" and d.short or d.place
    if GF.HasDifficulty(d.category) and S().gfVet then code = "v" .. code end
    local text = GF.WhisperTemplate()
    -- function replacements: a "%" in a title is plain text, never a pattern code
    text = string.gsub(text, "{role}", function() return role end)
    text = string.gsub(text, "{cp}", tostring(GF.MyCP()))
    text = string.gsub(text, "{short}", function() return code end)
    text = string.gsub(text, "{title}", function() return d.title end)
    StartChatInput(text, CHAT_CHANNEL_WHISPER, d.leader)
end

-- Tooltip and menu
-- Achievement links in a listing's text: |H1:achievement:id:...|h|h
local function Achievements(text)
    local links = {}
    for link in string.gmatch(text, "|H%d:achievement:[^|]*|h[^|]*|h") do links[#links + 1] = link end
    return links
end

local function RowTip(d)
    local lines = {}
    if S().gfTipName and d.place ~= "" then
        local place = d.place
        if d.primary ~= "" and GF.HasDifficulty(d.category) then
            place = string.format("%s (%s)", place, d.primary)
        end
        lines[#lines + 1] = QOL.Theme.VIOLET:Colorize(place)
    end
    lines[#lines + 1] = QOL.Theme.SUB:Colorize(string.format("%s \194\183 %s", d.leader, zo_strformat(SI_UNIT_NAME, d.char)))
    if d.desc ~= "" then lines[#lines + 1] = d.desc end
    -- What each linked achievement asks for, in full
    for _, link in ipairs(Achievements(d.title .. " " .. d.desc)) do
        local id = GetAchievementIdFromLink(link)
        if id and id ~= 0 then
            local name, description = GetAchievementInfo(id)
            lines[#lines + 1] = string.format("%s %s", QOL.Theme.VIOLET:Colorize(zo_strformat("<<1>>:", name)),
                zo_strformat("<<1>>", description))
        end
    end
    if d.needsCP > 0 then
        local cp = Text(SI_FURYSQUALITYOFLIFE_GF_NEEDS_CP, d.needsCP)
        lines[#lines + 1] = d.lowCP and QOL.Theme.WARN:Colorize(cp) or cp
    end
    if d.auto then lines[#lines + 1] = GetString(SI_GROUP_FINDER_FILTERS_AUTO_ACCEPT) end
    if d.code then lines[#lines + 1] = GetString(SI_GROUP_FINDER_FILTERS_INVITE_CODE) end
    if d.pledge then
        lines[#lines + 1] = zo_iconFormat(PLEDGE_ICON, 16, 16) .. " " .. GetString(SI_FURYSQUALITYOFLIFE_GF_PLEDGE_TODAY)
    end
    if d.sticker then
        lines[#lines + 1] = zo_iconFormat(STICKER_ICON, 16, 16) .. " " .. GetString(SI_FURYSQUALITYOFLIFE_GF_STICKER_MISSING)
    end
    if d.joined then
        lines[#lines + 1] = QOL.Theme.GOOD:Colorize(GetString(SI_FURYSQUALITYOFLIFE_GF_YOUR_GROUP))
    elseif d.applied then
        lines[#lines + 1] = QOL.Theme.WARN:Colorize(GetString(SI_FURYSQUALITYOFLIFE_GF_APPLIED))
    else
        lines[#lines + 1] = QOL.Theme.MUTED:Colorize(GetString(SI_FURYSQUALITYOFLIFE_GF_ROW_HINT))
    end
    return { title = d.title, text = table.concat(lines, "\n") }
end

local function RowMenu(row)
    local d = row.data
    if not d then return end
    ClearMenu()
    AddMenuItem(GetString(d.auto and SI_GROUP_FINDER_JOIN_KEYBIND or SI_GROUP_FINDER_APPLY_KEYBIND), function() GF.Apply(d) end)
    AddMenuItem(Text(SI_FURYSQUALITYOFLIFE_GF_WHISPER, d.leader), function() Whisper(d) end)
    for _, link in ipairs(Achievements(d.title .. " " .. d.desc)) do
        local id = GetAchievementIdFromLink(link)
        local name = id and id ~= 0 and GetAchievementInfo(id)
        if name then
            AddMenuItem(string.format("[%s]", zo_strformat("<<1>>", name)), function() ZO_PopupTooltip_SetLink(link) end)
        end
    end
    if d.place ~= "" then
        if S().gfWatchList[d.place] then
            AddMenuItem(Text(SI_FURYSQUALITYOFLIFE_GF_UNWATCH, d.place), function() S().gfWatchList[d.place] = nil end)
        else
            AddMenuItem(Text(SI_FURYSQUALITYOFLIFE_GF_WATCH_PLACE, d.place), function() S().gfWatchList[d.place] = true end)
        end
    end
    AddMenuItem(GetString(SI_FURYSQUALITYOFLIFE_GF_HIDE_LISTING), function()
        GF.hiddenNow[d.key] = true
        GF.Refresh()
    end)
    if d.place ~= "" then
        AddMenuItem(Text(SI_FURYSQUALITYOFLIFE_GF_HIDE_PLACE, d.place), function()
            S().gfHidden[d.place] = true
            GF.Refresh()
        end)
    end
    AddMenuItem(Text(SI_FURYSQUALITYOFLIFE_GF_BLACKLIST, d.leader), function()
        S().gfBlacklist[d.leader] = true
        GF.Refresh()
    end)
    ShowMenu(row.control)
end

-- Making and filling a row
function GF.Label(parent, color)
    local label = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    label:SetFont(QOL.Theme.Font(FONT))
    label:SetColor(ZO_ColorDef:New(color or "ECEAF8"):UnpackRGBA())
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetHeight(ROW_H)
    return label
end

function GF.MakeRow(index)
    local T = QOL.Theme
    local control = WINDOW_MANAGER:CreateControl(NAME .. "Row" .. index, GF.win.top, CT_CONTROL)
    control:SetHeight(ROW_H)
    control:SetMouseEnabled(true)
    local row = { control = control, counts = {} }
    row.bg = WINDOW_MANAGER:CreateControl(nil, control, CT_TEXTURE)
    row.bg:SetAnchorFill(control)
    row.bg:SetDrawLayer(DL_BACKGROUND)
    row.bg:SetColor(0, 0, 0, 0)
    row.marks = GF.Label(control, "F7E2B0")
    row.code = GF.Label(control, "B4B0D8")
    row.title = GF.Label(control)
    row.title:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.title:SetMaxLineCount(1)
    for _, role in ipairs(ROLES) do
        local count = GF.Label(control, ROLE_COLOR[role])
        count:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        count:SetWidth(ICON + 4)
        row.counts[role] = count
    end
    row.cp = GF.Label(control, "FFC857")
    row.cp:SetText("CP")
    control:SetHandler("OnMouseEnter", function()
        if row.data then T.ShowTip(control, RowTip(row.data)) end
    end)
    control:SetHandler("OnMouseExit", T.HideTip)
    control:SetHandler("OnMouseDoubleClick", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and row.data then GF.Apply(row.data) end
    end)
    control:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_RIGHT and upInside then RowMenu(row) end
    end)
    GF.win.rows[index] = row
    return row
end

local function FillCounts(row, d)
    for _, role in ipairs(ROLES) do
        local r = d.roles[role]
        local count = row.counts[role]
        count:SetText(tostring(r.have))
        local full = r.have >= r.want
        count:SetColor(ZO_ColorDef:New(full and DIM or ROLE_COLOR[role]):UnpackRGBA())
    end
end

local function ColorRow(row, d)
    if d.joined then
        row.bg:SetColor(JOINED_BG:UnpackRGBA())
        row.title:SetColor(JOINED_TEXT:UnpackRGBA())
    elseif d.applied then
        row.bg:SetColor(APPLIED_BG:UnpackRGBA())
        row.title:SetColor(APPLIED_TEXT:UnpackRGBA())
    else
        row.bg:SetColor(0, 0, 0, 0)
        row.title:SetColor(ROW_TEXT:UnpackRGBA())
    end
end

-- Puts a listing in a row and widens the columns (code, title, marks) to fit it.
function GF.FillRow(row, d, columns)
    row.data = d
    row.code:SetText(d.short ~= "" and string.format("[%s]", d.short) or "")
    local marks = ""
    if d.pledge then marks = marks .. zo_iconFormat(PLEDGE_ICON, 14, 14) end
    if d.sticker then marks = marks .. zo_iconFormat(STICKER_ICON, 14, 14) end
    row.marks:SetText(marks)
    row.title:SetText(d.title)
    -- measured on their own (the labels may still be narrower from the last fill)
    local scale = GetUIGlobalScale()
    columns.code = zo_max(columns.code, zo_ceil(row.code:GetStringWidth(row.code:GetText()) / scale))
    columns.marks = zo_max(columns.marks, marks ~= "" and 14 * (d.pledge and d.sticker and 2 or 1) or 0)
    columns.title = zo_max(columns.title, zo_min(TITLE_MAX, zo_ceil(row.title:GetStringWidth(d.title) / scale) + 2))
    FillCounts(row, d)
    row.cp:SetHidden(not d.lowCP)
    row.blink = S().gfBlink and d.lastBoss and not d.joined and not d.applied
    ColorRow(row, d)
    row.control:SetHidden(false)
end

-- Columns: [marks][code] title .... T H D CP
local function CodeLeft(columns)
    return 4 + columns.marks + (columns.marks > 0 and 2 or 0)
end

function GF.RowWidth(columns)
    return CodeLeft(columns) + columns.code + 6 + columns.title + 6 + #ROLES * COUNT_WIDTH + 4 + CP_WIDTH
end

-- Lines up one thing per role from the right edge: the counts of a row, or the icons over them.
function GF.PlaceRoles(controls, parent, inset)
    local x = -CP_WIDTH
    for k = #ROLES, 1, -1 do
        local control = controls[ROLES[k]]
        control:ClearAnchors()
        control:SetAnchor(RIGHT, parent, RIGHT, x - inset, 0)
        x = x - COUNT_WIDTH
    end
end

function GF.PlaceRow(row, index, columns, width)
    row.control:ClearAnchors()
    row.control:SetAnchor(TOPLEFT, GF.win.top, TOPLEFT, 0, (ROW_H + 2) + (index - 1) * ROW_H)
    row.control:SetWidth(width)
    row.marks:ClearAnchors()
    row.marks:SetAnchor(LEFT, row.control, LEFT, 4, 0)
    row.marks:SetWidth(columns.marks)
    row.code:ClearAnchors()
    row.code:SetAnchor(LEFT, row.control, LEFT, CodeLeft(columns), 0)
    row.code:SetWidth(columns.code)
    row.title:ClearAnchors()
    row.title:SetAnchor(LEFT, row.code, RIGHT, 6, 0)
    row.title:SetWidth(columns.title)
    GF.PlaceRoles(row.counts, row.control, 0)
    row.cp:ClearAnchors()
    row.cp:SetAnchor(RIGHT, row.control, RIGHT, -2, 0)
end
