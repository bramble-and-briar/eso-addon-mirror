-- Houser's Ephemera: the page engine (grown from the House Stories Lab).
-- Shows a paper in the game's own book reader, with our own page art, overlays, seals and fonts.
HousersEphemera = HousersEphemera or {}
local HE = HousersEphemera
local FONTS = "HousersEphemera/fonts/"
local TEX = "HousersEphemera/textures/"
HE.TEX = TEX

local d_ = d
-- the paper inside each game paper picture (left, top, right, bottom as fractions to trim); start at none and
-- tune from /ephemera fitdebug + screenshots
HE.GAME_PAPER_INSET = HE.GAME_PAPER_INSET or {}
-- where the paper sits inside the game's 1024 x 1024 paper picture (left, top, right, bottom, as fractions),
-- measured from screenshots: Scrap (medium 4), Dec 8 2026 (the burned edges hung far outside the torn sheet)
HE.GAME_PAPER_INSET[4] = HE.GAME_PAPER_INSET[4] or { 0.20, 0.085, 0.20, 0.10 }
-- single-sheet game papers: we write the text ourselves inside the sheet (and shrink it to fit), like on our own
-- pages, instead of letting the game split it onto a second page whose Turn Page button didn't respond
-- (Scrap, Dec 8 2026). Text box in the reader's units, from the book's centre (the sheet is about +-307 by -425..409).
HE.GAME_SHEET = HE.GAME_SHEET or {}
HE.GAME_SHEET[4] = HE.GAME_SHEET[4] or { left = -240, right = 240, top = -370, bottom = 360 }   -- clear of a burned edge too
-- Elven (medium 6, the scroll with a roll at top and bottom), from a screenshot Dec 8 2026: text between the rolls
-- (Dec 8 17:21, user: "elven page still a problem child") overlays tuck under both roll lines and stay inside
-- the ragged sides, like our own rolled scrolls; measured from the crumpled overlay screenshot
HE.GAME_PAPER_INSET[6] = HE.GAME_PAPER_INSET[6] or { 0.24, 0.155, 0.24, 0.175 }
HE.GAME_SHEET[6] = HE.GAME_SHEET[6] or { left = -225, right = 225, top = -345, bottom = 270 }
-- Book and Dark book (medium 1, an open two-page spread; the game still lays the text over both pages)
HE.GAME_PAPER_INSET[1] = HE.GAME_PAPER_INSET[1] or { 0.025, 0.134, 0.023, 0.153 }
local function font(name, size, effect)
    return FONTS .. name .. ".slug|" .. size .. (effect and ("|" .. effect) or "")
end

-- Nord runes: each Latin letter swapped for an Elder Futhark rune
local RUNES = { a="ᚨ", b="ᛒ", c="ᚲ", d="ᛞ", e="ᛖ", f="ᚠ", g="ᚷ", h="ᚺ", i="ᛁ", j="ᛃ", k="ᚲ", l="ᛚ", m="ᛗ",
    n="ᚾ", o="ᛟ", p="ᛈ", q="ᚲ", r="ᚱ", s="ᛊ", t="ᛏ", u="ᚢ", v="ᚹ", w="ᚹ", x="ᚲᛊ", y="ᛃ", z="ᛉ", [" "]=" • " }
function HE.Runes(text)
    return (string.lower(text):gsub(".", function(ch) return RUNES[ch] or ch end))
end

-- one texture laid UNDER the words (between the page picture and the text)
local function under()
    if not HE._under then
        local book = ZO_LoreReaderBookContainer
        HE._under = WINDOW_MANAGER:CreateControl("HousersEphemeraUnder", book, CT_TEXTURE)
        HE._under:SetDrawLevel(1)
    end
    return HE._under
end
-- a second overlay, stacked on top of the first (Dec 8 2026)
local function under2()
    if not HE._under2 then
        local book = ZO_LoreReaderBookContainer
        HE._under2 = WINDOW_MANAGER:CreateControl("HousersEphemeraUnder2", book, CT_TEXTURE)
        HE._under2:SetDrawLevel(2)
    end
    return HE._under2
end

-- a small wax seal tucked into a corner of the page (its own layer, so it can sit alongside an overlay)
-- corners are measured on our single custom pages (540 x 960, centred); x/y can override for the game's own styles
local CORNERS = { topright = { 195, -395 }, topleft = { -195, -395 }, bottomright = { 195, 395 }, bottomleft = { -195, 395 } }
local function sealLayer()
    if not HE._seal then
        HE._seal = WINDOW_MANAGER:CreateControl("HousersEphemeraSeal", ZO_LoreReaderBookContainer, CT_TEXTURE)
        HE._seal:SetDrawLevel(4)
    end
    return HE._seal
end

-- Our custom pages get their OWN title and text labels; the game's pages are hidden while one is open.
-- The game's own text area is never moved or resized, so its books always look exactly as the game made them.
-- Offsets are from the book's centre; our pages are about 540 x 960 (top edge at -480).
local BOX = { left = -215, right = 215, top = -400 }
local function ownText()
    if not HE._ownTitle then
        local book = ZO_LoreReaderBookContainer
        HE._ownTitle = WINDOW_MANAGER:CreateControl("HousersEphemeraTitle", book, CT_LABEL)
        HE._ownBody = WINDOW_MANAGER:CreateControl("HousersEphemeraBody", book, CT_LABEL)
        HE._ownTitle:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        HE._ownTitle:SetDrawLevel(5)
        HE._ownBody:SetDrawLevel(5)
    end
    return HE._ownTitle, HE._ownBody
end
-- Illuminated pages: the first letter big in a gold-framed coloured panel, the opening lines beside it,
-- the rest below (user idea Dec 2, built Dec 6 2026). Field picture is tinted per paper; the gold frame isn't.
local function illumParts()
    if not HE._illumField then
        local book = ZO_LoreReaderBookContainer
        HE._illumField = WINDOW_MANAGER:CreateControl("HousersEphemeraIllumField", book, CT_TEXTURE)
        HE._illumField:SetDrawLevel(2)
        HE._illumFrame = WINDOW_MANAGER:CreateControl("HousersEphemeraIllumFrame", book, CT_TEXTURE)
        HE._illumFrame:SetDrawLevel(3)
        HE._illumLetter = WINDOW_MANAGER:CreateControl("HousersEphemeraIllumLetter", book, CT_LABEL)
        HE._illumLetter:SetDrawLevel(6)
        HE._illumLetter:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        HE._illumLetter:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        HE._illumSide = WINDOW_MANAGER:CreateControl("HousersEphemeraIllumSide", book, CT_LABEL)
        HE._illumSide:SetDrawLevel(5)
    end
    return HE._illumField, HE._illumFrame, HE._illumLetter, HE._illumSide
