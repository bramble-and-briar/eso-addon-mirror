-- .Ebosh Raid Tools 1.1.1, @Irnp. Sources and authors: CREDITS.txt
local RT = { name = "dEboshRaidTools", version = "1.1.1" }
RaidTools = RT

local EM = EVENT_MANAGER
local function L(text) return RT.L(text) end -- defined in Lang.lua
local loaders, panels, defaultsByKey = {}, {}, {}
local root, profile

RT.modules = {
    { "AltGroupFrames", "Alternative Group Frames" },
    { "AltGroupFramesUlt", "AGF: ульты", needs = "AltGroupFrames" },
    { "APShop", "AP Shop" }, { "AutoCampaign", "Auto Campaign Accept" },
    { "AutoFeast", "Auto Feast" }, { "BlockWatch", "BlockWatch" },
    { "CrownCompass", "Compass and Pointer" }, { "CrownPillar", "Crown Pillar" },
    { "DarkMark", "Dark Mark" }, { "DeathBeacon", "Death Beacon" }, { "HardCC", "Hard CC" },
    { "PVPBannerTracker", "PVP Banner Tracker" }, { "SkillTimers", "Skill Timers" },
    { "AcuityTracker", "Acuity Tracker" },
    { "SynergyBlock", "Synergy Block" },
    { "RTCyrodiil", "Cyrodiil Status" },
}

local LEGACY = {
    "APShopSV", "AutoCampaignSV", "AutoFeastSaved", "BlockWatchSaved", "CrownCompassSaved",
    "CrownPillarSaved", "DarkMarkSaved", "DeathBeaconSaved", "HardCCSaved", "PVPBannerTrackerSV",
    "SkillTimersSaved", "SynergyBlockSV", "AltGroupFramesSavedVariables",
    "AltGroupFramesUltSavedVariables",
}

local function say(text) d("|cFFD060.Ebosh Raid Tools:|r " .. text) end

local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = copy(x) end
    return t
end

local function fill(t, defaults)
    for k, v in pairs(defaults) do
        if t[k] == nil then t[k] = copy(v)
        elseif type(v) == "table" and type(t[k]) == "table" then fill(t[k], v) end
    end
    return t
end

local function prioritySave()
    local manager = GetAddOnManager()
    if manager.RequestAddOnSavedVariablesPrioritySave then
        manager:RequestAddOnSavedVariablesPrioritySave(RT.name)
    end
end

-- Родительские окна 3D-меток. Они должны стоять в нуле, иначе все метки внутри
-- смещаются вместе с ними (так бывает после телепорта, лечилось только /reloadui).
local windows, probeFrame, drift = {}, nil, "не было"

