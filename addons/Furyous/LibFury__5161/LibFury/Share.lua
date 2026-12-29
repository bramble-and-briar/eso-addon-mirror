-- Sharing with the group: each player's own totals of a fight, sent by whoever turned it on, the same way in every
-- role. LibGroupBroadcast carries them; players whose addons send through LibGroupCombatStats show too. Both are
-- optional. The message and what may change in it: docs/CODE-NOTES.md, "Share.lua".

local L = LibFury
local Roles, Now, FR = L.Roles, L.Roles.Now, L.Fight
local SH = {}
Roles.Share = SH

local NAME = "LibFury_Share"
local PROTOCOL_ID, PROTOCOL_NAME = 470, "FurysRoleTotals"
local VERSION = 1
local SEND_MS = 5000
local STEP = 100                -- totals are sent in steps of 100
local TOTAL_BITS, SECONDS_BITS, SPARE_BITS = 22, 12, 12
local LATE_MS = 15000           -- a last message still belongs to the fight that ended this long ago
local LAST_LAG_MS = 4000        -- it is sent 3 s after its sender left combat, and up to 1 s later
local THOUSAND = 1000
local CUT_LAG_MS = 5500         -- after trash went over into a boss: totals from longer before it hold the trash too
local ICON = 20

local function Seconds(c, now) return math.floor(Now.Ms(c, now) / THOUSAND) end
local function Pct(share) return zo_round(share * 100) .. "%" end

-- The short number of a player, for each role. per(total) = a second.
local function TauntUp(_, entry, per) return Pct(math.min(per(entry.b) / THOUSAND, 1)) end
local function HealedAll(T, entry, per) return T.Short(per(entry.a + (entry.b or 0))) end
local function Damage(T, entry, per) return T.Short(per(entry.a)) end

-- What each role sends: number = its place in the message, parts = what must be counted, totals = the three totals and
-- their seconds. What shows: short in the Battle Box, cells under heads on the Fights tab (false = an empty column).
-- stats = LibGroupCombatStats' name for it, enough = it says all we would send.
local ROLE = {
    tank = { number = 0, lfg = LFG_ROLE_TANK, parts = { "taken", "taunts" }, line = SI_LIBFURY_OTHER_TANKS,
        heads = { SI_LIBFURY_LINE_TAUNT, false, SI_LIBFURY_SHARE_TAKEN }, main = SI_LIBFURY_LINE_TAUNT,
        totals = function(c, now)
            local taunts = Roles.Taunts
            return c.taken, (taunts.Uptime(taunts.Fight(), now) or 0) * Now.Ms(c, now), 0, Seconds(c, now)
        end,
        short = TauntUp,
        cells = function(T, entry, per) return { TauntUp(T, entry, per), "", T.Short(per(entry.a)) } end },
    healer = { number = 1, lfg = LFG_ROLE_HEAL, parts = { "healing" }, line = SI_LIBFURY_OTHER_HEALERS, stats = "HPS",
        heads = { SI_LIBFURY_HEALING, SI_LIBFURY_SHIELDED, SI_LIBFURY_OVERHEAL }, main = SI_LIBFURY_LINE_HPS_SHIELD,
        totals = function(c, now) return c.healing, c.shielded, c.overheal, Seconds(c, now) end,
        short = HealedAll,
        cells = function(T, entry, per)
            local all = entry.a + entry.c
            return { T.Short(per(entry.a)), entry.b and T.Short(per(entry.b)) or "-", Pct(all > 0 and entry.c / all or 0) }
        end },
    dps = { enough = true, number = 2, lfg = LFG_ROLE_DPS, parts = { "damage" }, line = SI_LIBFURY_OTHER_DPS, stats = "DPS",
        heads = { SI_LIBFURY_LINE_DPS, SI_LIBFURY_LINE_BOSS }, main = SI_LIBFURY_LINE_DPS,
        -- Since the first hit, as in the player's own Battle Box.
        totals = function(c, now)
            local sum = c.all
            local ms = sum.first and (c.endMs and sum.last or now) - sum.first or 0
            return sum.dmg, c.onBoss.dmg, 0, math.floor(ms / THOUSAND)
        end,
        short = Damage,
        cells = function(T, entry, per) return { Damage(T, entry, per), entry.b > 0 and T.Short(per(entry.b)) or "-" } end },
}
local BY_NUMBER, ORDER = {}, { "tank", "healer", "dps" }
for key, role in pairs(ROLE) do BY_NUMBER[role.number] = key end

