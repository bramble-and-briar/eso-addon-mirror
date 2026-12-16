PerfWatch 1.0.0 - ESO add-on performance tracker

Install: put the "!PerfWatch" folder in  Documents/Elder Scrolls Online/live/AddOns  and enable it.
The "!" keeps it loading first so it can time other add-ons' handlers; keep it in the folder name.

Commands: /perfwatch (window), /perfwatch top, loads, addons, last, scan, profile on|off, announce on|off, reset

What is measured (only enabled add-ons are listed):
 - Handler CPU time and Lua memory churn (garbage) for every EVENT_MANAGER event handler / update loop
   registered by add-ons that load after PerfWatch.
 - Init cost: file execution + EVENT_ADD_ON_LOADED handlers (time and Lua memory growth).
 - Load screens: DEACTIVATED -> ACTIVATED time, plus add-on handler work in the 2 s after.
 - Saved data: rough in-memory size of global tables named like <AddOn>_SavedVars / <AddOn>SV / <AddOn>_Settings.

Limits: timings are millisecond-resolution samples (accurate in aggregate, not per call); hooks, XML
handlers and zo_callLater are not attributed; load memory includes some temporary garbage; the base game's
own cost is not broken out. Thresholds are at the top of Analysis.lua.
