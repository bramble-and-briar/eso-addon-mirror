-- Houser's Ephemera: your collection of found papers, and your collector's rank.
-- One row per home where you've found papers ("2 of 5 found"); open a home to see its papers,
-- found ones by title (click to reread anywhere), missing ones greyed out.
local HE = HousersEphemera
local C = {}
HE.Collection = C

local function say(msg) d("|c9fd6ff[Ephemera]|r " .. msg) end

-- Ranks climb with the number of homes where you've found at least one paper.
-- Archivist also asks for 10 homes collected in full.
C.RANKS = {
    { name = "Snoop",       homes = 1 },
    { name = "Gleaner",     homes = 5 },
    { name = "Collector",   homes = 15 },
    { name = "Ephemerist",  homes = 30 },
    { name = "Antiquarian", homes = 50 },
    { name = "Archivist",   homes = 75, complete = 10 },
}

local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end

-- How many papers a home has, for "2 of 5 found": the ones there now, plus any you found that have since been taken
-- away (1.3.1: those used to be left out, so a home could say "2 of 1 found"). 0 = not known.
local function totalFor(key, found)
    local seen = HE.sv.seen[key]
    local total = count(seen)
    if total == 0 then return 0 end
    for n in pairs(found) do if not seen[n] then total = total + 1 end end
    return total
end

function C.Stats()
    local homes, papers, complete = 0, 0, 0
    for key, found in pairs(HE.sv.found) do
        local n = count(found)
        if n > 0 then
            homes, papers = homes + 1, papers + n
            local total = totalFor(key, found)
            if total > 0 and n >= total then complete = complete + 1 end
        end
    end
    return homes, papers, complete
end

-- returns the rank index (0 = no rank yet), plus the stats
function C.Rank()
    local homes, papers, complete = C.Stats()
    local r = 0
    for i, rank in ipairs(C.RANKS) do
        if homes >= rank.homes and complete >= (rank.complete or 0) then r = i end
    end
    return r, homes, papers, complete
end

function C.CheckRankUp(before)
    local now = C.Rank()
    if before and now > before then
        local name = C.RANKS[now].name
        say(string.format("|cffd27f%s|r You are now %s %s of ephemera!", "\226\156\166", (name:match("^[AEIOU]") and "an" or "a"), name))
        PlaySound(SOUNDS.ACHIEVEMENT_AWARDED)
    end
end

local function homeName(key)
    local owner, house = key:match("^(.-)/(%d+)$")
    local id = tonumber(house) and GetCollectibleIdForHouse(tonumber(house))
    local name = id and id ~= 0 and GetCollectibleName(id)
    name = (name and name ~= "") and zo_strformat("<<1>>", name) or ("home " .. tostring(house))
    return name, owner
end

---------------------------------------------------------------- window
local ROWS, ROW_H = 12, 34
local win, rows = nil, {}
local view = { mode = "homes", page = 1, key = nil }

local function rankLine()
    local r, homes, papers, complete = C.Rank()
    local name = r > 0 and C.RANKS[r].name or "Not yet ranked"
    local nextRank = C.RANKS[r + 1]
    local nextText = ""
    if nextRank then
        nextText = string.format("\n|c999999Next rank: %s at %d homes%s|r", nextRank.name, nextRank.homes,
            nextRank.complete and string.format(" (%d complete)", nextRank.complete) or "")
    end
    return string.format("|cffd27f%s|r   %d home%s  \194\183  %d paper%s found  \194\183  %d home%s complete%s", name,
        homes, homes == 1 and "" or "s", papers, papers == 1 and "" or "s", complete, complete == 1 and "" or "s", nextText)
end

local refresh

