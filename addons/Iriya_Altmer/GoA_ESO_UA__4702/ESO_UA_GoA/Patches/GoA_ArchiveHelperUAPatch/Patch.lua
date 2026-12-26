-----------------------------------------------------------------------------------
-- GoA UA Patch for Archive Helper - Patch.lua
-- Нічого з файлів Archive Helper не змінює. Він шукає англійські слова в іменах ворогів,
-- оголошеннях і умовах досягнень; патч дає йому українські. Патч завантажується ПІСЛЯ нього,
-- тож частину слів аддон уже зберіг англійською у своїх local: їх обходимо окремо.
-----------------------------------------------------------------------------------
local M = GoA_AH_UA
local AH = ArchiveHelper
local NAME = "GoA_ArchiveHelperUAPatch"

local language = GetCVar("language.2")
if (language ~= "ua" and language ~= "ut") or type(AH) ~= "table" then return end

local logger = LibDebugLogger and LibDebugLogger(NAME)

-- Кожен крок окремо: якщо нова версія Archive Helper щось перейменує, решта патча працює.
local function Guard(step, func, ...)
    local ok, err = pcall(func, ...)
    if not ok and logger then logger:Error("%s: %s", step, tostring(err)) end
end

local function Lower(key)
    return GetString(_G["ARCHIVEHELPER_" .. key]):lower()
end

-- англійські слова, які аддон зберіг під час завантаження -> українські
local SEARCH_KEYS = { "FABLED", "SHARD", "GW", "FLAMESHAPER" }
local searchText = {}
local tomeshell

Guard("strings", function()
    local original = { TOMESHELL = Lower("TOMESHELL") }
    for _, key in ipairs(SEARCH_KEYS) do original[key] = Lower(key) end

    for _, group in ipairs({ M.game, M.interface }) do
        for key, text in pairs(group) do
            SafeAddString(_G["ARCHIVEHELPER_" .. key], text, 9999)
        end
    end
    for action, text in pairs(M.bindings) do
        ZO_CreateStringId("SI_BINDING_NAME_ARCHIVEHELPER_" .. action, text)
    end

    for _, key in ipairs(SEARCH_KEYS) do searchText[original[key]] = Lower(key) end
    tomeshell = original.TOMESHELL
end)

AH.IsRu = true -- ширші вікна нагадувань: український текст довший за англійський

