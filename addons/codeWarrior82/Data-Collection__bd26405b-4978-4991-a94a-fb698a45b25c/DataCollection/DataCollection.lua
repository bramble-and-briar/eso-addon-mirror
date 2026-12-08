-- DataCollection
--[[
/dc start	    Start recording
/dc stop	    Stop and save recording
/dc sections	List saved recordings and parts
/dc print x.x	Print one specific part
/dc status	    Show recording status
/dc delete	    Delete all recordings
]]

local DataCollection = {}
DataCollection.name = "DataCollection"
local appName = "DataCollection"
DataCollection.active = false
DataCollection.segments = {}
DataCollection.currentSegment = nil
DataCollection.nextSectionNumber = 1

-- ESO SavedVariables persistence. Add `## SavedVariables: DataCollectionSavedVariables`
-- to DataCollection.txt so this table is retained across /reloadui and relogs.
-- Saved variables are initialized with ESO's ZO_SavedVars API in
-- OnAddonLoaded, following the same loading pattern as Riposte Tracker.
-- Until that event fires, the addon uses empty in-memory tables.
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
local MAX_UNIQUE_IDS_PER_PART = 100

-- Player skill / buff / effect blacklist.
-- This blacklist intentionally uses ability names only; no numeric IDs.
-- The name keys are a broad curated coverage list of player skills/morphs,
-- named buffs, status effects and related ability labels, organized from ESO
-- skill/buff reference databases. Exact ability event names can vary by patch
-- or localization, and player skill names may also be used by NPC mechanics.
-- Name matching is exact after lowercase/whitespace normalization to limit
-- accidental matches. Treat this as a practical filter, not a perfect taxonomy.
--
-- References used to research the name coverage:
-- ESO skill database (932 listed skills): https://github.com/alitalipcalikoglu/eso-database
-- ESO buffs/debuffs overview: https://eso-hub.com/en/buffs-debuffs
-- ESO Logs example IDs for Major/Minor Courage and Force: esologs-python docs
local DataCollectionPlayerAbilityBlacklist = {
    names = {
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
        ["Battle Rush"] = true,
        ["Bone Surge"] = true,
        ["Bonus DMG"] = true,
        ["Boon: The Thief"] = true,
        ["Boon:The Thief"] = true,
        ["Charged Lightning Cooldown"] = true,
        ["Energy Orb"] = true,
        ["Enlivening Overflow"] = true,
        ["Exploitation"] = true,
        ["Feeding Frenzy"] = true,
        ["Fulminating Rune"] = true,
        ["Gallop"] = true,
        ["Grand Rejuvenation"] = true,
        ["Grave Robber"] = true,
        ["Healing Combustion"] = true,
        ["Inner Beast"] = true,
        ["Inner Rage"] = true,
        ["Lava Foot Soup & Saltrice"] = true,
        ["Light Attack (Energy Overload)"] = true,
        ["Newlife Food: Reg S, Max S, So"] = true,
        ["Ozezan's Plating"] = true,
        ["Pearlescent Ward"] = true,
        ["Practiced Incantation"] = true,
        ["Radiate"] = true,
        ["Recently Revived"] = true,
        ["Revive (Death Dialog)"] = true,
        ["Revive(Death Dialog)"] = true,
        ["Robust Engine Guardian"] = true,
        ["Robust Engine Guardian"] = true,
        ["Roll Dodge Back"] = true,
        ["Rune of Displacement"] = true,
        ["Runebreak"] = true,
        ["Synergy Cooldown"] = true,
        ["Bannerman"] = true,
        ["Bash"] = true,
        ["Berserker"] = true,
        ["Bound Armaments"] = true,
        ["Break Free"] = true,
        ["Calculated Defence"] = true,
        ["Charging Banner"] = true,
        ["Conduit"] = true,
        ["Crowd Control Immunity"] = true,
        ["Crystal Weaver"] = true,
        ["Dodge Fatigue"] = true,
        ["Font of Power"] = true,
        ["Heavy Attack"] = true,
        ["Heavy Attack Damage Bonus"] = true,
        ["Heavy Weapons"] = true,
        ["Hurricane Bonus Damage Stacks"] = true,
        ["Hurricane Bonus Radius Stacks"] = true,
        ["Immobilize Immunity"] = true,
        ["Lucent Echoes"] = true,
        ["Medium Armor Evasion"] = true,
        ["Merciless Charge"] = true,
        ["Minor Magickasteal"] = true,
        ["Monolith 1 Recast Remover"] = true,
        ["Monolith 2 Recast Remover"] = true,
        ["Monolith 3 Recast Remover"] = true,
        ["Monolith Linker 1"] = true,
        ["Monolith Linker 2"] = true,
        ["Monolith Linker 3"] = true,
        ["Off Balance Immunity"] = true,
        ["Off-Balance"] = true,
        ["Player Pet Threat"] = true,
        ["Powerful Assault"] = true,
        ["Purify"] = true,
        ["Reviving Barrier Heal"] = true,
        ["Roaring Opportunist Cooldown"] = true,
        ["Roll Dodge"] = true,
        ["scaling off of the higher of your Weapon and SpellDamage"] = true,
        ["Summon Charged Atronach"] = true,
        ["Twin Blade and Blunt"] = true,
    }
}

