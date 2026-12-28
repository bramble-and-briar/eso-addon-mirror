-- lang/ru.lua
-- Russian string overrides.
-- Returns immediately for non-Russian clients — SafeAddString is never called,
-- so the English defaults set by ZO_CreateStringId remain in effect.

if GetCVar("language.2") ~= "ru" then return end

local SAS = SafeAddString

-- Core favorites
SAS(SI_OSFP_SHOW_FAVORITES,          "Избранное", 1)
SAS(SI_OSFP_ADD_FAVORITE,            "Добавить в избранное", 1)
SAS(SI_OSFP_REMOVE_FAVORITE,         "Убрать из избранного", 1)

-- Tag filter dropdown
SAS(SI_OSFP_TAG_FILTER_ALL_FMT,      "Все избранные (<<1>>)", 1)
SAS(SI_OSFP_TAG_FILTER_UNTAGGED_FMT, "Без тегов (<<1>>)", 1)
SAS(SI_OSFP_TAG_FILTER_ITEM_FMT,     "<<1>> (<<2>>)", 1)

-- Toolbar & Tag management
SAS(SI_OSFP_TAG_MANAGE,              "Теги", 1)
SAS(SI_OSFP_NEW_TAG_MENU,            "+ Новый тег...", 1)
SAS(SI_OSFP_RENAME_CURRENT_TAG,      "Переименовать «<<1>>»...", 1)
SAS(SI_OSFP_DELETE_CURRENT_TAG,      "Удалить «<<1>>»", 1)
SAS(SI_OSFP_RENAME_TAG_PICK,         "Переименовать тег...", 1)
SAS(SI_OSFP_DELETE_TAG_PICK,         "Удалить тег...", 1)

-- Context menu quick tags
SAS(SI_OSFP_CONTEXT_TAG_ASSIGNED,    "[x] Тег: <<1>>", 1)
SAS(SI_OSFP_CONTEXT_TAG_UNASSIGNED,  "+ Тег: <<1>>", 1)
SAS(SI_OSFP_MORE_TAGS_MENU,          "Больше тегов...", 1)

-- Batch Edit mode
SAS(SI_OSFP_BATCH_EDIT,              "Пакетно", 1)
SAS(SI_OSFP_BATCH_DONE,              "Готово", 1)
SAS(SI_OSFP_BATCH_SELECTED_COUNT,    "Выбрано: <<1>>", 1)
SAS(SI_OSFP_BATCH_SELECT_ALL,        "Все", 1)
SAS(SI_OSFP_BATCH_CLEAR,             "Сброс", 1)
SAS(SI_OSFP_BATCH_FAVS_BTN,          "Избр...", 1)
SAS(SI_OSFP_BATCH_TAGS_BTN,          "Теги...", 1)
SAS(SI_OSFP_BATCH_ADD_FAVORITES,     "Добавить выбранные в избранное", 1)
SAS(SI_OSFP_BATCH_REMOVE_FAVORITES,  "Убрать выбранные из избранного", 1)
SAS(SI_OSFP_BATCH_NEW_TAG,           "+ Новый тег и применить...", 1)
SAS(SI_OSFP_BATCH_ADD_TAG_FMT,       "+ Добавить тег: <<1>>", 1)
SAS(SI_OSFP_BATCH_REMOVE_TAG_FMT,    "- Убрать тег: <<1>>", 1)

-- Dialogs
SAS(SI_OSFP_DIALOG_CREATE_TAG_TITLE, "Создать тег", 1)
SAS(SI_OSFP_DIALOG_CREATE_TAG_TEXT,  "Введите название нового тега:", 1)
SAS(SI_OSFP_DIALOG_RENAME_TAG_TITLE, "Переименовать тег", 1)
SAS(SI_OSFP_DIALOG_RENAME_TAG_TEXT,  "Введите новое название для «<<1>>»:", 1)
SAS(SI_OSFP_DIALOG_DELETE_TAG_TITLE, "Удалить тег", 1)
SAS(SI_OSFP_DIALOG_DELETE_TAG_TEXT,  "Удалить тег «<<1>>»? Стили останутся в избранном.", 1)

