-- Start-up and the /scout command.
TradeScout = TradeScout or {}
local TS = TradeScout

local HELP = {
    "/scout  what is waiting and how the last scan went",
    "/scout results  the pages of the last scan again",
    "/scout audit  what the last scan saw of each item, to check by hand",
    "/scout link <address> <key>  your home server",
    "/scout test  see whether this console can reach your server",
    "/scout send  open the browser and send what is waiting",
    "/scout resend  send again what may not have arrived",
    "/scout allsales  send your guilds' sales again from the start",
    "/scout maps  read every trader's spot from the game's maps, once",
    "/scout look  show what the game says about the trader you aim at, for 20 seconds",
    "/scout finder  ask the guild finder which guilds have a trader",
    "/scout tsc on|off  keep the TSC average and range shown for a listing you stop on",
    "/scout leads  send your scrying leads and what you have dug up; later sends keep them up to date",
    "/scout items  prices of every item, and which ones to scan",
    "/scout add <item>   /scout remove <item>   /scout list",
    "/scout quiet on|off  stop everything that asks the game for something",
    "/scout autoscan on|off   /scout autosend on|off   /scout sales on|off",
}

local Commands = {}

Commands[""] = function()
    TS.Say(string.format("%d lines waiting. %d items watched. Server: %s", #TS.sv.outbox, #TS.sv.items, TS.sv.url ~= "" and TS.sv.url or "not set"))
    local s = TS.sv.lastScan
    if s then
        TS.Say(string.format("Last scan: %s, %d searches in %.1f s, %d failed. Longest wait %d ms, slowest answer %d ms, %d names per search.", s.trader, s.searches, s.ms / 1000, s.failed, s.cooldown, s.answer, s.terms))
    end
    if s and s.unknown and s.unknown ~= "" then TS.Say("The game knows no item named: " .. s.unknown) end
    TS.Say(string.format("%d guild sales held. Asked for more %d times since loading.", TS.Sales.Held(), TS.Sales.asked))
    TS.Say(string.format("Your own trades noted since loading: %d bought, %d put up for sale, %d bought but not read.", TS.Trades.bought, TS.Trades.listed, TS.Trades.unread))
    TS.Say(string.format("%d traders noted with their guild since loading. %d looked at without a name.", TS.Spots.noted, TS.Spots.blank))
    if TS.Spots.last then TS.Say("Last trader looked at: " .. TS.Spots.last) end
    TS.Say(string.format("Asked the game's server %d times since loading, at most %d in one minute. Its warnings: %d.%s", TS.net.all, TS.net.most, TS.net.warned, TS.sv.quiet and " Quiet is on." or ""))
    if TS.lastError then TS.Say("Last error: " .. TS.lastError) end
end
Commands.help = function() for _, line in ipairs(HELP) do TS.Say(line) end end
Commands.link = function(rest)
    local url, key = string.match(rest, "^(%S+)%s+(%S+)$")
    if not url then return TS.Say("Use: /scout link 192.168.1.20:8787 yourkey") end
    TS.sv.url, TS.sv.key = url, string.lower(key)
    TS.Say("Server set to " .. url)
end
Commands.send = function() TS.Send.Start() end
Commands.resend = function() TS.Send.Start(true) end
Commands.allsales = function()
    TS.sv.soldSent = {}
    TS.Send.Start()
end
Commands.test = function() TS.Send.Test() end
Commands.results = function() zo_callLater(TS.Guard(TS.Results.Again), 300) end
Commands.audit = function() TS.Scan.Audit() end
Commands.scan = function() TS.Scan.Start() end
Commands.stop = function() TS.Scan.Pause("Stopped") end
Commands.maps = function() TS.Spots.All() end
Commands.look = function() TS.Spots.Raw() end
Commands.finder = function() zo_callLater(TS.Guard(TS.Finder.Start), 500) end
Commands.tsc = function(rest)
    if rest ~= "on" and rest ~= "off" then return TS.Say("Use on or off.") end
    TS.Tsc.Set(rest == "on")
    TS.Say(rest == "on" and "Will read the TSC lines shown for a listing you stop on." or "No longer reads TSC lines.")
end
Commands.leads = function(rest) TS.Leads.Send(string.lower(rest) == "all") end
Commands.items = function() zo_callLater(TS.Guard(TS.Lists.Open), 300) end
Commands.list = function() TS.Say(table.concat(TS.sv.items, ", ")) end
Commands.add = function(rest)
    local name = TS.Clean(rest)
    if name == "" then return TS.Say("Use: /scout add Heartwood") end
    if #name > 100 then return TS.Say("That name is too long.") end
    if TS.Lists.Find(name) then return TS.Say(name .. " is already on the list.") end
    if not TS.Lists.Set(name, true) then return TS.Say("The list is full at " .. TS.MAX_ITEMS .. " items.") end
    TS.Say("Watching " .. name)
end
Commands.remove = function(rest)
    local at = TS.Lists.Find(TS.Clean(rest))
    if not at then return TS.Say("That item is not on the list.") end
    TS.Say("No longer watching " .. table.remove(TS.sv.items, at))
end
local function Switch(field, label)
    return function(rest)
        if rest ~= "on" and rest ~= "off" then return TS.Say("Use on or off.") end
        TS.sv[field] = rest == "on"
        TS.Say(label .. " is " .. rest)
    end
end
Commands.quiet = Switch("quiet", "Quiet: no scans, no sales, no reading of traders. It")
Commands.autoscan = Switch("scanOnOpen", "Scanning when you open a trader")
Commands.sales = Switch("askSales", "Asking for guild sales")
Commands.autosend = Switch("autoSend", "Sending after a scan")

function TS.Command(text)
    local word, rest = string.match(text or "", "^%s*(%S*)%s*(.-)%s*$")
    local run = Commands[string.lower(word)]
    if run then run(rest) else Commands.help() end
end

EVENT_MANAGER:RegisterForEvent(TS.name, EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= TS.name then return end
    EVENT_MANAGER:UnregisterForEvent(TS.name, EVENT_ADD_ON_LOADED)
    TS.sv = ZO_SavedVars:NewAccountWide("TradeScoutSavedVars", 1, GetWorldName(), TS.defaults)
    if not TS.sv.items then
        local items = {}
        for i, name in ipairs(TS.DefaultItems) do items[i] = name end
        TS.sv.items = items
    end
    TS.Scan.Remind(GetTimeStamp())
    TS.Results.Prune(GetTimeStamp())
    TS.Stats.Prune(GetTimeStamp())
    TS.Scan.Register()
    TS.Button.Register()
    TS.Sales.Start()
    TS.Trades.Register()
    TS.Spots.Register()
    TS.Tsc.Register()
    TS.Leads.Register()
    EVENT_MANAGER:RegisterForEvent(TS.name .. "Spam", EVENT_SPAM_WARNING, TS.Guard(TS.OnSpamWarning))
    SLASH_COMMANDS["/scout"] = TS.Guard(TS.Command)
end)
