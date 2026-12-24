-- Fury's Armory Toolset: reading what you have on now (a "snapshot") and comparing two snapshots.
--   A snapshot holds: curse, mundus, every skill you bought (line, skill, rank or morph), both
--   bars, attribute points, worn gear (by the item's own id, with its link) and the champion bar.
local A = FurysArmory

-- 2026.12.15.20 (Albert: "is there support for the 3rd werewolf skill bar?"): the werewolf bar is
-- saved when it has skills on it, and loaded only while you have the Werewolf skill line.
A.BARS = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP, HOTBAR_CATEGORY_WEREWOLF }
A.BAR_NAMES = { [HOTBAR_CATEGORY_PRIMARY] = GetString(SI_FURYSARMORY_FRONT_BAR), [HOTBAR_CATEGORY_BACKUP] = GetString(SI_LIBFURY_W_BACK_BAR), [HOTBAR_CATEGORY_WEREWOLF] = GetString(SI_FURYSARMORY_WEREWOLF_BAR) }

-- The game only saves werewolf bar changes while the Werewolf skill line is yours.
function A.WerewolfOn()
    local line = SKILLS_DATA_MANAGER:GetWerewolfSkillLineData()
    return line and line:IsAvailable() or false
end

-- Can this bar be read or changed now?
function A.BarUsable(cat)
    return cat ~= HOTBAR_CATEGORY_WEREWOLF or A.WerewolfOn()
end

-- Has a saved werewolf bar any skill on it? The ultimate slot doesn't count: the game puts
-- Werewolf Transformation there by itself (2026.12.15.22).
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

local STONES = {
    MUNDUS_STONE_APPRENTICE, MUNDUS_STONE_ATRONACH, MUNDUS_STONE_LADY, MUNDUS_STONE_LORD, MUNDUS_STONE_LOVER,
    MUNDUS_STONE_MAGE, MUNDUS_STONE_RITUAL, MUNDUS_STONE_SERPENT, MUNDUS_STONE_SHADOW, MUNDUS_STONE_STEED,
    MUNDUS_STONE_THIEF, MUNDUS_STONE_TOWER, MUNDUS_STONE_WARRIOR,
}

-- The game's name of a mundus stone ("The Thief"), the same words the armory uses.
function A.StoneName(stone) return Clean(GetString("SI_MUNDUSSTONE", stone)) end

