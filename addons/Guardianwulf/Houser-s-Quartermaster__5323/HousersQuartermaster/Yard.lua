-- Houser's Quartermaster: storehouses. In a home you have ticked, he counts what stands about when
-- you arrive (reads only), and asks before he collects the pieces that would stack with what you
-- keep in your stores. Everything else stays exactly where it stands. Nothing happens in any other home.

local HQ = HousersQuartermaster
local Y = {}
HQ.Yard = Y

local EV = "HousersQuartermasterYard"
local TICK_MS, GAP_MS, TIMEOUT_MS, SPARE = 100, 400, 4000, 1
local win, buttons, waiting
local job

local function Say(line) d("|cC5A45A[Quartermaster]|r " .. line) end
local function Pieces(n) return HQ.Plural(n, "furnishing", "furnishings") end

function Y.HouseName(houseId) return zo_strformat("<<1>>", GetCollectibleName(GetCollectibleIdForHouse(houseId))) end

-- the storehouse you are standing in, or nil: yours, and ticked
function Y.Here()
    local house = GetCurrentZoneHouseId()
    if house and house ~= 0 and IsOwnerOfCurrentHouse() and HQ.sv.storehouses[house] and not HQ.sv.locked[house] then return house end
end

-- Placed pieces have no bag slot, so both sides are matched by item and bound state.
local function Key(itemId, bound) return itemId .. (bound and "b" or "u") end
function Y.SlotKey(bag, slot) return Key(GetItemId(bag, slot), IsItemBound(bag, slot)) end

-- ---------------------------------------------------------------- what your stores have room for
-- Written down whenever stock is taken, because your chests may not be readable from here.

function Y.NoteStores(homes, kinds, open, swaps)
    -- keys: the exact kind, as the game stacks it. Two pieces can share a name and number and still not stack,
    -- so the guild warehouse goes by this; placed pieces only show their number, so storehouses go by the other.
    local room, to, keys = {}, {}, {}
    for key, home in pairs(homes) do
        if home.room > 0 then keys[key] = { to = home.to, room = home.room } end
        local link = kinds[key] and kinds[key].link
        if link and home.room > 0 then room[link], to[link] = home.room, home.to end
    end
    HQ.sv.stores = { time = GetTimeStamp(), room = room, to = to, keys = keys, open = open or 0, swaps = swaps or 0 }
end

