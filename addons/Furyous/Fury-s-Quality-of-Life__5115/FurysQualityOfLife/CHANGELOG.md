# Fury's Quality of Life changelog

## 1.0.3
- **Credits:** Bandits User Interface by secretrob and Hoft, whose "Auto confirm" box does the same as Accept the ready check.
- **Accept the ready check:** its tip says to untick Bandits User Interface's "Auto confirm" box if you use it, so only one of them accepts.

## 1.0.2
- **New: Accept the ready check** (Quality of Life settings > Queue alert). When a dungeon finder, battleground or other group finder queue asks if you are ready, it is accepted for you after a short wait (3 seconds, 0 to 10 in the settings), so you can still decline it yourself. It waits while you are in combat, and a chat line says when it accepted. Starts turned off.
- **Settings:** the page is shorter: each feature's settings now sit in their own box that opens and closes. Click a feature's name to open it. No setting changes.

## 1.0.1
- **ESOUI rules:** removed checks that asked whether the game's own windows (action bar, armory, Dungeon Finder, group list, leaderboards, emperor list) exist before using them. They always exist, and ESOUI's addon checker flags such checks. Nothing you see changes.

## 1.0.0
- **Version 1.0.0.** The version number now starts at 1. Everything from the 0.6.19 to 0.6.30 builds below is in this release.

## 0.6.30
- **New: Stack tracker** (replaces the 0.6.29 crux bar). A row of boxes for each class stack you turn on: Arcanist crux, Sorcerer Bound Armaments, Dragonknight Molten Whip, Nightblade Grim Focus, Necromancer Flame Skull and Warden Fetcher Infection. Each box lights up with the skill's icon as the stack comes in. Optional time left, timer bar, warning before they run out, pulse and sound when full, only in combat. Each starts turned off.

## 0.6.29
- **New: Arcanist crux.** "Crux on skills" shows how much crux you have on every skill that uses crux, on the game's bar and on Both bars. "Crux bar" shows three diamonds that fill in as you build crux, and you can move it. Each starts turned off.
- **More from Fury:** now lists Fury's Tank Tools.

## 0.6.28
- **Armory style:** a build saved with "random favorite mount" (or "random mount") gets that setting back when loaded. Before, the one mount that was out when you saved was put back, which switched random mounts off. The saved-look icons show the random mount icon for such builds.

