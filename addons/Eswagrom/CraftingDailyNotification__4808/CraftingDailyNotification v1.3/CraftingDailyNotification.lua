CraftingDailyNotificationSavedVariables = {}

CraftingDailyNotification = {}
local CraftingDailyNotification = CraftingDailyNotification
local LAM = LibAddonMenu2

local COLOR_YELLOW = "|cFFD700"
local COLOR_GREEN  = "|c00FF00"
local COLOR_WHITE  = "|cFFFFFF"
local COLOR_RED    = "|cFF0000"
local COLOR_BLUE   = "|c00FFFF"

local ADDON_NAME = "CraftingDailyNotification"
local PANEL_NAME = "CraftingDailyNotification_Panel"
local DROPDOWN_NAME = "CraftingDailyNotification_RemoveDropdown"

local gameLanguage = GetCVar("language.2")
local languageMap = {
    ["en"] = "en", ["ru"] = "ru", ["fr"] = "fr",
    ["es"] = "es", ["jp"] = "jp", ["de"] = "de",
}
local LANGUAGE = languageMap[gameLanguage] or "en"

local L = {
    ["ru"] = {
        SI_CRAFTINGDAILYNOTIF_ALCHEMY = "|t60:60:/esoui/art/icons/skilllinexp_alchemy.dds|t         |c00FF00Алхимия|r",
        SI_CRAFTINGDAILYNOTIF_BLACKSMITHING = "|t60:60:/esoui/art/icons/antiquities_ayleid_blacksmithing_station_anvil.dds|t         |cb5bfbbКузнечное дело|r",
        SI_CRAFTINGDAILYNOTIF_ENCHANTING = "|t60:60:/esoui/art/icons/housing_sys_str_drufsrune002.dds|t         |cFF7276Зачарование|r",
        SI_CRAFTINGDAILYNOTIF_CLOTHING = "|t60:60:/esoui/art/icons/justice_stolen_clothing_001.dds|t         |cffddcaПортняжное дело|r",
        SI_CRAFTINGDAILYNOTIF_PROVISIONING = "|t60:60:/esoui/art/icons/justice_stolen_food_001.dds|t         |cFFFFFFСнабжение|r",
        SI_CRAFTINGDAILYNOTIF_WOODWORKING = "|t60:60:/esoui/art/icons/crafting_woodworking_rough_ruby_ash.dds|t         |cD2691EСтолярное дело|r",
        SI_CRAFTINGDAILYNOTIF_JEWELRYCRAFTING = "|t60:60:/esoui/art/icons/antiquities_ornate_necklace_5.dds|t         |c1E90FFЮвелирное дело|r",
        SI_CRAFTINGDAILYNOTIF_SKILL_TOOLTIP = "|cff0000Данная настройка только на текущего персонажа!!! Настройте остальных отдельно!|r",
        SI_CRAFTINGDAILYNOTIF_SETTINGS = "|c98fb98Настройки|r",
        SI_CRAFTINGDAILYNOTIF_CRAFTINGS = "|cADD8E6Активные Ремёсла|r",
        SI_CRAFTINGDAILYNOTIF_NOTE = "|c98fb98Отключите отсутствующие ремёсла. Лимит изменится автоматически (7/7 по умолчанию).|r",
        SI_CRAFTINGDAILYNOTIF_CHAT = "|cADD8E6Отправка сообщений в чат|r",
        SI_CRAFTINGDAILYNOTIF_CHAT_N = "|cADD8E6Сообщения в чат. На весь аккаунт.|r",
        SI_CRAFTINGDAILYNOTIF_DELETE = "|cADD8E6Период автоудаления истории|r",
        SI_CRAFTINGDAILYNOTIF_DELETE_N = "|cADD8E6Через сколько дней неактивности записи будут удаляться.|r",
        SI_CRAFTINGDAILYNOTIF_HISTORY = "|c00FF00ИСТОРИЯ ПЕРСОНАЖЕЙ:|r",
        SI_CRAFTINGDAILYNOTIF_INFO = "|cFF0000ВНИМАНИЕ!!!|r Зайдите на каждого персонажа для получения полной истории!",
        SI_CRAFTINGDAILYNOTIF_AUTOCLEANUP = "|cFFD700[Crafting Daily]|r Авточистка: удалено %d устаревших записей.",
        SI_CRAFTINGDAILYNOTIF_ALL_COMPLETED = "Текущий персонаж: |c00FF00%d/%d (%d%%)|r Выполнили на аккаунте: |c00FF00%d/%d|r",
        SI_CRAFTINGDAILYNOTIF_PROGRESS_REPORT = "|cFFFFFFПрогресс персонажей: %s%d|r|cFFFFFF/%s%d|r: %s",
        SI_CRAFTINGDAILYNOTIF_NO_DATA = "\\nНет данных.",
        SI_CRAFTINGDAILYNOTIF_MANAGE_HEADER = "|cADD8E6Управление персонажами|r",
        SI_CRAFTINGDAILYNOTIF_SELECT_CHAR = "Выберите персонажа для удаления",
        SI_CRAFTINGDAILYNOTIF_REMOVE_BTN = "Удалить персонажа",
        SI_CRAFTINGDAILYNOTIF_REMOVED_MSG = "|cFFD700[Crafting Daily]|r Персонаж %s удалён из списка."
    },
    ["en"] = {
        SI_CRAFTINGDAILYNOTIF_ALCHEMY = "|t60:60:/esoui/art/icons/skilllinexp_alchemy.dds|t         |c00FF00Alchemy|r",
        SI_CRAFTINGDAILYNOTIF_BLACKSMITHING = "|t60:60:/esoui/art/icons/antiquities_ayleid_blacksmithing_station_anvil.dds|t         |cb5bfbbBlacksmithing|r",
        SI_CRAFTINGDAILYNOTIF_ENCHANTING = "|t60:60:/esoui/art/icons/housing_sys_str_drufsrune002.dds|t         |cFF7276Enchanting|r",
        SI_CRAFTINGDAILYNOTIF_CLOTHING = "|t60:60:/esoui/art/icons/justice_stolen_clothing_001.dds|t         |cffddcaClothing|r",
        SI_CRAFTINGDAILYNOTIF_PROVISIONING = "|t60:60:/esoui/art/icons/justice_stolen_food_001.dds|t         |cFFFFFFProvisioning|r",
        SI_CRAFTINGDAILYNOTIF_WOODWORKING = "|t60:60:/esoui/art/icons/crafting_woodworking_rough_ruby_ash.dds|t         |cD2691EWoodworking|r",
        SI_CRAFTINGDAILYNOTIF_JEWELRYCRAFTING = "|t60:60:/esoui/art/icons/antiquities_ornate_necklace_5.dds|t         |c1E90FFJewelry Crafting|r",
        SI_CRAFTINGDAILYNOTIF_SKILL_TOOLTIP = "|cff0000This setting is for the current character only!!!|r",
        SI_CRAFTINGDAILYNOTIF_SETTINGS = "|c98fb98Settings|r",
        SI_CRAFTINGDAILYNOTIF_CRAFTINGS = "|cADD8E6Active Crafts|r",
        SI_CRAFTINGDAILYNOTIF_NOTE = "|c98fb98Disable crafts that your character does not have. Default is 7/7.|r",
        SI_CRAFTINGDAILYNOTIF_CHAT = "|cADD8E6Sending messages to chat|r",
        SI_CRAFTINGDAILYNOTIF_CHAT_N = "|cADD8E6Enable or disable chat notifications for the entire account.|r",
        SI_CRAFTINGDAILYNOTIF_DELETE = "|cADD8E6History auto-delete period|r",
        SI_CRAFTINGDAILYNOTIF_DELETE_N = "|cADD8E6Days of inactivity before records are wiped.|r",
        SI_CRAFTINGDAILYNOTIF_HISTORY = "|c00FF00CHARACTER HISTORY:|r",
        SI_CRAFTINGDAILYNOTIF_INFO = "|cFF0000WARNING!!!|r Log in once on each character to sync the history layout!",
        SI_CRAFTINGDAILYNOTIF_AUTOCLEANUP = "|cFFD700[Crafting Daily]|r Auto-cleanup: deleted %d old records.",
        SI_CRAFTINGDAILYNOTIF_ALL_COMPLETED = "Current Character: |c00FF00%d/%d (%d%%)|r Account Completed: |c00FF00%d/%d|r",
        SI_CRAFTINGDAILYNOTIF_PROGRESS_REPORT = "|cFFFFFFCharacter progress: %s%d|r|cFFFFFF/%s%d|r: %s",
        SI_CRAFTINGDAILYNOTIF_NO_DATA = "\\nNo data.",
        SI_CRAFTINGDAILYNOTIF_MANAGE_HEADER = "|cADD8E6Manage Characters|r",
        SI_CRAFTINGDAILYNOTIF_SELECT_CHAR = "Select character to remove",
        SI_CRAFTINGDAILYNOTIF_REMOVE_BTN = "Remove Character",
        SI_CRAFTINGDAILYNOTIF_REMOVED_MSG = "|cFFD700[Crafting Daily]|r Removed %s from saved characters."
    },
    ["fr"] = {
        SI_CRAFTINGDAILYNOTIF_ALCHEMY = "|t60:60:/esoui/art/icons/skilllinexp_alchemy.dds|t         |c00FF00Alchimie|r",
        SI_CRAFTINGDAILYNOTIF_BLACKSMITHING = "|t60:60:/esoui/art/icons/antiquities_ayleid_blacksmithing_station_anvil.dds|t         |cb5bfbbForge|r",
        SI_CRAFTINGDAILYNOTIF_ENCHANTING = "|t60:60:/esoui/art/icons/housing_sys_str_drufsrune002.dds|t         |cFF7276Enchantement|r",
        SI_CRAFTINGDAILYNOTIF_CLOTHING = "|t60:60:/esoui/art/icons/justice_stolen_clothing_001.dds|t         |cffddcaCouture|r",
        SI_CRAFTINGDAILYNOTIF_PROVISIONING = "|t60:60:/esoui/art/icons/justice_stolen_food_001.dds|t         |cFFFFFFApprovisionnement|r",
        SI_CRAFTINGDAILYNOTIF_WOODWORKING = "|t60:60:/esoui/art/icons/crafting_woodworking_rough_ruby_ash.dds|t         |cD2691EMenuiserie|r",
        SI_CRAFTINGDAILYNOTIF_JEWELRYCRAFTING = "|t60:60:/esoui/art/icons/antiquities_ornate_necklace_5.dds|t         |c1E90FFJoaillerie|r",
        SI_CRAFTINGDAILYNOTIF_SKILL_TOOLTIP = "|cff0000Ce réglage s'applique uniquement au personnage actuel !!!|r",
        SI_CRAFTINGDAILYNOTIF_SETTINGS = "|c98fb98Réglages|r",
        SI_CRAFTINGDAILYNOTIF_CRAFTINGS = "|cADD8E6Métiers Actifs|r",
        SI_CRAFTINGDAILYNOTIF_NOTE = "|c98fb98Désactivez les métiers non possédés. La limite s'adapte (7/7 par défaut).|r",
        SI_CRAFTINGDAILYNOTIF_CHAT = "|cADD8E6Envoi de messages dans le chat|r",
        SI_CRAFTINGDAILYNOTIF_CHAT_N = "|cADD8E6Activer/Désactiver les messages pour tout le compte.|r",
        SI_CRAFTINGDAILYNOTIF_DELETE = "|cADD8E6Période d'auto-suppression|r",
        SI_CRAFTINGDAILYNOTIF_DELETE_N = "|cADD8E6Nombre de jours avant suppression des données inactives.|r",
        SI_CRAFTINGDAILYNOTIF_HISTORY = "|c00FF00HISTORIQUE DES PERSONNAGES:|r",
        SI_CRAFTINGDAILYNOTIF_INFO = "|cFF0000ATTENTION!!!|r Connectez-vous sur chaque perso pour actualiser l'historique.",
        SI_CRAFTINGDAILYNOTIF_AUTOCLEANUP = "|cFFD700[Crafting Daily]|r Nettoyage automatique : %d entrées supprimées.",
        SI_CRAFTINGDAILYNOTIF_ALL_COMPLETED = "Perso Actuel: |c00FF00%d/%d (%d%%)|r Compte validé: |c00FF00%d/%d|r",
        SI_CRAFTINGDAILYNOTIF_PROGRESS_REPORT = "|cFFFFFFProgression des personnages : %s%d|r|cFFFFFF/%s%d|r: %s",
        SI_CRAFTINGDAILYNOTIF_NO_DATA = "\\nAucune donnée.",
        SI_CRAFTINGDAILYNOTIF_MANAGE_HEADER = "|cADD8E6Gérer les personnages|r",
        SI_CRAFTINGDAILYNOTIF_SELECT_CHAR = "Sélectionner un personnage à supprimer",
        SI_CRAFTINGDAILYNOTIF_REMOVE_BTN = "Supprimer le personnage",
        SI_CRAFTINGDAILYNOTIF_REMOVED_MSG = "|cFFD700[Crafting Daily]|r Personnage %s supprimé."
    },
    ["es"] = {
        SI_CRAFTINGDAILYNOTIF_ALCHEMY = "|t60:60:/esoui/art/icons/skilllinexp_alchemy.dds|t         |c00FF00Alquimia|r",
        SI_CRAFTINGDAILYNOTIF_BLACKSMITHING = "|t60:60:/esoui/art/icons/antiquities_ayleid_blacksmithing_station_anvil.dds|t         |cb5bfbbHerrería|r",
        SI_CRAFTINGDAILYNOTIF_ENCHANTING = "|t60:60:/esoui/art/icons/housing_sys_str_drufsrune002.dds|t         |cFF7276Encantamiento|r",
        SI_CRAFTINGDAILYNOTIF_CLOTHING = "|t60:60:/esoui/art/icons/justice_stolen_clothing_001.dds|t         |cffddcaSastrería|r",
        SI_CRAFTINGDAILYNOTIF_PROVISIONING = "|t60:60:/esoui/art/icons/justice_stolen_food_001.dds|t         |cFFFFFFAbastecimiento|r",
        SI_CRAFTINGDAILYNOTIF_WOODWORKING = "|t60:60:/esoui/art/icons/crafting_woodworking_rough_ruby_ash.dds|t         |cD2691ECarpintería|r",
        SI_CRAFTINGDAILYNOTIF_JEWELRYCRAFTING = "|t60:60:/esoui/art/icons/antiquities_ornate_necklace_5.dds|t         |c1E90FFArtículos de Joyería|r",
        SI_CRAFTINGDAILYNOTIF_SKILL_TOOLTIP = "|cff0000¡Esta configuración es solo para el personaje actual!|r",
        SI_CRAFTINGDAILYNOTIF_SETTINGS = "|c98fb98Configuraciones|r",
        SI_CRAFTINGDAILYNOTIF_CRAFTINGS = "|cADD8E6Oficios Activos|r",
        SI_CRAFTINGDAILYNOTIF_NOTE = "|c98fb98Desactiva los oficios que no tengas. Límite automático (7/7 por defecto).|r",
        SI_CRAFTINGDAILYNOTIF_CHAT = "|cADD8E6Envío de mensajes al chat|r",
        SI_CRAFTINGDAILYNOTIF_CHAT_N = "|c00FF00Esta configuración es para toda la cuenta.|r",
        SI_CRAFTINGDAILYNOTIF_DELETE = "|cADD8E6Período de autoborrado|r",
        SI_CRAFTINGDAILYNOTIF_DELETE_N = "|c00FF00Días de inactividad antes de borrar registros.|r",
        SI_CRAFTINGDAILYNOTIF_HISTORY = "|c00FF00HISTORIAL DE PERSONAJES:|r",
        SI_CRAFTINGDAILYNOTIF_INFO = "|cFF0000¡ATENCIÓN!!!|r Inicia sesión con cada personaje para guardar su historial.",
        SI_CRAFTINGDAILYNOTIF_AUTOCLEANUP = "|cFFD700[Crafting Daily]|r Limpieza: eliminados %d registros antiguos.",
        SI_CRAFTINGDAILYNOTIF_ALL_COMPLETED = "Personaje actual: |c00FF00%d/%d (%d%%)|r Cuenta: |c00FF00%d/%d|r",
        SI_CRAFTINGDAILYNOTIF_PROGRESS_REPORT = "|cFFFFFFProgreso de personajes: %s%d|r|cFFFFFF/%s%d|r: %s",
        SI_CRAFTINGDAILYNOTIF_NO_DATA = "\\nSin datos.",
        SI_CRAFTINGDAILYNOTIF_MANAGE_HEADER = "|cADD8E6Gestionar personajes|r",
        SI_CRAFTINGDAILYNOTIF_SELECT_CHAR = "Seleccionar personaje para eliminar",
        SI_CRAFTINGDAILYNOTIF_REMOVE_BTN = "Eliminar personaje",
        SI_CRAFTINGDAILYNOTIF_REMOVED_MSG = "|cFFD700[Crafting Daily]|r Personaje %s eliminado."
    },
    ["jp"] = {
        SI_CRAFTINGDAILYNOTIF_ALCHEMY = "|t60:60:/esoui/art/icons/skilllinexp_alchemy.dds|t         |c00FF00錬金術|r",
        SI_CRAFTINGDAILYNOTIF_BLACKSMITHING = "|t60:60:/esoui/art/icons/antiquities_ayleid_blacksmithing_station_anvil.dds|t         |cb5bfbb鍛冶|r",
        SI_CRAFTINGDAILYNOTIF_ENCHANTING = "|t60:60:/esoui/art/icons/housing_sys_str_drufsrune002.dds|t         |cFF7276付呪|r",
        SI_CRAFTINGDAILYNOTIF_CLOTHING = "|t60:60:/esoui/art/icons/justice_stolen_clothing_001.dds|t         |cffddca裁縫|r",
        SI_CRAFTINGDAILYNOTIF_PROVISIONING = "|t60:60:/esoui/art/icons/justice_stolen_food_001.dds|t         |cFFFFFF調理|r",
        SI_CRAFTINGDAILYNOTIF_WOODWORKING = "|t60:60:/esoui/art/icons/crafting_woodworking_rough_ruby_ash.dds|t         |cD2691E木工|r",
        SI_CRAFTINGDAILYNOTIF_JEWELRYCRAFTING = "|t60:60:/esoui/art/icons/antiquities_ornate_necklace_5.dds|t         |c1E90FF宝飾|r",
        SI_CRAFTINGDAILYNOTIF_SKILL_TOOLTIP = "|cff0000この設定は現在のキャラクターにのみ適用されます。|r",
        SI_CRAFTINGDAILYNOTIF_SETTINGS = "|c98fb98設定|r",
        SI_CRAFTINGDAILYNOTIF_CRAFTINGS = "|cADD8E6アクティブなクラフト|r",
        SI_CRAFTINGDAILYNOTIF_NOTE = "|c98fb98未修得のクラフトを無効にしてください。上限は自動調整されます。|r",
        SI_CRAFTINGDAILYNOTIF_CHAT = "|cADD8E6チャットへのメッセージ送信|r",
        SI_CRAFTINGDAILYNOTIF_CHAT_N = "|c00FF00この設定はアカウント全体に適用されます。|r",
        SI_CRAFTINGDAILYNOTIF_DELETE = "|cADD8E6履歴の自動削除期間|r",
        SI_CRAFTINGDAILYNOTIF_DELETE_N = "|c00FF00何日後に古い記録を自動削除するか指定します。|r",
        SI_CRAFTINGDAILYNOTIF_HISTORY = "|c00FF00キャラクター履歴:|r",
        SI_CRAFTINGDAILYNOTIF_INFO = "|cFF0000注意!!!|r 同期のため、全キャラに一度ログインしてください！",
        SI_CRAFTINGDAILYNOTIF_AUTOCLEANUP = "|cFFD700[Crafting Daily]|r クリーンアップ：古い記録を%d件削除しました。",
        SI_CRAFTINGDAILYNOTIF_ALL_COMPLETED = "現在のキャラ: |c00FF00%d/%d (%d%%)|r アカウント完了数: |c00FF00%d/%d|r",
        SI_CRAFTINGDAILYNOTIF_PROGRESS_REPORT = "|cFFFFFFキャラクターの進捗状況: %s%d|r|cFFFFFF/%s%d|r: %s",
        SI_CRAFTINGDAILYNOTIF_NO_DATA = "\\nデータなし。",
        SI_CRAFTINGDAILYNOTIF_MANAGE_HEADER = "|cADD8E6キャラクター管理|r",
        SI_CRAFTINGDAILYNOTIF_SELECT_CHAR = "削除するキャラクターを選択",
        SI_CRAFTINGDAILYNOTIF_REMOVE_BTN = "キャラクターを削除",
        SI_CRAFTINGDAILYNOTIF_REMOVED_MSG = "|cFFD700[Crafting Daily]|r %s をリストから削除しました。"
    },
    ["de"] = {
        SI_CRAFTINGDAILYNOTIF_ALCHEMY = "|t60:60:/esoui/art/icons/skilllinexp_alchemy.dds|t         |c00FF00Alchemie|r",
        SI_CRAFTINGDAILYNOTIF_BLACKSMITHING = "|t60:60:/esoui/art/icons/antiquities_ayleid_blacksmithing_station_anvil.dds|t         |cb5bfbbSchmiedekunst|r",
        SI_CRAFTINGDAILYNOTIF_ENCHANTING = "|t60:60:/esoui/art/icons/housing_sys_str_drufsrune002.dds|t         |cFF7276Verzauberung|r",
        SI_CRAFTINGDAILYNOTIF_CLOTHING = "|t60:60:/esoui/art/icons/justice_stolen_clothing_001.dds|t         |cffddcaSchneiderei|r",
        SI_CRAFTINGDAILYNOTIF_PROVISIONING = "|t60:60:/esoui/art/icons/justice_stolen_food_001.dds|t         |cFFFFFFVersorgung|r",
        SI_CRAFTINGDAILYNOTIF_WOODWORKING = "|t60:60:/esoui/art/icons/crafting_woodworking_rough_ruby_ash.dds|t         |cD2691ETischlerei|r",
        SI_CRAFTINGDAILYNOTIF_JEWELRYCRAFTING = "|t60:60:/esoui/art/icons/antiquities_ornate_necklace_5.dds|t         |c1E90FFJuwelierkunst|r",
        SI_CRAFTINGDAILYNOTIF_SKILL_TOOLTIP = "|cff0000Diese Einstellung gilt nur für den aktuellen Charakter!!!|r",
        SI_CRAFTINGDAILYNOTIF_SETTINGS = "|c98fb98Einstellungen|r",
        SI_CRAFTINGDAILYNOTIF_CRAFTINGS = "|cADD8E6Aktive Handwerke|r",
        SI_CRAFTINGDAILYNOTIF_NOTE = "|c98fb98Deaktivieren Sie Handwerke ohne Freischaltung. Limit passt sich an (7/7 Standard).|r",
        SI_CRAFTINGDAILYNOTIF_CHAT = "|cADD8E6Nachrichten senden im Chat|r",
        SI_CRAFTINGDAILYNOTIF_CHAT_N = "|c00FF00Diese Einstellung gilt für das gesamte Konto.|r",
        SI_CRAFTINGDAILYNOTIF_DELETE = "|cADD8E6Zeitraum für Auto-Löschung|r",
        SI_CRAFTINGDAILYNOTIF_DELETE_N = "|c00FF00Inaktive Tage bis Datensätze gelöscht werden.|r",
        SI_CRAFTINGDAILYNOTIF_HISTORY = "|c00FF00CHARAKTER-HISTORIE:|r",
        SI_CRAFTINGDAILYNOTIF_INFO = "|cFF0000ACHTUNG!!!|r Loggen Sie sich bei allen Charakteren ein zum Synchronisieren.",
        SI_CRAFTINGDAILYNOTIF_AUTOCLEANUP = "|cFFD700[Crafting Daily]|r Bereinigung: %d alte Einträge gelöscht.",
        SI_CRAFTINGDAILYNOTIF_ALL_COMPLETED = "Charakter: |c00FF00%d/%d (%d%%)|r Konto-Fortschritt: |c00FF00%d/%d|r",
        SI_CRAFTINGDAILYNOTIF_PROGRESS_REPORT = "|cFFFFFFFortschritt der Charaktere: %s%d|r|cFFFFFF/%s%d|r: %s",
        SI_CRAFTINGDAILYNOTIF_NO_DATA = "\\nKeine Daten.",
        SI_CRAFTINGDAILYNOTIF_MANAGE_HEADER = "|cADD8E6Charaktere verwalten|r",
        SI_CRAFTINGDAILYNOTIF_SELECT_CHAR = "Charakter zum Entfernen auswählen",
        SI_CRAFTINGDAILYNOTIF_REMOVE_BTN = "Charakter entfernen",
        SI_CRAFTINGDAILYNOTIF_REMOVED_MSG = "|cFFD700[Crafting Daily]|r %s wurde aus der Liste entfernt."
    }
}

