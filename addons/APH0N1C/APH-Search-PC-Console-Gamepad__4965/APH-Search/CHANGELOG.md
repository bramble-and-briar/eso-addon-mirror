### Version 2026.12.09.01.04 [ December 9th 2026 ]
*   **Search:**
    *   Added Subclassing scope: every class, skill line and skill under Skills, Subclassing, unlocked or not.
    *   Subclassing matches class, skill line and skill names and descriptions, plus each one's class and line.
    *   Skills also matches a skill's category and skill line, and class lines by the class name and description.
    *   All shows a skill line once when Skills already lists it.
    *   Picking a Subclassing result opens Skills, Subclassing on it and blinks it, on keyboard and controller.
    *   A Class Mastery result that can't open yet stops on Class Mastery and prints the game's reason.
    *   Added Advanced search: in:quests, in:lore and the like search one scope; short names (in:ach) and small typos work.
    *   More colons narrow it (in:achievements:craglorn, in:tomes:completed); :name or :desc at the end checks just that.
    *   Quoted words stay together, -word leaves a word out and OR finds either.
    *   in:housing and in:stories list every house and story; in:housing:weather keeps houses with weather control.
    *   Added in:@name: visits that player's primary residence, like Visit Primary Residence in the friends list.
    *   Naming a scope that's off shows one result that turns it on.
    *   Close spellings match, after exact matches. (bal foyne finds Bal Foyen Wayshrine)
    *   Added Lore Library scope with the books you've found; picking one opens it.
    *   Added Tamriel Tomes scope with your current challenges; picking one opens it in Tamriel Tomes.
    *   Added Guilds scope: houses linked in your guilds' message of the day and About Us, picked to visit.
    *   Added Tales of Tribute scope for patrons and their cards, by name or by what a card does.
    *   Added Visit Primary Residence to every friend, online or offline.
    *   Quests, Achievements, Antiquities, Collectibles and Items also match tasks, criteria, lore, hints, story quests and descriptions.
    *   A quest's level works as a filter, such as in:quests:50.
    *   With a controller, a keybind result names its keybind section.
    *   Suggestions while typing a query: in: lists scopes, in:scope: lists its categories and fields, as a list and greyed completion.
    *   Added shorter scope names, such as in:opt, in:cp, in:inv and in:ws.
    *   Greyed completion as you type, from recent searches or the top result; Tab fills it in.
    *   With a controller the search box shows it; hold RT to fill it in. (on console once the keyboard closes)
    *   Letters matching what you typed are highlighted in each result.
    *   A reminder above the bar shows what you can type while a query uses in:, quotes, a leading - or OR.
    *   Scope cycling moved to Shift and Tab, Tab accepts a suggestion.
    *   No results shows a hint: ~ for close spellings, ? for sound-alikes, or a fitting operator.
    *   Added Account Items result with Inventory Insight; it searches your whole account there.
    *   A slash and an add-on's name, short name or global lists its commands, such as /aph or /autolua.
    *   Slash command results name their add-on, and any add-on's commands are found by its name, no built-in list.
    *   Less work at login naming each command's add-on: the game's own emote commands are skipped.
    *   Commands that share a prefix, such as Beam Me Up's zone commands, take their add-on from the first one instead of each being looked up.
    *   The index builds itself 30 seconds after login, a little per frame, pausing in combat; opening search starts it.
    *   On console that build is skipped, or dropped, when add-on memory runs high.
    *   Settings, keybinds, add-ons, help and slash commands also build a little per frame.
    *   Set Items builds one bonus line at a time, so a set with many bonuses no longer makes one long frame.
    *   Each frame's slice of the index checks its scope once and reads the clock less, so more of it goes to building.
    *   The index asks the game for the collectible list once instead of once per scope, which removes a 48 ms hitch.
    *   A finished index is no longer trimmed by the next single-scope search.
    *   Holding the left trigger opens search on PC in gamepad mode, with the same setting to turn it off.
    *   With a controller, Y in the search box opens Options: recent searches, Fuzzy matching, Active scope and scope ticks.
    *   In Options the triggers jump 10 rows or to the next header; holding them or D-pad up repeats.
    *   Picking a place on the map also draws a pulsing circle around it.
    *   Added Map mark, Map mark color (9 colors, Random or Rainbow) and Animate the map mark to the settings.
    *   Map marks and quest results set a waypoint that shows on the compass.
    *   With a controller, a Champion Points star centers the camera on it once the constellation zooms in.
    *   Friend results get whisper, invite and travel.
    *   Traveling to a friend, guild or group member, or a friend's house, closes the menu as the jump starts.
    *   Champion Points search is back on console, off by default; console opens it on the star while add-on memory allows.
    *   Fixed the GamepadChatSystem SetSetting error when a slash command result or Whisper opened gamepad chat.
    *   The search bar keeps its own spot in keyboard and gamepad mode on PC.
*   **Search History:**
    *   Up and Down step through recent searches with a position hint; Enter runs one, Escape goes back to your text.
    *   Recent searches kept: 10 to 50. When full, the least-used and oldest goes first; the five newest always stay.
    *   Most-used searches show first.
    *   Now a search is remembered when you press Enter, even when it does not show/open a result.
    *   Recent searches keep working after a language change and show scope names in the current language.
*   **Settings Menu:**
    *   Added Subclassing toggle in What gets searched and Turn scopes on or off. (on for PC, off for console)
    *   Added Advanced search and Allow typos, on by default, with Search operators explaining the syntax.
    *   Added Search the bank, off by default: Items also lists your bank, and picking one says it's in the bank.
    *   Added Jumps to players and friends' houses, on by default. (off: no travel to friends, group or guild members, no residence visits)
    *   Added Blink what you picked, on by default.
    *   Added Lore Library, Tamriel Tomes, Guilds and Tales of Tribute toggles. (all on for PC; console: Tamriel Tomes and Guilds)
    *   Added Suggest as you type, on by default, for the greyed completion on keyboard and controller.
    *   Prefer instant results defaults to on everywhere, console included.
    *   Added Build the index in the background, on by default. (off: search builds it when first opened, full index build takes around 12 seconds "14MB")
    *   Added links at the end of the settings on console. (the ones PC shows at the top)
    *   Added Bug Report button at the top of the settings.
    *   Section titles and buttons are coloured.
    *   With a controller, How it works shows the left trigger icon.
    *   On console, How it works sits only in the Match tooltips and descriptions tooltip.
    *   On console, Search operators sits in the What gets searched tooltip.
    *   Fixed Alt+S not coming back as the default Search key; it does once after this update. Keys you change in Controls stay as you set them.
    *   Settings need LibAddonMenu-2.0 r43 or newer on PC and LibHarvensAddonSettings 2.2.0 or newer on console.
    *   Added Jump to menu entries: off opens the screen at the top and names where the result is. (on by default)
    *   Added Jump to map spots: off opens the map where it was and names where the result is. (on by default)
    *   Jumps to players and friends don't depend on either.

### Version 2026.10.18.01.41 [ October 18th 2026 ]
*   Initial public release.
