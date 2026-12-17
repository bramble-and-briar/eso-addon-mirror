-- Houser's Ephemera: the page editor (/ephemera write).
-- Pick a paper number, type a title and text, step through the looks with the arrows,
-- Preview it in the book reader, Save it, and Mark the book you're aiming at in the housing editor.
local HE = HousersEphemera
local E = {}
HE.Editor = E

local W, ROW = 560, 32
local win, controls = nil, {}

local function say(msg) d("|c9fd6ff[Ephemera]|r " .. msg) end
local function copy(t) local c = {} for k, v in pairs(t) do c[k] = v end return c end

local function label(parent, text, x, y, w, font, align)
    local l = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    l:SetFont(font or "ZoFontGame")
    l:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    if w then l:SetWidth(w) end
    if align then l:SetHorizontalAlignment(align) end
    l:SetText(text or "")
    return l
end

local bcount = 0
local function button(parent, text, w, x, y, fn)
    bcount = bcount + 1
    local b = WINDOW_MANAGER:CreateControlFromVirtual("HousersEphemeraEdBtn" .. bcount, parent, "ZO_DefaultButton")
    b:SetDimensions(w, 28)
    b:ClearAnchors()
    b:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    b:SetText(text)
    b:SetHandler("OnClicked", fn)
    return b
end

-- the small < > X controls are our own clickable labels, not the game's ZO_DefaultButton: the game's button
-- template has a minimum width, so a 36-wide one really came out much wider and the buttons overlapped
-- (Dec 6 2026: the Ink back arrow and the Overlay X stopped responding). These are exactly the size we ask for.
local arrows = 0
-- 1.2.3: the clickable part is now a plain control the full size of the box, with the < > X drawn by a label inside
-- it. A label only picked up the mouse over its own little glyph, so you had to hit the character itself
-- (user, Dec 12: "I have to click somewhere to the right").
local function arrow(parent, text, w, x, y, fn)
    arrows = arrows + 1
    local a = WINDOW_MANAGER:CreateControl("HousersEphemeraEdArrow" .. arrows, parent, CT_CONTROL)
    a:SetDimensions(w, 30)
    a:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y - 1)
    a:SetMouseEnabled(true)
    a:SetDrawLevel(10)
    local l = WINDOW_MANAGER:CreateControl("HousersEphemeraEdArrow" .. arrows .. "Text", a, CT_LABEL)
    l:SetFont("ZoFontWinH3")
    l:SetAnchorFill(a)
    l:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetText(text)
    l:SetColor(0.85, 0.75, 0.50, 1)
    l:SetMouseEnabled(false)
    l:SetDrawLevel(11)
    a:SetHandler("OnMouseEnter", function() l:SetColor(1, 1, 1, 1) end)
    a:SetHandler("OnMouseExit", function() l:SetColor(0.85, 0.75, 0.50, 1) end)
    a:SetHandler("OnMouseUp", function(self, b, upInside)
        if upInside and b == MOUSE_BUTTON_INDEX_LEFT then PlaySound(SOUNDS.DEFAULT_CLICK); fn() end
    end)
    return a
end

local function editbox(parent, name, x, y, w, h, multi, maxChars, onChange)
    local bg = WINDOW_MANAGER:CreateControlFromVirtual("HousersEphemeraEd" .. name .. "BG", parent, "ZO_EditBackdrop")
    bg:SetDimensions(w, h)
    bg:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    local eb = WINDOW_MANAGER:CreateControlFromVirtual("HousersEphemeraEd" .. name, bg,
        multi and "ZO_DefaultEditMultiLineForBackdrop" or "ZO_DefaultEditForBackdrop")
    eb:SetMaxInputChars(maxChars)
    if multi then
        eb:SetMultiLine(true)
        eb:SetNewLineEnabled(true)
    end
    eb:SetHandler("OnTextChanged", function(self) onChange(self:GetText()) end)
    return eb
end

---------------------------------------------------------------- state
-- E.n = paper number being edited, E.spec = working copy (only saved on Save)
local function status(msg) if controls.status then controls.status:SetText(msg or "") end end

local function load(n)
    E.n = math.max(1, math.min(85, n))
    local saved, where = HE.GetPaperSpec(E.n)
    if saved and saved.paper then
        E.spec = copy(saved)
        status(where == "mine" and "Paper " .. E.n .. ": your saved paper." or ("Paper " .. E.n .. ": from " .. where .. " (Save makes it yours)."))
    else
        E.spec = HE.NewSpec()
        status("Paper " .. E.n .. ": blank. Type, pick the looks, then Save.")
    end
    E.dirty = false
