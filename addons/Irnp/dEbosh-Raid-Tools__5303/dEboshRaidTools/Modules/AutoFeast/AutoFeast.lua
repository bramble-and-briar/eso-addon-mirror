local ZO_SavedVars = RaidTools.SavedVars
local LibAddonMenu2 = LibAddonMenu2 and RaidTools.LAM("AutoFeast")
local EVENT_MANAGER = RaidTools.Events("AutoFeast", "AutoFeast")
local NAME = "AutoFeast"
local TORTES = { 171323, 171329, 171432 }   -- Colovian, Molten, White-Gold
local TORTE_NAMES = { "Колловианский военный торт (+50%)", "Расплавленный военный торт (+100%)",
    "Бело-золотой военный торт (+150%)" }
local TORTE_SECONDS = 30 * 60

local defaults = {
    enabled = true,
    food = { id = 0, pve = true, pvp = true, early = 10, low = 10 },
    torte = { id = 0, pve = false, pvp = true, early = 0, low = 3 },
    combatRemind = true, combatSlot = false,
    screen = true, chat = true, seconds = 3, fontSize = 30, offsetY = -250,
    warn = { enabled = true, pve = true, pvp = true, minutes = 0, every = 60 },   -- "you have no food"
    torteLeft = 0, torteBuffs = {},   -- learned buff ids of war tortes
}

local sv, label
local pending                  -- a use waiting for confirmation
local retryAt = { food = 0, torte = 0 }
local blocked = {}             -- kinds stopped for safety, until the choice changes
local lastCount = {}           -- last seen size of the chosen stacks
local torteCount, buffsBefore, lastTick
local remindAt, previousSlot, foodSlot = 0, nil, nil
local warnAt = 0

local function isTorte(id)
    for _, torte in ipairs(TORTES) do
        if id == torte then return true end
    end
    return false
end

-- total number of an item in the backpack, its first slot, name and icon
local function findItem(id)
    local count, first = 0, nil
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if GetItemId(BAG_BACKPACK, slot) == id then
            count = count + GetSlotStackSize(BAG_BACKPACK, slot)
            first = first or slot
        end
    end
    if not first then return 0 end
    local name = zo_strformat("<<1>>", GetItemName(BAG_BACKPACK, first))
    return count, first, name, GetItemInfo(BAG_BACKPACK, first)
end

local function buffs()
    local list = {}
    for i = 1, GetNumBuffs("player") do
        local _, started, ending, _, _, icon, _, _, _, _, abilityId = GetUnitBuffInfo("player", i)
        list[#list + 1] = { id = abilityId, duration = ending - started,
            left = ending - GetFrameTimeSeconds(), icon = icon }
    end
    return list
end

local function snapshot()
    local seen = {}
    for _, buff in ipairs(buffs()) do seen[buff.id] = true end
    return seen
end

-- seconds left and full length of the food/drink or torte buff, 0 when there is none
local function timeLeft(kind)
    local lib = LIB_FOOD_DRINK_BUFF
    local best, duration = 0, 0
    for _, buff in ipairs(buffs()) do
        local match
        if kind == "food" then
            match = lib:IsAbilityAFoodBuff(buff.id) or lib:IsAbilityADrinkBuff(buff.id)
        else
            match = sv.torteBuffs[buff.id] or string.find(string.lower(buff.icon or ""), "ava_skill_boost", 1, true)
        end
        local left = buff.duration > 0 and buff.left or math.huge
        if match and left > best then best, duration = left, buff.duration end
    end
    -- own countdown, in case the torte buff is not recognised yet
    if kind == "torte" and sv.torteLeft > best then best, duration = sv.torteLeft, TORTE_SECONDS end
    return best, duration
end

-- is it time to eat? Never earlier than halfway, so a short food is not eaten over and over
local function isDue(kind)
    local left, duration = timeLeft(kind)
    return left <= math.min(sv[kind].early * 60, duration * 0.5)
end

local function allowedHere(cfg)
    if IsPlayerInAvAWorld() or IsActiveWorldBattleground() then return cfg.pvp end
    return cfg.pve
