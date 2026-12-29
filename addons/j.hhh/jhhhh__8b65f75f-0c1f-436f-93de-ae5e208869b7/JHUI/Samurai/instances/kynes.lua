local sam = JHUI_Samurai

local ka = sam.Instance:New(1196, nil, nil)

ka:AddAlert(sam.TimerNotification:New("WrathofTides", "2bcaff", "Cleave", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {134050}, false))
ka:AddAlert(sam.TimerNotification:New("CrashingWave", "19e0ff", "Wave", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {134196}, false))

ka:AddAlert(sam.TimerNotification:New("kaMeteor", "19e000", "Meteor", EVENT_COMBAT_EVENT, ACTION_RESULT_EFFECT_GAINED, {134021, 140603, 140606}, true))
ka:AddAlert(sam.TimerNotification:New("kaPoison", "19e000", "Poison", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {133559, 139812}, true))
ka:AddAlert(sam.TimerNotification:New("kaStone", "ffcd57", "Stone", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {133546}, false))

ka:AddAlert(sam.TimerNotification:New("ToxicTide", "2bcaff", "Cone", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {132511}, false))


ka:AddAlert(sam.TimerNotification:New("BloodCleave", "2bcaff", "Cleave", EVENT_COMBAT_EVENT, ACTION_RESULT_BEGIN, {136976}, false))

table.insert(sam.instances, ka)
