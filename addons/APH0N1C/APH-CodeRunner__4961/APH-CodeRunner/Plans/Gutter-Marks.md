# Plan: APH-CodeRunner gutter marks and Problems list

Status: built 2026-11-22 (round 24). Where it differs from the plan below: the Live checks box sits in the Problems window, next to the list it fills, like CodeRunner's other switches in its own window; A05 and L14 use APH-On Audit's own filters (debug words or print for A05, the six high-frequency events for L14), so a plain `d("Hello")` is not flagged; L10 flags only names that look like the game's (a function, a value, `ZO_` or all capitals). Written 2026-11-22 (round 23) after APH said yes to planning it. Not for the repo or any upload.

## What it gives APH

While typing in CodeRunner, lines with problems get a mark in the line-number gutter, hovering the mark tells what is wrong, and a Problems list jumps to each line. Rule ids and wording match APH-On Audit, so a problem reads the same in game and in the app. Syntax colouring stays impossible (ESO edit boxes have one colour), so marks and the list carry it.

## Checks (Lua, in game)

The running client's `_G` answers "does this exist" for live better than any list, so the in-game checks lean on it:

- Syntax: the `zo_loadstring` call CodeRunner already makes returns the error and its line. Red mark.
- L02 / L03: a name written at file level or in a function without `local` (needs a small tokenizer in Lua: strings, comments, long brackets, `local` scopes). Red.
- A01: a call to a global that is nil in `_G` and not defined in any box. Blue.
- L13: `local X = Y` exists and `Y` is still used below it. Amber.
- L09, L10: pcall, and `if GameName then` on a name the game defines. Amber, with the AoA advice text.
- A05: `d(` or `df(` left in a box. Blue.
- L14: `RegisterForEvent` on a namespace with no `AddFilterForEvent` in any box, for events that take filters. Amber.

No PTS answers in game; APH-On Audit stays the place for PTS checks.

## How it runs

1. Setting "Live checks", off by default. The check module loads only when it is on (on-demand init).
2. Runs 400 ms after the last keystroke, on the joined text of same-name boxes (boxes hold up to 29,903 characters), sliced across frames through LibAPH's scheduler, a few hundred lines per frame within the per-frame CPU budget. Nothing runs while the window is closed.
3. Results keyed by box and line. The gutter reuses the error marks CodeRunner already draws: red, amber, blue as in AoA. The error mark from a failed run wins over a check mark on the same line.
4. Hover: one tooltip per mark, sized to its text, with the rule id, the note, and the advice.
5. Problems window: one row per problem (box, line, id, note); click jumps to the line through the joined boxes, the same path errors use today. Count on the button, as the Errors button has.
6. PC only, like CodeRunner itself, keyboard and gamepad mode on PC.

## Strings

Setting name and tooltip, the Problems window title, column names, and each check's note go to the user text inventory as proposed rows for APH first. The advice texts are APH-On Audit's, so the inventory keeps one wording for both.

## Tests before APH sees it

- Lua harness: a box with each planted problem gets exactly one mark on the right line; a clean box gets none; a 29,903-character box finishes within the frame budget (counted in the harness clock).
- A box that only reads `_G` names the game has stays clean, so a stub that defines too little shows up as a false A01 and gets fixed in the suite, not hidden.
- `gate.py` on APH-CodeRunner stays at 0 open findings; luac and luacheck clean.

## Order

Tokenizer and syntax marks first, then the Problems window, then the other checks one at a time, each with its harness test. Backup first.
