-- Fish Map: startup, event registration and slash commands.

local FMAP = FMAP
local ADDON = "FishMap"

local function EnsureDefaults(sv)
	sv.enabled = sv.enabled or {}
	for _, g in ipairs(FMAP.GROUP_ORDER) do
		if sv.enabled[g] == nil then sv.enabled[g] = true end
	end
	sv.buffEnabled = sv.buffEnabled or {}
	for _, k in ipairs(FMAP.BUFF_ORDER) do
		if sv.buffEnabled[k] == nil then sv.buffEnabled[k] = true end
	end
end

local function Slash(arg)
	local sub, rest = string.match(arg or "", "^(%S*)%s*(.*)$")
	if sub == "bt" then FMAP.BT.Slash(rest) return end
	local cmd, val = string.match(arg or "", "^(%S*)%s*(%S*)$")
	local sv = FMAP.sv
	local num = tonumber(val)
	if cmd == "test" then
		FMAP.StartTest()
	elseif cmd == "bufftest" then
		FMAP.StartBuffTest()
	elseif cmd == "text" and num then
		sv.textScale = num; FMAP.ApplyLayout(); FMAP.ApplyBuffLayout()
	elseif cmd == "scale" and num then
		sv.scale = num; FMAP.ApplyLayout(); sv.buffScale = num; FMAP.ApplyBuffLayout()
	elseif cmd == "x" and num then
		sv.x = num; FMAP.ApplyLayout()
	elseif cmd == "y" and num then
		sv.y = num; FMAP.ApplyLayout()
	elseif cmd == "debug" then
		sv.debug = not sv.debug
		d("[FMAP] debug " .. tostring(sv.debug))
	elseif cmd == "reset" then
		for k, v in pairs(FMAP.DEFAULTS) do
			if type(v) ~= "table" then sv[k] = v end
		end
		FMAP.ApplyLayout(); FMAP.ApplyBuffLayout()
	else
		d("[FMAP] /fishmap test | bufftest | bt ... | text N | scale N | x N | y N | reset | debug")
	end
end

local function OnPlayerActivated()
	FMAP.Reset()
	FMAP.BuffReset()
	FMAP.BT.OnActivated()
	FMAP.RegisterSettings()
end

local function OnAddOnLoaded(_, name)
	if name ~= ADDON then return end
	EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)

	FMAP.sv = ZO_SavedVars:NewAccountWide("FishMapVars", 1, nil, FMAP.DEFAULTS)
	EnsureDefaults(FMAP.sv)
	FMAP.BuildUI()
	FMAP.InitBuffs()
	FMAP.BuildBuffUI()
	FMAP.BT.Init()
	FMAP.Compass.Init()

	for id in pairs(FMAP.EFFECTS) do
		local evName = ADDON .. "Eff" .. id
		EVENT_MANAGER:RegisterForEvent(evName, EVENT_EFFECT_CHANGED, FMAP.OnEffectChanged)
		EVENT_MANAGER:AddFilterForEvent(evName, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, id)
	end
	EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
	EVENT_MANAGER:RegisterForUpdate(ADDON .. "Poll", 1000, FMAP.Poll)
	EVENT_MANAGER:RegisterForUpdate(ADDON .. "BuffPoll", 500, FMAP.BuffPoll)

	if SLASH_COMMANDS then
		SLASH_COMMANDS["/fishmap"] = Slash
	end
end

EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