-- What could leave a storehouse, in this order: onto a stack at home, into a space that is open at home, and
-- into a space of the guild warehouse. Kinds with several pieces come first, because in a chest they share one space; then
-- bound ones, because only your home can take them; then the most pieces. What is left of a kind with several may still swap
-- with a single piece in a chest. list = { { key, name, loose } }; returns { key = { stack, open, guild, swap } }.
local STACK = 100
function Y.Fit(list)
    local stores, fit = HQ.sv.stores, {}
    if not stores then return fit end
    local open, guildFree, swaps = stores.open or 0, 0, stores.swaps or 0
    local notes = HQ.Warehouse.Notes()
    if notes and notes.free then
        guildFree = notes.free
        for _, note in pairs(HQ.sv.spill or {}) do       -- already promised to pieces you carry
            if note.guild == HQ.sv.warehouse.guild then for _ in pairs(note.keys) do guildFree = guildFree - 1 end end
        end
    end
    local order = {}
    for _, kind in ipairs(list) do if kind.loose > 0 then order[#order + 1] = kind end end
    table.sort(order, function(a, b)
        local x, y = a.key:sub(-1) == "b", b.key:sub(-1) == "b"
        if (a.loose > 1) ~= (b.loose > 1) then return a.loose > 1 end
        if x ~= y then return x end
        if a.loose ~= b.loose then return a.loose > b.loose end
        return a.key < b.key
    end)
    for _, kind in ipairs(order) do
        local left, f = kind.loose, { stack = 0, open = 0, guild = 0, swap = 0 }
        f.stack = math.min(left, stores.room[kind.key] or 0)
        left = left - f.stack
        while left > 0 and open > 0 do
            local n = math.min(left, STACK)
            open, left, f.open = open - 1, left - n, f.open + n
        end
        if left > 0 and kind.key:sub(-1) == "u" then        -- bound pieces can't go into a guild bank
            while left > 0 and guildFree > 0 do
                local n = math.min(left, STACK)
                guildFree, left, f.guild = guildFree - 1, left - n, f.guild + n
            end
        end
        while left > 1 and swaps > 0 do
            local n = math.min(left, STACK)
            swaps, left, f.swap = swaps - 1, left - n, f.swap + n
        end
        if left < kind.loose then fit[kind.key] = f end
    end
    return fit
end

-- ---------------------------------------------------------------- the count (reads only)

local function PieceKey(id)
    local link = GetPlacedFurnitureLink(id, LINK_STYLE_DEFAULT)
    if not link or link == "" then return nil end          -- a collectible: assistants, pets, chests
    return Key(GetItemLinkItemId(link), IsItemLinkBound(link))
end

-- part of a linked group: taking one away would pull the group apart
local function IsLinked(id) return GetPlacedFurnitureParent(id) ~= nil or select("#", GetPlacedFurnitureChildren(id)) > 0 end

-- Returns the catalogue, and the pieces that could leave: each knows where to (why).
function Y.Count()
    local house = Y.Here()
    if not house then return end
    local kinds, list, pieces, loosies = {}, {}, 0, {}
    local id = GetNextPlacedHousingFurnitureId(nil)
    while id do
        local key = PieceKey(id)
        if key then
            local name = zo_strformat("<<1>>", (GetPlacedHousingFurnitureInfo(id)))
            pieces = pieces + 1
            if not kinds[key] then
                kinds[key] = { key = key, name = name, count = 0, loose = 0 }
                list[#list + 1] = kinds[key]
            end
            kinds[key].count = kinds[key].count + 1
            local loose = not IsLinked(id)
            if loose then
                kinds[key].loose = kinds[key].loose + 1
                loosies[#loosies + 1] = { id = id, key = key, name = name }
            end
        end
        id = GetNextPlacedHousingFurnitureId(id)
    end
    -- what you asked for is set aside first
    local asked, names = HQ.Fetch.FromHouse(house, loosies)
    for _, p in ipairs(asked) do kinds[p.key].loose = kinds[p.key].loose - 1 end
    local fit, take = Y.Fit(list), {}
    for _, p in ipairs(asked) do kinds[p.key].loose = kinds[p.key].loose + 1 end
    for _, why in ipairs({ "stack", "open", "swap", "guild" }) do       -- a full pack stops him: the surest places come first
        for _, p in ipairs(loosies) do
            local f = fit[p.key]
            if not p.why and not p.fetch and f and f[why] > 0 then
                f[why], p.why = f[why] - 1, why
                take[#take + 1] = p
            end
        end
    end
    HQ.sv.catalogue = HQ.sv.catalogue or {}
    HQ.sv.catalogue[house] = { time = GetTimeStamp(), pieces = pieces, list = list }
    return HQ.sv.catalogue[house], take, asked, names
end

-- "rock (12), vine (3) and 4 more kinds"
local function Names(take, most)
    local n, order = {}, {}
    for _, p in ipairs(take) do
        if not n[p.name] then n[p.name] = 0; order[#order + 1] = p.name end
        n[p.name] = n[p.name] + (p.count or 1)
    end
    table.sort(order, function(a, b) if n[a] ~= n[b] then return n[a] > n[b] end return a < b end)
    local parts = {}
    for i = 1, math.min(most, #order) do parts[i] = order[i] .. " (" .. n[order[i]] .. ")" end
    local line = table.concat(parts, ", ")
    if #order > most then line = line .. " and " .. HQ.Plural(#order - most, "more kind", "more kinds") end
    return line
end

-- ---------------------------------------------------------------- word of it at your chests

-- The storehouse, other than the one you are in, with the most that would stack here.
function Y.Trip()
    local stores = HQ.sv.stores
    if not stores then return nil end
    local best, most, what, only
    for house, book in pairs(HQ.sv.catalogue or {}) do
        if HQ.sv.storehouses[house] and not HQ.sv.locked[house] and house ~= GetCurrentZoneHouseId() then
            local n, some, stacks = 0, {}, 0
            local fit = Y.Fit(book.list)
            for _, kind in ipairs(book.list) do
                local f = fit[kind.key]
                if f then
                    local fits = f.stack + f.open + f.guild
                    n, stacks = n + fits, stacks + f.stack
                    some[#some + 1] = { name = kind.name, count = fits }
                end
            end
            if n > (most or 0) then best, most, what, only = house, n, some, stacks == n end
        end
    end
    return best and HQ.Say(only and "trip" or "triproom", { n = Pieces(most), list = Names(what, 3), house = Y.HouseName(best) }) or nil
end

-- ---------------------------------------------------------------- his window in the storehouse

local function Build()
    win = WINDOW_MANAGER:CreateTopLevelWindow(EV .. "Window")
    Y.win = win
    win:SetDimensions(420, 260)
    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    local pos = HQ.sv.yardPos
    if pos then win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos.x, pos.y) else win:SetAnchor(CENTER, GuiRoot, CENTER, 0, -120) end
    win:SetHandler("OnMoveStop", function(self) HQ.sv.yardPos = { x = self:GetLeft(), y = self:GetTop() } end)
    local back = WINDOW_MANAGER:CreateControl(EV .. "Back", win, CT_BACKDROP)
    back:SetAnchorFill(win)
    back:SetCenterColor(0.02, 0.02, 0.03, 1)
    back:SetEdgeColor(0, 0, 0, 0)
    CreateControlFromVirtual(EV .. "BG", win, "ZO_DefaultBackdrop"):SetAnchorFill(win)
    local head = WINDOW_MANAGER:CreateControl(EV .. "Head", win, CT_LABEL)
    head:SetFont("ZoFontWinH3")
    head:SetColor(0.77, 0.64, 0.35, 1)
    head:SetText("Houser's Quartermaster")
    head:SetAnchor(TOP, win, TOP, 0, 10)
    local text = WINDOW_MANAGER:CreateControl(EV .. "Text", win, CT_LABEL)
    text:SetFont("ZoFontGame")
    text:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 44)
    text:SetDimensions(388, 150)
    Y.text = text
    buttons = {}
    for i = 1, 3 do
        local b = CreateControlFromVirtual(EV .. "B" .. i, win, "ZO_DefaultButton")
        b:SetDimensions(i == 3 and 388 or 190, 28)
        b:SetHandler("OnClicked", function() if b.run then b.run() end end)
        buttons[i] = b
    end
    Y.buttons = buttons
end

local function Show(line, label1, run1, label2, run2, label3, run3)
    if not win then Build() end
    Y.noted = nil
    Y.text:SetText(line)
    Y.text:SetHeight(2000)
    local height = math.max(100, math.ceil(Y.text:GetTextHeight()) + 8)
    Y.text:SetHeight(height)
    win:SetHeight(height + (label3 and 138 or 104))
    for i, set in ipairs({ { label1, run1 }, { label2, run2 }, { label3, run3 } }) do
        buttons[i]:ClearAnchors()
        buttons[i]:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, i == 2 and 214 or 16, i < 3 and label3 and -48 or -14)
        buttons[i]:SetHidden(set[1] == nil)
        if set[1] then buttons[i]:SetText(set[1]); buttons[i].run = set[2] end
    end
    win:SetHidden(false)
end

Y.Show = Show
Y.PieceKey = PieceKey

-- every loose piece standing here: { { id, key } }
function Y.Loose()
    local list, id = {}, GetNextPlacedHousingFurnitureId(nil)
    while id do
        local key = PieceKey(id)
        if key and not IsLinked(id) then list[#list + 1] = { id = id, key = key } end
        id = GetNextPlacedHousingFurnitureId(id)
    end
    return list
end

function Y.Hide() if win then win:SetHidden(true) end end

-- a question of his in this window; if it is in use, in chat only
function Y.Ask(line, ...)
    Say(line)
    if job or win and not win:IsHidden() and not Y.noted then return end
    Show(line, ...)
    if not SCENE_MANAGER:IsInUIMode() then SCENE_MANAGER:SetInUIMode(true) end
end

-- a word from him in this window, unless it is in use
function Y.Note(line)
    if job or win and not win:IsHidden() and not Y.noted then return end
    Show(line, "Very good", Y.Hide)
    Y.noted = true             -- only a remark: the next one may take its place
end

-- ---------------------------------------------------------------- collecting

-- how many of this kind are in your pack
local function Carried(key)
    local n = 0
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local stack = GetSlotStackSize(BAG_BACKPACK, slot)
        if stack > 0 and IsItemPlaceableFurniture(BAG_BACKPACK, slot) and Y.SlotKey(BAG_BACKPACK, slot) == key then n = n + stack end
    end
    return n
end

-- still standing here, and still the piece he counted?
local function Stands(p)
    local name = GetPlacedHousingFurnitureInfo(p.id)
    return name ~= nil and name ~= "" and PieceKey(p.id) == p.key
end

-- The housing editor has a "Retrieve To" setting: pieces may go straight to a chest or the vault. He needs them in your
-- pack, so he sets it for as long as he works, and then back to what you had chosen.
local yours
local function IntoPack()
    local bag = HousingEditorGetRetrieveToBag()
    if bag ~= BAG_BACKPACK then
        yours = yours or bag
        HousingEditorSetRetrieveToBag(BAG_BACKPACK)
    end
end
local function AsYouHadIt()
    if yours then HousingEditorSetRetrieveToBag(yours) end
    yours = nil
end

local function Finish(why)
    EVENT_MANAGER:UnregisterForUpdate(EV)
    AsYouHadIt()
    local done = job
    job = nil
    if not done then return end
    local line = HQ.Say(why, { n = Pieces(done.taken) })
    if done.taken > 0 and done.plain then       -- you told him to: what happens to it next is up to you
        line = line .. " " .. HQ.Say("picked")
    elseif done.taken > 0 and done.asked then
        line = (why == "yarddone" and "" or line .. " ") .. HQ.Say("fetched", { n = Pieces(done.taken) })
    elseif done.taken > 0 then
        HQ.Sort.leavePack = nil
        HQ.Sort.standing = true        -- the next chest you open, he offers to put them away
        line = line .. " " .. HQ.Say("yardnext")
    end
    if Y.Here() == done.house then                   -- fresh notes of what is left
        local book = Y.Count()
        if book and done.taken > 0 then
            line = line .. " " .. (book.pieces == 0 and HQ.Say("yardempty") or HQ.Say("yardleft", { n = Pieces(book.pieces) }))
        end
    end
    if done.plain then HQ.Toons.Note() end
    if done.taken > 0 and not done.asked then line = line .. " " .. HQ.Say("backhint") end
    Say(line)
    Show(line, "Very good", Y.Hide)
    HQ.Circle.Refresh()
end

local function Progress()
    Show(HQ.Say("yardbusy", { n = Pieces(job.taken), all = #job.list }), "Stop", function() Finish("yardstopped") end)
end

local function Tick()
    if not job then return EVENT_MANAGER:UnregisterForUpdate(EV) end
    if Y.Here() ~= job.house then return Finish("yardstopped") end
    local now, w = GetFrameTimeMilliseconds(), job.waiting
    if w then
        if not Stands(w) then
            if w.note then w.note.got = true end
            if Carried(w.key) > w.before then
                job.waiting = nil
                if w.fetch and job.asked then HQ.Fetch.Got(job.house, w.fetch, w.name, 1) end
                job.taken = job.taken + 1
                Progress()
            elseif now - w.since > TIMEOUT_MS then      -- gone from the floor, but not as the kind he expected
                job.waiting = nil
                job.taken = job.taken + 1
                job.odd[w.key] = true
            end
        elseif now - w.since > TIMEOUT_MS then
            job.waiting = nil
            -- it has not moved, or not yet: the game can be slow and hand it over later. So the note stays, unconfirmed,
            -- and HQ.Back looks whether the piece still stands there before it believes it.
            job.refused = job.refused + 1
            if job.refused >= 3 then return Finish("yardrefused") end
        end
        return
    end
    if now < (job.nextAt or 0) or GetHousingEditorMode() ~= HOUSING_EDITOR_MODE_DISABLED then return end
    job.index = job.index + 1
    local p = job.list[job.index]
    if not p then return Finish("yarddone") end
    if job.odd[p.key] or not Stands(p) or IsLinked(p.id) then return end      -- moved or taken since he counted
    if GetNumBagFreeSlots(BAG_BACKPACK) <= SPARE then return Finish("yardfull") end
    p.before, p.since = Carried(p.key), now
    p.note = HQ.Back.Note(job.house, p.id, p.key)      -- where it stood, for "Put it back"
    job.waiting, job.nextAt = p, now + GAP_MS
    IntoPack()
    local result = HousingEditorRequestRemoveFurniture(p.id)
    if result ~= nil and result ~= HOUSING_REQUEST_RESULT_SUCCESS then p.since = now - TIMEOUT_MS end
end

function Y.Collect(take, asked, plain)       -- asked: only the pieces on your list, and they stay in your pack
    local house = Y.Here()
    if job or not house or IsHouseListed(house) then return end
    if HQ.job or HQ.sort or HQ.Circle.IsBusy() or HQ.Piles.IsBusy() or HQ.Back.IsBusy() then return Show(HQ.Say("yardlater"), "Very good", Y.Hide) end
    if GetNumBagFreeSlots(BAG_BACKPACK) <= SPARE then return Show(HQ.Say("sortnoroom"), "Very good", Y.Hide) end
    job = { house = house, list = take, asked = asked, plain = plain, index = 0, taken = 0, refused = 0, odd = {} }
    HQ.Piles.Learn()                 -- how big everything is, for when it is set out again
    Progress()
    HQ.Circle.Refresh()
    EVENT_MANAGER:RegisterForUpdate(EV, TICK_MS, Tick)
end

function Y.IsBusy() return job ~= nil or HQ.Piles.IsBusy() or HQ.Back.IsBusy() end
function Y.IsWaiting() return waiting == true end

-- ---------------------------------------------------------------- arriving

-- asked: you pressed the button, so he answers even when there is nothing to do
function Y.Report(asked, noList)
    if job or HQ.Piles.IsBusy() or HQ.Back.IsBusy() or not HQ.Setup.IsDone() then return end
    local book, take, wanted, names = Y.Count()
    if not book then return end
    local house = Y.Here()
    local line = HQ.Say("yard", { n = Pieces(book.pieces), house = Y.HouseName(house) })
    if IsHouseListed(house) then
        -- it may have become a home for visitors: hands off until you say otherwise
        line = line .. " " .. HQ.Say("yardlisted")
    elseif #wanted > 0 and not noList then
        line = HQ.Say("fetchask", { list = HQ.Fetch.Names(names) })
        Say(line)
        Show(line, "Bring them", function() Y.Collect(wanted, true) end, "Not now", function() Y.Hide(); Y.Report(true, true) end)
        if not SCENE_MANAGER:IsInUIMode() then SCENE_MANAGER:SetInUIMode(true) end
        return
    elseif not HQ.sv.stores then
        line = line .. " " .. HQ.Say("yardnostores")
    elseif #take == 0 then
        line = line .. " " .. HQ.Say("yardnothing")
    else
        local full, short = "", ""
        for _, w in ipairs({ { "stack", "yardmatch" }, { "open", "yardopen" }, { "swap", "yardswap" }, { "guild", "yardguild" } }) do
            local some = {}
            for _, p in ipairs(take) do if p.why == w[1] then some[#some + 1] = p end end
            if #some > 0 then
                local guild = HQ.Warehouse.GuildName()
                full = full .. " " .. HQ.Say(w[2], { n = Pieces(#some), list = Names(some, 15), guild = guild })
                short = short .. "\n\n" .. HQ.Say(w[2], { n = Pieces(#some), list = Names(some, 3), guild = guild })
            end
        end
        Say(line .. full)
        line = line .. short .. "\n\n" .. HQ.Say("yardask")
        Show(line, "Collect them", function() Y.Collect(take) end, "Not now", Y.Hide)
        if not SCENE_MANAGER:IsInUIMode() then SCENE_MANAGER:SetInUIMode(true) end
        return
    end
    Say(line)
    if asked then Show(line, "Very good", Y.Hide) end
end

-- the furniture comes in over a few seconds after the loading screen: wait until the number holds still
function Y.Arrived()
    Y.Hide()
    HQ.PickUp.Hide()
    if job then Finish("yardstopped") end
    EVENT_MANAGER:UnregisterForUpdate(EV .. "Wait")
    waiting = nil
    if not Y.Here() then return end
    waiting = true
    local last, same, tries = -1, 0, 0
    EVENT_MANAGER:RegisterForUpdate(EV .. "Wait", 1000, function()
        local n, id = 0, GetNextPlacedHousingFurnitureId(nil)
        while id do n = n + 1; id = GetNextPlacedHousingFurnitureId(id) end
        tries = tries + 1
        same = n == last and same + 1 or 0
        last = n
        if n > 0 and same >= 2 or tries >= 20 then
            EVENT_MANAGER:UnregisterForUpdate(EV .. "Wait")
            waiting = nil
            if n > 0 then Y.Report(false) end
        end
    end)
end

-- no longer a storehouse: stop, and forget what was written down about it
function Y.Forget(houseId)
    if HQ.sv.catalogue then HQ.sv.catalogue[houseId] = nil end
    HQ.Fetch.Forget(houseId)
    HQ.Piles.Forget(houseId)
    HQ.PickUp.Hide()
    HQ.Circle.Forget(houseId)
    if job and job.house == houseId then Finish("yardstopped") end
    if GetCurrentZoneHouseId() == houseId then
        EVENT_MANAGER:UnregisterForUpdate(EV .. "Wait")
        waiting = nil
        Y.Hide()
    end
end
