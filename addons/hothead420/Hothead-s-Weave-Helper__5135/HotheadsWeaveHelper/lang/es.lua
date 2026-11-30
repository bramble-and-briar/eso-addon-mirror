-- Textes espagnols : remplace les textes anglais (lang/en.lua) pour le client en espagnol.
--
-- Pour ajouter une langue : copier ce fichier sous le code de la langue du client
-- (ex. de.lua pour l'allemand) et traduire les textes. Aucun autre fichier à modifier.

local strings = {
    -- Messages
    HOTHEADSWEAVEHELPER_PERFECT                         = "PERFECTO (%d ms)",
    HOTHEADSWEAVEHELPER_SLOW                            = "LENTO (%d ms)",
    HOTHEADSWEAVEHELPER_MISSED                          = "SIN ATAQUE LIGERO",
    HOTHEADSWEAVEHELPER_LATE                            = "ATAQUE LIGERO TARDÍO (+%d ms)",
    HOTHEADSWEAVEHELPER_AFTER                           = "tras %s",

    -- Commandes
    HOTHEADSWEAVEHELPER_CHAT_LOCKED                     = "bloqueado",
    HOTHEADSWEAVEHELPER_CHAT_UNLOCKED                   = "desbloqueado",
    HOTHEADSWEAVEHELPER_CHAT_RESET                      = "posición restablecida",
    HOTHEADSWEAVEHELPER_CHAT_LOG_ON                     = "registro en el chat activado",
    HOTHEADSWEAVEHELPER_CHAT_LOG_OFF                    = "registro en el chat desactivado",
    HOTHEADSWEAVEHELPER_CHAT_NEED_LAM                   = "la configuración requiere LibAddonMenu-2.0",
    HOTHEADSWEAVEHELPER_CHAT_DEBUG_ON                   = "registro de diagnóstico iniciado. Cuando termines, escribe /reloadui para guardarlo. Escribir /hwh debug de nuevo detiene el registro antes; lo registrado se conserva.",
    HOTHEADSWEAVEHELPER_CHAT_DEBUG_OFF                  = "registro de diagnóstico detenido: %d entradas. Escribe /reloadui para guardarlo en el archivo SavedVariables.",
    HOTHEADSWEAVEHELPER_CHAT_NO_DUMMY                   = "la detección de muñecos de entrenamiento no está disponible en esta versión del juego",

    -- Paramètres : général
    HOTHEADSWEAVEHELPER_HEADER_GENERAL                  = "General",
    HOTHEADSWEAVEHELPER_OPT_ACCOUNT_WIDE                = "Usar la configuración de la cuenta",
    HOTHEADSWEAVEHELPER_OPT_ACCOUNT_WIDE_TT             = "Se guarda por personaje. Si está desactivado, este personaje usa su propia configuración, copiada de la de la cuenta la primera vez.",
    HOTHEADSWEAVEHELPER_OPT_LOCK                        = "Bloquear la posición",
    HOTHEADSWEAVEHELPER_OPT_LOCK_TT                     = "Si está desbloqueado, la barra y los mensajes se muestran cuando el cursor del ratón está activo, para poder arrastrarlos.",
    HOTHEADSWEAVEHELPER_OPT_DUMMY                       = "Solo con muñecos de entrenamiento",
    HOTHEADSWEAVEHELPER_OPT_DUMMY_TT                    = "Muestra la barra, los mensajes y el sonido solo mientras golpeas un muñeco de entrenamiento (se ocultan 5 segundos después del último golpe). Si está desbloqueado, todo se muestra cuando el cursor del ratón está activo para poder moverlo.",

    -- Paramètres : messages
    HOTHEADSWEAVEHELPER_HEADER_MESSAGES                 = "Mensajes",
    HOTHEADSWEAVEHELPER_OPT_POPUP                       = "Mostrar los mensajes emergentes",
    HOTHEADSWEAVEHELPER_OPT_POPUP_TT                    = "Mensajes mostrados encima de la barra de progreso.",
    HOTHEADSWEAVEHELPER_OPT_CHAT                        = "Registrar los mensajes en el chat",

    -- Paramètres : jauge
    HOTHEADSWEAVEHELPER_HEADER_BAR                      = "Barra de progreso",
    HOTHEADSWEAVEHELPER_OPT_SHOW_BAR                    = "Mostrar la barra de progreso",
    HOTHEADSWEAVEHELPER_OPT_SHOW_BAR_TT                 = "El sonido de relanzamiento sigue sonando aunque la barra esté oculta.",
    HOTHEADSWEAVEHELPER_OPT_COMBAT                      = "Solo en combate",
    HOTHEADSWEAVEHELPER_OPT_COMBAT_TT                   = "Muestra la barra, los mensajes (emergentes y chat) y el sonido solo en combate. La barra se vacía al salir del combate.",
    HOTHEADSWEAVEHELPER_OPT_DIRECTION                   = "Sentido de llenado",
    HOTHEADSWEAVEHELPER_DIR_LTR                         = "De izquierda a derecha",
    HOTHEADSWEAVEHELPER_DIR_RTL                         = "De derecha a izquierda",
    HOTHEADSWEAVEHELPER_OPT_WIDTH                       = "Ancho",
    HOTHEADSWEAVEHELPER_OPT_HEIGHT                      = "Alto",
    HOTHEADSWEAVEHELPER_OPT_LINE_LEAD                   = "Marca de ataque ligero (ms antes del final)",
    HOTHEADSWEAVEHELPER_OPT_LINE_LEAD_TT                = "Posición de la línea blanca: cuántos milisegundos antes del final de la barra iniciar el ataque ligero. La línea sigue la duración de cada habilidad (GCD o tiempo de lanzamiento). 0 la coloca justo al final.",

    -- Paramètres : seuils
    HOTHEADSWEAVEHELPER_HEADER_THRESHOLDS               = "Umbrales de tiempo",
    HOTHEADSWEAVEHELPER_OPT_PERFECT                     = "Weave perfecto (ms)",
    HOTHEADSWEAVEHELPER_OPT_PERFECT_TT                  = "Retraso ataque ligero -> habilidad considerado PERFECTO. Por encima es LENTO.",
    HOTHEADSWEAVEHELPER_OPT_LATE                        = "Margen de ataque ligero tardío (ms)",
    HOTHEADSWEAVEHELPER_OPT_LATE_TT                     = "Un ataque ligero que llega más de este tiempo después del final del GCD se indica como ATAQUE LIGERO TARDÍO.",
    HOTHEADSWEAVEHELPER_OPT_GRACE                       = "Ventana de ataque ligero simultáneo (ms)",
    HOTHEADSWEAVEHELPER_OPT_GRACE_TT                    = "Un ataque ligero registrado hasta este tiempo DESPUÉS de la habilidad sigue contando para ella: cuando se pulsan juntos, el ataque ligero suele llegar al addon después de la habilidad. 0 = estricto (solo cuentan los ataques ligeros registrados antes de la habilidad).",

    -- Paramètres : couleurs
    HOTHEADSWEAVEHELPER_HEADER_COLORS                   = "Colores de los mensajes",
    HOTHEADSWEAVEHELPER_COLOR_PERFECT                   = "Perfecto",
    HOTHEADSWEAVEHELPER_COLOR_SLOW                      = "Lento",
    HOTHEADSWEAVEHELPER_COLOR_MISSED                    = "Sin ataque ligero",
    HOTHEADSWEAVEHELPER_COLOR_LATE                      = "Ataque ligero tardío",

    -- Paramètres : son
    HOTHEADSWEAVEHELPER_HEADER_AUDIO                    = "Señal sonora",
    HOTHEADSWEAVEHELPER_OPT_SOUND_ON                    = "Reproducir un sonido al poder relanzar",
    HOTHEADSWEAVEHELPER_OPT_SOUND_ON_TT                 = "Suena cuando la barra se llena (fin del GCD o del tiempo de lanzamiento). Usa el volumen de la interfaz del juego.",
    HOTHEADSWEAVEHELPER_OPT_SOUND                       = "Sonido",

    -- Paramètres : réinitialisation
    HOTHEADSWEAVEHELPER_HEADER_RESET                    = "Restablecer",
    HOTHEADSWEAVEHELPER_OPT_RESET_ALL                   = "Restablecer toda la configuración",
    HOTHEADSWEAVEHELPER_OPT_RESET_ALL_TT                = "Devuelve toda la configuración del addon a sus valores por defecto, incluida la posición de la barra (de la cuenta o de este personaje, según la opción en General).",
    HOTHEADSWEAVEHELPER_OPT_RESET_ALL_WARN              = "Se perderá toda tu configuración. Si cambia el idioma, recarga la interfaz para actualizar este panel.",
    HOTHEADSWEAVEHELPER_SOUND_DEFAULT_CLICK             = "Clic",
    HOTHEADSWEAVEHELPER_SOUND_POSITIVE_CLICK            = "Clic positivo",
    HOTHEADSWEAVEHELPER_SOUND_NEGATIVE_CLICK            = "Clic negativo",
    HOTHEADSWEAVEHELPER_SOUND_GENERAL_ALERT_ERROR       = "Alerta de error",
    HOTHEADSWEAVEHELPER_SOUND_ABILITY_SLOTTED           = "Habilidad equipada",
    HOTHEADSWEAVEHELPER_SOUND_SKILL_GAINED              = "Habilidad obtenida",
    HOTHEADSWEAVEHELPER_SOUND_BOOK_ACQUIRED             = "Libro adquirido",
    HOTHEADSWEAVEHELPER_SOUND_ACHIEVEMENT_AWARDED       = "Logro",
    HOTHEADSWEAVEHELPER_SOUND_CHAMPION_POINTS_COMMITTED = "Puntos de campeón",
    HOTHEADSWEAVEHELPER_SOUND_DUEL_START                = "Inicio de duelo",
    HOTHEADSWEAVEHELPER_SOUND_ENLIGHTENED_STATE_GAINED  = "Iluminado",
    HOTHEADSWEAVEHELPER_SOUND_TELVAR_GAINED             = "Tel Var obtenido",
    HOTHEADSWEAVEHELPER_SOUND_LOCKPICKING_BREAK         = "Ganzúa rota",
    HOTHEADSWEAVEHELPER_SOUND_JUSTICE_STATE_CHANGED     = "Alerta de justicia",
}

for stringId, text in pairs(strings) do
    if _G[stringId] ~= nil then
        SafeAddString(_G[stringId], text, 1)
    end
end
