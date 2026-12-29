CombatCue = CombatCue or {}
local CombatCue = CombatCue
-- Build-specific coverage. Recognition and live verification are separate.
CombatCue.Registry = {}
local R = CombatCue.Registry
local skillSource = "https://esoitem.uesp.net/viewSkills.php?version=51"
local statusSource = "https://hyperioxes.com/eso/guides/status-effects"
local traitSource = "https://eso-hub.com/en/guides/trait-research-guide"
local glyphSource = "https://eso-hub.com/en/enchanting-runes-and-glyphs"
local championSource = "https://eso-hub.com/en/champion-points"
-- These references identify focused offline scenarios. They do not imply
-- complete mechanic coverage or live verification.
local setTests = {
    ["heartland conqueror"] = "tests/heartland.lua",
    ["clever alchemist"] = "tests/clever_alchemist.lua",
    ["assassin's guile"] = "tests/assassins_guile.lua",
    ["sul-xan's torment"] = "tests/sulxan.lua", ["perfected sul-xan's torment"] = "tests/sulxan.lua",
    ["oakfather's retribution"] = "tests/oakfather.lua",
    ["draugrkin's grip"] = "tests/draugrkin.lua", ["titanborn strength"] = "tests/titanborn.lua",
    ["spell strategist"] = "tests/spell_strategist.lua",
    ["pillager's profit"] = "tests/pillagers_profit.lua", ["perfected pillager's profit"] = "tests/pillagers_profit.lua",
    ["roaring opportunist"] = "tests/roaring_opportunist.lua", ["perfected roaring opportunist"] = "tests/roaring_opportunist.lua",
    ["claw of yolnahkriin"] = "tests/yolnahkriin.lua", ["perfected claw of yolnahkriin"] = "tests/yolnahkriin.lua",
    ["markyn ring of majesty"] = "tests/markyn.lua",
    ["pearlescent ward"] = "tests/pearlescent.lua", ["perfected pearlescent ward"] = "tests/pearlescent.lua",
    ["sea-serpent's coil"] = "tests/sea_serpent.lua", ["mechanical acuity"] = "tests/mechanical_acuity.lua",
    ["innate axiom"] = "tests/class_power.lua", ["harpooner's wading kilt"] = "tests/harpooners_kilt.lua",
    ["berserking warrior"] = "tests/berserking_warrior.lua", ["armor of truth"] = "tests/armor_of_truth.lua",
    ["stuhn's favor"] = "tests/stuhns_favor.lua",
    ["tide-born wildstalker"] = "tests/tide_born.lua", ["highland sentinel"] = "tests/highland_sentinel.lua",
    ["aegis caller"] = "tests/aegis_caller.lua",
    ["whorl of the depths"] = "tests/whorl.lua", ["perfected whorl of the depths"] = "tests/whorl.lua",
    ["jorvuld's guidance"] = "tests/jorvuld.lua", ["eye of the grasp"] = "tests/eye_of_grasp.lua",
    ["night mother's gaze"] = "tests/night_mothers_gaze.lua",
    ["velothi ur-mage's amulet"] = "tests/gear.lua",
    ["arms of relequen"] = "tests/gear.lua", ["perfected arms of relequen"] = "tests/gear.lua",
    ["bahsei's mania"] = "tests/gear.lua", ["perfected bahsei's mania"] = "tests/gear.lua",
    ["coral riptide"] = "tests/gear.lua", ["perfected coral riptide"] = "tests/gear.lua",
    ["hexos' ward"] = "tests/gear.lua", ["strength of the automaton"] = "tests/gear.lua",
    ["pyrebrand"] = "tests/pyrebrand.lua",
    ["elemental succession"] = "tests/elemental_succession.lua",
    ["legacy of karth"] = "tests/legacy_of_karth.lua",
    ["new moon acolyte"] = "tests/new_moon.lua",
    ["vicious serpent"] = "tests/vicious_serpent.lua",
    ["false god's devotion"] = "tests/false_god.lua", ["perfected false god's devotion"] = "tests/false_god.lua",
    ["saxhleel champion"] = "tests/ultimate_sets.lua", ["perfected saxhleel champion"] = "tests/ultimate_sets.lua",
    ["master architect"] = "tests/ultimate_sets.lua", ["war machine"] = "tests/ultimate_sets.lua",
    ["elemental catalyst"] = "tests/elemental_catalyst.lua",
    ["burning spellweave"] = "tests/burning_spellweave.lua",
    ["spectral cloak"] = "tests/spectral_cloak.lua", ["perfected spectral cloak"] = "tests/spectral_cloak.lua",
    ["merciless charge"] = "tests/merciless_charge.lua", ["perfected merciless charge"] = "tests/merciless_charge.lua",
    ["viper's sting"] = "tests/vipers_sting.lua",
    ["way of fire"] = "tests/way_of_fire.lua",
    ["powerful assault"] = "tests/powerful_assault.lua",
    ["sergeant's mail"] = "tests/sergeants_mail.lua",
    ["storm master"] = "tests/monster_weapon_sets.lua", ["noble duelist's silks"] = "tests/monster_weapon_sets.lua",
    ["infallible mage"] = "tests/infallible_mage.lua",
    ["twice-fanged serpent"] = "tests/twice_fanged.lua",
    ["queen's elegance"] = "tests/queens_elegance.lua",
    ["undaunted infiltrator"] = "tests/undaunted_weapon.lua", ["undaunted unweaver"] = "tests/undaunted_weapon.lua",
    ["spell power cure"] = "tests/spell_power_cure.lua",
    ["pillar of nirn"] = "tests/pillar_of_nirn.lua",
    ["oakensoul ring"] = "tests/oakensoul.lua",
    ["mora scribe's thesis"] = "tests/mora_scribe.lua", ["perfected mora scribe's thesis"] = "tests/mora_scribe.lua",
    ["ring of the pale order"] = "tests/pale_order.lua",
    ["the morag tong"] = "tests/morag_tong.lua",
    ["ansuul's torment"] = "tests/ansuul.lua", ["perfected ansuul's torment"] = "tests/ansuul.lua",
    ["disciplined slash"] = "tests/reverse.lua", ["perfected disciplined slash"] = "tests/reverse.lua",
    ["z'en's redress"] = "tests/zens_redress.lua",
    ["azureblight reaper"] = "tests/azureblight.lua",
    ["runecarver's blaze"] = "tests/runecarver.lua",
    ["nerien'eth"] = "tests/gear_procs.lua",
    ["venomous smite"] = "tests/venomous.lua",
    ["shadow of the red mountain"] = "tests/red_mountain.lua",
    ["rallying cry"] = "tests/rallying_cry.lua",
    ["kinras's wrath"] = "tests/kinras.lua",
    ["tzogvin's warband"] = "tests/tzogvin.lua",
    ["kjalnar's nightmare"] = "tests/gear_procs.lua",
}
local twoPieceTests = { ["nerien'eth"] = true, ["kjalnar's nightmare"] = true,
    ["disciplined slash"] = true, ["perfected disciplined slash"] = true }
