local A=CZDeathScreen
local EM=EVENT_MANAGER
local WM=WINDOW_MANAGER

-- Explicit known arena IDs additionally cover zones with incomplete generic
-- instance flags. Native raid/dungeon/Endless Archive checks remain primary.
local arenaZones={[635]=true,[677]=true,[1082]=true,[1227]=true,[1436]=true}
function A:isPvP()
    local duel=GetDuelInfo()
    return IsPlayerInAvAWorld() or IsActiveWorldBattleground() or IsInCyrodiil()
        or IsInImperialCity() or IsDuelingDeath()
        or duel==DUEL_STATE_DUELING or duel==DUEL_STATE_DUEL_TERMINATING
end
function A:isInstance()
    if IsUnitInDungeon("player") or IsPlayerInRaid() or IsPlayerInRaidStagingArea()
        or IsInstanceEndlessDungeon() then return true end
    local i=GetUnitZoneIndex("player")
    return i>0 and arenaZones[GetZoneId(i)]==true
end
function A:sceneAllowed()
    if not self.active then return false end
    -- PvP takes precedence over the PvE instance switch for battleground zones.
    if self:isPvP() then return self.sv.allowPvP end
    if self:isInstance() then return self.sv.allowInstances end
    return true
end
function A:refreshScene()
    if self.mode=="preview" then return end
    if self.dead and self.sv.enabled and self:sceneAllowed() then
        if not self.mode then self:showSettled() end
    elseif self.mode=="death" then self:hide() end
end
function A:introTime()
    return self.sv.introDuration*(self.style.introFactor or 1)
end
function A:previewTime()
    return math.max(self.sv.duration,self:introTime()+400)
end

function A:stopUpdating()
    if self.started then
        self.root:SetHandler("OnUpdate",nil)
        self.started=nil
    end
end

function A:hide()
    self:stopUpdating()
    self.mode=nil
    self.root:SetHidden(true)
end

function A:layout()
    local w=math.max(1,GuiRoot:GetWidth())
    local h=math.max(1,GuiRoot:GetHeight())
    local spec=self.style.layout
    self.viewW,self.viewH=w,h
    local bandH=math.max(35,h*spec.bandHeight)
    self.band:ClearAnchors()
    self.band:SetAnchor(CENTER,self.root,CENTER,self.style.layers.band.x or 0,(self.style.layers.band.y or 0)+h*(spec.bandY or 0))
    local bandW=w*(spec.bandWidth or 1)
    if spec.bandRatio then bandW=math.min(bandW,bandH*spec.bandRatio) end
    self.band:SetDimensions(bandW,bandH)
    self.wordHeight=math.max(1,math.min(h*spec.wordHeight*self.sv.textSize/100,w*spec.maxWordWidth/spec.wordRatio))
    self.wordWidth=self.wordHeight*spec.wordRatio
    self.word:ClearAnchors()
    self.word:SetAnchor(CENTER,self.root,CENTER,self.style.layers.word.x or 0,(self.style.layers.word.y or 0)+h*(spec.wordY or 0))
    self.shadow:ClearAnchors()
    self.shadow:SetAnchor(CENTER,self.root,CENTER,self.style.layers.shadow.x or 0,(self.style.layers.shadow.y or 0)+h*(spec.wordY or 0))
    self.lastScale=nil
    self.extraCache={}
end

function A:render(elapsed,preview)
    local f=self.style.sample(elapsed,self.sv,preview,self:introTime(),self:previewTime())
    self.shade:SetAlpha(f.shade)
    self.vignette:SetAlpha(f.vignette)
    self.grain:SetAlpha(f.grain)
    self.band:SetAlpha(f.band)
    self.shadow:SetAlpha(f.word*self.style.layout.shadowOpacity)
    self.word:SetAlpha(f.word)
    self.flash:SetAlpha(f.flash)
    if self.lastScale~=f.scale then
        self.word:SetDimensions(self.wordWidth*f.scale,self.wordHeight*f.scale)
        self.shadow:SetDimensions(self.wordWidth*f.scale,self.wordHeight*f.scale)
        self.lastScale=f.scale
    end
    if #self.style.extras>0 then self:renderExtras(f.extras or {}) end
end

function A:prepare(mode)
    self:hide()
    self.mode=mode
    -- The actual death overlay sits below the standard UI. ESO's own ZO_Death
    -- controls and recap remain in their native layer and keep their original
    -- keybinds, availability, localized labels and interaction behavior.
    -- The manual preview may appear above settings, but is also input-transparent.
    local preview=mode=="preview"
    self.root:SetDrawTier(preview and DT_HIGH or DT_LOW)
    self.root:SetDrawLayer(preview and DL_OVERLAY or DL_BACKGROUND)
    self:layout()
