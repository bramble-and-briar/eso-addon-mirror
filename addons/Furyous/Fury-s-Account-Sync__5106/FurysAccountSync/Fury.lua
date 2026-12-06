-- Fury's Account Sync: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines,
-- settings pages, numbers and dates), as FurysAccountSync.Theme. Until 1.0.13 this addon carried its own
-- copy of that code (Theme.lua); now it comes from the library LibFury, the same for every Fury addon.

local A = FurysAccountSync
LibFury:New({
    addon    = A,
    chat     = "Account Sync",
    menuName = "Fury's Account Sync",
    icon     = "FurysAccountSync/Art/Icon.dds",
    open     = function() A.OpenWindow() end,
    settings = function() A.OpenSettings() end,
})
