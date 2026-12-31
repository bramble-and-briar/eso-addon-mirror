local runtime=GrilloGamepadRuntime
local wm=WINDOW_MANAGER
local icons={}
local yellow={r=1,g=.93,b=.06}
local orange={r=1,g=.46,b=.04}
local red={r=1,g=.09,b=.06}
function runtime.TimerColor(label,ms,normal)
    if not label then return end
    local c=normal
    if ms and ms>0 and ms<=5000 then
        c=ms<1000 and red or ms<3000 and orange or yellow
    end
    label:SetColor(c.r,c.g,c.b,1)
end

-- One mask per physical slot. RGB transitions to gold without reducing
-- the opacity of the frame or introducing a second outline.
local function frame(slot)
    local item=icons[slot]
    if not item then
        local edge=wm:CreateControl(nil,slot,CT_TEXTURE)
        edge:SetMouseEnabled(false)
        edge:SetTexture("GrilloGamepad/textures/roundedFrame.dds")
        edge:SetAnchor(CENTER,slot,CENTER)
        edge:SetColor(0,0,0,1)
        edge:SetDrawLayer(DL_OVERLAY)
        edge:SetDrawLevel(4)
        item={edge=edge,gold=0}
        icons[slot]=item
    end
    local w,h=slot:GetWidth(),slot:GetHeight()
    if w~=item.w or h~=item.h then
        -- At 64 units: outer radius 6, stroke 5, overhang 2.
        item.edge:SetDimensions(w*72/64,h*72/64)
        item.w,item.h=w,h
    end
    return item
end
local function edgeColor(item,fade)
    local base=item.tint or item.frameColor
    local k=1-fade
    local cfg=runtime.skillColors
    local accent=cfg and cfg.themeCast and cfg.beamColor
    item.edge:SetColor((accent and accent.r or 1)*fade+k*(base and base.r or 0),
        (accent and accent.g or .72)*fade+k*(base and base.g or 0),
        (accent and accent.b or .13)*fade+k*(base and base.b or 0),1)
    item.gold=fade
end
function runtime.GoldFrame(slot,fade)
    local item=icons[slot] or frame(slot)
    if fade~=item.gold then edgeColor(item,fade) end
end

-- Only equipment tiles supply a tint. Skill slots retain the native Grillo palette.
function runtime.Icon(slot,remaining,total,enabled,tint,opacity,nativeIndicator)
    if not slot then return end
    local item=frame(slot)
    if tint and not item.glow then
        local glow=wm:CreateControl(nil,slot,CT_TEXTURE)
        glow:SetAnchor(CENTER,slot,CENTER)
        glow:SetTexture("GrilloGamepad/textures/setGlow.dds")
        glow:SetMouseEnabled(false)
        glow:SetDrawLayer(DL_OVERLAY)
        glow:SetDrawLevel(3)
        glow:SetBlendMode(TEX_BLEND_MODE_ADD)
        item.glow=glow
    end
    if tint and (item.gw~=item.w or item.gh~=item.h) then
        item.glow:SetDimensions(item.w*1.31,item.h*1.31)
        item.gw,item.gh=item.w,item.h
    end
    local palette=not tint and not nativeIndicator and runtime.skillColors or nil
    local width=palette and palette.frameWidth or 5
    if width~=item.width then
        item.edge:SetHidden(width==0)
        if width>0 and (palette or item.atlas) then
            local col,row=(width-1)%4,math.floor((width-1)/4)
            if not item.atlas then
                item.edge:SetTexture("GrilloGamepad/textures/skillFrames.dds")
                item.atlas=true
            end
            item.edge:SetTextureCoords(col/4,(col+1)/4,row/2,(row+1)/2)
        end
        item.width=width
    end
    local frameColor=palette and palette.skillFrame
    if item.tint~=tint or item.frameColor~=frameColor then
        item.frameColor=frameColor
        item.tint=tint
        edgeColor(item,item.gold)
        if tint then item.glow:SetColor(tint.r,tint.g,tint.b,.53) end
        if item.glow then item.glow:SetHidden(not tint) end
    end
    if not enabled or not remaining or remaining<=0 or not total or total<=0 or total==math.huge then
        if item.height then item.fill:SetHidden(true) item.height=nil end
        return
    end
    if not item.fill then
        local fill=wm:CreateControl(nil,slot,CT_TEXTURE)
        fill:SetMouseEnabled(false)
        fill:SetDrawLayer(DL_CONTROLS)
        fill:SetDrawLevel(1)
        fill:SetAnchor(BOTTOMLEFT,slot,BOTTOMLEFT,3,-3)
        fill:SetAnchor(BOTTOMRIGHT,slot,BOTTOMRIGHT,-3,-3)
        item.fill=fill
    end
    opacity=opacity or .45
    local fillColor=tint or (palette and palette.skillFill)
    if item.fillTint~=fillColor or item.fillOpacity~=opacity then
        if fillColor then item.fill:SetColor(fillColor.r,fillColor.g,fillColor.b,opacity)
        else item.fill:SetColor(55/255,210/255,76/255,.45) end
        item.fillTint,item.fillOpacity=fillColor,opacity
    end
    local height=math.max(0,math.floor((slot:GetHeight()-6)*math.min(1,remaining/total)+.5))
    if height~=item.height then
        item.fill:SetHeight(height)
        item.fill:SetHidden(height==0)
        item.height=height
    end
end
