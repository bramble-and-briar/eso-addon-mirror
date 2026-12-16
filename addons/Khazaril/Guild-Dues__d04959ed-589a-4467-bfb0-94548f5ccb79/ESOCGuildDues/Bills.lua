-- Guild Dues: bills, the final notice. After the due day the officer's add-on mails each member who
-- still hasn't paid a bill: a C.O.D. mail for the dues, with one cheap item attached as a receipt (the
-- game won't send C.O.D. mail without an item). The member opens it and takes the item; the game takes
-- the dues and mails the gold to the officer. Members need no add-on. When the officer opens their mail,
-- the add-on matches each payment to its bill.

local DU = ESOC_GuildDues
local Bills = {}
DU.Bills = Bills

local GAP_MS = 3500          -- between bills, so the game doesn't refuse mail sent too quickly
local BUSY_WAIT_MS = 8000
local MOVE_WAIT_MS = 3000

Bills.WHO = { "everyone", "ranks", "paid" }
Bills.WHO_TEXT = { everyone = "Everyone", ranks = "Paid and unpaid ranks", paid = "Paid rank only" }

local batch  -- the bills being sent: { guildId, list, index, sent, failed, callback }

local function billsOf(guild, name)
    local key = string.lower(name)
    guild.bills[key] = guild.bills[key] or {}
    return guild.bills[key]
end

function Bills.For(guild, name, number)
    local list = guild.bills[string.lower(name)]
    return list and list[number] or nil
end

