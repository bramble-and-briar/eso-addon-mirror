-- Fury's Healer Toolset: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines,
-- settings pages, numbers and dates), as FurysHealerToolset.Theme.

local A = FurysHealerToolset
LibFury:New({
    addon    = A,
    chat     = "Healer Toolset",
    menuName = "Fury's Healer Toolset",
    icon     = "/esoui/art/lfg/lfg_icon_healer.dds",
    open     = function() A.ShowStart() end,
    settings = function() A.OpenSettings() end,
})
