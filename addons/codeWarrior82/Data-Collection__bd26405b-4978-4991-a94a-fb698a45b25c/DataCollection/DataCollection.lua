--[[
/dc start       Start recording
/dc stop        Stop and save recording
/dc sections    List saved recordings and parts
/dc delete      Delete all recordings
]]

local DataCollection = {}
DataCollection.name = "DataCollection"
local appName = "DataCollection"
DataCollection.active = false

DataCollection.segments = {}
DataCollection.currentSegment = nil
DataCollection.nextSectionNumber = 1

-- ESO SavedVariables persistence
DataCollection.savedVariables = nil

local function SavePersistentData()
    local savedData = DataCollection.savedVariables
    if not savedData then return end

    savedData.segments = DataCollection.segments or {}
    savedData.nextSectionNumber = DataCollection.nextSectionNumber or 1
    savedData.currentSegment = DataCollection.currentSegment
end

-- Final snapshot before ESO writes the SavedVariables file (including /reloadui).
local function OnPlayerDeactivated()
    SavePersistentData()
end

local MAX_SECTIONS = 20
local MAX_UNIQUE_IDS_PER_PART = 80

-- /dc vka mode: larger parts, plus a hard cap on lines so a part never gets too long to read on screen.
local MAX_UNIQUE_IDS_PER_PART_VKA = 100
local MAX_EVENT_LINES_PER_PART_VKA = 500

-- "normal" for /dc start, "vka" for /dc vka, "vse" for /dc vse.
local recordingMode = "normal"

-- /dc vka watch list: in vka mode ONLY events matching this list are recorded.
-- An event matches if its ability ID is in `ids`, OR its abilityName / effectName / sourceName /
-- targetName / unitName equals OR CONTAINS an entry in `names` (not case sensitive).
local VKA_WATCHLIST = {
    ids = {
        [134196] = true,
        [134197] = true,
        [132473] = true,
        [132468] = true,
        [133936] = true,
        [132513] = true,
        [133510] = true,
        [133515] = true,
        [133045] = true,
        [133513] = true,
        [133546] = true,
        [136559] = true,
        [136381] = true,
        [140606] = true,
        [132571] = true,
        [136961] = true,
        [133808] = true,
        [133756] = true,
        [134023] = true,
        [133913] = true,
        [135991] = true,
        [140230] = true,
        [133685] = true,
        [140231] = true,
        [140941] = true,
        [134880] = true,
        [136965] = true,
        [136953] = true,
        [140294] = true,
        [133334] = true,
        [136482] = true,
        [136548] = true,
        [133294] = true,
        [141615] = true,
        [140183] = true,
        [140184] = true,
        [140185] = true,
        [136622] = true,
        [133428] = true,
        [140944] = true,
        [132927] = true,
    },
    names = {
        ["Crashing Wave"] = true,
        ["Sanguine Prison"] = true,
        ["Exploding Spear"] = true,
        ["Toxic Tide"] = true,
        ["Fiery Grip"] = true,
        ["Sundering Strike"] = true,
        ["Shatter"] = true,
        ["Hailstone"] = true,
        ["Totem"] = true,
        ["Lightning Strike"] = true,
        ["Gargoyle"] = true,
        ["Slam"] = true,
        ["Gust"] = true,
        ["Meteor"] = true,
        ["Sundered"] = true,
        ["Sanguine"] = true,
        ["Leap"] = true,
        ["Uppercut"] = true,
        ["Yandir's Fire Shaman"] = true,
        ["Frigid Fog"] = true,
        ["Thunderous Bash"] = true,
        ["Meteors"] = true,
        ["Shocking Harpoon"] = true,
        ["Sharpened Conduit"] = true,
        ["Storm Twin"] = true,
        ["Vrolsworn Conjurer"] = true,
        ["Vrolsworn Fire Shaman"] = true,
        ["Quick Strike"] = true,
        ["Portal"] = true,
        ["Summon"] = true,
        ["Summoning"] = true,
        ["Toppling Blow"] = true,
        ["Heavy Strike"] = true,
        ["Shield Bash"] = true,
        ["Javelin"] = true,
        ["Tempest"] = true,
        ["Apothecary Healing"] = true,
        ["Claw"] = true,
        ["Conduit"] = true,
        ["Cross Swipe"] = true,
        ["Blood Spear"] = true,
        ["Instability"] = true,
        ["Grievous Pulse"] = true,
        ["Proximity Lightning"] = true,
        ["Blood Cleave"] = true,
        ["Blood Step"] = true,
        ["Vampiric Grip"] = true,
        ["Sanguine Grasp"] = true,
        ["Frenzied Cleave"] = true,
        ["Blood Fountain"] = true,
        ["Blood Counter"] = true,
        ["Ichor Eruption"] = true,
        ["Ichor Timer"] = true,
        ["Pool of Ichor"] = true,
        ["Corrupted Ichor"] = true,
        ["Crimson Prison"] = true,
        ["Lightning Conduit"] = true,
        ["Lieutenant Njordal"] = true,
        ["Bitter Knight"] = true,
        ["Blood Knight"] = true,
        ["Crimson Knight"] = true,
        ["Torturer"] = true,
        ["Incorporeal Fiend"] = true,
        ["Call Lightning"] = true,
        ["Unstable Energy"] = true,
        ["Open the doors"] = true,
        ["Cowardice"] = true,
        ["Banishment"] = true,
    },
}

-- /dc vse watch list: ability IDs and ability/effect-name fragments from abilityIdsSanitysEdge.txt.
-- Name matching is case-insensitive and checks ONLY ability names and effect names.
local VSE_WATCHLIST = {
    ids = {
        [139581] = true,
        [162783] = true,
        [165972] = true,
        [183778] = true,
        [183784] = true,
        [186000] = true,
        [186685] = true,
        [186898] = true,
        [186969] = true,
        [187090] = true,
        [187091] = true,
        [187118] = true,
        [187427] = true,
        [187540] = true,
        [192651] = true,
        [199179] = true,
        [183660] = true,
        [188188] = true,
        [183768] = true,
        [185392] = true,
        [185403] = true,
        [183790] = true,
        [183783] = true,
        [192304] = true,
        [191049] = true,
        [188065] = true,
        [199254] = true,
        [185406] = true,
        [190538] = true,
        [192303] = true,
        [184823] = true,
        [199131] = true,
        [183803] = true,
        [183804] = true,
        [184540] = true,
        [184633] = true,
        [185071] = true,
        [184041] = true,
        [184802] = true,
        [184999] = true,
        [185002] = true,
        [185000] = true,
        [191133] = true,
        [191139] = true,
        [191134] = true,
        [200544] = true,
        [200558] = true,
        [200559] = true,
        [183598] = true,
        [198510] = true,
        [183599] = true,
        [186884] = true,
        [183858] = true,
        [183898] = true,
        [183911] = true,
        [183913] = true,
        [184033] = true,
        [184028] = true,
        [184036] = true,
        [184032] = true,
        [184029] = true,
        [184030] = true,
        [183915] = true,
        [183917] = true,
        [183885] = true,
        [184063] = true,
        [184068] = true,
        [184066] = true,
        [184067] = true,
        [199235] = true,
        [183640] = true,
        [184983] = true,
        [184984] = true,
        [198176] = true,
        [198177] = true,
        [198178] = true,
        [186937] = true,
        [184275] = true,
        [187002] = true,
        [199132] = true,
        [186948] = true,
        [186953] = true,
        [186952] = true,
        [198613] = true,
        [198619] = true,
        [186960] = true,
        [199119] = true,
        [186995] = true,
        [185041] = true,
        [185038] = true,
        [185039] = true,
        [187059] = true,
        [199344] = true,
        [199346] = true,
        [187246] = true,
        [187248] = true,
        [185117] = true,
        [185123] = true,
        [185171] = true,
        [185251] = true,
        [184707] = true,
        [184709] = true,
        [184710] = true,
        [184711] = true,
        [199644] = true,
        [189163] = true,
        [198759] = true,
        [189167] = true,
        [184621] = true,
        [186728] = true,
        [198482] = true,
        [198797] = true,
        [183855] = true,
        [188760] = true,
        [188766] = true,
        [188768] = true,
        [188769] = true,
        [187186] = true,
    },
    names = {
        { text = "Agony" },
        { text = "Vanton's Clarity" },
        { text = "Deflect" },
        { text = "Hemorrhage" },
        { text = "Armor Shred" },
        { text = "Coruscating" },
        { text = "Blizzard" },
        { text = "Circle of Immolation" },
        { text = "Fiery Consumption" },
        { text = "Simulacrum" },
        { text = "Explosion" },
        -- These generic puzzle terms are intentionally limited to the encounter ability-ID range.
        { text = "Crystal", minId = 183000, maxId = 201000 },
        { text = "Astral", minId = 183000, maxId = 201000 },
        { text = "Overload", minId = 183000, maxId = 201000 },
        { text = "Attuned", minId = 183000, maxId = 201000 },
        { text = "Attun", minId = 183000, maxId = 201000 },
        { text = "Attunement", minId = 183000, maxId = 201000 },
        { text = "Split", minId = 183000, maxId = 201000 },
    },
}

local function MatchesVSEWatchlist(abilityId, ...)
    if abilityId and VSE_WATCHLIST.ids[abilityId] then return true end

    local numericId = tonumber(abilityId)
    for i = 1, select("#", ...) do
        local name = select(i, ...)
        if name and name ~= "" then
            local lowered = tostring(name):lower()
            for _, entry in ipairs(VSE_WATCHLIST.names) do
                local idInRange = not entry.minId
                    or (numericId and numericId >= entry.minId and numericId <= entry.maxId)
                if idInRange and lowered:find(entry.text:lower(), 1, true) then
                    return true
                end
            end
        end
    end
    return false
end

