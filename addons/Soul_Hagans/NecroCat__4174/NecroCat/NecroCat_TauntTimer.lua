local NC = NecroCat

NC.TauntTimer = {}

local TAUNT_ABILITY_ID = 38254
local TAUNT_COUNTER_ABILITY_ID = 52790
local TAUNT_IMMUNE_ABILITY_ID = 52788
local GetGameTimeMilliseconds = GetGameTimeMilliseconds

local tauntControl = nil ---@type any
local tauntLabel = nil ---@type any

local activeTauntEnd = 0
local activeTauntIsMine = false
local overtauntStacks = 0
local overtauntImmuneEnd = 0

-- Форматирование и покраска времени
local function UpdateTauntDisplay()
    if not tauntLabel or not tauntControl then return end
    local sv = NC.savedVars
    if not sv or not sv.tauntTimerEnabled then
        tauntControl:SetHidden(true)
        return
    end

    local now = GetGameTimeMilliseconds()

    -- 1. РЕЖИМ ПЕРЕТАУНТА (ИММУНИТЕТ)
    if overtauntImmuneEnd > 0 then
        local immuneRemainMs = overtauntImmuneEnd - now
        if immuneRemainMs <= 0 then
            overtauntImmuneEnd = 0
        else
            local sec = math.ceil(immuneRemainMs / 1000)
            local immuneText = GetString(SI_NC_TAUNT_IMMUNE)
            if not immuneText or immuneText == "" then immuneText = "ИММУН" end

            tauntLabel:SetText(string.format("%s %d", immuneText, sec))
            tauntLabel:SetColor(1, 0.1, 0.1, 1) -- Ярко-красный тревожный цвет
            tauntControl:SetHidden(false)
            return
        end
    end

    -- 2. ОБЫЧНЫЙ ТАЙМЕР ТАУНТА
    if activeTauntEnd == 0 then
        tauntControl:SetHidden(true)
        return
    end

    local remainMs = activeTauntEnd - now
    if remainMs <= 0 then
        activeTauntEnd = 0
        tauntControl:SetHidden(true)
        return
    end

    local remainSec = math.ceil(remainMs / 1000)

    -- Если есть 2 стака — показываем предупреждение [2]
    if overtauntStacks >= 4 then
        tauntLabel:SetText(string.format("|cFF3333[%d]|r %d", overtauntStacks, remainSec))
    elseif overtauntStacks >= 2 then
        tauntLabel:SetText(string.format("|cFF9900[%d]|r %d", overtauntStacks, remainSec))
    else
        tauntLabel:SetText(tostring(remainSec))
    end

    -- Подбор цвета цифры
    local c
    if activeTauntIsMine then
        if remainSec <= 2 then
            c = sv.tauntColorMineCrit or { 1, 0.2, 0.2, 1 }
        elseif remainSec <= 5 then
            c = sv.tauntColorMineWarn or { 1, 0.6, 0, 1 }
        else
            c = sv.tauntColorMineSafe or { 0, 1, 0, 1 }
        end
    else
        if remainSec <= 5 then
            c = sv.tauntColorOtherWarn or { 1, 0.4, 0.8, 1 }
        else
            c = sv.tauntColorOtherSafe or { 0.2, 0.6, 1, 1 }
        end
    end

    tauntLabel:SetColor(c[1], c[2], c[3], c[4] or 1)
    tauntControl:SetHidden(false)
end

-- Скан дебаффов таунта и перетаунта на текущей цели
local function ScanTargetTaunt()
    local sv = NC.savedVars
    if not sv or not sv.tauntTimerEnabled then return end

    if not DoesUnitExist("reticleover") or IsUnitDead("reticleover") then
        activeTauntEnd = 0
        overtauntStacks = 0
        overtauntImmuneEnd = 0
        if tauntControl then tauntControl:SetHidden(true) end
        return
    end

    local numBuffs = GetNumBuffs("reticleover")
    local foundTaunt = false
    local foundCounter = false
    local foundImmune = false

    for i = 1, numBuffs do
        local _, _, timeEnding, _, stackCount, _, _, _, _, _, abilityId, _, castByPlayer = GetUnitBuffInfo("reticleover", i)

        -- Обычный таунт
        if abilityId == TAUNT_ABILITY_ID then
            activeTauntEnd = timeEnding * 1000
            activeTauntIsMine = (castByPlayer == true)
            foundTaunt = true

        -- Невосприимчивость к провоцированию (Иммунитет)
        elseif abilityId == TAUNT_IMMUNE_ABILITY_ID then
            overtauntImmuneEnd = timeEnding * 1000
            foundImmune = true

        -- Счетчик провоцирования (Стаки перетаунта)
        elseif abilityId == TAUNT_COUNTER_ABILITY_ID then
            overtauntStacks = math.max(1, stackCount or 1)
            foundCounter = true
        end
    end

    if not foundTaunt then
        activeTauntEnd = 0
    end
    if not foundCounter then
        overtauntStacks = 0
    end
    if not foundImmune then
        overtauntImmuneEnd = 0
    end

    UpdateTauntDisplay()
end

-- Применение настроек позиции и размера
function NC.TauntTimer.ApplySettings()
    if not tauntControl or not tauntLabel then return end
    local sv = NC.savedVars
    if not sv then return end

    local offX = sv.tauntTimerOffsetX or 0
    local offY = sv.tauntTimerOffsetY or 0
    local size = sv.tauntTimerSize or 24

    tauntControl:ClearAnchors()
    tauntControl:SetAnchor(CENTER, GuiRoot, CENTER, offX, offY)
    tauntLabel:SetFont(string.format("$(BOLD_FONT)|%d|thick-outline", size))

    if not sv.tauntTimerEnabled then
        tauntControl:SetHidden(true)
    end
end

-- Создание UI контрола
local function CreateTauntUI()
    if tauntControl then return end

    local ctrl = WINDOW_MANAGER:CreateTopLevelWindow("NecroCat_TauntTimerFrame")
    ctrl:SetDimensions(140, 40)
    ctrl:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    ctrl:SetDrawTier(DT_HIGH)
    ctrl:SetClampedToScreen(true)
    ctrl:SetHidden(true)

    local lbl = WINDOW_MANAGER:CreateControl("$(parent)Label", ctrl, CT_LABEL)
    lbl:SetAnchor(CENTER, ctrl, CENTER, 0, 0)
    lbl:SetFont("$(BOLD_FONT)|24|thick-outline")
    lbl:SetHorizontalAlignment(TEXT_ALIGN_CENTER)

    tauntControl = ctrl
    tauntLabel = lbl

    NC.TauntTimer.ApplySettings()

    -- Быстрый цикл проверки времени (раз в 100мс)
    EVENT_MANAGER:RegisterForUpdate("NecroCat_TauntTimer_Tick", 100, function()
        if activeTauntEnd > 0 or overtauntImmuneEnd > 0 then
            UpdateTauntDisplay()
        end
    end)
end

function NC.InitTauntTimer()
    local sv = NC.savedVars
    if not sv or not sv.tauntTimerEnabled then
        return
    end

    CreateTauntUI()

    local em = EVENT_MANAGER
    em:RegisterForEvent("NecroCat_Taunt_Reticle", EVENT_RETICLE_TARGET_CHANGED, ScanTargetTaunt)
    em:RegisterForEvent("NecroCat_Taunt_Effect", EVENT_EFFECT_CHANGED, function(_, _, _, _, unitTag)
        if unitTag == "reticleover" then
            ScanTargetTaunt()
        end
    end)
    em:AddFilterForEvent("NecroCat_Taunt_Effect", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "reticleover")
end