end

-- a torte has just been eaten (by us or by hand): remember its buff
local function learnTorte(before)
    for _, buff in ipairs(buffs()) do
        if buff.duration >= 25 * 60 and not before[buff.id] then
            sv.torteBuffs[buff.id] = true
            sv.torteLeft = buff.left
            return true
        end
    end
    return false
end

local function chat(text)
    if sv.chat then d("|cFFD060Auto Feast:|r " .. text) end
end

local function announce(text, icon, force)
    if not (sv.screen or force) then return end
    label:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thick", sv.fontSize))
    label:ClearAnchors()
    label:SetAnchor(CENTER, GuiRoot, CENTER, 0, sv.offsetY)
    local image = icon and string.format("|t%d:%d:%s|t ", sv.fontSize + 8, sv.fontSize + 8, icon) or ""
    label:SetText(image .. text)
    label.until_ = GetFrameTimeSeconds() + sv.seconds
    label:SetAlpha(1)
    label:SetHidden(false)
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Fade", 50, function()
        local left = label.until_ - GetFrameTimeSeconds()
        label:SetAlpha(math.max(0, math.min(1, left * 2)))
        if left <= 0 then
            label:SetHidden(true)
            EVENT_MANAGER:UnregisterForUpdate(NAME .. "Fade")
        end
    end)
end

local function checkStock(kind)
    local cfg = sv[kind]
    if cfg.id == 0 then return end
    local count, _, name = findItem(cfg.id)
    local last = lastCount[kind]
    lastCount[kind] = count
    cfg.name = name or cfg.name or "выбранный предмет"
    if last and count >= last then return end
    if count == 0 then
        chat("|cFF4040закончилось:|r " .. cfg.name)
    elseif count <= cfg.low then
        chat(string.format("заканчивается %s, осталось %d шт.", cfg.name, count))
    end
end

local function canEatNow()
    return not (IsUnitInCombat("player") or IsUnitDead("player") or IsUnitReincarnating("player")
        or IsUnitSwimming("player"))
end

local function confirm()
    local use = pending
    pending = nil
    if not use then return end
    local count = findItem(use.id)
    if count >= use.count then return end   -- the game refused, try again later
    local what = use.kind == "food" and "Еда съедена: " or "Тортик съеден: "
    announce(what .. use.name, use.icon)
    if use.kind == "torte" then
        if not learnTorte(use.before) then sv.torteLeft = TORTE_SECONDS end
    elseif timeLeft("food") == 0 then
        -- unknown food: better stop than eat the whole stack
        blocked.food = true
        chat(use.name .. " съедено, но бафф еды не распознан. Автоеда остановлена, выберите другое блюдо.")
    end
end

local function tryEat(kind)
    local cfg = sv[kind]
    if cfg.id == 0 or blocked[kind] or GetFrameTimeSeconds() < retryAt[kind] then return end
    if not allowedHere(cfg) or not isDue(kind) then return end
    local count, slot, name, icon = findItem(cfg.id)
    if not slot or GetItemCooldownInfo(BAG_BACKPACK, slot) > 0 then return end
    retryAt[kind] = GetFrameTimeSeconds() + 15
    pending = { kind = kind, id = cfg.id, count = count, name = name, icon = icon, before = snapshot() }
    CallSecureProtected("UseItem", BAG_BACKPACK, slot)
    zo_callLater(confirm, 1500)
    return true
end

