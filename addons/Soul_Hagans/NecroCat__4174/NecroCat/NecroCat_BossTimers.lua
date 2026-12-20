local NC = NecroCat

NC.BossTimers = {}

local zo_strformat = zo_strformat
local GetTimeStamp = GetTimeStamp
local GetGameTimeMilliseconds = GetGameTimeMilliseconds

local MAX_BOSS_ROWS = 10
local ROW_HEIGHT = 22
local hudFrame = nil
local hudBG = nil
local hudRows = {}
local hudFragment = nil
local isFragmentActive = false

-- Кэш для боссов логов и пабликов
local lastEliteName = nil
local lastEliteTime = 0

-- Кэш имен мировых боссов (boss1..boss6)
local cachedBossNames = {}

-- Проверка: находимся ли мы в групповом данже, триале, на арене или в Архиве
local function IsInGroupInstance()
    return GetCurrentZoneDungeonDifficulty() > 0 or IsPlayerInRaid()
end

-- Безопасный доступ к сохраненному списку таймеров
local function GetTimersTable()
    if NC.savedVars then
        if not NC.savedVars.activeBossTimers then
            NC.savedVars.activeBossTimers = {}
        end
        return NC.savedVars.activeBossTimers
    end
    return {}
end

-- Красивое форматирование: >60 сек = минуты, <=60 сек = посекундно
local function FormatBossRemaining(remaining)
    if remaining <= 0 then
        local readyText = GetString(SI_NC_BOSS_READY)
        if not readyText or readyText == "" then readyText = "Готов!" end
        return string.format("|c00FF00%s|r", readyText)
    elseif remaining <= 60 then
        return string.format("|cFFCC0000:%02d|r", remaining)
    else
        local mins = math.ceil(remaining / 60)
        return string.format("|c66F2FF%02d:00|r", mins)
    end
end

-- Добавление или обновление босса
local function AddBossTimer(rawName)
    local sv = NC.savedVars
    if not sv or not sv.bossTimersEnabled or IsInGroupInstance() then return end
    if not rawName or rawName == "" then return end

    local cleanName = zo_strformat("<<1>>", rawName)
    local expireTime = GetTimeStamp() + 300 -- 5 минут
    local timers = GetTimersTable()

    local found = false
    for _, timer in ipairs(timers) do
        if timer.name == cleanName then
            timer.expireTime = expireTime
            found = true
            break
        end
    end

    if not found then
        if #timers >= MAX_BOSS_ROWS then
            table.remove(timers, 1)
        end
        table.insert(timers, {
            name = cleanName,
            expireTime = expireTime,
        })
    end
end
NC.BossTimers.AddBossTimer = AddBossTimer

-- Обновление прозрачности фона на лету
local function UpdateBackgroundAlpha()
    if hudBG then
        local sv = NC.savedVars
        local alpha = (sv and sv.bossTimersBgAlpha ~= nil and sv.bossTimersBgAlpha or 60) / 100
        hudBG:SetCenterColor(0, 0, 0, alpha)
    end
end

-- Управление подключением фрейма к сцене
local function SetHUDVisible(visible)
    if not hudFragment then return end

    if visible then
        if not isFragmentActive then
            HUD_SCENE:AddFragment(hudFragment)
            HUD_UI_SCENE:AddFragment(hudFragment)
            isFragmentActive = true
        end
        if hudFrame then hudFrame:SetHidden(false) end
        if hudBG then hudBG:SetHidden(false) end
    else
        if isFragmentActive then
            HUD_SCENE:RemoveFragment(hudFragment)
            HUD_UI_SCENE:RemoveFragment(hudFragment)
            isFragmentActive = false
        end
        if hudFrame then hudFrame:SetHidden(true) end
        if hudBG then hudBG:SetHidden(true) end
    end
end

