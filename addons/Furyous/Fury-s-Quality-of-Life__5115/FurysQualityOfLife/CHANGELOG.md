# Fury's Quality of Life changelog

## 2027.01.02.02
- UI tweaks, "Slimmer rows": in the Deconstruct and Improve lists a group heading from another addon could lie over the first item under it, so a click on that item hit the heading. The heading now gets the slim height too.

## 2027.01.02.01
- Settings: a feature with no switch of its own, such as Crafting order, Housefly, Link my gear or Pledges, no longer says "Off" beside its name. It says nothing there.

## 2027.01.01.25
- Crafting order: one page instead of two tabs. Pending orders are on top, and completed orders are under a divider. The View drop-down is gone, because you always see both.
- Crafting order: the New order button opens a pop-up to paste the order into. After Add it closes, and the new order is selected in the list.
- Crafting order: drag the window's edges or corners to resize it. It keeps its size.
- Crafting order: a new Start here button explains it all in eight short steps, from the order form on Discord to the mail with C.O.D.
- There are new files: restart the game once, /reloadui is not enough.

## 2027.01.01.24
- Crafting order: when you already picked how to mail a finished order, "Order ready" no longer comes up over the mail and asks again.
- Crafting order: its pop-ups sit in the left third of the screen, clear of the game's own questions in the middle.
- Size: no change.

## 2027.01.01.23
- Crafting order: the pieces are now made without Lazy Set Crafter and its window. You need LibLazyCrafting (in Minion, search for LibLazyCrafting).
- Crafting order: a small panel says which station to go to next, how many pieces are left and which materials are missing. Glyphs are made last and go on the pieces by themselves. Your orders are still there after a reload.
- Crafting order: before a station makes anything, a pop-up lists the pieces and asks. You can turn that off in the settings, under Crafting order.
- Crafting order: click an accepted order and it shows buttons for what you can do with it right now: craft, stop, mail, mark done, remove. Right-click still works.
- Crafting order: when everything is in your backpack, "Order ready" offers to mail it. Mailing without C.O.D. asks first when the order has a tip.
- Crafting order: the New order tab lists the materials and how many you have.
- Orders you accepted before this version stay in Lazy Set Crafter's queue. You can still mail them from here.
- There are new files: restart the game once, /reloadui is not enough.
- Size: five new files and about 75 texts in each language. At login it reads your saved orders; stations are only watched while an order is open.

## 2027.01.01.22
- UI tweaks, "Shorter top": on the Send mail page the bag's search box sat on the line under the mail window's top bar. It now sits one row lower, left of the filter icons.

## 2027.01.01.21
- UI tweaks, "Taller lists": on the Send mail page the bag list sat too high, with its filter icons across the mail window's top bar. It now starts under that bar.

## 2027.01.01.20
- Tidied up the code: one needless check is gone. Nothing you see or do changes.
- Size: no change.

## 2027.01.01.19
- UI tweaks, "Taller Add-Ons list": the text boxes in the Add-Ons window (search, pack name) get a thin light edge. On the dark back they were hard to see.

## 2027.01.01.18
- Werewolf: all four names start with Werewolf, so they stand together in the list.
- Size: no change.

## 2027.01.01.17
- Werewolf: holding the key for Pounce and holding it to turn back into a human are two switches now, so the box has four. If the old one was on, both are on.
- Werewolf: you set how many seconds after your last hit the feeding prompt comes back (1 to 10, 2 at first).
- Werewolf: Carnage and Rampage are never held, also checked by what the key does at that moment.
- Size: about 20 lines and 4 texts in each language.

## 2027.01.01.16
- New: Werewolf, under "Do it for me". Three switches that only work while you are a werewolf: hold the key to confirm Pounce and turning back into a human, hide the feeding prompt in a fight, and Feeding Frenzy first when several synergies are on offer.
- There is a new file: restart the game once, /reloadui is not enough.
- Size: about 155 lines and 9 texts in each language. Nothing runs until a switch is on and you are in wolf form.

## 2027.01.01.15
- Housefly: the recording of the Rough Crate Lid's moves is out again, and the lid is placed at its right height from the start.
- Size: about 15 lines fewer.

## 2027.01.01.14
- Housefly: the height the game gives for a Rough Crate Lid is checked before it is used, so a wrong one can't send the lid deep under the floor.
- Housefly: the last moves of the lid are kept in the saved file, to find out what went wrong if it still isn't under you.
- Size: about 20 lines.

## 2027.01.01.13
- Housefly, new: it also rides the Rough Crate Lid, 100 gold from the furnishing vendors and small enough for any home. In your own house it works straight from your bags. It is small, so it is sent a little ahead of you as you walk.
- Housefly: in a small home a smaller ride from your bags comes before Rough Planks, Wide.
- Housefly: with nothing to ride it now says what to buy and where.
- Size: about 40 lines.

## 2027.01.01.12
- Housefly, fixed: if you left the house while flying and came back, the Revolving Celestiodrome could follow you without holding you up. Housefly now gives the house three seconds to load, then takes the piece you left behind out and places it anew at its old spot. In other people's houses, and for carpets, planks and a linked Celestiodrome, the piece is moved back after the same three seconds.
- Housefly, fixed: leaving the house right after you stop no longer makes it forget where the piece belongs.
- Size: a few lines.

## 2027.01.01.11
- Start here, last step: it names the eight kinds of help of the main window, and says each feature has its own row there. It still named six older groups.
- Size: a few lines.

## 2027.01.01.10
- Chat times and copy: the button that brings over the settings of your chat addon shows only while a chat addon is on that it can read. What it does is the same.
- Clearer words in the notice that another addon changes the same windows as your UI tweaks.
- Size: one look through the addon list while the settings are built.

## 2027.01.01.09
- README: the credits list is complete. Nothing changes in the game.
- Size: no code.

## 2027.01.01.08
- Fixed: with the UI tweak "Menus don't stop what you are doing" on, the mail window stayed empty or showed mails you could not open, take from or delete. The switch no longer gets in the way of the mailbox.

## 2027.01.01.07
- **Restart the game once after this update** (a reload of the UI is not enough): the addon has new files, and the game only finds new files at a start.
- Tidied up the code: long files and functions are split by job. Nothing you see or do changes.

## 2027.01.01.06
- UI tweaks: when another addon changes the same windows as a UI tweak, a line in chat and on screen can say so once at login.

## 2027.01.01.05
- UI tweaks, "Taller lists": the game's armory station window reaches from top to bottom like its background, and the campaign drop-down goes up with its window.

## 2027.01.01.04
- Chat times and copy: after a login or /reloadui each chat box gets its old lines in one go again. In .03 they came a few per frame and every box scrolled through them. They are still made ready over several frames, so the freeze stays away.

## 2027.01.01.03
- Chat times and copy: the old chat lines come back a few per frame after a login or /reloadui. All at once froze the game for about a second (measured). New lines still land after the old ones.
- UI tweaks, "Dark backs": the dark back of the right-hand window (bag, merchant, transmute, scribing) reaches 40 further left, over the lighter band at its edge.

## 2027.01.01.02
- UI tweaks, "Slimmer rows": with the switch off, rows that another addon adds to the bag lists have their own height again.
- UI tweaks: leaving a crafting station shows only the background parts that were hidden for it.
- Chat: an address that starts with "www." and has no "https://" in front is now a link you can click.
- Small clean-up inside, nothing else to see.

## 2027.01.01.01
- Copy chat: Find marks the word you searched for. It marked a spot further along when lines before it held accented letters or other special signs.

## 2026.12.31.62
- UI tweaks, "Taller Add-Ons list": the dark sheet under the window is as wide as the window.

## 2026.12.31.61
- UI tweaks, "Taller Add-Ons list": a dark sheet under the window, so the chat no longer shows through it, and a little more room under the bottom buttons.

## 2026.12.31.60
- UI tweaks, "Taller lists": windows that other addons build on the game's own right-hand window frame now grow too, so their list no longer sits small in a tall background.

## 2026.12.31.59
- UI tweaks: the hidden background behind another addon's own station window now also works at the enchanting table, and follows that addon's button that switches back to the game's window.

## 2026.12.31.58
- Fixed a Lua error when the Add-Ons window opened with "Taller Add-Ons list" on.

## 2026.12.31.57
- UI tweaks: at a crafting station where another addon shows its own smaller window, the game's tall window background is hidden too, with Taller lists or Dark backs on.

## 2026.12.31.56
- UI tweaks, "Taller Add-Ons list": the window now uses the whole height of the screen, with its buttons at the bottom, lies on top of the chat, and its background reaches behind the buttons.
- UI tweaks, "Dark backs": at a crafting station where another addon shows its own smaller window, the big dark background no longer stands behind it.
- Move my windows: the game's loot window (Take All) has a box too. Drag it where you want the window to open; right-click puts it back where the game has it.
- UI tweaks, "Loot window fits the loot": the window opens at once, without sliding in.

## 2026.12.31.55
- UI tweaks: new switch "Loot window fits the loot". The game's loot window is as high as what is in it, up to ten rows, in place of always five, and each row shows what its items sell for. Off at first. A reload of the UI is enough.

## 2026.12.31.54
- UI tweaks: new switch "Taller Add-Ons list". The Add-Ons list in the Esc menu starts near the top of the screen and shows more addons at once. Off at first. A reload of the UI is enough.
- UI tweaks, Quick menus: fixed. It made the game's screen parts, which the game hides at once, take the set time to hide, so a window opened from the world (a crafting station, a bank) came one step late and other addons that looked for it right away could miss it. Times are now only ever made shorter.

## 2026.12.31.53
- Run Scorecard: the group is checked again at the start of every fight, so someone the card missed when they joined is counted in "Sharing damage" and listed as "not sharing". A reload of the UI is enough.

## 2026.12.31.52
- UI tweaks: new switch "Menus don't stop what you are doing". Opening a menu no longer stops fishing, gathering or a siege weapon. Off at first. A reload of the UI is enough.

## 2026.12.31.51
- UI tweaks, Dark backs: the dark back of the bag, bank and store windows also covers the line with the free space and the gold below the list. A reload of the UI is enough.

## 2026.12.31.50
- UI tweaks: new switch "No camera turn in menus". The camera stays where it is when you open the bag, the skills or the journal; it still turns while you preview an item on your character. Off at first. A reload of the UI is enough.

## 2026.12.31.49
- UI tweaks, Dark backs: fixed the error "Too many anchors processed" when the switch was turned on.
- UI tweaks, Short numbers under the bag: works beside addons that write the space line themselves (the line kept its sentence); a count such an addon adds behind the numbers stays. A reload of the UI is enough.

## 2026.12.31.48
- UI tweaks, Dark backs: a Darkness slider (0 to 100, 100 = solid black) sets how dark the backs are, and the list windows (bag, bank, store, crafting and the like) get a dark back too, so chat and other windows no longer show through them. A reload of the UI is enough.

## 2026.12.31.47
- UI tweaks: new switch "Short numbers under the bag". The space line under the bag and the banks shows as an icon with two numbers, like 150 / 210, red when full. At a fence the haggling bonus shows as a plain percent, like +10%. Off at first. A reload of the UI is enough.

## 2026.12.31.46
- UI tweaks, Compass turns red in combat: the compass also gets a soft red glow around it during a fight, the same glow as the outline of the role boxes. Needs LibFury 2026.12.31.07 or newer. A reload of the UI is enough.

## 2026.12.31.45
- UI tweaks: new switch "Dark backs". Tooltips, pop-up boxes and the frame rate and latency meter get a near-black back, so that what lies under them does not show through. Starts off.
- A reload of the UI is enough.

## 2026.12.31.44
- UI tweaks: new switch "Compass turns red in combat". The frame of the compass is red while you are in combat. Starts off.
- UI tweaks, bank, house storage and guild bank: when another addon takes the search box out of its row, the NAME and VALUE headings no longer slide up under the filter row, and the search box sits level with the window's title. Works while Taller lists, Slimmer rows or Shorter top is on.
- This build has a new file: restart the game once, a reload of the UI is not enough.

## 2026.12.31.43
- UI tweaks, Taller lists: the bag's kind of window did not start higher beside the top menu on a wide screen. The check now measures that window against the menu's buttons.
- UI tweaks, Shorter top in the bag: the quickslot, currency and quest item tabs move up like the bag, and the quickslot search box sits level with the title.
- A reload of the UI is enough.

## 2026.12.31.42
- UI tweaks, Slimmer rows: on low rows the price with its coin is as small as the item's name, and the stack count on the icon is smaller too. The same in the bank, store, quickslot and crafting lists.
- A reload of the UI is enough.

## 2026.12.31.41
- Destroy event writs in the key bar, and its key, now show a pop-up that lists the writs and asks first. Only the listed writs are destroyed. /fqol destroywrits and the button in the settings still do not ask.
- UI tweaks, Taller lists: on a wide screen, where the game's top menu does not reach the windows at the sides, those windows start higher.
- UI tweaks, Slimmer rows: group headings that another addon adds to the bag lists get lower with the rows.
- This build has a new file: restart the game once, a reload of the UI is not enough.

## 2026.12.31.40
- UI tweaks, Shorter top in the bag: the search box on the title row sits higher, level with the word ITEMS and clear of the line under it.
- A reload of the UI is enough.

