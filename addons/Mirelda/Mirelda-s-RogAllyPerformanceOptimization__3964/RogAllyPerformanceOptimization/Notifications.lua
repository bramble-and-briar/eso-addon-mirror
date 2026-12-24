-- Account-wide, dismissible gamepad news. Only the provider added below
-- owns the RAPO row. Other providers keep the native manager unchanged.
local Rapo = RAPO_Handheld
if not ZO_NotificationProvider or not ZO_GamepadEntryData then return end
local Output = Rapo.output

-- Each %s is the localized path to the gamepad settings page.
local text = {
    en = {
        menu = "RAPO Settings", separator = " > ",
        installed = "RAPO installed successfully",
        intro = "RAPO is enabled by default. It automatically adjusts your graphics as you play to balance performance and image quality."
            .. "\n\nThe default 45 FPS mode is recommended for the ROG Ally and Ally X with the Ryzen Z1 Extreme. If you have a more powerful device, you can also try 60 FPS mode."
            .. "\n\nIn the gamepad menu, open %s to switch performance modes, view your play statistics or change other settings."
            .. "\n\nNo additional setup is needed to start playing.",
        updated = "RAPO updated successfully",
    },
    de = {
        menu = "RAPO-Einstellungen", separator = " > ",
        installed = "RAPO wurde erfolgreich installiert",
        intro = "RAPO ist aktiv und passt die Grafik beim Spielen automatisch an, damit das Spiel flüssig läuft und gut aussieht."
            .. "\n\nFür ROG Ally und Ally X mit Ryzen Z1 Extreme empfehlen wir den voreingestellten Modus mit 45 FPS. Auf leistungsstärkeren Geräten kannst du auch den Modus mit 60 FPS ausprobieren."
            .. "\n\nUnter „%s“ kannst du den Leistungsmodus wechseln, deine Spielstatistik einsehen und weitere Einstellungen ändern."
            .. "\n\nDu kannst ohne weitere Einstellungen direkt losspielen.",
        updated = "RAPO wurde erfolgreich aktualisiert",
    },
    fr = {
        menu = "Paramètres de RAPO", separator = " > ",
        installed = "RAPO a été installé avec succès",
        intro = "RAPO est activé. Pendant que vous jouez, il ajuste automatiquement les graphismes pour concilier fluidité et qualité d’image."
            .. "\n\nLe mode 45 FPS, sélectionné par défaut, est recommandé pour les consoles ROG Ally et Ally X équipées du Ryzen Z1 Extreme. Sur un appareil plus puissant, vous pouvez aussi essayer le mode 60 FPS."
            .. "\n\nDans « %s », vous pouvez changer de mode de performance, consulter vos statistiques de jeu et modifier les autres réglages."
            .. "\n\nVous pouvez commencer à jouer sans rien configurer de plus.",
        updated = "RAPO a été mis à jour avec succès",
    },
    es = {
        menu = "Ajustes de RAPO", separator = " > ",
        installed = "RAPO se ha instalado correctamente",
        intro = "RAPO está activado. Mientras juegas, ajustará los gráficos automáticamente para equilibrar la fluidez y la calidad de imagen."
            .. "\n\nEl modo predeterminado de 45 FPS es el recomendado para las ROG Ally y Ally X con Ryzen Z1 Extreme. Si tienes un dispositivo más potente, también puedes probar el modo de 60 FPS."
            .. "\n\nEn «%s» puedes cambiar el modo de rendimiento, consultar tus estadísticas de juego y modificar otros ajustes."
            .. "\n\nPuedes empezar a jugar sin configurar nada más.",
        updated = "RAPO se ha actualizado correctamente",
    },
    ru = {
        menu = "Настройки RAPO", separator = " > ",
        installed = "RAPO успешно установлен",
        intro = "RAPO включён. Во время игры он автоматически подбирает настройки графики, чтобы сохранить баланс между производительностью и качеством изображения."
            .. "\n\nПо умолчанию выбран режим 45 FPS. Он рекомендуется для ROG Ally и Ally X с процессором Ryzen Z1 Extreme. На более мощном устройстве можно попробовать режим 60 FPS."
            .. "\n\nВ разделе «%s» можно сменить режим производительности, посмотреть игровую статистику и изменить другие параметры."
            .. "\n\nМожно сразу начать играть без дополнительной настройки.",
        updated = "RAPO успешно обновлён",
    },
    jp = {
        menu = "RAPO 設定", separator = " → ",
        installed = "RAPOのインストールが完了しました",
        intro = "RAPOが有効になりました。動きの滑らかさと画質のバランスを保つため、プレイ中はグラフィック設定を自動で調整します。"
            .. "\n\nRyzen Z1 Extreme搭載のROG AllyとAlly Xには、初期設定の45 FPSモードがおすすめです。より高性能な機種では60 FPSモードもお試しいただけます。"
            .. "\n\nゲームパッドモードで「%s」を開くと、パフォーマンスモードの切り替えやプレイ統計の確認、その他の設定の変更ができます。"
            .. "\n\n追加の設定をせずに、そのままプレイを始められます。",
        updated = "RAPOのアップデートが完了しました",
    },
    zh = {
        menu = "RAPO 设置", separator = " → ",
        installed = "安装成功",
        intro = "RAPO 已启用，将在游戏过程中自动调整画面设置，兼顾游戏流畅度与画面质量。"
            .. "\n\n默认使用 45 FPS 模式，推荐搭载 Ryzen Z1 Extreme 的 ROG Ally 和 Ally X 使用。性能更强的设备也可以尝试 60 FPS 模式。"
            .. "\n\n你可以前往「%s」切换性能模式、查看游戏统计及修改其他设置。"
            .. "\n\n无需额外设置即可开始游戏。",
        updated = "更新成功",
    },
}

