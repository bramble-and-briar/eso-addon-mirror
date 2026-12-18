--[[
    Arena - official leaderboard snapshot

    Arena Companion (AddOns\Arena\Companion) replaces this file with the latest official
    ladder from the Arena website every time it syncs. Type /reloadui in game to load it.
    This copy is the empty placeholder that ships with the addon.

    Shape (format 2):
        ArenaAddon_GlobalLadder = {
            format = 2,
            downloaded = 1765900000,                 -- when Arena Companion wrote this file
            site = "https://script.google.com/...",  -- the Arena website
            servers = {
                ["NA Megaserver"] = {                -- GetWorldName()
                    updated = 1765899000,            -- when the website last changed this ladder
                    players = {
                        ["@SomePlayer"] = { rank = 1, rating = 1712, peak = 1740, wins = 30, losses = 12,
                                            uw = 3, ul = 1, last = 1765890000 },
                    },
                    status = {                       -- the website's view of this PC's own matches
                        ["@MyAccount"] = { ["@a:1765900000/@b:1765900042"] = "confirmed" },
                    },
                },
            },
        }
]]

ArenaAddon_GlobalLadder = ArenaAddon_GlobalLadder or {
    format = 2,
    downloaded = 0,
    site = "",
    servers = {},
}
