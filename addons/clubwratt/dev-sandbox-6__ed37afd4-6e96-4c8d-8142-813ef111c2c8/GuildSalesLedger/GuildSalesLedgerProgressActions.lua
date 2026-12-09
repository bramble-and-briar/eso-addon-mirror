-- GuildSalesLedgerProgressActions.lua: a bar along the top edge of the screen while a trader is scanned.
--
-- The user, 2026-12-05: "it would be nice if you could display a progress bar while a scan is
-- happening, based on the last number of listings that that guild trader had ... the progress bar
-- should be at the very edge of the screen".
--
-- A control of its own, over whatever screen is up (the trader's, the Market table over it), so
-- it takes no room from either: a dark track the width of the screen and a gold fill as far as
-- the scan is. How far is ScanActions' to say (ScanUtils.Estimate: the listings read against
-- what the store held when it was last read whole). A trader never read whole has no size to go
-- by: the fill is the same gold and grows with every page along a curve that never fills
-- (ScanUtils.Creep, against the median size of the scans kept whole). Through 0.31.0 such a
-- scan showed a faint fill the whole width, which never moved; the user, 2026-12-06: "the
-- progress bar is literally not even working right now. I can see the numbers updating, but the
-- progress bar somehow got removed or broken. It's also a random brown-yellow color instead of
-- the gold color that it's always been. Maybe that's just the background." (It was the fill,
-- see-through over the black track.)
-- The fill is split (the owner, 2026-12-07: "The bar will ultimately be split: it'll fill up green
-- for a while, and then it will keep filling up gold"): a scan reads the store newest first, and
-- the part of the fill over the listings new since the trader's last scan kept is green, laid over
-- the gold from the left (Scan.Progress' green); the gold goes on from the first listing seen before.
-- The words (how many of how many, the time left) are in the trader's empty results list (and,
-- through 0.31.0, in the Market table's "Scanning" line, which went with the Market's other
-- lines in 0.31.1: TableActions, RefreshStatus).
--
-- From the game's source; not seen on a console. The user saw no bar from 0.19.0 on
-- (2026-12-05, 2026-12-06) and no error was logged: it was never made (Ensure, below), which
-- his log showed by holding a scan and no "the bar is up" line. Made from 0.28.0. Where the
-- display cuts its edge off (a TV's overscan; the game keeps its own gamepad screens
-- ZO_GAMEPAD_SAFE_ZONE_INSET_Y = 54 from the top), the bar is cut with it: the Market table
-- has a bar of its own under its header (TableActions). Each scan's first showing logs where
-- this one stands, to tell a bar cut off from one not drawn.
local GSL = GuildSalesLedger

local Progress = {}

local BAR_HEIGHT = 10
local FILL = { 1, 0.84, 0.25, 1 }           -- the gold of a deal
local NEW = { 0.3, 0.85, 0.35, 1 }          -- the green of the new listings
local TRACK = { 0, 0, 0, 0.75 }

-- The add-on's background work (gsl-busy-bar; James, 2026-12-07: "I'm thinking that if a build is
-- happening in the background, it would be good to know on the very top edge of the screen ... I
-- think it would be good, when we're just walking around, to have it on the UI"). The same bar shows
-- the job at the head of the queue (QueryActions; Progress.FollowJobs, once a frame while it runs):
-- * once the queue has run BUSY_AFTER_MS with none of what follows in the way, counted afresh after
--   each (so work that ends within a second never shows it, nor work that ends just after the
--   Market closes), and up from one job to the next while the queue runs;
-- * where no scan runs (a scan's bar is the scan's, green and gold, as it is) and none of the
--   add-on's screens (the ledger's, the Market's) nor a trader's screen is up: it is the bar seen
--   while walking around, and the Market has its own;
-- * blue, the Market's own bar's colour while its price list builds (TableActions' "blue" accent:
--   the game's superior item quality), so it reads apart from a scan's green and gold;
-- * as far as the job says it is (Query.Progress: the price list's building does), else creeping
--   on as a scan of a store with no size does (ScanUtils.Creep, here over BUSY_CREEP_S seconds);
-- * a small plain label under its right end: the job's own word (`busy`: "Building prices",
--   "Updating prices") or BUSY_WORD, and how far where the job says it ("Building prices 42%").
-- Gone once the queue stands empty. Nothing is made per frame: the label's text only where its
-- word or its percent changed, and the one table Progress.BusyShown hands out is filled in place.
local BUSY_AFTER_MS = 1000
local BUSY_CREEP_S = 10
local BUSY_WORD = "Working"
local LABEL_FONT = "ZoFontGamepad18"
local LABEL_COLOR = { 0.85, 0.85, 0.85, 1 }
local LABEL_INSET, LABEL_GAP = 12, 2    -- the label's right end from the bar's, its top below the bar's foot
-- A backdrop behind the label (gsl-edgebar; James, 2026-12-07: "the global progress bar, when I'm not at
-- a trader and I'm just walking around, could use a background, like a backdrop on it"; against a blue
-- sky the blue bar and its light words were hard to see). The bar has its dark track behind it; the
-- label had nothing. The backdrop is the track's own dark, a plain coloured texture as the track is,
-- around the label with room to spare (BACKDROP_PAD_X to its left, BACKDROP_PAD_Y below it), its top on
-- the bar's foot and its right end on the bar's: one dark shape, the bar with a tab under its right
-- end. It shows and hides with the label (ShowLabel), so a scan's bar, which has no label, is as it was.
-- With it, a strip of the same dark STRIP_HEIGHT deep the bar's whole width under its foot (the edgebar
-- review: James asked for a backdrop on the bar itself; the track lies exactly under the fill, so the
-- blue met the sky along its whole lower edge): the busy bar has a dark edge wherever it reaches, the
-- strip and the label's patch one shape. Shown and hidden with the label too.
local BACKDROP_PAD_X, BACKDROP_PAD_Y = 12, 4
local STRIP_HEIGHT = 4

local control, fill, new = nil, nil, nil
local label = nil       -- the busy bar's words, under its right end
local backdrop = nil    -- the dark behind them
local strip = nil       -- the dark under the busy bar's whole width
local shown = nil       -- what the bar shows, for /gsl status and the tests: { fraction, green }
local busy = nil        -- what the bar shows for the jobs: busyShown while it does, else nil
local busyShown = { fraction = nil, text = nil }
local freeSinceMs = nil -- since when the queue has run with no scan and no screen up (BUSY_AFTER_MS); nil while it has not
local busyWord, busyPercent, busyText = nil, nil, nil   -- the label's text as last set, and what it was made of
local blue = nil        -- { r, g, b, a }, asked of the game once

---Where the bar stands, for the log: once a scan, at its first showing.
local function LogPlace()
    local function Number(object, method)
        local ok, value = pcall(function() return object[method](object) end)
        return ok and type(value) == "number" and string.format("%.0f", value) or "?"
    end
    local ok, hidden = pcall(function() return control:IsControlHidden() end)
    GSL.Log("progress: the bar is up: screen %s x %s, the bar from %s,%s to %s,%s, its fill %s wide, hidden to the eye: %s",
        Number(GuiRoot, "GetWidth"), Number(GuiRoot, "GetHeight"), Number(control, "GetLeft"), Number(control, "GetTop"),
        Number(control, "GetRight"), Number(control, "GetBottom"), Number(fill, "GetWidth"), ok and tostring(hidden) or "?")
end

---@return boolean the bar's controls are there
local function Ensure()
    if control then
        return true
    end
    -- (The window manager is userdata, not a table: a guard on its type turned every scan away
    -- here from 0.19.0 to 0.27.0, so the bar was never made on a console. The user saw none, and
    -- his log of 2026-12-05 holds a whole scan and no "the bar is up" line.)
    local windows, root = rawget(_G, "WINDOW_MANAGER"), rawget(_G, "GuiRoot")
    if not windows or not root then
        return false
    end
    control = windows:CreateTopLevelWindow("GuildSalesLedger_ScanProgress")
    control:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 0)
    control:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, 0)
    control:SetHeight(BAR_HEIGHT)
    control:SetMouseEnabled(false)
    -- Over the gamepad screens: they draw on the layers below.
    control:SetDrawLayer(DL_OVERLAY)
    control:SetDrawTier(DT_HIGH)
    control:SetHidden(true)
    local track = windows:CreateControl("GuildSalesLedger_ScanProgressTrack", control, CT_TEXTURE)
    track:SetAnchorFill(control)
    track:SetColor(unpack(TRACK))
    fill = windows:CreateControl("GuildSalesLedger_ScanProgressFill", control, CT_TEXTURE)
    fill:SetAnchor(TOPLEFT, control, TOPLEFT, 0, 0)
    fill:SetDimensions(0, BAR_HEIGHT)
    new = windows:CreateControl("GuildSalesLedger_ScanProgressNew", control, CT_TEXTURE)
    new:SetAnchor(TOPLEFT, control, TOPLEFT, 0, 0)
    new:SetDimensions(0, BAR_HEIGHT)
    new:SetColor(unpack(NEW))
    new:SetDrawLevel(2)     -- (over the gold fill, made before it)
    label = windows:CreateControl("GuildSalesLedger_ScanProgressLabel", control, CT_LABEL)
    label:SetAnchor(TOPRIGHT, control, BOTTOMRIGHT, -LABEL_INSET, LABEL_GAP)
    label:SetFont(LABEL_FONT)
    label:SetColor(unpack(LABEL_COLOR))
    label:SetDrawLevel(2)   -- (over its backdrop)
    label:SetHidden(true)
    -- (The label sizes itself to its words; the backdrop, held by the label's corners, follows them. Its top is the
    -- strip's foot, not the bar's: two see-through darks one over the other would draw a darker seam.)
    backdrop = windows:CreateControl("GuildSalesLedger_ScanProgressBackdrop", control, CT_TEXTURE)
    backdrop:SetAnchor(TOPLEFT, label, TOPLEFT, -BACKDROP_PAD_X, STRIP_HEIGHT - LABEL_GAP)
    backdrop:SetAnchor(BOTTOMRIGHT, label, BOTTOMRIGHT, LABEL_INSET, BACKDROP_PAD_Y)
    backdrop:SetColor(unpack(TRACK))
    backdrop:SetDrawLevel(1)
    backdrop:SetHidden(true)
    strip = windows:CreateControl("GuildSalesLedger_ScanProgressStrip", control, CT_TEXTURE)
    strip:SetAnchor(TOPLEFT, control, BOTTOMLEFT, 0, 0)
    strip:SetAnchor(TOPRIGHT, control, BOTTOMRIGHT, 0, 0)
    strip:SetHeight(STRIP_HEIGHT)
    strip:SetColor(unpack(TRACK))
    strip:SetDrawLevel(1)
    strip:SetHidden(true)
    return true
