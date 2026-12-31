-- The window, the little badge, controller support and start-up.
local PAD = PixelAddonDoctor
local WM = WINDOW_MANAGER
local ART = "PixelAddonDoctor/art/"

local COLORS = {
    ink    = { 0.05, 0.05, 0.11 },
    edge   = { 0.49, 0.53, 0.86 },
    panel  = { 0.10, 0.11, 0.22 },
    row    = { 0.15, 0.17, 0.32 },
    pick   = { 0.25, 0.28, 0.53 },
    button = { 0.20, 0.23, 0.44 },
    text   = { 0.95, 0.94, 1.00 },
    dim    = { 0.68, 0.71, 0.88 },
    mint   = { 0.43, 1.00, 0.69 },
    red    = { 1.00, 0.40, 0.46 },
    orange = { 1.00, 0.69, 0.32 },
    yellow = { 1.00, 0.91, 0.45 },
}
local FONT_BIG    = "$(BOLD_FONT)|26|soft-shadow-thick"
local FONT_BOLD   = "$(BOLD_FONT)|20|soft-shadow-thin"
local FONT_BODY   = "$(MEDIUM_FONT)|18|soft-shadow-thin"
local FONT_SMALL  = "$(MEDIUM_FONT)|16|soft-shadow-thin"

local WIDTH, HEIGHT = 940, 700
local ROWS, ROW_H = 10, 42
local LIST_W = 440

local window, badge, sceneMouse, scenePad, fragment
local rows, buttons = {}, {}
local shown = {}          -- patients currently in the list
local offset, picked = 0, nil
local confirmOff          -- add-on waiting for the second "yes, turn off" press
local confirmDelete        -- same, for deleting
local movingBadge = false

---------------------------------------------------------------------------
-- Building blocks
---------------------------------------------------------------------------
local function Paint(control, color, alpha)
    local c = COLORS[color]
    control:SetCenterColor(c[1], c[2], c[3], alpha or 1)
end

local function Block(parent, level, color, l, t, r, b)
    local block = WM:CreateControl(nil, parent, CT_BACKDROP)
    block:SetAnchor(TOPLEFT, parent, TOPLEFT, l, t)
    block:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, -r, -b)
    block:SetEdgeTexture("", 1, 1, 1)
    block:SetEdgeColor(0, 0, 0, 0)
    block:SetDrawLayer(DL_BACKGROUND)
    block:SetDrawLevel(level)
    Paint(block, color)
    return block
end

-- A chunky box with stepped pixel corners. Returns the two fill pieces so they can be recoloured.
local function PixelBox(parent, level, edge, fill, px)
    Block(parent, level, edge, px, 0, px, 0)
    Block(parent, level, edge, 0, px, 0, px)
    local a = Block(parent, level + 1, fill, px * 2, px, px * 2, px)
    local b = Block(parent, level + 1, fill, px, px * 2, px, px * 2)
    return { a, b }
end

local function Fill(box, color)
    for _, part in ipairs(box) do Paint(part, color) end
end

local function Label(parent, font, color, lines)
    local label = WM:CreateControl(nil, parent, CT_LABEL)
    label:SetFont(font)
    label:SetDrawLayer(DL_TEXT)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    if lines then label:SetMaxLineCount(lines) end
    local c = COLORS[color]
    label:SetColor(c[1], c[2], c[3], 1)
    return label
end

local function Tint(label, color)
    local c = COLORS[color]
    label:SetColor(c[1], c[2], c[3], 1)
end

local function Picture(parent, file, w, h)
    local t = WM:CreateControl(nil, parent, CT_TEXTURE)
    t:SetTexture(ART .. file)
    t:SetDimensions(w, h)
    t:SetDrawLayer(DL_CONTROLS)
    return t
end

