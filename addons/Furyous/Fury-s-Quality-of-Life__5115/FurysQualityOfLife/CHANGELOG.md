# Fury's Quality of Life changelog

## 2026.12.09.03
- **Who pulled:** names other players too. 2026.12.09.02 named you on your pulls but said "couldn't tell" when someone else pulled, because the game doesn't send other players' hits to addons. Now, like the original Who Pulled, it takes the first damage report a group member shares through LibGroupCombatStats (optional; if you have it, Who pulled also shares your own damage numbers through it). Your own hits only count in the first moment of the fight, so your taunt on someone else's pull doesn't take the credit.

## 2026.12.09.02
- **Who pulled:** names one person. In trials it said "Group pull: 12 of 12 went into combat at the same moment" on every pull: it went by who the game first showed in combat, and the game puts the whole group into combat together. Now the first hit, miss, cast or debuff between a group member and an enemy decides, both ways (a taunt you throw, or an enemy hitting you). If the group is fighting and nothing like that came in within a second, it says "Pull: couldn't tell who".

## 2026.12.08.28
- **Leads:** Where to find the lead now covers Apocrypha and the Infinite Archive too (43 more leads; that page was missed).

## 2026.12.08.27
- **Leads:** Show types starts with groups, A to Z: Antique maps, Furniture, Lighting, Looks, Motifs, Mounts, Mythics, Pets and Treasure. Tick a group to see all its leads; groups and single types can be ticked together. Antique maps are found by their English names; in other languages they sit under Furniture.
- Tidy: the sort order switch is written more plainly (no change in what it does).

## 2026.12.08.26
- **Leads:** new column, Where to find the lead: where each lead drops, from the UESP wiki (English). Hover a row for the whole text. The window is wider to fit it.

## 2026.12.08.25
- **Leads:** Hide types is now Show types: tick the types you want to see; none ticked shows every type.

## 2026.12.08.24
- **Leads:** hover a lead that gives an item (a mythic, a furnishing, a motif chapter) and you see the game's own tooltip for that item, such as what the mythic does, with the lead's details under it.

## 2026.12.08.23
- **New: Leads** (World and game, starts turned off). A window with every antiquity lead: zone, codex entries still missing, times dug, type and when your leads run out. Show Can still find, Leads I hold, Never dug, Missing lore or All; one zone, the current zone or all; show only the types you pick; hide treasure, finished lore and one-time leads already dug; click a heading to sort. `/qol leads` and a key.

## 2026.12.08.22
- **Survey maps:** the red X in front of the spot line in the list is gone too.

## 2026.12.08.21
- **Survey maps:** no more red X by the node name under your crosshair (setting removed). The node counter still works.

## 2026.12.08.20
- **New: Survey maps** (World and game, starts turned off), moved here from Fury's Inventory Ledger: a small list on screen of every zone you hold survey reports or treasure maps for, with a where note (bag, bank, other characters), sorts and filters, and at a survey spot a big red X on its nodes, a node counter and an alert on your last report. /qol surveys and a key.
- README: the Credits part is gone; credits live on the addon page only.

## 2026.12.08.19
- **Credits live on the addon page only:** thanks to the addons that gave this one its ideas are no longer shown in the game: the Credits part at the end of the settings and the Thanks line at the end of Start here are gone. The Food box and the Mark today's pledges tip no longer name another addon or site either. Nothing else changes.

## 2026.12.08.18
- **Stickerbook queue:** The veteran list is back to "Dungeon quests not done (veteran)", per character. Veteran Conqueror achievements are shared by the whole account, so a new character showed nothing.

## 2026.12.08.17
- **Stickerbook queue:** Seven dungeon quests that the game files with no place, or under the wrong dungeon (Darkshade Caverns II, Oathsworn Pit, Bedlam Veil, Exiled Redoubt, Lep Seclusa, Black Gem Foundry, Naj-Caldeesh), are now matched by quest name, so finished ones are no longer ticked.

