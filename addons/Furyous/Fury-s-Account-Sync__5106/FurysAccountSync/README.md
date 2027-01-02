# Fury's Account Sync

<!-- md-only -->
**Set up one account. Your others copy it.**
<!-- /md-only -->

Got more than one account on this PC? Setting up each one the same way takes forever. Account Sync does it for you. You set up one account the way you like it. Your other accounts copy it: game settings, keybinds, chat look, addon settings and where your windows sit. You pick what. Nothing changes on any account until you say so there.

**Video tutorial:** see how everything works in my video. [Watch it on YouTube](https://youtube.com/live/HGjhkhiogR4).

## What you need

You need two small libraries. They are free, and the addon won't load without them. In Minion, search for each one and install it.

- [LibAddonMenu-2.0](https://www.esoui.com/downloads/info7-LibAddonMenu.html) (version 43 or newer). It makes the settings page.
- [LibFury](https://www.esoui.com/downloads/info5161-LibFury.html) (2026.12.29.08 or newer). It holds the look, pop-ups and settings windows that all Fury addons share.

The addon is made for keyboard and mouse. It is not built or tested for gamepad mode.

## Your first ten minutes

1. Install the addon and the two libraries on this PC. Every account on this PC uses the same addon folder, so you only do this once.
2. Log in on your **main account**: the one the others should look like.
3. Type `/fas` and press Enter. The window opens, and the first time the **Start here** guide opens too. Follow it.
4. Press **Make this account the main**, then **Take snapshot**. A snapshot is a saved copy of the main's setup.
5. Log out. Log in on another account and type `/fas`. The window lists exactly what would change (**Show changes** works the list out again). Nothing has changed yet.
6. Happy with the list? Press **Apply to this character**.

That's it. To have later changes follow by themselves, click **At login** on that account until it says **Ask me** or **Automatic**.

## The Start here guide

Start here is a short guide with the addon's real switches in it. What you set in the guide is really set. It has 7 steps and takes about 2 minutes.

- It opens by itself the first time you open the `/fas` window.
- **Back**, **Next** and **Skip** are at the bottom. **Skip** closes the guide for good, the X closes it for now. Click a dot to jump to any step.
- Nothing changes on any account until you say so there. The automatic snapshot is tagged **(suggested)** as a good first try; it stays off until you click it. Only the safe things to copy are ticked to begin with: the game settings pages, keybinds and chat look.
- The last step shows what is on and what is off.
- The first and the last step have a button for the intro video.
- Want it again? Click **Start here** in the window's title bar, or type `/fas start`.

The 7 steps:

1. **Welcome to Fury's Account Sync**: More than one account on this PC? Set up one the way you like it. The others copy it.
2. **Pick your main and take a snapshot**: The main account is the one the others should look like.
3. **What to copy**: Tick what your other accounts copy from the main. These are the safe ones.
4. **The two careful ones**: These two can do more, so they start unticked. Each one ends with a reload, and a pop-up asks first.
5. **Copy it on another account**: Log in on another account. Look at what would change. Then copy.
6. **If something goes wrong**: Don't panic. You can get things back.
7. **You're set**: Good work. Here is where you stand.

## How it works

Every account on the same PC shares this addon's saved file. Your main account takes a snapshot of its setup. Your other accounts copy it when they log in.

- On the main, the window tells you when something changed since the last snapshot, so you know when to take a new one. Or turn on **Take a snapshot automatically** and forget about it. It takes a fresh one every time you log out, reload or change zones.
- On the main, the window also lists your other accounts and whether they have the newest snapshot.
- On another account, the window lists exactly what **Apply** would change on the character you're on. **Show changes** works that list out again. Look first, then copy.
- The game keeps settings, keybinds and chat colors **per character**. So each character copies once. With **Automatic**, that happens by itself the first time each character logs in after a new snapshot.
- After copying, the window lists what was copied, and anything the game didn't accept.
- With Stealth mode on (one switch for all Fury addons, in Fury's Command Center), accounts you chose to hide read "Hidden" in the window.

**At login** (on each of your other accounts):

- **Off:** nothing happens by itself. Open `/fas` and press Apply when you want.
- **Ask me:** at login the window opens, shows what would change, and waits for you.
- **Automatic:** at login it copies by itself, once for each character.

## What it can copy

Tick what to copy in Account Sync settings > 3. What to copy.

- **The game's Settings pages:** Gameplay, Camera, Interface, Nameplates, Social, Combat and Accessibility. Each page can be ticked on its own.
- **Keybinds**, including addon keybinds. An addon's keybind is copied once that addon is turned on for the account.
- **Chat look:** chat colors, chat text size and how far the chat window fades.
- **Addon settings** (starts off): the main's settings for every ticked addon that is turned on for the account. Things like options, colors and window spots. An addon's stats, logs and collected data stay as each account has them. Addons that only hold data (inventories, knowledge, guild history and the like) are never touched.
- **Chat window, meters, quest tracker and HUD** (starts off): where the game's chat window, frame rate and ping meters and quest tracker sit, and the HUD windows you moved in the game's own HUD editor (the action bar, health bars, buffs, group frames and the like).

Graphics and sound aren't copied, because every account on the same PC already shares them.

Copying addon settings or window spots ends with a UI reload. That's what makes the addons load them. A pop-up asks first. If you press Cancel, they load at your next reload or login.

**HarvestMap** is copied too: which pins show, the filters, sizes and colors. It needs "account-wide settings" turned on in HarvestMap on the main. Its gathered pin locations are not touched.

## Careful with addon settings

**Copying addon settings can break an addon.** Some addons keep things that belong to one account or one character in with their settings. So go slow:

1. In Account Sync settings > 4. Which addons, tick one addon.
2. Copy it, then check that addon in game.
3. All good? Tick the next one.

Only a small set of well-known addons is ticked to begin with. **Tick starter set only** goes back to that. **Untick all** unticks everything.

An addon that isn't on the list is left alone. In Account Sync settings > **Addons that aren't on the list** you can add one by the name it saves its settings under. Then everything it keeps for the whole account is copied, data included, so only add addons that hold settings.

**Fury's Guild Toolset** is on the list (as FuryGMT_SV) and ticked to begin with. Its settings are copied: switches, ads, messages, limits and window spots. Each account keeps its own guild records (history, raffles, applications, bank alerts), its own list of guilds to get alerts from (unless you turn on copying it under What to copy), the Guild rules of guilds your main isn't in, its own choice of whether a report opens at login, and its own choice for what acts by itself: auto-demote, raffle confirmation mails sent automatically and welcome mails sent without a click. Fury's other addons need no copy: they already keep one set of settings for every account on the PC. Only the in-game copy does this; the Windows tool leaves Fury's addons alone.

## Your main account's characters

The game keeps keybinds, game settings and where the chat window sits separately for each character. So a key or setting you change on one character is missing on your others. Three switches in Account Sync settings > 1. Main account fix that on your main account. All start off. They help even if you have only one account: make it the main and take a snapshot first.

- **Same keybinds on all this account's characters:** every other character on the main account takes the main character's keybinds when you log in on it, game and addon keys alike. Set your keys on the main character. `/fas keys` copies them right away.
- **Same chat and meter spots on all characters:** every other character on the main account takes the main character's chat window place and size, frame rate and ping meter and quest tracker when you log in on it. A pop-up asks to reload the UI so they show. `/fas windows` copies them right away.
- **Same game settings on all this account's characters:** every other character on the main account takes the main character's game settings and chat colors, text size and fade when you log in on it (Loot History, for one). It follows the pages ticked under 3. What to copy. No reload needed. The **Copy settings here** button or `/fas game` copies them right away.

The main character is the one you last pressed **Take snapshot** on. Automatic snapshots only come from it.

## Settings profiles

Want one setup for playing and another for recording? Save the game's own settings under a name and switch between them. It works with one account too, and no main account is needed.

1. Type `/fas` and click the **Profiles** tab.
2. Type a name, tick what the profile holds and press **Save and switch to it**. How things are at that moment stays your normal setup. Then set the game up the way you want it and press **Update** to keep it in the profile.
3. Later, choose the profile and press **Switch**. **Back to normal** puts this character back exactly as it was before you left your normal setup.

- **What a profile can hold:** game settings, keybinds, chat look, window spots and sound. Window spots and sound start unticked. Video settings are not part of it. Other addons' settings are not touched.
- **What is different** lists what differs between two profiles, or between a profile and your normal setup, setting by setting. The column **Changes for** says whether a setting changes for this character, for every character on the account or for the whole PC. Mouse, camera and sound settings are shared by every account on the PC, for example.
- A switch works on the character you're on. **Update** saves how the game is set up now into the chosen profile. It asks first, with the profile's name.
- **Syncing waits** on every account on this PC while a character is on a profile, so a recording setup never ends up on your other accounts. It goes on after **Back to normal**. Your other characters get a chat line about it at login, if they would have copied or saved something.
- **One game window while a profile is on.** The game keeps an addon's saved data in memory and writes all of it back. So a second window that was open before the switch can overwrite your saved normal setup.
- If the window spots differ, a switch ends with a UI reload. A pop-up asks first. The chat windows and Loot History of **Fury's Quality of Life** move at once, for every account on this PC.

## If something goes wrong

- **Undo addon copies** (Account Sync settings, or `/fas undo`) puts back the addon settings and window spots this account had before it first copied. It works for a week after that first copy.
- **Undo one addon:** type its name in the box in the same place, or `/fas undo NAME`. Only that addon goes back, and it is unticked.
- **Make a report line** (Account Sync settings > If something goes wrong, or `/fas report`): one line to copy and paste into a comment on ESOUI, with what went wrong. It holds no account or character names.
- The **Windows tool** can also restore a backup.

## If you already use a settings sync addon

Have another addon that syncs settings between accounts? Turn it off so the two don't conflict.

Compatibility note: if you have another addon that syncs account settings, turn it off, or turn off its sync option. Such an addon puts its own saved settings and keybinds back after every login. On the main, that can erase a change before the snapshot is taken, and this addon warns you there. On an account that copies the main, it undoes the copy, so this addon copies nothing there while it is on, and says so.

## Character builds (moving to Fury's Armory Toolset)

Character builds are moving to [Fury's Armory Toolset](https://www.esoui.com/downloads/info5236-FurysArmory.html), which does builds better. With Fury's Armory Toolset on, your builds are brought over to it as shared builds and this part steps aside. Your saved builds here are never changed.

Without Fury's Armory Toolset, turn on **Character builds** in Account Sync settings to get a builds section in `/fas`:

- **Save build** saves this character's front and back skill bars, champion stars, quickslot wheel and worn gear under a name.
- **Load build** puts a saved build on the character you're on, out of combat. Every account on this PC can load it.
- Tickboxes choose what gets loaded: skill bars, champion stars, quickslots, gear. Gear starts off. It is put on from the character's bag. A piece of the same item, trait and quality counts.
- **Show as text** turns a build into one line of text to copy with Ctrl+C. **Add from text** adds a build pasted into the same box.
- Anything that doesn't fit is skipped and listed: another class's skills, skills not unlocked yet, champion stars not unlocked, items not in the bag, mementos or mounts not owned. If the character has a different morph of a skill, its own morph is slotted. Points spent in skills and champion trees are not changed.

## The Windows tool (optional)

A separate Windows tool copies addon settings with the game closed. Use it for addons that aren't turned on for an account or aren't on this addon's list, and when you want a full backup first. Get it from **Get the Windows tools** in Account Sync settings > Windows tools, or from the link on the ESOUI page. It backs up first, shows exactly what will change, never copies addon data (inventories, knowledge, guild history and the like), and can undo.

## It only changes what you tell it to

Copying addon settings starts off. Once you turn it on, it copies when you press **Apply**, or by itself at login only on an account where you set **At login** to **Automatic** yourself. It only ever changes other addons' saved settings, never their code. The Windows tool does nothing unless you run it.

## Settings

Open them with the gear in the window, or Settings > Addons > Fury's Account Sync, or `/fas settings`. Each part has its own box. Click a box to open it. The first four are in the order you set them up.

- **1. Main account:** make this account the main, automatic snapshot, same keybinds, same chat and meter spots and same game settings on all characters.
- **2. This account:** what happens at login when the main has a newer snapshot.
- **3. What to copy:** game settings pages, keybinds, chat look, addon settings, window spots.
- **4. Which addons:** a tickbox for each addon whose settings can be copied.
- **Undo addon copies**, **Addons that aren't on the list**, **Character builds**, **If something goes wrong**, **Windows tools**, **Chat messages** and **Theme** (Fury's theme or the ESO theme).

## Commands

- `/fas` open the window
- `/fas start` the Start here guide
- `/fas guide` how it works, on one page
- `/fas snapshot` take a snapshot (main account)
- `/fas apply` copy the main's snapshot to this character
- `/fas keys` on the main account: give this character the main character's keybinds
- `/fas windows` on the main account: give this character the main character's chat window and meter spots
- `/fas game` on the main account: give this character the main character's game settings and chat look
- `/fas profile NAME` switch this character to a settings profile
- `/fas normal` go back from the profile to your normal setup
- `/fas undo` put back the addon settings and window spots the account had before it copied
- `/fas undo NAME` put back one addon's settings and untick it
- `/fas report` one line to paste into a comment when something goes wrong
- `/fas settings` or `/fassettings` open the settings
- `/fas help` list the commands

**Key:** press Esc, click **Controls**, then click **Fury's Account Sync**. There you can set a key to open the window. It starts with no key.

## Optional: Fury's Command Center

With [Fury's Command Center](https://www.esoui.com/downloads/info5131.html) installed, this addon adds two tiles to the Command Center strip: accounts out of sync (on from the start), and when you last synced.

## Saved data

`SavedVariables\FurysAccountSync.lua`. One file shared by every account on this PC. Nothing leaves your PC.

## More from Fury

- [Fury's Armory Toolset](https://www.esoui.com/downloads/info5236-FurysArmory.html): more builds than the armory has slots: unlimited variations of skills, bars, attributes, gear and champion points, loaded with a step-by-step checklist.
- [Fury's Character Toolset](https://www.esoui.com/downloads/info5078.html): every character on one board: skill lines, crafting, research, daily writs, wallet and gear.
- [Fury's Command Center](https://www.esoui.com/downloads/info5131.html): a small strip of live counts from all your Fury addons (applications, bank alerts, writs, bag space and more), and one window with a card for each.
- [Fury's Guild Toolset](https://www.esoui.com/downloads/info5063.html): an officer's toolkit: bank alerts, member and inactivity reports, trader week totals, raffles, event sign-ups and recruiting.
- [Fury's Inventory Toolset](https://www.esoui.com/downloads/info5099.html): every item you own in one list, across all your characters, the bank and your houses, with export to Excel.
- [Fury's Quality of Life](https://www.esoui.com/downloads/info5115.html): small comforts for everyday play: Select all when you deconstruct, a fishing bite alert with the right bait, a queue alert and a lock for everything you wear.
- [Fury's Tank Toolset](https://www.esoui.com/downloads/info5134-FurysTankTools.html): for tanks: a warning when your target isn't taunted, a taunt list with timers, a meter, a page with your mitigation against the caps, and a full breakdown of every fight you can save.

All free on ESOUI and in Minion.

## Disclaimer

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.
