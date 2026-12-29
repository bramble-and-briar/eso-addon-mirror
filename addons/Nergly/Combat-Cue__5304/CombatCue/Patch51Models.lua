CombatCue = CombatCue or {}
local CombatCue = CombatCue
-- Update 51 templates. Amounts come from the live tooltip, never fixed gear values.
-- These are estimates and require the matching English tooltip wording.
CombatCue.Patch51 = { schemaVersion = 105 }
local skillProcAt = {}
local crystalWeapon = {}
local imbueWeapon = {}
local seedCast = {}
local meditationAt
function CombatCue.Patch51.MeditationActive(now)
    return meditationAt ~= nil and now >= meditationAt and now - meditationAt < 2.5
end
function CombatCue.Patch51.ToggleMeditation(now)
    if CombatCue.Patch51.MeditationActive(now) then meditationAt = nil else meditationAt = now end
end
function CombatCue.Patch51.ObserveMeditation(name, now, faded)
    name = string.lower(name or "")
    if name ~= "meditate" and name ~= "deep thoughts" and name ~= "introspection" then return end
    meditationAt = not faded and now or nil
end
function CombatCue.Patch51.ObserveSeedCast(id, now)
    if CombatCue.Patch51.Family(id) ~= "healing-seed" then return end
    local budding = id == 85840 or id == 93805 or id == 93806 or id == 93807
    if budding and seedCast.id == id and seedCast.at and now >= seedCast.at and now < seedCast.at + 6 then
        seedCast = {}
    else
        seedCast = { id = id, at = now }
    end
end
function CombatCue.Patch51.SeedUsed(id)
    return seedCast.id == id and seedCast.at or nil
end
function CombatCue.Patch51.ResetSeed() seedCast = {} end
function CombatCue.Patch51.ObserveWeaponCast(id, now, ultimate)
    if CombatCue.Patch51.Family(id) == "imbue-weapon" then imbueWeapon = { id = id, at = now } end
    if not ultimate then crystalWeapon.discountAt = nil end
    if CombatCue.Patch51.Family(id) == "crystal-weapon" then
        crystalWeapon = { id = id, at = now, hits = 0, discountAt = now }
    end
end
function CombatCue.Patch51.ObserveImbueWeave(now)
    if imbueWeapon.at and now >= imbueWeapon.at and now < imbueWeapon.at + 6 then imbueWeapon.spent = true end
end
function CombatCue.Patch51.ObserveWeaponHit(id, now, target)
    if CombatCue.Patch51.Family(id) == "imbue-weapon" then CombatCue.Patch51.ObserveImbueWeave(now) end
    if CombatCue.Patch51.Family(id) ~= "crystal-weapon" or not crystalWeapon.at
        or now < crystalWeapon.at or now >= crystalWeapon.at + 6 then return end
    crystalWeapon.hits = math.min(3, (crystalWeapon.hits or 0) + 1)
    crystalWeapon.hitAt, crystalWeapon.target = now, target
end
function CombatCue.Patch51.NormalizeWeaponCost(action, now)
    if not action or action.isUltimate or not crystalWeapon.discountAt
        or now < crystalWeapon.discountAt or now >= crystalWeapon.discountAt + 3 then return end
    for pool, cost in pairs(action.costs or {}) do
        if pool ~= "ultimate" then action.costs[pool] = cost / 0.9 end
    end
end
function CombatCue.Patch51.ResetWeaponObservation() crystalWeapon, imbueWeapon = {}, {} end
function CombatCue.Patch51.ObserveProc(name, now)
    name = string.lower(name or "")
    if name == "critical surge" or name == "igneous weapons" or name == "molten weapons" or name == "molten armaments" or name == "siphoning strikes"
        or name == "leeching strikes" or name == "siphoning attacks" then skillProcAt[name] = now end
end
function CombatCue.Patch51.ObserveScholarship(name, now)
    name = string.lower(name or "")
    if name == "inspired scholarship" or name == "tome-bearer's inspiration" or name == "recuperative treatise" then
        skillProcAt[name] = now
    end
end
function CombatCue.Patch51.ResetProcObservations() skillProcAt = {}; CombatCue.Patch51.ResetWeaponObservation() end
function CombatCue.Patch51.PrepareProc(proc, now)
    if not proc then return end
    proc.readyAt = math.max(0, (skillProcAt[proc.name] or -math.huge) + proc.cooldown - now)
end
local P = CombatCue.Patch51
local lashGates = {}
function P.ResetLashGates() lashGates = {} end
function P.RestoreLashGates(snapshot, names, now)
    for _, name in ipairs({ "volcanic whip", "power lash" }) do
        local visible = names and names[name]
        if visible and visible.stacks and visible.stacks > 0 and visible.remaining and visible.remaining > 0 then
            lashGates[name] = math.max(lashGates[name] or 0, now + math.min(20, visible.remaining))
        end
        if lashGates[name] and lashGates[name] > now then
            snapshot.stacks["cooldown:name:" .. name] = { count = 1, expires = lashGates[name] - now }
        end
    end
end
function P.SummonerDiscount(description)
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local percent = tonumber(text:match("spirit mender by%s+([%d%.]+)%%"))
    if percent and percent >= 1 and percent <= 50 then return percent / 100 end
end
function P.SummonerCostBuff(duration, reduction)
    return { kind = "buff", key = "summoners-armor:cost", trackName = "summoner's armor", duration = duration,
        costReduction = reduction, costFamilies = { blastbones = true, ["skeletal-mage"] = true, ["spirit-mender"] = true } }
end
local groups = {}
local surpriseAt
function P.ObserveSurprise(id, now)
    if id ~= 25260 and id ~= 36226 and id ~= 36230 and id ~= 36234 then return end
    if not surpriseAt or now >= surpriseAt + 3 then surpriseAt = now end
end
function P.SurpriseReady(now) return surpriseAt and math.max(0, surpriseAt + 3 - now) or 0 end
function P.ResetSurprise() surpriseAt = nil end
-- Cast timestamps are an estimate of a successful hit on the current target.
function P.RestoreFury(snapshot, action, used, now)
    local rule = action and action.effects and action.effects[1] and action.effects[1].onHitFury
    if not rule or not used or used > now then return end
    local age = now - used
    snapshot.effects = snapshot.effects or {}
    if age < rule.window and (snapshot.target.health or 1) > rule.threshold then
        snapshot.effects["skill:fury:mark"] = { expires = rule.window - age, target = true,
            furyMark = { threshold = rule.threshold, explosion = rule.explosion, sourceId = action.id, multiplier = 1 } }
    end
    if rule.refund and age < rule.refundWindow then
        snapshot.effects["skill:fury:refund"] = { expires = rule.refundWindow - age, target = true,
            sourceId = action.id, component = { onTargetDeath = { magicka = rule.refund } } }
    end
end
-- Clench's behavior depends on the staff on the ability's own bar. Require an
-- explicit frost hit and taunt in the tooltip before forecasting a frost taunt.
local clenchIds = { [38984] = true, [40977] = true, [40995] = true, [41006] = true,
    [38985] = true, [40984] = true, [40996] = true, [41009] = true,
    [38993] = true, [40991] = true, [41003] = true, [41016] = true }
local frostClenchIds = { [38989] = true, [40988] = true, [41000] = true, [41013] = true }
function P.IsRunicTaunt(id)
    local family = groups[id]
    return family == "runic-jolt" or family == "runic-sunder" or family == "runic-embrace"
end
function P.RunicMitigation(id, description)
    if not P.IsRunicTaunt(id) then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local value = tonumber(text:match("while slotted, damage taken is reduced by%s+([%d%.]+)%% per active crux"))
    if value and value > 0 and value <= 5 then return value / 100 end
end
function P.IsClench(id) return clenchIds[id] == true or frostClenchIds[id] == true end
function P.ClenchKind(id, frost, description)
    if not P.IsClench(id) then return nil end
    if not frost then return frostClenchIds[id] and "ignore" or "spammable" end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    if (text:find("frost damage", 1, true) and text:find("taunt", 1, true))
        or (text:find("frost clench deals", 1, true) and text:find("taunts the enemy", 1, true)) then return "taunt" end
    return "ignore"
end
-- The 12.1.6 and 12.1.7 ESOUI releases share API 101051 and identical
-- API documentation. Their UI Lua differs only in localization files.
local supportedReleases = { ["12.1.6"] = true, ["12.1.7"] = true }
local function readVersion(fn)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn)
    return ok and type(value) == "string" and value or nil
end
function P.ClientVersions()
    return readVersion(GetESOVersionString), readVersion(GetESOFullVersionString)
end
function P.Compatibility(api, version, fullVersion)
    if api ~= 101051 then return false, "API version differs from 101051" end
    local release = type(version) == "string" and version:match("(%d+%.%d+%.%d+)")
    if not release then
        release = type(fullVersion) == "string" and fullVersion:match("(%d+%.%d+%.%d+)")
    end
    if not release then return false, "client release is unavailable or unrecognized" end
    if not supportedReleases[release] then return false, "client release is not supported: " .. release end
    return true
end
-- Representative IDs are checked against the Update 51 UESP skill data.
-- Timing and interpretation remain provisional until verified in the client.
local sources = {
    ["bone-shield"] = { 39369, "Bone Shield", "The shield amount and duration are estimated. Ally synergies remain unscored." },
    ["volendrung-cyclone"] = { 116096, "Ruinous Cyclone", "Channel ticks and nearby target coverage are estimated." },
    ["volendrung-sundering"] = { 117985, "Sundering Swing", "Structure damage requires the manual structure assumption." },
    ["volendrung-charge"] = { 117979, "Accursed Charge", "The direct hit is estimated. Movement and control are unscored." },
    ["volendrung-vengeance"] = { 116094, "Malacath's Vengeance", "The single-target hit is estimated." },
    ["volendrung-rebuke"] = { 116093, "Rourken's Rebuke", "The frontal hit is estimated. Knockback is unscored." },
    ["guard-bond"] = { 61511, "Guard", "Ally damage redistribution requires a declared bond and incoming damage estimate." },
    ["siege-shield"] = { 38570, "Siege Shield", "Personal mitigation uses a declared siege damage share and field coverage." },
    ballista = { 85451, "Ballista", "Turret ticks and their target are estimated." },
    ["scatter-shot"] = { 28879, "Scatter Shot", "The direct hit is estimated. Knockback and interruption are unscored." },
    ["berserker-strike"] = { 83216, "Berserker Strike", "Direct damage and morph-specific resistance effects are estimated." },
    ["mend-wounds"] = { 103543, "Mend Wounds", "The persistent toggle replaces weapon attacks with manually aimed ally heals. Heavy ticks restore Magicka on successful healing. Mend Spirit grants Major Resolve and Symbiosis heals the caster. Target selection and toggle detection remain estimates." },
    ["mist-form"] = { 32986, "Mist Form", "The brief projectile guard uses estimated incoming hit frequency. Elusive Mist grants movement and area protection; Blood Mist adds damage-linked healing. Recasts cost more within four seconds." },
    ["blood-frenzy"] = { 132141, "Blood Frenzy", "The toggle forecasts increasing Health costs and Weapon and Spell Damage. Sated Fury returns a portion of tracked Health costs on manual deactivation. Tick phase and cost modifiers need live verification." },
    pounce = { 42110, "Pounce", "Pounce and Carnage are range-dependent forms. A user range assumption selects the form. Carnage uses health-scaled periodic damage. Brutal Carnage extends on recast. Feral resource returns are estimated." },
    ["claw-fury"] = { 58864, "Claw Fury", "The channel uses thirteen estimated direct hits. Healing and Blood Hunger trigger at most once per second. Initial stacks scale damage and all stacks are consumed on completion. Fury is unscored." },
    claws = { 58855, "Rending Claws", "A frontal hit and periodic bleed use separate status chances. Player targets use the shorter, reduced bleed. Bloodclaws heals and generates Blood Hunger per estimated enemy hit." },
    hircine = { 58310, "Hircine's Bounty", "The heal and stamina return are modeled after cast. Stamina scales with post-heal Health. Rage's damage tradeoff scales with current Health. Fury and slotted-only bonuses require separate handling." },
    roar = { 32633, "Roar", "Blood Hunger generation is modeled with a provisional four-stack ceiling. Fear, Off Balance and ally synergies are excluded. Ferocious Roar grants Major Courage; Deafening Roar applies Major Cowardice and Major Maim." },
    gnash = { 58405, "Gnash", "Two hits are separated by an estimated 0.4 seconds. The second hit executes below 25% Health. Blood Hunger is consumed on cast; Bloody Gnash retention is unscored." },
    ["rapid-fire"] = { 83465, "Rapid Fire", "The four-second channel uses ten estimated direct hits. Toxic Barrage adds delayed poison damage. Tick timing and live attribution require verification." },
    ["inner-fire"] = { 39475, "Inner Fire", "The ranged hit taunts the target. Inner Beast adds Minor Maim and Minor Vulnerability. The ally Radiate synergy is unscored." },
    whirlwind = { 28591, "Whirlwind", "Area damage scales below half target Health. Whirling Blades has a stronger execute. Nearby enemies use the selected target's health as an estimate." },
    puncture = { 28306, "Puncture", "A physical hit applies taunt and Major Breach. Pierce Armor also applies Minor Breach. Ransack grants Minor Protection." },
    ["rune-cage"] = { 24578, "Rune Cage", "Delayed damage requires the target to remain stunned for the full duration. Forecasting is opt-in and control immunity is unobserved." },
    ["vampiric-drain"] = { 40134583, "Vampiric Drain", "Three direct-damage channel ticks heal a fraction of missing Health. Drain Vigor restores missing Stamina and Exhilarating Drain grants Ultimate. Tick timing is estimated." },
    eviscerate = { 41866, "Eviscerate", "Magic damage scales with missing player Health and applies Hemorrhaging. Arterial Burst guarantees critical hits below half Health. Blood for Blood costs Health and has stronger scaling. Ally healing lockout is unscored." },
    ["defensive-posture"] = { 41351, "Defensive Posture", "Self shield scales with maximum Health. Defensive Stance improves block while slotted with a shield. Absorb Missile heals on an estimated projectile hit. Reflection is unscored." },
    ["steadfast-ward"] = { 41310, "Steadfast Ward", "The shield targets the caster or the lowest-health ally. Self shield size estimates missing Health. Ward Ally always shields the caster. Healing Ward heals from remaining shield strength each second. Ally outcomes are unscored." },
    ["natures-grasp"] = { 93934, "Nature's Grasp", "Targeted ally healing uses the lowest observed group member as an aiming estimate. Nature's Embrace also heals the caster. Bursting Vines can return Ultimate on a low-health ally. Movement is unscored." },
    ["scion"] = { 41920, "Blood Scion", "The transformation increases maximum resources, restores Health and heals from damage. Swarming Scion adds periodic area damage. Position and Vampire stage effects are unscored." },
    ["undo"] = { 40103478, "Undo", "Undo, Precognition and Temporal Guard reset Health, Magicka and Stamina to their four-second history. Position and crowd-control effects are unscored." },
    ["meditate"] = { 40103492, "Meditate", "A bounded three-second toggle forecast estimates self healing and both resource returns. Deep Thoughts increases resource recovery. Introspection ramps healing. The player must toggle off manually." },
    ["soul-strike"] = { 43093, "Soul Strike", "The direct-damage channel uses estimated one-second ticks. Soul Assault extends the channel. Shatter Soul adds an area explosion on completion. Disabling immunity and reveal are unscored." },
    ["impulse"] = { 42957, "Impulse", "Elemental variants use fire Afterburn against Burning targets, frost protection or shock scaling by targets hit. Ground and nearby coverage are estimated." },
    ["pulsar"] = { 42996, "Pulsar", "Elemental variants add Afterburn, Minor Protection or target-count scaling. Minor Mangle's maximum-Health reduction is unscored." },
    ["elemental-ring"] = { 42975, "Elemental Ring", "The ranged area morph uses elemental Afterburn, Minor Protection or target-count scaling. Additional targets' Burning states are unknown." },
    ["elemental-rage"] = { 86510, "Elemental Rage", "A delayed ground storm deals periodic elemental damage. Fire increases damage and shock extends duration. Frost immobilization is unscored. The first tick and ground occupancy are estimated." },
    ["destructive-clench"] = { 41006, "Destructive Clench", "Elemental variants guarantee the initial status. Shock adds an area hit. Frost taunts and applies Major Maim. Generic elemental scaling and rank duration are estimated." },
    ["destructive-touch"] = { 40964, "Destructive Touch", "A direct elemental hit guarantees its status effect. Target damage over time is estimated at two-second intervals. Frost initial damage is adjusted for generic tooltips." },
    ["destructive-reach"] = { 41047, "Destructive Reach", "The extended-range morph uses the same elemental hit and target damage over time. Rank costs come from the live slot." },
    ["onslaught"] = { 86284, "Onslaught", "The initial hit ignores resistance. Direct attacks gain estimated penetration from the initial target and Critical Chance while Battle Spirit is inactive." },
    ["panacea"] = { 86425, "Panacea", "The restorative swirl heals one low-Health recipient per estimated tick. Light's Champion grants Major Force to healed recipients." },
    ["shield-charge"] = { 41512, "Shield Charge", "The physical hit and brief free automatic block are modeled. Stun and travel distance are unscored." },
    ["shield-wall"] = { 86322, "Shield Wall", "Automatic free blocking uses the declared blockable share. Spell Wall prevents observed projectile damage without scoring reflected damage. Shield Discipline discounts One Hand and Shield abilities." },
    ["power-bash"] = { 41435, "Power Bash", "Physical Bash damage. Reverberating Bash adds a delayed hit when full stun is assumed. Power Slam consumes an observed Resentment cost discount. Interrupts are unscored." },
    ["low-slash"] = { 41394, "Low Slash", "The hit applies Minor Maim. Deep Slash affects nearby enemies and snares them. Heroic Slash grants Minor Heroism. Snare and enemy interruption are unscored." },
    ["imbue-weapon"] = { 103483, "Imbue Weapon", "The next light or heavy attack delivers the infused hit. Weapon-attack damage increases for six seconds. Elemental Weapon averages three status choices. Crushing Weapon applies Major Breach." },
    accelerate = { 103503, "Accelerate", "Major Expedition and Minor Force have separate durations. Channeled Acceleration adds a cast time. Race Against Time's snare removal and immunity are unscored." },
    ["silver-leash"] = { 42696, "Silver Leash", "The physical hit and conditional taunt are modeled. An existing observed or projected taunt is preserved. Pull and snare are unscored." },
    ["evil-hunter"] = { 42624, "Evil Hunter", "The active increases stamina-costing Fighters Guild ability damage for 20 seconds. Major Savagery is slotted. Stealth detection is unscored." },
    ["silver-bolts"] = { 42655, "Silver Bolts", "The initial physical hit is modeled. Silver Shards fires reduced-damage bolts at observed nearby enemies. Secondary range and targets remain estimates." },
    ["protection-circle"] = { 42509, "Circle of Protection", "Minor Protection and Minor Endurance are forecast while the caster stays in the rune. Ring of Preservation adds periodic self healing. Turn Evil fear and ally benefits are unscored." },
    ["tangling-webs"] = { 43477, "Tangling Webs", "The initial area hit is modeled. The delayed explosion requires the target to remain in the webs. Ally synergies are unscored." },
    ["blood-altar"] = { 43251, "Blood Altar", "The ground fountain applies Minor Lifesteal while the target remains in range. Sanguine Altar extends duration. Ally synergies remain unscored." },
    ["force-siphon"] = { 31531, "Force Siphon", "Lifesteal and Magickasteal reward the attacking player. Quick Siphon grants the caster Minor Expedition on a hit. Ally outcomes are unscored." },
    ["regeneration"] = { 28536, "Regeneration", "A cast-time heal selects a recipient for subsequent ticks. Rapid Regeneration scales with missing health. Radiating Regeneration estimates up to three recipients. Live restoration only follows an observed self buff." },
    ["grand-healing"] = { 28385, "Grand Healing", "Ground healing uses estimated one-second ticks and coverage. Illustrious Healing lasts longer. Healing Springs recovery is unscored until affected-target counts can be measured." },
    ["restoration-blessing"] = { 37243, "Blessing of Protection", "The frontal heal and the caster's Minor Resolve are modeled. Blessing of Restoration extends Resolve. Combat Prayer also grants Minor Berserk. Ally buffs are unscored." },
    ["purge"] = { 38571, "Purge", "Self cleanses use observed eligible negative effects. Cleanse heals the caster per removed effect. Ally outcomes are unscored." },
    ["war-horn"] = { 38563, "War Horn", "The caster gains maximum Magicka and Stamina. Aggressive Horn adds Major Force and Sturdy Horn adds Critical Resistance. Ally effects are unscored." },
    ["barrier"] = { 38573, "Barrier", "Resource-scaled wards protect the caster and observed group members. Ally coverage and absorption use estimated range and net Health loss. Reviving Barrier adds healing over time. Replenishing Barrier returns Magicka when the caster's ward ends." },
    ["frozen-gate"] = { 86175, "Frozen Gate", "An assumed trigger after arming deals Frost Damage. Frozen Device also applies Major Maim. Teleports and ally synergies are unscored." },
overload = { 24785, "Overload", "Toggle and attack costs are estimated. Heavy channels require opt-in forecasting. Concealment is unscored." },
    ["grasp"] = { 115177, "Grave Grasp", "A selected frontal patch estimates Maim or Frost damage. Ghostly Embrace adds Chilled, periodic damage or a corpse according to the patch." },
    ["encase"] = { 28025, "Encase", "Major Maim assumes the target is in the frontal area. Shattering Spines adds a delayed hit on the encased target; immobilization is unscored." },
    ["uncanny-rune"] = { 185921, "Rune of Uncanny Adoration", "The delayed Minor Vulnerability is modeled. Charm and movement are unscored." },
    ["daedric-mine"] = { 24828, "Daedric Mines", "Mine triggers require an explicit placement assumption. Arming, remaining mines and target cooldown are estimated." },
    ["pull-chain"] = { 20492, "Chains of Flame", "Burning, taunt and Dominance Cowardice are modeled. The refund requires an explicit unpullable-target assumption." },
    ["templar-charge"] = { 22149, "Focused Charge", "Damage, taunt and Major Protection are modeled. Toppling applies Off Balance; interrupt and movement outcomes are unscored." },
    totem = { 115093, "Bone Totem", "Minor Protection and Major Cowardice use explicit area occupancy assumptions. Fear and ally synergies are unscored." },
    ["magma-fist"] = { 32205, "Magma Fist", "Heat Shock stacks increase damage taken on the selected target. A capped hit grants a time-limited bonus to the next Magma Fist." },
    ["goliath"] = { 115001, "Bone Goliath Transformation", "Temporary maximum Health and restoration, transformed weapon healing and Ravenous damage are modeled. Pummeling bash is estimated only for an explicitly configured manual bash plan." },
    ["crystallized-shield"] = { 86138, "Crystallized Shield", "Projectile-only absorption uses the configured incoming projectile share and estimated hit timing. Three hits can grant Ultimate, Heroism or retaliation." },
    ["draconic-wings"] = { 33743, "Wing Buffet", "The wings reduce estimated projectile damage for six seconds and grant Major Expedition. Protect the Brood also grants Minor Protection. Knockback and ally mitigation are unscored." },
    ["vibrant-shroud"] = { 30107, "Vibrant Shroud", "The shroud heals the caster and nearby allies and grants Minor Vitality. Major Maim requires an explicit frontal-hit assumption." },
    ["negate-field"] = { 29861, "Suppression Field", "The morphs create a ground field that damages enemies or heals allies. Base Negate Magic estimates a short NPC stun. Silence and enemy area suppression are unscored." },
    ["gibbering-shield"] = { 183676, "Gibbering Shield", "The shield absorbs a percentage of incoming damage. Base and Sanctum release absorbed damage over time. Shelter shields allies, whose benefit is unscored." },
    ["volcanic-ward"] = { 31820, "Volcanic Ward", "The caster receives an estimated resource-scaled shield and first-hit mitigation. When the shield breaks or expires it heals the caster. Ally selection and exact incoming hit timing are unverified." },
    ["hearthfire"] = { 29059, "Hearthfire", "Ground healing grants Minor Fortitude and Minor Heroism. Fire Keeper strengthens self healing and extends the buffs after leaving. Hearth and Home scales with Max Health and grants Major Protection while inside. Enemy slowing is unscored." },
    ["curative-beam"] = { 183537, "Remedy Cascade", "The healing channel uses estimated pulses and recurring resource costs. Curative Surge ramps over time and Cascading Fortune scales with missing health. Crux is spent on ally resource restoration, which is unscored." },
    ["chakram"] = { 183447, "Chakram Shields", "The caster receives an estimated shield. Destiny strengthens a recast and generates Crux. Tidal consumes Crux for healing based on the remaining shield. Ally selection is unscored." },
    ["guardian-special"] = { 85985, "Feral Guardian", "When the bear is assumed alive, the ultimate slot activates its single-target maul for 75 Ultimate. The execute bonus applies below 25% target health. The initial summon and automatic attacks are unscored." },
    ["pet-tormentor"] = { 24636, "Summon Twilight Tormentor", "The special empowers observed tormentor attacks against enemies above half health for twenty seconds. Other pets are unaffected. The pet must be alive." },
    ["pet-pulse"] = { 23304, "Summon Unstable Familiar", "The summoned familiar can pulse Shock Damage every two seconds for twenty seconds. Volatile Familiar stuns on the second hit. Pet position is assumed and crowd control is unscored." },
    ["pet-healing"] = { 24613, "Summon Winged Twilight", "When the pet is assumed summoned, its special heals a friendly target. Matriarch can heal two. Clannfear heals the caster based on maximum health. Pet health is unscored." },
    ["living-vines"] = { 93877, "Living Vines", "Self-targeted vines heal on estimated incoming hits. Living Trellis adds an expiration heal. Leeching Vines can mark the observed attacking target." },
    ["rite-of-passage"] = { 27396, "Rite of Passage", "Channel healing uses estimated one-second pulses. Remembrance grants Major Protection at channel start. Disable immunity is unscored." },
    ["healing-forest"] = { 93968, "Secluded Grove", "The initial smart heal and ground healing are estimated. Enchanted Forest can generate Ultimate on a low-health initial heal. Healing Thicket linger is opt-in." },
    ["healing-seed"] = { 93804, "Healing Seed", "Bloom and growth healing use estimated ground coverage. Budding Seeds can be reactivated; Harvest synergy is excluded. Corrupting Pollen assumes the target stays in the field only when enabled." },
    netch = { 86050, "Betty Netch", "The netch periodically cleanses one observed negative effect or grants a damage bonus. Blue and Bull Netch restore resources each second." },
    ["pariahs-resolve"] = { 116095, "Pariah's Resolve", "Volendrung grants Major Brutality, Major Endurance and Major Expedition. Snares and immobilization immunity are unscored." },
    ["time-stop"] = { 103488, "Time Stop", "Time Stop and Borrowed Time stun after a two-second channel. Time Freeze stuns after four seconds. Ground coverage uses the landing assumption. Slowing and healing absorption are unscored." },
    ["apocryphal-gate"] = { 183542, "Apocryphal Gate", "A portal grants Crux after manual traversal. Fleet-Footed Gate also grants Major Expedition. Traversal and ally synergy require a separate player action." },
    maneuver = { 46519, "Charging Maneuver", "Major and Minor Expedition are valued during a declared movement window. Retreating Maneuver's behind-damage reduction and group movement are unscored." },
    ["defensive-rune"] = { 30194, "Defensive Rune", "The next attacker triggers a delayed stun. Forecast value uses observed direct-hit rates from the selected target and assumes it is susceptible. Other attackers can consume the rune first." },
    ["rune-prison"] = { 30162, "Rune Prison", "A delayed stun is valued only when the player marks the target as susceptible. The short delay and utility are estimates." },
    mesmerize = { 128709, "Mesmerize", "A stun requires a susceptible target facing the caster. Facing is a manual assumption. Stupefy's snare is unscored." },
    resurrection = { 115410, "Reanimate", "The forecast assumes one observed dead group member is in the target area and accepts. Renewing Animation estimates resource returns. Animate Blastbones estimates nearby known corpse summons when the Blighted Blastbones tooltip is available." },
    glyphic = { 183709, "Vitalizing Glyphic", "The stationary glyphic heals and grants power in proportion to its Health. Forecasts start at the tooltip's initial Health. Later Health changes and proximity are unknown unless the player supplies an estimate. Glyphic of the Tides grants Major Protection at full Health." },
    domain = { 183555, "Arcanist's Domain", "Self buffs assume the caster remains inside the vortex. Reconstructive healing uses estimated tick timing and group coverage; Zenas's lingering duration is excluded." },
    ["superheated-ward"] = { 29032, "Superheated Ward", "Self shield strength scales with the higher maximum resource and is capped at half the caster's maximum health. Ally targeting is excluded." },
    ["runic-defense"] = { 185912, "Runic Defense", "Minor Protection is consumed by an estimated incoming hit below half health to heal. Runeguard of Freedom adds temporary armor with a cooldown." },
    chains = { 32229, "Chains of Devastation", "A hit applies Burning and grants Major Berserk and Major Evasion. Pulling and crowd control are unscored." },
    ["core-flame"] = { 33697, "Core of Flame", "The delayed blast follows three missing-resource returns. Heart of Flame also heals based on missing health. Tick phase is estimated; Soul of Flame's interrupt is unscored." },
    ["soul-shred"] = { 25091, "Soul Shred", "Soul Tether heals from damage and adds a range-dependent tether. Soul Siphon heals the group and grants Major Vitality. Ally synergies are excluded." },
    cripple = { 33326, "Cripple", "The damage-over-time tick interval is estimated. Debilitate uses the published 15% base Overcharged chance. Crippling Grasp adds an initial hit." },
    javelin = { 26158, "Piercing Javelin", "Javelin ignores armor. Aurora Javelin uses an assumed target distance for its damage bonus. Crowd control is not scored." },
    splash = { 23182, "Lightning Splash", "Ground damage is estimated from the listed tick interval. Conduit synergy is excluded." },
    sweep = { 22138, "Radial Sweep", "Crescent Sweep's frontal bonus uses an explicit assumption. Everlasting Sweep extends with observed enemy count." },
    ["arcanist-rune"] = { 185836, "The Imperfect Ring", "Rune damage uses estimated two-second ticks. Fulminating Rune adds a delayed explosion with a target-specific priming lockout. Runebreak belongs to allies and is excluded." },
    eye = { 189791, "The Unblinking Eye", "The beam deals periodic area damage. Languid Eye ramps linearly; Tide King's Gaze assumes the beam follows its target. Ground uptime and tick phase are estimated." },
    siphoning = { 37977, "Siphoning Strikes", "The active converts health to resources. Slotted damage-triggered healing and resource returns use a shared cooldown. Leeching Strikes reduces its next health cost through stacks." },
    cloak = { 36337, "Shadow Cloak", "Born From Shadow is estimated on activation. Shadowy Disguise grants one direct critical hit. Dark Cloak uses health-scaled healing and a declared block window." },
    ["drain-power"] = { 37928, "Drain Power", "Conditional weapon-power buffs require a hit. Sap Essence healing scales with observed enemy count. Power Extraction's Cowardice uses an assumed enemy scaling power." },
    inferno = { 34061, "Inferno", "Aura pulses use direct area damage. Incinerate's Burning chance and Cauterize's smart healing are estimated. Major Savagery persists while slotted." },
    scholarship = { 40185842, "Inspired Scholarship", "Arcanist-only hits trigger a timed extra hit and generate Crux when empty. Recuperative Treatise also restores resources. Pulse phase and attribution are estimated." },
    teleport = { 35871, "Teleport Strike", "The gap closer applies Minor Vulnerability. Lotus Fan estimates nearby targets and periodic damage. Ambush grants Empower and Minor Berserk." },
    path = { 37764, "Path of Darkness", "Movement and recovery buffs assume the caster remains in the path. Twisting Path damage and Refreshing Path group healing use estimated ground coverage." },
    swarm = { 86026, "Swarm", "Periodic damage, Minor Vulnerability and Fetcher Infection's alternating casts are estimated. Growing Swarm damages nearby secondary targets." },
    solar = { 24110, "Solar Flare", "Class-ability damage and Empower uptime are estimated. Dark Flare's secondary Defile targets are excluded." },
    fossilize = { 33921, "Fossilize", "Minor Breach and Vulnerability are modeled immediately. Shattering Rocks' delayed hit and heal assume the stun completes. Crowd-control immunity remains unknown." },
    ["death-scythe"] = { 115115, "Death Scythe", "Healing uses observed enemy counts and estimated health scaling. Hungry Scythe adds a healing over time effect. Ruinous Scythe's additional-target heal is estimated." },
    ["obsidian-shield"] = { 33866, "Obsidian Shield", "Self shields and Major Mending are modeled. Fragmented Shield uses an estimated resource scale and health cap. Ally shields require live verification." },
    magma = { 19982, "Magma Armor", "Per-hit damage caps use recent observed incoming hit sizes. Ultimate generation is suppressed during the modeled window. Magma Shell's ally shields are excluded." },
    standard = { 33963, "Dragonknight Standard", "The caster is assumed to remain inside the standard. Shifting Standard's placement and defile duration are estimated; ally synergy is excluded." },
    lash = { 23811, "Lava Whip", "Off Balance stack grants and empowered lash variants use estimated cooldowns. Flame Lash's monster bonus is modeled after an empowered cast." },
    dragonfire = { 34031, "Dragonfire Breath", "Cone coverage, breach application and channel ticks are estimated. Take Flight can maximize Engulfing Dragonfire's ramp." },
    ["take-flight"] = { 33668, "Take Flight", "Dragon Leap models area damage. Take Flight adds draconic fury, while Ferocious Leap adds a health-scaled shield. Crowd control is excluded." },
    fury = { 30319, "Mages' Fury", "Threshold detonation, nearby damage and Endless Fury kill refunds use estimated timing and observed target counts." },
    sunfire = { 24171, "Sun Fire", "Periodic tick timing is estimated. Reflective Light target coverage is estimated." },
    dive = { 86002, "Cutting Dive", "Bleed tick timing is estimated. Range-dependent Off Balance is excluded." },
    veiled = { 36234, "Surprise Attack", "Surprise Attack's three-second guaranteed critical window is estimated. Flanking and sneak bonuses are excluded." },
    whip = { 20805, "Molten Whip", "Seething Fury timing and PvP scaling are estimated." },
    trap = { 40382, "Barbed Trap", "Arming, trigger timing and bleed ticks are estimated. Immobilization and Hemorrhaging are excluded." },
    ["bound-armaments"] = { 24165, "Bound Armaments", "Light-attack stacks and the timing of up to four projectiles are estimated. Fully charged heavy attacks require visible stack reconciliation." },
    ["bound-armor"] = { 30418, "Bound Armor", "Block mitigation and slotted buffs are modeled. Resistance-based duration extensions and actual block timing require live verification." },
    ["lightning-form"] = { 30235, "Lightning Form", "Self-centered pulses and named buffs are modeled. Hurricane's growth and pulse phase are estimated." },
    ["rushed-ceremony"] = { 24204, "Rushed Ceremony", "Smart targeting, Breath of Life's second heal and Honor the Dead's resource return are estimated." },
    ["fungal-growth"] = { 93771, "Fungal Growth", "Group cone coverage and Soothing Spores' nearby ally bonus are estimated. Recovery buffs require a modeled effective heal." },
    ["bone-armor"] = { 40115206, "Bone Armor", "Self-corpse permission and its cooldown are projected after casting. Beckoning's pull and taunt are excluded." },
    runemend = { 40183261, "Runemend", "Three heal pulses use estimated timing and a locked smart target. Crux generation and conditional Heroism are estimated." },
    lotus = { 93908, "Lotus Flower", "Light and heavy attack healing is projected from successful weapon hits. Green Lotus target selection and fully charged heavy attacks are estimates." },
    fear = { 38065, "Aspect of Terror", "Major Cowardice is modeled for the selected target. Manifestation requires an assumed trap trigger. Fear and immunity are unscored." },
    ["crystal-weapon"] = { 47560, "Crystal Weapon", "The next three observed or projected weapon attacks deliver a larger first hit and smaller subsequent hits. Armor reduction and the next non-Ultimate cost discount are estimated." },
    ["winter-storm"] = { 86112, "Sleet Storm", "Area pulses and Major Protection are estimated. Northern Storm adds a timed damage bonus, reduced under Battle Spirit. Permafrost applies Chilled." },
    ["arctic-wind"] = { 86151, "Arctic Wind", "Health-scaled healing and periodic ticks are estimated. Arctic Blast adds area damage and stuns; its no-hit heal is unscored. Polar Wind uses observed group health." },
    ["dragon-blood"] = { 33619, "Dragon Blood", "Missing-health healing uses a linear estimate. Elder Dragon's ally coverage and buff application require live verification." },
    offering = { 36109, "Malevolent Offering", "Smart targeting and health-drain timing are estimated. Recasting refreshes the modeled drain." },
    fragments = { 46324, "Crystal Fragments", "Future proc availability is estimated. Live proc identity is confirmed only for the base rank." },
    focus = { 61919, "Merciless Resolve", "Melee healing and heavy-attack stack counts need verification." },
    light = { 21763, "Power of the Light", "Delayed burst uses estimated personal damage storage. Purifying Light healing begins after the burst." },
    radiant = { 63044, "Radiant Glory", "Four channel ticks and execute curve are estimates." },
    shalk = { 93593, "Scorch", "Recast replacement and delay ordering need client verification." },
    skull = { 117637, "Ricochet Skull", "Third-cast cycle is tracked; corpse and bounce effects are incomplete." },
    boneyard = { 117805, "Unnerving Boneyard", "Nearby corpses require a manual declaration or opt-in Blastbones estimate. Synergy is excluded." },
    ["runic-jolt"] = { 183165, "Runic Jolt", "Taunt immunity and Crux generation use estimated hit eligibility. Slotted mitigation uses the observed Crux count." },
    ["runic-sunder"] = { 183430, "Runic Sunder", "Armor theft and Crux generation use tooltip values and estimated hit eligibility." },
    ["runic-embrace"] = { 186531, "Runic Embrace", "Health-scaled healing, Lifesteal and Crux generation are estimated." },
    flail = { 183006, "Cephaliarch's Flail", "Hit-dependent healing and Crux generation are estimated." },
    beam = { 185805, "Fatecarver", "Channel timing and Crux scaling are estimated." },
    runeblades = { 185803, "Writhing Runeblades", "Projectile spacing, Crux generation and Writhing's critical rating by Crux are estimated. Escalating's final rune is an area hit." },
    powerbuff = { 31874, "Igneous Weapons", "Major Brutality normalization is approximate. Molten weapon morphs add a light or heavy attack proc; Molten Armaments also grants Empower." },
    meteor = { 42467, "Meteor", "Impact delay, ground uptime and crowd control are estimated. Shooting Star refunds Ultimate for observed or assumed targets." },
    dawnbreaker = { 42566, "Dawnbreaker", "Cone coverage and tick timing are estimated. Smiting's stun is unscored." },
    breach = { 39089, "Elemental Susceptibility", "Major Breach, Elemental Drain’s Magickasteal and Elemental Susceptibility’s elemental status pulses are modeled. Pulse timing is estimated." },
    ["mark-target"] = { 37603, "Mark Target", "Death rewards require a predicted kill; stealth detection is unscored." },
    earthspike = { 23828, "Earthspike Mantle", "Flat monster damage and periodic Shatterspike timing are estimated." },
    colossus = { 122174, "Frozen Colossus", "Smash timing and area coverage are estimated. Crowd control is excluded." },
    sacrifice = { 114860, "Sacrificial Bones", "Arrival time and corpse placement are estimated. Grave Lord's Sacrifice modifies the third Skull cast." },
    ["corpse-siphon"] = { 115924, "Shocking Siphon", "A known corpse and tether alignment are required. Tick phase, detonation and recovery are estimated." },
    ["corpse-tether"] = { 115926, "Restoring Tether", "A known corpse is required. Healing coverage, tick phase and resource returns are estimated." },
    ["corpse-harvest"] = { 115238, "Bitter Harvest", "Nearby known corpses determine Ultimate and healing duration. Deaden Pain grants protection." },
    ["corpse-restoration"] = { 115315, "Life amid Death", "Ground healing and corpse placement are estimated. Renewing Undeath can cleanse after consumption." },
    ["render-flesh"] = { 114196, "Render Flesh", "Smart healing applies Minor Defile to the caster. Resistant Flesh grants armor to the healed target; Blood Sacrifice needs a nearby corpse for a second heal." },
    ["fatewoven-armor"] = { 183648, "Fatewoven Armor", "Incoming hits can apply Minor Breach to the attacker. Cruxweaver generates Crux on a cooldown; Unbreakable Fate spends Crux on block mitigation." },
    ["runespite-ward"] = { 185894, "Runespite Ward", "Self shields and Crux healing are modeled. Retaliation requires a positive armor-scaled tooltip value and an observed incoming direct-hit rate." },
    ["sun-shield"] = { 27501, "Sun Shield", "Area hits and shield size use estimated nearby targets. Blazing Shield releases a share of modeled absorbed damage when it ends." },
    nova = { 24063, "Nova", "Ground placement and Major Maim uptime are estimated. Ally-triggered synergies are excluded." },
    eclipse = { 21776, "Eclipse", "Direct attacks trigger estimated effects. Living Dark heals the caster; Unstable Core deals escalating damage. Crowd control is unscored." },
    ["rune-focus"] = { 23970, "Rune Focus", "Major Resolve, health-scaled healing and morph resource returns are modeled. Standing in the rune is an optional assumption." },
    aura = { 27007, "Restoring Aura", "Recovery buffs persist while slotted. Repentance consumes known corpses for healing and Stamina." },
    ["veil-of-blades"] = { 37713, "Veil of Blades", "Ground damage and Major Protection are estimated. Hidden Refresh is an ally synergy and is excluded." },
    ["winter-shards"] = { 86164, "Impaling Shards", "Health-scaled damage and Winter's Revenge's Destruction Staff bonus are modeled. Chilled uses a conservative base chance." },
    ["falcons-swiftness"] = { 86040, "Falcon's Swiftness", "Major Expedition and the slotted morph bonuses are modeled. Snare and immobilization immunity is unscored." },
    ["blur"] = { 35909, "Blur", "Major Evasion and Mirage's Minor Resolve use observed defensive assumptions. Roll Dodge discounts and Phantasmal Escape's movement immunity are unscored." },
    ["summon-shade"] = { 36313, "Summon Shade", "Shade attacks and Minor Maim are estimated from the cast. Dark Shade attacks in an area. Shadow Image's free teleport is unscored." },
    ["expunge"] = { 115307, "Expunge", "Self-cleanse and Expunge and Modify's resource return use observed negative effects. The slotted cost reduction is included in live slot costs." },
    ["bolt-escape"] = { 30205, "Bolt Escape", "Repeated casts increase Magicka cost for four seconds. Streak's damage requires a manual path assumption. Crowd control and projectile interception are unscored." },
    ["conjured-ward"] = { 30463, "Conjured Ward", "The shield scales with the higher of Max Health and Magicka and is capped by Max Health. Regenerative Ward adds a self heal and recovery buffs." },
    ["healing-ritual"] = { 27342, "Healing Ritual", "Nearby group healing and Hasty Prayer's movement buff are estimated. Rebirth's extra distant heal uses a conservative coverage estimate." },
    ["cleansing-ritual"] = { 27255, "Cleansing Ritual", "Ground healing or escalating damage and the immediate self-cleanse are estimated. Ally synergies are excluded." },
    embers = { 20660, "Burning Embers", "Tick and healing timing are estimated." },
    resolve = { 86122, "Frost Cloak", "Armor effects are modeled where parsed." },
    ["skeletal-mage"] = { 114317, "Skeletal Mage", "Summon timing and target selection are estimated." },
    ["spirit-mender"] = { 115710, "Spirit Mender", "Healing selection, splash range and spirit survival are estimated." },
    blastbones = { 117690, "Blighted Blastbones", "Travel time and corpse placement are estimated." },
    ["daedric-prey"] = { 24328, "Daedric Prey", "Pet eligibility and delayed hit timing are estimated." },
    atronach = { 30538, "Summon Storm Atronach", "Arrival, summon lifetime and target coverage are estimated. Ally synergies are excluded." },
    wall = { 39052, "Unstable Wall of Elements", "Ground uptime and secondary status interactions are estimated." },
    bladecloak = { 28613, "Blade Cloak", "Pulse timing and nearby target coverage are estimated. Area-only mitigation is not inferred." },
    snipe = { 40892, "Snipe", "The cast and single-target hit are estimated. Lethal Arrow forces Poisoned and applies Minor Defile on hit. Focused Aim forces Sundered." },
    ["fire-rune"] = { 42305, "Fire Rune", "An explicit trigger assumption forecasts a blast after arming. Scalding Rune adds periodic Flame Damage. Control and placement remain unscored." },
    ["arrow-spray"] = { 40765, "Arrow Spray", "Frontal direct damage is estimated. Acid Spray adds a refreshed poison damage-over-time effect. Bombard immobilization is unscored." },
    ["detonation"] = { 63284, "Magicka Detonation", "Delayed bombs scale with the number of enemies in their radius. Proximity uses an eight-second delay. Early dispel and movement are unobserved." },
    ["hidden-blade"] = { 40610, "Hidden Blade", "Major Brutality is granted on cast. Shrouded Daggers estimates up to three enemy hits. Flying Blade consumes a same-target mark for a free jump." },
    lacerate = { 86370, "Lacerate", "Bleed ticks heal for damage dealt and force Hemorrhaging. Thrive in Chaos estimates stacks from observed targets." },
    flurry = { 28607, "Flurry", "Four evenly spaced hits are estimated; Rapid Strikes ramps per hit." },
    puncturing = { 26114, "Puncturing Strikes", "Three frontal hits and target coverage are estimated." },
    forceshock = { 46340, "Force Shock", "Three elemental hits are modeled. Force Pulse's conditional secondary targets are excluded." },
    cleave = { 20919, "Cleave", "Frontal coverage, shield scaling and Carve's bleed tick timing are estimates." },
    charge = { 28448, "Critical Charge", "The initial hit is a guaranteed critical strike. Critical Rush uses a user-supplied distance bonus." },
    reverse = { 28302, "Reverse Slash", "Execute scaling is estimated. Reverse Slice uses the tracked target's health for nearby enemies." },
    momentum = { 39881, "Momentum", "Major Brutality and Minor Endurance are modeled. Rally heals on expiry or recast. Forward Momentum movement immunity is unscored." },
    uppercut = { 28279, "Uppercut", "Wrecking Blow grants Major Berserk and Empower. Dizzying Swing assumes the target can be set Off Balance." },
    stampede = { 38788, "Stampede", "The initial hit is a guaranteed critical strike. Ground placement and uptime are estimated." },
    strife = { 34835, "Swallow Soul", "Damage-linked healing refresh timing and health scaling are estimated. Strife and Funnel Health use observed group health for nearby ally selection." },
    poisonarrow = { 38660, "Poison Injection", "Two-second poison ticks and the linear execute curve are estimated. Venom Arrow interrupts are excluded." },
    volley = { 38689, "Endless Hail", "Ground coverage and first-tick timing are estimated." },
    exchange = { 24584, "Dark Exchange", "Resource ticks and cast completion are estimated; interruption is unknown." },
    equilibrium = { 31642, "Equilibrium", "Health cost uses the live slot cost. Spell Symmetry's next-cost reduction is estimated." },
    curse = { 24326, "Daedric Curse", "Delayed explosions and nearby targets are estimated. Effects on death need verification." },
    searing = { 20668, "Searing Claw", "Two-second ticks, ramping and guaranteed Burning are estimated." },
    talons = { 20252, "Burning Talons", "Synergy, immobilization and enemy outgoing damage reductions are excluded." },
    rune = { 183267, "Rune of the Colorless Pool", "Debuff delay and duration are estimated. Stun and immunity are excluded." },
    twinslashes = { 40664, "Twin Slashes", "Two weapon hits, bleed ticks and Blood Craze healing are estimated." },
    soultrap = { 43056, "Soul Trap", "Damage ticks are estimated. Consuming Trap restores resources on a predicted kill." },
    entropy = { 42207, "Entropy", "Damage and Structured Entropy healing ticks are estimated." },
    shards = { 27090, "Spear Shards", "Ground uptime and immobilization are estimated. Synergies are excluded." },
    orb = { 43415, "Mystic Orb", "Damage and Energy Orb healing use estimated path coverage. Ally synergies are excluded." },
    caltrops = { 46466, "Razor Caltrops", "Ground uptime and Major Breach refresh timing are estimated. Mount effects are excluded." },
    vigor = { 63255, "Resolving Vigor", "Healing tick timing and group coverage are estimated." },
    assassins = { 35584, "Assassin's Blade", "Execute scaling is estimated. Killer's Blade healing requires a predicted target death within the tooltip window." },
    deathstroke = { 37518, "Death Stroke", "Personal damage amplification and empowered Ultimate are estimated. Soul Harvest kill returns require a predicted kill. Stun and enemy healing are excluded." },
}
function P.Source(id)
    local family = groups[id]
    local row = family and sources[family]
    if not row then return nil end
    return { patch = "Update 51", api = 101051, family = family, abilityId = id,
        referenceId = row[1], name = row[2], note = row[3], status = "provisional",
        url = "https://esoitem.uesp.net/viewSkills.php?version=51" }
end
function P.SourceLines()
    local lines = {}
    for family, row in pairs(sources) do
        lines[#lines + 1] = string.format("%s · %s [%d] · Update 51 · %s", family, row[2], row[1], row[3])
    end
    table.sort(lines)
    return lines
end
local function group(name, ids)
    for _, id in ipairs(ids) do groups[id] = name end
end
group("obsidian-shield", { 29071, 33862, 33864, 33866, 29224, 33868, 33870, 33872, 32673, 33875, 33878, 33881 })
group("death-scythe", { 115115, 20115115, 30115115, 40115115, 118223, 20118223, 30118223, 40118223,
    118226, 20118226, 30118226, 40118226 })
group("fossilize", { 29037, 33888, 33893, 33898, 32685, 33903, 33912, 33921, 32678, 33930, 33937, 33944 })
group("dragonfire", { 20917, 34027, 34029, 34031, 20944, 34033, 34036, 34039, 20930, 34042, 34045, 34048 })
group("lash", { 23806, 20803, 23809, 23811, 20816, 23831, 23916, 23924 })
group("magma", { 15957, 19976, 19979, 19982, 17874, 33835, 33838, 33841, 17878, 33844, 33848, 33852 })
group("standard", { 28988, 33955, 33959, 33963, 32958, 33967, 33977, 33987, 32947, 34009, 34015, 34021 })
group("take-flight", { 29012, 33652, 33655, 33658, 32719, 33662, 33665, 33668, 32715, 33671, 33675, 33679 })
group("whip", { 20805, 23813, 23816, 23819 })
group("fury", { 18718, 30311, 30315, 30319, 19109, 30335, 30339, 30343, 19123, 30323, 30327, 30331 })
group("sunfire", { 21726, 24160, 24167, 24171, 21729, 24174, 24177, 24180, 21732, 24184, 24187, 24195 })
group("dive", { 85995, 85996, 85997, 85998, 85999, 86000, 86001, 86002, 86003, 86004, 86005, 86006 })
group("veiled", { 25255, 36217, 36220, 36223, 25260, 36226, 36230, 36234, 25267, 36238, 36241, 36244 })
group("trap", { 35750, 42706, 42713, 42720, 40382, 42727, 42737, 42747, 40372, 42757, 42764, 42771 })
group("bound-armaments", { 24165, 30422, 30427, 30432 })
group("bound-armor", { 24158, 30410, 30414, 30418, 24163, 30437, 30441, 30445 })
group("lightning-form", { 23210, 30229, 30232, 30235, 23231, 30238, 30241, 30244, 23213, 30247, 30251, 30255 })
group("rushed-ceremony", { 22250, 24198, 24201, 24204, 22253, 24207, 24210, 24213, 22256, 24216, 24219, 24222 })
group("fungal-growth", { 85536, 93769, 93770, 93771, 85862, 93772, 93773, 93774, 85863, 93775, 93776, 93777 })
group("bone-armor", { 115206, 20115206, 30115206, 40115206, 118237, 20118237, 30118237, 40118237,
    118244, 20118244, 30118244, 40118244 })
group("runemend", { 183261, 20183261, 30183261, 40183261, 186189, 20186189, 30186189, 40186189,
    186191, 20186191, 30186191, 40186191 })
group("runespite-ward", { 185894, 20185894, 30185894, 40185894, 185901, 20185901, 30185901, 40185901,
    183241, 20183241, 30183241, 40183241 })
group("sun-shield", { 22178, 27493, 27497, 27501, 22182, 27506, 27510, 27514, 22180, 27520, 27526, 27530 })
group("nova", { 21752, 24044, 24052, 24063, 21755, 24288, 24295, 24301, 21758, 24308, 24314, 24320 })
group("eclipse", { 21776, 27303, 27304, 27306, 22006, 27313, 27316, 27324, 22004, 27307, 27309, 27311 })
group("crystal-weapon", { 46331, 47554, 47557, 47560 })
group("fear", { 25352, 38061, 38063, 38065, 37470, 38067, 38071, 38075, 37475, 38080, 38088, 38096 })
group("curative-beam", { 183537, 20183537, 30183537, 40183537, 186200, 20186200, 30186200, 40186200, 186193, 20186193, 30186193, 40186193 })
group("pounce", { 32632, 42108, 42109, 42110, 39105, 42117, 42118, 42119, 39104, 42126, 42127, 42128 })
group("claw-fury", { 58864, 58870, 58873, 58876 })
group("bone-shield", { 39369, 43304, 43307, 43310, 42138, 43313, 43318, 43323, 42176, 43328, 43331, 43334 })
group("volendrung-cyclone", { 116096 })
group("volendrung-sundering", { 117985 })
group("volendrung-charge", { 117979 })
group("volendrung-vengeance", { 116094 })
group("volendrung-rebuke", { 116093 })
group("guard-bond", { 61511, 63308, 63313, 63318, 61536, 63323, 63329, 63335, 61529, 63341, 63346, 63351 })
group("siege-shield", { 38570, 46649, 46651, 46653, 40229, 46655, 46658, 46661, 40226, 46664, 46667, 46670 })
group("claws", { 58855, 58857, 58859, 58862, 58879, 58901, 58904, 58907 })
group("hircine", { 58310, 58314, 58315, 58316, 58317, 58319, 58321, 58323, 58325, 58329, 58332, 58334 })
group("roar", { 32633, 42143, 42144, 42145, 39113, 42155, 42156, 42157, 39114, 42177, 42178, 42179 })
group("gnash", { 58405, 58736, 58738, 58740, 58742, 58786, 58790, 58794, 58798, 58802, 58805, 58808 })
group("rapid-fire", { 83465, 86582, 86584, 86586, 85257, 86597, 86600, 86603 })
group("ballista", { 85451, 86614, 86617, 86620 })
group("scatter-shot", { 28879, 40852, 40855, 40858, 38672, 40861, 40865, 40869, 38669, 40873, 40878, 40883 })
group("inner-fire", { 39475, 43353, 43358, 43363, 42060, 43383, 43388, 43393, 42056, 43368, 43373, 43378 })
group("whirlwind", { 28591, 40708, 40711, 40714, 38861, 40738, 40741, 40744, 38891, 40717, 40724, 40731 })
group("puncture", { 28306, 41473, 41475, 41477, 38250, 41491, 41494, 41497, 38256, 41479, 41483, 41487 })
group("pariahs-resolve", { 116095 })
group("maneuver", { 38566, 46484, 46488, 46492, 40211, 46497, 46501, 46505, 40215, 46509, 46514, 46519 })
group("time-stop", { 103488, 20103488, 30103488, 40103488, 104059, 20104059, 30104059, 40104059,
    104079, 20104079, 30104079, 40104079 })
group("apocryphal-gate", { 183542, 20183542, 30183542, 40183542, 186211, 20186211, 30186211, 40186211,
    186220, 20186220, 30186220, 40186220 })
group("defensive-rune", { 24574, 30182, 30188, 30194 })
group("rune-prison", { 24371, 30152, 30157, 30162 })
group("mesmerize", { 128709, 20128709, 30128709, 40128709, 137861, 20137861, 30137861, 40137861,
    138097, 20138097, 30138097, 40138097 })
group("rune-cage", { 24578, 30167, 30172, 30177 })
group("totem", { 115093, 20115093, 30115093, 40115093, 118380, 20118380, 30118380, 40118380,
    118404, 20118404, 30118404, 40118404 })
group("goliath", { 115001, 20115001, 30115001, 40115001, 118664, 20118664, 30118664, 40118664, 118279, 20118279, 30118279, 40118279 })
group("crystallized-shield", { 86135, 86136, 86137, 86138, 86139, 86140, 86141, 86142, 86143, 86144, 86145, 86146 })
group("draconic-wings", { 21007, 33741, 33742, 33743, 21014, 33745, 33747, 33749, 21017, 33753, 33757, 33759 })
group("vibrant-shroud", { 28311, 30098, 30103, 30107 })
group("negate-field", { 27706, 29833, 29839, 29844, 28341, 29849, 29855, 29861, 28348, 29867, 29874, 29881 })
group("gibbering-shield", { 183676, 20183676, 30183676, 40183676, 192372, 20192372, 30192372, 40192372,
    192380, 20192380, 30192380, 40192380 })
group("volcanic-ward", { 31820, 32197, 32198, 32199 })
group("hearthfire", { 29059, 33768, 33773, 33778, 20779, 33783, 33790, 33797, 32710, 33804, 33810, 33816 })
group("chakram", { 183447, 20183447, 30183447, 40183447, 186207, 20186207, 30186207, 40186207, 186209, 20186209, 30186209, 40186209 })
group("guardian-special", { 85982, 85983, 85984, 85985, 85986, 85987, 85988, 85989, 85990, 85991, 85992, 85993 })
group("pet-tormentor", { 24636, 30592, 30595, 30598 })
group("pet-pulse", { 23304, 30631, 30636, 30641, 23316, 30664, 30669, 30674 })
group("pet-healing", { 24613, 30581, 30584, 30587, 24639, 30618, 30622, 30626, 23319, 30647, 30652, 30657 })
group("living-vines", { 85552, 93875, 93876, 93877, 85850, 93878, 93879, 93880, 85851, 93881, 93882, 93883 })
group("rite-of-passage", { 22223, 27388, 27392, 27396, 22226, 27419, 27423, 27427, 22229, 27401, 27407, 27413 })
group("healing-forest", { 85532, 93966, 93967, 93968, 85804, 93969, 93970, 93971, 85807, 93972, 93973, 93974 })
group("healing-seed", { 85578, 93802, 93803, 93804, 85840, 93805, 93806, 93807, 85845, 93808, 93809, 93810 })
group("lotus", { 85539, 93906, 93907, 93908, 85854, 93909, 93910, 93911, 85855, 93912, 93913, 93914 })
group("winter-storm", { 86109, 86110, 86111, 86112, 86113, 86114, 86115, 86116, 86117, 86118, 86119, 86120 })
group("arctic-wind", { 86148, 86149, 86150, 86151, 86152, 86153, 86154, 86155, 86156, 86157, 86158, 86159 })
group("dragon-blood", { 29004, 33405, 33616, 33619, 32744, 33622, 33627, 33632, 32722, 33638, 33642, 33646 })
group("offering", { 33308, 36098, 36104, 36109, 34721, 36118, 36124, 36129, 34727, 36134, 36139, 36144 })
group("magma-fist", { 31816, 32203, 32204, 32205 })
group("fragments", { 43714, 47548, 47550, 47552, 46324, 47565, 47567, 47569 })
group("focus", { 61902, 62090, 64176, 62096, 61919, 62111, 62114, 62117, 61927, 62099, 62103, 62107 })
group("light", { 21761, 27211, 27219, 27227, 21763, 27569, 27578, 27587, 21765, 27534, 27549, 27558 })
group("swarm", { 86023, 86024, 86025, 86026, 86027, 86028, 86029, 86030, 86031, 86032, 86033, 86034 })
group("siphoning", { 33319, 37955, 37966, 37977, 36908, 37989, 38002, 38015, 36935, 38028, 38039, 38050 })
group("eye", { 189791, 20189791, 30189791, 40189791, 189837, 20189837, 30189837, 40189837,
    189867, 20189867, 30189867, 40189867 })
group("arcanist-rune", { 185836, 20185836, 30185836, 40185836, 182988, 20182988, 30182988, 40182988,
    185839, 20185839, 30185839, 40185839 })
group("splash", { 23182, 30259, 30264, 30269, 23200, 30274, 30280, 30286, 23205, 30292, 30297, 30302 })
group("sweep", { 22138, 23782, 23783, 23784, 22139, 23785, 23787, 23788, 22144, 23792, 23793, 23794 })
group("cripple", { 33326, 37850, 37857, 37864, 36943, 37871, 37879, 37887, 36957, 37895, 37904, 37913 })
group("javelin", { 26158, 26971, 26973, 26975, 26800, 26977, 26980, 26983, 26804, 26986, 26989, 26992 })
group("soul-shred", { 25091, 36154, 36160, 36166, 35460, 36193, 36200, 36207, 35508, 36172, 36179, 36186 })
group("netch", { 86050, 86051, 86052, 86053, 86054, 86055, 86056, 86057, 86058, 86059, 86060, 86061 })
group("resurrection", { 115410, 20115410, 30115410, 40115410, 118367, 20118367, 30118367, 40118367,
    118379, 20118379, 30118379, 40118379 })
group("glyphic", { 183709, 20183709, 30183709, 40183709, 193794, 20193794, 30193794, 40193794,
    193558, 20193558, 30193558, 40193558 })
group("domain", { 183555, 20183555, 30183555, 40183555, 186229, 20186229, 30186229, 40186229,
    186234, 20186234, 30186234, 40186234 })
group("superheated-ward", { 29032, 32190, 32192, 32194 })
group("runic-defense", { 185912, 20185912, 30185912, 40185912, 186489, 20186489, 30186489, 40186489,
    183401, 20183401, 30183401, 40183401 })
group("overload", { 24785, 30348, 30351, 30354, 24806, 30358, 30362, 30366, 24804, 30371, 30376, 30381 })
group("tangling-webs", { 42012, 43469, 43473, 43477, 39425, 43533, 43537, 43541, 41990, 43481, 43485, 43489 })
group("blood-altar", { 39489, 43241, 43246, 43251, 41967, 43256, 43261, 43266, 41958, 43271, 43277, 43287 })
group("force-siphon", { 31531, 41199, 41203, 41207, 40109, 41211, 41220, 41225, 40116, 41230, 41234, 41239 })
group("regeneration", { 28536, 41269, 41270, 41271, 40076, 41272, 41274, 41276, 40079, 41278, 41283, 41288 })
group("grand-healing", { 28385, 41244, 41246, 41248, 40058, 41251, 41253, 41255, 40060, 41257, 41261, 41265 })
group("restoration-blessing", { 37243, 41139, 41145, 41151, 40103, 41157, 41163, 41169, 40094, 41175, 41182, 41189 })
group("purge", { 38571, 46626, 46628, 46630, 40232, 46632, 46634, 46636, 40234, 46638, 46641, 46644 })
group("war-horn", { 38563, 46525, 46527, 46529, 40223, 46531, 46534, 46537, 40220, 46540, 46543, 46546 })
group("barrier", { 38573, 46607, 46608, 46609, 40237, 46610, 46612, 46614, 40239, 46616, 46619, 46622 })
group("frozen-gate", { 86175, 86176, 86177, 86178, 86179, 86180, 86181, 86182, 86183, 86184, 86185, 86186 })
group("grasp", { 115177, 20115177, 30115177, 40115177, 118308, 20118308, 30118308, 40118308,
    118352, 20118352, 30118352, 40118352 })
group("encase", { 28025, 30083, 30085, 30087, 28308, 30089, 30092, 30095 })
group("uncanny-rune", { 185921, 20185921, 30185921, 40185921 })
group("daedric-mine", { 24828, 29889, 29899, 29909, 24842, 29919, 29929, 29939, 24834, 29949, 29961, 29973 })
group("pull-chain", { 20492, 23736, 23740, 23744, 20496, 23770, 23774, 23778 })
group("templar-charge", { 22149, 23709, 23713, 23716, 22161, 23719, 23722, 23726, 15540, 23864, 23869, 23870 })
group("chains", { 20499, 32215, 32222, 32229 })
group("core-flame", { 31837, 33687, 33693, 33697, 32792, 33702, 33708, 33715, 32785, 33721, 33726, 33732 })
group("cloak", { 25375, 36329, 36333, 36337, 25380, 36356, 36362, 36368, 25377, 36341, 36346, 36351 })
group("drain-power", { 33316, 37922, 37925, 37928, 36901, 37931, 37934, 37937, 36891, 37940, 37945, 37950 })
group("inferno", { 28967, 34051, 34056, 34061, 32853, 34066, 34073, 34080, 32881, 34088, 34094, 34100 })
group("scholarship", { 185842, 20185842, 30185842, 40185842, 186452, 20186452, 30186452, 40186452,
    183047, 20183047, 30183047, 40183047 })
group("teleport", { 18342, 35864, 35868, 35871, 25493, 35874, 35878, 35882, 25484, 35886, 35892, 35898 })
group("path", { 33195, 37751, 37757, 37764, 36049, 37788, 37792, 37796, 36028, 37800, 37808, 37816 })
group("solar", { 22057, 24080, 24101, 24110, 22110, 24129, 24139, 24147, 22095, 24155, 24156, 24157 })
group("radiant", { 63029, 63054, 63056, 63058, 63044, 63060, 63063, 63066, 63046, 63069, 63072, 63075 })
group("shalk", { 93593, 86009, 86012, 86013, 86015, 86016, 86017, 93778, 86019, 86020, 86021, 93791 })
group("skull", { 114108, 20114108, 30114108, 40114108, 117637, 20117637, 30117637, 40117637,
    117624, 20117624, 30117624, 40117624 })
group("boneyard", { 115252, 20115252, 30115252, 40115252, 117805, 20117805, 30117805, 40117805,
    117850, 20117850, 30117850, 40117850 })
group("corpse-siphon", { 115924, 20115924, 30115924, 40115924, 118763, 20118763, 30118763, 40118763,
    118008, 20118008, 30118008, 40118008 })
group("corpse-tether", { 115926, 20115926, 30115926, 40115926, 118070, 20118070, 30118070, 40118070,
    118122, 20118122, 30118122, 40118122 })
group("corpse-harvest", { 115238, 20115238, 30115238, 40115238, 118623, 20118623, 30118623, 40118623,
    118639, 20118639, 30118639, 40118639 })
group("corpse-restoration", { 115315, 20115315, 30115315, 40115315, 118017, 20118017, 30118017, 40118017,
    118809, 20118809, 30118809, 40118809 })
group("render-flesh", { 114196, 20114196, 30114196, 40114196, 117883, 20117883, 30117883, 40117883,
    117888, 20117888, 30117888, 40117888 })
group("fatewoven-armor", { 183648, 20183648, 30183648, 40183648, 185908, 20185908, 30185908, 40185908,
    186477, 20186477, 30186477, 40186477 })
group("runic-jolt", { 183165, 20183165, 30183165, 40183165 })
group("runic-sunder", { 183430, 20183430, 30183430, 40183430 })
group("runic-embrace", { 186531, 20186531, 30186531, 40186531 })
group("flail", { 183006, 20183006, 30183006, 40183006, 185823, 20185823, 30185823, 40185823,
    185817, 20185817, 30185817, 40185817 })
group("beam", { 185805, 20185805, 30185805, 40185805, 186366, 20186366, 30186366, 40186366,
    183122, 20183122, 30183122, 40183122 })
group("runeblades", { 185794, 20185794, 30185794, 40185794, 185803, 20185803, 30185803, 40185803,
    182977, 20182977, 30182977, 40182977 })
group("powerbuff", { 31874, 32158, 32162, 32166, 23678, 30398, 30402, 30406,
    23670, 30386, 30388, 30390, 23674, 30392, 30394, 30396,
    29043, 32151, 32154, 32156, 31888, 32171, 32172, 32173 })
group("meteor", { 16536, 42461, 42464, 42467, 40489, 42470, 42474, 42478, 40493, 42482, 42487, 42492 })
group("dawnbreaker", { 35713, 42554, 42560, 42566, 40161, 42575, 42581, 42586,
    40158, 42592, 42595, 42598 })
group("breach", { 29173, 41544, 41546, 41548, 39095, 41559, 41563, 41567, 39089, 41550, 41553, 41556 })
group("mark-target", { 33357, 37587, 37595, 37603, 36968, 37613, 37622, 37631, 36967, 37640, 37649, 37658 })
group("earthspike", { 20319, 23822, 23825, 23828, 20328, 23846, 23851, 23856, 20323, 23834, 23838, 23842 })
group("colossus", { 122174, 20122174, 30122174, 40122174, 122388, 20122388, 30122388, 40122388,
    122395, 20122395, 30122395, 40122395 })
group("sacrifice", { 114860, 20114860, 30114860, 40114860, 117749, 20117749, 30117749, 40117749 })
group("embers", { 20660, 23888, 23893, 23898 })
group("resolve", { 86122, 86123, 86124, 86125, 86126, 86127, 86128, 86129,
    86130, 86131, 86132, 86133 })
group("rune-focus", { 22234, 23968, 23969, 23970, 22240, 23996, 23997, 23998, 22237, 23983, 23984, 23985 })
group("aura", { 26209, 26995, 27001, 27007, 26807, 27013, 27024, 27030, 26821, 27036, 27040, 27043 })
group("veil-of-blades", { 25411, 37686, 37691, 37696, 36493, 37734, 37739, 37744, 36485, 37701, 37707, 37713 })
group("winter-shards", { 86161, 86162, 86163, 86164, 86165, 86166, 86167, 86168, 86169, 86170, 86171, 86172 })
group("falcons-swiftness", { 86037, 86038, 86039, 86040, 86041, 86042, 86043, 86044, 86045, 86046, 86047, 86048 })
group("blur", { 33375, 35907, 35908, 35909, 35414, 35910, 35913, 35916, 35419, 35920, 35922, 35924 })
group("summon-shade", { 33211, 36267, 36271, 36313, 35434, 36273, 36278, 36283, 35441, 36288, 36293, 36298 })
group("expunge", { 115307, 20115307, 30115307, 40115307, 117940, 20117940, 30117940, 40117940,
    117919, 20117919, 30117919, 40117919 })
group("bolt-escape", { 23234, 30201, 30203, 30205, 23236, 30208, 30211, 30215, 23277, 30218, 30221, 30224 })
group("conjured-ward", { 28418, 30457, 30460, 30463, 29489, 30466, 30470, 30474, 29482, 30478, 30482, 30486 })
group("healing-ritual", { 22304, 27334, 27340, 27342, 22314, 27368, 27372, 27376, 22327, 27346, 27349, 27352 })
group("cleansing-ritual", { 22265, 27243, 27249, 27255, 22262, 27281, 27288, 27295, 22259, 27261, 27269, 27275 })
group("skeletal-mage", { 114317, 20114317, 30114317, 40114317, 118726, 20118726, 30118726, 40118726,
    118680, 20118680, 30118680, 40118680 })
group("spirit-mender", { 115710, 20115710, 30115710, 40115710, 118912, 20118912, 30118912, 40118912,
    118840, 20118840, 30118840, 40118840 })
group("blastbones", { 117690, 20117690, 30117690, 40117690 })
group("daedric-prey", { 24328, 30503, 30507, 30511 })
group("atronach", { 23634, 30528, 30533, 30538, 23492, 30564, 30569, 30575, 23495, 30543, 30548, 30553 })
group("wall", { 28858, 41627, 41642, 41658, 39052, 41673, 41691, 41711, 39011, 41738, 41754, 41769 })
group("bladecloak", { 28613, 40631, 40632, 40633, 38901, 40634, 40638, 40642, 38906, 40646, 40649, 40651 })
group("flurry", { 28607, 40578, 40580, 40582, 38857, 40584, 40587, 40590, 38846, 40593, 40596, 40599 })
group("snipe", { 28882, 40890, 40891, 40892, 38685, 40893, 40895, 40897, 38687, 40899, 40903, 40907 })
group("fire-rune", { 31632, 42293, 42299, 42305, 40470, 42311, 42319, 42327, 40465, 42335, 42342, 42349 })
group("arrow-spray", { 31271, 40759, 40762, 40765, 38705, 40769, 40773, 40777, 38701, 40781, 40785, 40789 })
group("detonation", { 61487, 63278, 63281, 63284, 61491, 63287, 63290, 63293, 61500, 63296, 63299, 63302 })
group("hidden-blade", { 21157, 40604, 40607, 40610, 38914, 40613, 40616, 40619, 38910, 40622, 40625, 40628 })
group("lacerate", { 83600, 86360, 86365, 86370, 85187, 86383, 86388, 86393, 85179, 86398, 86404, 86410 })
group("puncturing", { 26114, 27179, 27182, 27186, 26797, 27201, 27204, 27207,
    26792, 27189, 27193, 27197 })
group("forceshock", { 46340, 48950, 48953, 48956, 46348, 48959, 48965, 48971, 46356, 48977, 48984, 48991 })
group("cleave", { 20919, 39742, 39744, 39746, 38745, 39748, 39751, 39754, 38754, 39757, 39763, 39769 })
group("charge", { 28448, 39785, 39789, 39793, 38778, 39812, 39817, 39822 })
group("reverse", { 28302, 39919, 39925, 39928, 38823, 39932, 39937, 39942, 38819, 39948, 39952, 39957 })
group("momentum", { 28297, 39868, 39871, 39881, 38794, 39884, 39888, 39892, 38802, 39896, 39900, 39904 })
group("uppercut", { 28279, 39962, 39965, 39968, 38814, 39976, 39980, 39984, 38807, 40000, 40004, 40008 })
group("stampede", { 38788, 39797, 39802, 39807 })
group("strife", { 33291, 35927, 35929, 35931, 34835, 35945, 35947, 35949, 34838, 35933, 35937, 35941 })
group("poisonarrow", { 28869, 40796, 40801, 40806, 38645, 40813, 40818, 40823, 38660, 40830, 40836, 40842 })
group("volley", { 28876, 40911, 40914, 40917, 38689, 40920, 40926, 40932, 38695, 40938, 40941, 40944 })
group("exchange", { 24584, 29995, 30004, 30012, 24595, 30022, 30033, 30043, 24589, 30056, 30064, 30072 })
group("equilibrium", { 31642, 42247, 42249, 42251, 40441, 42268, 42273, 42278, 40445, 42253, 42258, 42263 })
group("curse", { 24326, 30491, 30495, 30499, 24330, 30515, 30519, 30523 })
group("searing", { 20657, 23882, 23884, 23886, 20668, 23907, 23911, 23915 })
group("talons", { 20245, 32105, 32108, 32111, 20252, 32114, 32119, 32123, 20251, 32127, 32131, 32135 })
group("rune", { 183267, 20183267, 30183267, 40183267, 185918, 20185918, 30185918, 40185918 })
group("twinslashes", { 28379, 40658, 40661, 40664, 38839, 40667, 40671, 40675, 38845, 40679, 40683, 40687 })
group("soultrap", { 26768, 43050, 43053, 43056, 40328, 43059, 43063, 43067, 40317, 43071, 43077, 43083 })
group("entropy", { 28567, 42199, 42203, 42207, 40457, 42212, 42218, 42224, 40452, 42230, 42235, 42240 })
group("vampiric-drain", { 134583, 20134583, 30134583, 40134583, 135905, 20135905, 30135905, 40135905,
    137259, 20137259, 30137259, 40137259 })
group("eviscerate", { 32893, 41864, 41865, 41866, 38949, 41900, 41901, 41902, 38956, 41879, 41880, 41881 })
group("defensive-posture", { 28727, 41349, 41350, 41351, 38312, 41352, 41355, 41358, 38317, 41370, 41375, 41380 })
group("steadfast-ward", { 37232, 41306, 41308, 41310, 40130, 41294, 41298, 41302, 40126, 41312, 41316, 41320 })
group("natures-grasp", { 85564,93932,93933,93934, 85858,93938,93939,93940, 85859,93935,93936,93937 })
group("scion", { 32624,41918,41919,41920, 38931,41933,41936,41937, 38932,41924,41925,41926 })
group("undo", { 103478,20103478,30103478,40103478, 103557,20103557,30103557,40103557,
    103564,20103564,30103564,40103564 })
group("mend-wounds", { 103543,20103543,30103543,40103543, 103747,20103747,30103747,40103747,
    103755,20103755,30103755,40103755 })
group("mist-form", { 32986,41807,41808,41809, 38963,41813,41814,41815, 38965,41822,41823,41824 })
group("blood-frenzy", { 132141,20132141,30132141,40132141, 134160,20134160,30134160,40134160,
    135841,20135841,30135841,40135841 })
group("meditate", { 103492,20103492,30103492,40103492, 103652,20103652,30103652,40103652,
    103665,20103665,30103665,40103665 })
group("soul-strike", { 39270,43089,43091,43093, 40420,43095,43097,43099, 40414,43101,43105,43109 })
group("impulse", { 28800,42949,42953,42957, 28794,42950,42954,42958,
    28798,42951,42955,42959, 28799,42952,42956,42960 })
group("pulsar", { 39161,42982,42989,42996, 39162,42983,42990,42997,
    39163,42985,42992,42999, 39167,42987,42994,43001 })
group("elemental-ring", { 39143,42961,42968,42975, 39145,42962,42969,42976,
    39146,42964,42971,42978, 39147,42966,42973,42980 })
group("elemental-rage", { 84434,86506,86508,86510, 85126,86512,86513,86515,
    85128,86518,86520,86522, 85130,86524,86526,86528, 83619,86481,86483,86485, 83642,86530,86532,86534 })
group("destructive-clench", { 38984,40977,40995,41006, 38985,40984,40996,41009,
    38993,40991,41003,41016, 38989,40988,41000,41013 })
group("destructive-touch", { 29091,40947,40956,40964, 29073,40948,40957,40965,
    29089,40953,40962,40970, 29078,40950,40959,40967 })
group("destructive-reach", { 38937,41029,41038,41047, 38944,41030,41039,41048,
    38978,41036,41045,41054, 38970,41033,41042,41051 })
group("onslaught", { 83229,86278,86281,86284 })
group("berserker-strike", { 83216,86269,86272,86275, 83238,86287,86291,86295 })
group("panacea", { 83552,86421,86423,86425,83850,86428,86441,86454,85132,86467,86471,86475 })
group("shield-charge", { 28719, 41506, 41509, 41512, 38401, 41518, 41522, 41526, 38405, 41530, 41534, 41538 })
group("shield-wall", { 83272, 86316, 86319, 86322, 83292, 86325, 86329, 86333, 83310, 86337, 86341, 86345 })
group("power-bash", { 28365, 41429, 41432, 41435, 38455, 41438, 41443, 41448, 38452, 41453, 41456, 41459 })
group("low-slash", { 28304, 41387, 41391, 41394, 38268, 41397, 41398, 41403, 38264, 41406, 41410, 41414 })
group("imbue-weapon", { 103483, 20103483, 30103483, 40103483, 103571, 20103571, 30103571, 40103571,
    103623, 20103623, 30103623, 40103623 })
group("accelerate", { 103503, 20103503, 30103503, 40103503, 103706, 20103706, 30103706, 40103706,
    103710, 20103710, 30103710, 40103710 })
group("silver-leash", { 40336, 42677, 42687, 42696 })
group("evil-hunter", { 40194, 42614, 42619, 42624 })
group("silver-bolts", { 35721, 42647, 42651, 42655, 40300, 42659, 42665, 42671 })
group("protection-circle", { 35737, 42501, 42505, 42509, 40181, 42515, 42522, 42529, 40169, 42536, 42542, 42548 })
group("shards", { 26188, 27046, 27059, 27090, 26858, 27102, 27112, 27122, 26869, 27145, 27156, 27167 })
group("orb", { 42028, 43409, 43412, 43415, 39298, 43400, 43403, 43406, 42038, 43439, 43443, 43447 })
group("caltrops", { 33376, 46363, 46374, 46385, 40242, 46440, 46453, 46466, 40255, 46396, 46408, 46420 })
group("vigor", { 61503, 63236, 63238, 63240, 61507, 63249, 63252, 63255, 61505, 63243, 63245, 63247 })
group("assassins", { 33386, 35580, 35582, 35584, 34843, 35586, 35588, 35590, 34851, 35592, 35594, 35596 })
group("deathstroke", { 33398, 37510, 37514, 37518, 36508, 37522, 37527, 37532, 36514, 37537, 37541, 37545 })
local classes = { ["defensive-rune"] = "sorcerer", ["rune-prison"] = "sorcerer", ["rune-cage"] = "sorcerer", ["frozen-gate"] = "warden", grasp = "necromancer", ["encase"] = "sorcerer", ["uncanny-rune"] = "arcanist", overload = "sorcerer", ["daedric-mine"] = "sorcerer", ["pull-chain"] = "dragonknight", ["templar-charge"] = "templar", totem = "necromancer", ["magma-fist"] = "dragonknight",  goliath = "necromancer",  ["crystallized-shield"] = "warden", ["draconic-wings"] = "dragonknight", ["vibrant-shroud"] = "sorcerer", ["negate-field"] = "sorcerer", ["gibbering-shield"] = "arcanist", ["volcanic-ward"] = "dragonknight", hearthfire = "dragonknight", siphoning = "nightblade", cloak = "nightblade", ["drain-power"] = "nightblade", inferno = "dragonknight", scholarship = "arcanist", teleport = "nightblade", path = "nightblade", solar = "templar", swarm = "warden", fossilize = "dragonknight", ["death-scythe"] = "necromancer", ["obsidian-shield"] = "dragonknight", magma = "dragonknight", standard = "dragonknight", lash = "dragonknight", dragonfire = "dragonknight", ["take-flight"] = "dragonknight", offering = "nightblade", ["dragon-blood"] = "dragonknight", ["arctic-wind"] = "warden", runemend = "arcanist", ["bone-armor"] = "necromancer", ["fungal-growth"] = "warden", ["bound-armaments"] = "sorcerer", ["bound-armor"] = "sorcerer", ["lightning-form"] = "sorcerer",
    ["rushed-ceremony"] = "templar", whip = "dragonknight", fragments = "sorcerer", focus = "nightblade", ["mark-target"] = "nightblade", earthspike = "dragonknight",
    sunfire = "templar", dive = "warden", veiled = "nightblade", fury = "sorcerer",
    light = "templar", radiant = "templar", shalk = "warden", skull = "necromancer",
    boneyard = "necromancer", ["skeletal-mage"] = "necromancer", ["spirit-mender"] = "necromancer", blastbones = "necromancer",
    ["daedric-prey"] = "sorcerer", atronach = "sorcerer",
    flail = "arcanist", beam = "arcanist", runeblades = "arcanist", embers = "dragonknight",
    puncturing = "templar", strife = "nightblade", exchange = "sorcerer", curse = "sorcerer",
    searing = "dragonknight", talons = "dragonknight", rune = "arcanist", shards = "templar",
    assassins = "nightblade", deathstroke = "nightblade", eye = "arcanist", ["arcanist-rune"] = "arcanist",
    splash = "sorcerer", sweep = "templar", cripple = "nightblade", javelin = "templar", ["soul-shred"] = "nightblade",
    netch = "warden", domain = "arcanist", ["superheated-ward"] = "dragonknight", ["runic-defense"] = "arcanist",
    chains = "dragonknight", ["core-flame"] = "dragonknight", colossus = "necromancer", sacrifice = "necromancer",
    ["corpse-siphon"] = "necromancer", ["corpse-tether"] = "necromancer", ["corpse-harvest"] = "necromancer",
    ["corpse-restoration"] = "necromancer", ["render-flesh"] = "necromancer", ["fatewoven-armor"] = "arcanist",
    ["runespite-ward"] = "arcanist", ["sun-shield"] = "templar", nova = "templar", eclipse = "templar",
    ["rune-focus"] = "templar", aura = "templar", ["veil-of-blades"] = "nightblade", ["winter-shards"] = "warden", ["cleansing-ritual"] = "templar", ["healing-ritual"] = "templar", ["conjured-ward"] = "sorcerer", ["bolt-escape"] = "sorcerer", expunge = "necromancer", ["summon-shade"] = "nightblade", blur = "nightblade", ["falcons-swiftness"] = "warden", ["winter-storm"] = "warden", ["crystal-weapon"] = "sorcerer", fear = "nightblade", lotus = "warden", ["healing-seed"] = "warden", ["healing-forest"] = "warden", ["rite-of-passage"] = "templar", ["living-vines"] = "warden", ["pet-healing"] = "sorcerer", ["pet-pulse"] = "sorcerer", ["pet-tormentor"] = "sorcerer", ["guardian-special"] = "warden", chakram = "arcanist", ["curative-beam"] = "arcanist" }
classes["apocryphal-gate"] = "arcanist"
classes.resurrection = "necromancer"
function P.Class(id) return classes[groups[id]] end
function P.BoundArmamentsRule(id)
    if groups[id] ~= "bound-armaments" then return nil end
    return { key = "name:bound armaments", required = 1, cap = 8, duration = 10, volley = 4 }
end
function P.WeaveStackRule(id)
    return P.FocusRule(id) or P.BoundArmamentsRule(id)
end
function P.FocusRule(id)
    if groups[id] ~= "focus" then return nil end
    local relentless = id == 61927 or id == 62099 or id == 62103 or id == 62107
    local grim = id == 61902 or id == 62090 or id == 64176 or id == 62096
    return { key = grim and "name:grim focus" or (relentless and "name:relentless focus" or "name:merciless resolve"),
        required = relentless and 4 or 5, cap = 10 }
end
function P.ConfigurePounce(action, melee)
    if groups[action.id] ~= "pounce" or not action.pounceMeleeEffects then return end
    action.effects = CombatCue.State.Copy(melee and action.pounceMeleeEffects or action.pounceRangedEffects)
end
function P.ConfigureClaws(action, targetKind)
    if groups[action.id] ~= "claws" or not action.clawsPlayerDot then return end
    local dot = action.effects[2]
    if targetKind == "player" then
        dot.amount, dot.duration = action.clawsPlayerDot.amount, action.clawsPlayerDot.duration
    else
        dot.amount, dot.duration = action.clawsNpcDot.amount, action.clawsNpcDot.duration
    end
end
function P.ConfigureFocus(action, inMelee)
    if groups[action.id] == "focus" and action.focusHeal and action.effects[1] then
        action.effects[1].healFromDamage = inMelee and action.focusHeal or nil
    end
end
local function direct(hit, extra)
    if not hit or not hit.amount then return nil end
    local c = { kind = "direct", amount = hit.amount, damageType = hit.damageType }
    for k, v in pairs(extra or {}) do c[k] = v end
    return c
end
local function model(effects, cast)
    return { effects = effects, cast = cast or 0, source = "update51 template", confidence = 0.4 }
end
local function number(text, pattern)
    local value = string.match(text, pattern)
    return value and tonumber((string.gsub(value, ",", ""))) or nil
end
function P.Family(id) return groups[id] end
local shieldFamilies = { ["shield-charge"] = true, ["shield-wall"] = true, ["power-bash"] = true,
    ["low-slash"] = true, ["defensive-posture"] = true, puncturing = true }
function P.IsOneHandShield(id) return shieldFamilies[groups[id]] == true end
function P.IsCorpseLink(id, component)
    local family = groups[id]
    return component and component.corpseLink == true and (family == "corpse-siphon" or family == "corpse-tether")
end
-- The three patches occupy different positions. Score only the patch the
-- player estimates will hit the selected target.
function P.MergeDefensiveStance(effects, id, description, bar, shieldEquipped)
    if not (id == 38312 or id == 41352 or id == 41355 or id == 41358) or not shieldEquipped or not bar then return end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local block = number(text, "amount of damage you can block is increased by%s+([%d%.]+)%%")
    local cost = number(text, "cost of blocking is reduced by%s+([%d%.]+)%%")
    if block ~= 10 or cost ~= 10 or not text:find("while slotted and you have a shield equipped", 1, true) then return end
    local key = "skill:defensive-stance:slotted"
    local buff = effects[key] or { slotted = true, activeBars = {}, expires = 60, blockBonus = block / 100,
        blockCostReduction = cost / 100 }
    buff.activeBars[bar] = true
    effects[key] = buff
end
-- Life Giver casts the character's selected restoration morphs without their costs.
function P.OnslaughtEffect(state, percent, duration, now)
    if not state or not state.stats or not state.target then return nil end
    local stats, target = state.stats, state.target
    local modifiers = CombatCue.Effects.Modifiers(state.effects or {}, now, state.pools, state.bar)
    local pen = CombatCue.Damage.Penetration("physical", stats) or 0
    pen = math.max(0, pen + (modifiers.penetrationBonus or 0)
        + ((stats.champion or {}).forceOfNature or 0) * (modifiers.statusCount or 0)
        - (stats.baselinePenetrationBonus or 0))
    if stats.dismemberPen then
        local active = modifiers.dismemberActive
        if active == nil then active = (stats.dismemberBaseline or 0) > 0 end
        pen = math.max(0, pen + (active and stats.dismemberPen or 0) - (stats.dismemberBaseline or 0))
    end
    local total, weight = 0, 0
    local function add(armor, w)
        if armor and w > 0 then
            local effective = CombatCue.Damage.Resistance(armor, pen, modifiers.armorReduction, target.kind)
            total, weight = total + effective * w, weight + w
        end
    end
    if target.armor ~= nil then add(target.armor, 1)
    else for _, row in ipairs(target.armorScenarios or {}) do add(row.armor, math.max(0, row.weight or 1)) end end
    return { expires = now + duration, appliedAt = now, projected = true, onslaughtCrit = true,
        directPenetrationBonus = weight > 0 and total / weight * percent or 0 }
end
function P.BerserkerEffect(state, duration, now)
    local ignored = P.OnslaughtEffect(state, 1, duration, now)
    if not ignored or ignored.directPenetrationBonus <= 0 then return nil end
    return { expires = now + duration, appliedAt = now, projected = true, armorBonus = ignored.directPenetrationBonus }
end
function P.RestoreBerserker(snapshot, actions, lastUse, useEpoch, targetEpoch, now, names)
    if not snapshot or not CombatCue.State.Finite(now) or targetEpoch == nil then return end
    local latest, used
    for _, action in ipairs(actions or {}) do
        local hit, cast = action.effects and action.effects[1], lastUse and lastUse[action.id]
        local visible = names and names[string.lower(action.name or "")]
        if hit and hit.berserkerDuration and visible and visible.mine and CombatCue.State.Finite(visible.remaining)
            and CombatCue.State.Finite(cast) and cast <= now and useEpoch and useEpoch[action.id] == targetEpoch
            and (not used or cast > used) then latest, used = action, cast end
    end
    if not latest then return end
    local duration = latest.effects[1].berserkerDuration
    local visible = names[string.lower(latest.name or "")]
    local remaining = math.min(visible.remaining, duration - (now - used - (latest.cast or 0)))
    local effect = remaining > 0 and P.BerserkerEffect(snapshot, remaining, 0)
    if effect then
        snapshot.effects = snapshot.effects or {}
        snapshot.effects["skill:berserker-strike:resistance"] = effect
    end
end
function P.RestoreOnslaught(snapshot, actions, lastUse, useEpoch, targetEpoch, now, names)
    if not snapshot or not CombatCue.State.Finite(now) or targetEpoch == nil then return end
    local visible = names and names.onslaught
    if not visible or not visible.mine or not CombatCue.State.Finite(visible.remaining) or visible.remaining <= 0 then return end
    local latest, used
    for _, action in ipairs(actions or {}) do
        local hit, cast = action.effects and action.effects[1], lastUse and lastUse[action.id]
        if hit and hit.onslaughtPercent and CombatCue.State.Finite(cast) and cast <= now
            and useEpoch and useEpoch[action.id] == targetEpoch and (not used or cast > used) then
            latest, used = action, cast
        end
    end
    if not latest then return end
    local hit = latest.effects[1]
    local remaining = math.min(visible.remaining, hit.onslaughtDuration - (now - used - (latest.cast or 0)))
    if remaining <= 0 then return end
    local effect = P.OnslaughtEffect(snapshot, hit.onslaughtPercent, remaining, 0)
    if effect then
        snapshot.effects = snapshot.effects or {}
        snapshot.effects["skill:onslaught:grant"] = effect
    end
end
function P.ComposeLifeGiver(action, models, selfWard)
    if not action or not action.lifeGiver or action.lifeGiverComposed or not models then return false end
    local families = { "regeneration", "restoration-blessing", "steadfast-ward" }
    for _, family in ipairs(families) do
        local row = models[family]
        if not row or P.Family(row.id) ~= family or not row.model or not row.model.effects then return false end
    end
    for _, family in ipairs(families) do
        local row = models[family]
        if family ~= "steadfast-ward" or not row.model.wardSmartTarget or selfWard then
            for _, effect in ipairs(row.model.effects) do
                local copy = CombatCue.State.Copy(effect)
                if family == "regeneration" and copy.kind == "hot" then
                    copy.autoRegenerationId, copy.autoRegenerationName = row.id, row.name
                end
                action.effects[#action.effects + 1] = copy
            end
        end
    end
    action.lifeGiverComposed = true
    return true
end
function P.RestoreAutoBlock(snapshot, actions, lastUse, now, names)
    if not snapshot or not CombatCue.State.Finite(now) then return end
    local latest = {}
    for _, action in ipairs(actions or {}) do
        local used = lastUse and lastUse[action.id]
        for _, effect in ipairs(action.effects or {}) do
            if effect.autoBlock and CombatCue.State.Finite(used) and used <= now
                and (not latest[effect.key] or used > latest[effect.key].used) then
                latest[effect.key] = { action = action, effect = effect, used = used }
            end
        end
    end
    for key, row in pairs(latest) do
        local remaining = row.effect.duration - (now - row.used - (row.action.cast or 0))
        local visible = names and names[string.lower(row.action.name or "")]
        if visible and visible.mine and CombatCue.State.Finite(visible.remaining) then
            remaining = math.min(remaining, visible.remaining)
        elseif row.effect.duration > 1 and now - row.used > 0.5 then remaining = 0 end
        if remaining > 0 then
            snapshot.effects = snapshot.effects or {}
            local restored = CombatCue.State.Copy(row.effect)
            restored.expires, restored.sourceId, restored.projected = remaining, row.action.id, true
            snapshot.effects[key] = restored
        end
    end
end
function P.ConfigureWebs(action, assumed)
    if action and not assumed and action.webExplosion then
        table.remove(action.effects, 2)
        action.webExplosion, action.replacePending = nil, nil
    end
end
function P.RestoreWebs(snapshot, actions, lastUse, useEpoch, targetEpoch, now)
    if not snapshot or not CombatCue.State.Finite(now) or targetEpoch == nil then return end
    local latest
    for _, action in ipairs(actions or {}) do
        local used = lastUse and lastUse[action.id]
        if groups[action.id] == "tangling-webs" and action.webExplosion and CombatCue.State.Finite(used)
            and useEpoch and useEpoch[action.id] == targetEpoch
            and (not latest or used > lastUse[latest.id]) then latest = action end
    end
    if not latest then return end
    local used, hit = lastUse[latest.id], latest.effects[2]
    if now < used or not hit then return end
    local remaining = used + (latest.cast or 0) + hit.delay - now
    if remaining > 0 then
        snapshot.pending = snapshot.pending or {}
        snapshot.pending[#snapshot.pending + 1] = { time = remaining, component = CombatCue.State.Copy(hit),
            key = hit.replaceKey, sourceId = latest.id, multiplier = 1 }
    end
end
function P.ConfigureHealingOrb(action, assumed)
    return not action or not action.orbHealing or assumed == true
end
function P.ConfigureBloodAltar(action, assumed)
    return action and assumed == true
end
function P.RestoreBloodAltar(snapshot, actions, lastUse, now)
    for _, action in ipairs(actions or {}) do
        if groups[action.id] == "blood-altar" then
            local effect = action.effects and action.effects[1]
            local used = lastUse and lastUse[action.id]
            if effect and effect.key == "skill:blood-altar:lifesteal" and CombatCue.State.Finite(used) and now >= used then
                local remaining = effect.duration - (now - used)
                if remaining > 0 then
                    snapshot.effects = snapshot.effects or {}
                    snapshot.effects[effect.key] = { expires = remaining, trackName = "minor lifesteal", target = true, projected = true }
                end
            end
        end
    end
end
function P.ConfigureSteadfastWard(action, selfTarget)
    return not action or not action.wardSmartTarget or selfTarget == true
end
function P.ConfigurePowerBash(action, assumed)
    if action and action.bashStun and not assumed then
        table.remove(action.effects, 2)
        action.replacePending = nil
        action.bashStun = nil
    end
end
function P.RestorePowerBash(snapshot, actions, lastUse, useEpoch, targetEpoch, now, names)
    local visible = names and names.resentment
    if visible and CombatCue.State.Finite(visible.remaining) and visible.remaining > 0 then
        snapshot.effects = snapshot.effects or {}
        snapshot.effects["skill:power-slam:resentment"] = { expires = math.min(10, visible.remaining) }
    end
    local latest, selected
    for _, action in ipairs(actions or {}) do
        local used = lastUse and lastUse[action.id]
        if action.bashStun and CombatCue.State.Finite(used) and used <= now
            and now - used < action.bashStun and targetEpoch and useEpoch and useEpoch[action.id] == targetEpoch
            and (not latest or used > latest) then latest, selected = used, action end
    end
    if selected and selected.effects[2] then
        local hit = CombatCue.State.Copy(selected.effects[2])
        hit.classSkill, hit.skillClassName, hit.castBar = selected.classSkill, selected.class, selected.bar
        snapshot.pending = snapshot.pending or {}
        snapshot.pending[#snapshot.pending + 1] = { time = selected.bashStun - (now - latest), key = hit.replaceKey,
            sourceId = selected.id, component = hit, multiplier = 1 }
    end
end
function P.NormalizePowerSlamCost(action, visible)
    if not action or not action.powerSlam or not visible or not CombatCue.State.Finite(visible.remaining)
        or visible.remaining <= 0 then return end
    for pool, cost in pairs(action.costs or {}) do
        if pool ~= "ultimate" then action.costs[pool] = cost / (1 - action.powerSlam.reduction) end
    end
end
function P.ConfigureRuneCage(action, assumed)
    return groups[action.id] ~= "rune-cage" or assumed == true
end
function P.ConfigureFireRune(action, assumed)
    return groups[action.id] ~= "fire-rune" or assumed == true
end
function P.ConfigureFrozen(action, assumed)
    return groups[action.id] ~= "frozen-gate" or assumed == true
end
function P.ConfigureGrasp(action, patch)
    local rule = action.graspRule
    if not rule then return true end
    if not patch or patch < 1 or patch > 3 or patch % 1 ~= 0 then return false end
    if rule.maim then
        action.effects = { CombatCue.State.Copy(rule.maim) }
    else
        local hit = { kind = "direct", amount = rule.hit, damageType = "cold", targetMode = "single" }
        if patch == 1 then hit.statusBaseChance = 1 end
        if patch == 3 then hit.createsCorpse = 6 end
        action.effects = { hit }
        if patch == 2 then
            action.effects[2] = { kind = "dot", key = "skill:ghostly-embrace:dot", amount = rule.dot / rule.duration,
                damageType = "cold", targetMode = "single", duration = rule.duration, interval = 1 }
        end
    end
    return true
end
function P.ConfigureEncase(action, inFront)
    if groups[action.id] ~= "encase" then return true end
    return inFront == true
end
function P.ConfigureFearTrap(action, enabled)
    local id = action.id
    if id ~= 37475 and id ~= 38080 and id ~= 38088 and id ~= 38096 then return end
    if not enabled then action.effects, action.liveReady = {}, false end
end
function P.IsBoundArmor(id) return groups[id] == "bound-armor" end
function P.IsShatterspike(id) return id == 20323 or id == 23834 or id == 23838 or id == 23842 end
function P.IsFetcher(id) return type(id) == "number" and id >= 86027 and id <= 86030 end
function P.ConfigureDive(action, inRange)
    if groups[action.id] ~= "dive" or not action.diveOffBalanceDuration or not action.effects[1] then return end
    if inRange then action.effects[1].offBalanceDuration = action.diveOffBalanceDuration end
end
local heatLive = { targets = {}, charge = {} }
local heatKey = "skill:heat-shock:target"
function P.IsHeat(id) return groups[id] == "magma-fist" end
function P.HeatHit(state, rule, now)
    local old = state.effects[heatKey]
    local stacks = {}
    for _, expires in ipairs(old and old.heatShock and old.heatShock.stacks or {}) do
        if expires > now then stacks[#stacks + 1] = expires end
    end
    table.sort(stacks)
    local charge = state.heatCharge or { readyAt = 0 }
    if #stacks >= rule.cap then
        if (charge.readyAt or 0) <= now then
            charge.untilTime, charge.readyAt = now + rule.window, now + rule.cooldown
        end
        table.remove(stacks, 1)
    end
    stacks[#stacks + 1] = now + rule.duration
    state.heatCharge = charge
    state.effects[heatKey] = { target = true, expires = math.max(stacks[#stacks], charge.readyAt or 0),
        heatShock = { flat = rule.flat, stacks = stacks } }
end
function P.ConsumeHeat(state, action)
    local hit = action.effects and action.effects[1]
    if not hit or not hit.heatShock or not state.heatCharge or (state.heatCharge.untilTime or 0) <= state.t then return action end
    action = CombatCue.State.Copy(action)
    action.effects[1].amount = action.effects[1].amount * (1 + hit.heatShock.bonus)
    state.heatCharge.untilTime = nil
    return action
end
function P.ObserveHeatCast(id, now)
    if P.IsHeat(id) and (heatLive.charge.untilTime or 0) > now then heatLive.charge.untilTime = nil end
end
function P.ObserveHeatHit(id, target, now)
    if not P.IsHeat(id) or not target or target <= 0 then return end
    local rule = { flat = 66, duration = 7, cap = 3, window = 6, bonus = 0.66, cooldown = 6 }
    local entry = heatLive.targets[target]
    local count, oldest, oldestTime = 0, nil, math.huge
    for key, row in pairs(heatLive.targets) do
        count = count + 1
        if row.at < oldestTime then oldest, oldestTime = key, row.at end
    end
    if not entry and count >= 16 and oldest then heatLive.targets[oldest] = nil end
    local state = { effects = { [heatKey] = entry and entry.effect }, heatCharge = heatLive.charge }
    P.HeatHit(state, rule, now)
    heatLive.targets[target] = { at = now, effect = state.effects[heatKey] }
    heatLive.charge = state.heatCharge
end
function P.RestoreHeat(snapshot, target, visible, now)
    local charge = heatLive.charge
    if (charge.readyAt or 0) > now or (charge.untilTime or 0) > now then
        snapshot.heatCharge = { readyAt = math.max(0, (charge.readyAt or now) - now),
            untilTime = (charge.untilTime or 0) > now and charge.untilTime - now or nil }
    end
    if not visible or visible.mine ~= true or not visible.remaining or visible.remaining <= 0 then return end
    local count = math.min(3, math.max(1, visible.stacks or 1))
    local prior = heatLive.targets[target]
    local stacks = {}
    for _, expires in ipairs(prior and prior.effect.heatShock.stacks or {}) do
        if expires > now and #stacks < count then stacks[#stacks + 1] = expires - now end
    end
    while #stacks < count do stacks[#stacks + 1] = math.min(7, visible.remaining) end
    snapshot.effects = snapshot.effects or {}
    snapshot.effects[heatKey] = { target = true, expires = math.min(7, visible.remaining),
        heatShock = { flat = 66, stacks = stacks } }
end
function P.RestoreWings(snapshot, actions, used, now)
    local latest, at
    for _, action in ipairs(actions or {}) do
        local cast = used[action.id]
        if groups[action.id] == "draconic-wings" and cast and (not at or cast > at) then latest, at = action, cast end
    end
    if not latest or now < at or now >= at + 6 then return end
    for _, component in ipairs(latest.effects or {}) do
        if component.key == "skill:wings:projectiles" then
            snapshot.effects[component.key] = { expires = at + 6 - now, sourceId = latest.id,
                projectileTakenMultiplier = component.projectileTakenMultiplier }
            return
        end
    end
end
function P.OverloadHeavyAction(bar, seconds)
    seconds = CombatCue.State.Finite(seconds) and seconds or 2
    return { key = "overload-heavy:" .. tostring(bar), bar = bar, kind = "heavy", name = "Overload heavy channel",
        cast = math.floor(math.max(1, math.min(3, seconds))), noWeave = true, overloadHeavy = true,
        allowPartialChannel = true, liveReady = true, confidence = 0.35, effects = {}, costs = {} }
end
function P.RestoreOverload(snapshot, actions, names)
    if not names then return end
    for _, action in ipairs(actions or {}) do
        local rule = action.overloadToggle
        if rule and (names[string.lower(action.name or "")] or names.overload
            or names["energy overload"] or names["power overload"]) then
            snapshot.overload = CombatCue.State.Copy(rule)
            snapshot.overload.id = action.id
            return
        end
    end
end
function P.ConfigureCircle(action, inside)
    return groups[action.id] ~= "protection-circle" or action.source ~= "update51 template" or inside == true
end
function P.ConfigureMines(action, targetTriggers, selfTriggers)
    if action.source ~= "update51 template" or groups[action.id] ~= "daedric-mine" then return true end
    local enabled = action.mineWard and selfTriggers or (not action.mineWard and targetTriggers)
    return enabled and true or false
end
function P.ConfigurePullChain(action, unpullable)
    if action.source == "update51 template" and groups[action.id] == "pull-chain" and action.chainRefund and unpullable then
        action.effects[1].onHitCostRefund = "magicka"
    end
end
function P.ConfigureTotem(action, selfInside, targetInside)
    if action.source ~= "update51 template" or groups[action.id] ~= "totem" then return end
    local remote = action.id % 10000000 == 118380
    for i = #action.effects, 1, -1 do
        local e = action.effects[i]
        if (e.totemSelf and remote and not selfInside) or (e.totemTarget and not targetInside) then
            table.remove(action.effects, i)
        end
    end
end
function P.ConfigureShroud(action, inPath)
    if groups[action.id] ~= "vibrant-shroud" then return end
    if not inPath and action.effects[2] and action.effects[2].key == "skill:shroud:maim" then
        table.remove(action.effects, 2)
    end
end
function P.ConfigureSweep(action, inPath)
    if groups[action.id] ~= "sweep" or not action.sweepPathBonus then return end
    for _, component in ipairs(action.effects or {}) do
        component.primaryMultiplier = inPath and (1 + action.sweepPathBonus) or nil
    end
end
function P.ConfigureSoulTether(action, inRange)
    if groups[action.id] == "soul-shred" and action.soulTether and not inRange then
        table.remove(action.effects, 2)
    end
end
function P.RestoreDive(snapshot, actions, names)
    local visible = names and names["screaming cliff racer"]
    if not visible or not visible.remaining or visible.remaining <= 0 then return false end
    for _, action in ipairs(actions or {}) do
        local rule = groups[action.id] == "dive" and action.effects[1] and action.effects[1].onOffBalancePower
        if rule then
            snapshot.effects["skill:screaming-cliff-racer:power"] = { expires = math.min(rule.duration, visible.remaining),
                powerBonus = rule.base }
            return true
        end
    end
    return false
end
-- The form's aura is visible on the player. Estimate its pulse phase from
-- remaining duration when a snapshot is rebuilt.
function P.RestoreStormForms(snapshot, actions, names)
    for _, action in ipairs(actions or {}) do
        if groups[action.id] == "lightning-form" or groups[action.id] == "magma" then
            local pulse = action.effects and action.effects[groups[action.id] == "magma" and 2 or 1]
            local name = pulse and pulse.trackName
            local visible = name and names and names[name]
            if pulse and pulse.kind == "dot" and visible and visible.remaining > 0
                and visible.remaining <= pulse.duration and pulse.interval > 0 then
                local elapsed = pulse.duration - visible.remaining
                local ticks = math.floor(elapsed / pulse.interval)
                local tick = CombatCue.State.Copy(pulse)
                tick.kind, tick.damageClass = "direct", "periodic"
                snapshot.effects[pulse.key] = { expires = visible.remaining, nextTick = (ticks + 1) * pulse.interval - elapsed,
                    interval = pulse.interval, tickCount = ticks, component = tick, multiplier = 1, sourceId = action.id }
            end
        end
    end
end
-- Restore only a witnessed cast. A witnessed weapon hit consumes its charge.
function P.RestoreImbue(snapshot, actions, now)
    if not imbueWeapon.at or not CombatCue.State.Finite(now) or now < imbueWeapon.at or now >= imbueWeapon.at + 6 then return end
    for _, action in ipairs(actions or {}) do
        if action.id == imbueWeapon.id and groups[action.id] == "imbue-weapon" then
            local bonus, charge = action.effects[1], action.effects[2]
            if not bonus or not charge or not charge.weaponProc then return end
            snapshot.effects = snapshot.effects or {}
            local remaining = 6 - (now - imbueWeapon.at)
            snapshot.effects[bonus.key] = { expires = remaining, weaponAttackBonus = bonus.weaponAttackBonus }
            if not imbueWeapon.spent then
                snapshot.effects[charge.key] = { expires = remaining, weaponProc = CombatCue.State.Copy(charge.weaponProc) }
            end
            return
        end
    end
end
-- Reconstruct only the most recent observed Crystal Weapon cast and confirmed hits.
function P.RestoreCrystalWeapon(snapshot, actions, target, now)
    if not crystalWeapon.at or now < crystalWeapon.at then return end
    local action
    for _, candidate in ipairs(actions or {}) do
        if candidate.id == crystalWeapon.id then action = candidate; break end
    end
    if not action or not action.effects or not action.effects[1] or not action.effects[1].weaponCharges then return end
    local charge, discount = action.effects[1], action.effects[2]
    local age, hits = now - crystalWeapon.at, crystalWeapon.hits or 0
    snapshot.effects = snapshot.effects or {}
    if age < charge.duration and hits < 3 then
        local rule = CombatCue.State.Copy(charge.weaponCharges)
        rule.remaining, rule.firstRemaining = 3 - hits, hits == 0 and 1 or 0
        snapshot.effects[charge.key] = { expires = charge.duration - age, weaponCharges = rule }
    end
    if discount and crystalWeapon.discountAt and now < crystalWeapon.discountAt + discount.duration then
        snapshot.effects[discount.key] = { expires = crystalWeapon.discountAt + discount.duration - now,
            costReduction = discount.costReduction, consumeOnNonUltimate = true, projected = true }
    end
    if crystalWeapon.hitAt and crystalWeapon.target == target and now >= crystalWeapon.hitAt
        and now < crystalWeapon.hitAt + charge.weaponCharges.armorTime then
        snapshot.effects["skill:crystal-weapon:armor"] = { expires = crystalWeapon.hitAt + charge.weaponCharges.armorTime - now,
            armorReduction = charge.weaponCharges.armor, target = true }
    end
end
-- Winter Storm follows the caster. Restore only a recent observed cast.
function P.RestoreWinterStorm(snapshot, actions, lastUse, now)
    local latest, used
    for _, action in ipairs(actions or {}) do
        local at = lastUse and lastUse[action.id]
        if groups[action.id] == "winter-storm" and at and at <= now and (not used or at > used) then
            latest, used = action, at
        end
    end
    if not latest then return end
    local age = now - used
    local effects = latest.effects or {}
    local pulse, protection, ramp = effects[1], effects[2], effects[3]
    if not pulse or pulse.key ~= "skill:winter-storm:pulse" or not pulse.duration or not pulse.interval
        or (ramp and (not ramp.stormRamp or not ramp.duration or not ramp.key)) then return end
    if age >= math.max(pulse.duration, ramp and ramp.duration or 0) then return end
    snapshot.effects = snapshot.effects or {}
    if age < pulse.duration then
        local tick = CombatCue.State.Copy(pulse)
        tick.kind, tick.damageClass = "direct", "periodic"
        local ticks = math.floor(age / pulse.interval)
        snapshot.effects[pulse.key] = { expires = pulse.duration - age, nextTick = (ticks + 1) * pulse.interval - age,
            interval = pulse.interval, tickCount = ticks, component = tick, multiplier = 1, sourceId = latest.id }
        if protection and not snapshot.effects[protection.key] then
            local buff = CombatCue.State.Copy(protection)
            buff.expires, buff.appliedAt = pulse.duration - age, -age
            snapshot.effects[buff.key] = buff
        end
    end
    if ramp and age < ramp.duration then
        snapshot.effects[ramp.key] = { expires = ramp.duration - age, appliedAt = -age, stormRamp = CombatCue.State.Copy(ramp.stormRamp) }
    end
end
-- Take Flight's fury has no dependable exposed effect identity. The last
-- observed cast provides a bounded estimate until its tooltip duration ends.
function P.RestoreTakeFlight(snapshot, actions, lastUse, now)
    for _, action in ipairs(actions or {}) do
        if groups[action.id] == "take-flight" then
            local buff = action.effects and action.effects[2]
            local used = lastUse and lastUse[action.id]
            if buff and buff.key == "skill:take-flight:fury" and used and used <= now then
                local remaining = buff.duration - (now - used)
                if remaining > 0 then
                    snapshot.effects[buff.key] = { expires = remaining, damageMultiplier = buff.damageMultiplier,
                        monsterDamageBonus = buff.monsterDamageBonus, trackName = buff.trackName }
                end
            end
        end
    end
end
-- Flare grants Major Protection while slotted. Its reveal and stun are
-- unscored because enemy stealth and control immunity are not observable.
local flareSlots = { [61489] = true, [63356] = true, [63363] = true, [63370] = true,
    [61519] = true, [63377] = true, [63384] = true, [63391] = true,
    [61524] = true, [63399] = true, [63407] = true, [63415] = true }
function P.IsFlareSlot(id) return flareSlots[id] == true end
function P.FlareSlotRule(id, description)
    if not flareSlots[id] then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local pct = number(text, "while slotted you gain major protection, reducing your damage taken by%s+([%d%.]+)%%")
    if pct ~= 10 then return nil end
    return pct / 100
end
function P.MergeFlareSlot(effects, id, description, bar)
    if bar == nil or not P.FlareSlotRule(id, description) then return false end
    local key = "skill:support:flare:protection"
    local effect = effects[key] or CombatCue.Effects.NamedBuff("major protection", 3600)
    effect.expires, effect.slotted = 3600, true
    effect.activeBars = effect.activeBars or {}
    effect.activeBars[bar] = true
    effects[key] = effect
    return true
end
function P.ReconcileFlareSlot(effects, visible, activeBar, permanent)
    local flare, observed = effects["skill:support:flare:protection"], effects["major-protection"]
    if flare and flare.activeBars[activeBar] and visible and visible.indefinite
        and not permanent and observed and not observed.slotted then
        effects["major-protection"] = nil
    end
end
-- Temporal Guard grants Minor Protection while slotted. Its rewind needs
-- historical resources and position, so the activation remains unscored.
local temporalSlots = { [103564] = true, [20103564] = true, [30103564] = true, [40103564] = true }
function P.IsTemporalSlot(id) return temporalSlots[id] == true end
function P.TemporalSlotRule(id, description)
    if not temporalSlots[id] then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local pct = number(text, "while slotted you gain minor protection, reducing your damage taken by%s+([%d%.]+)%%")
    if pct ~= 5 then return nil end
    return pct / 100
end
function P.MergeTemporalSlot(effects, id, description, bar)
    if bar == nil or not P.TemporalSlotRule(id, description) then return false end
    local key = "skill:psijic:temporal-guard:protection"
    local effect = effects[key] or CombatCue.Effects.NamedBuff("minor protection", 3600)
    effect.expires, effect.slotted = 3600, true
    effect.activeBars = effect.activeBars or {}
    effect.activeBars[bar] = true
    effects[key] = effect
    return true
end
function P.ReconcileTemporalSlot(effects, visible, activeBar, permanent)
    local temporal, observed = effects["skill:psijic:temporal-guard:protection"], effects["minor-protection"]
    if temporal and temporal.activeBars[activeBar] and visible and visible.indefinite
        and not permanent and observed and not observed.slotted then
        effects["minor-protection"] = nil
    end
end
-- Guild skills grant Major Savagery on the bar where they are slotted.
-- Inner Light also changes maximum Magicka. Reveal and flank events are unscored.
local guildSlots = {
    [35762] = "hunter", [42602] = "hunter", [42606] = "hunter", [42610] = "hunter",
    [40194] = "hunter", [42614] = "hunter", [42619] = "hunter", [42624] = "hunter",
    [40195] = "hunter", [42629] = "hunter", [42635] = "hunter", [42641] = "hunter",
    [30920] = "magelight", [42410] = "magelight", [42414] = "magelight", [42418] = "magelight",
    [40478] = "inner-light", [42422] = "inner-light", [42426] = "inner-light", [42430] = "inner-light",
    [40483] = "magelight", [42443] = "magelight", [42449] = "magelight", [42455] = "magelight",
}
function P.GuildSlotFamily(id) return guildSlots[id] end
function P.GuildSlotRule(id, description)
    local family = guildSlots[id]
    if not family then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local crit = number(text, "while slotted gain major savagery, increasing critical chance by%s+([%d%.]+)%%")
    local magicka = number(text, "max magicka is increased by%s+([%d%.]+)%%")
    local expected = ({ [40478] = 2, [42422] = 3, [42426] = 4, [42430] = 5 })[id]
    if id == 40478 and magicka and magicka >= 2 and magicka <= 5 and magicka % 1 == 0 then expected = magicka end
    if crit ~= 12 or (family == "inner-light" and (not expected or magicka ~= expected))
        or (family ~= "inner-light" and magicka) then return nil end
    local flankRanks = { [40195] = 2, [42629] = 3, [42635] = 4, [42641] = 5 }
    local flank = number(text, "gain minor berserk for%s+([%d%.]+)%s+seconds after dealing critical damage from an enemy's flank")
    if id == 40195 and flank and flank >= 2 and flank <= 5 and flank % 1 == 0 then flankRanks[id] = flank end
    if flank ~= flankRanks[id] then flank = nil end
    return { family = family, crit = crit / 100, magicka = magicka and magicka / 100 or nil, flank = flank }
end
function P.MergeGuildSlot(effects, id, description, bar)
    local rule = P.GuildSlotRule(id, description)
    if not rule or bar == nil then return nil end
    local key = "skill:guild:major-savagery"
    local buff = effects[key] or CombatCue.Effects.NamedBuff("major savagery", 60)
    buff.key, buff.expires, buff.slotted = key, 60, true
    buff.activeBars = buff.activeBars or {}
    buff.activeBars[bar] = true
    effects[key] = buff
    if rule.flank then
        local hunter = effects["skill:guild:camouflaged-hunter"] or { expires = 60, slotted = true, activeBars = {} }
        hunter.activeBars[bar], hunter.hunterDuration = true, rule.flank
        effects["skill:guild:camouflaged-hunter"] = hunter
    end
    return rule
end
function P.ProjectCamouflagedHunter(state, chance)
    local slot = state.effects["skill:guild:camouflaged-hunter"]
    if not state.assumeFlanking or not slot or slot.expires <= state.t or not slot.activeBars[state.bar] or chance <= 0 then return end
    local key = "skill:guild:camouflaged-hunter:flank"
    local success
    if state.randomState then success = CombatCue.Probability.Roll(state.randomState, chance)
    else
        local cumulative = 1 - (1 - (state.procProbability[key] or 0)) * (1 - math.min(1, chance))
        state.procProbability[key] = cumulative
        success = cumulative >= (state.procConfidence or 0.8)
    end
    if success then
        state.procProbability[key] = 0
        local buff = CombatCue.Effects.NamedBuff("minor berserk", slot.hunterDuration)
        buff.expires, buff.projected = state.t + slot.hunterDuration, true
        state.effects[buff.key] = buff
    end
end
-- An indefinite visible buff can be the active guild slot itself. Keep timed
-- sources and known permanent equipment, which can continue across a bar swap.
function P.ReconcileGuildSlot(effects, visible, activeBar, permanent)
    local guild, observed = effects["skill:guild:major-savagery"], effects["major-savagery"]
    if guild and guild.activeBars and guild.activeBars[activeBar] and visible and visible.indefinite
        and not permanent and observed and not observed.slotted then
        effects["major-savagery"] = nil
    end
end
function P.BoundSlotted(id, description)
    local family = groups[id]
    if family == "falcons-swiftness" then
        local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
        if not text:find("while slotted", 1, true) then return {} end
        local name, value
        if id >= 86041 and id <= 86044 then
            name, value = "minor evasion", number(text, "area attacks by%s+([%d%.]+)%%")
            if value ~= 10 then return {} end
        elseif id >= 86045 and id <= 86048 then
            name, value = "minor berserk", number(text, "damage done by%s+([%d%.]+)%%")
            if value ~= 5 then return {} end
        else return {} end
        local buff = CombatCue.Effects.NamedBuff(name, 60)
        buff.key, buff.slotted = "skill:falcon:slotted:" .. name, true
        return { buff }
    end
    if family == "aura" then
        local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
        if not text:find("slotted on either bar", 1, true) or not text:find("15%", 1, true)
            or not text:find("minor endurance", 1, true) or not text:find("minor fortitude", 1, true)
            or not text:find("minor intellect", 1, true) then return {} end
        local buffs = {}
        for _, name in ipairs({ "minor endurance", "minor fortitude", "minor intellect" }) do
            local buff = CombatCue.Effects.NamedBuff(name, 60)
            buff.slotted = true
            buffs[#buffs + 1] = buff
        end
        return buffs
    end
    if family ~= "bound-armor" and family ~= "bound-armaments" and family ~= "scholarship" and family ~= "inferno"
        and family ~= "cloak" and family ~= "siphoning" then return {} end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    if not text:find("slotted on either", 1, true) then return {} end
    local names = {}
    if family == "siphoning" then
        local heal = number(text, "heals you for%s+([%d,]+)%s+health")
        local interval = number(text, "once every%s+([%d%.]+)%s+second")
        if not heal or heal <= 0 or not interval or interval < 0.5 or interval > 10 then return {} end
        local leech = id == 36908 or id == 37989 or id == 38002 or id == 38015
        local attacks = id == 36935 or id == 38028 or id == 38039 or id == 38050
        local name = leech and "leeching strikes" or (attacks and "siphoning attacks" or "siphoning strikes")
        local effects = { { kind = "heal", amount = heal, isProc = true, procSource = "skill proc" } }
        local proc = { key = "skill:siphoning", name = name, cooldown = interval,
            trigger = { event = "damage", activeEffect = "skill:siphoning:slotted", persistWhileActive = true },
            activeBars = { [HOTBAR_CATEGORY_PRIMARY or 1] = true, [HOTBAR_CATEGORY_BACKUP or 2] = true },
            effects = effects }
        if leech then
            local reduction = number(text, "cost of your next leeching strikes by%s+([%d%.]+)%%")
            local cap = number(text, "stacking up to%s+([%d]+)%s+times")
            if not reduction or reduction <= 0 or reduction > 20 or not cap or cap < 1 or cap > 10 then return {} end
            proc.onTriggerMechanic = { key = "name:leeching strikes", generate = 1, cap = cap, duration = 60 }
        elseif attacks then
            local restore = number(text, "restores%s+([%d,]+)%s+magicka and stamina")
            if not restore or restore <= 0 or restore > 10000 then return {} end
            effects[2] = { kind = "resource", pool = "magicka", amount = restore }
            effects[3] = { kind = "resource", pool = "stamina", amount = restore }
        end
        return { { kind = "buff", key = "skill:siphoning:slotted", trackName = name,
            duration = 60, slotted = true, triggeredProc = proc } }
    elseif family == "scholarship" then
        local power = number(text, "major brutality, increasing your weapon and spell damage by%s+([%d%.]+)%%")
        if power and power > 0 and power <= 50 then
            return { { kind = "buff", key = "major-brutality", trackName = "major brutality",
                duration = 60, powerPercent = power / 100, slotted = true } }
        end
    elseif (family == "bound-armor" or family == "cloak") and text:find("minor protection", 1, true) then
        names[#names + 1] = "minor protection"
        if text:find("minor resolve", 1, true) then names[#names + 1] = "minor resolve" end
    elseif (family == "bound-armaments" or family == "inferno") and text:find("major savagery", 1, true) then
        names[#names + 1] = "major savagery"
    end
    local buffs = {}
    for _, name in ipairs(names) do
        local buff = CombatCue.Effects.NamedBuff(name, 60)
        buff.slotted = true
        buffs[#buffs + 1] = buff
    end
    return buffs
end
function P.NormalizeLeechCost(action, observed, baseCost)
    if not action or not action.stackCostReduction or not action.costs or not observed then return end
    local count = math.max(0, math.min(10, observed.stacks or 0))
    local factor = 1 - count * action.stackCostReduction.fraction
    if factor > 0.001 then
        action.costs.health = (action.costs.health or 0) / factor
    elseif type(baseCost) == "number" and baseCost > 0 then
        action.costs.health = baseCost
    else
        -- The base health cost is unavailable, so do not forecast a free recast.
        action.costs.health = 4000
    end
end
-- The slot cost may already include the live fatigue. Retain only observed casts
-- and normalize that cost before projecting future casts.
function P.ObserveFatigue(id, now)
    if groups[id] ~= "bolt-escape" or not CombatCue.State.Finite(now) then return end
    local old = P.fatigueObservation
    local count = old and old.expires > now and old.count or 0
    P.fatigueObservation = { count = math.min(10, count + 1), expires = now + 4 }
end
function P.FatigueSnapshot(now)
    local row = P.fatigueObservation
    if not row or not CombatCue.State.Finite(now) or row.expires <= now then return nil end
    return { count = row.count, expires = row.expires - now }
end
function P.NormalizeFatigueCost(action, now)
    if not action or not action.stackScaling or action.stackScaling.key ~= "fatigue:bolt-escape" then return end
    local observed = P.FatigueSnapshot(now)
    local factor = 1 + (action.costPerStack or 0) * (observed and observed.count or 0)
    if factor > 0 then
        for pool, cost in pairs(action.costs or {}) do if pool == "magicka" then action.costs[pool] = cost / factor end end
    end
end
function P.ConfigureStreak(action, enabled)
    for _, effect in ipairs(action.effects or {}) do
        if effect.kind == "direct" then effect.landingChance = enabled and 1 or 0 end
    end
end
function P.IsCastSelfHot(id, component)
    return component and component.kind == "hot" and
        ((groups[id] == "panacea" and component.key == "skill:panacea:heal")
        or (groups[id] == "barrier" and component.key == "skill:barrier:heal")
        or (groups[id] == "protection-circle" and component.key == "skill:circle:heal"))
end
function P.IsCastTargetDot(id, component)
    if not component or component.kind ~= "dot" then return false end
    return (groups[id] == "ballista" and component.key == "skill:ballista:arrows")
        or (groups[id] == "arrow-spray" and component.key == "skill:acid-spray:dot")
        or ((groups[id] == "destructive-touch" or groups[id] == "destructive-reach") and component.key == "skill:destructive-touch:dot")
        or (groups[id] == "soultrap" and component.key == "soul-trap:dot")
        or (groups[id] == "claws" and component.key == "skill:rending-claws:bleed")
        or (groups[id] == "grasp" and component.key == "skill:ghostly-embrace:dot")
        or (groups[id] == "dawnbreaker" and component.key == "skill:dawnbreaker:dot")
end
function P.IsGround(id, component)
    local family = groups[id]
    if family == "orb" and component and component.kind == "hot" and component.key == "orb:healing" then return true end
    if family == "elemental-rage" and component and component.kind == "dot" and component.key == "skill:elemental-rage:storm" then return true end
    if family == "blood-altar" and component and component.key == "skill:blood-altar:lifesteal" then return true end
    if family == "path" and component and (component.kind == "dot" or component.kind == "hot") then return true end
    if (family == "grand-healing" or family == "domain" or family == "cleansing-ritual" or family == "healing-seed" or family == "healing-forest" or family == "hearthfire" or family == "negate-field") and component and component.kind == "hot" then return true end
    return component and component.kind == "dot" and (family == "wall" or family == "volley"
        or family == "meteor" or family == "shards" or family == "orb" or family == "caltrops" or family == "stampede" or family == "boneyard" or family == "bladecloak" or family == "standard" or family == "eye" or family == "splash" or family == "nova" or family == "veil-of-blades" or family == "winter-shards" or family == "cleansing-ritual" or family == "negate-field")
end
-- These target-bound effects use an estimated offensive snapshot. Other
-- effects retain their own behavior or the dynamic fallback.
function P.UsesOffenseSnapshot(id)
    local family = groups[id]
    return family == "poisonarrow" or family == "searing" or family == "cripple"
end
function P.LandingKind(id, component)
    if (id == 83642 or id == 86530 or id == 86532 or id == 86534)
        and component and component.key == "skill:elemental-rage:storm" then return "target" end
    if groups[id] == "atronach" and component and (component.kind == "direct" or component.kind == "summon") then
        return "ground"
    end
    if groups[id] == "tangling-webs" and component and component.kind == "direct" then return "ground" end
    if groups[id] == "fire-rune" and component and (component.kind == "direct" or component.kind == "dot") then return "ground" end
    if groups[id] == "meteor" and component and component.kind == "direct" then return "delayed" end
    if groups[id] == "dawnbreaker" and component and (component.kind == "direct" or component.kind == "dot") then
        return "target"
    end
    if P.IsGround(id, component) then return "ground" end
    local family = groups[id]
    if component and component.kind == "direct" and (component.delay or 0) >= 1 then
        if family == "fossilize" or family == "colossus" then return "delayed" end
        if family == "wall" or family == "trap" then return "ground" end
        if family == "shalk" or family == "blastbones" or family == "frozen-gate" then return "delayed" end
    end
end
function P.IsVenom(id)
    return id == 117624 or id == 20117624 or id == 30117624 or id == 40117624
end
function P.ChargeAmount(component, percent)
    if not component.distanceBonus then return component.amount end
    return component.amount * (1 + component.distanceBonus * math.max(0, math.min(100, tonumber(percent) or 0)) / 100)
end
function P.ConfigureGuardian(action, assumed)
    if not assumed or not action.guardianCost then return false end
    local cost = action.costs and action.costs.ultimate or 0
    action.costs = { ultimate = cost > 0 and cost or action.guardianCost }
    return true
end
function P.ConfigurePetSpecial(action, assumed, maxHealth)
    if not assumed or not action.petSpecialCost then return false end
    local slotCost = action.costs and action.costs.magicka or 0
    -- These summon tooltips list a 3510 base cost. Estimate the special's
    -- cost using the slot's observed cost ratio.
    local ratio = slotCost > 0 and slotCost / 3510 or 1
    action.costs = { magicka = action.petSpecialCost * ratio }
    if action.petHealthScaled and maxHealth and maxHealth > 0 then
        action.effects[1].healthScaleBaseline = maxHealth
    end
    return true
end
function P.ConfigureForest(action, linger)
    if groups[action.id] ~= "healing-forest" or action.source ~= "update51 template" or not linger then return end
    if action.id == 85807 or action.id == 93972 or action.id == 93973 or action.id == 93974 then
        action.effects[2].duration = 10
    end
end
function P.ConfigureSeed(action, enemyInside)
    if groups[action.id] ~= "healing-seed" or action.source ~= "update51 template" or enemyInside then return end
    for i = #action.effects, 1, -1 do
        if action.effects[i].seedEnemy then table.remove(action.effects, i) end
    end
end
function P.ConfigureRuneFocus(action, inside)
    if groups[action.id] ~= "rune-focus" then return end
    for _, effect in ipairs(action.effects or {}) do
        if effect.key == "skill:rune-focus:heal" and effect.runeFocusBase then
            effect.amount = effect.runeFocusBase * (inside and 3 or 1)
        end
    end
end
local impulseAfterburn = {
    impulse = { 223/1687,225/1705,227/1724,230/1742 },
    pulsar = { 231/1742,233/1742,236/1742,238/1742 },
    ["elemental-ring"] = { 231/1742,233/1761,236/1780,238/1799 },
}
local function build(id, description, cast, channeled, abilityDuration)
    local family = groups[id]
    if not family then return nil end
    local text = string.lower(description or "")
    text = string.gsub(string.gsub(text, "|c%x%x%x%x%x%x", ""), "|r", "")
    if family == "bone-shield" and not channeled and (cast or 0) == 0 then
        local shield = number(text, "damage shield that absorbs up to%s+([%d,]+)%s+damage")
        local duration = number(text, "damage for%s+([%d%.]+)%s+seconds")
        local reflection = number(text, "returns%s+([%d%.]+)%% of direct damage absorbed")
        local spiked = id == 42138 or id == 43313 or id == 43318 or id == 43323
        local surge = id == 42176 or id == 43328 or id == 43331 or id == 43334
        local expected = ({ [42138] = 85, [43313] = 90, [43318] = 95, [43323] = 100 })[id]
        if not shield or shield <= 0 or duration ~= 6 or not text:find("scales off your max health", 1, true)
            or not text:find("synergy", 1, true) or spiked ~= (reflection ~= nil)
            or (spiked and reflection ~= expected) or surge ~= (text:find("spinal surge", 1, true) ~= nil) then return nil end
        return model({ { kind = "shield", key = "skill:bone-shield:ward", amount = shield, duration = duration,
            healHealthScaling = true, powerScaling = false, reflectDirect = reflection and reflection / 100 or nil } }, 0)
    end
    if (family == "volendrung-charge" or family == "volendrung-vengeance" or family == "volendrung-rebuke") and not channeled then
        local charge = family == "volendrung-charge"
        local rebuke = family == "volendrung-rebuke"
        local hits = CombatCue.Definitions.Hits(description)
        if not hits or #hits ~= 1 or hits[1].damageType ~= "physical" or hits[1].amount <= 0
            or math.abs((cast or 0) - (charge and 0 or (rebuke and 0.57 or 0.7))) > 0.01
            or not text:find(charge and "spring across" or (rebuke and "in an arc" or "single target"), 1, true)
            or (rebuke and not text:find("stunning them", 1, true)) then return nil end
        local result = model({ direct(hits[1], { targetMode = rebuke and "area" or "single" }) }, cast)
        result.noWeave = true
        return result
    end
    if (family == "volendrung-cyclone" or family == "volendrung-sundering") and channeled then
        local cyclone = family == "volendrung-cyclone"
        local interval = number(text, "damage every%s+([%d%.]+)%s+seconds")
        local duration = number(text, "seconds for%s+([%d%.]+)%s+seconds")
        local hits = CombatCue.Definitions.Hits(description)
        if not hits or #hits ~= 1 or hits[1].damageType ~= "physical" or hits[1].amount <= 0
            or interval ~= (cyclone and 0.5 or 0.8) or duration ~= (cyclone and 7 or 3)
            or not cast or math.abs(cast - (cyclone and 7.5 or 3)) > 0.01
            or not text:find(cyclone and "living cyclone" or "into a structure", 1, true) then return nil end
        local pulse = { kind = "channel", amount = hits[1].amount, damageType = "physical",
            duration = duration, interval = interval, firstTick = interval, damageClass = "periodic",
            targetMode = cyclone and "area" or "single", statusEligible = cyclone, canCrit = cyclone }
        local result = model({ pulse }, cast)
        result.allowPartialChannel, result.noWeave, result.requiresStructure = true, true, not cyclone or nil
        return result
    end
    if family == "guard-bond" and not channeled and (cast or 0) == 0 then
        local transfer = number(text, "([%d%.]+)%% of the damage they take")
        local distance = number(text, "more than%s+([%d%.]+)%s+meters away")
        local mystic = id == 61536 or id == 63323 or id == 63329 or id == 63335
        local stalwart = id == 61529 or id == 63341 or id == 63346 or id == 63351
        if transfer ~= 30 or distance ~= 15 or not text:find("an allied player", 1, true)
            or mystic ~= (text:find("minor vitality", 1, true) ~= nil)
            or stalwart ~= (text:find("minor force", 1, true) ~= nil)
            or (mystic and number(text, "shield strength by%s+([%d%.]+)%%") ~= 6)
            or (stalwart and number(text, "critical damage by%s+([%d%.]+)%%") ~= 10) then return nil end
        local result = model({}, 0)
        result.guardBond = true
        return result
    end
    if family == "siege-shield" and not channeled and (cast or 0) == 0 then
        local reduction = number(text, "siege weapons by%s+([%d%.]+)%%")
        local siegeWeapon = id == 40229 or id == 46655 or id == 46658 or id == 46661
        local propelling = id == 40226 or id == 46664 or id == 46667 or id == 46670
        if reduction ~= 50 or not abilityDuration or abilityDuration < 17 or abilityDuration > 20
            or siegeWeapon ~= (text:find("protects you and your allies' siege weapons", 1, true) ~= nil)
            or propelling ~= (text:find("increases the range of abilities", 1, true) ~= nil) then return nil end
        local result = model({ { kind = "buff", key = "skill:siege-shield:field",
            duration = abilityDuration, siegeReduction = reduction / 100 } }, 0)
        result.siegeShield = true
        return result
    end
    if family == "apocryphal-gate" and not channeled and (cast or 0) == 0 then
        local base = id % 10000000
        local fleet, passage = base == 186211, base == 186220
        if not text:find("crossing the threshold allows you to teleport", 1, true)
            or not text:find("generates crux each time you teleport", 1, true)
            or passage ~= (text:find("activate the passage synergy", 1, true) ~= nil) then return nil end
        local effect = { kind = "utility", amount = 0 }
        if fleet then
            local duration = number(text, "major expedition for%s+([%d%.]+)%s+seconds")
            local speed = number(text, "movement speed by%s+([%d%.]+)%%")
            if not duration or duration < 4 or duration > 5 or speed ~= 30 then return nil end
            effect = CombatCue.Effects.NamedBuff("major expedition", duration)
        elseif text:find("major expedition", 1, true) then return nil end
        local result = model({ effect }, 0)
        result.portal, result.supportCrux = true, true
        result.mechanics = { { key = "name:crux", generate = 1, cap = 3, duration = 30 } }
        result.confidence = 0.2
        return result
    end
    if family == "mist-form" then
        local base = id % 10000000
        local elusive = base == 38963 or base == 41813 or base == 41814 or base == 41815
        local blood = base == 38965 or base == 41822 or base == 41823 or base == 41824
        local hits = CombatCue.Definitions.Hits(description)
        local projectiles = number(text, "next%s+([%d,]+)%s+projectiles")
        local guard = number(text, "no damage to you for%s+([%d%.]+)%s+second")
        local recast = number(text, "casting again within%s+([%d%.]+)%s+seconds")
        local increase = number(text, "costs%s+([%d%.]+)%% more magicka")
        local buff = number(text, "major expedition and major evasion for%s+([%d%.]+)%s+seconds")
        local duration = number(text, "blood of those around you for%s+([%d%.]+)%s+seconds")
        local interval = number(text, "damage every%s+([%d%.]+)%s+seconds")
        local heal = number(text, "healing you for%s+([%d%.]+)%% of the damage caused")
        if channeled or (cast or 0) ~= 0 or projectiles ~= 3 or guard ~= 1 or recast ~= 4 or increase ~= 33
            or not hits or (blood and (#hits ~= 1 or hits[1].damageType ~= "magic" or duration ~= 20 or interval ~= 2 or heal ~= 45))
            or (not blood and #hits ~= 0) or (elusive and (not buff or buff < 2 or buff > 4))
            or (not elusive and buff) then return nil end
        local effects = { { kind = "buff", key = "skill:mist:guard", duration = guard, mistProjectiles = projectiles } }
        if elusive then
            effects[#effects + 1] = CombatCue.Effects.NamedBuff("major expedition", buff)
            effects[#effects + 1] = CombatCue.Effects.NamedBuff("major evasion", buff)
        elseif blood then
            effects[#effects + 1] = { kind = "dot", key = "skill:mist:blood", target = true, targetMode = "area",
                amount = hits[1].amount, damageType = "magic", duration = duration, interval = interval,
                healFromDamage = heal / 100 }
        end
        local result = model(effects, 0)
        result.mistForm = true
        return result
    end
    if family == "mend-wounds" then
        local base = id % 10000000
        local spirit, symbiosis = base == 103747, base == 103755
        local light = number(text, "light attacks heal for%s+([%d,]+)")
        local heavy = number(text, "heavy attacks heal for%s+([%d,]+)")
        local interval = number(text, "every%s+([%d%.]+)%s+second")
        local resource = number(text, "restore%s+([%d,]+)%s+magicka")
        local resolve = number(text, "major resolve.-resistance by%s+([%d,]+)")
        local duration = number(text, "for%s+([%d%.]+)%s+seconds")
        local selfFraction = number(text, "heal yourself for%s+([%d%.]+)%%")
        if channeled or (cast or 0) ~= 0 or not text:find("replacing your light and heavy attacks", 1, true)
            or not text:find("successfully healing", 1, true) or not light or not heavy or interval ~= 1
            or resource ~= 1155 or (spirit and (resolve ~= 5948 or duration ~= 5))
            or (not spirit and resolve) or (symbiosis and selfFraction ~= 50)
            or (not symbiosis and selfFraction) then return nil end
        local result = model({}, 0)
        result.mendToggle = { light = light, heavy = heavy, interval = interval, resource = resource,
            spirit = spirit or nil, selfFraction = (selfFraction or 0) / 100 }
        return result
    end
    if family == "blood-frenzy" then
        local power = number(text, "weapon and spell damage by%s+([%d,]+)")
        local interval = number(text, "every%s+([%d%.]+)%s+seconds")
        local cap = number(text, "up to%s+(%d+)%s+times")
        local increment = number(text, "health cost of this ability increases by%s+([%d,]+)%s+per stack")
        local refund = number(text, "heal for%s+([%d%.]+)%% of the total health cost")
        local sated = id % 10000000 == 135841
        if channeled or (cast or 0) ~= 0 or not power or power < 50 or power > 100
            or interval ~= 2 or cap ~= 5 or increment ~= (sated and 300 or 360)
            or not text:find("cannot be healed by anyone but yourself", 1, true)
            or (sated and (not refund or refund < 30 or refund > 33)) or (not sated and refund) then return nil end
        local result = model({}, 0)
        result.frenzyToggle = { power = power, interval = interval, cap = cap, increment = increment,
            baseCost = 700, refund = (refund or 0) / 100 }
        return result
    end
    if family == "natures-grasp" then
        local hits = CombatCue.Definitions.Hits(description)
        local baseId = id % 10000000
        local burst = baseId == 85859 or baseId == 93935 or baseId == 93936 or baseId == 93937
        local embrace = baseId == 85858 or baseId == 93938 or baseId == 93939 or baseId == 93940
        local amount = number(text, "healing them for%s+([%d,]+)%s+health")
            or number(text, "healing you and them for%s+([%d,]+)%s+health")
            or number(text, "instantly healing them for%s+([%d,]+)%s+health")
        local duration = number(text, "health over%s+([%d%.]+)%s+seconds")
        local ultimate = number(text, "gain%s+(%d+)%s+ultimate") or number(text, "you gain%s+(%d+)%s+ultimate")
        if channeled or (cast or 0) ~= 0 or not amount or amount <= 0 or not hits or #hits ~= 0
            or (burst and (duration or ultimate ~= 10 or not text:find("under 60% health", 1, true)))
            or (not burst and (duration ~= 10 or ultimate ~= 3)) then return nil end
        local target = "skill:natures-grasp:target"
        local ally = { kind = burst and "heal" or "hot", amount = burst and amount or amount / 5,
            targetMode = "lowest", excludeSelf = true, groupLimit = 1, groupCoverage = 1,
            healTargetKey = target, healTargetDuration = 11, useHealTarget = true }
        local effects = { ally }
        if not burst then
            ally.key, ally.interval, ally.duration = "skill:natures-grasp:ally", 2, duration
            if embrace then effects[#effects + 1] = { kind = "hot", key = "skill:natures-grasp:self",
                amount = amount / 5, interval = 2, duration = duration, targetMode = "self" } end
            effects[#effects + 1] = { kind = "resource", pool = "ultimate", amount = ultimate, delay = duration,
                replaceKey = "skill:natures-grasp:completion", vinesCompletion = true }
        end
        local result = model(effects, 0)
        result.vinesAlly = { burst = burst }
        result.replacePending = { "skill:natures-grasp:completion" }
        result.confidence = 0.3
        return result
    end
    if family == "scion" then
        local bonus = number(text, "max health, magicka, and stamina are increased by%s+([%d,]+)")
        local leech = number(text, "heal for%s+([%d%.]+)%% of all damage you deal")
        local bats = id % 10000000 == 38932 or id % 10000000 == 41924
            or id % 10000000 == 41925 or id % 10000000 == 41926
        local duration = abilityDuration and abilityDuration > 0 and abilityDuration or 20
        local hits = CombatCue.Definitions.Hits(description)
        if channeled or (cast or 0) ~= 0 or bonus ~= 10000 or leech ~= 15 or duration ~= 20
            or not hits or (bats and (#hits ~= 1 or hits[1].damageType ~= "magic"))
            or (not bats and #hits ~= 0) or not text:find("instantly healing to full health", 1, true) then return nil end
        local effects = { { kind = "buff", key = "skill:scion:form", duration = duration,
            scion = { bonus = bonus, leech = leech / 100 } } }
        if bats then
            effects[#effects + 1] = { kind = "dot", key = "skill:scion:bats", target = true,
                targetMode = "area", amount = hits[1].amount, damageType = "magic", interval = 1, duration = duration }
        end
        local result = model(effects, 0)
        result.requiresScionInactive = true
        return result
    end
    if family == "undo" then
        local seconds = number(text, "position to what they were%s+([%d%.]+)%s+seconds ago")
        if channeled or (cast or 0) ~= 0 or seconds ~= 4
            or not text:find("resetting your health, magicka, stamina, and position", 1, true) then return nil end
        local result = model({}, 0)
        result.rewind = 4
        return result
    end
    local hits = CombatCue.Definitions.Hits(description)
    if not hits then return nil end
    if family == "vampiric-drain" and channeled and #hits == 1 then
        local vigor = id == 135905 or id == 20135905 or id == 30135905 or id == 40135905
        local exhilarate = id == 137259 or id == 20137259 or id == 30137259 or id == 40137259
        local heal = number(text, "healing you for%s+([%d%.]+)%% of your missing health")
        local stamina = number(text, "restoring%s+([%d%.]+)%% of your missing stamina")
        local ultimate = number(text, "generating%s+(%d+)%s+ultimate")
        local interval = number(text, "every%s+([%d%.]+)%s+second")
        local duration = number(text, "for%s+([%d%.]+)%s+seconds")
        local expectedStamina = ({ [135905] = 7, [20135905] = 8, [30135905] = 9, [40135905] = 10 })[id]
        local expectedUltimate = ({ [137259] = 2, [20137259] = 3, [30137259] = 4, [40137259] = 5 })[id]
        -- The live slot returns the base morph ID at every rank. Reference
        -- catalogue IDs can encode rank, so infer it from the live tooltip.
        if id == 135905 then
            expectedStamina = stamina and stamina >= 7 and stamina <= 10 and stamina % 1 == 0 and stamina or nil
        elseif id == 137259 then
            expectedUltimate = ultimate and ultimate >= 2 and ultimate <= 5 and ultimate % 1 == 0 and ultimate or nil
        end
        if (vigor and not expectedStamina) or (exhilarate and not expectedUltimate)
            or hits[1].damageType ~= "magic" or heal ~= 25 or interval ~= 1 or duration ~= 3 or cast ~= 3
            or not text:find("considered direct damage", 1, true)
            or (vigor and stamina ~= expectedStamina) or (not vigor and stamina)
            or (exhilarate and ultimate ~= expectedUltimate) or (not exhilarate and ultimate) then return nil end
        local channel = { kind = "channel", amount = hits[1].amount, damageType = "magic",
            duration = duration, interval = interval, damageClass = "direct", statusEligible = true,
            vampireDrain = { heal = heal / 100, stamina = stamina and stamina / 100 or nil, ultimate = ultimate } }
        local result = model({ channel }, duration)
        result.allowPartialChannel = true
        return result
    end
    if family == "eviscerate" and not channeled and #hits == 1 then
        local blood = id == 38949 or id == 41900 or id == 41901 or id == 41902
        local arterial = id == 38956 or id == 41879 or id == 41880 or id == 41881
        local bonus = number(text, "up to%s+([%d%.]+)%% more damage based on your missing health")
        local expected = ({ [38949] = 60, [41900] = 65, [41901] = 70, [41902] = 75 })[id] or 33
        local threshold = number(text, "under%s+([%d%.]+)%% health")
        local lockout = number(text, "healed by allies for%s+([%d%.]+)%s+seconds")
        if hits[1].damageType ~= "magic" or bonus ~= expected or not text:find("applying the hemorrhaging status effect", 1, true)
            or (arterial and (threshold ~= 50 or not text:find("always be a critical strike", 1, true)))
            or (not arterial and threshold) or (blood and lockout ~= 3) or (not blood and lockout) then return nil end
        return model({ direct(hits[1], { targetMode = "single", missingHealthDamageBonus = bonus / 100,
            playerCritThreshold = arterial and threshold / 100 or nil, statusDamageType = "bleed", statusBaseChance = 1 }) }, cast)
    end
    if family == "defensive-posture" and not channeled and #hits == 0 then
        local absorb = id == 38317 or id == 41370 or id == 41375 or id == 41380
        local stance = id == 38312 or id == 41352 or id == 41355 or id == 41358
        local shield = number(text, "damage shield that absorbs up to%s+([%d,]+)%s+damage")
        local duration = number(text, "damage for%s+([%d%.]+)%s+seconds")
        local heal = number(text, "healed for%s+([%d,]+)%s+health")
        if not shield or shield <= 0 or duration ~= 6 or not text:find("scales off your max health", 1, true)
            or (absorb and (not heal or heal <= 0 or not text:find("next time a harmful direct damage projectile hits you", 1, true)))
            or (not absorb and (heal or not text:find("reflect the next harmful direct damage projectile", 1, true)))
            or (stance and not text:find("while slotted and you have a shield equipped", 1, true)) then return nil end
        local ward = { kind = "shield", key = "skill:defensive-posture:shield", amount = shield, duration = duration,
            healHealthScaling = true }
        if absorb then ward.projectileHeal = { kind = "heal", amount = heal, healHealthScaling = true, powerScaling = false } end
        return model({ ward }, cast)
    end
    if family == "steadfast-ward" and not channeled and #hits == 0 then
        local ally = id == 40130 or id == 41294 or id == 41298 or id == 41302
        local healing = id == 40126 or id == 41312 or id == 41316 or id == 41320
        local shield = number(text, "damage shield that absorbs%s+([%d,]+)%s+damage")
        local duration = number(text, "damage for%s+([%d%.]+)%s+seconds")
        local bonus = number(text, "strength is increased by up to%s+([%d%.]+)%%")
        local tick = number(text, "healed for%s+([%d%.]+)%% of the shield")
        if not shield or shield <= 0 or bonus ~= 100 or (duration or abilityDuration) ~= 6
            or (ally and not text:find("you and the lowest health ally", 1, true))
            or (not ally and not text:find("you or the lowest health ally", 1, true))
            or (healing and (tick ~= 33 or not text:find("remaining strength every second", 1, true)))
            or (not healing and tick) then return nil end
        local ward = { kind = "shield", key = "skill:steadfast:ward", amount = shield, duration = 6,
            missingHealthShieldBonus = bonus and bonus / 100 or nil, barScaling = true,
            tidalFraction = tick and tick / 100 or nil }
        local result = model({ ward }, cast)
        result.wardSmartTarget = not ally
        return result
    end
    if family == "power-bash" and not channeled then
        local reverb = id == 38455 or id == 41438 or id == 41443 or id == 41448
        local slam = id == 38452 or id == 41453 or id == 41456 or id == 41459
        local stun = number(text, "stunning them for%s+([%d%.]+)%s+seconds")
        local duration = number(text, "power slam cast within%s+([%d%.]+)%s+seconds")
        local discount = number(text, "seconds by%s+([%d%.]+)%%")
        local expectedDiscount = ({ [38452] = 47, [41453] = 48, [41456] = 49, [41459] = 50 })[id]
        local expectedStun = ({ [38455] = 2, [41438] = 2.3, [41443] = 2.7, [41448] = 3 })[id]
        if hits[1].damageType ~= "physical" or #hits ~= (reverb and 2 or 1)
            or not text:find("damage is considered bash damage", 1, true)
            or not text:find("interrupts the enemy if they are casting", 1, true)
            or (reverb and (stun ~= expectedStun or hits[2].damageType ~= "physical"
                or not text:find("after the stun ends", 1, true)))
            or (not reverb and stun)
            or (slam and (duration ~= 10 or discount ~= expectedDiscount
                or not text:find("while slotted, blocking any attack grants you resentment", 1, true)))
            or (not slam and (duration or discount)) then return nil end
        local effects = { direct(hits[1], { targetMode = "single", bashDamage = true }) }
        local result = model(effects, cast)
        if reverb then
            local key = "skill:reverberating-bash:hit"
            effects[2] = direct(hits[2], { targetMode = "single", delay = stun, replaceKey = key })
            result.bashStun, result.replacePending = stun, { key }
        end
        if slam then result.powerSlam = { reduction = discount / 100 } end
        return result
    end
    if family == "low-slash" and not channeled and #hits == 1 then
        local deep = id == 38268 or id == 41397 or id == 41398 or id == 41403
        local heroic = id == 38264 or id == 41406 or id == 41410 or id == 41414
        local maim = number(text, "minor maim.-for%s+([%d%.]+)%s+seconds")
        local reduction = number(text, "damage done by%s+([%d%.]+)%%")
        local snare = number(text, "movement speed reduced by%s+([%d%.]+)%%")
        local snareTime = number(text, "movement speed reduced by.-for%s+([%d%.]+)%s+seconds")
        local hero = number(text, "ultimate every%s+([%d%.]+)%s+seconds")
        local heroTime = number(text, "minor heroism.-for%s+([%d%.]+)%s+seconds")
        if hits[1].damageType ~= "physical" or maim ~= 15 or reduction ~= 5
            or (deep and (snare ~= 30 or snareTime ~= 4 or not text:find("other nearby enemies", 1, true)))
            or (not deep and snare) or (heroic and (hero ~= 1.5 or heroTime ~= 15 or not text:find("1 ultimate", 1, true)))
            or (not heroic and (hero or heroTime)) then return nil end
        local hit = direct(hits[1], { targetMode = deep and "area" or "single",
            onHitDebuff = { name = "minor maim", duration = maim } })
        local effects = { hit }
        if heroic then effects[2] = CombatCue.Definitions.Heroism("minor heroism", heroTime) end
        return model(effects, cast)
    end
    if family == "imbue-weapon" and not channeled and #hits == 1 then
        local elemental = id == 103571 or id == 20103571 or id == 30103571 or id == 40103571
        local crushing = id == 103623 or id == 20103623 or id == 30103623 or id == 40103623
        local duration = number(text, "within%s+([%d%.]+)%s+seconds")
        local bonus = number(text, "weapon attacks by%s+([%d%.]+)%%")
        local bonusDuration = number(text, "weapon attacks by.-for%s+([%d%.]+)%s+seconds")
        local breach = number(text, "resistance by%s+([%d,]+)")
        if duration ~= 6 or bonusDuration ~= 6 or bonus ~= (crushing and 8 or 5)
            or hits[1].damageType ~= (elemental and "magic" or "physical")
            or (crushing and (breach ~= 5948 or not text:find("major breach", 1, true)))
            or (elemental and not text:find("burning, concussion, or chill", 1, true))
            or (not crushing and breach) then return nil end
        return model({ { kind = "buff", key = "skill:imbue:weapon-bonus", duration = duration,
                weaponAttackBonus = bonus / 100, projectOnly = true },
            { kind = "buff", key = "skill:imbue:charge", duration = duration, projectOnly = true,
                weaponProc = { probability = 1, amount = hits[1].amount, damageType = hits[1].damageType,
                    elemental = elemental, breach = crushing and breach or nil } } }, cast)
    end
    if family == "accelerate" and not channeled and #hits == 0 then
        local charged = id == 103706 or id == 20103706 or id == 30103706 or id == 40103706
        local expedition = number(text, "major expedition for%s+([%d%.]+)%s+seconds")
        local force = number(text, "minor force for%s+([%d%.]+)%s+seconds")
        local minutes = number(text, "minor force for%s+([%d%.]+)%s+minute")
        if minutes then force = minutes * 60 end
        if expedition ~= (charged and 12 or 4) or force ~= (charged and 60 or 20)
            or number(text, "movement speed by%s+([%d%.]+)%%") ~= 30
            or number(text, "critical damage by%s+([%d%.]+)%%") ~= 10
            or (charged and math.abs((cast or 0) - 1.3) > 0.01) then return nil end
        return model({ CombatCue.Effects.NamedBuff("major expedition", expedition),
            CombatCue.Effects.NamedBuff("minor force", force) }, cast)
    end
    if family == "silver-leash" and not channeled and #hits == 1 then
        local taunt = number(text, "taunting them for%s+([%d%.]+)%s+seconds")
        local snare = number(text, "movement speed by%s+([%d%.]+)%%")
        local duration = number(text, "movement speed by.-for%s+([%d%.]+)%s+seconds")
        if hits[1].damageType ~= "physical" or taunt ~= 15 or snare ~= 30 or duration ~= 4
            or not text:find("if they are not already taunted", 1, true) then return nil end
        return model({ direct(hits[1], { targetMode = "single" }),
            { kind = "taunt", key = "taunt", trackName = "taunt", duration = taunt,
                target = true, preserveTaunt = true } }, cast)
    end
    if family == "evil-hunter" and not channeled and #hits == 0 then
        local bonus = number(text, "stamina costing fighters guild abilities by%s+([%d%.]+)%%")
        local duration = number(text, "fighters guild abilities by.-for%s+([%d%.]+)%s+seconds")
        local expected = ({ [40194] = 22, [42614] = 23, [42619] = 24, [42624] = 25 })[id]
        if id == 40194 and bonus and bonus >= 22 and bonus <= 25 and bonus % 1 == 0 then expected = bonus end
        if bonus ~= expected or duration ~= 20 or not P.GuildSlotRule(id, description) then return nil end
        return model({ { kind = "buff", key = "skill:evil-hunter:damage", trackName = "evil hunter",
            duration = duration, fightersStaminaBonus = bonus / 100 } }, cast)
    end
    if family == "silver-bolts" and not channeled and #hits == 1 then
        local shards = id == 40300 or id == 42659 or id == 42665 or id == 42671
        local reduction = number(text, "([%d%.]+)%% less damage")
        local expected = ({ [40300] = 25, [42659] = 24, [42665] = 23, [42671] = 22 })[id]
        if hits[1].damageType ~= "physical" or (shards and reduction ~= expected)
            or (not shards and reduction) then return nil end
        local hit = direct(hits[1], { targetMode = shards and "area" or "single" })
        if shards then hit.secondaryAmount = hit.amount * (1 - reduction / 100) end
        return model({ hit }, cast)
    end
    if family == "protection-circle" and not channeled and #hits == 0 then
        local ring = id == 40169 or id == 42536 or id == 42542 or id == 42548
        local evil = id == 40181 or id == 42515 or id == 42522 or id == 42529
        local duration = number(text, "rune of protection for%s+([%d%.]+)%s+seconds")
        local protection = number(text, "damage taken by%s+([%d%.]+)%%")
        local endurance = number(text, "stamina recovery by%s+([%d%.]+)%%")
        local heal = number(text, "healed for%s+([%d,]+)%s+health every")
        local interval = number(text, "health every%s+([%d%.]+)%s+second")
        local fear = number(text, "feared for%s+([%d%.]+)%s+seconds")
        local expectedDuration = ({ [35737] = 17, [42501] = 18, [42505] = 19 })[id] or (ring and 10 or 20)
        local expectedFear = ({ [40181] = 2, [42515] = 2.7, [42522] = 3.3, [42529] = 4 })[id]
        if duration ~= expectedDuration or protection ~= 5 or endurance ~= 15
            or not text:find("minor protection", 1, true) or not text:find("minor endurance", 1, true)
            or (ring and (not heal or heal <= 0 or heal > 10000 or interval ~= 1))
            or (not ring and (heal or interval)) or (evil and fear ~= expectedFear) or (not evil and fear) then return nil end
        local effects = { CombatCue.Effects.NamedBuff("minor protection", duration),
            CombatCue.Effects.NamedBuff("minor endurance", duration) }
        if ring then effects[#effects + 1] = { kind = "hot", key = "skill:circle:heal",
            amount = heal, interval = interval, duration = duration } end
        return model(effects, cast)
    end
    if family == "meditate" then
        local heal = number(text, "healing for%s+([%d,]+)%s+health")
        local resource = number(text, "restoring%s+([%d,]+)%s+magicka and stamina")
        local interval = number(text, "every%s+([%d%.]+)%s+second")
        local ramp = number(text, "health restored by%s+([%d%.]+)%%")
        local cap = number(text, "maximum of%s+([%d%.]+)%%")
        local introspection = id == 103665 or id == 20103665 or id == 30103665 or id == 40103665
        if not heal or heal <= 0 or not resource or resource <= 0 or interval ~= 1
            or not text:find("toggle this ability off", 1, true)
            or (introspection and (ramp ~= 10 or cap ~= 50)) or (not introspection and (ramp or cap)) then return nil end
        local pulse = { kind = "channel", channelHealing = true, targetMode = "self", amount = heal,
            interval = 1, duration = 3, channelResources = { magicka = resource, stamina = resource }, barScaling = true }
        if ramp then pulse.rampPercent, pulse.linearRampMax = ramp / 100, cap / 100 end
        local result = model({ pulse }, 3)
        result.allowPartialChannel, result.meditationToggle = true, true
        return result
    end
    if family == "soul-strike" and channeled then
        local assault = id == 40420 or id == 43095 or id == 43097 or id == 43099
        local shatter = id == 40414 or id == 43101 or id == 43105 or id == 43109
        local duration = number(text, "damage over%s+([%d%.]+)%s+seconds")
        if duration ~= (assault and 6 or 5) or cast ~= duration or #hits ~= (shatter and 2 or 1)
            or hits[1].damageType ~= "magic" or hits[1].amount <= 0
            or not text:find("considered direct damage", 1, true)
            or not text:find("immunity to all disabling effects", 1, true)
            or (shatter and (hits[2].damageType ~= "magic" or not text:find("upon completion", 1, true))) then return nil end
        local ticks = duration + 1
        local effects = { { kind = "channel", amount = hits[1].amount / ticks, damageType = "magic",
            duration = duration, interval = 1, firstTick = 0, damageClass = "direct",
            targetMode = "single", statusEligible = true } }
        if shatter then effects[2] = direct(hits[2], { targetMode = "area" }) end
        local result = model(effects, duration)
        result.allowPartialChannel = true
        return result
    end
    if impulseAfterburn[family] and not channeled then
        local mangle = family == "pulsar" and number(text, "minor mangle.-by%s+([%d%.]+)%%") or nil
        if not hits[1] or hits[1].amount <= 0 or (family == "pulsar" and mangle ~= 10)
            or not text:find("release a surge", 1, true) then return nil end
        local hit = direct(hits[1], { targetMode = "area" })
        local effects = { hit }
        if hit.damageType == "fire" then
            local bonus = number(text, "up to%s+([%d%.]+)%% more damage")
            local threshold = number(text, "less than%s+([%d%.]+)%% health")
            if #hits ~= 2 or hits[2].damageType ~= "fire" or bonus ~= 300 or threshold ~= 50
                or not text:find("burning enemies", 1, true) then return nil end
            effects[2] = { kind = "direct", amount = hits[2].amount, damageType = "fire", targetMode = "single",
                requiresStatus = "fire", execute = { threshold = 0.5, maxMultiplier = 4 } }
        elseif hit.damageType == "cold" then
            if #hits ~= 1 or number(text, "minor protection.-for%s+([%d%.]+)%s+seconds") ~= 6 then return nil end
            effects[2] = CombatCue.Effects.NamedBuff("minor protection", 6)
        elseif hit.damageType == "shock" then
            if #hits ~= 1 or number(text, "increased by%s+([%d%.]+)%% for each enemy") ~= 5
                or not text:find("up to 6 times", 1, true) then return nil end
            hit.targetCountBonus, hit.targetCountBonusCap = 0.05, 6
        elseif hit.damageType ~= "magic" or #hits ~= 1 or not text:find("afterburn", 1, true)
            or not text:find("number of enemies hit", 1, true) then return nil end
        local result = model(effects, cast)
        result.needsBurning = hit.damageType == "fire" or nil
        return result
    end
    if family == "ballista" and not channeled and #hits == 1 then
        local duration = number(text, "damage over%s+([%d%.]+)%s+seconds")
        if hits[1].damageType ~= "physical" or duration ~= 5 or abilityDuration ~= 5
            or not text:find("turret", 1, true) then return nil end
        return model({ { kind = "dot", key = "skill:ballista:arrows", target = true, targetMode = "single",
            amount = hits[1].amount / duration, damageType = "physical", duration = duration,
            interval = 1, damageClass = "direct" } }, cast)
    end
    if family == "scatter-shot" and not channeled and #hits == 1 then
        local draining = id == 38669 or id == 40873 or id == 40878 or id == 40883
        local heal = number(text, "if the enemy is hit, you heal for%s+([%d,]+)")
        if hits[1].damageType ~= "physical" or draining ~= (heal ~= nil)
            or (draining and (heal <= 0 or not text:find("movement speed", 1, true)))
            or (not draining and not text:find("knocking them back", 1, true)) then return nil end
        return model({ direct(hits[1], { targetMode = "single", healFlatOnHit = heal, healOnHitBarScaling = draining or nil }) }, cast)
    end
    if family == "elemental-rage" and not channeled and #hits == 1 then
        local delay = number(text, "builds.-([%d%.]+)%s+seconds")
        local interval = number(text, "damage every%s+([%d%.]+)%s+second")
        local duration = number(text, "second[s]? for%s+([%d%.]+)%s+seconds")
        if delay ~= 2 or interval ~= 1 or duration ~= 7 or hits[1].amount <= 0 then return nil end
        local extra = number(text, "lasts%s+([%d%.]+)%s+seconds longer")
        local fiery = number(text, "fiery rage increases the damage by%s+([%d%.]+)%%")
        if (extra and (extra ~= 2 or hits[1].damageType ~= "shock"))
            or (fiery and (fiery ~= 15 or hits[1].damageType ~= "magic")) then return nil end
        if abilityDuration ~= duration + (extra or 0) then return nil end
        local basic = id == 83619 or id == 86481 or id == 86483 or id == 86485
            or id == 83642 or id == 86530 or id == 86532 or id == 86534
        local eye = id == 83642 or id == 86530 or id == 86532 or id == 86534
        if basic and (extra or fiery or eye ~= (text:find("above you", 1, true) ~= nil)) then return nil end
        local actualDuration = duration + delay + (extra or 0)
        local storm = { kind = "dot", key = "skill:elemental-rage:storm", target = true, targetMode = "area",
            amount = hits[1].amount, damageType = hits[1].damageType, interval = interval,
            firstTick = delay + interval, duration = actualDuration, elementalRageMorph = not basic }
        return model({ storm }, cast)
    end
    if family == "destructive-clench" and not channeled then
        local hit = hits[1]
        if not hit or hit.amount <= 0 or not text:find("status effect", 1, true) then return nil end
        local effects = { direct(hit, { targetMode = "single", statusBaseChance = 1 }) }
        if hit.damageType == "magic" then
            if #hits ~= 1 or not text:find("shock clench converts", 1, true)
                or not text:find("frost clench deals", 1, true) then return nil end
        elseif hit.damageType == "shock" then
            if #hits ~= 2 or hits[2].damageType ~= "shock" or not text:find("all enemies near", 1, true) then return nil end
            effects[2] = direct(hits[2], { targetMode = "area" })
        elseif hit.damageType == "cold" then
            local taunt = number(text, "taunt.-for%s+([%d%.]+)%s+seconds")
            local maim = number(text, "major maim for%s+([%d%.]+)%s+seconds")
            local reduction = number(text, "damage done by%s+([%d%.]+)%%")
            if #hits ~= 1 or taunt ~= 15 or not maim or maim < 2 or maim > 5 or reduction ~= 10 then return nil end
            effects[2] = { kind = "taunt", key = "taunt", trackName = "taunt", duration = taunt, target = true }
            effects[3] = CombatCue.Effects.NamedDebuff("major maim", maim)
        elseif hit.damageType ~= "fire" or #hits ~= 1 or not text:find("knocked back", 1, true) then return nil end
        return model(effects, cast)
    end
    if (family == "destructive-touch" or family == "destructive-reach") and not channeled then
        local duration = number(text, "over%s+([%d%.]+)%s+seconds")
        if #hits ~= 2 or hits[1].damageType ~= hits[2].damageType or duration ~= 20 or abilityDuration ~= 20
            or not text:find("initial hit", 1, true) or not text:find("status effect", 1, true)
            or hits[1].amount <= 0 or hits[2].amount <= 0 then return nil end
        local key = "skill:destructive-touch:dot"
        local hit = direct(hits[1], { targetMode = "single", statusBaseChance = 1 })
        local dot = { kind = "dot", key = key, target = true, targetMode = "single",
            amount = hits[2].amount / 10, damageType = hits[2].damageType, interval = 2, duration = duration, preserveTick = true }
        local result = model({ hit, dot }, cast)
        result.replaceEffects = { key }
        return result
    end
    if family == "berserker-strike" and not channeled and #hits == 1 then
        local duration = number(text, "resistance equal to the amount ignored from the initial target for%s+([%d%.]+)%s+seconds")
        local rage = id == 83238 or id == 86287 or id == 86291 or id == 86295
        if hits[1].damageType ~= "physical" or duration ~= 12 or not text:find("ignores the target", 1, true)
            or rage ~= (text:find("immune to all disabling", 1, true) ~= nil) then return nil end
        return model({ direct(hits[1], { targetMode = "area", ignoreArmor = true, berserkerDuration = duration }) }, cast)
    end
    if family == "onslaught" and not channeled and #hits == 1 then
        local percent = number(text, "direct damage attacks equal to%s+([%d%.]+)%%")
        local critical = number(text, "gain%s+([%d%.]+)%% critical chance")
        local duration = number(text, "critical chance for%s+([%d%.]+)%s+seconds")
        if hits[1].damageType ~= "physical" or not percent or percent < 85 or percent > 100 or percent % 5 ~= 0
            or critical ~= 100 or duration ~= 8 or not text:find("ignores the target's resistance", 1, true)
            or not text:find("if battle spirit is inactive", 1, true) then return nil end
        return model({ direct(hits[1], { targetMode = "area", ignoreArmor = true,
            onslaughtPercent = percent / 100, onslaughtDuration = duration }) }, cast)
    end
    if family == "panacea" and not channeled and #hits == 0 then
        local heal = number(text, "ally for%s+([%d,]+)%s+health every")
        local interval = number(text, "health every%s+([%d%.]+)%s+second")
        local duration = number(text, "second for%s+([%d%.]+)%s+seconds")
        local champion = id == 85132 or id == 86467 or id == 86471 or id == 86475
        local life = id == 83850 or id == 86428 or id == 86441 or id == 86454
        local force = number(text, "major force for%s+([%d%.]+)%s+seconds")
        local critical = number(text, "critical damage by%s+([%d%.]+)%%")
        if not heal or heal <= 0 or interval ~= 1 or duration ~= 5 or abilityDuration ~= 5
            or (champion and (not force or force < 5 or force > 8 or critical ~= 20))
            or (not champion and (force or critical))
            or (life ~= (text:find("automatically cast regeneration, blessing of protection, and steadfast ward", 1, true) ~= nil)) then return nil end
        local effect = { kind = "hot", key = "skill:panacea:heal", amount = heal, interval = interval,
            duration = duration, targetMode = "lowest", groupLimit = 1 }
        if champion then effect.onHealBuffs = { { name = "major force", duration = force } } end
        local result = model({ effect }, cast)
        result.lifeGiver = life or nil
        return result
    end
    if family == "shield-charge" and not channeled and #hits == 1 then
        local block = number(text, "automatically block all attacks at no cost for%s+([%d%.]+)%s+seconds")
        local stun = number(text, "stunning them for%s+([%d%.]+)%s+seconds")
        if hits[1].damageType ~= "physical" or block ~= 0.5 or not stun or stun < 3 or stun > 4
            or not text:find("after activating", 1, true) then return nil end
        local assault = id == 38401 or id == 41518 or id == 41522 or id == 41526
        local shield = number(text, "damage shield that absorbs%s+([%d,]+)%s+damage")
        local duration = number(text, "damage for%s+([%d%.]+)%s+seconds")
        if assault ~= (shield ~= nil) or (assault and (shield <= 0 or duration ~= 6
            or not text:find("when this ends", 1, true) or not text:find("scales off your max health", 1, true))) then return nil end
        local effects = { direct(hits[1], { targetMode = "single" }),
            { kind = "buff", key = "skill:shield-charge:block", duration = block, autoBlock = true } }
        if assault then effects[#effects + 1] = { kind = "shield", key = "skill:shield-charge:ward",
            amount = shield, duration = duration, delay = block, healHealthScaling = true, powerScaling = false } end
        return model(effects, cast)
    end
    if family == "shield-wall" and not channeled and #hits == 0 then
        local block = number(text, "automatically block all attacks at no cost.-for%s+([%d%.]+)%s+seconds")
        local spell = id == 83292 or id == 86325 or id == 86329 or id == 86333
        local discipline = id == 83310 or id == 86337 or id == 86341 or id == 86345
        if not block or not abilityDuration or math.abs(block - abilityDuration) > 0.05
            or block < 5 or block > 8 or (spell ~= (text:find("reflect all projectiles", 1, true) ~= nil))
            or (discipline ~= (text:find("one hand and shield non%-ultimate abilities cost nothing") ~= nil)) then return nil end
        local effect = { kind = "buff", key = "skill:shield-wall:block", duration = abilityDuration, autoBlock = true }
        if spell then effect.reflectProjectiles = true end
        if discipline then effect.costOneHandShield, effect.costReduction = true, 1 end
        return model({ effect }, cast)
    end
    if family == "tangling-webs" and not channeled then
        local slow = number(text, "movement speed of enemies in the area by%s+([%d%.]+)%%")
        local delay = number(text, "after%s+([%d%.]+)%s+seconds the webs explode")
        if #hits < 2 or hits[1].damageType ~= "physical" or hits[2].damageType ~= "poison"
            or slow ~= 50 or delay ~= 10 or abilityDuration ~= 10
            or not text:find("synergy", 1, true) then return nil end
        local key = "skill:tangling-webs:explosion"
        local result = model({ direct(hits[1], { targetMode = "area" }),
            direct(hits[2], { targetMode = "area", delay = delay, replaceKey = key }) }, cast)
        result.webExplosion, result.replacePending = true, { key }
        return result
    end
    if family == "blood-altar" and not channeled and #hits == 0 then
        local healing = number(text, "healing you and your allies for%s+([%d,]+)%s+health every")
        local interval = number(text, "health every%s+([%d%.]+)%s+second")
        local synergy = number(text, "healing for%s+([%d%.]+)%% of their max health")
        local sanguine = id == 41967 or id == 43256 or id == 43261 or id == 43266
        local overflowing = id == 41958 or id == 43271 or id == 43277 or id == 43287
        local minimum, maximum = sanguine and 34 or (overflowing and 30 or 27), sanguine and 40 or 30
        if healing ~= 600 or interval ~= 1 or synergy ~= (overflowing and 65 or 40)
            or not text:find("minor lifesteal to enemies in the area", 1, true)
            or not abilityDuration or abilityDuration < minimum or abilityDuration > maximum then return nil end
        local effect = CombatCue.Effects.NamedDebuff("minor lifesteal", abilityDuration)
        effect.key, effect.targetMode = "skill:blood-altar:lifesteal", "area"
        return model({ effect }, cast)
    end
    if family == "force-siphon" and not channeled then
        local duration = number(text, "minor lifesteal to an enemy for%s+([%d%.]+)%s+seconds")
        local healing = number(text, "healing you and your allies for%s+([%d,]+)%s+health every")
        local spirit = id == 40109 or id == 41211 or id == 41220 or id == 41225
        local quick = id == 40116 or id == 41230 or id == 41234 or id == 41239
        local magicka = number(text, "restore%s+([%d,]+)%s+magicka every")
        local expedition = number(text, "minor expedition, which increases their movement speed by%s+([%d%.]+)%%")
        local expeditionTime = number(text, "movement speed by.-for%s+([%d%.]+)%s+seconds")
        if not duration or duration < 18 or duration > 30 or healing ~= 600
            or (spirit and magicka ~= 168) or (not spirit and magicka)
            or (quick and (expedition ~= 15 or expeditionTime ~= 4)) or (not quick and expedition) then return nil end
        local effects = { CombatCue.Effects.NamedDebuff("minor lifesteal", duration) }
        if spirit then effects[#effects + 1] = CombatCue.Effects.NamedDebuff("minor magickasteal", duration) end
        if quick then effects[#effects + 1] = { kind = "debuff", key = "skill:quick-siphon:trigger",
            trackName = "quick siphon", target = true, duration = duration,
            onTargetHitBuff = { name = "minor expedition", duration = expeditionTime } } end
        return model(effects, cast)
    end
    if family == "regeneration" and not channeled then
        local amount, duration = text:match("for%s+([%d,]+)%s+health over%s+([%d%.]+)%s+seconds")
        if not amount then amount, duration = text:match("for%s+([%d,]+)%s+over%s+([%d%.]+)%s+seconds") end
        amount, duration = amount and tonumber((amount:gsub(",", ""))), tonumber(duration)
        local rapid = id == 40076 or id == 41272 or id == 41274 or id == 41276
        local radiating = id == 40079 or id == 41278 or id == 41283 or id == 41288
        local bonus = number(text, "healing increases by up to%s+([%d%.]+)%%")
        if not amount or amount <= 0 or duration ~= (rapid and 5 or 10)
            or (rapid and bonus ~= 50) or (not rapid and bonus) then return nil end
        -- The initial tick and cadence are estimates. The chosen recipients persist.
        local interval = rapid and 1 or 2
        local perTick = amount / (duration / interval + 1)
        local function tick(kind)
            return { kind = kind, amount = perTick, targetMode = "lowest", groupLimit = radiating and 3 or 1,
                groupCoverage = 1, healTargetKey = "skill:regeneration:targets", healTargetDuration = duration + 1,
                healTargetSet = true, missingHealthHealBonus = bonus and bonus / 100 or nil }
        end
        local initial, hot = tick("heal"), tick("hot")
        hot.key, hot.interval, hot.duration, hot.useHealTarget = "skill:regeneration:hot", interval, duration, true
        return model({ initial, hot }, cast)
    end
    if family == "grand-healing" and not channeled then
        local amount, duration = text:match("target area for%s+([%d,]+)%s+health over%s+([%d%.]+)%s+seconds")
        amount, duration = amount and tonumber((amount:gsub(",", ""))), tonumber(duration)
        local illustrious = id == 40058 or id == 41251 or id == 41253 or id == 41255
        local springs = id == 40060 or id == 41257 or id == 41261 or id == 41265
        local recovery = number(text, "magicka recovery by%s+([%d,]+)")
        local illustriousDuration = ({ [40058] = 12, [41251] = 13, [41253] = 14, [41255] = 15 })[id]
        local springRecovery = ({ [40060] = 12, [41257] = 13, [41261] = 14, [41265] = 15 })[id]
        if not amount or amount <= 0 or duration ~= (illustrious and illustriousDuration or 10)
            or (springs and recovery ~= springRecovery) or (not springs and recovery) then return nil end
        -- Tick cadence, area occupancy and group coverage are estimates.
        return model({ { kind = "hot", key = "skill:grand-healing:hot", amount = amount / duration,
            interval = 1, firstTick = 1, duration = duration, targetMode = "group", selfHeal = true,
            groupLimit = 11, groupCoverage = 0.65 } }, cast)
    end
    if family == "restoration-blessing" and not channeled then
        local amount = number(text, "in front of you for%s+([%d,]+)%s+health")
        local armor = number(text, "resistance by%s+([%d,]+)%s+for")
        local duration = number(text, "resistance by.-for%s+([%d%.]+)%s+seconds")
        local prayer = id == 40094 or id == 41175 or id == 41182 or id == 41189
        local restoration = id == 40103 or id == 41157 or id == 41163 or id == 41169
        local berserk = number(text, "damage done by%s+([%d%.]+)%%")
        if not amount or amount <= 0 or armor ~= 2974 or duration ~= (restoration and 20 or 10)
            or (prayer and berserk ~= 5) or (not prayer and berserk) then return nil end
        local effects = { { kind = "heal", amount = amount, targetMode = "group", selfHeal = true,
            groupLimit = 5, groupCoverage = 0.65 }, CombatCue.Effects.NamedBuff("minor resolve", duration) }
        if prayer then effects[#effects + 1] = CombatCue.Effects.NamedBuff("minor berserk", duration) end
        return model(effects, cast)
    end
    if family == "purge" and not channeled then
        local count = number(text, "removing up to%s+(%d+)%s+negative effects")
            or number(text, "cleanse yourself and your group, removing%s+(%d+)%s+negative effects")
        local heal = number(text, "target is healed for%s+([%d%.]+)%% of their max health")
        local healingMorph = id == 40234 or id == 46638 or id == 46641 or id == 46644
        if count ~= 3 or (healingMorph and (not heal or heal < 2 or heal > 5))
            or (not healingMorph and heal) then return nil end
        local result = model({}, cast)
        result.cleanse = count
        if heal then result.cleanseHeal = heal / 100 end
        return result
    end
    if family == "war-horn" and not channeled then
        local percent = number(text, "max magicka and max stamina by%s+([%d%.]+)%%")
        local duration = number(text, "max stamina by.-for%s+([%d%.]+)%s+seconds")
        local force = number(text, "increasing your critical damage by%s+([%d%.]+)%%")
        local resistance = number(text, "([%d,]+)%s+critical resistance")
        local morphForce = id == 40223 or id == 46531 or id == 46534 or id == 46537
        local morphSturdy = id == 40220 or id == 46540 or id == 46543 or id == 46546
        local extraTime = number(text, "critical damage by.-for%s+([%d%.]+)%s+seconds")
            or number(text, "critical resistance for%s+([%d%.]+)%s+seconds")
        if percent ~= 10 or not duration or duration < 27 or duration > 30 or (morphForce and (force ~= 20 or not extraTime))
            or (morphSturdy and (resistance ~= 1320 or not extraTime))
            or (not morphForce and force) or (not morphSturdy and resistance) then return nil end
        local effects = { { kind = "buff", key = "name:war horn", trackName = "war horn",
            duration = duration, maxResourceBonus = percent / 100 } }
        if morphForce then effects[#effects + 1] = CombatCue.Effects.NamedBuff("major force", extraTime) end
        if morphSturdy then effects[#effects + 1] = { kind = "buff", key = "skill:sturdy-horn:resistance",
            trackName = "sturdy horn", duration = extraTime, critResistanceBonus = resistance } end
        return model(effects, cast)
    end
    if family == "barrier" and not channeled then
        local amount = number(text, "wards that each absorb up to%s+([%d,]+)%s+damage")
        local duration = number(text, "damage for%s+([%d%.]+)%s+seconds")
        local healing = number(text, "heal you and your group members for%s+([%d,]+)%s+health")
        local healTime = number(text, "health over%s+([%d%.]+)%s+seconds")
        local restore = number(text, "you restore%s+([%d,]+)%s+magicka")
        local reviving = id >= 40237 and id <= 46614 and (id == 40237 or id == 46610 or id == 46612 or id == 46614)
        local replenishing = id == 40239 or id == 46616 or id == 46619 or id == 46622
        -- The morph tooltip omits the inherited 30-second ward duration.
        if replenishing and not duration then duration = 30 end
        if not amount or amount <= 0 or duration ~= 30 or (reviving and (not healing or healing <= 0 or healTime ~= 15))
            or (not reviving and healing) or (replenishing and (not restore or restore <= 0))
            or (not replenishing and restore) then return nil end
        local shield = { kind = "shield", key = "skill:barrier:shield", amount = amount, duration = duration,
            resourceScale = true, powerScaling = false, groupShield = true, groupCoverage = 0.65, groupFromPlayer = true }
        if replenishing then shield.endResource = { kind = "resource", pool = "magicka", amount = restore } end
        local effects = { shield }
        if reviving then
            -- The first tick and two-second cadence are estimates from the historical patch notes.
            effects[2] = { kind = "hot", key = "skill:barrier:heal", amount = healing / 8,
                interval = 2, firstTick = 1, duration = healTime, resourceScale = true, powerScaling = false,
                targetMode = "group", selfHeal = true, groupLimit = 11, groupCoverage = 0.65, groupFromPlayer = true }
        end
        local result = model(effects, cast)
        result.estimatedGroupShield = true
        return result
    end
    if family == "frozen-gate" and not channeled then
        local arm = number(text, "arms after%s+([%d%.]+)%s+seconds")
        local lifetime = number(text, "lasts for%s+([%d%.]+)%s+seconds")
        local count = number(text, "up to%s+([%d%.]+)%s+frozen")
        local device = id >= 86179 and id <= 86182
        local maim = number(text, "damage done by%s+([%d%.]+)%%")
        local maimTime = number(text, "major maim.-for%s+([%d%.]+)%s+seconds")
        if #hits ~= 1 or hits[1].damageType ~= "cold" or arm ~= 1.5 or lifetime ~= 15 or count ~= 3
            or (device and (maim ~= 10 or maimTime ~= 4)) or (not device and (maim or maimTime)) then return nil end
        local hit = direct(hits[1], { targetMode = "single", delay = arm })
        if device then hit.onHitDebuff = { name = "major maim", duration = maimTime } end
        return model({ hit }, cast)
    end
    if family == "grasp" and not channeled then
        local ghostly = id % 10000000 == 118308
        local empowering = id % 10000000 == 118352
        local result = model({}, cast)
        if ghostly then
            local duration = number(text, "additional.-damage over%s+([%d%.]+)%s+seconds")
            if #hits ~= 2 or hits[1].damageType ~= "cold" or hits[2].damageType ~= "cold"
                or not duration or duration ~= 5 or not text:find("chilled status effect", 1, true)
                or not text:find("final area creates a corpse", 1, true) then return nil end
            result.graspRule = { hit = hits[1].amount, dot = hits[2].amount, duration = duration }
        else
            local name = empowering and "major maim" or "minor maim"
            local duration = number(text, name .. ".-for%s+([%d%.]+)%s+seconds")
            local reduction = number(text, "damage done by%s+([%d%.]+)%%")
            if #hits ~= 0 or not duration or duration < 7 or duration > 10 or reduction ~= (empowering and 10 or 5)
                or not text:find("three patches", 1, true) then return nil end
            result.graspRule = { maim = CombatCue.Effects.NamedDebuff(name, duration) }
        end
        P.ConfigureGrasp(result, 1)
        return result
    end
    if family == "encase" and not channeled then
        local duration = number(text, "major maim.-for%s+([%d%.]+)%s+seconds")
        local reduction = number(text, "damage done by%s+([%d%.]+)%%")
        local spines = id == 28308 or id == 30089 or id == 30092 or id == 30095
        if duration ~= 10 or reduction ~= 10 or not text:find("in front of you", 1, true)
            or (spines and (#hits ~= 1 or hits[1].damageType ~= "magic" or not text:find("after the effect ends", 1, true)))
            or (not spines and #hits ~= 0) then return nil end
        local maim = CombatCue.Effects.NamedDebuff("major maim", duration)
        local effects = { maim }
        if spines then
            local delay = number(text, "immobilize all enemies in front of you for%s+([%d%.]+)%s+seconds")
                or number(text, "immobilize.-for%s+([%d%.]+)%s+seconds")
            if not delay or delay <= 0 or delay > 10 then return nil end
            effects[#effects + 1] = direct(hits[1], { targetMode = "area", delay = delay,
                replaceKey = "skill:shattering-spines:hit" })
        end
        local result = model(effects, cast)
        result.requiresFrontTarget = true
        return result
    end
    if family == "uncanny-rune" and not channeled and #hits == 0 then
        local delay = number(text, "after a%s+([%d%.]+)%s+second%s+delay")
        local duration = number(text, "minor vulnerability for%s+([%d%.]+)%s+seconds")
        if not delay or delay <= 0 or delay > 5 or not duration or duration <= 0 or duration > 30
            or not text:find("charm", 1, true) then return nil end
        local debuff = CombatCue.Effects.NamedDebuff("minor vulnerability", duration)
        debuff.delay, debuff.replaceKey = delay, "skill:uncanny-rune:vulnerability"
        return model({ debuff }, cast)
    end
    if family == "overload" and not channeled then
        local light = number(text, "light attacks.-([%d,]+)%s+shock damage")
        local heavy = number(text, "heavy attacks.-([%d,]+)%s+shock damage")
        local restore = number(text, "attacks restore%s+([%d,]+)%s+magicka and stamina") or 0
        local energy = id == 24804 or id == 30371 or id == 30376 or id == 30381
        if #hits ~= 2 or hits[1].damageType ~= "shock" or hits[2].damageType ~= "shock"
            or not light or light <= 0 or not heavy or heavy <= 0 or (energy and restore <= 0)
            or (not energy and restore ~= 0) or not text:find("deplete ultimate", 1, true)
            or not text:find("toggled off", 1, true) then return nil end
        local result = model({}, cast)
        result.noWeave, result.overloadToggle = true, { light = light, heavy = heavy, restore = restore, cost = 25 }
        return result
    end
    if family == "daedric-mine" and not channeled then
        local ward = id == 24834 or id == 29949 or id == 29961 or id == 29973
        local tomb = id == 24842 or id == 29919 or id == 29929 or id == 29939
        local count = number(text, "([%d]+) volatile daedric mines") or number(text, "([%d]+) protective daedric wards")
        local duration = number(text, "last for%s+([%d%.]+)%s+seconds")
        local arm = number(text, "take%s+([%d%.]+)%s+seconds to arm") or (tomb and text:find("arm instantly", 1, true) and 0)
        local cadence = number(text, "once every%s+([%d%.]+)%s+seconds")
        if count ~= (ward and 5 or 3) or duration ~= 15 or arm ~= (tomb and 0 or 3) or cadence ~= 2 then return nil end
        local amount = ward and number(text, "absorbs%s+([%d,]+)%s+damage") or (hits[1] and hits[1].amount)
        local shieldTime = ward and number(text, "damage for%s+([%d%.]+)%s+seconds") or nil
        local cap = ward and number(text, "capped at%s+([%d%.]+)%%") or nil
        if not amount or amount <= 0 or (ward and (#hits ~= 0 or shieldTime ~= 6 or cap ~= 43))
            or (not ward and (#hits ~= 1 or hits[1].damageType ~= "magic")) then return nil end
        local effects, replace = {}, {}
        for i = 1, count do
            local key = "skill:daedric-mine:event:" .. i
            replace[i] = key
            if ward then
                effects[i] = { kind = "shield", key = "skill:daedric-ward:shield", amount = amount,
                    duration = shieldTime, shieldHealthCap = cap / 100, delay = arm + (i - 1) * cadence,
                    replaceKey = key, mineWard = true }
            else
                effects[i] = direct(hits[1], { targetMode = "single", delay = arm + (i - 1) * cadence,
                    replaceKey = key, mineHit = true })
            end
        end
        local result = model(effects, cast)
        result.replacePending, result.mineWard = replace, ward
        return result
    end
    if family == "pull-chain" and not channeled and #hits == 1 and hits[1].damageType == "fire" then
        local taunt = number(text, "taunts them for%s+([%d%.]+)%s+seconds")
        local cowardice = number(text, "major cowardice.-for%s+([%d%.]+)%s+seconds")
        if taunt ~= 15 or not cowardice or cowardice < 10 or cowardice > 15
            or not text:find("applies the burning status effect", 1, true)
            or not text:find("major cowardice", 1, true) then return nil end
        local refund = text:find("restore the ability's magicka cost", 1, true) ~= nil
        local hit = direct(hits[1], { targetMode = "single", statusBaseChance = 1,
            onHitGrants = { CombatCue.Effects.NamedDebuff("major cowardice", cowardice) } })
        local result = model({ hit, { kind = "taunt", key = "taunt", trackName = "taunt", duration = taunt, target = true } }, cast)
        result.chainRefund = refund
        return result
    end
    if family == "templar-charge" and not channeled and #hits == 1 and hits[1].damageType == "magic" then
        local taunt = number(text, "attack you for%s+([%d%.]+)%s+seconds")
        local protection = number(text, "major protection for%s+([%d%.]+)%s+seconds")
        local explosive = id == 22161 or id == 23719 or id == 23722 or id == 23726
        local toppling = id == 15540 or id == 23864 or id == 23869 or id == 23870
        if taunt ~= 15 or not protection or protection < 7 or protection > 15
            or not text:find("off balance", 1, true) or not text:find("stunned for", 1, true) then return nil end
        local hit = direct(hits[1], { targetMode = explosive and "area" or "single",
            offBalanceDuration = toppling and 7 or nil })
        return model({ hit, { kind = "taunt", key = "taunt", trackName = "taunt", duration = taunt, target = true },
            CombatCue.Effects.NamedBuff("major protection", protection) }, cast)
    end
    if family == "totem" and not channeled then
        local duration = number(text, "bone.-for%s+([%d%.]+)%s+seconds")
        local protection = number(text, "damage taken by%s+([%d%.]+)%%")
        local cowardice = number(text, "major cowardice.-by%s+([%d,]+)")
        local delay = number(text, "after%s+([%d%.]+)%s+seconds")
        local cadence = number(text, "enemies every%s+([%d%.]+)%s+seconds")
        local agony = id % 10000000 == 118404
        if agony and not cowardice and text:find("major cowardice.", 1, true) then cowardice = 430 end
        if (agony and (#hits ~= 1 or hits[1].damageType ~= "magic" or not text:find("allies can activate", 1, true)))
            or (not agony and #hits ~= 0) or not duration or duration < 11 or duration > 13 or protection ~= 5
            or cowardice ~= 430 or delay ~= 2 or cadence ~= 2 or not text:find("minor protection", 1, true) then return nil end
        local self = CombatCue.Effects.NamedBuff("minor protection", duration)
        local target = CombatCue.Effects.NamedDebuff("major cowardice", duration)
        self.totemSelf, target.totemTarget = true, true
        return model({ self, target }, cast)
    end
    if family == "falcons-swiftness" and not channeled then
        local duration = number(text, "major expedition for%s+([%d%.]+)%s+seconds")
        local immunity = number(text, "immunity to snares and immobilizations for%s+([%d%.]+)%s+seconds")
        if #hits ~= 0 or duration ~= 6 or immunity ~= 4 then return nil end
        return model({ CombatCue.Effects.NamedBuff("major expedition", duration) }, cast)
    end
    if family == "blur" and not channeled then
        local duration = number(text, "for%s+([%d%.]+)%s+seconds")
        local mirage = id == 35414 or id == 35910 or id == 35913 or id == 35916
        if #hits ~= 0 or not duration or duration < 17 or duration > 22
            or not text:find("major evasion", 1, true) or not text:find("area attacks by 20%", 1, true)
            or (mirage and not text:find("minor resolve", 1, true)) then return nil end
        local effects = { CombatCue.Effects.NamedBuff("major evasion", duration) }
        if mirage then effects[#effects + 1] = CombatCue.Effects.NamedBuff("minor resolve", duration) end
        return model(effects, cast)
    end
    if family == "summon-shade" and not channeled then
        local dark = id == 35434 or id == 36273 or id == 36278 or id == 36283
        local image = id == 35441 or id == 36288 or id == 36293 or id == 36298
        local duration = number(text, "fight at your side for%s+([%d%.]+)%s+seconds")
            or number(text, "attack an enemy from range for%s+([%d%.]+)%s+seconds")
        local interval = number(text, "every%s+([%d%.]+)%s+seconds")
        local maim = number(text, "minor maim for%s+([%d%.]+)%s+seconds")
        if #hits ~= 1 or hits[1].damageType ~= "magic" or not duration or duration < 20 or duration > 22
            or interval ~= 2 or maim ~= 4
            or not text:find("reducing", 1, true) or not text:find("damage done by 5%", 1, true)
            or (dark and not text:find("attacks nearby enemies", 1, true))
            or (image and not text:find("teleport to the shade", 1, true)) then return nil end
        return model({ { kind = "summon", key = "summon:shade", trackName = dark and "dark shade" or (image and "shadow image" or "summon shade"),
            amount = hits[1].amount, damageType = "magic", duration = duration, interval = interval,
            targetMode = dark and "area" or "single", pet = true, barScaling = true, applyConditionalChampion = true,
            applyConditionalSets = true, onHitDebuff = { name = "minor maim", duration = maim } } }, cast)
    end
    if family == "expunge" and not channeled then
        local rankId = id % 10000000
        local modify = rankId == 117940
        local hexproof = rankId == 117919
        local count = number(text, "removing up to%s+(%d+)%s+negative effects from yourself")
        local reduction = number(text, "cost of all your abilities are reduced by%s+([%d%.]+)%%")
        local refund = number(text, "restoring%s+([%d,]+)%s+magicka and stamina for each negative effect removed")
        if count ~= (hexproof and 4 or 2) or reduction ~= 3 or (modify and (not refund or refund <= 0))
            or (not modify and refund) then return nil end
        local result = model({}, cast)
        result.cleanse = count
        if modify then result.cleanseRefund = { magicka = refund, stamina = refund } end
        return result
    end
    if family == "bolt-escape" and not channeled then
        local streak = id == 23236 or id == 30208 or id == 30211 or id == 30215
        local seconds, percent = text:match("casting again within%s+([%d%.]+)%s+seconds costs%s+([%d%.]+)%% more magicka")
        if tonumber(seconds) ~= 4 or tonumber(percent) ~= 33 then return nil end
        local effects = {}
        if streak then
            if #hits ~= 1 or hits[1].damageType ~= "shock" then return nil end
            effects[1] = { kind = "direct", amount = hits[1].amount, damageType = "shock", targetMode = "area", landingChance = 0 }
        elseif #hits ~= 0 then return nil end
        local result = model(effects, cast)
        result.stackScaling = { key = "fatigue:bolt-escape", perStack = 0 }
        result.costPerStack = tonumber(percent) / 100
        result.mechanicsAtStart = { { key = "fatigue:bolt-escape", generate = 1, cap = 10, duration = tonumber(seconds) } }
        return result
    end
    if family == "conjured-ward" and not channeled then
        local hardened = id == 29489 or id == 30466 or id == 30470 or id == 30474
        local regenerative = id == 29482 or id == 30478 or id == 30482 or id == 30486
        local shield = number(text, "absorbs%s+([%d,]+)%s+damage for")
        local duration = number(text, "absorbs%s+[%d,]+%s+damage for%s+([%d%.]+)%s+seconds")
        local cap = number(text, "capped at%s+([%d%.]+)%% of your max health")
        if not shield or shield <= 0 or duration ~= (regenerative and 10 or 6)
            or cap ~= (hardened and 72 or 55)
            or not text:find("higher of your max health or magicka", 1, true) then return nil end
        local effects = { { kind = "shield", key = "skill:conjured-ward:shield", amount = shield,
            duration = duration, healthOrMagickaScale = true, shieldHealthCap = cap / 100 } }
        if regenerative then
            local heal = number(text, "heals you for%s+([%d,]+)%s+health")
            local buffDuration = number(text, "minor intellect and minor endurance.-for%s+([%d%.]+)%s+seconds")
            if not heal or heal <= 0 or buffDuration ~= 10 then return nil end
            effects[#effects + 1] = { kind = "heal", amount = heal, healthOrMagickaScale = true, powerScaling = false }
            effects[#effects + 1] = CombatCue.Effects.NamedBuff("minor intellect", buffDuration)
            effects[#effects + 1] = CombatCue.Effects.NamedBuff("minor endurance", buffDuration)
        end
        return model(effects, cast)
    end
    if family == "healing-ritual" and not channeled then
        local rankId = id % 10000000
        local hasty = rankId == 22314 or rankId == 27368 or rankId == 27372 or rankId == 27376
        local rebirth = rankId == 22327 or rankId == 27346 or rankId == 27349 or rankId == 27352
        local heal = number(text, "healing you and nearby allies for%s+([%d,]+)%s+health")
        if not heal or heal <= 0 then return nil end
        local effect = { kind = "heal", amount = heal, targetMode = "group", selfHeal = true,
            groupLimit = 5, groupCoverage = 0.5 }
        local effects = { effect }
        if hasty then
            local duration = number(text, "minor expedition.-for%s+([%d%.]+)%s+seconds")
            if duration ~= 10 or not text:find("movement speed by 15%", 1, true) then return nil end
            effect.onHealBuffs = { { name = "minor expedition", duration = duration } }
            effects[#effects + 1] = CombatCue.Effects.NamedBuff("minor expedition", duration)
        elseif rebirth then
            local extra = number(text, "single ally outside this ability's radius for an additional%s+([%d,]+)%s+health")
            if not extra or extra <= 0 then return nil end
            effects[#effects + 1] = { kind = "heal", amount = extra, targetMode = "lowest", excludeSelf = true,
                groupLimit = 1, groupCoverage = 0.25 }
        end
        return model(effects, cast)
    end
    if family == "cleansing-ritual" and not channeled then
        local rankId = id % 10000000
        local retribution = rankId == 22259 or rankId == 27261 or rankId == 27269 or rankId == 27275
        local extended = rankId == 22262 or rankId == 27281 or rankId == 27288 or rankId == 27295
        local cleanse = number(text, "cleansing up to%s+(%d+)%s+harmful effects")
        local interval = number(text, "every%s+([%d%.]+)%s+seconds")
        local duration = number(text, "seconds for%s+([%d%.]+)%s+seconds")
        local heal = number(text, "healing you and nearby allies for%s+([%d,]+)%s+health")
        local damage = number(text, "enemies take%s+([%d,]+)%s+magic damage")
        local growth = number(text, "increases by%s+([%d%.]+)%% per tick")
        if cleanse ~= (extended and 5 or 2) or interval ~= 2 or not duration
            or (extended and duration ~= ({ [22262] = 24, [27281] = 26, [27288] = 28, [27295] = 30 })[rankId])
            or (not extended and duration ~= 20) then return nil end
        local effect
        if retribution then
            if not damage or damage <= 0 or growth ~= 12 then return nil end
            effect = { kind = "dot", key = "skill:cleansing-ritual:ground", target = true, targetMode = "area",
                amount = damage, damageType = "magic", interval = interval, duration = duration,
                linearRampStep = growth / 100, linearRampMax = growth / 100 * (duration / interval - 1) }
        else
            if not heal or heal <= 0 then return nil end
            effect = { kind = "hot", key = "skill:cleansing-ritual:ground", amount = heal,
                interval = interval, duration = duration, targetMode = "group", selfHeal = true,
                groupLimit = 5, groupCoverage = 0.5 }
        end
        local result = model({ effect }, cast)
        result.cleanse, result.optionalCleanse = cleanse, true
        return result
    end
    if family == "winter-shards" and not channeled then
        local rankId = id % 10000000
        local revenge = rankId >= 86169 and rankId <= 86172
        local duration = number(text, "second for%s+([%d%.]+)%s+seconds")
        local interval = number(text, "damage every%s+([%d%.]+)%s+second")
        local staffBonus = number(text, "damage increases by%s+([%d%.]+)%% if cast with a destruction staff")
        if #hits ~= 1 or hits[1].damageType ~= "cold" or duration ~= 12 or interval ~= 1
            or not text:find("higher chance to apply the chilled status effect", 1, true)
            or (revenge and staffBonus ~= 30)
            or (not revenge and not text:find("damage done is based on your max health", 1, true)) then return nil end
        local effect = { kind = "dot", key = "skill:winter-shards:ground", target = true, targetMode = "area",
            amount = hits[1].amount, damageType = "cold", interval = interval, duration = duration,
            healthDamageScaling = not revenge or nil, destructionBonus = revenge and staffBonus / 100 or nil }
        if not revenge then effect.powerScaling = false end
        return model({ effect }, cast)
    end
    if family == "veil-of-blades" and not channeled then
        local rankId = id % 10000000
        local veil = rankId == 36485 or rankId == 37701 or rankId == 37707 or rankId == 37713
        local bolstering = rankId == 36493 or rankId == 37734 or rankId == 37739 or rankId == 37744
        local rankDurations = { [25411] = 10, [37686] = 11, [37691] = 12, [37696] = 13,
            [36493] = 13, [37734] = 13, [37739] = 13, [37744] = 13,
            [36485] = 13, [37701] = 13, [37707] = 13, [37713] = 13 }
        local groundDuration = rankDurations[rankId]
        if abilityDuration and abilityDuration >= 10 and abilityDuration <= 15 then groundDuration = abilityDuration end
        local protection = bolstering and number(text, "major protection for%s+([%d%.]+)%s+seconds") or groundDuration
        local reduction = number(text, "reducing your damage taken by%s+([%d%.]+)%%")
        local interval = number(text, "damage to them every%s+([%d%.]+)%s+second")
        if not groundDuration or not protection or protection < 7 or protection > groundDuration or reduction ~= 10
            or not text:find("allies in the area can activate", 1, true)
            or (veil and (#hits ~= 1 or hits[1].damageType ~= "magic" or interval ~= 1))
            or (not veil and #hits ~= 0) then return nil end
        local effects = {}
        if veil then
            effects[#effects + 1] = { kind = "dot", key = "skill:veil-of-blades:ground", target = true,
                targetMode = "area", amount = hits[1].amount, damageType = "magic", interval = interval, duration = groundDuration }
        end
        effects[#effects + 1] = CombatCue.Effects.NamedBuff("major protection", protection)
        return model(effects, cast)
    end
    if family == "aura" and not channeled and #hits == 0 then
        local slotted = P.BoundSlotted(id, description)
        if #slotted ~= 3 then return nil end
        local rankId = id % 10000000
        local repentance = rankId == 26821 or rankId == 27036 or rankId == 27040 or rankId == 27043
        if repentance then
            local heal = number(text, "healing you and your allies for%s+([%d,]+)%s+health")
            local stamina = number(text, "restoring%s+([%d,]+)%s+stamina to you for each corpse")
            if not heal or heal <= 0 or stamina ~= heal then return nil end
            local result = model({ { kind = "heal", amount = heal, targetMode = "group", selfHeal = true,
                groupLimit = 3, groupCoverage = 0.5 }, { kind = "resource", pool = "stamina", amount = stamina } }, cast)
            result.corpseRepentance = true
            return result
        end
        local duration = number(text, "group members for%s+([%d%.]+)%s+seconds")
        if not duration and text:find("group members for 1 minute", 1, true) then duration = 60 end
        if not duration or duration < 17 or duration > 60 then return nil end
        for _, buff in ipairs(slotted) do buff.slotted, buff.duration = nil, duration end
        return model(slotted, cast)
    end
    if family == "rune-focus" and not channeled then
        local duration = number(text, "major resolve for%s+([%d%.]+)%s+seconds")
        local armor = number(text, "resistance by%s+([%d,]+)")
        local heal = number(text, "heal for%s+([%d,]+)%s+health every%s+1%s+second")
        local bonus = number(text, "increases the healing done by%s+([%d%.]+)%%")
        if #hits ~= 0 or not duration or duration % 1 ~= 0 or duration < 17 or duration > 25 or armor ~= 5948
            or not heal or heal <= 0 or bonus ~= 200 or not text:find("scaling off your max health", 1, true) then return nil end
        local effects = { CombatCue.Effects.NamedBuff("major resolve", duration),
            { kind = "hot", key = "skill:rune-focus:heal", amount = heal, runeFocusBase = heal,
                interval = 1, duration = duration, healHealthScaling = true, powerScaling = false } }
        local pool, restore = text:match("recover%s+([%d,]+)%s+(%a+)%s+every%s+1%s+second")
        -- Capture order follows the tooltip's amount, then resource name.
        if pool then
            local amount = tonumber((pool:gsub(",", "")))
            pool = restore
            if not amount or amount <= 0 or (pool ~= "magicka" and pool ~= "stamina") then return nil end
            effects[#effects + 1] = { kind = "resource", key = "skill:rune-focus:" .. pool, pool = pool,
                amount = amount, interval = 1, duration = duration }
        end
        local rankId = id % 10000000
        local expected = (rankId == 22240 or rankId == 23996 or rankId == 23997 or rankId == 23998) and "magicka"
            or ((rankId == 22237 or rankId == 23983 or rankId == 23984 or rankId == 23985) and "stamina" or nil)
        if (expected and (not pool or pool ~= expected)) or (not expected and pool) then return nil end
        return model(effects, cast)
    end
    if family == "eclipse" and not channeled then
        local duration = number(text, "lightless sphere for%s+([%d%.]+)%s+seconds")
        local rankId = id % 10000000
        local living = rankId == 22006 or rankId == 27313 or rankId == 27316 or rankId == 27324
        local core = rankId == 22004 or rankId == 27307 or rankId == 27309 or rankId == 27311
        if living then
            local heal = number(text, "healing you for%s+([%d,]+)%s+health")
            if not duration or duration % 1 ~= 0 or duration < 10 or duration > 12 or not heal or heal <= 0 or #hits ~= 0
                or not text:find("once every half second", 1, true)
                or not text:find("take direct damage", 1, true) then return nil end
            return model({ { kind = "buff", key = "skill:eclipse:reactive", trackName = "living dark", duration = duration,
                reactiveEclipse = { mode = "heal", cooldown = 0.5, heal = heal } } }, cast)
        end
        local cooldown = number(text, "once every%s+([%d%.]+)%s+second")
        if not duration or duration % 1 ~= 0 or duration < 4 or duration > 6 or cooldown ~= 1 or not text:find("use a direct damage attack", 1, true)
            and not text:find("deal direct damage", 1, true)
            or (core and (#hits ~= 3 or hits[1].damageType ~= "magic" or hits[2].damageType ~= "magic"
                or hits[3].damageType ~= "magic")) or (not core and #hits ~= 0) then return nil end
        local stages = {}
        if core then
            for _, hit in ipairs(hits) do
                if hit.amount <= 0 then return nil end
                stages[#stages + 1] = { kind = "direct", amount = hit.amount, damageType = "magic",
                    targetMode = "area", isProc = true }
            end
        end
        return model({ { kind = "debuff", key = "skill:eclipse:reactive", target = true,
            trackName = core and "unstable core" or "eclipse", duration = duration,
            reactiveEclipse = { mode = core and "damage" or "control", cooldown = cooldown, stages = stages } } }, cast)
    end
    if family == "nova" and not channeled then
        local interval = number(text, "damage every%s+([%d%.]+)%s+second")
        local duration = number(text, "second for%s+([%d%.]+)%s+seconds")
        local maim = number(text, "major maim to them for%s+([%d%.]+)%s+seconds")
        local reduction = number(text, "reducing their damage done by%s+([%d%.]+)%%")
        local lingering = id == 21758 or id == 24308 or id == 24314 or id == 24320
        if #hits ~= 2 or hits[1].damageType ~= "magic" or hits[2].damageType ~= "magic"
            or interval ~= 1 or not duration or duration < 8 or duration > 10 or reduction ~= 10
            or not text:find("an ally near the fragment can activate", 1, true)
            or (lingering and (not maim or maim < 7 or maim > 10)) then return nil end
        local tick = { kind = "dot", key = "skill:nova:ground", target = true, targetMode = "area",
            amount = hits[1].amount, damageType = "magic", interval = interval, duration = duration,
            onHitDebuff = { name = "major maim", duration = maim or (interval + 0.1) } }
        return model({ tick }, cast)
    end
    if family == "sun-shield" and not channeled then
        local shield, duration = text:match("damage shield that absorbs up to%s+([%d,]+)%s+damage for%s+([%d%.]+)%s+seconds")
        local per = number(text, "increasing by%s+([%d%.]+)%% for each enemy hit")
        local cap = number(text, "up to%s+([%d%.]+)%%")
        local maim = number(text, "minor maim.-for%s+([%d%.]+)%s+seconds")
        local reduction = number(text, "reducing their damage done by%s+([%d%.]+)%%")
        local explosion = number(text, "dealing%s+([%d%.]+)%% of damage absorbed")
        shield, duration = shield and tonumber((shield:gsub(",", ""))), tonumber(duration)
        local blazing = id == 22180 or id == 27520 or id == 27526 or id == 27530
        if not shield or shield <= 0 or duration ~= 6 or not per or per <= 0 or per > 20
            or not cap or cap <= 0 or cap > 120 or maim ~= 10 or reduction ~= 5
            or (blazing and (not explosion or explosion <= 0 or explosion > 60 or #hits ~= 0))
            or (not blazing and (#hits ~= 1 or hits[1].damageType ~= "magic")) then return nil end
        local effects = {}
        if not blazing then
            effects[#effects + 1] = { kind = "direct", amount = hits[1].amount, damageType = "magic", targetMode = "area",
                onHitDebuff = { name = "minor maim", duration = maim } }
        else
            local debuff = CombatCue.Effects.NamedDebuff("minor maim", maim)
            debuff.targetMode = "area"
            effects[#effects + 1] = debuff
        end
        effects[#effects + 1] = { kind = "shield", key = "skill:sun-shield:shield", amount = shield,
            duration = duration, healHealthScaling = true, shieldPerTarget = per / 100, shieldBonusCap = cap / 100,
            absorbExplosion = explosion and explosion / 100 or nil }
        return model(effects, cast)
    end
    if family == "runespite-ward" and not channeled then
        local shield, duration = text:match("shield that absorbs%s+([%d,]+)%s+damage for%s+([%d%.]+)%s+seconds")
        local first, second, secondDuration = text:match("shield that absorbs%s+([%d,]+)%s+damage for%s+1%s+second, and then%s+([%d,]+)%s+damage for%s+([%d%.]+)%s+seconds")
        local rankId = id % 10000000
        if (rankId == 183241) ~= (first ~= nil) then return nil end
        local heal = number(text, "consume crux to heal yourself for%s+([%d,]+)%s+health")
            or number(text, "consume crux to heal yourself%s+([%d,]+)%s+health")
        if first then shield, duration = first, "1" end
        shield, duration = shield and tonumber((shield:gsub(",", ""))), tonumber(duration)
        second, secondDuration = second and tonumber((second:gsub(",", ""))), tonumber(secondDuration)
        if not shield or shield <= 0 or not duration or duration <= 0 or not heal or heal <= 0
            or #hits ~= 1 or hits[1].damageType ~= "magic" or not text:find("scaling off your armor", 1, true)
            or not (text:find("scaling off your max health", 1, true)
                or text:find("both shields scale off your max health", 1, true)) then return nil end
        local ward = { kind = "shield", key = "skill:runespite:ward", amount = shield, duration = duration,
            healHealthScaling = true, wardRetaliation = { kind = "direct", amount = hits[1].amount,
                damageType = "magic", powerScaling = false, isProc = true } }
        if first then
            if not second or second <= 0 or not secondDuration or secondDuration <= 0
                or not text:find("if the first shield persists", 1, true) then return nil end
            ward.wardPhase = { amount = second, duration = secondDuration }
        end
        local refund = number(text, "refund%s+([%d%.]+)%%")
        if (rankId == 185901) ~= (refund ~= nil) or (refund and (refund <= 0 or refund > 33)) then return nil end
        local result = model({ ward, { kind = "heal", amount = heal, healHealthScaling = true,
            powerScaling = false } }, cast)
        result.stackScaling = { key = "name:crux", perStack = 0, consumeAll = true }
        result.wardHealPerCrux, result.wardRefundPerCrux = true, refund and refund / 100 or 0
        return result
    end
    if family == "fatewoven-armor" and not channeled and #hits == 0 then
        local duration = number(text, "major resolve for%s+([%d%.]+)%s+seconds")
        local armor = number(text, "increasing your armor by%s+([%d,]+)")
        local breach = number(text, "attacker by%s+([%d,]+)%s+for%s+[%d%.]+%s+seconds")
        local breachDuration = number(text, "attacker by%s+[%d,]+%s+for%s+([%d%.]+)%s+seconds")
        if not duration or duration % 1 ~= 0 or not (duration >= 17 and duration <= 20 or duration >= 27 and duration <= 30) or armor ~= 5948
            or breach ~= 2974 or breachDuration ~= 6 or not text:find("minor breach", 1, true) then return nil end
        local name = id % 10000000 == 185908 and "cruxweaver armor"
            or (id % 10000000 == 186477 and "unbreakable fate" or "fatewoven armor")
        local cooldown = number(text, "generate crux, up to once every%s+([%d%.]+)%s+seconds")
        if name == "cruxweaver armor" and cooldown ~= 5 then return nil end
        local reactive = { kind = "buff", key = "skill:fatewoven:armor", trackName = name, duration = duration,
            reactiveArmor = { breachDuration = breachDuration, cruxCooldown = cooldown } }
        local result = model({ CombatCue.Effects.NamedBuff("major resolve", duration), reactive }, cast)
        if name == "unbreakable fate" then
            local base = number(text, "granting%s+([%d%.]+)%% block mitigation")
            local per = number(text, "gain%s+([%d%.]+)%% additional block mitigation per crux")
            if base ~= 5 or per ~= 5 then return nil end
            reactive.blockBonus = base / 100
            result.cruxBlockPer = per / 100
            result.stackScaling = { key = "name:crux", perStack = 0, consumeAll = true }
        end
        return result
    elseif family == "render-flesh" and not channeled and #hits == 0 then
        local heal = number(text, "healing you or an ally in front of you for%s+([%d,]+)%s+health")
        local defile = number(text, "minor defile to yourself for%s+([%d%.]+)%s+seconds")
        local reduction = number(text, "healing received and damage shield strength by%s+([%d%.]+)%%")
        if not heal or heal <= 0 or defile ~= 4 or reduction ~= 6 then return nil end
        local primary = { kind = "heal", amount = heal, targetMode = "lowest", groupLimit = 1, groupCoverage = 1 }
        local penalty = CombatCue.Effects.NamedBuff("minor defile", defile)
        penalty.namedBuff = false
        local effects = { primary, penalty }
        local armor = number(text, "resistance equal to half the amount healed for%s+([%d%.]+)%s+seconds")
        if text:find("resistance equal to", 1, true) then
            if armor ~= 3 then return nil end
            primary.onHealArmor = { fraction = 0.5, duration = armor }
        end
        local result = model(effects, cast)
        if text:find("consumes a corpse near you", 1, true) then
            effects[3] = { kind = "heal", amount = heal, targetMode = "lowest", groupLimit = 1,
                groupCoverage = 1, excludePreviousHeal = true }
            result.corpseSecondHeal = true
        end
        return result
    elseif family == "corpse-restoration" and not channeled and #hits == 0 then
        local burst = number(text, "healing you and your allies for%s+([%d,]+)%s+health")
        local heal = number(text, "heal you and your allies in the area for%s+([%d,]+)%s+health over")
        local duration = number(text, "health over%s+([%d%.]+)%s+seconds")
        if not burst or burst <= 0 or not heal or heal <= 0 or duration ~= 5 or not text:find("consumes a corpse on cast", 1, true) then return nil end
        local extra = number(text, "up to%s+(%d+)%s+additional corpses") or 0
        local cleanse = number(text, "remove up to%s+(%d+)%s+negative effects") or 0
        local extension = number(text, "extending the duration of the heal over time by%s+([%d%.]+)%s+seconds") or duration
        if (extra ~= 0 and (extra ~= 5 or extension ~= duration)) or cleanse > 6 then return nil end
        local effects = { { kind = "heal", amount = burst, targetMode = "group", selfHeal = true, groupLimit = 3, groupCoverage = 0.5 },
            { kind = "hot", key = "skill:corpse-restoration:heal", amount = heal / duration, interval = 1, duration = duration,
                targetMode = "group", selfHeal = true, groupLimit = 3, groupCoverage = 0.5 } }
        local result = model(effects, cast)
        result.corpseRestoration = { duration = duration, maxCorpses = 1 + extra, cleanse = cleanse }
        return result
    elseif family == "corpse-harvest" and not channeled and #hits == 0 then
        local ultimate = number(text, "granting you%s+([%d,]+)%s+ultimate")
        local heal, interval, duration = text:match("healing%s+([%d,]+)%s+health every%s+([%d%.]+)%s+seconds?%s+for%s+([%d%.]+)%s+seconds? per corpse consumed")
        heal, interval, duration = heal and tonumber((heal:gsub(",", ""))), tonumber(interval), tonumber(duration)
        if not ultimate or ultimate <= 0 or ultimate > 20 or not heal or heal <= 0 or interval ~= 1
            or (duration ~= 2 and duration ~= 4) or not text:find("max health", 1, true) then return nil end
        local effects = { { kind = "hot", key = "skill:corpse-harvest:heal", amount = heal, interval = interval,
            duration = duration, healHealthScaling = true, powerScaling = false },
            { kind = "resource", pool = "ultimate", amount = ultimate } }
        local protection = text:find("major protection", 1, true) ~= nil
        if protection then effects[#effects + 1] = CombatCue.Effects.NamedBuff("major protection", duration) end
        local result = model(effects, cast)
        result.corpseHarvest = { ultimate = ultimate, seconds = duration, protection = protection }
        return result
    elseif family == "corpse-siphon" and not channeled and (#hits == 1 or #hits == 2) then
        local duration = number(text, "damage over%s+([%d%.]+)%s+seconds")
        local savagery = number(text, "major savagery for%s+([%d%.]+)%s+seconds")
        if not duration or duration ~= 20 or not savagery or savagery ~= duration
            or not text:find("from a corpse", 1, true) then return nil end
        local effects = { { kind = "dot", key = "skill:corpse-siphon:dot", amount = hits[1].amount / 30,
            damageType = hits[1].damageType, interval = 2 / 3, duration = duration, targetMode = "area", corpseLink = true },
            CombatCue.Effects.NamedBuff("major savagery", savagery) }
        if id % 10000000 == 118008 then
            local recovery = number(text, "while siphoning the corpse you gain%s+([%d,]+)%s+health, magicka, and stamina recovery")
            if not recovery or recovery <= 0 or recovery > 5000 then return nil end
            effects[#effects + 1] = { kind = "buff", key = "skill:corpse-siphon:recovery", duration = duration,
                flatRecovery = { health = recovery, magicka = recovery, stamina = recovery } }
        end
        if #hits == 2 then
            if not text:find("when the siphon ends the corpse explodes", 1, true) then return nil end
            effects[#effects + 1] = direct(hits[2], { delay = duration, replaceKey = "skill:corpse-siphon:explosion", targetMode = "area" })
        end
        local result = model(effects, cast)
        result.requiresCorpse, result.consumesCorpse = true, true
        return result
    elseif family == "corpse-tether" and not channeled and #hits == 0 then
        local heal = number(text, "healing for%s+([%d,]+)%s+health over")
        local duration = number(text, "health over%s+([%d%.]+)%s+seconds")
        if not heal or not duration or duration ~= 12 or not text:find("from a corpse", 1, true) then return nil end
        local effects = { { kind = "hot", key = "skill:corpse-tether:heal", amount = heal / 6,
            interval = 2, duration = duration, targetMode = "group", selfHeal = true, groupLimit = 3, corpseLink = true } }
        if text:find("restore", 1, true) and text:find("magicka and stamina", 1, true) then
            local amount, interval = text:match("restore%s+([%d,]+)%s+magicka and stamina every%s+([%d%.]+)%s+seconds")
            amount, interval = amount and tonumber((amount:gsub(",", ""))), tonumber(interval)
            if not amount or amount <= 0 or not interval or interval < 0.5 or interval > duration then return nil end
            for _, pool in ipairs({ "magicka", "stamina" }) do
                effects[#effects + 1] = { kind = "resource", key = "skill:corpse-tether:" .. pool, pool = pool,
                    amount = amount, interval = interval, duration = duration, corpseLink = true }
            end
        end
        local result = model(effects, cast)
        result.requiresCorpse, result.consumesCorpse = true, true
        return result
    elseif family == "sacrifice" and not channeled and #hits == 0 then
        local delay = number(text, "from the ground after%s+([%d%.]+)%s+seconds")
        local duration = number(text, "energies for%s+([%d%.]+)%s+seconds")
        local bonus = number(text, "damage over time effects by%s+([%d%.]+)%%")
        local area = text:find("third cast of flame skull damages in", 1, true) ~= nil
        if not delay or delay <= 0 or delay > 5 or not duration or duration <= 0 or duration > 30
            or not bonus or bonus <= 0 or bonus > 50 or not text:find("creates a corpse on death", 1, true) then return nil end
        return model({ { kind = "buff", key = "skill:sacrifice:buff", replaceKey = "skill:sacrifice:arrival", delay = delay, duration = duration,
            trackName = area and "grave lord's sacrifice" or "sacrificial bones", necromancerOrDotBonus = bonus / 100,
            sacrificeArea = area, createsCorpse = 6 } }, cast)
    elseif family == "colossus" and not channeled and #hits == 1 then
        local duration = number(text, "major vulnerability.-for%s+([%d%.]+)%s+seconds")
        if not duration or duration < 10 or duration > 20 or not text:find("three times over 3 seconds", 1, true) then return nil end
        local amounts = { hits[1].amount, hits[1].amount, hits[1].amount }
        local pestilent = hits[1].damageType == "disease"
        if pestilent then
            local a, b, c = text:match("dealing%s+([%d,]+),%s*([%d,]+),%s*and%s+([%d,]+)%s+disease damage")
            if not a or not b or not c or not text:find("final hit always applies the diseased", 1, true) then return nil end
            amounts = { tonumber((a:gsub(",", ""))), tonumber((b:gsub(",", ""))), tonumber((c:gsub(",", ""))) }
        elseif hits[1].damageType ~= "cold" then return nil end
        local effects = {}
        for index = 1, 3 do
            effects[index] = direct({ amount = amounts[index], damageType = hits[1].damageType }, {
                targetMode = "area", delay = index, onHitDebuff = { name = "major vulnerability", duration = duration },
                statusBaseChance = pestilent and index == 3 and 1 or nil })
        end
        return model(effects, cast)
    elseif family == "core-flame" and not channeled and #hits == 1 and hits[1].damageType == "fire" then
        local fraction = text:match("restoring%s+([%d%.]+)%% of your missing magicka and stamina")
        local interval, duration = text:match("every%s+([%d%.]+)%s+seconds over%s+([%d%.]+)%s+seconds")
        fraction, interval, duration = tonumber(fraction), tonumber(interval), tonumber(duration)
        if not fraction or fraction <= 0 or fraction > 50 or not interval or interval < 0.5
            or not duration or duration < interval or duration > 10 or not text:find("when this ability completes", 1, true) then return nil end
        local effects = {}
        for _, pool in ipairs({ "magicka", "stamina" }) do
            effects[#effects + 1] = { kind = "resource", key = "skill:core-flame:" .. pool, pool = pool,
                amount = 0, missingFraction = fraction / 100, interval = interval, firstTick = 0.35,
                duration = duration + 0.35, projectOnly = true }
        end
        if text:find("and healing", 1, true) then
            local heal = number(text, "and healing%s+([%d,]+)%s+health every")
            local healInterval = number(text, "health every%s+([%d%.]+)%s+seconds")
            if not heal or heal <= 0 or healInterval ~= interval then return nil end
            effects[#effects + 1] = { kind = "hot", key = "skill:core-flame:health", amount = heal,
                healHealthScaling = true, powerScaling = false, canCrit = false, interval = interval, firstTick = 0.35,
                duration = duration + 0.35, projectOnly = true }
        end
        effects[#effects + 1] = direct(hits[1], { targetMode = "area", delay = duration, replaceKey = "skill:core-flame:blast" })
        local result = model(effects, cast)
        result.replacePending = { "skill:core-flame:blast" }
        result.replaceEffects = { "skill:core-flame:magicka", "skill:core-flame:stamina", "skill:core-flame:health" }
        return result
    end
    if family == "chains" and not channeled and #hits == 1 and hits[1].damageType == "fire" then
        local berserk = number(text, "major berserk for%s+([%d%.]+)%s+seconds")
        local evasion = number(text, "major evasion for%s+([%d%.]+)%s+seconds")
        if not berserk or berserk <= 0 or berserk > 30 or not evasion or evasion <= 0 or evasion > 30
            or not text:find("applies the burning status effect", 1, true)
            or not text:find("hitting the target grants you", 1, true) then return nil end
        return model({ direct(hits[1], { targetMode = "single", statusBaseChance = 1, onHitGrants = {
            CombatCue.Effects.NamedBuff("major berserk", berserk), CombatCue.Effects.NamedBuff("major evasion", evasion) } }) }, cast)
    end
    if family == "runic-defense" and not channeled and #hits == 0 then
        local duration = number(text, "minor resolve for%s+([%d%.]+)%s+seconds")
        local heal = number(text, "heal you for%s+([%d,]+)%s+health")
        local threshold = number(text, "below%s+([%d%.]+)%% health")
        if not duration or duration < 10 or duration > 30 or not heal or heal <= 0
            or not threshold or threshold <= 0 or threshold > 100 or not text:find("minor protection is consumed", 1, true)
            or not text:find("scaling off your max health", 1, true) then return nil end
        local protection = CombatCue.Effects.NamedBuff("minor protection", duration)
        protection.key = "skill:runic-defense:protection"
        protection.lowHealthHeal = { amount = heal, threshold = threshold / 100, healthScale = true }
        if text:find("crowd control immunity", 1, true) then
            local armor = number(text, "gain%s+([%d,]+)%s+armor")
            local armorDuration = number(text, "for%s+([%d%.]+)%s+seconds%. this immunity")
            local cooldown = number(text, "immunity can occur once every%s+([%d%.]+)%s+seconds")
            if not armor or armor <= 0 or not armorDuration or armorDuration > 15 or not cooldown or cooldown < 1 or cooldown > 60 then return nil end
            protection.lowHealthHeal.armor, protection.lowHealthHeal.armorDuration = armor, armorDuration
            protection.lowHealthHeal.cooldown = cooldown
        end
        return model({ CombatCue.Effects.NamedBuff("minor resolve", duration), protection }, cast)
    end
    if family == "superheated-ward" and not channeled and #hits == 0 then
        local shield, duration = text:match("damage shield that absorbs up to%s+([%d,]+) for%s+([%d%.]+)%s+seconds")
        local cap = number(text, "capped at%s+([%d%.]+)%%%s+of the target's max health")
        shield, duration = shield and tonumber((shield:gsub(",", ""))), tonumber(duration)
        if not shield or shield <= 0 or not duration or duration <= 0 or duration > 30
            or not cap or cap <= 0 or cap > 100 or not text:find("higher of your max magicka or stamina", 1, true) then return nil end
        return model({ { kind = "shield", key = "skill:superheated-ward", amount = shield, duration = duration,
            resourceScale = true, shieldHealthCap = cap / 100 } }, cast)
    end
    if family == "pariahs-resolve" and not channeled and #hits == 0 then
        local duration = number(text, "for%s+([%d%.]+)%s+seconds")
        if duration ~= 20 or not text:find("major brutality, major endurance, and major expedition", 1, true)
            or not text:find("removes all snares and immobilizations", 1, true) then return nil end
        return model({ { kind = "buff", key = "major-brutality", trackName = "major brutality",
                namedBuff = true, powerPercent = 0.20, duration = duration },
            CombatCue.Effects.NamedBuff("major endurance", duration),
            CombatCue.Effects.NamedBuff("major expedition", duration) }, cast)
    end
    if family == "maneuver" and not channeled and #hits == 0 then
        local duration = number(text, "for%s+([%d%.]+)%s+seconds")
        local charging = id == 40215 or id == 46509 or id == 46514 or id == 46519
        local retreating = id == 40211 or id == 46497 or id == 46501 or id == 46505
        if duration ~= 8 or not (text:find("major expedition", 1, true) or text:find("major and minor expedition", 1, true))
            or charging ~= (text:find("major and minor expedition", 1, true) ~= nil)
            or retreating ~= (text:find("attacks from behind", 1, true) ~= nil) then return nil end
        local effects = { CombatCue.Effects.NamedBuff("major expedition", duration) }
        if charging then effects[#effects + 1] = CombatCue.Effects.NamedBuff("minor expedition", duration) end
        return model(effects, cast)
    end
    if family == "defensive-rune" and not channeled and #hits == 0 then
        local minutes = number(text, "yourself for%s+([%d%.]+)%s+minute")
        local stun = number(text, "stunning them after a short delay for%s+([%d%.]+)%s+seconds")
        local duration = ({ [24574] = 60, [30182] = 80, [30188] = 100, [30194] = 120 })[id]
        local expectedMinutes = ({ [24574] = 1, [30182] = 1.3, [30188] = 1.7, [30194] = 2 })[id]
        if not duration or minutes ~= expectedMinutes or stun ~= 3 or not text:find("the next enemy to attack you", 1, true)
            or not text:find("stun cannot be blocked", 1, true) then return nil end
        local result = model({ { kind = "buff", key = "skill:defensive-rune:field", duration = duration } }, cast)
        result.controlReactive = { duration = duration, stun = stun, delay = 1 }
        result.confidence = 0.2
        return result
    end
    if family == "time-stop" and #hits == 0 then
        local base = id % 10000000
        local freeze = base == 104079
        local borrowed = base == 104059
        local duration = number(text, "stunning them in place for%s+([%d%.]+)%s+seconds")
        local delay = freeze and number(text, "area over%s+([%d%.]+)%s+seconds") or nil
        if duration ~= 3 or not text:find("at the target location", 1, true)
            or (freeze and (channeled or (cast or 0) ~= 0 or delay ~= 4))
            or (not freeze and (not channeled or (cast or 0) ~= 2 or not text:find("during the channel", 1, true)))
            or (borrowed and not text:find("heal absorption", 1, true)) then return nil end
        local result = model({ { kind = "utility", amount = 0 } }, cast)
        result.control = { duration = duration, delay = freeze and 4 or 2, facing = false, ground = true }
        result.confidence = 0.2
        return result
    end
    if (family == "rune-prison" or family == "mesmerize") and not channeled and #hits == 0 then
        local duration = number(text, "stunned for%s+([%d%.]+)%s+seconds")
            or number(text, "stunning them for%s+([%d%.]+)%s+seconds")
        if duration ~= (family == "rune-prison" and 3 or 5)
            or not text:find("stun cannot be blocked", 1, true) then return nil end
        if family == "rune-prison" and not text:find("after a short duration", 1, true) then return nil end
        if family == "mesmerize" and not text:find("if they are facing your direction", 1, true) then return nil end
        local result = model({ { kind = "utility", amount = 0 } }, cast)
        result.control = { duration = duration, delay = family == "rune-prison" and 1 or 0,
            facing = family == "mesmerize" }
        result.confidence = 0.2
        return result
    end
    if family == "resurrection" and not channeled and #hits == 0 then
        local maximum = number(text, "resurrecting up to%s+([%d,]+)%s+allies")
        if maximum ~= 3 or not text:find("at the target location", 1, true) then return nil end
        local base = id % 10000000
        local renewing = base == 118367
        local restore = renewing and number(text, "restore%s+([%d,]+)%s+magicka and stamina") or 0
        if renewing and (not restore or restore <= 0 or restore > 10000) then return nil end
        if base == 118379 and not text:find("summon a blighted blastbones", 1, true) then return nil end
        local result = model({ { kind = "utility", amount = 0 } }, cast)
        result.resurrection = { maximum = maximum, restore = restore, blastbones = base == 118379 }
        result.confidence = 0.2
        return result
    end
    if family == "glyphic" and not channeled and #hits == 0 then
        local initial = number(text, "glyphic spawns at%s+([%d%.]+)%%%s+health")
        local power = number(text, "up to%s+([%d,]+)%s+weapon and spell damage")
        local heal = number(text, "heals you and your allies around it for up to%s+([%d,]+)%s+health every")
        local interval = number(text, "health every%s+([%d%.]+)%s+second")
        local duration = abilityDuration
        if not initial or initial <= 0 or initial > 100 or not power or power <= 0 or power > 1000
            or not heal or heal <= 0 or not interval or interval < 0.5 or interval > 5
            or not duration or duration < interval or duration > 30
            or not text:find("in proportion to its health", 1, true) then return nil end
        local base = id % 10000000
        local resonating = base == 193558
        local tides = base == 193794
        if resonating and not text:find("while in combat", 1, true) then return nil end
        if tides and not text:find("at full health the glyphic grants major protection", 1, true) then return nil end
        local fraction = initial / 100
        local result = model({
            { kind = "buff", key = "skill:glyphic:field", duration = duration, powerBonus = power * fraction },
            { kind = "hot", key = "skill:glyphic:healing", amount = heal * fraction, interval = interval,
                duration = duration, targetMode = "group", selfHeal = true, groupLimit = 6 }
        }, cast)
        result.glyphic = { initial = fraction, power = power, heal = heal, combatOnly = resonating, tides = tides }
        result.confidence = 0.2
        return result
    end
    if family == "domain" and not channeled and #hits == 0 then
        if not text:find("minor courage, minor fortitude, minor intellect, and minor endurance", 1, true) then return nil end
        local duration = abilityDuration and abilityDuration > 0 and abilityDuration or nil
        if not duration or duration < 10 or duration > 30 then return nil end
        local effects = {}
        for _, name in ipairs({ "minor courage", "minor fortitude", "minor intellect", "minor endurance" }) do
            effects[#effects + 1] = CombatCue.Effects.NamedBuff(name, duration)
        end
        local heal, healDuration = text:match("heals you and your allies for%s+([%d,]+)%s+health over%s+([%d%.]+)%s+seconds")
        heal, healDuration = heal and tonumber((heal:gsub(",", ""))), tonumber(healDuration)
        if heal then
            if heal <= 0 or not healDuration or healDuration < 2 or healDuration > 30 then return nil end
            effects[#effects + 1] = { kind = "hot", key = "skill:domain:healing", amount = heal / math.floor(healDuration / 2),
                interval = 2, duration = healDuration, targetMode = "group", selfHeal = true, groupLimit = 6 }
        end
        return model(effects, cast)
    end
    if family == "siphoning" and not channeled and #hits == 0 then
        if #P.BoundSlotted(id, description) ~= 1 then return nil end
        local restore = number(text, "convert health to%s+([%d,]+)%s+magicka and stamina")
        if not restore or restore <= 0 or restore > 10000 then return nil end
        local result = model({ { kind = "resource", pool = "magicka", amount = restore },
            { kind = "resource", pool = "stamina", amount = restore } }, cast)
        if id == 36908 or id == 37989 or id == 38002 or id == 38015 then
            local reduction = number(text, "cost of your next leeching strikes by%s+([%d%.]+)%%")
            if not reduction or reduction <= 0 or reduction > 20 then return nil end
            result.stackCostReduction = { key = "name:leeching strikes", pool = "health", fraction = reduction / 100 }
            result.mechanics = { { key = "name:leeching strikes", consumeAll = true } }
        end
        return result
    end
    if family == "cloak" and not channeled and #hits == 0 then
        if #P.BoundSlotted(id, description) ~= 1 then return nil end
        local dark = id == 25377 or id == 36341 or id == 36346 or id == 36351
        local disguise = id == 25380 or id == 36356 or id == 36362 or id == 36368
        if dark then
            local heal = number(text, "heal for%s+([%d,]+)%s+health")
            local interval = number(text, "health every%s+([%d%.]+)%s+second")
            local duration = number(text, "over%s+([%d%.]+)%s+seconds")
            local block = number(text, "additional%s+([%d%.]+)%% while bracing")
            if not heal or not interval or not duration or interval < 0.5 or duration < interval or duration > 30
                or not block or block <= 0 or block > 300 or not text:find("scales off your max health", 1, true) then return nil end
            return model({ { kind = "hot", key = "skill:dark-cloak:heal", trackName = "dark cloak", amount = heal,
                interval = interval, duration = duration, healHealthScaling = true, blockHealBonus = block / 100,
                phaseFromDuration = true } }, cast)
        end
        local duration = number(text, "born from shadow for%s+([%d%.]+)%s+seconds")
        local bonus = number(text, "damage done to monsters by%s+([%d%.]+)%%")
        if not duration or duration <= 0 or duration > 60 or not bonus or bonus <= 0 or bonus > 50
            or not text:find("magicka recovery is disabled", 1, true) then return nil end
        local effects = { { kind = "buff", key = "skill:born-from-shadow", trackName = "born from shadow",
            duration = duration, monsterDamageBonus = bonus / 100 } }
        if disguise then
            if not text:find("next direct damage attack will critically strike", 1, true) then return nil end
            effects[#effects + 1] = { kind = "buff", key = "skill:shadowy-disguise:crit", trackName = "shadowy disguise",
                duration = 60, guaranteedDirectCrit = true }
        end
        return model(effects, cast)
    end
    if family == "drain-power" and not channeled and #hits == 1 then
        local power = number(text, "weapon and spell damage by%s+([%d%.]+)%%")
        local duration = number(text, "weapon and spell damage by.-for%s+([%d%.]+)%s+seconds")
        if not power or power <= 0 or power > 50 or not duration or duration < 1 or duration > 60
            or not text:find("if an enemy is hit", 1, true) then return nil end
        local hit = direct(hits[1], { targetMode = "area", onHitGrants = {
            { kind = "buff", key = "major-brutality", trackName = "major brutality",
                duration = duration, powerPercent = power / 100 } } })
        if text:find("healing you and your allies", 1, true) then
            local heal, bonus = text:match("healing you and your allies for%s+([%d,]+)%s+plus%s+([%d%.]+)%% more for each enemy hit")
            heal, bonus = heal and tonumber((heal:gsub(",", ""))), tonumber(bonus)
            if not heal or heal <= 0 or not bonus or bonus <= 0 or bonus > 50 then return nil end
            hit.onHitHeal = { amount = heal, perTarget = bonus / 100, cap = 6, groupLimit = 11 }
        end
        if text:find("minor courage", 1, true) then
            local courage = number(text, "and%s+([%d,]+)%s+for")
            local cowardice = number(text, "minor cowardice applied to them for%s+([%d%.]+)%s+seconds")
            local reduction = number(text, "reducing their weapon and spell damage by%s+([%d,]+)")
            if not courage or courage <= 0 or courage > 1000 or not cowardice or cowardice > 30
                or not reduction or reduction ~= courage then return nil end
            hit.onHitGrants[#hit.onHitGrants + 1] = { kind = "buff", key = "minor-courage", trackName = "minor courage",
                duration = duration, powerBonus = courage, namedBuff = true }
            hit.onHitGrants[#hit.onHitGrants + 1] = { kind = "debuff", key = "minor-cowardice",
                trackName = "minor cowardice", duration = cowardice, target = true, targetMode = "area",
                targetPowerReduction = reduction }
        end
        return model({ hit }, cast)
    end
    if family == "inferno" and not channeled then
        local interval = number(text, "every%s+([%d%.]+)%s+seconds")
        local duration = abilityDuration
        if not interval or interval < 1 or interval > 30 or not duration or duration < interval or duration > 60
            or #P.BoundSlotted(id, description) ~= 1 then return nil end
        local cauterize = id == 32881 or id == 34088 or id == 34094 or id == 34100
        local incinerate = id == 32853 or id == 34066 or id == 34073 or id == 34080
        local name = cauterize and "cauterize" or (incinerate and "incinerate" or "inferno")
        local pulse
        if name == "cauterize" then
            local amount = number(text, "healing for%s+([%d,]+)%s+health")
            local allies = number(text, "up to%s+([%d]+)%s+nearby allies")
            if #hits ~= 0 or not amount or not allies or allies < 1 or allies > 11 then return nil end
            pulse = { kind = "hot", key = "skill:inferno:heal", trackName = name, amount = amount,
                duration = duration, interval = interval, targetMode = "lowest", groupLimit = allies,
                phaseFromDuration = true }
        else
            if #hits ~= 1 or hits[1].damageType ~= "fire" then return nil end
            local burning = number(text, "([%d%.]+)%% chance of applying burning")
            if name == "incinerate" and (not burning or burning <= 0 or burning > 100) then return nil end
            pulse = { kind = "dot", key = "skill:inferno:damage", trackName = name, amount = hits[1].amount,
                damageType = "fire", damageClass = "direct", targetMode = "area", duration = duration,
                interval = interval, statusBaseChance = burning and burning / 100 or nil, phaseFromDuration = true }
        end
        return model({ pulse }, cast)
    end
    if family == "scholarship" and not channeled and #hits == 1 then
        local interval = number(text, "pulse with power once every%s+([%d%.]+)%s+seconds")
        local duration = abilityDuration
        if not interval or interval < 1 or interval > 30 or not duration or duration < interval or duration > 60
            or not text:find("your arcanist skills", 1, true) or not text:find("generates crux if you have none", 1, true)
            or #P.BoundSlotted(id, description) ~= 1 then return nil end
        local baseId = id % 10000000
        local name = baseId == 185842 and "inspired scholarship"
            or (baseId == 183047 and "recuperative treatise" or "tome-bearer's inspiration")
        local key = "skill:scholarship:active"
        local hit = { kind = "direct", amount = hits[1].amount, damageType = hits[1].damageType,
            isProc = true, procSource = "skill proc",
            onHitMechanic = { key = "name:crux", generate = 1, cap = 3, duration = 30, onlyIfEmpty = true } }
        if name == "recuperative treatise" then
            local resource = number(text, "restores%s+([%d,]+)%s+magicka and stamina")
            if not resource or resource <= 0 or resource > 10000 then return nil end
            hit.onHitResources = { { kind = "resource", pool = "magicka", amount = resource },
                { kind = "resource", pool = "stamina", amount = resource } }
        end
        return model({ { kind = "buff", key = key, trackName = name, duration = duration,
            triggeredProc = { key = "skill:" .. name, name = name, cooldown = interval,
                trigger = { event = "damage", activeEffect = key, persistWhileActive = true, skillClass = "arcanist" },
                activeBars = { [HOTBAR_CATEGORY_PRIMARY or 1] = true, [HOTBAR_CATEGORY_BACKUP or 2] = true },
                effects = { hit } } } }, cast)
    end
    if family == "teleport" and not channeled and (#hits == 1 or #hits == 2) then
        local vulnerability = number(text, "minor vulnerability for%s+([%d%.]+)%s+seconds")
        if not vulnerability or vulnerability <= 0 or vulnerability > 60
            or not text:find("increasing their damage taken by 5%", 1, true) then return nil end
        local lotus = text:find("all enemies hit take an additional", 1, true) ~= nil
        local ambush = text:find("also grants you empower", 1, true) ~= nil
        if lotus ~= (#hits == 2) then return nil end
        local effects = { direct(hits[1], { targetMode = lotus and "area" or "single" }) }
        local debuff = CombatCue.Effects.NamedDebuff("minor vulnerability", vulnerability)
        debuff.targetMode = lotus and "area" or "single"
        effects[#effects + 1] = debuff
        if lotus then
            local duration = number(text, "damage over%s+([%d%.]+)%s+seconds")
            if not duration or duration < 1 or duration > 30 then return nil end
            effects[#effects + 1] = { kind = "dot", key = "skill:lotus-fan:dot", trackName = "lotus fan",
                target = true, targetMode = "area", amount = hits[2].amount / math.floor(duration),
                damageType = hits[2].damageType, interval = 1, duration = duration, preserveTick = true }
        elseif ambush then
            local duration = number(text, "minor berserk for%s+([%d%.]+)%s+seconds")
            if not duration or duration <= 0 or duration > 60 then return nil end
            effects[#effects + 1] = CombatCue.Effects.NamedBuff("empower", duration)
            effects[#effects + 1] = CombatCue.Effects.NamedBuff("minor berserk", duration)
        end
        return model(effects, cast)
    end
    if family == "netch" and not channeled and #hits == 0 then
        local power = number(text, "major brutality, increasing your weapon and spell damage by%s+([%d%.]+)%%")
        local interval = number(text, "every%s+([%d%.]+)%s+seconds, the netch removes")
        local bonus, bonusDuration = text:match("increase your damage done by%s+([%d%.]+)%% for%s+([%d%.]+)%s+seconds")
        bonus, bonusDuration = tonumber(bonus), tonumber(bonusDuration)
        local amount, pool, resourceDuration = text:match("restores%s+([%d,]+)%s+(%a+) to you over%s+([%d%.]+)%s+seconds")
        amount, resourceDuration = amount and tonumber((amount:gsub(",", ""))), tonumber(resourceDuration)
        local duration = resourceDuration or number(text, "for%s+([%d%.]+)%s+seconds")
        if not power or power <= 0 or power > 50 or not interval or interval < 1 or interval > 15
            or not bonus or bonus <= 0 or bonus > 20 or not bonusDuration or bonusDuration <= 0 or bonusDuration > 15
            or not duration or duration < interval or duration > 40 or not text:find("removes 1 negative effect", 1, true) then return nil end
        local effects = { { kind = "buff", key = "major-brutality", trackName = "major brutality", namedBuff = true,
            powerPercent = power / 100, duration = duration },
            { kind = "resource", key = "skill:netch:cleanse", pool = "magicka", amount = 0,
                interval = interval, duration = duration, projectOnly = true,
                netchPulse = { bonus = bonus / 100, duration = bonusDuration } } }
        if pool then
            if (pool ~= "magicka" and pool ~= "stamina") or not amount or amount <= 0 then return nil end
            effects[3] = { kind = "resource", key = "skill:netch:resource", pool = pool,
                amount = amount / duration, interval = 1, duration = duration, projectOnly = true }
        end
        return model(effects, cast)
    end
    if family == "soul-shred" and not channeled then
        local tether = id == 35460 or id == 36193 or id == 36200 or id == 36207
        local siphon = id == 35508 or id == 36172 or id == 36179 or id == 36186
        if siphon then
            local heal, hot, duration = text:match("healing for%s+([%d,]+)%s+health and an additional%s+([%d,]+)%s+health over%s+([%d%.]+)%s+seconds")
            heal, hot, duration = heal and tonumber((heal:gsub(",", ""))), hot and tonumber((hot:gsub(",", ""))), tonumber(duration)
            local vitality = number(text, "major vitality.-for%s+([%d%.]+)%s+seconds")
            if not heal or not hot or not duration or duration < 1 or duration > 15 or not vitality
                or not text:find("you and your allies", 1, true) then return nil end
            return model({ CombatCue.Effects.NamedBuff("major vitality", vitality),
                { kind = "heal", amount = heal, targetMode = "group", selfHeal = true, groupLimit = 11, groupCoverage = 0.5 },
                { kind = "hot", key = "skill:soul-siphon:heal", amount = hot / math.floor(duration),
                    interval = 1, duration = duration, targetMode = "group", selfHeal = true,
                    groupLimit = 11, groupCoverage = 0.5 } }, cast)
        end
        if not hits[1] or hits[1].damageType ~= "magic" or not text:find("stunning them", 1, true)
            or not text:find("soul leech synergy", 1, true) then return nil end
        local hit = direct(hits[1], { targetMode = "area" })
        local effects = { hit }
        if tether then
            local duration = number(text, "tethered to you for%s+([%d%.]+)%s+seconds")
            local tick = number(text, "siphon%s+([%d,]+)%s+health from them every second")
            if not duration or duration < 1 or duration > 20 or not tick or tick <= 0
                or not text:find("healing for half the damage", 1, true) then return nil end
            hit.healFromDamage = 0.5
            effects[2] = { kind = "dot", key = "skill:soul-tether:pulse", trackName = "soul tether",
                target = true, targetMode = "area", amount = tick, damageType = "magic",
                interval = 1, duration = duration, healFromDamage = 1 }
        end
        local result = model(effects, cast)
        result.soulTether = tether or nil
        return result
    end
    if family == "javelin" and not channeled and #hits == 1
        and text:find("ignores the enemy's resistances and cannot be blocked", 1, true) then
        local hit = direct(hits[1], { targetMode = "single", ignoreArmor = true })
        local rate, meters = text:match("additional%s+([%d%.]+)%% damage for every%s+([%d%.]+)%s+meter")
        rate, meters = tonumber(rate), tonumber(meters)
        local cap = number(text, "maximum of%s+([%d%.]+)%%")
        if id == 26800 or id == 26977 or id == 26980 or id == 26983 then
            if not rate or not meters or not cap or rate <= 0 or meters <= 0 or cap <= 0 or cap > 100 then return nil end
            hit.distanceBonus, hit.distanceMeters = cap / 100, cap * meters / rate
            if hit.distanceMeters > 50 then return nil end
        end
        return model({ hit }, cast)
    end
    if family == "cripple" and not channeled and (#hits == 1 or #hits == 2)
        and hits[1].damageType == "magic" then
        local duration = number(text, "magic damage over%s+([%d%.]+)%s+seconds")
        local grasp = id == 36957 or id == 37895 or id == 37904 or id == 37913
        local debilitate = id == 36943 or id == 37871 or id == 37879 or id == 37887
        if not duration or duration < 4 or duration > 30 or #hits ~= (grasp and 2 or 1)
            or (debilitate and not text:find("higher chance of applying the overcharged", 1, true)) then return nil end
        local name = grasp and "crippling grasp" or (debilitate and "debilitate" or "cripple")
        local dot = { kind = "dot", key = "skill:cripple:dot", trackName = name, target = true, targetMode = "single",
            statBehavior = "offense-snapshot",
            amount = hits[#hits].amount / math.floor(duration / 2), damageType = "magic", interval = 2, duration = duration }
        if debilitate then dot.statusBaseChance = 0.15 end
        local effects = grasp and { direct(hits[1], { targetMode = "single" }), dot } or { dot }
        return model(effects, cast)
    end
    if family == "splash" and not channeled and #hits == 2
        and hits[1].damageType == "shock" and hits[2].damageType == "shock"
        and text:find("conduit synergy", 1, true) then
        local interval = number(text, "damage to enemies in the area every%s+([%d%.]+)%s+second")
        local duration = number(text, "second.-for%s+([%d%.]+)%s+seconds")
        if not interval or interval < 0.5 or not duration or duration < interval or duration > 30 then return nil end
        return model({ { kind = "dot", key = "skill:splash:ground", targetMode = "area",
            amount = hits[1].amount, damageType = "shock", interval = interval, duration = duration } }, cast)
    end
    if family == "sweep" and not channeled and #hits == 2 and hits[1].damageType == hits[2].damageType then
        local interval, duration = text:match("damage every%s+([%d%.]+)%s+seconds for%s+([%d%.]+)%s+seconds")
        interval, duration = tonumber(interval), tonumber(duration)
        local path = number(text, "in your path will be hit for%s+([%d%.]+)%% more damage")
        local extension = number(text, "extended by%s+([%d%.]+)%s+seconds for each enemy hit")
        local crescent = id == 22139 or id == 23785 or id == 23787 or id == 23788
        local everlasting = id == 22144 or id == 23792 or id == 23793 or id == 23794
        if not interval or interval < 0.5 or not duration or duration < interval or duration > 30
            or (crescent and not path) or (everlasting and not extension)
            or (path and (path <= 0 or path > 100)) or (extension and (extension <= 0 or extension > 5)) then return nil end
        local name = crescent and "crescent sweep" or (everlasting and "everlasting sweep" or "radial sweep")
        local pulse = { kind = "dot", key = "skill:sweep:pulse", trackName = name, target = true, targetMode = "area",
            amount = hits[2].amount, damageType = hits[2].damageType, interval = interval, duration = duration,
            durationPerTarget = extension }
        local result = model({ direct(hits[1], { targetMode = "area" }), pulse }, cast)
        if path then result.sweepPathBonus = path / 100 end
        return result
    end
    if family == "arcanist-rune" and not channeled and hits[1] and hits[1].damageType == "magic" then
        local duration = number(text, "magic damage over%s+([%d%.]+)%s+seconds")
        local baseId = id % 10000000
        local detonate, displace = baseId == 182988, baseId == 185839
        local delay = displace and number(text, "after%s+([%d%.]+)%s+seconds the rune pulses") or 0
        if not duration or duration < 4 or duration > 30 or not delay or delay > 5 or (displace and delay <= 0)
            or not text:find("runebreak synergy", 1, true) or hits[#hits].damageType ~= "cold"
            or #hits ~= (detonate and 3 or 2) then return nil end
        local name = detonate and "fulminating rune" or (displace and "rune of displacement" or "the imperfect ring")
        local ticks = math.floor(duration / 2)
        local effects = { { kind = "dot", key = "skill:arcanist-rune:dot", trackName = name, target = true,
            targetMode = "area", amount = hits[1].amount / ticks, damageType = "magic", interval = 2,
            firstTick = delay + 2, duration = duration + delay } }
        local result = model(effects, cast)
        if detonate then
            local fuse = number(text, "for%s+([%d%.]+)%s+seconds before detonating")
            local lock = number(text, "primed with fulminating rune again for%s+([%d%.]+)%s+seconds")
            if not fuse or fuse < 1 or fuse > 10 or not lock or lock < 1 or lock > 15
                or hits[2].damageType ~= "cold" then return nil end
            effects[2] = direct(hits[2], { targetMode = "area", delay = fuse, runeDetonation = true })
            result.runePrime = { key = "skill:fulminating:prime", delay = fuse, lockout = lock }
        end
        return result
    end
    if family == "eye" and not channeled and #hits == 1 and hits[1].damageType == "magic" then
        local duration = number(text, "beam that rends.-for%s+([%d%.]+)%s+seconds")
        local interval = number(text, "enemies within%s+[%d%.]+%s+meters every%s+([%d%.]+)%s+seconds")
        local growth = number(text, "beam's damage increases by%s+([%d%.]+)%%")
        local languid = id % 10000000 == 189867
        local following = id % 10000000 == 189837
        if not duration or duration < 1 or duration > 20 or not interval or interval < 0.1
            or interval > duration or (languid and (not growth or growth <= 0 or growth > 20))
            or (not languid and growth) or (following and not text:find("automatically follows", 1, true)) then return nil end
        local pulse = { kind = "dot", key = "skill:eye:beam", target = true, targetMode = "area",
            amount = hits[1].amount, damageType = "magic", duration = duration, interval = interval }
        if growth then
            local ticks = math.floor(duration / interval)
            if ticks < 2 then return nil end
            pulse.linearRampStep = growth / 100
            pulse.linearRampMax = pulse.linearRampStep * (ticks - 1)
        end
        return model({ pulse }, cast)
    end
    if family == "path" and not channeled then
        local duration = number(text, "corridor of shadows for%s+([%d%.]+)%s+seconds")
        local linger = number(text, "persists for%s+([%d%.]+)%s+seconds? after leaving the path")
        if not duration or duration < 1 or duration > 60 or not linger or linger < 0 or linger > 10
            or not text:find("major expedition", 1, true) then return nil end
        local effects = { CombatCue.Effects.NamedBuff("major expedition", duration + linger) }
        local healing = text:find("minor endurance", 1, true) and text:find("minor intellect", 1, true)
        local refreshingId = id == 36028 or id == 37800 or id == 37808 or id == 37816
        local twistingId = id == 36049 or id == 37788 or id == 37792 or id == 37796
        if (refreshingId and not healing) or (twistingId and #hits ~= 1)
            or (not refreshingId and healing) or (not twistingId and #hits ~= 0) then return nil end
        if healing then
            local amount = number(text, "heals%s+([%d,]+)%s+health to you and allies")
            local interval = number(text, "health to you and allies.-every%s+([%d%.]+)%s+second")
            if not amount or amount <= 0 or not interval or interval < 0.5 or interval > duration then return nil end
            effects[#effects + 1] = CombatCue.Effects.NamedBuff("minor endurance", duration + linger)
            effects[#effects + 1] = CombatCue.Effects.NamedBuff("minor intellect", duration + linger)
            effects[#effects + 1] = { kind = "hot", key = "skill:path:healing", amount = amount,
                interval = interval, duration = duration, targetMode = "group", selfHeal = true,
                groupLimit = 11, groupCoverage = 0.5 }
        elseif #hits == 1 then
            local interval = number(text, "damage to enemies in the target area every%s+([%d%.]+)%s+second")
            if not interval or interval < 0.5 or interval > duration then return nil end
            effects[#effects + 1] = { kind = "dot", key = "skill:path:damage", target = true, targetMode = "area",
                amount = hits[1].amount, damageType = hits[1].damageType, interval = interval, duration = duration }
        elseif #hits ~= 0 then return nil end
        return model(effects, cast)
    end
    if family == "swarm" and not channeled and (#hits == 1 or #hits == 2) then
        local duration = number(text, "damage over%s+([%d%.]+)%s+seconds")
        local vulnerability = number(text, "minor vulnerability for%s+([%d%.]+)%s+seconds")
            or (text:find("minor vulnerability for the duration", 1, true) and duration)
        if not duration or duration < 2 or duration > 60 or not vulnerability or vulnerability > 60
            or not text:find("increasing their damage taken by 5%", 1, true) then return nil end
        local growing = text:find("only have one growing swarm", 1, true) ~= nil
        local alternate = number(text, "every second cast.-([%d%.]+)%% increased damage")
        local name = growing and "growing swarm" or (alternate and "fetcher infection" or "swarm")
        local dot = { kind = "dot", key = "skill:swarm:dot", target = true, targetMode = "single",
            trackName = name, amount = hits[1].amount / math.floor(duration / 2),
            damageType = hits[1].damageType, interval = 2, duration = duration, preserveTick = true }
        local effects = { dot, CombatCue.Effects.NamedDebuff("minor vulnerability", vulnerability) }
        if growing then
            local interval = number(text, "near the carrier take.-every%s+([%d%.]+)%s+seconds")
            if #hits ~= 2 or not interval or interval < 0.5 or interval > duration then return nil end
            effects[#effects + 1] = { kind = "dot", key = "skill:swarm:nearby", target = true,
                targetMode = "area", secondaryOnly = true, trackName = name, amount = hits[2].amount,
                damageType = hits[2].damageType, interval = interval, duration = duration }
        elseif #hits ~= 1 then return nil end
        local result = model(effects, cast)
        result.replaceEffects = { "skill:swarm:dot", "skill:swarm:nearby" }
        if alternate then
            if alternate <= 0 or alternate > 200 then return nil end
            local boosted = CombatCue.State.Copy(effects)
            boosted[1].amount = boosted[1].amount * (1 + alternate / 100)
            result.mechanics = { { key = "counter:fetcher", cycle = 2 } }
            result.variants = { { requires = { { key = "counter:fetcher", count = 1 } }, effects = boosted } }
        end
        return result
    end
    if family == "solar" and not channeled and #hits == 1 then
        local pct = number(text, "damage done with class abilities by%s+([%d%.]+)%%")
        local duration = number(text, "class abilities by%s+[%d%.]+%% for%s+([%d%.]+)%s+seconds")
        if not pct or pct <= 0 or pct > 100 or not duration or duration <= 0 or duration > 60
            or not text:find("empower", 1, true) then return nil end
        local barrage = text:find("while this ability is active", 1, true) ~= nil
        local dark = text:find("major defile", 1, true) ~= nil
        local name = barrage and "solar barrage" or (dark and "dark flare" or "solar flare")
        local effects
        if barrage then
            local interval = number(text, "every%s+([%d%.]+)%s+seconds")
            if not interval or interval < 0.5 or interval > duration then return nil end
            effects = { { kind = "dot", key = "skill:solar-barrage:dot", amount = hits[1].amount,
                damageType = hits[1].damageType, interval = interval, duration = duration, targetMode = "area" } }
        else
            local hit = direct(hits[1], { targetMode = "single" })
            if dark then
                local defile = number(text, "major defile.-for%s+([%d%.]+)%s+seconds")
                if not defile or defile <= 0 or defile > 30 then return nil end
                hit.onHitDebuff = { name = "major defile", duration = defile }
            end
            effects = { hit }
        end
        effects[#effects + 1] = { kind = "buff", key = "skill:solar:class", trackName = name,
            duration = duration, classDamageBonus = pct / 100 }
        effects[#effects + 1] = CombatCue.Effects.NamedBuff("empower", duration)
        return model(effects, cast)
    end
    if family == "fossilize" and not channeled and (#hits == 0 or #hits == 1) then
        local windup = number(text, "for%s+([%d%.]+)%s+second")
        local playerStun, monsterStun = text:match("stunned for%s+([%d%.]+)%s+seconds, or%s+([%d%.]+)%s+seconds against monsters")
        playerStun, monsterStun = tonumber(playerStun), tonumber(monsterStun)
        local breachDuration = number(text, "applies minor breach and minor vulnerability for%s+([%d%.]+)%s+seconds")
            or number(text, "applies minor breach for%s+([%d%.]+)%s+seconds")
        local armor = number(text, "reducing armor by%s+([%d,]+)")
        if not windup or windup <= 0 or windup > 3 or not playerStun or playerStun <= 0 or playerStun > 15
            or not monsterStun or monsterStun <= 0 or monsterStun > 15 or not breachDuration
            or breachDuration <= 0 or breachDuration > 30 or armor ~= 2974 then return nil end
        local effects = { CombatCue.Effects.NamedDebuff("minor breach", breachDuration) }
        if text:find("minor vulnerability", 1, true) then
            if number(text, "increasing damage taken by%s+([%d%.]+)%%") ~= 5 then return nil end
            effects[#effects + 1] = CombatCue.Effects.NamedDebuff("minor vulnerability", breachDuration)
        end
        if #hits == 1 then
            local heal = number(text, "you heal for%s+([%d,]+)%s+health")
            if not heal or heal <= 0 or hits[1].damageType ~= "fire"
                or not text:find("after the stun ends", 1, true) then return nil end
            effects[#effects + 1] = direct(hits[1], { delay = windup + playerStun,
                npcDelay = windup + monsterStun, targetMode = "single", healFlatOnHit = heal,
                healOnHitBarScaling = true })
        end
        return model(effects, cast)
    end
    if family == "death-scythe" and not channeled and #hits == 1 then
        local heal, additional = text:match("heal for%s+([%d,]+) health for the first enemy hit, and an additional%s+([%d,]+) for each additional enemy")
        heal, additional = heal and tonumber((heal:gsub(",", ""))), additional and tonumber((additional:gsub(",", "")))
        if not heal then
            heal = number(text, "heal for%s+([%d,]+) health for the first enemy hit, and an additional for each additional enemy")
            if heal and text:find("setting them off balance", 1, true) then additional = heal / 3 end
        end
        if not heal or heal <= 0 or not additional or additional <= 0
            or not text:find("up to five times", 1, true)
            or not text:find("healing of this ability scales off your max health", 1, true) then return nil end
        local hit = direct(hits[1], { targetMode = "area", healFlatOnHit = heal,
            healPerAdditionalTarget = additional, healAdditionalCap = 5, healHealthScaling = true })
        local hungry = id == 118223 or id == 20118223 or id == 30118223 or id == 40118223
        local ruinous = id == 118226 or id == 20118226 or id == 30118226 or id == 40118226
        if hungry then
            local amount, interval, duration = text:match("heal for%s+([%d,]+) health every%s+([%d%.]+) seconds over%s+([%d%.]+) seconds")
            amount, interval, duration = amount and tonumber((amount:gsub(",", ""))), tonumber(interval), tonumber(duration)
            if not amount or amount <= 0 or not interval or interval < 0.1 or not duration or duration < interval or duration > 30 then return nil end
            hit.onHitGrants = { { kind = "hot", key = "skill:hungry-scythe:hot", amount = amount,
                interval = interval, duration = duration, healHealthScaling = true } }
        elseif ruinous then
            local offBalance = number(text, "off balance for%s+([%d%.]+)%s+seconds")
            if not offBalance or offBalance <= 0 or offBalance > 15 or hits[1].damageType ~= "bleed"
                or not text:find("applying the hemorrhaging status effect", 1, true) then return nil end
            hit.offBalanceDuration, hit.statusBaseChance = offBalance, 1
        end
        return model({ hit }, cast)
    end
    if family == "obsidian-shield" and not channeled and #hits == 0 then
        local selfShield = number(text, "your own damage shield absorbs%s+([%d,]+)")
        local shield = selfShield or number(text, "damage shield for you and nearby allies that absorbs%s+([%d,]+)")
        local mending, duration = text:match("major mending, increasing your healing done by%s+([%d%.]+)%% for%s+([%d%.]+)%s+seconds")
        mending, duration = tonumber(mending), tonumber(duration)
        local cap = number(text, "capped at%s+([%d%.]+)%% of the target's max health")
        local shieldDuration = abilityDuration or 6
        local fragmented = id == 32673 or id == 33875 or id == 33878 or id == 33881
        if not shield or shield <= 0 or not mending or mending <= 0 or mending > 100
            or not duration or duration <= 0 or duration > 30 or shieldDuration < 1 or shieldDuration > 30
            or (fragmented and (not cap or cap <= 0 or cap > 100
                or not text:find("higher of your max magicka or stamina", 1, true)))
            or (not fragmented and not text:find("scales off your max health", 1, true)) then return nil end
        local effect = { kind = "shield", key = "skill:obsidian:shield", amount = shield, duration = shieldDuration }
        if fragmented then effect.resourceScale, effect.shieldHealthCap = true, cap / 100
        else effect.healHealthScaling = true end
        effect.groupShield, effect.groupCoverage, effect.groupFromPlayer = true, 0.5, true
        if fragmented then effect.groupTargetHealthCap = true end
        if selfShield then
            -- Only the caster's portion explicitly scales with maximum Health.
            effect.groupFixedAmount = number(text, "damage shield for nearby allies that absorbs%s+([%d,]+)")
            if not effect.groupFixedAmount or effect.groupFixedAmount <= 0 then return nil end
        end
        local buff = CombatCue.Effects.NamedBuff("major mending", duration)
        if not buff or math.abs(buff.healingDoneBonus - mending / 100) > 0.00001 then return nil end
        local result = model({ effect, buff }, cast)
        result.estimatedGroupShield = true
        return result
    end
    if family == "magma" and not channeled and (#hits == 0 or #hits == 1) then
        local cap = number(text, "incoming damage to%s+([%d%.]+)%%")
        local duration = number(text, "for%s+([%d%.]+)%s+seconds")
        if not cap or cap <= 0 or cap > 20 or not duration or duration < 1 or duration > 60
            or not text:find("cannot generate ultimate", 1, true) then return nil end
        local corrosive = #hits == 1
        local name = corrosive and "corrosive armor" or (text:find("nearby allies", 1, true) and "magma shell" or "magma armor")
        local effects = { { kind = "buff", key = "skill:magma:armor", trackName = name, duration = duration,
            incomingHitCap = cap / 100, noUltimate = true, ignoreArmorDirect = corrosive } }
        if corrosive then
            if not text:find("direct damage attacks ignore", 1, true) or not text:find("each second", 1, true) then return nil end
            effects[2] = { kind = "dot", key = "skill:magma:heat", trackName = name, targetMode = "area",
                amount = hits[1].amount, damageType = hits[1].damageType, duration = duration, interval = 1 }
        end
        local result = model(effects, cast)
        result.refreshWindow = 2
        return result
    end
    if family == "standard" and not channeled and text:find("an ally near the standard", 1, true) then
        if text:find("dealing", 1, true) and text:find("every", 1, true) and #hits == 2 then
            local interval = number(text, "damage every%s+([%d%.]+)%s+second")
            local duration = number(text, "second for%s+([%d%.]+)%s+seconds")
            if not interval or interval < 0.1 or interval > 5 or not duration or duration < interval
                or duration > 60 or not text:find("major defile", 1, true) then return nil end
            local pulse = { kind = "dot", key = "skill:standard:pulse", target = true, targetMode = "area",
                amount = hits[1].amount, damageType = hits[1].damageType, duration = duration, interval = interval,
                onHitDebuff = { name = "major defile", duration = 3 } }
            local result = model({ pulse }, cast)
            result.refreshWindow = 2
            return result
        elseif #hits == 1 then
            local duration = number(text, "battle standard for%s+([%d%.]+)%s+seconds")
            local power = number(text, "increasing weapon and spell damage by%s+([%d,]+)")
            local reduction = number(text, "reducing damage taken by%s+([%d%.]+)%%")
            if not duration or duration < 1 or duration > 60 or not power or power <= 0
                or not reduction or reduction <= 0 or reduction > 50 then return nil end
            local might = text:find("you gain an additional", 1, true) ~= nil
            local extraPower, extraDamage, extraReduction = 0, 0, 0
            if might then
                extraPower = number(text, "([%d,]+)%s+weapon and spell damage%.") or 0
                extraDamage = number(text, "additional%s+([%d%.]+)%% damage done") or 0
                extraReduction = number(text, "([%d%.]+)%% reduced damage taken") or 0
                if extraPower <= 0 or extraDamage <= 0 or extraReduction <= 0 or reduction + extraReduction > 80 then return nil end
            end
            local name = might and "standard of might" or "dragonknight standard"
            local buff = { kind = "buff", key = "skill:standard:buff", trackName = name, duration = duration,
                powerBonus = power + extraPower, damageTakenMultiplier = 1 - (reduction + extraReduction) / 100,
                damageMultiplier = 1 + extraDamage / 100 }
            local result = model({ buff }, cast)
            result.refreshWindow = 2
            return result
        end
    end
    if family == "lash" and not channeled and #hits == 2 then
        local count = number(text, "grants%s+([%d]+)%s+stacks")
        local duration = number(text, "stacks of.-for%s+([%d%.]+)%s+seconds")
        local cooldown = number(text, "once every%s+([%d%.]+)%s+seconds")
        if not count or count < 1 or count > 10 or not duration or duration < 1 or duration > 60
            or not cooldown or cooldown < 1 or cooldown > 60 or not text:find("off balance", 1, true) then return nil end
        local flame = text:find("power lash", 1, true) ~= nil
        local key = flame and "name:power lash" or "name:volcanic whip"
        local hit = direct(hits[1], { targetMode = "single", onOffBalanceStack = {
            key = key, gate = "cooldown:" .. key, count = count, duration = duration, cooldown = cooldown } })
        local empowered = direct(hits[2], { targetMode = "area" })
        local effects, empoweredEffects = { hit }, { empowered }
        if flame then
            local heal = number(text, "healing for%s+([%d,]+)%s+health")
            local empoweredHeal = number(text, "heals for%s+([%d,]+)%s+health")
            local bonus = number(text, "([%d%.]+)%% damage done to monsters")
            local buffDuration = number(text, "damage done to monsters for%s+([%d%.]+)%s+seconds")
            if not heal or not empoweredHeal or not bonus or bonus <= 0 or bonus > 30
                or not buffDuration or buffDuration < 1 or buffDuration > 60 then return nil end
            hit.healFlatOnHit, empowered.healFlatOnHit = heal, empoweredHeal
            empoweredEffects[#empoweredEffects + 1] = { kind = "buff", key = "skill:flame-lash:monsters",
                duration = buffDuration, monsterDamageBonus = bonus / 100 }
        end
        local result = model(effects, cast)
        result.variants = { { requires = { { key = key, count = 1 } }, effects = empoweredEffects,
            mechanicsAtStart = { { key = key, consume = 1 } } } }
        return result
    end
    if family == "dragonfire" and channeled and #hits == 1 then
        local duration = number(text, "over%s+([%d%.]+)%s+seconds")
        local interval = number(text, "every%s+([%d%.]+)%s+seconds")
        local protection = number(text, "reduce your damage taken by%s+([%d%.]+)%%")
        local ramp = number(text, "each tick increases the damage dealt by%s+([%d%.]+)%%")
        local maximum = number(text, "maximum of%s+([%d%.]+)%%")
        if not duration or duration < 1 or duration > 10 or not interval or interval < 0.1 or interval > 2
            or not protection or protection < 0 or protection > 80 or not ramp or ramp <= 0 or ramp > 25
            or not maximum or maximum < ramp or maximum > 100 or not text:find("take flight", 1, true) then return nil end
        local channel = { kind = "channel", amount = hits[1].amount, damageType = hits[1].damageType,
            targetMode = "area", duration = duration, interval = interval, firstTick = interval / 2, statusEligible = true,
            rampPercent = ramp / 100, linearRampMax = maximum / 100, maximumWhen = "skill:take-flight:fury" }
        local result = model({ channel }, cast and cast > 0 and cast or duration)
        result.channelDamageTakenMultiplier = 1 - protection / 100
        return result
    elseif family == "dragonfire" and not channeled and #hits == 2 then
        local duration = number(text, "over%s+([%d%.]+)%s+seconds")
        if not duration or duration < 2 or duration > 30 then return nil end
        local hit = direct(hits[1], { targetMode = "area" })
        if text:find("applying the burning status effect", 1, true) then hit.statusBaseChance = 1 end
        if text:find("major breach", 1, true) then hit.onHitDebuff = { name = "major breach", duration = duration } end
        local dot = { kind = "dot", key = "dragonfire:dot", target = true, targetMode = "area",
            amount = hits[2].amount / math.floor(duration / 2), damageType = hits[2].damageType,
            duration = duration, interval = 2, preserveTick = true }
        return model({ hit, dot }, cast)
    elseif family == "take-flight" and not channeled and #hits == 1 then
        if id == 29012 or id == 33652 or id == 33655 or id == 33658 then
            if not text:find("to all enemies in the area", 1, true) then return nil end
            return model({ direct(hits[1], { targetMode = "area" }) }, cast)
        end
        if id == 32715 or id == 33671 or id == 33675 or id == 33679 then
            local shield, duration = text:match("damage shield that absorbs%s+([%d,]+)%s+damage for%s+([%d%.]+)%s+seconds")
            shield, duration = shield and tonumber((shield:gsub(",", ""))), tonumber(duration)
            if not shield or shield <= 0 or not duration or duration <= 0 or duration > 30
                or not text:find("scales with your max health", 1, true) then return nil end
            return model({ direct(hits[1], { targetMode = "area" }), { kind = "shield",
                key = "skill:ferocious-leap:shield", amount = shield, duration = duration, healHealthScaling = true } }, cast)
        end
        local duration = number(text, "draconic fury for%s+([%d%.]+)%s+seconds")
        local bonus = number(text, "increasing your damage done by%s+([%d%.]+)%%")
        if not duration or duration <= 0 or duration > 60 or not bonus or bonus <= 0 or bonus > 30
            or not text:find("potency doubles against monsters", 1, true) then return nil end
        return model({ direct(hits[1], { targetMode = "area" }),
            { kind = "buff", key = "skill:take-flight:fury", trackName = "take flight", duration = duration,
                damageMultiplier = 1 + bonus / 100, monsterDamageBonus = bonus / 100 } }, cast)
    end
    if family == "offering" and not channeled and #hits == 0 then
        local heal = number(text, "healing yourself or an ally in front of you for%s+([%d,]+)%s+health")
        local drain, seconds = text:match("draining%s+([%d,]+)%s+health from yourself over%s+([%d%.]+)%s+seconds")
        drain, seconds = drain and tonumber((drain:gsub(",", ""))), tonumber(seconds)
        if not heal or heal <= 0 or not drain or drain <= 0 or not seconds or seconds < 1 or seconds > 10
            or seconds % 1 ~= 0 then return nil end
        local effects = { { kind = "heal", amount = heal, targetMode = "lowest", groupLimit = 1, groupCoverage = 1 },
            { kind = "resource", key = "offering:drain", pool = "health", amount = drain / seconds, drain = true,
                interval = 1, duration = seconds } }
        if text:find("minor mending", 1, true) then
            local duration = number(text, "minor mending for%s+([%d%.]+)%s+seconds")
            if not duration or duration <= 0 or duration > 60 then return nil end
            effects[#effects + 1] = CombatCue.Effects.NamedBuff("minor mending", duration)
        end
        return model(effects, cast)
    elseif family == "dragon-blood" and not channeled and #hits == 0 then
        local initial = number(text, "heal for%s+([%d,]+)%s+health")
            or number(text, "heal yourself for%s+([%d,]+)")
        local bonus = number(text, "up to%s+([%d%.]+)%% additional healing")
        local duration = number(text, "for%s+([%d%.]+)%s+seconds")
        if not initial or initial <= 0 or not bonus or bonus <= 0 or bonus > 100 or not duration
            or duration <= 0 or duration > 60 or not (text:find("scales off your max health", 1, true)
                or text:find("healed targets gain", 1, true)) then return nil end
        local heal = { kind = "heal", amount = initial, healHealthScaling = true, missingHealthHealBonus = bonus / 100 }
        local effects = { heal }
        if text:find("healed targets gain", 1, true) then
            local ally = number(text, "nearby allies for%s+([%d,]+)%s+health")
            local buffs = { { name = "major fortitude", duration = duration }, { name = "minor courage", duration = duration } }
            if not ally or ally <= 0 or not text:find("minor courage", 1, true) then return nil end
            heal.onHealBuffs = buffs
            effects[#effects + 1] = { kind = "heal", amount = ally, healHealthScaling = true, missingHealthHealBonus = bonus / 100,
                targetMode = "group", selfHeal = false, groupLimit = 11, groupCoverage = 0.5, onHealBuffs = buffs }
        else
            effects[#effects + 1] = CombatCue.Effects.NamedBuff("major fortitude", duration)
            if text:find("minor vitality", 1, true) then
                effects[#effects + 1] = CombatCue.Effects.NamedBuff("major endurance", duration)
                effects[#effects + 1] = CombatCue.Effects.NamedBuff("minor vitality", duration)
                local extra, seconds = text:match("additional%s+([%d,]+)%s+health over%s+([%d%.]+)%s+seconds")
                extra, seconds = extra and tonumber((extra:gsub(",", ""))), tonumber(seconds)
                if not extra or not seconds or seconds < 1 or seconds > 30 then return nil end
                effects[#effects + 1] = { kind = "hot", key = "dragon-blood:hot", amount = extra / math.floor(seconds),
                    interval = 1, duration = seconds, healHealthScaling = true }
            end
        end
        return model(effects, cast)
    elseif family == "curative-beam" and channeled and #hits == 0 then
        local total = number(text, "allies in its path for%s+([%d,]+)%s+health over")
        local duration = number(text, "health over%s+([%d%.]+)%s+seconds")
        local rankId = id % 10000000
        local surge, fortune = rankId == 186200, rankId == 186193
        if not total or total <= 0 or duration ~= 4.5
            or not text:find("restore 728 magicka and stamina per crux spent", 1, true) then return nil end
        local pulse = { kind = "channel", channelHealing = true, amount = total / 13, firstTick = 0.5,
            interval = 0.333, duration = duration, targetMode = "group", selfHeal = true,
            groupLimit = 11, groupCoverage = 0.5, barScaling = true }
        if surge then
            local ramp = number(text, "up to%s+([%d%.]+)%% more")
            if ramp ~= 192 then return nil end
            pulse.rampPercent, pulse.linearRampMax = ramp / 100 / 12, ramp / 100
        elseif fortune then
            local bonus = number(text, "up to%s+([%d%.]+)%% more")
            if bonus ~= 50 then return nil end
            pulse.missingHealthHealBonus = bonus / 100
        end
        local result = model({ pulse }, duration)
        result.allowPartialChannel, result.channelCost = true, { interval = 1 }
        result.stackScaling = { key = "name:crux", perStack = 0, consumeAll = true }
        result.supportCrux = true
        return result
    elseif family == "goliath" and not channeled then
        local bonus = number(text, "max health by%s+([%d,]+)%s+for")
        local restore = number(text, "immediately restoring%s+([%d,]+)%s+health")
        local duration = number(text, "for%s+([%d%.]+)%s+seconds")
        local light = number(text, "light attacks restore%s+([%d,]+)%s+health")
        local heavy = number(text, "heavy attacks restore%s+([%d,]+)%s+health")
        local baseId = id % 10000000
        local raven = baseId == 118279
        local pummel = baseId == 118664
        if not bonus or bonus <= 0 or (not pummel and restore ~= bonus) or (pummel and restore and restore ~= bonus)
            or not duration or duration < 17 or duration > 20
            or not light or light <= 0 or not heavy or heavy <= light
            or ((raven or pummel) and #hits ~= 1) or (not raven and not pummel and #hits ~= 0)
            or (raven and hits[1].damageType ~= "magic") or (pummel and hits[1].damageType ~= "physical") then return nil end
        local effects = { { kind = "buff", key = "skill:goliath:form", duration = duration,
            goliath = { bonus = bonus, restore = restore or 0, light = light, heavy = heavy, bash = pummel and hits[1].amount or nil } } }
        if raven then effects[#effects + 1] = { kind = "dot", key = "skill:goliath:ravaging",
            target = true, targetMode = "area", amount = hits[1].amount, damageType = "magic",
            interval = 1, duration = duration, healthDamageScaling = true, healFromDamage = 1 } end
        local result = model(effects, cast)
        result.requiresGoliathInactive = true
        return result
    elseif family == "crystallized-shield" and not channeled then
        local amount = number(text, "absorbing up to%s+([%d,]+)%s+damage from 3 projectiles")
        local ultimate = number(text, "absorb a projectile you gain%s+(%d+)%s+ultimate")
        local shimmer = id == 86143 or id == 86144 or id == 86145 or id == 86146
        local slab = id == 86139 or id == 86140 or id == 86141 or id == 86142
        local hero = shimmer and number(text, "major heroism for%s+([%d%.]+)%s+seconds") or nil
        if not amount or amount <= 0 or (slab and (#hits ~= 1 or hits[1].damageType ~= "cold"))
            or (not slab and (#hits ~= 0 or ultimate ~= 2)) or (shimmer and hero ~= 6) then return nil end
        local rule = { hits = 3, ultimate = not slab and ultimate or nil, heroism = hero,
            retaliation = slab and { kind = "direct", amount = hits[1].amount, damageType = "cold" } or nil }
        return model({ { kind = "shield", key = "skill:crystallized:shield", amount = amount, duration = 6,
            projectileRule = rule } }, cast)
    elseif family == "draconic-wings" and not channeled and #hits == 0 then
        local reduction = number(text, "reducing your damage taken from projectiles by%s+([%d%.]+)%%")
            or number(text, "reducing damage taken from projectiles by%s+([%d%.]+)%% for")
        local duration = number(text, "projectiles by%s+[%d%.]+%% for%s+([%d%.]+)%s+seconds")
            or number(text, "for%s+([%d%.]+)%s+seconds, reducing damage taken from projectiles")
        local expedition = number(text, "major expedition.-for%s+([%d%.]+)%s+seconds")
        local brood = id == 21017 or id == 33753 or id == 33757 or id == 33759
        local protection = brood and number(text, "minor protection for%s+([%d%.]+)%s+seconds") or nil
        if reduction ~= 50 or duration ~= 6 or expedition ~= 4 or (brood and protection ~= 20) then return nil end
        local effects = { { kind = "buff", key = "skill:wings:projectiles", duration = duration,
            projectileTakenMultiplier = 1 - reduction / 100 }, CombatCue.Effects.NamedBuff("major expedition", expedition) }
        if brood then effects[#effects + 1] = CombatCue.Effects.NamedBuff("minor protection", protection) end
        return model(effects, cast)
    elseif family == "vibrant-shroud" and not channeled and #hits == 0 then
        local amount = number(text, "allies in the area are healed for%s+([%d,]+)%s+health")
        local vitality = number(text, "minor vitality.-by%s+([%d%.]+)%% for")
        local duration = number(text, "minor vitality.-for%s+([%d%.]+)%s+seconds")
        local maim = number(text, "major maim.-by%s+([%d%.]+)%% for")
        local maimTime = number(text, "major maim.-for%s+([%d%.]+)%s+seconds")
        if not amount or amount <= 0 or vitality ~= 6 or duration ~= 10 or maim ~= 10 or maimTime ~= 10 then return nil end
        local heal = { kind = "heal", amount = amount, targetMode = "group", selfHeal = true,
            groupLimit = 11, groupCoverage = 0.5, buffOnContact = true,
            onHealBuffs = { { name = "minor vitality", duration = duration } } }
        local debuff = CombatCue.Effects.NamedDebuff("major maim", maimTime)
        debuff.key = "skill:shroud:maim"
        return model({ heal, debuff }, cast)
    elseif family == "negate-field" and not channeled then
        local baseDuration = ({ [27706] = 9, [29833] = 10, [29839] = 11, [29844] = 12 })[id]
        if baseDuration then
            local duration = number(text, "globe of magic suppression for%s+([%d%.]+)%s+seconds")
            if duration ~= baseDuration or #hits ~= 0
                or not text:find("enemies within the globe are stunned", 1, true)
                or not text:find("enemy players will be silenced", 1, true) then return nil end
            -- The tooltip does not specify stun duration. Credit one short
            -- NPC control window and leave area suppression unscored.
            local result = model({ { kind = "utility", amount = 0 } }, cast)
            result.control = { duration = 3, delay = 0, facing = false, ground = true, npcOnly = true }
            result.confidence = 0.2
            return result
        end
        local heal = id == 28348 or id == 29867 or id == 29874 or id == 29881
        local interval = number(text, "every%s+([%d%.]+)%s+second")
        if interval ~= 1 or not text:find("globe of magic suppression for 12 seconds", 1, true) then return nil end
        if heal then
            local amount = number(text, "heals you and your allies for%s+([%d,]+)%s+health")
            if not amount or amount <= 0 or #hits ~= 0 then return nil end
            return model({ { kind = "hot", key = "skill:negate:healing", amount = amount, duration = 12,
                interval = interval, targetMode = "group", selfHeal = true, groupLimit = 11, groupCoverage = 0.5,
                barScaling = true } }, cast)
        end
        local amount = number(text, "damages enemies for%s+([%d,]+)%s+magic damage")
        if not amount or amount <= 0 or #hits > 1 then return nil end
        return model({ { kind = "dot", key = "skill:negate:damage", amount = amount, damageType = "magic",
            duration = 12, interval = interval, target = true, targetMode = "area" } }, cast)
    elseif family == "gibbering-shield" and not channeled and #hits == 0 then
        local fraction = number(text, "absorbs%s+([%d%.]+)%% of all damage")
        local duration = number(text, "of all damage for%s+([%d%.]+)%s+seconds")
        local amount = number(text, "max of%s+([%d,]+)%s+damage")
        local shelter = id == 192380 or id == 20192380 or id == 30192380 or id == 40192380
        local release = number(text, "damage absorbed as magic damage.-over%s+([%d%.]+)%s+seconds")
        if fraction ~= 60 or duration ~= 10 or not amount or amount <= 0
            or not (text:find("scaling off your max health", 1, true) or text:find("scale off your max health", 1, true))
            or (shelter and not text:find("when the shield absorbs damage", 1, true))
            or (not shelter and release ~= 10) then return nil end
        return model({ { kind = "shield", key = "skill:gibbering:shield", amount = amount, duration = duration,
            healHealthScaling = true, powerScaling = false, absorbFraction = fraction / 100,
            absorbExplosion = not shelter and 1 or nil, absorbExplosionDuration = not shelter and release or nil } }, cast)
    elseif family == "volcanic-ward" and not channeled and #hits == 0 then
        local amount = number(text, "shield that absorbs up to%s+([%d,]+)%s+for")
        local duration = number(text, "absorbs up to%s+[%d,]+%s+for%s+([%d%.]+)%s+seconds")
        local reduction = number(text, "next instance of damage taken by%s+([%d%.]+)%%")
        local heal = number(text, "healing them for%s+([%d,]+)%s+health")
        local cap = number(text, "shield is capped at%s+([%d%.]+)%%")
        if not amount or amount <= 0 or duration ~= 6 or reduction ~= 10 or not heal or heal <= 0 or cap ~= 50
            or not text:find("higher of your max magicka or stamina", 1, true)
            or not text:find("when the shield ends", 1, true) then return nil end
        return model({ { kind = "shield", key = "skill:volcanic-ward:shield", amount = amount, duration = duration,
            resourceScale = true, shieldHealthCap = cap / 100, nextHitReduction = reduction / 100,
            endHeal = { kind = "heal", amount = heal, resourceScale = true, powerScaling = false } } }, cast)
    elseif family == "hearthfire" and not channeled and #hits == 0 then
        local fire = id == 20779 or id == 33783 or id == 33790 or id == 33797
        local home = id == 32710 or id == 33804 or id == 33810 or id == 33816
        local amount = number(text, "for%s+([%d,]+)%s+health every")
        local interval = number(text, "every%s+([%d%.]+)%s+second")
        local duration = number(text, "for%s+([%d%.]+)%s+seconds")
        local recovery = number(text, "increasing health recovery by%s+([%d%.]+)%%")
        local ultimate = number(text, "generating%s+([%d,]+)%s+ultimate")
        local cadence = number(text, "ultimate every%s+([%d%.]+)%s+seconds")
        if not amount or amount <= 0 or interval ~= 1 or duration ~= 15 or recovery ~= 15 or ultimate ~= 1 or cadence ~= 1.5
            or not text:find("minor fortitude and minor heroism", 1, true) then return nil end
        local buffTime = fire and 15 or 1.5
        local hot = { kind = "hot", key = "skill:hearthfire:ground", amount = amount, interval = interval, duration = duration,
            targetMode = "group", selfHeal = true, groupLimit = 11, groupCoverage = 0.5, buffOnContact = true,
            onHealBuffs = { { name = "minor fortitude", duration = buffTime }, { name = "minor heroism", duration = buffTime } } }
        if fire then
            local bonus = number(text, "healing increases by%s+([%d%.]+)%% if you are in the area")
            if bonus ~= 50 then return nil end
            hot.selfHealBonus = bonus / 100
        elseif home then
            if not text:find("scaling off your max health", 1, true)
                or not text:find("you gain major protection while inside", 1, true)
                or number(text, "damage taken by%s+([%d%.]+)%%") ~= 10 then return nil end
            hot.healHealthScaling, hot.powerScaling = true, false
            hot.onSelfHealBuffs = { { name = "major protection", duration = 1.5 } }
        end
        return model({ hot }, cast)
    elseif family == "chakram" and not channeled then
        local rankId = id % 10000000
        local destiny, tidal = rankId == 186207, rankId == 186209
        local amount = number(text, "shield that absorbs%s+([%d,]+)%s+damage")
        local duration = number(text, "damage for%s+([%d%.]+)%s+seconds")
        if #hits ~= 0 or not amount or amount <= 0 or duration ~= 6
            or not text:find("discs prefer", 1, true) then return nil end
        local shield = { kind = "shield", key = "skill:chakram:shield", amount = amount, duration = duration }
        local result = model({ shield }, cast)
        if destiny then
            local bonus = number(text, "new shield that is%s+([%d%.]+)%% stronger")
            if bonus ~= 30 or not text:find("generate crux", 1, true) then return nil end
            shield.recastMultiplier = 1 + bonus / 100
            result.mechanics = { { key = "name:crux", generate = 1, cap = 3, duration = 30 } }
            result.supportCrux = true
        elseif tidal then
            local fraction = number(text, "heal for%s+([%d%.]+)%% of the shield's remaining strength")
            local interval = number(text, "strength every%s+([%d%.]+)%s+second")
            if fraction ~= 33 or interval ~= 1 or not text:find("per crux spent", 1, true) then return nil end
            result.stackScaling = { key = "name:crux", perStack = 0, consumeAll = true }
            result.tidalPerCrux, result.supportCrux = fraction / 100, true
        end
        return result
    elseif family == "guardian-special" and not channeled then
        local wild = id >= 85990 and id <= 85993
        local eternal = id >= 85986 and id <= 85989
        local cost = number(text, "for%s+([%d,]+)%s+ultimate")
        local amount, damageType = text:match("maul an enemy for%s+([%d,]+)%s+(%a+) damage")
        local bonus = number(text, "deals%s+([%d%.]+)%% more damage")
        local threshold = number(text, "below%s+([%d%.]+)%% health")
        if cost ~= 75 or not amount or damageType ~= (wild and "bleed" or "magic")
            or bonus ~= (eternal and 150 or 100) or threshold ~= 25
            or not text:find("rouse a grizzly", 1, true) then return nil end
        local effect = { kind = "direct", amount = tonumber((amount:gsub(",", ""))), damageType = damageType,
            pet = true, petFamily = "guardian", execute = { threshold = threshold / 100, maxMultiplier = 1 + bonus / 100, step = true },
            barScaling = true, applyConditionalChampion = true, applyConditionalSets = true }
        local result = model({ effect }, 0)
        result.guardianCost, result.costs = cost, { ultimate = cost }
        return result
    elseif family == "pet-tormentor" and not channeled then
        local cost = number(text, "special ability for%s+([%d,]+)%s+magicka")
        local bonus = number(text, "deal%s+([%d%.]+)%% more damage")
        local threshold = number(text, "above%s+([%d%.]+)%% health")
        local duration = number(text, "health for%s+([%d%.]+)%s+seconds")
        if cost ~= 2700 or bonus ~= 60 or threshold ~= 50 or duration ~= 20
            or not text:find("until killed or unsummoned", 1, true) then return nil end
        local effect = { kind = "buff", key = "skill:tormentor:empower", duration = duration,
            tormentorMultiplier = 1 + bonus / 100 }
        local result = model({ effect }, 0)
        result.petSpecialCost, result.costs, result.requiresObservedPet = cost, { magicka = cost }, "tormentor"
        return result
    elseif family == "pet-pulse" and not channeled then
        local volatile = id == 23316 or id == 30664 or id == 30669 or id == 30674
        local cost = number(text, "special ability for%s+([%d,]+)%s+magicka")
        local amount, damageType = text:match("dealing%s+([%d,]+)%s+(shock) damage every")
        local interval = number(text, "damage every%s+([%d%.]+)%s+seconds")
        local duration = number(text, "seconds for%s+([%d%.]+)%s+seconds")
        if cost ~= 3510 or not amount or not damageType or interval ~= 2 or duration ~= 20
            or not text:find("to enemies near them", 1, true)
            or (volatile and not text:find("second hit stuns", 1, true)) then return nil end
        local effect = { kind = "summon", key = "skill:familiar:pulse", amount = tonumber((amount:gsub(",", ""))),
            damageType = damageType, damageClass = "periodic", duration = duration, interval = interval,
            targetMode = "area", pet = true, barScaling = true, applyConditionalChampion = true,
            applyConditionalSets = true }
        local result = model({ effect }, 0)
        result.petSpecialCost, result.costs = cost, { magicka = cost }
        return result
    elseif family == "pet-healing" and not channeled then
        local clannfear = id == 23319 or id == 30647 or id == 30652 or id == 30657
        local matriarch = id == 24639 or id == 30618 or id == 30622 or id == 30626
        local cost = number(text, "special ability for%s+([%d,]+)%s+magicka")
        if not cost or cost ~= (clannfear and 4320 or 4590)
            or not text:find("until killed or unsummoned", 1, true) then return nil end
        local heal
        if clannfear then
            heal = number(text, "healing you for%s+([%d,]+)")
            if not text:find("clannfear for", 1, true) then return nil end
        elseif matriarch then
            if number(text, "heal%s+(%d+)%s+friendly targets") ~= 2 then return nil end
            heal = number(text, "friendly targets for%s+([%d,]+)")
        else
            heal = number(text, "heal a friendly target for%s+([%d,]+)")
        end
        if not heal or heal <= 0 then return nil end
        local effect = { kind = "heal", amount = heal, barScaling = not clannfear,
            powerScaling = not clannfear }
        if not clannfear then
            effect.targetMode, effect.groupLimit, effect.groupCoverage = "lowest", matriarch and 2 or 1, 1
        end
        local result = model({ effect }, 0)
        result.petSpecialCost, result.petHealthScaled = cost, clannfear
        result.costs = { magicka = cost }
        return result
    elseif family == "living-vines" and not channeled and #hits == 0 then
        local duration = number(text, "for%s+([%d%.]+)%s+seconds")
        local heal = number(text, "vines heal the target for%s+([%d,]+)%s+health")
        local interval = number(text, "once every%s+([%d%.]+)%s+second")
        local leech = id == 85850 or id == 93878 or id == 93879 or id == 93880
        local trellis = id == 85851 or id == 93881 or id == 93882 or id == 93883
        if duration ~= 10 or not heal or heal <= 0 or interval ~= 1
            or not text:find("each time they take damage", 1, true) then return nil end
        local endHeal = trellis and number(text, "heal the target for an additional%s+([%d,]+)%s+health") or nil
        if trellis and (not endHeal or endHeal <= 0) then return nil end
        local name = leech and "leeching vines" or (trellis and "living trellis" or "living vines")
        local effects = { { kind = "buff", key = "skill:vines:reactive", trackName = name, duration = duration,
            reactiveHeal = { amount = heal, cooldown = interval, expiry = endHeal, barScaling = true } } }
        if leech then
            if not text:find("minor lifesteal", 1, true)
                or number(text, "healing you and your allies for%s+([%d,]+)%s+health") ~= 600
                or number(text, "health every%s+([%d%.]+)%s+second") ~= 1 then return nil end
            local mark = CombatCue.Effects.NamedDebuff("minor lifesteal", duration)
            mark.vinesTargetMark, mark.replaceKey = true, "skill:vines:leech"
            effects[#effects + 1] = mark
        end
        local result = model(effects, cast)
        result.vinesSelfTarget = true
        result.replaceEffects = { "skill:vines:reactive" }
        result.replacePending = { "skill:vines:expiry", "skill:vines:leech" }
        return result
    elseif family == "rite-of-passage" and channeled and #hits == 0 then
        local amount = number(text, "allies for%s+([%d,]+)%s+health every")
        local interval = number(text, "every%s+([%d%.]+)%s+second")
        local duration = number(text, "for%s+([%d%.]+)%s+seconds")
        local remembrance = id == 22229 or id == 27401 or id == 27407 or id == 27413
        local practiced = id == 22226 or id == 27419 or id == 27423 or id == 27427
        if not amount or amount <= 0 or interval ~= 1 or not duration or duration < 4 or duration > 8
            or (not practiced and duration ~= 4) or (cast and cast > 0 and math.abs(cast - duration) > 0.2)
            or not text:find("cannot move while channeling", 1, true)
                and not text:find("immunity to all disabling effects", 1, true) then return nil end
        local effects = { { kind = "channel", channelHealing = true, amount = amount, interval = interval,
            duration = duration, targetMode = "group", selfHeal = true, groupLimit = 11, groupCoverage = 0.65, barScaling = true } }
        if remembrance then
            local protection = number(text, "major protection, reducing damage you take by%s+([%d%.]+)%%")
            local buffTime = number(text, "damage you take by%s+[%d%.]+%% for%s+([%d%.]+)%s+seconds")
            if protection ~= 10 or not buffTime or buffTime < duration or buffTime > 10 then return nil end
            local buff = CombatCue.Effects.NamedBuff("major protection", buffTime)
            buff.channelStart = true
            effects[#effects + 1] = buff
        end
        local result = model(effects, duration)
        result.allowPartialChannel = true
        return result
    elseif family == "healing-forest" and not channeled and #hits == 0 then
        local burst = number(text, "most injured friendly target for%s+([%d,]+)%s+health")
        local tick = number(text, "allies in the area for%s+([%d,]+)%s+health every")
            or number(text, "allies in the area for%s+([%d,]+)%s+every")
        local interval = number(text, "every%s+([%d%.]+)%s+second")
        local duration = number(text, "every%s+[%d%.]+%s+seconds? for%s+([%d%.]+)%s+seconds")
        local enchanted = id == 85804 or id == 93969 or id == 93970 or id == 93971
        local thicket = id == 85807 or id == 93972 or id == 93973 or id == 93974
        if not burst or burst <= 0 or not tick or tick <= 0 or interval ~= 1 or duration ~= 6 then return nil end
        local initial = { kind = "heal", amount = burst, targetMode = "lowest", groupLimit = 1, groupCoverage = 1, barScaling = true }
        if enchanted then
            local ultimate = number(text, "generate%s+([%d,]+)%s+ultimate")
            local threshold = number(text, "under%s+([%d%.]+)%% health")
            if ultimate ~= 20 or threshold ~= 50 then return nil end
            initial.lowHealUltimate, initial.lowHealThreshold = ultimate, threshold / 100
        elseif thicket then
            if not text:find("after leaving the forest", 1, true)
                or number(text, "for%s+([%d%.]+)%s+seconds after leaving the forest") ~= 4 then return nil end
        end
        return model({ initial, { kind = "hot", key = "skill:healing-forest:ground", amount = tick,
            interval = interval, duration = duration, targetMode = "group", selfHeal = true,
            groupLimit = 11, groupCoverage = 0.5, barScaling = true } }, cast)
    elseif family == "healing-seed" and not channeled and #hits == 0 then
        local bloom = number(text, "healing you and allies in the area for%s+([%d,]+)%s+health")
        local delay = number(text, "blooms after%s+([%d%.]+)%s+seconds")
        local budding = id == 85840 or id == 93805 or id == 93806 or id == 93807
        local corrupt = id == 85845 or id == 93808 or id == 93809 or id == 93810
        if not bloom or bloom <= 0 or delay ~= 6 or not text:find("harvest synergy", 1, true) then return nil end
        local effects = { { kind = "hot", key = "skill:seed:bloom", amount = bloom, interval = delay,
            firstTick = delay, duration = delay, targetMode = "group", selfHeal = true,
            groupLimit = 11, groupCoverage = 0.5, barScaling = true } }
        if budding then
            local growth = number(text, "healed for%s+([%d,]+)%s+health every")
            local interval = number(text, "health every%s+([%d%.]+)%s+second")
            if not growth or growth <= 0 or interval ~= 1
                or not text:find("activate this ability again", 1, true) then return nil end
            effects[#effects + 1] = { kind = "hot", key = "skill:seed:growth", amount = growth,
                interval = interval, duration = delay, targetMode = "group", selfHeal = true,
                groupLimit = 11, groupCoverage = 0.5, barScaling = true }
        elseif corrupt then
            if not text:find("major defile and minor cowardice", 1, true)
                or number(text, "weapon and spell damage by%s+([%d,]+)") ~= 215
                or number(text, "damage shield strength by%s+([%d%.]+)%%") ~= 12 then return nil end
            for _, name in ipairs({ "major defile", "minor cowardice" }) do
                local debuff = CombatCue.Effects.NamedDebuff(name, delay)
                debuff.seedEnemy = true
                effects[#effects + 1] = debuff
            end
        end
        local result = model(effects, cast)
        result.replaceEffects = { "skill:seed:bloom", "skill:seed:growth" }
        result.seedBloom = budding and true or nil
        return result
    elseif family == "lotus" and not channeled and #hits == 0 then
        local light = number(text, "light attacks to restore%s+([%d,]+)%s+health")
        local heavy = number(text, "fully%-charged heavy attacks to restore%s+([%d,]+)%s+health")
        local seconds = number(text, "allies for%s+([%d%.]+)%s+seconds") or number(text, "ally for%s+([%d%.]+)%s+seconds")
        local minutes = number(text, "allies for%s+([%d%.]+)%s+minute") or number(text, "ally for%s+([%d%.]+)%s+minute")
        local duration = seconds or (minutes and minutes * 60)
        local crit = number(text, "critical chance by%s+([%d%.]+)%%")
        local allies = number(text, "or%s+(%d+)%s+nearby allies") or 1
        if not light or light <= 0 or not heavy or heavy <= light or not duration or duration < 10 or duration > 60
            or crit ~= 12 or not text:find("major savagery", 1, true) or allies > 2 then return nil end
        local green = id == 85854 or id == 93909 or id == 93910 or id == 93911
        local blossom = id == 85855 or id == 93912 or id == 93913 or id == 93914
        if allies ~= (green and 2 or 1) or (green and duration ~= 20)
            or (blossom and (duration < 57 or duration > 60)) or (not green and not blossom and (duration < 17 or duration > 20)) then return nil end
        local name = green and "green lotus" or (blossom and "lotus blossom" or "lotus flower")
        return model({ { kind = "buff", key = "skill:lotus:weapon-heal", trackName = name, duration = duration,
            weaponHeal = { light = light, heavy = heavy, targets = allies } },
            CombatCue.Effects.NamedBuff("major savagery", duration) }, cast)
    elseif family == "fear" and not channeled and #hits == 0 then
        local trap = id == 37475 or id == 38080 or id == 38088 or id == 38096
        local fear = number(text, "cower in fear for%s+([%d%.]+)%s+seconds")
        local duration = number(text, "major cowardice for%s+([%d%.]+)%s+seconds")
        local reduction = number(text, "weapon and spell damage by%s+([%d,]+)")
        local arm = trap and number(text, "takes%s+([%d%.]+)%s+seconds to arm") or nil
        local lifetime = trap and number(text, "lasts for%s+([%d%.]+)%s+seconds") or nil
        local cap = trap and number(text, "up to%s+(%d+)%s+enemies") or nil
        if not fear or fear < 1 or fear > 5 or duration ~= 10 or reduction ~= 430
            or (trap and (arm ~= 2 or lifetime ~= 20 or cap ~= 6 or not text:find("when the trap is triggered", 1, true)))
            or not text:find("terrify", 1, true) and not trap then return nil end
        local debuff = CombatCue.Effects.NamedDebuff("major cowardice", duration)
        debuff.targetMode, debuff.maxTargets, debuff.delay = "area", cap, arm
        return model({ debuff }, cast)
    elseif family == "crystal-weapon" and not channeled and #hits == 2 then
        local duration = number(text, "crystals for%s+([%d%.]+)%s+seconds")
        local charges = number(text, "next%s+(%d+)%s+light or heavy attacks")
        local armor, armorTime = text:match("reduce the target's armor by%s+([%d,]+)%s+for%s+([%d%.]+)%s+seconds")
        armor, armorTime = armor and tonumber((armor:gsub(",", ""))), tonumber(armorTime)
        local window = number(text, "ability used within%s+([%d%.]+)%s+seconds costs")
        local discount = number(text, "seconds costs%s+([%d%.]+)%% less")
        if duration ~= 6 or charges ~= 3 or not armor or armor < 700 or armor > 1000 or armorTime ~= 5
            or window ~= 3 or discount ~= 10 or hits[1].damageType ~= "physical" or hits[2].damageType ~= "physical" then return nil end
        return model({ { kind = "buff", key = "skill:crystal-weapon:charges", duration = duration,
            weaponCharges = { remaining = charges, firstRemaining = 1, first = hits[1].amount, other = hits[2].amount,
                armor = armor, armorTime = armorTime } },
            { kind = "buff", key = "skill:crystal-weapon:discount", duration = window, costReduction = discount / 100,
                consumeOnNonUltimate = true, projectOnly = true } }, cast)
    elseif family == "winter-storm" and not channeled and #hits == 1 then
        local duration = number(text, "frost damage every%s+[%d%.]+%s+seconds? for%s+([%d%.]+)%s+seconds")
        local interval = number(text, "frost damage every%s+([%d%.]+)%s+seconds?")
        local northern = id >= 86113 and id <= 86116
        local permafrost = id >= 86117 and id <= 86120
        if hits[1].damageType ~= "cold" or interval ~= 1 or not duration
            or (permafrost and (duration < 10 or duration > 13)) or (not permafrost and duration ~= 8)
            or not text:find("major protection", 1, true)
            or (northern and (not text:find("battle spirit", 1, true) or not text:find("up to 9 times", 1, true)))
            or (permafrost and not text:find("chilled status effect", 1, true)) then return nil end
        local pulse = { kind = "dot", key = "skill:winter-storm:pulse", amount = hits[1].amount,
            damageType = "cold", interval = interval, duration = duration, targetMode = "area",
            skillDot = true, barScaling = true, applyConditionalChampion = true,
            statusBaseChance = permafrost and 1 or nil }
        local effects = { pulse, CombatCue.Effects.NamedBuff("major protection", duration) }
        if northern then
            effects[3] = { kind = "buff", key = "skill:northern-storm:ramp", duration = 12,
                stormRamp = { step = 0.04, battleStep = 0.01, interval = 1, cap = 9 } }
        end
        return model(effects, cast)
    elseif family == "arctic-wind" and not channeled and #hits == 2 and id >= 86156 and id <= 86159 then
        local duration = number(text, "winds persist for%s+([%d%.]+)%s+seconds")
        local interval = number(text, "frost damage every%s+([%d%.]+)%s+seconds")
        if hits[1].damageType ~= "cold" or hits[2].damageType ~= "cold" or duration ~= 20 or interval ~= 2
            or not text:find("if no enemies are hit", 1, true) then return nil end
        return model({ direct(hits[1], { targetMode = "area" }),
            { kind = "dot", key = "skill:arctic-blast:pulse", amount = hits[2].amount, damageType = "cold",
                duration = duration, interval = interval, targetMode = "area", skillDot = true,
                barScaling = true, applyConditionalChampion = true } }, cast)
    elseif family == "arctic-wind" and not channeled and #hits == 0 then
        local initial = number(text, "instantly healing for%s+([%d,]+)%s+health")
        local amount, interval, duration = text:match("additional%s+([%d,]+)%s+health every%s+([%d%.]+)%s+seconds over%s+([%d%.]+)%s+seconds")
        amount, interval, duration = amount and tonumber((amount:gsub(",", ""))), tonumber(interval), tonumber(duration)
        if not initial or initial <= 0 or not amount or not interval or interval < 0.5
            or not duration or duration < interval or duration > 30 or not text:find("scales off your max health", 1, true) then return nil end
        local effects = { { kind = "heal", amount = initial, healHealthScaling = true },
            { kind = "hot", key = "arctic-wind:hot", amount = amount, interval = interval, duration = duration, healHealthScaling = true } }
        local ally = number(text, "heal a nearby ally for%s+([%d,]+)%s+health")
        if ally and ally > 0 then effects[#effects + 1] = { kind = "heal", amount = ally, healHealthScaling = true,
            targetMode = "lowest", groupLimit = 1, groupCoverage = 1, excludeSelf = true } end
        return model(effects, cast)
    elseif family == "runemend" and not channeled and #hits == 0 then
        local amount = number(text, "heal for%s+([%d,]+)%s+health three times")
        local discount = number(text, "each active crux reduces the cost of this ability by%s+([%d%.]+)%%")
        if not amount or amount <= 0 or not discount or discount <= 0 or discount > 25
            or not text:find("generate crux", 1, true) then return nil end
        local effects = {}
        for i = 1, 3 do
            effects[i] = { kind = "heal", amount = amount, targetMode = "lowest", groupLimit = 1, groupCoverage = 1,
                healTargetKey = "runemend:target", healTargetDuration = 8, useHealTarget = i > 1,
                delay = i > 1 and (i - 1) * 0.1 or nil }
        end
        if text:find("minor heroism", 1, true) then
            local threshold, duration = text:match("under%s+([%d%.]+)%% health grants them minor heroism for%s+([%d%.]+)%s+seconds")
            threshold, duration = tonumber(threshold), tonumber(duration)
            if not threshold or threshold <= 0 or threshold > 100 or not duration or duration < 1.5 or duration > 60 then return nil end
            effects[1].onHealBuffs = { { name = "minor heroism", duration = duration, below = threshold / 100 } }
        end
        if text:find("additional", 1, true) then
            local extra, duration = text:match("an additional%s+([%d,]+)%s+health over%s+([%d%.]+)%s+seconds")
            extra, duration = extra and tonumber((extra:gsub(",", ""))), tonumber(duration)
            if not extra or extra <= 0 or not duration or duration < 2 or duration > 30 then return nil end
            effects[#effects + 1] = { kind = "hot", key = "runemend:hot", amount = extra / math.floor(duration / 2),
                interval = 2, duration = duration, targetMode = "lowest", groupLimit = 1, groupCoverage = 1,
                healTargetKey = "runemend:target", healTargetDuration = 8, useHealTarget = true }
        end
        local result = model(effects, cast)
        result.stackScaling = { key = "name:crux", perStack = 0 }
        result.costPerStack = -discount / 100
        result.mechanics = { { key = "name:crux", generate = 1, cap = 3, duration = 30 } }
        return result
    elseif family == "bone-armor" and not channeled and #hits == 0 then
        local duration = number(text, "for%s+([%d%.]+)%s+seconds")
        local cooldown = number(text, "once every%s+([%d%.]+)%s+seconds")
        if not duration or duration <= 0 or duration > 60 or not cooldown or cooldown < 1 or cooldown > 60
            or not (text:find("major resolve", 1, true) or text:find("major and minor resolve", 1, true))
            or not text:find("minor resolve", 1, true) then return nil end
        local effects = { CombatCue.Effects.NamedBuff("major resolve", duration), CombatCue.Effects.NamedBuff("minor resolve", duration) }
        local discount = number(text, "spirit mender by%s+([%d%.]+)%%")
        if discount then
            if discount <= 0 or discount > 50 then return nil end
            local buff = P.SummonerCostBuff(duration, discount / 100)
            effects[#effects + 1] = buff
        end
        local result = model(effects, cast)
        result.selfCorpse = { duration = duration, cooldown = cooldown }
        return result
    elseif family == "fungal-growth" and not channeled and #hits == 0 then
        local amount = number(text, "healing you and your allies for%s+([%d,]+)%s+health")
        if not amount or amount <= 0 then return nil end
        local heal = { kind = "heal", amount = amount, targetMode = "group", selfHeal = true,
            groupLimit = 11, groupCoverage = 0.5, uncertainty = 0.5 }
        if text:find("minor intellect", 1, true) then
            local percent, duration = text:match("recovery by%s+([%d%.]+)%% for%s+([%d%.]+)%s+seconds")
            percent, duration = tonumber(percent), tonumber(duration)
            if not percent or percent ~= 15 or not duration or duration <= 0 or duration > 60
                or not text:find("minor endurance", 1, true) then return nil end
            heal.onHealBuffs = { { name = "minor intellect", duration = duration }, { name = "minor endurance", duration = duration } }
        end
        if text:find("more on allies", 1, true) then
            local percent, radius = text:match("([%d%.]+)%% more on allies that are within%s+([%d%.]+)%s+meters")
            percent, radius = tonumber(percent), tonumber(radius)
            if not percent or percent <= 0 or percent > 100 or not radius or radius <= 0 or radius > 30 then return nil end
            heal.allyHealingBonus, heal.allyNearFraction = percent / 100, 0.5
        end
        return model({ heal }, cast)
    elseif family == "rushed-ceremony" and not channeled and #hits == 0 then
        local amount = number(text, "healing yourself or a wounded ally in front of you for%s+([%d,]+)%s+health")
        if not amount or amount <= 0 then return nil end
        local effects = { { kind = "heal", amount = amount, targetMode = "lowest", groupLimit = 1 } }
        local secondary = number(text, "heals one other injured target for%s+([%d,]+)%s+health")
        if secondary and secondary > 0 then
            effects[#effects + 1] = { kind = "heal", amount = secondary, targetMode = "lowest", groupLimit = 1,
                excludePreviousHeal = true }
        end
        if text:find("restores", 1, true) then
            local threshold, fraction = text:match("below%s+([%d%.]+)%% health restores%s+([%d%.]+)%%")
            local interval, duration = text:match("cost every%s+([%d%.]+)%s+seconds over%s+([%d%.]+)%s+seconds")
            threshold, fraction, interval, duration = tonumber(threshold), tonumber(fraction), tonumber(interval), tonumber(duration)
            if not threshold or threshold <= 0 or threshold > 100 or not fraction or fraction <= 0 or fraction > 100
                or not interval or interval < 0.5 or not duration or duration < interval or duration > 30
                or not text:find("as magicka", 1, true) then return nil end
            effects[1].refundOnHeal = { threshold = threshold / 100, fraction = fraction / 100,
                interval = interval, duration = duration, pool = "magicka", key = "skill:honor-the-dead:refund" }
        end
        return model(effects, cast)
    end
    if family == "bound-armor" and not channeled and #hits == 0 then
        local percent, duration = text:match("block mitigation by%s+([%d%.]+)%% for%s+([%d%.]+)%s+seconds")
        percent, duration = tonumber(percent), tonumber(duration)
        if not percent or percent <= 0 or percent > 100 or not duration or duration < 1 or duration > 30
            or #P.BoundSlotted(id, description) == 0 then return nil end
        local aegis = id == 24163 or id == 30437 or id == 30441 or id == 30445
        return model({ { kind = "buff", key = "skill:bound-armor:block", duration = duration,
            trackName = aegis and "bound aegis" or "bound armor", blockBonus = percent / 100 } }, cast)
    end
    if family == "lightning-form" and not channeled and #hits == 1 then
        local interval = number(text, "damage every%s+([%d%.]+)%s+seconds")
        local duration = number(text, "seconds for%s+([%d%.]+)%s+seconds")
        local growth = number(text, "up to%s+([%d%.]+)%% more damage")
        if not interval or interval < 0.1 or not duration or duration < interval or duration > 60
            or not text:find("major resolve", 1, true)
            or (hits[1].damageType ~= "shock" and hits[1].damageType ~= "physical") then return nil end
        local name = text:find("pure air", 1, true) and "hurricane"
            or (text:find("activating this grants you major expedition", 1, true) and "boundless storm" or "lightning form")
        if (name == "hurricane") ~= (growth ~= nil) then return nil end
        local pulse = { kind = "dot", key = "skill:lightning-form:pulse", trackName = name, projectOnly = true,
            amount = hits[1].amount, damageType = hits[1].damageType, duration = duration, interval = interval,
            targetMode = "area", barScaling = true, applyConditionalChampion = true, skillDot = true }
        if growth then
            local ticks = math.floor(duration / interval)
            if growth <= 0 or growth > 500 or ticks < 2 then return nil end
            pulse.linearRampMax, pulse.linearRampStep = growth / 100, growth / 100 / (ticks - 1)
        end
        local effects = { pulse, CombatCue.Effects.NamedBuff("major resolve", duration) }
        if text:find("minor expedition", 1, true) then
            effects[#effects + 1] = CombatCue.Effects.NamedBuff("minor expedition", duration)
        end
        local expedition = number(text, "major expedition.-for%s+([%d%.]+)%s+seconds")
        if expedition and expedition > 0 and expedition <= duration then
            effects[#effects + 1] = CombatCue.Effects.NamedBuff("major expedition", expedition)
        end
        return model(effects, cast)
    end
    if family == "atronach" and not channeled and #hits == 2 then
        local interval = number(text, "every%s+([%d%.]+)%s+seconds?")
        local charged = text:find("lightning storm", 1, true) ~= nil
        if not text:find("immobile storm atronach", 1, true) or not text:find("arrival deals", 1, true)
            or not abilityDuration or abilityDuration < 2 or abilityDuration > 30 or not interval
            or interval < 0.1 or interval > abilityDuration or hits[1].damageType ~= "shock"
            or hits[2].damageType ~= "shock" or (charged and not text:find("concussion status effect", 1, true)) then return nil end
        return model({ direct(hits[1], { targetMode = "area" }), {
            kind = "summon", key = "summon:storm-atronach", trackName = charged and "charged atronach"
                or (text:find("greater storm atronach", 1, true) and "greater storm atronach" or "storm atronach"),
            amount = hits[2].amount, damageType = "shock", duration = abilityDuration, interval = interval,
            targetMode = charged and "area" or "single", pet = true, damageClass = "direct",
            statusBaseChance = charged and 1 or nil, barScaling = true, applyConditionalChampion = true,
        } }, cast)
    elseif family == "bladecloak" and not channeled and #hits == 1 then
        local duration = number(text, "major evasion for%s+([%d%.]+)%s+seconds")
        local interval = number(text, "every%s+([%d%.]+)%s+seconds")
        local expedition = number(text, "major expedition for%s+([%d%.]+)%s+seconds")
        if not duration or duration < 10 or duration > 40 or interval ~= 2
            or hits[1].damageType ~= "physical" or not text:find("all enemies within", 1, true) then return nil end
        local effects = {
            { kind = "dot", key = "skill:bladecloak:pulse", amount = hits[1].amount, damageType = "physical",
                duration = duration, interval = interval, targetMode = "area", barScaling = true,
                applyConditionalChampion = true, skillDot = true },
            CombatCue.Effects.NamedBuff("major evasion", duration),
        }
        if expedition and expedition > 0 and expedition <= duration then
            effects[#effects + 1] = CombatCue.Effects.NamedBuff("major expedition", expedition)
        end
        return model(effects, cast)
    elseif family == "trap" and not channeled and #hits == 2 then
        local arm = number(text, "takes%s+([%d%.]+)%s+seconds to arm")
        local duration = number(text, "damage over%s+([%d%.]+)%s+seconds")
        if not arm or arm < 0.1 or arm > 5 or not duration or duration < 2 or duration > 60
            or not text:find("grants you minor force", 1, true) or hits[1].damageType ~= "bleed"
            or hits[2].damageType ~= "bleed" then return nil end
        local interval = 2
        local tick = { kind = "dot", key = "skill:trap:bleed", target = true, targetMode = "single",
            amount = hits[2].amount / math.floor(duration / interval), damageType = "bleed",
            duration = duration, interval = interval, preserveTick = true, skillDot = true,
            barScaling = true, applyConditionalChampion = true }
        local force = CombatCue.Effects.NamedBuff("minor force", duration)
        local hit = direct(hits[1], { delay = arm, replaceKey = "skill:trap:arm", targetMode = "single",
            onHitGrants = { tick, force }, uncertainty = 0.5 })
        local barbed = id == 40382 or id == 42727 or id == 42737 or id == 42747
        if barbed and text:find("hemorrhaging status effect", 1, true) then hit.statusBaseChance = 1 end
        local action = model({ hit }, cast)
        action.replacePending = { "skill:trap:arm" }
        return action
    elseif family == "bound-armaments" and not channeled and #hits == 1 then
        local maximum = number(text, "arm up to%s+(%d+)%s+of them")
        local interval = number(text, "every%s+([%d%.]+)%s+seconds")
        local duration = number(text, "stack of bound armaments for%s+([%d%.]+)%s+seconds")
        local cap = number(text, "up to%s+(%d+)%s+times")
        if maximum ~= 4 or duration ~= 10 or cap ~= 8 or not interval or interval < 0.1 or interval > 2
            or not text:find("at one or more stacks", 1, true) then return nil end
        local rule = P.BoundArmamentsRule(id)
        local action = model({ direct(hits[1], { targetMode = "single" }) }, cast)
        action.requires = { { key = rule.key, count = rule.required } }
        action.mechanicsAtStart = { { key = rule.key, consume = maximum } }
        action.stackVolley = { key = rule.key, maximum = maximum, interval = interval }
        return action
    elseif family == "fury" and not channeled and (#hits == 2 or #hits == 3) then
        local threshold, window = text:match("falls to or below%s+([%d%.]+)%% health within%s+([%d%.]+)%s+seconds")
        threshold, window = tonumber(threshold), tonumber(window)
        if not threshold or threshold <= 0 or threshold > 100 or not window or window < 0.1 or window > 10 then return nil end
        local area = text:find("other enemies nearby", 1, true) or text:find("all nearby enemies", 1, true)
        local explosion = direct(hits[2], { targetMode = area and "area" or "single" })
        if hits[3] then explosion.secondaryAmount = hits[3].amount end
        local hit = direct(hits[1], { targetMode = "single", onHitFury = {
            threshold = threshold / 100, window = window, explosion = explosion } })
        local refund = number(text, "restore%s+([%d,]+)%s+magicka")
        local refundWindow = number(text, "killed within%s+([%d%.]+)%s+seconds")
        if refund and refundWindow and refund > 0 and refundWindow > 0 and refundWindow <= 10 then
            hit.onHitFury.refund, hit.onHitFury.refundWindow = refund, refundWindow
        end
        return model({ hit }, cast)
    elseif family == "dive" and not channeled and #hits == 1 then
        local duration = number(text, "off balance for%s+([%d%.]+)%s+seconds")
        if not duration or duration <= 0 or duration > 15 or not text:find("more than 7 meters", 1, true) then return nil end
        local hit = direct(hits[1], { targetMode = "single" })
        if text:find("weapon and spell damage", 1, true) then
            local base = number(text, "weapon and spell damage by%s+([%d,]+)")
            local powerDuration = number(text, "damage by%s+[%d,]+ for%s+([%d%.]+)%s+seconds")
            if not base or base <= 0 or base > 5000 or not powerDuration or powerDuration <= 0 or powerDuration > 60
                or not text:find("quadruples after damaging off balance enemies", 1, true) then return nil end
            hit.onOffBalancePower = { base = base, multiplier = 4, duration = powerDuration }
        end
        local result = model({ hit }, cast)
        result.diveOffBalanceDuration = duration
        return result
    elseif (family == "sunfire" or family == "dive") and not channeled and #hits == 2 then
        local duration = number(text, "over%s+([%d%.]+)%s+seconds")
        if not duration or duration < 2 or duration > 60 then return nil end
        local area = id == 21732 or id == 24184 or id == 24187 or id == 24195
        local targetMode = area and "area" or "single"
        local effects = { direct(hits[1], { targetMode = targetMode, maxTargets = area and 3 or nil }), {
            kind = "dot", key = family .. ":dot", target = true, targetMode = targetMode,
            amount = hits[2].amount / math.floor(duration / 2), damageType = hits[2].damageType,
            duration = duration, interval = 2, preserveTick = true, maxTargets = area and 3 or nil } }
        if family == "sunfire" then
            local buff = number(text, "major savagery for%s+([%d%.]+)%s+seconds")
            if not buff or buff <= 0 or buff > 120 then return nil end
            effects[#effects + 1] = CombatCue.Effects.NamedBuff("major savagery", buff)
        end
        local result = model(effects, cast)
        if family == "dive" then
            local off = number(text, "off balance for%s+([%d%.]+)%s+seconds")
            if not off or off <= 0 or off > 15 or not text:find("more than 7 meters", 1, true) then return nil end
            result.diveOffBalanceDuration = off
        end
        return result
    elseif family == "veiled" and not channeled and #hits == 1 then
        local surprise = id == 25260 or id == 36226 or id == 36230 or id == 36234
        local hit = direct(hits[1], { targetMode = "single" })
        if surprise then
            if not text:find("guaranteed to be a critical strike", 1, true) then return nil end
            local window = number(text, "once every%s+([%d%.]+)%s+seconds")
            if not window or window <= 0 or window > 30 then return nil end
            hit.guaranteedCritWindow, hit.statusBaseChance = window, 1
        end
        return model({ hit }, cast)
    end
    if family == "caltrops" and not channeled and #hits == 1 then
        local interval = number(text, "every%s+([%d%.]+)%s+second")
        local duration = abilityDuration
        if not interval or interval < 0.1 or not duration or duration < interval or duration > 60 then return nil end
        local tick = { kind = "dot", key = "caltrops:ground", target = true, targetMode = "area",
            amount = hits[1].amount, damageType = hits[1].damageType, interval = interval, duration = duration }
        local breach = number(text, "major breach.-for%s+([%d%.]+)%s+seconds")
        if breach and breach <= 30 then tick.onHitDebuff = { name = "major breach", duration = breach } end
        return model({ tick }, cast)
    elseif family == "vigor" and not channeled and #hits == 0 then
        local raw, seconds = text:match("healing.-for%s+([%d,]+)%s+health over%s+([%d%.]+)%s+seconds")
        local amount = raw and tonumber((raw:gsub(",", "")))
        local duration = tonumber(seconds)
        if not amount or not duration or duration < 2 or duration > 30 then return nil end
        local group = text:find("nearby allies", 1, true) or text:find("you and your allies", 1, true)
        local resolving = id == 61507 or id == 63249 or id == 63252 or id == 63255
        local interval = resolving and 1 or 2
        local effects = { { kind = "hot", key = "vigor:heal", trackId = id, amount = amount / math.floor(duration / interval),
            interval = interval, duration = duration, targetMode = group and "group" or "single", selfHeal = true, groupLimit = 4 } }
        local resolve = number(text, "minor resolve.-for%s+([%d%.]+)%s+seconds")
        if resolve and resolve <= 60 then effects[#effects + 1] = CombatCue.Effects.NamedBuff("minor resolve", resolve) end
        return model(effects, cast)
    elseif family == "shards" and not channeled and #hits == 2 then
        local interval, duration = text:match("every%s+([%d%.]+)%s+seconds?%s+for%s+([%d%.]+)%s+seconds?")
        interval, duration = tonumber(interval), tonumber(duration)
        if not interval or interval < 0.1 or not duration or duration < interval or duration > 60
            or not text:find("synergy", 1, true) then return nil end
        return model({ direct(hits[1], { targetMode = "area" }), { kind = "dot", key = "shards:ground",
            target = true, targetMode = "area", amount = hits[2].amount, damageType = hits[2].damageType,
            interval = interval, duration = duration } }, cast)
    elseif family == "orb" and not channeled and #hits == 0 then
        local healing = number(text, "healing for%s+([%d,]+)%s+health every")
        local interval = number(text, "health every%s+([%d%.]+)%s+second")
        if not healing or healing < 474 or healing > 490 or interval ~= 1 or abilityDuration ~= 10
            or not text:find("to you and nearby allies", 1, true)
            or not text:find("healing combustion synergy", 1, true) then return nil end
        local result = model({ { kind = "hot", key = "orb:healing", amount = healing,
            interval = interval, duration = abilityDuration, targetMode = "group",
            selfHeal = true, groupLimit = 6, groupCoverage = 0.5 } }, cast)
        result.orbHealing = true
        return result
    elseif family == "orb" and not channeled and #hits == 2 then
        local interval = number(text, "every%s+([%d%.]+)%s+seconds?")
        local duration = number(text, "forward for%s+([%d%.]+)%s+seconds?") or abilityDuration
        if not interval or interval < 0.1 or not duration or duration < interval or duration > 60
            or not text:find("synergy", 1, true) then return nil end
        return model({ { kind = "dot", key = "orb:ground", target = true, targetMode = "area",
            amount = hits[1].amount, damageType = hits[1].damageType, interval = interval, duration = duration } }, cast)
    elseif family == "rune" and not channeled and #hits == 0 then
        local delay = number(text, "after a%s+([%d%.]+)%s+seconds?%s+delay")
        local duration = number(text, "minor vulnerability.-for%s+([%d%.]+)%s+seconds?")
        if not delay or not duration or delay > 5 or duration > 60 then return nil end
        local effects = { { kind = "debuff", key = "minor-vulnerability", replaceKey = "minor-vulnerability",
            trackName = "minor vulnerability", target = true, delay = delay, duration = duration, damageMultiplier = 1.05 } }
        if text:find("minor brittle", 1, true) then
            effects[#effects + 1] = { kind = "debuff", key = "minor-brittle", replaceKey = "minor-brittle",
                trackName = "minor brittle", target = true, delay = delay, duration = duration, targetCritBonus = 0.10 }
        end
        return model(effects, cast)
    end
    if family == "twinslashes" and not channeled and #hits == 2 then
        local duration = number(text, "damage over%s+([%d%.]+)%s+seconds")
        local heal = number(text, "heal for%s+([%d,]+)%s+health anytime")
        if not duration or duration < 2 or duration > 60 or not text:find("with each weapon", 1, true) then return nil end
        local first = direct(hits[1], { targetMode = "single" })
        local second = direct(hits[1], { targetMode = "single" })
        if text:find("hemorrhaging status effect", 1, true) then
            first.statusBaseChance, second.statusEligible = 1, false
        end
        local tick = { kind = "dot", key = "twin-slashes:bleed", target = true, trackId = id, targetMode = "single",
            amount = hits[2].amount / math.floor(duration / 2), damageType = hits[2].damageType,
            duration = duration, interval = 2, preserveTick = true }
        first.healFlatOnHit, second.healFlatOnHit, tick.healFlatOnHit = heal, heal, heal
        return model({ first, second, tick }, cast)
    elseif family == "soultrap" and not channeled and #hits == 1 then
        local duration = number(text, "damage.-over%s+([%d%.]+)%s+seconds")
        if not duration or (duration ~= 10 and duration ~= 20) or hits[1].damageType ~= "magic"
            or not text:find("if an affected enemy dies", 1, true) then return nil end
        local tick = { kind = "dot", key = "soul-trap:dot", target = true, trackId = id,
            targetMode = text:find("nearby enemies", 1, true) and "area" or "single",
            amount = hits[1].amount / math.floor(duration / 2), damageType = hits[1].damageType,
            duration = duration, interval = 2, preserveTick = true }
        local health = number(text, "heal for%s+([%d,]+)%s+health")
        local magicka = number(text, "restore%s+([%d,]+)%s+magicka")
        local stamina = number(text, "and%s+([%d,]+)%s+stamina")
        local consuming = id == 40317 or id == 43071 or id == 43077 or id == 43083
        if consuming and (not health or not magicka or not stamina or not text:find("scales off your max health", 1, true)) then return nil end
        if consuming and health and magicka and stamina then
            tick.onTargetDeath = { health = health, magicka = magicka, stamina = stamina }
        end
        return model({ tick }, cast)
    elseif family == "entropy" and not channeled and #hits == 1 then
        local duration = number(text, "damage over%s+([%d%.]+)%s+seconds")
        if not duration or duration < 2 or duration > 60 then return nil end
        local tick = { kind = "dot", key = "entropy:dot", target = true, trackId = id, targetMode = "single",
            amount = hits[1].amount / math.floor(duration / 2), damageType = hits[1].damageType,
            duration = duration, interval = 2, preserveTick = true }
        local heal, interval = text:match("healing you for%s+([%d,]+)%s+every%s+([%d%.]+)%s+seconds")
        if heal and tonumber(interval) and tonumber(interval) == 2 then tick.healFlatOnHit = tonumber((heal:gsub(",", ""))) end
        local effects = { tick }
        local power = number(text, "weapon and spell damage by%s+([%d%.]+)%%")
        local buffDuration = number(text, "major brutality.-for%s+([%d%.]+)%s+seconds")
        if power and buffDuration and buffDuration <= 120 then effects[#effects + 1] = { kind = "buff",
            key = "major-brutality", trackName = "major brutality", duration = buffDuration, powerPercent = power / 100 } end
        return model(effects, cast)
    elseif family == "curse" and not channeled and (#hits == 1 or #hits == 2) then
        local delay = number(text, "after%s+([%d%.]+)%s+seconds")
        local additional = number(text, "after an additional%s+([%d%.]+)%s+seconds")
        if not delay or delay > 30 or ((#hits == 2) ~= (additional ~= nil)) then return nil end
        local effects = { direct(hits[1], { delay = delay, replaceKey = "daedric-curse:first", targetMode = "area" }) }
        if additional then effects[#effects + 1] = direct(hits[2], { delay = delay + additional,
            replaceKey = "daedric-curse:second", targetMode = "area" }) end
        local result = model(effects, cast)
        result.replacePending, result.replaceEffects = { "daedric-curse:first", "daedric-curse:second", "daedric-prey-hit" }, { "daedric-prey" }
        return result
    elseif family == "searing" and not channeled and #hits == 2 then
        local duration = number(text, "damage over%s+([%d%.]+)%s+seconds")
        if not duration or duration < 2 or duration > 30 then return nil end
        local ramp, interval = text:match("([%d%.]+)%% more damage every%s+([%d%.]+)%s+seconds")
        ramp, interval = tonumber(ramp), tonumber(interval)
        interval = interval or 2
        if interval < 0.1 or interval > duration then return nil end
        return model({ direct(hits[1], { targetMode = "single", statusBaseChance = 1 }),
            { kind = "dot", key = "searing:dot", target = true, trackId = id, targetMode = "single", statBehavior = "offense-snapshot",
                amount = hits[2].amount / math.floor(duration / interval), damageType = hits[2].damageType,
                duration = duration, interval = interval, preserveTick = true, rampPercent = ramp and ramp / 100 or nil } }, cast)
    elseif family == "talons" and not channeled and (#hits == 2 or #hits == 3)
        and text:find("synergy", 1, true) then
        local effects = { direct(hits[1], { targetMode = "area" }) }
        local duration = number(text, "damage over%s+([%d%.]+)%s+seconds")
        if duration then
            if #hits ~= 3 or duration < 1 or duration > 30 then return nil end
            effects[#effects + 1] = { kind = "dot", key = "talons:dot", target = true, trackId = id,
                targetMode = "area", amount = hits[2].amount / math.floor(duration), damageType = hits[2].damageType,
                duration = duration, interval = 1, preserveTick = true }
        elseif #hits ~= 2 then return nil end
        return model(effects, cast)
    elseif family == "wall" and not channeled and (#hits == 1 or #hits == 2) then
        local interval = number(text, "every%s+([%d%.]+)%s+second")
        local duration = abilityDuration
        if not interval or interval < 0.1 or not duration or duration < interval or duration > 60 then return nil end
        local effects = { { kind = "dot", key = "wall:ground", targetMode = "area", amount = hits[1].amount,
            damageType = hits[1].damageType, interval = interval, duration = duration } }
        if #hits == 2 then
            effects[#effects + 1] = direct(hits[2], { delay = duration, replaceKey = "wall:explosion", targetMode = "area" })
        end
        return model(effects, cast)
    elseif family == "exchange" and not channeled and #hits == 0 then
        local health = number(text, "restore%s+([%d,]+)%s+health and")
        local instant, pool = text:match("and%s+([%d,]+)%s+(%a+)%s+instantly")
        local gradual, gradualPool, duration = text:match("additional%s+([%d,]+)%s+(%a+)%s+over%s+([%d%.]+)%s+seconds")
        local berserk = number(text, "minor berserk for%s+([%d%.]+)%s+seconds")
        local pct = number(text, "damage done by%s+([%d%.]+)%%")
        instant, gradual, duration = tonumber((tostring(instant or ""):gsub(",", ""))),
            tonumber((tostring(gradual or ""):gsub(",", ""))), tonumber(duration)
        if not health or not instant or not gradual or not duration or duration < 1 or duration > 60
            or (pool ~= "magicka" and pool ~= "stamina") or gradualPool ~= pool then return nil end
        local effects = { { kind = "heal", amount = health, canCrit = false },
            { kind = "resource", pool = pool, amount = instant },
            { kind = "resource", key = "dark-exchange:restore", pool = pool, amount = gradual / math.floor(duration),
                interval = 1, duration = duration } }
        if berserk and pct then effects[#effects + 1] = { kind = "buff", key = "minor-berserk",
            trackName = "minor berserk", duration = berserk, damageMultiplier = 1 + pct / 100 } end
        return model(effects, cast)
    elseif family == "equilibrium" and not channeled and #hits == 0 then
        local magicka = number(text, "exchange for%s+([%d,]+)%s+magicka")
        local penalty = number(text, "shield strength by%s+([%d%.]+)%%")
        local duration = number(text, "shield strength by.-for%s+([%d%.]+)%s+seconds")
        if not magicka or not penalty or not duration or penalty > 100 or duration > 30 then return nil end
        local effects = { { kind = "resource", pool = "magicka", amount = magicka },
            { kind = "buff", key = "equilibrium:penalty", duration = duration,
                healingMultiplier = 1 - penalty / 100, shieldMultiplier = 1 - penalty / 100 } }
        local armor = number(text, "resistance by%s+([%d,]+)")
        local resolve = number(text, "major resolve for%s+([%d%.]+)%s+seconds")
        if armor and resolve then effects[#effects + 1] = { kind = "buff", key = "major-resolve",
            trackName = "major resolve", duration = resolve, armorBonus = armor } end
        local reduction = number(text, "next magicka ability is reduced by%s+([%d%.]+)%%")
        local window = number(text, "next magicka ability is reduced by.-for%s+([%d%.]+)%s+seconds")
        if reduction and window and reduction <= 100 then effects[#effects + 1] = { kind = "buff",
            key = "spell-symmetry:cost", duration = window, costPool = "magicka", costReduction = reduction / 100 } end
        return model(effects, cast)
    elseif family == "poisonarrow" and not channeled and #hits == 2 then
        local duration = number(text, "damage over%s+([%d%.]+)%s+seconds")
        if not duration or duration < 2 or duration > 60 then return nil end
        local effects = { direct(hits[1], { targetMode = "single" }), { kind = "dot", key = "poison-arrow:dot", trackId = id,
            statBehavior = "offense-snapshot",
            target = true, amount = hits[2].amount / math.floor(duration / 2), damageType = hits[2].damageType,
            duration = duration, interval = 2, preserveTick = true, targetMode = "single" } }
        local threshold = number(text, "under%s+([%d%.]+)%% health")
        local bonus = number(text, "up to%s+([%d%.]+)%% more damage")
        if threshold and bonus and threshold > 0 and threshold <= 100 then
            for _, effect in ipairs(effects) do effect.execute = { threshold = threshold / 100, maxMultiplier = 1 + bonus / 100 } end
        end
        local power = number(text, "weapon and spell damage by%s+([%d%.]+)%%")
        local buffDuration = number(text, "major brutality.-for%s+([%d%.]+)%s+seconds")
        if power and buffDuration and buffDuration <= 120 then
            effects[#effects + 1] = { kind = "buff", key = "major-brutality", trackName = "major brutality",
                duration = buffDuration, powerPercent = power / 100 }
        end
        return model(effects, cast)
    elseif family == "volley" and not channeled and #hits == 1 then
        local interval = number(text, "every%s+([%d%.]+)%s+second")
        local duration = number(text, "for%s+([%d%.]+)%s+seconds")
        local delay = number(text, "after a%s+([%d%.]+)%s+second delay")
        if not interval or interval < 0.1 or not duration or duration < interval or duration > 60
            or not delay or delay < 0.1 or delay > 10 then return nil end
        return model({ { kind = "dot", key = "volley:ground", target = true, targetMode = "area",
            amount = hits[1].amount, damageType = hits[1].damageType, interval = interval,
            firstTick = delay, duration = delay + duration - interval } }, cast)
    elseif family == "strife" and not channeled and #hits == 1 then
        local heal = number(text, "healing you.-for%s+([%d%.]+)%% of the damage inflicted")
        local interval, duration = text:match("inflicted every%s+([%d%.]+)%s+seconds for%s+([%d%.]+)%s+seconds")
        interval, duration = tonumber(interval), tonumber(duration)
        local bonus, healthStep = text:match("([%d%.]+)%% more damage for every%s+([%d%.]+)%% health you have")
        bonus, healthStep = tonumber(bonus), tonumber(healthStep)
        if not heal or heal > 100 or not interval or interval < 0.1 or not duration or duration > 30
            or not bonus or not healthStep or healthStep <= 0 then return nil end
        local base = id == 33291 or id == 35927 or id == 35929 or id == 35931
        local funnel = id == 34838 or id == 35933 or id == 35937 or id == 35941
        local targets = base and 1 or (funnel and 3 or nil)
        if base and not text:find("nearby ally", 1, true)
            or funnel and not text:find("other nearby allies", 1, true) then return nil end
        return model({ direct(hits[1], { targetMode = "single", playerHealthBonus = bonus / healthStep,
            linkedHot = { fraction = heal / 100, interval = interval, duration = duration,
                targets = targets, key = "strife:healing" } }) }, cast)
    elseif family == "pounce" and not channeled and #hits == 2 then
        local brutal = id == 39105 or id == 42117 or id == 42118 or id == 42119
        local feral = id == 39104 or id == 42126 or id == 42127 or id == 42128
        local range = number(text, "when you are%s+([%d%.]+)%s+meters or closer")
        local duration = number(text, "bleed damage over%s+([%d%.]+)%s+seconds")
        local bonus = number(text, "up to%s+([%d%.]+)%% more damage")
        local threshold = number(text, "enemies under%s+([%d%.]+)%% health")
        local stamina = number(text, "restores%s+([%d,]+)%s+stamina")
        local staminaByRank = { [39104] = 185, [42126] = 190, [42127] = 195, [42128] = 200 }
        if hits[1].damageType ~= "bleed" or hits[2].damageType ~= "bleed" or range ~= 7 or duration ~= 12
            or bonus ~= 450 or threshold ~= 100 or not text:find("hemorrhaging status effect", 1, true)
            or (feral and stamina ~= staminaByRank[id]) or (not feral and stamina)
            or (brutal and number(text, "duration increases by%s+([%d%.]+)%s+seconds") ~= 10) then return nil end
        local ranged = direct(hits[1], { targetMode = brutal and "area" or "single", statusBaseChance = 1 })
        local dot = { kind = "dot", key = "skill:carnage:bleed", target = true, targetMode = brutal and "area" or "single",
            amount = hits[2].amount / (duration / 2), damageType = "bleed", duration = duration, interval = 2,
            preserveTick = true, execute = { threshold = threshold / 100, maxMultiplier = 1 + bonus / 100 } }
        if brutal then dot.extendOnRefresh, dot.maxDuration = 10, 32 end
        if feral then
            ranged.onHitResources = { { kind = "resource", pool = "stamina", amount = stamina } }
            dot.onHitResources = { { kind = "resource", pool = "stamina", amount = stamina } }
        end
        local result = model({ ranged }, cast)
        result.pounceRangedEffects, result.pounceMeleeEffects = { ranged }, { dot }
        return result
    elseif family == "claw-fury" and channeled and #hits == 1 then
        local targets = number(text, "up to%s+(%d+)%s+enemies")
        local duration = number(text, "channeled attack over%s+([%d%.]+)%s+seconds")
        local heal = number(text, "heals you for%s+([%d,]+)%s+health")
        local fury = number(text, "generates%s+([%d,]+)%s+fury")
        local bonus = number(text, "([%d%.]+)%% more damage per stack of blood hunger")
        if hits[1].damageType ~= "physical" or targets ~= 6 or duration ~= 4.7 or not cast
            or math.abs(cast - 4.666) > 0.01 or not heal or heal <= 0 or fury ~= 15 or bonus ~= 25
            or not text:find("once per second", 1, true) or not text:find("consumes all stacks when ending", 1, true)
            or not text:find("considered direct damage", 1, true) then return nil end
        local channel = { kind = "channel", amount = hits[1].amount / 13, damageType = "physical",
            duration = cast, interval = cast / 13, damageClass = "direct", targetMode = "area", maxTargets = targets,
            healHealthScaling = true, channelHitProc = { key = "skill:claw-fury:trigger", cooldown = 1, heal = heal } }
        local result = model({ channel }, cast)
        result.stackScaling = { key = "name:blood hunger", perStack = bonus / 100 }
        result.mechanics = { { key = "name:blood hunger", consumeAll = true } }
        result.allowPartialChannel = true
        return result
    elseif family == "claws" and not channeled and #hits == 3 then
        local blood = id == 58879 or id == 58901 or id == 58904 or id == 58907
        local duration = number(text, "bleed damage over%s+([%d%.]+)%s+seconds")
        local playerDuration = number(text, "bleed damage over%s+([%d%.]+)%s+seconds against players")
        local targets = number(text, "up to%s+(%d+)%s+enemies")
        local initialChance = number(text, "(%d+)%% chance of applying sundered")
        local dotChance = number(text, "(%d+)%% chance of applying hemorrhaging")
        local healPercent = number(text, "heal for%s+([%d%.]+)%% of the initial damage")
        local heal = number(text, "heal for%s+([%d,]+)%s+health with the damage over time")
        if hits[1].damageType ~= "physical" or hits[2].damageType ~= "bleed" or hits[3].damageType ~= "bleed"
            or duration ~= 10 or playerDuration ~= 6 or targets ~= 6 or initialChance ~= 15 or dotChance ~= 5
            or (blood and (healPercent ~= 40 or not heal or heal <= 0 or not text:find("blood hunger per enemy hit", 1, true)))
            or (not blood and (healPercent or heal)) then return nil end
        local first = direct(hits[1], { targetMode = "area", maxTargets = targets, statusBaseChance = initialChance / 100 })
        local dot = { kind = "dot", key = "skill:rending-claws:bleed", target = true, targetMode = "area",
            maxTargets = targets, amount = hits[2].amount / (duration / 2), damageType = "bleed",
            interval = 2, duration = duration, statusBaseChance = dotChance / 100, preserveTick = true }
        if blood then
            first.healFromDamage = healPercent / 100
            first.onHitMechanic = { key = "name:blood hunger", generate = 1, cap = 4, duration = 30, perTarget = true }
            dot.healFlatOnHit, dot.healHealthScaling = heal, true
        end
        local result = model({ first, dot }, cast)
        result.clawsNpcDot = { amount = dot.amount, duration = duration }
        result.clawsPlayerDot = { amount = hits[3].amount / (playerDuration / 2), duration = playerDuration }
        return result
    elseif family == "hircine" and not channeled and #hits == 0 then
        local rage = id == 58317 or id == 58319 or id == 58321 or id == 58323
        local fortitude = id == 58325 or id == 58329 or id == 58332 or id == 58334
        local heal = number(text, "healing you for%s+([%d,]+)%s+health")
        local stamina = number(text, "restore%s+([%d%.]+)%% stamina")
        local scaling = number(text, "increasing by up to%s+([%d%.]+)%%,?%s+based on how high your current health")
        if not heal or heal <= 0 or stamina ~= (fortitude and 12 or 10) or scaling ~= 100
            or (not rage and not text:find("scaling off your max health", 1, true)) then return nil end
        local effects = { { kind = "heal", amount = heal, healHealthScaling = not rage, powerScaling = rage } }
        effects[2] = { kind = "resource", pool = "stamina", amount = 0, healthScaledFraction = stamina / 100 }
        if rage then
            local bonus = number(text, "increasing your damage done and taken by up to%s+([%d%.]+)%%")
            local duration = number(text, "%% for%s+([%d%.]+)%s+seconds")
            local durations = { [58317] = 17, [58319] = 18, [58321] = 19, [58323] = 20 }
            if bonus ~= 12 or duration ~= durations[id] or not text:find("double fury", 1, true) then return nil end
            effects[3] = { kind = "buff", key = "skill:hircines-rage:bonus", trackName = "hircine's rage",
                duration = duration, healthScaledBonus = bonus / 100 }
        end
        return model(effects, cast)
    elseif family == "roar" and not channeled and #hits == 0 then
        local ferocious = id == 39113 or id == 42155 or id == 42156 or id == 42157
        local deafening = id == 39114 or id == 42177 or id == 42178 or id == 42179
        local fear = number(text, "fear nearby enemies for%s+([%d%.]+)%s+seconds")
        local offBalance = number(text, "off balance for%s+([%d%.]+)%s+seconds")
        local fearByRank = { [32633] = 3, [42143] = 3.3, [42144] = 3.7, [42145] = 4 }
        local deafeningDuration = { [39114] = 12, [42177] = 13, [42178] = 14, [42179] = 15 }
        if fear ~= (fearByRank[id] or 4) or offBalance ~= 7 or not text:find("blood hunger", 1, true) then return nil end
        local effects = {}
        if ferocious then
            local duration = number(text, "major courage for%s+([%d%.]+)%s+seconds")
            if duration ~= 20 or not text:find("two stacks of blood hunger", 1, true) then return nil end
            effects[1] = CombatCue.Effects.NamedBuff("major courage", duration)
        elseif deafening then
            local duration = number(text, "major cowardice and maim for%s+([%d%.]+)%s+seconds")
            if duration ~= deafeningDuration[id] then return nil end
            effects[1] = CombatCue.Effects.NamedDebuff("major cowardice", duration)
            effects[2] = CombatCue.Effects.NamedDebuff("major maim", duration)
        end
        local result = model(effects, cast)
        result.mechanics = { { key = "name:blood hunger", generate = ferocious and 2 or 1, cap = 4 } }
        return result
    elseif family == "gnash" and not channeled and #hits == 2 then
        local rip = id == 58742 or id == 58786 or id == 58790 or id == 58794
        local bloody = id == 58798 or id == 58802 or id == 58805 or id == 58808
        local hunger = number(text, "blood hunger to increase the %a+ damage done by%s+([%d%.]+)%%")
            or number(text, "blood hunger to increase the healing done by%s+([%d%.]+)%%")
        local threshold = number(text, "less than%s+([%d%.]+)%% health")
        local execute = number(text, "hit deals%s+([%d%.]+)%% more damage")
        if hits[1].damageType ~= "physical" or hits[2].damageType ~= "bleed" or hunger ~= 25
            or threshold ~= 25 or execute ~= (bloody and 200 or 125)
            or (rip and not text:find("major breach", 1, true))
            or (bloody and not text:find("50% chance", 1, true)) then return nil end
        local first = direct(hits[1], { targetMode = "single" })
        local second = direct(hits[2], { targetMode = "single", delay = 0.4,
            execute = { threshold = threshold / 100, maxMultiplier = 1 + execute / 100, step = true } })
        if rip then
            local breach = number(text, "major breach for%s+([%d%.]+)%s+seconds")
            local heal = number(text, "heals you for%s+([%d,]+)")
            if breach ~= 15 or not heal or heal <= 0 or not text:find("sundered status effect", 1, true) then return nil end
            first.statusBaseChance = 1
            first.onHitGrants = { CombatCue.Effects.NamedDebuff("major breach", breach) }
            second.healFlatOnHit, second.healHealthScaling = heal, true
            second.stackBonusIfPresent, second.stackBonusField = hunger / 100, "healFlatOnHit"
        else
            first.stackBonusIfPresent, first.stackBonusField = hunger / 100, "amount"
            if bloody then
                if not text:find("hemorrhaging status effect", 1, true) then return nil end
                second.statusBaseChance = 1
            end
        end
        local result = model({ first, second }, cast)
        result.stackScaling = { key = "name:blood hunger", perStack = 0 }
        result.mechanicsAtStart = { { key = "name:blood hunger", consume = 1 } }
        return result
    elseif family == "rapid-fire" and channeled then
        local toxic = id == 85257 or id == 86597 or id == 86600 or id == 86603
        local duration = number(text, "damage over%s+([%d%.]+)%s+seconds")
        if duration ~= 4 or cast ~= 4 or #hits ~= (toxic and 2 or 1)
            or hits[1].damageType ~= (toxic and "poison" or "physical")
            or not text:find("considered direct damage", 1, true) then return nil end
        local effects = { { kind = "channel", amount = hits[1].amount / 10, damageType = hits[1].damageType,
            duration = duration, interval = duration / 10, damageClass = "direct", statusEligible = true } }
        if toxic then
            local poison = number(text, "additional%s+[%d,]+%s+poison damage over%s+([%d%.]+)%s+seconds")
            local delay = number(text, "after a%s+([%d%.]+)%s+second delay")
            if poison ~= 8 or delay ~= 1 or hits[2].damageType ~= "poison" then return nil end
            effects[2] = { kind = "dot", key = "skill:toxic-barrage:poison", amount = hits[2].amount / poison,
                damageType = "poison", duration = poison, interval = 1, delay = delay,
                replaceKey = "skill:toxic-barrage:application", target = true, targetMode = "single" }
        end
        local result = model(effects, duration)
        result.allowPartialChannel, result.toxicBarrage = true, toxic or nil
        return result
    elseif family == "inner-fire" and not channeled and #hits >= 1 then
        local beast = id == 42060 or id == 43383 or id == 43388 or id == 43393
        local taunt = number(text, "attack you for%s+([%d%.]+)%s+seconds")
            or (beast and number(text, "minor maim and minor vulnerability for%s+([%d%.]+)%s+seconds"))
        if taunt ~= 15 or hits[1].damageType ~= (beast and "physical" or "fire")
            or not text:find("radiate synergy", 1, true)
            or (text:find("minor maim", 1, true) ~= nil) ~= beast
            or (text:find("minor vulnerability", 1, true) ~= nil) ~= beast then return nil end
        local hit = direct(hits[1], { targetMode = "single" })
        if beast then
            local duration = number(text, "minor maim and minor vulnerability for%s+([%d%.]+)%s+seconds")
            if duration ~= 15 or number(text, "damage taken by%s+([%d%.]+)%%") ~= 5 then return nil end
            hit.onHitGrants = { CombatCue.Effects.NamedDebuff("minor maim", duration),
                CombatCue.Effects.NamedDebuff("minor vulnerability", duration) }
        end
        return model({ hit, { kind = "taunt", key = "taunt", trackName = "taunt", duration = taunt, target = true } }, cast)
    elseif family == "whirlwind" and not channeled and #hits == 1 then
        local threshold = number(text, "less than%s+([%d%.]+)%% health")
        local bonus = number(text, "up to%s+([%d%.]+)%% more damage")
        local whirling = id == 38891 or id == 40717 or id == 40724 or id == 40731
        if hits[1].damageType ~= "physical" or threshold ~= 50 or bonus ~= (whirling and 100 or 33)
            or not text:find("nearby enemies", 1, true) then return nil end
        return model({ direct(hits[1], { targetMode = "area",
            execute = { threshold = threshold / 100, maxMultiplier = 1 + bonus / 100 } }) }, cast)
    elseif family == "puncture" and not channeled and #hits == 1 then
        local pierce = id == 38250 or id == 41491 or id == 41494 or id == 41497
        local ransack = id == 38256 or id == 41479 or id == 41483 or id == 41487
        local taunt = number(text, "attack you for%s+([%d%.]+)%s+seconds")
        local breach = number(text, "5948 for%s+([%d%.]+)%s+seconds")
        if hits[1].damageType ~= "physical" or taunt ~= 15 or breach ~= 15
            or not text:find("major breach", 1, true)
            or (text:find("minor breach", 1, true) ~= nil) ~= pierce
            or (text:find("minor protection", 1, true) ~= nil) ~= ransack then return nil end
        local grants = { CombatCue.Effects.NamedDebuff("major breach", breach) }
        if pierce then
            if not text:find("2974 and 5948", 1, true) then return nil end
            grants[#grants + 1] = CombatCue.Effects.NamedDebuff("minor breach", breach)
        elseif ransack then
            if number(text, "damage taken by%s+([%d%.]+)%%") ~= 5
                or number(text, "minor protection.-for%s+([%d%.]+)%s+seconds") ~= 15 then return nil end
            grants[#grants + 1] = CombatCue.Effects.NamedBuff("minor protection", 15)
        end
        return model({ direct(hits[1], { targetMode = "single", onHitGrants = grants }),
            { kind = "taunt", key = "taunt", trackName = "taunt", duration = taunt, target = true } }, cast)
    elseif family == "rune-cage" and not channeled and #hits == 1 then
        local stun = number(text, "stunned for%s+([%d%.]+)%s+seconds")
        if stun ~= 3 or hits[1].damageType ~= "magic"
            or not text:find("if the stun lasts the full duration", 1, true)
            or not text:find("cannot be blocked", 1, true) then return nil end
        local key = "skill:rune-cage:hit"
        local result = model({ direct(hits[1], { delay = stun, replaceKey = key, targetMode = "single" }) }, cast)
        result.runeCage = { delay = stun }
        result.replacePending = { key }
        return result
    elseif family == "snipe" and not channeled and #hits == 1 then
        local lethal = id == 38685 or id == 40893 or id == 40895 or id == 40897
        local focused = id == 38687 or id == 40899 or id == 40903 or id == 40907
        if hits[1].damageType ~= (lethal and "poison" or "physical") or not cast or cast <= 0 or cast > 2
            or (lethal and not text:find("poisoned status effect", 1, true))
            or (focused and not text:find("sundered status effect", 1, true)) then return nil end
        local hit = direct(hits[1], { targetMode = "single", statusBaseChance = (lethal or focused) and 1 or nil })
        if lethal then
            local duration = number(text, "minor defile.-for%s+([%d%.]+)%s+seconds")
            local reduction = number(text, "healing received and damage shield strength by%s+([%d%.]+)%%")
            if duration ~= 4 or reduction ~= 6 then return nil end
            hit.onHitGrants = { CombatCue.Effects.NamedDebuff("minor defile", duration) }
        elseif text:find("minor defile", 1, true) then return nil end
        return model({ hit }, cast)
    elseif family == "fire-rune" and not channeled then
        local volcanic = id == 40470 or id == 42311 or id == 42319 or id == 42327
        local scalding = id == 40465 or id == 42335 or id == 42342 or id == 42349
        local arm = number(text, "takes%s+([%d%.]+)%s+seconds to arm")
        local lifetime = number(text, "lasts for%s+([%d%.]+)%s+seconds")
        if arm ~= 2 or lifetime ~= 20 or #hits ~= (scalding and 2 or 1) or hits[1].damageType ~= "fire"
            or not text:find("when triggered", 1, true)
            or (volcanic and number(text, "stuns them for%s+([%d%.]+)%s+seconds") ~= 3) then return nil end
        local blastKey, dotKey = "skill:fire-rune:blast", "skill:fire-rune:apply-dot"
        local effects = { direct(hits[1], { targetMode = "area", delay = arm, replaceKey = blastKey }) }
        local replace = { blastKey }
        if scalding then
            local duration = number(text, "flame damage over%s+([%d%.]+)%s+seconds")
            if duration ~= 22 or hits[2].damageType ~= "fire" then return nil end
            effects[2] = { kind = "dot", key = "skill:fire-rune:dot", target = true, targetMode = "area",
                amount = hits[2].amount / (duration / 2), damageType = "fire", duration = duration,
                interval = 2, delay = arm, replaceKey = dotKey }
            replace[2] = dotKey
        end
        local result = model(effects, cast)
        result.replacePending, result.fireRune = replace, { arm = arm, lifetime = lifetime }
        return result
    elseif family == "arrow-spray" and not channeled then
        local acid = id == 38701 or id == 40781 or id == 40785 or id == 40789
        local bombard = id == 38705 or id == 40769 or id == 40773 or id == 40777
        if not text:find("enemies in front of you", 1, true) or #hits ~= (acid and 2 or 1)
            or hits[1].damageType ~= (acid and "poison" or "physical")
            or (bombard and number(text, "immobilized for%s+([%d%.]+)%s+seconds") ~= 4)
            or (not bombard and text:find("immobilized", 1, true)) then return nil end
        local effects = { direct(hits[1], { targetMode = "area" }) }
        if acid then
            local duration = number(text, "poison damage over%s+([%d%.]+)%s+seconds")
            if duration ~= 5 or hits[2].damageType ~= "poison" then return nil end
            effects[2] = { kind = "dot", key = "skill:acid-spray:dot", target = true, trackId = id,
                targetMode = "area", amount = hits[2].amount / duration, damageType = "poison",
                duration = duration, interval = 1 }
        end
        return model(effects, cast)
    elseif family == "detonation" and not channeled and #hits == 1 then
        local proximity = id == 61500 or id == 63296 or id == 63299 or id == 63302
        local inevitable = id == 61491 or id == 63287 or id == 63290 or id == 63293
        local delay = number(text, "explodes after%s+([%d%.]+)%s+seconds")
        local bonus = number(text, "increases the damage by%s+([%d%.]+)%%")
        if hits[1].damageType ~= "magic" or delay ~= (proximity and 8 or 4) or bonus ~= 100
            or (inevitable and not text:find("dispelled or removed early", 1, true))
            or (not inevitable and text:find("dispelled or removed early", 1, true)) then return nil end
        local key = "skill:detonation:bomb"
        local hit = direct(hits[1], { delay = delay, targetMode = "area", replaceKey = key,
            targetCountBonus = bonus / 100 })
        local result = model({ hit }, cast)
        result.replacePending, result.detonation = { key }, { delay = delay, selfBomb = proximity }
        return result
    elseif family == "hidden-blade" and not channeled then
        local shrouded = id == 38914 or id == 40613 or id == 40616 or id == 40619
        local flying = id == 38910 or id == 40622 or id == 40625 or id == 40628
        local power = number(text, "weapon and spell damage by%s+([%d%.]+)%%")
        local duration = number(text, "major brutality.-for%s+([%d%.]+)%s+seconds")
        if power ~= 20 or duration ~= (flying and 40 or 20) or #hits ~= (flying and 2 or 1)
            or hits[1].damageType ~= "physical" or not text:find("interrupted", 1, true)
            or number(text, "stunned for%s+([%d%.]+)%s+seconds") ~= 3 then return nil end
        if shrouded and number(text, "bounces up to%s+([%d]+)%s+times") ~= 3 then return nil end
        local hit = direct(hits[1], { targetMode = shrouded and "area" or "single",
            maxTargets = shrouded and 3 or nil })
        local effects = { hit, { kind = "buff", key = "major-brutality", trackName = "major brutality",
            namedBuff = true, duration = duration, powerPercent = power / 100 } }
        local result = model(effects, cast)
        if flying then
            if hits[2].damageType ~= "physical" or number(text, "marking them for%s+([%d%.]+)%s+seconds") ~= 5
                or not text:find("free of cost", 1, true) then return nil end
            hit.onHitEffect = { kind = "debuff", key = "skill:flying-blade:mark", trackName = "flying blade",
                target = true, duration = 5, damageMultiplier = 1 }
            result.flyingBlade = { jump = hits[2].amount }
        end
        return result
    elseif family == "lacerate" and not channeled and #hits == 1 then
        local duration = number(text, "bleed damage over%s+([%d%.]+)%s+seconds")
        local heal = number(text, "healing you for%s+([%d%.]+)%%%s+of the damage done")
        local thrive = id == 85179 or id == 86398 or id == 86404 or id == 86410
        if hits[1].damageType ~= "bleed" or not duration or (duration ~= 8 and duration ~= 16)
            or heal ~= 50 or not text:find("each tick applies the hemorrhaging status effect", 1, true) then return nil end
        local thrivePct = thrive and number(text, "damage done by%s+([%d%.]+)%%")
        local expected = ({ [85179] = 3, [86398] = 4, [86404] = 5, [86410] = 6 })[id]
        if thrive and (thrivePct ~= expected
            or number(text, "for%s+([%d%.]+)%s+seconds%. this effect can stack") ~= 15
            or number(text, "stack up to%s+(%d+)%s+times") ~= 6) then return nil end
        return model({ { kind = "dot", key = "skill:lacerate:bleed", trackId = id, target = true,
            targetMode = "area", amount = hits[1].amount / (duration / 2),
            damageType = "bleed", duration = duration, interval = 2, preserveTick = true,
            statusEligible = false, statusOnTick = "bleed", healFromDamage = heal / 100,
            thriveInChaos = thrivePct and thrivePct / 100 or nil } }, cast)
    elseif family == "momentum" and not channeled and #hits == 0 then
        local power = number(text, "weapon and spell damage by%s+([%d%.]+)%%")
        local recovery = number(text, "stamina recovery by%s+([%d%.]+)%%")
        local duration = number(text, "minor endurance for%s+([%d%.]+)%s+seconds")
        if not duration then
            local minutes = number(text, "minor endurance for%s+([%d%.]+)%s+minutes?")
            duration = minutes and minutes * 60
        end
        if power ~= 20 or recovery ~= 15 or not duration or duration < 27 or duration > 60
            or not text:find("minor endurance", 1, true) then return nil end
        local effects = { { kind = "buff", key = "major-brutality", trackName = "major brutality",
            namedBuff = true, duration = duration, powerPercent = power / 100 },
            CombatCue.Effects.NamedBuff("minor endurance", duration) }
        local rally = id == 38802 or id == 39896 or id == 39900 or id == 39904
        if rally then
            local heal = number(text, "heal for%s+([%d,]+)%s+health when rally ends")
            local step = number(text, "increased by%s+([%d%.]+)%% every")
            local interval = number(text, "%% every%s+([%d%.]+)%s+seconds")
            local cap = number(text, "maximum of%s+([%d%.]+)%%")
            if not heal or heal <= 0 or step ~= 20 or interval ~= 2 or cap ~= 200 or duration ~= 30 then return nil end
            effects[#effects + 1] = { kind = "heal", amount = heal, delay = duration,
                replaceKey = "skill:rally:heal", rallyEnd = true }
        elseif text:find("when rally ends", 1, true) then return nil end
        return model(effects, cast)
    elseif family == "uppercut" and not channeled and #hits == 1 then
        local hit = direct(hits[1], { targetMode = "single" })
        local effects = { hit }
        if id == 38807 or id == 40000 or id == 40004 or id == 40008 then
            local duration = number(text, "major berserk and empower for%s+([%d%.]+)%s+seconds")
            if not duration or duration <= 0 or duration > 30 then return nil end
            effects[#effects + 1] = CombatCue.Effects.NamedBuff("major berserk", duration)
            effects[#effects + 1] = CombatCue.Effects.NamedBuff("empower", duration)
        elseif id == 38814 or id == 39976 or id == 39980 or id == 39984 then
            local duration = number(text, "off balance for%s+([%d%.]+)%s+seconds")
            if not duration or duration <= 0 or duration > 15 then return nil end
            hit.offBalanceDuration = duration
        end
        return model(effects, cast)
    elseif family == "reverse" and not channeled and #hits == 1 then
        local threshold = number(text, "less than%s+([%d%.]+)%% health")
        local bonus = number(text, "up to%s+([%d%.]+)%% more damage")
        if not threshold or threshold <= 0 or threshold > 100 or not bonus or bonus <= 0 or bonus > 1000 then return nil end
        local slice = id == 38823 or id == 39932 or id == 39937 or id == 39942
        if slice and not text:find("all nearby enemies", 1, true) then return nil end
        return model({ direct(hits[1], { targetMode = slice and "area" or "single", reverseExecute = true,
            execute = { threshold = threshold / 100, maxMultiplier = 1 + bonus / 100 } }) }, cast)
    elseif (family == "charge" or family == "stampede") and not channeled
        and text:find("always a critical strike", 1, true) then
        local initial = direct(hits[1], { targetMode = family == "stampede" and "area" or "single", critChance = 1 })
        if not initial then return nil end
        if id == 38778 or id == 39812 or id == 39817 or id == 39822 then
            if not text:find("based on the distance traveled", 1, true) then return nil end
            local bonus = number(text, "up to%s+([%d%.]+)%%%s+more damage")
            if not bonus or bonus < 0 or bonus > 200 then return nil end
            initial.distanceBonus = bonus / 100
        end
        if family == "charge" and #hits == 1 then return model({ initial }, cast) end
        if family ~= "stampede" or #hits ~= 2 then return nil end
        local interval = number(text, "every%s+([%d%.]+)%s+second")
        local duration = number(text, "every%s+[%d%.]+%s+seconds?%s+for%s+([%d%.]+)%s+seconds")
        if not interval or interval < 0.1 or not duration or duration < interval or duration > 60 then return nil end
        return model({ initial, { kind = "dot", key = "stampede:ground", target = true, targetMode = "area",
            amount = hits[2].amount, damageType = hits[2].damageType, interval = interval, duration = duration } }, cast)
    elseif family == "cleave" and not channeled and (#hits == 1 or #hits == 2) then
        local shield = number(text, "absorbs%s+([%d,]+)%s+damage for")
        local shieldDuration = number(text, "damage for%s+([%d%.]+)%s+seconds")
        if not shield or not shieldDuration or shieldDuration > 30 then return nil end
        local effects = { direct(hits[1], { targetMode = "area" }) }
        if #hits == 2 then
            local duration = number(text, "damage over%s+([%d%.]+)%s+seconds")
            local extend = number(text, "extends the duration by%s+([%d%.]+)%s+seconds")
            local maximum = number(text, "maximum of%s+([%d%.]+)")
            if not duration or duration < 2 or duration > 30 or not extend or not maximum then return nil end
            effects[#effects + 1] = { kind = "dot", key = "carve:bleed", trackName = "carve", target = true,
                targetMode = "area", amount = hits[2].amount / math.floor(duration / 2), damageType = hits[2].damageType,
                duration = duration, interval = 2, preserveTick = true, extendOnRefresh = extend, maxDuration = maximum }
        end
        local perTarget, cap = text:match("each enemy hit increases the damage shield's strength by%s+([%d%.]+)%%, up to%s+([%d%.]+)%%")
        effects[#effects + 1] = { kind = "shield", key = "cleave:shield", amount = shield, duration = shieldDuration,
            shieldPerTarget = perTarget and tonumber(perTarget) / 100 or nil, shieldBonusCap = cap and tonumber(cap) / 100 or nil }
        return model(effects, cast)
    elseif family == "forceshock" and not channeled and (#hits == 3 or
        (#hits == 4 and text:find("nearby enemies", 1, true) and text:find("status effect", 1, true))) then
        if hits[1].damageType ~= "fire" or hits[2].damageType ~= "cold" or hits[3].damageType ~= "shock" then return nil end
        return model({ direct(hits[1], { targetMode = "single" }), direct(hits[2], { targetMode = "single" }),
            direct(hits[3], { targetMode = "single" }) }, cast)
    elseif (family == "flurry" or family == "puncturing") and channeled and cast and cast >= 0.3 and cast <= 5
        and #hits == 1 then
        local count
        if family == "flurry" and text:find("four consecutive attacks", 1, true)
            and text:find("each deal", 1, true) then count = 4 end
        if family == "puncturing" and text:find("three times", 1, true)
            and text:find("damage per strike", 1, true) then count = 3 end
        if not count then return nil end
        local ramp = family == "flurry" and number(text, "subsequent hit by%s+([%d%.]+)%%") or nil
        local channel = { kind = "channel", amount = hits[1].amount, damageType = hits[1].damageType,
            duration = cast, interval = cast / count, rampPercent = ramp and ramp / 100 or nil,
            targetMode = family == "puncturing" and "area" or "single" }
        local effects = { channel }
        if family == "flurry" and (id == 38846 or id == 40593 or id == 40596 or id == 40599) then
            local heal = number(text, "heal you for%s+([%d%.]+)%%%s+of the damage caused")
            if hits[1].damageType ~= "bleed" or heal ~= 33 then return nil end
            channel.healFromDamage = heal / 100
        end
        if family == "puncturing" then
            local heal = number(text, "heal for%s+([%d%.]+)%%%s+of the damage done")
            if heal and heal <= 100 then channel.healFromDamage = heal / 100 end
            local power = number(text, "weapon and spell damage by%s+([%d%.]+)%%")
            local duration = number(text, "major brutality.-for%s+([%d%.]+)%s+seconds")
            if power and duration and duration <= 120 then
                effects[#effects + 1] = { kind = "buff", key = "major-brutality", trackName = "major brutality",
                    duration = duration, powerPercent = power / 100 }
            end
        end
        return model(effects, cast)
    elseif family == "daedric-prey" and #hits == 1 then
        local delay = number(text, "after%s+([%d%.]+)%s+seconds")
        local bonus = number(text, "additional%s+([%d%.]+)%%%s+damage")
        if not delay or not bonus or delay > 30 then return nil end
        local result = model({
            direct(hits[1], { delay = delay, replaceKey = "daedric-curse:first", targetMode = "area" }),
            { kind = "debuff", key = "daedric-prey", trackName = "daedric prey", target = true,
                duration = delay, petDamageMultiplier = 1 + bonus / 100 },
        }, cast)
        result.replacePending, result.replaceEffects = { "daedric-curse:first", "daedric-curse:second", "daedric-prey-hit" }, { "daedric-prey" }
        return result
    elseif family == "spirit-mender" and not channeled and #hits == 0 then
        local duration = number(text, "by your side for%s+([%d%.]+)%s+seconds")
        local interval = number(text, "every%s+([%d%.]+)%s+seconds")
        local amount = number(text, "restoring%s+([%d,]+)%s+health")
        local splash = number(text, "health to the target and%s+(%d+)%s+allies")
        if not duration or not interval or not amount or duration > 60 or interval < 0.1
            or duration < interval or not text:find("heals you or", 1, true) then return nil end
        local guardian = text:find("damage you take is transferred to the spirit", 1, true)
        local transfer = guardian and number(text, "(%d+)%% of the damage you take")
        local name = guardian and "spirit guardian" or (splash and "intensive mender" or "spirit mender")
        local effects = { { kind = "summon", healingSummon = true, key = "summon:spirit-mender", trackName = name,
            amount = amount, duration = duration, interval = interval, targetMode = "lowest",
            groupLimit = math.min(12, 1 + (splash or 0)), groupCoverage = 0.65 } }
        if transfer and transfer > 0 and transfer <= 100 then
            effects[#effects + 1] = { kind = "buff", key = "spirit-guardian:transfer", trackName = name,
                duration = duration, damageTakenMultiplier = 1 - transfer / 100 }
        end
        return model(effects, cast)
    elseif family == "skeletal-mage" and #hits == 1 then
        local duration = number(text, "fight by your side for%s+([%d%.]+)%s+seconds")
        local interval = number(text, "attacks the closest enemy every%s+([%d%.]+)%s+seconds")
        local power = number(text, "weapon and spell damage by%s+(%d+)%%")
        if not duration or not interval or not power or duration > 60 or interval < 0.1 then return nil end
        local archer = string.find(text, "archer", 1, true) ~= nil
        local ramp = archer and number(text, "(%d+)%% more damage than the previous attack") or nil
        local name = archer and "skeletal archer" or
            (string.find(text, "skeletal mage", 1, true) and "skeletal mage" or "skeletal arcanist")
        return model({
            { kind = "summon", key = "summon:necromancer", trackName = name, amount = hits[1].amount,
              targetMode = string.find(text, "all other enemies nearby", 1, true) and "area" or "single",
              damageType = hits[1].damageType, duration = duration, interval = interval,
              rampPercent = ramp and ramp / 100 or nil },
            { kind = "buff", key = "major-brutality", trackName = "major brutality",
              duration = duration, powerPercent = power / 100 },
        }, cast)
    elseif family == "blastbones" and #hits == 1 then
        local delay = number(text, "ground after%s+([%d%.]+)%s+seconds")
        if not delay then return nil end
        -- Travel time is unknown. This is the earliest possible explosion.
        local defile = number(text, "major defile.-for%s+([%d%.]+)%s+seconds")
        return model({ direct(hits[1], { delay = delay, replaceKey = "blastbones", targetMode = "area",
            onHitDebuff = defile and defile > 0 and defile <= 30 and { name = "major defile", duration = defile } or nil,
            createsCorpse = text:find("creates a corpse on death", 1, true) and 6 or nil }) }, cast)
    elseif family == "resolve" then
        local duration = number(text, "for%s+([%d%.]+)%s+seconds")
        local armor = number(text, "resistance by%s+(%d[%d,]*)")
        if not duration or not armor then return nil end
        local effects = { { kind = "buff", key = "major-resolve", duration = duration,
            armorBonus = armor, trackName = "major resolve" } }
        local protection = number(text, "damage taken by%s+(%d+)%%")
        if protection then effects[#effects + 1] = { kind = "buff", key = "minor-protection", duration = duration,
            damageTakenMultiplier = 1 - protection / 100, trackName = "minor protection" } end
        local shield, shieldDuration = string.match(text, "absorbs up to%s+(%d[%d,]*)%s+damage for%s+([%d%.]+)%s+seconds")
        if shield and shieldDuration then effects[#effects + 1] = { kind = "shield",
            amount = tonumber((string.gsub(shield, ",", ""))), duration = tonumber(shieldDuration) } end
        return model(effects, cast)
    elseif family == "embers" and #hits == 2 then
        local duration = number(text, "damage over%s+([%d%.]+)%s+seconds")
        if not duration or duration < 1 or duration > 30 then return nil end
        local effects = { direct(hits[1], { statusBaseChance = 1, targetMode = "single" }), { kind = "dot", amount = hits[2].amount / duration,
            damageType = hits[2].damageType, duration = duration, interval = 1, target = true, trackId = id } }
        local initialHeal = number(text, "heal for%s+(%d[%d,]*)%s+health")
        local tickHeal = number(text, "and%s+(%d[%d,]*)%s+health each subsequent tick")
        if initialHeal then effects[#effects + 1] = { kind = "heal", amount = initialHeal } end
        if tickHeal then effects[#effects + 1] = { kind = "hot", amount = tickHeal, duration = duration,
            interval = 1, target = true, trackId = id } end
        return model(effects, cast)
    elseif family == "powerbuff" then
        local pct = number(text, "weapon and spell damage by%s+(%d+)%%")
            or number(text, "weapon damage and spell damage by%s+(%d+)%%")
        local duration = number(text, "for%s+([%d%.]+)%s+seconds")
        if not duration then
            local minutes = number(text, "for%s+(%d+)%s+minutes?")
            if minutes then duration = minutes * 60 end
        end
        if not pct or not duration or duration > 120 then return nil end
        local effects = { { kind = "buff", key = "major-brutality", duration = duration,
            powerPercent = pct / 100, trackName = "major brutality" } }
        if #hits == 1 then
            local dotDuration = number(text, "damage over%s+([%d%.]+)%s+seconds")
            if dotDuration and dotDuration >= 1 and dotDuration <= 60 then
                effects[#effects + 1] = { kind = "dot", amount = hits[1].amount / dotDuration,
                    damageType = hits[1].damageType, duration = dotDuration, interval = 1, target = true, trackId = id }
            end
        end
        local cooldown = number(text, "once every%s+([%d%.]+)%s+seconds?")
        local heal = number(text, "dealing critical damage heals you for%s+([%d,]+)%s+health")
        local isIgneous = id == 31874 or id == 32158 or id == 32162 or id == 32166
        local isCriticalSurge = id == 23678 or id == 30398 or id == 30402 or id == 30406
        local isBaseSurge = id == 23670 or id == 30386 or id == 30388 or id == 30390
        local isPowerSurge = id == 23674 or id == 30392 or id == 30394 or id == 30396
        local isSurge = isCriticalSurge or isBaseSurge or isPowerSurge
        if isPowerSurge then
            heal = number(text, "critical heal causes the ability to heal you and your allies around you for%s+([%d,]+)%s+health")
        end
        if isSurge and (not heal or heal <= 0 or cooldown ~= (isPowerSurge and 3 or 1)) then return nil end
        local isMolten = id == 29043 or id == 32151 or id == 32154 or id == 32156
        local isArmaments = id == 31888 or id == 32171 or id == 32172 or id == 32173
        if cooldown and cooldown >= 0.5 and cooldown <= 30 and ((isSurge and heal and heal > 0)
            or ((isIgneous or isMolten or isArmaments) and #hits == 1 and hits[1].damageType == "fire"
                and text:find("light and heavy attacks", 1, true))) then
            local name = isPowerSurge and "power surge" or isBaseSurge and "surge" or isCriticalSurge and "critical surge" or (isIgneous and "igneous weapons"
                or (isArmaments and "molten armaments" or "molten weapons"))
            local effectKey = "skill:" .. name .. ":active"
            local trigger = { event = "damage", activeEffect = effectKey, persistWhileActive = true }
            if isSurge then trigger.critical = true; if isPowerSurge then trigger.event = "heal" end else trigger.weaponAttack = true end
            local procEffect = isSurge and { kind = "heal", amount = heal, isProc = true, procSource = "skill proc" }
                or { kind = "direct", amount = hits[1].amount, damageType = "fire", isProc = true, procSource = "skill proc" }
            if isPowerSurge then
                procEffect.targetMode, procEffect.selfHeal, procEffect.groupLimit, procEffect.groupCoverage = "group", true, 5, 0.5
            end
            effects[#effects + 1] = { kind = "buff", key = effectKey, trackName = name, duration = duration,
                triggeredProc = { key = "skill:" .. name, name = name, cooldown = cooldown,
                    trigger = trigger, activeBars = { [HOTBAR_CATEGORY_PRIMARY or 1] = true,
                        [HOTBAR_CATEGORY_BACKUP or 2] = true },
                    effects = { procEffect } } }
        end
        if isArmaments then
            if not text:find("you also gain empower", 1, true) then return nil end
            effects[#effects + 1] = CombatCue.Effects.NamedBuff("empower", duration)
        end
        return model(effects, cast)
    elseif family == "meteor" and not channeled and #hits == 2 then
        local ice = id == 40489 or id == 42470 or id == 42474 or id == 42478
        local shooting = id == 40493 or id == 42482 or id == 42487 or id == 42492
        local interval = number(text, "damage every%s+([%d%.]+)%s+second")
        local duration = number(text, "second for%s+([%d%.]+)%s+seconds")
        if not text:find("one second after impact", 1, true) or interval ~= 1 or duration ~= 10
            or hits[1].damageType ~= (ice and "cold" or "fire") or hits[2].damageType ~= hits[1].damageType
            or (shooting and (number(text, "generate%s+(%d+)%s+ultimate") ~= 10
                or not text:find("up to 6 times", 1, true))) then return nil end
        local impact = direct(hits[1], { targetMode = "area", delay = 1.5 })
        if shooting then impact.onHitUltimatePerTarget = 10 end
        return model({ impact, { kind = "dot", key = "skill:meteor:ground", target = true, targetMode = "area",
            amount = hits[2].amount, damageType = hits[2].damageType, interval = interval, duration = duration,
            delay = 1.5 } }, cast)
    elseif family == "dawnbreaker" and not channeled and #hits == 2 then
        local duration = number(text, "damage over%s+([%d%.]+)%s+seconds")
        local flawless = id == 40161 or id == 42575 or id == 42581 or id == 42586
        local smiting = id == 40158 or id == 42592 or id == 42595 or id == 42598
        if hits[1].damageType ~= "physical" or hits[2].damageType ~= "physical" or duration ~= 6
            or not text:find("enemies in front of you", 1, true) then return nil end
        local power = number(text, "weapon and spell damage is increased by%s+([%d,]+)")
        local buffTime = number(text, "damage is increased by.-for%s+([%d%.]+)%s+seconds")
        if (flawless and (power ~= 300 or not buffTime or buffTime < 14 or buffTime > 20 or buffTime % 2 ~= 0))
            or (not flawless and power) then return nil end
        if smiting and number(text, "stunning them for%s+([%d%.]+)%s+seconds") ~= 2 then return nil end
        local effects = { direct(hits[1], { targetMode = "area" }),
            { kind = "dot", key = "skill:dawnbreaker:dot", target = true, targetMode = "area",
                amount = hits[2].amount / 3, damageType = "physical", interval = 2, duration = duration } }
        if flawless then effects[#effects + 1] = { kind = "buff", key = "skill:dawnbreaker:power",
            trackName = "flawless dawnbreaker", duration = buffTime, powerBonus = power } end
        return model(effects, cast)
    elseif family == "breach" and not channeled then
        local duration = number(text, "major breach for%s+([%d%.]+)%s+seconds")
        if not duration and text:find("major breach for 1 minute", 1, true) then duration = 60 end
        local reduction = number(text, "resistance by%s+(%d[%d,]*)")
        local drain = id == 39095 or id == 41559 or id == 41563 or id == 41567
        local steal = text:find("minor magickasteal", 1, true)
        local restore = number(text, "restore%s+([%d,]+)%s+magicka every")
        if not duration or duration < 20 or duration > 60 or reduction ~= CombatCue.Rules.breachValues.major
            or (drain and (not steal or restore ~= 168)) or (not drain and steal) then return nil end
        local effects = { { kind = "debuff", key = "major-breach", duration = duration,
            armorReduction = reduction, target = true, trackName = "major breach" } }
        local susceptibility = id == 39089 or id == 41550 or id == 41553 or id == 41556
        local pulse = number(text, "every%s+([%d%.]+)%s+seconds")
        if susceptibility then
            if duration ~= 30 or pulse ~= 7.5 or not text:find("burning", 1, true)
                or not text:find("chilled", 1, true) or not text:find("concussion", 1, true) or steal then return nil end
            effects[#effects + 1] = { kind = "dot", key = "skill:elemental-susceptibility:pulse",
                amount = 0, duration = duration, interval = pulse, target = true, statusPulse = true }
        elseif pulse and not drain then return nil end
        if drain then
            local stealDuration = number(text, "minor magickasteal to the enemy for%s+([%d%.]+)%s+seconds")
            if not stealDuration and text:find("minor magickasteal to the enemy for 1 minute", 1, true) then stealDuration = 60 end
            if stealDuration ~= duration then return nil end
            effects[#effects + 1] = CombatCue.Effects.NamedDebuff("minor magickasteal", duration)
        end
        return model(effects, cast)
    elseif family == "earthspike" and not channeled then
        local flat = number(text, "damage done to monsters by%s+([%d,]+)")
        local duration = number(text, "major resolve.-for%s+([%d%.]+)%s+seconds")
        if not flat or flat <= 0 or flat > 1000 or not duration or duration <= 0 or duration > 60 then return nil end
        local shield = id == 20328 or id == 23846 or id == 23851 or id == 23856
        local shatter = id == 20323 or id == 23834 or id == 23838 or id == 23842
        local name = shield and "earthshield mantle" or (shatter and "shatterspike mantle" or "earthspike mantle")
        local effects = { CombatCue.Effects.NamedBuff("major resolve", duration),
            { kind = "buff", key = "skill:earthspike:flat", trackName = name, duration = duration, flatMonsterDamage = flat } }
        if shield then
            local amount, seconds = text:match("damage shield around you that absorbs up to%s+([%d,]+)%s+damage for%s+([%d%.]+)%s+seconds")
            amount, seconds = amount and tonumber((amount:gsub(",", ""))), tonumber(seconds)
            if #hits ~= 0 or not amount or amount <= 0 or not seconds or seconds <= 0 or seconds > 30
                or not text:find("scaling off your max health", 1, true) then return nil end
            effects[#effects + 1] = { kind = "shield", key = "skill:earthshield:shield", amount = amount,
                duration = seconds, healHealthScaling = true }
        elseif shatter then
            local seconds = number(text, "damage over%s+([%d%.]+)%s+seconds")
            if #hits ~= 1 or hits[1].damageType ~= "fire" or not seconds or seconds < 2 or seconds > 60 then return nil end
            effects[#effects + 1] = { kind = "dot", key = "skill:shatterspike:dot", target = true, targetMode = "area",
                amount = hits[1].amount / math.floor(seconds / 2), damageType = "fire", interval = 2, duration = seconds,
                landslideExtra = true }
        elseif #hits ~= 0 then return nil end
        return model(effects, cast)
    elseif family == "mark-target" and not channeled and #hits == 0 then
        local duration = number(text, "resistance by%s+[%d,]+%s+for%s+([%d%.]+)%s+seconds")
        local reduction = number(text, "resistance by%s+([%d,]+)")
        local name = text:match("only have one ([%a%s']+) active")
        if not duration or duration <= 0 or duration > 60 or not reduction or reduction <= 0
            or not name or not text:find("heal to full health", 1, true) then return nil end
        local markDuration = duration
        if name == "piercing mark" and abilityDuration and abilityDuration >= duration and abilityDuration <= 60 then
            markDuration = abilityDuration
        end
        local reward = { fullHealth = true }
        local berserk = number(text, "major berserk.-for%s+([%d%.]+)%s+seconds")
        if berserk then
            if berserk <= 0 or berserk > 60 then return nil end
            reward.buff = CombatCue.Effects.NamedBuff("major berserk", berserk)
        end
        local m = model({
            { kind = "debuff", key = "major-breach", duration = markDuration, armorReduction = reduction,
                target = true, trackName = "major breach" },
            { kind = "debuff", key = "skill:mark-target", duration = markDuration, target = true,
                trackName = name, deathReward = reward } }, cast)
        m.exclusiveTargetMark = true
        return m
    elseif family == "whip" then
        local pct = number(text, "molten whip by%s+(%d+)%%")
        if not pct or #hits ~= 1 then return nil end
        local m = model({ direct(hits[1]) }, cast)
        m.stackScaling = { key = "name:seething fury", perStack = pct / 100, consumeAll = true, playerFactor = 0.5 }
        return m
    elseif family == "magma-fist" and not channeled and #hits == 1 and hits[1].damageType == "fire" then
        local flat = number(text, "damage taken by%s+([%d,]+)%s+for")
        local duration = number(text, "for%s+([%d%.]+)%s+seconds per stack")
        local cap = number(text, "up to%s+(%d+)%s+times")
        local window = number(text, "next cast of this ability within%s+([%d%.]+)%s+seconds")
        local bonus = number(text, "next cast of this ability within.-seconds by%s+([%d%.]+)%%")
        local cooldown = number(text, "up to once every%s+([%d%.]+)%s+seconds")
        if not flat or flat <= 0 or duration ~= 7 or cap ~= 3 or window ~= 6 or bonus ~= 66 or cooldown ~= 6 then return nil end
        return model({ direct(hits[1], { targetMode = "single", heatShock = { flat = flat, duration = duration,
            cap = cap, window = window, bonus = bonus / 100, cooldown = cooldown } }) }, cast)
    elseif family == "fragments" and not channeled and #hits == 1 and text:find("next non-ultimate ability", 1, true) then
        local window = number(text, "ability cast within%s+([%d%.]+)%s+seconds costs")
        local discount = number(text, "ability cast within%s+[%d%.]+%s+seconds costs%s+(%d+)%% less")
        if not window or window <= 0 or window > 10 or not discount or discount <= 0 or discount > 50 then return nil end
        return model({ direct(hits[1]), { kind = "buff", key = "skill:crystal-fragments:discount",
            duration = window, costReduction = discount / 100, consumeOnNonUltimate = true, projectOnly = true } }, cast)
    elseif family == "fragments" and string.find(text, "instant cast", 1, true) and #hits >= 2 then
        local m = model({ direct(hits[1]) }, cast)
        local window = number(text, "ability cast within%s+([%d%.]+)%s+seconds costs")
        local discount = number(text, "ability cast within%s+[%d%.]+%s+seconds costs%s+(%d+)%% less")
        local function addDiscount(effects)
            if window and window > 0 and window <= 10 and discount and discount > 0 and discount <= 50 then
                effects[#effects + 1] = { kind = "buff", key = "skill:crystal-fragments:discount",
                    duration = window, costReduction = discount / 100, consumeOnNonUltimate = true, projectOnly = true }
            end
        end
        addDiscount(m.effects)
        local chance = number(text, "(%d+)%% chance of causing your next crystal fragments")
        if chance and chance > 0 and chance <= 100 then m.fragmentChance = chance / 100 end
        -- The base morph's proc effect ID is known. Other ranks need an observed ID.
        if id == 46324 then
            m.variants = { { requires = { { key = "effect:46327" } }, cast = 0, costMultiplier = 0.5,
                fragmentProc = true, effects = { direct(hits[2]) },
                mechanicsAtStart = { { key = "effect:46327", consumeAll = true },
                    { key = "proc:crystal-fragments", consumeAll = true } } } }
        end
        if m.fragmentChance then
            m.variants = m.variants or {}
            m.variants[#m.variants + 1] = { requires = { { key = "proc:crystal-fragments" } },
                cast = 0, costMultiplier = 0.5, fragmentProc = true, effects = { direct(hits[2]) },
                mechanicsAtStart = { { key = "proc:crystal-fragments", consumeAll = true },
                    { key = "effect:46327", consumeAll = true } } }
        end
        return m
    elseif family == "focus" and not channeled and #hits == 1 then
        local required = number(text, "at%s+(%d+)%s+or more stacks")
        local consumed = number(text, "consume%s+(%d+)%s+to fire")
        local heal = number(text, "heal for%s+([%d%.]+)%% of the damage dealt")
        local rule = P.FocusRule(id)
        if not required or not consumed or required ~= rule.required or consumed ~= required
            or not heal or heal <= 0 or heal > 100 or not text:find("if you are in melee range", 1, true) then return nil end
        local m = model({ direct(hits[1], { targetMode = "single" }) }, cast)
        m.focusHeal = heal / 100
        m.requires = { { key = rule.key, count = required } }
        m.mechanicsAtStart = { { key = rule.key, consume = consumed } }
        return m
    elseif family == "light" and #hits == 2 and string.find(text, "6 seconds", 1, true) then
        local cap = number(text, "up to%s+(%d+)%%")
        if not cap or cap < 1 or cap > 500 then return nil end
        local burst = direct(hits[2], { delay = 6, replaceKey = "light:mark", targetMode = "single",
            storedBurst = { fraction = 0.1, maxBonus = cap / 100 }, uncertainty = 0.5 })
        local effects = { direct(hits[1], { targetMode = "single" }), burst }
        if id == 21763 or id == 27569 or id == 27578 or id == 27587 then
            effects[1].statusBaseChance, burst.statusBaseChance = 1, 1
        end
        local heal, interval, duration = string.match(text,
            "for%s+(%d[%d,]*)%s+health every%s+([%d%.]+)%s+seconds,?%s+over%s+([%d%.]+)%s+seconds")
        if heal and tonumber(interval) and tonumber(duration) then
            if tonumber(interval) < 0.1 or tonumber(duration) > 60 then return nil end
            burst.storedBurst.heal = { kind = "hot", key = "light:healing",
                amount = tonumber((string.gsub(heal, ",", ""))), interval = tonumber(interval),
                duration = tonumber(duration), targetMode = "group", selfHeal = true, selfCoverage = 0.35,
                groupLimit = 12, groupCoverage = 0.35, uncertainty = 0.65 }
        end
        return model(effects, cast)
    elseif family == "deathstroke" and not channeled and (#hits == 1 or #hits == 2) then
        local percent = number(text, "take%s+(%d+)%%%s+more damage from your attacks")
            or number(text, "increasing your damage against them by%s+(%d+)%%")
        local duration = number(text, "for%s+([%d%.]+)%s+seconds")
        if not percent or percent <= 0 or percent > 100 or not duration or duration <= 0 or duration > 60 then return nil end
        local hit = direct(hits[1], { targetMode = "single", onHitEffect = {
            kind = "debuff", key = "death-stroke:mark", target = true, duration = duration,
            damageMultiplier = 1 + percent / 100 } })
        local result = model({ hit }, cast)
        if #hits == 2 then
            local threshold = number(text, "if cast with%s+(%d+)%s+or more ultimate")
            local empoweredDuration = number(text, "duration of the damage taken effect to%s+(%d+)%s+seconds")
            if not threshold or threshold <= 0 or threshold > 1000 or not empoweredDuration
                or empoweredDuration < duration or empoweredDuration > 60
                or hits[1].damageType ~= hits[2].damageType then return nil end
            result.ultimateEmpower = { threshold = threshold, amount = hits[2].amount, duration = empoweredDuration }
        end
        return result
    elseif family == "assassins" and not channeled and #hits == 1 then
        local threshold = number(text, "below%s+(%d+)%% health") or number(text, "less than%s+(%d+)%% health")
        local bonus = number(text, "up to%s+(%d+)%% more damage") or number(text, "(%d+)%% more damage")
        if not threshold or threshold < 1 or threshold > 100 or not bonus or bonus > 1000 then return nil end
        local hit = direct(hits[1], { targetMode = "single", execute = { threshold = threshold / 100,
            maxMultiplier = 1 + bonus / 100, step = not text:find("up to", 1, true) } })
        if text:find("if the enemy dies", 1, true) then
            local heal = number(text, "heals you for%s+([%d,]+)%s+health%s+if the enemy dies")
                or number(text, "heals you for%s+([%d,]+)%s+if the enemy dies")
            local window = number(text, "dies within%s+([%d%.]+)%s+seconds? of being struck")
            if not heal or not window or window <= 0 or window > 10 then return nil end
            hit.onHitKillReward = { key = "kill-reward:killers-blade", health = heal, duration = window }
        end
        return model({ hit }, cast)
    elseif family == "radiant" and #hits == 1 then
        local duration = number(text, "over%s+([%d%.]+)%s+seconds")
        local threshold = number(text, "below%s+(%d+)%%")
        local bonus = number(text, "up to%s+(%d+)%%%s+more damage")
        if not duration or not threshold or not bonus then return nil end
        local channel = { kind = "channel", amount = hits[1].amount / 4, damageType = hits[1].damageType,
            interval = duration / 4, duration = duration, execute = { threshold = threshold / 100,
                maxMultiplier = 1 + bonus / 100 } }
        local heal = number(text, "heal for%s+([%d%.]+)%% of the damage inflicted")
        if heal and heal > 0 and heal <= 100 then channel.healFromDamage = heal / 100 end
        local m = model({ channel }, duration)
        return m
    elseif family == "shalk" and #hits == 2 then
        local first = number(text, "after%s+([%d%.]+)%s+seconds")
        local burrow = number(text, "underground for%s+([%d%.]+)%s+seconds")
        if not first or not burrow then return nil end
        return model({ direct(hits[1], { delay = first, replaceKey = "shalk1", targetMode = "area" }),
            direct(hits[2], { delay = first + burrow, replaceKey = "shalk2", targetMode = "area" }) }, cast)
    elseif family == "skull" and #hits == 1 and string.find(text, "every third cast", 1, true) then
        local pct = number(text, "(%d+)%%%s+increased damage")
        if not pct then return nil end
        local ricochet = id == 117637 or id == 20117637 or id == 30117637 or id == 40117637
        local targeting = ricochet and { targetMode = "area", maxTargets = 3 } or { targetMode = "single" }
        local m = model({ direct(hits[1], targeting) }, cast)
        local venom = P.IsVenom(id)
        local counter = venom and "counter:venom-skull" or "counter:skull"
        m.mechanics = { { key = counter, cycle = 3 } }
        m.variants = { { requires = { { key = counter, count = 2 } },
            effects = { direct(hits[1], { amount = hits[1].amount * (1 + pct / 100),
                targetMode = targeting.targetMode, maxTargets = targeting.maxTargets, createsCorpse = 6,
                venomCorpse = venom or nil }) } } }
        return m
    elseif family == "boneyard" and #hits >= 1 then
        local duration = number(text, "damage over%s+([%d%.]+)%s+seconds")
        if not duration or duration < 1 or duration > 30 then return nil end
        local dot = { kind = "dot", amount = hits[1].amount / duration, damageType = hits[1].damageType,
            interval = 1, duration = duration, targetMode = "area" }
        local effects = { dot }
        if string.find(text, "major breach", 1, true) and string.find(text, "minor vulnerability", 1, true) then
            effects[#effects + 1] = { kind = "debuff", key = "major-breach", duration = duration,
                armorReduction = 5948, target = true, targetMode = "area", trackName = "major breach" }
        end
        if string.find(text, "minor vulnerability", 1, true) then
            effects[#effects + 1] = { kind = "debuff", key = "minor-vulnerability", duration = duration,
                damageMultiplier = 1.05, target = true, targetMode = "area", trackName = "minor vulnerability" }
        end
        local result = model(effects, cast)
        local bonus = number(text, "consumes a corpse on cast to deal%s+([%d%.]+)%% more damage")
        if bonus and bonus > 0 and bonus <= 100 then result.corpseConsumer = bonus / 100 end
        return result
    elseif P.IsRunicTaunt(id) and #hits == 1 and not channeled then
        local duration = number(text, "taunts for%s+([%d%.]+)%s+seconds")
        local maim = number(text, "minor maim.-for%s+([%d%.]+)%s+seconds")
        local reduction = P.RunicMitigation(id, description)
        if not duration or duration <= 0 or duration > 30 or not maim or maim > 30
            or not text:find("generates crux", 1, true) or not reduction then return nil end
        local hit = direct(hits[1])
        local effects = { hit, { kind = "taunt", key = "taunt", duration = duration, target = true, trackName = "taunt" } }
        local debuff = CombatCue.Effects.NamedDebuff("minor maim", maim)
        if not debuff then return nil end
        effects[#effects + 1] = debuff
        if family == "runic-sunder" then
            local armor = number(text, "steals%s+([%d,]+)%s+armor")
            if not armor or armor <= 0 or armor > 10000 then return nil end
            effects[#effects + 1] = { kind = "debuff", key = "runic-sunder:target", trackName = "runic sunder",
                duration = duration, target = true, armorReduction = armor }
            effects[#effects + 1] = { kind = "buff", key = "runic-sunder:armor", trackName = "runic sunder",
                duration = duration, armorBonus = armor }
        elseif family == "runic-embrace" then
            local heal = number(text, "heals you for%s+([%d,]+)%s+health")
            local life = number(text, "minor lifesteal for%s+([%d%.]+)%s+seconds")
            if not heal or not life or life > 30 then return nil end
            hit.healFlatOnHit, hit.healHealthScaling = heal, true
            effects[#effects + 1] = CombatCue.Effects.NamedDebuff("minor lifesteal", life)
        end
        local result = model(effects, cast)
        result.slottedCruxMitigation = reduction
        return result
    elseif family == "flail" and #hits == 1 then
        local ink = number(text, "deal%s+(%d+)%% increased damage to enemies drenched")
        local inkDuration = number(text, "marked with abyssal ink for%s+(%d+)%s+seconds")
        local heal = number(text, "for%s+(%d[%d,]*)%s+health")
        local hit = direct(hits[1], { healFlatOnHit = heal })
        if ink and inkDuration then hit.onHitEffect = { kind = "debuff", key = "abyssal-ink", duration = inkDuration,
            damageMultiplier = 1 + ink / 100, target = true, trackName = "abyssal ink" } end
        local effects = { hit }
        local m = model(effects, cast)
        local crux = number(text, "tentacular dread damage by%s+(%d+)%%")
        if crux then
            m.stackScaling = { key = "name:crux", perStack = crux / 100, consumeAll = true }
            local inkPerStack = number(text, "abyssal ink by%s+(%d+)%% per crux")
            if inkPerStack then
                if hit.onHitEffect then hit.onHitEffect.damageMultiplierPerStack = inkPerStack / 100 end
            end
        end
        return m
    elseif family == "beam" and #hits == 1 then
        local duration = number(text, "for up to%s+([%d%.]+)%s+seconds")
        local interval = number(text, "every%s+([%d%.]+)%s+seconds")
        local pct = number(text, "increases damage done by%s+(%d+)%%")
        if not duration or not interval or not pct or interval < 0.1 then return nil end
        local extra = number(text, "duration by%s+([%d%.]+)%s+seconds") or 0
        local beam = { kind = "channel", amount = hits[1].amount, damageType = hits[1].damageType,
            firstTick = 0.5, interval = 0.338, duration = duration + 0.5, durationPerStack = extra }
        local m = model({ beam }, duration + 0.5)
        m.allowPartialChannel, m.channelCost = true, { interval = 1 }
        if id % 10000000 == 186366 then
            local shield = number(text, "shield that absorbs up to%s+([%d,]+)%s+damage")
            if not shield or shield <= 0 or not text:find("interrupt immunity", 1, true) then return nil end
            m.effects[2] = { kind = "shield", key = "skill:pragmatic-fatecarver:shield", amount = shield,
                duration = duration + 0.5, channelStart = true, barScaling = true }
        end
        m.stackScaling = { key = "name:crux", perStack = pct / 100, consumeAll = true }
        m.castPerStack = extra
        local cost = number(text, "decreases cost by%s+(%d+)%%")
        if cost then m.costPerStack = -cost / 100 end
        return m
    elseif family == "runeblades" and not channeled then
        local pct = number(text, "([%d%.]+)%% increased damage for each active crux")
        if not pct or pct <= 0 or pct > 20 or not text:find("generating crux", 1, true) then return nil end
        local effects
        if #hits == 1 and text:find("three times", 1, true) then
            effects = { direct(hits[1], { targetMode = "single" }),
                direct(hits[1], { delay = 0.1, targetMode = "single" }),
                direct(hits[1], { delay = 0.2, targetMode = "single" }) }
        elseif #hits == 3 and text:find("last rune explodes", 1, true)
            and hits[1].damageType == hits[2].damageType and hits[2].damageType == hits[3].damageType then
            effects = { direct(hits[1], { targetMode = "single" }),
                direct(hits[2], { delay = 0.1, targetMode = "single" }),
                direct(hits[3], { delay = 0.2, targetMode = "area" }) }
        else return nil end
        effects[3].onHitMechanic = { key = "name:crux", generate = 1, cap = 3, duration = 30 }
        local m = model(effects, cast)
        m.stackScaling = { key = "name:crux", perStack = pct / 100 }
        if text:find("weapon and spell critical rating", 1, true) then
            local low, high = text:match("between%s+([%d,]+)%s+and%s+([%d,]+)%s+weapon and spell critical rating")
            low, high = low and tonumber((low:gsub(",", ""))), high and tonumber((high:gsub(",", "")))
            if not low or not high or low <= 0 or high < low or high > 10000 then return nil end
            m.critRatingByStack = { 0, low, (low + high) / 2, high }
        end
        return m
    end
end
function P.ConfigureImpulse(action, staff, rank)
    local hit = action.effects[1]
    if not hit then return false end
    if hit.damageType ~= "magic" then return true end
    local element = staff and (staff.fireStaff and "fire" or staff.lightningStaff and "shock" or staff.frostStaff and "cold")
    if not element then return false end
    hit.damageType = element
    if element == "fire" then
        local ratios = impulseAfterburn[groups[action.id]]
        rank = math.max(1, math.min(4, rank or 1))
        if not ratios then return false end
        action.effects[#action.effects + 1] = { kind = "direct", amount = hit.amount * ratios[rank],
            damageType = "fire", targetMode = "single", requiresStatus = "fire",
            execute = { threshold = 0.5, maxMultiplier = 4 } }
        action.needsBurning = true
    elseif element == "cold" then
        action.effects[#action.effects + 1] = CombatCue.Effects.NamedBuff("minor protection", 6)
    else hit.targetCountBonus, hit.targetCountBonusCap = 0.05, 6 end
    return true
end
function P.ConfigureElementalRage(action, staff)
    local storm = action.effects[1]
    if not storm then return false end
    if storm.damageType ~= "magic" then return true end
    local element = staff and (staff.fireStaff and "fire" or staff.lightningStaff and "shock" or staff.frostStaff and "cold")
    if not element then return false end
    storm.damageType = element
    if element == "fire" and storm.elementalRageMorph ~= false then storm.amount = storm.amount * 1.15 end
    if element == "shock" and storm.elementalRageMorph ~= false then storm.duration = storm.duration + 2 end
    return true
end
local clenchGenericRank = { [38984] = 1, [40977] = 2, [40995] = 3, [41006] = 4 }
function P.ConfigureClench(action, staff, rank)
    local hit = action.effects[1]
    if not hit then return false end
    if hit.damageType ~= "magic" then return true end
    local element = staff and (staff.fireStaff and "fire" or staff.lightningStaff and "shock" or staff.frostStaff and "cold")
    if not element then return false end
    rank = math.max(1, math.min(4, rank or clenchGenericRank[action.id] or 1))
    hit.damageType = element
    -- Reference elemental tooltips have different rank coefficients.
    if element == "fire" then hit.amount = hit.amount * ({ 1161,1173,1186,1199 })[rank] / 1161 end
    if element == "shock" then
        hit.amount = hit.amount * ({ 1742,1761,1780,1799 })[rank] / 1161
        action.effects[#action.effects + 1] = { kind = "direct", amount = hit.amount, damageType = "shock", targetMode = "area" }
    elseif element == "cold" then
        action.effects[#action.effects + 1] = { kind = "taunt", key = "taunt", trackName = "taunt", duration = 15, target = true }
        action.effects[#action.effects + 1] = CombatCue.Effects.NamedDebuff("major maim", rank + 1)
    end
    return true
end
-- Generic tooltips use Magic Damage. Resolve the element on the ability's own bar.
function P.ConfigureDestructiveTouch(action, staff)
    local hit, dot = action.effects[1], action.effects[2]
    if not hit or not dot then return false end
    if hit.damageType ~= "magic" then return true end
    local element = staff and (staff.fireStaff and "fire" or staff.lightningStaff and "shock" or staff.frostStaff and "cold")
    if not element then return false end
    hit.damageType, dot.damageType = element, element
    -- Update 51 elemental frost tooltips show 1.8 times the generic initial hit.
    if element == "cold" then hit.amount = hit.amount * 1.8 end
    return true
end
-- Slot cost is assumed to include the live recast surcharge.
function P.NormalizeMistCost(action, used, now)
    if action.mistForm and used and now >= used and now - used < 4 and action.costs and action.costs.magicka then
        action.costs.magicka = action.costs.magicka / 1.33
    end
end
function P.RestoreMist(snapshot, actions, used, now)
    local latest, at
    for _, action in ipairs(actions or {}) do
        local cast = used and used[action.id]
        if action.mistForm and cast and now >= cast and now - cast < 4 and (not at or cast > at) then
            latest, at = action, cast
        end
    end
    if not latest then return end
    local age = now - at
    snapshot.effects = snapshot.effects or {}
    snapshot.effects["skill:mist:cost"] = { expires = (snapshot.t or 0) + 4 - age }
    if age < 1 then
        local incoming = snapshot.incoming or {}
        local hits = math.floor((incoming.hitRate or 0) * (incoming.projectileFraction or 0) * age)
        if hits < 3 then
            snapshot.effects["skill:mist:guard"] = { expires = (snapshot.t or 0) + 1 - age, mistProjectiles = 3 - hits }
        end
    end
end
function P.Build(id, description, cast, channeled, abilityDuration)
    local result = build(id, description, cast, channeled, abilityDuration)
    if result then result.evidence = P.Source(id) end
    return result
end
-- Resolve the summoned skeleton from the same supported tooltip model as the
-- active skill. A missing or changed tooltip leaves the summon unscored.
function P.BlastbonesSummon(id, description)
    if P.Family(id) ~= "blastbones" then return nil end
    local model = P.Build(id, description, 0, false)
    local hit = model and model.effects and model.effects[1]
    if not hit or hit.kind ~= "direct" or hit.damageType ~= "disease"
        or not hit.amount or hit.amount <= 0 or hit.delay ~= 2.5 or hit.createsCorpse ~= 6 then return nil end
    return { id = id, amount = hit.amount, damageType = hit.damageType, delay = hit.delay,
        defile = hit.onHitDebuff and hit.onHitDebuff.duration or nil }
end
function P.RestoreSiege(snapshot, names)
    if not snapshot or not names then return end
    local remaining = 0
    for _, name in ipairs({ "siege shield", "propelling shield", "siege weapon shield" }) do
        local visible = names[name]
        if visible and CombatCue.State.Finite(visible.remaining) then
            remaining = math.max(remaining, math.min(20, visible.remaining))
        end
    end
    if remaining > 0 then
        snapshot.effects = snapshot.effects or {}
        snapshot.effects["skill:siege-shield:field"] = { expires = (snapshot.t or 0) + remaining, siegeReduction = 0.5 }
    end
end
local guardMystic = { [61536] = true, [63323] = true, [63329] = true, [63335] = true }
local guardStalwart = { [61529] = true, [63341] = true, [63346] = true, [63351] = true }
function P.GuardBuff(id)
    if guardMystic[id] then return "minor vitality" end
    if guardStalwart[id] then return "minor force" end
end
local function guardAlly(state, index)
    for _, ally in ipairs(state.groupPools or {}) do
        if ally.index == index and ally.current > 0 and ally.max > 0 then return ally end
    end
end
function P.ValidGuardPlan(plan)
    return type(plan) == "table" and CombatCue.State.Finite(plan.index) and plan.index % 1 == 0
        and plan.index >= 1 and plan.index <= 12 and CombatCue.State.Finite(plan.rate)
        and plan.rate > 0 and plan.rate <= 100000
        and (plan.activeId == nil or P.Family(plan.activeId) == "guard-bond")
end
function P.StartGuard(state, plan, id, at)
    if not P.ValidGuardPlan(plan) or P.Family(id) ~= "guard-bond" then return false end
    local ally = guardAlly(state, plan.index)
    if not ally or state.guardBond then return false end
    local name = P.GuardBuff(id)
    local bond = { index = plan.index, rate = plan.rate, fraction = 0.3, id = id, buff = name }
    state.guardBond = bond
    if name then
        local buff = CombatCue.Effects.NamedBuff(name, 30)
        local key = buff.key
        state.effects, ally.effects = state.effects or {}, ally.effects or {}
        bond.priorSelf, bond.priorAlly = CombatCue.State.Copy(state.effects[key]), CombatCue.State.Copy(ally.effects[key])
        local selfBuff, allyBuff = CombatCue.State.Copy(buff), CombatCue.State.Copy(buff)
        selfBuff.expires, selfBuff.guardSource = at + 30, true
        allyBuff.expires, allyBuff.guardSource = at + 30, true
        state.effects[key], ally.effects[key] = selfBuff, allyBuff
    end
    return true
end
function P.StopGuard(state, at)
    local bond = state.guardBond
    if not bond then return end
    if bond.buff then
        local key = bond.buff:gsub(" ", "-")
        local function restore(effects, previous)
            if effects and effects[key] and effects[key].guardSource then
                effects[key] = previous and previous.expires and previous.expires > at and previous or nil
            end
        end
        restore(state.effects, bond.priorSelf)
        local ally = guardAlly(state, bond.index)
        if ally then restore(ally.effects, bond.priorAlly) end
    end
    state.guardBond = nil
end
function P.GuardStep(state, seconds)
    local bond = state.guardBond
    if not bond or seconds <= 0 or state.dead then return end
    local ally = guardAlly(state, bond.index)
    if not ally then P.StopGuard(state, state.t); return end
    local raw = math.min(bond.rate * seconds, ally.current / (1 - bond.fraction))
    local transferred = raw * bond.fraction
    ally.current = math.max(0, ally.current - raw * (1 - bond.fraction))
    -- Transfer has already passed through the protected ally's mitigation.
    -- Assume it reaches the caster's health, conservatively ignoring shields.
    local health = state.pools.health
    if health then health.current = math.max(0, health.current - transferred) end
    state.prevented = (state.prevented or 0) - transferred
    state.utility = (state.utility or 0) + transferred
    state.contributions.guardTransfer = (state.contributions.guardTransfer or 0) + transferred
    if ally.current <= 0.00001 then P.StopGuard(state, state.t + seconds) end
    return transferred
end
function P.RestoreGuard(snapshot, plan)
    if not P.ValidGuardPlan(plan) or not guardAlly(snapshot, plan.index) then return end
    snapshot.guardPlan = { index = plan.index, rate = plan.rate, activeId = plan.activeId }
    if plan.activeId then P.StartGuard(snapshot, plan, plan.activeId, snapshot.t or 0) end
end
function P.ObserveGuard(plan, id)
    if not P.ValidGuardPlan(plan) or P.Family(id) ~= "guard-bond" then return end
    plan.activeId = not plan.activeId and id or nil
end
local killerIds = { [34843] = true, [35586] = true, [35588] = true, [35590] = true }
local killRewards = {}
local soulHarvestIds = { [36514] = true, [37537] = true, [37541] = true, [37545] = true }
function P.IsSoulHarvest(id) return soulHarvestIds[id] == true end
function P.SoulHarvestProc(id, description, bars)
    if not soulHarvestIds[id] then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local amount = number(text, "any time you kill an enemy you gain%s+(%d+)%s+ultimate")
    if not amount or amount <= 0 or amount > 100 then return nil end
    return { key = "skill:soul-harvest", name = "Soul Harvest", cooldown = 0, activeBars = bars,
        trigger = { event = "kill" }, effects = { { kind = "resource", pool = "ultimate", amount = amount } } }
end
function P.RestoreCarnage(snapshot, actions, lastUse, useEpoch, targetEpoch, names, now)
    if not snapshot or not names or not CombatCue.State.Finite(now) then return end
    for _, action in ipairs(actions or {}) do
        local dot = action.effects and action.effects[1]
        local used = lastUse and lastUse[action.id]
        local visible = names.carnage or names["brutal carnage"] or names["feral carnage"]
        if groups[action.id] == "pounce" and dot and dot.key == "skill:carnage:bleed"
            and visible and visible.mine == true and CombatCue.State.Finite(visible.remaining) and visible.remaining > 0
            and CombatCue.State.Finite(used) and used <= now and useEpoch and useEpoch[action.id] == targetEpoch then
            local elapsed = math.max(0, now - used - (action.cast or 0))
            local tick = CombatCue.State.Copy(dot)
            tick.kind, tick.damageClass, tick.skillDot = "direct", "periodic", true
            snapshot.effects = snapshot.effects or {}
            snapshot.effects[dot.key] = { expires = math.min(dot.maxDuration or dot.duration, visible.remaining),
                nextTick = dot.interval - elapsed % dot.interval, interval = dot.interval,
                component = tick, sourceId = action.id, target = true }
            return
        end
    end
end
function P.RestoreHircine(snapshot, actions, names)
    local visible = names and names["hircine's rage"]
    if not snapshot or not visible or not CombatCue.State.Finite(visible.remaining) or visible.remaining <= 0 then return end
    for _, action in ipairs(actions or {}) do
        for _, effect in ipairs(action.effects or {}) do
            if effect.healthScaledBonus and effect.key == "skill:hircines-rage:bonus" then
                snapshot.effects = snapshot.effects or {}
                local row = CombatCue.State.Copy(effect)
                row.expires, row.projected = math.min(effect.duration, visible.remaining), false
                snapshot.effects[effect.key] = row
                return
            end
        end
    end
end
-- Reconstruct only a witnessed Rally cast with a visible Rally effect.
function P.RestoreToxicBarrage(snapshot, actions, lastUse, useEpoch, targetEpoch, names, now)
    local visible = names and names["toxic barrage"]
    if not visible or visible.mine ~= true or not CombatCue.State.Finite(visible.remaining)
        or visible.remaining <= 0 or not CombatCue.State.Finite(now) then return end
    local latest, selected, elapsed
    for _, action in ipairs(actions or {}) do
        local used = lastUse and lastUse[action.id]
        local age = CombatCue.State.Finite(used) and now - used
        if action.toxicBarrage and useEpoch and useEpoch[action.id] == targetEpoch and age
            and age >= 5 and age < 13 and (not latest or used > latest) then
            latest, selected, elapsed = used, action, age - 5
        end
    end
    if not selected then return end
    local tick = CombatCue.State.Copy(selected.effects[2])
    tick.kind, tick.damageClass, tick.skillDot = "direct", "periodic", true
    tick.weaponSkill, tick.castBar = true, selected.bar
    snapshot.effects = snapshot.effects or {}
    snapshot.effects[tick.key] = { expires = math.min(8 - elapsed, visible.remaining),
        nextTick = 1 - (elapsed % 1), interval = 1, component = tick, sourceId = selected.id, target = true }
end
function P.RestoreRuneCage(snapshot, actions, lastUse, useEpoch, targetEpoch, now)
    for _, action in ipairs(actions or {}) do
        local cast = lastUse and lastUse[action.id]
        local rule = action.runeCage
        local age = cast and now - cast
        if rule and age and age >= 0 and age < rule.delay
            and useEpoch and useEpoch[action.id] == targetEpoch then
            local hit = CombatCue.State.Copy(action.effects[1])
            hit.classSkill, hit.skillClassName, hit.castBar = action.classSkill, action.class, action.bar
            snapshot.pending = snapshot.pending or {}
            snapshot.pending[#snapshot.pending + 1] = { time = rule.delay - age, key = hit.replaceKey,
                sourceId = action.id, component = hit, multiplier = 1 }
            return
        end
    end
end
function P.RestoreDetonation(snapshot, actions, lastUse, useEpoch, targetEpoch, playerNames, targetNames, now)
    if not snapshot or not CombatCue.State.Finite(now) then return end
    local latest, selected, remaining
    for _, action in ipairs(actions or {}) do
        local rule, used = action.detonation, lastUse and lastUse[action.id]
        local names = rule and (rule.selfBomb and playerNames or not rule.selfBomb and targetNames) or nil
        local visible = names and names[string.lower(action.name or "")]
        if rule and visible and visible.mine and CombatCue.State.Finite(visible.remaining) and visible.remaining > 0
            and (rule.selfBomb or (useEpoch and useEpoch[action.id] == targetEpoch))
            and CombatCue.State.Finite(used) and used <= now and now - used < rule.delay
            and (not latest or used > latest) then
            latest, selected = used, action
            remaining = math.min(rule.delay - (now - used), visible.remaining)
        end
    end
    if not selected or not selected.effects[1] then return end
    snapshot.pending = snapshot.pending or {}
    local component = CombatCue.State.Copy(selected.effects[1])
    for _, event in ipairs(snapshot.pending) do if event.key == component.replaceKey then return end end
    snapshot.pending[#snapshot.pending + 1] = { time = remaining, key = component.replaceKey,
        sourceId = selected.id, component = component, multiplier = 1 }
end
function P.RestoreFlyingBlade(snapshot, actions, lastUse, useEpoch, targetEpoch, names, now)
    local visible = names and names["flying blade"]
    if not snapshot or not visible or not visible.mine or not CombatCue.State.Finite(visible.remaining)
        or visible.remaining <= 0 or not CombatCue.State.Finite(now) then return end
    local latest, selected
    for _, action in ipairs(actions or {}) do
        local used = lastUse and lastUse[action.id]
        if action.flyingBlade and useEpoch and useEpoch[action.id] == targetEpoch and CombatCue.State.Finite(used)
            and used <= now and now - used < 5 and (not latest or used > latest) then
            latest, selected = used, action
        end
    end
    if not selected then return end
    snapshot.effects = snapshot.effects or {}
    snapshot.effects["skill:flying-blade:mark"] = { expires = math.min(5 - (now - latest), visible.remaining),
        target = true, sourceId = selected.id, damageMultiplier = 1, trackName = "flying blade" }
end
function P.NormalizeFlyingCost(action, visible, baseCost, mechanic)
    if not action or not action.flyingBlade or not visible or not visible.mine or not CombatCue.State.Finite(visible.remaining)
        or visible.remaining <= 0 or type(action.costs) ~= "table" then return end
    if (action.costs.stamina or 0) <= 0 and mechanic == COMBAT_MECHANIC_FLAGS_STAMINA
        and CombatCue.State.Finite(baseCost) and baseCost > 0 then action.costs.stamina = baseCost end
end
function P.RestoreThrive(snapshot, names, actions)
    local visible = names and names["thrive in chaos"]
    if not snapshot or not visible or not CombatCue.State.Finite(visible.remaining)
        or not CombatCue.State.Finite(visible.stacks) or visible.stacks < 1 or visible.remaining <= 0 then return end
    local perStack
    for _, action in ipairs(actions or {}) do
        for _, component in ipairs(action.effects or {}) do
            if component.thriveInChaos then perStack = component.thriveInChaos; break end
        end
        if perStack then break end
    end
    if not perStack then return end
    local stacks = CombatCue.State.Clamp(math.floor(visible.stacks), 1, 6)
    snapshot.effects = snapshot.effects or {}
    snapshot.effects["skill:thrive:power"] = { expires = math.min(15, visible.remaining),
        damageMultiplier = 1 + perStack * stacks, thriveStacks = stacks, trackName = "thrive in chaos" }
end
function P.RestoreRally(snapshot, actions, lastUse, names, now)
    local visible = names and names.rally
    if not snapshot or not visible or not CombatCue.State.Finite(visible.remaining)
        or visible.remaining <= 0 or not CombatCue.State.Finite(now) then return end
    local latest, selected, selectedId
    for _, action in ipairs(actions or {}) do
        local used = lastUse and lastUse[action.id]
        if P.Family(action.id) == "momentum" and CombatCue.State.Finite(used)
            and used <= now and now - used < 30 and (not latest or used > latest) then
            for _, effect in ipairs(action.effects or {}) do
                if effect.rallyEnd then latest, selected, selectedId = used, effect, action.id end
            end
        end
    end
    if not selected then return end
    local remaining = math.min(30 - (now - latest), visible.remaining)
    if remaining <= 0 then return end
    snapshot.pending = snapshot.pending or {}
    for _, event in ipairs(snapshot.pending) do if event.key == selected.replaceKey then return end end
    snapshot.pending[#snapshot.pending + 1] = { time = remaining, key = selected.replaceKey,
        sourceId = selectedId, component = CombatCue.State.Copy(selected), multiplier = 1 }
    -- Preserve elapsed time even if the visible duration is slightly shorter.
    snapshot.pending[#snapshot.pending].rallyStarted = -(now - latest)
end
function P.RestoreTraps(snapshot, actions, names)
    for _, action in ipairs(actions or {}) do
        local hit = groups[action.id] == "trap" and action.effects and action.effects[1]
        local dot = hit and hit.onHitGrants and hit.onHitGrants[1]
        local visible = dot and names and names[string.lower(action.name or "")]
        if visible and visible.mine == true and visible.remaining and visible.remaining > 0 then
            local tick = CombatCue.State.Copy(dot)
            tick.kind, tick.damageClass, tick.skillDot = "direct", "periodic", true
            snapshot.effects[dot.key] = { expires = visible.remaining, nextTick = dot.interval, interval = dot.interval,
                component = tick, multiplier = 1, sourceId = action.id, target = true }
        end
    end
end
function P.RestoreDeathStroke(snapshot, actions, names)
    for _, action in ipairs(actions or {}) do
        local hit = groups[action.id] == "deathstroke" and action.effects and action.effects[1]
        local mark = hit and hit.onHitEffect
        local observed = mark and names and names[string.lower(action.name or "")]
        if observed and observed.mine == true and observed.remaining and observed.remaining > 0 then
            snapshot.effects = snapshot.effects or {}
            snapshot.effects[mark.key] = { expires = observed.remaining, sourceId = action.id,
                damageMultiplier = mark.damageMultiplier, target = true }
        end
    end
end
function P.KillRewardId(id) return killerIds[id] == true end
function P.ResetKillRewards() killRewards = {} end
function P.ObserveKillReward(id, target, now, description)
    if not killerIds[id] or not target or target <= 0 then return end
    local action = P.Build(id, description, 0, false)
    local reward = action and action.effects[1] and action.effects[1].onHitKillReward
    if not reward then return end
    for key, row in pairs(killRewards) do
        if row.expires <= now then killRewards[key] = nil end
    end
    if not killRewards[target] then
        local count, oldestKey, oldest = 0, nil, math.huge
        for key, row in pairs(killRewards) do
            count = count + 1
            if row.expires < oldest then oldestKey, oldest = key, row.expires end
        end
        if count >= 64 and oldestKey then killRewards[oldestKey] = nil end
    end
    killRewards[target] = { id = id, health = reward.health, expires = now + reward.duration }
end
function P.RestoreKillReward(snapshot, target, now)
    local row = target and killRewards[target]
    if not row or row.expires <= now then return end
    snapshot.effects = snapshot.effects or {}
    snapshot.effects["kill-reward:killers-blade"] = { expires = row.expires - now, sourceId = row.id,
        component = { onTargetDeath = { health = row.health } } }
end
local runePrimes = {}
function P.ResetRunePrimes() runePrimes = {} end
function P.ObserveRunePrime(id, target, now, description)
    if not target or groups[id] ~= "arcanist-rune" or id % 10000000 ~= 182988 then return end
    local action = P.Build(id, description, 0, false)
    local rule = action and action.runePrime
    if not rule then return end
    for key, row in pairs(runePrimes) do if row.expires <= now then runePrimes[key] = nil end end
    if runePrimes[target] then return end
    local count, oldestKey, oldest = 0, nil, math.huge
    for key, row in pairs(runePrimes) do
        count = count + 1
        if row.expires < oldest then oldestKey, oldest = key, row.expires end
    end
    if count >= 16 and oldestKey then runePrimes[oldestKey] = nil end
    runePrimes[target] = { id = id, at = now, delay = rule.delay, key = rule.key,
        expires = now + rule.delay + rule.lockout }
end
function P.RestoreRunePrime(snapshot, actions, target, now)
    local row = target and runePrimes[target]
    if not row or row.expires <= now then return end
    snapshot.effects[row.key] = { expires = row.expires - now, target = true }
    local when = row.at + row.delay - now
    if when <= 0 then return end
    for _, action in ipairs(actions or {}) do
        if action.id == row.id then
            for _, component in ipairs(action.effects or {}) do
                if component.runeDetonation then
                    snapshot.pending[#snapshot.pending + 1] = { time = when, component = CombatCue.State.Copy(component),
                        multiplier = 1, sourceId = action.id }
                    return
                end
            end
        end
    end
end
-- Attach generation only to modeled actions. Hit-dependent generation assumes a hit.
function P.Decorate(actions)
    local whip, venomBars, fragmentChance = false, {}, nil
    for _, action in ipairs(actions) do
        if groups[action.id] == "whip" then whip = true end
        if P.IsVenom(action.id) and action.bar then venomBars[action.bar] = true end
        if groups[action.id] == "fragments" and action.fragmentChance then fragmentChance = action.fragmentChance end
    end
    for _, action in ipairs(actions) do
        local family = groups[action.id]
        if fragmentChance and not action.isUltimate then action.fragmentGenerator = { chance = fragmentChance, duration = 3 } end
        if whip and action.class == "dragonknight" and family ~= "whip" then
            action.mechanics = action.mechanics or {}
            action.mechanics[#action.mechanics + 1] = { key = "name:seething fury", generate = 1, cap = 3, duration = 10 }
        end
        -- Cephaliarch's Flail and Runeblades generate Crux.
        local flail = action.id == 183006 or action.id == 20183006
            or action.id == 30183006 or action.id == 40183006
        if family == "flail" and flail and action.effects and action.effects[1] then
            action.effects[1].onHitMechanic = { key = "name:crux", generate = 1, cap = 3, duration = 30 }
        elseif P.IsRunicTaunt(action.id) and action.effects and action.effects[1] then
            action.effects[1].onHitMechanic = { key = "name:crux", generate = 1, cap = 3, duration = 30 }
        end
        if venomBars[action.bar] and action.class == "necromancer" and family ~= "skull" then
            action.venomCharge = true
        end
    end
end
