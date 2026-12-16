-- SlashCommandActions.lua: /asr
local Slash = {}
local Chat = AlchemySurveyReroller.Chat

function Slash.Status()
    local A = AlchemySurveyReroller
    local D, totals = A.Detection, A.state.savedVars.totals
    A.Bag.Scan()
    Chat("v%s: %s", A.version, A.Survey.Describe())
    Chat("  %s; pins live %d, located %d%s; shared with [%s]", A.Bag.Describe(), D.liveCount, D.locatedCount, D.paused and " (resting)" or "", table.concat(D.chained, ", "))
    Chat("  prices: %s; looted so far: %d site(s), %d item(s), %s gold", A.Value.Available() and "TSC Price Fetcher" or "none (TSC Price Fetcher not loaded)",
        totals.sites, totals.items, A.SiteUtils.Gold(totals.gold))
end

function Slash.Handle(args)
    local cmd = string.lower(string.match(args or "", "^%s*(%S+)") or "")
    local A = AlchemySurveyReroller
    if cmd == "" or cmd == "status" then Slash.Status()
    elseif cmd == "here" then A.Survey.MarkHere()
    elseif cmd == "forget" then A.Survey.Forget()
    else Chat("/asr status | here (the site is where I stand) | forget (every site)") end
end

AlchemySurveyReroller.Slash = Slash
