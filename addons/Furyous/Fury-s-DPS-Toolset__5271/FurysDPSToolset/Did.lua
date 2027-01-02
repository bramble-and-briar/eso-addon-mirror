-- Fury's DPS Toolset - what your skills did: the damage of each cast, how often you cast it and its share of the
-- fight, a last cast the end of the fight cut short, light attacks that were pressed but hit
-- nothing, and how often your weapon enchants fired.
-- Results only: it never says which skill to use.

local DT = FurysDPSToolset
local Did = {}
DT.Did = Did

local NAME = "FurysDPSToolset_Did"
local MOST = 14                 -- skills kept with a fight
local BERSERKER = 21230         -- the buff of a Weapon Damage enchant: its name has nothing of the enchant's
local CUT_MS = 1000             -- a last cast that lost less than this is not worth a line

local function Say(id, ...) return string.format(GetString(id), ...) end

-- Light attacks that hit nothing: LibFury's rotation bar tells why, here it only counts
local light, marks

local function OnFight(what)
    if what == "start" then light, marks = LibFury.Roles.Rotation.NewLight(), {} end
end

local function OnSlot(slot)
    if light and slot == 1 then light:Press(GetFrameTimeMilliseconds()) end
end

local function Answer(what, slotType)
    if light and slotType == ACTION_SLOT_TYPE_LIGHT_ATTACK then
        local now = GetFrameTimeMilliseconds()
        light:Settle(now)       -- one that got no answer in time must not take this one
        light:Answer(what, now)
    end
end

