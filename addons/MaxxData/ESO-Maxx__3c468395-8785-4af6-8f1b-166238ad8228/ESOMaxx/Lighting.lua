local UPDATE_NAME = "ESOMaxxLighting"
local DAY_SECONDS = 20955
local MINUTES_PER_DAY = 1440
local UPDATE_MS = 500
local RETRY_MS = 2000
local RETRY_WINDOW_MS = 30000
local BACKOFF_MS = 10000

local function TimeMinutes(timestamp)
	return (timestamp % DAY_SECONDS) * MINUTES_PER_DAY / DAY_SECONDS
end

local function Scheduled(settings, timestamp)
	if not settings.lightingScheduleEnabled or settings.lightingStart == settings.lightingEnd then return false end
	local minute = TimeMinutes(timestamp)
	if settings.lightingStart < settings.lightingEnd then
		return minute >= settings.lightingStart and minute < settings.lightingEnd
	end
	return minute >= settings.lightingStart or minute < settings.lightingEnd
end

local function NextBoundary(settings, timestamp)
	if not settings.lightingScheduleEnabled or settings.lightingStart == settings.lightingEnd then return 0 end
	local cyclePosition = timestamp % DAY_SECONDS
	local start = settings.lightingStart * DAY_SECONDS / MINUTES_PER_DAY
	local finish = settings.lightingEnd * DAY_SECONDS / MINUTES_PER_DAY
	local deltaStart = (start - cyclePosition) % DAY_SECONDS
	local deltaEnd = (finish - cyclePosition) % DAY_SECONDS
	if deltaStart == 0 then deltaStart = DAY_SECONDS end
	if deltaEnd == 0 then deltaEnd = DAY_SECONDS end
	return math.ceil(timestamp + math.min(deltaStart, deltaEnd))
end

ESOMaxxLighting = {}
ESOMaxxLighting.Mementos = {
	{ id = 341, name = "Almalexia's Enchanted Lantern", source = "Complete A Favor Returned in Deshaan." },
	{ id = 336, name = "Finvir's Trinket", source = "Complete Can't Take It With Them in Bad Man's Hallows, Glenumbra." },
	{ id = 13092, name = "Remnant of Meridia's Light", source = "2025 Content Pass or 2025 Premium Edition bonus." },
	{ id = 10652, name = "Soul Crystals of the Returned", source = "Unfeathered Crown Crates; availability rotates." },
	{ id = 9862, name = "Astral Aurora Projector", source = "Celestial Crown Crates; availability rotates." },
}
local missingTimeReported = false

function ESOMaxxLighting.Memento(id)
	for _, item in ipairs(ESOMaxxLighting.Mementos) do
		if item.id == id then return item end
	end
end

function ESOMaxxLighting.Desired(settings, timestamp)
	if settings.lightingOverride ~= 0 and settings.lightingOverrideExpiry > 0 and timestamp >= settings.lightingOverrideExpiry then
		settings.lightingOverride, settings.lightingOverrideExpiry = 0, 0
	end
	if settings.lightingOverride ~= 0 then return settings.lightingOverride == 1 end
	return Scheduled(settings, timestamp)
end

local function Timestamp()
	if type(GetTimeStamp) ~= "function" then
		if not missingTimeReported then
			d("ESO Maxx lighting: clock unavailable: GetTimeStamp is missing.")
			missingTimeReported = true
		end
		return nil
	end
	missingTimeReported = false
	return GetTimeStamp()
end

function ESOMaxxLighting.TimeText(timestamp)
	if timestamp == nil then timestamp = Timestamp() end
	if timestamp == nil then return "unavailable" end
	local minute = math.floor(TimeMinutes(timestamp))
	return string.format("%02d:%02d", math.floor(minute / 60), minute % 60)
end

function ESOMaxxLighting.Current(settings)
	local timestamp = Timestamp()
	if timestamp == nil then return false end
	return ESOMaxxLighting.Desired(settings, timestamp)
end

function ESOMaxxLighting.SetManual(settings, enabled)
	settings.lightingOverride = enabled and 1 or 2
	settings.lightingOverrideExpiry = settings.lightingResetAtBoundary and NextBoundary(settings, GetTimeStamp()) or 0
end

function ESOMaxxLighting.Reset(settings)
	settings.lightingOverride, settings.lightingOverrideExpiry = 0, 0
end

function ESOMaxxLighting.ScheduleChanged(settings)
	if settings.lightingOverride ~= 0 then
		settings.lightingOverrideExpiry = settings.lightingResetAtBoundary and NextBoundary(settings, GetTimeStamp()) or 0
	end
end