local function Button(parent, w, h, text, onClick)
    local b = WM:CreateControl(nil, parent, CT_CONTROL)
    b:SetDimensions(w, h)
    b:SetMouseEnabled(true)
    b.box = PixelBox(b, 6, "edge", "button", 2)
    b.label = Label(b, FONT_BODY, "text", 1)
    b.label:SetAnchor(LEFT, b, LEFT, 6, 0)
    b.label:SetAnchor(RIGHT, b, RIGHT, -6, 0)
    b.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    b.label:SetText(text)
    b:SetHandler("OnMouseEnter", function() Fill(b.box, "pick") end)
    b:SetHandler("OnMouseExit", function() Fill(b.box, "button") end)
    b:SetHandler("OnMouseUp", function(_, mouse, inside)
        if inside and mouse == MOUSE_BUTTON_INDEX_LEFT then
            PlaySound(SOUNDS.DEFAULT_CLICK)
            onClick()
        end
    end)
    return b
end

---------------------------------------------------------------------------
-- Actions shared by mouse and controller
---------------------------------------------------------------------------
local function CloseWindow()
    SCENE_MANAGER:HideCurrentScene()
end

local function Measure(kind)
    if PAD.job then PAD.Stop() return end
    if PAD.Start(kind) then
        CloseWindow()
        if kind == "lag" then
            PAD.Say("Measuring for " .. PAD.sv.scanSeconds .. " seconds. Play normally, best where it feels laggy.")
        else
            PAD.Say("Watching for a freeze (up to 5 minutes). Play normally. Your FPS may be a bit lower until I catch one.")
        end
    end
end

local function ToggleLabel()
    local info = picked and PAD.addons[picked]
    if not info or picked == PAD.name or PAD.IsMarked(picked) then return nil end
    if not info.enabled then return "Turn Back On" end
    return confirmOff == picked and "Sure? Turn Off" or "Turn Off"
end

local function TogglePicked()
    if not ToggleLabel() then return end
    if PAD.addons[picked].enabled and confirmOff ~= picked then
        confirmOff, confirmDelete = picked, nil
        PAD.Changed()
        return
    end
    confirmOff = nil
    PAD.Toggle(picked)
end

-- Only offered for add-ons the doctor found something wrong with.
local function DeleteLabel()
    local info = picked and PAD.addons[picked]
    if not info or not info.folder or picked == PAD.name then return nil end
    if PAD.IsMarked(picked) then return "Undo Delete" end
    for _, p in ipairs(shown) do
        if p.name == picked and #p.tags > 0 then
            return confirmDelete == picked and "Sure? Delete" or "Delete"
        end
    end
end

local function DeletePicked()
    if not DeleteLabel() then return end
    if not PAD.IsMarked(picked) and confirmDelete ~= picked then
        confirmDelete, confirmOff = picked, nil
        PAD.Changed()
        return
    end
    confirmDelete = nil
    PAD.ToggleDelete(picked)
end

local function ToggleShowAll()
    PAD.sv.showAll = not PAD.sv.showAll
    offset = 0
    PAD.Changed()
end

local function TogglePopup()
    PAD.sv.popup = PAD.sv.popup == "on" and "auto" or PAD.sv.popup == "auto" and "off" or "on"
    PAD.ApplyPopup()
    PAD.Changed()
end

local function ShowLabel() return PAD.sv.showAll and "Show: All" or "Show: Problems" end
local function PopupLabel() 
    return PAD.sv.popup == "off" and "Popup: Off" or PAD.sv.popup == "auto" and "Popup: Auto Clear" or "Popup: On"
end

local function HasErrors(name)
    for _, e in ipairs(PAD.sv.errors) do
        if not name or e.owner == name then return true end
    end
    return false
end

local function ClearPicked()
    if picked and HasErrors(picked) then
        PAD.Say("Cleared " .. PAD.Plural(PAD.ClearErrors(picked), "error") .. " from " .. PAD.TitleOf(picked) .. ".")
    end
end

local function ClearAll()
    PAD.Say("Cleared " .. PAD.Plural(PAD.ClearErrors(), "error") .. ".")
end