-- The mundus stones you have on now (one, or two with the Twice-Born Star), by the stone's name, so
-- they compare with what the armory lists. A boon whose stone isn't found keeps its own name.
function A.LiveMundus()
    local names = {}
    for _, index in ipairs({ GetUnitActiveMundusStoneBuffIndices("player") }) do
        local name = GetUnitBuffInfo("player", index)
        if name and name ~= "" then
            name = Clean(name)
            local low = zo_strlower(name)
            for _, stone in ipairs(STONES) do
                local stoneName = A.StoneName(stone)
                if stoneName ~= "" and zo_plainstrfind(low, zo_strlower(stoneName)) then name = stoneName break end
            end
            names[#names + 1] = name
        end
    end
    table.sort(names)
    return names
end

function A.SkillData(lineId, index)
    local line = SKILLS_DATA_MANAGER:GetSkillLineDataById(lineId)
    return line and line:GetSkillDataByIndex(index) or nil
end

local function SkillName(skillData)
    local progression = skillData:GetCurrentProgressionData()
    return progression and Clean(progression:GetName()) or "?"
end

------------------------------------------------------------------------------
-- 2026.12.15.46: a small saved file. A saved build used to write every bought skill as its own
-- little table (about 900 saved values a build) and every champion star as another. Now a build
-- at rest keeps them as a few lines of text (s.sk, s.cps); the lists are made again only when
-- something reads them. A.Skills(s) and A.Spent(s) read either form, so nothing else cares.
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

-- 2026.12.15.48: skills are written line by line, "<line>:<skill>.<rank or morph>[p],..." (p =
-- passive), in the order they were saved. No names: A.SkillLabel looks one up when it is shown.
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

local function UnpackSkills(chunks)
    local list = {}
    for _, chunk in ipairs(chunks) do
        for record in string.gmatch(chunk, "[^~]+") do
            if string.find(record, "^", 1, true) then
                -- 2026.12.15.46 and .47 wrote one skill a record: line^skill^rank^passive^name
                local l, i, k, p = string.match(record, "^(%d+)%^(%d+)%^(%-?%d+)%^(%d)")
                if l then list[#list + 1] = { l = tonumber(l), i = tonumber(i), k = tonumber(k), p = p == "1" or nil } end
            else
                local l, rest = string.match(record, "^(%d+):(.*)$")
                l = tonumber(l)
                if l then
                    for i, k, p in string.gmatch(rest, "(%d+)%.(%-?%d+)(p?)") do
                        list[#list + 1] = { l = l, i = tonumber(i), k = tonumber(k), p = p == "p" or nil }
                    end
                end
            end
        end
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

-- A saved skill's name, for a note or a list: looked up from the game (2026.12.15.48), in the
-- rank or morph that was saved.
function A.SkillLabel(e)
    if e.n then return e.n end
    local skill = A.SkillData(e.l, e.i)
    local progression = skill and (skill:GetProgressionData(e.k or 0) or skill:GetCurrentProgressionData())
    return progression and Clean(progression:GetName()) or "?"
end

------------------------------------------------------------------------------
-- 2026.12.15.48: a character at rest. Everything Fury's Armory Toolset keeps for a character (its
-- variations, gear sets, groups, backups, Undo) is one text, cut into lines, while that character
-- is not the one you play: c = { who = name, z = { lines } }. The game writes every single value
-- of a table on its own line behind 40 spaces, so the same data as text is about a tenth the size,
-- and the game has that much less to read at every login. A.Char() wakes the character you are
-- on; the game is handed the text again each time it is about to save.
--   Text form: n<number>;  t  f  s<length>:<bytes>  {<key><value>...}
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
local kept   -- 2026.12.23.01: { c, z, body } of this character, across a loading screen

function A.Wake(c)
    if not c.z then return end
    -- 2026.12.23.01 (full review B5): after a loading screen the tables put to rest a moment
    -- ago are still in memory, so they are handed back as they are. Reading the whole text
    -- again cost a hitch after every zone change; only a real login or reload reads it now.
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
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_THE_SAVED_DATA_OF_COULD_NOT_BE), tostring((c.who or GetString(SI_FURYSARMORY_THIS_CHARACTER)))))
    end
    c.z = nil
end

-- Puts a character to rest. The text is read back once before the tables are let go; if that
-- fails the character simply stays as tables.
function A.Rest(c)
    if c.z then return end
    -- 2026.12.21.43: the name of the build last loaded stays readable (A.BuildNames)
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
    -- 2026.12.16.02: shared builds keep their skills as text too (they stay out of A.Rest)
    if not A.IsLoading() then
        for _, var in pairs((A.SV().shared or {}).vars or {}) do
            var.snap.gear = {}   -- picked again by description at every load
            A.PackSnap(var.snap)
        end
    end
    unpacked = {}
end

