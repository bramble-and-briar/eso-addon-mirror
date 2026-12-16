-- Guild Dues: paying, the mailbox and the guild bank.
-- Member (optional add-on): a reminder at login, and at a banker's guild bank "Pay 20,000 dues now?".
-- One press of A deposits the gold; nothing is paid without that press. Deposits made by hand count too.
-- Unpaid bills in the mailbox are pointed out.
-- Officer: opening the mailbox checks it for bill payments and returned bills. At the guild bank the
-- add-on offers to deposit the dues that bills collected by mail.

local DU = ESOC_GuildDues
local Pay = {}
DU.Pay = Pay

local PAY_DIALOG = "ESOC_GUILD_DUES_PAY"
local DEPOSIT_DIALOG = "ESOC_GUILD_DUES_DEPOSIT"
local asked = {}         -- guild ids already asked about at this bank visit
local pending            -- { guildId, kind = "member" or "officer" } while a deposit we offered is on its way
local toldBills = false

local function myGold()
    return DU.Safe(GetCurrencyAmount, CURT_MONEY, CURRENCY_LOCATION_CHARACTER) or 0
end

local function canDeposit(guildId)
    return DU.Safe(DoesPlayerHaveGuildPermission, guildId, GUILD_PERMISSION_BANK_DEPOSIT) == true
        and DU.Safe(DoesGuildHavePrivilege, guildId, GUILD_PRIVILEGE_BANK_DEPOSIT) ~= false
end

-- My dues state for a guild, or nil if it has no dues.
function Pay.Mine(guildId)
    local amount, period, source, dueDays, options = DU.Rules.For(guildId)
    if not amount then return nil end
    local guild = DU.Guild(guildId)
    local number = DU.Rules.Current(period)
    return {
        guildId = guildId, guild = guild, amount = amount, period = period, source = source, options = options,
        state = guild.mine, due = DU.Rules.DueTime(period, number, dueDays),
        owed = DU.Ledger.Owed(guild.mine, period, amount),
    }
end

