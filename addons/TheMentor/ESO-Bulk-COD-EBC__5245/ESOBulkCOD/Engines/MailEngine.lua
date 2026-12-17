local EBC=ESOBulkCOD
local M,S=EBC.MailAdapter,EBC.Safety
local Q={}
EBC.Mail=Q
local active -- never reconstructed as a sendable session from SavedVariables
local NS='ESOBulkCOD_Mail_095'
local qaMode=EBC.controlledQA==true
local qaArmed,qaUsed=nil,false
-- One predicate for both the UI diagnosis and the actual QA guard.
-- Diagnostic codes do not authorize mail or bypass the fresh Arm/Begin checks.
local function qaPlan(plan)
    if type(plan)~='table' then return false,'QA_NO_PREVIEW' end
    if not plan.recipient or plan.recipient=='' then return false,'QA_BUYER_REQUIRED' end
    if type(plan.recipient)~='string' or not plan.recipient:match('^@%S+$')
        or type(plan.account)~='string' or string.lower(plan.recipient)==string.lower(plan.account)
        or string.lower(plan.recipient)=='@ebc_qa_only' then return false,'QA_BUYER_INVALID' end
    if type(plan.referenceValue)~='number' or not (plan.referenceValue>0) then return false,'QA_REFERENCE_MISSING' end
    if plan.referenceValue>1000 then return false,'QA_REFERENCE_CAP' end
    if plan.postageMode~='SELLER_PAYS' then return false,'QA_POSTAGE_MODE' end
    if plan.mailCount==1 then
        if plan.stackCount~=1 then return false,'QA_STACK_LAYOUT' end
        if not (type(plan.quantity)=='number' and plan.quantity>=1 and plan.quantity<=20) then return false,'QA_STACK_QUANTITY' end
        if plan.basePrice~=100 then return false,'QA_FIXED_COD' end
        return true
    end
    -- Deliberately narrow private QA extension: one full six-stack mail, then one stack.
    if plan.mailCount~=2 or plan.attachmentLimit~=6 or plan.stackCount~=7
        or type(plan.letters)~='table' or #plan.letters~=2 then return false,'QA_STACK_LAYOUT' end
    if plan.basePrice~=200 then return false,'QA_FIXED_COD' end
    if not (type(plan.quantity)=='number' and plan.quantity>=7 and plan.quantity<=140) then return false,'QA_STACK_QUANTITY' end
    local sum=0
    for n,l in ipairs(plan.letters) do
        if type(l)~='table' or type(l.attachments)~='table' or #l.attachments~=(n==1 and 6 or 1) then return false,'QA_STACK_LAYOUT' end
        if not M.Gold(l.baseCOD,20) or l.baseCOD>180 then return false,'QA_LETTER_COD' end
        if l.estimatedCOD~=l.baseCOD or type(l.estimatedNet)~='number' or not (l.estimatedNet>0) then return false,'QA_ESTIMATE_INVALID' end
        for _,a in ipairs(l.attachments) do
            if type(a)~='table' or type(a.item)~='table' or not EBC.InventoryAdapter.IsInteger(a.item.quantity,1) or a.item.quantity>20 then return false,'QA_STACK_QUANTITY' end
        end
        sum=sum+l.baseCOD
    end
    if sum~=200 then return false,'QA_FIXED_COD' end
    return true
end
local function qaReview(plan,review,index)
    local l=plan.letters[index]
    return l and review.sequence==index and review.cod==l.baseCOD and review.fee<=30
        and review.net>0 and review.projectedTotalCOD==plan.basePrice
