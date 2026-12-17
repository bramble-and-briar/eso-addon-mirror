local EBC=ESOBulkCOD
local M={}
EBC.MailAdapter=M
local I=EBC.InventoryAdapter
local function gold(n,min) return I.IsInteger(n,min) and n<=2147483647 end -- local guard, not ESO limit
M.Gold=gold
local function checked(fn,...)
    local ok,a,b,c,d=pcall(fn,...)
    if not ok then return nil,'API_ERROR' end
    return a,b,c,d
end
-- Only ordinary, available API calls. Do not bypass newly protected/private functions.
function M.CanMutate()
    local ok,allowed=pcall(function()
        if GetAPIVersion()~=101051 then return false end
        for _,name in ipairs({'QueueItemAttachment','QueueCOD','SendMail'}) do
            if type(_G[name])~='function' or IsPrivateFunction(name)~=false or IsProtectedFunction(name)~=false then return false end
        end
        return true
    end)
    return ok and allowed==true
end
function M.Scene()
    local ok,ready=pcall(function()
        return GetAPIVersion()==101051 and IsInGamepadPreferredMode()==false and MAIL_SEND_SCENE:GetState()==SCENE_SHOWN and type(MAIL_SEND.Send)=='function'
    end)
    if not ok or not ready then return nil,'KEYBOARD_MAIL_REQUIRED' end
    return MAIL_SEND
end
-- Read-only shortcut state and explicit scene request. Never calls ComposeMailTo,
-- ClearFields, Queue*, Send or changes the EBC controller or draft.
function M.ShortcutState()
    local ok,state,enabled=pcall(function()
        if GetAPIVersion()~=101051 or IsInGamepadPreferredMode()~=false then return 'Mail: Unavailable',false end
        if not MAIL_SEND_SCENE or type(MAIL_SEND_SCENE.GetState)~='function' or SCENE_SHOWN==nil or SCENE_HIDDEN==nil then return 'Mail: Unavailable',false end
        local scene=MAIL_SEND_SCENE:GetState()
        if scene==SCENE_SHOWN then
            local draft=M.Read()
            if not draft then return 'Mail: Check draft',false end
            return M.Empty(draft) and 'Mail: Empty' or 'Mail: Draft present',false
        end
        if scene~=SCENE_HIDDEN then return 'Mail: Transition',false end
        if not EBC.initialized or not EBC.storage or type(EBC.storage.recovery)~='table' then return 'Mail: Locked',false end
        if next(EBC.storage.recovery)~=nil or EBC.Mail.Status() or (EBC.controlledQA and EBC.Mail.QAState()=='ARMED') then
            -- Reopening the native compose scene for a proven non-attempted remainder
            -- does not release the fence or authorize a send. Unknown outcomes stay locked.
            if EBC.controlledQA or not EBC.Recovery or not EBC.Recovery.CancelPreview() then return 'Mail: Locked',false end
            if not MAIN_MENU_KEYBOARD or type(MAIN_MENU_KEYBOARD.ShowScene)~='function' then return 'Mail: Unavailable',false end
            return 'Mail: Closed',true
        end
        if not MAIN_MENU_KEYBOARD or type(MAIN_MENU_KEYBOARD.ShowScene)~='function' then return 'Mail: Unavailable',false end
        return 'Mail: Closed',true
    end)
    if not ok then return 'Mail: Unavailable',false end
    return state,enabled==true
end
function M.OpenSendMail()
    local state,enabled=M.ShortcutState()
    if not enabled then return nil,state end
    local ok,result=pcall(function() return MAIN_MENU_KEYBOARD:ShowScene('mailSend') end)
    if not ok or result==false then return nil,'Native mail could not be opened.' end
    return true -- a scene request, not proof that the scene is visible
end
function M.Read()
    local ok,r=pcall(function()
        local m=assert(M.Scene())
        local cap=MAIL_MAX_ATTACHED_ITEMS
        assert(I.IsInteger(cap,1) and cap<=100)
        local t={manager=m,cap=cap,slots={},cod=GetQueuedCOD(),gold=GetQueuedMoneyAttachment(),fee=GetQueuedMailPostage(),
            balance=GetCurrencyAmount(CURT_MONEY,CURRENCY_LOCATION_CHARACTER),to=m.to:GetText(),subject=m.subject:GetText(),body=m.body:GetText(),moneyMode=m.sendMoneyMode}
        assert(gold(t.cod,0) and gold(t.gold,0) and gold(t.fee,0) and I.IsInteger(t.balance,0))
        assert(type(t.to)=='string' and type(t.subject)=='string' and type(t.body)=='string' and type(t.moneyMode)=='boolean')
        for n=1,cap do
            local b,s,_,q=GetQueuedItemAttachmentInfo(n)
            assert(I.IsInteger(q,0))
            if q>0 then
                assert(I.IsInteger(b,0) and I.IsInteger(s,0))
                local link=GetMailQueuedAttachmentLink(n,LINK_STYLE_DEFAULT)
                assert(type(link)=='string' and link~='')
                t.slots[n]={bag=b,slot=s,quantity=q,link=link}
            end
        end
        return t
    end)
    if not ok then return nil,'MAIL_READ_FAILED' end
    return r
end
function M.Empty(r)
    return r and next(r.slots)==nil and r.cod==0 and r.gold==0 and r.to=='' and r.subject=='' and r.body==''