end
local function hideIllum()
    if HE._illumField then
        HE._illumField:SetHidden(true); HE._illumFrame:SetHidden(true)
        HE._illumLetter:SetHidden(true); HE._illumSide:SetHidden(true)
    end
end
local function hideOwn()
    hideIllum()
    if HE._ownTitle then
        HE._ownTitle:SetHidden(true)
        HE._ownBody:SetHidden(true)
    end
    LORE_READER.firstPage:SetHidden(false)
    LORE_READER.secondPage:SetHidden(false)
    LORE_READER.title:SetHidden(false)          -- single-sheet game papers hide it while ours is shown
end

-- our own page picture, drawn in place of the game's page art.
-- Most pages are stored cropped to the paper (512 x 1024 texels) and shown 640 x 1024, centred;
-- a few that spill past the paper (ink puddles, torn posters) keep the full 1024 x 1024 square.
local WIDE = { ["page_wanted.dds"] = true, ["page_mora.dds"] = true, ["page_mora2.dds"] = true }
local function pageLayer()
    if not HE._page then
        HE._page = WINDOW_MANAGER:CreateControl("HousersEphemeraPage", ZO_LoreReaderBookContainer, CT_TEXTURE)
        HE._page:SetDrawLevel(0)
    end
    return HE._page
end

-- On our own pages, every game picture in the book reader is hidden (its paper can sit under ours in
-- more than one control), then shown again when the book closes. Our own controls are left alone.
local hiddenGame = {}     -- control -> was it hidden before we touched it
local caught = {}         -- game art we actually caught showing (for /ephemera readerart)
local function isOurs(c)
    local n = c.GetName and c:GetName() or ""
    return n:find("^HousersEphemera") ~= nil
end
local function hideGameArt(root, depth)
    if not root or depth > 5 or not root.GetNumChildren then return end
    for i = 1, root:GetNumChildren() do
        local c = root:GetChild(i)
        if c and not isOurs(c) then
            if c:GetType() == CT_TEXTURE then
                if hiddenGame[c] == nil then hiddenGame[c] = c:IsHidden() end
                if not c:IsHidden() then caught[c] = true end
                c:SetHidden(true)
            end
            hideGameArt(c, depth + 1)
        end
    end
end
local function restoreGameArt()
    for c, was in pairs(hiddenGame) do c:SetHidden(was) end
    hiddenGame = {}
end
-- the game shows its paper a moment AFTER the book opens, so keep hiding it for the first second
local watcher
local function watchGameArt()
    if not watcher then watcher = WINDOW_MANAGER:CreateControl("HousersEphemeraArtWatch", ZO_LoreReader, CT_CONTROL) end
    local stop = GetFrameTimeSeconds() + 1.2
    watcher:SetHandler("OnUpdate", function(self)
        hideGameArt(ZO_LoreReader, 1)
        if GetFrameTimeSeconds() > stop then self:SetHandler("OnUpdate", nil) end
    end)
