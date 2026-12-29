local sam = JHUI_Samurai

local se = sam.Instance:New(1427, nil, nil)

se:AddAlert(sam.TimerNotification:New("seWamasuCharge", "00FF22", "Charge", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {200544, 191133}, false))

se:AddAlert(sam.TimerNotification:New("seButcher", "ffcb30", "Butcher", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {186685}, true))

se:AddAlert(sam.TimerNotification:New("seSunburst", "0005FF", "Sunburst", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {199344, 187059}, true))
se:AddAlert(sam.TimerNotification:New("seInferno", "0005FF", "Inferno", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {183778}, false))
se:AddAlert(sam.TimerNotification:New("seExecute", "E100FF", "BASH", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {198482, 198797}, false))
se:AddAlert(sam.ActiveNotification:New(nil, nil, "seExecuteN", "E100FF", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {198482, 198797}, "BASH!!!!", 1500, false))
se:AddAlert(sam.ActiveNotification:New(nil, nil, "sePoisonedMind", "FF0000", EVENT_COMBAT_EVENT, ACTION_RESULT_EFFECT_GAINED, {184710}, "Poisoned Mind", 10000, true))





se:AddAlert(sam.ActiveNotification:New(nil, nil, "seGreenPortal", "02FF00", EVENT_COMBAT_EVENT, ACTION_RESULT_EFFECT_GAINED, {184984}, "Green Portal!", 5000, true))
se:AddAlert(sam.ActiveNotification:New(nil, nil, "seRedPortal", "FF0000", EVENT_COMBAT_EVENT, ACTION_RESULT_EFFECT_GAINED, {184983}, "Red Portal!", 5000, true))
se:AddAlert(sam.ActiveNotification:New(nil, nil, "seBluePortal", "0005FF", EVENT_COMBAT_EVENT, ACTION_RESULT_EFFECT_GAINED, {183640}, "Blue Portal!", 5000, true))

table.insert(sam.instances, se)
