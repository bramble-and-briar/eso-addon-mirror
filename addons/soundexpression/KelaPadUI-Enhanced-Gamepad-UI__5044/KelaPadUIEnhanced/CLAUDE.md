# CLAUDE.md

KelaPadUI Enhanced: ESO gamepad-UI add-on (Lua 5.1, API 101051, `LibSets` required). This folder is the live
installed add-on; edit in place. No build step or test runner. **Full rules: `AGENTS.md`** (read its "Working
method" once per session; read other sections only when the task touches them).

## Rules that matter most
- User tests in game. Edit, run `python _tools\audit_addon.py`, then stop. Never commit/push unless asked.
- In development, do NOT touch locale files (except `kpui_lang/en.lua`), changelog, README*, or versions. Exception: when the user asks for a commit and the change added or edited an `en.lua` string (or added a lang file), first run `python _tools\translate_kpui_lang.py --all` (see AGENTS.md "Strings"); skip it otherwise. While testing a new feature keep `kpui_diag.lua` enabled (`/keladiag`) with a section for it; remove the extra logging and disable it again at commit or cancel. Log user-facing
  changes as one bullet in `docs/UNRELEASED.md`.
- Large code changes: propose first and ask. Split big work into phases.
- Prove every API/constant/font exists by grepping the base game (below) before use. Missing globals are silent `nil`.
- One global: `KelaPadUI` (fields, PascalCase). Everything else `local`. Each file starts `local KelaPadUI = KelaPadUI`.
- Build UI in Lua (`WINDOW_MANAGER:CreateControl`, `ZO_ObjectPool`). No new XML files (7 frozen legacy ones).
- Hooks: `SecurePostHook` only for core functions; never replace a base method; never hook dialog/keybind dispatchers
  or `UpdateDirectionalInput` (audit fails). Dialogs via `KelaPadUI.RegisterGamepadDialog`.
- Strings: `GetString(KELA_FOO)` (numeric constant, never quoted) with the string in `en.lua`.
- Settings: IDs from `docs/SETTINGS.md`; read/write via `KelaPadUI.GetSettingBool/Number/SetSetting`.
- Saved vars `KelaPadUIEnhanced_SV`; store codes, not presentation; per-server data via `KelaPadUI.GetServerSaved()`.
- New file => add to `KelaPadUIEnhanced.txt` (load order; `KelaPadUI.lua` stays last).
- Prefer events/callbacks over polling; filter high-frequency events with `AddFilterForEvent`; no unprompted chat output
  (use LibDebugLogger); no LibStub or bundled libs (libraries are separate add-ons in `DependsOn`).
- No `TODO`/`FIXME` words in Lua/XML comments (audit fails); deferred work goes in `TODO.md`.

## Layout (read only what you need)
- `KelaPadUIEnhanced.txt` manifest/load order. `KelaPadUI.lua` init, `EVENT_ADD_ON_LOADED`, gated `Setup*()` calls.
- `kpui_core/` settings, constants, utils, tooltips, dialogs, `GamepadBrowser`, `GamepadSheet`.
- `kpui_features/<area>/` one module per feature (tradinghouse, sets, journals, crafting, fixes, mainmenu...).
- `kpui_data/` static/generated data. `kpui_lang/*.lua` strings (`en.lua` is the source; others are generated).
- `_tools/` Python checks. `docs/` notes. `.claude/` factory agents, skills, workflows (see `.claude/factory/README.md`).

## Commands (PowerShell, from this folder)
- `python _tools\audit_addon.py` after every change (must print `AUDIT PASSED`).
- `python _tools\lua_names.py` stray globals/undefined names. `python _tools\esoui_rules.py` ESOUI rules.
- `python _tools\game_terms.py "<term>"` game's own wording in every language.
- Skills for routine work: `/kpui-bugfix`, `/kpui-feature`, `/kpui-triage`, `/kpui-compat`.

## Base-game source (read-only, never read it whole; grep first)
`D:\Documents-ext\Elder Scrolls Online\esoui-sourcecode` (from here: `..\..\..\esoui-sourcecode`)
- `ESOUIDocumentation.txt` (1 MB) full API: functions, events, constants. Grep it, never open it.
- `esoui\ingame\<area>\gamepad\` gamepad UI per area (`tradinghouse`, `inventory`, `crafting`, `skills`, `map`, `mainmenu`,
  `tooltip`, `collections`, `antiquities`, `companion`, `group`, `guild`, `stats`...). Also `ingame\gamepad`, `ingame\scenes`.
- `esoui\libraries\zo_*` shared ZO_ classes (`zo_gamepad`, `zo_parametricscrolllist`, `zo_keybindstrip`, `zo_scene`,
  `zo_tooltip`, `zo_dialog`, `zo_sortfilterlist`, `zo_templates`). `esoui\libraries\globals` core globals/fonts.
- `esoui\lang\<code>_client.lua` and `en_client.lua` game strings (`SI_*`). `esoui\ingame\ingame.txt` load manifest.
- Other add-ons/libs are siblings: `..\LibSets`, `..\ArkadiusTradeTools`, `..\TamrielTradeCentre`.
- Search e.g.: `rg -n "ZO_GamepadTradingHouse_Browse" ..\..\..\esoui-sourcecode\esoui\ingame\tradinghouse`.

## ESO add-on essentials (already enforced by the audit; know them)
- Manifest: `## Title/Author/Version/AddOnVersion/APIVersion/DependsOn/OptionalDependsOn/SavedVariables`, then files in order.
  `APIVersion` bumps each game update (add the pair to `_tools/esoui_compat.py`). `DependsOn` carries `>=version`.
- Namespace: unique add-on name for `EVENT_MANAGER:RegisterForEvent(NAME .. "_x", ...)`; unregister one-shot events;
  filter on `addonName` in `EVENT_ADD_ON_LOADED`. Do not read player state before `EVENT_PLAYER_ACTIVATED`.
- Lua 5.1 only (no `goto`, bitops, `//`, `io`, `coroutine`); use `unpack`, `zo_*` helpers (`zo_strformat`, `zo_plainstrfind`).
- Control and virtual-template names are global across add-ons: prefix `Kela`/`KPUI_`.
- Performance: no per-frame `OnUpdate` work unless unavoidable; cache lookups; pool controls (`ZO_ObjectPool`) and reset
  anchors/colors when recycling; never use `pairs` order or `#` on gapped saved data.
- Secure code: core functions can only be post-hooked; insecure add-on code touching private calls taints the UI.
- Debug in game: `/script d(NAME)`, `/reloadui`, LibDebugLogger. Saved vars write on reload/logout.
