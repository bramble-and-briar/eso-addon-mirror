-- Fury's Tank Toolset - what the Qualification Card shows. The card's window and its buttons are LibFury's
-- (RoleCard.lua there), the same in every role toolset; page 2 is QualifyStats.lua.

local TT = FurysTankTools
local RoleTest = LibFury.RoleTest
local TIERS = RoleTest.TIERS
local T = TT.Theme
local Clock = LibFury.Clock
local Q = TT.Qualify
local I = TT.qualifyInner
local ADV_N, ADV_PCT, EXP_N, EXP_PCT, TauntText = I.ADV_N, I.ADV_PCT, I.EXP_N, I.EXP_PCT, I.TauntText

local function Pct(p)
    return string.format("%d%%", math.floor(p * 100 + 0.5))
end

local function Kept(card)
    local list = {}
    for _, e in ipairs(card.effects or {}) do
        if e.pct >= ADV_PCT then list[#list + 1] = e end
    end
    return list
end

-- Why a card is not the next tier up: "" on an Expert card.
function Q.WhyNot(card)
    if card.tier >= 3 then return "" end
    local nextTier = card.tier + 1
    local need, pct = (nextTier == 3 and EXP_N or ADV_N), (nextTier == 3 and EXP_PCT or ADV_PCT)
    local have, close = 0, {}
    for _, e in ipairs(card.effects or {}) do
        if e.pct >= pct then
            have = have + 1
        elseif #close < 3 then
            close[#close + 1] = string.format("%s %s", e.name, Pct(e.pct))
        end
    end
    if #close > 0 then
        return string.format(GetString(SI_FURYSTANKTOOLS_NOT_IT_NEEDS_EFFECTS_CLOSEST),
            TIERS[nextTier], need, Pct(pct), have, table.concat(close, ", "))
    end
    return string.format(GetString(SI_FURYSTANKTOOLS_NOT_IT_NEEDS_EFFECTS),
        TIERS[nextTier], need, Pct(pct), have)
end

-- The rows of buffs and debuffs, and how many you kept up.
local function Rows(card)
    local rows, anySet, ex, adv = {}, false, 0, 0
    for _, e in ipairs(Kept(card)) do
        adv = adv + 1
        if e.pct >= EXP_PCT then ex = ex + 1 end
    end
    for i, e in ipairs(card.effects or {}) do
        if e.isSet then anySet = true end
        rows[i] = { name = e.name .. (e.isSet and " *" or ""), icon = e.icon or "", share = e.pct,
            level = e.pct >= EXP_PCT and 2 or (e.pct >= ADV_PCT and 1 or 0) }
    end
    return rows, anySet, string.format(GetString(SI_LIBFURY_CARD_KEPT_UP_AT), ex, adv)
end

-- The note under the rows. Cards that counted the synergies you gave say so.
local function Note(card, count, anySet)
    local id = anySet and SI_FURYSTANKTOOLS_ONLY_EFFECTS_YOU_PUT_UP_COUNT_A_WORN_SET or SI_FURYSTANKTOOLS_ONLY_EFFECTS_YOU_PUT_UP_COUNT
    if card.synergies then
        id = anySet and SI_FURYSTANKTOOLS_ONLY_EFFECTS_SYN_WORN_SET or SI_FURYSTANKTOOLS_ONLY_EFFECTS_SYN
    end
    if count == 0 then   -- no effects shown, so no set either
        id = card.synergies and SI_FURYSTANKTOOLS_NO_EFFECTS_SYN or SI_FURYSTANKTOOLS_NO_BUFFS_OR_DEBUFFS_ONLY_EFFECTS
    end
    return GetString(id)
end

-- What LibFury draws on the card.
local function Spec(card)
    local rows, anySet, head = Rows(card)
    local world = string.gsub(card.world or "", " Megaserver$", "")
    return {
        where = string.format(GetString(SI_FURYSTANKTOOLS_VETERAN_ASYLUM_SANCTORIUM), card.boss or "", world, T.DateTime(card.time)),
        tiles = {
            { "HELD", Clock(card.lengthMs), GetString(SI_FURYSTANKTOOLS_N10_00_NEEDED) },
            { "TAUNT", TauntText(card.permille), GetString(SI_FURYSTANKTOOLS_NO_GAP_OVER_HALF_A_SECOND) },
            { "DEATHS", "0", GetString(SI_FURYSTANKTOOLS_STOOD_THE_WHOLE_FIGHT) },
        },
        rowsHead = head, rows = rows, rowsNote = Note(card, #rows, anySet),
        why = Q.WhyNot(card),
        checks = GetString(SI_FURYSTANKTOOLS_VETERAN_SOLO_NO_COMPANION_ENCOUNTER_LOG),
    }
end

local drawn = I.drawn
drawn.brand = "FURY'S TANK TOOLSET"
drawn.spec = Spec
drawn.copy = function(card) Q.CopyDiscord(card) end
drawn.tips = {
    page1 = SI_FURYSTANKTOOLS_PAGE_1_THE_QUALIFICATION_CARD_THIS, page2 = SI_FURYSTANKTOOLS_PAGE_2_YOUR_TANK_STATS_FROM,
    list = SI_FURYSTANKTOOLS_THE_LIST_OF_YOUR_QUALIFICATION_CARDS, copy = SI_FURYSTANKTOOLS_OPENS_ONE_DISCORD_POST_THAT_SUMS,
    close = SI_FURYSTANKTOOLS_CLOSES_THE_CARD_FTANK_CARD_OPENS,
}
-- Page 2, the tank stats. Old cards have none.
drawn.page2 = {
    has = function(card) return card.stats ~= nil end,
    show = function(card, _, x, y) return Q.ShowStats(card, x, y) end,
    hide = function() Q.HideStats() end,
    center = function() return Q.StatsCenter() end,
}
