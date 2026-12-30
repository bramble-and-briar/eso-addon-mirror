-- German. "Ihr" and "Euch" with capitals, as in the game's own texts.

if GetCVar("language.2") ~= "de" then return end
local T = RidingTrainer.Text

-- Banner and login alert
T.banner = "Reitstunde bereit: <<1>>"
T.preview = "Reitstunde bereit (Vorschau)"
T.fromTo = "von <<1>> auf <<2>>"
T.bring = "bringt <<1>> mit (Ihr habt <<2>>)"
T.alertThis = "Reitstunde für diesen Charakter bereit"
T.alertAlso = "Auch bereit für: <<1>>"
T.alertOther = "Reitstunde für einen anderen Charakter bereit"
T.alertOthers = "Reitstunden für <<1>> andere Charaktere bereit"
T.comma = ", "
T.listEnd = "<<1>> und <<2>>"
T.more = "<<1>> weitere"

-- Chat
T.gold = "<<F:1>> Gold"
T.trained = "<<1>> <<2>> für <<3>>. <<4>>."
T.lessonsLeft = "Noch <<1>> <<1[Reitstunde/Reitstunden]>>"
T.fullyTrained = "Dieser Charakter hat alle Reitfähigkeiten vollständig verbessert"
T.bankTook = "<<1>> für Reitstunden aus der Bank entnommen."
T.bankShort = "Für den Rest fehlen noch <<1>>."
T.bankEmpty = "Kein Gold für Reitstunden in der Bank: Es fehlen <<1>>."
T.bankClosed = "Die Bank wurde geschlossen, bevor <<1>> für Reitstunden entnommen werden konnten."

-- /ridetrain
T.character = "<<1>>: <<2>>. <<3>> (<<4>>), <<5>>."
T.readyNow = "Reitstunde bereit"
T.trainedToday = "Reitstunde heute erledigt"
T.unknown = "<<1>>: noch nicht bekannt, loggt Euch einmal mit diesem Charakter ein."
T.charactersDone = "<<1>> <<1[Charakter/Charaktere]>> vollständig ausgebildet."

-- Settings. A dropdown shows about 20 characters.
T.setFirst = "Als Erstes ausbilden"
T.setFirstTip = "Diese Fähigkeit wird bis zum Maximum verbessert, danach folgt die nächste."
T.setSecond = "Als Zweites ausbilden"
T.setSecondTip = "Diese Fähigkeit wird bis zum Maximum verbessert, danach folgt die letzte."
T.setGold = "Goldvorrat beim Verlassen der Bank"
T.setGoldTip = "Entnimmt nur, was dem Charakter fehlt. Es wird nie Gold in die Bank eingelagert."
T.setGoldAll = "Alle Reitstunden"
T.setGoldOne = "Eine Reitstunde"
T.setGoldNone = "Kein Gold mitnehmen"
T.setAlert = "Hinweis beim Einloggen"
T.setAlertTip = "Zeigt beim Einloggen in der Mitte des Bildschirms, für welche Charaktere eine Reitstunde bereit ist. Das Banner ist davon nicht betroffen."
T.setBanner = "Banner anzeigen"
T.setBannerTip = "Die Zeile, die auf dem Bildschirm bleibt, bis der Charakter ausgebildet wurde."
T.setCombat = "Banner im Kampf ausblenden"
T.setCombatTip = "Das Banner erscheint nach dem Kampf wieder."
T.setX = "Banner, von links nach rechts (%)"
T.setXTip = "0 ist der linke Bildschirmrand, 50 die Mitte, 100 der rechte Rand. Das Banner ist sichtbar, solange diese Einstellungen geöffnet sind."
T.setY = "Banner, von oben nach unten (%)"
T.setYTip = "0 ist der obere Bildschirmrand, über dem Kompass, 100 der untere. Das Banner ist sichtbar, solange diese Einstellungen geöffnet sind."