end

function E.CountText(t)
    local pages = #HE.SplitPages(t)
    return string.format("%d characters%s", zo_strlen(t), pages > 1 and string.format(" \194\183 %d pages", pages) or "")
end

---------------------------------------------------------------- refresh the window from E.spec
local PICKERS   -- defined below
local function refresh()
    if not win then return end
    controls.number:SetText(tostring(E.n))
    E._loading = true
    controls.title:SetText(E.spec.title or "")
    controls.body:SetText(E.spec.body or "")
    if controls.story then controls.story:SetText(E.spec.story and ("https://archiveofourown.org/works/" .. E.spec.story) or "") end
    E._loading = false
    for _, p in ipairs(PICKERS) do
        local item
        if p.field == "guild" then item = { label = E.GuildLabel() }
        elseif p.field == "glow" then item = HE.FindGlowChoice(E.spec.glow, E.spec.glowMode)
        else item = HE.FindChoice(HE.CHOICE_LISTS[p.field], E.spec[p.field]) end
        -- a spot or corner means nothing without its overlay or seal
        local function isSpot(k) return k and k ~= "none" and not HE.FindChoice(HE.OVERLAYS, k).full end
        local off = (p.field == "spot" and not isSpot(E.spec.overlay) and not isSpot(E.spec.overlay2)) or (p.field == "corner" and E.spec.seal == "none")
        p.value:SetText(off and "|c888888—|r" or item.label)
    end
    controls.count:SetText(E.CountText(E.spec.body or ""))
end

local function changed()
    E.dirty = true
    if controls.save then controls.save:SetText("Save *") end
end

-- "Apply to join": None, or one of the guilds you're in (a paper can only point to your own guilds)
function E.GuildLabel()
    local id = tonumber(E.spec.guild)
    if not id then return "None" end
    local name = E.spec.guildName or "?"
    for k = 1, GetNumGuilds() do
        if GetGuildId(k) == id then
            name = GetGuildName(id)
            local listed = GetGuildRecruitmentStatus(id) == GUILD_RECRUITMENT_STATUS_ATTRIBUTE_VALUE_LISTED
            return listed and name or (name .. " |cc06040(not in Guild Finder)|r")
        end
    end
    return name .. " |c888888(not your guild)|r"
end

