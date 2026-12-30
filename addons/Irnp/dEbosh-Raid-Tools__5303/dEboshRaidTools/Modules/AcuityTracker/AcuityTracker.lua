local L = RaidTools.L
-- Mechanical Acuity of the group: stacks on a player right now, then the cooldown of the set.
-- Only this set is tracked. Everything is read from the buffs the game shows on group members,
-- so the others do not need the addon. The cooldown itself is not visible: it is counted from
-- the moment the stacks reached the maximum or ended.
local ZO_SavedVars = RaidTools.SavedVars
local LibAddonMenu2 = LibAddonMenu2 and RaidTools.LAM("AcuityTracker")
local EVENT_MANAGER = RaidTools.Events("AcuityTracker", "AcuityTracker")
local NAME = "AcuityTracker"
local PREFIX = "dEboshRaidTools_Acuity"

local ITEM_LINK = "|H1:item:131168:364:50:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h" -- any item of the set
local KNOWN_IDS = { [99204] = true, [164087] = true }
local NAMES = { "mechanical acuity", "механическая точность" } -- the client's own name is added on load
local LONG_EFFECT = 10   -- s: an effect this long is the cooldown itself, not a stack
local DEFAULT_ICON = "/esoui/art/icons/gear_clockwork_medium_head_a.dds"
local MAX_PIPS = 10

local defaults = {
    left = 600, top = 480, scale = 1, width = 260, rowHeight = 26, gap = 2, growUp = false,
    showStacks = true, showCooldown = true, showReady = true, readySeconds = 2,
    showSelf = true, onlyCombat = false, onlyPvP = false, onlyCrown = false,
    sort = "state", maxRows = 12,
    title = false, icon = true, decimals = true, characterNames = false,
    fontSize = 17, fontStyle = "soft-shadow-thin",
    bgAlpha = 0.6, barAlpha = 0.85,
    stackColor = { 0.95, 0.7, 0.2 }, fullColor = { 1, 0.3, 0.2 },
    cooldownColor = { 0.35, 0.45, 0.6 }, readyColor = { 0.3, 0.9, 0.4 },
    cooldown = 25, maxStacks = 5,
}

local sv, window, fragment, header
local players = {}      -- @account -> { stacks, stackEnd, cdStart, cdEnd, readyEnd, id, label, test }
local controls = {}     -- row number -> control
local isAcuity = {}     -- abilityId -> bool
local sorted = {}
local running, unlocked, scanning = false, false, false

local function now() return GetGameTimeSeconds() end

---------------------------------------------------------------- tracking
local function clean(name) return zo_strlower((name:gsub("%^.*$", ""))) end

local function matches(abilityId)
    local known = isAcuity[abilityId]
    if known == nil then
        known = KNOWN_IDS[abilityId] == true
        local name = clean(GetAbilityName(abilityId))
        for _, wanted in ipairs(NAMES) do
            if name ~= "" and string.find(name, wanted, 1, true) then known = true end
        end
        isAcuity[abilityId] = known
    end
    return known
end

local function watched(unitTag)
    if IsUnitGrouped("player") then return string.sub(unitTag, 1, 5) == "group" end
    return unitTag == "player"
end

local function startCooldown(p, from)
    p.cdStart, p.cdEnd, p.readyEnd = from, from + sv.cooldown, nil
end

local refresh -- defined with the drawing

local function apply(change, unitTag, beginTime, endTime, stackCount, abilityId)
    if not matches(abilityId) or not watched(unitTag) then return end
    local account = GetUnitDisplayName(unitTag)
    if not account or account == "" then return end
    local p = players[account]
    local time = now()

    if change == EFFECT_RESULT_FADED then
        -- the end of the stacks starts the cooldown, unless the maximum has started it already
        if p and p.stacks > 0 and p.id == abilityId then
            p.stacks = 0
            if not p.cdEnd or p.cdEnd <= time then startCooldown(p, time) end
            refresh()
        end
        return
    end

    if not p or p.test then
        p = { account = account, stacks = 0 }
        players[account] = p
    end
    p.label = sv.characterNames and zo_strformat("<<1>>", GetUnitName(unitTag)) or account

    if endTime - beginTime >= LONG_EFFECT then
        p.cdStart, p.cdEnd, p.readyEnd = beginTime, endTime, nil
        refresh()
        return
    end
    local stacks = math.max(1, stackCount or 1)
    local grown = stacks > p.stacks
    -- a new series of stacks means that the cooldown is over, whatever our own count says
    if p.stacks == 0 then p.cdStart, p.cdEnd, p.readyEnd = nil, nil, nil end
    p.stacks, p.id = stacks, abilityId
    p.stackStart = beginTime
    p.stackEnd = endTime > beginTime and endTime or time + 4
    if stacks >= sv.maxStacks and grown then startCooldown(p, time) end
    refresh()
