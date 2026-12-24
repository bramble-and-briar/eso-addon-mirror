-- The starter lists shown on the item screen. Names must match the English client.
-- These are picks to start from, not a measured ranking: nobody publishes sales figures for PS5 North America.
-- What really sells is measured from the player's own guilds, on its own page.
TradeScout = TradeScout or {}
TradeScout.Catalog = {}

TradeScout.Catalog.sellers = {
    -- furnishing materials
    "Heartwood", "Mundane Rune", "Alchemical Resin", "Decorative Wax", "Bast", "Regulus", "Clean Pelt", "Ochre",
    -- upgrading gear
    "Dreugh Wax", "Tempering Alloy", "Rosin", "Kuta", "Embroidery", "Elegant Lining", "Dwarven Oil", "Grain Solvent", "Mastic",
    -- crafting materials
    "Ancestor Silk", "Rubedo Leather", "Rubedite Ingot", "Sanded Ruby Ash",
    -- potions and food
    "Columbine", "Corn Flower", "Lady's Smock", "Bugloss", "Mountain Flower", "Dragonthorn", "Namira's Rot", "Water Hyacinth", "Wormwood", "Blessed Thistle",
    "Perfect Roe", "Frost Mirriam", "Bervez Juice",
}

-- plans players named as costly or very hard to find in these threads, March 2023 and May 2026:
-- forums.elderscrollsonline.com/en/discussion/628990 and /693218
TradeScout.Catalog.furnishings = {
    "Praxis: Elsweyr Platform, Ancient Rectangular", "Praxis: Khajiit Brazier, Enchanted",
    "Blueprint: Cup, Paint Water", "Blueprint: Tide-Born Table, Dining", "Blueprint: Tide-Born Shelves, Double", "Blueprint: Tide-Born Duster, Wicker", "Blueprint: Tide-Born Runner, Wicker",
    "Praxis: Tide-Born Bowl, Stone Serving", "Praxis: Tide-Born Mortar and Pestle", "Praxis: Tide-Born Plate, Triangular", "Design: Tide-Born Candleholder, Stone", "Design: Lemon Slice, Display",
    "Blueprint: Worm Cult Bookcase, Wooden Filled", "Blueprint: Worm Cult Chair, Wooden", "Blueprint: Worm Cult Bench, Wooden", "Blueprint: Worm Cult Table, Wooden", "Blueprint: Worm Cult Barrel, Closed", "Blueprint: Worm Cult Chest, Skull",
    "Diagram: Worm Cult Chest, Small", "Pattern: Worm Cult Bed, Single", "Formula: Worm Cult Lamp, Table Cold-Flame", "Praxis: Sunport Floor, Dual-Sided",
}

TradeScout.Catalog.rares = { "Chromium Plating", "Aetherial Dust", "Potent Nirncrux", "Fortified Nirncrux", "Hakeijo" }
