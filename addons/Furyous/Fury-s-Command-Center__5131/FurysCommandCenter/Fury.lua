-- Fury's Command Center: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines,
-- settings pages, numbers and dates), as FurysCommandCenter.Theme. Until 1.0.26 this addon carried its own
-- copy of that code (Theme.lua); now it comes from the library LibFury, the same for every Fury addon.

local A = FurysCommandCenter
LibFury:New({
    addon    = A,
    chat     = "Command Center",
    menuName = "Fury's Command Center",
    icon     = "FurysCommandCenter/Art/Icon.dds",
    open     = function() A.ToggleView() end,
    settings = function() A.OpenSettings() end,
    isMenu   = true,   -- the Command Center is the Fury menu itself
})
