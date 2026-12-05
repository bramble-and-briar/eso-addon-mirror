local DT = DebuffTracker
local M = DT.Migration
local U = DT.Util
local S = DT.Schema
local L = DT.L
local C = DT.Const
local ThisAccount, Walk, Mine = M.ThisAccount, M.Walk, M.Mine

------------------------------------------------------------------------------
-- WeaveDelays -> a "Weave strip" tracker (/dt weavedelays). Its settings: WeaveDelaysVars, per character name
-- (ZO_SavedVars:NewCharacterNameSettings, version 1), or account-wide when its "Account wide settings" is on
-- (NewAccountWide); while it's loaded WeaveDelays.savedVariables is the one in use. Fields: numDelayBarSlots /
-- numDelayBarRows, scale (a slot's width), delayBarOffsetX / Y (the bar's top left on the screen), delayBarAlpha (the
-- box), delayBarFrameR / G / B / A + delayBarFrameThickness, showDelayBar, showSkillsInDelayBar, showAverageDelay,
-- showDelayBarOnlyInCombat, showDelayBarAfterCombat (s), showDelayBarOnlyInHomes, delayBarPalette, text*,
-- highLatencyMode, confirmSkillCasts.
------------------------------------------------------------------------------

-- its palettes as our four colours: each read at 25 ms (good), 125 ms (okay), 300 ms (slow) and no light attack (its
-- 1000 ms), with its own colour scale (WeaveDelays.lua palettes, GetPaletteColor + HSVToRGB)
M.WEAVE_PALETTES = {
    cividis = { { 0.212, 0.277, 0.425, 1 }, { 0.339, 0.485, 0.371, 1 }, { 0.775, 0.711, 0.407, 1 }, { 0.859, 0.780, 0.350, 1 } },
    delay = { { 0.000, 1.000, 0.000, 1 }, { 1.000, 0.775, 0.000, 1 }, { 1.000, 0.233, 0.000, 1 }, { 0.937, 0.196, 0.059, 1 } },
    greenred = { { 0.000, 1.000, 0.000, 1 }, { 1.000, 0.775, 0.000, 1 }, { 1.000, 0.233, 0.000, 1 }, { 1.000, 0.157, 0.000, 1 } },
    greenred2 = { { 0.000, 1.000, 0.250, 1 }, { 0.750, 1.000, 0.000, 1 }, { 1.000, 0.417, 0.000, 1 }, { 1.000, 0.312, 0.000, 1 } },
    greenredpink = { { 0.000, 1.000, 0.000, 1 }, { 1.000, 0.775, 0.000, 1 }, { 1.000, 0.233, 0.000, 1 }, { 1.000, 0.000, 1.000, 1 } },
    okabeito = { { 0.142, 0.737, 0.765, 1 }, { 0.920, 0.770, 0.124, 1 }, { 0.820, 0.242, 0.275, 1 }, { 0.000, 0.000, 0.000, 1 } },
    purplegreenyellow = { { 0.134, 0.099, 0.330, 1 }, { 0.154, 0.421, 0.445, 1 }, { 0.357, 0.832, 0.170, 1 }, { 1.000, 0.167, 0.000, 1 } },
    rainbow = { { 0.000, 1.000, 0.250, 1 }, { 0.750, 1.000, 0.000, 1 }, { 1.000, 0.000, 0.500, 1 }, { 1.000, 0.000, 1.000, 1 } },
    strict = { { 0.000, 0.731, 0.765, 1 }, { 0.890, 0.579, 0.000, 1 }, { 0.640, 0.384, 0.498, 1 }, { 0.000, 0.000, 0.000, 1 } },
    viridis = { { 0.202, 0.229, 0.525, 1 }, { 0.137, 0.595, 0.583, 1 }, { 0.351, 0.805, 0.258, 1 }, { 0.990, 0.902, 0.139, 1 } },
}

local function LooksLikeWeaveDelays(t)
    return type(t) == "table" and (t.numDelayBarSlots ~= nil or t.delayBarPalette ~= nil or t.delayBarOffsetX ~= nil)
end

function M.FindWeaveDelays()
    local live = rawget(_G, "WeaveDelays")
    if type(live) == "table" and LooksLikeWeaveDelays(live.savedVariables) then return live.savedVariables end
    local raw = rawget(_G, "WeaveDelaysVars")
    if type(raw) ~= "table" then return nil end
    local acct = ThisAccount(raw)
    if acct then
        local name = GetUnitName("player") or nil
        local mine = name and acct[name]
        -- its account-wide switch lives in the character's own settings
        if LooksLikeWeaveDelays(mine) and mine.accountWide and LooksLikeWeaveDelays(acct["$AccountWide"]) then return acct["$AccountWide"] end
        if LooksLikeWeaveDelays(mine) then return mine end
        if LooksLikeWeaveDelays(acct["$AccountWide"]) then return acct["$AccountWide"] end
    end
    return Walk(acct or raw, 1, LooksLikeWeaveDelays, {})[1]
end

function M.WeaveDelaysTracker(sv)
    local function N(v, d) return tonumber(v) or d end
    local w = math.floor(N(sv.scale, 50) + 0.5)
    local t = DT.Presets.WeaveStrip({
        -- (its slot width is its scale; our tiles are square, so a bit smaller than its bar + icon was tall)
        slots = math.floor(N(sv.numDelayBarSlots, 10)), rows = math.floor(N(sv.numDelayBarRows, 1)), size = math.max(24, math.floor(w * 0.85 + 0.5)),
        icons = sv.showSkillsInDelayBar ~= false, average = sv.showAverageDelay ~= false,
        always = sv.showDelayBarOnlyInCombat == false, linger = N(sv.showDelayBarAfterCombat, 10), homes = sv.showDelayBarOnlyInHomes == true,
        palette = M.WEAVE_PALETTES[sv.delayBarPalette or "greenred"] or M.WEAVE_PALETTES.greenred,
        -- (its look -- the frame round the bar, the see-through box, the bar's opacity -- isn't taken: the strip gets
        -- DebuffTracker's own)
        latency = sv.highLatencyMode == true, confirm = sv.confirmSkillCasts == true,
        textMissed = sv.textLightAttackMissed, textVanished = sv.textLightAttackDisappeared,
        textQueued = sv.textLightAttackQueued, textBashed = sv.textBashed,
        -- its bar's top left; ours sits inside the window's padding (no header: 6 px each side)
        left = N(sv.delayBarOffsetX, 300) - 6, top = N(sv.delayBarOffsetY, 400) - 6,
    })
    t.enabled = sv.showDelayBar ~= false
    t.fromWeaveDelays = true
    return t
end

function M.ImportWeaveDelays()
    local sv = M.FindWeaveDelays()
    if not sv then
        return M.NotLoaded("WeaveDelays")
    end
    local replaced = M.RemoveImported("fromWeaveDelays")
    local added = DT.Profiles.AddTrackers({ M.WeaveDelaysTracker(sv) })
    return added, { replaced = replaced }
end

function M.RemoveWeaveDelaysImport()
    return M.RemoveImported("fromWeaveDelays")
end
