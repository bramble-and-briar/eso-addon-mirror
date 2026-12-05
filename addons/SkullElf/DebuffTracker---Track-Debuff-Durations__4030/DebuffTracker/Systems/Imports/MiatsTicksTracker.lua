local DT = DebuffTracker
local M = DT.Migration
local U = DT.Util
local S = DT.Schema
local L = DT.L
local C = DT.Const
local ThisAccount, Walk, Mine = M.ThisAccount, M.Walk, M.Mine

------------------------------------------------------------------------------
-- Miat's Ticks Tracker -> a "Resource tick" tracker (/dt miat). Its settings: MiatTickTrackerSettings, account-wide,
-- namespace "Settings" (ZO_SavedVars:NewAccountWide("MiatTickTrackerSettings", 1, "Settings", defaults)); while it's
-- loaded, MiatsTickTracker.SV is the same table.
------------------------------------------------------------------------------

local function LooksLikeMiat(t)
    return type(t) == "table" and (t.powerType ~= nil or t.regenColor ~= nil or t.preTickThreshold1 ~= nil)
end

function M.FindMiat()
    local live = rawget(_G, "MiatsTickTracker")
    if type(live) == "table" and LooksLikeMiat(live.SV) then return live.SV end
    local raw = rawget(_G, "MiatTickTrackerSettings")
    if type(raw) ~= "table" then return nil end
    -- exactly where Miat keeps it: ZO_SavedVars:NewAccountWide("MiatTickTrackerSettings", 1, "Settings")
    -- -> Default[@account]["$AccountWide"].Settings (1.12 keeps its table local, so the file is all there is to read)
    local mine = ThisAccount(raw)
    if mine and type(mine["$AccountWide"]) == "table" and LooksLikeMiat(mine["$AccountWide"].Settings) then
        return mine["$AccountWide"].Settings
    end
    local found
    local function Walk(t, depth)
        for k, v in pairs(t) do
            if type(v) == "table" then
                if k == "Settings" and LooksLikeMiat(v) then found = found or v
                elseif depth < 5 then Walk(v, depth + 1) end
            end
        end
    end
    if mine then Walk(mine, 2) end
    if not found then Walk(raw, 1) end
    return found
end

local function MiatColor(c, default)
    if type(c) ~= "table" then return U.Copy(default) end
    return { tonumber(c[1]) or default[1], tonumber(c[2]) or default[2], tonumber(c[3]) or default[3], tonumber(c[4]) or 1 }
end

function M.MiatTracker(sv)
    local res = "stamina"
    if sv.powerType == POWERTYPE_MAGICKA then res = "magicka" elseif sv.powerType == POWERTYPE_HEALTH then res = "health" end
    local scale = tonumber(sv.controlScale) or 1
    local width = math.floor((tonumber(sv.controlWidth) or 100) + 0.5)
    local t = DT.Presets.TickTracker({
        res = res, width = width, height = 27,
        regen = MiatColor(sv.regenColor, { 0, 1, 0, 1 }),
        zero = MiatColor(sv.zeroRegenColor, { 1, 0, 0, 1 }),
        pre1 = MiatColor(sv.preTickColor1, { 1, 1, 0, 1 }), t1 = tonumber(sv.preTickThreshold1) or 75,
        pre2 = MiatColor(sv.preTickColor2, { 1, 0.6, 0, 1 }), t2 = tonumber(sv.preTickThreshold2) or 85,
        fatigue = sv.showFatigue ~= false, fatigueMax = tonumber(sv.maxFatigueCount) or 5,
        fatigueMin = MiatColor(sv.minFatigueColor, { 1, 1, 0, 1 }), fatigueMaxColor = MiatColor(sv.maxFatigueColor, { 1, 0.1, 0, 1 }),
        showFull = sv.alwaysShown == true, showPct = sv.showBarPercentage ~= false, showGain = sv.showTickAmount ~= false,
        sound = (sv.playSound ~= false) and (type(sv.tickSound) == "string" and sv.tickSound or "COUNTDOWN_TICK") or nil,
        pulse = sv.playTickAnimation == true,
        background = MiatColor(sv.barBackgroundColor, { 0, 0, 0, 1 }),
    })
    t.fromMiat = true
    -- Where and how big Miat's bar really is (MiatsTickTracker.lua SetupControls / SavePosition, ui XML):
    --   * the frame is SetScale(controlScale), but its container is SetWidth(controlWidth / controlScale): on screen the
    --     bar is controlWidth wide and 27 x controlScale tall;
    --   * it's anchored by its CENTRE at (controlOffsetX, controlOffsetY) from the screen's centre (SavePosition stores
    --     GetCenter() minus half the screen); not moved yet = (0, 0), the screen's centre (the XML's 300 is replaced at
    --     once by SetupControls).
    -- Ours: the window is scaled the same, holds the bar inside its padding, and is placed by its top left corner. So
    -- the window is (controlWidth / scale + both sides' padding) wide, and its corner sits a padding up-left of the bar's.
    local s = U.Clamp(scale, 0.5, 2)
    t.display.scale = s
    local look = DT.Style.Look(t.display) or { padX = 6, padBottom = 4 }
    local padX = look.padX or 6
    local pad = math.max(look.padBottom or 0, padX)      -- no header: top = bottom = the side padding (Display layout)
    t.display.width = math.floor(width / s + 2 * padX + 0.5)
    local ox, oy = tonumber(sv.controlOffsetX) or 0, tonumber(sv.controlOffsetY) or 0
    t.position = { x = math.floor(ox - width / 2 - padX * s + 0.5), y = math.floor(oy - 27 * s / 2 - pad * s + 0.5) }
    if t.position.x == 0 and t.position.y == 0 then t.position.x = 1 end
    return t
end

function M.ImportMiat()
    local sv = M.FindMiat()
    if not sv then
        return M.NotLoaded("Miat's Ticks Tracker")
    end
    local replaced = M.RemoveImported("fromMiat")
    local added = DT.Profiles.AddTrackers({ M.MiatTracker(sv) })
    return added, { replaced = replaced, attached = sv.attachToDefaultBar == true }
end

function M.RemoveMiatImport()
    return M.RemoveImported("fromMiat")
end
