-- Based on BulDeZir's Alternative Attribute Bars, supplied console 1.5 port (GPLv3).
-- Native smooth transitions; no shield or trauma overlay controls.
local NAME="JHAttributeBars"
local function IsGamepad() return (IsConsoleUI and IsConsoleUI()) or (IsInGamepadPreferredMode and IsInGamepadPreferredMode()) end
local function Initialize()
    local defaults={enabled=true,healthWidth=270,magickaWidth=270,staminaWidth=270,height=32,font=24,textOffsetY=0,gap=5,containerY=-20,healthX=0,healthY=-38.6,magickaX=-144.25,magickaY=0,staminaX=144.25,staminaY=0}
    local sv=ZO_SavedVars:NewAccountWide("JHAttributeBarsSavedVariables",1,nil,defaults)
    local options={}
    options[#options+1]={type="checkbox",name="Enable alternative attributes (reload UI)",getFunc=function() return sv.enabled end,setFunc=function(v) sv.enabled=v end,requiresReload=true,default=true}
    local bars={}
    local container
    local layout
    local refresh
    local function blackFrame(control)
        for _,name in ipairs({"FrameLeft","FrameCenter","FrameRight"}) do
            local frame=control:GetNamedChild(name)
            if frame and frame.SetColor then frame:SetColor(0,0,0,1) end
        end
    end
    -- Original AltAttributes corner anchors. Preserve the native auxiliary dimensions.
    local function attachAuxiliary(b)
        local mag=b.key=="magicka"
        local name=mag and "ZO_PlayerAttributeWerewolf" or b.key=="stamina" and "ZO_PlayerAttributeMountStamina"
        local control=name and _G[name]
        if not control then return end
        blackFrame(control)
        local point,relativePoint=mag and TOPRIGHT or TOPLEFT,mag and BOTTOMRIGHT or BOTTOMLEFT
        -- Original console offset is -25 for height 96; adapt only the offset to our bar height.
        local offset=IsGamepad() and -25*sv.height*1.05/96 or -1
        local valid,p,relative,rp,x,y=control:GetAnchor(0)
        if valid and p==point and relative==b.control and rp==relativePoint and x==0 and math.abs((y or 0)-offset)<0.01 and control:GetNumAnchors()==1 then return end
        control:ClearAnchors()
        control:SetAnchor(point,b.control,relativePoint,0,offset)
    end
    -- Keep native SmoothTransition as animation driver. The gamepad contour uses
    -- fixed-size transparent endcaps and a straight center, all clipped to the
    -- same animated fraction. Frame/background remain the original ESO controls.
    local function contour(b,fill)
        local left=fill==b.left
        local core,cap=left and b.leftCore or b.rightCore,left and b.leftCap or b.rightCap
        if not b.styledMode or not b.nativeWidth then
            core:SetHidden(true);cap:SetHidden(true);fill.jhFraction=nil;return
        end
        local lo,hi=fill:GetMinMax()
        local fraction=hi>lo and math.max(0,math.min(1,(fill:GetValue()-lo)/(hi-lo))) or 0
        local w=b.nativeWidth
        if fill.jhFraction==fraction and fill.jhWidth==w then return end
        fill.jhFraction,fill.jhWidth=fraction,w
        local origin=b.key=="health" and w/2 or left and w-4 or 4
        local tip=left and 4 or w-4
        local span=math.abs(origin-tip)
        local length=span*fraction
        local capLength=math.min(length,12)
        local centerLength=length-capLength
        local function place(part,start,width,u0,u1,from,to)
            if width<=0 then part:SetHidden(true);return end
            part:ClearAnchors();part:SetAnchor(LEFT,b.visual,LEFT,start,0)
            part:SetDimensions(width,64);part:SetTextureCoords(u0,u1,0,1)
            local colors=ZO_POWER_BAR_GRADIENT_COLORS[b.power]
            local r,g,bl,a=colors[1]:UnpackRGBA()
            local R,G,B,A=colors[2]:UnpackRGBA()
            a,A=a or 1,A or 1
            local function color(f) return r+(R-r)*f,g+(G-g)*f,bl+(B-bl)*f,a+(A-a)*f end
            local r0,g0,b0,a0=color(from);local r1,g1,b1,a1=color(to)
            part:SetGradientColors(ORIENTATION_HORIZONTAL,r0,g0,b0,a0,r1,g1,b1,a1)
            part:SetHidden(false)
        end
        -- DDS atlas: first half is a left-pointing cap, second half a straight strip.
        -- The cap is cropped from its base, not stretched into a new triangle.
        local q=centerLength/span
        place(core,left and origin-centerLength or origin,centerLength,0.5,1,left and q or 0,left and 0 or q)
        if left then
            place(cap,origin-length,capLength,0,0.5,fraction,q)
        else
            place(cap,origin+centerLength,capLength,0.5,0,q,fraction)
        end
    end
    layout=function()
        if not container then return end
        container:ClearAnchors()
        container:SetAnchor(TOP,ZO_ActionBar1,TOP,0,sv.containerY)
        for _,b in ipairs(bars) do
            local c=b.control
            local w,h=sv[b.key.."Width"],sv.height
            c:SetDimensions(w,h)
            c:SetScale(1.05)
            -- ESO's atlas and leading edge have fixed native dimensions. Scale the
            -- complete visual child, not individual textures or statusbar heights.
            local visual=b.visual
            local gp=not not IsGamepad()
            local nativeH=gp and 64 or 23
            local ratio=h/nativeH
            visual:SetDimensions(w/ratio,nativeH)
            visual:SetScale(ratio)
            b.nativeWidth=w/ratio
            if b.styledMode~=gp then
                local left,right=visual:GetNamedChild("FrameLeft"),visual:GetNamedChild("FrameRight")
                local bg=visual:GetNamedChild("BgContainer")
                local bl,br=bg:GetNamedChild("BgLeft"),bg:GetNamedChild("BgRight")
                local function style(part,template) ApplyTemplateToControl(part,ZO_GetPlatformTemplate(template)) end
                style(left,"ZO_PlayerAttributeFrameLeft"..(b.key~="stamina" and "Arrow" or ""))
                style(right,"ZO_PlayerAttributeFrameRight"..(b.key~="magicka" and "Arrow" or ""))
                style(bl,"ZO_PlayerAttributeBgLeft"..(b.key~="stamina" and "Arrow" or ""))
                style(br,"ZO_PlayerAttributeBgRight"..(b.key~="magicka" and "Arrow" or ""))
                style(visual:GetNamedChild("FrameCenter"),"ZO_PlayerAttributeFrameCenter")
                style(bg:GetNamedChild("BgCenter"),"ZO_PlayerAttributeBgCenter")
                for _,fill in ipairs(b.fills) do
                    local isLeft=fill==b.left
                    style(fill,"ZO_PlayerAttributeStatusBar")
                    fill:SetBarAlignment(isLeft and BAR_ALIGNMENT_REVERSE or BAR_ALIGNMENT_NORMAL)
                    ZO_StatusBar_SetGradientColor(fill,ZO_POWER_BAR_GRADIENT_COLORS[b.power])
                    fill:SetAlpha(gp and 0 or 1)
                    fill:ClearAnchors()
                    style(fill,"ZO_PlayerAttribute"..(b.key=="health" and "Health" or "").."BarAnchor"..(isLeft and "Left" or "Right"))
                    if b.key=="health" and not isLeft then fill:SetAnchor(LEFT,b.left,RIGHT) end
                end
                b.styledMode=gp
            end
            blackFrame(visual)
            b.text:SetFont("$(GAMEPAD_MEDIUM_FONT)|"..sv.font.."|thick-outline")
            b.text:ClearAnchors()
            b.text:SetAnchor(CENTER,c,CENTER,0,sv.textOffsetY)
            b.text:SetDimensions(w,math.max(h,sv.font+8))
            -- Independent absolute offsets, as in the supplied AltAttributes mover.
            c:ClearAnchors()
            c:SetAnchor(BOTTOM,container,TOP,sv[b.key.."X"],sv[b.key.."Y"])
            attachAuxiliary(b)
            if refresh then refresh(b,true) end
            for _,fill in ipairs(b.fills) do contour(b,fill) end
        end
    end
    for _,v in ipairs({{"healthWidth","Health width",150,600},{"magickaWidth","Magicka width",150,600},{"staminaWidth","Stamina width",150,600},{"height","Bar height",20,100},{"font","Font size",12,40},{"textOffsetY","Text vertical offset",-20,20},{"gap","Default bar gap (reset positions)",0,40}}) do
        local key=v[1]
        options[#options+1]={type="slider",name=v[2],min=v[3],max=v[4],step=1,getFunc=function() return sv[key] end,setFunc=function(n) sv[key]=n;layout() end,default=defaults[key]}
    end
    options[#options+1]={type="header",name="Independent X / Y positions"}
    options[#options+1]={type="slider",name="Container Y",min=-300,max=200,step=1,getFunc=function() return sv.containerY end,setFunc=function(v) sv.containerY=v;layout() end,default=defaults.containerY}
    for _,resource in ipairs({"health","magicka","stamina"}) do
        local key=resource
        options[#options+1]={type="header",name=key:sub(1,1):upper()..key:sub(2)}
        for _,axis in ipairs({"X","Y"}) do
            local field=key..axis
            local limit=axis=="X" and 1000 or 600
            options[#options+1]={type="slider",name=axis.." position",tooltip=axis=="X" and "-1 = Left | +1 = Right" or "-1 = Up | +1 = Down",min=-limit,max=limit,step=1,getFunc=function() return sv[field] end,setFunc=function(v) sv[field]=v;layout() end,default=defaults[field]}
        end
    end
    options[#options+1]={type="button",name="Reset positions to default layout",func=function()
        sv.containerY=defaults.containerY
        sv.healthX,sv.healthY=0,-(sv.height*1.05+sv.gap)
        sv.magickaX,sv.magickaY=-(sv.magickaWidth*1.05/2+sv.gap/2),0
        sv.staminaX,sv.staminaY=sv.staminaWidth*1.05/2+sv.gap/2,0
        layout()
    end}
    local lam=LibAddonMenu2
    if not lam and LibStub then local ok,lib=pcall(LibStub,"LibAddonMenu-2.0");if ok then lam=lib end end
    if lam then
        lam:RegisterAddonPanel(NAME.."Options",{type="panel",name="JH Attribute Bars",displayName="JH Attribute Bars",author="BulDeZir / j.hhh",version="1.0.0",registerForRefresh=true,registerForDefaults=true})
        lam:RegisterOptionControls(NAME.."Options",options)
    elseif d then d("JH Attribute Bars: LibAddonMenu-2.0 not loaded; settings unavailable.") end
    if not sv.enabled then return end
    container=WINDOW_MANAGER:CreateControl(NAME.."Anchor",GuiRoot,CT_CONTROL)
    container:SetDimensions(1,1)
    local function hideNative()
        for _,name in ipairs({"ZO_PlayerAttributeHealth","ZO_PlayerAttributeMagicka","ZO_PlayerAttributeStamina"}) do
            if _G[name] then _G[name]:SetHidden(true) end
        end
        for _,b in ipairs(bars) do attachAuxiliary(b) end
    end
    local function effect(visual)
        if not visual or type(GetUnitAttributeVisualizerEffectInfo)~="function" then return 0 end
        local ok,value=pcall(GetUnitAttributeVisualizerEffectInfo,"player",visual,STAT_MITIGATION,ATTRIBUTE_HEALTH,COMBAT_MECHANIC_FLAGS_HEALTH)
        return ok and math.abs(tonumber(value) or 0) or 0
    end
    refresh=function(b,force)
        local current,maximum,effective=GetUnitPower("player",b.power)
        current=math.max(0,tonumber(current) or 0)
        effective=tonumber(effective) or 0
        maximum=effective>0 and effective or (tonumber(maximum) or 0)
        if maximum<=0 then maximum=1;current=0 end
        local fraction=math.min(1,current/maximum)
        if force or b.lastCurrent~=current or b.lastMaximum~=maximum then
            local count=#b.fills
            for _,fill in ipairs(b.fills) do ZO_StatusBar_SmoothTransition(fill,math.min(current,maximum)/count,maximum/count,force) end
            b.lastCurrent,b.lastMaximum=current,maximum
        end
        for _,fill in ipairs(b.fills) do contour(b,fill) end
        local text=string.format("%.0f",current)
        if b.key=="health" then
            local shield,trauma=effect(ATTRIBUTE_VISUAL_POWER_SHIELDING),effect(ATTRIBUTE_VISUAL_TRAUMA)
            if shield>0 then text=text..string.format(" + %.0f",shield) end
            if trauma>0 then text=text..string.format(" - %.0f",trauma) end
        end
        b.text:SetText(text..string.format(" (%d%%)",math.floor(100*fraction)))
    end
    for i,def in ipairs({{"health",COMBAT_MECHANIC_FLAGS_HEALTH,"Health"},{"magicka",COMBAT_MECHANIC_FLAGS_MAGICKA,"Magicka"},{"stamina",COMBAT_MECHANIC_FLAGS_STAMINA,"Stamina"}}) do
        local name="JHAttributeBars_Attribute"..def[3]
        local root=WINDOW_MANAGER:CreateTopLevelWindow(name.."Root")
        root:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT);root:SetAnchor(BOTTOMRIGHT,GuiRoot,BOTTOMRIGHT);root:SetMouseEnabled(false);root:SetHidden(true)
        local c=CreateControlFromVirtual(name,root,"JHAttributeBars_AttributeFrame")
        local visual=c:GetNamedChild("Visual")
        local b={control=c,visual=visual,key=def[1],power=def[2],left=visual:GetNamedChild("LeftFill"),right=visual:GetNamedChild("RightFill"),text=c:GetNamedChild("Text")}
        b.fills=i==1 and {b.left,b.right} or i==2 and {b.left} or {b.right}
        b.leftCore,b.leftCap=visual:GetNamedChild("LeftCore"),visual:GetNamedChild("LeftCap")
        b.rightCore,b.rightCap=visual:GetNamedChild("RightCore"),visual:GetNamedChild("RightCap")
        for _,fill in ipairs(b.fills) do
            local driver=fill
            driver:SetHandler("OnValueChanged",function() contour(b,driver) end,"JHAttributeBarsContour")
            driver:SetHandler("OnMinMaxValueChanged",function() contour(b,driver) end,"JHAttributeBarsContour")
        end
        b.left:SetHidden(i==3);b.right:SetHidden(i==2)
        b.text:SetColor(1,1,1,1)
        bars[#bars+1]=b
        local handler=ZO_MostRecentPowerUpdateHandler:New(name,function() refresh(b,false) end)
        b.handler=handler
        handler:AddFilterForEvent(REGISTER_FILTER_POWER_TYPE,b.power);handler:AddFilterForEvent(REGISTER_FILTER_UNIT_TAG,"player")
        b.root=root
    end
    layout()
    for _,b in ipairs(bars) do
        local fragment=ZO_SimpleSceneFragment:New(b.root)
        for _,name in ipairs({"HUD_SCENE","HUD_UI_SCENE","SIEGE_BAR_SCENE","SIEGE_BAR_UI_SCENE"}) do
            local scene=_G[name]; if scene then scene:AddFragment(fragment) end
        end
    end
    hideNative()
    local function refreshAll() for _,b in ipairs(bars) do refresh(b,false) end end
    if EVENT_GAMEPAD_PREFERRED_MODE_CHANGED then EVENT_MANAGER:RegisterForEvent("JHAttributeBars_Attributes",EVENT_GAMEPAD_PREFERRED_MODE_CHANGED,layout) end
    if EVENT_PLAYER_ACTIVATED then EVENT_MANAGER:RegisterForEvent("JHAttributeBars_Attributes",EVENT_PLAYER_ACTIVATED,function() refreshAll();hideNative() end) end
    EVENT_MANAGER:RegisterForUpdate("JHAttributeBars_Attributes",200,function() refreshAll();hideNative() end)
end
EVENT_MANAGER:RegisterForEvent(NAME,EVENT_PLAYER_ACTIVATED,function()
    EVENT_MANAGER:UnregisterForEvent(NAME,EVENT_PLAYER_ACTIVATED)
    Initialize()
end)
