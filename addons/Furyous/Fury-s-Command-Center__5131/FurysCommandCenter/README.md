# Fury's Command Center

**AI disclosure:** This addon's code was written with the assistance of an AI coding assistant (Claude by Anthropic), working from my designs and instructions. I test every release in game in my own guilds before it goes up, and I maintain it. Please report any problem in the comments.

One place for all of **Fury's addons** in The Elder Scrolls Online.

- **The strip.** A small bar you can drag anywhere, as a row or a column: your Fury addons A to Z, each one as its tiles (a number for the things that need you) or, when it has no tile on the strip, a plain button. Icons only; hover one to see what it is. Left-click opens the addon right where the tile points, right-click opens that addon's settings, Shift+click gives a menu (the tile's extra choices, take it off the strip, the strip's options). It hides in combat.
- **The Command Center window** (`/fury`). A card for each Fury addon you have, status first: one line per thing it watches with its number in color ("2 pending applications", "1 new bank alert", "4 writs open on 2 characters"), "All clear" or "N need you" at the top, and small Open and Settings links. Then the Fury addons you don't have yet, each with a button to its ESOUI page.
- **Settings tab.** The strip's options, and a box for every button and tile: on the strip or not.

The strip and its most useful tiles are on as soon as you install it: installing the Command Center is the choice to have it. Every other tile starts turned off. The tiles come from the Fury addons themselves, as each one is updated.

## Commands and keys

- `/fury` opens or closes the Command Center.
- `/fury strip` shows or hides the strip.
- `/fury settings` opens the Settings tab.
- `/fury demo` puts four test tiles on the strip, to try it out. They are gone after a reload.
- Keys for the window and the strip: Controls > Keybindings > Fury's Addons.

Settings are saved once for the whole PC, in `SavedVariables/FurysCommandCenter.lua`.

## Downloads

Not on ESOUI yet. To install by hand, copy the `FurysCommandCenter` folder to `Documents/Elder Scrolls Online/live/AddOns/`.

## For addon authors

Add `FurysCommandCenter` to your `## OptionalDependsOn:` line, then, while your addon loads:

```lua
FurysCommandCenter:RegisterAddon({
    name = "My Addon",                       -- your full name; also your key here
    glyph = "path/to/icon_up.dds",           -- "_over.dds" is used on hover
    open = function() ... end,               -- opens your main window
    settings = function() ... end,           -- opens your settings (optional)
    about = "One line on what it does.",     -- shown on your card (optional)
})                                           -- (addons are sorted by name; an old `order` is ignored)

FurysCommandCenter:RegisterTile({
    id = "MyAddon.pending",                  -- unique: "<AddonFolder>.<what>"
    addon = "My Addon",                      -- the name you registered with
    name = "Pending things",                 -- shown on hover and in the settings
    glyph = "path/to/tile_up.dds",           -- optional, default: your addon's icon
    essential = true,                        -- on at install; otherwise it starts turned off
    count = function() return 3, "bad" end,  -- number (0: nothing to do, the tile dims) and
                                             -- level: "bad", "warn" (default) or "good"
    open = function() ... end,               -- on left-click: open the view the tile is about
                                             -- (default: your open). Right-click opens your settings.
    line = function() return "3 pending things" end, -- the words on your card (optional)
    menu = function() return { { "Open guild A", fnA } } end, -- extra Shift+click menu choices (optional)
    tip = "What the number means.",          -- text or function (optional)
    order = 10,                              -- among your tiles (optional)
})

FurysCommandCenter:Changed("MyAddon.pending") -- the number changed: show it now
```

Fury's own addons do this from their shared Theme.lua, with the same two calls they already make to Fury's Addons Menu, in the same shape:

- `FurysCommandCenter:Register({ name, glyph, open, settings })` is the same as `RegisterAddon`.
- `FurysCommandCenter:TitleIcons(window, { skip, label, version, rightOf, reserve, start })` puts the other registered addons' icons in a window's title bar the first time it shows.

Tiles are counted every few seconds while the strip shows, and at once when you call `Changed`. Keep `count` cheap. Without the Command Center installed, these calls are simply not made (check `FurysCommandCenter` before calling them, since it is optional).

## License

Free to use and share for noncommercial purposes under the PolyForm Noncommercial License 1.0.0 (see [LICENSE](LICENSE)). Selling it, or any other commercial use, needs a separate license from the author.

Bug reports and ideas are welcome in the issues here.
