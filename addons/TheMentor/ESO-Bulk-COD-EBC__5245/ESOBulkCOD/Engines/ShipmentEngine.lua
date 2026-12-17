local EBC=ESOBulkCOD
local S={}
EBC.Shipments=S
local LIMIT=EBC.maxPricingGold -- arithmetic guard, NOT a game limit
local function gold(n,min)
    return type(n)=='number' and n>=min and n<=LIMIT and n==math.floor(n)
end
local function positive(n) return type(n)=='number' and n>0 and n<=LIMIT end

-- Estimate only: one-stack live observations were 10 + 5% of COD.
-- Flat 10 per letter and rounding upward are unverified assumptions for general mail.
-- Never use these values as actual postage or authority to send.
local function estimate(cod) return 10+math.ceil(cod/20) end
local function estimateCovered(net)
    -- Smallest integer x with x - (10 + ceil(x/20)) >= net.
    local x=math.ceil((net+10)*20/19)
    if not gold(x,1) or x-estimate(x)~=net then return nil end
    if x>1 and x-1-estimate(x-1)>=net then return nil end
    return x
end

-- Largest remainder, stable tie break by letter index. If a positive weight
-- rounds to zero, transfer one gold from the letter with largest surplus
-- above its ideal share (which must have >1 gold to give). This guarantees
-- positive per-letter base COD whenever total >= letter count.
local function allocate(letters,total,weight)
    if not gold(total,1) or not positive(weight) or total<#letters then return nil,'INSUFFICIENT_COD' end
    local fractions,used={},0
    for i,l in ipairs(letters) do
        local ideal=total*(l.referenceValue/weight)
        if not positive(ideal) then return nil,'ALLOCATION_RANGE' end
        local base=math.floor(ideal)
        l.ideal=ideal; l.baseCOD=base; used=used+base
        fractions[i]={index=i,fraction=ideal-base}
    end
    local left=total-used
    if left<0 or left>#letters then return nil,'ALLOCATION_PRECISION' end
    table.sort(fractions,function(a,b)
        if a.fraction==b.fraction then return a.index<b.index end
        return a.fraction>b.fraction
    end)
    for i=1,left do local l=letters[fractions[i].index]; l.baseCOD=l.baseCOD+1 end
    local adjusted=false
    for _,l in ipairs(letters) do
        if l.baseCOD==0 then
            local donor,best
            for _,d in ipairs(letters) do
                if d.baseCOD>1 then
                    local surplus=d.baseCOD-d.ideal
                    if not donor or surplus>best then donor,best=d,surplus end
                end
            end
            if not donor then return nil,'INSUFFICIENT_COD' end
            donor.baseCOD=donor.baseCOD-1; l.baseCOD=1; adjusted=true
        end
    end
    local sum=0
    for _,l in ipairs(letters) do
        if not gold(l.baseCOD,1) then return nil,'ALLOCATION_RANGE' end
        sum=sum+l.baseCOD; l.ideal=nil
    end
    if sum~=total then return nil,'ALLOCATION_PRECISION' end
    return true,adjusted
end

