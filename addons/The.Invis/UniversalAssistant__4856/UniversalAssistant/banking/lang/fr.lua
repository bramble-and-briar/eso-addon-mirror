local moduleStrings = { BANKING = "Banque", BANKING_TOOLTIP = "Active les transferts automatiques de monnaie à l'ouverture de votre banque personnelle.", BANKING_PANEL = "Universal Assistant Banque" }
local strings = {
    CURRENCIES = "Monnaies", CURRENCY_GOLD = "Or", CURRENCY_ALLIANCE_POINTS = "Points d'Alliance", CURRENCY_TEL_VAR_STONES = "Pierres de Tel Var", CURRENCY_WRIT_VOUCHERS = "Assignats",
    CRAFTING_ITEMS = "OBJETS D'ARTISANAT", ENABLE_CRAFTING_ITEMS = "Autoriser la banque automatique pour les objets d'artisanat", ALL_CRAFTING_ITEMS_MODE = "Tous les objets d'artisanat", BLACKSMITHING = "Forge", CLOTHING_CRAFT = "Couture", WOODWORKING = "Travail du bois", JEWELRY_CRAFTING = "Joaillerie", ALCHEMY = "Alchimie", ENCHANTING = "Enchantement", PROVISIONING = "Cuisine", SCRIBING_MATERIALS = "Matériaux de calligraphie", LUMINOUS_INK = "Encre lumineuse", STYLE_MATERIALS = "Matériaux de style", TRAIT_ITEMS = "Matériaux de trait", FURNISHINGS = "Ameublement", RAW_MATERIAL = "Matériau brut", MATERIAL = "Matériau", TEMPER = "Trempe", PLATING = "Placage", REAGENT = "Réactif", POISON_BASE = "Solvant de poison", POTION_BASE = "Solvant de potion", ASPECT_RUNE = "Rune d'aspect", ESSENCE_RUNE = "Rune d'essence", POTENCY_RUNE = "Rune de puissance", INGREDIENT = "Ingrédient", LURE = "Appât de pêche", STYLE_MATERIAL = "Matériau de style", FURNISHING_MATERIAL = "Matériau d'ameublement",
    SPECIAL_ITEMS = "OBJETS SPÉCIAUX", ENABLE_SPECIAL_ITEMS = "Autoriser la banque automatique pour les objets spéciaux", MOTIFS = "Motifs", RECIPES_FURNISHING_PLAN = "Recettes / Plans d'ameublement", STYLE_PAGE = "Page de style", POTIONS = "Potions", FOODS_DRINKS = "Nourriture et boissons", MASTER_WRITS = "Commandes de maître", UNIDENTIFIED_SURVEYS = "Rapports de prospection non identifiés", KNOWN_ITEM = "%s connus", UNKNOWN_ITEM = "%s inconnus", MOTIF = "motifs", RECIPE = "recettes", FURNISHING_PLAN = "plans d'ameublement", STYLE_PAGE_ITEM = "pages de style",
    WEAPON = "Armes", CLOTHING = "Armure", JEWELRY = "Bijoux", MODE_NONE = "Ne rien faire", MODE_DEPOSIT = "Déposer dans la banque", MODE_WITHDRAW = "Retirer vers l'inventaire",
    PVP = "PvP", ENABLE_PVP = "Autoriser la banque automatique pour les objets PvP", PVP_SUPPORT = "Consommables", PVP_SIEGE_WEAPONS = "Armes de siège", OTHER = "Autre", SOUL_GEMS = "Gemmes spirituelles remplies",
    STACK_PLACEMENT_RULES = "Règles de placement des piles", STACK_PLACEMENT_NONE = "Ne rien faire", STACK_PLACEMENT_BANK = "Nombre de piles dans la banque", STACK_PLACEMENT_GUILD = "Conserver dans la banque de guilde", STACK_PLACEMENT_HOUSE = "Conserver dans le coffre", BANK_FULL_STACK_COUNT = "Piles complètes à garder en banque", TARGET_GUILD_BANK = "Banque de guilde", SELECT_GUILD_BANK = "Sélectionner une banque de guilde", TARGET_HOUSE_STORAGE = "Coffre de stockage", SELECT_HOUSE_STORAGE = "Sélectionner un coffre", HOUSE_STORAGE_NUMBER = "Coffre de stockage %d",
    STACK_BANK_ON_OPEN = "Empiler le contenu de la banque à l'ouverture", STACK_BACKPACK_ON_OPEN = "Empiler le contenu de l'inventaire à l'ouverture", CHAT_REPORT = "Rapport UABanking", REPORT_MODE_NONE = "Ne pas afficher", REPORT_MODE_ITEMS = "Afficher chaque objet déplacé", REPORT_MODE_SUMMARY = "Afficher seulement le total", REPORT_DEPOSITED = "Déposé dans la banque : %s x%d.", REPORT_DEPOSITED_GUILD = "Déposé dans la banque de guilde « %s » : %s x%d.", REPORT_DEPOSITED_HOUSE = "Déposé dans le coffre « %s » : %s x%d.", REPORT_WITHDRAWN = "Retiré vers l'inventaire : %s x%d.", REPORT_SUMMARY = "Objets déplacés : %d.",
    ENABLE_TRANSFER = "Déposer / retirer", MINIMUM_TO_KEEP = "Minimum à garder sur le personnage", MAXIMUM_TO_KEEP = "Maximum à garder sur le personnage",
}
UAssistant.AddLanguageStrings("fr", moduleStrings)
UAssistant.AddLanguageStrings("fr", strings, "BANKING")

