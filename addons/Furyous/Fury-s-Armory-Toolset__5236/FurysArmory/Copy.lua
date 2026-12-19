-- Fury's Armory Toolset: the armory backup in a window you can copy from (Ctrl+A, Ctrl+C).
--   The copied text has one line per detail and TABS between its columns (build, part, value),
--   so it pastes straight into a spreadsheet. Typing in the box changes nothing saved.
local A = FurysArmory
local built
local win, edit, rawText
local shownBackup, page = nil, 0   -- page 0 = all builds, then one build per page

local function Clean(text) return zo_strformat("<<1>>", text or "") end

-- One build as lines of "Part:<tab>Value". The tab makes it paste into two spreadsheet columns;
-- the colon is the separator you see on screen, where the box draws a tab as nothing
-- (2026.12.14.08: "BuildPartValue" ran together in the window).
function A.BackupTable(backup, only)
    local rows = {}
    local function Add(part, value) rows[#rows + 1] = part .. ":\t" .. value end
    local attrNames = { "Health", "Magicka", "Stamina" }
    local b = backup.builds[only or 1]
    if not b then return "" end
    Add("Build", zo_strformat("<<1>>. <<2>>", b.index, b.name ~= "" and b.name or "(no name)"))
    Add("Curse", A.CurseName(b.curse))
    Add("Mundus", #b.mundus > 0 and table.concat(b.mundus, " + ") or "none")
    for i, n in ipairs(attrNames) do Add(n, tostring(b.attr[i] or 0)) end
    Add("Skill points", tostring(b.skillPoints or 0))
    for _, d in ipairs(b.cpPoints) do Add(d.name .. " points", tostring(d.points)) end
    for _, cat in ipairs(A.BARS) do
        for i, e in ipairs(b.bars[cat] or {}) do Add(A.BAR_NAMES[cat] .. " " .. i, e.n) end
    end
    for i, e in ipairs(b.cp) do Add("Champion bar " .. i, e.n) end
    local outfit = b.outfit and Clean(GetOutfitName(GAMEPLAY_ACTOR_CATEGORY_PLAYER, b.outfit)) or ""
    Add("Outfit", outfit ~= "" and outfit or "none")
    for _, g in ipairs(b.gear) do Add(Clean(GetString("SI_EQUIPSLOT", g.e)), g.n) end
    return table.concat(rows, "\n")
end

local function Build()
    if built then return end
    built = true
    local T = A.Theme
    win = FurysArmoryCopy
    T.Window(win)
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
    local select = T.Button("FurysArmoryCopySelect", win, "Select all", function()
        edit:TakeFocus()
        edit:SelectAll()
    end, "Selects all the text. Then press Ctrl+C to copy it.", "main")
    select:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)
    local close = T.Button("FurysArmoryCopyDone", win, "Close", function() A.HideCopy() end, "Closes this window.")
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
    local right = Arrow("FurysArmoryCopyNext", "right", 1, "Next page: all builds first, then one build at a time.")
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
    local left = Arrow("FurysArmoryCopyPrev", "left", -1, "Page before this one.")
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
        A.Msg("No armory backup yet. Press Back up armory first.")
        return
    end
    Build()
    local title = which == "first" and "Armory backup (first copy)" or "Armory backup (latest)"
    A.Theme.SetTitle(win, title, A.version)
    win:GetNamedChild("Hint"):SetText(zo_strformat("Saved <<1>> on <<2>>. The first page holds all builds; the arrows at the bottom show one build at a time. Press Select all, then Ctrl+C. Each line is part and value with a tab between them, so it pastes into two spreadsheet columns.",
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
        FurysArmoryCopyPage:SetText(zo_strformat("All <<1>> builds", count))
    else
        rawText = A.BackupTable(shownBackup, page)
        -- the build's name is the first line of the text; the label only counts
        FurysArmoryCopyPage:SetText(zo_strformat("Build <<1>> of <<2>>", page, count))
    end
    edit:SetText(rawText)
    edit:SetCursorPosition(0)
end

-- Any text in the copy window, one page, no arrows (2026.12.15.04: Bases).
function A.ShowCopyText(title, hint, text)
    Build()
    A.Theme.SetTitle(win, title, A.version)
    win:GetNamedChild("Hint"):SetText(hint or "")
    shownBackup = nil
    ShowPager(false)
    rawText = text or ""
    edit:SetText(rawText)
    edit:SetCursorPosition(0)
    win:SetHidden(false)
end
