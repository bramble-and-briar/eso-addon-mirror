-- Houser's Quartermaster: Proceed. Brings split stacks of furnishings together across your chests.
-- Works the chests you said Yes to, your bank and the Furnishing Vault, and fetches home what sits
-- in your guild warehouse when you are there. Nothing is ever put into the guild bank. A store can only be worked while it is open, so he picks up here,
-- carries in your pack, and tells you which chest to open next. A stack is picked up only when all
-- of it fits on top of a stack at its home, so every trip frees a space and needs none there.

local HQ = HousersQuartermaster
local S = {}
HQ.Sort = S

local TICK = "HousersQuartermasterSort"
local GIVE_GAP_MS = 400     -- a breath between two pieces for the guild bank, so the server is never rushed
local TICK_MS, TIMEOUT_MS, GUILD_TIMEOUT_MS = 100, 3000, 8000
local LEFT_NAMED = 6       -- pieces he could not put away, named in his window
local SPARE = 1            -- pack spaces always left free for you

local function Say(line) d("|cC5A45A[Quartermaster]|r " .. line) end
local function Pieces(n) return HQ.Plural(n, "furnishing", "furnishings") end
local function Spaces(n) return HQ.Plural(n, "space", "spaces") end

local function Holds(bag, slot, key, count)
    return GetSlotStackSize(bag, slot) >= count and HQ.ItemKey(bag, slot) == key
end

-- ---------------------------------------------------------------- the plan (reads only)

