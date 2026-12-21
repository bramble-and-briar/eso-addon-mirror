local strings = {
    -- Settings Menu
    SI_AIF_PANEL_NAME             = "Ability Icons Framework",
    SI_AIF_PANEL_DESC             = "Фреймворк для настройки иконок способностей и боевого интерфейса.",
    SI_AIF_SETTINGS_HEADER        = "Настройки",
    SI_AIF_GLOBAL_SETTINGS        = "Одинаковые настройки для всех персонажей",
    SI_AIF_GLOBAL_SETTINGS_WARN   = "При переключении текущие настройки чарописи, базовых иконок и разрешения будут скопированы в целевой профиль.",
    SI_AIF_SCRIBING_ICONS         = "Использовать особые иконки чарописи",
    SI_AIF_BASE_GAME_ICONS        = "Заменять иконки базовой игры",
    SI_AIF_RESOLUTION             = "Разрешение иконок базовой игры",
    SI_AIF_RESOLUTION_TIP         = "Разрешение текстур для стандартных иконок",
    SI_AIF_RESOLUTION_WARN        = "Требуется /reloadui для применения изменений",
    SI_AIF_RELOAD_UI              = "Перезагрузить интерфейс",
    SI_AIF_PACK_ORDER_SUBMENU     = "Порядок загрузки наборов иконок",
    SI_AIF_PACK_PRIORITY          = "Приоритет наборов иконок",

    -- Slash Commands & Chat
    SI_AIF_COMMANDS_HEADER        = "Доступные команды:",
    SI_AIF_COMMAND_DETAILS        = "  /aif details <ячейка 3-8> [1 для запасной панели]",
    SI_AIF_COMMAND_ICONS          = "  /aif icons <ячейка 3-8> [1 для запасной панели]",
    SI_AIF_COMMAND_VARS           = "  /aif vars (просмотр сохраненных переменных)",
    SI_AIF_COMMAND_SETTINGS       = "  /aifgb (открыть меню настроек)",
    SI_AIF_SLOT_EMPTY             = "Ячейка <<1>> (панель <<2>>) пуста.",
    SI_AIF_SLOT_REDIRECT_NONE     = "  Перенаправлено на: (нет)",
}

for stringId, stringValue in pairs(strings) do
    SafeAddString(_G[stringId], stringValue, 1)
end