-- Retain the 2.0.0 highlights in 2.0.1, including for upgrades from 1.22.
local changes = {
    en = "What's new\n"
        .. "\n• You can now switch performance modes, check RAPO's status and turn the addon on or off from the gamepad settings menu."
        .. "\n• Redesigned how RAPO adjusts View Distance, visual effects and FSR as your frame rate changes."
        .. "\n• In Cyrodiil, RAPO pauses automatic FSR upgrades and downgrades to reduce stuttering during battles."
        .. "\n• Improved play statistics and the summaries you receive in chat every 15 minutes."
        .. "\n• RAPO now supports seven languages."
        .. "\n• Improved debug logging and diagnostics."
        .. "\n\nYou can review and change RAPO's settings under %s.",
    de = "Was ist neu?\n"
        .. "\n• In den neuen RAPO-Einstellungen im Controller-Modus kannst du den Leistungsmodus wechseln, den Status von RAPO prüfen und das Add-on ein- oder ausschalten."
        .. "\n• Die automatische Anpassung von Sichtweite, Grafikeffekten und FSR an die Bildrate wurde überarbeitet."
        .. "\n• In Cyrodiil setzt RAPO die automatische Anpassung der FSR-Stufe an die Bildrate aus, um Ruckler im Kampf zu reduzieren."
        .. "\n• Die Spielstatistik und die Zusammenfassungen im Chat, die alle 15 Minuten erscheinen, wurden verbessert."
        .. "\n• RAPO ist jetzt in sieben Sprachen verfügbar."
        .. "\n• Die Debug-Protokollierung und die Diagnose wurden verbessert."
        .. "\n\nUnter „%s“ kannst du die Einstellungen des Add-ons einsehen und ändern.",
    fr = "Nouveautés\n"
        .. "\n• Le nouveau menu de réglages en mode manette vous permet de changer de mode de performance, de consulter l’état de RAPO et d’activer ou de désactiver l’extension."
        .. "\n• Le réglage automatique de la distance de vue, des effets visuels et du FSR en fonction de la fréquence d’images a été revu."
        .. "\n• En Cyrodiil, RAPO suspend l’ajustement automatique du FSR selon la fréquence d’images pour limiter les saccades en combat."
        .. "\n• Les statistiques de jeu et les résumés affichés dans la discussion toutes les 15 minutes ont été améliorés."
        .. "\n• RAPO est désormais disponible en sept langues."
        .. "\n• Le journal de débogage et les outils de diagnostic ont été améliorés."
        .. "\n\nVous pouvez consulter et modifier les paramètres de l’extension dans « %s ».",
    es = "Novedades\n"
        .. "\n• Si juegas con mando, el nuevo menú de ajustes te permite cambiar el modo de rendimiento, consultar el estado de RAPO y activar o desactivar el complemento."
        .. "\n• Se ha rediseñado la forma en que RAPO ajusta automáticamente la distancia de visión, los efectos visuales y el FSR según varían los FPS."
        .. "\n• En Cyrodiil, RAPO deja de subir o bajar automáticamente la calidad del FSR para reducir los tirones que causan estos cambios durante los combates."
        .. "\n• Se han mejorado las estadísticas de juego y los resúmenes que aparecen en el chat cada 15 minutos."
        .. "\n• RAPO ya está disponible en siete idiomas."
        .. "\n• Se han mejorado el registro de depuración y el diagnóstico."
        .. "\n\nPuedes consultar y modificar los ajustes del complemento en «%s».",
    ru = "Что нового\n"
        .. "\n• В режиме геймпада появилось меню настроек RAPO. В нём можно менять режим производительности, проверять состояние RAPO, включать и отключать его."
        .. "\n• Переработана автоматическая настройка дальности прорисовки, визуальных эффектов и FSR в зависимости от частоты кадров."
        .. "\n• В Сиродиле RAPO приостанавливает автоматическое повышение и снижение качества FSR, чтобы уменьшить рывки изображения в бою."
        .. "\n• Улучшены игровая статистика и сводки, которые появляются в чате каждые 15 минут."
        .. "\n• Теперь RAPO доступен на семи языках."
        .. "\n• Улучшена работа журнала отладки и средств диагностики."
        .. "\n\nПосмотреть и изменить настройки дополнения можно в разделе «%s».",
    jp = "更新内容\n"
        .. "\n• ゲームパッド用の設定メニューを追加しました。パフォーマンスモードの変更、動作状況の確認、RAPOの有効・無効の切り替えができます。"
        .. "\n• FPSに応じて「視野の範囲」、視覚効果、FSRを自動で調整する仕組みを見直しました。"
        .. "\n• シロディールでは、戦闘中のカクつきを抑えるため、FPSに応じたFSRの自動切り替えを一時停止します。"
        .. "\n• プレイ統計と、15分ごとにチャットに表示される統計の概要を見やすくしました。"
        .. "\n• 7言語に対応しました。"
        .. "\n• デバッグログと診断機能を改善しました。"
        .. "\n\n「%s」でアドオンの設定を確認・変更できます。",
    zh = "更新内容\n"
        .. "\n• 新增手柄设置菜单，支持切换性能模式、查看运行状态及启用或停用 RAPO。"
        .. "\n• 重新设计视距、特效及 FSR 的自动调节机制。"
        .. "\n• 改进西罗帝尔内的性能调节策略，减少 FSR 切换造成的卡顿。"
        .. "\n• 改进游戏统计及定期统计通告。"
        .. "\n• 完善多语言支持。"
        .. "\n• 改进调试日志及问题诊断功能。"
        .. "\n\n你可以前往「%s」查看及修改插件设置。",
}

