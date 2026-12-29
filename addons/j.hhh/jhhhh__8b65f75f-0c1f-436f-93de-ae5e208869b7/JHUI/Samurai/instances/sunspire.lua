local sam = JHUI_Samurai

local EM = sam.EM

local ss = sam.Instance:New(1121, nil, nil)

local apocDeadline, apocFrame, interruptible
function sam.clearApoc()
    EM:UnregisterForUpdate(sam.name.."transApocCountdown")
    if apocFrame then sam.UI.hideAlert(apocFrame) end
    apocDeadline, apocFrame, interruptible = nil, nil, nil
end
local function apocCountdown()
    local remaining = apocDeadline and apocDeadline - GetGameTimeMilliseconds() or 0
    if remaining <= 0 then sam.clearApoc(); return end
    local label = interruptible and "|c00ff00Interrupt:|r" or "|cff0000Wait:|r"
    local color = remaining < 1000 and "ff0000" or "ffffff"
    sam.UI.displayAlert(apocFrame, string.format("%s |c%s%.1f|r", label, color, math.max(0.1, remaining/1000)))
end
local function transApoc(_, result, _, _, _, _, _, _, _, _, hitValue)
    if not sam.savedVars.notis.transApoc then return end
    if result == ACTION_RESULT_BEGIN and (hitValue == 2000 or hitValue == 5000) then
        interruptible = hitValue == 5000
        apocDeadline = GetGameTimeMilliseconds() + hitValue
        if not apocFrame then apocFrame = sam.UI.getAvailableNotificationFrame() end
        apocCountdown()
        EM:UnregisterForUpdate(sam.name.."transApocCountdown")
        EM:RegisterForUpdate(sam.name.."transApocCountdown", 100, apocCountdown)
    elseif result == ACTION_RESULT_EFFECT_FADED then sam.clearApoc() end
end
local function transition(_, result, _, _, _, _, _, _, _, targetType)
    if targetType == COMBAT_UNIT_TYPE_PLAYER and result == ACTION_RESULT_EFFECT_FADED then sam.clearApoc() end
end

local function registerApoc()
	EM:RegisterForEvent(sam.name.."TransApoc", EVENT_COMBAT_EVENT, transApoc)
	EM:AddFilterForEvent(sam.name.."TransApoc", EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, 121436)
	EM:RegisterForEvent(sam.name.."Transition", EVENT_COMBAT_EVENT, transition)
	EM:AddFilterForEvent(sam.name.."Transition", EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, 121216)
end

local function unregisterApoc()
    sam.clearApoc()
	EM:UnregisterForEvent(sam.name.."TransApoc", EVENT_COMBAT_EVENT)
	EM:UnregisterForEvent(sam.name.."Transition", EVENT_COMBAT_EVENT)
end

ss:AddAlert(sam.ActiveNotification:New(registerApoc, unregisterApoc, "transApoc"))

ss:AddAlert(sam.TimerNotification:New("ssNegate", "c60dff", "Negate", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {121411}, true))
ss:AddAlert(sam.TimerNotification:New("ssGale", "ffcb0d", "Gale", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {121422}, true))
ss:AddAlert(sam.TimerNotification:New("ssIce", "0dffe7", "Ice", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {121074}, true))

table.insert(sam.instances, ss)