local function step(field, dir)
    if field == "guild" then
        local ids = { false }
        for k = 1, GetNumGuilds() do ids[#ids + 1] = GetGuildId(k) end
        local cur = 1
        for k, id in ipairs(ids) do if id and id == tonumber(E.spec.guild) then cur = k end end
        local pick = ids[(cur - 1 + dir) % #ids + 1]
        if pick then E.spec.guild, E.spec.guildName = tostring(pick), GetGuildName(pick)
        else E.spec.guild, E.spec.guildName = nil, nil end
        changed(); refresh()
        return
    end
    if field == "glow" then
        local _, i = HE.FindGlowChoice(E.spec.glow, E.spec.glowMode)
        local g = HE.GLOW_CHOICES[(i - 1 + dir) % #HE.GLOW_CHOICES + 1]
        E.spec.glow, E.spec.glowMode = g.key, g.mode
    else
        local list = HE.CHOICE_LISTS[field]
        local _, i = HE.FindChoice(list, E.spec[field])
        local P = HE.FindChoice(HE.PAPERS, E.spec.paper)
        for _ = 1, #list do      -- posters with their own big picture take edge effects only (no stains or stamps on the art)
            i = (i - 1 + dir) % #list + 1
            local item = list[i]
            if not ((field == "overlay" or field == "overlay2") and P.noSpot and item.tex and not item.full) then break end
        end
        E.spec[field] = list[i].key
    end
    changed()
    refresh()
end

---------------------------------------------------------------- actions
function E.Preview()
    E.previewing = true
    win:SetHidden(true)
    local d = HE.Compose(E.spec)
    local pv = {}
    for k, v in pairs(d) do pv[k] = v end      -- a copy, so the preview flag never sticks to the saved paper
    pv.isPreview = true                        -- the writer sees the "Apply to join" line even in their own guild
    HE.Show(pv)
end

-- called by the reader when any book closes
function HE.OnReaderClosed()
    if E.previewing then
        E.previewing = false
        zo_callLater(function() if win then win:SetHidden(false); SetGameCameraUIMode(true) end end, 150)
    end
end

function E.Save()
    if GetCurrentZoneHouseId() == 0 then say("Go to the home this paper belongs to, then Save.") return end
    local key = HE.HouseKey()
    HE.sv.mine[key] = HE.sv.mine[key] or {}
    local old = HE.sv.mine[key][E.n]
    if old then HE.ForgetComposed(old) end
    HE.sv.mine[key][E.n] = copy(E.spec)
    HE.SetNumberHere(E.n)
    E.dirty = false
    controls.save:SetText("Save")
    -- 1.3.1: an edit to a paper that's already on a book needs no second Mark (pressing it would take the paper off)
    if HE.IsMarkedHere and HE.IsMarkedHere(E.n) then
        status("Saved paper " .. E.n .. ". It's already on its book here, so there's nothing else to do.")
    else
        status("Saved paper " .. E.n .. ". Now aim at its book in the housing editor and press Mark.")
    end
    HE.Scan()
    if HE.Walkin and HE.Walkin.AskOptIn then HE.Walkin.AskOptIn() end   -- once: hide papers in the decor? (Dec 8 2026)
end

function E.Mark()
    if E.dirty then E.Save() end
    if not HE.MarkAimed(E.n) then
        status("Open the housing editor, aim the crosshair at the book, then press Mark again.")
    end
end

function E.Close()
    if win then win:SetHidden(true) end
    HE.CursorOff()
    if E.dirty then say("Closed without saving paper " .. E.n .. " (open /ephemera write to go back to it).") end
end

---------------------------------------------------------------- build the window
local function build()
    win = WINDOW_MANAGER:CreateTopLevelWindow("HousersEphemeraEditor")
    win:SetDimensions(W, 1037)
    win:SetAnchor(LEFT, GuiRoot, LEFT, 60, 0)
    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    local bg = WINDOW_MANAGER:CreateControlFromVirtual("HousersEphemeraEditorBG", win, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(win)

    label(win, "Houser's Ephemera: write a paper", 20, 14, W - 40, "ZoFontWinH2")

    -- paper number
    label(win, "Paper number", 20, 56, 140)
    arrow(win, "<", 36, 150, 52, function() load(E.n - 1); refresh() end)
    controls.number = label(win, "1", 192, 56, 60, "ZoFontWinH4", TEXT_ALIGN_CENTER)
    arrow(win, ">", 36, 258, 52, function() load(E.n + 1); refresh() end)
    label(win, "(the number you mark the book with)", 302, 58, 240, "ZoFontGameSmall")

    -- title and text
    label(win, "Title", 20, 96)
    controls.title = editbox(win, "Title", 20, 118, W - 40, 30, false, 80, function(t)
        if not E._loading then E.spec.title = t; changed() end
    end)
    label(win, "Text", 20, 158)
    controls.body = editbox(win, "Body", 20, 180, W - 40, 210, true, 4000, function(t)
        if not E._loading then E.spec.body = t; changed() end
        if controls.count then controls.count:SetText(E.CountText(t)) end
    end)
    controls.count = label(win, "", 20, 394, 200, "ZoFontGameSmall")
    label(win, "|c999999Tip: a line with just --- starts a new page|r", 230, 394, 310, "ZoFontGameSmall", TEXT_ALIGN_RIGHT)

    -- the looks
    PICKERS = {
        { field = "paper", text = "Paper" }, { field = "voice", text = "Voice (font)" }, { field = "size", text = "Text size" },
        { field = "ink", text = "Ink" }, { field = "overlay", text = "Overlay" }, { field = "spot", text = "Overlay spot" },
        { field = "overlay2", text = "Overlay 2" },
        { field = "seal", text = "Seal" }, { field = "corner", text = "Seal corner" }, { field = "glow", text = "Glow on the book" },
        { field = "guild", text = "Apply to join" }, { field = "storyRating", text = "Story rating" },
    }
    for k, p in ipairs(PICKERS) do
        local y = 424 + (k - 1) * ROW
        label(win, p.text, 20, y + 4, 140)
        arrow(win, "<", 36, 160, y, function() step(p.field, -1) end)
        p.value = label(win, "", 200, y + 4, 300, "ZoFontGame", TEXT_ALIGN_CENTER)
        p.value:SetMouseEnabled(false)
        arrow(win, ">", 36, 504, y, function() step(p.field, 1) end)
        if p.field == "guild" then                       -- one click back to None
            arrow(win, "X", 30, 466, y, function() E.spec.guild, E.spec.guildName = nil, nil; changed(); refresh() end)
            p.value:SetWidth(262)
        end
        if p.field == "overlay" or p.field == "overlay2" or p.field == "seal" then   -- one click back to None
            arrow(win, "X", 30, 466, y, function() E.spec[p.field] = "none"; changed(); refresh() end)
            p.value:SetWidth(262)
        end
    end

    -- the full story: paste an Archive of Our Own link (only AO3 works; the paper keeps just the work number)
    local ly = 424 + #PICKERS * ROW + 4
    label(win, "Full story", 20, ly + 4, 140)
    controls.story = editbox(win, "Story", 160, ly, W - 180, 30, false, 200, function(t)
        if E._loading then return end
        local id = HE.StoryId(t)
        if t == "" then E.spec.story = nil; status("No story link.")
        elseif id then E.spec.story = id; status("AO3 story " .. id .. " linked. Pick its rating above (as set on AO3).")
        else E.spec.story = nil; status("|cc06040Only Archive of Our Own links work (archiveofourown.org/works/...).|r") end
        changed()
    end)
    -- grey hint inside the empty box, so nobody has to read the notes first (user, Dec 8 2026)
    controls.story:SetDefaultText("(AO3 story links only: archiveofourown.org)")
    -- a bad link gets a proper pop-up once you leave the box (not on every keystroke), and the box is cleared,
    -- so nobody publishes a "Continue the story" line that can't work (user, Dec 6 18:51)
    local function checkStoryBox()
        local t = controls.story:GetText() or ""
        if t:match("^%s*$") or HE.StoryId(t) then return end
        local why = t:lower():find("archiveofourown", 1, true) and
            "That's an AO3 address, but not a story's. Open the story itself on AO3 and copy its address: it has |cffffff/works/|r and a number in it." or
            "Houser's Ephemera can only link to stories on |cffffffArchive of Our Own|r (archiveofourown.org/works/...), a non-profit fan fiction archive where every story carries a rating and warnings. Links to other sites can't be used."
        E._loading = true; controls.story:SetText(""); E._loading = false
        E.spec.story = nil
        status("|cc06040Story link not saved: only Archive of Our Own story links work.|r")
        if not E._badLinkDialog then
            E._badLinkDialog = true
            ZO_Dialogs_RegisterCustomDialog("HOUSERS_EPHEMERA_BAD_LINK", {
                title = { text = "Story link not saved" },
                mainText = { text = "<<1>>" },
                buttons = { { text = "OK", keybind = "DIALOG_PRIMARY" } },
            })
        end
        ZO_Dialogs_ShowDialog("HOUSERS_EPHEMERA_BAD_LINK", nil, { mainTextParams = { why } })
    end
    controls.story:SetHandler("OnFocusLost", checkStoryBox)
    controls.story:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    -- actions
    local y = ly + ROW + 14
    button(win, "Preview", 100, 20, y, E.Preview)
    controls.save = button(win, "Save", 100, 126, y, E.Save)
    button(win, "Mark book", 110, 232, y, E.Mark)
    button(win, "Share", 100, 348, y, function() if E.dirty then E.Save() end; win:SetHidden(true); HE.Share.OpenExport() end)
    button(win, "Close", 96, 454, y, E.Close)
    controls.status = label(win, "", 20, y + 40, W - 40, "ZoFontGameSmall")
    -- 1.1: can visitors read these without a code? (updated every second while the window is open)
    controls.walkin = label(win, "", 20, y + 66, W - 40, "ZoFontGameSmall")
    local t = 0
    win:SetHandler("OnUpdate", function(_, now)
        if now - t < 1 then return end
        t = now
        if HE.Walkin then controls.walkin:SetText(HE.Walkin.StatusText()) end
    end)
end

function E.Open(n)
    if not win then build() end
    -- reopening keeps unsaved work; a number (/ephemera write 3) or a different home starts fresh
    if tonumber(n) or not E.spec or E.house ~= HE.HouseKey() then
        load(tonumber(n) or HE.NumberHere())
        E.house = HE.HouseKey()
    end
    refresh()
    win:SetHidden(false)
    SetGameCameraUIMode(true)
end
