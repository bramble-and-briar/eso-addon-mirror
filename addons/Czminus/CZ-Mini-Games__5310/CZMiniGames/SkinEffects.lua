-- Legendary-only cosmetic effect. One visual clock, no network or game state.
-- Each local mask atlas inherits the source DDS silhouette. A child texture
-- follows the base control's position, scale, visibility and motion anchors.
local C=CZMiniGames
local E={}
C.SkinEffects=E
local base="CZMiniGames/art/fx_"
local floor,pi,sin=math.floor,math.pi,math.sin
local FPS=18
local MAX=256
function E.new()
    return {all={},active={},count=0}
end
function E.hide(s)
    if not s then return end
    for i=1,#s.active do
        local r=s.active[i];r.on=false;r.fx:SetHidden(true)
    end
    s.active={};s.count=0
end
function E.begin(s) E.hide(s) end
local function qualifies(o,name,col,a)
    if o.sv.skinEffects==false or type(name)~="string" or not name:match("^collect_5_") or (a or 1)<=.10 then return false end
    -- Locked silhouettes are intentionally dim; game boards can use real tints
    -- (e.g. distinct dark/light squares) and are still eligible for the sheen.
    if o.view=="collection" or o.view=="collectionInspect" or o.view=="collectionDraw" or o.view=="collectionTrade" then
        if col and col~="FFFFFF" then
            local r,g,b=tonumber(col:sub(1,2),16),tonumber(col:sub(3,4),16),tonumber(col:sub(5,6),16)
            if not r or not g or not b or math.max(r,g,b)<48 then return false end
        end
    end
    return true
end
local function off(r)
    if r and r.on then r.on=false;r.fx:SetHidden(true) end
end
function E.attach(s,o,c,name,col,a,z)
    if not s then return end
    local r=s.all[c]
    if not qualifies(o,name,col,a) then off(r);return end
    if not r then
        if s.count>=MAX then return end
        local fx=WINDOW_MANAGER:CreateControl(nil,c,CT_TEXTURE)
        fx:SetMouseEnabled(false)
        fx:SetDrawLayer(DL_CONTROLS)
        -- A descendant at the same level keeps the parent/sibling paint order;
        -- never draw a surface-light above labels or cards on higher layers.
        fx:ClearAnchors()
        fx:SetAnchor(TOPLEFT,c,TOPLEFT,0,0)
        fx:SetAnchor(BOTTOMRIGHT or TOPLEFT,c,BOTTOMRIGHT or TOPLEFT,0,0)
        r={fx=fx,parent=c,offset=(#s.active*7)%16}
        s.all[c]=r
    end
    if not r.on then
        if s.count>=MAX then return end
        r.on=true
        s.count=s.count+1;s.active[#s.active+1]=r
    end
    if r.art~=name then
        r.art=name;r.frame=nil
        r.fx:SetTexture(base..name..".dds")
        r.fx:SetTextureCoords(.002,.248,.002,.248)
    end
    r.alpha=a or 1
    r.fx:SetDrawLevel(z or 5)
    r.fx:SetColor(1,1,1,.62*r.alpha)
    r.fx:SetHidden(false)
end
function E.tick(s,o,now,hidden)
    if not s then return end
    if hidden or o.sv.skinEffects==false then
        if s.count>0 then E.hide(s) end
        return
    end
    if s.count==0 then return end
    local t=floor(now*FPS)
    if t==s.last then return end
    s.last=t
    for i=1,#s.active do
        local r=s.active[i]
        if r.on then
            local f=(t+r.offset)%16
            if r.frame~=f then
                local x,y=f%4,floor(f/4)
                -- Half-pixel inset prevents bilinear bleeding from atlas neighbors.
                local inset=(r.art:find("table",1,true) or r.art:find("felt",1,true) or r.art:find("board",1,true)) and 1/1024 or 1/512
                r.fx:SetTextureCoords(x*.25+inset,(x+1)*.25-inset,y*.25+inset,(y+1)*.25-inset)
                r.frame=f
            end
            local pulse=.58+.12*sin(now*2.5+r.offset*.6)
            r.fx:SetColor(1,1,1,pulse*r.alpha)
        end
    end
end
