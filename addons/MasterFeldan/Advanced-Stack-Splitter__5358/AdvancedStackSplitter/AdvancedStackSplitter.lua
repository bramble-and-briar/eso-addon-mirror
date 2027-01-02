local A=AdvancedStackSplitter
local E=A.Engine
local NAME="AdvancedStackSplitter"
local bankOpen=false
local suspended=false
local function bankBag(bag)
    return bag==BAG_BANK or (BAG_SUBSCRIBER_BANK~=nil and bag==BAG_SUBSCRIBER_BANK)
end
local function supported(bag)
    return bag==BAG_BACKPACK or bankBag(bag)
end
local function mode()
    if type(IsPrivateFunction)~="function" or type(IsProtectedFunction)~="function" then return end
    local ok,private=pcall(IsPrivateFunction,"RequestMoveItem")
    if not ok or private~=false then return end
    local checked,protected=pcall(IsProtectedFunction,"RequestMoveItem")
    if not checked or type(protected)~="boolean" then return end
    if protected then
        if type(CallSecureProtected)=="function" then return "secure" end
    else
        local found,fn=pcall(function() return RequestMoveItem end)
        if found and type(fn)=="function" then return "public" end
    end
end
local adapter={}
function adapter.guard(bag)
    if not supported(bag) then return false,"Unsupported inventory." end
    if suspended then return false,"Character unavailable." end
    if IsInGamepadPreferredMode and IsInGamepadPreferredMode() then return false,"Keyboard mode required." end
    if IsUnitInCombat and IsUnitInCombat("player") then return false,"Stopped during combat." end
    if bankBag(bag) and (not bankOpen or not GetInteractionType or GetInteractionType()~=INTERACTION_BANK) then
        return false,"Open your personal bank to split bank stacks."
    end
    if GetCursorContentType and CURSOR_TYPE_EMPTY~=nil and GetCursorContentType()~=CURSOR_TYPE_EMPTY then
        return false,"Clear the item on your cursor first."
    end
    if not mode() then return false,"ESO does not expose an allowed inventory move API." end
    return true
end
function adapter.now() return GetFrameTimeMilliseconds() end
function adapter.size(bag)
    local ok,n=pcall(GetBagSize,bag)
    if ok then return n end
end
function adapter.read(bag,slot)
    local ok,s=pcall(function()
        local qty=GetSlotStackSize(bag,slot)
        local id=GetItemId(bag,slot)
        local link=GetItemLink(bag,slot,LINK_STYLE_DEFAULT)
        if type(qty)~="number" or qty<0 or qty~=math.floor(qty) then return end
        if qty==0 then
            if (id and id~=0) or (link and link~="") or (HasItemInSlot and HasItemInSlot(bag,slot)) then return end
            return {qty=0,empty=true}
        end
        if type(id)~="number" or id<=0 or type(link)~="string" or link=="" then return end
        local uid=GetItemUniqueId and Id64ToString and Id64ToString(GetItemUniqueId(bag,slot)) or nil
        return {qty=qty,id=id,link=link,uid=uid,locked=IsItemPlayerLocked and IsItemPlayerLocked(bag,slot)==true or false}
    end)
    if ok then return s end
end
function adapter.move(bag,source,dest,qty)
    local m=mode()
    local ok,result
    if m=="secure" then
        ok,result=pcall(CallSecureProtected,"RequestMoveItem",bag,source,bag,dest,qty)
        if ok and result==true then return true end
    elseif m=="public" then
        ok,result=pcall(RequestMoveItem,bag,source,bag,dest,qty)
        if ok and result~=false then return true end
    end
    return false,"ESO did not accept the inventory move."
end

local W=WINDOW_MANAGER
local dialog, itemLabel, amountEdit, chunkEdit, summary, status, confirm, cancel
local selected, engine, updating, finished
local function place(c,parent,x,y,w,h)
    c:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y)
    c:SetDimensions(w,h)
    return c
end
local function label(parent,x,y,w,h,s,font,r,g,b)
    local c=place(W:CreateControl(nil,parent,CT_LABEL),parent,x,y,w,h)
    c:SetFont(font or "ZoFontGame")
    c:SetColor(r or .91,g or .93,b or .96,1)
    c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    c:SetText(s or "")
    return c
end
local function button(parent,name,x,y,w,h,s,fn)
    local c=place(W:CreateControlFromVirtual(NAME..name,parent,"ZO_DefaultButton"),parent,x,y,w,h)
    c:SetText(s); c:SetHandler("OnClicked",fn)
    return c
