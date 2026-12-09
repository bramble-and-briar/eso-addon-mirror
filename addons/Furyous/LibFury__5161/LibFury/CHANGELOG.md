# LibFury changelog

## 2026.12.09.01
- **Fixed: Fury's Command Center's Addons tab gave a UI error, and listed installed Fury addons under "More from Fury".** The 2026.12.08 builds dropped a field from the More from Fury list that the Command Center reads to tell which Fury addons you have. It is back.

## 2026.12.08.04
- **Tidy, nothing changes in the game:** removed leftover code a code checker (luacheck) pointed out in the settings window: a pop-up closing helper that no longer had anything to close, two names that were never set, and one double negative written the plain way. Nothing an addon uses was changed or removed.

## 2026.12.08.03
- **Version in the addon list:** the game's addon list now shows LibFury's version beside its name, like the other Fury addons.

## 2026.12.08.02
- **One version number:** the library's separate inner count (LIB 40) is retired. LibFury.LIB is now the same number as the library's version (2026120802 in that build). Nothing changes on screen.

## 2026.12.08.01
- **One window texture for all Fury addons:** the worn texture of every Fury window now lives here, once, and each addon stops carrying its own 1 MB copy. Addons from before today keep working.
- **Questions wait for the end of a fight:** a confirm pop-up that comes up by itself while you are fighting now waits until the fight is over, so it never takes your mouse and keyboard mid-fight. One you asked for with a click shows at once, as before.
- **Short slash commands are never taken from another addon:** each Fury addon has its own long command that always works, and takes its short one only when it is free.
- **The library no longer looks for other addons by name:** Fury's Command Center now hands itself to the library when it loads, instead of the library searching for it. Nothing changes on screen. One line stays for a while so a Command Center from before today still works.
- **Tidy:** the retired Fury's Addons Menu is no longer looked for.
- **Version numbers are now the date:** this build is 2026.12.08.01 (year, month, day, build of that day). Nothing else changes about updates.

## 1.0.7
- **Fixed: the resize grab areas were inside the window you see.** A Fury window's soft, faded border is drawn outside the window's real bounds, and only the real corner and edge took the mouse. The grab areas now sit in the faded border, on the edge you see, and nothing inside the window resizes it. The title bar moves the window.

## 1.0.6
- **Fixed: dragging a window by its title bar started a resize.** The resize grab areas reached 6 pixels inside the window, across the top of the title bar. They now sit on the edge itself: a thin band just outside it, with the corners as before. The title bar moves the window again.

## 1.0.5
- **One order for every Fury window:** the window you just opened, or clicked, is in front of the other Fury windows, whichever addon it belongs to. Their draw levels stay below the game's own tooltips and dropdown lists, so those still show on top.
- **Fixed in the Start here guides:** a long switch name with a (suggested) tag ran into the row under it. The row is now measured with the tag.
- The addons updated today use this; they need LibFury 1.0.5.

## 1.0.4
- **Suggested tags in the Start here guides:** an addon can mark a switch in its guide as (suggested). It is a word next to the switch, not a color, and the switch still starts off: nothing turns on unless you click it. Its hover tip says so.
- **Group headings:** a settings page, and the menu of the library's settings window, can now be split into named groups, with the boxes in each group sorted A to Z. Fury's Quality of Life 1.0.49 uses both.
- **A guide now also counts Esc as closing,** so an addon can tidy up after its guide however you close it (Fury's Tank Tools locks its on-screen pieces again).
- **Nothing changes by itself.** The addons updated today use these; they need LibFury 1.0.4.

## 1.0.3
- **First-time walkthrough:** a Start here guide that takes you through an addon's first settings one step at a time, with Back, Next and Skip, and real switches, sliders and lists that change the same settings as the addon's settings page. Fury's Guild Toolset 1.34.82 is the first to use it.
- **Nothing changes for the other addons.**

## 1.0.2
- **Start here in the settings window:** an addon that uses the library's settings window can show a Start here button in its title bar that opens the window's Overview page. Fury's Quality of Life 1.0.47 is the first to use it.
- **Nothing changes for the other addons.**

## 1.0.1
- **Stealth mode:** one switch for classes, streams and screen sharing. While it is on, every Fury addon writes the accounts and characters you list as "Hidden" (or leaves them out of lists), writes gold as •••, and the addons that mark themselves private stay quiet and closed. A "Stealth on" badge shows under the compass; drag it to move it. Switch: a key in Controls > Keybindings > Fury's Addons, /furystealth, /fury stealth, or Fury's Command Center settings > Stealth mode.
- **Saved settings:** the library now keeps its own (LibFury_Saved): Stealth on or off, your hidden list and the badge's place. They stay on your PC.
- **Off means off:** starts turned off; nothing is built until you first turn it on.

## 1.0.0
- **First release:** the shared code every Fury addon carried as its own copy (Theme.lua, version 32) is now one library. Nothing looks or works differently in the addons.
