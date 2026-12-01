-- BrightGuard
-- Author: Animosity
--
-- Keeps the brightness you saved in "Calibrate Brightness" from being reset to the default
-- (too dark) when the PS5 client comes back up at login.
--
-- What is actually possible on console, measured on PS5 by the published add-ons that do this:
--
--   SetCVar("GAMMA_ADJUSTMENT", v)   silently dropped -- the console ignores add-on writes.
--                                    (A slider that sets the brightness does NOTHING here.)
--   SetSetting(...)                  private; raises a UI error even under pcall.
--   RefreshSettings()                DESTRUCTIVE -- copies the live value INTO the saved one.
--                                    Never called.
--   ApplySettings()                  WORKS -- the same call as the options screen "Apply"
--                                    button: it makes the engine use the brightness the game
--                                    itself saved in Calibrate Brightness.
--
-- So BrightGuard does the one thing that works: at login it checks the live brightness against
-- the saved one, and if the client reset it, it calls ApplySettings to put your saved value
-- back. It also opens a small panel (type /brightguard, or press the on-screen button) that
-- shows both numbers so you can confirm your saved brightness is not stuck at the default 100
-- -- if it is, set it brighter in Calibrate Brightness once, and from then on this add-on
-- keeps it there every login.

if BRIGHTGUARD then
	return
end

local addon = {
	name = "BrightGuard",
}

local DISPLAY_NAME = "BrightGuard"
local AUTHOR = "Animosity"
local SLASH = "/brightguard"
local CVAR = "GAMMA_ADJUSTMENT"
local APPLY = "ApplySettings"

-- When to look after the player is activated. The login reset has already happened by the time
-- add-ons load, so the first look is as soon as the world is up; the later ones cover a client
-- that sets its own value again during start-up. By 15 s the add-on is out of the way long
-- before you would open the calibration screen.
local RECHECK_DELAYS_MS = { 1000, 5000, 15000 }

-- Failed ApplySettings calls per session by the automatic path: enough for a client that needs
-- a second go, few enough that a no-op call is never repeated forever. A call that succeeds
-- does not count against this -- it did its job.
local MAX_AUTOMATIC_CALLS = 3

-- Anything the game reads as within this counts as equal (the CVar is a string and may come
-- back as "100.000000").
local TOLERANCE = 0.5

-- The client's default brightness. If your SAVED value sits at this, there is nothing brighter
-- to restore -- set it in Calibrate Brightness first.
local DEFAULT_BRIGHTNESS = 100

local LOG_LIMIT = 60

local PANEL_W = 480
local PANEL_H = 250

function addon:Init()
	self.author = AUTHOR
	self.baseTitle = DISPLAY_NAME
	self.title = DISPLAY_NAME

	self.accountDefaults = {
		-- Whether the saved brightness is restored at login.
		enabled = true,
	}

	self.log = {}
	self.loadedAtMs = (GetGameTimeMilliseconds and GetGameTimeMilliseconds()) or 0
end

-- ---------------------------------------------------------------------------------------
-- Small utilities
-- ---------------------------------------------------------------------------------------

local function NowMs()
	return GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0
end

