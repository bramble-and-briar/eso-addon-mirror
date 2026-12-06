-- Fury's Quality of Life: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines,
-- settings pages, numbers and dates), as FurysQualityOfLife.Theme. Until 1.0.40 this addon carried its own
-- copy of that code (Theme.lua); now it comes from the library LibFury, the same for every Fury addon.

local A = FurysQualityOfLife
LibFury:New({
    addon    = A,
    chat     = "Quality of Life",
    menuName = "Fury's Quality of Life",
    icon     = "FurysQualityOfLife/Art/Icon.dds",
    open     = function() A.ShowStart() end,
    settings = function() A.OpenSettings() end,
})