local function LagLabel() return PAD.job and "Cancel" or "Check Lag" end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function Pick(index)
    local p = shown[index]
    if not p then return end
    if picked ~= p.name then confirmOff, confirmDelete = nil, nil end
    picked = p.name
    if index <= offset then offset = index - 1 end
    if index > offset + ROWS then offset = index - ROWS end
    PAD.Changed()
end

local function Scroll(amount)
    offset = zo_clamp(offset + amount, 0, math.max(0, #shown - ROWS))
    PAD.Changed()
end

local function BuildWindow()
    window = WM:CreateTopLevelWindow("PixelAddonDoctorWindow")
    window:SetDimensions(WIDTH, HEIGHT)
    window:SetAnchor(CENTER, GuiRoot, CENTER, 0, -20)
    window:SetMouseEnabled(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:SetHidden(true)
    window:SetDrawTier(DT_HIGH)
    PixelBox(window, 0, "edge", "ink", 4)

    local icon = Picture(window, "doctor.dds", 64, 64)
    icon:SetAnchor(TOPLEFT, window, TOPLEFT, 20, 16)
    local logo = Picture(window, "title.dds", 512, 32)
    logo:SetAnchor(TOPLEFT, window, TOPLEFT, 96, 22)
    window.stats = Label(window, FONT_SMALL, "dim", 1)
    window.stats:SetAnchor(TOPLEFT, window, TOPLEFT, 96, 60)
    window.stats:SetDimensions(780, 22)

    window.close = Button(window, 34, 34, "X", CloseWindow)
    window.close:SetAnchor(TOPRIGHT, window, TOPRIGHT, -18, 18)

    -- Verdict
    local verdict = WM:CreateControl(nil, window, CT_CONTROL)
    verdict:SetAnchor(TOPLEFT, window, TOPLEFT, 20, 92)
    verdict:SetDimensions(WIDTH - 40, 76)
    PixelBox(verdict, 2, "edge", "panel", 2)
    window.verdict = Label(verdict, FONT_BIG, "mint", 1)
    window.verdict:SetAnchor(TOPLEFT, verdict, TOPLEFT, 16, 8)
    window.verdict:SetDimensions(WIDTH - 72, 34)
    window.detail = Label(verdict, FONT_BODY, "text", 1)
    window.detail:SetAnchor(TOPLEFT, verdict, TOPLEFT, 16, 44)
    window.detail:SetDimensions(WIDTH - 72, 24)

    -- List
    local list = WM:CreateControl(nil, window, CT_CONTROL)
    list:SetAnchor(TOPLEFT, window, TOPLEFT, 20, 178)
    list:SetDimensions(LIST_W, ROWS * ROW_H)
    list:SetMouseEnabled(true)
    list:SetHandler("OnMouseWheel", function(_, delta) Scroll(-delta * 3) end)
    for i = 1, ROWS do
        local row = WM:CreateControl(nil, list, CT_CONTROL)
        row:SetDimensions(LIST_W, ROW_H - 4)
        row:SetAnchor(TOPLEFT, list, TOPLEFT, 0, (i - 1) * ROW_H)
        row:SetMouseEnabled(true)
        row.box = PixelBox(row, 4, "row", "row", 2)
        row.pip = Block(row, 7, "mint", 8, 9, LIST_W - 14, 9)
        row.name = Label(row, FONT_BOLD, "text", 1)
        row.name:SetAnchor(LEFT, row, LEFT, 24, 0)
        row.name:SetDimensions(250, 26)
        row.tag = Label(row, FONT_SMALL, "dim", 1)
        row.tag:SetAnchor(RIGHT, row, RIGHT, -12, 0)
        row.tag:SetDimensions(146, 22)
        row.tag:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        row:SetHandler("OnMouseUp", function(_, mouse, inside)
            if inside and mouse == MOUSE_BUTTON_INDEX_LEFT then
                PlaySound(SOUNDS.DEFAULT_CLICK)
                Pick(offset + i)
            end
        end)
        row:SetHandler("OnMouseWheel", function(_, delta) Scroll(-delta * 3) end)
        rows[i] = row
    end
    window.more = Label(window, FONT_SMALL, "dim", 1)
    window.more:SetAnchor(TOPLEFT, window, TOPLEFT, 24, 178 + ROWS * ROW_H)
    window.more:SetDimensions(LIST_W, 20)

    -- Details
    local info = WM:CreateControl(nil, window, CT_CONTROL)
    info:SetAnchor(TOPLEFT, window, TOPLEFT, 20 + LIST_W + 14, 178)
    info:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, -20, -84)
    PixelBox(info, 2, "edge", "panel", 2)
    window.info = info
    local w = WIDTH - 40 - LIST_W - 14 - 32
    info.title = Label(info, FONT_BOLD, "text", 1)
    info.title:SetAnchor(TOPLEFT, info, TOPLEFT, 16, 10)
    info.title:SetDimensions(w, 26)
    info.by = Label(info, FONT_SMALL, "dim", 1)
    info.by:SetAnchor(TOPLEFT, info, TOPLEFT, 16, 36)
    info.by:SetDimensions(w, 20)
    info.toggle = Button(info, 134, 32, "Turn Off", TogglePicked)
    info.toggle:SetAnchor(TOPLEFT, info, TOPLEFT, 12, 62)
    info.delete = Button(info, 134, 32, "Delete", DeletePicked)
    info.delete:SetAnchor(TOPLEFT, info, TOPLEFT, 154, 62)
    info.clear = Button(info, 134, 32, "Clear Errors", ClearPicked)
    info.clear:SetAnchor(TOPLEFT, info, TOPLEFT, 296, 62)
    info.notes = Label(info, FONT_SMALL, "text", 7)
    info.notes:SetAnchor(TOPLEFT, info, TOPLEFT, 16, 102)
    info.notes:SetDimensions(w, 138)
    info.fix = Label(info, FONT_SMALL, "mint", 4)
    info.fix:SetAnchor(TOPLEFT, info, TOPLEFT, 16, 242)
    info.fix:SetDimensions(w, 76)

    local raw = WM:CreateControl(nil, info, CT_CONTROL)
    raw:SetAnchor(TOPLEFT, info, TOPLEFT, 12, 318)
    raw:SetAnchor(BOTTOMRIGHT, info, BOTTOMRIGHT, -12, -10)
    PixelBox(raw, 4, "row", "ink", 2)
    info.rawBox = raw
    -- A read-only text box, so the error can be selected and copied with Ctrl+C on PC.
    local edit = WM:CreateControl("PixelAddonDoctorErrorText", raw, CT_EDITBOX)
    edit:SetAnchor(TOPLEFT, raw, TOPLEFT, 8, 6)
    edit:SetAnchor(BOTTOMRIGHT, raw, BOTTOMRIGHT, -8, -6)
    edit:SetFont("$(MEDIUM_FONT)|14")
    edit:SetMultiLine(true)
    edit:SetMaxInputChars(3000)
    edit:SetEditEnabled(false)
    edit:SetCopyEnabled(true)
    edit:SetMouseEnabled(true)
    edit:SetDrawLayer(DL_TEXT)
    edit:SetColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3], 1)
    edit:SetHandler("OnMouseWheel", function(_, delta)
        edit:SetTopLineIndex(math.max(1, edit:GetTopLineIndex() - delta * 2))
    end)
    info.raw = edit

    -- Bottom buttons
    local defs = {
        { "lag", 124, "Check Lag", function() Measure("lag") end },
        { "freeze", 144, "Catch a Freeze", function() Measure("freeze") end },
        { "show", 146, "", ToggleShowAll },
        { "popup", 166, "", TogglePopup },
        { "clear", 154, "Clear All Errors", ClearAll },
        { "reload", 126, "Reload UI", function() ReloadUI() end },
    }
    local x = 20
    for _, d in ipairs(defs) do
        local b = Button(window, d[2], 38, d[3], d[4])
        b:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, x, -22)
        x = x + d[2] + 8
        buttons[d[1]] = b
    end
