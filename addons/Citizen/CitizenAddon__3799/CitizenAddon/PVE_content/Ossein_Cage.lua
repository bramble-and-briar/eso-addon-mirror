CitizenOC = {
    name = "CitizenOC",
}
local titanicLeapIds = {
    233477,
    234704,
    233452,
    233489,
    234722,
    233466,
}
local TitanicLeapActive = false

--Unregistor
local function Unregistor()
    EVENT_MANAGER:UnregisterForEvent(CitizenOC.name .."TrueShot", EVENT_COMBAT_EVENT)
    EVENT_MANAGER:UnregisterForEvent(CitizenOC.name .."JynStaffStrike", EVENT_COMBAT_EVENT)
    EVENT_MANAGER:UnregisterForEvent(CitizenOC.name .."SkorStaffStrike", EVENT_COMBAT_EVENT)
    for _, id in ipairs(titanicLeapIds) do
        EVENT_MANAGER:UnregisterForEvent(CitizenOC.name .."TitanicLeap".. id, EVENT_COMBAT_EVENT)
    end
end

---CitizenOC.name .."JynStaffStrike", EVENT_COMBAT_EVENT
    --COMBAT_RESULT, ACTION_RESULT_BEGIN
    --COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER
    --ABILITY_ID, 233584
---CitizenOC.name .."SkorStaffStrike", EVENT_COMBAT_EVENT
    --COMBAT_RESULT, ACTION_RESULT_BEGIN
    --COMBAT_UNIT_TYPE_PLAYER, COMBAT_UNIT_TYPE_PLAYER
    --ABILITY_ID, 233587
local function JynAndSkorStaffStrike(_, _, _, _, _, _, _, _, _, _, hitValue, _, _, _, _, _, abilityId, _)
    PlaySound(SOUNDS.DUEL_START)
    CombatAlerts.CastAlertsStart(abilityId, "StaffStrike!", hitValue, nil, nil, nil)
end

--Titanic Leap
local function TitanicLeap(_, _, _, _, _, _, _, _, _, _, hitValue, _, _, _, _, targetUnitId, _, _)
    if hitValue > 100 then
        if not TitanicLeapActive then
            TitanicLeapActive = true

            CitizenNotifier.Alert("|cff4444Titanic Leap|r", 3500, SOUNDS.DUEL_FORFEIT)

            -- if targetUnitId ~= nil then
            --     local _, x, y ,z = GetUnitRawWorldPosition(CitizenAddon.group.unitIdToUnitTag[targetUnitId])

            --     CitizenNotifier.WroldPositionIcon(x, y, z, CitizenMarker.iconData[13], 128, nil, nil, nil, {5000, true})
            -- end

            zo_callLater(function ()
                TitanicLeapActive = false
            end, 6000)
        -- else
        --     zo_callLater(function ()
        --         if targetUnitId ~= nil then
        --             local _, x, y ,z = GetUnitRawWorldPosition(CitizenAddon.group.unitIdToUnitTag[targetUnitId])

        --             CitizenNotifier.WroldPositionIcon(x, y, z, CitizenMarker.iconData[13], 128, nil, nil, nil, {4900, true})
        --         end
        --     end, 100)
        end
    end
end

--Archers true shot
local function TrueshotTracker(_, _, _, _, _, _, _, _, _, _, hitValue, _, _, _, _, targetUnitId, abilityId, _)
    if CitizenAddon.PVEcontent.OC.shaperOfFlesh.trueShotAny then
        CitizenNotifier.Alert("|cfa9c1bTrueShot|r", 1500, SOUNDS.DUEL_START)
        CombatAlerts.CastAlertsStart(abilityId, "TrueShot!", hitValue, nil, nil, nil)

    elseif targetUnitId == CitizenAddon.player.unitId then
        CitizenNotifier.Alert("|cfa9c1bTrueShot|r", 1500, SOUNDS.DUEL_START)
        CombatAlerts.CastAlertsStart(abilityId, "TrueShot ON YOU!", hitValue, nil, nil, nil)
    end
end

--Is player in combat with correct target
---CitizenAddon.name .."InCombatInOC", EVENT_PLAYER_COMBAT_STATE
function CitizenOC.CombatState(_, inCombat)
    if inCombat then
        if DoesUnitExist('boss1') then
            if GetUnitName('boss1')=="Shaper of Flesh" then
                if CitizenAddon.PVEcontent.OC.shaperOfFlesh.trueShot then
                    EVENT_MANAGER:RegisterForEvent(CitizenOC.name .."TrueShot", EVENT_COMBAT_EVENT, TrueshotTracker)--FILTERS
                        EVENT_MANAGER:AddFilterForEvent(CitizenOC.name .."TrueShot", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_BEGIN)
                        EVENT_MANAGER:AddFilterForEvent(CitizenOC.name .."TrueShot", EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, 236381)
                    --
                end
            end
            if GetUnitName('boss1')=="Jynorah" or GetUnitName('boss2')=="Jynorah" then
                if CitizenAddon.PVEcontent.OC.jynAndSkor.staffStrike then
                    EVENT_MANAGER:RegisterForEvent(CitizenOC.name .."JynStaffStrike", EVENT_COMBAT_EVENT, JynAndSkorStaffStrike)--FILTERS
                        EVENT_MANAGER:AddFilterForEvent(CitizenOC.name .."JynStaffStrike", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_BEGIN)
                        EVENT_MANAGER:AddFilterForEvent(CitizenOC.name .."JynStaffStrike", EVENT_COMBAT_EVENT, REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
                        EVENT_MANAGER:AddFilterForEvent(CitizenOC.name .."JynStaffStrike", EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, 233584)
                    --
                    EVENT_MANAGER:RegisterForEvent(CitizenOC.name .."SkorStaffStrike", EVENT_COMBAT_EVENT, JynAndSkorStaffStrike)--FILTERS
                        EVENT_MANAGER:AddFilterForEvent(CitizenOC.name .."SkorStaffStrike", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_BEGIN)
                        EVENT_MANAGER:AddFilterForEvent(CitizenOC.name .."SkorStaffStrike", EVENT_COMBAT_EVENT, REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
                        EVENT_MANAGER:AddFilterForEvent(CitizenOC.name .."SkorStaffStrike", EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, 233587)
                    --
                end
                if CitizenAddon.PVEcontent.OC.jynAndSkor.titanicLeap then
                    for _, id in ipairs(titanicLeapIds) do
                        EVENT_MANAGER:RegisterForEvent(CitizenOC.name .."TitanicLeap".. id, EVENT_COMBAT_EVENT, TitanicLeap)--FILTERS
                            EVENT_MANAGER:AddFilterForEvent(CitizenOC.name .."TitanicLeap".. id, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_BEGIN)
                            EVENT_MANAGER:AddFilterForEvent(CitizenOC.name .."TitanicLeap".. id, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, id)
                        -- 
                    end
                end
            end
        end
    else
        Unregistor()
    end
end