## 2026.12.31.39
- Open all, Fillet all and Destroy event writs moved from the buttons beside the bag into the key bar at the bottom of the inventory screen. Each shows only while there is something for it to do. A click runs it as before.
- New key you can set in Controls: Destroy event writs. The key asks before it destroys.
- Lock worn gear and Unlock worn gear now sit side by side, centered under the worn gear and stats.
- A reload of the UI is enough.

## 2026.12.31.38
- UI tweaks, Shorter top in the bag: a search box that another addon has put on the title row now stays on that row, on the left and level with ITEMS, instead of going beside the filter icons.
- A reload of the UI is enough.

## 2026.12.31.37
- Chat times and copy: a list for testing is no longer saved.
- Size: 3 lines less.

## 2026.12.31.36
- UI tweaks, Shorter top in the bag: the title row (ITEMS and its tabs) is now smaller, and a search box that another addon has put on that row moves down beside the filter icons.
- A reload of the UI is enough.

## 2026.12.31.35
- UI tweaks: new switch "Smaller key bar". The bar with the keys at the bottom of the screen is about half as high and its text is smaller. Starts off. Taller lists uses the room this frees.
- A reload of the UI is enough.

## 2026.12.31.34
- UI tweaks, Taller lists: now also the skills, quest journal, character (with Advanced Stats), collections, achievements, lore library, mail, friends, guild, group, Alliance War, help and guild store windows. Windows with nothing that can grow (send mail, trade and a few more) only move up with the rest.
- UI tweaks, Taller lists: uses more of the screen. Where the game's top menu is not on screen (bank, store, crafting) the windows start near the top of the screen; with the top menu they start right under it. The bottom ends closer to the key bar.
- A window that another addon has already moved is left alone.
- A reload of the UI is enough.

## 2026.12.31.33
- Chat times and copy: new switch "Travel in the menu of a name". Right-click a name in the chat to travel to a player of your group, your friends or your guilds who is online.
- Chat times and copy: new switch "Show when new lines come below". While you are scrolled up, a small sign at the bottom of the main chat says so; a click takes you down.
- Both are off at first; on if the chat settings you brought over said so.
- Size: about 140 lines, nothing runs while the switches are off.

## 2026.12.31.32
- UI tweaks: new switch "Shorter top in the bag". The row with ITEMS and the bag's tabs moves to just above the window and the list starts higher. Starts off. A reload of the UI is enough.
- UI tweaks: the row height slider of Slimmer rows now goes down to 28 (was 36).

## 2026.12.31.31
- Chat times and copy: new switch "Same chat on all characters". The chat's spot, size, tabs, channels and colors are the same on every character of an account. Off at first; on if the chat settings you brought over said so.
- Size: about 130 lines. It works once at login and once as you leave the world.

## 2026.12.31.30
- Chat windows: dragging the first chat tab moves the whole chat again. The other tabs drag off as before.
- Removing a chat tab that stands on its own no longer leaves a gap in the row of tabs.
- Size: 2 lines less.

## 2026.12.31.29
- Chat times and copy: new switch "The chat never hides by itself". The main chat and your chat windows stay open in the Esc menu, in Settings and on the other screens where the game tucks the chat away. Off at first; on if the chat settings you brought over said so.
- Size: about 20 lines, nothing runs while the switch is off.

## 2026.12.31.28
- UI tweaks: turning on Slimmer rows no longer gives an error when the quickslot window had not been opened yet. A reload of the UI is enough.

## 2026.12.31.27
- Chat times and copy: with Background darkness above 0 the main chat's black starts under the tabs and ends at the window's edge. It reached behind the tabs when no other addon had changed the chat window.
- Size: 4 lines.

## 2026.12.31.26
- UI tweaks: new box "Lists fully open". Quests and rumors, and skill lines (companions too), show every heading open at once. Two switches, both start off.
- New file UiTweaksTrees.lua: restart the game once.
- Size: about 45 lines. Nothing runs while the switches are off.

## 2026.12.31.25
- Chat times and copy: a copy window with all your saved chat as text. Pick the account, channels, zone languages and guilds, search it, turn the pages, copy.
- "Copy this chat tab" opens it with that tab's channels. It is also a button in the settings.
- The notes taken while a chat tab is dragged are gone again.
- A yellow circle with an exclamation mark stands in front of your words when they light up in chat (can be turned off).
- New files ChatCopy.lua and Art/NameMark.dds: restart the game once.
- Size: about 460 lines. The window is made when you open it the first time, and its texts are let go when you close it.

## 2026.12.31.24
- New group of settings, UI tweaks. Everything in it starts off.
- Taller lists: the bag, bank, store, fence, stable and crafting windows reach from under the top menu down to the key bar.
- Slimmer rows: item rows in those lists get lower, with a slider for the height.
- Item icons keep their size while the mouse is on a row.
- Quick menus: menus open and close almost at once, with a slider for the time.
- New files UiTweaksLists.lua, UiTweaksMenus.lua, SettingsUiTweaks.lua: restart the game once.
- Size: about 230 lines. Nothing runs while the switches are off.

## 2026.12.31.23
- Chat times and copy: web addresses in chat can be clicked; the game asks before it opens the browser.
- Words you pick, such as your name, light up in what others write, in a color of yours and with a sound if you like. A sound for tells.
- Repeated zone messages show once every 3 minutes. Each tab can remember the channel you talk in.
- All of this takes over what you had set in your other chat addon, if you brought its settings over.
- New file ChatWords.lua: restart the game once.
- Size: about 250 lines. The word search runs once per chat line, and only when you have picked words.

## 2026.12.31.22
- For now a few notes are saved when you drag a chat tab, to find the cause if the main chat still moves along.
- A reload of the UI is enough.
- Size: 60 short lines in the saved file at most, new at each login. They go again in a later build.

## 2026.12.31.21
- Fixed: dragging a tab off the main chat moved the whole chat instead. The chat now stays where it is, and the tab comes off.
- The notes about the chat's background at login are gone again, also from the saved file.
- A reload of the UI is enough.
- Size: nothing runs unless you hold a tab with the mouse.

## 2026.12.31.20
- Main chat's background at login, another try: once the chat is on the screen it gets what the mouse gives it when it passes over.
- For now the first half minute of that background is noted in the saved file, to find the cause if it still starts clear.
- A reload of the UI is enough.
- Size: a few lines that run in the first 30 seconds, only while the feature is on. The notes go again in a later build.

## 2026.12.31.19
- Fixed: with Background darkness above 0 and the game's own chat look, the dark background was smaller than the main chat window.
- A reload of the UI is enough.
- Size: a few lines.

## 2026.12.31.18
- Fixed: Background darkness at 100 was not solid black, the game's Minimum Transparency thinned it out while the chat rested. Above 0 the background now stays exactly as dark as the slider says, in the main chat and in the windows that match it.
- A note at the button that brings over your chat settings says that it changes the game's own channel colors.
- A reload of the UI is enough.
- Size: a few lines and one text.

## 2026.12.31.17
- **Coming from another chat addon: its channel colors now go into the game's own channel colors,** once for each character, and the game's colors are used from then on. The switch for its colors is gone. The game has one color a channel, so a name has the same color as its words.
- The colors of non-player characters can be picked in the chat settings too.
- A reload of the UI is enough.
- Size: a little smaller, one setting less.

## 2026.12.31.16
- Fixed: with Chat times and copy on, the main chat could still start out with a clear background after a login. It was asked to wait before fading while it was still clear, so it waited clear until the mouse touched it.
- Coming from .15 a reload of the UI is enough.
- Size: a few lines.

## 2026.12.31.15
- **New in Chat windows: drag a tab off the main chat and it becomes a window.** An outline shows where it will be. The tab leaves the main chat and keeps its channels. Drag the window's tab onto the main chat until that lights up to put it back, or right-click it > Put back in the main chat.
- As many windows as you have tabs, less the one the main chat keeps. It was three.
- Renaming a tab in the game's menu renames its window too.
- New files: restart the game, a reload of the UI is not enough.
- Size: one new file for the dragging, and one with the background code, moved from another file. The mouse is looked at only while a tab is held.

## 2026.12.31.14
- Fixed: Chat times and copy lost the start of long messages in the chat.
- Fixed: chat windows and the main chat now show the same lines, all with times. With Chat times and copy on they share one history.
- Chat log: system lines are saved without the time in front, which they had twice.
- **New in Chat times and copy: how a line looks.** Player names, brackets, guild numbers, short lines and the colors of your other chat addon. What you brought over from it is used.
- **New in Chat times and copy: Background darkness** for the main chat, up to solid black, and a switch that keeps the background from fading.
- **The game's own chat settings are here too:** text size, minimum transparency and a color for each channel.
- All chat features have a group of their own in the main window, Chat.
- New files: restart the game, a reload of the UI is not enough.
- Size: two new files with how a line and the main chat look, and one with the chat settings, moved from another file. Nothing runs while the feature is off.

## 2026.12.31.13
- Fixed: with Chat times and copy on, the main chat rested with no background at all after a login. It now rests as dark as the game's own Minimum Transparency setting says.
- A reload of the UI is enough.
- Size: a few lines.

## 2026.12.31.12
- Fixed: Chat times and copy stopped a second after login when another addon adds something to chat lines (Loot Log does): no times, no old lines, nothing saved. Now it steps aside only for an addon that writes the whole chat.
- Fixed: with Chat times and copy on, the chat can be dragged as big as your screen. The game alone stops it at a small size.
- Fixed: with Chat times and copy on, the chat's background is at its resting darkness from login on. It could start out clear until you clicked it.
- **New in Chat times and copy: how the chat fades.** Old lines fade away or stay, how long a line stays, how long it takes to fade, how long the background stays dark. Your other chat addon's choice is used if you brought it over. Text size, colors and resting darkness stay in the game's own settings.
- A reload of the UI is enough.
- Size: three hooks on the game's chat window, only while the feature is on, and four settings with their texts.

## 2026.12.31.11
- **Chat times and copy: a button brings over the settings and saved chat of your chat addon**, for all your accounts at once. Press it while that addon is still on. The chat lines, the time format, its color and the hours that come back at login are used right away; colors, name format, alerts and more are kept until this addon can use them. The other addon itself is not changed.
- Size: the button, its texts and the reading of the other addon's data. It runs only when you press it.

## 2026.12.31.10
- **New, a first test: Chat times and copy** (off until you turn it on). The time in front of every chat line, 14 days of history for each account with the last 24 hours back after a login, and a right-click on a line copies the message, the whole line or the whole tab. While another chat addon writes your chat lines, it does nothing.
- One new file: restart the game, a reload of the UI is not enough.
- Size: a new feature with its texts. Off means nothing is registered.

## 2026.12.31.09
- **New: Chat log** (off until you turn it on). The game can write your chat to a file, but leaves out the account, the guild names, the names of linked items and every system message. This keeps those for 14 days, with the events you tick: achievements, collectibles, leads and motifs; deaths; dungeon and trial runs; group members; guild events; levels and research; loot and gold; mail; places; quests; system messages.
- It turns the game's own chat log on for you at login (a switch of its own). One switch leaves an account out.
- Two new files: restart the game, a reload of the UI is not enough.
- Size: a new feature with 13 switches and their texts. It listens to nothing while it is off; each kind of event listens only while ticked.

## 2026.12.31.08
- Fixed: Chat windows, with a chat addon that lets you click a message's text: after a reload, clicking the text of an old line could copy another message or start a reply to the wrong player. The text of saved lines is plain now, lines saved before this version too. Names, items and web links in them work as before. A reload of the UI is enough.

## 2026.12.31.07
- **Auto eat: one key press in a fight.** With "When a fight starts without food" ticked, your role's default food is your quickslot for 5 seconds when a fight starts without a food buff, and a pop-up names the key to hit. Then, or as soon as you have eaten, your own quickslot is back. Not pressed: it eats after the fight, as before. Works in every place now.
- The default food of your role goes on a free slot of your quickslot wheel by itself, outside combat. Nothing of yours on the wheel is changed; the Food settings say so when the wheel is full. Change your role and the new role's food takes that slot.
- New file FoodKey.lua: restart the game, a reload of the UI is not enough.

## 2026.12.31.06
- Link my gear: the next links are in the chat box the moment your message shows up in chat, without the half second wait. A reload of the UI is enough.

## 2026.12.31.05
- Link my gear: with more sets than fit in one message, the rest is in the chat box by itself after you press Enter. Keep pressing Enter until every set is posted; Escape stops it. No second use needed anymore. A reload of the UI is enough.

## 2026.12.31.04
- **Auto eat: a default food for each role.** Pick one for tank, healer and damage from a list of the food and drinks in your bag (Quality of Life settings > Food). With no food buff, it eats the one for your Group Finder role. A food you eat yourself still comes first in that role. Nothing changes until you pick one.
- **Where to eat is check boxes now:** group dungeons, trials, arenas, the Endless Archive, battlegrounds and everywhere else. What you had picked is ticked for you.
- **New box: When a fight starts without food**, for the places you didn't tick, such as overland or training dummies. The game doesn't let addons use items in combat, so it eats as soon as that fight is over.
- A reload of the UI is enough.

## 2026.12.31.03
- **Link my gear links one worn piece of every set**, not only helm, chest and neck: both weapon bars, monster set and mythic too, the set with the most pieces first. About four links fit in one message; with more sets, use it again within a minute for the rest. A reload of the UI is enough.