end

function A:showSettled()
    if not self.dead or not self.sv.enabled or not self:sceneAllowed() then return false end
    self:prepare("death")
    self:render(self:introTime(),false)
    self.root:SetHidden(false)
    return true
end

function A:previewFinished()
    if not self:showSettled() then self:hide() end
end

function A:tick()
    if not self.started then return end
    if not self.active or (self.mode=="death" and (not self.sv.enabled or not self.dead)) then
        self:hide()
        return
    end
    local elapsed=math.max(0,GetFrameTimeMilliseconds()-self.started)
    if self.mode=="preview" then
        if elapsed>=self:previewTime() then self:previewFinished();return end
        self:render(elapsed,true)
    elseif elapsed>=self:introTime() then
        self:render(self:introTime(),false)
        -- Keep the static UI visible without an idle frame handler.
        self:stopUpdating()
    else
        self:render(elapsed,false)
    end
end

function A:show(preview)
    if not self.active then return false end
    if not preview and (not self.sv.enabled or not self.dead or not self:sceneAllowed()) then return false end
    self:prepare(preview and "preview" or "death")
    self.started=GetFrameTimeMilliseconds()
    self:render(0,preview)
    self.root:SetHidden(false)
    -- Update against the game's render frames for smooth interpolation at the
    -- client FPS. Only installed during the intro or finite manual preview.
    self.root:SetHandler("OnUpdate",function() self:tick() end)
    return true
end

function A:refreshVisual()
    self:layout()
    if self.started then self:tick()
    elseif self.mode=="death" then self:render(self:introTime(),false) end
end

function A:setEnabled(v)
    self.sv.enabled=v
    if not v then self:hide()
    elseif self.active and self.dead then self:showSettled() end
end

function A:createUI()
    local root=WM:CreateTopLevelWindow(self.name.."Overlay")
    root:SetAnchorFill(GuiRoot)
    root:SetMouseEnabled(false)
    root:SetMovable(false)
    root:SetDrawLayer(DL_BACKGROUND)
    root:SetDrawTier(DT_LOW)
    self.root=root
    root:SetHidden(true)
    -- Layers are allocated once, then bound to the selected style's assets.
    for level,key in ipairs(self.layerKeys) do
        local tex=WM:CreateControl(self.name..key,root,CT_TEXTURE)
        tex:SetDrawLevel(level*10)
        tex:SetMouseEnabled(false)
        tex:SetAlpha(0)
        self[key]=tex
    end
    self.extraPool={}
    for i=1,self.maxExtras do
        local tex=WM:CreateControl(self.name.."ThemeExtra"..i,root,CT_TEXTURE)
        tex:SetMouseEnabled(false)
        tex:SetHidden(true)
        self.extraPool[i]=tex
    end
    self:applyStyle()
end

local function updateExtra(tex,state,def,cache,w,h)
    local alpha=math.max(0,math.min(1,state.alpha or 0))
    if alpha<=0 then
        if not cache.hidden then tex:SetHidden(true);cache.hidden=true end
        return
    end
    local ratio=def.ratio or 1
    local height=math.max(1,math.min(h*(state.height or def.height or .1),w*(def.maxWidth or .94)/ratio))
    local width=height*ratio
    if def.fill then
        if not cache.fill then tex:ClearAnchors();tex:SetAnchorFill(A.root);cache.fill=true end
    else
        local x=(state.x or def.x or 0)*w
        local y=(state.y or def.y or 0)*h
        if cache.x~=x or cache.y~=y then
            tex:ClearAnchors();tex:SetAnchor(CENTER,A.root,CENTER,x,y);cache.x,cache.y=x,y
        end
        if cache.width~=width or cache.height~=height then
            tex:SetDimensions(width,height);cache.width,cache.height=width,height
        end
    end
    local rot=state.rotation or 0
    if cache.rot~=rot then tex:SetTextureRotation(rot,.5,.5);cache.rot=rot end
    if cache.alpha~=alpha then tex:SetAlpha(alpha);cache.alpha=alpha end
    if cache.hidden~=false then tex:SetHidden(false);cache.hidden=false end
end
function A:renderExtras(states)
    for i,def in ipairs(self.style.extras) do
        local cache=self.extraCache[i]
        if not cache then cache={};self.extraCache[i]=cache end
        updateExtra(self.extraPool[i],states[i] or {},def,cache,self.viewW,self.viewH)
    end
end