-- everything at home he may work with. A chest answered No holds no furnishings of his, but
-- when he minds everything it is where the potions and scrolls live.
local function HomeBags()
    local bags = {}
    for _, bag in ipairs(HQ.HOUSE_BAGS) do
        local set = HQ.sv.chests[bag]
        if set and (set.furnishings or HQ.TracksAll() and not set.alone) then bags[#bags + 1] = bag end
    end
    bags[#bags + 1] = BAG_BANK
    if IsESOPlusSubscriber() then      -- without it these two only let things out
        bags[#bags + 1] = BAG_SUBSCRIBER_BANK
        bags[#bags + 1] = BAG_FURNITURE_VAULT
    end
    return bags
end

local function PackCount(key)
    local n = 0
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local stack = GetSlotStackSize(BAG_BACKPACK, slot)
        if stack > 0 and HQ.ItemKey(BAG_BACKPACK, slot) == key then n = n + stack end
    end
    return n
end

-- May he tidy what is in this slot? Returns "furnishing", "other" or nil.
-- Other things: only what stacks, never a kind you carry yourself, and not what belongs in the craft bag.
local function MayTidy(bag, slot, max)
    if HQ.WontStack(HQ.ItemKey(bag, slot)) then return nil end     -- tried, and the game refused: furnishings too
    local set, what = HQ.sv.chests[bag], HQ.KindOf(bag, slot)
    if what == "furnishing" then return (not set or set.furnishings) and what or nil end
    if not what or max <= 1 or bag == BAG_FURNITURE_VAULT then return nil end
    if HasCraftBagAccess() and CanItemBeVirtual(bag, slot) then return nil end
    if PackCount(HQ.ItemKey(bag, slot)) > 0 then return nil end
    return "other"
end

-- Returns the moves, and for each kind the home it has and how much more fits there.
function S.Plan(quiet)          -- quiet: a look only, nothing is written down
    local kinds, order = {}, {}
    for _, bag in ipairs(HomeBags()) do
        local set = HQ.sv.chests[bag]
        local place = HQ.Place(bag)
        HQ.EachSlot(bag, function(slot)
            local stack, max = GetSlotStackSize(bag, slot)
            local what = stack > 0 and MayTidy(bag, slot, max)
            if what then
                local key = HQ.ItemKey(bag, slot)
                local kind = kinds[key]
                if not kind then
                    kind = { key = key, parts = {}, inPlace = {}, link = what == "furnishing" and HQ.Yard.SlotKey(bag, slot) or nil }
                    kinds[key] = kind
                    order[#order + 1] = kind
                end
                if bag == BAG_FURNITURE_VAULT then
                    kind.vault = slot
                else
                    kind.inPlace[place] = (kind.inPlace[place] or 0) + stack
                    if not IsItemPlayerLocked(bag, slot) then
                        kind.parts[#kind.parts + 1] = {
                            bag = bag, place = place, slot = slot, count = stack, max = max, key = key,
                            name = zo_strformat("<<1>>", GetItemName(bag, slot)),
                            other = what == "other" or nil,
                            guest = what == "other" and set and set.furnishings and 1 or 0,   -- a potion among the chairs
                            home = what == "other" or not (set and set.boundOnly and not IsItemBound(bag, slot)),
                        }
                    end
                end
            end
        end)
    end
    local moves, homes = {}, {}
    local function Add(part, bag, slot)
        part.leaves = true
        moves[#moves + 1] = {
            key = part.key, name = part.name, count = part.count, other = part.other,
            from = part.bag, slot = part.slot, to = bag, toSlot = slot, state = "waiting",
        }
    end
    for _, kind in ipairs(order) do
        if kind.vault then
            -- the vault piles up one kind without a stack limit: whatever it already holds lives there
            for _, part in ipairs(kind.parts) do Add(part, BAG_FURNITURE_VAULT, kind.vault) end
            homes[kind.key] = { to = BAG_FURNITURE_VAULT, room = 100000 }
        else
            -- otherwise home is the store that already holds the most; its fullest part stack comes first
            table.sort(kind.parts, function(a, b)
                if a.home ~= b.home then return a.home end
                if a.guest ~= b.guest then return a.guest < b.guest end
                local x, y = kind.inPlace[a.place], kind.inPlace[b.place]
                if x ~= y then return x > y end
                if a.place ~= b.place then return a.place > b.place end      -- a chest before the bank
                if a.count ~= b.count then return a.count > b.count end
                if a.bag ~= b.bag then return a.bag < b.bag end
                return a.slot < b.slot
            end)
            for i, target in ipairs(kind.parts) do
                if target.home and not target.leaves and target.count < target.max then
                    local room = target.max - target.count
                    for j = #kind.parts, i + 1, -1 do
                        local part = kind.parts[j]
                        if not part.leaves and part.count <= room then
                            room = room - part.count
                            Add(part, target.bag, target.slot)
                        end
                    end
                    if room > 0 and room > (homes[kind.key] and homes[kind.key].room or 0) then
                        homes[kind.key] = { to = target.bag, room = room }
                    end
                end
            end
        end
    end
    S.AddPack(moves, homes, kinds)
    if not quiet and S.CanRead() then         -- away from home the chests can't be read: his notes stay as they were
        HQ.Yard.NoteStores(homes, kinds, S.open, S.swaps)
        S.NoteSpill()
    end
    return moves, homes
end

function S.CanRead()
    for _, bag in ipairs(HQ.HOUSE_BAGS) do if GetBagSize(bag) > 0 then return true end end
    return false
end

-- What found no room at home, written down per character for the next visit to the guild warehouse.
function S.NoteSpill()
    HQ.sv.spill = HQ.sv.spill or {}
    HQ.sv.spill[GetCurrentCharacterId()] = next(S.spillKeys) and { guild = HQ.sv.warehouse.guild, keys = S.spillKeys } or nil
end

-- at the guild warehouse: the pieces he noted that you still carry, as many as there is space for
local function Deposits()
    local note = HQ.sv.spill and HQ.sv.spill[GetCurrentCharacterId()]
    local moves, pieces, over = {}, 0, 0
    if not note or note.guild ~= HQ.sv.warehouse.guild then return moves, pieces, over end
    local room = GetNumBagFreeSlots(BAG_GUILDBANK)
    for _, item in ipairs(S.PackList()) do
        local key = HQ.ItemKey(BAG_BACKPACK, item.slot)
        if note.keys[key] and not item.bound then
            if #moves < room then
                moves[#moves + 1] = { key = key, name = item.name, count = item.count, pack = true,
                    from = BAG_BACKPACK, slot = item.slot, to = BAG_GUILDBANK, state = "carried" }
                pieces = pieces + item.count
            else
                over = over + item.count
            end
        end
    end
    return moves, pieces, over
end

-- what has no room at home, in words and once only; nil if everything has
function S.NoRoom()
    local parts, total = {}, S.spill + S.over + S.homeless
    if total > 0 then
        local line = HQ.Say("noroom", { n = Pieces(total) })
        local guild = HQ.Warehouse.GuildName()
        if S.spill > 0 then line = line .. " " .. HQ.Say("roomguild", { n = S.spill == total and "them all" or Pieces(S.spill), guild = guild })
        elseif S.over > 0 then line = line .. " " .. HQ.Say("guildisfull", { guild = guild }) end
        -- the storehouse you stand in, else the one you used last
        local here, house, last = HQ.Yard.Here(), nil, nil
        if here and IsHouseListed(here) then here = nil end
        for id in pairs(HQ.sv.storehouses) do
            if not HQ.sv.locked[id] and not IsHouseListed(id) then
                local book = HQ.sv.catalogue and HQ.sv.catalogue[id]
                local time = book and book.time or 0
                if not house or time > last or time == last and id < house then house, last = id, time end
            end
        end
        if total > S.spill and here then
            line = line .. "\n\n" .. HQ.Say(S.spill > 0 and "resthere" or "allhere")
        elseif total > S.spill and house then
            line = line .. "\n\n" .. HQ.Say(S.spill > 0 and "restyard" or "allyard", { house = HQ.Yard.HouseName(house) })
        end
        parts[1] = line
    end
    local kept = HQ.Fetch.Kept()
    if kept > 0 then parts[#parts + 1] = HQ.Say("fetchkeep", { n = Pieces(kept) }) end
    return #parts > 0 and table.concat(parts, "\n\n") or nil
end
local function NoRoom() return S.NoRoom() end

-- Furnishings you carry yourself: beside their own kind if there is any, otherwise into the
-- chest with the most room. Never food, potions or anything else of yours.
function S.PackList() return HQ.ListPack(false) end
-- A stack takes one space in a chest however many are in it, but on the floor of a storehouse every piece takes its own.
-- So a kind you have only one of may step out for a kind you have several of. Chests and bank only: the vault is left as it is.
local function Singles()
    local total, list, inBag = {}, {}, {}
    for _, bag in ipairs(HomeBags()) do
        HQ.EachSlot(bag, function(slot)
            local stack = GetSlotStackSize(bag, slot)
            if stack > 0 then local key = HQ.ItemKey(bag, slot); total[key] = (total[key] or 0) + stack end
        end)
    end
    for _, bag in ipairs(HomeBags()) do
        local set = HQ.sv.chests[bag]
        if bag ~= BAG_FURNITURE_VAULT and (not set or set.furnishings) then
            HQ.EachSlot(bag, function(slot)
                if GetSlotStackSize(bag, slot) == 1 and IsItemPlaceableFurniture(bag, slot) and not IsItemPlayerLocked(bag, slot) then
                    local key = HQ.ItemKey(bag, slot)
                    if total[key] == 1 and PackCount(key) == 0 then
                        list[#list + 1] = { bag = bag, slot = slot, key = key, name = zo_strformat("<<1>>", GetItemName(bag, slot)),
                            boundOnly = set and set.boundOnly or false }
                        inBag[bag] = (inBag[bag] or 0) + 1
                    end
                end
            end)
        end
    end
    table.sort(list, function(a, b)       -- the store with the most of them first: fewer to open
        if inBag[a.bag] ~= inBag[b.bag] then return inBag[a.bag] > inBag[b.bag] end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
    return list
end

S.BANK_KEEP = 10            -- bank spaces he never fills with new kinds of furnishings
function S.AddPack(moves, homes, kinds)
    -- homeless: bound, or no guild warehouse. spill: the warehouse has a space for it. over: it has not.
    S.homeless, S.spill, S.over, S.spillKeys = 0, 0, 0, {}
    local notes = HQ.Warehouse.Notes()
    local guildFree = notes and notes.free or math.huge          -- not counted yet: he finds out when he is there
    local free, now = {}, {}       -- spaces left, and where a kind new to the stores will go
    local function Free(bag)
        if not free[bag] then free[bag] = HQ.FreeIn(bag) end
        return free[bag]
    end
    local function VaultTakes()
        return IsESOPlusSubscriber() and IsCollectibleUnlocked(GetCollectibleForBag(BAG_FURNITURE_VAULT))
    end
    local singles = Singles()
    local floor = HQ.Yard.Here()           -- only where the single pieces can be set down afterwards
    if floor and IsHouseListed(floor) then floor = nil end
    -- what you have several of comes first; then bound pieces, because only your home can take them; then the biggest piles
    local mine = {}
    for i, item in ipairs(S.leavePack and {} or S.PackList()) do mine[i] = item; item.at = i end
    table.sort(mine, function(a, b)
        if (a.count > 1) ~= (b.count > 1) then return a.count > 1 end
        if (a.bound == true) ~= (b.bound == true) then return a.bound == true end
        if a.count ~= b.count then return a.count > b.count end
        return a.at < b.at
    end)
    for _, item in ipairs(mine) do
        local key = HQ.ItemKey(BAG_BACKPACK, item.slot)
        local _, max = GetSlotStackSize(BAG_BACKPACK, item.slot)
        local home, to, after = homes[key] or now[key], nil, nil
        if home and item.count <= home.room then
            to, after = home.to, home.after
            home.room = home.room - item.count
        else
            local best = 0
            for _, bag in ipairs(HQ.HOUSE_BAGS) do
                local set = HQ.sv.chests[bag]
                if set and set.furnishings and (item.bound or not set.boundOnly) and Free(bag) > 0 then
                    -- a chest that already holds this kind wins, then the emptiest
                    local score = Free(bag) + (kinds[key] and kinds[key].inPlace[bag] and 1000 or 0)
                    if score > best then best, to = score, bag end
                end
            end
            if to then
                free[to] = free[to] - 1
                now[key] = { to = to, room = max - item.count }
            elseif VaultTakes() and HQ.VaultTakes(item.slot) and (GetBagSize(BAG_FURNITURE_VAULT) == 0 or Free(BAG_FURNITURE_VAULT) > 0) then      -- size 0: it can't be read just now
                -- the chests are full: a new kind for the vault
                to = BAG_FURNITURE_VAULT
                free[to] = (free[to] or 1) - 1
                now[key] = { to = to, room = 100000 }
            elseif Free(BAG_BANK) + (IsESOPlusSubscriber() and Free(BAG_SUBSCRIBER_BANK) or 0) <= S.BANK_KEEP then
                to = nil                       -- the last spaces in the bank stay free for everything else you own
            elseif Free(BAG_BANK) > 0 then
                to = BAG_BANK
                free[to] = free[to] - 1
                now[key] = { to = to, room = max - item.count }
            elseif IsESOPlusSubscriber() and Free(BAG_SUBSCRIBER_BANK) > 0 then      -- the bank's second half
                to = BAG_SUBSCRIBER_BANK
                free[to] = free[to] - 1
                now[key] = { to = to, room = max - item.count }
            end
        end
        if not to and floor and item.count > 1 then
            for i, one in ipairs(singles) do
                if item.bound or not one.boundOnly then
                    table.remove(singles, i)
                    to = one.bag
                    after = { key = one.key, name = one.name, count = 1, out = true,
                        from = one.bag, slot = one.slot, to = BAG_BACKPACK, state = "waiting" }
                    moves[#moves + 1] = after
                    now[key] = { to = to, room = max - item.count, after = after }
                    break
                end
            end
        end
        if not to then
            -- home first; only what fits nowhere at home may go to your own guild warehouse, and never a bound piece
            if HQ.Warehouse.GuildName() and not item.bound then
                S.spillKeys[key] = true
                if guildFree > 0 then
                    guildFree = guildFree - 1
                    S.spill = S.spill + item.count
                else
                    S.over = S.over + item.count
                end
            else
                S.homeless = S.homeless + item.count
            end
        end
        if to then
            moves[#moves + 1] = {
                key = key, name = item.name, count = item.count, pack = true,
                from = BAG_BACKPACK, slot = item.slot, to = to, state = "carried", after = after,
            }
        end
    end
    S.swaps = #singles
    -- spaces still open for a new kind of furnishing afterwards; the bank is left out on purpose
    S.open = VaultTakes() and GetBagSize(BAG_FURNITURE_VAULT) > 0 and Free(BAG_FURNITURE_VAULT) or 0
    for _, bag in ipairs(HQ.HOUSE_BAGS) do
        local set = HQ.sv.chests[bag]
        if set and set.furnishings and not set.boundOnly and GetBagSize(bag) > 0 then S.open = S.open + Free(bag) end
    end
end

-- "Leave my pack": the same offer without what you carry, until stock is taken again
function S.LeavePack()
    S.leavePack = true
    S.Offer()
    HQ.Refresh()
end

-- What in the guild warehouse has a home to go to. Kept for the next visit there, because the
-- chests at home can't be counted on to be readable from town. Returns his line, or nil.
function S.PlanErrand(homes)
    HQ.sv.errand, S.errandSpaces = nil, 0
    local notes, guild = HQ.Warehouse.Notes(), HQ.Warehouse.GuildName()
    if not notes then return nil end
    local keys, spaces = {}, 0
    for _, k in ipairs(notes.list) do
        local home = homes[k.key]
        if home and (k.what or "furnishing") == "furnishing" then
            keys[k.key] = home
            if k.count <= home.room then spaces = spaces + k.slots end
        end
    end
    if spaces == 0 then return nil end
    S.errandSpaces = spaces
    HQ.sv.errand = { guild = HQ.sv.warehouse.guild, keys = keys }
    return HQ.Say("errand", { guild = guild, free = Spaces(spaces) })
end

-- what waits outside this house: the guild bank first, then a storehouse, then your other characters
local function Elsewhere(homes)
    local parts = {}
    parts[#parts + 1] = S.PlanErrand(homes)
    parts[#parts + 1] = HQ.Yard.Trip()
    parts[#parts + 1] = HQ.Toons.Word()
    return #parts > 0 and table.concat(parts, "\n\n") or nil
end

function S.Unasked()   -- chests of yours he has not been told about yet
    local names = {}
    for _, bag in ipairs(HQ.HOUSE_BAGS) do
        if GetBagSize(bag) > 0 and not HQ.sv.chests[bag] and IsCollectibleUnlocked(GetCollectibleForBag(bag)) then
            names[#names + 1] = '"' .. HQ.ChestName(bag) .. '"'      -- some chests have a comma in their name
        end
    end
    return names
end

-- "Leave those alone": the same as answering No at each of them. Change answer still works later.
function S.LeaveUnasked()
    for _, bag in ipairs(HQ.HOUSE_BAGS) do
        if GetBagSize(bag) > 0 and not HQ.sv.chests[bag] and IsCollectibleUnlocked(GetCollectibleForBag(bag)) then
            HQ.sv.chests[bag] = { furnishings = false, alone = true, boundOnly = false, name = HQ.ChestName(bag) }
        end
    end
    S.strangers = nil
    HQ.line = HQ.Say("leftalone")
    HQ.Refresh()
end

-- Once stock is taken his offer follows you from chest to chest, until Proceed or Not now.
function S.Renew()
    if IsGuildBankOpen() then return end      -- the guild bank has an offer of its own: see AtGuild
    if S.standing and not HQ.sort then S.Offer() else S.offered = nil end
end

function S.Decline() S.offered, S.standing, S.guildMoves, S.strangers = nil, nil, nil, nil end

-- a few by name; a long row of them would bury everything else he says (Take stock lists them in chat)
function S.Strangers(names)
    if #names > 2 then return HQ.Say("unaskedmany", { n = #names }) end
    return HQ.Say("unasked", { list = table.concat(names, ", ") })
end

-- After Take stock: is there something he could do right now? Returns his line, or nil.
function S.Offer()
    S.offered, S.standing = nil, true
    local moves, homes = S.Plan()
    S.homeSpaces, S.otherMoves, S.packPieces = 0, 0, 0
    local such, told, step = {}, {}, {}
    for _, m in ipairs(moves) do
        if m.out then step[#step + 1] = m.name
        elseif m.pack then S.packPieces = S.packPieces + m.count else S.homeSpaces = S.homeSpaces + 1 end
        if m.other then
            S.otherMoves = S.otherMoves + 1
            if not told[m.key] and #such < 3 then told[m.key] = true; such[#such + 1] = m.name end
        end
    end
    local names = S.Unasked()
    local unasked = #names > 0 and S.Strangers(names) or nil
    S.strangers = #moves == 0 and #names > 0 or nil
    if #moves == 0 then
        local errand = Elsewhere(homes)
        local parts = {}
        parts[#parts + 1] = NoRoom()
        parts[#parts + 1] = errand
        parts[#parts + 1] = unasked
        return #parts > 0 and table.concat(parts, "\n\n") or nil
    end
    local seen, stops = {}, {}
    for _, m in ipairs(moves) do
        for _, bag in ipairs({ HQ.Place(m.from), HQ.Place(m.to) }) do
            if bag ~= BAG_BACKPACK and not seen[bag] then seen[bag] = true; stops[#stops + 1] = HQ.PlaceName(bag) end
        end
    end
    S.PlanErrand(homes)
    local visits = table.concat(stops, ", ")
    if S.homeSpaces > 0 then
        S.offered = HQ.Say("offer", { free = Spaces(S.homeSpaces), list = visits })
            .. (S.packPieces > 0 and "\n\n" .. HQ.Say("offerpacktoo", { n = Pieces(S.packPieces) }) or "")
    else
        S.offered = HQ.Say("offerpack", { n = Pieces(S.packPieces), list = visits })
    end
    if #step > 0 then
        local names = table.concat(step, ", ", 1, math.min(3, #step)) .. (#step > 3 and " and " .. (#step - 3) .. " more" or "")
        S.offered = S.offered .. "\n\n" .. HQ.Say("offerswap", { n = HQ.Plural(#step, "single piece", "single pieces"), list = names })
    end
    S.offered = S.offered .. (S.otherMoves > 0 and "\n\n" .. HQ.Say("offerothers", { free = Spaces(S.otherMoves), list = table.concat(such, ", ") }) or "")
        .. (NoRoom() and "\n\n" .. NoRoom() or "")
        .. (unasked and "\n\n" .. unasked or "")
    return S.offered
end

-- The guild bank may number its slots afresh each time it opens: find the same stacks again.
local function FindAgain()
    local taken = {}
    for _, m in ipairs(HQ.sort.moves) do
        if m.state == "waiting" and m.from == BAG_GUILDBANK then
            local found
            HQ.EachSlot(BAG_GUILDBANK, function(slot)
                if not found and not taken[slot] and GetSlotStackSize(BAG_GUILDBANK, slot) == m.count
                    and HQ.ItemKey(BAG_GUILDBANK, slot) == m.key then found = slot end
            end)
            if found then taken[found] = true; m.slot = found end
        end
    end
end

-- what he says at the guild warehouse when there is nothing to fetch
function S.GuildWord()
    -- furnishings in your pack he has not looked at with you at home yet: he can't tell whether they fit there
    local note, n = HQ.sv.spill and HQ.sv.spill[GetCurrentCharacterId()], 0
    if HQ.sv.stores and not note then
        for _, item in ipairs(S.PackList()) do if not item.bound then n = n + item.count end end
        if n > 0 then return HQ.Say("guildcarry", { n = Pieces(n) }) end
    end
    return HQ.Say(HQ.sv.stores and "guildnothing" or "guildfirst", { guild = HQ.Warehouse.GuildName() or "the warehouse" })
end

-- the guild warehouse was opened: carry on with a job, or offer to fetch what belongs at home
function S.AtGuild()
    if HQ.Here() ~= BAG_GUILDBANK then       -- another guild's bank: his offer was not for this one
        if S.guildMoves then S.offered, S.guildMoves = nil, nil end
        return HQ.RefreshFragments()
    end
    HQ.guildSeen = true                      -- now he can see what is inside: before this he keeps out of sight
    if GetNextGuildBankSlotId(nil) == nil then return HQ.RefreshFragments() end      -- an empty bank
    HQ.line = nil
    if HQ.sort then
        if not HQ.sort.waiting then FindAgain() end
    else
        S.offered, S.guildMoves = nil, nil
        local gives, pieces, over = Deposits()
        local fetch, asked = HQ.Fetch.FromGuild()
        local taken = {}
        for _, m in ipairs(fetch) do taken[m.slot] = true end
        -- what the stores at home had room for when stock was last taken; the errand is the older way
        local errand, stores = HQ.sv.errand, HQ.sv.stores
        if errand and errand.guild ~= HQ.sv.warehouse.guild then errand = nil end
        if errand or stores and stores.keys then
            local moves, used = {}, {}
            HQ.EachSlot(BAG_GUILDBANK, function(slot)
                local stack = GetSlotStackSize(BAG_GUILDBANK, slot)
                if stack == 0 or taken[slot] or not IsItemPlaceableFurniture(BAG_GUILDBANK, slot) then return end
                local key = HQ.ItemKey(BAG_GUILDBANK, slot)
                local home = errand and errand.keys[key]
                if not home and stores and stores.keys then home = stores.keys[key] end
                if home and (used[key] or 0) + stack <= home.room then
                    used[key] = (used[key] or 0) + stack
                    moves[#moves + 1] = {
                        key = key, name = zo_strformat("<<1>>", GetItemName(BAG_GUILDBANK, slot)), count = stack,
                        from = BAG_GUILDBANK, slot = slot, to = home.to, state = "waiting",
                    }
                end
            end)
            if #moves > 0 then
                S.guildMoves = moves
                S.offered = HQ.Say("guildoffer", { n = HQ.Plural(#moves, "stack", "stacks") })
                local room = math.max(0, GetNumBagFreeSlots(BAG_BACKPACK) + #gives - #fetch - SPARE)
                if room < #moves then S.offered = S.offered .. " " .. HQ.Say("guildroom", { n = room }) end
            end
        end
        if #fetch > 0 then           -- what you asked for comes before what he would like to tidy
            local line = HQ.Say("fetchask", { list = HQ.Fetch.Names(asked) })
            local room = math.max(0, GetNumBagFreeSlots(BAG_BACKPACK) + #gives - SPARE)
            if room < #fetch then line = line .. " " .. HQ.Say("guildroom", { n = room }) end
            S.offered = line .. (S.offered and "\n\n" .. S.offered or "")
            for _, m in ipairs(S.guildMoves or {}) do fetch[#fetch + 1] = m end
            S.guildMoves = fetch
        end
        if #gives > 0 then
            local line = HQ.Say("guildgive", { n = Pieces(pieces), guild = HQ.Warehouse.GuildName() })
            if over > 0 then line = line .. " " .. HQ.Say("guildfull", { n = Pieces(over) }) end
            S.offered = line .. (S.offered and "\n\n" .. S.offered or "")
            for _, m in ipairs(S.guildMoves or {}) do gives[#gives + 1] = m end
            S.guildMoves = gives
        elseif over > 0 and not S.offered then
            HQ.line = HQ.Say("guildfull", { n = Pieces(over) })
        end
        if S.guildNo then S.offered, S.guildMoves = nil, nil end      -- you said Not now: he waits for your next visit
        if S.offered and S.guildTold ~= S.offered then S.guildTold = S.offered; Say(S.offered) end
    end
    HQ.RefreshFragments()
    HQ.Refresh()
    S.Resume()
end

-- ---------------------------------------------------------------- the work

local function Count(state, field, bag)
    local n = 0
    for _, m in ipairs(HQ.sort.moves) do
        if m.state == state and (not bag or HQ.Place(m[field]) == bag) then n = n + 1 end
    end
    return n
end

local function PackSlot(m)
    local fallback
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if GetSlotStackSize(BAG_BACKPACK, slot) >= m.count and HQ.ItemKey(BAG_BACKPACK, slot) == m.key
            and not IsItemPlayerLocked(BAG_BACKPACK, slot) then
            if GetSlotStackSize(BAG_BACKPACK, slot) == m.count then return slot end
            fallback = fallback or slot
        end
    end
    return fallback
end

-- did you come by some of the same yourself since the plan was made?
local function YoursToo(m)
    local his = 0
    for _, other in ipairs(HQ.sort.moves) do
        if other.state == "carried" and other.key == m.key then his = his + other.count end
    end
    return PackCount(m.key) > his
end

-- where to put it down: returns bag, slot
local function HomeSlot(m)
    if m.to == BAG_FURNITURE_VAULT then
        local found
        if not m.emptyOnly then
            HQ.EachSlot(BAG_FURNITURE_VAULT, function(slot)
                if not found and HQ.ItemKey(BAG_FURNITURE_VAULT, slot) == m.key then found = slot end
            end)
        end
        return found and BAG_FURNITURE_VAULT, found
    end
    if not m.emptyOnly then
        local best
        for slot = 0, GetBagSize(m.to) - 1 do
            local stack, max = GetSlotStackSize(m.to, slot)
            if stack > 0 and stack + m.count <= max and HQ.ItemKey(m.to, slot) == m.key then
                if slot == m.toSlot then return m.to, slot end
                best = best or slot
            end
        end
        if best then return m.to, best end
    end
    local empty = FindFirstEmptySlotInBag(m.to)
    return empty and m.to, empty
end

local function End(line)
    EVENT_MANAGER:UnregisterForUpdate(TICK)
    local left = {}
    for _, m in ipairs(HQ.sort.moves) do
        if m.state == "carried" or m.state == "left" then left[#left + 1] = m.count .. " " .. m.name end
    end
    local out = {}
    for _, m in ipairs(HQ.sort.moves) do if m.state == "out" then out[#out + 1] = m.name end end
    if #out > 0 then
        Say("Taken out to make room, and in your pack now: " .. table.concat(out, ", ") .. ".")
        line = line .. " " .. HQ.Say("swapped", { n = HQ.Plural(#out, "single piece", "single pieces") })
    end
    -- a few by name; the whole list goes to the chat window, or it would fill the screen
    if #left > LEFT_NAMED then
        Say("Still in your pack: " .. table.concat(left, ", ") .. ".")
        left = { table.concat(left, ", ", 1, LEFT_NAMED) .. " and " .. HQ.Plural(#left - LEFT_NAMED, "more stack", "more stacks") }
    end
    HQ.sort = nil
    HQ.Shop.Note()
    if #left > 0 then line = line .. " " .. HQ.Say("stillcarrying", { list = table.concat(left, ", ") }) end
    HQ.line = line
    Say(line)
    HQ.Refresh()
end

local function Brought(job)
    local parts = {}
    if job.pieces > 0 then parts[1] = Pieces(job.pieces) end
    if job.others > 0 then parts[#parts + 1] = HQ.Plural(job.others, "other item", "other items") end
    return table.concat(parts, " and ")
end

local function Tally(m)
    local what = m.other and "others" or "pieces"
    HQ.sort[what] = HQ.sort[what] + m.count
end

-- which chest he needs open: first the one he is carrying the most for
local function NextChest()
    local best, most
    for _, step in ipairs({ { "carried", "to" }, { "waiting", "from" } }) do
        local function Look(bag)
            local n = Count(step[1], step[2], bag)
            if n > (most or 0) then best, most = bag, n end
        end
        for _, bag in ipairs(HQ.HOUSE_BAGS) do Look(bag) end
        Look(BAG_FURNITURE_VAULT)
        Look(BAG_BANK)
        if not best then Look(BAG_GUILDBANK) end      -- leaving the build always comes last
        if best then return best end
    end
end

local Pause
function Pause()
    EVENT_MANAGER:UnregisterForUpdate(TICK)
    local job = HQ.sort
    if HQ.Here() == BAG_GUILDBANK then HQ.Warehouse.TakeNotes(true) end    -- he took things: fresh notes
    local carried, waiting = Count("carried"), Count("waiting")
    if carried == 0 and waiting == 0 then
        local errand
        if HQ.Here() ~= BAG_GUILDBANK then
            local _, homes = S.Plan()
            errand = Elsewhere(homes)
        end
        local line
        if job.freed > 0 then
            line = (job.packed > 0 and HQ.Say("packtoo", { n = Pieces(job.packed) }) .. " " or "")
                .. HQ.Say("sorted", { free = Spaces(job.freed), n = Brought(job) })
        else
            line = job.packed > 0 and HQ.Say("packdone", { n = Pieces(job.packed) }) or nil
        end
        if job.fetched then line = (line and line .. " " or "") .. HQ.Say("fetched", { n = Pieces(job.fetched) }) end
        local wont, no = {}, {}
        for _, m in ipairs(job.moves) do
            if m.state == "wont" then wont[#wont + 1] = m.name elseif m.state == "refused" then no[#no + 1] = m.name end
        end
        if #wont > 0 then line = (line and line .. " " or "") .. HQ.Say("wontstack", { list = table.concat(wont, ", ") }) end
        if #no > 0 then line = (line and line .. " " or "") .. HQ.Say("wontmove", { list = table.concat(no, ", ") }) end
        -- only when all went well and nothing is left to do
        if line and #wont + #no == 0 and not errand and not job.gaveUp and Count("left") == 0 then
            local game = HQ.GameWord()
            if game then line = line .. "\n\n" .. game end
        end
        line = line or HQ.Say(job.gaveUp and "sortrefused" or Count("left") > 0 and "sortpart" or "sortnothing")
        return End(line .. (errand and "\n\n" .. errand or ""))
    end
    local nextBag = NextChest()
    if nextBag == BAG_GUILDBANK and HQ.Here() ~= BAG_GUILDBANK then
        -- everything he carried is put away: never send you out of a build for the rest.
        -- It becomes an errand again, for the next time you are in town.
        for _, m in ipairs(job.moves) do
            if m.state == "waiting" then m.state = "gone"
            elseif m.state == "carried" then m.state = "left" end       -- he went away before it was all handed in
        end
        return Pause()
    end
    if nextBag == HQ.Here() then   -- work here, but no space in the pack to do it with
        return End(HQ.Say("sortnoroom"))
    end
    -- one sentence per store, however often he comes back to it
    if job.saidBag ~= nextBag or job.saidStopping ~= job.stopping then
        job.saidBag, job.saidStopping = nextBag, job.stopping
        local line = HQ.Say(job.stopping and "sortstopping" or "nextchest", { chest = HQ.PlaceName(nextBag) })
        if nextBag == BAG_BANK and HQ.Circle.BankerWaits() then line = line .. " " .. HQ.Say("bankercall") end
        -- his first words stay above the first store, or they would be gone before you could read them
        if job.opening and not job.stopping then line = job.opening .. "\n\n" .. line end
        job.opening = nil
        job.said = line
        Say((line:gsub("\n\n", " ")))
    end
    job.nextBag = nextBag
    HQ.line = job.said
    HQ.Refresh()
end

local function VaultCount(key)
    local n = 0
    HQ.EachSlot(BAG_FURNITURE_VAULT, function(slot)
        if HQ.ItemKey(BAG_FURNITURE_VAULT, slot) == key then n = n + GetSlotStackSize(BAG_FURNITURE_VAULT, slot) end
    end)
    return n
end

-- how many slots of this chest one kind takes up
local function Stacks(bag, key)
    local n = 0
    HQ.EachSlot(bag, function(slot)
        if GetSlotStackSize(bag, slot) > 0 and HQ.ItemKey(bag, slot) == key then n = n + 1 end
    end)
    return n
end

-- did the game do what was asked?
local function Settle(w)
    local m = w.move
    if w.kind == "give" then
        if PackCount(m.key) > w.packBefore - m.count then return false end
        m.state = "done"
        HQ.sort.packed = HQ.sort.packed + m.count
        local note = HQ.sv.spill and HQ.sv.spill[GetCurrentCharacterId()]
        if note then note.keys[m.key] = nil end          -- once you take it out again, it is for a build
        return true
    elseif w.kind == "vault" then
        if GetSlotStackSize(BAG_BACKPACK, w.fromSlot) >= w.before or VaultCount(m.key) <= w.destBefore then return false end
        m.state = "done"
        if m.pack then HQ.sort.packed = HQ.sort.packed + m.count else Tally(m) end
        return true
    elseif w.kind == "stack" then
        if Stacks(m.from, m.key) >= w.stacks then return false end
        m.state = "done"
        Tally(m)
        HQ.sort.freed = HQ.sort.freed + 1
        return true
    elseif w.kind == "pick" then
        if m.from == BAG_GUILDBANK then       -- the game chooses the pack slot itself
            if PackCount(m.key) >= w.packBefore + m.count then
                m.state = m.fetch and "done" or "carried"
                if m.fetch then
                    HQ.sort.fetched = (HQ.sort.fetched or 0) + m.count
                    HQ.Fetch.Got(HQ.Fetch.GUILD, m.fetch, m.name, m.count)
                end
                return true
            end
        elseif Holds(BAG_BACKPACK, w.toSlot, m.key, m.count) then
            if m.out and GetSlotStackSize(m.from, m.slot) > 0 then return false end      -- its space is needed next
            m.state = m.out and "out" or "carried"
            return true
        end
    elseif w.kind == "put" then
        if GetSlotStackSize(BAG_BACKPACK, w.fromSlot) < w.before and GetSlotStackSize(w.toBag, w.toSlot) > w.destBefore then
            m.state = "done"
            if m.emptyOnly then m.state = "wont"; HQ.NeverStack(m.key) end      -- it would not join its kind, but took a space of its own
            if m.pack then
                HQ.sort.packed = HQ.sort.packed + m.count
            else
                Tally(m)
                if w.destBefore > 0 then HQ.sort.freed = HQ.sort.freed + 1 end
            end
            return true
        end
    elseif GetSlotStackSize(m.to, w.toSlot) >= w.destBefore + m.count and GetSlotStackSize(m.from, m.slot) == 0 then
        m.state = "done"
        Tally(m)
        HQ.sort.freed = HQ.sort.freed + 1
        return true
    end
end

local function Start(kind, m, fromBag, fromSlot, toBag, toSlot)
    HQ.sort.waiting = {
        kind = kind, move = m, fromSlot = fromSlot, toBag = toBag, toSlot = toSlot, packBefore = PackCount(m.key), since = GetFrameTimeMilliseconds(),
        before = GetSlotStackSize(fromBag, fromSlot), destBefore = GetSlotStackSize(toBag, toSlot),
    }
    HQ.Move(fromBag, fromSlot, toBag, toSlot, m.count, m)
end

-- one step for the open chest; false when there is nothing left to do at it
local function Step(bag)
    for _, m in ipairs(HQ.sort.moves) do                         -- 1. put down what belongs here
        if m.state == "carried" and HQ.Place(m.to) == bag and not (m.after and m.after.state == "waiting") then
            local from = PackSlot(m)
            if m.to == BAG_GUILDBANK then
                if from and GetSlotStackSize(BAG_BACKPACK, from) == m.count and GetNumBagFreeSlots(BAG_GUILDBANK) > 0 then
                    HQ.sort.waiting = { kind = "give", move = m, packBefore = PackCount(m.key), since = GetFrameTimeMilliseconds() }
                    HQ.GiveToGuild(from)
                    return true
                end
                m.state = from and "left" or "gone"
            else
            local toBag, to = HomeSlot(m)
            if from and to then Start("put", m, BAG_BACKPACK, from, toBag, to) return true end
            if from and m.to == BAG_FURNITURE_VAULT and GetSlotStackSize(BAG_BACKPACK, from) == m.count and HQ.VaultTakes(from) then
                HQ.sort.waiting = { kind = "vault", move = m, fromSlot = from, before = m.count, destBefore = VaultCount(m.key), since = GetFrameTimeMilliseconds() }
                HQ.PutInVault(from)
                return true
            end
            m.state = from and "left" or "gone"
            end
        end
    end
    for _, m in ipairs(HQ.sort.moves) do
        if m.state == "waiting" and HQ.Place(m.from) == bag then
            if not Holds(m.from, m.slot, m.key, m.count) or GetSlotStackSize(m.from, m.slot) ~= m.count
                or IsItemPlayerLocked(m.from, m.slot) or m.other and YoursToo(m) then
                m.state = "gone"                                 -- moved by hand since the plan was made
            elseif HQ.Place(m.to) == bag then                              -- 2. two part stacks in this same chest
                local _, max = GetSlotStackSize(m.to, m.toSlot)
                if Holds(m.to, m.toSlot, m.key, 1) and GetSlotStackSize(m.to, m.toSlot) + m.count <= max then
                    Start("merge", m, m.from, m.slot, m.to, m.toSlot)
                    return true
                end
                m.state = "gone"
            elseif GetNumBagFreeSlots(BAG_BACKPACK) > SPARE then -- 3. pick up what lives elsewhere
                Start("pick", m, m.from, m.slot, BAG_BACKPACK, FindFirstEmptySlotInBag(BAG_BACKPACK))
                return true
            end
        end
    end
    for _, m in ipairs(HQ.sort.moves) do                         -- 4. what would not join by hand: the chest's own "Stack All".
        if m.state == "stubborn" and HQ.Place(m.from) == bag then     -- last, because it moves things to other slots
            HQ.sort.waiting = { kind = "stack", move = m, stacks = Stacks(m.from, m.key), since = GetFrameTimeMilliseconds() }
            StackBag(m.from)
            return true
        end
    end
    return false
end

local function Tick()
    local job = HQ.sort
    if not job then return EVENT_MANAGER:UnregisterForUpdate(TICK) end
    local w, bag = job.waiting, HQ.Here()
    if w then
        if Settle(w) then
            job.waiting = nil
            job.refused = 0
            if w.kind == "give" then job.nextAt = GetFrameTimeMilliseconds() + GIVE_GAP_MS end
            HQ.Refresh()
        elseif GetFrameTimeMilliseconds() - w.since > ((w.kind == "give" or w.move.from == BAG_GUILDBANK and w.kind == "pick") and GUILD_TIMEOUT_MS or TIMEOUT_MS) then
            job.waiting = nil
            local m = w.move
            if bag ~= job.bag then
                -- the chest was closed under him: the move stays as it was, to be tried again
            elseif w.kind == "put" and w.destBefore > 0 then
                m.emptyOnly = true                               -- would not merge: use an empty space, or the vault's own deposit
            elseif w.kind == "merge" then
                m.state = "stubborn"
            elseif w.kind == "stack" then
                -- even that didn't help: never offer it again, and say so at the end
                m.state = "wont"
                HQ.NeverStack(m.key)
            else
                m.state = (w.kind == "put" or w.kind == "vault" or w.kind == "give") and "left" or "refused"
                if w.kind == "vault" and m.emptyOnly then HQ.NeverStack(m.key)
                elseif w.kind == "pick" and m.from ~= BAG_GUILDBANK then HQ.Balked(m.key) end
                job.refused = job.refused + 1
                -- three in a row at one store: he gives up on that store only, and goes on with the others
                if job.refused >= 3 then
                    job.refused, job.gaveUp = 0, true
                    for _, o in ipairs(job.moves) do
                        if o.state == "carried" and HQ.Place(o.to) == bag then o.state = "left"
                        elseif o.state == "waiting" and HQ.Place(o.from) == bag then o.state = "refused" end
                    end
                end
            end
        end
        return
    end
    if bag ~= job.bag then return EVENT_MANAGER:UnregisterForUpdate(TICK) end
    if GetFrameTimeMilliseconds() < (job.nextAt or 0) then return end
    if not Step(bag) then Pause() end
end

-- a chest was opened (or Proceed was pressed at one)
-- how far he is: pieces from your pack, spaces freed at home, or both
function S.Progress()
    local job, all, asked, parts = HQ.sort, 0, 0, {}
    for _, m in ipairs(job.moves) do
        if m.pack then all = all + m.count elseif m.fetch then asked = asked + m.count end
    end
    if asked > 0 then parts[1] = HQ.Say("fetchsofar", { n = job.fetched or 0, all = Pieces(asked) }) end
    if all > 0 then parts[#parts + 1] = HQ.Say("putsofar", { n = job.packed, all = Pieces(all) }) end
    if #parts == 0 or job.freed > 0 then parts[#parts + 1] = HQ.Say("sofar", { free = Spaces(job.freed) }) end
    return table.concat(parts, " ")
end

-- What the window shows while he works. Most stores take a moment only, so the last thing he said stays up
-- until he has something new to say; a longer job gets a word of its own.
function S.Working()
    local job = HQ.sort
    if job.opening or not job.said or GetFrameTimeMilliseconds() - (job.since or 0) < 1500 then
        return job.opening or job.said or HQ.Say("sorting")
    end
    job.work = job.work or HQ.Say("atwork")
    return job.work
end

function S.Resume()
    if not HQ.sort then return end
    local bag = HQ.Here()
    if not bag then return end
    HQ.sort.bag, HQ.sort.nextBag = bag, nil
    HQ.sort.since, HQ.sort.work = GetFrameTimeMilliseconds(), nil
    EVENT_MANAGER:UnregisterForUpdate(TICK)
    EVENT_MANAGER:RegisterForUpdate(TICK, TICK_MS, Tick)
end

function S.Proceed()
    local moves = HQ.Here() == BAG_GUILDBANK and S.guildMoves or nil
    S.Decline()
    if HQ.job or HQ.sort or HQ.Yard.IsBusy() then return end
    moves = moves or S.Plan()
    HQ.sort = { moves = moves, pieces = 0, others = 0, packed = 0, freed = 0, refused = 0 }
    if #moves == 0 then return End(HQ.Say("sortnothing")) end
    if GetNumBagFreeSlots(BAG_BACKPACK) <= SPARE then
        local walk = false
        local relief = false       -- your own furnishings going away makes the room he needs
        for _, m in ipairs(moves) do
            if m.pack then relief = true else walk = walk or HQ.Place(m.from) ~= HQ.Place(m.to) end
        end
        if walk and not relief then return End(HQ.Say("sortnoroom")) end
    end
    HQ.sort.opening = HQ.Say("sorting")
    HQ.line = HQ.sort.opening
    HQ.Refresh()
    S.Resume()
end

-- Stop: nothing more is picked up, but what he is carrying is still put away.
function S.Stop()
    local job = HQ.sort
    if not job then return end
    if job.stopping then return End(HQ.Say("sortstopped", { free = Spaces(job.freed) })) end
    job.stopping = true
    local w = job.waiting
    for _, m in ipairs(job.moves) do
        if (m.state == "waiting" or m.pack and m.state == "carried") and not (w and w.move == m) then m.state = "gone" end
    end
    if Count("carried") == 0 and not w then return End(HQ.Say("sortstopped", { free = Spaces(job.freed) })) end
    S.Resume()
end

-- Skip: the store he asked for can't or shouldn't be opened. What was meant for it stays with you.
function S.Skip()
    local job = HQ.sort
    local bag = job and job.nextBag
    if not bag then return end
    for _, m in ipairs(job.moves) do
        if m.state == "carried" and HQ.Place(m.to) == bag then m.state = "left"
        elseif m.state == "waiting" and (HQ.Place(m.to) == bag or HQ.Place(m.from) == bag) then m.state = "gone" end
    end
    job.nextBag, job.said, job.saidBag = nil, nil, nil
    Say(HQ.Say("skipped", { place = HQ.PlaceName(bag) }))
    S.Resume()
end