-- Tooltips
SAS(SI_OSFP_TOOLTIP_TAGS,              "Теги: <<1>>", 1)
SAS(SI_OSFP_TOOLTIP_FAVORITE_UNTAGGED, "В избранном (без тегов)", 1)
SAS(SI_OSFP_TOOLTIP_BATCH_HINT,        "ЛКМ — выбрать / снять выбор", 1)

-- Profiles
SAS(SI_OSFP_DEFAULT_PROFILE_NAME,         "Основной профиль", 1)
SAS(SI_OSFP_PROFILE_BTN,                  "Профили", 1)
SAS(SI_OSFP_PROFILE_TOOLTIP,              "Текущий профиль: <<1>>", 1)
SAS(SI_OSFP_PROFILE_ITEM_ACTIVE,          "[x] <<1>> (<<2>>)", 1)
SAS(SI_OSFP_PROFILE_ITEM_INACTIVE,        "     <<1>> (<<2>>)", 1)
SAS(SI_OSFP_PROFILE_NEW_MENU,             "+ Новый пустой профиль...", 1)
SAS(SI_OSFP_PROFILE_DUPLICATE_MENU,       "+ Дублировать текущий профиль...", 1)
SAS(SI_OSFP_PROFILE_RENAME_MENU,          "Переименовать «<<1>>»...", 1)
SAS(SI_OSFP_PROFILE_DELETE_MENU,          "Удалить «<<1>>»", 1)
SAS(SI_OSFP_PROFILE_SAVE_DEFAULT_MENU,    "Сохранить в «<<1>>»...", 1)
SAS(SI_OSFP_PROFILE_RESTORE_BUILTIN_MENU, "Сбросить «<<1>>» к исходному пресету...", 1)
SAS(SI_OSFP_DIALOG_CREATE_PROFILE_TITLE,  "Новый профиль", 1)
SAS(SI_OSFP_DIALOG_CREATE_PROFILE_TEXT,   "Введите название нового профиля:", 1)
SAS(SI_OSFP_DIALOG_DUP_PROFILE_TITLE,     "Дублировать профиль", 1)
SAS(SI_OSFP_DIALOG_DUP_PROFILE_TEXT,      "Введите название копии «<<1>>»:", 1)
SAS(SI_OSFP_DIALOG_RENAME_PROFILE_TITLE,  "Переименовать профиль", 1)
SAS(SI_OSFP_DIALOG_RENAME_PROFILE_TEXT,   "Введите новое название для «<<1>>»:", 1)
SAS(SI_OSFP_DIALOG_DELETE_PROFILE_TITLE,  "Удалить профиль", 1)
SAS(SI_OSFP_DIALOG_DELETE_PROFILE_TEXT,   "Удалить профиль «<<1>>» и все его теги и избранное?", 1)
SAS(SI_OSFP_DIALOG_SAVE_DEFAULT_TITLE,    "Сохранить в основной профиль", 1)
SAS(SI_OSFP_DIALOG_SAVE_DEFAULT_TEXT,     "Перезаписать «<<2>>» копией «<<1>>»?", 1)
SAS(SI_OSFP_DIALOG_RESTORE_BUILTIN_TITLE, "Сбросить к исходному пресету", 1)
SAS(SI_OSFP_DIALOG_RESTORE_BUILTIN_TEXT,  "Перезаписать «<<1>>» встроенным исходным пресетом и загрузить его? Текущие изменения в «<<1>>» будут потеряны; остальные профили не затронуты.", 1)

-- Built-in preset tag names (localized)
SAS(SI_OSFP_PRESET_TAG_VFX,             "Эффекты", 1)
SAS(SI_OSFP_PRESET_TAG_MEME,            "Памятные и шуточные", 1)
SAS(SI_OSFP_PRESET_TAG_HIDDEN_SHEATHED, "Скрыто в ножнах", 1)
