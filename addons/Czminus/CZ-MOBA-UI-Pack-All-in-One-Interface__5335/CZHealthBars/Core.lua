CZHealthBars={}
local A=CZHealthBars
local WM,EM=WINDOW_MANAGER,EVENT_MANAGER
local NAME,UPDATE="CZHealthBars","CZHealthBarsFrame"
A.version="1.0.10"
A.defaults={enabled=true,theme="rift",language="auto",width=190,scale=100,opacity=100,
    headHeight=235,mountExtra=110,offsetX=0,offsetY=0,fallback=false,fixedX=0,fixedY=-210,
    combatOnly=false,hideDead=true,showCP=true,showMana=true,showStamina=true,
    grid=true,gridStep="1000",damageTrail=true,showShield=true,showTrauma=true,traumaStyle="grey",showTraumaBorder=true,showTraumaAmount=false,staminaColor="gold",
    groupEnabled=true,groupWidth=190,groupScale=100,groupHeadHeight=235,groupRange=30,groupResources=true,groupNativeMode="auto"}
A.themes={
    rift={en="Rift (MOBA inspired)",zh="峡谷（MOBA 致敬）",
       hp={.20,.76,.23},hpBottom={.07,.43,.13},mp={.17,.52,.88},mpBottom={.06,.25,.57},
       sp={.91,.73,.22},spBottom={.57,.35,.06},metal={.48,.42,.27},badge={.055,.065,.07}},
    native={en="ESO original (no overlay)",zh="ESO 经典（关闭覆盖）",native=true}
}
A.themeOrder={"rift","native"}
-- Original interface palettes inspired by MOBA grey-health visual language.
-- These are cosmetic colors, not the recoverable-health mechanic itself.
A.traumaStyles={
    grey={en="Grey health (MOBA inspired)",zh="灰色生命值（MOBA 致敬）",
        top={.52,.53,.53},bottom={.30,.31,.31},edge={.70,.71,.70},text={.84,.85,.84}},
    blue={en="Blue-gray (ESO inspired)",zh="蓝灰色（上一版）",
        top={.67,.83,.85},bottom={.34,.48,.53},edge={.85,.94,.95},text={.79,.94,.95}}
}
A.traumaStyleOrder={"grey","blue"}
function A.traumaStyle() return A.traumaStyles[A.sv.traumaStyle] or A.traumaStyles.grey end
A.types={COMBAT_MECHANIC_FLAGS_HEALTH,COMBAT_MECHANIC_FLAGS_MAGICKA,COMBAT_MECHANIC_FLAGS_STAMINA}
A.power={}
local function clamp(v,lo,hi) return math.max(lo,math.min(hi,v)) end
A.clamp=clamp
function A.tr(en,zh) return A.language=="zh" and zh or en end
function A.theme() return A.themes[A.sv.theme] or A.themes.rift end
function A.setPower(kind,current,maxValue,effective)
    -- Match the native status-bar denominator (max, not effectiveMax).
    local m=maxValue
    if type(current)~="number" or type(m)~="number" or m<=0 then A.power[kind]=nil;return end
    A.power[kind]={current=clamp(current,0,m),max=m}
end
function A.readPower()
    for i,kind in ipairs(A.types) do A.setPower(i,GetUnitPower("player",kind)) end
    local cp=GetPlayerChampionPointsEarned()
    local lv=GetUnitLevel("player")
    A.level=lv>=50 and cp>0 and tostring(cp) or tostring(lv)
end
function A.updateOwnShield(now)
    if IsUnitDead("player") then A.shield=0;A.trauma=0;return end
    A.shield=A.sv.showShield and A.Shield.get("player","player",now) or 0
    A.trauma=A.sv.showTrauma and A.Trauma.get("player","player",now) or 0
end
-- Same-row proportional shield. The true maximum HP remains unchanged;
-- only the visual display scale expands when current HP + shield exceeds
-- the normal pool. At full HP, HP and shield share the same fixed width.
function A.shieldGeometry(hp,maxValue,shield)
    if type(hp)~="number" or hp~=hp or type(maxValue)~="number" or maxValue~=maxValue or maxValue<=0 then return 0,0,0 end
    local health=clamp(hp,0,maxValue)
    if type(shield)~="number" or shield~=shield or shield<=0 or shield>1e12 then shield=0 end
    local visualMax=math.max(maxValue,health+shield)
    return health/visualMax,shield/visualMax,visualMax
