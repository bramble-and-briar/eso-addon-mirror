-- JH UI: compass presentation adapted from the supplied EldenRingUI 2.1.1
-- (Geldis1306, Compass.lua + SimpleImage.lua). Only compass-specific art
-- and geometry are used. ESO retains ownership of pins, labels, animations,
-- compass visibility and HUD fragments. The native boss bar is disabled
-- via ESO's normal hidden-reason mechanism while the lightweight LUI boss frame is active.
MyUIMover.Register(function()
    local M = MyUIMover
    local PIN_WIDTH, PIN_HEIGHT, ICON_SCALE = 730, 10, 0.95
    local ART_WIDTH, ART_HEIGHT, MARK_WIDTH, MARK_HEIGHT = 880, 17, 5, 45
    local LINE_Y = 135
    -- Original marker offsets scaled by 1.5, centered on the compass.
    local MARK_OFFSETS = {-307.2, -184.8, -62.4, 62.4, 184.8, 307.2}
    local TARGET_GAP = 15
    local frame, pins, decorations, initial, art, anchor
    local hookedObject, bossDisabledObject, target, targetInitial
    local applying, failed, ready, previewActive = false, false, false, false

    -- The prior boss module owned this anchor; retain the exact saved position.
    -- The original EldenRingUI position is used only when there is no JH position.
    local function validPosition(position)
        return type(position) == "table" and type(position[1]) == "number"
            and type(position[2]) == "number" and type(position[3]) == "number"
            and type(position[4]) == "number"
    end
    if not validPosition(M.Vars.JHUI_CompassAnchor) and validPosition(M.Vars.ZO_CompassFrame) then
        M.Vars.JHUI_CompassAnchor = M.Vars.ZO_CompassFrame
    end
    M.Vars.ZO_CompassFrame = nil
    M.Vars.JHUI_CompassStyle = nil

    local function near(a, b)
        return type(a) == "number" and math.abs(a-b) < .05
    end

    local function ensureAnchor(control, point, relative, relativePoint, x, y)
        local valid, p, r, rp, ax, ay = control:GetAnchor(0)
        if not (valid and p == point and r == relative and rp == relativePoint
            and near(ax or 0, x) and near(ay or 0, y) and control:GetNumAnchors() == 1) then
            control:ClearAnchors()
            control:SetAnchor(point, relative, relativePoint, x, y)
        end
    end

    local function saveGeometry(control)
        local value = {scale=control:GetScale(), w=control:GetWidth(), h=control:GetHeight(), anchors={}}
        for i=0,control:GetNumAnchors()-1 do
            local ok,p,relative,rp,x,y,constraints = control:GetAnchor(i)
            if ok then value.anchors[#value.anchors+1] = {p,relative,rp,x,y,constraints} end
        end
        return value
    end

    local function restoreGeometry(control, geometry)
        if not control or not geometry then return end
        control:ClearAnchors()
        control:SetScale(geometry.scale)
        if #geometry.anchors >= 2 and control.ClearDimensions then control:ClearDimensions()
        else control:SetDimensions(geometry.w, geometry.h) end
        for _,a in ipairs(geometry.anchors) do
            if a[6]~=nil then control:SetAnchor(a[1],a[2],a[3],a[4],a[5],a[6])
            else control:SetAnchor(a[1],a[2],a[3],a[4],a[5]) end
        end
    end

    -- EldenRingUI SimpleImage.lua (AddImg): an independent image control
    -- anchored to the HUD master, with a CT_TEXTURE filling its dimensions.
    -- Use the original unmodified DDS, no tint or desaturation. These are
    -- exactly the agreed JH dimensions, not dimensions inferred from a crop.
    local function addImg(master, file, x, y, w, h)
        local holder = WINDOW_MANAGER:CreateControl(nil, master, CT_CONTROL)
        holder:SetDimensions(w,h)
        holder:SetAnchor(CENTER,master,CENTER,x,y)
        holder:SetDrawLayer(DL_BACKGROUND);holder:SetDrawTier(DT_LOW);holder:SetDrawLevel(0)
        holder:SetMouseEnabled(false)
        local console=M.UseNativeMedia and M.UseNativeMedia()
        local function direct()
            local texture=WINDOW_MANAGER:CreateControl(nil,holder,CT_TEXTURE)
            if M.HudArt.VerifiedFile(texture,file) then
                texture:SetAnchorFill(holder)
                texture:SetColor(1,1,1,1)
                texture:SetDrawLayer(DL_BACKGROUND);texture:SetDrawTier(DT_LOW);texture:SetDrawLevel(0)
                texture:SetMouseEnabled(false)
                if texture.SetBlendMode and TEX_BLEND_MODE_ALPHA then texture:SetBlendMode(TEX_BLEND_MODE_ALPHA) end
                texture:SetHidden(false)
                return texture
            end
            texture:SetHidden(true)
        end
        local texture
        if not console then texture=direct() end
        -- A console DDS may be missing after publication. Draw the same
        -- original full-size source pixels with the known-visible 1.0.125
        -- composite renderer; never prefer an unverified canvas on PS5.
        if not texture then
            local rendered=M.HudArt.Create(holder,file,w,h,DT_LOW,DL_BACKGROUND,0,1,1,1,1,console)
            if rendered then
                texture=rendered.control
                texture:SetAnchorFill(holder)
                texture:SetHidden(false)
            end
        end
        if not texture and console then texture=direct() end
        assert(texture,"original compass texture unavailable")
        return holder
    end

    local function createArt(master)
        -- Like the original SimpleImage master, art is independent of
        -- native pin clipping, scale, visibility and alpha. Keep one master
        -- attached to the existing movable compass anchor.
        local group=WINDOW_MANAGER:CreateControl(nil,master,CT_CONTROL)
        art=group -- allow rollback even if one of the later images fails
        group:SetHidden(true);group:SetMouseEnabled(false)
        group:SetDrawLayer(DL_BACKGROUND);group:SetDrawTier(DT_LOW);group:SetDrawLevel(0)
        group:SetDimensions(ART_WIDTH,MARK_HEIGHT)
        group:SetAnchor(CENTER,master,CENTER,0,0)
        addImg(group,"line",0,0,ART_WIDTH,ART_HEIGHT)
        for _,x in ipairs(MARK_OFFSETS) do
            addImg(group,"mark",x,0,MARK_WIDTH,MARK_HEIGHT)
        end
        return group
    end

    local function hudVisible()
        -- Original EldenRingUI SimpleImage scene policy. Include the same
        -- siege HUD scenes used by the JH unit frames. If the scene accessor
        -- is unavailable, respect the actual compass control visibility.
        if SCENE_MANAGER and type(SCENE_MANAGER.IsShowing)=="function" then
            if SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui") then return true end
            for _,name in ipairs({"HUD_SCENE","HUD_UI_SCENE","SIEGE_BAR_SCENE","SIEGE_BAR_UI_SCENE"}) do
                local scene=_G[name]
                if scene and type(scene.IsShowing)=="function" and scene:IsShowing() then return true end
            end
            -- Console/custom HUD scenes can use different scene names.
            -- If the native compass is effectively visible there, keep
            -- the independent art visible too.
            if frame and frame.IsControlHidden then return not frame:IsControlHidden() end
            return false
        end
        if frame and frame.IsControlHidden then return not frame:IsControlHidden() end
        return not frame or not frame:IsHidden()
    end
    local function syncArtVisibility()
        if not ready or not art then return end
        local show=previewActive or hudVisible()
        if art:IsHidden()==show then art:SetHidden(not show) end
        -- Never suppress native decoration when the independent art is
        -- hidden (e.g. scene transition or a client-specific HUD scene).
        for i,part in ipairs(decorations) do
            local alpha=show and 0 or initial.alpha[i]
            if not near(part:GetAlpha(),alpha) then part:SetAlpha(alpha) end
        end
    end

    local function discover()
        local object = COMPASS_FRAME
        local native = object and object.control
        local nativePins = ZO_Compass
        if not native or not nativePins or not ZO_CompassContainer then return false end
        if frame then
            -- Do not attempt to modify an unrecognized replacement from another addon.
            if frame ~= native or pins ~= nativePins then return false end
            return ready
        end
        local left,center,right = native:GetNamedChild("Left"),native:GetNamedChild("Center"),native:GetNamedChild("Right")
        if not left or not center or not right then return false end
        for _,part in ipairs({left,center,right}) do
            if part == nativePins or part == ZO_CompassContainer or not part.GetAlpha or not part.SetAlpha then return false end
        end
        frame,pins,decorations = native,nativePins,{left,center,right}
        initial = {frame=saveGeometry(frame),pins=saveGeometry(pins),alpha={left:GetAlpha(),center:GetAlpha(),right:GetAlpha()}}
        -- The real compass root retains its native layout/HUD editor geometry.
        -- Only the pin control receives the configured 730 x 10 geometry and 0.95 scale.
        anchor = WINDOW_MANAGER:CreateControl("JHUI_CompassAnchor", GuiRoot, CT_CONTROL)
        anchor:SetDimensions(ART_WIDTH,MARK_HEIGHT)
        anchor:SetMouseEnabled(false)
        local saved = M.Vars.JHUI_CompassAnchor
        if validPosition(saved) then
            anchor:SetAnchor(saved[1],GuiRoot,saved[2],saved[3],saved[4])
        else
            anchor:SetAnchor(CENTER,GuiRoot,TOP,0,LINE_Y)
        end
        -- The original source adds the images to GuiRoot independently.
        -- Our existing mover anchor is the corresponding local master.
        art = createArt(anchor)
        ready = true
        -- The existing shared 250ms layout is also a fallback on gamepad.
        if SCENE_MANAGER and type(SCENE_MANAGER.GetScene)=="function" then
            for _,name in ipairs({"hud","hudui"}) do
                local scene=SCENE_MANAGER:GetScene(name)
                if scene and type(scene.RegisterCallback)=="function" then
                    scene:RegisterCallback("StateChange",syncArtVisibility)
                end
            end
        end
        return true
    end

    local function restore()
        ready=false
        if art then pcall(art.SetHidden,art,true) end
        if initial then
            for i,part in ipairs(decorations) do pcall(part.SetAlpha,part,initial.alpha[i]) end
            pcall(restoreGeometry,pins,initial.pins)
            pcall(restoreGeometry,frame,initial.frame)
        end
        if targetInitial then pcall(restoreGeometry,target,targetInitial) end
    end

    local function disableNativeBossBar()
        local object=COMPASS_FRAME
        -- This is the source addon's intended mechanism too. ESO itself
        -- decides when the compass is visible, including during boss encounters.
        -- Do not overwrite SetBossBarActive, the fragment, or the boss events.
        if object and object~=bossDisabledObject and type(object.SetBossBarHiddenForReason)=="function" then
            object:SetBossBarHiddenForReason("JHUI_NoBossBar",true)
            bossDisabledObject=object
        end
    end

    local function applyImpl()
        if M.LuiFramesActive then disableNativeBossBar() end
        if not discover() then return end
        -- ROOT geometry belongs to ESO. Position
        -- only. Anchoring the child compass explicitly also avoids resizing
        -- the source art when ESO applies its keyboard/gamepad templates.
        local nativeScale=frame:GetScale()
        if type(nativeScale)=="number" and nativeScale>0 and not near(anchor:GetScale(),nativeScale) then
            anchor:SetScale(nativeScale)
        end
        ensureAnchor(frame,CENTER,anchor,CENTER,0,0)
        if not near(pins:GetScale(),ICON_SCALE) then pins:SetScale(ICON_SCALE) end
        local w,h = PIN_WIDTH/ICON_SCALE,PIN_HEIGHT/ICON_SCALE
        -- ESO's initial opposing anchors determine dimensions; clear those
        -- before setting explicit dimensions, even after a platform reset.
        ensureAnchor(pins,CENTER,frame,CENTER,0,1)
        if not near(pins:GetWidth(),w) or not near(pins:GetHeight(),h) then pins:SetDimensions(w,h) end
        syncArtVisibility()

        -- Link vanilla target only if the new independent LUI target could not initialize.
        local nativeTarget=ZO_TargetUnitFramereticleover
        if not nativeTarget and not M.LuiFramesActive then
            local unitFrame=ZO_UnitFrames_GetUnitFrame and ZO_UnitFrames_GetUnitFrame("reticleover")
            if not unitFrame and UNIT_FRAMES and UNIT_FRAMES.GetFrame then unitFrame=UNIT_FRAMES:GetFrame("reticleover") end
            nativeTarget=unitFrame and unitFrame.frame
        end
        if nativeTarget and not M.LuiFramesActive then
            if target~=nativeTarget then target=nativeTarget;targetInitial=saveGeometry(target) end
            ensureAnchor(target,TOP,anchor,BOTTOM,0,TARGET_GAP)
        end
    end

    local function apply()
        if applying or failed then return end
        applying = true
        local ok,err = pcall(applyImpl)
        applying = false
        if not ok then
            failed=true
            restore()
            if M.DefaultFrames then M.DefaultFrames.JHUI_CompassAnchor=nil end
            if d then d("JH UI compass: native fallback ("..tostring(err)..")") end
        end
        if ready and COMPASS_FRAME and hookedObject~=COMPASS_FRAME and type(ZO_PostHook)=="function" then
            hookedObject=COMPASS_FRAME
            -- Restore layout immediately after native platform style.
            -- Independent compass art follows the original HUD scene policy.
            if type(hookedObject.ApplyStyle)=="function" then ZO_PostHook(hookedObject,"ApplyStyle",apply) end
        end
    end
    M.ApplyCompassLayout=apply

    -- Reuse the same master in the move editor instead of allocating a
    -- second set of images. It always follows the saved compass anchor.
    M.SetCompassPreview=function(show)
        previewActive=not not show
        if show then apply() end
        syncArtVisibility()
    end
    apply()
end)
