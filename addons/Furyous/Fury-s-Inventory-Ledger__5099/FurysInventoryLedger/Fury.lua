-- Fury's Inventory Ledger: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines,
-- settings pages, numbers and dates), as FurysInventoryLedger.Theme. Until 1.8.19 this addon carried its own
-- copy of that code (Theme.lua); now it comes from the library LibFury, the same for every Fury addon.

local A = FurysInventoryLedger
LibFury:New({
    addon    = A,
    chat     = "Inventory Ledger",
    menuName = "Fury's Inventory Ledger",
    icon     = "FurysInventoryLedger/Art/Icon.dds",
    open     = function() A.OpenSummary() end,
    settings = function() A.OpenSettings() end,
})
