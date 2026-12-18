-----------------------------------------------------------------------------------
-- GoA UA Patch for Dolgubon's Lazy Writ Creator - Patch.lua
-- Накладає український переклад поверх основного аддона. Нічого з його коду не
-- замінює, тому працює з будь-якою версією: чого не знає - залишає англійським.
-----------------------------------------------------------------------------------

GoA_LWC_UA = GoA_LWC_UA or {}
local M = GoA_LWC_UA
M.version = "2.0"
M.log = {}
M.stats = { strings = 0, options = 0, skipped = 0, panel = 0 }

local function note(text) M.log[#M.log + 1] = tostring(text) end

local function guard(label, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then note(label .. ": " .. tostring(err)) end
	return ok
end

local function isUkrainian()
	local lang = GetCVar and GetCVar("language.2")
	return lang == "ua" or lang == "ut"
end

-- Накласти переклади з нашої таблиці на таблицю аддона, лише де типи збігаються
local function overlay(target, source, counterName)
	if type(target) ~= "table" or type(source) ~= "table" then return end
	for key, value in pairs(source) do
		local current = target[key]
		local sameType = (current ~= nil) and (type(current) == type(value))
		local sameSize = true
		if sameType and type(value) == "table" then
			sameSize = (#current == #value)
		end
		if sameType and sameSize then
			if type(value) == "table" then
				for i = 1, #value do current[i] = value[i] end -- на місці, бо меню тримає посилання
			else
				target[key] = value
			end
			M.stats[counterName] = M.stats[counterName] + 1
		else
			M.stats.skipped = M.stats.skipped + 1
		end
	end
end

-- Оновити вже побудоване меню налаштувань (основний аддон будує його до нас)
local TEXT_FIELDS = { "name", "tooltip", "text", "title", "buttonText", "warning" }
local function syncOptions(registered, fresh)
	for i = 1, #registered do
		local a, b = registered[i], fresh[i]
		if type(a) == "table" and type(b) == "table" and a.type == b.type then
			for _, field in ipairs(TEXT_FIELDS) do
				if type(b[field]) == "string" and type(a[field]) == "string" then
					a[field] = b[field]
					M.stats.panel = M.stats.panel + 1
				end
			end
			if type(a.choices) == "table" and type(b.choices) == "table" and #a.choices == #b.choices then
				for j = 1, #b.choices do a.choices[j] = b.choices[j] end
			end
			if type(a.controls) == "table" and type(b.controls) == "table" then
				syncOptions(a.controls, b.controls)
			end
		end
	end
end

local function refreshPanel()
	if not (WritCreater.Options and WritCreater.settings) then return end
	local registered = WritCreater.settings["options"]
	if type(registered) ~= "table" then return end
	local fresh = WritCreater.Options()
	if type(fresh) == "table" then syncOptions(registered, fresh) end
end

-- Безпечне розширення string.find: спершу працює як звичайно; лише якщо нічого
-- не знайдено, пробує українські відповідники англійського шаблону.
local function escapePattern(text)
	return (string.gsub(text, "[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

local function installFindExtension()
	if M.findInstalled or not M.alternatives then return end
	local originalFind = string.find
	local alternatives = M.alternatives
	string.find = function(s, pattern, init, plain)
		local a, b, c, d, e, f, g = originalFind(s, pattern, init, plain)
		if a then return a, b, c, d, e, f, g end
		local list = alternatives[pattern]
		if list and type(s) == "string" then
			for i = 1, #list do
				local alt = list[i]
				local x, y = originalFind(s, plain and alt or escapePattern(alt), init, plain)
				if x then return x, y end
			end
		end
		return nil
	end
	M.findInstalled = true
end

function M.Apply()
	if M.applied then return end
	if not isUkrainian() then return end
	if not WritCreater then note("основний аддон не знайдено"); return end
	M.applied = true

	guard("strings", overlay, WritCreater.strings, M.strings, "strings")
	guard("optionStrings", overlay, WritCreater.optionStrings, M.optionStrings, "options")
	guard("bindings", function()
		for id, text in pairs(M.bindings or {}) do
			if _G[id] then SafeAddString(_G[id], text, 9999) end
		end
	end)
	guard("find", installFindExtension)
	guard("panel", refreshPanel)
end

function M.Report()
	local lines = {
		"GoA UA Patch " .. M.version .. " для Lazy Writ Crafter",
		"Мова гри: " .. tostring(GetCVar and GetCVar("language.2")) .. ", застосовано: " .. tostring(M.applied == true),
		"Перекладено повідомлень: " .. M.stats.strings .. ", пунктів меню: " .. M.stats.options ..
			", пропущено (немає в цій версії аддона): " .. M.stats.skipped,
		"Оновлено підписів у меню: " .. M.stats.panel .. ", розширення пошуку: " .. tostring(M.findInstalled == true),
	}
	for i = 1, #M.log do lines[#lines + 1] = "Помилка: " .. M.log[i] end
	for i = 1, #lines do d(lines[i]) end
end

SLASH_COMMANDS["/goalwc"] = M.Report

M.Apply()
if not M.applied and isUkrainian() then
	-- Основний аддон ще не завантажений - чекаємо на нього
	EVENT_MANAGER:RegisterForEvent("GoA_LWC_UA", EVENT_ADD_ON_LOADED, function(_, name)
		if name == "DolgubonsLazyWritCreator" then
			EVENT_MANAGER:UnregisterForEvent("GoA_LWC_UA", EVENT_ADD_ON_LOADED)
			M.Apply()
		end
	end)
end
