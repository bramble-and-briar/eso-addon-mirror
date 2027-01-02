# ESO Trade Knowledge 0.3.0 (beta)

A local catalog for ESO PC EU/NA: see which provisioning recipes, furnishing plans, crafting motifs, and account-wide style pages you have not learned. Click a result to open normal Tamriel Trade Centre search, sorted by ascending price. No site polling, page scraping, automated purchases, or automated gameplay. Listing availability is not guaranteed.

Requirements: ESO on PC, LibCharacterKnowledge 3.1.0+, Tamriel Trade Centre with a current local item index, Chrome 114+ (tested on Windows). Seven UI languages: English, Russian, German, French, Spanish, Japanese, Simplified Chinese. Names come from the game client. RU on EU was tested in game; other locales and NA were tested through synthetic data/local dictionary checks, not live accounts.

Installation:
1. Install ESOTradeKnowledge into Documents/Elder Scrolls Online/live/AddOns and keep both dependencies enabled.
2. Log in to each character whose knowledge you want to track (LibCharacterKnowledge). After the first load, wait for the local scan to finish and use /reloadui to save. /esoknowledge is an optional manual rescan; wait for completion, then /reloadui.
3. Install the separate unpacked Chrome extension (extract the browser archive, open chrome://extensions, enable Developer mode, Load unpacked, choose the folder containing manifest.json). Open ESO Trade Knowledge from the extension menu.
4. Click Connect game file. Select Documents/Elder Scrolls Online/live/SavedVariables/ESOTradeKnowledge.lua. The path may differ if your Documents folder has been relocated. Allow read access on every visit if offered. The panel starts empty; no personal data is bundled.
5. Select a character, category, knowledge state, quality, or search words. Style pages are account-wide. Unknown or ambiguous mappings are omitted; quality filtering is only reliable for items whose quality is available. Click Search TTC to search. You select the listing and purchase manually. Check its timestamp and price on TTC.
6. After learning something use /reloadui in ESO: the visible panel checks the selected file locally every four seconds and on focus. A zone change alone does not save it. No browser refresh is required. File permission may need renewing depending on Chrome. Manual import is a fallback.

No server, no analytics, no credential or unrestricted file access. The extension reads only the selected game file after your permission; it stores a local file handle to reconnect. It never sends the file or account/character names to TTC. Opening a search transmits only the item ID and sorting parameters in an ordinary TTC URL. To revoke access, remove the extension or revoke its saved file permission. See PRIVACY.txt.

Independent project, not affiliated with ZeniMax or TTC. Development used AI-assisted code generation; game and browser behavior reviewed and tested. Credit: LibCharacterKnowledge by code65536; official local TTC item index; ESO public add-on API. Legacy style item IDs are game identifiers, not copied add-on code or personal knowledge. All third-party names and marks belong to their owners.