local protocol                  -- nil without LibGroupBroadcast
local stats                     -- LibGroupCombatStats, reading only
local statsSend = {}            -- "HPS" or "DPS" -> true: the library also sends yours; only a reload stops that
local loaded, reading = false, false
local fight                     -- { startMs, endMs, list = entries for the record, by = { [account] = person } }

-- Every message starts with version, role and last. Later versions may only use up the spare bits.
local function Declare(LGB)
    local handler = LGB:RegisterHandler("LibFury")
    handler:SetDisplayName(GetString(SI_LIBFURY_SHARE_NAME))
    handler:SetDescription(GetString(SI_LIBFURY_SHARE_TIP))
    local message = handler:DeclareProtocol(PROTOCOL_ID, PROTOCOL_NAME)
    message:AddField(LGB.CreateNumericField("version", { numBits = 3 }))
    message:AddField(LGB.CreateNumericField("role", { numBits = 2 }))
    message:AddField(LGB.CreateFlagField("last"))
    message:AddField(LGB.CreateNumericField("seconds", { numBits = SECONDS_BITS, trimValues = true }))
    local most = (2 ^ TOTAL_BITS - 1) * STEP
    for _, label in ipairs({ "a", "b", "c" }) do
        message:AddField(LGB.CreateNumericField(label,
            { numBits = TOTAL_BITS, minValue = 0, maxValue = most, precision = STEP, trimValues = true }))
    end
    message:AddField(LGB.CreateReservedField("spare", SPARE_BITS))
    message:OnData(SH.OnData)
    local ready = message:Finalize({ isRelevantInCombat = true, replaceQueuedMessages = true })
    if ready then protocol = message end
end

-- Your role in the group and the toolset for it, when it is installed.
local function Mine()
    local lfg, key, mine = Roles.Selected(), nil, nil
    Roles.Each(function(A, o)
        if o.role == lfg then key, mine = o.key, A end
    end)
    return key, mine
end

-- Your numbers
local function Totals(key)
    local c, now = Now.Fight(), GetFrameTimeMilliseconds()
    if c.startMs == 0 then return nil end
    local a, b, third, seconds = ROLE[key].totals(c, now)
    return { version = VERSION, role = ROLE[key].number, a = a, b = b, c = third, seconds = seconds }
end

-- Is the switch on in the toolset of your role, and can anything be sent?
local function Sharing()
    local key, A = Mine()
    return protocol ~= nil and key ~= nil and A.SV().shareOn == true, key
end

local function Send(last)
    local sharing, key = Sharing()
    if not sharing or not IsUnitGrouped("player") then return end
    if ROLE[key].enough and statsSend[ROLE[key].stats] then return end
    local message = Totals(key)
    if not message then return end
    message.last = last
    protocol:Send(message)
end
local Loop = FR.Every(SEND_MS, function() Send(false) end)

-- You stand in the table too, when there is someone to stand beside.
local function AddYou()
    local key, A = Mine()
    local totals = key and fight and #fight.list > 0 and Totals(key)
    if not totals or fight.you then return end
    fight.you = { who = A.Who("player"), role = key, you = true, seconds = totals.seconds, a = totals.a, b = totals.b, c = totals.c }
    table.insert(fight.list, 1, fight.you)
end

Now.User(function(Want)
    local sharing, key = Sharing()
    if not loaded or not (reading or sharing) then return false end
    if key and IsUnitGrouped("player") then
        for _, part in ipairs(ROLE[key].parts) do Want(part) end
    end
    return true
end)
Now.OnFight(function(what)
    Loop(Sharing() and (what == "start" or what == "back"))
    if what ~= "end" then return end
    Send(true)
    AddYou()
end)

