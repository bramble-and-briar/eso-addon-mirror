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
