# LibFury

This library's code was written with the assistance of an AI coding assistant (Claude by Anthropic), working from my designs and instructions. I test every release in game in my own guilds and on my own characters before it goes up, and I maintain it. Please report any problem in the comments.

The shared library of Fury's addons. It holds what they all have in common, once: the Fury Night look (colors, fonts, window header, tabs, Start here page, buttons, text boxes, hover tips, settings boxes and the settings window), numbers, dates and times, chat lines, confirm pop-ups, "More from Fury" and each addon's place in Fury's Command Center.

Download: [ESOUI](https://www.esoui.com/downloads/info5161-LibFury.html), or in Minion search for **LibFury**.

You don't use it on its own. Install it because a Fury addon needs it: in Minion, search for LibFury. On its own it adds nothing to your screen until you turn on Stealth mode.

**Requires:** [LibAsync](https://www.esoui.com/downloads/info2125-LibAsync.html) (3.1.6 or newer), a library by votan, Sharlikran and Dack. It spreads background work over frames, as much each frame as your computer has time for. In Minion, search for LibAsync. Without it, LibFury and every Fury addon will not load.

## Stealth mode

One switch for classes, streams and screen sharing. While it is on, every Fury addon writes the accounts and characters you list as "Hidden" (or leaves them out of lists) and writes gold amounts as •••. A "Stealth on" badge shows near the top of the screen so you always know; drag it to move it. It starts turned off.

- Switch: a key in Controls > Keybindings > Fury's Addons, `/fstealth` (or `/furystealth`), `/fury stealth`, or Fury's Command Center settings > Stealth mode.
- Your hidden list and the switch are saved on your PC only, in `SavedVariables/LibFury.lua`.
- It covers Fury's addons only. The game's own windows and other addons still show what they show.

Until December 2026 every Fury addon carried its own copy of this code. One library means a fix reaches every Fury addon at once.

## For addon authors

Each addon asks for its own set of helpers once, while it loads:

```lua
LibFury:New({
    addon    = MyAddon,                  -- helpers go to MyAddon.Theme
    chat     = "My Addon",               -- name before its chat lines
    menuName = "Fury's My Addon",        -- its name in Fury's Command Center
    icon     = "MyAddon/Art/Icon.dds",   -- its icon
    open     = function() end,           -- opens its window
    settings = function() end,           -- opens its settings
})
```

The window texture is Worn.dds in the same folder as the icon. Each call gets its own set, named after that addon, so addons never get in each other's way. Manifest line: `## DependsOn: LibFury>=101`.

Stealth mode for your addon: `MyAddon.Theme.Stealth()` says if it is on, `Theme.Secret(text)` gives ••• in place of a gold amount, `Theme.Scrub(text)` writes hidden names as "Hidden", and `Theme.OnStealth(fn)` calls you when the switch changes. Add `private = true` to the table above for an addon that should stay closed and quiet while Stealth mode is on.

Shared fight reader (since 2026.12.21.01): `LibFury.Fight.On(owner, feed, fn)` and `LibFury.Fight.Off(owner, feed)` hand one game event to every Fury addon that wants it (feeds: fight, combat, slotUsed, death, bars, worn, playerHeal, playerHit, castBegin, playerEffect, groupEffect, ultimate, stamina, magicka, stunned, reticle, hitOnPlayer, playerDamage, petDamage; the list is in Fight.lua). The game event is registered only while someone is subscribed. `LibFury.Fight.Buffs(tag)` reads a unit's buffs once per 100 ms for all addons.

License: PolyForm Noncommercial 1.0.0.

Auto invite (2026.12.13.04): `LibFury.Invite` is invite by code, once for every addon that shows it. `Invite:AddHost({ name, active = fn, chat = fn(text, kind), open = fn })`, `Invite:Panel(MyAddon.Theme, parent, "MyAddonInvitePanel", { wide = true } or { buttons = true })`, `Invite:SetEventSource(fn)` for a pasted event's `{ title, size, minCP }`, `Invite:Tile(FurysCommandCenter, menuName)` for the Command Center tile, and `Invite:IsOn()`, `Invite:Toggle()`, `Invite:Code()`. Settings are saved in LibFury_Saved, once per PC.
