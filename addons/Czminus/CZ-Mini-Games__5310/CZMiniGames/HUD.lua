-- Optional PC HUD launcher and cursor ownership. Never touch match state except
-- minimizing the existing window if the user explicitly leaves ESO cursor mode.
local C=CZMiniGames
local H={}
C.HUD=H
local SIZE=54
local CREST=46
local FX=62
local SWEEP_FRAMES=64
local SWEEP_RATE=40 -- one 1.6-second orbit; pulse opacity updates every rendered frame
local function clamp(v,lo,hi) return math.max(lo,math.min(hi,v)) end
local function keyboard()
    return not IsInGamepadPreferredMode()
end
local function activated()
    return IsPlayerActivated() and IsGameCameraActive()
end
local function hudScene()
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end
local function chatOpen()
    local chat=ZO_GetChatSystem and ZO_GetChatSystem()
    return chat and chat.IsTextEntryOpen and chat:IsTextEntryOpen()
end
local function safe()
    return keyboard() and activated() and hudScene() and
        (not DoesGameHaveFocus or DoesGameHaveFocus()) and
        not chatOpen() and not (ZO_Dialogs_IsShowingDialog and ZO_Dialogs_IsShowingDialog())
end
local function cursor()
    return IsGameCameraUIModeActive()
end
local function nativeCursor(value)
    SCENE_MANAGER:SetInUIMode(value)
    if value then SCENE_MANAGER:ShowBaseScene() end
end
local function nativeBusy()
    local sm=SCENE_MANAGER
    if not sm then return false end
    return (sm.IsLockedInUIMode and sm:IsLockedInUIMode()) or
        (type(sm.numTopLevelShown)=="number" and sm.numTopLevelShown>0) or
        (type(sm.numRemoteTopLevelShown)=="number" and sm.numRemoteTopLevelShown>0)
end
local function dimensions()
    return math.max(0,GuiRoot:GetWidth()-SIZE),math.max(0,GuiRoot:GetHeight()-SIZE)
end
local function normalized(sv,key,default)
    local n=sv[key]
    if type(n)~="number" or n~=n then return default end
    return clamp(n,0,1)
end
local function anchor(x,y)
    local w,h=dimensions()
    H.x,H.y=clamp(x,0,w),clamp(y,0,h)
    H.button:ClearAnchors()
    H.button:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,H.x,H.y)
end
local function place(o)
    local w,h=dimensions()
    anchor(w*normalized(o.sv,"hudX",.88),h*normalized(o.sv,"hudY",.35))
    H.w,H.h=w,h
end
local function save(o)
    local w,h=dimensions()
    o.sv.hudX=w>0 and clamp(H.x/w,0,1) or 0
    o.sv.hudY=h>0 and clamp(H.y/h,0,1) or 0
end
-- The launcher is independent of the gameplay HUD scene. The actual game
-- window still obeys its existing HUD-only rule and native cursor ownership.
local function launcherInput()
    return H.visible and IsPlayerActivated() and keyboard() and DoesGameHaveFocus() and
        not ZO_Dialogs_IsShowingDialog() and (not hudScene() or cursor())
end
local function stopHover()
    H.hover=false
    H.hoverStart=nil
    H.sweepFrame=nil
    H.glow:SetHidden(true)
    H.sweep:SetHidden(true)
    if not H.drag then H.button:SetHandler("OnUpdate",nil) end
end
local function hoverFrame()
    if not H.hover or H.drag or not launcherInput() then stopHover();return end
    local t=math.max(0,GetFrameTimeSeconds()-H.hoverStart)
    local pulse=.72+.24*math.sin(t*math.pi*2/1.25)
    H.glow:SetAlpha(pulse)
    H.sweep:SetAlpha(.85+.15*math.sin(t*math.pi*2/1.6))
    local frame=math.floor(t*SWEEP_RATE)%SWEEP_FRAMES
    if frame~=H.sweepFrame then
        H.sweepFrame=frame
        local x,y=frame%8,math.floor(frame/8)
        local u,v=.5/1024,.5/1024
        H.sweep:SetTextureCoords(x/8+u,(x+1)/8-u,y/8+v,(y+1)/8-v)
    end
end
local function startHover()
    if H.drag or H.hover or not launcherInput() then return end
    H.hover=true
    H.hoverStart=GetFrameTimeSeconds()
    H.glow:SetHidden(false)
    H.sweep:SetHidden(false)
    hoverFrame()
    H.button:SetHandler("OnUpdate",hoverFrame)
