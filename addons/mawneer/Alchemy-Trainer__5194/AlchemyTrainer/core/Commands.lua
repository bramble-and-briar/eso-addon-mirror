-- The slash command shared by both addons, settings with validation, and chat output.
--
-- The addon provides on NS.Game:
--   BuildPlan() -> plan, progress, ctx | nil, reason
--   CheckLines(plan, progress, ctx) -> extra pre-flight lines
--   DumpLines() -> lines describing what the API reports
--   XpLines() -> lines listing measured XP
-- and may add NS.extraCommands[name] = { fn = function(args), help = "..." }.

local NS = TrainerCore_Target
NS.Commands = NS.Commands or {}
local Commands = NS.Commands
local Core = NS.Core

local MAX_CHAT_LINES = 40

local function printLines(lines)
    for i, l in ipairs(lines) do
        if i > MAX_CHAT_LINES then
            Core.Print("... (%d more lines in the window)", #lines - MAX_CHAT_LINES)
            break
        end
        if l ~= "" then Core.Print(l) end
    end
end

local function withPlan(fn)
    local plan, progress, ctx = NS.Game.BuildPlan()
    if not plan then
        Core.Print("No plan: %s", tostring(progress or "data not ready yet"))
        return
    end
    fn(plan, progress, ctx)
end

local function settingsLines()
    local lines = {}
    local keys = {}
    for k in pairs(NS.settingSpecs) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local spec = NS.settingSpecs[k]
        lines[#lines + 1] = string.format("  %s = %s  |c999999%s|r", k, tostring(NS.settings[k]), spec.help or "")
    end
    return lines
end

local function setSetting(key, value)
    local spec = key and NS.settingSpecs[key]
    if not spec then
        Core.Print("Settings (%s set <name> <value>):", NS.slash)
        printLines(settingsLines())
        return
    end
    local v
    if spec.type == "number" then
        v = tonumber(value)
        if not v then return Core.Print("%s needs a number.", key) end
        if spec.min and v < spec.min then v = spec.min end
        if spec.max and v > spec.max then v = spec.max end
    elseif spec.type == "boolean" then
        local s = tostring(value):lower()
        if s == "on" or s == "true" or s == "1" or s == "yes" then v = true
        elseif s == "off" or s == "false" or s == "0" or s == "no" then v = false
        else return Core.Print("%s needs on or off.", key) end
    elseif spec.type == "choice" then
        for _, c in ipairs(spec.choices) do if c == value then v = c end end
        if not v then return Core.Print("%s must be one of: %s.", key, table.concat(spec.choices, ", ")) end
    else
        v = value
    end
    NS.settings[key] = v
    if NS.Prices then NS.Prices.ClearCache() end
    Core.Print("%s = %s", key, tostring(v))
end

local handlers = {}

-- Lines describing the character's inspiration bonus and the measurements, for the xp command.
function Commands.BonusLines()
    local lines = { "Inspiration bonus on this character: " .. NS.Bonus.Describe() .. "." }
    local ratio, n = NS.xpModel:Calibration()
    if ratio then
        local off = math.abs(ratio - 1) > 0.05
        lines[#lines + 1] = string.format("%sYour measurements vs the built-in table: x%.2f over %d value(s)%s.%s",
            off and "|cFF8040" or "", ratio, n,
            off and " (an event bonus the game does not expose, or a table entry that is off)" or ", as expected",
            off and "|r" or "")
    end
    lines[#lines + 1] = "Values below include your bonus; measurements are stored without it, so they apply to every character."
    return lines
end

-- The plan window: the plan, then the pre-flight lines (gold carried, bag space, price sources and
-- what the addon reports about the passives).
local function preflightLines(plan, progress, ctx)
    local lines = { "", "|cFFFFFFBefore you start:|r" }
    local gold = NS.Inventory.Gold()
    lines[#lines + 1] = string.format("Gold: the plan needs %s, you carry %s.%s", Core.FormatGold(plan.totals.gold),
        Core.FormatGold(gold), gold < plan.totals.gold and " |cFF8040Not enough yet.|r" or "")
    lines[#lines + 1] = string.format("Bag space: %d free slots.", NS.Inventory.FreeSlots())
    lines[#lines + 1] = "Prices: " .. NS.Prices.SourcesText() .. "."
    if NS.Game.CheckLines then
        for _, l in ipairs(NS.Game.CheckLines(plan, progress, ctx) or {}) do lines[#lines + 1] = l end
    end
    return lines
end

handlers.plan = function()
    withPlan(function(plan, progress, ctx)
        local target = { currentRank = progress.rank, maxRank = Core.TargetRank(progress) }
        local lines = NS.Report.Full(plan, target,
            { title = string.format("%s: %s rank %d", NS.title, progress.name or "", progress.rank) })
        for _, l in ipairs(preflightLines(plan, progress, ctx)) do lines[#lines + 1] = l end
        NS.Window.Show(NS.title .. " plan", lines)
        printLines(NS.Report.Summary(plan, target))
        if NS.Inventory.Gold() < plan.totals.gold then
            Core.Print("|cFF8040You carry less gold than the plan needs.|r")
        end
    end)
end

handlers.buy = function()
    withPlan(function(plan)
        printLines(NS.Report.Shopping(plan))
    end)
end

-- Leaving the station stops it (and the station's Stop levelling button).
handlers.start = function() NS.Runner.Start() end

-- Bonuses and XP per craft, what the game reports, and (alchemy) the trait discovery reasoning: in
-- a window, with the bonus lines in chat.
handlers.info = function()
    local lines = NS.Game.XpLines()
    if NS.Game.DiscoverLines then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "|cFFFFFFTrait discoveries:|r"
        for _, l in ipairs(NS.Game.DiscoverLines()) do lines[#lines + 1] = l end
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "|cFFFFFFWhat the game reports:|r"
    for _, l in ipairs(NS.Game.DumpLines()) do lines[#lines + 1] = l end
    NS.Window.Show(NS.title .. " info", lines)
    printLines(Commands.BonusLines())
end

-- Sets the rank plans and "start" stop at, for this session. 50 (the default) clears it.
local function setTarget(text)
    local rank = tonumber(text)
    if not rank then return false end
    rank = math.floor(rank)
    if rank < 2 or rank > 50 then
        Core.Print("A target rank is between 2 and 50.")
        return true
    end
    NS.targetRank = (rank < 50) and rank or nil
    Core.Print("Target: rank %d (until you set another or reload the UI).", rank)
    if NS.Runner.RefreshButton then NS.Runner.RefreshButton() end
    return true
end

-- Commands that plan accept a target rank as their argument: "/alchtrain start 30".
local TAKES_TARGET = { plan = true, buy = true, start = true }

handlers.set = function(args) setSetting(args[2], args[3]) end

handlers.price = function(args)
    -- /cmd price                     list the overrides
    -- /cmd price clear               remove every override
    -- /cmd price <item>              show the price used and its source
    -- /cmd price <item> <gold|clear> set or remove one override
    local overrides = NS.settings.priceOverrides
    if not args[2] then
        local ids = {}
        for id in pairs(overrides) do ids[#ids + 1] = id end
        table.sort(ids)
        if #ids == 0 then return Core.Print("No price overrides. %s price <item> <gold> sets one.", NS.slash) end
        Core.Print("Price overrides (%d):", #ids)
        for _, id in ipairs(ids) do Core.Print("  %s: %s", Core.ItemName(id), Core.FormatGold(overrides[id])) end
        return
    end
    if args[2]:lower() == "clear" and not args[3] then
        local n = 0
        for _ in pairs(overrides) do n = n + 1 end
        NS.settings.priceOverrides = {}
        NS.Prices.ClearCache()
        return Core.Print("Cleared %d price override(s); market prices apply again.", n)
    end
    local idText = args[2]:match("|H%d:item:(%d+)") or args[2]
    local id = tonumber(idText)
    if not id then return Core.Print("Usage: %s price [<item link or id> [<gold>|clear]] or %s price clear", NS.slash, NS.slash) end
    if args[3] == "clear" then
        NS.settings.priceOverrides[id] = nil
    else
        local gold = tonumber(args[3])
        if not gold then
            local p, src = NS.Prices.Get(id)
            return Core.Print("%s: %s (%s)", NS.Core.ItemName(id), Core.FormatGold(p), tostring(src))
        end
        NS.settings.priceOverrides[id] = gold
    end
    NS.Prices.ClearCache()
    Core.Print("%s: %s", NS.Core.ItemName(id), tostring(NS.settings.priceOverrides[id] or "market price"))
end

local HELP = {
    { "plan [rank]", "the plan, its cost and what to check before starting (any time); a rank sets where it stops" },
    { "buy [rank]", "shopping list" },
    { "start [rank]", "level up at the station, up to the rank if given (also the station's Start levelling button); leaving the station stops it" },
    { "info", "your inspiration bonus, XP per craft, and what the game reports" },
    { "price", "list overrides; price <item> <gold|clear> sets or removes one; price clear removes all" },
    { "set", "<name> <value>: settings (no value lists them)" },
}

function Commands.Help()
    local shared = TrainerSlash and TrainerSlash.command
    Core.Print("Commands (%s <command>%s):", NS.slash,
        shared and string.format(", or %s %s <command>", shared, NS.slashWords[1]) or "")
    for _, h in ipairs(HELP) do Core.Print("  %s - %s", h[1], h[2]) end
    for name, extra in pairs(NS.extraCommands or {}) do Core.Print("  %s - %s", name, extra.help or "") end
end

function Commands.Handle(text)
    local args = Core.SplitWords(text)
    local cmd = (args[1] or "plan"):lower()
    local fn = handlers[cmd] or (NS.extraCommands and NS.extraCommands[cmd] and NS.extraCommands[cmd].fn)
    if not fn then return Commands.Help() end
    if TAKES_TARGET[cmd] and args[2] and not setTarget(args[2]) then
        return Core.Print("%s %s takes a target rank, e.g. %s %s 30.", NS.slash, cmd, NS.slash, cmd)
    end
    local ok, err = pcall(fn, args)
    if not ok then Core.Print("|cFF4040Error:|r %s", tostring(err)) end
end

-- The shared command. Every Trainer addon adds itself to TrainerSlash, a global they share; the
-- first to load creates the dispatcher and installs it as /train, or as /trainer when another addon
-- already owns /train (that addon keeps it). Later addons reuse the same dispatcher.
local SHARED_COMMANDS = { "/train", "/trainer" }

local function installShared()
    local reg = TrainerSlash or { entries = {} }
    TrainerSlash = reg
    reg.entries[#reg.entries + 1] = {
        name = NS.name, title = NS.title, words = NS.slashWords or {}, craftingType = NS.craftingType,
        slash = NS.slash, handle = Commands.Handle,
    }
    table.sort(reg.entries, function(a, b) return a.name < b.name end)
    if not reg.dispatch then
        local pick = NS.SharedSlash.Pick
        reg.dispatch = function(text)
            local entry, rest = pick(reg.entries, text, GetCraftingInteractionType())
            if entry then return entry.handle(rest) end
            local ways = {}
            for _, e in ipairs(reg.entries) do
                ways[#ways + 1] = string.format("%s %s <command> (or %s <command>)", reg.command, e.words[1] or "", e.slash)
            end
            Core.Print("Which craft? %s. At a station, %s <command> picks it.", table.concat(ways, "; "), reg.command)
        end
    end
    if not reg.command then
        for _, cmd in ipairs(SHARED_COMMANDS) do
            local owner = SLASH_COMMANDS[cmd]
            if owner == nil or owner == reg.dispatch then
                SLASH_COMMANDS[cmd] = reg.dispatch
                reg.command = cmd
                break
            end
        end
    end
end

-- Once per session, after login: say so when /train belonged to another addon.
local function onPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(NS.name .. "Slash", EVENT_PLAYER_ACTIVATED)
    local reg = TrainerSlash
    if not reg or reg.told or reg.command == SHARED_COMMANDS[1] then return end
    reg.told = true
    if reg.command then
        Core.Print("%s belongs to another addon; use %s (or %s) instead.", SHARED_COMMANDS[1], reg.command, NS.slash)
    else
        Core.Print("%s and %s belong to other addons; use %s.", SHARED_COMMANDS[1], SHARED_COMMANDS[2], NS.slash)
    end
end

function Commands.Init()
    SLASH_COMMANDS[NS.slash] = Commands.Handle
    installShared()
    EVENT_MANAGER:RegisterForEvent(NS.name .. "Slash", EVENT_PLAYER_ACTIVATED, onPlayerActivated)
end