-- Player skill / buff / effect blacklist (kept in file, unreferenced during recording).
local DataCollectionPlayerAbilityBlacklist = {
    names = {
	
--[[
TO ADD:
Sacred Ground
Overflowing Altar
Blue Betty
Harvest
Born From Shadow
]]
	
        -- Effects / Buffs / Status Effects
        ["Minor Heroism"] = true,
        ["Major Heroism"] = true,
        ["Major Resolve"] = true,
        ["Minor Resolve"] = true,
        ["Major Courage"] = true,
        ["Minor Courage"] = true,
        ["Major Force"] = true,
        ["Minor Force"] = true,
        ["Major Brutality"] = true,
        ["Minor Brutality"] = true,
        ["Major Sorcery"] = true,
        ["Minor Sorcery"] = true,
        ["Major Savagery"] = true,
        ["Minor Savagery"] = true,
        ["Major Prophecy"] = true,
        ["Minor Prophecy"] = true,
        ["Major Expedition"] = true,
        ["Minor Expedition"] = true,
        ["Major Protection"] = true,
        ["Minor Protection"] = true,
        ["Major Berserk"] = true,
        ["Minor Berserk"] = true,
        ["Major Breach"] = true,
        ["Minor Breach"] = true,
        ["Major Fracture"] = true,
        ["Minor Fracture"] = true,
        ["Major Vulnerability"] = true,
        ["Minor Vulnerability"] = true,
        ["Major Maim"] = true,
        ["Minor Maim"] = true,
        ["Major Defile"] = true,
        ["Minor Defile"] = true,
        ["Major Cowardice"] = true,
        ["Minor Cowardice"] = true,
        ["Major Endurance"] = true,
        ["Minor Endurance"] = true,
        ["Major Fortitude"] = true,
        ["Minor Fortitude"] = true,
        ["Major Intellect"] = true,
        ["Minor Intellect"] = true,
        ["Major Evasion"] = true,
        ["Minor Evasion"] = true,
        ["Major Aegis"] = true,
        ["Minor Aegis"] = true,
        ["Major Slayer"] = true,
        ["Minor Slayer"] = true,
        ["Major Vitality"] = true,
        ["Minor Vitality"] = true,
        ["Major Mending"] = true,
        ["Minor Mending"] = true,
        ["Major Brittle"] = true,
        ["Minor Brittle"] = true,
        ["Major Empower"] = true,
        ["Minor Empower"] = true,
        ["Off Balance"] = true,
        ["Concussed"] = true,
        ["Burning"] = true,
        ["Chilled"] = true,
        ["Poisoned"] = true,
        ["Diseased"] = true,
        ["Hemorrhaging"] = true,
        ["Sundered"] = true,
        ["Overcharged"] = true,
        -- Dragonknight Class Abilities
        ["Dragonknight Standard"] = true,
        ["Shifting Standard"] = true,
        ["Standard Of Might"] = true,
        ["Dragonknight Banner"] = true,
        ["Flame Lash"] = true,
        ["Lava Whip"] = true,
        ["Molten Whip"] = true,
        ["Burning Embers"] = true,
        ["Searing Strike"] = true,
        ["Venomous Claw"] = true,
        ["Noxious Breath"] = true,
        ["Engulfing Flames"] = true,
        ["Fiery Breath"] = true,
        ["Burning Breath"] = true,
        ["Flame Breath"] = true,
        ["Flame Rune"] = true,
        ["Fiery Grip"] = true,
        ["Unrelenting Grip"] = true,
        ["Chains Of Devastation"] = true,
        ["Chains"] = true,
        ["Dark Talons"] = true,
        ["Burning Talons"] = true,
        ["Choking Talons"] = true,
        ["Stonefist"] = true,
        ["Stone Giant"] = true,
        ["Obsidian Shard"] = true,
        ["Obsidian Blast"] = true,
        ["Obsidian Shield"] = true,
        ["Igneous Shield"] = true,
        ["Fragmented Shield"] = true,
        ["Hardened Armor"] = true,
        ["Volatile Armor"] = true,
        ["Spiked Armor"] = true,
        ["Protective Plate"] = true,
        ["Green Dragon Blood"] = true,
        ["Coagulating Blood"] = true,
        ["Cauterize"] = true,
        ["Dragon Fire Scale"] = true,
        ["Reflective Scale"] = true,
        ["Volatile Scales"] = true,
        ["Dragon Leap"] = true,
        ["Take Flight"] = true,
        ["Ferocious Leap"] = true,
        ["Magma Armor"] = true,
        ["Corrosive Armor"] = true,
        ["Magma Shell"] = true,
        ["Battle Roar"] = true,
        ["Helping Hands"] = true,
        ["Eternal Mountain"] = true,
        ["Burning Heart"] = true,
        ["Combustion"] = true,
        ["World In Ruin"] = true,
        ["Battlefield Acrobat"] = true,
        ["Iron Skin"] = true,
        ["Scaled Armor"] = true,
        ["Burning Spellweave"] = true,
        ["Ardent Flame"] = true,
        ["Earthen Heart"] = true,
        ["Draconic Power"] = true,
        -- Nightblade Class Abilities
        ["Death Stroke"] = true,
        ["Incapacitating Strike"] = true,
        ["Soul Harvest"] = true,
        ["Impale"] = true,
        ["Executioner"] = true,
        ["Teleport Strike"] = true,
        ["Ambush"] = true,
        ["Lotus Fan"] = true,
        ["Veiled Strike"] = true,
        ["Surprise Attack"] = true,
        ["Concealed Weapon"] = true,
        ["Shadow Cloak"] = true,
        ["Dark Cloak"] = true,
        ["Shadowy Disguise"] = true,
        ["Refreshing Path"] = true,
        ["Path Of Darkness"] = true,
        ["Twisting Path"] = true,
        ["Shadow Image"] = true,
        ["Dark Shade"] = true,
        ["Aspect Of Terror"] = true,
        ["Mass Hysteria"] = true,
        ["Manifestation Of Terror"] = true,
        ["Blur"] = true,
        ["Mirage"] = true,
        ["Double Take"] = true,
        ["Mark Target"] = true,
        ["Piercing Mark"] = true,
        ["Focused Aim"] = true,
        ["Lethal Arrow"] = true,
        ["Poison Injection"] = true,
        ["Venom Arrow"] = true,
        ["Snipe"] = true,
        ["Dark Shades"] = true,
        ["Summon Shade"] = true,
        ["Summon Shadow"] = true,
        ["Soul Tether"] = true,
        ["Soul Shred"] = true,
        ["Soul Siphon"] = true,
        ["Strife"] = true,
        ["Swallow Soul"] = true,
        ["Funnel Health"] = true,
        ["Blood Craze"] = true,
        ["Bloodthirst"] = true,
        ["Sap Essence"] = true,
        ["Power Extraction"] = true,
        ["Drain Power"] = true,
        ["Debilitate"] = true,
        ["Crippling Grasp"] = true,
        ["Crippling Slash"] = true,
        ["Agony"] = true,
        ["Grim Focus"] = true,
        ["Relentless Focus"] = true,
        ["Merciless Resolve"] = true,
        ["Shadow Barrier"] = true,
        ["Catalyst"] = true,
        ["Hemorrhage"] = true,
        ["Master Assassin"] = true,
        ["Pressure Points"] = true,
        ["Siphoning Strikes"] = true,
        ["Leeching Strikes"] = true,
        ["Siphoning Attacks"] = true,
        ["Soul Siphoner"] = true,
        ["Transfer"] = true,
        ["Dark Vigor"] = true,
        -- Sorcerer Class Abilities
        ["Overload"] = true,
        ["Power Overload"] = true,
        ["Energy Overload"] = true,
        ["Lightning Form"] = true,
        ["Boundless Storm"] = true,
        ["Hurricane"] = true,
        ["Lightning Flood"] = true,
        ["Lightning Splash"] = true,
        ["Liquid Lightning"] = true,
        ["Blockade Of Storms"] = true,
        ["Thunderous Rage"] = true,
        ["Lightning Surge"] = true,
        ["Power Surge"] = true,
        ["Critical Surge"] = true,
        ["Ball Of Lightning"] = true,
        ["Streak"] = true,
        ["Bolt Escape"] = true,
        ["Hardened Ward"] = true,
        ["Conjured Ward"] = true,
        ["Empowered Ward"] = true,
        ["Daedric Curse"] = true,
        ["Haunting Curse"] = true,
        ["Daedric Prey"] = true,
        ["Crystal Shard"] = true,
        ["Crystal Fragments"] = true,
        ["Crystal Weapon"] = true,
        ["Crystal Blast"] = true,
        ["Endless Fury"] = true,
        ["Mages' Wrath"] = true,
        ["Summon Unstable Familiar"] = true,
        ["Unstable Clannfear"] = true,
        ["Summon Volatile Familiar"] = true,
        ["Summon Twilight"] = true,
        ["Twilight Matriarch"] = true,
        ["Twilight Tormentor"] = true,
        ["Summon Winged Twilight"] = true,
        ["Summon Storm Atronach"] = true,
        ["Greater Storm Atronach"] = true,
        ["Charged Atronach"] = true,
        ["Negate Magic"] = true,
        ["Absorption Field"] = true,
        ["Suppression Field"] = true,
        ["Rune Prison"] = true,
        ["Encase"] = true,
        ["Shattering Prison"] = true,
        ["Restraining Prison"] = true,
        ["Dark Exchange"] = true,
        ["Dark Conversion"] = true,
        ["Blood Magic"] = true,
        ["Expert Summoner"] = true,
        ["Power Stone"] = true,
        ["Capacitor"] = true,
        ["Rebate"] = true,
        ["Implosion"] = true,
        ["Energized"] = true,
        ["Daedric Protection"] = true,
        -- Templar Class Abilities
        ["Puncturing Strikes"] = true,
        ["Puncturing Sweep"] = true,
        ["Biting Jabs"] = true,
        ["Radiant Destruction"] = true,
        ["Radiant Oppression"] = true,
        ["Radiant Glory"] = true,
        ["Dark Flare"] = true,
        ["Solar Barrage"] = true,
        ["Solar Flare"] = true,
        ["Solar Disturbance"] = true,
        ["Reflective Light"] = true,
        ["Sun Fire"] = true,
        ["Backlash"] = true,
        ["Purifying Light"] = true,
        ["Power Of The Light"] = true,
        ["Eclipse"] = true,
        ["Total Dark"] = true,
        ["Living Dark"] = true,
        ["Unstable Core"] = true,
        ["Radiant Ward"] = true,
        ["Blazing Shield"] = true,
        ["Sun Shield"] = true,
        ["Radiant Shield"] = true,
        ["Spear Shards"] = true,
        ["Luminous Shards"] = true,
        ["Blazing Spear"] = true,
        ["Solar Prison"] = true,
        ["Nova"] = true,
        ["Cleansing Ritual"] = true,
        ["Ritual Of Retribution"] = true,
        ["Extended Ritual"] = true,
        ["Rune Focus"] = true,
        ["Channeled Focus"] = true,
        ["Restoring Focus"] = true,
        ["Honor The Dead"] = true,
        ["Rushed Ceremony"] = true,
        ["Breath Of Life"] = true,
        ["Healing Ritual"] = true,
        ["Lingering Ritual"] = true,
        ["Repentance"] = true,
        ["Restoring Aura"] = true,
        ["Radiant Aura"] = true,
        ["Focused Healing"] = true,
        ["Light Weaver"] = true,
        ["Master Ritualist"] = true,
        ["Illuminate"] = true,
        ["Balanced Warrior"] = true,
        ["Piercing Spear"] = true,
        ["Burning Light"] = true,
        ["Prism"] = true,
        -- Warden Class Abilities
        ["Wild Guardian"] = true,
        ["Eternal Guardian"] = true,
        ["Feral Guardian"] = true,
        ["Dive"] = true,
        ["Cutting Dive"] = true,
        ["Screaming Cliff Racer"] = true,
        ["Swarm"] = true,
        ["Fetcher Infection"] = true,
        ["Growing Swarm"] = true,
        ["Subterranean Assault"] = true,
        ["Deep Fissure"] = true,
        ["Scorch"] = true,
        ["Impaling Shards"] = true,
        ["Arctic Blast"] = true,
        ["Arctic Wind"] = true,
        ["Polar Wind"] = true,
        ["Frost Cloak"] = true,
        ["Expansive Frost Cloak"] = true,
        ["Ice Fortress"] = true,
        ["Crystallized Shield"] = true,
        ["Crystallized Slab"] = true,
        ["Shimmering Shield"] = true,
        ["Frozen Gate"] = true,
        ["Frozen Retreat"] = true,
        ["Frozen Device"] = true,
        ["Gripping Shards"] = true,
        ["Sleet Storm"] = true,
        ["Northern Storm"] = true,
        ["Permafrost"] = true,
        ["Healing Seed"] = true,
        ["Corrupting Pollen"] = true,
        ["Budding Seeds"] = true,
        ["Enchanted Growth"] = true,
        ["Soothing Spores"] = true,
        ["Fungal Growth"] = true,
        ["Living Trellis"] = true,
        ["Lotus Blossom"] = true,
        ["Lotus Flower"] = true,
        ["Secluded Grove"] = true,
        ["Healing Thicket"] = true,
        ["Enchanted Forest"] = true,
        ["Maturation"] = true,
        ["Emerald Moss"] = true,
        ["Accelerated Growth"] = true,
        ["Flourish"] = true,
        ["Glacial Presence"] = true,
        ["Piercing Cold"] = true,
        ["Advanced Species"] = true,
        ["Bond With Nature"] = true,
        -- Necromancer Class Abilities
        ["Blastbones"] = true,
        ["Blighted Blastbones"] = true,
        ["Stalking Blastbones"] = true,
        ["Skeletal Mage"] = true,
        ["Skeletal Archer"] = true,
        ["Skeletal Arcanist"] = true,
        ["Spirit Mender"] = true,
        ["Spirit Guardian"] = true,
        ["Intensive Mender"] = true,
        ["Renewing Animation"] = true,
        ["Animate Blastbones"] = true,
        ["Reanimate"] = true,
        ["Boneyard"] = true,
        ["Avid Boneyard"] = true,
        ["Unnerving Boneyard"] = true,
        ["Venom Skull"] = true,
        ["Ricochet Skull"] = true,
        ["Flame Skull"] = true,
        ["Bone Armor"] = true,
        ["Beckoning Armor"] = true,
        ["Expunge"] = true,
        ["Expunge And Modify"] = true,
        ["Purge The Wicked"] = true,
        ["Necrotic Potency"] = true,
        ["Mystic Siphon"] = true,
        ["Detonating Siphon"] = true,
        ["Shocking Siphon"] = true,
        ["Soul Trap"] = true,
        ["Soul Splitting Trap"] = true,
        ["Consuming Trap"] = true,
        ["Death Scythe"] = true,
        ["Hungry Scythe"] = true,
        ["Ruinous Scythe"] = true,
        ["Bone Goliath Transformation"] = true,
        ["Pummeling Goliath"] = true,
        ["Ravenous Goliath"] = true,
        ["Pestilent Colossus"] = true,
        ["Glacial Colossus"] = true,
        ["Frozen Colossus"] = true,
        ["Dismember"] = true,
        ["Corpse Consumption"] = true,
        ["Last Gasp"] = true,
        ["Reusable Parts"] = true,
        ["Death Knell"] = true,
        ["Rapid Rot"] = true,
        ["Curative Curse"] = true,
        ["Undead Confederate"] = true,
        -- Arcanist Class Abilities
        ["Runic Jolt"] = true,
        ["Runic Sunder"] = true,
        ["Runic Embrace"] = true,
        ["Fatecarver"] = true,
        ["Exhausting Fatecarver"] = true,
        ["Pragmatic Fatecarver"] = true,
        ["Rune Blades"] = true,
        ["Writhing Runeblades"] = true,
        ["Escalating Runeblades"] = true,
        ["Inspired Scholarship"] = true,
        ["Recuperative Treatise"] = true,
        ["Evolving Runemeld"] = true,
        ["Runemeld"] = true,
        ["Runeguard Of Still Waters"] = true,
        ["Runeguard Of Freedom"] = true,
        ["Runeguard Of The Stone"] = true,
        ["Rune Of Displacement"] = true,
        ["Rune Of Uncanny Adoration"] = true,
        ["Rune Of Eldritch Horror"] = true,
        ["The Unblinking Eye"] = true,
        ["The Languid Eye"] = true,
        ["Cruxweaver Armor"] = true,
        ["Fatewoven Armor"] = true,
        ["Unbreakable Fate"] = true,
        ["Runic Protection"] = true,
        -- Two-Handed Weapon Abilities
        ["Uppercut"] = true,
        ["Wrecking Blow"] = true,
        ["Dizzying Swing"] = true,
        ["Carve"] = true,
        ["Brawler"] = true,
        ["Cleave"] = true,
        ["Reverse Slash"] = true,
        ["Reverse Slice"] = true,
        ["Rally"] = true,
        ["Momentum"] = true,
        ["Forward Momentum"] = true,
        ["Critical Rush"] = true,
        ["Stampede"] = true,
        ["Berserker Strike"] = true,
        ["Onslaught"] = true,
        -- Dual Wield Weapon Abilities
        ["Twin Slashes"] = true,
        ["Rending Slashes"] = true,
        ["Whirlwind"] = true,
        ["Steel Tornado"] = true,
        ["Rapid Strikes"] = true,
        ["Flurry"] = true,
        ["Rapid Assault"] = true,
        ["Hidden Blade"] = true,
        ["Shrouded Daggers"] = true,
        ["Flying Blade"] = true,
        ["Blade Cloak"] = true,
        ["Deadly Cloak"] = true,
        ["Quick Cloak"] = true,
        -- Bow Weapon Abilities
        ["Poisoned Weapon"] = true,
        ["Volley"] = true,
        ["Arrow Barrage"] = true,
        ["Endless Hail"] = true,
        ["Scatter Shot"] = true,
        ["Draining Shot"] = true,
        ["Magnum Shot"] = true,
        ["Bombard"] = true,
        ["Arrow Spray"] = true,
        ["Acid Spray"] = true,
        -- Destruction Staff Weapon Abilities
        ["Wall Of Elements"] = true,
        ["Wall Of Fire"] = true,
        ["Wall Of Frost"] = true,
        ["Wall Of Storms"] = true,
        ["Elemental Blockade"] = true,
        ["Elemental Ring"] = true,
        ["Pulsar"] = true,
        ["Impulse"] = true,
        ["Elemental Rage"] = true,
        ["Eye Of The Storm"] = true,
        ["Ice Comet"] = true,
        ["Fire Storm"] = true,
        ["Force Pulse"] = true,
        ["Crushing Shock"] = true,
        ["Frost Reach"] = true,
        ["Fire Reach"] = true,
        ["Shock Reach"] = true,
        ["Weakness To Elements"] = true,
        ["Elemental Drain"] = true,
        ["Elemental Susceptibility"] = true,
        ["Elemental Weakness"] = true,
        ["Destructive Touch"] = true,
        ["Destructive Clench"] = true,
        ["Destructive Reach"] = true,
        ["Destructive Staff"] = true,
        ["Destructive Force"] = true,
        ["Destructive Rage"] = true,
        -- Restoration Staff Weapon Abilities
        ["Grand Healing"] = true,
        ["Healing Springs"] = true,
        ["Radiating Regeneration"] = true,
        ["Regeneration"] = true,
        ["Mutagen"] = true,
        ["Radiant Regeneration"] = true,
        ["Blessing Of Protection"] = true,
        ["Combat Prayer"] = true,
        ["Blessing Of Restoration"] = true,
        ["Steadfast Ward"] = true,
        ["Ward Ally"] = true,
        ["Healing Ward"] = true,
        ["Force Siphon"] = true,
        ["Quick Siphon"] = true,
        -- One Hand And Shield Weapon Abilities
        ["Shielded Assault"] = true,
        ["Power Bash"] = true,
        ["Puncture"] = true,
        ["Pierce Armor"] = true,
        ["Ransack"] = true,
        ["Heroic Slash"] = true,
        ["Low Slash"] = true,
        ["Deep Slash"] = true,
        ["Power Slam"] = true,
        ["Reverberating Bash"] = true,
        ["Shield Charge"] = true,
        ["Shield Bash"] = true,
        -- Fighters Guild
        ["Dawnbreaker"] = true,
        ["Flawless Dawnbreaker"] = true,
        ["Dawnbreaker Of Smiting"] = true,
        ["Caltrops"] = true,
        ["Razor Caltrops"] = true,
        -- Mages Guild
        ["Meteor"] = true,
        ["Shooting Star"] = true,
        ["Entropy"] = true,
        ["Degeneration"] = true,
        ["Structured Entropy"] = true,
        ["Fire Rune"] = true,
        ["Volcanic Rune"] = true,
        ["Scalding Rune"] = true,
        ["Magelight"] = true,
        ["Inner Light"] = true,
        ["Radiant Magelight"] = true,
        -- Psijic Order
        ["Time Stop"] = true,
        ["Borrowed Time"] = true,
        ["Time Freeze"] = true,
        ["Accelerate"] = true,
        ["Channeled Acceleration"] = true,
        ["Race Against Time"] = true,
        ["Mend Wounds"] = true,
        ["Symbiosis"] = true,
        ["Undo"] = true,
        ["Precognition"] = true,
        ["Temporal Guard"] = true,
        -- Vampire
        ["Blood Frenzy"] = true,
        ["Sated Fury"] = true,
        ["Simmering Frenzy"] = true,
        ["Eviscerate"] = true,
        ["Arterial Burst"] = true,
        ["Blood For Blood"] = true,
        ["Blood Mist"] = true,
        ["Swarming Scion"] = true,
        ["Blood Scion"] = true,
        ["Vampiric Drain"] = true,
        ["Drain Vigor"] = true,
        ["Invigorating Drain"] = true,
        ["Hypnosis"] = true,
        ["Mesmerize"] = true,
        ["Stupefy"] = true,
        ["Mist Form"] = true,
        ["Elusive Mist"] = true,
        ["Devouring Swarm"] = true,
        ["Bat Swarm"] = true,
        ["Clouding Swarm"] = true,
        -- Werewolf
        ["Werewolf Transformation"] = true,
        ["Pack Leader"] = true,
        ["Werewolf Berserker"] = true,
        ["Pounce"] = true,
        ["Brutal Pounce"] = true,
        ["Feral Pounce"] = true,
        ["Howl"] = true,
        ["Howl Of Agony"] = true,
        ["Howl Of Despair"] = true,
        ["Claws Of Anguish"] = true,
        ["Claws Of Life"] = true,
        ["Infectious Claws"] = true,
        ["Piercing Howl"] = true,
        ["Roar"] = true,
        ["Ferocious Roar"] = true,
        ["Rousing Roar"] = true,
        ["Savage Strength"] = true,
        ["Blood Rage"] = true,
        ["Devour"] = true,
        ["Call Of The Pack"] = true,
        -- World / Class Passives and Skill Lines
        ["Assassination"] = true,
        ["Storm Calling"] = true,
        ["Dark Magic"] = true,
        ["Daedric Summoning"] = true,
        ["Aedric Spear"] = true,
        ["Restoring Light"] = true,
        ["Animal Companions"] = true,
        ["Green Balance"] = true,
        ["Grave Lord"] = true,
        ["Bone Tyrant"] = true,
        ["Living Death"] = true,
        ["Herald Of The Tome"] = true,
        ["Soldier Of Apocrypha"] = true,
        ["Curative Runeforms"] = true,
        ["The Imperfect Ring"] = true,
        ["Weapon Skills"] = true,
        ["Restoration Staff"] = true,
        ["Light Armor"] = true,
        ["Mages Guild"] = true,
        ["Psijic Order"] = true,
        ["Vampire"] = true,
        ["Werewolf"] = true,
        ["Heavy Armor"] = true,
        ["One Hand And Shield"] = true,
        ["Two Handed"] = true,
        ["Dual Wield"] = true,
        ["Bow"] = true,
        ["Destruction Staff"] = true,
        ["Scribing"] = true,
        ["Wield Soul"] = true,
        ["Shield Throw"] = true,
        ["Elemental Explosion"] = true,
        ["Torchbearer"] = true,
        ["Traveling Knife"] = true,
        ["Trample"] = true,
        ["Banner Bearer"] = true,
        ["Soul Burst"] = true,
        ["Vault"] = true,
        ["Warding Contingency"] = true,
        -- Armor / Support / Alliance / Utility
        ["Teleporting Strike"] = true,
        ["Sparks"] = true,
        ["Annulment"] = true,
        ["Dampen Magic"] = true,
        ["Harness Magicka"] = true,
        ["Proximity Detonation"] = true,
        ["Vicious Death"] = true,
        ["Purge"] = true,
        ["Efficient Purge"] = true,
        ["Cleanse"] = true,
        ["Rapid Maneuver"] = true,
        ["Retreating Maneuver"] = true,
        ["Charging Maneuver"] = true,
        ["Guard"] = true,
        ["Stalwart Guard"] = true,
        ["Mystic Guard"] = true,
        ["Siege Shield"] = true,
        ["Magicka Detonation"] = true,
        ["Soul Assault"] = true,
        ["Soul Strike"] = true,
        ["Barrier"] = true,
        ["Replenishing Barrier"] = true,
        ["Reviving Barrier"] = true,
        ["War Horn"] = true,
        ["Aggressive Horn"] = true,
        ["Sturdy Horn"] = true,
        ["Echoing Vigor"] = true,
        ["Resolving Vigor"] = true,
        ["Refreshing Vigor"] = true,
        ["Vigor"] = true,
        ["Rallying Cry"] = true,
        ["Balance"] = true,
        ["Equilibrium"] = true,
        ["Spell Symmetry"] = true,
        ["Unstoppable"] = true,
        ["Unstoppable Brute"] = true,
        ["Immovable"] = true,
        ["Immovable Brute"] = true,
        ["Shield Wall"] = true,
        ["Shield Discipline"] = true,
        ["Spell Wall"] = true,
        ["Shocking Banner"] = true,
        ["Fate Sealer"] = true,
        ["Volendrung"] = true,
        ["Ayleid Well"] = true,
        -- Other / Unclassified Names — Review These
        ["Mountain's Blessing"] = true,
        ["Killer's Blade"] = true,
        ["Fear"] = true,
        ["Reaper's Mark"] = true,
        ["Nightblade's Resolve"] = true,
        ["Assassin's Blade"] = true,
        ["Sorcerer"] = true,
        ["Mage's Fury"] = true,
        ["Templar"] = true,
        ["Dawn's Wrath"] = true,
        ["Vampire's Bane"] = true,
        ["Warden"] = true,
        ["Winter's Embrace"] = true,
        ["Winter's Revenge"] = true,
        ["Nature's Embrace"] = true,
        ["Nature's Grasp"] = true,
        ["Nature's Gift"] = true,
        ["Necromancer"] = true,
        ["Summoner's Armor"] = true,
        ["Grave Lord's Sacrifice"] = true,
        ["Arcanist"] = true,
        ["Runic Defense"] = true,
        ["The Tide King's Gaze"] = true,
        ["Siphon"] = true,
        ["Restoration Staff Expert"] = true,
        ["Anti-cavalry Caltrops"] = true,
        ["Frost Rune"] = true,
        ["Rune"] = true,
        ["Hircine's Bounty"] = true,
        ["Hircine's Fortitude"] = true,
        ["Hircine's Rage"] = true,
        ["Ulfsild's Contingency"] = true,
        ["Mender's Bond"] = true,
        -- Additional names requested (alphabetical)
        ["Arcane Engine Guardian"] = true,
        ["Backstabber"] = true,
        ["Bannerman"] = true,
        ["Bash"] = true,
        ["Battle Rush"] = true,
        ["Berserker"] = true,
        ["Bewitched Sugar Skulls"] = true,
        ["Bone Surge"] = true,
        ["Bonus DMG"] = true,
        ["Boon: The Thief"] = true,
        ["Boon: The Warrior"] = true,
        ["Boon:The Thief"] = true,
        ["Boon:The Warrior"] = true,
        ["Bound Armaments"] = true,
        ["Break Free"] = true,
        ["Calculated Defence"] = true,
        ["Charged Lightning Cooldown"] = true,
        ["Charging Banner"] = true,
        ["Conduit"] = true,
        ["Crowd Control Immunity"] = true,
        ["Crystal Weaver"] = true,
        ["Defensive Banner"] = true,
        ["Dodge Fatigue"] = true,
        ["Energy Orb"] = true,
        ["Enlivening Overflow"] = true,
        ["Exploitation"] = true,
        ["Eye Scream"] = true,
        ["Feeding Frenzy"] = true,
        ["Firmness"] = true,
        ["Flexability"] = true,
        ["Font of Power"] = true,
        ["Fulminating Rune"] = true,
        ["Gallop"] = true,
        ["Grand Rejuvenation"] = true,
        ["Grave Robber"] = true,
        ["Healing Combustion"] = true,
        ["Heavy Attack"] = true,
        ["Heavy Attack Damage Bonus"] = true,
        ["Heavy Weapons"] = true,
        ["Hurricane Bonus Damage Stacks"] = true,
        ["Hurricane Bonus Radius Stacks"] = true,
        ["Immobilize Immunity"] = true,
        ["Inner Beast"] = true,
        ["Inner Rage"] = true,
        ["Jewels of Misrule"] = true,
        ["Lava Foot Soup & Saltrice"] = true,
        ["Light Attack (Energy Overload)"] = true,
        ["Lucent Echoes"] = true,
        ["Lycanthropy"] = true,
        ["Magical Banner"] = true,
        ["Medium Armor Evasion"] = true,
        ["Merciless Charge"] = true,
        ["Minor Magickasteal"] = true,
        ["Minor Toughness"] = true,
        ["Monolith 1 Recast Remover"] = true,
        ["Monolith 2 Recast Remover"] = true,
        ["Monolith 3 Recast Remover"] = true,
        ["Monolith Linker 1"] = true,
        ["Monolith Linker 2"] = true,
        ["Monolith Linker 3"] = true,
        ["Newlife Food: Reg S, Max S, So"] = true,
        ["Off Balance Immunity"] = true,
        ["Off-Balance"] = true,
        ["Ozezan's Plating"] = true,
        ["Pearlescent Ward"] = true,
        ["Pearls of Ehlnofey"] = true,
        ["Player Pet Threat"] = true,
        ["Powerful Assault"] = true,
        ["Practiced Incantation"] = true,
        ["Purify"] = true,
        ["Radiate"] = true,
        ["Recently Revived"] = true,
        ["Revive (Death Dialog)"] = true,
        ["Revive(Death Dialog)"] = true,
        ["Reviving Barrier Heal"] = true,
        ["Roaring Opportunist Cooldown"] = true,
        ["Robust Engine Guardian"] = true,
        ["Roll Dodge"] = true,
        ["Roll Dodge Back"] = true,
        ["Rune of Displacement"] = true,
        ["Runebreak"] = true,
        ["scaling off of the higher of your Weapon and SpellDamage"] = true,
        ["Spell Power Cure"] = true,
        ["Summon Charged Atronach"] = true,
        ["Synergy Cooldown"] = true,
        ["Twin Blade and Blunt"] = true,
        ["Xoryn's Masterpiece"] = true,
        ['Breath of Life'] = true,
        ['Standard of Might'] = true,
        ['Ritual of Rebirth'] = true,
        ['Charged Lightning'] = true,
        ['Dark Deal'] = true,
        ['Balanced Blade'] = true,
        ['Ambidextrous'] = true,
        ['Slivers of Null Arca'] = true,
        ['Blighted Blastbones Model FX'] = true,
        ['Blighted Blastbones ActionList'] = true,
        ['Provoke'] = true,
        ['On Guard'] = true,
        ['Greater Atronach Zap'] = true,
        ['Cycle Unending'] = true,
        ['Blessed Sacrament'] = true,
    }
}

