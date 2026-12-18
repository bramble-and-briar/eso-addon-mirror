# Fury's Tank Tools

This addon's code was written with the assistance of an AI coding assistant (Claude by Anthropic), working from my designs and instructions. I test every release in game on my own characters before it goes up, and I maintain it. Please report any problem in the comments.

**Keyboard and mouse:** made for the keyboard and mouse interface. It is not built or tested for gamepad mode. The Major and Minor buff lines of fight details, the set cooldowns of the Timers box and the set cooldowns of the Qualification test and the mundus line on page 2 of its card read English names, so they need the English game client.

Requires: LibAddonMenu-2.0. In Minion, search for LibAddonMenu-2.0 (Minion 3 does not install libraries for you).

**Also requires:** [LibFury](https://www.esoui.com/downloads/info5161-LibFury.html) (2026.12.12.08 or newer), the shared library of all Fury addons: their look, pop-ups and settings pages. In Minion, search for LibFury (Minion 3 does not install libraries for you). Without it, this addon will not load.

**Also requires:** [LibFoodDrinkBuff](https://www.esoui.com/downloads/info1902-LibFoodDrinkBuff.html) by Scootworks and Baertram, to name your food on page 2 of the Qualification Card. In Minion, search for LibFoodDrinkBuff.

**Video tutorial:** new to Tank Tools? See how everything works in my video. [Watch it on YouTube](https://youtube.com/live/JoKIYP2f_t8).

**Guided setup: Start here.** You don't need to read this whole page to get going. On a new install, the Start here guide opens with the tank page the first time and takes you through setup in 6 short steps, one at a time. You can go Back, Next or Skip at any point.

- The switches in the guide are the real ones. What you set there is set.
- Nothing turns on by itself. A few switches are tagged (suggested) as a good first setup, but each one is your own click.
- The steps: the crosshair warning, the taunt list, the tank meter (with a Move my windows button to place things on screen), the fight numbers and the Battle Box, and what your screen is telling you.
- The last step lists what you turned on and links the video tutorial. Move my windows locks everything again when you click Done or press Esc.
- Already using it? Click **Start here** on the tank page, or type `/ftank start`.

Tools for tanks. Everything starts turned off.

- Tank page: your mitigation with the gear you wear now, not blocking and blocking, what a 100,000 hit becomes, the caps (33,100 resistance, 90% block), effective health, block sustain, your defensive buffs, the debuffs on your last target, a summary of your last fight, and a gear compare.
- Qualification test (/ftank test): hold the boss in veteran Asylum Sanctorium for 10 minutes, alone, with your taunt up the whole time and without dying, and get a Qualification Card (Basic, Advanced or Expert) to screenshot and paste in Discord. Nothing runs until you press Start. /ftank verify CODE @account checks a card. Page 2 of the card shows your tank stats from the test: defense, fight numbers, taunt uptime per taunt skill and your other uptimes, skills, gear, champion stars, mundus and food, with one Copy for Discord post that sums it all up. Keep up to 5 of your best cards; My cards (/ftank cards) lists them.
- Crosshair warning: an icon near your crosshair says the enemy you are looking at is in the fight (aggroed on anyone) but not taunted.
- Battle Box: a small box of its own with live fight numbers: fight time, taunt uptime, block uptime, average health/stamina/magicka, damage taken and healing in (total and per second), shielded, hits blocked, biggest hit, and optional debuff uptimes on your target.
- Fight details on the tank page: a fight graph, hits split by kind, damage by attack and by enemy, big hits, deaths, who healed you, resources, taunts a minute and casts, times you were stunned and broke free, synergies taken, kill or wipe, your sets' effects (read from your gear) and Major/Minor buffs on your group. Name a saved fight, or post a summary to chat.
- Saving fights: save a fight by hand from the tank page (up to 50, kept until you delete them), with every number, the boss, zone and date. Optional: hold your last boss fight until the next one, and keep your last few fights (boss fights only or all).
- Taunt drops: your last fight lists every time your taunt fell off a mob before you taunted it again, with the fight time, the mob and how long it stayed down. The fight graph has a taunt strip under it.
- Timers box: time left on the debuffs you put on the boss (a red "off" when one dropped), Off Balance with its immunity on one bar, and your proc sets' cooldowns ("ready" or seconds).
- Combat warning: a big Block, Dodge or Interrupt word when the game gives that combat tip, in place of the game's small one. Your pick of size, place, sound and how many times it plays. Needs the game's Active Combat Tips setting on.
- Missed blocks: counts the big hits you took without blocking in a fight. You pick what counts as big, as a % of your max health.
- Taunt list: one row per mob you taunted, with time left, taunt counter and immunity, an optional count of mobs ready for an Update 52 area taunt, and an optional sound (your pick of the game's sounds) when a taunt has 5 seconds left.
- Tank meter: physical and spell resistance against the cap, block mitigation and cost, and stamina and magicka regen with a red "Stopped" when a regen is at 0.
- Settings for all your characters or one: each character can use the shared settings or its own (starting as a copy of the shared ones).

Type /ftank in game for the tank page. The first time, a short Start here guide opens with it and walks you through the first setup with the real switches in it; /ftank start brings it back, and /ftank guide opens the page on what each feature does.

## License

License: PolyForm Noncommercial 1.0.0.
