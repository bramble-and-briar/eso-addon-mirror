-- Spanish. "de montar" and "tú", as in the game's own texts.

if GetCVar("language.2") ~= "es" then return end
local T = RidingTrainer.Text

-- Banner and login alert
T.banner = "Lección de montar lista: <<1>>"
T.preview = "Lección de montar lista (vista previa)"
T.fromTo = "de <<1>> a <<2>>"
T.bring = "trae <<1>> (tienes <<2>>)"
T.alertThis = "Lección de montar lista para este personaje"
T.alertAlso = "Lista también para: <<1>>"
T.alertOther = "Lección de montar lista para otro personaje"
T.alertOthers = "Lecciones de montar listas para otros <<1>> personajes"
T.comma = ", "
T.listEnd = "<<1>> y <<2>>"
T.more = "<<1>> más"

-- Chat
T.gold = "<<F:1>> de oro"
T.trained = "<<1>> <<2>> por <<3>>. <<4>>."
T.lessonsLeft = "<<1[Queda/Quedan]>> <<1>> <<1[lección/lecciones]>>"
T.fullyTrained = "Este personaje tiene al máximo sus habilidades de montar"
T.bankTook = "Retirada de <<1>> del banco para las lecciones de montar."
T.bankShort = "Para el resto harán falta <<1>> más."
T.bankEmpty = "No hay oro en el banco para las lecciones de montar: faltan <<1>>."
T.bankClosed = "El banco se ha cerrado antes de la retirada de <<1>> para las lecciones de montar."

-- /ridetrain
T.character = "<<1>>: <<2>>. <<3>> (<<4>>), <<5>>."
T.readyNow = "lección lista"
T.trainedToday = "lección de hoy hecha"
T.unknown = "<<1>>: aún sin datos, inicia sesión una vez con este personaje."
T.charactersDone = "<<1>> <<1[personaje/personajes]>> con todo al máximo."

-- Settings. A dropdown shows about 20 characters.
T.setFirst = "Entrenar en primer lugar"
T.setFirstTip = "Esta habilidad se entrena al máximo antes de pasar a la siguiente."
T.setSecond = "Entrenar en segundo lugar"
T.setSecondTip = "Esta habilidad se entrena al máximo antes de pasar a la última."
T.setGold = "Oro que llevar al salir del banco"
T.setGoldTip = "Retira solo lo que le falta al personaje. Nunca deposita oro en el banco."
T.setGoldAll = "Todas las lecciones"
T.setGoldOne = "Una lección"
T.setGoldNone = "No llevar oro"
T.setAlert = "Aviso al iniciar sesión"
T.setAlertTip = "Al iniciar sesión, muestra en el centro de la pantalla qué personajes tienen una lección de montar lista. No afecta al cartel."
T.setBanner = "Mostrar el cartel"
T.setBannerTip = "La línea que permanece en pantalla hasta que el personaje entrena."
T.setCombat = "Ocultar el cartel en combate"
T.setCombatTip = "El cartel vuelve cuando termina el combate."
T.setX = "Cartel, de izquierda a derecha (%)"
T.setXTip = "0 es el borde izquierdo de la pantalla, 50 el centro, 100 el borde derecho. El cartel se muestra mientras estos ajustes están abiertos."
T.setY = "Cartel, de arriba abajo (%)"
T.setYTip = "0 es la parte superior de la pantalla, por encima de la brújula, 100 la inferior. El cartel se muestra mientras estos ajustes están abiertos."