-- "paid" (within the bill's days to pay), "late", "returned", "sent" (waiting), "overdue", or nil if not billed.
function Bills.Status(guild, bill)
    if not bill then return nil end
    local deadline = Bills.Deadline(guild, bill)
    if bill.paid then return bill.paid <= deadline and "paid" or "late" end
    if bill.returned then return "returned" end
    if DU.Now() <= deadline then return "sent" end
    return "overdue"
end

function Bills.Deadline(guild, bill)
    return bill.sent + (guild.officer.billDays or 3) * 86400
end

-- The receipt item: the cheapest material you have that can be mailed (crafting bag first).
function Bills.PickItem()
    local best
    local function consider(bag, slot)
        local count = DU.Safe(GetSlotStackSize, bag, slot) or 0
        if count < 1 then return end
        if DU.Safe(IsItemBound, bag, slot) or DU.Safe(IsItemPlayerLocked, bag, slot) then return end
        if DU.Safe(IsItemStolen, bag, slot) then return end
        local _, _, maxStack = DU.Safe(GetSlotStackSize, bag, slot)
        if bag ~= BAG_VIRTUAL and (maxStack or 1) <= 1 then return end
        local _, _, value = DU.Safe(GetItemInfo, bag, slot)
        value = value or 0
        if not best or value < best.value or (value == best.value and count > best.count) then
            best = { bag = bag, slot = slot, value = value, count = count, name = DU.Safe(GetItemName, bag, slot) or "item" }
        end
    end
    local slot = DU.Safe(GetNextVirtualBagSlotId)
    local guard = 0
    while slot and guard < 1000 do
        guard = guard + 1
        consider(BAG_VIRTUAL, slot)
        slot = DU.Safe(GetNextVirtualBagSlotId, slot)
    end
    if not best then
        for i = 0, (DU.Safe(GetBagSize, BAG_BACKPACK) or 0) - 1 do consider(BAG_BACKPACK, i) end
    end
    if best then best.name = DU.Safe(zo_strformat, "<<1>>", best.name) or best.name end
    return best
end

local spare -- a receipt item left in the backpack by a bill that didn't send, used for the next one

-- Moves one of the receipt item into an empty backpack slot. callback(item or nil, reason)
function Bills.PrepareItem(callback)
    if spare then
        local item = spare
        spare = nil
        if (DU.Safe(GetSlotStackSize, item.bag, item.slot) or 0) == 1 and DU.Safe(GetItemName, item.bag, item.slot) == item.name then
            return callback(item)
        end
    end
    local source = Bills.PickItem()
    if not source then return callback(nil, "you need some crafting material or other stackable item to attach as a receipt") end
    if source.bag == BAG_BACKPACK and source.count == 1 then return callback({ bag = BAG_BACKPACK, slot = source.slot }) end
    local target = DU.Safe(FindFirstEmptySlotInBag, BAG_BACKPACK)
    if not target then return callback(nil, "your backpack needs one free slot") end
    if not pcall(RequestMoveItem, source.bag, source.slot, BAG_BACKPACK, target, 1) then
        return callback(nil, "the game wouldn't move a " .. source.name .. " into your backpack")
    end
    local waited = 0
    local function check()
        if (DU.Safe(GetSlotStackSize, BAG_BACKPACK, target) or 0) >= 1 then
            return callback({ bag = BAG_BACKPACK, slot = target, name = DU.Safe(GetItemName, BAG_BACKPACK, target) })
        end
        waited = waited + 250
        if waited >= MOVE_WAIT_MS then return callback(nil, "the " .. source.name .. " didn't arrive in your backpack") end
        zo_callLater(check, 250)
    end
    zo_callLater(check, 250)
end

function Bills.Subject(guildId, period, number)
    return "Dues: " .. (DU.Safe(GetGuildName, guildId) or "guild") .. ", " .. period .. " to " .. DU.Rules.EndText(period, number)
end

function Bills.Body(guildId, amount, period, number, deadline)
    return "Your " .. (DU.Safe(GetGuildName, guildId) or "guild") .. " dues for the " .. period .. " to "
        .. DU.Rules.EndText(period, number) .. ": " .. DU.Gold(amount) .. " gold.\n\n"
        .. "To pay, open this mail and take the attachment. The game asks you to pay the C.O.D. of "
        .. DU.Gold(amount) .. " gold. The item is just your receipt.\n\n"
        .. "Please pay by " .. DU.DayText(deadline) .. ". If you've just paid at the guild bank, return this mail; it costs you nothing."
end

-- Members who should get a bill now: past the due day, not paid, not billed yet this period.
function Bills.Recipients(report)
    local guild = report.guild
    local officer = guild.officer
    local list = {}
    if not officer.billsOn or not report.amount or DU.Now() < report.dueTime then return list end
    local me = string.lower(DU.Safe(GetDisplayName) or "")
    for _, row in ipairs(report.rows) do
        local who = officer.billWho or "everyone"
        local wanted = who == "everyone"
            or (who == "paid" and row.rank == officer.paidRank)
            or (who == "ranks" and (row.rank == officer.paidRank or row.rank == officer.unpaidRank))
        if wanted and row.unbilled and string.lower(row.name) ~= me then
            list[#list + 1] = row
        end
    end
    return list
end

function Bills.Busy()
    return batch ~= nil
end

function Bills.Progress()
    if not batch then return nil end
    return batch.index .. " of " .. #batch.list
end

local function finishBatch()
    local done = batch
    batch = nil
    if done.callback then pcall(done.callback, done.sent, done.failed, done.reason) end
end

local sendNext

local function sendOne(row)
    local guildId = batch.guildId
    local guild = DU.Guild(guildId)
    local number = batch.number
    local deadline = DU.Now() + (guild.officer.billDays or 3) * 86400
    Bills.PrepareItem(function(item, reason)
        if not batch then return end
        if not item then
            -- No receipt item means no more bills can go out
            batch.reason = reason
            DU.Log(guild, "bills stopped: " .. reason)
            return finishBatch()
        end
        local subject = Bills.Subject(guildId, batch.period, number)
        local started = DU.Mail.Send(row.name, subject, Bills.Body(guildId, batch.amount, batch.period, number, deadline),
            function(ok, why, postage, busy)
                if not batch then return end
                if not ok then spare = item end
                if ok then
                    billsOf(guild, row.name)[number] = { sent = DU.Now(), amount = batch.amount, subject = subject }
                    guild.usesBills = true
                    batch.sent = batch.sent + 1
                    if postage and postage > 0 then guild.lastPostage = postage end
                    zo_callLater(sendNext, GAP_MS)
                elseif busy and not batch.retried then
                    batch.retried = true
                    batch.index = batch.index - 1
                    zo_callLater(sendNext, BUSY_WAIT_MS)
                else
                    batch.failed = batch.failed + 1
                    DU.Log(guild, "bill to " .. row.name .. " not sent: " .. tostring(why))
                    zo_callLater(sendNext, GAP_MS)
                end
            end, { cod = batch.amount, item = item })
        if not started then
            spare = item
            batch.index = batch.index - 1
            zo_callLater(sendNext, GAP_MS)
        end
    end)
end

sendNext = function()
    if not batch then return end
    batch.index = batch.index + 1
    local row = batch.list[batch.index]
    if not row then return finishBatch() end
    if batch.index > 1 and batch.index % 10 == 1 then
        DU.Alert("sending bills: " .. (batch.index - 1) .. " of " .. #batch.list .. " sent.")
    end
    if row ~= batch.lastRow then batch.retried = false end
    batch.lastRow = row
    sendOne(row)
end

local function start(guildId, callback)
    local report = DU.Ranks.Report(guildId)
    local list = Bills.Recipients(report)
    if #list == 0 then
        if callback then callback(0, 0) end
        return
    end
    batch = { guildId = guildId, list = list, index = 0, sent = 0, failed = 0, callback = callback,
        amount = report.amount, period = report.period, number = DU.Rules.Current(report.period) }
    DU.Alert("sending " .. #list .. " bill" .. (#list == 1 and "" or "s") .. " to members who haven't paid. Stay out of the mailbox until it's done.")
    sendNext()
end

-- Bills everyone who hasn't paid by the due day. Reads the guild bank first, so a member who
-- deposited isn't billed. callback(sent, failed, reason).
function Bills.SendAll(guildId, callback)
    if batch then return false, "bills are already being sent" end
    if DU.Mail.Busy() then return false, "a mail is still being sent" end
    local amount, period, _, dueDays = DU.Rules.For(guildId)
    if not amount then return false, "set the dues amount first" end
    if DU.Now() < DU.Rules.DueTime(period, DU.Rules.Current(period), dueDays) then
        return false, "bills go out after the due day, " .. DU.DayText(DU.Rules.DueTime(period, DU.Rules.Current(period), dueDays))
    end
    batch = { loading = true, list = {}, index = 0 }
    local function go(loaded, message)
        batch = nil
        if not loaded then
            if callback then callback(0, 0, message or "couldn't read the guild bank") end
            return
        end
        start(guildId, callback)
    end
    if DU.History.Counted(guildId) then DU.History.Load(guildId, go) else go(true) end
    return true
end

function Bills.Stop()
    if batch then
        batch.list = {}
        finishBatch()
    end
end

-- Reads the officer's inbox: payments for bills and bills sent back. Doesn't mark mail as read.
function Bills.Scan()
    local guilds = {}
    for _, guildId in ipairs(DU.MyGuilds()) do
        local guild = DU.Guild(guildId)
        if guild.officer.on then guilds[#guilds + 1] = guild end
    end
    if #guilds == 0 then return 0 end
    DU.sv.seenMail = DU.sv.seenMail or {}
    local found = 0
    local mailId = DU.Safe(GetNextMailId)
    local guard = 0
    while mailId and guard < 200 do
        guard = guard + 1
        local key = DU.Safe(Id64ToString, mailId) or tostring(mailId)
        if not DU.sv.seenMail[key] then
            local sender, _, subject, _, _, fromSystem, _, returned, _, money, cod, _, age = DU.Safe(GetMailItemInfo, mailId)
            local received = DU.Now() - (age or 0)
            if sender and sender ~= "" then
                local name = string.lower(sender)
                for _, guild in ipairs(guilds) do
                    local list = guild.bills[name]
                    if list then
                        local match
                        if returned and (cod or 0) > 0 then
                            for number, bill in pairs(list) do
                                if bill.subject == subject and not bill.paid and not bill.returned then match = number end
                            end
                            if match then
                                list[match].returned = received
                                DU.Log(guild, sender .. " sent their bill back")
                            end
                        elseif (money or 0) > 0 and (cod or 0) == 0 then
                            -- A payment: the oldest unpaid bill of that amount sent before it arrived
                            for number, bill in pairs(list) do
                                if not bill.paid and not bill.returned and bill.amount == money and bill.sent <= received + 60
                                    and (not match or number < match) then
                                    match = number
                                end
                            end
                            if match then
                                local bill = list[match]
                                bill.paid = received
                                guild.collected = (guild.collected or 0) + money
                                local late = received > Bills.Deadline(guild, bill)
                                DU.Log(guild, sender .. " paid " .. DU.Gold(money) .. " by bill" .. (late and ", after the bill's days to pay" or ""))
                            end
                        end
                        if match then
                            DU.sv.seenMail[key] = DU.Now()
                            found = found + 1
                            break
                        end
                    end
                end
            end
        end
        mailId = DU.Safe(GetNextMailId, mailId)
    end
    -- Forget mail ids after 60 days
    local cutoff = DU.Now() - 60 * 86400
    for key, t in pairs(DU.sv.seenMail) do
        if t < cutoff then DU.sv.seenMail[key] = nil end
    end
    if found > 0 then DU.Alert(found .. " dues payment" .. (found == 1 and "" or "s") .. " found in your mail.") end
    return found
end

-- Forgets bills older than a year.
function Bills.Prune(guild, period)
    local oldest = DU.Rules.Current(period or "week") - ({ week = 60, month = 15, year = 3 })[period or "week"]
    for _, list in pairs(guild.bills) do
        for number in pairs(list) do
            if number < oldest then list[number] = nil end
        end
    end
end

-- The last few periods for one report row, newest last: "P" paid by the due day, "L" paid late,
-- "X" not paid, "." this period and not due yet, "-" before their first payment or bill.
function Bills.Record(report, row, count)
    local period = report.period
    local now = DU.Rules.Current(period)
    local marks = {}
    local paidAt = row.state.paidAt or {}
    for number = now - count + 1, now do
        local at = paidAt[number]
        local due = DU.Rules.DueTime(period, number, report.dueDays)
        local mark
        if row.exempt then mark = DU.Colour(DU.GREY, "E")
        elseif at then mark = at <= due and DU.Colour(DU.GREEN, "P") or DU.Colour(DU.YELLOW, "L")
        elseif number == now and DU.Now() <= due then mark = "."
        elseif row.state.first and number >= row.state.first then mark = DU.Colour(DU.RED, "X")
        elseif number == now then mark = DU.Colour(DU.RED, "X")
        else mark = "-" end
        marks[#marks + 1] = mark
    end
    return table.concat(marks, " ")
end
