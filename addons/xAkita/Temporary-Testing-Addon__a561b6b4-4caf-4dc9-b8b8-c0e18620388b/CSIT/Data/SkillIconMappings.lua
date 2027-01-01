-- Morph-based custom icon definitions.
-- One entry per base ability/morph; ranks are never configured separately.

CSIT = CSIT or {}
CSIT.SkillIconMappings = {
    -- Assault: War Horn
    {
        skillLine = "Assault",
        morph = "Base",
        name = "War Horn",
        original = "/esoui/art/icons/ability_ava_003.dds",
        replacement = "CSIT/Icons/Assault/WarHorn.dds",
    },
    {
        skillLine = "Assault",
        morph = "Morph 1",
        name = "Aggressive Horn",
        original = "/esoui/art/icons/ability_ava_003_a.dds",
        replacement = "CSIT/Icons/Assault/AgressiveHorn.dds",
    },
    {
        skillLine = "Assault",
        morph = "Morph 2",
        name = "Sturdy Horn",
        original = "/esoui/art/icons/ability_ava_003_b.dds",
        replacement = "CSIT/Icons/Assault/SturdyHorn.dds",
    },

    -- Dragonknight: Ardent Flame - Standard
    {
        skillLine = "Dragonknight - Ardent Flame",
        morph = "Base",
        name = "Dragonknight Standard",
        original = "/esoui/art/icons/ability_dragonknight_006.dds",
        replacement = "CSIT/Icons/Dragonknight/ArdentFlame/DragonknightStandard.dds",
    },
    {
        skillLine = "Dragonknight - Ardent Flame",
        morph = "Morph 1",
        name = "Standard of Might",
        original = "/esoui/art/icons/ability_dragonknight_006_a.dds",
        replacement = "CSIT/Icons/Dragonknight/ArdentFlame/StandardofMight.dds",
    },
    {
        skillLine = "Dragonknight - Ardent Flame",
        morph = "Morph 2",
        name = "Shifting Standard",
        original = "/esoui/art/icons/ability_dragonknight_006_b.dds",
        replacement = "CSIT/Icons/Dragonknight/ArdentFlame/ShiftingStandard.dds",
    },
}
