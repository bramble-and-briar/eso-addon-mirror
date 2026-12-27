local ZO_SavedVars = RaidTools.SavedVars
local LibAddonMenu2 = LibAddonMenu2 and RaidTools.LAM("HardCC")
local EVENT_MANAGER = RaidTools.Events("HardCC", "HardCC")
local NAME = "HardCC"

-- порядок = приоритет: если висит несколько, показывается верхний
-- seconds: сколько показывать, если игра не сообщила длительность
local TYPES = {
    { key = "stun", name = "ОГЛУШЕНИЕ", result = ACTION_RESULT_STUNNED, seconds = 3 },
    { key = "fear", name = "СТРАХ", result = ACTION_RESULT_FEARED, seconds = 3 },
    { key = "charm", name = "ОЧАРОВАНИЕ", result = ACTION_RESULT_CHARMED, seconds = 3 },
    { key = "levitate", name = "ПОДБРОС", result = ACTION_RESULT_LEVITATED, seconds = 2 },
    { key = "knockback", name = "ОТБРАСЫВАНИЕ", result = ACTION_RESULT_KNOCKBACK, seconds = 1.5 },
    { key = "disorient", name = "ДЕЗОРИЕНТАЦИЯ", result = ACTION_RESULT_DISORIENTED, seconds = 3 },
    { key = "root", name = "ОБЕЗДВИЖИВАНИЕ", result = ACTION_RESULT_ROOTED, seconds = 3 },
}

local defaults = {
    enabled = true,
    stun = true, fear = true, charm = true, levitate = true,
    knockback = true, disorient = true, root = true,
    icon = true, size = 128, x = 0, y = 0, opacity = 0.9,
    label = true, timer = true,
    blur = true,
    ignored = {}, -- abilityId -> true
}

local sv, window, iconControl, labelControl, fragment
local active = {}    -- abilityId -> { type, start, finish }
local durations = {} -- abilityId -> { time, seconds }
local unlocked, blurred, debugOn, blurFailed = false, false, false, false

local function now() return GetGameTimeSeconds() end

local function hudShowing()
    return HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()
end

local function setBlur(value)
    if value == blurred or blurFailed then return end
    local effect = value and FULLSCREEN_EFFECT_UNIFORM_BLUR or FULLSCREEN_EFFECT_NONE
    local ok, err = pcall(SetFullscreenEffect, effect)
    if ok then
        blurred = value
    else
        blurFailed = true
        d("Hard CC: игра не дала включить размытие: " .. tostring(err))
    end
end

-- самый приоритетный из действующих контролей
local function current()
    local time, best, bestId = now(), nil, nil
    for id, cc in pairs(active) do
        if cc.finish <= time or not sv[cc.type.key] then
            active[id] = nil
        elseif not best or cc.type.order < best.type.order
            or (cc.type.order == best.type.order and cc.finish > best.finish) then
            best, bestId = cc, id
        end
    end
    return best, bestId
end

local function update()
    local cc, id = current()
    local visible = sv.enabled and cc ~= nil
    setBlur(visible and sv.blur and hudShowing())

    local preview = unlocked and not cc
    iconControl:SetHidden(not (preview or (visible and sv.icon)))
    labelControl:SetHidden(not (preview or (visible and (sv.label or sv.timer))))
    if preview then
        iconControl:SetTexture("/esoui/art/icons/icon_missing.dds")
        labelControl:SetText("перетащите мышью")
    elseif visible then
        iconControl:SetTexture(GetAbilityIcon(id))
        local text = sv.label and cc.type.name or ""
        if sv.timer then text = text .. string.format(" %.1f", math.max(0, cc.finish - now())) end
        labelControl:SetText(text)
    end

    if not next(active) then EVENT_MANAGER:UnregisterForUpdate(NAME) end
end

local function refresh()
    EVENT_MANAGER:RegisterForUpdate(NAME, 50, update)
    update()
end

local function clearAll()
    active = {}
    update()
end

local function add(ccType, abilityId, seconds)
    active[abilityId] = { type = ccType, start = now(), finish = now() + seconds }
    refresh()
end

local function onCombat(_, result, isError, abilityName, _, _, _, sourceType, _, targetType,
        hitValue, _, _, _, _, _, abilityId)
    if isError or targetType ~= COMBAT_UNIT_TYPE_PLAYER then return end

    if result == ACTION_RESULT_EFFECT_FADED then
        if active[abilityId] then
            active[abilityId] = nil
            update()
        end
        return
    end

    local seconds = (hitValue >= 100 and hitValue <= 60000) and hitValue / 1000 or nil
    if result == ACTION_RESULT_EFFECT_GAINED_DURATION then
        if seconds then
            durations[abilityId] = { time = now(), seconds = seconds }
            local cc = active[abilityId]
            if cc and now() - cc.start < 0.5 then cc.finish = cc.start + seconds end
        end
        return
    end

    for _, ccType in ipairs(TYPES) do
        if ccType.result and result == ccType.result then
            if debugOn then
                d(string.format("Hard CC: %s, id %d, %s, источник %d, значение %d",
                    ccType.name, abilityId, abilityName, sourceType, hitValue))
            end
            -- свои умения (рывки, посадка на маунта) тоже дают "оглушение"
            if sourceType == COMBAT_UNIT_TYPE_PLAYER or sv.ignored[abilityId] or not sv[ccType.key] then return end
            local known = durations[abilityId]
            if known and now() - known.time < 0.5 then seconds = known.seconds end
            add(ccType, abilityId, seconds or ccType.seconds)
            return
        end
    end