local STRINGS = L[LANGUAGE]
L = nil

CraftingDailyNotification.lastProgressMessage = nil
CraftingDailyNotification.allCompletedReported = false
CraftingDailyNotification.panelCreated = false
CraftingDailyNotification.selectedCharToRemove = nil
CraftingDailyNotification.pendingItemCheck = false

CraftingDailyNotification.CRAFTING_SKILLS = {
    { name = STRINGS.SI_CRAFTINGDAILYNOTIF_ALCHEMY, enabled = true },
    { name = STRINGS.SI_CRAFTINGDAILYNOTIF_ENCHANTING, enabled = true },
    { name = STRINGS.SI_CRAFTINGDAILYNOTIF_BLACKSMITHING, enabled = true },
    { name = STRINGS.SI_CRAFTINGDAILYNOTIF_CLOTHING, enabled = true },
    { name = STRINGS.SI_CRAFTINGDAILYNOTIF_PROVISIONING, enabled = true },
    { name = STRINGS.SI_CRAFTINGDAILYNOTIF_WOODWORKING, enabled = true },
    { name = STRINGS.SI_CRAFTINGDAILYNOTIF_JEWELRYCRAFTING, enabled = true }
}

local TRACKED_ITEM_IDS = {
    [57851]=true, [58131]=true, [58503]=true, [58504]=true, [58505]=true, [58506]=true, [58507]=true, [58508]=true, [58509]=true, [71234]=true, [121298]=true,
    [58519]=true, [58520]=true, [58521]=true, [58522]=true, [58523]=true, [58524]=true, [58525]=true, [58526]=true, [58527]=true, [71233]=true, [121297]=true,
    [147607]=true, [147608]=true, [147609]=true, [147610]=true, [147611]=true, [147612]=true, [147613]=true, [147614]=true, [147615]=true, [147616]=true,
    [58528]=true, [58529]=true, [58530]=true, [58531]=true, [58532]=true, [58533]=true, [58534]=true, [59735]=true, [59736]=true, [71236]=true, [121300]=true,
    [59705]=true, [59706]=true, [59707]=true, [59708]=true, [59709]=true, [59710]=true, [71238]=true, [121302]=true, [59714]=true, [59715]=true, [59716]=true,
    [59717]=true, [59718]=true, [59719]=true, [59720]=true, [59721]=true, [59723]=true, [59724]=true, [59725]=true, [71237]=true, [121301]=true, [58510]=true,
    [58511]=true, [58512]=true, [58513]=true, [58514]=true, [58515]=true, [58516]=true, [58517]=true, [58518]=true, [71235]=true, [121299]=true, [138801]=true,
    [138802]=true, [138803]=true, [138804]=true, [138805]=true
}