end

---The label and its backdrop (the patch behind it, the strip under the bar), shown or hidden together.
local function ShowLabel(on)
    label:SetHidden(not on)
    backdrop:SetHidden(not on)
    strip:SetHidden(not on)
end

local function Hide()
    shown, busy = nil, nil
    if control then
        control:SetHidden(true)
        ShowLabel(false)
    end
end

---The bar no longer shows the jobs: hidden, unless a scan has it.
local function HideBusy()
    if busy then
        busy = nil
        ShowLabel(false)
        if not shown then
            control:SetHidden(true)
        end
    end
end

---@return number r, number g, number b, number a the Market's bar's blue (TableActions' AccentColor("blue")), asked of the game once
local function Blue()
    if not blue then
        local TableUtils = GSL.TableUtils
        local stand = TableUtils.ACCENT_COLOR.blue
        local ok, r, g, b = pcall(GetInterfaceColor, INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS, TableUtils.ACCENT_QUALITY.blue)
        if ok and type(r) == "number" and type(g) == "number" and type(b) == "number" then
            blue = { r, g, b, 1 }
        else
            blue = { stand[1], stand[2], stand[3], 1 }
        end
    end
    return blue[1], blue[2], blue[3], blue[4]
end

---@return boolean one of the add-on's screens (the ledger's, the Market, at a trader too) or a trader's screen is up
local function ScreenUp()
    if GSL.Browse and GSL.Browse.IsShowing and GSL.Browse.IsShowing() then
        return true
    end
    local trader = rawget(_G, "TRADING_HOUSE_GAMEPAD_SCENE")
    return trader ~= nil and trader:IsShowing() == true