## 2026.12.31.02
- **The main window (/fqol) now lists everything Quality of Life can do**, also what has no settings: Link my gear, Move my windows, Undaunted pledges (today's and tomorrow's dungeons, right there) and the Command Center lights are new rows. Before, a search for "link my gear" found nothing.
- **Each feature's section shows its slash commands and keys**, the troubleshooting commands too, and a "How it works" part with the details that were not shown anywhere since the window changed on December 29. The search box finds those words as well.
- Overview lists every command and every key in one place.
- Fixed: /fqol fillet stood under Bite alert and /fqol pledges under Dungeons in A to Z order. They are with Fillet all and the pledges now.
- A reload of the UI is enough.

## 2026.12.31.01
- **New: Link my gear.** Type /flinkgear, pick Link my gear on the side panel's QoL Features button, or set a key in Controls: links to your worn helm, chest and neck go in the chat box, on the channel you are on. Press Enter to send. Handy in trials to sort out who wears which sets. A reload of the UI is enough.

## 2026.12.30.04
- **New: Share with your group** (off until you turn it on). Sends your damage and healing per second to your group through LibGroupCombatStats, so the Run scorecard and other group addons can show them. Before, Quality of Life shared them only while Run scorecard was on in a run, and your damage while Who pulled was on.
- **Start here** has a step for it, with the reasons why sharing is good. It is suggested there.
- Needs LibFury 2026.12.30.10. New file: restart the game once.
- Size: one new switch with its texts and one more step in the guide.

## 2026.12.30.03
- Run scorecard: "Monsters killed" now counts every monster death the game reports, whoever made the kill. Until now it counted only your own, so a healer or tank often saw 0. A new line under it, "Your killing blows", shows yours. Runs you already have show only your own. A reload of the UI is enough.

## 2026.12.30.02
- The settings profiles of Fury's Account Sync can now keep the spots of the chat windows and Fury's Loot History, and move them when you switch. Needs Fury's Account Sync 2026.12.30.01. A reload of the UI is enough.

## 2026.12.30.01
- Tidied the code of the settings and the House editor. Nothing you see or use changed. A reload of the UI is enough.

## 2026.12.29.04
- The Overview page's "How it works" describes the settings window as it is now: groups on the left with a count, one row per feature, Only what is on. It still described the old list. A reload of the UI is enough.

## 2026.12.29.03
- **The addon checker (Fury's QoL Addon Toolset) moved out of Quality of Life.** It is an addon of its own now, Fury's Addon Test Bench: in Minion, search for Fury's Addon Test Bench. The first time you log in with it, it takes over your settings and recordings, and /fchecker opens it as before.
- The folder FurysQualityOfLifeChecker stays in this download with nothing in it that runs, only so that what you saved can move. Its box in the settings and its side panel button are gone.

## 2026.12.29.02
- **New players notice Start here.** On a new install the Start here button is bright until the guide is finished, says "Continue: step 2 of 7" when you stopped on the way, and the settings window asks "New here?" on top. Skip closes the guide. Nothing changes if you already had the addon.
- Needs LibFury 2026.12.29.08. A reload of the UI is enough.

## 2026.12.29.01
- **Restart the game once after this update** (a reload of the UI is not enough): the addon has one new picture.
- Side panel: the Housefly button has its own picture now, a white house with wings, violet while you fly. The old one was too dark to see.

## 2026.12.28.01
- Size: the settings are now also sorted into the six kinds at login, so both the window and the game's page read one list.
- **Restart the game once after this update** (a reload of the UI is not enough): the addon has one new file. Needs LibFury 2026.12.28.31 or newer.
- Settings made easy to use. The main window (/fqol) now sorts every feature by **what it does for you**, in six kinds: **Do it for me**, **Tell me**, **Don't ask me**, **Show me**, **Tidy the game's own screens**, **House and game**. Each feature is one short row, and the choices that repeat are **small buttons at the end of the row**: Button and By itself, Alert, Sound and Chat, Skip it, Show and Hide the game's, On. Click a row and the rest of its settings are on the card on the right. **Only what is on** shows just what you use, and the search box finds a row by any word on its card.
- The game's settings page (Settings > Addons > Fury's Quality of Life) starts with one **big button** that opens that window. Every setting is still on the page, now under the same six kinds, one box per row.
- No setting was added, removed or changed, and nothing you set is touched: the same 249 settings are only sorted another way.

## 2026.12.27.06
- Leads window: the headings of the number columns (such as Lore left) show whole in every language.

## 2026.12.27.05
- **Restart the game once after this update** (a reload of the UI is not enough): the addon has new files, and the game only finds new files at a start.
- Tidied up the code: long files and functions are split by job. Nothing you see or do changes.

## 2026.12.27.04
- Auto repair, auto charge and Lock worn gear say in chat what really happened. They used to say it at once, even when the game then refused. The line comes a second later now.
- Auto refine counts a batch once the station has finished it.
- Run scorecard: at its smallest size the version no longer sits on the Close button.
- Code shared with other Fury addons (the armory look, drop-downs, the auto deconstruct pop-up) comes from LibFury now. Nothing looks different.
- Needs LibFury 2026.12.27.07.

## 2026.12.27.03
- Run scorecard: a long summary line no longer runs over the headings, and the boss column no longer runs under the scroll bar.
- Crafting order: when the box is changed while "You already have this order" is open, the pieces are saved under the name they were ordered with, and the newly pasted order stays in the box.
- Auto deconstruct and auto refine: no error, and no second end, when the game refuses a batch while it is being sent.
- Destroy event writs says how many are really gone. Open all no longer counts a container you locked or moved.
- Chat windows: pointing at the tab brings the window up and lights the tab again.
- Group finder window: nothing arrives any more after you turn it off.
- Armory style: loading a build without a saved look stops the look of the build loaded before it. The Last saved and Last loaded orders update at once.

## 2026.12.27.02
- Holds 2026.12.26.08, 2026.12.26.09 and 2026.12.27.01 together.

## 2026.12.27.01
- Fixed: with "Match the main chat" on, the extra chat windows and Loot history turned lighter while the main chat was idle. They stay as dark as the main chat now.

## 2026.12.26.09
- Crafting order: enchantments ordered without a piece of gear are read now (they showed "Can't read this piece"). Their glyphs show in the order, are made one after another when you open an enchanting station, and are counted, mailed and asked for as COD like the other pieces. If runes or skill are missing, a chat line says so.
- Crafting order: the Add button now says "to the crafting queue". Gear still goes into Lazy Set Crafter's queue.

## 2026.12.26.08
- Crafting order: "Mail with the tip as COD" now splits the tip over all mails of an order. Each mail asks for its pieces' share, and together they ask for exactly the tip. Until now only the first mail had COD, and the others could be kept without paying. The mail says which part of the tip it asks for.
- Crafting order: pieces you finish on another day can go out with the rest of the tip as COD too.

## 2026.12.26.07
- Fixed: in the Group finder window, "Blink last boss groups" and "Also alert me on any last boss group" never found a group. The word filter that hides groups had the same fault and hid nothing.

## 2026.12.26.06
- The addon checker has a new name: Fury's QoL Addon Toolset. Its window, the game's addon list, the settings box, the side panel, the key bindings, chat lines and the Windows helper (1.2.3) all say so. /fchecker and everything it saved stay as they were.

## 2026.12.26.05
- Addon checker: the window opens on a new Overview the first time. It lists what each view does, and a click opens that view. After that it opens on the view you used last.
- Addon checker: the Speed view is now called Performance.
- The addon checker is now called "Fury's QoL Checker" everywhere in game: its window, the settings box, the side panel and the key bindings.
- Addon checker's Windows helper 1.2.2: with no row selected, Open addon folder opens your AddOns folder instead of the first ticked addon's.
- Skill bars: less work while you play. The quickslot's item count is read when it can have changed, not ten times a second.

## 2026.12.26.04
- Addon checker: new box in the settings (World and game > Addon checker) that opens it, or says how to turn it on.
- Side panel: an Addon checker button while the addon checker is on.
- The addon checker is now "Fury's QoL Checker" in the game's addon list, so its version is no longer cut off and it stands next to Quality of Life.

## 2026.12.26.03
- Group finder window: with no groups listed, the icons in the top row no longer overlap.

## 2026.12.26.02
- Fixed: turning on "Match the main chat" gave an error, and the windows did not follow later changes of the main chat.

## 2026.12.26.01
- Chat windows and Loot history: new switch "Match the main chat". The background looks like your main chat window's, also when a chat or look addon changes that one, and it follows when you change it. Off to begin with.

## 2026.12.25.13
- Chat windows, Background darkness: the darker background is even from edge to edge, with no lighter rim.

## 2026.12.25.12
- Chat windows: new "Background darkness" slider, from the game's see-through look to solid black. It starts at 0, so nothing changes until you move it.

## 2026.12.25.11
- Group companions: a companion's health could stay on an old value during a fight. The bar, the percent and "Down" are now read again twice a second while a companion is out.

## 2026.12.25.10
- House editor, Helpers: the Furniture Vault no longer counts as a coffer, so nothing is stacked on it and "Storage coffers" leaves it alone.
- House editor, Helpers: your assistants and the Furniture Vault stand next to each other in every arrangement, with the chests and coffers together, so there is less running back and forth. No assistant is hidden beside the vault.

## 2026.12.25.09
- House editor, Snap: it works as before, and now tells you what it does. Each press closes one gap, so a second press moves the item again, to the nearest item in another direction. The tip says so, and a line after each press says whether another one would move it.

## 2026.12.25.08
After this update, close the game and start it again: /reloadui is not enough.
- House editor, Helpers: choose how they are arranged. Horseshoe is the one you know. Storage wall piles the chests two high in the middle with the coffers beside them, for small places. Straight row puts everything side by side. Preview shows dashed rings before anything moves.
- House editor, Helpers: pick which helpers get set up. A drop-down takes all, only the assistants, only the storage, only the chests, only the coffers or none, and every helper has a tick box to make your own pick. Your pick is remembered for every house.
- House editor, Helpers: only the helpers move now. Furnishings linked to one, such as a counter linked to your banker, stay where they are.
- House editor: the line about the dashed rings goes away when you open another tab, like the rings do.

## 2026.12.25.07
- Housefly no longer rides a furnishing that has other items linked to it, because moving it could pile them up on one spot. It takes the next ride it finds. Link something to the ride while you fly and Housefly stops and leaves it where it is.

## 2026.12.25.06
After this update, close the game and start it again: /reloadui is not enough.
- House editor, fixed: moving one item that has others linked to it (Snap, the arrow buttons, typed positions) could pile them all up on one spot. Every linked item now gets its own place, so the group keeps its shape.
- House editor: Undo and Redo bring linked items back too, and a backup is saved before an item with others linked to it moves.
- House editor: Snap takes everything linked to the item along, and touches the nearest item that is not part of it.
- House editor: the window is a little wider, so the version number no longer runs under the close button.
- Numbers in crafting orders and timers use your game language's marks.

## 2026.12.25.05
Nothing new to learn. After this update, close the game and start it again: /reloadui is not enough.
- The three biggest files (settings page, House editor window, Group Finder window) are split into smaller ones, one part each, so problems are quicker to find and fix. Everything looks and works as before, and your settings stay.
- Fury's Addon Checker (in-game part 2026.12.25.03, Windows helper 1.2.1): 16 new checks. They find two settings that save to the same place, a name used above the line that makes it, texts that are never translated or are cut in the middle of a letter, and files or functions that have grown too long, among others.
- Fury's Addon Checker: the reason under a finding shows the real name instead of {1}, and a long count line no longer runs into the text next to it.

## 2026.12.25.04
- Stickerbook queue, "Dungeon quests not done": in German, French, Spanish, Russian, Japanese and Chinese, seven dungeons stayed on the list after their quest was done: Darkshade Caverns II, Oathsworn Pit, Bedlam Veil, Exiled Redoubt, Lep Seclusa, Naj-Caldeesh and Black Gem Foundry. They are found by quest number now.
- Finishing the quest of Darkshade Caverns II no longer counts as done for Darkshade Caverns I.

## 2026.12.25.03
Bug fixes, nothing new to learn.
- Gear sets at the bank has its own switch now. It shared one with "Sets short or over" in Gear check, so turning one off turned off both. You keep what you had; on a new install it starts turned off.
- Stickerbook bind: the button binds only the pieces that were in your bag when it asked, also when your bag changes before you answer. Bind when looted leaves items from the mail alone in gamepad mode too.
- Auto deconstruct: in gamepad mode only the items it asked about are taken, and an answer given after you left the station does nothing. Closing and reopening a station quickly no longer starts it twice. One item the game refuses no longer stops the rest.
- Group Finder: a new search no longer changes the group under an open Apply question. Words to hide are found in colored titles, and words such as "+gold" or "150k+" work.
- Crafting order: a piece you moved to the bank or put on no longer counts as mailed, and a mail you changed is not replaced without asking.
- House editor: Snap stays put when the item already touches its neighbor. Linked furnishings end up where they belong. Lay out puts everything where the preview shows it, also for Scatter and random order. The number of moved items counts only what really moved.
- Cloudrest bar swap: the bar locks after your first real swap, not when the game only locks or unlocks swapping.
- Combat log: a log you started yourself is no longer turned off when you leave.
- Skill bars: the quickslot no longer flashes a cooldown after every skill.
- Survey maps: the spot line goes away when you travel, and a report used while the loot window is open counts.
- Research and riding reminders and Gear check: what waits for a fight to end now also shows when you were dead at that moment, after you are back up. The pop-up works in gamepad mode.
- Chat windows: very long lines are not saved. The game cut them in half, which could break colors and links.
- Move my windows shows the gamepad's own boxes in gamepad mode.
- Armory build names are cut between letters, so accents and other alphabets stay whole.
- Food: the slot is checked again right before eating.
- "points" under the ultimate and "Other" in Leads are translated now.

