local MasterWritsCompanion = MasterWritsCompanion
-- MasterWrits Companion: English texts, and the default for every other client language.
--
-- Translating: copy this file to Lang/<language>.lua (de, fr, ru, es, jp, zh: the game's own language codes),
-- start it with "local L = MasterWritsCompanion.L" instead of "local L = {}", drop the last line (MasterWritsCompanion.L = L), and set only the
-- texts you translate, as L.KEY = "...". Anything left out stays English.
-- %s, %d and %%: keep every one of them, in the same order. "\n" is a line break.
local L = {}

-- Game texts the addon recognises (not shown)
-- These must match the game's own texts in this client language. Most things are recognised by numbers, not
-- texts; these are the few exceptions, and each has a fallback that works without them.

-- The Mastercraft Mediators (Autodelivery hands in only there). Without the right names here, a hand-in done
-- once by hand teaches the addon the NPC (kept per account).
L.MEDIATORS = { "Rolis Hlaalu" }
-- Imperial charity writs are handed in to this NPC, not at a writ crate (shown in the Next step).
L.IMPERIAL_NPC = "Selvari Abello"


-- The item a writ asks for, read from the writ's text, for the list (a Lua pattern, one capture). Without a
-- match, the text in the first parentheses, or else the task line (after a "Consume to start quest:" line) is shown.
L.GEAR_NAME_PATTERN = "Craft an? (.-);"
L.ALCHEMY_NAME_PATTERN = "Craft an? (.-) with"


-- Common
L.BINDING_TOGGLE = "Toggle window"
L.TOOLTIP_PREFIX = "MasterWrits: "

L.CRAFT = {
  blacksmithing = "Blacksmithing", clothier = "Clothing", woodworking = "Woodworking", jewelry = "Jewelry",
  alchemy = "Alchemy", enchanting = "Enchanting", provisioning = "Provisioning",
}
-- Tab tooltips (main window and Keep materials).
L.CRAFT_TAB = {
  blacksmithing = "Blacksmithing", clothier = "Clothing", woodworking = "Woodworking", jewelry = "Jewelry crafting",
  alchemy = "Alchemy", enchanting = "Enchanting", provisioning = "Provisioning",
}
L.TAB_ALL = "All writs"
L.TAB_SEALED = "Sealed writs"

-- Material kinds (Materials Used tabs, Keep materials).
L.KIND = {
  All = "All", Base = "Base", Upgrade = "Upgrade", Trait = "Trait", Style = "Style", Reagent = "Reagent",
  Rune = "Rune", Ingredient = "Ingredient", Solvent = "Solvent", Potency = "Potency", Essence = "Essence",
  Aspect = "Aspect",
}

-- What a writ row is (type icon tooltip).
L.TYPE_DRINK = "Drink"
L.TYPE_FOOD = "Food"
L.TYPE_POISON = "Poison"
L.TYPE_POTION = "Potion"
L.TYPE_GLYPH = "Glyph"
L.TYPE_GLYPH_ARMOR = "Armor glyph"
L.TYPE_GLYPH_WEAPON = "Weapon glyph"
L.TYPE_GLYPH_JEWELRY = "Jewelry glyph"
L.SEALED_WRIT = "Sealed writ"
L.EVENT_LABEL = {
  witches = "Witches Festival writ", newlife = "New Life Charity writ", deepwinter = "Deep Winter Charity writ",
  imperial = "Imperial Charity writ",
}

-- Why a writ can't be crafted (red marker tooltip, chat).
L.PROBLEM_STYLE_UNKNOWN = "style not known"
L.PROBLEM_RECIPE_UNKNOWN = "recipe not known"
L.PROBLEM_TRAIT_UNKNOWN = "trait not researched on this item"
L.PROBLEM_SET_TRAITS = "set needs %d traits researched on this item (%d)"
L.PROBLEM_GOLD_GLYPH = "gold glyph needs Aspect Improvement at max rank"
L.PROBLEM_THREE_REAGENTS = "needs three reagents: Laboratory Use passive"
L.PROBLEM_NO_COMBINATION = "no reagent combination"
L.PROBLEM_ONLY_KEPT_REAGENTS = "only reagents from Keep materials make it"
L.PROBLEM_UNKNOWN_GLYPH = "unknown glyph"
L.PROBLEM_UNKNOWN_GLYPH_LEVEL = "unknown glyph level or quality"
L.PROBLEM_NO_REAGENTS_WITHOUT_KEPT = "your reagents cannot make %s without using materials from Keep materials"
L.PROBLEM_WRONG_GLYPH = "the station would make %s, not the writ's glyph"
L.PROBLEM_SET_NOT_AVAILABLE = "set not available at this station"
L.PROBLEM_SET_LOCKED = "set not unlocked at this station"
L.PROBLEM_SET_NOT_SWITCHED = "the station didn't switch to the set (active %d)"
L.PROBLEM_SET_STATION = "needs this set's crafting station"
L.PROBLEM_STYLE_UNKNOWN_PIECE = "style not known for this piece"
L.PROBLEM_NOT_ENOUGH_IN_BAG = "not enough %s in bag or craft bag"
L.PROBLEM_NONE_IN_BAG = "no %s in bag or craft bag"
L.PROBLEM_GAME_REFUSES = "the game refuses to craft it"
L.PROBLEM_NO_PATTERN = "no matching pattern at this station"
L.PROBLEM_WRONG_ITEM = "the station would craft %s, not the writ's item"
L.PROBLEM_NOTHING = "nothing"
L.PROBLEM_FINISHED_MISMATCH = "the finished item %s doesn't match the writ"
L.PROBLEM_NOT_FOUND = "(not found)"
L.PROBLEM_LOST_ITEM = "crafted item could not be tracked"
L.PROBLEM_CANT_IMPROVE = "the game can't improve the item at quality %d"
L.PROBLEM_NO_SURE_STEP = "no sure improvement step possible: improvement skill too low?"
L.PROBLEM_NOT_ENOUGH = "not enough %s: %d needed, %d owned"
L.PROBLEM_ITEM_NOT_IN_BAG = "the crafted item was not found in the bag"
L.PROBLEM_IMPROVEMENT_NOT_SHOWN = "the improvement didn't show on the item"

-- Operations (progress bar labels)
L.ACTIVITY_CRAFTING = "Crafting"
L.ACTIVITY_MOVING = "Moving"
L.ACTIVITY_OPENING = "Opening"
L.ACTIVITY_STARTING_QUESTS = "Starting quests"
L.ALREADY_RUNNING = "%s is still running. Stop it first."

-- Crafting
L.MORE_CRAFTS = "%s (%d more)"
L.STOPPED_RUN_LIMIT = "Run limit reached. Still to craft: %s. Press Craft again."
L.DONE_SKIPPED = "Done. Skipped: %s"
L.DONE_ALL_CRAFTED = "Done. Everything crafted."
L.DONE_ALL_ITEMS_CRAFTED = "Done. All queued items crafted."
L.STATION_CLOSED = "Station closed, crafting stopped."
L.SKIP_SPENDS_KEPT = "%s (needs materials from Keep materials)"
L.SKIP_MISSING_MATERIALS = "%s (missing materials)"
L.SKIP_MUST_BE_IN_BAG = "%s (%s must be in the bag or craft bag)"
L.SKIP_WRONG_COUNT = "%s (expected %d, got %d: details in SavedVariables)"
L.SKIP_REASON = "%s (%s)"
L.BAG_FULL_CRAFT = "Bag full. Free some slots and press Craft again."
L.CRAFTING_COUNT = "Crafting %s ×%d…"
L.CRAFTING_ITEM = "Crafting %s…"
L.IMPROVING_ITEM = "Improving %s (%d → %d)…"
L.CRAFTING_FAILED = "Crafting failed: %s"
L.ALREADY_CRAFTING = "Crafting is already running. Press Stop first."
L.OPEN_STATION_FIRST = "Open a crafting station first."
L.NOTHING_TO_CRAFT = "Nothing to craft here."
L.CRAFTING_STOPPED = "Crafting stopped."

-- Bank
L.MOVED_WRITS = "Moved %d writs"
L.MOVED_ITEMS = " and %d items in %d stacks"
L.MOVED_SUMMARY = "%s. Bag free slots: %d → %d."
L.BANK_CLOSED_STOPPED = "Bank closed, moving stopped. "
L.STORAGE_FULL_STOPPED = "No space left in storage, moving stopped. "
L.BAG_FULL_STOPPED = "No space left in the bag, moving stopped. "
L.MOVING_PROGRESS = "Moving… %d writs and %d items so far"
L.MOVE_NOT_CONFIRMED = "Move not confirmed by the game. Stopped; try again."
L.MOVING_STOPPED = "Moving stopped. "
L.ALREADY_MOVING = "Already moving items."
L.OPEN_HOUSE_CHEST = "Open a house storage chest first."
L.OPEN_BANK_FIRST = "Open your bank first (not a house chest)."
L.NOTHING_WITHDRAW_MARKED = "Nothing to withdraw: no skipped writs in the bank or no bag space (%d slots kept free)."
L.NOTHING_WITHDRAW_SEALED = "Nothing to withdraw: no sealed writs in the bank or no bag space."
L.NOTHING_WITHDRAW_SELECTED = "Nothing to withdraw: no selected writs in the bank or no bag space (%d slots kept free)."
L.NOTHING_WITHDRAW_READY = "Nothing to withdraw: no ready writs in the bank or no bag space (%d slots kept free)."
L.NO_MASTER_WRITS_IN_BAG = "No master writs in the bag."
L.NO_MARKED_IN_BAG = "No skipped writs in the bag."
L.NO_RECIPE_ITEMS_IN_BAG = "No writs or crafted items of these recipes in the bag."
L.NO_LEFTOVERS = "No leftover crafted items in the bag."

-- Sealed writs
L.OPENED_COUNT = "%s Opened %d."
L.DONE = "Done."
L.BAG_IS_FULL = "Bag is full."
L.STOPPED_CANT_OPEN = "Stopped: can't open containers right now (combat, looting or an open interaction)."
L.OPENING_ITEM = "Opening %s…"
L.COOLDOWN_STOPPED = "Stopped: item cooldown did not end."
L.CONTAINER_NOT_OPENED = "The game didn't open the container after several tries. Stopped."
L.CANT_OPEN_NOW = "Can't open containers right now: leave combat, close the loot window, bank or station."
L.NOTHING_TO_OPEN = "Nothing to open: nothing selected, no sealed writs in the bag or no free slots."
L.OPENING_STOPPED = "Opening stopped."

-- Turning in
L.DOLGUBON_CONFLICT = "Dolgubon's Lazy Writ Crafter"
L.DOLGUBON_PATH = "Settings > Addons > Lazy Writ Crafter > Timesavers > Automatic complete"
L.TURN_OFF = "Turn off: %s."
L.OPEN_ITS_SETTINGS = "[Open its settings]"
L.CONFLICT_CHAT = "%s also hands in writs at the mediator. Turn off Automatic complete in it, or Autodelivery in MasterWrits Companion."
L.CONFLICT_PANEL = "%s also hands in writs at the mediator. Turn one of them off."
L.QUESTS_SKIPPED = " Skipped: %s (the quest didn't start, try again)."
L.QUESTS_STARTED = "Done: %d writ quests started. Talk to the Mastercraft Mediator.%s"
L.NO_NEW_QUESTS = "Done: no new quests (each craft with a ready writ already has one).%s"
L.KEEP_SLOTS_FREE = "Keep at least %d bag slots free for the rewards."
L.JOURNAL_FULL = "The quest journal is full (%d quests). Finish or abandon some first."
L.STARTING_QUESTS_PROGRESS = "Starting quests %d / %d: %s… wait before talking to the Mediator"
L.CANT_START_QUESTS = "Can't start writ quests now: leave combat, close the loot window, bank or conversation."
L.NOTHING_TO_START = "Nothing to start: no ready writ in the bag for a craft without an active quest."
L.STOPPED = "Stopped."
L.NO_HANDIN_OPTION = "No hand-in option recognized. Pick it yourself."
L.UNKNOWN_MEDIATOR = "If this is the Mastercraft Mediator, hand in one writ manually to enable Autodelivery here."

-- Main window
L.CHECK_BAG = "Bag"
L.CHECK_BANK = "Bank"
L.CHECK_SKIPPED = "Skipped"
L.CHECK_COMPLETED = "Completed"
L.CHECK_EVENT = "Event"
L.REFRESH = "Refresh"
L.KEEP_MATERIALS = "Keep materials"
L.DESELECT_KEPT = "Deselect kept"
L.DESELECT_KEPT_COUNT = "Deselect kept (%d)"
L.DESELECT_KEPT_TOOLTIP = "Dequeue every writ that would spend a material from Keep materials (orange rows), on all tabs."
L.BUTTON_MATERIALS = "Materials Used"
L.BUTTON_STATS = "Stats"
L.BUTTON_TURN_IN = "Turn in"
L.BUTTON_CRAFT = "Craft"
L.BUTTON_STOP = "Stop"
L.BUTTON_DEPOSIT_ALL = "Deposit all"
L.BUTTON_WITHDRAW_ALL = "Withdraw all"
L.BUTTON_WITHDRAW_MARKED = "Withdraw skipped"
L.BUTTON_OPEN_SEALED = "Open sealed"
L.BUTTON_OPEN_COUNT = "Open %d"
L.BUTTON_WITHDRAW_COUNT = "Withdraw %d"
L.BUTTON_DEPOSIT_WRITS = "Deposit writs"
L.BUTTON_WITHDRAW_SEALED = "Withdraw sealed"
L.BUTTON_STORE_MARKED = "Store skipped"
L.DRAG_TO_RESIZE = "Drag to resize"
L.COLUMN_RESIZE_TOOLTIP = "Drag to resize. Right-click: reset column widths."

-- Column titles of the writ list.
L.HEADER_RECIPE = "Recipe   %s %s %s"
L.HEADER_SEALED = "Sealed writ   %s %s"
L.HEADER_BANK = "(bank)"
L.HEADER_BAG = "(bag)"
L.HEADER_BAG_BANK = "(bag/bank)"
L.HEADER_QUALITY = "Q"
L.HEADER_SET = "Set"
L.HEADER_STYLE = "Style"
L.HEADER_TRAIT = "Trait"
L.HEADER_QUEUED = "Q"
L.HEADER_READY = "Ready"
L.HEADER_VOUCHERS = "V"
L.HEADER_GOLD_PER_VOUCHER = "G/V"
L.GOLD_PER_VOUCHER_TOOLTIP = "Gold per voucher: the materials of one writ at the price addon's prices, divided by its vouchers."
L.HEADER_TO_OPEN = "To open"
L.HEADER_OPENED = "Opened"

L.ROW_ACTIVE_QUEST = "(%d quest)"
L.ROW_TURNED_IN = "(%d turned in)"
L.MIMIC_ON = "Using %s. Click to use the style material."
L.MIMIC_OFF = "Using the style material. Click to use %s."
L.MENU_LINK_WRIT = "Link writ in chat"
L.MENU_QUEUE_ALL = "Queue all (%d)"
L.MENU_QUEUE_AFFORDABLE = "Queue %d (as many as materials allow)"
L.MENU_WITHDRAW = "Withdraw from bank (what fits)"
L.MENU_DEPOSIT = "Deposit to bank (writs and crafted items)"
L.MENU_SKIP_USING = "Skip writs using this material (%d recipes)"
L.MENU_LINK = "Link in chat"
L.SELECT_BAG_OR_BANK = "Select Bag or Bank."
L.NO_WRITS = "No writs found."
L.SEALED_SUMMARY = "%d to open  ·  %d in bag  ·  %d in bank  ·  %s"

-- Item tooltips (after the prefix).
L.TOOLTIP_SPENDS_KEPT = "needs materials from Keep materials: "
L.STATE_ACTIVE = "quest active: hand it in at the Mastercraft Mediator"
L.STATE_COMPLETED = "turned in this session"
L.STATE_ABANDONED = "quest abandoned"
L.STATE_UNKNOWN = "quest left the journal while the addon wasn't tracking it: turned in or abandoned"
L.MARK_SKIP = "skip"
L.MARK_QUEUED = "queued %d/%d"
L.MARK_READY = "ready to turn in"

-- Progress bar.
L.BAR_STOPPED = "Stopped: "
L.BAR_INVENTORY_LIMIT = "Inventory limit reached: %d of %d fit"
L.BAR_READY_TURNED = "Ready %d + turned in %d / %d"
L.BAR_READY = "Ready %d / %d  ·  %d%%"
L.BAR_CLICK_DISMISS = " (click to dismiss)"

-- Materials Used and Session totals.
L.PRICE_MISSING = "No supported price addon installed (%s)." -- the price addons' short names
L.KEPT = "Kept"
L.MATERIALS_COST = "%s %s g  ·  all materials %s g"
L.MATERIALS_MISSING = "  ·  %d missing"
L.MATERIALS_DEFAULT_ORDER = "Default order: craft, kind, best quality first"
L.COLUMN_CRAFT = "Craft"
L.COLUMN_MATERIAL = "Material"
L.COLUMN_NEED = "Need"
L.COLUMN_HAVE = "Have"
L.COLUMN_PRICE = "Price"
L.COLUMN_PRICE_OF = "%s price"
L.COLUMN_TOTAL = "Total"
L.COLUMN_USED_TOTAL = "Used / total"
L.COLUMN_LEFT = "Left"
L.COLUMN_TOTAL_COST = "Total cost"
L.SESSION_TOTALS = "Session totals"
L.SESSION_TOTALS_HINT = "Materials used / required for queued writs on this tab."
L.TOTALS_SUMMARY = "Spent %s g  ·  left %s g  ·  total %s g"

-- Stats.
L.STAT_WRITS = "Writs"
L.STAT_VOUCHERS = "Vouchers"
L.STAT_MATERIALS = "Materials"
L.STAT_GOLD_PER_VOUCHER = "Gold per voucher"
L.STAT_QUEUED = "Queued"
L.STAT_READY = "Ready"
L.STAT_TURNED_IN = "Turned in"
L.RESET_SESSION = "Reset session"
L.BUTTON_SESSION_TOTALS = "Session totals"
L.SESSION_SINCE = "Session since %s"
L.RESET_CONFIRM = "Reset the session? All \"skip\" marks and the history of turned-in writs will be cleared."

-- Experience bonuses (Turn in panel).
L.XP_TITLE = "Experience bonuses"
L.XP_TOTAL = "Detected XP bonus"
L.XP_GAINED_TOOLTIP = "XP from master and holiday writs this session. Cleared by Reset session."
L.GOLD_GAINED_TOOLTIP = "Gold from master and holiday writs this session. Cleared by Reset session."
L.VOUCHERS_GAINED_TOOLTIP = "Writ vouchers from master and holiday writs this session. Cleared by Reset session."
L.XP_LEFT = "%s left"
L.XP_TIMER_SCROLL = "Scroll: %s"
L.XP_TIMER_AMBROSIA = "Ambrosia: %s"
L.XP_SCROLL = "Scroll or ambrosia"
L.XP_SCROLL_INFO = "+50–150% XP while active. Scrolls and ambrosia do not stack."
L.XP_EVENT = "Event XP bonus"
L.XP_EVENT_INFO = "+100% XP during certain events."
L.XP_MUNDUS = "The Apprentice"
L.XP_MUNDUS_INFO = "%s Mundus Stone grants +8%% XP. Armor with the %s trait raises it, up to 13%% with 7 legendary pieces."
L.XP_ESOPLUS = "ESO Plus"
L.XP_ESOPLUS_INFO = "+10% XP with an active membership."
L.XP_MARA = "Ring of Mara"
L.XP_MARA_INFO = "+10% XP when you and your partner both wear your Rings of Mara, are grouped and nearby."
L.XP_OTHER = "Other experience bonus"
L.XP_OTHER_INFO = "A bonus the game counts but the addon doesn't recognize. Included in the total."
L.XP_HIGHBORN = "Highborn"
L.XP_HIGHBORN_INFO = "+1% XP from the High Elf racial passive."
L.XP_UNSEEN_NOTE = "Can't be detected by the addon"
L.XP_MEASURE_NOTE = "Last writ hand-in"
L.XP_MEASURE_FOUND = "%s XP bonus the game doesn't show"
L.XP_MEASURE_ZERO = "No XP bonus beyond the ones above"
L.XP_MEASURE_NONE = "No writ handed in yet"
L.XP_MEASURE_CP = "Characters with Champion Points only"
L.XP_MEASURE_INFO = "XP from your last writ hand-in beyond the bonuses above: an event, Ring of Mara or something else. Resets after 15 minutes, when your group changes or you put the Ring of Mara on or off."
L.XP_MEASURE_LEFT = "Resets in %s"

-- Turn in panel.
L.TI_CRAFT = "Craft"
L.TI_QUEST = "Quest"
L.TI_BAG = "In bag"
L.TI_BANK = "In bank"
L.TI_NOT_READY = "Not ready"
L.TI_HOLIDAY = "Holiday"
L.TI_STARTING = "starting…"
L.TI_ACTIVE = "active"
L.TURNIN_INFO = "Crafting quests active: %d / 7%s  ·  turned in this session: %d"
L.TURNIN_UNKNOWN_CRAFT = " (%d of unknown craft)"
L.AUTODELIVERY = "Autodelivery"
L.AUTODELIVERY_TOOLTIP = "Withdraws ready writs when you open the bank and starts their quests when you close it. When you talk to the Mastercraft Mediator, turns them in and starts the next ones."
L.AUTODELIVERY_NOTHING = "Nothing to deliver now: no ready writs in the bag or bank and no writ quests in the journal."
L.OPEN_REWARDS = "Open rewards"
L.OPEN_REWARDS_TOOLTIP = "Opens the reward containers you get for handing in writs."
L.OPEN_REWARDS_BAG_FULL = "Rewards not opened: the bag is full. Free a slot and they will be opened."
L.OPEN_REWARDS_CRYSTALS = "%s not opened: its transmute crystals would go over your limit."
L.NEXT_STEP = "Next step"
L.BUTTON_WITHDRAW_READY = "Withdraw ready"
L.WITHDRAW_READY_TOOLTIP = "Withdraw writs that are ready to turn in, with their crafted items, as many as fit in your bag."
L.BUTTON_START = "Start quests"
L.BUTTON_START_COUNT = "Start quests (%d)"
L.START_TOOLTIP = "Open one ready writ per craft (game limit: one quest per craft)."
L.BUTTON_DEPOSIT_LEFTOVERS = "Deposit leftovers"
L.DEPOSIT_LEFTOVERS_TOOLTIP = "Deposit leftover crafted items into the bank: the ones the queued writs in your bag don't need."
L.BUTTON_IMPORT = "Import quests"
L.BUTTON_IMPORT_COUNT = "Import quests (%d)"
L.IMPORT_TOOLTIP = "Add writ quests you started by hand to the session. Each is matched to a writ of the same type you still have."
L.IMPORTED = "Imported %d quests."
L.NOT_IMPORTED = "Not imported, no matching writ: %s"

-- Next step advice.
L.STEP_TAKING = "Withdrawing %d ready writs, as space allows."
L.STEP_PRESS_WITHDRAW = "Press Withdraw ready: %d ready writs are here."
L.STEP_CLOSE_BANK_AUTO = "Close the bank to start quests automatically."
L.STEP_CLOSE_BANK = "Close the bank, then press Start quests."
L.STEP_NOTHING_IN_BANK = "Nothing ready to take from the bank."
L.STEP_START_MORE = "Press Start quests: %d more crafts available."
L.STEP_MEDIATOR = "Talk to the Mastercraft Mediator: %d quests are ready to hand in."
L.STEP_START = "Press Start quests: %d crafts available."
L.STEP_OPEN_BANK = "Open the bank: %d ready writs are there%s."
L.STEP_OPEN_BANK_HOLIDAY = "Open the bank: %d ready holiday writs are there%s."
L.STEP_TAKEN_AT_ONCE = ", they are taken at once"
L.STEP_CRAFT_FIRST = "Nothing is ready: craft the queued writs first."
L.STEP_ALL_DONE = "All ready writs turned in."
L.STEP_EVENT_STARTING = "Starting the holiday quest of %s…"
L.STEP_EVENT_DELIVER = "Holiday quest ready (%s): hand it in at a writ crate (where daily writs go)."
L.STEP_EVENT_DELIVER_IMPERIAL = "Holiday quest ready (%s): hand it in to %s (New Life Festival tent, south of Windhelm)."
L.STEP_EVENT_CRAFT = "Holiday quest active (%s): craft its item first."
L.STEP_EVENT_READY_AUTO = "Holiday writ ready: %s, its quest starts next."
L.STEP_EVENT_READY = "Holiday writ ready: %s. Press Start quests, or turn on Autodelivery."
-- The same in two words, on the progress bar.
L.SHORT_EVENT_STARTING = "Starting quest"
L.SHORT_EVENT_DELIVER = "Writ crate"
L.SHORT_EVENT_CRAFT = "Craft holiday item"
L.SHORT_EVENT_READY = "Holiday writ"
L.SHORT_WITHDRAW = "Withdraw ready"
L.SHORT_CLOSE_BANK = "Close the bank"
L.SHORT_NOTHING_IN_BANK = "Nothing ready in bank"
L.SHORT_START = "Start quests"
L.SHORT_MEDIATOR = "Talk to the Mediator"
L.SHORT_OPEN_BANK = "Open the bank"
L.SHORT_CRAFT_REST = "Craft the rest"
L.SHORT_ALL_TURNED_IN = "All turned in"

L.FEEDBACK = "Feedback"

-- Settings window.
L.SETTINGS = "Settings"
L.SETTINGS_PRICE = "Price source"
L.SETTINGS_PRICE_HINT = "Material prices, costs and gold per voucher come from this addon."
L.SETTINGS_PRICE_NONE = "No price addon installed"
L.SETTINGS_PRICE_SUPPORTED = "Supported: %s." -- the price addons' names
L.SETTINGS_FEEDBACK_HINT = "Ideas or bug reports? Mail us in game (EU) or comment on ESOUI."
L.SETTINGS_PRICE_AUTO = "Auto"
L.SETTINGS_PRICE_AUTO_OF = "Auto: %s" -- the addon Auto uses
L.SETTINGS_PRICE_AUTO_HINT = "Auto uses the first installed of: %s." -- the order: "TTC > ESO-Hub > ..."
L.SETTINGS_WRITS = "Master writs"
L.REPLACE_REAGENTS = "Replace alchemy reagents"
L.REPLACE_REAGENTS_HINT = "Off: only the cheapest recipe is used, and without its reagents the writ is not crafted. On: reagents that are missing or in Keep materials are replaced when possible. Note: this may cost a little more!"
L.WRIT_TOOLTIP = "Crafting cost in writ tooltips"
L.WRIT_TOOLTIP_HINT = "Materials (owned/needed), their cost and gold per voucher."
L.WRIT_TOOLTIP_COST = "%s g"
L.WRIT_TOOLTIP_PER_VOUCHER = "%s g/v"
L.WRIT_TOOLTIP_AT_LEAST = "at least %s"
L.WRIT_TOOLTIP_UNKNOWN = "Recipe not known"
L.WRIT_TOOLTIP_CHEAPEST = "Cheapest: %s"
L.WRIT_TOOLTIP_FROM_STOCK = "From what you have: %s"
L.WRIT_TOOLTIP_WITH_LISTING = "With the listing price: %s"
L.SETTINGS_VOUCHER = "Voucher price"
L.VOUCHER_COLOR = "Colour the price by gold per voucher"
L.VOUCHER_WINDOW = "Colour G/V in the addon window"
L.VOUCHER_STORE = "Voucher price in the guild store list"
L.VOUCHER_HINT = "Gold per voucher at each colour, the cheapest first. Guild store list: crafting + seller, per voucher."
L.VOUCHER_COLOR_PICK = "Click: choose the colour. Right-click: default."
L.STORE_SORT_VOUCHER = "Voucher price, crafting included"
L.REPLACED_REAGENTS = "Replaced: %s instead of %s."
L.REPLACED_KEPT = "In Keep materials: %s."
L.REPLACED_SHORT = "Not enough: %s."
L.REPLACED_EXTRA = "%s g more per writ."
L.SHORT_FOR_ONE = "Not enough for one writ: %s."
L.SHORT_FOR_ALL = "Not enough for all queued writs: %s."
L.OPEN_BUTTON = "Quick button"
L.OPEN_BUTTON_SHOW = "Show at stations and banks"
L.OPEN_BUTTON_LOCK = "Lock UI"
L.OPEN_BUTTON_HINT = "Opens and closes this addon. Uncheck Lock UI to drag the button where you want it."
L.BUTTON_FEEDBACK_MAIL = "Write in game"
L.BUTTON_FEEDBACK_ESOUI = "Open on ESOUI"
L.FEEDBACK_MAIL_EU_ONLY = "In-game mail reaches us only on the EU server."

-- Keep materials window.
L.KEEP_HINT = "Writs using checked materials are highlighted and not crafted. Use Deselect kept to dequeue them."
L.KEEP_HEADER = { On = "On", Name = "Item", Detail = "Trait/Style", Kind = "Kind", QualityText = "Quality", Price = "Price" }

-- /mwc report and the bag line.
L.SKILL_NOT_MAXED = " [skill not maxed]"
L.IMPROVEMENT_NOT_MAXED = " [improvement skill not maxed]"
L.BAG_LINE = "Bag (%d) → %s / %d"
L.BAG_OVERFLOW = "  ·  Inventory limit reached: %d don't fit"
L.REPORT_ALL_READY = "all ready"
L.REPORT_NOT_READY = "%d not ready, %d crafts"
L.REPORT_CRAFT = "%s: %d writs, %d ready, %s"
L.REPORT_GROUP = "    %s: ready %d/%d, %d crafts%s"
L.REPORT_NONE = "No queued writs."
L.REPORT_MISSING = "Missing: %s"

-- Chat commands.
L.LOG_NONE = "This build keeps no log."
L.LOG_INFO = "Log: %d lines, saved in SavedVariables/MasterWritsCompanion.lua after /reloadui or logout. /mwc log clear empties it."
L.LOG_CLEARED = "Log cleared."
L.COMMANDS = "Commands: /mwc (window), /mwc report, /mwc craft, /mwc stop, /mwc log, /mwc log clear"

MasterWritsCompanion.L = L
