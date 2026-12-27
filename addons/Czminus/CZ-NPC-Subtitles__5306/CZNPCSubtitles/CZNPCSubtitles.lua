-- Original UI-only ESO addon. No game actions, external software or game setting changes.
local A = {
    name="CZNPCSubtitles", title="CZ NPC Subtitles", version="1.2.0",
    defaults={
        language="auto", -- independent per-addon preference
        enabled=true, mode="screen", fallback=true, approximate=true, showName=true,
        npc=true, companion=true, boss=true, emote=false, interactive=false,
        inCombat=true, useChat=true, useSubtitle=true, showBackground=true,
        fontSize=24, width=420, adaptiveWidth=true, opacity=88, minTime=4, maxTime=16, readingSpeed=12,
        maxBubbles=3, fade=true, fallbackX=50, fallbackY=77, positionVersion=1, reticleOffset=145,
        headHeight=225, textColor={1,1,1}, nameColor={0.89,0.76,0.47},
    },
    messages={}, controls={}, recent={}, active=false, stats={received=0,world=0,reticle=0,screen=0},
}
CZNPCSubtitles = A
local function L(s) return A.L(s) end
local unpack=unpack or table.unpack
local function safe(name,...)
    local f=_G[name]
    if type(f)=="function" then
        local ok,a,b,c,d,e=pcall(f,...)
        if ok then return a,b,c,d,e end
    end
end
local function number(n) return type(n)=="number" and n==n and math.abs(n)<1e15 end
local function clamp(x,a,b) return math.max(a,math.min(b,x)) end
local function now() return GetFrameTimeMilliseconds()/1000 end
local function message(t) if type(d)=="function" then d(L("|cC9E9FF[CZ NPC字幕助手]|r ")..t) end end
local function trim(s)
    if type(s)~="string" then return "" end
    return (s:gsub("^%s+",""):gsub("%s+$",""))
end
local function clean(s)
    if type(s)~="string" then return "" end
    -- Remove chat links, color and texture markup only; preserve spoken text.
    s=s:gsub("|H.-|h(.-)|h","%1"):gsub("|[cC]%x%x%x%x%x%x",""):gsub("|[rR]",""):gsub("|t.-|t","")
    return trim(s)
end
local function displayName(s)
    s=clean(s)
    if s=="" then return "" end
    if SI_UNIT_NAME and type(zo_strformat)=="function" then
        s=safe("zo_strformat", SI_UNIT_NAME, s) or s
    end
    return trim((s:gsub("%^[%a]+$","")))
end
local function keyName(s)
    s=displayName(s)
    return s:lower()
end
local function countChars(s)
    local n=0
    for _ in s:gmatch("[^\128-\191]") do n=n+1 end
    return n
end
local function npcChannel(c)
    return (CHAT_CHANNEL_MONSTER_SAY~=nil and c==CHAT_CHANNEL_MONSTER_SAY)
        or (CHAT_CHANNEL_MONSTER_YELL~=nil and c==CHAT_CHANNEL_MONSTER_YELL)
        or (CHAT_CHANNEL_MONSTER_WHISPER~=nil and c==CHAT_CHANNEL_MONSTER_WHISPER)
        or (CHAT_CHANNEL_MONSTER_EMOTE~=nil and c==CHAT_CHANNEL_MONSTER_EMOTE)
end
local function npcEmote(c) return CHAT_CHANNEL_MONSTER_EMOTE~=nil and c==CHAT_CHANNEL_MONSTER_EMOTE end
local function matches(tag,k)
    if k=="" or safe("DoesUnitExist",tag)~=true or safe("IsUnitPlayer",tag)~=false then return false end
    return keyName(safe("GetUnitName",tag))==k
end

-- Only named, currently exposed unit tags. No NPC enumeration or inaccessible position reconstruction.
local function findTag(k)
    if k=="" then return nil,"npc" end
    if matches("companion",k) then return "companion","companion" end
    for i=1,6 do
        local tag="boss"..i
        if matches(tag,k) then return tag,"boss" end
    end
    if matches("reticleover",k) then return "reticleover","npc" end
    if matches("interact",k) then return "interact","npc" end
    return nil,"npc"
end
local function allowedType(kind)
    return A.saved[kind]~=false
end
local function isPvp()
    return safe("IsPlayerInAvAWorld")==true or safe("IsActiveWorldBattleground")==true
