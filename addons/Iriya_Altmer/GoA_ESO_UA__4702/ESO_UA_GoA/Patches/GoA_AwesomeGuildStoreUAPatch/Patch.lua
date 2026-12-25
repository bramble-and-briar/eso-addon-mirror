-----------------------------------------------------------------------------------
-- GoA UA Patch for AwesomeGuildStore - Patch.lua: український інтерфейс
-- Нічого з файлів AwesomeGuildStore не змінює. Патч завантажується ПІСЛЯ нього,
-- тож частину підписів аддон уже встиг узяти англійською: їх замінюємо окремо.
-----------------------------------------------------------------------------------
local M = GoA_AGS_UA
local AGS = AwesomeGuildStore

M.version = "1.0.0"
M.log = {}
M.stats = { strings = 0, labels = 0 }

local language = GetCVar("language.2")
M.enabled = (language == "ua" or language == "ut") and type(AGS) == "table" and AGS.class ~= nil

-- Кожен крок окремо: якщо нова версія AGS щось перейменує, решта патча працює.
function M.Guard(name, func, ...)
    local ok, err = pcall(func, ...)
    if not ok then M.log[#M.log + 1] = name .. ": " .. tostring(err) end
end

if not M.enabled then return end

-- shown: англійський текст, як його показує AGS -> наш переклад
local shown = {}

local function T(text)
    return shown[text] or text
end

-- Виконати func, підмінивши на цей час глобальну функцію
local function WithGlobal(name, wrap, func, ...)
    local original = _G[name]
    if type(original) ~= "function" then return func(...) end
    _G[name] = wrap(original)
    local results = { pcall(func, ...) }
    _G[name] = original
    if not results[1] then error(results[2], 0) end
    return unpack(results, 2, table.maxn(results))
end

local function WrapMethod(class, method, wrapper)
    local original = class[method]
    assert(type(original) == "function", method .. " not found")
    class[method] = function(...) return wrapper(original, ...) end
end

local function TranslateLabel(control)
    local text = control:GetText()
    if not text or text == "" then return end
    local new = shown[text]
    if not new then
        local base = text:match("^(.+):$")
        new = base and shown[base] and shown[base] .. ":"
    end
    if new then
        control:SetText(new)
        M.stats.labels = M.stats.labels + 1
    end
end

local function TranslateControls(control)
    local controlType = control:GetType()
    if controlType == CT_LABEL then TranslateLabel(control) end
    for i = 1, control:GetNumChildren() do
        TranslateControls(control:GetChild(i))
    end
end

M.Guard("strings", function()
    local instance = LibGetText("AwesomeGuildStore")
    for key, translation in pairs(M.strings) do
        shown[instance.dict[key] or key] = translation
        shown[key] = translation
        instance.settext(key, translation)
        M.stats.strings = M.stats.strings + 1
    end
end)

-- Заголовки фільтрів, зафіксовані в таблицях даних
M.Guard("data", function()
    local visited = {}
    local function Walk(t)
        if visited[t] then return end
        visited[t] = true
        for key, value in pairs(t) do
            if type(value) == "table" then
                Walk(value)
            elseif key == "label" and shown[value] then
                t[key] = shown[value]
                M.stats.labels = M.stats.labels + 1
            end
        end
    end
    Walk(AGS.data)
end)

M.Guard("sort filter", function()
    WrapMethod(AGS.class.SortFilter, "GetTooltipText", function(original, ...)
        local text = original(...)
        return (text:gsub("%((%a+)%)$", function(direction) return "(" .. T(direction) .. ")" end))
    end)
end)

-- Список пошуків ліворуч: рядок «Новий пошук» і контекстне меню
M.Guard("search list", function()
    local SearchList = AGS.class.SearchList
    WrapMethod(SearchList, "ShowContextMenu", function(original, ...)
        return WithGlobal("AddCustomMenuItem", function(add)
            return function(label, ...) return add(T(label), ...) end
        end, original, ...)
    end)
    WrapMethod(SearchList, "Initialize", function(original, ...)
        return WithGlobal("ZO_ScrollList_AddDataType", function(add)
            return function(list, typeId, template, height, setup, ...)
                return add(list, typeId, template, height, function(control, data, ...)
                    setup(control, data, ...)
                    if not data.GetLabel then TranslateLabel(control:GetNamedChild("Name")) end
                end, ...)
            end
        end, original, ...)
    end)
end)

-- Останній рядок результатів і лічильник під списком
M.Guard("result list", function()
    local SearchResultListWrapper = AGS.class.SearchResultListWrapper
    WrapMethod(SearchResultListWrapper, "UpdateShowMoreRowState", function(original, self, ...)
        original(self, ...)
        if self.showMoreEntry then TranslateLabel(self.showMoreEntry.label) end
    end)
    WrapMethod(SearchResultListWrapper, "Initialize", function(original, self, tradingHouseWrapper, ...)
        original(self, tradingHouseWrapper, ...)
        local countLabel = tradingHouseWrapper.tradingHouse.resultCount
        ZO_PostHook(self.list, "FilterScrollList", function()
            local numbers = (countLabel:GetText() or ""):match("^Items:(.*)$")
            if numbers then countLabel:SetText("Речі:" .. numbers) end
        end)
    end)
end)

M.Guard("remove tooltip", function()
    WrapMethod(AGS.class.MultiCategoryFilterFragment, "InitializeRow", function(original, self, rowControl, ...)
        local isNew = not rowControl.animation
        original(self, rowControl, ...)
        if isNew then
            ZO_PostHookHandler(rowControl, "OnMouseEnter", function(control)
                InitializeTooltip(InformationTooltip, control, RIGHT, -5, 0)
                SetTooltipText(InformationTooltip, T("Click to remove"))
            end)
        end
    end)
end)

M.Guard("activity window", function()
    AwesomeGuildStoreActivityWindowTitle:SetText("Дії")
end)

-- Те, що AGS будує одразу під час завантаження: список торговців, клавіша, налаштування
M.Guard("trader list", function()
    if AwesomeGuildStoreGuildTraders then TranslateControls(AwesomeGuildStoreGuildTraders) end
    if AwesomeGuildStoreGuilds then TranslateControls(AwesomeGuildStoreGuilds) end
end)

M.Guard("binding", function()
    if SI_BINDING_NAME_AGS_SUPPRESS_LOCAL_FILTERS then
        SafeAddString(SI_BINDING_NAME_AGS_SUPPRESS_LOCAL_FILTERS, T("Suppress Local Filters"), 9999)
    end
end)

-- Master Merchant додає свої фільтри, коли крамницю відкривають уперше: до того часу замінюємо
-- його рядки. Підпис сортування він зафіксував раніше, тому його перекладаємо під час показу.
M.Guard("master merchant", function()
    local english = {}
    WrapMethod(AGS.class.SortOrderBase, "GetLabel", function(original, ...)
        local label = original(...)
        return english[label] or label
    end)
    EVENT_MANAGER:RegisterForEvent("GoA_AwesomeGuildStoreUAPatch_MM", EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent("GoA_AwesomeGuildStoreUAPatch_MM", EVENT_PLAYER_ACTIVATED)
        for name, translation in pairs(M.masterMerchant) do
            local stringId = _G[name]
            if stringId then
                if name == "AGS_PERCENT_ORDER_LABEL" then english[GetString(stringId)] = translation end
                SafeAddString(stringId, translation, 9999)
                M.stats.labels = M.stats.labels + 1
            end
        end
    end)
end)

M.Guard("settings", function()
    local function TranslateOption(control)
        local data = control.data
        if type(data) ~= "table" or not data.type then return end
        for _, field in ipairs({ "name", "tooltip", "warning" }) do
            if type(data[field]) == "string" then data[field] = T(data[field]) end
        end
        if data.type == "button" then
            control.button:SetText(data.name)
            if control.button.data then control.button.data.tooltipText = data.tooltip end
        else
            if control.label then control.label:SetText(data.name) end
            data.tooltipText = data.tooltip
        end
        if control.UpdateWarning then control:UpdateWarning() end
    end
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function(panel)
        if panel:GetName() ~= "AwesomeGuildStoreOptions" then return end
        M.Guard("settings panel", function()
            local parent = panel.scroll or panel
            for i = 1, parent:GetNumChildren() do TranslateOption(parent:GetChild(i)) end
        end)
    end)
end)
