local D=AutoStylistData
local themes=D.themes
local slots={OUTFIT_SLOT_CHEST,OUTFIT_SLOT_LEGS,OUTFIT_SLOT_SHOULDERS,OUTFIT_SLOT_WAIST,OUTFIT_SLOT_HANDS,OUTFIT_SLOT_FEET,OUTFIT_SLOT_HEAD}
local function catalog(o)
    local pool,dyes={},{}
    for _,k in ipairs(slots) do
        pool[k]={}
        local m=o:GetSlotManipulator(k)
        local cat=m and m:GetRestyleSlotData():GetCollectibleCategoryData()
        if cat then
            local hidden=GetOutfitSlotDataHiddenOutfitStyleCollectibleId(k)
            for _,c in ipairs(cat:GetAllCollectibleDataObjects({ZO_CollectibleData.IsUnlocked})) do
                local id=c:GetId()
                if id~=hidden and c:IsOutfitStyle() and c:IsArmorStyle() and GetEligibleOutfitSlotsForCollectible(id)==k and not c:IsBlocked(GAMEPLAY_ACTOR_CATEGORY_PLAYER) then
                    local style=GetOutfitStyleItemStyleId(c:GetReferenceId())
                    local family=style and style>0 and GetItemStyleName(style) or ""
                    local name=c:GetName()
                    local v={id=id,weight=c:GetVisualArmorType(),family=family,name=name}
                    D.label(v,style)
                    if not v.skin then pool[k][#pool[k]+1]=v end
                end
            end
        end
    end
    for i=1,GetNumDyes() do
        local name,known,rarity,_,_,r,g,b,_,id=GetDyeInfo(i)
        if known and id>0 and rarity~=DYE_RARITY_MATERIAL then
            dyes[#dyes+1]=D.lab({id=id,name=name,r=r*255,g=g*255,b=b*255})
        end
    end
    return pool,dyes
end

local rows={}
local names={"Chest","Legs","Shoulders","Waist","Hands","Feet","Head","Primary","Secondary","Accent"}
local panel,title,info,summary
local theme=D.randomId
local session,queued,disarm
local weightNames={L="Light",M="Medium",H="Heavy"}
local function refreshWeights(i)
    local selected=session and session.weights[i]
    for code,b in pairs(rows[i].weights) do
        local on=code==selected
        if on then b:SetNormalFontColor(1,1,1,1)
        else b:SetNormalFontColor(.66,.66,.66,1) end
    end
end

local function updateLock()
    local look=session and session.history[#session.history]
    local pins=session and session.pins or {}
    for i,row in ipairs(rows) do
        local item=look and (i<=7 and look.parts[slots[i]] or i>7 and look.colors[i-7])
        if i<=7 then refreshWeights(i) end
        if i<=7 then row.eyeState(item and item.hidden) end
        row.check:SetHidden(not item)
        ZO_CheckButton_SetCheckState(row.check,pins[i]~=nil)
    end
end

local function current()
    if not ZO_RESTYLE_SCENE or not ZO_RESTYLE_SCENE:IsShowing() then return end
    local sheet=ZO_RESTYLE_STATION_KEYBOARD:GetCurrentSheet()
    if sheet and sheet:GetRestyleMode()==RESTYLE_MODE_OUTFIT then return sheet:GetCurrentOutfitManipulator() end
end

local function showDetails(message,look)
    updateLock()
    title(theme,look~=nil)
    info:SetText(message)
    summary:SetText(look and "Press Cycle looks for previews." or "Select a numbered player outfit.")
    for i,row in ipairs(rows) do
        local p=look and (i<=7 and look.parts[slots[i]] or i>7 and look.colors[i-7])
        row.detail=nil
        if p and i<=7 then
            local m=p.meta
            row.detail=p.hidden and "Hidden by Outfit Station. Unlock to shuffle." or (m and m.name or (p.family~="" and p.family or "Unclassified")).."  /  "..p.material
                .."\n"..(m and m.source or "Live collection").."\n"..(m and m.tags or "Fallback by name and weight")
        elseif p then
            local depth=p.L<.4 and "Dark" or p.L<.72 and "Midtone" or "Light"
            local chroma=math.sqrt(p.A*p.A+p.B*p.B)
            local tone=chroma<.03 and "neutral" or chroma<.1 and "muted" or "vivid"
            row.detail=depth.." / "..tone.."  "..string.format("#%02X%02X%02X",math.floor(p.r+.5),math.floor(p.g+.5),math.floor(p.b+.5))
                .."\nSwatch only. Finish varies by material."
        end
        row.term=p and zo_strformat("<<C:1>>",p.name) or nil
        row.label:SetText(row.term or "—")
        row.icon:SetHidden(not p)
        if p then
            if i<=7 then row.icon:SetTexture(GetCollectibleIcon(p.id))
            else row.icon:SetColor(p.r/255,p.g/255,p.b/255,1) end
        end
    end
end

local function search(term)
    local box=ZO_RESTYLE_STATION_KEYBOARD.contentSearchEditBox
    if box and current() and term then
        if box:GetText()==term then term="" end
        box:SetText(term)
    end
end

-- Apply pins to a copy so older history entries keep their own choices.
local function withPins(source)
    local p=session.pins
    local look={parts={},colors={},theme=source.theme,pal=source.pal}
    for i,k in ipairs(slots) do look.parts[k]=p[i] or source.parts[k] end
    for i=1,3 do look.colors[i]=p[i+7] or source.colors[i] end
    return look
end

local function sameLook(a,b)
    for _,k in ipairs(slots) do
        if a.parts[k]~=b.parts[k] then return false end
    end
    for i=1,3 do if a.colors[i]~=b.colors[i] then return false end end
    return true
end

local function act(action)
    if queued then disarm() end
    local o=current()
    if not o then session=nil; showDetails("Choose Outfit 1 or another outfit."); return end
    if session and o~=session.owner then session=nil end
    if action=="back" then
        if not session or #session.history<2 then info:SetText("No earlier suggestions."); return end
        local history=session.history
        local i=#history-1
        local earlier
        while i>0 do
            earlier=withPins(history[i])
            if not sameLook(earlier,history[#history]) then break end
            i=i-1
        end
        if i==0 then info:SetText("No earlier unlocked variation."); return end
        while #history>i do table.remove(history) end
        if not sameLook(earlier,history[i]) then history[i]=earlier end
    else
        if not session then
            local pool,dyes=catalog(o)
            session={owner=o,pool=pool,dyes=dyes,history={},pins={},weights={},filtered={},covered={}}
        end
        local history=session.history
        local last=history[#history]
        local t=D.choice(theme)
        local look={parts={},theme=theme,pal=1}
        look.parts=D.outfit(session,t,slots,last)
        if not next(look.parts) then session=nil; showDetails("No unlocked armor styles found."); return end
        local spec
        if t.randomMode then
            local total=#themes*3
            look.pal=math.random(total)
            if last and last.theme==theme and look.pal==last.pal then
                look.pal=look.pal%total+1
            end
            spec=themes[math.ceil(look.pal/3)][4+(look.pal-1)%3]
        else
            if last and last.theme==theme then look.pal=last.pal%3+1 end
            spec=t[3+look.pal]
        end
        look.colors=D.palette(session.dyes,spec,session.pins,history)
        history[#history+1]=look
        if #history>30 then table.remove(history,1) end
    end
    local look=session.history[#session.history]
    theme=look.theme
    local message
    if session.lock then message="Colors locked  /  Styles only"
    elseif #look.colors==0 then message="No unlocked dyes. Styles only."
    elseif theme==D.randomId then message="Random  /  All unlocked styles"
    else message="Palette "..look.pal.." / 3   •   Suggestions" end
    showDetails(message,look)
    return true
end

-- A request only lives until the next keyboard station opening.
-- ESO builds the model itself in its station OnShown handler.
local report="No preview requested this session."
local function arm(index)
    report="Queued "..D.choice(theme)[1].." for outfit "..index
    queued={index=index,theme=theme,expires=GetFrameTimeSeconds()+180}
end

disarm=function() queued=nil end

local function prepare(o,look)
    local changes={}
    for _,color in ipairs(look.colors) do
        local _,known=GetDyeInfoById(color.id)
        if not known then return end
    end
    for _,k in ipairs(slots) do
        local p=look.parts[k]
        if p then
            local c=ZO_COLLECTIBLE_DATA_MANAGER:GetCollectibleDataById(p.id)
            local m=o:GetSlotManipulator(k)
            local hide=p.hidden and p.id>0 and p.id==GetOutfitSlotDataHiddenOutfitStyleCollectibleId(k)
            if not m or (not hide and (not c or not c:IsUnlocked() or not c:IsArmorStyle()
                or c:IsBlocked(GAMEPLAY_ACTOR_CATEGORY_PLAYER)
                or GetEligibleOutfitSlotsForCollectible(p.id)~=k))
                or m.pendingCollectibleId~=m:GetPendingCollectibleId()
                or m.pendingItemMaterialIndex~=m:GetPendingItemMaterialIndex() then return end
            local before={m:GetRestyleSlotData():GetPendingDyes()}
            if #before~=3 then return end
            local mask={AreDyeChannelsDyeableForOutfitSlotData(GAMEPLAY_ACTOR_CATEGORY_PLAYER,k,p.id)}
            local colors={}
            local mat=p.mat or ZO_OUTFIT_STYLE_DEFAULT_ITEM_MATERIAL_INDEX or 1
            local dirty=m.pendingCollectibleId~=p.id or m.pendingItemMaterialIndex~=mat
            for i=1,3 do
                colors[i]=mask[i] and look.colors[i] and look.colors[i].id or before[i]
                if colors[i]~=before[i] then dirty=true end
            end
            if dirty then
                changes[#changes+1]={slot=k,m=m,id=p.id,mat=mat,colors=colors,mask=mask,
                    oldId=m.pendingCollectibleId,oldMat=m.pendingItemMaterialIndex,oldColors=before}
            end
        end
    end
    return changes
end

local function putDyes(t,p,colors)
    SetPendingSlotDyes(RESTYLE_MODE_OUTFIT,t.index,p.slot,colors[1],colors[2],colors[3])
end

local function rollback(t)
    local restored=true
    for _,p in ipairs(t.changes) do
        if p.started then
            p.m.pendingCollectibleId,p.m.pendingItemMaterialIndex=p.oldId,p.oldMat
            if not pcall(putDyes,t,p,p.oldColors) then restored=false end
            if not pcall(ClearOutfitSlotPreviewElementFromPreviewCollection,p.slot) then restored=false end
        end
    end
    t.owner:OnSlotPendingDataChanged()
    ApplyChangesToPreviewCollectionShown()
    return restored
end

local function stage(t,waitForClick)
    for _,p in ipairs(t.changes) do
        p.started=true
        -- The station owns these transient Lua fields. Never submit an outfit change.
        p.m.pendingCollectibleId,p.m.pendingItemMaterialIndex=p.id,p.mat
        putDyes(t,p,p.colors)
    end
    if not waitForClick then t.owner:OnSlotPendingDataChanged() end
end

local function matches(t)
    for _,p in ipairs(t.changes) do
        local id,mat,a,b,c=GetOutfitSlotInfoForOutfitSlotInPreviewCollection(p.slot)
        if id~=p.id or p.m:GetPendingCollectibleId()~=p.id then
            return false,"slot "..p.slot.." expected "..p.id..", preview "..tostring(id)..", pending "..tostring(p.m:GetPendingCollectibleId())
        end
        local rendered={a,b,c}
        local pending={p.m:GetRestyleSlotData():GetPendingDyes()}
        for i=1,3 do
            if pending[i]~=p.colors[i] or (p.mask[i] and rendered[i]~=p.colors[i]) then
                return false,"slot "..p.slot.." dye "..i.." expected "..p.colors[i]..", preview "..tostring(rendered[i])..", pending "..tostring(pending[i])
            end
        end
    end
    return true
end

local attempt,notice
local function fail(t,reason)
    attempt=nil
    local ok,result=pcall(rollback,t)
    ok=ok and result
    notice=ok and reason or "Discard station edits. Do not apply."
    if not ok then d("Auto Stylist: unable to restore the starting look. Discard station edits.") end
end

local live,active,liveButton
local function stageLook(o,look)
    local changes=prepare(o,look)
    if not changes then notice="Styles or dyes unavailable."; return end
    if #changes==0 then notice="Already wearing this look."; return end
    attempt={index=o:GetOutfitIndex(),owner=o,changes=changes,look=look}
    stage(attempt)
end

-- Never discard a pending change we did not make, even on a weapon slot.
local function ownsPending(o,t)
    if not t or t.owner~=o or o:GetOutfitIndex()~=t.index then return false end
    local expected={}
    for _,p in ipairs(t.changes) do
        local m=p.m
        if o:GetSlotManipulator(p.slot)~=m or m:GetPendingCollectibleId()~=p.id
            or m:GetPendingItemMaterialIndex()~=p.mat or m:GetCurrentCollectibleId()~=p.oldId
            or m:GetCurrentItemMaterialIndex()~=p.oldMat then return false end
        local data=m:GetRestyleSlotData()
        local pending,base={data:GetPendingDyes()},{data:GetCurrentDyes()}
        for i=1,3 do
            if pending[i]~=p.colors[i] or base[i]~=p.oldColors[i] then return false end
        end
        expected[p.slot]=true
    end
    for k,m in o:SlotManipulatorIterator() do
        if not expected[k] and m:IsAnyChangePending() then return false end
    end
    return true
end

local function onOpening()
    if not queued then return end
    local q=queued
    disarm()
    if GetFrameTimeSeconds()>q.expires then notice="Request expired."; return end
    local o=current()
    if not o or o:GetOutfitIndex()~=q.index or GetInteractionType()~=INTERACTION_DYE_STATION then
        notice="Wrong outfit or mode. Request canceled."
        return
    end
    if o:IsAnyChangePending() then notice="Existing edits left alone."; return end
    theme=q.theme
    act("new")
    if not session then notice="No usable armor styles."; return end
    stageLook(o,session.history[#session.history])
end

local function finish()
    if attempt then
        local t=attempt
        local ok,loaded,detail=pcall(matches,t)
        if current()==t.owner and ok and loaded then
            active=t
            report=D.choice(theme)[1].." (outfit "..t.index..")"
            attempt=nil
            notice="Preview loaded. Check cost before Apply."
        else
            report=tostring(detail or loaded)
            d("Auto Stylist: "..report)
            fail(t,"Preview failed. Starting look restored.")
        end
    elseif queued then
        disarm()
        notice="Station opening missed. No changes."
    end
    local look=session and session.history[#session.history]
    showDetails(notice or "Choose a theme, then Cycle looks.",look)
    if notice then report=notice.." "..report end
    if look then summary:SetText("Use ESO to apply or discard.") end
    notice=nil
    panel:SetHidden(false)
end

-- The gold border is mouse-transparent. The real dye button always receives
-- the player's normal mouse-up. No native handler is replaced or invoked here.
local marker,target,channel,click,owner
local edges={}
local eventKey="AutoStylistCycle"
local docked,preferButton=nil,true
local caption,shade
-- Only Secondary has no siblings anchored to it. Keep its original parent,
-- handlers and visual children. The footer lives below the draggable window.
-- The seven icons share one native secondary swatch. Anchor the column
-- just outside the movable window so the window never eats its mouse-up.
local rail
local displayOrder={7,3,1,5,4,2,6,8,9,10}
-- The native swatch, frame, hover highlight and pooled change indicator
-- inherit this alpha. The separate eye and caption controls stay visible.
local function dockInput(c,a,b,row)
    local saved={control=c,anchors={a,b},row=row}
    if c.GetAlpha and c.SetAlpha then
        saved.alpha=c:GetAlpha()
        c:SetAlpha(.001)
    end
    return saved
end
local function releaseButton(saved)
    if not saved then return end
    local c=saved.control
    if saved.alpha~=nil then c:SetAlpha(saved.alpha) end
    c:ClearAnchors()
    for _,a in ipairs(saved.anchors) do
        c:SetAnchor(a[2],a[3],a[4],a[5],a[6],a[7])
    end
    if saved.exposed then
        c:SetHidden(true)
        local row=saved.row
        if row and ZO_Dyeing_RefreshDyeableSlotControlDyes then
            ZO_Dyeing_RefreshDyeableSlotControlDyes(row:GetDyeControls(),row:GetRestyleSlotData())
        end
    end
end
local function releaseRail()
    if rail then
        releaseButton(rail)
        rail=nil
        for i=1,7 do rows[i].eye:SetMouseEnabled(true) end
    end
end
-- ESO hides its dye swatches when a piece has no dye channels. While
-- docked, the two controls are the preview inputs even with all armor hidden.
local function showInput(saved)
    if saved and saved.control:IsHidden() then
        saved.exposed=true
        saved.control:SetHidden(false)
    end
end
local function refreshInputs()
    if not live or not KEYBOARD_DYEING_FRAGMENT:IsShowing() then return end
    showInput(docked)
    showInput(rail)
end
local function dockEyes(sheet)
    if rail or not docked then return end
    for _,k in ipairs(slots) do
        local row=sheet.slots[k]
        local c=row and row:GetDyeControls()[2]
        if c and c~=target and c:IsMouseEnabled() and c.GetNumAnchors and c:GetNumAnchors()==2 then
            local a,b={c:GetAnchor(0)},{c:GetAnchor(1)}
            if a[1] and b[1] then
                rail=dockInput(c,a,b,row)
                c:ClearAnchors()
                c:SetAnchor(TOPLEFT,rows[7].eye,TOPLEFT,0,0)
                c:SetAnchor(BOTTOMRIGHT,rows[6].eye,BOTTOMRIGHT,0,0)
                for i=1,7 do rows[i].eye:SetMouseEnabled(false) end
                refreshInputs()
                return
            end
        end
    end
end
local function eyeAtCursor()
    local _,y=WINDOW_MANAGER:GetUIMousePosition()
    local _,top,_,bottom=rail.control:GetScreenRect()
    if bottom<=top or y<top or y>bottom then return end
    return displayOrder[math.min(7,1+math.floor(7*(y-top)/(bottom-top)))]
end

local function undock()
    releaseRail()
    releaseButton(docked)
    docked=nil
    shade:SetHidden(true)
    caption:SetHidden(true)
end

local function dock(c,row)
    if docked and docked.control==c then return true end
    if not c.GetNumAnchors or c:GetNumAnchors()~=2 then return false end
    local a,b={c:GetAnchor(0)},{c:GetAnchor(1)}
    if not a[1] or not b[1] then return false end
    undock()
    c:ClearAnchors()
    docked=dockInput(c,a,b,row)
    c:SetAnchor(TOPLEFT,panel,BOTTOMLEFT,10,6)
    c:SetAnchor(BOTTOMRIGHT,panel,BOTTOMRIGHT,-10,46)
    if c:GetWidth()<210 or c:GetHeight()<30 then
        undock()
        return false
    end
    return true
end

local function updatePrompt()
    local locked=session and session.lock
    local shown=active and session and active.look==session.history[#session.history]
    if docked then
        caption:SetText(shown and (locked and "Next style" or "Next look") or "Preview look")
        caption:SetHidden(false)
        shade:SetHidden(false)
        summary:SetText(shown and "Click below to cycle again." or "Click Preview look below.")
    else
        summary:SetText(shown and "Click gold box again for next look" or "Click the marked dye to preview.")
    end
    info:SetText(locked and "Colors locked  /  Styles only" or "Preview only. Review cost before Apply.")
end

local browsing
local function stop(reason,keepBrowser)
    browsing=keepBrowser and owner or nil
    EVENT_MANAGER:UnregisterForEvent(eventKey,EVENT_GLOBAL_MOUSE_DOWN)
    EVENT_MANAGER:UnregisterForEvent(eventKey,EVENT_GLOBAL_MOUSE_UP)
    live=false
    undock()
    target,owner=nil,nil
    marker:SetHidden(true)
    liveButton:SetText(browsing and "Resume cycling" or "Cycle looks")
    if reason then
        report=reason
        info:SetText(reason)
        summary:SetText("Cycling paused.")
    end
end

local function mark()
    refreshInputs()
    local sheet=ZO_RESTYLE_STATION_KEYBOARD:GetCurrentSheet()
    if preferButton then
        for n,k in ipairs(slots) do
            local row=sheet.slots[k]
            local c=row and row:GetDyeControls()[2]
            if c and (not rail or rail.control~=c) and c:IsMouseEnabled() then
                local ok,moved=pcall(dock,c,row)
                if ok and moved then refreshInputs(); break end
                undock()
                preferButton=false
                break
            end
        end
        if not docked or docked.control:IsHidden() then preferButton=false end
    end
    if not preferButton then undock() end
    for i=1,3 do
        for n,k in ipairs(slots) do
            local row=sheet.slots[k]
            local control=row and row:GetDyeControls()[i]
            if control and (not docked or control==docked.control) and not control:IsHidden() and control:IsMouseEnabled() then
                target,channel=control,i
                if docked then dockEyes(sheet) end
                marker:ClearAnchors()
                if docked then marker:SetAnchorFill(control)
                else marker:SetAnchor(CENTER,control,CENTER,0,0) end
                local extra=docked and 0 or 8
                local w,h=control:GetWidth()+extra,control:GetHeight()+extra
                if not docked then marker:SetDimensions(w,h) end
                for j,edge in ipairs(edges) do
                    edge:SetHidden(docked~=nil)
                    if j<=2 then edge:SetDimensions(w,docked and 2 or 3)
                    else edge:SetDimensions(docked and 2 or 3,h) end
                end
                marker:SetHidden(false)
                updatePrompt()
                if docked then
                    report="Button ready."
                else
                    report="Ready. Click the gold "..names[n].." dye square, channel "..i.."."
                    summary:SetText("Click gold box on "..names[n].." to preview")
                end
                return
            end
        end
    end
    stop("No visible armor dye square.")
end

-- The style browser hides Dyes. Keep tracking this outfit while the native
-- preview control is undocked, and only resume on a player click.

local function manualPiece(k,id,mat)
    if not id or id<=0 then return end
    if id==GetOutfitSlotDataHiddenOutfitStyleCollectibleId(k) then
        local c=ZO_COLLECTIBLE_DATA_MANAGER:GetCollectibleDataById(id)
        return {id=id,mat=mat,name=c and c.GetName and c:GetName() or "Hidden",
            hidden=true,fam="",family="",w="?",material="hidden"}
    end
    for _,item in ipairs(session.pool[k]) do
        if item.id==id then
            local copy={}
            for key,value in pairs(item) do copy[key]=value end
            copy.mat=mat
            return copy
        end
    end
end

-- Reconcile against the last verified preview. Validate the entire candidate
-- first so an unrelated edit can never become part of a later rollback.
local function acceptStyles(o)
    if attempt or not session or session.owner~=o then return false end
    local prev=active
    if prev and (prev.owner~=o or prev.index~=o:GetOutfitIndex()) then return false end
    local previous,accepted={},{}
    if prev then
        for _,p in ipairs(prev.changes) do previous[p.slot]=p end
    end
    local look=session.history[#session.history]
    local candidate={owner=o,index=o:GetOutfitIndex(),changes={},look=prev and prev.look}
    local changed
    for i,k in ipairs(slots) do
        local m=o:GetSlotManipulator(k)
        local old=previous[k]
        if m then
            local id,mat=m:GetPendingCollectibleId(),m:GetPendingItemMaterialIndex()
            local baseId,baseMat=m:GetCurrentCollectibleId(),m:GetCurrentItemMaterialIndex()
            local data=m:GetRestyleSlotData()
            local base,colors={data:GetCurrentDyes()},{data:GetPendingDyes()}
            if old then
                if old.m~=m or baseId~=old.oldId or baseMat~=old.oldMat then return false end
                for j=1,3 do if base[j]~=old.oldColors[j] then return false end end
            end
            local expectedId,expectedMat=baseId,baseMat
            if old then expectedId,expectedMat=old.id,old.mat end
            if id~=expectedId or mat~=expectedMat then
                local item=manualPiece(k,id,mat)
                if not item then return false end
                local mask={AreDyeChannelsDyeableForOutfitSlotData(GAMEPLAY_ACTOR_CATEGORY_PLAYER,k,id)}
                for j=1,3 do
                    local expected=old and old.colors[j] or base[j]
                    if colors[j]~=expected and (mask[j] or colors[j]~=base[j]) then return false end
                end
                accepted[i]=item
                changed=i
                if m:IsAnyChangePending() then
                    candidate.changes[#candidate.changes+1]={slot=k,m=m,id=id,mat=mat,colors=colors,
                        oldId=baseId,oldMat=baseMat,oldColors=base,started=true}
                end
            elseif old then
                candidate.changes[#candidate.changes+1]=old
            end
        elseif old then return false end
    end
    if not changed or not ownsPending(o,candidate) then return false end
    for i,item in pairs(accepted) do
        session.covered[i]=nil
        session.pins[i]=item
        look.parts[slots[i]]=item
    end
    active=candidate
    showDetails("Manual style locked.",look)
    if live then mark() elseif browsing then summary:SetText("Click Resume cycling to continue.") end
    info:SetText(names[changed].." locked. Uncheck to shuffle.")
    return true
end

-- If a suggestion is waiting for its first preview, update only this row.
-- Never mutate a verified look or make a native station edit from a letter.
local function refreshSuggestion(i)
    local look=session.history[#session.history]
    local k=slots[i]
    local wanted=session.weights[i]
    if not wanted or session.pins[i] or (active and active.look==look) then return end
    if look.parts[k] and look.parts[k].w==wanted then return end
    local parts=D.outfit(session,D.choice(look.theme),slots,look,i)
    look.parts[k]=parts[k]
    showDetails("Weight updated.",look)
    if live then updatePrompt() end
end

local function chooseWeight(i,code)
    if attempt then return end
    if not session or current()~=session.owner then
        if not act("new") then return end
    end
    local k=slots[i]
    if session.weights[i]==code then
        session.weights[i]=nil
        session.filtered[k]=nil
    else
        local matches={}
        for _,item in ipairs(session.pool[k]) do
            if item.w==code then matches[#matches+1]=item end
        end
        if #matches==0 then
            info:SetText(names[i].." has no unlocked "..weightNames[code]:lower().." styles.")
            return
        end
        session.weights[i]=code
        session.filtered[k]=matches
    end
    refreshWeights(i)
    refreshSuggestion(i)
    local selected=session.weights[i]
    local note=selected and weightNames[selected] or "Automatic"
    if session.pins[i] then note=note.." after unlocking" end
    info:SetText(names[i].."  /  "..note)
end

-- The native dye click renders the staged copy. Keep the verified preview
-- untouched until then so the next click changes only the chosen slot.
local function toggleEye(i,direct)
    if attempt then return end
    local o=current()
    if not o then info:SetText("Choose a numbered outfit first."); return end
    if not session or session.owner~=o then
        if not act("new") then return end
    end
    if o:IsAnyChangePending() and not ownsPending(o,active) and not acceptStyles(o) then
        info:SetText("Review other pending edits first.")
        return
    end
    local history=session.history
    local look=history[#history]
    local k=slots[i]
    local piece=look.parts[k]
    local showing=piece and piece.hidden
    local nextPiece
    if showing then
        local old=session.covered[i]
        nextPiece=old and old.piece
        if not nextPiece or (not old.pin and session.weights[i] and nextPiece.w~=session.weights[i]) then
            local prior=session.pins[i]
            session.pins[i]=nil
            nextPiece=D.outfit(session,D.choice(look.theme),slots,look,i)[k]
            session.pins[i]=prior
        end
        if not nextPiece then info:SetText("No unlocked "..names[i].." style."); return end
        session.pins[i]=old and old.pin or nil
        session.covered[i]=nil
    else
        local id=GetOutfitSlotDataHiddenOutfitStyleCollectibleId(k)
        local c=id and id>0 and ZO_COLLECTIBLE_DATA_MANAGER:GetCollectibleDataById(id)
        if not c or not c:IsUnlocked() or c:IsBlocked(GAMEPLAY_ACTOR_CATEGORY_PLAYER) then
            info:SetText("Hide "..names[i].." is unavailable.")
            return
        end
        nextPiece=manualPiece(k,id,ZO_OUTFIT_STYLE_DEFAULT_ITEM_MATERIAL_INDEX or 1)
        session.covered[i]={piece=piece,pin=session.pins[i]}
        session.pins[i]=nextPiece
    end
    local copy=withPins(look)
    copy.parts[k]=nextPiece
    history[#history]=copy
    showDetails("Visibility updated.",copy)
    if direct then return true end
    if live then mark()
    elseif browsing then summary:SetText("Click Resume cycling to continue.") end
    info:SetText(names[i]..(showing and " shown" or " hidden and locked").." on next preview.")
end

local function buildEye(wm,row,i)
    local eye=wm:CreateControlFromVirtual("AutoStylistEye"..i,row,"ZO_DefaultTextButton")
    row.eye=eye
    eye:SetDimensions(26,29)
    eye:SetAnchor(RIGHT,row,LEFT,-9,0)
    eye:SetDrawTier(DT_HIGH)
    local back=wm:CreateControl(nil,eye,CT_TEXTURE)
    back:SetAnchorFill(eye)
    back:SetMouseEnabled(false)
    back:SetColor(.045,.054,.067,1)
    back:SetDrawLayer(DL_OVERLAY)
    back:SetDrawLevel(5)
    local icon=wm:CreateControl(nil,eye,CT_TEXTURE)
    icon:SetAnchor(CENTER,eye,CENTER,0,0)
    icon:SetDimensions(21,21)
    icon:SetDrawLayer(DL_OVERLAY)
    icon:SetDrawLevel(6)
    icon:SetTexture("EsoUI/Art/Icons/heraldrycrests_misc_eye_01.dds")
    icon:SetMouseEnabled(false)
    local slash=wm:CreateControl(nil,eye,CT_LINE)
    slash:SetAnchor(TOPLEFT,eye,TOPLEFT,4,5)
    slash:SetAnchor(BOTTOMRIGHT,eye,BOTTOMRIGHT,-4,-5)
    slash:SetThickness(2)
    slash:SetDrawLevel(7)
    slash:SetDrawLayer(DL_OVERLAY)
    slash:SetColor(1,.95,.85,1)
    slash:SetMouseEnabled(false)
    row.eyeState=function(hidden)
        slash:SetHidden(not hidden)
        icon:SetColor(1,1,1,hidden and .4 or .85)
    end
    row.eyeState(false)
    eye:SetHandler("OnClicked",function() toggleEye(i) end)
    eye:SetHandler("OnMouseEnter",function(control)
        InitializeTooltip(InformationTooltip,control,TOP,0,-6,BOTTOM)
        local look=session and session.history[#session.history]
        local p=look and look.parts[slots[i]]
        SetTooltipText(InformationTooltip,(p and p.hidden and "Show " or "Hide and lock ")..names[i].." on next preview")
    end,"AutoStylist")
    eye:SetHandler("OnMouseExit",function() ClearTooltip(InformationTooltip) end,"AutoStylist")
end

local function buildWeights(wm,row,i)
    row.weights={}
    for n,letter in ipairs({"L","M","H"}) do
        local code=letter
        local b=wm:CreateControlFromVirtual("AutoStylistWeight"..i..code,row,"ZO_DefaultTextButton")
        row.weights[code]=b
        b:SetDimensions(14,26)
        b:SetAnchor(LEFT,row,LEFT,63+(n-1)*14,0)
        b:SetFont("ZoFontGameSmall")
        b:SetText(code)
        b:SetHandler("OnClicked",function() chooseWeight(i,code) end)
        b:SetHandler("OnMouseEnter",function(control)
            InitializeTooltip(InformationTooltip,control,TOP,0,-6,BOTTOM)
            local text=names[i].."  /  "..weightNames[code]
            if session and session.weights[i]==code then text=text.."\nClick again for automatic weight."
            else text=text.."\nUse this weight for new looks." end
            if session and session.pins[i] then text=text.."\nThe current style stays locked." end
            SetTooltipText(InformationTooltip,text)
        end,"AutoStylist")
        b:SetHandler("OnMouseExit",function() ClearTooltip(InformationTooltip) end,"AutoStylist")
    end
    refreshWeights(i)
end

local function changeLock(i)
    if attempt or not session or current()~=session.owner then updateLock(); return end
    local look=session.history[#session.history]
    local p=session.pins
    local item=i<=7 and look.parts[slots[i]] or i>7 and look.colors[i-7]
    if p[i] and p[i].hidden then session.covered[i]=nil end
    if p[i] then p[i]=nil elseif item then p[i]=item end
    if i<=7 and not p[i] then refreshSuggestion(i) end
    session.lock=p[8] and p[9] and p[10] and true or nil
    updateLock()
    if live then updatePrompt() end
    info:SetText(names[i]..(p[i] and " locked" or " unlocked"))
end

local function restoreTool(t)
    local ui=ZO_DYEING_KEYBOARD
    if ui:GetActiveTool()==ui.fillTool and t.tool then
        ZO_MenuBar_SelectDescriptor(ui.toolsTabs,t.tool)
        if t.color then ui:SetSelectedDyeId(t.color) end
    end
end

-- Dye All also paints visible weapons and pieces with no suggested style.
-- We only start with a clean sheet, so cleared preview slots show their saved colors.
local function restoreExtras(t)
    local changed=false
    for _,p in ipairs(t.extras) do
        local colors={p.m:GetRestyleSlotData():GetPendingDyes()}
        if colors[t.channel]~=p.colors[t.channel] and colors[t.channel]==t.dye then
            colors[t.channel]=p.colors[t.channel]
            putDyes(t,p,colors)
            if not p.m:IsAnyChangePending() then
                ClearOutfitSlotPreviewElementFromPreviewCollection(p.slot)
            end
            changed=true
        end
    end
    if changed then
        t.owner:OnSlotPendingDataChanged()
        ApplyChangesToPreviewCollectionShown()
    end
end

local function cancelClick(message)
    local t=click
    click=nil
    if t then
        pcall(restoreTool,t)
        if current()==t.owner then pcall(restoreExtras,t) end
    end
    if attempt then fail(attempt,message) end
    stop(notice or message)
    notice=nil
end

local function verifyClick(t)
    if t~=click then return end
    restoreTool(t)
    if current()~=t.owner then
        click,attempt=nil,nil
        stop("Outfit changed. Check edits before Apply.")
        return
    end
    restoreExtras(t)
    local ok,why=matches(t)
    if not ok then
        cancelClick("Click failed. Check edits before Apply.")
        report=report.." "..tostring(why)
        d("Auto Stylist: "..report)
        return
    end
    click,attempt=nil,nil
    active=t
    if not ownsPending(t.owner,t) then
        stop("Extra edits detected. Review all slots.")
        return
    end
    mark()
    if live then
        report="Verified "..D.choice(theme)[1].." palette "..t.look.pal
        updatePrompt()
    end
end

local function beginClick(eyeIndex)
    local o=current()
    local ui=ZO_DYEING_KEYBOARD
    if not session or session.owner~=o or not o or o~=owner or not ui:GetActiveTool() or GetInteractionType()~=INTERACTION_DYE_STATION then
        stop("Select your outfit and Dyes.")
        return
    end
    if not o:IsAnyChangePending() then active=nil
    elseif not ownsPending(o,active) and not acceptStyles(o) then
        stop("Manual edits detected. Cycling paused.")
        return
    end
    if eyeIndex then
        if not toggleEye(eyeIndex,true) then
            releaseRail()
            zo_callLater(function() if live and not click then mark() end end,150)
            return
        end
    elseif active and active.look==session.history[#session.history] then
        if not act("new") then stop("No new look available."); return end
    end
    local look=session.history[#session.history]
    if not look.colors[channel] then stop("No unlocked dye for this channel."); return end
    if active then
        local prev=active
        active=nil
        if not rollback(prev) or o:IsAnyChangePending() then stop("Discard pending changes in ESO."); return end
    end
    local changes=prepare(o,look)
    if not changes or #changes==0 then stop("Choose a different look."); return end
    local t={owner=o,index=o:GetOutfitIndex(),changes=changes,look=look,extras={},
        channel=channel,dye=look.colors[channel].id,tool=ui:GetActiveTool(),color=ui:GetSelectedDyeId()}
    local list=ZO_Dyeing_GetSlotsForRestyleSet(RESTYLE_MODE_OUTFIT,t.index)
    for _,data in ipairs(list) do
        local k=data:GetRestyleSlotType()
        local m=o:GetSlotManipulator(k)
        if m and not look.parts[k] and not data:ShouldBeHidden() then
            t.extras[#t.extras+1]={m=m,slot=k,colors={data:GetPendingDyes()}}
        end
    end
    click,attempt=t,t
    ZO_MenuBar_SelectDescriptor(ui.toolsTabs,ui.fillTool)
    ui:SetSelectedDyeId(t.dye)
    if ui:GetActiveTool()~=ui.fillTool or ui:GetSelectedDyeId()~=t.dye then
        cancelClick("Dye All unavailable.")
        return
    end
    stage(t,true)
    report="Waiting for the dye square click."
    zo_callLater(function()
        if click==t then cancelClick("Click timed out. Check pending changes.") end
    end,4000)
end

local function onDown(_,button)
    if not live or click then return end
    local control=WINDOW_MANAGER:GetMouseOverControl()
    local parent=control and control.GetParent and control:GetParent()
    local eyeIndex
    if rail and (control==rail.control or parent==rail.control) then
        if button==MOUSE_BUTTON_INDEX_LEFT then eyeIndex=eyeAtCursor() end
        if not eyeIndex then
            releaseRail()
            zo_callLater(function() if live and not click then mark() end end,150)
            return
        end
    elseif button~=MOUSE_BUTTON_INDEX_LEFT or (control~=target and parent~=target) then return end
    local ok,err=pcall(beginClick,eyeIndex)
    if not ok then
        cancelClick("Could not stage. Review station edits.")
        report=tostring(err)
        d("Auto Stylist: "..report)
    end
end

local function onUp(_,button)
    if not click or button~=MOUSE_BUTTON_INDEX_LEFT then return end
    local t=click
    zo_callLater(function()
        if t~=click then return end
        local ok,err=pcall(verifyClick,t)
        if not ok then
            cancelClick("Check all dyes. Discard unexpected edits.")
            report=tostring(err)
            d("Auto Stylist: "..report)
        end
    end,1)
end

local function navigate(action)
    if attempt then return end
    if not act(action) then
        if not session then stop("Choose a numbered outfit.") end
        return
    end
    if live then
        if current()==owner then mark() else stop("Outfit changed.") end
    end
end

local function toggleLive()
    if attempt then return end
    if live then stop("Preview unchanged."); return end
    local o=current()
    if not o then stop("Select a numbered outfit."); return end
    if queued then disarm() end
    if not session or session.owner~=o then
        if not act("new") then return end
    end
    if not o:IsAnyChangePending() then active=nil
    elseif not ownsPending(o,active) and not acceptStyles(o) then
        stop("Check weapon, dye or other edits.")
        return
    end
    if not session.history[#session.history].colors[1] then stop("Unlock a dye before cycling."); return end
    local station=ZO_RESTYLE_STATION_KEYBOARD
    if not KEYBOARD_DYEING_FRAGMENT:IsShowing() and station.dyeCategoryNode then
        station.categoryTree:SelectNode(station.dyeCategoryNode)
    end
    if not KEYBOARD_DYEING_FRAGMENT:IsShowing() or not ZO_DYEING_KEYBOARD:GetActiveTool() then
        stop("Open Dyes, then click Cycle looks.")
        return
    end
    live,owner,browsing=true,o,nil
    liveButton:SetText("Stop cycling")
    EVENT_MANAGER:RegisterForEvent(eventKey,EVENT_GLOBAL_MOUSE_DOWN,onDown)
    EVENT_MANAGER:RegisterForEvent(eventKey,EVENT_GLOBAL_MOUSE_UP,onUp)
    mark()
end

local function audit()
    local o=current()
    if not o then d("Select a numbered outfit at a keyboard Outfit Station first."); return end
    local pool,dyes
    if session and session.owner==o then pool,dyes=session.pool,session.dyes
    else pool,dyes=catalog(o) end
    local result={styles={},dyes={},unclassified={},version=1000}
    local total,matched,families=0,0,{}
    for i,k in ipairs(slots) do
        result.styles[names[i]]={}
        for _,v in ipairs(pool[k]) do
            total=total+1
            local meta=v.meta
            local label=meta and meta.name or v.family
            if meta then matched=matched+1; families[label]=true
            else result.unclassified[v.id]=v.name end
            result.styles[names[i]][v.id]={name=v.name,family=label,weight=v.w,source=meta and meta.source or "In-game fallback"}
        end
    end
    for _,v in ipairs(dyes) do result.dyes[v.id]={name=v.name,r=v.r,g=v.g,b=v.b} end
    local count=0
    for _ in pairs(families) do count=count+1 end
    AutoStylistAudit=result
    d("Auto Stylist • "..#themes.." presets • "..#dyes.." unlocked dyes • "..count.." labeled families")
    d(matched.." of "..total.." usable armor pieces labeled. "..(total-matched).." use fallback matching.")
    d("Saved after reload or logout in SavedVariables/AutoStylist.lua.")
end

local function findTheme(arg)
    if arg=="random" then return D.randomId end
    local number=tonumber(arg)
    if number and themes[number] then return number end
    local prefix,partial
    for i,t in ipairs(themes) do
        local name=t[1]:lower()
        if name==arg then return i end
        local start=name:find(arg,1,true)
        if start==1 and not prefix then prefix=i end
        if start and not partial then partial=i end
    end
    return prefix or partial
end

local function command(arg)
    arg=string.lower(arg or ""):match("^%s*(.-)%s*$")
    if arg=="audit" then audit();return end
    if arg=="status" then d("Auto Stylist 1.0.0: "..report); return end
    if arg=="box" or arg=="button" then
        if not attempt then
            preferButton=arg=="button"
            if live then mark() end
        end
        return
    end
    if arg=="cancel" then disarm(); report="Canceled."; d("Auto Stylist: queue cleared."); return end
    if arg~="" then
        if attempt then return end
        local found=findTheme(arg)
        if not found then d("No preset found."); return end
        if ZO_RESTYLE_SCENE:IsShowing() then
            theme=found
            navigate("new")
            title(theme)
        else
            local index=GetEquippedOutfitIndex(GAMEPLAY_ACTOR_CATEGORY_PLAYER)
            if not index or index<1 then d("Auto Stylist: equip a numbered outfit first."); return end
            theme=found
            arm(index)
            d("Auto Stylist: "..D.choice(theme)[1].." queued. Open a keyboard Outfit Station within 3 minutes. /stylist cancel to clear.")
        end
        return
    end
    if ZO_RESTYLE_SCENE:IsShowing() then
        if not attempt then stop(); panel:SetHidden(not panel:IsHidden()) end
        return
    end
    d("Auto Stylist: /stylist nightblade or /stylist <number> to dress on your next station visit.")
    d(#themes.." presets. Use the theme library to browse or search.")
end

local function build()
    local wm=WINDOW_MANAGER
    marker=wm:CreateTopLevelWindow("AutoStylistDyeMarker")
    marker:SetHidden(true)
    marker:SetMouseEnabled(false)
    marker:SetDrawTier(DT_HIGH)
    for i,anchor in ipairs({TOP,BOTTOM,LEFT,RIGHT}) do
        local edge=wm:CreateControl(nil,marker,CT_TEXTURE)
        edge:SetMouseEnabled(false)
        edge:SetAnchor(anchor,marker,anchor,0,0)
        edge:SetColor(1,.8,.08,1)
        edges[i]=edge
    end
    shade=wm:CreateControl(nil,marker,CT_TEXTURE)
    shade:SetAnchorFill(marker)
    shade:SetColor(.045,.054,.067,1)
    shade:SetMouseEnabled(false)
    shade:SetHidden(true)
    caption=wm:CreateControl(nil,marker,CT_LABEL)
    caption:SetAnchor(CENTER,marker,CENTER,0,0)
    caption:SetFont("ZoFontWinH3")
    caption:SetColor(.93,.9,.75,1)
    caption:SetDrawLayer(DL_OVERLAY)
    caption:SetMouseEnabled(false)
    caption:SetHidden(true)
    panel=wm:CreateTopLevelWindow("AutoStylistPanel")
    panel:SetDimensions(410,460)
    panel:SetAnchor(BOTTOM,GuiRoot,BOTTOM,-245,-92)
    panel:SetClampedToScreen(true)
    panel:SetClampedToScreenInsets(44,0,0,50)
    panel:SetMouseEnabled(true)
    panel:SetMovable(true)
    panel:SetHidden(true)
    local bg=wm:CreateControl(nil,panel,CT_BACKDROP)
    bg:SetAnchorFill(panel)
    bg:SetCenterColor(.035,.045,.06,.97)
    bg:SetEdgeColor(.64,.51,.31,1)
    local function label(y,font)
        local l=wm:CreateControl(nil,panel,CT_LABEL)
        l:SetAnchor(TOP,panel,TOP,0,y)
        l:SetDimensions(390,26)
        l:SetFont(font)
        l:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        l:SetMaxLineCount(1)
        return l
    end
    local header=label(7,"ZoFontGameSmall")
    header:SetText("A U T O   S T Y L I S T")
    header:SetColor(.84,.71,.46,1)
    title=D.makePicker(panel,function(idx)
        if attempt then return end
        theme=idx
        navigate("new")
        title(theme)
    end)
    summary=label(66,"ZoFontGame")
    info=label(392,"ZoFontGameSmall")
    -- Keep recipe and pin indices independent of the visual order.
    for position,i in ipairs(displayOrder) do
        local name=names[i]
        local row=wm:CreateControl(nil,panel,CT_CONTROL)
        rows[i]=row
        row:SetDimensions(362,28)
        row:SetAnchor(TOPLEFT,panel,TOPLEFT,9,92+(position-1)*29+(position>7 and 6 or 0))
        local slot=wm:CreateControl(nil,row,CT_LABEL)
        slot:SetAnchor(LEFT,row,LEFT,3,0)
        slot:SetFont("ZoFontGameSmall")
        slot:SetColor(.84,.71,.46,1)
        slot:SetText(name)
        row.icon=wm:CreateControl(nil,row,CT_TEXTURE)
        row.icon:SetAnchor(LEFT,row,LEFT,i<=7 and 129 or 79,0)
        row.icon:SetDimensions(24,24)
        row.label=wm:CreateControl(nil,row,CT_LABEL)
        row.label:SetAnchor(LEFT,row,LEFT,i<=7 and 160 or 110,0)
        row.label:SetFont("ZoFontGame")
        row.label:SetWidth(i<=7 and 202 or 252)
        if i<=7 then buildWeights(wm,row,i) end
        if i<=7 then buildEye(wm,row,i) end
        row.label:SetMaxLineCount(1)
        local index=i
        local check=wm:CreateControlFromVirtual("AutoStylistPin"..i,panel,"ZO_CheckButton")
        check:SetDimensions(24,24)
        check:SetAnchor(LEFT,row,RIGHT,4,0)
        check:SetHidden(true)
        row.check=check
        ZO_CheckButton_SetToggleFunction(check,function() changeLock(index) end)
        check:SetHandler("OnMouseEnter",function(control)
            InitializeTooltip(InformationTooltip,control,LEFT,6,0,RIGHT)
            local verb=session and session.pins[index] and "Unlock " or "Lock "
            SetTooltipText(InformationTooltip,verb..names[index]..(index<=7 and " style" or " dye"))
        end,"AutoStylist")
        check:SetHandler("OnMouseExit",function() ClearTooltip(InformationTooltip) end,"AutoStylist")
        row:SetMouseEnabled(true)
        row:SetHandler("OnMouseUp",function(control,button,inside)
            if inside and button==MOUSE_BUTTON_INDEX_LEFT then search(control.term) end
        end)
        row:SetHandler("OnMouseEnter",function(control)
            if control.term then
                control.label:SetColor(1,.8,.45,1)
                InitializeTooltip(InformationTooltip,control,TOP,0,-6,BOTTOM)
                SetTooltipText(InformationTooltip,control.term..(control.detail and ("\n"..control.detail) or ""))
            end
        end)
        row:SetHandler("OnMouseExit",function(control)
            control.label:SetColor(1,1,1,1)
            ClearTooltip(InformationTooltip)
        end)
    end
    local function button(id,text,x,y,w,fn)
        local b=wm:CreateControlFromVirtual("AutoStylist"..id,panel,"ZO_DefaultButton")
        b:SetDimensions(w,30)
        b:SetAnchor(TOPLEFT,panel,TOPLEFT,x,y)
        b:SetText(text)
        b:SetHandler("OnClicked",fn)
        return b
    end
    button("Back","Back",10,420,180,function() navigate("back") end)
    liveButton=button("Live","Cycle looks",195,420,191,toggleLive)
    D.resizeGrip(panel,"Panel",410,460,50)
    button("Close","x",365,0,36,function() if not attempt then stop(); panel:SetHidden(true) end end)
end

EVENT_MANAGER:RegisterForEvent("AutoStylist",EVENT_ADD_ON_LOADED,function(_,name)
    if name~="AutoStylist" then return end
    EVENT_MANAGER:UnregisterForEvent("AutoStylist",EVENT_ADD_ON_LOADED)
    build()
    RESTYLE_FRAGMENT:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_FRAGMENT_SHOWING and queued then
            local ok,err=pcall(onOpening)
            if not ok then
                report=tostring(err)
                if attempt then fail(attempt,"Could not stage look. Edits reverted.")
                else notice="Station data unavailable. No changes." end
                d("Auto Stylist: "..tostring(err))
            end
        end
    end)
    ZO_RESTYLE_SCENE:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_SHOWN then
            if attempt then
                local token=attempt
                zo_callLater(function()
                    if attempt==token and ZO_RESTYLE_SCENE:IsShowing() then finish() end
                end,1)
            else finish() end
        elseif state==SCENE_HIDING or state==SCENE_HIDDEN then
            if click then cancelClick("Interrupted.") end
            active=nil
            stop()
            if attempt then fail(attempt,"Preview interrupted.") end
            panel:SetHidden(true)
            session=nil
        end
    end)
    if ZO_RESTYLE_SHEET_WINDOW_KEYBOARD and ZO_RESTYLE_SHEET_WINDOW_KEYBOARD.RegisterCallback then
        -- ESO fires this after updating the native dye controls.
        ZO_RESTYLE_SHEET_WINDOW_KEYBOARD:RegisterCallback("SheetSlotRefreshed",refreshInputs)
        ZO_RESTYLE_SHEET_WINDOW_KEYBOARD:RegisterCallback("ModeSelectorDropdownChanged",function()
            if live and not click and current()~=owner then stop("Outfit changed.") end
        end)
    end
    KEYBOARD_DYEING_FRAGMENT:RegisterCallback("StateChange",function(_,state)
        if live and state==SCENE_FRAGMENT_HIDING and not click then
            stop("Pick a style, then resume cycling.",true)
        end
    end)
    if ZO_OUTFIT_MANAGER then
        ZO_OUTFIT_MANAGER:RegisterCallback("PendingDataChanged",function(actor,index)
            local o=owner or browsing
            if attempt or not o or actor~=GAMEPLAY_ACTOR_CATEGORY_PLAYER or index~=o:GetOutfitIndex() then return end
            local previous=active
            zo_callLater(function()
                if attempt or active~=previous or (owner or browsing)~=o or current()~=o then return end
                if o:IsAnyChangePending() and not ownsPending(o,active) then acceptStyles(o) end
            end,1)
        end)
    end
    SLASH_COMMANDS["/stylist"]=command
end)
