-- Combat Watch
-- A small row of icons for the enemy you are looking at:
--   * stunned / snared / CC immune, with a countdown
--   * a Major or Minor effect that just dropped off them, with an X through it
-- Nothing shows when you are not looking at an enemy. Your own buffs are ignored.

CombatWatch = {}
local CW = CombatWatch
local NAME = "CombatWatch"
CW.version = "1.3.0"

-- Each one covers both the Major and the Minor version.
CW.BUFFS = { "Aegis", "Berserk", "Brutality", "Courage", "Endurance", "Evasion", "Expedition",
    "Force", "Fortitude", "Heroism", "Intellect", "Mending", "Prophecy", "Protection",
    "Resolve", "Savagery", "Slayer", "Sorcery", "Toughness", "Vitality" }
CW.DEBUFFS = { "Breach", "Brittle", "Cowardice", "Defile", "Enervation", "Lifesteal", "Magickasteal",
    "Maim", "Mangle", "Timidity", "Uncertainty", "Vulnerability" }

CW.defaults = {
    stun = true, snare = true, immune = true,
    dropBuffs = true, dropDebuffs = true,
    sound = true, playersOnly = false,
    showName = true, useUsername = true, showSets = true,
    showFor = 2, size = 36,
    timerX = 0, timerY = 110,
    dropX = 0, dropY = 180,
    show = { Other = true },
}
for _, list in ipairs({ CW.BUFFS, CW.DEBUFFS }) do
    for _, effect in ipairs(list) do CW.defaults.show[effect] = true end
end

local CC_IMMUNITY_ID = 28301      -- the game's "Crowd Control Immunity" buff
local CC_IMMUNITY_SECONDS = 7     -- used only for estimates; change here if ZOS changes it
local FALLBACK_STUN, FALLBACK_SNARE = 3, 4
local DROP_CONFIRM = 0.3           -- must be gone this long, so a recast is not a "drop"
local MEMORY_SECONDS = 15          -- remember a player's effects this long after looking away
local SOUND_GAP = 2                -- never play the sound more often than this
local SET_MEMORY_SECONDS = 600     -- forget a player's sets this long after last seeing one
local MAX_SETS = 6
local MAX_ICONS = 7
local X_TEXTURE = "EsoUI/Art/Buttons/decline_up.dds"

-- Other buffs that also mean "can't be CC'd". Matched by name, lower case.
-- These are English names: edit them if your game is in another language.
local IMMUNE_NAMES = { ["unstoppable"] = true, ["immovable"] = true,
    ["immovable brute"] = true, ["unstoppable brute"] = true }

local STUN_ABILITY = { [ABILITY_TYPE_STUN] = true, [ABILITY_TYPE_KNOCKBACK] = true,
    [ABILITY_TYPE_LEVITATE] = true, [ABILITY_TYPE_FEAR] = true, [ABILITY_TYPE_DISORIENT] = true }
local STUN_STATUS = { [STATUS_EFFECT_TYPE_STUN] = true, [STATUS_EFFECT_TYPE_LEVITATE] = true,
    [STATUS_EFFECT_TYPE_FEAR] = true, [STATUS_EFFECT_TYPE_CHARM] = true }
local STUN_RESULTS = { ACTION_RESULT_STUNNED, ACTION_RESULT_KNOCKBACK, ACTION_RESULT_LEVITATED,
    ACTION_RESULT_FEARED, ACTION_RESULT_CHARMED, ACTION_RESULT_DISORIENTED }

local COLORS = {
    stun   = { 0.95, 0.25, 0.20 },
    snare  = { 0.30, 0.65, 1.00 },
    immune = { 1.00, 0.78, 0.20 },
    drop   = { 0.55, 0.55, 0.55 },
}
local ORDER = { "stun", "immune", "snare" }

local function Now() return GetFrameTimeSeconds() end
local function CleanName(name) return ((name or ""):gsub("%^.*$", "")) end

