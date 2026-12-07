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
local TRACK = { 0, 0, 0, 0.75 }

local control, fill = nil, nil
local shown = nil       -- what the bar shows, for /gsl status and the tests: { fraction }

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
    return true
end

local function Hide()
    shown = nil
    if control then
        control:SetHidden(true)
    end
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
    local width = GuiRoot:GetWidth()
    fill:SetColor(unpack(FILL))
    fill:SetDimensions(math.floor(width * progress.shown), BAR_HEIGHT)
    control:SetHidden(false)
    if not shown then
        LogPlace()
    end
    shown = { fraction = progress.fraction }
end

---@return table|nil what the bar shows: { fraction (nil: a scan with no size to go by) }; nil while it is hidden
function Progress.Shown()
    return shown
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
