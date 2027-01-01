
# ESOUI Release Standards Review

Use this template for any ESO add-on, regardless of its features, test framework, or release tooling. The report layout and review standards are together here: the standards are listed in the checks table. The release checklist defines the process. The timestamp is an audit record, not a freshness gate.

##Review for release of LibTimsUtilities
Status: [Approved for Release]
Reviewed (UTC): 2026-12-31T17:52:00Z
Reviewer: Claude Code, model Claude Opus 5.6
Add-on: LibTimsUtilities
Reviewed source: commit `aa0b35f0f52d746de341d16340f187ee9e12c1b4` (runtime files and manifest)
Baseline review: approved `ReleaseReview.md` at v1.1.0, source release commit `d03a58e4672c5cce9c1e81d8c3dc4b8aa2fe68b2`, reviewed 2026-12-21T11:25:06Z
Review mode: DELTA
Release version: 1.2.0
Release commit: b53898b797269bb057278bae85ddbd0d48a4cac1
Report location: ReleaseReview.md in the checkout root; Freeze packages the completed review
Review status: COMPLETE - no findings

Before Freeze, leave Status `[Not Approved]` and keep only the three package checks pending. Freeze completes those checks and sets Status to `[Approved for Release]` only when all checks pass, no findings remain unresolved, and Pending items is `- None.`. UAT is Tim's action step once preparation is complete; this status does not substitute for Tim's UAT observations or his single release approval.



### Review scope

- [x] Record the reviewed release source identity and comparison baseline. Use DELTA for routine reviews with an identifiable approved baseline; explain FULL for a first baseline, unavailable/unverifiable baseline, broad architectural changes, or a specific concern requiring complete inspection. A previous ZIP or test report alone is not an approved source-review baseline.

### Checks performed and results

Complete one row for every applicable criterion. Leave the three package rows `PENDING` before Freeze; Freeze fills them with its verified results. Enter `Yes` or `No` in Changed. Enter `PASS`, `FAIL`, `PENDING`, `UNRESOLVED`, `N/A`, or `ACCEPTED F-<number>` in Result, with concise rationale and evidence. An explicitly author-accepted finding satisfies the release gate without claiming the underlying issue passed or was fixed; use the finding format below and link each affected check as `ACCEPTED F-1: <rationale>`. Use `PENDING` for a review-form criterion not yet assessable because required evidence is outstanding; do not infer a result or mark unperformed tests `FAIL`. In the Pending items subsection, list only review-form criteria whose result is `PENDING`, not tests or metrics as standalone items. Tests, metrics, and process steps/approvals may be mentioned only as missing evidence explaining why a criterion is pending. Use `FAIL` only when an assessed criterion actually failed. A `No` may pass by a cited prior review only when the relevant files and behavior are unchanged. A `Yes` requires assessment of the current source/materials; tests alone are not a pass. Preserve the template's prefilled results, especially author certifications; only populate blank fields unless an existing result is explicitly authorized for revision.

For an author-accepted finding, use one line in Findings in the form `- **F-1 — ACCEPTED BY AUTHOR.** @Tim-P accepted for 1.9.0 [review]: <finding, consequences, and rationale>`, substituting the actual finding number and release version. A failing Release Test Suite run cannot be author-accepted as a UAT waiver or as a passing result; fix and retest it. For other author-accepted failed test results, use `[synthetic-tests x/y]` or `[user-tests x/y]` with the exact recorded pass/fail rate instead of `[review]`. Each accepted finding must be referenced by an affected check. Preserve actual test rates and observations in this review document, not as a history in SavedVariables. SavedVariables may hold the latest result for inspection. Or may be replaced by the addon or otherwise at any time. Only the record at the time of review is preserved (here)

