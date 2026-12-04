local AH = _G.MarkTrialHelper
AH.LAM = _G.LibAddonMenu2
local IS_RU = (GetCVar("language.2") == "ru")

local panel = {
    type = "panel",
    name = "MarkTrialHelper",
    displayName = zo_iconFormat("/esoui/art/icons/poi/poi_endlessdungeon_complete.dds") .. " |cff3b3bMark|r |cffffffTrial|r |cffd700Helper|r",
    author = "Mark Streltcov",
    version = AH.LC.GetAddonVersion(AH.Name),
    registerForRefresh = true
}

local favouriteChoices, favouriteChoiceValues = {}, {}
local removeChoices, removeChoiceValues = {}, {}
local removeIgnoreChoices, removeIgnoreChoiceValues = {}, {}

local function doSort(tin, tout1, tout2)
    table.sort(tin, function(a, b) return a.name < b.name end)
    for _, choice in ipairs(tin) do
        table.insert(tout1, choice.name)
        table.insert(tout2, choice.id)
    end
end

do
    local tmpTable = {}
    for abilityId, _ in pairs(AH.ABILITIES) do
        local name = GetAbilityName(abilityId, "player")
        if name and name ~= "" then table.insert(tmpTable, { id = abilityId, name = AH.LC.Format(name) }) end
    end
    doSort(tmpTable, favouriteChoices, favouriteChoiceValues)
end

local function populateRemovableOptions(doNotFill)
    local choices = AH.Vars.Favourites
    if #choices == 0 then return {} end
    local tmpTable = {}
    for _, choice in ipairs(choices) do
        table.insert(tmpTable, { id = choice, name = AH.LC.Format(GetAbilityName(choice, "player")), icon = GetAbilityIcon(choice) })
    end
    if not doNotFill then doSort(tmpTable, removeChoices, removeChoiceValues) end
    return tmpTable
end

local function getFavourites()
    local removed = populateRemovableOptions(true)
    local text = ""
    if #removed > 0 then
        table.sort(removed, function(a, b) return a.name < b.name end)
        for _, ability in ipairs(removed) do text = text .. zo_iconFormat(ability.icon, 24, 24) .. " " .. ability.name .. AH.LF end
    end
    return text
end

local function updateFavourites()
    _G.MARKTRIALHELPER_FAVOURITES_LIST.data.text = getFavourites()
    _G.MARKTRIALHELPER_FAVOURITES_LIST:UpdateValue()
end

local function populateRemovableIgnoreOptions(doNotFill)
    local choices = AH.Vars.Ignore
    if #choices == 0 then return {} end
    local tmpTable = {}
    for _, choice in ipairs(choices) do
        table.insert(tmpTable, { id = choice, name = AH.LC.Format(GetAbilityName(choice, "player")), icon = GetAbilityIcon(choice) })
    end
    if not doNotFill then doSort(tmpTable, removeIgnoreChoices, removeIgnoreChoiceValues) end
    return tmpTable
end

local function getIgnore()
    local removed = populateRemovableIgnoreOptions()
    local text = ""
    if #removed > 0 then
        table.sort(removed, function(a, b) return a.name < b.name end)
        for _, ability in ipairs(removed) do text = text .. zo_iconFormat(ability.icon, 24, 24) .. " " .. ability.name .. AH.LF end
    end
    return text
end

local function updateIgnore()
    _G.MARKTRIALHELPER_IGNORE_LIST.data.text = getIgnore()
    _G.MARKTRIALHELPER_IGNORE_LIST:UpdateValue()
end

local function getSecondsOptions()
    local seconds = {}
    for sec = 20, 60, 5 do table.insert(seconds, sec) end
    return seconds
