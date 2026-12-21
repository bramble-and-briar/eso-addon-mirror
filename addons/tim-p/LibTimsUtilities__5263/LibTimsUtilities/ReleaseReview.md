
# ESOUI Release Standards Review

Use this template for any ESO add-on, regardless of its features, test framework, or release tooling. The report layout and review standards are together here: the standards are listed in the checks table. The release checklist defines the process. The timestamp is an audit record, not a freshness gate.

##Review for release of LibTimsUtilities
Status: [Approved for Release]
Reviewed (UTC): 2026-12-21T11:25:06Z
Reviewer: AI assistant using Copilot SDK in VS Code; model not available
Add-on: LibTimsUtilities
Reviewed source: commit `51bed55` (runtime files and manifest; based on v1.0.0 source commit `0f85a5d3d3f302500cf18eb58759ffa1856041d2`)
Baseline review: approved `ReleaseReview.md` at v1.0.0, source release commit `0f85a5d3d3f302500cf18eb58759ffa1856041d2`, reviewed 2026-12-20T19:59:14Z
Review mode: DELTA
Release version: 1.1.0
Release commit: d03a58e4672c5cce9c1e81d8c3dc4b8aa2fe68b2
Report location: ReleaseReview.md in the checkout root; Freeze packages the completed review
Review status: COMPLETE - no findings

Before Freeze, leave Status `[Not Approved]` and keep only the three package checks pending. Freeze completes those checks and sets Status to `[Approved for Release]` only when all checks pass, no findings remain unresolved, and Pending items is `- None.`. UAT is Tim's action step once preparation is complete; this status does not substitute for Tim's UAT observations or his single release approval.



### Review scope

- [ ] Record the reviewed release source identity and comparison baseline. Use DELTA for routine reviews with an identifiable approved baseline; explain FULL for a first baseline, unavailable/unverifiable baseline, broad architectural changes, or a specific concern requiring complete inspection. A previous ZIP or test report alone is not an approved source-review baseline.

### Checks performed and results

Complete one row for every applicable criterion. Leave the three package rows `PENDING` before Freeze; Freeze fills them with its verified results. Enter `Yes` or `No` in Changed. Enter `PASS`, `FAIL`, `PENDING`, `UNRESOLVED`, `N/A`, or `ACCEPTED F-<number>` in Result, with concise rationale and evidence. An explicitly author-accepted finding satisfies the release gate without claiming the underlying issue passed or was fixed; use the finding format below and link each affected check as `ACCEPTED F-1: <rationale>`. Use `PENDING` for a review-form criterion not yet assessable because required evidence is outstanding; do not infer a result or mark unperformed tests `FAIL`. In the Pending items subsection, list only review-form criteria whose result is `PENDING`, not tests or metrics as standalone items. Tests, metrics, and process steps/approvals may be mentioned only as missing evidence explaining why a criterion is pending. Use `FAIL` only when an assessed criterion actually failed. A `No` may pass by a cited prior review only when the relevant files and behavior are unchanged. A `Yes` requires assessment of the current source/materials; tests alone are not a pass. Preserve the template's prefilled results, especially author certifications; only populate blank fields unless an existing result is explicitly authorized for revision.

For an author-accepted finding, use one line in Findings in the form `- **F-1 — ACCEPTED BY AUTHOR.** @Tim-P accepted for 1.9.0 [review]: <finding, consequences, and rationale>`, substituting the actual finding number and release version. A failing Release Test Suite run cannot be author-accepted as a UAT waiver or as a passing result; fix and retest it. For other author-accepted failed test results, use `[synthetic-tests x/y]` or `[user-tests x/y]` with the exact recorded pass/fail rate instead of `[review]`. Each accepted finding must be referenced by an affected check. Preserve actual test rates and observations in this review document, not as a history in SavedVariables. SavedVariables may hold the latest result for inspection. Or may be replaced by the addon or otherwise at any time. Only the record at the time of review is preserved (here)