| Check | Changed | Result |
|---|---|---|
| **Package and installation:** Confirm the intended top-level add-on folder(s), matching manifest basenames, and every required runtime file at its intended path; Freeze verifies the release-named folder and manifest-listed files are included exactly once. | Yes | PASS: Freeze verified the single LibTimsUtilities/ folder and required runtime files. |
| **Package and installation:** Exclude executables unless a documented ESOUI exception permits them; Freeze checks that hidden paths, version-control files, executables, and scripts are absent from the package. | Yes | PASS: Freeze verified hidden paths, version-control files, executables, scripts, and unrelated files are absent. |
| **Package and installation:** Required upload files are the ReadMe, Changelog, and ZIP file; Freeze verifies `ReadMe.bbcode`, `Changelog.bbcode`, and `ReleaseReview.md` are included and byte-verified in the ZIP. | Yes | PASS: Freeze verified ReadMe.bbcode, Changelog.bbcode, and ReleaseReview.md are present and byte-verified. |
| **Package and installation:** If this is a compilation, list all included add-ons in the description. If a WTF folder is included, replace personal information with generic information and inspect the submitted copy. | No | N/A: this is not a compilation and no WTF folder is included. |
| **Listing, rights, and uploader certifications:** The description accurately explains the submitted functionality and installation, lists every required dependency at or near the beginning, and uses English where practical. Update details belong in the Changelog, not in place of the description. For console-only releases, state platform support in the name and description. | Yes | See documentation review |
| **Listing, rights, and uploader certifications:** Record the author's assertion that the submitted files are free of viruses, trojans, spyware, malware, and worms to their knowledge; include ToS/Add-on Terms conformity in the single consolidated confirmation if not already supplied. | Yes | Certified by @Tim-P |
| **Listing, rights, and uploader certifications:** The add-on is free of charge (including elsewhere), has no paid/trial/time limit, and contains no advertisements, promotions, or nag screens. Submitted code, description, credits, and images are neither harmful nor offensive; names/descriptions contain no profanity. | Yes | Certified by @Tim-P |
| **Listing, rights, and uploader certifications:** The uploader owns or has submission permission for all material. Credit borrowed code, concepts, assets, and information, including material identified through AI-assisted research; record applicable licenses/permissions. The author confirms they can maintain the resulting code. | Yes | Certified by @Tim-P |
| **Listing, rights, and uploader certifications:** If AI generated code the author cannot personally verify as correct, efficient, maintainable, and safe, place AI disclosure at the beginning of the description. Disclosure is optional for ideation-only use when the author wrote and validated the final code. Record which case applies. | Yes | See documentation review |
| **Listing, rights, and uploader certifications:** For a patch/takeover of another author's add-on, record the license, original-author contact and response, and required permission before proceeding. An unanswered request is not permission; unresolved authorization blocks approval. | Yes | Certified by @Tim-P |
| **Listing, rights, and uploader certifications:** Confirm the listing's patch/companion-add-on option matches the author's intent and that the author monitors ESOUI private messages for moderator requests. Confirm the submission meets the upload requirements assessed in this report. | Yes | Certified by @Tim-P |
| **Supported functionality:** No gameplay actions run before entering the world or during character selection/creation, loading screens, Crown Store use, scrying, or Tales of Tribute. Necessary add-on initialization is distinct from performing gameplay actions. | Yes | PASS: loading the new files only defines functions and registers two listeners that remember whether a fence is open. No gameplay action is performed. |
| **Supported functionality:** No player movement, combat actions, skill casts, movement/combat keybind activation, or quickslot use is triggered by the add-on. | Yes | PASS: none of the new functions moves the player, uses a skill or activates a keybind. The icon picker's change only stops it from locking cursor mode. |
| **Supported functionality:** The player initiates interactions; the add-on does not start them. Any actions performed within an interaction use supported APIs, including the required protected-call mechanism, and stop when the interaction or permission is no longer valid. | Yes | PASS: `Interactions.GetActive` only reads which place is open, and starts and ends no interaction. |
| **Supported functionality:** Public chat is never sent automatically; text may only be prepared for the player to send. Local diagnostic/chat-window output is not public-chat transmission. | Yes | PASS: messages go only to the local chat window and the screen. The message code changed only in the names of its functions. |
| **Supported functionality:** No bypass of combat/gameplay restrictions, private/locked API use, or loophole exploits. If a feature's permissibility is unresolved, require a supplied ESOUI/ZOS clarification before approval rather than inventing an exception. | Yes | PASS: only public API functions and the game's own dialog and scene functions are used. No protected function is called. |
| **Supported functionality:** No real-time external-service communication or prohibited group-data exchange through MapPings or other workarounds. Runtime file access uses supported saved-variable APIs only; any external non-real-time client must not modify files held in memory by the running game. | No | PASS: unchanged since the approved v1.1.0 review. |
| **Supported functionality:** Runtime-loaded code/assets use supported Lua, XML, and DDS formats plus the manifest, stay within `live/AddOns`, and are no more than three subfolder levels below the manifest. Distinguish runtime-loaded assets from permitted archive documentation/images. | Yes | PASS: Lua, XML and the manifest only; all new files are Lua files beside the manifest. |
| **Supported functionality:** No malicious/disruptive behavior or control of another player's actions. No custom sounds/videos, unsupported external 3D objects, prohibited nameplate/restricted-UI changes, or 2D-projection workaround for restricted 3D markers; any markers use supported APIs and respect location restrictions. | No | PASS: unchanged since the approved v1.1.0 review. |
| **Manifest and dependencies:** Use `.txt` for PC-only or `.addon` for console support, not both for the same add-on. The UTF-8 manifest has no BOM. Every line is at most 301 bytes; comment lines must also stay within 1,024 characters (the stricter byte limit still applies). | Yes | PASS: PC-only `.txt` manifest; UTF-8 without BOM, and its longest line has 79 bytes. |
| **Manifest and dependencies:** Require `Title`, positive-integer `AddOnVersion`, `APIVersion` (one or two integer values), and the ESOUI/Minion `Version`. Directives use `## Name: value`; repeated directives are used only where supported. Required dependencies use space-separated `Name>=integer` entries; optional dependencies must not become required. | Yes | PASS: Title, APIVersion 101051, Version 1.2.0 and AddOnVersion 10200 are present and match the runtime version; no dependencies. |
| **Manifest and dependencies:** Resolve every manifest/XML include relative to its containing file, confirm existence and intended load order, and inspect any variable expansion or special-folder usage. Layout files use only attributes that ESO has. Assess platform-specific directives if present. | Yes | PASS: every listed file exists. `OldNames.lua` loads after the files whose functions it names, and the other new files need only `LibTimsUtilities.lua`. The automatic ESOUI rules check found no unknown layout attributes. |
| **Manifest and dependencies:** Check the manifest's `APIVersion` and dependency declarations against available source/local evidence. Record runtime API and installed-dependency versions during the step 8 checkout test round when available. Do not claim a runtime version was observed without evidence or infer newest published versions from local files. | Yes | PASS: the test round in the game recorded runtime API 101051, the same as the manifest; no dependencies are declared. |
| **Manifest and dependencies:** Every library that the code uses is in the manifest. Look at the code for this, as a library can add functions under names without its own, as LibCustomMenu does with `AddCustomMenuItem`. Check dependency minimums and relevant fixes or obsolete bundled-library/LibStub patterns from available evidence. Mark N/A if the code uses no library. | Yes | N/A: the code uses no library, which the automatic ESOUI rules check confirms. |
| **Manifest and dependencies:** For optional dependencies, inspect absence guards. Test loading during checkout UAT when needed and record it. Mark N/A if there are no optional dependencies. | No | N/A: the manifest declares no optional dependencies. |
| **Test discovery and coverage:** Identify existing test coverage relevant to changed or specifically risky behavior, and distinguish real implementation coverage from mocks or mirrored expectations. Tests are supplementary evidence; do not require execution of unrelated tests or a new suite just to satisfy this checklist. | Yes | PASS: 65/65 offline tests run the real library files with stand-ins for the game. The functions taken over from InventoryCompanion were compared with its earlier code over thousands of made-up cases. InventoryCompanion (615/615), QuestBlocker (87/87) and the private test addon (29/29) pass with this version. |
| **Test discovery and coverage:** Note significant gaps or environmental limits that affect the review, and explain what source/integration paths were inspected instead. Recommend new tests only where justified by risk, not merely to satisfy a fixed checklist. | Yes | PASS: offline stand-ins can't prove event delivery or appearance. In the game, `Interactions.GetActive` was seen only for the inventory with a gamepad, so bank, store and fence are covered offline and by reading the game's code. A fence with a gamepad could be reported as a store at the very moment that its window opens. |
| **Testing contract:** Assess the add-on against the [testing contract and review checklist](../ReviewTestingContract.md) and record the result and supporting evidence. | Yes | PASS: progress is written as IN PROGRESS and COMPLETE, each guided result keeps its next step, and stale, duplicate and out-of-order results are refused, as the contract asks. Covered by the library's and the private test addon's offline tests. |
| **Initialization, naming, and saved data:** Prefer locals and one prefixed add-on global table; prefix necessary saved-variable, control, binding, scene, dialog, and event namespace names. No released file, tests included, replaces a game function. Explain necessary global exceptions and material maintainability concerns. | Yes | PASS: one global table, with new functions in the groups Messages, Text, Geometry and Interactions. The listeners use the name `LibTimsUtilities_Interactions`. The rules check found no replaced game functions. |
| **Initialization, naming, and saved data:** Initialize saved variables only after the matching `EVENT_ADD_ON_LOADED`, check the add-on name, and unregister completed initialization callbacks. Use supported saved-variable wrappers, appropriate scope (account, or character by ID and never by name), and an intentional NA/EU sharing policy. | Yes | PASS: initialization still waits for the matching add-on-loaded event; no new saved-variable file or scope. |
| **Initialization, naming, and saved data:** Review defaults, persistence, scope isolation, malformed/older data, and preservation of unrelated user settings where changed or otherwise in scope. Review migrations/import/export/cleanup only if implemented or changed. Cite prior or relevant test evidence when available; assess material migration risks without mutating live saved data. | Yes | PASS: how settings are stored is unchanged. Malformed diagnostic data is now reported and kept, and no longer replaced; reports of 1.1.0 stay valid. |
| **Core behavior and correctness:** Identify the add-on's main responsibilities and expected outcomes from its code and supplied documentation. Trace representative normal, empty, invalid, boundary, repeated, and interrupted operations as applicable. Inspect changed paths and callers; cite relevant prior or current test evidence only as supporting context, and record material defects or limitations. | Yes | PASS: every changed file was read, with normal, empty, invalid, boundary and repeated input considered. Two independent code reviews found nothing serious, and their small findings were mended or documented. |
| **Core behavior and correctness:** Review assumptions about API availability, permissions, optional features, state validity, and operation ordering. Check explicit failure handling, recovery, and user-data integrity. Record concrete limitations and maintainability concerns without claiming the code is bug-free. | Yes | PASS: the new functions check their arguments and raise a clear error. The old function names still work and are the same functions, so addons made for 1.1.0 keep working. The limits of `SnapPanel`, `ValuesEqual` and `GetActive` are in the comments beside them. |
| **Events and lifecycle:** Inventory relevant event listeners, hooks, periodic updates, and delayed callbacks. Assess their lifecycle, shared consumers, duplicate prevention, cancellation/cleanup, and stale-state or re-entrant behavior as applicable. For changed paths, inspect registrations and teardown directly; cite existing tests as supporting evidence and note relevant gaps. Always-on registrations may be justified by their purpose and cost. | Yes | PASS: new are EVENT_OPEN_FENCE and EVENT_CLOSE_STORE, registered once under one name. They stay on, as only they tell a fence from a store with a gamepad, and each only sets one value. A refresh queue has at most one delayed call, which it cancels when nothing is left to do. |
| **Events and lifecycle:** For frequently firing events, review applicable filters, matching namespace/event IDs, supported parameters, and successful application. Avoid duplicate filter types on one registration; use distinct namespaces where distinct values require them. Inventory slot listeners are filtered by bag. Assess debounce/coalescing/throttling or other mitigation without assuming every listener needs it. Distinguish code inspection and synthetic invocation from actual game event delivery; assess actual delivery during checkout UAT before Freeze. | Yes | PASS: neither new event fires frequently, and the library listens to no inventory slot events. The guided messaging check covers the delivery of messages in the game. |
| **User interface and configuration:** Where present, inspect settings, controls, commands, and other user entry points for valid defaults, bounds, state changes, and consistency with documented behavior. Cite relevant existing tests as supporting evidence. Mark UI/configuration checks N/A for add-ons that do not provide them. | Yes | PASS: the library has no settings. Escape and the cursor key now close the icon picker; seen in the game on 2026-12-31, together with keeping the cursor after choosing and after cancelling a colour. |
| **User interface and configuration:** Where present, review formatting/localization, messages, notification frequency, visibility/restoration, and separation of local output from public communication. Distinguish code/data inspection from rendering, usability, and actual input handling; obtain human observation during checkout UAT before Freeze. A passing guided test that explicitly asks for and records the user's observation satisfies this for the behavior it covers; do not request a duplicate free-form report. | Yes | PASS: large numbers lose needless zeros. The confirmation window was seen in the game with both of its buttons, and the message check covers visibility and readability. |
| **Performance and queued operations:** Inspect potentially expensive routines affected by changes or presenting a specific risk: high-frequency callbacks, repeated/bulk work, allocations, polling, data-heavy APIs, and queued/retried operations. Assess scaling, per-frame work, queue bounds, retry limits, ordering, cancellation, and backlog recovery where applicable. Reference lifecycle findings rather than repeating them. | Yes | PASS: nothing new runs per frame or polls. `SnapPanel` runs once for each drop, `MoveSelected` once for each move, and a refresh queue combines requests by name. |
| **Performance and queued operations:** Assess how identified costs are mitigated through filtering, debounce, coalescing, caching, batching, bounded work, or other appropriate design. Existing measurements may support the assessment but are not required for every routine. Do not demand instrumentation or debounce without a concrete risk. | Yes | PASS: wildcard patterns are prepared once, and the last text is remembered in lower case, which about halves the time of a long scan. Refreshes are combined. |
| **Performance and queued operations:** For relevant existing measurements, record workload/data size, repetitions, timing method, environment, measured values, and the limits used; do not impose universal millisecond targets. Preserve timing-only failures/outliers and assess gameplay impact when material. Do not mutate live data to obtain benchmarks. | Yes | PASS: a wildcard comparison of ordinary names takes about 0.1 ms offline. A pattern with six or more `*` against a long text that almost fits can take a second or more; that is a known limit, unchanged from InventoryCompanion's earlier code. |

