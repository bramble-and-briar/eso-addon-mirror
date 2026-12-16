-- Guild Dues: Settings > Add-Ons > Guild Dues. Console dropdowns only pick; a button acts.

local DU = ESOC_GuildDues
local Settings = {}
DU.Settings = Settings

local page
local typedName = ""

local function refresh()
    if page then pcall(function() page:UpdateControls() end) end
end

local function pick(item)
    if type(item) == "table" then return item.data end
    return item
end

local function chosen()
    local id = DU.selectedGuild
    for _, guildId in ipairs(DU.MyGuilds()) do
        if guildId == id then return id end
    end
    DU.selectedGuild = DU.MyGuilds()[1]
    return DU.selectedGuild
end

local function guild()
    local id = chosen()
    return id and DU.Guild(id) or nil
end

local function isOfficer()
    local g = guild()
    return g ~= nil and g.officer.on
end

local function rankItems()
    local items = { { name = "Not set", data = 0 } }
    local id = chosen()
    if id then
        for i, name in ipairs(DU.Ranks.RankNames(id)) do items[#items + 1] = { name = i .. ". " .. name, data = i } end
    end
    return items
end

local function rankText(index)
    if not index or index == 0 then return "Not set" end
    local name = DU.Ranks.RankNames(chosen())[index]
    return name and (index .. ". " .. name) or "Not set"
end

-- Puts the dues line into the guild's About Us, replacing an old one.
local function writeAboutUs()
    local id = chosen()
    local amount, period, _, dueDays, options = DU.Rules.For(id)
    if not amount then DU.Alert("set the dues amount above first.") return end
    local line = DU.Rules.Line(amount, period, dueDays, options)
    if DU.Safe(DoesPlayerHaveGuildPermission, id, GUILD_PERMISSION_DESCRIPTION_EDIT) ~= true then
        DU.Alert("your rank can't edit About Us. Ask an officer to add this line: " .. line)
        return
    end
    local lines = {}
    for line in string.gmatch((DU.Safe(GetGuildDescription, id) or "") .. "\n", "(.-)\n") do
        if not DU.Rules.Parse(line) then lines[#lines + 1] = line end
    end
    while lines[#lines] == "" do lines[#lines] = nil end
    lines[#lines + 1] = line
    if pcall(SetGuildDescription, id, table.concat(lines, "\n")) then
        DU.Alert("dues line added to About Us. Every member's Guild Dues add-on will now use it.")
    else
        DU.Alert("the game wouldn't change About Us. Add this line yourself: " .. line)
    end
end

-- A longer way to pay, typed as "75k for 4" (4 of the guild's periods). Slot 1 or 2.
local function optionText(slot)
    local g = guild()
    local option = g and g.setup.extra and g.setup.extra[slot]
    if not option or (option.amount or 0) <= 0 then return "" end
    return DU.Gold(option.amount) .. " for " .. option.periods
end

local function setOption(slot, text)
    local g = guild()
    if not g then return end
    g.setup.extra = g.setup.extra or {}
    text = string.lower(tostring(text or ""))
    if string.match(text, "^%s*$") or string.match(text, "^%s*0%s*$") then
        g.setup.extra[slot] = { periods = 0, amount = 0 }
        return
    end
    local number, count = string.match(text, "^%s*(.-)%s+for%s+(%d+)")
    local amount = number and DU.ParseGold(number)
    count = tonumber(count)
    if not amount or amount <= 0 or not count or count < 2 then
        DU.Alert("type it like 75k for 4 (75,000 gold for 4 " .. (g.setup.period or "week") .. "s). Leave it empty for none.")
        return
    end
    g.setup.extra[slot] = { periods = count, amount = amount }
end

-- Choices for the due day: weekdays for weekly dues, days of the month, or weeks into the year.
local function dueItems()
    local g = guild()
    local period = g and select(2, DU.Rules.For(chosen())) or "week"
    local items = {}
    if period == "week" then
        for i, day in ipairs(DU.Rules.WEEKDAYS) do
            items[#items + 1] = { name = day[2] .. (i == 1 and " (trader change day)" or ""), data = i - 1 }
        end
    elseif period == "month" then
        for day = 1, 28 do items[#items + 1] = { name = "Day " .. day .. " of the month", data = day - 1 } end
    else
        for _, days in ipairs({ 7, 14, 30, 60, 90 }) do items[#items + 1] = { name = days .. " days into the year", data = days } end
    end
    return items
end

local function dueText()
    local id = chosen()
    if not id then return "" end
    local _, period, _, dueDays = DU.Rules.For(id)
    for _, item in ipairs(dueItems()) do
        if item.data == dueDays then return item.name end
    end
    return (dueDays or 0) .. " days in"
end

local function officerSummary()
    local id = chosen()
    if not id then return "You're not in a guild." end
    local g = DU.Guild(id)
    if not g.officer.on then
        return "Only the officer who collects dues needs to turn this on. Members pay into the guild bank; "
            .. "anyone who hasn't paid by the due day gets a bill in the mail."
    end
    local amount, period, source = DU.Rules.For(id)
    if not amount then return "Type the dues amount below." end
    local report = DU.Ranks.Report(id)
    local lines = {
        "Dues " .. DU.Rules.Describe(amount, period) .. (source == "guild" and " (from About Us)" or "")
            .. ", due " .. DU.DayText(report.dueTime) .. ".",
        report.paid .. " paid, " .. report.waitingCount .. " not due yet, " .. report.late .. " late, "
            .. report.unpaid .. " not paid.",
    }
    if report.problem then lines[#lines + 1] = DU.Colour(DU.RED, report.problem) end
    if report.warning then lines[#lines + 1] = DU.Colour(DU.YELLOW, report.warning) end
    if g.officer.billsOn then
        local item = DU.Bills.PickItem()
        lines[#lines + 1] = #DU.Bills.Recipients(report) .. " bills to send now. Receipt item: "
            .. (item and (item.name .. " (you have " .. item.count .. ")") or DU.Colour(DU.RED, "none, keep some crafting material on you"))
        if g.lastPostage then lines[#lines + 1] = "Postage per bill: about " .. DU.Gold(g.lastPostage) .. " gold, paid by you." end
    end
    if (g.collected or 0) > 0 then lines[#lines + 1] = "Paid by bill, not yet in the guild bank: " .. DU.Gold(g.collected) end
    return table.concat(lines, "\n")
end

local function createSettings(LHAS)
    page = LHAS:AddAddon(DU.TITLE, { allowRefresh = true })
    local options = DU.sv.options
    local function officerOff() return not isOfficer() end
    local function sendBills()
        local started, why = DU.Bills.SendAll(chosen(), function(sent, failed, reason)
            DU.Alert(sent .. " bills sent" .. (failed > 0 and (", " .. failed .. " failed (see the report's Log)") or "")
                .. (reason and (". Stopped: " .. reason) or "") .. ".")
            refresh()
        end)
        if not started then DU.Alert(why or "couldn't send bills.") end
    end
    page:AddSettings({
        { type = LHAS.ST_SECTION, label = "My dues" },
        { type = LHAS.ST_LABEL, label = function()
            local ok, text = pcall(DU.Pay.Summary)
            return ok and text or ""
        end },
        { type = LHAS.ST_CHECKBOX, label = "Remind me at login",
            tooltip = "Lists any guild whose dues you haven't paid yet.",
            getFunction = function() return options.remindAtLogin end,
            setFunction = function(value) options.remindAtLogin = value end },
        { type = LHAS.ST_CHECKBOX, label = "Ask me at the guild bank",
            tooltip = "Opening a guild bank you owe asks 'Pay now?'. One press of A pays. Nothing is ever paid without that press.",
            getFunction = function() return options.askAtBank end,
            setFunction = function(value) options.askAtBank = value end },

        { type = LHAS.ST_SECTION, label = "Collecting dues (officer)" },
        { type = LHAS.ST_DROPDOWN, label = "Guild",
            items = function()
                local items = {}
                for _, id in ipairs(DU.MyGuilds()) do items[#items + 1] = { name = DU.Safe(GetGuildName, id) or "?", data = id } end
                if #items == 0 then items[1] = { name = "No guilds", data = false } end
                return items
            end,
            getFunction = function()
                local id = chosen()
                return id and DU.Safe(GetGuildName, id) or "No guilds"
            end,
            setFunction = function(_, _, item)
                DU.selectedGuild = pick(item) or DU.selectedGuild
                refresh()
            end },
        { type = LHAS.ST_CHECKBOX, label = "Remind me about this guild",
            getFunction = function() local g = guild() return g ~= nil and g.remind end,
            setFunction = function(value) local g = guild() if g then g.remind = value end end },
        { type = LHAS.ST_CHECKBOX, label = "I collect dues for this guild",
            tooltip = "One officer per guild. Turns on the dues report, bills to late members and rank changes.",
            getFunction = isOfficer,
            setFunction = function(value) local g = guild() if g then g.officer.on = value end refresh() end },
        { type = LHAS.ST_LABEL, label = function()
            local ok, text = pcall(officerSummary)
            return ok and text or ""
        end },
        { type = LHAS.ST_EDIT, label = "Dues amount",
            tooltip = "Type any amount, like 20k or 20000. A dues line in the guild's About Us wins if it has one.",
            disable = officerOff,
            getFunction = function()
                local g = guild()
                return g and DU.Gold(g.setup.amount or 0) or "0"
            end,
            setFunction = function(text)
                local g = guild()
                local amount = DU.ParseGold(text)
                if g and amount then g.setup.amount = amount else DU.Alert("enter an amount like 20k or 20000") end
                refresh()
            end },
        { type = LHAS.ST_DROPDOWN, label = "Paid every",
            disable = officerOff,
            items = { { name = "week", data = "week" }, { name = "month", data = "month" }, { name = "year", data = "year" } },
            getFunction = function()
                local g = guild()
                return g and g.setup.period or "week"
            end,
            setFunction = function(_, _, item)
                local g = guild()
                if g then g.setup.period = pick(item) or "week" g.officer.dueDays = nil end
                refresh()
            end },
        { type = LHAS.ST_EDIT, label = "Longer option 1",
            tooltip = "Lets members pay for longer at once, often for less. Type it like 75k for 4: 75,000 gold for 4 periods. Leave it empty for none.",
            disable = officerOff,
            getFunction = function() return optionText(1) end,
            setFunction = function(text) setOption(1, text) refresh() end },
        { type = LHAS.ST_EDIT, label = "Longer option 2",
            tooltip = "A second longer option, like 800k for 52. Leave it empty for none.",
            disable = officerOff,
            getFunction = function() return optionText(2) end,
            setFunction = function(text) setOption(2, text) refresh() end },
        { type = LHAS.ST_DROPDOWN, label = "Due by",
            tooltip = "Members who haven't paid by the end of this day are late and get a bill.",
            disable = officerOff,
            items = dueItems,
            getFunction = dueText,
            setFunction = function(_, _, item)
                local g = guild()
                if g then g.officer.dueDays = pick(item) end
                refresh()
            end },
        { type = LHAS.ST_BUTTON, label = "Dues report", buttonText = "Open",
            tooltip = "Who paid and when, rank changes, an 8-period track record and a log. Y sends bills, X changes a rank.",
            disable = officerOff,
            clickHandler = function() DU.Screen.Open() end },
        { type = LHAS.ST_BUTTON, label = "Put the dues line in About Us", buttonText = "Add",
            tooltip = "Adds a line like 'Dues: 20,000 gold weekly (or 75,000 for 4 weeks), due Friday, paid into the guild bank' to About Us, so every member can see it and members with the add-on get reminded.",
            disable = officerOff,
            clickHandler = writeAboutUs },

        { type = LHAS.ST_SECTION, label = "Bills for late members" },
        { type = LHAS.ST_CHECKBOX, label = "Bill members who are late",
            tooltip = "After the due day, members who haven't paid get a C.O.D. bill in the mail. Each bill carries one cheap crafting material as a receipt, and you pay the postage. The gold comes to you; the add-on offers to deposit it at the guild bank.",
            disable = officerOff,
            getFunction = function() local g = guild() return g ~= nil and g.officer.billsOn end,
            setFunction = function(value) local g = guild() if g then g.officer.billsOn = value end refresh() end },
        { type = LHAS.ST_SLIDER, label = "Days to pay a bill", min = 0, max = 14, step = 1, format = "%d",
            tooltip = "After this many days an unpaid bill counts as not paid, and the member can be moved down. With bills off, it's the days after the due day instead.",
            disable = officerOff,
            getFunction = function() local g = guild() return g and g.officer.billDays or 3 end,
            setFunction = function(value) local g = guild() if g then g.officer.billDays = value end end },
        { type = LHAS.ST_DROPDOWN, label = "Who can get a bill",
            disable = officerOff,
            items = function()
                local items = {}
                for _, key in ipairs(DU.Bills.WHO) do items[#items + 1] = { name = DU.Bills.WHO_TEXT[key], data = key } end
                return items
            end,
            getFunction = function() local g = guild() return DU.Bills.WHO_TEXT[g and g.officer.billWho or "everyone"] end,
            setFunction = function(_, _, item) local g = guild() if g then g.officer.billWho = pick(item) or "everyone" end refresh() end },
        { type = LHAS.ST_BUTTON, label = "Send bills to late members now", buttonText = "Send",
            tooltip = "Checks the guild bank first, then bills everyone still not paid, a few seconds apart.",
            disable = function() return officerOff() or DU.Bills.Busy() end,
            clickHandler = sendBills },
        { type = LHAS.ST_BUTTON, label = "Stop sending bills", buttonText = "Stop",
            disable = function() return not DU.Bills.Busy() end,
            clickHandler = function() DU.Bills.Stop() refresh() end },
        { type = LHAS.ST_CHECKBOX, label = "Send bills automatically",
            tooltip = "When you log in, and every hour while you play, bills anyone late. Only works while you're logged in.",
            disable = officerOff,
            getFunction = function() local g = guild() return g ~= nil and g.officer.autoBills end,
            setFunction = function(value) local g = guild() if g then g.officer.autoBills = value end end },

        { type = LHAS.ST_SECTION, label = "Ranks" },
        { type = LHAS.ST_DROPDOWN, label = "Paid rank (trader access)", items = rankItems,
            disable = officerOff,
            getFunction = function() local g = guild() return rankText(g and g.officer.paidRank) end,
            setFunction = function(_, _, item) local g = guild() if g then g.officer.paidRank = pick(item) or 0 end refresh() end },
        { type = LHAS.ST_DROPDOWN, label = "Unpaid rank", items = rankItems,
            disable = officerOff,
            getFunction = function() local g = guild() return rankText(g and g.officer.unpaidRank) end,
            setFunction = function(_, _, item) local g = guild() if g then g.officer.unpaidRank = pick(item) or 0 end refresh() end },
        { type = LHAS.ST_BUTTON, label = "Make every rank change now", buttonText = "Change",
            tooltip = "Members at the unpaid rank who've paid move up. Members at the paid rank whose bill went unpaid for its days, or was sent back, move down. Nobody else is touched. Stops if more than half the paid rank would move down.",
            disable = function() return officerOff() or DU.Ranks.Busy() end,
            clickHandler = function() DU.Ranks.ApplyAll(chosen(), false) end },
        { type = LHAS.ST_CHECKBOX, label = "Change ranks automatically",
            tooltip = "When you log in, and every hour while you play, makes the rank changes without asking. Only works while you're logged in. Every change is in the report's Log.",
            disable = officerOff,
            getFunction = function() local g = guild() return g ~= nil and g.officer.auto end,
            setFunction = function(value) local g = guild() if g then g.officer.auto = value end end },

        { type = LHAS.ST_SECTION, label = "One member" },
        { type = LHAS.ST_EDIT, label = "Member",
            tooltip = "Type an @name.",
            disable = officerOff,
            getFunction = function() return typedName end,
            setFunction = function(text)
                typedName = text or ""
                if typedName ~= "" and string.sub(typedName, 1, 1) ~= "@" then typedName = "@" .. typedName end
                refresh()
            end },
        { type = LHAS.ST_BUTTON, label = "Mark them paid this period", buttonText = "Mark paid",
            tooltip = "For dues paid some other way, such as gold handed over in person.",
            disable = function() return officerOff() or typedName == "" end,
            clickHandler = function()
                local amount, period = DU.Rules.For(chosen())
                if not amount then DU.Alert("set the dues amount first.") return end
                guild().marked[typedName] = DU.Rules.Current(period)
                DU.Alert(typedName .. " marked paid this " .. period .. ".")
            end },
        { type = LHAS.ST_BUTTON, label = "Excuse them from dues (or undo)", buttonText = "Switch",
            tooltip = "Excused members get no bills and are never moved down: officers, friends of the guild and so on.",
            disable = function() return officerOff() or typedName == "" end,
            clickHandler = function()
                local g = guild()
                local key = string.lower(typedName)
                g.exempt[key] = not g.exempt[key] or nil
                DU.Alert(typedName .. (g.exempt[key] and " is excused from dues." or " pays dues again."))
            end },

        { type = LHAS.ST_SECTION, label = "Options" },
        { type = LHAS.ST_CHECKBOX, label = "Only exact dues amounts count",
            tooltip = "On: a deposit counts as dues only if it's exactly a dues amount or a whole number of one (40,000 is two weeks of 20,000). Raffle tickets and donations don't count; they're listed on the report's 'Other deposits' tab. Off: any deposit counts, and part payments add up.",
            disable = officerOff,
            getFunction = function() local g = guild() return g ~= nil and g.officer.exactOnly ~= false end,
            setFunction = function(value) local g = guild() if g then g.officer.exactOnly = value end refresh() end },
        { type = LHAS.ST_EDIT, label = "Smallest deposit that counts",
            tooltip = "Only used when 'Only exact dues amounts count' is off. Deposits under this amount aren't counted as dues. 0 counts every deposit.",
            disable = function() local g = guild() return officerOff() or (g ~= nil and g.officer.exactOnly ~= false) end,
            getFunction = function() local g = guild() return g and DU.Gold(g.officer.minDeposit or 0) or "0" end,
            setFunction = function(text)
                local g = guild()
                local amount = DU.ParseGold(text)
                if g and amount then g.officer.minDeposit = amount end
                refresh()
            end },
        { type = LHAS.ST_SLIDER, label = "Trader week starts Tuesday at (UTC hour)", min = 0, max = 23, step = 1, format = "%d",
            tooltip = "Weekly dues run from one trader change to the next. 14 means 14:00 UTC.",
            getFunction = function() return options.weekHour end,
            setFunction = function(value) options.weekHour = value end },
    })
end

function Settings.Install()
    local LHAS = LibHarvensAddonSettings
    if LHAS and LHAS.AddAddon then createSettings(LHAS) end
end