local function message(isInstall, language)
    if not language then
        local ok, client = pcall(GetCVar, "language.2")
        if client == "ja" then client = "jp" end
        language = ok and text[client] and client or "en"
    end
    local labels = text[language]
    local title = isInstall and labels.installed or labels.updated
    local body = isInstall and labels.intro or changes[language]
    local path = GetString(SI_GAMEPAD_OPTIONS_MENU) .. labels.separator .. labels.menu
    return "|cFFFFFF" .. title .. "|r\n\n" .. string.format(body, path)
end

local Provider = ZO_NotificationProvider:Subclass()
local namespace = Rapo.name .. "News"
local sceneName = "gamepad_notifications_root"
local provider

function Provider:BuildNotificationList()
    self.list[1] = self.preview or self.row
end

-- Override this provider's entry builder, not the shared AddDataEntry.
-- No global notification IDs, string IDs or icon mappings are necessary.
function Provider:AddDataEntry(index)
    local data = self.list[index]
    local entry = ZO_GamepadEntryData:New(data.shortDisplayText, "EsoUI/Art/Miscellaneous/Gamepad/gp_icon_new_64.dds")
    entry.data = data
    entry:SetIconTintOnSelection(true)
    entry:SetIconDisabledTintOnSelection(true)
    entry:SetHeader("RAPO")
    self.notificationManager.list:AddEntryWithHeader(ZO_NOTIFICATION_TYPE_TO_GAMEPAD_TEMPLATE[data.dataType], entry)