## 0.6.27
- **Armory style:** really fixes the "Avoiding anchor cycle" error on the armory screen (0.6.26 didn't).

## 0.6.26
- **Armory style:** fixes the "Avoiding anchor cycle" error when you open a build on the armory screen (came with 0.6.25).

## 0.6.25
- **Armory style:** the saved-look icons line up from the right of the build's header, so they no longer run into the build's name or other buttons there (more room is kept when Armory Style Manager is on too). The saved title is no longer drawn under the name; it shows in the icons' tips.

## 0.6.24
- **Settings:** "What Select all may pick up" is now part of the "Select all on the deconstruct screens" group instead of a group of its own.

## 0.6.23
- **Armory style:** "Last loaded" is now "Current build": it checks your skills on both bars and your gear against each build and shows the one you really have on, or UNK when none matches. Before, it only remembered the last build loaded or saved, which could be wrong.
- **Armory style:** fixes the Lua error when saving a build with "Save my look" on (came with 0.6.19).

## 0.6.22
- **Armory style:** suggested build names are easier to read: role as Tank, Heal or DPS, the classes the skills come from (Arc, DK, NB, Sorc, Plar, Den, Necro) and up to three gear sets by their common nicknames, for example "Tank Arc/DK/NB Null/Spat/Slime".

## 0.6.21
- **Armory style:** new switch "Suggest build names": "Suggest a name" in the armory's build settings window fills in a short name from the build's role (T, H, D), class skill lines (Ardent Flame = AF) and main gear sets (Pearlescent Ward = PW), for example "T AF/EH/DP PW+Yol". Parts are dropped to fit the game's name limit. Starts turned off.

## 0.6.20
- **Armory style:** new switch "Sort the armory builds": "Sort:" at the top right of the armory screen lists your builds in the game's order, by name, first saved, last saved, last loaded or group role. Only the list order changes. The game keeps no dates for builds, so the times count from the first save or load with it on. Starts turned off.

## 0.6.19
- **Armory style:** new switch "Show the saved look on the armory screen": small icons next to the open build's name show what that build keeps (costume, hat, mount, pet and the rest, plus the group finder role); hover one for its name. The saved title shows under the build's name.
- **Armory style:** new switch "Lock button for armory builds": a lock next to the open build's arrow. A locked build can't be saved over by accident (Save is greyed out); loading still works.
- Both ideas from Armory Style Manager by @CyberOnEso, @Dekakaruk and loosej (credited). Both start turned off.

## 0.6.18
- **Combat log:** trials are found by the place you are in, not by your group. Before, a trial with a group of four or fewer (or alone) counted as a dungeon, so "Log in trials" did nothing there.

## 0.6.17
- **Both bars:** fixes the Lua error at login that came with 0.6.16.

## 0.6.16
- **Both bars:** with the game's action bar hidden, none of its parts answer the mouse any more, so the weapon swap button's tip no longer shows over the first skill.

## 0.6.15
- **Both bars:** hover tips also show while "Move the action bar" is on; dragging a slot still moves the bar.

## 0.6.14
- **Both bars:** hovering a slot shows that slot's own tip. Before, the game's hidden bar underneath answered the mouse, so the tip could belong to the slot next to it. With "Hide the game's action bar" on, the game's buttons no longer answer the mouse at all.

## 0.6.13
- **Both bars:** the bar you are not on really is dimmed now (in 0.6.12 the "can't use" check undid the dimming).

## 0.6.12
- **Both bars:** every icon on the bar you are not on is now always dimmed and greyed, its ultimate included; timers stay bright. The "Dim the other bar" switch is gone.

## 0.6.11
- **Combat log:** the LOG marker now shows whenever the game's combat log is on, whatever turned it on: this addon, `/encounterlog` or another addon. It checks once a second.

## 0.6.10
- **Combat log:** while you are moving the LOG marker and the log is not recording, it says "LOG off", so it can't be mistaken for a running log.

## 0.6.9
- **Combat log:** the LOG marker is easier to see: while the log records, the whole box lights up with dark text. While you are only moving it, it stays a dark box.

## 0.6.8
- **Armory style:** a new switch shows "Last loaded:" with the build's icon and name at the top of the armory screen (keyboard mode). The game doesn't say which build you have on, so it is the build you last loaded or saved on this character. Starts turned off.

## 0.6.7
- **Both bars:** skills you can't use right now are darkened, the way the game's own bar shows them: no target (a taunt with nothing to taunt), out of range, not enough magicka or stamina. The quickslot darkens when you have none left.

## 0.6.6
- **Both bars:** the ultimate points are smaller (75%), so they cover less of the icon.

## 0.6.5
- **Both bars** replaces the both-ultimates widget: our own two-row action bar, front bar on top and back bar under it, a green arrow at the bar you are on, the quickslot on the left and both ultimates on the right, with timers on every slot. Ultimate points, key labels, quickslot and dimming each have a switch, and it can hide the game's own action bar. Starts turned off.

## 0.6.4
Three more features. Everything starts turned off; your current settings don't change.
- **Armory style:** saving an armory build also saves your look (costume, hat, hair, skin, polymorph, markings, adornments, personality, mount, pet, and with their own switches your title and group finder role). Loading the build puts it back one piece at a time, never in combat. Pets and mounts you can't use where you are go back when you next arrive where you can. `/qol styles` lists what each build keeps.
- **Bind for the Set Collection:** one click, a key or `/qol bind` binds the set pieces in your bag you haven't collected yet, after a pop-up. Locked, stolen and still-tradeable group loot is left alone, only the lowest quality of each piece is bound, and nothing better than Epic unless you raise it. "Bind when looted" does it as you loot.
- **Hidden game settings:** the frame rate limit, skipping the start-up logos, detail texture maps and the game language, which the game's menus don't show.
- **Combat log on autopilot:** group dungeons, trials and arenas each have a normal or veteran choice (both, veteran only, normal only). "Ask first" is now a choice, "When you arrive": Automatically or Ask each time.
- **Credits:** Armory Style Manager, AutoBind and Advanced Game Settings added, with their authors.

## 0.6.3
Six new features. Everything starts turned off; your current settings don't change.
- **Dungeon Finder A to Z:** the normal and veteran dungeon lists in A to Z order, in every game language. Its own switch shows DLC and chapter dungeons in gold.
- **Combat log on autopilot:** the game's own combat log turns on in the places you pick (group dungeons, trials, arenas, the Endless Archive, houses, battlegrounds, Cyrodiil, Imperial City) and off again when you leave. Or it asks first. A movable LOG marker shows while it records. `/qol log` and a key turn it on or off by hand.
- **@names in the group window:** the group window, the leaderboards and the Emperor list can show @names, with the character name on hover.
- **Chest and heavy sack callout:** finishing a chest's lock in a group dungeon or trial, or looking at a Heavy Sack while grouped, fills the group chat box with a short line. You press Enter to send it.
- **Who pulled:** in group dungeons, trials and arenas, one line in your own chat window says which group member went into combat first.
- **Both ultimates:** a small movable widget with the ultimates of both weapon bars, each with its cost, a ready frame and a timer, plus your ultimate points.
- **Credits:** the addons these ideas came from, with their authors, at the end of the settings and Start here pages. Our code is written from scratch.
- **Fury's Command Center:** a second tile, "Combat log on" (starts turned off).

## 0.6.2
- **Fury's Command Center tile** (optional, starts turned off): one light for anything that needs you, from the features you turned on: a queue waiting for you to accept, no fishing bait left, worn gear that isn't locked.
- **Fury's Command Center isn't installed?** A small panel beside this addon's window says what it is and how to get it: in Minion, search for Fury's Command Center, or open its ESOUI page or copy the link. It shows only while the window is open and never pops up by itself. "Don't show again" hides it in every Fury addon.
- **More from Fury** now lists Fury's Command Center.

## 0.6.1
- **Fury's Addons Menu is now optional.** This addon no longer needs it to load. With it installed you still get the Fury sidebar, `/fury` and the title-bar icons; without it everything else works the same. Fury's Addons Menu is being replaced by Fury's Command Center soon.

## 0.6.0
- **Saved settings now load the standard way** (ZO_SavedVars), as ESOUI's reviewers asked. Your settings are moved over by themselves the first time you log in, so nothing changes for you.

## 0.5.9
- **Fury's Addons Menu is now a required library**, like LibAddonMenu-2.0, so it shows in the game's Required Add-Ons list. Install it from ESOUI or Minion (Minion 3 does not install libraries for you). It gives all of Fury's addons the Fury sidebar and `/fury`.

## 0.5.8
- **Fishing alerts listen less.** The bite alert, bag warning and rare fish alert now ask the game only for item changes in your backpack and craft bag, instead of checking every inventory change themselves (an ESOUI review suggestion).
- The manifest lists Fury's Addons Menu as an optional library without a version check, as ESOUI asks (the game does not check versions there).

## 0.5.7
- **The Fury sidebar now lives in Fury's Addons Menu.** The sidebar, the `/fury` list and the other Fury addons' icons in the title bar used to be copied into every Fury addon; that code now lives only in the optional library Fury's Addons Menu (1.3.0 or newer), as the ESOUI team suggested. With the library installed nothing changes for you and your sidebar settings carry over. Without it, this addon works the same, just without the sidebar, `/fury` and those title-bar icons.

## 0.5.6
- **Fury's Addons Menu is now a separate library.** The Fury sidebar's key and saved settings used to ship as a small folder inside every Fury addon. At the request of the ESOUI team it is now its own download, Fury's Addons Menu. It is optional: install it to keep the sidebar's key and to have the sidebar remember its settings. Without it, `/fury` and the sidebar still work. Your sidebar settings and your key carry over once it is installed.

## 0.5.5
- **Bite alert only when you are fishing.** Handing in a writ, or anything else that emptied a bag slot, could show "Fish on the line!" and ring the bell. The alert now only counts bait you use at a fishing hole.

## 0.5.4
- **Smaller version number.** The version in the title bar is now in small print, the same in every Fury window, so the name and your other Fury addons' icons stand out.

## 0.5.3
- **Title-bar icons moved to the left.** The row of your other Fury addons' icons now sits on the left of the title bar, between the addon's name and its version, the same in every Fury window. On the right it could cover other controls, such as Invite by code on the Guild Toolset's Events tab.

## 0.5.2
- **The sidebar shows only with your cursor out.** The Fury sidebar can only be clicked in cursor mode, so it now hides while you play without the cursor and comes back when the cursor does. A new box in the list (`/fury menu`), "Show the sidebar without the cursor too", keeps it on screen all the time.

## 0.5.1
- **Your other Fury addons in the title bar.** Every Fury addon's window now has a row of small icons in its title bar, one per other Fury addon you have installed. Left-click an icon to open that addon, right-click for its settings. Icons that don't fit in a narrow window are left out.
- **Slimmer sidebar.** The Fury sidebar is now about half as wide, with small icons. A new box in the list (`/fury menu`), "Bigger sidebar icons", brings the big ones back.

## 0.5.0
- **The Fury sidebar.** A slim bar of icons, one per Fury addon you have installed, that can stay on screen: left-click an icon to open that addon, right-click for its settings. Type `/fury` or press the key (Controls > Keybindings > Fury's Addons, now named "Show or hide the Fury sidebar") to show or hide it, and drag its violet line to move it. The gear on it, or `/fury menu`, opens the list of your Fury addons with the sidebar's options: a row or a column, lock in place, hide in combat. The sidebar starts turned off.

## 0.4.4
- One key for the Fury addons menu: "Open the Fury addons menu" now shows once in Controls > Keybindings, under Fury's Addons. If you had set a key for it, set it again there.
- Fury's Guild Management Toolset is now called Fury's Guild Toolset.

## 0.4.3
- First public release, on ESOUI and GitHub. No change in the game.

## 0.4.2
- Fury addons menu: /fury, or a key you can bind, opens one small window that lists every Fury addon you have installed, with Open and Settings buttons.

## 0.4.1
- Lock worn gear and Unlock worn gear buttons on the inventory screen, under your weapons. Own switch in the settings, starts turned off.

## 0.4.0
- Keep the slot filled: after Select all, each deconstruct is followed by the next batch, until the list is empty, you click Select none or you leave the station. Starts turned off.
- Queue alert: a sound and a flash across the screen when a dungeon, battleground or other group finder queue is ready. Own sound choice and a button to try it. Starts turned off.
- Lock what I'm wearing, and Unlock what I'm wearing: buttons in the settings, /qol lock and /qol unlock, and keys you can bind.
- Fishing: a warning when the bag is nearly full at a bite, and a callout when a rare fish is caught. Both start turned off.

## 0.3.1
- Fixed: the bite alert missed the bite when the bait is kept in the craft bag. The bait count is now watched directly, wherever the bait is.

## 0.3.0
- Select none button under Select all on every deconstruct screen: empties the slot again.

## 0.2.1
- Fixed: the bite alert did not fire. It no longer depends on what the game calls the fishing state.
- /qol fishdebug prints every bag change in chat, to check the alert when it misses a bite.

## 0.2.0
- Fishing: bite alert. A sound and a flash across the screen the moment a fish bites. Choose the sound, or none, in the settings, and try it with a button. Starts turned off.
- Fishing: the right bait. Looking at a fishing hole chooses the bait that fits its water, and of the two that fit, the one you have the most of. With neither, Simple Bait. Needs the game in English. Starts turned off.

## 0.1.0
- First version. Everything starts turned off.
- Select all button on every deconstruct screen: blacksmithing, clothing, woodworking and jewelry stations, enchanting tables (glyph extraction) and the deconstruct-anything screen of Giladil the Ragpicker.
- Select all only selects. Nothing is deconstructed until you press the game's own Deconstruct key.
- Locked items, and items FCO ItemSaver or Item Saver protect, are never selected.
- Set items, set pieces you have not collected yet, gear with a trait you can still research, crafted gear and gear in an Armory build are left out until you allow each in the settings.
- Best quality to pick up: starts at Superior (blue).
- A chat line after each click says how many items were selected and why the others were left out.
- Start here page (/qol), settings page, and a key you can bind for Select all.
