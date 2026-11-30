local moduleStrings = {
    REPAIR = "Reparación, recarga e investigación",
    REPAIR_TOOLTIP = "Activa la reparación automática, la recarga de armas y la investigación de rasgos de artesanía.",
    REPAIR_PANEL = "Universal Assistant Reparación, recarga e investigación",
}
local strings = {
    AUTO_REPAIR = "Reparación automática", AUTO_REPAIR_TOOLTIP = "Ajustes para reparar automáticamente los objetos equipados.",
    ENABLE_REPAIR = "Reparar automáticamente los objetos equipados", ENABLE_REPAIR_TOOLTIP = "Analiza y repara solo los objetos equipados.",
    REPAIR_THRESHOLD = "Reparar en o por debajo de", REPAIR_THRESHOLD_TOOLTIP = "Repara los objetos equipados cuando su condición alcanza este porcentaje o menos.", REPAIR_THRESHOLD_SET = "El equipo se reparará al %d%%.",
    USE_CROWN_REPAIR_KITS_FIRST = "Usar primero kits de reparación de coronas", USE_CROWN_REPAIR_KITS_FIRST_TOOLTIP = "Cuando está activado, primero se usan kits de reparación de coronas y después kits normales. Cuando está desactivado, solo se usan kits normales. Los kits de coronas solo se pueden usar fuera de combate.",
    REPAIR_IN_COMBAT = "Reparar durante el combate", REPAIR_IN_COMBAT_TOOLTIP = "Permite usar kits de reparación normales durante el combate. El juego solo permite usar kits de coronas fuera de combate.",
    TRACK_REPAIR_KITS = "Controlar kits de reparación restantes", TRACK_REPAIR_KITS_TOOLTIP = "Activa advertencias separadas cuando quedan pocos kits de reparación normales. Los kits de coronas no se cuentan.",
    REPAIR_KIT_WARNING_THRESHOLD = "Mostrar advertencia de kits restantes", REPAIR_KIT_WARNING_THRESHOLD_TOOLTIP = "Después de reparar, muestra la cantidad de kits de reparación restantes cuando alcanza este valor o menos.",
    REPAIR_CHAT_MESSAGES = "Mensajes de reparación en el chat", REPAIR_CHAT_MESSAGES_TOOLTIP = "Muestra un mensaje de chat por cada objeto reparado automáticamente.",
    ITEM_REPAIRED = "%s reparado en %d%%.", REPAIR_KITS_REMAINING = "Kits de reparación restantes: %d.",
    AUTO_RECHARGE = "Recarga automática de armas", AUTO_RECHARGE_TOOLTIP = "Ajustes para recargar automáticamente las armas equipadas.",
    ENABLE_RECHARGE = "Recargar automáticamente las armas equipadas", ENABLE_RECHARGE_TOOLTIP = "Analiza y recarga solo las armas equipadas.",
    RECHARGE_THRESHOLD = "Recargar en o por debajo de", RECHARGE_THRESHOLD_TOOLTIP = "Recarga las armas equipadas cuando su carga de encantamiento alcanza este porcentaje o menos.", RECHARGE_THRESHOLD_SET = "Las armas se recargarán al %d%%.",
    USE_CROWN_SOUL_GEMS_FIRST = "Usar primero gemas de alma de coronas", USE_CROWN_SOUL_GEMS_FIRST_TOOLTIP = "Cuando está activado, primero se usan gemas de alma de coronas y después gemas de alma llenas normales. Cuando está desactivado, solo se usan gemas de alma normales.",
    RECHARGE_IN_COMBAT = "Recargar durante el combate", RECHARGE_IN_COMBAT_TOOLTIP = "Permite recargar automáticamente las armas equipadas durante el combate.",
    TRACK_SOUL_GEMS = "Controlar gemas de alma restantes", TRACK_SOUL_GEMS_TOOLTIP = "Activa advertencias separadas cuando quedan pocas gemas de alma llenas normales. Las gemas de coronas no se cuentan.",
    SOUL_GEM_WARNING_THRESHOLD = "Mostrar advertencia de gemas restantes", SOUL_GEM_WARNING_THRESHOLD_TOOLTIP = "Después de recargar, muestra la cantidad de gemas de alma llenas restantes cuando alcanza este valor o menos.",
    RECHARGE_CHAT_MESSAGES = "Mensajes de recarga en el chat", RECHARGE_CHAT_MESSAGES_TOOLTIP = "Muestra un mensaje de chat por cada arma recargada automáticamente.",
    ITEM_RECHARGED = "%s recargado en %d%%.", SOUL_GEMS_REMAINING = "Gemas de alma llenas restantes: %d.",
    RESEARCH = "Investigación", RESEARCH_TOOLTIP = "Ajustes para la investigación de rasgos de artesanía.",
    RESEARCH_CHAT_MESSAGES = "Mensajes de investigación en el chat", RESEARCH_CHAT_MESSAGES_TOOLTIP = "Muestra qué objeto y rasgo Universal Assistant comenzó a investigar automáticamente.", RESEARCH_STARTED = "Se comenzó a investigar %s con el rasgo %s.",
    RESEARCH_BLACKSMITHING = "Herrería", RESEARCH_CLOTHING = "Sastrería", RESEARCH_WOODWORKING = "Carpintería", RESEARCH_JEWELRY = "Joyería", RESEARCH_SELECT_ALL = "Seleccionar todo",
    RESEARCH_PRIORITY = "Prioridad de investigación", RESEARCH_PRIORITY_TOOLTIP = "En orden comprueba las opciones de arriba abajo: primero el objeto de la izquierda y después el objeto de la derecha. El menor tiempo de investigación prioriza el objeto disponible cuyo rasgo terminará antes.",
    RESEARCH_PRIORITY_SEQUENCE = "En orden", RESEARCH_PRIORITY_SHORTEST = "Menor tiempo de investigación",
}
UAssistant.AddLanguageStrings("es", moduleStrings)
UAssistant.AddLanguageStrings("es", strings, "REPAIR")
