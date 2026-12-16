TacticalDisplay = TacticalDisplay or {}
TacticalDisplay.Base = TacticalDisplay.Base or {}
local _Base = TacticalDisplay.Base

local _ClearTable = TacticalDisplay.Utilities.ClearTable
local _CopyTable = TacticalDisplay.Utilities.CopyTable
local _CountTable = TacticalDisplay.Utilities.CountTable
local _GetAbilityIconCached = TacticalDisplay.Utilities.GetAbilityIconCached
local _LogError = TacticalDisplay.Utilities.LogError
local _LogDebug = TacticalDisplay.Utilities.LogDebug

local _debugLog -- boolean

_Base.HIDDEN_TARGET_NAMES = {
    ["Charged Atronach"] = true,
    ["Eternal Guardian"] = true,
    ["Feral Guardian"] = true,
    ["Greater Storm Atronach"] = true,
    ["Skeletal Archer"] = true,
    ["Skeletal Arcanist"] = true,
    ["Skeletal Mage"] = true,
    ["Storm Atronach"] = true,
    ["Twilight Matriarch"] = true,
    ["Twilight Tormentor"] = true,
    ["Unstable Clannfear"] = true,
    ["Unstable Familiar"] = true,
    ["Volatile Familiar"] = true,
    ["Wild Guardian"] = true,
}

-- Hidden from current attack report and "recent" update.
-- Can still be tracked if they're also signature abilities.
-- DoTs are listed, though no effect for now (see TRACKED_DOT_ABILITIES).
local HIDDEN_ABILITY_NAMES = {
    ["Absorb Magicka"] = true,
    ["Absorb Stamina"] = true,
    ["Atronach Lightning Strike"] = true,
    ["Avid Boneyard"] = true,
    ["Befouled Weapon"] = true,
    ["Blighted Blastbones"] = true,
    ["Blockade of Frost"] = true,
    ["Blockade of Storms"] = true,
    ["Burning Embers"] = true,
    ["Burning Light"] = true,
    ["Burning"] = true,
    ["Chaos Ball"] = true,
    ["Charged Weapon"] = true,
    ["Chilled"] = true,
    ["Combustion"] = true,
    ["Concussion"] = true,
    ["Corrosive Drain"] = true,
    ["Deathbolt"] = true,
    ["Decrease Health"] = true,
    ["Detonating Siphon"] = true,
    ["Direwolf Gnash"] = true,
    ["Direwolf Lunge"] = true,
    ["Diseased"] = true,
    ["Disintegrating Dragonfire"] = true,
    ["Fiery Weapon"] = true,
    ["Forceful"] = true,
    ["Frozen Weapon"] = true,
    ["Hemorrhaging"] = true,
    ["Hurricane"] = true,
    ["Igneous Weapons"] = true,
    ["Leeching Plate"] = true,
    ["Life Drain"] = true,
    ["Molten Armaments"] = true,
    ["Overcharged"] = true,
    ["Poison Injection"] = true,
    ["Poisoned Weapon"] = true,
    ["Poisoned"] = true,
    ["Prismatic Weapon"] = true,
    ["Quick Cloak"] = true,
    ["Razor Caltrops"] = true,
    ["Shared Pain"] = true,
    ["Solar Barrage"] = true,
    ["Soul Shatter"] = true,
    ["Static Reverberation"] = true,
    ["Summon Twilight Matriarch"] = true,
    ["Summon Twilight Tormentor"] = true,
    ["Sundered"] = true,
    ["Tri Focus"] = true,
    ["Unstable Clannfear"] = true,
    ["Unstable Core"] = true,
    ["Volatile Familiar"] = true,
}
local _HIDDEN_ABILITIES = {} -- [ability id] = ability name

-- DoT abilities to register for combat events explicitly
-- Because there are very few DoTs to track for now.
-- This might change in future to rely on HIDDEN_ABILITIES.
local TRACKED_DOT_ABILITY_NAMES = {
    ["Corrosive Armor"] = true,
    ["Maarselok"] = true,
    ["Pyrebrand"] = true,
    ["Thrive in Chaos"] = true,
}
local _TRACKED_DOT_ABILITIES = {} -- [ability id] = ability name

