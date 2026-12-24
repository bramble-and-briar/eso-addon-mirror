-- Deutsche Texte: überschreiben die englischen aus lang/en.lua
local L = FocusAbilities.L

local strings =
{
    intro = "Zeigt, welche Fertigkeit wann dran ist. " ..
        "Die aktive Leiste liegt als Bogen um den Charakter, die andere Leiste als kleine Ringe darunter. " ..
        "Eine gerade benutzte Fertigkeit ist blass; der farbige Teil des Symbols wächst und der Ring füllt sich, je näher sie wieder fällig ist. " ..
        "Voll sichtbar mit pulsierendem Leuchtrahmen bzw. leuchtender Punkt = als Nächstes benutzen. " ..
        "Gelb = läuft gleich aus, Rot = abgelaufen, Grün = wird angeboten bzw. Ultimative oder Trank bereit.\n" ..
        "Die Anzeige ist nur im Spiel sichtbar, nicht in Menüs. Befehle: /fa (Einstellungen), /fa move (verschieben), /fa debug (Prüfausgabe).",

    headerPosition = "Position und Größe",
    unlock = "Position entsperren",
    unlockTip = "Zum Verschieben entsperren, Menü schließen und die Anzeige im Mauszeiger-Modus mit der Maus ziehen. Danach wieder sperren.",
    resetPosition = "Position zurücksetzen",
    iconSize = "Symbolgröße",
    iconSizeTip = "Größe der Symbole in der Mitte des Bogens. Nach außen werden sie kleiner.",
    follow3d = "Bogen folgt der Kamera (3D)",
    follow3dTip = "Die Symbole liegen auf einem Kreis um den Charakter in der Spielwelt. Kamerahöhe und Zoom verändern den Bogen so, als würden die Symbole um den Charakter schweben. " ..
        "In der Ego-Perspektive gilt automatisch der feste Bogen.",
    radius3d = "3D: Abstand zum Charakter (m)",
    radius3dTip = "Radius des Kreises um den Charakter in Metern.",
    height3d = "3D: Höhe über dem Boden (m)",
    height3dTip = "0 = der Kreis liegt auf dem Boden, größer = er schwebt höher.",
    radius = "Ohne 3D: Radius des Bogens",
    radiusTip = "Größer = die Symbole stehen weiter auseinander und weiter vom Charakter weg. Gilt nur, wenn der 3D-Modus aus ist.",
    arcAngle = "Öffnungswinkel (Grad)",
    arcAngleTip = "120 = Drittelkreis.",
    tilt = "Ohne 3D: Neigung (%)",
    tiltTip = "Kleiner = flacher Bogen, wie ein Kreis am Boden. 100 = Kreisbogen ohne Tiefenwirkung. Gilt nur, wenn der 3D-Modus aus ist.",
    dotSize = "Größe der Ringe der anderen Leiste",
    dotSizeTip = "Durchmesser der kleinen Ringe unter den Symbolen.",

    headerDisplay = "Darstellung",
    iconAlpha = "Deckkraft im Ruhezustand (%)",
    iconAlphaTip = "Wie blass die Symbole der aktiven Leiste sind, solange nichts zu tun ist. Bei Handlungsbedarf werden sie von selbst deutlich.",
    iconAlphaCombat = "Deckkraft im Ruhezustand im Kampf (%)",
    iconAlphaCombatTip = "Im Kampf liegen oft helle Effekte hinter der Anzeige. Deshalb sind die Symbole dort etwas kräftiger, solange nichts zu tun ist.",
    shadowStrength = "Dunkle Unterlage (%)",
    shadowStrengthTip = "Weicher, dunkler Schatten hinter Symbolen und Ringen, damit sie auch vor hellen Flächen und Effekten erkennbar bleiben. 0 = aus.",
    backBarIcons = "Inaktive Leiste als Symbole statt Ringe",
    backBarIconsTip = "Zeigt die Fertigkeiten der anderen Leiste als Symbole mit denselben Markierungen. Sie liegen leicht versetzt hinter der aktiven Leiste, sodass man beide Leisten erkennt.",
    showBackBar = "Inaktive Leiste als Ringe anzeigen",
    showBackBarTip = "Zeigt unter jedem Symbol einen kleinen Ring für die Fertigkeit der anderen Leiste. Der Ring füllt sich, je näher die Fertigkeit fällig ist, und wird dann zum leuchtenden Punkt.",
    showUltimate = "Ultimative Fertigkeiten anzeigen",
    showUltReady = "Ultimative hervorheben, wenn bereit",
    showUltReadyTip = "Grüner Rahmen bzw. grüner Punkt, sobald genug Ultimative-Punkte vorhanden sind.",
    showPotion = "Trank anzeigen",
    showPotionTip = "Zeigt den aktuellen Schnellzugriff ganz links im Bogen. Das Symbol füllt sich während der Abklingzeit, ein grüner Rahmen heißt: im Kampf wieder nutzbar.",
    hideOutOfCombat = "Nur im Kampf oder mit Ziel anzeigen",
    hideOutOfCombatTip = "Die Anzeige erscheint im Kampf und sobald du ein angreifbares Ziel anvisierst. Zwei Sekunden danach verschwindet sie wieder. Solange sie ausgeblendet ist, zeigt eine kleine Ziffer die aktive Leiste (1 oder 2).",
    hideActionBar = "Aktionsleiste des Spiels ausblenden",
    hideActionBarTip = "Blendet die normale Aktionsleiste am unteren Bildschirmrand aus, samt Schnellzugriff und Ultimativer. Die Tasten funktionieren weiter.",

    headerHints = "Hinweise",
    showDot = "Hinweise anzeigen",
    showDotTip = "Gelb = läuft gleich aus, Rot = abgelaufen, Grün = Trank bereit.",
    dotCombatOnly = "Hinweise nur im Kampf",
    dotCombatOnlyTip = "Abgelaufene oder nicht aktive Fertigkeiten werden außerhalb des Kampfes nicht markiert.",
    highlightNext = "Nur die nächste Fertigkeit voll hervorheben",
    highlightNextTip = "Sind mehrere Fertigkeiten fällig, pulsiert nur die dringendste voll sichtbar; die anderen sind dezent markiert. " ..
        "Abgelaufen geht vor \"läuft gleich aus\". Angebotene Fertigkeiten (Proc, Crux, Gegnerleben) sind immer voll sichtbar. " ..
        "Aus = alle fälligen Fertigkeiten werden gleich stark hervorgehoben.",
    pulse = "Pulsieren",
    pulseTip = "Der Rahmen der nächsten Fertigkeit pulsiert sanft.",
    leadActive = "Vorlauf aktive Leiste (Sek.)",
    leadActiveTip = "So lange vor Ablauf gilt eine Fertigkeit der aktiven Leiste als \"jetzt erneuern\". Etwa eine Sekunde entspricht einer Aktion.",
    leadOther = "Vorlauf andere Leiste (Sek.)",
    leadOtherTip = "Wie oben, für die Leiste, die gerade nicht aktiv ist. Sie braucht mehr Vorlauf, weil du erst die Leiste wechseln musst.",
    executeThreshold = "Schwelle Gegnerleben (%)",
    executeThresholdTip = "Für \"Bei wenig Gegnerleben anbieten\": Die Fertigkeit wird angeboten, sobald das anvisierte Ziel (sonst der Boss) höchstens so viel Leben hat.",
    showNumbers = "Zusätzlich Zahlen anzeigen",
    showNumbersTip = "Zeigt die Restzeit zusätzlich als Zahl.",
    showDecimals = "Zehntelsekunden kurz vor Ablauf",
    showDecimalsTip = "Nur wenn Zahlen angezeigt werden.",
    useFallback = "Ersatz-Timer verwenden",
    useFallbackTip = "Wenn das Spiel für eine Fertigkeit keinen eigenen Timer liefert, wird beim Benutzen die Dauer aus der Fertigkeitsbeschreibung heruntergezählt.",

    headerSkills = "Fertigkeiten",
    skillsIntro = "Verhalten pro Fertigkeit:\n" ..
        "|cffffffVor Ablauf erneuern|r – wird kurz vor Ablauf (Vorlauf) und nach Ablauf angemahnt. Für Schaden über Zeit und Buffs.\n" ..
        "|cffffffNach Ablauf erneuern|r – keine Vorwarnung, erst nach Ablauf. Für Fertigkeiten mit Abschlussschaden.\n" ..
        "|cffffffPrebuff|r – wie \"Vor Ablauf erneuern\", wird aber schon vor dem Kampf grün angeboten, sobald du ein angreifbares Ziel anvisierst.\n" ..
        "|cffffffMuss immer aktiv sein|r – für umschaltbare Fertigkeiten wie das Banner: Hinweis, solange sie nicht an ist.\n" ..
        "|cffffffBei 3 Crux anbieten|r – für den Strahl des Arkanisten: füllt sich je Crux um ein Drittel.\n" ..
        "|cffffffBei Proc anbieten|r – wird angeboten, wenn das Spiel die Fertigkeit auf der Aktionsleiste aufleuchten lässt.\n" ..
        "|cffffffBei wenig Gegnerleben anbieten|r – für Hinrichtungs-Fertigkeiten, Schwelle siehe oben.\n" ..
        "|cffffffSituativ|r – immer voll sichtbar, aber ohne farbigen Rahmen und ohne Erinnerung. Für Heilungen und Ähnliches, die du nach Bedarf einsetzt.\n" ..
        "|cffffffAus|r – behält ihren Platz, ist aber fast unsichtbar. Für Spam-Fertigkeiten.\n" ..
        "Fertigkeiten zum Erneuern, Prebuffs und \"Muss immer aktiv sein\" sind voll in ihren Farben zu sehen, solange sie nicht laufen und du kämpfst oder einen Gegner anvisierst. Vor dem Kampf ist außerdem die Fertigkeit rot markiert, mit der die Rotation beginnt.\n" ..
        "Die Auswahl gilt für die Fertigkeit selbst, egal auf welchem Slot sie liegt. Die Liste zeigt die aktuell ausgerüsteten Fertigkeiten.",
    modeBefore = "Vor Ablauf erneuern",
    modeAfter = "Nach Ablauf erneuern",
    modePrebuff = "Prebuff (schon vor dem Kampf)",
    modeAlways = "Muss immer aktiv sein",
    modeCrux = "Bei 3 Crux anbieten",
    modeProc = "Bei Proc anbieten",
    modeExecute = "Bei wenig Gegnerleben anbieten",
    modeSituational = "Situativ (kein Hinweis)",
    modeOff = "Aus",
    skillLabel = "Leiste %d, %s: %s",
    slot = "Slot %d",
    ultimate = "Ultimative",
    empty = "(leer)",
}

for key, text in pairs(strings) do
    L[key] = text
end