end
function Q.QAEligible(plan) return qaPlan(plan) end
function Q.QAState() return qaUsed and 'USED' or qaArmed and 'ARMED' or 'DISARMED' end
function Q.Arm(id,revision,opts,confirmation)
    if not qaMode or not EBC.initialized or active or qaUsed or qaArmed or confirmation~='ARM QA' then return nil,'QA_ARM_DENIED' end
    if next(EBC.storage.recovery)~=nil then return nil,'RECOVERY_OR_ACTIVE' end
    local history,e=EBC.Transactions.List(); if not history then return nil,e end
    for _,t in pairs(EBC.storage.transactions) do
        if t.state~='COMPLETED' and t.state~='ARCHIVED' and t.state~='CANCELLED' then return nil,'ORPHANED_TRANSACTION' end
    end
    if EBC.storage.transactions[id..':'..revision]~=nil then return nil,'REVISION_ALREADY_USED' end
    local plan,err=EBC.Shipments.Build(id,revision,opts); if not plan then return nil,err end
    if not qaPlan(plan) then return nil,'QA_LIMIT' end
    if not M.CanMutate() then return nil,'MAIL_API_UNAVAILABLE' end
    local draft,why=M.Read(); if not draft then return nil,why end
    if not M.Empty(draft) then return nil,'EXISTING_DRAFT' end
    qaArmed={id=id,revision=revision,recipient=plan.recipient}; EBC.mailEnabled=true
    return true
end
function Q.Disarm()
    if qaMode and not active then qaArmed=nil; EBC.mailEnabled=false; return true end
    return nil,'ACTIVE_SESSION'
end
local function copy(t) if type(t)~='table' then return t end; local r={}; for k,v in pairs(t) do r[k]=copy(v) end; return r end
local function record(state,reason)
    active.state=state; active.reason=reason
    active.fence.state=state; active.fence.reason=reason; active.fence.sequence=active.index
    if active.fence.letters[active.index] then active.fence.letters[active.index].status=state end
end
local function stop(state,reason)
    if active.state=='UNKNOWN' or active.state=='FAILED' then return nil,active.reason or active.state end
    record(state,reason); return nil,reason
end
local function enabled() return EBC.initialized and EBC.mailEnabled==true end
local function unregister()
    pcall(function() EVENT_MANAGER:UnregisterForEvent(NS,EVENT_MAIL_SEND_SUCCESS); EVENT_MANAGER:UnregisterForEvent(NS,EVENT_MAIL_SEND_FAILED); EVENT_MANAGER:UnregisterForEvent(NS,EVENT_MAIL_CLOSE_MAILBOX) end)
    pcall(function() EVENT_MANAGER:UnregisterForUpdate(NS) end)
end
local function release()
    unregister()
    if active.manager.Send==active.guard then active.manager.Send=active.original end
    active=nil
    if qaMode then qaArmed=nil; EBC.mailEnabled=false end
end
local function pendingEvent(_,recipient)
    if not active then return end
    if active.state~='SENDING' then
        -- An unrelated or duplicate event must not authorize further letters.
        if active.state~='UNKNOWN' and active.state~='FAILED'  then record('UNKNOWN','UNEXPECTED_SUCCESS') end
        return
    end
    if type(recipient)~='string' or string.lower(recipient)~=string.lower(active.plan.recipient) then record('UNKNOWN','RECIPIENT_EVENT_MISMATCH'); return end
    -- Server success has no mail ID. Persist the matching recipient; inventory evidence is still required.
    local l=active.fence.letters[active.index]
    l.acknowledgementRecipient=recipient
    local ok,now=pcall(GetFrameTimeMilliseconds)
    if not ok or not EBC.InventoryAdapter.IsInteger(now,0) or now<active.started then record('UNKNOWN','CLOCK_UNAVAILABLE'); return end
    active.acknowledgedAt=now
    record('ACKNOWLEDGED')
end
local function failed(_,reason)
    if active and active.state=='SENDING' then record('FAILED',tostring(reason))
    elseif active and active.state~='UNKNOWN' and active.state~='FAILED'  then record('UNKNOWN','UNEXPECTED_FAILURE') end