local function CrowdControlType(abilityType, statusType)
    if STUN_ABILITY[abilityType] or STUN_STATUS[statusType] then return "stun" end
    if abilityType == ABILITY_TYPE_SNARE or statusType == STATUS_EFFECT_TYPE_SNARE then return "snare" end
end

-- Major and Minor effects only, so ordinary skills never show up here.
local function IsMajorOrMinor(name)
    return name:find("^Major ") ~= nil or name:find("^Minor ") ~= nil
end

local function IsChosen(name)
    local show = CW.sv.show[name:match("^%a+ (.+)$")]
    if show == nil then return CW.sv.show.Other end
    return show
end

local function IsImmunityBuff(abilityId, name)
    if abilityId == CC_IMMUNITY_ID then return true end
    local lower = zo_strlower(CleanName(name))
    return lower ~= "" and (lower == CW.immunityName or IMMUNE_NAMES[lower] == true)
end

---------------------------------------------------------------------------
-- Screen: a row of timers and a row of dropped effects, each movable
---------------------------------------------------------------------------
local function MakeIcon(parent, i)
    local id = parent:GetName() .. "Icon" .. i
    local c = WINDOW_MANAGER:CreateControl(id, parent, CT_CONTROL)

    local frame = WINDOW_MANAGER:CreateControl(id .. "Frame", c, CT_BACKDROP)
    frame:SetAnchorFill(c)
    frame:SetCenterColor(0, 0, 0, 0.6)
    frame:SetEdgeTexture("", 1, 1, 2, 0)

    local icon = WINDOW_MANAGER:CreateControl(id .. "Art", c, CT_TEXTURE)
    icon:SetAnchor(TOPLEFT, c, TOPLEFT, 2, 2)
    icon:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, -2, -2)
    icon:SetDrawLevel(1)

    local cross = WINDOW_MANAGER:CreateControl(id .. "X", c, CT_TEXTURE)
    cross:SetAnchorFill(c)
    cross:SetTexture(X_TEXTURE)
    cross:SetColor(1, 0.2, 0.2, 1)
    cross:SetDrawLevel(2)

    local time = WINDOW_MANAGER:CreateControl(id .. "Time", c, CT_LABEL)
    time:SetFont("ZoFontGamepadBold18")
    time:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    time:SetAnchor(TOP, c, BOTTOM, 0, 0)

    c:SetHidden(true)
    return { control = c, frame = frame, icon = icon, cross = cross, time = time }
end

function CW.ApplyLayout()
    local sv, size = CW.sv, CW.sv.size
    for win, pos in pairs({ [CW.timers] = { sv.timerX, sv.timerY }, [CW.drops] = { sv.dropX, sv.dropY } }) do
        win.control:SetDimensions(MAX_ICONS * (size + 5), size + 22)
        win.control:ClearAnchors()
        win.control:SetAnchor(CENTER, GuiRoot, CENTER, pos[1], pos[2])
        for _, slot in ipairs(win.icons) do slot.control:SetDimensions(size, size) end
    end
end

-- Called whenever a setting changes, so you can see the result behind the menu.
function CW.Preview()
    CW.previewUntil = Now() + 10
end

local function MakeRow(suffix)
    local c = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. suffix)
    c:SetClampedToScreen(true)
    c:SetMouseEnabled(false)
    c:SetDrawTier(DT_HIGH)
    c:SetHidden(true)
    local row = { control = c, icons = {} }
    for i = 1, MAX_ICONS do row.icons[i] = MakeIcon(c, i) end
    return row
end