## 2026.12.25.02
- New **Start here** guide: 7 steps in plain words instead of 12, about 2 minutes. Each step has one idea, the real switches with a short line under each, and a button to try things. Dots show where you are, and Skip goes to the last step. The last step shows what is on and what is off. The first and the last step have a button for the intro video. Nothing was removed: what left the guide is still in the settings.
- New, for addon authors: Fury's Addon Checker, a second addon in the same download (folder FurysQualityOfLifeChecker, with its own version). A small Windows helper reads an addon's files and lists what to fix, with the file, the line and the reason, in three levels: Must fix, Should fix and Tidy. `/fchecker` shows that list in game. In game it can also catch the errors addons throw, record which addon and which function uses the time, time each addon's load, and note freezes and how a session ended. Copy fix list gives it all as text for you or an AI assistant.
- Nothing in it runs until you turn it on, and what is on turns off again by itself after 7 days. With every switch off it does no work while you play. Turn it off in the game's addon list when you don't need it; Quality of Life works without it.
- It reads code, it does not run it: a clean list is no promise that an addon works or passes a review.
- The game sees a new addon folder only after a full restart, not after a reload.

## 2026.12.25.01
- House editor, new tab "Other house": copy a group of furnishings, or everything in a house, to another house. Save it with a name, go to the other house, look at the Preview and press Place it. It goes in front of you, around you the way it stood when you saved it, or on the very same spots when it is the same kind of house.
- The furnishings come out of your bags, bank, storage chests, Furniture Vault or Collections. A list shows what you have and what is missing before anything is placed. Undo puts it all back.
- House editor, fixed: a restore could not bring back items you had picked up since the backup, because backups did not know what those items were. New backups do. Save a new one in houses you care about; older backups still move back everything that is still placed.
- House editor: when the game refuses to place or move something, the line at the bottom now says why, such as a full house.
- House lights: the Coil of Satakal is a gong, not a light. It is left alone now.

## 2026.12.24.13
- Skill bars: new switch "Lock skills on the bars". While it is on, the mouse can't drag, drop or remove skills on them. Off until you turn it on.

## 2026.12.24.12
- Skill bars take skills with the mouse, like the game's own bar. With the mouse cursor out, drag a skill off a slot or onto another one, on either bar, or right-click it to remove it. The game's Lock Action Bars setting stops dragging here too.

## 2026.12.24.11
- The new flying feature is named Housefly, in every language. Its settings box and side panel button now sit after House lights (A to Z).

## 2026.12.24.10
- Housefly: in the side panel menu, climb and sink are now toggles. Click one to turn it on, click again to turn it off. The keys still work while held.

## 2026.12.24.09
- Housefly: the side panel button now opens a small menu beside it with three buttons: start or stop, climb (hold) and sink (hold). The keys and /fqol fly work as before.

## 2026.12.24.08
- New: Housefly. One key puts a furnishing under your feet and keeps it there as you move, so you walk on air. Press again and it goes back where it came from. Works in your own houses and where you are a decorator.
- It rides the Revolving Celestiodrome when you own it (straight from your Collections), else a High Elf Carpet or Rough Planks, Wide from the house, your bags or your bank.
- Jump to take off. Hold the climb key and walk forward to go up, hold the sink key to go down. Three keys in Controls, `/fqol fly`, a button in the settings and one on the side panel in houses.
- A ride left behind when you leave the house is put back the next time you are in that house.
- New switch "Safe fall", in the Housefly box: in any house, a long fall (about 20 meters) moves you to the house's safe spot before you land. Off until you turn it on.

## 2026.12.24.07
- Tidier code, nothing you see changes: every finding of the addon checker is fixed (long lines, crammed lines, small helpers the game already has).
- Windows with many rows, headers or tabs get their mouse handlers from a template, so opening them makes fewer slow game calls. The chat window scroll bars too.
- Needs LibFury 2026.12.24.13.

## 2026.12.24.06
- House lights: a Dueling Mat that is not at the range you picked counts as off, on the side panel light switch and in its "N of M on". One click then turns everything on and puts the mat at your range.

## 2026.12.24.05
- House lights: pick the range your Dueling Mats go to when turned on (All Ranges, Close Range, Mid Range or Far Range), in the House lights settings. Turning the lights on also moves mats that are on at another range. All Ranges until you change it.

## 2026.12.24.04
- House lights: when 10 or fewer furnishings change, the chat line names them, for on and for off. With more than 10 it only says how many, as before.
- House lights: the guide text and README said music boxes are left alone. They switch with the lights, and so does the Dueling Mat (Inactive when off). The texts say so now.

## 2026.12.24.03
- German, French, Spanish, Russian and Chinese: the "Type CONFIRM for me" texts now name the word your game really asks for. What gets typed was already right.

## 2026.12.24.02
- New switch "Type DESTROY for me", in the "Type CONFIRM for me" box: when you destroy a valuable item, or one saved in an Armory build, the word the game asks for is filled in, in your game's language. You still press the button yourself. Off until you turn it on.

## 2026.12.24.01
- Pets and companions away: after a trial or dungeon, a stop in a house lost your pet and companion for good. The game said they could be used there, refused, and the addon had already forgotten them. They are remembered now until they are really out, and the house is skipped without the "cannot be used here" alert.

## 2026.12.23.18
- House editor, Item tab: a Clear selected button. It unpicks the item; nothing moves and the group stays as it is.

## 2026.12.23.17
- Group frame companion owner and survey place notes take their color from the theme (same colors in Fury Night; they follow Plain ESO now).

## 2026.12.23.16
- Code tidy: nine checks for functions that are always there removed, two hand-written color codes made with the game's color object (same colors). README: the ZeniMax disclaimer the Add-On Terms ask for. Nothing changes in game.

## 2026.12.23.15
- Code tidy only: long lines wrapped and crammed lines opened up. Line breaks only; the compiled code is the same. Nothing changes in game.

## 2026.12.23.14
- Pets and companions away: a pet or companion that could not come back out in the first place after a dungeon (a house, Cyrodiil) stayed away until after your next dungeon. It comes back now at the next place that allows it.

## 2026.12.23.13
- Code cleanup, no change in behaviour: 38 deeply nested functions and 3 search loops were flattened into small named helpers (action bars, Armory looks, auto deconstruct, charge and repair, chat windows, dungeon list, house editor, house lights, stack trackers, sticker book, surveys and more).

## 2026.12.23.12
- Nothing changes in game. The comments in the code were shortened and tidied; the longer explanations moved to docs/CODE-NOTES.md on GitHub.

## 2026.12.23.11
- House editor, Item tab: the "No item picked" sentence was written in the title font, ran to a second line and sat on the X / Y / Z row. It is one line in the small text font now, and a long item name ends in "..." instead of wrapping.

## 2026.12.23.10
- Crafting order: a long order scrolls now. Its pieces ran over the Add and Clear buttons and out of the window, and the piece list under Accepted orders could do the same.
- Crafting order: the missing pieces pop-up names up to 20 pieces and counts the rest, and a mail list written with nothing to attach stays within the length the game takes.

## 2026.12.23.09
- Crafting order: a second tab, Accepted orders. Add keeps every order you take, so you can fill several at once. Each shows how many of its pieces are done (in your backpack or already mailed), and a click lists them.
- Crafting order: right-click an accepted order to mail it. The name, a list of the pieces and the finished pieces themselves (6 a mail, as many as the game takes) are filled in for you; you press Send, and the next mail fills in after it. The tip can go on the first mail as COD. The menu also marks an order done, puts it in Lazy Set Crafter's queue again or removes it.
- Crafting order: marking an order done names the pieces that were not mailed and are not in your backpack, and says which of them are in your bank. You can still mark it done.

## 2026.12.23.08
- Run scorecard: "Open this fight's report" is a button now, so you can see at once that it can be clicked.

## 2026.12.23.07
- Survey maps: the backpack is only read again when a slot with a survey report or treasure map changes, not for every looted, crafted, sold or mailed item. Its crosshair check no longer makes a new table every frame.

## 2026.12.23.06
- Open all and the bonus-container opener never take stolen items for you, and Auto fillet no longer empties a loot window you open while it runs.
- Bind when looted leaves pieces alone that you take from a mail or a trade. Bound, they could never be sold or handed on.
- Auto deconstruct and auto refine: a batch the game refuses no longer hangs the run, and the closing line no longer counts items that were not deconstructed or refined.
- House editor: a backup is saved in short pieces. The game cuts a long saved text, so after a reload a backup of a big house held only its first 25 or so items. Backups saved before this build may be cut; save a new one.
- House editor: going straight from one house to another starts clean (group, undo history and marks no longer carry over).
- Stack tracker: a class row is made the first time it has something to show, not all six at login.
- The settings window is made ahead of time after login only when this character opened it in the last 7 days (needs LibFury 2026.12.23.03).

## 2026.12.23.05
- Run scorecard: in a boss fight each player's number is now marked DPS, and the percent after it is gone. Each player's DPS counts only the time they were hitting the boss, so that percent was no share of the damage. "Your share of its health" stays.

## 2026.12.23.04
- Group Finder board: the game's corner line "This is an unusually long search." no longer shows for the board's own background searches. It still shows when the game's Group Finder is open.

## 2026.12.23.03
- Run scorecard: a boss fight says "wipe" only when everyone in the group was dead at once. A boss that got to 0% with no wipe now shows as a kill, also in runs you already have.
- Run scorecard: the "Open this fight's report" line showed color codes as letters and ran into the next line.

## 2026.12.23.02
- House editor: the window is wider, so the version in the title bar and the Layout tab's boxes no longer run into each other. The chosen shape is named next to More shapes instead of greying its button.

## 2026.12.23.01
- House editor, round 2. Easier to use, and it does more of the work.
- New first tab, How do I: the six common jobs, each with the few steps it takes and a button that goes there. Every tab says in one sentence what it is for.
- Keys that work inside the game's housing editor (Controls > Keybindings > Housing Editor > Fury's Quality of Life): Pick what I look at, Snap, Undo, open/close the window, and eight nudge keys. Pick adds the item you look at to the group, or takes it out.
- Picked items are marked in the house: a ring on the floor and a number in the order picked (numbers up to 64). The item on the Item tab gets a gold ring.
- Layout: Preview shows a dashed ring for every spot before anything moves. Use "Items from my bags" to place furnishings straight from your bags, bank, storage chests or Furniture Vault into the pattern; they become the group.
- Group: Line up, Space evenly, Flip, Bring to me and Center on what I look at. The group list can be clicked (click: Item tab, right click: out of the group). Turning a group now also turns tilted items correctly.
- Item: Snap slides the item until it touches the nearest item next to it.
- Small window: only the nudges, Snap and Undo, so you can see the house. Full window brings the big one back.
- Backups: a restore now knows an item that was picked up and placed again, and can take picked-up items out of your bags and place them again. You see what will happen first; items it cannot find are skipped and listed. A switch skips the picked-up ones too.
- Undo also takes back items you moved by hand in the housing editor.
- Fixed: a 1 cm nudge did nothing. Moves now wait for the game to finish each one instead of a fixed timer, and a refused move is tried again.

## 2026.12.22.11
- New: House editor (World and game). A window for moving placed furniture exactly, in five tabs. Item: type where an item stands and how it is turned, or nudge and turn it in steps relative to your view; copy and paste a spot. Group: pick many items (what you look at, all of one kind or category, all near you, or by name) and move, turn, level or face them together. Layout: lay the group out as a floor, wall, room (square, rectangle, round or octagon, with a doorway), row, stairs, circle, spiral, stack, scatter or arc, or as a bridge, cube, pyramid, cone, dome or sphere, in picked, A to Z or random order. Helpers: one press sets up your assistants, storage chests and coffers and the Furniture Vault in a horseshoe around you, and they stay. Backups: saved before each change (the last 3) plus your own named ones, and Restore. Undo and Redo on every tab. Opens beside the game's housing editor, from /fhouseeditor, a key, and a side panel button in houses you own. Starts turned off.

## 2026.12.22.10
- The short notes that showed in the game's corner alerts now show in the shared Fury alert stack, with the addon's icon and name.

## 2026.12.22.09
- New: Gear sets at the bank (Gear and bags). Gear sets, carry kits and groups with a small window next to your bank or a storage chest: Wear, Take out into your bag, Store back. A carry kit holds any pieces in any slots, for a training kit you swap in on the fly. Right-click a piece to add it to a set (needs LibCustomMenu), and Gear keys 1 to 5 in Controls. Fury's Armory Toolset is not needed; with it, both show the same list. Starts turned off.

## 2026.12.22.08
- New side panel button: QoL Features. Click it for a menu of this addon's windows, A to Z: Auto invite, Crafting order, Group finder, Leads, Run scorecard and Survey maps (each while its feature is on), Move my windows and the main window. It also turns the combat log on or off and says which it is now. Hover over it for today's and tomorrow's pledges.

## 2026.12.22.07
- Every feature that has a slash command shows it in its own settings box (and in the main window), so you can see it while you set the feature up. Crafting order, Group finder, Leads, Run scorecard and the rest.
- `/fqol help` lists `/fgroupfinder` too.

## 2026.12.22.06
- Crafting order: an order with a level no gear is made at (CP155, level 3) now shows "Can't read this piece" instead of a Lua error.