-- When the addon loads: what an older version saved as tables is tidied and put to rest. A
-- character already at rest is not touched (and not read), so this costs nothing from then on.
--   - the second full copies of armory builds (c.armoryFull) go: nothing ever read them, and the
--     variations hold the builds
--   - one armory backup: the first. (A later press of Back up armory still keeps a latest one.)
--   - skills without their names
function A.TidySaved()
    -- 2026.12.21.38: the game-id lists read once by /script for the example builds
    local sv = A.SV()
    for _, key in ipairs({ "passiveDump", "skillDump", "scribeDump", "setDump", "glyphDump", "miscDump", "craftDump" }) do sv[key] = nil end
    for _, c in pairs(A.SV().chars or {}) do
        if not c.z then
            if c.form ~= 48 then   -- once per character
                c.armoryFull = nil
                if c.firstBackup then c.backup = nil elseif c.backup then c.firstBackup, c.backup = c.backup, nil end
                local function Renew(s)
                    if type(s) == "table" and (s.sk or s.skills) then A.SetSkills(s, A.Skills(s)) end
                end
                for _, var in pairs(c.vars or {}) do Renew(var.snap) end
                if c.undo then Renew(c.undo.snap) end
                c.form = 48
            end
            A.Rest(c)
        end
    end
    unpacked = {}
end