end
local function rectangle(parent,layer,level)
    local c=WM:CreateControl(nil,parent,CT_TEXTURE)
    c:SetMouseEnabled(false);c:SetTexture("CZHealthBars/Textures/White.dds");c:SetDrawLayer(layer or DL_CONTROLS);c:SetDrawLevel(level or 0)
    return c
end
local function place(c,parent,x,y,w,h)
    c:ClearAnchors();c:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y);c:SetDimensions(math.max(.01,w),math.max(.01,h))
end
local function flat(c,r,g,b,a) c:SetColor(r,g,b,a or 1) end
local function paint(c,side,top,bottom)
    c:SetColor(1,1,1,1)
    c:SetGradientColors(side,top[1],top[2],top[3],1,bottom[1],bottom[2],bottom[3],1)
end
local function makeBar(parent)
    local b={}
    b.shadow=rectangle(parent,DL_BACKGROUND,0)
    b.frame=rectangle(parent,DL_BACKGROUND,1)
    b.inner=rectangle(parent,DL_BACKGROUND,2)
    b.empty=rectangle(parent,DL_CONTROLS,0)
    b.trail=rectangle(parent,DL_CONTROLS,1)
    b.fill=rectangle(parent,DL_CONTROLS,2)
    b.gloss=rectangle(parent,DL_CONTROLS,3)
    flat(b.shadow,.02,.025,.026,.85);flat(b.frame,.32,.29,.21,.96)
    flat(b.inner,.018,.022,.024,1);flat(b.empty,.055,.07,.07,.96)
    flat(b.trail,.89,.48,.12,.95);flat(b.gloss,1,1,1,.17)
    return b
end
local function hideBar(b,hide)
    for _, key in ipairs({"shadow","frame","inner","empty","trail","fill","gloss"}) do b[key]:SetHidden(hide) end
end
function A.makeWidget(parent)
    local g={root=parent,bars={},ticks={}}
    parent:SetMouseEnabled(false)
    for i=1,3 do g.bars[i]=makeBar(parent) end
    g.badgeShadow=rectangle(parent,DL_BACKGROUND,1)
    g.badgeBorder=rectangle(parent,DL_BACKGROUND,2)
    g.badge=rectangle(parent,DL_CONTROLS,0)
    g.badgeGloss=rectangle(parent,DL_CONTROLS,1)
    g.badgeLabel=WM:CreateControl(nil,parent,CT_LABEL)
    g.badgeLabel:SetDrawLayer(DL_TEXT);g.badgeLabel:SetDrawLevel(5);g.badgeLabel:SetMouseEnabled(false)
    g.badgeLabel:SetFont("ZoFontGameBold");g.badgeLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    g.badgeLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER);g.badgeLabel:SetColor(.93,.91,.80,1)
    -- One full-height gray-white fill, immediately after the actual HP.
    -- No upper ribbon or second shield row.
    g.shieldFill=rectangle(parent,DL_CONTROLS,4);g.shieldFill:SetHidden(true)
    paint(g.shieldFill,ORIENTATION_VERTICAL,{.98,.99,1},{.72,.76,.80})
    g.shieldEdge=rectangle(parent,DL_CONTROLS,5);g.shieldEdge:SetHidden(true);flat(g.shieldEdge,1,1,1,.8)
    -- Trauma replaces part of the visible HP color, never adds HP or consumes white shield.
    g.traumaFill=rectangle(parent,DL_CONTROLS,4);g.traumaFill:SetHidden(true)
    g.traumaEdge=rectangle(parent,DL_CONTROLS,5);g.traumaEdge:SetHidden(true)
    -- Pixel-aligned, inward red border. Above the dividers at the outer
    -- edge only; the original black grid remains visible in the interior.
    g.traumaBorder={}
    for i=1,4 do
        local c=rectangle(parent,DL_CONTROLS,7);c:SetHidden(true)
        c:SetPixelRoundingEnabled(true);flat(c,.87,.23,.20,.95)
        g.traumaBorder[i]=c
    end
    g.traumaAmount=WM:CreateControl(nil,parent,CT_LABEL)
    g.traumaAmount:SetDrawLayer(DL_TEXT);g.traumaAmount:SetDrawLevel(6)
    g.traumaAmount:SetMouseEnabled(false);g.traumaAmount:SetFont("ZoFontGameSmall")
    g.traumaAmount:SetHorizontalAlignment(TEXT_ALIGN_RIGHT);g.traumaAmount:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    g.traumaAmount:SetHidden(true)
    -- Grow the pool only if fixed-value dividers actually need it.
    return g
