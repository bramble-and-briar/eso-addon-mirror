-- Lua 5.1: real addon handlers, mocked ESO controls/hotbars/scenes/events.
local function setup(hud, ready, enabled, bootOnly, legacy)
    local env={hud=hud,ready=ready,textures=true,active=1,now=1000,gcd=0,controls={},events={},updates={},messages={}}
    HOTBAR_CATEGORY_PRIMARY,HOTBAR_CATEGORY_BACKUP=1,2
    CT_CONTROL,CT_TEXTURE,CT_LABEL,DT_HIGH,CENTER,TOP,TEXT_ALIGN_CENTER=1,2,3,4,5,6,7
    CT_BACKDROP,DL_BACKGROUND=8,9
    EVENT_ADD_ON_LOADED,EVENT_PLAYER_ACTIVATED,EVENT_HOTBAR_SLOT_UPDATED=10,11,12
    EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED,EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED=13,14
    EVENT_ACTION_SLOT_ABILITY_USED,EVENT_RETICLE_TARGET_CHANGED,EVENT_PLAYER_COMBAT_STATE=15,16,17
    EVENT_PLAYER_DEAD,EVENT_PLAYER_DEACTIVATED,EVENT_PLAYER_ALIVE=18,19,20
    SCENE_FRAGMENT_SHOWN="shown"
    GuiRoot={};SLASH_COMMANDS={};LibHarvensAddonSettings=nil
    local slots={
        [1]={[3]=118680,[4]=117690,[5]=118764,[6]=117624,[8]=9999},
        [2]={[3]=38745,[4]=9998,[5]=40382,[6]=38788}}
    local icons={[118680]="ability_necromancer_003_a",[117690]="ability_necromancer_002_a",
        [118764]="ability_necromancer_005_b",[117624]="ability_necromancer_001_a",
        [9999]="ability_necromancer_012_a",[9998]="ability_necromancer_004_b",
        [38745]="ability_2handed_002_a",[40382]="ability_fightersguild_004_a",[38788]="ability_2handed_003_a"}
    env.slots=slots
    function GetActiveHotbarCategory() return env.active end
    function GetSlotBoundId(slot,bar) return env.ready and (slots[bar or env.active][slot] or 0) or 0 end
    function GetAbilityIcon(id) return env.textures and icons[id] and ("/esoui/art/icons/"..icons[id]..".dds") or "" end
    function GetSlotTexture(slot,bar) return GetAbilityIcon(GetSlotBoundId(slot,bar)) end
    function GetSlotName(slot,bar) return "Skill"..GetSlotBoundId(slot,bar) end
    function IsUnitDead() return env.dead==true end
    function IsUnitInCombat() return env.combat==true end
    function DoesUnitExist() return env.aimed==true end
    function IsUnitAttackable() return env.aimed==true end
    function GetFrameTimeSeconds() return env.now/1000 end
    function GetSlotCooldownInfo() return env.gcd,1000,env.gcd>0 end
    function IsSlotUsable() return env.usable~=false end
    function zo_strformat(_,text) return text end
    function d(text) env.messages[#env.messages+1]=text end
    ZO_SavedVars={NewAccountWide=function(_,_,_,_,defaults)
        if enabled~=nil then defaults.enabled=enabled end
        if not legacy then defaults.hudVersion=1 end
        env.saved=defaults
        return defaults
    end}
    local controlMethods={}
    function controlMethods:SetHidden(value) self.hidden=value end
    function controlMethods:IsHidden() return self.hidden==true end
    function controlMethods:SetText(value) self.text=value end
    function controlMethods:SetTexture(value) self.texture=value end
    function controlMethods:SetDimensions(w,h) self.width,self.height=w,h end
    local function noop() end
    WINDOW_MANAGER={CreateControl=function(_,name)
        assert(not env.controls[name],"Duplicate control: "..name)
        local control=setmetatable({}, {__index=function(_,key)
            if controlMethods[key] then return controlMethods[key] end
            if key:match("^Set") then return noop end
        end})
        env.controls[name]=control
        return control
    end}
    function WINDOW_MANAGER:CreateTopLevelWindow(name)
        env.topLevelCalls=(env.topLevelCalls or 0)+1
        return self:CreateControl(name)
    end
    ZO_SimpleSceneFragment={New=function(_,root)
        local fragment={root=root,RegisterCallback=function(self,_,f) self.callback=f end}
        env.fragment=fragment
        return fragment
    end}
    HUD_SCENE={AddFragment=noop};HUD_UI_SCENE={AddFragment=noop}
    SCENE_MANAGER={IsShowing=function(_,name) return env.hud and name=="hud" end,
        GetCurrentScene=function() return {GetName=function() return env.hud and "hud" or "gamepadChat" end} end,
        RegisterCallback=function(_,name,callback) assert(name=="SceneStateChanged");env.sceneCallback=callback end,
        ShowBaseScene=function() env.hud=true end}
    EVENT_MANAGER={RegisterForEvent=function(_,name,event,f)
        env.events[event]=env.events[event] or {};env.events[event][name]=f
    end,UnregisterForEvent=function(_,name,event)
        if env.events[event] then env.events[event][name]=nil end
    end,RegisterForUpdate=function(_,name,interval,f)
        assert(interval==250 or interval==100 or interval==50);env.updates[name]=f
    end,UnregisterForUpdate=function(_,name) env.updates[name]=nil end}
    function env.emit(event,...)
        local callbacks={}
        for _,f in pairs(env.events[event] or {}) do callbacks[#callbacks+1]=f end
        for _,f in ipairs(callbacks) do f(event,...) end
    end
    assert(loadfile(ALDUIN_SOURCE or "AlduinRotation.lua"))()
    if not bootOnly then env.emit(EVENT_ADD_ON_LOADED,"AlduinRotation") end
    return env
end

if BASELINE_ONLY then
    local env=setup(true,false)
    env.emit(EVENT_PLAYER_ACTIVATED)
    env.ready=true
    env.emit(EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED)
    assert(env.controls.AlduinRotationLabel.text=="Auswertung bis 1:04 beendet",
        "Original code consumes the entire sequence while hotbars are empty")
    print("REPRODUCED 0.4.0: loading empty hotbars permanently consumes all steps without a cast")
    return
end

local env=setup(false,false)
local originalInit=env.events[EVENT_PLAYER_ACTIVATED].AlduinRotationBoot
assert(originalInit==nil,"Normal addon initialization removes boot fallback")
env.emit(EVENT_PLAYER_ACTIVATED)
assert(env.controls.AlduinRotationPrompt.hidden and env.updates.AlduinRotationReady)
env.hud,env.ready=true,true
env.updates.AlduinRotationReady()
assert(not env.controls.AlduinRotationPrompt.hidden,"Show when HUD and skills become ready after activation")
assert(env.controls.AlduinRotationSkill1.texture:find("003_a",1,true))
assert(env.controls.AlduinRotationLabel.text:find("Skill118680",1,true))
assert(not next(env.updates),"Startup readiness timer ends; idle display needs no permanent scan")
SLASH_COMMANDS["/alduin"]("status")
assert(env.messages[#env.messages-2]:find("Profil-Skills: 9/9",1,true))
assert(not next(env.updates),"Status starts no background update")

env=setup(true,true,nil,true)
local boot=env.events[EVENT_PLAYER_ACTIVATED].AlduinRotationBoot
env.emit(EVENT_PLAYER_ACTIVATED)
assert(not env.controls.AlduinRotationPrompt.hidden,"Activation fallback initializes even without ADD_ON_LOADED")
boot(EVENT_PLAYER_ACTIVATED)
assert(not env.controls.AlduinRotationPrompt.hidden,"Duplicate boot callback must not create duplicate UI")

env=setup(true,true)
env.textures=false
env.emit(EVENT_PLAYER_ACTIVATED)
assert(env.updates.AlduinRotationReady,"Keep bounded startup retry while the first texture is unavailable")
env.textures=true
env.updates.AlduinRotationReady()
assert(not next(env.updates) and env.controls.AlduinRotationSkill1.texture:find("003_a",1,true))

env=setup(true,false)
env.emit(EVENT_PLAYER_ACTIVATED)
env.ready=true
env.emit(EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED)
assert(env.controls.AlduinRotationLabel.text:find("Skill118680",1,true),"Late bar data cannot consume the sequence")
SLASH_COMMANDS["/alduin"]("")
env.emit(EVENT_ACTION_SLOT_ABILITY_USED,1) -- Light attack, never a sequence step.
assert(env.controls.AlduinRotationLabel.text:find("Skill118680",1,true))
env.emit(EVENT_ACTION_SLOT_ABILITY_USED,3)
assert(env.controls.AlduinRotationLabel.text:find("Skill117690",1,true))
env.ready=false
env.emit(EVENT_HOTBAR_SLOT_UPDATED,3,1)
env.ready=true
env.emit(EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED)
assert(env.controls.AlduinRotationLabel.text:find("Skill117690",1,true),"Transient empty bars cannot destroy progress")
env.emit(EVENT_ACTION_SLOT_ABILITY_USED,4)
assert(env.controls.AlduinRotationLabel.text:find("Skill9999",1,true))
env.emit(EVENT_ACTION_SLOT_ABILITY_USED,8)
assert(env.controls.AlduinRotationLabel.text:find("Leiste wechseln",1,true))
env.active=2
env.emit(EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED)
assert(env.controls.AlduinRotationLabel.text:find("Nächster Skill",1,true))
env.emit(EVENT_ACTION_SLOT_ABILITY_USED,5)
assert(env.controls.AlduinRotationLabel.text:find("Skill38788",1,true))

-- Missing preparation is skipped for recommendations, but only a real cast
-- commits progress through the recognized sequence.
env=setup(true,true)
env.slots[1][3]=nil
env.emit(EVENT_PLAYER_ACTIVATED)
assert(env.controls.AlduinRotationLabel.text:find("Skill117690",1,true))
env.emit(EVENT_ACTION_SLOT_ABILITY_USED,4)
assert(env.controls.AlduinRotationLabel.text:find("Skill9999",1,true))
assert(env.updates.AlduinRotation,"Using first recognized skill starts HUD even when preparation is absent")

env=setup(true,true)
env.textures=false
env.emit(EVENT_PLAYER_ACTIVATED)
SLASH_COMMANDS["/alduin"]("")
assert(env.controls.AlduinRotationSkill1.texture=="")
env.textures=true
env.updates.AlduinRotation()
assert(env.controls.AlduinRotationSkill1.texture:find("003_a",1,true),"Late texture updates even when bound ID is unchanged")
env.hud=false
env.updates.AlduinRotation()
assert(env.controls.AlduinRotationPrompt.hidden)
env.hud=true
env.sceneCallback()
env.updates.AlduinRotationScene()
assert(not env.controls.AlduinRotationPrompt.hidden)
SLASH_COMMANDS["/alduin"]("off")
assert(not next(env.updates) and env.controls.AlduinRotationPrompt.hidden)
SLASH_COMMANDS["/alduin"]("on")
assert(not env.controls.AlduinRotationPrompt.hidden and not next(env.updates))
env.emit(EVENT_PLAYER_DEAD)
assert(env.controls.AlduinRotationPrompt.hidden and not next(env.updates))

env=setup(false,false)
env.emit(EVENT_PLAYER_ACTIVATED)
local retry=env.updates.AlduinRotationReady
for i=1,20 do retry() end
assert(not next(env.updates),"No endless readiness loop when bars/HUD never arrive")
env=setup(true,true,false)
env.emit(EVENT_PLAYER_ACTIVATED)
assert(env.controls.AlduinRotationPrompt.hidden and not next(env.updates),"Respect saved disabled setting")
SLASH_COMMANDS["/alduin"](" START ")
assert(not env.controls.AlduinRotationPrompt.hidden and env.updates.AlduinRotation)

env=setup(true,true)
env.emit(EVENT_PLAYER_ACTIVATED)
assert(env.controls.AlduinRotationTitle.text=="ALDUIN ROTATION" and env.controls.AlduinRotationBackground)
assert(env.controls.AlduinRotationTiming.text=="Bereit")
-- Skill use advances without any light attack, as requested. Waiting out the
-- cooldown and light attacks do not consume further skills.
env.gcd=850
env.emit(EVENT_ACTION_SLOT_ABILITY_USED,3)
assert(env.controls.AlduinRotationLabel.text:find("Skill117690",1,true))
assert(env.controls.AlduinRotationTiming.text:find("0,9 s",1,true))
env.now,env.gcd=2000,0
env.updates.AlduinRotation()
assert(env.controls.AlduinRotationTiming.text=="Bereit")
env.emit(EVENT_ACTION_SLOT_ABILITY_USED,1)
assert(env.controls.AlduinRotationLabel.text:find("Skill117690",1,true),"LA is manual and never advances the skill queue")
env.emit(EVENT_ACTION_SLOT_ABILITY_USED,4)
assert(env.controls.AlduinRotationLabel.text:find("Skill9999",1,true))
assert(env.controls.AlduinRotationTiming.text=="Bereit","A real zero cooldown must not become an artificial one-second delay")
env.usable=false
env.updates.AlduinRotation()
assert(env.controls.AlduinRotationTiming.text=="Skill momentan nicht nutzbar")
GetSlotCooldownInfo=nil
env.usable=true
env.updates.AlduinRotation()
assert(env.controls.AlduinRotationTiming.text:find("Rhythmus ca.",1,true))
env.now=3000
env.updates.AlduinRotation()
assert(env.controls.AlduinRotationTiming.text=="Bereit")

env=setup(true,true,false,false,true)
env.emit(EVENT_PLAYER_ACTIVATED)
assert(env.saved.enabled and env.saved.hudVersion==1 and not env.controls.AlduinRotationPrompt.hidden,
    "Migrate to the requested HUD visibly once, even if the old helper was disabled")
SLASH_COMMANDS["/alduin"]("off")
assert(not env.saved.enabled and not next(env.updates))

env=setup(true,true)
env.emit(EVENT_PLAYER_ACTIVATED)
assert(env.topLevelCalls==1,"Use a real top-level HUD window")
assert(not env.fragment,"No competing scene fragment owns root visibility")
assert(not next(env.updates))
env.hud=false
env.sceneCallback()
assert(env.controls.AlduinRotationPrompt.hidden,"Opening chat hides the HUD")
env.updates.AlduinRotationScene()
assert(not next(env.updates),"Scene refresh is one-shot while idle")
-- Scene callback fires before the manager reports the newly restored HUD.
env.sceneCallback()
assert(env.controls.AlduinRotationPrompt.hidden)
env.hud=true
env.updates.AlduinRotationScene()
assert(not env.controls.AlduinRotationPrompt.hidden and not next(env.updates),
    "Closing chat restores idle HUD without an aimed enemy or a skill cast")
env.emit(EVENT_PLAYER_DEAD)
assert(env.controls.AlduinRotationPrompt.hidden)
env.emit(EVENT_PLAYER_ALIVE)
assert(not env.controls.AlduinRotationPrompt.hidden,"Revival restores idle HUD")
SLASH_COMMANDS["/alduin"]("off")
env.sceneCallback()
assert(env.controls.AlduinRotationPrompt.hidden and not next(env.updates),"Disabled HUD has no scene refresh loop")
print("PASS 0.5.1: top-level HUD, idle chat/menu return including early callbacks, one-shot scene refresh, revival, native GCD, manual LA/no gating, progress, delayed loading and cleanup")
