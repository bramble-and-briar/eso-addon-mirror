-- Fury's Armory Toolset: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines),
-- as FurysArmory.Theme.

local A = FurysArmory
LibFury:New({
    addon    = A,
    chat     = "Armory",
    menuName = "Fury's Armory Toolset",
    icon     = "EsoUI/Art/Armory/newBuild_Icon.dds",
    open     = function() if A.IsOn() then A.ToggleWindow() else A.OpenSettings() end end,
    settings = function() A.OpenSettings() end,
})