-- To identify opponents' builds and track buildup/charges
local SIGNATURE_ABILITY_NAMES = {
    -- Class: Arcanist: Herald of the Tome
    ["The Tide King's Gaze"] = true,
    ["Exhausting Fatecarver"] = true,
    ["Pragmatic Fatecarver"] = true,
    ["Cephaliarch's Flail"] = true,
    ["Tentacular Dread"] = true,
    -- Class: Dragonknight: Ardent Flame
    ["Lava Whip"] = true,
    ["Flame Lash"] = true,
    ["Molten Whip"] = true,
    -- Class: Dragonknight: Earthen Heart
    ["Corrosive Armor"] = { ["duration"] = 10, ["color"] = { 0.2, 0.8, 0.2, 0.5 } },
    -- Class: Necromancer: Grave Lord
    ["Glacial Colossus"] = true,
    ["Pestilent Colossus"] = true,
    ["Ricochet Skull"] = true,
    ["Venom Skull"] = true,
    -- Class: Nightblade: Assassination
    ["Concealed Weapon"] = true,
    ["Surprise Attack"] = true,
    ["Merciless Resolve"] = { ["procRate"] = 0.2, ["maxProcs"] = 2 },
    ["Relentless Focus"] = { ["procRate"] = 0.25, ["maxProcs"] = 2.5 },
    -- Class: Sorcerer: Daedric Summoning
    ["Bound Armaments"] = { ["procRate"] = 1, ["maxProcs"] = 4 },
    -- Class: Sorcerer: Dark Magic
    ["Crystal Fragments"] = true,
    -- Class: Sorcerer: Storm Calling
    ["Light Attack (Energy Overload)"] = true,
    ["Light Attack (Power Overload)"] = true,
    ["Streak"] = true,
    -- Class: Templar: Aedric Spear
    ["Aurora Javelin"] = true,
    ["Binding Javelin"] = true,
    ["Toppling Charge"] = true,
    -- Class: Templar: Dawn's Wrath
    ["Radiant Glory"] = true,
    ["Radiant Oppression"] = true,
    -- Class: Warden: Animal Companions
    ["Deep Fissure"] = true,
    ["Subterranean Assault"] = true,
    -- Weapon: Bow
    ["Ballista"] = true,
    ["Toxic Barrage"] = true,
    ["Focused Aim"] = true,
    ["Lethal Arrow"] = true,
    -- Weapon: Dual Wield
    ["Rend"] = true,
    ["Thrive in Chaos"] = true,
    ["Rending Slashes"] = true,
    -- Weapon: One Hand and Shield
    ["Power Slam"] = true,
    ["Reverberating Bash"] = true,
    -- Weapon: Two Handed
    ["Onslaught"] = { ["duration"] = 8, ["color"] = { 0.8, 0.4, 0.0, 0.5 } },
    ["Dizzying Swing"] = true,
    ["Wrecking Blow"] = true,
    -- World: Vampire
    ["Blood for Blood"] = true,
    -- World: Werewolf
    ["Light Attack (Werewolf)"] = true,
    -- Guild: Fighters Guild
    ["Dawnbreaker of Smiting"] = true,
    ["Flawless Dawnbreaker"] = true,
    -- Guild: Mages Guild
    ["Ice Comet"] = true,
    ["Shooting Star"] = true,
    -- Proc Sets: 5 pieces
    ["Anthelmir's Construct"] = { ["procRate"] = 0.1, ["maxProcs"] = 1 },
    ["Corpseburster"] = true,
    ["Deadlands Demolisher"] = true,
    ["Eagle's Mark"] = true,
    ["Gorethief"] = { ["procRate"] = 0.2, ["maxProcs"] = 1 },
    ["Hrothgar's Chill"] = { ["procRate"] = 1.0 / 7, ["maxProcs"] = 1 },
    ["Knight Slayer"] = true,
    ["Pyrebrand"] = true,
    ["Scavenging Maw"] = { ["procRate"] = 0.1, ["maxProcs"] = 1 },
    ["Sliver Assault"] = { ["procRate"] = 0.2, ["maxProcs"] = 1 },
    ["Sload's Semblance"] = { ["procRate"] = 1.0 / 6, ["maxProcs"] = 1 },
    ["Tarnished Nightmare"] = { ["procRate"] = 0.125, ["maxProcs"] = 1 },
    ["Vicious Death"] = true,
    -- Proc Sets: Monster sets
    ["Maarselok"] = { ["procRate"] = 1.0 / 6, ["maxProcs"] = 1 }, -- DoTs last 4s, so 6s from the end to the next one.
    -- Proc Sets: Arena weapons
    ["Wrath of Elements"] = true,
    -------------------------------------------------------
    -- PvE Tests ------------------------------------------
    -------------------------------------------------------
    -- In Bangkorai: Bandit Leader
    ["Shock Aura"] = { ["procRate"] = 0.1, ["maxProcs"] = 1 },
    -- In Bangkorai: Lurchers
    ["Choking Pollen"] = { ["duration"] = 4.5, ["color"] = { 0.0, 0.8, 0.4, 0.5 } },
    -- In Bangkorai: Werewolf
    ["Crushing Leap"] = { ["procRate"] = 1.0 / 12, ["maxProcs"] = 1 },
}
local _SIGNATURE_ABILITIES = {} -- [id] = {main = main ability id, name = ability name}
local _SIGNATURE_BUFFS = {}     -- [main id] = {name, duration}
local _SIGNATURE_PROCS = {}     -- [main id] = {name, procRate, maxProcs}