local extraStrings = {
    ARMOR_TRAIT = "Matériau de trait d'armure",
    WEAPON_TRAIT = "Matériau de trait d'arme",
    JEWELRY_RAW_TRAIT = "Matériau de trait de joaillerie brut",
    JEWELRY_TRAIT = "Matériau de trait de joaillerie",
    SELECT_POTION = "Potion",
    NO_POTIONS_FOUND = "Aucune potion trouvée",
    SELECT_FOOD_DRINK = "Nourriture ou boisson",
    NO_FOOD_DRINK_FOUND = "Aucune nourriture ni boisson trouvée",
    EQUIPMENT_INTRICATE = "Équipement - %s",
    INTRICATE = "Complexe",
    CRAFTING_CATEGORY_TOOLTIP = "Règles automatiques de banque personnelle pour les matériaux de %s.",
    CRAFTING_ITEM_MODE_TOOLTIP = "Définit ce que l'add-on fait avec chaque pile de %s à l'ouverture de la banque personnelle.",
    SPECIAL_ITEM_MODE_TOOLTIP = "Définit ce que l'add-on fait avec %s à l'ouverture de la banque personnelle.",
    MASTER_WRIT_MODE_TOOLTIP = "Définit ce que l'add-on fait avec %s à l'ouverture de la banque personnelle.",
    UNIDENTIFIED_SURVEY_MODE_TOOLTIP = "Définit ce que l'add-on fait avec %s à l'ouverture de la banque personnelle.",
    EQUIPMENT_INTRICATE_TOOLTIP = "Règles automatiques de banque personnelle pour l'équipement avec le trait %s.",
    INTRICATE_MODE_TOOLTIP = "Définit ce que l'add-on fait avec %s portant le trait %s à l'ouverture de la banque personnelle.",
    PVP_CATEGORY_TOOLTIP = "Limites automatiques de banque personnelle pour la catégorie %s.",
    CURRENCY_TOOLTIP = "Règles automatiques de banque personnelle pour %s.",
    ENABLE_TRANSFER_TOOLTIP = "Maintient %s entre le minimum et le maximum configurés en déposant ou retirant automatiquement.",
    MINIMUM_TO_KEEP_TOOLTIP = "Si le personnage en possède moins, suffisamment de %s est retiré de la banque.",
    MAXIMUM_TO_KEEP_TOOLTIP = "Si le personnage en possède plus, l'excédent de %s est déposé dans la banque.",
}
local tooltipKeys = {
    "ENABLE_CRAFTING_ITEMS_TOOLTIP", "ALL_CRAFTING_ITEMS_MODE_TOOLTIP", "ENABLE_SPECIAL_ITEMS_TOOLTIP", "SELECT_POTION_TOOLTIP", "NO_POTIONS_FOUND_TOOLTIP", "POTION_MINIMUM_TOOLTIP", "POTION_MAXIMUM_TOOLTIP", "SELECT_FOOD_DRINK_TOOLTIP", "NO_FOOD_DRINK_FOUND_TOOLTIP", "FOOD_DRINK_MINIMUM_TOOLTIP", "FOOD_DRINK_MAXIMUM_TOOLTIP", "ENABLE_PVP_TOOLTIP", "STACK_PLACEMENT_RULES_TOOLTIP", "BANK_FULL_STACK_COUNT_TOOLTIP", "TARGET_GUILD_BANK_TOOLTIP", "TARGET_HOUSE_STORAGE_TOOLTIP", "STACK_BANK_ON_OPEN_TOOLTIP", "STACK_BACKPACK_ON_OPEN_TOOLTIP", "CHAT_REPORT_TOOLTIP",
}
for _, key in ipairs(tooltipKeys) do
    extraStrings[key] = "Décrit le fonctionnement de cette option."
end
UAssistant.AddLanguageStrings("fr", extraStrings, "BANKING")
