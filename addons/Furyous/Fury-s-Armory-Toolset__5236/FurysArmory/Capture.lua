-- Fury's Armory Toolset: reading what you have on now (a "snapshot") and comparing two snapshots.
--   A snapshot holds: curse, mundus, every skill you bought (line, skill, rank or morph), both
--   bars, attribute points, worn gear (by the item's own id, with its link) and the champion bar.

local A = FurysArmory
A.captureInner = {}   -- what the Capture files share
local I = A.captureInner

-- The werewolf bar is saved when it has skills on it, and loaded only while you have the Werewolf
-- skill line.
A.BARS = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP, HOTBAR_CATEGORY_WEREWOLF }
A.BAR_NAMES = { [HOTBAR_CATEGORY_PRIMARY] = GetString(SI_FURYSARMORY_FRONT_BAR),
    [HOTBAR_CATEGORY_BACKUP] = GetString(SI_LIBFURY_W_BACK_BAR),
    [HOTBAR_CATEGORY_WEREWOLF] = GetString(SI_FURYSARMORY_WEREWOLF_BAR) }

-- The game only saves werewolf bar changes while the Werewolf skill line is yours.
function A.WerewolfOn()
    local line = SKILLS_DATA_MANAGER:GetWerewolfSkillLineData()
    return line and line:IsAvailable() or false
end

-- Can this bar be read or changed now?
function A.BarUsable(cat)
    return cat ~= HOTBAR_CATEGORY_WEREWOLF or A.WerewolfOn()
end

-- Has a saved werewolf bar any skill on it? The ultimate slot doesn't count: the game puts Werewolf
-- Transformation there by itself.
function A.BarHasAny(bar)
    local ult = A.LAST_SLOT - A.FIRST_SLOT + 1
    for i, e in ipairs(bar or {}) do
        local isUlt = (e.s or (A.FIRST_SLOT + i - 1)) == A.LAST_SLOT or (not e.s and i == ult)
        if not isUlt and (e.l or (e.id and e.id ~= 0) or e.keep) then return true end
    end
    return false
end
A.FIRST_SLOT = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1
A.LAST_SLOT = ACTION_BAR_ULTIMATE_SLOT_INDEX + 1
A.ATTRS = { ATTRIBUTE_HEALTH, ATTRIBUTE_MAGICKA, ATTRIBUTE_STAMINA }
-- weapons first, so a two-handed weapon goes on before the off-hand slot is looked at
A.GEAR = {
    EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF,
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
}

local function Clean(text) return zo_strformat("<<1>>", text or "") end

function A.SkillData(lineId, index)
    local line = SKILLS_DATA_MANAGER:GetSkillLineDataById(lineId)
    return line and line:GetSkillDataByIndex(index) or nil
end

local function SkillName(skillData)
    local progression = skillData:GetCurrentProgressionData()
    return progression and Clean(progression:GetName()) or "?"
end

-- A small saved file. A saved build used to write every bought skill as its own little table (about
-- 900 saved values a build) and every champion star as another.
local PACK_BYTES = 1500          -- a saved text value has to stay well under 2000 bytes
local unpacked = {}              -- [build] = { skills = list, spent = list } made from the text