end
local function showScene()
    if not A.active then return false end
    if not A.saved.inCombat and safe("IsUnitInCombat","player")==true then return false end
    if SCENE_MANAGER and type(SCENE_MANAGER.IsShowing)=="function" then
        -- Dialogue optional; normal gameplay only, not inventory/map/settings or loading screen.
        return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
            or (A.saved.interactive and (SCENE_MANAGER:IsShowing("interact") or SCENE_MANAGER:IsShowing("gamepad_interact")))
    end
    return true
end

local function newBubble(i)
    local root=WINDOW_MANAGER:CreateTopLevelWindow("CZNPCBubble"..i)
    root:SetHidden(true)
    root:SetMouseEnabled(false)
    root:SetMovable(false)
    if DL_OVERLAY then root:SetDrawLayer(DL_OVERLAY) end
    if DT_HIGH then root:SetDrawTier(DT_HIGH) end
    root:SetDimensions(400,90)
    root:SetAutoRectClipChildren(true)
    root:SetClampedToScreen(true)
    local bg=WINDOW_MANAGER:CreateControl("CZNPCBubble"..i.."BG",root,CT_BACKDROP)
    bg:SetAnchorFill(root)
    bg:SetCenterColor(0.035,0.047,0.065,0.9)
    bg:SetEdgeColor(0.52,0.58,0.63,0.9)
    bg:SetEdgeTexture("",1,1,1,0)
    bg:SetMouseEnabled(false)
    local name=WINDOW_MANAGER:CreateControl("CZNPCBubble"..i.."Name",root,CT_LABEL)
    name:SetAnchor(TOPLEFT,root,TOPLEFT,12,8)
    name:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    name:SetVerticalAlignment(TEXT_ALIGN_TOP)
    name:SetMouseEnabled(false)
    local body=WINDOW_MANAGER:CreateControl("CZNPCBubble"..i.."Body",root,CT_LABEL)
    body:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    body:SetVerticalAlignment(TEXT_ALIGN_TOP)
    body:SetMouseEnabled(false)
    return {root=root,bg=bg,name=name,body=body}
end

function A:EnsureUI()
    for i=1,4 do
        if not self.controls[i] then self.controls[i]=newBubble(i) end
    end
end
function A:Clear()
    self.messages={}; self.recent={}
    self.preview=nil
    if self.editor then self.editor.root:SetHidden(true); self.editing=false end
    for _,c in ipairs(self.controls) do c.root:SetHidden(true) end
end

function A:SetEnabled(v)
    self.saved.enabled=not not v
    if not self.saved.enabled then self:Clear() end
end
function A:Refresh()
    for _,c in ipairs(self.controls) do c.signature=nil end
    if self.editing then self:LayoutEditor() else self:Update() end
end