end

local function RefreshWindow()
    if not window or window:IsHidden() then return end
    local all = PAD.patients
    local title, detail, color = PAD.Verdict(all)
    local progress = PAD.Progress()
    if progress then title, detail, color = progress, "Close this window and keep playing.", "yellow" end
    window.verdict:SetText(title)
    Tint(window.verdict, color)
    window.detail:SetText(detail or "")

    local errors = 0
    for _, e in ipairs(PAD.sv.errors) do
        if e.session == PAD.sv.session then errors = errors + e.count end
    end
    local stats = string.format("%d FPS     %s     %s", GetFramerate(),
        PAD.Plural(errors, "error"), PAD.Plural(PAD.freezes, "freeze"))
    if GetTotalUserAddOnMemoryPoolUsageMB then
        local used = GetTotalUserAddOnMemoryPoolUsageMB()
        if used and used > 0 then stats = stats .. string.format("     Add-on memory %d MB", used) end
    end
    window.stats:SetText(stats)

    shown = {}
    for _, p in ipairs(all) do
        if PAD.sv.showAll or #p.tags > 0 or p.oldErrors or p.pending then shown[#shown + 1] = p end
    end
    offset = zo_clamp(offset, 0, math.max(0, #shown - ROWS))
    local current
    for _, p in ipairs(shown) do if p.name == picked then current = p end end
    if not current then
        current = shown[1]
        picked = current and current.name
    end

    for i, row in ipairs(rows) do
        local p = shown[offset + i]
        row:SetHidden(p == nil)
        if p then
            local tag = p.tags[1]
            row.name:SetText(p.title)
            Paint(row.pip, tag and tag.color or "mint")
            Fill(row.box, p == current and "pick" or "row")
            if p.pending then
                row.tag:SetText(p.pending)
                Tint(row.tag, p.marked and "red" or "yellow")
            elseif tag then
                row.tag:SetText(tag.text .. (#p.tags > 1 and "  +" .. (#p.tags - 1) or ""))
                Tint(row.tag, tag.color)
            else
                row.tag:SetText(p.oldErrors and "earlier errors" or p.cost and p.cost.avg >= 0.01
                    and string.format("%.2f ms", p.cost.avg) or "OK")
                Tint(row.tag, "dim")
            end
        end
    end
    if #shown == 0 then
        window.more:SetText("No problem add-ons. Press Show to list them all.")
    elseif #shown > ROWS then
        window.more:SetText(string.format("%d to %d of %d", offset + 1, math.min(#shown, offset + ROWS), #shown))
    else
        window.more:SetText("")
    end

    local info = window.info
    info:SetHidden(current == nil)
    if current then
        local a = current.info
        info.title:SetText(current.title)
        info.by:SetText(a and (a.author ~= "" and "by " .. a.author or a.name) .. (a.isLibrary and "  (library)" or "") or "")
        info.notes:SetText("- " .. table.concat(current.notes, "\n- "))
        local fix = ""
        if confirmOff == current.name then
            local needed = PAD.NeededBy(current.name)
            fix = #needed > 0 and "Careful, these need it and will stop too: " .. table.concat(needed, ", ")
                or "Press again to turn it off. You can turn it back on here."
        elseif confirmDelete == current.name then
            local needed = PAD.NeededBy(current.name)
            fix = #needed > 0 and "Careful, these need it and will stop too: " .. table.concat(needed, ", ")
                or "Press again to switch it off and mark it for deletion. You can undo this."
        elseif current.marked then
            fix = IsConsoleUI() and "Switched off. To remove it, uninstall it from the game's own Add-Ons menu."
                or "Switched off. To remove its files: close ESO, then run Delete Marked Addons.bat."
        elseif PAD.needsReload and current.pending then
            fix = "Press Reload UI to finish."
        elseif #current.fixes > 0 then
            fix = "Try this: " .. current.fixes[1]
        end
        info.fix:SetText(fix)
        Tint(info.fix, (confirmOff == current.name or confirmDelete == current.name or current.marked) and "yellow" or "mint")
        local e = current.errorList[1]
        info.rawBox:SetHidden(e == nil)
        -- Only touch the box when the error changes, so selecting text to copy is not interrupted.
        if info.rawEntry ~= e then
            info.rawEntry = e
            info.raw:SetText(e and string.format("%s\n%s", e.time or "", e.text) or "")
            info.raw:SetCursorPosition(0)
        end
        info.clear:SetHidden(e == nil or IsInGamepadPreferredMode())
        local label = ToggleLabel()
        info.toggle:SetHidden(label == nil or IsInGamepadPreferredMode())
        if label then info.toggle.label:SetText(label) end
        local delete = DeleteLabel()
        info.delete:SetHidden(delete == nil or IsInGamepadPreferredMode())
        if delete then info.delete.label:SetText(delete) end
    end

    -- With a controller the same actions are in the button strip at the bottom of the screen.
    local pad = IsInGamepadPreferredMode()
    for _, b in pairs(buttons) do b:SetHidden(pad) end
    window.close:SetHidden(pad)
    buttons.lag.label:SetText(LagLabel())
    buttons.show.label:SetText(ShowLabel())
    buttons.popup.label:SetText(PopupLabel())
end

---------------------------------------------------------------------------
-- Badge
---------------------------------------------------------------------------
local function PlaceBadge()
    badge:ClearAnchors()
    badge:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, PAD.sv.badge.x, PAD.sv.badge.y)
end

local function BuildBadge()
    badge = WM:CreateTopLevelWindow("PixelAddonDoctorBadge")
    badge:SetDimensions(270, 40)
    badge:SetMouseEnabled(true)
    badge:SetMovable(true)
    badge:SetClampedToScreen(true)
    badge:SetDrawTier(DT_HIGH)
    badge:SetHidden(true)
    PixelBox(badge, 0, "edge", "ink", 2)
    local icon = Picture(badge, "doctor.dds", 32, 32)
    icon:SetAnchor(LEFT, badge, LEFT, 6, 0)
    badge.label = Label(badge, FONT_SMALL, "text", 1)
    badge.label:SetAnchor(LEFT, badge, LEFT, 44, 0)
    badge.label:SetDimensions(216, 22)
    PlaceBadge()
    badge:SetHandler("OnMoveStop", function()
        PAD.sv.badge.x, PAD.sv.badge.y = math.floor(badge:GetLeft()), math.floor(badge:GetTop())
        badge.moved = true
    end)
    badge:SetHandler("OnMouseUp", function(_, mouse, inside)
        if inside and mouse == MOUSE_BUTTON_INDEX_LEFT and not badge.moved then PAD.Open() end
        badge.moved = false
    end)
end

local function BadgeText()
    if movingBadge then return "Move me with the left stick", "yellow" end
    local progress = PAD.Progress()
    if progress then return progress, "yellow" end
    local top = PAD.patients and PAD.patients[1]
    if top and top.score >= 20 and top.tags[1] then
        return top.title .. ": " .. top.tags[1].text, top.tags[1].color
    end
end

-- The badge shows during normal play only, and only when there is something to say.
local function RefreshBadge()
    if not badge then return end
    local text, color = BadgeText()
    local playing = HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()
    local visible = text ~= nil and (movingBadge or (playing and (PAD.sv.showBadge or PAD.job ~= nil)))
    badge:SetHidden(not visible)
    if visible and (badge.text ~= text or badge.color ~= color) then
        badge.text, badge.color = text, color
        badge.label:SetText(text)
        Tint(badge.label, color)
    end
end

---------------------------------------------------------------------------
-- Controller
---------------------------------------------------------------------------
local keybinds
local mover

local PadInput = {}
function PadInput:UpdateDirectionalInput()
    if movingBadge then
        local x, y = DIRECTIONAL_INPUT:GetXY(ZO_DI_LEFT_STICK, ZO_DI_DPAD)
        if x ~= 0 or y ~= 0 then
            local speed = 0.6 * GetFrameDeltaMilliseconds()
            local spot = PAD.sv.badge
            spot.x = zo_clamp(spot.x + x * speed, 0, GuiRoot:GetWidth() - badge:GetWidth())
            spot.y = zo_clamp(spot.y - y * speed, 0, GuiRoot:GetHeight() - badge:GetHeight())
            PlaceBadge()
        end
        return
    end
    local move = mover:CheckMovement()
    if move == MOVEMENT_CONTROLLER_NO_CHANGE then return end
    local index = 1
    for i, p in ipairs(shown) do if p.name == picked then index = i end end
    Pick(zo_clamp(index + (move == MOVEMENT_CONTROLLER_MOVE_NEXT and 1 or -1), 1, math.max(1, #shown)))
end

local function SetMoving(on)
    movingBadge = on
    window:SetAlpha(on and 0.25 or 1)
    PAD.Changed()
end

local function BuildKeybinds()
    local function idle() return not movingBadge end
    keybinds = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        { keybind = "UI_SHORTCUT_PRIMARY", name = function() return movingBadge and "Done" or LagLabel() end,
            callback = function() if movingBadge then SetMoving(false) else Measure("lag") end end },
        { keybind = "UI_SHORTCUT_SECONDARY", name = "Catch a Freeze", visible = idle,
            callback = function() Measure("freeze") end },
        { keybind = "UI_SHORTCUT_TERTIARY", name = function() return ToggleLabel() or "Turn Off" end,
            visible = function() return idle() and ToggleLabel() ~= nil end, callback = TogglePicked },
        { keybind = "UI_SHORTCUT_QUATERNARY", name = function() return DeleteLabel() or "Delete" end,
            visible = function() return idle() and DeleteLabel() ~= nil end, callback = DeletePicked },
        { keybind = "UI_SHORTCUT_LEFT_SHOULDER", name = ShowLabel, visible = idle, callback = ToggleShowAll },
        { keybind = "UI_SHORTCUT_RIGHT_SHOULDER", name = PopupLabel, visible = idle, callback = TogglePopup },
        { keybind = "UI_SHORTCUT_LEFT_TRIGGER", name = "Clear These Errors", callback = ClearPicked,
            visible = function() return idle() and picked ~= nil and HasErrors(picked) end },
        { keybind = "UI_SHORTCUT_RIGHT_TRIGGER", name = "Clear All Errors", callback = ClearAll,
            visible = function() return idle() and HasErrors() end },
        { keybind = "UI_SHORTCUT_LEFT_STICK", name = "Move Badge", visible = idle,
            callback = function() SetMoving(true) end },
        { keybind = "UI_SHORTCUT_RIGHT_STICK", name = "Reload UI", visible = idle, callback = function() ReloadUI() end },
        { keybind = "UI_SHORTCUT_NEGATIVE", name = "Back",
            callback = function() if movingBadge then SetMoving(false) else CloseWindow() end end },
    }
end

---------------------------------------------------------------------------
-- Scenes
---------------------------------------------------------------------------
local function BuildScenes()
    fragment = ZO_SimpleSceneFragment:New(window)
    sceneMouse = ZO_Scene:New("pixelAddonDoctor", SCENE_MANAGER)
    sceneMouse:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    sceneMouse:AddFragment(fragment)
    scenePad = ZO_Scene:New("pixelAddonDoctorGamepad", SCENE_MANAGER)
    scenePad:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    scenePad:AddFragment(fragment)

    fragment:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_FRAGMENT_SHOWING then PAD.Changed() end
    end)
    mover = ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_VERTICAL)
    BuildKeybinds()
    scenePad:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_SHOWN then
            KEYBIND_STRIP:RemoveDefaultExit()
            KEYBIND_STRIP:AddKeybindButtonGroup(keybinds)
            DIRECTIONAL_INPUT:Activate(PadInput, window)
        elseif state == SCENE_HIDING then
            if movingBadge then SetMoving(false) end
            DIRECTIONAL_INPUT:Deactivate(PadInput)
            KEYBIND_STRIP:RemoveKeybindButtonGroup(keybinds)
            KEYBIND_STRIP:RestoreDefaultExit()
        end
    end)
end

function PAD.Open()
    if sceneMouse:IsShowing() or scenePad:IsShowing() then
        CloseWindow()
        return
    end
    PAD.ReadAddons()
    confirmOff, confirmDelete = nil, nil
    picked = nil
    offset = 0
    SCENE_MANAGER:Show(IsInGamepadPreferredMode() and "pixelAddonDoctorGamepad" or "pixelAddonDoctor")
end

-- Many things can change at once, so redraw at most once per 100 ms.
local waiting = false
function PAD.Changed()
    if waiting or not window then return end
    waiting = true
    zo_callLater(function()
        waiting = false
        PAD.Diagnose()
        RefreshWindow()
        RefreshBadge()
        if scenePad:IsShowing() then KEYBIND_STRIP:UpdateKeybindButtonGroup(keybinds) end
    end, 100)
end

---------------------------------------------------------------------------
-- Commands and start-up
---------------------------------------------------------------------------
local function Command(text)
    local word, number = (text or ""):lower():match("^%s*(%a*)%s*(%d*)")
    if word == "lag" then
        local seconds = tonumber(number)
        if seconds then PAD.sv.scanSeconds = zo_clamp(seconds, 5, 60) end
        if PAD.Start("lag") then PAD.Say("Measuring for " .. PAD.sv.scanSeconds .. " seconds. Play normally.") end
    elseif word == "freeze" then
        if PAD.Start("freeze") then PAD.Say("Watching for a freeze (up to 5 minutes). Play normally.") end
    elseif word == "stop" then
        PAD.Stop()
    elseif word == "clear" then
        ClearAll()
    elseif word == "badge" then
        PAD.sv.showBadge = not PAD.sv.showBadge
        PAD.Changed()
        PAD.Say("Badge " .. (PAD.sv.showBadge and "on." or "off."))
    elseif word == "" then
        PAD.Open()
    else
        PAD.Say("/doctor opens the window. Also: /doctor lag 30, /doctor freeze, /doctor stop, /doctor clear, /doctor badge")
    end
end

local function OnLoaded(_, name)
    if name ~= PAD.name then return end
    EVENT_MANAGER:UnregisterForEvent(PAD.name, EVENT_ADD_ON_LOADED)
    PAD.sv = ZO_SavedVars:NewAccountWide("PixelAddonDoctorSV", 1, nil, PAD.defaults)
    PAD.sv.session = PAD.sv.session + 1
    -- Forget errors older than three reloads.
    local keep = {}
    for _, e in ipairs(PAD.sv.errors) do
        if e.session >= PAD.sv.session - 3 then keep[#keep + 1] = e end
    end
    PAD.sv.errors = keep

    PAD.ReadAddons()
    PAD.LoadDeleteList()
    PAD.FlushQueuedErrors()
    PAD.ApplyPopup()
    BuildWindow()
    BuildBadge()
    BuildScenes()
    PAD.StartWatching()
    SLASH_COMMANDS["/doctor"] = Command
    SLASH_COMMANDS["/addondoctor"] = Command
    EVENT_MANAGER:RegisterForUpdate(PAD.name .. "Badge", 1000, RefreshBadge)
    EVENT_MANAGER:RegisterForEvent(PAD.name, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(PAD.name, EVENT_PLAYER_ACTIVATED)
        PAD.SnapshotLoad()
        PAD.Changed()
    end)
end
EVENT_MANAGER:RegisterForEvent(PAD.name, EVENT_ADD_ON_LOADED, OnLoaded)