-- One line per guild for the Settings page.
function Pay.Summary()
    local lines = {}
    for _, guildId in ipairs(DU.MyGuilds()) do
        local name = DU.Safe(GetGuildName, guildId) or "?"
        local mine = Pay.Mine(guildId)
        if not mine then
            lines[#lines + 1] = name .. ": no dues set"
        else
            local text = name .. ": " .. DU.Rules.Describe(mine.amount, mine.period)
            if mine.owed == 0 then
                text = text .. DU.Colour(DU.GREEN, " - paid until " .. DU.Rules.EndText(mine.period, mine.state.through))
            else
                local late = DU.Now() > mine.due
                text = text .. DU.Colour(late and DU.RED or DU.YELLOW, " - " .. DU.Gold(mine.owed) .. (late and " was due " or " due ") .. DU.DayText(mine.due))
            end
            if not mine.guild.remind then text = text .. DU.Colour(DU.GREY, " (no reminders)") end
            lines[#lines + 1] = text
        end
    end
    if #lines == 0 then return "You're not in a guild." end
    return table.concat(lines, "\n")
end

function Pay.RemindAll()
    if not DU.sv.options.remindAtLogin then return end
    local due = {}
    for _, guildId in ipairs(DU.MyGuilds()) do
        local mine = Pay.Mine(guildId)
        if mine and mine.owed > 0 and mine.guild.remind then
            due[#due + 1] = DU.Safe(GetGuildName, guildId) .. " " .. DU.Gold(mine.owed) .. " (due " .. DU.DayText(mine.due) .. ")"
        end
    end
    if #due > 0 then
        DU.Alert("dues to pay: " .. table.concat(due, ", ") .. ". Pay at any banker's guild bank.")
    end
end

-- Records gold I put into a guild bank, however I did it.
function Pay.Record(guildId, amount)
    local mine = Pay.Mine(guildId)
    if not mine then return end
    DU.Ledger.Add(mine.state, mine.period, mine.amount, DU.Now(), amount, mine.options)
    if mine.state.through and mine.state.through >= DU.Rules.Current(mine.period) then
        DU.Alert(DU.Safe(GetGuildName, guildId) .. " dues paid until " .. DU.Rules.EndText(mine.period, mine.state.through) .. ".")
    end
end

function Pay.MarkPaid(guildId)
    local mine = Pay.Mine(guildId)
    if not mine then return false end
    local now = DU.Rules.Current(mine.period)
    if not mine.state.through or mine.state.through < now then mine.state.through = now end
    mine.state.carry = 0
    return true
end

-- The next guild I still owe, other than this one, so I can be told to switch to it.
local function nextOwed(exceptId)
    for _, guildId in ipairs(DU.MyGuilds()) do
        if guildId ~= exceptId then
            local mine = Pay.Mine(guildId)
            if mine and mine.owed > 0 and mine.guild.remind and canDeposit(guildId) then
                return DU.Safe(GetGuildName, guildId)
            end
        end
    end
end

-- Unpaid dues bills in my own mailbox (sent by any guild's officer with this add-on).
function Pay.MyBills()
    local count, total = 0, 0
    local mailId = DU.Safe(GetNextMailId)
    local guard = 0
    while mailId and guard < 200 do
        guard = guard + 1
        local _, _, subject, _, _, _, _, returned, _, _, cod = DU.Safe(GetMailItemInfo, mailId)
        if subject and string.sub(subject, 1, 5) == "Dues:" and not returned and (cod or 0) > 0 then
            count = count + 1
            total = total + cod
        end
        mailId = DU.Safe(GetNextMailId, mailId)
    end
    return count, total
end

local function onInbox()
    pcall(DU.Bills.Scan)
    if not toldBills then
        local count, total = Pay.MyBills()
        if count > 0 then
            toldBills = true
            DU.Alert(count .. " dues bill" .. (count == 1 and "" or "s") .. " to pay (" .. DU.Gold(total)
                .. " gold). Open the mail and take the item to pay.")
        end
    end
end

local function deposit(guildId, amount, kind)
    if DU.Safe(GetSelectedGuildBankId) ~= guildId then
        DU.Alert("switch the guild bank back to " .. (DU.Safe(GetGuildName, guildId) or "that guild") .. " first.")
        return
    end
    if kind == "officer" then amount = math.min(amount, myGold()) end
    if amount <= 0 or myGold() < amount then
        DU.Alert("you have " .. DU.Gold(myGold()) .. " gold on this character, not enough for " .. DU.Gold(amount) .. ".")
        return
    end
    pending = { guildId = guildId, kind = kind }
    if not pcall(TransferCurrency, CURT_MONEY, amount, CURRENCY_LOCATION_CHARACTER, CURRENCY_LOCATION_GUILD_BANK) then
        pending = nil
        DU.Alert("the game wouldn't make the deposit. You can deposit the gold yourself from the guild bank.")
    end
end

local function registerDialogs()
    if not ZO_Dialogs_RegisterCustomDialog then return end
    ZO_Dialogs_RegisterCustomDialog(PAY_DIALOG, {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = "Guild Dues" },
        mainText = { text = "<<1>>" },
        buttons = {
            -- One button per way to pay; the text above says which button is which
            {
                text = "Pay choice 1", keybind = "DIALOG_PRIMARY",
                callback = function(dialog) deposit(dialog.data.guildId, dialog.data.choices[1].amount, "member") end,
            },
            {
                text = "Pay choice 2", keybind = "DIALOG_SECONDARY",
                visible = function(dialog) return dialog.data.choices[2] ~= nil end,
                callback = function(dialog) deposit(dialog.data.guildId, dialog.data.choices[2].amount, "member") end,
            },
            {
                text = "Pay choice 3", keybind = "DIALOG_TERTIARY",
                visible = function(dialog) return dialog.data.choices[3] ~= nil end,
                callback = function(dialog) deposit(dialog.data.guildId, dialog.data.choices[3].amount, "member") end,
            },
            { text = "Not now", keybind = "DIALOG_NEGATIVE" },
        },
    })
    ZO_Dialogs_RegisterCustomDialog(DEPOSIT_DIALOG, {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = "Guild Dues" },
        mainText = { text = "<<1>>" },
        buttons = {
            {
                text = "Deposit", keybind = "DIALOG_PRIMARY",
                callback = function(dialog) deposit(dialog.data.guildId, dialog.data.amount, "officer") end,
            },
            {
                text = "Already done", keybind = "DIALOG_SECONDARY",
                callback = function(dialog)
                    DU.Guild(dialog.data.guildId).collected = 0
                    DU.Alert("collected dues cleared.")
                end,
            },
            { text = "Not now", keybind = "DIALOG_NEGATIVE" },
        },
    })
end

-- The member's question for a guild, or nil if nothing is owed there.
function Pay.Offer(guildId)
    local mine = Pay.Mine(guildId)
    if not mine or mine.owed == 0 or not mine.guild.remind or not canDeposit(guildId) then return nil end
    local name = DU.Safe(GetGuildName, guildId) or "this guild"
    -- Choice 1 is this period (less any part already paid); then the guild's longer options, up to three in all
    local choices = { { periods = 1, amount = mine.owed } }
    for _, option in ipairs(mine.options or {}) do
        if option.periods > 1 and #choices < 3 then choices[#choices + 1] = option end
    end
    local text = name .. " dues are due " .. DU.DayText(mine.due) .. ". Pay into the guild bank now?\n"
    for i, choice in ipairs(choices) do
        text = text .. "\nChoice " .. i .. ": " .. DU.Gold(choice.amount) .. " gold for " .. DU.Rules.Length(mine.period, choice.periods)
    end
    text = text .. "\n\nYou have " .. DU.Gold(myGold()) .. " gold."
    return { guildId = guildId, choices = choices, period = mine.period, text = text }
end

-- The officer's question: deposit the dues bills collected by mail.
function Pay.OfficerOffer(guildId)
    local guild = DU.Guild(guildId)
    if not guild.officer.on or (guild.collected or 0) <= 0 or not canDeposit(guildId) then return nil end
    local name = DU.Safe(GetGuildName, guildId) or "this guild"
    local text = "Bills have collected " .. DU.Gold(guild.collected) .. " gold of " .. name .. " dues by mail.\n\n"
        .. "Deposit it into the guild bank now?\n\nYou have " .. DU.Gold(myGold()) .. " gold on this character."
    return { guildId = guildId, amount = guild.collected, text = text }
end

local function offer(guildId)
    if not guildId or guildId == 0 or asked[guildId] then return end
    asked[guildId] = true
    -- The officer's collected dues first; their own dues are offered at the next visit
    local data = Pay.OfficerOffer(guildId)
    if data then
        pcall(ZO_Dialogs_ShowPlatformDialog, DEPOSIT_DIALOG, data, { mainTextParams = { data.text } })
        return
    end
    data = DU.sv.options.askAtBank and Pay.Offer(guildId)
    if data then pcall(ZO_Dialogs_ShowPlatformDialog, PAY_DIALOG, data, { mainTextParams = { data.text } }) end
end

local function onCurrency(_, currency, location, newAmount, oldAmount, reason)
    if currency ~= CURT_MONEY or location ~= CURRENCY_LOCATION_CHARACTER then return end
    if reason ~= CURRENCY_CHANGE_REASON_GUILD_BANK_DEPOSIT then return end
    local amount = (oldAmount or 0) - (newAmount or 0)
    if amount <= 0 then return end
    local guildId = (pending and pending.guildId) or DU.Safe(GetSelectedGuildBankId)
    local kind = pending and pending.kind or "member"
    pending = nil
    if not guildId or guildId == 0 then return end
    if kind == "officer" then
        local guild = DU.Guild(guildId)
        guild.collected = math.max(0, (guild.collected or 0) - amount)
        DU.Log(guild, "deposited " .. DU.Gold(amount) .. " of dues collected by bills")
        DU.Alert(guild.collected > 0 and (DU.Gold(guild.collected) .. " collected dues still to deposit.") or "collected dues are all in the guild bank.")
        return
    end
    Pay.Record(guildId, amount)
    local nextName = nextOwed(guildId)
    if nextName then zo_callLater(function() DU.Alert("next: switch the guild bank to " .. nextName .. " to pay its dues.") end, 2500) end
end

function Pay.Install()
    registerDialogs()
    local name = DU.NAME .. "Pay"
    EVENT_MANAGER:RegisterForEvent(name, EVENT_CURRENCY_UPDATE, onCurrency)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_MAIL_INBOX_UPDATE, onInbox)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_OPEN_GUILD_BANK, function() asked = {} end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_CLOSE_GUILD_BANK, function() asked = {} end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_GUILD_BANK_ITEMS_READY, function()
        -- Wait a moment so the game's own guild bank screen is up before asking
        zo_callLater(function() offer(DU.Safe(GetSelectedGuildBankId)) end, 600)
    end)
end
