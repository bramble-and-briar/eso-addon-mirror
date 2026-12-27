-- .Ebosh Raid Tools 1.1, @Irnp. Sources and authors: CREDITS.txt
local RT = { name = "dEboshRaidTools", version = "1.1" }
RaidTools = RT

local EM = EVENT_MANAGER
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
SLASH_COMMANDS["/rtpos"] = function()
    d(".Ebosh Raid Tools: смещение 3D-окна: " .. drift)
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

SLASH_COMMANDS["/rtnet"] = function()
    if not LibGroupBroadcast then say(NO_LIBRARY) return end
    say("LibGroupBroadcast загружен. В группе: " .. (IsUnitGrouped("player") and "да" or "нет"))
    if #channels == 0 then say("ни один протокол не объявлен, проверьте ошибки при загрузке") end
    for _, channel in ipairs(channels) do
        local from = {}
        for name, count in pairs(channel.got) do from[#from + 1] = name .. " " .. count end
        local state = not channel.ready and "ОШИБКА регистрации"
            or channel.protocol:IsEnabled() and "включён" or "ВЫКЛЮЧЕН в настройках LibGroupBroadcast"
        d(string.format("%s: %s, поставлено в очередь %d, получено: %s", channel.label, state, channel.sent,
            #from > 0 and table.concat(from, ", ") or "ничего"))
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
                say("перенесены настройки " .. sv)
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

local function buildMenu()
    local LAM = LibAddonMenu2
    local exchange, newName, picked = "", "", RT.profileName
    local function button(name, func, warning)
        return { type = "button", name = name, func = func, warning = warning, width = "half" }
    end
    local options = {
        { type = "description", text = "Обязательные библиотеки: LibAddonMenu-2.0, LibFoodDrinkBuff, "
            .. "LibGroupBroadcast, LibDebugLogger. Без них аддон не включится. Проверка обмена с группой: /rtnet" },
        { type = "submenu", name = "|cFFD060Профили, экспорт и импорт|r", controls = {
            { type = "description", text = "Активный профиль: |cFFD060" .. RT.profileName
                .. "|r. Все изменения настроек сохраняются в него." },
            { type = "dropdown", name = "Профиль", choices = profileNames(),
                getFunc = function() return picked end, setFunc = function(v) picked = v end },
            button("Загрузить выбранный", function() useProfile(picked) end,
                "Интерфейс перезагрузится."),
            button("Сохранить в выбранный", function()
                if picked ~= RT.profileName then root.profiles[picked] = copy(profile) end
                useProfile(picked)
            end, "Выбранный профиль будет заменён текущими настройками."),
            { type = "editbox", name = "Имя нового профиля", getFunc = function() return newName end,
                setFunc = function(v) newName = v end },
            button("Создать профиль", function()
                local name = newName:match("^%s*(.-)%s*$")
                if name == "" or root.profiles[name] then say("введите новое имя") return end
                root.profiles[name] = copy(profile)
                useProfile(name)
            end),
            button("Удалить выбранный", function()
                if picked == "Default" then say("профиль Default удалить нельзя") return end
                root.profiles[picked] = nil
                useProfile(picked == RT.profileName and "Default" or RT.profileName)
            end, "Профиль будет удалён без возможности восстановления."),
            { type = "header", name = "Экспорт и импорт" },
            { type = "editbox", name = "Строка настроек", isMultiline = true, isExtraWide = true,
                maxChars = 30000, getFunc = function() return exchange end,
                setFunc = function(v) exchange = v end },
            button("Экспортировать", function()
                exchange = RT.Export()
                CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", RT.panel)
                say("длина строки: " .. #exchange .. ". Выделите всё (Ctrl+A) и скопируйте (Ctrl+C)")
                if #exchange > 30000 then say("строка не помещается в поле, копия будет неполной") end
            end),
            button("Импортировать", function()
                local result = RT.Parse(exchange)
                if not result then say("строка повреждена или не от .Ebosh Raid Tools") return end
                root.profiles[RT.profileName] = result
                reload()
            end, "Активный профиль будет заменён. Интерфейс перезагрузится."),
        } },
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
    if profile.off.SkillTimers and SkillTimersWindow then SkillTimersWindow:SetHidden(true) end
end

EM:RegisterForEvent(RT.name, EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= RT.name then return end
    EM:UnregisterForEvent(RT.name, EVENT_ADD_ON_LOADED)

    local old = oldAddonsEnabled()
    if #old > 0 then
        EM:RegisterForEvent(RT.name, EVENT_PLAYER_ACTIVATED, function()
            EM:UnregisterForEvent(RT.name, EVENT_PLAYER_ACTIVATED)
            say("не запущен. Отключите старые аддоны: " .. table.concat(old, ", "))
        end)
        return
    end

    root = ZO_SavedVars:NewAccountWide("RaidToolsSV", 1, nil,
        { profiles = {}, chars = {}, migrated = {} }, GetWorldName())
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

    local enabled = {}
    for _, m in ipairs(RT.modules) do enabled[m[1]] = isOn(m) end
    -- modules start in the order of RT.modules: AGF has to be ready before its ultimates
    for _, m in ipairs(RT.modules) do
        for _, loader in ipairs(loaders) do
            if loader.id == m[1] and enabled[loader.id] then
                local ok, err = pcall(loader.fn)
                if not ok then say("ошибка в модуле " .. loader.id .. ": " .. tostring(err)) end
            end
        end
    end

    EM:RegisterForEvent(RT.name, EVENT_PLAYER_ACTIVATED, function()
        EM:UnregisterForEvent(RT.name, EVENT_PLAYER_ACTIVATED)
        hideWindows()
        buildMenu()
        if not LibGroupBroadcast then say(NO_LIBRARY) end
    end)
end)
