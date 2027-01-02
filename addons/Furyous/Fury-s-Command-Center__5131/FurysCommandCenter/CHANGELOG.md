# Changelog

## 2027.01.01.02
- Inbox: a line too long for the window ends in dots and no longer stops in the middle of a word. A reload of the UI is enough.

## 2027.01.01.01
- **Restart the game once after this update** (a reload of the UI is not enough): the addon has new files, and the game only finds new files at a start.
- Tidied up the code: long files and functions are split by job. Nothing you see or do changes.

## 2026.12.29.02
- **New players notice Start here.** On a new install the Start here button is bright until the guide is finished, says "Continue: step 2 of 7" when you stopped on the way, and the settings window asks "New here?" on top. Skip closes the guide. Nothing changes if you already had the addon.
- Needs LibFury 2026.12.29.08. A reload of the UI is enough.

## 2026.12.29.01
- **New settings window.** Settings > Addons > Fury's Command Center now starts with a big button, "Open the settings window". The window holds the same settings as short rows: the small buttons at the end of a row turn it on or off, a click on a row shows the rest of its settings on the right, and there is a search box and "Only what is on". The strip and each addon's tiles are pages of their own there, one row per switch. The gear on the addon's window opens it, and the gear on the settings window opens the page under Settings > Addons. No setting changed. Needs LibFury 2026.12.29.02. A reload of the UI is enough.

## 2026.12.28.02
- The card of an addon that has no alerts says so in plain words. Before, it read as if the addon still needed an update.

## 2026.12.28.01
- Fixed an error at login (FurysCommandCenter.lua:103, "function expected instead of nil") that came up when another Fury addon loaded before the Command Center. Addons that loaded early could also be missing from the Command Center.

## 2026.12.27.03
- **Restart the game once after this update** (a reload of the UI is not enough): the addon has new files, and the game only finds new files at a start.
- Tidied up the code: long files and functions are split by job. Nothing you see or do changes.

## 2026.12.27.02
- Code shared with other Fury addons (the glow around an icon) comes from LibFury now. Nothing looks or works differently.
- Needs LibFury 2026.12.27.07.

## 2026.12.27.01
- A status line too long for its card ends in "..." and shows in full when you point at it. The same for the small line under an "Up next" entry.
- The labels above the numbers at the top stay inside their cell in every language.

## 2026.12.26.01
- **Watch the intro video** is on the first and the last step of Start here. It opens the video in your browser, and the game asks first.

## 2026.12.25.02
- New **Start here** guide: 6 steps in plain words instead of 11, about 2 minutes. Each step has one idea, the real switches with a short line under each, and a button to try things. Dots show where you are, and Skip goes to the last step. The last step shows what is on and what is off. Nothing was removed: what left the guide is still in the settings.

## 2026.12.25.01
- Less work after login: the Addons and Inbox tabs are made the first time you open the window, no longer after every login.

## 2026.12.24.02
- Tidier code, nothing you see changes: long lines are wrapped and a crammed line is split.

## 2026.12.24.01
- Code tidy only: a function nothing used any more is gone. Nothing changes in game.

## 2026.12.23.07
- Code tidy: seventeen checks for functions that are always there removed. README: the ZeniMax disclaimer the Add-On Terms ask for. Nothing changes in game.

## 2026.12.23.06
- Code tidy only: long lines wrapped and crammed lines opened up. Line breaks only; the compiled code is the same. Nothing changes in game.

## 2026.12.23.05
- Nothing changes in game. Nine functions that nested four or five levels deep were untangled so the code is easier to read.

## 2026.12.23.04
- Nothing changes in game. The comments in the code were shortened and tidied; the longer explanations moved to docs/CODE-NOTES.md on GitHub.

## 2026.12.23.03
- The strip no longer counts every tile in one frame every 3 seconds and each time it comes back on screen. A pass starts every 3 seconds and counts three tiles each quarter second. A count you ask for (a click, a setting) is still done at once.

## 2026.12.23.02
- /fury and part of a Fury addon's name now opens that addon, the same as it does without the Command Center. A word nothing matches says so in chat; it used to open or close the Command Center window.

