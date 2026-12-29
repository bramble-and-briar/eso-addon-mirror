-- Fury's Addon Checker: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines,
-- numbers and dates), as FurysQualityOfLifeChecker.Theme.

local C = FurysQualityOfLifeChecker
LibFury:New({
    addon    = C,
    chat     = "QoL Addon Toolset",
    menuName = "Fury's QoL Addon Toolset",
    icon     = "EsoUI/Art/Crafting/smithing_tabIcon_research_up.dds",
    open     = function() C.ShowWindow() end,
    -- Its choices live in its own window, so Settings on the Command Center card opens that.
    settings = function() C.ShowWindow() end,
})