end

local function applyLayout()
    window:SetDimensions(sv.size, sv.size)
    window:ClearAnchors()
    window:SetAnchor(CENTER, GuiRoot, CENTER, sv.x, sv.y)
    window:SetAlpha(sv.opacity)
    iconControl:SetDimensions(sv.size, sv.size)
    labelControl:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thick",
        math.max(18, zo_round(sv.size / 5))))
end

local function setUnlocked(value)
    if value == unlocked then return end
    unlocked = value
    window:SetMouseEnabled(value)
    window:SetMovable(value)
    if value then
        -- отцепляем от HUD, чтобы окно было видно поверх меню настроек
        HUD_SCENE:RemoveFragment(fragment)
        HUD_UI_SCENE:RemoveFragment(fragment)
        window:SetHidden(false)
    else
        HUD_SCENE:AddFragment(fragment)
        HUD_UI_SCENE:AddFragment(fragment)
        window:SetHidden(not hudShowing())
    end
    update()
end

local function createWindow()
    window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Window")
    window:SetClampedToScreen(true)
    iconControl = WINDOW_MANAGER:CreateControl(NAME .. "Icon", window, CT_TEXTURE)
    iconControl:SetAnchor(CENTER, window, CENTER, 0, 0)
    iconControl:SetHidden(true)
    labelControl = WINDOW_MANAGER:CreateControl(NAME .. "Label", window, CT_LABEL)
    labelControl:SetAnchor(TOP, window, BOTTOM, 0, 4)
    labelControl:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    labelControl:SetHidden(true)
    window:SetHandler("OnMoveStop", function()
        local x, y = window:GetCenter()
        local rootX, rootY = GuiRoot:GetCenter()
        sv.x, sv.y = zo_round(x - rootX), zo_round(y - rootY)
        applyLayout()
    end)
    fragment = ZO_SimpleSceneFragment:New(window)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    applyLayout()
end

local function test()
    add(TYPES[1], GetSlotBoundId(3), 3) -- картинка первого умения на панели
end

local function createSettings()
    local LAM = LibAddonMenu2
    local function option(kind, name, key, extra)
        local o = { type = kind, name = name,
            getFunc = function() return sv[key] end,
            setFunc = function(v) sv[key] = v; applyLayout(); update() end }
        for k, v in pairs(extra or {}) do o[k] = v end
        return o
    end
    local options = {
        option("checkbox", "Аддон включён", "enabled"),
        { type = "header", name = "На что реагировать" },
    }
    for _, ccType in ipairs(TYPES) do
        options[#options + 1] = option("checkbox", zo_strformat("<<C:1>>", zo_strlower(ccType.name)), ccType.key)
    end
    for _, o in ipairs({
        { type = "header", name = "Картинка" },
        option("checkbox", "Показывать картинку", "icon"),
        option("checkbox", "Название контроля", "label"),
        option("checkbox", "Таймер", "timer"),
        option("slider", "Размер", "size", { min = 48, max = 384, step = 8 }),
        option("slider", "Непрозрачность", "opacity", { min = 0.2, max = 1, step = 0.05, decimals = 2 }),
        { type = "checkbox", name = "Разблокировать и перетащить мышью",
            getFunc = function() return unlocked end, setFunc = setUnlocked },
        option("slider", "Смещение по горизонтали", "x", { min = -1280, max = 1280, step = 1 }),
        option("slider", "Смещение по вертикали", "y", { min = -720, max = 720, step = 1 }),
        { type = "button", name = "По центру",
            func = function() sv.x, sv.y = 0, 0; applyLayout() end },
        { type = "header", name = "Экран" },
        option("checkbox", "Размывать экран под контролем", "blur"),
        { type = "description", text = "Проверка: закройте меню и напишите /hcc test" },
    }) do
        options[#options + 1] = o
    end
    LAM:RegisterAddonPanel(NAME .. "Panel", { type = "panel", name = "Hard CC", registerForRefresh = true })
    LAM:RegisterOptionControls(NAME .. "Panel", options)
end

local function onLoaded(_, addon)
    if addon ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)

    for order, ccType in ipairs(TYPES) do ccType.order = order end
    sv = ZO_SavedVars:NewAccountWide("HardCCSaved", 1, nil, defaults)
    createWindow()
    createSettings()

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_COMBAT_EVENT, onCombat)
    EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_COMBAT_EVENT,
        REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_DEAD, clearAll)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, clearAll)

    SLASH_COMMANDS["/hcc"] = function(args)
        local ignore = tonumber(args:match("^ignore%s+(%d+)$"))
        if args == "test" then
            test()
        elseif args == "unlock" then
            setUnlocked(not unlocked)
        elseif args == "debug" then
            debugOn = not debugOn
            d("Hard CC debug: " .. (debugOn and "вкл" or "выкл"))
        elseif ignore then
            sv.ignored[ignore] = not sv.ignored[ignore] or nil
            active[ignore] = nil
            update()
            d(string.format("Hard CC: id %d %s", ignore, sv.ignored[ignore] and "игнорируется" or "снова учитывается"))
        else
            d("Hard CC: /hcc test | unlock | debug | ignore <id>")
        end
    end
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, onLoaded)