end
function A.gridUnit(_,_,mode)
    local fixed=tonumber(mode)
    if fixed==1000 or fixed==2000 or fixed==5000 or fixed==10000 then return fixed end
    return 1000
end
-- Native UI units are scaled to physical pixels by GetUIGlobalScale.
-- Snap the top-left of moving widgets to that grid, then place their
-- dividers in the same grid after applying widget scale. A black divider
-- is at least one physical pixel, even at low/custom UI scales.
function A.globalPixelScale()
    local scale=GetUIGlobalScale()
    if type(scale)~="number" or scale~=scale or scale<.1 or scale>10 then return 1 end
    return scale
end
local function snap(v,scale)
    return math.floor(v*scale+.5)/scale
end
function A.pixelAnchor(g,x,y,localScale)
    local global=A.globalPixelScale()
    return snap(x-g.width*localScale/2,global),snap(y-g.height*localScale,global)
end
function A.pixelTick(bar,portion,spacing,pixelScale,major)
    local x=snap(bar.x+bar.w*portion,pixelScale)
    local y=snap(bar.y,pixelScale)
    local widthPx=major and spacing*pixelScale>=3 and 2 or 1
    local heightPx=math.max(1,math.floor(bar.h*(major and 1 or .79)*pixelScale+.5))
    return x,y,widthPx/pixelScale,heightPx/pixelScale
end
local MAX_TICKS=256
local function tickControl(g,i)
    if not g.ticks[i] then
        local c=rectangle(g.root,DL_CONTROLS,6)
        c:SetPixelRoundingEnabled(true);c:SetHidden(true);g.ticks[i]=c
    end
    return g.ticks[i]
end
function A.layout(g,previewWidth)
    local sv,t=A.sv,A.theme()
    local ts=A.traumaStyle()
    paint(g.traumaFill,ORIENTATION_VERTICAL,ts.top,ts.bottom)
    flat(g.traumaEdge,ts.edge[1],ts.edge[2],ts.edge[3],.85)
    g.traumaAmount:SetColor(ts.text[1],ts.text[2],ts.text[3],1)
    local w=previewWidth or (g.group and sv.groupWidth or sv.width)
    local showBadge=sv.showCP and (not g.group or g.hasLevel)
    local showMana=sv.showMana and (not g.group or g.hasMana)
    local showStamina=sv.showStamina and (not g.group or g.hasStamina)
    local badgeWidth=showBadge and 42 or 0
    local x=badgeWidth>0 and badgeWidth+3 or 0
    local hHP,hMP,hSP=17,6,6
    local labelH=sv.showTrauma and sv.showTraumaAmount and 16 or 0
    local y=labelH
    local barHeight=hHP+(showMana and hMP+2 or 0)+(showStamina and hSP+2 or 0)
    g.width=w+x;g.height=barHeight+labelH
    place(g.traumaAmount,g.root,x,0,w,labelH>0 and labelH or 1)
    g.root:SetDimensions(g.width,g.height)
    g.root:SetAlpha(sv.opacity/100)
    local colors={{t.hp,t.hpBottom},{t.mp,t.mpBottom},{t.sp,t.spBottom}}
    if g.group then colors[1]={{.20,.67,.96},{.055,.31,.66}};colors[2]={{.34,.81,.98},{.09,.40,.71}} end
    if sv.staminaColor=="green" then colors[3]={{.62,.87,.31},{.29,.54,.10}} end
    for i,b in ipairs(g.bars) do
        local active=i==1 or (i==2 and showMana) or (i==3 and showStamina)
        hideBar(b,not active)
        if active then
            local hh=i==1 and hHP or (i==2 and hMP or hSP)
            place(b.shadow,g.root,x-1,y+1,w+3,hh+2)
            place(b.frame,g.root,x,y,w,hh);flat(b.frame,t.metal[1],t.metal[2],t.metal[3],.95)
            place(b.inner,g.root,x+1,y+1,w-2,hh-2)
            place(b.empty,g.root,x+2,y+2,w-4,hh-4)
            paint(b.fill,ORIENTATION_VERTICAL,colors[i][1],colors[i][2])
            b.x=x+2;b.y=y+2;b.w=w-4;b.h=hh-4;b.active=true
            b.lastRatio=nil;b.lastTrail=nil;b.trailAmount=nil;b.trailUntil=nil;b.lastHealth=nil;b.lastMax=nil
            y=y+hh+2
        else b.active=false end
    end
    for _,bar in ipairs({g.badgeShadow,g.badgeBorder,g.badge,g.badgeGloss,g.badgeLabel}) do bar:SetHidden(not showBadge) end
    if showBadge then
        local hh=barHeight
        place(g.badgeShadow,g.root,-1,labelH+1,badgeWidth+2,hh+2);flat(g.badgeShadow,.008,.012,.014,.9)
        place(g.badgeBorder,g.root,0,labelH,badgeWidth,hh);flat(g.badgeBorder,t.metal[1],t.metal[2],t.metal[3],1)
        place(g.badge,g.root,2,labelH+2,badgeWidth-4,hh-4);flat(g.badge,t.badge[1],t.badge[2],t.badge[3],1)
        place(g.badgeGloss,g.root,3,labelH+3,badgeWidth-6,1);flat(g.badgeGloss,.78,.70,.43,.45)
        place(g.badgeLabel,g.root,0,labelH,badgeWidth,hh)
    end
    g.gridMax=nil;g.gridScale=nil;g.lastBadge=nil;g.lastShield=nil;g.lastShieldHealth=nil;g.lastShieldMax=nil
    g.lastTrauma=nil;g.lastTraumaHealth=nil;g.lastTraumaText=nil;g.lastTraumaScale=nil;g.lastTraumaBorder=nil
    for _,c in ipairs({g.shieldFill,g.shieldEdge,g.traumaFill,g.traumaEdge,g.traumaAmount}) do c:SetHidden(true) end
    for _,c in ipairs(g.traumaBorder) do c:SetHidden(true) end
    for _,c in ipairs(g.ticks) do c:SetHidden(true) end
