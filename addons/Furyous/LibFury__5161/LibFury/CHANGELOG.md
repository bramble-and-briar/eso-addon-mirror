# LibFury changelog

## 2026.12.20.04
- Start here walkthroughs: the Back and Skip buttons had no words. The game strings they used exist only on the login screens, not in the game.

## 2026.12.20.03
- ESO theme: item icons and other pictures in Fury windows are bright again. The game's window backdrop drew its dark middle over them; only its frame is kept now (the dark fill under it stays).

## 2026.12.20.02
- **Dates in every language.** New T.OsDate: os.date with the game's own day and month names (short names in the language files). Fury addons use it for dates on screen. English output is unchanged.
- **Smoother translations.** Sentences in German, French, Spanish, Russian, Japanese and Chinese that were joined from older pieces were reread and reworded so they read as one natural sentence (word order, agreement, counts, punctuation). English is unchanged.

## 2026.12.20.01
- **Windows open a little faster.** A Fury button with a hover tip now shows its tip from the hover handlers it already has, instead of adding two more of its own. Fewer handlers make the first open of windows with many buttons quicker (Armory Toolset's set edit window has 42 buttons). Buttons look and act the same.

## 2026.12.19.11
- **Texts cleaned up for translators.** Sentences that were built from several pieces are now one whole text each (with whole singular and plural versions), and names the game already has (gear slots, settings pages, qualities, weekdays and more) now come from the game itself, so every language shows the game's own word. Fewer texts to load. English reads exactly as before.

## 2026.12.19.10
- **Translations use the game's own words.** German, French, Spanish, Russian, Japanese and Chinese texts now use the exact terms the game's client shows for its menus, windows, items, stats and qualities (for example German "Fundbericht", Spanish "gremio"). English is unchanged.

## 2026.12.19.09
- ESO theme: the chosen settings menu entry is a plain light grey (the game textures in .08 showed teal).

## 2026.12.19.08
- ESO theme: the chosen and hovered entries in a settings menu use the game's own list highlights (the chosen entry still showed as a solid white bar in .07).
- ESO theme: striped rows are easier to see, and the window fill under the game's backdrop is as solid as Fury's theme.

## 2026.12.19.07
- ESO theme: windows get a dark fill under the game's backdrop, so windows behind them no longer show through.
- ESO theme: the chosen entry in a settings menu no longer shows as a solid white bar until the mouse passes over it.

## 2026.12.19.06
- **German texts reviewed.** German wording corrected after a review, so terms match the game's own German. Every English text now carries a short note for translators. English is unchanged.

## 2026.12.19.05
- **New: pick your theme.** Every Fury addon now has a Theme box in its settings: "Fury's theme" (navy and violet, as before) or the "ESO theme" (the game's own look: its window backdrop, tan text, the game's fonts and the game's stone buttons and text boxes). One drop-down sets it for all Fury addons at once, a second one for just that addon ("Same as all addons" by default). A new theme shows after a reload of the UI, and you are asked first. Nothing changes until you pick: everyone starts on Fury's theme.
- The sliders on the settings pages are now the game's own slider in both themes.
- For addon authors (only added, nothing changed): T.THEME / T.ESO, T.HEX (each color as RRGGBB), T.Font(font), T.Restyle(parent, styles), T.ThemeOptions(), and LibFury:GetAllTheme / SetAllTheme / GetOwnTheme / SetOwnTheme / ThemeFor.

## 2026.12.19.04
- **Button words always fit.** When a button's words are wider than the button (longer words in other languages), they now get a smaller size of the same font instead of being cut off. Words that fit look exactly as before, so English is unchanged. For addon authors: new T.FitFont(control, font, room) does the same for any label; nothing that was here changed (only added).

## 2026.12.19.03
- **Now in German, French, Spanish, Russian, Japanese and Chinese.** On a game client in one of those languages, every text the library shows (pop-ups, settings, Start here, Auto invite, More from Fury, Stealth mode) is in that language. The translations are new and machine-made: better wording is welcome. English is unchanged. For addon authors: nothing that was here changed (only added).

## 2026.12.19.02
- **Ready for other languages (nothing changes in English).** Every text the library shows (pop-ups, settings, Start here, Auto invite, More from Fury, Stealth mode) now lives in one file, lang/en.lua, instead of being spread through the code. A translation can later be added as lang/de.lua, lang/fr.lua and so on, without touching the code. All the English texts are exactly the same as before. For addon authors: nothing that was here changed (only added).

## 2026.12.19.01
- **Auto invite: only "The event's group" uses the event.** With an event pasted in Guild Toolset, Dynamic group, IA, Group and Trial used to borrow its group size and CP limit (people under the event's CP were not invited, even for a Group of 4). Now those picks ignore the event completely: Dynamic group fills to a full group, the others to 2, 4 or 12, and nobody is turned away for CP. The event's group still fills the event's size and checks its CP. With nothing picked yet, Fill to starts on Dynamic group.

## 2026.12.18.03
- **New names:** Fury's Armory and Fury's Tank Tools are now called Fury's Armory Toolset and Fury's Tank Toolset in the More from Fury lists and Command Center cards.

## 2026.12.18.02
- **More than one code ad in Auto invite.** Code ad is now a drop-down of your saved ads (up to 10). Under it: Add and Edit (both open a pop-up to type the ad in, with Default, Cancel and Save), Copy (puts the picked ad in the chat box; was Copy code ad at the bottom of the window) and Delete (asks first; hidden when only one is left). Your old code ad is Ad 1. Shows in Quality of Life's Auto invite window and Guild Toolset's Auto invite tab (one shared list). For addon authors: the Copy code ad button at the bottom of the panel (opts.buttons) is gone; Ad, AdText and SetAd still work on the picked ad.

## 2026.12.18.01
- **Jump to links in Fury main windows.** A main window whose list on the left has three or more groups gets a "Jump to" row under the search box: one link per group moves the list to it, and each group heading has a Back to top link. Quality of Life uses it. Nothing that was here changed (only added).

## 2026.12.17.10
- **Auto invite on the Group page looks like one piece.** The Auto invite button and its gear now sit together in one small box, so the gear clearly belongs to Auto invite.

## 2026.12.17.09
- **A "Fury's Addons" page in Controls.** Game menu > Controls now has a Fury's Addons entry under Keybindings. Click it to see the keys of every Fury addon you have, each under its own heading, and set them there. The headings and the keys under each go A to Z. Those keys leave the main Keybindings list. With libAddonKeybinds installed, its Addon Keybinds page shows your other addons' keys, and the Fury keys stay on this page. Keys you already set stay set. (Only added; nothing that was here changed.)
- **Review fix (ESOUI addon check):** the saved settings line is written the way the checker expects. Nothing changes in what the library does.

## 2026.12.17.06
- **Info pop-ups with one button.** A Fury pop-up that only tells you something now shows just its button (like "Got it"), with no Cancel next to it. Esc still closes it. Fury's Armory uses it. For addon authors: kind = "info" on T.Confirm (only added; nothing that was here changed).

## 2026.12.17.05
- **"More from Fury" in A-Z order.** The buttons and lines at the end of every Fury addon's settings and Start here pages now go A to Z.

## 2026.12.17.04
- **Fury's Armory in "More from Fury".** The list at the end of every Fury addon's settings page and Start here page, and the Command Center's "not installed yet" cards, now name Fury's Armory too.

## 2026.12.17.03
- **A list that keeps several picks stays open while you tick.** Each tick used to close it, so you had to open it again for every pick.

## 2026.12.17.02
- **Fix: several picks stay picked.** In a list that keeps several picks, ticking a second one unticked the first. Every pick now stays until you untick it.

## 2026.12.17.01
- **Pick several in one list.** Settings pages can now show the game's own drop-down that keeps several picks (each one ticked). Right-click it to tick all or clear all. Fury's Quality of Life uses it for Traits to keep. For addon authors: multiSelect = true on a dropdown, as in LibAddonMenu (only added; nothing that was here changed).

## 2026.12.16.01
- **Game pop-ups show in front.** Fury windows now sit on the same layer as the game's own windows (inventory, guild roster, mail), so the game's pop-ups (like Edit note, or the "open this website?" question), the chat box, menus and tooltips show over them and can be clicked. Clicking a Fury window still brings it in front of the other Fury windows.
- **Fury yes/no pop-ups** sit on the same layer as the game's pop-ups.
- **License file** on GitHub names LibFury on its first line.

## 2026.12.15.02
- **Slash commands set at load.** /fstealth and /furystealth are now set when LibFury loads, not when the file is read (ESOUI review). They work the same.
- **One less check.** The Auto invite button no longer checks that the game's group window exists; it always does.
- **License file** now names LibFury on its first line.

## 2026.12.15.01
- **Notes in boxes.** Guide and settings windows can put a note in a box of its own: a thin frame and a faint fill in blue, yellow, green or violet, with its own title. Each thought stands apart.

## 2026.12.14.03
- **Move my windows opens with the cursor.** Opened from the settings, the game counted leaving the menu as going back to the game and turned the cursor off, so the screen came up without the banner, the game's boxes or a pointer. The cursor now stays on until you press Done, Esc or the cursor key.

## 2026.12.14.02
- **Move my windows: one Esc ends it.** While the move screen is up, Esc and the cursor keys are handled by LibFury first: one press locks every window of every Fury addon and the game's boxes, and goes back to where you came from, the same as Done. Esc still closes an open pop-up first.

## 2026.12.13.07
- **New short name:** /fstealth turns Stealth mode on or off. It is only set when no other addon already uses it. /furystealth still works.

## 2026.12.13.06
- **New: Auto invite (invite by code)**, moved here from Fury's Guild Toolset so Fury's Quality of Life can show it too. Both addons show the same panel and share one setting and one listener, so nobody gets two invites. Your Guild Toolset settings (code, Fill to, kick offline) carry over.
- **Listen in:** pick the chats where typing the code gets an invite: All, Public chat (say, yell and every zone channel), and each of your guilds (their officer chat too). Whispers always count. The first time you tick Public chat with a short code, a one-time note explains what that means.
- **Code ad:** type your own line for Copy code ad. {code} becomes your code, so changing the code never breaks it. Default puts the first line back. A count shows its length (chat lines stop at 350).
- **Group page button:** Auto invite on the game's Group page: a button at the top right says Auto invite: ON, OFF or FULL. Click it to turn Auto invite on or off; the gear next to it opens Auto invite. It shows only while Auto invite is turned on in Quality of Life or Guild Toolset.
- For addon authors: LibFury.Invite (only added; nothing that was here changed).

## 2026.12.13.03
- **Now requires LibAsync:** a small library by votan, Sharlikran and Dack that many addons already use, so you may have it. In Minion, search for LibAsync (Minion 3 does not install libraries for you). Without it, LibFury and every Fury addon will not load.
- **Settings windows:** the menu rows below the first screen are now made through LibAsync, one row per step, as many steps each frame as your computer has time for (it was 8 rows per frame on every computer). Nothing looks or works differently.

## 2026.12.13.02
- **Smaller download:** the worn window texture is now a compressed texture (256 KB instead of 1 MB; it looks the same). Nothing else changes.

## 2026.12.13.01
- **Settings windows open faster, and stay fast as features are added.** The menu rows you see first are made in the click that opens the window; the rest are made a few at a time over the next frames, out of sight below. Before, every row was made at once (about 260 controls for Quality of Life). Nothing looks or works differently.

## 2026.12.12.08
- **Fixed: Move my windows could open without the mouse cursor**, so nothing showed until you pressed the cursor key. It now always opens with the cursor on.
- **Fixed: a Fury pop-up that opened by itself (like at login) had no mouse pointer**, and the pointer key did nothing. The pointer now stays on while a pop-up waits for your answer. For addon authors: T.ConfirmOpen() (only added).

## 2026.12.12.07
- **Move my windows ends as soon as you press Esc** (it waited for the screen to finish closing), so every window locks at once.

## 2026.12.12.06
- **Fixed: Done on Move my windows did nothing**, so you stayed on the move screen. The game windows' boxes covered the banner; the banner now sits above everything, and Done ends the screen itself (locks everything and takes you back) instead of waiting on the game.
- For addon authors: T.StopMoving() (and LibFury:StopMoving). Only added.

## 2026.12.12.05
- **Fixed: Fury's Command Center gave a UI error at login** ("Strip.lua:957: function expected instead of nil"). The new move and back-to-the-game helpers were not handed to the Command Center. They are now (this also fixes the Command Center's strip menus not going back to the game).

## 2026.12.12.04
- **Move my windows:** an addon can put its own button on the move banner (Quality of Life uses it for its Game windows switch). The Game windows button that opened the game's Edit HUD is gone: Quality of Life now shows the game's windows on the same screen.
- For addon authors: T.AddMoveButton(text, onClick, tip, width) (and LibFury:AddMoveButton). Only added: nothing an addon used before changed.

## 2026.12.12.03
- **Move my windows, for every Fury addon at once:** one screen that unlocks every Fury window on the game screen, from any addon, so you can place them all against each other. Done or Esc locks them and takes you back to the settings you came from. A Game windows button on its banner opens the game's own Edit HUD for the game's windows.
- For addon authors: T.AddMover(set), T.StartMoving(back), T.IsMoving() (and LibFury:AddMover, :StartMoving, :IsMoving). Only added: nothing an addon used before changed.

## 2026.12.12.02
- **Back to the game after a Fury pop-up:** Yes/No pop-ups (like Quality of Life's "Start the combat log?") turned the cursor on and left it up. After you answer, the cursor goes away and you play on, unless a window is open.

## 2026.12.12.01
- **Back to the game after a pick:** a pick in a menu on the screen, or a line an addon puts in your chat box, no longer leaves the mouse cursor up once you are done. After the pick, or once you press Enter or Esc in the chat box, the cursor goes away and you play on. A pick made in a window keeps the cursor, as before.
- For addon authors: T.BackToGame() and T.ChatThenGame(text, channel, target). Only added: nothing an addon used before changed.

## 2026.12.11.05
- **Important notices as pop-ups wait out a fight:** in combat the pop-up is held and shows when the fight ends. Several in one fight show as the newest, with "and N more" under it. The chat line still goes out at once.
- **No screen tint in combat:** any Fury pop-up that shows mid-fight leaves the violet screen tint off, so the fight stays clear. Out of combat it looks as before. (T.Alert has a new 5th argument, tint, to keep it.)

## 2026.12.11.04
- **Chat messages levels for every Fury addon:** each line an addon prints can now say what it is: important (a warning, something that needs you) or minor (a receipt of something done on its own). The player picks All, Important only or None for all Fury addons, for one addon, or for one feature, each "Same as" the level above it. Lines without a kind (answers to a command or a click) always show. Saved once per PC.
- **Important notices as pop-ups** (starts off): an important line also shows as the small Fury pop-up, even when chat is set to None.
- For addon authors: T.Chat(text, feature, kind), T.ChatAs(name, text, feature, kind), T.ChatShows, T.ChatLevel, T.ChatOptions() (the settings box) and T.ChatLines(feature, tip) (one feature's drop-down). Only added: nothing an addon used before changed.

## 2026.12.11.03
- **Drop-downs that take several ticks stay open.** Each line is now one of the game's own menu check boxes: tick as many as you like, then click anywhere else to close the menu. Before, the menu closed after every tick.
- **Fixed: Fury's Command Center gave a UI error on its Inbox tab** ("View.lua:382: function expected instead of nil"). The new list helpers were not handed to the Command Center. They are now.

## 2026.12.11.02
- **Fixed: buttons sized to their text could come out too narrow**, with the text cut off ("Copy for Dis"). The text is now measured on its own, not as it is drawn at that moment.

## 2026.12.11.01
- **New: one way to build lists:** drop-downs with a ticked pick (one tick or several), filters on the left and actions on the right, a search box, column sorting with arrows, rows picked with Ctrl-click and Shift-click, and actions on several rows run one at a time. Fury's addons use these from their 2026.12.11 builds on. Added only: nothing an addon already used was changed or removed.
- **Tidy:** the library's own version number matches the addon version again (it had stayed at 2026.12.08.04).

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
