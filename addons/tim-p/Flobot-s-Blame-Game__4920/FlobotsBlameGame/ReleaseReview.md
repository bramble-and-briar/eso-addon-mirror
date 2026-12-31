
# ESOUI Release Standards Review

Use this template for any ESO add-on, regardless of its features, test framework, or release tooling. The report layout and review standards are together here: the standards are listed in the checks table. The release checklist defines the process. The timestamp is an audit record, not a freshness gate.

##Review for release of Flobot's Blame Game
Status: [Approved for Release]
Reviewed (UTC): 2026-12-30T11:15:23Z
Reviewer: Claude Opus 5.6
Add-on: FlobotsBlameGame
Reviewed source: Runtime commit dbada38; the documents were prepared on top of it, without a change to the runtime; runtime identity SHA-256 05FA04EF25E37CA2DE9A3B3785A931690C19204315FA70661119B7778294EBAC
Baseline review: NONE: this is the first release review. The code was compared with the version live on ESOUI, 2026-10-06 (ZIP MD5 dbc3cb49f14300ef1dd3f1a5aa971612)
Review mode: FULL, as there is no earlier approved review
Release version: 1.2.0
Release commit: 8e840aa2719ce5ad4d96d00455b16fa43c1bd21b
Report location: ReleaseReview.md in the checkout root; Freeze packages the completed review
Review status: COMPLETE - minor findings only; the three package checks are completed by Freeze

Before Freeze, leave Status `[Not Approved]` and keep only the three package checks pending. Freeze completes those checks and sets Status to `[Approved for Release]` only when all checks pass, no findings remain unresolved, and Pending items is `- None.`. UAT is Tim's action step once preparation is complete; this status does not substitute for Tim's UAT observations or his single release approval.



### Review scope

- [x] FULL review of every runtime file at commit dbada38, as no earlier release has an approved review. The live version on ESOUI was used to find what changed.

### Checks performed and results

Complete one row for every applicable criterion. Leave the three package rows `PENDING` before Freeze; Freeze fills them with its verified results. Enter `Yes` or `No` in Changed. Enter `PASS`, `FAIL`, `PENDING`, `UNRESOLVED`, `N/A`, or `ACCEPTED F-<number>` in Result, with concise rationale and evidence. An explicitly author-accepted finding satisfies the release gate without claiming the underlying issue passed or was fixed; use the finding format below and link each affected check as `ACCEPTED F-1: <rationale>`. Use `PENDING` for a review-form criterion not yet assessable because required evidence is outstanding; do not infer a result or mark unperformed tests `FAIL`. In the Pending items subsection, list only review-form criteria whose result is `PENDING`, not tests or metrics as standalone items. Tests, metrics, and process steps/approvals may be mentioned only as missing evidence explaining why a criterion is pending. Use `FAIL` only when an assessed criterion actually failed. A `No` may pass by a cited prior review only when the relevant files and behavior are unchanged. A `Yes` requires assessment of the current source/materials; tests alone are not a pass. Preserve the template's prefilled results, especially author certifications; only populate blank fields unless an existing result is explicitly authorized for revision.

For an author-accepted finding, use one line in Findings in the form `- **F-1 — ACCEPTED BY AUTHOR.** @Tim-P accepted for 1.9.0 [review]: <finding, consequences, and rationale>`, substituting the actual finding number and release version. A failing Release Test Suite run cannot be author-accepted as a UAT waiver or as a passing result; fix and retest it. For other author-accepted failed test results, use `[synthetic-tests x/y]` or `[user-tests x/y]` with the exact recorded pass/fail rate instead of `[review]`. Each accepted finding must be referenced by an affected check. Preserve actual test rates and observations in this review document, not as a history in SavedVariables. SavedVariables may hold the latest result for inspection. Or may be replaced by the addon or otherwise at any time. Only the record at the time of review is preserved (here)