local BOSS_UNIT_TAGS = { "boss1", "boss2", "boss3", "boss4", "boss5", "boss6" }

local function GetAbilityName(abilityId, eventName)
    if eventName and eventName ~= "" then
        return eventName
    end
    if abilityId and abilityId ~= 0 then
        local name = GetAbilityNameFromId and GetAbilityNameFromId(abilityId)
        if name and name ~= "" then
            return name
        end
    end
    return "Unknown"
end

local function CountEntries(store)
    local count = 0
    for _ in pairs(store or {}) do count = count + 1 end
    return count
end

local function CreatePart()
    return {
        combatEvents = {},
        effectEvents = {},
        uniqueCombatIds = {},
        uniqueEffectIds = {},
        healthEvents = {},
        bossNames = {},
        totalCombatEvents = 0,
        totalEffectEvents = 0,
    }
end

local function CreateNextPart(segment)
    local part = CreatePart()
    for bossName in pairs(segment.bossNames or {}) do
        part.bossNames[bossName] = true
    end
    table.insert(segment.parts, part)
    return part
end

local function CountPartEventLines(part)
    return #(part.combatEvents or {}) + #(part.effectEvents or {}) + #(part.healthEvents or {})
end

local function GetCurrentPart(segment, abilityId, isCombat)
    local part = segment.parts[#segment.parts]
    local maxUniqueIds = segment.maxUniqueIds or MAX_UNIQUE_IDS_PER_PART
    local maxEventLines = segment.maxEventLines -- nil for normal recordings (no line cap)

    if segment.startAbilityPartAfterBoss then
        part = CreateNextPart(segment)
        segment.startAbilityPartAfterBoss = false
    elseif maxEventLines and CountPartEventLines(part) >= maxEventLines then
        part = CreateNextPart(segment)
    elseif isCombat and abilityId and not part.uniqueCombatIds[abilityId]
        and CountEntries(part.uniqueCombatIds) >= maxUniqueIds then
        part = CreateNextPart(segment)
    end
    return part
end

local function GetBossHealthValues(unitTag)
    local currentHP, maxHP, effectiveMaxHP = GetUnitPower(unitTag, COMBAT_MECHANIC_FLAGS_HEALTH)
    if not currentHP or not maxHP or maxHP <= 0 then
        return nil, nil, nil
    end
    return currentHP, maxHP, effectiveMaxHP
end

local function CaptureBossNames(segment, splitForNewBoss)
    if not segment then return end

    for _, bossTag in ipairs(BOSS_UNIT_TAGS) do
        local bossName = GetUnitName and GetUnitName(bossTag)
        if bossName and bossName ~= "" and not segment.bossNames[bossName] then
            local currentPart = segment.parts[#segment.parts]
            local hasRecordedData = currentPart and (
                #(currentPart.combatEvents or {}) > 0
                or #(currentPart.effectEvents or {}) > 0
                or #(currentPart.healthEvents or {}) > 0
            )

            if splitForNewBoss and hasRecordedData then
                currentPart = CreateNextPart(segment)
                segment.startAbilityPartAfterBoss = true
            end

            segment.bossNames[bossName] = true
            if currentPart then currentPart.bossNames[bossName] = true end

            local currentHealth, maxHealth = GetBossHealthValues(bossTag)
            if currentPart then
                table.insert(currentPart.healthEvents, {
                    boss = bossName,
                    unitTag = bossTag,
                    health = currentHealth and math.floor(currentHealth + 0.5) or nil,
                    maxHealth = maxHealth and math.floor(maxHealth + 0.5) or nil,
                    percent = currentHealth and maxHealth
                        and math.floor((currentHealth / maxHealth) * 100 + 0.5) or nil,
                    label = "BOSS DETECTED",
                })
            end
        end
    end
end

local function OnBossesChanged(eventCode)
    if not DataCollection.active then return end
    local segment = DataCollection.currentSegment
    if not segment then return end
    CaptureBossNames(segment, true)
    SavePersistentData()
end

local function CountSectionCombatIds(segment)
    local seen = {}
    for _, part in ipairs(segment.parts) do
        for id in pairs(part.uniqueCombatIds or {}) do seen[id] = true end
    end
    return CountEntries(seen)
end

local function CountSectionEffectIds(segment)
    local seen = {}
    for _, part in ipairs(segment.parts) do
        for id in pairs(part.uniqueEffectIds or {}) do seen[id] = true end
    end
    return CountEntries(seen)
end

local function IsUnknownName(name)
    if name == nil or name == "" then return true end
    return tostring(name):lower() == "unknown"
end

-- Names of common summoned pets/companions. ESO does not tag other players' pets,
-- so these are matched by name. Add any others you see in your recordings.
local KNOWN_PET_NAMES = {
    ["Twilight Matriarch"] = true,
    ["Twilight Tormentor"] = true,
    ["Twilight Sovereign"] = true,
    ["Winged Twilight"] = true,
    ["Clannfear"] = true,
    ["Daedroth"] = true,
    ["Volatile Familiar"] = true,
    ["Unstable Familiar"] = true,
    ["Unstable Clannfear"] = true,
    ["Familiar"] = true,
    ["Skeletal Mage"] = true,
    ["Skeletal Archer"] = true,
    ["Skeletal Arcanist"] = true,
    ["Blighted Blastbones"] = true,
    ["Spirit Mender"] = true,
    ["Intensive Mender"] = true,
    ["Feral Guardian"] = true,
    ["Eternal Guardian"] = true,
    ["Wild Guardian"] = true,
    ["Shade"] = true,
    ["Dark Shade"] = true,
    ["Shadow Image"] = true,
}

local function CleanName(name)
    if not name or name == "" then return "" end
    return zo_strformat and zo_strformat("<<1>>", name) or name
end

-- True if the source is the player, a group member, or one of their pets/companions.
local function IsSelfOrGroupMember(sourceName, sourceType)
    -- ESO already tags these on combat events
    if sourceType == COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_GROUP
        or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET then
        return true
    end
    if COMBAT_UNIT_TYPE_COMPANION and sourceType == COMBAT_UNIT_TYPE_COMPANION then
        return true
    end

    -- Fall back to matching names (character name or @display name)
    local clean = CleanName(sourceName)
    if clean == "" then return false end

    if clean == CleanName(GetUnitName("player")) or clean == GetUnitDisplayName("player") then
        return true
    end

    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and (clean == CleanName(GetUnitName(tag)) or clean == GetUnitDisplayName(tag)) then
            return true
        end
    end

    -- My own active pets
    for i = 1, 7 do
        local petTag = "playerpet" .. i
        if DoesUnitExist(petTag) and clean == CleanName(GetUnitName(petTag)) then
            return true
        end
    end

    -- Group members' pets (not tagged by ESO, so matched by known name)
    if KNOWN_PET_NAMES[clean] then
        return true
    end

    return false
end

-- Returns true if an event should NOT be recorded.
-- Combat events pass sourceName and targetName (checkSource = true).
-- Effect events have no source, so they pass nil, false, nil and the unit name as targetName.
local function ShouldSkipEvent(abilityId, rawAbilityName, sourceName, checkSource, sourceType, targetName)
    -- abilityId is 0 / nil
    if abilityId == nil or abilityId == 0 then return true end

    -- Unknown names: only skipped when ability name, source name and target name are ALL unknown
    -- (abilityName is resolved the same way it will be recorded)
    local abilityName = GetAbilityName(abilityId, rawAbilityName)
    local allUnknown = IsUnknownName(abilityName) and IsUnknownName(targetName)
    if checkSource then
        allUnknown = allUnknown and IsUnknownName(sourceName)
    end
    if allUnknown then return true end

    -- abilityName appears in the blacklist (not used in vka mode, which uses the watch list instead)
    if recordingMode ~= "vka" then
        local cleanName = zo_strformat and zo_strformat("<<1>>", abilityName) or abilityName
        local names = DataCollectionPlayerAbilityBlacklist.names
        if names[abilityName] or names[cleanName] then return true end
    end

    -- sourceName is myself, a player in my group, or one of their pets
    if checkSource and IsSelfOrGroupMember(sourceName, sourceType) then return true end

    return false
end

-- Duplicate filtering: only one version of each ability is kept per recording.
-- These tables live in memory only (never saved) and are cleared when a recording starts.
local SeenCombatEvents = {}
local SeenEffectEvents = {}

local function ResetSeenEvents()
    SeenCombatEvents = {}
    SeenEffectEvents = {}
end

-- vka mode: lower-case watch list entries plus a cache of results per name (built when a recording starts).
local watchEntries = nil
local watchNameCache = {}

local function NameMatchesWatchlist(name)
    local lowered = tostring(name):lower()
    local cached = watchNameCache[lowered]
    if cached ~= nil then return cached end

    local cleaned = CleanName(name):lower()
    local matched = false
    for _, entry in ipairs(watchEntries) do
        -- plain "contains" search (also covers an exact match)
        if lowered:find(entry, 1, true) or cleaned:find(entry, 1, true) then
            matched = true
            break
        end
    end
    watchNameCache[lowered] = matched
    return matched
end

local function MatchesWatchlist(abilityId, ...)
    if abilityId and VKA_WATCHLIST.ids[abilityId] then return true end

    if not watchEntries then
        watchEntries = {}
        watchNameCache = {}
        for name in pairs(VKA_WATCHLIST.names) do
            local entry = tostring(name):lower()
            if entry ~= "" then table.insert(watchEntries, entry) end
        end
    end

    for i = 1, select("#", ...) do
        local name = select(i, ...)
        if name and name ~= "" and NameMatchesWatchlist(name) then
            return true
        end
    end
    return false
end

-- Returns true if an identical combat event (same ability, result, source, hit value, power type) was already recorded.
local function IsDuplicateCombatEvent(abilityId, result, sourceName, hitValue, powerType)
    local key = table.concat({
        tostring(abilityId), tostring(result), tostring(sourceName),
        tostring(hitValue), tostring(powerType),
    }, "|")
    if SeenCombatEvents[key] then return true end
    SeenCombatEvents[key] = true
    return false
end

-- Returns true if an identical effect event (same ability, change type, begin/end time, stacks, effect type) was already recorded.
local function IsDuplicateEffectEvent(abilityId, changeType, beginTime, endTime, stackCount, effectType)
    local key = table.concat({
        tostring(abilityId), tostring(changeType), tostring(beginTime),
        tostring(endTime), tostring(stackCount), tostring(effectType),
    }, "|")
    if SeenEffectEvents[key] then return true end
    SeenEffectEvents[key] = true
    return false
end

local function OnCombatEvent(
    eventCode, result, isError, abilityName, abilityGraphic,
    abilityActionSlotType, sourceName, sourceType, targetName,
    targetType, hitValue, powerType, damageType, log,
    sourceUnitId, targetUnitId, abilityId, overflow
)
    if not DataCollection.active then return end
    if recordingMode == "vse" then
        if not MatchesVSEWatchlist(abilityId, abilityName, GetAbilityName(abilityId, abilityName)) then
            return
        end
    else
        if ShouldSkipEvent(abilityId, abilityName, sourceName, true, sourceType, targetName) then return end
        if recordingMode == "vka"
            and not MatchesWatchlist(abilityId, GetAbilityName(abilityId, abilityName), sourceName, targetName) then
            return
        end
    end
    if IsDuplicateCombatEvent(abilityId, result, sourceName, hitValue, powerType) then return end

    local segment = DataCollection.currentSegment
    if not segment then return end
    if recordingMode ~= "vse" then
        CaptureBossNames(segment, true)
    end

    local part = GetCurrentPart(segment, abilityId, true)
    segment.totalCombatEvents = segment.totalCombatEvents + 1
    part.totalCombatEvents = part.totalCombatEvents + 1

    if abilityId then
        part.uniqueCombatIds[abilityId] = true
    end

    table.insert(part.combatEvents, {
        timestamp = GetGameTimeMilliseconds and GetGameTimeMilliseconds() or (GetFrameTimeMilliseconds and GetFrameTimeMilliseconds() or 0),
        result = result,
        isError = isError,
        abilityName = GetAbilityName(abilityId, abilityName),
        abilityGraphic = abilityGraphic,
        abilityActionSlotType = abilityActionSlotType,
        sourceName = (sourceName and sourceName ~= "") and sourceName or "Unknown",
        sourceType = sourceType,
        targetName = (targetName and targetName ~= "") and targetName or "Unknown",
        targetType = targetType,
        hitValue = hitValue,
        powerType = powerType,
        damageType = damageType,
        log = log,
        sourceUnitId = sourceUnitId,
        targetUnitId = targetUnitId,
        abilityId = abilityId or 0,
        overflow = overflow,
    })

    SavePersistentData()
end

local function OnEffectChanged(
    eventCode, changeType, effectSlot, effectName, unitTag,
    beginTime, endTime, stackCount, iconName, buffType,
    effectType, abilityType, statusEffectType, unitName,
    unitId, abilityId, sourceType
)
    if not DataCollection.active then return end
    if recordingMode == "vse" then
        if not MatchesVSEWatchlist(abilityId, effectName, GetAbilityName(abilityId, effectName)) then
            return
        end
    else
        if ShouldSkipEvent(abilityId, effectName, nil, false, nil, unitName) then return end
        if recordingMode == "vka"
            and not MatchesWatchlist(abilityId, GetAbilityName(abilityId, effectName), unitName) then
            return
        end
    end
    if IsDuplicateEffectEvent(abilityId, changeType, beginTime, endTime, stackCount, effectType) then return end

    local segment = DataCollection.currentSegment
    if not segment then return end

    local part = GetCurrentPart(segment, abilityId, false)
    segment.totalEffectEvents = segment.totalEffectEvents + 1
    part.totalEffectEvents = part.totalEffectEvents + 1

    if abilityId then
        part.uniqueEffectIds[abilityId] = true
    end

    table.insert(part.effectEvents, {
        timestamp = GetGameTimeMilliseconds and GetGameTimeMilliseconds() or (GetFrameTimeMilliseconds and GetFrameTimeMilliseconds() or 0),
        changeType = changeType,
        effectSlot = effectSlot,
        effectName = GetAbilityName(abilityId, effectName),
        unitTag = unitTag,
        beginTime = beginTime,
        endTime = endTime,
        stackCount = stackCount,
        iconName = iconName,
        buffType = buffType,
        effectType = effectType,
        abilityType = abilityType,
        statusEffectType = statusEffectType,
        unitName = (unitName and unitName ~= "") and unitName or "Unknown",
        unitId = unitId,
        abilityId = abilityId or 0,
        sourceType = sourceType,
    })

    SavePersistentData()
end

-- Populate initial boss health values if ESO didn't have max HP ready on initial detection.
local function OnUnitAttributeUpdate(eventCode, unitTag, attribute, powerType, value, maxValue, effectiveMaxValue)
    if not DataCollection.active then return end
    if attribute ~= ATTRIBUTE_HEALTH then return end
    local segment = DataCollection.currentSegment
    if not segment then return end

    local isBossTag = false
    for _, bossTag in ipairs(BOSS_UNIT_TAGS) do
        if unitTag == bossTag then
            isBossTag = true
            break
        end
    end
    if not isBossTag then return end

    CaptureBossNames(segment, true)

    local maximum = effectiveMaxValue or maxValue
    if not maximum or maximum <= 0 or not value then return end
    local percent = math.floor((value / maximum) * 100 + 0.5)
    local bossName = GetUnitName(unitTag)
    if not bossName or bossName == "" then bossName = unitTag end

    local updatedDetection = false
    for _, recordedPart in ipairs(segment.parts) do
        for _, healthEvent in ipairs(recordedPart.healthEvents or {}) do
            if healthEvent.label == "BOSS DETECTED"
                and (healthEvent.unitTag == unitTag or healthEvent.boss == bossName)
                and (not healthEvent.maxHealth or healthEvent.maxHealth <= 0) then
                healthEvent.health = math.floor(value + 0.5)
                healthEvent.maxHealth = math.floor(maximum + 0.5)
                healthEvent.percent = percent
                healthEvent.unitTag = unitTag
                updatedDetection = true
            end
        end
    end
    if updatedDetection then
        SavePersistentData()
    end
end

-- Print message to chat box
local function printMessage(msg)
    local chat = LibChatMessage(appName, "MA")
    chat:Print(msg)
end

local function PrintLine(message)
    printMessage(message)
end

local function StartCollection(mode)
    if mode ~= "vka" and mode ~= "vse" then mode = "normal" end
    if DataCollection.active then
        PrintLine("Recording is already active. Use /dc stop to save this section.")
        return
    end

    local sectionNumber = DataCollection.nextSectionNumber
    recordingMode = mode
    watchEntries = nil -- rebuild the watch list entries for each recording
    ResetSeenEvents()
    DataCollection.currentSegment = {
        number = sectionNumber,
        mode = mode,
        parts = { CreatePart() },
        totalCombatEvents = 0,
        totalEffectEvents = 0,
        bossNames = {},
    }
    if mode == "vka" then
        DataCollection.currentSegment.maxUniqueIds = MAX_UNIQUE_IDS_PER_PART_VKA
        DataCollection.currentSegment.maxEventLines = MAX_EVENT_LINES_PER_PART_VKA
    end

    if mode ~= "vse" then
        CaptureBossNames(DataCollection.currentSegment, false)
    end
    DataCollection.active = true
    EVENT_MANAGER:RegisterForEvent(DataCollection.name .. "_Combat", EVENT_COMBAT_EVENT, OnCombatEvent)
    EVENT_MANAGER:RegisterForEvent(DataCollection.name .. "_Effects", EVENT_EFFECT_CHANGED, OnEffectChanged)
    if mode ~= "vse" then
        EVENT_MANAGER:RegisterForEvent(DataCollection.name .. "_BossHealth", EVENT_UNIT_ATTRIBUTE_UPDATE, OnUnitAttributeUpdate)
        EVENT_MANAGER:RegisterForEvent(DataCollection.name .. "_BossesChanged", EVENT_BOSSES_CHANGED, OnBossesChanged)
    end
    if mode == "vka" then
        PrintLine("VKA recording Section " .. sectionNumber .. ".1 started. Only watch list events are recorded. Use /dc stop to save it.")
        if next(VKA_WATCHLIST.ids) == nil and next(VKA_WATCHLIST.names) == nil then
            PrintLine("Warning: the VKA watch list is empty, so nothing will be recorded.")
        end
    elseif mode == "vse" then
        PrintLine("VSE recording Section " .. sectionNumber .. ".1 started. Only Sanity's Edge ability IDs and ability/effect names are recorded. Use /dc stop to save it.")
    else
        PrintLine("Recording Section " .. sectionNumber .. ".1 started. Use /dc stop to save it.")
    end

    DataCollection.nextSectionNumber = (sectionNumber % MAX_SECTIONS) + 1
    SavePersistentData()
end

local function StopCollection()
    if not DataCollection.active then
        PrintLine("Recording is not active.")
        return
    end

    DataCollection.active = false
    recordingMode = "normal"
    EVENT_MANAGER:UnregisterForEvent(DataCollection.name .. "_Combat", EVENT_COMBAT_EVENT)
    EVENT_MANAGER:UnregisterForEvent(DataCollection.name .. "_Effects", EVENT_EFFECT_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(DataCollection.name .. "_BossHealth", EVENT_UNIT_ATTRIBUTE_UPDATE)
    EVENT_MANAGER:UnregisterForEvent(DataCollection.name .. "_BossesChanged", EVENT_BOSSES_CHANGED)

    local segment = DataCollection.currentSegment
    if segment then
        DataCollection.segments[segment.number] = segment
        PrintLine("Recording stopped and Section " .. segment.number .. " saved.")
    end

    DataCollection.currentSegment = nil
    SavePersistentData()
end

local function CountSavedSections()
    local count = 0
    for i = 1, MAX_SECTIONS do
        if DataCollection.segments[i] then count = count + 1 end
    end
    return count
end

local function ShowSections()
    PrintLine("Saved recordings: " .. CountSavedSections() .. "/" .. MAX_SECTIONS)
    for i = 1, MAX_SECTIONS do
        local section = DataCollection.segments[i]
        if section then
            local partNames = {}
            for partIndex = 1, #section.parts do
                table.insert(partNames, tostring(i) .. "." .. tostring(partIndex))
            end
            PrintLine(string.format(
                "Sections: %s | combat events %d | effect events %d | combat IDs %d | effect IDs %d",
                table.concat(partNames, ", "),
                section.totalCombatEvents,
                section.totalEffectEvents,
                CountSectionCombatIds(section),
                CountSectionEffectIds(section)
            ))
        end
    end
end

-- Gamepad Journal viewer: sections -> parts -> recorded report.
local DataCollectionJournalViewer = ZO_Gamepad_ParametricList_Screen:Subclass()
DataCollectionJournalViewer.mode = "sections"
DataCollectionJournalViewer.selectedSection = nil

function DataCollectionJournalViewer:New(control)
    local object = ZO_Object.New(self)
    object:Initialize(control)
    return object
end

local function AddDarkPaneBackground(pane)
    if not pane or pane.darkBackground then return end

    local background = WINDOW_MANAGER:CreateControl(nil, pane, CT_BACKDROP)
    background:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, 0)
    background:SetAnchor(BOTTOMRIGHT, pane, BOTTOMRIGHT, 0, 0)
    background:SetDrawLayer(DL_BACKGROUND)
    background:SetCenterColor(0.025, 0.03, 0.04, 0.94)
    background:SetEdgeColor(0.12, 0.14, 0.17, 0.9)
    pane.darkBackground = background
end

function DataCollectionJournalViewer:Initialize(control)
    self.control = control
    self.sectionPane = control:GetNamedChild("SectionListPane")
    self.reportPane = control:GetNamedChild("ReportPane")
    AddDarkPaneBackground(self.reportPane)
    self.title = self.reportPane:GetNamedChild("ReportTitle")
    self.report = self.reportPane:GetNamedChild("ReportScroll"):GetNamedChild("ScrollChild"):GetNamedChild("ReportText")

    self.fragment = ZO_FadeSceneFragment:New(control)
    self.fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            self.mode = "sections"
            self.sectionPane:SetHidden(false)
            self.reportPane:SetHidden(true)
            if self.list then
                self:SetCurrentList(self.list)
                self:RefreshSections()
                self:SetActiveKeybinds(self.sectionKeybinds)
            end
        elseif newState == SCENE_FRAGMENT_HIDDEN then
            self:SetActiveKeybinds(nil)
        end
    end)

    self.scene = ZO_Scene:New("dataCollectionJournalViewer", SCENE_MANAGER)
    self.scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    self.scene:AddFragmentGroup(FRAGMENT_GROUP.FRAME_TARGET_GAMEPAD)
    self.scene:AddFragment(FRAME_TARGET_DISTANCE_GAMEPAD_FAR_FRAGMENT)
    self.scene:AddFragment(GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT)
    self.scene:AddFragment(GAMEPAD_GENERIC_FOOTER_FRAGMENT)
    self.scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
    self.scene:AddFragment(self.fragment)

    ZO_Gamepad_ParametricList_Screen.Initialize(self, control, ZO_GAMEPAD_HEADER_TABBAR_DONT_CREATE, true, self.scene)
end

function DataCollectionJournalViewer:PerformUpdate()
    self.dirty = false
end

function DataCollectionJournalViewer:OnDeferredInitialize()
    self.list = self:AddList("DataCollectionSections", function(list)
        list:AddDataTemplate("ZO_GamepadItemSubEntryTemplate", ZO_SharedGamepadEntry_OnSetup, ZO_GamepadMenuEntryTemplateParametricListFunction)
        list:SetNoItemText("No saved recordings")
        list:SetReselectBehavior(ZO_PARAMETRIC_SCROLL_LIST_RESELECT_BEHAVIOR.RESELECT_OLD_INDEX)
    end)
    self:BuildKeybinds()
    self:RefreshSections()
    self.headerData = { titleText = "Data Collection" }
    ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
end

function DataCollectionJournalViewer:SetActiveKeybinds(descriptor)
    if self.activeDataCollectionKeybinds then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(self.activeDataCollectionKeybinds)
    end
    self.activeDataCollectionKeybinds = descriptor
    if descriptor then
        KEYBIND_STRIP:AddKeybindButtonGroup(descriptor)
    end
end

function DataCollectionJournalViewer:BuildKeybinds()
    self.sectionKeybinds = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = "View Section",
            keybind = "UI_SHORTCUT_PRIMARY",
            callback = function() self:OpenSelectedSection() end,
            sound = SOUNDS.DIALOG_ACCEPT,
        },
        {
            name = GetString(SI_GAMEPAD_BACK_OPTION),
            keybind = "UI_SHORTCUT_NEGATIVE",
            callback = function() SCENE_MANAGER:Hide("dataCollectionJournalViewer") end,
            sound = SOUNDS.GAMEPAD_MENU_BACK,
        },
    }
    self.partKeybinds = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = "View Part",
            keybind = "UI_SHORTCUT_PRIMARY",
            callback = function() self:OpenSelectedPart() end,
            sound = SOUNDS.DIALOG_ACCEPT,
        },
        {
            name = GetString(SI_GAMEPAD_BACK_OPTION),
            keybind = "UI_SHORTCUT_NEGATIVE",
            callback = function() self:ReturnToSections() end,
            sound = SOUNDS.GAMEPAD_MENU_BACK,
        },
    }
    self.detailKeybinds = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = GetString(SI_GAMEPAD_BACK_OPTION),
            keybind = "UI_SHORTCUT_NEGATIVE",
            callback = function() self:ReturnToParts() end,
            sound = SOUNDS.GAMEPAD_MENU_BACK,
        },
    }
