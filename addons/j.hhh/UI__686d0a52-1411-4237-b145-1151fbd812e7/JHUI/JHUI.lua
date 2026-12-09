-- Standalone adaptation of MyUI 1.9.57 / Bandits UI.
local NAME = "JHUI"
local IMPACT_ANIMATION = true
local IgnoreAbility={
	[50011]=true,--Dummy
	[51487]=true,--Shehai Shockwave
	[20546]=true,--Prioritize Hit
	[69168]=true,--Purifying Light Heal FX
	[20667]=true,--Heal Cast Test
	[27278]=true,--Clensing Ritual Dummy
	[52515]=true,--Grand Healing Fx
	[20663]=true,--Range Cast Test
	[41189]=true,--Combat Prayer
	[31221]=true,--Skyshard Collect
	[36010]=true,--Mount Up
	[41467]=true,--Regeneration Dummy
	[57466]=true,--Rapid Regeneration Dummy
	[57468]=true,--Mutagen Dummy
	[61898]=true,--Minor Savagery
	[95806]=true,--Static Charge (Dark Anchor)
	[87876]=true,--Betty Netch Restore Magicka
	[37360]=true,--No Light Attacks
	[74347]=true,--Lunar Bastion
	[77154]=true,--Hist Dart
	}

local lastDamage, active = nil, false
local texture, eye, animation, timeline
local settings
local styles = {"Basegame", "Custom"}
local paths = { ["Basegame"] = "EsoUI/Art/Reticle/reticleAnim.dds", ["Custom"] = "/JHUI/textures/reticle/reticle5.dds" }
local function allowed()
    return type(GetDisplayName)=="function" and string.lower(tostring(GetDisplayName() or "")):gsub("^@", "")=="jh20405270"
end
local function color()
    if not active then return 1,1,1,1 end
    if lastDamage and GetGameTimeMilliseconds()-lastDamage<10000 then return 1,0,0,1 end
    return 1,1,.2,1
end
local function paint()
    if timeline and timeline:IsPlaying() then return end
    texture:SetColor(color())
    if eye then eye:SetColor(color()) end
end
local function mode()
    local style = settings.style
    texture:SetAlpha(style == "Basegame" and 1 or .6)
    texture:SetTextureRotation(0)
    texture:SetTexture(paths[style])
end
local function selectStyle(style)
    if not paths[style] then return end
    settings.style = style
    mode()
    paint()
