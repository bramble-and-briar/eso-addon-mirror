local sam = JHUI_Samurai

local EM = sam.EM

local spawnTimerFrame, spawnDeadline
sam.spawnTimerText = "|cE100FFBoss spawn:|r"
function sam.clearSpawnTimer()
    EM:UnregisterForUpdate(sam.name.."Prebuff")
    if spawnTimerFrame then sam.UI.hideAlert(spawnTimerFrame) end
    spawnTimerFrame, spawnDeadline = nil, nil
    sam.spawnTimerText = "|cE100FFBoss spawn:|r"
end
local function spawnCountDown()
    local remaining = spawnDeadline and spawnDeadline - GetGameTimeMilliseconds() or 0
    if remaining <= 0 then sam.clearSpawnTimer(); return end
    sam.UI.displayAlert(spawnTimerFrame, string.format("%s %.1f", sam.spawnTimerText, math.max(0.1, remaining/1000)))
end
function sam.spawnTimer(seconds, displayFormat)
    if not sam.savedVars.bossTimers or spawnTimerFrame or type(seconds) ~= "number" or seconds <= 0 then return end
    if displayFormat then sam.spawnTimerText = displayFormat end
    spawnDeadline = GetGameTimeMilliseconds() + seconds*1000
    spawnTimerFrame = sam.UI.getAvailableNotificationFrame()
    spawnCountDown()
    EM:RegisterForUpdate(sam.name.."Prebuff", 100, spawnCountDown)
end

local gen = sam.Instance:New(-1, nil, nil)


gen:AddAlert(sam.TimerNotification:New("TakingAim", "ffcb30", "Snipe", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {91736, 70695, 78781, 113146, 111209, 110898}, true))
gen:AddAlert(sam.TimerNotification:New("HeavyAttack", "e7ff30", "HA", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {14096, 40203, 120893, 49606, 111634, 48121}, true))
gen:AddAlert(sam.TimerNotification:New("HeavyStrike", "fc8403", "Heavy Strike", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {140230}, true))
gen:AddAlert(sam.TimerNotification:New("Bash", "38afff", "Bash", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {76538, 47466, 133685,}, true))
gen:AddAlert(sam.TimerNotification:New("HeavySlash", "ff681c", "Heavy Slash", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {128527, 115928}, true))
gen:AddAlert(sam.TimerNotification:New("UpperCut", "ff681c", "Uppercut", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {29378, 70809, 24648, 47488, 82735, 136961}, true))
gen:AddAlert(sam.TimerNotification:New("AnvilCracker", "ff421c", "Anvil Cracker", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {119817, 86914}, true))
gen:AddAlert(sam.TimerNotification:New("CrushingBlow", "ffd91c", "Crushing Blow", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {27826, 25034}, true))
gen:AddAlert(sam.TimerNotification:New("Boulder", "ff1cd9", "Boulder", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {49311, 115942}, true))
gen:AddAlert(sam.TimerNotification:New("Slam", "bfff1c", "Slam", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {50547}, true))
gen:AddAlert(sam.TimerNotification:New("PowerBash", "1cffc2", "Power Bash", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {29400}, true))
gen:AddAlert(sam.TimerNotification:New("ShieldBash", "1cffc2", "Shield Bash", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {58553}, true))
gen:AddAlert(sam.TimerNotification:New("LavaWhip", "ff6219", "Whip", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {110814, 111161}, true))
gen:AddAlert(sam.TimerNotification:New("TopplingBlow", "e134eb", "Toppling", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {111163}, true))
gen:AddAlert(sam.TimerNotification:New("ClashofBones", "00e5ff", "Clash", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {92892}, true))
gen:AddAlert(sam.TimerNotification:New("DrainResource", "00FF22", "Drain", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {54608}, true))
gen:AddAlert(sam.TimerNotification:New("Javelin", "ffcb30", "Javelin", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {64980}, true))
gen:AddAlert(sam.TimerNotification:New("Chomp", "ffcb30", "Chomp", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {124036, 130047, 130048, 130049}, true))

gen:AddAlert(sam.ActiveNotification:New(nil, nil, "LavaGeyser", "ff3019", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {112063}, "Geyser, dodge!", 2000, true))
gen:AddAlert(sam.ActiveNotification:New(nil, nil, "Rake", "00FFFF", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {111339}, "Hackwing Rake Inc", 2000, false))

sam.generalAlerts = gen