-- Pure preview from a fresh, revision-checked package snapshot; never persists
-- a transaction, reserves items, attaches mail or authorizes a send.
function S.Build(id,revision,opts)
    if not EBC.initialized then return nil,'NOT_INITIALIZED' end
    if opts==nil then opts={} end
    if type(opts)~='table' then return nil,'INVALID_SHIPMENT_OPTIONS' end
    for k in pairs(opts) do
        if k~='postageMode' and k~='previewCODCap' then return nil,'INVALID_SHIPMENT_OPTIONS' end
    end
    local mode=opts.postageMode
    if mode==nil then mode=EBC.storage.settings.postageMode end
    if mode~='SELLER_PAYS' and mode~='BUYER_COVERS' then return nil,'INVALID_POSTAGE_MODE' end
    if opts.previewCODCap~=nil and not gold(opts.previewCODCap,1) then return nil,'INVALID_PREVIEW_CAP' end
    local cap=MAIL_MAX_ATTACHED_ITEMS
    if not gold(cap,1) or cap>10000 then return nil,'ATTACHMENT_LIMIT_UNKNOWN' end
    local p,err=EBC.Packages.Revalidate(id,revision,false)
    if not p then return nil,err end
    local v=p.valuation
    if not v.ready or not gold(v.proposedPrice,1) then return nil,'MISSING_PRICE' end
    local rows=v.rows
    -- Group like categories and exact item links, then stable slot order.
    table.sort(rows,function(a,b)
        if a.item.category~=b.item.category then return a.item.category<b.item.category end
        if a.item.link~=b.item.link then return a.item.link<b.item.link end
        return a.item.slot<b.item.slot
    end)
    local plan={status='PREVIEW',authorized=false,packageId=p.id,revision=p.revision,packageName=p.name,
        account=p.account,world=p.world,character=p.character,recipient=p.recipient,
        stackCount=v.stackCount,quantity=v.quantity,basePrice=v.proposedPrice,
        referenceValue=v.referenceValue,marketValue=v.marketValue,attachmentLimit=cap,
        postageMode=mode,postageStatus='ESTIMATED',postageModel='ASSUMED_FLAT_10_PLUS_CEIL_5_PERCENT',
        codLimitStatus='UNVERIFIED',previewCODCap=opts.previewCODCap,letters={},
        estimatedTotalCOD=0,estimatedTotalPostage=0,estimatedNet=0,
        requiresActualPostage=true,requiresCODLimitValidation=true,requiresConfirmation=true}
    for i,r in ipairs(rows) do
        if not positive(r.referenceValue) then return nil,'MISSING_PRICE' end
        local n=math.floor((i-1)/cap)+1
        local l=plan.letters[n]
        if not l then
            l={sequence=n,attachments={},referenceValue=0,quantity=0}; plan.letters[n]=l
        end
        l.attachments[#l.attachments+1]={item=r.item,unitPrice=r.unitPrice,referenceValue=r.referenceValue,source=r.source}
        l.referenceValue=l.referenceValue+r.referenceValue
        l.quantity=l.quantity+r.item.quantity
    end
    plan.mailCount=#plan.letters
    local ok,adjusted=allocate(plan.letters,plan.basePrice,plan.referenceValue)
    if not ok then return nil,adjusted end
    plan.minimumCODAdjustment=adjusted
    for _,l in ipairs(plan.letters) do
        l.attachmentCount=#l.attachments
        local cod=l.baseCOD
        if mode=='BUYER_COVERS' then cod=estimateCovered(cod) end
        if not gold(cod,1) then return nil,'PRICE_RANGE_EXCEEDED' end
        if opts.previewCODCap and cod>opts.previewCODCap then return nil,'PREVIEW_COD_CAP_EXCEEDED' end
        l.estimatedCOD=cod; l.estimatedPostage=estimate(cod); l.estimatedNet=cod-l.estimatedPostage
        l.postageStatus='ESTIMATED'; l.status='PREVIEW'
        plan.estimatedTotalCOD=plan.estimatedTotalCOD+cod
        plan.estimatedTotalPostage=plan.estimatedTotalPostage+l.estimatedPostage
        plan.estimatedNet=plan.estimatedNet+l.estimatedNet
        if plan.estimatedTotalCOD>LIMIT or plan.estimatedTotalPostage>LIMIT then return nil,'PRICE_RANGE_EXCEEDED' end
    end
    plan.nonPositiveNet=plan.estimatedNet<=0
    plan.recipientRequired=p.recipient==nil
    return plan
end

function S.Command(id)
    local p,e=EBC.Packages.Get(id); if not p then EBC.Print(e); return end
    local plan,err=S.Build(id,p.revision); if not plan then EBC.Print(err); return end
    EBC.Print(id..' | '..plan.stackCount..' stacks | '..plan.mailCount..' mails | base COD '..EBC.Text.Number(plan.basePrice,0))
    EBC.Print('Estimated COD '..EBC.Text.Number(plan.estimatedTotalCOD,0)..' | estimated postage '..EBC.Text.Number(plan.estimatedTotalPostage,0)..' | estimated net '..EBC.Text.Number(plan.estimatedNet,0))
    EBC.Print('Preview only; postage model and game COD maximum unverified. No mail sent.')
end
