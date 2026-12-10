### Version 2026.12.09.01.04 [ December 9th 2026 ]
*   **Scheduler:**
    *   Jobs take turns across frames, so one heavy step no longer holds up the jobs after it.
    *   Added adaptive = true: the budget grows 1 ms per smooth frame to 12 ms (10 on console) and halves on a drop.
    *   It resets when the last adaptive job ends; APH-Profiler uses it instead of setting the budget for every add-on.
    *   An error in a job or its onDone, onError or onCancel reaches the game's error handler with its traceback.
    *   The other jobs carry on next frame, and onError gets the error text.
    *   Added ScheduleSequence (step functions or ms waits, job:Then adds one), plus job:Delay, job:Pause, job:Resume and SchedulePairs.
    *   Added GetSchedulerStats, ForEachScheduledJob and job:GetStats: steps, time, longest step and frames per job.
    *   GetSchedulerStats also says when 32 or more jobs wait at once.
    *   Added ScheduleFor, ScheduleEach, ScheduleWhile and ScheduleSort: as many items per step as the budget allows.
    *   Added join, background and resumeAfterError options.
    *   Fixed StepCleanup able to run without end when the game's own collection finished its cycles; every finished cycle counts now.
    *   StepCleanup takes larger steps and reads the clock less often: half the calls for the same cleanup.
    *   The console add-on CPU allowance is read once a frame instead of after every step; PC skips the check.
    *   Added settings panel with an Adaptive toggle and a Background work per frame (ms) slider: 1 to 12 ms (10 on console), 3 by default (2 on console).
    *   Adaptive is on by default and greys the slider out; turned off, the slider's value is used every frame, ahead of SetSchedulerBudgetMs and adaptive growth.
    *   Low add-on memory still drops the budget to 1 ms.
    *   The panel has a Bug Report button and Reset to Defaults, and says once in chat when LibAddonMenu-2.0 (PC) or LibHarvensAddonSettings (console) is missing or too old.
*   **Map and Travel:**
    *   Added CreateMapMark and BuildMapMarkSettings: a circle or rounded map mark in 9 colors, Random or Rainbow, that can pulse.
    *   Added FindNearestWayshrine, GetRecallBlock, OfferFastTravel, FindWayIntoZone, FindMapPins, GetMapIdForTile and zone helpers.
    *   Added FindQuestGivers, HasQuestGiverData and PickQuestGiverMap, reading LibQuestData when installed.
    *   Added SetMapWaypoint: a waypoint by world position the compass shows, or a map ping when the game refuses.
    *   Added GetMapIdForZone: scans map ids when the game has none for a zone, such as The Scholarium.
    *   FindMapPins can keep station pins only, skipping a merchant-list pin beside a matching icon.
    *   RequestHouseJump closes the menu as the jump starts, so an open menu can't stop it.
    *   FindWayIntoZone can skip friend, group and guild member ways.
*   **Jumps and Highlights:**
    *   Added FlashControl, FlashAndFollow, WhenSettled, WaitUntil, SelectInList and SelectWhenListed for arrival highlights.
    *   Added ShowSkill, ShowSkillByAbility, FlashSkillRow, SelectGamepadSkillLine and AimChampionCursor.
    *   AimChampionCursor waits for the zoom, centers on the star and gives up after 3 seconds.
    *   Added SelectGamepadInventoryTab, and a retries value for AfterSceneShown.
    *   Added GetDataSource, FindScrollEntry, FindScrollControl, FlashScrollRow and SelectScrollRow for ZO_ScrollList rows.
    *   SelectScrollRow can skip its flash.
*   **Helpers:**
    *   Added AskText, CreateCompassLine, SplitSavedText, JoinSavedText, DeepCopy and MeasureWrappedText.
    *   Added GetWidestLine, PickTickStep, CheckSettingsLibraries, WarnOnceAboutLibraries and ShowMissingLibraryWarning.
    *   ShowDialogChained takes onShown, which runs once the dialog is on screen, on keyboard and controller.
    *   Added KeepChangedBinds, ApplyKeptBinds, CountKeptBinds, ForgetKeptBinds, WatchKeptBinds, UnwatchKeptBinds and GetSavedBindCounts.
    *   Kept bindings live in the add-on's own save and stop counting toward the game's limit.
    *   KeepChangedBinds rebinds a key out of combat when the game won't take it as a default while it's bound, and also returns how many wait for the next login.
    *   Added RestoreKeptBinds: after login, binds kept keys the game dropped, waiting for combat to end.
    *   Added AllowBindsPastLimit: the Bind button in Controls stays on past the game's saved key binding limit, with a note saying the add-on keeps it.
    *   WatchKeptBinds can keep bindings made past the limit, and compares modifier keys in any order.
    *   RegisterKeybindDefaults drops marks saved before its earlier fix once, so lost defaults such as APH-Search's Alt+S come back.
    *   Added CallUntilError, HasCallFailed, ClearCallFailure, CallEach and CallEachNextFrame.
    *   Added HashText: a 32-character hash of a text.
    *   Added CanChangeGameSettings: false where the game keeps its settings to itself, as on console.