local function Log(text, ...)
	local ok, message = pcall(string.format, text, ...)
	if not ok then
		message = text
	end
	local log = addon.log
	log[#log + 1] = string.format("+%.1fs %s", (NowMs() - addon.loadedAtMs) / 1000, message)
	if #log > LOG_LIMIT then
		table.remove(log, 1)
	end
end

local function Say(text)
	if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
		CHAT_ROUTER:AddSystemMessage(text)
	elseif CHAT_SYSTEM and CHAT_SYSTEM.AddMessage then
		CHAT_SYSTEM:AddMessage(text)
	else
		d(text)
	end
end

local function Line(text, ...)
	if select("#", ...) > 0 then
		local ok, formatted = pcall(string.format, text, ...)
		Say(ok and formatted or text)
	else
		Say(text)
	end
end

local function After(delayMs, callback)
	if zo_callLater then
		zo_callLater(callback, delayMs)
	else
		callback()
	end
end

-- ---------------------------------------------------------------------------------------
-- Reading the game's two brightness values
-- ---------------------------------------------------------------------------------------

local function Same(a, b)
	return a ~= nil and b ~= nil and math.abs(a - b) < TOLERANCE
end

local function Quoted(ok, value)
	if not ok then
		return "error: " .. tostring(value)
	end
	return string.format("%q", tostring(value))
end

-- The live value the renderer follows, or nil if it cannot be read.
local function ReadLive()
	if not GetCVar then
		return nil
	end
	local ok, raw = pcall(GetCVar, CVAR)
	return ok and tonumber(raw) or nil
end

local function RawLive()
	if not GetCVar then
		return "n/a"
	end
	return Quoted(pcall(GetCVar, CVAR))
end

local function SettingAvailable()
	return GetSetting ~= nil and SETTING_TYPE_GRAPHICS ~= nil and GRAPHICS_SETTING_GAMMA_ADJUSTMENT ~= nil
end

-- The value the player saved, or nil if it cannot be read.
local function ReadSaved()
	if not SettingAvailable() then
		return nil
	end
	local ok, raw = pcall(GetSetting, SETTING_TYPE_GRAPHICS, GRAPHICS_SETTING_GAMMA_ADJUSTMENT)
	return ok and tonumber(raw) or nil
end

local function RawSaved()
	if not SettingAvailable() then
		return "n/a"
	end
	return Quoted(pcall(GetSetting, SETTING_TYPE_GRAPHICS, GRAPHICS_SETTING_GAMMA_ADJUSTMENT))
end

-- How the client itself classes a function: "protected" (reachable from an add-on only through
-- CallSecureProtected), "private" (client code only) or "neither". Asking has no side effects.
local function Classify(name)
	if not (IsProtectedFunction and IsPrivateFunction) then
		return "n/a"
	end
	local okProtected, protected = pcall(IsProtectedFunction, name)
	local okPrivate, private = pcall(IsPrivateFunction, name)
	if not (okProtected and okPrivate) then
		return "unreadable"
	end
	if protected and private then
		return "protected+private"
	end
	return protected and "protected" or (private and "private" or "neither")
end

-- Calls a client function the way the client says it may be called, and reports what happened.
local function Invoke(name)
	local class = Classify(name)
	if class == "neither" then
		local fn = _G[name]
		if not fn then
			return "skipped (not defined)"
		end
		local ok, err = pcall(fn)
		return ok and "called" or ("ERROR " .. tostring(err))
	elseif class:find("protected") then
		-- Covers "protected" and "protected+private": both go through the secure path.
		if not CallSecureProtected then
			return "skipped (protected, CallSecureProtected unavailable)"
		end
		local ok, result = pcall(CallSecureProtected, name)
		return ok and ("called through CallSecureProtected, returned " .. tostring(result)) or ("ERROR " .. tostring(result))
	end
	return "skipped (" .. class .. ")"
end

-- ---------------------------------------------------------------------------------------
-- Restoring the saved brightness
-- ---------------------------------------------------------------------------------------

-- Makes the game apply the brightness the player saved, if the screen is not at it.
--
-- Returns one of
--   "agree"      the live value already matches the saved one; nothing was called
--   "pushed"     ApplySettings was called and the live value now follows the saved one
--   "overwrote"  ApplySettings was called and the SAVED value was replaced instead. The saved
--                brightness is lost; re-save it in Calibrate Brightness. Stops further calls.
--   "unchanged"  ApplySettings was called, or skipped as private, and nothing moved
--   "unreadable" the live or the saved value cannot be read, so nothing was called
--   "halted"     not called: an earlier call this session overwrote the saved brightness
--
-- `manual` is the player asking (panel button / slash): it ignores the call limit and the halt.
function addon:Restore(reason, manual)
	if self.halted and not manual then
		self.lastResult = "halted"
		Log("%s: not calling %s again, an earlier call overwrote the saved brightness", reason, APPLY)
		return self.lastResult
	end

	local saved, live = ReadSaved(), ReadLive()
	if saved == nil or live == nil then
		self.lastResult = "unreadable"
		Log("%s: cannot read the values (live %s, saved %s)", reason, RawLive(), RawSaved())
		return self.lastResult
	end

	if Same(live, saved) then
		self.lastResult = "agree"
		Log("%s: live %g already matches the saved brightness", reason, live)
		return self.lastResult
	end

	local outcome = Invoke(APPLY)
	local liveAfter, savedAfter = ReadLive(), ReadSaved()

	if not outcome or outcome:find("skipped") then
		-- Nothing was called, so nothing can have moved; report it as such.
		self.lastResult = "unchanged"
	elseif Same(liveAfter, saved) and (savedAfter == nil or Same(savedAfter, saved)) then
		self.lastResult = "pushed"
	elseif savedAfter ~= nil and not Same(savedAfter, saved) then
		self.lastResult = "overwrote"
		self.halted = true
	else
		self.lastResult = "unchanged"
	end

	-- Only a non-manual failed call counts against the per-session budget, so a client that
	-- needs a second go after a success still gets its tries. (The budget itself is checked in
	-- RestoreAtLogin before any call is made.)
	if not manual and self.lastResult ~= "pushed" then
		self.calls = (self.calls or 0) + 1
	end

	local after = function(v)
		return v == nil and "unreadable" or string.format("%g", v)
	end
	Log("%s: %s %s; live %g -> %s, saved %g -> %s => %s", reason, APPLY, outcome, live, after(liveAfter), saved, after(savedAfter), self.lastResult)
	return self.lastResult
end

-- The same, but only if the player has not turned the login restore off.
function addon:RestoreAtLogin(reason)
	if self.account and self.account.enabled == false then
		self.lastResult = "off"
		Log("%s: restoring the saved brightness at login is off, game left alone", reason)
		return self.lastResult
	end
	if (self.calls or 0) >= MAX_AUTOMATIC_CALLS then
		self.lastResult = "unchanged"
		Log("%s: automatic restore budget (%d failed calls) already used this session", reason, MAX_AUTOMATIC_CALLS)
		return self.lastResult
	end
	return self:Restore(reason, false)
end

function addon:Failed()
	local result = self.lastResult
	return result == "unchanged" or result == "overwrote" or result == "unreadable" or result == "halted"
end

-- ---------------------------------------------------------------------------------------
-- Confirmation panel (self-contained, no external libraries)
-- ---------------------------------------------------------------------------------------

local function BuildPanel()
	local root = ZO_CreateControl("BrightGuardRoot", SCREEN, CT_CONTROL)
	root:SetSize(PANEL_W, PANEL_H)
	root:Point(LEFT, 0, 40, 120)
	root:Hide()
	addon.root = root

	local bg = ZO_CreateControlAtParent("BrightGuardBg", root, CT_TEXTURE)
	bg:SetAllPointsToParent()
	bg:SetColor(0.05, 0.05, 0.08, 0.95)

	local border = ZO_CreateControlAtParent("BrightGuardBorder", root, CT_TEXTURE)
	border:SetAllPointsToParent(-1, -1, -1, -1)
	border:SetColor(0.42, 0.36, 0.20, 1)

	local title = ZO_CreateControlAtParent("BrightGuardTitle", root, CT_LABEL)
	title:Point(TOPLEFT, 16, -14)
	title:SetText(DISPLAY_NAME .. "  --  brightness guard")
	title:SetFont("GILDRUM18")
	title:SetColor(0.85, 0.72, 0.35)

	local savedLabel = ZO_CreateControlAtParent("BrightGuardSavedLabel", root, CT_LABEL)
	savedLabel:Point(TOPLEFT, 16, -44)
	savedLabel:SetText("Saved brightness (Calibrate Brightness):")
	savedLabel:SetFont("GILDRUM12")

	addon.savedValue = ZO_CreateControlAtParent("BrightGuardSavedValue", root, CT_LABEL)
	addon.savedValue:Point(TOPLEFT, PANEL_W - 16, -44, RIGHT)
	addon.savedValue:SetText("-")
	addon.savedValue:SetFont("GILDRUM12")
	addon.savedValue:SetColor(0.85, 0.85, 0.85)

	local liveLabel = ZO_CreateControlAtParent("BrightGuardLiveLabel", root, CT_LABEL)
	liveLabel:Point(TOPLEFT, 16, -70)
	liveLabel:SetText("Live brightness (what the screen uses):")
	liveLabel:SetFont("GILDRUM12")

	addon.liveValue = ZO_CreateControlAtParent("BrightGuardLiveValue", root, CT_LABEL)
	addon.liveValue:Point(TOPLEFT, PANEL_W - 16, -70, RIGHT)
	addon.liveValue:SetText("-")
	addon.liveValue:SetFont("GILDRUM12")
	addon.liveValue:SetColor(0.85, 0.85, 0.85)

	local note = ZO_CreateControlAtParent("BrightGuardNote", root, CT_LABEL)
	note:Point(TOPLEFT, 16, -96)
	note:SetWidth(PANEL_W - 32)
	note:SetWrapMode(EM_WRAPMODE_WORD)
	note:SetColor(0.7, 0.7, 0.75)
	note:SetFont("GILDRUM10")
	addon.note = note

	local button = ZO_CreateControlAtParent("BrightGuardButton", root, CT_BUTTON)
	button:Point(BOTTOMLEFT, 16, 14)
	button:SetWidth(200)
	button:SetText("Restore my saved brightness now")
	button.onActivate = function()
		addon:RestoreNow("panel button")
		RefreshPanel()
	end

	local close = ZO_CreateControlAtParent("BrightGuardClose", root, CT_BUTTON)
	close:Point(BOTTOMRIGHT, 16, 14)
	close:SetWidth(70)
	close:SetText("Close")
	close.onActivate = function()
		root:Hide()
		addon.panelOpen = false
	end

	return root
end

local function RefreshPanel()
	if not addon.root then
		return
	end
	local saved, live = ReadSaved(), ReadLive()
	addon.savedValue:SetText(saved ~= nil and string.format("%g", saved) or "unreadable")
	addon.liveValue:SetText(live ~= nil and string.format("%g", live) or "unreadable")

	if saved == nil or live == nil then
		addon.note:SetText("Could not read the values. Log in again, then open this panel.")
		addon.savedValue:SetColor(0.85, 0.85, 0.85)
	elseif Same(live, saved) then
		addon.note:SetText("Good -- your screen is using the brightness you saved. It will stay there after every login.")
		addon.savedValue:SetColor(0.5, 0.85, 0.5)
	else
		if Same(saved, DEFAULT_BRIGHTNESS) then
			addon.note:SetText("Your SAVED brightness is still the default (100). Set a brighter value once in Settings > Video > Calibrate Brightness, then press the button below -- after that this add-on keeps it for you.")
			addon.savedValue:SetColor(0.95, 0.6, 0.3)
		else
			addon.note:SetText("Your screen was reset to " .. string.format("%g", live) .. ". Press the button below to put your saved " .. string.format("%g", saved) .. " back.")
			addon.savedValue:SetColor(0.85, 0.85, 0.85)
		end
	end
end

local function OpenPanel()
	if not addon.root then
		BuildPanel()
	end
	RefreshPanel()
	addon.root:Show()
	addon.panelOpen = true
end

local function ClosePanel()
	if addon.root then
		addon.root:Hide()
	end
	addon.panelOpen = false
end

local function TogglePanel()
	if addon.panelOpen then
		ClosePanel()
	else
		OpenPanel()
	end
end

-- ---------------------------------------------------------------------------------------
-- Slash command
-- ---------------------------------------------------------------------------------------

local function Usage()
	Line(SLASH .. "            open the BrightGuard panel (saved vs live brightness + restore button)")
	Line(SLASH .. " resync     restore the saved brightness now")
	Line(SLASH .. " on | off   turn the automatic login restore on or off")
end

local function Status()
	local account = addon.account
	Line("|cFF69B4%s|r", DISPLAY_NAME)
	Line("  restore at login : %s", (account and account.enabled == false) and "off" or "on")
	Line("  live brightness  : %s   (%s)", RawLive(), CVAR)
	Line("  saved brightness : %s   (Calibrate Brightness)", RawSaved())
	Line("  last result      : %s", tostring(addon.lastResult))
end

-- What the player is told after asking for a restore by hand.
local function Describe(result)
	if result == "pushed" then
		return "done -- the screen now follows the brightness you saved"
	elseif result == "agree" then
		return "nothing to do -- the screen is already at the brightness you saved"
	elseif result == "overwrote" then
		return "the game overwrote your saved brightness instead; set it again in Calibrate Brightness"
	end
	return "not restored (" .. tostring(result) .. ")"
end

function addon:RestoreNow(reason)
	local result = self:Restore(reason, true)
	Line("%s: %s", DISPLAY_NAME, Describe(result))
	if self:Failed() then
		Line("  open the panel (%s) for both numbers and a retry button", SLASH)
	end
	return result
end

local function OnSlash(text)
	local command = (text or ""):match("^%s*(.-)%s*$"):lower()

	if command == "" or command == "status" or command == "panel" then
		Status()
		TogglePanel()
	elseif command == "resync" or command == "restore" then
		addon:RestoreNow("slash resync")
	elseif command == "on" then
		addon.account.enabled = true
		Log("slash on: restoring the saved brightness at login turned on")
		Line("restoring the saved brightness at login is on")
	elseif command == "off" then
		addon.account.enabled = false
		Log("slash off: restoring the saved brightness at login turned off")
		Line("restoring the saved brightness at login is off -- the game keeps whatever it loads")
	else
		Usage()
	end
end

-- ---------------------------------------------------------------------------------------
-- Bootstrap
-- ---------------------------------------------------------------------------------------

local function OnPlayerActivated()
	-- Only the first activation of a session is a login. Every later one is a zone change, and
	-- by then the player may well have used the calibration screen.
	if addon.activated then
		return
	end
	addon.activated = true

	-- Nothing to do again when the player has turned it off.
	if addon:RestoreAtLogin("player activated") == "off" then
		return
	end

	for index, delayMs in ipairs(RECHECK_DELAYS_MS) do
		local isLast = index == #RECHECK_DELAYS_MS
		After(delayMs, function()
			addon:RestoreAtLogin(string.format("recheck +%ds", math.floor(delayMs / 1000)))
			-- Said once, at the end, so a failure that clears itself on a later try is not announced.
			if isLast and addon:Failed() then
				if addon.lastResult == "overwrote" or addon.halted then
					Line("|cFF69B4%s|r: the game overwrote your saved brightness instead. Set it again in Calibrate Brightness, then open %s for the numbers.", DISPLAY_NAME, SLASH)
				else
					Line("|cFF69B4%s|r: could not restore the saved brightness (%s). Open %s to check both values and retry.", DISPLAY_NAME, tostring(addon.lastResult), SLASH)
				end
			end
		end)
	end
end

local function OnAddOnLoaded(_, loadedName)
	if loadedName ~= addon.name then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(addon.name, EVENT_ADD_ON_LOADED)

	addon.account = ZO_SavedVars:NewAccountWide("BrightGuard_Data", 1, nil, addon.accountDefaults)

	SLASH_COMMANDS[SLASH] = OnSlash

	Log("addon loaded: live %s, saved %s", RawLive(), RawSaved())

	EVENT_MANAGER:RegisterForEvent(addon.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

BRIGHTGUARD = addon
addon:Init()
EVENT_MANAGER:RegisterForEvent(addon.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
