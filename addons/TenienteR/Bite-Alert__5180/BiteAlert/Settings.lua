-- Nombre, versión de SavedVariables y valores por defecto del addon.
BiteAlert = BiteAlert or {}

-- Nombres con los que puede cargar el juego: estable y Dev
BiteAlert.ADDON_NAMES = {
    BiteAlert = "BiteAlert_SV",
    BiteAlertDev = "BiteAlertDev_SV",
}

-- Subir solo si cambia la estructura de las SavedVariables
BiteAlert.svVersion = 1

BiteAlert.defaults = {
    enabled = true,
    offsetX = 125,
    offsetY = -25,
    soundEnabled = true,
}