local function NormalizeBlacklistName(name)
    if not name or name == "" then return nil end
    name = tostring(name)
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    name = name:gsub("%s+", " ")
    return name
end

local function IsBlacklistedAbility(abilityName)
    local normalizedName = NormalizeBlacklistName(abilityName)
    return normalizedName ~= nil
        and DataCollectionPlayerAbilityBlacklist.names[normalizedName] == true
end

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

local function GetOrCreateEntry(store, abilityId, abilityName)
    local entry = store[abilityId]
    if not entry then
        entry = {
            id = abilityId,
            name = GetAbilityName(abilityId, abilityName),
            count = 0,
            results = {},
            sources = {},
            targets = {},
            changes = {},
            unitTags = {},
            units = {},
        }
        store[abilityId] = entry
    elseif (not entry.name or entry.name == "Unknown") and abilityName and abilityName ~= "" then
        entry.name = abilityName
    end
    return entry
end

local function AddCount(tableData, value)
    if value == nil or value == "" then
        value = "?"
    end
    tableData[value] = (tableData[value] or 0) + 1
end

-- Snapshot the player and current group roster when recording begins.
-- Keep character names in a lookup table so source filtering is cheap per event.
local function BuildGroupSourceLookup()
    DataCollection.groupSourceNames = {}
    DataCollection.groupSourceCount = 0

    local function AddUnit(unitTag)
        if not unitTag then return end

        local unitName = GetUnitName(unitTag)

        if unitName and unitName ~= "" then
            DataCollection.groupSourceNames[unitName] = true
        end
        if unitName and unitName ~= "" then
            DataCollection.groupSourceCount = DataCollection.groupSourceCount + 1
        end
    end

    AddUnit("player")

    local groupSize = GetGroupSize and GetGroupSize() or 0
    for i = 1, groupSize do
        local unitTag
        if GetGroupUnitTagByIndex then
            unitTag = GetGroupUnitTagByIndex(i)
        elseif GetGroupUnitTag then
            unitTag = GetGroupUnitTag(i)
        end
        AddUnit(unitTag)
    end
end

local function IsGroupOrPlayerSource(sourceType, sourceName, sourceUnitId)
    -- ESO combat/effect source type directly identifies the local player and group.
    if sourceType == COMBAT_UNIT_TYPE_PLAYER
        or sourceType == COMBAT_UNIT_TYPE_GROUP then
        return true
    end

    -- Also check the roster snapshot for cases where sourceType is not populated
    -- consistently but the source name is available.
    if sourceName and DataCollection.groupSourceNames[sourceName] then
        return true
    end
    return false
end

local function CountEntries(store)
    local count = 0
    for _ in pairs(store) do count = count + 1 end
    return count
end

local function CreatePart()
    return { combat = {}, effects = {}, healthEvents = {}, bossNames = {}, totalCombatEvents = 0, totalEffectEvents = 0 }
end

local function CreateNextPart(segment)
    local part = CreatePart()
    -- Carry known boss names into each new part of this recording.
    for bossName in pairs(segment.bossNames or {}) do
        part.bossNames[bossName] = true
    end
    table.insert(segment.parts, part)
    return part