function A:Receive(source,channel,speaker,text)
    if not self.saved or not self.saved.enabled or not self.active then return end
    if source=="chat" and (not self.saved.useChat or not npcChannel(channel)) then return end
    -- The native subtitle event is distinct from player chat. Some scripted lines use other channels.
    if source=="subtitle" and not self.saved.useSubtitle then return end
    if source=="dialogue" and not self.saved.interactive then return end
    if npcEmote(channel) and not self.saved.emote then return end
    if not self.saved.inCombat and safe("IsUnitInCombat","player")==true then return end
    speaker=displayName(speaker); text=clean(text)
    if text=="" then return end
    local k=keyName(speaker)
    local _,kind=findTag(k)
    if not allowedType(kind) then return end
    local t=now()
    local signature=k.."\031"..text
    local prev=self.recent[signature]
    -- Chat and native subtitles often describe the same line. Only merge cross-source duplicates.
    if prev and t-prev.time<2 and (prev.source~=source or t-prev.time<0.35) then return end
    self.recent[signature]={time=t,source=source}
    local entry={speaker=speaker~="" and speaker or "NPC", key=k,text=text,
        created=t,kind=kind,source=source,page=1}
    -- A long dialogue is never replaced in the middle of its unread pages by the same speaker.
    if k~="" then
        for i=#self.messages,1,-1 do
            local old=self.messages[i]
            if old.key==k then
                if (old.layout and #old.layout.pages>1) or (old.followups and #old.followups>0) then
                    old.followups=old.followups or {}
                    if #old.followups<8 then old.followups[#old.followups+1]=entry end
                    self.stats.received=self.stats.received+1
                    return
                end
                table.remove(self.messages,i)
            end
        end
    end
    table.insert(self.messages,1,entry)
    while #self.messages>self.saved.maxBubbles do
        -- Prefer retaining an already-paginated speech until it finishes.
        local removeIndex
        for i=#self.messages,2,-1 do
            local m=self.messages[i]
            if not m.layout or #m.layout.pages<=1 then removeIndex=i; break end
        end
        table.remove(self.messages,removeIndex or #self.messages)
    end
    self.stats.received=self.stats.received+1
    self:Update()
end

-- Optional world-to-screen projection using only public camera/render geometry.
-- If a position is unavailable, behind camera, too far, or off screen, do not anchor there.
local function vec(x,y,z)
    if number(x) and number(y) and number(z) then return {x,y,z} end
end
local function dot(a,b) return a[1]*b[1]+a[2]*b[2]+a[3]*b[3] end
local function sub(a,b) return {a[1]-b[1],a[2]-b[2],a[3]-b[3]} end
local function normalized(v)
    if not v then return nil end
    local length=math.sqrt(dot(v,v))
    if length<0.001 then return nil end
    return {v[1]/length,v[2]/length,v[3]/length}
end
local function position(tag)
    local zone,x,y,z=safe("GetUnitRawWorldPosition",tag)
    if not number(zone) or zone<=0 or not number(x) or not number(y) or not number(z)
        or (x==0 and y==0 and z==0) then return nil end
    return zone,{x,y,z}
end
function A:Camera()
    if self.cameraUnsupported or isPvp() or safe("IsGameCameraActive")==false then return nil end
    if type(Set3DRenderSpaceToCurrentCamera)~="function" or
       type(GetWorldDimensionsOfViewFrustumAtDepth)~="function" or
       type(WorldPositionToGuiRender3DPosition)~="function" then return nil end
    local ok,camera=pcall(function()
        if not self.cameraProbe then
            local c=WINDOW_MANAGER:CreateTopLevelWindow("CZNPCameraProbe")
            c:SetHidden(true)
            c:SetMouseEnabled(false)
            c:Create3DRenderSpace()
            self.cameraProbe=c
        end
        local c=self.cameraProbe
        Set3DRenderSpaceToCurrentCamera(c:GetName())
        local origin=vec(c:Get3DRenderSpaceOrigin())
        local right=normalized(vec(c:Get3DRenderSpaceRight()))
        local up=normalized(vec(c:Get3DRenderSpaceUp()))
        local forward=normalized(vec(c:Get3DRenderSpaceForward()))
        if not origin or not right or not up or not forward then return nil end
        if math.abs(dot(right,up))>0.05 or math.abs(dot(right,forward))>0.05 or math.abs(dot(up,forward))>0.05 then return nil end
        local zone,player=position("player")
        if not player then return nil end
        return {origin=origin,right=right,up=up,forward=forward,zone=zone,player=player}
    end)
    if not ok then self.cameraUnsupported=true; return nil end
    return camera
end
function A:Project(tag,camera,w,h)
    if not camera or not tag then return nil end
    local zone,p=position(tag)
    if not p or zone~=camera.zone then return nil end
    local delta=sub(p,camera.player)
    local distance=dot(delta,delta)
    if distance<400 or distance>3500*3500 then return nil end
    -- World Y is vertical, raw values in cm; height is adjustable, not exact model height.
    local xyz=vec(safe("WorldPositionToGuiRender3DPosition",p[1],p[2]+self.saved.headHeight,p[3]))
    if not xyz then return nil end
    local ray=sub(xyz,camera.origin)
    local depth=dot(ray,camera.forward)
    if depth<=0.15 or depth>60 then return nil end
    local fw,fh=safe("GetWorldDimensionsOfViewFrustumAtDepth",depth)
    if not number(fw) or not number(fh) or fw<=0 or fh<=0 then return nil end
    local x=w*(0.5+dot(ray,camera.right)/fw)
    local y=h*(0.5-dot(ray,camera.up)/fh)
    if x<0.05*w or x>0.95*w or y<0.05*h or y>0.90*h then return nil end
    return x,y
end

-- Wrap by actual glyph widths, preserving UTF-8 characters and every non-formatting character.
-- English breaks prefer whitespace; Chinese/long unbroken words split between characters.
local function glyphs(text)
    local out={}
    for ch in text:gmatch("[^\128-\191][\128-\191]*") do out[#out+1]=ch end
    return out
end
local function textWidth(label,text,fontSize)
    if text=="" then return 0 end
    local ok,v=pcall(function() return label:GetStringWidth(text) end)
    if ok and number(v) and v>0 then return v end
    -- Only a fallback for older UI builds with unavailable measurement.
    local width=0
    for _,ch in ipairs(glyphs(text)) do width=width+(#ch>1 and fontSize or fontSize*0.62) end
    return width
end
local function wrapText(label,text,width,fs)
    local lines={}
    local function push(line) lines[#lines+1]=line end
    local function wrapParagraph(paragraph)
        local current=""
        for _,ch in ipairs(glyphs(paragraph)) do
            local candidate=current..ch
            if current~="" and textWidth(label,candidate,fs)>width then
                -- Keep whitespace with the text instead of silently discarding it.
                local lastSpace=current:match("^.*()%s")
                if lastSpace and lastSpace>1 and lastSpace<#current then
                    push(current:sub(1,lastSpace))
                    current=current:sub(lastSpace+1)..ch
                    if textWidth(label,current,fs)>width then
                        local tail=current:sub(1,#current-#ch)
                        if tail~="" then push(tail) end
                        current=ch
                    end
                else
                    push(current)
                    current=ch
                end
            else current=candidate end
        end
        push(current)
    end
    text=text:gsub("\r\n","\n"):gsub("\r","\n")
    for row in (text.."\n"):gmatch("(.-)\n") do wrapParagraph(row) end
    if #lines==0 then lines[1]="" end
    return lines
end
local function measureLineHeight(label,fs,limit)
    label:SetHeight(limit)
    label:SetText("Aa 中")
    local actual=label:GetTextHeight()
    return math.ceil(math.max(fs*1.45,(number(actual) and actual or fs)+4))
end
local function pageTime(text,s)
    return clamp(1.5+countChars(text)/s.readingSpeed,s.minTime,math.max(s.minTime,s.maxTime))
end
local function createLayout(c,m,w,h)
    local s=A.saved
    local fs=s.fontSize
    local nameText=s.showName and m.speaker or ""
    local nameFs=math.max(14,fs-5)
    c.name:SetFont("$(BOLD_FONT)|"..nameFs.."|soft-shadow-thin")
    c.body:SetFont("$(MEDIUM_FONT)|"..fs.."|soft-shadow-thin")
    -- A configurable preferred width. Adaptive mode grows for long text and shrinks short bubbles.
    local maxW=math.max(120,math.min(w-24,w*0.84))
    local preferred=math.min(s.width,maxW)
    local width=preferred
    if s.adaptiveWidth then
        local longest=0
        for row in (m.text.."\n"):gmatch("(.-)\n") do
            longest=math.max(longest,textWidth(c.body,row,fs))
        end
        local target=math.min(maxW,math.max(preferred,math.min(w*0.70,preferred*1.6)))
        local minW=math.min(maxW,200)
        width=clamp(math.max(longest+32,textWidth(c.name,nameText,nameFs)+32),minW,target)
    end
    width=math.floor(width+0.5)
    local inner=math.max(48,width-24)
    -- Explicit wrapping adds a small safety margin for shadows and layout rounding.
    local lines=wrapText(c.body,m.text,inner-8,fs)
    c.name:SetWidth(inner)
    c.body:SetWidth(inner)
    local nameLine=measureLineHeight(c.name,nameFs,h)
    local bodyLine=measureLineHeight(c.body,fs,h)
    local nameH=nameText~="" and nameLine+4 or 0
    local pageH=bodyLine
    local maxH=math.max(bodyLine+nameH+pageH+20,math.min(h-24,h*0.80))
    local maxLines=math.max(1,math.floor((maxH-nameH-pageH-16)/bodyLine))
    local pages={}
    for i=1,#lines,maxLines do
        local chunk={}
        for j=i,math.min(i+maxLines-1,#lines) do chunk[#chunk+1]=lines[j] end
        pages[#pages+1]={text=table.concat(chunk,"\n"),lines=#chunk}
    end
    return {width=width,inner=inner,nameH=nameH,nameText=nameText,nameFs=nameFs,bodyLine=bodyLine,pages=pages}
end
local function size(c,m,w,h)
    local s=A.saved
    local layoutKey=table.concat({w,h,s.width,s.fontSize,tostring(s.adaptiveWidth),tostring(s.showName)},"/")
    if not m.layout or m.layoutKey~=layoutKey then
        m.layout=createLayout(c,m,w,h)
        c.signature=nil
        m.layoutKey=layoutKey
        m.page=1
        m.remaining=pageTime(m.layout.pages[1].text,s)
        m.lastVisible=nil
    end
    local l=m.layout
    local page=l.pages[m.page]
    local pageNote=#l.pages>1 and ("\n"..m.page.." / "..#l.pages) or ""
    local nameText=l.nameText
    local sig=table.concat({page.text,pageNote,nameText,l.width,s.fontSize,h,s.opacity,tostring(s.showBackground),
        unpack(s.textColor)},"\030")..table.concat(s.nameColor,",")
    if c.signature==sig then return c.width,c.height end
    c.signature=sig
    c.width=l.width
    c.name:SetFont("$(BOLD_FONT)|"..l.nameFs.."|soft-shadow-thin")
    c.body:SetFont("$(MEDIUM_FONT)|"..s.fontSize.."|soft-shadow-thin")
    c.name:SetWidth(l.inner)
    c.name:SetText(nameText)
    c.name:SetColor(s.nameColor[1],s.nameColor[2],s.nameColor[3],1)
    c.name:SetHidden(nameText=="")
    c.name:SetHeight(math.max(1,l.nameH))
    c.body:ClearAnchors()
    c.body:SetAnchor(TOPLEFT,c.root,TOPLEFT,12,8+l.nameH)
    c.body:SetWidth(l.inner)
    -- Reset the previous height before measurement. No fixed old height can clip the new page.
    c.body:SetHeight(h)
    c.body:SetText(page.text..pageNote)
    c.body:SetColor(s.textColor[1],s.textColor[2],s.textColor[3],1)
    local measured=c.body:GetTextHeight()
    local textH=math.ceil(math.max(l.bodyLine*(page.lines+(pageNote~="" and 1 or 0)),
        (number(measured) and measured or 0)+6))
    c.body:SetHeight(textH)
    c.height=math.ceil(16+l.nameH+textH)
    c.root:SetDimensions(c.width,c.height)
    c.bg:SetHidden(not s.showBackground)
    c.bg:SetCenterColor(0.035,0.047,0.065,s.opacity/100)
    c.bg:SetEdgeColor(0.58,0.63,0.67,math.min(1,s.opacity/100+0.1))
    return c.width,c.height
end
local function place(c,x,y,w,h,centered)
    x=clamp(x-c.width/2,8,math.max(8,w-c.width-8))
    y=clamp(y-(centered and c.height/2 or c.height),8,math.max(8,h-c.height-8))
    c.root:ClearAnchors()
    c.root:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
    return {x=x,y=y,w=c.width,h=c.height}
end
local function overlap(a,b)
    return a.x<b.x+b.w+6 and b.x<a.x+a.w+6 and a.y<b.y+b.h+6 and b.y<a.y+a.h+6
end
local function collides(rect,positions)
    for _,old in ipairs(positions) do if overlap(rect,old) then return true end end
    return false
end
local function pauseAll(list)
    for _,m in ipairs(list) do m.lastVisible=nil end
end
local function advance(m,t,s)
    if not m.layout or not m.remaining then return false end
    if m.lastVisible then m.remaining=m.remaining-math.max(0,math.min(1,t-m.lastVisible)) end
    m.lastVisible=nil
    if m.remaining>0 then return false end
    if m.page<#m.layout.pages then
        m.page=m.page+1
        m.remaining=pageTime(m.layout.pages[m.page].text,s)
        return false
    end
    return true
end
function A:Update()
    if not self.saved or not self.controls[1] or not self.saved.enabled then return end
    if self.editing then pauseAll(self.messages); return end
    local t=now()
    for key,seen in pairs(self.recent) do if t-seen.time>6 then self.recent[key]=nil end end
    for i=#self.messages,1,-1 do
        local m=self.messages[i]
        if not allowedType(m.kind) or i>self.saved.maxBubbles then table.remove(self.messages,i)
        elseif advance(m,t,self.saved) then
            if m.followups and #m.followups>0 then
                local nextMessage=table.remove(m.followups,1)
                nextMessage.followups=m.followups
                self.messages[i]=nextMessage
            else table.remove(self.messages,i) end
        end
    end
    if self.preview and self.preview.expires<=t then self.preview=nil end
    local preview=self.preview
    if preview then pauseAll(self.messages) end
    local scene=showScene()
    if not scene and not preview then
        pauseAll(self.messages)
        for _,c in ipairs(self.controls) do c.root:SetHidden(true) end
        return
    end
    local w,h=GuiRoot:GetDimensions()
    if not number(w) or not number(h) or w<100 or h<100 then return end
    local list=preview and {preview} or self.messages
    local camera
    if #list>0 and not preview and self.saved.mode=="smart" then camera=self:Camera() end
    local positions={}
    local fixedX=w*self.saved.fallbackX/100
    local fixedY=h*self.saved.fallbackY/100
    local upper,lower
    for i,c in ipairs(self.controls) do
        local m=list[i]
        local shown=false
        if m then
            size(c,m,w,h)
            local x,y,mode
            if not preview and self.saved.mode~="screen" and not isPvp() then
                local tag,kind=findTag(m.key)
                if tag and allowedType(kind) then
                    if self.saved.mode=="smart" then
                        x,y=self:Project(tag,camera,w,h)
                        if x then mode="world" end
                    end
                    if not x and (self.saved.approximate or self.saved.mode=="reticle") and matches("reticleover",m.key) then
                        x,y=w/2,h/2-self.saved.reticleOffset
                        mode="reticle"
                    end
                end
            end
            if x then
                local rect=place(c,x,y,w,h)
                if not collides(rect,positions) then positions[#positions+1]=rect; shown=true end
            end
            if not shown and (self.saved.fallback or self.saved.mode=="screen" or preview) then
                local rect
                -- The newest fixed bubble is centered at the saved drag position.
                -- Older bubbles are stacked above or below only if there is room.
                if not upper then
                    rect=place(c,fixedX,fixedY,w,h,true)
                    if not collides(rect,positions) then shown=true
                    else
                        upper=rect.y-10
                        lower=rect.y+rect.h+10
                    end
                end
                if not shown and upper then
                    local cy=upper-c.height/2
                    if cy-c.height/2>=8 then
                        rect=place(c,fixedX,cy,w,h,true)
                        if not collides(rect,positions) then shown=true end
                    end
                    if not shown and lower+c.height<=h-8 then
                        rect=place(c,fixedX,lower+c.height/2,w,h,true)
                        if not collides(rect,positions) then shown=true end
                    end
                end
                if shown then
                    mode="screen"
                    positions[#positions+1]=rect
                    upper=math.min(upper or rect.y,rect.y)-10
                    lower=math.max(lower or (rect.y+rect.h),rect.y+rect.h)+10
                end
            end
            if shown then
                if m.lastMode~=mode then
                    if not preview then self.stats[mode]=(self.stats[mode] or 0)+1 end
                    m.lastMode=mode
                end
                local left=preview and m.expires-t or m.remaining
                local alpha=self.saved.fade and clamp(left/0.7,0,1) or 1
                c.root:SetAlpha(alpha)
                if not preview then m.lastVisible=t end
            end
        end
        c.root:SetHidden(not shown)
    end
end

-- Separate movable editing overlay: ordinary subtitles remain mouse-transparent.
-- Dragging saves the CENTER of the sample bubble in normalized screen coordinates.
local function editSample()
    return {speaker=L("CZ NPC字幕助手 · 拖动此框"),key="",text=L("用鼠标拖动字幕到你喜欢的位置。完成后点击锁定位置。"),
        kind="npc",page=1}
end
function A:SaveEditorPosition()
    if not self.editor or not self.editing then return end
    local c=self.editor
    local w,h=GuiRoot:GetDimensions()
    local x,y=c.root:GetLeft(),c.root:GetTop()
    if number(w) and number(h) and w>0 and h>0 and number(x) and number(y) then
        self.saved.fallbackX=clamp((x+c.width/2)/w*100,0,100)
        self.saved.fallbackY=clamp((y+c.height/2)/h*100,0,100)
    end
end
function A:LayoutEditor()
    if not self.editor or not self.editing then return end
    local c=self.editor
    local w,h=GuiRoot:GetDimensions()
    c.sample.layout=nil
    c.signature=nil
    size(c,c.sample,w,h)
    c.root:SetDimensions(c.width,c.height+38)
    c.lock:ClearAnchors()
    c.lock:SetAnchor(TOPLEFT,c.root,TOPLEFT,(c.width-150)/2,c.height+2)
    c.bg:SetHidden(false)
    c.bg:SetEdgeColor(0.40,0.83,1,1)
    c.root:ClearAnchors()
    local x=clamp(w*self.saved.fallbackX/100-c.width/2,8,math.max(8,w-c.width-8))
    local y=clamp(h*self.saved.fallbackY/100-c.height/2,8,math.max(8,h-c.height-46))
    c.root:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
    c.root:SetAlpha(1)
    c.root:SetHidden(false)
end
function A:BeginEdit()
    if not self.saved then return end
    if self.editing then self:EndEdit(); return end
    self.preview=nil
    self.saved.mode="screen" -- drag position is for fixed-screen subtitles
    self.editing=true
    pauseAll(self.messages)
    for _,c in ipairs(self.controls) do c.root:SetHidden(true) end
    if not self.editor then
        local c=newBubble("Editor")
        c.root:SetMouseEnabled(true)
        c.root:SetMovable(true)
        c.root:SetClampedToScreen(true)
        c.root:SetHandler("OnMoveStop",function() A:SaveEditorPosition() end)
        c.sample=editSample()
        local b=WINDOW_MANAGER:CreateControlFromVirtual("CZNPCPositionLock",c.root,"ZO_DefaultButton")
        b:SetDimensions(150,30)
        b:SetText(L("保存并锁定"))
        b:SetHandler("OnClicked",function() A:EndEdit() end)
        c.lock=b
        self.editor=c
    end
    self:LayoutEditor()
    message(L("拖动带蓝色边框的字幕框，完成后点击保存并锁定。"))
end
function A:EndEdit()
    if not self.editing then return end
    self:SaveEditorPosition()
    self.editing=false
    self.editor.root:SetHidden(true)
    message(L("字幕位置已保存。"))
    if self.saved.enabled then self:Preview() end
end
function A:Center(axis)
    if axis=="x" then self.saved.fallbackX=50
    elseif axis=="y" then self.saved.fallbackY=50
    else self.saved.fallbackX=50; self.saved.fallbackY=50 end
    if self.editing then self:LayoutEditor()
    elseif self.saved.enabled then self:Preview() end
end

function A:Preview()
    if not self.saved.enabled then message(L("请先开启 NPC 字幕。")); return end
    if self.editing then self:LayoutEditor(); return end
    local t=now()
    self.preview={speaker=L("字幕预览 · 固定位置"),key="",text=L("欢迎来到泰姆瑞尔！这里是 NPC 对话字幕的显示效果。较长的文字将自动换行，字幕框会自动调整高度。"),
        created=t,expires=t+8,kind="npc",page=1}
    self:Update()
end
function A:Status()
    message(L("当前：")..(self.saved.enabled and L("已开启") or L("已关闭"))..
        L(" | 收到对白 ")..self.stats.received..L(" | 头顶定位 ")..self.stats.world..
        L(" | 准星气泡 ")..self.stats.reticle..L(" | 固定字幕 ")..self.stats.screen)
end
local function onChatter(event)
    if not A.saved or not A.saved.interactive then return end
    local speaker=safe("GetUnitName","interact")
    if not speaker or speaker=="" then speaker=safe("GetUnitName","reticleover") end
    local text=safe("GetChatterGreeting")
    A:Receive("dialogue",nil,speaker,text)
end
local function onConversation(event,text)
    if not A.saved or not A.saved.interactive then return end
    local speaker=safe("GetUnitName","interact")
    if not speaker or speaker=="" then speaker=safe("GetUnitName","reticleover") end
    A:Receive("dialogue",nil,speaker,text)
end

-- Migrate settings from the old RX addon only when no CZ settings exist.
-- For an existing installation, copy SavedVariables/RXNPCSubtitles.lua
-- to SavedVariables/CZNPCSubtitles.lua before starting the game.
local function migrateSavedVariables()
    local old = _G["RXNPCSubtitles_Saved"]
    local current = _G["CZNPCSubtitles_Saved"]
    if type(old) == "table" and next(old) ~= nil and
        (type(current) ~= "table" or next(current) == nil) then
        local function clone(t)
            local out = {}
            for k, v in pairs(t) do
                out[k] = type(v) == "table" and clone(v) or v
            end
            return out
        end
        _G["CZNPCSubtitles_Saved"] = clone(old)
    end
end

local function init(_,name)
    if name~=A.name then return end
    EVENT_MANAGER:UnregisterForEvent(A.name,EVENT_ADD_ON_LOADED)
    migrateSavedVariables()
    A.saved=ZO_SavedVars:NewAccountWide("CZNPCSubtitles_Saved",1,nil,A.defaults,GetWorldName())
    A:InitLocale()
    -- Retain the previous subtitle position migration for older settings.
    if A.saved.positionVersion~=2 then
        A.saved.fallbackX=clamp(tonumber(A.saved.fallbackX) or 50,0,100)
        -- Previous Y was the bottom edge; center the typical subtitle at a similar height.
        A.saved.fallbackY=clamp((tonumber(A.saved.fallbackY) or 77)-4,0,100)
        A.saved.positionVersion=2
    end
    A:EnsureUI()
    if A.RegisterSettings then A:RegisterSettings() end
    EVENT_MANAGER:RegisterForEvent(A.name.."_Active",EVENT_PLAYER_ACTIVATED,function() A.active=true; A:Clear() end)
    if EVENT_PLAYER_DEACTIVATED then
        EVENT_MANAGER:RegisterForEvent(A.name.."_Inactive",EVENT_PLAYER_DEACTIVATED,function() A.active=false; A:Clear() end)
    end
    if EVENT_CHAT_MESSAGE_CHANNEL then
        EVENT_MANAGER:RegisterForEvent(A.name.."_NPCChat",EVENT_CHAT_MESSAGE_CHANNEL,function(_,channel,speaker,text)
            A:Receive("chat",channel,speaker,text)
        end)
    end
    if EVENT_SHOW_SUBTITLE then
        EVENT_MANAGER:RegisterForEvent(A.name.."_Subtitle",EVENT_SHOW_SUBTITLE,function(_,channel,speaker,text)
            A:Receive("subtitle",channel,speaker,text)
        end)
    end
    if EVENT_CHATTER_BEGIN then EVENT_MANAGER:RegisterForEvent(A.name.."_Chatter",EVENT_CHATTER_BEGIN,onChatter) end
    if EVENT_CONVERSATION_UPDATED then EVENT_MANAGER:RegisterForEvent(A.name.."_Conversation",EVENT_CONVERSATION_UPDATED,onConversation) end
    EVENT_MANAGER:RegisterForUpdate(A.name.."_Display",40,function() A:Update() end)
    local function slash(args)
        local arg=trim(args):lower()
        if arg=="on" then A:SetEnabled(true); message(L("已开启"))
        elseif arg=="off" then A:SetEnabled(false); message(L("已关闭"))
        elseif arg=="toggle" then A:SetEnabled(not A.saved.enabled); A:Status()
        elseif arg=="preview" then A:Preview()
        elseif arg=="move" then A:BeginEdit()
        elseif arg=="lock" then A:EndEdit()
        elseif arg=="center" then A:Center()
        elseif arg=="centerx" then A:Center("x")
        elseif arg=="centery" then A:Center("y")
        elseif arg=="status" then A:Status()
        elseif arg=="clear" then A:Clear()
        elseif arg=="screen" or arg=="smart" or arg=="reticle" then
            A.saved.mode=arg; A:Refresh(); message(L("模式已切换：")..L(({smart="智能头顶定位（实验）",reticle="准星上方气泡",screen="固定屏幕字幕"})[arg]))
        elseif arg=="" or arg=="settings" then
            if A.OpenSettings then A:OpenSettings() else message(L("请安装 LibAddonMenu-2.0；/cznpc on|off|toggle|move|lock|preview|status")) end
        else message(L("命令：/cznpc [on|off|toggle|move|lock|center|smart|reticle|screen|preview|status|clear]")) end
    end
    SLASH_COMMANDS["/cznpc"]=slash
    SLASH_COMMANDS["/rxnpc"]=slash -- legacy alias
end
EVENT_MANAGER:RegisterForEvent(A.name,EVENT_ADD_ON_LOADED,init)
