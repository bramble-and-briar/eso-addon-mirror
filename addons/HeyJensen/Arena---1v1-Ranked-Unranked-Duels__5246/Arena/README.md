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

---

## Using it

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
| `Rating.lua` | Elo and tiers |
| `Ladder.lua` | Community leaderboard |
| `Matchmaker.lua` | Queueing through the Group Finder |
| `Match.lua` | Travel, duels, rounds, results |
| `UI.lua` | Arena page and HUD |
| `Data/LeaderboardData.lua` | Placeholder for a global ladder snapshot |
