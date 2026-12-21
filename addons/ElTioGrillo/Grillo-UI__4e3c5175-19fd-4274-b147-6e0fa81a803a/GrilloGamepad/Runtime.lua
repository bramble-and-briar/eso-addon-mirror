local runtime = {visible=false}
GrilloGamepadRuntime = runtime
local function L(text) return runtime.L(text) end
local manager = EVENT_MANAGER
local loop = "GrilloGamepadVisuals"
local probe = "GrilloGamepadPerformance"
local tasks, byName = {}, {}
local cursor,lastFrame = 0,-1
local sample

local lastKeys
function runtime.ChatOpen()
    return (IsChatInputActive and IsChatInputActive()) or
        (CHAT_SYSTEM and CHAT_SYSTEM.IsTextEntryOpen and CHAT_SYSTEM:IsTextEntryOpen())
end
function runtime.GamepadKeys()
    if lastKeys~=nil and runtime.ChatOpen() then return lastKeys end
    lastKeys=IsInGamepadPreferredMode() and
        (not ZO_Keybindings_ShouldShowGamepadKeybind or not not ZO_Keybindings_ShouldShowGamepadKeybind())
    return lastKeys
end

function runtime.Add(key,interval,fn,onHide,onShow)
    local job={key=key,interval=interval,run=fn,hide=onHide,show=onShow,due=0}
    tasks[#tasks+1]=job
    byName[key]=job
end

function runtime.Request(key)
    local job=byName[key]
    if job then job.due=0 end
end

-- Only one group of UI controls is refreshed in a given frame.
local function dispatch()
    if not runtime.visible then return end
    local now=GetFrameTimeMilliseconds()
    if now==lastFrame then return end
    lastFrame=now
    for i=1,#tasks do
        cursor=cursor%#tasks+1
        local job=tasks[cursor]
        if now>=job.due then
            job.due=now+job.interval
            if sample then sample.calls=sample.calls+1 end
            job.run(now)
            return
        end
    end
end

local function setVisible(show)
    if runtime.visible==show then return end
    runtime.visible=show
    if sample then
        sample.transitions=sample.transitions+1
        sample.untilTime=GetFrameTimeMilliseconds()+750
    end
    if not show then
        manager:UnregisterForUpdate(loop)
        for _,job in ipairs(tasks) do if job.hide then job.hide() end end
        return
    end
    cursor=0
    for _,job in ipairs(tasks) do
        job.due=0
        if job.show then job.show() end
    end
    manager:RegisterForUpdate(loop,10,dispatch)
end

local transition=0
local function inHud()
    local a,b=HUD_SCENE:GetState(),HUD_UI_SCENE:GetState()
    return a==SCENE_SHOWN or b==SCENE_SHOWN or a==SCENE_SHOWING or b==SCENE_SHOWING
end
local function syncScene()
    transition=transition+1
    if inHud() then setVisible(true) return end
    if not runtime.visible then return end
    -- Chat transfers focus between HUD scenes. Do not dismantle the HUD in between.
    local ticket=transition
    zo_callLater(function()
        if ticket==transition and not inHud() then setVisible(false) end
    end,120)
end

-- Frame gaps are client-wide. They do not measure Lua CPU time.
local function finish()
    local s=sample
    if not s then return end
    sample=nil
    manager:UnregisterForUpdate(probe)
    d(string.format(L("|c99DB72Grillo UI|r  %d cambios de vista. Mayor intervalo entre fotogramas: %d ms. Durante transiciones: %s. Intervalos de 50 ms o más: %d. Actualizaciones del HUD: %d."),
        s.transitions,s.peak,s.edge>0 and (s.edge.." ms") or L("sin datos"),s.slow,s.calls))
end

function runtime.Measure()
    if sample then finish() return end
    local start=GetFrameTimeMilliseconds()
    local s={last=start,peak=0,edge=0,untilTime=-1,transitions=0,slow=0,calls=0}
    sample=s
    d(L("|c99DB72Grillo UI|r  Medición de 30 s. Abre y cierra el mapa, el inventario o un mercader. /ggperf para terminar antes."))
    manager:RegisterForUpdate(probe,0,function()
        local now=GetFrameTimeMilliseconds()
        local delta=now-s.last
        if delta<=0 then return end
        s.last=now
        s.peak=math.max(s.peak,delta)
        if now-delta<=s.untilTime then s.edge=math.max(s.edge,delta) end
        if delta>=50 then s.slow=s.slow+1 end
        if now-start>=30000 then finish() end
    end)
end

function runtime.Start()
    HUD_SCENE:RegisterCallback("StateChange",syncScene)
    HUD_UI_SCENE:RegisterCallback("StateChange",syncScene)
    manager:RegisterForEvent(loop,EVENT_PLAYER_ACTIVATED,syncScene)
    manager:RegisterForEvent(loop,EVENT_PLAYER_DEACTIVATED,function() transition=transition+1 setVisible(false) end)
    SLASH_COMMANDS["/ggperf"]=runtime.Measure
    syncScene()
end
