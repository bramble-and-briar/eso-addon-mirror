-- Fury's Tank Toolset: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines,
-- settings pages, numbers and dates), as FurysTankTools.Theme. Until 1.0.31 this addon carried its own
-- copy of that code (Theme.lua); now it comes from the library LibFury, the same for every Fury addon.

local A = FurysTankTools
LibFury:New({
    addon    = A,
    chat     = "Tank Toolset",
    menuName = "Fury's Tank Toolset",
    icon     = "FurysTankTools/Art/Icon.dds",
    open     = function() A.ShowPage() end,
    settings = function() A.OpenSettings() end,
})