end
local function fill(b,c,ratio)
    if ratio<=0 then c:SetHidden(true);return end
    c:SetHidden(false)
    place(c,b.parent,b.x,b.y,b.w*ratio,b.h)
end
-- Only the right-hand part of the *existing* HP is recolored. The white
-- shield and the actual HP extent retain their original proportions.
function A.traumaGeometry(trauma,visualMax,displayHealth,barWidth,pixelScale)
    if type(trauma)~="number" or trauma~=trauma or trauma<=0 or trauma>=1e12 or visualMax<=0 or displayHealth<=0 then return 0,displayHealth end
    local width=math.min(displayHealth,math.max(trauma/visualMax,1/(barWidth*pixelScale)))
    return width,displayHealth-width
end
-- Inward pixel rounding: no red pixel can extend into health, white
-- damage shield or the background. Extremely tiny segments have no room
-- for a complete physical pixel; preserve their gray fill without a frame.
function A.traumaBorderGeometry(x,y,w,h,scale)
    local x0,y0=math.ceil(x*scale-1e-7),math.ceil(y*scale-1e-7)
    local x1,y1=math.floor((x+w)*scale+1e-7),math.floor((y+h)*scale+1e-7)
    local bw,bh=x1-x0,y1-y0
    if bw<1 or bh<1 then return {} end
    local parts={{x0/scale,y0/scale,bw/scale,1/scale}}
    if bh>=2 then parts[2]={x0/scale,(y1-1)/scale,bw/scale,1/scale} end
    if bh>2 then
        parts[3]={x0/scale,(y0+1)/scale,1/scale,(bh-2)/scale}
        if bw>=2 then parts[4]={(x1-1)/scale,(y0+1)/scale,1/scale,(bh-2)/scale} end
    end
    return parts
