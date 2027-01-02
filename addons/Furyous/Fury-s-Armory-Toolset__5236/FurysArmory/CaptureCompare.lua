-- Fury's Armory Toolset: comparing two snapshots (what matches, what is missing, what changed). See Capture.lua.

local A = FurysArmory
local I = A.captureInner
local Clean = I.Clean

function A.AttrKey(s) return table.concat(s.attr or {}, ",") end

-- Has every star the variation spent points on at least that many now? (Points you have on
-- top don't count against it: removing points costs gold, so a load never does.)
function A.CpSpentOk(target)
    for _, e in ipairs(A.Spent(target) or {}) do
        if GetNumPointsSpentOnChampionSkill(e.id) < e.p then return false end
    end
    return true
end

local function CpSpentKey(s)
    local parts = {}
    for _, e in ipairs(A.Spent(s) or {}) do parts[#parts + 1] = e.id .. ":" .. e.p end
    table.sort(parts)
    return table.concat(parts, ",")
end

function A.CpKey(s)
    local parts = {}
    for _, c in ipairs(s.cp or {}) do parts[#parts + 1] = c.s .. ":" .. c.id end
    return table.concat(parts, ",")
end

-- A variation made from an armory build (partial) only knows the skills on its bars: those must be
-- bought with the same morph; everything else you have bought doesn't count.
local function HasBarSkills(partial, full)
    local have = {}
    for _, e in ipairs(A.Skills(full)) do have[e.l .. ":" .. e.i] = e.k or 0 end
    for _, e in ipairs(A.Skills(partial)) do
        if have[e.l .. ":" .. e.i] ~= (e.k or 0) then return false end
    end
    return true
end
A.HasBarSkills = HasBarSkills

-- Does what you have on (live) match a saved variation (target), part by part? Slots the variation
-- leaves as they are (keep) and gear slots it has nothing in don't count.
function A.HasAllSkills(target, live)
    local have = {}
    for _, e in ipairs(A.Skills(live)) do have[e.l .. ":" .. e.i] = e end
    for _, e in ipairs(A.Skills(target)) do
        local h = have[e.l .. ":" .. e.i]
        if not h then return false end
        if e.p then
            if (h.k or 0) < (e.k or 0) then return false end
        elseif (h.k or 0) ~= (e.k or 0) then
            return false
        end
    end
    return true
end

-- The variation's skills you don't have as saved (names), for the note after a load
function A.SkillsMissing(target, live)
    local have, out = {}, {}
    for _, e in ipairs(A.Skills(live)) do have[e.l .. ":" .. e.i] = e end
    for _, e in ipairs(A.Skills(target)) do
        local h = have[e.l .. ":" .. e.i]
        local ok = h and ((e.p and (h.k or 0) >= (e.k or 0)) or (not e.p and (h.k or 0) == (e.k or 0)))
        if not ok then
            local why = not h and (GetString(SI_FURYSARMORY_NOT_BOUGHT))
                or (e.p and (zo_strformat(GetString(SI_FURYSARMORY_RANK_OF), tostring((h.k or 0)), tostring((e.k or 0))))
                    or GetString(SI_FURYSARMORY_OTHER_MORPH))
            out[#out + 1] = A.SkillLabel(e) .. " (" .. why .. ")"
        end
    end
    return out
end

-- A skill respec is needed only when the variation uses something you haven't bought.
function A.NeedsRespec(target, live)
    if target.partial then return not HasBarSkills(target, live) end
    return not A.HasAllSkills(target, live)
end

function A.SkillsMatch(target, live)
    if target.partial then return HasBarSkills(target, live) end
    if live.partial then return HasBarSkills(live, target) end
    return A.HasAllSkills(target, live)
end

function A.BarsMatch(target, live)
    for _, cat in ipairs(A.BARS) do
        -- a werewolf bar counts only when the variation has one and you can change yours
        local want = A.BarUsable(cat) and (target.bars or {})[cat] or {}
        local have = {}
        for _, e in ipairs((live.bars or {})[cat] or {}) do have[e.s] = e end
        for _, e in ipairs(want) do
            local h = have[e.s]
            -- an empty werewolf slot in a variation means "leave it"
            local skip = cat == HOTBAR_CATEGORY_WEREWOLF and not e.l
            local compared = not skip and not e.keep and not (h and h.keep)
            local wantKey = compared and (e.l and (e.l .. "." .. e.i) or "-")
            local gotKey = compared and (h and h.l and (h.l .. "." .. h.i) or "-")
            if compared and wantKey ~= gotKey then return false end
        end
    end
    return true
end

-- A slot matches with the saved piece itself or an exact copy of it (same item, trait, quality and
-- enchant).
function A.GearMatch(target, live)
    local worn = {}
    for _, g in ipairs(live.gear or {}) do worn[g.e] = g end
    for _, g in ipairs(target.gear or {}) do
        local w = worn[g.e]
        if not w or (w.u ~= g.u and A.ItemSig(w.link) ~= A.ItemSig(g.link)) then return false end
    end
    return true
end

function A.Same(a, b)
    return A.SkillsMatch(a, b) and A.BarsMatch(a, b) and (a.noAttr or b.noAttr or A.AttrKey(a) == A.AttrKey(b))
       and A.GearMatch(a, b) and A.CpKey(a) == A.CpKey(b)
end

-- What changed between a saved variation (old) and what you have on (new), in short lines, for Update.
local function SkillMap(s)
    local m = {}
    for _, e in ipairs(A.Skills(s)) do m[e.l .. ":" .. e.i] = e end
    return m
end

-- The game's own name for a group role ("Damage", "Healer", "Tank").
function A.RoleName(role)
    if not role or role == LFG_ROLE_INVALID then return GetString(SI_FURYSARMORY_NONE_SAVED) end
    return zo_strformat("<<1>>", GetString("SI_LFGROLE", role))
end

function A.Changes(old, new)
    local out = {}
    local function Add(text) out[#out + 1] = text end
    if not A.SameBase(old, new) then
        Add(zo_strformat(GetString(SI_FURYSARMORY_BASE_5), tostring(A.BaseText(old)), tostring(A.BaseText(new))))
    end
    if new.quick and A.QuickKey(old.quick) ~= A.QuickKey(new.quick) then
        Add(old.quick and (GetString(SI_FURYSARMORY_QUICKSLOTS_CHANGED)) or GetString(SI_FURYSARMORY_QUICKSLOTS_SAVED_NEW))
    end
    if new.look and A.LookKey(old.look) ~= A.LookKey(new.look) then
        Add(old.look and (GetString(SI_FURYSARMORY_LOOK_CHANGED)) or GetString(SI_FURYSARMORY_LOOK_SAVED_NEW))
    end
    if new.role and old.role ~= new.role then
        Add(zo_strformat(GetString(SI_FURYSARMORY_ROLE_7), tostring(A.RoleName(old.role)), tostring(A.RoleName(new.role))))
    end
    -- Scribing scripts count
    local function ScriptsKey(x)
        local parts = {}
        for key, text in pairs(x or {}) do parts[#parts + 1] = key .. "=" .. text end
        table.sort(parts)
        return table.concat(parts, ",")
    end
    if new.scripts and ScriptsKey(old.scripts) ~= ScriptsKey(new.scripts) then
        Add(old.scripts and (GetString(SI_FURYSARMORY_SCRIBING_SCRIPTS_CHANGED)) or GetString(SI_FURYSARMORY_SCRIBING_SCRIPTS_SAVED_NEW))
    end
    if not old.partial then
        local o, n = SkillMap(old), SkillMap(new)
        local bought, ranked, dropped = {}, {}, {}
        for key, e in pairs(n) do
            local was = o[key]
            if not was then bought[#bought + 1] = A.SkillLabel(e)
            elseif (was.k or 0) ~= (e.k or 0) then ranked[#ranked + 1] = A.SkillLabel(e) end
        end
        for key, e in pairs(o) do if not n[key] then dropped[#dropped + 1] = A.SkillLabel(e) end end
        for _, list in ipairs({ bought, ranked, dropped }) do table.sort(list) end
        if #bought > 0 then
            Add(zo_strformat(GetString(SI_FURYSARMORY_NEW_SKILLS_2), table.concat(bought, ", ")))
        end
        if #ranked > 0 then
            Add(zo_strformat(GetString(SI_FURYSARMORY_RANK_OR_MORPH_2), table.concat(ranked, ", ")))
        end
        if #dropped > 0 then
            Add(zo_strformat(GetString(SI_FURYSARMORY_SKILLS_NO_LONGER_BOUGHT_2), table.concat(dropped, ", ")))
        end
    else
        Add(GetString(SI_FURYSARMORY_MADE_FROM_AN_ARMORY_BUILD_IT))
    end
    -- Compared both ways, so a bar the old copy doesn't have yet counts as a change
    local oldWolf, newWolf = (old.bars or {})[HOTBAR_CATEGORY_WEREWOLF], (new.bars or {})[HOTBAR_CATEGORY_WEREWOLF]
    if newWolf and not oldWolf then
        Add(GetString(SI_FURYSARMORY_WEREWOLF_BAR_ADDED))
        if not A.BarsMatch(old, new) then Add(GetString(SI_FURYSARMORY_BARS_CHANGED)) end
    elseif not A.BarsMatch(old, new) or not A.BarsMatch(new, old) then
        Add(GetString(SI_FURYSARMORY_BARS_CHANGED))
    end
    if A.AttrKey(old) ~= A.AttrKey(new) then
        local names = { GetString("SI_ATTRIBUTES", ATTRIBUTE_HEALTH), GetString("SI_ATTRIBUTES", ATTRIBUTE_MAGICKA),
            GetString("SI_ATTRIBUTES", ATTRIBUTE_STAMINA) }
        local parts = {}
        for i, n in ipairs(names) do
            local a, b = (old.attr or {})[i] or 0, (new.attr or {})[i] or 0
            if a ~= b then parts[#parts + 1] = zo_strformat("<<1>> <<2>> -> <<3>>", n, a, b) end
        end
        Add(zo_strformat(GetString(SI_FURYSARMORY_ATTRIBUTES_4), table.concat(parts, ", ")))
    end
    if A.CpKey(old) ~= A.CpKey(new) then Add(GetString(SI_FURYSARMORY_CHAMPION_BAR_CHANGED)) end
    if not A.Spent(old) and A.Spent(new) and #A.Spent(new) > 0 then
        Add(GetString(SI_FURYSARMORY_CHAMPION_POINTS_SAVED_STAR_BY_STAR))
    elseif CpSpentKey(old) ~= CpSpentKey(new) then
        Add(GetString(SI_FURYSARMORY_CHAMPION_POINTS_CHANGED))
    end
    -- Compared both ways, so a piece worn now in a slot the old copy left empty counts
    if not A.GearMatch(old, new) or not A.GearMatch(new, old) then
        local worn, parts = {}, {}
        for _, g in ipairs(old.gear or {}) do worn[g.e] = g.u end
        for _, g in ipairs(new.gear or {}) do
            if worn[g.e] ~= g.u then parts[#parts + 1] = Clean(GetString("SI_EQUIPSLOT", g.e)) end
        end
        Add(zo_strformat(GetString(SI_FURYSARMORY_GEAR_5),
            tostring((#parts > 0 and table.concat(parts, ", ") or GetString(SI_FURYSARMORY_A_SLOT_IS_EMPTY_NOW)))))
    end
    return out
end

-- Skills bought or passives ranked up in new that old didn't have: these come from new skill
-- points, so the other variations can take them too.
function A.NewPoints(old, new)
    if old.partial then return {} end
    local o, list = SkillMap(old), {}
    for key, e in pairs(SkillMap(new)) do
        local was = o[key]
        if not was or (e.p and (was.k or 0) < (e.k or 0)) then list[#list + 1] = e end
    end
    return list
end