end

-- A dismissed version has no provider until the first explicit preview.
local function makeRow(manager, body)
    if not provider then
        provider = Provider:New(manager)
        table.insert(manager.providers, provider)
    end
    return {
        provider = provider,
        dataType = NOTIFICATIONS_ALERT_DATA,
        notificationType = namespace,
        shortDisplayText = Rapo.version,
        message = body,
        declineText = GetString(SI_NOTIFICATIONS_DELETE),
        secsSinceRequest = ZO_NormalizeSecondsSince(0),
    }
end

local function isPreview(entry)
    return entry.data == provider.preview
end

-- Resolve the row when the scene opens. Other providers may rebuild the list
-- between the command and the end of the preceding scene's transition.
local function selectPreview()
    local manager = provider.notificationManager
    local list = manager.list
    local index = list:FindFirstIndexByEval(isPreview)
    if not index then
        provider:Decline(provider.preview)
        Output.commandReply("noticeUnavailable")
        return
    end
    list:SetSelectedIndexWithoutAnimation(index, true)
    manager:RefreshTooltip(list:GetTargetData())
end

-- A queued transition can be replaced without the target scene ever opening.
local function onPreviewSceneChanged(scene, _, state)
    if scene == GAMEPAD_NOTIFICATIONS_SCENE and state == SCENE_SHOWING then
        selectPreview()
    elseif not SCENE_MANAGER:IsShowing(sceneName) and not SCENE_MANAGER:IsShowingNext(sceneName) then
        provider:Decline(provider.preview)
    end
end

function Provider:Decline(data)
    if self.preview and data == self.preview then
        SCENE_MANAGER:UnregisterCallback("SceneStateChanged", onPreviewSceneChanged)
        self.preview = nil
    elseif self.row and data == self.row and not self.preview then
        self.notice.dismissed = true
        self.row = nil
    else
        return
    end
    self:RefreshNotifications()
end

function Rapo.previewNotice(isInstall, language)
    if language and not text[language] then
        Output.commandReply("noticeLanguage")
        return
    end
    local manager = GAMEPAD_NOTIFICATIONS
    if not manager or not manager.providers or not manager.list or not GAMEPAD_NOTIFICATIONS_SCENE
        or not IsInGamepadPreferredMode() or MAIN_MENU_MANAGER:HasBlockingScene()
        or SCENE_MANAGER:WillCurrentSceneConfirmHide() or SCENE_MANAGER:WillNextSceneConfirmHide()
        or manager.isRefreshingNotificationList then
        Output.commandReply("noticeUnavailable")
        return
    end

    local preview = makeRow(manager, message(isInstall, language))
    if not provider.preview then
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", onPreviewSceneChanged)
    end
    provider.preview = preview
    manager:RefreshNotificationList()
    if SCENE_MANAGER:IsShowing(sceneName) then
        selectPreview()
    elseif not SCENE_MANAGER:IsShowingNext(sceneName) then
        MAIN_MENU_GAMEPAD:ShowScene(sceneName)
    end
end

local function install()
    if not Rapo.saved then return end
    local notice = Rapo.saved.versionNotice
    if type(notice) ~= "table" or notice.version ~= Rapo.version then
        -- Preserve the kind of an unread message across character changes.
        notice = { version = Rapo.version, isInstall = not Rapo.isUpgrade, dismissed = false }
        Rapo.saved.versionNotice = notice
    end
    local manager = GAMEPAD_NOTIFICATIONS
    if not manager or not manager.providers then return end
    EVENT_MANAGER:UnregisterForEvent(namespace, EVENT_PLAYER_ACTIVATED)
    if notice.dismissed then return end
    local row = makeRow(manager, message(notice.isInstall))
    provider.notice = notice
    provider.row = row
    manager:RefreshNotificationList()
end

EVENT_MANAGER:RegisterForEvent(namespace, EVENT_PLAYER_ACTIVATED, install)