## 2026.12.23.01
- Faster first minute after a login or /reloadui: the Command Center window is made ahead of time only when this character opened it in the last 7 days (needs LibFury 2026.12.23.03), and its tiles are then counted one per step instead of all in one frame.

## 2026.12.22.03
- The strip also counts one icon at a time when it is laid out again, for example when another addon adds its tiles as the world shows. Those later layouts still counted every icon at once.

## 2026.12.22.02
- Shorter freeze when the world shows after a login: the strip's numbers are worked out one icon at a time right after it appears, instead of all at once.

## 2026.12.22.01
- No more short freeze when the world shows after a login: each tile's hover text in the settings is worked out when you hover it, not for every tile up front.

## 2026.12.21.12
- Stealth mode: the Inbox and Bridge no longer show a hidden account's character names, and the Inbox hover tip reads "Hidden" like the row. Needs LibFury 2026.12.21.32.

## 2026.12.21.11
- Text ids now start with SI_ like the game's own (thanks to Baertram). Nothing you see changes. Needs LibFury 2026.12.21.30.

## 2026.12.21.10
- Fury's Character Tracker is now called Fury's Character Toolset. If you had hidden its button on the strip, it stays hidden. Needs LibFury 2026.12.21.28.

## 2026.12.21.09
- Fury's Inventory Ledger is now called Fury's Inventory Toolset. If you had hidden its button on the strip, it stays hidden. Needs LibFury 2026.12.21.27.

## 2026.12.21.08
- Big numbers use the grouping mark of your game language (12,345 in English, 12.345 in German).

## 2026.12.21.06
- The same words work after every Fury command now: `/fury move` unlocks every Fury window on the game screen so you can drag it, `/fury config` opens the settings, and `/fury help` ends with the same lines as every Fury addon.

## 2026.12.21.05
- **Start here guide rebuilt.** 11 short steps, one subject each. New in it: a **Show test tiles** button so you can try the strip before anything real shows up, the tiles of every Fury addon you have (not only the built-in ones), Hide until it changes, the strip's quick menu, and Theme and Chat messages for all Fury addons. The last step now also says how many tiles are on.
- The guide no longer says the strip hides while you play (it stays on screen unless you change that) or that useful icons are already on when you have no other Fury addon.
- Three switches had one tooltip in settings and another in the guide. Each has one text now.
- New pages on ESOUI and GitHub, in all seven languages.

## 2026.12.21.04
- The window opens without a stutter the first time: the window, the Bridge, the inbox rows and the addon cards are made ahead of time while you stand idle after login. Inbox rows no longer get new click handlers on every redraw. Needs LibFury 2026.12.21.05.

