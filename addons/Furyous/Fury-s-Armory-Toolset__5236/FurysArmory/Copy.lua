-- Fury's Armory Toolset: the armory backup in a window you can copy from (Ctrl+A, Ctrl+C).
--   The copied text has one line per detail and TABS between its columns (build, part, value),
--   so it pastes straight into a spreadsheet. Typing in the box changes nothing saved.
local A = FurysArmory
local built
local win, edit, rawText
-- 2026.12.21.17 (Albert: "The dots are still there in a copy/paste"): a list with tabs shows
-- " · " between its columns (the box draws a tab as nothing), and the text with only the tabs
-- sits in a second, unseen box. Select all selects that one for Ctrl+C. (Same as Guild Toolset.)
local copyBox, copyText
local SEP_SHOWN = " · "
local shownBackup, page = nil, 0   -- page 0 = all builds, then one build per page
-- 2026.12.21.04 (Albert: "missing gear list button doesn't do anything when clicked"): opened from
-- the load checklist, this window sits above it (the checklist sits above every Fury window)
local above = false
local function Raise(self)
    if not above then return end
    self:SetDrawTier(DT_HIGH)
    self:SetDrawLevel(130)
end

local function Clean(text) return zo_strformat("<<1>>", text or "") end

-- One build as lines of "Part:<tab>Value". The tab makes it paste into two spreadsheet columns;
-- the colon is the separator you see on screen, where the box draws a tab as nothing
-- (2026.12.14.08: "BuildPartValue" ran together in the window).
function A.BackupTable(backup, only)
    local rows = {}
    local function Add(part, value) rows[#rows + 1] = part .. ":\t" .. value end
    local attrNames = { GetString("SI_ATTRIBUTES", ATTRIBUTE_HEALTH), GetString("SI_ATTRIBUTES", ATTRIBUTE_MAGICKA), GetString("SI_ATTRIBUTES", ATTRIBUTE_STAMINA) }
    local b = backup.builds[only or 1]
    if not b then return "" end
    Add(GetString(SI_FURYSARMORY_BUILD), zo_strformat("<<1>>. <<2>>", b.index, b.name ~= "" and b.name or GetString(SI_FURYSARMORY_NO_NAME)))
    Add(GetString(SI_GAMEPAD_ARMORY_CURSE_HEADER), A.CurseName(b.curse))
    Add(GetString(SI_STATS_MUNDUS_TITLE), #b.mundus > 0 and table.concat(b.mundus, " + ") or GetString(SI_FURYSARMORY_NONE))
    for i, n in ipairs(attrNames) do Add(n, tostring(b.attr[i] or 0)) end
    Add(GetString(SI_LIBFURY_W_SKILL_POINTS), tostring(b.skillPoints or 0))
    for _, d in ipairs(b.cpPoints) do Add(zo_strformat(GetString(SI_FURYSARMORY_POINTS_3), tostring(d.name)), tostring(d.points)) end
    for _, cat in ipairs(A.BARS) do
        for i, e in ipairs(b.bars[cat] or {}) do Add(A.BAR_NAMES[cat] .. " " .. i, e.n) end
    end
    for i, e in ipairs(b.cp) do Add(zo_strformat(GetString(SI_FURYSARMORY_CHAMPION_BAR_5), tostring(i)), e.n) end
    local outfit = b.outfit and Clean(GetOutfitName(GAMEPLAY_ACTOR_CATEGORY_PLAYER, b.outfit)) or ""
    Add(GetString(SI_OUTFIT_SELECTOR_TITLE), outfit ~= "" and outfit or GetString(SI_FURYSARMORY_NONE_OUTFIT))
    for _, g in ipairs(b.gear) do Add(Clean(GetString("SI_EQUIPSLOT", g.e)), g.n) end
    return table.concat(rows, "\n")
end

local function Build()
    if built then return end
    built = true
    local T = A.Theme
    win = FurysArmoryCopy
    T.Window(win)
    -- after the window's own "bring to front" handlers, so these win
    win:SetHandler("OnEffectivelyShown", Raise, "FurysArmoryAbove")
    win:SetHandler("OnMouseDown", Raise, "FurysArmoryAbove")
    T.CloseTip(win:GetNamedChild("Close"))
    local box = win:GetNamedChild("Box")
    edit = box:GetNamedChild("Edit")
    T.SkinEdit(box, edit, T.VIOLET)
    edit:ClearAnchors()
    edit:SetAnchor(TOPLEFT, box, TOPLEFT, 8, 6)
    edit:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, -8, -6)
    edit:SetFont(T.FONT_SMALL)
    -- 2026.12.14.06: the box held only about 3,000 characters (the copy stopped in build 2)
    edit:SetMaxInputChars(60000)
    -- 2026.12.14.05: no "read only" handler any more. It put the text back on every change, but the
    -- box never reads back exactly what was put in, so it called itself until the game stopped it
    -- (C stack overflow on Ctrl+A). Typing in the box changes nothing saved; Show it again to reset.
    copyBox = WINDOW_MANAGER:CreateControl("FurysArmoryCopyTabs", win, CT_EDITBOX)
    copyBox:SetFont(T.FONT_SMALL)
    copyBox:SetDimensions(1, 1)
    copyBox:SetAlpha(0)
    copyBox:SetAnchor(TOPLEFT, win, TOPLEFT, 0, 0)
    copyBox:SetMultiLine(true)
    copyBox:SetNewLineEnabled(true)
    copyBox:SetMaxInputChars(60000)
    copyBox:SetHandler("OnFocusGained", function() edit:SetColor(T.VIOLET:UnpackRGBA()) end)
    copyBox:SetHandler("OnFocusLost", function() edit:SetColor(T.TEXT:UnpackRGBA()) end)
    copyBox:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    local select = T.Button("FurysArmoryCopySelect", win, GetString(SI_LIBFURY_W_SELECT_ALL), function()
        if copyText then
            copyBox:SetText(copyText)
            copyBox:TakeFocus()
            copyBox:SelectAll()
            return
        end
        edit:TakeFocus()
        edit:SelectAll()
    end, GetString(SI_LIBFURY_W_SELECTS_ALL_THE_TEXT_THEN_PRESS), "main")
    select:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)
    local close = T.Button("FurysArmoryCopyDone", win, GetString(SI_FURYSARMORY_CLOSE), function() A.HideCopy() end, GetString(SI_FURYSARMORY_CLOSES_THIS_WINDOW))
    close:SetAnchor(LEFT, select, RIGHT, 8, 0)
    edit:SetHandler("OnEscape", function() A.HideCopy() end)
    -- one build per page, with left and right arrows (2026.12.14.07, Albert)
    local function Arrow(name, side, step, tip)
        local b = WINDOW_MANAGER:CreateControl(name, win, CT_BUTTON)
        b:SetDimensions(40, 40)
        b:SetNormalTexture("EsoUI/Art/Buttons/large_" .. side .. "Arrow_up.dds")
        b:SetPressedTexture("EsoUI/Art/Buttons/large_" .. side .. "Arrow_down.dds")
        b:SetMouseOverTexture("EsoUI/Art/Buttons/large_" .. side .. "Arrow_over.dds")
        b:SetHandler("OnClicked", function() A.CopyPage(step) end)
        T.Tip(b, tip)
        return b
    end
    local right = Arrow("FurysArmoryCopyNext", "right", 1, GetString(SI_FURYSARMORY_NEXT_PAGE_ALL_BUILDS_FIRST_THEN))
    right:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -10)
    local label = WINDOW_MANAGER:CreateControl("FurysArmoryCopyPage", win, CT_LABEL)
    label:SetFont(T.FONT_BODY)
    label:SetColor(T.TEXT:UnpackRGBA())
    -- fixed width, centered, cut with "..." if ever too long, so it never runs over a button
    label:SetDimensions(140, 30)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetAnchor(RIGHT, right, LEFT, -4, 0)
    local left = Arrow("FurysArmoryCopyPrev", "left", -1, GetString(SI_FURYSARMORY_PAGE_BEFORE_THIS_ONE))
    left:SetAnchor(RIGHT, label, LEFT, -8, 0)
    T.SkinAll(win)
