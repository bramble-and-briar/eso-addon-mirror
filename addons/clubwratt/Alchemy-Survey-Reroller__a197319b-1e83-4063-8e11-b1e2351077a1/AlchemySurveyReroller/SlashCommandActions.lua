-- SlashCommandActions.lua: /asr
local Slash = {}
local LogUtils = AlchemySurveyReroller.LogUtils

function Slash.Status()
    local A = AlchemySurveyReroller
    local D, totals = A.Detection, A.state.savedVars.totals
    A.Bag.Scan()
    LogUtils.Log("v%s: %s", A.version, A.Survey.Describe())
    LogUtils.Log("  %s; pins live %d, located %d%s; shared with [%s]", A.Bag.Describe(), D.liveCount, D.locatedCount, D.paused and " (resting)" or "", table.concat(D.chained, ", "))
    LogUtils.Log("  prices: %s; looted so far: %d site(s), %d item(s), %s gold", A.Value.Available() and "TSC Price Fetcher" or "none (TSC Price Fetcher not loaded)",
        totals.sites, totals.items, A.SiteUtils.Gold(totals.gold))
end

function Slash.Handle(args)
    local cmd = string.lower(string.match(args or "", "^%s*(%S+)") or "")
    local A = AlchemySurveyReroller
    local s = A.state.savedVars.settings
    if cmd == "" or cmd == "status" then Slash.Status()
    elseif cmd == "here" then A.Survey.MarkHere()
    elseif cmd == "forget" then A.Survey.Forget()
    elseif cmd == "dump" then A.Survey.Dump()
    elseif cmd == "export" then LogUtils.Export()
    elseif cmd == "debug" then s.debug = not s.debug; LogUtils.Log("detection log %s", s.debug and "ON" or "OFF")
    else LogUtils.Log("/asr status | here (the site is where I stand) | forget (every site) | dump (every node into the log) | export (push the log to the receiver) | debug") end
end

AlchemySurveyReroller.Slash = Slash
