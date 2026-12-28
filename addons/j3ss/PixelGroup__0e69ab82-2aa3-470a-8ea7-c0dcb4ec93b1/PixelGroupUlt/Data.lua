-- Reads the group. Health comes from the game. Ultimate, stamina and magicka of
-- other players are only known if they run an add-on that shares them.
local PGU = PixelGroupUlt
local ROLE_LETTER = { [LFG_ROLE_DPS] = "d", [LFG_ROLE_TANK] = "t", [LFG_ROLE_HEAL] = "h" }

local function NewMember()
    return { ultId = { 0, 0 }, ultCost = { 0, 0 } }
end

local function DisplayName(tag)
    local style = PGU.sv.nameStyle
    if style == "character" then return zo_strformat("<<1>>", GetUnitName(tag)) end
    local name = GetUnitDisplayName(tag)
    if not name or name == "" then name = GetUnitName(tag) or "" end
    if style == "plain" then name = name:gsub("^@", "") end
    return name
end

-- Whole metres between a player and the crown. Nil if either position is unknown
-- or they are in different zones.
function PGU.CrownDistance(tag)
    local crown = GetGroupLeaderUnitTag()
    if not crown or crown == "" or not DoesUnitExist(crown) or not IsUnitOnline(crown) then return nil end
    local z1, x1, y1, h1 = GetUnitRawWorldPosition(crown)
    local z2, x2, y2, h2 = GetUnitRawWorldPosition(tag)
    if z1 ~= z2 or not z1 or z1 == 0 then return nil end
    if (x1 == 0 and h1 == 0) or (x2 == 0 and h2 == 0) then return nil end
    return zo_round(zo_distance3D(x1, y1, h1, x2, y2, h2) / 100)   -- game units are centimetres
end

-- Totals for the counters, always over the whole group.
local totals = { near = 0, players = 0, ready = 0 }
PGU.totals = totals

function PGU.CountMembers(members)
    totals.near, totals.players, totals.ready = 0, 0, 0
    for _, m in ipairs(members) do
        if m.online then
            totals.players = totals.players + 1
            if not m.dead then
                if m.leader or (m.dist and m.dist <= PGU.sv.crownRange) then totals.near = totals.near + 1 end
                for i = 1, 2 do
                    if m.ultId[i] ~= 0 and PGU.UltPercent(m.points or 0, m.ultCost[i]) == 100 then
                        totals.ready = totals.ready + 1
                        break
                    end
                end
            end
        end
    end
end

-- Casting an ultimate is seen as a sudden drop in points. Shared points arrive a moment
-- late, so the drop is compared with half the cheapest ultimate, not the exact cost.
local track = {}
local GAP_MS = 2000      -- after a gap in our data, start again instead of guessing

local function JustUlted(tag, m)
    local key, now = GetUnitName(tag), GetGameTimeMilliseconds()
    local t = track[key]
    if not t then
        t = { ultedAt = nil }
        track[key] = t
    end
    if not m.online or not m.points or (t.seen and now - t.seen > GAP_MS) then
        t.points = nil
    end
    if m.online and m.points then
        local cost
        for i = 1, 2 do
            if m.ultId[i] ~= 0 and m.ultCost[i] > 0 then cost = zo_min(cost or m.ultCost[i], m.ultCost[i]) end
        end
        if t.points and cost and t.points - m.points >= cost / 2 then t.ultedAt = now end
        t.points = m.points
    end
    t.seen = now
    return m.online and t.ultedAt and now - t.ultedAt < PGU.sv.ultedSeconds * 1000 or false
end

local pool = {}
local list = {}

-- Asks a library for data. If it fails, health and names still work.
local function Ask(library, method, tag)
    local ok, a, b, c = pcall(library[method], library, tag)
    if ok then return a, b, c end
    PGU.Problem(method .. " failed: " .. zo_strsub(tostring(a), 1, 160))
end

local function Read(m, tag)
    local isSelf = AreUnitsEqual(tag, "player")
    m.isSelf = isSelf
    m.name = DisplayName(tag)
    m.leader = IsUnitGroupLeader(tag)
    m.role = ROLE_LETTER[GetGroupMemberSelectedRole(tag)]
    m.online = IsUnitOnline(tag)
    m.dead = IsUnitDead(tag)
    m.rez = m.dead and IsUnitBeingResurrected(tag)
    m.inRange = isSelf or IsUnitInGroupSupportRange(tag)
    m.dist = m.online and not m.leader and IsUnitGrouped("player") and PGU.CrownDistance(tag) or nil
    local hp, _, hpEff = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
    m.hp, m.hpMax = hp or 0, hpEff or 0
    m.shield = PGU.sv.shield and GetUnitAttributeVisualizerEffectInfo(tag, ATTRIBUTE_VISUAL_POWER_SHIELDING,
        STAT_MITIGATION, ATTRIBUTE_HEALTH, COMBAT_MECHANIC_FLAGS_HEALTH) or 0

    local ult = PGU.stats and Ask(PGU.stats, "GetUnitULT", tag)
    if ult then
        m.ultId[1], m.ultId[2] = ult.ult1ID or 0, ult.ult2ID or 0
        m.ultCost[1], m.ultCost[2] = ult.ult1Cost or 0, ult.ult2Cost or 0
        m.points = ult.ultValue
        -- Nothing slotted and no points means nothing has been shared yet.
        if m.ultId[1] == 0 and m.ultId[2] == 0 and (m.points or 0) == 0 then m.points = nil end
    else
        m.ultId[1], m.ultId[2], m.points = 0, 0, nil
    end

    if isSelf then
        m.points = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE)
        local s, sMax = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_STAMINA)
        local g, gMax = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_MAGICKA)
        m.stam = sMax > 0 and s / sMax or 0
        m.mag = gMax > 0 and g / gMax or 0
    elseif PGU.resources then
        local _, _, s = Ask(PGU.resources, "GetStamina", tag)
        local _, _, g = Ask(PGU.resources, "GetMagicka", tag)
        m.stam, m.mag = s, g
    else
        m.stam, m.mag = nil, nil
    end
    m.ulted = JustUlted(tag, m)
