Maxxessibility = Maxxessibility or {}

-- Skill bar timers. The game already counts down a timed effect on the slot that cast it. This restyles that count
-- (larger, colored by state), frames the slot while the effect runs, changes the frame and color when the effect is
-- close to ending, and restyles the back-bar burn-down bar.

local TWO_PI = 2 * math.pi
local PULSE_PER_SECOND = 2
local TINT_ALPHA = 0.35
local EDGES = { "Top", "Bottom", "Left", "Right" }

Maxxessibility.SkillBar = {
	MinWarning = 0.5, MaxWarning = 10, WarningStep = 0.25, DefaultWarning = 3,
	MinSize = 100, MaxSize = 400, SizeStep = 25,
	MinThickness = 1, MaxThickness = 8,
	-- Colors are the pastel (Light) values from the Map Profiler's named colors.
	States = { "active", "warning", "fuse" },
	StateColors = { active = { 153, 255, 255 }, warning = { 255, 153, 153 }, fuse = { 255, 255, 153 } },
	-- Choice name in the menu, saved value, and the name of the game's sound (nil for none).
	Sounds = { { name = "Off", value = "off" }, { name = "Warning tone", value = "warning", sound = "COUNTDOWN_WARNING" }, { name = "Tick", value = "tick", sound = "COUNTDOWN_TICK" }, { name = "Ability ready", value = "ready", sound = "ABILITY_READY" } },
}
local SkillBar = Maxxessibility.SkillBar

function SkillBar.Defaults()
	local defaults = {
		enabled = true, diagnostics = false,
		warningSeconds = SkillBar.DefaultWarning, warningSound = "off",
		styleNumbers = true, activeSize = 150, warningSize = 200,
		showFrame = true, frameThickness = 3, warningTint = true, pulse = true,
		styleFuse = true, fuseSize = 200,
	}
	for _, state in ipairs(SkillBar.States) do
		local color = SkillBar.StateColors[state]
		defaults[state .. "Red"], defaults[state .. "Green"], defaults[state .. "Blue"], defaults[state .. "Alpha"] = color[1] / 255, color[2] / 255, color[3] / 255, 1
	end
	return defaults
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