local function Chunks(records)
    local out, line, size = {}, {}, 0
    for _, r in ipairs(records) do
        if size + #r + 1 > PACK_BYTES and #line > 0 then
            out[#out + 1] = table.concat(line, "~")
            line, size = {}, 0
        end
        line[#line + 1] = r
        size = size + #r + 1
    end
    if #line > 0 then out[#out + 1] = table.concat(line, "~") end
    return out
end

-- Skills are written line by line, "<line>:<skill>.<rank or morph>[p],..." (p = passive), in the order
-- they were saved. No names: A.SkillLabel looks one up when it is shown.
local function PackSkills(list)
    local records, line, parts = {}, nil, nil
    for _, e in ipairs(list) do
        if e.l ~= line then
            if parts then records[#records + 1] = line .. ":" .. table.concat(parts, ",") end
            line, parts = e.l, {}
        end
        parts[#parts + 1] = e.i .. "." .. (e.k or 0) .. (e.p and "p" or "")
    end
    if parts then records[#records + 1] = line .. ":" .. table.concat(parts, ",") end
    return Chunks(records)
end

-- One saved record, in either of the two forms that were written.
local function UnpackRecord(list, record)
    if string.find(record, "^", 1, true) then
        -- And .47 wrote one skill a record: line^skill^rank^passive^name
        local l, i, k, p = string.match(record, "^(%d+)%^(%d+)%^(%-?%d+)%^(%d)")
        if l then
            list[#list + 1] = { l = tonumber(l), i = tonumber(i), k = tonumber(k), p = p == "1" or nil }
        end
        return
    end
    local l, rest = string.match(record, "^(%d+):(.*)$")
    l = tonumber(l)
    if not l then return end
    for i, k, p in string.gmatch(rest, "(%d+)%.(%-?%d+)(p?)") do
        list[#list + 1] = { l = l, i = tonumber(i), k = tonumber(k), p = p == "p" or nil }
    end
end

local function UnpackSkills(chunks)
    local list = {}
    for _, chunk in ipairs(chunks) do
        for record in string.gmatch(chunk, "[^~]+") do UnpackRecord(list, record) end
    end
    return list
end

local function PackSpent(list)
    local records = {}
    for _, e in ipairs(list) do records[#records + 1] = e.id .. "^" .. e.p end
    return Chunks(records)
end

local function UnpackSpent(chunks)
    local list = {}
    for _, chunk in ipairs(chunks) do
        for id, p in string.gmatch(chunk, "(%d+)%^(%d+)") do
            list[#list + 1] = { id = tonumber(id), p = tonumber(p) }
        end
    end
    return list
end

local function Unpacked(s)
    local u = unpacked[s]
    if not u then
        u = {}
        unpacked[s] = u
    end
    return u
end

-- Every bought skill of a build, as a list of { l, i, k, p, n }. Read only: to change the list,
-- hand the changed one to A.SetSkills.
function A.Skills(s)
    if s.skills then return s.skills end
    if not s.sk then return {} end
    local u = Unpacked(s)
    if not u.skills then u.skills = UnpackSkills(s.sk) end
    return u.skills
end

function A.SetSkills(s, list)
    s.skills, s.sk = list, nil
    unpacked[s] = nil
end

-- Every champion point of a build, star by star; nil for a build saved before those were kept.
function A.Spent(s)
    if s.cpSpent then return s.cpSpent end
    if not s.cps then return nil end
    local u = Unpacked(s)
    if not u.spent then u.spent = UnpackSpent(s.cps) end
    return u.spent
end

-- Puts one build to rest. The lists it had stay at hand for this session.
function A.PackSnap(s)
    if type(s) ~= "table" then return end
    if s.skills then
        Unpacked(s).skills = s.skills
        s.sk, s.skills = PackSkills(s.skills), nil
    end
    if s.cpSpent then
        Unpacked(s).spent = s.cpSpent
        s.cps, s.cpSpent = PackSpent(s.cpSpent), nil
    end
end

-- A saved skill's name, for a note or a list: looked up from the game, in the rank or morph that was
-- saved.
function A.SkillLabel(e)
    if e.n then return e.n end
    local skill = A.SkillData(e.l, e.i)
    local progression = skill and (skill:GetProgressionData(e.k or 0) or skill:GetCurrentProgressionData())
    return progression and Clean(progression:GetName()) or "?"
end

-- A character at rest. Everything Fury's Armory Toolset keeps for a character (its variations, gear
-- sets, groups, backups, Undo) is one text, cut into lines, while that character is not the one you
-- play: c = { who = name, z = { lines } }.
local function Write(v, out)
    local kind = type(v)
    if kind == "number" then
        local text = tostring(v)
        if tonumber(text) ~= v then text = string.format("%.17g", v) end
        out[#out + 1] = "n" .. text .. ";"
    elseif kind == "boolean" then
        out[#out + 1] = v and "t" or "f"
    elseif kind == "string" then
        out[#out + 1] = "s" .. #v .. ":" .. v
    elseif kind == "table" then
        out[#out + 1] = "{"
        for k, x in pairs(v) do
            local kk, xk = type(k), type(x)
            if (kk == "number" or kk == "string") and (xk == "number" or xk == "boolean" or xk == "string" or xk == "table") then
                Write(k, out)
                Write(x, out)
            end
        end
        out[#out + 1] = "}"
    end
end

-- Reads one value at pos: the value and the position after it, or nil when the text is damaged.
local function Read(s, pos)
    local c = string.sub(s, pos, pos)
    if c == "n" then
        local stop = string.find(s, ";", pos, true)
        local value = stop and tonumber(string.sub(s, pos + 1, stop - 1))
        if value == nil then return nil end
        return value, stop + 1
    elseif c == "t" then
        return true, pos + 1
    elseif c == "f" then
        return false, pos + 1
    elseif c == "s" then
        local colon = string.find(s, ":", pos, true)
        local len = colon and tonumber(string.sub(s, pos + 1, colon - 1))
        if not len or colon + len > #s then return nil end
        return string.sub(s, colon + 1, colon + len), colon + len + 1
    elseif c == "{" then
        local t = {}
        pos = pos + 1
        while string.sub(s, pos, pos) ~= "}" do
            local k, v
            k, pos = Read(s, pos)
            if k == nil or pos == nil then return nil end
            v, pos = Read(s, pos)
            if v == nil or pos == nil then return nil end
            t[k] = v
        end
        return t, pos + 1
    end
    return nil
end

-- Cuts a text into saved lines. Never inside a character of more than one byte.
local function Cut(text)
    local out, at, size = {}, 1, #text
    while at <= size do
        local stop = zo_min(at + PACK_BYTES - 1, size)
        while stop < size and stop > at do
            local b = string.byte(text, stop + 1)
            if b < 128 or b >= 192 then break end
            stop = stop - 1
        end
        out[#out + 1] = string.sub(text, at, stop)
        at = stop + 1
    end
    return out
end

local AWAKE = { who = true, cur = true }   -- stays readable while the character is at rest

-- Wakes a character: its text becomes tables again. Damaged text is never thrown away: it is
-- kept under zBad and the character starts empty.
local kept   -- { c, z, body } of this character, across a loading screen

function A.Wake(c)
    if not c.z then return end
    -- After a loading screen the tables put to rest a moment ago are still in memory, so they are
    -- handed back as they are. Reading the whole text again cost a hitch after every zone change; only
    -- a real login or reload reads it now.
    if kept and kept.c == c and kept.z == c.z then
        for k, v in pairs(kept.body) do
            if c[k] == nil then c[k] = v end
        end
        c.z = nil
        kept = nil
        return
    end
    local text = table.concat(c.z)
    local body, pos = Read(text, 1)
    if type(body) == "table" and pos == #text + 1 then
        for k, v in pairs(body) do
            if c[k] == nil then c[k] = v end
        end
    else
        c.zBad = c.z
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_THE_SAVED_DATA_OF_COULD_NOT_BE),
            tostring((c.who or GetString(SI_FURYSARMORY_THIS_CHARACTER)))))
    end
    c.z = nil
end

-- Puts a character to rest. The text is read back once before the tables are let go; if that
-- fails the character simply stays as tables.
function A.Rest(c)
    if c.z then return end
    -- The name of the build last loaded stays readable (A.BuildNames)
    c.cur = A.BuildNameOf(c)
    for _, var in pairs(c.vars or {}) do A.PackSnap(var.snap) end
    if c.undo then A.PackSnap(c.undo.snap) end
    local body = {}
    for k, v in pairs(c) do
        if not AWAKE[k] and k ~= "zBad" then body[k] = v end
    end
    local out = {}
    Write(body, out)
    local text = table.concat(out)
    local back, pos = Read(text, 1)
    if type(back) ~= "table" or pos ~= #text + 1 then return end
    for k in pairs(body) do c[k] = nil end
    c.z = Cut(text)
    local chars = A.SV().chars
    if chars and chars[GetCurrentCharacterId()] == c then kept = { c = c, z = c.z, body = body } end
end

-- Every character goes to rest: each time the game is about to save (logout, quit, reload, and
-- every loading screen, which looks the same to an addon). A load that is running keeps its
-- character awake.
function A.PackAll()
    local mine = A.SV().chars and A.SV().chars[GetCurrentCharacterId()]
    for _, c in pairs(A.SV().chars or {}) do
        if not (c == mine and A.IsLoading()) then A.Rest(c) end
    end
    -- Shared builds keep their skills as text too (they stay out of A.Rest)
    if not A.IsLoading() then
        for _, var in pairs((A.SV().shared or {}).vars or {}) do
            var.snap.gear = {}   -- picked again by description at every load
            A.PackSnap(var.snap)
        end
    end
    unpacked = {}
end

-- When the addon loads: what an older version saved as tables is tidied and put to rest. A character
-- already at rest is not touched (and not read), so this costs nothing from then on.
-- Once per character: the old armory copies go, and every saved skill list is written in today's form.
local function Reform(c)
    if c.form == 48 then return end
    c.armoryFull = nil
    if c.firstBackup then
        c.backup = nil
    elseif c.backup then
        c.firstBackup, c.backup = c.backup, nil
    end
    local function Renew(s)
        if type(s) == "table" and (s.sk or s.skills) then A.SetSkills(s, A.Skills(s)) end
    end
    for _, var in pairs(c.vars or {}) do Renew(var.snap) end
    if c.undo then Renew(c.undo.snap) end
    c.form = 48
end

function A.TidySaved()
    -- The game-id lists read once by /script for the example builds
    local sv = A.SV()
    for _, key in ipairs({ "passiveDump", "skillDump", "scribeDump", "setDump", "glyphDump", "miscDump", "craftDump" }) do sv[key] = nil end
    for _, c in pairs(A.SV().chars or {}) do
        if not c.z then
            Reform(c)
            A.Rest(c)
        end
    end
    unpacked = {}
end

-- The scripts on every scribed skill you have bought: { ["line:index"] = "script:script:script" }.
-- "script:script:script" for a bought scribed skill with any script on it, else nil.
local function ScriptsOf(skill)
    if not (skill:IsCraftedAbility() and skill:IsPurchased()) then return nil end
    local a, b, c = GetCraftedAbilityActiveScriptIds(skill:GetCraftedAbilityId())
    if a == 0 and b == 0 and c == 0 then return nil end
    return a .. ":" .. b .. ":" .. c
end

function A.LiveScripts()
    local out = {}
    for _, typeData in SKILLS_DATA_MANAGER:SkillTypeIterator() do
        for _, line in typeData:SkillLineIterator() do
            for _, skill in line:SkillIterator() do
                out[line:GetId() .. ":" .. skill:GetSkillIndex()] = ScriptsOf(skill)
            end
        end
    end
    return out
end

-- "Pull, Druid's Resurgence, Cowardice"
function A.ScriptText(text)
    local names = {}
    for id in (text or ""):gmatch("%d+") do
        local n = tonumber(id)
        if n ~= 0 then names[#names + 1] = Clean(GetCraftedAbilityScriptDisplayName(n)) end
    end
    return table.concat(names, ", ")
end

-- The scribed skills whose scripts differ from what a build saved. The game only changes
-- scripts at a scribing altar, so a load names them instead of changing them.
function A.ScriptNotes(s)
    -- Only the scribed skills on the bars, and how to have them scribed (Scribe.lua)
    local needs = A.ScribeNeeds(s)
    if #needs == 0 then return nil end
    local out = {}
    for _, e in ipairs(needs) do out[#out + 1] = e.name .. " (" .. A.ScriptText(e.scripts) .. ")" end
    return zo_strformat(GetString(SI_FURYSARMORY_SCRIBED_WITH_OTHER_SCRIPTS_THAN_SAVED_2), table.concat(out, "; "),
        zo_strformat(GetString(SI_FURYSARMORY_SCRIBE_AT_ALTAR), A.ScribeCost(needs)))
end

-- One available skill line: an active class line is noted, then every bought skill, with the three
-- scripts of a scribed one.
local function CaptureLine(s, line)
    local lineId = line:GetId()
    if line:IsClassSkillLine() and line:IsActive() then s.lines[#s.lines + 1] = lineId end
    for _, skill in line:SkillIterator() do
        local bought = skill:IsPurchased()
        local scripts = bought and ScriptsOf(skill)
        if scripts then
            s.scripts = s.scripts or {}
            s.scripts[lineId .. ":" .. skill:GetSkillIndex()] = scripts
        end
        if bought then
            s.skills[#s.skills + 1] = {
                l = lineId, i = skill:GetSkillIndex(),
                k = skill:GetCurrentSkillProgressionKey() or 0,   -- scribed skills have no key
                p = skill:IsPassive() or nil,
                n = SkillName(skill),
            }
        end
    end
end

function A.Capture()
    local s = { at = os.time(), curse = GetPlayerCurseType(), mundus = A.LiveMundus(),
                skills = {}, lines = {}, bars = {}, attr = {}, gear = {}, cp = {} }
    -- The group finder role you have selected
    local role = GetSelectedLFGRole()
    if role and role ~= LFG_ROLE_INVALID then s.role = role end
    for _, typeData in SKILLS_DATA_MANAGER:SkillTypeIterator() do
        for _, line in typeData:SkillLineIterator() do
            if line:IsAvailable() then CaptureLine(s, line) end
        end
    end
    table.sort(s.lines)
    for _, cat in ipairs(A.BARS) do
        if A.BarUsable(cat) then
            local hotbar = ACTION_BAR_ASSIGNMENT_MANAGER:GetHotbar(cat)
            local bar = {}
            for slot = A.FIRST_SLOT, A.LAST_SLOT do
                local skill = hotbar:GetSlotData(slot):GetPlayerSkillData()
                bar[#bar + 1] = skill and { s = slot, l = skill:GetSkillLineData():GetId(), i = skill:GetSkillIndex(),
                    n = SkillName(skill) }
                    or { s = slot }
            end
            if cat ~= HOTBAR_CATEGORY_WEREWOLF or A.BarHasAny(bar) then s.bars[cat] = bar end
        end
    end
    for i, attr in ipairs(A.ATTRS) do s.attr[i] = GetAttributeSpentPoints(attr) end
    for _, slot in ipairs(A.GEAR) do
        local link = GetItemLink(BAG_WORN, slot)
        if link ~= "" then
            s.gear[#s.gear + 1] = { e = slot, u = Id64ToString(GetItemUniqueId(BAG_WORN, slot)), link = link }
        end
    end
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    for slot = first, last do
        s.cp[#s.cp + 1] = { s = slot, id = GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION) }
    end
    -- Every champion point spent, star by star, so a load can buy them again from unspent points
    -- (free) after the base is loaded
    s.cpSpent = {}
    local disciplines = 0
    if IsChampionSystemUnlocked() then disciplines = GetNumChampionDisciplines() end
    for d = 1, disciplines do
        for k = 1, GetNumChampionDisciplineSkills(d) do
            local id = GetChampionSkillId(d, k)
            local p = GetNumPointsSpentOnChampionSkill(id)
            if p > 0 then s.cpSpent[#s.cpSpent + 1] = { id = id, p = p } end
        end
    end
    return s
end

I.Clean = Clean
