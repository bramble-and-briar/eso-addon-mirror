-- French. The colon takes a no-break space before it, as in the game's own texts.

if GetCVar("language.2") ~= "fr" then return end
local T = RidingTrainer.Text

-- Banner and login alert
T.banner = "Leçon d'équitation prête : <<1>>"
T.preview = "Leçon d'équitation prête (aperçu)"
T.fromTo = "de <<1>> à <<2>>"
T.bring = "apportez <<1>> (vous avez <<2>>)"
T.alertThis = "Leçon d'équitation prête pour ce personnage"
T.alertAlso = "Prête aussi pour : <<1>>"
T.alertOther = "Leçon d'équitation prête pour un autre personnage"
T.alertOthers = "Leçons d'équitation prêtes pour <<1>> autres personnages"
T.comma = ", "
T.listEnd = "<<1>> et <<2>>"
T.more = "<<1>> <<1[autre/autres]>>"

-- Chat
T.gold = "<<F:1>> pièces d'or"
T.trained = "<<1>> <<2>> pour <<3>>. <<4>>."
T.lessonsLeft = "Encore <<1>> <<1[leçon/leçons]>>"
T.fullyTrained = "Les compétences de monture de ce personnage sont au niveau maximum"
T.bankTook = "Retrait de <<1>> à la banque pour les leçons d'équitation."
T.bankShort = "Il manquera encore <<1>> pour la suite."
T.bankEmpty = "Pas d'or en banque pour les leçons d'équitation : il manque <<1>>."
T.bankClosed = "La banque s'est fermée avant le retrait de <<1>> pour les leçons d'équitation."

-- /ridetrain
T.character = "<<1>> : <<2>>. <<3>> (<<4>>), <<5>>."
T.readyNow = "leçon prête"
T.trainedToday = "leçon faite aujourd'hui"
T.unknown = "<<1>> : pas encore connu, connectez-vous une fois à ce personnage."
T.charactersDone = "<<1>> <<1[personnage/personnages]>> au niveau maximum."

-- Settings. A dropdown shows about 20 characters.
T.setFirst = "Entraîner en premier"
T.setFirstTip = "Cette compétence est entraînée au maximum avant de passer à la suivante."
T.setSecond = "Entraîner en deuxième"
T.setSecondTip = "Cette compétence est entraînée au maximum avant de passer à la dernière."
T.setGold = "Or à emporter en quittant la banque"
T.setGoldTip = "Retire seulement ce qui manque au personnage. L'addon ne dépose jamais d'or à la banque."
T.setGoldAll = "Toutes les leçons"
T.setGoldOne = "Une leçon"
T.setGoldNone = "Ne pas prendre d'or"
T.setAlert = "Alerte à la connexion"
T.setAlertTip = "À la connexion, affiche au milieu de l'écran les personnages dont la leçon d'équitation est prête. Ne change rien à la bannière."
T.setBanner = "Afficher la bannière"
T.setBannerTip = "La ligne qui reste à l'écran tant que le personnage ne s'est pas entraîné."
T.setCombat = "Cacher la bannière en combat"
T.setCombatTip = "La bannière revient à la fin du combat."
T.setX = "Bannière, de gauche à droite (%)"
T.setXTip = "0 est le bord gauche de l'écran, 50 le milieu, 100 le bord droit. La bannière s'affiche tant que ces réglages sont ouverts."
T.setY = "Bannière, de haut en bas (%)"
T.setYTip = "0 est le haut de l'écran, au-dessus de la boussole, 100 le bas. La bannière s'affiche tant que ces réglages sont ouverts."
