local HavocBigPack = HavocBigPack
-- Havoc BigPack: Tel Var HUD. Values come from ESO, not estimated thresholds.
local ADDON, NAME = "HavocBigPack", "HavocBigPackTelVar"
local EM, WM = EVENT_MANAGER, WINDOW_MANAGER
local DEFAULTS = {enabled=true,scale=100}
local GOLD, RED, WHITE = {.94,.76,.39,1}, {.43,.075,.09,1}, {1,.94,.79,1}
local W,H=246,72
local cfg, win, grip, amount, multiplier, progress, track, title, detail
local active, visible, suppressed, drag, lastAmount, lastIndex = false, false, false
local function tr(de,en) return HavocBigPack.Locale.IsGerman() and de or en end
local function clamp(n,lo,hi) return math.max(lo,math.min(hi,n)) end
local function fmt(n)
    local s=tostring(math.floor(n))
    return (s:reverse():gsub("(%d%d%d)","%1"..tr(".",",")):reverse():gsub("^%D",""))
end
local function rect(c,p,x,y,w,h)
    c:ClearAnchors();c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y);c:SetDimensions(w,h)
end
local function frame(p,x,y,w,h,body,edge)
    local c=WM:CreateControl(nil,p,CT_BACKDROP)
    rect(c,p,x,y,w,h);c:SetCenterColor(unpack(body))
    c:SetEdgeTexture("",1,1,1,0);c:SetEdgeColor(unpack(edge));c:SetMouseEnabled(false)
    return c
end
local function label(p,x,y,w,h,font,color,align)
    local c=WM:CreateControl(nil,p,CT_LABEL)
    rect(c,p,x,y,w,h);c:SetFont(font);c:SetColor(unpack(color))
    c:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT);c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    c:SetMouseEnabled(false);c:SetDrawLayer(DL_OVERLAY);c:SetDrawLevel(3)
    return c
end
local function layout()
    local stable=HavocBigPack.StableUI
    cfg.scale=clamp(tonumber(cfg.scale) or 100,60,250)
    local s=cfg.scale/100
    local maxX,maxY=math.max(0,stable.Width()-W*s), math.max(0,stable.Height()-H*s)
    local x=clamp(tonumber(cfg.x) or maxX-28,0,maxX)
    local y=clamp(tonumber(cfg.y) or maxY-36,0,maxY)
    stable.SetScale(win,s)
    stable.Anchor(win,TOPLEFT,GuiRoot,TOPLEFT,x,y);win:SetDimensions(W,H)
end
local function editing()
    return visible and HavocBigPack.Locale.CanEditHUD() and SCENE_MANAGER:IsShowing("hudui") and not IsInGamepadPreferredMode()
end
local function stopDrag()
    drag=nil;EM:UnregisterForUpdate(NAME.."Drag")
end
local function suppressNative(hide)
    if HUD_TELVAR_METER and HUD_TELVAR_METER.SetHiddenForReason and suppressed~=hide then
        HUD_TELVAR_METER:SetHiddenForReason(NAME,hide)
        suppressed=hide
    end
end
local function refresh(force)
    if not win then return end
    local hud=SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
    local zone=active and cfg.enabled and hud and not IsUnitDead("player") and DoesCurrentZoneHaveTelvarStoneBehavior()
    local n,index
    if zone then
        n=GetCurrencyAmount(CURT_TELVAR_STONES,CURRENCY_LOCATION_CHARACTER)
        index=GetTelvarStoneMultiplierThresholdIndex()
    end
    local mult=index and GetTelvarStoneMultiplier(index)
    local show=zone and type(n)=="number" and type(mult)=="number" and n>=0 and mult>0
    if show then
        if force or not visible or n~=lastAmount or index~=lastIndex then
            local fraction,nextAmount=0,nil
            if IsMaxTelvarStoneMultiplierThreshold(index) then
                fraction=1
            else
                local start=GetTelvarStoneThresholdAmount(index)
                nextAmount=GetTelvarStoneThresholdAmount(index+1)
                if type(start)=="number" and type(nextAmount)=="number" and nextAmount>start then
                    fraction=clamp((n-start)/(nextAmount-start),0,1)
                else nextAmount=nil end
            end
            amount:SetText(fmt(n))
            local m=string.format("%.2f",mult)
            if HavocBigPack.Locale.IsGerman() then m=m:gsub("%.",",") end
            multiplier:SetText("x"..m)
            detail:SetText(nextAmount and (tr("Naechste Stufe: ","Next tier: ")..fmt(nextAmount)) or (fraction==1 and tr("Maximale Stufe","Maximum tier") or ""))
            progress:SetWidth(math.max(1,234*fraction));progress:SetHidden(fraction<=0)
            lastAmount,lastIndex=n,index
        end
    end
    show=not not show
    if visible~=show then visible=show;win:SetHidden(not show) end
    -- Use ESO's independent visibility reason; do not overwrite its scene/zone logic.
    suppressNative(show)
    local edit=editing()
    grip:SetMouseEnabled(not not edit)
    if drag and not edit then stopDrag() end
