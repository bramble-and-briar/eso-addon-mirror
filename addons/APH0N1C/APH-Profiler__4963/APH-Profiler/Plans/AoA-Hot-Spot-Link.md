# Plan: APH-Profiler hot spots in APH-On Audit

Status: built 2026-11-22 (round 24). Where it differs from the plan below: each saved run keeps its hot spots as an `h` list of strings `line:self_us:calls|name|path` (one string per function, top 40) instead of a separate `hotspots` table, so deleting a run drops its list, and APH-On Audit reads `runs[].h`. Written 2026-11-22 (round 23) after APH said yes to planning it. Not for the repo or any upload.

## What it gives APH

After a Profiler scan, APH-On Audit shows which lines of an add-on were hot in game, next to its findings for the same code. The Profiler knows the cost but can't read source in game; APH-On Audit reads source but never runs it. Each side keeps its own job.

## Profiler side (PC only)

1. When a scan ends, walk the closures the run already reads. `GetScriptProfilerClosureInfo(recordDataIndex)` returns `displayName`, `fileName`, `fileLineNumber`, so each hot closure has a file and the line where its function starts.
2. Keep the top 40 by self time per run, as `{f = fileName, l = line, n = displayName, s = selfMs, c = callsPerFrame}`, in `APHP.saved.hotspots[runIndex]`, with the same cap as `max_saved_runs`. Every string stays far below the 2,000-character SavedVariables limit.
3. Setting "Save hot spots for APH-On Audit", off by default. The code that collects hot spots loads only while it is on (on-demand init). Hidden on console: console saves never reach a PC, so it could not act there.
4. Skip closures whose file isn't `@user:/AddOns/...` (game code, `zo_loadstring` chunks, CodeRunner runs).
5. Strings: the setting name and its tooltip go to the user text inventory as proposed rows for APH first.

## APH-On Audit side

1. Settings: "Profiler saves", found like the other paths (`<ESO>/live/SavedVariables/APH-Profiler.lua`, then `pts`), saved as `profiler_saves` in settings.txt.
2. A small reader for that one table: no Lua is run, only the `hotspots` part of the file is parsed.
3. Map `@user:/AddOns/<Folder>/<path>.lua` to the checked add-on's files. A hot spot in another add-on (a library, a hook target) is listed with that add-on's name and no link.
4. Files tab: a flame mark in the gutter on the function's first line, and a soft tint over the function body. The walker in lua.rs already knows where each function starts and ends. Hover shows "self 1.84 ms, 3.0 calls per frame, run of <date>".
5. Findings tab: a switch "show hot spots" lists each hot function with the findings inside its line range first, for example an L12 global or an L14 event without a filter inside a handler that ran 30 times a frame.
6. Never part of the export or the BBCode report: hot spots are the player's own measurements.

## Limits to state in the README

- The line is where the function starts, not the slow line inside it.
- Inlined or anonymous closures show the line of their own `function` keyword, which can sit inside a table literal.
- A run measures one session; the numbers move between runs, so AoA shows the run date.

## Tests before APH sees it

- Rust: reader on a fixture SavedVariables file (nested tables, escaped strings, a missing `hotspots` key), path mapping, line-range matching.
- Lua harness: the Profiler suite fills `hotspots` from stubbed closure info, PC and `APHP_CONSOLE=1` (setting hidden, nothing saved).
- GUI under Xvfb: the gutter mark, hover and the Findings switch.
- `gate.py` and every Profiler launcher stay green; the Findings folder stays untouched by test runs.

## Order

Profiler saving first (it is useful alone through `/aphpexport`), then the AoA reader, then the GUI. Backups of both projects before the first edit.