end
local refresh
local function edit(parent,name,x,y,w,h)
    local bg=place(W:CreateControl(nil,parent,CT_BACKDROP),parent,x,y,w,h)
    bg:SetCenterColor(.16,.115,.045,1); bg:SetEdgeColor(.80,.59,.23,1)
    bg:SetEdgeTexture("",1,1,1)
    local c=W:CreateControlFromVirtual(NAME..name,bg,"ZO_DefaultEditForBackdrop")
    c:ClearAnchors(); place(c,bg,8,5,w-16,h-5)
    c:SetFont("ZoFontGame"); c:SetMaxInputChars(10); c:SetMouseEnabled(true)
    c:SetTextType(TEXT_TYPE_NUMERIC_UNSIGNED_INT or TEXT_TYPE_NUMERIC)
    c:SetHandler("OnMouseDown",function(self,b) if b==MOUSE_BUTTON_INDEX_LEFT and not engine.active and not finished then self:TakeFocus() end end)
    c:SetHandler("OnTextChanged",function() if not updating then refresh() end end)
    return c
end
local function parse(c)
    local s=c:GetText()
    if not s or not string.match(s,"^%d+$") then return nil end
    return tonumber(s)
end
local function hide()
    if amountEdit then amountEdit:LoseFocus(); chunkEdit:LoseFocus() end
    dialog:SetHidden(true); selected=nil
end
local function enableEdits(enabled)
    amountEdit:SetEditEnabled(enabled); chunkEdit:SetEditEnabled(enabled)