end

local function GetCurrentPart(segment, abilityId, isCombat)
    local part = segment.parts[#segment.parts]

    -- A newly detected boss gets its own part for detection/health data.
    -- The next combat event begins a fresh part for ability IDs.
    if segment.startAbilityPartAfterBoss then
        part = CreateNextPart(segment)
        segment.startAbilityPartAfterBoss = false
    elseif isCombat and not part.combat[abilityId]
        and CountEntries(part.combat) >= MAX_UNIQUE_IDS_PER_PART then
        part = CreateNextPart(segment)
    end
    return part
end

local function CaptureBossNames(segment, splitForNewBoss)
    if not segment then return end

    for _, bossTag in ipairs(BOSS_UNIT_TAGS) do
        local bossName = GetUnitName and GetUnitName(bossTag)
        if bossName and bossName ~= "" and not segment.bossNames[bossName] then
            local currentPart = segment.parts[#segment.parts]
            local hasRecordedData = currentPart and (
                CountEntries(currentPart.combat) > 0
                or CountEntries(currentPart.effects) > 0
                or #currentPart.healthEvents > 0
            )

            -- Bosses present when recording starts are assigned to the first
            -- part. A boss appearing later gets a dedicated health/detection part.
            if splitForNewBoss and hasRecordedData then
                currentPart = CreateNextPart(segment)
                segment.startAbilityPartAfterBoss = true
            end

            segment.bossNames[bossName] = true
            if currentPart then currentPart.bossNames[bossName] = true end
            if splitForNewBoss and hasRecordedData then
                table.insert(currentPart.healthEvents, {
                    boss = bossName,
                    percent = nil,
                    label = "BOSS DETECTED",
                    count = 1,
                })
            end
        end
    end
end

local function CountSectionCombatIds(segment)
    local count = 0
    for _, part in ipairs(segment.parts) do
        count = count + CountEntries(part.combat)
    end
    return count
end

local function CountSectionEffectIds(segment)
    local count = 0
    local seen = {}
    for _, part in ipairs(segment.parts) do
        for id in pairs(part.effects) do seen[id] = true end
    end
    for _ in pairs(seen) do count = count + 1 end
    return count
end

local function OnCombatEvent(
    eventCode, result, isError, abilityName, abilityGraphic,
    abilityActionSlotType, sourceName, sourceType, targetName,
    targetType, hitValue, powerType, damageType, log,
    sourceUnitId, targetUnitId, abilityId, overflow
)
    if not DataCollection.active then return end
    if not abilityId or abilityId == 0 then return end
    if IsBlacklistedAbility(abilityName) then return end
    if IsGroupOrPlayerSource(sourceType, sourceName, sourceUnitId) then return end

    -- Skip records that have no useful identification at all.
    -- Keep entries if either the ability name or source name is known.
    local unknownAbility = not abilityName or abilityName == "" or abilityName == "Unknown"
    local unknownSource = not sourceName or sourceName == "" or sourceName == "Unknown" or sourceName == "?"
    if unknownAbility and unknownSource then return end

    local segment = DataCollection.currentSegment
    if not segment then return end
    CaptureBossNames(segment, true)
    local part = GetCurrentPart(segment, abilityId, true)
    segment.totalCombatEvents = segment.totalCombatEvents + 1
    part.totalCombatEvents = part.totalCombatEvents + 1
    local entry = GetOrCreateEntry(part.combat, abilityId, abilityName)
    entry.count = entry.count + 1
    AddCount(entry.results, result)
    AddCount(entry.sources, sourceName)
    AddCount(entry.targets, targetName)

    entry.lastHitValue = hitValue
    entry.lastDamageType = damageType
    entry.lastPowerType = powerType
    entry.lastSourceType = sourceType
    entry.lastTargetType = targetType
    entry.lastIsError = isError
    entry.lastLog = log
    entry.lastSourceUnitId = sourceUnitId
    entry.lastTargetUnitId = targetUnitId
    entry.lastOverflow = overflow
    SavePersistentData()
end

local function OnEffectChanged(
    eventCode, changeType, effectSlot, effectName, unitTag,
    beginTime, endTime, stackCount, iconName, buffType,
    effectType, abilityType, statusEffectType, unitName,
    unitId, abilityId, sourceType
)
    if not DataCollection.active then return end
    if not abilityId or abilityId == 0 then return end
    if IsBlacklistedAbility(effectName) then return end
    -- EVENT_EFFECT_CHANGED provides sourceType (PLAYER/GROUP/etc.) but its
    -- unitName/unitId identify the affected unit, not the effect's caster.
    if sourceType == COMBAT_UNIT_TYPE_PLAYER
        or sourceType == COMBAT_UNIT_TYPE_GROUP then
        return
    end

    local segment = DataCollection.currentSegment
    if not segment then return end
    local part = GetCurrentPart(segment, abilityId, false)
    segment.totalEffectEvents = segment.totalEffectEvents + 1
    part.totalEffectEvents = part.totalEffectEvents + 1
    local entry = GetOrCreateEntry(part.effects, abilityId, effectName)
    entry.count = entry.count + 1
    AddCount(entry.changes, changeType)
    AddCount(entry.unitTags, unitTag)
    AddCount(entry.units, unitName)

    entry.lastBeginTime = beginTime
    entry.lastEndTime = endTime
    entry.lastDuration = (beginTime and endTime and endTime > beginTime) and (endTime - beginTime) or 0
    entry.lastStackCount = stackCount
    entry.lastIcon = iconName
    entry.lastBuffType = buffType
    entry.lastEffectType = effectType
    entry.lastAbilityType = abilityType
    entry.lastStatusEffectType = statusEffectType
    entry.lastUnitId = unitId
    entry.lastSourceType = sourceType
    SavePersistentData()
end

-- Track boss health milestones in 10% steps. This event stores data only; it does not print during recording.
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

    local maximum = effectiveMaxValue or maxValue
    if not maximum or maximum <= 0 or not value then return end
    local percent = math.floor((value / maximum) * 100 + 0.5)
    local bossName = GetUnitName(unitTag)
    if not bossName or bossName == "" then bossName = unitTag end

    CaptureBossNames(segment, true)
    local part = segment.parts[#segment.parts]
    part.bossNames[bossName] = true
    segment.bossNames[bossName] = true

    local previous = segment.bossHealthPercent[unitTag]
    if previous then
        -- Record every 10% milestone crossed while health is falling.
        local nextThreshold = math.floor((previous - 1) / 10) * 10
        while nextThreshold >= 10 and percent <= nextThreshold do
            table.insert(part.healthEvents, {
                boss = bossName,
                percent = nextThreshold,
                label = "BOSS HEALTH",
                count = 1,
            })
            nextThreshold = nextThreshold - 10
        end
    else
        -- Store the first observed health percentage for each boss as its
        -- initial health record, including bosses that appear mid-fight.
        table.insert(part.healthEvents, {
            boss = bossName,
            percent = percent,
            label = "BOSS HEALTH",
            count = 1,
        })
    end
    segment.bossHealthPercent[unitTag] = percent
    SavePersistentData()
end

-- Print message to chat box
local function printMessage(msg)
    local chat = LibChatMessage(appName, "MA")
    chat:Print(msg)
end

local function PrintLine(message)
    printMessage(message)
end


local function GetNamesForPrint(nameStore)
    local names = {}
    for name in pairs(nameStore or {}) do
        if name and name ~= "" and name ~= "?" and name ~= "Unknown" then
            table.insert(names, tostring(name))
        end
    end
    table.sort(names)
    return #names > 0 and table.concat(names, ", ") or "Unknown"
end

local function PrintStore(eventPrefix, title, store, isCombat)
    PrintLine(title .. " (" .. CountEntries(store) .. " unique IDs)")
    for abilityId, entry in pairs(store) do
        local sourceNames
        local targetNames

        if isCombat then
            sourceNames = GetNamesForPrint(entry.sources)
            targetNames = GetNamesForPrint(entry.targets)
        else
            -- EVENT_EFFECT_CHANGED identifies the affected unit (unitName),
            -- but does not provide the effect caster's character name.
            sourceNames = "Unknown"
            targetNames = GetNamesForPrint(entry.units)
        end

        PrintLine(string.format(
            "%s | ID %d | %s | %s | %s | Events %d",
            eventPrefix,
            abilityId,
            entry.name or "Unknown",
            sourceNames,
            targetNames,
            entry.count or 0
        ))
    end
end

local function StartCollection()
    if DataCollection.active then
        PrintLine("Recording is already active. Use /dc stop to save this section.")
        return
    end

    BuildGroupSourceLookup()

    local sectionNumber = DataCollection.nextSectionNumber
    DataCollection.currentSegment = {
        number = sectionNumber,
        parts = { CreatePart() },
        totalCombatEvents = 0,
        totalEffectEvents = 0,
        groupSourceCount = DataCollection.groupSourceCount,
        bossNames = {},
        bossHealthPercent = {},
    }

    CaptureBossNames(DataCollection.currentSegment, false)
    DataCollection.active = true
    EVENT_MANAGER:RegisterForEvent(DataCollection.name .. "_Combat", EVENT_COMBAT_EVENT, OnCombatEvent)
    EVENT_MANAGER:RegisterForEvent(DataCollection.name .. "_Effects", EVENT_EFFECT_CHANGED, OnEffectChanged)
    EVENT_MANAGER:RegisterForEvent(DataCollection.name .. "_BossHealth", EVENT_UNIT_ATTRIBUTE_UPDATE, OnUnitAttributeUpdate)
    PrintLine("Recording Section " .. sectionNumber .. ".1 started. Use /dc stop to save it.")

    -- Advance the circular slot for the next recording. After Section 20,
    -- the next recording returns to Section 1 and overwrites its old data.
    DataCollection.nextSectionNumber = (sectionNumber % MAX_SECTIONS) + 1
    SavePersistentData()
end

local function StopCollection()
    if not DataCollection.active then
        PrintLine("Recording is not active.")
        return
    end

    DataCollection.active = false
    EVENT_MANAGER:UnregisterForEvent(DataCollection.name .. "_Combat", EVENT_COMBAT_EVENT)
    EVENT_MANAGER:UnregisterForEvent(DataCollection.name .. "_Effects", EVENT_EFFECT_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(DataCollection.name .. "_BossHealth", EVENT_UNIT_ATTRIBUTE_UPDATE)

    local segment = DataCollection.currentSegment
    if segment then
        DataCollection.segments[segment.number] = segment
        -- Stop only confirms; printing the captured data is handled by /dc print x.x.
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

local function PrintPart(segmentNumber, partNumber)
    local segment = DataCollection.segments[segmentNumber]
    if not segment then
        PrintLine("No saved Section " .. tostring(segmentNumber) .. ". Use /dc sections to list saved sections.")
        return
    end

    local part = segment.parts[partNumber]
    if not part then
        PrintLine("No saved part " .. tostring(segmentNumber) .. "." .. tostring(partNumber) .. ". Use /dc sections to list saved parts.")
        return
    end

    local label = tostring(segment.number) .. "." .. tostring(partNumber)
    local bossNames = {}
    local namesToPrint = part.bossNames or {}
    if next(namesToPrint) == nil then namesToPrint = segment.bossNames or {} end
    for name in pairs(namesToPrint) do table.insert(bossNames, name) end
    table.sort(bossNames)
    if #bossNames > 0 then PrintLine("BOSS: " .. table.concat(bossNames, ", ")) end
    PrintLine(string.format(
        "===== SECTION %s | Combat events %d | Effect events %d =====",
        label, part.totalCombatEvents, part.totalEffectEvents
    ))
    PrintStore("CE", "COMBAT ABILITIES", part.combat, true)
    if #part.healthEvents > 0 then
        PrintLine("BOSS HEALTH MILESTONES")
        for _, healthEvent in ipairs(part.healthEvents) do
            if healthEvent.label == "BOSS DETECTED" then
                PrintLine("BOSS DETECTED | " .. healthEvent.boss)
            else
                PrintLine(string.format("BOSS HEALTH | %s | %d%%", healthEvent.boss, healthEvent.percent))
            end
        end
    end
    PrintStore("EE", "EFFECT / BUFF IDS", part.effects, false)
    PrintLine("===== END SECTION " .. label .. " =====")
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

    -- false disables the header tab bar entirely (and its L1/R1 prompts).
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

local function AddStoreToReport(lines, heading, store, isCombat)
    table.insert(lines, heading .. " (" .. CountEntries(store) .. " unique IDs)")
    local ids = {}
    for id in pairs(store or {}) do table.insert(ids, id) end
    table.sort(ids)
    for _, abilityId in ipairs(ids) do
        local entry = store[abilityId]
        local sources = isCombat and GetNamesForPrint(entry.sources) or "Unknown"
        local targets = isCombat and GetNamesForPrint(entry.targets) or GetNamesForPrint(entry.units)
        table.insert(lines, string.format("ID %d | %s | Source: %s | Target: %s | Events: %d",
            abilityId, entry.name or "Unknown", sources, targets, entry.count or 0))
    end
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
    local lines = { string.format("DATA COLLECTION - SECTION %d.%d", sectionNumber, partIndex),
        string.format("Total combat events: %d | Total effect events: %d", part.totalCombatEvents or 0, part.totalEffectEvents or 0), "" }
    local bossNames = {}
    for name in pairs(section.bossNames or {}) do table.insert(bossNames, name) end
    table.sort(bossNames)
    if #bossNames > 0 then table.insert(lines, "BOSSES: " .. table.concat(bossNames, ", ")); table.insert(lines, "") end
    table.insert(lines, string.format("===== PART %d.%d =====", sectionNumber, partIndex))
    AddStoreToReport(lines, "COMBAT ABILITIES", part.combat or {}, true)
    if #(part.healthEvents or {}) > 0 then
        table.insert(lines, "BOSS HEALTH MILESTONES")
        for _, event in ipairs(part.healthEvents) do
            if event.label == "BOSS DETECTED" then table.insert(lines, "BOSS DETECTED | " .. tostring(event.boss))
            else table.insert(lines, string.format("BOSS HEALTH | %s | %d%%", tostring(event.boss), tonumber(event.percent) or 0)) end
        end
    end
    AddStoreToReport(lines, "EFFECT / BUFF IDS", part.effects or {}, false)
    self.title:SetText(string.format("Section %d.%d - Recorded Data", sectionNumber, partIndex))
    self.report:SetText(table.concat(lines, "\n"))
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

local function ShowStatus()
    PrintLine(string.format(
        "%s | saved sections: %d/%d | next section: %d",
        DataCollection.active and ("RECORDING SECTION " .. DataCollection.currentSegment.number .. "." .. #DataCollection.currentSegment.parts) or "STOPPED",
        CountSavedSections(),
        MAX_SECTIONS,
        DataCollection.nextSectionNumber
    ))
end

SLASH_COMMANDS["/dc"] = function(argument)
    argument = (argument or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")

    if argument == "start" then
        StartCollection()
    elseif argument == "stop" then
        StopCollection()
    elseif argument == "sections" then
        ShowSections()
    elseif argument:match("^print%s+%d+%.%d+$") then
        local segmentNumber, partNumber = argument:match("^print%s+(%d+)%.(%d+)$")
        PrintPart(tonumber(segmentNumber), tonumber(partNumber))
    elseif argument == "print" or argument:match("^print%s+") then
        PrintLine("Print one part only. Example: /dc print 1.1 or /dc print 3.2")
    elseif argument == "delete" then
        DeleteAllData()
    elseif argument == "status" then
        ShowStatus()
    else
        PrintLine("Commands: /dc start | stop | sections | print <section.part> | delete | status")
    end
end

local function OnAddonLoaded(eventCode, addonName)
    if addonName ~= DataCollection.name then return end
    EVENT_MANAGER:UnregisterForEvent(DataCollection.name, EVENT_ADD_ON_LOADED)

    -- Load persistent recordings using ESO's SavedVars API, as Riposte Tracker
    -- does. The Journal reads DataCollection.segments, so restore that table
    -- from the loaded SavedVariables before registering the Journal entry.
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

    -- A reload can interrupt an active recording. Preserve its current data
    -- as a completed section, then clear the active recording state.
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
    PrintLine("Loaded. Type /dc start to begin recording Section 1.1 (up to 20 recordings; 100 unique combat IDs per part).")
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