local onePieceTests = { ["ring of the pale order"] = true, ["oakensoul ring"] = true,
    ["markyn ring of majesty"] = true, ["sea-serpent's coil"] = true,
    ["harpooner's wading kilt"] = true, ["velothi ur-mage's amulet"] = true }
local abilityTests = {
    [32455] = "tests/werewolf_slot.lua", [42356] = "tests/werewolf_slot.lua",
    [42357] = "tests/werewolf_slot.lua", [42358] = "tests/werewolf_slot.lua",
    [39075] = "tests/werewolf_slot.lua", [42365] = "tests/werewolf_slot.lua",
    [42366] = "tests/werewolf_slot.lua", [42367] = "tests/werewolf_slot.lua",
    [39076] = "tests/werewolf_slot.lua", [42377] = "tests/werewolf_slot.lua",
    [42378] = "tests/werewolf_slot.lua", [42379] = "tests/werewolf_slot.lua",
    [103543] = "tests/mend_wounds.lua", [20103543] = "tests/mend_wounds.lua", [30103543] = "tests/mend_wounds.lua", [40103543] = "tests/mend_wounds.lua",
    [103747] = "tests/mend_wounds.lua", [20103747] = "tests/mend_wounds.lua", [30103747] = "tests/mend_wounds.lua", [40103747] = "tests/mend_wounds.lua",
    [103755] = "tests/mend_wounds.lua", [20103755] = "tests/mend_wounds.lua", [30103755] = "tests/mend_wounds.lua", [40103755] = "tests/mend_wounds.lua",
    [32986] = "tests/mist_form.lua", [41807] = "tests/mist_form.lua", [41808] = "tests/mist_form.lua", [41809] = "tests/mist_form.lua",
    [38963] = "tests/mist_form.lua", [41813] = "tests/mist_form.lua", [41814] = "tests/mist_form.lua", [41815] = "tests/mist_form.lua",
    [38965] = "tests/mist_form.lua", [41822] = "tests/mist_form.lua", [41823] = "tests/mist_form.lua", [41824] = "tests/mist_form.lua",
    [132141] = "tests/blood_frenzy.lua", [20132141] = "tests/blood_frenzy.lua", [30132141] = "tests/blood_frenzy.lua", [40132141] = "tests/blood_frenzy.lua",
    [134160] = "tests/blood_frenzy.lua", [20134160] = "tests/blood_frenzy.lua", [30134160] = "tests/blood_frenzy.lua", [40134160] = "tests/blood_frenzy.lua",
    [135841] = "tests/blood_frenzy.lua", [20135841] = "tests/blood_frenzy.lua", [30135841] = "tests/blood_frenzy.lua", [40135841] = "tests/blood_frenzy.lua",
    [85564] = "tests/natures_grasp.lua", [93932] = "tests/natures_grasp.lua", [93933] = "tests/natures_grasp.lua", [93934] = "tests/natures_grasp.lua",
    [85858] = "tests/natures_grasp.lua", [93938] = "tests/natures_grasp.lua", [93939] = "tests/natures_grasp.lua", [93940] = "tests/natures_grasp.lua",
    [85859] = "tests/natures_grasp.lua", [93935] = "tests/natures_grasp.lua", [93936] = "tests/natures_grasp.lua", [93937] = "tests/natures_grasp.lua",
    [103478] = "tests/undo.lua", [20103478] = "tests/undo.lua", [30103478] = "tests/undo.lua", [40103478] = "tests/undo.lua",
    [103557] = "tests/undo.lua", [20103557] = "tests/undo.lua", [30103557] = "tests/undo.lua", [40103557] = "tests/undo.lua",
    [103564] = "tests/undo.lua", [20103564] = "tests/undo.lua", [30103564] = "tests/undo.lua", [40103564] = "tests/undo.lua",
    [32624] = "tests/scion.lua", [41918] = "tests/scion.lua", [41919] = "tests/scion.lua", [41920] = "tests/scion.lua",
    [38931] = "tests/scion.lua", [41933] = "tests/scion.lua", [41936] = "tests/scion.lua", [41937] = "tests/scion.lua",
    [38932] = "tests/scion.lua", [41924] = "tests/scion.lua", [41925] = "tests/scion.lua", [41926] = "tests/scion.lua",
    [83465] = "tests/rapid_fire.lua", [86582] = "tests/rapid_fire.lua", [86584] = "tests/rapid_fire.lua", [86586] = "tests/rapid_fire.lua",
    [85257] = "tests/rapid_fire.lua", [86597] = "tests/rapid_fire.lua", [86600] = "tests/rapid_fire.lua", [86603] = "tests/rapid_fire.lua",
    [38571] = "tests/purge.lua", [46626] = "tests/purge.lua", [46628] = "tests/purge.lua", [46630] = "tests/purge.lua",
    [40232] = "tests/purge.lua", [46632] = "tests/purge.lua", [46634] = "tests/purge.lua", [46636] = "tests/purge.lua",
    [40234] = "tests/purge.lua", [46638] = "tests/purge.lua", [46641] = "tests/purge.lua", [46644] = "tests/purge.lua",
    [38563] = "tests/war_horn.lua", [46525] = "tests/war_horn.lua", [46527] = "tests/war_horn.lua", [46529] = "tests/war_horn.lua",
    [40223] = "tests/war_horn.lua", [46531] = "tests/war_horn.lua", [46534] = "tests/war_horn.lua", [46537] = "tests/war_horn.lua",
    [40220] = "tests/war_horn.lua", [46540] = "tests/war_horn.lua", [46543] = "tests/war_horn.lua", [46546] = "tests/war_horn.lua",
    [38573] = "tests/barrier.lua", [46607] = "tests/barrier.lua", [46608] = "tests/barrier.lua", [46609] = "tests/barrier.lua",
    [40237] = "tests/barrier.lua", [46610] = "tests/barrier.lua", [46612] = "tests/barrier.lua", [46614] = "tests/barrier.lua",
    [40239] = "tests/barrier.lua", [46616] = "tests/barrier.lua", [46619] = "tests/barrier.lua", [46622] = "tests/barrier.lua",
    [86175] = "tests/frozen_gate.lua", [86176] = "tests/frozen_gate.lua", [86177] = "tests/frozen_gate.lua", [86178] = "tests/frozen_gate.lua",
    [86179] = "tests/frozen_gate.lua", [86180] = "tests/frozen_gate.lua", [86181] = "tests/frozen_gate.lua", [86182] = "tests/frozen_gate.lua",
    [86183] = "tests/frozen_gate.lua", [86184] = "tests/frozen_gate.lua", [86185] = "tests/frozen_gate.lua", [86186] = "tests/frozen_gate.lua",
    [115177] = "tests/grasp.lua", [20115177] = "tests/grasp.lua", [30115177] = "tests/grasp.lua", [40115177] = "tests/grasp.lua",
    [118308] = "tests/grasp.lua", [20118308] = "tests/grasp.lua", [30118308] = "tests/grasp.lua", [40118308] = "tests/grasp.lua",
    [118352] = "tests/grasp.lua", [20118352] = "tests/grasp.lua", [30118352] = "tests/grasp.lua", [40118352] = "tests/grasp.lua",
    [28025] = "tests/encase.lua", [30083] = "tests/encase.lua", [30085] = "tests/encase.lua", [30087] = "tests/encase.lua",
    [28308] = "tests/encase.lua", [30089] = "tests/encase.lua", [30092] = "tests/encase.lua", [30095] = "tests/encase.lua",
    [185921] = "tests/encase.lua", [20185921] = "tests/encase.lua", [30185921] = "tests/encase.lua", [40185921] = "tests/encase.lua",
    [85552] = "tests/living_vines.lua", [93875] = "tests/living_vines.lua", [93876] = "tests/living_vines.lua", [93877] = "tests/living_vines.lua",
    [85850] = "tests/living_vines.lua", [93878] = "tests/living_vines.lua", [93879] = "tests/living_vines.lua", [93880] = "tests/living_vines.lua",
    [85851] = "tests/living_vines.lua", [93881] = "tests/living_vines.lua", [93882] = "tests/living_vines.lua", [93883] = "tests/living_vines.lua",
    [22223] = "tests/rite_of_passage.lua", [27388] = "tests/rite_of_passage.lua", [27392] = "tests/rite_of_passage.lua", [27396] = "tests/rite_of_passage.lua",
    [22226] = "tests/rite_of_passage.lua", [27419] = "tests/rite_of_passage.lua", [27423] = "tests/rite_of_passage.lua", [27427] = "tests/rite_of_passage.lua",
    [22229] = "tests/rite_of_passage.lua", [27401] = "tests/rite_of_passage.lua", [27407] = "tests/rite_of_passage.lua", [27413] = "tests/rite_of_passage.lua",
    [85532] = "tests/healing_forest.lua", [93966] = "tests/healing_forest.lua", [93967] = "tests/healing_forest.lua", [93968] = "tests/healing_forest.lua",
    [85804] = "tests/healing_forest.lua", [93969] = "tests/healing_forest.lua", [93970] = "tests/healing_forest.lua", [93971] = "tests/healing_forest.lua",
    [85807] = "tests/healing_forest.lua", [93972] = "tests/healing_forest.lua", [93973] = "tests/healing_forest.lua", [93974] = "tests/healing_forest.lua",
    [85578] = "tests/healing_seed.lua", [93802] = "tests/healing_seed.lua", [93803] = "tests/healing_seed.lua", [93804] = "tests/healing_seed.lua",
    [85840] = "tests/healing_seed.lua", [93805] = "tests/healing_seed.lua", [93806] = "tests/healing_seed.lua", [93807] = "tests/healing_seed.lua",
    [85845] = "tests/healing_seed.lua", [93808] = "tests/healing_seed.lua", [93809] = "tests/healing_seed.lua", [93810] = "tests/healing_seed.lua",
    [85539] = "tests/lotus.lua", [93906] = "tests/lotus.lua", [93907] = "tests/lotus.lua", [93908] = "tests/lotus.lua", [85854] = "tests/lotus.lua", [93909] = "tests/lotus.lua", [93910] = "tests/lotus.lua", [93911] = "tests/lotus.lua", [85855] = "tests/lotus.lua", [93912] = "tests/lotus.lua", [93913] = "tests/lotus.lua", [93914] = "tests/lotus.lua",
    [25352] = "tests/fear.lua", [38061] = "tests/fear.lua", [38063] = "tests/fear.lua", [38065] = "tests/fear.lua", [37470] = "tests/fear.lua", [38067] = "tests/fear.lua", [38071] = "tests/fear.lua", [38075] = "tests/fear.lua", [37475] = "tests/fear.lua", [38080] = "tests/fear.lua", [38088] = "tests/fear.lua", [38096] = "tests/fear.lua",
    [29037] = "tests/fossilize.lua", [33888] = "tests/fossilize.lua",
    [33893] = "tests/fossilize.lua", [33898] = "tests/fossilize.lua",
    [32685] = "tests/fossilize.lua", [33903] = "tests/fossilize.lua",
    [33912] = "tests/fossilize.lua", [33921] = "tests/fossilize.lua",
    [32678] = "tests/fossilize.lua", [33930] = "tests/fossilize.lua",
    [33937] = "tests/fossilize.lua", [33944] = "tests/fossilize.lua",
    [115115] = "tests/death_scythe.lua", [20115115] = "tests/death_scythe.lua",
    [30115115] = "tests/death_scythe.lua", [40115115] = "tests/death_scythe.lua",
    [118223] = "tests/death_scythe.lua", [20118223] = "tests/death_scythe.lua",
    [30118223] = "tests/death_scythe.lua", [40118223] = "tests/death_scythe.lua",
    [118226] = "tests/death_scythe.lua", [20118226] = "tests/death_scythe.lua",
    [30118226] = "tests/death_scythe.lua", [40118226] = "tests/death_scythe.lua",
    [29071] = "tests/obsidian_shield.lua", [33862] = "tests/obsidian_shield.lua",
    [33864] = "tests/obsidian_shield.lua", [33866] = "tests/obsidian_shield.lua",
    [29224] = "tests/obsidian_shield.lua", [33868] = "tests/obsidian_shield.lua",
    [33870] = "tests/obsidian_shield.lua", [33872] = "tests/obsidian_shield.lua",
    [32673] = "tests/obsidian_shield.lua", [33875] = "tests/obsidian_shield.lua",
    [33878] = "tests/obsidian_shield.lua", [33881] = "tests/obsidian_shield.lua",
    [15957] = "tests/magma_armor.lua",
    [19976] = "tests/magma_armor.lua",
    [19979] = "tests/magma_armor.lua",
    [19982] = "tests/magma_armor.lua",
    [17874] = "tests/magma_armor.lua",
    [33835] = "tests/magma_armor.lua",
    [33838] = "tests/magma_armor.lua",
    [33841] = "tests/magma_armor.lua",
    [17878] = "tests/magma_armor.lua",
    [33844] = "tests/magma_armor.lua",
    [33848] = "tests/magma_armor.lua",
    [33852] = "tests/magma_armor.lua",
    [28988] = "tests/dragonknight_standard.lua",
    [33955] = "tests/dragonknight_standard.lua",
    [33959] = "tests/dragonknight_standard.lua",
    [33963] = "tests/dragonknight_standard.lua",
    [32958] = "tests/dragonknight_standard.lua",
    [33967] = "tests/dragonknight_standard.lua",
    [33977] = "tests/dragonknight_standard.lua",
    [33987] = "tests/dragonknight_standard.lua",
    [32947] = "tests/dragonknight_standard.lua",
    [34009] = "tests/dragonknight_standard.lua",
    [34015] = "tests/dragonknight_standard.lua",
    [34021] = "tests/dragonknight_standard.lua",
    [23806] = "tests/lava_whip.lua",
    [20803] = "tests/lava_whip.lua",
    [23809] = "tests/lava_whip.lua",
    [23811] = "tests/lava_whip.lua",
    [20816] = "tests/lava_whip.lua",
    [23831] = "tests/lava_whip.lua",
    [23916] = "tests/lava_whip.lua",
    [23924] = "tests/lava_whip.lua",
    [20917] = "tests/dragonfire.lua",
    [34027] = "tests/dragonfire.lua",
    [34029] = "tests/dragonfire.lua",
    [34031] = "tests/dragonfire.lua",
    [20944] = "tests/dragonfire.lua",
    [34033] = "tests/dragonfire.lua",
    [34036] = "tests/dragonfire.lua",
    [34039] = "tests/dragonfire.lua",
    [20930] = "tests/dragonfire.lua",
    [34042] = "tests/dragonfire.lua",
    [34045] = "tests/dragonfire.lua",
    [34048] = "tests/dragonfire.lua",
    [32719] = "tests/dragonfire.lua",
    [33662] = "tests/dragonfire.lua",
    [33665] = "tests/dragonfire.lua",
    [33668] = "tests/dragonfire.lua",
    [33308] = "tests/offering.lua",
    [36098] = "tests/offering.lua",
    [36104] = "tests/offering.lua",
    [36109] = "tests/offering.lua",
    [34721] = "tests/offering.lua",
    [36118] = "tests/offering.lua",
    [36124] = "tests/offering.lua",
    [36129] = "tests/offering.lua",
    [34727] = "tests/offering.lua",
    [36134] = "tests/offering.lua",
    [36139] = "tests/offering.lua",
    [36144] = "tests/offering.lua",
    [29004] = "tests/dragon_blood.lua",
    [33405] = "tests/dragon_blood.lua",
    [33616] = "tests/dragon_blood.lua",
    [33619] = "tests/dragon_blood.lua",
    [32744] = "tests/dragon_blood.lua",
    [33622] = "tests/dragon_blood.lua",
    [33627] = "tests/dragon_blood.lua",
    [33632] = "tests/dragon_blood.lua",
    [32722] = "tests/dragon_blood.lua",
    [33638] = "tests/dragon_blood.lua",
    [33642] = "tests/dragon_blood.lua",
    [33646] = "tests/dragon_blood.lua",
    [85536] = "tests/fungal_growth.lua",
    [93769] = "tests/fungal_growth.lua",
    [93770] = "tests/fungal_growth.lua",
    [93771] = "tests/fungal_growth.lua",
    [85862] = "tests/fungal_growth.lua",
    [93772] = "tests/fungal_growth.lua",
    [93773] = "tests/fungal_growth.lua",
    [93774] = "tests/fungal_growth.lua",
    [85863] = "tests/fungal_growth.lua",
    [93775] = "tests/fungal_growth.lua",
    [93776] = "tests/fungal_growth.lua",
    [93777] = "tests/fungal_growth.lua",
    [115206] = "tests/bone_armor.lua",
    [20115206] = "tests/bone_armor.lua",
    [30115206] = "tests/bone_armor.lua",
    [40115206] = "tests/bone_armor.lua",
    [118237] = "tests/bone_armor.lua",
    [20118237] = "tests/bone_armor.lua",
    [30118237] = "tests/bone_armor.lua",
    [40118237] = "tests/bone_armor.lua",
    [118244] = "tests/bone_armor.lua",
    [20118244] = "tests/bone_armor.lua",
    [30118244] = "tests/bone_armor.lua",
    [40118244] = "tests/bone_armor.lua",
    [183261] = "tests/runemend.lua",
    [20183261] = "tests/runemend.lua",
    [30183261] = "tests/runemend.lua",
    [40183261] = "tests/runemend.lua",
    [186189] = "tests/runemend.lua",
    [20186189] = "tests/runemend.lua",
    [30186189] = "tests/runemend.lua",
    [40186189] = "tests/runemend.lua",
    [186191] = "tests/runemend.lua",
    [20186191] = "tests/runemend.lua",
    [30186191] = "tests/runemend.lua",
    [40186191] = "tests/runemend.lua",
    [86148] = "tests/arctic_wind.lua",
    [86149] = "tests/arctic_wind.lua",
    [86150] = "tests/arctic_wind.lua",
    [86151] = "tests/arctic_wind.lua",
    [86152] = "tests/arctic_wind.lua",
    [86153] = "tests/arctic_wind.lua",
    [86154] = "tests/arctic_wind.lua",
    [86155] = "tests/arctic_wind.lua",
    [86122] = "tests/bone_armor.lua",
    [86123] = "tests/bone_armor.lua",
    [86124] = "tests/bone_armor.lua",
    [86125] = "tests/bone_armor.lua",
    [86126] = "tests/bone_armor.lua",
    [86127] = "tests/bone_armor.lua",
    [86128] = "tests/bone_armor.lua",
    [86129] = "tests/bone_armor.lua",
    [22250] = "tests/rushed_ceremony.lua", [24198] = "tests/rushed_ceremony.lua", [24201] = "tests/rushed_ceremony.lua", [24204] = "tests/rushed_ceremony.lua",
    [22253] = "tests/rushed_ceremony.lua", [24207] = "tests/rushed_ceremony.lua", [24210] = "tests/rushed_ceremony.lua", [24213] = "tests/rushed_ceremony.lua",
    [22256] = "tests/rushed_ceremony.lua", [24216] = "tests/rushed_ceremony.lua", [24219] = "tests/rushed_ceremony.lua", [24222] = "tests/rushed_ceremony.lua",
    [23210] = "tests/lightning_form.lua", [30229] = "tests/lightning_form.lua", [30232] = "tests/lightning_form.lua", [30235] = "tests/lightning_form.lua",
    [23231] = "tests/lightning_form.lua", [30238] = "tests/lightning_form.lua", [30241] = "tests/lightning_form.lua", [30244] = "tests/lightning_form.lua",
    [23213] = "tests/lightning_form.lua", [30247] = "tests/lightning_form.lua", [30251] = "tests/lightning_form.lua", [30255] = "tests/lightning_form.lua",
    [24158] = "tests/bound_armor.lua", [30410] = "tests/bound_armor.lua", [30414] = "tests/bound_armor.lua", [30418] = "tests/bound_armor.lua",
    [24163] = "tests/bound_armor.lua", [30437] = "tests/bound_armor.lua", [30441] = "tests/bound_armor.lua", [30445] = "tests/bound_armor.lua",
    [30538] = "tests/storm_atronach.lua", [30575] = "tests/storm_atronach.lua", [30553] = "tests/storm_atronach.lua",
    [28302] = "tests/reverse.lua", [39919] = "tests/reverse.lua", [39925] = "tests/reverse.lua", [39928] = "tests/reverse.lua",
    [38823] = "tests/reverse.lua", [39932] = "tests/reverse.lua", [39937] = "tests/reverse.lua", [39942] = "tests/reverse.lua",
    [38819] = "tests/reverse.lua", [39948] = "tests/reverse.lua", [39952] = "tests/reverse.lua", [39957] = "tests/reverse.lua",
    [28279] = "tests/uppercut.lua", [39962] = "tests/uppercut.lua", [39965] = "tests/uppercut.lua", [39968] = "tests/uppercut.lua",
    [38814] = "tests/uppercut.lua", [39976] = "tests/uppercut.lua", [39980] = "tests/uppercut.lua", [39984] = "tests/uppercut.lua",
    [38807] = "tests/uppercut.lua", [40000] = "tests/uppercut.lua", [40004] = "tests/uppercut.lua", [40008] = "tests/uppercut.lua",
    [28448] = "tests/charge.lua", [38778] = "tests/charge.lua", [38788] = "tests/charge.lua",
    [21763] = "tests/light_storage.lua", [21765] = "tests/light_storage.lua",
    [27569] = "tests/light_storage.lua", [27578] = "tests/light_storage.lua", [27587] = "tests/light_storage.lua",
    [27534] = "tests/light_storage.lua", [27549] = "tests/light_storage.lua", [27558] = "tests/light_storage.lua",
    [37532] = "tests/death_stroke.lua", [37545] = "tests/death_stroke.lua", [37518] = "tests/death_stroke.lua",
    [35590] = "tests/assassins_blade.lua", [35584] = "tests/assassins_blade.lua", [35596] = "tests/assassins_blade.lua",
    [183006] = "tests/ink.lua", [185817] = "tests/advanced.lua", [185823] = "tests/advanced.lua",
    [46324] = "tests/fragments.lua", [47565] = "tests/fragments.lua",
    [23678] = "tests/skill_procs.lua", [32166] = "tests/skill_procs.lua",
    [40382] = "tests/traps.lua", [24165] = "tests/bound_armaments.lua",
    [183165] = "tests/runic_taunts.lua", [183430] = "tests/runic_taunts.lua",
    [186531] = "tests/runic_taunts.lua",
    [38989] = "tests/taunts.lua", [30343] = "tests/mages_fury.lua",

    [28882] = "tests/snipe.lua", [40890] = "tests/snipe.lua", [40891] = "tests/snipe.lua",
    [40892] = "tests/snipe.lua", [38685] = "tests/snipe.lua", [40893] = "tests/snipe.lua",
    [40895] = "tests/snipe.lua", [40897] = "tests/snipe.lua", [38687] = "tests/snipe.lua",
    [40899] = "tests/snipe.lua", [40903] = "tests/snipe.lua", [40907] = "tests/snipe.lua",
    [31632] = "tests/fire_rune.lua", [42293] = "tests/fire_rune.lua", [42299] = "tests/fire_rune.lua",
    [42305] = "tests/fire_rune.lua", [40470] = "tests/fire_rune.lua", [42311] = "tests/fire_rune.lua",
    [42319] = "tests/fire_rune.lua", [42327] = "tests/fire_rune.lua", [40465] = "tests/fire_rune.lua",
    [42335] = "tests/fire_rune.lua", [42342] = "tests/fire_rune.lua", [42349] = "tests/fire_rune.lua",
    [31271] = "tests/arrow_spray.lua", [40759] = "tests/arrow_spray.lua", [40762] = "tests/arrow_spray.lua",
    [40765] = "tests/arrow_spray.lua", [38705] = "tests/arrow_spray.lua", [40769] = "tests/arrow_spray.lua",
    [40773] = "tests/arrow_spray.lua", [40777] = "tests/arrow_spray.lua", [38701] = "tests/arrow_spray.lua",
    [40781] = "tests/arrow_spray.lua", [40785] = "tests/arrow_spray.lua", [40789] = "tests/arrow_spray.lua",
    [61487] = "tests/detonation.lua", [63278] = "tests/detonation.lua", [63281] = "tests/detonation.lua",
    [63284] = "tests/detonation.lua", [61491] = "tests/detonation.lua", [63287] = "tests/detonation.lua",
    [63290] = "tests/detonation.lua", [63293] = "tests/detonation.lua", [61500] = "tests/detonation.lua",
    [63296] = "tests/detonation.lua", [63299] = "tests/detonation.lua", [63302] = "tests/detonation.lua",
    [21157] = "tests/hidden_blade.lua", [40604] = "tests/hidden_blade.lua", [40607] = "tests/hidden_blade.lua",
    [40610] = "tests/hidden_blade.lua", [38914] = "tests/hidden_blade.lua", [40613] = "tests/hidden_blade.lua",
    [40616] = "tests/hidden_blade.lua", [40619] = "tests/hidden_blade.lua", [38910] = "tests/hidden_blade.lua",
    [40622] = "tests/hidden_blade.lua", [40625] = "tests/hidden_blade.lua", [40628] = "tests/hidden_blade.lua",
    [24578] = "tests/rune_cage.lua", [30167] = "tests/rune_cage.lua", [30172] = "tests/rune_cage.lua",
    [30177] = "tests/rune_cage.lua",
    [28591] = "tests/weapon_execute_taunt.lua", [40708] = "tests/weapon_execute_taunt.lua", [40711] = "tests/weapon_execute_taunt.lua",
    [40714] = "tests/weapon_execute_taunt.lua", [38861] = "tests/weapon_execute_taunt.lua", [40738] = "tests/weapon_execute_taunt.lua",
    [40741] = "tests/weapon_execute_taunt.lua", [40744] = "tests/weapon_execute_taunt.lua", [38891] = "tests/weapon_execute_taunt.lua",
    [40717] = "tests/weapon_execute_taunt.lua", [40724] = "tests/weapon_execute_taunt.lua", [40731] = "tests/weapon_execute_taunt.lua",
    [28306] = "tests/weapon_execute_taunt.lua", [41473] = "tests/weapon_execute_taunt.lua", [41475] = "tests/weapon_execute_taunt.lua",
    [41477] = "tests/weapon_execute_taunt.lua", [38250] = "tests/weapon_execute_taunt.lua", [41491] = "tests/weapon_execute_taunt.lua",
    [41494] = "tests/weapon_execute_taunt.lua", [41497] = "tests/weapon_execute_taunt.lua", [38256] = "tests/weapon_execute_taunt.lua",
    [41479] = "tests/weapon_execute_taunt.lua", [41483] = "tests/weapon_execute_taunt.lua", [41487] = "tests/weapon_execute_taunt.lua",
    [39475] = "tests/inner_fire.lua", [43353] = "tests/inner_fire.lua", [43358] = "tests/inner_fire.lua",
    [43363] = "tests/inner_fire.lua", [42060] = "tests/inner_fire.lua", [43383] = "tests/inner_fire.lua",
    [43388] = "tests/inner_fire.lua", [43393] = "tests/inner_fire.lua", [42056] = "tests/inner_fire.lua",
    [43368] = "tests/inner_fire.lua", [43373] = "tests/inner_fire.lua", [43378] = "tests/inner_fire.lua",
}
for _, group in ipairs({
    { "tests/bone_shield.lua", 39369, 43304, 43307, 43310, 42138, 43313, 43318, 43323, 42176, 43328, 43331, 43334 },
    { "tests/shielded_assault.lua", 38401, 41518, 41522, 41526 },
    { "tests/berserker_strike.lua", 83216, 86269, 86272, 86275, 83238, 86287, 86291, 86295 },
    { "tests/bow_ultimates.lua", 85451, 86614, 86617, 86620, 28879, 40852, 40855, 40858, 38672, 40861, 40865, 40869, 38669, 40873, 40878, 40883 },
    { "tests/elemental_storm.lua", 83619, 86481, 86483, 86485, 83642, 86530, 86532, 86534 },
    { "tests/volendrung.lua", 117979, 116094, 116093, 116096, 117985 },
    { "tests/guard_bond.lua", 61511, 63308, 63313, 63318, 61536, 63323, 63329, 63335, 61529, 63341, 63346, 63351 },
    { "tests/siege_shield.lua", 38570, 46649, 46651, 46653, 40229, 46655, 46658, 46661, 40226, 46664, 46667, 46670 },
}) do
    for i = 2, #group do abilityTests[group[i]] = group[1] end
