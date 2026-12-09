-- Turns a plan into lines of text for chat and the plan window. Pure Lua apart from item names,
-- which come from NS.Core.ItemName (a plain fallback outside the game).

local NS = TrainerCore_Target
NS.Report = NS.Report or {}
local Report = NS.Report
local Core = NS.Core

local GOLD = "|cFFD700"
local GREY = "|c999999"
local WARN = "|cFF8040"
local HEAD = "|cFFFFFF"
local END = "|r"

local function gold(n) return GOLD .. Core.FormatGold(n) .. END end

local function stepText(step, opts)
    local c = step.candidate
    local xpNote = string.format("%s XP each", Core.FormatNumber(c.xp))
    if c.xpSource == "estimate" then xpNote = xpNote .. ", estimated" end
    local text = string.format("%s x %s (%s) %s", Core.FormatNumber(step.crafts), c.label, xpNote, gold(step.gold))
    if (step.bonusXp or 0) > 0 then
        text = text .. GREY .. string.format(" + %s XP from traits learned", Core.FormatNumber(step.bonusXp)) .. END
    end
    if step.value > 0 then
        text = text .. GREY .. string.format(" + %s of owned items", Core.FormatGold(step.value)) .. END
    end
    if step.oneOffCost and step.oneOffCost > 0 then
        text = text .. GREY .. string.format(" (incl. %s for %s)", Core.FormatGold(step.oneOffCost), c.oneOff.label or "a one-off purchase") .. END
    end
    return text
end

-- Totals only.
function Report.Summary(plan, progress)
    local lines = {}
    if plan.complete and #plan.segments == 0 then
        lines[#lines + 1] = (progress.maxRank and progress.maxRank < 50)
            and string.format("Already at rank %d, the target.", progress.maxRank) or "Already at the maximum rank."
        return lines
    end
    lines[#lines + 1] = string.format("%sRank %d -> %d:%s %s crafts, %s to spend%s",
        HEAD, progress.currentRank, progress.maxRank, END,
        Core.FormatNumber(plan.totals.crafts), gold(plan.totals.gold),
        plan.totals.value > 0 and string.format(" + %s of items you own", Core.FormatGold(plan.totals.value)) or "")
    lines[#lines + 1] = string.format("Skill points: %d needed, %d available%s",
        plan.points.needed, plan.points.available,
        plan.points.short > 0 and (WARN .. string.format(" (%d short)", plan.points.short) .. END) or "")
    if plan.estimated > 0 and plan.estimated == #plan.segments then
        lines[#lines + 1] = WARN .. "Rough guess: no XP has been measured yet, so craft counts and cost may be far off. "
            .. "They firm up after the first crafts (alchemy: as soon as a station is opened with solvents in your bags)." .. END
    elseif plan.estimated > 0 then
        lines[#lines + 1] = GREY .. string.format(
            "%d of %d segments use estimated XP; numbers firm up as crafts are measured.",
            plan.estimated, #plan.segments) .. END
    end
    for _, w in ipairs(plan.warnings) do
        lines[#lines + 1] = WARN .. "! " .. w .. END
    end
    for _, note in ipairs(plan.notes or {}) do lines[#lines + 1] = note end -- added by an addon
    return lines
end

-- The shopping list: what to buy beyond what is owned.
function Report.Shopping(plan)
    local lines = {}
    local any = false
    for _, o in ipairs(plan.oneOffs or {}) do
        if not any then lines[#lines + 1] = HEAD .. "To buy:" .. END any = true end
        lines[#lines + 1] = string.format("  %s %s", o.label or Core.ItemName(o.id), gold(o.cost))
    end
    for _, e in ipairs(plan.shoppingList or {}) do
        if e.buy > 0 then
            if not any then lines[#lines + 1] = HEAD .. "To buy:" .. END any = true end
            lines[#lines + 1] = string.format("  %s x %s at %s = %s%s",
                Core.FormatNumber(e.buy), Core.ItemName(e.id), Core.FormatGold(e.price or 0),
                gold(e.buy * (e.price or 0)),
                e.owned > 0 and (GREY .. string.format(" (plus %s you own)", Core.FormatNumber(e.owned)) .. END) or "")
        end
    end
    if not any then lines[#lines + 1] = "Nothing to buy: everything needed is already owned." end
    local usedOwned = false
    for _, e in ipairs(plan.shoppingList or {}) do
        if e.owned > 0 and e.buy == 0 then
            if not usedOwned then lines[#lines + 1] = HEAD .. "Uses from your stock:" .. END usedOwned = true end
            lines[#lines + 1] = string.format("  %s x %s", Core.FormatNumber(e.owned), Core.ItemName(e.id))
        end
    end
    return lines
end

-- The full plan, segment by segment.
function Report.Full(plan, progress, opts)
    opts = opts or {}
    local lines = {}
    if opts.title then lines[#lines + 1] = HEAD .. opts.title .. END end
    for _, l in ipairs(Report.Summary(plan, progress)) do lines[#lines + 1] = l end
    for _, seg in ipairs(plan.segments) do
        lines[#lines + 1] = ""
        lines[#lines + 1] = string.format("%sRanks %d-%d%s  %s%s",
            HEAD, seg.fromRank, seg.toRank, END, gold(seg.gold),
            seg.estimated and (GREY .. " (estimated XP)" .. END) or "")
        for _, b in ipairs(seg.buys) do
            lines[#lines + 1] = string.format("  %s%s rank %d%s",
                b.bought and "Spend a point: " or (WARN .. "Needs a point (none left): "), b.name or b.passive, b.rank,
                b.bought and "" or END)
        end
        for _, step in ipairs(seg.steps) do
            lines[#lines + 1] = "  " .. stepText(step, opts)
        end
    end
    lines[#lines + 1] = ""
    for _, l in ipairs(Report.Shopping(plan)) do lines[#lines + 1] = l end
    return lines
end
