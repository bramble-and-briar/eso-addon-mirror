-- QuestBoard: ESO görev ve bölüm başlığı eklentisi
-- Gerekli QuestBoard.txt satırı:
-- ## SavedVariables: QuestBoardSavedVariables
-- Bindings.xml

local ADDON_NAME = "QuestBoard"
local PAGE_SIZE = 20
local MAX_TASK_CHARS = 300
local MAX_TABS = 10
local DEFAULT_TAB_COUNT = 5
local TABS_ROW1_Y = 90
local TABS_ROW2_Y = 118
local LIST_TOP_1ROW = 122
local LIST_TOP_2ROW = 150
local BOTTOM_PAD = 80
local MIN_WINDOW_WIDTH = 400
local MIN_WINDOW_HEIGHT = 360
local MAX_WINDOW_SIZE = 850
local DEFAULT_FONT_SIZE = 18
local DEFAULT_FONT = "$(MEDIUM_FONT)|18|soft-shadow-thick"
local DEFAULT_SPACING = 3

ZO_CreateStringId("SI_BINDING_NAME_QUESTBOARD_TOGGLE", "Toggle QuestBoard")
ZO_CreateStringId("SI_BINDING_NAME_QUESTBOARD_TOGGLE_HUD", "Toggle HUD Mode")
ZO_CreateStringId("SI_BINDING_NAME_QUESTBOARD_TOGGLE_SETTINGS", "Toggle QuestBoard Settings")

local LOCALIZATION = {
ru = {
TITLE = "My QB",
TITLE_COLLAPSED = "My QB (%d/%d)",
ADD_BTN = "Add",
SEC_BTN = "AddHead",
ADD_WIN_BTN = "Add Window",
RESET_WIN_BTN = "Reset Windows",
EDIT_HINT_ALL = "Task here · Enter",
EDIT_HINT_CAT = "Task (%s) · Enter",
EDIT_HINT_LOCKED = "Locked (Auto-tracked)",
TOOLTIP_INPUT = "Enter — add task\nShift+Enter — add header",
TOOLTIP_INFO_ICON = "My QB Controls\n• LMB — Cross (Hide)\n• Double LMB — Edit\n• Hold LMB — Move\n• RMB — Remove",
FILTER_ALL = "Все",
CAT_HOME = "Дом",
CAT_CRAFT = "Ремесло",
CAT_ADVENTURE = "Приключения",
CAT_SHOPPING = "Покупки",
EMPTY_ALL = "Задач пока нет. Введите первую выше.",
EMPTY_CAT = "В категории «%s» пока нет задач.",
COUNT_SUMMARY = "Всего: %d   Выполнено: %d",
CLEAR_COMPLETED = "Clear Completed",
TOOLTIP_TIME = "Right-Click — remove",
TOOLTIP_ADD_WIN = "Create New Window",
TOOLTIP_RESET_WIN = "Set Default",
BTN_TOOLTIP = "QuestBoard (осталось %d из %d)\nЛКМ — открыть/перетащить\nПКМ — режим прозрачного HUD",
SETTINGS_TITLE = "QuestBoard Settings",
SEC_APPEARANCE = "ВНЕШНИЙ ВИД",
ALPHA_LABEL = "Прозрачность окна",
ALPHA_HUD = "%d%% · HUD",
ALPHA_HINT_L = "Transparent",
ALPHA_HINT_R = "Opaque",
HUD_NOTE = "Setting HUD enables 0% opacity for a clean view.",
HUD_BTN = "HUD",
SEC_FONT = "ШРИФТ",
FONT_NOTE = "Set custom font and size per tab.",
FONT_BOLD = "Bold",
SEC_SPACING = "ОТСТУПЫ",
SEC_SIZE = "РАЗМЕР ОКНА",
SIZE_NOTE = "Drag edges or corners of My QB or slide below.",
SIZE_WIDTH = "Width",
SIZE_HEIGHT = "Height",
SIZE_RESET = "Reset Size",
SEC_BEHAVIOR = "ПОВЕДЕНИЕ",
OPT_LOCK = "Lock position",
OPT_DAILY_RESET = "Daily reset checkmarks",
DAILY_RESET_NOTE = "Resets daily checkmarks back to undone.",
STATE_ON = "ON",
STATE_OFF = "OFF",
SEC_TRANSFER = "IMPORT / EXPORT",
EXPORT_BTN = "Export",
IMPORT_BTN = "Import",
EXPORT_TITLE = "Export Tab",
IMPORT_TITLE = "Import Tab",
WHICH_HEADER_EXPORT = "Which tab do you want to export?",
WHICH_HEADER_IMPORT = "Which tab do you want to import into?",
SELECT_ALL_BTN = "Select All",
COPY_BTN = "Copy",
PASTE_BTN = "Paste",
COPIED_STATUS = "Copied to clipboard.",
PASTED_STATUS = "Pasted from clipboard.",
IMPORT_HINT = "Paste or type export code here...",
IMPORT_EMPTY_ERR = "Please paste or enter valid export code first.",
IMPORT_INVALID_ERR = "Invalid export code format.",
RESET_ALL = "Сбросить все настройки",
TITLE_EDITING = "Редактирование задачи",
SAVE_BTN = "Save",
OPT_PER_CHARACTER = "Список для каждого персонажа",
UNDO_BTN = "Undo",
HIDE_DONE = "Hide done",
SHOW_DONE = "Show done",
OPT_HIDE_IN_COMBAT = "Hide in combat",
EMPTY_HIDDEN = "Выполненные задачи скрыты.",
SEC_HEADER_MOVE = "HEADER POSITION",
HEADER_NOTE = "Reorder section headers in active tab.",
HEADER_NONE = "Нет заголовков",
HEADER_HUD_NOTE = "Режим HUD",
MOVE_UP = "Up",
MOVE_DOWN = "Down",
CTX_EDIT = "Edit",
CTX_DELETE = "Delete",
CTX_COPY = "Copy",
CTX_PASTE = "Paste",
CTX_TIME_ZONE = "Time Zone",
CTX_DAILY_RESET = "Daily Reset",
POPUP_ADD_WIN = "New Window!",
POPUP_RENAME_WIN = "Rename Window!",
POPUP_DEL_WIN = "Delete Window!",
POPUP_RESET_WIN = "Reset Windows",
POPUP_RESET_SIZE = "Reset Size",
POPUP_RESET_ALL = "Reset All Settings",
POPUP_WIN_HINT = "Enter name...",
POPUP_CREATE = "Create",
POPUP_DELETE = "Delete",
POPUP_CONFIRM = "Confirm",
POPUP_CANCEL = "Cancel",
POPUP_DEL_CONFIRM = "Delete |cFFD966<%s>|r?\nAre you sure?",
POPUP_SURE_MSG = "Are you sure?",
},
en = {
TITLE = "My QB",
TITLE_COLLAPSED = "My QB (%d/%d)",
ADD_BTN = "Add",
SEC_BTN = "AddHead",
ADD_WIN_BTN = "Add Window",
RESET_WIN_BTN = "Reset Windows",
EDIT_HINT_ALL = "Task here · Enter",
EDIT_HINT_CAT = "Task (%s) · Enter",
EDIT_HINT_LOCKED = "Locked (Auto-tracked)",
TOOLTIP_INPUT = "Enter — add task\nShift+Enter — add header",
TOOLTIP_INFO_ICON = "My QB Controls\n• LMB — Cross (Hide)\n• Double LMB — Edit\n• Hold LMB — Move\n• RMB — Remove",
FILTER_ALL = "All",
CAT_HOME = "Daily",
CAT_CRAFT = "Craft",
CAT_ADVENTURE = "Important",
CAT_SHOPPING = "Personal",
EMPTY_ALL = "No tasks yet. Type your first one above.",
EMPTY_CAT = "No tasks in «%s» category yet.",
COUNT_SUMMARY = "Total: %d   Completed: %d",
CLEAR_COMPLETED = "Clear Completed",
TOOLTIP_TIME = "Right-Click — remove",
TOOLTIP_ADD_WIN = "Create New Window",
TOOLTIP_RESET_WIN = "Set Default",
BTN_TOOLTIP = "QuestBoard (%d of %d remaining)\nLMB — open/drag\nRMB — transparent HUD mode",
SETTINGS_TITLE = "QuestBoard Settings",
SEC_APPEARANCE = "APPEARANCE",
ALPHA_LABEL = "Window Opacity",
ALPHA_HUD = "%d%% · HUD",
ALPHA_HINT_L = "Transparent",
ALPHA_HINT_R = "Opaque",
HUD_NOTE = "Setting HUD enables 0% opacity for a clean view.",
HUD_BTN = "HUD",
SEC_FONT = "FONT",
FONT_NOTE = "Set custom font and size per tab.",
FONT_BOLD = "Bold",
SEC_SPACING = "SPACING",
SEC_SIZE = "WINDOW SIZE",
SIZE_NOTE = "Drag edges or corners of My QB or slide below.",
SIZE_WIDTH = "Width",
SIZE_HEIGHT = "Height",
SIZE_RESET = "Reset Size",
SEC_BEHAVIOR = "BEHAVIOR",
OPT_LOCK = "Lock position",
OPT_DAILY_RESET = "Daily reset checkmarks",
DAILY_RESET_NOTE = "Resets daily checkmarks back to undone.",
STATE_ON = "ON",
STATE_OFF = "OFF",
SEC_TRANSFER = "IMPORT / EXPORT",
EXPORT_BTN = "Export",
IMPORT_BTN = "Import",
EXPORT_TITLE = "Export Tab",
IMPORT_TITLE = "Import Tab",
WHICH_HEADER_EXPORT = "Which tab do you want to export?",
WHICH_HEADER_IMPORT = "Which tab do you want to import into?",
SELECT_ALL_BTN = "Select All",
COPY_BTN = "Copy",
PASTE_BTN = "Paste",
COPIED_STATUS = "Copied to clipboard.",
PASTED_STATUS = "Pasted from clipboard.",
IMPORT_HINT = "Paste or type export code here...",
IMPORT_EMPTY_ERR = "Please paste or enter valid export code first.",
IMPORT_INVALID_ERR = "Invalid export code format.",
RESET_ALL = "Reset all settings",
TITLE_EDITING = "Editing task",
SAVE_BTN = "Save",
OPT_PER_CHARACTER = "Separate list per character",
UNDO_BTN = "Undo",
HIDE_DONE = "Hide done",
SHOW_DONE = "Show done",
OPT_HIDE_IN_COMBAT = "Hide in combat",
EMPTY_HIDDEN = "Completed tasks are hidden.",
SEC_HEADER_MOVE = "HEADER POSITION",
HEADER_NOTE = "Reorder section headers in active tab.",
HEADER_NONE = "No headers",
HEADER_HUD_NOTE = "HUD mode active",
MOVE_UP = "Up",
MOVE_DOWN = "Down",
CTX_EDIT = "Edit",
CTX_DELETE = "Delete",
CTX_COPY = "Copy",
CTX_PASTE = "Paste",
CTX_TIME_ZONE = "Time Zone",
CTX_DAILY_RESET = "Daily Reset",
POPUP_ADD_WIN = "New Window!",
POPUP_RENAME_WIN = "Rename Window!",
POPUP_DEL_WIN = "Delete Window!",
POPUP_RESET_WIN = "Reset Windows",
POPUP_RESET_SIZE = "Reset Size",
POPUP_RESET_ALL = "Reset All Settings",
POPUP_WIN_HINT = "Window name...",
POPUP_CREATE = "Create",
POPUP_DELETE = "Delete",
POPUP_CONFIRM = "Confirm",
POPUP_CANCEL = "Cancel",
POPUP_DEL_CONFIRM = "Delete |cFFD966<%s>|r?\nAre you sure?",
POPUP_SURE_MSG = "Are you sure?",
},
fr = {
TITLE = "My QB",
TITLE_COLLAPSED = "My QB (%d/%d)",
ADD_BTN = "Add",
SEC_BTN = "AddHead",
ADD_WIN_BTN = "Add Window",
RESET_WIN_BTN = "Reset Windows",
EDIT_HINT_ALL = "Task here · Enter",
EDIT_HINT_CAT = "Task (%s) · Enter",
EDIT_HINT_LOCKED = "Locked (Auto-tracked)",
TOOLTIP_INPUT = "Enter — add task\nShift+Enter — add header",
TOOLTIP_INFO_ICON = "My QB Controls\n• LMB — Cross (Hide)\n• Double LMB — Edit\n• Hold LMB — Move\n• RMB — Remove",
FILTER_ALL = "Tout",
CAT_HOME = "Maison",
CAT_CRAFT = "Artisanat",
CAT_ADVENTURE = "Aventure",
CAT_SHOPPING = "Achats",
EMPTY_ALL = "Aucune tâche. Saisissez la première ci-dessus.",
EMPTY_CAT = "Aucune tâche dans la catégorie « %s ».",
COUNT_SUMMARY = "Total : %d   Terminées : %d",
CLEAR_COMPLETED = "Clear Completed",
TOOLTIP_TIME = "Right-Click — remove",
TOOLTIP_ADD_WIN = "Create New Window",
TOOLTIP_RESET_WIN = "Set Default",
BTN_TOOLTIP = "QuestBoard (%d sur %d restantes)\nClic G — ouvrir/déplacer\nClic D — mode HUD transparent",
SETTINGS_TITLE = "QuestBoard Settings",
SEC_APPEARANCE = "APPARENCE",
ALPHA_LABEL = "Opacité de la fenêtre",
ALPHA_HUD = "%d%% · HUD",
ALPHA_HINT_L = "Transparent",
ALPHA_HINT_R = "Opaque",
HUD_NOTE = "Setting HUD enables 0% opacity for a clean view.",
HUD_BTN = "HUD",
SEC_FONT = "POLICE",
FONT_NOTE = "Set custom font and size per tab.",
FONT_BOLD = "Bold",
SEC_SPACING = "ESPACEMENT",
SEC_SIZE = "TAILLE DE LA FENÊTRE",
SIZE_NOTE = "Drag edges or corners of My QB or slide below.",
SIZE_WIDTH = "Width",
SIZE_HEIGHT = "Height",
SIZE_RESET = "Reset Size",
SEC_BEHAVIOR = "COMPORTEMENT",
OPT_LOCK = "Lock position",
OPT_DAILY_RESET = "Daily reset checkmarks",
DAILY_RESET_NOTE = "Resets daily checkmarks back to undone.",
STATE_ON = "ON",
STATE_OFF = "OFF",
SEC_TRANSFER = "IMPORT / EXPORT",
EXPORT_BTN = "Export",
IMPORT_BTN = "Import",
EXPORT_TITLE = "Export Tab",
IMPORT_TITLE = "Import Tab",
WHICH_HEADER_EXPORT = "Which tab do you want to export?",
WHICH_HEADER_IMPORT = "Which tab do you want to import into?",
SELECT_ALL_BTN = "Select All",
COPY_BTN = "Copy",
PASTE_BTN = "Paste",
COPIED_STATUS = "Copied to clipboard.",
PASTED_STATUS = "Pasted from clipboard.",
IMPORT_HINT = "Paste or type export code here...",
IMPORT_EMPTY_ERR = "Please paste or enter valid export code first.",
IMPORT_INVALID_ERR = "Invalid export code format.",
RESET_ALL = "Réinitialiser tous les paramètres",
TITLE_EDITING = "Modification de la tâche",
SAVE_BTN = "Save",
OPT_PER_CHARACTER = "Liste par personnage",
UNDO_BTN = "Undo",
HIDE_DONE = "Hide done",
SHOW_DONE = "Show done",
OPT_HIDE_IN_COMBAT = "Hide in combat",
EMPTY_HIDDEN = "Les tâches terminées sont masquées.",
SEC_HEADER_MOVE = "HEADER POSITION",
HEADER_NOTE = "Reorder section headers in active tab.",
HEADER_NONE = "Aucun en-tête",
HEADER_HUD_NOTE = "Mode HUD actif",
MOVE_UP = "Up",
MOVE_DOWN = "Down",
CTX_EDIT = "Edit",
CTX_DELETE = "Delete",
CTX_COPY = "Copy",
CTX_PASTE = "Paste",
CTX_TIME_ZONE = "Time Zone",
CTX_DAILY_RESET = "Daily Reset",
POPUP_ADD_WIN = "New Window!",
POPUP_RENAME_WIN = "Rename Window!",
POPUP_DEL_WIN = "Delete Window!",
POPUP_RESET_WIN = "Reset Windows",
POPUP_RESET_SIZE = "Reset Size",
POPUP_RESET_ALL = "Reset All Settings",
POPUP_WIN_HINT = "Window name...",
POPUP_CREATE = "Create",
POPUP_DELETE = "Delete",
POPUP_CONFIRM = "Confirm",
POPUP_CANCEL = "Cancel",
POPUP_DEL_CONFIRM = "Delete |cFFD966<%s>|r?\nAre you sure?",
POPUP_SURE_MSG = "Are you sure?",
},
de = {
TITLE = "My QB",
TITLE_COLLAPSED = "My QB (%d/%d)",
ADD_BTN = "Add",
SEC_BTN = "AddHead",
ADD_WIN_BTN = "Add Window",
RESET_WIN_BTN = "Reset Windows",
EDIT_HINT_ALL = "Task here · Enter",
EDIT_HINT_CAT = "Task (%s) · Enter",
EDIT_HINT_LOCKED = "Locked (Auto-tracked)",
TOOLTIP_INPUT = "Enter — add task\nShift+Enter — add header",
TOOLTIP_INFO_ICON = "My QB Controls\n• LMB — Cross (Hide)\n• Double LMB — Edit\n• Hold LMB — Move\n• RMB — Remove",
FILTER_ALL = "Alle",
CAT_HOME = "Heim",
CAT_CRAFT = "Handwerk",
CAT_ADVENTURE = "Abenteuer",
CAT_SHOPPING = "Einkauf",
EMPTY_ALL = "Noch keine Aufgaben. Gib oben deine erste ein.",
EMPTY_CAT = "Keine Aufgaben in der Kategorie «%s».",
COUNT_SUMMARY = "Gesamt: %d   Erledigt: %d",
CLEAR_COMPLETED = "Clear Completed",
TOOLTIP_TIME = "Right-Click — remove",
TOOLTIP_ADD_WIN = "Create New Window",
TOOLTIP_RESET_WIN = "Set Default",
BTN_TOOLTIP = "QuestBoard (%d von %d übrig)\nLMT — öffnen/verschieben\nRMT — transparenter HUD-Modus",
SETTINGS_TITLE = "QuestBoard Settings",
SEC_APPEARANCE = "AUSSEHEN",
ALPHA_LABEL = "Fenster-Deckkraft",
ALPHA_HUD = "%d%% · HUD",
ALPHA_HINT_L = "Transparent",
ALPHA_HINT_R = "Opaque",
HUD_NOTE = "Setting HUD enables 0% opacity for a clean view.",
HUD_BTN = "HUD",
SEC_FONT = "SCHRIFTART",
FONT_NOTE = "Set custom font and size per tab.",
FONT_BOLD = "Bold",
SEC_SPACING = "ABSTAND",
SEC_SIZE = "FENSTERGRÖSSE",
SIZE_NOTE = "Drag edges or corners of My QB or slide below.",
SIZE_WIDTH = "Width",
SIZE_HEIGHT = "Height",
SIZE_RESET = "Reset Size",
SEC_BEHAVIOR = "VERHALTEN",
OPT_LOCK = "Lock position",
OPT_DAILY_RESET = "Daily reset checkmarks",
DAILY_RESET_NOTE = "Resets daily checkmarks back to undone.",
STATE_ON = "ON",
STATE_OFF = "OFF",
SEC_TRANSFER = "IMPORT / EXPORT",
EXPORT_BTN = "Export",
IMPORT_BTN = "Import",
EXPORT_TITLE = "Export Tab",
IMPORT_TITLE = "Import Tab",
WHICH_HEADER_EXPORT = "Which tab do you want to export?",
WHICH_HEADER_IMPORT = "Which tab do you want to import into?",
SELECT_ALL_BTN = "Select All",
COPY_BTN = "Copy",
PASTE_BTN = "Paste",
COPIED_STATUS = "Copied to clipboard.",
PASTED_STATUS = "Pasted from clipboard.",
IMPORT_HINT = "Paste or type export code here...",
IMPORT_EMPTY_ERR = "Please paste or enter valid export code first.",
IMPORT_INVALID_ERR = "Invalid export code format.",
RESET_ALL = "Alle Einstellungen zurücksetzen",
TITLE_EDITING = "Aufgabe bearbeiten",
SAVE_BTN = "Save",
OPT_PER_CHARACTER = "Liste pro Charakter",
UNDO_BTN = "Undo",
HIDE_DONE = "Hide done",
SHOW_DONE = "Show done",
OPT_HIDE_IN_COMBAT = "Hide in combat",
EMPTY_HIDDEN = "Erledigte Aufgaben sind ausgeblendet.",
SEC_HEADER_MOVE = "HEADER POSITION",
HEADER_NOTE = "Reorder section headers in active tab.",
HEADER_NONE = "Keine Überschriften",
HEADER_HUD_NOTE = "HUD-Modus aktiv",
MOVE_UP = "Up",
MOVE_DOWN = "Down",
CTX_EDIT = "Edit",
CTX_DELETE = "Delete",
CTX_COPY = "Copy",
CTX_PASTE = "Paste",
CTX_TIME_ZONE = "Time Zone",
CTX_DAILY_RESET = "Daily Reset",
POPUP_ADD_WIN = "New Window!",
POPUP_RENAME_WIN = "Rename Window!",
POPUP_DEL_WIN = "Delete Window!",
POPUP_RESET_WIN = "Reset Windows",
POPUP_RESET_SIZE = "Reset Size",
POPUP_RESET_ALL = "Reset All Settings",
POPUP_WIN_HINT = "Window name...",
POPUP_CREATE = "Create",
POPUP_DELETE = "Delete",
POPUP_CONFIRM = "Confirm",
POPUP_CANCEL = "Cancel",
POPUP_DEL_CONFIRM = "Delete |cFFD966<%s>|r?\nAre you sure?",
POPUP_SURE_MSG = "Are you sure?",
},
es = {
TITLE = "My QB",
TITLE_COLLAPSED = "My QB (%d/%d)",
ADD_BTN = "Add",
SEC_BTN = "AddHead",
ADD_WIN_BTN = "Add Window",
RESET_WIN_BTN = "Reset Windows",
EDIT_HINT_ALL = "Task here · Enter",
EDIT_HINT_CAT = "Task (%s) · Enter",
EDIT_HINT_LOCKED = "Locked (Auto-tracked)",
TOOLTIP_INPUT = "Enter — add task\nShift+Enter — add header",
TOOLTIP_INFO_ICON = "My QB Controls\n• LMB — Cross (Hide)\n• Double LMB — Edit\n• Hold LMB — Move\n• RMB — Remove",
FILTER_ALL = "Todas",
CAT_HOME = "Hogar",
CAT_CRAFT = "Artesanía",
CAT_ADVENTURE = "Aventura",
CAT_SHOPPING = "Compras",
EMPTY_ALL = "Aún no hay tareas. Escribe la primera arriba.",
EMPTY_CAT = "No hay tareas en la categoría «%s».",
COUNT_SUMMARY = "Total: %d   Completadas: %d",
CLEAR_COMPLETED = "Clear Completed",
TOOLTIP_TIME = "Right-Click — remove",
TOOLTIP_ADD_WIN = "Create New Window",
TOOLTIP_RESET_WIN = "Set Default",
BTN_TOOLTIP = "QuestBoard (%d de %d restantes)\nClic I — abrir/arrastrar\nClic D — modo HUD transparente",
SETTINGS_TITLE = "QuestBoard Settings",
SEC_APPEARANCE = "APARIENCIA",
ALPHA_LABEL = "Opacidad de ventana",
ALPHA_HUD = "%d%% · HUD",
ALPHA_HINT_L = "Transparent",
ALPHA_HINT_R = "Opaque",
HUD_NOTE = "Setting HUD enables 0% opacity for a clean view.",
HUD_BTN = "HUD",
SEC_FONT = "FUENTE",
FONT_NOTE = "Set custom font and size per tab.",
FONT_BOLD = "Bold",
SEC_SPACING = "ESPACIADO",
SEC_SIZE = "TAMAÑO DE VENTANA",
SIZE_NOTE = "Drag edges or corners of My QB or slide below.",
SIZE_WIDTH = "Width",
SIZE_HEIGHT = "Height",
SIZE_RESET = "Reset Size",
SEC_BEHAVIOR = "COMPORTAMIENTO",
OPT_LOCK = "Lock position",
OPT_DAILY_RESET = "Daily reset checkmarks",
DAILY_RESET_NOTE = "Resets daily checkmarks back to undone.",
STATE_ON = "ON",
STATE_OFF = "OFF",
SEC_TRANSFER = "IMPORT / EXPORT",
EXPORT_BTN = "Export",
IMPORT_BTN = "Import",
EXPORT_TITLE = "Export Tab",
IMPORT_TITLE = "Import Tab",
WHICH_HEADER_EXPORT = "¿Qué pestaña quieres exportar?",
WHICH_HEADER_IMPORT = "¿En qué pestaña quieres importar?",
SELECT_ALL_BTN = "Select All",
COPY_BTN = "Copy",
PASTE_BTN = "Paste",
COPIED_STATUS = "Copied to clipboard.",
PASTED_STATUS = "Pasted from clipboard.",
IMPORT_HINT = "Paste or type export code here...",
IMPORT_EMPTY_ERR = "Please paste or enter valid export code first.",
IMPORT_INVALID_ERR = "Invalid export code format.",
RESET_ALL = "Restablecer todos los ajustes",
TITLE_EDITING = "Editando tarea",
SAVE_BTN = "Save",
OPT_PER_CHARACTER = "Lista por personaje",
UNDO_BTN = "Undo",
HIDE_DONE = "Hide done",
SHOW_DONE = "Show done",
OPT_HIDE_IN_COMBAT = "Hide in combat",
EMPTY_HIDDEN = "Las tareas completadas están ocultas.",
SEC_HEADER_MOVE = "HEADER POSITION",
HEADER_NOTE = "Reorder section headers in active tab.",
HEADER_NONE = "Sin encabezados",
HEADER_HUD_NOTE = "Modo HUD activo",
MOVE_UP = "Up",
MOVE_DOWN = "Down",
CTX_EDIT = "Edit",
CTX_DELETE = "Delete",
CTX_COPY = "Copy",
CTX_PASTE = "Paste",
CTX_TIME_ZONE = "Time Zone",
CTX_DAILY_RESET = "Daily Reset",
POPUP_ADD_WIN = "New Window!",
POPUP_RENAME_WIN = "Rename Window!",
POPUP_DEL_WIN = "Delete Window!",
POPUP_RESET_WIN = "Reset Windows",
POPUP_RESET_SIZE = "Reset Size",
POPUP_RESET_ALL = "Reset All Settings",
POPUP_WIN_HINT = "Window name...",
POPUP_CREATE = "Create",
POPUP_DELETE = "Delete",
POPUP_CONFIRM = "Confirm",
POPUP_CANCEL = "Cancel",
POPUP_DEL_CONFIRM = "Delete |cFFD966<%s>|r?\nAre you sure?",
POPUP_SURE_MSG = "Are you sure?",
},
it = {
TITLE = "My QB",
TITLE_COLLAPSED = "My QB (%d/%d)",
ADD_BTN = "Add",
SEC_BTN = "AddHead",
ADD_WIN_BTN = "Add Window",
RESET_WIN_BTN = "Reset Windows",
EDIT_HINT_ALL = "Task here · Enter",
EDIT_HINT_CAT = "Task (%s) · Enter",
EDIT_HINT_LOCKED = "Locked (Auto-tracked)",
TOOLTIP_INPUT = "Enter — add task\nShift+Enter — add header",
TOOLTIP_INFO_ICON = "My QB Controls\n• LMB — Cross (Hide)\n• Double LMB — Edit\n• Hold LMB — Move\n• RMB — Remove",
FILTER_ALL = "Tutte",
CAT_HOME = "Casa",
CAT_CRAFT = "Artigianato",
CAT_ADVENTURE = "Avventura",
CAT_SHOPPING = "Acquisti",
EMPTY_ALL = "Nessuna attività. Scrivi la prima qui sopra.",
EMPTY_CAT = "Nessuna attività nella categoria «%s».",
COUNT_SUMMARY = "Totale: %d   Completate: %d",
CLEAR_COMPLETED = "Clear Completed",
TOOLTIP_TIME = "Right-Click — remove",
TOOLTIP_ADD_WIN = "Create New Window",
TOOLTIP_RESET_WIN = "Set Default",
BTN_TOOLTIP = "QuestBoard (%d di %d rimanenti)\nClic S — apri/trascina\nClic D — modalità HUD trasparente",
SETTINGS_TITLE = "QuestBoard Settings",
SEC_APPEARANCE = "ASPETTO",
ALPHA_LABEL = "Opacità finestra",
ALPHA_HUD = "%d%% · HUD",
ALPHA_HINT_L = "Transparent",
ALPHA_HINT_R = "Opaque",
HUD_NOTE = "Setting HUD enables 0% opacity for a clean view.",
HUD_BTN = "HUD",
SEC_FONT = "CARATTERE",
FONT_NOTE = "Set custom font and size per tab.",
FONT_BOLD = "Bold",
SEC_SPACING = "SPAZIATURA",
SEC_SIZE = "DIMENSIONE FINESTRA",
SIZE_NOTE = "Drag edges or corners of My QB or slide below.",
SIZE_WIDTH = "Width",
SIZE_HEIGHT = "Height",
SIZE_RESET = "Reset Size",
SEC_BEHAVIOR = "COMPORTAMENTO",
OPT_LOCK = "Lock position",
OPT_DAILY_RESET = "Daily reset checkmarks",
DAILY_RESET_NOTE = "Resets daily checkmarks back to undone.",
STATE_ON = "ON",
STATE_OFF = "OFF",
SEC_TRANSFER = "IMPORT / EXPORT",
EXPORT_BTN = "Export",
IMPORT_BTN = "Import",
EXPORT_TITLE = "Export Tab",
IMPORT_TITLE = "Import Tab",
WHICH_HEADER_EXPORT = "Which tab do you want to export?",
WHICH_HEADER_IMPORT = "Which tab do you want to import into?",
SELECT_ALL_BTN = "Select All",
COPY_BTN = "Copy",
PASTE_BTN = "Paste",
COPIED_STATUS = "Copied to clipboard.",
PASTED_STATUS = "Pasted from clipboard.",
IMPORT_HINT = "Paste or type export code here...",
IMPORT_EMPTY_ERR = "Please paste or enter valid export code first.",
IMPORT_INVALID_ERR = "Invalid export code format.",
RESET_ALL = "Reimposta tutte le impostazioni",
TITLE_EDITING = "Modifica attività",
SAVE_BTN = "Save",
OPT_PER_CHARACTER = "Elenco per personaggio",
UNDO_BTN = "Undo",
HIDE_DONE = "Hide done",
SHOW_DONE = "Show done",
OPT_HIDE_IN_COMBAT = "Hide in combat",
EMPTY_HIDDEN = "Le attività completate sono nascoste.",
SEC_HEADER_MOVE = "HEADER POSITION",
HEADER_NOTE = "Reorder section headers in active tab.",
HEADER_NONE = "Nessuna intestazione",
HEADER_HUD_NOTE = "Modalità HUD attiva",
MOVE_UP = "Up",
MOVE_DOWN = "Down",
CTX_EDIT = "Edit",
CTX_DELETE = "Delete",
CTX_COPY = "Copy",
CTX_PASTE = "Paste",
CTX_TIME_ZONE = "Time Zone",
CTX_DAILY_RESET = "Daily Reset",
POPUP_ADD_WIN = "New Window!",
POPUP_RENAME_WIN = "Rename Window!",
POPUP_DEL_WIN = "Delete Window!",
POPUP_RESET_WIN = "Reset Windows",
POPUP_RESET_SIZE = "Reset Size",
POPUP_RESET_ALL = "Reset All Settings",
POPUP_WIN_HINT = "Window name...",
POPUP_CREATE = "Create",
POPUP_DELETE = "Delete",
POPUP_CONFIRM = "Confirm",
POPUP_CANCEL = "Cancel",
POPUP_DEL_CONFIRM = "Delete |cFFD966<%s>|r?\nAre you sure?",
POPUP_SURE_MSG = "Are you sure?",
},
}