local function CustomGetDateString(timestamp)
    return os.date("%d.%m.%Y", timestamp)
end

local CURRENT_CHAR = GetUnitName("player")
local CURRENT_ACCOUNT = GetDisplayName()

function CraftingDailyNotification:CraftingDaily_CheckAllAccounts()
    local todayTimestamp = os.time(os.date("!*t"))
    CraftingDailyNotificationSavedVariables._globalLastCleanupTimestamp = todayTimestamp

    for accountKey, accountData in pairs(CraftingDailyNotificationSavedVariables) do
        if type(accountKey) == "string" and type(accountData) == "table" and accountKey:sub(1, 1) == "@" then
            local cleanupDays = (accountData.settings and accountData.settings.accountCleanupDays) or 300
            local thresholdTimestamp = todayTimestamp - (cleanupDays * 86400)
            local removedCount = 0

            for charName, charData in pairs(accountData) do
                if charName ~= "settings" and type(charData) == "table" and charData.lastActivityDateTS then
                    if charData.lastActivityDateTS < thresholdTimestamp then
                        accountData[charName] = nil
                        removedCount = removedCount + 1
                    end
                end
            end

            if accountData.settings and accountData.settings.enableChatMessages and removedCount > 0 then
                d(string.format(STRINGS.SI_CRAFTINGDAILYNOTIF_AUTOCLEANUP, removedCount))
            end
        end
    end