end

local function onEffect(_, change, _, _, unitTag, beginTime, endTime, stackCount, _, _, _, _, _, _, _, abilityId)
    if scanning and change ~= EFFECT_RESULT_FADED and (stackCount or 0) > 0 then
        d(string.format(L("%s: %d %s, стаков %d, %.1f с%s"), GetUnitDisplayName(unitTag), abilityId,
            clean(GetAbilityName(abilityId)), stackCount, endTime - beginTime,
            matches(abilityId) and "  |c40FF40<- Acuity|r" or ""))
    end
    apply(change, unitTag, beginTime, endTime, stackCount, abilityId)
end

-- after a loading screen or a group change: forget those who left, pick up running buffs
local function rescan()
    local present = {}
    local function scan(tag)
        present[GetUnitDisplayName(tag)] = true
        for i = 1, GetNumBuffs(tag) do
            local _, started, ending, _, stacks, _, _, _, _, _, abilityId = GetUnitBuffInfo(tag, i)
            if matches(abilityId) then apply(EFFECT_RESULT_UPDATED, tag, started, ending, stacks, abilityId) end
        end
    end
    if IsUnitGrouped("player") then
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            if tag then scan(tag) end
        end
    else
        scan("player")
    end
    for account, p in pairs(players) do
        if not present[account] and not p.test then players[account] = nil end
    end
    refresh()
end

---------------------------------------------------------------- drawing
local function allowed()
    if unlocked then return true end
    if sv.onlyCombat and not IsUnitInCombat("player") then return false end
    if sv.onlyPvP and not (IsPlayerInAvAWorld() or IsActiveWorldBattleground()) then return false end
    if sv.onlyCrown and IsUnitGrouped("player") and not IsUnitGroupLeader("player") then return false end
    return true
end

-- moves a player to the next state; returns the state to draw or nil
local function advance(p, time)
    if p.stacks > 0 and time > p.stackEnd + 0.3 then -- the end of the buff was not reported
        p.stacks = 0
        if not p.cdEnd or p.cdEnd <= p.stackEnd then startCooldown(p, p.stackEnd) end
    end
    if p.stacks > 0 then return sv.showStacks and "stacks" or nil end
    if p.cdEnd and time < p.cdEnd then return sv.showCooldown and "cooldown" or nil end
    if p.cdEnd and not p.readyEnd then p.readyEnd = p.cdEnd + sv.readySeconds end
    if p.readyEnd and time < p.readyEnd then return sv.showReady and "ready" or nil end
    players[p.account] = nil
end

local ORDER = { stacks = 1, ready = 2, cooldown = 3 }
local function compare(a, b)
    if sv.sort == "state" then
        if a.state ~= b.state then return ORDER[a.state] < ORDER[b.state] end
        if a.state == "stacks" and a.stacks ~= b.stacks then return a.stacks > b.stacks end
        if a.state == "cooldown" and a.cdEnd ~= b.cdEnd then return a.cdEnd < b.cdEnd end
    end
    return a.account < b.account
end

local function font(size)
    local text = string.format("$(BOLD_FONT)|%d", size)
    return sv.fontStyle ~= "none" and text .. "|" .. sv.fontStyle or text
end

local function child(row, name, kind)
    local control = WINDOW_MANAGER:CreateControl(row:GetName() .. name, row, kind)
    return control
end

local function getRow(i)
    if controls[i] then return controls[i] end
    local row = WINDOW_MANAGER:CreateControl(PREFIX .. "Row" .. i, window, CT_CONTROL)
    row.bg = child(row, "Bg", CT_BACKDROP)
    row.bg:SetAnchorFill(row)
    row.bg:SetEdgeColor(0, 0, 0, 0)
    row.icon = child(row, "Icon", CT_TEXTURE)
    row.bar = child(row, "Bar", CT_TEXTURE)
    row.pips = {}
    for n = 1, MAX_PIPS do row.pips[n] = child(row, "Pip" .. n, CT_TEXTURE) end
    row.name = child(row, "Name", CT_LABEL)
    row.name:SetMaxLineCount(1)
    row.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.name:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    row.value = child(row, "Value", CT_LABEL)
    row.value:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    row.value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    for _, control in ipairs({ row.icon, row.bar }) do control:SetDrawLevel(1) end
    for _, pip in ipairs(row.pips) do pip:SetDrawLevel(2) end
    row.name:SetDrawLevel(3)
    row.value:SetDrawLevel(3)
    controls[i] = row
    return row
