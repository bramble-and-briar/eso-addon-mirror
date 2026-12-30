# ESOUI Release Standards Review

## Review for release of InventoryCompanion
Status: [Approved for Release]
Reviewed (UTC): 2026-12-30T10:36:00Z
Reviewer: Claude (Claude Code), in sessions separate from the ones that wrote the code
Add-on: InventoryCompanion
Reviewed source: commit a2137c44
Baseline review: approved v1.11.0 review, tag v1.11.0
Review mode: DELTA
Release version: 1.11.1
Release commit: e509e0ddfa24381ab985bb638047232cca243f95
Report location: ReleaseReview.md in the checkout root; Freeze packages the completed review
Review status: COMPLETE - no open findings

### Review scope

Everything that changed since v1.11.0, up to ac98e939, was reviewed by a session that did not write it. The small fixes that followed from that review, in a2137c44, have not had a separate review. They are covered by the offline tests and the in-game round. This release answers points from Baertram's review of 1.11.0 on ESOUI.

### Checks performed and results

| Check | Changed | Result |
|---|---|---|
| **Package and installation:** Confirm the intended top-level add-on folder(s), matching manifest basenames, and every required runtime file at its intended path; Freeze verifies the release-named folder and manifest-listed files are included exactly once. | Yes | PASS: Freeze verified the single InventoryCompanion/ folder and required runtime files. |
| **Package and installation:** Exclude executables unless a documented ESOUI exception permits them; Freeze checks that hidden paths, version-control files, executables, and scripts are absent from the package. | Yes | PASS: Freeze verified hidden paths, version-control files, executables, scripts, and unrelated files are absent. |
| **Package and installation:** Required upload files are the ReadMe, Changelog, and ZIP file; Freeze verifies `ReadMe.bbcode`, `Changelog.bbcode`, and `ReleaseReview.md` are included and byte-verified in the ZIP. | Yes | PASS: Freeze verified ReadMe.bbcode, Changelog.bbcode, and ReleaseReview.md are present and byte-verified. |
| **Listing:** The description explains the functionality, lists the required dependencies near the beginning and carries the AI disclosure. | Yes | See documentation review |
| **Uploader certifications:** The files are free of malware, the add-on is free of charge with no advertisements, and the uploader has the rights to all material. | No | Certified by @Tim-P |
| **Supported functionality:** No player movement, combat actions, skill casts or quickslot use, and no public chat is sent. | Yes | PASS: none found. The checks that replaced game functions are no longer in the add-on. |
| **Supported functionality:** Items move only through supported calls, and stop when the interaction ends. | Yes | PASS: Quick Transfers and the right-click transfers move items as before. The old bank test command, which moved a real item, is removed. |
| **Supported functionality:** No external communication, and only Lua and XML are loaded. | No | PASS: unchanged. |
| **Manifest and dependencies:** Correct format, files that exist, and guards for optional add-ons. | Yes | PASS: LibCustomMenu 7.3.0 or newer is now listed as required, and FCO ItemSaver as optional. A search of every name the code uses found no other unlisted library. Every listed file exists. |
| **Saved data:** Older settings convert without loss, and damaged data is handled. | No | PASS: neither the settings version nor the diagnostic format changed. |
| **Core behavior:** The changed paths and their callers work as documented. | Yes | PASS: the right-click entries use LibCustomMenu's registration. They are added once, after the game's own entries. |
| **Events and lifecycle:** Listeners and timers stop when they are not needed. | Yes | PASS: every inventory slot listener in normal use is now filtered by bag. |
| **User interface:** Settings, buttons and commands match the documentation. | Yes | PASS: the manual describes the read-only checks that /ictest now runs. Attributes that ESO does not have were removed from the layout files. |
| **Performance:** No expensive work runs repeatedly without need. | Yes | PASS: no repeating work was added, and the slot listeners now fire only for the bags they need. |

### Test results

- 611/611 synthetic tests passed
- 108/108 user driven unit tests passed
- UAT: PASS; runtime identity: BC1A7A1A0F1454A66EE57DDC8243811F4158C51B378CB6B6E4558117CAFB5883; Tim passed all four guided steps in the game: the right-click entries appear once and together with the rest of the menu, a single deposit and withdrawal, a Quick Transfer of a group each way, and the look and right-click menus of the panels.

The tests that replace game functions now run from a private test add-on, against exactly the files that are released.

### Summary

The review is complete with no open findings, and the in-game checks passed. Only the final package checks remain.


Final package verification passed.### Findings

- No open findings. The review found nothing serious. Its small findings were fixed, apart from the limitation below.
- Known limitation: "Add to Tracked Items" does not appear on an item for which the game itself offers no menu, such as a worn item while the character is dead.
- Not checked in the game: starting without LibCustomMenu.

### Pending items


- None.
### Documentation review

| Document | Check | Result |
|---|---|---|
| `Project/Publishing/Source Documents/ReadMe-Header.bbcode` | Does it name the required dependencies and include the AI disclosure? | PASS |
| `Project/Publishing/Source Documents/ReadMe-Body.bbcode` | Is the feature overview accurate and up to date? | PASS |
| `Project/Publishing/Source Documents/Changelog.bbcode` | Does it cover all changes since the last release, newest version first? | PASS |

### Version recommendation

1.11.1, agreed by the author: it holds fixes, and settings are unchanged. It adds one required library.

### Changes reviewed

- Removed: `Core/AutoCategoryInvestigation.lua`, `Core/AcceptanceTests.lua`, `Core/RuleTests.lua`.
- Changed in `Core`: `Constants`, `ContextMenus`, `DiagnosticLog`, `Init` (version only), `Settings`, `Tests`.
- Changed in `Tracking`: `AutoCategoryIntegration`, `CurrencyPanel.xml`, `EditPanelGroupsTab`, `ItemTrackerPanel.lua` and `.xml`.
- Changed in `Banking`: `BankTransfers`, `ItemTransfersPanel`, `ResourceProgressBars.xml`.
- Changed elsewhere: the manifest.
