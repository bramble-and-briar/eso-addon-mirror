-- Based on the supplied SynergyImprover 1.2-console (SkullElf / Console adaptation).
-- JH UI: shared account-wide settings and the existing native Mover anchor.
-- Never change synergy availability, keybind behavior or global texture assets.
MyUIMover.Register(function()
    local M=MyUIMover
    if not M.IsGamepad() then return end
    local ns="JHUI_SynergyImprover"
    local anchorName="ZO_SynergyTopLevelContainer"
    local defaults={synergyScale=1,hideText=true,hideIcon=false,hideKey=false}
    local vars=M.Vars
    if type(vars.synergyImprover)~="table" then vars.synergyImprover={} end
    local settings=vars.synergyImprover
    for k,v in pairs(defaults) do
        if type(settings[k])~=type(v) then settings[k]=v end
    end
    settings.synergyScale=math.max(.5,math.min(2,settings.synergyScale))
    local hooked,defaultAnchors,defaultContainer
    local function container()
        return SYNERGY and SYNERGY.container
    end
    local function rememberDefault(c)
        if c==defaultContainer then return end
        local anchors={}
        for i=0,c:GetNumAnchors()-1 do
            local ok,p,relative,rp,x,y,constraints=c:GetAnchor(i)
            if ok then anchors[#anchors+1]={p,relative,rp,x,y,constraints} end
        end
        if #anchors>0 then
            defaultContainer=c
            defaultAnchors=anchors
        end
    end
    local function setHidden(control,value)
        if control and control:IsHidden()~=value then control:SetHidden(value) end
    end
    local function apply()
        local c=container()
        if not c then return end
        rememberDefault(c)
        if M.FrameEditor and M.FrameEditor.active then return end
        -- Only alter the visible native children, not its parent visibility.
        setHidden(SYNERGY.action,settings.hideText)
        setHidden(SYNERGY.icon,settings.hideIcon)
        setHidden(SYNERGY.key,settings.hideKey)
        if c:GetScale()~=settings.synergyScale then c:SetScale(settings.synergyScale) end
        local icon=SYNERGY.icon
        -- ESO's own ZO_Synergy instance exposes its separate frame control.
        local frame=SYNERGY.frame or (icon and icon.GetNamedChild and icon:GetNamedChild("Frame"))
        if frame then
            -- Native synergy-specific Frame texture, never a global texture hook.
            if frame.SetColor then frame:SetColor(0,0,0,1)
            elseif frame.SetEdgeColor then frame:SetEdgeColor(0,0,0,1) end
        end
        -- The central JH Mover is the only position source.
        local a=vars[anchorName]
        if type(a)=="table" and type(a[1])=="number" and type(a[2])=="number"
            and type(a[3])=="number" and type(a[4])=="number" then
            local ok,p,relative,rp,x,y=c:GetAnchor(0)
            if not ok or p~=a[1] or relative~=GuiRoot or rp~=a[2]
                or math.abs((x or 0)-a[3])>.1 or math.abs((y or 0)-a[4])>.1
                or c:GetNumAnchors()~=1 then
                c:ClearAnchors();c:SetAnchor(a[1],GuiRoot,a[2],a[3],a[4])
            end
        end
    end
    local function initialize()
        if SYNERGY and hooked~=SYNERGY and type(SYNERGY.OnSynergyAbilityChanged)=="function" then
            -- The original event calls this method; a post-hook preserves its behavior.
            SecurePostHook(SYNERGY,"OnSynergyAbilityChanged",apply)
            hooked=SYNERGY
        end
        apply()
    end
    local function reset()
        vars[anchorName]=nil
        local c=container()
        if c and c==defaultContainer and defaultAnchors and #defaultAnchors>0 then
            c:ClearAnchors()
            for _,a in ipairs(defaultAnchors) do
                if a[6]~=nil then c:SetAnchor(a[1],a[2],a[3],a[4],a[5],a[6])
                else c:SetAnchor(a[1],a[2],a[3],a[4],a[5]) end
            end
        end
        apply()
    end
    local function restore()
        for k,v in pairs(defaults) do settings[k]=v end
        reset()
    end
    local function checkbox(key,name)
        return {type="checkbox",name=name,getFunc=function()return settings[key] end,
            setFunc=function(v)settings[key]=v;apply()end,default=defaults[key]}
    end
    local options={
        {type="slider",name="Synergy Frame Size",min=.5,max=2,step=.05,
            getFunc=function()return settings.synergyScale end,
            setFunc=function(v)settings.synergyScale=v;apply()end,default=1},
        checkbox("hideText","Hide Synergy Text"),checkbox("hideIcon","Hide Synergy Icon"),
        checkbox("hideKey","Hide Synergy Keybind"),
        {type="button",name="Reset Synergy Position",func=reset},
        {type="button",name="Restore Synergy Defaults",func=restore},
    }
    M.extraOptions[#M.extraOptions+1]={type="submenu",name="Synergy Improver",controls=options}
    if SLASH_COMMANDS then SLASH_COMMANDS["/bsreset"]=reset end
    EVENT_MANAGER:RegisterForEvent(ns,EVENT_PLAYER_ACTIVATED,initialize)
    -- Module may be initialized after the first native activation. No polling.
    initialize()
    if zo_callLater then zo_callLater(initialize,250) end
end)
