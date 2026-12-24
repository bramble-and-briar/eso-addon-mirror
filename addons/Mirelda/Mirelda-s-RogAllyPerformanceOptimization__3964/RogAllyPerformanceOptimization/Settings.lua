-- Native gamepad options. All drafts belong to this panel alone.
local Rapo = RAPO_Handheld
local Output = Rapo.output
local Options = GAMEPAD_OPTIONS
local Panel = GAMEPAD_OPTIONS_PANEL_SCENE
if not Options or not Options.RegisterCustomCategory or not Panel or not GAMEPAD_SETTINGS_DATA then return end

-- The keybind strip, button captions, control states and confirmation buttons
-- use ESO's own strings. Only RAPO-specific content is translated here.
local translations = {
    en = {
        title = "RAPO Settings",
        enable = "Enable RAPO",
        enableHelp = "Automatically adjust graphics for smoother gameplay.\n\nTurning RAPO off stops adjustments immediately and leaves your current graphics settings in place. To enable RAPO again, turn this option on and select Apply. The UI will reload.",
        mode = "Performance Mode",
        mode45 = "Balances smooth gameplay and image quality. Recommended for the ROG Ally and Ally X with the Ryzen Z1 Extreme.",
        mode60 = "Targets a higher frame rate on more powerful devices. Try 45 FPS if the frame rate often drops in busy areas or large battles.",
        applyHelp = "Select Apply to save your choice and reload the UI. Leaving this menu without applying keeps your current mode.",
        periodic = "Periodic Stats in Chat",
        periodicHelp = "Show session stats in chat every 15 minutes. RAPO keeps tracking your stats if you turn this off.",
        status = "Status",
        stopped = "RAPO has stopped adjusting your graphics. Only your session and lifetime playtime totals continue to update.",
        different = "Some graphics settings differ from the startup profile.",
        region = "In Cyrodiil, automatic FSR upgrades and downgrades are paused. RAPO still adjusts View Distance and visual effects.",
        stats = "Play Statistics",
        active = "Active time", distribution = "FSR usage",
        total = "Play time", lock = "Low FPS lock", noStats = "No statistics available.",
        debug = "Debug Log",
        debugHelp = "Record RAPO activity for troubleshooting. Logging may affect performance.\n\nLogging stops when you reload the UI or log in again. If a change requires a reload, turn on logging afterwards.",
        clear = "Clear Debug Log",
        clearHelp = "Clear saved debug entries. Statistics and passive diagnostic reports are kept.",
        saved = "Saved entries  %d/%d",
        empty = "No saved debug entries.", unavailable = "The debug log is unavailable.",
        confirmClear = "Clear all saved debug entries? This cannot be undone.",
        confirmReset = "Restore RAPO's defaults? This enables RAPO, selects 45 FPS, turns on chat summaries every 15 minutes and reloads the UI.\n\nYour statistics, debug log and diagnostic reports are kept.",
    },
    de = {
        title = "RAPO-Einstellungen",
        enable = "RAPO aktivieren",
        enableHelp = "RAPO passt die Grafik automatisch an, damit das Spiel flüssiger läuft.\n\nWenn du RAPO ausschaltest, stoppt die Anpassung sofort. Deine aktuellen Grafikeinstellungen bleiben erhalten. Zum erneuten Aktivieren schaltest du RAPO ein und wählst „Anwenden“. Die Benutzeroberfläche wird neu geladen.",
        mode = "Leistungsmodus",
        mode45 = "Ausgewogenes Verhältnis zwischen Bildqualität und flüssigem Spiel. Empfohlen für ROG Ally und Ally X mit Ryzen Z1 Extreme.",
        mode60 = "Auf leistungsstärkeren Geräten zielt dieser Modus auf eine höhere Bildrate ab. Sinkt die Bildrate in belebten Gebieten oder großen Kämpfen häufig, probiere 45 FPS aus.",
        applyHelp = "Mit „Anwenden“ übernimmst du die Auswahl und lädst die Benutzeroberfläche neu. Verlässt du das Menü ohne Bestätigung, bleibt der bisherige Modus aktiv.",
        periodic = "Statistik alle 15 Minuten im Chat",
        periodicHelp = "Zeigt alle 15 Minuten die Sitzungsstatistik im Chat an. Auch ohne diese Meldungen wird die Statistik weitergeführt.",
        status = "Status",
        stopped = "RAPO passt die Grafik nicht mehr an.",
        different = "Einige Grafikeinstellungen weichen vom Startprofil ab.",
        region = "In Cyrodiil setzt RAPO die automatische Anpassung der FSR-Stufe an die Bildrate aus. Sichtweite und Effekte passt RAPO weiterhin automatisch an.",
        stats = "Spielstatistik",
        active = "Aktive Zeit", distribution = "FSR-Verteilung",
        total = "Spielzeit", lock = "Sperre bei niedrigen FPS", noStats = "Keine Statistik verfügbar.",
        debug = "Debug-Protokoll",
        debugHelp = "Zeichnet RAPO-Aktivitäten zur Fehlersuche auf. Das kann die Leistung beeinträchtigen.\n\nDie Aufzeichnung endet, wenn du die Benutzeroberfläche neu lädst oder dich erneut anmeldest. Erfordert eine Änderung ein Neuladen, aktiviere das Debug-Protokoll erst danach.",
        clear = "Debug-Protokoll löschen",
        clearHelp = "Löscht gespeicherte Protokolleinträge. Statistik und passive Diagnoseberichte bleiben erhalten.",
        saved = "Einträge  %d/%d",
        empty = "Keine Protokolleinträge vorhanden.", unavailable = "Das Debug-Protokoll ist nicht verfügbar.",
        confirmClear = "Alle Protokolleinträge löschen? Dies lässt sich nicht rückgängig machen.",
        confirmReset = "RAPO auf die Standardeinstellungen zurücksetzen? RAPO wird aktiviert, der Modus mit 45 FPS ausgewählt und die Zusammenfassung im Chat alle 15 Minuten eingeschaltet. Die Benutzeroberfläche wird neu geladen.\n\nSpielstatistik, Debug-Protokoll und Diagnoseberichte bleiben erhalten.",
    },
    fr = {
        title = "Paramètres de RAPO",
        enable = "Activer RAPO",
        enableHelp = "RAPO ajuste automatiquement les graphismes pour rendre le jeu plus fluide.\n\nSi vous désactivez RAPO, les ajustements cessent immédiatement et vos réglages graphiques actuels sont conservés. Pour réactiver RAPO, activez cette option puis choisissez « Appliquer ». L’interface sera rechargée.",
        mode = "Mode de performance",
        mode45 = "Offre un bon équilibre entre fluidité et qualité d’image. Recommandé pour les ROG Ally et Ally X équipées du Ryzen Z1 Extreme.",
        mode60 = "Vise une fréquence d’images plus élevée sur les appareils puissants. Essayez 45 FPS en cas de ralentissements fréquents dans les zones peuplées ou les grandes batailles.",
        applyHelp = "Choisissez « Appliquer » pour enregistrer votre choix et recharger l’interface. Si vous quittez ce menu sans appliquer le changement, vous gardez le mode actuel.",
        periodic = "Statistiques périodiques",
        periodicHelp = "Affiche les statistiques de la session dans la discussion toutes les 15 minutes. Si vous désactivez cette option, RAPO continue d’enregistrer vos statistiques.",
        status = "État de RAPO",
        stopped = "RAPO ne modifie plus les graphismes.",
        different = "Certains réglages graphiques diffèrent du profil de démarrage.",
        region = "En Cyrodiil, RAPO suspend l’ajustement automatique du FSR selon la fréquence d’images. La distance de vue et les effets visuels continuent de s’adapter.",
        stats = "Statistiques de jeu",
        active = "Durée active", distribution = "Répartition des modes FSR",
        total = "Temps de jeu", lock = "Verrouillage à faible fréquence d’images", noStats = "Aucune statistique disponible.",
        debug = "Journal de débogage",
        debugHelp = "Enregistre l’activité de RAPO pour faciliter le dépannage. Cela peut réduire les performances.\n\nL’enregistrement s’arrête au rechargement de l’interface ou à la reconnexion. Si un changement nécessite de recharger l’interface, attendez la fin du rechargement pour activer le journal.",
        clear = "Vider le journal",
        clearHelp = "Efface les entrées du journal de débogage. Les statistiques et les rapports de diagnostic passif sont conservés.",
        saved = "Entrées  %d/%d",
        empty = "Le journal est vide.", unavailable = "Le journal est indisponible.",
        confirmClear = "Effacer toutes les entrées du journal de débogage ? Cette action est irréversible.",
        confirmReset = "Rétablir les réglages par défaut de RAPO ? RAPO sera activé en mode 45 FPS et les résumés dans la discussion toutes les 15 minutes seront réactivés. L’interface sera rechargée.\n\nVos statistiques, le journal de débogage et les rapports de diagnostic seront conservés.",
    },
    es = {
        title = "Ajustes de RAPO",
        enable = "Activar RAPO",
        enableHelp = "RAPO ajusta los gráficos automáticamente para que juegues con más fluidez.\n\nSi desactivas RAPO, deja de ajustarlos de inmediato. Se conservan los ajustes gráficos actuales y puedes modificarlos. Para reactivar RAPO, marca esta opción y elige «Aplicar». Se recargará la interfaz.",
        mode = "Modo de rendimiento",
        mode45 = "Equilibra la fluidez y la calidad de imagen. Recomendado para ROG Ally y Ally X con Ryzen Z1 Extreme.",
        mode60 = "El objetivo es alcanzar una tasa de fotogramas más alta en dispositivos más potentes. Si los FPS bajan a menudo en zonas concurridas o en grandes batallas, prueba el modo de 45 FPS.",
        applyHelp = "Elige «Aplicar» para guardar tu selección y recargar la interfaz. Si sales del menú sin aplicar el cambio, se mantendrá el modo actual.",
        periodic = "Estadísticas periódicas en el chat",
        periodicHelp = "Muestra las estadísticas de la sesión en el chat cada 15 minutos. Se siguen registrando aunque desactives los avisos.",
        status = "Estado de RAPO",
        stopped = "RAPO ha dejado de ajustar los gráficos.",
        different = "Algunos ajustes gráficos difieren del perfil de inicio.",
        region = "En Cyrodiil, RAPO no sube ni baja automáticamente la calidad del FSR. Sigue ajustando la distancia de visión y los efectos visuales.",
        stats = "Estadísticas de juego",
        active = "Tiempo activo", distribution = "Distribución del tiempo por modo FSR",
        total = "Tiempo de juego", lock = "Bloqueo por FPS bajos", noStats = "No hay estadísticas disponibles.",
        debug = "Registro de depuración",
        debugHelp = "Registra la actividad de RAPO para detectar problemas. Puede afectar al rendimiento.\n\nEl registro se desactiva al recargar la interfaz o volver a iniciar sesión. Si debes recargar la interfaz, activa el registro después.",
        clear = "Vaciar el registro de depuración",
        clearHelp = "Borra todas las entradas guardadas del registro de depuración. Se conservan las estadísticas y los informes de diagnóstico pasivo.",
        saved = "Entradas guardadas  %d/%d",
        empty = "El registro está vacío.", unavailable = "El registro no está disponible.",
        confirmClear = "¿Borrar todas las entradas del registro de depuración? Esta acción no se puede deshacer.",
        confirmReset = "¿Restablecer los ajustes predeterminados de RAPO? Se activará RAPO en el modo de 45 FPS, se habilitarán los resúmenes en el chat cada 15 minutos y se recargará la interfaz.\n\nSe conservarán las estadísticas, el registro de depuración y los informes de diagnóstico pasivo.",
    },
    ru = {
        title = "Настройки RAPO",
        enable = "Включить RAPO",
        enableHelp = "RAPO автоматически подбирает настройки графики для более плавной игры.\n\nЕсли отключить RAPO, регулировка сразу прекратится. Текущие настройки графики сохранятся. Чтобы снова включить RAPO, отметьте этот пункт и нажмите «Применить». Интерфейс перезагрузится.",
        mode = "Режим производительности",
        mode45 = "Баланс между плавностью игры и качеством изображения. Рекомендуется для ROG Ally и Ally X с Ryzen Z1 Extreme.",
        mode60 = "Режим рассчитан на более высокую частоту кадров на мощных устройствах. Если в людных местах или в крупных сражениях часто падает частота кадров, попробуйте режим 45 FPS.",
        applyHelp = "Нажмите «Применить», чтобы сохранить выбор и перезагрузить интерфейс. Если выйти из меню без применения изменений, сохранится текущий режим.",
        periodic = "Сводки в чате каждые 15 минут",
        periodicHelp = "Показывает статистику сеанса в чате каждые 15 минут. При отключении сообщений сбор статистики продолжается.",
        status = "Состояние RAPO",
        stopped = "RAPO больше не меняет настройки графики.",
        different = "Некоторые настройки графики отличаются от заданных в профиле запуска.",
        region = "В Сиродиле RAPO не повышает и не снижает качество FSR автоматически, но по-прежнему регулирует дальность прорисовки и визуальные эффекты.",
        stats = "Игровая статистика",
        active = "Активное время", distribution = "Доля времени в каждом режиме FSR",
        total = "Время игры", lock = "Блокировка при низком FPS", noStats = "Нет данных статистики.",
        debug = "Журнал отладки",
        debugHelp = "Записывает действия RAPO для поиска ошибок. Запись может снизить производительность.\n\nПри перезагрузке интерфейса или повторном входе в игру запись отключается. Если изменение настроек требует перезагрузки интерфейса, включите запись после неё.",
        clear = "Очистить журнал отладки",
        clearHelp = "Удаляет записи журнала отладки. Статистика и отчёты пассивной диагностики сохраняются.",
        saved = "Записи  %d/%d",
        empty = "Журнал пуст.", unavailable = "Журнал недоступен.",
        confirmClear = "Удалить все записи журнала отладки? Это действие нельзя отменить.",
        confirmReset = "Восстановить настройки RAPO по умолчанию? RAPO включится в режиме 45 FPS, а сводки в чате будут появляться каждые 15 минут. Интерфейс перезагрузится.\n\nСтатистика, журнал отладки и отчёты диагностики сохранятся.",
    },
    jp = {
        title = "RAPO 設定",
        enable = "RAPOを有効にする",
        enableHelp = "快適にプレイできるよう、グラフィック設定を自動で調整します。\n\nオフにすると調整はすぐに停止し、現在の設定が維持されます。再び有効にするには、この項目をオンにして「適用する」を選んでください。UIが再読み込みされます。",
        mode = "パフォーマンスモード",
        mode45 = "滑らかさと画質のバランスを重視します。Ryzen Z1 Extreme搭載のROG AllyおよびAlly Xにおすすめです。",
        mode60 = "性能に余裕のある端末で高いフレームレートを目指します。混雑した場所や大規模な戦闘で頻繁にFPSが低下する場合は、45 FPSをお試しください。",
        applyHelp = "「適用する」を選ぶとUIが再読み込みされ、変更が反映されます。適用せずにメニューを閉じると、現在のモードが維持されます。",
        periodic = "統計の定期通知",
        periodicHelp = "15分ごとに今回のプレイ統計をチャットに表示します。通知をオフにしても統計の記録は続きます。",
        status = "動作状況",
        stopped = "RAPOによる画質の自動調整は停止しています。",
        different = "一部の画質設定が起動時の設定と異なります。",
        region = "シロディールでは、FPSに応じたFSRの自動切り替えを一時停止しています。「視野の範囲」と視覚効果は引き続き自動で調整します。",
        stats = "プレイ統計",
        active = "有効時間", distribution = "FSRモード別の使用割合",
        total = "プレイ時間", lock = "低FPS時の画質制限", noStats = "統計情報がありません。",
        debug = "デバッグログ",
        debugHelp = "問題の原因を調べるためにRAPOの動作を記録します。パフォーマンスに影響する場合があります。\n\nUIの再読み込みや再ログインで記録がオフになります。再読み込みが必要な場合は、その後で記録をオンにしてください。",
        clear = "デバッグログを消去",
        clearHelp = "保存済みのデバッグログを消去します。プレイ統計と自動診断レポートは保持されます。",
        saved = "保存件数　%d/%d",
        empty = "保存済みのログはありません。", unavailable = "ログを取得できません。",
        confirmClear = "保存済みのデバッグログをすべて消去しますか？ この操作は取り消せません。",
        confirmReset = "RAPOの設定を初期値に戻しますか？ RAPOを有効にし、パフォーマンスモードを45 FPSに設定します。15分ごとの統計通知もオンになり、UIが再読み込みされます。\n\nプレイ統計、デバッグログ、診断レポートは保持されます。",
    },
    zh = {
        title = "RAPO 设置",
        enable = "启用 RAPO",
        enableHelp = "根据游戏运行情况自动调整画面设置，让游戏更流畅。\n\n停用后将保留当前画面设置，你可以自行调整。重新启用时，请选择“应用”并重新加载界面。",
        mode = "性能模式",
        mode45 = "在流畅度和画质之间取得平衡。推荐搭载 AMD Ryzen Z1 Extreme 的 ROG Ally 和 ROG Ally X 使用。",
        mode60 = "提供更高的目标帧率，适合性能更充裕的设备。如果在人群密集的区域或大型战斗中经常掉帧，建议使用 45 FPS 模式。",
        applyHelp = "应用更改后将重新加载界面。",
        periodic = "定期统计通知",
        periodicHelp = "每隔 15 分钟在聊天窗口中显示本次游戏的统计信息。关闭后仍会继续记录游戏统计。",
        status = "运行状态",
        stopped = "RAPO 已停止自动调整画面设置。",
        different = "部分画面设置与启动配置不同。",
        region = "西罗帝尔内暂停 FSR 自动升降档，视距和特效仍会自动调节。",
        stats = "游戏统计",
        active = "有效时间", distribution = "FSR 档位分布",
        total = "游戏时间", lock = "低帧率锁定", noStats = "暂无游戏统计。",
        debug = "调试日志",
        debugHelp = "记录 RAPO 的运行情况，以帮助排查问题。\n\n启用后可能产生额外的性能开销。\n\n重新加载界面或重新登录后将自动关闭。如果更改的设置需要重新加载界面，请在加载完成后再启用调试日志。",
        clear = "清除调试日志",
        clearHelp = "清除所有已保存的调试日志。不会影响游戏统计及被动诊断报告。",
        saved = "已保存记录　%d/%d",
        empty = "暂无调试日志。", unavailable = "暂时无法读取调试日志。",
        confirmClear = "确定要清除所有已保存的调试日志吗？此操作无法撤销。",
        confirmReset = "确定要将 RAPO 恢复至默认设置吗？\n\nRAPO 将启用 45 FPS 模式和定期统计通知，并重新加载界面。\n\n已保存的游戏统计、调试日志和被动诊断报告将保留。",
    },
}

