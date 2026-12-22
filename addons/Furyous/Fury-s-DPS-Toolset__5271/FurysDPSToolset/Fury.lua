-- Fury's DPS Toolset: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines,
-- settings pages, numbers and dates), as FurysDPSToolset.Theme.

local A = FurysDPSToolset
LibFury:New({
    addon    = A,
    chat     = "DPS Toolset",
    menuName = "Fury's DPS Toolset",
    icon     = "/esoui/art/lfg/lfg_icon_dps.dds",
    open     = function() A.ShowStart() end,
    settings = function() A.OpenSettings() end,
})