## 2026.12.22.05
- Crafting order: an order whose @name has a space in it is read whole (the tip and the pieces were lost).

## 2026.12.22.04
- New: Crafting order (Gear and bags). Paste a crafting order from the Fury's Crafting Discord bot into its window and add every piece to Dolgubon's Lazy Set Crafter's queue with one press. Each piece shows as an item link with its trait, glyph and style first. `/fcraftorder` or a key opens it.

## 2026.12.22.03
- Fixed an error at login when Fury's Armory Toolset loads after this addon (2026.12.22.02).

## 2026.12.22.02
- Armory style lives here and nowhere else. Fury's Armory Toolset no longer has its own copy, so you don't need that addon for it. If you used Armory style there, your settings and saved looks come back by themselves the first time both addons are on, with one pop-up.
- With Fury's Armory Toolset on and saving a look with each variation, "Save my look" and its switches here are greyed out so the two don't undo each other. The armory screen extras (Current build, lock, Sort, Suggest a name) keep working.
- New group in the settings and the main window: Pop-ups and prompts. It holds everything that answers or hides a question or a line of the game's: Close books, Delete mail without asking, Friend online lines, Leave and large group pop-ups, Skip the first dialog, Tome challenges, Travel to group leader, Type CONFIRM for me, Wayshrine travel without asking.
- Loot history and Sneak auto loot are under Gear and bags. Loot history was in no group and has a page in the main window now.
- Clearer names: Mail notifications is Delete mail without asking, Group notifications is Leave and large group pop-ups, Friends notification is Friend online lines, Wayshrine confirmation is Wayshrine travel without asking, Auto confirm is Type CONFIRM for me, Group @names is @names, Dungeon A to Z is Dungeon finder list, Chest and heavy sack is Chest and heavy sack callouts. Your settings are unchanged.
- Fewer boxes (53 to 49): the Crux counter is in Stack tracker, Group companions in Group frames, Close motif books in Close books, and the Research and Riding reminders share one Reminders box. Your settings are unchanged.
- Today's pledges ("(daily)" in the Dungeon Finder, the Stickerbook queue and the Group finder window) now work in every game language, not only English. `/fqol pledges` names the dungeons in your game's language.
- The Open all, Fillet all and Destroy event writs buttons sit right under your weapons when the Lock and Unlock buttons are off (they left an empty gap).
- `/fqol help` is shorter: the troubleshooting commands still work and are in the README.
- One wording for the "Other addons" note everywhere. The Skill bars move label no longer says "both bars".
- Behind the scenes: Skill bars only watches your collectibles while it is on.

## 2026.12.22.01
- Select all leaves out glyphs made by a player, like crafted gear, so glyphs made for a writ stay until you hand them in. The switch is now called "Crafted gear and glyphs" (thanks to Voracity).

## 2026.12.21.14
- House lights switches music boxes the right way round: on plays the music, off stops it (it was backwards).

## 2026.12.21.13
- Text ids now start with SI_ like the game's own (thanks to Baertram). Nothing you see changes. Needs LibFury 2026.12.21.30.

## 2026.12.21.12
- The research and riding reminders name Fury's Character Toolset (its new name; it was Fury's Character Tracker).

## 2026.12.21.11
- Big numbers use the grouping mark of your game language (12,345 in English, 12.345 in German).

## 2026.12.21.10
- One window at a time: Leads, Run scorecard and Auto invite are side windows. They no longer close the main windows of your other Fury addons, and those no longer close them.

## 2026.12.21.09
- Run summary: with Fury's Tank, Healer or DPS Toolset installed, each boss fight has an "Open this fight's report" line that opens that fight in the toolset of your role.

## 2026.12.21.08
- The Leads, Run scorecard and Auto invite windows now have the other Fury addons' icons in their title bar, like every other Fury window (with Fury's Command Center installed).
- `/fqol config` opens the settings too, and the command list has the same `move` line as every Fury addon.

## 2026.12.21.07
- The Group finder key (and /fgroupfinder) still turns the group finder window on when it was off, and now says so in chat, with where to turn it off.

## 2026.12.21.06
- Start here guide rebuilt: one step for each thing you may want to do, in place of one step per settings group. 12 steps: Welcome, Taking gear apart, Bags and loot, Finding a group, In a group, After the run (Run scorecard), Your own bars and frames, Put them where you want, Staying fed and repaired, Fewer clicks, Out in the world, You're set.
- Each step shows a few switches, names the main window group they are in, and ends with a line that says where the rest is. New in the guide: Run scorecard, the Group finder window, and buttons to try things (Try the queue alert, Check now, Open the last run, Try the warning, Try the alert).
- The last step lists what is turned on and what is still off. Armory style is no longer counted once Fury's Armory Toolset has taken it over.
- Fixes: the guide said /fautoinvite and the Leads window work at once (their switch must be on first); the Crux counter showed for every class (now only on an Arcanist); the Skip the first dialog switches carry the same names as in the settings; the welcome step no longer says nothing is on when you already use the addon.
- All 7 languages. 41 old guide texts removed, 49 new ones.

## 2026.12.21.05
- Chat windows: the saved chat history is tidied at every login, also while the windows are off. Lines older than the hours you keep are dropped, and so is the history of a chat tab that no window shows any more. Before, that history stayed in the saved file for good.
- Gear check works the same in every game language: a perfected set counts with its normal version by the game's set id, and the Oakensoul Ring is found by its item id (both went by English item names before). Set names in the check now show the normal set's name.

## 2026.12.21.04
- The main window opens without a stutter the first time: it is made ahead of time while you stand idle after login. Needs LibFury 2026.12.21.05.

## 2026.12.21.03
- Smaller and faster to load: English texts load once (an English game read them twice before), the translator notes moved out of the addon to docs/lang-notes.txt on GitHub, and the language files use one table each. The language files are about a fifth smaller. Common words (Start here, Open settings, Clear, Select all and others) now come from LibFury, so they read the same in every Fury addon. English is unchanged; a few translated words changed to match the other addons.
- Code tidy (from Baertram's suggestions): fonts and the game language come from LibFury constants, action bar and trait numbers use the game's own constants, and the ESO theme for XML windows is one LibFury helper. Needs LibFury 2026.12.21.04. Needs a full game restart (new file lang/strings.lua).

## 2026.12.21.02
- Command Center tiles open the window that fits: a ready queue opens the Group menu, no bait or unlocked gear opens the inventory, watched Group finder places open the Group menu.

## 2026.12.21.01
- Full code review, fixes: Group finder listing text with a % sign in a title or role no longer breaks; search results are handled once per burst; Run summary ignores companions; Start here fills the Group finder choices; Surveys reads the right value from the game; Gear check reads your mundus the supported way; Auto deconstruct remembers approved items by a stable key; the Stacks rows hide when every tracker is off.
- Settings: Repair kits, Charge weapons and Destroy event writs show under the box they belong to.

## 2026.12.20.07
- Group finder Listing tools: Repost and Fill in keep the trial or dungeon you picked (they fell back to "Any Trial"). The place is now kept by name too; post a listing once more so your last listing carries it.

## 2026.12.20.06
- Group finder Listing tools: Title color and Description color now open the color picker (they only clicked). They color what is typed in the game's form; with nothing typed yet, a note says to type the text first.

## 2026.12.20.05
- Group finder: Listing tools, a small strip left of the game's Create panel (Group finder window settings, on with the window). Pick your last listing or a saved one, then Fill in (puts it in the game's form) or Repost (posts it at once). Save keeps what is in the form under its title; Delete removes a saved one. Title color and Description color color the whole text; Clear colors takes them off.
- Every listing you post or change is kept as your last listing. New key in Controls: repost your last listing.
- Group finder window: the hover tip shows the full text of each achievement a group asks for.
- Command Center (optional): a "Watched groups open" tile lights when the window shows a group for a watched place that still needs your role.

## 2026.12.20.04
- Group finder window: a soft shade behind the window, so the text reads over any background.
- Group finder window: the top row's icons really take clicks now. Drag the window by the empty part of the top row (right of the groups-found number).
- Run Scorecard: the game now hands over only damage combat events (one filter per damage result), instead of the addon checking every combat event.

## 2026.12.20.03
- Group finder window: the top row's icons (category, Normal/Veteran, role) can be clicked again; the drag area sat on top of them. The empty box next to the category icon is now the game's own drop-down arrow.

## 2026.12.20.02
- Smoother translations of sentences joined from older pieces (German, French, Spanish, Russian, Japanese, Chinese). English unchanged.

## 2026.12.20.01
- New: Group finder window (Groups and dungeons). A tiny window on your screen that lists group finder groups as they post, so you can join without opening the group finder. Idea from GroupFinder+ by @Atharti; our own code on the game's own search.
  - Top row: the category (click for the list, A-Z, each with its icon), Normal or Veteran (click to flip), your role (click to change it), groups found, and the tank, healer and damage icons heading the count columns. Full roles are greyed.
  - Rows: short code, title and role counts. Green = your group, yellow = applied, CP = your CP is too low. Today's pledge and Stickerbook marks in Dungeons. Optional violet blink on last boss groups.
  - Double-click to apply (the game's own apply dialog; auto-accept groups join at once). Right-click: apply, whisper the leader (your own whisper text), achievement links, watch or stop watching the place, hide this group, hide all groups for the place, blacklist the leader. Your game ignore list is hidden too.
  - Watch list: a new group for a watched place (or any last boss group, if picked) plays the Queue alert sound and shows a note under the window; click it to apply.
  - Word filter (WTS, carry, selling by default), hide groups your CP is too low for, show groups for every role, Gear check after joining, grow away from the screen edge, most rows shown.
  - Hidden while you host a listing, in battlegrounds, below level 10, and (if picked) inside dungeons and trials. The search pauses while the game's Group Finder is open.
  - Keys: show or hide the window, next category, Normal or Veteran. /fgroupfinder.
- Needs a full game restart (new file).

## 2026.12.19.25
- Fixed a game error when previewing a house ("Attempt to access a private function 'OpenMarket'"). The pop-up skips (Delete mail, Leave group, Large group, Wayshrine, Locked item) wrapped the game's own dialog function, which made protected game dialogs fail. They now watch it with a secure hook instead, so the game's dialogs run untouched. A skipped box opens and closes in the same frame, so you may hear its click.

## 2026.12.19.24
- Run Scorecard: a boss fight doesn't stop until everyone is dead. A new attempt starts only after a wipe (the whole group dead at once; offline members don't count). Some deaths, combat dropping, or the boss vanishing for a phase all stay in the same attempt. "Wipe" shows only on a real wipe.

## 2026.12.19.23
- Run Scorecard: a boss counts as killed only when the game reports its death (or its bar shows it dead). Bosses that vanish for a phase, like Varaine Pellingare during her bats, stay one attempt instead of a fake kill plus a second attempt.

## 2026.12.19.22
- Run Scorecard fixes from the first real run (Wayrest Sewers I):
  - A boss fight where combat drops for a moment with nobody dead (a pull from range, a phase change) stays one attempt. Before, it showed a fake "wipe" plus a second attempt.
  - A killed boss counted as a wipe with "0% left" when its last health update came after combat ended. Kill or wipe is now decided when the fight is put away.
  - A boss already killed (its bar can stay up) no longer gets attached to the next trash fight as a fake extra attempt.
  - Monsters killed counted 0: monsters die with a different combat result than the one it listened for. Now counts both.
  - Shared damage and healing show as k with one decimal (5k, 16.8k). Other players' meters send whole thousands, so "5,000" and "1,000" looked exact when they weren't.
- Runs already kept keep their old numbers; the fixes apply to new runs.

## 2026.12.19.21
- **Run Scorecard window is resizable**: drag any edge or corner. The two columns widen with the window, and its size and place are remembered.

## 2026.12.19.20
- /fqol lightsdebug can take part of a name (for example /fqol lightsdebug altar) to list only those furnishings.

## 2026.12.19.19
- **House lights:** Dueling Mats are recognized by their game id instead of the English name, so they work in every language.

## 2026.12.19.18
- **House lights:** Dueling Mats go to All Ranges when turned on and Inactive when turned off. Furnishings with other different stages, like Sacred Hourglass of Alkosh and Kynareth's Icon of Storm Control, go back to their first stage either way, so the house keeps its own time of day and weather. /fqol lightsdebug also shows each furnishing's id.