function A:applyStyle()
    for _,key in ipairs(self.layerKeys) do
        local tex,def=self[key],self.style.layers[key]
        tex:SetAlpha(0)
        tex:SetTexture(def.file)
        tex:SetColor(def.color[1],def.color[2],def.color[3],def.color[4])
        tex:ClearAnchors()
        if def.fill then
            tex:SetAnchorFill(self.root)
        else
            tex:SetAnchor(CENTER,self.root,CENTER,def.x or 0,def.y or 0)
        end
    end
    for i,tex in ipairs(self.extraPool) do
        tex:SetHidden(true)
        tex:SetAlpha(0)
        local def=self.style.extras[i]
        if def then
            tex:SetTexture(def.file)
            tex:SetDrawLevel(def.level)
            tex:SetColor(def.color[1],def.color[2],def.color[3],def.color[4])
            tex:ClearAnchors()
            tex:SetTextureRotation(0,.5,.5)
        end
    end
    self:layout()
end

function A:setStyle(id)
    self.style=self:getStyle(id)
    self.sv.styleId=self.style.id
    self:applyStyle()
    self:refreshVisual()
end

function A:onDead()
    if not self.active or self.dead then return end
    self.dead=true
    if self.sv.enabled and self:show(false) then self:playSelectedSound(false) end
end
function A:onAlive()
    self.dead=false
    self:hide()
end
function A:onActivated()
    self:hide()
    self.active=true
    self.dead=IsUnitDead("player")
    -- If reloading while dead, restore the settled screen without another flash.
    if self.dead and self.sv.enabled then self:showSettled() end
end
function A:onDeactivated()
    self.active=false
    self.dead=false
    self:hide()
end

function A:command(args)
    local cmd=args:match("^%s*(%S*)"):lower()
    if cmd=="preview" then self:show(true)
    elseif cmd=="sound" then self:playSelectedSound(true)
    elseif cmd=="hide" then self:hide()
    elseif cmd=="toggle" then
        self:setEnabled(not self.sv.enabled)
        d(self.sv.enabled and self:tr("CZ Death Screen: enabled","CZ 死亡动画：已启用") or
            self:tr("CZ Death Screen: disabled","CZ 死亡动画：已关闭"))
        CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel",self.panel)
    elseif cmd=="status" then
        d(string.format("CZ Death Screen %s | enabled=%s | active=%s | dead=%s | visible=%s | animating=%s | style=%s",
            self.version,tostring(self.sv.enabled),tostring(self.active),tostring(self.dead),
            tostring(self.mode~=nil),tostring(self.started~=nil),self.style.id))
    else LibAddonMenu2:OpenToPanel(self.panel)
    end
end

local function onLoaded(_,name)
    if name~=A.name then return end
    EM:UnregisterForEvent(A.name,EVENT_ADD_ON_LOADED)
    A.sv=ZO_SavedVars:NewAccountWide("CZDeathScreen_Saved",1,nil,A.defaults,GetWorldName())
    -- One-time visual default migration for 1.0.0 installs: grain was ON.
    -- Subsequent player changes remain intact across reloads.
    if not A.sv.grainDefault101 then
        A.sv.grain=false
        A.sv.grainDefault101=true
    end
    -- Migrate only earlier stock settings, preserving custom slider choices.
    if not A.sv.visualDefaults102 then
        if A.sv.shade==55 then A.sv.shade=A.defaults.shade end
        if A.sv.vignette==88 then A.sv.vignette=A.defaults.vignette end
        A.sv.visualDefaults102=true
    end
    A.sv.deathSoundId=A:getSoundChoice(A.sv.deathSoundId).key
    A.style=A:getStyle(A.sv.styleId)
    A.sv.styleId=A.style.id
    A.active=false
    A.dead=false
    A:createUI()
    A:setupSettings()
    EM:RegisterForEvent(A.name,EVENT_PLAYER_DEAD,function() A:onDead() end)
    EM:RegisterForEvent(A.name,EVENT_PLAYER_ALIVE,function() A:onAlive() end)
    EM:RegisterForEvent(A.name,EVENT_PLAYER_ACTIVATED,function() A:onActivated() end)
    EM:RegisterForEvent(A.name,EVENT_PLAYER_DEACTIVATED,function() A:onDeactivated() end)
    EM:RegisterForEvent(A.name,EVENT_SCREEN_RESIZED,function() A:refreshVisual() end)
    SLASH_COMMANDS["/czdeath"]=function(args) A:command(args) end
end
EM:RegisterForEvent(A.name,EVENT_ADD_ON_LOADED,onLoaded)