end
local function closed()
    if not active then return end
    if active.state=='SENDING' or active.state=='ACKNOWLEDGED' then
        -- Closure is not failure evidence. Wait for the matching event and inventory settlement.
        active.mailClosed=true
        active.fence.letters[active.index].mailClosedAfterAttempt=true
    elseif active.state=='PREPARING' or active.state=='AWAITING_CONFIRMATION' or active.state=='READY' then record('STOPPED','MAIL_CLOSED') end
end
local function monitor()
    if not active then return end
    if active.state=='SENDING' then
        local ok,now=pcall(GetFrameTimeMilliseconds)
        if not ok or not EBC.InventoryAdapter.IsInteger(now,0) or now<active.started then record('UNKNOWN','CLOCK_UNAVAILABLE')
        elseif now-active.started>=30000 then record('UNKNOWN','SEND_TIMEOUT') end
    end
    if active and active.state=='ACKNOWLEDGED' then
        local ok,now=pcall(GetFrameTimeMilliseconds)
        if not ok or not EBC.InventoryAdapter.IsInteger(now,0) or now<active.acknowledgedAt then record('UNKNOWN','CLOCK_UNAVAILABLE')
        elseif now-active.acknowledgedAt>=30000 then record('UNKNOWN','RECONCILIATION_TIMEOUT')
        else
            local result=Q.Reconcile()
            if result then
                EBC.Print('Letter confirmed. '..(result.state=='COMPLETED' and 'Shipment complete. Review History.' or 'Review next step.'))
                if EBC.UI and EBC.UI.OnMailReconciled then pcall(EBC.UI.OnMailReconciled,result) end
            end
        end
    end
    if active and active.state=='AWAITING_CONFIRMATION' and (not M.Scene() or active.manager.Send~=active.guard) then record('STOPPED','MAIL_CONTEXT_LOST') end
end
function Q.Status()
    if active then return copy(active.fence) end
    if EBC.storage then
        local f=EBC.storage.recovery.mailFence
        if f~=nil then
            if type(f)~='table' then return {state='RECOVERY_REQUIRED',reason='INVALID_FENCE'} end
            local r=copy(f); r.previousState=r.state; r.state='RECOVERY_REQUIRED'; return r
        end
    end
