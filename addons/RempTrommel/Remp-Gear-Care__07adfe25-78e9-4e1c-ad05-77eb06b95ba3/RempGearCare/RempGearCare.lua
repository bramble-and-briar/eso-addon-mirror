-- Remp Gear Care, gamepad-first. No external libraries or background inventory scans.
local R = { name="RempGearCare", sceneName="rempGearCareScene", version="0.1.7", settingsSceneName="rempGearCareSettingsScene" }
RempGearCare=R
local ICON="RempGearCare/Art/gearcare.dds"
local function safe(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c,d,e=pcall(fn,...)
    if ok then return a,b,c,d,e end
end
local logged={}
local function report(key,err)
    if logged[key] then return end
    logged[key]=true
    if d then d("[RempGearCare] "..key..": "..tostring(err)) end
end
local lang=tostring(safe(GetCVar,"language.2") or "jp"):lower()
local jp=lang=="jp" or lang=="ja" or lang=="ja-jp"
local function L(a,b) return jp and a or b end
local TITLE=L("武具の手入れ","Gear Care")
local SETTINGS_TITLE=L("ホイール登録","Wheel registration")
local function fmt(n) return safe(zo_strformat,"<<1>>",n or "") or n or "" end
local function clamp(n,min,max) return math.max(min,math.min(max,n)) end
local function number(v) return type(v)=="number" and v or nil end
local slots={
    {"EQUIP_SLOT_MAIN_HAND",L("表・利き手","Front / Main"),1},
    {"EQUIP_SLOT_OFF_HAND",L("表・逆手","Front / Off"),1},
    {"EQUIP_SLOT_BACKUP_MAIN",L("裏・利き手","Back / Main"),1},
    {"EQUIP_SLOT_BACKUP_OFF",L("裏・逆手","Back / Off"),1},
    {"EQUIP_SLOT_HEAD",L("頭","Head"),2},
    {"EQUIP_SLOT_CHEST",L("胴","Chest"),2},
    {"EQUIP_SLOT_SHOULDERS",L("肩","Shoulders"),2},
    {"EQUIP_SLOT_WAIST",L("腰","Waist"),2},
    {"EQUIP_SLOT_HAND",L("手","Hands"),2},
    {"EQUIP_SLOT_LEGS",L("脚","Legs"),2},
    {"EQUIP_SLOT_FEET",L("足","Feet"),2},
}
local function gear(slot)
    if slot==nil then return {} end
    local link=safe(GetItemLink,BAG_WORN,slot)
    if not link or link=="" then return {slot=slot} end
    local r={slot=slot,link=link,uid=safe(Id64ToString,safe(GetItemUniqueId,BAG_WORN,slot)),name=fmt(safe(GetItemName,BAG_WORN,slot) or safe(GetItemLinkName,link)),
        icon=safe(GetItemLinkIcon,link)}
    local q=safe(GetItemLinkDisplayQuality,link)
    local col=q and safe(GetItemQualityColor,q)
    if col then r.color={safe(col.UnpackRGBA,col)} end
    if safe(IsItemChargeable,BAG_WORN,slot)==true then
        local n,m=safe(GetChargeInfoForItem,BAG_WORN,slot)
        if number(n) and number(m) and m>0 then r.kind="charge"; r.value=n; r.max=m end
    end
    if not r.kind and safe(DoesItemHaveDurability,BAG_WORN,slot)==true then
        local n=safe(GetItemCondition,BAG_WORN,slot)
        if number(n) then r.kind="repair"; r.value=n; r.max=100 end
    end
    if r.kind then r.percent=clamp(math.floor(100*r.value/r.max),0,100) end
    return r
end
local function supplyKind(slot)
    if SOUL_GEM_TYPE_FILLED~=nil and safe(IsItemSoulGem,SOUL_GEM_TYPE_FILLED,BAG_BACKPACK,slot)==true
        and safe(IsItemFromCrownStore,BAG_BACKPACK,slot)==false
        and safe(IsItemFromCrownCrate,BAG_BACKPACK,slot)==false then return "charge" end
    if safe(IsItemRepairKit,BAG_BACKPACK,slot)==true
        and safe(IsItemNonCrownRepairKit,BAG_BACKPACK,slot)==true
        and safe(IsItemNonGroupRepairKit,BAG_BACKPACK,slot)==true then return "repair" end
end
local function scanSupplies()
    local t={charge={},repair={},chargeCount=0,repairCount=0}
    for slot=0,(safe(GetBagSize,BAG_BACKPACK) or 0)-1 do
        local count=safe(GetSlotStackSize,BAG_BACKPACK,slot) or 0
        if count>0 then
            local kind=supplyKind(slot)
            if kind then
                t[kind][#t[kind]+1]={slot=slot,count=count}
                t[kind.."Count"]=t[kind.."Count"]+count
                if not t[kind.."Icon"] then
                    local link=safe(GetItemLink,BAG_BACKPACK,slot)
                    if link and link~="" then t[kind.."Icon"]=safe(GetItemLinkIcon,link) end
                end
            end
        end
    end
    return t
end
local function bestSupply(row,supplies)
    if not row or not supplies or not row.kind or row.value>=row.max then return nil end
    local fn=row.kind=="charge" and GetAmountSoulGemWouldChargeItem or GetAmountRepairKitWouldRepairItem
    local missing=row.max-row.value
    local best,bestGain,bestWaste
    for _,s in ipairs(supplies[row.kind]) do
        local amount=safe(fn,BAG_WORN,row.slot,BAG_BACKPACK,s.slot)
        if number(amount) and amount>0 then
            local gain=math.min(amount,missing)
            local waste=math.max(0,amount-missing)
            if not best or gain>bestGain or (gain==bestGain and waste<bestWaste) then
                best,bestGain,bestWaste=s,gain,waste
            end
        end
    end
    return best
end
local function blocked()
    return safe(IsUnitInCombat,"player")~=false or safe(IsUnitDead,"player")~=false
end
local function currentSlot()
    return number(safe(GetCurrentQuickslot))
end
local function slotType(slot)
    if HOTBAR_CATEGORY_QUICKSLOT==nil then return nil end
    return safe(GetSlotType,slot,HOTBAR_CATEGORY_QUICKSLOT)
end
-- Only an unused, non-active physical slot is overlaid. Native assignments are never edited.
local function eligible(slot)
    local active=currentSlot()
    return slot>0 and slot<=8 and active~=nil and slot~=active
        and ACTION_TYPE_NOTHING~=nil and slotType(slot)==ACTION_TYPE_NOTHING
end
-- All geometry is original, on a 1920x1080 logical canvas. Native fonts/item
-- textures and tooltip color constants are consumed at runtime, not packaged.
local W,H=1920,1080
local PW,PH=825,930 -- unchanged wheel-settings layout
-- Maintenance runs in a full-height band, with an independent width.
local GW,GH=320,994
local GX=46
local ROW_H,ROW_X=46,14
local ROW_W=GW-2*ROW_X
local BAR_X,BAR_Y,BAR_W,BAR_H=60,17,196,12
local LIST_TOP,LIST_BOTTOM,FOCUS_Y=185,982,540
local LIST_PAD,HEADER_H=8,27
local SCROLL_MS=110
local SUPPLY_LINE_Y=176
local C={bg={.036,.038,.04,.93},gold={.84,.75,.55,1},white={.96,.95,.91,1},
    muted={.64,.66,.65,1},line={.52,.47,.34,.9},track={.10,.105,.11,1},
    frame={.48,.46,.39,1},charge={.33,.65,.82,1},repair={.72,.69,.43,1},
    selected={.18,.165,.13,.94},clear={0,0,0,0}}
local function rgba(c,col) c:SetColor(unpack(col)) end
local function place(c,p,x,y,w,h)
    c:ClearAnchors(); c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y); c:SetDimensions(w,h)
end
-- Reuse the BACKDROP technique verified on PS5 in the user's own Build Sheet.
-- Blank game textures did not display in 0.1.0. Backdrops do not depend on them.
local function rect(p,x,y,w,h,col,level)
    local c=WINDOW_MANAGER:CreateControl(nil,p,CT_BACKDROP)
    place(c,p,x,y,w,h); c:SetDrawLayer(DL_BACKGROUND); c:SetDrawLevel(level or 2)
    c:SetCenterColor(unpack(col)); c:SetEdgeColor(0,0,0,0)
    return c
end
local function label(p,x,y,w,h,size,col,align)
    local c=WINDOW_MANAGER:CreateControl(nil,p,CT_LABEL)
    place(c,p,x,y,w,h)
    local font=size<=20 and "ZoFontGamepad20" or (size<=22 and "ZoFontGamepad22" or (size<=26 and "ZoFontGamepad25" or (size<=30 and "ZoFontGamepad27" or "ZoFontGamepad34")))
    c:SetFont(font); c:SetDrawLayer(DL_CONTROLS)
    c:SetVerticalAlignment(TEXT_ALIGN_CENTER); c:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    c:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS); c:SetMaxLineCount(1)
    rgba(c,col); return c
