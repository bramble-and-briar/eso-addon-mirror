if not GetCVar or GetCVar("language.2")~="fr" then return end
-- Menu --

SafeAddString(SI_UNTAUNTED_LANG, "fr",  1)	-- "fr"
SafeAddString(SI_UNTAUNTED_MENU_AW_NAME, "Utiliser un réglage unifié au niveau du compte",  1)	-- "Use Accountwide Settings"
SafeAddString(SI_UNTAUNTED_MENU_AW_NAME_TOOLTIP, "Les réglages s'appliquent à tous les personnages du compte",  1)	-- "If chosen all characters on this account will have the same Settings"
SafeAddString(SI_UNTAUNTED_MENU_MOVE_BUTTON, "Déplacer",  1)	-- "Move"
SafeAddString(SI_UNTAUNTED_MENU_MOVE_BUTTON_TOOLTIP, "Déplacer le cadre",  1)	-- "Move the taunt frames"
SafeAddString(SI_UNTAUNTED_MENU_WINDOW_WIDTH, "Largeur",  1)	-- "Width"
SafeAddString(SI_UNTAUNTED_MENU_WINDOW_WIDTH_TOOLTIP, "Définit la largeur des barres",  1)	-- "Sets the width of the taunt frames"
SafeAddString(SI_UNTAUNTED_MENU_WINDOW_HEIGHT, "Hauteur",  1)	-- "Height"
SafeAddString(SI_UNTAUNTED_MENU_WINDOW_HEIGHT_TOOLTIP, "Définit la hauteur des barres",  1)	-- "Sets the height of the taunt frames"
SafeAddString(SI_UNTAUNTED_MENU_GROWTH_DIRECTION, "Empilement vers le haut",  1)	-- "Add Frames Upwards"
SafeAddString(SI_UNTAUNTED_MENU_GROWTH_DIRECTION_TOOLTIP, "Les barres s'empilent vers le haut",  1)	-- "When selected, new frames are added above the previous ones"
SafeAddString(SI_UNTAUNTED_MENU_MAX_BARS, "Nombre de barres maximum",  1)	-- "Maximum Rows"
SafeAddString(SI_UNTAUNTED_MENU_MAX_BARS_TOOLTIP, "Nombre de barres maximum à afficher",  1)	-- "Maximum number of rows to show"
SafeAddString(SI_UNTAUNTED_MENU_BAR_DIRECTION, "Inverser le sens des barres",  1)	-- "Invert Timer Bar"
SafeAddString(SI_UNTAUNTED_MENU_BAR_DIRECTION_TOOLTIP, "L'icône passe à droite, le minuteur réduit vers la droite",  1)	-- "When selected, the timer bar gets reduced to the right"
SafeAddString(SI_UNTAUNTED_MENU_SHOWMARKER, "Afficher un marqueur sur les ennemis",  1)	-- "Show Enemy Markers"
SafeAddString(SI_UNTAUNTED_MENU_SHOWMARKER_TOOLTIP, "Affiche un marqueur au-dessus de la tête des ennemis engagés en combat",  1)	-- "Show markers (like group pins) over enemies you engaged in combat"
SafeAddString(SI_UNTAUNTED_MENU_TRACKONLYPLAYER, "Effets du personnage uniquement",  1)	-- "Only Player Effects"
SafeAddString(SI_UNTAUNTED_MENU_TRACKONLYPLAYER_TOOLTIP, "Suivre uniquement les effets de votre personnage",  1)	-- "Select to track only Player Effects"
SafeAddString(SI_UNTAUNTED_MENU_TRACK, "Suivre %s",  1)	-- e.g. "Track Taunt"
SafeAddString(SI_UNTAUNTED_MENU_TRACK_TOOLTIP, "Activer pour suivre %s",  1)	-- e.g. "Select to track Taunts"
SafeAddString(SI_UNTAUNTED_MENU_DISABLE_PVP, "Désactiver en JcJ", 1)
SafeAddString(SI_UNTAUNTED_MENU_DISABLE_PVP_TOOLTIP, "Désactive Untaunted en Cyrodil et sur les champs de bataille", 1)