-- Based on BulDeZir's Alternative Attribute Bars, supplied console 1.5 port (GPLv3).
-- Native smooth transitions; health-only mitigation uses the same contour atlas.
MyUIMover.Register(function()
    local M=MyUIMover
    local defaults={enabled=true,healthWidth=270,magickaWidth=270,staminaWidth=270,height=32,font=24,textOffsetY=0,gap=5}
    local sv=ZO_SavedVars:NewAccountWide("JHUIAttributeVars",1,nil,defaults)
    local options={}
    M.extraOptions[#M.extraOptions+1]={type="submenu",name="Alternative Attribute Bars",controls=options}
    options[#options+1]={type="checkbox",name="Enable alternative attributes (reload UI)",getFunc=function() return sv.enabled end,setFunc=function(v) sv.enabled=v end,requiresReload=true,default=true}
    local bars={}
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
        local offset=M.IsGamepad() and -25*sv.height*1.05/96 or -1
        local valid,p,relative,rp,x,y=control:GetAnchor(0)
        if valid and p==point and relative==b.control and rp==relativePoint and x==0 and math.abs((y or 0)-offset)<0.01 and control:GetNumAnchors()==1 then return end
        control:ClearAnchors()
        control:SetAnchor(point,b.control,relativePoint,0,offset)
    end
    local function fillFraction(fill)
        local lo,hi=fill:GetMinMax()
        return hi>lo and math.max(0,math.min(1,(fill:GetValue()-lo)/(hi-lo))) or 0
    end
    -- One animated mitigation driver, shared by both halves of the health bar.
    -- Shield: fixed centre, growing outward on both sides over actual HP fill.
    -- Trauma: unchanged extension into missing health, behind the HP fill.
    local function mitigationContour(b)
        if not b.effectDriver or not b.nativeWidth then return end
        local w=b.nativeWidth
        local amount=b.effectMode and fillFraction(b.effectDriver) or 0
        local gp=b.styledMode
        local height=gp and 64 or 23
        local shield=b.effectMode=="shield"
        for i,fill in ipairs(b.fills) do
            local core,cap=b.effectParts[i][1],b.effectParts[i][2]
            local hp=fillFraction(fill)
            local startFraction=shield and 0 or hp
            local finish=shield and amount or math.min(1,hp+amount)
            local cached=b.effectParts[i]
            if cached.start~=startFraction or cached.finish~=finish or cached.width~=w or cached.gp~=gp or cached.mode~=b.effectMode then
                cached.start,cached.finish,cached.width,cached.gp,cached.mode=startFraction,finish,w,gp,b.effectMode
                if finish<=startFraction or not b.effectMode then
                    core:SetHidden(true);cap:SetHidden(true)
                else
                    local left=fill==b.left
                    local origin=w/2
                    local span=math.max(0,origin-4)
                    local start=startFraction*span
                    local ending=finish*span
                    local capLength=gp and math.min(ending,12) or 0
                    -- Shield never extends past the frame or covers unrequested width.
                    -- Trauma retains the previous endcap overlap.
                    local inner=shield and start or gp and math.max(0,start-math.min(start,12)) or start
                    local mid=ending-capLength
                    local function place(part,a,z,u0,u1)
                        if z<=a then part:SetHidden(true);return end
                        part:ClearAnchors()
                        part:SetAnchor(LEFT,b.visual,LEFT,left and origin-z or origin+a,0)
                        part:SetDimensions(z-a,height)
                        part:SetTextureCoords(u0,u1,0,1)
                        part:SetHidden(false)
                    end
                    place(core,inner,mid,0.5,1)
                    if gp and capLength>0 then
                        -- Match the moving outer tip of the existing HP contour.
                        if left then place(cap,mid,ending,0,.5)
                        else place(cap,mid,ending,.5,0) end
                    else cap:SetHidden(true) end
                end
            end
        end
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
        local fraction=fillFraction(fill)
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
    local function layout()
        for _,b in ipairs(bars) do
            local c=b.control
            local w,h=sv[b.key.."Width"],sv.height
            c:SetDimensions(w,h)
            c:SetScale(1.05)
            -- ESO's atlas and leading edge have fixed native dimensions. Scale the
            -- complete visual child, not individual textures or statusbar heights.
            local visual=b.visual
            local gp=not not M.IsGamepad()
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
            if b.key=="health" then
                -- Leave a dedicated overlay level between the HP fill and its black frame.
                for _,name in ipairs({"FrameLeft","FrameCenter","FrameRight"}) do
                    local frame=visual:GetNamedChild(name)
                    if frame then frame:SetDrawLevel(4) end
                end
            end
            b.text:SetFont("$(GAMEPAD_MEDIUM_FONT)|"..sv.font.."|thick-outline")
            b.text:ClearAnchors()
            b.text:SetAnchor(CENTER,c,CENTER,0,sv.textOffsetY)
            b.text:SetDimensions(w,math.max(h,sv.font+8))
            if not M.Vars[c:GetName()] then
                c:ClearAnchors()
                local x=b.key=="magicka" and -(sv.magickaWidth*1.05/2+sv.gap/2) or b.key=="stamina" and (sv.staminaWidth*1.05/2+sv.gap/2) or 0
                local y=-20-(b.key=="health" and (h*1.05+sv.gap) or 0)
                c:SetAnchor(BOTTOM,ZO_ActionBar1,TOP,x,y)
            end
            attachAuxiliary(b)
            if refresh then refresh(b,true) end
            for _,fill in ipairs(b.fills) do contour(b,fill) end
            mitigationContour(b)
        end
    end
    for _,v in ipairs({{"healthWidth","Health width",150,600},{"magickaWidth","Magicka width",150,600},{"staminaWidth","Stamina width",150,600},{"height","Bar height",20,100},{"font","Font size",12,40},{"textOffsetY","Text vertical offset",-20,20},{"gap","Default bar gap",0,40}}) do
        local key=v[1]
        options[#options+1]={type="slider",name=v[2],min=v[3],max=v[4],step=1,getFunc=function() return sv[key] end,setFunc=function(n) sv[key]=n;layout() end,default=defaults[key]}
    end
    M.Vars.MyUI_AlternativeActive=false
    if not sv.enabled then return end
    local function hideNative()
        for _,name in ipairs({"ZO_PlayerAttributeHealth","ZO_PlayerAttributeMagicka","ZO_PlayerAttributeStamina"}) do
            local control=_G[name]; if control and not control:IsHidden() then control:SetHidden(true) end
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
        local mitigation=0
        if b.key=="health" and current>0 then
            local shield,trauma=effect(ATTRIBUTE_VISUAL_POWER_SHIELDING),effect(ATTRIBUTE_VISUAL_TRAUMA)
            mitigation=trauma>0 and -trauma or shield
        end
        -- Shield is an independent max-health overlay; never rescale the actual HP fill.
        -- Clamp only its visual amount, not the exact numeric shield value.
        local capacity=maximum
        local amount=mitigation>0 and math.min(mitigation,maximum) or math.min(-mitigation,math.max(0,maximum-current))
        local mode=mitigation>0 and "shield" or mitigation<0 and "trauma" or nil
        if b.effectDriver and mode~=b.effectMode then
            b.effectMode=mode
            b.effectDriver:SetValue(0)
            for _,parts in ipairs(b.effectParts) do
                for _,part in ipairs(parts) do
                    if mode=="shield" then
                        part:SetDrawLevel(3);part:SetColor(.8,.8,.8,.22)
                    else
                        part:SetDrawLevel(1);part:SetColor(.55,.22,.85,.22)
                    end
                    part:SetHidden(true)
                end
                parts.mode=nil;parts.width=nil
            end
            b.lastEffect=nil
        end
        if force or b.lastCurrent~=current or b.lastMaximum~=capacity then
            local count=#b.fills
            for _,fill in ipairs(b.fills) do ZO_StatusBar_SmoothTransition(fill,math.min(current,maximum)/count,capacity/count,force) end
            b.lastCurrent,b.lastMaximum=current,capacity
        end
        if b.effectDriver then
            local target=amount/capacity
            if force or b.lastEffect~=target then
                ZO_StatusBar_SmoothTransition(b.effectDriver,target*10000,10000,force or not mode)
                b.lastEffect=target
            end
            mitigationContour(b)
        end
        for _,fill in ipairs(b.fills) do contour(b,fill) end
        if force or b.lastLabelCurrent~=current or b.lastLabelMaximum~=maximum or b.lastLabelMitigation~=mitigation then
            b.lastLabelCurrent,b.lastLabelMaximum,b.lastLabelMitigation=current,maximum,mitigation
            local text=string.format("%.0f",current)
            if mitigation<0 then text=text..string.format(" - %.0f",-mitigation)
            elseif mitigation>0 then text=text..string.format(" + %.0f",mitigation) end
            b.text:SetText(text..string.format(" (%d%%)",math.floor(100*fraction)))
        end
    end
    for i,def in ipairs({{"health",COMBAT_MECHANIC_FLAGS_HEALTH,"Health"},{"magicka",COMBAT_MECHANIC_FLAGS_MAGICKA,"Magicka"},{"stamina",COMBAT_MECHANIC_FLAGS_STAMINA,"Stamina"}}) do
        local name="JHUI_Attribute"..def[3]
        local root=WINDOW_MANAGER:CreateTopLevelWindow(name.."Root")
        root:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT);root:SetAnchor(BOTTOMRIGHT,GuiRoot,BOTTOMRIGHT);root:SetMouseEnabled(false);root:SetHidden(true)
        local c=CreateControlFromVirtual(name,root,"JHUI_AttributeFrame")
        local visual=c:GetNamedChild("Visual")
        local b={control=c,visual=visual,key=def[1],power=def[2],left=visual:GetNamedChild("LeftFill"),right=visual:GetNamedChild("RightFill"),text=c:GetNamedChild("Text")}
        b.fills=i==1 and {b.left,b.right} or i==2 and {b.left} or {b.right}
        b.leftCore,b.leftCap=visual:GetNamedChild("LeftCore"),visual:GetNamedChild("LeftCap")
        b.rightCore,b.rightCap=visual:GetNamedChild("RightCore"),visual:GetNamedChild("RightCap")
        if i==1 then
            b.effectDriver=WINDOW_MANAGER:CreateControl(nil,visual,CT_STATUSBAR)
            b.effectDriver:SetDimensions(1,1);b.effectDriver:SetAnchor(CENTER,visual,CENTER)
            b.effectDriver:SetAlpha(0);b.effectDriver:SetMinMax(0,10000);b.effectDriver:SetValue(0)
            b.effectParts={}
            for side=1,2 do
                local parts={}
                for part=1,2 do
                    parts[part]=CreateControlFromVirtual(name.."Mitigation"..side..part,visual,"JHUI_AttributeMitigationTexture")
                end
                b.effectParts[side]=parts
            end
            b.effectDriver:SetHandler("OnValueChanged",function() mitigationContour(b) end,"JHUIMitigation")
        end
        for _,fill in ipairs(b.fills) do
            local driver=fill
            driver:SetHandler("OnValueChanged",function() contour(b,driver);if b.effectDriver then mitigationContour(b) end end,"JHUIContour")
            driver:SetHandler("OnMinMaxValueChanged",function() contour(b,driver);if b.effectDriver then mitigationContour(b) end end,"JHUIContour")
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
    M.Vars.MyUI_AlternativeActive=true
    for i,b in ipairs(bars) do M.DefaultFrames[b.control:GetName()]="Player "..({"Health","Magicka","Stamina"})[i] end
    M.HideNativeAttributes=hideNative
    hideNative()
    local function refreshAll() for _,b in ipairs(bars) do refresh(b,false) end end
    if EVENT_GAMEPAD_PREFERRED_MODE_CHANGED then EVENT_MANAGER:RegisterForEvent("JHUI_Attributes",EVENT_GAMEPAD_PREFERRED_MODE_CHANGED,layout) end
    if EVENT_PLAYER_ACTIVATED then EVENT_MANAGER:RegisterForEvent("JHUI_Attributes",EVENT_PLAYER_ACTIVATED,function() refreshAll();hideNative() end) end
    EVENT_MANAGER:RegisterForUpdate("JHUI_Attributes",200,refreshAll)
end)
