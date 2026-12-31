-- Houser's Quartermaster: your other characters. The game only shows the pack of the character you
-- are playing, so he writes down which furnishings each one carries when you come and go, and
-- mentions the ones who could do with a visit. Notes only; he can't reach another character's pack.

local HQ = HousersQuartermaster
local T = {}
HQ.Toons = T

local EV = "HousersQuartermasterToons"
local BURDEN = 10          -- fewer pieces than this are not worth a word
local LISTED = 5           -- matching pieces named per character in chat
local greeted
local atHome, pending      -- in a home of yours; something new came home with you, and you have not answered yet

-- sv.toons[characterId] = { left = { [item id] = count } when last leaving a home, pieces, quiet, items = { [item key] = { name, id, count } } }

local function Mine()
    HQ.sv.toons = HQ.sv.toons or {}
    local id = GetCurrentCharacterId()
    HQ.sv.toons[id] = HQ.sv.toons[id] or { pieces = 0 }
    return HQ.sv.toons[id]
end

function T.Note()
    local pieces, items = 0, {}
    for _, item in ipairs(HQ.ListPack(false)) do
        pieces = pieces + item.count
        local key = HQ.ItemKey(BAG_BACKPACK, item.slot)
        items[key] = items[key] or { name = item.name, id = GetItemId(BAG_BACKPACK, item.slot), count = 0 }
        items[key].count = items[key].count + item.count
    end
    local me = Mine()
    me.pieces, me.items = pieces, items
end

-- ---------------------------------------------------------------- home from the shops
-- What you carried when you last left a home is written down. Whatever is in the pack beyond that when you
-- come home was bought, found, stolen or mailed, and he asks for it. Pieces you only carry from one home
-- to the next for a build are never mentioned.

local function Counts()
    local n = {}
    for _, item in pairs(Mine().items or {}) do if item.id then n[item.id] = (n[item.id] or 0) + item.count end end
    return n
end

local function New()
    local me, n = Mine(), 0
    if not me.left then return me.pieces >= BURDEN and me.pieces or 0 end
    for id, count in pairs(Counts()) do n = n + math.max(0, count - (me.left[id] or 0)) end
    return n
end

local function Leaving()
    T.Note()
    -- just passing through, with his question still open: he asks again at the next home
    if atHome and not (pending and New() > 0) then Mine().left, Mine().found, Mine().rough, Mine().how = Counts(), nil, nil, nil end
end

local function Storehouse()
    local best
    for house in pairs(HQ.sv.storehouses) do
        if not HQ.sv.locked[house] and house ~= GetCurrentZoneHouseId() and (not best or house < best) then best = house end
    end
    return best
end

-- Where most of the new pieces would go. From the plan if the chests can be read here, else from his notes.
-- Nil if he can't say.
local function Room()
    local me, best, most = Mine(), nil, 0
    local count = {}
    -- the plan itself knows best, if the chests can be read from here
    local readable
    for _, bag in ipairs(HQ.HOUSE_BAGS) do if GetBagSize(bag) > 0 then readable = true end end
    for _, m in ipairs(readable and HQ.Sort.Plan(true) or {}) do
        if m.pack then
            local place = HQ.PlaceName(m.to)
            count[place] = (count[place] or 0) + 1
            if count[place] > most or count[place] == most and place < best then best, most = place, count[place] end
        end
    end
    if best == "your banker" then return "your bank" end
    if not best and readable then       -- everything at home is full: the guild warehouse, or nowhere he knows of
        return HQ.Sort.spill > 0 and "the bank of " .. HQ.Warehouse.GuildName() or nil
    end
    for id, n in pairs(best and {} or Counts()) do
        if n > (me.left and me.left[id] or 0) then
            for place in pairs(HQ.sv.keep and HQ.sv.keep.items[id] or {}) do
                count[place] = (count[place] or 0) + 1
                if count[place] > most or count[place] == most and best and place < best then best, most = place, count[place] end
            end
        end
    end
    if not best and IsESOPlusSubscriber() and IsCollectibleUnlocked(GetCollectibleForBag(BAG_FURNITURE_VAULT)) then best = "the Furnishing Vault" end
    if best == "the Furnishing Vault" then return "your Furnishing Vault" end
    return best and '"' .. best .. '"'
end

