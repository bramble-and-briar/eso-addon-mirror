-- Fury's Character Tracker: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines,
-- settings pages, numbers and dates), as FurysCharacterTracker.Theme. Until 1.9.23 this addon carried its own
-- copy of that code (Theme.lua); now it comes from the library LibFury, the same for every Fury addon.

local A = FurysCharacterTracker
LibFury:New({
    addon    = A,
    chat     = "Character Tracker",
    menuName = "Fury's Character Tracker",
    icon     = "FurysCharacterTracker/Art/Icon.dds",
    open     = function() A.Window:Show() end,
    settings = function() A.Settings:Open() end,
})