### Test results

For user-observable behavior, a guided test that explicitly asks for and records
the user's Pass satisfies the corresponding UAT observation; cite the test and
result instead of requesting a separate report. Automated results or a UI
trigger alone do not establish a human observation. Record only relevant
behavior or environment differences not covered by passing guided tests.

- 65/65 synthetic tests passed
- 5/5 user driven unit tests passed
- Release Test Suite in the game: 2/2 groups passed (unit tests, and guided messages and icon picker) for 1.2.0. Review ID: `1798741859-353523437-1`.
- UAT: PASS; runtime identity: C908FD295D1C508642955C74FD04218545D9AA3F2653E1AEA7CB71B63430C5F1; Tim pressed Pass for both guided checks: the chat and screen messages are readable and don't overlap, and choosing an icon and changing its colour in the picker work; runtime API 101051.

After step 8 UAT passes, replace `PENDING` with `PASS` and retain this exact one-line format.
-

### Summary

The source review found no open problems, and all offline tests pass. The Release Test Suite passed in the game with runtime API 101051. Only the three package checks of Freeze remain.


Final package verification passed.### Findings

- No findings identified in the assessed scope.

### Pending items


- None.
### Documentation review

| Document | Check | Result |
|---|---|---|
| `Project/Publishing/Source Documents/ReadMe-Header.bbcode` | Does the listing header identify any required dependency (name and minimum version), and include the required AI disclosure when applicable? | PASS: the AI disclosure is at the beginning; the manifest declares no dependencies. |
| `Project/Publishing/Source Documents/ReadMe-Body.bbcode` | Is the feature overview accurate and up to date with the current implemented add-on? | PASS: the feature list names the new helpers, and matches the library. |
| `Project/Publishing/Source Documents/Changelog.bbcode` | Does the changelog accurately cover all cumulative unreleased changes, with the newest version first? | PASS: 1.2.0 comes first, and covers the changes to testing and diagnostics, numbers, the icon picker, the groups and the new helpers. |