end
function Q.Begin(id,revision,opts)
    if not enabled() then return nil,'MAIL_DISABLED' end
    if active or next(EBC.storage.recovery)~=nil then return nil,'RECOVERY_OR_ACTIVE' end
    local history,historyError=EBC.Transactions.List(); if not history then return nil,historyError end
    -- A missing fence is not evidence that a previous transaction was closed.
    for _,t in pairs(EBC.storage.transactions) do
        if t.state~='COMPLETED' and t.state~='ARCHIVED' and t.state~='CANCELLED' then return nil,'ORPHANED_TRANSACTION' end
    end
    if not M.CanMutate() then return nil,'MAIL_API_UNAVAILABLE' end
    local r,e=M.Read(); if not r then return nil,e end
    if not M.Empty(r) then return nil,'EXISTING_DRAFT' end
    local plan,err=EBC.Shipments.Build(id,revision,opts); if not plan then return nil,err end
    if qaMode and (qaUsed or not qaArmed or qaArmed.id~=id or qaArmed.revision~=revision or qaArmed.recipient~=plan.recipient or not qaPlan(plan)) then return nil,'QA_LIMIT' end
    if type(plan.recipient)~='string' or not plan.recipient:match('^@%S+$') or string.lower(plan.recipient)==string.lower(plan.account) then return nil,'INVALID_RECIPIENT' end
    if plan.attachmentLimit~=r.cap then return nil,'ATTACHMENT_LIMIT_CHANGED' end
    for _,l in ipairs(plan.letters) do if not M.Gold(l.estimatedCOD,1) or not M.Gold(l.baseCOD,1) then return nil,'COD_LOCAL_RANGE' end end
    local clock=GetTimeStamp(); if not EBC.InventoryAdapter.IsInteger(clock,0) then return nil,'CLOCK_UNAVAILABLE' end
    -- One persistent attempt per package revision, including cancelled drafts; future recovery handles manual review.
    local key=id..':'..revision
    if EBC.storage.transactions[key]~=nil then return nil,'REVISION_ALREADY_USED' end
    local fence={key=key,packageId=id,revision=revision,account=plan.account,world=plan.world,character=plan.character,recipient=plan.recipient,createdAt=clock,basePrice=plan.basePrice,postageMode=plan.postageMode,letters={},state='READY',sequence=1}
    for i,l in ipairs(plan.letters) do fence.letters[i]={sequence=i,status='PLANNED',baseCOD=l.baseCOD,attachments=copy(l.attachments)} end
    active={plan=plan,index=1,state='READY',fence=fence,manager=r.manager,original=r.manager.Send,totalActualCOD=0}
    active.guard=function() EBC.Print('EBC draft locked. Use EBC confirmation; do not send outside EBC.') end
    -- Store fence before any draft mutation. SavedVariables is not crash-durable.
    EBC.storage.transactions[key]=fence; EBC.storage.recovery.mailFence=fence
    if qaMode then qaUsed=true end
    local ok=pcall(function()
        active.manager.Send=active.guard
        assert(EVENT_MANAGER:RegisterForEvent(NS,EVENT_MAIL_SEND_SUCCESS,pendingEvent)==true)
        assert(EVENT_MANAGER:RegisterForEvent(NS,EVENT_MAIL_SEND_FAILED,failed)==true)
        assert(EVENT_MANAGER:RegisterForEvent(NS,EVENT_MAIL_CLOSE_MAILBOX,closed)==true)
        assert(EVENT_MANAGER:RegisterForUpdate(NS,250,monitor)==true)
    end)
    if not ok or active.manager.Send~=active.guard then return stop('STOPPED','MONITOR_OR_GUARD_FAILED') end
    if active.state~='READY' then return nil,'STATE_CHANGED' end
    return Q.Status()
