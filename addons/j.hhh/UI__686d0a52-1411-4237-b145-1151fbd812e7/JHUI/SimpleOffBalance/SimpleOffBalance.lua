-- Simple Off Balance Tracker 1.5.1, original author Shienar.
-- JH UI console integration: private settings/controls, LAM and shared mover.
-- Source: https://github.com/bramble-and-briar/eso-addon-mirror-shard-06/tree/main/addons/Shienar/Simple-Off-Balance-Tracker__a2157cd5-8974-464f-b688-df9b184b6350
MyUIMover.Register(function()
    local M = MyUIMover
    local name = "JHUI_SimpleOffBalance"
    local frame = JHUI_SimpleOBIndicator
    local label = JHUI_SimpleOBIndicatorLabel
    local defaults = {
        isHidden = false, inCombatOnly = true,
        colorR=0, colorG=1, colorB=0, colorA=1,
        colorR_Cooldown=1, colorG_Cooldown=1, colorB_Cooldown=0, colorA_Cooldown=1,
        colorR_Inactive=1, colorG_Inactive=0, colorB_Inactive=0, colorA_Inactive=1,
        fontStyle="GAMEPAD_MEDIUM_FONT", fontWeight="soft-shadow-thick", selectedText_font=34,
        offset_x=0, offset_y=0,
    }
    local sv = ZO_SavedVars:NewAccountWide("JHUISimpleOBVars", 1, nil, defaults, GetWorldName())
    local ob = {}
    M.SimpleOffBalance = ob
    local em = EVENT_MANAGER
    -- Exact unique active IDs from the upstream 1.5.1 list.
    local activeIDs = {
        [39077]=true,[45902]=true,[2727]=true,[120014]=true,[23808]=true,[20806]=true,
        [34117]=true,[25256]=true,[34733]=true,[34737]=true,[130129]=true,[130139]=true,
        [130145]=true,[125750]=true,[131562]=true,[62968]=true,[62988]=true,[137257]=true,
        [45834]=true,[137312]=true,
    }
    local immunityID = 134599
    local fontChoices = {"GAMEPAD_MEDIUM_FONT","GAMEPAD_LIGHT_FONT","GAMEPAD_BOLD_FONT","MEDIUM_FONT","BOLD_FONT"}
    local weightChoices = {"soft-shadow-thick","soft-shadow-thin","thick-outline"}
    local function validChoice(value, choices, fallback)
        for _, choice in ipairs(choices) do if value==choice then return value end end
        return fallback
    end
    local function clamp(v, lo, hi)
        return math.max(lo,math.min(hi,tonumber(v) or lo))
    end
    local function applyPosition()
        sv.offset_x=clamp(sv.offset_x,0,math.max(0,GuiRoot:GetWidth()-frame:GetWidth()))
        sv.offset_y=clamp(sv.offset_y,0,math.max(0,GuiRoot:GetHeight()-frame:GetHeight()))
        frame:ClearAnchors()
        frame:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,sv.offset_x,sv.offset_y)
    end
    local function applyFont()
        sv.selectedText_font=math.floor(clamp(sv.selectedText_font,18,61)+.5)
        sv.fontStyle=validChoice(sv.fontStyle,fontChoices,defaults.fontStyle)
        sv.fontWeight=validChoice(sv.fontWeight,weightChoices,defaults.fontWeight)
        local size=sv.selectedText_font
        label:SetFont(string.format("$(%s)|%d|%s",sv.fontStyle,size,sv.fontWeight))
        -- Give every permitted font size room for the original decimal timer.
        frame:SetDimensions(math.max(50,math.ceil(size*2)),math.max(25,math.ceil(size*1.35)))
        label:SetAnchorFill(frame)
        applyPosition()
    end
    local lastText,lastSuffix
    local function display(value,suffix,force)
        local text=tostring(value)
        if force or lastText~=text then label:SetText(text);lastText=text end
        if force or lastSuffix~=suffix then
            label:SetColor(sv["colorR"..suffix],sv["colorG"..suffix],sv["colorB"..suffix])
            label:SetAlpha(sv["colorA"..suffix])
            lastSuffix=suffix
        end
    end
    local function update()
        if DoesUnitExist("reticleover") and IsUnitAttackable("reticleover") then
            local now=GetGameTimeMilliseconds()/1000
            for i=1,GetNumBuffs("reticleover") do
                local _,_,endTime,_,_,_,_,_,_,_,id=GetUnitBuffInfo("reticleover",i)
                local suffix=activeIDs[id] and "" or id==immunityID and "_Cooldown" or nil
                if suffix and type(endTime)=="number" and endTime>now then
                    -- Preserve upstream precision and its first-match ordering.
                    local remaining=math.floor((endTime-now)*10)/10
                    if remaining>2 then remaining=zo_round(remaining) end
                    display(remaining,suffix)
                    return
                end
            end
        end
        -- Clear previous target data on loss, including non-attackable targets.
        display("0","_Inactive")
    end
    local editorPreview,menuPreview,running=false,false,false
    local hudVisible=false
    local inCombat=IsUnitInCombat("player")
    local function shown()
        return hudVisible and not sv.isHidden and (not sv.inCombatOnly or inCombat)
    end
    local function setPolling(enabled)
        if running==enabled then return end
        running=enabled
        if enabled then
            em:RegisterForUpdate(name,100,update)
        else
            em:UnregisterForUpdate(name)
        end
    end
    local function visibility()
        if editorPreview or menuPreview then
            setPolling(false)
            frame:SetHidden(false)
        elseif shown() then
            frame:SetHidden(false)
            update()
            setPolling(true)
        else
            setPolling(false)
            frame:SetHidden(true)
        end
    end
    local function currentHUD()
        if HUD_FRAGMENT and HUD_FRAGMENT.GetState then
            local state=HUD_FRAGMENT:GetState()
            return state==SCENE_FRAGMENT_SHOWN or state==SCENE_FRAGMENT_SHOWING
        end
        local hud=SCENE_MANAGER:GetScene("hud")
        local hudui=SCENE_MANAGER:GetScene("hudui")
        return (hud and hud:IsShowing()) or (hudui and hudui:IsShowing()) or false
    end
    local function cancelMenuPreview()
        em:UnregisterForUpdate(name.."_Preview")
        menuPreview=false
    end
    local function preview(suffix)
        if sv.isHidden then cancelMenuPreview();visibility();return end
        menuPreview=true
        display(suffix=="_Inactive" and "0" or "4.5",suffix or "",true)
        visibility()
        em:UnregisterForUpdate(name.."_Preview")
        em:RegisterForUpdate(name.."_Preview",5000,function()
            cancelMenuPreview()
            visibility()
        end)
    end
    function ob.GetControl() return frame end
    function ob.SetPreview(value)
        cancelMenuPreview()
        editorPreview=value==true
        if editorPreview then display("4.5","",true) end
        visibility()
    end
    function ob.SaveLoc()
        local x,y=frame:GetLeft(),frame:GetTop()
        local gx,gy=GuiRoot:GetLeft(),GuiRoot:GetTop()
        if x and y and gx and gy then
            sv.offset_x,sv.offset_y=x-gx,y-gy
            applyPosition()
        end
    end
    local function colorOption(title,suffix)
        local r,g,b,a="colorR"..suffix,"colorG"..suffix,"colorB"..suffix,"colorA"..suffix
        return {type="colorpicker",name=title,
            getFunc=function() return sv[r],sv[g],sv[b],sv[a] end,
            setFunc=function(nr,ng,nb,na)
                sv[r],sv[g],sv[b],sv[a]=nr,ng,nb,na
                lastSuffix=nil
                preview(suffix)
            end,
            default=function() return defaults[r],defaults[g],defaults[b],defaults[a] end,
        }
    end
    local options={
        {type="checkbox",name="Hide Tracker",tooltip="Disable the off balance indicator.",
            getFunc=function() return sv.isHidden end,setFunc=function(v) sv.isHidden=v;cancelMenuPreview();visibility() end,default=false},
        {type="checkbox",name="Only In Combat",getFunc=function() return sv.inCombatOnly end,
            setFunc=function(v) sv.inCombatOnly=v;preview("") end,default=true},
        {type="header",name="Colors"},
        colorOption("Active Color",""),colorOption("Cooldown Color","_Cooldown"),colorOption("Inactive Color","_Inactive"),
        {type="header",name="Font"},
        {type="slider",name="Font Size",min=18,max=61,step=1,default=34,
            getFunc=function() return sv.selectedText_font end,setFunc=function(v) sv.selectedText_font=v;applyFont();preview("") end},
        {type="dropdown",name="Font Style",choices=fontChoices,default=defaults.fontStyle,
            getFunc=function() return sv.fontStyle end,setFunc=function(v) sv.fontStyle=v;applyFont();preview("") end},
        {type="dropdown",name="Font Weight",choices=weightChoices,default=defaults.fontWeight,
            getFunc=function() return sv.fontWeight end,setFunc=function(v) sv.fontWeight=v;applyFont();preview("") end},
        {type="header",name="Position"},
        {type="slider",name="X Offset",min=0,max=math.floor(GuiRoot:GetWidth()),step=1,default=0,
            getFunc=function() return sv.offset_x end,setFunc=function(v) sv.offset_x=v;applyPosition();preview("") end},
        {type="slider",name="Y Offset",min=0,max=math.floor(GuiRoot:GetHeight()),step=1,default=0,
            getFunc=function() return sv.offset_y end,setFunc=function(v) sv.offset_y=v;applyPosition();preview("") end},
        {type="button",name="Move Tracker",func=function() if M.StartMoveFramesFromChat then M.StartMoveFramesFromChat() end end},
        {type="button",name="Reset Defaults",func=function()
            for k,v in pairs(defaults) do sv[k]=v end
            lastSuffix=nil
            applyFont()
            preview("")
        end},
    }
    M.extraOptions[#M.extraOptions+1]={type="submenu",name="Simple Off Balance Tracker",controls=options}
    applyFont()
    display("0","_Inactive",true)
    hudVisible=currentHUD()
    if HUD_FRAGMENT and HUD_FRAGMENT.RegisterCallback then
        HUD_FRAGMENT:RegisterCallback("StateChange",function(_,state)
            if state==SCENE_FRAGMENT_SHOWN or state==SCENE_FRAGMENT_SHOWING then
                hudVisible=true
                visibility()
            elseif state==SCENE_FRAGMENT_HIDDEN or state==SCENE_FRAGMENT_HIDING then
                hudVisible=false
                visibility()
            end
        end)
    end
    em:RegisterForEvent(name,EVENT_PLAYER_COMBAT_STATE,function(_,state) inCombat=state;visibility() end)
    em:RegisterForEvent(name,EVENT_RETICLE_TARGET_CHANGED,function() if running then update() end end)
    em:RegisterForEvent(name,EVENT_PLAYER_ACTIVATED,function()
        inCombat=IsUnitInCombat("player")
        hudVisible=currentHUD()
        visibility()
    end)
    visibility()
end)