local function DetectClientLanguage()
local lang = GetCVar("language.2") or "en"
lang = string.lower(lang)
return LOCALIZATION[lang] and lang or "en"
end

local CURRENT_LANG = DetectClientLanguage()
local L = LOCALIZATION[CURRENT_LANG]

local TAB_COLORS = { "E8B04A", "7FB8E8", "E57C6C", "B98FE0", "6FD4B8", "E89AB8", "A8D66E", "8ECAE6", "F4A261" }

local BUILTIN_FONTS = {
{ key = "Univers 57",            path = "$(MEDIUM_FONT)" },
{ key = "Univers 67",            path = "$(BOLD_FONT)" },
{ key = "Prose Antique",         path = "$(ANTIQUE_FONT)" },
{ key = "Handwritten",           path = "$(HANDWRITTEN_FONT)" },
{ key = "Trajan Pro",            path = "$(STONE_TABLET_FONT)" },
{ key = "Futura Light",          path = "$(GAMEPAD_LIGHT_FONT)" },
{ key = "Futura Medium",         path = "$(GAMEPAD_MEDIUM_FONT)" },
{ key = "Futura Bold",           path = "$(GAMEPAD_BOLD_FONT)" },
{ key = "Chat Standard",         path = "$(CHAT_FONT)" },
{ key = "Univers 57 (Outline)",  path = "$(MEDIUM_FONT)",         style = "outline" },
{ key = "Univers 57 (Thick)",    path = "$(MEDIUM_FONT)",         style = "thick-outline" },
{ key = "Futura Medium (Thick)", path = "$(GAMEPAD_MEDIUM_FONT)", style = "thick-outline" },
}

local QuestBoard = {
window = nil,
settingsWindow = nil,
popupWindow = nil,
transferWindow = nil,
transferHeaderMenu = nil,
transferHeaderMenuOpen = false,
transferClipboard = nil,
modalBlocker = nil,
tabContextMenu = nil,
tabContextTabId = nil,
companionContextMenu = nil,
companionContextKey = nil,
showCompanionChip = nil,
copiedTabData = nil,
dragGhost = nil,
rowDragGhost = nil,
rowDropIndicator = nil,
fontMenu = nil,
fontMenuOpen = false,
scopeMenu = nil,
scopeMenuOpen = false,
fontScope = "all",
editBox = nil,
editBoxBg = nil,
rows = {},
page = 1,
saved = nil,
charSaved = nil,
buttonWindow = nil,
titleLabel = nil,
countLabel = nil,
pageLabel = nil,
collapseBtn = nil,
infoBtn = nil,
chromeControls = {},
pageTasks = {},
pages = {},
filtered = {},
personalTasks = {},
tabChips = {},
tabSlots = {},
measureLabel = nil,
emptyLabel = nil,
counterLabel = nil,
refreshSettingsUI = nil,
editingIndex = nil,
addButton = nil,
secButton = nil,
addWinButton = nil,
resetWinButton = nil,
settingsOpen = false,
mainFragment = nil,
buttonFragment = nil,
settingsFragment = nil,
focusTask = nil,
pendingKeep = nil,
lastDeleted = nil,
undoButton = nil,
hideDoneChip = nil,
lastClickIndex = nil,
lastClickTime = nil,
selectedHeaderTask = nil,
isResizing = false,
colonBlinkOn = true,
inCombat = false,
}

local RebuildPages
local RefreshList
local UpdateLayout
local ApplyFonts
local CreateSettingsWindow
local OpenTabContextMenu
local CloseTabContextMenu
local OpenModalPopup
local CloseModalPopup
local OpenTransferModal
local CloseTransferModal
local HideTooltipSafe
local CancelEdit
local CreateBackdrop
local CreateChip

local EU_RESET_OFFSET_SEC = 3 * 3600

QuestBoard.GetResetOffset = function()
if GetWorldName() == "EU Megaserver" then
return EU_RESET_OFFSET_SEC
end
return 10 * 3600
end

local function GetResetDayIndex(ts)
local t = ts or GetTimeStamp() or 0
return math.floor((t - QuestBoard.GetResetOffset()) / 86400)
end

local function GetResetRemainingSeconds(ts)
local t = ts or GetTimeStamp() or 0
local sinceReset = (t - QuestBoard.GetResetOffset()) % 86400
if sinceReset < 0 then sinceReset = sinceReset + 86400 end
local rem = 86400 - sinceReset
if rem <= 0 then rem = 86400 end
return rem
end

local function FormatDailyResetCompact()
local rem = GetResetRemainingSeconds()
local hours = math.floor(rem / 3600)
local mins = math.floor((rem % 3600) / 60)
return string.format("%02dh %02dm", hours, mins)
end

local function FormatDailyResetRemainingLabel(blinkColon)
local rem = GetResetRemainingSeconds()
local hours = math.floor(rem / 3600)
local mins = math.floor((rem % 3600) / 60)
local sep = (blinkColon == false) and " " or ":"
return string.format("%02dh%s%02dm Remaining", hours, sep, mins)
end

local function FormatCurrentLocalTimeAmPm(blinkColon)
local secInDay = GetSecondsSinceMidnight()
if secInDay < 0 then secInDay = secInDay + 86400 end
local hour24 = math.floor(secInDay / 3600)
local minute = math.floor((secInDay % 3600) / 60)
local ampm = (hour24 >= 12) and "PM" or "AM"
local hour12 = hour24 % 12
if hour12 == 0 then hour12 = 12 end
local sep = (blinkColon == false) and " " or ":"
return string.format("%02d%s%02d %s", hour12, sep, minute, ampm)
end

local function IsLockedPersonalTab(tabId)
return tabId == "shopping"
end

local function EnsureCharacterDailyCountersReset()
local cs = QuestBoard.charSaved
if not cs then return 0, 0 end
local today = GetResetDayIndex()
if cs.pledgeResetDay ~= today then
cs.pledgeResetDay = today
cs.pledgeCount = 0
cs.completedPledges = {}
end
if cs.writResetDay ~= today then
cs.writResetDay = today
cs.writCount = 0
end
if type(cs.companionDone) ~= "table" then
cs.companionDone = {}
end
if type(cs.companionHidden) ~= "table" then
cs.companionHidden = {}
end
if cs.companionResetDay ~= today then
cs.companionResetDay = today
cs.companionDone = {}
end
local pCount = math.max(0, math.min(3, cs.pledgeCount or 0))
local wCount = math.max(0, math.min(7, cs.writCount or 0))
return pCount, wCount
end

