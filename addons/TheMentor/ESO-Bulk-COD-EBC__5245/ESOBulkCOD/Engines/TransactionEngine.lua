local EBC=ESOBulkCOD
local T={}; EBC.Transactions=T
local I=EBC.InventoryAdapter
local function copy(t) if type(t)~='table' then return t end; local r={}; for k,v in pairs(t) do r[k]=copy(v) end; return r end
local states={READY=true,PLANNED=true,PREPARING=true,AWAITING_CONFIRMATION=true,SENDING=true,ACKNOWLEDGED=true,SENT=true,FAILED=true,UNKNOWN=true,STOPPED=true,CANCELLED=true,COMPLETED=true,ARCHIVED=true,MANUAL_SENT=true,MANUAL_UNSENT=true}
local function review(l,t)
 local r=l.review
 return type(r)=='table' and r.sequence==l.sequence and r.recipient==t.recipient and EBC.MailAdapter.Gold(r.cod,1) and EBC.MailAdapter.Gold(r.fee,0) and r.net==r.cod-r.fee
end
local function validate(t,key)
 if type(t)~='table' or t.key~=key or type(t.packageId)~='string' or not I.IsInteger(t.revision,1) or key~=t.packageId..':'..t.revision or t.account~=EBC.storageAccount or t.world~=EBC.storageWorld or type(t.character)~='string' or type(t.recipient)~='string' or not states[t.state] or not I.IsInteger(t.createdAt,0) or not I.IsInteger(t.basePrice,1) or type(t.letters)~='table' or #t.letters<1 or #t.letters>1000 or not I.IsInteger(t.sequence,1) or t.sequence>#t.letters then return false end
 local n,total=0,0
 local cancelledTail=false
 for k,l in pairs(t.letters) do
  if not I.IsInteger(k,1) or k>#t.letters or type(l)~='table' or l.sequence~=k or not states[l.status] or not I.IsInteger(l.baseCOD,1) or type(l.attachments)~='table' or #l.attachments<1 then return false end
  local ac=0
  for j,a in pairs(l.attachments) do
   if not I.IsInteger(j,1) or j>#l.attachments or type(a)~='table' or type(a.item)~='table' or a.item.account~=t.account or a.item.world~=t.world or a.item.character~=t.character or type(a.item.uniqueId)~='string' or not I.IsInteger(a.item.quantity,1) then return false end
   ac=ac+1
  end
  if ac~=#l.attachments then return false end
  if l.review~=nil and not review(l,t) then return false end
  if (l.status=='SENT' or l.status=='MANUAL_SENT' or l.status=='SENDING' or l.status=='ACKNOWLEDGED') and not review(l,t) then return false end
  if t.state=='COMPLETED' and l.status~='SENT' then return false end
  if t.state=='ARCHIVED' and l.status~='SENT' and l.status~='MANUAL_SENT' and l.status~='MANUAL_UNSENT' then return false end
  if t.state=='CANCELLED' then
   if l.status=='SENT' then
    if l.attempted~=true or l.sendEvidence~='MATCHING_SERVER_EVENT_AND_ABSENT_ATTACHMENTS' then return false end
   elseif l.attempted or (l.status~='CANCELLED' and (t.cancelledAt~=nil or l.status~='PLANNED')) then return false end
  end
  if (l.status=='SENT' or l.status=='MANUAL_SENT' or l.status=='SENDING' or l.status=='ACKNOWLEDGED') and l.attempted~=true then return false end
  local p=l.paymentStatus
  if p~=nil and p~='PENDING' and p~='PAID' and p~='RETURNED' then return false end
  if p~=nil and l.status~='SENT' and l.status~='MANUAL_SENT' then return false end
  if p=='PAID' or p=='RETURNED' then
   if type(l.paymentEvidence)~='string' or l.paymentEvidence=='' or not I.IsInteger(l.paymentAt,0) then return false end
  end
  n=n+1; total=total+l.baseCOD
 end
 if t.state=='CANCELLED' then
  if t.cancelledAt~=nil and not I.IsInteger(t.cancelledAt,0) then return false end
  for _,l in ipairs(t.letters) do
   if l.status=='SENT' then if cancelledTail then return false end else cancelledTail=true end
  end
  if not cancelledTail then return false end
 end
 return n==#t.letters and total==t.basePrice