local ok, client = pcall(GetCVar, "language.2")
local text = ok and translations[client == "ja" and "jp" or client] or translations.en
local labels = Rapo.labels or {
    names = { "Performance", "Balanced", "Quality", "Ultra Quality", [0] = "Off" },
    unknown = "Unknown", current = "Current FSR", cyrodiil = "Cyrodiil",
    session = "Session", lifetime = "Lifetime", old = "Old", syncView = "View Distance", syncAlly = "Show Additional Ally Effects",
    syncDistortion = "Distortion", syncRays = "Sunlight Rays", syncPending = "pending", syncFailed = "failed",
    syncAudit = "Startup settings: %d/%d match.",
}
local Log = Rapo.debugLog
local modes = { "45fps", "60fps" }
local captions = { "45 FPS", "60 FPS" }
local function modeIndex(mode)
    return mode == modes[1] and 1 or 2
end

-- Build the information panel only when ESO requests the selected item.
-- Status describes the running profile even when another mode is previewed.
local function statusHelp()
    local lines = {
        "RAPO " .. Rapo.version,
        text.status .. "  " .. GetString(Rapo.enabled and SI_ADDONLOADSTATE2 or SI_ADDONLOADSTATE3),
    }
    if not Rapo.enabled then return table.concat(lines, "\n") .. "\n\n" .. text.stopped end
    local s = Rapo.graphics.snapshot()
    local function field(label, key, value)
        local state = s.states[key]
        local note = state and (" (" .. (state == "pending" and labels.syncPending or labels.syncFailed) .. ")") or ""
        lines[#lines + 1] = label .. "  " .. (value or labels.unknown) .. note
    end
    local function toggle(value)
        return value == "1" and GetString(SI_CHECK_BUTTON_ON) or value == "0" and GetString(SI_CHECK_BUTTON_OFF)
    end
    lines[#lines + 1] = text.mode .. "  " .. captions[modeIndex(Rapo.activeMode)] .. "\n"
    field(labels.current, "fsr", labels.names[tonumber(s.fsr)])
    field(labels.syncView, "view", s.view and math.floor(s.view + 0.5))
    field(labels.syncAlly, "ally", toggle(s.ally))
    field(labels.syncDistortion, "distortion", toggle(s.distortion))
    field(labels.syncRays, "rays", toggle(s.rays))
    lines[#lines + 1] = "\n" .. string.format(labels.syncAudit, s.count - s.differences, s.count)
    if s.differences > 0 then lines[#lines + 1] = text.different end
    if Rapo.isInCyrodiil() then lines[#lines + 1] = "\n" .. text.region end
    return table.concat(lines, "\n")
end

local function duration(ms)
    local minutes = math.floor(ms / 60000)
    return string.format("%d:%02dh", math.floor(minutes / 60), minutes % 60)
end

local function statisticsHelp()
    local s = Rapo.statistics.snapshot and Rapo.statistics.snapshot()
    if not s then return text.noStats end
    local lines = {
        text.mode .. "  " .. captions[modeIndex(Rapo.activeMode)],
        labels.current .. "  " .. (labels.names[tonumber(s.fsr)] or labels.unknown),
    }
    local function add(label, bucket)
        local active, times = bucket.activeTimeMs, bucket.fsrTimeMs
        local lock = active > 0 and string.format("%.1f%%", bucket.lockTimeMs / active * 100) or "0%"
        lines[#lines + 1] = "\n" .. ZO_SELECTED_TEXT:Colorize(label)
        if bucket.totalTimeMs then lines[#lines + 1] = text.total .. "  " .. duration(bucket.totalTimeMs) end
        lines[#lines + 1] = text.active .. "  " .. duration(active)
        if (bucket.cyrodiilTimeMs or 0) > 0 then
            lines[#lines + 1] = labels.cyrodiil .. "  " .. duration(bucket.cyrodiilTimeMs)
        end
        lines[#lines + 1] = text.lock .. "  " .. lock
        local total = bucket == s.old and active or times["1"] + times["2"] + times["3"] + times["4"]
        local shares = {}
        for code = 4, 1, -1 do
            local ms = times[tostring(code)]
            if total > 0 and ms > 0 then
                shares[#shares + 1] = string.format("%s %.0f%%", labels.names[code], ms / total * 100)
            end
        end
        if #shares > 0 then
            lines[#lines + 1] = text.distribution
            for i = 1, #shares, 2 do
                lines[#lines + 1] = table.concat(shares, "  ·  ", i, math.min(i + 1, #shares))
            end
        end
    end
    add(labels.session, s.session)
    add(labels.lifetime, s.lifetime)
    if s.old then add(labels.old, s.old) end
    return table.concat(lines, "\n")
end

local function logHelp()
    if not Log then return text.unavailable end
    local _, count, limit = Log.snapshot()
    local summary = text.clearHelp .. "\n\n" .. string.format(text.saved, count, limit)
    return count > 0 and summary or summary .. "\n" .. text.empty
end


-- A pending restart owns its periodic choice. Active sessions save changes
-- immediately. Debug is always session-local, including before a reload.
local panelId = 9251
while GAMEPAD_SETTINGS_DATA[panelId] or ZO_SharedOptions_SettingsData[panelId] do panelId = panelId + 1 end
local draft
local listeners = {}
local function current()
    return draft and Options.currentCategory == panelId and not Rapo.reloadPending
        and SCENE_MANAGER:IsShowing("gamepad_options_panel")
end

local function enabled()
    return Rapo.enabled or (draft ~= nil and draft.start)
end

local function mode()
    return draft and draft.mode or Rapo.activeMode
end

local function needsApply()
    return draft.start or draft.mode ~= Rapo.activeMode
end

local function refresh(rebuild, owner)
    if owner ~= draft or not current() then return end
    Options.settingsNeedApply = needsApply()
    if rebuild then Options:OnOptionWithDependenciesChanged() end
    Options:OnSelectionChanged(Options.optionsList)
    Options:RefreshKeybinds()
end

local function setEnabled(checked)
    draft.start = checked and not Rapo.enabled
    draft.mode = Rapo.activeMode
    draft.periodic = Rapo.saved.periodic
    draft.debug = false
    if not checked and Rapo.enabled then Rapo.disable() end
end

local function periodic()
    if draft and draft.start then return draft.periodic end
    return Rapo.saved.periodic
end

local function setPeriodic(checked)
    if draft.start then draft.periodic = checked return end
    if checked and not Rapo.saved.periodic then
        -- Settle a deadline crossed between FPS updates while chat is still muted.
        local owner = draft
        Rapo.statistics.flush()
        if owner ~= draft or not current() or not Rapo.enabled then return end
        Rapo.statistics.reportIfDue()
    end
    Rapo.saved.periodic = checked
end

local function debugEnabled()
    if draft and draft.start then return draft.debug end
    return Log ~= nil and Log.snapshot()
end

local function setDebug(checked)
    -- A slash command may have changed the logger since this row was drawn.
    if draft.start then draft.debug = checked
    else Output.toggleDebug(true) end
end

local function canClear()
    if not Log then return false end
    local _, count = Log.snapshot()
    return count > 0
end

-- Use ESO's checkbox widget without passing add-on data to the global
-- SetSetting path (which is invoked even with a SetSettingOverride).
local function checkbox(name, help, get, set, available)
    local function onToggle(_, checked)
        if current() and (not available or available()) then
            local owner = draft
            set(checked)
            refresh(true, owner)
        end
    end
    return {
        controlType = OPTIONS_CHECKBOX, text = name, tooltipText = help,
        gamepadIsEnabledCallback = available, GetSettingOverride = get,
        onInitializeFunction = function(control)
            local button = control:GetNamedChild("Checkbox")
            ZO_CheckButton_SetToggleFunction(button, onToggle)
            listeners[button] = onToggle
        end,
    }
end

local function selectMode(selected, previous, rebuilding)
    if current() and enabled() and previous and not rebuilding then
        draft.mode = selected.value
        refresh(false, draft)
        SCREEN_NARRATION_MANAGER:QueueParametricListEntry(Options.optionsList)
    end
end

local function setupMode(control, selected)
    control:GetNamedChild("Name"):SetText(text.mode)
    ZO_Options_SetupScrollList(control, selected)
    local list = control.horizontalListObject
    list:SetSelectedDataIndex(modeIndex(mode()), true, true)
    if not control.data.enabled then
        local label = list:GetCenterControl()
        label:SetText(GetString(SI_CHECK_BUTTON_DISABLED))
        label:SetColor(ZO_DISABLED_TEXT:UnpackRGBA())
    end
    list:SetOnSelectedDataChangedCallback(selectMode)
    listeners[list] = selectMode
end

local function modeHelp()
    local description = mode() == modes[1] and text.mode45 or text.mode60
    return description .. "\n\n" .. text.applyHelp
end

-- A confirmation belongs to one visit. Closing the scene invalidates it.
local function confirmation(name, title, prompt, confirm)
    ZO_Dialogs_RegisterCustomDialog(name, {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = title },
        mainText = { text = prompt },
        buttons = {
            {
                text = SI_DIALOG_CONFIRM,
                callback = function(dialog)
                    if current() and dialog.data == draft then confirm() end
                end,
            },
            { text = SI_DIALOG_CANCEL },
        },
    })
    return function()
        if current() then ZO_Dialogs_ShowGamepadDialog(name, draft) end
    end
end

local requestClear = confirmation("RAPO_CLEAR_DEBUG_LOG", text.clear, text.confirmClear, function()
    local owner = draft
    if canClear() then Log.clear() end
    refresh(true, owner)
end)

-- OPTIONS_CUSTOM borrows a native label template without advertising a
-- primary action. Only the final operation gets an actual Select binding.
local function information(name, help)
    return {
        controlType = OPTIONS_CUSTOM, customControlType = OPTIONS_INVOKE_CALLBACK,
        text = name, gamepadTextOverride = name, tooltipText = help,
    }
end

local rows = {
    checkbox(text.enable, text.enableHelp, enabled, setEnabled),
    {
        controlType = OPTIONS_CUSTOM, customControlType = OPTIONS_HORIZONTAL_SCROLL_LIST,
        text = text.mode, tooltipText = modeHelp, valid = modes, itemText = captions,
        gamepadIsEnabledCallback = enabled, customSetupFunction = setupMode,
    },
    checkbox(text.periodic, text.periodicHelp, periodic, setPeriodic, enabled),
    information(text.status, statusHelp),
    information(text.stats, statisticsHelp),
    checkbox(text.debug, Log and text.debugHelp or text.unavailable, debugEnabled, setDebug,
        function() return Log ~= nil and enabled() end),
    {
        controlType = OPTIONS_INVOKE_CALLBACK, text = text.clear, tooltipText = logHelp,
        gamepadIsEnabledCallback = canClear,
        callback = function() if canClear() then requestClear() end end,
    },
}


-- Keep the console defaults and global ApplySettings out of this panel.
-- Restore just the two callbacks we installed when the panel closes.
local shortcuts = {
    UI_SHORTCUT_SECONDARY = confirmation("RAPO_RESET_SETTINGS", SI_OPTIONS_RESET_TITLE, text.confirmReset, function()
        Rapo.applySettings(nil, nil, true)
    end),
    UI_SHORTCUT_TERTIARY = function()
        if current() and needsApply() then Rapo.applySettings(draft.mode, periodic(), false) end
    end,
}

Panel:RegisterCallback("StateChange", function(_, state)
    if state == SCENE_SHOWING and Options.currentCategory == panelId then
        draft = { mode = Rapo.activeMode, start = false, original = {}, apply = Options.settingsNeedApply }
        for _, button in ipairs(Options.keybindStripDescriptor) do
            local callback = shortcuts[button.keybind]
            if callback then
                draft.original[button] = button.callback
                button.callback = callback
            end
        end
    elseif state == SCENE_HIDDEN and draft then
        for button, original in pairs(draft.original) do
            if button.callback == shortcuts[button.keybind] then button.callback = original end
        end
        for widget, listener in pairs(listeners) do
            if widget.toggleFunction == listener then ZO_CheckButton_SetToggleFunction(widget, nil)
            elseif widget.onSelectedDataChangedCallback == listener then widget:SetOnSelectedDataChangedCallback(nil) end
            listeners[widget] = nil
        end
        if Options.currentCategory == panelId then Options.settingsNeedApply = draft.apply end
        draft = nil
    end
end)

for i, row in ipairs(rows) do
    row.panel, row.system, row.settingId = panelId, SETTING_TYPE_CUSTOM, i
    row.excludeFromResetToDefault = true
end
GAMEPAD_SETTINGS_DATA[panelId] = rows
ZO_SharedOptions.AddTableToPanel(panelId, { [SETTING_TYPE_CUSTOM] = rows })
-- Match GamePad Helper's acronym color without changing localized word order.
local categoryTitle = text.title:gsub("RAPO", "|c3399FFRAPO|r", 1)
ZO_CreateStringId("SI_SETTINGSYSTEMPANEL" .. panelId, categoryTitle)
local category = ZO_GamepadEntryData:New(categoryTitle, "EsoUI/Art/Options/Gamepad/gp_options_video.dds")
category.panelId = panelId
category.sortOrder = 107
category:SetIconTintOnSelection(true)
category.visible = function() return Rapo.saved ~= nil end
category.callback = function()
    Options:SetCategory(panelId)
    SCENE_MANAGER:Push("gamepad_options_panel")
end
Options:RegisterCustomCategory(category)
