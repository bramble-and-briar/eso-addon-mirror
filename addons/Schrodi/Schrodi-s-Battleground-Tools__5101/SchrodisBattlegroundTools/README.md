# Schrodi's Battleground Tools

A battlegrounds addon: a more informative scoreboard and a faster way to queue.

## What it adds to the game

Scoreboard:
- Damage done, healing done and **damage taken** for every player (the game shows only damage and healing), in columns or the classic compact layout next to the score.
- **Class icons** and, optionally, every player's **max health**.
- Big lobbies (9v9, 6v6v6, 8v8) fit **without a scrollbar**.
- One name per row: @account, character name or both, your choice.
- Full names and exact numbers on hover.

Queuing:
- **Several battleground types at once** (the game queues one), remembered between sessions.
- **One-click buttons** for common queues, e.g. *4v4 Competitive* (solo and group versions together).
- **Auto requeue** after declining a ready check, and a **cooldown timer** until you may queue again.
- **Time in queue** on the HUD.
- Today's **bonus reward** and your battleground rank right on the queue panel.
- Buttons greyed out, with the reason, whenever the game wouldn't let you queue.

Elsewhere:
- **Veterancy** opens on your first unclaimed reward instead of ranks 1-10.
- The bank's **currency window** opens on Tel Var Stones in Imperial City and Alliance Points in Cyrodiil (the game falls back to gold after every reload).
- The game's own Battlegrounds screen **remembers the last mode** across reloads.

Everything can be turned off in the settings.

## Credits and history

Inspired by **[Better Scoreboard](https://www.esoui.com/downloads/info3182-BetterScoreboard.html)** by **M0R** (@M0R_Gaming), which added damage, healing and class icons to the battlegrounds scoreboard and a multi-queue selection. This addon started as a visual patch for Better Scoreboard's scoreboard, grew into a standalone addon and is now a complete rewrite: it contains no code from Better Scoreboard. Remembering the mode on the built-in Battlegrounds screen is an idea from *BattlegroundModeSaver*.

Better Scoreboard isn't needed. If it (or its fork, Miracle's Better Scoreboard) is enabled, this addon notices and leaves the scoreboard to it: none of the scoreboard features below, and their settings greyed out; queuing and everything else work as usual. BattlegroundModeSaver should be disabled: it hooks the same game controls, and this addon does what it did.

## Scoreboard

![Scoreboard in a 6v6v6 match](../_screenshots/SchrodisBattlegroundTools/SchrodisBattlegroundTools-scoreboard.png)

- **Damage done, healing done and damage taken** for every player, plus **class icons**. Three ways to show them (setting):
  - **Separate columns** (default): the game's own columns after Assists (damage taken in place of the game's flags column), with a narrower medal score column so K sits closer to the score.
  - **Legacy**: all three in a smaller font right of the medal score, stacked, or staggered (damage above healing, damage taken right of them); the window is narrower. Hover the Medal Score header for what's what.
  - **Off**: the game's own columns, as the game shows them.
- **Max Health** (option, off by default), in an "HP" column left of the names: your team's is always current; an enemy's only refreshes while they're under your reticle, and until then shows the last value seen (dimmed).
- **Show damage taken** can be turned off: then only damage and healing, and in the separate-columns layout the game gets its flags column back.
- Column icons tinted like their numbers, with a shield for damage taken. Hover a column header (K, D and A included) for its full name, or a player's row for the exact numbers.
- **Big lobbies fit without a scrollbar** (9v9, 6v6v6, 8v8). The list grows with your screen height, and if that's still not enough, rows are packed closer together.
- **One name per row**, chosen by the setting below (by default, the game's own "Prefer character names" setting).

## Queuing

![Multi-queue panel](../_screenshots/SchrodisBattlegroundTools/SchrodisBattlegroundTools-queue.png)

A multi-queue panel in the Group & Activity Finder. By default it **replaces the Battlegrounds panel** (the entry keeps its name and icon); with that setting off it's a separate **Battleground Queue** entry right after Battlegrounds.

- **Queue several battleground types at once** with checkboxes. Your selection is remembered between sessions. The list updates by itself when a queue unlocks or a weekly event starts or ends.
- **Quick buttons** such as *4v4 Competitive* or *Big Team Battles* above Join Queue: one click selects the solo and group versions of that queue and joins.
- Your **battleground rank** and XP bar, as on the Battlegrounds screen.
- **Bonus rewards** under the list: whether today's daily bonus reward is still available (it's shared by all battlegrounds, not tied to one queue) and what the reward is.
- **Auto requeue** *(off by default, resets on every reload)*: click the "Auto requeue: On/Off" line above the Finder's "Status" to switch it. If you decline a ready check, you are queued again for the same battlegrounds once the cooldown is over. A ready check that times out, or leaving the queue yourself, never requeues you.
- **Cooldown timer**. After declining or missing a ready check, the Finder's "Status: Queued" text shows how long until you're allowed to queue again, and the Join Queue button stays disabled until then.
- **Time in queue on the HUD**: the game's activity tracker shows e.g. *Queued for 10:45*.

  ![Time in queue on the HUD](../_screenshots/SchrodisBattlegroundTools/SchrodisBattlegroundTools-tracker.png)

The buttons and checkboxes are disabled whenever the game wouldn't let you queue anyway: already queued, mid ready check, using the Group Finder, or on cooldown. A button whose queues are all locked (e.g. in Imperial City while carrying Tel Var Stones) is greyed out with the reason as its tooltip.

If you prefer the game's own Battlegrounds screen (turn off *Replace the Battlegrounds panel*), it **remembers the last selected mode** across reloads (account-wide).

## Veterancy

The Veterancy screen opens on the page with your **first unclaimed reward** (or the next rank to earn) instead of ranks 1-10, and on the last page once everything is claimed. Can be turned off.

## Bank currency

The bank's **Withdraw / Deposit Currency** window opens on the currency for the zone you're in: **Tel Var Stones** in Imperial City (sewers included), **Alliance Points** in Cyrodiil, **gold** everywhere else. The game itself remembers the currency you picked last only until the next reload, then it's back to gold. Keyboard UI. Can be turned off.

## Settings

*Settings → Addons → Schrodi's Battleground Tools*, `/sbt` or the cog next to the veterancy bar on the queue panel (needs LibAddonMenu-2.0; without it everything runs with the defaults)

- **Replace the Battlegrounds panel** (on). Takes effect after a reload.
- **Time in queue on the HUD** (on).
- **Remember last battleground mode in vanilla finder** (on).
- **Show quick queue buttons** (on).
- **Veterancy: open on the first unclaimed reward** (on).
- **Bank: currency for the zone you're in** (on).
- Colors for Competitive, Standard and event queues (purple: every other queue, e.g. weekly formats).
- Scoreboard (greyed out while Better Scoreboard or Miracle's Better Scoreboard is enabled):
  - **Player name display:** game setting, @account, character name, or both, in either order.
  - **Damage, healing and damage taken:** separate columns (default), legacy (stacked or staggered) or off. Takes effect after a reload.
  - **Show damage taken** (on). Off: only damage and healing; in the separate-columns layout the third column goes back to the game (flags). Takes effect after a reload.
  - **Max Health column** (off).
  - Colors for the damage, healing, damage taken and max health numbers.

All settings are account-wide and apply immediately, except replacing the Battlegrounds panel, the damage / healing display and showing damage taken.

## Changelog

See [changelog.txt](changelog.txt).
