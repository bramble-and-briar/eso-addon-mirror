-- Fury's Armory Toolset: your look with each variation.
--   Saved with a variation (Save new, Update): the skill style on every skill it has bought,
--   your outfit, your title, and what you have out of costume, hat, hair, skin, polymorph,
--   markings, adornments, personality, mount (and random mount) and non-combat pet.
local A = FurysArmory

local PLAYER = GAMEPLAY_ACTOR_CATEGORY_PLAYER

local KIND_NAMES = {
    { "COSTUME", GetString(SI_FURYSARMORY_KIND_COSTUME) }, { "HAT", GetString(SI_FURYSARMORY_KIND_HAT) },
        { "HAIR", GetString(SI_FURYSARMORY_KIND_HAIR) }, { "SKIN", GetString(SI_FURYSARMORY_KIND_SKIN) },
    { "POLYMORPH", GetString(SI_FURYSARMORY_KIND_POLYMORPH) }, { "HEAD_MARKING", GetString(SI_LIBFURY_W_HEAD_MARKINGS) },
        { "BODY_MARKING", GetString(SI_LIBFURY_W_BODY_MARKINGS) },
    { "FACIAL_HAIR_HORNS", GetString(SI_LIBFURY_W_FACIAL_HAIR_OR_HORNS) },
        { "FACIAL_ACCESSORY", GetString(SI_FURYSARMORY_MAJOR_ADORNMENT) },
    { "PIERCING_JEWELRY", GetString(SI_FURYSARMORY_MINOR_ADORNMENT) }, { "PERSONALITY", GetString(SI_FURYSARMORY_KIND_PERSONALITY) },
    { "MOUNT", GetString(SI_FURYSARMORY_KIND_MOUNT) }, { "VANITY_PET", GetString(SI_FURYSARMORY_KIND_PET) },
}
local KINDS = {}
for _, kind in ipairs(KIND_NAMES) do
    local value = _G["COLLECTIBLE_CATEGORY_TYPE_" .. kind[1]]
    if value then KINDS[#KINDS + 1] = { type = value, words = kind[2] } end
end

function A.LookOn() return A.IsOn() and A.SV().look == true end

local function Name(id) return ZO_CachedStrFormat(SI_COLLECTIBLE_NAME_FORMATTER, GetCollectibleName(id)) end
local TitleName = LibFury.Look.Title

-- Saving
-- { c = { [kind] = id }, random, outfit (0 = none), title (by name), styles = { [progressionId] = id (0 = none) } }
-- Every bought active skill of a line that has styles (scribed skills have no progression, so none).
local function NoteStyles(look, line)
    for _, skill in line:SkillIterator() do
        local pid = skill:IsPurchased() and not skill:IsPassive() and skill.GetProgressionId and skill:GetProgressionId()
        if pid and pid ~= 0 and GetNumProgressionSkillAbilityFxOverrides(pid) > 0 then
            look.styles[pid] = GetActiveProgressionSkillAbilityFxOverrideCollectibleId(pid)
        end
    end
end

function A.LookCapture()
    local look = { c = {}, random = GetRandomMountType(PLAYER), outfit = GetEquippedOutfitIndex(PLAYER) or 0,
                   title = TitleName(), styles = {} }
    for _, kind in ipairs(KINDS) do
        local id = GetActiveCollectibleByType(kind.type, PLAYER)
        if id == 0 and (kind.type == COLLECTIBLE_CATEGORY_TYPE_VANITY_PET or kind.type == COLLECTIBLE_CATEGORY_TYPE_MOUNT) then
            id = LibFury.Look.ActiveHidden(kind.type)
        end
        look.c[kind.type] = id
    end
    -- every skill bought that has styles, on the bars or not
    for _, typeData in SKILLS_DATA_MANAGER:SkillTypeIterator() do
        for _, line in typeData:SkillLineIterator() do NoteStyles(look, line) end
    end
    return look
end

-- One line of text per look, for comparing two of them.
function A.LookKey(look)
    if not look then return "" end
    local parts = { tostring(look.random), tostring(look.outfit), look.title or "" }
    for _, kind in ipairs(KINDS) do parts[#parts + 1] = tostring((look.c or {})[kind.type]) end
    local styles = {}
    for pid, id in pairs(look.styles or {}) do styles[#styles + 1] = pid .. "=" .. id end
    table.sort(styles)
    parts[#parts + 1] = table.concat(styles, ",")
    return table.concat(parts, "|")
end

-- For the side panel: what the look holds.
function A.LookText(look)
    if not look then return GetString(SI_FURYSARMORY_LOOK_NOT_SAVED_FURY_S_ARMORY) end
    local parts = {}
    if (look.outfit or 0) > 0 then
        parts[#parts + 1] = zo_strformat(GetString(SI_FURYSARMORY_OUTFIT_4), tostring(look.outfit))
    end
    if look.title and look.title ~= "" then
        parts[#parts + 1] = zo_strformat(GetString(SI_FURYSARMORY_TITLE_3), tostring(look.title))
    end
    for _, kind in ipairs(KINDS) do
        local id = (look.c or {})[kind.type]
        if id and id ~= 0 then parts[#parts + 1] = kind.words .. " " .. Name(id) end
    end
    local k = 0
    for _, id in pairs(look.styles or {}) do
        if id ~= 0 then k = k + 1 end
    end
    if k > 0 then
        parts[#parts + 1] = ((k == 1) and zo_strformat(GetString(SI_FURYSARMORY_SKILL_STYLE_6), tostring(k))
            or zo_strformat(GetString(SI_FURYSARMORY_SKILL_STYLES_3), tostring(k)))
    end
    return zo_strformat(GetString(SI_FURYSARMORY_LOOK_3),
        tostring((#parts > 0 and table.concat(parts, ", ") or GetString(SI_FURYSARMORY_NOTHING_OUT))))
end

-- Putting it back
local lookName      -- the variation, for the chat line
local wantOutfit    -- the outfit asked for, until the look is done
local wantTitle

local function KindWords(kindType)
    for _, kind in ipairs(KINDS) do
        if kind.type == kindType then return kind.words end
    end
    return "?"
end

-- Everything that went back on, once the game has answered: collectibles, outfit and title.
local function LookSay(count)
    if wantOutfit ~= nil and (GetEquippedOutfitIndex(PLAYER) or 0) == wantOutfit then count = count + 1 end
    if wantTitle ~= nil and TitleName() == wantTitle then count = count + 1 end
    wantOutfit, wantTitle = nil, nil
    if count == 0 then return end
    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_LOOK_FOR_PUT_BACK), lookName or GetString(SI_FURYSARMORY_THIS_VARIATION), count == 1
        and GetString(SI_FURYSARMORY_N1_THING) or zo_strformat(GetString(SI_FURYSARMORY_THINGS_2), tostring(count))))
end

-- An outfit or a title was asked for: the server gets a second to answer before it is counted.
local lookRun = 0   -- goes up with every load
local function LookDone(count)
    if wantOutfit == nil and wantTitle == nil then
        LookSay(count)
        return
    end
    local mine = lookRun
    zo_callLater(function() if mine == lookRun then LookSay(count) end end, 1000)
end

local function Refused(what)
    if not what then return end
    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_LOOK_THE_GAME_REFUSED_2), tostring(what)))
end

local queue = LibFury.Look.Queue(A.name, {
    OffStyle = function(name) return zo_strformat(GetString(SI_FURYSARMORY_TAKING_OFF_THE_SKILL_STYLE_2), tostring(name)) end,
    OffPet = function(name) return zo_strformat(GetString(SI_FURYSARMORY_PUTTING_AWAY_YOUR_PET_2), tostring(name)) end,
    OffKind = function(kindType) return zo_strformat(GetString(SI_FURYSARMORY_TAKING_OFF_YOUR_2), tostring(KindWords(kindType))) end,
    Style = function(id) return zo_strformat(GetString(SI_FURYSARMORY_SKILL_STYLE_5), tostring(Name(id))) end,
    Item = function(id) return zo_strformat(GetString(SI_FURYSARMORY_TEXT), tostring(Name(id))) end,
}, {
    Refused = Refused,
    CantUse = function(id) A.Msg(zo_strformat(GetString(SI_FURYSARMORY_LOOK_SKIPPED_THE_GAME_WONT_LET_YOU), tostring(Name(id)))) end,
    Done = LookDone,
})

-- True while the look is still going back on, so the banker call waits its turn (the game refuses a
-- second collectible then)
function A.LookBusy() return queue:Busy() end

-- Puts a saved look back (after a variation loaded). name = the variation, for the chat line. look = nil: the
-- variation has none, so only an older look that is still going on is dropped.
function A.LookPut(look, name)
    queue:Stop()
    lookRun = lookRun + 1
    wantOutfit, wantTitle = nil, nil
    if not look or not A.LookOn() then return end
    lookName = name
    -- a random mount setting goes back, not the one mount that happened to be out
    local random = look.random ~= nil and look.random ~= RANDOM_MOUNT_TYPE_NONE
    for _, kind in ipairs(KINDS) do
        local id = (look.c or {})[kind.type]
        if id ~= nil and not (random and kind.type == COLLECTIBLE_CATEGORY_TYPE_MOUNT) then
            queue:Add({ type = kind.type, id = id })
        end
    end
    for pid, id in pairs(look.styles or {}) do queue:Add({ style = pid, id = id }) end
    -- outfit and title take no waiting
    if look.outfit ~= nil and look.outfit ~= (GetEquippedOutfitIndex(PLAYER) or 0) then
        wantOutfit = look.outfit
        if look.outfit == 0 then UnequipOutfit(PLAYER) else EquipOutfit(PLAYER, look.outfit) end
    end
    if look.title ~= nil and TitleName() ~= look.title then
        wantTitle = look.title
        LibFury.Look.PickTitle(look.title)
    end
    queue:Start(look.random)
end

-- Armory style lives in
-- Fury's Quality of Life again and this addon has no copy of it. What stays here:
--   FurysArmory_SV.style: the settings and armory looks from the days this addon ran it.
function A.StyleSV()
    local sv = A.SV()
    sv.style = sv.style or {}
    return sv.style
end

-- Fury's Quality of Life is still putting an armory build's look back on (see Checklist.lua)
function A.StyleBusyElsewhere()
    local qol = FurysQualityOfLife
    return qol ~= nil and qol.ArmoryBusy ~= nil and qol.ArmoryBusy() == true
end

function A.StyleGone()
    local sv = A.SV()
    if sv.styleGone or not A.IsOn() then return false end
    sv.styleGone = os.time()
    if FurysQualityOfLife ~= nil then return false end   -- its own pop-up says what came back
    local st = A.StyleSV()
    if not (st.armoryLoaded or st.armoryLock or st.armorySort or st.armoryNames) then return false end
    A.Theme.Confirm(GetString(SI_LIBFURY_W_ARMORY_STYLE), GetString(SI_FURYSARMORY_STYLE_GONE), GetString(SI_FURYSARMORY_GOT_IT),
        function() end, nil, "info")
    return true
end

local LOOK_SWITCHES = { "armoryStyle", "armoryShowLook", "armoryTitle", "armoryRole", "armorySkillStyles" }

function A.LookSwitchesOff()
    local st = A.StyleSV()
    for _, key in ipairs(LOOK_SWITCHES) do st[key] = false end
end

local function SlotFor(var, armory)
    local low = zo_strlower(var.name or "")
    if var.fromArmory then
        for _, base in ipairs(armory) do
            local name = zo_strlower(base.name)
            if low == name or low == name .. " (armory)" then return base.slot end
        end
    end
    if var.snap.anyBase then return nil end   -- a shared build goes on any base
    for _, base in ipairs(armory) do
        if A.SameBase(base, var.snap) then return base.slot end
    end
end

local function VarLook(old, snap, slot)
    local look = { c = {}, random = old.randomMount, title = old.title, styles = {} }
    for kindType, id in pairs(old.collectibles or {}) do look.c[kindType] = id end
    look.outfit = GetArmoryBuildEquippedOutfitIndex(slot) or 0
    if old.styles then
        local has = {}
        for _, e in ipairs(A.Skills(snap)) do
            local skill = not e.p and A.SkillData(e.l, e.i)
            if skill and skill.progressionId then has[skill.progressionId] = true end
        end
        for pid, id in pairs(old.styles) do
            if has[pid] then look.styles[pid] = id end
        end
    end
    return look
end

-- quiet = true: returns the words for a pop-up instead of showing one (nil when nothing moved).
function A.MoveLooks(quiet)
    local sv = A.SV()
    if not A.IsOn() then return nil end
    if not sv.looksMoved then
        sv.looksWere = {}
        local st = A.StyleSV()
        for _, key in ipairs(LOOK_SWITCHES) do sv.looksWere[key] = st[key] end
        A.LookSwitchesOff()
        sv.look = true
        sv.looksMoved = os.time()
        A.RefreshSettings()
    end
    local char = GetCurrentCharacterId()
    sv.looksMovedChars = sv.looksMovedChars or {}
    if sv.looksMovedChars[char] then return nil end
    sv.looksMovedChars[char] = true
    local store = (A.StyleSV().armory or {})[char] or {}
    if next(store) == nil then return nil end
    local armory = A.ArmoryBases()
    local vars = {}
    for _, var in pairs(A.Char().vars) do vars[#vars + 1] = var end
    for _, var in pairs(A.Shared().vars) do vars[#vars + 1] = var end
    local moved, roles = 0, 0
    for _, var in ipairs(vars) do
        local slot = var.snap and not var.snap.look and SlotFor(var, armory)
        local old = slot and store[slot]
        if old then
            var.snap.look = VarLook(old, var.snap, slot)
            moved = moved + 1
            if var.snap.role == nil and old.role and old.role ~= LFG_ROLE_INVALID then
                var.snap.role = old.role
                roles = roles + 1
            end
        end
    end
    if moved == 0 then return nil end
    A.RefreshWindow()
    local text = ((moved == 1) and zo_strformat(GetString(SI_FURYSARMORY_LOOKS_NOW_GO_WITH_YOUR_VARIATIONS_1), moved)
        or zo_strformat(GetString(SI_FURYSARMORY_LOOKS_NOW_GO_WITH_YOUR_VARIATIONS_1_2), moved))
    if roles > 0 then
        text = text .. zo_strformat(GetString(SI_FURYSARMORY_ALSO_GOT_ITS_GROUP_FINDER_ROLE), roles)
    end
    if quiet then return text end
    A.Theme.Confirm(GetString(SI_FURYSARMORY_LOOKS_MOVED_TO_YOUR_VARIATIONS), text, GetString(SI_FURYSARMORY_GOT_IT), function() end, nil,
        "info")
    return text
end
