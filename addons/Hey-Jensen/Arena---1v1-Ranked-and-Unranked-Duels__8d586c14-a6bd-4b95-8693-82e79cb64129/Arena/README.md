# Arena — 1v1 Ranked & Unranked for ESO

Arena adds an **Arena** page to the Group menu (right under Battlegrounds, the same way
Better Scoreboard adds its page). From there you queue for a 1v1 duel against another
Arena player:

| Queue | Format | Rating |
|---|---|---|
| **Ranked** | Best of 3 duels | Elo rating, tiers, leaderboard |
| **Unranked** | Best of 1 duel | No rating change (record only) |

Both players need Arena installed.

---

## How it works (no server needed)

ESO addons can't use the internet, so Arena uses two systems that are already in the game:

1. **Matchmaking: the Group Finder.** When you queue, Arena searches the Group Finder
   for 2-player *Custom* listings called "Arena 1v1 Ranked" / "Arena 1v1 Unranked".
   - If someone suitable is waiting, Arena applies to their listing.
   - If not, Arena opens a listing for you and waits for an opponent.
   - Each listing description and each application carries a small tag such as
     `[AR1:R:1512:12:3:1765900000]`. The tag holds the protocol version, mode, rating,
     wins, losses and queue time, so both sides can pick a fair opponent.
   - Ranked only matches players within ±200 rating. That window widens by 100 every
     30 seconds you wait, up to ±1000.
   - If two people both open listings, the one who queued later joins the earlier one,
     so nobody waits forever.
2. **The match: duels.** Once the two players are grouped:
   - The player who joined ("seeker") is sent to the host with *Travel to Player*. That
     drops them at the nearest wayshrine; the host shows on their compass and map.
   - When you're close, the host's Arena sends the duel challenge and the seeker's
     Arena accepts it. Both are automatic and can be turned off in Settings.
   - Each duel is one round. Both clients read the game's own duel result, so both
     keep the same score.
   - After the last round, ratings, history and the leaderboard update, and both
     players leave the group.

### Rules
- You must be **solo**, in an **overland zone**: not Cyrodiil / Imperial City, a
  battleground, a house or a dungeon. You also can't be in the Activity Finder queue.
- Leaving the group or forfeiting **after the first duel has started** counts as a loss.
  Before that, the match is just cancelled with no rating change.
- An opponent who stays offline for 90 seconds forfeits.
- If no duel starts within 5 minutes, the match is cancelled.

### Rating
- Everyone starts at **1500**. The K-factor is 40 for your first 10 ranked matches,
  then 24. A win always gains at least 1 point.
- Tiers:

| Tier | Rating |
|---|---|
| Bronze | below 1300 |
| Silver | 1300+ |
| Gold | 1450+ |
| Platinum | 1600+ |
| Diamond | 1750+ |
| Grandmaster | 1900+ |

- Your first 5 matches show as *Placement*.

### Leaderboard
- The Leaderboard tab lists every Arena player your client has seen: lobbies found
  while queueing, applicants while hosting, and opponents you actually played.
- "Played against" filters to opponents only.
- Ratings are **reported by each player's own Arena addon**, so this is a community
  ladder, not a verified one.
- `Data/LeaderboardData.lua` is a placeholder for a future global snapshot. A companion
  app could fill it from a website.

### Official ladder sync (new in 0.3.0)

The website ladder is separate from the in-game community ladder above, and it is
**authenticated**: a result only counts there if it carries a code that was created
inside the game, by the addon, after a real duel.

- **Auto-registration, no manual keys.** The first time Arena 0.3.0 runs, the addon
  generates a secret identity key for your account, in game, from local randomness.
  Nobody adds you by hand, nobody issues you a key, and there is nothing to type in.
  The key lives only in your SavedVariables; `/arena sync` shows your sync status
  (it never shows the key itself).
- **Duel codes.** When a match finishes, the addon builds one short record of the
  match (both accounts, winner, round score, zone) and signs it with your key. That
  signature is the duel code, and the same code is stored on the match in your
  History. Your opponent's addon signs the same record with *their* key. The server
  only counts a match when both players' reports arrive with matching records and
  valid codes from both sides.
