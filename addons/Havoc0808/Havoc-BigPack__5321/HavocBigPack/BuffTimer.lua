local HavocBigPack, BOTTOMRIGHT, DL_OVERLAY, TOPLEFT, math, tonumber, tostring, type = HavocBigPack, BOTTOMRIGHT, DL_OVERLAY, TOPLEFT, math, tonumber, tostring, type
local unpack = unpack
-- Havoc BigPack: player buffs, food, drinks and permanent Mundus blessings.
local NAME="HavocBigPackBuffTimer"
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local cfg,win,header,title,drag,hovered
local cells={}
local GOLD={.94,.76,.39,1}
local defaults={enabled=true,mundus=true,vertical=false,scale=100,x=420,y=160}
local function tr(de,en) return HavocBigPack.Locale.IsGerman() and de or en end
local function rect(c,p,x,y,w,h)
    c:ClearAnchors();if p==GuiRoot then HavocBigPack.StableUI.Anchor(c,TOPLEFT,p,TOPLEFT,x,y) else c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y) end;c:SetDimensions(w,h)
end
local function frame(p,color)
    local c=WM:CreateControl(nil,p,CT_BACKDROP)
    c:SetEdgeTexture("",1,1,1,0);c:SetCenterColor(unpack(color));c:SetEdgeColor(unpack(GOLD));c:SetMouseEnabled(false)
    return c
end
local function label(p)
    local c=WM:CreateControl(nil,p,CT_LABEL)
    c:SetFont("ZoFontGameBold");c:SetColor(unpack(GOLD));c:SetMouseEnabled(false)
    c:SetHorizontalAlignment(TEXT_ALIGN_CENTER);c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    c:SetDrawLayer(DL_OVERLAY);c:SetDrawLevel(3)
    return c
end
local function hud()
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end
local function editing()
    return HavocBigPack.Locale.CanEditHUD() and SCENE_MANAGER:IsShowing("hudui") and not IsInGamepadPreferredMode()
end
local function formatDuration(seconds)
    local s=math.max(1,math.ceil(seconds))
    if s>=3600 then return string.format("%dh%02d",math.floor(s/3600),math.floor(s/60)%60) end
    if s>=60 then return string.format("%d:%02d",math.floor(s/60),s%60) end
    return tostring(s).."s"
