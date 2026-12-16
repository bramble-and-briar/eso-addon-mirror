--[[
  The ring over an enemy's head, drawn by the game itself.

  The game can float a picture over whatever carries a target marker (SetFloatingMarkerInfo with the
  marker's pin type). It is in the 3D world, right over the head, and follows the enemy; no position is
  needed. So the picture is a ring with the seconds left, and gets replaced once a second.

  Seen in the live game (December 2026), also worth knowing:
    - only a new call changes the picture; RedirectTexture on it has no effect
    - the picture lies over the game's own marker symbol and doesn't replace it
    - the game draws it at about a third of its strength (measured in a screenshot). SetFloatingMarkerGlobalAlpha
      above 1 doesn't change that; with the pulse argument it swings between that and nearly solid.
      So the pictures have full colors on black, a wide ring and a big number. (A solid ring drawn by the
      addon where the compass says the enemy is was tried in 0.5.0: it wobbled too much.)
    - other addons had crashes with this function, mostly when two of them set the same pin type (all used
      MAP_PIN_TYPE_AGGRO, which is never touched here), often around /reloadui. So: one call per tick (a tenth
      of a second) for counting down, only when a picture really changes, and none around loading screens.
      A new or renewed taunt doesn't wait for its turn (R.Urgent, R.Flush), but there is never more than one
      call in a frame.
]]
local TB = TauntBars
local R = {}
TB.Ring = R

local DIR = "TauntBars/textures/"
local FULL = 15             -- seconds in a full ring
local QUIET = 3             -- seconds without calls after a loading screen
local ceil, floor = math.ceil, math.floor

-- The game can't color or fade the picture, so there is one for each color and second.
-- These are the colors; new ones need new pictures.
R.COLORS = {
    { 0.30, 0.85, 0.35, name = "Green" }, { 0.25, 0.62, 1.00, name = "Blue" }, { 1.00, 0.60, 0.15, name = "Orange" },
    { 0.75, 0.45, 1.00, name = "Purple" }, { 0.20, 0.85, 0.80, name = "Teal" }, { 0.95, 0.88, 0.30, name = "Yellow" },
    { 1.00, 0.50, 0.75, name = "Pink" }, { 0.65, 0.65, 0.65, name = "Grey" },
}

R.shown = {}                -- [marker] = picture and size the game has now; nil = never set
local turn = 0              -- marker that was served last
local quietUntil = math.huge

--------------------------------------------------------------------------------
-- pictures
--------------------------------------------------------------------------------
-- number of the color that comes closest
local nearest = setmetatable({}, { __mode = "k" })
function R.Nearest(c)
    local hit = nearest[c]
    if hit and hit[1] == c[1] and hit[2] == c[2] and hit[3] == c[3] then return hit.index end
    local best, bestDiff
    for i, p in ipairs(R.COLORS) do
        local diff = (p[1] - c[1]) ^ 2 + (p[2] - c[2]) ^ 2 + (p[3] - c[3]) ^ 2
        if not best or diff < bestDiff then best, bestDiff = i, diff end
    end
    nearest[c] = { c[1], c[2], c[3], index = best }
    return best
end

-- Preloading and rendering use the same paths.
local folder, paths = DIR .. "disc_100/", {}
local function Folder()
    return folder
end

-- the picture for so many seconds left; without seconds: the taunt ran out
function R.File(color, left, immune)
    local dir = Folder()
    if not left then return dir .. (immune and "immune.dds" or "lost.dds") end
    local step, warnAt = TB.sv.ringStep, TB.sv.warnAt
    local seconds = TB.Clamp(ceil(left / step - 0.01) * step, 1, FULL)
    local key = seconds <= warnAt and (seconds <= ceil(warnAt / 2) and "end" or "warn") or R.Nearest(color)
    local row = paths[key]
    if not row then row = {}; paths[key] = row end
    if not row[seconds] then
        local prefix = type(key) == "number" and string.format("c%02d", key) or key
        row[seconds] = string.format("%s%s_%02d.dds", dir, prefix, seconds)
    end
    return row[seconds]
end

-- Pictures are put on (all but) invisible dots, so that they are loaded before they are needed.
local dots, used = {}, 0
local loaded, loadedFrom, loadedWarn, loadedStep = {}
local function Load(file)
    if loaded[file] then return end
    loaded[file] = true
    used = used + 1
    local c = dots[used]
    if not c then
        c = WINDOW_MANAGER:CreateControl(nil, TauntBars_World, CT_TEXTURE)
        c:SetDimensions(1, 1)
        c:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 0, 0)
        c:SetAlpha(0.01)
        dots[used] = c
    end
    c:SetTexture(file)
end
local function LoadFor(u)
    local from, sv = Folder(), TB.sv
    if from ~= loadedFrom or loadedWarn ~= sv.warnAt or loadedStep ~= sv.ringStep then
        loaded, loadedFrom, used = {}, from, 0
        loadedWarn, loadedStep = sv.warnAt, sv.ringStep
    end
    local color = TB.ColorOf(u)
    local key = R.Nearest(color)
    if loaded[key] then return color end
    loaded[key] = true
    for s = 1, FULL do Load(R.File(color, s)) end
    Load(R.File(color))
    Load(R.File(color, nil, true))
    return color
end

-- My color and those of the tanks, before the first taunt: its ring must not wait for the disk.
function R.Preload()
    LoadFor({ who = "me", whoKey = TB.Roster.me and TB.Roster.me.key })
    for _, m in ipairs(TB.Roster.list) do
        if m.tank and m ~= TB.Roster.me then LoadFor({ who = "group", whoKey = m.key }) end
    end
