-- Fury's Tank Toolset: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines,
-- settings pages, numbers and dates), as FurysTankTools.Theme.

local A = FurysTankTools
LibFury:New({
    addon    = A,
    chat     = "Tank Toolset",
    menuName = "Fury's Tank Toolset",
    icon     = "FurysTankTools/Art/Icon.dds",
    open     = function() A.ShowPage() end,
    settings = function() A.OpenSettings() end,
})
