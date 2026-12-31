-- German texts
local strings = {
    SI_COLORBLINDITEMQUALITY_COLOR0 = "Grau",
    SI_COLORBLINDITEMQUALITY_COLOR1 = "Weiß",
    SI_COLORBLINDITEMQUALITY_COLOR2 = "Grün",
    SI_COLORBLINDITEMQUALITY_COLOR3 = "Blau",
    SI_COLORBLINDITEMQUALITY_COLOR4 = "Violett",
    SI_COLORBLINDITEMQUALITY_COLOR5 = "Gold",
    SI_COLORBLINDITEMQUALITY_COLOR6 = "Orange",

    SI_COLORBLINDITEMQUALITY_LINE = "Qualität: <<1>>",

    SI_COLORBLINDITEMQUALITY_OPT_RECOLOR = "Eigene Qualitätsfarben verwenden",
    SI_COLORBLINDITEMQUALITY_OPT_RECOLOR_TT = "Bereits geöffnete Listen zeigen geänderte Farben erst, wenn sie neu aufgebaut werden, spätestens nach /reloadui.",
    SI_COLORBLINDITEMQUALITY_OPT_MODE = "Qualität im Item-Tooltip",
    SI_COLORBLINDITEMQUALITY_MODE_BOTH = "Farbname und Zahl",
    SI_COLORBLINDITEMQUALITY_MODE_NAME = "Farbname",
    SI_COLORBLINDITEMQUALITY_MODE_NUMBER = "Zahl (0 bis 6)",
    SI_COLORBLINDITEMQUALITY_MODE_ROMAN = "Römische Zahl (I bis VI)",
    SI_COLORBLINDITEMQUALITY_MODE_STARS = "Sterne",
    SI_COLORBLINDITEMQUALITY_MODE_OFF = "Aus",
    SI_COLORBLINDITEMQUALITY_OPT_FRAME = "Farbiger Rahmen im Item-Tooltip",
    SI_COLORBLINDITEMQUALITY_OPT_FRAME_TT = "Zeichnet einen Rahmen in der Qualitätsfarbe um den Tooltip und zeigt die Qualität auf einem Schild daneben. Ist die Qualität im Tooltip ausgeschaltet, erscheint nur der Rahmen.",
    SI_COLORBLINDITEMQUALITY_OPT_BADGE = "Position des Schilds am Tooltip",
    SI_COLORBLINDITEMQUALITY_OPT_BADGE_TT = "Das Schild mit der Qualität sitzt rechts oder links außen am Tooltip. Ist dort kein Platz, wechselt es auf die andere Seite. Am Vergleichs-Tooltip der angelegten Ausrüstung sitzt es immer oben rechts auf dem Rand.",
    SI_COLORBLINDITEMQUALITY_BADGE_RIGHT = "Rechts außen",
    SI_COLORBLINDITEMQUALITY_BADGE_LEFT = "Links außen",
    SI_COLORBLINDITEMQUALITY_BADGE_TOP = "Oben neben dem Item-Symbol",
    SI_COLORBLINDITEMQUALITY_OPT_LIST = "Qualität beim Itemnamen in Listen",
    SI_COLORBLINDITEMQUALITY_OPT_LIST_TT = "Gilt für Inventar, Bank, Händler, Handwerk, Beute und Gildenladen. Zahl: 0 Grau, 1 Weiß, 2 Grün, 3 Blau, 4 Violett, 5 Gold, 6 Orange. Als römische Zahl bleibt Grau 0. Sterne: ein Stern pro Stufe, Grau hat keinen.",
    SI_COLORBLINDITEMQUALITY_OPT_POSITION = "Position in Listen",
    SI_COLORBLINDITEMQUALITY_OPT_POSITION_TT = "Sehr lange Itemnamen kürzt das Spiel am Ende. Dann kann eine Markierung hinter dem Namen fehlen.",
    SI_COLORBLINDITEMQUALITY_POSITION_AFTER = "Hinter dem Namen",
    SI_COLORBLINDITEMQUALITY_POSITION_BEFORE = "Vor dem Namen",
    SI_COLORBLINDITEMQUALITY_OPT_UNDERLINE = "Itemnamen unterstreichen",
    SI_COLORBLINDITEMQUALITY_OPT_UNDERLINE_TT = "Unterstreicht in Listen die Namen aller Items dieser Qualität.",
    SI_COLORBLINDITEMQUALITY_OPT_COLORS = "Farben",
    SI_COLORBLINDITEMQUALITY_OPT_RESET = "Farben zurücksetzen",
    SI_COLORBLINDITEMQUALITY_OPT_RESET_TT = "Violett wird dunkelgrün und Gold wird rot, alle anderen Qualitäten bekommen die Farben des Spiels.",
}

for id, text in pairs(strings) do
    SafeAddString(_G[id], text, 1)
end