-- one of the new pieces, by name
local function Something()
    local me, names = Mine(), {}
    for _, item in pairs(me.items or {}) do
        if item.id and item.count > (me.left and me.left[item.id] or 0) then names[#names + 1] = item.name end
    end
    return names[math.random(math.max(1, #names))] or "furniture"
end

-- A new piece that is dear to who you are, by name. The words are English, like he is.
-- key = his lines, words = what to look for in the name, never = what only looks like it.
local DEAR = {
    { key = "treehaul", words = { "trees?", "saplings?", "shrubs?", "bush", "bushes", "ferns?", "flowers?", "plants?", "vines?", "ivy", "moss",
        "mushrooms?", "toadstools?", "cactus", "cacti", "bamboo", "reeds?", "topiary", "hedges?", "palms?", "succulents?", "grass" },
        never = { "stump", "vase", "stand" } },
    { key = "cookhaul", words = { "pots?", "kettles?", "cauldrons?", "pans?", "skillets?", "ovens?", "stoves?", "ladles?", "spoons?", "knife", "knives",
        "cutting board", "kitchen", "cook", "cooking", "bowls?", "plates?", "platters?", "serving", "dish", "dishes", "spices?", "bread", "loaf", "loaves",
        "cheese", "ham", "meats?", "sausages?", "roast", "steaks?", "fish", "soup", "stew", "pies?", "cakes?", "sweetrolls?", "pastry", "pastries",
        "fruits?", "grapes?", "apples?", "corn", "vegetables?", "garlic", "eggs?", "honey", "honeycomb", "butter", "churn", "mortar", "flour", "wine", "feast", "banquet", "meal" },
        never = { "flower", "plant", "funer", "trophy", "mounted", "chamber", "ink", "paint pot", "stand", "armor" } },
}
local BOOK = { key = "bookhaul", words = { "books?", "scrolls?", "tomes?", "parchments?", "letters?", "notes?", "codex", "manuscripts?", "grimoires?",
    "folios?", "papers?", "pages?", "journals?", "ledgers?", "treatise", "treatises", "maps?", "bookcase", "bookshelf", "library" },
    never = { "stand", "music", "lantern", "divider", "bookend" } }
DEAR[#DEAR + 1] = BOOK
local CARDS = { key = "cardhaul", art = true, never = {}, words = { "tribute", "cards?", "dice", "gaming", "games?" } }
DEAR[#DEAR + 1] = CARDS
local ANGLER = { key = "anglerhaul", words = { "fish", "fishes", "fishing", "fishhooks?", "anglers?", "tackle", "bait" }, never = { "stand" } }
local DAEDRIC = { key = "mirrihaul", art = true, never = {}, words = { "daedric", "daedra", "daedroth", "dremora", "oblivion", "coldharbour", "deadlands", "sigil",
    "azura", "azura's", "boethiah", "boethiah's", "mephala", "mephala's", "molag bal", "molag bal's", "mehrunes", "dagon", "dagon's", "malacath", "malacath's",
    "sheogorath", "sheogorath's", "hircine", "hircine's", "vaermina", "vaermina's", "namira", "namira's", "nocturnal", "nocturnal's", "meridia", "meridia's",
    "peryite", "peryite's", "sanguine", "sanguine's", "clavicus", "hermaeus", "mora", "mora's" } }      -- art = true: statues and paintings count too
local CHEESE = { key = "bastianhaul", art = true, never = {}, words = { "cheese", "cheeses", "eidar", "fondue", "curds?" } }
local STENDARR = { key = "stendarrhaul", art = true, never = {}, words = { "stendarr", "stendarr's" } }
local SWEETS = { key = "sweethaul", never = { "stand" }, words = { "sweets?", "sweetrolls?", "cakes?", "cupcakes?", "pies?", "tarts?", "pastry", "pastries", "cookies?",
    "candy", "candies", "pudding", "puddings", "dessert", "desserts", "honey", "honeycomb", "chocolate", "chocolates", "confection", "confections", "sugar", "donuts?", "doughnuts?" } }
local HIGHELF = { key = "tanlorinhaul", art = true, never = {}, words = { "alinor", "high elf", "high elves", "altmer", "altmeri", "summerset", "auridon", "aldmeri" } }
local TEA = { key = "teahaul", never = {}, words = { "tea", "teas", "teapots?", "teacups?", "samovars?" } }
local APOCRYPHA = { key = "apocryphahaul", art = true, never = {}, words = { "apocrypha", "apocryphal", "apocryphan", "hermaeus", "mora", "mora's" } }
local GRAVES = { key = "gravehaul", art = true, never = {}, words = { "coffins?", "caskets?", "urns?", "graves?", "gravestones?", "tombstones?", "headstones?",
    "sarcophagus", "sarcophagi", "tombs?", "crypts?", "funerary", "skulls?", "skeletons?", "bones?", "mausoleum", "reliquary" } }
local MOONS = { key = "moonhaul", art = true, never = {}, words = { "moons?", "moonlit", "moonlight", "lunar", "khajiit", "khajiiti", "elsweyr" } }
local OLD = { key = "oldhaul", art = true, never = {}, words = { "ancient", "antique", "relics?", "ayleid", "nedic" } }
local EVERYONE = { { key = "emberhaul", words = BOOK.words, never = BOOK.never }, ANGLER, DAEDRIC, CHEESE, STENDARR, SWEETS, HIGHELF, TEA, APOCRYPHA, GRAVES, MOONS, OLD, CARDS }
local ART = { "painting", "tapestry", "sculpt", "statue", "rug", "carpet", "banner", "relief", "engrav", "window", "sketch", "drawing" }

local function Has(name, words)
    for _, word in ipairs(words) do if name:find("%f[%a]" .. word .. "%f[%A]") then return true end end
end
-- "Tree, Mud Palm" becomes "Mud Palm Tree", "Bread, Round Loaves" just "Round Loaves", "Breton Kettle, Copper" "Breton Kettle"
function T.Dear(name, dear)
    local low = name:lower()
    for _, list in ipairs({ dear.art and {} or ART, dear.never }) do
        for _, word in ipairs(list) do if low:find(word, 1, true) then return nil end end
    end
    if not Has(low, dear.words) then return nil end
    local what, which = name:match("^([^,]+), ([^,]+)$")
    if not what then return name end
    if Has(which:lower(), dear.words) then return which end
    if what:find(" ") then return Has(what:lower(), dear.words) and what or name end
    return which .. " " .. what
end
T.DEAR = DEAR

-- any piece, the way he would say it: "Goblet, Silver" becomes "Silver Goblet"
local function Short(name) return (name:gsub("^([^, ]+), ([^,]+)$", "%2 %1"):match("^[^,]+")) end

-- returns the key of his lines, and the name of the piece
-- rested(key): has he left this subject alone long enough?
local function Treasure(rested)
    local me = Mine()
    -- how it was come by can be dear too: out of a trove, a pocket, or a locked chest
    for _, how in ipairs({ "trove", "pocket", "chest" }) do
        if me.how and HQ.HasOwn(how .. "haul") and rested(how .. "haul") then
            for _, item in pairs(me.items or {}) do
                if item.id and me.how[item.id] == how and item.count > (me.left and me.left[item.id] or 0) then
                    return how .. "haul", Short(item.name)
                end
            end
        end
    end
    for _, dear in ipairs(DEAR) do
        if HQ.HasOwn(dear.key) and rested(dear.key) then
            local names = {}
            for _, item in pairs(me.items or {}) do
                local name = item.id and item.count > (me.left and me.left[item.id] or 0) and T.Dear(item.name, dear)
                if name then names[#names + 1] = name end
            end
            if #names > 0 then return dear.key, names[math.random(#names)] end
        end
    end
    -- and for everyone: something you fished up yourself, or half the time a companion's favorite
    local some, seen = {}, {}
    for _, item in pairs(me.items or {}) do
        if item.id and item.count > (me.left and me.left[item.id] or 0) then
            if me.how and me.how[item.id] == "fishing" and rested("fishhaul") then return "fishhaul", Short(item.name) end
            for _, dear in ipairs(EVERYONE) do
                local name = not seen[dear.key] and rested(dear.key) and T.Dear(item.name, dear)
                if name then seen[dear.key] = true; some[#some + 1] = { dear.key, name } end
            end
        end
    end
    if #some == 0 or math.random(2) == 1 then return nil end
    return unpack(some[math.random(#some)])
end

-- What he talks about this time. Every line rests for ten hours (HQ.Rested: has he one left?), a companion is only
-- mentioned if you have them,
-- and now and then he makes no joke at all, so that the jokes stay jokes.
local PLAIN = 4            -- one homecoming in so many without a joke, even if he has one
local COMPANION = { emberhaul = "Ember", fishhaul = "Sharp", anglerhaul = "Sharp", mirrihaul = "Mirri", bastianhaul = "Bastian", stendarrhaul = "Isobel",
    sweethaul = "Isobel", tanlorinhaul = "Tanlorin", teahaul = "Azandar", apocryphahaul = "Azandar", gravehaul = "Zerith-var", moonhaul = "Zerith-var", oldhaul = "Zerith-var" }
function T.Subject()
    local function Rested(key)
        local who = COMPANION[key]
        return (not who or HQ.HasCompanion(who)) and HQ.Rested(key)
    end
    if math.random(PLAIN) == 1 then return "plainhaul" end
    local what, dear = Treasure(Rested)
    if not what then
        if not T.AllFound() then what = Rested("haul") and "haul"
        elseif Mine().rough and Rested("bloodhaul") and (math.random(2) == 1 or not Rested("cleanhaul")) then what = "bloodhaul"
        else what = Rested("cleanhaul") and "cleanhaul" end
    end
    if not what then return "plainhaul" end
    return what, dear
end

function T.Haul()
    T.Note()
    local n = New()
    if n == 0 or Mine().quiet or not HQ.Setup.IsDone() or HQ.sort or HQ.job then return end
    pending = true
    HQ.Sort.leavePack = nil
    HQ.Sort.standing = true             -- the next chest you open, he offers to put them away
    local what, dear = T.Subject()
    local line, room = HQ.Say(what, { n = HQ.Plural(n, "furnishing", "furnishings"), item = Something(), dear = dear }), Room()
    if room then line = line .. " " .. HQ.Say("haulroom", { place = room }) end
    local function NotNow() pending = nil; HQ.Sort.Decline(); HQ.Yard.Hide() end
    local place = Storehouse()
    if HQ.Circle.CanSetOut() then
        HQ.Yard.Ask(line .. " " .. HQ.Say("haulset"), "Set out the stores", function() pending = nil; HQ.Yard.Hide(); HQ.Circle.SetOut() end, "Not now", NotNow)
    elseif not HQ.Circle.AnyStore() and place and CanJumpToHouseFromCurrentLocation() then
        HQ.Yard.Ask(line .. " " .. HQ.Say("haulgo", { house = HQ.Yard.HouseName(place) }), "Take me there",
            function() HQ.Yard.Hide(); RequestJumpToHouse(place, false) end, "Not now", NotNow)
    else
        HQ.Yard.Ask(line .. " " .. HQ.Say("haulopen"), "Very good", function() pending = nil; HQ.Yard.Hide() end, "Not now", NotNow)
    end
end

-- Stacks at home that could take more: [item key] = { where, room }. The vault has no stack limit.
local function Stacks()
    local found = {}
    local function Search(bag, where)
        HQ.EachSlot(bag, function(slot)
            local stack, max = GetSlotStackSize(bag, slot)
            if stack > 0 and IsItemPlaceableFurniture(bag, slot) then
                local key, room = HQ.ItemKey(bag, slot), bag == BAG_FURNITURE_VAULT and math.huge or max - stack
                if room > 0 and (not found[key] or room > found[key].room) then found[key] = { where = where, room = room } end
            end
        end)
    end
    Search(BAG_FURNITURE_VAULT, "the Furnishing Vault")
    for bag, set in pairs(HQ.sv.chests) do
        if set.furnishings and HQ.IsChest(bag) and GetBagSize(bag) > 0 then Search(bag, HQ.PlaceName(bag)) end
    end
    Search(BAG_BANK, "your bank")
    Search(BAG_SUBSCRIBER_BANK, "your bank")
    return found
end

-- "Cidhe, Bob and Samantha"
local function Join(names, most)
    if #names == 1 then return names[1] end
    if #names > most then return table.concat(names, ", ", 1, most) .. " and " .. HQ.Plural(#names - most, "other", "others") end
    return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end

-- the others who carry too much, or carry something he already keeps a stack of; and how many he has never met
local function Look()
    local loaded, strangers, stacks = {}, 0, Stacks()
    for i = 1, GetNumCharacters() do
        local name, _, _, _, _, _, id = GetCharacterInfo(i)
        if id ~= GetCurrentCharacterId() then
            local toon = (HQ.sv.toons or {})[id]
            if not toon then strangers = strangers + 1
            elseif not toon.quiet then
                local match = {}
                for key, item in pairs(toon.items or {}) do
                    if stacks[key] and stacks[key].room >= item.count then
                        match[#match + 1] = { name = item.name, count = item.count, where = stacks[key].where }
                    end
                end
                table.sort(match, function(a, b) if a.count ~= b.count then return a.count > b.count end return a.name < b.name end)
                if toon.pieces >= BURDEN or #match > 0 then
                    loaded[#loaded + 1] = { name = zo_strformat("<<1>>", name), pieces = toon.pieces, match = match }
                end
            end
        end
    end
    table.sort(loaded, function(a, b) if a.pieces ~= b.pieces then return a.pieces > b.pieces end return a.name < b.name end)
    return loaded, strangers
end

-- his remark about them, or nil
function T.Word()
    local loaded = Look()
    local names, words, best, who = {}, {}, nil, nil
    for _, toon in ipairs(loaded) do
        if toon.pieces >= BURDEN then names[#names + 1] = toon.name end
        local top = toon.match[1]
        if top and (not best or top.count > best.count) then best, who = top, toon.name end
    end
    if #names > 0 then words[1] = HQ.Say("toons", { names = Join(names, 3), have = #names == 1 and "has" or "have" }) end
    -- one example is enough; the rest are in the chat window
    if best then words[#words + 1] = HQ.Say("match", { name = who, item = best.name, n = best.count, where = best.where }) end
    return #words > 0 and table.concat(words, " ") or nil
end

-- the figures, for the chat window
function T.List()
    local loaded, strangers = Look()
    if #loaded > 0 then
        d("|cC5A45A[Quartermaster]|r Furnishings in your other characters' packs:")
        for _, toon in ipairs(loaded) do
            d("  " .. toon.name .. ": " .. toon.pieces)
            for i = 1, math.min(#toon.match, LISTED) do
                local m = toon.match[i]
                d("    " .. m.name .. " (" .. m.count .. "): already stacked in " .. m.where)
            end
            if #toon.match > LISTED then d("    and " .. (#toon.match - LISTED) .. " more he already keeps a stack of") end
        end
    end
    if strangers > 0 then
        d("|cC5A45A[Quartermaster]|r " .. HQ.Say("unmet", { n = HQ.Plural(strangers, "character", "characters") }))
    end
end

-- ---------------------------------------------------------------- hushing him about one character

function T.IsQuiet() return Mine().quiet == true end
function T.Toggle() Mine().quiet = not T.IsQuiet() or nil end

-- ---------------------------------------------------------------- start

function T.Start()
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_PLAYER_DEACTIVATED, Leaving)      -- leaving: loading screens and logging out
end

-- a piece you found yourself since you last left home (HQ.Past tells him)
-- rough: looted or stolen, so there may be stains
function T.Found(id, n, rough, how)
    local me = Mine()
    me.how = me.how or {}
    me.how[id] = how
    me.rough = me.rough or rough or nil
    me.found = me.found or {}
    me.found[id] = (me.found[id] or 0) + n
end

-- is everything new in your bags something you found, with nothing paid for any of it?
function T.AllFound()
    local me = Mine()
    if not me.left or not me.found then return false end
    for id, count in pairs(Counts()) do
        if count - (me.left[id] or 0) > (me.found[id] or 0) then return false end
    end
    return true
end

function T.Arrived()
    T.Note()
    atHome = GetCurrentZoneHouseId() ~= 0 and IsOwnerOfCurrentHouse()
    pending = nil
    EVENT_MANAGER:UnregisterForUpdate(EV .. "Haul")
    local bags = atHome and HQ.Setup.IsDone() and New() > 0
    if bags then
        -- give the furniture time to appear, and let him finish counting a storehouse first
        local ticks = 0
        EVENT_MANAGER:RegisterForUpdate(EV .. "Haul", 1000, function()
            ticks = ticks + 1
            if ticks < 4 or HQ.Yard.IsWaiting() then return end
            EVENT_MANAGER:UnregisterForUpdate(EV .. "Haul")
            T.Haul()
        end)
    end
    if greeted then return end
    greeted = true             -- once per login
    local me = Mine()
    if not bags and me.pieces >= BURDEN and not me.quiet and HQ.Setup.IsDone() then
        d("|cC5A45A[Quartermaster]|r " .. HQ.Say("burdened", { n = HQ.Plural(me.pieces, "furnishing", "furnishings") }))
    end
end