end

local function headerHeight() return sv.title and sv.fontSize + 8 or 0 end

local function layoutRow(row, i)
    local h = sv.rowHeight
    local left = sv.icon and h + 2 or 0
    row:SetDimensions(sv.width, h)
    row:ClearAnchors()
    local y = (i - 1) * (h + sv.gap)
    if sv.growUp then
        row:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, 0, -y)
    else
        row:SetAnchor(TOPLEFT, window, TOPLEFT, 0, y + headerHeight())
    end
    row.bg:SetCenterColor(0, 0, 0, sv.bgAlpha)
    row.icon:ClearAnchors()
    row.icon:SetAnchor(LEFT, row, LEFT, 0, 0)
    row.icon:SetDimensions(h, h)
    row.icon:SetHidden(not sv.icon)
    row.bar:ClearAnchors()
    row.bar:SetAnchor(LEFT, row, LEFT, left, 0)
    local valueWidth = sv.fontSize * 4
    row.name:SetFont(font(sv.fontSize))
    row.name:ClearAnchors()
    row.name:SetAnchor(LEFT, row, LEFT, left + 6, 0)
    row.name:SetDimensions(math.max(20, sv.width - left - valueWidth - 14), h)
    row.value:SetFont(font(sv.fontSize))
    row.value:ClearAnchors()
    row.value:SetAnchor(RIGHT, row, RIGHT, -6, 0)
    row.value:SetDimensions(valueWidth, h)

    local full, count = sv.width - left, math.min(MAX_PIPS, sv.maxStacks)
    local size = (full - (count - 1) * 2) / count
    for n, pip in ipairs(row.pips) do
        pip:ClearAnchors()
        pip:SetAnchor(LEFT, row, LEFT, left + (n - 1) * (size + 2), 0)
        pip:SetDimensions(size, h - 4)
    end
    row.full, row.styled = full, true
end

local function seconds(value)
    return string.format(sv.decimals and "%.1f" or "%d", sv.decimals and value or math.ceil(value))
end

local function drawRow(row, p, time)
    if not row.styled then return end
    local icon = p.id and GetAbilityIcon(p.id) or DEFAULT_ICON
    if icon == "" or string.find(icon, "icon_missing", 1, true) then icon = DEFAULT_ICON end
    row.icon:SetTexture(icon)
    row.name:SetText(p.label or p.account)
    local stacks = p.state == "stacks"
    row.bar:SetHidden(stacks)
    local alpha, h = sv.barAlpha, sv.rowHeight - 4
    if stacks then
        local full = p.stacks >= sv.maxStacks
        local c = full and sv.fullColor or sv.stackColor
        for n, pip in ipairs(row.pips) do
            pip:SetHidden(n > sv.maxStacks)
            local lit = n <= p.stacks
            pip:SetColor(c[1], c[2], c[3], lit and alpha or alpha * 0.18)
        end
        row.value:SetText(string.format("%d/%d", p.stacks, sv.maxStacks))
    else
        for _, pip in ipairs(row.pips) do pip:SetHidden(true) end
        if p.state == "cooldown" then
            local c = sv.cooldownColor
            local left = p.cdEnd - time
            row.bar:SetDimensions(math.max(1, row.full * math.min(1, left / math.max(0.1, p.cdEnd - p.cdStart))), h)
            row.bar:SetColor(c[1], c[2], c[3], alpha)
            row.value:SetText(seconds(left))
        else
            local c = sv.readyColor
            row.bar:SetDimensions(row.full, h)
            row.bar:SetColor(c[1], c[2], c[3], alpha * (0.65 + 0.35 * math.sin(time * 10)))
            row.value:SetText(L("готов"))
        end
    end
end