-- the game does not let an addon eat in combat: remind, and if asked, ready the quickslot
local function combatHelp()
    local cfg = sv.food
    local needed = sv.enabled and sv.combatRemind and IsUnitInCombat("player") and not IsUnitDead("player")
        and cfg.id ~= 0 and allowedHere(cfg) and isDue("food")
    local count, _, name, icon
    if needed then count, _, name, icon = findItem(cfg.id) end
    if not needed or count == 0 then
        -- give the potion (or whatever was selected) back
        if previousSlot and GetCurrentQuickslot() == foodSlot then SetCurrentQuickslot(previousSlot) end
        previousSlot, foodSlot, remindAt = nil, nil, 0
        return
    end
    if sv.combatSlot and not previousSlot then
        for slot = 1, 8 do
            local link = GetSlotItemLink(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
            if GetItemLinkItemId(link) == cfg.id and slot ~= GetCurrentQuickslot() then
                previousSlot, foodSlot = GetCurrentQuickslot(), slot
                SetCurrentQuickslot(slot)
                break
            end
        end
    end
    if GetFrameTimeSeconds() >= remindAt then
        remindAt = GetFrameTimeSeconds() + 30
        announce("Пора поесть: " .. name .. " (быстрый слот)", icon)
    end
end

-- warn about missing food when auto eating is not going to take care of it
local function warnNoFood()
    local cfg = sv.warn
    if not cfg.enabled or not allowedHere(cfg) or IsUnitDead("player") then return end
    local left = timeLeft("food")
    if left > cfg.minutes * 60 then
        warnAt = 0
        return
    end
    local food = sv.food
    if sv.enabled and food.id ~= 0 and not blocked.food and allowedHere(food) and findItem(food.id) > 0 then return end
    local now = GetFrameTimeSeconds()
    if now < warnAt then return end
    warnAt = now + cfg.every
    local text = left == 0 and "Еда не съедена!"
        or string.format("Еда заканчивается: %d мин.", math.ceil(left / 60))
    announce("|cFF4040" .. text .. "|r", nil, true)
end

local function tick()
    local now = GetFrameTimeSeconds()
    sv.torteLeft = math.max(0, sv.torteLeft - (now - (lastTick or now)))
    lastTick = now

    -- learn from tortes eaten by hand
    local total = 0
    for _, id in ipairs(TORTES) do total = total + findItem(id) end
    if not pending and torteCount and total < torteCount then learnTorte(buffsBefore) end
    torteCount, buffsBefore = total, snapshot()

    checkStock("food")
    checkStock("torte")
    combatHelp()
    warnNoFood()
    if sv.enabled and not pending and canEatNow() then
        if not tryEat("food") then tryEat("torte") end
    end
end

local function choose(kind, id)
    sv[kind].id = id
    sv[kind].name = nil
    lastCount[kind] = nil
    blocked[kind] = nil
    retryAt[kind] = GetFrameTimeSeconds() + 5
end

local function foodChoices()
    local names, values, seen = { "Не есть" }, { 0 }, {}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local itemType = GetItemType(BAG_BACKPACK, slot)
        local id = GetItemId(BAG_BACKPACK, slot)
        if (itemType == ITEMTYPE_FOOD or itemType == ITEMTYPE_DRINK) and not isTorte(id) and not seen[id] then
            seen[id] = true
            local count, _, name = findItem(id)
            names[#names + 1] = string.format("%s (%d)", name, count)
            values[#values + 1] = id
        end
    end
    -- keep the chosen food in the list even when the stack is empty
    if sv.food.id ~= 0 and not seen[sv.food.id] then
        names[#names + 1] = (sv.food.name or "Выбранное") .. " (0)"
        values[#values + 1] = sv.food.id
    end
    return names, values
end

local function torteChoices()
    local names, values = { "Не есть" }, { 0 }
    for i, id in ipairs(TORTES) do
        names[#names + 1] = string.format("%s: %d шт.", TORTE_NAMES[i], (findItem(id)))
        values[#values + 1] = id
    end
    return names, values
end

local function refreshLists()
    if AutoFeastFoodList then AutoFeastFoodList:UpdateChoices(foodChoices()) end
    if AutoFeastTorteList then AutoFeastTorteList:UpdateChoices(torteChoices()) end
end

local function initSettings()
    local LAM = LibAddonMenu2
    local function option(kind, name, get, set, extra)
        local o = { type = kind, name = name, getFunc = get, setFunc = set }
        for k, v in pairs(extra or {}) do o[k] = v end
        return o
    end
    local function value(kind, name, tbl, key, extra)
        return option(kind, name, function() return tbl()[key] end, function(v) tbl()[key] = v end, extra)
    end
    local root = function() return sv end
    local function section(kind, title, choices, reference)
        local names, values = choices()
        local tbl = function() return sv[kind] end
        return { type = "submenu", name = title, controls = {
            option("dropdown", "Что есть", function() return sv[kind].id end, function(v) choose(kind, v) end,
                { choices = names, choicesValues = values, reference = reference }),
            value("checkbox", "Есть в PvE", tbl, "pve"),
            value("checkbox", "Есть в PvP (Сиродил, Имперский город, поля сражений)", tbl, "pvp"),
            value("slider", "Съедать заранее: за сколько минут до конца", tbl, "early", { min = 0, max = 60, step = 1 }),
            value("slider", "Предупреждать, когда осталось штук", tbl, "low", { min = 0, max = 100, step = 1 }),
        } }
    end

    local id = NAME .. "Panel"
    local panel = LAM:RegisterAddonPanel(id, { type = "panel", name = "Auto Feast", registerForRefresh = true })
    LAM:RegisterOptionControls(id, {
        value("checkbox", "Включить автоеду", root, "enabled"),
        section("food", "Еда и напитки", foodChoices, "AutoFeastFoodList"),
        section("torte", "Военные торты альянса", torteChoices, "AutoFeastTorteList"),
        { type = "button", name = "Обновить списки", func = refreshLists },
        { type = "submenu", name = "Если еда кончается в бою", controls = {
            value("checkbox", "Напоминать на экране", root, "combatRemind"),
            value("checkbox", "Выбирать еду в быстром слоте (потом вернуть прежний)", root, "combatSlot",
                { warning = "Пока еда не съедена, вместо зелья будет выбрана еда." }),
        } },
        { type = "submenu", name = "Предупреждение «еда не съедена»", controls = {
            value("checkbox", "Предупреждать, если нет еды", function() return sv.warn end, "enabled"),
            value("checkbox", "Предупреждать в PvE", function() return sv.warn end, "pve"),
            value("checkbox", "Предупреждать в PvP", function() return sv.warn end, "pvp"),
            value("slider", "За сколько минут до конца (0 = когда уже нет)", function() return sv.warn end, "minutes",
                { min = 0, max = 30, step = 1 }),
            value("slider", "Повторять каждые, сек.", function() return sv.warn end, "every",
                { min = 10, max = 300, step = 10 }),
        } },
        { type = "submenu", name = "Уведомления", controls = {
            value("checkbox", "Надпись на экране", root, "screen"),
            value("checkbox", "Сообщения в чат о запасах", root, "chat"),
            value("slider", "Размер надписи", root, "fontSize", { min = 18, max = 54, step = 1 }),
            value("slider", "Сколько секунд показывать", root, "seconds", { min = 1, max = 10, step = 1 }),
            value("slider", "Положение по вертикали", root, "offsetY", { min = -500, max = 500, step = 10 }),
            { type = "button", name = "Показать пример",
                func = function() announce("Еда съедена: пример") end },
        } },
    })
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(opened)
        if opened == RaidTools.panel then refreshLists() end
    end)
end

local function onLoaded(_, addon)
    if addon ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewCharacterIdSettings("AutoFeastSaved", 1, nil, defaults)

    local window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Window")
    window:SetAnchorFill(GuiRoot)
    window:SetDrawTier(DT_HIGH)
    label = WINDOW_MANAGER:CreateControl(nil, window, CT_LABEL)
    label:SetHidden(true)

    initSettings()
    SLASH_COMMANDS["/feast"] = function()
        sv.enabled = not sv.enabled
        d("Auto Feast: " .. (sv.enabled and "включён" or "выключен"))
    end
    -- eat right after a fight instead of waiting out the retry pause
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        if not inCombat then retryAt.food, retryAt.torte = 0, 0 end
    end)
    -- the first check waits until buffs and bags are there after loading
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForUpdate(NAME)
        lastTick = GetFrameTimeSeconds()
        zo_callLater(function() EVENT_MANAGER:RegisterForUpdate(NAME, 2000, tick) end, 5000)
    end)
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, onLoaded)