end

--------------------------------------------------------------------------------
-- giving the pictures to the game
--------------------------------------------------------------------------------
function R.On() return TB.sv.enabled end

local function Wanted(m, now)
    local u = TB.Taunts.byMarker[m]
    if not u then return end
    u.ring = nil
    if not R.On() then return end
    if TB.Display.Wanted(u, now) then
        local color = LoadFor(u)
        u.ring = now >= quietUntil
        return R.File(color, not u.lostAt and u.finish - now or nil, u.immune)
    elseif u.lostAt and now - u.lostAt < 0.4 then
        return true -- another tank taking over, or the enemy just died: leave it and see
    end
end

local urgent, lastCall = {}, -1 -- [marker] = true: don't wait
local pendingCleanup = false
function R.Urgent(m) urgent[m] = true end

-- (for the log) the ring of a taunt that just landed is up
local function Note(m, now)
    local u = TB.Taunts.byMarker[m]
    if not u or not u.landedAt then return end
    if u.entry then u.entry.ring = floor((now - u.landedAt) * 1000 + 0.5) end
    u.landedAt, u.entry = nil, nil
end

-- does the game have the right picture for marker m? If not, and may: give it. True if there was a call.
local function Serve(m, now, want, may)
    if want == true then return false end
    -- never set by us: nothing to take away
    local key = want and want .. TB.sv.ringSize or R.shown[m] and "blank" or nil
    if key == R.shown[m] then
        if want then Note(m, now) end
        return false
    end
    if not may then return false end
    R.shown[m], lastCall, urgent[m] = key, now, nil
    if want then pendingCleanup = true end
    SetFloatingMarkerInfo(TB.Pins.TYPES[m], TB.sv.ringSize, want or DIR .. "blank.dds", "", false, false)
    if not R.visible then
        R.visible = true
        SetFloatingMarkerGlobalAlpha(1)
    end
    TB.Fact("ring pictures")
    if want then Note(m, now) end
    return true
end
function R.Again(m) if R.shown[m] then R.shown[m], urgent[m] = "?", true end end
function R.IsBlank(m) return R.shown[m] == nil or R.shown[m] == "blank" end
local function MayCall(now) return now >= quietUntil and now - lastCall > 0.005 end

-- every frame, and when a taunt lands: first the new rings, then old pictures that have to go
function R.Flush(now)
    if next(urgent) == nil or not MayCall(now) then return end
    for pass = 1, 2 do
        for m = 1, 8 do
            if urgent[m] and (pass == 2 or TB.Taunts.byMarker[m]) then
                urgent[m] = nil
                if Serve(m, now, Wanted(m, now), true) then return end
            end
        end
    end
end

-- ten times a second
function R.Update(now)
    -- Keep ticking after the last enemy until every previously drawn ring is blank.
    if TB.Taunts.count == 0 and not pendingCleanup and not next(urgent) then return end
    local free = MayCall(now)
    local served = false
    for i = 1, 8 do
        local m = (turn + i - 1) % 8 + 1
        if Serve(m, now, Wanted(m, now), free and not served) then served = m end
    end
    if served then turn = served end
    if TB.Taunts.count == 0 then
        pendingCleanup = false
        for m = 1, 8 do
            if not R.IsBlank(m) then pendingCleanup = true; break end
        end
    end
end

-- loading screens: leave the game alone for a moment
function R.Pause() quietUntil = math.huge end
function R.Resume() quietUntil = TB.Now() + QUIET end

-- does the game draw this enemy's ring?
function R.IsDrawn(u) return u.ring == true and u.marker ~= nil and TB.Taunts.byMarker[u.marker] == u and R.On() end

--------------------------------------------------------------------------------
-- the game's own marker symbol (setting Nameplates, Target Markers)
--------------------------------------------------------------------------------
local function SymbolOn()
    local on = GetSetting(SETTING_TYPE_NAMEPLATES, NAMEPLATE_TYPE_TARGET_MARKERS)
    return tonumber(on) ~= 0 and on ~= "false"
end

-- switched off while there are rings, if the player wants that; the player's own choice comes back after
function R.ApplySymbol()
    local sv = TB.sv
    if R.On() and sv.hideSymbol then
        if not sv.symbolBefore and SymbolOn() then
            sv.symbolBefore = GetSetting(SETTING_TYPE_NAMEPLATES, NAMEPLATE_TYPE_TARGET_MARKERS)
            SetSetting(SETTING_TYPE_NAMEPLATES, NAMEPLATE_TYPE_TARGET_MARKERS, "0")
        end
    elseif sv.symbolBefore then
        SetSetting(SETTING_TYPE_NAMEPLATES, NAMEPLATE_TYPE_TARGET_MARKERS, sv.symbolBefore)
        sv.symbolBefore = false
    end
end

function R.Init()
    -- Older saved settings can refer to styles no longer shipped.
    TB.sv.ringLook, TB.sv.ringOpacity = "disc", 100
    -- version 0.2.0 changed the size of the symbol and may not have put it back
    if TB.sv.sizeBefore then
        SetSetting(SETTING_TYPE_IN_WORLD, IN_WORLD_UI_SETTING_TARGET_MARKER_SIZE, string.format("%.2f", TB.sv.sizeBefore))
    end
    for _, old in ipairs({ "sizeBefore", "native", "nativeSize", "setup", "lift", "source", "ringMethod", "lastRing", "style", "gap", "lookBars",
        "headRoom", "scaleWithDistance", "maxDistance", "learnHeights", "heights", "calib", "pinsWork", "pinLog", "record" }) do TB.sv[old] = nil end
end