function SkillBar.Initialize(settings)
	local missing = {}
	local function Need(present, name) if not present then missing[#missing + 1] = name end end
	Need(type(ActionButton) == "table" and type(ActionButton.UpdateTimer) == "function", "ActionButton.UpdateTimer")
	Need(type(ActionButton) == "table" and type(ActionButton.SetTimer) == "function", "ActionButton.SetTimer")
	Need(type(GetFrameTimeMilliseconds) == "function", "GetFrameTimeMilliseconds")
	Need(WINDOW_MANAGER ~= nil and type(WINDOW_MANAGER.CreateControl) == "function", "WINDOW_MANAGER.CreateControl")
	if #missing > 0 then
		local message = "!Maxxessibility skill bar timers unavailable. Missing: " .. table.concat(missing, ", ")
		d(message)
		return function() end, function() return { message } end
	end

	local buttons = setmetatable({}, { __mode = "k" })
	local fuses = setmetatable({}, { __mode = "k" })
	-- Raised whenever a setting changes, so each slot restyles itself on its next frame.
	local generation, failed, sequence, styledSlots = 0, false, 0, 0

	local function CreateTexture(parent, suffix)
		local texture = WINDOW_MANAGER:CreateControl("Maxxessibility" .. sequence .. suffix, parent, CT_TEXTURE)
		if texture.SetDrawTier and DT_HIGH then texture:SetDrawTier(DT_HIGH) end
		if texture.SetDrawLayer and DL_OVERLAY then texture:SetDrawLayer(DL_OVERLAY) end
		return texture
	end

	-- Frame and tint sit in one container over the slot's icon, so a single call fades all of them for the pulse.
	local function CreateOverlay(button, info)
		sequence = sequence + 1
		local parent = button.slot
		local anchor = button.flipCard or parent
		local container = WINDOW_MANAGER:CreateControl("Maxxessibility" .. sequence .. "State", parent, CT_CONTROL)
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

	local function RestoreNumber(info)
		if not info.numberStyled then return end
		info.text:SetFont(info.baseFont)
		info.text:SetDimensions(info.baseWidth, info.baseHeight)
		info.text:SetColor(info.baseR, info.baseG, info.baseB, info.baseA)
		info.numberStyled, info.percent = false, nil
	end

	local function Clear(info)
		RestoreNumber(info)
		if info.container then info.container:SetHidden(true) end
		info.state = nil
	end

	local function Color(state) return settings[state .. "Red"], settings[state .. "Green"], settings[state .. "Blue"], settings[state .. "Alpha"] end

	local function StyleNumber(info, state)
		if not settings.styleNumbers then
			RestoreNumber(info)
			return
		end
		local percent = state == "warning" and settings.warningSize or settings.activeSize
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

	local function StyleOverlay(button, info, state)
		if not settings.showFrame and not (settings.warningTint and state == "warning") then
			if info.container then info.container:SetHidden(true) end
			return
		end
		if not info.container then CreateOverlay(button, info) end
		local r, g, b, a = Color(state)
		local thickness = settings.frameThickness
		for _, name in ipairs(EDGES) do
			local edge = info.edges[name]
			edge:SetColor(r, g, b, a)
			edge:SetHidden(not settings.showFrame)
			if name == "Top" or name == "Bottom" then edge:SetHeight(thickness) else edge:SetWidth(thickness) end
		end
		info.tint:SetColor(r, g, b, a * TINT_ALPHA)
		info.tint:SetHidden(not (settings.warningTint and state == "warning"))
		info.container:SetHidden(false)
	end

	local function PlayWarningSound()
		local choice = settings.warningSound
		for _, sound in ipairs(SkillBar.Sounds) do
			if sound.value == choice and sound.sound and SOUNDS and SOUNDS[sound.sound] and type(PlaySound) == "function" then
				PlaySound(SOUNDS[sound.sound])
			end
		end
	end

	local function AfterUpdateTimer(button)
		local info = buttons[button]
		local text = button.timerText
		local endMS = button.endTimeMS
		if not settings.enabled or not endMS or not text or text:IsHidden() then
			if info and info.state then Clear(info) end
			return
		end
		local now = GetFrameTimeMilliseconds()
		local state = SkillBar.StateFor(endMS - now, settings.warningSeconds)
		info = info or NewInfo(button)
		if info.generation ~= generation or info.state ~= state then
			-- Sound only when a running effect reaches its warning point, not when an effect starts already inside it.
			if info.state == "active" and state == "warning" and not info.fresh then PlayWarningSound() end
			StyleNumber(info, state)
			StyleOverlay(button, info, state)
			info.generation, info.state = generation, state
		end
		info.fresh = false
		if info.container and settings.pulse and state == "warning" then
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
		if not settings.enabled or not settings.styleFuse or not timer.endTimeMS then
			if info then RestoreFuse(info) end
			return
		end
		if not info then
			info = { bar = bar, baseHeight = bar:GetHeight() }
			fuses[timer] = info
		end
		local state = SkillBar.StateFor(timer.endTimeMS - GetFrameTimeMilliseconds(), settings.warningSeconds) == "warning" and "warning" or "fuse"
		if info.generation ~= generation or info.state ~= state then
			local r, g, b, a = Color(state)
			bar:SetGradientColors(r, g, b, a, r, g, b, a)
			bar:SetHeight(math.max(1, math.floor(info.baseHeight * settings.fuseSize / 100 + 0.5)))
			info.generation, info.state, info.styled = generation, state, true
		end
	end

	local function Safe(after)
		return function(...)
			if failed then return end
			local ok, err = pcall(after, ...)
			if not ok then
				failed = true
				d("!Maxxessibility: skill bar timer error: " .. tostring(err))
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
		d("!Maxxessibility: back-bar timer restyling unavailable. Missing: ZO_ActionBarTimer.UpdateFillBar")
	else
		Wrap(ZO_ActionBarTimer, "UpdateFillBar", Safe(AfterUpdateFillBar))
	end

	local function Update()
		generation = generation + 1
	end

	local function Diagnose()
		local lines = { "!Maxxessibility skill bar: " .. (failed and "stopped after an error. " or "running. ") .. styledSlots .. " slots styled so far." }
		if type(GetSetting_Bool) == "function" and SETTING_TYPE_UI and UI_SETTING_SHOW_ACTION_BAR_TIMERS then
			lines[#lines + 1] = "ESO's Action Bar Timers setting is " .. (GetSetting_Bool(SETTING_TYPE_UI, UI_SETTING_SHOW_ACTION_BAR_TIMERS) and "on." or "off. Turn it on in Settings > Combat, or no timer is shown.")
		end
		lines[#lines + 1] = "Warning starts " .. string.format("%.2f", settings.warningSeconds) .. " s before the end of an effect."
		if fuseMissing then lines[#lines + 1] = "Back-bar timer restyling is unavailable." end
		local first = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX or 2
		local last = ACTION_BAR_ULTIMATE_SLOT_INDEX or 7
		if type(GetActionSlotEffectTimeRemaining) == "function" and type(GetActionSlotEffectDuration) == "function" and type(GetActiveHotbarCategory) == "function" then
			local hotbar = GetActiveHotbarCategory()
			for slot = first + 1, last + 1 do
				local remaining, duration = GetActionSlotEffectTimeRemaining(slot, hotbar), GetActionSlotEffectDuration(slot, hotbar)
				if duration and duration > 0 then
					lines[#lines + 1] = string.format("Slot %d: %.1f s left of %.1f s (%s).", slot, remaining / 1000, duration / 1000, SkillBar.StateFor(remaining, settings.warningSeconds))
				else
					lines[#lines + 1] = "Slot " .. slot .. ": no timed effect."
				end
			end
		end
		for _, info in pairs(buttons) do
			lines[#lines + 1] = "Timer font: " .. tostring(info.baseFont) .. (SkillBar.ScaleFont(info.baseFont, 100) and "" or " (not in the form face|size|style, so the number size cannot change)")
			break
		end
		return lines
	end

	return Update, Diagnose
end
