-- Guild Manager: Settings > Add-Ons > Guild Manager. Console dropdowns only pick; a button acts.

local GM = ESOC_GuildManager
local Settings = {}
GM.Settings = Settings

local page
local typedName = ""
local awayDays = 30

local function refresh()
    if page then pcall(function() page:UpdateControls() end) end
end

local function pick(item)
    if type(item) == "table" then return item.data end
    return item
end

local function chosen()
    local id = GM.selectedGuild
    local list = GM.MyGuilds()
    for _, guildId in ipairs(list) do
        if guildId == id then return id end
    end
    GM.selectedGuild = list[1]
    return GM.selectedGuild
end

local function guild()
    local id = chosen()
    return id and GM.Guild(id) or nil
end

local function off() return chosen() == nil end

local function lockText()
    if chosen() then return nil end
    local names = {}
    for _, entry in ipairs(GM.APPROVED) do
        names[#names + 1] = entry.name .. (entry.euServer and " (EU)" or " (NA)")
    end
    return "Guild Manager only works for officers in these guilds: " .. table.concat(names, ", ")
        .. ". You're not an officer in any of them on this server (" .. tostring(GM.Safe(GetWorldName) or "?") .. "), so it does nothing."
end

local function rightsText()
    local id = chosen()
    if not id then return lockText() end
    local function yes(permission, text)
        return GM.Colour(GM.Can(id, permission) and GM.GREEN or GM.RED, text)
    end
    return "Your rank can: " .. yes(GUILD_PERMISSION_BANK_VIEW_DEPOSIT_HISTORY, "see bank gold (raffle tickets)") .. ", "
        .. yes(GUILD_PERMISSION_SET_MOTD, "edit the Message of the Day") .. ", "
        .. yes(GUILD_PERMISSION_REMOVE, "remove members") .. "."
end

local function raffleSummary()
    local id = chosen()
    if not id then return "" end
    local g = GM.Guild(id)
    local raffle = g.raffle
    if not raffle or raffle.cancelled then return "No raffle running." end
    if raffle.drawn then
        local nextWinner = GM.Raffle.NextUnpaid(g)
        return "Raffle " .. raffle.number .. " drawn " .. GM.DayText(raffle.drawn) .. ". "
            .. (nextWinner and ("Prize still to send: " .. nextWinner.name .. ".") or "Every prize sent.")
    end
    return "Raffle " .. raffle.number .. " running, draw " .. GM.TimeText(raffle.drawAt) .. ". Open the screen to see tickets."
end

local function prizeSetting(slot)
    return {
        type = LibHarvensAddonSettings.ST_EDIT, label = "Prize " .. slot,
        tooltip = "Type 50% for a share of the ticket gold, 25k for a fixed amount of gold, or an item's name (you mail it from your backpack). Leave empty for none. Prizes are drawn in order.",
        disable = off,
        getFunction = function() local g = guild() return g and g.raffleSetup.prizes[slot] or "" end,
        setFunction = function(text)
            local g = guild()
            if not g then return end
            text = tostring(text or "")
            if text ~= "" and not GM.Raffle.ParsePrize(text) then GM.Alert("a share must be 1% to 100%.") return end
            g.raffleSetup.prizes[slot] = text
            refresh()
        end,
    }
end

local function rankItems()
    local items = { { name = "None (only my rank and above)", data = 0 } }
    local id = chosen()
    if id then
        for i, name in ipairs(GM.Inactive.RankNames(id)) do items[#items + 1] = { name = i .. ". " .. name .. " and above", data = i } end
    end
    return items
end

local function say(ok, message)
    GM.Alert(message or (ok and "done." or "couldn't do that."))
    refresh()
end

local function createSettings(LHAS)
    page = LHAS:AddAddon(GM.TITLE, { allowRefresh = true })
    local settingsList = {
        { type = LHAS.ST_SECTION, label = "Guild" },
        { type = LHAS.ST_DROPDOWN, label = "Guild",
            items = function()
                local items = {}
                for _, id in ipairs(GM.MyGuilds()) do items[#items + 1] = { name = GM.Safe(GetGuildName, id) or "?", data = id } end
                if #items == 0 then items[1] = { name = "None", data = false } end
                return items
            end,
            getFunction = function() local id = chosen() return id and GM.Safe(GetGuildName, id) or "None" end,
            setFunction = function(_, _, item) GM.selectedGuild = pick(item) or GM.selectedGuild refresh() end },
        { type = LHAS.ST_LABEL, label = function() local ok, text = pcall(rightsText) return ok and text or "" end },
        { type = LHAS.ST_BUTTON, label = "Guild Manager screen", buttonText = "Open",
            tooltip = "Raffle, tickets, inactive members and a log. LT/RT change tab.",
            disable = off, clickHandler = function() GM.Screen.Open("Raffle") end },

        { type = LHAS.ST_SECTION, label = "Raffle" },
        { type = LHAS.ST_LABEL, label = function() local ok, text = pcall(raffleSummary) return ok and text or "" end },
        { type = LHAS.ST_EDIT, label = "Ticket price",
            tooltip = "Members buy tickets by depositing gold in the guild bank: a whole number of tickets (2,000 is 2 tickets at 1,000). Other amounts, and dues amounts from About Us, don't count. Changes apply to the next raffle.",
            disable = off,
            getFunction = function() local g = guild() return g and GM.Gold(g.raffleSetup.price or 0) or "0" end,
            setFunction = function(text)
                local g, amount = guild(), GM.ParseGold(text)
                if g and amount and amount > 0 then g.raffleSetup.price = amount else GM.Alert("enter an amount like 1k or 1000.") end
                refresh()
            end },
        { type = LHAS.ST_SLIDER, label = "Days until the draw", min = 1, max = 30, step = 1, format = "%d",
            disable = off,
            getFunction = function() local g = guild() return g and g.raffleSetup.days or 7 end,
            setFunction = function(value) local g = guild() if g then g.raffleSetup.days = value end end },
        { type = LHAS.ST_SLIDER, label = "Draw time (UTC hour)", min = 0, max = 23, step = 1, format = "%d",
            tooltip = "Tickets bought before this hour on the draw day count. 20 means 20:00 UTC.",
            disable = off,
            getFunction = function() local g = guild() return g and g.raffleSetup.drawHour or 20 end,
            setFunction = function(value) local g = guild() if g then g.raffleSetup.drawHour = value end end },
        { type = LHAS.ST_SLIDER, label = "Most tickets in one deposit", min = 0, max = 500, step = 10, format = "%d",
            tooltip = "A bigger deposit isn't counted as tickets (it's probably a donation). 0 means no limit.",
            disable = off,
            getFunction = function() local g = guild() return g and g.raffleSetup.maxTickets or 100 end,
            setFunction = function(value) local g = guild() if g then g.raffleSetup.maxTickets = value end end },
        { type = LHAS.ST_CHECKBOX, label = "One prize per person",
            disable = off,
            getFunction = function() local g = guild() return g ~= nil and g.raffleSetup.onePrizeEach ~= false end,
            setFunction = function(value) local g = guild() if g then g.raffleSetup.onePrizeEach = value end end },
        prizeSetting(1), prizeSetting(2), prizeSetting(3), prizeSetting(4), prizeSetting(5),
        { type = LHAS.ST_BUTTON, label = "Start a raffle", buttonText = "Start",
            tooltip = "Tickets count from now until the draw. Then put it in the Message of the Day or post it in guild chat.",
            disable = function() local g = guild() return not g or GM.Raffle.Running(g) end,
            clickHandler = function() say(GM.Raffle.Start(chosen())) end },
        { type = LHAS.ST_BUTTON, label = "Put the raffle in the Message of the Day", buttonText = "Update",
            tooltip = "Adds or replaces one line starting 'Raffle:'. The rest of the Message of the Day is left alone. Every member sees it, no add-on needed.",
            disable = function() return off() or GM.Raffle.Line(chosen()) == nil end,
            clickHandler = function() say(GM.Announce.SetMotdLine(chosen(), GM.Raffle.LABEL, GM.Raffle.Line(chosen()))) end },
        { type = LHAS.ST_BUTTON, label = "Post the raffle in guild chat", buttonText = "Post",
            tooltip = "Opens guild chat with the raffle news typed in. You press send.",
            disable = function() return off() or GM.Raffle.Line(chosen()) == nil end,
            clickHandler = function()
                local ok, message = GM.Announce.Chat(chosen(), GM.Raffle.Line(chosen()))
                if not ok then GM.Alert(message) end
            end },
        { type = LHAS.ST_BUTTON, label = "Mark the next prize as handed over", buttonText = "Mark",
            tooltip = "For a prize given another way, such as in person.",
            disable = function() local g = guild() return not g or GM.Raffle.NextUnpaid(g) == nil end,
            clickHandler = function() say(GM.Raffle.MarkSent(chosen())) end },
        { type = LHAS.ST_BUTTON, label = "Cancel the raffle", buttonText = "Cancel",
            tooltip = "Stops it without a draw. Ticket gold stays in the guild bank.",
            disable = function() local g = guild() return not g or not GM.Raffle.Running(g) end,
            clickHandler = function() say(GM.Raffle.Cancel(chosen())) end },

        { type = LHAS.ST_SECTION, label = "Inactive members" },
        { type = LHAS.ST_SLIDER, label = "Inactive after (days offline)", min = 7, max = 180, step = 1, format = "%d",
            disable = off,
            getFunction = function() local g = guild() return g and g.inactive.days or 30 end,
            setFunction = function(value) local g = guild() if g then g.inactive.days = value end end },
        { type = LHAS.ST_CHECKBOX, label = "Warn by mail before removing",
            disable = off,
            getFunction = function() local g = guild() return g ~= nil and g.inactive.warn end,
            setFunction = function(value) local g = guild() if g then g.inactive.warn = value end end },
        { type = LHAS.ST_SLIDER, label = "Days to log in after a warning", min = 1, max = 30, step = 1, format = "%d",
            disable = function() local g = guild() return not g or not g.inactive.warn end,
            getFunction = function() local g = guild() return g and g.inactive.warnDays or 7 end,
            setFunction = function(value) local g = guild() if g then g.inactive.warnDays = value end end },
        { type = LHAS.ST_DROPDOWN, label = "Never list these ranks", items = rankItems,
            tooltip = "Your own rank and anyone above it are never listed. This protects more ranks.",
            disable = off,
            getFunction = function()
                local g = guild()
                local rank = g and g.inactive.protectRank or 0
                if rank == 0 then return "None (only my rank and above)" end
                return rank .. ". " .. (GM.Inactive.RankNames(chosen())[rank] or "?") .. " and above"
            end,
            setFunction = function(_, _, item) local g = guild() if g then g.inactive.protectRank = pick(item) or 0 end refresh() end },
        { type = LHAS.ST_BUTTON, label = "Inactive members", buttonText = "Open",
            tooltip = "The list, with warnings and removals.",
            disable = off, clickHandler = function() GM.Screen.Open("Inactive") end },
        { type = LHAS.ST_EDIT, label = "Member",
            tooltip = "Type an @name for the buttons below.",
            disable = off,
            getFunction = function() return typedName end,
            setFunction = function(text)
                typedName = text or ""
                if typedName ~= "" and string.sub(typedName, 1, 1) ~= "@" then typedName = "@" .. typedName end
                refresh()
            end },
        { type = LHAS.ST_SLIDER, label = "Away for (days)", min = 7, max = 180, step = 1, format = "%d",
            disable = off,
            getFunction = function() return awayDays end,
            setFunction = function(value) awayDays = value end },
        { type = LHAS.ST_BUTTON, label = "Mark them away", buttonText = "Away",
            tooltip = "They're skipped until they're back or the days run out. Also clears any warning.",
            disable = function() return off() or typedName == "" end,
            clickHandler = function()
                GM.Inactive.SetAway(chosen(), typedName, awayDays)
                GM.Alert(typedName .. " marked away for " .. awayDays .. " days.")
            end },
        { type = LHAS.ST_BUTTON, label = "Back from being away", buttonText = "Clear",
            disable = function() return off() or typedName == "" end,
            clickHandler = function()
                GM.Inactive.SetAway(chosen(), typedName, 0)
                GM.Alert(typedName .. " is no longer marked away.")
            end },
        { type = LHAS.ST_BUTTON, label = "Never list them (or undo)", buttonText = "Switch",
            tooltip = "For friends of the guild, alts and anyone who should stay however long they're away.",
            disable = function() return off() or typedName == "" end,
            clickHandler = function()
                local g = guild()
                local key = string.lower(typedName)
                g.keep[key] = not g.keep[key] or nil
                GM.Log(g, typedName .. (g.keep[key] and " will never be listed as inactive" or " can be listed as inactive again"))
                GM.Alert(typedName .. (g.keep[key] and " will never be listed." or " can be listed again."))
            end },

        { type = LHAS.ST_SECTION, label = "Announcement" },
        { type = LHAS.ST_EDIT, label = "Message",
            tooltip = "Anything you want to tell the guild, like 'Trial tonight 8pm, whisper me for a spot'.",
            disable = off,
            getFunction = function() local g = guild() return g and g.announcement or "" end,
            setFunction = function(text) local g = guild() if g then g.announcement = text or "" end refresh() end },
        { type = LHAS.ST_BUTTON, label = "Post it in guild chat", buttonText = "Post",
            tooltip = "Opens guild chat with your message typed in. You press send.",
            disable = function() local g = guild() return not g or (g.announcement or "") == "" end,
            clickHandler = function()
                local ok, message = GM.Announce.Chat(chosen(), guild().announcement)
                if not ok then GM.Alert(message) end
            end },
    }
    page:AddSettings(settingsList)
end

function Settings.Install()
    local LHAS = LibHarvensAddonSettings
    if LHAS and LHAS.AddAddon then createSettings(LHAS) end
end