end
local function registerMenu()
    local lam = LibAddonMenu2
    if not lam and LibStub then
        local ok, lib = pcall(LibStub, "LibAddonMenu-2.0")
        if ok then lam = lib end
    end
    if lam and lam.RegisterAddonPanel and lam.RegisterOptionControls then
        lam:RegisterAddonPanel(NAME.."Options", {
            type="panel", name="JH UI", displayName="JH UI",
            author="Satuve, j.hhh", version="1.0.14", registerForRefresh=true,
            registerForDefaults=true,
        })
        local options = {{
            type="dropdown", name="Reticle Design", choices=styles,
            getFunc=function() return settings.style end,
            setFunc=selectStyle, default="Custom",
        }, {type="button", name="Move Frames", tooltip="UI-Editor öffnen", func=function() if MyUIMover.StartMoveFramesFromChat then MyUIMover.StartMoveFramesFromChat() end end}}
        if PenTest and PenTest.GetJHOptions then
            local penOptions = PenTest.GetJHOptions()
            if penOptions then
                options[#options+1]={type="header",name="PenTest"}
                for _,option in ipairs(penOptions) do options[#options+1]=option end
            end
        end
        for _,option in ipairs(MyUIMover.extraOptions) do options[#options+1]=option end
        if OffBalanceTracker and OffBalanceTracker.SV and OffBalanceTracker.CreateSettings then
            options[#options+1]={type="header",name="Off Balance Tracker"}
            for _,option in ipairs(OffBalanceTracker.CreateSettings()) do options[#options+1]=option end
        end
        if MyUI_GetBossBarOptions then options[#options+1]={type="submenu",name="Alternative Boss Bar",controls=MyUI_GetBossBarOptions()} end
        lam:RegisterOptionControls(NAME.."Options",options)
    end
    if SLASH_COMMANDS then
        SLASH_COMMANDS["/myreticle"] = function(arg)
            local value = tostring(arg or ""):lower():match("^%s*(.-)%s*$")
            local choice = ({["0"]="Basegame", ["1"]="Custom", ["basegame"]="Basegame", ["custom"]="Custom", ["triangle 1"]="Custom"})[value]
            if choice then selectStyle(choice) else
                local i = 1
                for n,v in ipairs(styles) do if v == settings.style then i=n break end end
                selectStyle(styles[i % #styles + 1])
            end
            if d then d("JH UI: "..settings.style) end
        end
    end
end
local function combat(_, state)
    active=state
    if not state then lastDamage=nil end
    if timeline and timeline:IsPlaying() then timeline:Stop() end
    paint()
end
local function damage(_,result,isError,abilityName,abilityGraphic,slot,sourceName,sourceType,targetNameValue,targetType,hitValue,powerType,damageType,log,sourceId,targetId,abilityId)
    if isError or not hitValue or hitValue<5 or hitValue>200000 or not abilityId or IgnoreAbility[abilityId] or not targetId or targetType==COMBAT_UNIT_TYPE_PLAYER_PET then return end
    local outgoing=sourceType==COMBAT_UNIT_TYPE_PLAYER or sourceType==COMBAT_UNIT_TYPE_PLAYER_PET
    if outgoing or targetType==COMBAT_UNIT_TYPE_PLAYER then
        lastDamage=GetGameTimeMilliseconds()
        if active then paint() end
    end
end
local function initialize()
    if not allowed() or not ZO_ReticleContainerReticle then return end
    EVENT_MANAGER:UnregisterForEvent(NAME,EVENT_PLAYER_ACTIVATED)
    texture=ZO_ReticleContainerReticle
    eye=ZO_ReticleContainerStealthIconStealthEye
    settings=ZO_SavedVars:NewAccountWide("MyUIReticleVars",1,nil,{style="Custom"})
    if not paths[settings.style] then settings.style="Custom" end
    if MyUIMover.modulesReady then registerMenu()
    else MyUIMover.OnModulesReady=registerMenu end
    if IMPACT_ANIMATION and RETICLE and RETICLE.control then
        animation,timeline=CreateSimpleAnimation(ANIMATION_COLOR,texture,0)
        animation:SetStartColor(1,1,1,.5)
        animation:SetEasingFunction(ZO_EaseOutQuadratic)
        animation:SetDuration(750)
        timeline:SetPlaybackType(ANIMATION_PLAYBACK_ONE_SHOT,1)
        RETICLE.control:UnregisterForEvent(EVENT_IMPACTFUL_HIT)
        EVENT_MANAGER:RegisterForEvent(NAME,EVENT_IMPACTFUL_HIT,function()
            animation:SetEndColor(active and 1 or 1,active and 0 or 1,active and 0 or 1,1)
            timeline:PlayFromStart()
        end)
    end
    mode()
    combat(nil,IsUnitInCombat("player"))
    EVENT_MANAGER:RegisterForEvent(NAME,EVENT_PLAYER_COMBAT_STATE,combat)
    local results={ACTION_RESULT_DAMAGE,ACTION_RESULT_CRITICAL_DAMAGE,ACTION_RESULT_BLOCKED_DAMAGE,ACTION_RESULT_DOT_TICK,ACTION_RESULT_DOT_TICK_CRITICAL,ACTION_RESULT_DAMAGE_SHIELDED}
    for i,result in ipairs(results) do
        local key=NAME.."Damage"..i
        EVENT_MANAGER:RegisterForEvent(key,EVENT_COMBAT_EVENT,damage)
        EVENT_MANAGER:AddFilterForEvent(key,EVENT_COMBAT_EVENT,REGISTER_FILTER_COMBAT_RESULT,result,REGISTER_FILTER_IS_ERROR,false)
    end
    EVENT_MANAGER:RegisterForUpdate(NAME.."Color",1000,paint)

end
EVENT_MANAGER:RegisterForEvent(NAME,EVENT_PLAYER_ACTIVATED,initialize)
