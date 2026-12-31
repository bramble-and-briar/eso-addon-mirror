-- Where the numbers come from: health from the game, the rest from the group-sharing libraries.
local PS = PixelSquad
local ULT_SLOT = ACTION_BAR_ULTIMATE_SLOT_INDEX + 1
local BARS = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }

local members = {}      -- by character name, so members keep their state when the group order changes
PS.members = members

local function NewMember()
    return {
        name = "", online = true, dead = false, inRange = true, isLeader = false, isSelf = false,
        health = 0, maxHealth = 0, shield = 0, magicka = 0, stamina = 0, ult = nil,
        hasUlts = false, hasPools = false,
        ults = { { cost = 0 }, { cost = 0 } },
        steadyHealth = {}, steadyShield = {}, steadyMagicka = {}, steadyStamina = {},
    }
end
PS.NewMember = NewMember

function PS.ConnectLibraries()
    if LibGroupBroadcast then
        PS.resources = LibGroupBroadcast:GetHandlerApi("GroupResources")
    end
    if LibGroupCombatStats then
        PS.ultStats = LibGroupCombatStats.RegisterAddon(PS.name, { "ULT" })
    end
end

-- Group ult values arrive every couple of seconds, so a cast shows up as a big drop.
local function WatchUlt(m, value, now)
    local previous = m.ult
    m.ult = value
    if not value or not previous or m.dead or now < zo_max(PS.quietUntil or 0, m.quietUntil or 0) then return end
    local cheapest
    for i = 1, 2 do
        local cost = m.ults[i].cost
        if cost > 0 and (not cheapest or cost < cheapest) then cheapest = cost end
    end
    if previous - value >= (cheapest or 100) * 0.6 then
        m.ultedAt = now
        m.ultedUntil = now + PS.sv.ultedSeconds * 1000
    end
end
PS.WatchUlt = WatchUlt

local function SetUlt(slot, abilityId, cost)
    if slot.id ~= abilityId then
        slot.id = abilityId
        local icon = abilityId and abilityId > 0 and GetAbilityIcon(abilityId) or nil
        slot.icon = icon ~= "" and icon or nil
    end
    slot.cost = cost or 0
end

local MAX_SETTLE, MAX_HOLD, MAX_BIG, REAL_HIT = 300, 5000, 0.2, 0.03

-- Swapping weapon bars can change a maximum (different sets or enchants per bar), which would make a bar
-- jump although nobody was hit or healed. So a small change of the maximum keeps the bar where it was. The new
-- maximum takes over during a later real change, straight away when full, or at once if the change is big.
local function Steady(s, value, maximum, now)
    if maximum <= 0 then return s.shown or 0 end
    if not s.max then
        s.max, s.ref = maximum, maximum
    elseif maximum ~= s.max then
        s.old, s.before, s.changedAt, s.max = s.ref, s.shown, now, maximum
    end
    if s.changedAt then
        local age = now - s.changedAt
        if value >= maximum or zo_abs(maximum - s.old) > s.old * MAX_BIG then
            s.ref, s.changedAt = maximum, nil
        elseif age <= MAX_SETTLE then
            -- The game may scale the value with the maximum or leave it, so use whichever moves the bar less.
            local kept, fresh = zo_min(1, value / s.old), value / maximum
            s.ref = zo_abs(kept - s.before) <= zo_abs(fresh - s.before) and s.old or maximum
        elseif s.ref == maximum or (age > MAX_HOLD and value ~= s.value)
            or zo_abs(value - s.value) > maximum * REAL_HIT or zo_abs(s.shown - s.before) > REAL_HIT then
            s.ref, s.changedAt = maximum, nil
        end
    end
    s.value = value
    s.shown = value >= maximum and 1 or zo_clamp(value / s.ref, 0, 1)
    return s.shown
end

local function ReadPools(m, now)
    local value, maximum = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_MAGICKA)
    m.magicka = Steady(m.steadyMagicka, value, maximum, now)
    value, maximum = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_STAMINA)
    m.stamina = Steady(m.steadyStamina, value, maximum, now)
end

local function ReadSelf(m, now)
    ReadPools(m, now)
    for i = 1, 2 do
        SetUlt(m.ults[i], GetSlotBoundId(ULT_SLOT, BARS[i]), GetSlotAbilityCost(ULT_SLOT, COMBAT_MECHANIC_FLAGS_ULTIMATE, BARS[i]))
    end
    WatchUlt(m, (GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE)), now)
end

local function ReadOther(m, tag, now)
    if PS.resources then
        local _, _, magicka = PS.resources:GetMagicka(tag)
        local _, _, stamina = PS.resources:GetStamina(tag)
        m.magicka, m.stamina = magicka or 0, stamina or 0
        m.hasPools = magicka ~= nil or stamina ~= nil
    end
    local ult = PS.ultStats and PS.ultStats:GetUnitULT(tag)
    if ult and (ult._lastUpdated or 0) > 0 then
        SetUlt(m.ults[1], ult.ult1ID, ult.ult1Cost)
        SetUlt(m.ults[2], ult.ult2ID, ult.ult2Cost)
        WatchUlt(m, ult.ultValue, now)
    else
        SetUlt(m.ults[1], 0, 0)
        SetUlt(m.ults[2], 0, 0)
        m.ult = nil
    end