QuestBoard.IsPledgeQuest = function(questName)
if type(questName) ~= "string" or questName == "" then return false end
local example = GetQuestName(5260)
local prefix = type(example) == "string" and example:match("^([^:]+:)") or nil
if not prefix then
d("QuestBoard: Unable to identify localized pledge quest names.")
return false
end
return questName:sub(1, #prefix) == prefix
end

local function IsDailyWritQuest(questName)
if type(questName) ~= "string" or questName == "" then return false end
local lower = string.lower(questName)
local patterns = {
"writ",
"auftrag",
"commande",
"encargo",
"ordine",
"заказ",
}
for _, pat in ipairs(patterns) do
if string.find(lower, pat, 1, true) then
return true
end
end
return false
end

local function IsDailyDungeonDone()
if type(GetLFGCooldownTimeRemainingSeconds) == "function" and LFG_COOLDOWN_DUNGEON_REWARD_GRANTED then
local rem = GetLFGCooldownTimeRemainingSeconds(LFG_COOLDOWN_DUNGEON_REWARD_GRANTED)
if rem and rem > 0 then
return true
end
end
return false
end

local function IsMountTrainingDone()
if type(GetRidingStats) == "function" then
local inv, maxInv, stam, maxStam, spd, maxSpd = GetRidingStats()
if maxInv and maxStam and maxSpd and inv >= maxInv and stam >= maxStam and spd >= maxSpd then
return true
end
end
if type(GetTimeUntilCanBeTrained) == "function" then
local remMs = GetTimeUntilCanBeTrained()
if remMs and remMs > 0 then
return true
end
end
return false
end

local COMPANION_DAILIES = {
{ match = "ember",    name = "Ember",          dailies = "(Mages Daily, High Isle Delve, Heist)" },
{ match = "isobel",   name = "Isobel",         dailies = "(Undaunted Daily, High Isle WB)" },
{ match = "azandar",  name = "Azandar",        dailies = "(Enchant Writ, Necrom Delve)" },
{ match = "mirri",    name = "Mirri Elendis",  dailies = "(Fighters Daily, Numani Relic)" },
{ match = "bastian",  name = "Bastian Hallix", dailies = "(Mages Daily)" },
{ match = "sharp",    name = "Sharp-as-Night", dailies = "(Telvanni WB, Ashlander Daily)" },
{ match = "tanlorin", name = "Tanlorin",       dailies = "(Fighters Daily, Alchemy Writ)" },
{ match = "zerith",   name = "Zerith-var",     dailies = "(Grahtwood(Zahari) Daily, Tales of Tribute)" },
}

local function GetActiveCompanionInfo()
if type(HasActiveCompanion) ~= "function" or not HasActiveCompanion() then
return nil
end
if type(GetActiveCompanionDefId) ~= "function" or type(GetCompanionName) ~= "function" then
return nil
end
local compId = GetActiveCompanionDefId()
if not compId or compId == 0 then return nil end
local rawName = GetCompanionName(compId)
local cleanName = zo_strformat and zo_strformat("<<1>>", rawName) or tostring(rawName or "")
local lowerName = string.lower(cleanName)
for _, entry in ipairs(COMPANION_DAILIES) do
if string.find(lowerName, entry.match, 1, true) then
return entry.match, entry.name, entry.dailies
end
end
return lowerName, cleanName, nil
end

local function BuildPersonalTasks()
local pledgeCount, writCount = EnsureCharacterDailyCountersReset()
local list = {}
local compKey, compName, compDailies = GetActiveCompanionInfo()
local cs = QuestBoard.charSaved
if compKey and compName and not (cs and cs.companionHidden and cs.companionHidden[compKey]) then
list[#list + 1] = {
text = compName,
compKey = compKey,
compName = compName,
compDailies = compDailies or "",
done = (cs and cs.companionDone and cs.companionDone[compKey]) == true,
category = "shopping",
isAutoPersonal = true,
isCompanionInfo = true,
}
end
list[#list + 1] = {
text = "Daily Dungeon",
done = IsDailyDungeonDone(),
category = "shopping",
isAutoPersonal = true,
}
list[#list + 1] = {
text = "Mount Training",
done = IsMountTrainingDone(),
category = "shopping",
isAutoPersonal = true,
}
list[#list + 1] = {
text = string.format("Daily Pledges %d/3", pledgeCount),
done = (pledgeCount >= 3),
category = "shopping",
isAutoPersonal = true,
}
list[#list + 1] = {
text = string.format("Daily Writs %d/7", writCount),
done = (writCount >= 7),
category = "shopping",
isAutoPersonal = true,
}
return list
end

local function GetData()
local sv = QuestBoard.saved
if sv and sv.perCharacter and QuestBoard.charSaved then
return QuestBoard.charSaved
end
return QuestBoard.serverData
end

local function BuildDefaultTabs()
return {
{ id = "all",       name = L.FILTER_ALL,    isAll = true, isDefault = true },
{ id = "home",      name = L.CAT_HOME,      color = "E8B04A", isDefault = true },
{ id = "craft",     name = L.CAT_CRAFT,     color = "7FB8E8", isDefault = true },
{ id = "adventure", name = L.CAT_ADVENTURE, color = "E57C6C", isDefault = true },
{ id = "shopping",  name = L.CAT_SHOPPING,  color = "B98FE0", isDefault = true },
}
end

local function EnsureTabsInitialized(data)
if not data then return {} end
if type(data.tabs) ~= "table" or #data.tabs == 0 then
data.tabs = BuildDefaultTabs()
if type(data.customTabs) == "table" then
for _, ct in ipairs(data.customTabs) do
if #data.tabs < MAX_TABS and ct and ct.id and ct.name then
table.insert(data.tabs, {
id = ct.id,
name = ct.name,
color = ct.color or "6FD4B8",
isDefault = false,
})
end
end
end
end
return data.tabs
end

local function GetTabs()
return EnsureTabsInitialized(GetData())
end

local function FindTab(id)
if not id then return nil, nil end
local tabs = GetTabs()
for i, tab in ipairs(tabs) do
if tab.id == id then
return tab, i
end
end
return nil, nil
end

local function IsDefaultTab(tab, tabIndex)
if not tab then return true end
if tab.isAll or tab.isDefault then return true end
if tabIndex and tabIndex <= DEFAULT_TAB_COUNT then return true end
return false
end

local function ResetBaseFiveWindows()
local defaults = BuildDefaultTabs()
local tabs = GetTabs()
local extraTabs = {}

for _, t in ipairs(tabs) do
local isBaseId = (t.id == "all" or t.id == "home" or t.id == "craft" or t.id == "adventure" or t.id == "shopping")
if not isBaseId then
extraTabs[#extraTabs + 1] = t
end
end

local rebuilt = {}
for _, def in ipairs(defaults) do
rebuilt[#rebuilt + 1] = def
end
for _, ex in ipairs(extraTabs) do
if #rebuilt < MAX_TABS then
rebuilt[#rebuilt + 1] = ex
end
end

local data = GetData()
data.tabs = rebuilt
if QuestBoard.saved and not FindTab(QuestBoard.saved.filter) then
QuestBoard.saved.filter = "all"
end
QuestBoard.page = 1
RefreshList()
if type(QuestBoard.refreshSettingsUI) == "function" then
QuestBoard.refreshSettingsUI()
end
end

local function GetScopeName(scope)
if not scope or scope == "all" then
local allTab = FindTab("all")
return (allTab and allTab.name) or L.FILTER_ALL
end
local tab = FindTab(scope)
if tab then
return tab.name
end
return L.FILTER_ALL
end

local function GetAllScopeIds()
local list = {}
for _, tab in ipairs(GetTabs()) do
list[#list + 1] = tab.id
end
return list
end

local function GetListTop()
if #GetTabs() > 5 then
return LIST_TOP_2ROW
end
return LIST_TOP_1ROW
end

local function GetAvailableFonts()
local result, seen = {}, {}
local function AddFont(key, path, style)
if not key or not path or path == "" then return end
if seen[key] then return end
seen[key] = true
result[#result + 1] = { key = key, path = path, style = style }
end

local lmp = _G["LibMediaProvider"] or (_G["LibStub"] and _G["LibStub"]("LibMediaProvider-1.0", true))
if lmp and type(lmp.List) == "function" and type(lmp.Fetch) == "function" then
local ok, names = pcall(function() return lmp:List("font") end)
if ok and type(names) == "table" then
for _, name in ipairs(names) do
local okF, fpath = pcall(function() return lmp:Fetch("font", name) end)
if okF and type(fpath) == "string" and fpath ~= "" then
AddFont(name, fpath)
end
end
end
end

local luie = _G["LUIE"]
if type(luie) == "table" and type(luie.Fonts) == "table" then
for name, fpath in pairs(luie.Fonts) do
if type(name) == "string" and type(fpath) == "string" and fpath ~= "" then
AddFont(name, fpath)
end
end
end

for _, f in ipairs(BUILTIN_FONTS) do
AddFont(f.key, f.path, f.style)
end

table.sort(result, function(a, b)
local aExp = (a.key == "Expressway") and 0 or 1
local bExp = (b.key == "Expressway") and 0 or 1
if aExp ~= bExp then return aExp < bExp end
local aDef = (a.key == "Univers 57") and 0 or 1
local bDef = (b.key == "Univers 57") and 0 or 1
if aDef ~= bDef then return aDef < bDef end
return string.lower(a.key) < string.lower(b.key)
end)

return result
end

local function FindFontEntry(key)
local list = GetAvailableFonts()
for _, f in ipairs(list) do
if f.key == key then return f, list end
end
return list[1], list
end

local function GetEffectiveStyle(category)
local s = QuestBoard.saved
local baseKey = (s and s.fontKey) or "Univers 57"
local baseSize = math.max(2, math.min(72, math.floor((s and s.fontSize) or DEFAULT_FONT_SIZE)))
local baseBold = (s and s.fontBold == true) or false
local baseSpacing = (s and s.rowSpacing ~= nil) and s.rowSpacing or DEFAULT_SPACING
baseSpacing = math.max(0, math.min(15, baseSpacing))

if category and category ~= "all" and s and type(s.categoryStyles) == "table" then
local cs = s.categoryStyles[category]
if type(cs) == "table" then
return {
fontKey = cs.fontKey or baseKey,
fontSize = cs.fontSize and math.max(2, math.min(72, math.floor(cs.fontSize))) or baseSize,
fontBold = (cs.fontBold ~= nil) and (cs.fontBold == true) or baseBold,
rowSpacing = (cs.rowSpacing ~= nil) and math.max(0, math.min(15, cs.rowSpacing)) or baseSpacing,
}
end
end

return {
fontKey = baseKey,
fontSize = baseSize,
fontBold = baseBold,
rowSpacing = baseSpacing,
}
end

local function SetScopedStyle(scope, field, value)
local s = QuestBoard.saved
if not s then return end
if type(s.categoryStyles) ~= "table" then
s.categoryStyles = {}
end

if not scope or scope == "all" then
s[field] = value
for _, id in ipairs(GetAllScopeIds()) do
if id ~= "all" and type(s.categoryStyles[id]) == "table" then
s.categoryStyles[id][field] = nil
end
end
else
if type(s.categoryStyles[scope]) ~= "table" then
s.categoryStyles[scope] = {}
end
s.categoryStyles[scope][field] = value
end
end

local function GetFontSize(category)
return GetEffectiveStyle(category).fontSize
end

local function GetRowSpacing(category, isHud)
local sp = GetEffectiveStyle(category).rowSpacing
if isHud then
return math.max(0, sp - 1)
end
return sp
end

local function GetTaskFont(category)
local st = GetEffectiveStyle(category)
local size = st.fontSize
local selectedKey = st.fontKey
local entry, list = FindFontEntry(selectedKey)

local family = (entry and entry.path) or "$(MEDIUM_FONT)"
local style = (entry and entry.style) or "soft-shadow-thick"

if st.fontBold then
local foundBold = nil
for _, f in ipairs(list) do
if string.lower(f.key) == string.lower(selectedKey .. " Bold") then
foundBold = f.path
break
end
end
if foundBold then
family = foundBold
elseif selectedKey == "Univers 57" then
family = "$(BOLD_FONT)"
elseif selectedKey == "Futura Light" or selectedKey == "Futura Medium" then
family = "$(GAMEPAD_BOLD_FONT)"
else
style = "thick-outline"
end
end

return string.format("%s|%d|%s", family, size, style)
end

local function IsMouseInsideControl(ctrl)
if not ctrl or ctrl:IsHidden() then return false end
local mx, my = GetUIMousePosition()
local l, t, r, b = ctrl:GetLeft(), ctrl:GetTop(), ctrl:GetRight(), ctrl:GetBottom()
if not l or not t or not r or not b then return false end
return mx >= l and mx <= r and my >= t and my <= b
end

local function IsMouseOverRowText(row)
if not row or row.isEmpty or not row.label or row.label:IsHidden() then return false end
local mx, my = GetUIMousePosition()
local l, t, r, b = row.label:GetLeft(), row.label:GetTop(), row.label:GetRight(), row.label:GetBottom()
if not l or not t or not r or not b then return false end
local textW = row.label:GetTextWidth()
local hitRight = r
if textW and textW > 0 then
hitRight = math.min(r, l + math.max(12, textW + 6))
end
local hitLeft = l
if not (row.isHeader or row.isTimeZone or row.isDailyReset) and row.icon and not row.icon:IsHidden() then
local il = row.icon:GetLeft()
if il and il < hitLeft then
hitLeft = il
end
end
return mx >= hitLeft and mx <= hitRight and my >= (t - 1) and my <= (b + 1)
end

local function ApplyElevatedLayer(win, drawLevel, isTopmost)
if not win then return end
if type(win.SetDrawTier) == "function" then
pcall(function() win:SetDrawTier(DT_HIGH) end)
end
if type(win.SetDrawLayer) == "function" then
pcall(function() win:SetDrawLayer(DL_OVERLAY) end)
end
if type(win.SetDrawLevel) == "function" then
pcall(function() win:SetDrawLevel(drawLevel or 200) end)
end
if type(win.SetTopmost) == "function" then
pcall(function() win:SetTopmost(isTopmost == true) end)
end
end

local function ApplyHudLayer(win)
if not win then return end
if type(win.SetDrawTier) == "function" then
pcall(function() win:SetDrawTier(DT_MEDIUM) end)
end
if type(win.SetDrawLayer) == "function" then
pcall(function() win:SetDrawLayer(DL_CONTROLS) end)
end
if type(win.SetDrawLevel) == "function" then
pcall(function() win:SetDrawLevel(1) end)
end
if type(win.SetTopmost) == "function" then
pcall(function() win:SetTopmost(false) end)
end
end

HideTooltipSafe = function()
if InformationTooltip then
if type(ClearTooltip) == "function" then
pcall(function() ClearTooltip(InformationTooltip) end)
end
if type(InformationTooltip.ClearLines) == "function" then
pcall(function() InformationTooltip:ClearLines() end)
end
if type(InformationTooltip.SetHidden) == "function" then
pcall(function() InformationTooltip:SetHidden(true) end)
end
end
end

local function ShowElevatedTooltip(anchorCtrl, point, offsetX, offsetY, text, smallNoteStyle)
if not InformationTooltip or not anchorCtrl or anchorCtrl:IsHidden() or not text or text == "" then
HideTooltipSafe()
return
end
HideTooltipSafe()
pcall(function() InitializeTooltip(InformationTooltip, anchorCtrl, point or TOP, offsetX or 0, offsetY or 4, BOTTOM) end)
if smallNoteStyle then
pcall(function() InformationTooltip:AddLine(text, "$(MEDIUM_FONT)|14|soft-shadow-thick", 1.0, 1.0, 1.0, TOPLEFT, MODIFY_TEXT_TYPE_NONE) end)
else
pcall(function() InformationTooltip:AddLine(text, "ZoFontGame", 1.0, 0.96, 0.84, TOPLEFT, MODIFY_TEXT_TYPE_NONE) end)
end
pcall(function() InformationTooltip:SetHidden(false) end)
pcall(function() InformationTooltip:SetDrawTier(DT_HIGH) end)
pcall(function() InformationTooltip:SetDrawLayer(DL_OVERLAY) end)
pcall(function() InformationTooltip:SetDrawLevel(999) end)
pcall(function() InformationTooltip:SetTopmost(true) end)
pcall(function() InformationTooltip:BringWindowToTop() end)
end

local function IsTransferOpen()
return QuestBoard.transferWindow and not QuestBoard.transferWindow:IsHidden()
end

local function IsModalBlocked()
return (QuestBoard.popupWindow and not QuestBoard.popupWindow:IsHidden()) or IsTransferOpen()
end

local function CloseFontMenu()
QuestBoard.fontMenuOpen = false
if QuestBoard.fontMenu then
QuestBoard.fontMenu:SetHidden(true)
end
end

local function CloseScopeMenu()
QuestBoard.scopeMenuOpen = false
if QuestBoard.scopeMenu then
QuestBoard.scopeMenu:SetHidden(true)
end
end

local function CloseTransferHeaderMenu()
QuestBoard.transferHeaderMenuOpen = false
if QuestBoard.transferHeaderMenu then
QuestBoard.transferHeaderMenu:SetHidden(true)
end
end

CloseTabContextMenu = function()
QuestBoard.tabContextTabId = nil
if QuestBoard.tabContextMenu then
QuestBoard.tabContextMenu:SetHidden(true)
end
end

local function CloseCompanionContextMenu()
QuestBoard.companionContextKey = nil
if QuestBoard.companionContextMenu then
QuestBoard.companionContextMenu:SetHidden(true)
end
end

local function OpenCompanionContextMenu(compKey)
if IsModalBlocked() or not compKey then return end
CloseTabContextMenu()
local wm = WINDOW_MANAGER
if not QuestBoard.companionContextMenu then
local menu = wm:CreateTopLevelWindow("QuestBoardCompanionContextMenu")
QuestBoard.companionContextMenu = menu
menu:SetDimensions(136, 36)
menu:SetClampedToScreen(true)
menu:SetMouseEnabled(true)
menu:SetHidden(true)
ApplyElevatedLayer(menu, 680, false)
CreateBackdrop("QuestBoardCompanionContextBackdrop", menu, 0.98, 1)

local hideChip = CreateChip("QuestBoardCompanionCtxHide", menu, "Hide Companion",
"$(MEDIUM_FONT)|14|soft-shadow-thick", 124, 24, function()
local k = QuestBoard.companionContextKey
CloseCompanionContextMenu()
if k and QuestBoard.charSaved then
QuestBoard.charSaved.companionHidden = QuestBoard.charSaved.companionHidden or {}
QuestBoard.charSaved.companionHidden[k] = true
RefreshList()
end
end, true)
hideChip.btn:SetAnchor(CENTER, menu, CENTER, 0, 0)
end
QuestBoard.companionContextKey = compKey
local mx, my = GetUIMousePosition()
local sw, sh = GuiRoot:GetWidth(), GuiRoot:GetHeight()
local x = math.max(4, math.min(mx + 4, sw - 140))
local y = math.max(4, math.min(my + 4, sh - 40))
QuestBoard.companionContextMenu:ClearAnchors()
QuestBoard.companionContextMenu:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
ApplyElevatedLayer(QuestBoard.companionContextMenu, 680, false)
QuestBoard.companionContextMenu:SetHidden(false)
QuestBoard.companionContextMenu:BringWindowToTop()
end

local function ApplyVisibility()
if QuestBoard.mainFragment then QuestBoard.mainFragment:Refresh() end
if QuestBoard.settingsFragment then QuestBoard.settingsFragment:Refresh() end
if not (QuestBoard.saved and QuestBoard.saved.windowOpen) then
CloseTabContextMenu()
CloseTransferHeaderMenu()
if not IsModalBlocked() then
CloseModalPopup()
CloseTransferModal()
end
end
if not QuestBoard.settingsOpen then
CloseFontMenu()
CloseScopeMenu()
CloseTransferHeaderMenu()
end
end

local function CreateSceneFragment(control, conditionFunc)
local fragment = ZO_SimpleSceneFragment:New(control)
if conditionFunc then fragment:SetConditional(conditionFunc) end
HUD_SCENE:AddFragment(fragment)
HUD_UI_SCENE:AddFragment(fragment)
return fragment
end

local function SetMainOpen(open)
if not open and IsModalBlocked() then return end
if QuestBoard.saved then
QuestBoard.saved.windowOpen = open and true or false
end
ApplyVisibility()
if open then
SetGameCameraUIMode(true)
if QuestBoard.window and (QuestBoard.saved.bgAlpha or 0.94) >= 0.15 then
QuestBoard.window:BringWindowToTop()
end
elseif not QuestBoard.settingsOpen then
SetGameCameraUIMode(false)
end
end

local function ToggleMain()
if IsModalBlocked() then
if QuestBoard.popupWindow and not QuestBoard.popupWindow:IsHidden() then
QuestBoard.popupWindow:BringWindowToTop()
elseif QuestBoard.transferWindow and not QuestBoard.transferWindow:IsHidden() then
QuestBoard.transferWindow:BringWindowToTop()
end
return QuestBoard.saved and QuestBoard.saved.windowOpen
end
SetMainOpen(not (QuestBoard.saved and QuestBoard.saved.windowOpen))
return QuestBoard.saved and QuestBoard.saved.windowOpen
end

local function SetSettingsOpen(open)
if not open and IsModalBlocked() then return end
QuestBoard.settingsOpen = open and true or false
if not QuestBoard.settingsOpen then
CloseFontMenu()
CloseScopeMenu()
CloseTransferHeaderMenu()
end
ApplyVisibility()
if QuestBoard.settingsOpen then
SetGameCameraUIMode(true)
if QuestBoard.settingsWindow then
QuestBoard.settingsWindow:BringWindowToTop()
end
elseif not (QuestBoard.saved and QuestBoard.saved.windowOpen) then
SetGameCameraUIMode(false)
end
end

local function GetFilter()
local f = QuestBoard.saved and QuestBoard.saved.filter or "all"
if not FindTab(f) then
f = "all"
end
return f
end

local function ToggleHudMode()
if IsModalBlocked() or not QuestBoard.saved then return end
HideTooltipSafe()
local wasHud = (QuestBoard.saved.bgAlpha or 0.94) < 0.15
if not wasHud then
local filter = GetFilter()
QuestBoard.saved.hudPositions = QuestBoard.saved.hudPositions or {}
if not QuestBoard.saved.hudPositions[filter] then
local fx = QuestBoard.saved.hudX or QuestBoard.saved.windowX
local fy = QuestBoard.saved.hudY or QuestBoard.saved.windowY
if fx ~= nil and fy ~= nil then
QuestBoard.saved.hudPositions[filter] = { x = fx, y = fy }
end
end
QuestBoard.saved.savedAlpha = QuestBoard.saved.bgAlpha or 0.94
QuestBoard.saved.bgAlpha = 0.0
else
local restored = QuestBoard.saved.savedAlpha or 0.94
if restored < 0.15 then restored = 0.94 end
QuestBoard.saved.bgAlpha = restored
end
SetMainOpen(true)
RefreshList()
if type(QuestBoard.refreshSettingsUI) == "function" then
QuestBoard.refreshSettingsUI()
end
end

local function ToggleSettings()
if IsModalBlocked() then return end
CreateSettingsWindow()
SetSettingsOpen(not QuestBoard.settingsOpen)
if QuestBoard.settingsOpen and type(QuestBoard.refreshSettingsUI) == "function" then
QuestBoard.refreshSettingsUI()
end
end

function QuestBoard_ToggleMain()
ToggleMain()
end

function QuestBoard_ToggleHudMode()
ToggleHudMode()
end

function QuestBoard_ToggleSettings()
ToggleSettings()
end

CreateBackdrop = function(name, parent, alpha, edgeSize)
local es = edgeSize or 2
local backdrop = WINDOW_MANAGER:CreateControl(name, parent, CT_BACKDROP)
backdrop:SetAnchorFill(parent)
backdrop:SetCenterColor(0.05, 0.05, 0.06, alpha or 0.94)
backdrop:SetEdgeColor(0.48, 0.39, 0.20, alpha or 1)
backdrop:SetEdgeTexture("", 1, 1, es)
backdrop:SetInsets(es, es, -es, -es)
return backdrop
end

local function CreateLabel(name, parent, font, text)
local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
label:SetFont(font or DEFAULT_FONT)
label:SetText(text or "")
label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
return label
end

local function CreateDivider(parent, y, width)
local d = WINDOW_MANAGER:CreateControl(nil, parent, CT_BACKDROP)
d:SetDimensions(width, 1)
d:SetAnchor(TOPLEFT, parent, TOPLEFT, 20, y)
d:SetCenterColor(0.55, 0.44, 0.22, 0.50)
d:SetEdgeColor(0, 0, 0, 0)
return d
end

local function StyleChip(chip, selected)
chip._selected = selected and true or false
if not chip._enabled then
chip.bd:SetEdgeColor(0.24, 0.22, 0.20, 0.45)
chip.bd:SetCenterColor(0.06, 0.06, 0.06, 0.25)
chip.lbl:SetColor(0.55, 0.55, 0.55, 0.65)
chip.lbl:ClearAnchors()
chip.lbl:SetAnchor(CENTER, chip.btn, CENTER, 0, 0)
return
end

local isHovering = chip._hovered == true
local isPressed = chip._mouseDown == true

if isPressed then
chip.bd:SetEdgeColor(1.0, 0.90, 0.50, 1.0)
chip.bd:SetCenterColor(0.95, 0.78, 0.35, 0.42)
chip.lbl:SetColor(1.0, 1.0, 1.0, 1.0)
chip.lbl:ClearAnchors()
chip.lbl:SetAnchor(CENTER, chip.btn, CENTER, 0, 1)
return
end

chip.lbl:ClearAnchors()
chip.lbl:SetAnchor(CENTER, chip.btn, CENTER, 0, 0)

if isHovering then
chip.bd:SetEdgeColor(1.0, 0.86, 0.45, 1.0)
chip.bd:SetCenterColor(0.90, 0.74, 0.36, selected and 0.30 or 0.22)
chip.lbl:SetColor(1.0, 1.0, 1.0, 1.0)
elseif selected then
chip.bd:SetEdgeColor(0.88, 0.72, 0.36, 1)
chip.bd:SetCenterColor(0.85, 0.70, 0.35, 0.16)
chip.lbl:SetColor(1.0, 1.0, 1.0, 1.0)
else
chip.bd:SetEdgeColor(0.35, 0.32, 0.28, 0.95)
chip.bd:SetCenterColor(0, 0, 0, 0)
chip.lbl:SetColor(1.0, 1.0, 1.0, 1.0)
end
end

CreateChip = function(name, parent, text, font, width, height, onClick, singleLine, tooltipText, tooltipSmall)
local chipFont = font or "$(MEDIUM_FONT)|16|soft-shadow-thick"
local btn = WINDOW_MANAGER:CreateControl(name, parent, CT_BUTTON)
btn:SetDimensions(width, height)
btn:SetText("")
btn:SetMouseEnabled(true)

local bd = WINDOW_MANAGER:CreateControl(nil, btn, CT_BACKDROP)
bd:SetAnchorFill(btn)
bd:SetEdgeTexture("", 1, 1, 1)
bd:SetMouseEnabled(false)

local lbl = WINDOW_MANAGER:CreateControl(nil, btn, CT_LABEL)
lbl:SetAnchor(CENTER, btn, CENTER, 0, 0)
lbl:SetDimensions(math.max(10, width - 4), height)
lbl:SetFont(chipFont)
lbl:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
lbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
lbl:SetText(text or "")
lbl:SetMouseEnabled(false)
if singleLine then
if lbl.SetMaxLineCount then lbl:SetMaxLineCount(1) end
if lbl.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then lbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end
end

local chip = {
btn = btn,
bd = bd,
lbl = lbl,
_selected = false,
_enabled = true,
_hovered = false,
_mouseDown = false,
}
StyleChip(chip, false)

btn:SetHandler("OnMouseDown", function(self, mouseButton)
if mouseButton == MOUSE_BUTTON_INDEX_LEFT and chip._enabled then
chip._mouseDown = true
StyleChip(chip, chip._selected)
end
end)

btn:SetHandler("OnMouseUp", function(self, mouseButton)
if mouseButton == MOUSE_BUTTON_INDEX_LEFT then
chip._mouseDown = false
chip._hovered = IsMouseInsideControl(btn)
StyleChip(chip, chip._selected)
end
end)

btn:SetHandler("OnMouseEnter", function(self)
chip._hovered = true
StyleChip(chip, chip._selected)
if tooltipText and tooltipText ~= "" then
ShowElevatedTooltip(self, TOP, 0, 4, tooltipText, tooltipSmall == true)
end
end)

btn:SetHandler("OnMouseExit", function()
chip._hovered = false
chip._mouseDown = false
StyleChip(chip, chip._selected)
if tooltipText and tooltipText ~= "" then
HideTooltipSafe()
end
end)

if onClick then
btn:SetHandler("OnClicked", function()
if not chip._enabled then return end
chip._hovered = IsMouseInsideControl(btn)
StyleChip(chip, chip._selected)
onClick()
chip._hovered = IsMouseInsideControl(btn)
StyleChip(chip, chip._selected)
end)
end

function chip:SetText(newText)
lbl:SetText(newText or "")
end

function chip:SetHidden(hidden)
if hidden then
chip._hovered = false
chip._mouseDown = false
end
btn:SetHidden(hidden)
end

function chip:SetEnabled(enabled)
chip._enabled = enabled and true or false
btn:SetEnabled(chip._enabled)
if not chip._enabled then
chip._mouseDown = false
end
StyleChip(chip, chip._selected)
end

return chip
end

local function CreateScrollbar(name, parent, trackW, trackH, onOffsetChanged)
local wm = WINDOW_MANAGER
local track = wm:CreateControl(name, parent, CT_CONTROL)
track:SetDimensions(trackW, trackH)
track:SetMouseEnabled(true)

local trackBg = wm:CreateControl(nil, track, CT_BACKDROP)
trackBg:SetAnchorFill(track)
trackBg:SetCenterColor(0.05, 0.05, 0.055, 0.75)
trackBg:SetEdgeColor(0.45, 0.37, 0.20, 0.55)
trackBg:SetEdgeTexture("", 1, 1, 1)
trackBg:SetMouseEnabled(false)

local thumbW = math.max(3, trackW - 2)
local thumb = wm:CreateControl(nil, track, CT_BACKDROP)
thumb:SetDimensions(thumbW, 20)
thumb:SetAnchor(TOP, track, TOP, 0, 1)
thumb:SetCenterColor(0.72, 0.59, 0.28, 0.78)
thumb:SetEdgeColor(0.90, 0.76, 0.40, 0.85)
thumb:SetEdgeTexture("", 1, 1, 1)
thumb:SetMouseEnabled(false)

local sb = {
track = track,
thumb = thumb,
total = 0,
visible = 7,
offset = 0,
trackH = trackH,
thumbH = 20,
dragging = false,
}

function sb:Update(total, visible, offset)
sb.total = total
sb.visible = visible
local maxOff = math.max(0, total - visible)
sb.offset = math.max(0, math.min(maxOff, offset))
if maxOff <= 0 then
track:SetHidden(true)
return
end
track:SetHidden(false)
local innerH = math.max(18, sb.trackH - 2)
sb.thumbH = math.max(18, math.floor(innerH * (visible / total)))
thumb:SetDimensions(thumbW, sb.thumbH)
local travel = math.max(1, innerH - sb.thumbH)
local yOff = 1 + math.floor(travel * (sb.offset / maxOff) + 0.5)
thumb:ClearAnchors()
thumb:SetAnchor(TOP, track, TOP, 0, yOff)
end

function sb:SetHeight(newH)
sb.trackH = newH
track:SetDimensions(trackW, newH)
end

local function UpdateFromMouse()
local maxOff = math.max(0, sb.total - sb.visible)
if maxOff <= 0 then return end
local _, my = GetUIMousePosition()
local top = track:GetTop() + 1 + sb.thumbH * 0.5
local travel = math.max(1, sb.trackH - 2 - sb.thumbH)
local frac = math.max(0, math.min(1, (my - top) / travel))
local newOff = math.floor(frac * maxOff + 0.5)
if newOff ~= sb.offset then
sb.offset = newOff
if onOffsetChanged then onOffsetChanged(newOff) end
end
end

local DRAG_EV = name .. "_Drag"
local function StopDrag()
sb.dragging = false
track:SetHandler("OnUpdate", nil)
EVENT_MANAGER:UnregisterForEvent(DRAG_EV, EVENT_GLOBAL_MOUSE_UP)
end

track:SetHandler("OnMouseDown", function(self, mouseButton)
if mouseButton == MOUSE_BUTTON_INDEX_LEFT then
sb.dragging = true
EVENT_MANAGER:RegisterForEvent(DRAG_EV, EVENT_GLOBAL_MOUSE_UP, function(_, btn)
if btn == MOUSE_BUTTON_INDEX_LEFT then StopDrag() end
end)
track:SetHandler("OnUpdate", function()
if sb.dragging then UpdateFromMouse() end
end)
UpdateFromMouse()
end
end)
track:SetHandler("OnMouseUp", function()
StopDrag()
end)

return sb
end

local function IsSpecialRow(task)
return task and (task.isHeader or task.isTimeZone or task.isDailyReset) == true
end

local function FormatHeaderText(task)
local txt = task.text or ""
if task.collapsed then
return string.format("|cF2D16B> %s <|r", txt)
end
return string.format("|cF2D16Bv %s v|r", txt)
end

local function GetTaskText(task)
if task.isTimeZone then
return string.format("|cF2D16B%s|r", FormatCurrentLocalTimeAmPm(QuestBoard.colonBlinkOn))
end
if task.isDailyReset then
return string.format("|cF2D16B%s|r", FormatDailyResetRemainingLabel(QuestBoard.colonBlinkOn))
end
if task.isHeader then
return FormatHeaderText(task)
end
if task.isCompanionInfo then
return task.compName or ""
end
if task.isAutoPersonal then
return task.text
end
local tab = task.category and FindTab(task.category)
if tab and not tab.isAll then
local color = task.done and "6F8A6F" or (tab.color or "6FD4B8")
return string.format("|c%s[%s]|r %s", color, tab.name, task.text)
end
return task.text
end

local function GetCounts()
local total, done = 0, 0
local filter = GetFilter()
if IsLockedPersonalTab(filter) then
local pTasks = QuestBoard.personalTasks or {}
for _, t in ipairs(pTasks) do
total = total + 1
if t.done then done = done + 1 end
end
return total, done
end
local data = GetData()
if data and data.tasks then
for _, t in ipairs(data.tasks) do
if not IsSpecialRow(t) and (filter == "all" or t.category == filter) then
total = total + 1
if t.done then done = done + 1 end
end
end
end
return total, done
end

local function CheckDailyReset()
if not QuestBoard.saved or not QuestBoard.saved.autoResetDaily then return false end
local currentDay = GetResetDayIndex()
local data = GetData()
if data and data.lastResetDay ~= currentDay then
for _, task in ipairs(data.tasks) do
if not IsSpecialRow(task) then
task.done = false
end
end
data.lastResetDay = currentDay
return true
end
return false
end

local function GetMetrics()
local s = QuestBoard.saved
local bgAlpha = s.bgAlpha
if bgAlpha == nil then bgAlpha = 0.94 end

local listTop = GetListTop()
local m = {
isHud = (bgAlpha < 0.15),
normalW = math.max(MIN_WINDOW_WIDTH, math.min(MAX_WINDOW_SIZE, s.windowWidth or 460)),
normalH = math.max(MIN_WINDOW_HEIGHT, math.min(MAX_WINDOW_SIZE, s.windowHeight or 510)),
}

if m.isHud then
m.maxLabelW = math.max(260, m.normalW - 52)
m.w = m.normalW
m.btnW = m.w - 8
m.labelW = m.maxLabelW
m.listTop = 8
m.minRowH = 28
m.pad = 4
m.budget = math.max(200, GuiRoot:GetHeight() - 140)
else
m.w = m.normalW
m.btnW = m.normalW - 36
m.labelW = m.normalW - 78
m.listTop = listTop
m.minRowH = 36
m.pad = 8
m.budget = m.normalH - listTop - BOTTOM_PAD
end
return m
end

local function MeasureText(text, m, category)
local font = GetTaskFont(category)
local size = GetFontSize(category)
local minH = size + 4

local ml = QuestBoard.measureLabel
if not ml then return minH, 80 end

ml:SetFont(font)
ml:SetWidth(m.isHud and m.maxLabelW or m.labelW)
ml:SetText(text)
local h = ml:GetTextHeight() or 0
local w = ml:GetTextWidth() or 0
return math.max(h, minH), w
end

RebuildPages = function()
local saved = QuestBoard.saved
local m = GetMetrics()
local filter = GetFilter()

local hideDone = saved.hideDone == true
local filtered = {}

if IsLockedPersonalTab(filter) then
QuestBoard.personalTasks = BuildPersonalTasks()
for idx, task in ipairs(QuestBoard.personalTasks) do
if not (task.done and hideDone) then
filtered[#filtered + 1] = idx
end
end
QuestBoard.filtered = filtered

local pages = {}
local cur, curH = nil, 0
for _, idx in ipairs(filtered) do
local task = QuestBoard.personalTasks[idx]
local cat = task.category
local mainTextH, textW = MeasureText(GetTaskText(task), m, cat)
local textH = mainTextH
if task.isCompanionInfo and task.compDailies and task.compDailies ~= "" and QuestBoard.measureLabel then
local ml = QuestBoard.measureLabel
ml:SetFont("$(MEDIUM_FONT)|14|soft-shadow-thick")
ml:SetWidth(m.isHud and m.maxLabelW or m.labelW)
ml:SetText(task.compDailies)
local subH = math.max(16, ml:GetTextHeight() or 16)
local subW = ml:GetTextWidth() or 80
textH = mainTextH + subH + 2
textW = math.max(textW, subW)
end
local minRowH = math.max(m.minRowH, GetFontSize(cat) + (m.isHud and 8 or 10))
local rowH = math.max(minRowH, textH + m.pad)
local sp = GetRowSpacing(cat, m.isHud)
local need = rowH + sp

if not cur or #cur.items >= PAGE_SIZE or (#cur.items > 0 and curH + need > m.budget) then
cur = { items = {}, heights = {}, textHs = {}, mainTextHs = {}, textWs = {}, spacings = {}, categories = {} }
pages[#pages + 1] = cur
curH = 0
end
local n = #cur.items + 1
cur.items[n] = idx
cur.heights[n] = rowH
cur.textHs[n] = textH
cur.mainTextHs[n] = mainTextH
cur.textWs[n] = textW
cur.spacings[n] = sp
cur.categories[n] = cat
curH = curH + need
end

if #pages == 0 then
pages[1] = { items = {}, heights = {}, textHs = {}, mainTextHs = {}, textWs = {}, spacings = {}, categories = {} }
end
QuestBoard.pages = pages
return pages
end

local allTasks = GetData().tasks
local activeHeaderCollapsed = false

for idx, task in ipairs(allTasks) do
local inScope = (filter == "all" or task.category == filter)
if inScope then
if task.isHeader then
activeHeaderCollapsed = (task.collapsed == true)
filtered[#filtered + 1] = idx
elseif IsSpecialRow(task) then
if not activeHeaderCollapsed then
filtered[#filtered + 1] = idx
end
else
if not activeHeaderCollapsed then
local isDone = task.done
local keep = QuestBoard.pendingKeep
if keep and keep.index == idx then isDone = keep.wasDone end

if not (isDone and hideDone) then
filtered[#filtered + 1] = idx
end
end
end
end
end
QuestBoard.filtered = filtered

local pages = {}
local cur, curH = nil, 0
for _, idx in ipairs(filtered) do
local task = allTasks[idx]
local cat = IsSpecialRow(task) and nil or task.category
local textH, textW = MeasureText(GetTaskText(task), m, cat)
local minRowH = math.max(m.minRowH, GetFontSize(cat) + (m.isHud and 8 or 10))
local rowH = math.max(minRowH, textH + m.pad)
local sp = GetRowSpacing(cat, m.isHud)
local need = rowH + sp

if not cur or #cur.items >= PAGE_SIZE or (#cur.items > 0 and curH + need > m.budget) then
cur = { items = {}, heights = {}, textHs = {}, textWs = {}, spacings = {}, categories = {} }
pages[#pages + 1] = cur
curH = 0
end
local n = #cur.items + 1
cur.items[n] = idx
cur.heights[n] = rowH
cur.textHs[n] = textH
cur.textWs[n] = textW
cur.spacings[n] = sp
cur.categories[n] = cat
curH = curH + need
end

if #pages == 0 then
pages[1] = { items = {}, heights = {}, textHs = {}, textWs = {}, spacings = {}, categories = {} }
end
QuestBoard.pages = pages
return pages
end

local function GetPageCount()
if not QuestBoard.saved or not GetData().tasks then return 1 end
return math.max(1, #RebuildPages())
end

local function EscapeLuaString(s)
    s = tostring(s or "")
    s = s:gsub("\\", "\\\\")
    s = s:gsub('"', '\\"')
    s = s:gsub("\n", "\\n")
    s = s:gsub("\r", "")
    return s
end

local function SerializeEntry(entry)
return string.format(
'{text="%s",done=%s,isHeader=%s,isTimeZone=%s,isDailyReset=%s,collapsed=%s,category=%s}',
EscapeLuaString(entry.text or ""),
entry.done and "true" or "false",
entry.isHeader and "true" or "nil",
entry.isTimeZone and "true" or "nil",
entry.isDailyReset and "true" or "nil",
entry.isHeader and (entry.collapsed and "true" or "false") or "nil",
entry.category and string.format('"%s"', EscapeLuaString(entry.category)) or "nil"
)
end

local function BuildExportString(tabId)
local scopeId = tabId or "all"
local data = GetData()
local tasks = (data and data.tasks) or {}
local items = {}

if scopeId == "all" then
for _, t in ipairs(tasks) do
items[#items + 1] = {
text = t.text or "",
done = (not IsSpecialRow(t)) and (t.done == true) or false,
isHeader = t.isHeader == true or nil,
isTimeZone = t.isTimeZone == true or nil,
isDailyReset = t.isDailyReset == true or nil,
collapsed = t.isHeader == true and (t.collapsed == true) or nil,
category = t.category,
}
end
elseif scopeId == "shopping" then
local pTasks = BuildPersonalTasks()
for _, t in ipairs(pTasks) do
items[#items + 1] = {
text = t.text or "",
done = t.done == true,
category = "shopping",
}
end
else
for _, t in ipairs(tasks) do
if t.category == scopeId then
items[#items + 1] = {
text = t.text or "",
done = (not IsSpecialRow(t)) and (t.done == true) or false,
isHeader = t.isHeader == true or nil,
isTimeZone = t.isTimeZone == true or nil,
isDailyReset = t.isDailyReset == true or nil,
collapsed = t.isHeader == true and (t.collapsed == true) or nil,
category = scopeId,
}
end
end
end

local st = GetEffectiveStyle(scopeId)
local styleHeader = string.format(
'style={fontKey="%s",fontSize=%d,fontBold=%s,rowSpacing=%d}',
EscapeLuaString(st.fontKey or "Univers 57"),
math.max(2, math.min(72, math.floor(st.fontSize or DEFAULT_FONT_SIZE))),
st.fontBold and "true" or "false",
math.max(0, math.min(15, math.floor(st.rowSpacing or DEFAULT_SPACING)))
)

local parts = {}
parts[#parts + 1] = "QBEXP1|" .. EscapeLuaString(tostring(scopeId)) .. "|{" .. styleHeader .. ",items={"
for i, it in ipairs(items) do
parts[#parts + 1] = SerializeEntry(it) .. (i < #items and "," or "")
end
parts[#parts + 1] = "}}"
return table.concat(parts)
end

local function ParseImportString(rawText)
if type(rawText) ~= "string" then return nil end
local trimmed = rawText:match("^%s*(.-)%s*$")
if trimmed == "" then return nil end

local body = trimmed
local prefix = "QBEXP1|"
if trimmed:sub(1, #prefix) == prefix then
local rest = trimmed:sub(#prefix + 1)
local sepPos = rest:find("|", 1, true)
if not sepPos then return nil end
body = rest:sub(sepPos + 1)
end

body = body:match("^%s*(.-)%s*$")
if body:sub(1, 1) ~= "{" or body:sub(-1) ~= "}" then
return nil
end

local chunk = "return " .. body
local fn, err = zo_loadstring and zo_loadstring(chunk) or loadstring(chunk)
if not fn and err then return nil end
local ok, decoded = pcall(fn)
if not ok or type(decoded) ~= "table" then
return nil
end

local sourceList = decoded
local importedStyle = nil
if type(decoded.items) == "table" then
sourceList = decoded.items
if type(decoded.style) == "table" then
importedStyle = {
fontKey = type(decoded.style.fontKey) == "string" and decoded.style.fontKey or nil,
fontSize = type(decoded.style.fontSize) == "number" and math.max(2, math.min(72, math.floor(decoded.style.fontSize))) or nil,
fontBold = type(decoded.style.fontBold) == "boolean" and decoded.style.fontBold or nil,
rowSpacing = type(decoded.style.rowSpacing) == "number" and math.max(0, math.min(15, math.floor(decoded.style.rowSpacing))) or nil,
}
end
end

local parsedItems = {}
for _, row in ipairs(sourceList) do
if type(row) == "table" and type(row.text) == "string" then
local isTime = (row.isTimeZone == true) or (row.isDailyReset == true)
local isHeader = (not isTime and row.isHeader == true) or nil
parsedItems[#parsedItems + 1] = {
text = row.text:sub(1, MAX_TASK_CHARS),
done = (not isTime and not isHeader) and (row.done == true) or false,
isHeader = isHeader,
isTimeZone = row.isTimeZone == true or nil,
isDailyReset = row.isDailyReset == true or nil,
collapsed = isHeader and (row.collapsed == true) or nil,
}
end
end

if #parsedItems == 0 and not importedStyle then return nil end
return parsedItems, importedStyle
end

local function GetExportChoices()
local choices = {}
for _, tab in ipairs(GetTabs()) do
choices[#choices + 1] = {
id = tab.id,
tabId = tab.id,
label = tab.name,
}
end
if #choices == 0 then
choices[#choices + 1] = { id = "all", tabId = "all", label = GetScopeName("all") }
end
return choices
end

local function GetImportChoices()
local choices = {}
for _, tab in ipairs(GetTabs()) do
if not IsLockedPersonalTab(tab.id) then
choices[#choices + 1] = {
id = tab.id,
tabId = tab.id,
label = tab.name,
}
end
end
if #choices == 0 then
choices[#choices + 1] = { id = "all", tabId = "all", label = GetScopeName("all") }
end
return choices
end

local function ApplyImportedItems(targetChoice, parsedItems, importedStyle)
if not targetChoice or ((not parsedItems or #parsedItems == 0) and not importedStyle) then return false end
local data = GetData()
if not data or type(data.tasks) ~= "table" then return false end

local tabId = targetChoice.tabId or targetChoice.id or "all"
if IsLockedPersonalTab(tabId) then return false end
local tab = FindTab(tabId)
local cat = (tab and not tab.isAll) and tab.id or nil
local lastInsertedIdx = nil

if parsedItems and #parsedItems > 0 then
for _, it in ipairs(parsedItems) do
table.insert(data.tasks, {
text = it.text,
done = it.done == true,
isHeader = it.isHeader == true or nil,
isTimeZone = it.isTimeZone == true or nil,
isDailyReset = it.isDailyReset == true or nil,
collapsed = it.isHeader == true and (it.collapsed == true) or nil,
category = cat,
})
lastInsertedIdx = #data.tasks
end
end

if importedStyle and QuestBoard.saved then
if importedStyle.fontKey ~= nil then
SetScopedStyle(tabId, "fontKey", importedStyle.fontKey)
end
if importedStyle.fontSize ~= nil then
SetScopedStyle(tabId, "fontSize", importedStyle.fontSize)
end
if importedStyle.fontBold ~= nil then
SetScopedStyle(tabId, "fontBold", importedStyle.fontBold)
end
if importedStyle.rowSpacing ~= nil then
SetScopedStyle(tabId, "rowSpacing", importedStyle.rowSpacing)
end
ApplyFonts()
end

QuestBoard.saved.filter = tabId
if lastInsertedIdx then
QuestBoard.focusTask = lastInsertedIdx
end

QuestBoard.page = 1
RefreshList()
if type(QuestBoard.refreshSettingsUI) == "function" then
QuestBoard.refreshSettingsUI()
end
return true
end

UpdateLayout = function()
if not QuestBoard.window or not QuestBoard.saved then return end

local m = GetMetrics()
local isHudMode = m.isHud
local isCollapsed = QuestBoard.saved.collapsed and not isHudMode
local normalW, normalH = m.normalW, m.normalH

local w = m.w
local btnW = m.btnW
local labelW = m.labelW

if isHudMode then
local maxHudRowW = 90
for i = 1, PAGE_SIZE do
local row = QuestBoard.rows[i]
if row and not row.isEmpty then
local leftPad = (row.isHeader or row.isTimeZone or row.isDailyReset) and 10 or 34
local needW = leftPad + (row.textW or 60) + 12
if needW > maxHudRowW then
maxHudRowW = needW
end
end
end
w = math.min(normalW, math.max(96, maxHudRowW + 8))
btnW = math.max(88, w - 8)
end

local backdrop = WINDOW_MANAGER:GetControlByName("QuestBoardMainBackdrop")
if backdrop then
if isHudMode then
backdrop:SetHidden(true)
else
local bgAlpha = QuestBoard.saved.bgAlpha
if bgAlpha == nil then bgAlpha = 0.94 end
backdrop:SetHidden(false)
backdrop:SetCenterColor(0.05, 0.05, 0.06, bgAlpha)
backdrop:SetEdgeColor(0.48, 0.39, 0.20, bgAlpha)
end
end

if isHudMode then
ApplyHudLayer(QuestBoard.window)
else
QuestBoard.window:SetDrawTier(DT_MEDIUM)
QuestBoard.window:SetDrawLayer(DL_CONTROLS)
QuestBoard.window:SetDrawLevel(50)
QuestBoard.window:SetTopmost(false)
end

local isLocked = QuestBoard.saved.locked or IsModalBlocked()
QuestBoard.window:SetMovable(not isLocked)
QuestBoard.window:SetClampedToScreen(true)
if QuestBoard.window.SetResizeHandleSize and QuestBoard.window.SetDimensionConstraints then
if not isHudMode and not isCollapsed and not isLocked then
local maxW = math.min(MAX_WINDOW_SIZE, GuiRoot:GetWidth())
local maxH = math.min(MAX_WINDOW_SIZE, GuiRoot:GetHeight())
QuestBoard.window:SetResizeHandleSize(8)
QuestBoard.window:SetDimensionConstraints(MIN_WINDOW_WIDTH, MIN_WINDOW_HEIGHT, maxW, maxH)
else
QuestBoard.window:SetResizeHandleSize(0)
QuestBoard.window:SetDimensionConstraints(0, 0, 0, 0)
end
end
if QuestBoard.buttonWindow then
QuestBoard.buttonWindow:SetMovable(not isLocked)
end

for _, ctrl in ipairs(QuestBoard.chromeControls) do
if ctrl then
if isHudMode then
ctrl:SetHidden(true)
elseif isCollapsed then
local keepInHeader = (ctrl == QuestBoard.titleLabel)
or (ctrl == QuestBoard.collapseBtn)
or (ctrl == QuestBoard.infoBtn)
or (ctrl:GetName() == "QuestBoardSettingsOpenBtn")
or (ctrl:GetName() == "QuestBoardCloseButton")
ctrl:SetHidden(not keepInHeader)
else
ctrl:SetHidden(false)
end
end
end

local gap = 4
local totalSpan = normalW - 36
local avail = totalSpan - gap * 4
local baseW = math.floor(avail / 5)
local rem = avail - baseW * 5

local slotWidths, slotOffsets = {}, {}
local sx = 0
for idx = 1, 5 do
local cw = baseW + (idx <= rem and 1 or 0)
slotWidths[idx] = cw
slotOffsets[idx] = sx
sx = sx + cw + gap
end

local tabs = GetTabs()
if QuestBoard.addWinButton then
local canAdd = #tabs < MAX_TABS
QuestBoard.addWinButton:SetEnabled(canAdd)
QuestBoard.addWinButton:SetAlpha(canAdd and 1.0 or 0.4)
end

QuestBoard.tabSlots = {}
if not isHudMode and not isCollapsed then
for i = 1, MAX_TABS do
local chip = QuestBoard.tabChips[i]
local tab = tabs[i]
if chip then
if tab then
local col = ((i - 1) % 5) + 1
local rowY = (i <= 5) and TABS_ROW1_Y or TABS_ROW2_Y
local cw = slotWidths[col]
local cx = 18 + slotOffsets[col]
chip.tabId = tab.id
chip.tabIndex = i
chip:SetText(tab.name)
chip.btn:ClearAnchors()
chip.btn:SetAnchor(TOPLEFT, QuestBoard.window, TOPLEFT, cx, rowY)
chip.btn:SetDimensions(cw, 24)
chip.lbl:SetDimensions(math.max(10, cw - 4), 24)
chip:SetHidden(false)

QuestBoard.tabSlots[i] = { x = cx, y = rowY, w = cw, h = 24 }
else
chip.tabId = nil
chip.tabIndex = nil
chip:SetHidden(true)
end
end
end
else
for i = 1, MAX_TABS do
if QuestBoard.tabChips[i] then
QuestBoard.tabChips[i]:SetHidden(true)
end
end
end

local isPersonalLocked = IsLockedPersonalTab(GetFilter())
if QuestBoard.editBoxBg and QuestBoard.addButton and QuestBoard.secButton then
local ebW = (slotOffsets[3] + slotWidths[3]) - slotOffsets[1]
QuestBoard.editBoxBg:ClearAnchors()
QuestBoard.editBoxBg:SetAnchor(TOPLEFT, QuestBoard.window, TOPLEFT, 18 + slotOffsets[1], 52)
QuestBoard.editBoxBg:SetDimensions(ebW, 32)
QuestBoard.editBoxBg:SetAlpha(isPersonalLocked and 0.45 or 1.0)

if QuestBoard.editBox then
QuestBoard.editBox:ClearAnchors()
QuestBoard.editBox:SetAnchor(LEFT, QuestBoard.editBoxBg, LEFT, 10, 1)
QuestBoard.editBox:SetDimensions(math.max(90, ebW - 20), 22)
QuestBoard.editBox:SetMouseEnabled(not isPersonalLocked)
if isPersonalLocked and QuestBoard.editBox:HasFocus() and type(QuestBoard.editBox.LoseFocus) == "function" then
pcall(function() QuestBoard.editBox:LoseFocus() end)
end
end

QuestBoard.addButton.btn:ClearAnchors()
QuestBoard.addButton.btn:SetAnchor(TOPLEFT, QuestBoard.window, TOPLEFT, 18 + slotOffsets[4], 52)
QuestBoard.addButton.btn:SetDimensions(slotWidths[4], 32)
QuestBoard.addButton.lbl:SetDimensions(math.max(10, slotWidths[4] - 4), 32)
QuestBoard.addButton:SetEnabled(not isPersonalLocked)

QuestBoard.secButton.btn:ClearAnchors()
QuestBoard.secButton.btn:SetAnchor(TOPLEFT, QuestBoard.window, TOPLEFT, 18 + slotOffsets[5], 52)
QuestBoard.secButton.btn:SetDimensions(slotWidths[5], 32)
QuestBoard.secButton.lbl:SetDimensions(math.max(10, slotWidths[5] - 4), 32)
QuestBoard.secButton:SetEnabled(not isPersonalLocked)
end

local y = m.listTop
for i = 1, PAGE_SIZE do
local row = QuestBoard.rows[i]
if row then
if row.isEmpty then
row.button:SetHidden(true)
row.strike:SetHidden(true)
if row.subLabel then row.subLabel:SetHidden(true) end
else
local rowH = row.height or m.minRowH
local textH = row.textH or (rowH - m.pad)
local labelY = math.max(m.pad / 2, math.floor((rowH - textH) / 2))
local leftPad = (row.isHeader or row.isTimeZone or row.isDailyReset) and 10 or 34
local curLabelW = isHudMode and math.max(40, btnW - leftPad - 4) or labelW

row.button:ClearAnchors()
row.icon:ClearAnchors()
row.label:ClearAnchors()

row.button:SetAnchor(TOPLEFT, QuestBoard.window, TOPLEFT, isHudMode and 4 or 18, y)
row.icon:SetAnchor(TOPLEFT, row.button, TOPLEFT, 4, math.max(2, math.floor((rowH - 22) / 2)))
row.label:SetAnchor(TOPLEFT, row.button, TOPLEFT, leftPad, labelY)
row.label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)

row.button:SetDimensions(btnW, rowH)
if row.isCompanionInfo and row.mainTextH then
row.label:SetDimensions(curLabelW, row.mainTextH + 2)
else
row.label:SetDimensions(curLabelW, textH + 4)
end
if row.subLabel then
if row.isCompanionInfo and not isCollapsed then
row.subLabel:ClearAnchors()
row.subLabel:SetAnchor(TOPLEFT, row.label, BOTTOMLEFT, 0, 1)
row.subLabel:SetDimensions(curLabelW, 20)
else
row.subLabel:SetHidden(true)
end
end

if isCollapsed then
row.button:SetHidden(true)
row.strike:SetHidden(true)
else
row.button:SetHidden(false)
end

y = y + rowH + (row.spacing or GetRowSpacing(row.category, isHudMode))
end
end
end

if QuestBoard.emptyLabel then
local show = (not isHudMode) and (not isCollapsed) and (#QuestBoard.filtered == 0)
QuestBoard.emptyLabel:SetHidden(not show)
if show then
local filter = GetFilter()
local doneHidden = false
if QuestBoard.saved.hideDone then
if isPersonalLocked then
for _, t in ipairs(QuestBoard.personalTasks or {}) do
if t.done then
doneHidden = true
break
end
end
else
for _, t in ipairs(GetData().tasks) do
if (not IsSpecialRow(t)) and t.done and (filter == "all" or t.category == filter) then
doneHidden = true
break
end
end
end
end
if doneHidden then
QuestBoard.emptyLabel:SetText(L.EMPTY_HIDDEN)
elseif filter == "all" then
QuestBoard.emptyLabel:SetText(L.EMPTY_ALL)
else
QuestBoard.emptyLabel:SetText(string.format(L.EMPTY_CAT, GetScopeName(filter)))
end
QuestBoard.emptyLabel:ClearAnchors()
QuestBoard.emptyLabel:SetAnchor(TOP, QuestBoard.window, TOP, 0, m.listTop + 30)
QuestBoard.emptyLabel:SetDimensions(normalW - 60, 30)
end
end

if QuestBoard.showCompanionChip then
local compKey = GetActiveCompanionInfo()
local cs = QuestBoard.charSaved
local isCompHidden = compKey and cs and cs.companionHidden and cs.companionHidden[compKey]
QuestBoard.showCompanionChip:SetHidden(isHudMode or isCollapsed or (not isPersonalLocked) or (not isCompHidden))
end
if QuestBoard.undoButton then
local d = QuestBoard.lastDeleted
QuestBoard.undoButton:SetHidden(isHudMode or isCollapsed or d == nil or isPersonalLocked)
if d then
local n = #d.items
if d.deletedTab and n == 0 then
QuestBoard.undoButton:SetText(L.UNDO_BTN)
else
QuestBoard.undoButton:SetText(n > 1 and string.format("%s (%d)", L.UNDO_BTN, n) or L.UNDO_BTN)
end
end
end
if QuestBoard.hideDoneChip then
local hiding = QuestBoard.saved.hideDone == true
QuestBoard.hideDoneChip:SetText(hiding and L.SHOW_DONE or L.HIDE_DONE)
StyleChip(QuestBoard.hideDoneChip, hiding)
end

if QuestBoard.hudCounterBtn then
if isHudMode then
local textW = (QuestBoard.hudCounterLabel and QuestBoard.hudCounterLabel:GetTextWidth()) or 40
local cntW = math.max(58, math.min(w - 4, math.floor(textW + 24)))
local cntH = 22
QuestBoard.hudCounterBtn:ClearAnchors()
QuestBoard.hudCounterBtn:SetAnchor(TOP, QuestBoard.window, TOP, 0, y + 2)
QuestBoard.hudCounterBtn:SetDimensions(cntW, cntH)
if QuestBoard.hudCounterBg then
QuestBoard.hudCounterBg:SetAnchorFill(QuestBoard.hudCounterBtn)
end
if QuestBoard.hudCounterLabel then
QuestBoard.hudCounterLabel:SetDimensions(cntW - 6, cntH)
end
QuestBoard.hudCounterBtn:SetHidden(false)
else
if type(FinishHudCounterDrag) == "function" then
pcall(FinishHudCounterDrag)
end
QuestBoard.hudCounterBtn:SetHidden(true)
end
end

local finalW, finalH
if isCollapsed then
finalW, finalH = normalW, 46
elseif isHudMode then
finalW, finalH = w, math.max(36, y + 30)
else
finalW, finalH = normalW, math.max(normalH, y + BOTTOM_PAD)
end

if not QuestBoard.isResizing then
local prevW, prevH = QuestBoard.window:GetWidth(), QuestBoard.window:GetHeight()
local sizeChanged = (math.abs((prevW or 0) - finalW) > 0.5) or (math.abs((prevH or 0) - finalH) > 0.5)
if sizeChanged then
QuestBoard.window:SetDimensions(finalW, finalH)
end

local screenW, screenH = GuiRoot:GetWidth(), GuiRoot:GetHeight()
if screenW > 0 and screenH > 0 then
if isHudMode then
local filter = GetFilter()
QuestBoard.saved.hudPositions = QuestBoard.saved.hudPositions or {}
local pos = QuestBoard.saved.hudPositions[filter]
local hx = pos and pos.x
local hy = pos and pos.y
if hx == nil or hy == nil then
hx = QuestBoard.saved.hudX or QuestBoard.saved.windowX or QuestBoard.window:GetLeft()
hy = QuestBoard.saved.hudY or QuestBoard.saved.windowY or QuestBoard.window:GetTop()
end
if hx and hy then
local cx = math.max(0, math.min(hx, screenW - finalW))
local cy = math.max(0, math.min(hy, screenH - finalH))
if sizeChanged or math.abs((QuestBoard.window:GetLeft() or cx) - cx) > 0.5 or math.abs((QuestBoard.window:GetTop() or cy) - cy) > 0.5 then
QuestBoard.window:ClearAnchors()
QuestBoard.window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, cx, cy)
end
QuestBoard.saved.hudPositions[filter] = { x = cx, y = cy }
end
else
local wx = QuestBoard.saved.windowX or QuestBoard.window:GetLeft()
local wy = QuestBoard.saved.windowY or QuestBoard.window:GetTop()
if wx and wy then
local cx = math.max(0, math.min(wx, screenW - finalW))
local cy = math.max(0, math.min(wy, screenH - finalH))
if sizeChanged or math.abs((QuestBoard.window:GetLeft() or cx) - cx) > 0.5 or math.abs((QuestBoard.window:GetTop() or cy) - cy) > 0.5 then
QuestBoard.window:ClearAnchors()
QuestBoard.window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, cx, cy)
end
QuestBoard.saved.windowX = cx
QuestBoard.saved.windowY = cy
end
end
end
end

if QuestBoard.popupWindow and not QuestBoard.popupWindow:IsHidden() then
QuestBoard.popupWindow:ClearAnchors()
QuestBoard.popupWindow:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
QuestBoard.popupWindow:BringWindowToTop()
end

if QuestBoard.transferWindow and not QuestBoard.transferWindow:IsHidden() then
QuestBoard.transferWindow:ClearAnchors()
QuestBoard.transferWindow:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
QuestBoard.transferWindow:BringWindowToTop()
end

if QuestBoard.collapseBtn then
if isCollapsed then
QuestBoard.collapseBtn:SetText("+")
else
QuestBoard.collapseBtn:SetText("-")
end
end
end

local function UpdateFilterChips()
local filter = GetFilter()
for _, chip in ipairs(QuestBoard.tabChips) do
if chip.tabId then
StyleChip(chip, chip.tabId == filter)
end
end
end

local function UpdateEditHint()
if not QuestBoard.editBox then return end
local filter = GetFilter()
if IsLockedPersonalTab(filter) then
QuestBoard.editBox:SetDefaultText(L.EDIT_HINT_LOCKED)
elseif filter == "all" then
QuestBoard.editBox:SetDefaultText(L.EDIT_HINT_ALL)
else
QuestBoard.editBox:SetDefaultText(string.format(L.EDIT_HINT_CAT, GetScopeName(filter)))
end
end

local function UpdateButtonCounter()
local total, done = GetCounts()
local remaining = total - done
local txt = string.format("%d/%d", remaining, total)
local r, g, b, a = 1.0, 1.0, 1.0, 1
if total > 0 and remaining == 0 then
r, g, b, a = 0.45, 0.85, 0.50, 1
end
if QuestBoard.counterLabel then
QuestBoard.counterLabel:SetText(txt)
QuestBoard.counterLabel:SetColor(r, g, b, a)
end
if QuestBoard.hudCounterLabel then
QuestBoard.hudCounterLabel:SetText(txt)
QuestBoard.hudCounterLabel:SetColor(r, g, b, a)
end
end

RefreshList = function()
if not QuestBoard.saved then return end

local filter = GetFilter()
local isPersonalLocked = IsLockedPersonalTab(filter)
local tasks = isPersonalLocked and QuestBoard.personalTasks or GetData().tasks
local pages = RebuildPages()
if isPersonalLocked then
tasks = QuestBoard.personalTasks
end
local pageCount = #pages
if QuestBoard.focusTask then
for p, pg in ipairs(pages) do
for _, idx in ipairs(pg.items) do
if idx == QuestBoard.focusTask then QuestBoard.page = p end
end
end
QuestBoard.focusTask = nil
end
QuestBoard.page = math.max(1, math.min(QuestBoard.page, pageCount))
local pageData = pages[QuestBoard.page]
local total, doneTotal = GetCounts()

for rowIndex = 1, PAGE_SIZE do
local row = QuestBoard.rows[rowIndex]
local taskIndex = pageData.items[rowIndex]
local task = taskIndex and tasks[taskIndex]
QuestBoard.pageTasks[rowIndex] = taskIndex

if row then
if task then
local isSpec = IsSpecialRow(task)
local cat = isSpec and nil or task.category
local strikeH = math.max(2, math.floor(GetFontSize(cat) / 10))
row.isEmpty = false
row.isHeader = task.isHeader == true
row.isTimeZone = task.isTimeZone == true
row.isDailyReset = task.isDailyReset == true
row.isCompanionInfo = task.isCompanionInfo == true
row.category = cat
row.height = pageData.heights[rowIndex]
row.textH = pageData.textHs[rowIndex]
row.mainTextH = pageData.mainTextHs and pageData.mainTextHs[rowIndex] or nil
row.textW = pageData.textWs[rowIndex]
row.spacing = pageData.spacings[rowIndex]

row.button:SetHidden(false)
row.label:SetHidden(false)
row.label:SetFont(GetTaskFont(cat))
row.label:SetText(GetTaskText(task))
if row.subLabel then
if task.isCompanionInfo and task.compDailies and task.compDailies ~= "" then
row.subLabel:SetFont("$(MEDIUM_FONT)|14|soft-shadow-thick")
row.subLabel:SetText(task.compDailies)
row.subLabel:SetColor(0.74, 0.74, 0.74, 0.95)
row.subLabel:SetAlpha(1)
row.subLabel:SetHidden(false)
else
row.subLabel:SetHidden(true)
end
end

if task.isTimeZone or task.isDailyReset or task.isHeader then
row.icon:SetHidden(true)
row.label:SetColor(1.0, 0.86, 0.45, 1)
row.strike:SetHidden(true)
elseif task.done then
row.icon:SetHidden(false)
row.icon:SetTexture("EsoUI/Art/Miscellaneous/check.dds")
row.icon:SetColor(0.35, 0.95, 0.45, 1)
row.label:SetColor(0.35, 0.95, 0.45, 1)

local textW = row.label:GetTextWidth()
if not textW or textW < 16 then
textW = math.min(row.label:GetWidth() or 120, zo_strlen(task.text or "") * 10 + 48)
end

row.strike:ClearAnchors()
row.strike:SetAnchor(LEFT, row.label, LEFT, 0, 0)
row.strike:SetDimensions(math.max(24, textW), strikeH)
row.strike:SetCenterColor(1.0, 0.12, 0.12, 1.0)
row.strike:SetEdgeColor(0, 0, 0, 0)
row.strike:SetDrawLayer(DL_OVERLAY)
row.strike:SetDrawLevel(99)
row.strike:SetHidden(false)
else
row.icon:SetHidden(false)
row.icon:SetTexture("EsoUI/Art/Buttons/decline_up.dds")
row.icon:SetColor(0.95, 0.35, 0.35, 1)
row.label:SetColor(1.0, 1.0, 1.0, 1)
row.strike:SetHidden(true)
end
else
row.isEmpty = true
row.isHeader = false
row.isTimeZone = false
row.isDailyReset = false
row.isCompanionInfo = false
row.mainTextH = nil
row.category = nil
row.button:SetHidden(true)
row.icon:SetHidden(true)
row.label:SetHidden(true)
if row.subLabel then row.subLabel:SetHidden(true) end
row.strike:SetHidden(true)
end
end
end

if QuestBoard.titleLabel then
if QuestBoard.editingIndex then
QuestBoard.titleLabel:SetText(L.TITLE_EDITING)
elseif QuestBoard.saved.collapsed then
QuestBoard.titleLabel:SetText(string.format(L.TITLE_COLLAPSED, doneTotal, total))
else
QuestBoard.titleLabel:SetText(L.TITLE)
end
end

if QuestBoard.pageLabel then
QuestBoard.pageLabel:SetText(string.format("%d/%d", QuestBoard.page, pageCount))
end
if QuestBoard.countLabel then
QuestBoard.countLabel:SetText(string.format(L.COUNT_SUMMARY, total, doneTotal))
end

UpdateFilterChips()
UpdateEditHint()
UpdateButtonCounter()
UpdateLayout()
if QuestBoard.settingsOpen and type(QuestBoard.refreshSettingsUI) == "function" then
QuestBoard.refreshSettingsUI()
end
end

local function RefreshTimeRowsOnly()
if not QuestBoard.saved or not QuestBoard.window or QuestBoard.window:IsHidden() then return end
if IsLockedPersonalTab(GetFilter()) then return end
local tasks = GetData().tasks
local anyUpdated = false
for i = 1, PAGE_SIZE do
local row = QuestBoard.rows[i]
local taskIndex = QuestBoard.pageTasks[i]
local task = taskIndex and tasks[taskIndex]
if row and task and (task.isTimeZone or task.isDailyReset) then
row.label:SetText(GetTaskText(task))
anyUpdated = true
end
end
if anyUpdated and QuestBoard.saved and (QuestBoard.saved.bgAlpha or 0.94) < 0.15 then
local m = GetMetrics()
local maxHudRowW = 90
for i = 1, PAGE_SIZE do
local r = QuestBoard.rows[i]
if r and not r.isEmpty then
local leftPad = (r.isHeader or r.isTimeZone or r.isDailyReset) and 10 or 34
local needW = leftPad + (r.textW or 60) + 12
if needW > maxHudRowW then
maxHudRowW = needW
end
end
end
local nextW = math.min(m.normalW, math.max(96, maxHudRowW + 8))
if math.abs((QuestBoard.window:GetWidth() or 0) - nextW) > 1 then
UpdateLayout()
end
end
end

CancelEdit = function()
local hadEdit = QuestBoard.editingIndex ~= nil
QuestBoard.editingIndex = nil
if hadEdit and QuestBoard.editBox then QuestBoard.editBox:SetText("") end
if QuestBoard.addButton then QuestBoard.addButton:SetText(L.ADD_BTN) end
end

local function StartEdit(taskIndex)
if IsLockedPersonalTab(GetFilter()) then return end
local task = GetData().tasks[taskIndex]
if not task or (IsSpecialRow(task) and not task.isHeader) or not QuestBoard.editBox then return end
SetGameCameraUIMode(true)
CancelEdit()
QuestBoard.editingIndex = taskIndex
QuestBoard.editBox:SetText(task.text)
if QuestBoard.addButton then QuestBoard.addButton:SetText(L.SAVE_BTN) end
RefreshList()
QuestBoard.editBox:TakeFocus()
end

local function CreateCustomTab(nameText)
local tabs = GetTabs()
if #tabs >= MAX_TABS then return end

local usedIds = {}
for _, tab in ipairs(tabs) do
usedIds[tab.id] = true
end
local slotNum = 1
while usedIds["custom" .. slotNum] do
slotNum = slotNum + 1
end
local newId = "custom" .. slotNum
local color = TAB_COLORS[((#tabs) % #TAB_COLORS) + 1]

table.insert(tabs, {
id = newId,
name = nameText,
color = color,
isDefault = false,
})

QuestBoard.saved.filter = newId
QuestBoard.page = 1
RefreshList()
if type(QuestBoard.refreshSettingsUI) == "function" then QuestBoard.refreshSettingsUI() end
end

local function RenameTab(tabId, newName)
if IsLockedPersonalTab(tabId) then return end
local tab = FindTab(tabId)
if not tab or not newName or newName == "" then return end
tab.name = newName
RefreshList()
if type(QuestBoard.refreshSettingsUI) == "function" then QuestBoard.refreshSettingsUI() end
end

local function InsertRowAtTabTop(tabId, rowFields)
if IsLockedPersonalTab(tabId) then return false end
local targetTab = FindTab(tabId)
if not targetTab then return end
local data = GetData()
local newCat = targetTab.isAll and nil or targetTab.id

local barKind = rowFields.isTimeZone and "timezone" or (rowFields.isDailyReset and "dailyreset" or nil)
if barKind then
for _, existing in ipairs(data.tasks) do
local sameCat = (newCat == nil and existing.category == nil) or (newCat == existing.category)
if sameCat then
if barKind == "timezone" and existing.isTimeZone then return false end
if barKind == "dailyreset" and existing.isDailyReset then return false end
end
end
end

local insertAt = 1
if newCat then
local foundCat = false
for i, t in ipairs(data.tasks) do
if t.category == newCat then
insertAt = i
foundCat = true
break
end
end
if not foundCat then
insertAt = #data.tasks + 1
end
end

local isTimeRow = (rowFields.isTimeZone == true) or (rowFields.isDailyReset == true)
local entry = {
text = rowFields.text or "",
done = false,
category = newCat,
isHeader = (not isTimeRow and rowFields.isHeader == true) or nil,
isTimeZone = rowFields.isTimeZone == true or nil,
isDailyReset = rowFields.isDailyReset == true or nil,
collapsed = (not isTimeRow and rowFields.isHeader == true) and false or nil,
}
table.insert(data.tasks, insertAt, entry)

QuestBoard.saved.filter = targetTab.id
QuestBoard.focusTask = insertAt
QuestBoard.page = 1
RefreshList()
if type(QuestBoard.refreshSettingsUI) == "function" then QuestBoard.refreshSettingsUI() end
return true
end

local function CopyTabContent(tabId)
if IsLockedPersonalTab(tabId) then return end
local tab = FindTab(tabId)
if not tab then return end
local data = GetData()
local copiedTasks = {}
for _, task in ipairs(data.tasks) do
local matches = tab.isAll or (task.category == tabId)
if matches then
local isTimeRow = (task.isTimeZone == true) or (task.isDailyReset == true)
copiedTasks[#copiedTasks + 1] = {
text = task.text,
done = isTimeRow and false or (task.done == true),
isHeader = (not isTimeRow and task.isHeader == true) or nil,
isTimeZone = task.isTimeZone == true or nil,
isDailyReset = task.isDailyReset == true or nil,
collapsed = (not isTimeRow and task.isHeader == true) and (task.collapsed == true) or nil,
}
end
end
QuestBoard.copiedTabData = {
sourceName = tab.name,
tasks = copiedTasks,
}
end

local function PasteTabContent(targetTabId)
if IsLockedPersonalTab(targetTabId) then return end
local copied = QuestBoard.copiedTabData
local targetTab = FindTab(targetTabId)
if not copied or not targetTab or not copied.tasks or #copied.tasks == 0 then return end
local data = GetData()
local newCat = targetTab.isAll and nil or targetTab.id
for _, item in ipairs(copied.tasks) do
local isTimeRow = (item.isTimeZone == true) or (item.isDailyReset == true)
table.insert(data.tasks, {
text = item.text,
done = isTimeRow and false or (item.done == true),
isHeader = (not isTimeRow and item.isHeader == true) or nil,
isTimeZone = item.isTimeZone == true or nil,
isDailyReset = item.isDailyReset == true or nil,
collapsed = (not isTimeRow and item.isHeader == true) and (item.collapsed == true) or nil,
category = newCat,
})
end
QuestBoard.saved.filter = targetTab.id
QuestBoard.page = GetPageCount()
RefreshList()
if type(QuestBoard.refreshSettingsUI) == "function" then QuestBoard.refreshSettingsUI() end
end

local function DeleteTab(tabId)
if IsLockedPersonalTab(tabId) then return end
local data = GetData()
local tabs = GetTabs()
local tab, pos = FindTab(tabId)
if not tab or IsDefaultTab(tab, pos) then return end
CancelEdit()
QuestBoard.pendingKeep = nil

table.remove(tabs, pos)

local remaining, removedTasks = {}, {}
for index, task in ipairs(data.tasks) do
if task.category == tabId then
removedTasks[#removedTasks + 1] = { index = index, task = task }
else
table.insert(remaining, task)
end
end
data.tasks = remaining

QuestBoard.lastDeleted = {
store = data,
items = removedTasks,
deletedTab = { index = pos, tab = tab },
}

if QuestBoard.saved.filter == tabId then
QuestBoard.saved.filter = "all"
end
if QuestBoard.fontScope == tabId then
QuestBoard.fontScope = "all"
end

QuestBoard.page = 1
RefreshList()
if type(QuestBoard.refreshSettingsUI) == "function" then QuestBoard.refreshSettingsUI() end
end

local function AddTask(asHeader)
if not QuestBoard.editBox or not QuestBoard.saved then return end
local filter = GetFilter()
if IsLockedPersonalTab(filter) then return end

local text = QuestBoard.editBox:GetText()
text = (text or ""):match("^%s*(.-)%s*$")

if QuestBoard.editingIndex then
local idx = QuestBoard.editingIndex
local task = GetData().tasks[idx]
if task and text ~= "" then task.text = text end
CancelEdit()
QuestBoard.focusTask = idx
RefreshList()
return
end

if text == "" then return end

table.insert(GetData().tasks, {
text = text,
done = false,
isHeader = asHeader and true or nil,
collapsed = asHeader and false or nil,
category = (filter ~= "all") and filter or nil,
})

if asHeader then
QuestBoard.selectedHeaderTask = #GetData().tasks
end

QuestBoard.editBox:SetText("")
QuestBoard.page = GetPageCount()
RefreshList()
if type(QuestBoard.refreshSettingsUI) == "function" then QuestBoard.refreshSettingsUI() end
QuestBoard.editBox:TakeFocus()
end

local function KeepInPlaceBriefly(taskIndex, wasDone)
local keep = { index = taskIndex, wasDone = wasDone }
QuestBoard.pendingKeep = keep
zo_callLater(function()
if QuestBoard.pendingKeep == keep then
QuestBoard.pendingKeep = nil
if type(RefreshList) == "function" then RefreshList() end
end
end, 450)
end

local function ClearCompleted()
if not QuestBoard.saved then return end
local filter = GetFilter()
if IsLockedPersonalTab(filter) then return end

CancelEdit()
QuestBoard.pendingKeep = nil
local data = GetData()
local remaining, removed = {}, {}
for index, task in ipairs(data.tasks) do
local inScope = (filter == "all") or (task.category == filter)
if (not IsSpecialRow(task)) and task.done and inScope then
removed[#removed + 1] = { index = index, task = task }
else
table.insert(remaining, task)
end
end

if #removed > 0 then
QuestBoard.lastDeleted = { store = data, items = removed }
end
data.tasks = remaining
QuestBoard.page = 1
RefreshList()
if type(QuestBoard.refreshSettingsUI) == "function" then QuestBoard.refreshSettingsUI() end
end

local function DeleteTask(taskIndex)
if IsLockedPersonalTab(GetFilter()) then return end
local data = GetData()
local task = data.tasks[taskIndex]
if not task then return end
CancelEdit()
QuestBoard.pendingKeep = nil
table.remove(data.tasks, taskIndex)
QuestBoard.lastDeleted = { store = data, items = { { index = taskIndex, task = task } } }
if QuestBoard.selectedHeaderTask == taskIndex then
QuestBoard.selectedHeaderTask = nil
end
RefreshList()
if type(QuestBoard.refreshSettingsUI) == "function" then QuestBoard.refreshSettingsUI() end
end

local function UndoDelete()
local d = QuestBoard.lastDeleted
if not d then return end
QuestBoard.lastDeleted = nil
CancelEdit()
QuestBoard.pendingKeep = nil

if d.deletedTab then
local tabs = EnsureTabsInitialized(d.store)
if #tabs < MAX_TABS then
local atTab = math.min(d.deletedTab.index, #tabs + 1)
table.insert(tabs, atTab, d.deletedTab.tab)
end
end

local tasks = d.store.tasks
local firstIndex
for _, item in ipairs(d.items) do
local at = math.min(item.index, #tasks + 1)
table.insert(tasks, at, item.task)
firstIndex = firstIndex or at
end
QuestBoard.focusTask = firstIndex
RefreshList()
if type(QuestBoard.refreshSettingsUI) == "function" then QuestBoard.refreshSettingsUI() end
end

ApplyFonts = function()
if not QuestBoard.saved then return end

if QuestBoard.titleLabel then QuestBoard.titleLabel:SetFont("$(BOLD_FONT)|23|soft-shadow-thick") end
if QuestBoard.editBox then QuestBoard.editBox:SetFont(DEFAULT_FONT) end
if QuestBoard.countLabel then QuestBoard.countLabel:SetFont("$(MEDIUM_FONT)|16|soft-shadow-thick") end
if QuestBoard.pageLabel then QuestBoard.pageLabel:SetFont("$(MEDIUM_FONT)|16|soft-shadow-thick") end

local isPersonalLocked = IsLockedPersonalTab(GetFilter())
local tasks = isPersonalLocked and QuestBoard.personalTasks or GetData().tasks
for i, row in ipairs(QuestBoard.rows) do
if row.label then
local taskIndex = QuestBoard.pageTasks[i]
local task = taskIndex and tasks[taskIndex]
local cat = (task and not IsSpecialRow(task)) and task.category or nil
row.label:SetFont(GetTaskFont(cat))
end
end
end

local function EnsureModalBlocker()
if QuestBoard.modalBlocker then return QuestBoard.modalBlocker end
local blocker = WINDOW_MANAGER:CreateTopLevelWindow("QuestBoardModalBlocker")
blocker:SetAnchorFill(GuiRoot)
blocker:SetMouseEnabled(true)
blocker:SetHidden(true)
ApplyElevatedLayer(blocker, 740, true)

local dim = WINDOW_MANAGER:CreateControl("QuestBoardModalBlockerDim", blocker, CT_BACKDROP)
dim:SetAnchorFill(blocker)
dim:SetCenterColor(0, 0, 0, 0.55)
dim:SetEdgeColor(0, 0, 0, 0)
dim:SetMouseEnabled(true)

dim:SetHandler("OnMouseDown", function()
if QuestBoard.popupWindow and not QuestBoard.popupWindow:IsHidden() then
QuestBoard.popupWindow:BringWindowToTop()
elseif QuestBoard.transferWindow and not QuestBoard.transferWindow:IsHidden() then
QuestBoard.transferWindow:BringWindowToTop()
end
end)

QuestBoard.modalBlocker = blocker
return blocker
end

local function FocusPopupEditBox(eb)
if not eb or eb:IsHidden() then return end
eb:SetMouseEnabled(true)
if type(eb.SetKeyboardEnabled) == "function" then
pcall(function() eb:SetKeyboardEnabled(true) end)
end
eb:TakeFocus()
zo_callLater(function()
if QuestBoard.popupWindow and not QuestBoard.popupWindow:IsHidden() and eb and not eb:IsHidden() then
eb:SetMouseEnabled(true)
if type(eb.SetKeyboardEnabled) == "function" then
pcall(function() eb:SetKeyboardEnabled(true) end)
end
eb:TakeFocus()
end
end, 30)
end

local function EnsureModalPopup()
if QuestBoard.popupWindow then return QuestBoard.popupWindow end

EnsureModalBlocker()
local wm = WINDOW_MANAGER
local pop = wm:CreateTopLevelWindow("QuestBoardPopupWindow")
QuestBoard.popupWindow = pop
pop:SetDimensions(296, 144)
pop:ClearAnchors()
pop:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
pop:SetMovable(false)
pop:SetMouseEnabled(true)
pop:SetClampedToScreen(true)
pop:SetHidden(true)
ApplyElevatedLayer(pop, 760, true)

CreateBackdrop("QuestBoardPopupBackdrop", pop, 0.98, 2)

local title = CreateLabel("QuestBoardPopupTitle", pop, "$(BOLD_FONT)|18|soft-shadow-thick", "")
title:SetAnchor(TOP, pop, TOP, 0, 10)
title:SetDimensions(250, 24)
title:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
title:SetColor(1.0, 0.86, 0.50, 1)

local closeBtn = wm:CreateControl("QuestBoardPopupClose", pop, CT_BUTTON)
closeBtn:SetDimensions(24, 24)
closeBtn:SetAnchor(TOPRIGHT, pop, TOPRIGHT, -8, 8)
closeBtn:SetFont("$(BOLD_FONT)|15|soft-shadow-thick")
closeBtn:SetText("X")
closeBtn:SetHandler("OnClicked", function() CloseModalPopup() end)

local ebBg = wm:CreateControl("QuestBoardPopupEditBg", pop, CT_BACKDROP)
ebBg:SetDimensions(260, 30)
ebBg:SetAnchor(TOP, pop, TOP, 0, 44)
ebBg:SetCenterColor(0.02, 0.02, 0.025, 0.72)
ebBg:SetEdgeColor(0.55, 0.44, 0.22, 0.90)
ebBg:SetEdgeTexture("", 1, 1, 1)
ebBg:SetMouseEnabled(true)

local eb = wm:CreateControl("QuestBoardPopupEdit", pop, CT_EDITBOX)
eb:SetDimensions(240, 22)
eb:SetAnchor(LEFT, ebBg, LEFT, 10, 1)
eb:SetFont("$(MEDIUM_FONT)|16|soft-shadow-thick")
eb:SetMaxInputChars(32)
eb:SetMouseEnabled(true)
if type(eb.SetKeyboardEnabled) == "function" then
pcall(function() eb:SetKeyboardEnabled(true) end)
end

ebBg:SetHandler("OnMouseDown", function(_, btn)
if btn == MOUSE_BUTTON_INDEX_LEFT then
pop:BringWindowToTop()
FocusPopupEditBox(eb)
end
end)

eb:SetHandler("OnMouseDown", function(self, btn)
if btn == MOUSE_BUTTON_INDEX_LEFT then
pop:BringWindowToTop()
FocusPopupEditBox(self)
end
end)

eb:SetHandler("OnMouseUp", function(self, btn, upInside)
if btn == MOUSE_BUTTON_INDEX_LEFT and upInside then
FocusPopupEditBox(self)
end
end)

eb:SetHandler("OnFocusGained", function()
ebBg:SetEdgeColor(1.0, 0.84, 0.42, 1.0)
end)

eb:SetHandler("OnFocusLost", function()
ebBg:SetEdgeColor(0.55, 0.44, 0.22, 0.90)
end)

local msgLbl = CreateLabel("QuestBoardPopupMsg", pop, "$(MEDIUM_FONT)|16|soft-shadow-thick", "")
msgLbl:SetAnchor(TOP, pop, TOP, 0, 42)
msgLbl:SetDimensions(264, 48)
msgLbl:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
msgLbl:SetColor(1.0, 1.0, 1.0, 1)

local confirmChip, cancelChip
confirmChip = CreateChip("QuestBoardPopupConfirm", pop, L.POPUP_CREATE,
"$(MEDIUM_FONT)|16|soft-shadow-thick", 124, 28, function()
if pop._onConfirm then pop._onConfirm() end
end)
confirmChip.btn:SetAnchor(BOTTOMLEFT, pop, BOTTOMLEFT, 18, -14)

cancelChip = CreateChip("QuestBoardPopupCancel", pop, L.POPUP_CANCEL,
"$(MEDIUM_FONT)|16|soft-shadow-thick", 124, 28, function()
CloseModalPopup()
end)
cancelChip.btn:SetAnchor(BOTTOMRIGHT, pop, BOTTOMRIGHT, -18, -14)

eb:SetHandler("OnEnter", function()
if pop._onConfirm then pop._onConfirm() end
end)
eb:SetHandler("OnEscape", function()
CloseModalPopup()
end)

pop._title = title
pop._ebBg = ebBg
pop._eb = eb
pop._msg = msgLbl
pop._confirm = confirmChip
pop._cancel = cancelChip
return pop
end

CloseModalPopup = function()
HideTooltipSafe()
if QuestBoard.popupWindow then
if QuestBoard.popupWindow._eb then
if type(QuestBoard.popupWindow._eb.LoseFocus) == "function" then
pcall(function() QuestBoard.popupWindow._eb:LoseFocus() end)
end
QuestBoard.popupWindow._eb:SetText("")
end
QuestBoard.popupWindow:SetHidden(true)
QuestBoard.popupWindow._onConfirm = nil
end
if QuestBoard.modalBlocker and not IsTransferOpen() then
QuestBoard.modalBlocker:SetHidden(true)
end
UpdateLayout()
end

OpenModalPopup = function(mode, tabId, onConfirmedCallback)
HideTooltipSafe()
CloseTabContextMenu()
CloseFontMenu()
CloseScopeMenu()
CloseTransferHeaderMenu()

local isBlockingModal = (mode == "reset_size" or mode == "reset_all" or mode == "reset_windows" or mode == "delete_tab")
local pop = EnsureModalPopup()
pop:ClearAnchors()
pop:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
pop:SetMovable(false)

if isBlockingModal then
local blocker = EnsureModalBlocker()
blocker:SetHidden(false)
blocker:BringWindowToTop()
UpdateLayout()
elseif QuestBoard.modalBlocker and not IsTransferOpen() then
QuestBoard.modalBlocker:SetHidden(true)
end
ApplyElevatedLayer(pop, 760, true)

if mode == "add_window" then
pop:SetDimensions(296, 130)
pop._title:SetText(L.POPUP_ADD_WIN)
pop._ebBg:SetHidden(false)
pop._eb:SetHidden(false)
pop._eb:SetText("")
pop._eb:SetDefaultText(L.POPUP_WIN_HINT)
pop._msg:SetHidden(true)
pop._confirm:SetText(L.POPUP_CREATE)
StyleChip(pop._confirm, false)
pop._onConfirm = function()
local txt = (pop._eb:GetText() or ""):match("^%s*(.-)%s*$")
if txt ~= "" then
CreateCustomTab(txt)
CloseModalPopup()
end
end
pop:SetHidden(false)
pop:BringWindowToTop()
FocusPopupEditBox(pop._eb)
elseif mode == "rename_tab" then
if IsLockedPersonalTab(tabId) then return end
local tab = FindTab(tabId)
if not tab then return end
pop:SetDimensions(296, 130)
pop._title:SetText(L.POPUP_RENAME_WIN)
pop._ebBg:SetHidden(false)
pop._eb:SetHidden(false)
pop._eb:SetText(tab.name or "")
pop._eb:SetDefaultText(L.POPUP_WIN_HINT)
pop._msg:SetHidden(true)
pop._confirm:SetText(L.SAVE_BTN)
StyleChip(pop._confirm, false)
pop._onConfirm = function()
local txt = (pop._eb:GetText() or ""):match("^%s*(.-)%s*$")
if txt ~= "" then
RenameTab(tabId, txt)
CloseModalPopup()
end
end
pop:SetHidden(false)
pop:BringWindowToTop()
FocusPopupEditBox(pop._eb)
elseif mode == "delete_tab" then
local tab, pos = FindTab(tabId)
if not tab or IsDefaultTab(tab, pos) then return end
pop:SetDimensions(296, 144)
pop._title:SetText(L.POPUP_DEL_WIN)
pop._ebBg:SetHidden(true)
pop._eb:SetHidden(true)
pop._msg:SetHidden(false)
pop._msg:SetText(string.format(L.POPUP_DEL_CONFIRM, tab.name or ""))
pop._confirm:SetText(L.POPUP_DELETE)
StyleChip(pop._confirm, false)
pop._confirm.bd:SetEdgeColor(0.78, 0.32, 0.28, 0.95)
pop._onConfirm = function()
DeleteTab(tabId)
CloseModalPopup()
end
pop:SetHidden(false)
pop:BringWindowToTop()
elseif mode == "reset_windows" or mode == "reset_size" or mode == "reset_all" then
pop:SetDimensions(296, 144)
local pTitle = (mode == "reset_windows" and L.POPUP_RESET_WIN)
or (mode == "reset_size" and L.POPUP_RESET_SIZE)
or L.POPUP_RESET_ALL
pop._title:SetText(pTitle)
pop._ebBg:SetHidden(true)
pop._eb:SetHidden(true)
pop._msg:SetHidden(false)
pop._msg:SetText(L.POPUP_SURE_MSG)
pop._confirm:SetText(L.POPUP_CONFIRM)
StyleChip(pop._confirm, false)
pop._confirm.bd:SetEdgeColor(0.78, 0.32, 0.28, 0.95)
pop._onConfirm = function()
if type(onConfirmedCallback) == "function" then
onConfirmedCallback()
end
CloseModalPopup()
end
pop:SetHidden(false)
pop:BringWindowToTop()
end
end

local TRANSFER_W, TRANSFER_H = 380, 290
local EXPORT_H = 236
local TRANSFER_ROW_H = 26
local TRANSFER_VISIBLE = 6

local function EnsureTransferModal()
if QuestBoard.transferWindow then return QuestBoard.transferWindow end

EnsureModalBlocker()
local wm = WINDOW_MANAGER
local win = wm:CreateTopLevelWindow("QuestBoardTransferWindow")
QuestBoard.transferWindow = win
win:SetDimensions(TRANSFER_W, TRANSFER_H)
win:ClearAnchors()
win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
win:SetMovable(false)
win:SetMouseEnabled(true)
win:SetClampedToScreen(true)
win:SetHidden(true)
ApplyElevatedLayer(win, 770, true)

CreateBackdrop("QuestBoardTransferBackdrop", win, 0.98, 2)

local titleLbl = CreateLabel("QuestBoardTransferTitle", win, "$(BOLD_FONT)|18|soft-shadow-thick", "")
titleLbl:SetAnchor(TOP, win, TOP, 0, 10)
titleLbl:SetDimensions(290, 24)
titleLbl:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
titleLbl:SetColor(1.0, 0.86, 0.50, 1)

local closeBtn = wm:CreateControl("QuestBoardTransferClose", win, CT_BUTTON)
closeBtn:SetDimensions(24, 24)
closeBtn:SetAnchor(TOPRIGHT, win, TOPRIGHT, -8, 8)
closeBtn:SetFont("$(BOLD_FONT)|15|soft-shadow-thick")
closeBtn:SetText("X")
closeBtn:SetHandler("OnClicked", function() CloseTransferModal() end)

local promptLbl = CreateLabel("QuestBoardTransferPrompt", win, "$(MEDIUM_FONT)|15|soft-shadow-thick", "")
promptLbl:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 40)
promptLbl:SetDimensions(TRANSFER_W - 36, 20)
promptLbl:SetColor(1.0, 1.0, 1.0, 0.95)

local menu = wm:CreateTopLevelWindow("QuestBoardTransferHeaderMenu")
QuestBoard.transferHeaderMenu = menu
menu:SetDimensions(220, 160)
menu:SetClampedToScreen(true)
menu:SetMouseEnabled(true)
menu:SetHidden(true)
ApplyElevatedLayer(menu, 820, true)
CreateBackdrop("QuestBoardTransferHeaderMenuBg", menu, 0.99, 1)

local menuOffset = 0
local menuRows = {}
local menuChoices = {}
local RenderTransferMenu

local menuScrollbar = CreateScrollbar("QuestBoardTransferHeaderScrollbar", menu, 6, TRANSFER_VISIBLE * TRANSFER_ROW_H, function(newOff)
menuOffset = newOff
RenderTransferMenu()
end)
menuScrollbar.track:SetAnchor(TOPRIGHT, menu, TOPRIGHT, -5, 5)

local dropChip

RenderTransferMenu = function()
local total = #menuChoices
local maxOff = math.max(0, total - TRANSFER_VISIBLE)
menuOffset = math.max(0, math.min(maxOff, menuOffset))

local vis = math.min(TRANSFER_VISIBLE, math.max(1, total))
local hasScroll = total > TRANSFER_VISIBLE
local menuW = 220
local rowW = hasScroll and 200 or 208
local lblW = hasScroll and 184 or 192
menu:SetDimensions(menuW, vis * TRANSFER_ROW_H + 10)
menuScrollbar:SetHeight(vis * TRANSFER_ROW_H)
menuScrollbar:Update(total, vis, menuOffset)

local selectedId = win._selectedChoice and win._selectedChoice.id

for i = 1, TRANSFER_VISIBLE do
local r = menuRows[i]
if not r then
local rBtn = wm:CreateControl(nil, menu, CT_BUTTON)
rBtn:SetDimensions(rowW, TRANSFER_ROW_H)
rBtn:SetAnchor(TOPLEFT, menu, TOPLEFT, 6, 5 + (i - 1) * TRANSFER_ROW_H)
rBtn:SetMouseEnabled(true)

local rBg = wm:CreateControl(nil, rBtn, CT_BACKDROP)
rBg:SetAnchorFill(rBtn)
rBg:SetEdgeColor(0, 0, 0, 0)
rBg:SetMouseEnabled(false)

local rLbl = CreateLabel(nil, rBtn, "$(MEDIUM_FONT)|15|soft-shadow-thick", "")
rLbl:SetAnchor(LEFT, rBtn, LEFT, 8, 0)
rLbl:SetDimensions(lblW, TRANSFER_ROW_H)
rLbl:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
rLbl:SetMouseEnabled(false)
if rLbl.SetMaxLineCount then rLbl:SetMaxLineCount(1) end
if rLbl.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then rLbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end

r = { btn = rBtn, bg = rBg, lbl = rLbl, choice = nil, hovered = false }
menuRows[i] = r

rBtn:SetHandler("OnMouseEnter", function()
r.hovered = true
if not r.choice or r.choice.id ~= (win._selectedChoice and win._selectedChoice.id) then
r.bg:SetCenterColor(0.85, 0.70, 0.35, 0.16)
end
end)
rBtn:SetHandler("OnMouseExit", function()
r.hovered = false
if r.choice and r.choice.id == (win._selectedChoice and win._selectedChoice.id) then
r.bg:SetCenterColor(0.85, 0.70, 0.35, 0.25)
else
r.bg:SetCenterColor(0, 0, 0, 0)
end
end)
rBtn:SetHandler("OnClicked", function()
if r.choice then
win._selectedChoice = r.choice
if dropChip then
dropChip:SetText(r.choice.label or "")
StyleChip(dropChip, false)
end
CloseTransferHeaderMenu()
RenderTransferMenu()
if win._onChoiceSelected then
win._onChoiceSelected(r.choice)
end
end
end)
rBtn:SetHandler("OnMouseWheel", function(self, delta)
menuOffset = menuOffset - delta
RenderTransferMenu()
end)
end

r.btn:SetDimensions(rowW, TRANSFER_ROW_H)
r.lbl:SetDimensions(lblW, TRANSFER_ROW_H)

local ch = menuChoices[i + menuOffset]
if ch then
r.choice = ch
r.btn:SetHidden(false)
r.lbl:SetText(ch.label or "")
r.lbl:SetColor(1.0, 1.0, 1.0, 1)
if ch.id == selectedId then
r.bg:SetCenterColor(0.85, 0.70, 0.35, 0.25)
elseif r.hovered then
r.bg:SetCenterColor(0.85, 0.70, 0.35, 0.16)
else
r.bg:SetCenterColor(0, 0, 0, 0)
end
else
r.choice = nil
r.btn:SetHidden(true)
end
end
end

menu:SetHandler("OnMouseWheel", function(_, delta)
menuOffset = menuOffset - delta
RenderTransferMenu()
end)

dropChip = CreateChip("QuestBoardTransferHeaderDrop", win, "",
"$(MEDIUM_FONT)|15|soft-shadow-thick", TRANSFER_W - 36, 28, function()
CloseTransferHeaderMenu()
QuestBoard.transferHeaderMenuOpen = not QuestBoard.transferHeaderMenuOpen
if QuestBoard.transferHeaderMenuOpen then
menuOffset = 0
menu:ClearAnchors()
menu:SetAnchor(TOPLEFT, dropChip.btn, BOTTOMLEFT, 0, 2)
ApplyElevatedLayer(menu, 820, true)
RenderTransferMenu()
menu:SetHidden(false)
menu:BringWindowToTop()
end
end, true)
dropChip.btn:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 62)
dropChip.lbl:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
dropChip.lbl:ClearAnchors()
dropChip.lbl:SetAnchor(LEFT, dropChip.btn, LEFT, 8, 0)
dropChip.lbl:SetDimensions(TRANSFER_W - 64, 28)

local dropArrow = CreateLabel(nil, dropChip.btn, "$(BOLD_FONT)|13|soft-shadow-thick", "v")
dropArrow:SetAnchor(RIGHT, dropChip.btn, RIGHT, -7, 0)
dropArrow:SetDimensions(14, 28)
dropArrow:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
dropArrow:SetColor(1.0, 1.0, 1.0, 1)
dropArrow:SetMouseEnabled(false)

local codeBg = wm:CreateControl("QuestBoardTransferCodeBg", win, CT_BACKDROP)
codeBg:SetDimensions(TRANSFER_W - 36, 74)
codeBg:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 98)
codeBg:SetCenterColor(0.02, 0.02, 0.025, 0.78)
codeBg:SetEdgeColor(0.55, 0.44, 0.22, 0.90)
codeBg:SetEdgeTexture("", 1, 1, 1)
codeBg:SetMouseEnabled(true)

local codeBox = wm:CreateControl("QuestBoardTransferCodeBox", codeBg, CT_EDITBOX)
codeBox:SetDimensions(TRANSFER_W - 54, 62)
codeBox:SetAnchor(TOPLEFT, codeBg, TOPLEFT, 9, 6)
codeBox:SetFont("$(MEDIUM_FONT)|14|soft-shadow-thick")
codeBox:SetMaxInputChars(4000)
codeBox:SetMouseEnabled(true)
if type(codeBox.SetMultiLine) == "function" then
pcall(function() codeBox:SetMultiLine(true) end)
end
if type(codeBox.SetKeyboardEnabled) == "function" then
pcall(function() codeBox:SetKeyboardEnabled(true) end)
end

codeBg:SetHandler("OnMouseDown", function(_, btn)
if btn == MOUSE_BUTTON_INDEX_LEFT then
CloseTransferHeaderMenu()
win:BringWindowToTop()
pcall(function() codeBox:TakeFocus() end)
end
end)
codeBox:SetHandler("OnFocusGained", function()
codeBg:SetEdgeColor(1.0, 0.84, 0.42, 1.0)
end)
codeBox:SetHandler("OnFocusLost", function()
codeBg:SetEdgeColor(0.55, 0.44, 0.22, 0.90)
end)

local statusLbl = CreateLabel("QuestBoardTransferStatus", win, "$(MEDIUM_FONT)|14|soft-shadow-thick", "")
statusLbl:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 176)
statusLbl:SetDimensions(TRANSFER_W - 36, 18)
statusLbl:SetColor(0.95, 0.82, 0.42, 1.0)

local actionLeftChip = CreateChip("QuestBoardTransferActionLeft", win, L.SELECT_ALL_BTN,
"$(MEDIUM_FONT)|14|soft-shadow-thick", 86, 26, nil, true)
actionLeftChip.btn:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 198)

local actionRightChip = CreateChip("QuestBoardTransferActionRight", win, L.COPY_BTN,
"$(MEDIUM_FONT)|14|soft-shadow-thick", 86, 26, nil, true)
actionRightChip.btn:SetAnchor(LEFT, actionLeftChip.btn, RIGHT, 8, 0)

local confirmChip = CreateChip("QuestBoardTransferConfirm", win, L.POPUP_CONFIRM,
"$(MEDIUM_FONT)|15|soft-shadow-thick", 104, 28, nil, true)
confirmChip.btn:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 18, -14)

local cancelChip = CreateChip("QuestBoardTransferCancel", win, L.POPUP_CANCEL,
"$(MEDIUM_FONT)|15|soft-shadow-thick", 104, 28, function()
CloseTransferModal()
end, true)
cancelChip.btn:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -18, -14)

win._title = titleLbl
win._prompt = promptLbl
win._drop = dropChip
win._codeBox = codeBox
win._status = statusLbl
win._leftChip = actionLeftChip
win._rightChip = actionRightChip
win._confirm = confirmChip
win._cancel = cancelChip
win._setChoices = function(list, selected, onSel)
menuChoices = list or {}
win._selectedChoice = selected
win._onChoiceSelected = onSel
dropChip:SetText(selected and selected.label or "")
StyleChip(dropChip, false)
if QuestBoard.transferHeaderMenuOpen then
RenderTransferMenu()
end
end

return win
end

CloseTransferModal = function()
HideTooltipSafe()
CloseTransferHeaderMenu()
if QuestBoard.transferWindow then
if QuestBoard.transferWindow._codeBox and type(QuestBoard.transferWindow._codeBox.LoseFocus) == "function" then
pcall(function() QuestBoard.transferWindow._codeBox:LoseFocus() end)
end
QuestBoard.transferWindow:SetHidden(true)
QuestBoard.transferWindow._onConfirm = nil
QuestBoard.transferWindow._onChoiceSelected = nil
end
if QuestBoard.modalBlocker and not (QuestBoard.popupWindow and not QuestBoard.popupWindow:IsHidden()) then
QuestBoard.modalBlocker:SetHidden(true)
end
UpdateLayout()
end

local function SelectCodeBoxSafely(codeBox)
if not codeBox then return end
pcall(function() codeBox:TakeFocus() end)
if type(codeBox.SelectAll) == "function" then
pcall(function() codeBox:SelectAll() end)
elseif type(codeBox.SetSelection) == "function" then
local len = zo_strlen(codeBox:GetText() or "")
pcall(function() codeBox:SetSelection(0, len) end)
end
end

OpenTransferModal = function(mode)
HideTooltipSafe()
CloseTabContextMenu()
CloseFontMenu()
CloseScopeMenu()
CloseTransferHeaderMenu()

local blocker = EnsureModalBlocker()
blocker:SetHidden(false)
blocker:BringWindowToTop()
UpdateLayout()

local win = EnsureTransferModal()
win:ClearAnchors()
win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
ApplyElevatedLayer(win, 770, true)

win._status:SetText("")

if mode == "export" then
win:SetDimensions(TRANSFER_W, EXPORT_H)
local choices = GetExportChoices()
local initial = choices[1]
win._title:SetText(L.EXPORT_TITLE)
win._prompt:SetText(L.WHICH_HEADER_EXPORT)
win._codeBox:SetDefaultText("")
win._codeBox:SetText(BuildExportString(initial and initial.id or "all"))

win._setChoices(choices, initial, function(ch)
win._status:SetText("")
win._codeBox:SetText(BuildExportString(ch.id))
end)

win._leftChip:SetHidden(true)

win._rightChip:SetHidden(false)
win._rightChip:SetText(L.COPY_BTN)
win._rightChip.btn:ClearAnchors()
win._rightChip.btn:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 198)
win._rightChip.btn:SetHandler("OnMouseUp", function(self, mouseButton, upInside)
if mouseButton == MOUSE_BUTTON_INDEX_LEFT and upInside and win._rightChip._enabled then
local txt = tostring(win._codeBox:GetText() or "")
QuestBoard.transferClipboard = txt
SelectCodeBoxSafely(win._codeBox)
win._status:SetColor(0.45, 0.90, 0.55, 1.0)
win._status:SetText(L.COPIED_STATUS .. " (Ctrl+C)")
end
end)
win._rightChip.btn:SetHandler("OnClicked", nil)

win._confirm:SetHidden(true)
win._cancel:SetHidden(true)

win:SetHidden(false)
win:BringWindowToTop()
elseif mode == "import" then
win:SetDimensions(TRANSFER_W, TRANSFER_H)
local choices = GetImportChoices()
local initial = choices[1]
win._title:SetText(L.IMPORT_TITLE)
win._prompt:SetText(L.WHICH_HEADER_IMPORT)
win._codeBox:SetText("")
win._codeBox:SetDefaultText(L.IMPORT_HINT)

win._setChoices(choices, initial, function()
win._status:SetText("")
end)

win._leftChip:SetHidden(true)

win._rightChip:SetHidden(false)
win._rightChip:SetText(L.PASTE_BTN)
win._rightChip.btn:ClearAnchors()
win._rightChip.btn:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 198)
win._rightChip.btn:SetHandler("OnClicked", function()
local pastedText = QuestBoard.transferClipboard or ""
if pastedText ~= "" then
win._codeBox:SetText(pastedText)
win._status:SetColor(0.45, 0.90, 0.55, 1.0)
win._status:SetText(L.PASTED_STATUS)
else
win._status:SetColor(1.0, 0.45, 0.40, 1.0)
win._status:SetText(L.IMPORT_EMPTY_ERR)
end
end)

win._confirm:SetHidden(false)
win._cancel:SetHidden(false)
win._confirm:SetText(L.POPUP_CONFIRM)
win._confirm.btn:SetHandler("OnClicked", function()
local raw = win._codeBox:GetText() or ""
if raw:match("^%s*(.-)%s*$") == "" then
win._status:SetColor(1.0, 0.45, 0.40, 1.0)
win._status:SetText(L.IMPORT_EMPTY_ERR)
return
end
local parsed, importedStyle = ParseImportString(raw)
if not parsed and not importedStyle then
win._status:SetColor(1.0, 0.45, 0.40, 1.0)
win._status:SetText(L.IMPORT_INVALID_ERR)
return
end
if ApplyImportedItems(win._selectedChoice, parsed, importedStyle) then
CloseTransferModal()
else
win._status:SetColor(1.0, 0.45, 0.40, 1.0)
win._status:SetText(L.IMPORT_INVALID_ERR)
end
end)

win:SetHidden(false)
win:BringWindowToTop()
pcall(function() win._codeBox:TakeFocus() end)
end
end

local CTX_MENU_W, CTX_MENU_H = 128, 178

local function EnsureTabContextMenu()
if QuestBoard.tabContextMenu then return QuestBoard.tabContextMenu end

local wm = WINDOW_MANAGER
local menu = wm:CreateTopLevelWindow("QuestBoardTabContextMenu")
QuestBoard.tabContextMenu = menu
menu:SetDimensions(CTX_MENU_W, CTX_MENU_H)
menu:SetClampedToScreen(true)
menu:SetMouseEnabled(true)
menu:SetHidden(true)
ApplyElevatedLayer(menu, 680, false)

CreateBackdrop("QuestBoardTabContextBackdrop", menu, 0.98, 1)

local editChip = CreateChip("QuestBoardTabCtxEdit", menu, L.CTX_EDIT,
"$(MEDIUM_FONT)|15|soft-shadow-thick", 116, 22, function()
local tid = QuestBoard.tabContextTabId
CloseTabContextMenu()
if tid then OpenModalPopup("rename_tab", tid) end
end)
editChip.btn:SetAnchor(TOP, menu, TOP, 0, 6)

local copyChip = CreateChip("QuestBoardTabCtxCopy", menu, L.CTX_COPY,
"$(MEDIUM_FONT)|15|soft-shadow-thick", 116, 22, function()
local tid = QuestBoard.tabContextTabId
CloseTabContextMenu()
if tid then CopyTabContent(tid) end
end)
copyChip.btn:SetAnchor(TOP, menu, TOP, 0, 32)

local pasteChip = CreateChip("QuestBoardTabCtxPaste", menu, L.CTX_PASTE,
"$(MEDIUM_FONT)|15|soft-shadow-thick", 116, 22, function()
local tid = QuestBoard.tabContextTabId
CloseTabContextMenu()
if tid then PasteTabContent(tid) end
end)
pasteChip.btn:SetAnchor(TOP, menu, TOP, 0, 58)

local tzChip = CreateChip("QuestBoardTabCtxTimeZone", menu, L.CTX_TIME_ZONE,
"$(MEDIUM_FONT)|15|soft-shadow-thick", 116, 22, function()
local tid = QuestBoard.tabContextTabId
CloseTabContextMenu()
if tid then
InsertRowAtTabTop(tid, {
text = FormatCurrentLocalTimeAmPm(QuestBoard.colonBlinkOn),
isTimeZone = true,
})
end
end)
tzChip.btn:SetAnchor(TOP, menu, TOP, 0, 84)

local dailyChip = CreateChip("QuestBoardTabCtxDailyReset", menu, L.CTX_DAILY_RESET,
"$(MEDIUM_FONT)|15|soft-shadow-thick", 116, 22, function()
local tid = QuestBoard.tabContextTabId
CloseTabContextMenu()
if tid then
InsertRowAtTabTop(tid, {
text = FormatDailyResetRemainingLabel(QuestBoard.colonBlinkOn),
isDailyReset = true,
})
end
end)
dailyChip.btn:SetAnchor(TOP, menu, TOP, 0, 110)

local delChip = CreateChip("QuestBoardTabCtxDelete", menu, L.CTX_DELETE,
"$(MEDIUM_FONT)|15|soft-shadow-thick", 116, 22, function()
local tid = QuestBoard.tabContextTabId
CloseTabContextMenu()
if tid then OpenModalPopup("delete_tab", tid) end
end)
delChip.btn:SetAnchor(TOP, menu, TOP, 0, 140)

menu._editChip = editChip
menu._copyChip = copyChip
menu._pasteChip = pasteChip
menu._tzChip = tzChip
menu._dailyChip = dailyChip
menu._delChip = delChip
return menu
end

OpenTabContextMenu = function(tabId)
if IsModalBlocked() then return end
local tab, pos = FindTab(tabId)
if not tab then return end
local menu = EnsureTabContextMenu()
QuestBoard.tabContextTabId = tabId

local isPersonalLocked = IsLockedPersonalTab(tabId)
if isPersonalLocked then
menu._editChip:SetEnabled(false)
menu._copyChip:SetEnabled(false)
menu._pasteChip:SetEnabled(false)
menu._tzChip:SetEnabled(false)
menu._dailyChip:SetEnabled(false)
menu._delChip:SetEnabled(false)
else
menu._editChip:SetEnabled(true)
menu._copyChip:SetEnabled(true)
local canDelete = not IsDefaultTab(tab, pos)
menu._delChip:SetEnabled(canDelete)
if canDelete then
menu._delChip.bd:SetEdgeColor(0.72, 0.32, 0.28, 0.95)
end

local canPaste = QuestBoard.copiedTabData and QuestBoard.copiedTabData.tasks and (#QuestBoard.copiedTabData.tasks > 0)
menu._pasteChip:SetEnabled(canPaste and true or false)

local scopeCat = tab.isAll and nil or tab.id
local hasTz, hasDaily = false, false
for _, t in ipairs(GetData().tasks) do
local sameCat = (scopeCat == nil and t.category == nil) or (scopeCat == t.category)
if sameCat then
if t.isTimeZone then hasTz = true end
if t.isDailyReset then hasDaily = true end
end
end
menu._tzChip:SetEnabled(not hasTz)
menu._dailyChip:SetEnabled(not hasDaily)
end

local mx, my = GetUIMousePosition()
local sw, sh = GuiRoot:GetWidth(), GuiRoot:GetHeight()
local x = math.max(4, math.min(mx + 4, sw - CTX_MENU_W - 4))
local y = math.max(4, math.min(my + 4, sh - CTX_MENU_H - 4))

menu:ClearAnchors()
menu:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
ApplyElevatedLayer(menu, 680, false)
menu:SetHidden(false)
menu:BringWindowToTop()
end

local SETTINGS_W, SETTINGS_H = 400, 844

CreateSettingsWindow = function()
if QuestBoard.settingsWindow then return end

local wm = WINDOW_MANAGER
local window = wm:CreateTopLevelWindow("QuestBoardSettingsWindow")
QuestBoard.settingsWindow = window

window:SetDimensions(SETTINGS_W, SETTINGS_H)
window:SetAnchor(CENTER, GuiRoot, CENTER, -260, 0)
window:SetMovable(true)
window:SetMouseEnabled(true)
window:SetClampedToScreen(true)
window:SetHidden(true)
ApplyElevatedLayer(window, 240, false)
window:SetHandler("OnMouseDown", function(self)
if not IsModalBlocked() then
self:BringWindowToTop()
end
end)

QuestBoard.settingsFragment = CreateSceneFragment(window, function()
return QuestBoard.settingsOpen
end)

CreateBackdrop("QuestBoardSettingsBackdrop", window, 0.96, 2)

local contentW = SETTINGS_W - 40
local refreshers = {}
local function RefreshSettingsUI()
for _, fn in ipairs(refreshers) do
if type(fn) == "function" then fn() end
end
end
QuestBoard.refreshSettingsUI = RefreshSettingsUI

local FONT_LABEL = "$(MEDIUM_FONT)|18|soft-shadow-thick"
local FONT_HINT = "$(MEDIUM_FONT)|14|soft-shadow-thick"
local FONT_SECTION = "$(BOLD_FONT)|16|soft-shadow-thick"

local function Section(text, y)
local lbl = CreateLabel(nil, window, FONT_SECTION, text)
lbl:SetAnchor(TOPLEFT, window, TOPLEFT, 20, y)
lbl:SetDimensions(240, 24)
lbl:SetColor(0.92, 0.78, 0.43, 1)
return lbl
end

local function SubNote(text, y)
local lbl = CreateLabel(nil, window, FONT_HINT, text)
lbl:SetAnchor(TOPLEFT, window, TOPLEFT, 20, y)
lbl:SetDimensions(contentW, 18)
lbl:SetColor(1.0, 1.0, 1.0, 0.85)
return lbl
end

local title = CreateLabel("QuestBoardSettingsTitle", window, "$(BOLD_FONT)|23|soft-shadow-thick", L.SETTINGS_TITLE)
title:SetAnchor(TOP, window, TOP, 0, 12)
title:SetColor(0.92, 0.78, 0.43, 1)

local closeBtn = wm:CreateControl("QuestBoardSettingsClose", window, CT_BUTTON)
closeBtn:SetDimensions(30, 28)
closeBtn:SetAnchor(TOPRIGHT, window, TOPRIGHT, -8, 8)
closeBtn:SetFont("ZoFontGame")
closeBtn:SetText("X")
closeBtn:SetHandler("OnClicked", function()
SetSettingsOpen(false)
end)

CreateDivider(window, 46, contentW)
Section(L.SEC_APPEARANCE, 54)

local alphaLabel = CreateLabel(nil, window, FONT_LABEL, L.ALPHA_LABEL)
alphaLabel:SetAnchor(TOPLEFT, window, TOPLEFT, 20, 78)
alphaLabel:SetDimensions(220, 26)
alphaLabel:SetColor(1.0, 1.0, 1.0, 1)

local alphaValLabel = CreateLabel(nil, window, "$(BOLD_FONT)|16|soft-shadow-thick", "")
alphaValLabel:SetAnchor(TOPRIGHT, window, TOPRIGHT, -20, 78)
alphaValLabel:SetDimensions(130, 26)
alphaValLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
alphaValLabel:SetColor(0.92, 0.78, 0.43, 1)

local trackW = contentW
local track = wm:CreateControl("QuestBoardAlphaTrack", window, CT_CONTROL)
track:SetDimensions(trackW, 22)
track:SetAnchor(TOPLEFT, window, TOPLEFT, 20, 106)
track:SetMouseEnabled(true)

local bar = wm:CreateControl(nil, track, CT_BACKDROP)
bar:SetDimensions(trackW, 6)
bar:SetAnchor(LEFT, track, LEFT, 0, 0)
bar:SetCenterColor(0.14, 0.14, 0.15, 1)
bar:SetEdgeColor(0, 0, 0, 0)

local fill = wm:CreateControl(nil, track, CT_BACKDROP)
fill:SetDimensions(1, 6)
fill:SetAnchor(LEFT, track, LEFT, 0, 0)
fill:SetCenterColor(0.78, 0.65, 0.32, 1)
fill:SetEdgeColor(0, 0, 0, 0)

local thumb = wm:CreateControl(nil, track, CT_BACKDROP)
thumb:SetDimensions(8, 20)
thumb:SetAnchor(LEFT, track, LEFT, 0, 0)
thumb:SetCenterColor(0.96, 0.84, 0.50, 1)
thumb:SetEdgeColor(0, 0, 0, 0)

local function UpdateAlphaVisual()
local val = QuestBoard.saved.bgAlpha
if val == nil then val = 0.94 end
fill:SetDimensions(math.max(1, trackW * val), 6)
thumb:ClearAnchors()
thumb:SetAnchor(LEFT, track, LEFT, math.max(0, math.min(trackW - 8, trackW * val - 4)), 0)
local pct = math.floor(val * 100 + 0.5)
if val < 0.15 then
alphaValLabel:SetText(string.format(L.ALPHA_HUD, pct))
else
alphaValLabel:SetText(string.format("%d%%", pct))
end
end
refreshers[#refreshers + 1] = UpdateAlphaVisual

local dragging = false
local function SetAlphaFromMouse()
if IsModalBlocked() then return end
local mx = GetUIMousePosition()
local frac = (mx - track:GetLeft()) / trackW
frac = math.max(0, math.min(1, frac))
local val = math.floor(frac * 20 + 0.5) / 20
local cur = QuestBoard.saved.bgAlpha
if cur == nil then cur = 0.94 end
if math.abs(val - cur) > 0.0001 then
QuestBoard.saved.bgAlpha = val
if val >= 0.15 then QuestBoard.saved.savedAlpha = val end
UpdateAlphaVisual()
RefreshList()
RefreshSettingsUI()
end
end

local DRAG_EVENT_NAME = ADDON_NAME .. "_AlphaDrag"
local function StopAlphaDrag()
dragging = false
track:SetHandler("OnUpdate", nil)
EVENT_MANAGER:UnregisterForEvent(DRAG_EVENT_NAME, EVENT_GLOBAL_MOUSE_UP)
end

track:SetHandler("OnMouseDown", function(self, mouseButton)
if mouseButton == MOUSE_BUTTON_INDEX_LEFT and not IsModalBlocked() then
dragging = true
EVENT_MANAGER:RegisterForEvent(DRAG_EVENT_NAME, EVENT_GLOBAL_MOUSE_UP, function(_, btn)
if btn == MOUSE_BUTTON_INDEX_LEFT then StopAlphaDrag() end
end)
track:SetHandler("OnUpdate", function()
if dragging then SetAlphaFromMouse() end
end)
SetAlphaFromMouse()
end
end)
track:SetHandler("OnMouseUp", function()
StopAlphaDrag()
end)

local hintL = CreateLabel(nil, window, FONT_HINT, L.ALPHA_HINT_L)
hintL:SetAnchor(TOPLEFT, window, TOPLEFT, 20, 130)
hintL:SetDimensions(150, 18)
hintL:SetColor(1.0, 1.0, 1.0, 0.85)

local hintR = CreateLabel(nil, window, FONT_HINT, L.ALPHA_HINT_R)
hintR:SetAnchor(TOPRIGHT, window, TOPRIGHT, -20, 130)
hintR:SetDimensions(150, 18)
hintR:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
hintR:SetColor(1.0, 1.0, 1.0, 0.85)

local hudChip = CreateChip("QuestBoardHudToggleChip", window, L.HUD_BTN,
"$(BOLD_FONT)|15|soft-shadow-thick", 90, 24, function()
ToggleHudMode()
end)
hudChip.btn:SetAnchor(TOPLEFT, window, TOPLEFT, 20, 150)
refreshers[#refreshers + 1] = function()
local isHud = QuestBoard.saved and (QuestBoard.saved.bgAlpha or 0.94) < 0.15
StyleChip(hudChip, isHud)
end

SubNote(L.HUD_NOTE, 178)

CreateDivider(window, 202, contentW)
Section(L.SEC_FONT, 210)
SubNote(L.FONT_NOTE, 232)

local fontValLabel = CreateLabel(nil, window, "$(BOLD_FONT)|16|soft-shadow-thick", "")
fontValLabel:SetAnchor(TOPRIGHT, window, TOPRIGHT, -20, 210)
fontValLabel:SetDimensions(80, 22)
fontValLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
fontValLabel:SetColor(0.92, 0.78, 0.43, 1)

local MENU_ROW_H = 26
local MENU_VISIBLE = 7

local scopeMenu = wm:CreateTopLevelWindow("QuestBoardScopeMenu")
QuestBoard.scopeMenu = scopeMenu
scopeMenu:SetDimensions(144, 150)
scopeMenu:SetClampedToScreen(true)
scopeMenu:SetMouseEnabled(true)
scopeMenu:SetHidden(true)
ApplyElevatedLayer(scopeMenu, 650, false)
CreateBackdrop("QuestBoardScopeMenuBackdrop", scopeMenu, 0.98, 1)

local scopeMenuRows = {}
local scopeMenuOffset = 0
local scopeScrollbar
local RenderScopeMenu

scopeScrollbar = CreateScrollbar("QuestBoardScopeScrollbar", scopeMenu, 6, MENU_VISIBLE * MENU_ROW_H, function(newOff)
scopeMenuOffset = newOff
RenderScopeMenu()
end)
scopeScrollbar.track:SetAnchor(TOPRIGHT, scopeMenu, TOPRIGHT, -5, 5)

RenderScopeMenu = function()
local scopes = GetAllScopeIds()
local total = #scopes
local maxOffset = math.max(0, total - MENU_VISIBLE)
scopeMenuOffset = math.max(0, math.min(maxOffset, scopeMenuOffset))

local visibleCount = math.min(MENU_VISIBLE, total)
local hasScroll = total > MENU_VISIBLE
local menuW = 144
local rowW = hasScroll and 124 or 132
local lblW = hasScroll and 108 or 116
local menuH = visibleCount * MENU_ROW_H + 10

scopeMenu:SetDimensions(menuW, menuH)
scopeScrollbar:SetHeight(visibleCount * MENU_ROW_H)
scopeScrollbar:Update(total, visibleCount, scopeMenuOffset)

local curScope = QuestBoard.fontScope or "all"
for i = 1, MENU_VISIBLE do
local row = scopeMenuRows[i]
if not row then
local rBtn = wm:CreateControl(nil, scopeMenu, CT_BUTTON)
rBtn:SetDimensions(rowW, MENU_ROW_H)
rBtn:SetAnchor(TOPLEFT, scopeMenu, TOPLEFT, 6, 5 + (i - 1) * MENU_ROW_H)
rBtn:SetMouseEnabled(true)

local rBg = wm:CreateControl(nil, rBtn, CT_BACKDROP)
rBg:SetAnchorFill(rBtn)
rBg:SetEdgeColor(0, 0, 0, 0)
rBg:SetMouseEnabled(false)

local rLbl = CreateLabel(nil, rBtn, "$(MEDIUM_FONT)|15|soft-shadow-thick", "")
rLbl:SetAnchor(LEFT, rBtn, LEFT, 8, 0)
rLbl:SetDimensions(lblW, MENU_ROW_H)
rLbl:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
rLbl:SetMouseEnabled(false)
if rLbl.SetMaxLineCount then rLbl:SetMaxLineCount(1) end
if rLbl.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then rLbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end

row = { btn = rBtn, bg = rBg, lbl = rLbl, scopeId = nil, hovered = false }
scopeMenuRows[i] = row

rBtn:SetHandler("OnMouseEnter", function()
row.hovered = true
if row.scopeId and row.scopeId ~= (QuestBoard.fontScope or "all") then
row.bg:SetCenterColor(0.85, 0.70, 0.35, 0.16)
end
row.lbl:SetColor(1.0, 1.0, 1.0, 1)
end)
rBtn:SetHandler("OnMouseExit", function()
row.hovered = false
if row.scopeId == (QuestBoard.fontScope or "all") then
row.bg:SetCenterColor(0.85, 0.70, 0.35, 0.25)
else
row.bg:SetCenterColor(0, 0, 0, 0)
end
row.lbl:SetColor(1.0, 1.0, 1.0, 1)
end)
rBtn:SetHandler("OnClicked", function()
if row.scopeId then
QuestBoard.fontScope = row.scopeId
CloseScopeMenu()
RefreshSettingsUI()
end
end)
rBtn:SetHandler("OnMouseWheel", function(self, delta)
scopeMenuOffset = scopeMenuOffset - delta
RenderScopeMenu()
end)
end

row.btn:SetDimensions(rowW, MENU_ROW_H)
row.lbl:SetDimensions(lblW, MENU_ROW_H)

local scopeId = scopes[i + scopeMenuOffset]
if scopeId then
row.scopeId = scopeId
row.btn:SetHidden(false)
row.lbl:SetText(GetScopeName(scopeId))
row.lbl:SetColor(1.0, 1.0, 1.0, 1)
if scopeId == curScope then
row.bg:SetCenterColor(0.85, 0.70, 0.35, 0.25)
elseif row.hovered then
row.bg:SetCenterColor(0.85, 0.70, 0.35, 0.16)
else
row.bg:SetCenterColor(0, 0, 0, 0)
end
else
row.scopeId = nil
row.btn:SetHidden(true)
end
end
end

scopeMenu:SetHandler("OnMouseWheel", function(self, delta)
scopeMenuOffset = scopeMenuOffset - delta
RenderScopeMenu()
end)

local fontMenu = wm:CreateTopLevelWindow("QuestBoardFontMenu")
QuestBoard.fontMenu = fontMenu
fontMenu:SetDimensions(228, 192)
fontMenu:SetClampedToScreen(true)
fontMenu:SetMouseEnabled(true)
fontMenu:SetHidden(true)
ApplyElevatedLayer(fontMenu, 650, false)
CreateBackdrop("QuestBoardFontMenuBackdrop", fontMenu, 0.98, 1)

local fontMenuRows = {}
local fontMenuOffset = 0
local fontScrollbar
local RenderFontMenu

fontScrollbar = CreateScrollbar("QuestBoardFontScrollbar", fontMenu, 6, MENU_VISIBLE * MENU_ROW_H, function(newOff)
fontMenuOffset = newOff
RenderFontMenu()
end)
fontScrollbar.track:SetAnchor(TOPRIGHT, fontMenu, TOPRIGHT, -5, 5)

RenderFontMenu = function()
local list = GetAvailableFonts()
local total = #list
local maxOffset = math.max(0, total - MENU_VISIBLE)
fontMenuOffset = math.max(0, math.min(maxOffset, fontMenuOffset))

local visibleCount = math.min(MENU_VISIBLE, total)
local hasScroll = total > MENU_VISIBLE
local menuW = 228
local rowW = hasScroll and 208 or 216
local lblW = hasScroll and 192 or 200
local menuH = visibleCount * MENU_ROW_H + 10

fontMenu:SetDimensions(menuW, menuH)
fontScrollbar:SetHeight(visibleCount * MENU_ROW_H)
fontScrollbar:Update(total, visibleCount, fontMenuOffset)

local selectedKey = GetEffectiveStyle(QuestBoard.fontScope).fontKey

for i = 1, MENU_VISIBLE do
local row = fontMenuRows[i]
if not row then
local rBtn = wm:CreateControl(nil, fontMenu, CT_BUTTON)
rBtn:SetDimensions(rowW, MENU_ROW_H)
rBtn:SetAnchor(TOPLEFT, fontMenu, TOPLEFT, 6, 5 + (i - 1) * MENU_ROW_H)
rBtn:SetMouseEnabled(true)

local rBg = wm:CreateControl(nil, rBtn, CT_BACKDROP)
rBg:SetAnchorFill(rBtn)
rBg:SetEdgeColor(0, 0, 0, 0)
rBg:SetMouseEnabled(false)

local rLbl = CreateLabel(nil, rBtn, "$(MEDIUM_FONT)|15|soft-shadow-thick", "")
rLbl:SetAnchor(LEFT, rBtn, LEFT, 8, 0)
rLbl:SetDimensions(lblW, MENU_ROW_H)
rLbl:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
rLbl:SetMouseEnabled(false)
if rLbl.SetMaxLineCount then rLbl:SetMaxLineCount(1) end
if rLbl.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then rLbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end

row = { btn = rBtn, bg = rBg, lbl = rLbl, fontKey = nil, hovered = false }
fontMenuRows[i] = row

rBtn:SetHandler("OnMouseEnter", function()
row.hovered = true
if row.fontKey ~= GetEffectiveStyle(QuestBoard.fontScope).fontKey then
row.bg:SetCenterColor(0.85, 0.70, 0.35, 0.16)
end
row.lbl:SetColor(1.0, 1.0, 1.0, 1)
end)
rBtn:SetHandler("OnMouseExit", function()
row.hovered = false
local curKey = GetEffectiveStyle(QuestBoard.fontScope).fontKey
if row.fontKey == curKey then
row.bg:SetCenterColor(0.85, 0.70, 0.35, 0.25)
else
row.bg:SetCenterColor(0, 0, 0, 0)
end
row.lbl:SetColor(1.0, 1.0, 1.0, 1)
end)
rBtn:SetHandler("OnClicked", function()
if row.fontKey then
SetScopedStyle(QuestBoard.fontScope, "fontKey", row.fontKey)
CloseFontMenu()
ApplyFonts()
RefreshList()
RefreshSettingsUI()
end
end)
rBtn:SetHandler("OnMouseWheel", function(self, delta)
fontMenuOffset = fontMenuOffset - delta
RenderFontMenu()
end)
end

row.btn:SetDimensions(rowW, MENU_ROW_H)
row.lbl:SetDimensions(lblW, MENU_ROW_H)

local entry = list[i + fontMenuOffset]
if entry then
row.fontKey = entry.key
row.btn:SetHidden(false)
row.lbl:SetFont(string.format("%s|15|soft-shadow-thick", entry.path))
row.lbl:SetText(entry.key)
row.lbl:SetColor(1.0, 1.0, 1.0, 1)
if entry.key == selectedKey then
row.bg:SetCenterColor(0.85, 0.70, 0.35, 0.25)
elseif row.hovered then
row.bg:SetCenterColor(0.85, 0.70, 0.35, 0.16)
else
row.bg:SetCenterColor(0, 0, 0, 0)
end
else
row.fontKey = nil
row.btn:SetHidden(true)
end
end
end

fontMenu:SetHandler("OnMouseWheel", function(self, delta)
fontMenuOffset = fontMenuOffset - delta
RenderFontMenu()
end)

local fontDropChip
fontDropChip = CreateChip("QuestBoardFontDropdownBtn", window, "Univers 57",
"$(MEDIUM_FONT)|15|soft-shadow-thick", 182, 28, function()
if IsModalBlocked() then return end
CloseScopeMenu()
QuestBoard.fontMenuOpen = not QuestBoard.fontMenuOpen
if QuestBoard.fontMenuOpen then
fontMenu:ClearAnchors()
fontMenu:SetAnchor(TOPLEFT, fontDropChip.btn, BOTTOMLEFT, 0, 2)
ApplyElevatedLayer(fontMenu, 650, false)
RenderFontMenu()
fontMenu:SetHidden(false)
fontMenu:BringWindowToTop()
else
CloseFontMenu()
end
end, true)
fontDropChip.btn:SetAnchor(TOPLEFT, window, TOPLEFT, 20, 254)
fontDropChip.lbl:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
fontDropChip.lbl:ClearAnchors()
fontDropChip.lbl:SetAnchor(LEFT, fontDropChip.btn, LEFT, 8, 0)
fontDropChip.lbl:SetDimensions(150, 28)

local fontDropArrow = CreateLabel(nil, fontDropChip.btn, "$(BOLD_FONT)|13|soft-shadow-thick", "v")
fontDropArrow:SetAnchor(RIGHT, fontDropChip.btn, RIGHT, -7, 0)
fontDropArrow:SetDimensions(14, 28)
fontDropArrow:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
fontDropArrow:SetColor(1.0, 1.0, 1.0, 1)
fontDropArrow:SetMouseEnabled(false)

local scopeDropChip
scopeDropChip = CreateChip("QuestBoardScopeDropdownBtn", window, L.FILTER_ALL,
"$(MEDIUM_FONT)|15|soft-shadow-thick", 96, 28, function()
if IsModalBlocked() then return end
CloseFontMenu()
QuestBoard.scopeMenuOpen = not QuestBoard.scopeMenuOpen
if QuestBoard.scopeMenuOpen then
scopeMenu:ClearAnchors()
scopeMenu:SetAnchor(TOPLEFT, scopeDropChip.btn, BOTTOMLEFT, 0, 2)
ApplyElevatedLayer(scopeMenu, 650, false)
RenderScopeMenu()
scopeMenu:SetHidden(false)
scopeMenu:BringWindowToTop()
else
CloseScopeMenu()
end
end, true)
scopeDropChip.btn:SetAnchor(TOPLEFT, window, TOPLEFT, 208, 254)
scopeDropChip.lbl:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
scopeDropChip.lbl:ClearAnchors()
scopeDropChip.lbl:SetAnchor(LEFT, scopeDropChip.btn, LEFT, 8, 0)
scopeDropChip.lbl:SetDimensions(68, 28)

local scopeDropArrow = CreateLabel(nil, scopeDropChip.btn, "$(BOLD_FONT)|12|soft-shadow-thick", "v")
scopeDropArrow:SetAnchor(RIGHT, scopeDropChip.btn, RIGHT, -6, 0)
scopeDropArrow:SetDimensions(14, 28)
scopeDropArrow:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
scopeDropArrow:SetColor(1.0, 1.0, 1.0, 1)
scopeDropArrow:SetMouseEnabled(false)

local boldChip = CreateChip(nil, window, L.FONT_BOLD, "$(BOLD_FONT)|16|soft-shadow-thick", 70, 28, function()
if IsModalBlocked() then return end
local cur = GetEffectiveStyle(QuestBoard.fontScope).fontBold
SetScopedStyle(QuestBoard.fontScope, "fontBold", not cur)
ApplyFonts()
RefreshList()
RefreshSettingsUI()
end)
boldChip.btn:SetAnchor(TOPLEFT, window, TOPLEFT, 310, 254)

refreshers[#refreshers + 1] = function()
local curScope = QuestBoard.fontScope or "all"
if curScope ~= "all" and not FindTab(curScope) then
curScope = "all"
QuestBoard.fontScope = "all"
end
scopeDropChip:SetText(GetScopeName(curScope))
StyleChip(scopeDropChip, QuestBoard.scopeMenuOpen)

local st = GetEffectiveStyle(curScope)
local entry = FindFontEntry(st.fontKey)
fontDropChip:SetText(entry and entry.key or "Univers 57")
StyleChip(fontDropChip, QuestBoard.fontMenuOpen)
StyleChip(boldChip, st.fontBold)
end

local fontTrack = wm:CreateControl("QuestBoardFontTrack", window, CT_CONTROL)
fontTrack:SetDimensions(trackW, 22)
fontTrack:SetAnchor(TOPLEFT, window, TOPLEFT, 20, 290)
fontTrack:SetMouseEnabled(true)

local fontBar = wm:CreateControl(nil, fontTrack, CT_BACKDROP)
fontBar:SetDimensions(trackW, 6)
fontBar:SetAnchor(LEFT, fontTrack, LEFT, 0, 0)
fontBar:SetCenterColor(0.14, 0.14, 0.15, 1)
fontBar:SetEdgeColor(0, 0, 0, 0)

local fontFill = wm:CreateControl(nil, fontTrack, CT_BACKDROP)
fontFill:SetDimensions(1, 6)
fontFill:SetAnchor(LEFT, fontTrack, LEFT, 0, 0)
fontFill:SetCenterColor(0.78, 0.65, 0.32, 1)
fontFill:SetEdgeColor(0, 0, 0, 0)

local fontThumb = wm:CreateControl(nil, fontTrack, CT_BACKDROP)
fontThumb:SetDimensions(8, 20)
fontThumb:SetAnchor(LEFT, fontTrack, LEFT, 0, 0)
fontThumb:SetCenterColor(0.96, 0.84, 0.50, 1)
fontThumb:SetEdgeColor(0, 0, 0, 0)

local FONT_MIN, FONT_MAX = 2, 72
local function UpdateFontVisual()
local val = GetEffectiveStyle(QuestBoard.fontScope).fontSize
local frac = (val - FONT_MIN) / (FONT_MAX - FONT_MIN)
fontFill:SetDimensions(math.max(1, trackW * frac), 6)
fontThumb:ClearAnchors()
fontThumb:SetAnchor(LEFT, fontTrack, LEFT, math.max(0, math.min(trackW - 8, trackW * frac - 4)), 0)
fontValLabel:SetText(string.format("%d px", val))
end
refreshers[#refreshers + 1] = UpdateFontVisual

local fontDragging = false
local function SetFontFromMouse(forceApply)
if IsModalBlocked() then return end
local mx = GetUIMousePosition()
local frac = (mx - fontTrack:GetLeft()) / trackW
frac = math.max(0, math.min(1, frac))
local val = math.floor(FONT_MIN + frac * (FONT_MAX - FONT_MIN) + 0.5)
local cur = GetEffectiveStyle(QuestBoard.fontScope).fontSize
if forceApply or val ~= cur then
SetScopedStyle(QuestBoard.fontScope, "fontSize", val)
UpdateFontVisual()
ApplyFonts()
RefreshList()
end
end

local FONT_DRAG_EVENT = ADDON_NAME .. "_FontSizeDrag"
local function StopFontDrag()
fontDragging = false
fontTrack:SetHandler("OnUpdate", nil)
EVENT_MANAGER:UnregisterForEvent(FONT_DRAG_EVENT, EVENT_GLOBAL_MOUSE_UP)
end

fontTrack:SetHandler("OnMouseDown", function(self, mouseButton)
if mouseButton == MOUSE_BUTTON_INDEX_LEFT and not IsModalBlocked() then
fontDragging = true
EVENT_MANAGER:RegisterForEvent(FONT_DRAG_EVENT, EVENT_GLOBAL_MOUSE_UP, function(_, btn)
if btn == MOUSE_BUTTON_INDEX_LEFT then StopFontDrag() end
end)
fontTrack:SetHandler("OnUpdate", function()
if fontDragging then SetFontFromMouse(false) end
end)
SetFontFromMouse(true)
end
end)
fontTrack:SetHandler("OnMouseUp", function()
StopFontDrag()
end)

local fontHintL = CreateLabel(nil, window, FONT_HINT, "2 px")
fontHintL:SetAnchor(TOPLEFT, window, TOPLEFT, 20, 312)
fontHintL:SetDimensions(80, 18)
fontHintL:SetColor(1.0, 1.0, 1.0, 0.85)

local fontHintR = CreateLabel(nil, window, FONT_HINT, "72 px")
fontHintR:SetAnchor(TOPRIGHT, window, TOPRIGHT, -20, 312)
fontHintR:SetDimensions(80, 18)
fontHintR:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
fontHintR:SetColor(1.0, 1.0, 1.0, 0.85)

CreateDivider(window, 338, contentW)
Section(L.SEC_SPACING, 346)

local spacingValLabel = CreateLabel(nil, window, FONT_HINT, "")
spacingValLabel:SetAnchor(TOPRIGHT, window, TOPRIGHT, -20, 346)
spacingValLabel:SetDimensions(80, 22)
spacingValLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
spacingValLabel:SetColor(1.0, 1.0, 1.0, 0.85)

local spacingTrack = wm:CreateControl("QuestBoardSpacingTrack", window, CT_CONTROL)
spacingTrack:SetDimensions(trackW, 22)
spacingTrack:SetAnchor(TOPLEFT, window, TOPLEFT, 20, 372)
spacingTrack:SetMouseEnabled(true)

local spacingBar = wm:CreateControl(nil, spacingTrack, CT_BACKDROP)
spacingBar:SetDimensions(trackW, 6)
spacingBar:SetAnchor(LEFT, spacingTrack, LEFT, 0, 0)
spacingBar:SetCenterColor(0.14, 0.14, 0.15, 1)
spacingBar:SetEdgeColor(0, 0, 0, 0)

local spacingFill = wm:CreateControl(nil, spacingTrack, CT_BACKDROP)
spacingFill:SetDimensions(1, 6)
spacingFill:SetAnchor(LEFT, spacingTrack, LEFT, 0, 0)
spacingFill:SetCenterColor(0.78, 0.65, 0.32, 1)
spacingFill:SetEdgeColor(0, 0, 0, 0)

local spacingThumb = wm:CreateControl(nil, spacingTrack, CT_BACKDROP)
spacingThumb:SetDimensions(8, 20)
spacingThumb:SetAnchor(LEFT, spacingTrack, LEFT, 0, 0)
spacingThumb:SetCenterColor(0.96, 0.84, 0.50, 1)
spacingThumb:SetEdgeColor(0, 0, 0, 0)

local SPACING_MIN, SPACING_MAX = 0, 15
local function UpdateSpacingVisual()
local val = GetEffectiveStyle(QuestBoard.fontScope).rowSpacing
local frac = (val - SPACING_MIN) / (SPACING_MAX - SPACING_MIN)
spacingFill:SetDimensions(math.max(1, trackW * frac), 6)
spacingThumb:ClearAnchors()
spacingThumb:SetAnchor(LEFT, spacingTrack, LEFT, math.max(0, math.min(trackW - 8, trackW * frac - 4)), 0)
spacingValLabel:SetText(string.format("%d px", val))
end
refreshers[#refreshers + 1] = UpdateSpacingVisual

local spacingDragging = false
local function SetSpacingFromMouse(forceApply)
if IsModalBlocked() then return end
local mx = GetUIMousePosition()
local frac = (mx - spacingTrack:GetLeft()) / trackW
frac = math.max(0, math.min(1, frac))
local val = math.floor(SPACING_MIN + frac * (SPACING_MAX - SPACING_MIN) + 0.5)
local cur = GetEffectiveStyle(QuestBoard.fontScope).rowSpacing
if forceApply or val ~= cur then
SetScopedStyle(QuestBoard.fontScope, "rowSpacing", val)
UpdateSpacingVisual()
RefreshList()
end
end

local SPACING_DRAG_EVENT = ADDON_NAME .. "_SpacingDrag"
local function StopSpacingDrag()
spacingDragging = false
spacingTrack:SetHandler("OnUpdate", nil)
EVENT_MANAGER:UnregisterForEvent(SPACING_DRAG_EVENT, EVENT_GLOBAL_MOUSE_UP)
end

spacingTrack:SetHandler("OnMouseDown", function(self, mouseButton)
if mouseButton == MOUSE_BUTTON_INDEX_LEFT and not IsModalBlocked() then
spacingDragging = true
EVENT_MANAGER:RegisterForEvent(SPACING_DRAG_EVENT, EVENT_GLOBAL_MOUSE_UP, function(_, btn)
if btn == MOUSE_BUTTON_INDEX_LEFT then StopSpacingDrag() end
end)
spacingTrack:SetHandler("OnUpdate", function()
if spacingDragging then SetSpacingFromMouse(false) end
end)
SetSpacingFromMouse(true)
end
end)
spacingTrack:SetHandler("OnMouseUp", function()
StopSpacingDrag()
end)

local spacingHintL = CreateLabel(nil, window, FONT_HINT, "0 px")
spacingHintL:SetAnchor(TOPLEFT, window, TOPLEFT, 20, 394)
spacingHintL:SetDimensions(80, 18)
spacingHintL:SetColor(1.0, 1.0, 1.0, 0.85)

local spacingHintR = CreateLabel(nil, window, FONT_HINT, "15 px")
spacingHintR:SetAnchor(TOPRIGHT, window, TOPRIGHT, -20, 394)
spacingHintR:SetDimensions(80, 18)
spacingHintR:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
spacingHintR:SetColor(1.0, 1.0, 1.0, 0.85)

CreateDivider(window, 420, contentW)
Section(L.SEC_SIZE, 428)

local resetSize = CreateChip("QuestBoardResetSizeChip", window, L.SIZE_RESET,
"$(MEDIUM_FONT)|15|soft-shadow-thick", 96, 24, function()
if IsModalBlocked() then return end
OpenModalPopup("reset_size", nil, function()
QuestBoard.saved.windowWidth = MIN_WINDOW_WIDTH
QuestBoard.saved.windowHeight = MIN_WINDOW_HEIGHT
RefreshList()
RefreshSettingsUI()
end)
end, true)
resetSize.btn:SetAnchor(TOPRIGHT, window, TOPRIGHT, -20, 428)

SubNote(L.SIZE_NOTE, 454)

local function CreateSizeSliderRow(y, labelText, minBound, maxBound, getter, setter)
local lbl = CreateLabel(nil, window, FONT_LABEL, labelText)
lbl:SetAnchor(TOPLEFT, window, TOPLEFT, 20, y)
lbl:SetDimensions(74, 22)
lbl:SetColor(1.0, 1.0, 1.0, 1)

local valLbl = CreateLabel(nil, window, "$(BOLD_FONT)|15|soft-shadow-thick", "")
valLbl:SetAnchor(TOPRIGHT, window, TOPRIGHT, -20, y)
valLbl:SetDimensions(56, 22)
valLbl:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
valLbl:SetColor(0.92, 0.78, 0.43, 1)

local sTrackW = contentW - 138
local sTrack = wm:CreateControl(nil, window, CT_CONTROL)
sTrack:SetDimensions(sTrackW, 22)
sTrack:SetAnchor(LEFT, lbl, RIGHT, 4, 0)
sTrack:SetMouseEnabled(true)

local sBar = wm:CreateControl(nil, sTrack, CT_BACKDROP)
sBar:SetDimensions(sTrackW, 6)
sBar:SetAnchor(LEFT, sTrack, LEFT, 0, 0)
sBar:SetCenterColor(0.14, 0.14, 0.15, 1)
sBar:SetEdgeColor(0, 0, 0, 0)

local sFill = wm:CreateControl(nil, sTrack, CT_BACKDROP)
sFill:SetDimensions(1, 6)
sFill:SetAnchor(LEFT, sTrack, LEFT, 0, 0)
sFill:SetCenterColor(0.78, 0.65, 0.32, 1)
sFill:SetEdgeColor(0, 0, 0, 0)

local sThumb = wm:CreateControl(nil, sTrack, CT_BACKDROP)
sThumb:SetDimensions(8, 20)
sThumb:SetAnchor(LEFT, sTrack, LEFT, 0, 0)
sThumb:SetCenterColor(0.96, 0.84, 0.50, 1)
sThumb:SetEdgeColor(0, 0, 0, 0)

local function SyncVisual()
local cur = math.max(minBound, math.min(maxBound, getter()))
local frac = (cur - minBound) / math.max(1, (maxBound - minBound))
sFill:SetDimensions(math.max(1, sTrackW * frac), 6)
sThumb:ClearAnchors()
sThumb:SetAnchor(LEFT, sTrack, LEFT, math.max(0, math.min(sTrackW - 8, sTrackW * frac - 4)), 0)
valLbl:SetText(tostring(cur))
end
refreshers[#refreshers + 1] = SyncVisual

local sDragging = false
local function ApplyFromMouse(force)
if IsModalBlocked() then return end
local mx = GetUIMousePosition()
local frac = math.max(0, math.min(1, (mx - sTrack:GetLeft()) / sTrackW))
local val = math.floor(minBound + frac * (maxBound - minBound) + 0.5)
if force or val ~= getter() then
setter(val)
SyncVisual()
RefreshList()
RefreshSettingsUI()
end
end

local EV = ADDON_NAME .. "SizeDrag" .. labelText
local function StopDrag()
sDragging = false
sTrack:SetHandler("OnUpdate", nil)
EVENT_MANAGER:UnregisterForEvent(EV, EVENT_GLOBAL_MOUSE_UP)
end

sTrack:SetHandler("OnMouseDown", function(self, btn)
if btn == MOUSE_BUTTON_INDEX_LEFT and not IsModalBlocked() then
sDragging = true
EVENT_MANAGER:RegisterForEvent(EV, EVENT_GLOBAL_MOUSE_UP, function(_, mBtn)
if mBtn == MOUSE_BUTTON_INDEX_LEFT then StopDrag() end
end)
sTrack:SetHandler("OnUpdate", function()
if sDragging then ApplyFromMouse(false) end
end)
ApplyFromMouse(true)
end
end)
sTrack:SetHandler("OnMouseUp", StopDrag)
end

CreateSizeSliderRow(476, L.SIZE_WIDTH, MIN_WINDOW_WIDTH, MAX_WINDOW_SIZE,
function() return QuestBoard.saved.windowWidth or 460 end,
function(v) QuestBoard.saved.windowWidth = v end)

CreateSizeSliderRow(504, L.SIZE_HEIGHT, MIN_WINDOW_HEIGHT, MAX_WINDOW_SIZE,
function() return QuestBoard.saved.windowHeight or 510 end,
function(v) QuestBoard.saved.windowHeight = v end)

CreateDivider(window, 534, contentW)
Section(L.SEC_BEHAVIOR, 542)

local function ToggleRow(y, labelText, getter, setter, extraTextGetter, extraOffsetX, subNoteText)
local row = wm:CreateControl(nil, window, CT_CONTROL)
row:SetDimensions(contentW, 28)
row:SetAnchor(TOPLEFT, window, TOPLEFT, 20, y)
row:SetMouseEnabled(false)

local toggleBtn = wm:CreateControl(nil, row, CT_BUTTON)
toggleBtn:SetDimensions(58, 22)
toggleBtn:SetAnchor(RIGHT, row, RIGHT, 0, 0)
toggleBtn:SetText("")
toggleBtn:SetMouseEnabled(true)

local pillBg = wm:CreateControl(nil, toggleBtn, CT_BACKDROP)
pillBg:SetAnchorFill(toggleBtn)
pillBg:SetEdgeTexture("", 1, 1, 1)
pillBg:SetMouseEnabled(false)

local pill = CreateLabel(nil, toggleBtn, "$(BOLD_FONT)|15|soft-shadow-thick", "")
pill:SetDimensions(58, 22)
pill:SetAnchor(CENTER, toggleBtn, CENTER, 0, 0)
pill:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
pill:SetMouseEnabled(false)

local extraLbl = CreateLabel(nil, row, "$(MEDIUM_FONT)|14|soft-shadow-thick", "")
extraLbl:SetDimensions(82, 28)
extraLbl:SetAnchor(RIGHT, toggleBtn, LEFT, -8 + (extraOffsetX or 0), 0)
extraLbl:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
extraLbl:SetColor(0.95, 0.82, 0.42, 1.0)
extraLbl:SetHidden(true)
extraLbl:SetMouseEnabled(false)

local lbl = CreateLabel(nil, row, FONT_LABEL, labelText)
lbl:SetAnchor(LEFT, row, LEFT, 0, 0)
lbl:SetAnchor(RIGHT, extraLbl, LEFT, -8, 0)
lbl:SetDimensions(180, 28)
lbl:SetColor(1.0, 1.0, 1.0, 1)
lbl:SetMouseEnabled(false)
if lbl.SetMaxLineCount then lbl:SetMaxLineCount(1) end
if lbl.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then lbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end

if subNoteText then
local noteLbl = CreateLabel(nil, window, FONT_HINT, subNoteText)
noteLbl:SetAnchor(TOPLEFT, window, TOPLEFT, 20, y + 26)
noteLbl:SetDimensions(contentW, 18)
noteLbl:SetColor(1.0, 1.0, 1.0, 0.85)
noteLbl:SetMouseEnabled(false)
end

local isHovered = false
local isPressed = false

local function Update()
local isOn = getter() and true or false
if extraTextGetter then
local txt = extraTextGetter(isOn)
if txt and txt ~= "" then
extraLbl:SetText(txt)
extraLbl:SetHidden(false)
else
extraLbl:SetHidden(true)
end
else
extraLbl:SetHidden(true)
end

local yOff = (isPressed and not isOn) and 1 or 0
pill:ClearAnchors()
pill:SetAnchor(CENTER, toggleBtn, CENTER, 0, yOff)

if isOn then
pill:SetText(L.STATE_ON)
pill:SetColor(1.0, 1.0, 1.0, 1)
pillBg:SetCenterColor(0.85, 0.70, 0.35, 0.16)
pillBg:SetEdgeColor(0.88, 0.72, 0.36, 1)
elseif isPressed then
pill:SetText(L.STATE_OFF)
pill:SetColor(1.0, 1.0, 1.0, 1)
pillBg:SetCenterColor(0.95, 0.78, 0.35, 0.42)
pillBg:SetEdgeColor(1.0, 0.90, 0.50, 1.0)
elseif isHovered then
pill:SetText(L.STATE_OFF)
pill:SetColor(1.0, 1.0, 1.0, 1)
pillBg:SetCenterColor(0.90, 0.74, 0.36, 0.22)
pillBg:SetEdgeColor(1.0, 0.86, 0.45, 1.0)
else
pill:SetText(L.STATE_OFF)
pill:SetColor(1.0, 1.0, 1.0, 0.8)
pillBg:SetCenterColor(0.18, 0.18, 0.19, 0.9)
pillBg:SetEdgeColor(0.35, 0.32, 0.28, 0.75)
end
end
refreshers[#refreshers + 1] = Update

toggleBtn:SetHandler("OnMouseEnter", function()
isHovered = true
Update()
end)

toggleBtn:SetHandler("OnMouseExit", function()
isHovered = false
isPressed = false
Update()
end)

toggleBtn:SetHandler("OnMouseDown", function(_, mouseButton)
if mouseButton == MOUSE_BUTTON_INDEX_LEFT and not IsModalBlocked() then
isPressed = true
Update()
end
end)

toggleBtn:SetHandler("OnMouseUp", function(_, mouseButton)
if mouseButton == MOUSE_BUTTON_INDEX_LEFT then
isPressed = false
isHovered = IsMouseInsideControl(toggleBtn)
Update()
end
end)

toggleBtn:SetHandler("OnClicked", function()
if IsModalBlocked() then return end
setter(not getter())
isHovered = IsMouseInsideControl(toggleBtn)
isPressed = false
Update()
end)
end

ToggleRow(568, L.OPT_LOCK,
function() return QuestBoard.saved.locked or false end,
function(v)
QuestBoard.saved.locked = v
UpdateLayout()
end,
nil, 0, nil)

ToggleRow(600, L.OPT_DAILY_RESET,
function() return QuestBoard.saved.autoResetDaily or false end,
function(v)
QuestBoard.saved.autoResetDaily = v
if v then
GetData().lastResetDay = GetResetDayIndex()
end
end,
function()
return FormatDailyResetCompact()
end,
0, L.DAILY_RESET_NOTE)

ToggleRow(646, L.OPT_PER_CHARACTER,
function() return QuestBoard.saved.perCharacter or false end,
function(v)
CancelEdit()
CloseTabContextMenu()
CloseModalPopup()
QuestBoard.lastDeleted = nil
QuestBoard.saved.perCharacter = v
QuestBoard.page = 1
CheckDailyReset()
RefreshList()
RefreshSettingsUI()
end,
nil, 0, nil)

ToggleRow(678, L.OPT_HIDE_IN_COMBAT,
function() return QuestBoard.saved.hideInCombat or false end,
function(v)
QuestBoard.saved.hideInCombat = v
ApplyVisibility()
end,
nil, 0, nil)

CreateDivider(window, 714, contentW)

local halfW = math.floor((contentW - 10) / 2)
local exportChip = CreateChip("QuestBoardExportChip", window, L.EXPORT_BTN,
"$(MEDIUM_FONT)|15|soft-shadow-thick", halfW, 28, function()
if IsModalBlocked() then return end
OpenTransferModal("export")
end, true)
exportChip.btn:SetAnchor(TOPLEFT, window, TOPLEFT, 20, 724)

local importChip = CreateChip("QuestBoardImportChip", window, L.IMPORT_BTN,
"$(MEDIUM_FONT)|15|soft-shadow-thick", halfW, 28, function()
if IsModalBlocked() then return end
OpenTransferModal("import")
end, true)
importChip.btn:SetAnchor(TOPRIGHT, window, TOPRIGHT, -20, 724)

CreateDivider(window, 764, contentW)

local resetAll
resetAll = CreateChip(nil, window, L.RESET_ALL, "$(MEDIUM_FONT)|15|soft-shadow-thick", contentW, 28, function()
if IsModalBlocked() then return end
OpenModalPopup("reset_all", nil, function()
local s = QuestBoard.saved
s.bgAlpha = 0.94
s.savedAlpha = 0.94
s.fontKey = "Univers 57"
s.fontSize = DEFAULT_FONT_SIZE
s.fontBold = false
s.fontName = DEFAULT_FONT
s.windowWidth = 460
s.windowHeight = 510
s.rowSpacing = DEFAULT_SPACING
s.categoryStyles = {}
s.locked = false
s.autoResetDaily = false
s.collapsed = false
s.hideDone = false
s.hideInCombat = false
QuestBoard.fontScope = "all"

CloseFontMenu()
CloseScopeMenu()
ApplyFonts()
ApplyVisibility()
RefreshList()
RefreshSettingsUI()
end)
end)
resetAll.btn:SetAnchor(TOPLEFT, window, TOPLEFT, 20, 776)
resetAll.bd:SetEdgeColor(0.75, 0.35, 0.30, 0.9)

RefreshSettingsUI()
end

local function EnsureDragGhost()
if QuestBoard.dragGhost then return QuestBoard.dragGhost end
local wm = WINDOW_MANAGER
local ghost = wm:CreateTopLevelWindow("QuestBoardDragTabGhost")
QuestBoard.dragGhost = ghost
ghost:SetDimensions(84, 24)
ghost:SetHidden(true)
ghost:SetMouseEnabled(false)
ApplyElevatedLayer(ghost, 900, true)

local bd = wm:CreateControl(nil, ghost, CT_BACKDROP)
bd:SetAnchorFill(ghost)
bd:SetCenterColor(0.85, 0.70, 0.35, 0.35)
bd:SetEdgeColor(1.0, 0.88, 0.45, 1.0)
bd:SetEdgeTexture("", 1, 1, 1)

local lbl = CreateLabel(nil, ghost, "$(MEDIUM_FONT)|15|soft-shadow-thick", "")
lbl:SetAnchor(CENTER, ghost, CENTER, 0, 0)
lbl:SetDimensions(78, 24)
lbl:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
lbl:SetColor(1.0, 1.0, 1.0, 1)
if lbl.SetMaxLineCount then lbl:SetMaxLineCount(1) end
if lbl.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then lbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end

ghost._lbl = lbl
return ghost
end

local function EnsureRowDragGhost()
if QuestBoard.rowDragGhost then return QuestBoard.rowDragGhost end
local wm = WINDOW_MANAGER
local ghost = wm:CreateTopLevelWindow("QuestBoardDragRowGhost")
QuestBoard.rowDragGhost = ghost
ghost:SetDimensions(260, 28)
ghost:SetHidden(true)
ghost:SetMouseEnabled(false)
ghost:SetClampedToScreen(true)
ApplyElevatedLayer(ghost, 910, true)

local bd = wm:CreateControl(nil, ghost, CT_BACKDROP)
bd:SetAnchorFill(ghost)
bd:SetCenterColor(0.14, 0.12, 0.08, 0.92)
bd:SetEdgeColor(1.0, 0.86, 0.45, 1.0)
bd:SetEdgeTexture("", 1, 1, 1)

local lbl = CreateLabel(nil, ghost, DEFAULT_FONT, "")
lbl:SetAnchor(LEFT, ghost, LEFT, 10, 0)
lbl:SetDimensions(240, 24)
lbl:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
lbl:SetColor(1.0, 1.0, 1.0, 1)
if lbl.SetMaxLineCount then lbl:SetMaxLineCount(1) end
if lbl.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then lbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end

ghost._lbl = lbl
return ghost
end

local function EnsureRowDropIndicator()
if QuestBoard.rowDropIndicator then return QuestBoard.rowDropIndicator end
if not QuestBoard.window then return nil end
local ind = WINDOW_MANAGER:CreateControl("QuestBoardRowDropIndicator", QuestBoard.window, CT_BACKDROP)
ind:SetDimensions(100, 2)
ind:SetCenterColor(0.95, 0.80, 0.35, 0.68)
ind:SetEdgeColor(0, 0, 0, 0)
ind:SetDrawLayer(DL_OVERLAY)
ind:SetDrawLevel(120)
ind:SetMouseEnabled(false)
ind:SetHidden(true)
QuestBoard.rowDropIndicator = ind
return ind
end

local function UpdateRowDropIndicator(targetTaskIdx, sourceTaskIdx)
local ind = EnsureRowDropIndicator()
if not ind then return end

if not targetTaskIdx or targetTaskIdx == sourceTaskIdx then
ind:SetHidden(true)
return
end

for rIdx = 1, PAGE_SIZE do
if QuestBoard.pageTasks[rIdx] == targetTaskIdx then
local r = QuestBoard.rows[rIdx]
if r and not r.isEmpty and r.label and not r.button:IsHidden() then
local textW = r.label:GetTextWidth()
if not textW or textW < 24 then
textW = r.textW or 100
end
local maxW = r.label:GetWidth() or textW
local lineW = math.max(24, math.min(maxW, textW))
ind:ClearAnchors()
ind:SetAnchor(BOTTOMLEFT, r.label, BOTTOMLEFT, 0, 2)
ind:SetDimensions(lineW, 2)
ind:SetHidden(false)
return
end
end
end

ind:SetHidden(true)
end

local function CreateMainWindow()
if QuestBoard.window then return end

local wm = WINDOW_MANAGER
local window = wm:CreateTopLevelWindow("QuestBoardMainWindow")
QuestBoard.window = window
QuestBoard.chromeControls = {}

if QuestBoard.saved.windowX and QuestBoard.saved.windowY then
window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, QuestBoard.saved.windowX, QuestBoard.saved.windowY)
else
window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
end

window:SetMovable(true)
window:SetMouseEnabled(true)
window:SetClampedToScreen(true)
window:SetHidden(true)
window:SetDrawTier(DT_MEDIUM)
window:SetDrawLayer(DL_CONTROLS)
window:SetDrawLevel(50)
window:SetTopmost(false)

window:SetHandler("OnMouseDown", function(self)
if IsModalBlocked() then return end
if (QuestBoard.saved.bgAlpha or 0.94) >= 0.15 then
self:BringWindowToTop()
end
end)

window:SetHandler("OnHide", function()
HideTooltipSafe()
if QuestBoard.rowDragGhost then
QuestBoard.rowDragGhost:SetHidden(true)
end
if QuestBoard.rowDropIndicator then
QuestBoard.rowDropIndicator:SetHidden(true)
end
end)

window:SetHandler("OnMoveStop", function(self)
if IsModalBlocked() then return end
local x, y = self:GetLeft(), self:GetTop()
if (QuestBoard.saved.bgAlpha or 0.94) < 0.15 then
local filter = GetFilter()
QuestBoard.saved.hudPositions = QuestBoard.saved.hudPositions or {}
QuestBoard.saved.hudPositions[filter] = { x = x, y = y }
else
QuestBoard.saved.windowX = x
QuestBoard.saved.windowY = y
end
UpdateLayout()
end)

window:SetHandler("OnResizeStart", function(self)
if IsModalBlocked() then return end
if QuestBoard.saved and not QuestBoard.saved.collapsed and (QuestBoard.saved.bgAlpha or 0.94) >= 0.15 then
QuestBoard.isResizing = true
self:SetHandler("OnUpdate", function(win)
if not QuestBoard.isResizing then return end
local maxW = math.min(MAX_WINDOW_SIZE, GuiRoot:GetWidth())
local maxH = math.min(MAX_WINDOW_SIZE, GuiRoot:GetHeight())
local curW = math.floor(math.max(MIN_WINDOW_WIDTH, math.min(maxW, win:GetWidth())) + 0.5)
local curH = math.floor(math.max(MIN_WINDOW_HEIGHT, math.min(maxH, win:GetHeight())) + 0.5)
if curW ~= QuestBoard.saved.windowWidth or curH ~= QuestBoard.saved.windowHeight then
QuestBoard.saved.windowWidth = curW
QuestBoard.saved.windowHeight = curH
RefreshList()
if type(QuestBoard.refreshSettingsUI) == "function" then
QuestBoard.refreshSettingsUI()
end
end
end)
end
end)
window:SetHandler("OnResizeStop", function(self)
QuestBoard.isResizing = false
self:SetHandler("OnUpdate", nil)
if QuestBoard.saved and not QuestBoard.saved.collapsed and (QuestBoard.saved.bgAlpha or 0.94) >= 0.15 then
local maxW = math.min(MAX_WINDOW_SIZE, GuiRoot:GetWidth())
local maxH = math.min(MAX_WINDOW_SIZE, GuiRoot:GetHeight())
QuestBoard.saved.windowWidth = math.floor(math.max(MIN_WINDOW_WIDTH, math.min(maxW, self:GetWidth())) + 0.5)
QuestBoard.saved.windowHeight = math.floor(math.max(MIN_WINDOW_HEIGHT, math.min(maxH, self:GetHeight())) + 0.5)
local x, y = self:GetLeft(), self:GetTop()
QuestBoard.saved.windowX = x
QuestBoard.saved.windowY = y
RefreshList()
if type(QuestBoard.refreshSettingsUI) == "function" then
QuestBoard.refreshSettingsUI()
end
end
end)

CreateBackdrop("QuestBoardMainBackdrop", window, QuestBoard.saved.bgAlpha or 0.94, 2)

local measure = CreateLabel("QuestBoardMeasureLabel", window, DEFAULT_FONT, "")
measure:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
measure:SetAlpha(0)
measure:SetMouseEnabled(false)
QuestBoard.measureLabel = measure

QuestBoard.titleLabel = CreateLabel("QuestBoardTitle", window, "$(BOLD_FONT)|23|soft-shadow-thick", L.TITLE)
QuestBoard.titleLabel:SetAnchor(TOP, window, TOP, 0, 12)
QuestBoard.titleLabel:SetColor(0.92, 0.78, 0.43, 1)
table.insert(QuestBoard.chromeControls, QuestBoard.titleLabel)

local settingsButton = wm:CreateControl("QuestBoardSettingsOpenBtn", window, CT_BUTTON)
settingsButton:SetDimensions(32, 32)
settingsButton:SetAnchor(TOPLEFT, window, TOPLEFT, 10, 8)
settingsButton:SetNormalTexture("EsoUI/Art/ChatWindow/chat_options_up.dds")
settingsButton:SetPressedTexture("EsoUI/Art/ChatWindow/chat_options_down.dds")
settingsButton:SetMouseOverTexture("EsoUI/Art/ChatWindow/chat_options_over.dds")
settingsButton:SetHandler("OnClicked", function()
if IsModalBlocked() then return end
CreateSettingsWindow()
SetSettingsOpen(not QuestBoard.settingsOpen)
if QuestBoard.settingsOpen and type(QuestBoard.refreshSettingsUI) == "function" then
QuestBoard.refreshSettingsUI()
end
end)
table.insert(QuestBoard.chromeControls, settingsButton)

local addWinBtn = wm:CreateControl("QuestBoardAddWindowBtn", window, CT_BUTTON)
addWinBtn:SetDimensions(28, 28)
addWinBtn:SetAnchor(TOPLEFT, window, TOPLEFT, 44, 10)
addWinBtn:SetNormalTexture("EsoUI/Art/Buttons/plus_up.dds")
addWinBtn:SetPressedTexture("EsoUI/Art/Buttons/plus_down.dds")
addWinBtn:SetMouseOverTexture("EsoUI/Art/Buttons/plus_over.dds")
addWinBtn:SetHandler("OnClicked", function()
if not IsModalBlocked() and #GetTabs() < MAX_TABS then
OpenModalPopup("add_window")
end
end)
addWinBtn:SetHandler("OnMouseEnter", function(self)
ShowElevatedTooltip(self, TOP, 0, 4, L.TOOLTIP_ADD_WIN, true)
end)
addWinBtn:SetHandler("OnMouseExit", function()
HideTooltipSafe()
end)
QuestBoard.addWinButton = addWinBtn
table.insert(QuestBoard.chromeControls, addWinBtn)

local resetWinBtn = wm:CreateControl("QuestBoardResetWindowsBtn", window, CT_BUTTON)
resetWinBtn:SetDimensions(28, 28)
resetWinBtn:SetAnchor(TOPLEFT, window, TOPLEFT, 74, 10)
resetWinBtn:SetNormalTexture("EsoUI/Art/Buttons/large_leftarrow_up.dds")
resetWinBtn:SetPressedTexture("EsoUI/Art/Buttons/large_leftarrow_down.dds")
resetWinBtn:SetMouseOverTexture("EsoUI/Art/Buttons/large_leftarrow_over.dds")
resetWinBtn:SetHandler("OnClicked", function()
if IsModalBlocked() then return end
OpenModalPopup("reset_windows", nil, function()
ResetBaseFiveWindows()
end)
end)
resetWinBtn:SetHandler("OnMouseEnter", function(self)
ShowElevatedTooltip(self, TOP, 0, 4, L.TOOLTIP_RESET_WIN, true)
end)
resetWinBtn:SetHandler("OnMouseExit", function()
HideTooltipSafe()
end)
QuestBoard.resetWinButton = resetWinBtn
table.insert(QuestBoard.chromeControls, resetWinBtn)

local closeButton = wm:CreateControl("QuestBoardCloseButton", window, CT_BUTTON)
closeButton:SetDimensions(28, 28)
closeButton:SetAnchor(TOPRIGHT, window, TOPRIGHT, -8, 8)
closeButton:SetFont("$(BOLD_FONT)|18|soft-shadow-thick")
closeButton:SetText("X")
closeButton:SetHandler("OnClicked", function()
SetMainOpen(false)
end)
table.insert(QuestBoard.chromeControls, closeButton)

local collapseBtn = wm:CreateControl("QuestBoardCollapseButton", window, CT_BUTTON)
QuestBoard.collapseBtn = collapseBtn
collapseBtn:SetDimensions(28, 28)
collapseBtn:SetAnchor(RIGHT, closeButton, LEFT, -4, 0)
collapseBtn:SetFont("$(BOLD_FONT)|18|soft-shadow-thick")
collapseBtn:SetText("-")
collapseBtn:SetHandler("OnClicked", function()
if IsModalBlocked() then return end
QuestBoard.saved.collapsed = not QuestBoard.saved.collapsed
RefreshList()
end)
table.insert(QuestBoard.chromeControls, collapseBtn)

local infoBtn = wm:CreateControl("QuestBoardInfoButton", window, CT_BUTTON)
QuestBoard.infoBtn = infoBtn
infoBtn:SetDimensions(24, 24)
infoBtn:SetAnchor(RIGHT, collapseBtn, LEFT, -6, 0)
infoBtn:SetMouseEnabled(true)

local infoBg = wm:CreateControl("QuestBoardInfoBg", infoBtn, CT_BACKDROP)
infoBg:SetAnchorFill(infoBtn)
infoBg:SetCenterColor(0.14, 0.14, 0.16, 0.90)
infoBg:SetEdgeColor(0.68, 0.56, 0.28, 0.95)
infoBg:SetEdgeTexture("", 1, 1, 1)
infoBg:SetMouseEnabled(false)

local infoLbl = CreateLabel("QuestBoardInfoLabel", infoBtn, "$(BOLD_FONT)|16|soft-shadow-thick", "i")
infoLbl:SetAnchor(CENTER, infoBtn, CENTER, 0, 0)
infoLbl:SetDimensions(24, 24)
infoLbl:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
infoLbl:SetColor(1.0, 1.0, 1.0, 1)
infoLbl:SetMouseEnabled(false)

infoBtn:SetHandler("OnMouseEnter", function(self)
infoBg:SetEdgeColor(1.0, 0.86, 0.45, 1.0)
infoBg:SetCenterColor(0.90, 0.74, 0.36, 0.22)
ShowElevatedTooltip(self, TOP, 0, 6, L.TOOLTIP_INFO_ICON, true)
end)
infoBtn:SetHandler("OnMouseExit", function()
infoBg:SetEdgeColor(0.68, 0.56, 0.28, 0.95)
infoBg:SetCenterColor(0.14, 0.14, 0.16, 0.90)
HideTooltipSafe()
end)
table.insert(QuestBoard.chromeControls, infoBtn)

local editBoxBg = wm:CreateControl("QuestBoardTaskEditBoxBg", window, CT_BACKDROP)
editBoxBg:SetDimensions(254, 32)
editBoxBg:SetAnchor(TOPLEFT, window, TOPLEFT, 18, 52)
editBoxBg:SetCenterColor(0.02, 0.02, 0.025, 0.62)
editBoxBg:SetEdgeColor(0.55, 0.44, 0.22, 0.85)
editBoxBg:SetEdgeTexture("", 1, 1, 1)
editBoxBg:SetMouseEnabled(true)
editBoxBg:SetHandler("OnMouseDown", function(self, mouseButton)
if not IsModalBlocked() and not IsLockedPersonalTab(GetFilter()) and mouseButton == MOUSE_BUTTON_INDEX_LEFT and QuestBoard.editBox then
QuestBoard.editBox:TakeFocus()
end
end)
editBoxBg:SetHandler("OnMouseEnter", function(self)
if not IsLockedPersonalTab(GetFilter()) then
ShowElevatedTooltip(self, TOP, 0, 4, L.TOOLTIP_INPUT, true)
end
end)
editBoxBg:SetHandler("OnMouseExit", function()
HideTooltipSafe()
end)
QuestBoard.editBoxBg = editBoxBg
table.insert(QuestBoard.chromeControls, editBoxBg)

QuestBoard.editBox = wm:CreateControl("QuestBoardTaskEditBox", window, CT_EDITBOX)
QuestBoard.editBox:SetDimensions(234, 22)
QuestBoard.editBox:SetAnchor(LEFT, editBoxBg, LEFT, 10, 1)
QuestBoard.editBox:SetFont(DEFAULT_FONT)
QuestBoard.editBox:SetText("")
QuestBoard.editBox:SetDefaultText(L.EDIT_HINT_ALL)
QuestBoard.editBox:SetMouseEnabled(true)
QuestBoard.editBox:SetMaxInputChars(MAX_TASK_CHARS)
QuestBoard.editBox:SetHandler("OnMouseDown", function(self, mouseButton)
if not IsModalBlocked() and not IsLockedPersonalTab(GetFilter()) and mouseButton == MOUSE_BUTTON_INDEX_LEFT then
self:TakeFocus()
end
end)
QuestBoard.editBox:SetHandler("OnMouseUp", function(self, mouseButton, upInside)
if not IsModalBlocked() and not IsLockedPersonalTab(GetFilter()) and mouseButton == MOUSE_BUTTON_INDEX_LEFT and upInside then
self:TakeFocus()
end
end)
QuestBoard.editBox:SetHandler("OnMouseEnter", function(self)
if not IsLockedPersonalTab(GetFilter()) then
ShowElevatedTooltip(self, TOP, 0, 4, L.TOOLTIP_INPUT, true)
end
end)
QuestBoard.editBox:SetHandler("OnMouseExit", function()
HideTooltipSafe()
end)
QuestBoard.editBox:SetHandler("OnFocusGained", function()
if QuestBoard.editBoxBg then
QuestBoard.editBoxBg:SetCenterColor(0.02, 0.02, 0.025, 0.52)
QuestBoard.editBoxBg:SetEdgeColor(1.0, 0.84, 0.42, 1.0)
end
end)
QuestBoard.editBox:SetHandler("OnFocusLost", function()
if QuestBoard.editBoxBg then
QuestBoard.editBoxBg:SetCenterColor(0.02, 0.02, 0.025, 0.62)
QuestBoard.editBoxBg:SetEdgeColor(0.55, 0.44, 0.22, 0.85)
end
end)
QuestBoard.editBox:SetHandler("OnEnter", function()
if not IsModalBlocked() and not IsLockedPersonalTab(GetFilter()) then
AddTask(IsShiftKeyDown())
end
end)
table.insert(QuestBoard.chromeControls, QuestBoard.editBox)

local addChip = CreateChip("QuestBoardAddButton", window, L.ADD_BTN,
"$(MEDIUM_FONT)|16|soft-shadow-thick", 81, 32, function()
if not IsModalBlocked() and not IsLockedPersonalTab(GetFilter()) then AddTask(false) end
end, true)
addChip.btn:SetAnchor(TOPLEFT, window, TOPLEFT, 276, 52)
QuestBoard.addButton = addChip
table.insert(QuestBoard.chromeControls, addChip.btn)

local secChip = CreateChip("QuestBoardSecButton", window, L.SEC_BTN,
"$(MEDIUM_FONT)|16|soft-shadow-thick", 81, 32, function()
if not IsModalBlocked() and not IsLockedPersonalTab(GetFilter()) then AddTask(true) end
end, true)
secChip.btn:SetAnchor(TOPLEFT, window, TOPLEFT, 361, 52)
QuestBoard.secButton = secChip
table.insert(QuestBoard.chromeControls, secChip.btn)

local dragState = {
active = false,
holding = false,
tabIndex = nil,
startX = 0,
startY = 0,
}

local DRAG_TAB_EVENT = ADDON_NAME .. "_TabDragUp"

local function FindTargetSlotAtCursor()
local winLeft = window:GetLeft()
local winTop = window:GetTop()
local mx, my = GetUIMousePosition()
local tabs = GetTabs()
for idx = 1, #tabs do
local slot = QuestBoard.tabSlots[idx]
if slot then
local sl = winLeft + slot.x - 2
local st = winTop + slot.y - 2
local sr = sl + slot.w + 4
local sb = st + slot.h + 4
if mx >= sl and mx <= sr and my >= st and my <= sb then
return idx
end
end
end
return nil
end

local function StopTabDrag()
dragState.holding = false
window:SetHandler("OnUpdate", nil)
EVENT_MANAGER:UnregisterForEvent(DRAG_TAB_EVENT, EVENT_GLOBAL_MOUSE_UP)
if QuestBoard.dragGhost then
QuestBoard.dragGhost:SetHidden(true)
end
if dragState.active then
dragState.active = false
dragState.tabIndex = nil
UpdateFilterChips()
if type(QuestBoard.refreshSettingsUI) == "function" then
QuestBoard.refreshSettingsUI()
end
else
dragState.tabIndex = nil
end
end

QuestBoard.tabChips = {}
for i = 1, MAX_TABS do
local tChip = CreateChip("QuestBoardTabChip_" .. i, window, "",
"$(MEDIUM_FONT)|16|soft-shadow-thick", 60, 24, nil, true)
tChip.tabId = nil
tChip.tabIndex = nil
tChip:SetHidden(true)

tChip.btn:SetHandler("OnMouseDown", function(self, mouseButton)
if IsModalBlocked() then return end
if mouseButton == MOUSE_BUTTON_INDEX_LEFT and tChip.tabId and tChip.tabIndex then
CloseTabContextMenu()
tChip._mouseDown = true
StyleChip(tChip, tChip._selected)

local mx, my = GetUIMousePosition()
dragState.holding = true
dragState.active = false
dragState.tabIndex = tChip.tabIndex
dragState.startX = mx
dragState.startY = my

EVENT_MANAGER:RegisterForEvent(DRAG_TAB_EVENT, EVENT_GLOBAL_MOUSE_UP, function(_, btn)
if btn == MOUSE_BUTTON_INDEX_LEFT then
StopTabDrag()
end
end)

window:SetHandler("OnUpdate", function()
if not dragState.holding then return end
local curX, curY = GetUIMousePosition()
if not dragState.active then
if math.abs(curX - dragState.startX) > 6 or math.abs(curY - dragState.startY) > 6 then
dragState.active = true
end
end
if dragState.active then
local tabs = GetTabs()
local movingTab = tabs[dragState.tabIndex]
if movingTab then
local ghost = EnsureDragGhost()
local slot = QuestBoard.tabSlots[dragState.tabIndex]
local gw = slot and slot.w or 80
ghost:SetDimensions(gw, 24)
ghost._lbl:SetDimensions(math.max(10, gw - 4), 24)
ghost._lbl:SetText(movingTab.name)
ghost:ClearAnchors()
ghost:SetAnchor(CENTER, GuiRoot, TOPLEFT, curX, curY)
ghost:SetHidden(false)
ghost:BringWindowToTop()

local targetIdx = FindTargetSlotAtCursor()
if targetIdx and targetIdx ~= dragState.tabIndex then
local moved = table.remove(tabs, dragState.tabIndex)
table.insert(tabs, targetIdx, moved)
dragState.tabIndex = targetIdx
UpdateLayout()
UpdateFilterChips()
end
end
end
end)
end
end)

tChip.btn:SetHandler("OnMouseUp", function(self, mouseButton, upInside)
if IsModalBlocked() then return end
if mouseButton == MOUSE_BUTTON_INDEX_LEFT then
tChip._mouseDown = false
tChip._hovered = IsMouseInsideControl(tChip.btn)
local wasDragging = dragState.active
StopTabDrag()
StyleChip(tChip, tChip._selected)

if wasDragging or not upInside or not tChip.tabId then return end
CancelEdit()
QuestBoard.saved.filter = tChip.tabId
QuestBoard.page = 1
RefreshList()
elseif mouseButton == MOUSE_BUTTON_INDEX_RIGHT and upInside and tChip.tabId then
OpenTabContextMenu(tChip.tabId)
end
end)

tChip.btn:SetHandler("OnMouseEnter", function()
if dragState.active then return end
tChip._hovered = true
StyleChip(tChip, tChip._selected)
end)
tChip.btn:SetHandler("OnMouseExit", function()
tChip._hovered = false
tChip._mouseDown = false
StyleChip(tChip, tChip._selected)
HideTooltipSafe()
end)

QuestBoard.tabChips[i] = tChip
end

local hudCounterBtn = wm:CreateControl("QuestBoardHudCounterBtn", window, CT_BUTTON)
hudCounterBtn:SetDimensions(80, 22)
hudCounterBtn:SetAnchor(TOP, window, TOP, 0, 100)
hudCounterBtn:SetMouseEnabled(true)
hudCounterBtn:SetHidden(true)

local hudCounterBg = wm:CreateControl("QuestBoardHudCounterBg", hudCounterBtn, CT_BACKDROP)
hudCounterBg:SetAnchorFill(hudCounterBtn)
hudCounterBg:SetCenterColor(0.05, 0.05, 0.06, 0.45)
hudCounterBg:SetEdgeColor(0.48, 0.39, 0.20, 0.20)
hudCounterBg:SetEdgeTexture("", 1, 1, 1)
hudCounterBg:SetMouseEnabled(false)

local hudCounterDragging = false
local HUD_CNT_DRAG_EV = ADDON_NAME .. "_HudCounterDragUp"

local function FinishHudCounterDrag()
if not hudCounterDragging then return end
hudCounterDragging = false
EVENT_MANAGER:UnregisterForEvent(HUD_CNT_DRAG_EV, EVENT_GLOBAL_MOUSE_UP)
if QuestBoard.window then
QuestBoard.window:StopMovingOrResizing()
if QuestBoard.saved then
local filter = GetFilter()
QuestBoard.saved.hudPositions = QuestBoard.saved.hudPositions or {}
QuestBoard.saved.hudPositions[filter] = { x = QuestBoard.window:GetLeft(), y = QuestBoard.window:GetTop() }
end
end
end

hudCounterBtn:SetHandler("OnMouseDown", function(self, mouseButton)
if IsModalBlocked() then return end
local isHudMode = QuestBoard.saved and (QuestBoard.saved.bgAlpha or 0.94) < 0.15
if mouseButton == MOUSE_BUTTON_INDEX_LEFT and isHudMode and not (QuestBoard.saved.locked or false) then
hudCounterDragging = true
EVENT_MANAGER:RegisterForEvent(HUD_CNT_DRAG_EV, EVENT_GLOBAL_MOUSE_UP, function(_, btn)
if btn == MOUSE_BUTTON_INDEX_LEFT then
FinishHudCounterDrag()
end
end)
QuestBoard.window:StartMoving()
end
end)

hudCounterBtn:SetHandler("OnMouseUp", function(self, mouseButton)
if mouseButton == MOUSE_BUTTON_INDEX_LEFT then
FinishHudCounterDrag()
end
end)

hudCounterBtn:SetHandler("OnHide", function()
FinishHudCounterDrag()
end)

local hudCounterLabel = CreateLabel("QuestBoardHudCounterLabel", hudCounterBtn, "$(BOLD_FONT)|16|soft-shadow-thick", "0/0")
hudCounterLabel:SetAnchor(CENTER, hudCounterBtn, CENTER, 0, 0)
hudCounterLabel:SetDimensions(76, 20)
hudCounterLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
hudCounterLabel:SetMouseEnabled(false)

QuestBoard.hudCounterBtn = hudCounterBtn
QuestBoard.hudCounterBg = hudCounterBg
QuestBoard.hudCounterLabel = hudCounterLabel

QuestBoard.emptyLabel = CreateLabel("QuestBoardEmptyLabel", window, "$(MEDIUM_FONT)|16|soft-shadow-thick", "")
QuestBoard.emptyLabel:SetAnchor(TOP, window, TOP, 0, LIST_TOP_1ROW + 30)
QuestBoard.emptyLabel:SetDimensions(400, 30)
QuestBoard.emptyLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
QuestBoard.emptyLabel:SetColor(1.0, 1.0, 1.0, 0.8)
QuestBoard.emptyLabel:SetHidden(true)

for i = 1, PAGE_SIZE do
local rowButton = wm:CreateControl("QuestBoardRowButton" .. i, window, CT_BUTTON)
rowButton:SetDimensions(420, 36)
rowButton:SetAnchor(TOPLEFT, window, TOPLEFT, 18, LIST_TOP_1ROW + (i - 1) * 39)
rowButton:SetMouseEnabled(true)

local hudMouseDownX, hudMouseDownY
local hudRowDragging = false
local HUD_ROW_DRAG_EV = ADDON_NAME .. "_HudRowDragUp" .. i

local function FinishHudRowDrag()
if not hudRowDragging then return end
hudRowDragging = false
EVENT_MANAGER:UnregisterForEvent(HUD_ROW_DRAG_EV, EVENT_GLOBAL_MOUSE_UP)
if QuestBoard.window then
QuestBoard.window:StopMovingOrResizing()
local newX = QuestBoard.window:GetLeft()
local newY = QuestBoard.window:GetTop()
if QuestBoard.saved then
local filter = GetFilter()
QuestBoard.saved.hudPositions = QuestBoard.saved.hudPositions or {}
QuestBoard.saved.hudPositions[filter] = { x = newX, y = newY }
end
end
hudMouseDownX = nil
hudMouseDownY = nil
end
local rowDragActive, rowDragHolding = false, false
local rowDragStartX, rowDragStartY = 0, 0
local rowDragTaskIdx = nil
local rowDragGhostText = ""

local function IsClockRow(t)
return t and (t.isTimeZone or t.isDailyReset) == true
end

local function FindRowTargetAtCursor()
local _, my = GetUIMousePosition()
local bestIdx = nil
local bestDist = math.huge
for rIdx = 1, PAGE_SIZE do
local r = QuestBoard.rows[rIdx]
local candidateTaskIdx = QuestBoard.pageTasks[rIdx]
local candidateTask = candidateTaskIdx and GetData().tasks[candidateTaskIdx]
if r and not r.isEmpty and r.button and not r.button:IsHidden() and candidateTask and not IsClockRow(candidateTask) then
local top = r.button:GetTop()
local bottom = r.button:GetBottom()
if my >= top and my <= bottom then
return candidateTaskIdx
end
local midY = (top + bottom) * 0.5
local dist = math.abs(my - midY)
if dist < bestDist then
bestDist = dist
bestIdx = candidateTaskIdx
end
end
end
return bestIdx
end

local ROW_DRAG_EV = ADDON_NAME .. "RowDrag" .. i
local function StopRowDrag()
rowDragHolding = false
rowButton:SetHandler("OnUpdate", nil)
EVENT_MANAGER:UnregisterForEvent(ROW_DRAG_EV, EVENT_GLOBAL_MOUSE_UP)
if QuestBoard.rowDragGhost then
QuestBoard.rowDragGhost:SetHidden(true)
end
if QuestBoard.rowDropIndicator then
QuestBoard.rowDropIndicator:SetHidden(true)
end
end

rowButton:SetHandler("OnMouseDown", function(self, mouseButton)
if IsModalBlocked() then return end
local isHudMode = QuestBoard.saved and (QuestBoard.saved.bgAlpha or 0.94) < 0.15
if mouseButton == MOUSE_BUTTON_INDEX_LEFT and isHudMode and not (QuestBoard.saved.locked or false) then
hudMouseDownX = QuestBoard.window:GetLeft()
hudMouseDownY = QuestBoard.window:GetTop()
hudRowDragging = true
EVENT_MANAGER:RegisterForEvent(HUD_ROW_DRAG_EV, EVENT_GLOBAL_MOUSE_UP, function(_, btn)
if btn == MOUSE_BUTTON_INDEX_LEFT then
FinishHudRowDrag()
end
end)
QuestBoard.window:StartMoving()
return
end

if IsLockedPersonalTab(GetFilter()) then return end

if mouseButton == MOUSE_BUTTON_INDEX_LEFT and not (QuestBoard.saved.locked or false) then
local taskIndex = QuestBoard.pageTasks[i]
local task = taskIndex and GetData().tasks[taskIndex]
if task and not IsClockRow(task) and IsMouseOverRowText(QuestBoard.rows[i]) then
rowDragHolding = true
rowDragActive = false
rowDragTaskIdx = taskIndex
rowDragGhostText = task.isHeader and (task.text or "") or (task.text or "")
local mx, my = GetUIMousePosition()
rowDragStartX = mx
rowDragStartY = my

EVENT_MANAGER:RegisterForEvent(ROW_DRAG_EV, EVENT_GLOBAL_MOUSE_UP, function(_, btn)
if btn == MOUSE_BUTTON_INDEX_LEFT then
local wasRowDragged = rowDragActive
local targetIdx = wasRowDragged and FindRowTargetAtCursor() or nil
local sourceIdx = rowDragTaskIdx
StopRowDrag()
rowDragActive = false
rowDragTaskIdx = nil
if wasRowDragged and sourceIdx and targetIdx and sourceIdx ~= targetIdx then
local tasks = GetData().tasks
local movingTask = tasks[sourceIdx]
if movingTask and not IsClockRow(movingTask) then
table.remove(tasks, sourceIdx)
local insertPos = math.max(1, math.min(#tasks + 1, targetIdx))
table.insert(tasks, insertPos, movingTask)
if movingTask.isHeader then
QuestBoard.selectedHeaderTask = insertPos
end
QuestBoard.focusTask = insertPos
QuestBoard.pendingKeep = nil
RefreshList()
if type(QuestBoard.refreshSettingsUI) == "function" then
QuestBoard.refreshSettingsUI()
end
end
end
end
end)

rowButton:SetHandler("OnUpdate", function()
if not rowDragHolding then return end
local curX, curY = GetUIMousePosition()
if not rowDragActive and (math.abs(curY - rowDragStartY) > 5 or math.abs(curX - rowDragStartX) > 5) then
rowDragActive = true
HideTooltipSafe()
end
if rowDragActive then
local ghost = EnsureRowDragGhost()
local gw = math.min(360, math.max(140, (rowButton:GetWidth() or 260) * 0.7))
ghost:SetDimensions(gw, 28)
ghost._lbl:SetDimensions(math.max(40, gw - 20), 24)
ghost._lbl:SetText(rowDragGhostText)
ghost:ClearAnchors()
ghost:SetAnchor(LEFT, GuiRoot, TOPLEFT, curX + 12, curY)
ghost:SetHidden(false)
ghost:BringWindowToTop()

local targetIdx = FindRowTargetAtCursor()
UpdateRowDropIndicator(targetIdx, rowDragTaskIdx)
end
end)
end
end
end)

rowButton:SetHandler("OnMouseUp", function(self, mouseButton, upInside)
if IsModalBlocked() then return end
local isHudMode = QuestBoard.saved and (QuestBoard.saved.bgAlpha or 0.94) < 0.15

if mouseButton == MOUSE_BUTTON_INDEX_LEFT and isHudMode and (hudRowDragging or (hudMouseDownX and hudMouseDownY)) then
local startX, startY = hudMouseDownX, hudMouseDownY
FinishHudRowDrag()
local newX = QuestBoard.window:GetLeft()
local newY = QuestBoard.window:GetTop()
local wasDragged = (startX and startY) and (math.abs(newX - startX) > 3 or math.abs(newY - startY) > 3) or false
if wasDragged then
StopRowDrag()
rowDragActive = false
rowDragTaskIdx = nil
return
end
end

if IsLockedPersonalTab(GetFilter()) then
if upInside and IsMouseOverRowText(QuestBoard.rows[i]) then
local taskIndex = QuestBoard.pageTasks[i]
local task = taskIndex and QuestBoard.personalTasks[taskIndex]
if task and task.isCompanionInfo and task.compKey then
if mouseButton == MOUSE_BUTTON_INDEX_LEFT then
local cs = QuestBoard.charSaved
if cs then
cs.companionDone = cs.companionDone or {}
cs.companionDone[task.compKey] = not task.done
RefreshList()
end
elseif mouseButton == MOUSE_BUTTON_INDEX_RIGHT and not isHudMode then
OpenCompanionContextMenu(task.compKey)
end
end
end
return
end

if mouseButton == MOUSE_BUTTON_INDEX_LEFT and rowDragHolding then
local wasRowDragged = rowDragActive
local targetIdx = wasRowDragged and FindRowTargetAtCursor() or nil
local sourceIdx = rowDragTaskIdx
StopRowDrag()
rowDragActive = false
rowDragTaskIdx = nil
if wasRowDragged then
if sourceIdx and targetIdx and sourceIdx ~= targetIdx then
local tasks = GetData().tasks
local movingTask = tasks[sourceIdx]
if movingTask and not IsClockRow(movingTask) then
table.remove(tasks, sourceIdx)
local insertPos = math.max(1, math.min(#tasks + 1, targetIdx))
table.insert(tasks, insertPos, movingTask)
if movingTask.isHeader then
QuestBoard.selectedHeaderTask = insertPos
end
QuestBoard.focusTask = insertPos
QuestBoard.pendingKeep = nil
RefreshList()
if type(QuestBoard.refreshSettingsUI) == "function" then
QuestBoard.refreshSettingsUI()
end
end
end
return
end
end

if not upInside then return end
if not IsMouseOverRowText(QuestBoard.rows[i]) then return end
local taskIndex = QuestBoard.pageTasks[i]
local task = taskIndex and GetData().tasks[taskIndex]
if not task then return end

local isClockRow = IsClockRow(task)
local isHeaderRow = task.isHeader == true

if isHudMode then
if mouseButton == MOUSE_BUTTON_INDEX_LEFT and isHeaderRow then
task.collapsed = not (task.collapsed == true)
QuestBoard.selectedHeaderTask = taskIndex
RefreshList()
elseif mouseButton == MOUSE_BUTTON_INDEX_LEFT and not IsSpecialRow(task) then
local wasDone = task.done
task.done = not task.done
if QuestBoard.saved.hideDone then
KeepInPlaceBriefly(taskIndex, wasDone)
end
RefreshList()
end
return
end

if mouseButton == MOUSE_BUTTON_INDEX_LEFT then
if isClockRow then return end
if isHeaderRow then
QuestBoard.selectedHeaderTask = taskIndex
if type(QuestBoard.refreshSettingsUI) == "function" then QuestBoard.refreshSettingsUI() end
local now = GetGameTimeMilliseconds()
if QuestBoard.lastClickIndex == taskIndex and QuestBoard.lastClickTime and (now - QuestBoard.lastClickTime) < 350 then
QuestBoard.lastClickIndex = nil
StartEdit(taskIndex)
else
QuestBoard.lastClickIndex = taskIndex
QuestBoard.lastClickTime = now
task.collapsed = not (task.collapsed == true)
RefreshList()
end
return
end

local now = GetGameTimeMilliseconds()
if QuestBoard.lastClickIndex == taskIndex and QuestBoard.lastClickTime and (now - QuestBoard.lastClickTime) < 350 then
QuestBoard.lastClickIndex = nil
task.done = not task.done
QuestBoard.pendingKeep = nil
StartEdit(taskIndex)
else
QuestBoard.lastClickIndex = taskIndex
QuestBoard.lastClickTime = now
local wasDone = task.done
task.done = not task.done
if QuestBoard.saved.hideDone then
KeepInPlaceBriefly(taskIndex, wasDone)
end
end
RefreshList()
elseif mouseButton == MOUSE_BUTTON_INDEX_RIGHT then
DeleteTask(taskIndex)
end
end)

rowButton:SetHandler("OnMouseEnter", function(self)
local isHudMode = QuestBoard.saved and (QuestBoard.saved.bgAlpha or 0.94) < 0.15
if isHudMode or rowDragActive then return end
if IsLockedPersonalTab(GetFilter()) then return end
local taskIndex = QuestBoard.pageTasks[i]
local task = taskIndex and GetData().tasks[taskIndex]
if task and (task.isTimeZone or task.isDailyReset) and IsMouseOverRowText(QuestBoard.rows[i]) then
ShowElevatedTooltip(self, TOP, 0, 6, L.TOOLTIP_TIME, true)
end
end)
rowButton:SetHandler("OnMouseExit", function()
HideTooltipSafe()
end)

local icon = wm:CreateControl("QuestBoardRowIcon" .. i, rowButton, CT_TEXTURE)
icon:SetDimensions(22, 22)
icon:SetAnchor(TOPLEFT, rowButton, TOPLEFT, 4, 7)
icon:SetTexture("EsoUI/Art/Buttons/decline_up.dds")

local label = CreateLabel("QuestBoardRowLabel" .. i, rowButton, DEFAULT_FONT, "")
label:SetAnchor(TOPLEFT, rowButton, TOPLEFT, 34, 2)
label:SetDimensions(380, 32)
label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)

local subLabel = CreateLabel("QuestBoardRowSubLabel" .. i, rowButton, "$(MEDIUM_FONT)|14|soft-shadow-thick", "")
subLabel:SetAnchor(TOPLEFT, label, BOTTOMLEFT, 0, 1)
subLabel:SetDimensions(380, 20)
subLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
subLabel:SetHidden(true)

local strike = wm:CreateControl("QuestBoardStrike" .. i, rowButton, CT_BACKDROP)
strike:SetCenterColor(1.0, 0.12, 0.12, 1.0)
strike:SetEdgeColor(0, 0, 0, 0)
strike:SetDrawLayer(DL_OVERLAY)
strike:SetDrawLevel(99)
strike:SetHidden(true)

QuestBoard.rows[i] = {
button = rowButton,
icon = icon,
label = label,
subLabel = subLabel,
strike = strike,
isEmpty = true,
isHeader = false,
isTimeZone = false,
isDailyReset = false,
category = nil,
height = 36,
textH = 22,
textW = 80,
spacing = DEFAULT_SPACING,
}
end

QuestBoard.countLabel = CreateLabel("QuestBoardCountLabel", window, "$(MEDIUM_FONT)|16|soft-shadow-thick", "")
QuestBoard.countLabel:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, 18, -52)
QuestBoard.countLabel:SetDimensions(200, 24)
QuestBoard.countLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
QuestBoard.countLabel:SetColor(1.0, 1.0, 1.0, 1)
table.insert(QuestBoard.chromeControls, QuestBoard.countLabel)

QuestBoard.pageLabel = CreateLabel("QuestBoardPageLabel", window, "$(MEDIUM_FONT)|16|soft-shadow-thick", "")
QuestBoard.pageLabel:SetAnchor(BOTTOM, window, BOTTOM, 0, -22)
QuestBoard.pageLabel:SetDimensions(42, 24)
QuestBoard.pageLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
QuestBoard.pageLabel:SetColor(1.0, 1.0, 1.0, 1)
table.insert(QuestBoard.chromeControls, QuestBoard.pageLabel)

local prevChip = CreateChip("QuestBoardPreviousButton", window, "<",
"$(MEDIUM_FONT)|15|soft-shadow-thick", 24, 24, function()
if IsModalBlocked() then return end
QuestBoard.page = math.max(1, QuestBoard.page - 1)
RefreshList()
end)
prevChip.btn:SetAnchor(RIGHT, QuestBoard.pageLabel, LEFT, -2, 0)
table.insert(QuestBoard.chromeControls, prevChip.btn)

local nextChip = CreateChip("QuestBoardNextButton", window, ">",
"$(MEDIUM_FONT)|15|soft-shadow-thick", 24, 24, function()
if IsModalBlocked() then return end
QuestBoard.page = math.min(GetPageCount(), QuestBoard.page + 1)
RefreshList()
end)
nextChip.btn:SetAnchor(LEFT, QuestBoard.pageLabel, RIGHT, 2, 0)
table.insert(QuestBoard.chromeControls, nextChip.btn)

local clearChip = CreateChip("QuestBoardClearButton", window, L.CLEAR_COMPLETED,
"$(MEDIUM_FONT)|15|soft-shadow-thick", 126, 24, function()
if not IsModalBlocked() then ClearCompleted() end
end)
clearChip.btn:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, -18, -22)
table.insert(QuestBoard.chromeControls, clearChip.btn)

local undoChip = CreateChip("QuestBoardUndoButton", window, L.UNDO_BTN,
"$(MEDIUM_FONT)|15|soft-shadow-thick", 80, 24, function()
if not IsModalBlocked() then UndoDelete() end
end)
undoChip.btn:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, 18, -22)
undoChip:SetHidden(true)
QuestBoard.undoButton = undoChip

local showCompChip = CreateChip("QuestBoardShowCompanionButton", window, "Show Companion",
"$(MEDIUM_FONT)|14|soft-shadow-thick", 132, 24, function()
if IsModalBlocked() then return end
local compKey = GetActiveCompanionInfo()
if compKey and QuestBoard.charSaved and QuestBoard.charSaved.companionHidden then
QuestBoard.charSaved.companionHidden[compKey] = nil
RefreshList()
end
end, true)
showCompChip.btn:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, 18, -22)
showCompChip:SetHidden(true)
QuestBoard.showCompanionChip = showCompChip

local hideDoneChip = CreateChip("QuestBoardHideDoneChip", window, L.HIDE_DONE,
"$(MEDIUM_FONT)|15|soft-shadow-thick", 126, 24, function()
if IsModalBlocked() then return end
QuestBoard.saved.hideDone = not QuestBoard.saved.hideDone
QuestBoard.page = 1
RefreshList()
end)
hideDoneChip.btn:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, -18, -52)
QuestBoard.hideDoneChip = hideDoneChip
table.insert(QuestBoard.chromeControls, hideDoneChip.btn)

EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_OutsideClick", EVENT_GLOBAL_MOUSE_DOWN, function()
if QuestBoard.popupWindow and not QuestBoard.popupWindow:IsHidden() then return end
if QuestBoard.transferHeaderMenuOpen and QuestBoard.transferHeaderMenu then
local trDrop = WINDOW_MANAGER:GetControlByName("QuestBoardTransferHeaderDrop")
if not IsMouseInsideControl(QuestBoard.transferHeaderMenu) and not IsMouseInsideControl(trDrop) then
CloseTransferHeaderMenu()
end
return
end
if IsTransferOpen() then return end
if QuestBoard.tabContextMenu and not QuestBoard.tabContextMenu:IsHidden() then
if not IsMouseInsideControl(QuestBoard.tabContextMenu) then
CloseTabContextMenu()
end
end
if QuestBoard.companionContextMenu and not QuestBoard.companionContextMenu:IsHidden() then
if not IsMouseInsideControl(QuestBoard.companionContextMenu) then
CloseCompanionContextMenu()
end
end
if QuestBoard.fontMenuOpen and QuestBoard.fontMenu then
local dropBtn = WINDOW_MANAGER:GetControlByName("QuestBoardFontDropdownBtn")
if not IsMouseInsideControl(QuestBoard.fontMenu) and not IsMouseInsideControl(dropBtn) then
CloseFontMenu()
end
end
if QuestBoard.scopeMenuOpen and QuestBoard.scopeMenu then
local scopeBtn = WINDOW_MANAGER:GetControlByName("QuestBoardScopeDropdownBtn")
if not IsMouseInsideControl(QuestBoard.scopeMenu) and not IsMouseInsideControl(scopeBtn) then
CloseScopeMenu()
end
end
end)

QuestBoard.mainFragment = CreateSceneFragment(window, function()
if QuestBoard.saved and QuestBoard.saved.hideInCombat and QuestBoard.inCombat then
return false
end
return QuestBoard.saved and QuestBoard.saved.windowOpen
end)

ApplyFonts()
RefreshList()
end

local function CreateFloatingButton()
if QuestBoard.buttonWindow then return end

local wm = WINDOW_MANAGER
local btnWin = wm:CreateTopLevelWindow("QuestBoardFloatingButtonWindow")
QuestBoard.buttonWindow = btnWin
btnWin:SetDimensions(54, 54)
btnWin:SetMovable(true)
btnWin:SetMouseEnabled(true)
btnWin:SetClampedToScreen(true)
btnWin:SetDrawTier(DT_HIGH)
btnWin:SetDrawLayer(DL_OVERLAY)
btnWin:SetDrawLevel(50)

if QuestBoard.saved.buttonX and QuestBoard.saved.buttonY then
btnWin:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, QuestBoard.saved.buttonX, QuestBoard.saved.buttonY)
else
btnWin:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -40, 120)
end

btnWin:SetHandler("OnMoveStop", function(self)
QuestBoard.saved.buttonX = self:GetLeft()
QuestBoard.saved.buttonY = self:GetTop()
end)

local bg = wm:CreateControl("QuestBoardFloatingButtonBg", btnWin, CT_BACKDROP)
bg:SetAnchorFill(btnWin)
bg:SetCenterColor(0.06, 0.06, 0.07, 0.85)
bg:SetEdgeColor(0.45, 0.37, 0.20, 0.9)
bg:SetEdgeTexture("", 1, 1, 1)
bg:SetInsets(1, 1, -1, -1)

local btn = wm:CreateControl("QuestBoardFloatingButton", btnWin, CT_BUTTON)
btn:SetAnchorFill(btnWin)
btn:SetMouseEnabled(true)

local startX, startY
btn:SetHandler("OnMouseDown", function(self, mouseButton)
if mouseButton == MOUSE_BUTTON_INDEX_LEFT and not IsModalBlocked() then
startX = btnWin:GetLeft()
startY = btnWin:GetTop()
if not (QuestBoard.saved.locked or false) then
btnWin:StartMoving()
end
end
end)

btn:SetHandler("OnMouseUp", function(self, mouseButton, upInside)
if IsModalBlocked() then
startX, startY = nil, nil
return
end
if mouseButton == MOUSE_BUTTON_INDEX_LEFT then
if not (QuestBoard.saved.locked or false) then
btnWin:StopMovingOrResizing()
end
local newX, newY = btnWin:GetLeft(), btnWin:GetTop()
QuestBoard.saved.buttonX = newX
QuestBoard.saved.buttonY = newY
local wasClick = (not startX) or (math.abs(newX - startX) <= 3 and math.abs(newY - startY) <= 3)
startX, startY = nil, nil
if wasClick and upInside then
zo_callLater(function()
ToggleMain()
end, 10)
end
elseif mouseButton == MOUSE_BUTTON_INDEX_RIGHT and upInside then
ToggleHudMode()
end
end)

btn:SetHandler("OnMouseEnter", function(self)
bg:SetCenterColor(0.14, 0.12, 0.08, 0.95)
bg:SetEdgeColor(0.85, 0.70, 0.35, 1)
local total, done = GetCounts()
ShowElevatedTooltip(self, TOP, 0, 4, string.format(L.BTN_TOOLTIP, total - done, total), false)
end)
btn:SetHandler("OnMouseExit", function()
bg:SetCenterColor(0.06, 0.06, 0.07, 0.85)
bg:SetEdgeColor(0.45, 0.37, 0.20, 0.9)
HideTooltipSafe()
end)

QuestBoard.counterLabel = CreateLabel("QuestBoardFloatingButtonCounter", btn, "$(BOLD_FONT)|16|soft-shadow-thick", "0/0")
QuestBoard.counterLabel:SetAnchor(CENTER, btn, CENTER, 0, 0)
QuestBoard.counterLabel:SetDimensions(50, 26)
QuestBoard.counterLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)

QuestBoard.buttonFragment = CreateSceneFragment(btnWin)
UpdateButtonCounter()
end

local function OnAddonLoaded(eventCode, addonName)
if addonName ~= ADDON_NAME then return end
EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

QuestBoard.saved = ZO_SavedVars:NewAccountWide("QuestBoardSavedVariables", 1, nil, {
tasks = {},
tabs = nil,
customTabs = {},
filter = "all",
windowOpen = false,
windowX = nil,
windowY = nil,
hudX = nil,
hudY = nil,
hudPositions = {},
windowWidth = 460,
windowHeight = 510,
rowSpacing = DEFAULT_SPACING,
buttonX = nil,
buttonY = nil,
bgAlpha = 0.94,
savedAlpha = 0.94,
fontName = DEFAULT_FONT,
fontKey = "Univers 57",
fontSize = DEFAULT_FONT_SIZE,
fontBold = false,
categoryStyles = {},
locked = false,
autoResetDaily = false,
lastResetDay = 0,
collapsed = false,
perCharacter = false,
hideDone = false,
hideInCombat = false,
serverLists = {},
})

QuestBoard.charSaved = ZO_SavedVars:NewCharacterIdSettings("QuestBoardSavedVariables", 1, "char", {
tasks = {},
tabs = nil,
customTabs = {},
lastResetDay = 0,
pledgeCount = 0,
pledgeResetDay = 0,
completedPledges = {},
writCount = 0,
writResetDay = 0,
companionDone = {},
companionHidden = {},
companionResetDay = 0,
})

local worldName = GetWorldName()
if type(QuestBoard.saved.serverLists) ~= "table" then
QuestBoard.saved.serverLists = {}
end
if not QuestBoard.saved.serverLists[worldName] then
local oldDay = math.floor(((GetTimeStamp() or 0) - EU_RESET_OFFSET_SEC) / 86400)
local lastResetDay = QuestBoard.saved.lastResetDay
if lastResetDay == oldDay then lastResetDay = GetResetDayIndex() end
QuestBoard.saved.serverLists[worldName] = {
tasks = ZO_DeepTableCopy(QuestBoard.saved.tasks),
tabs = type(QuestBoard.saved.tabs) == "table" and ZO_DeepTableCopy(QuestBoard.saved.tabs) or nil,
customTabs = ZO_DeepTableCopy(QuestBoard.saved.customTabs),
lastResetDay = lastResetDay,
}
end
QuestBoard.serverData = QuestBoard.saved.serverLists[worldName]

if not QuestBoard.charSaved.serverResetMigrated then
local oldDay = math.floor(((GetTimeStamp() or 0) - EU_RESET_OFFSET_SEC) / 86400)
local newDay = GetResetDayIndex()
for _, key in ipairs({ "lastResetDay", "pledgeResetDay", "writResetDay", "companionResetDay" }) do
if QuestBoard.charSaved[key] == oldDay then
QuestBoard.charSaved[key] = newDay
end
end
QuestBoard.charSaved.serverResetMigrated = true
end

EnsureTabsInitialized(QuestBoard.serverData)
EnsureTabsInitialized(QuestBoard.charSaved)
EnsureCharacterDailyCountersReset()
if not FindTab(QuestBoard.saved.filter) then
QuestBoard.saved.filter = "all"
end

if QuestBoard.saved.hudX ~= nil and QuestBoard.saved.hudY ~= nil and type(QuestBoard.saved.hudPositions) == "table" then
if not QuestBoard.saved.hudPositions["all"] then
QuestBoard.saved.hudPositions["all"] = { x = QuestBoard.saved.hudX, y = QuestBoard.saved.hudY }
end
end

QuestBoard.inCombat = IsUnitInCombat and IsUnitInCombat("player") or false
EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "Combat", EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
QuestBoard.inCombat = inCombat and true or false
ApplyVisibility()
end)

EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "QuestComplete", EVENT_QUEST_COMPLETE, function(_, questName)
EnsureCharacterDailyCountersReset()
local cs = QuestBoard.charSaved
if cs and IsDailyWritQuest(questName) then
cs.writCount = math.min(7, (cs.writCount or 0) + 1)
if IsLockedPersonalTab(GetFilter()) then
RefreshList()
end
elseif cs and QuestBoard.IsPledgeQuest(questName) then
cs.completedPledges = cs.completedPledges or {}
if not cs.completedPledges[questName] then
cs.completedPledges[questName] = true
cs.pledgeCount = math.min(3, (cs.pledgeCount or 0) + 1)
if IsLockedPersonalTab(GetFilter()) then
RefreshList()
end
end
end
end)

EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CompanionChange", EVENT_ACTIVE_COMPANION_STATE_CHANGED, function()
if IsLockedPersonalTab(GetFilter()) then
RefreshList()
end
end)

local function OnPersonalAutoRefresh()
if IsLockedPersonalTab(GetFilter()) then
RefreshList()
end
end
EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_RidingChange", EVENT_RIDING_SKILL_IMPROVEMENT, OnPersonalAutoRefresh)
EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_LfgCooldown", EVENT_LFG_COOLDOWN_INFO_UPDATED, OnPersonalAutoRefresh)

EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_LfgReadyCheck", EVENT_ACTIVITY_FINDER_ACTIVITY_COMPLETE, function()
EnsureCharacterDailyCountersReset()
if IsLockedPersonalTab(GetFilter()) then
RefreshList()
end
end)

CheckDailyReset()
CreateMainWindow()
ApplyVisibility()

SLASH_COMMANDS["/qb"] = function(arg)
local cmd = string.lower((arg or ""):match("^%s*(.-)%s*$"))
if cmd == "hud" then
ToggleHudMode()
elseif cmd == "settings" then
ToggleSettings()
else
ToggleMain()
end
end

EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_DailyCheck", 60000, function()
if CheckDailyReset() then RefreshList() end
if QuestBoard.settingsOpen and type(QuestBoard.refreshSettingsUI) == "function" then
QuestBoard.refreshSettingsUI()
end
end)

EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_TimeTick", 1000, function()
QuestBoard.colonBlinkOn = not QuestBoard.colonBlinkOn
RefreshTimeRowsOnly()
if IsLockedPersonalTab(GetFilter()) and QuestBoard.window and not QuestBoard.window:IsHidden() then
local isHud = QuestBoard.saved and (QuestBoard.saved.bgAlpha or 0.94) < 0.15
if not isHud then
RefreshList()
end
end
end)
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)