-- The scripts on every scribed skill you have bought: { ["line:index"] = "script:script:script" }.
function A.LiveScripts()
    local out = {}
    for _, typeData in SKILLS_DATA_MANAGER:SkillTypeIterator() do
        for _, line in typeData:SkillLineIterator() do
            for _, skill in line:SkillIterator() do
                if skill:IsCraftedAbility() and skill:IsPurchased() then
                    local a, b, c = GetCraftedAbilityActiveScriptIds(skill:GetCraftedAbilityId())
                    if a ~= 0 or b ~= 0 or c ~= 0 then out[line:GetId() .. ":" .. skill:GetSkillIndex()] = a .. ":" .. b .. ":" .. c end
                end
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
    -- 2026.12.19.14: only the scribed skills on the bars, and how to have them scribed (Scribe.lua)
    local needs = A.ScribeNeeds(s)
    if #needs == 0 then return nil end
    local out = {}
    for _, e in ipairs(needs) do out[#out + 1] = e.name .. " (" .. A.ScriptText(e.scripts) .. ")" end
    return zo_strformat(GetString(SI_FURYSARMORY_SCRIBED_WITH_OTHER_SCRIPTS_THAN_SAVED_2), table.concat(out, "; "), zo_strformat(GetString(SI_FURYSARMORY_SCRIBE_AT_ALTAR), A.ScribeCost(needs)))
end

function A.Capture()
    local s = { at = os.time(), curse = GetPlayerCurseType(), mundus = A.LiveMundus(),
                skills = {}, lines = {}, bars = {}, attr = {}, gear = {}, cp = {} }
    -- 2026.12.15.58 (Albert: "do variations save roles too?"): the group finder role you have selected
    local role = GetSelectedLFGRole()
    if role and role ~= LFG_ROLE_INVALID then s.role = role end
    for _, typeData in SKILLS_DATA_MANAGER:SkillTypeIterator() do
        for _, line in typeData:SkillLineIterator() do
            if line:IsAvailable() then
                local lineId = line:GetId()
                if line:IsClassSkillLine() and line:IsActive() then s.lines[#s.lines + 1] = lineId end
                for _, skill in line:SkillIterator() do
                    if skill:IsPurchased() then
                        -- 2026.12.16.06 (Albert, A3): the three scripts on each scribed skill
                        if skill:IsCraftedAbility() then
                            local x, y, z = GetCraftedAbilityActiveScriptIds(skill:GetCraftedAbilityId())
                            if x ~= 0 or y ~= 0 or z ~= 0 then
                                s.scripts = s.scripts or {}
                                s.scripts[lineId .. ":" .. skill:GetSkillIndex()] = x .. ":" .. y .. ":" .. z
                            end
                        end
                        s.skills[#s.skills + 1] = {
                            l = lineId, i = skill:GetSkillIndex(),
                            k = skill:GetCurrentSkillProgressionKey() or 0,   -- scribed skills have no key
                            p = skill:IsPassive() or nil,
                            n = SkillName(skill),
                        }
                    end
                end
            end
        end
    end
    table.sort(s.lines)
    for _, cat in ipairs(A.BARS) do
        if A.BarUsable(cat) then
            local hotbar = ACTION_BAR_ASSIGNMENT_MANAGER:GetHotbar(cat)
            local bar = {}
            for slot = A.FIRST_SLOT, A.LAST_SLOT do
                local skill = hotbar:GetSlotData(slot):GetPlayerSkillData()
                if skill then
                    bar[#bar + 1] = { s = slot, l = skill:GetSkillLineData():GetId(), i = skill:GetSkillIndex(), n = SkillName(skill) }
                else
                    bar[#bar + 1] = { s = slot }
                end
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
    -- 2026.12.15.27 (Albert: P4 "I thought that was a given"): every champion point spent, star by
    -- star, so a load can buy them again from unspent points (free) after the base is loaded
    s.cpSpent = {}
    if IsChampionSystemUnlocked() then
        for d = 1, GetNumChampionDisciplines() do
            for k = 1, GetNumChampionDisciplineSkills(d) do
                local id = GetChampionSkillId(d, k)
                local p = GetNumPointsSpentOnChampionSkill(id)
                if p > 0 then s.cpSpent[#s.cpSpent + 1] = { id = id, p = p } end
            end
        end
    end
    return s
end

------------------------------------------------------------------------------
-- Comparing
------------------------------------------------------------------------------
function A.SkillsKey(s)
    local parts = {}
    for _, e in ipairs(A.Skills(s)) do parts[#parts + 1] = e.l .. ":" .. e.i .. ":" .. tostring(e.k or 0) end
    table.sort(parts)
    return table.concat(parts, ",")
end

function A.BarsKey(s)
    local parts = {}
    for _, cat in ipairs(A.BARS) do
        for _, e in ipairs((s.bars or {})[cat] or {}) do
            if not e.keep then parts[#parts + 1] = cat .. ":" .. e.s .. ":" .. (e.l and (e.l .. "." .. e.i) or "-") end
        end
    end
    return table.concat(parts, ",")
end

function A.AttrKey(s) return table.concat(s.attr or {}, ",") end

function A.GearKey(s)
    local parts = {}
    for _, g in ipairs(s.gear or {}) do parts[#parts + 1] = g.e .. ":" .. g.u end
    table.sort(parts)
    return table.concat(parts, ",")
end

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

-- Does what you have on (live) match a saved variation (target), part by part? Slots the
-- variation leaves as they are (keep) and gear slots it has nothing in don't count.
-- 2026.12.15.19 (Albert: "if they prepurchase skills ... it should be super fast"): you have all a
-- variation needs when every skill it uses is bought with the same morph and every passive is at
-- its rank or higher. Extra skills you bought since don't count against it, so no respec for them.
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

-- 2026.12.17.19: the variation's skills you don't have as saved (names), for the note after a load
function A.SkillsMissing(target, live)
    local have, out = {}, {}
    for _, e in ipairs(A.Skills(live)) do have[e.l .. ":" .. e.i] = e end
    for _, e in ipairs(A.Skills(target)) do
        local h = have[e.l .. ":" .. e.i]
        local ok = h and ((e.p and (h.k or 0) >= (e.k or 0)) or (not e.p and (h.k or 0) == (e.k or 0)))
        if not ok then
            local why = not h and (GetString(SI_FURYSARMORY_NOT_BOUGHT)) or (e.p and (zo_strformat(GetString(SI_FURYSARMORY_RANK_OF), tostring((h.k or 0)), tostring((e.k or 0)))) or GetString(SI_FURYSARMORY_OTHER_MORPH))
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
            -- an empty werewolf slot in a variation means "leave it" (2026.12.15.22)
            local skip = cat == HOTBAR_CATEGORY_WEREWOLF and not e.l
            if not skip and not e.keep and not (h and h.keep) then
                local want = e.l and (e.l .. "." .. e.i) or "-"
                local got = h and h.l and (h.l .. "." .. h.i) or "-"
                if want ~= got then return false end
            end
        end
    end
    return true
end

-- 2026.12.15.35 (duplicate sets): a slot matches with the saved piece itself or an exact copy of
-- it (same item, trait, quality and enchant).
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

------------------------------------------------------------------------------
-- What changed between a saved variation (old) and what you have on (new), in short lines, for
-- Update (2026.12.15.03, Albert: "as people get skill points/CP/levels they will make small
-- changes to their builds").
------------------------------------------------------------------------------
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
    if not A.SameBase(old, new) then Add(zo_strformat(GetString(SI_FURYSARMORY_BASE_5), tostring(A.BaseText(old)), tostring(A.BaseText(new)))) end
    if new.quick and A.QuickKey(old.quick) ~= A.QuickKey(new.quick) then Add(old.quick and (GetString(SI_FURYSARMORY_QUICKSLOTS_CHANGED)) or GetString(SI_FURYSARMORY_QUICKSLOTS_SAVED_NEW)) end
    if new.look and A.LookKey(old.look) ~= A.LookKey(new.look) then Add(old.look and (GetString(SI_FURYSARMORY_LOOK_CHANGED)) or GetString(SI_FURYSARMORY_LOOK_SAVED_NEW)) end
    if new.role and old.role ~= new.role then Add(zo_strformat(GetString(SI_FURYSARMORY_ROLE_7), tostring(A.RoleName(old.role)), tostring(A.RoleName(new.role)))) end
    -- 2026.12.16.07 (Albert: Update said "already matches" and kept no scripts): scribing scripts count
    local function ScriptsKey(x)
        local parts = {}
        for key, text in pairs(x or {}) do parts[#parts + 1] = key .. "=" .. text end
        table.sort(parts)
        return table.concat(parts, ",")
    end
    if new.scripts and ScriptsKey(old.scripts) ~= ScriptsKey(new.scripts) then Add(old.scripts and (GetString(SI_FURYSARMORY_SCRIBING_SCRIPTS_CHANGED)) or GetString(SI_FURYSARMORY_SCRIBING_SCRIPTS_SAVED_NEW)) end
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
        if #bought > 0 then Add(zo_strformat(GetString(SI_FURYSARMORY_NEW_SKILLS_2), table.concat(bought, ", "))) end
        if #ranked > 0 then Add(zo_strformat(GetString(SI_FURYSARMORY_RANK_OR_MORPH_2), table.concat(ranked, ", "))) end
        if #dropped > 0 then Add(zo_strformat(GetString(SI_FURYSARMORY_SKILLS_NO_LONGER_BOUGHT_2), table.concat(dropped, ", "))) end
    else
        Add(GetString(SI_FURYSARMORY_MADE_FROM_AN_ARMORY_BUILD_IT))
    end
    -- 2026.12.15.24 (Albert: Update said "already matches" with a werewolf bar on): compared both
    -- ways, so a bar the old copy doesn't have yet counts as a change
    local oldWolf, newWolf = (old.bars or {})[HOTBAR_CATEGORY_WEREWOLF], (new.bars or {})[HOTBAR_CATEGORY_WEREWOLF]
    if newWolf and not oldWolf then
        Add(GetString(SI_FURYSARMORY_WEREWOLF_BAR_ADDED))
        if not A.BarsMatch(old, new) then Add(GetString(SI_FURYSARMORY_BARS_CHANGED)) end
    elseif not A.BarsMatch(old, new) or not A.BarsMatch(new, old) then
        Add(GetString(SI_FURYSARMORY_BARS_CHANGED))
    end
    if A.AttrKey(old) ~= A.AttrKey(new) then
        local names = { GetString("SI_ATTRIBUTES", ATTRIBUTE_HEALTH), GetString("SI_ATTRIBUTES", ATTRIBUTE_MAGICKA), GetString("SI_ATTRIBUTES", ATTRIBUTE_STAMINA) }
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
    -- 2026.12.18.10 (Albert: Update said "already matches" with a helmet and ring the variation
    -- didn't have): compared both ways, so a piece worn now in a slot the old copy left empty counts
    if not A.GearMatch(old, new) or not A.GearMatch(new, old) then
        local worn, parts = {}, {}
        for _, g in ipairs(old.gear or {}) do worn[g.e] = g.u end
        for _, g in ipairs(new.gear or {}) do
            if worn[g.e] ~= g.u then parts[#parts + 1] = Clean(GetString("SI_EQUIPSLOT", g.e)) end
        end
        Add(zo_strformat(GetString(SI_FURYSARMORY_GEAR_5), tostring((#parts > 0 and table.concat(parts, ", ") or GetString(SI_FURYSARMORY_A_SLOT_IS_EMPTY_NOW)))))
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

------------------------------------------------------------------------------
-- Words
------------------------------------------------------------------------------
function A.CurseName(curse)
    if curse == CURSE_TYPE_VAMPIRE then return GetString(SI_LIBFURY_W_VAMPIRE) end
    if curse == CURSE_TYPE_WEREWOLF then return GetString(SI_FURYSARMORY_WEREWOLF) end
    return GetString(SI_FURYSARMORY_CLEAN)
end

function A.MundusText(list)
    if not list or #list == 0 then return GetString(SI_FURYSARMORY_NO_MUNDUS) end
    return table.concat(list, " + ")
end

-- "Vampire, Boon: The Thief": the base a snapshot was saved on.
function A.BaseText(s)
    return A.CurseName(s.curse) .. ", " .. A.MundusText(s.mundus)
end

function A.SameBase(a, b)
    -- 2026.12.16.02: a shared build goes on any base
    if a.anyBase or b.anyBase then return true end
    return a.curse == b.curse and A.MundusText(a.mundus) == A.MundusText(b.mundus)
end

local ATTR_NAMES = { GetString("SI_ATTRIBUTES", ATTRIBUTE_HEALTH), GetString("SI_ATTRIBUTES", ATTRIBUTE_MAGICKA), GetString("SI_ATTRIBUTES", ATTRIBUTE_STAMINA) }

-- A plain text summary of a snapshot, for the window's side panel.
-- where (optional): a tag per equip slot saying where that piece is now (A.GearWhere).
-- 2026.12.19.14: icons = true (the side panel's icon view) leaves out the bars, the champion
-- bar and the gear, which Icons.lua draws, and returns two texts: the lines above the icons and
-- the lines under them. The third return: how many scribed skills are left out (only those on
-- the bars are listed unless allScribed; Albert's C3 after Voracity's "it bloats the window").
function A.Describe(s, where, icons, allScribed)
    local lines = { zo_strformat(GetString(SI_FURYSARMORY_BASE_4), tostring(A.BaseText(s))), zo_strformat(GetString(SI_FURYSARMORY_ROLE_6), tostring(A.RoleName(s.role))) }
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
    lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_ATTRIBUTES_4), tostring((s.noAttr and (GetString(SI_FURYSARMORY_NOT_SAVED_YOURS_STAY_AS_THEY)) or table.concat(attr, ", "))))
    if not icons then
        lines[#lines + 1] = ""
        lines[#lines + 1] = GetString(SI_FURYSARMORY_CHAMPION_BAR)
        for _, c in ipairs(s.cp or {}) do
            lines[#lines + 1] = "   " .. (c.id ~= 0 and Clean(GetChampionSkillName(c.id)) or GetString(SI_LIBFURY_W_EMPTY))
        end
    end
    -- 2026.12.18.11 (Albert: "not seeing the passive champion stars on the side panel"): they were
    -- saved star by star since .15.27 but never shown. Listed by tree in the game's order.
    local spent = A.Spent(s)
    if spent and #spent > 0 and IsChampionSystemUnlocked() then
        local points = {}
        for _, e in ipairs(spent) do points[e.id] = e.p end
        local passive = {}
        for d = 1, GetNumChampionDisciplines() do
            local stars = {}
            for k = 1, GetNumChampionDisciplineSkills(d) do
                local id = GetChampionSkillId(d, k)
                if points[id] and not CanChampionSkillTypeBeSlotted(GetChampionSkillType(id)) then
                    stars[#stars + 1] = "      " .. Clean(GetChampionSkillName(id)) .. " " .. points[id]
                end
            end
            if #stars > 0 then
                passive[#passive + 1] = "   " .. Clean(GetChampionDisciplineName(d)) .. ":"
                for _, line in ipairs(stars) do passive[#passive + 1] = line end
            end
        end
        if #passive > 0 then
            lines[#lines + 1] = ""
            lines[#lines + 1] = GetString(SI_FURYSARMORY_PASSIVE_CHAMPION_STARS)
            for _, line in ipairs(passive) do lines[#lines + 1] = line end
        end
    end
    if not icons or s.hubGear then
        lines[#lines + 1] = ""
        lines[#lines + 1] = GetString(SI_FURYSARMORY_GEAR_2)
    end
    -- 2026.12.16.01 (EH6): an ESO-Hub variation names its pieces by description; the piece of
    -- yours that fits best is shown under each (orange: a close match)
    if s.hubGear then
        local _, rows = A.HubMatch(s.hubGear, nil, s.noNear)
        for _, row in ipairs(rows) do
            lines[#lines + 1] = "   " .. A.SlotName(row.d.e) .. ": " .. A.HubPieceText(row.d)
            if not row.item then
                lines[#lines + 1] = GetString(SI_FURYSARMORY_NO_PIECE_FOUND)
            elseif #row.why > 0 then
                lines[#lines + 1] = "      |c" .. A.Theme.HEX.ORANGE .. Clean(GetItemLinkName(row.item.link)) .. " (" .. table.concat(row.why, ", ") .. "), " .. (row.where or "") .. "|r"
            else
                lines[#lines + 1] = "      |c" .. A.Theme.HEX.GOOD .. A.PieceText(row.item.link) .. ", " .. (row.where or "") .. "|r"
            end
        end
        if s.hubMundus then lines[#lines + 1] = "" lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_ESO_HUBS_MUNDUS), tostring(A.MundusText(s.hubMundus))) end
        lines[#lines + 1] = ""
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_SKILLS_BOUGHT), #A.Skills(s))
        if icons then return top, table.concat(lines, "\n"), 0 end
        return table.concat(lines, "\n"), nil, 0
    end
    for _, g in ipairs(icons and {} or s.gear or {}) do
        lines[#lines + 1] = "   " .. Clean(GetString("SI_EQUIPSLOT", g.e)) .. ": " .. A.PieceText(g.link)   -- 2026.12.21.31: trait and enchant too
            .. (where and where[g.e] and ("  " .. where[g.e]) or "")
    end
    if where and not icons then
        lines[#lines + 1] = ""
        lines[#lines + 1] = GetString(SI_FURYSARMORY_NOT_FOUND_NO_COPY_IS_ON)
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_SKILLS_BOUGHT), #A.Skills(s))
    -- 2026.12.16.06: the saved scripts of each scribed skill
    -- 2026.12.19.14 (C3): only the scribed skills on the bars, unless allScribed
    local slotted, scribed, more = A.SlottedKeys(s), {}, 0
    for key, text in pairs(s.scripts or {}) do
        local l, i = key:match("(%d+):(%d+)")
        local skill = A.SkillData(tonumber(l), tonumber(i))
        if skill then
            if allScribed or slotted[key] then
                scribed[#scribed + 1] = "   " .. Clean(GetCraftedAbilityDisplayName(skill:GetCraftedAbilityId())) .. ": " .. A.ScriptText(text)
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
