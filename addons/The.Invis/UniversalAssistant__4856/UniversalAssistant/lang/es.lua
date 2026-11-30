local strings = {
    ADDON_NAME = "Universal Assistant",
    SHOW_WELCOME = "Mostrar mensaje de bienvenida",
    SHOW_WELCOME_TOOLTIP = "Muestra un mensaje de bienvenida en el chat al iniciar sesión con un personaje.",
    WELCOME_MESSAGE = "|cFFFFFF[|r|c3A92FFU|r|cFFFFFFniversal|r|cFFFF00A|r|cFFFFFFssistant]|r a tu servicio.",
    LANGUAGE = "Idioma",
    AUTO_LANGUAGE = "Seleccionar automáticamente el idioma del add-on",
    AUTO_LANGUAGE_TOOLTIP = "Usa el idioma del cliente de ESO cuando está disponible. De lo contrario, se usa inglés.",
    ACCOUNT_WIDE = "Usar ajustes de toda la cuenta",
    ACCOUNT_WIDE_TOOLTIP = "Usa un perfil de ajustes para todos los personajes. Un nuevo perfil de personaje comienza con los ajustes desactivados predeterminados.",
    PROFILE_SETTINGS = "Perfiles de ajustes",
    PROFILE_SETTINGS_TOOLTIP = "Administra los ajustes de toda la cuenta o ajustes separados para cada personaje.",
    PROFILE_ACCOUNT_WIDE = "Toda la cuenta",
    ACTIVE_PROFILE = "Perfil activo",
    ACTIVE_PROFILE_TOOLTIP = "El perfil de ajustes que se está usando actualmente.",
    COPY_SETTINGS_FROM = "Copiar ajustes desde",
    COPY_SETTINGS_FROM_TOOLTIP = "Selecciona el perfil de otro personaje cuyos ajustes se deben copiar.",
    CONFIRM_COPY = "Confirmar copia",
    CONFIRM_COPY_TOOLTIP = "Abre una confirmación para copiar el perfil seleccionado.",
    PROFILE_COPY_CONFIRM_TITLE = "Copiar ajustes",
    PROFILE_COPY_CONFIRM_TEXT = "¿Copiar los ajustes del perfil « %s » al perfil « %s »? Los ajustes actuales del perfil « %s » se sobrescribirán.",
    DELETE_PROFILE = "Eliminar perfil de ajustes",
    DELETE_PROFILE_TOOLTIP = "Selecciona otro perfil de personaje para eliminar.",
    CONFIRM_DELETE = "Confirmar eliminación",
    CONFIRM_DELETE_TOOLTIP = "Abre una confirmación para eliminar el perfil seleccionado.",
    PROFILE_DELETE_CONFIRM_TITLE = "Eliminar perfil",
    PROFILE_DELETE_CONFIRM_TEXT = "¿Eliminar el perfil de ajustes « %s »? Esta acción no se puede deshacer.",
    MASS_DECONSTRUCT = "Desconstrucción masiva",
}

local ua = UAssistant
ua.RegisterLanguage("es", "Espanol", strings)
ZO_CreateStringId("SI_UA_ADDON_NAME", strings.ADDON_NAME)
ZO_CreateStringId("SI_BINDING_NAME_UA_DECONSTRUCT", strings.MASS_DECONSTRUCT)