function RT.Window3D(window)
    window:Create3DRenderSpace()
    windows[#windows + 1] = window
end

local function resetWindows()
    for _, window in ipairs(windows) do
        local x, y, z = window:Get3DRenderSpaceOrigin()
        if math.abs(x) + math.abs(y) + math.abs(z) > 0.01 then
            drift = string.format("%s: %.0f %.0f %.0f", window:GetName(), x, y, z)
        end
        window:Set3DRenderSpaceOrigin(0, 0, 0)
    end
end

-- x, y, z: raw-координаты в сантиметрах
function RT.ToRender(x, y, z)
    local frame = GetFrameTimeMilliseconds()
    if frame ~= probeFrame then
        probeFrame = frame
        resetWindows()
    end
    return WorldPositionToGuiRender3DPosition(x, y, z)
end

-- /rtpos: было ли смещение окон
local function positionCommand()
    d(L(".Ebosh Raid Tools: смещение 3D-окна: ") .. L(drift))
end

---------------------------------------------------------------- проверка обмена с группой
local channels = {}
local NO_LIBRARY = "LibGroupBroadcast не загружен: обмен с группой (ульты, банки, метки) не работает. "
    .. "Установите и включите LibGroupBroadcast и LibDebugLogger."

-- счётчики одного протокола для /rtnet
function RT.Channel(label, protocol, ready)
    local channel = { label = label, protocol = protocol, ready = ready ~= false, sent = 0, got = {} }
    channels[#channels + 1] = channel
    return channel
end

function RT.Received(channel, unitTag)
    if AreUnitsEqual(unitTag, "player") then return end
    local name = GetUnitDisplayName(unitTag)
    channel.got[name] = (channel.got[name] or 0) + 1
end

local function networkCommand()
    if not LibGroupBroadcast then say(L(NO_LIBRARY)) return end
    say(L("LibGroupBroadcast загружен. В группе: ") .. (IsUnitGrouped("player") and L("да") or L("нет")))
    if #channels == 0 then say(L("ни один протокол не объявлен, проверьте ошибки при загрузке")) end
    for _, channel in ipairs(channels) do
        local from = {}
        for name, count in pairs(channel.got) do from[#from + 1] = name .. " " .. count end
        local state = not channel.ready and L("ОШИБКА регистрации")
            or channel.protocol:IsEnabled() and L("включён") or L("ВЫКЛЮЧЕН в настройках LibGroupBroadcast")
        d(string.format(L("%s: %s, поставлено в очередь %d, получено: %s"), channel.label, state, channel.sent,
            #from > 0 and table.concat(from, ", ") or L("ничего")))
    end
end

---------------------------------------------------------------- shims for modules
local function open(key, defaults)
    defaultsByKey[key] = defaults or {}
    if type(profile.data[key]) ~= "table" then profile.data[key] = {} end
    return fill(profile.data[key], defaults or {})
end

local function newSaved(_, name, _, namespace, defaults)
    return open(namespace and (name .. "/" .. namespace) or name, defaults)
end
RT.SavedVars = { NewAccountWide = newSaved, NewCharacterIdSettings = newSaved, New = newSaved }

function RT.Events(id, addonName)
    return setmetatable({
        RegisterForEvent = function(_, name, event, fn, ...)
            if event == EVENT_ADD_ON_LOADED then
                table.insert(loaders, { id = id, fn = function() fn(event, addonName) end })
                return true
            end
            return EM:RegisterForEvent(name, event, fn, ...)
        end,
        UnregisterForEvent = function(_, name, event)
            if event == EVENT_ADD_ON_LOADED then return true end
            return EM:UnregisterForEvent(name, event)
        end,
    }, { __index = function(_, method)
        return function(_, ...) return EM[method](EM, ...) end
    end })
end

function RT.LAM(id)
    return {
        RegisterAddonPanel = function(_, panelId, data)
            panels[panelId] = { id = id, nested = data.nested }
            if data.slashCommand then
                SLASH_COMMANDS[data.slashCommand] = function() LibAddonMenu2:OpenToPanel(RT.panel) end
            end
            return panels[panelId]
        end,
        RegisterOptionControls = function(_, panelId, options) panels[panelId].options = options end,
        OpenToPanel = function() LibAddonMenu2:OpenToPanel(RT.panel) end,
    }
end

---------------------------------------------------------------- action bar guard
-- LibAddonMenu builds a big page in parts. If the menu is closed before that ends, it still reports
-- "page opened", and addons that hide the action bar for the menu (FancyActionBar+) hide it in game.
-- The bar is brought back only when the game itself considers it shown.
local barReturns, barLast = 0, nil

local function guardBar()
    local bar, fragment = ZO_ActionBar1, ACTION_BAR_FRAGMENT
    if not bar or not fragment or not bar:IsHidden() then return end
    if IsUnitDead("player") or not (HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()) then return end
    if not fragment:IsShowing() then return end
    bar:SetHidden(false)
    barReturns, barLast = barReturns + 1, GetGameTimeSeconds()
end

local function startBarGuard()
    local name = RT.name .. "Bar"
    local function watch(seconds)
        local finish = GetGameTimeSeconds() + seconds
        EM:UnregisterForUpdate(name)
        EM:RegisterForUpdate(name, 500, function()
            guardBar()
            if GetGameTimeSeconds() > finish then EM:UnregisterForUpdate(name) end
        end)
    end
    EM:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, function() watch(60) end)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function() watch(5) end)
    watch(60)
end

-- /rtbar: was the bar hidden by someone and brought back
local function barCommand()
    local bar, fragment = ZO_ActionBar1, ACTION_BAR_FRAGMENT
    local function word(value) return value and L("да") or L("нет") end
    say(string.format(L("панель умений возвращена раз: %d%s. Сейчас скрыта: %s, игра считает её показанной: %s"),
        barReturns,
        barLast and string.format(L(" (последний %d с назад)"), GetGameTimeSeconds() - barLast) or "",
        word(bar and bar:IsHidden()), word(fragment and fragment:IsShowing())))
end

---------------------------------------------------------------- profiles
local function newProfile() return { data = {}, off = {} } end

local function reload() prioritySave() ReloadUI("ingame") end

-- remembered for this character, and used by characters that have not chosen yet
local function useProfile(name)
    root.chars[GetCurrentCharacterId()] = name
    root.last = name
    reload()
end

local function profileNames()
    local names = {}
    for name in pairs(root.profiles) do table.insert(names, name) end
    table.sort(names)
    return names
end

local function migrate()
    local account, charId = GetDisplayName(), GetCurrentCharacterId()
    for _, sv in ipairs(LEGACY) do
        local old = _G[sv]
        local byAccount = old and old.Default and old.Default[account]
        if byAccount and not root.migrated[sv] then
            local data = sv == "AutoFeastSaved" and byAccount[charId] or byAccount["$AccountWide"]
            if data then
                data = copy(data)
                data.version = nil
                if sv == "AltGroupFramesSavedVariables" and data.Modules then
                    data.Modules.version = nil
                    profile.data[sv .. "/Modules"] = data.Modules
                    data.Modules = nil
                end
                profile.data[sv] = data
                root.migrated[sv] = true
                say(L("перенесены настройки ") .. sv)
            end
        end
    end
end

---------------------------------------------------------------- export / import
-- Only values that differ from the defaults are exported, to keep the string short.
local function diff(t, defaults)
    local out = {}
    for k, v in pairs(t) do
        local def = defaults and defaults[k]
        if type(v) == "table" then
            local sub = diff(v, type(def) == "table" and def or nil)
            if next(sub) ~= nil or def == nil then out[k] = sub end
        elseif v ~= def then out[k] = v end
    end
    return out
end

local ESC = { ["\\"] = "\\\\", ['"'] = '\\"', ["\n"] = "\\n", ["\r"] = "", ["|"] = "\\p" }
local UNESC = { ["\\"] = "\\", ['"'] = '"', n = "\n", p = "|" }

local function encode(v, out)
    local kind = type(v)
    if kind == "table" then
        table.insert(out, "{")
        for k, x in pairs(v) do
            local t = type(x)
            if t == "table" or t == "string" or t == "number" or t == "boolean" then
                encode(k, out)
                encode(x, out)
            end
        end
        table.insert(out, "}")
    elseif kind == "string" then
        table.insert(out, '"' .. v:gsub('[\\"\n\r|]', ESC) .. '"')
    elseif kind == "number" then
        table.insert(out, "#" .. string.format("%.10g", v) .. ";")
    else
        table.insert(out, v and "T" or "F")
    end
end

local function decode(s, i, depth)
    local c = s:sub(i, i)
    if c == "T" then return true, i + 1 end
    if c == "F" then return false, i + 1 end
    if c == "#" then
        local j = assert(s:find(";", i, true))
        return assert(tonumber(s:sub(i + 1, j - 1))), j + 1
    end
    if c == '"' then
        local parts = {}
        i = i + 1
        while true do
            local j = assert(s:find('[\\"]', i))
            table.insert(parts, s:sub(i, j - 1))
            if s:sub(j, j) == '"' then return table.concat(parts), j + 1 end
            table.insert(parts, assert(UNESC[s:sub(j + 1, j + 1)]))
            i = j + 2
        end
    end
    assert(c == "{" and depth < 20)
    local t = {}
    i = i + 1
    while s:sub(i, i) ~= "}" do
        local k, x
        k, i = decode(s, i, depth + 1)
        x, i = decode(s, i, depth + 1)
        t[k] = x
    end
    return t, i + 1
end

local function checksum(s)
    local a, b = 1, 0
    for i = 1, #s do
        a = (a + s:byte(i)) % 65521
        b = (b + a) % 65521
    end
    return string.format("%d.%d", a, b)
end

function RT.Export()
    local data = {}
    for key, t in pairs(profile.data) do data[key] = diff(t, defaultsByKey[key]) end
    local out = {}
    encode({ data = data, off = profile.off }, out)
    local body = table.concat(out)
    return "RT1:" .. checksum(body) .. ":" .. body
end

function RT.Parse(text)
    local sum, body = (text or ""):match("^%s*RT1:([%d%.]+):(.-)%s*$")
    if not sum or checksum(body) ~= sum then return nil end
    local ok, result = pcall(decode, body, 1, 0)
    if ok and type(result) == "table" and type(result.data) == "table" and type(result.off) == "table" then
        for _, t in pairs(result.data) do
            if type(t) ~= "table" then return nil end
        end
        return result
    end
end

---------------------------------------------------------------- menu
local function isOn(m)
    return not profile.off[m[1]] and not (m.needs and profile.off[m.needs])
end

-- one step back after a profile was overwritten, deleted or replaced by an import
local function keepBackup(name)
    root.backup = { name = name, profile = copy(root.profiles[name]) }
end

local function profileMenu()
    local LISTS = { "dEboshRaidTools_ProfileLoad", "dEboshRaidTools_ProfileSave",
        "dEboshRaidTools_ProfileSource", "dEboshRaidTools_ProfileEdit" }
    local active = RT.profileName
    local CLEAN = "" -- "standard settings" in the list of sources
    local load, save, source, edit = active, nil, active, active
    local newName, rename, exchange = "", "", ""

    local function gold(name) return "|cFFD060" .. tostring(name) .. "|r" end
    local function trim(text) return text:match("^%s*(.-)%s*$") end

    local function choices(kind)
        local names, values = {}, {}
        if kind == 3 then names[1], values[1] = L("Стандартные настройки"), CLEAN end
        for _, name in ipairs(profileNames()) do
            if kind ~= 2 or name ~= active then
                names[#names + 1] = name == active and name .. L(" (активный)") or name
                values[#values + 1] = name
            end
        end
        if #names == 0 then names[1], values[1] = L("Других профилей пока нет"), CLEAN end
        return names, values
    end
    local function firstOther()
        local _, values = choices(2)
        return values[1]
    end
    save = firstOther()

    local function refresh()
        if not root.profiles[load] then load = active end
        if not root.profiles[save] or save == active then save = firstOther() end
        if source ~= CLEAN and not root.profiles[source] then source = active end
        if not root.profiles[edit] then edit = active end
        for kind, reference in ipairs(LISTS) do
            local control = _G[reference]
            if control then control:UpdateChoices(choices(kind)) end
        end
        CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", RT.panel)
        prioritySave()
    end

    local function list(kind, name, get, set, tooltip)
        local names, values = choices(kind)
        return { type = "dropdown", name = name, tooltip = tooltip, choices = names, choicesValues = values,
            reference = LISTS[kind], getFunc = get, setFunc = set }
    end
    -- warning: asks for a confirmation with this text before the action
    local function button(name, func, warning, disabled, tooltip)
        return { type = "button", name = name, func = func, warning = warning, isDangerous = warning ~= nil,
            disabled = disabled, tooltip = tooltip, width = "half" }
    end
    local function freeName(text)
        local name = trim(text)
        if name == "" then say(L("введите имя профиля")) return nil end
        if root.profiles[name] then say(L("профиль ") .. gold(name) .. L(" уже есть, выберите другое имя")) return nil end
        return name
    end
    local function create(switch)
        local name = freeName(newName)
        if not name then return end
        root.profiles[name] = source == CLEAN and newProfile() or copy(root.profiles[source])
        newName = ""
        if switch then useProfile(name) return end
        say(L("создан профиль ") .. gold(name))
        refresh()
    end

    return {
        { type = "description", text = function()
            return L("Сейчас работает профиль ") .. gold(active) .. L(". Любая настройка, которую вы меняете, ")
                .. L("сразу сохраняется в него.\nВсе профили: ") .. table.concat(profileNames(), ", ")
        end },

        { type = "header", name = "1. Перейти на другой профиль" },
        list(1, "Какой загрузить", function() return load end, function(v) load = v end),
        button("Загрузить профиль", function() useProfile(load) end,
            function() return L("Перейти на профиль ") .. gold(load) .. L("? Интерфейс перезагрузится. Настройки профиля ")
                .. gold(active) .. L(" останутся в нём.") end,
            function() return load == active end),
        button("Этот профиль на весь аккаунт", function()
            for i = 1, GetNumCharacters() do
                local _, _, _, _, _, _, id = GetCharacterInfo(i)
                root.chars[id] = load
            end
            for id in pairs(root.chars) do root.chars[id] = load end
            useProfile(load)
        end, function()
            return string.format(L("Включить профиль %s на всех персонажах аккаунта? Сервер: %s. Сами профили не меняются, интерфейс перезагрузится."),
                gold(load), GetWorldName())
        end, nil, "Все персонажи аккаунта на этом сервере перейдут на профиль, выбранный выше. Дальше его настройки у них общие."),

        { type = "header", name = "2. Скопировать текущие настройки в другой профиль" },
        list(2, "В какой сохранить", function() return save end, function(v) save = v end,
            "Активный профиль не меняется: вы остаётесь на нём."),
        button("Сохранить в этот профиль", function()
            keepBackup(save)
            root.profiles[save] = copy(profile)
            say(L("настройки ") .. gold(active) .. L(" сохранены в профиль ") .. gold(save))
            refresh()
        end, function() return L("Настройки профиля ") .. gold(save) .. L(" будут заменены настройками профиля ")
            .. gold(active) .. "." end,
            function() return not root.profiles[save] or save == active end),

        { type = "header", name = "3. Создать новый профиль" },
        { type = "editbox", name = "Имя нового профиля", getFunc = function() return newName end,
            setFunc = function(v) newName = v end },
        list(3, "Скопировать настройки из", function() return source end, function(v) source = v end,
            "Новый профиль начнётся с копии выбранного или со стандартных настроек."),
        button("Создать", function() create(false) end, nil, nil, "Создаёт профиль, вы остаётесь на текущем."),
        button("Создать и перейти", function() create(true) end, nil, nil,
            "Создаёт профиль и сразу включает его. Интерфейс перезагрузится."),

        { type = "header", name = "4. Переименовать или удалить" },
        list(4, "Профиль", function() return edit end, function(v) edit = v end),
        { type = "editbox", name = "Новое имя", getFunc = function() return rename end,
            setFunc = function(v) rename = v end, disabled = function() return edit == "Default" end },
        button("Переименовать", function()
            local name = freeName(rename)
            if not name then return end
            root.profiles[name], root.profiles[edit] = root.profiles[edit], nil
            for id, used in pairs(root.chars) do
                if used == edit then root.chars[id] = name end
            end
            if root.last == edit then root.last = name end
            say(L("профиль ") .. gold(edit) .. L(" теперь называется ") .. gold(name))
            if edit == active then active, RT.profileName = name, name end
            edit, rename = name, ""
            refresh()
        end, nil, function() return edit == "Default" end, "Профиль Default переименовать нельзя."),
        button("Удалить", function()
            keepBackup(edit)
            root.profiles[edit] = nil
            if edit == active then useProfile("Default") return end
            say(L("профиль ") .. gold(edit) .. L(" удалён"))
            refresh()
        end, function() return L("Удалить профиль ") .. gold(edit) .. "?"
            .. (edit == active and L(" Он сейчас активен: включится Default, интерфейс перезагрузится.") or "") end,
            function() return edit == "Default" end, "Профиль Default удалить нельзя."),

        { type = "header", name = "5. Отменить последнюю замену или удаление" },
        { type = "description", text = function()
            return root.backup and L("Можно вернуть прежний вид профиля ") .. gold(root.backup.name) .. "."
                or L("Возвращать пока нечего.")
        end },
        button("Вернуть", function()
            local old = root.backup
            local current = root.profiles[old.name]
            root.profiles[old.name] = old.profile
            -- pressing it again returns the newer version
            root.backup = current and { name = old.name, profile = current } or nil
            if old.name == active then reload() return end
            say(L("профиль ") .. gold(old.name) .. L(" возвращён"))
            refresh()
        end, function() return L("Вернуть прежний вид профиля ") .. gold(root.backup and root.backup.name) .. "?"
            .. (root.backup and root.backup.name == active and L(" Интерфейс перезагрузится.") or "") end,
            function() return not root.backup end),

        { type = "header", name = "6. Экспорт и импорт" },
        { type = "editbox", name = "Строка настроек", isMultiline = true, isExtraWide = true,
            maxChars = 30000, getFunc = function() return exchange end,
            setFunc = function(v) exchange = v end },
        button("Экспортировать", function()
            exchange = RT.Export()
            CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", RT.panel)
            say(L("длина строки: ") .. #exchange .. L(". Выделите всё (Ctrl+A) и скопируйте (Ctrl+C)"))
            if #exchange > 30000 then say(L("строка не помещается в поле, копия будет неполной")) end
        end),
        button("Импортировать", function()
            local result = RT.Parse(exchange)
            if not result then say(L("строка повреждена или не от .Ebosh Raid Tools")) return end
            keepBackup(active)
            root.profiles[active] = result
            reload()
        end, function() return L("Настройки активного профиля ") .. gold(active)
            .. L(" будут заменены настройками из строки. Интерфейс перезагрузится.") end),
    }
end

local function buildMenu()
    local LAM = LibAddonMenu2
    local options = {
        { type = "description", text = "Обязательные библиотеки: LibAddonMenu-2.0, LibFoodDrinkBuff, "
            .. "LibGroupBroadcast, LibDebugLogger. Без них аддон не включится. Проверка обмена с группой: /rtnet" },
        { type = "dropdown", name = "Язык / Language", choices = { "Авто (как в игре)", "Русский", "English" },
            choicesValues = RT.LANGUAGES, tooltip = "Один на весь аккаунт, от профиля не зависит. Нужна перезагрузка интерфейса.",
            getFunc = function() return root.language or "auto" end, setFunc = function(v) root.language = v end,
            requiresReload = true },
        { type = "checkbox", name = "Разблокировать весь интерфейс",
            tooltip = "Показывает окна всех включённых модулей, их можно перетащить мышью. "
                .. "Выключите, чтобы закрепить всё обратно. Команда: /rtmove",
            getFunc = function() return RT.unlocked end, setFunc = RT.SetUnlocked },
        { type = "submenu", name = "|cFFD060Профили, экспорт и импорт|r", controls = profileMenu() },
    }

    -- one expandable item per addon; LibAddonMenu has no nested submenus, so sections become headers
    local function toggle(id, name)
        return { type = "checkbox", name = name, getFunc = function() return not profile.off[id] end,
            setFunc = function(v) profile.off[id] = not v or nil end, requiresReload = true }
    end
    local function add(list, controls)
        for _, control in ipairs(controls) do
            if control.type == "submenu" then
                table.insert(list, { type = "header", name = control.name })
                add(list, control.controls)
            else
                table.insert(list, control)
            end
        end
    end
    local items = {}
    for _, m in ipairs(RT.modules) do
        local id, title = m[1], m[2]
        local own = items[m.needs]
        if own then
            -- an extension lives inside its parent; its settings are already in the parent's list
            table.insert(own, 2, toggle(id, "Ульты группы на фреймах"))
        else
            own = { toggle(id, "Модуль включён") }
            items[id] = own
            table.insert(options, { type = "submenu", name = title, controls = own })
        end
        for _, panel in pairs(panels) do
            if panel.id == id then
                if panel.nested or RT.HasLayout(id) then
                    for _, control in ipairs(panel.options or {}) do table.insert(own, control) end
                else
                    add(own, panel.options or {})
                end
            end
        end
    end
    -- settings of every addon are sorted into coloured tabs (Tabs.lua)
    for id, own in pairs(items) do RT.Arrange(id, own) end
    RT.TranslateMenu(options)

    RT.panel = LAM:RegisterAddonPanel("RaidToolsPanel", { type = "panel", name = ".Ebosh Raid Tools",
        author = "@Irnp", version = RT.version, slashCommand = "/rt", registerForRefresh = true })
    LAM:RegisterOptionControls("RaidToolsPanel", options)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", function(closed)
        if closed == RT.panel then prioritySave() end
    end)
end

---------------------------------------------------------------- start
local function oldAddonsEnabled()
    local old = {}
    for _, m in ipairs(RT.modules) do old[m[1]] = true end
    local manager, found = GetAddOnManager(), {}
    for i = 1, manager:GetNumAddOns() do
        local name, _, _, _, enabled = manager:GetAddOnInfo(i)
        if enabled and old[name] then table.insert(found, name) end
    end
    return found
end

local function hideWindows()
    if profile.off.AltGroupFrames and ALTGF_UnitFrames then ALTGF_UnitFrames:SetHidden(true) end
    local timers = dEboshRaidTools_SkillTimersWindow
    if profile.off.SkillTimers and timers then timers:SetHidden(true) end
end

EM:RegisterForEvent(RT.name, EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= RT.name then return end
    EM:UnregisterForEvent(RT.name, EVENT_ADD_ON_LOADED)
    SLASH_COMMANDS["/rtpos"] = positionCommand
    SLASH_COMMANDS["/rtnet"] = networkCommand
    SLASH_COMMANDS["/rtmove"] = function()
        RT.SetUnlocked(not RT.unlocked)
        say(RT.unlocked and L("интерфейс разблокирован, повторите /rtmove, чтобы закрепить") or L("интерфейс закреплён"))
        if RT.panel then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", RT.panel) end
    end

    local old = oldAddonsEnabled()
    if #old > 0 then
        EM:RegisterForEvent(RT.name, EVENT_PLAYER_ACTIVATED, function()
            EM:UnregisterForEvent(RT.name, EVENT_PLAYER_ACTIVATED)
            say(L("не запущен. Отключите старые аддоны: ") .. table.concat(old, ", "))
        end)
        return
    end

    root = ZO_SavedVars:NewAccountWide("RaidToolsSV", 1, nil,
        { profiles = {}, chars = {}, migrated = {} }, GetWorldName())
    RT.SetLanguage(root.language)
    -- once: put the preset into Default, keeping the previous Default as a separate profile
    local preset = not root.presetApplied and RT.Parse(RT.preset)
    if preset then
        if root.profiles.Default then root.profiles["Старый Default"] = root.profiles.Default end
        root.profiles.Default = preset
        root.chars, root.last = {}, "Default"
        root.presetApplied = true
    end
    RT.profileName = root.chars[GetCurrentCharacterId()] or root.last or "Default"
    if not root.profiles[RT.profileName] then
        if RT.profileName ~= "Default" then RT.profileName = "Default" end
        root.profiles.Default = root.profiles.Default or newProfile()
    end
    profile = root.profiles[RT.profileName]
    if not preset then migrate() end
    SLASH_COMMANDS["/rtbar"] = barCommand
    startBarGuard()

    local enabled = {}
    for _, m in ipairs(RT.modules) do enabled[m[1]] = isOn(m) end
    -- modules start in the order of RT.modules: AGF has to be ready before its ultimates
    for _, m in ipairs(RT.modules) do
        for _, loader in ipairs(loaders) do
            if loader.id == m[1] and enabled[loader.id] then
                local ok, err = pcall(loader.fn)
                if not ok then say(L("ошибка в модуле ") .. loader.id .. ": " .. tostring(err)) end
            end
        end
    end

    EM:RegisterForEvent(RT.name, EVENT_PLAYER_ACTIVATED, function()
        EM:UnregisterForEvent(RT.name, EVENT_PLAYER_ACTIVATED)
        hideWindows()
        buildMenu()
        if not LibGroupBroadcast then say(L(NO_LIBRARY)) end
    end)
end)
