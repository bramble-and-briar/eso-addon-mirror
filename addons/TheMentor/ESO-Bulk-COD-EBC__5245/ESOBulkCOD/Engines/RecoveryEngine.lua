local EBC=ESOBulkCOD
local R={}; EBC.Recovery=R
local I=EBC.InventoryAdapter
local function copy(t) if type(t)~='table' then return t end; local r={}; for k,v in pairs(t) do r[k]=copy(v) end; return r end
local function same(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~='table' then return a==b end
 for k,v in pairs(a) do if not same(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local function fence()
 if not EBC.initialized then return nil,'NOT_INITIALIZED' end
 local r=EBC.storage.recovery; local f=r.mailFence
 if type(f)~='table' or type(f.key)~='string' then return nil,'NO_VALID_FENCE' end
 for k in pairs(r) do if k~='mailFence' then return nil,'UNKNOWN_RECOVERY_DATA' end end
 local t,e=EBC.Transactions.Owned(f.key); if not t then return nil,e end
 -- ESO may deserialize the duplicated transaction and fence as independent tables.
 -- A disagreement is never silently resolved by selecting one copy.
 if not same(f,t) then return nil,'FENCE_MISMATCH' end
 return t
end
-- Normal cancellation is not a manual disposition of an attempted send.
-- Require a confirmed sent prefix and a wholly unattempted remainder, with
-- no mismatched persisted copies or lost native guard.
local function cancelCandidate()
 local t,e=fence(); if not t then return nil,e end
 if t.state~='READY' and t.state~='STOPPED' and t.state~='AWAITING_CONFIRMATION' then return nil,'MANUAL_RECOVERY_REQUIRED' end
 local sent,remaining=0,0
 for i,l in ipairs(t.letters) do
  if l.status=='SENT' then
   if remaining>0 or l.attempted~=true or l.sendEvidence~='MATCHING_SERVER_EVENT_AND_ABSENT_ATTACHMENTS' then return nil,'MANUAL_RECOVERY_REQUIRED' end
   sent=sent+1
  else
   if l.attempted or l.paymentStatus or (l.status~='READY' and l.status~='STOPPED' and l.status~='AWAITING_CONFIRMATION' and l.status~='PLANNED') then return nil,'MANUAL_RECOVERY_REQUIRED' end
   if i>t.sequence and l.status~='PLANNED' then return nil,'MANUAL_RECOVERY_REQUIRED' end
   remaining=remaining+1
  end
 end
 if remaining==0 or t.sequence~=sent+1 then return nil,'MANUAL_RECOVERY_REQUIRED' end
 local ok,why=EBC.Mail.CancellationContext(t.key); if not ok then return nil,why end
 return t,sent,remaining
end
function R.CancelPreview()
 local t,s,n=cancelCandidate(); if not t then return nil,s end
 return {key=t.key,recipient=t.recipient,total=#t.letters,sent=s,remaining=n}
end
local function remainingPresent(t)
 for _,l in ipairs(t.letters) do
  if l.status~='SENT' then
   for _,a in ipairs(l.attachments) do if not EBC.MailAdapter.ItemMatches(a.item) then return false end end
  end
 end
 return true
end
function R.Cancel(key,confirmation)
 local t,e=cancelCandidate(); if not t then return nil,e end
 if key~=t.key or confirmation~='CANCEL SHIPMENT' then return nil,'CONFIRMATION_REQUIRED' end
 local M=EBC.MailAdapter
 if not remainingPresent(t) then return nil,'UNSENT_INVENTORY_MISMATCH' end
 local r=M.Read(); if not r then return nil,'CANCEL_OPEN_MAIL' end
 local context,contextError=EBC.Mail.CancellationContext(key,r.manager); if not context then return nil,contextError end
 local stamp=GetTimeStamp(); if not I.IsInteger(stamp,0) then return nil,'CLOCK_UNAVAILABLE' end
 local before=copy(t)
 local result=copy(t)
 for _,l in ipairs(result.letters) do
  if l.status~='SENT' then l.previousStatus=l.status; l.status='CANCELLED'; l.cancelledAt=stamp end
 end
 result.previousState=t.state; result.state='CANCELLED'; result.cancelledAt=stamp
 if not EBC.Transactions.Validate(result,key) then return nil,'INVALID_RECOVERY_RESULT' end
 if not M.Empty(r) then
  if not M.OwnedDraft(r,t.letters[t.sequence],t.recipient) then return nil,'CANCEL_DRAFT_CHANGED' end
  local cleared,why=M.ClearOwnedDraft(t.letters[t.sequence],t.recipient,r.manager,function()
   local current=cancelCandidate(); return current and same(current,before) and EBC.Mail.CancellationContext(key,r.manager)
  end); if not cleared then return nil,why end
 end
 -- Clearing can trigger native callbacks. Recheck the fence, current state,
 -- native draft and all remaining identities before any terminal commit.
 local current,why=cancelCandidate(); if not current then return nil,why end
 if not same(current,before) then return nil,'CANCEL_CONTEXT_CHANGED' end
 local after=M.Read(); if not after or after.manager~=r.manager or not M.Empty(after) then return nil,'CANCEL_CLEAR_FAILED' end
 if not remainingPresent(current) then return nil,'UNSENT_INVENTORY_MISMATCH' end
 local ok,err=EBC.Mail.ReleaseCancelled(key); if not ok then return nil,err end
 EBC.storage.transactions[key]=result; EBC.storage.recovery.mailFence=nil
 return EBC.Transactions.Get(key)
end
function R.Review()
 if not EBC.initialized then return nil,'NOT_INITIALIZED' end
 local r=EBC.storage.recovery
 if type(r)~='table' then return nil,'UNKNOWN_RECOVERY_DATA' end
 if r.mailFence==nil then
  if next(r)~=nil then return nil,'UNKNOWN_RECOVERY_DATA' end
  local rows,e=EBC.Transactions.List(); if not rows then return nil,e end
  for _,t in pairs(EBC.storage.transactions) do
   if t.state~='COMPLETED' and t.state~='ARCHIVED' and t.state~='CANCELLED' then return nil,'ORPHANED_TRANSACTION' end
  end
  return nil,'NO_RECOVERY_REQUIRED'
 end
 local t,e=fence(); if not t then return nil,e end
 local out={key=t.key,state=t.state,sequence=t.sequence,letters={}}
 for i,l in ipairs(t.letters) do
  local confirmed=l.status=='SENT' or l.status=='MANUAL_SENT'
  local exact=true
  for _,a in ipairs(l.attachments) do if type(a)~='table' or not EBC.MailAdapter.ItemMatches(a.item) then exact=false end end
  out.letters[i]={sequence=i,status=l.status,confirmed=confirmed,inventoryMatches=exact,reviewRequired=not confirmed}
 end
 return out
end
-- No send, no auto-resume, no automatic inference from backpack absence.
-- Explicitly retire the old revision; all nonconfirmed letters require human disposition.
function R.Archive(key,decisions,confirmation)
 local t,e=fence(); if not t then return nil,e end
 if key~=t.key or confirmation~='ARCHIVE_NO_RESEND' or type(decisions)~='table' then return nil,'CONFIRMATION_REQUIRED' end
 local r=EBC.MailAdapter.Read(); if not r or not EBC.MailAdapter.Empty(r) then return nil,'CLEAR_DRAFT_MANUALLY' end
 local stamp=GetTimeStamp(); if not I.IsInteger(stamp,0) then return nil,'CLOCK_UNAVAILABLE' end
 t=copy(t) -- stage every change before committing; invalid decisions leave both records intact
 local count=0
 for i,l in ipairs(t.letters) do
  if l.status~='SENT' and l.status~='MANUAL_SENT' then
   local d=decisions[i]; if type(d)~='table' or type(d.evidence)~='string' or not d.evidence:match('%S') or #d.evidence>300 then return nil,'MANUAL_EVIDENCE_REQUIRED' end
   if d.status=='MANUAL_SENT' then
    if not l.review then return nil,'NO_REVIEWED_AMOUNT' end
    if l.attempted~=true then return nil,'NO_SEND_ATTEMPT' end
    l.paymentStatus='PENDING'
   elseif d.status=='MANUAL_UNSENT' then
    for _,a in ipairs(l.attachments) do if not EBC.MailAdapter.ItemMatches(a.item) then return nil,'UNSENT_INVENTORY_MISMATCH' end end
    l.paymentStatus=nil
   else return nil,'UNKNOWN_REMAINS_LOCKED' end
   l.previousStatus=l.status; l.status=d.status; l.recoveryEvidence=d.evidence; l.recoveryAt=stamp; count=count+1
  elseif decisions[i]~=nil then return nil,'CONFIRMED_LETTER_IMMUTABLE' end
 end
 local n=0; for _ in pairs(decisions) do n=n+1 end; if n~=count then return nil,'INVALID_DECISIONS' end
 t.previousState=t.state; t.state='ARCHIVED'; t.archivedAt=stamp
 if not EBC.Transactions.Validate(t,key) then return nil,'INVALID_RECOVERY_RESULT' end
 local ok,why=EBC.Mail.RecoveryRelease(); if not ok then return nil,why end
 EBC.storage.transactions[key]=t; EBC.storage.recovery.mailFence=nil
 return EBC.Transactions.Get(key)
end