end
function A.draw(g,powers,badge,now,shield,trauma)
    local sv=A.sv
    if g.lastBadge~=badge then g.badgeLabel:SetText(badge or "");g.lastBadge=badge end
    local hp=powers[1]
    local maxHP=hp and hp.max or 0
    local currentHP=hp and clamp(hp.current,0,maxHP) or 0
    local shieldValue=sv.showShield and shield or 0
    local healthRatio,shieldRatio,visualMax=A.shieldGeometry(currentHP,maxHP,shieldValue)
    -- Reserve one UI pixel for a nonzero but otherwise subpixel shield.
    -- It remains in the same row, and raw HP/shield quantities do not
    -- change. The only deviation is the unavoidable visual pixel floor.
    local barWidth=g.bars[1].w
    local displayShield=shieldRatio>0 and math.max(shieldRatio,1/barWidth) or 0
    local displayHealth=math.min(healthRatio,1-displayShield)
    for i,b in ipairs(g.bars) do
        if b.active then
            local p=powers[i]
            local ratio=i==1 and displayHealth or (p and clamp(p.current/p.max,0,1) or 0)
            b.parent=g.root
            -- Compare raw health values, not the compressed display
            -- ratio. Shield gain/loss must never create a false HP-damage
            -- afterimage. Keep the trail amount on the same scale as HP.
            if i==1 then
                if b.lastHealth~=currentHP or b.lastMax~=maxHP then
                    if sv.damageTrail and b.lastHealth and b.lastMax==maxHP and currentHP<b.lastHealth then
                        b.trailAmount=math.max(b.trailAmount or 0,b.lastHealth);b.trailUntil=now+180
                    else b.trailAmount=currentHP;b.trailUntil=now end
                    b.lastHealth,b.lastMax=currentHP,maxHP
                end
            end
            if b.lastRatio~=ratio then
                fill(b,b.fill,ratio)
                if ratio>0 then
                    b.gloss:SetHidden(false);place(b.gloss,g.root,b.x,b.y,b.w*ratio,1)
                else b.gloss:SetHidden(true) end
                b.lastRatio=ratio;b.lastTrail=nil
            end
            local trail=ratio
            if i==1 and sv.damageTrail and b.trailAmount and visualMax>0 then
                if now>(b.trailUntil or 0) then
                    b.trailAmount=math.max(currentHP,b.trailAmount-math.min(80,now-(b.lastTime or now))*.0013*maxHP)
                end
                trail=b.trailAmount>currentHP and clamp(b.trailAmount/visualMax,ratio,1) or ratio
            end
            local showTrail=trail>ratio+.0001 and trail or 0
            if b.lastTrail~=showTrail then
                fill(b,b.trail,showTrail);b.lastTrail=showTrail
            end
            b.lastTime=now
        end
    end
    local b=g.bars[1]
    if g.lastShield~=displayShield or g.lastShieldHealth~=displayHealth then
        if displayShield>0 then
            local sx=b.x+b.w*displayHealth
            local sw=b.w*displayShield
            -- Actual white share, full health-bar height, not a top strip.
            g.shieldFill:SetHidden(false);place(g.shieldFill,g.root,sx,b.y,sw,b.h)
            g.shieldEdge:SetHidden(false);place(g.shieldEdge,g.root,sx,b.y,sw,1)
        else g.shieldFill:SetHidden(true);g.shieldEdge:SetHidden(true) end
        g.lastShield,g.lastShieldHealth=displayShield,displayHealth
    end
    local traumaValue=sv.showTrauma and trauma or 0
    local pixelScale=A.globalPixelScale()*g.root:GetScale()
    local traumaRatio,traumaStart=A.traumaGeometry(traumaValue,visualMax,displayHealth,b.w,pixelScale)
    local borderEnabled=sv.showTraumaBorder and traumaRatio>0
    if g.lastTrauma~=traumaRatio or g.lastTraumaHealth~=traumaStart or g.lastTraumaScale~=pixelScale or g.lastTraumaBorder~=borderEnabled then
        if traumaRatio>0 then
            local tx=b.x+b.w*traumaStart
            local tw=b.w*traumaRatio
            g.traumaFill:SetHidden(false);place(g.traumaFill,g.root,tx,b.y,tw,b.h)
            g.traumaEdge:SetHidden(false);place(g.traumaEdge,g.root,tx,b.y,tw,math.min(b.h,1/pixelScale))
            local parts=borderEnabled and A.traumaBorderGeometry(tx,b.y,tw,b.h,pixelScale) or {}
            for i,c in ipairs(g.traumaBorder) do
                local p=parts[i]
                c:SetHidden(not p)
                if p then place(c,g.root,p[1],p[2],p[3],p[4]) end
            end
        else
            g.traumaFill:SetHidden(true);g.traumaEdge:SetHidden(true)
            for _,c in ipairs(g.traumaBorder) do c:SetHidden(true) end
        end
        g.lastTrauma,g.lastTraumaHealth,g.lastTraumaScale,g.lastTraumaBorder=traumaRatio,traumaStart,pixelScale,borderEnabled
    end
    local amountText=sv.showTraumaAmount and type(traumaValue)=="number" and traumaValue==traumaValue and traumaValue>0 and traumaValue<1e12
        and A.tr("Trauma ","重创 ")..tostring(math.floor(traumaValue+.5)) or ""
    if g.lastTraumaText~=amountText then
        g.traumaAmount:SetText(amountText);g.traumaAmount:SetHidden(amountText=="");g.lastTraumaText=amountText
    end
    local coloredRatio=math.min(1,healthRatio+shieldRatio)
    if sv.grid and visualMax>0 then
        local step=A.gridUnit(visualMax,b.w,sv.gridStep)
        local pixelScale=A.globalPixelScale()*g.root:GetScale()
        if g.gridMax~=visualMax or g.gridUnit~=step or g.gridScale~=pixelScale then
            local count=math.min(MAX_TICKS,math.max(0,math.ceil(visualMax/step)-1))
            for n=1,count do
                local c=tickControl(g,n)
                local portion=n*step/visualMax
                local major=n%5==0
                local spacing=b.w*step/visualMax
                local tx,ty,tw,th=A.pixelTick(b,portion,spacing,pixelScale,major)
                place(c,g.root,tx,ty,tw,th)
                flat(c,0,0,0,1)
            end
            for n=count+1,#g.ticks do g.ticks[n]:SetHidden(true) end
            g.gridCount=count;g.gridMax=visualMax;g.gridUnit=step;g.gridScale=pixelScale;g.gridRatio=nil
        end
        if g.gridRatio~=coloredRatio then
            for n=1,g.gridCount do g.ticks[n]:SetHidden(n*step/visualMax>=math.min(1,coloredRatio)) end
            g.gridRatio=coloredRatio
        end
    elseif g.gridMax~=0 then
        for _,c in ipairs(g.ticks) do c:SetHidden(true) end
        g.gridMax=0;g.gridRatio=nil
    end
