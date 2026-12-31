IR Helper 0.45.1 - Veteran Asylum Sanctorium +2
by @hamiltonmaths
NOT YET TESTED IN GAME. Run a few practice pulls before trusting it on a real attempt.

INSTALL
  Unzip so you have  Documents\Elder Scrolls Online\live\AddOns\IRHelper\IRHelper.txt
  Then /reloadui. PC, English client (the minis are recognised by name).

  For automatic position sharing, EVERY spotter needs IR Helper 0.45.1 plus these
  libraries from ESOUI or Minion: LibGroupBroadcast, LibAddonMenu-2.0, LibDebugLogger.

PROTECTOR SPOTS
  All six are built in, so nobody has to set them up.
  Look toward a spot and type /irh aim. If it names the opposite end, type /irh flip.
  Optional: bind "call protector" under Controls > IR Helper as a manual backup.

CHECKING AND FIXING SPOTS
  /irh show            marks all saved spots in the room and lists distances (again to hide)
  Stand where a spot should be and type /irh setspot xf (or whichever) to overwrite it,
  then /irh share so the group gets the fix.
  /irh resetspots      go back to the built-in spots

READING THE PANEL (top to bottom)
  PRIORITY TARGET
    If Olms will die before any mini has been enraged for more than 5 seconds:
    protector, then Olms.
    Otherwise, the first of these that applies:
      1. enraged Llothis            5. protector
      2. enraged Felms              6. Felms over 90% after 1 minute
      3. Felms over 60% after 2 min 7. Llothis over 90% after 1 minute
      4. Llothis over 80% after 2m  8. Olms
    Above all of these: if Olms will die within 6 seconds and no protector is up,
    the target is Olms.
    A mini called by line 3 or 4 stays the target until it is dead; only the other
    mini enraging takes over, or Olms being able to die first (see the top).
    A mini nobody has looked at yet counts as full health.
  ALERTS
    Large text first: cone (you: DON'T MOVE, others: MOVE AWAY), BASH LLOTHIS with the
    bolt count, "Jumping in x.x%" (from 3% before each jump), "Jumping!!", and "Use ultimates now!!" for 3
    seconds after the last protector dies. Then fire, a 5 second countdown to each
    mini returning, poison and storm. Three alerts at most.
  Damage, Olms %, next jump; both minis; Llothis position
  COMING UP: upcoming mechanics, soonest first ("~" = estimate)

MOVING THE PANEL
  /irh unlock (or the "Move panel" key). The mouse cursor appears: drag the panel, /irh lock.
  If dragging does not work, use the position sliders in the settings page.

PANEL
  Veteran: appears when the trial timer starts and stays until the trial ends
  or you leave. Normal has no timer: appears as you walk in.
  Between fights it reads "Waiting for Olms".

MINI TIMERS
  Count up from 0 until 2:30, then count down to the 3:00 enrage. "ENRAGED"
  only shows when the game reports it; otherwise it reads "enrage due".

SPLIT ALERTS AND TIMERS
  /irh split (or the tick box in settings) makes two panels: priority target with
  alerts, and timers (damage, minis, Llothis position, Coming Up). /irh unlock,
  drag each one, /irh lock. /irh join puts them back together. The welcome notes
  always show as one panel.

ALERTS ONLY
  /irh timers (or the tick box in settings) hides the timers part, leaving the
  priority target and alerts. Type it again to bring the timers back.

GROUP DAMAGE LINE
  /irh damage (or the tick box in settings) hides or shows the line with group
  damage, Olms health and time to the next jump. Shown by default.

CONE MARKER
  A red CONE floats over the teammate Llothis is coning. /irh cone (or the tick
  box in settings) turns it off. Idea from the Support Icon Extention by
  ExoY (@ExoYr94, PC/EU). Thank you!

WELCOME
  A thank-you line shows under Notes for the first 17 seconds.

SETTINGS
  Background opacity: slider on the settings page or /irh opacity 60.
  Settings > Addons > IR Helper (needs the LibAddonMenu-2.0 library installed):
  move, position, size, preview, Show the Timers and Llothis marker.
  /irh test                 30 second preview
  Tick boxes on the settings page choose what you see: Olms, Protectors, Llothis,
  Felms Jumps, Felms, Trial by Fire. All start ticked. The priority target itself
  is not affected. Same from chat: /irh toggle olms|protectors|llothis|felms|jumps|fire
  /irh next 10              Coming Up shows only the next 10 seconds (3 to 20),
                            /irh next all shows everything (the default)
  /irh ding                 turn the single ding, 5 seconds before Llothis'
                            poison bolts, on or off
  /irh dps 450              force group DPS in thousands (0 = measure)
  /irh scale 1.2
  /irh debug                print ability events to chat

HOW POSITIONS WORK
  * The game gives addons no enemy positions. Someone has to have their crosshair on
    the protector or Llothis; their aim is then shared with the group automatically.
  * One spotter: the saved spot closest to their line of sight (may name two).
    Two or more from different angles: where their lines cross.
  * A protector's position stays up until it dies. Llothis' is cleared when he throws
    poison, and shows how old it is.
  * Mini health is read when you look at that mini (it is not shared). Before that
    it counts as full.
  * Protocol ids 311 and 312 (Share.lua) are listed for IR Helper on the ESOUI
    wiki. Everyone in the group needs the same version to share.
    If another addon uses them, change the numbers for the whole group.

CHECK IN YOUR FIRST PULLS
  * Protector warning appears and clears (ability ids 64508 and 96010 are the least certain).
  * Cone, poison and interrupt timers line up. Timings are at the top of Core.lua.

Ability ids and timings were taken from the CrutchAlerts, RaidNotifier and incha addon sources.
