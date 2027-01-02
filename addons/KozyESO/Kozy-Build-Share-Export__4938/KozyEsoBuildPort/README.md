# Kozy Build Share & Export

Download page: https://www.esoui.com/downloads/info4938-kozy-esoBuildPort.html

Copy the `KozyEsoBuildPort` folder to `Documents\Elder Scrolls Online\live\AddOns\`, enable it (allow
out-of-date addons if needed), then type `/kbc` in game to see your build card.
`/kbe` opens your build in the Build Editor on kozy-eso.com.

- Key binding (assigned in the game, addons cannot set keys themselves): Esc > Settings > Controls > Add-Ons > Kozy Build Share & Export > "Open build in kozy-eso".
- The addon requires the libraries LibAddonMenu-2.0, LibChatMessage and LibMainMenu-2.0 (install them from ESOUI).
- `/kbc` shows your whole build in one window (gear, skill bars, poisons, stats, attribute points, potion, food, champion stars, masteries, scribed skills), ready to screenshot. It can also be bound to a key, and has a button in the bar at the top of the game menus. The - and + buttons change its size; it closes when you move.
- SAVE on the card keeps it as it is, and MY BUILDS lists up to 20 saved cards per server: see one again, rename it, share it in the chat or delete it. Saved builds do not change your gear or skills.
- `/kbs` puts a link to your build card in the chat. Whoever has the addon clicks it and sees your build. The chat box shows a short [Build]: you can write around it, then press Enter.
- `/kbe debug` prints the raw payload and what was read from each slot in the chat (use it to report problems).
- If the browser does not open or the link is too long, the last payload is saved in
  `SavedVariables\KozyEsoBuildPort.lua` after `/reloadui`; paste it on https://kozy-eso.com/build-editor/import.
- English game client. The addon's own texts and settings are in English; gear, glyphs, skills and passives are read by the game's ids, so a French client also works (Mundus and food are matched by name; other languages are not supported).

Upgrading from the old `KozyBuildExport` folder: delete that folder from `AddOns` first.