local function homesList()
    local list = {}
    for key, found in pairs(HE.sv.found) do
        local n = count(found)
        if n > 0 then
            local name, owner = homeName(key)
            local last = 0
            for _, f in pairs(found) do last = math.max(last, f.t or 0) end
            list[#list + 1] = { key = key, name = name, owner = owner, found = n, total = totalFor(key, found), last = last }
        end
    end
    table.sort(list, function(a, b) return a.last > b.last end)       -- most recently found first
    return list
end

local function papersList(key)
    local found, seen = HE.sv.found[key] or {}, HE.sv.seen[key] or {}
    local maxN = 0
    for n in pairs(found) do maxN = math.max(maxN, n) end
    for n in pairs(seen) do maxN = math.max(maxN, n) end
    local list = {}
    for n = 1, maxN do
        if found[n] then list[#list + 1] = { n = n, found = found[n] }
        elseif seen[n] then list[#list + 1] = { n = n } end
    end
    return list
end

local function reread(entry)
    if not entry or not entry.spec then say("This paper was found before copies were kept. Visit its home and read it once more.") return end
    C.previewing = true
    win:SetHidden(true)
    HE.Show(HE.Compose(entry.spec))
end

-- the reader calls this when any book closes (shared with the editor's Preview)
local editorClosed = HE.OnReaderClosed
function HE.OnReaderClosed()
    if editorClosed then editorClosed() end
    if C.previewing then
        C.previewing = false
        zo_callLater(function() if win then win:SetHidden(false); SetGameCameraUIMode(true) end end, 150)
    end
end

refresh = function()
    win.rank:SetText(rankLine())
    local items
    if view.mode == "homes" then
        items = homesList()
        win.heading:SetText(#items == 0 and "No papers found yet. Visit homes and look for glowing papers!" or "Homes where you've found papers")
        win.back:SetHidden(true)
    else
        items = papersList(view.key)
        local name, owner = homeName(view.key)
        win.heading:SetText(string.format("%s's %s", owner, name))
        win.back:SetHidden(false)
    end
    local pages = math.max(1, math.ceil(#items / ROWS))
    view.page = math.max(1, math.min(view.page, pages))
    win.pageLabel:SetText(pages > 1 and string.format("Page %d of %d", view.page, pages) or "")
    win.prev:SetHidden(pages < 2); win.next:SetHidden(pages < 2)
    for i = 1, ROWS do
        local item, row = items[(view.page - 1) * ROWS + i], rows[i]
        row.item = item
        if not item then
            row:SetHidden(true)
        else
            row:SetHidden(false)
            if view.mode == "homes" then
                local done = item.total > 0 and item.found >= item.total
                row.left:SetText(string.format("%s  |c999999%s|r", item.name, item.owner))
                row.right:SetText(item.total > 0 and string.format("%s%d of %d found|r", done and "|cffd27f" or "|cdddddd", item.found, item.total)
                    or string.format("%d found", item.found))
            elseif item.found then
                local t = item.found.title
                if not t or t == "" or t:find("[\128-\255]") and not t:find("[%a]") then t = "Untitled paper" end
                row.left:SetText(string.format("%d.  %s", item.n, t))
                row.right:SetText("|c9fd6ffRead|r")
            else
                row.left:SetText(string.format("|c777777%d.  \226\128\148 not yet found \226\128\148|r", item.n))
                row.right:SetText("")
            end
        end
    end
end

local function onRowClicked(row)
    local item = row.item
    if not item then return end
    if view.mode == "homes" then view.mode, view.key, view.page = "home", item.key, 1; refresh()
    elseif item.found then reread(item.found) end
end

local function build()
    win = WINDOW_MANAGER:CreateTopLevelWindow("HousersEphemeraCollection")
    win:SetDimensions(640, 660)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    win:SetMovable(true); win:SetMouseEnabled(true); win:SetClampedToScreen(true); win:SetHidden(true)
    local bg = WINDOW_MANAGER:CreateControlFromVirtual("HousersEphemeraCollectionBG", win, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(win)
    local title = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    title:SetFont("ZoFontWinH2"); title:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 14); title:SetText("Your Ephemera")
    win.rank = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    win.rank:SetFont("ZoFontGame"); win.rank:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 52); win.rank:SetWidth(600)
    win.heading = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    win.heading:SetFont("ZoFontWinH4"); win.heading:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 108); win.heading:SetWidth(600)
    for i = 1, ROWS do
        local row = WINDOW_MANAGER:CreateControl("HousersEphemeraColRow" .. i, win, CT_CONTROL)
        row:SetDimensions(600, ROW_H - 2)
        row:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 140 + (i - 1) * ROW_H)
        row:SetMouseEnabled(true)
        local hl = WINDOW_MANAGER:CreateControl(nil, row, CT_BACKDROP)
        hl:SetAnchorFill(row); hl:SetCenterColor(1, 1, 1, 0.05); hl:SetEdgeColor(0, 0, 0, 0)
        row.hl = hl
        row.left = WINDOW_MANAGER:CreateControl(nil, row, CT_LABEL)
        row.left:SetFont("ZoFontGame"); row.left:SetAnchor(LEFT, row, LEFT, 8, 0); row.left:SetWidth(460)
        row.right = WINDOW_MANAGER:CreateControl(nil, row, CT_LABEL)
        row.right:SetFont("ZoFontGame"); row.right:SetAnchor(RIGHT, row, RIGHT, -8, 0)
        row:SetHandler("OnMouseEnter", function() hl:SetCenterColor(1, 0.85, 0.5, 0.15) end)
        row:SetHandler("OnMouseExit", function() hl:SetCenterColor(1, 1, 1, 0.05) end)
        row:SetHandler("OnMouseUp", function(_, button, upInside) if upInside then onRowClicked(row) end end)
        rows[i] = row
    end
    local function btn(name, text, x, w, fn)
        local b = WINDOW_MANAGER:CreateControlFromVirtual("HousersEphemeraCol" .. name, win, "ZO_DefaultButton")
        b:SetDimensions(w, 28); b:ClearAnchors(); b:SetAnchor(TOPLEFT, win, TOPLEFT, x, 612)
        b:SetText(text); b:SetHandler("OnClicked", fn)
        return b
    end
    win.back = btn("Back", "< Homes", 20, 120, function() view.mode, view.page = "homes", 1; refresh() end)
    win.prev = btn("Prev", "<", 200, 40, function() view.page = view.page - 1; refresh() end)
    win.pageLabel = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    win.pageLabel:SetFont("ZoFontGameSmall"); win.pageLabel:SetAnchor(TOPLEFT, win, TOPLEFT, 250, 618)
    win.next = btn("Next", ">", 350, 40, function() view.page = view.page + 1; refresh() end)
    btn("Close", "Close", 500, 120, function() C.Close() end)
end

function C.Open()
    if not win then build() end
    view.mode, view.page = "homes", 1
    refresh()
    win:SetHidden(false)
    SetGameCameraUIMode(true)
end

function C.Close()
    if win then win:SetHidden(true) end
    HE.CursorOff()
end

function C.Toggle() if win and not win:IsHidden() then C.Close() else C.Open() end end

-- open straight to one home's papers (used by tests, and later by Houser's Compendium)
function C.OpenHome(key)
    if not win then build() end
    view.mode, view.key, view.page = "home", key, 1
    refresh()
    win:SetHidden(false)
    SetGameCameraUIMode(true)
end
