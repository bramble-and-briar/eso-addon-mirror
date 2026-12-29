-- Skin the three distinct native assignment wheels in keyboard UI.
-- Native controls and all their mouse/drop handlers are retained.
local A = CZQuickslotWheel
local WM, EM = WINDOW_MANAGER, EVENT_MANAGER
local STOCK = "esoui/art/quickslots/quickslot_mapping_bg.dds"
local targets = {
    {id="Inventory", name="ZO_QuickSlot_Keyboard_TopLevelQuickSlotCircle", owner=function() return QUICKSLOT_KEYBOARD end},
    {id="Collections", name="ZO_CollectionsBook_TopLevelWheelContainerUtilityWheel", owner=function() return COLLECTIONS_BOOK end},
    {id="Emotes", name="ZO_PlayerEmote_Keyboard_TopLevelEmoteWheel", owner=function() return KEYBOARD_PLAYER_EMOTE end},
}
local states={}
local function texturePath(s) return (s or ""):gsub("\\","/"):gsub("^/+",""):lower() end
local function createLayer(parent, level)
    local t=WM:CreateControl(nil,parent,CT_TEXTURE)
    t:SetMouseEnabled(false)
    t:SetDrawTier(DT_LOW)
    t:SetDrawLayer(DL_BACKGROUND)
    t:SetDrawLevel(level)
    t:SetDimensions(512,512)
    t:SetAnchor(CENTER,parent,CENTER)
    t:SetHidden(true)
    return t
end
local function stop(s)
    if s.updating then EM:UnregisterForUpdate(s.update);s.updating=false end
    A.restoreAnchors(s)
    if s.ring then
        s.ring:SetHidden(true)
        if s.fx then s.fx:SetHidden(true) end
        for i,t in ipairs(s.sectors) do t:SetHidden(true);s.weights[i]=0 end
    end
    if s.originalAlpha~=nil then
        if s.background:GetAlpha()==0 then s.background:SetAlpha(s.originalAlpha) end
        s.originalAlpha=nil
    end
    s.active=false;s.lastTime=nil;s.theme=nil
end
local function visuals(s,theme)
    if not s.ring then
        s.ring=createLayer(s.control,1);s.sectors={};s.weights={}
        for i=1,A.count do
            s.sectors[i]=createLayer(s.control,2)
            s.sectors[i]:SetAlpha(0);s.weights[i]=0
        end
    end
    if s.theme~=theme then
        A.restoreAnchors(s)
        s.ring:SetTexture(theme.ring)
        for i,t in ipairs(s.sectors) do t:SetTexture(theme.sectorPrefix..i..".dds") end
        s.theme=theme
    end
    s.ring:SetAlpha(A.saved.opacity/100)
    s.ring:SetHidden(false)
    A.applyThemeFx(s,s.control,512,theme)
end
local function tick(s)
    local theme=A.theme()
    if theme.native or IsInGamepadPreferredMode() or s.control:IsControlHidden() or s.blocked then stop(s);return end
    local owner=s.target.owner()
    local wheel=owner and owner.wheel
    -- Inventory and collections lazily initialize their native wheel.
    -- Wait while the actual panel is visible, without opening any UI.
    if not wheel or wheel.control~=s.control or not wheel.data or not wheel.slots then return end
    if wheel.data.numSlots~=A.count then stop(s);return end
    if texturePath(s.background:GetTextureFileName())~=STOCK or (s.active and s.background:GetAlpha()~=0) then
        s.blocked=true;stop(s);return
    end
    if not s.active then
        s.originalAlpha=s.background:GetAlpha()
        s.background:SetAlpha(0)
        s.active=true
    end
    visuals(s,theme)
    local current=wheel:GetHotbarCategory()==HOTBAR_CATEGORY_QUICKSLOT_WHEEL and GetCurrentQuickslot() or 0
    local offset=wheel.data.startSlotIndex or 0
    local hovered=wheel.mouseOverSlot
    local selected=0
    local aligned=0
    local arc,startAngle=wheel:GetArcAnglePerSlotAndStartingOffsetAngle()
    for i=1,A.count do
        local c=wheel.slots[i+offset]
        if c then
            local a=startAngle+(i-1)*arc
            if A.moveVisualSlot(s,c,s.control,math.sin(a),math.cos(a)) then aligned=aligned+1 end
            if i==4 then A.measureSlot(s,c,s.control) end
            if hovered and (hovered==c or hovered==c.button) then selected=i end
        end
    end
    if selected==0 and current>offset and current<=offset+A.count then selected=current-offset end
    s.lastAligned=aligned
    local now=GetFrameTimeMilliseconds()
    local dt=s.lastTime and math.max(0,math.min(80,now-s.lastTime)) or 16
    s.lastTime=now
    for i,t in ipairs(s.sectors) do
        local old=s.weights[i]
        local v=i==selected and math.min(1,old+dt/80) or math.max(0,old-dt/80)
        if v~=old or s.opacity~=A.saved.opacity then
            t:SetAlpha(v*A.saved.opacity/100);t:SetHidden(v==0);s.weights[i]=v
        end
    end
    s.opacity=A.saved.opacity
end
local function start(s)
    if A.theme().native or IsInGamepadPreferredMode() or s.control:IsControlHidden() or s.blocked then stop(s);return end
    if not s.updating then
        s.updating=true
        EM:RegisterForUpdate(s.update,16,function() tick(s) end)
    end
    tick(s)
end
function A.initAssign()
    for _,target in ipairs(targets) do
        if not states[target.id] then
            local control=_G[target.name]
            local background=control and control:GetNamedChild("Background")
            if background then
                local s={target=target,control=control,background=background,update="CZQuickslotWheelAssign"..target.id}
                states[target.id]=s
                ZO_PostHookHandler(control,"OnEffectivelyShown",function() s.blocked=false;start(s) end)
                ZO_PostHookHandler(control,"OnEffectivelyHidden",function() stop(s);s.blocked=false end)
                start(s)
            end
        end
    end
end
function A.refreshAssign()
    for _,s in pairs(states) do start(s) end
end
function A.assignStatus()
    for _,target in ipairs(targets) do
        local s=states[target.id]
        d("CZ "..target.id..": attached="..tostring(s~=nil).." slots="..tostring(s and s.lastAligned or 0).."/8 r="..tostring(s and s.lastMeasured or "-"))
    end
end
