-- Remp Buff Dock 0.1.6
-- PS5 / gamepad. No external libraries.
local NAME, VERSION = "RempBuffDock", "0.1.6"
local SCENE_NAME = "rempBuffDockGamepad"
local MAX_WATCH, MAX_RECENT, ROW_COUNT = 8, 24, 16
local R = {recent={}, active={}, effectPool={}, watches={}, byName={}, byId={}, icons={}, rows={}}
RempBuffDock = R
local em, wm = EVENT_MANAGER, WINDOW_MANAGER
local ceil, min, max, abs = math.ceil, math.min, math.max, math.abs

local function log(msg)
    if type(d) == "function" then d("[" .. NAME .. "] " .. tostring(msg)) end
end

local function safe(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d, e, f = pcall(fn, ...)
    if ok then return a, b, c, d, e, f end
end

local function L(ja, en)
    local lang = safe(GetCVar, "language.2")
    return (lang == nil or lang == "jp" or lang == "ja") and ja or en
end

local function now() return GetFrameTimeSeconds() end
local function hasDescription(s)
    return type(s)=="string" and s:find("%S") ~= nil
end
local function completeDescription(s)
    return hasDescription(s) and not s:find("<<",1,true)
        and not s:find("、の間",1,true)
end
local function durationOf(startTime,endTime)
    if type(startTime)=="number" and type(endTime)=="number" and endTime>startTime then
        return endTime-startTime
    end
end
local function normalizeName(s)
    if type(s)~="string" then return "" end
    if SI_ABILITY_NAME then s=safe(zo_strformat,SI_ABILITY_NAME,s) or s end
    return s:lower():gsub("%s+",""):gsub("%^%a+$","")
end
local function nameOK(n) return type(n) == "string" and n ~= "" end
local function iconOK(n) return type(n) == "string" and n ~= "" end
local function effectIcon(icon,id)
    if iconOK(icon) then return icon end
    local path=id and id>0 and safe(GetAbilityIcon,id)
    return iconOK(path) and path or "EsoUI/Art/Icons/icon_missing.dds"
end
local function timeData(startTime, endTime)
    if type(startTime) ~= "number" or type(endTime) ~= "number" then return true, 0 end
    if endTime <= 0 or endTime <= startTime then return true, 0 end
    return false, endTime
end
local function countdown(finish, t)
    local left = max(0, finish - t)
    -- Integer seconds; compact display for food or other long effects.
    if left >= 3600 then return ceil(left / 3600) .. "h" end
    if left >= 60 then return ceil(left / 60) .. "m" end
    return tostring(ceil(left))
end
local function better(permanent, finish, old)
    return not old or (permanent and not old.permanent)
        or (permanent == old.permanent and finish > old.finish)
end

local function eachSkill(fn)
    for _,bar in ipairs({HOTBAR_CATEGORY_PRIMARY,HOTBAR_CATEGORY_BACKUP}) do
        for slot=3,8 do
            local id=safe(GetSlotBoundId,slot,bar)
            local ty=safe(GetSlotType,slot,bar)
            if type(id)=="number" and id>0 and (ty==ACTION_TYPE_ABILITY or ty==ACTION_TYPE_CRAFTED_ABILITY) then
                fn(bar,slot,id,ty)
            end
        end
    end
end
function R:Reindex()
    self.byName, self.byId, self.byArtificial = {}, {}, {}
    for i=#self.watches+1,#self.effectPool do self.effectPool[i] = nil end
    for i,w in ipairs(self.watches) do
        self.byName[w.name] = i
        if w.id and w.id > 0 then self.byId[w.id] = i end
        if w.artificialId then self.byArtificial[w.artificialId]=i end
    end
end
function R:Match(name,id,artificialId)
    return self.byName[name] or (id and self.byId[id]) or (artificialId and self.byArtificial[artificialId])
end
function R:LoadSaved()
    local profile=safe(GetWorldName)
    self.saved=ZO_SavedVars:NewCharacterIdSettings(
        "RempBuffDockSaved",1,nil,{watches={}},profile)
    local clean,seen,ids,artificialIds={},{},{},{}
    for _,w in ipairs(type(self.saved.watches)=="table" and self.saved.watches or {}) do
        if #clean>=MAX_WATCH then break end
        -- 0.1.3 skill-bar registrations are deliberately not converted to buffs.
        if type(w)=="table" and w.kind~="skill" and nameOK(w.name) and iconOK(w.icon) then
            local artificialId=tonumber(w.artificialId)
            local id=artificialId and 0 or (tonumber(w.id) or 0)
            local key=w.name
            if not seen[key] and (id<=0 or not ids[id]) and (not artificialId or not artificialIds[artificialId]) then
                clean[#clean+1]={name=w.name,id=id,icon=w.icon,artificialId=artificialId}
                if artificialId then artificialIds[artificialId]=true end
                seen[key]=true
                if id>0 then ids[id]=true end
            end
        end
    end
    self.saved.watches,self.watches=clean,clean
    self:Reindex()
end

-- One recent record per buff name. A real gain/refresh moves it to the front;
-- repeated identical update events do not change order or query descriptions.
function R:Remember(name,id,icon,slot,startTime,endTime,change,artificialId)
    if not nameOK(name) then return end
    icon=effectIcon(icon,id)
    local r=self.recent
    local key=name
    id=id or 0
    local item,index
    for i=1,#r do
        if r[i].key==key or (id>0 and r[i].id==id) or (artificialId and r[i].artificialId==artificialId) then item,index=r[i],i; break end
    end
    if item and item.id==id and item.artificialId==artificialId and item.start==startTime and item.finish==endTime and item.icon==icon then
        return
    end
    if item then table.remove(r,index)
    else
        item=#r>=MAX_RECENT and table.remove(r) or {}
        item.desc,item.descChecked=nil,nil
    end
    if item.id~=id or item.artificialId~=artificialId then item.desc,item.descChecked=nil,nil end
    item.name,item.key,item.id,item.icon,item.artificialId=name,key,id,icon,artificialId
    item.start,item.finish,item.observed=startTime,endTime,now()
    item.duration=durationOf(startTime,endTime)
    if not item.descChecked and (artificialId or (type(slot)=="number" and slot>0)) then
        local desc
        if artificialId then desc=safe(GetArtificialEffectTooltipText,artificialId)
        else desc=safe(GetAbilityEffectDescription,slot) end
        item.descChecked=true
        if hasDescription(desc) then item.desc=desc end
    end
    table.insert(r,1,item)
end

-- One scan only for an initial/menu refresh or a relevant effect event.
-- Group same-name buffs across providers. Prefer indefinite over timed, then
-- the latest end time, so trial-dummy buffs do not show a false netch timer.
function R:Scan(all)
    local t=now()
    local scan=self.active
    for k in pairs(scan) do scan[k]=nil end
    local list,positions,positionIds,positionArtificial,recentByName
    if all then
        list,positions,positionIds,positionArtificial,recentByName={},{},{},{},{}
        for _,r in ipairs(self.recent) do recentByName[r.name]=r end
    end
    local function consider(name,startTime,endTime,icon,id,buffSlot,artificialId)
        if not nameOK(name) then return end
        local permanent,finish=timeData(startTime,endTime)
        if not permanent and finish<=t then return end
        local wi=self:Match(name,id,artificialId)
        if not all and not wi then return end
        icon=effectIcon(icon,id)
        if wi and better(permanent,finish,scan[wi]) then
            local item=self.effectPool[wi] or {}
            self.effectPool[wi]=item
            item.permanent,item.finish,item.icon=permanent,finish,icon
            scan[wi]=item
        end
        if all then
            local p=positions[name] or (id and id>0 and positionIds[id])
                or (artificialId and positionArtificial[artificialId])
            if not p then p=#list+1 end
            positions[name]=p
            if id and id>0 then positionIds[id]=p end
            if artificialId then positionArtificial[artificialId]=p end
            local started=tonumber(startTime) or 0
            local recent=recentByName[name]
            if started<=0 and recent and recent.start==startTime then started=recent.observed or 0 end
            local previous=list[p]
            local recentStart=max(started,previous and previous.started or 0)
            if better(permanent,finish,previous) then
                local desc
                if artificialId then desc=safe(GetArtificialEffectTooltipText,artificialId)
                elseif type(buffSlot)=="number" and buffSlot>0 then desc=safe(GetAbilityEffectDescription,buffSlot) end
                list[p]={name=name,id=id or 0,icon=icon,artificialId=artificialId,permanent=permanent,finish=finish,
                    desc=desc,duration=durationOf(startTime,endTime),started=recentStart}
            else previous.started=recentStart end
        end
    end
    if all or #self.watches>0 then
        for i=1,GetNumBuffs("player") do
            local name,startTime,endTime,buffSlot,_,icon,_,_,_,_,id=GetUnitBuffInfo("player",i)
            consider(name,startTime,endTime,icon,id,buffSlot)
        end
        -- Character sheet also exposes artificial effects (separate ID space).
        if type(ZO_GetNextActiveArtificialEffectIdIter)=="function" and type(GetArtificialEffectInfo)=="function" then
            for id in ZO_GetNextActiveArtificialEffectIdIter do
                local name,icon,_,_,startTime,endTime=safe(GetArtificialEffectInfo,id)
                consider(name,startTime,endTime,icon,0,nil,id)
            end
        end
    end
    if all then
        table.sort(list,function(a,b)
            if a.started~=b.started then return a.started>b.started end
            return a.name<b.name
        end)
        return list
    end
end

local function ctrl(name,parent,typ)
    local c = wm:CreateControl(NAME .. name, parent, typ)
    c:SetMouseEnabled(false)
    return c
end
local function place(c,parent,point,relative,x,y,w,h)
    c:ClearAnchors()
    c:SetAnchor(point,parent,relative,x or 0,y or 0)
    if w and h then c:SetDimensions(w,h) end
end
local function label(name,parent,font)
    local c = ctrl(name,parent,CT_LABEL)
    c:SetFont(font)
    c:SetColor(1,1,1,1)
    c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    return c
end
local function backdrop(name,parent,r,g,b,a,edge)
    local c = ctrl(name,parent,CT_BACKDROP)
    c:SetCenterColor(r,g,b,a)
    if edge then
        c:SetEdgeColor(.65,.60,.48,1)
        -- A one-pixel frame is provided by the inset icon; avoid custom textures.
    else
        c:SetEdgeColor(0,0,0,0)
    end
    return c
end

function R:CreateDock()
    if self.dock then return end
    local root = wm:CreateTopLevelWindow(NAME .. "HUD")
    root:SetMouseEnabled(false)
    root:SetHidden(true)
    root:SetDimensions(1,1)
    self.dock = root
end

function R:FindNativeTimerFont(size)
    -- Keep the existing timer face and size, but always request a solid outline.
    local n=max(18,math.floor(size*.53+.5))
    local fallback="$(BOLD_FONT)|"..n.."|thick-outline"
    for i=3,7 do
        local button=_G["ActionButton"..i]
        local action=safe(ZO_ActionBar_GetButton,i)
        local source=action and action.timerText
        if not source then source=button and safe(button.GetNamedChild,button,"TimerText") or _G["ActionButton"..i.."TimerText"] end
        if source then
            local descriptor=safe(source.GetFont,source)
            local face=type(descriptor)=="string" and descriptor:match("^([^|]+)|%d+")
            if not face then face=safe(source.GetFontFaceName,source) end
            if type(face)=="string" and face~="" then
                return face.."|"..n.."|thick-outline",n,fallback
            end
        end
    end
    return fallback,n,fallback
end
function R:ApplyTimerFont(slot,size)
    if self.timerFontSize~=size then
        self.timerFont,self.timerTextHeight,self.timerFontFallback=self:FindNativeTimerFont(size)
        self.timerFontSize=size
    end
    if slot.font~=self.timerFont then
        local ok=pcall(slot.timer.SetFont,slot.timer,self.timerFont)
        local height=safe(slot.timer.GetFontHeight,slot.timer)
        if not ok or (type(height)=="number" and height<=0) then
            ok=pcall(slot.timer.SetFont,slot.timer,self.timerFontFallback)
            height=safe(slot.timer.GetFontHeight,slot.timer)
            if not ok or (type(height)=="number" and height<=0) then
                pcall(slot.timer.SetFont,slot.timer,"ZoFontGamepadBold34")
            end
        end
        safe(slot.timer.SetStyleColor,slot.timer,0,0,0,1)
        slot.font=self.timerFont
    end
    return size-2
end

function R:GetIcon(i)
    if self.icons[i] then return self.icons[i] end
    local root = ctrl("Slot"..i,self.dock,CT_CONTROL)
    root:SetHidden(true)
    local frame = backdrop("SlotFrame"..i,root,0,0,0,1,true)
    frame:SetDrawLayer(DL_BACKGROUND)
    frame:SetAnchorFill(root)
    local image = ctrl("SlotIcon"..i,root,CT_TEXTURE)
    image:SetDrawLayer(DL_CONTROLS)
    image:SetAnchor(TOPLEFT,root,TOPLEFT,1,1)
    image:SetAnchor(BOTTOMRIGHT,root,BOTTOMRIGHT,-1,-1)
    local timer = label("SlotTime"..i,root,"ZoFontGamepadBold34")
    timer:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    timer:SetColor(1,.87,.34,1)
    safe(timer.SetStyleColor,timer,0,0,0,1)
    timer:SetDrawLayer(DL_OVERLAY)
    timer:SetDrawLevel(2)
    local data = {root=root,frame=frame,texture=image,timer=timer}
    self.icons[i] = data
    return data
end

function R:HUDShowing()
    if not self.playerActive or self.menuOpen then return false end
    local scene = SCENE_MANAGER and safe(SCENE_MANAGER.GetCurrentScene,SCENE_MANAGER)
    if not scene then return false end
    local sceneName = safe(scene.GetName,scene) or scene.name
    local state = safe(scene.GetState,scene)
    return (sceneName == "hud" or sceneName == "hudui")
        and (state == nil or state == SCENE_SHOWING or state == SCENE_SHOWN)
end

function R:StopTimer()
    if not self.timerRunning then return end
    em:UnregisterForUpdate(NAME.."Timer")
    self.timerRunning = false
end
function R:HideDock()
    if self.dock then self.dock:SetHidden(true) end
    self:StopTimer()
end
function R:StartTimer()
    if self.timerRunning then return end
    self.timerRunning = true
    em:RegisterForUpdate(NAME.."Timer",100,function() self:Tick() end)
end
function R:CancelScan()
    if self.scanPending then
        em:UnregisterForUpdate(NAME.."Scan"); self.scanPending = false
    end
end
function R:QueueScan()
    if not self.playerActive or #self.watches == 0 or self.scanPending then return end
    self.scanPending = true
    em:RegisterForUpdate(NAME.."Scan",50,function()
        self:CancelScan()
        if self.playerActive then self:Scan(false); self:RenderDock() end
    end)
end

function R:RenderDock()
    if not self:HUDShowing() or #self.watches == 0 then self:HideDock(); return end
    self:CreateDock()
    -- Anchor to the existing ULT icon when available; no base UI alterations.
    local anchor = ActionButton8 or ZO_ActionBar1
    local w = anchor and safe(anchor.GetWidth,anchor)
    local width = tonumber(w)
    if not width or width < 25 then width = 64 end
    local size = min(62,max(34,math.floor(width*.8)))
    local x = anchor and safe(anchor.GetRight,anchor)
    if anchor and type(x) == "number" and x > 0 then
        place(self.dock,anchor,LEFT,RIGHT,13,0,1,1)
    else
        place(self.dock,GuiRoot,BOTTOMLEFT,BOTTOM,275,-63,1,1)
    end
    local gw = safe(GuiRoot.GetWidth,GuiRoot) or 1920
    local firstX = (type(x) == "number" and x > 0) and x + 13 or gw/2 + 275
    local perRow = max(1,min(MAX_WATCH,math.floor((gw-firstX-10)/(size+5))))
    local t, used, timed = now(), 0, false
    for i=1,#self.watches do
        local a = self.active[i]
        if a and (a.permanent or a.finish > t) then
            used = used + 1
            local slot = self:GetIcon(used)
            local col, row = (used-1)%perRow, math.floor((used-1)/perRow)
            place(slot.root,self.dock,LEFT,LEFT,col*(size+5),-row*(size+5),size,size)
            local th=self:ApplyTimerFont(slot,size)
            place(slot.timer,slot.root,BOTTOMLEFT,BOTTOMLEFT,1,-1,size-2,th)
            if slot.path ~= a.icon then slot.texture:SetTexture(a.icon); slot.path = a.icon end
            slot.effect = a
            slot.root:SetHidden(false)
            slot.timer:SetHidden(a.permanent)
            if not a.permanent then
                timed = true
                local value = countdown(a.finish,t)
                if slot.text ~= value then slot.timer:SetText(value); slot.text = value end
            end
        end
    end
    for i=used+1,#self.icons do
        local slot = self.icons[i]; slot.root:SetHidden(true); slot.effect = nil
    end
    self.dock:SetHidden(used == 0)
    if timed and used > 0 then self:StartTimer() else self:StopTimer() end
end

function R:Tick()
    if not self:HUDShowing() then self:HideDock(); return end
    local t = now()
    for _,slot in ipairs(self.icons) do
        local a = slot.effect
        if a and not a.permanent then
            if a.finish <= t then
                -- Resolve any still-active second provider before dropping the icon.
                self:Scan(false)
                self:RenderDock()
                return
            end
            local value = countdown(a.finish,t)
            if slot.text ~= value then slot.timer:SetText(value); slot.text = value end
        end
    end
end

function R:Effect(_, change, slot, name, unit, startTime, endTime, stacks, icon,
                  buffType, effectType, abilityType, statusEffectType, unitName, unitId, id)
    if not self.playerActive or unit ~= "player" then return end
    if change == EFFECT_RESULT_GAINED or change == EFFECT_RESULT_UPDATED then
        -- Never cache expired event timing as active. The API scan resolves that.
        self:Remember(name,id,icon,slot,startTime,endTime,change)
    end
    if self:Match(name,id) or change == EFFECT_RESULT_FULL_REFRESH then self:QueueScan() end
end

function R:ArtificialEvent(id,added)
    if not self.playerActive then return end
    if added and type(id)=="number" then
        local name,icon,_,_,startTime,endTime=safe(GetArtificialEffectInfo,id)
        self:Remember(name,0,icon,nil,startTime,endTime,EFFECT_RESULT_GAINED,id)
    end
    self:QueueScan()
end

-- Only the game's own quadrant background fragment is reused. The buff
-- registration list belongs to this addon and is not an existing game menu.
function R:CreateMenu()
    if self.menu then return end
    local m=wm:CreateTopLevelWindow(NAME.."Registration")
    self.menu=m
    m:SetMouseEnabled(false); m:SetHidden(true)
    m:SetDrawTier(DT_HIGH); m:SetDrawLevel(1)
    local bg=backdrop("MenuBackground",m,.035,.04,.04,.88,false)
    bg:SetDrawLayer(DL_BACKGROUND); bg:SetAnchorFill(m)
    self.menuBg=bg
    self.head=label("Title",m,"ZoFontGamepad34")
    self.head:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    self.head:SetText(L("バフドック","BUFF DOCK"))
    self.line=backdrop("Line",m,.60,.55,.43,.9,false)
    self.summary=label("Summary",m,"ZoFontGamepad27")
    self.summary:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    self.hint=label("Hint",m,"ZoFontGamepad22")
    self.hint:SetMaxLineCount(2); self.hint:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    for i=1,ROW_COUNT do
        local row=ctrl("Row"..i,m,CT_CONTROL)
        row:SetHidden(true)
        local highlight=backdrop("Highlight"..i,row,.22,.22,.19,.86,false)
        highlight:SetDrawLayer(DL_BACKGROUND); highlight:SetAnchorFill(row)
        local frame=backdrop("EntryFrame"..i,row,.93,.73,.27,1,false)
        frame:SetDrawLayer(DL_CONTROLS)
        local texture=ctrl("EntryIcon"..i,row,CT_TEXTURE)
        texture:SetDrawLayer(DL_CONTROLS); texture:SetDrawLevel(2)
        local title=label("EntryName"..i,row,"ZoFontGamepad27")
        title:SetMaxLineCount(2); title:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        local section=label("EntrySection"..i,row,"ZoFontGamepad22")
        section:SetColor(.70,.67,.58,1)
        self.rows[i]={root=row,highlight=highlight,frame=frame,texture=texture,title=title,section=section}
    end
end

function R:LayoutMenu()
    local m=self.menu
    local gw,gh=GuiRoot:GetDimensions()
    local native=self.nativeLeft and ZO_SharedGamepadNavQuadrant_1_Background
    local w,h
    if native then w,h=safe(native.GetDimensions,native) end
    local useNative=type(w)=="number" and w>100 and type(h)=="number" and h>200
    if useNative then
        -- The background is scene-managed; never resize, recolor or reparent it.
        place(m,native,TOPLEFT,TOPLEFT,0,0,w,h)
        self.menuBg:SetHidden(true)
    else
        w,h=gw*.175,gh*.91
        place(m,GuiRoot,TOPLEFT,TOPLEFT,gw*.025,0,w,h)
        self.menuBg:SetHidden(false)
    end
    -- Leave space above the scene's keybind strip even if the quadrant spans
    -- the whole screen. All menu rows fit in the available height.
    local usable=min(h,gh*.91)
    local pad=max(12,w*.06)
    local rowW=w-2*pad
    local rowH=max(72,min(84,math.floor(w*.18)))
    local fontSize="ZoFontGamepad34"
    place(self.head,m,TOPLEFT,TOPLEFT,pad,30,rowW,54)
    place(self.line,m,TOPLEFT,TOPLEFT,pad,88,rowW,2)
    place(self.summary,m,TOPLEFT,TOPLEFT,pad,96,rowW,44)
    place(self.hint,m,TOPLEFT,TOPLEFT,pad,usable-52,rowW,48)
    local start=151
    self.rowCount=max(1,min(ROW_COUNT,math.floor((usable-start-58)/rowH)))
    for i,row in ipairs(self.rows) do
        local iconSize=min(44,rowH-12)
        place(row.root,m,TOPLEFT,TOPLEFT,pad,start+(i-1)*rowH,rowW,rowH-3)
        place(row.frame,row.root,LEFT,LEFT,4,0,iconSize+6,iconSize+6)
        place(row.texture,row.root,LEFT,LEFT,7,0,iconSize,iconSize)
        row.title:SetFont(fontSize)
        place(row.title,row.root,LEFT,LEFT,iconSize+15,0,max(40,rowW-iconSize-23),rowH-4)
        place(row.section,row.root,LEFT,LEFT,4,0,rowW-8,rowH-4)
    end
end

-- Show the native gamepad right-hand tooltip only while our own registration
-- scene is current.  Do not modify its anchors or borrow it from another scene.
local function skillDescription(id,ty)
    if ty==ACTION_TYPE_CRAFTED_ABILITY then return safe(GetCraftedAbilityDescription,id) end
    return safe(GetAbilityDescription,id,nil,"player")
end
function R:FindSlottedDescription(a)
    local wanted=normalizeName(a.name)
    local found,foundId,ambiguous
    eachSkill(function(bar,slot,id,ty)
        local name=safe(GetSlotName,slot,bar)
        if normalizeName(name)==wanted then
            local desc=skillDescription(id,ty)
            if completeDescription(desc) then
                if foundId and foundId~=id and found~=desc then ambiguous=true end
                found,foundId=desc,id
            end
        end
    end)
    if not ambiguous then return found end
end
local function baseSetName(s)
    return normalizeName(s):gsub("^perfected",""):gsub("^完璧な","")
end
local function stripBonusPrefix(s)
    if type(s)~="string" then return "" end
    return s:gsub("^%s*|c%x%x%x%x%x%x(%s*%(%s*%d+%s*アイテム%s*%))|r%s*","")
        :gsub("^%s*%(%s*%d+%s*アイテム%s*%)%s*","")
        :gsub("^%s*%(%s*%d+%s*[Ii]tems?%s*%)%s*","")
end
-- Known localized mismatch reported by user. Do not infer arbitrary source links.
local function setMatches(setName,effectName)
    local a,b=baseSetName(setName),baseSetName(effectName)
    return a==b or (a=="巣からの叫び" and b=="巣からの呼び声")
end
function R:Equipment()
    local sets,seen={},{}
    if not BAG_WORN or type(GetItemLink)~="function" then return sets end
    local slots={EQUIP_SLOT_MAIN_HAND,EQUIP_SLOT_OFF_HAND,EQUIP_SLOT_BACKUP_MAIN,EQUIP_SLOT_BACKUP_OFF,
        EQUIP_SLOT_HEAD,EQUIP_SLOT_CHEST,EQUIP_SLOT_SHOULDERS,EQUIP_SLOT_WAIST,EQUIP_SLOT_HAND,
        EQUIP_SLOT_LEGS,EQUIP_SLOT_FEET,EQUIP_SLOT_NECK,EQUIP_SLOT_RING1,EQUIP_SLOT_RING2}
    for _,slot in pairs(slots) do
        local link=safe(GetItemLink,BAG_WORN,slot)
        if nameOK(link) then
            local has,name,n,_,_,id=safe(GetItemLinkSetInfo,link,false)
            local key=id and id>0 and id or name
            if has and nameOK(name) and not seen[key] and type(n)=="number" then
                seen[key]=true
                local lines,top,topNeed={},nil,-1
                for i=1,min(n,10) do
                    local need,desc,perfected=safe(GetItemLinkSetBonusInfo,link,false,i)
                    if completeDescription(desc) then
                        local clean=stripBonusPrefix(desc)
                        lines[#lines+1]=clean
                        if not perfected and type(need)=="number" and need>=topNeed then
                            top,topNeed=clean,need
                        end
                    end
                end
                local base=baseSetName(name)
                local knownProc=(base=="無慈悲なチャージ" or base=="巣からの叫び" or base=="mercilesscharge")
                local details=knownProc and top or table.concat(lines,"\n\n")
                sets[#sets+1]={name=name,desc=details or ""}
            end
        end
    end
    table.sort(sets,function(a,b) return a.name<b.name end)
    return sets
end
function R:FindEquipmentDescription(a)
    if not self.equipment then self.equipment=self:Equipment() end
    for _,set in ipairs(self.equipment) do
        if setMatches(set.name,a.name) and completeDescription(set.desc) then return set.desc end
    end
end
function R:FindNetchCandidate(a)
    if normalizeName(a.name)~="狂戦士" and normalizeName(a.name)~="berserk" then return nil end
    local result
    eachSkill(function(bar,slot,id,ty)
        local name=safe(GetSlotName,slot,bar)
        local n=normalizeName(name)
        if n=="ブル・ネッチ" or n=="ブルネッチ" or n=="bullnetch" then
            local desc=skillDescription(id,ty)
            if completeDescription(desc) then
                local at=desc:find("マイナス効果を解除しなかった場合",1,true)
                if at then
                    local last=desc:find("。",at,true)
                    result=desc:sub(at,last and last+2 or #desc)
                else result=desc end
            end
        end
    end)
    return result and (L("発生元候補：ブル・ネッチ","Possible source: Bull Netch").."\n"..result)
end
function R:GetDetailText(a)
    if a.resolvedDesc~=nil then return a.resolvedDesc end
    local raw=a.desc
    local desc=completeDescription(raw) and raw or nil
    if a.artificialId then
        if not desc and a.live then desc=safe(GetArtificialEffectTooltipText,a.artificialId) end
        a.resolvedDesc=completeDescription(desc) and desc or L("効果の説明は取得できません。","Effect description unavailable.")
        return a.resolvedDesc
    end
    -- Source descriptions are still consulted on demand, but only the
    -- observed effect itself can be registered.
    if not desc then desc=self:FindEquipmentDescription(a) end
    local id=a.detailId or a.id
    if not desc and type(id)=="number" and id>0 then
        local ability=safe(GetAbilityDescription,id,nil,"player")
        if completeDescription(ability) then desc=ability end
    end
    if not desc then desc=self:FindSlottedDescription(a) end
    if not desc then desc=self:FindNetchCandidate(a) end
    if not completeDescription(desc) then
        desc=L("効果の説明は取得できません。","Effect description unavailable.")
    end
    a.resolvedDesc=desc
    return desc
end

function R:ReleaseNativeDetail()
    local manager,slot,fragment,bg=self.nativeManager,self.nativeSlot,self.nativeFragment,self.nativeBg
    self.nativeManager,self.nativeSlot,self.nativeFragment,self.nativeBg=nil,nil,nil,nil
    self.nativeKey=nil
    if not manager then return end
    if safe(SCENE_MANAGER.GetCurrentScene,SCENE_MANAGER)==self.scene then
        safe(manager.ClearTooltip,manager,slot)
    end
    -- Remove only fragments owned by our scene, not other scenes' tooltips.
    if self.scene then
        if fragment then safe(self.scene.RemoveTemporaryFragment,self.scene,fragment) end
        if bg then safe(self.scene.RemoveTemporaryFragment,self.scene,bg) end
    end
end

function R:TryNativeDetail(a,desc)
    if self.nativeDisabled or not self.menuOpen then return false end
    if safe(SCENE_MANAGER.GetCurrentScene,SCENE_MANAGER)~=self.scene then return false end
    local manager,slot=GAMEPAD_TOOLTIPS,GAMEPAD_MOVABLE_TOOLTIP
    if not manager or not slot then return false end
    local key=a.name.."\n"..desc
    if self.nativeManager==manager and self.nativeKey==key then return true end
    local ok,success=pcall(function()
        if not self.nativeManager then
            local fragment=manager:GetTooltipFragment(slot)
            local bg=manager:GetTooltipBgFragment(slot)
            if not fragment or not bg then return false end
            -- Another menu/addon may still be fading its tooltip out.
            if fragment:IsShowing() or bg:IsShowing() then return false end
            self.nativeManager,self.nativeSlot=manager,slot
            self.nativeFragment,self.nativeBg=fragment,bg
        end
        manager:LayoutTitleAndDescriptionTooltip(slot,a.name,desc)
        if not self.scene:HasFragment(self.nativeFragment) then return false end
        safe(manager.SetStatusLabelText,manager,slot,L("有効な効果","Active Effects"))
        self.nativeKey=key
        return true
    end)
    if ok and success then return true end
    self:ReleaseNativeDetail()
    if not ok then
        self.nativeDisabled=true
        log("native detail: "..tostring(success))
    end
    return false
end

function R:HideDetail()
    self:ReleaseNativeDetail()
end
function R:UpdateDetail()
    if not self.menuOpen then return end
    local a=self.entries and self.entries[self.selected]
    if not a then self:HideDetail(); return end
    local desc=self:GetDetailText(a)
    if self:TryNativeDetail(a,desc) then return end
    if safe(self.scene and self.scene.GetState,self.scene)==SCENE_SHOWN and not self.detailWarning then
        self.detailWarning=true
        log("native detail unavailable")
    end
end

function R:SafeUpdateDetail()
    if self.detailFailed then return end
    local ok,err=pcall(self.UpdateDetail,self)
    if not ok then
        self.detailFailed=true
        pcall(self.HideDetail,self)
        log("detail: "..tostring(err))
    end
end

function R:BuildRows(refresh,keep)
    if refresh or not self.currentList then
        self.currentList=self:Scan(true)
        self.equipment=nil
    end
    local out,seen,seenIds,seenWatches,seenArtificial={},{},{},{},{}
    local function add(a,group)
        local key=a.name
        local id=a.id or 0
        local registered=self:Match(a.name,id,a.artificialId)
        if seen[key] or (id>0 and seenIds[id]) or (registered and seenWatches[registered]) or (a.artificialId and seenArtificial[a.artificialId]) then return end
        if a.artificialId then seenArtificial[a.artificialId]=true end
        seen[key]=true
        if id>0 then seenIds[id]=true end
        if registered then seenWatches[registered]=true end
        out[#out+1]={name=a.name,id=id,icon=a.icon,artificialId=a.artificialId,group=group,registered=registered,live=group==1,
            permanent=a.permanent,finish=a.finish,desc=a.desc,duration=a.duration}
    end
    -- Order is independent of registration: newest active first, then recent.
    for _,a in ipairs(self.currentList) do add(a,1) end
    for _,a in ipairs(self.recent) do add(a,2) end
    -- Keep saved registrations accessible even when their history is gone.
    for _,w in ipairs(self.watches) do add(w,3) end
    self.entries=out
    self.selected=max(1,min(self.selected or 1,#out))
    if keep then
        for i,a in ipairs(out) do if a.name==keep then self.selected=i; break end end
    end
    self:DrawMenu()
end

function R:DrawMenu()
    if not self.menuOpen then return end
    local out,selected=self.entries or {},self.selected or 1
    local display,selectedRow,group={},1,nil
    local titles={L("発動中","Active"),L("直近の効果","Recent effects"),L("履歴外","Outside history")}
    for i,a in ipairs(out) do
        if a.group~=group then
            group=a.group
            display[#display+1]={header=titles[group]}
        end
        display[#display+1]={entry=a,index=i}
        if i==selected then selectedRow=#display end
    end
    local count=self.rowCount or ROW_COUNT
    local offset=self.offset or 1
    if selectedRow<offset then offset=selectedRow end
    if selectedRow>=offset+count then offset=selectedRow-count+1 end
    self.offset=max(1,min(offset,max(1,#display-count+1)))
    self.summary:SetText(L("登録済み ","Registered ")..#self.watches.."/"..MAX_WATCH..
        (#display>count and ("     "..selected.."/"..#out) or ""))
    self.hint:SetText(self.notice or (#out==0 and L("該当する効果がありません。","No effects.") or ""))
    for n,row in ipairs(self.rows) do
        local item=n<=count and display[self.offset+n-1]
        row.root:SetHidden(not item)
        if item then
            local a=item.entry
            row.section:SetHidden(not item.header)
            row.title:SetHidden(not a); row.texture:SetHidden(not a)
            row.highlight:SetHidden(not a or item.index~=selected)
            row.frame:SetHidden(not a or not a.registered)
            if item.header then row.section:SetText(item.header)
            elseif a then
                row.texture:SetTexture(a.icon)
                row.title:SetText(a.name)
                if a.live then row.title:SetColor(.76,.92,.76,1)
                else row.title:SetColor(.80,.80,.80,1) end
            end
        end
    end
    self:SafeUpdateDetail()
end
function R:Move(delta)
    if not self.menuOpen or not self.entries or #self.entries==0 then return end
    self.notice=nil
    self.selected=(self.selected-1+delta)%#self.entries+1
    self:DrawMenu()
end
function R:ToggleSelected()
    local a=self.entries and self.entries[self.selected]
    if not a then return end
    local index=self:Match(a.name,a.id,a.artificialId)
    if index then
        table.remove(self.watches,index)
        self.notice=L("登録を解除しました。","Removed.")
    elseif #self.watches>=MAX_WATCH then
        self.notice=L("登録上限です。","Registration limit reached.")
        self:DrawMenu(); return
    else
        self.watches[#self.watches+1]={name=a.name,id=a.id or 0,icon=a.icon,artificialId=a.artificialId}
        self.notice=L("登録しました。","Registered.")
    end
    self:Reindex(); self:BuildRows(false,a.name); self:Scan(false)
end
function R:ClearHistory()
    for k in pairs(self.recent) do self.recent[k]=nil end
    self.offset,self.selected=1,1
    self.notice=L("直近の履歴をクリアしました。","Recent history cleared.")
    self:BuildRows(true)
end
function R:UpdateDirectionalInput()
    if not self.menuOpen then return end
    local _,y=safe(DIRECTIONAL_INPUT.GetXY,DIRECTIONAL_INPUT,ZO_DI_LEFT_STICK)
    y=y or safe(DIRECTIONAL_INPUT.GetY,DIRECTIONAL_INPUT,ZO_DI_LEFT_STICK) or 0
    local dir=y>.55 and -1 or (y<-.55 and 1 or 0)
    if self.dpad~=0 then dir=self.dpad end
    local t=now()
    if dir==0 then self.lastDirection=0; return end
    if dir~=self.lastDirection or t>=(self.repeatAt or 0) then
        local held=dir==self.lastDirection
        self.lastDirection=dir; self.repeatAt=t+(held and .14 or .33)
        self:Move(dir)
    end
end
function R:Direction(dir,up)
    if not self.menuOpen then return end
    if up then
        if self.dpad==dir then self.dpad=0; self.lastDirection=0 end
        return
    end
    if self.dpad==dir then return end
    self.dpad=dir; self.lastDirection=dir; self.repeatAt=now()+.33
    self:Move(dir)
end

function R:ShowMenu()
    self:CreateMenu()
    self.menuOpen = true
    self:HideDock()
    self.selected, self.offset, self.dpad, self.lastDirection = 1,1,0,0
    self.timerFontSize=nil
    self.detailFailed=false
    self.nativeDisabled=false
    self.detailWarning=false
    self.notice=nil
    self:LayoutMenu()
    self.menu:SetHidden(false)
    self:BuildRows(true)
    KEYBIND_STRIP:AddKeybindButtonGroup(self.keys)
    self.keysAdded = true
    local ok,err = pcall(KEYBIND_STRIP.AddKeybindButtonGroup,KEYBIND_STRIP,self.directionKeys)
    self.directionAdded = ok
    if not ok then
        safe(KEYBIND_STRIP.RemoveKeybindButtonGroup,KEYBIND_STRIP,self.directionKeys)
        log("direction keys unavailable: "..tostring(err))
    end
    if DIRECTIONAL_INPUT and ZO_DI_LEFT_STICK then
        local dirOK,dirErr = pcall(DIRECTIONAL_INPUT.Activate,DIRECTIONAL_INPUT,self,self.menu)
        self.directionActive = dirOK
        if not dirOK then log("direction input unavailable: "..tostring(dirErr)) end
    end
end
function R:HideMenu()
    self:HideDetail()
    self.menuOpen = false
    if self.directionActive then safe(DIRECTIONAL_INPUT.Deactivate,DIRECTIONAL_INPUT,self) end
    if self.directionAdded then safe(KEYBIND_STRIP.RemoveKeybindButtonGroup,KEYBIND_STRIP,self.directionKeys) end
    if self.keysAdded then safe(KEYBIND_STRIP.RemoveKeybindButtonGroup,KEYBIND_STRIP,self.keys) end
    self.directionActive,self.directionAdded,self.keysAdded = false,false,false
    if self.menu then self.menu:SetHidden(true) end
    self.entries,self.currentList,self.equipment = nil,nil,nil
    self:QueueScan()
end
function R:InstallMenu()
    if self.menuInstalled then return true end
    if not ZO_MENU_ENTRIES or not MAIN_MENU_GAMEPAD or not SCENE_MANAGER then return false end
    self.keys = {
        alignment=KEYBIND_STRIP_ALIGN_LEFT,
        {name=L("登録／解除","Register / remove"),keybind="UI_SHORTCUT_PRIMARY",
            callback=function() self:ToggleSelected() end},
        {name=L("更新","Refresh"),keybind="UI_SHORTCUT_SECONDARY",callback=function()
            self.notice=L("更新しました。","Refreshed."); local a=self.entries and self.entries[self.selected]
            self:BuildRows(true,a and a.name)
        end},
        {name=L("履歴クリア","Clear history"),keybind="UI_SHORTCUT_TERTIARY",callback=function() self:ClearHistory() end},
        {name=L("戻る","Back"),keybind="UI_SHORTCUT_NEGATIVE",
            callback=function() SCENE_MANAGER:HideCurrentScene() end},
    }
    self.directionKeys = {
        alignment=KEYBIND_STRIP_ALIGN_LEFT,
        {keybind="UI_SHORTCUT_INPUT_UP",ethereal=true,handlesKeyUp=true,
            callback=function(up) self:Direction(-1,up) end},
        {keybind="UI_SHORTCUT_INPUT_DOWN",ethereal=true,handlesKeyUp=true,
            callback=function(up) self:Direction(1,up) end},
    }
    local scene = self.scene
    if not scene then
        scene = ZO_Scene:New(SCENE_NAME,SCENE_MANAGER)
        self.scene = scene
        if FRAGMENT_GROUP and FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW then
            scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
        else
            if GAMEPAD_UI_MODE_FRAGMENT then scene:AddFragment(GAMEPAD_UI_MODE_FRAGMENT) end
            if UI_SHORTCUTS_ACTION_LAYER_FRAGMENT then scene:AddFragment(UI_SHORTCUTS_ACTION_LAYER_FRAGMENT) end
        end
        if GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT and ZO_SharedGamepadNavQuadrant_1_Background then
            self.nativeLeft=safe(scene.HasFragment,scene,GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT) or pcall(scene.AddFragment,scene,GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT)
        end
        if MINIMIZE_CHAT_FRAGMENT then scene:AddFragment(MINIMIZE_CHAT_FRAGMENT) end
        if GAMEPAD_MENU_SOUND_FRAGMENT then scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT) end
        scene:RegisterCallback("StateChange",function(_,new)
            if new == SCENE_SHOWING then
                local ok,err=pcall(self.ShowMenu,self)
                if not ok then
                    log("menu error: "..tostring(err))
                    pcall(self.HideMenu,self)
                    SCENE_MANAGER:HideCurrentScene()
                end
            elseif new == SCENE_SHOWN and self.menuOpen then
                self:LayoutMenu(); self:DrawMenu()
            elseif new == SCENE_HIDING or new == SCENE_HIDDEN then
                if self.menuOpen then self:HideMenu() end
            end
        end)
    end
    local menuName=L("バフドック","BUFF DOCK")
    local entry = ZO_GamepadEntryData:New(menuName,
        "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_skills.dds")
    entry:SetIconTintOnSelection(true); entry:SetIconDisabledTintOnSelection(true)
    entry.id = NAME
    entry.data = {name=menuName,scene=SCENE_NAME}
    local index = #ZO_MENU_ENTRIES+1
    for i,a in ipairs(ZO_MENU_ENTRIES) do
        if a.id == NAME then self.menuInstalled=true; return true end
        if (ZO_MENU_MAIN_ENTRIES and a.id == ZO_MENU_MAIN_ENTRIES.CHARACTER)
            or (a.data and a.data.scene == "gamepad_stats_root") then index=i+1 end
    end
    table.insert(ZO_MENU_ENTRIES,index,entry)
    self.menuInstalled = true
    return true
end
function R:TryInstallMenu()
    local ok, result = pcall(self.InstallMenu,self)
    if not ok then log("menu registration: "..tostring(result)) end
end
function R:WatchHUD()
    self.hudScenes = self.hudScenes or {}
    if not SCENE_MANAGER then return end
    for _,name in ipairs({"hud","hudui"}) do
        local scene = safe(SCENE_MANAGER.GetScene,SCENE_MANAGER,name)
        if scene and not self.hudScenes[name] then
            scene:RegisterCallback("StateChange",function(_,new)
            if new == SCENE_SHOWING or new == SCENE_SHOWN then
                if self:HUDShowing() then self.timerFontSize=nil; self:RenderDock(); self:QueueScan() end
            elseif new == SCENE_HIDING or new == SCENE_HIDDEN then
                if not self:HUDShowing() then self:HideDock() end
            end
        end)
            self.hudScenes[name] = true
        end
    end
end
function R:Activate()
    self.timerFontSize=nil
    self.playerActive = true
    self:WatchHUD()
    self:TryInstallMenu()
    self:Scan(false)
    self:RenderDock()
    self:QueueScan()
end
function R:Deactivate()
    self.playerActive = false
    self:HideDock()
    self:CancelScan()
    self:HideMenu()
    for k in pairs(self.active) do self.active[k] = nil end
    for k in pairs(self.recent) do self.recent[k] = nil end
end

local function initialize(_,addon)
    if addon ~= NAME then return end
    em:UnregisterForEvent(NAME,EVENT_ADD_ON_LOADED)
    local ok,err = pcall(function()
        R:LoadSaved()
        R:CreateDock()
        R:WatchHUD()
        R:TryInstallMenu()
        em:RegisterForEvent(NAME.."Effect",EVENT_EFFECT_CHANGED,function(...) R:Effect(...) end)
        if REGISTER_FILTER_UNIT_TAG ~= nil then
            safe(em.AddFilterForEvent,em,NAME.."Effect",EVENT_EFFECT_CHANGED,REGISTER_FILTER_UNIT_TAG,"player")
        end
        if EVENT_ARTIFICIAL_EFFECT_ADDED then
            em:RegisterForEvent(NAME.."ArtificialAdded",EVENT_ARTIFICIAL_EFFECT_ADDED,function(_,id) R:ArtificialEvent(id,true) end)
        end
        if EVENT_ARTIFICIAL_EFFECT_REMOVED then
            em:RegisterForEvent(NAME.."ArtificialRemoved",EVENT_ARTIFICIAL_EFFECT_REMOVED,function(_,id) R:ArtificialEvent(id,false) end)
        end
        if EVENT_EFFECTS_FULL_UPDATE then
            em:RegisterForEvent(NAME.."FullEffects",EVENT_EFFECTS_FULL_UPDATE,function() R:QueueScan() end)
        end
        em:RegisterForEvent(NAME.."Active",EVENT_PLAYER_ACTIVATED,function() R:Activate() end)
        em:RegisterForEvent(NAME.."Inactive",EVENT_PLAYER_DEACTIVATED,function() R:Deactivate() end)
        -- Gamepad menu is the normal route; chat command is a diagnostics fallback.
        if SLASH_COMMANDS then SLASH_COMMANDS["/rbd"] = function(arg)
            if arg == "debug" then
                log("v"..VERSION.." api="..tostring(safe(GetAPIVersion))
                    .." registered="..#R.watches.." recent="..#R.recent
                    .." menu="..tostring(R.menuInstalled).." timer="..tostring(R.timerRunning))
                return
            end
            R:TryInstallMenu()
            if R.scene then SCENE_MANAGER:Push(SCENE_NAME)
            else log("menu unavailable") end
        end end
    end)
    if not ok then log("initialization error: "..tostring(err)) end
end
em:RegisterForEvent(NAME,EVENT_ADD_ON_LOADED,initialize)