end
local function texture(p,x,y,w,h,path)
    local c=WINDOW_MANAGER:CreateControl(nil,p,CT_TEXTURE)
    place(c,p,x,y,w,h); c:SetDrawLayer(DL_CONTROLS); rgba(c,{1,1,1,1})
    if path then c:SetTexture(path) end
    return c
end
local function canvas(name)
    local c=WINDOW_MANAGER:CreateTopLevelWindow(name)
    c:SetHidden(true); c:SetMouseEnabled(false)
    c:SetDimensions(W,H); c:SetAnchor(CENTER,GuiRoot,CENTER)
    c:SetDrawTier(DT_MEDIUM or DT_LOW); c:SetDrawLevel(4)
    return c
end
local function colorFor(id,fallback)
    local r,g,b,a=safe(GetInterfaceColor,INTERFACE_COLOR_TYPE_ITEM_TOOLTIP,id)
    if type(r)=="number" and type(g)=="number" and type(b)=="number" then
        return {r,g,b,a or 1}
    end
    return fallback
end
local function barColor(kind)
    -- Inventory uses a teal meter in the gamepad reference. Use the game's
    -- durability gradient on both maintenance meters (same visual language).
    local fallback={.38,.75,.77,1}
    return colorFor(ITEM_TOOLTIP_COLOR_CONDITION_BAR_GRADIENT_START,fallback),
           colorFor(ITEM_TOOLTIP_COLOR_CONDITION_BAR_GRADIENT_END,fallback)
end
-- The original framed meter texture was visible on PS5; the transparent
-- fill texture was not. Use verified solid backdrops INSIDE the frame.
-- Each band follows the inner opening, including its short tapered end.
local METER_INNER_END={247,248,249,251,252,251,249,248,247}
local function renderMeter(row,v)
    local has=v.kind~=nil and v.percent~=nil
    row.frame:SetHidden(not has)
    local fraction=has and clamp(v.percent/100,0,1) or 0
    local startColor,endColor=barColor(v.kind)
    for i,fill in ipairs(row.fills) do
        -- Taper the moving end as well as the empty outline. At 100% each
        -- strip reaches its own inside edge, rather than leaving a dark tip.
        local inset=252-METER_INNER_END[i]
        local edge=2+250*fraction-inset*math.min(1,250*fraction/5)
        local width=(edge-2)*BAR_W/256
        fill:SetHidden(not has or width<=0)
        if has and width>0 then
            fill:SetWidth(width)
            local mix=(i-1)/8
            local shade= i==1 and .82 or (i==9 and .73 or (.98-.10*mix))
            fill:SetCenterColor((startColor[1]*(1-mix)+endColor[1]*mix)*shade,
                (startColor[2]*(1-mix)+endColor[2]*mix)*shade,
                (startColor[3]*(1-mix)+endColor[3]*mix)*shade,1)
        end
    end