end

-- the arrows and page label: only for the armory backup
local function ShowPager(show)
    for _, c in ipairs({ FurysArmoryCopyNext, FurysArmoryCopyPrev, FurysArmoryCopyPage }) do c:SetHidden(not show) end
end

function A.HideCopy()
    if win then win:SetHidden(true) end
end

-- which: "latest" (default) or "first"
function A.ShowCopy(which)
    local c = A.Char()
    local backup = which ~= "first" and c.backup or c.firstBackup   -- one copy so far = it is both
    if not backup then
        A.Msg(GetString(SI_FURYSARMORY_NO_ARMORY_BACKUP_YET_PRESS_BACK))
        return
    end
    Build()
    above = false
    local title = which == "first" and (GetString(SI_FURYSARMORY_ARMORY_BACKUP_FIRST_COPY)) or GetString(SI_FURYSARMORY_ARMORY_BACKUP_LATEST)
    A.Theme.SetTitle(win, title, A.version)
    win:GetNamedChild("Hint"):SetText(zo_strformat(GetString(SI_FURYSARMORY_SAVED_ON_THE_FIRST_PAGE_HOLDS),
        A.Theme.DateTime(backup.at), backup.who or ""))
    shownBackup, page = backup, 0
    ShowPager(true)
    A.CopyPage(0)
    win:SetHidden(false)
end

-- Page 0 shows all builds (one after the other, a blank line between them); pages 1 to n one
-- build each. The arrows go round: All builds, build 1, ... build n, All builds again.
function A.CopyPage(step)
    if not shownBackup then return end
    local count = #shownBackup.builds
    if count == 0 then edit:SetText("") return end
    page = (page + step) % (count + 1)
    if page == 0 then
        local parts = {}
        for n = 1, count do parts[n] = A.BackupTable(shownBackup, n) end
        rawText = table.concat(parts, "\n\n")
        FurysArmoryCopyPage:SetText(zo_strformat(GetString(SI_FURYSARMORY_ALL_BUILDS), count))
    else
        rawText = A.BackupTable(shownBackup, page)
        -- the build's name is the first line of the text; the label only counts
        FurysArmoryCopyPage:SetText(zo_strformat(GetString(SI_FURYSARMORY_BUILD_OF), page, count))
    end
    copyText = nil
    edit:SetText(rawText)
    edit:SetCursorPosition(0)
end

-- Any text in the copy window, one page, no arrows (2026.12.15.04: Bases).
-- onTop: above the load checklist (opened from it)
function A.ShowCopyText(title, hint, text, onTop)
    Build()
    above = onTop == true
    A.Theme.SetTitle(win, title, A.version)
    win:GetNamedChild("Hint"):SetText(hint or "")
    shownBackup = nil
    ShowPager(false)
    rawText = text or ""
    copyText = nil
    if rawText:find("\t", 1, true) then
        copyText = rawText
        rawText = rawText:gsub("\t", SEP_SHOWN)
    end
    if copyBox then copyBox:LoseFocus() end
    edit:SetText(rawText)
    edit:SetCursorPosition(0)
    win:SetHidden(false)
    -- already open: still to the front (and above the checklist when asked)
    if above then Raise(win) elseif A.Theme.OnTop then A.Theme.OnTop(win) end
end
