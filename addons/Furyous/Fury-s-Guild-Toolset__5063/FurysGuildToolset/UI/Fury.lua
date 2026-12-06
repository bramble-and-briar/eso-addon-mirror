-- Fury's Guild Toolset: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines,
-- settings pages, numbers and dates), as FurysGuildToolset.Theme. Until 1.34.76 this addon carried its own
-- copy of that code (Theme.lua); now it comes from the library LibFury, the same for every Fury addon.

local A = FurysGuildToolset
LibFury:New({
    addon    = A,
    chat     = "Guild Toolset",
    menuName = "Fury's Guild Toolset",
    icon     = "FurysGuildToolset/Art/Icon.dds",
    open     = function() A.Report:Show() end,
    settings = function() A.Settings:Open() end,
})