*   **Gamepad:**
    *   Added Add-On Settings to the gamepad main menu on PC, listing every LibAddonMenu-2.0 and LibHarvensAddonSettings panel.
    *   Add-On Settings handles ticks, lists, sliders, text boxes, buttons, icon and color pickers; custom rows stay keyboard-only.
    *   Add-On Settings: Search all settings finds settings and panels across every panel and submenu.
    *   Add-On Settings: Y resets a setting to its LibAddonMenu-2.0 or LibHarvensAddonSettings default.
    *   Add-On Settings: multi-select dropdowns open a page with All, None and every choice, within the add-on's limit.
    *   Add-On Settings: Recently changed lists the last ten settings you changed, kept per server for a week.
    *   Add-On Settings: Reset all to defaults resets a panel after a confirm, running the add-on's own reset.
    *   Add-On Settings leaves out settings marked keyboardOnly, such as key bindings, and counts them in the keyboard menu note.
    *   Add-On Settings: sliders get a Type a number row and show the add-on's decimals, format and unit.
    *   Add-On Settings: icon pickers show as a list of their icons.
    *   Add-On Settings: dropdown choices show their tooltips and keep the add-on's sort order.
    *   Add-On Settings: a setting's warning and reload-UI note show in its tooltip.
    *   Add-On Settings: an add-on's notes show in the tooltip: the page's or section's notes on every setting under them, a note between settings on the one after it.
    *   Add-On Settings: a note with no setting after it stays a row, named by its title or first words; headers line up with the rows.
    *   Add-On Settings: About shows author, version and links; X opens a setting's help page.
    *   Add-On Settings: links ask before opening and show the address, like the keyboard add-on menu.
    *   Add-On Settings lists panels made before LibAPH loaded. (without GetOptionsTable, after one keyboard visit)
    *   Add-On Settings: gamepadPreview on a custom control draws a live example in the tooltip panel.
    *   ShowGamepadTextEntry takes textType.
    *   Added ShowGamepadOptions: a gamepad list of ticks and choices under headers; ticks flip in place.
    *   ShowGamepadTextEntry takes onOptions and optionsText for a Y button.
    *   ShowGamepadTextEntry takes ghost and ghostText: a fitting completion shows greyed and holding RT fills it in.
    *   In Add-On Settings, add-on panels, ShowGamepadOptions and ShowGamepadPicker the triggers jump 10 rows or to a header.
    *   Held triggers and D-pad repeat there; a D-pad tap moves one row.
    *   Added AttachGamepadListKeys and DetachGamepadListKeys, for the same jumps in an add-on's own gamepad list.
    *   The right stick scrolls long tooltips in Add-On Settings and LibAPH's gamepad dialogs, as in the game's own.
    *   Added IsGamepadUI, ByInputMode, GetBoldFontFace and GetMediumFontFace, for console and PC gamepad mode.
    *   Menus use gamepad fonts and row heights on PC in gamepad mode, checked on every open.
    *   Status lines take opts.padFont and opts.padWidth, restyle after a switch and sit lower in PC gamepad mode.
    *   Graph labels, search bar ghost text and the memory display use gamepad fonts on PC in gamepad mode.
    *   In my APH add-ons' console settings the triggers jump 10 rows or to a section.
    *   Added RegisterPadSettingsPanel, for those jumps in an add-on's console panel; the Links helpers call it.
    *   In Add-On Settings on PC, How it works shows on the first setting of its part only.
    *   Window positions follow the game's HUD screens for the right-stick move and default spot, without watching every screen change.
    *   Added UiModeStore, UiModeValue, CreateUiModeLayout and WatchUiMode: keyboard and gamepad mode on PC keep their own settings.
    *   Added IsPcGamepadUi.
    *   The shared search bar keeps its own spot in keyboard and gamepad mode on PC.
    *   Added RegisterLamOptions: LibAddonMenu-2.0 gets the list without gamepadOnly rows, Add-On Settings gets all.
    *   Added KeyboardControls and CloseGamepadSettings.
    *   CreateGamepadResizer takes maxWidth, maxHeight and onStick, and a wait time in ToggleGamepadResize.
    *   CreateWindowPosition takes a resizer: the left stick resizes while the right stick moves.
    *   Status windows resize with the left stick.
    *   ShowGamepadTextEntry takes allowEmpty: A accepts an empty box.
    *   Scroll list windows work with a controller: the D-pad picks rows, A ticks or clicks, Y lists the window's buttons, B closes.
    *   Scroll list rows with rename or delete buttons open them as a menu with a controller.