end

function CraftingDailyNotification:Initialize()
    self:CreateSettings()
    self:InitializeSavedVariables()
    self:CraftingDaily_CheckAllAccounts()
    self:RegisterEvents()
    self:RegisterSlashCommands()
end

function CraftingDailyNotification:InitializeSavedVariables()
    local now = os.time()
    local today = CustomGetDateString(now)

    if not CraftingDailyNotificationSavedVariables[CURRENT_ACCOUNT] then
        CraftingDailyNotificationSavedVariables[CURRENT_ACCOUNT] = {}
    end

    local accountTable = CraftingDailyNotificationSavedVariables[CURRENT_ACCOUNT]
    if not accountTable.settings then
        accountTable.settings = { enableChatMessages = true, accountCleanupDays = 300 }
    end

    local charTable = accountTable[CURRENT_CHAR]
    if not charTable then
        charTable = {
            lastActivityDateTS = now,
            firstSeenTS = now,
            todayCount = 0,
            isCompletedForToday = false,
            craftingSkills = {}
        }
        accountTable[CURRENT_CHAR] = charTable
    else
        charTable.lastActivityDateTS = charTable.lastActivityDateTS or now
        charTable.firstSeenTS = charTable.firstSeenTS or charTable.lastActivityDateTS
        charTable.craftingSkills = charTable.craftingSkills or {}
    end

    for i = 1, #self.CRAFTING_SKILLS do
        local skill = self.CRAFTING_SKILLS[i]
        if charTable.craftingSkills[skill.name] == nil then
            charTable.craftingSkills[skill.name] = skill.enabled
        end
    end

    self:ResetAllCharactersForNewDay(CURRENT_ACCOUNT, today)

    if CustomGetDateString(charTable.lastActivityDateTS) ~= today then
        charTable.lastActivityDateTS = now
        charTable.todayCount = 0
        charTable.isCompletedForToday = false
    end

    zo_callLater(function() self:SendAccountProgressReport(CURRENT_ACCOUNT, false) end, 500)
    self:RefreshCharacterDropdown()