end
local function collect()
    local items,indices,seen={},{},{}
    for _,i in pairs({GetUnitActiveMundusStoneBuffIndices("player")}) do
        if type(i)=="number" and i>0 then indices[i]=true end
    end
    local now=GetFrameTimeSeconds()
    for i=1,GetNumBuffs("player") do
        local name,started,ending,_,stack,icon,_,effectType,_,_,id=GetUnitBuffInfo("player",i)
        local permanent=indices[i]==true
        local timeLeft=type(ending)=="number" and ending-now or 0
        if type(icon)=="string" and icon~="" and ((permanent and cfg.mundus)
            or (not permanent and effectType==BUFF_EFFECT_TYPE_BUFF and timeLeft>0 and id~=184220)) then
            local key=tostring(id)..":"..tostring(name)
            local item=seen[key]
            if not item then
                item={name=name or "",icon=icon,permanent=permanent,left=timeLeft,stack=tonumber(stack) or 0,id=id or 0,sortKey=key}
                seen[key]=item;items[#items+1]=item
            else
                item.left=math.max(item.left,timeLeft);item.stack=math.max(item.stack,tonumber(stack) or 0)
            end
        end
    end
    -- Stable order independent of countdown: Mundus first, then longer-lived effects, then name.
    table.sort(items,function(a,b)
        if a.permanent~=b.permanent then return a.permanent end
        local aLong=a.left>=60;local bLong=b.left>=60
        if aLong~=bLong then return aLong end
        return a.sortKey<b.sortKey
    end)
    return items
end
local function clearHover()
    if hovered then
        ClearTooltip(InformationTooltip)
        hovered=nil
    end
end
local function newCell()
    local bg=frame(win,{.09,.018,.024,.96})
    local icon=WM:CreateControl(nil,bg,CT_TEXTURE)
    icon:SetAnchor(TOPLEFT,bg,TOPLEFT,2,2);icon:SetAnchor(BOTTOMRIGHT,bg,BOTTOMRIGHT,-2,-2);icon:SetMouseEnabled(false)
    local plate=frame(bg,{.02,.01,.015,.88})
    plate:SetEdgeColor(0,0,0,0);plate:SetDrawLayer(DL_OVERLAY);plate:SetDrawLevel(2)
    local timer=label(plate)
    local stack=label(bg)
    local c={bg=bg,icon=icon,plate=plate,timer=timer,stack=stack}
    bg:SetHandler("OnMouseEnter",function()
        if not c.item or c.item.preview then return end
        clearHover()
        InitializeTooltip(InformationTooltip,bg,BOTTOMRIGHT,0,-6,TOPRIGHT)
        InformationTooltip:AddLine(c.item.name,"ZoFontGameBold",unpack(GOLD))
        InformationTooltip:AddLine(c.item.permanent and tr("Dauerhafter Mundussegen","Permanent Mundus blessing") or (tr("Restzeit: ","Remaining: ")..formatDuration(c.item.left)))
        hovered=c
    end)
    bg:SetHandler("OnMouseExit",function() if hovered==c then clearHover() end end)
    return c
end
local function position(w,h)
    local x=math.max(0,math.min(tonumber(cfg.x) or 420,math.max(0,HavocBigPack.StableUI.Width()-w)))
    local y=math.max(0,math.min(tonumber(cfg.y) or 160,math.max(0,HavocBigPack.StableUI.Height()-h)))
    cfg.x,cfg.y=x,y;rect(win,GuiRoot,x,y,w,h)
end
local function stopDrag()
    drag=nil;EM:UnregisterForUpdate(NAME.."Drag")
end
local function update()
    if not win then return end
    local edit=editing()
    if not cfg.enabled or not hud() then
        win:SetHidden(true);clearHover();stopDrag();return
    end
    if not edit then stopDrag() end
    local items=collect()
    if #items==0 and edit then
        local icon=GetSlotTexture(3,GetActiveHotbarCategory())
        if not icon or icon=="" then icon="/esoui/art/icons/icon_missing.dds" end
        items[1]={name="",icon=icon,left=3600,stack=0,preview=true}
    end
    local count=#items
    win:SetHidden(count==0)
    if count==0 then clearHover();return end
    local scale=math.max(60,math.min(250,tonumber(cfg.scale) or 100))/100
    local cellSize=52*scale;local pitch=56*scale
    local top=0
    local maxCols=math.max(1,math.floor(HavocBigPack.StableUI.Width()/pitch))
    local maxRows=math.max(1,math.floor((HavocBigPack.StableUI.Height()-top)/pitch))
    local rows,cols
    if cfg.vertical then rows=math.min(count,maxRows);cols=math.ceil(count/rows)
    else cols=math.min(count,maxCols,8);rows=math.ceil(count/cols) end
    local width=cols*pitch
    local height=rows*pitch+top
    position(width,height)
    rect(header,win,0,-26,math.max(width,180),23);title:SetAnchorFill(header)
    title:SetText(tr("BUFFS / MUNDUS","BUFFS / MUNDUS").."  "..math.floor(scale*100+.5).."%")
    header:SetHidden(not edit);header:SetMouseEnabled(edit)
    local canHover=SCENE_MANAGER:IsShowing("hudui") and not IsInGamepadPreferredMode()
    if not canHover then clearHover() end
    local font="$(BOLD_FONT)|"..math.max(10,math.floor(16*scale+.5)).."|soft-shadow-thick"
    for i,item in ipairs(items) do
        local c=cells[i]
        if not c then c=newCell();cells[i]=c end
        if hovered==c and c.item and c.item.sortKey~=item.sortKey then clearHover() end
        c.item=item
        local x,y
        if cfg.vertical then x=math.floor((i-1)/rows)*pitch;y=((i-1)%rows)*pitch
        else x=((i-1)%cols)*pitch;y=math.floor((i-1)/cols)*pitch end
        rect(c.bg,win,x,y+top,cellSize,cellSize)
        rect(c.plate,c.bg,2,cellSize-19*scale-2,cellSize-4,19*scale)
        rect(c.timer,c.plate,0,0,cellSize-4,19*scale)
        c.timer:SetFont(font)
        c.timer:SetText(item.permanent and "Mundus" or formatDuration(item.left))
        if item.permanent then
            c.bg:SetEdgeColor(.52,.81,1,1);c.timer:SetColor(.65,.87,1,1)
        elseif item.left<=10 then
            c.bg:SetEdgeColor(1,.32,.28,1);c.timer:SetColor(1,.42,.33,1)
        else
            c.bg:SetEdgeColor(unpack(GOLD));c.timer:SetColor(unpack(GOLD))
        end
        rect(c.stack,c.bg,2,2,cellSize-4,16*scale);c.stack:SetFont(font)
        c.stack:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        c.stack:SetText(item.stack>1 and tostring(item.stack).."x" or "")
        c.icon:SetTexture(item.icon);c.bg:SetMouseEnabled(canHover and not item.preview);c.bg:SetHidden(false)
    end
    for i=count+1,#cells do
        local c=cells[i]
        if hovered==c then clearHover() end
        c.item=nil;c.bg:SetMouseEnabled(false);c.bg:SetHidden(true)
    end
end
local function initialize()
    if win then return end
    win=HavocBigPack.StableUI.Create(WM,NAME)
    win:SetMouseEnabled(false);win:SetDrawLayer(DL_OVERLAY);win:SetHidden(true)
    header=frame(win,{.14,.026,.032,.97});title=label(header)
    header:SetHandler("OnMouseDown",function(_,key)
        if key~=MOUSE_BUTTON_INDEX_LEFT or not editing() then return end
        local mx,my=HavocBigPack.StableUI.Mouse()
        drag={dx=mx-HavocBigPack.StableUI.Left(win),dy=my-HavocBigPack.StableUI.Top(win)}
        EM:RegisterForUpdate(NAME.."Drag",16,function()
            if not drag or not editing() then stopDrag();return end
            local x,y=HavocBigPack.StableUI.Mouse()
            cfg.x=x-drag.dx;cfg.y=y-drag.dy;position(win:GetWidth(),win:GetHeight())
        end)
    end)
    header:SetHandler("OnMouseUp",stopDrag)
    header:SetHandler("OnMouseWheel",function(_,delta)
        if editing() then cfg.scale=math.max(60,math.min(250,cfg.scale+(delta>0 and 5 or -5)));update() end
    end)
    EM:RegisterForEvent(NAME.."Mouse",EVENT_GLOBAL_MOUSE_UP,function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then stopDrag() end end)
    EM:RegisterForUpdate(NAME,250,update)
    update()
end
EM:RegisterForEvent(NAME,EVENT_ADD_ON_LOADED,function(_,addon)
    if addon~="HavocBigPack" then return end
    EM:UnregisterForEvent(NAME,EVENT_ADD_ON_LOADED)
    cfg=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"BuffTimer",defaults)
    EM:RegisterForEvent(NAME,EVENT_PLAYER_ACTIVATED,initialize)
    SLASH_COMMANDS["/havocbigpackbuffs"]=function(arg)
        if arg=="an" then cfg.enabled=true
        elseif arg=="aus" then cfg.enabled=false
        elseif arg=="mundusan" then cfg.mundus=true
        elseif arg=="mundusaus" then cfg.mundus=false
        elseif arg=="vertical" then cfg.vertical=true
        elseif arg=="horizontal" then cfg.vertical=false
        elseif arg=="reset" then cfg.x=defaults.x;cfg.y=defaults.y;cfg.scale=defaults.scale
        elseif tonumber(arg) then cfg.scale=math.max(60,math.min(250,tonumber(arg))) end
        update()
    end
end)
