# ALTHI Suite 2.2.2 — limitations

- Price values and survey profits are estimates. AGS is an own listing price, not automatically a sale. Own confirmation requires newly observed supported sale evidence; history may be incomplete or delayed. Fixed manual prices may be stale. The guild-trader switch estimates 7% fees; listing renewals and actual proceeds can differ.
- Price columns/sorting target keyboard backpack and craft bag. Controller layouts and every third-party inventory/minimap combination are not certified.
- LibCustomMenu is required and installed separately; other integrations are optional. Reload after installing/updating to discard old controls/hooks.
- Survey capture uses recognized interactions, not a complete survey-location database. Delayed/ambiguous loot or interruptions can lose an unfinished draft; completed records persist. Missing-price samples do not enter the fully valued mean. Historical gross samples are not repriced later.
- Resource/survey pins are approximate player-position observations. Nearby nodes may be combined; floors and parent-zone mappings can be imperfect. Only the matching mapped zone is drawn. Profession collection selection and map filters can affect visibility. Survey pins are not yet restricted to reports currently owned.
- Personal markers use layered UI textures, not native world meshes. Decorative contact shadows do not react to game lights. World markers are suppressed in dungeons; no group sharing.
- Source hints describe possible origins. Unknown sources remain unknown. The catalog and rare-fish seeds are not guaranteed exhaustive.
- Fishing/filleting observes real inventory changes; mixed old/new processing can be ambiguous. Casting/reeling are manual. Do not treat refining or Roe averages as future drop probabilities.
- A cooking-station “no fish” message was reported. Current ALTHI code has no station-triggered StartFilleting call and no such message in that start routine; its origin is unresolved and no fix is claimed. Filleting should be started explicitly by its button/keybinding. Review bindings and other addons if the message occurs, and include its exact prefix/text in a report.
- Recording is a no-find timing heuristic, not reliable AFK detection. Other-character Gold is the last observed snapshot; history imports do not reconstruct unknown purchases or alter wallets.
- Non-DE/EN translations are drafts; longer labels may need layout testing. Chat plain names stay in the sender's language.

For a report: /althi version, client language, exact steps, error text and relevant addon combination. Source playtests reported by Roman and local mocked tests do not guarantee every client scenario.
