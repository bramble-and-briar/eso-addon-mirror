-- Built-in XP per craft (base, before ESO+ / champion / racial bonuses; the addon scales these by
-- the bonus it measures on the first craft). A value measured on the player's own account always
-- takes priority.
--
-- Alchemy XP depends only on the solvent, not on the reagents or how many are used. Source:
-- Sunshine Daydream's alchemy guide (athome360.com/craft-alchemy.html). Cross-checked against
-- eso-hub's solvent counts for levelling 1-50 and UESP's per-rank totals (Online:Crafting): for
-- example 48 Cleansed Water cover ranks 20-30 (575,270 XP, so ~12,000 each) and 60 Filtered Water
-- ranks 30-40 (959,080 XP, ~16,000 each). Fextralife lists 16,000 / 20,000 for those two tiers,
-- which does not fit those counts. Checked November 2026.

local NS = TrainerCore_Target
NS.XP_DEFAULTS = {
    ["s:883"] = 1500, ["s:75357"] = 1500, -- Natural Water / Grease
    ["s:1187"] = 5000, ["s:75358"] = 5000, -- Clear Water / Ichor
    ["s:4570"] = 8000, ["s:75359"] = 8000, -- Pristine Water / Slime
    ["s:23265"] = 12000, ["s:75360"] = 12000, -- Cleansed Water / Gall
    ["s:23266"] = 16000, ["s:75361"] = 16000, -- Filtered Water / Terebinthine
    ["s:23267"] = 20000, ["s:75362"] = 20000, -- Purified Water / Pitch-Bile
    ["s:23268"] = 20000, ["s:75363"] = 20000, -- Cloud Mist / Tarblack
    ["s:64500"] = 20000, ["s:75364"] = 20000, -- Star Dew / Night-Oil
    ["s:64501"] = 20000, ["s:75365"] = 20000, -- Lorkhan's Tears / Alkahest
    -- BEGIN IMPORTED (core/tools/import_xp.py: keys measured in game that are not listed above)
    -- END IMPORTED
}