*   **Settings Menu:**
    *   Added Search all settings and Recently changed at the top of the console add-on list. (LibHarvensAddonSettings)
    *   Added Search all settings and Recently changed at the top of the PC add-on list. (LibAddonMenu-2.0)
    *   Results change settings in place; on PC a click on a panel title opens that panel.
    *   A panel that errors while it is read is left out of Search all settings.
    *   The PC add-on list's search box now finds Search all settings by any setting name.
    *   Search all settings and Recently changed are cyan with an icon in the PC and console add-on lists and in Add-On Settings.
    *   Added noControlNeeded option, for a setting that works before its control is built.
    *   A panel that errors while the search screen opens is left out, and the screen opens again without it.
    *   Settings pages remember where you scrolled, once per session, kept per server.
    *   That covers APH panels in the keyboard and console menus and every panel in Add-On Settings.
    *   Added GetSettingsSpot and SetSettingsSpot.
    *   Fixed choice lists in the settings panel menu showing "nil" when nothing is picked; they show only their name now.
*   **Tooltips:**
    *   Fixed menu row tooltips in a fixed-size box; they fit their text and only wrap at the widest size.
    *   Fixed plain text tooltips on scroll list rows using the wide item card; they use the game's text tooltip now.
*   **Search Bar:**
    *   The shared search bar gets history keys, greyed completion, match highlighting and a syntax reminder.
    *   Added emptyHint option: the add-on's own hint shows as a tooltip when a search finds nothing.
    *   With a controller, Y in the search box opens Options: recent searches, the add-on's entries, Active scope and scope ticks.
    *   The gamepad scope list is grouped like the keyboard menu, so Map opens its own list.
    *   With a controller the search box shows greyed completion; hold RT to fill it in. (on console once the keyboard closes)
*   **Helpers:**
    *   Added ColorToHex and Colorize, shared by APH-FPSGraph, APH-On Manager, ALC Benchmark and APH-ccessibility.
    *   Added TintSettings and TintConsoleSettings: green section titles, cyan buttons, red for buttons that warn first.
    *   Status windows take libaph_set_background_opacity: the background fades and the borders hide at 0.
*   **Bug Reports:**
    *   Added Memory Usage section: Lua and add-on pool memory and any memory limit, off unless the add-on turns it on.
    *   The Settings part shows slider values and dropdown choices, not only on/off settings.
    *   Settings sections for APH-On Manager and ALC Benchmark, and Add-on Data for APH-On Manager.
    *   Bug reports work on console and in gamepad mode on PC, with button hints and stick and D-pad controls.
    *   Y opens Options: sections, search, dismiss or wipe bugs, ESOUI bug report and links.
    *   LB and RB jump between search matches.
    *   Console leaves out Select All and Pastebin.
    *   Opening a game menu hides the bug report until you're back on the game screen.
    *   /libaphbugreport works on console too now.
    *   An error that repeats with different local values counts as one bug.
    *   Bigger text on console and in gamepad mode on PC; resizing the window scales it.
    *   Fixed the scroll bar not reaching the top or bottom of a long report; the text box no longer scrolls on its own.
    *   Added CreatePanelBugReporter and BugReportButton: a Bug Report button at the top of an add-on's settings.
    *   Added ConsoleBugReportSetting: the same button for LibHarvensAddonSettings panels.
    *   Added SettingsLinesFromControls and OpenBugReport; the Settings part lists every setting on the panel.
    *   Added QR Code button: the report as a QR code to scan with a phone, in parts when it's long.
    *   The code follows the sections you show, and redraws over a few frames when they change.
    *   With a controller it's in Options; the D-pad or LB and RB turn the parts.
    *   Added ShowQRCode, UpdateQRCode, HideQRCode, IsQRCodeShown, NewQRCode, EncodeQRCode and SplitQRCodeText.
    *   Added QRCodeCapacity and QRCodeSize; CreateCopyTextBox takes qrCode.
*   **Xbox Play Anywhere:**
    *   Chat lines print the console way.
    *   The low add-on memory warning is caught.