-- Обновление HUD окна (каждую секунду или по вызову из настроек)
local function UpdateBossTimersUI()
    if not hudFrame then return end
    local sv = NC.savedVars
    local isEnabled = sv and sv.bossTimersEnabled
    local isUnlocked = sv and sv.bossTimersUnlocked
    local now = GetTimeStamp()
    local timers = GetTimersTable()

    -- Если функция выключена в настройках или мы в данже/триале — окно полностью скрыто
    if not isEnabled or IsInGroupInstance() then
        SetHUDVisible(false)
        for i = 1, MAX_BOSS_ROWS do
            if hudRows[i] then hudRows[i].row:SetHidden(true) end
        end
        return
    end

    -- Обновляем прозрачность и интерактивность окна
    UpdateBackgroundAlpha()
    hudFrame:SetMovable(isUnlocked or false)
    hudFrame:SetMouseEnabled(isUnlocked or false)

    -- Самоочистка: удаляем боссов, у которых статус "Готов!" провисел дольше 15 секунд
    for i = #timers, 1, -1 do
        if (now - timers[i].expireTime) > 15 then
            table.remove(timers, i)
        end
    end

    -- Сортировка: кто раньше реснется — тот выше
    table.sort(timers, function(a, b)
        return a.expireTime < b.expireTime
    end)

    local count = #timers

    -- Режим настройки: если активно перемещение и боссов в списке нет
    if isUnlocked and count == 0 then
        SetHUDVisible(true)
        hudRows[1].name:SetText("|c66F2FFТестовый Босс|r")
        hudRows[1].time:SetText("|cFFCC0000:45|r")
        hudRows[1].row:SetHidden(false)
        hudFrame:SetHeight(ROW_HEIGHT + 10)
        for i = 2, MAX_BOSS_ROWS do
            hudRows[i].row:SetHidden(true)
        end
        return
    end

    if count == 0 then
        SetHUDVisible(false)
        for i = 1, MAX_BOSS_ROWS do
            if hudRows[i] then hudRows[i].row:SetHidden(true) end
        end
        return
    end

    SetHUDVisible(true)
    hudFrame:SetHeight(count * ROW_HEIGHT + 10)

    for i = 1, MAX_BOSS_ROWS do
        local rowData = hudRows[i]
        if i <= count then
            local t = timers[i]
            local remaining = t.expireTime - now

            rowData.name:SetText(t.name)
            rowData.time:SetText(FormatBossRemaining(remaining))
            rowData.row:SetHidden(false)
        else
            rowData.row:SetHidden(true)
        end
    end
end
NC.BossTimers.UpdateUI = UpdateBossTimersUI

-- Создание HUD окна
local function CreateBossTimersUI()
    if hudFrame then return end

    local frame = WINDOW_MANAGER:CreateTopLevelWindow("NecroCat_BossTimersFrame")
    frame:SetDimensions(260, 40)
    frame:ClearAnchors()

    local sv = NC.savedVars
    if sv and sv.bossTimersLeft and sv.bossTimersTop then
        frame:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.bossTimersLeft, sv.bossTimersTop)
    else
        frame:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 200, 200)
    end

    frame:SetClampedToScreen(true)
    frame:SetHidden(true)

    local unlocked = sv and sv.bossTimersUnlocked or false
    frame:SetMovable(unlocked)
    frame:SetMouseEnabled(unlocked)

    local bg = WINDOW_MANAGER:CreateControl("$(parent)BG", frame, CT_BACKDROP)
    bg:SetAnchorFill(frame)
    bg:SetCenterColor(0, 0, 0, 0.6)
    bg:SetEdgeColor(0, 0, 0, 0)
    bg:SetHidden(true)
    hudBG = bg

    frame:SetHandler("OnMoveStop", function(self)
        self:ClearAnchors()
        self:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, self:GetLeft(), self:GetTop())
        if NC.savedVars then
            NC.savedVars.bossTimersLeft = self:GetLeft()
            NC.savedVars.bossTimersTop = self:GetTop()
        end
    end)

    for i = 1, MAX_BOSS_ROWS do
        local row = WINDOW_MANAGER:CreateControl("$(parent)Row" .. i, frame, CT_CONTROL)
        row:SetDimensions(244, ROW_HEIGHT)
        row:SetAnchor(TOPLEFT, frame, TOPLEFT, 8, 5 + (i - 1) * ROW_HEIGHT)

        local nameLabel = WINDOW_MANAGER:CreateControl("$(parent)Name", row, CT_LABEL)
        nameLabel:SetAnchor(LEFT, row, LEFT, 0, 0)
        nameLabel:SetDimensions(175, ROW_HEIGHT)
        nameLabel:SetFont("ZoFontWinH4")
        nameLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

        local timeLabel = WINDOW_MANAGER:CreateControl("$(parent)Time", row, CT_LABEL)
        timeLabel:SetAnchor(RIGHT, row, RIGHT, 0, 0)
        timeLabel:SetDimensions(65, ROW_HEIGHT)
        timeLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        timeLabel:SetFont("ZoFontWinH4")

        hudRows[i] = {
            row = row,
            name = nameLabel,
            time = timeLabel,
        }
        row:SetHidden(true)
    end

    hudFrame = frame
    hudFragment = ZO_SimpleSceneFragment:New(frame)
    isFragmentActive = false

    EVENT_MANAGER:RegisterForUpdate("NecroCat_BossTimers_Tick", 1000, UpdateBossTimersUI)