function ESOMaxxLighting.Initialize(settings, refreshSettingsTime)
	local clock, registered, previousSettings, previousDesired
	local windowEnd, retryAfter = 0, 0
	local reported = {}

	local function ResetRetries()
		windowEnd, retryAfter = 0, 0
		reported.activation = nil
	end

	-- Missing game features are essential errors and always reported once; every other message is a warning and needs Warning Messages.
	local ESSENTIAL = { api = true, clock = true, time = true }
	local function Report(key, message)
		if reported[key] or not (ESSENTIAL[key] or settings.waypointWarnings) then return end
		d("ESO Maxx lighting: " .. message)
		reported[key] = true
	end

	local function ClockEnabled()
		return settings.enabled and settings.lightingShowClock
	end

	local function Active()
		return settings.enabled
	end

	local function CheckApis()
		for _, name in ipairs({ "GetFrameTimeMilliseconds", "GetCollectibleCategoryType", "IsCollectibleUnlocked", "IsCollectibleBlocked", "IsCollectibleUsable", "GetCollectibleCooldownAndDuration", "UseCollectible", "IsUnitInCombat" }) do
			if type(_G[name]) ~= "function" then Report("api", "unavailable: missing " .. name .. ".") return false end
		end
		if not GAMEPLAY_ACTOR_CATEGORY_PLAYER or not COLLECTIBLE_CATEGORY_TYPE_MEMENTO then
			Report("api", "unavailable: player actor or memento category is missing.")
			return false
		end
		return true
	end

	local function UpdateClock(timestamp)
		if not ClockEnabled() then
			if clock then clock:SetHidden(true) end
			return
		end
		if not clock then
			local compass = COMPASS and COMPASS.container
			if not compass or not GuiRoot or not CT_LABEL or not CENTER or not TEXT_ALIGN_CENTER then
				Report("clock", "clock unavailable: required HUD controls are missing.")
				return
			end
			clock = WINDOW_MANAGER:CreateControl(nil, compass, CT_LABEL)
			clock:SetMouseEnabled(false)
			clock:SetKeyboardEnabled(false)
			clock:SetFont("ZoFontGamepadBold34")
			clock:SetColor(1, 1, 1, 1)
			clock:SetDimensions(400, 60)
			clock:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
		end
		clock:ClearAnchors()
		clock:SetAnchor(CENTER, GuiRoot, CENTER, settings.lightingClockOffsetX, -settings.lightingClockOffsetY)
		clock:SetText(ESOMaxxLighting.TimeText(timestamp))
		clock:SetHidden(false)
	end

	local function Update()
		if not Active() then
			if clock then clock:SetHidden(true) end
			return
		end
		if type(GetTimeStamp) ~= "function" then
			Report("time", "clock unavailable: GetTimeStamp is missing.")
			if clock then clock:SetHidden(true) end
			return
		end
		local timestamp = GetTimeStamp()
		UpdateClock(timestamp)
		if refreshSettingsTime then refreshSettingsTime(timestamp) end
		local desired = ESOMaxxLighting.Desired(settings, timestamp)
		if desired ~= previousDesired then
			ResetRetries()
			previousDesired = desired
		end
		if settings.lightingScheduleEnabled and settings.lightingStart == settings.lightingEnd and settings.lightingOverride == 0 then
			Report("schedule", "start and end times match; change one to enable the schedule.")
		end
		if not desired then return end
		if not CheckApis() then return end
		local memento = ESOMaxxLighting.Memento(settings.lightingMemento)
		if not memento then Report("identity", "selected memento is unsupported.") return end
		local collectibleId = memento.id
		if GetCollectibleCategoryType(collectibleId) ~= COLLECTIBLE_CATEGORY_TYPE_MEMENTO then
			Report("identity", memento.name .. " is unavailable or is not a memento.")
			return
		end
		if not IsCollectibleUnlocked(collectibleId) then
			Report("locked", memento.name .. " is not unlocked.")
			return
		end
		reported.locked = nil
		if IsUnitInCombat("player") or IsCollectibleBlocked(collectibleId, GAMEPLAY_ACTOR_CATEGORY_PLAYER) or not IsCollectibleUsable(collectibleId, GAMEPLAY_ACTOR_CATEGORY_PLAYER) then
			ResetRetries()
			return
		end
		local now = GetFrameTimeMilliseconds()
		local remaining = GetCollectibleCooldownAndDuration(collectibleId)
		if type(remaining) ~= "number" or remaining ~= remaining or remaining < 0 or remaining == math.huge then
			Report("cooldown", memento.name .. " cooldown is unavailable or invalid.")
			return
		end
		reported.cooldown = nil
		if remaining > 0 then ResetRetries() return end
		if now < retryAfter then return end
		if windowEnd > 0 and now >= windowEnd then
			Report("activation", memento.name .. " activation did not start a cooldown after 30 seconds; retrying after a 10-second wait.")
			windowEnd, retryAfter = 0, now + BACKOFF_MS
			return
		end
		if windowEnd == 0 then windowEnd = now + RETRY_WINDOW_MS end
		UseCollectible(collectibleId, GAMEPLAY_ACTOR_CATEGORY_PLAYER)
		retryAfter = now + RETRY_MS
	end

	return function(newSettings)
		settings = newSettings
		local current = tostring(settings.enabled) .. ":" .. tostring(settings.lightingOverride) .. ":" .. tostring(settings.lightingScheduleEnabled) .. ":" .. tostring(settings.lightingStart) .. ":" .. tostring(settings.lightingEnd) .. ":" .. tostring(settings.lightingMemento)
		if current ~= previousSettings then
			ResetRetries()
			reported.schedule, reported.identity, reported.locked, reported.cooldown = nil, nil, nil, nil
			previousSettings = current
		end
		if Active() then
			if not registered then
				EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, UPDATE_MS, Update)
				registered = true
			end
			Update()
		else
			if registered then EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME) registered = false end
			if clock then clock:SetHidden(true) end
		end
	end
end
