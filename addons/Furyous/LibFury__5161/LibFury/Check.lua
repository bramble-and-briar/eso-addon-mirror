-- What the Setup check, Learn and Fights tabs of the role toolsets have in common: A.Check. Counts and facts only,
-- never which skill, set or star to use.

local L = LibFury
local Roles = L.Roles

local MARK = "|t18:18:/esoui/art/cadwell/check.dds|t "
local CONDITION_LOW, CHARGE_LOW = 25, 10       -- percent left on your worn gear
local BAR_SLOTS = 12                           -- five skills and an ultimate on each of two bars

local function TimeLeft(seconds)
    local minutes = math.floor(seconds / 60)
    if minutes < 60 then return string.format(GetString(SI_LIBFURY_M), minutes) end
    return string.format(GetString(SI_LIBFURY_H_M), math.floor(minutes / 60), minutes % 60)
end

-- The lowest condition and weapon charge of what you wear, in percent.
local function WornLeft()
    local condition, charge = 100, 100
    for _, slot in ipairs(L.Loadout.WORN) do
        if DoesItemHaveDurability(BAG_WORN, slot) then
            condition = math.min(condition, GetItemCondition(BAG_WORN, slot))
        end
        if IsItemChargeable(BAG_WORN, slot) then
            local charges, most = GetChargeInfoForItem(BAG_WORN, slot)
            if most > 0 then charge = math.min(charge, zo_round(charges / most * 100)) end
        end
    end
    return condition, charge
end

local function ChampionLeft()
    local points = 0
    for index = 1, GetNumChampionDisciplines() do points = points + GetNumUnspentChampionPoints(GetChampionDisciplineId(index)) end
    return points
end

-- Adds a line: with a check mark when it is fine, else in the warning color.
local function Say(lines, fine, id, ...)
    lines.Add((fine and MARK or "") .. string.format(GetString(id), ...), fine and "good" or "warn")
end

-- Your gear, in general terms: never a named set or piece. A row for each thing that is not as good as it can be.
local function Gear(lines)
    lines.Add(GetString(SI_LIBFURY_YOUR_GEAR), "title")
    local n = L.Loadout.GearCounts()
    local found = false
    for _, fact in ipairs({ { n.notGold, SI_LIBFURY_R_NOT_GOLD, SI_LIBFURY_GEAR_NOT_GOLD },
        { n.under, SI_LIBFURY_R_UNDER_LEVEL, SI_LIBFURY_GEAR_UNDER_LEVEL },
        { n.noEnchant, SI_LIBFURY_R_NO_ENCHANT, SI_LIBFURY_GEAR_NO_ENCHANT },
        { n.noTrait, SI_LIBFURY_R_NO_TRAIT, SI_LIBFURY_GEAR_NO_TRAIT } }) do
        if fact[1] > 0 then
            found = true
            lines.Row(GetString(fact[2]), { false, false, { string.format(GetString(SI_LIBFURY_N_OF_N), fact[1], n.total), "warn" } },
                string.format(GetString(fact[3]), fact[1], n.total))
        end
    end
    if not found then Say(lines, true, SI_LIBFURY_GEAR_GOOD, n.total) end
end

-- Ready to go. slotted = how many skills are on your bars. The sentence each row stands for is its hover text.
local function Ready(lines, slotted)
    lines.Add(GetString(SI_LIBFURY_READY_TO_GO), "title")
    local none = { GetString(SI_LIBFURY_GEAR_NONE), "warn" }
    local left, food = L.Ready.Food()
    if food then
        lines.Heads("", GetString(SI_LIBFURY_H_LEFT))
        lines.Row(GetString(SI_LIBFURY_R_FOOD), { false, TimeLeft(left), { food, "good" } },
            string.format(GetString(SI_LIBFURY_SETUP_FOOD), food, TimeLeft(left)))
    else
        lines.Row(GetString(SI_LIBFURY_R_FOOD), { false, false, none }, GetString(SI_LIBFURY_SETUP_NO_FOOD))
    end
    local mundus = L.Loadout.Mundus()
    if #mundus > 0 then
        local names = table.concat(mundus, ", ")
        lines.Row(GetString(SI_LIBFURY_R_MUNDUS), { false, false, { names, "good" } },
            string.format(GetString(SI_LIBFURY_SETUP_MUNDUS), names))
    else
        lines.Row(GetString(SI_LIBFURY_R_MUNDUS), { false, false, none }, GetString(SI_LIBFURY_SETUP_NO_MUNDUS))
    end
    local condition, charge = WornLeft()
    lines.Row(GetString(SI_LIBFURY_R_CONDITION),
        { false, false, { condition .. "%", condition >= CONDITION_LOW and "good" or "warn" } },
        string.format(GetString(SI_LIBFURY_SETUP_CONDITION), condition))
    lines.Row(GetString(SI_LIBFURY_R_CHARGE), { false, false, { charge .. "%", charge >= CHARGE_LOW and "good" or "warn" } },
        string.format(GetString(SI_LIBFURY_SETUP_CHARGE), charge))
    for _, unused in ipairs({ { BAR_SLOTS - slotted, SI_LIBFURY_R_EMPTY_SLOTS, SI_LIBFURY_SETUP_EMPTY_SLOTS },
        { GetAvailableSkillPoints(), SI_LIBFURY_R_SKILL_POINTS, SI_LIBFURY_SETUP_SKILL_POINTS },
        { GetAttributeUnspentPoints(), SI_LIBFURY_R_ATTRIBUTE_POINTS, SI_LIBFURY_SETUP_ATTRIBUTE_POINTS },
        { ChampionLeft(), SI_LIBFURY_R_CHAMPION_POINTS, SI_LIBFURY_SETUP_CHAMPION_POINTS } }) do
        if unused[1] > 0 then
            lines.Row(GetString(unused[2]), { false, false, { tostring(unused[1]), "warn" } },
                string.format(GetString(unused[3]), unused[1]))
        end
    end
