-- JH UI: custom compass presentation, native ESO compass data and animations.
-- Only the three decorative frame pieces are replaced. Never hide, reparent
-- or enumerate the native compass pin container, area override or label.
MyUIMover.Register(function()
    local M=MyUIMover
    -- Fixed JH design. Remove legacy style settings from the account store.
    M.Vars.JHUI_CompassStyle=nil
    local HEIGHT=30
    local frame
    local panel
    local decorations
    local originalAlpha
    local lastHeight,lastCombat
    local applying=false
    local skinReady=false
    local inCombat=IsUnitInCombat("player")

    M.GetCompassLayout=function(nativeHeight)
        if not skinReady then return nativeHeight,0 end
        return HEIGHT,(HEIGHT-nativeHeight)/2
    end

    local function desiredWidth()
        local w=GuiRoot:GetWidth()
        if not w or w<=0 then return end
        -- Exactly the same width as the established JH boss bar.
        return math.max(400,math.min(w*0.35,800))*1.25
    end

    local function discover()
        local object=COMPASS_FRAME
        local native=object and object.control
        if not native or not ZO_Compass or not ZO_CompassContainer then return false end
        if frame==native and panel then return true end
        -- Verify all parts before altering anything; unknown layouts stay native.
        local left=native:GetNamedChild("Left")
        local center=native:GetNamedChild("Center")
        local right=native:GetNamedChild("Right")
        if not left or not center or not right then return false end
        local parts={left,center,right}
        for _,c in ipairs(parts) do
            if not c.GetAlpha or not c.SetAlpha or c==ZO_Compass or c==ZO_CompassContainer then return false end
        end
        -- The new frame is our own independent graphic, drawn under ESO pins.
        -- Its parent inherits the original fade/scene/boss visibility for free.
        local custom=WINDOW_MANAGER:CreateControl("JHUI_CustomCompassFrame",native,CT_BACKDROP)
        custom:SetDrawLayer(DL_BACKGROUND)
        custom:SetDrawLevel(0)
        custom:SetMouseEnabled(false)
        custom:SetCenterColor(0,0,0,1)
        custom:SetEdgeTexture(nil,1,1,2)
        custom:SetHidden(true)
        frame,panel,decorations=native,custom,parts
        lastHeight,lastCombat=nil,nil
        originalAlpha={}
        for i,c in ipairs(parts) do originalAlpha[i]=c:GetAlpha() end
        return true
    end

    local function restore()
        skinReady=false
        if panel then panel:SetHidden(true) end
        if decorations and originalAlpha then
            for i,c in ipairs(decorations) do c:SetAlpha(originalAlpha[i]) end
        end
    end

    local function applyImpl()
        local native=COMPASS_FRAME and COMPASS_FRAME.control
        local w=desiredWidth()
        -- Even if the new skin cannot be attached, preserve the old JH width.
        if native and w and math.abs(native:GetWidth()-w)>0.1 then native:SetWidth(w) end
        if not discover() then return end
        local height=frame:GetHeight()
        if height<=0 then return end
        local extra=HEIGHT-height
        if lastHeight~=extra then
            panel:ClearAnchors()
            panel:SetAnchor(TOPLEFT,frame,TOPLEFT,0,-extra/2)
            panel:SetAnchor(BOTTOMRIGHT,frame,BOTTOMRIGHT,0,extra/2)
            lastHeight=extra
        end
        if lastCombat~=inCombat then
            if inCombat then panel:SetEdgeColor(1,0,0,1)
            else panel:SetEdgeColor(0.5,0.5,0.5,1) end
            lastCombat=inCombat
        end
        -- Only after the new visuals are configured, suppress the basegame art.
        -- Keep their geometry available for the native compass anchor system.
        for _,c in ipairs(decorations) do if c:GetAlpha()~=0 then c:SetAlpha(0) end end
        if panel:IsHidden() then panel:SetHidden(false) end
        skinReady=true
    end

    local function apply()
        if applying then return end
        applying=true
        local ok,err=pcall(applyImpl)
        applying=false
        if not ok then
            pcall(restore)
            if not M.CompassError then
                M.CompassError=tostring(err)
                if d then d("JH UI compass: "..M.CompassError) end
            end
        end
    end
    M.ApplyCompassWidth=apply

    -- Native style and screen size changes may restore the default art.
    -- Reapply the custom style after the native code completes, without
    -- changing its scene/visibility policy or installing a new update timer.
    local function install()
        inCombat=IsUnitInCombat("player")
        local object=COMPASS_FRAME
        if object and not object.JHUICustomCompassHooked and type(ZO_PostHook)=="function" then
            for _,method in ipairs({"UpdateWidth","SetBossBarActive","ApplyStyle"}) do
                if type(object[method])=="function" then ZO_PostHook(object,method,apply) end
            end
            object.JHUICustomCompassHooked=true
        end
        apply()
    end
    if EVENT_MANAGER and EVENT_PLAYER_ACTIVATED then
        EVENT_MANAGER:RegisterForEvent("JHUI_CustomCompass",EVENT_PLAYER_ACTIVATED,install)
    end
    if EVENT_MANAGER and EVENT_PLAYER_COMBAT_STATE then
        EVENT_MANAGER:RegisterForEvent("JHUI_CustomCompass_Combat",EVENT_PLAYER_COMBAT_STATE,function(_,state)
            inCombat=state
            apply()
        end)
    end
    install()

end)