end
local function insideCrest(x,y)
    -- Retain the old square drag bounds, but require the actual hex to start
    -- a click/drag so the invisible corners cannot open the addon.
    local dx,dy=math.abs(x-H.x-SIZE/2),math.abs(y-H.y-SIZE/2)
    local half=CREST/2
    return dx<=half*.87 and dy<=half and dy<=half-dx*.57735
end
local function move()
    local d=H.drag
    if not d or not GetUIMousePosition then return end
    local x,y=GetUIMousePosition()
    if type(x)~="number" or type(y)~="number" then return end
    local dx,dy=x-d.x,y-d.y
    if d.moved or dx*dx+dy*dy>=36 then
        d.moved=true
        anchor(d.left+dx,d.top+dy)
    end
end
local function finish(o,allowClick)
    if not H.drag then return end
    move()
    local d=H.drag
    H.drag=nil
    H.button:SetHandler("OnUpdate",nil)
    if d.moved then
        save(o)
        local x,y=GetUIMousePosition()
        if insideCrest(x,y) then startHover() end
    elseif allowClick and launcherInput() then
        local x,y=GetUIMousePosition()
        if insideCrest(x,y) then
            -- Only an explicit click may dismiss an ordinary native menu to
            -- reveal the existing HUD game panel. Never force a locked UI.
            if not hudScene() then
                if SCENE_MANAGER:IsLockedInUIMode() then startHover();return end
                SCENE_MANAGER:ShowBaseScene()
            end
            stopHover()
            if o.open and not o.mini then
                H.focus(o);o.dirty=true
            else o:show(true) end
            C.UI.refresh()
        end
    end
end
function H.reset(o)
    o.sv.hudX,o.sv.hudY=nil,nil
    if H.button then place(o) end
end
function H.init(o)
    H.room=o
    H.held,H.pendingRelease,H.lastFull,H.lastEligible,H.lastCursor=false,false,false,false,false
    H.drag,H.hover=nil,false
    H.visible=false
    local b=WINDOW_MANAGER:CreateTopLevelWindow("CZMiniGamesHUDShortcut")
    H.button=b
    b:SetHidden(true)
    b:SetDimensions(SIZE,SIZE)
    b:SetClampedToScreen(true)
    b:SetMouseEnabled(true)
    b:SetDrawTier(DT_HIGH)
    b:SetDrawLayer(DL_OVERLAY)
    local function texture(x,y,w,h,name,r,g,blue,a,level)
        local t=WINDOW_MANAGER:CreateControl(nil,b,CT_TEXTURE)
        t:SetMouseEnabled(false)
        t:SetDrawTier(DT_HIGH)
        t:SetDrawLayer(DL_OVERLAY)
        t:SetAnchor(TOPLEFT,b,TOPLEFT,x,y)
        t:SetDimensions(w,h)
        t:SetDrawLevel(level)
        t:SetTexture("CZMiniGames/art/"..name..".dds")
        t:SetColor(r,g,blue,a)
        return t
    end
    -- Original transparent hex crest only. Both glow sprites have alpha
    -- outside the hex and are mouse-transparent, not square backdrops.
    local offset=(SIZE-FX)/2
    H.glow=texture(offset,offset,FX,FX,"hud_crest_glow",1,1,1,1,0)
    texture((SIZE-CREST)/2,(SIZE-CREST)/2,CREST,CREST,"crest",1,1,1,1,1)
    H.sweep=texture(offset,offset,FX,FX,"hud_crest_sweep",1,1,1,1,2)
    H.glow:SetHidden(true)
    H.sweep:SetHidden(true)
    b:SetHandler("OnMouseEnter",startHover)
    b:SetHandler("OnMouseExit",stopHover)
    b:SetHandler("OnMouseDown",function(_,button)
        if button~=MOUSE_BUTTON_INDEX_LEFT or not launcherInput() then return end
        local x,y=GetUIMousePosition()
        if type(x)~="number" or type(y)~="number" or not insideCrest(x,y) then return end
        stopHover()
        H.drag={x=x,y=y,left=H.x,top=H.y,moved=false}
        b:SetHandler("OnUpdate",move)
    end)
    b:SetHandler("OnMouseUp",function(_,button,inside)
        if button==MOUSE_BUTTON_INDEX_LEFT then finish(o,inside~=false) end
    end)
    EVENT_MANAGER:RegisterForEvent("CZMiniGamesHUDDrag",EVENT_GLOBAL_MOUSE_UP,function(_,button)
        if button==MOUSE_BUTTON_INDEX_LEFT then finish(o,true) end
    end)
    -- A private invisible token lets ESO count its own cursor consumers correctly.
    -- Do not register the actual game window: native ESC/period must never resign a match.
    local sm=SCENE_MANAGER
    if sm and sm.RegisterTopLevel and sm.ShowTopLevel and sm.HideTopLevel then
        local token=WINDOW_MANAGER:CreateTopLevelWindow("CZMiniGamesCursorToken")
        token:SetDimensions(1,1)
        token:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,0,0)
        token:SetAlpha(0)
        token:SetMouseEnabled(false)
        token:SetHidden(true)
        sm:RegisterTopLevel(token,false)
        H.token=token
    end
    place(o)
