-- Fury's Quality of Life - Move my windows (2026.12.12.09, shared through LibFury since 2026.12.12.28)
-- Albert: "a global switch that shows all the QoL windows at once so you can adjust against each
-- other, they should pop up right away and when you hit escape you should leave the move interface
-- and go back to the settings".
-- One mode for every window Quality of Life puts on the game screen. It replaces the separate Move
-- switches: QOL.StartMoving() closes the settings, opens the game screen with the mouse cursor
-- ("hudui", the game's own cursor mode) and unlocks every window that is turned on. A banner on top
-- has Done. Done, Esc or the cursor key go back to the game screen without the cursor; then
-- everything locks and the settings you came from open again. Opening another menu instead
-- (inventory, map...) only locks them.
-- The old saved fields (barMove, groupMove...) still drive each window; they are only ever on while
-- this mode runs, and are turned off at every load.
-- 2026.12.14.16 (Albert: Esc hid only the game boxes, took the cursor and left his own windows
-- unlocked): one Esc (or the cursor key) now ends the whole screen and opens the settings again.
-- 2026.12.14.17: it also opens with the cursor every time. Both fixes are in LibFury
-- 2026.12.14.03, which this build needs.

local QOL = FurysQualityOfLife

-- saved field = the refresh that shows its window unlocked or locked
local PIECES = {
    { "barMove", "RefreshActionBars" },
    { "groupMove", "RefreshGroupFrames" },
    { "companionMove", "RefreshGroupFrames" },
    { "resMove", "RefreshResourceBars" },
    { "panelMove", "RefreshSidePanel" },
    { "stackMove", "RefreshStacks" },
    { "logMarkerMove", "RefreshCombatLog" },
    { "surveysMove", "RefreshSurveys" },
    { "quickMove", "RefreshQuickPicker" },   -- 2026.12.14.10
    { "bossMove", "RefreshBossTimer" },      -- 2026.12.14.10
}
QOL.MOVE_KEYS = {}
for i, piece in ipairs(PIECES) do QOL.MOVE_KEYS[i] = piece[1] end

-- Reset places: the saved places, back to where they first were (nil = the window's own default spot)
local PLACES = { "barX", "barY", "groupX", "groupY", "companionX", "companionY", "resX", "resY",
                 "panelX", "panelY", "stackX", "stackY", "logMarkerX", "logMarkerY", "surveysX", "surveysY",
                 "quickX", "quickY", "bossX", "bossY" }

local function RefreshAll()
    local done = {}
    for _, piece in ipairs(PIECES) do
        local name = piece[2]
        if not done[name] then
            done[name] = true
            QOL[name]()
        end
    end
end

local function SetAll(on)
    local sv = QOL.SV()
    for _, key in ipairs(QOL.MOVE_KEYS) do sv[key] = on end
    RefreshAll()
    QOL.MoveGameWindows(on)   -- 2026.12.12.28: the game's prompts, revive bar and death panel
end

-- 2026.12.12.28: the move screen itself lives in LibFury now and is shared by every Fury addon
-- (Tank Tools, Guild Toolset, Command Center...), so all their windows unlock at once. Quality of
-- Life hands over its windows here, once at load.
function QOL.RegisterMover()
    QOL.Theme.AddMover(SetAll)
end

function QOL.StartMoving()
    -- 2026.12.12.30: a second /qol move ends the screen (as Done does)
    if QOL.Theme.IsMoving() then QOL.Theme.StopMoving() return end
    -- "page" (the game's settings page) or "window" (the /qol main window)
    local from = (QOL.settingsWindow and QOL.settingsWindow:IsShown()) and "window" or "page"
    if QOL.settingsWindow then QOL.settingsWindow:Hide() end
    QOL.Theme.StartMoving(function()
        if from == "window" then QOL.settingsWindow:Show() else QOL.OpenSettings() end
    end)
end

function QOL.IsMoving()
    return QOL.Theme.IsMoving()
end

-- Puts every window back where it first was (asked first: it can't be undone).
function QOL.ResetPlaces()
    QOL.Theme.Confirm("Reset places",
        "Put every Quality of Life window (action bar, group frames, companions, resource bars, side panel, stack tracker, LOG marker, survey list, quickslot picker, boss timer) back where it first was, and the game's prompts, revive bar and death panel back where the game had them?",
        "Reset", function()
            local sv = QOL.SV()
            for _, key in ipairs(PLACES) do sv[key] = QOL.defaults[key] end
            RefreshAll()
            QOL.ResetGameWindows()
        end)
end