local function OnCast(_, _, _, _, pressedAt)
    if not light or pressedAt or not DT.Fight.Current() then return end
    local now = GetFrameTimeMilliseconds()
    local mark = { at = now }
    light:Settle(now)
    light:Cast(mark, now)
    marks[#marks + 1] = mark
end

local FEEDS = {
    fight = OnFight, slotUsed = OnSlot, cast = OnCast,
    playerDamage = function(_, isError, _, _, slotType)
        if not isError then Answer("hit", slotType) end
    end,
    playerMiss = function(_, _, _, _, slotType) Answer("noHit", slotType) end,
}

local listening = false
DT.OnRefresh(function()
    local need = DT.Fight.Needed() and true or false
    if need == listening then return end
    listening = need
    DT.Replay.Listen(need)
    for feed, fn in pairs(FEEDS) do
        if need then LibFury.Fight.On(NAME, feed, fn) else LibFury.Fight.Off(NAME, feed) end
    end
end)

-- Also tells each kept cast what became of its light attack.
local function LightCounts(line)
    if not light then return nil end
    light:Settle(math.huge)
    local counts, fates = { dropped = 0, noHit = 0, notPressed = 0, hit = 0 }, {}
    for _, mark in ipairs(marks) do
        counts[mark.light] = counts[mark.light] + 1
        fates[mark.at] = mark.light
    end
    for _, cast in ipairs(line) do cast.fate = fates[cast.at] end
    light, marks = nil, nil
    return counts.dropped + counts.noHit > 0 and { dropped = counts.dropped, noHit = counts.noHit } or nil
end

function Did.LightFix(Add, rec)
    local lost = rec.lightLost
    if not lost or rec.heavyBuild then return end
    Add("warn", Say(SI_FURYSDPSTOOLSET_FIX_LIGHT_LOST, lost.dropped + lost.noHit),
        Say(SI_FURYSDPSTOOLSET_FIX_LIGHT_LOST_DETAIL, lost.dropped, lost.noHit))
end

-- What the record keeps: rec.did = { { name, n, dmg, cut, dur } }, the most damage first. cut = how long the last cast
-- had run when the fight ended, when it still had time left.
function Did.Collect(F, rec, lastHit)
    rec.lightLost = LightCounts(F.line)
    rec.line, rec.used = DT.Replay.Lines(F.line)
    local by, list = {}, {}
    for _, e in pairs(F.by) do
        local row = by[e.name]
        if not row and e.n > 0 then
            local hit = F.abil[e.name]
            row = { name = e.name, n = 0, dmg = hit and hit.dmg or 0 }
            by[e.name], list[#list + 1] = row, row
        end
        if row then row.n = row.n + e.n end
    end
    for _, row in ipairs(list) do
        local k = F.keep[row.name]
        local left = k and k.n > 0 and row.dmg > 0 and k.untilMs - lastHit or 0
        if left >= CUT_MS then row.cut, row.dur = k.dur - left, k.dur end
    end
    table.sort(list, function(a, b)
        if a.dmg ~= b.dmg then return a.dmg > b.dmg end
        return a.name < b.name
    end)
    for i = #list, MOST + 1, -1 do list[i] = nil end
    rec.did = list
end

local function IsWeaponDamage(enchant)
    for _, weapon in ipairs(LibFury.Loadout.Weapons()) do
        if weapon.bar == enchant.bar and weapon.enchant == enchant.name then
            return GetEnchantSearchCategoryType(GetItemLinkFinalEnchantId(weapon.link)) == ENCHANTMENT_SEARCH_CATEGORY_BERSERKER
        end
    end
    return false
end

-- Times a weapon enchant fired: by its hits, or by its effect on you or the enemy, whichever saw more.
local function Fired(F, enchant, EnchantOf)
    local n = F.enchN[enchant] or 0
    local buff = IsWeaponDamage(enchant) and F.buffs[zo_strformat(SI_ABILITY_NAME, GetAbilityName(BERSERKER))]
    if buff then n = math.max(n, buff.n) end
    for _, effects in ipairs({ F.buffs, F.debuffs }) do
        for name, effect in pairs(effects) do   -- lean-ok: takes the highest count of several effects, searches for nothing
            if EnchantOf(F.sk, name) == enchant then n = math.max(n, effect.n) end
        end
    end
    return n
end

-- rec.ench: how often each weapon enchant fired, and how often its cooldown allowed while you stood on that bar.
function Did.Enchants(F, rec, EnchantOf)
    rec.ench = {}
    for _, e in ipairs(F.sk.enchants) do
        local bar = e.bar == HOTBAR_CATEGORY_BACKUP and 2 or 1
        local n = Fired(F, e, EnchantOf)
        local could = math.floor(rec.ms * rec.bars[bar].time / e.cd)
        rec.ench[#rec.ench + 1] = { name = e.name, bar = bar, n = n, could = math.max(could, n), poison = e.poison or nil }
    end
end

local function RowText(row, rec)
    return Say(SI_FURYSDPSTOOLSET_DID_ROW, row.name, LibFury.Num(zo_round(row.dmg / row.n)), row.n,
        DT.Pct(rec.dmg > 0 and row.dmg / rec.dmg or 0))
end

-- On the Fights tab: a row for each skill.
function Did.Draw(lines, rec)
    if not rec.did or #rec.did == 0 then return end
    lines.Add(GetString(SI_LIBFURY_YOUR_SKILLS), "title")
    lines.Add(GetString(SI_FURYSDPSTOOLSET_DID_NOTE), "sub")
    lines.Heads(GetString(SI_LIBFURY_H_PER_CAST), GetString(SI_LIBFURY_H_CASTS), GetString(SI_LIBFURY_SHARE))
    for _, row in ipairs(rec.did) do
        if row.dmg > 0 then
            lines.Row(row.name, { LibFury.Num(zo_round(row.dmg / row.n)), tostring(row.n),
                { DT.Pct(rec.dmg > 0 and row.dmg / rec.dmg or 0), "sub" } }, RowText(row, rec))
        end
        if row.cut then
            lines.Add("    " .. Say(SI_FURYSDPSTOOLSET_DID_CUT, DT.Theme.Fmt("%.1f", row.cut / 1000), zo_round(row.dur / 1000)), "sub", 2)
        end
    end
end

-- In the copied text: a row for each skill, tabs between the columns.
function Did.Text(out, rec)
    if not rec.did or #rec.did == 0 then return end
    out[#out + 1] = ""
    out[#out + 1] = GetString(SI_LIBFURY_YOUR_SKILLS)
    for _, row in ipairs(rec.did) do
        if row.dmg > 0 then
            out[#out + 1] = table.concat({ row.name, DT.Theme.Num(zo_round(row.dmg / row.n)), row.n }, "\t")
        end
    end
end

-- Your damage per cast for the skills on your bars, over the fights you kept: { [skill id] = damage }. The rotation bar
-- shows it beside each skill.
function DT.DamagePerCast()
    local dmg, casts, per = {}, {}, {}
    for _, rec in ipairs(DT.SV().fights or {}) do
        for _, row in ipairs(rec.did or {}) do
            dmg[row.name], casts[row.name] = (dmg[row.name] or 0) + row.dmg, (casts[row.name] or 0) + row.n
        end
    end
    for _, skill in ipairs(LibFury.Roles.Rotation.Track.Skills()) do
        local sum = dmg[skill.name]
        if sum and sum > 0 then per[skill.key] = zo_round(sum / casts[skill.name]) end
    end
    return per
end