local function BuildUI()
    CW.timers, CW.drops = MakeRow("Timers"), MakeRow("Drops")
    -- Its own window, so sets can show even when there are no timers.
    CW.nameWin = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "NameWindow")
    CW.nameWin:SetDimensions(1, 1)
    CW.nameWin:SetMouseEnabled(false)
    CW.nameWin:SetDrawTier(DT_HIGH)
    CW.nameWin:SetAnchor(BOTTOM, CW.timers.control, TOP, 0, -2)
    CW.nameWin:SetHidden(true)
    CW.nameLabel = WINDOW_MANAGER:CreateControl(NAME .. "EnemyName", CW.nameWin, CT_LABEL)
    CW.nameLabel:SetFont("ZoFontGamepadBold18")
    CW.nameLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    CW.nameLabel:SetAnchor(BOTTOM, CW.nameWin, BOTTOM, 0, 0)
    CW.ApplyLayout()
end

-- list = { { kind, icon, s, e, est, unknown, permanent }, ... }
local function DrawRow(row, list, now)
    local count = math.min(#list, MAX_ICONS)
    local step = CW.sv.size + 5
    for i, slot in ipairs(row.icons) do
        local data = i <= count and list[i]
        if data then
            local dropped = data.kind == "drop"
            local r, g, b = unpack(COLORS[data.kind])
            slot.control:ClearAnchors()
            slot.control:SetAnchor(TOP, row.control, TOP, (i - (count + 1) / 2) * step, 0)
            slot.frame:SetEdgeColor(r, g, b, 1)
            slot.icon:SetTexture(data.icon)
            slot.icon:SetDesaturation(dropped and 1 or 0)
            slot.cross:SetHidden(not dropped)
            if dropped or data.unknown or data.permanent then
                slot.time:SetText("")
            else
                slot.time:SetText(string.format("%s%.1f", data.est and "~" or "", data.e - now))
            end
            slot.time:SetColor(r, g, b, 1)
        end
        slot.control:SetHidden(not data)
    end
    row.control:SetHidden(count == 0)
end

local function Draw(name, sets, timers, drops, now)
    local text = CW.sv.showName and name or ""
    if sets ~= "" then text = text .. (text ~= "" and "\n" or "") .. "|cC8B06ASeen: " .. sets .. "|r" end
    CW.nameLabel:SetText(text)
    CW.nameWin:SetHidden(text == "" or (sets == "" and #timers == 0))
    DrawRow(CW.timers, timers, now)
    DrawRow(CW.drops, drops, now)
end

---------------------------------------------------------------------------
-- Crowd control on enemies
---------------------------------------------------------------------------
-- estimates[name] = { stun = {s, e, icon}, snare = {...}, immune = {...},
--                     effects = { [effectName] = { e, icon, debuff } } }
-- The game hides most enemy-player effects in PvP, so for players we also keep
-- timers based on the CC that you landed yourself. They show with a "~".
local estimates = {}
local ccAbilities = {}   -- ability ids seen applying a hard CC this session

local function Estimate(name)
    local e = estimates[name]
    if not e then e = {} estimates[name] = e end
    return e
end

local function StartImmunity(e, from)
    e.stun = nil
    e.immune = { s = from, e = from + CC_IMMUNITY_SECONDS, icon = CW.immunityIcon, est = true }
end

local function AdvanceEstimate(e, now)
    if e.stun and e.stun.e <= now then StartImmunity(e, e.stun.e) end
    if e.immune and e.immune.e <= now then e.immune = nil end
    if e.snare and e.snare.e <= now then e.snare = nil end
    if e.effects then
        for name, fx in pairs(e.effects) do
            if fx.e <= now then e.effects[name] = nil end
        end
        if not next(e.effects) then e.effects = nil end
    end
end

local function SetEstimate(name, kind, startTime, endTime, icon)
    local e = Estimate(name)
    e[kind] = { s = startTime, e = endTime, icon = icon, est = true }
    if kind == "stun" then e.immune = nil end
end

local function OnCrowdControlResult(kind, targetName, targetType, abilityId)
    if targetType == COMBAT_UNIT_TYPE_PLAYER or targetType == COMBAT_UNIT_TYPE_GROUP then return end
    local name = CleanName(targetName)
    if name == "" then return end
    if kind == "stun" then ccAbilities[abilityId] = true end

    local now = Now()
    local e = Estimate(name)
    AdvanceEstimate(e, now)
    -- An exact timer from OnEnemyEffect for this same hit wins over a guess.
    if e[kind] and now - e[kind].s < 0.5 then return end

    local seconds = (GetAbilityDuration(abilityId) or 0) / 1000
    if seconds < 0.3 or seconds > 15 then
        seconds = kind == "stun" and FALLBACK_STUN or FALLBACK_SNARE
    end
    SetEstimate(name, kind, now, now + seconds, GetAbilityIcon(abilityId))
end

local function OnImmuneResult(targetName, abilityId)
    if not ccAbilities[abilityId] then return end   -- "immune" to damage etc. is not CC immunity
    local name = CleanName(targetName)
    if name == "" then return end
    local now = Now()
    local e = Estimate(name)
    AdvanceEstimate(e, now)
    if not e.immune and not e.stun then
        -- Immune, but we never saw it start, so there is no honest countdown to show.
        e.immune = { s = now, e = now + 1.5, icon = CW.immunityIcon, est = true, unknown = true }
    end
end

-- Major/Minor effects you put on an enemy yourself. Needed for PvP, where the
-- game may not list them when you look at the player.
local function TrackMyEffect(name, change, effectName, endTime, icon, effectType, now)
    local e = Estimate(name)
    e.effects = e.effects or {}
    if change == EFFECT_RESULT_FADED then
        e.effects[effectName] = nil
    elseif endTime > now then
        e.effects[effectName] = { e = endTime, icon = icon, debuff = effectType == BUFF_EFFECT_TYPE_DEBUFF }
    end
end

local function OnEnemyEffect(_, change, _, effectName, unitTag, beginTime, endTime, _, icon, _, effectType,
                             abilityType, statusType, unitName, _, abilityId, sourceType)
    if sourceType ~= COMBAT_UNIT_TYPE_PLAYER or unitTag == "player" then return end
    local name = CleanName(unitName)
    if name == "" or name == CW.playerName then return end
    local now = Now()
    effectName = CleanName(effectName)
    if IsMajorOrMinor(effectName) then
        TrackMyEffect(name, change, effectName, endTime, icon, effectType, now)
        return
    end

    local kind = CrowdControlType(abilityType, statusType)
    if not kind then return end
    if change == EFFECT_RESULT_FADED then
        local e = estimates[name]
        if not e then return end
        AdvanceEstimate(e, now)
        if kind == "stun" and e.stun then StartImmunity(e, now) end   -- broke free or ran out
        if kind == "snare" then e.snare = nil end
    elseif endTime > now then
        if kind == "stun" then ccAbilities[abilityId] = true end
        SetEstimate(name, kind, beginTime, endTime, icon)
    end
end

-- Reads everything known about the enemy under the crosshair.
-- cc = { stun, snare, immune }, effects = { [name] = { icon, debuff } }
local function ReadTarget(unitName, isPlayer, now)
    local cc, effects = {}, {}
    for i = 1, GetNumBuffs("reticleover") do
        local name, s, e, _, _, icon, _, effectType, abilityType, statusType, abilityId =
            GetUnitBuffInfo("reticleover", i)
        name = CleanName(name)
        local permanent = e <= s
        if permanent or e > now then
            if IsMajorOrMinor(name) then
                effects[name] = { icon = icon, debuff = effectType == BUFF_EFFECT_TYPE_DEBUFF }
            else
                local kind = IsImmunityBuff(abilityId, name) and "immune" or CrowdControlType(abilityType, statusType)
                local old = kind and cc[kind]
                if kind and (not old or permanent or (not old.permanent and e > old.e)) then
                    cc[kind] = { s = s, e = permanent and math.huge or e, icon = icon, permanent = permanent }
                end
            end
        end
    end

    -- Monsters often share a name, so estimates are only safe for players.
    local est = isPlayer and estimates[unitName]
    if est then
        AdvanceEstimate(est, now)
        cc.snare = cc.snare or est.snare
        if not cc.stun and not cc.immune then cc.stun, cc.immune = est.stun, est.immune end
        for name, fx in pairs(est.effects or {}) do effects[name] = effects[name] or fx end
    end
    return cc, effects
end

---------------------------------------------------------------------------
-- What dropped off the enemy
---------------------------------------------------------------------------
-- memory[name] = { effects = {...}, missing = {...}, drops = {...}, immuneEnd, seen }
local memory = {}
local lastName
local lastSound = 0

local function AddDrop(m, name, icon, now)
    for i = #m.drops, 1, -1 do
        if m.drops[i].name == name then table.remove(m.drops, i) end
    end
    table.insert(m.drops, 1, { kind = "drop", name = name, icon = icon, untilTime = now + CW.sv.showFor })
    m.drops[4] = nil
    if CW.sv.sound and now - lastSound >= SOUND_GAP then
        lastSound = now
        PlaySound(SOUNDS.COUNTDOWN_TICK)
    end
end

local function FindDrops(m, effects, now)
    for name, fx in pairs(effects) do
        m.effects[name], m.missing[name] = fx, nil
        -- It is back up, so the X would now be wrong.
        for i = #m.drops, 1, -1 do
            if m.drops[i].name == name then table.remove(m.drops, i) end
        end
    end
    for name, fx in pairs(m.effects) do
        if not effects[name] then
            m.missing[name] = m.missing[name] or now
            if now - m.missing[name] >= DROP_CONFIRM then
                m.effects[name], m.missing[name] = nil, nil
                if IsChosen(name) and ((fx.debuff and CW.sv.dropDebuffs) or (not fx.debuff and CW.sv.dropBuffs)) then
                    AddDrop(m, name, fx.icon, now)
                end
            end
        end
    end
end

local function FindImmunityEnd(m, cc, now)
    local immune = cc.immune
    if immune then
        if not immune.unknown and not immune.permanent then m.immuneEnd = immune.e end
    elseif m.immuneEnd then
        -- Only when the timer really ran down, not when we lost sight of the buff.
        if CW.sv.immune and not cc.stun and now >= m.immuneEnd - 0.3 and now - m.immuneEnd < 1 then
            AddDrop(m, "CC immunity", CW.immunityIcon, now)
        end
        m.immuneEnd = nil
    end
    if immune or cc.stun then
        for i = #m.drops, 1, -1 do
            if m.drops[i].name == "CC immunity" then table.remove(m.drops, i) end
        end
    end
end

local function OnTargetChanged()
    -- Two monsters can share a name, so start fresh with each one.
    if lastName and not (memory[lastName] and memory[lastName].isPlayer) then memory[lastName] = nil end
    lastName = nil
end

---------------------------------------------------------------------------
-- Sets an enemy player has given away
---------------------------------------------------------------------------
-- Add-ons cannot read another player's gear. But when a set goes off, the effect
-- usually carries the set's name, so we match names against the game's own list.
local setNames            -- [lower case name] = display name
local setByAbility = {}   -- [abilityId] = set name, or false
local seenSets = {}       -- [character] = { [set name] = { at, sure } }

local function BuildSetNames()
    setNames = {}
    local function add(id)
        local name = CleanName(GetItemSetName(id))
        if name ~= "" then setNames[zo_strlower(name)] = name end
    end
    local id = GetNextItemSetCollectionId()
    while id do
        add(id)
        id = GetNextItemSetCollectionId(id)
    end
    -- Crafted sets may not be in the collection book, so also try the ids directly.
    for setId = 1, 1200 do add(setId) end
end

local function SetFromAbility(abilityId)
    local set = setByAbility[abilityId]
    if set == nil then
        if not setNames then BuildSetNames() end
        set = setNames[zo_strlower(CleanName(GetAbilityName(abilityId)))] or false
        setByAbility[abilityId] = set
    end
    return set
end

local function RememberSet(name, set, sure, now)
    local sets = seenSets[name]
    if not sets then sets = {} seenSets[name] = sets end
    local old = sets[set]
    sets[set] = { at = now, sure = sure or (old and old.sure) or false }
end

-- Something hit you: was it a set?
local function OnHitMe(_, _, _, _, _, sourceName, sourceType, _, _, _, _, _, _, _, _, abilityId)
    if not CW.sv.showSets or sourceType ~= COMBAT_UNIT_TYPE_OTHER then return end
    local set = SetFromAbility(abilityId)
    if not set then return end
    local name = CleanName(sourceName)
    if name ~= "" and name ~= CW.playerName then RememberSet(name, set, true, Now()) end
end

-- "Rush of Agony, Dark Convergence". A "?" means it came from a buff on them,
-- which a teammate's set could also have given.
local function SetsText(name, now)
    if not CW.sv.showSets or not IsUnitPlayer("reticleover") then return "" end
    for i = 1, GetNumBuffs("reticleover") do
        local _, _, _, _, _, _, _, effectType, _, _, abilityId = GetUnitBuffInfo("reticleover", i)
        if effectType == BUFF_EFFECT_TYPE_BUFF then
            local set = SetFromAbility(abilityId)
            if set then RememberSet(name, set, false, now) end
        end
    end
    local list = {}
    for set, info in pairs(seenSets[name] or {}) do
        if now - info.at <= SET_MEMORY_SECONDS then
            list[#list + 1] = info.sure and set or (set .. "?")
        end
    end
    table.sort(list)
    local text = ""
    for i = 1, math.min(#list, MAX_SETS) do
        -- two sets per line keeps it narrow
        text = text .. (i == 1 and "" or (i % 2 == 1 and ",\n" or ", ")) .. list[i]
    end
    return text
end

-- The @username for players. Monsters have none, so they keep their own name.
local function ShownName(characterName)
    if CW.sv.useUsername and IsUnitPlayer("reticleover") then
        local username = GetUnitDisplayName("reticleover")
        if username and username ~= "" then return username end
    end
    return characterName
end

-- Returns the enemy's name, their seen sets, the timers and the drops. Only ever reads the enemy.
local function UpdateTarget(now)
    if not DoesUnitExist("reticleover") or not IsUnitAttackable("reticleover") or IsUnitDead("reticleover") then
        return "", "", {}, {}
    end
    local isPlayer = IsUnitPlayer("reticleover")
    if CW.sv.playersOnly and not isPlayer then return "", "", {}, {} end

    local name = CleanName(GetUnitName("reticleover"))
    local m = memory[name]
    if not m or m.isPlayer ~= isPlayer or now - m.seen > MEMORY_SECONDS then
        m = { effects = {}, missing = {}, drops = {}, isPlayer = isPlayer }
        memory[name] = m
    end
    lastName, m.seen = name, now

    local cc, effects = ReadTarget(name, isPlayer, now)
    FindDrops(m, effects, now)
    FindImmunityEnd(m, cc, now)

    local list = {}
    for _, kind in ipairs(ORDER) do
        local data = CW.sv[kind] and cc[kind]
        if data and data.e > now then
            data.kind = kind
            list[#list + 1] = data
        end
    end
    for i = #m.drops, 1, -1 do
        if m.drops[i].untilTime <= now then table.remove(m.drops, i) end
    end
    return ShownName(name), SetsText(name, now), list, m.drops
end

---------------------------------------------------------------------------
-- Main loop and start-up
---------------------------------------------------------------------------
local function PreviewList(now)
    local icon, left = CW.immunityIcon, 5 - now % 5
    return { { kind = "stun", icon = icon, e = now + left }, { kind = "immune", icon = icon, e = now + left + 2 },
             { kind = "snare", icon = icon, e = now + left + 1 } },
           { { kind = "drop", icon = icon }, { kind = "drop", icon = icon } }
end

local function OnUpdate()
    local now = Now()
    if CW.previewUntil and now < CW.previewUntil then 
        local timers, drops = PreviewList(now)
        return Draw(CW.sv.useUsername and "@EnemyPlayer" or "Enemy Character",
            CW.sv.showSets and "Example Set One, Example Set Two" or "", timers, drops, now)
    end
    if HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing() then
        local name, sets, timers, drops = UpdateTarget(now)
        Draw(name, sets, timers, drops, now)
    else
        CW.timers.control:SetHidden(true)
        CW.drops.control:SetHidden(true)
        CW.nameWin:SetHidden(true)
    end
end

local function PruneEstimates()
    local now = Now()
    for name, e in pairs(estimates) do
        AdvanceEstimate(e, now)
        if not next(e) then estimates[name] = nil end
    end
    for name, m in pairs(memory) do
        if now - m.seen > MEMORY_SECONDS then memory[name] = nil end
    end
    for name, sets in pairs(seenSets) do
        for set, info in pairs(sets) do
            if now - info.at > SET_MEMORY_SECONDS then sets[set] = nil end
        end
        if not next(sets) then seenSets[name] = nil end
    end
end

local function RegisterResult(result, callback)
    local key = NAME .. "Result" .. result
    EVENT_MANAGER:RegisterForEvent(key, EVENT_COMBAT_EVENT, callback)
    EVENT_MANAGER:AddFilterForEvent(key, EVENT_COMBAT_EVENT,
        REGISTER_FILTER_COMBAT_RESULT, result,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
        REGISTER_FILTER_IS_ERROR, false)
end

local function OnLoaded(_, addonName)
    if addonName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)

    CW.sv = ZO_SavedVars:NewAccountWide("CombatWatch_SV", 2, nil, CW.defaults)
    CW.playerName = CleanName(GetUnitName("player"))
    CW.immunityName = zo_strlower(CleanName(GetAbilityName(CC_IMMUNITY_ID)))
    CW.immunityIcon = GetAbilityIcon(CC_IMMUNITY_ID)
    BuildUI()
    CW.CreateSettings()

    -- arguments: event, result, isError, abilityName, graphic, slotType, sourceName, sourceType,
    -- targetName, targetType, hitValue, powerType, damageType, log, sourceId, targetId, abilityId
    local function handler(kind)
        return function(_, _, _, _, _, _, _, _, targetName, targetType, _, _, _, _, _, _, abilityId)
            OnCrowdControlResult(kind, targetName, targetType, abilityId)
        end
    end
    for _, result in ipairs(STUN_RESULTS) do RegisterResult(result, handler("stun")) end
    RegisterResult(ACTION_RESULT_SNARED, handler("snare"))
    RegisterResult(ACTION_RESULT_IMMUNE, function(_, _, _, _, _, _, _, _, targetName, _, _, _, _, _, _, _, abilityId)
        OnImmuneResult(targetName, abilityId)
    end)

    EVENT_MANAGER:RegisterForEvent(NAME .. "Sets", EVENT_COMBAT_EVENT, function(_, ...) OnHitMe(...) end)
    EVENT_MANAGER:AddFilterForEvent(NAME .. "Sets", EVENT_COMBAT_EVENT,
        REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
        REGISTER_FILTER_IS_ERROR, false)

    EVENT_MANAGER:RegisterForEvent(NAME .. "Enemy", EVENT_EFFECT_CHANGED, OnEnemyEffect)
    EVENT_MANAGER:AddFilterForEvent(NAME .. "Enemy", EVENT_EFFECT_CHANGED,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_RETICLE_TARGET_CHANGED, OnTargetChanged)
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Update", 100, OnUpdate)
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Prune", 10000, PruneEstimates)
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
