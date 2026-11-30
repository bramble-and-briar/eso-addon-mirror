local moduleStrings = {
    REPAIR = "Réparation, recharge et recherche",
    REPAIR_TOOLTIP = "Active la réparation automatique, la recharge des armes et la recherche de traits d'artisanat.",
    REPAIR_PANEL = "Universal Assistant Réparation, recharge et recherche",
}
local strings = {
    AUTO_REPAIR = "Réparation automatique", AUTO_REPAIR_TOOLTIP = "Paramètres de réparation automatique des objets équipés.",
    ENABLE_REPAIR = "Réparer automatiquement les objets équipés", ENABLE_REPAIR_TOOLTIP = "Analyse et répare uniquement les objets équipés.",
    REPAIR_THRESHOLD = "Réparer à ou sous", REPAIR_THRESHOLD_TOOLTIP = "Répare les objets équipés lorsque leur état atteint ce pourcentage ou moins.", REPAIR_THRESHOLD_SET = "L'équipement sera réparé à %d%%.",
    USE_CROWN_REPAIR_KITS_FIRST = "Utiliser d'abord les kits de réparation à Couronnes", USE_CROWN_REPAIR_KITS_FIRST_TOOLTIP = "Lorsqu'ils sont activés, les kits de réparation à Couronnes sont utilisés d'abord, puis les kits normaux. Lorsqu'ils sont désactivés, seuls les kits normaux sont utilisés. Les kits à Couronnes ne peuvent être utilisés qu'en dehors du combat.",
    REPAIR_IN_COMBAT = "Réparer pendant le combat", REPAIR_IN_COMBAT_TOOLTIP = "Autorise l'utilisation de kits de réparation normaux pendant le combat. Le jeu n'autorise les kits à Couronnes qu'en dehors du combat.",
    TRACK_REPAIR_KITS = "Suivre les kits de réparation restants", TRACK_REPAIR_KITS_TOOLTIP = "Active des avertissements séparés lorsque le nombre de kits de réparation normaux est faible. Les kits à Couronnes ne sont pas comptés.",
    REPAIR_KIT_WARNING_THRESHOLD = "Afficher l'avertissement de kits restants", REPAIR_KIT_WARNING_THRESHOLD_TOOLTIP = "Après une réparation, affiche le nombre de kits de réparation restants lorsqu'il atteint cette valeur ou moins.",
    REPAIR_CHAT_MESSAGES = "Messages de réparation dans le chat", REPAIR_CHAT_MESSAGES_TOOLTIP = "Affiche un message de chat pour chaque objet réparé automatiquement.",
    ITEM_REPAIRED = "%s réparé de %d%%.", REPAIR_KITS_REMAINING = "Kits de réparation restants : %d.",
    AUTO_RECHARGE = "Recharge automatique des armes", AUTO_RECHARGE_TOOLTIP = "Paramètres de recharge automatique des armes équipées.",
    ENABLE_RECHARGE = "Recharger automatiquement les armes équipées", ENABLE_RECHARGE_TOOLTIP = "Analyse et recharge uniquement les armes équipées.",
    RECHARGE_THRESHOLD = "Recharger à ou sous", RECHARGE_THRESHOLD_TOOLTIP = "Recharge les armes équipées lorsque leur charge d'enchantement atteint ce pourcentage ou moins.", RECHARGE_THRESHOLD_SET = "Les armes seront rechargées à %d%%.",
    USE_CROWN_SOUL_GEMS_FIRST = "Utiliser d'abord les gemmes spirituelles à Couronnes", USE_CROWN_SOUL_GEMS_FIRST_TOOLTIP = "Lorsqu'elles sont activées, les gemmes spirituelles à Couronnes sont utilisées d'abord, puis les gemmes spirituelles remplies normales. Lorsqu'elles sont désactivées, seules les gemmes normales sont utilisées.",
    RECHARGE_IN_COMBAT = "Recharger pendant le combat", RECHARGE_IN_COMBAT_TOOLTIP = "Autorise la recharge automatique des armes équipées pendant le combat.",
    TRACK_SOUL_GEMS = "Suivre les gemmes spirituelles restantes", TRACK_SOUL_GEMS_TOOLTIP = "Active des avertissements séparés lorsque le nombre de gemmes spirituelles remplies normales est faible. Les gemmes à Couronnes ne sont pas comptées.",
    SOUL_GEM_WARNING_THRESHOLD = "Afficher l'avertissement de gemmes restantes", SOUL_GEM_WARNING_THRESHOLD_TOOLTIP = "Après une recharge, affiche le nombre de gemmes spirituelles remplies restantes lorsqu'il atteint cette valeur ou moins.",
    RECHARGE_CHAT_MESSAGES = "Messages de recharge dans le chat", RECHARGE_CHAT_MESSAGES_TOOLTIP = "Affiche un message de chat pour chaque arme rechargée automatiquement.",
    ITEM_RECHARGED = "%s rechargé de %d%%.", SOUL_GEMS_REMAINING = "Gemmes spirituelles remplies restantes : %d.",
    RESEARCH = "Recherche", RESEARCH_TOOLTIP = "Paramètres de recherche des traits d'artisanat.",
    RESEARCH_CHAT_MESSAGES = "Messages de recherche dans le chat", RESEARCH_CHAT_MESSAGES_TOOLTIP = "Indique quel objet et quel trait Universal Assistant a automatiquement commencé à rechercher.", RESEARCH_STARTED = "Recherche de %s avec le trait %s commencée.",
    RESEARCH_BLACKSMITHING = "Forge", RESEARCH_CLOTHING = "Couture", RESEARCH_WOODWORKING = "Travail du bois", RESEARCH_JEWELRY = "Joaillerie", RESEARCH_SELECT_ALL = "Tout sélectionner",
    RESEARCH_PRIORITY = "Priorité de recherche", RESEARCH_PRIORITY_TOOLTIP = "Dans l'ordre vérifie les options de haut en bas : l'objet à gauche, puis l'objet à droite. Le temps de recherche le plus court privilégie l'objet disponible dont le trait finira plus tôt.",
    RESEARCH_PRIORITY_SEQUENCE = "Dans l'ordre", RESEARCH_PRIORITY_SHORTEST = "Temps de recherche le plus court",
}
UAssistant.AddLanguageStrings("fr", moduleStrings)
UAssistant.AddLanguageStrings("fr", strings, "REPAIR")
