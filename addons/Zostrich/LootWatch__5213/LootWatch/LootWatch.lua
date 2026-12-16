local ADDON_NAME = "LootWatch"
local ADDON_VERSION = "1.2"
local MAX_HISTORY_ITEMS = 20
local VISIBLE_HISTORY_ROWS = 7
local HISTORY_ROW_HEIGHT = 20
local HISTORY_DEFAULT_FONT_SIZE = 14
local ICON_GAP = 5

local DRAG_THRESHOLD_PX = 4
local OVERLAY_FADE_DURATION = 200

local HUD_MIN_W, HUD_MAX_W = 260, 1600
local HUD_MIN_H, HUD_MAX_H = 150, 520

-- Tek Yerden Font Boyutu Ayarları (10 - 72 arası sayı)
local HUD_FONT_MIN = 10
local HUD_FONT_MAX = 72
local HUD_DEFAULT_FONT_SIZE = 17
local CHANCE_DEFAULT_FONT_SIZE = 32
local BOUNTY_DEFAULT_FONT_SIZE = 20
local NOTIFICATION_DEFAULT_FONT_SIZE = 28
local NOTIFICATION_DEFAULT_DURATION = 8
local NOTIFICATION_SETTINGS_HEIGHT = 350
local NOTIFICATION_PREVIEW_DURATION_MS = 5000
local NOTIFICATION_FADE_SEGMENT_COUNT = 25
local HUD_FONT_BOLD_EXTRA_PX = 0

-- Mat Renk Paleti (HUD ve Tooltip)
local THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, THEME_BORDER_A = 0.88, 0.74, 0.28, 0.92
local MATTE_GOLD_HEX = "|cE0BD47"
local MATTE_GREEN_HEX = "|c52A869"
local MATTE_BLUE_HEX = "|c4B89C4"
local MATTE_PURPLE_HEX = "|c9B6BC9"
local MATTE_WHITE_HEX = "|cDCE0E5"
local MATTE_RED_HEX = "|cD94A4A"

local NOTIFICATION_QUALITY_GOLD = type(ITEM_FUNCTIONAL_QUALITY_LEGENDARY) == "number"
    and ITEM_FUNCTIONAL_QUALITY_LEGENDARY
    or (type(ITEM_QUALITY_LEGENDARY) == "number" and ITEM_QUALITY_LEGENDARY or ITEM_FUNCTIONAL_QUALITY_ARTIFACT + 1)

local NOTIFICATION_QUALITY_OPTIONS = {
    { value = -1, nameKey = "off", color = MATTE_WHITE_HEX },
    { value = ITEM_FUNCTIONAL_QUALITY_NORMAL, nameKey = "white", color = MATTE_WHITE_HEX },
    { value = ITEM_FUNCTIONAL_QUALITY_MAGIC, nameKey = "green", color = MATTE_GREEN_HEX },
    { value = ITEM_FUNCTIONAL_QUALITY_ARCANE, nameKey = "blue", color = MATTE_BLUE_HEX },
    { value = ITEM_FUNCTIONAL_QUALITY_ARTIFACT, nameKey = "purple", color = MATTE_PURPLE_HEX },
    { value = NOTIFICATION_QUALITY_GOLD, nameKey = "gold", color = MATTE_GOLD_HEX },
}

local NOTIFICATION_CATEGORIES = {
    { key = "motif", nameKey = "motif" },
    { key = "furnishingPlan", nameKey = "furnishingPlan" },
    { key = "recipe", nameKey = "recipe" },
    { key = "furnishing", nameKey = "furnishing" },
}

local NOTIFICATION_CATEGORY_ICONS = {
    motif = "EsoUI/Art/TradingHouse/Tradinghouse_Racial_Style_Motif_Book_Up.dds",
    furnishingPlan = "EsoUI/Art/Crafting/provisioner_indexIcon_furnishings_up.dds",
    recipe = "EsoUI/Art/Inventory/inventory_tabIcon_recipe_up.dds",
    furnishing = "EsoUI/Art/Crafting/provisioner_indexIcon_furnishings_up.dds",
}

-- Üst ve Alt Çerçeve İç Boşlukları (LootWatch üst boşluğu ile hizalı)
local HUD_TOP_MARGIN = 6
local HUD_BOTTOM_MARGIN = 6
local HUD_BTN_RIGHT_OFFSET = -8
local HUD_BTN_DIM = 20

-- Kırmızı Çizgi Hizası İçin Dikey (Y) Ofsetler (Bağımsız Ayarlanabilir)
local HUD_LOCK_OFFSET_Y = -2
local HUD_SETTINGS_OFFSET_Y = -2
local HUD_SCROLL_OFFSET_Y = -2
local HIST_LOCK_OFFSET_Y = -2

-- Haggling pasif rank tablosu: 0 -> %0, 1 -> %2, 2 -> %4, 3 -> %7, 4 -> %10
local HAGGLING_RANK_BONUS = {
    [0] = 0,
    [1] = 2,
    [2] = 4,
    [3] = 7,
    [4] = 10,
}

local DEFAULTS = {
    enabled = false,
    historyInfoEnabled = false,
    language = "en",
    showHud = true,
    hudBold = false,
    hudFontSize = HUD_DEFAULT_FONT_SIZE,
    historyFontSize = HISTORY_DEFAULT_FONT_SIZE,
    chanceFontSize = CHANCE_DEFAULT_FONT_SIZE,
    bountyFontSize = BOUNTY_DEFAULT_FONT_SIZE,
    notificationFontSize = NOTIFICATION_DEFAULT_FONT_SIZE,
    notificationDuration = NOTIFICATION_DEFAULT_DURATION,
    notificationMinQuality = {
        motif = ITEM_FUNCTIONAL_QUALITY_MAGIC,
        furnishingPlan = ITEM_FUNCTIONAL_QUALITY_ARCANE,
        recipe = ITEM_FUNCTIONAL_QUALITY_ARTIFACT,
        furnishing = ITEM_FUNCTIONAL_QUALITY_ARTIFACT,
    },
    historyOpen = false,
    locked = false,
    historyLocked = false,
    chanceEnabled = false,
    chanceLocked = false,
    bountyEnabled = false,
    bountyLocked = false,
    maxGoldValue = 0,
    destroyedCount = 0,
    destroyGearQualities = {
        [ITEM_FUNCTIONAL_QUALITY_NORMAL] = false,
        [ITEM_FUNCTIONAL_QUALITY_MAGIC] = false,
        [ITEM_FUNCTIONAL_QUALITY_ARCANE] = false,
        [ITEM_FUNCTIONAL_QUALITY_ARTIFACT] = false
    },
    destroyIngredients = false,
    destroyFoodAndDrink = false,
    destroyPotionsAndPoisons = false,
    qualities = {
        [ITEM_FUNCTIONAL_QUALITY_NORMAL] = false,
        [ITEM_FUNCTIONAL_QUALITY_MAGIC] = false,
        [ITEM_FUNCTIONAL_QUALITY_ARCANE] = false,
        [ITEM_FUNCTIONAL_QUALITY_ARTIFACT] = false
    },
    trashedHistory = {},
    historyPinsCollapsed = false,
    hud = {
        point = TOPLEFT,
        relPoint = TOPLEFT,
        x = 60,
        y = 180,
        width = 345,
        height = 148,
        autoFit = true,
        fitWidth = 345,
        fitHeight = 148,
    },
    historyWin = {
        point = TOPLEFT,
        relPoint = TOPLEFT,
        x = 415,
        y = 180,
        width = 335,
        height = 192
    },
    chanceWin = {
        point = TOPLEFT,
        relPoint = TOPLEFT,
        x = 910,
        y = 480,
        width = 110,
        height = 46
    },
    bountyWin = {
        point = TOPLEFT,
        relPoint = TOPLEFT,
        x = 910,
        y = 534,
        width = 230,
        height = 44
    },
    notificationWin = {},
    notificationPreviewWin = {},
    notificationSettingsWin = {},
}

local ALWAYS_PROTECTED_TYPES = {
    [ITEMTYPE_RECIPE] = true,
    [ITEMTYPE_RACIAL_STYLE_MOTIF] = true,
    [ITEMTYPE_FURNISHING] = true,
    [ITEMTYPE_CONTAINER] = true,
    [ITEMTYPE_TROPHY] = true,
    [ITEMTYPE_COLLECTIBLE] = true,
    [ITEMTYPE_MASTER_WRIT] = true,
    [ITEMTYPE_LOCKPICK] = true,
    [ITEMTYPE_SOUL_GEM] = true,
}

if ITEMTYPE_QUEST ~= nil then
    ALWAYS_PROTECTED_TYPES[ITEMTYPE_QUEST] = true
end

local LW = {
    sv = nil,
    panel = nil,
    settingsOpen = false,
    historyOpen = false,
    historyFilterMode = "all",
    historyScrollOffset = 0,
    historyVisibleRows = VISIBLE_HISTORY_ROWS,
    _lastCursor = nil,
    _lastFenceSig = "",
    _menuHidden = false,
    _overlayVisibilityPending = false,
    _overlayVisibilityStates = {},
    _overlayAnimations = {},
    _bonusCacheDirty = true,
    _cachedHagglingRank = 0,
    _cachedHagglingPct = 0,
    _cachedInfamousPct = 0,
    _inventorySlotSnapshots = {},
    _inventorySnapshotsReady = false,
    _hudUpdatePending = false,

    hudControl = nil,
    hudResizeHandles = nil,
    hudTitle = nil,
    boldBtn = nil,
    boldBtnHit = nil,
    boldBtnIcon = nil,
    labelFence = nil,
    labelLaunder = nil,
    labelBagValue = nil,
    labelFilter = nil,
    labelTrashedParen = nil,
    resetTrashedBtn = nil,
    resetTrashedHit = nil,
    resetTrashedIcon = nil,

    hudLock = nil,
    settingsBtn = nil,
    gearIcon = nil,
    scrollBtn = nil,
    scrollIcon = nil,

    historyWin = nil,
    historyBg = nil,
    historyHeader = nil,
    historyLock = nil,
    historyFilterTBtn = nil,
    historyFilterTHit = nil,
    historyFilterTIcon = nil,
    historyFilterNTBtn = nil,
    historyFilterNTHit = nil,
    historyFilterNTIcon = nil,
    historyResizeHandles = nil,
    historyRows = {},
    historyPinnedHeader = nil,
    historyPinnedMarker = {},
    historySliderHit = nil,
    historySliderTrack = nil,
    historySliderThumb = nil,

    chanceWin = nil,
    chanceLabel = nil,
    chanceBgSegments = {},

    bountyWin = nil,
    bountyBg = nil,
    bountyLabel = nil,

    notificationSettingsWin = nil,
    notificationCategoryButtons = {},
    notificationCategoryLabels = {},
    notificationPreviewBtn = nil,
    notificationFontSlider = nil,
    notificationDurationSlider = nil,
    lootPreviewWin = nil,
    lootPreviewRows = {},
    _lootPreviewToken = 0,
    _lootPreviewMouseOver = false,
    _lootPreviewHoverSources = {},

    lootNotificationWin = nil,
    lootNotificationRow = nil,
    lootNotificationCategoryLabel = nil,
    lootNotificationItemLabel = nil,
    lootNotificationIcon = nil,
    lootNotificationFadeSegments = {},
    _lootNotificationQueue = {},
    _lootNotificationActive = false,
    _lootNotificationToken = 0,
    _lootNotificationCurrentCategoryKey = nil,
    languageSelectorLabel = nil,
    languageSelectorButtonLabel = nil,
    languagePopup = nil,
    historyCloseButton = nil,
    notificationSettingsHeader = nil,
    notificationSettingsDescription = nil,
    notificationSettingsCloseButton = nil,
    notificationSettingsRowLabel = nil,
    notificationSettingsRowButtonLabel = nil,
    notificationFontTitleLabel = nil,
    notificationDurationTitleLabel = nil,
    notificationDurationValueLabel = nil,
    notificationPreviewLabel = nil,
}

local LANGUAGE_OPTIONS = {
    { id = "en", name = "English" },
    { id = "fr", name = "Français" },
    { id = "de", name = "Deutsch" },
    { id = "ru", name = "Русский" },
    { id = "es", name = "Español (España)" },
    { id = "zh", name = "简体中文" },
    { id = "ja", name = "日本語" },
}

local TRANSLATIONS = {
    en = {
        historyPinned = "Pinned (%d)",
        historyPinLimit = "Maximum 10 pinned history entries. Unpin one first.",
        historyPin = "Pin", historyUnpin = "Remove pin",
        language = "Language", stolen = "stolen", autoTrashHeader = "Auto-Trash Filter",
        enableAutoDestroy = "Enable Auto-Destroy Filter",
        enableAutoDestroyTip = "ON: Destroys newly looted %s items matching quality, category, and gold limits.\nOFF: Stops auto-destroying items. Locked items and protected types stay safe.",
        maxGoldThreshold = "Max Gold Value Threshold",
        maxGoldTip = "Destroys priced %s item stacks when their total base fence value (before Haggling/Infamous bonuses) is at or below this limit. Items with unknown or 0g base value are skipped for safety.",
        destroyQuality = "Destroy %s Quality",
        qualityDestroyTip = "ON: Destroys %s %s items up to the gold limit.\nOFF: Protects %s %s items.",
        destroyGear = "Destroy %s Gear",
        gearDestroyTip = "ON: Destroys %s %s Equipment Gear up to the gold limit.\nOFF: Protects all %s %s Equipment Gear.",
        destroyIngredient = "Destroy Ingredient",
        ingredientTip = "ON: Destroys %s crafting items (ingredients, alchemy, runes, traits, lures) within quality & gold limits.\nOFF: Protects all %s ingredients, alchemy/crafting items & lures.",
        destroyFood = "Destroy Food&Drink",
        foodTip = "ON: Destroys %s food & drink within quality & gold limits.\nOFF: Protects all %s food & drink.",
        destroyPotions = "Destroy Potions&Poisons",
        potionsTip = "ON: Destroys %s potions & poisons within quality & gold limits.\nOFF: Protects all %s potions & poisons.",
        hudCounterHeader = "HUD & Counter", lootNotification = "Loot Notification",
        configureLootNotification = "Configure Alerts",
        configureNotificationTip = "Set alert quality thresholds, preview style, font size, and display time.",
        font = "Font", hudFont = "HUD Font", hudFontTip = "Sets HUD text size (10 - 72).",
        historyFont = "History Font", historyFontTip = "Sets history text size (10 - 72).",
        showHud = "Show HUD", showHudTip = "ON: Shows the LootWatch HUD, history, and enabled Bounty & Heat window.\nOFF: Hides them.",
        enableChance = "Enable Chance Window",
        chanceTip = "ON: Shows Pickpocket Chance on pickpocketable targets.\nOFF: Hides it.",
        lockChance = "Lock Chance Window",
        lockChanceTip = "ON: Locks Pickpocket Chance position.\nOFF: Unlocks dragging.",
        chanceFont = "Chance Font", chanceFontTip = "Sets Pickpocket Chance text size (10 - 72).",
        enableBounty = "Enable Bounty Window",
        bountyTip = "ON: Shows the Bounty & Heat window.\nOFF: Hides it.",
        lockBounty = "Lock Bounty Window",
        lockBountyTip = "ON: Locks Bounty & Heat position.\nOFF: Unlocks dragging.",
        bountyFont = "Bounty Font", bountyFontTip = "Sets Bounty & Heat text size (10 - 72).",
        lockHud = "Lock HUD Position", lockHudTip = "ON: Locks main HUD position.\nOFF: Unlocks dragging.",
        lockHistory = "Lock History Window",
        lockHistoryTip = "ON: Locks History window position.\nOFF: Unlocks dragging.",
        off = "Off", white = "White", green = "Green", blue = "Blue", purple = "Purple", gold = "Gold",
        motif = "Motif", furnishingPlan = "Furnishing Plan", recipe = "Recipe", furnishing = "Furnishing",
        qualityNameWhite = "White", qualityNameGreen = "Green", qualityNameBlue = "Blue", qualityNamePurple = "Purple",
        normalTrash = "(Normal & Trash)",
        secondsSuffix = " sec",
        lootNotifications = "Loot Notifications", closeNotificationSettings = "Close notification settings",
        chooseAlerts = "Choose which stolen-loot alerts to show.",
        notificationQualityTip = "Shows %s items of the selected quality or higher. Click to change the quality; Off disables this alert.",
        notificationFont = "Notification Font", displayTime = "Display Time",
        notificationFontTip = "Sets the notification font size (10-72).",
        displayTimeTip = "Sets how long each notification stays visible (5-20 seconds).",
        preview = "Preview", previewTip = "Close settings and show a sample loot notification.",
        historyTitle = "Last 20 Items", closeHistory = "Close History",
        showOnlyTrashed = "Show only Trashed items",
        showOnlyNonTrashed = "Show only Non-Trashed items",
        locked = "Locked (Click to Unlock)", unlocked = "Unlocked (Click to Lock)",
        openSettings = "Open LootWatch Settings", closeSettings = "Close LootWatch Settings",
        hideHistory = "Hide Last 20 Items", showHistory = "Show Last 20 Items",
        boldTip = "Toggle HUD Bold Font (%s)", resetTrashed = "Reset Trashed Counter",
        fence = "Fence", launder = "Launder", left = "left", stolenBag = "Stolen Bag",
        filter = "Filter", trashed = "Trashed", bounty = "Bounty", heat = "Heat",
        unknownItem = "Unknown Item", valuableItem = "Valuable Item",
        sampleRecipe = "Recipe: Hlaalu Pumpkin Fritters",
        sampleAkaviri = "Ancestral Akaviri Style Page",
        samplePlan = "Praxis: Ebon Dwarven Wolf Skull",
        sampleNord = "Ancestral Nord Style Page",
    },
    fr = {
        historyPinned = "Épinglés (%d)",
        historyPinLimit = "Maximum 10 entrées épinglées. Désépinglez-en une d'abord.",
        historyPin = "Épingler", historyUnpin = "Désépingler",
        language = "Langue", stolen = "volés", autoTrashHeader = "Filtre de destruction automatique",
        enableAutoDestroy = "Activer le filtre de destruction automatique",
        enableAutoDestroyTip = "ON : détruit les objets nouvellement ramassés (%s) correspondant aux critères de qualité, catégorie et valeur.\nOFF : arrête la destruction automatique. Les objets verrouillés et les types protégés restent sûrs.",
        maxGoldThreshold = "Valeur maximale en or",
        maxGoldTip = "Détruit les piles d’objets (%s) dont la valeur de base totale chez le receleur (avant les bonus de Marchandage et d’Infamie) est inférieure ou égale à cette limite. Les objets dont la valeur est inconnue ou de 0 or sont ignorés par sécurité.",
        destroyQuality = "Détruire la qualité %s",
        qualityDestroyTip = "ON : détruit les objets %s %s jusqu’à la limite d’or.\nOFF : protège les objets %s %s.",
        destroyGear = "Détruire l’équipement %s",
        gearDestroyTip = "ON : détruit l’équipement %s %s jusqu’à la limite d’or.\nOFF : protège tout l’équipement %s %s.",
        destroyIngredient = "Détruire les ingrédients",
        ingredientTip = "ON : détruit les objets d’artisanat (%s) (ingrédients, alchimie, runes, traits et appâts) selon les limites de qualité et d’or.\nOFF : protège tous les ingrédients, objets d’artisanat et appâts (%s).",
        destroyFood = "Détruire nourriture et boissons",
        foodTip = "ON : détruit la nourriture et les boissons (%s) selon les limites de qualité et d’or.\nOFF : protège toute la nourriture et les boissons (%s).",
        destroyPotions = "Détruire potions et poisons",
        potionsTip = "ON : détruit les potions et poisons (%s) selon les limites de qualité et d’or.\nOFF : protège toutes les potions et tous les poisons (%s).",
        hudCounterHeader = "ATH et compteur", lootNotification = "Notification de butin",
        configureLootNotification = "Configurer les alertes",
        configureNotificationTip = "Définir les seuils de qualité des alertes, le style d’aperçu, la taille de police et la durée d’affichage.",
        font = "Police", hudFont = "Police de l’ATH", hudFontTip = "Définit la taille du texte de l’ATH (10 - 72).",
        historyFont = "Police de l’historique", historyFontTip = "Définit la taille du texte de l’historique (10 - 72).",
        showHud = "Afficher l’ATH",
        showHudTip = "ON : affiche l’ATH LootWatch, l’historique et la fenêtre Prime et Chaleur si elle est activée.\nOFF : les masque.",
        enableChance = "Activer la fenêtre de chance",
        chanceTip = "ON : affiche la chance de vol à la tire sur les cibles concernées.\nOFF : la masque.",
        lockChance = "Verrouiller la fenêtre de chance",
        lockChanceTip = "ON : verrouille la position de la chance de vol à la tire.\nOFF : permet de la déplacer.",
        chanceFont = "Police de chance", chanceFontTip = "Définit la taille du texte de chance de vol à la tire (10 - 72).",
        enableBounty = "Activer la fenêtre de prime",
        bountyTip = "ON : affiche la fenêtre Prime et Chaleur.\nOFF : la masque.",
        lockBounty = "Verrouiller la fenêtre de prime",
        lockBountyTip = "ON : verrouille la position de Prime et Chaleur.\nOFF : permet de la déplacer.",
        bountyFont = "Police de prime", bountyFontTip = "Définit la taille du texte de Prime et Chaleur (10 - 72).",
        lockHud = "Verrouiller la position de l’ATH",
        lockHudTip = "ON : verrouille la position de l’ATH principal.\nOFF : permet de le déplacer.",
        lockHistory = "Verrouiller l’historique",
        lockHistoryTip = "ON : verrouille la position de l’historique.\nOFF : permet de le déplacer.",
        off = "Désactivé", white = "Blanc", green = "Vert", blue = "Bleu", purple = "Violet", gold = "Or",
        motif = "Motif", furnishingPlan = "Plan d’ameublement", recipe = "Recette", furnishing = "Ameublement",
        qualityNameWhite = "Blanc", qualityNameGreen = "Vert", qualityNameBlue = "Bleu", qualityNamePurple = "Violet",
        normalTrash = "(Normal et Déchet)",
        secondsSuffix = " s",
        lootNotifications = "Notifications de butin", closeNotificationSettings = "Fermer les paramètres de notification",
        chooseAlerts = "Choisissez les alertes de butin volé à afficher.",
        notificationQualityTip = "Affiche les objets %s de cette catégorie ayant au moins la qualité sélectionnée. Cliquez pour changer la qualité ; Désactivé coupe cette alerte.",
        notificationFont = "Police des notifications", displayTime = "Durée d’affichage",
        notificationFontTip = "Définit la taille de police des notifications (10-72).",
        displayTimeTip = "Définit la durée d’affichage de chaque notification (5-20 secondes).",
        preview = "Aperçu", previewTip = "Ferme les paramètres et affiche un exemple de notification de butin.",
        historyTitle = "20 derniers objets", closeHistory = "Fermer l’historique",
        showOnlyTrashed = "Afficher uniquement les objets détruits",
        showOnlyNonTrashed = "Afficher uniquement les objets non détruits",
        locked = "Verrouillé (cliquer pour déverrouiller)", unlocked = "Déverrouillé (cliquer pour verrouiller)",
        openSettings = "Ouvrir les paramètres LootWatch", closeSettings = "Fermer les paramètres LootWatch",
        hideHistory = "Masquer les 20 derniers objets", showHistory = "Afficher les 20 derniers objets",
        boldTip = "Basculer la police grasse de l’ATH (%s)", resetTrashed = "Réinitialiser le compteur d’objets détruits",
        fence = "Receleur", launder = "Blanchiment", left = "restants", stolenBag = "Sac volé",
        filter = "Filtre", trashed = "Détruits", bounty = "Prime", heat = "Chaleur",
        unknownItem = "Objet inconnu", valuableItem = "Objet de valeur",
        sampleRecipe = "Recette : beignets à la citrouille Hlaalu",
        sampleAkaviri = "Page de style akaviroise ancestrale",
        samplePlan = "Praxis : crâne de loup dwemer ébonite",
        sampleNord = "Page de style nordique ancestrale",
    },
    de = {
        historyPinned = "Angeheftet (%d)",
        historyPinLimit = "Maximal 10 angeheftete Einträge. Löse zuerst einen.",
        historyPin = "Anheften", historyUnpin = "Anheftung lösen",
        language = "Sprache", stolen = "gestohlene", autoTrashHeader = "Auto-Verschrottungsfilter",
        enableAutoDestroy = "Auto-Zerstörungsfilter aktivieren",
        enableAutoDestroyTip = "ON: Zerstört neu erbeutete Gegenstände (%s), die Qualitäts-, Kategorie- und Goldlimits erfüllen.\nOFF: Stoppt die automatische Zerstörung. Gesperrte Gegenstände und geschützte Typen bleiben sicher.",
        maxGoldThreshold = "Maximaler Goldwert",
        maxGoldTip = "Zerstört Stapel von Gegenständen (%s), deren gesamter Basis-Hehlerwert (vor Gaunerei- und Berüchtigt-Boni) höchstens diesem Limit entspricht. Gegenstände mit unbekanntem oder 0-Gold-Basiswert werden sicherheitshalber übersprungen.",
        destroyQuality = "Qualität %s zerstören",
        qualityDestroyTip = "ON: Zerstört Gegenstände der Qualität %s %s bis zum Goldlimit.\nOFF: Schützt Gegenstände der Qualität %s %s.",
        destroyGear = "Ausrüstung %s zerstören",
        gearDestroyTip = "ON: Zerstört Ausrüstung der Qualität %s %s bis zum Goldlimit.\nOFF: Schützt alle Ausrüstung der Qualität %s %s.",
        destroyIngredient = "Zutaten zerstören",
        ingredientTip = "ON: Zerstört Handwerksgegenstände (%s) (Zutaten, Alchemie, Runen, Eigenschaften und Köder) innerhalb der Qualitäts- und Goldlimits.\nOFF: Schützt alle Zutaten, Handwerksgegenstände und Köder (%s).",
        destroyFood = "Nahrung und Getränke zerstören",
        foodTip = "ON: Zerstört Nahrung und Getränke (%s) innerhalb der Qualitäts- und Goldlimits.\nOFF: Schützt alle Nahrung und Getränke (%s).",
        destroyPotions = "Tränke und Gifte zerstören",
        potionsTip = "ON: Zerstört Tränke und Gifte (%s) innerhalb der Qualitäts- und Goldlimits.\nOFF: Schützt alle Tränke und Gifte (%s).",
        hudCounterHeader = "HUD & Zähler", lootNotification = "Beute-Benachrichtigung",
        configureLootNotification = "Meldungen einstellen",
        configureNotificationTip = "Qualitätsschwellen der Meldungen, Vorschau, Schriftgröße und Anzeigedauer festlegen.",
        font = "Schrift", hudFont = "HUD-Schrift", hudFontTip = "Legt die HUD-Textgröße fest (10–72).",
        historyFont = "Verlaufsschrift", historyFontTip = "Legt die Textgröße des Verlaufs fest (10–72).",
        showHud = "HUD anzeigen", showHudTip = "ON: Zeigt das LootWatch-HUD, den Verlauf und das aktivierte Kopfgeld- und Hitze-Fenster.\nOFF: Blendet sie aus.",
        enableChance = "Taschendiebstahlchance anzeigen",
        chanceTip = "ON: Zeigt die Taschendiebstahlchance bei geeigneten Zielen.\nOFF: Blendet sie aus.",
        lockChance = "Chance-Fenster sperren",
        lockChanceTip = "ON: Sperrt die Position der Taschendiebstahlchance.\nOFF: Ermöglicht das Verschieben.",
        chanceFont = "Chance-Schrift", chanceFontTip = "Legt die Textgröße der Taschendiebstahlchance fest (10–72).",
        enableBounty = "Kopfgeldfenster anzeigen",
        bountyTip = "ON: Zeigt das Kopfgeld- und Hitze-Fenster.\nOFF: Blendet es aus.",
        lockBounty = "Kopfgeldfenster sperren",
        lockBountyTip = "ON: Sperrt die Position von Kopfgeld und Hitze.\nOFF: Ermöglicht das Verschieben.",
        bountyFont = "Kopfgeld-Schrift", bountyFontTip = "Legt die Textgröße für Kopfgeld und Hitze fest (10–72).",
        lockHud = "HUD-Position sperren",
        lockHudTip = "ON: Sperrt die Position des Haupt-HUDs.\nOFF: Ermöglicht das Verschieben.",
        lockHistory = "Verlauf-Fenster sperren",
        lockHistoryTip = "ON: Sperrt die Position des Verlaufs.\nOFF: Ermöglicht das Verschieben.",
        off = "Aus", white = "Weiß", green = "Grün", blue = "Blau", purple = "Lila", gold = "Gold",
        motif = "Motiv", furnishingPlan = "Einrichtungsplan", recipe = "Rezept", furnishing = "Einrichtung",
        qualityNameWhite = "Weiß", qualityNameGreen = "Grün", qualityNameBlue = "Blau", qualityNamePurple = "Lila",
        normalTrash = "(Normal und Plunder)",
        secondsSuffix = " s",
        lootNotifications = "Beute-Benachrichtigungen", closeNotificationSettings = "Benachrichtigungseinstellungen schließen",
        chooseAlerts = "Wähle, welche Meldungen für gestohlene Beute angezeigt werden.",
        notificationQualityTip = "Zeigt %s-Gegenstände dieser Kategorie ab der gewählten Qualität. Klicken, um die Qualität zu ändern; Aus deaktiviert diese Meldung.",
        notificationFont = "Benachrichtigungsschrift", displayTime = "Anzeigedauer",
        notificationFontTip = "Legt die Schriftgröße der Benachrichtigungen fest (10–72).",
        displayTimeTip = "Legt fest, wie lange eine Benachrichtigung sichtbar bleibt (5–20 Sekunden).",
        preview = "Vorschau", previewTip = "Schließt die Einstellungen und zeigt eine Beispiel-Beutemeldung.",
        historyTitle = "Letzte 20 Gegenstände", closeHistory = "Verlauf schließen",
        showOnlyTrashed = "Nur zerstörte Gegenstände anzeigen",
        showOnlyNonTrashed = "Nur nicht zerstörte Gegenstände anzeigen",
        locked = "Gesperrt (klicken zum Entsperren)", unlocked = "Entsperrt (klicken zum Sperren)",
        openSettings = "LootWatch-Einstellungen öffnen", closeSettings = "LootWatch-Einstellungen schließen",
        hideHistory = "Letzte 20 Gegenstände ausblenden", showHistory = "Letzte 20 Gegenstände anzeigen",
        boldTip = "Fette HUD-Schrift umschalten (%s)", resetTrashed = "Zerstörungszähler zurücksetzen",
        fence = "Hehler", launder = "Wäsche", left = "übrig", stolenBag = "Gestohlene Beute",
        filter = "Filter", trashed = "Zerstört", bounty = "Kopfgeld", heat = "Hitze",
        unknownItem = "Unbekannter Gegenstand", valuableItem = "Wertvoller Gegenstand",
        sampleRecipe = "Rezept: Hlaalu-Kürbiskrapfen",
        sampleAkaviri = "Ahnenseite des Akaviri-Stils",
        samplePlan = "Praxis: Ebonwolf-Schädel der Dwemer",
        sampleNord = "Ahnenseite des Nord-Stils",
    },
    ru = {
        historyPinned = "Закреплено (%d)",
        historyPinLimit = "Можно закрепить не более 10 записей. Сначала открепите одну.",
        historyPin = "Закрепить", historyUnpin = "Открепить",
        language = "Язык", stolen = "краденые", autoTrashHeader = "Фильтр автоуничтожения",
        enableAutoDestroy = "Включить фильтр автоуничтожения",
        enableAutoDestroyTip = "ON: уничтожает только что подобранные предметы (%s), подходящие по качеству, категории и цене.\nOFF: отключает автоуничтожение. Запертые предметы и защищённые типы остаются в безопасности.",
        maxGoldThreshold = "Максимальная стоимость в золоте",
        maxGoldTip = "Уничтожает стопки предметов (%s), общая базовая цена у скупщика которых (до бонусов Торговли и Позора) не превышает этот предел. Предметы с неизвестной или нулевой базовой стоимостью пропускаются.",
        destroyQuality = "Уничтожать предметы качества: %s",
        qualityDestroyTip = "ON: уничтожает предметы качества %s %s в пределах лимита золота.\nOFF: защищает предметы качества %s %s.",
        destroyGear = "Уничтожать экипировку качества: %s",
        gearDestroyTip = "ON: уничтожает экипировку качества %s %s в пределах лимита золота.\nOFF: защищает всю экипировку качества %s %s.",
        destroyIngredient = "Уничтожать ингредиенты",
        ingredientTip = "ON: уничтожает ремесленные предметы (%s) (ингредиенты, алхимию, руны, особенности и приманки) с учётом качества и цены.\nOFF: защищает все ингредиенты, ремесленные предметы и приманки (%s).",
        destroyFood = "Уничтожать еду и напитки",
        foodTip = "ON: уничтожает еду и напитки (%s) с учётом качества и цены.\nOFF: защищает всю еду и напитки (%s).",
        destroyPotions = "Уничтожать зелья и яды",
        potionsTip = "ON: уничтожает зелья и яды (%s) с учётом качества и цены.\nOFF: защищает все зелья и яды (%s).",
        hudCounterHeader = "Интерфейс и счётчик", lootNotification = "Уведомление о добыче",
        configureLootNotification = "Настроить уведомления",
        configureNotificationTip = "Настройте пороги качества, вид предпросмотра, размер шрифта и время показа.",
        font = "Шрифт", hudFont = "Шрифт интерфейса", hudFontTip = "Задаёт размер текста интерфейса (10–72).",
        historyFont = "Шрифт истории", historyFontTip = "Задаёт размер текста истории (10–72).",
        showHud = "Показывать интерфейс", showHudTip = "ON: показывает интерфейс LootWatch, историю и включённое окно награды и внимания.\nOFF: скрывает их.",
        enableChance = "Показывать шанс карманной кражи",
        chanceTip = "ON: показывает шанс кражи у подходящих целей.\nOFF: скрывает его.",
        lockChance = "Закрепить окно шанса",
        lockChanceTip = "ON: закрепляет положение шанса карманной кражи.\nOFF: разрешает перемещение.",
        chanceFont = "Шрифт шанса", chanceFontTip = "Задаёт размер текста шанса карманной кражи (10–72).",
        enableBounty = "Показывать окно награды",
        bountyTip = "ON: показывает окно награды и внимания.\nOFF: скрывает его.",
        lockBounty = "Закрепить окно награды",
        lockBountyTip = "ON: закрепляет положение награды и внимания.\nOFF: разрешает перемещение.",
        bountyFont = "Шрифт награды", bountyFontTip = "Задаёт размер текста награды и внимания (10–72).",
        lockHud = "Закрепить интерфейс",
        lockHudTip = "ON: закрепляет основное окно.\nOFF: разрешает перемещение.",
        lockHistory = "Закрепить историю",
        lockHistoryTip = "ON: закрепляет окно истории.\nOFF: разрешает перемещение.",
        off = "Выкл.", white = "Белый", green = "Зелёный", blue = "Синий", purple = "Фиолетовый", gold = "Золотой",
        motif = "Мотив", furnishingPlan = "План обстановки", recipe = "Рецепт", furnishing = "Обстановка",
        qualityNameWhite = "белого", qualityNameGreen = "зелёного", qualityNameBlue = "синего", qualityNamePurple = "фиолетового",
        normalTrash = "(обычное и хлам)",
        secondsSuffix = " с",
        lootNotifications = "Уведомления о добыче", closeNotificationSettings = "Закрыть настройки уведомлений",
        chooseAlerts = "Выберите уведомления о краденой добыче.",
        notificationQualityTip = "Показывает предметы категории «%s» выбранного качества и выше. Нажмите, чтобы изменить качество; «Выкл.» отключает уведомление.",
        notificationFont = "Шрифт уведомлений", displayTime = "Время показа",
        notificationFontTip = "Задаёт размер шрифта уведомлений (10–72).",
        displayTimeTip = "Задаёт время показа каждого уведомления (5–20 секунд).",
        preview = "Предпросмотр", previewTip = "Закрывает настройки и показывает пример уведомления о добыче.",
        historyTitle = "Последние 20 предметов", closeHistory = "Закрыть историю",
        showOnlyTrashed = "Показать только уничтоженные предметы",
        showOnlyNonTrashed = "Показать только неуничтоженные предметы",
        locked = "Закреплено (нажмите, чтобы открепить)", unlocked = "Не закреплено (нажмите, чтобы закрепить)",
        openSettings = "Открыть настройки LootWatch", closeSettings = "Закрыть настройки LootWatch",
        hideHistory = "Скрыть последние 20 предметов", showHistory = "Показать последние 20 предметов",
        boldTip = "Переключить жирный шрифт (%s)", resetTrashed = "Сбросить счётчик уничтоженных предметов",
        fence = "Скупщик", launder = "Отмывание", left = "осталось", stolenBag = "Краденая добыча",
        filter = "Фильтр", trashed = "Уничтожено", bounty = "Награда", heat = "Внимание",
        unknownItem = "Неизвестный предмет", valuableItem = "Ценный предмет",
        sampleRecipe = "Рецепт: тыквенные оладьи Хлаалу",
        sampleAkaviri = "Страница стиля предков-акавирцев",
        samplePlan = "Чертёж: эбонитовый череп двемерского волка",
        sampleNord = "Страница древнего нордского стиля",
    },
    es = {
        historyPinned = "Fijados (%d)",
        historyPinLimit = "Máximo 10 entradas fijadas. Desfija una primero.",
        historyPin = "Fijar", historyUnpin = "Desfijar",
        language = "Idioma", stolen = "robados", autoTrashHeader = "Filtro de destrucción automática",
        enableAutoDestroy = "Activar filtro de destrucción automática",
        enableAutoDestroyTip = "ON: destruye objetos recién obtenidos (%s) que coincidan con los límites de calidad, categoría y oro.\nOFF: detiene la destrucción automática. Los objetos bloqueados y los tipos protegidos están a salvo.",
        maxGoldThreshold = "Valor máximo en oro",
        maxGoldTip = "Destruye lotes de objetos (%s) cuyo valor base total en el perista (antes de los bonus de Regateo e Infame) sea igual o inferior a este límite. Por seguridad, se omiten los objetos con valor base desconocido o de 0 de oro.",
        destroyQuality = "Destruir calidad %s",
        qualityDestroyTip = "ON: destruye objetos de calidad %s %s hasta el límite de oro.\nOFF: protege los objetos de calidad %s %s.",
        destroyGear = "Destruir equipo %s",
        gearDestroyTip = "ON: destruye equipo de calidad %s %s hasta el límite de oro.\nOFF: protege todo el equipo de calidad %s %s.",
        destroyIngredient = "Destruir ingredientes",
        ingredientTip = "ON: destruye objetos de artesanía (%s) (ingredientes, alquimia, runas, rasgos y cebos) dentro de los límites de calidad y oro.\nOFF: protege todos los ingredientes, objetos de artesanía y cebos (%s).",
        destroyFood = "Destruir comida y bebida",
        foodTip = "ON: destruye comida y bebida (%s) dentro de los límites de calidad y oro.\nOFF: protege toda la comida y bebida (%s).",
        destroyPotions = "Destruir pociones y venenos",
        potionsTip = "ON: destruye pociones y venenos (%s) dentro de los límites de calidad y oro.\nOFF: protege todas las pociones y venenos (%s).",
        hudCounterHeader = "Interfaz y contador", lootNotification = "Notificación de botín",
        configureLootNotification = "Configurar alertas",
        configureNotificationTip = "Define los umbrales de calidad, la vista previa, el tamaño de fuente y el tiempo de visualización.",
        font = "Fuente", hudFont = "Fuente del HUD", hudFontTip = "Establece el tamaño del texto de la interfaz (10 - 72).",
        historyFont = "Fuente del historial", historyFontTip = "Establece el tamaño del texto del historial (10 - 72).",
        showHud = "Mostrar interfaz", showHudTip = "ON: muestra la interfaz LootWatch, el historial y la ventana de recompensa y alerta si está activada.\nOFF: los oculta.",
        enableChance = "Activar ventana de probabilidad",
        chanceTip = "ON: muestra la probabilidad de robar a objetivos susceptibles.\nOFF: la oculta.",
        lockChance = "Bloquear ventana de probabilidad",
        lockChanceTip = "ON: bloquea la posición de la probabilidad de robo.\nOFF: permite moverla.",
        chanceFont = "Fuente de probabilidad", chanceFontTip = "Establece el tamaño del texto de probabilidad (10 - 72).",
        enableBounty = "Activar ventana de recompensa",
        bountyTip = "ON: muestra la ventana de recompensa y calor.\nOFF: la oculta.",
        lockBounty = "Bloquear ventana de recompensa",
        lockBountyTip = "ON: bloquea la posición de recompensa y calor.\nOFF: permite moverla.",
        bountyFont = "Fuente de recompensa", bountyFontTip = "Establece el tamaño del texto de recompensa y calor (10 - 72).",
        lockHud = "Bloquear posición de interfaz",
        lockHudTip = "ON: bloquea la posición de la interfaz principal.\nOFF: permite moverla.",
        lockHistory = "Bloquear ventana del historial",
        lockHistoryTip = "ON: bloquea la posición del historial.\nOFF: permite moverla.",
        off = "Desactivado", white = "Blanco", green = "Verde", blue = "Azul", purple = "Morado", gold = "Dorado",
        motif = "Motivo", furnishingPlan = "Plano de mobiliario", recipe = "Receta", furnishing = "Mobiliario",
        qualityNameWhite = "blanca", qualityNameGreen = "verde", qualityNameBlue = "azul", qualityNamePurple = "morada",
        normalTrash = "(normal y basura)",
        secondsSuffix = " s",
        lootNotifications = "Notificaciones de botín", closeNotificationSettings = "Cerrar ajustes de notificaciones",
        chooseAlerts = "Elige qué alertas de botín robado quieres mostrar.",
        notificationQualityTip = "Muestra objetos de %s de esta categoría con la calidad seleccionada o superior. Haz clic para cambiar la calidad; Desactivado apaga esta alerta.",
        notificationFont = "Fuente de notificaciones", displayTime = "Tiempo de visualización",
        notificationFontTip = "Establece el tamaño de fuente de las notificaciones (10-72).",
        displayTimeTip = "Establece cuánto tiempo permanece visible cada notificación (5-20 segundos).",
        preview = "Vista previa", previewTip = "Cierra los ajustes y muestra un ejemplo de notificación de botín.",
        historyTitle = "Últimos 20 objetos", closeHistory = "Cerrar historial",
        showOnlyTrashed = "Mostrar solo objetos destruidos",
        showOnlyNonTrashed = "Mostrar solo objetos no destruidos",
        locked = "Bloqueado (haz clic para desbloquear)", unlocked = "Desbloqueado (haz clic para bloquear)",
        openSettings = "Abrir ajustes de LootWatch", closeSettings = "Cerrar ajustes de LootWatch",
        hideHistory = "Ocultar los últimos 20 objetos", showHistory = "Mostrar los últimos 20 objetos",
        boldTip = "Alternar fuente en negrita (%s)", resetTrashed = "Restablecer contador de objetos destruidos",
        fence = "Perista", launder = "Lavar", left = "restantes", stolenBag = "Botín robado",
        filter = "Filtro", trashed = "Destruidos", bounty = "Recompensa", heat = "Calor",
        unknownItem = "Objeto desconocido", valuableItem = "Objeto valioso",
        sampleRecipe = "Receta: buñuelos de calabaza Hlaalu",
        sampleAkaviri = "Página de estilo akaviri ancestral",
        samplePlan = "Praxis: cráneo de lobo enano de ébano",
        sampleNord = "Página de estilo nórdico ancestral",
    },
    zh = {
        historyPinned = "已固定 (%d)",
        historyPinLimit = "最多固定10条记录，请先取消一条。",
        historyPin = "固定", historyUnpin = "取消固定",
        language = "语言", stolen = "赃物", autoTrashHeader = "自动销毁筛选",
        enableAutoDestroy = "启用自动销毁筛选",
        enableAutoDestroyTip = "ON：销毁新拾取且符合品质、类别和金币限制的物品（%s）。\nOFF：停止自动销毁。已锁定物品和受保护类型不会被销毁。",
        maxGoldThreshold = "最高金币价值",
        maxGoldTip = "当物品（%s）的总基础销赃价值（不含讨价还价和臭名昭著加成）不高于此上限时销毁该物品堆叠。为确保安全，跳过价值未知或基础价值为 0 金币的物品。",
        destroyQuality = "销毁%s品质",
        qualityDestroyTip = "ON：销毁不超过金币上限的%s品质%s物品。\nOFF：保护%s品质%s物品。",
        destroyGear = "销毁%s品质装备",
        gearDestroyTip = "ON：销毁不超过金币上限的%s品质%s装备。\nOFF：保护所有%s品质%s装备。",
        destroyIngredient = "销毁材料",
        ingredientTip = "ON：在品质和金币限制内销毁制作材料（%s）（材料、炼金物品、符文、特性和鱼饵）。\nOFF：保护所有材料、制作物品和鱼饵（%s）。",
        destroyFood = "销毁食物和饮料",
        foodTip = "ON：在品质和金币限制内销毁食物和饮料（%s）。\nOFF：保护所有食物和饮料（%s）。",
        destroyPotions = "销毁药水和毒药",
        potionsTip = "ON：在品质和金币限制内销毁药水和毒药（%s）。\nOFF：保护所有药水和毒药（%s）。",
        hudCounterHeader = "界面与计数器", lootNotification = "战利品通知",
        configureLootNotification = "配置提醒",
        configureNotificationTip = "设置提醒品质门槛、预览样式、字体大小和显示时间。",
        font = "字体", hudFont = "HUD 字体", hudFontTip = "设置界面文本大小（10 - 72）。",
        historyFont = "历史记录字体", historyFontTip = "设置历史记录的文本大小（10 - 72）。",
        showHud = "显示界面", showHudTip = "ON：显示 LootWatch 界面、历史记录和已启用的悬赏与热度窗口。\nOFF：隐藏它们。",
        enableChance = "启用扒窃几率窗口",
        chanceTip = "ON：对可扒窃目标显示扒窃几率。\nOFF：隐藏几率。",
        lockChance = "锁定几率窗口",
        lockChanceTip = "ON：锁定扒窃几率的位置。\nOFF：允许拖动。",
        chanceFont = "几率字体", chanceFontTip = "设置扒窃几率文本大小（10 - 72）。",
        enableBounty = "启用赏金窗口",
        bountyTip = "ON：显示赏金与热度窗口。\nOFF：隐藏窗口。",
        lockBounty = "锁定赏金窗口",
        lockBountyTip = "ON：锁定赏金与热度的位置。\nOFF：允许拖动。",
        bountyFont = "赏金字体", bountyFontTip = "设置赏金与热度文本大小（10 - 72）。",
        lockHud = "锁定界面位置",
        lockHudTip = "ON：锁定主界面的位置。\nOFF：允许拖动。",
        lockHistory = "锁定历史窗口",
        lockHistoryTip = "ON：锁定历史窗口的位置。\nOFF：允许拖动。",
        off = "关闭", white = "白色", green = "绿色", blue = "蓝色", purple = "紫色", gold = "金色",
        motif = "样式书", furnishingPlan = "家具图纸", recipe = "配方", furnishing = "家具",
        qualityNameWhite = "白色", qualityNameGreen = "绿色", qualityNameBlue = "蓝色", qualityNamePurple = "紫色",
        normalTrash = "（普通与垃圾）",
        secondsSuffix = " 秒",
        lootNotifications = "战利品通知", closeNotificationSettings = "关闭通知设置",
        chooseAlerts = "选择要显示的赃物提醒类别。",
        notificationQualityTip = "显示此类别中达到所选品质或更高品质的%s物品。点击可更改品质；“关闭”将停用此提醒。",
        notificationFont = "通知字体", displayTime = "显示时间",
        notificationFontTip = "设置通知字体大小（10-72）。",
        displayTimeTip = "设置每条通知的显示时长（5-20 秒）。",
        preview = "预览", previewTip = "关闭设置并显示一条战利品通知示例。",
        historyTitle = "最近 20 件物品", closeHistory = "关闭历史记录",
        showOnlyTrashed = "仅显示已销毁物品",
        showOnlyNonTrashed = "仅显示未销毁物品",
        locked = "已锁定（点击解锁）", unlocked = "未锁定（点击锁定）",
        openSettings = "打开 LootWatch 设置", closeSettings = "关闭 LootWatch 设置",
        hideHistory = "隐藏最近 20 件物品", showHistory = "显示最近 20 件物品",
        boldTip = "切换界面粗体（%s）", resetTrashed = "重置销毁计数",
        fence = "销赃", launder = "洗白", left = "剩余", stolenBag = "赃物背包",
        filter = "筛选", trashed = "已销毁", bounty = "赏金", heat = "热度",
        unknownItem = "未知物品", valuableItem = "贵重物品",
        sampleRecipe = "配方：哈拉鲁南瓜煎饼",
        sampleAkaviri = "先祖阿卡维尔风格书页",
        samplePlan = "工艺图：乌木矮人狼头骨",
        sampleNord = "先祖诺德风格书页",
    },
    ja = {
        historyPinned = "固定済み (%d)",
        historyPinLimit = "固定できる履歴は最大10件です。先に固定を解除してください。",
        historyPin = "固定", historyUnpin = "固定を解除",
        language = "言語", stolen = "盗品", autoTrashHeader = "自動破棄フィルター",
        enableAutoDestroy = "自動破棄フィルターを有効化",
        enableAutoDestroyTip = "ON：品質、カテゴリ、ゴールドの条件に合う新たなアイテム（%s）を破棄します。\nOFF：自動破棄を停止します。ロック済みアイテムと保護対象は安全です。",
        maxGoldThreshold = "最大ゴールド価値",
        maxGoldTip = "アイテム（%s）の基本フェンス価値合計（値切り・悪名ボーナス適用前）がこの上限以下の場合、スタックを破棄します。安全のため、価値不明または基本価値が0ゴールドのアイテムは対象外です。",
        destroyQuality = "%s品質を破棄",
        qualityDestroyTip = "ON：ゴールド上限以下の%s品質の%sアイテムを破棄します。\nOFF：%s品質の%sアイテムを保護します。",
        destroyGear = "%s品質の装備を破棄",
        gearDestroyTip = "ON：ゴールド上限以下の%s品質の%s装備を破棄します。\nOFF：すべての%s品質の%s装備を保護します。",
        destroyIngredient = "素材を破棄",
        ingredientTip = "ON：品質とゴールドの上限内でクラフト素材（%s）（素材、錬金術、ルーン、特性、ルアー）を破棄します。\nOFF：すべての素材、クラフトアイテム、ルアー（%s）を保護します。",
        destroyFood = "食べ物と飲み物を破棄",
        foodTip = "ON：品質とゴールドの上限内で食べ物と飲み物（%s）を破棄します。\nOFF：すべての食べ物と飲み物（%s）を保護します。",
        destroyPotions = "薬と毒を破棄",
        potionsTip = "ON：品質とゴールドの上限内で薬と毒（%s）を破棄します。\nOFF：すべての薬と毒（%s）を保護します。",
        hudCounterHeader = "HUDとカウンター", lootNotification = "戦利品通知",
        configureLootNotification = "通知設定",
        configureNotificationTip = "通知品質のしきい値、プレビュー、フォントサイズ、表示時間を設定します。",
        font = "フォント", hudFont = "HUDフォント", hudFontTip = "HUDテキストのサイズを設定します（10～72）。",
        historyFont = "履歴フォント", historyFontTip = "履歴のテキストサイズを設定します（10～72）。",
        showHud = "HUDを表示", showHudTip = "ON：LootWatch HUD、履歴、有効な懸賞金・ヒートウィンドウを表示します。\nOFF：非表示にします。",
        enableChance = "スリ成功率ウィンドウを有効化",
        chanceTip = "ON：スリ可能な対象に成功率を表示します。\nOFF：非表示にします。",
        lockChance = "成功率ウィンドウをロック",
        lockChanceTip = "ON：スリ成功率の位置を固定します。\nOFF：ドラッグで移動できます。",
        chanceFont = "成功率フォント", chanceFontTip = "スリ成功率テキストのサイズを設定します（10～72）。",
        enableBounty = "賞金ウィンドウを有効化",
        bountyTip = "ON：賞金とヒートのウィンドウを表示します。\nOFF：非表示にします。",
        lockBounty = "賞金ウィンドウをロック",
        lockBountyTip = "ON：賞金とヒートの位置を固定します。\nOFF：ドラッグで移動できます。",
        bountyFont = "賞金フォント", bountyFontTip = "賞金とヒートのテキストサイズを設定します（10～72）。",
        lockHud = "HUDの位置をロック",
        lockHudTip = "ON：メインHUDの位置を固定します。\nOFF：ドラッグで移動できます。",
        lockHistory = "履歴ウィンドウをロック",
        lockHistoryTip = "ON：履歴の位置を固定します。\nOFF：ドラッグで移動できます。",
        off = "オフ", white = "白", green = "緑", blue = "青", purple = "紫", gold = "金",
        motif = "モチーフ", furnishingPlan = "家具設計図", recipe = "レシピ", furnishing = "家具",
        qualityNameWhite = "白", qualityNameGreen = "緑", qualityNameBlue = "青", qualityNamePurple = "紫",
        normalTrash = "（ノーマル・ジャンク）",
        secondsSuffix = " 秒",
        lootNotifications = "戦利品通知", closeNotificationSettings = "通知設定を閉じる",
        chooseAlerts = "表示する盗品通知を選択してください。",
        notificationQualityTip = "このカテゴリの%sアイテムを選択した品質以上で表示します。クリックで品質を変更します。「オフ」で通知を無効にします。",
        notificationFont = "通知フォント", displayTime = "表示時間",
        notificationFontTip = "通知のフォントサイズを設定します（10～72）。",
        displayTimeTip = "各通知の表示時間を設定します（5～20秒）。",
        preview = "プレビュー", previewTip = "設定を閉じて戦利品通知のサンプルを表示します。",
        historyTitle = "最近のアイテム20件", closeHistory = "履歴を閉じる",
        showOnlyTrashed = "破棄済みアイテムのみ表示",
        showOnlyNonTrashed = "未破棄アイテムのみ表示",
        locked = "ロック中（クリックで解除）", unlocked = "ロック解除（クリックで固定）",
        openSettings = "LootWatch設定を開く", closeSettings = "LootWatch設定を閉じる",
        hideHistory = "最近のアイテム20件を隠す", showHistory = "最近のアイテム20件を表示",
        boldTip = "HUD太字を切り替え（%s）", resetTrashed = "破棄カウンターをリセット",
        fence = "盗品商", launder = "洗浄", left = "残り", stolenBag = "盗品バッグ",
        filter = "フィルター", trashed = "破棄済み", bounty = "賞金", heat = "ヒート",
        unknownItem = "不明なアイテム", valuableItem = "貴重なアイテム",
        sampleRecipe = "レシピ：フラールのカボチャフリッター",
        sampleAkaviri = "先祖伝来のアカヴィル様式ページ",
        samplePlan = "設計図：黒檀のドワーフ狼の頭蓋骨",
        sampleNord = "先祖伝来のノルド様式ページ",
    },
}

do
    local historyInfoTranslations = {
        en = {
            historyInfo = "Enable History Info",
            historyInfoTip = "Shows why each newly recorded item was destroyed or kept. Older entries may not have a reason.",
            historyReasonOld = "Reason unavailable.",
            historyReasonDisabled = "Kept: Auto-destroy paused.",
            historyReasonQualityUnknown = "Kept: Quality unavailable.",
            historyReasonLockUnknown = "Kept: Lock status unavailable.",
            historyReasonLocked = "Kept: Item locked.",
            historyReasonTypeUnknown = "Kept: Item type unavailable.",
            historyReasonProtected = "Kept: Protected item type.",
            historyReasonFood = "Kept: Food & Drink OFF.",
            historyReasonPotions = "Kept: Potions & Poisons OFF.",
            historyReasonGear = "Kept: %s Gear OFF.",
            historyReasonIngredients = "Kept: Ingredients OFF.",
            historyReasonQuality = "Kept: %s Quality OFF.",
            historyReasonUnknownQuality = "Kept: Quality OFF.",
            historyReasonUnknownGear = "Kept: Gear quality OFF.",
            historyReasonValue = "Kept: Base value unknown or 0g.",
            historyReasonLimit = "Kept: Invalid gold limit.",
            historyReasonGold = "Kept: Over threshold.\nQuality: Not recorded.\nThreshold: %s.",
            historyReasonStack = "Kept: Joined existing stack.",
            historyReasonUnavailable = "Kept: Destroy unavailable.",
            historyReasonDestroyed = "Destroy requested.\nQuality: Not recorded.\nThreshold: %s.",
            historyReasonDestroyedGear = "Destroy requested.\n%s Gear: ON\nThreshold: %s.",
            historyReasonDestroyedQuality = "Destroy requested.\n%s Quality: ON\nThreshold: %s.",
            historyReasonGoldGear = "Kept: Over threshold.\n%s Gear: ON\nThreshold: %s.",
            historyReasonGoldQuality = "Kept: Over threshold.\n%s Quality: ON\nThreshold: %s.",
        },
        fr = {
            historyInfo = "Activer les infos de l'historique",
            historyInfoTip = "Affiche pourquoi les nouveaux objets ont été détruits ou conservés. Les anciennes entrées peuvent ne pas avoir de raison.",
            historyReasonOld = "Raison indisponible pour cette entrée.",
            historyReasonDisabled = "Non détruit : destruction automatique en pause.",
            historyReasonQualityUnknown = "Non détruit : qualité impossible à vérifier.",
            historyReasonLockUnknown = "Non détruit : verrouillage impossible à vérifier.",
            historyReasonLocked = "Non détruit : objet verrouillé.",
            historyReasonTypeUnknown = "Non détruit : type impossible à vérifier.",
            historyReasonProtected = "Non détruit : type toujours protégé.",
            historyReasonFood = "Non détruit : destruction de nourriture et boissons désactivée.",
            historyReasonPotions = "Non détruit : destruction de potions et poisons désactivée.",
            historyReasonGear = "Non détruit : destruction d'équipement %s désactivée.",
            historyReasonIngredients = "Non détruit : destruction de matériaux et ingrédients désactivée.",
            historyReasonQuality = "Non détruit : destruction de qualité %s désactivée.",
            historyReasonUnknownQuality = "Non détruit : destruction de cette qualité désactivée.",
            historyReasonUnknownGear = "Non détruit : destruction de cette qualité d'équipement désactivée.",
            historyReasonValue = "Non détruit : valeur de base inconnue ou nulle.",
            historyReasonLimit = "Non détruit : limite d'or invalide.",
            historyReasonGold = "Conservé : limite dépassée.\nQualité non enregistrée.\nLimite : %s.",
            historyReasonStack = "Non détruit : butin ajouté à une pile existante.",
            historyReasonUnavailable = "Non détruit : destruction indisponible.",
            historyReasonDestroyed = "Destruction demandée.\nQualité non enregistrée.\nLimite : %s.",
            historyReasonDestroyedGear = "Destruction demandée.\nÉquipement %s : activé\nLimite : %s.",
            historyReasonDestroyedQuality = "Destruction demandée.\nQualité %s : activée\nLimite : %s.",
            historyReasonGoldGear = "Conservé : limite dépassée.\nÉquipement %s : activé\nLimite : %s.",
            historyReasonGoldQuality = "Conservé : limite dépassée.\nQualité %s : activée\nLimite : %s.",
        },
        de = {
            historyInfo = "Verlaufsinfo aktivieren",
            historyInfoTip = "Zeigt, warum neue Gegenstände zerstört oder behalten wurden. Ältere Einträge haben möglicherweise keinen Grund.",
            historyReasonOld = "Für diesen Eintrag ist kein Grund verfügbar.",
            historyReasonDisabled = "Nicht zerstört: Auto-Zerstörung war pausiert.",
            historyReasonQualityUnknown = "Nicht zerstört: Qualität konnte nicht geprüft werden.",
            historyReasonLockUnknown = "Nicht zerstört: Sperrstatus konnte nicht geprüft werden.",
            historyReasonLocked = "Nicht zerstört: Gegenstand war gesperrt.",
            historyReasonTypeUnknown = "Nicht zerstört: Gegenstandstyp konnte nicht geprüft werden.",
            historyReasonProtected = "Nicht zerstört: Gegenstandstyp ist immer geschützt.",
            historyReasonFood = "Nicht zerstört: Zerstörung von Speisen und Getränken war deaktiviert.",
            historyReasonPotions = "Nicht zerstört: Zerstörung von Tränken und Giften war deaktiviert.",
            historyReasonGear = "Nicht zerstört: Zerstörung von Ausrüstung (%s) war deaktiviert.",
            historyReasonIngredients = "Nicht zerstört: Zerstörung von Zutaten und Handwerksmaterial war deaktiviert.",
            historyReasonQuality = "Nicht zerstört: Zerstörung der Qualität %s war deaktiviert.",
            historyReasonUnknownQuality = "Nicht zerstört: Zerstörung dieser Qualität war deaktiviert.",
            historyReasonUnknownGear = "Nicht zerstört: Zerstörung dieser Ausrüstungsqualität war deaktiviert.",
            historyReasonValue = "Nicht zerstört: Basis-Hehlerwert unbekannt oder null.",
            historyReasonLimit = "Nicht zerstört: Goldlimit war ungültig.",
            historyReasonGold = "Behalten: Limit überschritten.\nQualität nicht gespeichert.\nLimit: %s.",
            historyReasonStack = "Nicht zerstört: Beute wurde einem bestehenden Stapel hinzugefügt.",
            historyReasonUnavailable = "Nicht zerstört: Zerstörung war nicht verfügbar.",
            historyReasonDestroyed = "Zerstörung angefordert.\nQualität nicht gespeichert.\nLimit: %s.",
            historyReasonDestroyedGear = "Zerstörung angefordert.\nAusrüstung %s: AN\nLimit: %s.",
            historyReasonDestroyedQuality = "Zerstörung angefordert.\nQualität %s: AN\nLimit: %s.",
            historyReasonGoldGear = "Behalten: Limit überschritten.\nAusrüstung %s: AN\nLimit: %s.",
            historyReasonGoldQuality = "Behalten: Limit überschritten.\nQualität %s: AN\nLimit: %s.",
        },
        ru = {
            historyInfo = "Показывать причину в истории",
            historyInfoTip = "Показывает, почему новые предметы уничтожены или сохранены. Для старых записей причина может отсутствовать.",
            historyReasonOld = "Причина для этой записи недоступна.",
            historyReasonDisabled = "Не уничтожено: автоуничтожение было приостановлено.",
            historyReasonQualityUnknown = "Не уничтожено: не удалось проверить качество.",
            historyReasonLockUnknown = "Не уничтожено: не удалось проверить блокировку.",
            historyReasonLocked = "Не уничтожено: предмет заблокирован.",
            historyReasonTypeUnknown = "Не уничтожено: не удалось проверить тип предмета.",
            historyReasonProtected = "Не уничтожено: этот тип всегда защищён.",
            historyReasonFood = "Не уничтожено: уничтожение еды и напитков отключено.",
            historyReasonPotions = "Не уничтожено: уничтожение зелий и ядов отключено.",
            historyReasonGear = "Не уничтожено: уничтожение экипировки (%s) отключено.",
            historyReasonIngredients = "Не уничтожено: уничтожение ингредиентов и материалов отключено.",
            historyReasonQuality = "Не уничтожено: уничтожение качества %s отключено.",
            historyReasonUnknownQuality = "Не уничтожено: уничтожение этого качества отключено.",
            historyReasonUnknownGear = "Не уничтожено: уничтожение экипировки этого качества отключено.",
            historyReasonValue = "Не уничтожено: базовая цена неизвестна или равна нулю.",
            historyReasonLimit = "Не уничтожено: неверный лимит золота.",
            historyReasonGold = "Сохранено: выше лимита.\nКачество не записано.\nЛимит: %s.",
            historyReasonStack = "Не уничтожено: добыча добавлена к существующей стопке.",
            historyReasonUnavailable = "Не уничтожено: уничтожение недоступно.",
            historyReasonDestroyed = "Уничтожение запрошено.\nКачество не записано.\nЛимит: %s.",
            historyReasonDestroyedGear = "Уничтожение запрошено.\nЭкипировка (%s): ВКЛ\nЛимит: %s.",
            historyReasonDestroyedQuality = "Уничтожение запрошено.\nКачество %s: ВКЛ\nЛимит: %s.",
            historyReasonGoldGear = "Сохранено: выше лимита.\nЭкипировка (%s): ВКЛ\nЛимит: %s.",
            historyReasonGoldQuality = "Сохранено: выше лимита.\nКачество %s: ВКЛ\nЛимит: %s.",
        },
        es = {
            historyInfo = "Activar información del historial",
            historyInfoTip = "Muestra por qué se destruyeron o conservaron objetos nuevos. Las entradas antiguas pueden no tener motivo.",
            historyReasonOld = "Motivo no disponible para esta entrada.",
            historyReasonDisabled = "No destruido: la destrucción automática estaba pausada.",
            historyReasonQualityUnknown = "No destruido: no se pudo comprobar la calidad.",
            historyReasonLockUnknown = "No destruido: no se pudo comprobar el bloqueo.",
            historyReasonLocked = "No destruido: objeto bloqueado.",
            historyReasonTypeUnknown = "No destruido: no se pudo comprobar el tipo.",
            historyReasonProtected = "No destruido: este tipo está siempre protegido.",
            historyReasonFood = "No destruido: la destrucción de comida y bebida estaba desactivada.",
            historyReasonPotions = "No destruido: la destrucción de pociones y venenos estaba desactivada.",
            historyReasonGear = "No destruido: la destrucción de equipo %s estaba desactivada.",
            historyReasonIngredients = "No destruido: la destrucción de ingredientes y materiales estaba desactivada.",
            historyReasonQuality = "No destruido: la destrucción de calidad %s estaba desactivada.",
            historyReasonUnknownQuality = "No destruido: la destrucción de esta calidad estaba desactivada.",
            historyReasonUnknownGear = "No destruido: la destrucción de esta calidad de equipo estaba desactivada.",
            historyReasonValue = "No destruido: valor base desconocido o cero.",
            historyReasonLimit = "No destruido: límite de oro no válido.",
            historyReasonGold = "Conservado: supera el límite.\nCalidad no registrada.\nLímite: %s.",
            historyReasonStack = "No destruido: el botín se añadió a un lote existente.",
            historyReasonUnavailable = "No destruido: destrucción no disponible.",
            historyReasonDestroyed = "Destrucción solicitada.\nCalidad no registrada.\nLímite: %s.",
            historyReasonDestroyedGear = "Destrucción solicitada.\nEquipo %s: activado\nLímite: %s.",
            historyReasonDestroyedQuality = "Destrucción solicitada.\nCalidad %s: activada\nLímite: %s.",
            historyReasonGoldGear = "Conservado: supera el límite.\nEquipo %s: activado\nLímite: %s.",
            historyReasonGoldQuality = "Conservado: supera el límite.\nCalidad %s: activada\nLímite: %s.",
        },
        zh = {
            historyInfo = "启用历史信息",
            historyInfoTip = "显示新记录的物品被销毁或保留的原因。旧记录可能没有原因。",
            historyReasonOld = "此记录没有可用的原因。",
            historyReasonDisabled = "未销毁：自动销毁已暂停。",
            historyReasonQualityUnknown = "未销毁：无法检查物品品质。",
            historyReasonLockUnknown = "未销毁：无法检查物品锁定状态。",
            historyReasonLocked = "未销毁：物品已锁定。",
            historyReasonTypeUnknown = "未销毁：无法检查物品类型。",
            historyReasonProtected = "未销毁：此物品类型始终受保护。",
            historyReasonFood = "未销毁：食物和饮料销毁已关闭。",
            historyReasonPotions = "未销毁：药水和毒药销毁已关闭。",
            historyReasonGear = "未销毁：%s品质装备销毁已关闭。",
            historyReasonIngredients = "未销毁：材料和制作物品销毁已关闭。",
            historyReasonQuality = "未销毁：%s品质销毁已关闭。",
            historyReasonUnknownQuality = "未销毁：此品质的销毁设置已关闭。",
            historyReasonUnknownGear = "未销毁：此装备品质的销毁设置已关闭。",
            historyReasonValue = "未销毁：基础销赃价值未知或为零。",
            historyReasonLimit = "未销毁：金币上限无效。",
            historyReasonGold = "保留：超过上限。\n品质未记录。\n上限：%s。",
            historyReasonStack = "未销毁：新物品合并到已有堆叠中。",
            historyReasonUnavailable = "未销毁：无法执行销毁。",
            historyReasonDestroyed = "已请求销毁。\n品质未记录。\n上限：%s。",
            historyReasonDestroyedGear = "已请求销毁。\n%s装备：开启\n上限：%s。",
            historyReasonDestroyedQuality = "已请求销毁。\n%s品质：开启\n上限：%s。",
            historyReasonGoldGear = "保留：超过上限。\n%s装备：开启\n上限：%s。",
            historyReasonGoldQuality = "保留：超过上限。\n%s品质：开启\n上限：%s。",
        },
        ja = {
            historyInfo = "履歴の理由を表示",
            historyInfoTip = "新しいアイテムが破棄または保持された理由を表示します。古い履歴には理由がない場合があります。",
            historyReasonOld = "この履歴の理由はありません。",
            historyReasonDisabled = "未破棄：自動破棄が一時停止中でした。",
            historyReasonQualityUnknown = "未破棄：品質を確認できませんでした。",
            historyReasonLockUnknown = "未破棄：ロック状態を確認できませんでした。",
            historyReasonLocked = "未破棄：アイテムがロックされていました。",
            historyReasonTypeUnknown = "未破棄：アイテム種別を確認できませんでした。",
            historyReasonProtected = "未破棄：この種別は常に保護されます。",
            historyReasonFood = "未破棄：食べ物と飲み物の破棄が無効でした。",
            historyReasonPotions = "未破棄：薬と毒の破棄が無効でした。",
            historyReasonGear = "未破棄：%s品質の装備の破棄が無効でした。",
            historyReasonIngredients = "未破棄：素材と製作アイテムの破棄が無効でした。",
            historyReasonQuality = "未破棄：%s品質の破棄が無効でした。",
            historyReasonUnknownQuality = "未破棄：この品質の破棄が無効でした。",
            historyReasonUnknownGear = "未破棄：この品質の装備の破棄が無効でした。",
            historyReasonValue = "未破棄：基本盗品商価格が不明かゼロでした。",
            historyReasonLimit = "未破棄：ゴールド上限が無効でした。",
            historyReasonGold = "保持：上限超過。\n品質は未記録。\n上限：%s。",
            historyReasonStack = "未破棄：新しい戦利品が既存のスタックに追加されました。",
            historyReasonUnavailable = "未破棄：破棄を実行できませんでした。",
            historyReasonDestroyed = "破棄を要求。\n品質は未記録。\n上限：%s。",
            historyReasonDestroyedGear = "破棄を要求。\n%s装備：有効\n上限：%s。",
            historyReasonDestroyedQuality = "破棄を要求。\n%s品質：有効\n上限：%s。",
            historyReasonGoldGear = "保持：上限超過。\n%s装備：有効\n上限：%s。",
            historyReasonGoldQuality = "保持：上限超過。\n%s品質：有効\n上限：%s。",
        },
    }
    for language, strings in pairs(historyInfoTranslations) do
        for key, value in pairs(strings) do
            TRANSLATIONS[language][key] = value
        end
    end
end

local TOGGLE_LABELS = {
    en = { on = "ON", off = "OFF" },
    fr = { on = "ACTIVÉ", off = "DÉSACTIVÉ" },
    de = { on = "AN", off = "AUS" },
    ru = { on = "ВКЛ", off = "ВЫКЛ" },
    es = { on = "ACTIVADO", off = "DESACTIVADO" },
    zh = { on = "开启", off = "关闭" },
    ja = { on = "有効", off = "無効" },
}

local function L(key, ...)
    local language = LW.sv and LW.sv.language or "en"
    local translations = TRANSLATIONS[language]
    local text = translations and translations[key] or nil
    if not text then
        text = TRANSLATIONS.en and TRANSLATIONS.en[key] or nil
    end
    if not text then
        text = key
    end
    if select("#", ...) > 0 then
        text = string.format(text, ...)
    end
    local labels = TOGGLE_LABELS[language] or TOGGLE_LABELS.en
    text = string.gsub(text, "ON:", function() return labels.on .. ":" end)
    text = string.gsub(text, "OFF:", function() return labels.off .. ":" end)
    return text
end

local function GetToggleState(isEnabled)
    local language = LW.sv and LW.sv.language or "en"
    local labels = TOGGLE_LABELS[language] or TOGGLE_LABELS.en
    return isEnabled and labels.on or labels.off
end

local function SetOverlayVisibility(control, shouldShow)
    if not control then return end
    shouldShow = shouldShow and true or false

    if control == LW.hudControl and LW.autoDestroyToggleBtn then
        SetOverlayVisibility(LW.autoDestroyToggleBtn, shouldShow)
    end

    local previousState = LW._overlayVisibilityStates[control]
    if previousState == shouldShow then return end
    LW._overlayVisibilityStates[control] = shouldShow

    if previousState == nil then
        control:SetAlpha(1)
        control:SetHidden(not shouldShow)
        return
    end

    local animation = LW._overlayAnimations[control]
    if not animation and type(ZO_AlphaAnimation) == "table" and type(ZO_AlphaAnimation.New) == "function" then
        animation = ZO_AlphaAnimation:New(control)
        LW._overlayAnimations[control] = animation
    end

    if not animation then
        control:SetAlpha(1)
        control:SetHidden(not shouldShow)
        return
    end

    if shouldShow then
        animation:FadeIn(0, OVERLAY_FADE_DURATION)
    else
        animation:FadeOut(0, OVERLAY_FADE_DURATION, nil, function(fadedControl)
            if LW._overlayVisibilityStates[fadedControl] == false then
                fadedControl:SetHidden(true)
            end
        end)
    end
end

local _latestBountyVal = nil
local _bountyZeroConfirmedUntil = 0
local RefreshOverlayVisibility

local function ParseCleanNumber(rawText)
    if type(rawText) ~= "string" then return nil end
    local clean = string.gsub(rawText, "|c%x%x%x%x%x%x", "")
    clean = string.gsub(clean, "|r", "")
    clean = string.gsub(clean, "^%s*(.-)%s*$", "%1")
    if clean == "" then return nil end

    local numPart = string.match(clean, "(%d[%d%.,]*)[gG]?%s*$")
    if not numPart then return nil end

    local stripped = string.gsub(numPart, "[%.,]", "")
    local n = tonumber(stripped)
    if type(n) == "number" and n >= 0 then
        return math.floor(n + 0.5)
    end
    return nil
end

local function ReadLiveBounty(debugOut)
    local bounty = nil
    local now = type(GetGameTimeMilliseconds) == "function" and GetGameTimeMilliseconds() or 0

    -- Match ESO's own lower-right bounty display, which uses the full payoff amount.
    if type(GetFullBountyPayoffAmount) == "function" then
        local okFull, rawFull = pcall(GetFullBountyPayoffAmount)
        if okFull and type(rawFull) == "number" and rawFull >= 0 then
            local parsed = math.floor(rawFull + 0.5)
            if parsed > 0 or now >= _bountyZeroConfirmedUntil then
                bounty = parsed
            end
        end
    end

    if type(GetBounty) == "function" then
        local okB, rawB = pcall(GetBounty)
        if bounty == nil and okB and type(rawB) == "number" and rawB >= 0 then
            local parsed = math.floor(rawB + 0.5)
            if parsed > 0 or now >= _bountyZeroConfirmedUntil then
                bounty = parsed
            end
        end
    end

    if bounty == nil and type(GetBountyAndInfamy) == "function" then
        local okBi, rawBounty = pcall(GetBountyAndInfamy)
        if okBi and type(rawBounty) == "number" and rawBounty >= 0 then
            local parsed = math.floor(rawBounty + 0.5)
            if parsed > 0 or now >= _bountyZeroConfirmedUntil then
                bounty = parsed
            end
        end
    end

    local bountyLabelControls = {
        ZO_HUDInfamyMeterBounty,
        ZO_HUDInfamyMeterBountyLabel,
    }

    if bounty == nil then
        for _, labelControl in pairs(bountyLabelControls) do
            if type(labelControl) == "userdata" and type(labelControl.GetText) == "function" then
                local okLabel, labelText = pcall(labelControl.GetText, labelControl)
                if okLabel then
                    local parsed = ParseCleanNumber(labelText)
                    if parsed ~= nil and (parsed > 0 or now >= _bountyZeroConfirmedUntil) then
                        bounty = parsed
                        break
                    end
                end
            end
        end
    end

    if bounty == nil and type(ZO_HUDInfamyMeter) == "table" and type(ZO_HUDInfamyMeter.infamyMeterState) == "table" then
        local stateBounty = ZO_HUDInfamyMeter.infamyMeterState.bounty
        if type(stateBounty) == "number" and stateBounty >= 0 then
            local parsed = math.floor(stateBounty + 0.5)
            if parsed > 0 or now >= _bountyZeroConfirmedUntil then
                bounty = parsed
            end
        end
    end

    if bounty == nil then
        if _latestBountyVal == 0 and now < _bountyZeroConfirmedUntil then
            return nil
        end
        bounty = _latestBountyVal
    else
        _latestBountyVal = bounty
    end

    if debugOut then
        table.insert(debugOut, string.format("DisplayedBounty=%s | MeterStateBounty=%s",
            tostring(bounty),
            tostring(ZO_HUDInfamyMeter and ZO_HUDInfamyMeter.infamyMeterState and ZO_HUDInfamyMeter.infamyMeterState.bounty)
        ))
    end

    return bounty
end

local function NormalizeQuality(quality)
    if type(ITEM_FUNCTIONAL_QUALITY_TRASH) == "number" and quality == ITEM_FUNCTIONAL_QUALITY_TRASH then
        return ITEM_FUNCTIONAL_QUALITY_NORMAL
    end
    return quality
end

local function GetNotificationQualityOption(value)
    for index, option in ipairs(NOTIFICATION_QUALITY_OPTIONS) do
        if option.value == value then
            return option, index
        end
    end
    return NOTIFICATION_QUALITY_OPTIONS[1], 1
end

local function FormatGold(amount)
    amount = math.floor((amount or 0) + 0.5)
    local formatted = tostring(amount)
    while true do
        local k
        formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1.%2")
        if k == 0 then break end
    end
    return formatted .. "g"
end

local function GetLeftCountColorHex(leftCount)
    local n = tonumber(leftCount) or 0
    if n <= 0 then
        return MATTE_RED_HEX
    elseif n <= 50 then
        return MATTE_GOLD_HEX
    end
    return MATTE_GREEN_HEX
end

local function ClampFontSize(val, fallback)
    local raw = (type(val) == "number") and val or fallback
    return zo_clamp(math.floor(raw + 0.5), HUD_FONT_MIN, HUD_FONT_MAX)
end

local function GetEffectiveHudFontSize()
    local baseSize = ClampFontSize(LW.sv and LW.sv.hudFontSize, HUD_DEFAULT_FONT_SIZE)
    local isBold = (LW.sv and LW.sv.hudBold) and true or false
    if isBold and type(HUD_FONT_BOLD_EXTRA_PX) == "number" and HUD_FONT_BOLD_EXTRA_PX > 0 then
        return zo_clamp(baseSize + math.floor(HUD_FONT_BOLD_EXTRA_PX + 0.5), HUD_FONT_MIN, HUD_FONT_MAX)
    end
    return baseSize
end

local function ResolveHudFontName(sizePx, isBold)
    local s = zo_clamp(math.floor((tonumber(sizePx) or HUD_DEFAULT_FONT_SIZE) + 0.5), HUD_FONT_MIN, HUD_FONT_MAX)
    if isBold then
        return string.format("EsoUI/Common/Fonts/Univers67.otf|%d|soft-shadow-thick", s)
    end
    return string.format("EsoUI/Common/Fonts/Univers57.otf|%d|soft-shadow-thin", s)
end

local function EstimateFontVisualSize(sizePx, isBold)
    local base = zo_clamp(math.floor((tonumber(sizePx) or HUD_DEFAULT_FONT_SIZE) + 0.5), HUD_FONT_MIN, HUD_FONT_MAX)
    return isBold and math.floor(base * 1.06 + 0.5) or base
end

local function NormalizeAbilityName(name)
    if type(name) ~= "string" then return "" end
    local clean = zo_strformat("<<1>>", name)
    return string.lower(string.gsub(clean or "", "^%s*(.-)%s*$", "%1"))
end

local function ResolveHagglingPercentFromRank(rank)
    if type(rank) ~= "number" or rank <= 0 then
        return 0
    end
    local r = zo_clamp(math.floor(rank + 0.5), 0, 4)
    return HAGGLING_RANK_BONUS[r] or 0
end

local function RankFromHagglingPercent(pct)
    if pct == 10 then return 4 end
    if pct == 7 then return 3 end
    if pct == 4 then return 2 end
    if pct == 2 then return 1 end
    return 0
end

local function DetectHagglingFromDescription(skillType, lineIndex, abilityIndex)
    if type(GetSkillAbilityDescription) == "function" then
        local okDesc, desc = pcall(GetSkillAbilityDescription, skillType, lineIndex, abilityIndex)
        if okDesc and type(desc) == "string" then
            local cleanDesc = zo_strformat("<<1>>", desc)
            local worthPct = string.match(cleanDesc, "worth%s+(%d+)%%")
            if worthPct then
                local r = RankFromHagglingPercent(tonumber(worthPct))
                if r > 0 then
                    return r
                end
            end
        end
    end

    if type(GetSkillAbilityUpgradeInfo) == "function" then
        local okUpg, upgRank = pcall(GetSkillAbilityUpgradeInfo, skillType, lineIndex, abilityIndex)
        if okUpg and type(upgRank) == "number" and upgRank >= 0 then
            return zo_clamp(math.floor(upgRank + 0.5), 0, 4)
        end
    end

    return nil
end

local function DetectHagglingState()
    if type(GetTotalFenceHagglingBonus) == "function" then
        local okBonus, bonusPct = pcall(GetTotalFenceHagglingBonus)
        if okBonus and type(bonusPct) == "number" and bonusPct >= 0 then
            return RankFromHagglingPercent(bonusPct), bonusPct
        end
    end

    if type(GetNumSkillTypes) ~= "function" or type(GetNumSkillLines) ~= "function" then
        return 0, 0
    end

    local okTypes, numSkillTypes = pcall(GetNumSkillTypes)
    if not okTypes or type(numSkillTypes) ~= "number" then return 0, 0 end

    for skillType = 1, numSkillTypes do
        local okLines, numLines = pcall(GetNumSkillLines, skillType)
        if okLines and type(numLines) == "number" then
            for lineIndex = 1, numLines do
                local okAbilities, numAbilities = pcall(GetNumSkillAbilities, skillType, lineIndex)
                if okAbilities and type(numAbilities) == "number" then
                    for abilityIndex = 1, numAbilities do
                        local okInfo, name, _, earnedRank, passive, _, _, currentRank = pcall(GetSkillAbilityInfo, skillType, lineIndex, abilityIndex)
                        if okInfo and passive and NormalizeAbilityName(name) == "haggling" then
                            local descRank = DetectHagglingFromDescription(skillType, lineIndex, abilityIndex)
                            if type(descRank) == "number" then
                                return descRank, ResolveHagglingPercentFromRank(descRank)
                            end

                            local rank = 0
                            if type(currentRank) == "number" and currentRank > 0 then
                                rank = math.floor(currentRank + 0.5)
                            elseif type(earnedRank) == "number" and earnedRank > 0 then
                                rank = math.floor(earnedRank + 0.5)
                            end

                            rank = zo_clamp(rank, 0, 4)
                            return rank, ResolveHagglingPercentFromRank(rank)
                        end
                    end
                end
            end
        end
    end

    return 0, 0
end

local function DetectInfamousBonusPercent()
    if type(GetNumChampionDisciplines) ~= "function" then
        return 0
    end

    local okDisc, numDisciplines = pcall(GetNumChampionDisciplines)
    if not okDisc or type(numDisciplines) ~= "number" then return 0 end

    for disciplineIndex = 1, numDisciplines do
        local numSkills = 0
        if type(GetNumChampionDisciplineSkills) == "function" then
            local okDS, dSkills = pcall(GetNumChampionDisciplineSkills, disciplineIndex)
            if okDS and type(dSkills) == "number" then
                numSkills = dSkills
            end
        end
        if numSkills == 0 and type(GetNumChampionSkills) == "function" then
            local okS, sCount = pcall(GetNumChampionSkills, disciplineIndex)
            if okS and type(sCount) == "number" then
                numSkills = sCount
            end
        end

        for skillIndex = 1, numSkills do
            local skillId = nil
            if type(GetChampionSkillId) == "function" then
                local okId, id = pcall(GetChampionSkillId, disciplineIndex, skillIndex)
                if okId and id then
                    skillId = id
                end
            end

            if skillId then
                local rawName = nil
                if type(GetChampionSkillName) == "function" then
                    local okName, n = pcall(GetChampionSkillName, skillId)
                    if okName and type(n) == "string" then
                        rawName = n
                    end
                end

                if skillId == 77 or NormalizeAbilityName(rawName) == "infamous" then
                    local spent = 0
                    if type(GetNumPointsSpentOnChampionSkill) == "function" then
                        local okSpent, pts = pcall(GetNumPointsSpentOnChampionSkill, skillId)
                        if okSpent and type(pts) == "number" and pts > 0 then
                            spent = pts
                        end
                    end
                    if spent == 0 and type(GetNumPointsSpentOnChampionSkillById) == "function" then
                        local okSpentId, ptsId = pcall(GetNumPointsSpentOnChampionSkillById, skillId)
                        if okSpentId and type(ptsId) == "number" and ptsId > 0 then
                            spent = ptsId
                        end
                    end

                    if spent >= 25 then
                        return 25
                    end
                end
            end
        end
    end

    return 0
end

local function GetBonusBreakdown()
    if LW._bonusCacheDirty then
        LW._cachedHagglingRank, LW._cachedHagglingPct = DetectHagglingState()
        LW._cachedInfamousPct = DetectInfamousBonusPercent()
        LW._bonusCacheDirty = false
    end

    local totalPct = zo_clamp(LW._cachedHagglingPct + LW._cachedInfamousPct, 0, 35)
    return totalPct, LW._cachedHagglingRank, LW._cachedHagglingPct, LW._cachedInfamousPct
end

local function InvalidateBonusCache()
    LW._bonusCacheDirty = true
end

local function GetAutoStolenBonusPercent()
    local totalPct = GetBonusBreakdown()
    return totalPct
end

local function GetStolenBonusMultiplier()
    return 1 + (GetAutoStolenBonusPercent() / 100)
end

local function ApplyStolenBonus(baseGold)
    return math.floor(((baseGold or 0) * GetStolenBonusMultiplier()) + 0.5)
end

local function GetScreenDimensions()
    if GuiRoot and type(GuiRoot.GetDimensions) == "function" then
        local width, height = GuiRoot:GetDimensions()
        if type(width) == "number" and type(height) == "number" then
            return width, height
        end
    end
    return 1920, 1080
end

local function GetBackpackSlotCount()
    if type(GetBagSize) == "function" then
        local sz = GetBagSize(BAG_BACKPACK)
        if type(sz) == "number" and sz > 0 then
            return sz
        end
    end
    if type(GetBagUseableSize) == "function" then
        local usz = GetBagUseableSize(BAG_BACKPACK)
        if type(usz) == "number" and usz > 0 then
            return usz
        end
    end
    if type(GetNumBagUsedSlots) == "function" then
        return GetNumBagUsedSlots(BAG_BACKPACK) or 0
    end
    return 0
end

local function IsPureFenceTreasureItem(bagId, slotIndex, itemLink)
    if type(GetItemType) == "function" then
        local okType, itemType = pcall(GetItemType, bagId, slotIndex)
        if okType and itemType == ITEMTYPE_TREASURE then
            return true
        end
    end

    if itemLink and itemLink ~= "" and type(GetItemLinkItemType) == "function" then
        local okLinkType, linkItemType = pcall(GetItemLinkItemType, itemLink)
        if okLinkType and linkItemType == ITEMTYPE_TREASURE then
            return true
        end
    end

    return false
end

local function GetSafeSlotSellValue(bagId, slotIndex, itemLink)
    local stackCount = 1
    if type(GetSlotStackSize) == "function" then
        local okCnt, cnt = pcall(GetSlotStackSize, bagId, slotIndex)
        if okCnt and type(cnt) == "number" and cnt > 0 then
            stackCount = cnt
        end
    end

    if type(GetItemSellValue) == "function" then
        local okV, resV = pcall(GetItemSellValue, bagId, slotIndex)
        if okV and type(resV) == "number" and resV >= 0 then
            return math.floor((resV * stackCount) + 0.5)
        end
    end

    if itemLink and itemLink ~= "" and type(GetItemLinkSellValue) == "function" then
        local okLV, resLV = pcall(GetItemLinkSellValue, itemLink)
        if okLV and type(resLV) == "number" and resLV >= 0 then
            return math.floor((resLV * stackCount) + 0.5)
        end
    end

    if itemLink and itemLink ~= "" and type(GetItemLinkValue) == "function" then
        local okVal, resVal = pcall(GetItemLinkValue, itemLink, false)
        if okVal and type(resVal) == "number" and resVal >= 0 then
            return math.floor((resVal * stackCount) + 0.5)
        end
    end

    if itemLink and itemLink ~= "" and type(GetItemLinkInfo) == "function" then
        local okInfo, _, _, sellPrice = pcall(GetItemLinkInfo, itemLink)
        if okInfo and type(sellPrice) == "number" and sellPrice >= 0 then
            return math.floor((sellPrice * stackCount) + 0.5)
        end
    end

    return nil
end

local function IsFenceSellingWithBonus()
    if not FENCE_MANAGER
        or type(FENCE_MANAGER.HasBonusToSellingStolenItems) ~= "function"
        or not SYSTEMS
        or type(SYSTEMS.GetObject) ~= "function"
    then
        return false
    end

    local okFence, fence = pcall(function()
        return SYSTEMS:GetObject("fence")
    end)
    if not okFence or not fence or type(fence.IsSellingStolenItems) ~= "function" then
        return false
    end

    local okSelling, isSelling = pcall(function()
        return fence:IsSellingStolenItems()
    end)
    local okBonus, hasBonus = pcall(function()
        return FENCE_MANAGER:HasBonusToSellingStolenItems()
    end)
    return okSelling and isSelling and okBonus and hasBonus
end

local function GetSafeStolenFenceSellValue(bagId, slotIndex, itemLink)
    local stackCount = 1
    if type(GetSlotStackSize) == "function" then
        local okCount, count = pcall(GetSlotStackSize, bagId, slotIndex)
        if okCount and type(count) == "number" and count > 0 then
            stackCount = count
        end
    end

    if IsFenceSellingWithBonus() and type(GetItemSellValueWithBonuses) == "function" then
        local okValue, value = pcall(GetItemSellValueWithBonuses, bagId, slotIndex)
        if okValue and type(value) == "number" and value >= 0 then
            return math.floor((value * stackCount) + 0.5)
        end
    end

    local baseValue = GetSafeSlotSellValue(bagId, slotIndex, itemLink)
    if type(baseValue) == "number" then
        local unitBaseValue = baseValue / stackCount
        return ApplyStolenBonus(unitBaseValue) * stackCount
    end

    return nil
end

local function CalculateStolenBagValue()
    local totalStolenFenceValue = 0
    local totalStolenCount = 0
    local pureTreasureCount = 0
    local numSlots = GetBackpackSlotCount()

    for slotIndex = 0, numSlots - 1 do
        local isStolen = false
        if type(IsItemStolen) == "function" then
            local okS, resS = pcall(IsItemStolen, BAG_BACKPACK, slotIndex)
            if okS and resS then
                isStolen = true
            end
        end

        local itemLink = nil
        if type(GetItemLink) == "function" then
            local okL, resL = pcall(GetItemLink, BAG_BACKPACK, slotIndex)
            if okL and type(resL) == "string" and resL ~= "" then
                itemLink = resL
            end
        end

        if not isStolen and itemLink and type(IsItemLinkStolen) == "function" then
            local okLS, resLS = pcall(IsItemLinkStolen, itemLink)
            if okLS and resLS then
                isStolen = true
            end
        end

        if isStolen then
            totalStolenCount = totalStolenCount + 1
            if IsPureFenceTreasureItem(BAG_BACKPACK, slotIndex, itemLink) then
                pureTreasureCount = pureTreasureCount + 1
            end
            local slotVal = GetSafeStolenFenceSellValue(BAG_BACKPACK, slotIndex, itemLink)
            if type(slotVal) == "number" and slotVal > 0 then
                totalStolenFenceValue = totalStolenFenceValue + slotVal
            end
        end
    end

    return totalStolenFenceValue, totalStolenCount, pureTreasureCount
end

local function SafeGetFenceSellInfo()
    if type(GetFenceSellTransactionInfo) == "function" then
        local ok, maxLimit, used = pcall(GetFenceSellTransactionInfo)
        if ok then
            return used or 0, maxLimit or 0
        end
    end
    return 0, 0
end

local function SafeGetFenceLaunderInfo()
    if type(GetFenceLaunderTransactionInfo) == "function" then
        local ok, maxLimit, used = pcall(GetFenceLaunderTransactionInfo)
        if ok then
            return used or 0, maxLimit or 0
        end
    end
    return 0, 0
end

local function SafeReadBountyValue()
    return ReadLiveBounty()
end

local function SafeReadHeatInfo()
    local heatValue = 0

    if type(GetInfamy) == "function" then
        local okI, rawI = pcall(GetInfamy)
        if okI and type(rawI) == "number" and rawI >= 0 then
            heatValue = math.floor(rawI + 0.5)
        end
    end

    if heatValue > 0 then
        return MATTE_RED_HEX, tostring(heatValue)
    end
    return MATTE_GREEN_HEX, "0"
end

local function GetBountyColorHex(bounty)
    local b = tonumber(bounty) or 0
    if b > 0 then
        return MATTE_RED_HEX
    end
    return MATTE_GREEN_HEX
end

local function ReadMousePos()
    if type(GetUIMousePosition) == "function" then
        local x, y = GetUIMousePosition()
        if type(x) == "number" and type(y) == "number" then
            return x, y
        end
    end
    return nil, nil
end

local function CreateLockIconControl(namePrefix, parent, isLockedGetter, onToggleFunc)
    local wm = WINDOW_MANAGER

    local btn = wm:CreateControl(namePrefix .. "_Btn", parent, CT_CONTROL)
    btn:SetDimensions(16, 18)
    btn:SetMouseEnabled(true)

    local function MakeLockPart(partName, w, h)
        local t = wm:CreateControl(namePrefix .. "_" .. partName, btn, CT_TEXTURE)
        t:SetDimensions(w, h)
        t:SetMouseEnabled(false)
        return t
    end

    local body = MakeLockPart("Body", 12, 9)
    body:SetAnchor(BOTTOMLEFT, btn, BOTTOMLEFT, 1, 0)

    local left = MakeLockPart("Left", 2, 6)
    local right = MakeLockPart("Right", 2, 6)
    local top = MakeLockPart("Top", 8, 2)
    local hole = MakeLockPart("Hole", 2, 3)
    hole:SetAnchor(CENTER, body, CENTER, 0, 0)

    local iconObj = {
        btn = btn,
        body = body,
        left = left,
        right = right,
        top = top,
        hole = hole,
        isLockedGetter = isLockedGetter,
    }

    local function ApplyVisual(hovered)
        local locked = isLockedGetter and isLockedGetter() or false
        local r, g, b

        if locked then
            r = hovered and 0.45 or 0.30
            g = hovered and 0.96 or 0.80
            b = hovered and 0.56 or 0.40
        else
            r = hovered and 1.00 or 0.92
            g = hovered and 1.00 or 0.92
            b = hovered and 0.72 or 0.92
        end

        body:SetColor(r, g, b, 1)
        left:SetColor(r, g, b, 1)
        right:SetColor(r, g, b, 1)
        top:SetColor(r, g, b, 1)
        hole:SetColor(0.05, 0.05, 0.07, 1)

        left:ClearAnchors()
        right:ClearAnchors()
        top:ClearAnchors()

        if locked then
            left:SetDimensions(2, 6)
            left:SetAnchor(BOTTOMLEFT, body, TOPLEFT, 2, 2)

            right:SetDimensions(2, 6)
            right:SetAnchor(BOTTOMRIGHT, body, TOPRIGHT, -2, 2)

            top:SetDimensions(8, 2)
            top:SetAnchor(BOTTOMLEFT, left, TOPLEFT, 0, 0)
        else
            left:SetDimensions(2, 5)
            left:SetAnchor(BOTTOMLEFT, body, TOPLEFT, 2, 2)

            top:SetDimensions(8, 2)
            top:SetAnchor(BOTTOMLEFT, left, TOPLEFT, 0, 0)

            right:SetDimensions(2, 4)
            right:SetAnchor(TOPLEFT, top, TOPRIGHT, -2, -2)
        end
    end

    iconObj.Update = ApplyVisual

    btn:SetHandler("OnMouseEnter", function(control)
        ApplyVisual(true)
        local text = (isLockedGetter and isLockedGetter()) and L("locked") or L("unlocked")
        ZO_Tooltips_ShowTextTooltip(control, TOP, text)
    end)

    btn:SetHandler("OnMouseExit", function()
        ApplyVisual(false)
        ZO_Tooltips_HideTextTooltip()
    end)

    btn:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
            if onToggleFunc then
                onToggleFunc()
            end
            ApplyVisual(true)
            local text = (isLockedGetter and isLockedGetter()) and L("locked") or L("unlocked")
            ZO_Tooltips_ShowTextTooltip(btn, TOP, text)
        end
    end)

    ApplyVisual(false)
    return iconObj
end

local function IsSettingsPanelOpen()
    local LAM2 = LibAddonMenu2
    if LAM2 and LAM2.panelControl and type(LAM2.panelControl.IsHidden) == "function" then
        if not LAM2.panelControl:IsHidden() then
            return true
        end
    end
    return LW.settingsOpen and true or false
end

local function UpdateSettingsVisual(hovered)
    if not LW.gearIcon then return end

    local activeOrHover = hovered or IsSettingsPanelOpen()
    local r, g, b = (activeOrHover and 1.00 or 0.85), (activeOrHover and 0.85 or 0.85), (activeOrHover and 0.35 or 0.88)
    LW.gearIcon:SetColor(r, g, b, 1)
end

local function UpdateScrollVisual(hovered)
    if not LW.scrollIcon then return end

    local activeOrHover = hovered or LW.historyOpen
    local r, g, b = (activeOrHover and 1.00 or 0.86), (activeOrHover and 0.85 or 0.86), (activeOrHover and 0.40 or 0.88)
    LW.scrollIcon:SetColor(r, g, b, 1)
end

local function UpdateBoldButtonVisual(hovered)
    if not LW.boldBtnIcon then return end

    local isBold = (LW.sv and LW.sv.hudBold) and true or false
    if hovered then
        LW.boldBtnIcon:SetColor(1.00, 0.90, 0.40, 1)
    elseif isBold then
        LW.boldBtnIcon:SetColor(0.96, 0.77, 0.26, 1)
    else
        LW.boldBtnIcon:SetColor(1, 1, 1, 1)
    end
end

local function UpdateResetButtonVisual(hovered)
    if not LW.resetTrashedIcon then return end

    if hovered then
        LW.resetTrashedIcon:SetColor(1.00, 0.90, 0.40, 1)
    else
        LW.resetTrashedIcon:SetColor(1, 1, 1, 1)
    end
end

local function UpdateAutoDestroyToggleVisual(hovered)
    if not LW.autoDestroyToggleBtn or not LW.sv then return end

    local enabled = LW.sv.enabled == true
    local r, g, b = 1, 1, 1
    if hovered then
        r, g, b = 1.00, 0.85, 0.35
    end
    for _, part in ipairs(LW.autoDestroyPauseBars or {}) do
        part:SetColor(r, g, b, 1)
        part:SetHidden(not enabled)
    end
    for _, part in ipairs(LW.autoDestroyPlayIcons or {}) do
        part:SetColor(r, g, b, 1)
        part:SetHidden(enabled)
    end
end

local function SaveWindowState(win, cfgTable, minW, minH, maxW, maxH)
    if not win or not cfgTable then return end
    local left = type(win.GetLeft) == "function" and win:GetLeft() or nil
    local top = type(win.GetTop) == "function" and win:GetTop() or nil
    if type(left) ~= "number" or type(top) ~= "number" then return end

    local w = type(win.GetWidth) == "function" and win:GetWidth() or minW
    local h = type(win.GetHeight) == "function" and win:GetHeight() or minH
    w = zo_clamp(math.floor(w + 0.5), minW, maxW)
    h = zo_clamp(math.floor(h + 0.5), minH, maxH)

    local screenW, screenH = GetScreenDimensions()
    local clampedX = math.floor(math.max(0, math.min(math.max(0, screenW - w), left)) + 0.5)
    local clampedY = math.floor(math.max(0, math.min(math.max(0, screenH - h), top)) + 0.5)

    cfgTable.point = TOPLEFT
    cfgTable.relPoint = TOPLEFT
    cfgTable.x = clampedX
    cfgTable.y = clampedY
    cfgTable.width = w
    cfgTable.height = h

    win:SetDimensions(w, h)
    win:ClearAnchors()
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, clampedX, clampedY)
end

local function ApplyWindowState(win, cfgTable, fallbackX, fallbackY, fallbackW, fallbackH, minW, minH, maxW, maxH)
    if not win then return end
    local x = (cfgTable and type(cfgTable.x) == "number") and cfgTable.x or fallbackX
    local y = (cfgTable and type(cfgTable.y) == "number") and cfgTable.y or fallbackY
    local w = (cfgTable and type(cfgTable.width) == "number") and cfgTable.width or fallbackW
    local h = (cfgTable and type(cfgTable.height) == "number") and cfgTable.height or fallbackH

    w = zo_clamp(w, minW, maxW)
    h = zo_clamp(h, minH, maxH)

    win:SetDimensions(w, h)
    win:ClearAnchors()
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
end

local function StopDragLoop(eventKey, stateKey)
    EVENT_MANAGER:UnregisterForUpdate(eventKey)
    LW[stateKey] = nil
end

local function BeginTitleDrag(win, isLockedFn, saveFn, eventKey, stateKey)
    if not win or (isLockedFn and isLockedFn()) then return end
    StopDragLoop(eventKey, stateKey)

    local mx, my = ReadMousePos()
    local startLeft = win:GetLeft() or 0
    local startTop = win:GetTop() or 0
    if type(mx) ~= "number" or type(my) ~= "number" then return end

    LW[stateKey] = {
        startMx = mx,
        startMy = my,
        startLeft = startLeft,
        startTop = startTop,
        moved = false,
    }

    EVENT_MANAGER:RegisterForUpdate(eventKey, 10, function()
        if isLockedFn and isLockedFn() then
            StopDragLoop(eventKey, stateKey)
            return
        end
        local drag = LW[stateKey]
        if not drag or not win or win:IsHidden() then
            StopDragLoop(eventKey, stateKey)
            return
        end
        if type(IsMouseButtonDown) == "function" and not IsMouseButtonDown(MOUSE_BUTTON_INDEX_LEFT) then
            local didMove = drag.moved
            StopDragLoop(eventKey, stateKey)
            if didMove and saveFn then
                saveFn()
            end
            return
        end
        local curX, curY = ReadMousePos()
        if type(curX) == "number" and type(curY) == "number" then
            local dx = curX - drag.startMx
            local dy = curY - drag.startMy
            if not drag.moved and (math.abs(dx) >= DRAG_THRESHOLD_PX or math.abs(dy) >= DRAG_THRESHOLD_PX) then
                drag.moved = true
            end
            if drag.moved then
                win:ClearAnchors()
                win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, drag.startLeft + dx, drag.startTop + dy)
            end
        end
    end)
end

local function SetResizeHandlesLocked(handles, locked)
    for _, handle in ipairs(handles or {}) do
        handle:SetMouseEnabled(not locked)
        handle:SetHidden(locked)
    end
end

local function CreateWindowResizeHandles(win, isLockedFn, minW, minH, maxW, maxH, onResize, saveFn, eventKey, stateKey)
    local wm = WINDOW_MANAGER
    local specs = {
        { name = "left", edges = { left = true }, width = 6, height = 1, anchors = {
            { TOPLEFT, TOPLEFT, 0, 14 }, { BOTTOMLEFT, BOTTOMLEFT, 0, -14 },
        } },
        { name = "right", edges = { right = true }, width = 6, height = 1, anchors = {
            { TOPRIGHT, TOPRIGHT, 0, 14 }, { BOTTOMRIGHT, BOTTOMRIGHT, 0, -14 },
        } },
        { name = "top", edges = { top = true }, width = 1, height = 6, anchors = {
            { TOPLEFT, TOPLEFT, 14, 0 }, { TOPRIGHT, TOPRIGHT, -24, 0 },
        } },
        { name = "bottom", edges = { bottom = true }, width = 1, height = 6, anchors = {
            { BOTTOMLEFT, BOTTOMLEFT, 14, 0 }, { BOTTOMRIGHT, BOTTOMRIGHT, -14, 0 },
        } },
        { name = "topLeft", edges = { left = true, top = true }, width = 8, height = 8, anchors = {
            { TOPLEFT, TOPLEFT, 0, 0 },
        } },
        { name = "topRight", edges = { right = true, top = true }, width = 6, height = 6, anchors = {
            { TOPRIGHT, TOPRIGHT, 0, 0 },
        } },
        { name = "bottomLeft", edges = { left = true, bottom = true }, width = 10, height = 10, anchors = {
            { BOTTOMLEFT, BOTTOMLEFT, 0, 0 },
        } },
        { name = "bottomRight", edges = { right = true, bottom = true }, width = 10, height = 10, anchors = {
            { BOTTOMRIGHT, BOTTOMRIGHT, 0, 0 },
        } },
    }

    local function FinishResize()
        local state = LW[stateKey]
        if not state then return end
        StopDragLoop(eventKey, stateKey)
        if state.moved and saveFn then
            saveFn()
        end
    end

    local function UpdateResize()
        local state = LW[stateKey]
        if not state then
            EVENT_MANAGER:UnregisterForUpdate(eventKey)
            return
        end
        if isLockedFn and isLockedFn() then
            FinishResize()
            return
        end
        if type(IsMouseButtonDown) == "function" and not IsMouseButtonDown(MOUSE_BUTTON_INDEX_LEFT) then
            FinishResize()
            return
        end

        local mouseX, mouseY = ReadMousePos()
        if type(mouseX) ~= "number" or type(mouseY) ~= "number" then return end

        local dx = mouseX - state.startMx
        local dy = mouseY - state.startMy
        if not state.moved and math.abs(dx) < DRAG_THRESHOLD_PX and math.abs(dy) < DRAG_THRESHOLD_PX then
            return
        end

        local screenW, screenH = GetScreenDimensions()
        local currentMaxW = math.min(maxW, screenW)
        local currentMaxH = math.min(maxH, screenH)
        local newW = state.startW
        local newH = state.startH
        local newLeft = state.startLeft
        local newTop = state.startTop

        if state.edges.left then
            newW = zo_clamp(state.startW - dx, minW, currentMaxW)
            newLeft = state.startLeft + state.startW - newW
            if newLeft < 0 then
                newLeft = 0
                newW = zo_clamp(state.startLeft + state.startW, minW, currentMaxW)
            end
        elseif state.edges.right then
            newW = zo_clamp(state.startW + dx, minW, currentMaxW)
            newW = math.min(newW, screenW - newLeft)
        end
        if state.edges.top then
            newH = zo_clamp(state.startH - dy, minH, currentMaxH)
            newTop = state.startTop + state.startH - newH
            if newTop < 0 then
                newTop = 0
                newH = zo_clamp(state.startTop + state.startH, minH, currentMaxH)
            end
        elseif state.edges.bottom then
            newH = zo_clamp(state.startH + dy, minH, currentMaxH)
            newH = math.min(newH, screenH - newTop)
        end

        newW = math.max(minW, newW)
        newH = math.max(minH, newH)
        newLeft = zo_clamp(newLeft, 0, math.max(0, screenW - newW))
        newTop = zo_clamp(newTop, 0, math.max(0, screenH - newH))
        if newW == state.lastW and newH == state.lastH
            and newLeft == state.lastLeft and newTop == state.lastTop
        then
            return
        end

        state.moved = true
        state.lastW = newW
        state.lastH = newH
        state.lastLeft = newLeft
        state.lastTop = newTop
        win:SetDimensions(newW, newH)
        win:ClearAnchors()
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, newLeft, newTop)
        if onResize then
            onResize()
        end
    end

    local handles = {}
    for _, spec in ipairs(specs) do
        local resizeSpec = spec
        local handle = wm:CreateControl(nil, win, CT_CONTROL)
        handle:SetDimensions(resizeSpec.width, resizeSpec.height)
        for _, anchor in ipairs(resizeSpec.anchors) do
            handle:SetAnchor(anchor[1], win, anchor[2], anchor[3], anchor[4])
        end
        handle:SetMouseEnabled(true)

        local visual = wm:CreateControl(nil, handle, CT_BACKDROP)
        visual:SetAnchorFill(handle)
        visual:SetCenterColor(0, 0, 0, 0)
        visual:SetEdgeColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, 0)
        visual:SetEdgeTexture("", 1, 1, 0)
        visual:SetMouseEnabled(false)

        handle:SetHandler("OnMouseEnter", function()
            if not (isLockedFn and isLockedFn()) then
                visual:SetCenterColor(0.7, 0.58, 0.2, 0.12)
                visual:SetEdgeColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, 0.75)
            end
        end)
        handle:SetHandler("OnMouseExit", function()
            visual:SetCenterColor(0, 0, 0, 0)
            visual:SetEdgeColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, 0)
        end)
        handle:SetHandler("OnMouseDown", function(_, button)
            if button ~= MOUSE_BUTTON_INDEX_LEFT or (isLockedFn and isLockedFn()) then return end
            FinishResize()
            local mouseX, mouseY = ReadMousePos()
            if type(mouseX) ~= "number" or type(mouseY) ~= "number" then return end
            local left = win:GetLeft()
            local top = win:GetTop()
            local width, height = win:GetDimensions()
            if type(left) ~= "number" or type(top) ~= "number" then return end
            LW[stateKey] = {
                startMx = mouseX,
                startMy = mouseY,
                startLeft = left,
                startTop = top,
                startW = width,
                startH = height,
                edges = resizeSpec.edges,
                lastLeft = left,
                lastTop = top,
                lastW = width,
                lastH = height,
                moved = false,
            }
            EVENT_MANAGER:RegisterForUpdate(eventKey, 15, UpdateResize)
        end)
        handle:SetHandler("OnMouseUp", function(_, button)
            if button == MOUSE_BUTTON_INDEX_LEFT then
                FinishResize()
            end
        end)
        handles[#handles + 1] = handle
    end

    return handles
end

local function SetHudLocked(locked)
    LW.sv.locked = locked and true or false
    if LW.hudControl then
        LW.hudControl:SetMovable(false)
    end
    SetResizeHandlesLocked(LW.hudResizeHandles, LW.sv.locked)
    if LW.hudLock then
        LW.hudLock.Update(false)
    end
end

local function SetHistoryLocked(locked)
    LW.sv.historyLocked = locked and true or false
    if LW.historyWin then
        LW.historyWin:SetMovable(false)
    end
    SetResizeHandlesLocked(LW.historyResizeHandles, LW.sv.historyLocked)
    if LW.historyLock then
        LW.historyLock.Update(false)
    end
end

local function ApplyChanceFontSize()
    if not LW.chanceLabel or not LW.sv then return end
    local sz = ClampFontSize(LW.sv.chanceFontSize, CHANCE_DEFAULT_FONT_SIZE)
    LW.chanceLabel:SetFont(string.format("EsoUI/Common/Fonts/Univers67.otf|%d|soft-shadow-thick", sz))
end

local CHANCE_BG_SEGMENT_COUNT = 129

local function UpdateChanceBackground()
    if not LW.chanceWin or not LW.chanceLabel then return end

    local textW, textH = 44, 24
    if type(LW.chanceLabel.GetTextWidth) == "function" then
        local okW, width = pcall(LW.chanceLabel.GetTextWidth, LW.chanceLabel)
        if okW and type(width) == "number" and width > 0 then
            textW = width
        end
    end
    if type(LW.chanceLabel.GetTextHeight) == "function" then
        local okH, height = pcall(LW.chanceLabel.GetTextHeight, LW.chanceLabel)
        if okH and type(height) == "number" and height > 0 then
            textH = height
        end
    end

    local winW = LW.chanceWin:GetWidth() or 110
    local winH = LW.chanceWin:GetHeight() or 46
    local bgW = math.min(winW, textW + 60)
    local bgH = math.min(winH, textH + 8)
    local left = (winW - bgW) / 2
    local top = (winH - bgH) / 2
    if LW._chanceBgWidth == bgW and LW._chanceBgHeight == bgH
        and LW._chanceBgLeft == left and LW._chanceBgTop == top then return end
    LW._chanceBgWidth, LW._chanceBgHeight = bgW, bgH
    LW._chanceBgLeft, LW._chanceBgTop = left, top

    local segmentW = bgW / #LW.chanceBgSegments
    for i, segment in ipairs(LW.chanceBgSegments) do
        segment:ClearAnchors()
        segment:SetDimensions(segmentW, bgH)
        segment:SetAnchor(TOPLEFT, LW.chanceWin, TOPLEFT, left + (i - 1) * segmentW, top)
    end
end

local function SetChanceFontSize(newSize)
    if not LW.sv then return end
    LW.sv.chanceFontSize = ClampFontSize(newSize, CHANCE_DEFAULT_FONT_SIZE)
    ApplyChanceFontSize()
    UpdateChanceBackground()
end

local function UpdateChanceWindow()
    if not LW.chanceWin or not LW.chanceLabel or not LW.sv then return end

    if LW.sv.chanceEnabled == false then
        SetOverlayVisibility(LW.chanceWin, false)
        return
    end

    local isLocked = LW.sv.chanceLocked and true or false
    LW.chanceWin:SetMouseEnabled(not isLocked)

    local chancePct = nil
    local isGreen = false
    if type(GetGameCameraInteractableActionInfo) == "function"
        and type(GetGameCameraPickpocketingBonusInfo) == "function"
        and type(ADDITIONAL_INTERACT_INFO_PICKPOCKET_CHANCE) == "number"
    then
        local okInfo, _, _, interactionBlocked, _, additionalInfo = pcall(GetGameCameraInteractableActionInfo)
        if okInfo and not interactionBlocked and additionalInfo == ADDITIONAL_INTERACT_INFO_PICKPOCKET_CHANCE then
            local okChance, isInBonus, _, percentChance = pcall(GetGameCameraPickpocketingBonusInfo)
            if okChance and type(percentChance) == "number" and percentChance >= 0 then
                chancePct = math.min(math.floor(percentChance + 0.5), 100)
                isGreen = isInBonus and true or false
            end
        end
    end

    if chancePct ~= nil then
        LW.chanceLabel:SetText(string.format("%d%%", chancePct))
        if isGreen then
            LW.chanceLabel:SetColor(0.20, 0.90, 0.35, 1)
        else
            LW.chanceLabel:SetColor(0.90, 0.85, 0.60, 1)
        end
        UpdateChanceBackground()
        SetOverlayVisibility(LW.chanceWin, not LW._menuHidden)
    else
        LW.chanceLabel:SetText("")
        SetOverlayVisibility(LW.chanceWin, false)
    end
end

local function SetChanceEnabled(enabled)
    LW.sv.chanceEnabled = enabled and true or false
    UpdateChanceWindow()
end

local function SetChanceLocked(locked)
    LW.sv.chanceLocked = locked and true or false
    if LW.chanceWin then
        LW.chanceWin:SetMovable(false)
        LW.chanceWin:SetMouseEnabled(not LW.sv.chanceLocked)
    end
    UpdateChanceWindow()
end

local function CreateChanceWindow()
    local wm = WINDOW_MANAGER

    local win = wm:CreateTopLevelWindow("LootWatch_ChanceWindow")
    win:SetClampedToScreen(true)
    win:SetMouseEnabled(not (LW.sv and LW.sv.chanceLocked))
    win:SetMovable(false)
    win:SetHidden(true)

    local screenW, screenH = GetScreenDimensions()
    local defaultX = math.floor((screenW - 110) / 2)
    local defaultY = math.floor((screenH - 46) / 2)

    LW.sv.chanceWin = LW.sv.chanceWin or {}
    ApplyWindowState(win, LW.sv.chanceWin, defaultX, defaultY, 110, 46, 80, 36, 260, 120)

    local function SaveChance()
        SaveWindowState(win, LW.sv.chanceWin, 80, 36, 260, 120)
    end

    LW.chanceBgSegments = {}
    for i = 1, CHANCE_BG_SEGMENT_COUNT do
        local segment = wm:CreateControl("LootWatch_ChanceWindow_BG" .. i, win, CT_BACKDROP)
        segment:SetPixelRoundingEnabled(false)
        local alpha = 1 - math.abs((i - 1) * 2 / (CHANCE_BG_SEGMENT_COUNT - 1) - 1)
        segment:SetCenterColor(0, 0, 0, alpha)
        segment:SetEdgeColor(0, 0, 0, 0)
        segment:SetEdgeTexture("", 1, 1, 0)
        segment:SetMouseEnabled(false)
        LW.chanceBgSegments[i] = segment
    end

    local label = wm:CreateControl("LootWatch_ChanceWindow_Label", win, CT_LABEL)
    label:SetFont(string.format("EsoUI/Common/Fonts/Univers67.otf|%d|soft-shadow-thick", ClampFontSize(LW.sv and LW.sv.chanceFontSize, CHANCE_DEFAULT_FONT_SIZE)))
    label:SetAnchorFill(win)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetMouseEnabled(false)
    label:SetText("85%")

    win:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and not LW.sv.chanceLocked then
            BeginTitleDrag(
                win,
                function() return LW.sv and LW.sv.chanceLocked end,
                SaveChance,
                ADDON_NAME .. "_ChanceDragLoop",
                "_chanceDrag"
            )
        end
    end)

    win:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and LW._chanceDrag then
            local didMove = LW._chanceDrag.moved
            StopDragLoop(ADDON_NAME .. "_ChanceDragLoop", "_chanceDrag")
            if didMove and not LW.sv.chanceLocked then
                SaveChance()
            end
        end
    end)

    LW.chanceWin = win
    LW.chanceLabel = label
    UpdateChanceWindow()
end

local function ApplyBountyFontAndFit()
    if not LW.bountyWin or not LW.bountyLabel or not LW.sv then return end
    local sz = ClampFontSize(LW.sv.bountyFontSize, BOUNTY_DEFAULT_FONT_SIZE)
    LW.bountyLabel:SetFont(string.format("EsoUI/Common/Fonts/Univers67.otf|%d|soft-shadow-thick", sz))
    if LW._bountyDrag then
        LW._bountyFitPending = true
        return
    end
    LW._bountyFitPending = false
    LW.bountyLabel:ClearAnchors()
    LW.bountyLabel:SetDimensions(10000, 180)
    LW.bountyLabel:SetAnchor(TOPLEFT, LW.bountyWin, TOPLEFT, 0, 0)

    local txtW = 190
    if type(LW.bountyLabel.GetTextWidth) == "function" then
        local okW, w = pcall(LW.bountyLabel.GetTextWidth, LW.bountyLabel)
        if okW and type(w) == "number" and w > 0 then
            txtW = w
        end
    end

    local txtH = sz + 8
    if type(LW.bountyLabel.GetTextHeight) == "function" then
        local okH, h = pcall(LW.bountyLabel.GetTextHeight, LW.bountyLabel)
        if okH and type(h) == "number" and h > 0 then
            txtH = h
        end
    end
    LW.bountyLabel:ClearAnchors()
    LW.bountyLabel:SetAnchorFill(LW.bountyWin)

    local winW = zo_clamp(math.floor(txtW + 28 + 0.5), 140, 900)
    local winH = zo_clamp(math.floor(txtH + 14 + 0.5), 34, 180)

    local oldLeft = LW.bountyWin:GetLeft()
    local oldTop = LW.bountyWin:GetTop()
    local oldW = LW.bountyWin:GetWidth()
    local oldH = LW.bountyWin:GetHeight()
    local saved = LW.sv.bountyWin or {}
    oldLeft = type(oldLeft) == "number" and oldLeft or saved.x or 0
    oldTop = type(oldTop) == "number" and oldTop or saved.y or 0
    oldW = type(oldW) == "number" and oldW or saved.width or winW
    oldH = type(oldH) == "number" and oldH or saved.height or winH
    local centerX = LW._bountyCenterX or (oldLeft + oldW / 2)
    local centerY = LW._bountyCenterY or (oldTop + oldH / 2)
    LW._bountyCenterX, LW._bountyCenterY = centerX, centerY
    local screenW, screenH = GetScreenDimensions()
    local left = zo_clamp(math.floor(centerX - winW / 2 + 0.5), 0, math.max(0, screenW - winW))
    local top = zo_clamp(math.floor(centerY - winH / 2 + 0.5), 0, math.max(0, screenH - winH))

    LW.bountyWin:SetDimensions(winW, winH)
    LW.bountyWin:ClearAnchors()
    LW.bountyWin:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, left, top)
    if LW.sv.bountyWin then
        LW.sv.bountyWin.x = left
        LW.sv.bountyWin.y = top
        LW.sv.bountyWin.width = winW
        LW.sv.bountyWin.height = winH
    end
end

local function UpdateBountyWindow()
    if not LW.bountyWin or not LW.bountyLabel or not LW.sv then return end

    if LW.sv.bountyEnabled == false or LW.sv.showHud == false then
        SetOverlayVisibility(LW.bountyWin, false)
        return
    end

    local isLocked = LW.sv.bountyLocked and true or false
    LW.bountyWin:SetMouseEnabled(not isLocked)

    local bounty = SafeReadBountyValue()
    local bountyKnown = type(bounty) == "number" and bounty >= 0
    local bountyText = bountyKnown and FormatGold(bounty) or "--"

    local bountyHex = bountyKnown and GetBountyColorHex(bounty) or "|cBBBBBB"
    local heatHex, heatValText = SafeReadHeatInfo()

    local text = string.format(
        "%s%s:|r %s%s|r  |cBBBBBB|||r  %s%s:|r %s%s|r",
        MATTE_GOLD_HEX, L("bounty"), bountyHex, bountyText, MATTE_GOLD_HEX, L("heat"), heatHex, heatValText
    )
    if type(LW.bountyLabel.GetText) ~= "function" or LW.bountyLabel:GetText() ~= text then
        LW.bountyLabel:SetText(text)
        ApplyBountyFontAndFit()
    elseif LW._bountyFitPending and not LW._bountyDrag then
        ApplyBountyFontAndFit()
    end

    SetOverlayVisibility(LW.bountyWin, not LW._menuHidden)
end

local function SetBountyEnabled(enabled)
    LW.sv.bountyEnabled = enabled and true or false
    UpdateBountyWindow()
end

local function SetBountyLocked(locked)
    LW.sv.bountyLocked = locked and true or false
    if LW.bountyWin then
        LW.bountyWin:SetMovable(false)
        LW.bountyWin:SetMouseEnabled(not LW.sv.bountyLocked)
    end
    UpdateBountyWindow()
end

local function SetBountyFontSize(newSize)
    if not LW.sv then return end
    LW.sv.bountyFontSize = ClampFontSize(newSize, BOUNTY_DEFAULT_FONT_SIZE)
    ApplyBountyFontAndFit()
end

local function CreateBountyWindow()
    local wm = WINDOW_MANAGER

    local win = wm:CreateTopLevelWindow("LootWatch_BountyWindow")
    win:SetClampedToScreen(true)
    win:SetMouseEnabled(not (LW.sv and LW.sv.bountyLocked))
    win:SetMovable(false)
    win:SetHidden(true)

    local screenW, screenH = GetScreenDimensions()
    local defaultX = math.floor((screenW - 230) / 2)
    local defaultY = math.floor((screenH - 44) / 2) + 54

    LW.sv.bountyWin = LW.sv.bountyWin or {}
    ApplyWindowState(win, LW.sv.bountyWin, defaultX, defaultY, 230, 44, 140, 34, 900, 180)
    local saved = LW.sv.bountyWin
    local savedX = type(saved.x) == "number" and saved.x or defaultX
    local savedY = type(saved.y) == "number" and saved.y or defaultY
    local savedW = type(saved.width) == "number" and zo_clamp(saved.width, 140, 900) or 230
    local savedH = type(saved.height) == "number" and zo_clamp(saved.height, 34, 180) or 44
    LW._bountyCenterX = savedX + savedW / 2
    LW._bountyCenterY = savedY + savedH / 2

    local function SaveBounty()
        SaveWindowState(win, LW.sv.bountyWin, 140, 34, 900, 180)
        LW._bountyCenterX = LW.sv.bountyWin.x + LW.sv.bountyWin.width / 2
        LW._bountyCenterY = LW.sv.bountyWin.y + LW.sv.bountyWin.height / 2
        ApplyBountyFontAndFit()
    end

    local bg = wm:CreateControl("LootWatch_BountyWindow_BG", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetCenterColor(0.05, 0.05, 0.07, 0.85)
    bg:SetEdgeColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, THEME_BORDER_A)
    bg:SetEdgeTexture("", 1, 1, 0)

    local label = wm:CreateControl("LootWatch_BountyWindow_Label", win, CT_LABEL)
    label:SetFont(string.format("EsoUI/Common/Fonts/Univers67.otf|%d|soft-shadow-thick", ClampFontSize(LW.sv and LW.sv.bountyFontSize, BOUNTY_DEFAULT_FONT_SIZE)))
    label:SetAnchorFill(win)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetMouseEnabled(false)

    win:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and not LW.sv.bountyLocked then
            BeginTitleDrag(
                win,
                function() return LW.sv and LW.sv.bountyLocked end,
                SaveBounty,
                ADDON_NAME .. "_BountyDragLoop",
                "_bountyDrag"
            )
        end
    end)

    win:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and LW._bountyDrag then
            local didMove = LW._bountyDrag.moved
            StopDragLoop(ADDON_NAME .. "_BountyDragLoop", "_bountyDrag")
            if didMove and not LW.sv.bountyLocked then
                SaveBounty()
            end
        end
    end)

    LW.bountyWin = win
    LW.bountyBg = bg
    LW.bountyLabel = label
    UpdateBountyWindow()
end

local function ResetTrashedCounterOnly()
    if not LW.sv then return end
    LW.sv.destroyedCount = 0
end

local function ActivateCursorPulse()
    local pulseKey = ADDON_NAME .. "_CursorPulse"
    local endTime = (type(GetGameTimeMilliseconds) == "function" and GetGameTimeMilliseconds() or 0) + 550

    local function ApplyNow()
        if type(SetGameCameraUIMode) == "function" then
            pcall(SetGameCameraUIMode, true)
        end
        if type(SetCursorMode) == "function" and type(CURSOR_MODE_SHOW) == "number" then
            pcall(SetCursorMode, CURSOR_MODE_SHOW)
        end
    end

    ApplyNow()
    zo_callLater(ApplyNow, 80)
    zo_callLater(ApplyNow, 200)
    zo_callLater(ApplyNow, 380)

    EVENT_MANAGER:RegisterForUpdate(pulseKey, 50, function()
        local now = type(GetGameTimeMilliseconds) == "function" and GetGameTimeMilliseconds() or 0
        if now >= endTime then
            EVENT_MANAGER:UnregisterForUpdate(pulseKey)
            ApplyNow()
            return
        end
        ApplyNow()
    end)
end

local function HideGameMenuScene()
    if SCENE_MANAGER and type(SCENE_MANAGER.Hide) == "function" then
        local isShowing = type(SCENE_MANAGER.IsShowing) == "function" and SCENE_MANAGER:IsShowing("gameMenuInGame")
        local currentScene = type(SCENE_MANAGER.GetCurrentScene) == "function" and SCENE_MANAGER:GetCurrentScene()
        local isCurrent = currentScene and type(currentScene.GetName) == "function" and currentScene:GetName() == "gameMenuInGame"
        if isShowing or isCurrent then
            pcall(SCENE_MANAGER.Hide, SCENE_MANAGER, "gameMenuInGame")
        end
    end
end

local function CloseAddonSettings()
    LW.settingsOpen = false
    UpdateSettingsVisual(false)
    HideGameMenuScene()
    ActivateCursorPulse()
end

local function OpenLootWatchPanelFresh()
    local LAM2 = LibAddonMenu2
    if not LAM2 or not LW.panel or type(LAM2.OpenToPanel) ~= "function" then
        d("[LootWatch] Open Settings -> Addons -> LootWatch.")
        return
    end

    LW.settingsOpen = true
    UpdateSettingsVisual(false)

    pcall(LAM2.OpenToPanel, LAM2, LW.panel)
    zo_callLater(function()
        if LAM2 and LW.panel and type(LAM2.OpenToPanel) == "function" then
            pcall(LAM2.OpenToPanel, LAM2, LW.panel)
        end
        if type(LAM2.RefreshAddonPanel) == "function" then
            LAM2:RefreshAddonPanel("LootWatchOptionsPanel")
        elseif CALLBACK_MANAGER and type(CALLBACK_MANAGER.FireCallbacks) == "function" then
            pcall(CALLBACK_MANAGER.FireCallbacks, CALLBACK_MANAGER, "LAM-RefreshPanel", LW.panel)
        end
    end, 60)
end

local function ToggleAddonSettings()
    if IsSettingsPanelOpen() then
        CloseAddonSettings()
        return
    end
    OpenLootWatchPanelFresh()
end

local UpdateHistorySliderThumb

function LW.GetHistoryPinnedCount()
    local count = 0
    for _, entry in ipairs((LW.sv and LW.sv.trashedHistory) or {}) do
        if entry.pinned == true then count = count + 1 end
    end
    return count
end

function LW.TrimHistory(protectedEntry)
    local history = LW.sv.trashedHistory
    local unpinned = 0
    for _, entry in ipairs(history) do
        if entry.pinned ~= true then unpinned = unpinned + 1 end
    end
    for i = #history, 1, -1 do
        if unpinned <= MAX_HISTORY_ITEMS then break end
        if history[i].pinned ~= true and history[i] ~= protectedEntry then
            table.remove(history, i)
            unpinned = unpinned - 1
        end
    end
end

local function GetFilteredHistoryEntries()
    local history = (LW.sv and LW.sv.trashedHistory) or {}
    local mode = LW.historyFilterMode or "all"
    local pinned, unpinned = {}, {}
    for i = 1, #history do
        local entry = history[i]
        local isTrashed = entry and (entry.trashed ~= false) or false
        if mode == "all" or (mode == "trashed" and isTrashed) or (mode == "nontrashed" and not isTrashed) then
            local group = entry.pinned == true and pinned or unpinned
            group[#group + 1] = entry
        end
    end
    local filtered = {}
    if LW.GetHistoryPinnedCount() > 0 then
        filtered[#filtered + 1] = LW.historyPinnedMarker
    end
    if not (LW.sv and LW.sv.historyPinsCollapsed) then
        for _, entry in ipairs(pinned) do filtered[#filtered + 1] = entry end
    end
    local shownPins = not (LW.sv and LW.sv.historyPinsCollapsed) and #pinned or 0
    for _, entry in ipairs(unpinned) do filtered[#filtered + 1] = entry end
    return filtered, shownPins
end

local function CreateHistoryFilterIconControl(namePrefix, parent, notTrashed)
    local control = WINDOW_MANAGER:CreateControl(namePrefix .. "_Texture", parent, CT_TEXTURE)
    control:SetDimensions(18, 18)
    control:SetAnchor(CENTER, parent, CENTER, 0, notTrashed and 0 or 1)
    control:SetTexture(notTrashed and "EsoUI/Art/Miscellaneous/check.dds" or "EsoUI/Art/Buttons/decline_up.dds")
    control:SetMouseEnabled(false)

    return {
        control = control,
        defaultR = notTrashed and 0.35 or 0.95,
        defaultG = notTrashed and 0.95 or 0.35,
        defaultB = notTrashed and 0.45 or 0.35,
    }
end

local function UpdateHistoryFilterButtonVisual(icon, isActive, isHovered)
    if not icon then return end
    local r, g, b
    if isHovered then
        r, g, b = 1.00, 0.90, 0.54
    elseif isActive then
        r, g, b = 0.96, 0.78, 0.28
    else
        r, g, b = icon.defaultR, icon.defaultG, icon.defaultB
    end
    icon.control:SetColor(r, g, b, 1)
end

local function UpdateHistoryFilterButtonsVisual()
    local mode = LW.historyFilterMode or "all"
    UpdateHistoryFilterButtonVisual(
        LW.historyFilterTIcon,
        mode == "trashed",
        LW._historyFilterTHovered == true
    )
    UpdateHistoryFilterButtonVisual(
        LW.historyFilterNTIcon,
        mode == "nontrashed",
        LW._historyFilterNTHovered == true
    )
end

function LW.GetHistoryReasonText(entry)
    local reason = entry and entry.reason
    if type(reason) ~= "table" or type(reason.key) ~= "string"
        or not string.match(reason.key, "^historyReason") or not TRANSLATIONS.en[reason.key]
    then
        return L("historyReasonOld")
    end

    local qualities = {
        [ITEM_FUNCTIONAL_QUALITY_NORMAL] = { "qualityNameWhite", MATTE_WHITE_HEX },
        [ITEM_FUNCTIONAL_QUALITY_MAGIC] = { "qualityNameGreen", MATTE_GREEN_HEX },
        [ITEM_FUNCTIONAL_QUALITY_ARCANE] = { "qualityNameBlue", MATTE_BLUE_HEX },
        [ITEM_FUNCTIONAL_QUALITY_ARTIFACT] = { "qualityNamePurple", MATTE_PURPLE_HEX },
    }
    local quality = qualities[reason.quality]
    local qualityText = quality and (quality[2] .. L(quality[1]) .. "|r")

    if reason.key == "historyReasonGold" or reason.key == "historyReasonDestroyed" then
        if type(reason.value) ~= "number" or type(reason.limit) ~= "number" then
            return L("historyReasonOld")
        end
        if qualityText and type(reason.isGear) == "boolean" then
            local key
            if reason.key == "historyReasonGold" then
                key = reason.isGear and "historyReasonGoldGear" or "historyReasonGoldQuality"
            else
                key = reason.isGear and "historyReasonDestroyedGear" or "historyReasonDestroyedQuality"
            end
            return L(key, qualityText, FormatGold(reason.limit))
        end
        return L(reason.key, FormatGold(reason.limit))
    end

    if reason.key == "historyReasonQuality" or reason.key == "historyReasonGear" then
        if not qualityText then
            return L(reason.key == "historyReasonGear" and "historyReasonUnknownGear" or "historyReasonUnknownQuality")
        end
        return L(reason.key, qualityText)
    end

    return L(reason.key)
end

function LW.SetHistoryItemLabel(label, itemLink)
    local text = type(itemLink) == "string" and itemLink ~= "" and itemLink or L("unknownItem")
    label:SetText(text)

    if type(label.GetStringWidth) ~= "function" or type(GetItemLinkName) ~= "function"
        or type(GetItemLinkDisplayQuality) ~= "function" or type(GetItemQualityColor) ~= "function"
    then
        return
    end
    local width = label:GetWidth()
    if type(width) ~= "number" or width <= 0 then return end

    local okName, name = pcall(GetItemLinkName, itemLink)
    if not okName or type(name) ~= "string" or name == "" then return end
    if type(zo_strformat) == "function" and SI_TOOLTIP_ITEM_NAME then
        name = zo_strformat(SI_TOOLTIP_ITEM_NAME, name)
    end
    local fullWidth = label:GetStringWidth(name)
    if type(fullWidth) ~= "number" or fullWidth <= 0 or fullWidth <= width then return end

    local okQuality, displayQuality = pcall(GetItemLinkDisplayQuality, itemLink)
    if not okQuality or type(displayQuality) ~= "number" then return end
    local color = GetItemQualityColor(displayQuality)
    if not color or type(color.Colorize) ~= "function" then return end

    local starts = {}
    for i = 1, #name do
        local byte = string.byte(name, i)
        if byte < 128 or byte >= 192 then
            starts[#starts + 1] = i
        end
    end
    local low, high, best = 0, #starts - 1, nil
    while low <= high do
        local middle = math.floor((low + high) / 2)
        local prefix = middle > 0 and string.sub(name, 1, (starts[middle + 1] or (#name + 1)) - 1) or ""
        prefix = string.gsub(prefix, "%s+$", "")
        local candidate = prefix ~= "" and (prefix .. " ...") or "..."
        if label:GetStringWidth(candidate) <= width then
            best = candidate
            low = middle + 1
        else
            high = middle - 1
        end
    end
    if best then
        label:SetText(color:Colorize(best))
    end
end

local function LayoutHistoryRows()
    if not LW.historyWin or #LW.historyRows == 0 then return end

    local winW, winH = LW.historyWin:GetDimensions()
    local usableW = math.max(180, winW - 36)
    local fontSize = ClampFontSize(LW.sv and LW.sv.historyFontSize, HISTORY_DEFAULT_FONT_SIZE)
    local rowH = math.max(HISTORY_ROW_HEIGHT, fontSize + 6)
    local pinnedCount = LW.GetHistoryPinnedCount()
    local visibleRows = zo_clamp(math.floor(math.max(0, winH - 40) / rowH), 1, MAX_HISTORY_ITEMS)
    LW.historyVisibleRows = visibleRows
    local rowFont = string.format("EsoUI/Common/Fonts/Univers67.otf|%d|soft-shadow-thick", fontSize)

    if LW.historyPinnedHeader then
        local header = LW.historyPinnedHeader
        header:SetDimensions(usableW, rowH)
        header.hit:SetHeight(rowH)
        header.label:SetFont(rowFont)
        local title = L("historyPinned", pinnedCount)
        header.label:SetText(MATTE_GOLD_HEX .. title .. "|r")
        local collapsed = LW.sv.historyPinsCollapsed == true
        if collapsed then
            header.arrow:SetTextureCoords(0, 0.5, 0, 1)
        else
            header.arrow:SetTextureCoords(0.5, 1, 0, 1)
        end
    end

    for i = 1, MAX_HISTORY_ITEMS do
        local row = LW.historyRows[i]
        if row then
            row:SetDimensions(usableW, rowH)
            row:ClearAnchors()
            row:SetAnchor(TOPLEFT, LW.historyWin, TOPLEFT, 10, 28 + (i - 1) * rowH)
            row.indexLabel:SetFont(rowFont)
            row.itemLabel:SetFont(rowFont)
            row.goldLabel:SetFont(rowFont)
            if not LW.sv.historyInfoEnabled and row._infoHovered then
                row._infoHovered = false
                ZO_Tooltips_HideTextTooltip()
            end
            row.infoHit:SetHidden(not LW.sv.historyInfoEnabled)
            row.itemLabel:ClearAnchors()
            row.itemLabel:SetAnchor(LEFT, row.indexLabel, RIGHT, 4, 0)
            row.itemLabel:SetAnchor(RIGHT, LW.sv.historyInfoEnabled and row.infoHit or row.goldLabel, LEFT, -8, 0)
            row.strikeLine:ClearAnchors()
            row.strikeLine:SetAnchor(LEFT, row.itemLabel, LEFT, 0, 0)
            row.strikeLine:SetAnchor(RIGHT, LW.sv.historyInfoEnabled and row.infoHit or row.goldLabel,
                LW.sv.historyInfoEnabled and LEFT or RIGHT, LW.sv.historyInfoEnabled and -2 or 0, 0)
            row:SetHidden(i > visibleRows)
        end
    end

    if LW.historySliderTrack then
        LW.historySliderTrack:SetDimensions(8, math.max(40, rowH * visibleRows - 6))
        LW.historySliderTrack:ClearAnchors()
        LW.historySliderTrack:SetAnchor(TOPRIGHT, LW.historyWin, TOPRIGHT, -11, 31)
        UpdateHistorySliderThumb()
    end
    if LW.historySliderHit then
        LW.historySliderHit:SetDimensions(22, math.max(40, rowH * visibleRows - 6))
        LW.historySliderHit:ClearAnchors()
        LW.historySliderHit:SetAnchor(TOPRIGHT, LW.historyWin, TOPRIGHT, -2, 31)
    end
end

local function RefreshHistoryPopup()
    if not LW.historyWin or not LW.sv then return end

    local shouldShow = (LW.sv.showHud ~= false) and LW.historyOpen and not LW._menuHidden
    SetOverlayVisibility(LW.historyWin, shouldShow)
    if not shouldShow then
        for _, row in ipairs(LW.historyRows) do
            if row._infoHovered then
                row._infoHovered = false
                ZO_Tooltips_HideTextTooltip()
            end
        end
        return
    end

    UpdateHistoryFilterButtonsVisual()
    LayoutHistoryRows()

    local history, shownPins = GetFilteredHistoryEntries()
    local total = #history
    local visibleRows = LW.historyVisibleRows or VISIBLE_HISTORY_ROWS
    local maxOffset = math.max(0, total - visibleRows)

    if LW.historyScrollOffset > maxOffset then
        LW.historyScrollOffset = maxOffset
    elseif LW.historyScrollOffset < 0 then
        LW.historyScrollOffset = 0
    end

    if LW.historySliderTrack and LW.historySliderThumb then
        local hasOverflow = maxOffset > 0
        LW.historySliderTrack:SetHidden(not hasOverflow)
        LW.historySliderThumb:SetHidden(not hasOverflow)
        if LW.historySliderHit then
            LW.historySliderHit:SetHidden(not hasOverflow)
        end
        if not hasOverflow then
            LW.historyScrollOffset = 0
        end
        UpdateHistorySliderThumb(maxOffset)
    end

    local hasPinnedHeader = LW.GetHistoryPinnedCount() > 0
    if LW.historyPinnedHeader then
        LW.historyPinnedHeader:SetHidden(not hasPinnedHeader or LW.historyScrollOffset > 0)
    end

    for i = 1, MAX_HISTORY_ITEMS do
        local row = LW.historyRows[i]
        if row then
            local entryIndex = i + LW.historyScrollOffset
            local entry = i <= visibleRows and history[entryIndex] or nil
            if entry and entry ~= LW.historyPinnedMarker then
                row.entry = entry
                if entry.pinned == true then
                    row.indexLabel:SetText("|t16:16:/LootWatch/Icons/pin.dds|t")
                else
                    row.indexLabel:SetText(string.format("|c888888%d.|r", entryIndex - shownPins - (hasPinnedHeader and 1 or 0)))
                end
                row.goldLabel:SetText(string.format("|cFFD700%s|r", FormatGold(entry.gold or 0)))
                LW.SetHistoryItemLabel(row.itemLabel, entry.link)
                if row.strikeLine then
                    local isTrashed = entry.trashed ~= false
                    row.strikeLine:SetHidden(not isTrashed)
                    row.goldStrikeLine:SetHidden(not isTrashed or not LW.sv.historyInfoEnabled)
                end
                if row._infoHovered and LW.sv.historyInfoEnabled then
                    ZO_Tooltips_ShowTextTooltip(row.infoHit, TOP, LW.GetHistoryReasonText(entry))
                end
                row:SetHidden(false)
            else
                row.entry = nil
                if row.strikeLine then
                    row.strikeLine:SetHidden(true)
                    row.goldStrikeLine:SetHidden(true)
                end
                if row._infoHovered then
                    row._infoHovered = false
                    ZO_Tooltips_HideTextTooltip()
                end
                row:SetHidden(true)
            end
        end
    end
end

function LW.ToggleHistoryPin(entry)
    if not LW.sv or not entry then return end
    local history = LW.sv.trashedHistory
    local index
    for i, current in ipairs(history) do
        if current == entry then index = i; break end
    end
    if not index then return end

    local before = GetFilteredHistoryEntries()
    local anchor, anchorRow
    for rowIndex = 1, (LW.historyVisibleRows or VISIBLE_HISTORY_ROWS) do
        local candidate = before[LW.historyScrollOffset + rowIndex]
        if candidate and candidate ~= entry and candidate ~= LW.historyPinnedMarker then
            anchor, anchorRow = candidate, rowIndex
            break
        end
    end

    if entry.pinned == true then
        entry.pinned = nil
        LW.TrimHistory(entry)
    else
        if LW.GetHistoryPinnedCount() >= 10 then
            d("|cF5C542[LootWatch]|r " .. L("historyPinLimit"))
            return
        end
        entry.pinned = true
    end
    if anchor and LW.historyScrollOffset > 0 then
        local after = GetFilteredHistoryEntries()
        for i, candidate in ipairs(after) do
            if candidate == anchor then
                LW.historyScrollOffset = math.max(0, i - anchorRow)
                break
            end
        end
    end
    RefreshHistoryPopup()
end

local function SetHistoryOpenState(open)
    LW.historyOpen = open and true or false
    if LW.sv then
        LW.sv.historyOpen = LW.historyOpen
    end
    UpdateScrollVisual(false)
    RefreshHistoryPopup()
end

local function ToggleHistoryPopup()
    SetHistoryOpenState(not LW.historyOpen)
end

UpdateHistorySliderThumb = function(maxOffset)
    if not LW.historySliderTrack or not LW.historySliderThumb then return end

    local trackWidth, trackHeight = LW.historySliderTrack:GetDimensions()
    local total = #GetFilteredHistoryEntries()
    local visibleRows = LW.historyVisibleRows or VISIBLE_HISTORY_ROWS
    maxOffset = maxOffset or math.max(0, total - visibleRows)

    local thumbHeight = trackHeight
    if total > 0 then
        thumbHeight = math.min(trackHeight, math.max(24, math.floor(trackHeight * visibleRows / total + 0.5)))
    end
    LW.historySliderThumb:SetDimensions(trackWidth, thumbHeight)

    local travel = math.max(0, trackHeight - thumbHeight)
    local progress = maxOffset > 0 and zo_clamp(LW.historyScrollOffset / maxOffset, 0, 1) or 0
    LW.historySliderThumb:ClearAnchors()
    LW.historySliderThumb:SetAnchor(TOPLEFT, LW.historySliderTrack, TOPLEFT, 0, travel * progress)
end

local function RecordHistoryItem(itemLink, sellValue, isTrashed, reason)
    if not LW.sv then return end
    LW.sv.trashedHistory = LW.sv.trashedHistory or {}

    local adjustedValue = math.floor((sellValue or 0) + 0.5)

    table.insert(LW.sv.trashedHistory, 1, {
        link = itemLink or "Unknown Item",
        gold = adjustedValue,
        trashed = isTrashed and true or false,
        time = GetTimeString and GetTimeString() or "",
        reason = reason,
    })

    LW.TrimHistory()

    LW.historyScrollOffset = 0
    RefreshHistoryPopup()
end

local function RecordTrashedItem(itemLink, sellValue, reason)
    RecordHistoryItem(itemLink, sellValue, true, reason)
end

local function ShowItemNativeTooltip(control, link)
    if not link or link == "" then return end
    if type(InitializeTooltip) == "function" and ItemTooltip then
        InitializeTooltip(ItemTooltip, control, RIGHT, -8, 0, LEFT)
        ItemTooltip:SetLink(link)
    elseif type(ZO_Tooltips_ShowTextTooltip) == "function" then
        ZO_Tooltips_ShowTextTooltip(control, RIGHT, link)
    end
end

local function HideItemNativeTooltip()
    if type(ClearTooltip) == "function" and ItemTooltip then
        ClearTooltip(ItemTooltip)
    end
    if type(ZO_Tooltips_HideTextTooltip) == "function" then
        ZO_Tooltips_HideTextTooltip()
    end
end

local function CreateHistoryPopup()
    local wm = WINDOW_MANAGER

    local win = wm:CreateTopLevelWindow("LootWatch_HistoryPopup")
    win:SetClampedToScreen(true)
    win:SetMouseEnabled(true)
    win:SetMovable(false)
    win:SetHidden(not LW.historyOpen)

    LW.sv.historyWin = LW.sv.historyWin or {}
    local centerDefaultPosition = LW.sv.historyWin.x == 415 and LW.sv.historyWin.y == 180
    ApplyWindowState(win, LW.sv.historyWin, 415, 180, 335, 192, 250, 180, 650, 480)

    local function SaveHist()
        SaveWindowState(win, LW.sv.historyWin, 250, 180, 650, 480)
        LayoutHistoryRows()
    end
    if centerDefaultPosition then
        local screenW, screenH = GetScreenDimensions()
        local width, height = win:GetDimensions()
        local x = math.floor(math.max(0, (screenW - width) / 2))
        local y = math.floor(math.max(0, (screenH - height) / 2))
        if LW.historyOpen and LW.hudControl then
            y = math.max(y, LW.hudControl:GetTop() + LW.hudControl:GetHeight() + 16)
        end
        win:ClearAnchors()
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, math.min(y, math.max(0, screenH - height)))
        SaveHist()
    end

    win:SetHandler("OnMouseWheel", function(_, delta)
        if not LW.historyOpen then return end
        local total = #GetFilteredHistoryEntries()
        local maxOffset = math.max(0, total - (LW.historyVisibleRows or VISIBLE_HISTORY_ROWS))
        if maxOffset <= 0 then return end

        local nextOffset = LW.historyScrollOffset - delta
        LW.historyScrollOffset = zo_clamp(nextOffset, 0, maxOffset)
        RefreshHistoryPopup()
    end)

    local bg = wm:CreateControl("LootWatch_History_BG", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetCenterColor(0.05, 0.05, 0.07, 0.92)
    bg:SetEdgeColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, THEME_BORDER_A)
    bg:SetEdgeTexture("", 1, 1, 0)

    local header = wm:CreateControl("LootWatch_History_Header", win, CT_LABEL)
    header:SetFont("ZoFontGameBold")
    header:SetAnchor(TOPLEFT, win, TOPLEFT, 10, HUD_TOP_MARGIN)
    header:SetMouseEnabled(true)
    header:SetText(MATTE_GOLD_HEX .. L("historyTitle") .. "|r")
    header:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and not LW.sv.historyLocked then
            BeginTitleDrag(
                win,
                function() return LW.sv and LW.sv.historyLocked end,
                SaveHist,
                ADDON_NAME .. "_HistDragLoop",
                "_histDrag"
            )
        end
    end)
    header:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and LW._histDrag then
            local didMove = LW._histDrag.moved
            StopDragLoop(ADDON_NAME .. "_HistDragLoop", "_histDrag")
            if didMove and not LW.sv.historyLocked then
                SaveHist()
            end
        end
    end)

    local histLock = CreateLockIconControl(
        "LootWatch_HistoryLock",
        win,
        function() return LW.sv and LW.sv.historyLocked end,
        function() SetHistoryLocked(not LW.sv.historyLocked) end
    )
    histLock.btn:SetAnchor(LEFT, header, RIGHT, ICON_GAP + 3, HIST_LOCK_OFFSET_Y)

    local filterTBtn = wm:CreateControl("LootWatch_History_FilterTBtn", win, CT_CONTROL)
    filterTBtn:SetDimensions(16, 18)
    filterTBtn:SetAnchor(BOTTOMLEFT, histLock.btn, BOTTOMRIGHT, 3, 0)
    filterTBtn:SetMouseEnabled(false)

    local filterTIcon = CreateHistoryFilterIconControl("LootWatch_History_FilterTIcon", filterTBtn, false)

    local filterTHit = wm:CreateControl("LootWatch_History_FilterTBtn_Hit", filterTBtn, CT_BUTTON)
    filterTHit:SetAnchorFill(filterTBtn)
    filterTHit:SetMouseEnabled(true)
    if SOUNDS and SOUNDS.DEFAULT_CLICK then
        filterTHit:SetClickSound(SOUNDS.DEFAULT_CLICK)
    end

    filterTHit:SetHandler("OnMouseEnter", function()
        LW._historyFilterTHovered = true
        UpdateHistoryFilterButtonsVisual()
        ZO_Tooltips_ShowTextTooltip(filterTBtn, TOP, L("showOnlyTrashed"))
    end)
    filterTHit:SetHandler("OnMouseExit", function()
        LW._historyFilterTHovered = false
        UpdateHistoryFilterButtonsVisual()
        ZO_Tooltips_HideTextTooltip()
    end)
    filterTHit:SetHandler("OnClicked", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            LW.historyFilterMode = (LW.historyFilterMode == "trashed") and "all" or "trashed"
            LW.historyScrollOffset = 0
            RefreshHistoryPopup()
        end
    end)

    local filterNTBtn = wm:CreateControl("LootWatch_History_FilterNTBtn", win, CT_CONTROL)
    filterNTBtn:SetDimensions(16, 18)
    filterNTBtn:SetAnchor(BOTTOMLEFT, filterTBtn, BOTTOMRIGHT, 5, 0)
    filterNTBtn:SetMouseEnabled(false)

    local filterNTIcon = CreateHistoryFilterIconControl("LootWatch_History_FilterNTIcon", filterNTBtn, true)

    local filterNTHit = wm:CreateControl("LootWatch_History_FilterNTBtn_Hit", filterNTBtn, CT_BUTTON)
    filterNTHit:SetAnchorFill(filterNTBtn)
    filterNTHit:SetMouseEnabled(true)
    if SOUNDS and SOUNDS.DEFAULT_CLICK then
        filterNTHit:SetClickSound(SOUNDS.DEFAULT_CLICK)
    end

    filterNTHit:SetHandler("OnMouseEnter", function()
        LW._historyFilterNTHovered = true
        UpdateHistoryFilterButtonsVisual()
        ZO_Tooltips_ShowTextTooltip(filterNTBtn, TOP, L("showOnlyNonTrashed"))
    end)
    filterNTHit:SetHandler("OnMouseExit", function()
        LW._historyFilterNTHovered = false
        UpdateHistoryFilterButtonsVisual()
        ZO_Tooltips_HideTextTooltip()
    end)
    filterNTHit:SetHandler("OnClicked", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            LW.historyFilterMode = (LW.historyFilterMode == "nontrashed") and "all" or "nontrashed"
            LW.historyScrollOffset = 0
            RefreshHistoryPopup()
        end
    end)

    local closeBtn = wm:CreateControl("LootWatch_History_Close", win, CT_LABEL)
    closeBtn:SetFont("ZoFontGameBold")
    closeBtn:SetAnchor(TOPRIGHT, win, TOPRIGHT, -10, HUD_TOP_MARGIN)
    closeBtn:SetMouseEnabled(true)
    closeBtn:SetText("|cBBBBBBx|r")
    closeBtn:SetHandler("OnMouseEnter", function(control)
        control:SetText("|cFF6666x|r")
        ZO_Tooltips_ShowTextTooltip(control, TOP, L("closeHistory"))
    end)
    closeBtn:SetHandler("OnMouseExit", function(control)
        control:SetText("|cBBBBBBx|r")
        ZO_Tooltips_HideTextTooltip()
    end)
    closeBtn:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
            ZO_Tooltips_HideTextTooltip()
            ToggleHistoryPopup()
        end
    end)

    local pinnedHeader = wm:CreateControl("LootWatch_History_PinnedHeader", win, CT_CONTROL)
    pinnedHeader:SetDimensions(292, HISTORY_ROW_HEIGHT)
    pinnedHeader:SetAnchor(TOPLEFT, win, TOPLEFT, 10, 28)
    pinnedHeader:SetMouseEnabled(false)
    pinnedHeader:SetHidden(true)

    pinnedHeader.label = wm:CreateControl("LootWatch_History_PinnedLabel", pinnedHeader, CT_LABEL)
    pinnedHeader.label:SetAnchor(LEFT, pinnedHeader, LEFT, 17, 0)
    pinnedHeader.label:SetMouseEnabled(false)
    pinnedHeader.arrow = wm:CreateControl("LootWatch_History_PinnedArrow", pinnedHeader, CT_TEXTURE)
    pinnedHeader.arrow:SetTexture("/LootWatch/Icons/pinned-arrows.dds")
    pinnedHeader.arrow:SetDimensions(14, 14)
    pinnedHeader.arrow:SetAnchor(CENTER, pinnedHeader, LEFT, 7, 0)
    pinnedHeader.arrow:SetColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, 1)
    pinnedHeader.arrow:SetMouseEnabled(false)
    pinnedHeader.hit = wm:CreateControl("LootWatch_History_PinnedHit", pinnedHeader, CT_BUTTON)
    pinnedHeader.hit:SetAnchor(LEFT, pinnedHeader, LEFT, 0, 0)
    pinnedHeader.hit:SetAnchor(RIGHT, pinnedHeader.label, RIGHT, 0, 0)
    pinnedHeader.hit:SetHeight(HISTORY_ROW_HEIGHT)
    pinnedHeader.hit:SetMouseEnabled(true)
    pinnedHeader.hit:SetHandler("OnClicked", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            LW.sv.historyPinsCollapsed = not LW.sv.historyPinsCollapsed
            LW.historyScrollOffset = 0
            RefreshHistoryPopup()
        end
    end)
    LW.historyPinnedHeader = pinnedHeader

    for i = 1, MAX_HISTORY_ITEMS do
        local row = wm:CreateControl("LootWatch_History_Row" .. i, win, CT_CONTROL)
        row:SetDimensions(292, HISTORY_ROW_HEIGHT)
        row:SetAnchor(TOPLEFT, win, TOPLEFT, 10, 28 + (i - 1) * HISTORY_ROW_HEIGHT)
        row:SetMouseEnabled(true)
        row:SetHidden(true)

        local rowBg = wm:CreateControl("LootWatch_History_RowBG" .. i, row, CT_TEXTURE)
        rowBg:SetAnchorFill(row)
        rowBg:SetTexture("")
        rowBg:SetColor(1, 1, 1, 0.0)

        local indexLabel = wm:CreateControl("LootWatch_History_Idx" .. i, row, CT_LABEL)
        indexLabel:SetFont("ZoFontGameSmall")
        indexLabel:SetAnchor(LEFT, row, LEFT, 2, 0)

        local goldLabel = wm:CreateControl("LootWatch_History_Gold" .. i, row, CT_LABEL)
        goldLabel:SetFont("ZoFontGameSmall")
        goldLabel:SetAnchor(RIGHT, row, RIGHT, -4, 0)

        local infoHit = wm:CreateControl("LootWatch_History_Info" .. i, row, CT_CONTROL)
        infoHit:SetDimensions(16, 18)
        infoHit:SetAnchor(RIGHT, goldLabel, LEFT, -2, 0)
        infoHit:SetMouseEnabled(true)
        infoHit:SetHidden(true)

        local infoLabel = wm:CreateControl("LootWatch_History_InfoLabel" .. i, infoHit, CT_LABEL)
        infoLabel:SetFont("ZoFontGameBold")
        infoLabel:SetAnchor(CENTER, infoHit, CENTER, 0, 0)
        infoLabel:SetText("|cBBBBBBi|r")
        infoLabel:SetMouseEnabled(false)

        local itemLabel = wm:CreateControl("LootWatch_History_Item" .. i, row, CT_LABEL)
        itemLabel:SetFont("ZoFontGameSmall")
        itemLabel:SetAnchor(LEFT, indexLabel, RIGHT, 4, 0)
        itemLabel:SetAnchor(RIGHT, goldLabel, LEFT, -8, 0)
        itemLabel:SetMaxLineCount(1)
        itemLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

        local strikeLine = wm:CreateControl("LootWatch_History_Strike" .. i, row, CT_TEXTURE)
        strikeLine:SetTexture("")
        strikeLine:SetHeight(2)
        strikeLine:SetAnchor(LEFT, itemLabel, LEFT, 0, 0)
        strikeLine:SetAnchor(RIGHT, goldLabel, RIGHT, 0, 0)
        strikeLine:SetColor(0.85, 0.29, 0.29, 0.90)
        if type(strikeLine.SetDrawLayer) == "function" and type(DL_OVERLAY) == "number" then
            strikeLine:SetDrawLayer(DL_OVERLAY)
        end
        strikeLine:SetDrawLevel(5)
        strikeLine:SetMouseEnabled(false)
        strikeLine:SetHidden(true)

        local goldStrikeLine = wm:CreateControl("LootWatch_History_GoldStrike" .. i, row, CT_TEXTURE)
        goldStrikeLine:SetTexture("")
        goldStrikeLine:SetHeight(2)
        goldStrikeLine:SetAnchor(LEFT, goldLabel, LEFT, 0, 0)
        goldStrikeLine:SetAnchor(RIGHT, goldLabel, RIGHT, 0, 0)
        goldStrikeLine:SetColor(0.85, 0.29, 0.29, 0.90)
        if type(goldStrikeLine.SetDrawLayer) == "function" and type(DL_OVERLAY) == "number" then
            goldStrikeLine:SetDrawLayer(DL_OVERLAY)
        end
        goldStrikeLine:SetDrawLevel(5)
        goldStrikeLine:SetMouseEnabled(false)
        goldStrikeLine:SetHidden(true)

        row.indexLabel = indexLabel
        row.itemLabel = itemLabel
        row.goldLabel = goldLabel
        row.strikeLine = strikeLine
        row.goldStrikeLine = goldStrikeLine
        row.infoHit = infoHit

        infoHit:SetHandler("OnMouseEnter", function(control)
            row._infoHovered = true
            rowBg:SetColor(1.0, 0.85, 0.35, 0.14)
            infoLabel:SetText("|cFFE68Ai|r")
            HideItemNativeTooltip()
            if row.entry then
                ZO_Tooltips_ShowTextTooltip(control, TOP, LW.GetHistoryReasonText(row.entry))
            end
        end)

        infoHit:SetHandler("OnMouseExit", function()
            row._infoHovered = false
            infoLabel:SetText("|cBBBBBBi|r")
            ZO_Tooltips_HideTextTooltip()
            if row.entry and type(MouseIsOver) == "function" and MouseIsOver(row) then
                ShowItemNativeTooltip(row, row.entry.link)
            end
        end)

        local function ShowRowPinMenu(_, button, upInside)
            if button ~= MOUSE_BUTTON_INDEX_RIGHT or not upInside or not row.entry then return end
            local entry = row.entry
            row._infoHovered = false
            infoLabel:SetText("|cBBBBBBi|r")
            rowBg:SetColor(1, 1, 1, 0)
            HideItemNativeTooltip()
            ZO_Tooltips_HideTextTooltip()
            ClearMenu()
            AddMenuItem(L(entry.pinned == true and "historyUnpin" or "historyPin"), function()
                LW.ToggleHistoryPin(entry)
            end)
            ShowMenu(row)
        end
        infoHit:SetHandler("OnMouseUp", ShowRowPinMenu)
        row:SetHandler("OnMouseUp", ShowRowPinMenu)

        row:SetHandler("OnMouseEnter", function(control)
            rowBg:SetColor(1.0, 0.85, 0.35, 0.14)
            if not row._infoHovered and control.entry and control.entry.link and control.entry.link ~= "" then
                ShowItemNativeTooltip(control, control.entry.link)
            end
        end)

        row:SetHandler("OnMouseExit", function()
            rowBg:SetColor(1, 1, 1, 0.0)
            if not row._infoHovered then
                HideItemNativeTooltip()
            end
        end)

        LW.historyRows[i] = row
    end

    local sliderTrack = wm:CreateControl("LootWatch_History_SliderTrack", win, CT_BACKDROP)
    sliderTrack:SetDimensions(8, VISIBLE_HISTORY_ROWS * HISTORY_ROW_HEIGHT - 6)
    sliderTrack:SetAnchor(TOPRIGHT, win, TOPRIGHT, -11, 31)
    sliderTrack:SetCenterColor(0.025, 0.025, 0.03, 0.95)
    sliderTrack:SetEdgeColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, 0.52)
    sliderTrack:SetEdgeTexture("", 1, 1, 0)
    sliderTrack:SetMouseEnabled(false)
    sliderTrack:SetHidden(true)

    local sliderThumb = wm:CreateControl("LootWatch_History_SliderThumb", win, CT_BACKDROP)
    sliderThumb:SetDimensions(8, 24)
    sliderThumb:SetAnchor(TOPLEFT, sliderTrack, TOPLEFT, 0, 0)
    sliderThumb:SetCenterColor(0.72, 0.55, 0.18, 0.96)
    sliderThumb:SetEdgeColor(0.95, 0.78, 0.34, 0.95)
    sliderThumb:SetEdgeTexture("", 1, 1, 0)
    sliderThumb:SetMouseEnabled(false)
    sliderThumb:SetHidden(true)

    local sliderHit = wm:CreateControl("LootWatch_History_SliderHit", win, CT_BUTTON)
    sliderHit:SetDimensions(22, VISIBLE_HISTORY_ROWS * HISTORY_ROW_HEIGHT - 6)
    sliderHit:SetAnchor(TOPRIGHT, win, TOPRIGHT, -2, 31)
    sliderHit:SetMouseEnabled(true)
    sliderHit:SetHidden(true)

    local isDraggingSlider = false
    local sliderDragOffset = 0
    local sliderUpdateName = ADDON_NAME .. "_HistoryScrollDrag"
    win:SetHandler("OnHide", function()
        isDraggingSlider = false
        EVENT_MANAGER:UnregisterForUpdate(sliderUpdateName)
    end)
    local function UpdateSliderDrag()
        if not isDraggingSlider then
            EVENT_MANAGER:UnregisterForUpdate(sliderUpdateName)
            return
        end
        if type(IsMouseButtonDown) == "function" and not IsMouseButtonDown(MOUSE_BUTTON_INDEX_LEFT) then
            isDraggingSlider = false
            EVENT_MANAGER:UnregisterForUpdate(sliderUpdateName)
            return
        end
        local _, mouseY = ReadMousePos()
        if type(mouseY) ~= "number" then return end
        local trackTop = sliderTrack:GetTop()
        local _, trackHeight = sliderTrack:GetDimensions()
        local _, thumbHeight = sliderThumb:GetDimensions()
        local visibleRows = LW.historyVisibleRows or VISIBLE_HISTORY_ROWS
        local maxOffset = math.max(0, #GetFilteredHistoryEntries() - visibleRows)
        local travel = math.max(0, trackHeight - thumbHeight)
        if maxOffset <= 0 or travel <= 0 then return end
        local thumbTop = zo_clamp(mouseY - trackTop - sliderDragOffset, 0, travel)
        local nextOffset = zo_clamp(math.floor((thumbTop / travel) * maxOffset + 0.5), 0, maxOffset)
        if nextOffset ~= LW.historyScrollOffset then
            LW.historyScrollOffset = nextOffset
            RefreshHistoryPopup()
        end
    end
    local function BeginSliderDrag()
        local visibleRows = LW.historyVisibleRows or VISIBLE_HISTORY_ROWS
        local maxOffset = math.max(0, #GetFilteredHistoryEntries() - visibleRows)
        if maxOffset <= 0 then return end
        local _, mouseY = ReadMousePos()
        if type(mouseY) ~= "number" then return end
        local trackTop = sliderTrack:GetTop()
        local _, trackHeight = sliderTrack:GetDimensions()
        local _, thumbHeight = sliderThumb:GetDimensions()
        local travel = math.max(0, trackHeight - thumbHeight)
        if travel <= 0 then return end
        local cursorY = mouseY - trackTop
        local thumbTop = travel * LW.historyScrollOffset / maxOffset
        if cursorY >= thumbTop and cursorY <= thumbTop + thumbHeight then
            sliderDragOffset = cursorY - thumbTop
        else
            sliderDragOffset = thumbHeight / 2
        end
        isDraggingSlider = true
        EVENT_MANAGER:RegisterForUpdate(sliderUpdateName, 15, UpdateSliderDrag)
        UpdateSliderDrag()
    end
    sliderHit:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            BeginSliderDrag()
        end
    end)
    sliderHit:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            isDraggingSlider = false
            EVENT_MANAGER:UnregisterForUpdate(sliderUpdateName)
        end
    end)

    LW.historyWin = win
    LW.historyBg = bg
    LW.historyHeader = header
    LW.historyCloseButton = closeBtn
    LW.historyLock = histLock
    LW.historyFilterTBtn = filterTBtn
    LW.historyFilterTHit = filterTHit
    LW.historyFilterTIcon = filterTIcon
    LW.historyFilterNTBtn = filterNTBtn
    LW.historyFilterNTHit = filterNTHit
    LW.historyFilterNTIcon = filterNTIcon
    LW.historySliderHit = sliderHit
    LW.historySliderTrack = sliderTrack
    LW.historySliderThumb = sliderThumb
    LW.historyResizeHandles = CreateWindowResizeHandles(
        win,
        function() return LW.sv and LW.sv.historyLocked end,
        250,
        180,
        650,
        480,
        function() LayoutHistoryRows(); RefreshHistoryPopup() end,
        SaveHist,
        ADDON_NAME .. "_HistResizeLoop",
        "_histResize"
    )
    SetResizeHandlesLocked(LW.historyResizeHandles, LW.sv.historyLocked)
    UpdateHistoryFilterButtonsVisual()
    LayoutHistoryRows()
    RefreshHistoryPopup()
end

local ShowLootNotificationPreview
local HideLootNotificationPreview
local ScheduleLootNotificationPreviewTimer

local function UpdateNotificationSettingsDisplay()
    if not LW.sv then return end

    for _, category in ipairs(NOTIFICATION_CATEGORIES) do
        local button = LW.notificationCategoryButtons[category.key]
        if button then
            local option = GetNotificationQualityOption(LW.sv.notificationMinQuality[category.key])
            button.label:SetText(option.color .. L(option.nameKey) .. "|r")
            button.bg:SetCenterColor(0.05, 0.05, 0.07, 0.96)
            button.bg:SetEdgeColor(
                option.value < 0 and 0.46 or THEME_BORDER_R,
                option.value < 0 and 0.43 or THEME_BORDER_G,
                option.value < 0 and 0.34 or THEME_BORDER_B,
                option.value < 0 and 0.70 or 0.82
            )
        end
    end

    if not LW.notificationSettingsWin then return end

    LW.notificationSettingsWin:SetDimensions(400, NOTIFICATION_SETTINGS_HEIGHT)
end

local function CloseNotificationSettingsPopup()
    if LW.notificationSettingsWin then
        LW.notificationSettingsWin:SetHidden(true)
    end
    if type(ZO_Tooltips_HideTextTooltip) == "function" then
        ZO_Tooltips_HideTextTooltip()
    end
end

local function ToggleNotificationSettingsPopup()
    if not LW.notificationSettingsWin then return end

    local shouldOpen = LW.notificationSettingsWin:IsHidden()
    LW.notificationSettingsWin:SetHidden(not shouldOpen)
    if shouldOpen then
        UpdateNotificationSettingsDisplay()
        if LW.notificationFontSlider then
            LW.notificationFontSlider:SetValue(LW.sv.notificationFontSize)
        end
        if LW.notificationDurationSlider then
            LW.notificationDurationSlider:SetValue(LW.sv.notificationDuration)
        end
    end
end

local function CreateNotificationSettingsPopup()
    local wm = WINDOW_MANAGER
    local win = wm:CreateTopLevelWindow("LootWatch_NotificationSettings")
    win:SetClampedToScreen(true)
    win:SetDimensions(400, NOTIFICATION_SETTINGS_HEIGHT)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    local screenW = GetScreenDimensions()
    local defaultX = math.max(0, math.floor((screenW - 400) / 2))
    LW.sv.notificationSettingsWin = LW.sv.notificationSettingsWin or {}
    ApplyWindowState(
        win,
        LW.sv.notificationSettingsWin,
        defaultX,
        40,
        400,
        NOTIFICATION_SETTINGS_HEIGHT,
        400,
        NOTIFICATION_SETTINGS_HEIGHT,
        400,
        NOTIFICATION_SETTINGS_HEIGHT
    )
    win:SetHidden(true)
    if type(DT_HIGH) == "number" and type(win.SetDrawTier) == "function" then
        win:SetDrawTier(DT_HIGH)
    end

    local bg = wm:CreateControl("LootWatch_NotificationSettings_BG", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetCenterColor(0.05, 0.05, 0.07, 0.97)
    bg:SetEdgeColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, THEME_BORDER_A)
    bg:SetEdgeTexture("", 1, 1, 0)

    local header = wm:CreateControl("LootWatch_NotificationSettings_Header", win, CT_LABEL)
    header:SetFont("ZoFontGameBold")
    header:SetAnchor(TOPLEFT, win, TOPLEFT, 14, 9)
    header:SetText(MATTE_GOLD_HEX .. L("lootNotifications") .. "|r")
    header:SetMouseEnabled(true)
    local function SaveNotificationSettingsWindow()
        SaveWindowState(
            win,
            LW.sv.notificationSettingsWin,
            400,
            NOTIFICATION_SETTINGS_HEIGHT,
            400,
            NOTIFICATION_SETTINGS_HEIGHT
        )
    end
    header:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            BeginTitleDrag(
                win,
                nil,
                SaveNotificationSettingsWindow,
                ADDON_NAME .. "_NotificationSettingsDragLoop",
                "_notificationSettingsDrag"
            )
        end
    end)
    header:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and LW._notificationSettingsDrag then
            local didMove = LW._notificationSettingsDrag.moved
            StopDragLoop(ADDON_NAME .. "_NotificationSettingsDragLoop", "_notificationSettingsDrag")
            if didMove then
                SaveNotificationSettingsWindow()
            end
        end
    end)

    local closeBtn = wm:CreateControl("LootWatch_NotificationSettings_Close", win, CT_LABEL)
    closeBtn:SetFont("ZoFontGameBold")
    closeBtn:SetAnchor(TOPRIGHT, win, TOPRIGHT, -12, 8)
    closeBtn:SetMouseEnabled(true)
    closeBtn:SetText("|cBBBBBBx|r")
    closeBtn:SetHandler("OnMouseEnter", function(control)
        control:SetText("|cFF6666x|r")
        ZO_Tooltips_ShowTextTooltip(control, TOP, L("closeNotificationSettings"))
    end)
    closeBtn:SetHandler("OnMouseExit", function(control)
        control:SetText("|cBBBBBBx|r")
        ZO_Tooltips_HideTextTooltip()
    end)
    closeBtn:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
            CloseNotificationSettingsPopup()
        end
    end)

    local description = wm:CreateControl("LootWatch_NotificationSettings_Description", win, CT_LABEL)
    description:SetFont("ZoFontGameBold")
    description:SetAnchor(TOPLEFT, win, TOPLEFT, 14, 34)
    description:SetText(L("chooseAlerts"))
    description:SetMouseEnabled(false)

    for index, category in ipairs(NOTIFICATION_CATEGORIES) do
        local y = 74 + (index - 1) * 35
        local label = wm:CreateControl("LootWatch_NotificationSettings_" .. category.key .. "_Label", win, CT_LABEL)
        label:SetFont("ZoFontGameBold")
        label:SetAnchor(LEFT, win, TOPLEFT, 20, y + 14)
        label:SetText(L(category.nameKey))
        label:SetMouseEnabled(false)
        LW.notificationCategoryLabels[category.key] = label

        local button = wm:CreateControl("LootWatch_NotificationSettings_" .. category.key .. "_Button", win, CT_CONTROL)
        button:SetDimensions(112, 24)
        button:SetAnchor(TOPRIGHT, win, TOPRIGHT, -18, y)
        button:SetMouseEnabled(true)

        local buttonBg = wm:CreateControl("LootWatch_NotificationSettings_" .. category.key .. "_ButtonBG", button, CT_BACKDROP)
        buttonBg:SetAnchorFill(button)
        buttonBg:SetCenterColor(0.035, 0.035, 0.04, 0.96)
        buttonBg:SetEdgeColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, 0.68)
        buttonBg:SetEdgeTexture("", 1, 1, 0)
        buttonBg:SetMouseEnabled(false)

        local buttonLabel = wm:CreateControl("LootWatch_NotificationSettings_" .. category.key .. "_ButtonLabel", button, CT_LABEL)
        buttonLabel:SetFont("ZoFontGameBold")
        buttonLabel:SetAnchorFill(button)
        buttonLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        buttonLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        buttonLabel:SetMouseEnabled(false)

        button.label = buttonLabel
        button.bg = buttonBg
        button:SetHandler("OnMouseEnter", function(control)
            buttonBg:SetEdgeColor(1.0, 0.84, 0.36, 1)
            ZO_Tooltips_ShowTextTooltip(
                control,
                TOP,
                L("notificationQualityTip", L(category.nameKey))
            )
        end)
        button:SetHandler("OnMouseExit", function()
            ZO_Tooltips_HideTextTooltip()
            UpdateNotificationSettingsDisplay()
        end)
        button:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
            if not upInside or mouseButton ~= MOUSE_BUTTON_INDEX_LEFT then return end
            local _, currentIndex = GetNotificationQualityOption(LW.sv.notificationMinQuality[category.key])
            local nextOption = NOTIFICATION_QUALITY_OPTIONS[(currentIndex % #NOTIFICATION_QUALITY_OPTIONS) + 1]
            LW.sv.notificationMinQuality[category.key] = nextOption.value
            UpdateNotificationSettingsDisplay()
        end)

        LW.notificationCategoryButtons[category.key] = button
    end

    local function CreateSettingsSlider(key, titleKey, y, minValue, maxValue, suffix, tooltipKey)
        local valueField = key == "font" and "notificationFontSize" or "notificationDuration"
        local titleLabel = wm:CreateControl("LootWatch_NotificationSettings_" .. key .. "_Title", win, CT_LABEL)
        titleLabel:SetFont("ZoFontGameBold")
        titleLabel:SetAnchor(TOPLEFT, win, TOPLEFT, 20, y)
        titleLabel:SetText(L(titleKey))
        titleLabel:SetMouseEnabled(false)

        local valueLabel = wm:CreateControl("LootWatch_NotificationSettings_" .. key .. "_Value", win, CT_LABEL)
        valueLabel:SetFont("ZoFontGameBold")
        valueLabel:SetAnchor(TOPRIGHT, win, TOPRIGHT, -20, y)
        valueLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        valueLabel:SetMouseEnabled(false)

        local track = wm:CreateControl("LootWatch_NotificationSettings_" .. key .. "_Track", win, CT_BACKDROP)
        track:SetDimensions(340, 6)
        track:SetAnchor(TOPLEFT, win, TOPLEFT, 30, y + 28)
        track:SetCenterColor(0.025, 0.025, 0.03, 0.98)
        track:SetEdgeColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, 0.62)
        track:SetEdgeTexture("", 1, 1, 0)
        track:SetMouseEnabled(false)

        local slider = wm:CreateControl("LootWatch_NotificationSettings_" .. key .. "_Slider", win, CT_SLIDER)
        slider:SetDimensions(356, 16)
        slider:SetAnchor(TOPLEFT, win, TOPLEFT, 22, y + 20)
        slider:SetOrientation(ORIENTATION_HORIZONTAL)
        slider:SetMinMax(minValue, maxValue)
        slider:SetValueStep(1)
        slider:SetMouseEnabled(true)
        slider:SetAlpha(0.01)

        local thumb = wm:CreateControl("LootWatch_NotificationSettings_" .. key .. "_Thumb", win, CT_BACKDROP)
        thumb:SetDimensions(10, 18)
        thumb:SetCenterColor(0.72, 0.55, 0.18, 0.98)
        thumb:SetEdgeColor(0.95, 0.78, 0.34, 0.98)
        thumb:SetEdgeTexture("", 1, 1, 0)
        thumb:SetMouseEnabled(false)

        local function UpdateThumb(value)
            local fraction = (value - minValue) / (maxValue - minValue)
            thumb:ClearAnchors()
            thumb:SetAnchor(CENTER, track, LEFT, zo_clamp(fraction, 0, 1) * 340, 0)
            valueLabel:SetText(tostring(value) .. suffix)
        end

        local function SetSliderHovered(hovered)
            if hovered then
                track:SetCenterColor(0.06, 0.05, 0.035, 1)
                track:SetEdgeColor(1.0, 0.84, 0.36, 1)
                thumb:SetCenterColor(0.94, 0.72, 0.24, 1)
                thumb:SetEdgeColor(1.0, 0.90, 0.52, 1)
            else
                track:SetCenterColor(0.025, 0.025, 0.03, 0.98)
                track:SetEdgeColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, 0.62)
                thumb:SetCenterColor(0.72, 0.55, 0.18, 0.98)
                thumb:SetEdgeColor(0.95, 0.78, 0.34, 0.98)
            end
        end

        slider:SetValue(LW.sv[valueField])
        UpdateThumb(LW.sv[valueField])
        slider:SetHandler("OnValueChanged", function(_, value)
            local roundedValue = zo_clamp(math.floor(value + 0.5), minValue, maxValue)
            LW.sv[valueField] = roundedValue
            UpdateThumb(roundedValue)
            if key == "font" then
                UpdateNotificationSettingsDisplay()
            end
        end)
        slider:SetHandler("OnMouseEnter", function(control)
            SetSliderHovered(true)
            ZO_Tooltips_ShowTextTooltip(control, TOP, L(tooltipKey))
        end)
        slider:SetHandler("OnMouseExit", function()
            SetSliderHovered(false)
            ZO_Tooltips_HideTextTooltip()
        end)

        if key == "font" then
            LW.notificationFontSlider = slider
            LW.notificationFontTitleLabel = titleLabel
        else
            LW.notificationDurationSlider = slider
            LW.notificationDurationTitleLabel = titleLabel
            LW.notificationDurationValueLabel = valueLabel
        end
    end

    CreateSettingsSlider(
        "font",
        "notificationFont",
        221,
        HUD_FONT_MIN,
        HUD_FONT_MAX,
        " px",
        "notificationFontTip"
    )
    CreateSettingsSlider(
        "duration",
        "displayTime",
        266,
        5,
        20,
        L("secondsSuffix"),
        "displayTimeTip"
    )

    local previewBtn = wm:CreateControl("LootWatch_NotificationSettings_Preview", win, CT_CONTROL)
    previewBtn:SetDimensions(104, 30)
    previewBtn:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -20, -12)
    previewBtn:SetMouseEnabled(true)
    local previewBg = wm:CreateControl("LootWatch_NotificationSettings_Preview_BG", previewBtn, CT_BACKDROP)
    previewBg:SetAnchorFill(previewBtn)
    previewBg:SetCenterColor(0.035, 0.035, 0.04, 0.98)
    previewBg:SetEdgeColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, THEME_BORDER_A)
    previewBg:SetEdgeTexture("", 1, 1, 0)
    previewBg:SetMouseEnabled(false)
    local previewLabel = wm:CreateControl("LootWatch_NotificationSettings_Preview_Label", previewBtn, CT_LABEL)
    previewLabel:SetFont("ZoFontGameBold")
    previewLabel:SetAnchorFill(previewBtn)
    previewLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    previewLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    previewLabel:SetText(MATTE_GOLD_HEX .. L("preview") .. "|r")
    LW.notificationPreviewLabel = previewLabel
    previewLabel:SetMouseEnabled(false)
    previewBtn:SetHandler("OnMouseEnter", function(control)
        previewBg:SetCenterColor(0.09, 0.075, 0.045, 1)
        ZO_Tooltips_ShowTextTooltip(control, TOP, L("previewTip"))
    end)
    previewBtn:SetHandler("OnMouseExit", function()
        previewBg:SetCenterColor(0.035, 0.035, 0.04, 0.98)
        ZO_Tooltips_HideTextTooltip()
    end)
    previewBtn:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if upInside and mouseButton == MOUSE_BUTTON_INDEX_LEFT then
            CloseNotificationSettingsPopup()
            ShowLootNotificationPreview()
        end
    end)
    LW.notificationPreviewBtn = previewBtn

    LW.notificationSettingsWin = win
    LW.notificationSettingsHeader = header
    LW.notificationSettingsDescription = description
    LW.notificationSettingsCloseButton = closeBtn
    UpdateNotificationSettingsDisplay()
end

local function CreateNotificationFadeSegments(parent, namePrefix)
    local segments = {}
    for index = 1, NOTIFICATION_FADE_SEGMENT_COUNT do
        local segment = WINDOW_MANAGER:CreateControl(namePrefix .. index, parent, CT_BACKDROP)
        segment:SetDimensions(1, 1)
        segment:SetCenterColor(0, 0, 0, 0)
        segment:SetEdgeColor(0, 0, 0, 0)
        segment:SetEdgeTexture("", 1, 1, 0)
        segment:SetMouseEnabled(false)
        segments[index] = segment
    end
    return segments
end

local NOTIFICATION_HIGHLIGHT_TEXTURE = "EsoUI/Art/ActionBar/abilityHighlightAnimation.dds"
local NOTIFICATION_HIGHLIGHT_THICKNESS = 3
local NOTIFICATION_HIGHLIGHT_ALPHA = 0.4
local NOTIFICATION_ICON_HIGHLIGHT_SIZE = 36
local NOTIFICATION_ICON_HIGHLIGHT_ALPHA = 1
local NOTIFICATION_ICON_HIGHLIGHT_OFFSET_X = 0
local NOTIFICATION_ICON_BLUE_QUALITY_HEX = string.match(MATTE_BLUE_HEX, "|c(%x%x%x%x%x%x)")
local NOTIFICATION_ICON_PURPLE_QUALITY_HEX = string.match(MATTE_PURPLE_HEX, "|c(%x%x%x%x%x%x)")

local function CreateNotificationHighlight(parent, namePrefix)
    local highlights = {
        topSegments = {},
        bottomSegments = {},
        edges = {},
        leftBorder = nil,
    }

    for _, edge in ipairs({ "Top", "Bottom" }) do
        local segment = WINDOW_MANAGER:CreateControl(namePrefix .. edge .. "Gradient", parent, CT_STATUSBAR)
        segment:SetMinMax(0, 1)
        segment:SetValue(1)
        segment:SetMouseEnabled(false)
        segment:SetHidden(true)
        table.insert(edge == "Top" and highlights.topSegments or highlights.bottomSegments, segment)
    end

    local leftBorder = WINDOW_MANAGER:CreateControl(namePrefix .. "LeftGradient", parent, CT_BACKDROP)
    leftBorder:SetCenterColor(0, 0, 0, 0)
    leftBorder:SetEdgeColor(0, 0, 0, 0)
    leftBorder:SetEdgeTexture("", 1, 1, 0)
    leftBorder:SetMouseEnabled(false)
    leftBorder:SetHidden(true)
    highlights.leftBorder = leftBorder

    for _, edge in ipairs({ "Left" }) do
        local highlight = WINDOW_MANAGER:CreateControl(namePrefix .. edge, parent, CT_TEXTURE)
        highlight:SetTexture(NOTIFICATION_HIGHLIGHT_TEXTURE)
        highlight:SetDesaturation(1)
        highlight:SetAlpha(0)
        highlight:SetHidden(true)
        highlight:SetMouseEnabled(false)
        if type(TEX_BLEND_MODE_ADD) == "number" and type(highlight.SetBlendMode) == "function" then
            highlight:SetBlendMode(TEX_BLEND_MODE_ADD)
        end

        local animation = CreateSimpleAnimation(ANIMATION_TEXTURE, highlight)
        animation:SetImageData(64, 1)
        animation:SetFramerate(30)
        animation:GetTimeline():SetPlaybackType(ANIMATION_PLAYBACK_LOOP, LOOP_INDEFINITELY)
        highlight._lootHighlightAnimation = animation
        highlights.edges[edge] = highlight
    end
    return highlights
end

local function StopNotificationHighlight(highlights)
    if not highlights then return end
    for _, highlight in pairs(highlights.edges or {}) do
        if highlight._lootHighlightAnimation then
            highlight._lootHighlightAnimation:GetTimeline():Stop()
        end
        highlight:SetAlpha(0)
        highlight:SetHidden(true)
    end
    for _, segment in ipairs(highlights.topSegments or {}) do
        segment:SetHidden(true)
    end
    for _, segment in ipairs(highlights.bottomSegments or {}) do
        segment:SetHidden(true)
    end
    if highlights.leftBorder then
        highlights.leftBorder:SetHidden(true)
    end
end

local function StartNotificationHighlight(highlights, parent, width, height, qualityColor)
    if not highlights or not parent then return end
    StopNotificationHighlight(highlights)

    local hexColor = type(qualityColor) == "string" and string.match(qualityColor, "|c(%x%x%x%x%x%x)")
    local red, green, blue = 1, 1, 1
    if hexColor then
        red = tonumber(string.sub(hexColor, 1, 2), 16) / 255
        green = tonumber(string.sub(hexColor, 3, 4), 16) / 255
        blue = tonumber(string.sub(hexColor, 5, 6), 16) / 255
    end

    width = math.max(1, width)
    height = math.max(1, height)
    local thickness = math.min(NOTIFICATION_HIGHLIGHT_THICKNESS, height)
    local horizontalHeight = math.min(thickness, height)
    local edgeAnchors = {
        Top = { width, horizontalHeight, TOPLEFT, 0, 0 },
        Bottom = { width, horizontalHeight, BOTTOMLEFT, 0, 0 },
        Left = { thickness, height, TOPLEFT, 0, 0 },
    }

    highlights.leftBorder:SetDimensions(thickness, height)
    highlights.leftBorder:ClearAnchors()
    highlights.leftBorder:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, 0)
    highlights.leftBorder:SetCenterColor(red, green, blue, 1)
    highlights.leftBorder:SetHidden(false)

    for edge, highlight in pairs(highlights.edges) do
        local anchor = edgeAnchors[edge]
        highlight:SetDimensions(anchor[1], anchor[2])
        highlight:ClearAnchors()
        highlight:SetAnchor(anchor[3], parent, anchor[3], anchor[4], anchor[5])
        highlight:SetColor(red, green, blue, 1)
        highlight:SetAlpha(NOTIFICATION_HIGHLIGHT_ALPHA)
        highlight:SetHidden(false)
        if highlight._lootHighlightAnimation then
            highlight._lootHighlightAnimation:GetTimeline():PlayFromStart()
        end
    end

    for _, edge in ipairs({ "Top", "Bottom" }) do
        local segment = edge == "Top" and highlights.topSegments[1] or highlights.bottomSegments[1]
        local anchor = edge == "Top" and TOPLEFT or BOTTOMLEFT
        segment:SetDimensions(width, horizontalHeight)
        segment:ClearAnchors()
        segment:SetAnchor(anchor, parent, anchor, 0, 0)
        segment:SetGradientColors(red, green, blue, 1, red, green, blue, 0)
        segment:SetHidden(false)
    end
end

local function CreateNotificationIconHighlight(parent, name, icon)
    local highlight = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
    highlight:SetDimensions(NOTIFICATION_ICON_HIGHLIGHT_SIZE, NOTIFICATION_ICON_HIGHLIGHT_SIZE)
    highlight:SetAnchor(CENTER, icon, CENTER, NOTIFICATION_ICON_HIGHLIGHT_OFFSET_X, 0)
    highlight:SetTexture(NOTIFICATION_HIGHLIGHT_TEXTURE)
    highlight:SetAlpha(0)
    highlight:SetHidden(true)
    highlight:SetMouseEnabled(false)
    if type(TEX_BLEND_MODE_ADD) == "number" and type(highlight.SetBlendMode) == "function" then
        highlight:SetBlendMode(TEX_BLEND_MODE_ADD)
    end

    local animation = CreateSimpleAnimation(ANIMATION_TEXTURE, highlight)
    animation:SetImageData(64, 1)
    animation:SetFramerate(30)
    animation:GetTimeline():SetPlaybackType(ANIMATION_PLAYBACK_LOOP, LOOP_INDEFINITELY)
    highlight._lootHighlightAnimation = animation

    return highlight
end

local function StopNotificationIconHighlight(highlight)
    if not highlight then return end
    if highlight._lootHighlightAnimation then
        highlight._lootHighlightAnimation:GetTimeline():Stop()
    end
    highlight:SetAlpha(0)
    highlight:SetHidden(true)
end

local function StartNotificationIconHighlight(highlight, qualityColor)
    if not highlight then return end
    StopNotificationIconHighlight(highlight)

    local hexColor = type(qualityColor) == "string" and string.match(qualityColor, "|c(%x%x%x%x%x%x)")
    local red, green, blue = 1, 1, 1
    if hexColor then
        red = tonumber(string.sub(hexColor, 1, 2), 16) / 255
        green = tonumber(string.sub(hexColor, 3, 4), 16) / 255
        blue = tonumber(string.sub(hexColor, 5, 6), 16) / 255
    end
    if hexColor == NOTIFICATION_ICON_BLUE_QUALITY_HEX then
        red, green, blue = 0.16, 0.16, 1
    elseif hexColor == NOTIFICATION_ICON_PURPLE_QUALITY_HEX then
        red, green, blue = 0.35, 0, 1
    end

    highlight:SetHidden(false)
    if highlight._lootHighlightAnimation then
        highlight._lootHighlightAnimation:GetTimeline():PlayFromStart()
    end
    highlight:SetColor(red, green, blue, 1)
    highlight:SetAlpha(NOTIFICATION_ICON_HIGHLIGHT_ALPHA)
end

local function UpdateNotificationFadeSegments(segments, parent, width, height, offsetX, offsetY)
    if not segments or #segments == 0 then return end

    width = math.max(1, width)
    local segmentWidth = width / #segments
    for index, segment in ipairs(segments) do
        local progress = (index - 1) / (#segments - 1)
        local alpha = 1 - progress

        segment:SetDimensions(segmentWidth + 0.1, height)
        segment:ClearAnchors()
        segment:SetAnchor(TOPLEFT, parent, TOPLEFT, offsetX + (index - 1) * segmentWidth, offsetY)
        segment:SetCenterColor(0, 0, 0, alpha)
    end
end

local function CreateLootNotificationWindow()
    local wm = WINDOW_MANAGER
    local win = wm:CreateTopLevelWindow("LootWatch_LootNotification")
    win:SetClampedToScreen(true)
    win:SetMouseEnabled(false)
    win:SetMovable(false)
    win:SetHidden(true)
    if type(DT_HIGH) == "number" and type(win.SetDrawTier) == "function" then
        win:SetDrawTier(DT_HIGH)
    end

    local screenW = GetScreenDimensions()
    local defaultX = math.max(0, math.floor((screenW - 460) / 2))
    LW.sv.notificationWin = LW.sv.notificationWin or {}
    ApplyWindowState(win, LW.sv.notificationWin, defaultX, 132, 460, 100, 220, 72, 1000, 180)

    local function DismissNotification()
        if not LW._lootNotificationActive and win:IsHidden() then return end
        LW._lootNotificationQueue = {}
        LW._lootNotificationActive = false
        LW._lootNotificationToken = LW._lootNotificationToken + 1
        StopNotificationHighlight(LW.lootNotificationHighlight)
        StopNotificationIconHighlight(LW.lootNotificationIconHighlight)
        win:SetHidden(true)
    end

    local header = wm:CreateControl("LootWatch_LootNotification_Header", win, CT_LABEL)
    header:SetFont("ZoFontGameBold")
    header:SetAnchor(TOPLEFT, win, TOPLEFT, 14, 7)
    header:SetText(MATTE_GOLD_HEX .. "LootWatch|r")
    header:SetMouseEnabled(true)
    header:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_RIGHT and upInside then
            DismissNotification()
        end
    end)

    local row = wm:CreateControl("LootWatch_LootNotification_Row", win, CT_CONTROL)
    row:SetDimensions(436, 48)
    row:SetAnchor(TOPLEFT, win, TOPLEFT, 12, 31)
    row:SetMouseEnabled(true)
    row:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_RIGHT and upInside then
            DismissNotification()
        end
    end)

    local fadeSegments = CreateNotificationFadeSegments(row, "LootWatch_LootNotification_Fade")
    local highlight = CreateNotificationHighlight(row, "LootWatch_LootNotification_Glow_")
    local icon = wm:CreateControl("LootWatch_LootNotification_Icon", row, CT_TEXTURE)
    icon:SetDimensions(34, 34)
    icon:SetAnchor(LEFT, row, LEFT, 4, 0)
    icon:SetMouseEnabled(false)
    local iconHighlight = CreateNotificationIconHighlight(
        row,
        "LootWatch_LootNotification_IconHighlight",
        icon
    )

    local categoryLabel = wm:CreateControl("LootWatch_LootNotification_Category", row, CT_LABEL)
    categoryLabel:SetFont("ZoFontGameSmall")
    categoryLabel:SetAnchor(TOPLEFT, row, TOPLEFT, 46, 2)
    categoryLabel:SetMouseEnabled(false)

    local itemLabel = wm:CreateControl("LootWatch_LootNotification_Item", row, CT_LABEL)
    itemLabel:SetFont(string.format("EsoUI/Common/Fonts/Univers67.otf|%d|soft-shadow-thick", NOTIFICATION_DEFAULT_FONT_SIZE))
    itemLabel:SetAnchor(TOPLEFT, row, TOPLEFT, 46, 7)
    itemLabel:SetAnchor(TOPRIGHT, row, TOPRIGHT, -10, 8)
    itemLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    itemLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    itemLabel:SetMaxLineCount(1)
    itemLabel:SetMouseEnabled(false)

    LW.lootNotificationWin = win
    LW.lootNotificationRow = row
    LW.lootNotificationCategoryLabel = categoryLabel
    LW.lootNotificationItemLabel = itemLabel
    LW.lootNotificationIcon = icon
    LW.lootNotificationFadeSegments = fadeSegments
    LW.lootNotificationHighlight = highlight
    LW.lootNotificationIconHighlight = iconHighlight
end

local function CreateLootNotificationPreviewWindow()
    local wm = WINDOW_MANAGER
    local win = wm:CreateTopLevelWindow("LootWatch_LootNotificationPreview")
    win:SetClampedToScreen(true)
    win:SetMouseEnabled(false)
    win:SetMovable(true)
    win:SetHidden(true)
    if type(DT_HIGH) == "number" and type(win.SetDrawTier) == "function" then
        win:SetDrawTier(DT_HIGH)
    end

    local screenW = GetScreenDimensions()
    local defaultX = math.max(0, math.floor((screenW - 520) / 2))
    LW.sv.notificationPreviewWin = LW.sv.notificationPreviewWin or {}
    LW.sv.notificationWin = LW.sv.notificationWin or {}
    local previewState = LW.sv.notificationPreviewWin
    local notificationState = LW.sv.notificationWin
    if (type(previewState.x) ~= "number" or type(previewState.y) ~= "number")
        and type(notificationState.x) == "number"
        and type(notificationState.y) == "number"
    then
        previewState.x = notificationState.x
        previewState.y = notificationState.y
    end
    ApplyWindowState(win, previewState, defaultX, 132, 520, 220, 520, 120, 2200, 400)

    local function SyncNotificationPosition()
        local notificationWin = LW.lootNotificationWin
        local left = win:GetLeft()
        local top = win:GetTop()
        if not notificationWin or type(left) ~= "number" or type(top) ~= "number" then return end

        local x = math.floor(left + 0.5)
        local y = math.floor(top + 0.5)
        notificationState.point = TOPLEFT
        notificationState.relPoint = TOPLEFT
        notificationState.x = x
        notificationState.y = y
        notificationWin:ClearAnchors()
        notificationWin:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
    end
    SyncNotificationPosition()

    local function SaveNotificationPreview()
        SaveWindowState(win, LW.sv.notificationPreviewWin, 520, 120, 2200, 400)
        SyncNotificationPosition()
        ScheduleLootNotificationPreviewTimer()
    end

    local function SetPreviewMouseOver(control, isOver)
        if isOver then
            LW._lootPreviewHoverSources[control] = true
        else
            LW._lootPreviewHoverSources[control] = nil
        end
        LW._lootPreviewMouseOver = next(LW._lootPreviewHoverSources) ~= nil
        ScheduleLootNotificationPreviewTimer()
    end

    local header = wm:CreateControl("LootWatch_LootNotificationPreview_Header", win, CT_LABEL)
    header:SetFont("ZoFontGameBold")
    header:SetAnchor(TOPLEFT, win, TOPLEFT, 14, 8)
    header:SetText(MATTE_GOLD_HEX .. "LootWatch|r")
    header:SetMouseEnabled(true)
    header:SetHandler("OnMouseEnter", function()
        SetPreviewMouseOver(header, true)
    end)
    header:SetHandler("OnMouseExit", function()
        SetPreviewMouseOver(header, false)
    end)
    header:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            BeginTitleDrag(
                win,
                nil,
                SaveNotificationPreview,
                ADDON_NAME .. "_LootPreviewDragLoop",
                "_lootPreviewDrag"
            )
            ScheduleLootNotificationPreviewTimer()
        end
    end)
    header:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            if LW._lootPreviewDrag then
                local didMove = LW._lootPreviewDrag.moved
                StopDragLoop(ADDON_NAME .. "_LootPreviewDragLoop", "_lootPreviewDrag")
                if didMove then
                    SaveNotificationPreview()
                end
            end
            ScheduleLootNotificationPreviewTimer()
        end
    end)

    local previewItems = {
        {
            categoryKey = "recipe",
            nameKey = "sampleRecipe",
            color = MATTE_GREEN_HEX,
            icon = "EsoUI/Art/Inventory/inventory_tabIcon_recipe_up.dds",
        },
        {
            categoryKey = "motif",
            nameKey = "sampleAkaviri",
            color = MATTE_BLUE_HEX,
            icon = "EsoUI/Art/TradingHouse/Tradinghouse_Racial_Style_Motif_Book_Up.dds",
        },
        {
            categoryKey = "furnishingPlan",
            nameKey = "samplePlan",
            color = MATTE_PURPLE_HEX,
            icon = "EsoUI/Art/Crafting/provisioner_indexIcon_furnishings_up.dds",
        },
        {
            categoryKey = "motif",
            nameKey = "sampleNord",
            color = MATTE_GOLD_HEX,
            icon = "EsoUI/Art/TradingHouse/Tradinghouse_Racial_Style_Motif_Book_Up.dds",
        },
    }

    LW.lootPreviewRows = {}
    for index, item in ipairs(previewItems) do
        local row = wm:CreateControl("LootWatch_LootNotificationPreview_Row" .. index, win, CT_CONTROL)
        row:SetDimensions(496, 42)
        row:SetAnchor(TOPLEFT, win, TOPLEFT, 12, 31 + (index - 1) * 46)
        row:SetMouseEnabled(true)
        row:SetHandler("OnMouseEnter", function(control)
            SetPreviewMouseOver(control, true)
        end)
        row:SetHandler("OnMouseExit", function(control)
            SetPreviewMouseOver(control, false)
        end)

        local fadeSegments = CreateNotificationFadeSegments(
            row,
            "LootWatch_LootNotificationPreview_Row" .. index .. "_Fade"
        )
        row.highlight = CreateNotificationHighlight(
            row,
            "LootWatch_LootNotificationPreview_Row" .. index .. "_Glow_"
        )
        local icon = wm:CreateControl("LootWatch_LootNotificationPreview_Row" .. index .. "_Icon", row, CT_TEXTURE)
        icon:SetDimensions(34, 34)
        icon:SetAnchor(LEFT, row, LEFT, 4, 0)
        icon:SetTexture(item.icon)
        icon:SetMouseEnabled(false)
        row.iconHighlight = CreateNotificationIconHighlight(
            row,
            "LootWatch_LootNotificationPreview_Row" .. index .. "_IconHighlight",
            icon
        )

        local categoryLabel = wm:CreateControl("LootWatch_LootNotificationPreview_Row" .. index .. "_Category", row, CT_LABEL)
        categoryLabel:SetFont("ZoFontGameSmall")
        categoryLabel:SetAnchor(TOPLEFT, row, TOPLEFT, 46, 2)
        categoryLabel:SetText(MATTE_WHITE_HEX .. string.upper(L(item.categoryKey)) .. "|r")
        categoryLabel:SetMouseEnabled(false)

        local itemLabel = wm:CreateControl("LootWatch_LootNotificationPreview_Row" .. index .. "_Item", row, CT_LABEL)
        itemLabel:SetFont(string.format(
            "EsoUI/Common/Fonts/Univers67.otf|%d|soft-shadow-thick",
            NOTIFICATION_DEFAULT_FONT_SIZE
        ))
        itemLabel:SetAnchor(TOPLEFT, row, TOPLEFT, 46, 16)
        itemLabel:SetAnchor(TOPRIGHT, row, TOPRIGHT, -10, 16)
        itemLabel:SetMaxLineCount(1)
        itemLabel:SetText(item.color .. L(item.nameKey) .. "|r")
        itemLabel:SetMouseEnabled(false)

        row.categoryLabel = categoryLabel
        row.itemLabel = itemLabel
        row.fadeSegments = fadeSegments
        row.qualityColor = item.color
        row.categoryKey = item.categoryKey
        row.sampleNameKey = item.nameKey
        table.insert(LW.lootPreviewRows, row)
    end

    local closeBtn = wm:CreateControl("LootWatch_LootNotificationPreview_Close", win, CT_CONTROL)
    closeBtn:SetDimensions(72, 34)
    closeBtn:SetAnchor(BOTTOM, win, BOTTOM, 0, -5)
    closeBtn:SetMouseEnabled(true)
    LW.lootPreviewCloseBtn = closeBtn
    local closeBg = wm:CreateControl("LootWatch_LootNotificationPreview_Close_BG", closeBtn, CT_BACKDROP)
    closeBg:SetAnchorFill(closeBtn)
    closeBg:SetCenterColor(0.035, 0.035, 0.04, 0)
    closeBg:SetEdgeColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, 0)
    closeBg:SetEdgeTexture("", 1, 1, 0)
    closeBg:SetMouseEnabled(false)
    local closeLabel = wm:CreateControl("LootWatch_LootNotificationPreview_Close_Label", closeBtn, CT_LABEL)
    closeLabel:SetFont("EsoUI/Common/Fonts/Univers67.otf|20|soft-shadow-thick")
    closeLabel:SetAnchorFill(closeBtn)
    closeLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    closeLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    closeLabel:SetText(MATTE_WHITE_HEX .. "[X]|r")
    closeLabel:SetMouseEnabled(false)
    closeBtn:SetHandler("OnMouseEnter", function()
        SetPreviewMouseOver(closeBtn, true)
        closeLabel:SetText(MATTE_GOLD_HEX .. "[X]|r")
    end)
    closeBtn:SetHandler("OnMouseExit", function()
        SetPreviewMouseOver(closeBtn, false)
        closeLabel:SetText(MATTE_WHITE_HEX .. "[X]|r")
    end)
    closeBtn:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if upInside and mouseButton == MOUSE_BUTTON_INDEX_LEFT then
            HideLootNotificationPreview()
        end
    end)

    LW.lootPreviewWin = win
end

ShowLootNotificationPreview = function()
    if not LW.lootPreviewWin or not LW.sv then return end

    CloseNotificationSettingsPopup()
    local fontSize = zo_clamp(math.floor(LW.sv.notificationFontSize + 0.5), HUD_FONT_MIN, HUD_FONT_MAX)
    local rowHeight = math.max(42, fontSize + 20)
    local rowGap = 4
    local windowWidth = 520
    local maxItemWidth = 0

    for _, row in ipairs(LW.lootPreviewRows) do
        row.itemLabel:SetFont(string.format("EsoUI/Common/Fonts/Univers67.otf|%d|soft-shadow-thick", fontSize))
        row.itemLabel:ClearAnchors()
        row.itemLabel:SetDimensions(10000, rowHeight)
        row.itemLabel:SetAnchor(TOPLEFT, row, TOPLEFT, 46, 16)
        local textWidth = 0
        if type(row.itemLabel.GetTextWidth) == "function" then
            local okWidth, width = pcall(row.itemLabel.GetTextWidth, row.itemLabel)
            if okWidth and type(width) == "number" then
                textWidth = width
            end
        end
        local categoryWidth = 0
        if type(row.categoryLabel.GetTextWidth) == "function" then
            local okWidth, width = pcall(row.categoryLabel.GetTextWidth, row.categoryLabel)
            if okWidth and type(width) == "number" then
                categoryWidth = width
            end
        end
        row.itemTextWidth = math.max(textWidth, categoryWidth)
        maxItemWidth = math.max(maxItemWidth, row.itemTextWidth)
    end

    local screenWidth = 1200
    if type(GetScreenDimensions) == "function" then
        local width = GetScreenDimensions()
        if type(width) == "number" and width > 0 then
            screenWidth = width
        end
    end
    windowWidth = zo_clamp(math.floor(maxItemWidth + 82), 520, math.max(520, screenWidth - 30))
    local maxBarWidth = math.min(windowWidth - 24, maxItemWidth + 46)
    local closeOffsetX = 12 + (maxBarWidth / 2) - (windowWidth / 2)

    for index, row in ipairs(LW.lootPreviewRows) do
        local fadeWidth = math.max(46, math.min(windowWidth - 24, row.itemTextWidth + 46))
        row:SetDimensions(fadeWidth, rowHeight)
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, LW.lootPreviewWin, TOPLEFT, 12, 31 + (index - 1) * (rowHeight + rowGap))
        row.itemLabel:ClearAnchors()
        row.itemLabel:SetAnchor(TOPLEFT, row, TOPLEFT, 46, 16)
        row.itemLabel:SetAnchor(TOPRIGHT, row, TOPRIGHT, 0, 16)
        UpdateNotificationFadeSegments(
            row.fadeSegments,
            row,
            fadeWidth,
            rowHeight,
            0,
            0
        )
        StartNotificationHighlight(row.highlight, row, fadeWidth, rowHeight, row.qualityColor)
        StartNotificationIconHighlight(row.iconHighlight, row.qualityColor)
    end

    local windowHeight = 31 + #LW.lootPreviewRows * rowHeight
        + math.max(0, #LW.lootPreviewRows - 1) * rowGap + 42
    LW.lootPreviewWin:SetDimensions(windowWidth, windowHeight)
    if LW.lootPreviewCloseBtn then
        LW.lootPreviewCloseBtn:ClearAnchors()
        LW.lootPreviewCloseBtn:SetAnchor(BOTTOM, LW.lootPreviewWin, BOTTOM, closeOffsetX, -5)
    end
    LW.lootPreviewWin:SetAlpha(1)
    LW._lootPreviewHoverSources = {}
    LW._lootPreviewMouseOver = false
    LW.lootPreviewWin:SetHidden(false)
    ScheduleLootNotificationPreviewTimer()
end

ScheduleLootNotificationPreviewTimer = function()
    if not LW.lootPreviewWin or LW.lootPreviewWin:IsHidden() then return end

    LW._lootPreviewToken = LW._lootPreviewToken + 1
    local token = LW._lootPreviewToken
    zo_callLater(function()
        if LW._lootPreviewToken ~= token or not LW.lootPreviewWin or LW.lootPreviewWin:IsHidden() then return end
        if LW._lootPreviewMouseOver or LW._lootPreviewDrag then
            ScheduleLootNotificationPreviewTimer()
        else
            HideLootNotificationPreview()
        end
    end, NOTIFICATION_PREVIEW_DURATION_MS)
end

HideLootNotificationPreview = function()
    if not LW.lootPreviewWin then return end

    LW._lootPreviewToken = LW._lootPreviewToken + 1
    LW._lootPreviewHoverSources = {}
    LW._lootPreviewMouseOver = false
    for _, row in ipairs(LW.lootPreviewRows or {}) do
        StopNotificationHighlight(row.highlight)
        StopNotificationIconHighlight(row.iconHighlight)
    end
    StopDragLoop(ADDON_NAME .. "_LootPreviewDragLoop", "_lootPreviewDrag")
    LW.lootPreviewWin:SetHidden(true)
    if LW.notificationSettingsWin and LW.notificationSettingsWin:IsHidden() then
        ToggleNotificationSettingsPopup()
    end
end

local function ShowNextLootNotification()
    if not LW.lootNotificationWin then return end

    local entry = nil
    while #LW._lootNotificationQueue > 0 do
        local candidate = table.remove(LW._lootNotificationQueue, 1)
        local minimumQuality = LW.sv.notificationMinQuality[candidate.categoryKey]
        if type(minimumQuality) == "number"
            and minimumQuality >= 0
            and candidate.quality >= minimumQuality
        then
            entry = candidate
            break
        end
    end

    if not entry then
        LW._lootNotificationActive = false
        StopNotificationHighlight(LW.lootNotificationHighlight)
        StopNotificationIconHighlight(LW.lootNotificationIconHighlight)
        LW.lootNotificationWin:SetHidden(true)
        return
    end

    local categoryName = L("valuableItem")
    for _, category in ipairs(NOTIFICATION_CATEGORIES) do
        if category.key == entry.categoryKey then
            categoryName = L(category.nameKey)
            break
        end
    end

    LW._lootNotificationCurrentCategoryKey = entry.categoryKey
    local qualityOption = GetNotificationQualityOption(entry.quality)
    local fontSize = zo_clamp(math.floor(LW.sv.notificationFontSize + 0.5), HUD_FONT_MIN, HUD_FONT_MAX)
    LW.lootNotificationCategoryLabel:SetText(MATTE_WHITE_HEX .. string.upper(categoryName) .. "|r")
    LW.lootNotificationItemLabel:SetFont(string.format(
        "EsoUI/Common/Fonts/Univers67.otf|%d|soft-shadow-thick",
        fontSize
    ))
    LW.lootNotificationItemLabel:ClearAnchors()
    LW.lootNotificationItemLabel:SetDimensions(10000, math.max(42, fontSize + 20))
    LW.lootNotificationItemLabel:SetAnchor(TOPLEFT, LW.lootNotificationRow, TOPLEFT, 46, 8)
    LW.lootNotificationItemLabel:SetText(qualityOption.color .. entry.itemName .. "|r")

    if entry.quantity > 1 then
        LW.lootNotificationItemLabel:SetText(
            qualityOption.color .. entry.itemName .. " x" .. tostring(entry.quantity) .. "|r"
        )
    end
    local iconTexture = NOTIFICATION_CATEGORY_ICONS[entry.categoryKey]
    if type(GetItemLinkInfo) == "function" then
        local okInfo, _, itemIcon = pcall(GetItemLinkInfo, entry.itemLink)
        if okInfo and type(itemIcon) == "string" and itemIcon ~= "" then
            iconTexture = itemIcon
        end
    end
    LW.lootNotificationIcon:SetTexture(iconTexture)
    LW.lootNotificationIcon:SetHidden(false)

    local textWidth = 0
    if type(LW.lootNotificationItemLabel.GetTextWidth) == "function" then
        local okWidth, width = pcall(LW.lootNotificationItemLabel.GetTextWidth, LW.lootNotificationItemLabel)
        if okWidth and type(width) == "number" then
            textWidth = width
        end
    end
    local screenWidth = 1200
    if type(GetScreenDimensions) == "function" then
        local width = GetScreenDimensions()
        if type(width) == "number" and width > 0 then
            screenWidth = width
        end
    end
    if type(LW.lootNotificationCategoryLabel.GetTextWidth) == "function" then
        local okWidth, width = pcall(LW.lootNotificationCategoryLabel.GetTextWidth, LW.lootNotificationCategoryLabel)
        if okWidth and type(width) == "number" then
            textWidth = math.max(textWidth, width)
        end
    end
    local maxWindowWidth = math.max(100, math.min(1000, screenWidth - 30))
    local windowWidth = zo_clamp(math.ceil(textWidth + 70), 100, maxWindowWidth)
    local rowHeight = math.max(42, fontSize + 20)
    LW.lootNotificationRow:SetDimensions(windowWidth - 24, rowHeight)
    LW.lootNotificationRow:ClearAnchors()
    LW.lootNotificationRow:SetAnchor(TOPLEFT, LW.lootNotificationWin, TOPLEFT, 12, 31)
    LW.lootNotificationWin:SetDimensions(windowWidth, 31 + rowHeight + 12)
    LW.lootNotificationItemLabel:ClearAnchors()
    LW.lootNotificationItemLabel:SetAnchor(TOPLEFT, LW.lootNotificationRow, TOPLEFT, 46, 8)
    LW.lootNotificationItemLabel:SetAnchor(TOPRIGHT, LW.lootNotificationRow, TOPRIGHT, 0, 8)
    local fadeWidth = windowWidth - 24
    UpdateNotificationFadeSegments(
        LW.lootNotificationFadeSegments,
        LW.lootNotificationRow,
        fadeWidth,
        rowHeight,
        0,
        0
    )
    LW.lootNotificationWin:SetAlpha(1)
    LW.lootNotificationWin:SetHidden(false)
    StartNotificationHighlight(
        LW.lootNotificationHighlight,
        LW.lootNotificationRow,
        fadeWidth,
        rowHeight,
        qualityOption.color
    )
    StartNotificationIconHighlight(LW.lootNotificationIconHighlight, qualityOption.color)
    LW._lootNotificationActive = true

    LW._lootNotificationToken = LW._lootNotificationToken + 1
    local token = LW._lootNotificationToken
    local durationMs = zo_clamp(math.floor(LW.sv.notificationDuration + 0.5), 5, 20) * 1000
    zo_callLater(function()
        if not LW._lootNotificationActive or LW._lootNotificationToken ~= token then return end
        if #LW._lootNotificationQueue > 0 then
            ShowNextLootNotification()
        else
            LW._lootNotificationActive = false
            StopNotificationHighlight(LW.lootNotificationHighlight)
            StopNotificationIconHighlight(LW.lootNotificationIconHighlight)
            LW.lootNotificationWin:SetHidden(true)
        end
    end, durationMs)
end

local function ApplyHudFontMode(sizeOverride)
    local isBold = (LW.sv and LW.sv.hudBold) and true or false
    local sizePx = sizeOverride or GetEffectiveHudFontSize()
    local fontName = ResolveHudFontName(sizePx, isBold)

    if LW.labelFence then LW.labelFence:SetFont(fontName) end
    if LW.labelLaunder then LW.labelLaunder:SetFont(fontName) end
    if LW.labelBagValue then LW.labelBagValue:SetFont(fontName) end
    if LW.labelFilter then LW.labelFilter:SetFont(fontName) end
    if LW.labelTrashedParen then LW.labelTrashedParen:SetFont(fontName) end
end

local function MeasureLabelHeight(ctrl, fallbackSize)
    if ctrl and type(ctrl.GetTextHeight) == "function" then
        local ok, h = pcall(ctrl.GetTextHeight, ctrl)
        if ok and type(h) == "number" and h > 0 then
            return math.floor(h + 0.5)
        end
    end
    return math.max(16, math.floor((fallbackSize or HUD_DEFAULT_FONT_SIZE) * 1.15 + 0.5))
end

local function MeasureLabelWidth(ctrl, fallbackText, fontSize)
    if not ctrl then return 0 end
    if type(ctrl.GetTextWidth) == "function" then
        local ok, w = pcall(ctrl.GetTextWidth, ctrl)
        if ok and type(w) == "number" and w > 0 then
            return w
        end
    end
    local txt = fallbackText or (type(ctrl.GetText) == "function" and ctrl:GetText()) or ""
    local clean = string.gsub(tostring(txt), "|c%x%x%x%x%x%x", "")
    clean = string.gsub(clean, "|r", "")
    local isBold = (LW.sv and LW.sv.hudBold) and true or false
    local visSize = EstimateFontVisualSize(fontSize or GetEffectiveHudFontSize(), isBold)
    local charFactor = isBold and 0.60 or 0.54
    return string.len(clean) * (visSize * charFactor)
end

local function FitHudToContent()
    if not LW.hudControl or not LW.sv then return end

    local hudCfg = LW.sv.hud or {}
    local isAutoFit = hudCfg.autoFit ~= false
    local currentW, currentH = LW.hudControl:GetDimensions()
    local effectiveFontSize
    if isAutoFit then
        effectiveFontSize = GetEffectiveHudFontSize()
        ApplyHudFontMode()
    else
        local fitW = type(hudCfg.fitWidth) == "number" and hudCfg.fitWidth or currentW
        local fitH = type(hudCfg.fitHeight) == "number" and hudCfg.fitHeight or currentH
        local scale = math.min(currentW / math.max(1, fitW), currentH / math.max(1, fitH))
        effectiveFontSize = ClampFontSize(LW.sv.hudFontSize * scale, HUD_DEFAULT_FONT_SIZE)
        ApplyHudFontMode(effectiveFontSize)
    end

    local isBold = LW.sv.hudBold and true or false
    local visSize = EstimateFontVisualSize(effectiveFontSize, isBold)
    local topMargin = HUD_TOP_MARGIN
    local headerToFenceGap = 8
    local rowHeight = MeasureLabelHeight(LW.labelFilter, visSize)
    local lineGap = math.max(4, math.floor(visSize * 0.22 + 0.5))

    if LW.labelFence then
        LW.labelFence:ClearAnchors()
        LW.labelFence:SetAnchor(TOPLEFT, LW.hudTitle, BOTTOMLEFT, 0, headerToFenceGap)
    end
    if LW.labelLaunder then
        LW.labelLaunder:ClearAnchors()
        LW.labelLaunder:SetAnchor(TOPLEFT, LW.labelFence, BOTTOMLEFT, 0, lineGap)
    end
    if LW.labelBagValue then
        LW.labelBagValue:ClearAnchors()
        LW.labelBagValue:SetAnchor(TOPLEFT, LW.labelLaunder, BOTTOMLEFT, 0, lineGap)
    end
    if LW.labelFilter then
        LW.labelFilter:ClearAnchors()
        LW.labelFilter:SetAnchor(TOPLEFT, LW.labelBagValue, BOTTOMLEFT, 0, lineGap)
    end

    local btnDim = HUD_BTN_DIM
    if LW.boldBtn then
        LW.boldBtn:SetDimensions(btnDim, btnDim)
        LW.boldBtn:ClearAnchors()
        LW.boldBtn:SetAnchor(TOPRIGHT, LW.hudControl, TOPRIGHT, HUD_BTN_RIGHT_OFFSET, topMargin)
    end
    if LW.boldBtnHit then
        LW.boldBtnHit:SetDimensions(btnDim, btnDim)
    end
    if LW.labelTrashedParen and LW.labelFilter then
        LW.labelTrashedParen:ClearAnchors()
        LW.labelTrashedParen:SetAnchor(LEFT, LW.labelFilter, RIGHT, 7, 0)
    end

    local headerBoxH = topMargin + btnDim + headerToFenceGap
    local lastRowH = math.max(rowHeight, btnDim)
    local bottomY = headerBoxH + (rowHeight * 3) + (lineGap * 3) + lastRowH
    local targetH = zo_clamp(math.floor(bottomY + HUD_BOTTOM_MARGIN + 0.5), HUD_MIN_H, HUD_MAX_H)

    local resetYFromTop = (isAutoFit and targetH or currentH) - topMargin - btnDim
    if LW.resetTrashedBtn then
        LW.resetTrashedBtn:SetDimensions(btnDim, btnDim)
        LW.resetTrashedBtn:ClearAnchors()
        LW.resetTrashedBtn:SetAnchor(TOPRIGHT, LW.hudControl, TOPRIGHT, HUD_BTN_RIGHT_OFFSET, resetYFromTop)
    end
    if LW.resetTrashedHit then
        LW.resetTrashedHit:SetDimensions(btnDim, btnDim)
    end
    local filterW = MeasureLabelWidth(LW.labelFilter, "", effectiveFontSize)
    local trashedW = MeasureLabelWidth(LW.labelTrashedParen, "", effectiveFontSize)
    local headerRightEdge = 10 + 72 + (ICON_GAP + 41) + 18 + 26 + 8
    local fenceW = MeasureLabelWidth(LW.labelFence, "", effectiveFontSize)
    local launderW = MeasureLabelWidth(LW.labelLaunder, "", effectiveFontSize)
    local bagW = MeasureLabelWidth(LW.labelBagValue, "", effectiveFontSize)
    local bottomRowW = filterW + 7 + trashedW + 12 + btnDim

    local maxContentW = math.max(headerRightEdge, fenceW, launderW, bagW, bottomRowW)
    local targetW = zo_clamp(math.floor(maxContentW + 28 + 0.5), HUD_MIN_W, HUD_MAX_W)

    if isAutoFit then
        LW.hudControl:SetDimensions(targetW, targetH)
        hudCfg.width = targetW
        hudCfg.height = targetH
        hudCfg.fitWidth = targetW
        hudCfg.fitHeight = targetH
    else
        hudCfg.width = currentW
        hudCfg.height = currentH
    end
end

local function SetHudFontSize(newSize)
    if not LW.sv then return end
    local clamped = ClampFontSize(newSize, HUD_DEFAULT_FONT_SIZE)
    LW.sv.hudFontSize = clamped
    LW.sv.hud = LW.sv.hud or {}
    LW.sv.hud.autoFit = true
    FitHudToContent()
end

local function ToggleHudBold()
    if not LW.sv then return end
    LW.sv.hudBold = not LW.sv.hudBold
    UpdateBoldButtonVisual(true)
    FitHudToContent()
end

local function RefreshFenceLaunderLabelsOnly()
    if not LW.hudControl or not LW.sv then return end
    if not LW.labelFence or not LW.labelLaunder then return end

    local sellsUsed, maxSells = SafeGetFenceSellInfo()
    local laundersUsed, maxLaunders = SafeGetFenceLaunderInfo()
    LW._lastFenceSig = string.format("%d/%d|%d/%d", sellsUsed, maxSells, laundersUsed, maxLaunders)

    local fenceLeft = math.max(0, maxSells - sellsUsed)
    local launderLeft = math.max(0, maxLaunders - laundersUsed)

    local fenceLeftHex = GetLeftCountColorHex(fenceLeft)
    local launderLeftHex = GetLeftCountColorHex(launderLeft)

    LW.labelFence:SetText(string.format(
        "%s%s:|r %d/%d (%s%d %s|r)",
        MATTE_GOLD_HEX, L("fence"), sellsUsed, maxSells, fenceLeftHex, fenceLeft, L("left")
    ))

    LW.labelLaunder:SetText(string.format(
        "%s%s:|r %d/%d (%s%d %s|r)",
        MATTE_GREEN_HEX, L("launder"), laundersUsed, maxLaunders, launderLeftHex, launderLeft, L("left")
    ))
end

local function UpdateHud()
    if not LW.hudControl or not LW.sv then return end
    UpdateBountyWindow()

    local bonusPercent, hRank, hPct, iPct = GetBonusBreakdown()

    local sellsUsed, maxSells = SafeGetFenceSellInfo()
    local laundersUsed, maxLaunders = SafeGetFenceLaunderInfo()
    LW._lastFenceSig = string.format("%d/%d|%d/%d", sellsUsed, maxSells, laundersUsed, maxLaunders)

    SetOverlayVisibility(LW.hudControl, LW.sv.showHud ~= false and not LW._menuHidden)
    if not LW.sv.showHud then
        if LW.historyWin then
            SetOverlayVisibility(LW.historyWin, false)
        end
        return
    end
    if LW._menuHidden then
        if LW.historyWin then
            SetOverlayVisibility(LW.historyWin, false)
        end
        return
    end

    if LW.hudLock then
        LW.hudLock.Update(false)
    end
    UpdateSettingsVisual(false)
    UpdateScrollVisual(false)
    UpdateBoldButtonVisual(false)
    UpdateResetButtonVisual(false)
    RefreshHistoryPopup()

    local stolenGold, stolenCount, pureTreasureCount = CalculateStolenBagValue()

    local fenceLeft = math.max(0, maxSells - sellsUsed)
    local launderLeft = math.max(0, maxLaunders - laundersUsed)

    local fenceLeftHex = GetLeftCountColorHex(fenceLeft)
    local launderLeftHex = GetLeftCountColorHex(launderLeft)

    LW.labelFence:SetText(string.format(
        "%s%s:|r %d/%d (%s%d %s|r)",
        MATTE_GOLD_HEX, L("fence"), sellsUsed, maxSells, fenceLeftHex, fenceLeft, L("left")
    ))

    LW.labelLaunder:SetText(string.format(
        "%s%s:|r %d/%d (%s%d %s|r)",
        MATTE_GREEN_HEX, L("launder"), laundersUsed, maxLaunders, launderLeftHex, launderLeft, L("left")
    ))

    LW.labelBagValue:SetText(string.format(
        "%s%s:|r %s (%s%%%d|r) (|cCCCCCC%d/%d|r)",
        MATTE_GREEN_HEX, L("stolenBag"), FormatGold(stolenGold), MATTE_GREEN_HEX, bonusPercent, pureTreasureCount, stolenCount
    ))

    LW.labelFilter:SetText(string.format(
        "%s%s:|r <= %s",
        MATTE_RED_HEX, L("filter"), FormatGold(LW.sv.maxGoldValue)
    ))

    UpdateAutoDestroyToggleVisual(LW._autoDestroyToggleHovered == true)

    LW.labelTrashedParen:SetText(string.format(
        "|cBBBBBB(%s: %d)|r",
        L("trashed"), LW.sv.destroyedCount or 0
    ))

    FitHudToContent()
end

do
    local names = {
        en = "Show / Hide HUD, History, Bounty and Heat",
        fr = "Afficher / masquer le HUD, l'historique, la prime et la chaleur",
        de = "HUD, Verlauf, Kopfgeld und Hitze anzeigen / ausblenden",
        ru = "Показать / скрыть HUD, историю, награду и внимание",
        es = "Mostrar / ocultar HUD, historial, recompensa y alerta",
        zh = "显示 / 隐藏 HUD、历史记录、悬赏和热度",
        ja = "HUD、履歴、懸賞金、ヒートの表示 / 非表示",
        jp = "HUD、履歴、懸賞金、ヒートの表示 / 非表示",
    }
    ZO_CreateStringId("SI_BINDING_NAME_LOOTWATCH_TOGGLE_HUD", names[GetCVar("language.2")] or names.en)
end

function LootWatch_ToggleHudKeybind()
    if not LW.sv then return end
    LW.sv.showHud = not LW.sv.showHud
    UpdateHud()
end

local function ScheduleHudUpdate(delayMs)
    if LW._hudUpdatePending then return end
    LW._hudUpdatePending = true
    zo_callLater(function()
        LW._hudUpdatePending = false
        UpdateHud()
    end, delayMs or 120)
end

local function CreateHud()
    local wm = WINDOW_MANAGER

    local topLevel = wm:CreateTopLevelWindow("LootWatch_HUD")
    topLevel:SetClampedToScreen(true)
    topLevel:SetMouseEnabled(true)
    topLevel:SetMovable(false)

    LW.sv.hud = LW.sv.hud or {}
    local centerDefaultPosition = LW.sv.hud.x == 60 and LW.sv.hud.y == 180
    ApplyWindowState(topLevel, LW.sv.hud, 60, 180, 345, 148, HUD_MIN_W, HUD_MIN_H, HUD_MAX_W, HUD_MAX_H)

    local function SaveHud()
        SaveWindowState(topLevel, LW.sv.hud, HUD_MIN_W, HUD_MIN_H, HUD_MAX_W, HUD_MAX_H)
    end

    local bg = wm:CreateControl("LootWatch_HUD_BG", topLevel, CT_BACKDROP)
    bg:SetAnchorFill(topLevel)
    bg:SetCenterColor(0.05, 0.05, 0.07, 0.85)
    bg:SetEdgeColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, 0)
    bg:SetEdgeTexture("", 1, 1, 0)

    local function CreateHudBorderSegment(name, opacity)
        local segment = wm:CreateControl("LootWatch_HUD_Border_" .. name, topLevel, CT_TEXTURE)
        segment:SetTexture("")
        segment:SetColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, THEME_BORDER_A * opacity)
        segment:SetMouseEnabled(false)
        return segment
    end

    local leftBorder = CreateHudBorderSegment("Left", 1)
    leftBorder:SetWidth(1)
    leftBorder:SetAnchor(TOPLEFT, topLevel, TOPLEFT, 0, 1)
    leftBorder:SetAnchor(BOTTOMLEFT, topLevel, BOTTOMLEFT, 0, -1)

    local rightBorder = CreateHudBorderSegment("Right", 1)
    rightBorder:SetWidth(1)
    rightBorder:SetAnchor(TOPRIGHT, topLevel, TOPRIGHT, 0, 1)
    rightBorder:SetAnchor(BOTTOMRIGHT, topLevel, BOTTOMRIGHT, 0, -1)

    local bottomBorder = CreateHudBorderSegment("Bottom", 1)
    bottomBorder:SetHeight(1)
    bottomBorder:SetAnchor(BOTTOMLEFT, topLevel, BOTTOMLEFT, 0, 0)
    bottomBorder:SetAnchor(BOTTOMRIGHT, topLevel, BOTTOMRIGHT, 0, 0)

    local topBorder = CreateHudBorderSegment("Top", 1)
    topBorder:SetHeight(1)
    topBorder:SetAnchor(TOPLEFT, topLevel, TOPLEFT, 20, 0)
    topBorder:SetAnchor(TOPRIGHT, topLevel, TOPRIGHT, 0, 0)

    local fade = { 1, 0.75, 0.5, 0.25 }
    for i, opacity in ipairs(fade) do
        local left = CreateHudBorderSegment("FadeLeft" .. i, opacity)
        left:SetDimensions(1, 1)
        left:SetAnchor(TOPLEFT, topLevel, TOPLEFT, i - 1, 0)

        local right = CreateHudBorderSegment("FadeRight" .. i, opacity)
        right:SetDimensions(1, 1)
        right:SetAnchor(TOPLEFT, topLevel, TOPLEFT, 20 - i, 0)
    end

    local title = wm:CreateControl("LootWatch_HUD_Title", topLevel, CT_LABEL)
    title:SetFont("ZoFontGameBold")
    title:SetAnchor(TOPLEFT, topLevel, TOPLEFT, 10, HUD_TOP_MARGIN)
    title:SetMouseEnabled(true)
    title:SetText("|cF5C542LootWatch|r")
    title:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and not LW.sv.locked then
            BeginTitleDrag(
                topLevel,
                function() return LW.sv and LW.sv.locked end,
                SaveHud,
                ADDON_NAME .. "_HudDragLoop",
                "_hudDrag"
            )
        end
    end)
    title:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and LW._hudDrag then
            local didMove = LW._hudDrag.moved
            StopDragLoop(ADDON_NAME .. "_HudDragLoop", "_hudDrag")
            if didMove and not LW.sv.locked then
                SaveHud()
            end
        end
    end)

    local autoDestroyToggleBtn = wm:CreateTopLevelWindow("LootWatch_AutoDestroyToggle")
    autoDestroyToggleBtn:SetDimensions(18, 18)
    autoDestroyToggleBtn:SetAnchor(TOPLEFT, topLevel, TOPLEFT, 1, -9)
    autoDestroyToggleBtn:SetMouseEnabled(true)
    autoDestroyToggleBtn:SetHidden(true)
    autoDestroyToggleBtn:SetDrawTier(DT_MEDIUM)
    autoDestroyToggleBtn:SetDrawLayer(DL_OVERLAY)

    local autoDestroyPauseBars = {}
    for index, offsetX in ipairs({ -2, 2 }) do
        local bar = wm:CreateControl(
            "LootWatch_AutoDestroyPause_" .. index,
            autoDestroyToggleBtn,
            CT_TEXTURE
        )
        bar:SetDimensions(3, 10)
        bar:SetAnchor(CENTER, autoDestroyToggleBtn, CENTER, offsetX, 0)
        bar:SetTexture("")
        bar:SetDrawLayer(DL_OVERLAY)
        bar:SetMouseEnabled(false)
        table.insert(autoDestroyPauseBars, bar)
    end

    local autoDestroyPlayIcons = {}
    for index = 1, 4 do
        local icon = wm:CreateControl(
            "LootWatch_AutoDestroyPlay_" .. index,
            autoDestroyToggleBtn,
            CT_TEXTURE
        )
        icon:SetDimensions(18, 18)
        icon:SetAnchor(CENTER, autoDestroyToggleBtn, CENTER, 0, 0)
        icon:SetTexture("EsoUI/Art/Buttons/dropBox_arrow_mouseover.dds")
        icon:SetTextureRotation(math.pi / 2)
        icon:SetTextureSampleProcessingWeight(TEX_SAMPLE_PROCESSING_RGB, 0)
        icon:SetTextureSampleProcessingWeight(TEX_SAMPLE_PROCESSING_ALPHA_AS_RGB, 2)
        icon:SetDrawLayer(DL_OVERLAY)
        icon:SetMouseEnabled(false)
        table.insert(autoDestroyPlayIcons, icon)
    end

    LW.autoDestroyToggleBtn = autoDestroyToggleBtn
    LW.autoDestroyPauseBars = autoDestroyPauseBars
    LW.autoDestroyPlayIcons = autoDestroyPlayIcons

    local function GetAutoDestroyToggleTooltip()
        if LW.sv.enabled == true then
            return "Pause Auto-Destroy (keeps current settings)"
        end
        return "Resume Auto-Destroy with current settings"
    end

    autoDestroyToggleBtn:SetHandler("OnMouseEnter", function(control)
        LW._autoDestroyToggleHovered = true
        UpdateAutoDestroyToggleVisual(true)
        ZO_Tooltips_ShowTextTooltip(control, TOP, GetAutoDestroyToggleTooltip())
    end)

    autoDestroyToggleBtn:SetHandler("OnMouseExit", function()
        LW._autoDestroyToggleHovered = false
        UpdateAutoDestroyToggleVisual(false)
        ZO_Tooltips_HideTextTooltip()
    end)

    autoDestroyToggleBtn:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
            LW.sv.enabled = not LW.sv.enabled
            UpdateHud()
            UpdateAutoDestroyToggleVisual(true)
            ZO_Tooltips_ShowTextTooltip(autoDestroyToggleBtn, TOP, GetAutoDestroyToggleTooltip())
        end
    end)

    UpdateAutoDestroyToggleVisual(false)

    local hudLock = CreateLockIconControl(
        "LootWatch_HudLock",
        topLevel,
        function() return LW.sv and LW.sv.locked end,
        function() SetHudLocked(not LW.sv.locked) end
    )
    hudLock.btn:SetAnchor(LEFT, title, RIGHT, ICON_GAP + 3, HUD_LOCK_OFFSET_Y)

    local settingsBtn = wm:CreateControl("LootWatch_SettingsBtn", topLevel, CT_CONTROL)
    settingsBtn:SetDimensions(18, 18)
    settingsBtn:SetAnchor(LEFT, title, RIGHT, ICON_GAP + 20, HUD_SETTINGS_OFFSET_Y)
    settingsBtn:SetMouseEnabled(true)

    local gearIcon = wm:CreateControl("LootWatch_Settings_Icon", settingsBtn, CT_TEXTURE)
    gearIcon:SetDimensions(18, 18)
    gearIcon:SetAnchor(CENTER, settingsBtn, CENTER, 0, 0)
    gearIcon:SetTexture("/LootWatch/Icons/settings.dds")
    gearIcon:SetMouseEnabled(false)

    settingsBtn:SetHandler("OnMouseEnter", function(control)
        UpdateSettingsVisual(true)
        local text = IsSettingsPanelOpen() and L("closeSettings") or L("openSettings")
        ZO_Tooltips_ShowTextTooltip(control, TOP, text)
    end)

    settingsBtn:SetHandler("OnMouseExit", function()
        UpdateSettingsVisual(false)
        ZO_Tooltips_HideTextTooltip()
    end)

    settingsBtn:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
            ZO_Tooltips_HideTextTooltip()
            ToggleAddonSettings()
        end
    end)

    local scrollBtn = wm:CreateControl("LootWatch_ScrollBtn", topLevel, CT_CONTROL)
    scrollBtn:SetDimensions(18, 18)
    scrollBtn:SetAnchor(LEFT, title, RIGHT, ICON_GAP + 41, HUD_SCROLL_OFFSET_Y)
    scrollBtn:SetMouseEnabled(true)

    local scrollIcon = wm:CreateControl("LootWatch_Scroll_Icon", scrollBtn, CT_TEXTURE)
    scrollIcon:SetDimensions(18, 18)
    scrollIcon:SetAnchor(CENTER, scrollBtn, CENTER, 0, 0)
    scrollIcon:SetTexture("/LootWatch/Icons/history.dds")
    scrollIcon:SetMouseEnabled(false)

    scrollBtn:SetHandler("OnMouseEnter", function(control)
        UpdateScrollVisual(true)
        local text = LW.historyOpen and L("hideHistory") or L("showHistory")
        ZO_Tooltips_ShowTextTooltip(control, TOP, text)
    end)

    scrollBtn:SetHandler("OnMouseExit", function()
        UpdateScrollVisual(false)
        ZO_Tooltips_HideTextTooltip()
    end)

    scrollBtn:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
            ZO_Tooltips_HideTextTooltip()
            ToggleHistoryPopup()
        end
    end)

    local boldBtn = wm:CreateControl("LootWatch_BoldBtn", topLevel, CT_CONTROL)
    boldBtn:SetDimensions(HUD_BTN_DIM, HUD_BTN_DIM)
    boldBtn:SetAnchor(TOPRIGHT, topLevel, TOPRIGHT, HUD_BTN_RIGHT_OFFSET, HUD_TOP_MARGIN)
    boldBtn:SetMouseEnabled(false)

    local boldBtnIcon = wm:CreateControl("LootWatch_BoldBtn_Icon", boldBtn, CT_TEXTURE)
    boldBtnIcon:SetDimensions(HUD_BTN_DIM, HUD_BTN_DIM)
    boldBtnIcon:SetAnchor(CENTER, boldBtn, CENTER, 0, 0)
    boldBtnIcon:SetTexture("/LootWatch/Icons/bold.dds")
    boldBtnIcon:SetMouseEnabled(false)

    local boldBtnHit = wm:CreateControl("LootWatch_BoldBtn_Hit", boldBtn, CT_BUTTON)
    boldBtnHit:SetAnchorFill(boldBtn)
    boldBtnHit:SetMouseEnabled(true)
    if SOUNDS and SOUNDS.DEFAULT_CLICK then
        boldBtnHit:SetClickSound(SOUNDS.DEFAULT_CLICK)
    end

    local function OnBoldToggleClick()
        ToggleHudBold()
        local stateStr = GetToggleState(LW.sv and LW.sv.hudBold)
        ZO_Tooltips_ShowTextTooltip(boldBtn, TOP, L("boldTip", stateStr))
    end

    boldBtnHit:SetHandler("OnMouseEnter", function()
        UpdateBoldButtonVisual(true)
        local stateStr = GetToggleState(LW.sv and LW.sv.hudBold)
        ZO_Tooltips_ShowTextTooltip(boldBtn, TOP, L("boldTip", stateStr))
    end)

    boldBtnHit:SetHandler("OnMouseExit", function()
        UpdateBoldButtonVisual(false)
        ZO_Tooltips_HideTextTooltip()
    end)

    boldBtnHit:SetHandler("OnClicked", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            OnBoldToggleClick()
        end
    end)

    local initFont = ResolveHudFontName(GetEffectiveHudFontSize(), LW.sv and LW.sv.hudBold)

    local fenceLabel = wm:CreateControl("LootWatch_HUD_Fence", topLevel, CT_LABEL)
    fenceLabel:SetFont(initFont)
    fenceLabel:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 8)

    local launderLabel = wm:CreateControl("LootWatch_HUD_Launder", topLevel, CT_LABEL)
    launderLabel:SetFont(initFont)
    launderLabel:SetAnchor(TOPLEFT, fenceLabel, BOTTOMLEFT, 0, 4)

    local bagLabel = wm:CreateControl("LootWatch_HUD_Bag", topLevel, CT_LABEL)
    bagLabel:SetFont(initFont)
    bagLabel:SetAnchor(TOPLEFT, launderLabel, BOTTOMLEFT, 0, 4)

    local filterLabel = wm:CreateControl("LootWatch_HUD_Filter", topLevel, CT_LABEL)
    filterLabel:SetFont(initFont)
    filterLabel:SetAnchor(TOPLEFT, bagLabel, BOTTOMLEFT, 0, 4)

    local trashedParenLabel = wm:CreateControl("LootWatch_HUD_TrashedParen", topLevel, CT_LABEL)
    trashedParenLabel:SetFont(initFont)
    trashedParenLabel:SetAnchor(LEFT, filterLabel, RIGHT, 7, 0)

    local resetBtn = wm:CreateControl("LootWatch_ResetTrashedBtn", topLevel, CT_CONTROL)
    resetBtn:SetDimensions(HUD_BTN_DIM, HUD_BTN_DIM)
    resetBtn:SetAnchor(TOPRIGHT, topLevel, TOPRIGHT, HUD_BTN_RIGHT_OFFSET, 110)
    resetBtn:SetMouseEnabled(false)

    local resetBtnIcon = wm:CreateControl("LootWatch_ResetTrashedBtn_Icon", resetBtn, CT_TEXTURE)
    resetBtnIcon:SetDimensions(HUD_BTN_DIM, HUD_BTN_DIM)
    resetBtnIcon:SetAnchor(CENTER, resetBtn, CENTER, 0, 0)
    resetBtnIcon:SetTexture("/LootWatch/Icons/reset.dds")
    resetBtnIcon:SetMouseEnabled(false)

    local resetBtnHit = wm:CreateControl("LootWatch_ResetTrashedBtn_Hit", resetBtn, CT_BUTTON)
    resetBtnHit:SetAnchorFill(resetBtn)
    resetBtnHit:SetMouseEnabled(true)
    if SOUNDS and SOUNDS.DEFAULT_CLICK then
        resetBtnHit:SetClickSound(SOUNDS.DEFAULT_CLICK)
    end

    local function OnResetClick()
        ResetTrashedCounterOnly()
        UpdateHud()
        ZO_Tooltips_HideTextTooltip()
    end

    resetBtnHit:SetHandler("OnMouseEnter", function()
        UpdateResetButtonVisual(true)
        ZO_Tooltips_ShowTextTooltip(resetBtn, TOP, L("resetTrashed"))
    end)

    resetBtnHit:SetHandler("OnMouseExit", function()
        UpdateResetButtonVisual(false)
        ZO_Tooltips_HideTextTooltip()
    end)

    resetBtnHit:SetHandler("OnClicked", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            OnResetClick()
        end
    end)

    LW.hudControl = topLevel
    LW.hudTitle = title
    LW.boldBtn = boldBtn
    LW.boldBtnHit = boldBtnHit
    LW.boldBtnIcon = boldBtnIcon
    LW.hudLock = hudLock
    LW.settingsBtn = settingsBtn
    LW.gearIcon = gearIcon
    LW.scrollBtn = scrollBtn
    LW.scrollIcon = scrollIcon
    LW.labelFence = fenceLabel
    LW.labelLaunder = launderLabel
    LW.labelBagValue = bagLabel
    LW.labelFilter = filterLabel
    LW.labelTrashedParen = trashedParenLabel
    LW.resetTrashedBtn = resetBtn
    LW.resetTrashedHit = resetBtnHit
    LW.resetTrashedIcon = resetBtnIcon
    LW.hudResizeHandles = CreateWindowResizeHandles(
        topLevel,
        function() return LW.sv and LW.sv.locked end,
        HUD_MIN_W,
        HUD_MIN_H,
        HUD_MAX_W,
        HUD_MAX_H,
        function()
            LW.sv.hud.autoFit = false
            FitHudToContent()
        end,
        SaveHud,
        ADDON_NAME .. "_HudResizeLoop",
        "_hudResize"
    )
    SetResizeHandlesLocked(LW.hudResizeHandles, LW.sv.locked)

    UpdateHud()
    if centerDefaultPosition then
        local screenW, screenH = GetScreenDimensions()
        local width, height = topLevel:GetDimensions()
        topLevel:ClearAnchors()
        topLevel:SetAnchor(
            TOPLEFT,
            GuiRoot,
            TOPLEFT,
            math.floor(math.max(0, (screenW - width) / 2)),
            math.floor(math.max(0, (screenH - height) / 2))
        )
        SaveHud()
    end
end

local function HasItemFilterType(bagId, slotIndex, targetFilter)
    if type(GetItemFilterTypeInfo) ~= "function" then return false end
    local ok, f1, f2, f3, f4, f5 = pcall(GetItemFilterTypeInfo, bagId, slotIndex)
    if not ok then return false end
    return f1 == targetFilter or f2 == targetFilter or f3 == targetFilter or f4 == targetFilter or f5 == targetFilter
end

local function IsGearItem(bagId, slotIndex, itemType)
    if itemType == ITEMTYPE_ARMOR
        or itemType == ITEMTYPE_WEAPON
        or itemType == ITEMTYPE_DISGUISE
        or itemType == ITEMTYPE_GLYPH_ARMOR
        or itemType == ITEMTYPE_GLYPH_WEAPON
        or itemType == ITEMTYPE_GLYPH_JEWELRY
    then
        return true
    end

    if HasItemFilterType(bagId, slotIndex, ITEMFILTERTYPE_ARMOR)
        or HasItemFilterType(bagId, slotIndex, ITEMFILTERTYPE_WEAPONS)
        or HasItemFilterType(bagId, slotIndex, ITEMFILTERTYPE_JEWELRY)
    then
        return true
    end

    return false
end

local function IsItemProtected(bagId, slotIndex, quality)
    if type(IsItemPlayerLocked) ~= "function" then
        return true, "historyReasonLockUnknown"
    end

    local okLocked, isLocked = pcall(IsItemPlayerLocked, bagId, slotIndex)
    if not okLocked then
        return true, "historyReasonLockUnknown"
    end
    if isLocked then
        return true, "historyReasonLocked"
    end

    if type(GetItemType) ~= "function" then
        return true, "historyReasonTypeUnknown"
    end

    local okType, itemType = pcall(GetItemType, bagId, slotIndex)
    if not okType or not itemType then
        return true, "historyReasonTypeUnknown"
    end

    if ALWAYS_PROTECTED_TYPES[itemType] then
        return true, "historyReasonProtected"
    end

    if itemType == ITEMTYPE_FOOD or itemType == ITEMTYPE_DRINK then
        return not (LW.sv and LW.sv.destroyFoodAndDrink == true), "historyReasonFood"
    end

    if itemType == ITEMTYPE_POTION or itemType == ITEMTYPE_POISON then
        return not (LW.sv and LW.sv.destroyPotionsAndPoisons == true), "historyReasonPotions"
    end

    if IsGearItem(bagId, slotIndex, itemType) then
        local gearQualities = LW.sv and LW.sv.destroyGearQualities
        return not (gearQualities and gearQualities[quality] == true), "historyReasonGear"
    end

    if itemType == ITEMTYPE_INGREDIENT
        or itemType == ITEMTYPE_LURE
        or itemType == ITEMTYPE_STYLE_MATERIAL
        or itemType == ITEMTYPE_RAW_MATERIAL
        or itemType == ITEMTYPE_REAGENT
        or itemType == ITEMTYPE_POTION_BASE
        or itemType == ITEMTYPE_POISON_BASE
        or itemType == ITEMTYPE_FURNISHING_MATERIAL
        or itemType == ITEMTYPE_ENCHANTING_RUNE_ASPECT
        or itemType == ITEMTYPE_ENCHANTING_RUNE_ESSENCE
        or itemType == ITEMTYPE_ENCHANTING_RUNE_POTENCY
        or itemType == ITEMTYPE_ARMOR_TRAIT
        or itemType == ITEMTYPE_WEAPON_TRAIT
        or itemType == ITEMTYPE_JEWELRY_TRAIT
        or itemType == ITEMTYPE_JEWELRY_RAW_TRAIT
    then
        return not (LW.sv and LW.sv.destroyIngredients == true), "historyReasonIngredients"
    end

    if HasItemFilterType(bagId, slotIndex, ITEMFILTERTYPE_CRAFTING) then
        return not (LW.sv and LW.sv.destroyIngredients == true), "historyReasonIngredients"
    end

    return false
end

local function ReadInventorySlotSnapshot(slotIndex)
    local link = ""
    if type(GetItemLink) == "function" then
        local okLink, itemLink = pcall(GetItemLink, BAG_BACKPACK, slotIndex)
        if okLink and type(itemLink) == "string" then
            link = itemLink
        end
    end

    local stackCount = nil
    if type(GetSlotStackSize) == "function" then
        local okCount, count = pcall(GetSlotStackSize, BAG_BACKPACK, slotIndex)
        if okCount and type(count) == "number" and count >= 0 then
            stackCount = count
        end
    end

    return {
        link = link,
        stackCount = stackCount,
    }
end

local function InitializeInventorySlotSnapshots()
    LW._inventorySlotSnapshots = {}
    for slotIndex = 0, GetBackpackSlotCount() - 1 do
        LW._inventorySlotSnapshots[slotIndex] = ReadInventorySlotSnapshot(slotIndex)
    end
    LW._inventorySnapshotsReady = true
end

local function GetLootedStolenItemHistoryValue(bagId, slotIndex, itemLink, stackCountChange)
    local count = (type(stackCountChange) == "number" and stackCountChange > 0) and math.floor(stackCountChange + 0.5) or 1
    local slotStack = 1
    if type(GetSlotStackSize) == "function" then
        local okCnt, cnt = pcall(GetSlotStackSize, bagId, slotIndex)
        if okCnt and type(cnt) == "number" and cnt > 0 then
            slotStack = cnt
        end
    end

    local fenceVal = GetSafeStolenFenceSellValue(bagId, slotIndex, itemLink)
    if type(fenceVal) == "number" and fenceVal > 0 then
        return math.floor(((fenceVal / slotStack) * count) + 0.5)
    end

    local baseVal = GetSafeSlotSellValue(bagId, slotIndex, itemLink)
    if type(baseVal) == "number" and baseVal > 0 then
        return math.floor(((baseVal / slotStack) * count) + 0.5)
    end

    return 0
end

local function TryAutoDestroyStolenItem(bagId, slotIndex, stackCountChange, mayDestroy)
    if bagId ~= BAG_BACKPACK then return end

    local okStolen, isStolen = pcall(IsItemStolen, bagId, slotIndex)
    if not okStolen or isStolen ~= true then return end

    local okLink, itemLink = pcall(GetItemLink, bagId, slotIndex)
    local linkStr = (okLink and type(itemLink) == "string" and itemLink ~= "") and itemLink or "Item"

    if not LW.sv or LW.sv.enabled ~= true then
        RecordHistoryItem(linkStr, GetLootedStolenItemHistoryValue(bagId, slotIndex, itemLink, stackCountChange),
            false, { key = "historyReasonDisabled" })
        return
    end

    local okQual, rawQuality = pcall(GetItemFunctionalQuality, bagId, slotIndex)
    if not okQual then
        RecordHistoryItem(linkStr, GetLootedStolenItemHistoryValue(bagId, slotIndex, itemLink, stackCountChange),
            false, { key = "historyReasonQualityUnknown" })
        return
    end
    local quality = NormalizeQuality(rawQuality)

    local protected, protectionReason = IsItemProtected(bagId, slotIndex, quality)
    if protected then
        RecordHistoryItem(linkStr, GetLootedStolenItemHistoryValue(bagId, slotIndex, itemLink, stackCountChange),
            false, { key = protectionReason, quality = quality })
        return
    end

    local okType, itemType = pcall(GetItemType, bagId, slotIndex)
    local isGear = okType and IsGearItem(bagId, slotIndex, itemType)
    if not isGear and not (LW.sv.qualities and LW.sv.qualities[quality] == true) then
        RecordHistoryItem(linkStr, GetLootedStolenItemHistoryValue(bagId, slotIndex, itemLink, stackCountChange),
            false, { key = "historyReasonQuality", quality = quality })
        return
    end

    local thresholdValue = GetSafeSlotSellValue(bagId, slotIndex, itemLink)
    local maxGoldValue = LW.sv.maxGoldValue
    if type(thresholdValue) ~= "number" or thresholdValue <= 0
        or type(maxGoldValue) ~= "number" or maxGoldValue < 0
    then
        local reasonKey = (type(thresholdValue) ~= "number" or thresholdValue <= 0)
            and "historyReasonValue" or "historyReasonLimit"
        RecordHistoryItem(linkStr, GetLootedStolenItemHistoryValue(bagId, slotIndex, itemLink, stackCountChange),
            false, { key = reasonKey })
        return
    end

    if thresholdValue <= maxGoldValue then
        if mayDestroy ~= false and type(DestroyItem) == "function" then
            local historyValue = GetSafeStolenFenceSellValue(bagId, slotIndex, itemLink)
            if type(historyValue) ~= "number" or historyValue <= 0 then
                historyValue = thresholdValue
            end
            DestroyItem(bagId, slotIndex)
            LW.sv.destroyedCount = (LW.sv.destroyedCount or 0) + 1
            RecordTrashedItem(linkStr, historyValue, {
                key = "historyReasonDestroyed", value = thresholdValue, limit = maxGoldValue,
                quality = quality, isGear = isGear,
            })
            ScheduleHudUpdate(120)
            return
        end
    end

    local reason
    if thresholdValue > maxGoldValue then
        reason = {
            key = "historyReasonGold", value = thresholdValue, limit = maxGoldValue,
            quality = quality, isGear = isGear,
        }
    elseif mayDestroy == false then
        reason = { key = "historyReasonStack" }
    else
        reason = { key = "historyReasonUnavailable" }
    end
    RecordHistoryItem(linkStr, GetLootedStolenItemHistoryValue(bagId, slotIndex, itemLink, stackCountChange), false, reason)
end

local function GetLootNotificationCategory(itemLink)
    if type(GetItemLinkItemType) ~= "function" then return nil end
    local okItemType, itemType = pcall(GetItemLinkItemType, itemLink)
    if not okItemType then return nil end

    if itemType == ITEMTYPE_RACIAL_STYLE_MOTIF then
        return "motif"
    end
    if itemType == ITEMTYPE_FURNISHING then
        return "furnishing"
    end
    if itemType ~= ITEMTYPE_RECIPE then
        return nil
    end

    if type(GetItemLinkRecipeResultItemLink) == "function" then
        local okResult, resultLink = pcall(GetItemLinkRecipeResultItemLink, itemLink)
        if okResult and type(resultLink) == "string" and resultLink ~= ""
            and type(GetItemLinkItemType) == "function"
        then
            local okResultType, resultType = pcall(GetItemLinkItemType, resultLink)
            if okResultType and resultType == ITEMTYPE_FURNISHING then
                return "furnishingPlan"
            end
        end
    end

    return "recipe"
end

local function QueueStolenLootNotification(bagId, slotIndex, itemLink, quantity)
    if not LW.sv or not LW.lootNotificationWin or type(IsItemStolen) ~= "function" then return end

    local okStolen, isStolen = pcall(IsItemStolen, bagId, slotIndex)
    if not okStolen or not isStolen then return end

    local categoryKey = GetLootNotificationCategory(itemLink)
    if not categoryKey then return end

    local minimumQuality = LW.sv.notificationMinQuality[categoryKey]
    if type(minimumQuality) ~= "number" or minimumQuality < 0 then return end

    if type(GetItemFunctionalQuality) ~= "function" then return end
    local okQuality, quality = pcall(GetItemFunctionalQuality, bagId, slotIndex)
    if not okQuality or type(quality) ~= "number" then return end
    quality = NormalizeQuality(quality)
    if quality < minimumQuality then return end

    local itemName = itemLink
    if type(GetItemLinkName) == "function" then
        local okName, name = pcall(GetItemLinkName, itemLink)
        if okName and type(name) == "string" and name ~= "" then
            itemName = name
        end
    end

    table.insert(LW._lootNotificationQueue, {
        categoryKey = categoryKey,
        itemLink = itemLink,
        itemName = itemName,
        quality = quality,
        quantity = type(quantity) == "number" and math.max(1, math.floor(quantity)) or 1,
    })

    if not LW._lootNotificationActive then
        ShowNextLootNotification()
    end
end

local function OnLootNotificationInventorySlotUpdate(eventCode, bagId, slotIndex, isNewItem, itemSoundCategory, inventoryUpdateReason, stackCountChange)
    if bagId ~= BAG_BACKPACK or not isNewItem
        or type(stackCountChange) ~= "number" or stackCountChange <= 0
    then
        return
    end

    local snapshot = ReadInventorySlotSnapshot(slotIndex)
    if snapshot.link == "" or type(snapshot.stackCount) ~= "number" or snapshot.stackCount <= 0 then return end

    local expectedLink = snapshot.link
    local expectedStackCount = snapshot.stackCount
    zo_callLater(function()
        local latestSnapshot = ReadInventorySlotSnapshot(slotIndex)
        if latestSnapshot.link ~= expectedLink or latestSnapshot.stackCount ~= expectedStackCount then return end
        QueueStolenLootNotification(bagId, slotIndex, expectedLink, stackCountChange)
    end, 100)
end

local function OnInventorySlotUpdate(eventCode, bagId, slotIndex, isNewItem, itemSoundCategory, inventoryUpdateReason, stackCountChange)
    if bagId ~= BAG_BACKPACK then return end

    ScheduleHudUpdate(120)

    local previousSnapshot = LW._inventorySlotSnapshots[slotIndex]
    local currentSnapshot = ReadInventorySlotSnapshot(slotIndex)
    LW._inventorySlotSnapshots[slotIndex] = currentSnapshot

    if not isNewItem or type(stackCountChange) ~= "number" or stackCountChange <= 0
        or not LW.sv or not LW._inventorySnapshotsReady
    then
        return
    end
    if currentSnapshot.link == "" or type(currentSnapshot.stackCount) ~= "number" or currentSnapshot.stackCount <= 0 then return end
    local mayDestroy = not (previousSnapshot and previousSnapshot.link == currentSnapshot.link)

    local expectedLink = currentSnapshot.link
    local expectedStackCount = currentSnapshot.stackCount
    zo_callLater(function()
        local latestSnapshot = ReadInventorySlotSnapshot(slotIndex)
        if latestSnapshot.link ~= expectedLink or latestSnapshot.stackCount ~= expectedStackCount then return end
        TryAutoDestroyStolenItem(bagId, slotIndex, stackCountChange, mayDestroy)
    end, 100)
end

local function EnsureSavedVarsIntegrity()
    if not LW.sv then return end

    if type(LW.sv.enabled) ~= "boolean" then
        LW.sv.enabled = DEFAULTS.enabled
    end

    if type(LW.sv.historyInfoEnabled) ~= "boolean" then
        LW.sv.historyInfoEnabled = DEFAULTS.historyInfoEnabled
    end

    if type(LW.sv.hudBold) ~= "boolean" then
        LW.sv.hudBold = DEFAULTS.hudBold
    end

    LW.sv.hudFontSize = ClampFontSize(LW.sv.hudFontSize, HUD_DEFAULT_FONT_SIZE)
    LW.sv.historyFontSize = ClampFontSize(LW.sv.historyFontSize, HISTORY_DEFAULT_FONT_SIZE)
    LW.sv.chanceFontSize = ClampFontSize(LW.sv.chanceFontSize, CHANCE_DEFAULT_FONT_SIZE)
    LW.sv.bountyFontSize = ClampFontSize(LW.sv.bountyFontSize, BOUNTY_DEFAULT_FONT_SIZE)
    if type(LW.sv.notificationFontSize) ~= "number" then
        LW.sv.notificationFontSize = NOTIFICATION_DEFAULT_FONT_SIZE
    end
    LW.sv.notificationFontSize = zo_clamp(
        math.floor(LW.sv.notificationFontSize + 0.5),
        HUD_FONT_MIN,
        HUD_FONT_MAX
    )
    if type(LW.sv.notificationDuration) ~= "number" then
        LW.sv.notificationDuration = NOTIFICATION_DEFAULT_DURATION
    end
    LW.sv.notificationDuration = zo_clamp(
        math.floor(LW.sv.notificationDuration + 0.5),
        5,
        20
    )
    if type(LW.sv.notificationMinQuality) ~= "table" then
        LW.sv.notificationMinQuality = {}
    end
    for _, category in ipairs(NOTIFICATION_CATEGORIES) do
        local value = LW.sv.notificationMinQuality[category.key]
        local option = GetNotificationQualityOption(value)
        if type(value) ~= "number" or option.value ~= value then
            LW.sv.notificationMinQuality[category.key] = DEFAULTS.notificationMinQuality[category.key]
        end
    end

    if type(LW.sv.maxGoldValue) ~= "number" then
        LW.sv.maxGoldValue = DEFAULTS.maxGoldValue
    else
        LW.sv.maxGoldValue = zo_clamp(math.floor(LW.sv.maxGoldValue + 0.5), 0, 1000)
    end

    if type(LW.sv.historyOpen) ~= "boolean" then
        LW.sv.historyOpen = DEFAULTS.historyOpen
    end
    LW.historyOpen = LW.sv.historyOpen

    if type(LW.sv.chanceEnabled) ~= "boolean" then
        LW.sv.chanceEnabled = DEFAULTS.chanceEnabled
    end

    if type(LW.sv.chanceLocked) ~= "boolean" then
        LW.sv.chanceLocked = DEFAULTS.chanceLocked
    end

    if type(LW.sv.bountyEnabled) ~= "boolean" then
        LW.sv.bountyEnabled = DEFAULTS.bountyEnabled
    end

    if type(LW.sv.bountyLocked) ~= "boolean" then
        LW.sv.bountyLocked = DEFAULTS.bountyLocked
    end

    if type(LW.sv.destroyGearQualities) ~= "table" then
        LW.sv.destroyGearQualities = {}
        for k, v in pairs(DEFAULTS.destroyGearQualities) do
            LW.sv.destroyGearQualities[k] = v
        end
    end
    for quality, default in pairs(DEFAULTS.destroyGearQualities) do
        if type(LW.sv.destroyGearQualities[quality]) ~= "boolean" then
            LW.sv.destroyGearQualities[quality] = default
        end
    end

    if LW.sv.destroyIngredients == nil and type(LW.sv.protectIngredients) == "boolean" then
        LW.sv.destroyIngredients = not LW.sv.protectIngredients
    elseif type(LW.sv.destroyIngredients) ~= "boolean" then
        LW.sv.destroyIngredients = DEFAULTS.destroyIngredients
    end

    if LW.sv.destroyFoodAndDrink == nil and type(LW.sv.protectFoodAndDrink) == "boolean" then
        LW.sv.destroyFoodAndDrink = not LW.sv.protectFoodAndDrink
    elseif type(LW.sv.destroyFoodAndDrink) ~= "boolean" then
        LW.sv.destroyFoodAndDrink = DEFAULTS.destroyFoodAndDrink
    end

    if type(LW.sv.destroyPotionsAndPoisons) ~= "boolean" then
        LW.sv.destroyPotionsAndPoisons = DEFAULTS.destroyPotionsAndPoisons
    end

    if type(LW.sv.destroyedCount) ~= "number" then
        LW.sv.destroyedCount = DEFAULTS.destroyedCount
    end
    if type(LW.sv.trashedHistory) ~= "table" then
        LW.sv.trashedHistory = {}
    end
    if type(LW.sv.qualities) ~= "table" then
        LW.sv.qualities = {}
        for k, v in pairs(DEFAULTS.qualities) do
            LW.sv.qualities[k] = v
        end
    end
    for quality, default in pairs(DEFAULTS.qualities) do
        if type(LW.sv.qualities[quality]) ~= "boolean" then
            LW.sv.qualities[quality] = default
        end
    end
    if type(LW.sv.hud) ~= "table" then
        LW.sv.hud = {}
        for k, v in pairs(DEFAULTS.hud) do
            LW.sv.hud[k] = v
        end
    end
    for k, v in pairs(DEFAULTS.hud) do
        if LW.sv.hud[k] == nil then
            LW.sv.hud[k] = v
        end
    end
    if type(LW.sv.hud.autoFit) ~= "boolean" then
        LW.sv.hud.autoFit = DEFAULTS.hud.autoFit
    end
    if type(LW.sv.hud.fitWidth) ~= "number" or LW.sv.hud.fitWidth <= 0 then
        LW.sv.hud.fitWidth = type(LW.sv.hud.width) == "number" and LW.sv.hud.width > 0
            and LW.sv.hud.width or DEFAULTS.hud.fitWidth
    end
    if type(LW.sv.hud.fitHeight) ~= "number" or LW.sv.hud.fitHeight <= 0 then
        LW.sv.hud.fitHeight = type(LW.sv.hud.height) == "number" and LW.sv.hud.height > 0
            and LW.sv.hud.height or DEFAULTS.hud.fitHeight
    end
    if type(LW.sv.historyWin) ~= "table" then
        LW.sv.historyWin = {}
        for k, v in pairs(DEFAULTS.historyWin) do
            LW.sv.historyWin[k] = v
        end
    end
    if type(LW.sv.chanceWin) ~= "table" then
        LW.sv.chanceWin = {}
        for k, v in pairs(DEFAULTS.chanceWin) do
            LW.sv.chanceWin[k] = v
        end
    end
    if type(LW.sv.bountyWin) ~= "table" then
        LW.sv.bountyWin = {}
        for k, v in pairs(DEFAULTS.bountyWin) do
            LW.sv.bountyWin[k] = v
        end
    end
    if type(LW.sv.notificationWin) ~= "table" then
        LW.sv.notificationWin = {}
    end
    if type(LW.sv.notificationPreviewWin) ~= "table" then
        LW.sv.notificationPreviewWin = {}
    end
    if type(LW.sv.notificationSettingsWin) ~= "table" then
        LW.sv.notificationSettingsWin = {}
    end
    local validLanguage = false
    for _, language in ipairs(LANGUAGE_OPTIONS) do
        if LW.sv.language == language.id then
            validLanguage = true
            break
        end
    end
    if not validLanguage then
        LW.sv.language = DEFAULTS.language
    end
end

local function ResolveLocalizedOptionText(value)
    if type(value) == "function" then
        return value()
    end
    return value
end

local function RefreshLocalizedOptionControls()
    local panel = LW.panel
    if not panel or type(panel.controlsToRefresh) ~= "table" then return end

    for _, control in ipairs(panel.controlsToRefresh) do
        local data = control.data
        if type(data) == "table" then
            local label = control.header or control.label
            if label and data.name ~= nil then
                label:SetText(ResolveLocalizedOptionText(data.name))
            end

            if data.tooltip ~= nil then
                local tooltipControl = control.header or control
                local tooltipData = tooltipControl.data or data
                tooltipData.tooltipText = ResolveLocalizedOptionText(data.tooltip)
            end

            if control.checkedText ~= nil and control.uncheckedText ~= nil then
                local toggleLabels = TOGGLE_LABELS[LW.sv.language] or TOGGLE_LABELS.en
                control.checkedText = toggleLabels.on
                control.uncheckedText = toggleLabels.off
                if control.checkbox then
                    control.checkbox:SetText(control.value and toggleLabels.on or toggleLabels.off)
                end
            end
        end
    end
end

local function RefreshLocalizedUI()
    if LW.languageSelectorLabel then
        LW.languageSelectorLabel:SetText(L("language"))
    end
    if LW.languageSelectorButtonLabel then
        for _, language in ipairs(LANGUAGE_OPTIONS) do
            if LW.sv.language == language.id then
                LW.languageSelectorButtonLabel:SetText(language.name)
                break
            end
        end
    end

    if LW.historyHeader then
        LW.historyHeader:SetText(MATTE_GOLD_HEX .. L("historyTitle") .. "|r")
    end
    if LW.notificationSettingsRowLabel then
        LW.notificationSettingsRowLabel:SetText(L("lootNotification"))
    end
    if LW.notificationSettingsRowButtonLabel then
        LW.notificationSettingsRowButtonLabel:SetText(MATTE_GOLD_HEX .. L("configureLootNotification") .. "|r")
    end
    if LW.notificationSettingsHeader then
        LW.notificationSettingsHeader:SetText(MATTE_GOLD_HEX .. L("lootNotifications") .. "|r")
    end
    if LW.notificationSettingsDescription then
        LW.notificationSettingsDescription:SetText(L("chooseAlerts"))
    end
    for key, label in pairs(LW.notificationCategoryLabels) do
        local category
        for _, candidate in ipairs(NOTIFICATION_CATEGORIES) do
            if candidate.key == key then
                category = candidate
                break
            end
        end
        if category then
            label:SetText(L(category.nameKey))
        end
    end
    if LW.notificationFontTitleLabel then
        LW.notificationFontTitleLabel:SetText(L("notificationFont"))
    end
    if LW.notificationDurationTitleLabel then
        LW.notificationDurationTitleLabel:SetText(L("displayTime"))
    end
    if LW.notificationDurationValueLabel then
        LW.notificationDurationValueLabel:SetText(tostring(LW.sv.notificationDuration) .. L("secondsSuffix"))
    end
    if LW.notificationPreviewLabel then
        LW.notificationPreviewLabel:SetText(MATTE_GOLD_HEX .. L("preview") .. "|r")
    end
    for _, row in ipairs(LW.lootPreviewRows) do
        if row.categoryLabel then
            row.categoryLabel:SetText(MATTE_WHITE_HEX .. string.upper(L(row.categoryKey)) .. "|r")
        end
        if row.itemLabel then
            row.itemLabel:SetText(row.qualityColor .. L(row.sampleNameKey) .. "|r")
        end
    end
    if LW.lootNotificationCategoryLabel and LW._lootNotificationCurrentCategoryKey then
        local categoryName = L("valuableItem")
        for _, category in ipairs(NOTIFICATION_CATEGORIES) do
            if category.key == LW._lootNotificationCurrentCategoryKey then
                categoryName = L(category.nameKey)
                break
            end
        end
        LW.lootNotificationCategoryLabel:SetText(MATTE_WHITE_HEX .. string.upper(categoryName) .. "|r")
    end

    UpdateHud()
    UpdateBountyWindow()
    RefreshHistoryPopup()
    UpdateNotificationSettingsDisplay()
    if type(ZO_Tooltips_HideTextTooltip) == "function" then
        ZO_Tooltips_HideTextTooltip()
    end
    local LAM2 = LibAddonMenu2
    if LAM2 and LW.panel and type(LAM2.RefreshAddonPanel) == "function" then
        LAM2:RefreshAddonPanel("LootWatchOptionsPanel")
    elseif CALLBACK_MANAGER and type(CALLBACK_MANAGER.FireCallbacks) == "function" and LW.panel then
        CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", LW.panel)
    end
    RefreshLocalizedOptionControls()
end

local function RegisterSettingsMenu()
    local LAM2 = LibAddonMenu2
    if not LAM2 then return end

    local panelData = {
        type = "panel",
        name = "LootWatch",
        displayName = "|cF5C542LootWatch|r",
        author = "Zostrich",
        version = ADDON_VERSION,
        registerForRefresh = true,
        registerForDefaults = true,
    }

    LW.panel = LAM2:RegisterAddonPanel("LootWatchOptionsPanel", panelData)

    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(panel)
        if panel == LW.panel then
            LW.settingsOpen = true
            UpdateSettingsVisual(false)
            RefreshLocalizedOptionControls()
        end
        zo_callLater(function()
            if RefreshOverlayVisibility then
                RefreshOverlayVisibility()
            end
        end, 25)
    end)

    CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", function(panel)
        if panel == LW.panel then
            LW.settingsOpen = false
            UpdateSettingsVisual(false)
            ActivateCursorPulse()
            CloseNotificationSettingsPopup()
            if LW.languagePopup then
                LW.languagePopup:SetHidden(true)
            end
        end
        zo_callLater(function()
            if RefreshOverlayVisibility then
                RefreshOverlayVisibility()
            end
        end, 25)
    end)

    local function LocalizedOption(key)
        return function() return L(key) end
    end

    local function QualityOptionName(key, isGear)
        return function()
            return L(isGear and "destroyGear" or "destroyQuality", L(key))
        end
    end

    local function QualityOptionTooltip(key, color, isGear)
        return function()
            local quality = color .. L(key)
            if key == "qualityNameWhite" then
                quality = quality .. " " .. L("normalTrash")
            end
            quality = quality .. "|r"
            local stolen = MATTE_RED_HEX .. L("stolen") .. "|r"
            return L(isGear and "gearDestroyTip" or "qualityDestroyTip", quality, stolen, quality, stolen)
        end
    end

    local optionsTable = {
        {
            type = "header",
            name = LocalizedOption("autoTrashHeader"),
        },
        {
            type = "custom",
            reference = "LootWatchLanguageSelector",
            width = "full",
            minHeight = 38,
            maxHeight = 38,
            createFunc = function(control)
                local wm = WINDOW_MANAGER
                local label = wm:CreateControl(nil, control, CT_LABEL)
                label:SetFont("ZoFontGameBold")
                label:SetAnchor(LEFT, control, LEFT, 0, 0)
                label:SetText(L("language"))
                label:SetMouseEnabled(false)

                local button = wm:CreateControl(nil, control, CT_CONTROL)
                local controlWidth = control:GetWidth()
                local buttonLeft = math.floor(controlWidth * 0.66)
                local buttonWidth = math.max(0, controlWidth - buttonLeft)
                button:SetDimensions(buttonWidth, 30)
                button:SetAnchor(LEFT, control, LEFT, buttonLeft, 0)
                button:SetMouseEnabled(true)

                local buttonBg = wm:CreateControl(nil, button, CT_BACKDROP)
                buttonBg:SetAnchorFill(button)
                buttonBg:SetCenterColor(0.035, 0.035, 0.04, 0.96)
                buttonBg:SetEdgeColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, 0.72)
                buttonBg:SetEdgeTexture("", 1, 1, 0)
                buttonBg:SetMouseEnabled(false)

                local buttonLabel = wm:CreateControl(nil, button, CT_LABEL)
                buttonLabel:SetFont("ZoFontGame")
                buttonLabel:SetAnchor(LEFT, button, LEFT, 12, 0)
                buttonLabel:SetAnchor(RIGHT, button, RIGHT, -34, 0)
                buttonLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
                buttonLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
                buttonLabel:SetMouseEnabled(false)

                local arrowLeft = wm:CreateControl(nil, button, CT_TEXTURE)
                arrowLeft:SetTexture("EsoUI/Art/Miscellaneous/white.dds")
                arrowLeft:SetDimensions(2, 8)
                arrowLeft:SetTextureRotation(-math.pi / 4)
                arrowLeft:SetAnchor(CENTER, button, RIGHT, -19, 1)
                arrowLeft:SetColor(0.94, 0.79, 0.35, 1)
                arrowLeft:SetMouseEnabled(false)

                local arrowRight = wm:CreateControl(nil, button, CT_TEXTURE)
                arrowRight:SetTexture("EsoUI/Art/Miscellaneous/white.dds")
                arrowRight:SetDimensions(2, 8)
                arrowRight:SetTextureRotation(math.pi / 4)
                arrowRight:SetAnchor(CENTER, button, RIGHT, -15, 1)
                arrowRight:SetColor(0.94, 0.79, 0.35, 1)
                arrowRight:SetMouseEnabled(false)

                local visibleRows = 4
                local rowHeight = 28
                local scrollOffset = 0
                local popup = wm:CreateTopLevelWindow("LootWatch_LanguagePopup")
                popup:SetClampedToScreen(true)
                popup:SetMouseEnabled(true)
                popup:SetDimensions(buttonWidth, visibleRows * rowHeight + 8)
                popup:SetHidden(true)
                if type(DT_HIGH) == "number" and type(popup.SetDrawTier) == "function" then
                    popup:SetDrawTier(DT_HIGH)
                end

                local popupBg = wm:CreateControl(nil, popup, CT_BACKDROP)
                popupBg:SetAnchorFill(popup)
                popupBg:SetCenterColor(0.035, 0.035, 0.04, 0.98)
                popupBg:SetEdgeColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, THEME_BORDER_A)
                popupBg:SetEdgeTexture("", 1, 1, 0)
                popupBg:SetMouseEnabled(false)

                local trackHeight = visibleRows * rowHeight - 8
                local scrollTrack = wm:CreateControl(nil, popup, CT_BUTTON)
                scrollTrack:SetDimensions(24, trackHeight)
                scrollTrack:SetAnchor(TOPRIGHT, popup, TOPRIGHT, -2, 4)
                scrollTrack:SetMouseEnabled(true)

                local scrollTrackBg = wm:CreateControl(nil, scrollTrack, CT_BACKDROP)
                scrollTrackBg:SetDimensions(3, trackHeight)
                scrollTrackBg:SetAnchor(CENTER, scrollTrack, CENTER, 0, 0)
                scrollTrackBg:SetCenterColor(0.01, 0.01, 0.015, 0.95)
                scrollTrackBg:SetEdgeColor(0.35, 0.32, 0.25, 0.75)
                scrollTrackBg:SetEdgeTexture("", 1, 1, 0)
                scrollTrackBg:SetMouseEnabled(false)

                local thumbHeight = math.max(24, math.floor(trackHeight * visibleRows / #LANGUAGE_OPTIONS))
                local scrollThumb = wm:CreateControl(nil, scrollTrack, CT_BACKDROP)
                scrollThumb:SetDimensions(5, thumbHeight)
                scrollThumb:SetCenterColor(0.88, 0.74, 0.28, 1)
                scrollThumb:SetEdgeColor(1, 0.9, 0.55, 1)
                scrollThumb:SetEdgeTexture("", 1, 1, 0)
                scrollThumb:SetMouseEnabled(false)

                local rows = {}
                local selectedGreen = { 0.2, 0.92, 0.38 }
                local isDraggingScroll = false
                local scrollDragOffset = 0
                local function RefreshRows()
                    for rowIndex, row in ipairs(rows) do
                        local option = LANGUAGE_OPTIONS[scrollOffset + rowIndex]
                        row.option = option
                        row.label:SetText(option and option.name or "")
                        row:SetHidden(option == nil)
                        local selected = option and LW.sv.language == option.id
                        local hovered = row.isHovered == true
                        row.label:SetFont("ZoFontGameBold")
                        if selected then
                            row.label:SetColor(0.82, 1, 0.86, 1)
                            row.bg:SetCenterColor(0.04, 0.2, 0.08, 1)
                        elseif hovered then
                            row.label:SetColor(1, 0.93, 0.68, 1)
                            row.bg:SetCenterColor(0.15, 0.12, 0.06, 1)
                        else
                            row.label:SetColor(0.9, 0.9, 0.9, 1)
                            row.bg:SetCenterColor(0.05, 0.05, 0.07, 0.95)
                        end
                        row.border:SetEdgeColor(
                            selected and selectedGreen[1] or (hovered and 1 or THEME_BORDER_R),
                            selected and selectedGreen[2] or (hovered and 0.85 or THEME_BORDER_G),
                            selected and selectedGreen[3] or (hovered and 0.35 or THEME_BORDER_B),
                            selected and 1 or (hovered and 0.9 or 0.45)
                        )
                    end
                    local maxOffset = math.max(0, #LANGUAGE_OPTIONS - visibleRows)
                    local travel = math.max(0, trackHeight - thumbHeight)
                    local thumbOffset = maxOffset > 0 and math.floor(travel * scrollOffset / maxOffset + 0.5) or 0
                    scrollThumb:ClearAnchors()
                    scrollThumb:SetAnchor(TOP, scrollTrack, TOP, 0, thumbOffset)
                end

                local scrollUpdateName = ADDON_NAME .. "_LanguageScrollDrag"
                local function UpdateScrollDrag()
                    if not isDraggingScroll then
                        EVENT_MANAGER:UnregisterForUpdate(scrollUpdateName)
                        return
                    end
                    if type(IsMouseButtonDown) == "function" and not IsMouseButtonDown(MOUSE_BUTTON_INDEX_LEFT) then
                        isDraggingScroll = false
                        EVENT_MANAGER:UnregisterForUpdate(scrollUpdateName)
                        return
                    end
                    local _, mouseY = ReadMousePos()
                    if type(mouseY) ~= "number" then return end
                    local trackTop = scrollTrack:GetTop()
                    local maxOffset = math.max(0, #LANGUAGE_OPTIONS - visibleRows)
                    local travel = math.max(0, trackHeight - thumbHeight)
                    if maxOffset <= 0 or travel <= 0 then return end
                    local thumbTop = zo_clamp(mouseY - trackTop - scrollDragOffset, 0, travel)
                    local nextOffset = zo_clamp(math.floor((thumbTop / travel) * maxOffset + 0.5), 0, maxOffset)
                    if nextOffset ~= scrollOffset then
                        scrollOffset = nextOffset
                        RefreshRows()
                    end
                end
                local function BeginScrollDrag()
                    local _, mouseY = ReadMousePos()
                    if type(mouseY) ~= "number" then return end
                    local trackTop = scrollTrack:GetTop()
                    local maxOffset = math.max(0, #LANGUAGE_OPTIONS - visibleRows)
                    local travel = math.max(0, trackHeight - thumbHeight)
                    local cursorY = mouseY - trackTop
                    local thumbTop = maxOffset > 0 and math.floor(travel * scrollOffset / maxOffset + 0.5) or 0
                    if cursorY >= thumbTop and cursorY <= thumbTop + thumbHeight then
                        scrollDragOffset = cursorY - thumbTop
                    else
                        scrollDragOffset = thumbHeight / 2
                    end
                    isDraggingScroll = true
                    EVENT_MANAGER:RegisterForUpdate(scrollUpdateName, 15, UpdateScrollDrag)
                    UpdateScrollDrag()
                end
                scrollTrack:SetHandler("OnMouseDown", function(_, mouseButton)
                    if mouseButton == MOUSE_BUTTON_INDEX_LEFT then
                        BeginScrollDrag()
                    end
                end)
                scrollTrack:SetHandler("OnMouseUp", function(_, mouseButton)
                    if mouseButton == MOUSE_BUTTON_INDEX_LEFT then
                        isDraggingScroll = false
                        EVENT_MANAGER:UnregisterForUpdate(scrollUpdateName)
                    end
                end)

                popup:SetHandler("OnMouseWheel", function(_, delta)
                    local maxOffset = math.max(0, #LANGUAGE_OPTIONS - visibleRows)
                    scrollOffset = zo_clamp(scrollOffset - delta, 0, maxOffset)
                    RefreshRows()
                end)
                popup:SetHandler("OnHide", function()
                    isDraggingScroll = false
                    EVENT_MANAGER:UnregisterForUpdate(scrollUpdateName)
                end)

                for rowIndex = 1, visibleRows do
                    local row = wm:CreateControl(nil, popup, CT_CONTROL)
                    row:SetDimensions(buttonWidth - 26, rowHeight - 2)
                    row:SetAnchor(TOPLEFT, popup, TOPLEFT, 4, 4 + (rowIndex - 1) * rowHeight)
                    row:SetMouseEnabled(true)

                    local rowBg = wm:CreateControl(nil, row, CT_BACKDROP)
                    rowBg:SetAnchorFill(row)
                    rowBg:SetCenterColor(0.05, 0.05, 0.07, 0.95)
                    rowBg:SetEdgeColor(0, 0, 0, 0)
                    rowBg:SetEdgeTexture("", 1, 1, 0)
                    rowBg:SetMouseEnabled(false)

                    local rowBorder = wm:CreateControl(nil, row, CT_BACKDROP)
                    rowBorder:SetAnchorFill(row)
                    rowBorder:SetCenterColor(0, 0, 0, 0)
                    rowBorder:SetEdgeColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, 0.45)
                    rowBorder:SetEdgeTexture("", 1, 1, 0)
                    rowBorder:SetMouseEnabled(false)

                    local rowLabel = wm:CreateControl(nil, row, CT_LABEL)
                    rowLabel:SetFont("ZoFontGameBold")
                    rowLabel:SetAnchor(LEFT, row, LEFT, 10, 0)
                    rowLabel:SetAnchor(RIGHT, row, RIGHT, -10, 0)
                    rowLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
                    rowLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
                    rowLabel:SetMouseEnabled(false)

                    row.bg = rowBg
                    row.border = rowBorder
                    row.label = rowLabel
                    row:SetHandler("OnMouseEnter", function()
                        row.isHovered = true
                        RefreshRows()
                    end)
                    row:SetHandler("OnMouseExit", function()
                        row.isHovered = false
                        RefreshRows()
                    end)
                    row:SetHandler("OnMouseWheel", function(_, delta)
                        local maxOffset = math.max(0, #LANGUAGE_OPTIONS - visibleRows)
                        scrollOffset = zo_clamp(scrollOffset - delta, 0, maxOffset)
                        RefreshRows()
                    end)
                    row:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
                        if upInside and mouseButton == MOUSE_BUTTON_INDEX_LEFT and row.option then
                            LW.sv.language = row.option.id
                            popup:SetHidden(true)
                            RefreshLocalizedUI()
                        end
                    end)
                    rows[rowIndex] = row
                end

                button:SetHandler("OnMouseEnter", function()
                    buttonBg:SetEdgeColor(1, 0.85, 0.35, 1)
                end)
                button:SetHandler("OnMouseExit", function()
                    buttonBg:SetEdgeColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, 0.72)
                end)
                button:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
                    if upInside and mouseButton == MOUSE_BUTTON_INDEX_LEFT then
                        local shouldShow = popup:IsHidden()
                        if shouldShow then
                            local currentButtonWidth = math.max(0, control:GetWidth() - math.floor(control:GetWidth() * 0.66))
                            button:SetWidth(currentButtonWidth)
                            popup:SetWidth(currentButtonWidth)
                            for _, row in ipairs(rows) do
                                row:SetWidth(math.max(0, currentButtonWidth - 26))
                            end
                            local selectedIndex = 1
                            for index, language in ipairs(LANGUAGE_OPTIONS) do
                                if LW.sv.language == language.id then
                                    selectedIndex = index
                                    break
                                end
                            end
                            local maxOffset = math.max(0, #LANGUAGE_OPTIONS - visibleRows)
                            scrollOffset = zo_clamp(selectedIndex - 1, 0, maxOffset)
                            RefreshRows()
                            popup:ClearAnchors()
                            popup:SetAnchor(TOPLEFT, button, BOTTOMLEFT, 0, 2)
                        end
                        popup:SetHidden(not shouldShow)
                    end
                end)

                control:SetHandler("OnHide", function()
                    popup:SetHidden(true)
                end)
                control:SetHandler("OnEffectivelyHidden", function()
                    popup:SetHidden(true)
                end)

                LW.languageSelectorLabel = label
                LW.languageSelectorButtonLabel = buttonLabel
                LW.languagePopup = popup
                RefreshLocalizedUI()
            end,
        },
        {
            type = "checkbox",
            name = LocalizedOption("enableAutoDestroy"),
            tooltip = function()
                local stolen = MATTE_RED_HEX .. L("stolen") .. "|r"
                return L("enableAutoDestroyTip", stolen)
            end,
            getFunc = function() return LW.sv.enabled end,
            setFunc = function(val)
                LW.sv.enabled = val
                UpdateHud()
            end,
            default = DEFAULTS.enabled,
        },
        {
            type = "checkbox",
            name = LocalizedOption("historyInfo"),
            tooltip = LocalizedOption("historyInfoTip"),
            getFunc = function() return LW.sv.historyInfoEnabled end,
            setFunc = function(val)
                LW.sv.historyInfoEnabled = val
                RefreshHistoryPopup()
            end,
            default = DEFAULTS.historyInfoEnabled,
        },
        {
            type = "slider",
            name = LocalizedOption("maxGoldThreshold"),
            tooltip = function()
                local stolen = MATTE_RED_HEX .. L("stolen") .. "|r"
                return L("maxGoldTip", stolen)
            end,
            min = 0,
            max = 1000,
            step = 1,
            getFunc = function() return LW.sv.maxGoldValue end,
            setFunc = function(val)
                LW.sv.maxGoldValue = zo_clamp(math.floor(val + 0.5), 0, 1000)
                UpdateHud()
            end,
            default = DEFAULTS.maxGoldValue,
        },
        {
            type = "checkbox",
            name = QualityOptionName("qualityNameWhite", false),
            tooltip = QualityOptionTooltip("qualityNameWhite", MATTE_WHITE_HEX, false),
            getFunc = function() return LW.sv.qualities[ITEM_FUNCTIONAL_QUALITY_NORMAL] end,
            setFunc = function(val)
                LW.sv.qualities[ITEM_FUNCTIONAL_QUALITY_NORMAL] = val
                UpdateHud()
            end,
            default = DEFAULTS.qualities[ITEM_FUNCTIONAL_QUALITY_NORMAL],
        },
        {
            type = "checkbox",
            name = QualityOptionName("qualityNameGreen", false),
            tooltip = QualityOptionTooltip("qualityNameGreen", MATTE_GREEN_HEX, false),
            getFunc = function() return LW.sv.qualities[ITEM_FUNCTIONAL_QUALITY_MAGIC] end,
            setFunc = function(val)
                LW.sv.qualities[ITEM_FUNCTIONAL_QUALITY_MAGIC] = val
                UpdateHud()
            end,
            default = DEFAULTS.qualities[ITEM_FUNCTIONAL_QUALITY_MAGIC],
        },
        {
            type = "checkbox",
            name = QualityOptionName("qualityNameBlue", false),
            tooltip = QualityOptionTooltip("qualityNameBlue", MATTE_BLUE_HEX, false),
            getFunc = function() return LW.sv.qualities[ITEM_FUNCTIONAL_QUALITY_ARCANE] end,
            setFunc = function(val)
                LW.sv.qualities[ITEM_FUNCTIONAL_QUALITY_ARCANE] = val
                UpdateHud()
            end,
            default = DEFAULTS.qualities[ITEM_FUNCTIONAL_QUALITY_ARCANE],
        },
        {
            type = "checkbox",
            name = QualityOptionName("qualityNamePurple", false),
            tooltip = QualityOptionTooltip("qualityNamePurple", MATTE_PURPLE_HEX, false),
            getFunc = function() return LW.sv.qualities[ITEM_FUNCTIONAL_QUALITY_ARTIFACT] end,
            setFunc = function(val)
                LW.sv.qualities[ITEM_FUNCTIONAL_QUALITY_ARTIFACT] = val
                UpdateHud()
            end,
            default = DEFAULTS.qualities[ITEM_FUNCTIONAL_QUALITY_ARTIFACT],
        },
        {
            type = "checkbox",
            name = QualityOptionName("qualityNameWhite", true),
            tooltip = QualityOptionTooltip("qualityNameWhite", MATTE_WHITE_HEX, true),
            getFunc = function() return LW.sv.destroyGearQualities[ITEM_FUNCTIONAL_QUALITY_NORMAL] end,
            setFunc = function(val)
                LW.sv.destroyGearQualities[ITEM_FUNCTIONAL_QUALITY_NORMAL] = val
                UpdateHud()
            end,
            default = DEFAULTS.destroyGearQualities[ITEM_FUNCTIONAL_QUALITY_NORMAL],
        },
        {
            type = "checkbox",
            name = QualityOptionName("qualityNameGreen", true),
            tooltip = QualityOptionTooltip("qualityNameGreen", MATTE_GREEN_HEX, true),
            getFunc = function() return LW.sv.destroyGearQualities[ITEM_FUNCTIONAL_QUALITY_MAGIC] end,
            setFunc = function(val)
                LW.sv.destroyGearQualities[ITEM_FUNCTIONAL_QUALITY_MAGIC] = val
                UpdateHud()
            end,
            default = DEFAULTS.destroyGearQualities[ITEM_FUNCTIONAL_QUALITY_MAGIC],
        },
        {
            type = "checkbox",
            name = QualityOptionName("qualityNameBlue", true),
            tooltip = QualityOptionTooltip("qualityNameBlue", MATTE_BLUE_HEX, true),
            getFunc = function() return LW.sv.destroyGearQualities[ITEM_FUNCTIONAL_QUALITY_ARCANE] end,
            setFunc = function(val)
                LW.sv.destroyGearQualities[ITEM_FUNCTIONAL_QUALITY_ARCANE] = val
                UpdateHud()
            end,
            default = DEFAULTS.destroyGearQualities[ITEM_FUNCTIONAL_QUALITY_ARCANE],
        },
        {
            type = "checkbox",
            name = QualityOptionName("qualityNamePurple", true),
            tooltip = QualityOptionTooltip("qualityNamePurple", MATTE_PURPLE_HEX, true),
            getFunc = function() return LW.sv.destroyGearQualities[ITEM_FUNCTIONAL_QUALITY_ARTIFACT] end,
            setFunc = function(val)
                LW.sv.destroyGearQualities[ITEM_FUNCTIONAL_QUALITY_ARTIFACT] = val
                UpdateHud()
            end,
            default = DEFAULTS.destroyGearQualities[ITEM_FUNCTIONAL_QUALITY_ARTIFACT],
        },
        {
            type = "checkbox",
            name = LocalizedOption("destroyIngredient"),
            tooltip = function()
                local stolen = MATTE_RED_HEX .. L("stolen") .. "|r"
                return L("ingredientTip", stolen, stolen)
            end,
            getFunc = function() return LW.sv.destroyIngredients end,
            setFunc = function(val)
                LW.sv.destroyIngredients = val
                UpdateHud()
            end,
            default = DEFAULTS.destroyIngredients,
        },
        {
            type = "checkbox",
            name = LocalizedOption("destroyFood"),
            tooltip = function()
                local stolen = MATTE_RED_HEX .. L("stolen") .. "|r"
                return L("foodTip", stolen, stolen)
            end,
            getFunc = function() return LW.sv.destroyFoodAndDrink end,
            setFunc = function(val)
                LW.sv.destroyFoodAndDrink = val
                UpdateHud()
            end,
            default = DEFAULTS.destroyFoodAndDrink,
        },
        {
            type = "checkbox",
            name = LocalizedOption("destroyPotions"),
            tooltip = function()
                local stolen = MATTE_RED_HEX .. L("stolen") .. "|r"
                return L("potionsTip", stolen, stolen)
            end,
            getFunc = function() return LW.sv.destroyPotionsAndPoisons end,
            setFunc = function(val)
                LW.sv.destroyPotionsAndPoisons = val
                UpdateHud()
            end,
            default = DEFAULTS.destroyPotionsAndPoisons,
        },
        {
            type = "header",
            name = LocalizedOption("hudCounterHeader"),
        },
        {
            type = "custom",
            reference = "LootWatchNotificationSettingsRow",
            width = "full",
            minHeight = 36,
            maxHeight = 36,
            createFunc = function(control)
                local wm = WINDOW_MANAGER
                local label = wm:CreateControl(nil, control, CT_LABEL)
                label:SetFont("ZoFontGameBold")
                label:SetAnchor(LEFT, control, LEFT, 0, 0)
                label:SetText(L("lootNotification"))
                label:SetMouseEnabled(false)

                local button = wm:CreateControl(nil, control, CT_CONTROL)
                local controlWidth = control:GetWidth()
                local buttonLeft = math.floor(controlWidth * 0.66)
                button:SetDimensions(math.max(0, controlWidth - buttonLeft), 28)
                button:SetAnchor(LEFT, control, LEFT, buttonLeft, 0)
                button:SetMouseEnabled(true)

                local buttonBg = wm:CreateControl(nil, button, CT_BACKDROP)
                buttonBg:SetAnchorFill(button)
                buttonBg:SetCenterColor(0.035, 0.035, 0.04, 0.98)
                buttonBg:SetEdgeColor(THEME_BORDER_R, THEME_BORDER_G, THEME_BORDER_B, THEME_BORDER_A)
                buttonBg:SetEdgeTexture("", 1, 1, 0)
                buttonBg:SetMouseEnabled(false)

                local buttonLabel = wm:CreateControl(nil, button, CT_LABEL)
                buttonLabel:SetFont("ZoFontGameBold")
                buttonLabel:SetAnchorFill(button)
                buttonLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
                buttonLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
                buttonLabel:SetText(MATTE_GOLD_HEX .. L("configureLootNotification") .. "|r")
                buttonLabel:SetMouseEnabled(false)

                button:SetHandler("OnMouseEnter", function(ctrl)
                    buttonBg:SetCenterColor(0.09, 0.075, 0.045, 1)
                    ZO_Tooltips_ShowTextTooltip(ctrl, TOP, L("configureNotificationTip"))
                end)
                button:SetHandler("OnMouseExit", function()
                    buttonBg:SetCenterColor(0.035, 0.035, 0.04, 0.98)
                    ZO_Tooltips_HideTextTooltip()
                end)
                button:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
                    if upInside and mouseButton == MOUSE_BUTTON_INDEX_LEFT then
                        ToggleNotificationSettingsPopup()
                    end
                end)

                LW.notificationSettingsRowLabel = label
                LW.notificationSettingsRowButtonLabel = buttonLabel
            end,
        },
        {
            type = "header",
            name = LocalizedOption("font"),
        },
        {
            type = "slider",
            name = LocalizedOption("hudFont"),
            tooltip = LocalizedOption("hudFontTip"),
            min = HUD_FONT_MIN,
            max = HUD_FONT_MAX,
            step = 1,
            getFunc = function() return ClampFontSize(LW.sv.hudFontSize, HUD_DEFAULT_FONT_SIZE) end,
            setFunc = function(val)
                SetHudFontSize(val)
                UpdateHud()
            end,
            default = DEFAULTS.hudFontSize,
        },
        {
            type = "slider",
            name = LocalizedOption("historyFont"),
            tooltip = LocalizedOption("historyFontTip"),
            min = HUD_FONT_MIN,
            max = HUD_FONT_MAX,
            step = 1,
            getFunc = function() return ClampFontSize(LW.sv.historyFontSize, HISTORY_DEFAULT_FONT_SIZE) end,
            setFunc = function(val)
                LW.sv.historyFontSize = ClampFontSize(val, HISTORY_DEFAULT_FONT_SIZE)
                RefreshHistoryPopup()
            end,
            default = DEFAULTS.historyFontSize,
        },
        {
            type = "checkbox",
            name = LocalizedOption("showHud"),
            tooltip = LocalizedOption("showHudTip"),
            getFunc = function() return LW.sv.showHud end,
            setFunc = function(val)
                LW.sv.showHud = val
                UpdateHud()
            end,
            default = DEFAULTS.showHud,
        },
        {
            type = "checkbox",
            name = LocalizedOption("enableChance"),
            tooltip = LocalizedOption("chanceTip"),
            getFunc = function() return LW.sv.chanceEnabled end,
            setFunc = function(val)
                SetChanceEnabled(val)
            end,
            default = DEFAULTS.chanceEnabled,
        },
        {
            type = "checkbox",
            name = LocalizedOption("lockChance"),
            tooltip = LocalizedOption("lockChanceTip"),
            getFunc = function() return LW.sv.chanceLocked end,
            setFunc = function(val)
                SetChanceLocked(val)
            end,
            default = DEFAULTS.chanceLocked,
        },
        {
            type = "slider",
            name = LocalizedOption("chanceFont"),
            tooltip = LocalizedOption("chanceFontTip"),
            min = HUD_FONT_MIN,
            max = HUD_FONT_MAX,
            step = 1,
            getFunc = function() return ClampFontSize(LW.sv.chanceFontSize, CHANCE_DEFAULT_FONT_SIZE) end,
            setFunc = function(val)
                SetChanceFontSize(val)
            end,
            default = DEFAULTS.chanceFontSize,
        },
        {
            type = "checkbox",
            name = LocalizedOption("enableBounty"),
            tooltip = LocalizedOption("bountyTip"),
            getFunc = function() return LW.sv.bountyEnabled end,
            setFunc = function(val)
                SetBountyEnabled(val)
            end,
            default = DEFAULTS.bountyEnabled,
        },
        {
            type = "checkbox",
            name = LocalizedOption("lockBounty"),
            tooltip = LocalizedOption("lockBountyTip"),
            getFunc = function() return LW.sv.bountyLocked end,
            setFunc = function(val)
                SetBountyLocked(val)
            end,
            default = DEFAULTS.bountyLocked,
        },
        {
            type = "slider",
            name = LocalizedOption("bountyFont"),
            tooltip = LocalizedOption("bountyFontTip"),
            min = HUD_FONT_MIN,
            max = HUD_FONT_MAX,
            step = 1,
            getFunc = function() return ClampFontSize(LW.sv.bountyFontSize, BOUNTY_DEFAULT_FONT_SIZE) end,
            setFunc = function(val)
                SetBountyFontSize(val)
            end,
            default = DEFAULTS.bountyFontSize,
        },
        {
            type = "checkbox",
            name = LocalizedOption("lockHud"),
            tooltip = LocalizedOption("lockHudTip"),
            getFunc = function() return LW.sv.locked end,
            setFunc = function(val)
                SetHudLocked(val)
            end,
            default = DEFAULTS.locked,
        },
        {
            type = "checkbox",
            name = LocalizedOption("lockHistory"),
            tooltip = LocalizedOption("lockHistoryTip"),
            getFunc = function() return LW.sv.historyLocked end,
            setFunc = function(val)
                SetHistoryLocked(val)
            end,
            default = DEFAULTS.historyLocked,
        },
    }

    LAM2:RegisterOptionControls("LootWatchOptionsPanel", optionsTable)
end

local function ShouldHideOverlaysInMenu()
    if SCENE_MANAGER then
        if type(SCENE_MANAGER.IsShowing) == "function" then
            if SCENE_MANAGER:IsShowing("gameMenuInGame")
                or SCENE_MANAGER:IsShowing("worldMap")
                or SCENE_MANAGER:IsShowing("championPerks")
                or SCENE_MANAGER:IsShowing("skills")
                or SCENE_MANAGER:IsShowing("journal")
                or SCENE_MANAGER:IsShowing("collectionsBook")
                or SCENE_MANAGER:IsShowing("helpTutorials")
                or SCENE_MANAGER:IsShowing("notifications")
                or SCENE_MANAGER:IsShowing("mailInbox")
                or SCENE_MANAGER:IsShowing("mailSend")
                or SCENE_MANAGER:IsShowing("groupMenuKeyboard")
                or SCENE_MANAGER:IsShowing("guildHome")
                or SCENE_MANAGER:IsShowing("guildRoster")
                or SCENE_MANAGER:IsShowing("guildRanks")
                or SCENE_MANAGER:IsShowing("guildHistory")
                or SCENE_MANAGER:IsShowing("guildHeraldry")
                or SCENE_MANAGER:IsShowing("friendsList")
                or SCENE_MANAGER:IsShowing("ignoreList")
                or SCENE_MANAGER:IsShowing("market")
                or SCENE_MANAGER:IsShowing("crownCrates")
                or SCENE_MANAGER:IsShowing("endeavorTimedActivities")
                or SCENE_MANAGER:IsShowing("tamrielTomes")
                or SCENE_MANAGER:IsShowing("tamrielTomesScene")
                or SCENE_MANAGER:IsShowing("tradinghouse")
                or SCENE_MANAGER:IsShowing("store")
                or SCENE_MANAGER:IsShowing("fence_keyboard")
                or SCENE_MANAGER:IsShowing("inventory")
                or SCENE_MANAGER:IsShowing("bank")
                or SCENE_MANAGER:IsShowing("guildBank")
                or SCENE_MANAGER:IsShowing("houseBank")
                or SCENE_MANAGER:IsShowing("craftingStation")
                or SCENE_MANAGER:IsShowing("alchemy")
                or SCENE_MANAGER:IsShowing("enchanting")
                or SCENE_MANAGER:IsShowing("provisioner")
                or SCENE_MANAGER:IsShowing("smithing")
                or SCENE_MANAGER:IsShowing("universalDeconstruction")
                or SCENE_MANAGER:IsShowing("scribing")
                or SCENE_MANAGER:IsShowing("dyeing")
                or SCENE_MANAGER:IsShowing("retrait")
            then
                return true
            end
        end

        if type(SCENE_MANAGER.GetCurrentScene) == "function" then
            local scene = SCENE_MANAGER:GetCurrentScene()
            local name = scene and type(scene.GetName) == "function" and scene:GetName() or nil
            if name and name ~= "hud" and name ~= "hudui"
                and name ~= "loot" and name ~= "lootInventory"
                and name ~= "interact"
                and not string.find(string.lower(name), "loot", 1, true)
            then
                return true
            end
        end
    end

    if ZO_WorldMap and type(ZO_WorldMap.IsHidden) == "function" and not ZO_WorldMap:IsHidden() then
        return true
    end

    return false
end

RefreshOverlayVisibility = function()
    LW._menuHidden = ShouldHideOverlaysInMenu()
    if LW._menuHidden then
        CloseNotificationSettingsPopup()
        if LW.languagePopup then
            LW.languagePopup:SetHidden(true)
        end
    end
    UpdateHud()
    UpdateChanceWindow()
    UpdateBountyWindow()
end

local function ScheduleOverlayVisibilityRefresh(delayMs)
    if LW._overlayVisibilityPending then return end
    LW._overlayVisibilityPending = true
    zo_callLater(function()
        LW._overlayVisibilityPending = false
        RefreshOverlayVisibility()
    end, delayMs or 10)
end

function LW.InitializeFenceQualitySort()
    if LW.fenceQualitySort then return true end
    local inventory = PLAYER_INVENTORY and PLAYER_INVENTORY.inventories
        and PLAYER_INVENTORY.inventories[INVENTORY_BACKPACK]
    local search = ZO_PlayerInventorySearchFiltersTextSearch
    local scene = FENCE_SCENE
    if not inventory or not inventory.sortHeaders or not search or not scene then return false end

    local state = { active = false }
    local button = WINDOW_MANAGER:CreateControl("LootWatchFenceQualitySort", search:GetParent(), CT_CONTROL)
    button:SetDimensions(28, 28)
    button:SetAnchor(RIGHT, search, LEFT, -45, 0)
    button:SetMouseEnabled(true)
    button:SetHidden(not scene:IsShowing())
    local icon = WINDOW_MANAGER:CreateControl("$(parent)Icon", button, CT_TEXTURE)
    icon:SetAnchorFill(button)
    icon:SetTexture("/LootWatch/Icons/quality-sort-smooth.dds")
    icon:SetMouseEnabled(false)
    state.button = button

    local texts = {
        en = { "Sort by quality", "Restore previous sorting" },
        fr = { "Trier par qualité", "Rétablir le tri précédent" },
        de = { "Nach Qualität sortieren", "Vorherige Sortierung wiederherstellen" },
        ru = { "Сортировать по качеству", "Вернуть прежнюю сортировку" },
        es = { "Ordenar por calidad", "Restaurar el orden anterior" },
        zh = { "按品质排序", "恢复之前的排序" },
        ja = { "品質順に並べ替え", "以前の並び順に戻す" },
    }

    local function UpdateVisual()
        if state.active or state.hovered then
            icon:SetColor(0.86, 0.75, 0.50, 1)
        else
            icon:SetColor(0.58, 0.58, 0.59, 1)
        end
    end

    local function ShowTooltip()
        local language = LW.sv and LW.sv.language or "en"
        local entries = texts[language] or texts.en
        ZO_Tooltips_ShowTextTooltip(button, TOP, entries[state.active and 2 or 1])
    end

    local function ApplySort()
        if PLAYER_INVENTORY.selectedTabType == INVENTORY_BACKPACK then
            PLAYER_INVENTORY:ApplySort(INVENTORY_BACKPACK)
        elseif PLAYER_INVENTORY.isListDirty then
            PLAYER_INVENTORY.isListDirty[INVENTORY_BACKPACK] = true
        end
    end

    local function RestoreSort()
        if not state.active then return end
        state.active = false
        if inventory.currentSortKey == "displayQuality" and inventory.currentSortOrder == ZO_SORT_ORDER_DOWN then
            local key, order = state.key, state.order
            local hidden = inventory.hiddenColumns and inventory.hiddenColumns[key]
            if type(hidden) == "function" then hidden = hidden() end
            if hidden then
                inventory.lastSavedSortKey, inventory.lastSavedSortOrder = key, order
                key, order = "name", ZO_SORT_ORDER_UP
            elseif inventory.currentFilter == state.filter and inventory.subFilter == state.subFilter then
                inventory.lastSavedSortKey, inventory.lastSavedSortOrder = state.lastKey, state.lastOrder
            else
                inventory.lastSavedSortKey, inventory.lastSavedSortOrder = nil, nil
            end
            inventory.currentSortKey, inventory.currentSortOrder = key, order
            inventory.sortHeaders:SelectHeaderByKey(key, ZO_SortHeaderGroup.SUPPRESS_CALLBACKS,
                ZO_SortHeaderGroup.FORCE_RESELECT, order)
            ApplySort()
        end
        UpdateVisual()
    end

    ZO_PostHook(PLAYER_INVENTORY, "ApplySort", function()
        if state.active and (inventory.currentSortKey ~= "displayQuality"
            or inventory.currentSortOrder ~= ZO_SORT_ORDER_DOWN) then
            state.active = false
            UpdateVisual()
        end
    end)

    button:SetHandler("OnMouseEnter", function()
        state.hovered = true
        UpdateVisual()
        ShowTooltip()
    end)
    button:SetHandler("OnMouseExit", function()
        state.hovered = false
        UpdateVisual()
        ZO_Tooltips_HideTextTooltip()
    end)
    button:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if not upInside or mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not scene:IsShowing() then return end
        if state.active then
            RestoreSort()
        elseif PLAYER_INVENTORY.selectedTabType == INVENTORY_BACKPACK
            and type(inventory.currentSortKey) == "string" and inventory.currentSortOrder ~= nil then
            state.key, state.order = inventory.currentSortKey, inventory.currentSortOrder
            state.lastKey, state.lastOrder = inventory.lastSavedSortKey, inventory.lastSavedSortOrder
            state.filter, state.subFilter = inventory.currentFilter, inventory.subFilter
            state.active = true
            inventory.currentSortKey, inventory.currentSortOrder = "displayQuality", ZO_SORT_ORDER_DOWN
            inventory.lastSavedSortKey, inventory.lastSavedSortOrder = nil, nil
            inventory.sortHeaders:DeselectHeader()
            if inventory.sortHeaders.arrowTexture then inventory.sortHeaders.arrowTexture:SetHidden(true) end
            ApplySort()
            UpdateVisual()
        else
            d("LootWatch: Quality sorting is unavailable for the current inventory view.")
        end
        ShowTooltip()
    end)

    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            button:SetHidden(false)
        elseif newState == SCENE_HIDING or newState == SCENE_HIDDEN then
            RestoreSort()
            button:SetHidden(true)
            state.hovered = false
            UpdateVisual()
        end
    end)
    UpdateVisual()
    LW.fenceQualitySort = state
    return true
end

local function OnAddonLoaded(event, addonName)
    if addonName ~= ADDON_NAME then return end

    LW.sv = ZO_SavedVars:NewAccountWide("LootWatchSavedVars", 2, nil, DEFAULTS)
    EnsureSavedVarsIntegrity()

    CreateHud()
    CreateHistoryPopup()
    CreateNotificationSettingsPopup()
    CreateLootNotificationWindow()
    CreateLootNotificationPreviewWindow()
    CreateChanceWindow()
    CreateBountyWindow()
    RegisterSettingsMenu()
    SLASH_COMMANDS["/lw"] = OpenLootWatchPanelFresh
    RefreshOverlayVisibility()

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnInventorySlotUpdate)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_LootNotification", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnLootNotificationInventorySlotUpdate)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_INVENTORY_FULL_UPDATE, function()
        InitializeInventorySlotSnapshots()
        ScheduleHudUpdate(120)
    end)

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_OPEN_FENCE, function()
        InvalidateBonusCache()
        ScheduleHudUpdate(80)
        ScheduleOverlayVisibilityRefresh(10)
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_FenceQualitySort", EVENT_OPEN_FENCE, function()
        if IsInGamepadPreferredMode() then return end
        zo_callLater(function()
            if not LW.InitializeFenceQualitySort() then
                d("LootWatch: Fence quality sorting is unavailable because the inventory UI is not ready.")
            end
        end, 0)
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_CLOSE_FENCE, function()
        InvalidateBonusCache()
        ScheduleHudUpdate(80)
        ScheduleOverlayVisibilityRefresh(10)
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_SELL_RECEIPT, function() ScheduleHudUpdate(80) end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_JUSTICE_FENCE_UPDATE, function()
        InvalidateBonusCache()
        ScheduleHudUpdate(80)
    end)

    local function OnBountyOrInfamyChanged()
        local now = type(GetGameTimeMilliseconds) == "function" and GetGameTimeMilliseconds() or 0
        if type(GetFullBountyPayoffAmount) == "function" then
            local okF, fullVal = pcall(GetFullBountyPayoffAmount)
            if okF and type(fullVal) == "number" and fullVal == 0 then
                _bountyZeroConfirmedUntil = now + 1500
            end
        end
        UpdateBountyWindow()
    end

    if type(EVENT_JUSTICE_BOUNTY_PAYOFF_AMOUNT_UPDATED) == "number" then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_JUSTICE_BOUNTY_PAYOFF_AMOUNT_UPDATED, OnBountyOrInfamyChanged)
    end
    if type(EVENT_JUSTICE_INFAMY_UPDATED) == "number" then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_JUSTICE_INFAMY_UPDATED, OnBountyOrInfamyChanged)
    end

    if type(EVENT_SKILL_POINTS_CHANGED) == "number" then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_SKILL_POINTS_CHANGED, function()
            InvalidateBonusCache()
            ScheduleHudUpdate(100)
        end)
    end
    if type(EVENT_SKILL_RANK_UPDATE) == "number" then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_SKILL_RANK_UPDATE, function()
            InvalidateBonusCache()
            ScheduleHudUpdate(100)
        end)
    end
    if type(EVENT_CHAMPION_PURCHASE_RESULT) == "number" then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_CHAMPION_PURCHASE_RESULT, function()
            InvalidateBonusCache()
            ScheduleHudUpdate(100)
        end)
    end
    if type(EVENT_CHAMPION_POINT_GAINED) == "number" then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_CHAMPION_POINT_GAINED, function()
            InvalidateBonusCache()
            ScheduleHudUpdate(100)
        end)
    end

    if type(EVENT_ACTION_LAYER_PUSHED) == "number" then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ACTION_LAYER_PUSHED, function()
            ScheduleOverlayVisibilityRefresh(10)
        end)
    end
    if type(EVENT_ACTION_LAYER_POPPED) == "number" then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ACTION_LAYER_POPPED, function()
            ScheduleOverlayVisibilityRefresh(10)
        end)
    end

    if SCENE_MANAGER and type(SCENE_MANAGER.RegisterCallback) == "function" then
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", function(_, _, newState)
            if newState == SCENE_SHOWING or newState == SCENE_SHOWN or newState == SCENE_HIDING or newState == SCENE_HIDDEN then
                ScheduleOverlayVisibilityRefresh(10)
            end
        end)
    end

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, function()
        InvalidateBonusCache()
        InitializeInventorySlotSnapshots()
        ScheduleHudUpdate(120)
        ScheduleOverlayVisibilityRefresh(10)
    end)

    EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_LiveMonitor", 120, function()
        if not LW.sv then return end

        local shouldHide = ShouldHideOverlaysInMenu()
        if shouldHide ~= LW._menuHidden then
            RefreshOverlayVisibility()
        end

        if LW._menuHidden then
            return
        end

        if LW.hudControl and LW.sv.showHud then
            local sellsUsed, maxSells = SafeGetFenceSellInfo()
            local laundersUsed, maxLaunders = SafeGetFenceLaunderInfo()
            local currentSig = string.format("%d/%d|%d/%d", sellsUsed, maxSells, laundersUsed, maxLaunders)
            if currentSig ~= LW._lastFenceSig then
                RefreshFenceLaunderLabelsOnly()
            end
        end

        if LW.chanceWin then
            UpdateChanceWindow()
        end
        if LW.bountyWin then
            UpdateBountyWindow()
        end
    end)

    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)