end

function CraftingDailyNotification:ResetAllCharactersForNewDay(accountKey, today)
    today = today or CustomGetDateString(os.time())
    local accountTable = CraftingDailyNotificationSavedVariables[accountKey]

    if accountTable then
        for charName, charData in pairs(accountTable) do
            if type(charData) == "table" and charName ~= "settings" and charData.lastActivityDateTS then
                if CustomGetDateString(charData.lastActivityDateTS) ~= today then
                    charData.todayCount = 0
                    charData.isCompletedForToday = false
                end
            end
        end
    end

    if CraftingDailyNotificationSavedVariables._globalNotifyDate ~= today then
        CraftingDailyNotification.allCompletedReported = false
        CraftingDailyNotificationSavedVariables._globalNotifyDate = today
    end
end

-- Runs lightweight item count update during quest turn-in without touching LAM UI
function CraftingDailyNotification:OnItemAdded(_, bagId, slotIndex, _, _, _, stackCountChange)
    if stackCountChange <= 0 then return end

    local itemId = GetItemId(bagId, slotIndex)
    if not TRACKED_ITEM_IDS[itemId] then return end

    local data = CraftingDailyNotificationSavedVariables[CURRENT_ACCOUNT][CURRENT_CHAR]
    if not data or not data.todayCount then return end

    data.todayCount = data.todayCount + stackCountChange
    data.lastActivityDateTS = os.time()

    -- Coalesce multiple coffer rewards into a single deferred chat report after quest turn-in finishes
    if not self.pendingItemCheck then
        self.pendingItemCheck = true
        zo_callLater(function()
            self.pendingItemCheck = false
            self:CheckAndSendCompletionStatus(data.todayCount)
            self:SendAccountProgressReport(CURRENT_ACCOUNT, false)
        end, 350)
    end
