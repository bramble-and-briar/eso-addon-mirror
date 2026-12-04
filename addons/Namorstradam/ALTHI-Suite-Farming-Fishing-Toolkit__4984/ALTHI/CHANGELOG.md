# ALTHI Suite 2.2.2 — Clarity & Comfort

AI disclosure: OpenAI ChatGPT/Codex assisted development and documentation; Roman directs development and performs ESO playtests.

Changes since public 2.2.1 (2026-12-03):

- New keyboard inventory/craft-bag price display: white NPC stack value plus one trade value with its source. Shared price selection across overview, inventory, tooltip and chat.
- Newly observed own sales can confirm matching unit prices; tooltips show the last confirmed sale and its age. AGS offers remain identified as offers until confirmed. Historical imports do not retrospectively confirm prices.
- Sort by ALTHI price or NPC price, ascending/descending; active value choice is green. Fees refresh without ReloadUI.
- Right-click price-to-chat draft with source, confirmation and fee basis; never sends automatically.
- Seven collapsible settings groups, clearer buttons/help, diary/recording access and original ESO-keybindings shortcut.
- Optional first-install sales import after language selection; manual import remains available. No wallet changes or repeat prompt for existing users.
- Automatic six-node survey capture, integrated independently collapsible panel, measured average/minimum/maximum and consistent fee presentation. Open all replaces the single Open button.
- Six resource profession map filters and clearer survey profession badges on the map and compatible minimaps.
- Horizontal personal-marker build menu, additional sign styles, ten-layer upright signs, adjustable marker appearance and decorative contact shadows. Dungeon restriction retained.
- Fishing options grouped together; lifetime bait consumption hidden from display without deleting statistics or changing session counts.
- Corrected insecure inventory integrations affecting deposits and Destroy: native row setup/sorting are preserved, custom menus use separate control pools, and the chat item uses LibCustomMenu's registration phase.
- NEW REQUIRED LIBRARY: LibCustomMenu 7.3.0 (AddOnVersion 730) or newer; install separately. Other integrations remain optional.
- API 101051; SavedVariables version remains 1. Existing data, filters, bindings and statistics are retained. No reset needed.

This is a full addon update archive, not a binary patch. Install the ALTHI folder and keep existing SavedVariables. No automatic purchases, movement or chat sending.

Previous public maintenance release:

# ALTHI Suite 2.2.1

AI disclosure: OpenAI ChatGPT/Codex assisted programming, documentation, translations and custom arrow artwork; Roman directs development and performs ESO playtests.

Maintenance changes since 2.2.0 (2026-11-30):

- Corrected optional dependency declarations: library names without unsupported version comparisons. Optional integrations still check their required APIs at runtime.
- Compressed all six bundled textures as DXT5 with transparency, including the wood and stone arrows.
- Removed unnecessary existence checks for the reviewed native ESO functions, events and scene objects.
- Reused the native inventory bag filter instead of checking the same bag again in the survey callback.
- Reviewed protected calls: retained intentional optional-provider/LibHistoire boundaries and drawing cleanup; native item value/material-link failures now propagate normally.
- SavedVariables version remains 1; no reset or new dependency.

Features introduced in 2.2.0:

- Resource and survey map pins with compact combined tooltips, separate map filters and profession visibility.
- Compact material origin/price information in keyboard inventory and item tooltips; corrected jewelry seam/Ochre recognition.
- Personal field diary with parchment book presentation, grouped raw resources, measured areas, provisional status and special materials.
- Explicit diary recording, one-minute no-find auto-pause and inline recording clock; confirmed animal/insect/world-material sources supported.
- Single-survey 0/6 capture, manual confirmation, persistent per-profession mean/minimum/maximum and merchant offer profit before fees.
- Persistent personal wood/stone world arrows, stable random styles, opacity and optional keybindings, outside dungeons.
- Live balance: separate explicitly started expense/material-value experiment and estimated break-even.
- Previous trading week, corrected guild-divider visibility, current-area survey travel and clearer session/refining yield labels.
- Visual/audio fishing bite alert, optional per-character fold state and main-window diary access.

No SavedVariables reset, compulsory library, automatic purchase or automatic movement. Optional libraries and trade integrations are described in README.md. The new release candidate needs a final in-game check as a packaged public build; local tests are not a substitute for that check.

Included bilingual quick-start instructions: QUICKSTART_DE.txt and QUICKSTART_EN.txt.