| Check | Changed | Result |
|---|---|---|
| **Package and installation:** Confirm the intended top-level add-on folder(s), matching manifest basenames, and every required runtime file at its intended path; Freeze verifies the release-named folder and manifest-listed files are included exactly once. | Yes | PASS: Freeze verified the single FlobotsBlameGame/ folder and required runtime files. |
| **Package and installation:** Exclude executables unless a documented ESOUI exception permits them; Freeze checks that hidden paths, version-control files, executables, and scripts are absent from the package. | Yes | PASS: Freeze verified hidden paths, version-control files, executables, scripts, and unrelated files are absent. |
| **Package and installation:** Required upload files are the ReadMe, Changelog, and ZIP file; Freeze verifies `ReadMe.bbcode`, `Changelog.bbcode`, and `ReleaseReview.md` are included and byte-verified in the ZIP. | Yes | PASS: Freeze verified ReadMe.bbcode, Changelog.bbcode, and ReleaseReview.md are present and byte-verified. |
| **Package and installation:** If this is a compilation, list all included add-ons in the description. If a WTF folder is included, replace personal information with generic information and inspect the submitted copy. | No | N/A: one add-on, and no WTF folder. |
| **Listing, rights, and uploader certifications:** The description accurately explains the submitted functionality and installation, lists every required dependency at or near the beginning, and uses English where practical. Update details belong in the Changelog, not in place of the description. For console-only releases, state platform support in the name and description. |  | See documentation review |
| **Listing, rights, and uploader certifications:** Record the author's assertion that the submitted files are free of viruses, trojans, spyware, malware, and worms to their knowledge; include ToS/Add-on Terms conformity in the single consolidated confirmation if not already supplied. |  | Certified by @Tim-P |
| **Listing, rights, and uploader certifications:** The add-on is free of charge (including elsewhere), has no paid/trial/time limit, and contains no advertisements, promotions, or nag screens. Submitted code, description, credits, and images are neither harmful nor offensive; names/descriptions contain no profanity. |  | Certified by @Tim-P |
| **Listing, rights, and uploader certifications:** The uploader owns or has submission permission for all material. Credit borrowed code, concepts, assets, and information, including material identified through AI-assisted research; record applicable licenses/permissions. The author confirms they can maintain the resulting code. |  | Certified by @Tim-P |
| **Listing, rights, and uploader certifications:** If AI generated code the author cannot personally verify as correct, efficient, maintainable, and safe, place AI disclosure at the beginning of the description. Disclosure is optional for ideation-only use when the author wrote and validated the final code. Record which case applies. |  | See documentation review |
| **Listing, rights, and uploader certifications:** For a patch/takeover of another author's add-on, record the license, original-author contact and response, and required permission before proceeding. An unanswered request is not permission; unresolved authorization blocks approval. |  | Certified by @Tim-P |
| **Listing, rights, and uploader certifications:** Confirm the listing's patch/companion-add-on option matches the author's intent and that the author monitors ESOUI private messages for moderator requests. Confirm the submission meets the upload requirements assessed in this report. |  | Certified by @Tim-P |
| **Supported functionality:** No gameplay actions run before entering the world or during character selection/creation, loading screens, Crown Store use, scrying, or Tales of Tribute. Necessary add-on initialization is distinct from performing gameplay actions. | No | PASS: the add-on performs no gameplay actions. It only shows messages. |
| **Supported functionality:** No player movement, combat actions, skill casts, movement/combat keybind activation, or quickslot use is triggered by the add-on. | No | PASS: none found in the runtime or the bindings. |
| **Supported functionality:** The player initiates interactions; the add-on does not start them. Any actions performed within an interaction use supported APIs, including the required protected-call mechanism, and stop when the interaction or permission is no longer valid. | No | PASS: the add-on starts and uses no interactions. |
| **Supported functionality:** Public chat is never sent automatically; text may only be prepared for the player to send. Local diagnostic/chat-window output is not public-chat transmission. | Yes | PASS: no public-chat call. The blame messages appear only in the player's own chat window and on their own screen. A commented-out line that opened a chat entry is gone. |
| **Supported functionality:** No bypass of combat/gameplay restrictions, private/locked API use, or loophole exploits. If a feature's permissibility is unresolved, require a supplied ESOUI/ZOS clarification before approval rather than inventing an exception. | No | PASS: only documented public functions are used. |
| **Supported functionality:** No real-time external-service communication or prohibited group-data exchange through MapPings or other workarounds. Runtime file access uses supported saved-variable APIs only; any external non-real-time client must not modify files held in memory by the running game. | No | PASS: no such communication. Data is kept only in saved variables. |
| **Supported functionality:** Runtime-loaded code/assets use supported Lua, XML, and DDS formats plus the manifest, stay within `live/AddOns`, and are no more than three subfolder levels below the manifest. Distinguish runtime-loaded assets from permitted archive documentation/images. | Yes | PASS: the manifest lists Lua and XML files at the top level only. |
| **Supported functionality:** No malicious/disruptive behavior or control of another player's actions. No custom sounds/videos, unsupported external 3D objects, prohibited nameplate/restricted-UI changes, or 2D-projection workaround for restricted 3D markers; any markers use supported APIs and respect location restrictions. | No | PASS: none of these found. The blame messages are jokes that only the player sees. |
| **Manifest and dependencies:** Use `.txt` for PC-only or `.addon` for console support, not both for the same add-on. The UTF-8 manifest has no BOM. Every line is at most 301 bytes; comment lines must also stay within 1,024 characters (the stricter byte limit still applies). | Yes | PASS: one `.txt` manifest in UTF-8, no BOM, longest line 78 bytes. |
| **Manifest and dependencies:** Require `Title`, positive-integer `AddOnVersion`, `APIVersion` (one or two integer values), and the ESOUI/Minion `Version`. Directives use `## Name: value`; repeated directives are used only where supported. Required dependencies use space-separated `Name>=integer` entries; optional dependencies must not become required. | Yes | PASS: Version 1.2.0, AddOnVersion 10200 and APIVersion 101050 101051; the version in `FlobotsBlameGame_Init.lua` matches. |
| **Manifest and dependencies:** Resolve every manifest/XML include relative to its containing file, confirm existence and intended load order, and inspect any variable expansion or special-folder usage. Assess platform-specific directives if present. | Yes | PASS: every listed file exists, and each works in the listed order. No variable expansion. |
| **Manifest and dependencies:** Check the manifest's `APIVersion` and dependency declarations against available source/local evidence. Record runtime API and installed-dependency versions during the step 8 checkout test round when available. Do not claim a runtime version was observed without evidence or infer newest published versions from local files. | Yes | PASS: the game reported API version 101051 during the checkout test round. There are no required libraries. |
| **Manifest and dependencies:** Check dependency minimums and relevant fixes or obsolete bundled-library/LibStub patterns from available evidence. Mark N/A if there are no dependencies. | No | N/A: no required dependencies. |
| **Manifest and dependencies:** For optional dependencies, inspect absence guards. Test loading during checkout UAT when needed and record it. Mark N/A if there are no optional dependencies. | Yes | PASS: LibTimsUtilities is named as optional, but nothing in the add-on calls it, so its absence changes nothing. |
| **Test discovery and coverage:** Identify existing test coverage relevant to changed or specifically risky behavior, and distinguish real implementation coverage from mocks or mirrored expectations. Tests are supplementary evidence; do not require execution of unrelated tests or a new suite just to satisfy this checklist. | Yes | PASS: 16 offline cases run the real add-on code against simulated death events, alone and in a group. The 7 in-game autotests cover the blame texts, their generation, which unit counts for a death, time formatting and speed. |
| **Test discovery and coverage:** Note significant gaps or environmental limits that affect the review, and explain what source/integration paths were inspected instead. Recommend new tests only where justified by risk, not merely to satisfy a fixed checklist. | Yes | PASS: deaths of other group members were tested only offline. How the game delivers the group event was read in its documentation and not seen in the game for this version. |
| **Testing contract:** Assess the add-on against the [testing contract and review checklist](../ReviewTestingContract.md) and record the result and supporting evidence. | Yes | N/A: the add-on has not opted into the contract. Its autotests were run through a temporary test add-on that calls them directly. |
| **Initialization, naming, and saved data:** Prefer locals and one prefixed add-on global table; prefix necessary saved-variable, control, binding, scene, dialog, and event namespace names. Explain necessary global exceptions and material maintainability concerns. | Yes | PASS: one global table, `FlobotsBlameGame`, plus prefixed saved variables, bindings and event names. |
| **Initialization, naming, and saved data:** Initialize saved variables only after the matching `EVENT_ADD_ON_LOADED`, check the add-on name, and unregister completed initialization callbacks. Use supported saved-variable wrappers, appropriate account/character-ID scope, and an intentional NA/EU sharing policy. | Yes | PASS: the unused settings are removed. Only the latest test result is saved. The load listener checks the name and unregisters. |
| **Initialization, naming, and saved data:** Review defaults, persistence, scope isolation, malformed/older data, and preservation of unrelated user settings where changed or otherwise in scope. Review migrations/import/export/cleanup only if implemented or changed. Cite prior or relevant test evidence when available; assess material migration risks without mutating live saved data. | Yes | PASS: the old saved settings held only unused placeholders, so nothing that a player chose is lost. A damaged test-result table stops loading with a clear error. |
| **Core behavior and correctness:** Identify the add-on's main responsibilities and expected outcomes from its code and supplied documentation. Trace representative normal, empty, invalid, boundary, repeated, and interrupted operations as applicable. Inspect changed paths and callers; cite relevant prior or current test evidence only as supporting context, and record material defects or limitations. | Yes | PASS: traced a death of the player alone and in a group, of a group member and of a companion, a revival, and the Blame key. Each death of the player or a group member gives one message, and a companion's gives none. No serious defect found. |
| **Core behavior and correctness:** Review assumptions about API availability, permissions, optional features, state validity, and operation ordering. Check explicit failure handling, recovery, and user-data integrity. Record concrete limitations and maintainability concerns without claiming the code is bug-free. | Yes | PASS: the unit of each event is compared with the player before a message, because the game gives the player two tags in a group. |
| **Events and lifecycle:** Inventory relevant event listeners, hooks, periodic updates, and delayed callbacks. Assess their lifecycle, shared consumers, duplicate prevention, cancellation/cleanup, and stale-state or re-entrant behavior as applicable. For changed paths, inspect registrations and teardown directly; cite existing tests as supporting evidence and note relevant gaps. Always-on registrations may be justified by their purpose and cost. | Yes | PASS: two death listeners, one for the player and one for the group, plus the load listener. They stay on, as announcing deaths is all that the add-on does. No timers and no hooks. |
| **Events and lifecycle:** For frequently firing events, review applicable filters, matching namespace/event IDs, supported parameters, and successful application. Avoid duplicate filter types on one registration; use distinct namespaces where distinct values require them. Assess debounce/coalescing/throttling or other mitigation without assuming every listener needs it. Distinguish code inspection and synthetic invocation from actual game event delivery; assess actual delivery during checkout UAT before Freeze. | Yes | PASS: the game now filters each listener by one unit tag, instead of two on one registration. The player's own death was seen in the game: one event, one message. |
| **User interface and configuration:** Where present, inspect settings, controls, commands, and other user entry points for valid defaults, bounds, state changes, and consistency with documented behavior. Cite relevant existing tests as supporting evidence. Mark UI/configuration checks N/A for add-ons that do not provide them. | Yes | PASS: no settings. The Blame key is unchanged. The Debug Key now runs the autotests instead of listing the group. |
| **User interface and configuration:** Where present, review formatting/localization, messages, notification frequency, visibility/restoration, and separation of local output from public communication. Distinguish code/data inspection from rendering, usability, and actual input handling; obtain human observation during checkout UAT before Freeze. A passing guided test that explicitly asks for and records the user's observation satisfies this for the behavior it covers; do not request a duplicate free-form report. | Yes | PASS: Tim passed the guided step for a death: exactly one message in chat and one on screen. Text is in English only. |
| **Performance and queued operations:** Inspect potentially expensive routines affected by changes or presenting a specific risk: high-frequency callbacks, repeated/bulk work, allocations, polling, data-heavy APIs, and queued/retried operations. Assess scaling, per-frame work, queue bounds, retry limits, ordering, cancellation, and backlog recovery where applicable. Reference lifecycle findings rather than repeating them. | No | PASS: no polling. The work follows a death or a key press and is bounded by the size of the group. |
| **Performance and queued operations:** Assess how identified costs are mitigated through filtering, debounce, coalescing, caching, batching, bounded work, or other appropriate design. Existing measurements may support the assessment but are not required for every routine. Do not demand instrumentation or debounce without a concrete risk. | Yes | PASS: the game filters the events by unit before calling the add-on. |
| **Performance and queued operations:** For relevant existing measurements, record workload/data size, repetitions, timing method, environment, measured values, and the limits used; do not impose universal millisecond targets. Preserve timing-only failures/outliers and assess gameplay impact when material. Do not mutate live data to obtain benchmarks. | Yes | PASS: in the game, 1,000 generated blames stayed within the limit of 100 ms. |

