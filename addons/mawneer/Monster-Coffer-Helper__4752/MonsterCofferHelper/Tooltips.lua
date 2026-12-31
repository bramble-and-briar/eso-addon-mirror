local MCH = MonsterCofferHelper

local Tooltips = {}
MCH.Tooltips = Tooltips

local RGB = {
    good  = { 0.40, 0.87, 0.40 },
    warn  = { 0.91, 0.76, 0.35 },
    bad   = { 0.87, 0.40, 0.40 },
    dim   = { 0.62, 0.62, 0.62 },
    plain = { 0.90, 0.90, 0.90 },
}

local function MysteryLines(add, result)
    add(zo_strformat(SI_MCH_TT_CHANCE, MCH.Format.Percent(result.chanceNew)), RGB.plain)
    add(zo_strformat(SI_MCH_TT_COST, MCH.Format.Num(result.mysteryPerNew), MCH.Format.Count(result.mysteryPerNew)), RGB.plain)

    if result.verdict == MCH.VERDICT_MYSTERY then
        add(GetString(SI_MCH_TT_BEST), RGB.good)
    elseif result.verdict == MCH.VERDICT_CURATED then
        add(GetString(SI_MCH_TT_WORSE), RGB.warn)
    end
end

local function CuratedLines(add, result, setIds)
    local missing, total = MCH.Advisor.CofferCounts(result.pool, setIds)

    if missing == 0 then
        -- Every set in it is complete: a duplicate no matter what the odds say.
        add(GetString(SI_MCH_TT_SET_DONE), RGB.bad)
        return
    end

    if missing then
        add(zo_strformat(SI_MCH_TT_SET_MISSING, missing, total), RGB.plain)
    end
    add(zo_strformat(SI_MCH_TT_COST, MCH.Format.Num(result.curatedPerNew), MCH.Format.Count(result.curatedPerNew)), RGB.plain)

    if result.verdict == MCH.VERDICT_CURATED then
        add(GetString(SI_MCH_TT_BEST), RGB.good)
    elseif result.verdict == MCH.VERDICT_MYSTERY then
        add(GetString(SI_MCH_TT_WORSE), RGB.warn)
    end
end

-- What to add to the tooltip of a store entry, as a list of { text, rgb }, or
-- nil when it is not a coffer or there is nothing to say. The keyboard and
-- gamepad tooltips each draw these their own way.
function Tooltips.LinesFor(storeIndex)
    if not MCH.db.tooltips then return nil end

    local scan = MCH.Store.current
    if not scan then return nil end

    local isMystery = (scan.mysteryIndex == storeIndex)
    local setIds = scan.curatedIndexToSetIds[storeIndex]
    if not isMystery and not setIds then return nil end

    local result = MCH.Advisor.ForVendor(scan.vendorId)
    if not result or result.verdict == MCH.VERDICT_DONE then return nil end

    local lines = {}
    local function Add(text, rgb)
        lines[#lines + 1] = { text = text, rgb = rgb }
    end

    if isMystery then
        MysteryLines(Add, result)
    else
        CuratedLines(Add, result, setIds)
    end
    return lines
end

local function OnStoreItemTooltip(tooltip, storeIndex)
    local lines = Tooltips.LinesFor(storeIndex)
    if not lines then return end

    ZO_Tooltip_AddDivider(tooltip)
    for _, line in ipairs(lines) do
        tooltip:AddLine(line.text, "ZoFontGame", line.rgb[1], line.rgb[2], line.rgb[3])
    end
end

function Tooltips.Initialize()
    -- Post-hook rather than a wholesale replacement: the original still runs
    -- untouched and we only add lines after it, which keeps the store's own
    -- tooltip behaviour intact.
    ZO_PostHook(ItemTooltip, "SetStoreItem", OnStoreItemTooltip)
end
