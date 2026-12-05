-- Prefer one trip directly to the selected house. Confirm arrival, not just a request.
FastReset.ExitRoute={}
local R=FastReset.ExitRoute
local pending
local eventName='FastResetExitRoute'
local function now() return GetGameTimeMilliseconds() end
local function clear()
    pending=nil
    EVENT_MANAGER:UnregisterForEvent(eventName,EVENT_PLAYER_ACTIVATED)
    EVENT_MANAGER:UnregisterForUpdate(eventName)
end
function R.Cancel() clear() end
function R.IsBusy() return pending~=nil end
local function inOriginal(state)
    return GetZoneId(GetUnitZoneIndex('player'))==state.zone
end
local function arrived()
    local state=pending
    local zone=GetZoneId(GetUnitZoneIndex('player'))
    if not state or type(zone)~='number' or zone<=0 or inOriginal(state) then return end
    clear()
    local inHouse=state.direct and GetCurrentZoneHouseId()==state.houseId
        and GetCurrentHouseOwner()==state.owner
    -- Do not start a second house trip when the direct trip already succeeded.
    FastReset.Shared.PrepareForNextTrial(inHouse,state.houseAttempted)
end
local function exitNormally(state)
    state.direct=false
    state.fallback=true
    state.expires=now()+30000
    if CanExitInstanceImmediately() then ExitInstanceImmediately() end
end
function R.Begin()
    if pending or not FastReset.savedVariables.enabled or not CanExitInstanceImmediately() then return false end
    local sv=FastReset.savedVariables
    local house=sv.ultiHouse or {}
    local configured=type(house.playerName)=='string' and house.playerName~=''
        and type(house.id)=='number' and house.id>0
    local dead=(IsUnitDeadOrReincarnating and IsUnitDeadOrReincarnating('player'))
        or (IsUnitDead and IsUnitDead('player'))
    local current,needed=FastReset.util.getUltimateTarget()
    local needsUlti=needed and current<needed
    local direct=needsUlti and sv.directUltiHouse~=false and sv.autoPortToUltiHouseEnabled and configured
        and not dead and not IsUnitInCombat('player')
    local state={zone=GetZoneId(GetUnitZoneIndex('player')),direct=direct,
        houseId=house.id,owner=house.playerName,expires=now()+15000}
    pending=state
    EVENT_MANAGER:RegisterForEvent(eventName,EVENT_PLAYER_ACTIVATED,arrived)
    EVENT_MANAGER:RegisterForUpdate(eventName,250,function()
        if pending~=state then return end
        if not sv.enabled or not IsUnitGrouped('player') then clear(); return end
        if not inOriginal(state) then arrived(); if pending~=state then return end end
        if now()<state.expires then return end
        if state.direct and inOriginal(state) then
            d('[FastReset] Direkte Hausreise nicht abgeschlossen. Normales Verlassen; keine zweite automatische Hausreise.')
            exitNormally(state)
        else
            clear()
            FastReset.ResetQueue.CancelPending()
            d('[FastReset] Reise nicht bestaetigt. Bitte Instanz/Hausreise manuell pruefen.')
        end
    end)
    if direct then
        state.houseAttempted=true
        local ok,requested=pcall(FastReset.Shared.PortToUltiHouse,true)
        if ok and requested==false then state.houseAttempted=false end
        if not ok or requested==false then exitNormally(state) end
    else
        exitNormally(state)
    end
    return true
end