end
-- Borrow the real inventory detail tooltip through its scene lifecycle.
-- Do not relocate, restyle, hook, or keep it after this scene closes.
function R:ReleaseDetail()
    local owner=self.detailOwner
    if not owner then return end
    local slot,fragment,bg=self.detailSlot,self.detailFragment,self.detailBg
    self.detailOwner=nil; self.detailSlot=nil; self.detailFragment=nil; self.detailBg=nil; self.detailKey=nil
    if safe(SCENE_MANAGER.GetCurrentScene,SCENE_MANAGER)==self.scene then
        safe(owner.ClearTooltip,owner,slot)
    end
    if fragment then safe(self.scene.RemoveTemporaryFragment,self.scene,fragment) end
    if bg then safe(self.scene.RemoveTemporaryFragment,self.scene,bg) end
end
function R:UpdateDetail(v)
    if not v or not v.link then self:ReleaseDetail(); return end
    if not self.detailReady or self.detailDisabled then return end
    if safe(SCENE_MANAGER.GetCurrentScene,SCENE_MANAGER)~=self.scene then return end
    local manager,slot=GAMEPAD_TOOLTIPS,GAMEPAD_LEFT_TOOLTIP
    if not manager or not slot or type(manager.LayoutBagItem)~="function" then return end
    local key=table.concat({v.slot,v.link,v.uid or "",v.value or "",v.max or ""},"|")
    if self.detailOwner and self.detailKey==key then return end
    local ok,result=pcall(function()
        if not self.detailOwner then
            local fragment=manager:GetTooltipFragment(slot)
            local bg=manager:GetTooltipBgFragment(slot)
            if not fragment or not bg or fragment:IsShowing() or bg:IsShowing() then return false end
            self.detailOwner=manager; self.detailSlot=slot; self.detailFragment=fragment; self.detailBg=bg
        end
        manager:LayoutBagItem(slot,BAG_WORN,v.slot,nil,{showSuppression=true})
        if not self.scene:HasFragment(self.detailFragment) then return false end
        if type(ZO_InventoryUtils_UpdateTooltipEquippedIndicatorText)=="function" then
            ZO_InventoryUtils_UpdateTooltipEquippedIndicatorText(slot,v.slot,GAMEPLAY_ACTOR_CATEGORY_PLAYER)
        end
        self.detailKey=key
        return true
    end)
    if not ok or not result then
        self:ReleaseDetail()
        if not ok then self.detailDisabled=true; report("item detail",result) end
    end
end
function R:CreateControls()
    if self.canvas then return end
    local c=canvas("RempGearCareCanvas")
    self.canvas=c
    local p=WINDOW_MANAGER:CreateControl(nil,c,CT_CONTROL)
    place(p,c,GX,0,GW,GH); self.panel=p
    rect(p,0,0,GW,GH,{.036,.038,.04,.88},0)
    -- The continuous band meets the game's bottom keybind strip.
    rect(p,0,0,1,GH,C.line,1); rect(p,GW-1,0,1,GH,C.line,1)
    local title=label(p,26,61,GW-52,54,34,C.white); title:SetText(TITLE)
    rect(p,26,119,GW-52,2,C.line,2)
    self.headers={
        label(p,27,LIST_TOP,GW-54,HEADER_H,22,C.gold),
        label(p,27,LIST_TOP,GW-54,HEADER_H,22,C.gold)
    }
    self.headers[1]:SetText(L("武器","WEAPONS")); self.headers[2]:SetText(L("防具","ARMOR"))
    self.rows={}
    for i=1,#slots do
        local r={}
        r.root=WINDOW_MANAGER:CreateControl(nil,p,CT_CONTROL)
        place(r.root,p,ROW_X,160,ROW_W,ROW_H)
        -- Compact summary: only icon, condition, and percentage.
        r.icon=texture(r.root,18,6,34,34)
        r.frame=texture(r.root,BAR_X,BAR_Y,BAR_W,BAR_H,"RempGearCare/Art/meterframe.dds")
        r.frame:SetDrawLayer(DL_BACKGROUND); r.frame:SetDrawLevel(4)
        rgba(r.frame,{.79,.80,.72,1})
        r.fills={}
        for n=1,9 do
            local fill=rect(r.root,BAR_X+2*BAR_W/256,BAR_Y+(n+3)*BAR_H/16,
                (METER_INNER_END[n]-2)*BAR_W/256,BAR_H/16,C.repair,6)
            fill:SetHidden(true); r.fills[n]=fill
        end
        r.pct=label(r.root,242,6,ROW_W-244,34,22,C.white,TEXT_ALIGN_RIGHT)
        self.rows[i]=r
    end
    self.emptyLabel=label(p,27,LIST_TOP+LIST_PAD,GW-54,54,25,C.muted)
    self.emptyLabel:SetText(L("装備がありません","No equipment"))
    rect(p,26,SUPPLY_LINE_Y,GW-52,1,C.line,2)
    self.supplyIcons={charge=texture(p,31,132,32,32),repair=texture(p,164,132,32,32)}
    self.supplyCounts={charge=label(p,74,125,86,46,25,C.white),repair=label(p,207,125,86,46,25,C.white)}
    self.inputOwner=WINDOW_MANAGER:CreateTopLevelWindow("RempGearCareInputOwner")
    self.inputOwner:SetDimensions(1,1); self.inputOwner:SetAnchor(CENTER,GuiRoot,CENTER)
    self.inputOwner:SetMouseEnabled(false); self.inputOwner:SetDrawTier(DT_HIGH)
    self.inputOwner:SetDrawLevel(100); self.inputOwner:SetHidden(true)