### Test results

For user-observable behavior, a guided test that explicitly asks for and records
the user's Pass satisfies the corresponding UAT observation; cite the test and
result instead of requesting a separate report. Automated results or a UI
trigger alone do not establish a human observation. Record only relevant
behavior or environment differences not covered by passing guided tests.

- 16/16 synthetic tests passed
- 7/7 user driven unit tests passed
- UAT: PASS; runtime identity: 05FA04EF25E37CA2DE9A3B3785A931690C19204315FA70661119B7778294EBAC; In the guided test, Tim passed the step for a death: when they died alone, there was exactly one blame message in chat and one on screen

Further evidence and limits:

- On 2026-12-30, with runtime API 101051, the log of the same test round shows one death event for the player and one blame message.
- The 16 offline cases are one for loading, 11 for deaths and revivals, one for the Blame key, and three for the in-game suite.
- Not proved in the game: the messages for deaths in a group.

### Summary

The source and document review of 1.2.0 found nothing serious. The release announces each death once, through a separate listener for the player and for the group, and no longer saves settings that it never used.


Final package verification passed.### Findings

No serious findings. Minor findings and limitations:

- Messages for deaths in a group are shown by the source and the offline tests only.
- The optional library LibTimsUtilities is named in the manifest but not used. Its presence or absence changes nothing.
- When the player is alone, most messages blame "a shadowy figure". That is how it worked before.