end
function Q.Prepare()
    if not enabled() or not active or active.state~='READY' then return nil,'NOT_READY' end
    if not M.CanMutate() then return stop('STOPPED','MAIL_API_UNAVAILABLE') end
    local r=M.Read(); if not r or not M.Empty(r) or r.manager.Send~=active.guard then return stop('STOPPED','DRAFT_OR_GUARD_CHANGED') end
    local plan,l=active.plan,active.plan.letters[active.index]
    local p=EBC.Packages.Get(plan.packageId)
    if not p or p.revision~=plan.revision or p.recipient~=plan.recipient or p.character~=plan.character or p.account~=plan.account or p.world~=plan.world then return stop('STOPPED','PACKAGE_CHANGED') end
    -- Recheck every unsent stack; never demand previously sent items still exist.
    for i=active.index,#plan.letters do for _,a in ipairs(plan.letters[i].attachments) do if not M.ItemMatches(a.item) then return stop('STOPPED','ITEM_CHANGED') end end end
    record('PREPARING')
    local subject='EBC '..active.fence.key..' '..active.index..'/'..#plan.letters
    local body='Trading package '..plan.packageId
    local ok,err=M.Fields(r.manager,plan.recipient,subject,body); if not ok then return stop('STOPPED',err) end
    if active.state~='PREPARING' then return nil,'STATE_CHANGED' end
    for i,a in ipairs(l.attachments) do
        local attached,e=M.Attach(a.item,i); if active.state~='PREPARING' then return nil,'STATE_CHANGED' end
        if not attached then return stop('STOPPED',e) end
    end
    local cod=l.baseCOD
    if plan.postageMode=='BUYER_COVERS' then cod=l.estimatedCOD end
    local seen={}
    for _=1,12 do
        if seen[cod] then return stop('STOPPED','FEE_NOT_CONVERGED') end; seen[cod]=true
        local t,e=M.SetCOD(cod); if active.state~='PREPARING' then return nil,'STATE_CHANGED' end; if not t then return stop('STOPPED',e) end
        if plan.postageMode=='SELLER_PAYS' or cod-t.fee==l.baseCOD then
            local projected=active.totalActualCOD+cod
            for i=active.index+1,#plan.letters do projected=projected+plan.letters[i].estimatedCOD end
            if plan.previewCODCap and cod>plan.previewCODCap then return stop('STOPPED','PREVIEW_COD_CAP_EXCEEDED') end
            local review={sequence=active.index,subject=subject,body=body,cod=cod,fee=t.fee,net=cod-t.fee,recipient=plan.recipient,projectedTotalCOD=projected,
                priceChanged=cod~=l.estimatedCOD,estimatedRemaining=active.index<#plan.letters}
            if review.net<=0 then return stop('STOPPED','NONPOSITIVE_NET') end
            if qaMode and not qaReview(plan,review,active.index) then return stop('STOPPED','QA_FEE_LIMIT') end
            local valid,why=S.Validate(plan,l,review,active.guard); if not valid then return stop('STOPPED',why) end
            active.review=review; active.fence.letters[active.index].review=copy(review); record('AWAITING_CONFIRMATION')
            return copy(review)
        end
        cod=l.baseCOD+t.fee
        if not M.Gold(cod,1) then return stop('STOPPED','COD_LOCAL_RANGE') end
    end
    return stop('STOPPED','FEE_NOT_CONVERGED')
end
-- Called ONLY by a deliberate UI confirmation in a future tested UI. No slash command or auto dispatch.
-- Explicitly confirms the actual letter and the projected (partly estimated) total.
function Q.Confirm(sequence,cod,fee,projectedTotalCOD)
    if not enabled() or not active or active.state~='AWAITING_CONFIRMATION' then return nil,'NOT_AWAITING_CONFIRMATION' end
    local v=active.review
    if qaMode and (not qaUsed or not qaArmed or not qaPlan(active.plan) or not qaReview(active.plan,v,active.index)) then return stop('STOPPED','QA_LIMIT') end
    if sequence~=v.sequence or cod~=v.cod or fee~=v.fee or projectedTotalCOD~=v.projectedTotalCOD then return nil,'CONFIRMATION_MISMATCH' end
    -- Flush native focus before final validation, never afterwards.
    if not pcall(function() WINDOW_MANAGER:SetFocusByName('') end) then return stop('STOPPED','FOCUS_FAILED') end
    if active.state~='AWAITING_CONFIRMATION' then return nil,'STATE_CHANGED' end
    if not M.CanMutate() then return stop('STOPPED','MAIL_API_UNAVAILABLE') end
    local valid,why=S.Validate(active.plan,active.plan.letters[active.index],v,active.guard); if not valid then return stop('STOPPED',why) end
    local ok,time=pcall(GetFrameTimeMilliseconds); if not ok or not EBC.InventoryAdapter.IsInteger(time,0) then return stop('STOPPED','CLOCK_UNAVAILABLE') end
    active.mailClosed=false; active.acknowledgedAt=nil; active.started=time; active.balanceBefore=valid.balance; active.fence.letters[active.index].balanceBefore=valid.balance; active.fence.letters[active.index].attempted=true; record('SENDING') -- before calling the native API
    local sent=pcall(SendMail,v.recipient,v.subject,v.body)
    if not sent then return stop('UNKNOWN','SEND_CALL_ERROR') end
    return Q.Status()
end
-- Reconcile from the monitor or explicit UI action. No function in this path sends mail.
-- Exact total currency delta is diagnostic only: unrelated rewards or COD collection can change it.
function Q.Reconcile()
    if not enabled() or not active or active.state~='ACKNOWLEDGED' then return nil,'NOT_ACKNOWLEDGED' end
    local clockOK,now=pcall(GetFrameTimeMilliseconds)
    if not clockOK or not EBC.InventoryAdapter.IsInteger(now,0) or now<active.acknowledgedAt then return stop('UNKNOWN','CLOCK_UNAVAILABLE') end
    if now-active.acknowledgedAt>=30000 then return stop('UNKNOWN','RECONCILIATION_TIMEOUT') end
    local l=active.plan.letters[active.index]
    local saved=active.fence.letters[active.index]
    if active.manager.Send~=active.guard then return stop('UNKNOWN','SEND_GUARD_LOST') end
    if not saved.attempted or type(saved.acknowledgementRecipient)~='string' or string.lower(saved.acknowledgementRecipient)~=string.lower(active.plan.recipient) then return stop('UNKNOWN','RECIPIENT_EVENT_MISMATCH') end
    local scene=M.Scene()
    local r=scene and M.Read()
    if scene then
        if not r or r.manager~=active.manager or not M.Empty(r) then return nil,'RECONCILIATION_PENDING' end
    elseif not active.mailClosed then
        -- Only an observed mailbox-close event permits the no-compose evidence path.
        return nil,'RECONCILIATION_PENDING'
    end
    if not M.Absent(l.attachments) then return nil,'RECONCILIATION_PENDING' end
    local ok,balance=pcall(GetCurrencyAmount,CURT_MONEY,CURRENCY_LOCATION_CHARACTER)
    if ok and EBC.InventoryAdapter.IsInteger(balance,0) then
        saved.balanceAfterObserved=balance
        saved.balanceDeltaMatched=balance==active.balanceBefore-active.review.fee
    end
    saved.feeEvidence='REVIEWED_POSTAGE' -- read back before dispatch; not an independently measured debit
    saved.sendEvidence='MATCHING_SERVER_EVENT_AND_ABSENT_ATTACHMENTS'
    record('SENT'); active.totalActualCOD=active.totalActualCOD+active.review.cod
    saved.paymentStatus='PENDING'
    if active.index==#active.plan.letters then
        active.fence.state='COMPLETED'; EBC.storage.recovery.mailFence=nil; local result=Q.Status(); release(); return result
    end
    active.index=active.index+1; active.review=nil
    if active.mailClosed then record('STOPPED','MAIL_CLOSED') else record('READY') end
    return Q.Status()
end
-- Cancellation uses the same durable fence and a strict sent-prefix check in Recovery.
-- Never release an active guard for an attempted but unreconciled letter.
function Q.CancellationContext(key,manager)
    if not active then return true end -- persisted recovery, not a reconstructed send session
    if (manager and manager~=active.manager) or active.fence.key~=key or active.fence~=EBC.storage.recovery.mailFence
        or active.fence~=EBC.storage.transactions[key] or active.manager.Send~=active.guard then return nil,'CANCEL_CONTEXT_CHANGED' end
    if active.state~='READY' and active.state~='AWAITING_CONFIRMATION' and active.state~='STOPPED' then return nil,'MANUAL_RECOVERY_REQUIRED' end
    return true
end
function Q.ReleaseCancelled(key)
    local ok,why=Q.CancellationContext(key); if not ok then return nil,why end
    if active then release() end
    return true
end

-- Recovery cannot reconstruct a live send session. Retire only a stopped controller with an empty draft.
function Q.RecoveryRelease()
    if not active then return true end
    if active.state~='STOPPED' and active.state~='FAILED' and active.state~='UNKNOWN' then return nil,'ACTIVE_SESSION' end
    local r=M.Read(); if not r or not M.Empty(r) or active.manager.Send~=active.guard then return nil,'CLEAR_DRAFT_OR_RELOAD' end
    -- Uncertain send events may arrive late; require reload before releasing an attempted session.
    if active.state=='FAILED' or active.state=='UNKNOWN' then return nil,'RELOAD_REQUIRED' end
    for _,l in ipairs(active.fence.letters) do if l.attempted and l.status~='SENT' then return nil,'RELOAD_REQUIRED' end end
    release(); return true
end