end
function R:ReadRows()
    local old=self.data and self.data[self.index]
    local previousIndex=self.index or 1
    self.data={}
    for _,def in ipairs(slots) do
        local v=gear(_G[def[1]])
        if v.link then
            v.group=def[3] -- Group by physical equipment slot, not by maintenance action.
            self.data[#self.data+1]=v
        end
    end
    -- Shields occupy weapon off-hand slots, even though their action is repair. Stable slot order.
    local sorted={}
    for group=1,2 do for _,v in ipairs(self.data) do if v.group==group then sorted[#sorted+1]=v end end end
    self.data=sorted
    self.index=clamp(previousIndex,1,math.max(1,#sorted))
    if old then
        for i,v in ipairs(sorted) do if v.slot==old.slot then self.index=i; break end end
    end
end
-- Keep every row visible when the list fits. If a future layout overflows,
-- scroll only as far as needed, with no empty leading or trailing space.
-- Supplies, heading and native tooltip never move.
function R:PlaceList(offset)
    self.listOffset=offset
    local function position(control,x,y,w,h,alpha)
        y=y+offset
        local edge=math.min(y-LIST_TOP,LIST_BOTTOM-y-h)
        local visible=edge>=0
        control:SetHidden(not visible)
        if visible then
            place(control,self.panel,x,y,w,h)
            control:SetAlpha(alpha*(self.listFits and 1 or clamp(edge/40,.05,1)))
        end
    end
    for group,h in ipairs(self.headers) do
        local y=self.headerPositions[group]
        if y then position(h,27,y,GW-54,HEADER_H,.94) else h:SetHidden(true) end
    end
    for i,r in ipairs(self.rows) do
        local y=self.rowPositions[i]
        if y then position(r.root,ROW_X,y,ROW_W,ROW_H,i==self.index and 1 or .72)
        else r.root:SetHidden(true) end
    end
end
function R:StopListAnimation()
    if self.panel then self.panel:SetHandler("OnUpdate",nil) end
    self.scrollTarget=nil
end
function R:ScrollToSelection(animate)
    local y=self.rowPositions[self.index]
    if not y then
        self:StopListAnimation(); self.listOffset=nil; self:PlaceList(0); return
    end
    local top=LIST_TOP+LIST_PAD
    local bottom=LIST_BOTTOM-LIST_PAD
    local minOffset=math.min(top,bottom-self.listHeight)
    local target=clamp(FOCUS_Y-y-ROW_H/2,minOffset,top)
    local start=self.listOffset
    if self.scrollTarget==target and animate==nil then return end
    if animate~=true or not start or start==target then
        self:StopListAnimation(); self:PlaceList(target); return
    end
    self.scrollTarget=target
    local started=GetFrameTimeMilliseconds()
    self.panel:SetHandler("OnUpdate",function()
        if not self.open then self:StopListAnimation(); return end
        local t=clamp((GetFrameTimeMilliseconds()-started)/SCROLL_MS,0,1)
        local ease=1-(1-t)^3
        self:PlaceList(start+(target-start)*ease)
        if t>=1 then self:StopListAnimation() end
    end)
end
function R:Render(animate)
    if not self.open or not self.data then return end
    local supplies=self.supplies
    for _,kind in ipairs({"charge","repair"}) do
        local actual=supplies[kind.."Icon"]
        if actual and actual~="" then self.supplyIconCache=self.supplyIconCache or {}; self.supplyIconCache[kind]=actual end
        local icon=actual or (self.supplyIconCache and self.supplyIconCache[kind])
            or (kind=="charge" and "RempGearCare/Art/gem.dds" or "RempGearCare/Art/kit.dds")
        self.supplyIcons[kind]:SetTexture(icon)
        self.supplyCounts[kind]:SetText(tostring(supplies[kind.."Count"]))
    end
    local y=0
    local group=0
    local rowPositions,headerPositions={},{}
    for i,r in ipairs(self.rows) do
        local v=self.data[i]
        if v then
            if group~=v.group then
                group=v.group; headerPositions[group]=y; y=y+HEADER_H
            end
            rowPositions[i]=y; y=y+ROW_H
            rgba(r.pct,C.white)
            r.icon:SetHidden(not v.icon or v.icon=="")
            if v.icon and v.icon~="" then r.icon:SetTexture(v.icon) end
            r.pct:SetText(v.percent and tostring(v.percent).."%" or "—")
            renderMeter(r,v)
        end
    end
    self.rowPositions=rowPositions; self.headerPositions=headerPositions
    self.listHeight=y
    self.listFits=y<=LIST_BOTTOM-LIST_TOP-2*LIST_PAD
    self:ScrollToSelection(animate)
    self.emptyLabel:SetHidden(#self.data>0)
    local v=self.data[self.index]
    self.choice=bestSupply(v,supplies)
    self:UpdateDetail(v)
    -- No passive status copy at the bottom; availability still gates the primary action.
    if self.keysAdded then safe(KEYBIND_STRIP.UpdateKeybindButtonGroup,KEYBIND_STRIP,self.keys) end
end
function R:Refresh()
    if not self.open then return end
    self:ReadRows(); self.supplies=scanSupplies(); self:Render(false)
end
function R:Action()
    if not self.open or self.pending then return end
    if self.scrollTarget then self:ScrollToSelection(false) end
    if blocked() then self.message=L("現在は実行できません","Unavailable now"); self:Render(); return end
    local previous=self.data[self.index]
    if not previous then return end
    local v=gear(previous.slot)
    -- Stale selection must never spend a consumable on newly swapped equipment.
    if v.link~=previous.link or v.kind~=previous.kind or v.uid~=previous.uid then
        self.message=L("装備が変更されました。再選択してください","Equipment changed; select again")
        self:Refresh(); return
    end
    local supplies=scanSupplies()
    local s=bestSupply(v,supplies)
    if not s then self:Refresh(); return end
    local fn=v.kind=="charge" and ChargeItemWithSoulGem or RepairItemWithRepairKit
    if type(fn)~="function" then self.message=L("apiを利用できません","API unavailable"); self:Render(); return end
    self.serial=(self.serial or 0)+1
    local token=self.serial
    self.pending={slot=v.slot,kind=v.kind,value=v.value,link=v.link,token=token}
    self.message=nil
    -- This call is made directly from the primary keybind, never from a timer.
    local ok,err=pcall(fn,BAG_WORN,v.slot,BAG_BACKPACK,s.slot)
    if not ok then
        self.pending=nil; report("action",err)
        self.message=L("実行できませんでした","Action failed"); self:Refresh(); return
    end
    self:Refresh()
    zo_callLater(function()
        if not self.open or not self.pending or self.pending.token~=token then return end
        local p=self.pending
        local updated=gear(p.slot)
        self.pending=nil
        if updated.kind==p.kind and updated.link==p.link and updated.value>p.value then
            self.message=L("完了","Completed")
        elseif updated.kind==p.kind and updated.value and updated.value>p.value then
            self.message=L("残量更新を確認","Condition updated")
        else
            self.message=L("反映を確認できませんでした","No change confirmed")
        end
        self:Refresh()
    end,700)
end
function R:Move(delta)
    if self.settingsOpen then self:SettingsMove(delta); return end
    if not self.open then return end
    if #self.data==0 then return end
    local nextIndex=clamp(self.index+delta,1,#self.data)
    if nextIndex==self.index then return end
    self.index=nextIndex
    self.message=nil; self:Render(true)
end
function R:Direction(delta,up)
    if not self.open and not self.settingsOpen then return false end
    if up then
        if self.padDir==delta then self.padDir=0; self.lastDir=0 end
    elseif self.padDir~=delta then
        self.padDir=delta; self.lastDir=delta; self.nextDir=GetFrameTimeMilliseconds()+350; self:Move(delta)
    end
    return true
end
function R:LayerUp(up) if not self.layerOwned then return false end; return self:Direction(-1,up) end
function R:LayerDown(up) if not self.layerOwned then return false end; return self:Direction(1,up) end
function R:UpdateDirectionalInput()
    if not self.open and not self.settingsOpen then return end
    local x,y
    if DIRECTIONAL_INPUT then x,y=safe(DIRECTIONAL_INPUT.GetXY,DIRECTIONAL_INPUT,ZO_DI_LEFT_STICK)
        if y==nil then y=safe(DIRECTIONAL_INPUT.GetY,DIRECTIONAL_INPUT,ZO_DI_LEFT_STICK) end end
    y=tonumber(y) or 0
    local delta=self.padDir~=0 and self.padDir or (y>.5 and -1 or (y<-.5 and 1 or 0))
    local now=GetFrameTimeMilliseconds()
    if delta==0 then self.lastDir=0
    elseif delta~=self.lastDir or now>=self.nextDir then
        local held=delta==self.lastDir
        self.lastDir=delta; self.nextDir=now+(held and 150 or 350); self:Move(delta)
    end
end
function R:ScheduleRefresh()
    if not self.open or self.refreshQueued then return end
    self.refreshQueued=true
    local generation=self.generation
    zo_callLater(function()
        if not self.open or self.generation~=generation then return end
        self.refreshQueued=false; self:Refresh()
    end,80)
end
function R:RegisterSceneEvents()
    local em=EVENT_MANAGER
    em:RegisterForEvent(self.name.."Slot",EVENT_INVENTORY_SINGLE_SLOT_UPDATE,function(_,bag)
        if bag==BAG_WORN or bag==BAG_BACKPACK then self:ScheduleRefresh() end
    end)
    em:RegisterForEvent(self.name.."Full",EVENT_INVENTORY_FULL_UPDATE,function() self:ScheduleRefresh() end)
    em:RegisterForEvent(self.name.."Combat",EVENT_PLAYER_COMBAT_STATE,function() self:Render() end)
end
function R:RemoveSceneEvents()
    local em=EVENT_MANAGER
    em:UnregisterForEvent(self.name.."Slot",EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    em:UnregisterForEvent(self.name.."Full",EVENT_INVENTORY_FULL_UPDATE)
    em:UnregisterForEvent(self.name.."Combat",EVENT_PLAYER_COMBAT_STATE)
end
local LAYER="RempGearCareInputLayer"
function R:StartLayer()
    if (not self.open and not self.settingsOpen) or self.layerOwned or safe(IsActionLayerActiveByName,LAYER)~=false then return end
    local n=safe(GetNumActionLayers) or 0
    for i=1,n do
        if safe(GetActionLayerNameByIndex,i)==LAYER then
            safe(PushActionLayerByName,LAYER)
            self.layerOwned=safe(IsActionLayerActiveByName,LAYER)==true
            break
        end
    end
end
function R:StopLayer()
    if self.layerOwned then
        safe(RemoveActionLayerByName,LAYER)
        self.layerOwned=safe(IsActionLayerActiveByName,LAYER)==true
        if self.layerOwned then report("input layer","failed to release; retry on hidden") end
    end
end
function R:Show()
    self:CreateControls()
    local gw,gh=GuiRoot:GetDimensions()
    self.canvas:SetScale(math.min(gw/W,gh/H))
    self.detailReady=false; self.detailDisabled=false
    self:StopListAnimation(); self.listOffset=nil
    self.open=true; self.generation=(self.generation or 0)+1
    self.index=1; self.padDir=0; self.lastDir=0; self.nextDir=0
    self.pending=nil; self.message=nil; self.refreshQueued=false
    self:Refresh()
    self.canvas:SetHidden(false); self.inputOwner:SetHidden(false)
    if DIRECTIONAL_INPUT then safe(DIRECTIONAL_INPUT.Activate,DIRECTIONAL_INPUT,self,self.inputOwner) end
    KEYBIND_STRIP:AddKeybindButtonGroup(self.keys); self.keysAdded=true
    local ok,err=pcall(KEYBIND_STRIP.AddKeybindButtonGroup,KEYBIND_STRIP,self.directions)
    self.dirsAdded=ok; if not ok then safe(KEYBIND_STRIP.RemoveKeybindButtonGroup,KEYBIND_STRIP,self.directions); report("direction keys",err) end
    self:RegisterSceneEvents()
    self:Render()
end
function R:Hide()
    self:StopListAnimation(); self.listOffset=nil
    self.detailReady=false; self:ReleaseDetail()
    self:StopLayer()
    self.open=false; self.pending=nil; self.refreshQueued=false
    self:RemoveSceneEvents()
    if DIRECTIONAL_INPUT then safe(DIRECTIONAL_INPUT.Deactivate,DIRECTIONAL_INPUT,self) end
    if self.keysAdded then safe(KEYBIND_STRIP.RemoveKeybindButtonGroup,KEYBIND_STRIP,self.keys); self.keysAdded=false end
    if self.dirsAdded then safe(KEYBIND_STRIP.RemoveKeybindButtonGroup,KEYBIND_STRIP,self.directions); self.dirsAdded=false end
    if self.canvas then self.canvas:SetHidden(true) end
    if self.inputOwner then self.inputOwner:SetHidden(true) end
    self.data=nil; self.supplies=nil; self.choice=nil
end
function R:OpenFromWheel()
    if self.open or self.wheelOpening then return end
    self.wheelOpening=true
    local selected=self.saved.wheelSlot
    zo_callLater(function()
        self.wheelOpening=false
        if not self.installed or self.open or self.settingsOpen or safe(IsInGamepadPreferredMode)~=true then return end
        if selected~=self.saved.wheelSlot or not eligible(selected) then return end
        -- The standard wheel callback has completed; do not change the active quickslot.
        local ok,err=pcall(SCENE_MANAGER.Show,SCENE_MANAGER,self.sceneName)
        if not ok then report("wheel open",err) end
    end,120)
end
function R:InstallWheel()
    if self.wheelInstalled then return end
    local wheel=UTILITY_WHEEL_GAMEPAD
    if not wheel or not wheel.menu or type(wheel.menu.AddEntry)~="function" or type(wheel.GetHotbarCategory)~="function" then return end
    local previous=wheel.menu.AddEntry
    wheel.menu.AddEntry=function(menu,name,inactiveIcon,activeIcon,callback,data,...)
        local s=R.saved and R.saved.wheelSlot or 0
        if s>0 and safe(wheel.GetHotbarCategory,wheel)==HOTBAR_CATEGORY_QUICKSLOT
            and type(data)=="table" and tonumber(data.slotNum)==s and eligible(s) then
            return previous(menu,TITLE,ICON,ICON,function() if R.saved.wheelSlot==s and eligible(s) then R:OpenFromWheel() end end,data,...)
        end
        return previous(menu,name,inactiveIcon,activeIcon,callback,data,...)
    end
    self.wheelInstalled=true
end
-- Settings preview: independent scene, never mutates an ESO hotbar.
-- Only the original eight physical positions are offered. Other addon pages
-- and entries remain owned by their respective addons.
function R:CreateSettingsControls()
    if self.settingsCanvas then return end
    local c=canvas("RempGearCareSettingsCanvas")
    self.settingsCanvas=c
    local p=WINDOW_MANAGER:CreateControl(nil,c,CT_CONTROL)
    place(p,c,56,52,PW,PH); self.settingsPanel=p
    rect(p,0,0,PW,PH,C.bg,0); rect(p,0,0,3,PH,C.line,1)
    local title=label(p,28,10,PW-56,58,34,C.white); title:SetText(SETTINGS_TITLE)
    rect(p,28,72,PW-56,2,C.line,2)
    local hint=label(p,28,94,PW-56,35,25,C.muted)
    hint:SetText(L("空き枠を選択してください","Choose an empty slot"))
    self.previewSlots={}
    local cx,cy,rad=PW/2,410,214
    for i=1,8 do
        local a=(i-1)*math.pi/4
        local x,y=cx+math.sin(a)*rad,cy-math.cos(a)*rad
        local r={}
        r.root=WINDOW_MANAGER:CreateControl(nil,p,CT_CONTROL)
        place(r.root,p,x-55,y-55,110,110)
        r.border=rect(r.root,0,0,110,110,C.frame,2)
        r.bg=rect(r.root,3,3,104,104,C.track,3)
        r.icon=texture(r.root,21,7,68,68)
        r.num=label(r.root,5,78,100,27,20,C.white,TEXT_ALIGN_CENTER)
        r.num:SetText(tostring(i))
        r.selected=rect(r.root,0,0,110,4,C.gold,5)
        r.active=label(r.root,0,0,110,28,20,C.gold,TEXT_ALIGN_CENTER)
        self.previewSlots[i]=r
    end
    self.previewCenter=label(p,cx-150,cy-38,300,50,27,C.white,TEXT_ALIGN_CENTER)
    self.previewCenter2=label(p,cx-150,cy+12,300,38,22,C.muted,TEXT_ALIGN_CENTER)
    rect(p,28,730,PW-56,2,C.line,2)
    self.settingsStatus=label(p,30,746,PW-60,42,25,C.white)
    self.settingsDetail=label(p,30,798,PW-60,36,22,C.muted)
end
function R:RenderSettings()
    if not self.settingsOpen then return end
    local active=currentSlot()
    local saved=self.saved.wheelSlot
    for i,r in ipairs(self.previewSlots) do
        local isSaved=(i==saved)
        local isSelected=(i==self.settingsIndex)
        local icon
        if isSaved and eligible(i) then icon=ICON
        elseif slotType(i)~=ACTION_TYPE_NOTHING then icon=safe(GetSlotTexture,i,HOTBAR_CATEGORY_QUICKSLOT) end
        r.icon:SetHidden(not icon or icon=="")
        if icon and icon~="" then r.icon:SetTexture(icon) end
        r.selected:SetHidden(not isSelected)
        r.border:SetCenterColor(unpack(isSelected and C.gold or C.frame))
        r.bg:SetCenterColor(unpack(isSelected and C.selected or C.track))
        r.active:SetText(active==i and L("使用中","Active") or (isSaved and L("登録済","Set") or ""))
    end
    self.previewCenter:SetText(TITLE)
    self.previewCenter2:SetText(saved>0 and (L("登録枠：","Slot: ")..saved) or L("未登録","Off"))
    local i=self.settingsIndex
    local detail
    if not eligible(i) then
        detail=active==i and L("現在のアクティブ枠です","Current active slot") or L("アイテム登録済み、または使用不可","Assigned or unavailable")
    elseif saved==i then detail=L("登録済み","Registered")
    else detail=L("登録できます","Available") end
    self.settingsStatus:SetText(self.settingsMessage or (L("スロット ","Slot ")..i.."  /  "..detail))
    local slotName=fmt(safe(GetSlotName,i,HOTBAR_CATEGORY_QUICKSLOT))
    self.settingsDetail:SetText(slotName~="" and slotName or L("既存のスロット設定は変更しません","Existing slot assignments are not changed"))
    if self.settingsKeysAdded then safe(KEYBIND_STRIP.UpdateKeybindButtonGroup,KEYBIND_STRIP,self.settingsKeys) end
end
function R:SettingsMove(delta)
    if not self.settingsOpen then return end
    self.settingsIndex=(self.settingsIndex-1+delta)%8+1
    self.settingsMessage=nil; self:RenderSettings()
end
function R:AssignWheel()
    if not self.settingsOpen or not eligible(self.settingsIndex) then return end
    local ok,err=pcall(self.InstallWheel,self)
    if not ok then report("wheel integration",err) end
    if not self.wheelInstalled then
        self.settingsMessage=L("ホイールに連携できません","Wheel integration unavailable")
    else
        self.saved.wheelSlot=self.settingsIndex
        self.settingsMessage=L("登録しました","Registered")
    end
    self:RenderSettings()
end
function R:ClearWheel()
    if not self.settingsOpen then return end
    self.saved.wheelSlot=0
    self.settingsMessage=L("登録を解除しました","Registration removed")
    self:RenderSettings()
end
function R:ShowSettings()
    self:CreateControls(); self:CreateSettingsControls()
    local gw,gh=GuiRoot:GetDimensions()
    self.settingsCanvas:SetScale(math.min(gw/W,gh/H))
    self.settingsOpen=true
    self.settingsIndex=self.saved.wheelSlot>0 and self.saved.wheelSlot or 1
    self.settingsMessage=nil; self.padDir=0; self.lastDir=0; self.nextDir=0
    self.settingsCanvas:SetHidden(false); self.inputOwner:SetHidden(false)
    if DIRECTIONAL_INPUT then safe(DIRECTIONAL_INPUT.Activate,DIRECTIONAL_INPUT,self,self.inputOwner) end
    KEYBIND_STRIP:AddKeybindButtonGroup(self.settingsKeys); self.settingsKeysAdded=true
    local ok,err=pcall(KEYBIND_STRIP.AddKeybindButtonGroup,KEYBIND_STRIP,self.directions)
    self.dirsAdded=ok
    if not ok then safe(KEYBIND_STRIP.RemoveKeybindButtonGroup,KEYBIND_STRIP,self.directions); report("settings direction keys",err) end
    self:RenderSettings()
end
function R:HideSettings()
    self:StopLayer(); self.settingsOpen=false
    if DIRECTIONAL_INPUT then safe(DIRECTIONAL_INPUT.Deactivate,DIRECTIONAL_INPUT,self) end
    if self.settingsKeysAdded then safe(KEYBIND_STRIP.RemoveKeybindButtonGroup,KEYBIND_STRIP,self.settingsKeys); self.settingsKeysAdded=false end
    if self.dirsAdded then safe(KEYBIND_STRIP.RemoveKeybindButtonGroup,KEYBIND_STRIP,self.directions); self.dirsAdded=false end
    if self.settingsCanvas then self.settingsCanvas:SetHidden(true) end
    if self.inputOwner then self.inputOwner:SetHidden(true) end
end
function R:OpenSettings()
    if self.settingsOpen then return end
    if type(SCENE_MANAGER.Push)=="function" then SCENE_MANAGER:Push(self.settingsSceneName)
    else SCENE_MANAGER:Show(self.settingsSceneName) end
end
-- Optional bridge to an already installed console addon-settings provider.
-- Core and the settings preview also work standalone, without any library.
function R:InstallSettingsBridge()
    if self.settingsBridge or not self.settingsScene then return end
    local lib=LibHarvensAddonSettings
    if not lib or type(lib.AddAddon)~="function" or not lib.ST_BUTTON then return end
    local panel=lib:AddAddon("Remp Gear Care "..self.version,{allowRefresh=false})
    if not panel or type(panel.AddSettings)~="function" then return end
    panel:AddSettings({{type=lib.ST_BUTTON,label=SETTINGS_TITLE,buttonText=L("設定","Configure"),
        clickHandler=function() self:OpenSettings() end}})
    self.settingsBridge=true
    if self.settingsEntry then
        for i=#ZO_MENU_ENTRIES,1,-1 do
            if ZO_MENU_ENTRIES[i]==self.settingsEntry then table.remove(ZO_MENU_ENTRIES,i); break end
        end
        self.settingsEntry=nil
    end
end
local function addSceneFragments(scene)
    if FRAGMENT_GROUP and FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW then scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    else
        if GAMEPAD_UI_MODE_FRAGMENT then scene:AddFragment(GAMEPAD_UI_MODE_FRAGMENT) end
        if UI_SHORTCUTS_ACTION_LAYER_FRAGMENT then scene:AddFragment(UI_SHORTCUTS_ACTION_LAYER_FRAGMENT) end
    end
    if GAMEPAD_MENU_SOUND_FRAGMENT then scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT) end
    if MINIMIZE_CHAT_FRAGMENT then scene:AddFragment(MINIMIZE_CHAT_FRAGMENT) end
end
function R:InstallSettingsScene()
    self.settingsKeys={alignment=KEYBIND_STRIP_ALIGN_LEFT,
        {name=L("登録","Register"),keybind="UI_SHORTCUT_PRIMARY",
            enabled=function() return self.settingsOpen and eligible(self.settingsIndex) end,callback=function() self:AssignWheel() end},
        {name=L("登録解除","Clear registration"),keybind="UI_SHORTCUT_SECONDARY",
            enabled=function() return self.saved.wheelSlot>0 end,callback=function() self:ClearWheel() end},
        {name=L("戻る","Back"),keybind="UI_SHORTCUT_NEGATIVE",callback=function() SCENE_MANAGER:HideCurrentScene() end}
    }
    local scene=ZO_Scene:New(self.settingsSceneName,SCENE_MANAGER)
    self.settingsScene=scene; addSceneFragments(scene)
    scene:RegisterCallback("StateChange",function(_,new)
        if new==SCENE_SHOWING then
            local ok,err=pcall(self.ShowSettings,self)
            if not ok then report("settings",err); pcall(self.HideSettings,self); SCENE_MANAGER:HideCurrentScene() end
        elseif new==SCENE_SHOWN then self:StartLayer()
        elseif new==SCENE_HIDING then self:HideSettings()
        elseif new==SCENE_HIDDEN then if not self.open and not self.settingsOpen then self:StopLayer() end end
    end)
    -- Keep an independent temporary entry until the optional provider is present.
    local e=ZO_GamepadEntryData:New(L("ギアケア設定（検証用）","Gear Care Settings (test)"),ICON)
    e:SetIconTintOnSelection(true); e:SetIconDisabledTintOnSelection(true)
    e.id=self.name.."Settings"; e.data={name=L("ギアケア設定（検証用）","Gear Care Settings (test)"),scene=self.settingsSceneName}
    self.settingsEntry=e; table.insert(ZO_MENU_ENTRIES,e)
    local ok,err=pcall(self.InstallSettingsBridge,self)
    if not ok then report("addon settings bridge",err) end
end
function R:Install()
    if self.installed then return end
    if not ZO_MENU_ENTRIES or not MAIN_MENU_GAMEPAD or not SCENE_MANAGER then return end
    self.saved=ZO_SavedVars:NewCharacterIdSettings("RempGearCareSaved",1,nil,{wheelSlot=0})
    self.saved.wheelSlot=clamp(math.floor(tonumber(self.saved.wheelSlot) or 0),0,8)
    self.keys={alignment=KEYBIND_STRIP_ALIGN_LEFT,
        {name=function()
            local v=self.data and self.data[self.index]
            return v and v.kind=="charge" and L("チャージ","Charge") or (v and v.kind=="repair" and L("修理","Repair") or L("メンテナンス","Maintain"))
        end,keybind="UI_SHORTCUT_PRIMARY",enabled=function() return self.open and not self.pending and self.choice~=nil and not blocked() end,
            callback=function() self:Action() end},
        {name=L("閉じる","Close"),keybind="UI_SHORTCUT_NEGATIVE",callback=function() SCENE_MANAGER:HideCurrentScene() end},
    }
    self.directions={alignment=KEYBIND_STRIP_ALIGN_LEFT,
        {keybind="UI_SHORTCUT_INPUT_UP",ethereal=true,handlesKeyUp=true,callback=function(up) if not self.layerOwned then self:Direction(-1,up) end end},
        {keybind="UI_SHORTCUT_INPUT_DOWN",ethereal=true,handlesKeyUp=true,callback=function(up) if not self.layerOwned then self:Direction(1,up) end end},
    }
    local scene=ZO_Scene:New(self.sceneName,SCENE_MANAGER)
    self.scene=scene
    addSceneFragments(scene)
    scene:RegisterCallback("StateChange",function(_,new)
        if new==SCENE_SHOWING then
            local ok,err=pcall(self.Show,self)
            if not ok then report("show",err); pcall(self.Hide,self); SCENE_MANAGER:HideCurrentScene() end
        elseif new==SCENE_SHOWN then self:StartLayer(); self.detailReady=true; self:UpdateDetail(self.data and self.data[self.index])
        elseif new==SCENE_HIDING then self:Hide()
        elseif new==SCENE_HIDDEN then if not self.open and not self.settingsOpen then self:StopLayer() end end
    end)
    local entry=ZO_GamepadEntryData:New(TITLE,ICON)
    entry:SetIconTintOnSelection(true); entry:SetIconDisabledTintOnSelection(true)
    entry.id=self.name; entry.data={name=TITLE,scene=self.sceneName}
    local pos=#ZO_MENU_ENTRIES+1
    for i,item in ipairs(ZO_MENU_ENTRIES) do
        if ZO_MENU_MAIN_ENTRIES and item.id==ZO_MENU_MAIN_ENTRIES.CHARACTER then pos=i+1; break end
    end
    table.insert(ZO_MENU_ENTRIES,pos,entry)
    self.installed=true
    local settingsOk,settingsErr=pcall(self.InstallSettingsScene,self)
    if not settingsOk then report("settings scene",settingsErr) end
    if self.saved.wheelSlot>0 then
        local ok,err=pcall(self.InstallWheel,self)
        if not ok then report("wheel integration",err) end
    end
end
EVENT_MANAGER:RegisterForEvent(R.name,EVENT_ADD_ON_LOADED,function(_,addon)
    if addon~=R.name then return end
    EVENT_MANAGER:UnregisterForEvent(R.name,EVENT_ADD_ON_LOADED)
    local ok,err=pcall(R.Install,R)
    if not ok then report("init",err) end
    -- One retry after all addons and the wheel have initialized; no periodic checks.
    EVENT_MANAGER:RegisterForEvent(R.name.."Ready",EVENT_PLAYER_ACTIVATED,function()
        EVENT_MANAGER:UnregisterForEvent(R.name.."Ready",EVENT_PLAYER_ACTIVATED)
        local success,e=pcall(function() R:Install(); R:InstallSettingsBridge(); if R.saved and R.saved.wheelSlot>0 then R:InstallWheel() end end)
        if not success then report("init retry",e) end
        if not R.installed then report("menu","not available") end
        if R.saved and R.saved.wheelSlot>0 and not R.wheelInstalled then report("wheel","not available") end
    end)
end)