### Pending items


- None.
### Documentation review

| Document | Check | Result |
|---|---|---|
| `Project/Publishing/Source Documents/ReadMe-Header.bbcode` | Does the listing header identify any required dependency (name and minimum version), and include the required AI disclosure when applicable? | PASS: there are no required libraries to name, and it has the AI disclosure. |
| `Project/Publishing/Source Documents/ReadMe-Body.bbcode` | Is the feature overview accurate and up to date with the current implemented add-on? | PASS: checked against the code: who is blamed in a group and alone, and the hotkey. |
| `Project/Publishing/Source Documents/Changelog.bbcode` | Does the changelog accurately cover all cumulative unreleased changes, with the newest version first? | PASS: covers the changes for players since the live version of 2026-10-06. |

### Version recommendation

1.2.0 AGREED by Tim on 2026-12-30: changed behaviour, compatible with the version before.

### Changes reviewed

- `FlobotsBlameGame.lua`: the whole file was read. Changed or new since the live version: `IsAnnouncedUnit`, `OnUnitDied`, `InitializeDiagnostics`, `Initialize`, `RunReleaseUnitTests` and `Debug`; `listGroupMembers` is gone.
- `FlobotsBlameGame_Init.lua`: the version, and the settings names that are gone.
- `FlobotsBlameGame_Utils.lua`: the whole file was read, including `DebugMessage` and `FormatTime`.
- `FlobotsBlameGame_UnitTests.lua`: new; the whole file was read.
- `FlobotsBlameGame_Variables.lua` and `Bindings.xml`: read.

No other code changes were present and so they were not rechecked.