### Version recommendation

Agreed 1.2.0: the release adds new functions, and addons made for 1.1.0 keep working.

### Changes reviewed

- `LibTimsUtilities.lua`: version, `IsValidReport` and `InitializeDiagnostics`.
- `Messages.lua`: all public functions moved to the `Messages` group, without other changes.
- `Formatting.lua`: `FormatBigNumber`; new `Clean`, `Shorten`, `PrepareWildcards` and `MatchesWildcards`; the `Text` group.
- `Geometry.lua`: new `SnapPanel`; the `Geometry` group.
- `OldNames.lua` (new): the old names of the grouped functions.
- `Tables.lua` (new): `ValuesEqual` and `MoveSelected`.
- `Dialogs.lua` (new): `RegisterConfirmation`.
- `Interactions.lua` (new): `Interactions.GetActive` and its two event listeners.
- `RefreshQueue.lua` (new): `CreateRefreshQueue`, with `Request` and `DropUnneeded`.
- `IconPicker.lua`: how the cursor window is registered with the game.
- `LibTimsUtilities_UnitTests.lua`: `Capture`, the message tests, `TestFormatting`, `TestPerformance`, `beginReviewProgress` and `writeReviewProgress`.
- `LibTimsUtilities_ObservedTests.lua`: the message steps, `IsValidReviewResult`, `IsValidGuidedResult`, `InitializeReviewTestData`, `SaveGuidedResult`, `TriggerTestStep` and `RunObservedTest`.
- Callers examined through their offline tests: InventoryCompanion, QuestBlocker and the private test addon.

No other code changes were present and so they were not rechecked.