end
-- Exact inventory identity without CanQueueItemAttachment: already queued items may not be queueable twice.
function M.ItemMatches(item)
    local ok,same=pcall(function()
        local c=assert(I.Context())
        return c.account==item.account and c.world==item.world and c.character==item.character and item.bag==BAG_BACKPACK
            and item.slot<c.size and GetSlotStackSize(item.bag,item.slot)==item.quantity
            and Id64ToString(GetItemUniqueId(item.bag,item.slot))==item.uniqueId
            and GetItemInstanceId(item.bag,item.slot)==item.instanceId
            and GetItemLink(item.bag,item.slot,LINK_STYLE_DEFAULT)==item.link
            and IsItemPlayerLocked(item.bag,item.slot)==false and IsItemBound(item.bag,item.slot)==false and IsItemStolen(item.bag,item.slot)==false
    end)
    return ok and same==true
end
function M.Absent(items)
    local ok,absent=pcall(function()
        local c=assert(I.Context()); local ids={}
        for _,a in ipairs(items) do
            local it=a.item
            assert(c.account==it.account and c.world==it.world and c.character==it.character)
            ids[it.uniqueId]=true
        end
        for s=0,c.size-1 do
            local q=GetSlotStackSize(BAG_BACKPACK,s); assert(I.IsInteger(q,0))
            if q>0 then
                local id=Id64ToString(GetItemUniqueId(BAG_BACKPACK,s)); assert(type(id)=='string' and id:match('^%d+$') and id:find('[1-9]'))
                if ids[id] then return false end
            end
        end
        return true
    end)
    return ok and absent==true
end
-- Internal keyboard UI adapter, isolated and shape checked; never opens or clears a user's draft.
function M.Fields(manager,to,subject,body)
    local ok=pcall(function()
        manager:SetCoDMode()
        manager.to:SetText(to); manager.subject:SetText(subject); manager.body:SetText(body)
    end)
    if not ok then return nil,'MAIL_FIELDS_FAILED' end
    return true
end
function M.Attach(item,n)
    if not M.ItemMatches(item) then return nil,'ITEM_CHANGED' end
    if checked(CanQueueItemAttachment,item.bag,item.slot,n)~=true then return nil,'ATTACHMENT_DENIED' end
    local ok=pcall(QueueItemAttachment,item.bag,item.slot,n)
    if not ok then return nil,'ATTACHMENT_FAILED' end
    local r=M.Read(); local a=r and r.slots[n]
    if not a or a.bag~=item.bag or a.slot~=item.slot or a.quantity~=item.quantity or a.link~=item.link then return nil,'ATTACHMENT_READBACK' end
    return true
end
function M.SetCOD(n)
    if not gold(n,1) then return nil,'COD_LOCAL_RANGE' end
    if not pcall(QueueCOD,n) then return nil,'COD_API_ERROR' end
    local r=M.Read()
    if not r or r.cod~=n or r.gold~=0 or r.moneyMode~=false then return nil,'COD_READBACK' end
    return r
end
-- Exact fingerprint of a completely prepared, reviewed EBC draft. Do not clear
-- foreign, edited or only partly prepared drafts automatically.
function M.OwnedDraft(r,letter,recipient)
    local v=letter and letter.review
    if not r or type(v)~='table' or type(v.subject)~='string' or type(v.body)~='string'
        or r.to~=recipient or r.subject~=v.subject or r.body~=v.body
        or r.cod~=v.cod or r.gold~=0 or r.moneyMode~=false
        or #letter.attachments>r.cap then return false end
    for n=1,r.cap do
        local a=r.slots[n]; local x=letter.attachments[n]
        if x then
            local i=x.item
            if not a or a.bag~=i.bag or a.slot~=i.slot or a.quantity~=i.quantity or a.link~=i.link or not M.ItemMatches(i) then return false end
        elseif a then return false end
    end
    return true
end
function M.ClearOwnedDraft(letter,recipient,manager,stillValid)
    -- Use the ordinary keyboard Mail Clear action, only on the supported API.
    -- Read again after the focus flush; an edit made meanwhile must not be erased.
    local ok,allowed=pcall(function()
        if GetAPIVersion()~=101051 or type(manager.ClearFields)~='function' then return false end
        for _,name in ipairs({'ClearQueuedMail','QueueMoneyAttachment','QueueCOD'}) do
            if type(_G[name])~='function' or IsPrivateFunction(name)~=false or IsProtectedFunction(name)~=false then return false end
        end
        return true
    end)
    if not ok or not allowed then return nil,'CANCEL_CLEAR_UNAVAILABLE' end
    if not pcall(function() WINDOW_MANAGER:SetFocusByName('') end) then return nil,'FOCUS_FAILED' end
    local before=M.Read()
    if not before or before.manager~=manager or not M.OwnedDraft(before,letter,recipient) then return nil,'CANCEL_DRAFT_CHANGED' end
    if not stillValid() then return nil,'CANCEL_CONTEXT_CHANGED' end
    local cleared=pcall(function() manager:ClearFields() end)
    local after=M.Read()
    if not cleared or not after or after.manager~=manager or not M.Empty(after) then return nil,'CANCEL_CLEAR_FAILED' end
    return true
end
return M