## 2026.12.21.03
- Smaller and faster to load: English texts load once (an English game read them twice before), the translator notes moved out of the addon to docs/lang-notes.txt on GitHub, and the language files use one table each. The language files are about a fifth smaller. Common words (Start here, Open settings, Clear, Select all and others) now come from LibFury, so they read the same in every Fury addon. English is unchanged; a few translated words changed to match the other addons.
- Code tidy (from Baertram's suggestions): fonts and the game language come from LibFury constants, action bar and trait numbers use the game's own constants, and the ESO theme for XML windows is one LibFury helper. Needs LibFury 2026.12.21.04. Needs a full game restart (new file lang/strings.lua).

## 2026.12.21.02
- **Hide until it changes.** Shift+click a tile on the strip, or right-click a line under Needs you, and pick Hide until it changes: the tile stays dark until its number is different. Show hidden tiles again is on the strip's menu.
- **Currency near its cap** (new built-in tile): transmute crystals and trade bars at 90% of what you can hold, red at the cap, so new ones aren't lost.
- Daily endeavors left (Character Tracker) is no longer on at install. Where it was already on, it stays on.

## 2026.12.21.01
- Full code review, fixes: the strip lays itself out again after tiles change while "quiet" is on; a timer tile from another Fury addon shows its end time.

## 2026.12.20.01
- **Dates in your language.** Day and month names in dates on screen now come in the game's language instead of always English. English is unchanged. Needs LibFury 2026.12.20.02.
- **Smoother translations.** Sentences in German, French, Spanish, Russian, Japanese and Chinese that were joined from older pieces were reread and reworded so they read as one natural sentence (word order, agreement, counts, punctuation). English is unchanged.

## 2026.12.19.07
- **Texts cleaned up for translators.** Sentences that were built from several pieces are now one whole text each (with whole singular and plural versions), and names the game already has (gear slots, settings pages, qualities, weekdays and more) now come from the game itself, so every language shows the game's own word. Fewer texts to load. English reads exactly as before.

## 2026.12.19.06
- **Translations use the game's own words.** German, French, Spanish, Russian, Japanese and Chinese texts now use the exact terms the game's client shows for its menus, windows, items, stats and qualities (for example German "Fundbericht", Spanish "gremio"). English is unchanged.

## 2026.12.19.05
- **German texts reviewed.** German wording corrected after a review, so terms match the game's own German. Every English text now carries a short note for translators. English is unchanged.

## 2026.12.19.04
- **New: Theme box.** Pick "Fury's theme" or the "ESO theme" (the game's own look) for all Fury addons at once, or for the Command Center alone. The strip and the window follow it after a reload of the UI. Needs LibFury 2026.12.19.05.

## 2026.12.19.03
- **Other languages fit better.** The Open and Settings links on each card are as wide as their words need, a card's "needs you" words get a smaller size when they would run into the addon's name, and Mark all read is shorter. Needs LibFury 2026.12.19.04. English is unchanged.

## 2026.12.19.02
- **Now in German, French, Spanish, Russian, Japanese and Chinese.** On a game client in one of those languages, the strip, window, tiles, settings and Start here show in that language. The translations are new and machine-made: better wording is welcome. English is unchanged. Addon names stay in English.

## 2026.12.19.01
- **Ready for other languages (nothing changes in English).** Every text the Command Center shows (strip, window, tiles, settings, Start here) now lives in one file, lang/en.lua, instead of being spread through the code. A translation can later be added as lang/de.lua, lang/fr.lua and so on. All the English texts are exactly the same as before. Addon names stay in English.
- Needs LibFury 2026.12.18.03 or newer (the current one on ESOUI).

## 2026.12.18.01
- **Start here guide rewritten.** Plain words, 10 steps: the strip and how to use it, its look, the built-in tiles, the window, the inbox, stealth mode and the clock. Try-it buttons open the window and the inbox.
- **Keys:** texts now say Controls > Fury's Addons.
- **Review fix:** a leftover weak table in the tile counter is now a plain table.
- README rewritten as a full plain-language guide, with every tile from every Fury addon.

## 2026.12.17.02
- **Review fixes (ESOUI addon check):** Command Center now asks for LibFury 2026.12.17.06 or newer (the one on ESOUI now). Nothing changes in what the addon does.

## 2026.12.15.01
- **Review fixes (ESOUI addon check):** small code tidy-ups the ESOUI checker asks for (no needless fallbacks after game calls, no checks for game parts that always exist, slash commands and long table fields set up the standard way). Nothing changes in what the addon does.

## 2026.12.13.02
- **New short name:** /fcc opens or closes the Command Center, the same as /fury and /furycc. It is only set when no other addon already uses it. Stealth mode tips now name /fstealth (LibFury 2026.12.13.07); /furystealth still works.

## 2026.12.13.01
- **Review fixes (ESOUI addon check):** the addon icon is now a compressed texture (4 KB instead of 16 KB; it looks the same). Nothing changes in what the addon does.
- **Needs LibFury 2026.12.12.08** (the current one). In Minion, update LibFury too.

## 2026.12.12.03
- **Fixed: a UI error at login** ("Strip.lua:957: function expected instead of nil"). Needs LibFury 2026.12.12.05, which hands the Command Center the helpers it was missing. This also makes the strip's right-click menu picks go back to the game as intended.

## 2026.12.12.02
- **Move my windows moves the strip too:** when any Fury addon's Move my windows screen is up (like Quality of Life's or Tank Tools'), the strip can be dragged there even if you locked it, so you can place it against your other windows. It locks again when you click Done or press Esc. Needs LibFury 2026.12.12.03.

## 2026.12.12.01
- **Back to the game after a strip menu pick:** after you pick something in a right-click menu on the strip, the cursor goes away and you play on. A pick that opens a window or a menu screen keeps the cursor, as before. Needs LibFury 2026.12.12.01.

## 2026.12.11.06
- **No changes in the game:** version number only.

## 2026.12.11.04
- **A tile can glow:** an addon can ask for a soft light that slowly fades in and out around its icon on the strip, for something you can act on right now. First user: Guild Toolset's anniversaries tile while someone on the list is online (Guild Toolset 2026.12.11.13). The glow only runs while the strip is on screen and stops as soon as the tile stops asking. In grouped mode the addon's icon glows.

## 2026.12.11.03
- **Chat messages** (new box in Command Center settings): pick which chat lines Fury's addons print. **All my addons** sets All, Important only or None for every Fury addon at once; the line below it sets this addon on its own (Same as all addons, or its own pick). **Important notices as pop-ups** (starts off) also shows each important line as a small pop-up, even with chat set to None. Answers to a command you type or a button you click always show. Nothing changes until you pick: everything starts on All. The Command Center prints no lines of its own; the box is here so the setting is also found here.
- **Needs LibFury 2026.12.11.04.**

## 2026.12.11.02
- **Fixed: UI error on the Inbox tab** ("View.lua:382: function expected instead of nil"). The Inbox's new Addon drop-down and search box need LibFury 2026.12.11.03, which hands the list helpers to the Command Center too.

## 2026.12.11.01
- **Inbox: filter and search:** an **Addon** drop-down (tick one or several addons; remembered) and a search box sit above the messages on the left. Mark all read and Clear all moved to the right.
- **Needs LibFury 2026.12.11.01.**

## 2026.12.08.03
- **Tidy, nothing changes in the game:** the rows under "Needs you" and "Coming up" built their two text lines with the same code twice. They share one helper now.

## 2026.12.08.02
- **Guided setup on the addon page:** the ESOUI page and the README now have a "Guided setup: Start here" part near the top: what the Start here guide walks you through, and how to open it again. Nothing changes in the game.

## 2026.12.08.01
- **One window texture for all Fury addons:** the worn window texture now comes from LibFury, so this addon no longer carries its own 1 MB copy. Needs LibFury 2026.12.08.01; in Minion, update LibFury too.
- **Slash commands:** /furycc is this addon's own command and always works. /fury still works as before, unless another addon already uses it.
- **Hands itself to LibFury:** the Command Center now tells LibFury it is here, instead of LibFury searching for it by name. Nothing changes on screen.
- **Tidy:** the retired Fury's Addons Menu is no longer looked for, and its list is no longer taken over.
- **Version numbers are now the date:** this build is 2026.12.08.01 (year, month, day, build of that day). Nothing else changes about updates.

## 1.0.33
- **Opens in front:** a window you open, the Start here guide included, now comes up in front of every other Fury window that is already open, whichever addon it belongs to. Clicking a window brings it to the front too. Before, it could open behind another one.
- **Needs LibFury 1.0.5 or newer.** In Minion, search for LibFury and update it.

## 1.0.32
- **Start here guide, friendlier:** a new "How to use it" step: what a number on a tile means, what left-click and right-click do, /fury, and moving the strip.
- **Settings:** Start here and Open the Command Center sit side by side at the top, as in every Fury addon. Open the inbox moved into the Inbox box. The strip, Inbox and Stealth mode say on or off after their names, and the boxes of tiles sit under a Tiles heading.
- **Needs LibFury 1.0.4 or newer.** In Minion, search for LibFury and update it.
- **Nobody's saved settings change.** Only where things sit and what they are called.

## 1.0.31
- **Start here:** the window now has a Start here button in its title bar, as in every Fury addon. It opens a short first-time guide, one step at a time, with the real switches in it: the strip, the built-in tiles and the inbox, and Stealth mode. It opens by itself with the window the first time on a new install. Back, Next and Skip at the bottom; every choice is also in Command Center settings.
- **/fury start** opens the guide.
- **Needs LibFury 1.0.3 or newer.** In Minion, search for LibFury and update it.
- **Nothing new to turn on.** No setting changed.

## 1.0.30
- **Stealth mode:** new box in Command Center settings: the switch, "Hidden accounts and characters" (one per line), "Hide gold amounts" (on) and "Stealth button on the strip" (off). /fury stealth turns it on or off.
- **While Stealth is on:** private addons leave the strip, title bars, cards, Bridge and inbox; the Bridge's gold reads •••; hidden accounts read "Hidden" in lines and tips.
- **Nothing new to turn on.** No setting changed.

## 1.0.29
- **Shorter click hints:** the strip's hover text and the list that opens over an addon's icon now say "Left-click opens, right-click for more." (or "right-click for settings" where that is what it does) instead of the longer wording.
- **Nothing new to turn on.** No setting changed.

## 1.0.28
- **Addons can add their own choices to their strip icon:** an addon may offer a few choices of its own (a switch for the whole addon, say). They show in its icon's right-click menu, together with its settings. Addons without any work as before: right-click opens their settings.
- **Nothing new to turn on.** No setting changed.

## 1.0.27
- **One Command Center icon on the strip:** with "One icon per addon" on, the strip showed the Command Center twice: its own icon at the start, and a second icon further along for its built-in lines, which opened the settings. Now there is one, the first icon. It opens the window; the settings are behind the gear in the window and on right-click, as in every other Fury addon.
- That first icon now also counts the Command Center's own lines that need you (bag, repair, weapon charge, mail, whichever you turned on), with the ring and "!" when one is urgent, and its hover text names them.
- The Command Center's Open button on the Addons tab opens the Bridge, not the settings.
- **Nothing new to turn on.** No setting changed.

## 1.0.26
- **Shared helpers moved into a library:** the Fury Night look, tips, pop-ups and the other helpers every Fury addon shares used to be copied into each addon. They now come from one library, LibFury, so a fix there reaches every Fury addon at once. Nothing looks or works differently.
- **New required library:** LibFury. In Minion, search for LibFury and install it (Minion 3 does not install libraries for you). Without it, the game won't load this addon.
- **Nothing new to turn on.** No setting changed.

## 1.0.25
- **Crisper text on light buttons:** the light violet buttons (Yes, Start, Send and the like) drew their dark text with a shadow under it, which made it look blurry. Their text now has no shadow, so it reads sharp. Dark buttons are unchanged.
- **Nothing new to turn on.** No setting changed.

## 1.0.24
- **Fixed:** hovering a text box that has a hover tip could raise a UI error in the shared window code. Fixed here as in the other Fury addons.
- **Nothing new to turn on.** No setting changed.

## 1.0.23
- **Lighter when out of sight:** the timer that counts the tiles every few seconds now stops completely while the strip and the window are both hidden (in combat, in menus, with the strip turned off) and starts again the moment either shows. Before, it kept ticking and only skipped the counting.
- With the strip turned off, the window's numbers now keep themselves up to date while it is open.
- **Nothing new to turn on.** No setting changed.

## 1.0.22
- **For addon authors:** an addon can ask to sit below the others on the Addons tab with `FurysCommandCenter:AddonLast(name)`. Those addons keep their A to Z order among themselves. The strip and the settings are unchanged.
- **Nothing new to turn on.** No setting changed.

## 1.0.21
- **A grouped strip (new setting, starts turned off):** Settings > Addons > Fury's Command Center > The strip > "One icon per addon". The strip then shows one icon per Fury addon in place of one per tile, with the number of its lines that need you. An addon with something urgent gets a ring and a "!", so it does not depend on color.
- **Hover list:** on the grouped strip, hovering an icon lists that addon's lines (Urgent, To do, then what is good to know), each with the same button as on the Bridge. Click the icon itself to open the addon, as before.
- **The top item in words (new setting, starts turned off):** "Name the top item in words" writes the most urgent line at the end of a grouped row.
- The strip's right-click menu switches between "One icon per addon" and "One icon per tile".
- **Everything new starts turned off.** Your strip looks the same until you turn it on.

## 1.0.20
- **Bridge, real buttons:** a line's button can now carry its own word, set by the addon it comes from. With Fury's Guild Toolset 1.34.62: "Review" on applications and bank alerts, "Draw" on a raffle whose sales have ended, "Say it" on anniversaries.
- **Bridge, a fuller "Coming up":** your other Fury addons can now add to it. Guild Toolset 1.34.62 adds the guild event you have sign-ups for and when each raffle starts or ends. Character Tracker 1.9.16 adds research and riding lessons for every character on the account (the Command Center then leaves its own research and riding lines out).
- **Nothing new to turn on.** No setting changed.

## 1.0.19
- **Bridge, ranked by weight, not by time:** the lines under "Needs you" are now marked **Urgent** (something is wrong, or someone is waiting on you) or **To do** (yours to do when you get to it). They were "Now" and "Soon", which suggested a clock that isn't there.
- **Good to know:** lines that only report (a raffle that is selling, sales this week) moved out of "Needs you" into their own block under it. The number at the top of "Needs you" now counts only what needs you.
- The Open button on each line is narrower, so long lines are no longer cut off as early.
- **Nothing new to turn on.** No setting changed.

## 1.0.18
- **Fixed:** opening the Bridge gave a UI error (the weekly reset timer asked the game for something it does not have).
- **Nothing new to turn on.** No setting changed.

## 1.0.17
- **The Bridge, a new first tab in the window (`/fury`):** one screen for what needs you and what is coming.
  - **Vitals:** your gold (this character and bank), bag and bank slots, and the time left to the daily reset, the weekly reset and the guild trader change.
  - **Needs you:** everything your Fury addons are counting, in one list, most urgent first. Each line is marked Now, Soon or Note with a word and its own icon, so it never depends on color. The button on the line opens the right place.
  - **Coming up:** what is on a clock in the next 7 days, soonest first: resets, the trader change, and on this character research and the next riding lesson. Your other Fury addons will add their own (guild events, raffles) as they are updated.
  - **Since you last looked:** one line at the bottom with how many inbox messages came in since you last closed the window.
- **The window can be resized:** drag any edge. It remembers its size.
- `/fury bridge` and `/fury addons` open the window on that tab. The Addons and Inbox tabs are as before.
- **Nothing new to turn on.** No setting changed. The Bridge works only while the window is open.

## 1.0.16
- **Behind the scenes:** the shared window code can now make windows resizable, as in the Guild Toolset. Nothing changes in this addon's windows.
- **Nothing new to turn on.** No setting changed.

## 1.0.15
- **Search boxes:** the text you type and the grey hint in every text box use the header font too.
- **Nothing new to turn on.** No setting changed.

## 1.0.14
- **Prose Antique everywhere:** lists, tables, numbers and every other text the addon draws now use the header font too, at the same sizes as before.
- **Nothing new to turn on.** No setting changed.

## 1.0.13
- **A worn, in-game look, same colors:** the windows now use a worn backdrop that fades out at the window's edges in place of a frame line, in the Fury Night colors, the same look as Fury's Quality of Life 1.0.23. Settings windows built by the shared look use the game's own check box, slider and dropdown list.
- **One font:** window titles, headings, tabs, buttons and hover tips use the header font (Prose Antique).
- **Softer buttons:** buttons have a faint outline that brightens under the mouse.
- **Nothing new to turn on.** No setting changed.

## 1.0.12
A new look, same colors. Nothing new to turn on.
- **12 or 24-hour clock.** Command Center settings > Dates and times: one box that sets how every Fury addon writes a time (3:05 PM or 15:05). Starts on the 12-hour clock.
- **Its own icon:** a compass, on the strip, in the window and on the settings page.
- **Count badges.** The numbers on the strip sit on a small dark badge, so they read on any icon and any background.
- **Buttons** are flat Fury Night buttons that light up under the mouse, and every text box looks the same: dark, with an edge that turns violet while you type.
- **Hover tips** are drawn in the addon's own colors, in place of the game's tooltip.
- **Confirm pop-ups** are drawn in Fury Night colors: Enter confirms, Esc cancels.
- **Windows fade in** when they open (0.12 seconds).
- **Settings:** the boxes are sorted A to Z, and the page title matches the windows.

## 1.0.11
Same strip, same window, less work for your game. Nothing new to turn on.
- **Rests when you can't see it.** The strip no longer counts its tiles while it is out of sight, in combat or with a menu open. The numbers are brought up to date the moment it comes back.
- **Each tile is asked once.** One pass over the strip and the window used to ask the same tile for its number up to four times, and sorted the list of addons and tiles again every time. Now each tile is asked once and the sorted lists are kept until an addon registers something.
- **Only what changed is redrawn.** A number on the strip, or a line on a card in the window, is only touched when it changes. With the window open, the cards used to be taken down and put back every 3 seconds; now they stay where they are.
- **Gear needs repair, Weapon charge low.** These two built-in tiles now just count. The list of item names is only made when you hover the tile.
- For addon authors: a tile's `count` is called at most once per frame. Call `FurysCommandCenter:Changed(id)` when its number changes and it shows at once, as before.

## 1.0.10
- **One settings page.** The Command Center window's own Settings tab is gone: its gear, `/fury settings`, the strip's menu and the Command Center's own card all open Settings > Addons > Fury's Command Center, where everything is.
- **Needs LibAddonMenu-2.0** now, like every other Fury addon (in Minion, search for LibAddonMenu).
- The daily login reward tile is gone: the game no longer has daily login rewards.

## 1.0.9
- **Fury's Command Center has its own page in Settings > Addons**, like every other Fury addon: the strip (what it shows, when it shows, look), the inbox, the built-in tiles, and a box per Fury addon with its button and tiles. They are the same settings as the window's Settings tab, which stays. `/fury settings` and Settings on the Command Center's own card open the new page. Needs LibAddonMenu-2.0 (in Minion, search for LibAddonMenu); without it the window's Settings tab still has everything.

## 1.0.8
- **Built-in tiles** that need no other addon (all start turned off; pick them in the Settings tab): bag almost full, gear needs repair, weapon charge low, unread mail, daily login reward, and riding lesson ready and skill points to spend (these two only without Fury's Character Tracker, and bag space only without Fury's Inventory Ledger, so nothing shows twice). Once you pick one, they get a card of their own in the window.
- **Inbox** (starts turned off; Settings tab > Inbox, or `/fury inbox`): a new tab that keeps what your Fury addons tell you, newest first, so you can catch up on what happened while you weren't looking. The Command Center's icon on the strip shows how many are unread (click it to read them). Click a line to open it. Kept for 14 days, at most 100.
- For addon authors: `FurysCommandCenter:Post({ addon, text, level, open })` leaves a line in the inbox.

## 1.0.7
- The cards in the Command Center window (`/fury`) are sorted A to Z too, the same order as the strip.

## 1.0.6
- Hover text on the strip starts with the addon's name and what each click does, so a long list (like writs on many characters) can't bury them.

## 1.0.5
- **Tiles are the launchers now.** Left-click a tile to open its addon right where the tile points (the applications tile opens Applications, the bank tile opens Bank alerts, and so on). Right-click opens that addon's settings. Shift+click gives the old menu (the tile's extra choices, take it off the strip, the strip's options).
- **One icon per addon is enough.** An addon with a tile on the strip no longer also gets a plain button. An addon with no tile showing keeps its plain button, which works the same way (left-click opens, right-click settings, Shift+click menu).
- **Sorted by name.** The strip, the window title bars and the Settings tab list Fury's addons A to Z, each addon's tiles together.

## 1.0.4
- **More from Fury** now lists Fury's Tank Tools.

## 1.0.3
- First release.
- The strip: a small bar you can drag anywhere, as a row or a column, with a button per Fury addon and tiles that count what needs you. Left-click opens, right-click gives a menu. Hides in combat.
- The Command Center window (`/fury`): a card per Fury addon, status first, with "All clear" or "N need you", one line per thing it watches, and small Open and Settings links. Then cards for the Fury addons you don't have yet.
- Settings tab: every strip option, and a box for each button and tile.
- `/fury strip`, `/fury settings`, `/fury demo` (test tiles), and two keys under Controls > Keybindings > Fury's Addons.
- Fury addons that still register only with Fury's Addons Menu get a card and a button too.