end
refresh=function()
    if not dialog or not selected or engine.active or finished then return end
    local current=adapter.read(selected.bag,selected.slot)
    local free=E.slots(adapter,selected.bag)
    local plan,err=E.plan(selected.snap.qty,parse(amountEdit),parse(chunkEdit),free and #free or 0)
    if plan then
        local breakdown=string.format("%d × %d",plan.groups-(plan.last~=plan.chunk and 1 or 0),plan.chunk)
        if plan.last~=plan.chunk then
            breakdown=plan.groups==1 and tostring(plan.last) or breakdown.." + 1 × "..plan.last
        end
        summary:SetText(string.format("Selected items: %s\nOriginal slot after split: %d\nEmpty slots needed: %d   /   Available: %d",
            breakdown,plan.sourceAfter,plan.moves,free and #free or 0))
    else summary:SetText("Enter the amount and the size of each new stack.\nEmpty slots available: "..tostring(free and #free or 0)) end
    local allowed,why=adapter.guard(selected.bag)
    if not E.same(current,selected.snap) then err="Source stack changed. Reopen this dialog."
    elseif not allowed then err=why end
    status:SetText(err or "Ready to split. No items are moved until you confirm.")
    confirm:SetEnabled(not err and plan~=nil)
end
local function onTick()
    engine:tick()
end
local function report(state)
    if not dialog then return end
    if state.active then
        status:SetText(string.format("%s  (%d/%d new stacks)",state.message,state.completed,state.plan.moves))
        confirm:SetEnabled(false); cancel:SetText("Stop"); enableEdits(false)
    else
        EVENT_MANAGER:UnregisterForUpdate(NAME.."Batch")
        finished=true
        status:SetText(string.format("%s\nVerified: %d/%d new stacks; %d items moved.",state.message,state.completed,state.plan.moves,state.moved))
        confirm:SetEnabled(false); cancel:SetText("Close"); enableEdits(false)
        if d then d("|cF2CD6EAdvanced Stack Splitter:|r "..state.message.." Verified "..state.completed.."/"..state.plan.moves.." new stacks.") end
    end
end
engine=E.new(adapter,report)
A.engine=engine
local function start()
    if not selected or engine.active or finished then return end
    amountEdit:LoseFocus(); chunkEdit:LoseFocus()
    local ok,why=engine:start(selected.bag,selected.slot,selected.snap,parse(amountEdit),parse(chunkEdit))
    if not ok then refresh(); status:SetText(why); return end
    EVENT_MANAGER:RegisterForUpdate(NAME.."Batch",100,onTick)
    engine:tick()
end
local function closeOrStop()
    if engine.active then engine:cancel("Stopped by player.") else hide() end
end
local function createDialog()
    dialog=W:CreateTopLevelWindow(NAME.."Window")
    dialog:SetDimensions(530,370); dialog:SetAnchor(CENTER,GuiRoot,CENTER,0,-40)
    dialog:SetClampedToScreen(true); dialog:SetMovable(true); dialog:SetMouseEnabled(true)
    dialog:SetDrawTier(DT_HIGH); dialog:SetDrawLayer(DL_OVERLAY)
    local bg=W:CreateControl(nil,dialog,CT_BACKDROP); bg:SetAnchorFill(dialog)
    bg:SetCenterColor(.12,.085,.025,.98); bg:SetEdgeColor(.93,.72,.32,1)
    bg:SetEdgeTexture("",1,1,2)
    label(dialog,22,14,480,34,"Advanced Stack Splitter","ZoFontWinH3",.98,.81,.43)
    itemLabel=label(dialog,22,53,486,32,"","ZoFontGameBold")
    label(dialog,22,94,285,30,"Amount to split")
    label(dialog,22,140,285,30,"Items per new stack")
    amountEdit=edit(dialog,"Amount",327,91,181,36)
    chunkEdit=edit(dialog,"Chunk",327,137,181,36)
    summary=label(dialog,22,181,486,82,"","ZoFontGame",.94,.89,.76)
    status=label(dialog,22,268,486,50,"","ZoFontGame",.95,.79,.46)
    cancel=button(dialog,"Cancel",22,326,145,32,"Cancel",closeOrStop)
    confirm=button(dialog,"Confirm",335,326,173,32,"Split stacks",start)
    dialog:SetHidden(true)
end
local function open(bag,slot,snap)
    if engine.active then return end
    if not E.same(snap,adapter.read(bag,slot)) then
        if d then d("Advanced Stack Splitter: Source stack changed.") end
        return
    end
    if not dialog then createDialog() end
    updating=true; finished=false
    selected={bag=bag,slot=slot,snap=snap}
    itemLabel:SetText(snap.link.."  ×"..snap.qty)
    enableEdits(true); amountEdit:SetText(tostring(snap.qty)); chunkEdit:SetText("1")
    cancel:SetText("Cancel"); updating=false
    dialog:SetHidden(false); refresh()
end
local function contextMenu(inventorySlot,slotActions)
    if engine.active or (IsInGamepadPreferredMode and IsInGamepadPreferredMode()) then return end
    local bag,slot=ZO_Inventory_GetBagAndIndex(inventorySlot)
    if not supported(bag) or type(slot)~="number" then return end
    if bankBag(bag) and not bankOpen then return end
    local snap=adapter.read(bag,slot)
    if not snap or snap.qty<2 or snap.locked then return end
    slotActions:AddCustomSlotAction(SI_ADVANCED_STACK_SPLITTER_MENU,function() open(bag,slot,snap) end,"")
end
local function stop(message)
    if engine.active then engine:cancel(message,true) elseif dialog and not dialog:IsHidden() and not finished then refresh() end
end
local function initialize(_,addonName)
    if addonName~=NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME,EVENT_ADD_ON_LOADED)
    if not LibCustomMenu or not LibCustomMenu.RegisterContextMenu then
        if d then d("Advanced Stack Splitter requires an updated LibCustomMenu.") end
        return
    end
    ZO_CreateStringId("SI_ADVANCED_STACK_SPLITTER_MENU","Advanced Stack Splitter")
    LibCustomMenu:RegisterContextMenu(contextMenu,LibCustomMenu.CATEGORY_LATE)
    EVENT_MANAGER:RegisterForEvent(NAME,EVENT_OPEN_BANK,function(_,bag)
        bankOpen=bankBag(bag)
    end)
    EVENT_MANAGER:RegisterForEvent(NAME,EVENT_CLOSE_BANK,function()
        bankOpen=false
        if engine.active and bankBag(engine.bag) then stop("Bank closed.") end
        if selected and bankBag(selected.bag) and not engine.active and not finished then refresh() end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME,EVENT_PLAYER_DEACTIVATED,function()
        suspended=true; bankOpen=false; stop("Loading or logout interrupted the split.")
        if dialog and not dialog:IsHidden() then hide() end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME,EVENT_PLAYER_ACTIVATED,function() suspended=false end)
    EVENT_MANAGER:RegisterForEvent(NAME,EVENT_PLAYER_COMBAT_STATE,function(_,inCombat)
        if inCombat then stop("Combat interrupted the split.") end
    end)
end
EVENT_MANAGER:RegisterForEvent(NAME,EVENT_ADD_ON_LOADED,initialize)