end
local function stopWatching() if watcher then watcher:SetHandler("OnUpdate", nil) end end
function HE.DebugReaderArt()
    local names = {}
    for c in pairs(caught) do
        local tex = c.GetTextureFileName and c:GetTextureFileName() or "?"
        names[#names + 1] = (c:GetName() ~= "" and c:GetName() or "(unnamed)") .. " = " .. tostring(tex)
    end
    d("|c9fd6ff[Ephemera]|r game art caught behind our pages: " .. (#names > 0 and table.concat(names, "; ") or "none"))
end

-- put everything back the way the game had it
function HE.Reset()
    stopWatching()
    restoreGameArt()
    local r = LORE_READER
    r.mediumBg:SetColor(1, 1, 1, 1)
    r.mediumBg:SetAlpha(1)
    r.mediumBg:SetHidden(false)
    if HE._page then HE._page:SetHidden(true) end
    if HE._under then HE._under:SetHidden(true) end
    if HE._under2 then HE._under2:SetHidden(true) end
    if HE._seal then HE._seal:SetHidden(true) end
    if HE._emblem then HE._emblem:SetHidden(true); HE._emblemLit:SetHidden(true); HE._emblemLit:SetHandler("OnUpdate", nil) end
    if nav and not HE._turning then nav:SetHidden(true) end
    if not HE._turning and HE.HideGuildLine then HE.HideGuildLine() end
    if not HE._turning and HE.HideStoryLine then HE.HideStoryLine() end
    hideOwn()
end

-- Multi-page papers: a line with just --- in the text starts a new page. The title shows on the first page;
-- "< Previous  Page 1 of 3  Next >" sits at the foot of the page.
local nav
local function navBar()
    if nav then return nav end
    local book = ZO_LoreReaderBookContainer
    nav = WINDOW_MANAGER:CreateControl("HousersEphemeraNav", book, CT_CONTROL)
    nav:SetDimensions(460, 40)
    nav:SetAnchor(CENTER, book, CENTER, 0, 452)
    nav:SetDrawLevel(6)
    local function link(name, text, anchor, fn)
        local l = WINDOW_MANAGER:CreateControl("HousersEphemeraNav" .. name, nav, CT_LABEL)
        l:SetFont("ZoFontWinH4"); l:SetText(text); l:SetAnchor(anchor, nav, anchor, 0, 0)
        -- 1.3.0 (user, Dec 14 2026: "hard to see these"): the bar sits below the book on the dark backdrop, so it's
        -- light parchment gold like the game's own buttons (it was dark ink brown, meant for paper)
        l:SetColor(0.93, 0.82, 0.55, 1); l:SetMouseEnabled(true); l:SetDrawLevel(6)
        l:SetHandler("OnMouseEnter", function(self) self:SetColor(1.00, 0.95, 0.75, 1) end)
        l:SetHandler("OnMouseExit", function(self) self:SetColor(0.93, 0.82, 0.55, 1) end)
        l:SetHandler("OnMouseUp", function(_, _, upInside) if upInside then fn() end end)
        return l
    end
    nav.prev = link("Prev", "< Previous", LEFT, function() HE.ShowPage(HE._pageIndex - 1) end)
    nav.next = link("Next", "Next >", RIGHT, function() HE.ShowPage(HE._pageIndex + 1) end)
    nav.label = WINDOW_MANAGER:CreateControl("HousersEphemeraNavLabel", nav, CT_LABEL)
    nav.label:SetFont("ZoFontWinH5"); nav.label:SetAnchor(CENTER, nav, CENTER, 0, 0); nav.label:SetColor(0.85, 0.80, 0.68, 1)
    nav.label:SetDrawLevel(6)
    return nav
end

function HE.SplitPages(body)
    local pages, cur = {}, {}
    for line in ((body or "") .. "\n"):gmatch("(.-)\n") do
        if line:match("^%s*%-%-%-+%s*$") then pages[#pages + 1] = table.concat(cur, "\n"); cur = {}
        else cur[#cur + 1] = line end
    end
    pages[#pages + 1] = table.concat(cur, "\n")
    -- trim blank lines at the edges of each page
    for i, p in ipairs(pages) do pages[i] = p:gsub("^%s*\n", ""):gsub("\n%s*$", "") end
    return pages
end

---------------------------------------------------------------- title pages (1.3.0, user idea Dec 14 2026)
-- "The book cover is limited and our scholastic friends like to flood a page with words": the cover keeps
-- its short title, and a page that starts with a line [title page] is laid out as a proper title page:
--     [title page]
--     On Caring for Gryphons                         <- the full title, big, in the title's font and ink
--     Being a Practical Treatise for Keepers ...     <- any lines before the "by" line: subtitle, smaller
--     by Keeper Ilwarin                              <- the line starting "by": the author, under an ornament
--     Alinor, 2E 582                                 <- any lines after it: set at the foot of the page
--     ---                                            <- then the book goes on as usual
-- It lives in the writing itself, so share codes and walk-ins carry it with no change, and an older Ephemera
-- just shows the lines as an ordinary page.
-- ornaments under the title (the writer picks; ink-coloured unless "gold"): name -> texture (false: none)
HE.TP_ORNAMENTS = { flourish = "tp_flourish.dds", rule = "tp_rule.dds", stars = "tp_stars.dds", vine = "tp_vine.dds",
    knot = "tp_knot.dds", none = false }
function HE.ParseTitlePage(text)
    if not text then return nil end
    local head, rest = text:match("^%s*%[([^%]\n]*)%]%s*\n(.*)$")
    if not head then head = text:match("^%s*%[([^%]\n]*)%]%s*$"); rest = "" end
    if not head then return nil end
    local low = head:lower()
    if not low:match("^%s*title page") then return nil end
    -- the writer's choice of ornament, after a colon: [title page: vine], [title page: stars gold], ...
    local orn, gold = "flourish", false
    for word in (low:match(":(.*)$") or ""):gmatch("%a+") do
        if word == "gold" or word == "gilded" or word == "gilt" then gold = true
        elseif HE.TP_ORNAMENTS[word] ~= nil then orn = word end
    end
    local lines = {}
    for raw in (rest .. "\n"):gmatch("([^\n]*)\n") do
        local L = raw:gsub("^%s+", ""):gsub("%s+$", "")
        if L ~= "" then lines[#lines + 1] = L end
    end
    local tp = { title = lines[1] or "", subs = {}, foot = {}, orn = orn, gold = gold }
    for k = 2, #lines do
        local L = lines[k]
        if not tp.by and L:match("^[Bb][Yy]%s") then tp.by = L
        elseif tp.by then tp.foot[#tp.foot + 1] = L
        else tp.subs[#tp.subs + 1] = L end
    end
    return tp
end

local function titlePageParts()
    if not HE._tpTitle then
        local book = ZO_LoreReaderBookContainer
        local function label(name)
            local L = WINDOW_MANAGER:CreateControl("HousersEphemeraTP" .. name, book, CT_LABEL)
            L:SetHorizontalAlignment(TEXT_ALIGN_CENTER); L:SetDrawLevel(6); L:SetHidden(true)
            return L
        end
        HE._tpTitle, HE._tpSub, HE._tpBy, HE._tpFoot = label("Title"), label("Sub"), label("By"), label("Foot")
        HE._tpOrn = WINDOW_MANAGER:CreateControl("HousersEphemeraTPOrn", book, CT_TEXTURE)
        HE._tpOrn:SetDrawLevel(6); HE._tpOrn:SetHidden(true)
    end
    return HE._tpTitle, HE._tpSub, HE._tpBy, HE._tpFoot, HE._tpOrn
end
function HE.HideTitlePage()
    if HE._tpTitle then
        for _, c in ipairs({ HE._tpTitle, HE._tpSub, HE._tpBy, HE._tpFoot, HE._tpOrn }) do c:SetHidden(true) end
    end
end
local function drawTitlePage(d)
    local tp = d.titlePage
    local book = ZO_LoreReaderBookContainer
    local T, S, B, F, O = titlePageParts()
    local left, right = d.textLeft or BOX.left, d.textRight or BOX.right
    local top, bottom = d.textTop or BOX.top, d.textBottom or 400
    local w, h = right - left, bottom - top
    local cx = (left + right) / 2
    -- the ink: the paper's own title and body colours, as the page was just drawn with them
    local tr, tg, tb = HE._ownTitle:GetColor()
    local br, bg, bb = HE._ownBody:GetColor()
    local tFont, bFont = d.titleFont or d.bodyFont, d.bodyFont or d.titleFont
    local bSize = d.bodySize or 28
    local function look(L, fontName, size, r, g, b)
        if fontName then L:SetFont(font(fontName, size, d.effect)) else L:SetFont(HE._ownBody:GetFont()) end
        L:SetColor(r, g, b, 1); L:SetAlpha(1)
        if d.styleColor then L:SetStyleColor(unpack(d.styleColor)) end
        L:SetWidth(w)
    end
    -- the title: as big as the page allows, up to well above the cover title's size
    T:SetWidth(w)
    local tSize = (d.titleSize or 40) + 8
    if tFont then tSize = HE.FitTitleSize(T, tp.title, tFont, tSize, d.effect, w, h * 0.38) end
    look(T, tFont, tSize, tr, tg, tb)
    T:SetText(tp.title)
    T:ClearAnchors(); T:SetAnchor(TOP, book, CENTER, cx, top + h * 0.12)
    local above = T
    if #tp.subs > 0 then
        look(S, bFont, math.max(16, math.floor(bSize * 0.85)), br, bg, bb)
        S:SetText(table.concat(tp.subs, "\n"))
        S:ClearAnchors(); S:SetAnchor(TOP, T, BOTTOM, 0, 22)
        S:SetHidden(false); above = S
    else
        S:SetHidden(true)
    end
    local ornTex = HE.TP_ORNAMENTS[tp.orn or "flourish"]
    local ow = math.min(w * 0.6, 240)
    O:ClearAnchors(); O:SetAnchor(TOP, above, BOTTOM, 0, 30)
    if ornTex then
        O:SetTexture(TEX .. ornTex)
        O:SetDimensions(ow, ow / 4)
        if tp.gold then O:SetColor(0.86, 0.68, 0.30, 1) else O:SetColor(tr, tg, tb, 0.9) end
        O:SetHidden(false)
    else
        O:SetDimensions(ow, 4)          -- no ornament: just a little space before the author
        O:SetHidden(true)
    end
    if tp.by then
        look(B, bFont, bSize, br, bg, bb)
        B:SetText(tp.by)
        B:ClearAnchors(); B:SetAnchor(TOP, O, BOTTOM, 0, 30)
        B:SetHidden(false)
    else
        B:SetHidden(true)
    end
    if #tp.foot > 0 then
        look(F, bFont, math.max(16, math.floor(bSize * 0.8)), br, bg, bb)
        F:SetText(table.concat(tp.foot, "\n"))
        F:ClearAnchors(); F:SetAnchor(BOTTOM, book, CENTER, cx, bottom - 10)
        F:SetHidden(false)
    else
        F:SetHidden(true)
    end
    T:SetHidden(false)
end

local showOne
function HE.ShowPage(i)
    local pages = HE._pages
    if not pages then return end
    i = math.max(1, math.min(#pages, i))
    HE._pageIndex = i
    local d = {}
    for k, v in pairs(HE._pageDoc) do d[k] = v end
    d.body = pages[i]
    local tp = HE.ParseTitlePage(d.body)
    if i > 1 then
        d.title = ""
        -- 1.3.0 (user, Dec 14 2026: "multi page books have stamps only on page 1"): stamps and other overlays set in
        -- one spot (splatter, thumbprints, a kiss) show on the first page only; whole-page ones (burns, grime, mold,
        -- water stains, margin sketches) are the state of the whole paper and stay on every page
        if not d.overlayFull then d.overlay = nil end
        if d.overlay2 and not d.overlay2.full then d.overlay2 = nil end
        -- and the wax seal (user, Dec 14 2026: "make seals follow the same rule"): on the first page only
        d.seal, d.sealEmblem = nil, nil
    end
    local sheet = not d.page and HE.GAME_SHEET[d.medium or 0]
    if sheet then
        d.sheet = sheet
        d.textLeft, d.textRight, d.textTop, d.textBottom = sheet.left, sheet.right, sheet.top, sheet.bottom
    end
    if tp then
        if d.page or d.sheet then
            -- the title page stands in for the cover title on this page; the illuminated first letter waits for
            -- the first page of writing
            d.title, d.body, d.titlePage, d.illum = "", "", tp, nil
        else
            -- the game's own open book lays out its own pages: the title page becomes a plain centred-ish page
            local parts = {}
            for _, L in ipairs(tp.subs) do parts[#parts + 1] = L end
            if tp.by then parts[#parts + 1] = "\n" .. tp.by end
            for _, L in ipairs(tp.foot) do parts[#parts + 1] = L end
            d.title, d.body = tp.title, table.concat(parts, "\n")
        end
    end
    local showGuild = d.guild and i == #pages and (d.isPreview or not inGuild(d.guild))
    local showStory = d.story and i == #pages
    -- the lines at the foot of the last page, bottom up: the story link, then "Apply to join" above it
    local nLines = (showGuild and 1 or 0) + (showStory and 1 or 0)
    local storyY, lineY
    if nLines > 0 then
        local base
        if d.page or d.sheet then                        -- on our pages: just above the paper's foot, text kept clear of it
            local bottom = d.textBottom or 400
            base = bottom - 10
            d.textBottom = bottom - 8 - 28 * nLines
        else
            base = (#pages > 1) and 418 or 446
        end
        if showStory then storyY = base; base = base - 28 end
        if showGuild then lineY = base end
    end
    HE._turning = true
    showOne(d)
    HE._turning = false
    if d.titlePage then drawTitlePage(d) else HE.HideTitlePage() end
    if showGuild then
        local g = guildBar()
        g.guildId, g.guildName = d.guild, d.guildName
        g.base = (d.page and d.ink) or { 0.42, 0.24, 0.06 }               -- in the paper's own ink (chalk on a chalkboard)
        g:SetFont(d.bodyFont and font(d.bodyFont, 26) or "ZoFontBookPaper")   -- and its own voice (18:50: the UI font was chunky)
        g:SetColor(g.base[1], g.base[2], g.base[3], 1)
        g:SetText(string.format("Apply to join %s \226\128\186", (d.guildName and d.guildName ~= "") and d.guildName or "the guild"))
        g:ClearAnchors(); g:SetAnchor(CENTER, ZO_LoreReaderBookContainer, CENTER, 0, lineY)
        g:SetHidden(false)
    else
        HE.HideGuildLine()
    end
    if showStory then HE.ShowStoryLine(d, storyY) elseif HE.HideStoryLine then HE.HideStoryLine() end
    local n = navBar()
    n:SetHidden(#pages < 2)
    if #pages > 1 then
        n.prev:SetHidden(i == 1); n.next:SetHidden(i == #pages)
        n.label:SetText(string.format("Page %d of %d", i, #pages))
    end
end

---------------------------------------------------------------- "Apply to join <guild> ›" (Dec 6 2026)
-- A paper can carry one of the writer's guilds. On its last page a small line opens that guild's own
-- Guild Finder listing, exactly as clicking a guild link in chat does, where the visitor can read about it
-- and apply. Hidden from people already in the guild.
local guildLine
local function inGuild(id)
    for k = 1, GetNumGuilds() do if GetGuildId(k) == id then return true end end
    return false
end
function HE.OpenGuildListing(id, name)
    if not id then return end
    local link = ZO_LinkHandler_CreateLinkWithoutBrackets(name or "", nil, GUILD_LINK_TYPE, id)
    SCENE_MANAGER:ShowBaseScene()                       -- close the book first
    zo_callLater(function()
        ZO_LinkHandler_OnLinkClicked(link, MOUSE_BUTTON_INDEX_LEFT)       -- exactly what clicking a guild link in chat does
    end, 250)
end
local function guildBar()
    if guildLine then return guildLine end
    local book = ZO_LoreReaderBookContainer
    guildLine = WINDOW_MANAGER:CreateControl("HousersEphemeraGuildLine", book, CT_LABEL)
    guildLine:SetFont("ZoFontWinH4")
    guildLine:SetDrawLevel(7)
    guildLine:SetMouseEnabled(true)
    guildLine.base = { 0.42, 0.24, 0.06 }
    guildLine:SetHandler("OnMouseEnter", function(self)
        self:SetColor(0.70, 0.40, 0.08, 1)
        InitializeTooltip(InformationTooltip, self, BOTTOM, 0, -6)
        SetTooltipText(InformationTooltip, "Opens this guild's Guild Finder listing, where you can apply.")
    end)
    guildLine:SetHandler("OnMouseExit", function(self) local c = self.base; self:SetColor(c[1], c[2], c[3], 1); ClearTooltip(InformationTooltip) end)
    guildLine:SetHandler("OnMouseUp", function(self, _, upInside)
        if upInside then PlaySound(SOUNDS.DEFAULT_CLICK); HE.OpenGuildListing(self.guildId, self.guildName) end
    end)
    return guildLine
end
function HE.HideGuildLine() if guildLine then guildLine:SetHidden(true) end end

---------------------------------------------------------------- "Continue the story on AO3 ›" (Dec 6 2026)
-- Opens only Archive of Our Own: the paper keeps just the work number and we rebuild the address, and the game
-- asks before it opens the browser. The AO3 rating is shown; Mature and Not rated need a second click;
-- Explicit links stay hidden until the reader turns them on (/ephemera explicit), with a note saying so.
local storyLine
local RATING = { n = "Not rated", g = "General", t = "Teen", m = "Mature", e = "Explicit" }
function HE.HideStoryLine() if storyLine then storyLine:SetHidden(true) end end
function HE.ShowStoryLine(d, y)
    if not storyLine then
        storyLine = WINDOW_MANAGER:CreateControl("HousersEphemeraStoryLine", ZO_LoreReaderBookContainer, CT_LABEL)
        storyLine:SetFont("ZoFontWinH5")
        storyLine:SetDrawLevel(7)
        storyLine:SetMouseEnabled(true)
        storyLine:SetHandler("OnMouseEnter", function(self)
            if not self.clickable then return end
            self:SetColor(0.70, 0.40, 0.08, 1)
            InitializeTooltip(InformationTooltip, self, BOTTOM, 0, -6)
            SetTooltipText(InformationTooltip, "Opens this story on Archive of Our Own (AO3) in your browser. The game asks first.\nRated " .. (RATING[self.rating] or "Not rated") .. " on AO3; check its tags before you read.")
        end)
        storyLine:SetHandler("OnMouseExit", function(self) local c = self.base; self:SetColor(c[1], c[2], c[3], 1); ClearTooltip(InformationTooltip) end)
        storyLine:SetHandler("OnMouseUp", function(self, _, upInside)
            if not upInside or not self.clickable then return end
            PlaySound(SOUNDS.DEFAULT_CLICK)
            if (self.rating == "m" or self.rating == "n") and not self.armed then          -- a second click to be sure
                self.armed = true
                self:SetText(string.format("Rated %s. Click again to open \226\128\186", RATING[self.rating]))
                return
            end
            local url = "https://archiveofourown.org/works/" .. self.story
            if RequestOpenUnsafeURL then RequestOpenUnsafeURL(url) end
        end)
    end
    local L = storyLine
    L.story, L.rating, L.armed = d.story, d.storyRating or "n", false
    L.base = (d.page and d.ink) or { 0.42, 0.24, 0.06 }
    L:SetColor(L.base[1], L.base[2], L.base[3], 1)
    -- in the paper's own voice, not the chunky game-UI font (user, Dec 6 18:50)
    L:SetFont(d.bodyFont and font(d.bodyFont, 24) or "ZoFontBookPaper")
    if L.rating == "e" and not (HE.sv and HE.sv.showExplicit) and not d.isPreview then
        L.clickable = false
        L:SetText("1 explicit story link hidden (/ephemera explicit to show)")
        L:SetAlpha(0.6)
    else
        L.clickable = true
        L:SetAlpha(1)
        L:SetText(string.format("Continue the story on AO3 \226\128\186  (%s)", RATING[L.rating] or "Not rated"))
    end
    L:ClearAnchors(); L:SetAnchor(CENTER, ZO_LoreReaderBookContainer, CENTER, 0, y)
    L:SetHidden(false)
end

function HE.Show(d)
    HE._pageDoc = d
    HE._pages = HE.SplitPages(d.body)
    HE.ShowPage(1)
end

local function layoutIllum(d, title, b)
    local field, frame, L, side = illumParts()
    local book = ZO_LoreReaderBookContainer
    local left, right, top = d.textLeft or BOX.left, d.textRight or BOX.right, d.textTop or BOX.top
    local bottom = d.textBottom or 400
    local w = right - left
    local lead, letter, rest = (d.body or ""):match("^(%s*)([%z\1-\127\194-\244][\128-\191]*)(.*)$")
    if not letter or letter:match("%s") then hideIllum(); return false end
    local PS, gap = 100, 3           -- the opening words tuck right up against the panel (user, Dec 6)
    local y0 = ((d.title or "") ~= "") and (top + title:GetTextHeight() + 18) or top
    local c = d.illum
    for _, t in ipairs({ field, frame }) do
        t:SetDimensions(PS, PS); t:ClearAnchors(); t:SetAnchor(TOPLEFT, book, CENTER, left, y0); t:SetHidden(false)
    end
    field:SetTexture(TEX .. "illum_field.dds"); field:SetColor(c[1], c[2], c[3], 1)
    frame:SetTexture(TEX .. "illum_frame.dds"); frame:SetColor(1, 1, 1, 1)
    L:SetFont(font(d.titleFont or "Cinzel", 64, "soft-shadow-thick"))
    L:SetColor(1, 0.85, 0.42, 1)
    L:SetDimensions(PS, PS); L:ClearAnchors(); L:SetAnchor(CENTER, field, CENTER, 0, 3)
    L:SetText(letter); L:SetHidden(false)
    -- only the FIRST line sits beside the big letter (centred on the panel); everything from the second line
    -- on starts under the box, so the opening reads as its own line (user, Dec 6)
    local firstLine, after = rest:match("^([^\n]*)\n?(.*)$")
    local words = {}
    for wd in (firstLine or ""):gmatch("[^ ]+") do words[#words + 1] = wd end
    side:SetColor(b:GetColor())
    side:SetWidth(w - PS - gap)
    local function fill(size)
        if d.bodyFont then local f = font(d.bodyFont, size, d.effect); side:SetFont(f); b:SetFont(f)
        else side:SetFont(b:GetFont()) end
        side:SetText("Ag")
        local lh = side:GetTextHeight()
        local k = 0
        for n = 1, #words do                          -- as many words as fit on ONE line beside the letter
            side:SetText(table.concat(words, " ", 1, n))
            if side:GetTextHeight() > lh * 1.3 then break end
            k = n
        end
        side:SetText(table.concat(words, " ", 1, k))
        side:ClearAnchors(); side:SetAnchor(LEFT, field, RIGHT, gap, 0)
        local restLine = table.concat(words, " ", k + 1)
        local below = (restLine ~= "") and (restLine .. "\n" .. (after or "")) or (after or ""):gsub("^%s*\n", "")   -- no blank line under the box
        b:ClearAnchors(); b:SetAnchor(TOPLEFT, book, CENTER, left, y0 + PS + 8); b:SetWidth(w)
        b:SetText(below)
        return y0 + PS + 8 + b:GetTextHeight() <= bottom
    end
    local size = d.bodySize or 28
    while not fill(size) and d.bodyFont and size > 14 do size = size - 2 end
    side:SetHidden(false)
    return true
end

-- (Dec 8 2026, brass plate: "Maintenan / ce") the biggest title size, up to the chosen one, at which no word is
-- wider than the line (so none gets broken in the middle) and, when the paper has a printed title space, the
-- whole title fits its height. Widths come from the font itself (GetStringWidth), so no waiting a frame.
function HE.FitTitleSize(label, text, fontName, want, effect, width, maxH)
    local plain = tostring(text):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    for size = want, 16, -2 do
        label:SetFont(font(fontName, size, effect))
        local ok, lines, lineW = true, 1, 0
        local space = label:GetStringWidth(" ") or 0
        for para in (plain .. "\n"):gmatch("([^\n]*)\n") do
            if lineW > 0 then lines, lineW = lines + 1, 0 end
            for word in para:gmatch("%S+") do
                local ww = label:GetStringWidth(word) or 0
                if ww > width then ok = false; break end
                if lineW == 0 then lineW = ww
                elseif lineW + space + ww <= width then lineW = lineW + space + ww
                else lines, lineW = lines + 1, ww end
            end
            if not ok then break end
        end
        if ok and maxH then
            if lines * label:GetFontHeight() > maxH then ok = false end
        end
        if ok then return size end
    end
    return 16
end

-- d = { title, body, medium, page, tint, overlay, size, x, y, titleFont, titleSize, bodyFont, bodySize, ink, titleInk, effect, styleColor }
showOne = function(d)
    local r = LORE_READER
    local book = ZO_LoreReaderBookContainer
    hideIllum()
    for _, c in ipairs({ r.firstPage, r.secondPage, r.title, r.firstPage.body, r.secondPage.body }) do c:SetDrawLevel(5) end
    HE._ownShow = true
    r:Show(d.title, d.sheet and "" or d.body, d.medium or 1, true)   -- on a sheet we write the words ourselves
    HE._ownShow = false
    local title, bodies
    local pg = pageLayer()
    if d.page then
        r.mediumBg:SetAlpha(0)
        r.mediumBg:SetHidden(true)          -- hidden, not just clear: the game fades its alpha back in, which showed through see-through pages
        hideGameArt(ZO_LoreReader, 1)
        watchGameArt()
        pg:SetTexture(TEX .. d.page)
        local sc = d.pageScale or 1
        pg:SetDimensions((WIDE[d.page] and 1024 or 640) * sc, 1024 * sc)
        pg:ClearAnchors()
        pg:SetAnchor(CENTER, book, CENTER, 0, d.pageY or 0)
        pg:SetColor(unpack(d.tint or { 1, 1, 1, 1 }))
        pg:SetHidden(false)
        local t, b = ownText()
        -- start from the game's own look for this style, then apply ours below
        t:SetFont(r.title:GetFont())
        b:SetFont(r.firstPage.body:GetFont())
        -- 1.2.4: take the game's ink colour but never its see-through-ness. The game fades its own page text in,
        -- and on our pages it hides that text, so the first read of a session could copy a colour that was still
        -- invisible: text gone until a change of paper redrew the page (GusThermopyle, Dec 12-13 2026, Rolled
        -- parchment, worn with the paper's own ink, which has no ink of its own to cover it up).
        local tr, tg, tb, ta = r.title:GetColor()
        local br, bg, bb, ba = r.firstPage.body:GetColor()
        t:SetColor(tr, tg, tb, 1); t:SetAlpha(1)
        b:SetColor(br, bg, bb, 1); b:SetAlpha(1)
        if HE.sv and HE.sv.fitDebug then
            d_(string.format("|c9fd6ff[Ephemera]|r game ink on open: title alpha %.2f, body alpha %.2f (now forced to 1)", ta or -1, ba or -1))
        end
        local left, right, top = d.textLeft or BOX.left, d.textRight or BOX.right, d.textTop or BOX.top
        local w = right - left
        t:ClearAnchors()
        local TB = d.titleBox
        if TB then   -- the paper's own printed title space: the title sits in it, the writing starts below the line
            t:SetAnchor(CENTER, book, CENTER, (TB.left + TB.right) / 2, (TB.top + TB.bottom) / 2)
            t:SetWidth(TB.right - TB.left)
        else
            t:SetAnchor(TOP, book, CENTER, (left + right) / 2, top)
            t:SetWidth(w)
        end
        t:SetText(d.title or "")
        b:ClearAnchors()
        if (d.title or "") == "" or TB then
            b:SetAnchor(TOPLEFT, book, CENTER, left, top)
        else
            b:SetAnchor(TOPLEFT, t, BOTTOMLEFT, 0, 18)
        end
        b:SetWidth(w)
        b:SetText(d.body or "")
        t:SetHidden((d.title or "") == "")
        b:SetHidden(false)
        r.firstPage:SetHidden(true)
        r.secondPage:SetHidden(true)
        title, bodies = t, { b }
    elseif d.sheet then
        -- the game's own paper picture, with our text on it
        stopWatching()
        restoreGameArt()
        r.mediumBg:SetAlpha(1)
        r.mediumBg:SetHidden(false)
        pg:SetHidden(true)
        local t, b = ownText()
        t:SetFont(r.title:GetFont())
        b:SetFont(r.firstPage.body:GetFont())
        local tr, tg, tb = r.title:GetColor()           -- 1.2.4: the game's ink, never its fade (see above)
        local br, bg, bb = r.firstPage.body:GetColor()
        t:SetColor(tr, tg, tb, 1); t:SetAlpha(1)
        b:SetColor(br, bg, bb, 1); b:SetAlpha(1)
        local left, right, top = d.textLeft, d.textRight, d.textTop
        local w = right - left
        t:ClearAnchors()
        t:SetAnchor(TOP, book, CENTER, (left + right) / 2, top)
        t:SetWidth(w)
        t:SetText(d.title or "")
        b:ClearAnchors()
        if (d.title or "") == "" then
            b:SetAnchor(TOPLEFT, book, CENTER, left, top)
        else
            b:SetAnchor(TOPLEFT, t, BOTTOMLEFT, 0, 18)
        end
        b:SetWidth(w)
        b:SetText(d.body or "")
        t:SetHidden((d.title or "") == "")
        b:SetHidden(false)
        r.title:SetHidden(true)
        r.firstPage:SetHidden(true)
        r.secondPage:SetHidden(true)
        title, bodies = t, { b }
    else
        stopWatching()
        restoreGameArt()
        r.mediumBg:SetAlpha(1)
        r.mediumBg:SetHidden(false)
        pg:SetHidden(true)
        hideOwn()
        title, bodies = r.title, { r.firstPage.body, r.secondPage.body }
    end
    r.mediumBg:SetColor(unpack(d.tint or { 1, 1, 1, 1 }))
    -- the overlays: d.overlay (first) and d.overlay2 (stacked on top)
    local function showOverlay(u, o)
        if not o then u:SetHidden(true) return end
        u:SetTexture(TEX .. o.tex)
        u:SetDimensions(o.w or 440, o.h or 440)
        u:ClearAnchors()
        u:SetAnchor(CENTER, book, CENTER, o.x or 0, o.y or 0)
        u:SetHidden(false)
        -- whole-page overlays on the game's own paper styles (Scrap, Old journal, ...): fit them to the game's
        -- paper picture, read from the reader itself, so drips hang from its top edge (user, Dec 6 18:16)
        if o.full and not d.page then
            local function fitToGamePaper()
                local bg = r.mediumBg
                local l, t, rr, b = bg:GetLeft(), bg:GetTop(), bg:GetRight(), bg:GetBottom()
                local bl, bt, br, bb = book:GetLeft(), book:GetTop(), book:GetRight(), book:GetBottom()
                if not l or rr - l < 50 or b - t < 50 then return end
                local M = HE.GAME_PAPER_INSET[d.medium or 0] or { 0, 0, 0, 0 }   -- the paper inside the game's picture
                local w, h = rr - l, b - t
                l, rr, t, b = l + M[1] * w, rr - M[3] * w, t + M[2] * h, b - M[4] * h
                u:SetDimensions(rr - l, b - t)
                u:ClearAnchors()
                u:SetAnchor(CENTER, book, CENTER, (l + rr) / 2 - (bl + br) / 2, (t + b) / 2 - (bt + bb) / 2)
                if HE.sv and HE.sv.fitDebug then
                    d_(string.format("|c9fd6ff[Ephemera]|r game paper (medium %s): %.0f x %.0f at %.0f,%.0f from the book's centre",
                        tostring(d.medium), rr - l, b - t, (l + rr) / 2 - (bl + br) / 2, (t + b) / 2 - (bt + bb) / 2))
                end
            end
            fitToGamePaper()
            zo_callLater(fitToGamePaper, 80)                       -- again once the reader has laid itself out
        end
    end
    showOverlay(under(), d.overlay and { tex = d.overlay, w = d.overlayW or d.size, h = d.overlayH or d.size, x = d.x, y = d.y, full = d.overlayFull })
    showOverlay(under2(), d.overlay2)
    local sl = sealLayer()
    if d.seal then
        local c = CORNERS[d.sealCorner or "topright"] or CORNERS.topright
        local size = d.sealSize or 130
        sl:SetTexture(TEX .. d.seal)
        sl:SetDimensions(size, size)
        sl:SetTextureRotation(d.sealTilt or 0)
        sl:ClearAnchors()
        sl:SetAnchor(CENTER, book, CENTER, d.sealX or c[1], d.sealY or c[2])
        sl:SetHidden(false)
    else
        sl:SetHidden(true)
    end
    -- an emblem pressed into the wax: a pale lower-right edge, then the emblem in darker wax on top
    if not HE._emblem then
        HE._emblemLit = WINDOW_MANAGER:CreateControl("HousersEphemeraEmblemLit", book, CT_TEXTURE)
        HE._emblemLit:SetDrawLevel(5)
        HE._emblem = WINDOW_MANAGER:CreateControl("HousersEphemeraEmblem", book, CT_TEXTURE)
        HE._emblem:SetDrawLevel(6)
    end
    local path = d.seal and d.sealEmblem and HE.EMBLEMS and HE.EMBLEMS[d.sealEmblem] and HE.EMBLEMS[d.sealEmblem]()
    if path then
        local c = CORNERS[d.sealCorner or "topright"] or CORNERS.topright
        local size = d.sealSize or 130
        local es = zo_round(size * 0.33)
        local x, y = d.sealX or c[1], (d.sealY or c[2]) - size * 0.02
        local w = d.sealWax or { 0.5, 0.5, 0.5 }
        for _, t in ipairs({ HE._emblemLit, HE._emblem }) do
            t:SetTexture(path); t:SetDimensions(es, es); t:ClearAnchors()
            t:SetDesaturation(1)
            t:SetHidden(false)
        end
        HE._emblemLit:SetAnchor(CENTER, book, CENTER, x + 1.5, y + 1.5)
        HE._emblemLit:SetColor(math.min(1, w[1] * 1.6 + 0.15), math.min(1, w[2] * 1.6 + 0.15), math.min(1, w[3] * 1.6 + 0.15), 0.55)
        HE._emblem:SetAnchor(CENTER, book, CENTER, x, y)
        local glow = d.sealEmblemGlow
        for _, t in ipairs({ HE._emblemLit, HE._emblem }) do
            t:SetBlendMode(glow and TEX_BLEND_MODE_ADD or TEX_BLEND_MODE_ALPHA)
            t:SetHandler("OnUpdate", nil)
        end
        if glow then              -- e.g. the Mages Guild eye: arcane light with a soft halo, slowly pulsing
            HE._emblemLit:SetDimensions(es * 1.35, es * 1.35)
            HE._emblemLit:ClearAnchors(); HE._emblemLit:SetAnchor(CENTER, book, CENTER, x, y)
            HE._emblem:SetColor(glow[1], glow[2], glow[3], 1)
            HE._emblemLit:SetHandler("OnUpdate", function(self)
                local a = 0.30 + 0.18 * math.sin(GetFrameTimeSeconds() * 2.2)
                self:SetColor(glow[1], glow[2], glow[3], a)
                HE._emblem:SetColor(glow[1], glow[2], glow[3], 0.80 + a * 0.4)
            end)
        elseif d.sealEmblemInk then   -- e.g. the Undaunted's silver on black wax
            local k, edge = d.sealEmblemInk, d.sealEmblemEdge
            if edge then HE._emblemLit:SetColor(edge[1], edge[2], edge[3], 0.6)   -- gold wax: a bright rim, a deep pressed emblem
            else HE._emblemLit:SetColor(0, 0, 0, 0.6) end
            HE._emblem:SetColor(k[1], k[2], k[3], 0.95)
        else
            HE._emblem:SetColor(w[1] * 0.45, w[2] * 0.45, w[3] * 0.45, 0.9)
        end
    else
        HE._emblem:SetHidden(true); HE._emblemLit:SetHidden(true)
    end
    if d.titleFont then
        local size = d.titleSize or 40
        if (d.page or d.sheet) and (d.title or "") ~= "" then
            local TB = d.titleBox
            local w = TB and (TB.right - TB.left) or ((d.textRight or BOX.right) - (d.textLeft or BOX.left))
            size = HE.FitTitleSize(title, d.title, d.titleFont, size, d.effect, w, TB and (TB.bottom - TB.top) or nil)
        end
        title:SetFont(font(d.titleFont, size, d.effect))
    end
    if d.bodyFont then
        for _, c in ipairs(bodies) do c:SetFont(font(d.bodyFont, d.bodySize or 28, d.effect)) end
        if HE.sv and HE.sv.fitDebug then
            d_(string.format("|c9fd6ff[Ephemera]|r %s: body font %s at size %s (title %s)", d.page and "our page" or ("game paper, medium " .. tostring(d.medium)),
                tostring(d.bodyFont), tostring(d.bodySize), tostring(d.titleSize)))
        end
    end
    if d.ink then
        for _, c in ipairs(bodies) do c:SetColor(unpack(d.ink)) end
        title:SetColor(unpack(d.titleInk or d.ink))
    elseif d.titleInk then
        title:SetColor(unpack(d.titleInk))
    end
    if d.styleColor then
        title:SetStyleColor(unpack(d.styleColor))
        for _, c in ipairs(bodies) do c:SetStyleColor(unpack(d.styleColor)) end
    end
    -- on the game's own book styles the reader splits the text across its pages using ITS font, before we
    -- swap in ours; with a bigger font a line fell into the gap between the pages (text ran off the edge).
    -- So once our font is on, ask the reader to lay the pages out again (Dec 6 2026).
    if not d.page and not d.sheet and (d.bodyFont or d.titleFont) then
        r:LayoutText()
    end
    -- on our own pages, shrink the text until it fits above the page's bottom edge
    -- (notices with tear-away tabs stop above the tabs; other pages near the bottom of the paper)
    if d.page and d.illum and (HE._pageIndex or 1) == 1 and layoutIllum(d, title, bodies[1]) then
        -- laid out (and shrunk to fit) by layoutIllum
    elseif (d.page or d.sheet) and d.bodyFont then
        hideIllum()
        local top = d.textTop or BOX.top
        local bottom = d.textBottom or 400
        local titleH = ((d.title or "") ~= "" and not d.titleBox) and (title:GetTextHeight() + 18) or 0
        local avail = bottom - top - titleH
        local want = d.bodySize or 28
        local b = bodies[1]
        -- Find the biggest size (up to the chosen one) that fits. The game only re-measures a label's text on
        -- the next frame after its font changes, so measuring right after SetFont gave stale heights and the
        -- writer's Text size seemed to do nothing (user, Dec 6 16:47 and 17:09). So: try a size, look at it
        -- on the next frame, and home in (a few frames, while the page fades in).
        HE._fitToken = (HE._fitToken or 0) + 1
        local token = HE._fitToken
        local lo, hi, test = 14, want, want
        b:SetFont(font(d.bodyFont, test, d.effect))
        local frames, waited, lastH = 0, 0, nil
        b:SetHandler("OnUpdate", function(self)
            frames = frames + 1
            if HE._fitToken ~= token or self:IsHidden() or frames > 120 then self:SetHandler("OnUpdate", nil); return end
            -- only judge a size once its measured height has held steady for two frames in a row (a single
            -- early read could be stale and shrank Largest below Smallest: user's report, Dec 6 18:27)
            waited = waited + 1
            local h = self:GetTextHeight()
            if waited < 3 or h ~= lastH then lastH = h; return end
            waited, lastH = 0, nil
            local tH = ((d.title or "") ~= "" and not d.titleBox) and (title:GetTextHeight() + 18) or 0
            local fits = h <= (bottom - top - tH)
            if fits then lo = test else hi = test - 1 end
            if lo >= hi then
                self:SetHandler("OnUpdate", nil)
                self:SetFont(font(d.bodyFont, math.max(lo, 14), d.effect))
                if HE.sv and HE.sv.fitDebug then
                    d_("|c9fd6ff[Ephemera]|r text size: chose " .. tostring(want) .. ", fits at " .. tostring(lo) .. " (room " .. tostring(bottom - top - tH) .. ")")
                end
                -- even the smallest size doesn't fit: say so (only to the writer, in Preview), instead of letting
                -- the words spill off the paper unnoticed (Wanted poster, Dec 8 2026)
                local room = bottom - top - tH
                zo_callLater(function()
                    if HE._fitToken == token and d.isPreview and not self:IsHidden() and self:GetTextHeight() > room + 4 then
                        d_("|c9fd6ff[Ephemera]|r |cd0a050Too much writing for this paper: it spills off the page.|r " ..
                            "Shorten it, split it into pages with a line of just ---, or pick a roomier paper.")
                    end
                end, 120)
                return
            end
            test = math.ceil((lo + hi) / 2)
            self:SetFont(font(d.bodyFont, test, d.effect))
        end)
    end
end


-- after any book closes, put everything back so the game's own books look normal
function HE.HookReader()
    ZO_PostHookHandler(ZO_LoreReader, "OnHide", function()
        if HE._turning then return end
        HE.Reset()
        if HE.OnReaderClosed then HE.OnReaderClosed() end   -- e.g. the page editor comes back after a Preview
    end)
end