end

local function ReadShield(m, tag, maxHealth, now)
    local shield = GetUnitAttributeVisualizerEffectInfo(tag, ATTRIBUTE_VISUAL_POWER_SHIELDING, STAT_MITIGATION,
        ATTRIBUTE_HEALTH, COMBAT_MECHANIC_FLAGS_HEALTH)
    return Steady(m.steadyShield, shield or 0, maxHealth, now)
end

local function SetDead(m, dead, now)
    if dead and not m.dead then
        -- Someone already dead when first seen gets the callout without the flash.
        m.diedAt = m.known and now or now - 5000
        m.ultedUntil = nil
    end
    m.dead, m.known = dead, true
end

-- Values the game itself knows are read every frame, so bars follow them without waiting.
function PS.ReadLive(m, now)
    if not m.tag or not m.online or m.dead or GetUnitName(m.tag) ~= m.key then return end
    local current, maximum = GetUnitPower(m.tag, COMBAT_MECHANIC_FLAGS_HEALTH)
    if not maximum or maximum <= 0 then return end
    local health = Steady(m.steadyHealth, current, maximum, now)
    local shield = ReadShield(m, m.tag, maximum, now)
    if not m.isSelf then return health, shield end
    ReadPools(m, now)
    return health, shield, m.magicka, m.stamina
end

local function HasUltReady(m)
    if not m.online or not m.hasUlts or m.dead or not m.ult then return false end
    for i = 1, 2 do
        local cost = m.ults[i].cost
        if m.ults[i].icon and cost > 0 and m.ult >= cost then return true end
    end
    return false
end

local function ShownName(m, name)
    local hide = PS.sv.hideAt
    if m.rawName ~= name or m.hidAt ~= hide then
        m.rawName, m.hidAt = name, hide
        m.name = hide and name:gsub("^@", "") or name
    end
end

local DISTANCE_EVERY = 200
local origin = {}       -- where distance is measured from

local function ReadOrigin(sv, now)
    if not sv.showDistance or now < (origin.nextAt or 0) then return false end
    origin.nextAt = now + DISTANCE_EVERY
    local tag = "player"
    if sv.distanceFrom == "leader" then
        tag = GetGroupLeaderUnitTag()
        if not tag or tag == "" or not IsUnitOnline(tag) then tag = "player" end
    end
    origin.tag = tag
    origin.zone, origin.x, origin.y, origin.z = GetUnitRawWorldPosition(tag)
    return true
end

-- Whole metres, -1 when they are in another zone, nil when there is nothing to show.
local function ReadDistance(m, tag)
    if not m.online or AreUnitsEqual(tag, origin.tag) then return nil end
    local zone, x, y, z = GetUnitRawWorldPosition(tag)
    if not zone or zone == 0 or zone ~= origin.zone then return -1 end
    if x == 0 and z == 0 then return nil end
    x, y, z = x - origin.x, y - origin.y, z - origin.z
    return zo_round(math.sqrt(x * x + y * y + z * z) / 100)
end

local function ReadProfile(m, tag, now)
    if now < (m.profileAt or 0) then return end
    m.profileAt = now + 5000
    local points = GetUnitChampionPoints(tag)
    if points and points > 0 then
        m.cp = tostring(points)
    else
        local level = GetUnitLevel(tag)
        m.cp = level and level > 0 and "L" .. level or nil
    end
    local class = GetUnitClassId(tag)
    m.classIcon = class and class > 0 and ZO_GetGamepadClassIcon(class) or nil
end

local round = 0         -- marks who was seen this time, so nobody left behind is kept