end

function CraftingDailyNotification:GetCharacterSkillLimit(charData)
    local count = 0
    local skills = charData and charData.craftingSkills
    if not skills then return 0 end

    for i = 1, #self.CRAFTING_SKILLS do
        if skills[self.CRAFTING_SKILLS[i].name] == true then
            count = count + 1
        end
    end
    return count
end

function CraftingDailyNotification:CheckAndSendCompletionStatus(currentCount)
    local accountTable = CraftingDailyNotificationSavedVariables[CURRENT_ACCOUNT]
    local data = accountTable[CURRENT_CHAR]
    if not data then return end

    local limit = self:GetCharacterSkillLimit(data)
    if limit > 0 and currentCount >= limit and not data.isCompletedForToday then
        data.isCompletedForToday = true

        local totalChars, completedChars = 0, 0
        local thresholdSec = (accountTable.settings.accountCleanupDays or 300) * 86400
        local now = os.time()

        for cName, cData in pairs(accountTable) do
            if type(cData) == "table" and cName ~= "settings" and cData.lastActivityDateTS then
                if (now - cData.lastActivityDateTS) <= thresholdSec then
                    totalChars = totalChars + 1
                    local personalLimit = self:GetCharacterSkillLimit(cData)
                    if personalLimit > 0 and cData.todayCount >= personalLimit then
                        completedChars = completedChars + 1
                    end
                end
            end
        end

        CHAT_SYSTEM:AddMessage(string.format(
            STRINGS.SI_CRAFTINGDAILYNOTIF_ALL_COMPLETED,
            currentCount, limit, math.floor((currentCount / limit) * 100),
            completedChars, totalChars
        ))
    end
end

function CraftingDailyNotification:GetSortedAccountCharacters(accountKey)
    local accountTable = CraftingDailyNotificationSavedVariables[accountKey]
    if not accountTable then return {} end

    local sortedChars = {}
    local thresholdSec = ((accountTable.settings and accountTable.settings.accountCleanupDays) or 300) * 86400
    local now = os.time()

    for charName, data in pairs(accountTable) do
        if type(data) == "table" and charName ~= "settings" and data.lastActivityDateTS then
            if (now - data.lastActivityDateTS) <= thresholdSec then
                sortedChars[#sortedChars + 1] = {
                    name = charName,
                    data = data,
                    order = data.firstSeenTS or data.lastActivityDateTS or 0
                }
            end
        end
    end

    table.sort(sortedChars, function(a, b)
        if a.order == b.order then
            return a.name < b.name
        end
        return a.order < b.order
    end)

    return sortedChars
end

