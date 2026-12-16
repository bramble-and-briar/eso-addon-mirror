-- Guild Dues: turns payments into "paid through" a period.
-- Gold beyond this period's dues pays the next periods. A missed period isn't owed later:
-- the member simply wasn't paid up for it. Part payments are kept toward the next full one.

local DU = ESOC_GuildDues
local Ledger = {}
DU.Ledger = Ledger

-- A payment this close to the end of a period is for the next one: paying the week that's
-- ending would buy almost nothing, because a missed week is never owed later.
Ledger.EARLY_SECONDS = { week = 86400, month = 3 * 86400, year = 14 * 86400 }

-- How many periods an amount pays for when it's exactly a dues option, or a whole number of one
-- (40,000 with 20,000 weekly dues is two weeks). nil when it isn't a dues amount at all.
function Ledger.Match(amount, options)
    local best
    for _, option in ipairs(options or {}) do
        if option.amount > 0 and amount % option.amount == 0 then
            local periods = (amount / option.amount) * option.periods
            if not best or periods > best then best = periods end
        end
    end
    return best
end

-- state = { through = period number or nil, carry = gold toward the next period }
-- With exact, only dues amounts count (returns nil for anything else, such as a raffle ticket);
-- without, any gold counts and part payments are carried toward the next period.
function Ledger.Add(state, period, dues, t, amount, options, exact)
    if not dues or dues <= 0 or not amount or amount <= 0 then return state end
    local number = DU.Rules.Period(period, t + (Ledger.EARLY_SECONDS[period] or 0))
    local periods = Ledger.Match(amount, options or { { periods = 1, amount = dues } })
    if exact and not periods then return nil end
    if state.through == nil or state.through < number - 1 then
        state.through = number - 1
    end
    local before = state.through
    if periods then
        state.through = state.through + periods
    else
        local credit = (state.carry or 0) + amount
        local whole = math.floor(credit / dues)
        state.through = state.through + whole
        state.carry = credit - whole * dues
    end
    -- When each period was paid, for on time or late
    state.paidAt = state.paidAt or {}
    for number = before + 1, state.through do
        if not state.paidAt[number] then state.paidAt[number] = t end
    end
    state.first = math.min(state.first or number, number)
    return state
end

-- Gold still needed to be paid up for the current period (0 when paid).
function Ledger.Owed(state, period, dues)
    local now = DU.Rules.Current(period)
    if state.through and state.through >= now then return 0 end
    return math.max(0, dues - (state.carry or 0))
end

-- "paid", "due" (not paid, the due day hasn't passed) or "late" (not paid, past the due day).
function Ledger.Status(state, period, dueTime)
    local now = DU.Rules.Current(period)
    if state.through and state.through >= now then return "paid" end
    if DU.Now() <= dueTime then return "due" end
    return "late"
end

-- Works out every member's state from paid bills, guild bank deposits and any hand marks.
-- Returns name -> state, the total gold counted per name, and the deposits that weren't dues.
function Ledger.FromDeposits(guild, period, dues, options)
    local minDeposit = guild.officer.minDeposit or 0
    local exact = guild.officer.exactOnly ~= false
    local others = {}
    local list = {}
    for _, d in pairs(guild.deposits) do
        -- With exact amounts on, every deposit is checked (and listed if it isn't dues)
        if exact or d.amount >= minDeposit then list[#list + 1] = d end
    end
    table.sort(list, function(a, b) return a.t < b.t end)
    local states, totals = {}, {}
    for _, d in ipairs(list) do
        local key = string.lower(d.name)
        states[key] = states[key] or {}
        if Ledger.Add(states[key], period, dues, d.t, d.amount, options, exact) then
            totals[key] = (totals[key] or 0) + d.amount
        else
            others[#others + 1] = d
        end
    end
    -- A paid bill pays for its own period, even when paid late
    for key, list in pairs(guild.bills or {}) do
        for number, bill in pairs(list) do
            states[key] = states[key] or {}
            local state = states[key]
            state.first = math.min(state.first or number, number)
            if bill.paid then
                if not state.through or state.through < number then state.through = number end
                state.paidAt = state.paidAt or {}
                if not state.paidAt[number] or state.paidAt[number] > bill.paid then state.paidAt[number] = bill.paid end
                totals[key] = (totals[key] or 0) + (bill.amount or 0)
            end
        end
    end
    for name, through in pairs(guild.marked) do
        local key = string.lower(name)
        states[key] = states[key] or {}
        local state = states[key]
        if not state.through or state.through < through then state.through = through end
        state.paidAt = state.paidAt or {}
        state.paidAt[through] = state.paidAt[through] or 0
        state.first = math.min(state.first or through, through)
    end
    return states, totals, others
end