local function draw()
    local time = now()
    for i = #sorted, 1, -1 do sorted[i] = nil end
    local visible = allowed()
    for _, p in pairs(players) do
        p.state = advance(p, time)
        local own = not sv.showSelf and p.account == GetUnitDisplayName("player")
        if p.state and visible and not own then sorted[#sorted + 1] = p end
    end
    table.sort(sorted, compare)
    local shown = math.min(#sorted, sv.maxRows)
    for i = 1, shown do
        local row = getRow(i)
        if not row.styled then layoutRow(row, i) end
        drawRow(row, sorted[i], time)
        row:SetHidden(false)
    end
    for i = shown + 1, #controls do controls[i]:SetHidden(true) end
    header:SetHidden(not sv.title or shown == 0)
    if not next(players) and running then
        running = false
        EVENT_MANAGER:UnregisterForUpdate(NAME)
    end
end

function refresh()
    if not next(players) and not running then return end
    if not running then
        running = true
        EVENT_MANAGER:RegisterForUpdate(NAME, 50, draw)
    end
    draw()
end

-- sizes, fonts and position after a settings change
local function restyle()
    window:SetScale(sv.scale)
    window:ClearAnchors()
    window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.left, sv.top)
    window:SetDimensions(sv.width, sv.rowHeight + headerHeight())
    header:SetFont(font(sv.fontSize))
    header:ClearAnchors()
    if sv.growUp then
        header:SetAnchor(TOPLEFT, window, BOTTOMLEFT, 2, 2)
    else
        header:SetAnchor(TOPLEFT, window, TOPLEFT, 2, 2)
    end
    for _, row in ipairs(controls) do row.styled = false end
    draw()
end

local function test()
    local time = now()
    local long = unlocked and 3600 or 0 -- while the window is being placed the rows stay
    local function put(i, p)
        p.account, p.label, p.test = "@test" .. i, L("@Игрок") .. i, true
        players[p.account] = p
    end
    local max = sv.maxStacks
    put(1, { stacks = max, stackStart = time, stackEnd = time + 4 + long })
    put(2, { stacks = math.max(1, math.floor(max / 2)), stackStart = time, stackEnd = time + 6 + long })
    put(3, { stacks = 0, cdStart = time - 5, cdEnd = time + 8 + long })
    put(4, { stacks = 0, cdStart = time - 5, cdEnd = time + 3 + long })
    refresh()
end

local function clearTest()
    for account, p in pairs(players) do
        if p.test then players[account] = nil end
    end
    refresh()
end

local function setUnlocked(value)
    if value == unlocked then return end
    unlocked = value
    window:SetMovable(value)
    window:SetMouseEnabled(value)
    if value then
        HUD_SCENE:RemoveFragment(fragment)
        HUD_UI_SCENE:RemoveFragment(fragment)
        window:SetHidden(false)
        test()
    else
        HUD_SCENE:AddFragment(fragment)
        HUD_UI_SCENE:AddFragment(fragment)
        window:SetHidden(not (HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()))
        clearTest()
    end
end

local function createWindow()
    window = WINDOW_MANAGER:CreateTopLevelWindow(PREFIX .. "Window")
    window:SetClampedToScreen(true)
    window:SetHandler("OnMoveStop", function() sv.left, sv.top = window:GetLeft(), window:GetTop() end)
    header = WINDOW_MANAGER:CreateControl(PREFIX .. "Header", window, CT_LABEL)
    header:SetText("Acuity Tracker")
    header:SetColor(1, 0.82, 0.38, 1)
    header:SetHidden(true)
    fragment = ZO_SimpleSceneFragment:New(window)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    restyle()
end

---------------------------------------------------------------- settings
local function initSettings()
    local LAM = LibAddonMenu2
    if not LAM then return end
    local function option(kind, name, key, extra)
        local o = { type = kind, name = name, getFunc = function() return sv[key] end,
            setFunc = function(v) sv[key] = v; restyle() end }
        if kind == "colorpicker" then
            o.getFunc = function() return unpack(sv[key]) end
            o.setFunc = function(r, g, b) sv[key] = { r, g, b }; restyle() end
        end
        for k, v in pairs(extra or {}) do o[k] = v end
        return o
    end
    local function check(name, key, tooltip) return option("checkbox", name, key, { tooltip = tooltip }) end
    local function slider(name, key, min, max, step, tooltip)
        return option("slider", name, key, { min = min, max = max, step = step, decimals = 2, tooltip = tooltip })
    end
    local function category(name, controlsList) return { type = "submenu", name = name, controls = controlsList } end

    LAM:RegisterAddonPanel(NAME .. "Panel", { type = "panel", name = "Acuity Tracker", registerForRefresh = true })
    LAM:RegisterOptionControls(NAME .. "Panel", {
        category("Окно", {
            { type = "description", text = "Показывает, у кого в группе работает «Механическая точность»: стаки, затем откат. "
                .. "Когда у всех всё готово, окна нет. Остальным аддон не нужен." },
            { type = "checkbox", name = "Разблокировать и перетащить мышью",
                getFunc = function() return unlocked end, setFunc = setUnlocked },
            { type = "button", name = "Тест", func = test, tooltip = "Пробные строки. Закройте меню, чтобы их увидеть." },
            slider("Масштаб", "scale", 0.5, 2, 0.05),
            check("Новые строки растут вверх", "growUp"),
            check("Заголовок окна", "title"),
        }),
        category("Что показывать", {
            check("Стаки", "showStacks"),
            check("Откат", "showCooldown"),
            check("Надпись «готов» после отката", "showReady"),
            slider("Сколько секунд показывать «готов»", "readySeconds", 0.5, 10, 0.5),
            check("Себя", "showSelf"),
            check("Только в бою", "onlyCombat"),
            check("Только в PvP", "onlyPvP"),
            check("В группе только когда корона у меня", "onlyCrown"),
            option("dropdown", "Порядок строк", "sort", { choices = { "Сначала стаки, потом откат", "По нику" },
                choicesValues = { "state", "name" } }),
            slider("Сколько строк показывать", "maxRows", 1, 24, 1),
            check("Имя персонажа вместо @ника", "characterNames"),
            check("Десятые доли секунды", "decimals"),
        }),
        category("Размеры и текст", {
            slider("Ширина", "width", 140, 600, 10),
            slider("Высота строки", "rowHeight", 16, 50, 1),
            slider("Расстояние между строками", "gap", 0, 20, 1),
            check("Иконка", "icon"),
            slider("Размер шрифта", "fontSize", 10, 32, 1),
            option("dropdown", "Стиль текста", "fontStyle", {
                choices = { "без эффекта", "тень", "мягкая тень", "мягкая тень, толстая", "контур", "толстый контур" },
                choicesValues = { "none", "shadow", "soft-shadow-thin", "soft-shadow-thick", "outline", "thick-outline" } }),
            slider("Непрозрачность подложки", "bgAlpha", 0, 1, 0.05),
            slider("Непрозрачность полосок", "barAlpha", 0.1, 1, 0.05),
        }),
        category("Цвета", {
            option("colorpicker", "Стаки копятся", "stackColor"),
            option("colorpicker", "Стаков максимум", "fullColor"),
            option("colorpicker", "Идёт откат", "cooldownColor"),
            option("colorpicker", "Готов", "readyColor"),
        }),
        category("Набор", {
            { type = "description", text = "Меняйте, только если разработчики игры изменили набор. "
                .. "Описание набора из игры: /acuity info" },
            slider("Откат набора, сек", "cooldown", 5, 60, 1, "Отсчёт идёт от максимума стаков или от их окончания."),
            slider("Максимум стаков", "maxStacks", 1, MAX_PIPS, 1),
        }),
    })
end

---------------------------------------------------------------- start
local function printInfo()
    local hasSet, name, bonuses = GetItemLinkSetInfo(ITEM_LINK, false)
    if not hasSet then d(L("Acuity Tracker: игра не вернула описание набора")) return end
    d("Acuity Tracker: " .. zo_strformat("<<1>>", name))
    for i = 1, bonuses do
        local _, text = GetItemLinkSetBonusInfo(ITEM_LINK, false, i)
        d(text)
    end
end

local function onLoaded(_, addon)
    if addon ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("AcuityTrackerSV", 1, nil, defaults)

    local hasSet, setName = GetItemLinkSetInfo(ITEM_LINK, false)
    if hasSet and setName ~= "" then NAMES[#NAMES + 1] = clean(setName) end

    createWindow()
    initSettings()
    RaidTools.AddMover(setUnlocked)

    for tag, filter in pairs({ group = REGISTER_FILTER_UNIT_TAG_PREFIX, player = REGISTER_FILTER_UNIT_TAG }) do
        EVENT_MANAGER:RegisterForEvent(NAME .. tag, EVENT_EFFECT_CHANGED, onEffect)
        EVENT_MANAGER:AddFilterForEvent(NAME .. tag, EVENT_EFFECT_CHANGED, filter, tag)
    end
    for _, event in ipairs({ EVENT_PLAYER_ACTIVATED, EVENT_GROUP_MEMBER_JOINED, EVENT_GROUP_MEMBER_LEFT }) do
        EVENT_MANAGER:RegisterForEvent(NAME, event, rescan)
    end

    -- /acuity = test rows, unlock, info = set description, scan = effects with stacks on the group
    SLASH_COMMANDS["/acuity"] = function(args)
        local command = zo_strlower(args or ""):match("^%s*(%S*)")
        if command == "" or command == "test" then
            test()
        elseif command == "unlock" then
            setUnlocked(not unlocked)
        elseif command == "info" then
            printInfo()
        elseif command == "scan" then
            scanning = not scanning
            d(L("Acuity Tracker: вывод эффектов со стаками ") .. (scanning and L("включён") or L("выключен")))
        else
            d(L("Acuity Tracker: /acuity (тест) | unlock | info | scan"))
        end
    end
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, onLoaded)