end
local function showing()
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end
local function valid()
    local sv=A.sv
    return sv.enabled and not A.theme().native and A.activated and showing() and DoesUnitExist("player")
end
local function stop()
    if A.running then EM:UnregisterForUpdate(UPDATE);A.running=false end
    A.root:SetHidden(true)
    if A.Group then A.Group.hideAll() end
end
function A.tick()
    if not valid() then stop();return end
    local sv=A.sv
    local cameraFrame
    if A.Group then
        local ok,frame=pcall(A.Group.tick)
        if ok then cameraFrame=frame else
            -- Fail open for the original bars if a group-overlay API fails.
            A.Group.error=tostring(frame);A.Group.hideAll()
        end
    end
    if (sv.combatOnly and not IsUnitInCombat("player")) or (sv.hideDead and IsUnitDead("player")) then
        A.root:SetHidden(true);A.status="visibility filter";return
    end
    if not A.power[1] then A.root:SetHidden(true);A.status="no health data";return end
    local x,y,reason=A.Position.sample(cameraFrame)
    if not x then
        if not sv.fallback then A.root:SetHidden(true);A.status=reason;return end
        x,y=GuiRoot:GetWidth()/2+sv.fixedX,GuiRoot:GetHeight()/2+sv.fixedY
    else x=x+sv.offsetX;y=y+sv.offsetY end
    -- Anchor bottom-center just above the estimated head; avoid clipped edges.
    local s=sv.scale/100
    if x<A.widget.width*s/2 or x>GuiRoot:GetWidth()-A.widget.width*s/2 or y<A.widget.height*s or y>GuiRoot:GetHeight() then
        A.root:SetHidden(true);A.status="offscreen";return
    end
    local left,top=A.pixelAnchor(A.widget,x,y,s)
    if A.lastX~=left or A.lastY~=top then
        A.root:ClearAnchors();A.root:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,left,top)
        A.lastX,A.lastY=left,top
    end
    local now=GetFrameTimeMilliseconds()
    A.updateOwnShield(now)
    A.draw(A.widget,A.power,A.level,now,A.shield,A.trauma)
    A.root:SetHidden(false);A.status=reason or "head"
end
function A.refresh()
    if not A.theme().native then A.layout(A.widget);A.root:SetScale(A.sv.scale/100);A.lastX,A.lastY=nil,nil end
    if A.Group then A.Group.refresh() end
    if valid() then
        if not A.running then
            A.running=true;EM:RegisterForUpdate(UPDATE,16,A.tick)
        end
        A.tick()
    else stop() end
    if A.refreshPreview then A.refreshPreview() end