end
local function buildOptions()
    populateRemovableOptions()
    local yellow = AH.LC.Yellow
    local options = {}

    if not AH.Chat then
        options[#options + 1] = { type = "description", text = yellow:Colorize(GetString(_G.MARKTRIALHELPER_OPTIONAL_LIBS_CHAT)), width = "full" }
    end

    options[#options + 1] = {
        type = "submenu",
        name = "|cff9900" .. (IS_RU and "Автометки опасных мобов (Триалы / Данжи)" or "Trial & Dungeon Auto-Marker") .. "|r",
        controls = {
            { type = "checkbox", name = IS_RU and "Включить автометки при наведении прицела" or "Enable Auto-Markers on Hover", getFunc = function() return AH.Vars.EnableTrialMarkers ~= false end, setFunc = function(v) AH.Vars.EnableTrialMarkers = v end, width = "full" },
            { type = "dropdown", name = IS_RU and "Метка по умолчанию при добавлении" or "Default Marker on Add", choices = { "8 - Череп", "2 - Крест", "3 - Звезда", "4 - Полумесяц", "5 - Треугольник", "6 - Круг", "1 - Квадрат", "7 - Спираль" }, choicesValues = { 8, 2, 3, 4, 5, 6, 1, 7 }, getFunc = function() return AH.Vars.DefaultTrialMarker or 8 end, setFunc = function(v) AH.Vars.DefaultTrialMarker = v end, width = "full" },
            { type = "editbox", name = IS_RU and "Добавить моба по имени (нажмите Enter)" or "Add Mob by Name (press Enter)", getFunc = function() return "" end, setFunc = function(text) if text and text ~= "" then AH.AddPriorityMob(AH.Vars.DefaultTrialMarker or 8, text) end end, width = "full" },
            { type = "description", title = IS_RU and "Сохранённые мобы (/madd, /mdel, /mlist):" or "Saved Mobs (/madd, /mdel, /mlist):", text = function() return AH.GetPriorityMobsText() end, width = "full" },
            { type = "button", name = IS_RU and "Загрузить стандартную базу триалов (RU + EN)" or "Load Default Trial Database (RU + EN)", func = function() local c = AH.LoadDefaultTrialMobs(false) d("|cff9900[Mark Trial Helper]|r " .. (IS_RU and "Загружено мобов: " or "Loaded mobs: ") .. c) end, width = "full" },
            { type = "button", name = IS_RU and "Очистить весь список автометок" or "Clear All Auto-Markers", warning = IS_RU and "Удалить всех сохранённых мобов?" or "Remove all saved mobs?", func = function() AH.Vars.CustomMarkers = {} d("|cff9900[Mark Trial Helper]|r " .. (IS_RU and "Список автометок очищен." or "Auto-marker list cleared.")) end, width = "full" }
        }
    }

    options[#options + 1] = {
        type = "submenu",
        name = "|cff9900" .. (IS_RU and "Группа и Данжи" or "Group & Dungeons") .. "|r",
        controls = {
            { type = "checkbox", name = IS_RU and "Оповещать о смерти Танка / Хила" or "Tank / Healer Death Alerts", getFunc = function() return AH.Vars.RoleDeathAlert ~= false end, setFunc = function(v) AH.Vars.RoleDeathAlert = v end, default = true, width = "full" },
            { type = "button", name = IS_RU and "Тест смерти" or "Test Role Death Alert", func = function() if AH.TestRoleDeathAlert then AH.TestRoleDeathAlert() end end, width = "full" },
            { type = "checkbox", name = IS_RU and "Фильтр поиска подземелий (Поиск группы)" or "Dungeon Finder Search Filter", getFunc = function() return AH.Vars.DungeonSearchFilter ~= false end, setFunc = function(v) AH.Vars.DungeonSearchFilter = v if AH.RefreshDungeonFilterUI then AH.RefreshDungeonFilterUI() end end, default = true, width = "full" },
            { type = "checkbox", name = IS_RU and "Напоминание о выходе (/mleave) в конце данжа" or "Dungeon Complete Leave Reminder (/mleave)", getFunc = function() return AH.Vars.NotifyDungeonComplete ~= false end, setFunc = function(v) AH.Vars.NotifyDungeonComplete = v end, default = true, width = "full" }
        }
    }

    options[#options + 1] = {
        type = "submenu",
        name = "|cff9900" .. (IS_RU and "Опасные атаки, Спавн врагов и Дебаффы" or "Danger Timers, Spawns & Debuffs") .. "|r",
        controls = {
            { type = "checkbox", name = IS_RU and "Отслеживать опасные атаки" or "Track Dangerous Attacks", getFunc = function() return AH.Vars.TrackDanger end, setFunc = function(v) AH.Vars.TrackDanger = v end, width = "full" },
            { type = "checkbox", name = IS_RU and "Отслеживать Ослабление (Weakening)" or "Track Weakening Debuff", getFunc = function() return AH.Vars.TrackWeakening end, setFunc = function(v) AH.Vars.TrackWeakening = v end, width = "full" },
            { type = "checkbox", name = IS_RU and "Оповещать о спавне опасных врагов" or "Alert on Dangerous Enemy Spawns", getFunc = function() return AH.Vars.TrackSpawns end, setFunc = function(v) AH.Vars.TrackSpawns = v end, width = "full" },
            { type = "checkbox", name = IS_RU and "Включить звуки уведомлений" or "Enable Alert Sounds", getFunc = function() return AH.Vars.EnableSounds end, setFunc = function(v) AH.Vars.EnableSounds = v end, width = "full" }
        }
    }

    options[#options + 1] = {
        type = "submenu",
        name = "|cff9900" .. (IS_RU and "Навигатор по скайшардам (Маршруты)" or "Skyshard Route Navigator") .. "|r",
        controls = {
            { type = "description", title = IS_RU and "Команды в чате:" or "Chat Commands:", text = IS_RU and "• |c00ff00/skyroute|r — маршрут по несобранным скайшардам зоны\n• |c00ff00/skynext|r — пропустить текущий камень\n• |c00ff00/skystop|r — остановить маршрут и убрать линии" or "• |c00ff00/skyroute|r — build skyshard route for current zone\n• |c00ff00/skynext|r — skip to next skyshard\n• |c00ff00/skystop|r — clear route lines from map", width = "full" },
            { type = "checkbox", name = IS_RU and "Учитывать открытые дорожные святилища" or "Use Unlocked Wayshrines", getFunc = function() return AH.Vars.SkyshardUseWayshrines ~= false end, setFunc = function(v) AH.Vars.SkyshardUseWayshrines = v end, width = "full" }
        }
    }
    options[#options + 1] = {
        type = "submenu",
        name = "|cff9900" .. (IS_RU and "Бесконечный архив (Стихи, Видения, Метки)" or "Endless Archive Helper") .. "|r",
        controls = {
            { type = "header", name = AH.LC.Format(SI_BINDING_NAME_TOGGLE_NOTIFICATIONS), width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_PROGRESS_ACHIEVEMENT), getFunc = function() return AH.Vars.Notify end, setFunc = function(v) AH.Vars.Notify = v end, width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_PROGRESS_CHAT), tooltip = AH.LC.Format(_G.MARKTRIALHELPER_REQUIRES), getFunc = function() return AH.Vars.NotifyChat end, setFunc = function(v) AH.Vars.NotifyChat = v end, disabled = function() return (not AH.Vars.Notify) or (not AH.Chat) end, width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_PROGRESS_SCREEN), getFunc = function() return AH.Vars.NotifyScreen end, setFunc = function(v) AH.Vars.NotifyScreen = v end, disabled = function() return not AH.Vars.Notify end, width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_SHOW_SELECTION), getFunc = function() return AH.Vars.ShowSelection end, setFunc = function(v) AH.Vars.ShowSelection = v end, disabled = function() return not AH.Chat end, width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_SHOW_SELECTION_DISPLAY_NAME), getFunc = function() return AH.Vars.UseDisplayName end, setFunc = function(v) AH.Vars.UseDisplayName = v end, disabled = function() return not AH.Chat or (not AH.Vars.ShowSelection) end, width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_SHOW_TERRAIN_WARNING), getFunc = function() return AH.Vars.TerrainWarnings end, setFunc = function(v) AH.Vars.TerrainWarnings = v AH.SetTerrainWarnings(v) end, width = "full" },
            { type = "header", name = AH.LC.Format(SI_ITEMFILTERTYPE5), width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_REMINDER), getFunc = function() return AH.Vars.ShowNotice end, setFunc = function(v) AH.Vars.ShowNotice = v end, width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_REMINDER_QUEST), getFunc = function() return AH.Vars.CheckQuestItems end, setFunc = function(v) AH.Vars.CheckQuestItems = v end, width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_PREVENT), getFunc = function() return AH.Vars.PreventSelection end, setFunc = function(v) AH.Vars.PreventSelection = v end, width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_AUDITOR), getFunc = function() return AH.Vars.Auditor end, setFunc = function(v) AH.Vars.Auditor = v end, disabled = function() return not IsCollectibleUnlocked(AH.AUDITOR) end, width = "full" },
            { type = "header", name = AH.LC.Format(_G.MARKTRIALHELPER_BONUS), width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_SHOW_ECHO), getFunc = function() return AH.Vars.ShowTimer end, setFunc = function(v) AH.Vars.ShowTimer = v end, width = "full" },
            { type = "dropdown", name = string.format("%s (%s)", AH.LC.Format(SI_ABILITY_TOOLTIP_DURATION_LABEL), AH.LC.Format(_G.MARKTRIALHELPER_SECONDS):lower()), choices = getSecondsOptions(), getFunc = function() return AH.Vars.EchoingDenTimer end, setFunc = function(v) AH.Vars.EchoingDenTimer = v end, disabled = function() return not AH.Vars.ShowTimer end, width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_SHOW_COUNT), getFunc = function() return AH.Vars.CountTomes end, setFunc = function(v) AH.Vars.CountTomes = v end, width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_SHOW_CROSSING_HELPER), getFunc = function() return AH.Vars.ShowHelper end, setFunc = function(v) AH.Vars.ShowHelper = v end, width = "full" },
            { type = "checkbox", name = IS_RU and "Показывать предупреждения в Театре войны" or "Show warnings in the Theatre of War", getFunc = function() return AH.Vars.Theatre end, setFunc = function(v) AH.Vars.Theatre = v end, width = "full" },
            { type = "header", name = AH.LC.Format(SI_INTERFACE_OPTIONS_NAMEPLATES_TARGET_MARKERS), width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_FABLED_MARKER), getFunc = function() return AH.Vars.FabledCheck end, setFunc = function(v) AH.Vars.FabledCheck = v end, disabled = function() return not AH.CompatibilityCheck() end, width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_SHARD_MARKER), getFunc = function() return AH.Vars.ShardCheck end, setFunc = function(v) AH.Vars.ShardCheck = v end, width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_SHARD_IGNORE), getFunc = function() return AH.Vars.ShardIgnore or false end, setFunc = function(v) AH.Vars.ShardIgnore = v end, disabled = function() return not AH.Vars.ShardCheck end, width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_GW_MARKER), getFunc = function() return AH.Vars.GwCheck end, setFunc = function(v) AH.Vars.GwCheck = v end, width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_GW_PLAY), getFunc = function() return AH.Vars.GwPlay or false end, setFunc = function(v) AH.Vars.GwPlay = v end, disabled = function() return not AH.Vars.GwCheck end, width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_MARAUDER_MARKER) .. " " .. zo_iconFormat("/esoui/art/targetmarkers/target_white_skull_64.dds", 24, 24), getFunc = function() return AH.Vars.MarauderCheck end, setFunc = function(v) AH.Vars.MarauderCheck = v end, width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_MARAUDER_INCOMING_PLAY), getFunc = function() return AH.Vars.MarauderPlay or false end, setFunc = function(v) AH.Vars.MarauderPlay = v end, width = "full" },
            { type = "header", name = AH.LC.Format(SI_INTERFACE_OPTIONS_INDICATORS), width = "full" },
            { type = "checkbox", name = AH.LC.GetIconTexture(string.format("/esoui/art/%s.dds", AH.ICONS.ACH.name), AH.LC.Red, 24, 24) .. " " .. AH.LC.Format(SI_ZONECOMPLETIONTYPE3), getFunc = function() return AH.Vars.MarkAchievements end, setFunc = function(v) AH.Vars.MarkAchievements = v end, width = "full" },
            { type = "checkbox", name = zo_iconFormat(string.format("/esoui/art/%s.dds", AH.ICONS.WOLF.name), 24, 24) .. " " .. AH.LC.Format(SI_ENDLESS_DUNGEON_SUMMARY_AVATAR_VISIONS_HEADER), getFunc = function() return AH.Vars.MarkAvatar end, setFunc = function(v) AH.Vars.MarkAvatar = v end, width = "full" },
            { type = "checkbox", name = yellow:Colorize("(1)   ") .. AH.LC.Format(_G.MARKTRIALHELPER_STACKS), getFunc = function() return AH.Vars.ShowStacks end, setFunc = function(v) AH.Vars.ShowStacks = v end, width = "full" },
            { type = "checkbox", name = AH.LC.GetIconTexture(string.format("/esoui/art/%s.dds", AH.ICONS.FAV.name), AH.LC.Green, 24, 24) .. " " .. AH.LC.Format(SI_COLLECTIONS_FAVORITES_CATEGORY_HEADER), getFunc = function() return AH.Vars.MarkFavourites end, setFunc = function(v) AH.Vars.MarkFavourites = v end, width = "full" },
            { type = "checkbox", name = zo_iconFormat(string.format("/esoui/art/%s.dds", AH.ICONS.AVOID.name), 24, 24) .. "|r " .. AH.LC.Format(_G.MARKTRIALHELPER_AVOID), getFunc = function() return AH.Vars.MarkIgnore end, setFunc = function(v) AH.Vars.MarkIgnore = v end, width = "full" },
            { type = "header", name = AH.LC.Format(SI_COLLECTIONS_FAVORITES_CATEGORY_HEADER), width = "full" },
            { type = "dropdown", name = AH.LC.Format(SI_COLLECTIBLE_ACTION_ADD_FAVORITE), choices = favouriteChoices, choicesValues = favouriteChoiceValues, scrollable = true, getFunc = function() end, setFunc = function(v) if not ZO_IsElementInNumericallyIndexedTable(AH.Vars.Favourites, v) then table.insert(AH.Vars.Favourites, v) updateFavourites() end end, disabled = function() return not AH.Vars.MarkFavourites end, width = "full" },
            { type = "dropdown", name = AH.LC.Format(SI_COLLECTIBLE_ACTION_REMOVE_FAVORITE), choices = removeChoices, choicesValues = removeChoiceValues, scrollable = true, getFunc = function() end, setFunc = function(v) if ZO_IsElementInNumericallyIndexedTable(AH.Vars.Favourites, v) then AH.Vars.Favourites = AH.LC.Filter(AH.Vars.Favourites, function(x) return x ~= v end) updateFavourites() end end, disabled = function() return #AH.Vars.Favourites == 0 or (not AH.Vars.MarkFavourites) end, width = "full" },
            { type = "description", text = AH.LC.Red:Colorize(AH.LC.Format(_G.MARKTRIALHELPER_WARNING)), width = "full" },
            { type = "description", text = getFavourites(), width = "full", reference = "MARKTRIALHELPER_FAVOURITES_LIST", disabled = function() return not AH.Vars.MarkFavourites end },
            { type = "header", name = AH.LC.Format(_G.MARKTRIALHELPER_AVOID), width = "full" },
            { type = "checkbox", name = AH.LC.Format(_G.MARKTRIALHELPER_USE_AUTO_AVOID), getFunc = function() return AH.Vars.AutoCheck end, setFunc = function(v) if v then AH.EnableAutoCheck() else AH.DisableAutoCheck() end end, disabled = function() return not AH.Vars.MarkIgnore end, width = "full" },
            { type = "dropdown", name = AH.LC.Format(_G.MARKTRIALHELPER_ADD_AVOID), choices = favouriteChoices, choicesValues = favouriteChoiceValues, scrollable = true, getFunc = function() end, setFunc = function(v) if not ZO_IsElementInNumericallyIndexedTable(AH.Vars.Ignore, v) then table.insert(AH.Vars.Ignore, v) updateIgnore() end end, disabled = function() return not AH.Vars.MarkIgnore end, width = "full" },
            { type = "dropdown", name = AH.LC.Format(_G.MARKTRIALHELPER_REMOVE_AVOID), choices = removeIgnoreChoices, choicesValues = removeIgnoreChoiceValues, scrollable = true, getFunc = function() end, setFunc = function(v) if ZO_IsElementInNumericallyIndexedTable(AH.Vars.Ignore, v) then AH.Vars.Ignore = AH.LC.Filter(AH.Vars.Ignore, function(x) return x ~= v end) updateIgnore() end end, disabled = function() return #AH.Vars.Ignore == 0 or (not AH.Vars.MarkIgnore) end, width = "full" },
            { type = "description", text = AH.LC.Red:Colorize(AH.LC.Format(_G.MARKTRIALHELPER_WARNING)), width = "full" },
            { type = "description", text = getIgnore(), width = "full", reference = "MARKTRIALHELPER_IGNORE_LIST", disabled = function() return not AH.Vars.MarkIgnore end }
        }
    }

    options[#options + 1] = { type = "header", name = "|cffd700" .. (IS_RU and "Поддержка автора / Support" or "Support the Author") .. "|r", width = "full" }
    options[#options + 1] = { type = "description", text = "Если аддон помогает вам в рейдах и сборе осколков, вы можете поддержать разработку золотом на |c00ff00PC EU (@BadKeni)|r или командой |c00ff00/mtip|r.\nIf this add-on helps you in trials, feel free to send gold tips to |c00ff00@BadKeni (PC EU)|r.", width = "full" }
    options[#options + 1] = { type = "button", name = zo_iconFormat("/esoui/art/currency/currency_gold.dds", 20, 20) .. " Чаевые / Send Tips", tooltip = "Открыть почту для отправки благодарности автору (@BadKeni, PC EU)", func = function() AH.SendTip() end, width = "full" }
    return options
end

function AH.RegisterSettings()
    local options = buildOptions()
    AH.OptionsPanel = AH.LAM:RegisterAddonPanel("MarkTrialHelperOptionsPanel", panel)
    AH.LAM:RegisterOptionControls("MarkTrialHelperOptionsPanel", options)
end
