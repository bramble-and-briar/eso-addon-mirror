local function say(s) d("Walk 017: "..s) end
local function access(name)
    if type(IsPrivateFunction)~="function" then return "unknown" end
    local ok,hidden=pcall(IsPrivateFunction,name)
    if not ok or hidden==nil then return "unknown" end
    if hidden then return "private" end
    if type(IsProtectedFunction)~="function" then return "unknown" end
    local checked,protected=pcall(IsProtectedFunction,name)
    if not checked or protected==nil then return "unknown" end
    if protected then return "protected" end
    local found,fn=pcall(function() return _G[name] end)
    if not found then return "inaccessible" end
    if type(fn)~="function" then return "missing" end
    return "visible"
end

-- Only the outer left-stick setting is written. Never apply or save global settings.
local system,outer=SETTING_TYPE_GAMEPAD,GAMEPAD_SETTING_DEADZONE_OUTER_LEFT_STICK
local transient=SETTINGS_SET_OPTION_DO_NOT_SAVE_TO_PERSISTED_DATA
local timer="WalkToggle017"
local active
local function store()
    WalkToggleConsoleSaved=WalkToggleConsoleSaved or {}
    return WalkToggleConsoleSaved
end
local function get()
    if system==nil or outer==nil or access("GetSetting")~="visible" then return nil end
    local ok,val=pcall(GetSetting,system,outer)
    if ok and tonumber(val) then return tostring(val) end
end
local function put(value)
    if transient==nil or access("SetSetting")~="visible" then return false end
    local ok,result=pcall(SetSetting,system,outer,value,transient)
    return ok and result~=false
end
local function same(a,b)
    return a and b and math.abs(tonumber(a)-tonumber(b))<0.00001
end
local function restore(reason)
    local saved=store()
    local old=saved.outer017
    active=nil
    EVENT_MANAGER:UnregisterForUpdate(timer)
    if not old then return say("No pending test.") end
    if not tonumber(old) or tonumber(old)<=0 or tonumber(old)>1 then
        return say("Invalid backup. Check Left Stick Outer Deadzone manually.")
    end
    local current=get()
    if not same(current,old) then
        put(old)
        current=get()
    end
    if same(current,old) then
        saved.outer017=nil
        say(reason..". Restored outer="..old)
    else
        say("Restore unconfirmed. Use /walk017 restore or set Left Stick Outer Deadzone to "..old.." manually.")
    end
end
local function busy()
    return IsUnitInCombat("player") or IsMounted() or IsUnitDead("player")
        or (IsPlayerInAvAWorld and IsPlayerInAvAWorld())
        or (IsActiveWorldBattleground and IsActiveWorldBattleground())
end
local function start()
    local saved=store()
    if active then return say("Test already running.") end
    if saved.outer017 then return restore("Previous test") end
    if transient==nil then return say("Temporary settings unavailable. No change.") end
    for _,name in ipairs({"SetSetting","GetSetting","GetGamepadLeftStickY"}) do
        local state=access(name)
        if state~="visible" then return say(name.."="..state..". No change.") end
    end
    if busy() then return say("Test on foot in a safe PvE area outside combat.") end
    local old=get()
    if not old or tonumber(old)<=0 or tonumber(old)>1 then return say("Cannot verify original outer deadzone.") end
    if access("IsSettingDeferred")=="visible" and IsSettingDeferred(system,outer) then
        return say("Setting requires deferred changes. Skipped.")
    end
    local run={peak=0,adjusted=0,count=0}
    active=run
    saved.outer017=old
    -- Independent timeout handles sampling failures. Ignore callbacks from earlier runs.
    zo_callLater(function()
        if active==run then restore("Timeout") end
    end,13000)
    if not put("2.5") then return restore("Write rejected") end
    local function sample()
        if active~=run then return end
        if busy() then return restore("Interrupted") end
        run.count=run.count+1
        if run.count==5 then
            run.value=get()
            if not run.value or tonumber(run.value)<=1 or tonumber(run.value)>2.501 then
                return restore("Requested 2.50, read "..tostring(run.value))
            end
        end
        if run.count>20 then
            local raw=math.abs(GetGamepadLeftStickY(false))
            local adjusted=math.abs(GetGamepadLeftStickY(true))
            if raw>run.peak then run.peak=raw end
            if adjusted>run.adjusted then run.adjusted=adjusted end
        end
        if run.count>=120 then
            restore(string.format("Outer %s, peak raw %.2f, adjusted %.2f",run.value,run.peak,run.adjusted))
        end
    end
    EVENT_MANAGER:RegisterForUpdate(timer,100,function()
        local ok=pcall(sample)
        if not ok and active==run then restore("Sampling failed") end
    end)
    say("Close chat and hold fully forward on a clear path. Restoring in 12 seconds.")
end
SLASH_COMMANDS["/walk017"]=function(input)
    local arg=(input or ""):lower():match("^%s*(.-)%s*$")
    if arg=="test" then
        local ok=pcall(start)
        if not ok then
            if active then restore("Test error") else say("Pre-check failed. No change.") end
        end
    elseif arg=="restore" or arg=="stop" then restore("Stopped")
    else say("Outer="..tostring(get())..". /walk017 test or /walk017 restore.") end
end
EVENT_MANAGER:RegisterForEvent(timer,EVENT_PLAYER_ACTIVATED,function()
    if store().outer017 then restore("Recovery") else say("Ready. /walk017 test") end
end)
EVENT_MANAGER:RegisterForEvent(timer,EVENT_PLAYER_DEACTIVATED,function()
    if store().outer017 then restore("Leaving area") end
end)
