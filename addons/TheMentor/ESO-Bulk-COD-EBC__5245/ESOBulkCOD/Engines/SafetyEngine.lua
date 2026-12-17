local EBC=ESOBulkCOD
local M=EBC.MailAdapter
local S={}
EBC.Safety=S
function S.Validate(plan,letter,review,guard)
    local r,e=M.Read(); if not r then return nil,e end
    if r.manager.Send~=guard then return nil,'SEND_GUARD_LOST' end
    local p=EBC.Packages.Get(plan.packageId)
    if not p or p.revision~=plan.revision or p.recipient~=plan.recipient or p.character~=plan.character or p.account~=plan.account or p.world~=plan.world then return nil,'PACKAGE_CHANGED' end
    if r.cap~=plan.attachmentLimit or r.to~=plan.recipient or r.subject~=review.subject or r.body~=review.body then return nil,'DRAFT_CHANGED' end
    if r.moneyMode~=false or r.gold~=0 or r.cod~=review.cod or not M.Gold(r.cod,1) then return nil,'COD_MISMATCH' end
    if r.fee~=review.fee or r.balance<r.fee then return nil,'POSTAGE_MISMATCH_OR_FUNDS' end
    if plan.postageMode=='SELLER_PAYS' and r.cod~=letter.baseCOD then return nil,'BASE_COD_MISMATCH' end
    if plan.postageMode=='BUYER_COVERS' and r.cod-r.fee~=letter.baseCOD then return nil,'NET_MISMATCH' end
    for n=1,r.cap do
        local a=r.slots[n]; local x=letter.attachments[n]
        if x then
            local i=x.item
            if not a or a.bag~=i.bag or a.slot~=i.slot or a.quantity~=i.quantity or a.link~=i.link or not M.ItemMatches(i) then return nil,'ATTACHMENT_MISMATCH' end
        elseif a then return nil,'EXTRA_ATTACHMENT' end
    end
    return r
end