end

function Roles.Checks(A, o)
    local C = { Gear = Gear, Ready = Ready }
    A.Check = C

    -- Compare gear (LibFury.Compare), saved per character.
    function C.Compare(lines)
        local sv, id, win = A.SV(), GetCurrentCharacterId(), A.PageWindow()
        L.Compare.Fill({ T = A.Theme, L = lines, role = o.key, name = A.name .. "_Compare", parent = win and win.child,
            get = function() return sv.compare and sv.compare[id] end,
            set = function(saved)
                sv.compare = sv.compare or {}
                sv.compare[id] = saved
            end,
            redraw = function() A.RefreshPage("setup") end })
    end

    -- A tab as plain text with tabs between the columns. copying = links are left out.
    function C.Text(Fill)
        local out, lines = {}, { copying = true }
        function lines.Add(text) out[#out + 1] = L.Text.Plain((string.gsub(text, "|t[^|]*|t%s?", ""))) end
        function lines.Row(name, values)
            local cells = { name }
            for i = 1, table.maxn(values) do
                local value = values[i] or ""
                cells[i + 1] = type(value) == "table" and value[1] or value
            end
            lines.Add(table.concat(cells, "\t"))
        end
        function lines.Heads(...) lines.Row("", { ... }) end
        Fill(lines, "%s\t%s")
        return table.concat(out, "\n")
    end

    -- Learn. def = { title, intro, goals = { ids }, where = { ids of the tab or box that shows it, or false },
    -- growth = { step key = id }, why = { { title, text }, ... } }.
    function C.Learn(lines, def)
        lines.Add(GetString(SI_LIBFURY_LEARN_INTRO), "sub", 0)
        lines.Add(GetString(def.title), "title")
        if def.intro then lines.Add(GetString(def.intro), "sub") end
        for i, goal in ipairs(def.goals) do
            lines.Add(GetString(goal), nil, 4)
            local where = def.where and def.where[i]
            if where then
                lines.Add(string.format(GetString(SI_LIBFURY_SHOWN_IN), GetString(where)), "sub", 0)
            end
        end
        lines.Add(GetString(SI_LIBFURY_GROW_TITLE), "title")
        local now = A.Step()
        for _, step in ipairs(A.STEPS) do
            local here = step == now
            if here then
                lines.Add(step.name .. "  " .. GetString(SI_LIBFURY_YOU_ARE_HERE), "good", 10)
            else
                lines.Add(step.name, nil, 10)
            end
            lines.Add(GetString(def.growth[step.key]), "sub", 2)
        end
        if not now then lines.Add(GetString(SI_LIBFURY_PAGE_NO_STEP), "sub") end
        lines.Add(GetString(SI_LIBFURY_WHY), "title")
        for _, card in ipairs(def.why) do
            lines.Add(GetString(card[1]), "good", 10)
            lines.Add(GetString(card[2]), nil, 2)
        end
    end

    -- What the Fights tab and the Overview say without a fight.
    function A.NoFights(lines)
        local keeps = A.SV().fightsOn
        lines.Add(keeps and GetString(SI_LIBFURY_NO_FIGHTS) or string.format(GetString(SI_LIBFURY_FIGHTS_OFF), A.title), "sub")
    end
end
