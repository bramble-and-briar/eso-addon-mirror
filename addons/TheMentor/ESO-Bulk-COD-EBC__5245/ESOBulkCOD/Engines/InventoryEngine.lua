local EBC = ESOBulkCOD
local A = EBC.InventoryAdapter
local I = {}
EBC.Inventory = I
local snapshot, selected = nil, {}
local lastIssue
function I.LastIssue() if not lastIssue then return nil end; return {reason=lastIssue.reason,name=lastIssue.name,slot=lastIssue.slot} end

local function copy(t)
    local r = {}
    for k,v in pairs(t) do r[k] = v end
    return r
end
local function sameOwner(a,b)
    return a.account == b.account and a.world == b.world and a.character == b.character
end
local function sameStack(a,b)
    return a.bag == b.bag and a.slot == b.slot and a.uniqueId == b.uniqueId and a.instanceId == b.instanceId
        and a.link == b.link and a.quantity == b.quantity and a.quality == b.quality and a.displayQuality == b.displayQuality
        and a.itemType == b.itemType and a.specializedType == b.specializedType and a.category == b.category
end

function I.Scan()
    lastIssue=nil
    snapshot, selected = nil, {}
    if not EBC.initialized then return nil, "NOT_INITIALIZED" end
    local ctx, err = A.Context()
    if not ctx then return nil, err end
    local attach, mailReason = A.FreeAttachmentSlot()
    local rows, bySlot, ids, errors = {}, {}, {}, 0
    for slot=0,ctx.size-1 do
        local row, reason = A.ReadSlot(slot,attach)
        if row then
            rows[#rows+1] = row; bySlot[slot] = row
            if row.uniqueId then
                local previous = ids[row.uniqueId]
                if previous then
                    previous.eligible=false; previous.reason="DUPLICATE_ID"
                    row.eligible=false; row.reason="DUPLICATE_ID"
                else ids[row.uniqueId] = row end
            end
        elseif reason ~= "EMPTY" then errors = errors+1 end
    end
    local after = A.Context()
    if not after or not sameOwner(ctx,after) or ctx.size ~= after.size then return nil,"CONTEXT_CHANGED" end
    snapshot = {owner=ctx, rows=rows, bySlot=bySlot, errors=errors, mailReason=mailReason}
    return I.Summary()
end

function I.Summary()
    if not snapshot then return nil,"SCAN_REQUIRED" end
    local r = {observedStacks=#snapshot.rows, observedQuantity=0, eligibleStacks=0, eligibleQuantity=0,
        excludedStacks=0, selectedStacks=0, selectedQuantity=0, readErrors=snapshot.errors, mailReason=snapshot.mailReason}
    for _,row in ipairs(snapshot.rows) do
        r.observedQuantity = r.observedQuantity+row.quantity
        if row.eligible then r.eligibleStacks=r.eligibleStacks+1; r.eligibleQuantity=r.eligibleQuantity+row.quantity end
        if selected[row.slot] then r.selectedStacks=r.selectedStacks+1; r.selectedQuantity=r.selectedQuantity+row.quantity end
    end
    r.excludedStacks=r.observedStacks-r.eligibleStacks
    return r
end

-- Native type/specialized type, quality and grouped category filters.
-- Search is literal (not a Lua pattern), case-insensitive for ASCII only.
function I.Filter(f)
    if not snapshot then return nil,"SCAN_REQUIRED" end
    f=f or {}
    if type(f)~="table" or (f.query~=nil and type(f.query)~="string") then return nil,"INVALID_FILTER" end
    for _,k in ipairs({"quality","displayQuality","itemType","specializedType","minQuantity","maxQuantity"}) do
        if f[k]~=nil and not A.IsInteger(f[k],0) then return nil,"INVALID_FILTER" end
    end
    if f.minQuantity and f.maxQuantity and f.minQuantity>f.maxQuantity then return nil,"INVALID_FILTER" end
    if f.category~=nil and not ({MATERIALS=true,EQUIPMENT=true,MOTIFS_STYLE_PAGES=true,RECIPES_PLANS=true,CONSUMABLES=true,OTHER=true})[f.category] then return nil,"INVALID_FILTER" end
    if f.eligibleOnly~=nil and type(f.eligibleOnly)~="boolean" then return nil,"INVALID_FILTER" end
    if f.selectedOnly~=nil and type(f.selectedOnly)~="boolean" then return nil,"INVALID_FILTER" end
    local sort=f.sort or "slot"
    if sort~="slot" and sort~="name" and sort~="quantity" and sort~="quality" then return nil,"INVALID_SORT" end
    if f.descending~=nil and type(f.descending)~="boolean" then return nil,"INVALID_SORT" end
    local q=string.lower(f.query or "")
    local out,names={},{}
    for _,r in ipairs(snapshot.rows) do
        if sort=="name" or q~="" then names[r.slot]=type(r.name)=="string" and string.lower(EBC.Text.ItemName(r.name)) or "" end
        if (f.eligibleOnly==false or r.eligible) and (not f.selectedOnly or selected[r.slot])
            and (f.quality==nil or r.quality==f.quality) and (f.displayQuality==nil or r.displayQuality==f.displayQuality)
            and (f.category==nil or r.category==f.category) and (f.itemType==nil or r.itemType==f.itemType) and (f.specializedType==nil or r.specializedType==f.specializedType)
            and (not f.minQuantity or r.quantity>=f.minQuantity) and (not f.maxQuantity or r.quantity<=f.maxQuantity)
            and (q=="" or names[r.slot]:find(q,1,true)) then
            local item=copy(r); item.selected=selected[r.slot] == true; out[#out+1]=item
        end
    end
    local function sortValue(r)
        if sort=="name" then return names[r.slot] end
        return type(r[sort])=="number" and r[sort] or -1
    end
    table.sort(out,function(a,b)
        local av,bv=sortValue(a),sortValue(b)
        if av==bv then return a.slot<b.slot end
        if f.descending then return av>bv end
        return av<bv
    end)
    return out
end

local function validate(row, ctx, attach)
    if not row or not row.eligible then return nil,"NOT_ELIGIBLE" end
    if not sameOwner(snapshot.owner,ctx) or ctx.size~=snapshot.owner.size or row.slot>=ctx.size then return nil,"CONTEXT_CHANGED" end
    if not attach then return nil,"MAIL_CONTEXT_UNKNOWN" end
    local now, err=A.ReadSlot(row.slot,attach)
    if not now then lastIssue={reason=err,name=row.name,slot=row.slot}; return nil,err end
    if not now.eligible then lastIssue={reason=now.reason,name=row.name,slot=row.slot}; return nil,now.reason end
    if not sameStack(row,now) then lastIssue={reason="STACK_CHANGED",name=row.name,slot=row.slot}; return nil,"STACK_CHANGED" end
    local ref=copy(now)
    ref.account=ctx.account; ref.world=ctx.world; ref.character=ctx.character
    return ref
end

function I.Select(slot, enabled)
    lastIssue=nil
    if not snapshot then return nil,"SCAN_REQUIRED" end
    if not A.IsInteger(slot,0) or type(enabled)~="boolean" then return nil,"INVALID_SELECTION" end
    if not enabled then selected[slot]=nil; return true end
    local ctx,err=A.Context(); if not ctx then return nil,err end
    local attach=A.FreeAttachmentSlot()
    local ref,reason=validate(snapshot.bySlot[slot],ctx,attach)
    if not ref then return nil,reason end
    selected[slot]=true; return true
end

function I.SelectAll(f)
    local rows,err=I.Filter(f); if not rows then return nil,err end
    local ctx,reason=A.Context(); if not ctx then return nil,reason end
    local attach=A.FreeAttachmentSlot()
    local pending={}
    for _,row in ipairs(rows) do
        if row.eligible then
            local ref,why=validate(snapshot.bySlot[row.slot],ctx,attach)
            if not ref then return nil,why end
            pending[row.slot]=true
        end
    end
    -- Merge only after all matching eligible rows are verified.
    for slot in pairs(pending) do selected[slot]=true end
    return I.Summary()
end
function I.ClearSelection() selected={} end

function I.GetSelected()
    lastIssue=nil
    if not snapshot then return nil,"SCAN_REQUIRED" end
    local ctx,err=A.Context(); if not ctx then return nil,err end
    if not sameOwner(snapshot.owner,ctx) or ctx.size~=snapshot.owner.size then return nil,"CONTEXT_CHANGED" end
    local attach=A.FreeAttachmentSlot()
    local result,seen={},{}
    for _,row in ipairs(snapshot.rows) do
        if selected[row.slot] then
            local ref,why=validate(row,ctx,attach)
            if not ref then return nil,why end
            if seen[ref.uniqueId] then return nil,"DUPLICATE_ID" end
            seen[ref.uniqueId]=true; result[#result+1]=ref
        end
    end
    return result
end

-- Recheck saved whole-stack references against a fresh snapshot without altering
-- the current selection on failure. Never relocate an item by matching its name.
function I.RestoreReferences(refs, selectItems)
    lastIssue=nil
    if type(refs)~="table" or #refs==0 then return nil,"EMPTY_REFERENCES" end
    local oldSnapshot,oldSelected=snapshot,selected
    local summary,err=I.Scan()
    local function finish(result,reason)
        if not result or not selectItems then snapshot,selected=oldSnapshot,oldSelected end
        return result,reason
    end
    if not summary then return finish(nil,err) end
    if summary.readErrors>0 then return finish(nil,"INCOMPLETE_SCAN") end
    local ctx,why=A.Context(); if not ctx then return finish(nil,why) end
    local attach=A.FreeAttachmentSlot()
    local result,seen={},{}
    for _,ref in ipairs(refs) do
        if type(ref)~="table" or not sameOwner(ref,ctx) or not A.IsInteger(ref.slot,0) then return finish(nil,"CONTEXT_CHANGED") end
        local row=snapshot.bySlot[ref.slot]
        if not row or not sameStack(ref,row) then lastIssue={reason="STACK_CHANGED",name=ref.name,slot=ref.slot}; return finish(nil,"STACK_CHANGED") end
        local current,reason=validate(row,ctx,attach)
        if not current then return finish(nil,reason) end
        if seen[current.uniqueId] then return finish(nil,"DUPLICATE_ID") end
        seen[current.uniqueId]=true
        result[#result+1]=current
        selected[row.slot]=true
    end
    return finish(result)
end

-- Explicit working-selection refresh. Saved drafts and their prices are never changed.
function I.RefreshSelection()
    if not snapshot then return nil,"SCAN_REQUIRED" end
    local oldSnapshot,oldSelected=snapshot,selected
    local summary,err=I.Scan()
    local function reject(reason) snapshot,selected=oldSnapshot,oldSelected; return nil,reason end
    if not summary then return reject(err) end
    if summary.readErrors>0 then return reject("INCOMPLETE_SCAN") end
    if not sameOwner(oldSnapshot.owner,snapshot.owner) then return reject("CONTEXT_CHANGED") end
    local ctx,why=A.Context(); if not ctx then return reject(why) end
    local attach=A.FreeAttachmentSlot(); if not attach then return reject("MAIL_CONTEXT_UNKNOWN") end
    local result={kept={},removed={}}
    for _,old in ipairs(oldSnapshot.rows) do
        if oldSelected[old.slot] then
            local now=snapshot.bySlot[old.slot]
            local ref=now and sameStack(old,now) and validate(now,ctx,attach)
            if ref then selected[old.slot]=true; result.kept[old.uniqueId]=true
            else result.removed[#result.removed+1]={name=old.name,slot=old.slot} end
        end
    end
    result.summary=I.Summary(); lastIssue=nil; return result
end

function I.Command(cmd)
    if cmd=="inventory scan" then
        local s,err=I.Scan()
        if not s then EBC.Print("Inventory scan stopped: "..err); return end
        EBC.Print("Observed stacks: "..s.observedStacks.." | Eligible now: "..s.eligibleStacks.." | Excluded: "..s.excludedStacks.." | Read errors: "..s.readErrors)
        if s.mailReason then EBC.Print("Mail context: "..s.mailReason) end
        EBC.Print("Snapshot only. Selection cleared; revalidation required.")
    elseif cmd=="inventory list" then
        local rows,err=I.Filter(); if not rows then EBC.Print(err); return end
        EBC.Print("Eligible snapshot stacks: "..#rows.." (first 20)")
        for i=1,math.min(20,#rows) do
            local r=rows[i]; EBC.Print(r.slot.." | "..EBC.Text.ItemName(r.name).." x"..r.quantity)
        end
    else EBC.Print(EBC.Text.help) end
end