- **The companion just carries the file.** ESO addons can't use the internet, so
  Arena Companion reads your SavedVariables after a `/reloadui`, a logout or a zone
  change (that's when the game writes the file to disk) and uploads the queued
  records. Playing without the companion is completely fine (see below); your
  matches simply stay local until a companion uploads them.
- **Hand-posted results are not accepted.** A result typed into a form, posted in
  chat or sent to the website by hand carries no in-game code, so the server rejects
  it. That is deliberate: it is what stops someone who never opened the game from
  inventing players and matches.
- **Farming the same opponent stops paying.** On the official ladder the server
  pays full rating for your first match against the same opponent each day, half
  for the second, a quarter for the third, and nothing after that, and a rolling
  7-day cap stops a pair of accounts from trading rating all week. Queueing the
  same person for fun or practice still works exactly as before; it just stops
  moving the official rating.

**The addon is fully playable without the companion.** Queueing, matchmaking,
duels, your local rating, history and the in-game leaderboard all work exactly as
they did in 0.2.0 with no companion installed. The companion only matters if you
want your results on the official website ladder.

---

## Using it

**On console (PlayStation 5 / Xbox Series X|S):** install **Arena** from the in-game
Add-Ons menu: Options, Add-Ons, Browse Add-Ons, find Arena, Install. There is no zip
to unzip and no AddOns folder on console. The Arena page lives in the keyboard Group
menu, which console does not have, so on console play with the slash commands below
(`/arena ranked`, `/arena unranked`, `/arena status`) and the HUD, which work in
gamepad mode. Console players get the full in-game game (queues, duels, rating,
local leaderboard); the official website ladder needs the Arena Companion app on a
PC, which cannot read a console's saved data, so console results stay in game only.

**On PC/Mac:**

1. Enable **Arena** in the in-game AddOns menu, then `/reloadui`.
2. Open the Group & Activity Finder and click **Arena**, or type `/arena`.
3. Click **Queue Ranked** or **Queue Unranked**. A small HUD shows the queue and match
   status, and you can drag it anywhere.

| Command | What it does |
|---|---|
| `/arena` | Open the Arena page |
| `/arena ranked` / `/arena unranked` | Join a queue |
| `/arena leave` | Leave the queue, or forfeit/cancel the current match |
| `/arena status` | Your rating and what Arena is doing |
| `/arena sync` | Sync identity and outbox status (informational only; never shows your key) |
| `/arena travel` / `/arena duel` | Travel to, or challenge, your opponent manually |
| `/arena hud` | Show / hide the HUD |
| `/arena demo` | Preview the HUD and announcements (nothing is queued or recorded) |
| `/arena debug` | Print what the matchmaker is doing |
| `/arena resetstats` | Wipe your rating and history (asks twice) |

The Arena page is in the **keyboard** Group menu. In gamepad mode, use the slash
commands; the HUD works in both modes.

---

## Testing it (needs two players)

Matchmaking can only be tested with a second person running Arena. To share it, zip the
`Arena` folder. Your friend unzips it into their own `AddOns` folder.

**Solo checks**
1. `/reloadui`: no Lua error; chat is quiet.
2. Open the Group menu. **Arena** should appear right below Battlegrounds with the
   Alliance War icon. Click through Queue / Leaderboard / History / Settings.
3. `/arena demo`, then close the menu: the HUD walks through a fake match and shows
   "MATCH FOUND" and "VICTORY" announcements.
4. Queue Ranked. The HUD should say "Waiting for a challenger...". Open the game's
   Group Finder: your "Arena 1v1 Ranked" listing is there. Click **Leave Queue**: the
   listing disappears.

**Two-player test** (both type `/arena debug` first, so chat shows each step)
1. Both stand in the same overland zone, e.g. outside a city wayshrine, solo.
2. Player A queues **Unranked**. Wait for "Waiting for a challenger...".
3. Player B queues **Unranked**. Within about 10 seconds:
   - B: "Applied to @A" → both: "Match formed" → **MATCH FOUND**.
   - You're now grouped, and B travels to A (skipped if already close).
4. Walk within ~15 m of each other, at full health and out of combat. A's Arena
   challenges, B's accepts, and the duel starts.
5. After the duel, both should see VICTORY/DEFEAT, then leave the group 10 s later.
   History shows the match on both sides.
6. Repeat with **Ranked**: best of 3, rating moves on both sides, and the Leaderboard
   shows the other player.
7. Edge cases worth trying:
   - Leave the group mid-match (should count as a forfeit).
   - `/reloadui` mid-match (should resume).
   - Both players queue at the same moment (they should still find each other within
     ~20 s).

If something misbehaves, the `/arena debug` lines tell me exactly which step it stopped at.

---

## Notes and limits

- Arena briefly borrows the Group Finder's search filters. It restores your filters
  right away and refreshes the Group Finder window's results the next time you open it.
- Other players can see Arena listings in the Group Finder. If someone without Arena
  applies, they're declined automatically.
- The first in-game run may need tuning. These can't be tested outside the game:
  - the exact distance limit for a duel challenge (Arena learns it from the game's
    "too far" reply),
  - Group Finder search cooldowns,
  - how fast an approved player is added to the group.
- Saved data lives in `SavedVariables/Arena.lua`. It's account-wide and kept
  separately per megaserver (NA / EU).

## Files

| File | Purpose |
|---|---|
| `Arena.txt` | Manifest |
| `Arena.xml` | Arena page container and list row template |
| `Core.lua` | Settings, helpers, slash commands, start-up |
| `Protocol.lua` | The `[AR1:...]` tag in listings and applications |
| `Sync.lua` | Optional authenticated sync: in-game identity, duel codes, upload outbox |
| `Rating.lua` | Elo and tiers |
| `Ladder.lua` | Community leaderboard |
| `Matchmaker.lua` | Queueing through the Group Finder |
| `Match.lua` | Travel, duels, rounds, results |
| `UI.lua` | Arena page and HUD |
| `Data/LeaderboardData.lua` | Placeholder for a global ladder snapshot |
