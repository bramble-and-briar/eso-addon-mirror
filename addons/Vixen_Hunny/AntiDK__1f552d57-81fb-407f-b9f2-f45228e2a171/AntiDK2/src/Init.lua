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

-- ── Frame control (shared by the settings panel and /antidk) ─────────────────
--- sample data on every frame of the active layout that isn't hidden
function ADK.Preview()
    local any = false
    for key in pairs(ADK.WINDOWS) do any = any or ADK.UI.Kit.IsEnabled(key) end
    if not any then ADK.Msg("Every frame is hidden. /antidk show brings them back.") return end
    ADK.UI.Kit.Hold(nil, 16000)          -- previews show even out of combat
    ADK.UI.Radar.Test()
    ADK.UI.Corrosive.Test()
    ADK.UI.Alerts.Test()
    ADK.UI.Recap.Test()
end

--- take everything off the screen and forget the current fight
function ADK.ClearFrames()
    ADK.UI.Corrosive.Hide(true)
    ADK.UI.Alerts.Clear()
    ADK.UI.Recap.Hide()
    ADK.Trackers.Reset(false)
    ADK.UI.Kit.ClearHolds()
    ADK.UI.Radar.Refresh()
end

function ADK.SetUnlocked(unlocked)
    ADK.savedVars.unlocked = unlocked and true or false
    ADK.UI.Kit.SetUnlocked(ADK.savedVars.unlocked)
    if unlocked then ADK.Preview() else ADK.ClearFrames() end
end

--- call after changing any show / hide setting
function ADK.ApplyVisibility()
    ADK.UI.Kit.RefreshVisibility()
    ADK.UI.Radar.Refresh()
end

local FRAME_WORDS = { radar = "main", panel = "main", corrosive = "corrosive", alerts = "avoid", recap = "recap" }

local function ShowHide(show, word)
    if word == "" or word == "all" then
        ADK.savedVars.hideAllFrames = not show
        if show then
            for _, w in pairs(ADK.WINDOWS) do ADK.savedVars[w.show] = true end
        end
        ADK.Msg(show and "All frames on." or "All frames hidden. /antidk show brings them back.")
    elseif FRAME_WORDS[word] then
        ADK.savedVars[ADK.WINDOWS[FRAME_WORDS[word]].show] = show
        ADK.Msg(word .. (show and " on." or " hidden.")
            .. (show and ADK.Get("hideAllFrames") and " All frames are still hidden: /antidk show" or ""))
    else
        ADK.Msg("/antidk hide | show, or one of: radar, corrosive, alerts, recap")
        return
    end
    ADK.ApplyVisibility()
end

local function Slash(arg)
    local cmd = zo_strlower(zo_strtrim(arg or ""))
    local verb, rest = cmd:match("^(%a+)%s*(.*)$")
    if cmd == "" or cmd == "settings" then
        local panel = ADK.Config.Settings.panel
        if panel and LibAddonMenu2 then LibAddonMenu2:OpenToPanel(panel) return end
        ADK.Msg("/antidk test | hide | show | unlock | lock | layout | history | status | reset | catalog | debug")
    elseif cmd == "test" then
        ADK.Preview()
    elseif cmd == "unlock" or cmd == "lock" then
        ADK.SetUnlocked(cmd == "unlock")
        ADK.Msg(ADK.savedVars.unlocked and "Frames unlocked - drag them, then /antidk lock." or "Frames locked.")
    elseif verb == "hide" or verb == "show" then
        ShowHide(verb == "show", rest)
    elseif cmd == "layout" or cmd == "layout clean" or cmd == "layout classic" then
        local want = (cmd == "layout clean" and "Clean") or (cmd == "layout classic" and "Classic")
            or (ADK.layout == "Classic" and "Clean" or "Classic")
        ADK.savedVars.uiLayout = want
        if want == ADK.layout then ADK.Msg("Already using the " .. want .. " layout.") return end
        ReloadUI("ingame")
    elseif cmd == "history" then
        ADK.PrintHistory()
    elseif cmd == "status" then
        PrintStatus()
    elseif cmd == "reset" then
        ADK.ClearFrames()
        ADK.Msg("Tracking state cleared.")
    elseif cmd == "catalog" then
        ADK.Data.BuildCatalog(true)
    elseif cmd == "debug" then
        ADK.Feed.debugStuns = not ADK.Feed.debugStuns
        ADK.Msg("Stun debug " .. (ADK.Feed.debugStuns and "on - matched stuns and unmatched CC on you print here." or "off."))
    else
        ADK.Msg("/antidk test | hide | show | unlock | lock | layout | history | status | reset | catalog | debug")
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
    ADK.savedVars.unlocked = false       -- never come back from a reload with frames pinned open
    -- v2.0.1: backdrops are transparent by default; move existing users over once
    if not ADK.savedVars.transparentDefault then
        ADK.savedVars.glassOpacity = 0
        ADK.savedVars.transparentDefault = true
    end

    if ADK.Get("uiLayout") == "Classic" then
        ADK.layout = "Classic"
        ADK.UI.Classic.Install()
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