end
local function onLoaded(_,addon)
    if addon~=NAME then return end
    EM:UnregisterForEvent(NAME,EVENT_ADD_ON_LOADED)
    A.sv=ZO_SavedVars:NewAccountWide("CZHealthBars_Saved",1,nil,A.defaults,GetWorldName())
    if not A.themes[A.sv.theme] then A.sv.theme=A.defaults.theme end
    if A.sv.groupNativeMode~="auto" and A.sv.groupNativeMode~="complete" and A.sv.groupNativeMode~="off" then
        A.sv.groupNativeMode=A.defaults.groupNativeMode
    end
    if not A.traumaStyles[A.sv.traumaStyle] then A.sv.traumaStyle=A.defaults.traumaStyle end
    A.sv.gridStep=tostring(A.gridUnit(0,0,A.sv.gridStep))
    local lang=A.sv.language
    if lang=="auto" then lang=GetCVar("language.2"):lower() end
    A.language=lang:sub(1,2)=="zh" and "zh" or "en"
    A.root=WM:CreateTopLevelWindow("CZHealthBarsOverlay")
    A.root:SetDrawTier(DT_HIGH);A.root:SetDrawLayer(DL_CONTROLS);A.root:SetMouseEnabled(false);A.root:SetMovable(false);A.root:SetHidden(true)
    A.widget=A.makeWidget(A.root)
    A.initSettings()
    A.Group.init()
    EM:RegisterForEvent(NAME,EVENT_PLAYER_ACTIVATED,function() A.activated=true;A.Shield.reset();A.Trauma.reset();A.readPower();A.refresh() end)
    EM:RegisterForEvent(NAME,EVENT_PLAYER_DEACTIVATED,function() A.activated=false;A.shield=0;A.Shield.reset();A.Trauma.reset();stop();A.Group.reset() end)
    -- Power events are engine-filtered to this player and one pool per registration.
    for i,kind in ipairs(A.types) do
        local key=NAME.."Power"..i
        local idx=i
        EM:RegisterForEvent(key,EVENT_POWER_UPDATE,function(_,_,_,_,current,maxValue,effective)
            A.setPower(idx,current,maxValue,effective)
        end)
        EM:AddFilterForEvent(key,EVENT_POWER_UPDATE,REGISTER_FILTER_UNIT_TAG,"player")
        EM:AddFilterForEvent(key,EVENT_POWER_UPDATE,REGISTER_FILTER_POWER_TYPE,kind)
    end
    A.Shield.init();A.Trauma.init()
    EM:RegisterForEvent(NAME,EVENT_CHAMPION_POINT_UPDATE,function(_,unitTag) if unitTag=="player" then A.readPower() end end)
    EM:RegisterForEvent(NAME,EVENT_LEVEL_UPDATE,function(_,unitTag) if unitTag=="player" then A.readPower() end end)
    EM:RegisterForEvent(NAME,EVENT_SCREEN_RESIZED,function() if A.running then A.tick() end end)
    local function sceneChange()
        if A.activated then A.refresh() end
    end
    SCENE_MANAGER:GetScene("hud"):RegisterCallback("StateChange",sceneChange)
    SCENE_MANAGER:GetScene("hudui"):RegisterCallback("StateChange",sceneChange)
    SLASH_COMMANDS["/czhealth"]=function(arg)
        if arg=="status" then
            A.Group.status()
            A.Shield.status();A.Trauma.status()
            local g=A.widget
            d("CZ grid | interval="..tostring(A.sv.gridStep).." | ticks="..tostring(g.gridCount or 0)..
                " | pixelScale="..tostring(g.gridScale or "-"))
            d("CZ Health Bars "..A.version.." | "..tostring(A.status).." | CP/level="..tostring(A.level).." | HP="..tostring(A.power[1] and A.power[1].current or "-").." / "..tostring(A.power[1] and A.power[1].max or "-").." | shield="..tostring(A.shield or 0).." | trauma="..tostring(A.trauma or 0))
        elseif arg=="toggle" then A.sv.enabled=not A.sv.enabled;A.refresh()
        else A.openSettings() end
    end
end
EM:RegisterForEvent(NAME,EVENT_ADD_ON_LOADED,onLoaded)