function CraftingDailyNotification:SendAccountProgressReport(accountKey, forcePrint)
    local accountTable = CraftingDailyNotificationSavedVariables[accountKey]
    if not accountTable then return end
    if not forcePrint and CraftingDailyNotification.allCompletedReported then return end

    local totalChars, completedChars, incompleteChars = 0, 0, {}
    local sortedChars = self:GetSortedAccountCharacters(accountKey)

    for i = 1, #sortedChars do
        local entry = sortedChars[i]
        local charName, data = entry.name, entry.data
        totalChars = totalChars + 1

        local personalLimit = self:GetCharacterSkillLimit(data)
        if personalLimit > 0 then
            if data.todayCount < personalLimit then
                local nameColor = (charName == CURRENT_CHAR) and COLOR_BLUE or COLOR_RED
                incompleteChars[#incompleteChars + 1] = string.format("%s%s|r (%d/%d)", nameColor, charName, data.todayCount, personalLimit)
            else
                completedChars = completedChars + 1
            end
        end
    end

    if totalChars == 0 then return end

    if #incompleteChars > 0 then
        local currentStatus = string.format("%d/%d", completedChars, totalChars)
        if forcePrint or CraftingDailyNotification.lastProgressMessage ~= currentStatus then
            if forcePrint or accountTable.settings.enableChatMessages then
                local incompleteList = table.concat(incompleteChars, ", ")
                CHAT_SYSTEM:AddMessage(string.format(
                    STRINGS.SI_CRAFTINGDAILYNOTIF_PROGRESS_REPORT,
                    COLOR_GREEN, completedChars, COLOR_YELLOW, totalChars, incompleteList
                ))
            end
            CraftingDailyNotification.lastProgressMessage = currentStatus
        end
    else
        CraftingDailyNotification.allCompletedReported = true
        CraftingDailyNotification.lastProgressMessage = nil
        if forcePrint then
            CHAT_SYSTEM:AddMessage(string.format("|cFFD700[Crafting Daily]|r All characters completed (%d/%d)!", completedChars, totalChars))
        end
    end
end

function CraftingDailyNotification:GetCharacterHistorySummary()
    local sortedChars = self:GetSortedAccountCharacters(CURRENT_ACCOUNT)
    if #sortedChars == 0 then return STRINGS.SI_CRAFTINGDAILYNOTIF_NO_DATA end

    local lines = { "" }
    for i = 1, #sortedChars do
        local entry = sortedChars[i]
        local charName, data = entry.name, entry.data
        local limit = self:GetCharacterSkillLimit(data)

        if limit > 0 then
            local color = (data.todayCount < limit) and COLOR_RED or ((data.todayCount == 0) and COLOR_WHITE or COLOR_GREEN)
            local dateStr = CustomGetDateString(data.lastActivityDateTS)
            local d, m, y = string.match(dateStr or "", "(%d+)%.(%d+)%.(%d+)")
            lines[#lines + 1] = string.format("%s [%s.%s/%s] - %s%d/%d|r", charName, d or "00", m or "00", y or "00", color, data.todayCount, limit)
        end
    end

    return #lines > 1 and table.concat(lines, "\n") or STRINGS.SI_CRAFTINGDAILYNOTIF_NO_DATA
end

function CraftingDailyNotification:GetRemovableCharacterList()
    local choices = {}
    local sortedChars = self:GetSortedAccountCharacters(CURRENT_ACCOUNT)
    for i = 1, #sortedChars do
        local charName = sortedChars[i].name
        if charName ~= CURRENT_CHAR then
            choices[#choices + 1] = charName
        end
    end
    return choices
end

function CraftingDailyNotification:RefreshCharacterDropdown()
    local dropdown = WINDOW_MANAGER:GetControlByName(DROPDOWN_NAME)
    if dropdown and dropdown.UpdateChoices then
        local choices = self:GetRemovableCharacterList()
        dropdown:UpdateChoices(choices)
        if not choices or #choices == 0 then
            self.selectedCharToRemove = nil
        end
    end
end

function CraftingDailyNotification:RemoveCharacter(targetName)
    if not targetName or targetName == "" then
        CHAT_SYSTEM:AddMessage("|cFFD700[Crafting Daily]|r Usage: /cdremove Character Name")
        return false
    end

    local accountTable = CraftingDailyNotificationSavedVariables[CURRENT_ACCOUNT]
    if not accountTable then return false end

    local matchedKey = nil
    local lowerTarget = targetName:lower()

    for charName, data in pairs(accountTable) do
        if charName ~= "settings" and type(data) == "table" then
            if charName:lower() == lowerTarget then
                matchedKey = charName
                break
            end
        end
    end

    if not matchedKey then
        CHAT_SYSTEM:AddMessage(string.format("|cFFD700[Crafting Daily]|r Character '%s' not found.", targetName))
        return false
    end

    if matchedKey == CURRENT_CHAR then
        CHAT_SYSTEM:AddMessage("|cFFD700[Crafting Daily]|r Cannot remove the currently logged-in character.")
        return false
    end

    accountTable[matchedKey] = nil
    self.selectedCharToRemove = nil
    CraftingDailyNotification.lastProgressMessage = nil
    CraftingDailyNotification.allCompletedReported = false

    CHAT_SYSTEM:AddMessage(string.format(STRINGS.SI_CRAFTINGDAILYNOTIF_REMOVED_MSG, matchedKey))
    self:RefreshCharacterDropdown()
    self:RefreshPanel()
    self:SendAccountProgressReport(CURRENT_ACCOUNT, true)
    return true
end

function CraftingDailyNotification:RegisterSlashCommands()
    SLASH_COMMANDS["/cdremove"] = function(args)
        local trimmed = args and args:match("^%s*(.-)%s*$") or ""
        self:RemoveCharacter(trimmed)
    end

    SLASH_COMMANDS["/cdaily"] = function()
        self:SendAccountProgressReport(CURRENT_ACCOUNT, true)
    end
end

function CraftingDailyNotification:CreateSettings()
    if self.panelCreated then return end
    local panelData = {
        type = "panel",
        name = "|c98fb98Crafting Daily Notification|r",
        author = "|c00FF00@Eswagrom & lousytourist + AI help|r",
        version = "|cff80801.3|r",
        registerForRefresh = true
    }
    LAM:RegisterAddonPanel(PANEL_NAME, panelData)

    local mainControls = {
        { type = "header", name = STRINGS.SI_CRAFTINGDAILYNOTIF_CRAFTINGS, width = "full" },
        { type = "description", text = STRINGS.SI_CRAFTINGDAILYNOTIF_NOTE },
        { type = "header", width = "full" }
    }

    for i = 1, #self.CRAFTING_SKILLS do
        local skill = self.CRAFTING_SKILLS[i]
        mainControls[#mainControls + 1] = {
            type = "checkbox",
            name = skill.name,
            tooltip = STRINGS.SI_CRAFTINGDAILYNOTIF_SKILL_TOOLTIP,
            getFunc = function()
                local charData = CraftingDailyNotificationSavedVariables[CURRENT_ACCOUNT] and CraftingDailyNotificationSavedVariables[CURRENT_ACCOUNT][CURRENT_CHAR]
                if charData and charData.craftingSkills and charData.craftingSkills[skill.name] ~= nil then
                    return charData.craftingSkills[skill.name]
                end
                return true
            end,
            setFunc = function(value)
                local charData = CraftingDailyNotificationSavedVariables[CURRENT_ACCOUNT][CURRENT_CHAR]
                charData.craftingSkills = charData.craftingSkills or {}
                charData.craftingSkills[skill.name] = value
                CraftingDailyNotification.lastProgressMessage = nil
                self:SendAccountProgressReport(CURRENT_ACCOUNT, false)
            end,
            default = true,
            width = "half"
        }
    end

    mainControls[#mainControls + 1] = { type = "header", width = "full" }
    mainControls[#mainControls + 1] = {
        type = "checkbox",
        name = STRINGS.SI_CRAFTINGDAILYNOTIF_CHAT,
        tooltip = STRINGS.SI_CRAFTINGDAILYNOTIF_CHAT_N,
        getFunc = function()
            local settings = CraftingDailyNotificationSavedVariables[CURRENT_ACCOUNT] and CraftingDailyNotificationSavedVariables[CURRENT_ACCOUNT].settings
            return settings and settings.enableChatMessages or false
        end,
        setFunc = function(value)
            CraftingDailyNotificationSavedVariables[CURRENT_ACCOUNT].settings.enableChatMessages = value
            self:RefreshPanel()
        end,
        default = true,
        width = "full"
    }

    mainControls[#mainControls + 1] = {
        type = "slider",
        name = STRINGS.SI_CRAFTINGDAILYNOTIF_DELETE,
        tooltip = STRINGS.SI_CRAFTINGDAILYNOTIF_DELETE_N,
        min = 2, max = 360, step = 1, decimals = 0,
        getFunc = function()
            local settings = CraftingDailyNotificationSavedVariables[CURRENT_ACCOUNT] and CraftingDailyNotificationSavedVariables[CURRENT_ACCOUNT].settings
            return settings and settings.accountCleanupDays or 300
        end,
        setFunc = function(value)
            CraftingDailyNotificationSavedVariables[CURRENT_ACCOUNT].settings.accountCleanupDays = value
            self:CraftingDaily_CheckAllAccounts()
            self:RefreshCharacterDropdown()
            self:RefreshPanel()
        end,
        default = 300,
        width = "full"
    }

    mainControls[#mainControls + 1] = { type = "header", name = STRINGS.SI_CRAFTINGDAILYNOTIF_MANAGE_HEADER, width = "full" }
    mainControls[#mainControls + 1] = {
        type = "dropdown",
        name = STRINGS.SI_CRAFTINGDAILYNOTIF_SELECT_CHAR,
        choices = self:GetRemovableCharacterList(),
        getFunc = function() return self.selectedCharToRemove end,
        setFunc = function(value) self.selectedCharToRemove = value end,
        width = "half",
        reference = DROPDOWN_NAME
    }
    mainControls[#mainControls + 1] = {
        type = "button",
        name = STRINGS.SI_CRAFTINGDAILYNOTIF_REMOVE_BTN,
        func = function()
            if self.selectedCharToRemove then
                self:RemoveCharacter(self.selectedCharToRemove)
            end
        end,
        disabled = function() return self.selectedCharToRemove == nil end,
        isDangerous = true,
        width = "half"
    }

    local optionsData = {
        { type = "submenu", name = STRINGS.SI_CRAFTINGDAILYNOTIF_SETTINGS, controls = mainControls },
        { type = "description", title = STRINGS.SI_CRAFTINGDAILYNOTIF_HISTORY },
        { type = "description", text = function() return self:GetCharacterHistorySummary() end },
        { type = "header", color = COLOR_WHITE, width = "full" },
        { type = "description", title = STRINGS.SI_CRAFTINGDAILYNOTIF_INFO }
    }

    LAM:RegisterOptionControls(PANEL_NAME, optionsData)
    self.panelCreated = true
end

function CraftingDailyNotification:RefreshPanel()
    -- Only fire LAM-RefreshPanel if the Addon Settings menu is actually open
    local panelControl = WINDOW_MANAGER:GetControlByName(PANEL_NAME)
    if self.panelCreated and panelControl and not panelControl:IsHidden() then
        CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", PANEL_NAME)
    end
end

function CraftingDailyNotification:RegisterEvents()
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(...) self:OnItemAdded(...) end)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_GAMEPLAY_DAY_TIME_CHANGED, function()
        self:ResetAllCharactersForNewDay(CURRENT_ACCOUNT)
        self:CraftingDaily_CheckAllAccounts()
    end)

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, function()
        self:ResetAllCharactersForNewDay(CURRENT_ACCOUNT)
    end)
end

local function OnAddonLoaded(event, addonName)
    if addonName == ADDON_NAME then
        EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
        CraftingDailyNotification:Initialize()
    end
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)
