-- Original batch planner and verification state machine; no ESO globals needed.
AdvancedStackSplitter = AdvancedStackSplitter or {}
local A = AdvancedStackSplitter
local E = {}
A.Engine = E

local function integer(n)
    return type(n) == "number" and n == math.floor(n) and n >= 1 and n <= 2147483647
end
function E.plan(total, amount, chunk, free)
    if not integer(total) or not integer(amount) or amount > total then
        return nil, "Enter an amount from 1 to the source stack size."
    end
    if not integer(chunk) or chunk > amount then
        return nil, "Items per stack must be from 1 to the amount to split."
    end
    local groups = math.ceil(amount / chunk)
    local moves = groups - (amount == total and 1 or 0)
    local last = amount - (groups - 1) * chunk
    local p = {total=total, amount=amount, chunk=chunk, groups=groups,
        moves=moves, last=last, sourceAfter=amount==total and last or total-amount}
    if moves == 0 then return p, "This would leave the stack unchanged." end
    if type(free) ~= "number" or free < moves then
        return p, "Not enough empty slots to complete this split."
    end
    return p
end
local function same(a,b)
    return a and b and a.qty == b.qty and a.link == b.link and a.id == b.id
       and a.uid == b.uid and not a.locked and not b.locked
end
E.same = same
local function slots(adapter, bag)
    local size = adapter.size(bag)
    if type(size) ~= "number" or size < 1 then return nil end
    local out = {}
    for i=0,size-1 do
        local s = adapter.read(bag,i)
        if s and s.empty then out[#out+1] = i end
    end
    return out
end
E.slots = slots
function E.new(adapter, notify)
    local self = {adapter=adapter, notify=notify, delay=250, timeout=8000}
    function self:emit(message)
        self.message=message
        if self.notify then self.notify(self) end
    end
    function self:finish(message, uncertain)
        if not self.active then return end
        self.active=false; self.uncertain=uncertain or false
        self.pending=nil
        self:emit(message)
    end
    function self:start(bag, slot, original, amount, chunk)
        if self.active then return false, "A split is already in progress." end
        local permitted, why = adapter.guard(bag)
        if not permitted then return false, why end
        local current=adapter.read(bag,slot)
        if not same(original,current) then return false, "Source stack changed. Select it again." end
        local free=slots(adapter,bag)
        local p,err=E.plan(current.qty,amount,chunk,free and #free or 0)
        if err then return false,err end
        self.bag=bag; self.slot=slot; self.expected=current; self.plan=p
        self.completed=0; self.moved=0; self.pending=nil; self.stop=nil
        self.active=true; self.uncertain=false; self.nextAt=adapter.now()
        self:emit("Splitting…")
        return true
    end
    function self:cancel(message, inaccessible)
        if not self.active then return end
        self.stop=message or "Cancelled."
        if self.pending and inaccessible then
            self:finish(self.stop.." Last move unverified; inspect inventory.",true)
        elseif not self.pending then
            self:finish(self.stop)
        else
            self:emit("Stopping after the current move is verified…")
        end
    end
    function self:tick()
        if not self.active then return end
        local now=adapter.now()
        local ok,why=adapter.guard(self.bag)
        if not ok then
            self:cancel(why,true)
            return
        end
        if self.pending then
            local p=self.pending
            local source=adapter.read(self.bag,self.slot)
            local dest=adapter.read(self.bag,p.dest)
            if source and dest and source.qty==p.before.qty-p.quantity
                and source.link==p.before.link and source.id==p.before.id
                and dest.qty==p.quantity and dest.id==p.before.id
                and dest.link==p.before.link then
                self.expected=source
                self.completed=self.completed+1
                self.moved=self.moved+p.quantity
                self.pending=nil; self.nextAt=now+self.delay
                if self.stop then self:finish(self.stop)
                elseif self.completed==self.plan.moves then
                    self:finish("Split complete.")
                else self:emit("Splitting…") end
            elseif now>=p.deadline then
                self:finish("Move not verified. Stopped; inspect inventory before trying again.",true)
            end
            return
        end
        if self.stop then self:finish(self.stop); return end
        if now<self.nextAt then return end
        local source=adapter.read(self.bag,self.slot)
        if not same(self.expected,source) then
            self:finish("Source stack changed. No further moves requested."); return
        end
        local free=slots(adapter,self.bag)
        if not free or #free<self.plan.moves-self.completed then
            self:finish("Not enough empty slots remaining. Stopped."); return
        end
        local dest=free[1]
        local quantity=math.min(self.plan.chunk,self.plan.amount-self.moved)
        -- Only ever move to a truly empty slot in the same bag.
        local currentDest=adapter.read(self.bag,dest)
        if not currentDest or not currentDest.empty or quantity>=source.qty then
            self:finish("Inventory changed. Stopped."); return
        end
        self.pending={dest=dest,quantity=quantity,before=source,deadline=now+self.timeout}
        local accepted,reason=adapter.move(self.bag,self.slot,dest,quantity)
        if not accepted then
            -- No retry: an uncertain rejected request may still arrive.
            self:finish((reason or "ESO did not accept the move.").." Inspect inventory.",true)
        end
    end
    return self
end