end

local function Update()
    local progress = GSL.Scan.Progress()
    -- (Not while the Market table is up: it has a bar of its own for the scan, under its header.
    -- The user, 2026-12-06: "the bar on the edge of the screen is kind of pointless because it
    -- already exists in the market pane". With the table closed over a scan still running, this
    -- is the one bar there is.)
    -- (Nor in the moment before it goes up over a scan just begun, 0.31.1: the user, 2026-12-06,
    -- "I see the one at the top of the page show and disappear". The scan's first page is read
    -- at the press and the Market is up a quarter of a second later; ScanActions says it is due.)
    local tableUp = GSL.Table and GSL.Table.IsShowing and GSL.Table.IsShowing()
    -- (The Scan progress bar, a switch through 0.37.3, is fixed on: the lean pass, 2026-12-07.)
    if not progress or tableUp or progress.marketDue or not Ensure() then
        Hide()
        return
    end
    -- (As far as the scan says it shows: its share of a store with a size, a creep with none.)
    if busy then
        busy = nil      -- (the bar is the scan's from here: Progress.FollowJobs leaves it to the scan)
        ShowLabel(false)
    end
    local width = GuiRoot:GetWidth()
    fill:SetColor(unpack(FILL))
    fill:SetDimensions(math.floor(width * progress.shown), BAR_HEIGHT)
    local green = progress.green or 0
    new:SetDimensions(math.floor(width * green), BAR_HEIGHT)
    new:SetHidden(green <= 0)
    control:SetHidden(false)
    if not shown then
        LogPlace()
    end
    shown = { fraction = progress.fraction, green = progress.green }
end

---@return table|nil what the bar shows: { fraction (nil: a scan with no size to go by), green (how far it is green) }; nil while it is hidden
function Progress.Shown()
    return shown
end

---@return table|nil what the bar shows for the add-on's background work: { fraction (nil: the job does not say, the bar creeps), text (its label) }; nil while it shows none
function Progress.BusyShown()
    return busy
end

---The bar as the queue of jobs stands now (above, BUSY_AFTER_MS): called by QueryActions once a
---frame while the queue runs, and once more as it stops.
function Progress.FollowJobs()
    local job = GSL.Query.Running()
    -- (A scan has the bar: Update. A screen up has its own, or none is wanted over it. A job marked
    -- `quiet` shows nothing: the kiosks' sweep, PlaceActions, a capture that changes nothing shown.)
    if not job or job.quiet or GSL.Scan.IsScanning() or ScreenUp() then
        freeSinceMs = nil
        HideBusy()
        return
    end
    local nowMs = GetGameTimeMilliseconds()
    freeSinceMs = freeSinceMs or nowMs
    if not busy and (nowMs - freeSinceMs < BUSY_AFTER_MS or not Ensure()) then
        return
    end
    local ranMs = job.startedMs and (nowMs - job.startedMs) or 0
    local fraction = type(job.fraction) == "number" and math.max(0, math.min(1, job.fraction)) or nil
    if not busy then
        fill:SetColor(Blue())
        new:SetHidden(true)
        ShowLabel(true)
        control:SetHidden(false)
        busy = busyShown
    end
    fill:SetDimensions(math.floor(GuiRoot:GetWidth() * (fraction or GSL.ScanUtils.Creep(ranMs / 1000, BUSY_CREEP_S))), BAR_HEIGHT)
    local word = type(job.busy) == "string" and job.busy or BUSY_WORD
    local percent = fraction and math.floor(fraction * 100) or false
    if word ~= busyWord or percent ~= busyPercent or not busyText then
        busyWord, busyPercent = word, percent
        busyText = percent and string.format("%s %d%%", word, percent) or word
        label:SetText(busyText)
    end
    busy.fraction, busy.text = fraction, busyText
end

---The bar as the scan and the screens stand now: for whoever changes what it hangs on between
---two pages (the Market table that was due over a scan and did not go up).
function Progress.Refresh()
    GSL.SafeCall("ProgressRefresh", Update)
end

---Follow the scans. Once, when the add-on is set up.
function Progress.Initialize()
    -- Whatever a scan says, the bar is as far as it is, and gone where none runs (Update): the
    -- scan's end says "replaced" and "changed" before its last word, "scanned", so an error
    -- between them does not leave the bar up over every screen (found in review, 2026-12-06:
    -- the bar is no part of any scene, and before 0.28.0 it was never made on a console).
    GSL.Scan.Listen(GSL.Guard("ProgressScan", function(event)
        if event == "scanned" then
            Hide()
        else
            Update()
        end
    end))
end

GSL.Progress = Progress

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("ProgressActions")
end