-- The others
local function Person(tag, key)
    local account = GetUnitDisplayName(tag)
    local person = fight.by[account]
    if not person then
        local _, A = Mine()
        Roles.Each(function(other) A = A or other end)
        person = { entry = { who = A.Who(tag) }, before = {} }
        fight.by[account] = person
        fight.list[#fight.list + 1] = person.entry
        table.sort(fight.list, function(one, two)
            if one.you or two.you then return one.you == true and not two.you end
            return one.who < two.who
        end)
    end
    if person.entry.role ~= key then
        person.entry.role, person.before, person.ended = key, {}, false
    end
    return person
end

-- Is this message about the fight you are in, or the one that just ended?
local function Belongs(data)
    if not fight then return false end
    local now = GetFrameTimeMilliseconds()
    if fight.cut and now - data.seconds * THOUSAND < fight.startMs - CUT_LAG_MS then return false end
    if fight.endMs then
        return now - fight.endMs < LATE_MS and now - data.seconds * THOUSAND < fight.endMs
    end
    return not data.last or now - LAST_LAG_MS > fight.startMs
end

local function Redraw() Roles.Each(function(A) A.RefreshPage("fights") end) end

-- Someone who left combat and came back counts from zero again: what they had before is added.
function SH.OnData(tag, data)
    local key = BY_NUMBER[data.role]
    if data.version ~= VERSION or not key or AreUnitsEqual(tag, "player") then return end
    if not Sharing() or not Belongs(data) then return end
    local person = Person(tag, key)
    local entry, before = person.entry, person.before
    local again = entry.a and (person.ended or data.a < entry.a - (before.a or 0))
    for _, field in ipairs({ "seconds", "a", "b", "c" }) do
        if again then before[field] = entry[field] end
        entry[field] = (before[field] or 0) + data[field]
    end
    person.ended, entry.rate = data.last, nil
    if not data.last or not fight.endMs then return end
    AddYou()
    Redraw()
end

-- LibGroupCombatStats sends thousands per second over the fight. Its "overheal" is all healing, overheal included, and
-- its "dmg" is hundreds per second on the boss when there is one.
local function OnStats(key, tag, Rate)
    if not fight or fight.endMs or AreUnitsEqual(tag, "player") then return end
    if GetGroupMemberSelectedRole(tag) ~= ROLE[key].lfg then return end
    local entry = Person(tag, key).entry
    if entry.a then return end           -- their own toolset tells more
    entry.rate = Rate()
end
local function OnHealing(tag, data)
    OnStats("healer", tag, function()
        return { a = data.hps * THOUSAND, c = math.max(data.overheal - data.hps, 0) * THOUSAND }
    end)
end
local function OnDamage(tag, data)
    OnStats("dps", tag, function()
        local boss = data.dmgType == LibGroupCombatStats.DAMAGE_BOSS and data.dmg * STEP
        return { a = data.dps * THOUSAND, b = boss or 0 }
    end)
end

-- What the group did in the fight you are in or the last one. The same table goes into the saved fight, so a last
-- message that comes a moment later is in there too.
function SH.List() return fight and fight.list end

local function Same(perSecond) return perSecond end

-- The numbers of one player: the short one, those under the heads, and whether their shields are missing.
local function Numbers(T, entry)
    local role, from, per = ROLE[entry.role], entry.rate, Same
    if entry.a then
        local seconds = math.max(entry.seconds, 1)
        from, per = entry, function(total) return total / seconds end
    end
    return role.short(T, from, per), role.cells(T, from, per), entry.role == "healer" and from.b == nil
end

local function Tip(key, main, cells)
    local tip = {}
    local function Add(head, text) tip[#tip + 1] = string.format(GetString(SI_LIBFURY_PAGE_LINE), GetString(head), text) end
    if key == "healer" then Add(ROLE[key].main, main) end
    for i, head in ipairs(ROLE[key].heads) do
        if head then Add(head, cells[i]) end
    end
    return table.concat(tip, "\n")
end

-- The lines of the Battle Box: one for each role, with a row for each player who shares.
function SH.Rows(R, T, key)
    local icon = zo_iconFormat(ZO_GetKeyboardRoleIcon(ROLE[key].lfg), ICON, ICON)
    for _, entry in ipairs(SH.List() or {}) do
        if entry.role == key and not entry.you then
            local main, cells, noShields = Numbers(T, entry)
            R.Add(icon .. entry.who, main, { color = T.TEXT, tip = Tip(key, main, cells) })
            if noShields then R.Add(GetString(SI_LIBFURY_NO_SHIELDS), nil, { nameColor = T.MUTED }) end
        end
    end
end

-- Their own role "group": a toolset that keeps its role's lines with a fight must not get these, the fight has
-- its own part for the group. value is there because every line of a box has one.
local function NoValue() return "-", "MUTED" end
SH.LINES = {}
for _, key in ipairs(ORDER) do
    SH.LINES[#SH.LINES + 1] = { key = key .. "Others", role = "group", name = ROLE[key].line, tip = SI_LIBFURY_OTHERS_TIP,
        needs = { "time" }, value = NoValue, rows = function(R, T) SH.Rows(R, T, key) end }
end

-- The part of a fight on the Fights tab: a table for each role, your own role first, a row for each player.
local function DrawRole(T, lines, list, key)
    local names, missing = {}, false
    for i, head in ipairs(ROLE[key].heads) do
        names[i] = ""
        if head then names[i] = GetString(head) end
    end
    lines.Add(Roles.Name(key), "head")
    lines.Heads(unpack(names))
    for _, entry in ipairs(list) do
        if entry.role == key then
            local main, cells, noShields = Numbers(T, entry)
            missing = missing or noShields
            local who = entry.you and string.format(GetString(SI_LIBFURY_SHARED_YOU), entry.who) or entry.who
            lines.Row(who, cells, Tip(key, main, cells))
        end
    end
    if missing then lines.Add(GetString(SI_LIBFURY_SHARED_NO_SHIELDS), "sub") end
end

local function Draw(A, lines, rec)
    local list = rec.shared or {}
    if #list < 2 then return end
    lines.Add(GetString(SI_LIBFURY_SHARED), "title")
    lines.Add(GetString(SI_LIBFURY_SHARED_NOTE), "sub")
    local has = {}
    for _, entry in ipairs(list) do has[entry.role] = true end
    local keys = { A.about.key }
    for _, key in ipairs(ORDER) do
        if key ~= A.about.key then keys[#keys + 1] = key end
    end
    for _, key in ipairs(keys) do
        if has[key] then DrawRole(A.Theme, lines, list, key) end
    end
end
function SH.Part(A)
    return { key = "shared", name = SI_LIBFURY_SHARED, draw = function(lines, rec) Draw(A, lines, rec) end }
end

-- On and off. Our own message is read only by who shares; what the library brings needs no switch.
local function OnFight(what, startMs, endMs, goesOn, leftAt)
    if what == "start" then
        fight = { startMs = startMs, list = {}, by = {}, cut = fight and fight.goesOn }
    elseif fight then
        -- Not when the boss died: adds can keep the group in combat, and last messages come after that.
        fight.endMs, fight.goesOn = leftAt or endMs or GetFrameTimeMilliseconds(), goesOn
    end
end

local function Read(on)
    if on == reading then return end
    reading = on
    if on then FR.On(NAME, "fight", OnFight) else FR.Off(NAME, "fight") end
    if not on then fight = nil end
    Now.Refresh()
    if not stats then return end
    local lib = LibGroupCombatStats
    for event, fn in pairs({ [lib.EVENT_GROUP_HPS_UPDATE] = OnHealing, [lib.EVENT_GROUP_DPS_UPDATE] = OnDamage }) do
        if on then stats:RegisterForEvent(event, fn) else stats:UnregisterForEvent(event, fn) end
    end
end

local function Shows(A)
    local sv = A.SV()
    local any = sv.fightsOn == true
    for _, line in ipairs(SH.LINES) do any = any or (sv.liveOn and sv.liveLines[line.key]) == true end
    return any
end

function SH.Refresh()
    if not loaded then return end
    local any = false
    Roles.Each(function(A) any = any or Shows(A) end)
    Read(any and (stats ~= nil or Sharing()))
    local sharing, key = Sharing()
    local name = sharing and ROLE[key].stats
    if stats and name and not statsSend[name] then
        statsSend[name] = true
        LibGroupCombatStats.RegisterAddon(NAME .. name, { name })
    end
end

function SH.Ready() return protocol ~= nil end

-- Once for each role toolset that loads. The new lines and part start ticked: they show nothing until someone shares.
function SH.Load(A, o)
    local sv, part = A.SV(), o.key .. ".shared"
    for _, line in ipairs(SH.LINES) do
        if sv.liveLines[line.key] == nil then sv.liveLines[line.key] = true end
    end
    if sv.fightsLines[part] == nil then sv.fightsLines[part] = true end
    A.OnRefresh(SH.Refresh)
    if loaded then return end
    loaded = true
    if LibGroupBroadcast then Declare(LibGroupBroadcast) end
    -- An empty list only reads: naming HPS or DPS here would start sending.
    if LibGroupCombatStats then stats = LibGroupCombatStats.RegisterAddon(NAME, {}) end
end

-- The box on the settings page of every role toolset.
function SH.Box(A)
    local group = { heading = GetString(SI_LIBFURY_WHAT_IT_SHOWS),
        A.Switch("shareOn", GetString(SI_LIBFURY_SHARE_SWITCH), GetString(SI_LIBFURY_SHARE_TIP), function() return protocol == nil end) }
    group[#group + 1] = { type = "description", text = GetString(SI_LIBFURY_SHARE_TEXT) }
    return A.OptionBox(GetString(SI_LIBFURY_SHARE_NAME), GetString(SI_LIBFURY_SHARE_TIP), { group }, "shareOn")
end
