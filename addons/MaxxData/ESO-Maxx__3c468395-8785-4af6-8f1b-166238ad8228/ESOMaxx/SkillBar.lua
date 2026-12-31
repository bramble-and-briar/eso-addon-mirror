-- Skill bar timers. The game already counts down a timed effect on the slot that cast it. This shows that count larger and
-- colored by state, either as our own label over the slot (the ESO number is hidden) or by restyling ESO's own number. It also
-- frames the slot while the effect runs, changes the frame and color when the effect is close to ending, can repeat a sound
-- through the warning, and restyles the back-bar burn-down bar. Settings live in ESO Maxx's saved variables under skillBar... keys.

local TWO_PI = 2 * math.pi
local PULSE_PER_SECOND = 2
local TINT_ALPHA = 0.35
local EDGES = { "Top", "Bottom", "Left", "Right" }
local STATE_KEYS = { active = "skillBarActive", warning = "skillBarWarning", fuse = "skillBarFuse" }
local CHANNELS = { "Red", "Green", "Blue", "Alpha" }

ESOMaxxSkillBar = {
	MinWarning = 0.5, MaxWarning = 10, WarningStep = 0.25, DefaultWarning = 3,
	MinSize = 100, MaxSize = 400, SizeStep = 25,
	MinThickness = 1, MaxThickness = 8,
	MinOverlaySize = 20, MaxOverlaySize = 80, OverlayStep = 2, DefaultOverlayActive = 36, DefaultOverlayWarning = 48,
	MinInterval = 0.25, MaxInterval = 10, IntervalStep = 0.25, DefaultInterval = 1,
	-- The overlay number uses a font path directly (the Lore Reader's path, which draws on PS5), so its point size is dependable.
	OverlayFace = "EsoUI/Common/Fonts/Univers67.slug",
	NumberModes = { { name = "Overlay", value = "overlay" }, { name = "ESO's number", value = "native" } },
	-- Colors are the pastel (Light) values of the Map Profiler's named colors.
	States = { "active", "warning", "fuse" },
	StateColors = { active = { 153, 255, 255 }, warning = { 255, 153, 153 }, fuse = { 255, 255, 153 } },
	-- Choice name in the menu, saved value, and the key of the game's sound in its SOUNDS table (nil for none). Add-ons cannot supply
	-- their own audio, so these are ESO's own sounds. "warning" is ESO's per-second countdown tick. PS5 testing found Ability ready,
	-- Ability click, Combat tip, Trial life change and Lockpick stress sound the same (probably one fallback sound), and Battleground
	-- warning too long to repeat, so those are gone.
	Sounds = {
		{ name = "Off", value = "off" },
		{ name = "Countdown tick", value = "warning", sound = "COUNTDOWN_WARNING" },
		{ name = "Ultimate ready", value = "ultimateReady", sound = "ABILITY_ULTIMATE_READY" },
		{ name = "New notification", value = "notification", sound = "NEW_NOTIFICATION" },
		{ name = "Objective accepted", value = "objective", sound = "OBJECTIVE_ACCEPTED" },
		{ name = "Announcement", value = "announcement", sound = "DISPLAY_ANNOUNCEMENT" },
		{ name = "Trial counter", value = "trialCounter", sound = "RAID_TRIAL_COUNTER_UPDATE" },
		{ name = "Tel Var multiplier", value = "telvar", sound = "TELVAR_MULTIPLIERUP" },
		{ name = "Champion point", value = "championPoint", sound = "CHAMPION_POINT_GAINED" },
	},
	ColorKeys = {},
}
local SkillBar = ESOMaxxSkillBar

local kinds = {}
for _, key in ipairs({ "skillBarEnabled", "skillBarDiagnostics", "skillBarStyleNumbers", "skillBarShowFrame", "skillBarWarningTint", "skillBarPulse", "skillBarStyleFuse" }) do kinds[key] = "boolean" end
for _, key in ipairs({ "skillBarActiveSize", "skillBarWarningSize", "skillBarFuseSize" }) do kinds[key] = "size" end
kinds.skillBarWarningSeconds, kinds.skillBarWarningSound, kinds.skillBarFrameThickness = "warning", "sound", "thickness"
kinds.skillBarNumberMode, kinds.skillBarSoundInterval = "mode", "interval"
kinds.skillBarOverlayActiveSize, kinds.skillBarOverlayWarningSize = "overlaySize", "overlaySize"
for _, state in ipairs(SkillBar.States) do
	SkillBar.ColorKeys[state] = {}
	for index, channel in ipairs(CHANNELS) do
		local key = STATE_KEYS[state] .. channel
		SkillBar.ColorKeys[state][index] = key
		kinds[key] = "color"
	end
end

function SkillBar.Defaults()
	local defaults = {
		skillBarEnabled = false, skillBarDiagnostics = false,
		skillBarWarningSeconds = SkillBar.DefaultWarning, skillBarWarningSound = "off", skillBarSoundInterval = SkillBar.DefaultInterval,
		skillBarStyleNumbers = true, skillBarNumberMode = "overlay", skillBarActiveSize = 150, skillBarWarningSize = 200,
		skillBarOverlayActiveSize = SkillBar.DefaultOverlayActive, skillBarOverlayWarningSize = SkillBar.DefaultOverlayWarning,
		skillBarShowFrame = true, skillBarFrameThickness = 3, skillBarWarningTint = true, skillBarPulse = true,
		skillBarStyleFuse = true, skillBarFuseSize = 200,
	}
	for key, value in pairs(SkillBar.ColorDefaults()) do defaults[key] = value end
	return defaults
end

-- Only the colors, for the Defaults button: the Color rows edit one chosen state at a time, so the library cannot reset them row by row.
function SkillBar.ColorDefaults()
	local defaults = {}
	for _, state in ipairs(SkillBar.States) do
		local color, keys = SkillBar.StateColors[state], SkillBar.ColorKeys[state]
		defaults[keys[1]], defaults[keys[2]], defaults[keys[3]], defaults[keys[4]] = color[1] / 255, color[2] / 255, color[3] / 255, 1
	end
	return defaults
end

function SkillBar.IsKey(key) return kinds[key] ~= nil end

-- Saved choices that no longer exist become the countdown tick: 1.2.0's Tick never played (ESO has no such sound), and 1.2.2 removed the
-- sounds that sounded alike or ran too long. "warning" is the sound that actually ticks.
local RETIRED_SOUNDS = { tick = true, ready = true, abilityClick = true, combatTip = true, bgWarning = true, trialLife = true, lockpick = true }
function SkillBar.MigrateSound(value)
	if RETIRED_SOUNDS[value] then return "warning" end
	return value
end

-- When the cues of one warning fall, in seconds after the warning point: at once, then every interval while the warning lasts.
-- An interval as long as the warning gives one cue.
function SkillBar.CueOffsets(warningSeconds, interval)
	local offsets = {}
	local index = 0
	while index * interval < warningSeconds - 1e-9 do
		offsets[#offsets + 1] = index * interval
		index = index + 1
	end
	return offsets
end

local SAMPLE_NAME = "ESOMaxxSkillBarSample"
local SAMPLE_MS = 25

-- Plays the chosen sound as a real warning would: a cue now, then repeated at the interval for the length of the warning time.
-- Pressing it again starts over. Returns true, or false and the reason the first cue could not play.
function SkillBar.PlaySample(settings)
	local ok, reason = SkillBar.Play(settings.skillBarWarningSound)
	if not ok then return false, reason end
	local offsets = SkillBar.CueOffsets(settings.skillBarWarningSeconds, settings.skillBarSoundInterval)
	local manager = EVENT_MANAGER
	if manager and type(manager.UnregisterForUpdate) == "function" then manager:UnregisterForUpdate(SAMPLE_NAME) end
	if #offsets < 2 then return true end
	if not manager or type(manager.RegisterForUpdate) ~= "function" or type(GetFrameTimeMilliseconds) ~= "function" then
		return true
	end
	local start, nextCue = GetFrameTimeMilliseconds(), 2
	manager:RegisterForUpdate(SAMPLE_NAME, SAMPLE_MS, function()
		local elapsed = (GetFrameTimeMilliseconds() - start) / 1000
		if elapsed >= offsets[nextCue] then
			SkillBar.Play(settings.skillBarWarningSound)
			nextCue = nextCue + 1
			-- Skip cues a slow frame already passed rather than playing them together.
			while offsets[nextCue] and elapsed >= offsets[nextCue] do nextCue = nextCue + 1 end
			if not offsets[nextCue] then manager:UnregisterForUpdate(SAMPLE_NAME) end
		end
	end)
	return true
end

-- Plays one of ESO's own sounds by saved value. Returns true, or false and the reason (nothing chosen, or ESO has no such sound).
function SkillBar.Play(value)
	for _, sound in ipairs(SkillBar.Sounds) do
		if sound.value == value then
			if not sound.sound then return false, "no sound is chosen" end
			local id = type(SOUNDS) == "table" and SOUNDS[sound.sound]
			if not id or type(PlaySound) ~= "function" then return false, "ESO has no sound named " .. sound.sound end
			PlaySound(id)
			return true
		end
	end
	return false, "unknown sound " .. tostring(value)
end

local function Fail(message)
	error("ESO Maxx skill bar: " .. message, 0)
end

local function OnStep(value, low, step)
	local steps = (value - low) / step
	return math.abs(steps - math.floor(steps + 0.5)) <= 0.00001
end

function SkillBar.Validate(key, value)
	local kind = kinds[key]
	if kind == "boolean" then
		if type(value) ~= "boolean" then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif kind == "warning" then
		if type(value) ~= "number" or value ~= value or value < SkillBar.MinWarning or value > SkillBar.MaxWarning or not OnStep(value, SkillBar.MinWarning, SkillBar.WarningStep) then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif kind == "sound" then
		for _, sound in ipairs(SkillBar.Sounds) do
			if sound.value == value then return end
		end
		Fail("invalid " .. key .. ": " .. tostring(value))
	elseif kind == "mode" then
		for _, mode in ipairs(SkillBar.NumberModes) do
			if mode.value == value then return end
		end
		Fail("invalid " .. key .. ": " .. tostring(value))
	elseif kind == "overlaySize" then
		if type(value) ~= "number" or value ~= value or value < SkillBar.MinOverlaySize or value > SkillBar.MaxOverlaySize or not OnStep(value, SkillBar.MinOverlaySize, SkillBar.OverlayStep) then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif kind == "interval" then
		if type(value) ~= "number" or value ~= value or value < SkillBar.MinInterval or value > SkillBar.MaxInterval or not OnStep(value, SkillBar.MinInterval, SkillBar.IntervalStep) then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif kind == "size" then
		if type(value) ~= "number" or value ~= value or value < SkillBar.MinSize or value > SkillBar.MaxSize or not OnStep(value, SkillBar.MinSize, SkillBar.SizeStep) then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif kind == "thickness" then
		if type(value) ~= "number" or value ~= math.floor(value) or value < SkillBar.MinThickness or value > SkillBar.MaxThickness then Fail("invalid " .. key .. ": " .. tostring(value)) end
	elseif kind == "color" then
		if type(value) ~= "number" or value ~= value or value < 0 or value > 1 then Fail("invalid " .. key .. ": " .. tostring(value)) end
	end
end

-- The warning is anchored to the end of the effect: it is on once the time left is at or below the chosen time.
-- An effect shorter than the chosen time is in warning for its whole length.
function SkillBar.StateFor(remainingMS, warningSeconds)
	if remainingMS <= warningSeconds * 1000 then return "warning" end
	return "active"
end

-- Opacity between 0.55 and 1, two pulses a second.
function SkillBar.PulseAlpha(frameMS)
	return 0.55 + 0.45 * (0.5 + 0.5 * math.sin(frameMS / 1000 * TWO_PI * PULSE_PER_SECOND))
end

-- A font string is face|size|style. Returns the scaled string and its size, or nil when the string is not in that form.
function SkillBar.ScaleFont(font, percent)
	if type(font) ~= "string" then return nil end
	local face, size, rest = font:match("^(.-)|([%d%.]+)(.*)$")
	size = tonumber(size)
	if not face or face == "" or not size then return nil end
	local scaled = math.max(1, math.floor(size * percent / 100 + 0.5))
	return face .. "|" .. scaled .. rest, scaled
end

-- Hooks the game's slot timers. settings is ESO Maxx's saved variables; returns Update(settings) and Diagnose().
function SkillBar.Initialize(settings)
	local missing = {}
	local function Need(present, name) if not present then missing[#missing + 1] = name end end
	Need(type(ActionButton) == "table" and type(ActionButton.UpdateTimer) == "function", "ActionButton.UpdateTimer")
	Need(type(ActionButton) == "table" and type(ActionButton.SetTimer) == "function", "ActionButton.SetTimer")
	Need(type(GetFrameTimeMilliseconds) == "function", "GetFrameTimeMilliseconds")
	Need(CT_LABEL ~= nil, "CT_LABEL")
	Need(WINDOW_MANAGER ~= nil and type(WINDOW_MANAGER.CreateControl) == "function", "WINDOW_MANAGER.CreateControl")
	if #missing > 0 then
		local message = "ESO Maxx skill bar timers unavailable. Missing: " .. table.concat(missing, ", ")
		d(message)
		return function() end, function() return { message } end
	end

	local buttons = setmetatable({}, { __mode = "k" })
	local fuses = setmetatable({}, { __mode = "k" })
	-- Raised whenever a setting changes, so each slot restyles itself on its next frame.
	local generation, failed, sequence, numberSequence, styledSlots, lastCueMS = 0, false, 0, 0, 0, nil

	-- The feature follows both the ESO Maxx switch and its own.
	local function On() return settings.enabled and settings.skillBarEnabled end

	local function CreateTexture(parent, suffix)
		local texture = WINDOW_MANAGER:CreateControl("ESOMaxxSkillBar" .. sequence .. suffix, parent, CT_TEXTURE)
		if texture.SetDrawTier and DT_HIGH then texture:SetDrawTier(DT_HIGH) end
		if texture.SetDrawLayer and DL_OVERLAY then texture:SetDrawLayer(DL_OVERLAY) end
		return texture
	end

	-- Frame and tint sit in one container over the slot's icon, so a single call fades all of them for the pulse.
	local function CreateOverlay(button, info)
		sequence = sequence + 1
		local parent = button.slot
		local anchor = button.flipCard or parent
		local container = WINDOW_MANAGER:CreateControl("ESOMaxxSkillBar" .. sequence .. "State", parent, CT_CONTROL)
		container:SetAnchor(TOPLEFT, anchor, TOPLEFT, 0, 0)
		container:SetAnchor(BOTTOMRIGHT, anchor, BOTTOMRIGHT, 0, 0)
		if container.SetDrawTier and DT_HIGH then container:SetDrawTier(DT_HIGH) end
		container:SetHidden(true)
		info.container = container
		info.tint = CreateTexture(container, "Tint")
		info.tint:SetAnchor(TOPLEFT, container, TOPLEFT, 0, 0)
		info.tint:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, 0, 0)
		info.edges = {}
		for _, name in ipairs(EDGES) do
			local edge = CreateTexture(container, name)
			if name == "Top" then
				edge:SetAnchor(TOPLEFT, container, TOPLEFT, 0, 0)
				edge:SetAnchor(TOPRIGHT, container, TOPRIGHT, 0, 0)
			elseif name == "Bottom" then
				edge:SetAnchor(BOTTOMLEFT, container, BOTTOMLEFT, 0, 0)
				edge:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, 0, 0)
			elseif name == "Left" then
				edge:SetAnchor(TOPLEFT, container, TOPLEFT, 0, 0)
				edge:SetAnchor(BOTTOMLEFT, container, BOTTOMLEFT, 0, 0)
			else
				edge:SetAnchor(TOPRIGHT, container, TOPRIGHT, 0, 0)
				edge:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, 0, 0)
			end
			info.edges[name] = edge
		end
	end

	local function NewInfo(button)
		local text = button.timerText
		local info = { text = text, baseFont = text:GetFont() }
		info.baseWidth, info.baseHeight = text:GetDimensions()
		info.baseR, info.baseG, info.baseB, info.baseA = text:GetColor()
		buttons[button] = info
		styledSlots = styledSlots + 1
		return info
	end

	local function RestoreNative(info)
		if not info.numberStyled then return end
		info.text:SetFont(info.baseFont)
		info.text:SetDimensions(info.baseWidth, info.baseHeight)
		info.text:SetColor(info.baseR, info.baseG, info.baseB, info.baseA)
		info.numberStyled, info.percent = false, nil
	end

	-- Our own number goes away and ESO's number is shown again.
	local function HideOverlayNumber(info)
		if info.label then info.label:SetHidden(true) end
		if info.nativeHidden then
			info.text:SetAlpha(1)
			info.nativeHidden = false
		end
		info.shownText = nil
	end

	local function RestoreNumber(info)
		HideOverlayNumber(info)
		RestoreNative(info)
	end

	local function Clear(info)
		RestoreNumber(info)
		if info.container then info.container:SetHidden(true) end
		info.state, info.nextCueMS = nil, nil
	end

	local function Color(state)
		local keys = SkillBar.ColorKeys[state]
		return settings[keys[1]], settings[keys[2]], settings[keys[3]], settings[keys[4]]
	end

	-- A label of our own, centered on the slot, drawn above its icon and frame. ESO's number is hidden while it shows.
	local function CreateNumber(button, info)
		numberSequence = numberSequence + 1
		local label = WINDOW_MANAGER:CreateControl("ESOMaxxSkillBar" .. numberSequence .. "Number", button.slot, CT_LABEL)
		label:SetAnchor(CENTER, button.flipCard or button.slot, CENTER, 0, 0)
		if label.SetHorizontalAlignment and TEXT_ALIGN_CENTER then label:SetHorizontalAlignment(TEXT_ALIGN_CENTER) end
		if label.SetVerticalAlignment and TEXT_ALIGN_CENTER then label:SetVerticalAlignment(TEXT_ALIGN_CENTER) end
		if label.SetDrawTier and DT_HIGH then label:SetDrawTier(DT_HIGH) end
		if label.SetDrawLayer and (DL_TEXT or DL_OVERLAY) then label:SetDrawLayer(DL_TEXT or DL_OVERLAY) end
		label:SetHidden(true)
		info.label = label
		return label
	end

	local function StyleNumber(button, info, state)
		if not settings.skillBarStyleNumbers then
			RestoreNumber(info)
			return
		end
		if settings.skillBarNumberMode == "overlay" then
			RestoreNative(info)
			local label = info.label or CreateNumber(button, info)
			local points = state == "warning" and settings.skillBarOverlayWarningSize or settings.skillBarOverlayActiveSize
			label:SetFont(string.format("%s|%d|soft-shadow-thick", SkillBar.OverlayFace, points))
			label:SetDimensions(points * 5, math.ceil(points * 1.5))
			label:SetColor(Color(state))
			label:SetHidden(false)
			info.nativeHidden, info.shownText = true, nil
			return
		end
		HideOverlayNumber(info)
		local percent = state == "warning" and settings.skillBarWarningSize or settings.skillBarActiveSize
		if info.percent ~= percent then
			local font, points = SkillBar.ScaleFont(info.baseFont, percent)
			-- The slot's own count is a fixed-height, ellipsis label, so a larger font needs a larger box to avoid being cut to dots.
			if font then
				info.text:SetFont(font)
				info.text:SetDimensions(math.max(info.baseWidth, points * 4), math.ceil(points * 1.5))
			end
			info.percent = percent
		end
		info.text:SetColor(Color(state))
		info.numberStyled = true
	end

	-- Every frame: ESO rewrites its number and its animations can fade it back in, so keep it hidden and copy its text.
	local function SyncNumber(info)
		info.text:SetAlpha(0)
		local text = info.text:GetText()
		if info.shownText ~= text then
			info.label:SetText(text)
			info.shownText = text
		end
	end

	local function StyleOverlay(button, info, state)
		if not settings.skillBarShowFrame and not (settings.skillBarWarningTint and state == "warning") then
			if info.container then info.container:SetHidden(true) end
			return
		end
		if not info.container then CreateOverlay(button, info) end
		local r, g, b, a = Color(state)
		local thickness = settings.skillBarFrameThickness
		for _, name in ipairs(EDGES) do
			local edge = info.edges[name]
			edge:SetColor(r, g, b, a)
			edge:SetHidden(not settings.skillBarShowFrame)
			if name == "Top" or name == "Bottom" then edge:SetHeight(thickness) else edge:SetWidth(thickness) end
		end
		info.tint:SetColor(r, g, b, a * TINT_ALPHA)
		info.tint:SetHidden(not (settings.skillBarWarningTint and state == "warning"))
		info.container:SetHidden(false)
	end

	-- One sound per frame, even when two slots reach their warning together.
	local function Cue(now)
		if lastCueMS == now then return end
		lastCueMS = now
		SkillBar.Play(settings.skillBarWarningSound)
	end

	local function AfterUpdateTimer(button)
		local info = buttons[button]
		local text = button.timerText
		local endMS = button.endTimeMS
		if not On() or not endMS or not text or text:IsHidden() then
			if info and info.state then Clear(info) end
			return
		end
		local now = GetFrameTimeMilliseconds()
		local state = SkillBar.StateFor(endMS - now, settings.skillBarWarningSeconds)
		info = info or NewInfo(button)
		if info.generation ~= generation or info.state ~= state then
			-- Sounds start only when a running effect reaches its warning point, not when an effect starts already inside it.
			if info.state == "active" and state == "warning" and not info.fresh then
				info.nextCueMS = now
			elseif state ~= "warning" then
				info.nextCueMS = nil
			end
			StyleNumber(button, info, state)
			StyleOverlay(button, info, state)
			info.generation, info.state = generation, state
		end
		info.fresh = false
		-- The first cue is at the warning point; it repeats at the chosen interval until the effect ends.
		if info.nextCueMS and now >= info.nextCueMS and now < endMS then
			Cue(now)
			local step = settings.skillBarSoundInterval * 1000
			info.nextCueMS = info.nextCueMS + step
			if info.nextCueMS <= now then info.nextCueMS = now + step end
		end
		if info.nativeHidden then SyncNumber(info) end
		if info.container and settings.skillBarPulse and state == "warning" then
			info.container:SetAlpha(SkillBar.PulseAlpha(now))
		elseif info.container then
			info.container:SetAlpha(1)
		end
	end

	local function AfterSetTimer(button)
		local info = buttons[button]
		if info then info.fresh = true end
	end

	local function RestoreFuse(info)
		if not info.styled then return end
		local colors = ZO_CAST_BAR_COLORS and ZO_CAST_STATE_BEGIN_CHARGE_UP and ZO_CAST_BAR_COLORS[ZO_CAST_STATE_BEGIN_CHARGE_UP]
		if colors and ZO_StatusBar_SetGradientColor then ZO_StatusBar_SetGradientColor(info.bar, colors) end
		info.bar:SetHeight(info.baseHeight)
		info.styled, info.state = false, nil
	end

	local function AfterUpdateFillBar(timer)
		local bar = timer.fillStatusBar
		if not bar then return end
		local info = fuses[timer]
		if not On() or not settings.skillBarStyleFuse or not timer.endTimeMS then
			if info then RestoreFuse(info) end
			return
		end
		if not info then
			info = { bar = bar, baseHeight = bar:GetHeight() }
			fuses[timer] = info
		end
		local state = SkillBar.StateFor(timer.endTimeMS - GetFrameTimeMilliseconds(), settings.skillBarWarningSeconds) == "warning" and "warning" or "fuse"
		if info.generation ~= generation or info.state ~= state then
			local r, g, b, a = Color(state)
			bar:SetGradientColors(r, g, b, a, r, g, b, a)
			bar:SetHeight(math.max(1, math.floor(info.baseHeight * settings.skillBarFuseSize / 100 + 0.5)))
			info.generation, info.state, info.styled = generation, state, true
		end
	end

	-- The first error is reported once and styling stops; the game's own timer keeps running.
	local function Safe(after)
		return function(...)
			if failed then return end
			local ok, err = pcall(after, ...)
			if not ok then
				failed = true
				d("ESO Maxx: skill bar timer error: " .. tostring(err))
			end
		end
	end

	local function Wrap(owner, name, after)
		local original = owner[name]
		owner[name] = function(...)
			original(...)
			after(...)
		end
	end

	Wrap(ActionButton, "SetTimer", Safe(AfterSetTimer))
	Wrap(ActionButton, "UpdateTimer", Safe(AfterUpdateTimer))
	local fuseMissing = not (type(ZO_ActionBarTimer) == "table" and type(ZO_ActionBarTimer.UpdateFillBar) == "function")
	if fuseMissing then
		d("ESO Maxx: back-bar timer restyling unavailable. Missing: ZO_ActionBarTimer.UpdateFillBar")
	else
		Wrap(ZO_ActionBarTimer, "UpdateFillBar", Safe(AfterUpdateFillBar))
	end

	local function Update(newSettings)
		settings = newSettings or settings
		generation = generation + 1
	end

	local function Diagnose()
		local lines = { "ESO Maxx skill bar: " .. (failed and "stopped after an error. " or "running. ") .. styledSlots .. " slots styled so far." }
		if type(GetSetting_Bool) == "function" and SETTING_TYPE_UI and UI_SETTING_SHOW_ACTION_BAR_TIMERS then
			lines[#lines + 1] = "ESO's Action Bar Timers setting is " .. (GetSetting_Bool(SETTING_TYPE_UI, UI_SETTING_SHOW_ACTION_BAR_TIMERS) and "on." or "off. Turn it on in Settings > Combat, or no timer is shown.")
		end
		lines[#lines + 1] = "Warning starts " .. string.format("%.2f", settings.skillBarWarningSeconds) .. " s before the end of an effect."
		lines[#lines + 1] = "Number display: " .. (settings.skillBarStyleNumbers and (settings.skillBarNumberMode == "overlay" and "overlay (our own label; ESO's number is hidden)." or "ESO's number, restyled.") or "ESO's number, unchanged.")
		lines[#lines + 1] = "Warning sound: " .. tostring(settings.skillBarWarningSound) .. ", repeating every " .. string.format("%.2f", settings.skillBarSoundInterval) .. " s."
		if fuseMissing then lines[#lines + 1] = "Back-bar timer restyling is unavailable." end
		local first = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX or 2
		local last = ACTION_BAR_ULTIMATE_SLOT_INDEX or 7
		if type(GetActionSlotEffectTimeRemaining) == "function" and type(GetActionSlotEffectDuration) == "function" and type(GetActiveHotbarCategory) == "function" then
			local hotbar = GetActiveHotbarCategory()
			for slot = first + 1, last + 1 do
				local remaining, duration = GetActionSlotEffectTimeRemaining(slot, hotbar), GetActionSlotEffectDuration(slot, hotbar)
				if duration and duration > 0 then
					lines[#lines + 1] = string.format("Slot %d: %.1f s left of %.1f s (%s).", slot, remaining / 1000, duration / 1000, SkillBar.StateFor(remaining, settings.skillBarWarningSeconds))
				else
					lines[#lines + 1] = "Slot " .. slot .. ": no timed effect."
				end
			end
		end
		for _, info in pairs(buttons) do
			lines[#lines + 1] = "Timer font: " .. tostring(info.baseFont) .. (SkillBar.ScaleFont(info.baseFont, 100) and "" or " (not in the form face|size|style, so ESO's number size cannot change; use Number display: Overlay)")
			break
		end
		return lines
	end

	return Update, Diagnose
end