*   **Links:**
    *   Added AppendConsoleLinks and ConsoleLinkControls: link buttons at the end of console settings, behind the game's confirm.
    *   Added FoldConsoleNotes, FoldConsoleLabels and NoteName: console settings put notes in the tooltips of the settings they explain.
    *   AppendConsoleLinks folds the panel's notes before adding the links.
    *   Key hint bars can sit under a second window, for an attached graph below the main one.
    *   Added OpenURL.
    *   StepActiveSearch steps the search matches of the bug report that has the controller.
    *   Added ConsoleLinkSettings: Links buttons for LibHarvensAddonSettings panels.
    *   How it works folds into the first setting after it only.
    *   On console a note for a submenu becomes the tooltip of that part's title.

### Version 2026.10.18.01.41 [ October 18th 2026 ]
*   **Menus:**
    *   Changed where menus open: beside their window, on the side with the most room where the whole menu fits, so they stay on screen.
    *   Fixed submenus opening off screen: they now open on the left when there is no room on the right.
    *   Fixed controller focus leaving the visible part of a menu. Moving past the last or first visible row now scrolls the menu along.
*   **Controller & Console:**
    *   Added a shared controller layer: one add-on window has the buttons at a time, opening another takes them over, and closing it hands them back to the window used before. Buttons the window does not use go to the game, and dialogs always get theirs.
    *   Added controller button hints that wrap without overlapping, follow the window while it is resized, and draw just above the add-on's own windows so window text never covers them.
    *   Fixed keys in LibAPH's own layer firing while a dialog is on screen. They now give way, so text fields can always be selected and typed in.
    *   Fixed the hint text in empty edit boxes on console, which now uses the gamepad font.
*   **Status Line & Memory Display:**
    *   Added a one-line status text for the top right of the screen or under another control such as the compass, where lines from several add-ons stack instead of overlapping.
    *   Added a display of Lua and add-on pool memory at the top right, on PC and console.
    *   Fixed Cyrillic and Japanese text not showing in the status window, which now uses the game's font faces.
*   **Memory Cleanup:**
    *   Added a low-memory callback on console, fired when the game warns that add-on memory is low, plus a check of how close the add-on memory is to its limit.
    *   Added a shared low-memory rescue on console: it cleans in small steps every frame until add-on memory is back under 65% of the limit, adds a Deep Clean above 80% when the steps fall behind, and keeps going in combat. Only the add-on that calls it starts it, and a second add-on joins the running one.
    *   Updated cleanup results to say why the cleanup ran (for example "lowmem" for the console's Low Add-On memory warning).
*   **Saved Data:**
    *   Added packing for long number lists in saved data, which makes them several times smaller.
    *   Added seals for finished results, so a number edited in the saved file shows as changed.
    *   Added crash copies, which keep unfinished work through a crash or disconnect and tell the add-on on the next load what cut it off.
*   **Text & Graphs:**
    *   Added text fitting: wrap text to fit, shrink one-line text until it fits, and keep text above graph lines.
    *   Improved list rows and search results, which shrink their font instead of cutting off long names.
    *   Added graphs, drawn from pooled pieces, with round axis steps and time ticks.
*   **Game Settings & Travel:**
    *   Added FPS cap controls that read and set the cap and keep Limit Background FPS and Idle Power Reduction off while an add-on measures.
    *   Added a count of running add-ons and libraries.
    *   Added house travel: a list of houses to travel to, and a jump with a callback when it fails.
*   **Settings Menu:**
    *   Added the settings panel as a menu (checkboxes, choices, typed numbers, buttons that ask first) for players without the settings libraries.
*   **Technical Style & Logic:**
    *   Improved work spread over frames. It stops before the game's per-frame add-on CPU limit on every platform that has one, and slows down while the add-on memory pool is nearly full.
    *   Added a time-left check for long steps, so one large piece of work no longer runs past the limit.

### Version 2026.10.07.17.24 [ October 7th 2026 ]
*   Slash commands can be shown or hidden.
*   Other add-ons can run the Auto Lua Memory Cleaner cleanup methods, and Auto Lua Memory Cleaner shows those cleanups.

### Version 2026.10.07.07.01 [ October 7th 2026 ]
*   Fixed shrinking button text falling back to the default font at its smallest sizes; it now steps down through the game's own fonts.
*   Profiles can now be remembered per character.
*   Menu entries can show a tooltip beside the menu when you point at them.
*   Long lists of choices can be grouped into scrollable submenus, with the current choice marked.

### Version 2026.10.06.07.36 [ October 6th 2026 ]
*   Initial public release.