end
local function create()
    win=HavocBigPack.StableUI.Create(WM,NAME)
    win:SetHidden(true);win:SetMouseEnabled(false);win:SetDrawTier(DT_MEDIUM)
    frame(win,0,0,W,H,{.07,.014,.022,.94},GOLD)
    frame(win,158,0,88,44,{.17,.029,.041,.98},GOLD)
    local icon=WM:CreateControl(nil,win,CT_TEXTURE)
    rect(icon,win,8,7,23,23);local iconPath=GetCurrencyKeyboardIcon(CURT_TELVAR_STONES);icon:SetTexture(iconPath);icon:SetMouseEnabled(false)
    title=label(win,36,3,118,17,"ZoFontGameSmall",GOLD);title:SetText("TEL-VAR")
    amount=label(win,36,19,118,24,"ZoFontGameLargeBold",WHITE)
    multiplier=label(win,160,1,84,41,"ZoFontGameLargeBold",GOLD,TEXT_ALIGN_CENTER)
    track=frame(win,5,45,236,4,{.13,.032,.04,1},{.45,.25,.13,1})
    progress=frame(track,1,1,1,2,GOLD,GOLD)
    detail=label(win,7,49,232,20,"ZoFontGameSmall",GOLD,TEXT_ALIGN_CENTER)
    grip=WM:CreateControl(nil,win,CT_CONTROL);grip:SetAnchorFill(win);grip:SetDrawTier(DT_HIGH);grip:SetMouseEnabled(false)
    grip:SetHandler("OnMouseDown",function(_,key)
        if key~=MOUSE_BUTTON_INDEX_LEFT or not editing() then return end
        local stable=HavocBigPack.StableUI
        local x,y=stable.Mouse()
        if not x or not y then return end
        drag={dx=x-stable.Left(win),dy=y-stable.Top(win)}
        EM:RegisterForUpdate(NAME.."Drag",16,function()
            if not drag or not editing() then stopDrag();return end
            local mx,my=stable.Mouse()
            if mx and my then cfg.x,cfg.y=mx-drag.dx,my-drag.dy;layout() end
        end)
    end)
    grip:SetHandler("OnMouseUp",function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then stopDrag() end end)
    grip:SetHandler("OnMouseWheel",function(_,delta)
        if editing() then cfg.scale=cfg.scale+(delta>0 and 5 or -5);layout() end
    end)
    EM:RegisterForEvent(NAME.."Mouse",EVENT_GLOBAL_MOUSE_UP,function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then stopDrag() end end)
    layout()
end
local function load(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(NAME,EVENT_ADD_ON_LOADED)
    cfg=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"TelVar",DEFAULTS)
    create()
    EM:RegisterForEvent(NAME,EVENT_PLAYER_ACTIVATED,function() active=true;layout();refresh(true) end)
    EM:RegisterForEvent(NAME,EVENT_PLAYER_DEACTIVATED,function() active=false;refresh(true) end)
    EM:RegisterForEvent(NAME,EVENT_TELVAR_STONE_UPDATE,function() refresh(true) end)
    EM:RegisterForEvent(NAME,EVENT_GAMEPAD_PREFERRED_MODE_CHANGED,function() refresh(true) end)
    EM:RegisterForEvent(NAME,EVENT_SCREEN_RESIZED,function() zo_callLater(layout,100) end)
    EM:RegisterForUpdate(NAME,250,function() refresh(false) end)
    SLASH_COMMANDS["/havoctelvar"]=function(arg)
        arg=tostring(arg or ""):lower()
        if arg=="an" then cfg.enabled=true
        elseif arg=="aus" then cfg.enabled=false
        elseif arg=="reset" then cfg.x,cfg.y,cfg.scale=nil,nil,100
        elseif tonumber(arg) then cfg.scale=tonumber(arg)
        else cfg.enabled=true;if not IsInGamepadPreferredMode() then SetGameCameraUIMode(true) end end
        layout();refresh(true)
    end
end
EM:RegisterForEvent(NAME,EVENT_ADD_ON_LOADED,load)