## 2026.12.08.16
- **Stickerbook queue:** finished dungeon quests name their place "Dungeon: Fungal Grotto I", so that label is now left out when matching, and "The" too. Base game dungeons in two parts now find their sets (the Set Collection files them as "Fungal Grotto", not "Fungal Grotto I").

## 2026.12.08.15
- New switch **Mark today's pledges** (Dungeon Finder A to Z box, starts turned off): "(daily)" after today's three Undaunted pledges in the dungeon lists, from a pledge calendar (order from UESP's Undaunted Pledges page), so no quest is needed. `/qol pledges` says today's and tomorrow's. The Stickerbook queue's "Today's pledges" lists use the same calendar instead of your quest journal.

## 2026.12.08.14
- **Stickerbook queue:** The veteran quest list is now "Not cleared on veteran (veteran)": it skips every dungeon whose veteran Conqueror achievement you have (English game text). `/qol stickerdebug` shows the veteran clear for each dungeon.

## 2026.12.08.13
- **Stickerbook queue:** "Dungeon quests not done" ticked every dungeon. It now also checks the place each finished quest names, which is the dungeon itself. New list "Dungeon quests not done (veteran)". `/qol stickerdebug` now lists your finished dungeon quests too.

## 2026.12.08.12
- **Stickerbook queue:** the drop-down now takes several lists at once (it stays open; click each list you want, click again to drop it). The veteran list is now monster helms only: "Missing monster helms (veteran)".

## 2026.12.08.11
- **New: Stickerbook queue** (Groups and dungeons, starts turned off). A drop-down beside the filter of the Dungeon Finder's dungeon list. Pick a list and the dungeons it covers get ticked: missing set pieces (normal), missing set pieces and monster helms (veteran), dungeon quests not done (normal), or today's pledges (normal or veteran). You press Join yourself. Read from the game's own Set Collection, finished quests and quest journal. `/qol stickerdebug` shows what it finds. Idea from Dungeon Queue 4 Stickerbook by tim99, votan and Antisenil.
- **New: Cloudrest bar swap** (Groups and dungeons, starts turned off). In Cloudrest, after your first bar swap while Voltaic Overload is on you, the swap is locked until it ends. Idea from Lock Weapon Swap by andy.s and Immortalized007.

## 2026.12.08.10
- **Bind when a vendor opens now binds while the merchant window is open,** not when you close it.

## 2026.12.08.09
- **Fix: Bind when a vendor opens didn't bind anything,** and other binds could wait forever. Binding waited until the game said you were done with every interaction, and on some characters the game kept reporting one long after the merchant closed. Binds now wait only for an open loot window, and the vendor check binds when you close the merchant.

## 2026.12.08.08
- **New: /qol binddebug.** Lists your bind switches and every set piece in your bag, with the reason it would or wouldn't be bound. To find out why a piece isn't bound.

## 2026.12.08.07
- **Credits reworded:** the credits in the settings, on the Start here page, in the README and on the ESOUI page now say why Quality of Life exists: the addons it took ideas from are great, but running many of them with settings spread over many places got out of hand. Every addon and author is still named. Nothing changes in the game.

## 2026.12.08.06
- **New: Bind when a vendor opens** (Bind for the Set Collection box, starts turned off). Each time you open a merchant, Quality of Life looks through your bag and binds the uncollected set pieces the button would bind, without asking. This catches pieces that were already in your bag. They are bound as you close the merchant.

## 2026.12.08.05
- **Fix: Bind when looted sometimes missed a piece.** A set piece that landed in the bag while a loot window was still open (opening a box, for example) could be refused by the game without a word. Binding now waits until the loot window is closed, checks that each bind took, and tries again up to 3 times. If it still can't, the chat says which piece. After Open all, the bag is checked once more, so a piece the loot event missed is still bound.

## 2026.12.08.04
- **Fix: Open all stopped after the first container.** Right after a container's loot window closes, the game can ignore the next use for a moment, so the run stopped and you had to press the button again. It now pauses a second after each container and tries again if one didn't open.

## 2026.12.08.03
- **Tidy, nothing changes in the game:** removed one leftover value in the Armory code that a code checker (luacheck) pointed out was set and never read.

## 2026.12.08.02
- **Guided setup on the addon page:** the ESOUI page and the README now have a "Guided setup: Start here" part near the top: what the Start here guide walks you through, and how to open it again. Nothing changes in the game.

## 2026.12.08.01
- **One window texture for all Fury addons:** the worn window texture now comes from LibFury, so this addon no longer carries its own 1 MB copy. Needs LibFury 2026.12.08.01; in Minion, update LibFury too.
- **Slash commands:** /furyqol is this addon's own command and always works. /qol still works as before, unless another addon already uses it; then that addon keeps it.
- **Tidy:** the retired Fury's Addons Menu is no longer looked for.

## 2026.12.07.04
- **Fix: "You can't use this collectible." when loading an Armory build.** The game won't let you use a collectible (such as putting your pet away) while you are still at the Armory. The build's look now goes back on as soon as you close the Armory.

## 2026.12.07.03
- **Fix: "You can't use this collectible." when a build saved with no pet was loaded while a pet was out.** Quality of Life asked the game to set pets back to "default", which pets don't have. It now puts the pet away the way the Collections window does.

## 2026.12.07.02
- **Armory style checks the random mount setting first.** A build saved with random favorite mounts now only turns that on when the game would take it, and says so in chat when it skips it.
- **Armory style names what the game refused:** if the game still says "You can't use this collectible." while a build's look goes back on, a chat line says what Quality of Life had just asked for, or that it came from the game's own Armory or another addon.

## 2026.12.07.01
- **New version numbers:** from now on the version is the build date plus the build of that day (year.month.day.build).
- **Fix: "You can't use this collectible." when loading an Armory build.** Putting back the build's saved look now asks the game first whether each collectible can be used, and quietly skips one it would refuse, instead of trying it and setting off the game's message. A chat line names the one it skipped.

## 1.0.59
- **Renamed:** "@names in the group window" is now "Group @names".

## 1.0.58
- **Renamed:** "Select all on the deconstruct screens" is now "Deconstruct select all".

## 1.0.57
- **Looting while sneaking works the way Bandits does it:** the game's own Auto Loot Stolen setting is turned on only while you are hidden and off the moment you are not. Unlike Bandits, it is also turned off at every login and logout and when you turn the switch off, so it can't stay stuck on.

## 1.0.56
- **Pets and companions away only on arrival:** your pet and companion are put away when you arrive in a trial, dungeon, arena or the Endless Archive. One you summon after that now stays out. (For 10 seconds after arriving, one the game brings out by itself while loading is still put away.)

## 1.0.55
- **Fix: Friends notification and Large group notification lines came back** when a chat addon such as pChat was on. pChat puts in its own chat line maker after login, which replaced ours. The line is now stopped before any chat addon formats it.

## 1.0.54
- **Research reminder** (new box in Upkeep): tells you when this character has an empty research slot and traits still to learn, at login and when a research finishes. Starts turned off.
- **Riding reminder** (new box in Upkeep): tells you when this character can take a riding lesson, at login and when the wait runs out. Quiet once riding is maxed. Starts turned off.
- Both show as a small pop-up with an OK button, or as a chat line if you untick "Show it on screen as a pop-up". Never during a fight. Fury's Character Tracker keeps its own alerts for all characters.

## 1.0.53
- **Auto fillet** (new switch in Open all and Fillet all): each fish is filleted as it lands in your bag, no button needed. It waits until you stop fishing and are out of combat. Starts turned off.
- **Looting while sneaking only when you are hidden:** the switch is now "Take stolen items while hidden" and checks that the game says you are hidden (or invisible), not just crouched.
- **Shorter names:** Combat log (was Combat log on autopilot), Travel to group leader (was Travel to leader notification).
- **Other addons:** the notes that named Bandits' switches now say: if any other addons have this turned on, turn it off there.

## 1.0.52
- **Ten new features, ideas from Bandits User Interface (Automation), our own code.** Each has its own box and starts turned off: Delete mail notification, Leave group notification, Large group notification, Travel to leader notification, Friends notification, Wayshrine confirmation, Locked item confirmation, Looting while sneaking, Close books, and Open all and Fillet all.
- **If you also use Bandits User Interface:** turn off its matching Automation switch for each one you turn on here, so only one of them does it. Each feature's page names the switch.
- **New keys:** Open all containers, Fillet all fish and Leave group (Controls > Keybindings > Fury's Quality of Life). **New commands:** /qol openall and /qol fillet.
- **Start here** has a new World and game step with the new switches.
- **Nobody's saved settings change.**

## 1.0.51
- **Fixed: Start here closed the main window.** The guide now opens in front of it and the main window stays open behind, as in the other Fury addons.

## 1.0.50
- **Opens in front:** a window you open, the Start here guide included, now comes up in front of every other Fury window that is already open, whichever addon it belongs to. Clicking a window brings it to the front too. Before, it could open behind another one.
- **Fixed in the Start here guides:** a long switch name with a (suggested) tag ran into the row under it. The row now grows to fit.
- **Needs LibFury 1.0.5 or newer.** In Minion, search for LibFury and update it.

## 1.0.49
- **Features in five groups:** Combat, Gear and bags, Groups and dungeons, Upkeep, World and game. The same groups show in the main window's menu (/qol), on the settings page and in the Start here guide, in place of one list of 20 A to Z.
- **Start here, friendlier and shorter:** five small steps in those groups in place of two long lists, a new "How to use it" step, and a last step that names every feature you have on (or says that nothing is on yet).
- **Every choice is yours:** no button turns on several things at once. Seven safe features carry a (suggested) tag in the guide; each still starts off until you click it.
- **Fixed: "Bind when looted" was one click away in the guide.** It binds gear without asking, and a bound item can't be traded or sold to other players again. The guide now points to the Bind button, which asks first. The switch is still in Quality of Life settings > Bind for the Set Collection.
- **Fixed: the guide's Stack tracker switch turned on the Crux row for every class.** It now turns on the row for the class of the character you are on.
- **Tidier settings:** small headings inside the long boxes (Combat log, Stack tracker, Both bars, Armory style), and about 80 hover tips lost their closing "Starts turned off." The intro says it once.
- **Needs LibFury 1.0.4 or newer.** In Minion, search for LibFury and update it.
- **Nobody's saved settings change.** Only where things sit and what they are called.

## 1.0.48
- **Start here is now a first-time guide:** the Start here button on the main window opens a short walkthrough, one step at a time, with every feature's main switch in it (the same switches as in the settings). On a new install it opens the first time you type /qol. Back, Next and Skip at the bottom. The Overview page is still the first entry in the main window.
- **/qol start** opens the guide. /qol still opens the main window.
- **Needs LibFury 1.0.3 or newer.** In Minion, search for LibFury and update it.
- **Nothing new to turn on.** No setting changed.

## 1.0.47
- **Start here button:** the main window now has a Start here button in its title bar, as in every Fury addon. It opens the Overview page, the guide at the top of the list on the left.
- **LibFury 1.0.2 or newer is needed.** In Minion, search for LibFury.
- **Nothing new to turn on.** No setting changed.

## 1.0.46
- **Heavy sack callout skips sacks looted in a fight:** a sack looted while you were in combat used to be called out when the fight ended, which in a dungeon could be 10 seconds or more after you looted it. Now a sack looted in a fight is not called out at all.
- **Nothing new to turn on.** No setting changed.

## 1.0.45
- **Auto charge checks after you stop changing a setting:** Changing the charge level or "Where to charge" now checks your weapons once, 3 seconds after your last change, so dragging the slider no longer charges mid-drag. The once-a-minute check from 1.0.44 is gone: Auto charge looks only when a setting changes, a charge is used, a fight ends, you change zones or you turn it on.
- **Nothing new to turn on.** No setting changed.

## 1.0.44
- **Auto charge is calmer:** changing the charge level or "Where to charge" no longer charges a weapon at once. In 1.0.43 it could charge while you were still dragging the slider. Instead, Auto charge looks at your weapons once a minute while it is on (besides after each fight, zone change and charge used), so a new setting takes effect within a minute. A weapon already at 0% is caught the same way. `/qol chargedebug` still charges right away.
- **Nothing new to turn on.** No setting changed.

## 1.0.43
- **Fixed: Auto charge didn't charge right after you changed a setting.** It only looked again when a weapon used a charge, a fight ended or you changed zones. A weapon already at 0% uses no charges, so after switching "Where to charge" to Everywhere (or changing the charge level) nothing happened until the next fight. Changing either setting now looks at your weapons right away.
- **Turning Auto charge on outside an instance** now says in chat when it is set to instances only.
- **New: `/qol chargedebug`** lists each weapon's charge, the filled soul gems in your bag, and why Auto charge did or didn't charge. If a weapon needs a charge, it charges it then.
- **Nothing new to turn on.** No setting changed.

## 1.0.42
- **New: Auto charge weapons.** When an enchanted weapon you have on, front bar or back bar, drops to 20% charge (you pick the number), it is charged with a filled soul gem from your bag. Out of combat only: it waits until the fight is over. "Where to charge" picks instances only or everywhere.
- **Crown soul gems first** (its own switch): Crown soul gems go before the ordinary ones. Off, they are used only when the ordinary ones are gone.
- **Out of soul gems warning** (its own switch): a short flash and a chat line when a weapon needs a charge and you have no filled soul gems, or when you arrive in an instance with none.
- **Credit:** the idea comes from Auto Recharge (and repair) by XanDDemoX and Baertram. Our code is written from scratch.
- **New settings start turned off.** Nothing else changed.

## 1.0.41
- **Shorter Who pulled lines:** it names at most three people. When more than three go into combat at the same moment, the line says "Group pull: 12 of 12 went into combat at the same moment." instead of naming everyone. Before, a whole-group start named all twelve in one long line.
- **Nothing new to turn on.** No setting changed.

## 1.0.40
- **LibFoodDrinkBuff is now required:** Food buff reminders know nearly every food and drink from the first bite through it, for everyone. In Minion, search for LibFoodDrinkBuff. It was optional before.
- **Shared helpers moved into a library:** the Fury Night look, tips, pop-ups and the other helpers every Fury addon shares used to be copied into each addon. They now come from one library, LibFury, so a fix there reaches every Fury addon at once. Nothing looks or works differently.
- **New required library:** LibFury. In Minion, search for LibFury and install it (Minion 3 does not install libraries for you). Without it, the game won't load this addon.
- **Nothing new to turn on.** No setting changed.

## 1.0.39
- **Quickslot matches the ultimates:** its count is now the same size and in the same corner as the ultimate cost, so it no longer crowds the cooldown timer. While it cools down, it is shaded from the top and brightens from the bottom up, like the ultimates. The countdown stays in the middle.
- **A flash when ready:** both ultimates and the quickslot flash for a second when they fill up and are ready to use.
- **Nothing new to turn on.** No setting changed.

## 1.0.38
- **Ultimates fill up like the game's own:** on Both bars, each ultimate is shaded from the top and brightens from the bottom up as your points near its cost. A thin bright line marks how far it has filled. When you can cast it, it is fully bright and gets its thick ready frame, as before. Each ultimate fills against its own cost.
- **No more dark strip under the cost:** the strip made the bottom of the icon look shaded even at full points. The cost keeps its thick dark outline, so it still reads over bright art.
- **Nothing new to turn on.** No setting changed.

## 1.0.37
- **Lighter action bar:** with the game's own bar hidden, the once-a-second check now switches off only the parts of the game's bar it found the first time, instead of searching all of them again. The quickslot count is read once per refresh instead of twice.
- **Nothing new to turn on.** No setting changed.

## 1.0.36
- **Fixed: the Lock worn gear buttons broke the Equipped screen.** With "Buttons on the inventory screen" on, the stats panel on the right of the inventory didn't show, and lock icons from other addons (like FCO ItemSaver) stuck to the gear slots, even empty ones. The buttons were made part of the game's own character window. They now sit on a small window of their own, in the same spot under your weapons, so the game's window is left as it was.
- **Nothing new to turn on.** No setting changed.

## 1.0.35
- **Fixed: ultimate numbers ran off the icon on Both bars.** With "Points and cost" on, "480/129" was wider than the ultimate's slot. Your points are the same on both bars, so they now show once, to the right of the two ultimates, and each ultimate shows only its own cost ("129") on a dark strip at the bottom of its icon, where it reads over bright art.
- **Ready shows without colors:** a ready ultimate gets a frame twice as thick, besides turning green. The colors on the cost stay as an extra hint.
- **Your bar stays where you put it:** it is a little wider on the right for the points, and its left edge doesn't move.
- **Nothing new to turn on.** No setting changed.

## 1.0.34
- **New switch: "Also bind group loot you could still trade"** (Bind for the Set Collection). Dungeon and trial drops bind when you pick them up, but for 2 hours you can still trade them to the group, and the game only puts them in your Set Collection after that. Bind for the Set Collection left them alone, so a new piece from a dungeon didn't go into your sticker book. With this switch on, the button and "Bind when looted" bind them right away. Group mates can't ask you for them after that.
- **New setting starts turned off.** Nothing else changed.

## 1.0.33
- **Fixed: the heavy sack callout didn't come after you looted the sack.** 1.0.32 gave up too soon: searching a sack takes a moment, and the loot came in after it had stopped listening. Now it keeps listening until your crosshair lands on something else.
- **/qol sackdebug** prints each step of the heavy sack callout in chat, to help track down a sack that isn't called out. Type it again to stop.
- **Nothing new to turn on.** No setting changed.

## 1.0.32
- **Heavy sack callout waits until you loot the sack:** it used to open the group chat box the moment your crosshair touched a Heavy Sack, so while you were still running up to it, your movement keys went into the chat box. Now nothing happens until you actually loot the sack. Then the box opens with "Heavy sack here" for you to send with Enter. Works with auto loot on or off.
- **Nothing new to turn on.** No setting changed.

## 1.0.31
- **Crisper text on light buttons:** the light violet buttons (Yes, Start, Send and the like) drew their dark text with a shadow under it, which made it look blurry. Their text now has no shadow, so it reads sharp. Dark buttons are unchanged.
- **Nothing new to turn on.** No setting changed.

## 1.0.30
- **Fixed:** an error when you hovered over a text box that has a hover tip.
- **Nothing new to turn on.** No setting changed.

## 1.0.29
- **Listens only where it is needed:** Select all listens to the crafting animations only while a deconstruct screen with its buttons is open, and stops the moment you leave it (it no longer listens for leaving a station at all). The Select all key now always uses the screen you are on.
- **Fishing:** the fishing helpers look at your crosshair only out of combat.
- **Nothing new to turn on.** No setting changed. Thanks to Baertram for pointing to the ESOUI best practices.

## 1.0.28
- **Off means off:** the Select all and Select none buttons and the Lock worn gear buttons are now made the first time you turn them on, not at every login, and Select all listens to the crafting station only while it is on. With Crux on skills off, there is no crux check at login. Thanks to M0R for pointing it out.
- **Nothing new to turn on.** No setting changed.

## 1.0.27
- **@names start turned off again:** on a new install, "@names in the group window", "@names in the leaderboards" and "@names in the Emperor list" start turned off, like every other switch. They change the game's own menus, so they are yours to turn on. If you already have them on (or off), your choice stays.

## 1.0.26
- **Taller window:** drag the top or bottom edge of the main window to make it taller, so more shows without scrolling. It remembers the height. The width stays, as the pages are laid out for it.
- **Nothing new to turn on.** No setting changed. Until you drag a window, it opens at its old size.

## 1.0.25
- **Search boxes:** the text you type and the grey hint in every text box use the header font too.
- **Nothing new to turn on.** No setting changed.

## 1.0.24
- **Prose Antique everywhere:** lists, tables, numbers and every other text the addon draws now use the header font too, at the same sizes as before.
- **Nothing new to turn on.** No setting changed.

## 1.0.23
- **A worn, in-game look, same colors:** the windows now use the game's own controls (check box, slider, dropdown list) in the Fury Night colors, on a worn backdrop that fades out at the window's edges in place of a frame line.
- **One font:** all text in the windows uses the header font (Prose Antique).
- **Softer buttons:** buttons have a faint outline that brightens under the mouse.
- **Nothing new to turn on.** No setting changed.

## 1.0.22
- **One main window:** Start here and the settings are now one window (/qol, the Start here key, Command Center or the Fury sidebar). The features are listed A to Z on the left, each marked On or Off in words, with an Overview first. Click one: what it does comes first on the right, and its settings right under it, so you read about a feature and turn it on in the same place. A search box above the list finds a feature by any word in its text, settings or tips. Each setting keeps its hover tip.
- **The game's settings page stays:** the gear at the top right of the window (or /qol settings) opens the same settings in Settings > Addons > Fury's Quality of Life. Both change the same settings, so a change in one shows in the other. The boxes there now say on or off beside their name too.
- **Title bar version:** it showed v1.0.18 since 1.0.19; it now shows the real version.
- The Start here key is now called "Open/close Quality of Life".

## 1.0.20
- **@names are the default:** on a new install, "@names in the group window", "@names in the leaderboards" and "@names in the Emperor list" now start turned on. If you already set them, your choice stays.

## 1.0.19
- **One look for the big alerts:** the fishing, queue, no-food, repair-kit and who-pulled alerts are now drawn the same way in every Fury addon: slightly smaller text, a softer violet wash, a short colored line under the text (yellow for the no-food warning, red for out of repair kits, green for a rare fish) and a quick fade out in place of a hard cut.
- **Unlocked pieces say so:** while "Move the stack tracker", "Move the action bar" or "Move the LOG marker" is on, that piece gets a violet frame and "Unlocked: drag to move" above it.

## 1.0.18
- **Heavy sack callout:** it called out the same sack again every time you looked back at it. Each sack is now called out once: the spot is remembered until your next loading screen, so looking away, stepping around it or coming back later stays quiet. Two sacks closer than about 16 meters to each other count as one.

## 1.0.17
A new look, same colors. Nothing new to turn on.
- **Its own icon:** a heart with a spark, in the title bar and on the settings page.
- **Buttons** (Select all, Select none, Lock worn gear, Unlock worn gear) are flat Fury Night buttons that light up under the mouse.
- **Hover tips** are drawn in the addon's own colors, in place of the game's tooltip.
- **Confirm pop-ups** are drawn in Fury Night colors: Enter confirms, Esc cancels.
- **Windows fade in** when they open (0.12 seconds).
- **Settings:** the boxes are sorted A to Z, with Credits last, and the page title matches the windows.

## 1.0.16
- **No food warning:** it now comes back every 3 minutes while you still have no food buff, until you eat or leave the place. New slider "Warn again every this many minutes" (Quality of Life settings > Food): 1 to 15, or 0 to warn only once. Never in a fight or while dead: it waits until the fight is over.
- **Food:** /qol fooddebug shows Crown foods by a readable name ("Crown Food: Health, Stamina and Magicka, Meal") instead of the game's internal "_CRWN Food: HSM, Meal". The same goes for the Auto eat chat lines.

## 1.0.15
- **Pets and companions away:** only the pet and companion you had out when you arrived come back when you leave; one you dismissed yourself stays away. The companion is now really dismissed even when the game has only hidden it (in a full group), so it can't pop back out when someone goes link dead.

## 1.0.14
- **Pets and companions away:** the pet and companion it put away now always come back out when you leave (the separate "Bring them back when you leave" switch is gone; it is part of each switch now).

## 1.0.13
- **Pets and companions away:** fixed the wording: the game does NOT keep companions out of trials (they pop out when someone goes link dead and taunt or hit the wrong thing). The companion is now also put away when it comes out during a fight: one try at once, then again as soon as the fight ends. Only your own companion: addons can't touch other players'.

## 1.0.12
- **New: Pets and companions away** (Quality of Life settings > Pets and companions away). Your vanity pet and your companion (each its own switch) are put away in trials, and in group dungeons, arenas and the Endless Archive if you tick them. "Bring them back when you leave" takes them out again afterwards. Never in combat. Each starts turned off.

## 1.0.11
- **Auto repair:** new switch "Gear in your bag too": damaged gear in your backpack is repaired with ordinary repair kits as well (a Crown Repair Kit only repairs what you have on). Starts turned off.
- **Auto repair:** new switch "Repair at merchants": when you talk to a merchant who repairs, everything you have on and in your bag is repaired for gold, and a chat line says what it cost. Works on its own. Starts turned off.

## 1.0.10
Same features, less work for your game. Nothing new to turn on.
- **Chat box:** The chat box never opens in the middle of a fight any more. With "Put it in the group chat box" on, the who-pulled line is now offered when the fight is over, and the heavy sack and chest callouts wait until you are out of combat. Before, the box could open at the pull and swallow your key presses.
- **Both bars:** Does far less work while you play. It only redraws a slot when its icon, timer, number or color changes, a timer's text is only written when the figure on it changes, and with "Hide the game's action bar" on it no longer walks through every button of the game's bar ten times a second.
- **Stacks:** The stack tracker only redraws a row when something on it changes, so a row that just sits there costs nothing.
- **Crux:** The crux number on a skill is only touched when the count changes.
- **Fishing:** The bait count is only read while you are at a fishing hole. Before, it was read ten times a second all day with the bite alert or the bag warning on.
- **Who pulled:** Checks who is in combat without building a new list each time.

## 1.0.9
- **Food:** Auto eat never treats an experience drink as food. Psijic, Aetherial and Mythic Aetherial Ambrosia are no longer learned as a food, their experience buff is not counted as your food buff, and Auto eat never drinks them. It also only learns a food from really eating it: selling, banking or mailing food no longer counts. Anything an earlier version learned from an experience drink is forgotten. /qol fooddebug now lists experience drinks and buffs it leaves alone.

## 1.0.8
- **Food:** Auto eat now finds foods whose buff has a different number from the item, such as Lava Foot Soup-and-Saltrice: it also matches the food by its name and by what its buff does, and falls back to the food this character ate last. /qol fooddebug says how the food was matched.

## 1.0.7
- **Food:** Auto eat now finds the food in your bag that gives the buff you have, the way Wizard's Wardrobe does, so there is no need to eat by hand once first. New command /qol fooddebug lists your food buff and what each food in your bag gives.

## 1.0.6
- **New: Food** (Quality of Life settings > Food). "Auto eat" eats the same food again before its buff runs out (5 minutes left unless you change it, 1 to 30), outside combat only, in instances (group dungeons, trials, arenas, the Endless Archive, battlegrounds) or everywhere. "No food warning" flashes "No food buff!" for a second with a sound, plus a chat line, when you arrive in an instance without a food or drink buff. Uses LibFoodDrinkBuff (optional) to know every food. Each starts turned off.
- **New: Auto repair** (Quality of Life settings > Auto repair). Repairs the gear you have on with repair kits when a piece drops to 25% (1 to 99), outside combat, in instances or everywhere. "Crown Repair Kits first" uses a Crown Repair Kit (repairs everything at once) before the ordinary kits. "Out of kits warning" flashes "Out of repair kits!" plus a chat line when you have none. Each starts turned off.
- **Credits:** Wizard's Wardrobe by STUDLETON, ownedbynico and JN_Slevin, whose food and repair options gave the idea.

## 1.0.5
- **Armory style:** a build saved with "Skill styles too" shows a skill style icon among its saved-look icons on the armory screen; hover it for the styles it keeps.

## 1.0.4
- **Armory style:** new switch "Skill styles too": saving a build also saves the skill style (or no style) on each skill slotted on both bars, and loading the build puts them back. Starts turned off.
- **Armory style:** "Current build" no longer says UNK just because the build has a scribed skill, or because your two rings are swapped.
- **Armory style:** new command /qol armorycheck lists, for each build, whether it matches what you have on and, if not, the first thing that differs.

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