## 2026.12.19.17
- **House lights fix:** lights with one off state and several on stages of the same name (Null Arca, Replica: Inactive, Active, Active) now turn on and off. Furnishings whose stages differ, like weather (Kynareth's Icon of Storm Control), time of day (Sacred Hourglass of Alkosh) or Dueling Mat ranges, are left alone.

## 2026.12.19.16
- /fqol lightsdebug lists furnishings with three or more states first (all of them), so a light with several stages can be checked in a big house.

## 2026.12.19.15
- **House lights fix:** lights with several on stages and one Off (like Null Arca, Replica) turned off but not back on. Now any stage that isn't Off counts as on, and turning on picks the first on stage. A light already on at any stage is left as it is.

## 2026.12.19.14
- **House lights fix:** lights whose states are named something other than On and Off (Lit/Extinguished, Turned Up/Turned Down) were skipped, so the switch said 0 of 0. Any furnishing with two states now counts, with its first state as on, in every language.

## 2026.12.19.13
- **House lights** settings and guide now say that, with the Side panel turned on, a light switch button shows on it in houses where you can change the lights.

## 2026.12.19.12
- Run summary is now called **Run Scorecard** in all 7 languages: settings box, window title, key name, chat lines. The score card is written "scorecard" everywhere.
- Manifest description shortened to stay under ESOUI's 301-byte line limit.

## 2026.12.19.11
- **New: Run summary.** At the end of a dungeon, trial, arena or other instance, a score card: completion time, fight time, kills, deaths for each person and where they died, damage and healing for each person with their share of the group (averaged over fight time), a section for every boss fight (each wipe its own attempt) with each person's boss damage, your share of the boss's health and the deaths in it, and your own numbers (damage done, biggest hit, critical hits, damage taken and hits blocked, time dead, experience). Trials add the score and vitality left. Groupmates' damage and healing come from LibGroupCombatStats (optional; they need an addon that shares through it); your own numbers always show. Settings box "Run summary" in Combat: switch, Show it (pop up when the run ends, or only when opened), Runs to keep (1 to 20). /fqol lastrun, a key in Controls, Copy (text with tabs for Ctrl+C). /fqol rundebug shows the run in progress.

## 2026.12.19.10
- **House lights button on the side panel.** In a house where you can change the lights, a light switch button shows between Emotes and Role. Lever up and bright: every light is on. Lever down and dim: some are off. Click it to turn them all on, or all off when they already are. Hover for how many are on. Elsewhere it hides and the other buttons close up.

## 2026.12.19.09
- **Texts cleaned up for translators.** Sentences that were built from several pieces are now one whole text each (with whole singular and plural versions), and names the game already has (gear slots, settings pages, qualities, weekdays and more) now come from the game itself, so every language shows the game's own word. Fewer texts to load. English reads exactly as before.

## 2026.12.19.08
- **New: House lights.** One press turns on every light and other on/off furnishing in the house you are in (or turns them all off). Settings box "House lights" in World and game, two keys in Controls, /fqol lights and /fqol lightsoff. Works in your own houses and where you are a decorator. Furnishings with other kinds of states (music boxes, colored banners) are left alone. /fqol lightsdebug lists every furnishing with states.

## 2026.12.19.07
- **Translations use the game's own words.** German, French, Spanish, Russian, Japanese and Chinese texts now use the exact terms the game's client shows for its menus, windows, items, stats and qualities (for example German "Fundbericht", Spanish "gremio"). English is unchanged.

## 2026.12.19.06
- More German wording fixes (group leader and death recap names).

## 2026.12.19.05
- **Translations:** texts the code wrote in lower case (fishing water names, the assistant kind tip) keep their capital letters in German. English is unchanged.

## 2026.12.19.04
- **German texts reviewed.** German wording corrected after a review, so terms match the game's own German. Every English text now carries a short note for translators. English is unchanged.

## 2026.12.19.03
- **New: Theme box.** Pick "Fury's theme" or the "ESO theme" (the game's own look) for all Fury addons at once, or for Quality of Life alone. Its windows, bars, alerts and chat lines follow it after a reload of the UI. Needs LibFury 2026.12.19.05.

## 2026.12.19.02
- **Leads window:** where each lead drops is now shown in your game language too. General words (treasure maps, safeboxes, bosses, nodes) are translated; place, boss and item names use the game's own name where known, otherwise English. English is unchanged.

## 2026.12.19.01
- **New: German, French, Spanish, Russian, Japanese and Chinese.** The addon is ready for other languages: it shows its texts in the language your game client uses. Every text moved into lang/en.lua, with one file per language next to it. These are first translations, using the game's own terms where possible; better wording is welcome. English is unchanged.
- Still in English: what the addon puts in the group chat box (chest, heavy sack and who pulled lines), the check and debug commands (/fqol binddebug, chargedebug, fooddebug, writcheck and the like), the names Suggest build names makes.
- Needs a full game restart (not just /reloadui) the first time, because new files were added. Needs LibFury 2026.12.19.04 or newer.

## 2026.12.18.09
- **Tidy-up for the ESOUI code check.** A few lines rewritten so the ESOUI checker passes them (no behavior change).

## 2026.12.18.08
- **New: Destroy event writs.** Quality of Life settings > Destroy event writs. A button on the inventory screen, under your weapons: one press destroys every event writ in your bag (Deep Winter, Imperial, New Life and Witches Festival charity writs). No pop-up asks first. Locked items and your bank are left alone. Also /fqol destroywrits. Starts turned off.

## 2026.12.18.07
- **Fix: Skip the first dialog opened fences with Fence and Launder off.** A fence (your fence assistant too) has one option, Store (Fence), and Quality of Life took it for a merchant, so the Merchant switch opened it. Now a fence is a fence: Fence opens its store, Launder opens it on the Launder tab, and Merchant leaves it alone.

## 2026.12.18.06
- **Removed: Boss timer.** The overland boss respawn timer is gone. It guessed wrong too often to be worth keeping.

## 2026.12.18.05
- **New names:** Texts now say Fury's Armory Toolset (Fury's Armory's new name).

## 2026.12.18.04
- **Fix: two game settings could go back at the next login.** "Hide the game's own loot list" (Loot history) and "Appear anonymous in the encounter log" (Combat log) changed the game's setting but didn't send it to the server, which the game only does when its own Settings menu closes. Both now send it right away.

## 2026.12.18.03
- **More than one code ad in Auto invite.** Code ad is now a drop-down of your saved ads (up to 10). Under it: Add, Edit, Copy and Delete. Add and Edit open a pop-up to type the ad in. Copy (was Copy code ad at the bottom of the window) puts the picked ad in the chat box. Your old code ad is Ad 1. Same list as Guild Toolset's Auto invite tab. Needs LibFury 2026.12.18.02 or newer.

## 2026.12.18.02
- **Start here guide rewritten.** Plain words, 12 steps, now with every feature: deconstruct and refine, windows on your screen (skill bars, group frames, resource bars, stack tracker, quickslot picker), fishing, survey maps and leads, Skip the first dialog, chat windows, Loot history, the side panel, Move my windows and the Jump to links. Try-it buttons: Move my windows and Open the main window.
- **Keys:** texts now point to Controls > Fury's Addons.
- README: new first-five-minutes and Loot history sections.

## 2026.12.18.01
- **Jump to links in the main window.** Under the search box (/fqol): one link per group (Combat, Gear and bags, Groups and dungeons, Upkeep, World and game) moves the list on the left to that group. Each group heading there has a Back to top link. Same as the links on the game's settings page. Needs LibFury 2026.12.18.01 or newer.

## 2026.12.17.14
- **Fix: Fury's Loot History.** Moving the mouse over its text gave a UI error.

## 2026.12.17.13
- **New: Fury's Loot History.** Quality of Life settings > Loot history. A small window that lists what you get, like a chat tab: newest at the bottom, the mouse wheel scrolls back, item names are links. It keeps the last 200 lines (you pick 50 to 1,000), through reloads and logouts. Small text (size 10 to 20), time on each line, background darkness, lock, and Always or Out in the world only. What group members loot is its own switch. Starts turned off.
- **Hide the game's own loot list.** In the same box: turns off the game's loot list on the right of the screen. This is the game's own setting (Settings > Gameplay > Items > Loot History).

## 2026.12.17.12
- **Skill bars: a note on timers.** The settings now say, in yellow, that the timers come from the game, so the game's Settings > Combat > Ability Bars and Ability Bar Timers must stay on (hiding the game's bar in Quality of Life is fine).

## 2026.12.17.10
- **Fix: Skip the first dialog at the Armory.** The first Armory of a session could answer "You are busy". Quality of Life now waits a moment before picking Armory.

## 2026.12.17.09
- **Review fixes (ESOUI addon check):** Quality of Life now asks for LibFury 2026.12.17.06 or newer (the one on ESOUI now). Nothing changes in what the addon does.

## 2026.12.17.08
- **Review fixes (ESOUI addon check):** event filters for new items (Bind when looted) and for group members (Group frames), so the game only calls Quality of Life for what it needs. A few small code tidy-ups. Nothing changes in what the addon does.

## 2026.12.17.06
- **New: Skip the first dialog.** Quality of Life settings > Skip the first dialog. Talking to a banker, merchant and so on opens what they offer at once, without their greeting. One switch per service: Armory, Bank, Deconstruct, Fence, Launder, Merchant, Stables. Assistants count too. All start turned off. Hold Shift as you start talking to see the full dialog. Someone with a quest for you always shows the dialog.

## 2026.12.17.03
- **Fix: Open all keeps going when one item won't open.** It used to stop the whole run. Now that item is skipped, the rest are opened, and the last chat line names what was skipped.
- **Runeboxes you already have are left alone.** A runebox for a collectible you already own can't be opened ("You've already unlocked that collectible."), so Open all skips it and doesn't count it on the button.

## 2026.12.17.02
- **New: Traits to keep.** Quality of Life settings > Deconstruct > Also leave out has a new list of every trait, A to Z. Tick the ones you want to keep (Ornate, Nirnhoned, anything you like) and gear with those traits is left out by Select all, Keep the slot filled and auto deconstruct. Click a trait to tick or untick it; right-click the list to tick all or clear all. Armor, weapons and jewelry with the same trait name count as one. Nothing is ticked to begin with, so nothing changes until you pick.
- **The Intricate gear and Ornate gear switches are now part of Traits to keep.** If you had one turned on, that trait starts ticked.
- **The chat line names the traits:** "Left out 3: 2 Ornate, 1 Nirnhoned (traits you keep)."
- **The auto deconstruct "Ask me first" pop-up** now sits on the game's pop-up layer, so the game's own pop-ups show in front of it.
- Needs LibFury 2026.12.17.02 or newer.

## 2026.12.16.07
- **Armory style is moving to Fury's Armory.** With Fury's Armory installed and turned on, Armory style runs there (Fury's Armory settings > Armory style), with your settings and saved looks brought over by themselves. Here the switches are greyed out and do nothing while Fury's Armory is on, and /fqol styles and /fqol armorycheck point to /farmory. Your Quality of Life settings and saved looks are kept as they were, so turning Fury's Armory off brings it all back here. Without Fury's Armory nothing changes.

## 2026.12.16.04
- **Fix: Tome challenges are claimed.** A finished challenge was not claimed: Quality of Life waited for a "done" signal that the game only gives once a challenge is already claimed. It now checks the challenge's progress against its goal.

## 2026.12.16.03
- **New: Tome challenges.** Turn on "Claim Tome points at once" (World and game) and a finished Tamriel Tomes challenge is claimed right away, so the claim prompt doesn't sit on screen. Anything left to claim when you log in is claimed too. One chat line says how many challenges and Tome Points. Off to begin with.

## 2026.12.16.02
- **Fix: The right bait at New Life Festival fishing holes.** Quality of Life did not know these holes and left your bait alone. They take any bait, so Simple Bait is now used there, which saves your good bait for the other holes. Without Simple Bait, the bait you have the most of is used.
- **Simple Bait when in doubt.** At a fishing hole whose water Quality of Life does not know, Simple Bait is now used, since it works in any water. Without it, your bait stays as it is.

## 2026.12.15.01
- **Review fixes (ESOUI addon check):** small code tidy-ups the ESOUI checker asks for (no needless fallbacks after game calls, no checks for game parts that always exist, slash commands and long table fields set up the standard way). Nothing changes in what the addon does.

## 2026.12.14.22
- **Fix: Armory "Current build" reads Arcanist builds right.** Builds with Fatecarver (or any skill that changes form while it is up) showed UNK: with Crux up the game reports Fatecarver under another id than the one the build keeps, so the bars never matched. The same skill and morph now counts as the same skill.

## 2026.12.14.21
- **Fix: Armory style keeps your pet when you save in a house.** The game hides your non-combat pet in houses (and Cyrodiil and Imperial City), and saving a build there saved "no pet". Quality of Life now asks the game which pet still counts as out, the same check the Collections window uses for its check mark, so the build keeps it. A chat line says so. Loading a build there no longer puts away a hidden pet that is already the right one.

## 2026.12.14.19
- **Fix: Skill bars show your werewolf skills.** In werewolf form (and with Volendrung, Lucent Citadel's wisp form or any other bar the game swaps in) the game swaps in a bar of its own. Skill bars kept showing your normal skills, dimmed. Now that bar shows in the top row with the arrow while it is up, the back row steps aside, and both rows come back when it ends.

## 2026.12.14.18
- **Group frames: right-click a name.** Right-click a row for the game's own group member menu, the same as in the Group window: whisper, visit house, Tales of Tribute invite, travel to player, add friend, kick (or vote to kick), promote to leader, and on your own row leave or disband.

## 2026.12.14.17
- **Move my windows opens with the cursor.** Opened from the settings, it could come up on the plain game screen with no pointer, no banner and no game boxes. It now opens with the cursor every time. Needs LibFury 2026.12.14.03.

## 2026.12.14.16
- **Move my windows: one Esc ends it.** Esc, or the cursor key, now locks every window at once (yours and the game's), gives the cursor back and opens the settings again, the same as Done. Before, Esc could hide only the game boxes, take the cursor away and leave your own windows unlocked. Needs LibFury 2026.12.14.02.

## 2026.12.14.14
- **Gear check: mythics.** A mythic takes a slot, so with one on, a single set one piece short (often the monster set) is normal and no longer shows. If more sets are short, all show, with a note.

## 2026.12.14.13
- **Gear check: every short set.** Sets now show when 2, 3 or 4 of 5 pieces are worn, and 1 of 2 for monster and arena weapon sets (a new tick, One monster piece is fine, turns that off). Before, only 4 of 5 showed.

## 2026.12.14.12
- **Gear check: armor weight line fixed.** The line read "queued as TanknStill in damage gear?". It now reads "...and you are queued as a tank. Still in damage gear?", and a single finding shows without a dash in front.

## 2026.12.14.11
- **Quickslot picker: two per line.** The boxes now sit two per line: 2 wide when they run up and down, 2 tall when they run side by side.

## 2026.12.14.10
- **Containers: open bonus containers as they land.** A new switch: Crow-Touched Clockwork Coffers, Mirri's Hidden Treasure Bags, Pelinal's Boon Boxes, Toxin Satchels, Wet Gunny Sacks, Zenithar's Bounty and Zenithar's Delightful Parcels open about a second after they land in your bag, out of combat, each with its own tick. Starts turned off.
- **Gear check (new).** When you arrive in a group dungeon, trial or arena, a small pop-up lists empty gear slots, sets one piece short or over, and a missing mundus stone. Armor weight for my role is its own switch: heavy armor as Damage or Healer, too little heavy as Tank, or the wrong weight for your highest resource. Also when the queue pops, in chat. Starts turned off.
- **Quest tracker in trials (new).** Hides the quest tracker in trials, and with its own switch in group dungeons and arenas. Starts turned off.
- **Quickslot picker (new).** A clickable box for each slot of your quickslot wheel; click one to make it your quickslot. Starts turned off.
- **Boss timer (new).** A small window counts down to when the overland bosses you saw die are back, with a warning before. Starts turned off.
- **Companion rapport (new).** A chat line when your companion likes or dislikes something you did. Starts turned off.

## 2026.12.14.09
- **Fix: chat window scroll bar missing.** A window whose lines were long enough to wrap onto 2 or 3 rows could overflow without showing its scroll bar and jump to bottom arrow. The bar now shows whenever a window has 2 or more lines; the arrows grey out when there is nothing to scroll.

## 2026.12.14.08
- **Side panel: buttons A to Z.** The six buttons are now in A to Z order: Assistant, Companion, Difficulty, Emotes, Role, Tools.

## 2026.12.14.07
- **Skill bars: animated highlights.** Mark toggles that are on now plays the game's own gold swirl (animated) on a toggle that is on, in place of the still art. New switch, Animate a ready ultimate: a ready ultimate keeps its green frame and also plays the game's own ready-ultimate animation, a green glow that runs around its edge. Different color and motion, so toggles and ultimates never look alike. Starts turned off.

## 2026.12.14.06
- **Skill bars: skill styles.** A new switch, Skill styles, shows the icon of the style you equipped on each skill, the same one the game's Skills window shows. Starts turned off.
- **Skill bars: toggles that are on stand out.** A new switch, Mark toggles that are on: a skill you toggle (like a banner or an aura) gets a thick gold frame with a soft glow and the game's own "toggled on" art while it is on. Starts turned off.
- **Skill bars: Timer look.** A new drop-down under Look: Current (the look it always had, still the default), Bright (strong yellow on a small dark pill), Big (one size up) and Small corner (top left, so more of the icon shows).

## 2026.12.14.05
- **Side panel: an Emotes button.** A sixth button, under Tools. There are too many emotes for one menu, so it holds your favorites, A to Z, then All emotes, which opens the game's Emotes window. Right-click an emote there and pick Add to side panel favorites. Right-click a favorite in the menu to take it off. With no favorites yet, the menu starts with a tip on how to add one.

## 2026.12.14.04
- **Side panel: a Tools button.** A fifth button, under Companion. Click it for a menu of the tools you own from Collections > Tools (like the Antiquarian's Eye), A to Z with their pictures, and pick one to use it. New tools show up by themselves.

## 2026.12.14.03
- **Side panel: a clearer Companion icon.** With no companion out, the Companion button now shows two figures (the game's own companion icon from the quest journal) instead of a bag.

## 2026.12.14.02
- **Chat windows have a scroll bar:** the same one the main chat uses, with up and down arrows, a thumb you can drag, and the jump to bottom arrow under it. Like the main chat, the window's tab turns gold when new lines come in while you are scrolled up, and the bar hides when every line fits.

## 2026.12.14.01
- **Chat windows keep more history:** each window now holds 1,000 lines (was 500), the same as the main chat when a chat addon raises it, and Hours to keep goes up to 48 (was 24).

## 2026.12.13.19
- **Chat levels, clearer "Important":** Important now means you need to do something, or something broke.
- Auto refine and auto deconstruct "didn't run" lines are still red, but they are minor when your own setting or choice stopped them (extraction or Meticulous Disassembly not maxed, station unticked, you chose Not now, you left). Too few bag slots and a station stuck for 30 seconds stay important.
- Bind when looted and Bind when a vendor opens now follow the chat levels: "Bound" is minor, "Couldn't bind" is important. Binds you start yourself always say so, as before.
- Auto fillet's "Stopped" line now follows the chat levels (important) instead of always showing.

## 2026.12.13.18
- **Slash commands have f names:** /fqol opens the main window (and /fqol help lists the rest). It is only set when no other addon already uses it. The old /qol still works. Chat lines, tips and the Start here guide now name /fqol.

## 2026.12.13.17
- **Fix: the horn icon on group frames shows only for a real horn.** It used to light up for anything that raised max magicka or stamina, so it could show with no horn up. Now it looks for the War Horn, Sturdy Horn and Aggressive Horn buffs themselves.

## 2026.12.13.16
- **Auto invite on the game's Group page:** a button at the top right says Auto invite: ON, OFF or FULL. Click it to turn Auto invite on or off; the gear next to it opens the Auto invite window. It shows only while Auto invite is turned on. Needs LibFury 2026.12.13.06.

## 2026.12.13.15
- **Fix: auto deconstruct and auto refine wait for crafting to stop.** Right after a writ's last item was made, the station was still busy, so auto deconstruct said "ran: nothing was deconstructed" and only worked on the next visit. Now they wait until crafting stops (up to 30 seconds) and then start.
- **Fix: the extraction check covers enchanting.** At an enchanting table, "Only with the extraction passive maxed" now needs Runestone Extraction at 3 of 3. At a deconstruction assistant, each item is checked against its own craft's passive; the ones that aren't maxed are left out and counted in the chat line.
- **Meticulous Disassembly is checked at enchanting tables too.**

## 2026.12.13.14
- **Fix: the writ wait never waits for a hand-in.** Auto refine and auto deconstruct waited until a writ was turned in, because the delivery step counted too. Now only a "craft this" step that isn't made yet holds them.
- **Checks come first:** a failed check (Meticulous Disassembly, extraction passive, bag room) now says "didn't run" right away, instead of hiding behind the writ wait.
- **The waiting line names the writ step** it waits for.
- **New: /qol writcheck** lists each step of your crafting writs and which one auto refine and auto deconstruct wait for at the station you have open.

## 2026.12.13.13
- **Auto invite: your own code ad.** A new Code ad box: type the line Copy code ad puts in the chat box. {code} becomes your code, so changing the code never breaks it. Default puts the first line back, and a count shows its length (chat lines stop at 350). The window is a bit taller for it. Needs LibFury 2026.12.13.05.

## 2026.12.13.12
- **Auto refine and auto deconstruct always say how it went:** every station visit ends with a line per feature. Green "ran:" says what was done (or that there was nothing to do), yellow "waiting:" says what it waits for, red "didn't run:" says why (a check, Not now, a full bag, leaving before the writ was crafted, or a station unticked under Show the buttons at).
- Stopping partway says how many batches went first. Items you untick in the pop-up are counted in the line.

## 2026.12.13.11
- **New: Auto invite** (Quality of Life settings > Auto invite, starts turned off). Invite by code in a small window: anyone who types your code in a chat you listen in, or whispers it to you, gets a group invite while you lead the group or are solo. Fill to: Dynamic group (keeps the group full), or IA, Group or Trial (fill to 2, 4 or 12, then off). Listen in: All, Public chat (say, yell, zone) and your guilds. Kick offline members opens the spot of anyone offline too long. Copy code ad puts a line in the chat box for you to send.
- It starts turned off at every login and turns off when you leave the group. /fautoinvite or a key opens it; /fautoinvite on and /fautoinvite off turn it on and off. A Command Center tile shows ON, FULL or OFF.
- It's the same Auto invite as Fury's Guild Toolset's tab (it lives in LibFury now): one setting and one listener for both, so nobody gets two invites. Needs LibFury 2026.12.13.04.

## 2026.12.13.09
- **Auto deconstruct pop-up names every item:** one row per item with its icon, its name in its quality color, its type and trait, and its set name. Hover a row for the game's item tooltip. Longer lists scroll.
- **Untick to keep:** every row starts ticked. Untick any item to keep it this time; the button says how many will go (Deconstruct 7).
- **Buttons are Not now and Deconstruct,** matching the text (it said Cancel before). Esc is Not now.

## 2026.12.13.08
- **Fix: Meticulous Disassembly check.** It is a passive Craft star, not one you slot, so auto refine and auto deconstruct now check that it has all its points (50). The blocked line says how many points it has. The check is now called "Only with Meticulous Disassembly maxed".

## 2026.12.13.07
- **The writ wait is always on:** a writ for that craft always goes first, so auto refine and auto deconstruct wait at the station until its items are made. The "Wait for my writ for that craft" switches are gone.

## 2026.12.13.06
- **Writs go first, then auto refine and auto deconstruct** (the writ check, on): when a crafting writ for that station still has items to make, they wait at the station and start once the items are made, by you or a writ crafter addon. Before, they skipped that visit. The check is renamed "Wait for my writ for that craft".
- **Auto deconstruct leaves out crafted gear** (its own check, on): gear made by a player is never auto deconstructed, even when Select all is allowed to take it, so items made for a writ survive until you hand them in.
- **New: Also deconstruct from my bank** (off): auto deconstruct looks in your bank (and ESO Plus bank) too.

## 2026.12.13.05
- **Renamed:** the "Deconstruct select all" box is now "Deconstruct".
- **New: Auto deconstruct** (Quality of Life settings > Deconstruct, starts turned off). When you open a deconstruct screen that is ticked (a smithing station, an enchanting table or a deconstruction assistant), everything Select all would pick from your bag is deconstructed for you, a batch at a time, and a chat line says what went. Same leave-outs and locks as Select all.
- A pop-up asks first, with the count and the item icons (you can turn that off). It has its own best quality, Fine (green) to begin with, and never goes above Select all's.
- It waits unless Meticulous Disassembly is slotted, the craft's extraction passive is maxed, you have no writ for that craft and your bag has room. Each check can be turned off. When a check stops it, one "Auto deconstruct blocked" chat line says which.
- When auto refine runs too, it goes first. Auto refine no longer starts at a deconstruction assistant.
- If you have an addon that does this, turn it off so they don't conflict.

## 2026.12.13.04
- **New: Auto refine** (Quality of Life settings > Refine all, starts turned off). When you open a blacksmithing, clothing, woodworking or jewelry station, the raw materials of that craft are refined for you, a batch at a time, and a chat line says what was refined. Items you locked are left out.
- It waits unless Meticulous Disassembly is slotted, the craft's extraction passive is maxed, you have no writ for that craft and your bag has room. Each check can be turned off. When a check stops it, one "Auto refine blocked" chat line says which.
- **Leave out jewelry grains** (off): Terne, Iridium, Zircon and Chromium grains stay for you to refine by hand.
- If you have an addon that does this, turn it off so they don't conflict.

## 2026.12.13.03
- **Refine all has its own box** (Quality of Life settings > Refine all), so it no longer gets lost among the deconstruct settings. It shows at all four smithing stations; the deconstruct screen ticks and Keep the slot filled no longer touch it. Your setting stays as it was.

## 2026.12.13.02
- **Review fixes (ESOUI addon check):** the addon icon is now a compressed texture (4 KB instead of 16 KB; it looks the same). Two needless fallbacks in reading skill slots are gone. Nothing changes in what the addon does.
- **Needs LibFury 2026.12.12.08** (the current one). In Minion, update LibFury too.

## 2026.12.13.01
- **Deconstruct select all: more choices** (Quality of Life settings > Deconstruct select all). Everything new starts so that Select all works as before.
- **Show the buttons at:** a tick for each screen (blacksmithing, clothing, woodworking, jewelry, enchanting, deconstruction assistant). All start ticked.
- **New: Refine all** (starts turned off). A button on the Refine tab of the four smithing stations puts every raw material you have 10 or more of into the slot. You still press Refine.
- **New: List what was selected in chat** (starts turned off). Chat lines with a link of each item that went into the slot.
- **New: Also leave out** (each starts turned off): gear you can still trade with your group, bound, retraited, reconstructed, intricate and ornate gear.
- **Best quality to pick up** is now three settings: armor and weapons, jewelry, glyphs. Jewelry and glyphs follow armor and weapons until you set them.
- The settings and guide text no longer name other addons ("your item saver addon").

## 2026.12.12.32
- **New: Close motif books** (Quality of Life settings > Close motif books, starts turned off). When you learn a crafting motif from your bag, its book page closes at once and you are back in your bag. You still learn the motif. Other books from your bag still open.

## 2026.12.12.31
- **Fixed: Esc on Move my windows left the game windows' boxes up.** They now go away with the move screen, however you leave it. **Needs LibFury 2026.12.12.07.**

## 2026.12.12.30
- **Fixed: Done on Move my windows did nothing** (you stayed on the move screen). Done now ends it at once: everything locks and the settings open again. Typing /qol move a second time ends it too.
- **Needs LibFury 2026.12.12.06.**

## 2026.12.12.29
- **Move my windows: every window you can move, on one screen.** All the game's own windows that its Edit HUD (Esc menu, Beta) moves show as boxes too: compass, quest tracker, target, buffs, synergy, alerts, announcements, loot history, subtitles and more. A drop saves through the game's own Edit HUD, so both always agree. Right-click a game box to put it back where the game had it.
- **Game windows: shown / hidden** on the move banner shows or hides all the game's boxes, so the screen is less crowded. It remembers your pick.
- The Game windows button that opened Edit HUD is gone (no longer needed).
- **Needs LibFury 2026.12.12.04.**

## 2026.12.12.28
- **Move my windows: the game's trial pop-ups too.** The game's prompts (ready checks, votes, group invites, "Revive @name"), its revive bar and its death panel show as boxes while you move your windows. Drag one and the game's window goes there from then on. Reset places puts them back where the game had them.
- **Move my windows: all your Fury addons at once.** Windows of your other Fury addons unlock on the same screen (Tank Tools' crosshair icon, meter, Battle Box and taunt list; Command Center's strip), so you can place everything against each other.
- **Game windows** on the move banner opens the game's own Edit HUD for the game's other windows (compass, quest tracker, buffs and more).
- **Needs LibFury 2026.12.12.03.**

## 2026.12.12.27
- **Group frames: who has horn, from the game itself.** The horn icon shows on every member whose max magicka and stamina are raised right now, which is what a horn does. The game sends this for every group member (your own row too), so it needs no other addon and no list of buffs. A member out of range doesn't get the horn, so no icon: handy to see who was too far away.

## 2026.12.12.26
- **Group frames: who has horn, from your group tools addon.** The horn icon no longer uses a list of its own. It shows when a group tools addon that tracks horns (optional) says a member got a horn buff, and stays for as long as that buff lasts. Without such an addon there is no horn icon.

## 2026.12.12.25
- **Group frames: who has horn.** A member who has a War Horn buff right now (War Horn, Aggressive Horn or Sturdy Horn) gets the horn icon at the top right of their row, so you know not to cast yours. It goes away when the buff ends. The hover tip says how many seconds are left.

## 2026.12.12.24
- **Resource bars 25% smaller:** the frame, bars, text and the progress bar are all three quarters of their old size. They keep their top left corner where you placed them.

## 2026.12.12.23
- **Group frames: max health.** The health number on each row is now the member's max health (like 46.8k); the percent shows how full it is. The hover tip still has the exact current and max.

## 2026.12.12.22
- **Group frames: leader star.** The group leader's row shows the game's own leader star at its top right, and the hover tip says "Group leader".

## 2026.12.12.21
- **Group frames: hover tip.** With the cursor up, hover a member's row to see their @name and character name, class and role, CP or level, exact health (like 32,514 / 46,800) and the zone they are in.

## 2026.12.12.20
- **Group frames: nothing cut off.** In a group of 5 or more the percent was cut ("10...") and long @names ran into the CP. Every row now has two lines, as a small group already had: the @name on top, CP, health points and percent under it. The companion frame too.

## 2026.12.12.19
- **Group frames and companions show health points:** each row shows the member's health in points (like 32.5k) beside the percent. The trial rows and the companion frame are a little wider to fit it.

## 2026.12.12.18
- **Renamed:** Bind for the Set Collection is now **Stickerbook bind**, and Dungeon Finder A to Z is now **Dungeon A to Z**. Same switches, same settings; only the names changed.

## 2026.12.12.17
- **Back to the game after a callout:** the chest and heavy sack callouts and Who Pulled put their line in your group chat box. Once you press Enter to send it, or Esc to drop it, the cursor goes away and you play on. It used to stay up until you moved the mouse or pressed Esc again.
- **Side panel:** uses the same way back to the game. Needs LibFury 2026.12.12.01.

## 2026.12.12.16
- **Side panel:** after you pick an assistant, a companion, a role or the difficulty, the cursor goes away and you are back in the game (it stayed in cursor mode until you moved or pressed Esc).

## 2026.12.12.15
- **Chat windows:** they stay up with the Esc menu and the settings open too. They now follow your main chat: hidden only while it is minimized.

## 2026.12.12.14
- **Group frames, companions, resource bars, side panel:** they stay where you put them when they grow or shrink. The group frames you placed with 12 sample rows came back much lower with your one real row, because the place was kept by the middle of the window; it is kept by the top left corner now. Place the group frames and companions once more with Move my windows.

## 2026.12.12.13
- **Jump to links:** the top of Quality of Life settings has a "Jump to" row with the five groups (Combat, Gear and bags, Groups and dungeons, Upkeep, World and game). Click one and the page scrolls to that group. Each group heading has a **Back to top** link.

## 2026.12.12.12
- **Move my windows:** the group frames fill with 12 sample players (2 tanks, 2 healers, 8 damage, one of them dead) and the companions with 3 samples, so you place them at the size of a full trial.

## 2026.12.12.11
- **Clearer names for ten boxes:** Both bars is now **Skill bars**, Crux on skills **Crux counter**, Lock what I'm wearing **Armor lock**, Locked item confirmation **Auto confirm**, Open all and Fillet all **Containers**, Chest and heavy sack callout **Chest and heavy sack**, Pets and companions away **Dismiss pets and companions**, Delete mail notification **Mail notifications**, Looting while sneaking **Sneak auto loot**. Leave group notification and Large group notification are one box now, **Group notifications**. Your settings are the same.
- **Fillet all moved to Fishing:** the Fillet all button and Auto fillet are in the Fishing box. Fillet all has its own switch now, so the Open all and Fillet all buttons on the inventory screen turn on and off one by one. If you had them on, both stay on.

## 2026.12.12.10
- **Move my windows:** Done now locks the windows and opens the settings again (it only made a sound), and Esc does too. The banner is wide enough for its text and the Done button.

## 2026.12.12.09
- **Move my windows** (new, top of Quality of Life settings, also /qol move): one button shows every Quality of Life window you have turned on (action bar, group frames, companions, resource bars, side panel, stack tracker, LOG marker, survey list) at once, unlocked, so you can place them against each other. Settings close and the mouse cursor is on right away. Click Done or press Esc: everything locks and the settings open again. **Reset places** puts them all back where they first were (asks first).
- The eight separate "Move ..." switches are gone; any that was left on is off now.
- **Chat windows:** they stay up behind other windows (inventory, map, settings) like the main chat, instead of going away when a menu opens.

## 2026.12.12.08
- **Group frames and side panel:** changing your role while you are not in a group now shows at once (it stayed on the old role).

## 2026.12.12.07
- **Side panel:** the Assistant and Companion menus and the "which assistant" lists in the settings are in A to Z order.

## 2026.12.12.06
- **Side panel:** 30% smaller.

## 2026.12.12.05
- **Side panel:** the "which banker, merchant ..." lists in the settings show only the assistants you own. With one or none of a kind, its list is greyed out.

## 2026.12.12.04
- **Group frames:** new switch "Show when not in a group" keeps them on screen all the time; solo, your own row shows.

## 2026.12.12.03
- **Side panel:** fixed a UI error when you turn it on (new in 2026.12.12.02).

## 2026.12.12.02
- **Side panel:** four buttons instead of seven. **Assistant** opens a menu of the kinds you own (banker, merchant, ragpicker, armorer, smuggler); pick one to summon it. **Companion** (new) opens a menu of the companions you own. Both show the one you have out, and picking it again sends it away. Which banker, merchant and so on comes is still picked in the settings.

## 2026.12.12.01
- **Group frames** (new box in Quality of Life settings, starts turned off): tanks, then healers, then damage, each row with the role icon, @name, CP and health. Up to 4 in one column, trials in two columns of 6. Fade out of range, death sound, a dead member's bar turns black with a skull and "Dead". Can hide the game's group frames.
- **Group companions** (new box, starts turned off): every companion in your group with its owner's @name, level and health; solo, your own. Can hide the game's companion frame.
- **Resource bars** (new box, starts turned off): class icon, name and champion points on top; health, magicka and stamina with current / max and percent; a thin bar to your next champion point. Can hide the game's resource bars.
- **Side panel** (new box, starts turned off): buttons to summon your banker, merchant, ragpicker, armorer and smuggler (pick which one in the settings), set your group finder role, and switch normal or veteran.
- All four only show on the game screen, never in menus, and each can be moved ("Move ..." in its box). Nothing of them runs while they are off.

## 2026.12.11.09
- **Who pulled** now works the way the original Who Pulled did. It starts only when you go into combat, and the first damage report a group member shares through LibGroupCombatStats names the puller, with their role and the boss if there is one. Your own report is held back a little so it doesn't always win. The wait is learned from your fights. This fixes "Pulled by you" printing over and over while a group was still gathering. New switches: skip it when a tank pulled, only boss fights, hide "couldn't tell".

## 2026.12.11.08
- Who Pulled listens only to fights that involve you, your pets or your group while it waits for a pull, not to every fight nearby. Same answers, less work.
- Tidy, nothing changes in the game: removed one unused line.

## 2026.12.11.07
- **Chat windows look torn off your main chat:** the game's own chat tab on top, and your main chat's background color, faded and full opacity, and font size (Settings > Social). Change them and the windows follow the next time you hover them.
- **Right-click a chat window's tab** for the game's own tab menu for that tab: Create New Tab, Options (pick its channels) and the rest.

## 2026.12.11.06
- **Chat windows:** a chat tab you make while playing now shows in the Window 1-3 lists at once. Before, it only showed after a reload.
- **Chat windows:** the box now says to make the chat tabs first (right-click a tab of your chat > Create New Tab, then Options to tick its channels).

## 2026.12.11.05
- **Chat windows** (new box in Quality of Life settings, starts turned off): up to three extra windows, each showing one of your chat tabs, that you can move and resize. Keep, for example, Guild and Tells on screen next to your main chat.
- Each window is a **copy** of its tab: it shows the channels you picked for that tab in the game's chat options. The tab stays in your main chat, and nothing in the main chat changes, so chat addons keep working and their formatting (colors, timestamps) shows in the windows too.
- Item, achievement and name links work. You type in the main chat as usual.
- **History:** the last 3 hours of lines (pick 0 to 24) come back after a reload or login, 500 lines at most per tab, kept for each account apart.
- **Fade when idle** (on to begin with), **Lock windows**, **Reset window spots**.

## 2026.12.11.04
- `/qol fooddebug` says plainly whether it saw you eat the food for your current buff, and when Auto eat does nothing where you are (it's off, or set to Instances only and you're not in one). Before, it only said "nothing yet", which looked like it wasn't learning.

## 2026.12.11.03
- **Auto eat follows your food, it never picks one for you.** Before, with no food buff it ate the food this character ate last, so a character played as both tank and damage dealer could get the wrong food. Now: eat a food yourself, and when that buff gets low or runs out, the food that gives that same buff is eaten again. Eat a different food and it follows the new one.
- **With no food buff, Auto eat reminds you to eat** (a chat line) instead of guessing: on arrival, then every few minutes, 3 times at most after each load screen. The No food warning follows the same 3-time limit.
- **Instances only:** Auto eat forgets your food when you leave the dungeon or trial, so each run starts fresh. Food you ate just before going in still counts. **Everywhere:** it keeps your food until you eat something else.
- If it never saw you eat the food behind your buff, or that food is gone from your bag, one chat line says so. It never switches to another food.
- `/qol fooddebug` shows the buff Auto eat keeps up and with which food.

## 2026.12.11.02
- **Chat messages** (new box in Quality of Life settings): pick which chat lines Fury's addons print. **All my addons** sets All, Important only or None for every Fury addon at once; the line below it sets this addon on its own (Same as all addons, or its own pick). **Important notices as pop-ups** (starts off) also shows each important line as a small pop-up, even with chat set to None. Answers to a command you type or a button you click always show. Nothing changes until you pick: everything starts on All.
- **Chat lines** drop-down in the Food, Auto repair, Auto charge weapons, Pets and companions away, Fishing, Queue alert, Who pulled, Armory style, Research reminder and Riding reminder boxes: Same as the addon, All, Important only or None, for that feature alone.
- **Important:** out of food, repair kits, soul gems or gold, bag full while fishing, queue waiting, Who pulled, Armory refused, the reminders. **Minor:** receipts such as ate, repaired, charged, pets put away, bait swapped, queue accepted.
- **Needs LibFury 2026.12.11.04.**

## 2026.12.11.01
- **Leads window: same list controls as every Fury addon:** Show, Zone and Types are Fury drop-downs that read **Show: Can still find** with an arrow and have a ticked box in front of the pick. Types takes several ticks (groups are marked "(group)", no longer by color alone). Show lists All first, then A to Z.
- **Search box:** type part of a lead, zone, source or type to show only those leads.
- **Sort arrows:** the headings show the same sort arrow as every Fury list.
- **Needs LibFury 2026.12.11.01.**

## 2026.12.10.01
- **Fix: Armory style UI error when loading a build** ("Armory.lua:1055: function expected instead of nil", seen with the Imgakin Monkey pet). The cooldown check before using each saved collectible asked the game a question it doesn't have. It now uses the game's real cooldown check, so the build's pet, mount and other collectibles go back on without the error.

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