| Check | Changed | Result |
|---|---|---|
| **Package and installation:** Confirm the intended top-level add-on folder(s), matching manifest basenames, and every required runtime file at its intended path; Freeze verifies the release-named folder and manifest-listed files are included exactly once. | Yes | PASS: Freeze verified the single LibTimsUtilities/ folder and required runtime files. |
| **Package and installation:** Exclude executables unless a documented ESOUI exception permits them; Freeze checks that hidden paths, version-control files, executables, and scripts are absent from the package. | Yes | PASS: Freeze verified hidden paths, version-control files, executables, scripts, and unrelated files are absent. |
| **Package and installation:** Required upload files are the ReadMe, Changelog, and ZIP file; Freeze verifies `ReadMe.bbcode`, `Changelog.bbcode`, and `ReleaseReview.md` are included and byte-verified in the ZIP. | Yes | PASS: Freeze verified ReadMe.bbcode, Changelog.bbcode, and ReleaseReview.md are present and byte-verified. |
| **Package and installation:** If this is a compilation, list all included add-ons in the description. If a WTF folder is included, replace personal information with generic information and inspect the submitted copy. | No | N/A: this is not a compilation and no WTF folder is included. |
| **Listing, rights, and uploader certifications:** The description accurately explains the submitted functionality and installation, lists every required dependency at or near the beginning, and uses English where practical. Update details belong in the Changelog, not in place of the description. For console-only releases, state platform support in the name and description. | Yes | PASS: See documentation review. |
| **Listing, rights, and uploader certifications:** Record the author's assertion that the submitted files are free of viruses, trojans, spyware, malware, and worms to their knowledge; include ToS/Add-on Terms conformity in the single consolidated confirmation if not already supplied. | Yes | Certified by @Tim-P |
| **Listing, rights, and uploader certifications:** The add-on is free of charge (including elsewhere), has no paid/trial/time limit, and contains no advertisements, promotions, or nag screens. Submitted code, description, credits, and images are neither harmful nor offensive; names/descriptions contain no profanity. | Yes | Certified by @Tim-P |
| **Listing, rights, and uploader certifications:** The uploader owns or has submission permission for all material. Credit borrowed code, concepts, assets, and information, including material identified through AI-assisted research; record applicable licenses/permissions. The author confirms they can maintain the resulting code. | Yes | Certified by @Tim-P |
| **Listing, rights, and uploader certifications:** If AI generated code the author cannot personally verify as correct, efficient, maintainable, and safe, place AI disclosure at the beginning of the description. Disclosure is optional for ideation-only use when the author wrote and validated the final code. Record which case applies. | Yes | PASS: See documentation review. |
| **Listing, rights, and uploader certifications:** For a patch/takeover of another author's add-on, record the license, original-author contact and response, and required permission before proceeding. An unanswered request is not permission; unresolved authorization blocks approval. | Yes | Certified by @Tim-P |
| **Listing, rights, and uploader certifications:** Confirm the listing's patch/companion-add-on option matches the author's intent and that the author monitors ESOUI private messages for moderator requests. Confirm the submission meets the upload requirements assessed in this report. | Yes | Certified by @Tim-P |
| **Supported functionality:** No gameplay actions run before entering the world or during character selection/creation, loading screens, Crown Store use, scrying, or Tales of Tribute. Necessary add-on initialization is distinct from performing gameplay actions. | No | PASS: unchanged since the approved v1.0.0 review. |
| **Supported functionality:** No player movement, combat actions, skill casts, movement/combat keybind activation, or quickslot use is triggered by the add-on. | No | PASS: unchanged since the approved v1.0.0 review. |
| **Supported functionality:** The player initiates interactions; the add-on does not start them. Any actions performed within an interaction use supported APIs, including the required protected-call mechanism, and stop when the interaction or permission is no longer valid. | No | PASS: unchanged since the approved v1.0.0 review. |
| **Supported functionality:** Public chat is never sent automatically; text may only be prepared for the player to send. Local diagnostic/chat-window output is not public-chat transmission. | No | PASS: unchanged since the approved v1.0.0 review. |
| **Supported functionality:** No bypass of combat/gameplay restrictions, private/locked API use, or loophole exploits. If a feature's permissibility is unresolved, require a supplied ESOUI/ZOS clarification before approval rather than inventing an exception. | No | PASS: unchanged since the approved v1.0.0 review. |
| **Supported functionality:** No real-time external-service communication or prohibited group-data exchange through MapPings or other workarounds. Runtime file access uses supported saved-variable APIs only; any external non-real-time client must not modify files held in memory by the running game. | No | PASS: unchanged since the approved v1.0.0 review. |
| **Supported functionality:** Runtime-loaded code/assets use supported Lua, XML, and DDS formats plus the manifest, stay within `live/AddOns`, and are no more than three subfolder levels below the manifest. Distinguish runtime-loaded assets from permitted archive documentation/images. | No | PASS: unchanged since the approved v1.0.0 review. |
| **Supported functionality:** No malicious/disruptive behavior or control of another player's actions. No custom sounds/videos, unsupported external 3D objects, prohibited nameplate/restricted-UI changes, or 2D-projection workaround for restricted 3D markers; any markers use supported APIs and respect location restrictions. | No | PASS: unchanged since the approved v1.0.0 review. |
| **Manifest and dependencies:** Use `.txt` for PC-only or `.addon` for console support, not both for the same add-on. The UTF-8 manifest has no BOM. Every line is at most 301 bytes; comment lines must also stay within 1,024 characters (the stricter byte limit still applies). | Yes | PASS: PC-only `.txt` manifest; UTF-8 without BOM and every line is within 301 bytes. |
| **Manifest and dependencies:** Require `Title`, positive-integer `AddOnVersion`, `APIVersion` (one or two integer values), and the ESOUI/Minion `Version`. Directives use `## Name: value`; repeated directives are used only where supported. Required dependencies use space-separated `Name>=integer` entries; optional dependencies must not become required. | Yes | PASS: Title, APIVersion 101051, Version 1.1.0 and AddOnVersion 10100 are synchronized; no dependencies. |
| **Manifest and dependencies:** Resolve every manifest/XML include relative to its containing file, confirm existence and intended load order, and inspect any variable expansion or special-folder usage. Assess platform-specific directives if present. | No | PASS: unchanged since the approved v1.0.0 review. |
| **Manifest and dependencies:** Check the manifest's `APIVersion` and dependency declarations against available source/local evidence. Record runtime API and installed-dependency versions during the step 8 checkout test round when available. Do not claim a runtime version was observed without evidence or infer newest published versions from local files. | Yes | PASS: checkout UAT observed runtime API 101051, matching manifest APIVersion 101051; no dependencies are declared. |
| **Manifest and dependencies:** Check dependency minimums and relevant fixes or obsolete bundled-library/LibStub patterns from available evidence. Mark N/A if there are no dependencies. | No | N/A: the manifest declares no dependencies. |
| **Manifest and dependencies:** For optional dependencies, inspect absence guards. Test loading during checkout UAT when needed and record it. Mark N/A if there are no optional dependencies. | No | N/A: the manifest declares no optional dependencies. |
| **Test discovery and coverage:** Identify existing test coverage relevant to changed or specifically risky behavior, and distinguish real implementation coverage from mocks or mirrored expectations. Tests are supplementary evidence; do not require execution of unrelated tests or a new suite just to satisfy this checklist. | Yes | PASS: 30/30 library tests, 14/14 tester integration tests, and 16 release-reader assertions cover contract results, progress, stale attempts, failure handling and result parsing. |
| **Test discovery and coverage:** Note significant gaps or environmental limits that affect the review, and explain what source/integration paths were inspected instead. Recommend new tests only where justified by risk, not merely to satisfy a fixed checklist. | Yes | PASS: offline stubs do not prove ESO event delivery or UI rendering; these remain for checkout UAT. |
| **Testing contract:** Assess the add-on against the [testing contract and review checklist](../ReviewTestingContract.md) and record the result and supporting evidence. | Yes | PASS: provider definitions, methods, per-review results, failure details and progress were checked against the contract and covered by tests. |
| **Initialization, naming, and saved data:** Prefer locals and one prefixed add-on global table; prefix necessary saved-variable, control, binding, scene, dialog, and event namespace names. Explain necessary global exceptions and material maintainability concerns. | Yes | PASS: new provider methods and result keys use the existing library namespace and diagnostics root. |
| **Initialization, naming, and saved data:** Initialize saved variables only after the matching `EVENT_ADD_ON_LOADED`, check the add-on name, and unregister completed initialization callbacks. Use supported saved-variable wrappers, appropriate account/character-ID scope, and an intentional NA/EU sharing policy. | Yes | PASS: diagnostics initialization remains behind the matching add-on-loaded event; no new saved-variable file or scope. |
| **Initialization, naming, and saved data:** Review defaults, persistence, scope isolation, malformed/older data, and preservation of unrelated user settings where changed or otherwise in scope. Review migrations/import/export/cleanup only if implemented or changed. Cite prior or relevant test evidence when available; assess material migration risks without mutating live saved data. | Yes | PASS: contract data is initialized without replacing unrelated diagnostics; malformed saved results are reported. |
| **Core behavior and correctness:** Identify the add-on's main responsibilities and expected outcomes from its code and supplied documentation. Trace representative normal, empty, invalid, boundary, repeated, and interrupted operations as applicable. Inspect changed paths and callers; cite relevant prior or current test evidence only as supporting context, and record material defects or limitations. | Yes | PASS: provider methods, results and caller flows reviewed; independent code review found no significant issues. |
| **Core behavior and correctness:** Review assumptions about API availability, permissions, optional features, state validity, and operation ordering. Check explicit failure handling, recovery, and user-data integrity. Record concrete limitations and maintainability concerns without claiming the code is bug-free. | Yes | PASS: API inputs are validated; review IDs and callback attempts are checked; current failures replace prior results. |
| **Events and lifecycle:** Inventory relevant event listeners, hooks, periodic updates, and delayed callbacks. Assess their lifecycle, shared consumers, duplicate prevention, cancellation/cleanup, and stale-state or re-entrant behavior as applicable. For changed paths, inspect registrations and teardown directly; cite existing tests as supporting evidence and note relevant gaps. Always-on registrations may be justified by their purpose and cost. | Yes | PASS: observed-test callbacks are cancelled or invalidated and stale completions are rejected; offline regressions pass. |
| **Events and lifecycle:** For frequently firing events, review applicable filters, matching namespace/event IDs, supported parameters, and successful application. Avoid duplicate filter types on one registration; use distinct namespaces where distinct values require them. Assess debounce/coalescing/throttling or other mitigation without assuming every listener needs it. Distinguish code inspection and synthetic invocation from actual game event delivery; assess actual delivery during checkout UAT before Freeze. | Yes | PASS: guided in-game messaging test passed 1/1, including actual chat/HUD delivery checks. |
| **User interface and configuration:** Where present, inspect settings, controls, commands, and other user entry points for valid defaults, bounds, state changes, and consistency with documented behavior. Cite relevant existing tests as supporting evidence. Mark UI/configuration checks N/A for add-ons that do not provide them. | Yes | PASS: the trigger routes to the existing icon picker; no new settings or controls are added to the library. |
| **User interface and configuration:** Where present, review formatting/localization, messages, notification frequency, visibility/restoration, and separation of local output from public communication. Distinguish code/data inspection from rendering, usability, and actual input handling; obtain human observation during checkout UAT before Freeze. | Yes | PASS: guided in-game checks covered message visibility/readability and the picker interaction. |
| **Performance and queued operations:** Inspect potentially expensive routines affected by changes or presenting a specific risk: high-frequency callbacks, repeated/bulk work, allocations, polling, data-heavy APIs, and queued/retried operations. Assess scaling, per-frame work, queue bounds, retry limits, ordering, cancellation, and backlog recovery where applicable. Reference lifecycle findings rather than repeating them. | Yes | PASS: test runs are finite, paced and cancellable; existing performance coverage remains in the suite. |
| **Performance and queued operations:** Assess how identified costs are mitigated through filtering, debounce, coalescing, caching, batching, bounded work, or other appropriate design. Existing measurements may support the assessment but are not required for every routine. Do not demand instrumentation or debounce without a concrete risk. | Yes | PASS: paced work and attempt invalidation prevent stale queued callbacks from changing current results. |
| **Performance and queued operations:** For relevant existing measurements, record workload/data size, repetitions, timing method, environment, measured values, and the limits used; do not impose universal millisecond targets. Preserve timing-only failures/outliers and assess gameplay impact when material. Do not mutate live data to obtain benchmarks. | No | PASS: unchanged since the approved v1.0.0 review. |

