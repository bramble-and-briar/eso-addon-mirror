-- Fury's Armory Toolset: a snapshot in words (base, passives, gear, scribed skills). See Capture.lua.

local A = FurysArmory
local I = A.captureInner
local Clean = I.Clean

-- Words
function A.CurseName(curse)
    if curse == CURSE_TYPE_VAMPIRE then return GetString(SI_LIBFURY_W_VAMPIRE) end
    if curse == CURSE_TYPE_WEREWOLF then return GetString(SI_FURYSARMORY_WEREWOLF) end
    return GetString(SI_FURYSARMORY_CLEAN)
end

-- "Vampire, The Thief": the base a snapshot was saved on.
function A.BaseText(s)
    return A.CurseName(s.curse) .. ", " .. A.MundusText(s.mundus)
end

function A.SameBase(a, b)
    -- A shared build goes on any base
    if a.anyBase or b.anyBase then return true end
    return a.curse == b.curse and A.MundusText(a.mundus) == A.MundusText(b.mundus)
end

local ATTR_NAMES = { GetString("SI_ATTRIBUTES", ATTRIBUTE_HEALTH), GetString("SI_ATTRIBUTES", ATTRIBUTE_MAGICKA),
    GetString("SI_ATTRIBUTES", ATTRIBUTE_STAMINA) }

