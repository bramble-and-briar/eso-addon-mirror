local runtime=GrilloGamepadRuntime
local S=runtime.Sets
local function resourceType(t)
    local r=t.rule
    if r.martial or r.ultimate then return end
    if r.power=="MAGICKA" then return COMBAT_MECHANIC_FLAGS_MAGICKA end
    if r.power=="STAMINA" then return COMBAT_MECHANIC_FLAGS_STAMINA end
    if r.power=="HIGHEST" then
        local _,mag=GetUnitPower("player",COMBAT_MECHANIC_FLAGS_MAGICKA)
        local _,sta=GetUnitPower("player",COMBAT_MECHANIC_FLAGS_STAMINA)
        if mag and sta then
            if mag>=sta then return COMBAT_MECHANIC_FLAGS_MAGICKA end
            return COMBAT_MECHANIC_FLAGS_STAMINA
        end
    end
end
local cfg
local function seconds(s)
    if s>=60 then return math.ceil(s/60).."m" end
    return s<3 and string.format("%.1f",s) or tostring(math.ceil(s))
end
local function setColor(state,inactive,resource)
    if inactive then return cfg.setInactive end
    if resource then return cfg.setResource end
    if state==3 then return cfg.setActive end
    if state==4 then return cfg.setCooldown end
    return cfg.setReady
end

local function setTextColor(label,c)
    label:SetColor(c.r,c.g,c.b,1)
end

local function secondaryText(tile,value,color,size,height)
    if tile.secondary~=value then
        tile.secondary=value
        tile.pill:SetHidden(value=="")
        if value~="" then runtime.NumberText(tile.cooldown,value) end
    end
    if value=="" then return end
    if tile.subColor~=color then
        setTextColor(tile.cooldown,color)
        tile.subColor=color
    end
    if tile.pillSize~=size then
        tile.pill:SetDimensions(math.max(36,math.floor(size*.82)),height)
        tile.pillSize=size
    end
end

local function resourceStatus(kind)
    local power,maximum=GetUnitPower("player",kind)
    if not maximum or maximum<=0 then return end
    local ratio=math.max(0,math.min(1,power/maximum))
    local amount=power>=1000 and string.format("%.1fk",power/1000) or tostring(power)
    return ratio,math.floor(100*ratio+.5).."%",amount
end


-- Each automatic slot keeps its index even if an adjacent set is pinned.
-- Both menu and renderer use the same bottom-center coordinates.
function S.GroupPosition(index)
    local c=S.cfg
    local step=(index-1)*(c.setSize+(c.setGap or 9))
    local dir=c.setDirection or 1
    local x=c.setX+(dir==3 and -step or dir==4 and step or 0)
    local y=c.setY+(dir==1 and -step or dir==2 and step or 0)
    return x,y
end

function S.Position(index,t)
    local pins=S.cfg.setPositions
    local key=tostring(t.id)
    local pin=pins and pins[key]
    if type(pin)=="table" and type(pin.x)=="number" and type(pin.y)=="number" then
        return pin.x,pin.y,true
    end
    local x,y=S.GroupPosition(index)
    if pin then
        local px,py
        if type(pin)=="table" then px,py=tonumber(pin.x),tonumber(pin.y) end
        if px or py then
            pin.x,pin.y=px or x,py or y
            return pin.x,pin.y,true
        end
        pins[key]=nil
    end
    return x,y,false
end

-- Move the secondary caption, never the icon, if another icon occupies its space.
local function placeCaption(tile,tiles,count,center,size,height)
    local side=0
    local x,y=tile.x,tile.y
    for i=1,count do
        local other=tiles[i]
        if other~=tile and math.abs(other.x-x)<size and other.y>y and other.y-size<y+height+4 then
            side=x<0 and -1 or 1
            local screenX=center:GetCenter()+x
            if screenX-GuiRoot:GetLeft()<size*1.5+6 then side=1
            elseif GuiRoot:GetLeft()+GuiRoot:GetWidth()-screenX<size*1.5+6 then side=-1 end
            break
        end
    end
    if tile.captionSide==side then return end
    tile.captionSide=side
    local pill=tile.pill
    pill:ClearAnchors()
    if side==0 then pill:SetAnchor(TOP,tile.box,BOTTOM,0,4)
    elseif side<0 then pill:SetAnchor(RIGHT,tile.box,LEFT,-4,0)
    else pill:SetAnchor(LEFT,tile.box,RIGHT,4,0) end
end