-- Fills "list" with the members to show, in order.
function PS.ReadGroup(list, now)
    local sv, count = PS.sv, 0
    round = round + 1
    PS.readyCount = 0
    local measure = ReadOrigin(sv, now)
    local size = GetGroupSize()
    local solo = size == 0
    if solo and sv.showSolo then size = 1 end
    for i = 1, size do
        local tag
        if solo then tag = "player" else tag = GetGroupUnitTagByIndex(i) end
        if tag then
            local key = GetUnitName(tag)
            if not key or key == "" then key = tag end     -- still loading in
            local m = members[key]
            if not m then
                m = NewMember()
                members[key] = m
            end
            m.seen = round
            m.tag, m.key = tag, key
            m.isSelf = AreUnitsEqual(tag, "player")
            local display = GetUnitDisplayName(tag)
            ShownName(m, display and display ~= "" and display or key)
            local online = m.isSelf or IsUnitOnline(tag)
            -- Ult values settle after someone logs back in, which must not read as a cast.
            if online and not m.online then m.quietUntil = now + 8000 end
            m.online = online
            SetDead(m, m.online and IsUnitDead(tag), now)
            m.inRange = m.isSelf or IsUnitInGroupSupportRange(tag)
            m.isLeader = IsUnitGroupLeader(tag)
            if sv.showCP or sv.showClass then ReadProfile(m, tag, now) end
            if measure then m.distance = ReadDistance(m, tag) end
            local health, maxHealth = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
            -- Far-away members can report no health at all, so keep what was last known.
            if maxHealth and maxHealth > 0 then
                m.health, m.maxHealth = health, maxHealth
                if m.online and not m.dead then m.ratio = Steady(m.steadyHealth, health, maxHealth, now) end
            end
            m.shield = ReadShield(m, tag, m.maxHealth, now)
            if not m.online then
                m.ult = nil
                m.hasPools, m.hasUlts = false, false
            elseif m.isSelf then
                ReadSelf(m, now)
                m.hasPools = true
            else
                ReadOther(m, tag, now)
            end
            if m.online then m.hasUlts = m.ults[1].icon ~= nil or m.ults[2].icon ~= nil end
            if HasUltReady(m) then PS.readyCount = PS.readyCount + 1 end
            if sv.showSelf or solo or not m.isSelf then
                count = count + 1
                if sv.leaderFirst and m.isLeader then
                    table.insert(list, 1, m)
                else
                    list[count] = m
                end
            end
        end
    end
    for key, m in pairs(members) do
        if m.seen ~= round then members[key] = nil end
    end
    return count
end

-- A pretend group, so everything can be placed and coloured while solo.
local PREVIEW_NAMES = {
    "@You", "@PixelKnight", "@Zerg_Surfer", "@HealsPlz", "@Bombtato", "@Siege_Goblin",
    "@Lil.Atro", "@KeepFlipper", "@RollDodge99", "@NoStamNoCry", "@Emp_Slayer", "@LastOneIn",
}
local PREVIEW_ULTS = { 28988, 27706, 86109, 38563, 23634, 22223 }
local PREVIEW_HEALTH = { 1, 0.82, 0.88, 0.55, 0.61, 0.25, 0.48, 0.9, 0.72, 1 }
local PREVIEW_SHIELD = { 0, 0.3, 0.22, 0.1, 0, 0, 0.4, 0.25 }
local PREVIEW_POOL = { 1, 0.86, 0.72, 0.78, 0.6, 0.45, 0.5, 0.3, 0.42, 0.7, 0.85 }
local preview = {}

function PS.ReadPreview(list, now)
    PS.readyCount = 0
    for i = 1, PS.previewCount do
        local m = preview[i]
        if not m then
            m = NewMember()
            m.maxHealth = 30000 + i * 1300
            m.isSelf, m.isLeader = i == 1, i == 2
            m.points = (i * 97) % 260
            for u = 1, 2 do
                SetUlt(m.ults[u], PREVIEW_ULTS[(i + u * 2) % #PREVIEW_ULTS + 1], u == 1 and 200 or 250)
            end
            m.cp = tostring(210 + (i * 613) % 2400)
            preview[i] = m
        end
        m.classIcon = ZO_GetGamepadClassIcon((i * 5) % 6 + 1)
        m.distance = i > 1 and zo_floor((i * 9) % 34 + 6 + 5 * math.sin(now / 1500 + i)) or nil
        local mine = i == 1 and GetDisplayName() or ""
        ShownName(m, mine ~= "" and mine or PREVIEW_NAMES[i])
        m.online = i ~= 4 or zo_floor(now / 5000) % 2 == 0
        -- Players 5 and 6 share only part of their data, to show how the bars fill the gaps.
        m.hasPools, m.hasUlts = m.online and i ~= 5 and i ~= 6, m.online and i ~= 6
        -- Hits, heals and casts come in jumps, like a real fight.
        local beat = zo_floor(now / 900 + i * 0.37) + i * 3
        m.health = zo_floor(m.maxHealth * PREVIEW_HEALTH[beat % #PREVIEW_HEALTH + 1])
        m.magicka = PREVIEW_POOL[(beat + 2) % #PREVIEW_POOL + 1]
        m.stamina = PREVIEW_POOL[(beat + 6) % #PREVIEW_POOL + 1]
        m.shield = PREVIEW_SHIELD[(beat + i) % #PREVIEW_SHIELD + 1]
        SetDead(m, i == 3 and now % 9000 > 5500, now)
        if m.dead then m.health = 0 end
        m.inRange = i ~= 6
        m.points = m.points + 2
        if m.points >= 330 then m.points = m.points - 250 end
        if not m.dead then WatchUlt(m, m.points, now) end
        if HasUltReady(m) then PS.readyCount = PS.readyCount + 1 end
        list[i] = m
    end
    return PS.previewCount
end