end

function DataCollectionJournalViewer:RefreshSections()
    self.list:Clear()
    for sectionNumber = 1, MAX_SECTIONS do
        local section = DataCollection.segments[sectionNumber]
        if section and section.parts then
            local entry = ZO_GamepadEntryData:New(string.format("Section %d  (%d parts)", sectionNumber, #section.parts))
            entry.data = { sectionNumber = sectionNumber }
            self.list:AddEntry("ZO_GamepadItemSubEntryTemplate", entry)
        end
    end
    self.list:Commit()
end

function DataCollectionJournalViewer:RefreshParts()
    self.list:Clear()
    local section = self.selectedSection and DataCollection.segments[self.selectedSection]
    for partIndex, part in ipairs(section and section.parts or {}) do
        local entry = ZO_GamepadEntryData:New(string.format("%d.%d", self.selectedSection, partIndex))
        entry.data = { sectionNumber = self.selectedSection, partIndex = partIndex }
        self.list:AddEntry("ZO_GamepadItemSubEntryTemplate", entry)
    end
    self.list:Commit()
end

function DataCollectionJournalViewer:OpenSelectedSection()
    local target = self.list:GetTargetData()
    local sectionNumber = target and target.data and target.data.sectionNumber
    local section = sectionNumber and DataCollection.segments[sectionNumber]
    if not section then return end
    self.selectedSection = sectionNumber
    self.mode = "parts"
    self.sectionPane:SetHidden(false)
    self.reportPane:SetHidden(true)
    self:RefreshParts()
    self:SetCurrentList(self.list)
    self:SetActiveKeybinds(self.partKeybinds)
    self.headerData = { titleText = string.format("Section %d", sectionNumber) }
    ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
end

function DataCollectionJournalViewer:OpenSelectedPart()
    local target = self.list:GetTargetData()
    local data = target and target.data
    local sectionNumber = data and data.sectionNumber or self.selectedSection
    local partIndex = data and data.partIndex
    local section = sectionNumber and DataCollection.segments[sectionNumber]
    local part = section and partIndex and section.parts and section.parts[partIndex]
    if not section or not part then return end

    self.mode = "detail"
    local lines = {
        string.format("DATA COLLECTION - SECTION %d.%d", sectionNumber, partIndex),
        string.format("Total combat events: %d | Total effect events: %d", part.totalCombatEvents or 0, part.totalEffectEvents or 0),
        ""
    }

    local bossNames = {}
    for name in pairs(section.bossNames or {}) do table.insert(bossNames, name) end
    table.sort(bossNames)
    if #bossNames > 0 then
        table.insert(lines, "BOSSES: " .. table.concat(bossNames, ", "))
        table.insert(lines, "")
    end

    table.insert(lines, string.format("===== PART %d.%d =====", sectionNumber, partIndex))

    if #(part.healthEvents or {}) > 0 then
        table.insert(lines, "")
        table.insert(lines, "BOSS HEALTH DETECTION (" .. #part.healthEvents .. ")")
        for _, event in ipairs(part.healthEvents) do
            table.insert(lines, string.format(
                "BOSS DETECTED | %s (%s) | Current HP: %s | Max HP: %s | %s%%",
                tostring(event.boss),
                tostring(event.unitTag or "?"),
                event.health and tostring(event.health) or "Unknown",
                event.maxHealth and tostring(event.maxHealth) or "Unknown",
                event.percent and tostring(event.percent) or "Unknown"
            ))
        end
    end

    local combatEvents = part.combatEvents or {}
    table.insert(lines, "")
    table.insert(lines, "COMBAT EVENTS (" .. #combatEvents .. " events)")
    for index, ev in ipairs(combatEvents) do
        table.insert(lines, string.format(
            "CE #%d | ID %s | %s | Source: %s | Target: %s | Result: %s | Value: %s",
            index,
            tostring(ev.abilityId or 0),
            tostring(ev.abilityName or "Unknown"),
            tostring(ev.sourceName or "Unknown"),
            tostring(ev.targetName or "Unknown"),
            tostring(ev.result or "?"),
            tostring(ev.hitValue or 0)
        ))
    end

    local effectEvents = part.effectEvents or {}
    table.insert(lines, "")
    table.insert(lines, "EFFECT EVENTS (" .. #effectEvents .. " events)")
    for index, ev in ipairs(effectEvents) do
        table.insert(lines, string.format(
            "EE #%d | ID %s | %s | Unit: %s (%s) | Change: %s | Stacks: %s",
            index,
            tostring(ev.abilityId or 0),
            tostring(ev.effectName or "Unknown"),
            tostring(ev.unitName or "Unknown"),
            tostring(ev.unitTag or "?"),
            tostring(ev.changeType or "?"),
            tostring(ev.stackCount or 0)
        ))
    end

    self.title:SetText(string.format("Section %d.%d - Recorded Data", sectionNumber, partIndex))
    -- Trailing blank lines stop the final line being clipped at the bottom of the scroll area.
    self.report:SetText(table.concat(lines, "\n") .. "\n\n\n")

    -- The text height is only known after layout, so refresh the scroll extents a moment later.
    local scroll = self.reportPane:GetNamedChild("ReportScroll")
    zo_callLater(function()
        if not scroll then return end
        if ZO_Scroll_UpdateScrollBar then
            pcall(ZO_Scroll_UpdateScrollBar, scroll, true)
        end
        if ZO_Scroll_Gamepad_UpdateScrollBar then
            pcall(ZO_Scroll_Gamepad_UpdateScrollBar, scroll)
        end
    end, 100)
    self.sectionPane:SetHidden(true)
    self.reportPane:SetHidden(false)
    self:SetActiveKeybinds(self.detailKeybinds)
    self.headerData = { titleText = string.format("Section %d.%d", sectionNumber, partIndex) }
    ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
end

function DataCollectionJournalViewer:ReturnToSections()
    self.mode = "sections"
    self.selectedSection = nil
    self.sectionPane:SetHidden(false)
    self.reportPane:SetHidden(true)
    self:RefreshSections()
    self:SetCurrentList(self.list)
    self:SetActiveKeybinds(self.sectionKeybinds)
    self.headerData = { titleText = "Data Collection" }
    ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
end

function DataCollectionJournalViewer:ReturnToParts()
    self.mode = "parts"
    self.sectionPane:SetHidden(false)
    self.reportPane:SetHidden(true)
    self:RefreshParts()
    self:SetCurrentList(self.list)
    self:SetActiveKeybinds(self.partKeybinds)
    self.headerData = { titleText = string.format("Section %d", self.selectedSection or 0) }
    ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
end

function DataCollectionJournalViewer_OnInitialized(control)
    DATA_COLLECTION_JOURNAL_VIEWER = DataCollectionJournalViewer:New(control)
end

local function AddDataCollectionToJournal()
    if not DATA_COLLECTION_JOURNAL_VIEWER then
        WINDOW_MANAGER:CreateControlFromVirtual(
            "DataCollectionJournalViewerTopLevelInstance",
            GuiRoot,
            "DataCollectionJournalViewerTopLevel"
        )
    end
    if DataCollection.journalMenuAdded or not ZO_MENU_ENTRIES or not ZO_GamepadEntryData then return end
    local journalEntry
    for _, menuEntry in ipairs(ZO_MENU_ENTRIES) do
        if menuEntry.id == ZO_MENU_MAIN_ENTRIES.JOURNAL then journalEntry = menuEntry; break end
    end
    if not journalEntry or not journalEntry.subMenu then return end
    local parent = ZO_GamepadEntryData:New("Data Collection", "EsoUI/Art/TreeIcons/Gamepad/gp_lorelibrary_categoryicon_places.dds")
    parent:SetIconTintOnSelection(true)
    parent:SetIconDisabledTintOnSelection(true)
    parent.id = 997
    parent.data = { name = "Data Collection", id = 997, scene = "dataCollectionJournalViewer" }
    parent.callback = function() SCENE_MANAGER:Show("dataCollectionJournalViewer") end
    table.insert(journalEntry.subMenu, parent)
    DataCollection.journalMenuAdded = true
    if MAIN_MENU_GAMEPAD then MAIN_MENU_GAMEPAD:RefreshLists(); MAIN_MENU_GAMEPAD:UpdateEntryEnabledStates() end
end

local function DeleteAllData()
    if DataCollection.active then
        PrintLine("Stop recording before deleting saved data.")
        return
    end
    DataCollection.segments = {}
    DataCollection.nextSectionNumber = 1
    SavePersistentData()
    PrintLine("All recorded sections deleted. Next recording will use Section 1.1.")
end

SLASH_COMMANDS["/dc"] = function(argument)
    argument = (argument or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")

    if argument == "start" then
        StartCollection("normal")
    elseif argument == "vka" then
        StartCollection("vka")
    elseif argument == "vse" then
        StartCollection("vse")
    elseif argument == "stop" then
        StopCollection()
    elseif argument == "sections" then
        ShowSections()
    elseif argument == "delete" then
        DeleteAllData()
    else
        PrintLine("Commands: /dc start | vka | vse | stop | sections | delete")
    end
end

local function OnAddonLoaded(eventCode, addonName)
    if addonName ~= DataCollection.name then return end
    EVENT_MANAGER:UnregisterForEvent(DataCollection.name, EVENT_ADD_ON_LOADED)

    -- Load persistent recordings
    DataCollection.savedVariables = ZO_SavedVars:NewCharacterIdSettings(
        "DataCollectionSavedVariables",
        1,
        "Recordings",
        { segments = {}, nextSectionNumber = 1, currentSegment = nil },
        GetUnitName("player")
    )

    local savedData = DataCollection.savedVariables
    DataCollection.segments = savedData.segments or {}
    DataCollection.nextSectionNumber = savedData.nextSectionNumber or 1

    if savedData.currentSegment then
        DataCollection.segments[savedData.currentSegment.number] = savedData.currentSegment
        DataCollection.currentSegment = nil
        savedData.currentSegment = nil
        SavePersistentData()
    else
        DataCollection.currentSegment = nil
    end

    DataCollection.active = false
    AddDataCollectionToJournal()
    PrintLine("Loaded. Type /dc start to begin recording Section 1.1.")
end

EVENT_MANAGER:RegisterForEvent(
    DataCollection.name,
    EVENT_ADD_ON_LOADED,
    OnAddonLoaded
)

if EVENT_PLAYER_DEACTIVATED then
    EVENT_MANAGER:RegisterForEvent(
        DataCollection.name .. "_Persistence",
        EVENT_PLAYER_DEACTIVATED,
        OnPlayerDeactivated
    )
end

EVENT_MANAGER:RegisterForEvent(DataCollection.name .. "_JournalMenu", EVENT_PLAYER_ACTIVATED, function()
    AddDataCollectionToJournal()
    EVENT_MANAGER:UnregisterForEvent(DataCollection.name .. "_JournalMenu", EVENT_PLAYER_ACTIVATED)
end)