function S.Draw(now,center,tiles,makeTile,paint,concealed)
    cfg=S.cfg
    if concealed and cfg.showSets then
        -- Keep tracking procs without playing or queuing stale ready notices.
        for _,t in ipairs(S.list) do
            t.tile=nil
            local v=S.View(t,now)
            if t.rule.cd and v.ready and v.ready<=now then
                runtime.SetLight(t,nil,t.id,v.ready,true)
            end
        end
        for _,tile in ipairs(tiles) do
            if not tile.box:IsHidden() then
                tile.box:SetHidden(true)
                runtime.SetLight(tile,nil)
                runtime.SetPulse(tile.box,false)
            end
        end
        return
    end
    local back=GetActiveHotbarCategory()==HOTBAR_CATEGORY_BACKUP
    local size=cfg.setSize
    local pillHeight=math.max(18,math.floor(size*.36))
    local n=0
    if cfg.showSets then
        for _,t in ipairs(S.list) do
            local count=back and t.back or t.front
            local inactive=count<t.need
            n=n+1
            local state,value=2,""
            local activeLeft,ratio,extra,extraTint
            local v=S.View(t,now)
            local cd=v.ready and v.ready>now and v.ready-now or nil
            local resource=resourceType(t)
            local stacks=""
            if resource then
                local pct,amount
                ratio,pct,amount=resourceStatus(resource)
                value=pct or ""
                extra,extraTint=amount,cfg.setResource
                local met=ratio and ratio<=(t.rule.cap or t.rule.threshold)
                if t.rule.above then met=ratio and ratio>t.rule.threshold end
                if t.rule.count and t.procs then extra=tostring(t.procs).."x" end
                state=met and 3 or 1
            elseif t.id==627 then
                state,value=S.spaulderOn and 3 or 1,S.spaulderOn and "ON" or "OFF"
            elseif v.untilTime and v.untilTime>now and not (t.id==767 and cd) then
                state=3
                if v.untilTime~=math.huge then activeLeft=v.untilTime-now end
                if (v.stacks or 0)>0 and (t.rule.stacks or t.id==767 or v.stacks>1) then
                    stacks=tostring(v.stacks)
                end
                value=activeLeft and seconds(activeLeft) or (stacks=="" and "ON" or "")
            elseif cd then
                state,value=4,seconds(cd)
            end
            if t.id==180 then
                local coverage,earliest=S.GroupStatus(t,now)
                if coverage then
                    activeLeft=earliest<math.huge and earliest-now or nil
                    state,value,extra=3,activeLeft and seconds(activeLeft) or "ON",coverage
                    extraTint=cfg.setActive
                end
            elseif t.id==147 and cfg.setDetails then
                local _,pct=resourceStatus(COMBAT_MECHANIC_FLAGS_STAMINA)
                extra,extraTint=pct,cfg.setResource
            end
            if t.rule.recipients then
                local coverage=S.GroupStatus(t,now)
                if coverage then extra,extraTint=coverage,cfg.setActive end
            elseif t.rule.thresholdStacks and v.stacks and v.stacks>=t.rule.thresholdStacks then
                extra,extraTint="OK",cfg.setReady
            elseif t.selfUntil and t.selfUntil>now then
                extra,extraTint=seconds(t.selfUntil-now),cfg.setActive
            elseif t.ghostUntil and t.ghostUntil>now then
                extra,extraTint=seconds(t.ghostUntil-now),cfg.setActive
            elseif t.targets and not extra then
                local subjects=0
                for _,who in pairs(t.targets) do
                    if (who.ready or 0)>now or (who.untilTime or 0)>now then subjects=subjects+1 end
                end
                if subjects>1 then extra=tostring(subjects).."x" end
            end
            if not cfg.setDetails then extra=nil end
            if cd and state==3 then extra,extraTint=seconds(cd),cfg.setCooldown end
            local column,bottom=S.Position(n,t)
            tiles[n]=tiles[n] or makeTile(true)
            local tile=tiles[n]
            if tile.setId~=t.id then
                runtime.SetPulse(tile.box,false)
                tile.setId=t.id
            end
            t.tile=tile
            paint(tile,column,bottom,size,t.icon or t.item,state,value)
            local tint=setColor(state,inactive,resource)
            if tile.tint~=tint or tile.dim~=inactive or tile.lastState~=state then
                if tile.icon.SetDesaturation then tile.icon:SetDesaturation(inactive and .9 or 0) end
                tile.icon:SetAlpha(inactive and .37 or (state==1 and .42 or .88))
                setTextColor(tile.text,tint)
                tile.dim,tile.tint,tile.lastState=inactive,tint,state
            end
            if tile.detail~=stacks then runtime.NumberText(tile.info,stacks) tile.detail=stacks end
            local stackTint=inactive and cfg.setInactive or cfg.stackColor or tint
            if tile.stackTint~=stackTint then setTextColor(tile.info,stackTint) tile.stackTint=stackTint end
            secondaryText(tile,extra or "",inactive and cfg.setInactive or extraTint or tint,size,pillHeight)
            local total=v.started and v.started>0 and v.untilTime and v.untilTime-v.started
            local remaining,span,opacity=1,1,.12
            if ratio then remaining,opacity=ratio,.32
            elseif activeLeft and total and total>0 then remaining,span,opacity=activeLeft,total,.40
            elseif state==4 and t.rule.cd then remaining,span,opacity=cd,t.rule.cd,.36 end
            runtime.Icon(tile.box,remaining,span,cfg.durationFill,tint,inactive and .18 or opacity)
            -- Only a recorded, elapsed cooldown qualifies. State 2 alone also
            -- includes newly equipped sets and passive bonuses.
            local available=(state==2 or (state==3 and t.id~=767))
                and t.rule and t.rule.cd and v.ready and v.ready<=now
            runtime.SetLight(tile,available and cfg.setGlow and not inactive and "ready" or nil,t.id,v.ready,available)
        end
    end
    for i=1,n do
        local tile=tiles[i]
        if tile.secondary and tile.secondary~="" then placeCaption(tile,tiles,n,center,size,pillHeight) end
    end
    for i=n+1,#tiles do tiles[i].box:SetHidden(true) runtime.SetLight(tiles[i],nil) runtime.SetPulse(tiles[i].box,false) end
end