end
T.Validate=validate
local function registry()
 if not EBC.initialized or not EBC.storage then return nil,'NOT_INITIALIZED' end
 local r=EBC.storage.transactions
 for k,t in pairs(r) do if type(k)~='string' or not validate(t,k) then return nil,'INVALID_TRANSACTION_REGISTRY' end end
 return r
end
local function owned(key)
 local r,e=registry(); if not r then return nil,e end
 local t=r[key]; if not t then return nil,'NOT_FOUND' end
 local c=I.Context(); if not c or c.account~=t.account or c.world~=t.world or c.character~=t.character then return nil,'WRONG_OWNER' end
 return t
end
T.Owned=owned
function T.List()
 local r,e=registry(); if not r then return nil,e end
 local c=I.Context(); if not c then return nil,'IDENTITY_UNAVAILABLE' end
 local out={}; for _,t in pairs(r) do if t.character==c.character and t.account==c.account and t.world==c.world then out[#out+1]=copy(t) end end
 table.sort(out,function(a,b) if a.createdAt==b.createdAt then return a.key<b.key end; return a.createdAt>b.createdAt end)
 return out
end
function T.Get(key) local t,e=owned(key); if not t then return nil,e end; return copy(t) end
function T.MarkPayment(key,sequence,status,amount,evidence)
 local t,e=owned(key); if not t then return nil,e end
 local f=EBC.storage.recovery.mailFence
 if f~=nil and (type(f)~='table' or f.key==key) then return nil,'RECOVERY_REVIEW_REQUIRED' end
 if not I.IsInteger(sequence,1) then return nil,'INVALID_SEQUENCE' end
 local l=t.letters[sequence]; if not l or (l.status~='SENT' and l.status~='MANUAL_SENT') or l.paymentStatus~='PENDING' then return nil,'NOT_PENDING_PAYMENT' end
 if (status~='PAID' and status~='RETURNED') or type(evidence)~='string' or not evidence:match('%S') or #evidence>300 or amount~=(status=='PAID' and l.review.cod or 0) then return nil,'INVALID_PAYMENT_EVIDENCE' end
 local stamp=GetTimeStamp(); if not I.IsInteger(stamp,0) then return nil,'CLOCK_UNAVAILABLE' end
 l.paymentStatus=status; l.paymentAt=stamp; l.paymentEvidence=evidence; l.paymentSource='MANUAL'; return copy(l)
end
function T.Summary()
 local rows,e=T.List(); if not rows then return nil,e end
 local s={transactions=#rows,sent=0,manualSent=0,paid=0,pending=0,returned=0,postage=0,uncertain=0,uncertainPostage=0,partialPackages=0}
 for _,t in ipairs(rows) do
  local paid,dispatched=0,0
  for _,l in ipairs(t.letters) do
   if l.status=='SENT' or l.status=='MANUAL_SENT' then
    dispatched=dispatched+1; s.sent=s.sent+l.review.cod; s.postage=s.postage+l.review.fee
    if l.status=='MANUAL_SENT' then s.manualSent=s.manualSent+l.review.cod end
    if l.paymentStatus=='PAID' then s.paid=s.paid+l.review.cod; paid=paid+1
    elseif l.paymentStatus=='RETURNED' then s.returned=s.returned+l.review.cod
    else s.pending=s.pending+l.review.cod end
   elseif l.status=='UNKNOWN' or l.status=='SENDING' or l.status=='ACKNOWLEDGED' or l.status=='FAILED' then
    s.uncertain=s.uncertain+1; if l.review then s.uncertainPostage=s.uncertainPostage+l.review.fee end
   end
  end
  if paid>0 and paid<(t.state=='CANCELLED' and dispatched or #t.letters) then s.partialPackages=s.partialPackages+1 end
 end
 s.net=s.paid-s.postage; return s
end
function T.Command()
 local s,e=T.Summary(); if not s then EBC.Print(e); return end
 EBC.Print('Transactions: '..s.transactions..' | Sent COD: '..EBC.Text.Number(s.sent,0)..' | Manually paid: '..EBC.Text.Number(s.paid,0)..' | Pending: '..EBC.Text.Number(s.pending,0)..' | Returned COD: '..EBC.Text.Number(s.returned,0))
 EBC.Print('Recorded postage: '..EBC.Text.Number(s.postage,0)..' | Net recorded: '..EBC.Text.Number(s.net,0)..' | Uncertain letters: '..s.uncertain..' | Uncertain possible fees: '..EBC.Text.Number(s.uncertainPostage,0))
end