-- For mitigation measurement, id to player tooltip damage
local MEASURABLE_PLAYER_ABILITY_NAMES = {
    ["Bash"] = true,
    ["Light Attack (Bow)"] = true,
    ["Light Attack (Dual Wield)"] = true,
    ["Light Attack (Ice)"] = true,
    ["Light Attack (Inferno)"] = true,
    ["Light Attack (Lightning)"] = true,
    ["Light Attack (One Handed)"] = true,
    ["Light Attack (Restoration)"] = true,
    ["Light Attack (Two Handed)"] = true,
    ["Light Attack (Werewolf)"] = true,
}
local _MEASURABLE_PLAYER_ABILITIES = {} -- [ability id] = ability name

local DEAD_ICON_PATH = "/esoui/art/icons/ability_mage_065.dds"

local function IsRealAbility(abilityId)
    if not DoesAbilityExist(abilityId) then
        return false
    end

    local icon = _GetAbilityIconCached(abilityId) or ""
    if icon == DEAD_ICON_PATH then
        return false
    end

    return true
end

local function BuildAbilityNameMap()
    local nameMap = {}
    local numAbilities = 0
    local lastAbilityId = 0
    local lastAbilityName = ""
    for abilityId = 1, 400000 do
        if IsRealAbility(abilityId) then
            local abilityName = GetAbilityName(abilityId, nil)
            local idList = nameMap[abilityName] or {}
            idList[#idList + 1] = abilityId
            nameMap[abilityName] = idList
            numAbilities = numAbilities + 1
            lastAbilityId = abilityId
            lastAbilityName = abilityName
        end
    end
    if _debugLog then
        _LogDebug(string.format("found %d abilities and %d names , last ability is %d %s",
            numAbilities, _CountTable(nameMap), lastAbilityId, lastAbilityName))
    end
    return nameMap
end

-- Find the main ability id we can use for showing a signature ability on UI
-- Need to be usable for tooltips
local function FindMainAbilityId(abilityIdList)
    -- Search from the back for the final/proc version, such as Crystal Fragments
    for index = #abilityIdList, 1, -1 do
        local abilityId = abilityIdList[index]
        local descr = GetAbilityDescription(abilityId, nil, "player")
        -- Reject empty text and templated text such as "... AB_MAGIC_DAMAGE ..."
        if descr ~= "" and not descr:find(" AB_", 1, true) then
            return abilityId
        end
    end
    return abilityIdList[1]
end

local function RebuildAbilityMaps()
    local nameToIdList = BuildAbilityNameMap()

    _ClearTable(_HIDDEN_ABILITIES)
    for abilityName in pairs(HIDDEN_ABILITY_NAMES) do
        local idList = nameToIdList[abilityName] or {}
        if #idList == 0 then
            _LogError(string.format("missing hidden ability: %s", abilityName))
        end
        for _, abilityId in ipairs(idList) do
            _HIDDEN_ABILITIES[abilityId] = abilityName
        end
    end
    if _debugLog then
        _LogDebug(string.format("rebuilt hidden ability map: %d",
            _CountTable(_HIDDEN_ABILITIES)))
    end

    _ClearTable(_TRACKED_DOT_ABILITIES)
    for abilityName in pairs(TRACKED_DOT_ABILITY_NAMES) do
        local idList = nameToIdList[abilityName] or {}
        if #idList == 0 then
            _LogError(string.format("missing DoT ability: %s", abilityName))
        end
        for _, abilityId in ipairs(idList) do
            _TRACKED_DOT_ABILITIES[abilityId] = abilityName
        end
    end
    if _debugLog then
        _LogDebug(string.format("rebuilt DoT ability map: %d",
            _CountTable(_TRACKED_DOT_ABILITIES)))
    end

    _ClearTable(_SIGNATURE_ABILITIES)
    _ClearTable(_SIGNATURE_BUFFS)
    _ClearTable(_SIGNATURE_PROCS)
    for abilityName, buffOrProc in pairs(SIGNATURE_ABILITY_NAMES) do
        local idList = nameToIdList[abilityName] or {}
        if #idList == 0 then
            _LogError(string.format("missing signature ability: %s", abilityName))
        end
        local mainId = FindMainAbilityId(idList)
        for _, abilityId in ipairs(idList) do
            _SIGNATURE_ABILITIES[abilityId] = {
                ["main"] = mainId,
                ["name"] = abilityName,
            }
        end
        if type(buffOrProc) == "table" then
            local entry = _CopyTable(buffOrProc)
            entry.name = abilityName
            if entry.duration then
                _SIGNATURE_BUFFS[mainId] = entry
            else
                _SIGNATURE_PROCS[mainId] = entry
            end
        end
    end
    if _debugLog then
        _LogDebug(string.format("rebuilt signature ability map: %d",
            _CountTable(_SIGNATURE_ABILITIES)))
        _LogDebug(string.format("rebuilt signature ability buff map: %d",
            _CountTable(_SIGNATURE_BUFFS)))
        _LogDebug(string.format("rebuilt signature ability proc map: %d",
            _CountTable(_SIGNATURE_PROCS)))
    end

    _ClearTable(_MEASURABLE_PLAYER_ABILITIES)
    for abilityName in pairs(MEASURABLE_PLAYER_ABILITY_NAMES) do
        local idList = nameToIdList[abilityName] or {}
        if #idList == 0 then
            _LogError(string.format("missing measurable player ability: %s", abilityName))
        end
        for _, abilityId in ipairs(idList) do
            if GetAbilityDescription(abilityId, nil, "player") ~= "" then
                _MEASURABLE_PLAYER_ABILITIES[abilityId] = abilityName
            end
        end
    end
    if _debugLog then
        _LogDebug(string.format("rebuilt measurable player ability map: %d",
            _CountTable(_MEASURABLE_PLAYER_ABILITIES)))
    end
end

-------------------------------------------------------------------------------
-- Public functions
-------------------------------------------------------------------------------

_Base.HIDDEN_ABILITIES = _HIDDEN_ABILITIES
_Base.TRACKED_DOT_ABILITIES = _TRACKED_DOT_ABILITIES
_Base.SIGNATURE_ABILITIES = _SIGNATURE_ABILITIES
_Base.SIGNATURE_BUFFS = _SIGNATURE_BUFFS
_Base.SIGNATURE_PROCS = _SIGNATURE_PROCS
_Base.MEASURABLE_PLAYER_ABILITIES = _MEASURABLE_PLAYER_ABILITIES

function _Base.Initialize(savedVars, debug)
    _debugLog = debug

    local serverName = GetWorldName()
    savedVars.base = savedVars.base or {}
    savedVars.base[serverName] = {}
    local db = savedVars.base[serverName]

    if _debugLog then
        db.HIDDEN_ABILITIES = _HIDDEN_ABILITIES
        db.TRACKED_DOT_ABILITIES = _TRACKED_DOT_ABILITIES
        db.SIGNATURE_ABILITIES = _SIGNATURE_ABILITIES
        db.SIGNATURE_BUFFS = _SIGNATURE_BUFFS
        db.SIGNATURE_PROCS = _SIGNATURE_PROCS
        db.MEASURABLE_PLAYER_ABILITIES = _MEASURABLE_PLAYER_ABILITIES
    end

    RebuildAbilityMaps()
end

function _Base.Enable()
end

function _Base.Disable()
end

function _Base.UpdateParameters(debug)
    _debugLog = debug
end

function _Base.RebuildDB()
    RebuildAbilityMaps()
end
