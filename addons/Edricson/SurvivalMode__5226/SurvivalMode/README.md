[size=6][b]Survival Mode[/b][/size]
[i]by Edricson[/i] · License: MIT

Thematically inspired by the Skyrim survival mods, [b]not a port and not affiliated with any of them.[/b]

[color=orange][b]AI-ASSISTED ADDON.[/b][/color] Written with the help of an AI assistant (Claude) and tested in-game. Specific details that have not been independently confirmed are listed under "Known gaps" below.

Hunger, thirst and fatigue that drain over time (faster in extreme temperatures), meals you have to prepare yourself, five diseases cured by potions you brewed yourself, and a set of bars you can move and resize however you like.

[size=5][b]Dependencies[/b][/size]
[list]
[*][url=https://www.esoui.com/downloads/info7-LibAddonMenu.html][b]LibAddonMenu-2.0[/b][/url] - [b]Required.[/b] Settings panel.
[*][url=https://www.esoui.com/downloads/info1902-LibFoodDrinkBuff.html][b]LibFoodDrinkBuff[/b][/url] - [b]Required.[/b] Confirms that food/drink was really consumed.
[*][url=https://www.esoui.com/downloads/info4710-Frostfall.html][b]Frostfall[/b][/url] - Optional. Preferred temperature source.
[*][url=https://www.esoui.com/downloads/info4708-LibZoneTemp.html][b]LibZoneTemp[/b][/url] - Optional. Fallback temperature source.
[/list]

[size=5][b]Needs[/b][/size]
[list]
[*][b]Hunger[/b], [b]Thirst[/b], [b]Fatigue[/b], each 0-100. Natural rate (adjustable): hunger empties in 60 minutes, thirst in 45, fatigue in 90, then multiplied by the overall drain multiplier (default 1.25x).
[*]Temperature, combat, swimming and certain zones only ever [i]speed up[/i] the drain. Hot = thirst, cold = hunger and fatigue. Resting slows it.
[*]Eating restores hunger, drinking restores thirst. Harvesting a wild water node restores a little thirst.
[*]Warning messages at four bands (75 / 50 / 25 %). Optional gear penalties when a need is critically low.
[/list]

[size=5][b]The bars[/b][/size]
Hunger, thirst and fatigue and the items-held counter are [b]each their own window[/b].
[list]
[*][b]Move[/b] a bar by dragging it. [b]Resize[/b] it by dragging its edge, or with the width/height sliders in Settings > Status bars.
[*][b]Hide in combat[/b] hides all the bars while you fight.
[*][b]Lock bars[/b] freezes them. [b]Show icons[/b] can be switched off (the held counts then read F / D / P).
[*]The [b]items-held bar[/b] (no background) shows how many meals, drinks and potions you can still use, e.g. 2/5. Alternative view: [b]icons[/b], one per slot of your held limit - full icons for what you hold, greyed icons for free slots (2 of 3 food = 2 full + 1 grey). Icon view needs a held limit of 10 or less.
[*]The hunger/thirst bars show a lighter "ghost" segment for food still being digested; the fatigue bar shows where it will be after a minute of rest.
[*]"Reset bar positions and sizes" puts everything back if a bar gets lost off-screen.
[/list]
There is also an optional text window and an optional icon display (both off by default).

[size=5][b]Food, drink and potions[/b][/size]
[list]
[*]Only food/drink you [b]cooked yourself[/b] (or bought from an NPC, optional) restores hunger/thirst. Guild store, mail and trade food does nothing.
[*][b]Held items[/b]: you can hold up to N usable meals, N drinks and N potions at a time (one flat number, default 5, in Settings). Items beyond that don't count.
[*][b]Quality[/b] matters: a blue meal gives the base amount; white/green/purple/gold are adjustable multipliers (default 60 / 80 / 100 / 115 / 125 %). Food far below your level restores less.
[*][b]Fullness and digestion[/b]: food is absorbed over a few minutes; eating while nearly full restores less.
[*][b]Found food[/b]: food/drink you loot, steal or pickpocket counts as a small meal (default 35 % strength).
[*]Usable items are highlighted in your inventory and tooltips, and sorted to the top of the gamepad inventory.
[/list]

[size=5][b]Fatigue recovery[/b][/size]
All three need you to stay put and be out of combat:
[list]
[*][b]Standing still[/b] for a few minutes: slow recovery.
[*][b]Sitting[/b] (/sit emotes, or a real chair/bench): recovers in 1-2 minutes. The speed is adjustable separately for emotes and real chairs, never longer than 2 minutes.
[*][b]Sleeping[/b] (/sleep, /faint, /pray, beds): full restore, instant by default or gradual over up to 2 minutes.
[/list]

[size=5][b]Emotes[/b][/size]
The addon plays exactly two emotes, both for fatigue: a [b]yawn[/b] now and then while fatigue is at about 20% or lower, and [b]out of breath[/b] once when fatigue reaches 10%. Never in combat, mounted, in menus, or while sitting/sleeping. Can be switched off.

[size=5][b]Diseases[/b][/size]
Five diseases, each Mild / Moderate / Severe, with a screen tint:
[list]
[*][b]Frostbite[/b] - sustained cold. [b]Heatstroke[/b] - sustained heat.
[*][b]Mage's Bane[/b] (magic/fire/cold/shock damage), [b]Fighter's Bane[/b] (physical), [b]Thief's Bane[/b] (poison/disease) - rolled per hit taken.
[*][b]Cure[/b]: drink any potion you brewed yourself. Found or stolen potions work only some of the time (default 40 %).
[/list]
Contraction chances are adjustable. See the in-game Healer's Guide (/healersguide).

[size=5][b]Difficulty presets[/b][/size]
Easy / Normal / Hard buttons in Settings set drain speeds, the held-items cap, fullness rules, quality strength and rest times in one click. Everything can still be fine-tuned afterwards.

[size=5][b]Slash commands[/b][/size]
[list]
[*][b]/checkneeds[/b] (or the keybind) - quick status popups.
[*][b]/healersguide[/b] - opens the Healer's Guide in Settings.
[*][b]/survival zone[/b] - shows the zone id (for the hot/cold zone lists).
[*][b]/survival debug[/b] - lists the debug commands (credits, resetneeds, emptyNeeds, disease, ...).
[*][b]/survivaltooltips[/b] - tooltip diagnostics.
[/list]

[size=5][b]Known gaps[/b][/size]
[list]
[*]Dragon's Blood (Thief's Bane tier 3) is the only unconfirmed ingredient item id.
[*]Some Mage's Bane damage types (fire/cold/shock) are believed real but unconfirmed against a live client.
[*]EVENT_POWER_UPDATE's parameter order (stamina-exertion mechanic) is unverified.
[*]Dragging a bar's edge to resize it relies on the game's window resize handle; if your client doesn't offer it, use the width/height sliders instead.
[*]Hover tooltips on the bars may not appear in gamepad mode.
[*]"/pray" and "/kneelpray" stand in for "meditate", which has no ESO emote.
[/list]

[size=5][b]Credits[/b][/size]
[list]
[*][b]RolePlayNeeds - Tamriel Survival![/b] by [b]matheusbk2[/b]: the keybind naming convention and the inventory-seed-on-login idea were checked against its published source. No code was copied.
[*][b]No Interact[/b] by [b]Rhyono[/b]: the world-object "Sit" detection follows the same reticle/interaction technique. No code was copied.
[/list]

[size=4][b]Art credit[/b][/size]
The disease overlay images and the status icons (Hunger, Thirst, Fatigue, Frostbite, Heatstroke, MagesBane, FightersBane, ThiefsBane, Potion) were generated with AI image tools (Perchance AI generators, Google Gemini Image Creator) and edited/converted to .dds. They are not hand-drawn and not ESO assets.