### Test results

- 30/30 synthetic tests passed
- 14/14 tester harness tests passed using an isolated Lua 5.1 runtime
- Release-reader tests passed 16 assertions.
- 5/5 user driven unit tests passed
- Checkout UAT: the Release Test Suite recorded 2/2 groups (unit suite and guided messaging list) for 1.1.0, with no failures. Review ID: `1797850530-51840608-1`.
- UAT: PASS; runtime identity: 8249B951608798C799DD03285A5BD65D79A3D70880F14F5EC28CBFE5863E7DDB; Tim's functionality report: he clicked Pass for the guided picker prompt asking him to select an icon and change its colour; runtime API 101051.

After step 8 UAT passes, replace `PENDING` with `PASS` and retain this exact one-line format.
-

### Summary

The implementation passed independent code review, offline tests, and guided in-game UAT. Runtime API 101051 was observed and matches the manifest. Only the three Freeze package checks remain; this review is not approved for release.


Final package verification passed.### Findings

- No confirmed source findings in the assessed scope.

### Pending items


- None.
### Documentation review

| Document | Check | Result |
|---|---|---|
| `Project/Publishing/Source Documents/ReadMe-Header.bbcode` | Does the listing header identify any required dependency (name and minimum version), and include the required AI disclosure when applicable? | PASS: AI disclosure is at the beginning; the manifest declares no dependencies. |
| `Project/Publishing/Source Documents/ReadMe-Body.bbcode` | Is the feature overview accurate and up to date with the current implemented add-on? | PASS: Terminology updated as requested; the overview accurately describes the library, installation, and Release Test Suite. |
| `Project/Publishing/Source Documents/Changelog.bbcode` | Does the changelog accurately cover all cumulative unreleased changes, with the newest version first? | PASS: 1.1.0 records review-testing progress with runtime API metadata and the guided messaging and manual icon-picker checks. |

### Version recommendation

Agreed 1.1.0: the release adds a backward-compatible review-testing API and progress reporting.

### Changes reviewed

- `LibTimsUtilities.lua`: version declaration, diagnostics initialization, and review-test API setup.
- `LibTimsUtilities_UnitTests.lua`: `RunReleaseUnitTests`, `reviewtests.TriggerUnitTests`, and `reviewtests.writeReviewProgress`, including runtime API metadata.
- `LibTimsUtilities_ObservedTests.lua`: `InitializeReviewTestData`, `reviewtests.SetRemote`, `reviewtests.TriggerUI`, `reviewtests.TriggerTestStep`, `reviewtests.onPass`, and `reviewtests.onFail`; observed-output capture, guided picker flow, and stale-attempt handling.
- Examined the tester's provider registration, review-round setup, guided-test actions, and result aggregation as callers of this API.
- The W1/W2 runtime changes at commit `51bed55` were independently reviewed; no significant issues were found.