end
local function acquire()
    if cursor() then return false end
    local sm=SCENE_MANAGER
    if H.token and sm then
        sm:ShowTopLevel(H.token)
        H.held=not H.token:IsControlHidden()
    else
        nativeCursor(true)
        H.held=cursor() and true or false
    end
    return H.held
end
local function release()
    if not H.held then return end
    H.held=false
    if H.token and SCENE_MANAGER then
        -- Native manager will defer capture while chat or other scenes/windows own the cursor.
        if not H.token:IsControlHidden() then SCENE_MANAGER:HideTopLevel(H.token) end
        -- Native menus own their transition. In HUD chat, native ConsiderExitingUIMode
        -- may defer while a text field has focus; finish the restore on a later pulse.
        H.pendingRelease=keyboard() and activated() and hudScene() and cursor() and true or false
    else
        H.pendingRelease=true
    end
end
local function fallbackRelease()
    if not H.pendingRelease then return end
    if not cursor() then H.pendingRelease=false;return end
    if safe() and not nativeBusy() and
        (not IsSafeForSystemToCaptureMouseCursor or IsSafeForSystemToCaptureMouseCursor()) then
        nativeCursor(false)
        H.pendingRelease=cursor() and true or false
    end
end
function H.focus(o)
    -- Focus is requested by user actions; let the next refresh do the mode transition.
    if H.room==o then H.explicit=true end
end
function H.sync(o)
    if H.room~=o or not H.button then return end
    local full=o.open and not o.mini and keyboard()
    local eligible=safe()
    local now=cursor()
    if not full then
        if H.held then release() else fallbackRelease() end
    elseif H.held and (not activated() or not hudScene()) then
        -- A native menu/loading screen owns cursor policy until gameplay resumes.
        -- Keep the game visible, but remove our native top-level token.
        release()
    elseif H.held and H.token and H.token:IsControlHidden() then
        -- ESO just closed its token (ESC/period/mount). Respect the user's camera;
        -- minimize without ending, resuming, or altering the board.
        H.held=false
        if eligible and not H.explicit then
            o.mini,o.autoMini,o.dirty=true,nil,true
            full=false
        end
    elseif eligible and not o.inCombat then
        if not now then
            if H.lastFull and H.lastEligible and H.lastCursor and not H.explicit then
                -- Pre-existing cursor mode was toggled off by the user. Don't fight it.
                o.mini,o.autoMini,o.dirty=true,nil,true
                full=false
                if H.held then release() end
            else
                acquire()
            end
        end
        H.pendingRelease=false
    end
    H.explicit=false
    H.lastFull,H.lastEligible,H.lastCursor=full,eligible,cursor()
    -- Inventory, world map, character, skills, and other keyboard scenes
    -- keep the icon visible, even when native scenes suspend our full panel.
    -- Loading/character selection and gamepad mode remain excluded.
    local visible=o.sv.hudShortcut~=false and keyboard() and IsPlayerActivated() and not (full and hudScene())
    if H.hover and not launcherInput() then stopHover() end
    if H.drag and not launcherInput() then finish(o,false) end
    local interactive=visible and not ZO_Dialogs_IsShowingDialog()
    if interactive~=H.interactive then
        H.interactive=interactive
        H.button:SetMouseEnabled(interactive)
    end
    local w,h=dimensions()
    if w~=H.w or h~=H.h then
        finish(o,false)
        place(o)
    end
    if visible~=H.visible then
        H.visible=visible
        if not visible then finish(o,false);stopHover() end
        H.button:SetHidden(not visible)
    end
end