-- A plain text summary of a snapshot, for the window's side panel. where (optional): a tag per equip
-- slot saying where that piece is now (A.GearWhere).
-- One champion tree's passive stars with points in them, as lines under the tree's name.
local function PassiveStars(d, points)
    local stars = {}
    for k = 1, GetNumChampionDisciplineSkills(d) do
        local id = GetChampionSkillId(d, k)
        if points[id] and not CanChampionSkillTypeBeSlotted(GetChampionSkillType(id)) then
            stars[#stars + 1] = "      " .. Clean(GetChampionSkillName(id)) .. " " .. points[id]
        end
    end
    if #stars > 0 then table.insert(stars, 1, "   " .. Clean(GetChampionDisciplineName(d)) .. ":") end
    return stars
end

local function AddPassiveStars(s, lines)
    -- They were saved star by star since .15.27 but never shown. Listed by tree in the game's order.
    local spent = A.Spent(s)
    if spent and #spent > 0 and IsChampionSystemUnlocked() then
        local points = {}
        for _, e in ipairs(spent) do points[e.id] = e.p end
        local passive = {}
        for d = 1, GetNumChampionDisciplines() do
            for _, line in ipairs(PassiveStars(d, points)) do passive[#passive + 1] = line end
        end
        if #passive > 0 then
            lines[#lines + 1] = ""
            lines[#lines + 1] = GetString(SI_FURYSARMORY_PASSIVE_CHAMPION_STARS)
            for _, line in ipairs(passive) do lines[#lines + 1] = line end
        end
    end
end

local function AddHubGear(lines, s)
    local _, rows = A.HubMatch(s.hubGear, nil, s.noNear)
    for _, row in ipairs(rows) do
        lines[#lines + 1] = "   " .. A.SlotName(row.d.e) .. ": " .. A.HubPieceText(row.d)
        if not row.item then
            lines[#lines + 1] = GetString(SI_FURYSARMORY_NO_PIECE_FOUND)
        elseif #row.why > 0 then
            lines[#lines + 1] = "      |c" .. A.Theme.HEX.ORANGE .. Clean(GetItemLinkName(row.item.link)) .. " ("
                .. table.concat(row.why, ", ") .. "), " .. (row.where or "") .. "|r"
        else
            lines[#lines + 1] = "      |c" .. A.Theme.HEX.GOOD .. A.PieceText(row.item.link) .. ", " .. (row.where or "") .. "|r"
        end
    end
end

-- The saved scripts: only the scribed skills on the bars, unless allScribed. Returns how many it left out.
local function AddScribed(lines, s, allScribed)
    -- The saved scripts of each scribed skill Only the scribed skills on the bars, unless allScribed
    local slotted, scribed, more = A.SlottedKeys(s), {}, 0
    for key, text in pairs(s.scripts or {}) do
        local l, i = key:match("(%d+):(%d+)")
        local skill = A.SkillData(tonumber(l), tonumber(i))
        if skill then
            if allScribed or slotted[key] then
                scribed[#scribed + 1] = "   " .. Clean(GetCraftedAbilityDisplayName(skill:GetCraftedAbilityId())) .. ": "
                    .. A.ScriptText(text)
            else
                more = more + 1
            end
        end
    end
    if #scribed > 0 then
        table.sort(scribed)
        lines[#lines + 1] = ""
        lines[#lines + 1] = GetString(SI_FURYSARMORY_SCRIBED_SKILLS)
        for _, line in ipairs(scribed) do lines[#lines + 1] = line end
    end
    return more
end

function A.Describe(s, where, icons, allScribed)
    local lines = { zo_strformat(GetString(SI_FURYSARMORY_BASE_4), tostring(A.BaseText(s))),
        zo_strformat(GetString(SI_FURYSARMORY_ROLE_6), tostring(A.RoleName(s.role))) }
    if A.LookOn() or s.look then lines[#lines + 1] = A.LookText(s.look) end
    if A.QuickOn() or s.quick then lines[#lines + 1] = A.QuickText(s.quick) end
    local top
    if icons then
        top = table.concat(lines, "\n")
        lines = {}
    else
        lines[#lines + 1] = ""
    end
    for _, cat in ipairs(icons and {} or A.BARS) do
        local bar = (s.bars or {})[cat]
        if cat ~= HOTBAR_CATEGORY_WEREWOLF or A.BarHasAny(bar) then
            lines[#lines + 1] = A.BAR_NAMES[cat] .. ":"
            for _, e in ipairs(bar or {}) do lines[#lines + 1] = "   " .. (e.n or GetString(SI_LIBFURY_W_EMPTY)) end
        end
    end
    if not icons then lines[#lines + 1] = "" end
    local attr = {}
    for i, n in ipairs(ATTR_NAMES) do attr[i] = n .. " " .. ((s.attr or {})[i] or 0) end
    lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_ATTRIBUTES_4),
        tostring((s.noAttr and (GetString(SI_FURYSARMORY_NOT_SAVED_YOURS_STAY_AS_THEY)) or table.concat(attr, ", "))))
    if not icons then
        lines[#lines + 1] = ""
        lines[#lines + 1] = GetString(SI_FURYSARMORY_CHAMPION_BAR)
        for _, c in ipairs(s.cp or {}) do
            lines[#lines + 1] = "   " .. (c.id ~= 0 and Clean(GetChampionSkillName(c.id)) or GetString(SI_LIBFURY_W_EMPTY))
        end
    end
    AddPassiveStars(s, lines)
    if not icons or s.hubGear then
        lines[#lines + 1] = ""
        lines[#lines + 1] = GetString(SI_FURYSARMORY_GEAR_2)
    end
    -- An ESO-Hub variation names its pieces by description; the piece of yours that fits best is shown
    -- under each (orange: a close match)
    if s.hubGear then
        AddHubGear(lines, s)
        if s.hubMundus then
            lines[#lines + 1] = "" lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_ESO_HUBS_MUNDUS),
                tostring(A.MundusText(s.hubMundus)))
        end
        lines[#lines + 1] = ""
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_SKILLS_BOUGHT), #A.Skills(s))
        if icons then return top, table.concat(lines, "\n"), 0 end
        return table.concat(lines, "\n"), nil, 0
    end
    for _, g in ipairs(icons and {} or s.gear or {}) do
        lines[#lines + 1] = "   " .. Clean(GetString("SI_EQUIPSLOT", g.e)) .. ": " .. A.PieceText(g.link)   -- trait and enchant too
            .. (where and where[g.e] and ("  " .. where[g.e]) or "")
    end
    if where and not icons then
        lines[#lines + 1] = ""
        lines[#lines + 1] = GetString(SI_FURYSARMORY_NOT_FOUND_NO_COPY_IS_ON)
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_SKILLS_BOUGHT), #A.Skills(s))
    local more = AddScribed(lines, s, allScribed)
    if icons then return top, table.concat(lines, "\n"), more end
    return table.concat(lines, "\n"), nil, more
end

-- The skills on a snapshot's bars: { ["line:index"] = true }.
function A.SlottedKeys(s)
    local out = {}
    for _, bar in pairs(s.bars or {}) do
        for _, e in ipairs(bar) do
            if e.l then out[e.l .. ":" .. e.i] = true end
        end
    end
    return out
end