Guard("marauders", function()
    local marauders = {}
    for _, name in ipairs({ "GOTHMAU", "HILKARAX", "ULMOR", "BITTOG", "ZULFIMBUL" }) do
        marauders[#marauders + 1] = Lower("MARAUDER_" .. name)
    end
    AH.Marauders = marauders
end)

-- Книгопанцирники: лічильник пропускає імена з бою через AH.LC.Format і шукає в них "tomeshell"
Guard("tomeshells", function()
    local library, ukrainian = AH.LC, Lower("TOMESHELL")
    AH.LC = setmetatable({
        Format = function(value, ...)
            local text = library.Format(value, ...)
            if AH.IsInFilersWing and type(value) == "string" and text:lower():find(ukrainian, 1, true) then
                return tomeshell
            end
            return text
        end,
    }, { __index = library })
end)

-- Досягнення: умову впізнаємо за номером, а не за назвою здібності
Guard("achievements", function()
    local GetAbilities = AH.GetAbilities
    function AH.GetAbilities(achievementId)
        local abilities = GetAbilities(achievementId)
        local ids = M.criteria[achievementId]
        if not ids or GetAchievementNumCriteria(achievementId) ~= #ids then return abilities end

        local result = {}
        for index, id in ipairs(ids) do
            local description = GetAchievementCriterion(achievementId, index)
            for _, ability in ipairs(abilities) do
                -- назва збіглася з іншою здібністю: порядок умов у грі змінився, таблиця застаріла
                if ability.id ~= id and description:find(ability.name, 1, true) then
                    if logger then logger:Warn("criteria of %d: order changed at %d", achievementId, index) end
                    return abilities
                end
            end
            result[index] = { id = id, name = description }
        end
        return result
    end
end)

-- Позначки на ворогах
local gwAlarm
Guard("markers", function()
    local CombatCheck = AH.CombatCheck
    local gw = Lower("GW")

    local function CheckGw()
        if AH.FOUND_GW or IsUnitDead("reticleover") then return end
        if not GetUnitName("reticleover"):lower():find(gw, 1, true) then return end
        AH.FOUND_GW = true
        if AH.Vars.GwPlay then AH.PlayAlarm(AH.Sounds.Gw) end
        AH.ShareData(AH.SHARE.GW, 2)
    end

    function AH.CombatCheck(event, inCombat, ...)
        CombatCheck(event, inCombat, ...)

        if gwAlarm then
            EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_RETICLE_TARGET_CHANGED)
            gwAlarm = false
        end
        if not (inCombat and AH.InsideArchive) then return end

        local present, extra = {}, {}
        for _, text in ipairs(AH.SearchText) do present[text] = true end
        for text in pairs(present) do
            local ukrainian = searchText[text]
            if ukrainian and not present[ukrainian] then extra[#extra + 1] = ukrainian end
        end
        for _, text in ipairs(extra) do table.insert(AH.SearchText, text) end

        -- звук для Ґв аддон вмикає лише за англійським іменем
        if AH.CHECK_GW then
            EVENT_MANAGER:RegisterForEvent(NAME, EVENT_RETICLE_TARGET_CHANGED, CheckGw)
            gwAlarm = true
        end
    end
end)

-- /ah вірші, /ah видіння напад, /ah verses offensive, /ah бракує видіння, /ah помічник
Guard("slash", function()
    local HandleSlashCommand = AH.HandleSlashCommand
    local words = {
        [SI_ENDLESS_DUNGEON_SUMMARY_VERSES_HEADER] = { "verse", "verses", "вірш", "вірші" },
        [SI_ENDLESS_DUNGEON_SUMMARY_VISIONS_HEADER] = { "vision", "visions", "видіння" },
        [SI_ENDLESSDUNGEONBUFFBUCKETTYPE0] = { "offensive", "напад" },
        [SI_ENDLESSDUNGEONBUFFBUCKETTYPE1] = { "defensive", "захист" },
        [SI_ENDLESSDUNGEONBUFFBUCKETTYPE2] = { "utility", "корисність" },
        [ARCHIVEHELPER_SLASH_MISSING] = { "missing", "бракує" },
        [ARCHIVEHELPER_CROSSING_SLASH] = { "helper", "помічник" },
    }
    local ids = {}
    for id, list in pairs(words) do
        for _, word in ipairs(list) do ids[word] = id end
    end

    function AH.HandleSlashCommand(parameters)
        local text = parameters:gsub("%S+", function(word)
            local id = ids[zo_strlower(word)]
            return id and AH.LC.Format(id)
        end)
        return HandleSlashCommand(text)
    end
end)

-- Archive Helper уже запустився (його EVENT_ADD_ON_LOADED минув): повторюємо те, що він зробив з англійськими словами
if AH.Vars then
    Guard("missing abilities", AH.FindMissingAbilityIds)

    Guard("combat event", function()
        if AH.Vars.FabledCheck and AH.CompatibilityCheck() then
            EVENT_MANAGER:UnregisterForEvent(AH.Name .. "_Fabled", EVENT_PLAYER_COMBAT_STATE)
            EVENT_MANAGER:RegisterForEvent(AH.Name .. "_Fabled", EVENT_PLAYER_COMBAT_STATE, AH.CombatCheck)
        end
    end)

    -- ті самі налаштування ще раз, тепер українською, у вже створену панель
    Guard("settings", function()
        local LAM, panel = AH.LAM, AH.OptionsPanel
        AH.LAM = {
            RegisterAddonPanel = function() return panel end,
            RegisterOptionControls = function(_, ...) return LAM:RegisterOptionControls(...) end,
        }
        local ok, err = pcall(AH.RegisterSettings)
        AH.LAM, AH.OptionsPanel = LAM, panel
        assert(ok, err)
    end)
end
