-- Перемикач мови для консолей (PS5, Xbox Series). Самі тексти - в gamedata/lang і EsoUI/lang.
-- На ПК у звичайному режимі нічого не робить: там працює ESO_UA_GoA. ForceConsoleFlow на ПК = консоль.
if not ZO_IsConsoleOrGameCoreUI() then return end

local NAME = "ESO_UA_GoA_Console"
local TITLE = "GoA ESO UA"
local settings
local dialogsRegistered = false

local function IsUkrainian()
	return GetCVar("language.2") == "ua"
end

local function SwitchLanguage(lang)
	if GetCVar("language.2") == lang then return end
	settings.restartPending = lang == "ua"
	if ZO_IsForceConsoleFlow() then -- лише на ПК є програма запуску, яка повертає свою мову
		SetCVar("IgnorePatcherLanguageSetting", lang == "ua" and "1" or "0")
	end
	SetCVar("language.2", lang)
	zo_callLater(function() ReloadUI("ingame") end, 500)
end

local RESTART = "повністю закрийте гру (на PS5: кнопка PS > гра > «Options» > «Close Game») і запустіть її знову."
-- Під час перемикання гра читає ua.lang у пам'ять доповнень (100 МБ), переповнює її й вимикає всі доповнення (PS5, 2026-12-26).
-- Тому сказати про це можна лише ДО перемикання: після нього цього коду вже немає, доки гравець не ввімкне доповнення.
local ENABLE = "«Додатки» > «Керувати моїми додатками» > трикутник (Xbox: Y) > «Перемкнути всі додатки»."

local function RegisterDialogs()
	if dialogsRegistered then return end
	dialogsRegistered = true

	ZO_Dialogs_RegisterCustomDialog("ESO_UA_GOA_CONSOLE_LANG", {
		gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
		canQueue = true,
		title = { text = TITLE },
		mainText = { text = "Мова гри / Game language\n\nЯк увімкнути українську:\n1. Виберіть «Українська». Гра вимкне всі доповнення й повідомить, що їм бракує пам'яті. Так і має бути.\n2. Після цього " .. RESTART .. "\n3. Увімкніть доповнення назад: " .. ENABLE },
		buttons = {
			{ text = "Українська", keybind = "DIALOG_PRIMARY", callback = function() SwitchLanguage("ua") end },
			{ text = "English", keybind = "DIALOG_SECONDARY", callback = function() SwitchLanguage("en") end },
			{ text = "Закрити / Close", keybind = "DIALOG_NEGATIVE" },
		},
	})

	ZO_Dialogs_RegisterCustomDialog("ESO_UA_GOA_CONSOLE_HINT", {
		gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
		canQueue = true,
		title = { text = TITLE },
		mainText = { text = "Український переклад встановлено, але гра зараз іншою мовою.\n\nЩоб увімкнути його, відкрийте головне меню й натисніть правий стік (R3)." },
		buttons = {
			{ text = "Зрозуміло", keybind = "DIALOG_NEGATIVE" },
			{ text = "Більше не показувати", keybind = "DIALOG_SECONDARY", callback = function() settings.hintHidden = true end },
		},
	})

	ZO_Dialogs_RegisterCustomDialog("ESO_UA_GOA_CONSOLE_RESTART", {
		gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
		canQueue = true,
		title = { text = TITLE },
		mainText = { text = "Українську ввімкнено. Якщо після перемикання мови ви ще не перезапускали гру, " .. RESTART .. " Без цього частина текстів може лишитися англійською або не з'явитися." },
		buttons = {
			{ text = "Зрозуміло", keybind = "DIALOG_NEGATIVE" },
		},
	})
end

local function ShowDialog(name)
	RegisterDialogs()
	ZO_Dialogs_ShowPlatformDialog(name)
end

local function ShowLanguageDialog()
	ShowDialog("ESO_UA_GOA_CONSOLE_LANG")
end

-- Назви рівнів складності за статтю персонажа, як у версії для ПК: <<player{ч/ж}>> у цих рядках гра не обробляє
local function ApplyGenderedStrings()
	if not IsUkrainian() then return end
	local female = GetUnitGender("player") == GENDER_FEMALE
	SafeAddString(SI_OVERLANDDIFFICULTYTYPE1, female and "Досвідчена" or "Досвідчений", 100)
	SafeAddString(SI_OVERLANDDIFFICULTYTYPE3, female and "Бездушна" or "Бездушний", 100)
end

-- R3 у головному меню відкриває вибір мови
local menuKeybind = {
	alignment = KEYBIND_STRIP_ALIGN_CENTER,
	{ name = "Мова / Language", keybind = "UI_SHORTCUT_RIGHT_STICK", callback = ShowLanguageDialog },
}

local function RegisterMenuKeybind()
	local scene = SCENE_MANAGER:GetScene("mainMenuGamepad")
	if not scene then return end
	scene:RegisterCallback("StateChange", function(_, newState)
		if newState == SCENE_SHOWING then
			KEYBIND_STRIP:AddKeybindButtonGroup(menuKeybind)
		elseif newState == SCENE_HIDDEN then
			KEYBIND_STRIP:RemoveKeybindButtonGroup(menuKeybind)
		end
	end)
end

local function OnPlayerActivated()
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
	ApplyGenderedStrings()
	RegisterMenuKeybind()
	if IsUkrainian() then
		if settings.restartPending then
			settings.restartPending = false
			zo_callLater(function() ShowDialog("ESO_UA_GOA_CONSOLE_RESTART") end, 3000)
		end
	elseif not settings.hintHidden then
		zo_callLater(function() ShowDialog("ESO_UA_GOA_CONSOLE_HINT") end, 3000)
	end
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
	if addonName ~= NAME then return end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	settings = ZO_SavedVars:NewAccountWide("ESO_UA_GoA_Console_SV", 1, nil, { hintHidden = false, restartPending = false })
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end)

SLASH_COMMANDS["/lang"] = ShowLanguageDialog
