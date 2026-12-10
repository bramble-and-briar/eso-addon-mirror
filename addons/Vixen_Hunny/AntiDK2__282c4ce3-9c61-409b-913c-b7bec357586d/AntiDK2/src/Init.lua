--[[---------------------------------------------------------------------------
    AntiDK2 - Init
    Loads saved vars, builds the UI, hooks LibFights, prepares LibESQL data.
    Each step runs in its own pcall so one failure can't take the rest down.
-----------------------------------------------------------------------------]]

local ADK = AntiDK2

local function Step(label, fn)
    local ok, err = pcall(fn)
    if not ok then ADK.Error(label, err) end
    return ok
end

-- ── Chat summaries ───────────────────────────────────────────────────────────
function ADK.PrintHistory()
    local D, th, C = ADK.Data, ADK.Theme(), ADK.COLORS
    if not D.HistoryReady() then ADK.Msg("History isn't available (LibESQL not loaded yet).") return end
    local tot = D.HistoryTotals()
    if not tot or (tot.fights or 0) == 0 then ADK.Msg("No DK encounters saved yet.") return end
    ADK.Msg(string.format("%s DKs over %s fights · %s damage taken · %s deaths",
        ADK.Colorize(th.a1, tot.enemies or 0), ADK.Colorize(th.a1, tot.fights or 0),
        ADK.Colorize(th.a2, ADK.Short(tot.damage or 0)), ADK.Colorize(C.DANGER, tot.deaths or 0)))
    for i, r in ipairs(D.HistoryTop(5)) do
        ADK.Msg(string.format("  %d. %s  %s dmg · %d fights · %s kills · %d wings · %d empowered whips · %d stuns",
            i, ADK.Colorize(C.WHITE, r.enemy), ADK.Colorize(th.a2, ADK.Short(r.damage or 0)), r.fights or 0,
            ADK.Colorize(C.DANGER, r.kills or 0), r.wings or 0, r.whips or 0, r.stuns or 0))
    end
    local top = D.HistoryTopAbility()
    if top then ADK.Msg("  Most common top hitter: " .. ADK.Colorize(th.a2, top)) end
end

local function PrintStatus()
    local th = ADK.Theme()
    ADK.Msg(string.format("LibFights %s · LibESQL %s · DK catalog %s (%d ids) · history %s",
        ADK.Feed.IsLive() and ADK.Colorize(ADK.COLORS.GOOD, "live") or ADK.Colorize(ADK.COLORS.FAINT, "idle"),
        ADK.Data.HasESQL() and ADK.Colorize(ADK.COLORS.GOOD, "ok") or ADK.Colorize(ADK.COLORS.DANGER, "missing"),
        ADK.Colorize(th.a1, ADK.Data.catalogState), ADK.Data.catalogCount,
        ADK.Data.HistoryReady() and "on" or "off"))
end

local function Test()
    ADK.UI.Kit.Hold(nil, 16000)          -- previews show even out of combat
    ADK.UI.Radar.Test()
    ADK.UI.Corrosive.Test()
    ADK.UI.Alerts.Test()
    zo_callLater(function() ADK.UI.Recap.Test() end, 1800)
end

local function Slash(arg)
    local cmd = zo_strlower(zo_strtrim(arg or ""))
    if cmd == "" or cmd == "settings" then
        local panel = ADK.Config.Settings.panel
        if panel and LibAddonMenu2 then LibAddonMenu2:OpenToPanel(panel) return end
        ADK.Msg("/antidk test | unlock | lock | history | status | reset | catalog | debug")
    elseif cmd == "test" then
        Test()
    elseif cmd == "unlock" or cmd == "lock" then
        ADK.savedVars.unlocked = (cmd == "unlock")
        ADK.UI.Kit.SetUnlocked(ADK.savedVars.unlocked)
        if ADK.savedVars.unlocked then Test() end
        ADK.UI.Radar.Refresh()
        ADK.Msg(ADK.savedVars.unlocked and "Frames unlocked - drag them, then /antidk lock." or "Frames locked.")
    elseif cmd == "history" then
        ADK.PrintHistory()
    elseif cmd == "status" then
        PrintStatus()
    elseif cmd == "reset" then
        ADK.Trackers.Reset(false)
        ADK.UI.Alerts.Clear()
        ADK.UI.Corrosive.Hide(true)
        ADK.Msg("Tracking state cleared.")
    elseif cmd == "catalog" then
        ADK.Data.BuildCatalog(true)
    elseif cmd == "debug" then
        ADK.Feed.debugStuns = not ADK.Feed.debugStuns
        ADK.Msg("Stun debug " .. (ADK.Feed.debugStuns and "on - matched stuns and unmatched CC on you print here." or "off."))
    else
        ADK.Msg("/antidk test | unlock | lock | history | status | reset | catalog | debug")
    end
end

-- ── Entry point ──────────────────────────────────────────────────────────────
local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(ADK.name .. "_Activated", EVENT_PLAYER_ACTIVATED)
    Step("LibFights", ADK.Feed.EnsureLogging)
    -- drops the v2.0 scanned-id cache from saved vars; no scan runs any more
    Step("Catalog", ADK.Data.BuildCatalog)
end

local function OnAddOnLoaded(_, addOnName)
    if addOnName ~= ADK.name then return end
    EVENT_MANAGER:UnregisterForEvent(ADK.name .. "_Load", EVENT_ADD_ON_LOADED)

    if not Step("SavedVars", function()
        ADK.savedVars = ZO_SavedVars:NewCharacterIdSettings(ADK.savedVarsName, ADK.savedVarsVersion, nil, ADK.defaults)
    end) then
        ADK.savedVars = ZO_ShallowTableCopy(ADK.defaults)
    end
    -- v1.5 keys that no longer exist
    ADK.savedVars.wingsCombatTimeout = nil
    -- v2.0.1: backdrops are transparent by default; move existing users over once
    if not ADK.savedVars.transparentDefault then
        ADK.savedVars.glassOpacity = 0
        ADK.savedVars.transparentDefault = true
    end

    Step("UI", function()
        ADK.UI.Radar.Init()
        ADK.UI.Corrosive.Init()
        ADK.UI.Alerts.Init()
        ADK.UI.Recap.Init()
        ADK.UI.Kit.SetUnlocked(ADK.Get("unlocked"))
    end)
    Step("Settings", ADK.Config.Settings.Init)
    Step("History", ADK.Data.InitHistory)
    Step("ESQL table", ADK.Data.RegisterLiveTable)
    Step("Feed", ADK.Feed.Init)

    SLASH_COMMANDS[ADK.slashCommand] = Slash
    EVENT_MANAGER:RegisterForEvent(ADK.name .. "_Activated", EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(ADK.name .. "_Load", EVENT_ADD_ON_LOADED, OnAddOnLoaded)