end
local function normalized(text)
    return string.lower(text or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
end

function R.Build(gear, passives, actions, championRows, glyphs, english, championPassives, slotCoverage)
    local rows = {}
    local function add(category, name, status, source, detail, testEvidence)
        rows[#rows + 1] = { category = category, name = tostring(name or "?"), status = status,
            source = source, detail = detail, patch = "Update 51", live = "pending",
            testEvidence = testEvidence, testStatus = testEvidence and "focused offline scenario" or "no dedicated case recorded" }
    end
    for bar, data in pairs(gear and gear.bars or {}) do
        for _, set in pairs(data.sets or {}) do
            for _, bonus in pairs(set.bonuses or {}) do
                local count = bonus.perfected and set.perfected or set.total
                if bonus.active then
                    local status = CombatCue.Bonuses.BonusStatus(set, bonus, english)
                    local source = CombatCue.Bonuses.SetSource(set.name)
                    local state = status == "unknown" and "unsupported" or
                        (status == "static" and "modeled" or "estimated")
                    local name = normalized(set.name)
                    local required = onePieceTests[name] and 1 or ((twoPieceTests[name] or name == "merciless charge" or name == "perfected merciless charge"
                        or name == "spectral cloak" or name == "perfected spectral cloak") and 2 or 5)
                    local permanent = english and CombatCue.Build.PermanentSetRule(bonus.description)
                    local heartland = english and name == "heartland conqueror" and bonus.required == 5
                        and CombatCue.Build.HeartlandRule(bonus.description)
                    local test = permanent and "tests/permanent_sets.lua" or (status == "estimated proc" or status == "partial proc"
                        or (status == "conditional" and setTests[name] ~= nil)
                        or (status == "estimated arena" and setTests[name] ~= nil))
                        and bonus.required == required and setTests[name] or nil
                    if heartland then test = "tests/heartland.lua" end
                    if set.suppressionUnknown then
                        if state == "modeled" then state = "estimated" end
                        status = status .. " · suppression unverified"
                    end
                    add("sets", (set.name or set.id) .. " " .. bonus.required .. "pc · bar " .. bar,
                        state, source and source.url, status, test)
                end
            end
        end
        for _, item in ipairs(data.items or {}) do
            if item.trait and item.traitDescription then
                local description = english and CombatCue.Equipment.BonusUsable(item.traitSuppression, "trait")
                    and item.traitDescription or nil
                local stat = CombatCue.Build.ParseStatic(description)
                local jewelry = item.slotName == "NECK" or item.slotName == "RING1" or item.slotName == "RING2"
                local jewelryResources = jewelry and CombatCue.Build.JewelryResources(description)
                local jewelryInfused = jewelry and CombatCue.Build.JewelryEnchantBonus(description)
                local conditional = CombatCue.Build.Bloodthirsty(description) or CombatCue.Build.Charged(description)
                    or (item.bar and CombatCue.Build.Decisive(description)) or CombatCue.Build.ArmorTrait(description)
                local infused = false
                if description and item.bar and ITEM_TRAIT_TYPE_WEAPON_INFUSED and item.trait == ITEM_TRAIT_TYPE_WEAPON_INFUSED then
                    local effect, cooldown = CombatCue.Enchants.Infused(item)
                    infused = effect > 1 or cooldown < 1
                end
                local status = CombatCue.Equipment.Suppressed(item.traitSuppression, "trait") and "inactive"
                    or nil
                    or ((stat or conditional or infused or jewelryResources or jewelryInfused) and "estimated" or "unsupported")
                add("traits", item.slotName .. " · bar " .. bar, status, traitSource,
                    (infused and "Scales recognized weapon enchantments" or item.traitDescription)
                        .. (CombatCue.Equipment.SuppressionState(item.traitSuppression, "trait") == "unknown" and " · suppression unverified" or ""),
                    (jewelryResources or jewelryInfused) and "tests/jewelry_traits.lua" or nil)
            end
            if item.enchantDescription and item.enchantDescription ~= "" then
                local proc = item.bar and glyphs and glyphs["enchant:" .. item.slotName]
                local static = not item.bar and english and (CombatCue.Build.ParseStatic(item.enchantDescription)
                    or CombatCue.Build.CostGlyph(item.enchantDescription))
                local status = CombatCue.Equipment.Suppressed(item.enchantSuppression, "enchant") and "inactive"
                    or nil
                    or ((proc or static) and "estimated" or "unsupported")
                add("enchants", item.slotName .. " · bar " .. bar, status, glyphSource, item.enchantDescription
                    .. (CombatCue.Equipment.SuppressionState(item.enchantSuppression, "enchant") == "unknown" and " · suppression unverified" or ""))
            end
            if item.poison and item.poison.present then
                local modeled = english and CombatCue.Enchants.Poison(item.poison.description)
                local status = CombatCue.Equipment.Suppressed(item.poison.suppression, "poison") and "inactive"
                    or nil
                    or (modeled and "estimated" or "unsupported")
                add("enchants", item.slotName .. " poison · bar " .. bar, status,
                    "https://forums.elderscrollsonline.com/en/discussion/263662/pts-patch-notes-v2-4-1/p1",
                    (item.poison.description or "Poison effect unmodeled")
                        .. (CombatCue.Equipment.SuppressionState(item.poison.suppression, "poison") == "unknown" and " · suppression unverified" or ""))
            end
        end
    end
    for _, passive in ipairs(passives and passives.purchased or {}) do
        add("passives", passive.name or passive.id, passive.modeled and "estimated" or "unsupported",
            skillSource, "Rank " .. tostring(passive.rank or "?"))
    end
    for _, row in ipairs(championRows or {}) do
        add("champion", row.name or row.id, row.modeled and "estimated" or "unsupported",
            championSource, row.modeled)
    end
    for _, row in ipairs(championPassives or {}) do
        add("champion", row.name or row.id, row.modeled and "estimated" or "unsupported",
            championSource, row.modeled or "Unclassified passive")
    end
    local seenSlots, seenStatuses = {}, {}
    for _, action in ipairs(actions or {}) do
        if action.key then seenSlots[action.key] = true end
        local source = not action.localDefinition and action.source == "update51 template"
            and CombatCue.Patch51.Source(action.id) or nil
        local origin = action.localDefinition and "Local definition" or (source and source.url or "ESO live tooltip")
        local name = action.name or action.key or action.id
        local test = not action.localDefinition and not action.scripts and action.source == "update51 template"
            and abilityTests[action.id] or nil
        add("abilities", name, "estimated", origin,
            source and source.note or action.source or "Local definition", test)
        if action.scripts then
            local s = action.scripts
            local identity = tostring(action.id) .. " / " .. tostring(s.primary) .. " / "
                .. tostring(s.secondary) .. " / " .. tostring(s.tertiary)
            add("scribing", tostring(name) .. " · " .. identity, "estimated", origin,
                "Active base / primary / secondary / tertiary IDs · " .. tostring(action.source or "unknown model"))
        end
        local class = CombatCue.Patch51.Class(action.id)
        local structured = action.requires or action.mechanics or action.mechanicsAtStart
            or action.stackScaling or action.variants or action.stackVolley or action.slottedCruxMitigation
        for _, effect in ipairs(action.effects or {}) do
            structured = structured or effect.onHitMechanic or effect.onHitEffect or effect.onHitGrants
            local damageType = effect.damageType
            local status = damageType and CombatCue.Effects.StatusNames[damageType]
            if status and not seenStatuses[status] and effect.statusEligible ~= false
                and not effect.statusEffect and not effect.lightAttack and not effect.heavyAttack
                and (effect.kind == "direct" or effect.kind == "dot" or effect.kind == "channel") then
                seenStatuses[status] = true
                add("statuses", status, "estimated", statusSource,
                    "Potential status from " .. tostring(name) .. " · proc chance and timing depend on the hit",
                    damageType == "bleed" and "tests/hemorrhaging.lua" or nil)
            end
        end
        if structured then
            add("mechanics", name, "estimated", origin,
                tostring(class or "cross-class") .. " · structured rules · " .. tostring(action.source or "unknown model"), test)
        end
    end
    for key, slot in pairs(slotCoverage or {}) do
        if not seenSlots[key] then
            local name = tostring(slot.name or slot.id) .. " · bar " .. tostring(slot.bar) .. " slot " .. tostring(slot.slot)
            add("abilities", name, slot.status or "not evaluated", "ESO equipped bar", slot.detail)
            if slot.scripts then
                local s = slot.scripts
                add("scribing", name .. " · " .. tostring(slot.id) .. " / " .. tostring(s.primary) .. " / "
                    .. tostring(s.secondary) .. " / " .. tostring(s.tertiary),
                    slot.status or "not evaluated", "ESO equipped bar", slot.detail)
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.category ~= b.category then return a.category < b.category end
        return a.name < b.name
    end)
    return rows
end
function R.Lines(rows, category)
    local lines = {}
    for _, row in ipairs(rows or {}) do
        if not category or category == "all" or category == row.category then
            local detail = row.detail and tostring(row.detail):gsub("[\r\n]+", " "):sub(1, 160)
            lines[#lines + 1] = row.category .. " · " .. row.name .. " · " .. row.status
                .. " · live " .. row.live .. " · " .. tostring(row.source or "source unknown")
                .. " · " .. (row.testEvidence and (row.testStatus .. " " .. row.testEvidence) or row.testStatus)
                .. (detail and (" · " .. detail) or "")
        end
    end
    if #lines == 0 then lines[1] = "No matching build entries. Ability coverage requires a recent forecast." end
    return lines
end
