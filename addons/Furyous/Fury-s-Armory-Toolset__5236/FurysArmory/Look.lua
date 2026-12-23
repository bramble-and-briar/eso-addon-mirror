-- Fury's Armory Toolset: your look with each variation (2026.12.15.59, Albert: "it should also be saving
-- skill styles and more ... QoL only applies to the base, it won't save skill styles for skills
-- that aren't there and the base has none of them. Fix it").
--   Saved with a variation (Save new, Update): the skill style on every skill it has bought,
--   your outfit, your title, and what you have out of costume, hat, hair, skin, polymorph,
--   markings, adornments, personality, mount (and random mount) and non-combat pet.
--   Loading the variation puts them back at the end, one at a time: each waits until the game
--   confirms it. Nothing is changed in a fight or while you talk to someone (a banker, the
--   armory); it carries on once you step away. A pet or mount the game won't take where you are
--   is skipped. Off until you turn it on.
--   The way of putting things back is the one Quality of Life's armory style uses, tested there.
local A = FurysArmory

local STEP = A.name .. "LookStep"
local WATCH = A.name .. "LookWatch"
local PLAYER = GAMEPLAY_ACTOR_CATEGORY_PLAYER
local WAIT_MS, GAP_MS = 3000, 250

local KIND_NAMES = {
    { "COSTUME", GetString(SI_FURYSARMORY_KIND_COSTUME) }, { "HAT", GetString(SI_FURYSARMORY_KIND_HAT) }, { "HAIR", GetString(SI_FURYSARMORY_KIND_HAIR) }, { "SKIN", GetString(SI_FURYSARMORY_KIND_SKIN) },
    { "POLYMORPH", GetString(SI_FURYSARMORY_KIND_POLYMORPH) }, { "HEAD_MARKING", GetString(SI_LIBFURY_W_HEAD_MARKINGS) }, { "BODY_MARKING", GetString(SI_LIBFURY_W_BODY_MARKINGS) },
    { "FACIAL_HAIR_HORNS", GetString(SI_LIBFURY_W_FACIAL_HAIR_OR_HORNS) }, { "FACIAL_ACCESSORY", GetString(SI_FURYSARMORY_MAJOR_ADORNMENT) },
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
local function Data(id) return ZO_COLLECTIBLE_DATA_MANAGER:GetCollectibleDataById(id) end

local function TitleName()
    local index = GetCurrentTitleIndex()
    if index == nil or index == 0 then return "" end
    return GetTitle(index)
end

-- The game hides your pet in a house (and Cyrodiil): the quick read then says "none", but the
-- pet still counts as out. Each owned one is asked the way the Collections window does.
local function ActiveHidden(kindType)
    for _, data in ZO_COLLECTIBLE_DATA_MANAGER:CollectibleIterator({ function(d)
        return d:IsCategoryType(kindType) and d:IsUnlocked() and d:IsActive(PLAYER)
    end }) do
        return data:GetId()
    end
    return 0
end

------------------------------------------------------------------------------
-- Saving
------------------------------------------------------------------------------
-- { c = { [kind] = id }, random, outfit (0 = none), title (by name), styles = { [progressionId] = id (0 = none) } }
function A.LookCapture()
    local look = { c = {}, random = GetRandomMountType(PLAYER), outfit = GetEquippedOutfitIndex(PLAYER) or 0,
                   title = TitleName(), styles = {} }
    for _, kind in ipairs(KINDS) do
        local id = GetActiveCollectibleByType(kind.type, PLAYER)
        if id == 0 and (kind.type == COLLECTIBLE_CATEGORY_TYPE_VANITY_PET or kind.type == COLLECTIBLE_CATEGORY_TYPE_MOUNT) then
            id = ActiveHidden(kind.type)
        end
        look.c[kind.type] = id
    end
    -- every skill bought that has styles, on the bars or not
    for _, typeData in SKILLS_DATA_MANAGER:SkillTypeIterator() do
        for _, line in typeData:SkillLineIterator() do
            for _, skill in line:SkillIterator() do
                if skill:IsPurchased() and not skill:IsPassive() then
                    -- scribed skills have no progression (and no styles)
                    local pid = skill.GetProgressionId and skill:GetProgressionId()
                    if pid and pid ~= 0 and GetNumProgressionSkillAbilityFxOverrides(pid) > 0 then
                        look.styles[pid] = GetActiveProgressionSkillAbilityFxOverrideCollectibleId(pid)
                    end
                end
            end
        end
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
    if (look.outfit or 0) > 0 then parts[#parts + 1] = zo_strformat(GetString(SI_FURYSARMORY_OUTFIT_4), tostring(look.outfit)) end
    if look.title and look.title ~= "" then parts[#parts + 1] = zo_strformat(GetString(SI_FURYSARMORY_TITLE_3), tostring(look.title)) end
    for _, kind in ipairs(KINDS) do
        local id = (look.c or {})[kind.type]
        if id and id ~= 0 then parts[#parts + 1] = kind.words .. " " .. Name(id) end
    end
    local k = 0
    for _, id in pairs(look.styles or {}) do
        if id ~= 0 then k = k + 1 end
    end
    if k > 0 then parts[#parts + 1] = ((k == 1) and zo_strformat(GetString(SI_FURYSARMORY_SKILL_STYLE_6), tostring(k)) or zo_strformat(GetString(SI_FURYSARMORY_SKILL_STYLES_3), tostring(k))) end
    return zo_strformat(GetString(SI_FURYSARMORY_LOOK_3), tostring((#parts > 0 and table.concat(parts, ", ") or GetString(SI_FURYSARMORY_NOTHING_OUT))))
end

------------------------------------------------------------------------------
-- Putting it back
------------------------------------------------------------------------------
local queue, current, putBack, wantRandom, lastDid, forName = {}, nil, 0, nil, nil, nil
local NextStep

-- 2026.12.20.05 (Albert: the banker call failed every first try): true while the look is still
-- going back on, so the banker call waits its turn (the game refuses a second collectible then)
function A.LookBusy() return current ~= nil or #queue > 0 end

local function IsDone(step)
    if step.style then return (GetActiveProgressionSkillAbilityFxOverrideCollectibleId(step.style)) == step.id end
    if step.id ~= 0 and IsCollectibleActive(step.id, PLAYER) then return true end
    return (GetActiveCollectibleByType(step.type, PLAYER)) == step.id
end

local function KindWords(kindType)
    for _, kind in ipairs(KINDS) do
        if kind.type == kindType then return kind.words end
    end
    return "?"
end

local function StopWatch()
    EVENT_MANAGER:UnregisterForUpdate(WATCH)
    EVENT_MANAGER:UnregisterForEvent(WATCH, EVENT_COLLECTIBLE_USE_RESULT)
    lastDid = nil
end

local function OnUseResult(_, result)
    if result == COLLECTIBLE_USAGE_BLOCK_REASON_NOT_BLOCKED or not lastDid then return end
    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_LOOK_THE_GAME_REFUSED_2), tostring(lastDid)))
end

local function SetRandom(randomType)
    if GetRandomMountType(PLAYER) == randomType then return end
    local data = ZO_RandomMountCollectibleData:New(randomType)
    if randomType ~= RANDOM_MOUNT_TYPE_NONE and data:IsBlocked(PLAYER) then
        wantRandom = nil
        return
    end
    lastDid = GetString(SI_LIBFURY_W_THE_RANDOM_MOUNT_SETTING)
    SetRandomMountType(randomType, PLAYER)
end

local function Finish()
    EVENT_MANAGER:UnregisterForEvent(STEP, EVENT_COLLECTIBLE_UPDATED)
    if wantRandom ~= nil then SetRandom(wantRandom) end
    wantRandom = nil
    if putBack > 0 then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_LOOK_FOR_PUT_BACK), forName or GetString(SI_FURYSARMORY_THIS_VARIATION), putBack == 1 and (GetString(SI_FURYSARMORY_N1_THING)) or (zo_strformat(GetString(SI_FURYSARMORY_THINGS_2), tostring(putBack)))))
    end
    putBack = 0
    EVENT_MANAGER:UnregisterForUpdate(WATCH)
    EVENT_MANAGER:RegisterForUpdate(WATCH, 5000, StopWatch)
end

local function Later(ms)
    EVENT_MANAGER:UnregisterForUpdate(STEP)
    EVENT_MANAGER:RegisterForUpdate(STEP, ms, function()
        EVENT_MANAGER:UnregisterForUpdate(STEP)
        NextStep()
    end)
end

NextStep = function()
    if current then
        if IsDone(current) then putBack = putBack + 1 end
        current = nil
    end
    if IsUnitInCombat("player") or GetInteractionType() ~= INTERACTION_NONE then
        Later(1000)
        return
    end
    local step = table.remove(queue, 1)
    while step and IsDone(step) do step = table.remove(queue, 1) end
    if not step then
        Finish()
        return
    end
    if step.style and step.id == 0 then
        -- no style on this skill: using the one that is on takes it off, as the game's window does
        local data = Data(GetActiveProgressionSkillAbilityFxOverrideCollectibleId(step.style))
        if not data or data:IsBlocked(PLAYER) or not data:IsUsable(PLAYER) then Later(GAP_MS) return end
        lastDid = zo_strformat(GetString(SI_FURYSARMORY_TAKING_OFF_THE_SKILL_STYLE_2), tostring(data:GetFormattedName()))
        data:Use(PLAYER)
    elseif step.id == 0 and (step.type == COLLECTIBLE_CATEGORY_TYPE_VANITY_PET or step.type == COLLECTIBLE_CATEGORY_TYPE_MOUNT) then
        -- a pet is put away by using the one that is out; a mount stays
        local data = Data(GetActiveCollectibleByType(step.type, PLAYER))
        if step.type == COLLECTIBLE_CATEGORY_TYPE_MOUNT or not data or data:IsBlocked(PLAYER) or not data:IsUsable(PLAYER) then
            Later(GAP_MS)
            return
        end
        lastDid = zo_strformat(GetString(SI_FURYSARMORY_PUTTING_AWAY_YOUR_PET_2), tostring(data:GetFormattedName()))
        data:Use(PLAYER)
    elseif step.id == 0 then
        lastDid = zo_strformat(GetString(SI_FURYSARMORY_TAKING_OFF_YOUR_2), tostring(KindWords(step.type)))
        SetCollectibleCategoryTypeToDefault(step.type, PLAYER)
    else
        local data = Data(step.id)
        if not data or not data:IsUnlocked() or data:IsBlocked(PLAYER) then Later(GAP_MS) return end
        if (data:GetCooldownAndDurationMs()) > 0 then
            table.insert(queue, 1, step)
            Later(1000)
            return
        end
        if not data:IsUsable(PLAYER) then
            A.Msg(zo_strformat(GetString(SI_FURYSARMORY_LOOK_SKIPPED_THE_GAME_WONT_LET_YOU), tostring(Name(step.id))))
            Later(GAP_MS)
            return
        end
        lastDid = ((step.style) and zo_strformat(GetString(SI_FURYSARMORY_SKILL_STYLE_5), tostring(Name(step.id))) or zo_strformat(GetString(SI_FURYSARMORY_TEXT), tostring(Name(step.id))))
        data:Use(PLAYER)
    end
    current = step
    Later(WAIT_MS)
end

local function OnCollectibleUpdated()
    if current and IsDone(current) then Later(GAP_MS) end
end

-- Puts a saved look back (after a variation loaded). name = the variation, for the chat line.
function A.LookPut(look, name)
    if not look or not A.LookOn() then return end
    forName = name
    queue, current, putBack = {}, nil, 0
    -- a random mount setting goes back, not the one mount that happened to be out
    local random = look.random ~= nil and look.random ~= RANDOM_MOUNT_TYPE_NONE
    for _, kind in ipairs(KINDS) do
        local id = (look.c or {})[kind.type]
        if id ~= nil and not (random and kind.type == COLLECTIBLE_CATEGORY_TYPE_MOUNT) then
            queue[#queue + 1] = { type = kind.type, id = id }
        end
    end
    for pid, id in pairs(look.styles or {}) do queue[#queue + 1] = { style = pid, id = id } end
    -- outfit and title take no waiting
    local outfit = GetEquippedOutfitIndex(PLAYER) or 0
    if look.outfit ~= nil and look.outfit ~= outfit then
        if look.outfit == 0 then UnequipOutfit(PLAYER) else EquipOutfit(PLAYER, look.outfit) end
        putBack = putBack + 1
    end
    if look.title ~= nil and TitleName() ~= look.title then
        if look.title == "" then
            SelectTitle(nil)
        else
            for i = 1, GetNumTitles() do
                if GetTitle(i) == look.title then SelectTitle(i) break end
            end
        end
        putBack = putBack + 1
    end
    StopWatch()
    EVENT_MANAGER:RegisterForEvent(WATCH, EVENT_COLLECTIBLE_USE_RESULT, OnUseResult)
    wantRandom = look.random
    if look.random ~= nil then SetRandom(look.random) end
    EVENT_MANAGER:RegisterForEvent(STEP, EVENT_COLLECTIBLE_UPDATED, OnCollectibleUpdated)
    Later(GAP_MS)
end

------------------------------------------------------------------------------
-- 2026.12.22.02 (Albert: "taking the feature out of armory entirely"): Armory style lives in
-- Fury's Quality of Life again and this addon has no copy of it. What stays here:
--   FurysArmory_SV.style: the settings and armory looks from the days this addon ran it
--     (2026.12.16 to 2026.12.22). Never changed again. Quality of Life copies it back once.
--   A.MoveLooks: each character's armory looks go onto its variations the first time it logs in
--     (2026.12.16.14). Characters that haven't logged in since still get that, from the kept data.
--   A.StyleGone: one pop-up for people who used the armory screen extras here and don't have
--     Quality of Life.
------------------------------------------------------------------------------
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
    A.Theme.Confirm(GetString(SI_LIBFURY_W_ARMORY_STYLE), GetString(SI_FURYSARMORY_STYLE_GONE), GetString(SI_FURYSARMORY_GOT_IT), function() end, nil, "info")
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
        if var.snap and not var.snap.look then
            local slot = SlotFor(var, armory)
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
    end
    if moved == 0 then return nil end
    A.RefreshWindow()
    local text = ((moved == 1) and zo_strformat(GetString(SI_FURYSARMORY_LOOKS_NOW_GO_WITH_YOUR_VARIATIONS_1), moved) or zo_strformat(GetString(SI_FURYSARMORY_LOOKS_NOW_GO_WITH_YOUR_VARIATIONS_1_2), moved))
    if roles > 0 then text = text .. zo_strformat(GetString(SI_FURYSARMORY_ALSO_GOT_ITS_GROUP_FINDER_ROLE), roles) end
    if quiet then return text end
    A.Theme.Confirm(GetString(SI_FURYSARMORY_LOOKS_MOVED_TO_YOUR_VARIATIONS), text, GetString(SI_FURYSARMORY_GOT_IT), function() end, nil, "info")
    return text
end