end

-- Crown first if wanted, then by role. Players of the same role stay in group order,
-- and anyone without a role goes last.
function PGU.SortMembers(members, count)
    local sv = PGU.sv
    for i = 1, count do
        local m = members[i]
        local place = 0
        if sv.order ~= "group" then
            place = m.role and zo_strfind(sv.order, m.role, 1, true) or 9
        end
        if sv.crownFirst and m.leader then place = -1 end
        m.place = place
    end
    -- Insertion sort: short list, and equal places must not swap.
    for i = 2, count do
        local m, at = members[i], i - 1
        while at >= 1 and members[at].place > m.place do
            members[at + 1] = members[at]
            at = at - 1
        end
        members[at + 1] = m
    end
end

function PGU.ReadGroup()
    local sv, n = PGU.sv, 0
    local function Add(tag)
        n = n + 1
        pool[n] = pool[n] or NewMember()
        Read(pool[n], tag)
        list[n] = pool[n]
    end
    if IsUnitGrouped("player") then
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and DoesUnitExist(tag) and IsUnitPlayer(tag) and n < PGU.MAX then
                Add(tag)
            end
        end
        PGU.SortMembers(list, n)
        -- keep the pool in step with the list so no table is used twice next time
        for i = 1, n do pool[i] = list[i] end
        for i = #list, n + 1, -1 do list[i] = nil end
        PGU.CountMembers(list)
        if not sv.showSelf then
            for i = 1, n do
                if list[i].isSelf then
                    table.remove(list, i)
                    n = n - 1
                    break
                end
            end
        end
    elseif sv.soloCard then
        Add("player")
    end
    for i = #list, n + 1, -1 do list[i] = nil end
    return list
end

---------------------------------------------------------------- example group for the settings screen
local HORN, COLOSSUS, STANDARD, NOVA = 40223, 122388, 32947, 21752
local function Fake(name, hp, max, points, id1, c1, id2, c2, stam, mag, extra)
    local m = { name = name, hp = hp, hpMax = max, points = points, ultId = { id1, id2 }, ultCost = { c1, c2 },
        stam = stam, mag = mag, online = true, inRange = true, dead = false, leader = false, dist = 3 + #name * 7 % 13 }
    for k, v in pairs(extra or {}) do m[k] = v end
    return m
end

function PGU.PreviewGroup()
    local group = {
        Fake("@CrownPlayer", 40000, 40000, 340, HORN, 250, COLOSSUS, 225, .9, .75, { leader = true }),
        Fake("@Jesko", 20300, 40600, 500, STANDARD, 250, NOVA, 200, .8, .6),
        Fake("@PixelMage", 36600, 37800, 124, NOVA, 200, HORN, 250, .5, .95),
        Fake("@Healer_01", 32300, 32300, 210, HORN, 250, NOVA, 200, .65, .4, { ulted = true }),
        Fake("@Bomber-X", 14900, 47700, 88, COLOSSUS, 225, STANDARD, 250, .2, .35, { ulted = true }),
        Fake("@FrontLine", 0, 41000, 60, HORN, 250, STANDARD, 250, 0, 0, { dead = true, dist = 31 }),
        Fake("@OutOfRange", 39900, 39900, 176, STANDARD, 250, HORN, 250, .7, .7, { inRange = false, dist = 118 }),
        Fake("@NoAddon", 33000, 33200, nil, 0, 0, 0, 0, nil, nil),
        Fake("@TankLord", 52100, 52100, 412, COLOSSUS, 225, HORN, 250, 1, 1),
        Fake("@Sneaky99", 27400, 30100, 45, NOVA, 200, STANDARD, 250, .35, .9),
        Fake("@Siege_Pro", 38800, 38800, 251, STANDARD, 250, HORN, 250, .85, .15),
        Fake("@LastPull", 21000, 35000, 199, NOVA, 200, COLOSSUS, 225, .55, .5),
    }
    for i, letter in ipairs({ "t", "d", "d", "h", "d", "t", "d", "h", "t", "d", "d", "h" }) do group[i].role = letter end
    group[1].shield, group[2].shield, group[4].shield, group[5].shield, group[9].shield = 12000, 15500, 6200, 20000, 52100
    return group
end