end

-- 1. Следим за прицелом на элитках в логовах
local function OnReticleTargetChanged()
    local sv = NC.savedVars
    if not sv or not sv.bossTimersEnabled or IsInGroupInstance() then return end

    if DoesUnitExist("reticleover") and not IsUnitPlayer("reticleover") then
        local diff = GetUnitDifficulty("reticleover")
        if diff >= MONSTER_DIFFICULTY_HARD then
            lastEliteName = zo_strformat("<<1>>", GetUnitName("reticleover"))
            lastEliteTime = GetGameTimeMilliseconds()
        end
    end
end

-- 2. Запоминаем мировых боссов при появлении
local function OnBossesChanged()
    local sv = NC.savedVars
    if not sv or not sv.bossTimersEnabled or IsInGroupInstance() then return end

    for i = 1, 6 do
        local tag = "boss" .. i
        if DoesUnitExist(tag) then
            local name = GetUnitName(tag)
            if name and name ~= "" then
                cachedBossNames[tag] = name
            end
        end
    end
end

-- 3. Смерть мировых боссов
local function OnUnitDeathStateChanged(_, unitTag, isDead)
    local sv = NC.savedVars
    if not sv or not sv.bossTimersEnabled or IsInGroupInstance() then return end

    if isDead and string.sub(unitTag, 1, 4) == "boss" then
        local name = cachedBossNames[unitTag] or GetUnitName(unitTag)
        if name and name ~= "" then
            AddBossTimer(name)
            cachedBossNames[unitTag] = nil
        end
    end
end

-- 4. Смерть боссов в логовах и пабликах
local function OnCombatDeath(_, _, _, _, _, _, _, _, targetName)
    local sv = NC.savedVars
    if not sv or not sv.bossTimersEnabled or IsInGroupInstance() then return end
    if not targetName or targetName == "" then return end

    local cleanTarget = zo_strformat("<<1>>", targetName)

    if lastEliteName and cleanTarget == lastEliteName then
        if (GetGameTimeMilliseconds() - lastEliteTime) < 45000 then
            AddBossTimer(cleanTarget)
            lastEliteName = nil
        end
    end
end

function NC.InitBossTimers()
    CreateBossTimersUI()

    local em = EVENT_MANAGER
    em:RegisterForEvent("NecroCat_Boss_State", EVENT_UNIT_DEATH_STATE_CHANGED, OnUnitDeathStateChanged)
    em:RegisterForEvent("NecroCat_Boss_List", EVENT_BOSSES_CHANGED, OnBossesChanged)
    em:RegisterForEvent("NecroCat_Boss_Reticle", EVENT_RETICLE_TARGET_CHANGED, OnReticleTargetChanged)
    em:RegisterForEvent("NecroCat_Boss_Combat", EVENT_COMBAT_EVENT, OnCombatDeath)
    em:AddFilterForEvent("NecroCat_Boss_Combat", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED_XP)
end