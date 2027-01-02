-- Fury's Quality of Life - Crafting order. Reads the one-line order code that the Fury's Crafting
-- Discord bot posts. Paste the Discord message into the box, press Add. CraftOrderQueue.lua has the
-- pieces made at the stations. The code: LSC1;@name;CP160;quality;style;tip|piece|piece...

local QOL = FurysQualityOfLife
QOL.orderInner = {}   -- what the Crafting order files share
local I = QOL.orderInner
local Glyphs = QOL.CraftGlyphs
local NAME = QOL.name .. "CraftOrder"
local pieces = {}     -- read from the box: { text, link, problem }
local who, orderName = "", ""
local orderLevel, orderTip = "", 0

-- Weapon numbers of the code -> station and LibLazyCrafting pattern.
local WEAPONS = {
    [1] = { CRAFTING_TYPE_BLACKSMITHING, 1 }, [2] = { CRAFTING_TYPE_BLACKSMITHING, 2 },
    [3] = { CRAFTING_TYPE_BLACKSMITHING, 3 }, [4] = { CRAFTING_TYPE_BLACKSMITHING, 4 },
    [5] = { CRAFTING_TYPE_BLACKSMITHING, 5 }, [6] = { CRAFTING_TYPE_BLACKSMITHING, 6 },
    [7] = { CRAFTING_TYPE_BLACKSMITHING, 7 }, [8] = { CRAFTING_TYPE_WOODWORKING, 1 },
    [9] = { CRAFTING_TYPE_WOODWORKING, 3 },   [10] = { CRAFTING_TYPE_WOODWORKING, 4 },
    [11] = { CRAFTING_TYPE_WOODWORKING, 5 },  [12] = { CRAFTING_TYPE_WOODWORKING, 6 },
    [13] = { CRAFTING_TYPE_WOODWORKING, 2 },
}

-- Armor slots a0-a6 (head, shoulders, chest, hands, waist, legs, feet) -> LibLazyCrafting's armor
-- order (chest 1, feet 2, hands 3, head 4, legs 5, shoulders 6, waist 7).
local ARMOR_ORDER = { [0] = 4, [1] = 6, [2] = 1, [3] = 3, [4] = 7, [5] = 5, [6] = 2 }
-- Ring 1, necklace 2: what LibLazyCrafting's requests want for every set
local JEWELRY = { [0] = 2, [1] = 1, [2] = 1 }
local EQUIP = { [0] = EQUIP_TYPE_NECK, [1] = EQUIP_TYPE_RING, [2] = EQUIP_TYPE_RING }

local function Ready()
    return LibLazyCrafting ~= nil and LibLazyCrafting.getItemLinkFromParticulars ~= nil
end

local function Split(text, sep)
    local out = {}
    for part in string.gmatch(text .. sep, "(.-)" .. sep) do out[#out + 1] = part end
    return out
end

local function MakeLink(station, pattern, isCP, level, style, trait, set, quality, enchant)
    local potency, essence, aspect = Glyphs.Runes(enchant, isCP, level, quality)
    return LibLazyCrafting.getItemLinkFromParticulars(pattern, isCP, level, style, trait + 1,
        station, set, quality, potency, essence, aspect)
end

-- Gear is made at level 1, at every even level from 4 to 50, and at CP10 to CP160 in tens. Any other
-- level in a hand-edited order gave a Lua error in the link builder.
local function LevelOK(order)
    local level = order.level
    if level ~= zo_floor(level) then return false end
    if order.isCP then return level >= 10 and level <= 160 and level % 10 == 0 end
    return level == 1 or (level >= 4 and level <= 50 and level % 2 == 0)
end

-- One piece of the code -> { link, gear } or { problem }; gear = what CraftOrderQueue.lua has made.
local function ReadPiece(token, order)
    local f = Split(string.gsub(token, "%s", ""), ",")
    if f[1] == "g" and LevelOK(order) then
        local glyph = Glyphs.Read(f, order)
        if glyph then return glyph end
    end
    local kind, slot = string.match(f[1] or "", "^(%a)(%d)$")
    slot = tonumber(slot)
    local n = {}
    for i = 2, #f do n[i] = tonumber(f[i]) end
    local station, pattern, set, trait, enchant, quality, style, equip
    if kind == "w" and n[2] and WEAPONS[n[2]] then
        station, pattern = WEAPONS[n[2]][1], WEAPONS[n[2]][2]
        set, trait, enchant, quality, style = n[3], n[4], n[5], n[6], n[7]
        -- Nirnhoned has an armor and a weapon number; a shield uses the armor one
        if n[2] == 13 then
            if trait == ITEM_TRAIT_TYPE_WEAPON_NIRNHONED then
                trait = ITEM_TRAIT_TYPE_ARMOR_NIRNHONED
            end
        elseif trait == ITEM_TRAIT_TYPE_ARMOR_NIRNHONED then
            trait = ITEM_TRAIT_TYPE_WEAPON_NIRNHONED
        end
    elseif kind == "a" and ARMOR_ORDER[slot] and n[2] then
        local index = ARMOR_ORDER[slot]
        if n[2] == 1 then
            station, pattern = CRAFTING_TYPE_CLOTHIER, index == 1 and 1 or index + 1   -- chest = robe
        elseif n[2] == 2 then
            station, pattern = CRAFTING_TYPE_CLOTHIER, index + 8
        elseif n[2] == 3 then
            station, pattern = CRAFTING_TYPE_BLACKSMITHING, index + 7
        end
        set, trait, enchant, quality, style = n[3], n[4], n[5], n[6], n[7]
        if trait == ITEM_TRAIT_TYPE_WEAPON_NIRNHONED then
            trait = ITEM_TRAIT_TYPE_ARMOR_NIRNHONED
        end
    elseif kind == "j" and EQUIP[slot] then
        station, equip = CRAFTING_TYPE_JEWELRYCRAFTING, EQUIP[slot]
        set, trait, enchant, quality = n[2], n[3], n[4], n[5]
    end
    if not station or not set or not trait or not LevelOK(order) then
        return { problem = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_BAD_PIECE), text = token }
    end
    quality = (quality and quality >= 1 and quality <= 5) and quality or order.quality
    if style == nil then style = order.style end
    if station == CRAFTING_TYPE_JEWELRYCRAFTING then style = 0 end
    if set ~= 0 and not LibLazyCrafting.GetSetIndexes()[set] then
        return { problem = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_NOT_CRAFTABLE), text = token }
    end
    local link
    if equip then
        -- ring and necklace patterns are swapped for some sets: take the one that makes the right piece
        for try = 1, 2 do
            local made = MakeLink(station, try, order.isCP, order.level, style, trait, set, quality, enchant)
            if made and GetItemLinkEquipType(made) == equip then link = made end
        end
    else
        link = MakeLink(station, pattern, order.isCP, order.level, style, trait, set, quality, enchant)
    end
    if not link then
        return { problem = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_BAD_PIECE), text = token }
    end
    return { link = link, gear = { station = station, pattern = pattern or JEWELRY[slot], isCP = order.isCP,
        level = order.level, style = style, trait = trait, set = set, quality = quality,
        enchant = Glyphs.Runes(enchant, order.isCP, order.level, quality) and enchant } }
end

-- Reads the whole box. The code may sit anywhere in the pasted Discord message.
local function Read(text)
    pieces, who, orderName, orderLevel, orderTip = {}, "", "", "", 0
    text = string.gsub(text or "", "||", "|")   -- a game text box may double each pipe
    -- the whole line: an @name may hold a space
    local code = string.match(text, "LSC1;[^\r\n]+")
    if not code then return nil end
    code = zo_strtrim(code)
    local parts = Split(code, "|")
    local head = Split(parts[1], ";")
    local levelText = head[3] or ""
    local cp = tonumber(string.match(zo_strlower(levelText), "^cp%s*(%d+)$"))
    local order = {
        isCP = cp ~= nil,
        level = cp or tonumber(levelText) or 160,
        quality = tonumber(head[4]) or 1,
        style = tonumber(head[5]) or 0,
    }
    if not cp and not tonumber(levelText) then order.isCP = true end
    orderName = zo_strtrim(head[2] or "?")
    orderLevel = order.isCP and ("CP" .. order.level) or tostring(order.level)
    orderTip = zo_max(0, zo_floor(tonumber(head[6]) or 0))
    who = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_FOR), orderName, orderLevel,
        LibFury.Num(orderTip))
    if not Ready() then return true end
    for i = 2, #parts do
        if parts[i] ~= "" then pieces[#pieces + 1] = ReadPiece(parts[i], order) end
    end
    return true
end

-- One list line: the item link (in its quality's color), trait, enchant and style.
local function Line(piece)
    if piece.problem then
        return QOL.Theme.BAD:Colorize(piece.problem .. ": " .. piece.text)
    end
    local link = piece.link
    local bits = { link }
    local trait = GetItemLinkTraitInfo(link)
    if trait ~= ITEM_TRAIT_TYPE_NONE then bits[#bits + 1] = GetString("SI_ITEMTRAITTYPE", trait) end
    local _, enchantHeader = GetItemLinkEnchantInfo(link)
    if enchantHeader and enchantHeader ~= "" then bits[#bits + 1] = enchantHeader end
    if GetItemLinkFilterTypeInfo(link) ~= ITEMFILTERTYPE_JEWELRY and not Glyphs.Is(link) then
        local style = GetItemLinkItemStyle(link)
        bits[#bits + 1] = style == 0 and GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ANY_STYLE) or GetItemStyleName(style)
    end
    return table.concat(bits, "  ·  ")
end

local function Count()
    local n = 0
    for _, piece in ipairs(pieces) do if piece.link then n = n + 1 end end
    return n
end

local function Refresh()
    local T = QOL.Theme
    local found = Read(I.win.box:GetText())
    local lines = {}
    if not Ready() then
        lines[1] = T.WARN:Colorize(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_NEED_LIB))
    elseif found == nil and I.win.box:GetText() ~= "" then
        lines[1] = T.WARN:Colorize(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_NO_CODE))
    end
    for _, piece in ipairs(pieces) do lines[#lines + 1] = Line(piece) end
    I.AddMaterials(lines, pieces)
    I.win.who:SetText(found and who or "")
    I.win.list:SetText(table.concat(lines, "\n"))
    ZO_Scroll_ResetToTop(I.win.list.scroll)
    local n = Count()
    I.win.add:SetText(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ADD), n))
    T.FitButton(I.win.add)
    I.win.add:SetEnabled(n > 0)
end

-- The orders you took: the saved list
--   sv.craftOrders = { { name, level, tip, time, links = { ... }, sent = { [n] = true }, mails, cod, done } }
--   cod = the part of the tip already asked as COD; what the crafting adds: CraftOrderQueue.lua
local function Orders()
    local sv = QOL.SV()
    if not sv.craftOrders then sv.craftOrders = {} end
    return sv.craftOrders
end

local function SentCount(order)
    local n = 0
    for i = 1, #order.links do if order.sent[i] then n = n + 1 end end
    return n
end

-- Is the finished item `have` the piece `want` of an order? The item id holds the set, the kind of
-- piece and the trait. The style only counts when the order asked for one, the glyph when it has one.
local function SamePiece(want, have)
    if Glyphs.Is(want) then return Glyphs.Same(want, have) end
    if GetItemLinkItemId(want) ~= GetItemLinkItemId(have) then return false end
    if GetItemLinkFunctionalQuality(want) ~= GetItemLinkFunctionalQuality(have) then
        return false
    end
    if GetItemLinkRequiredLevel(want) ~= GetItemLinkRequiredLevel(have) then return false end
    if GetItemLinkRequiredChampionPoints(want) ~= GetItemLinkRequiredChampionPoints(have) then
        return false
    end
    local style = GetItemLinkItemStyle(want)
    if style ~= 0 and style ~= GetItemLinkItemStyle(have)
        and GetItemLinkFilterTypeInfo(want) ~= ITEMFILTERTYPE_JEWELRY then return false end
    local glyph = GetItemLinkAppliedEnchantId(want)
    return glyph == 0 or glyph == GetItemLinkAppliedEnchantId(have)
end

-- The crafted gear in these bags that can still be handed on.
local function CraftedIn(...)
    local found = {}
    for _, bagId in ipairs({ ... }) do
        for slot in ZO_IterateBagSlots(bagId) do
            local link = GetItemLink(bagId, slot)
            if link ~= "" and IsItemLinkCrafted(link) and not IsItemBound(bagId, slot) then
                found[#found + 1] = { slot = slot, link = link }
            end
        end
    end
    return found
end

-- Takes the first item of `items` that is the piece `want` out of the list and answers it.
local function TakeMatch(items, want)
    for at, item in ipairs(items) do
        if SamePiece(want, item.link) then return table.remove(items, at) end
    end
end

-- Shares the finished pieces out over the open orders, oldest first (`first` before all others), so
-- two orders never count the same item. Answers { [order] = { [piece number] = backpack slot } }.
local function ShareOut(first)
    local bag, shares = CraftedIn(BAG_BACKPACK), {}
    local function Serve(order)
        local mine = {}
        shares[order] = mine
        if order.done then return end
        for i, want in ipairs(order.links) do
            if not order.sent[i] then
                local item = TakeMatch(bag, want)
                if item then mine[i] = item.slot end
            end
        end
    end
    if first then Serve(first) end
    for _, order in ipairs(Orders()) do
        if order ~= first then Serve(order) end
    end
    return shares
end

-- `text`: the box as it was when the order was read. It is emptied so a second click can't add the same
-- order again; another order pasted meanwhile stays.
local function Accept(order, text)
    local orders = Orders()
    orders[#orders + 1] = order
    if I.win.box:GetText() == text then I.win.box:SetText("") end   -- OnTextChanged refreshes the list
    I.StartOrder(order)
    I.Taken(order)
end

local function Add()
    if not Ready() then return end
    local links, glyphs, gear = {}, {}, {}
    for _, piece in ipairs(pieces) do
        if piece.link then
            links[#links + 1] = piece.link
            glyphs[#links] = piece.runes
            gear[#links] = piece.gear
        end
    end
    if #links == 0 then return end
    -- complete before the question below: the box can change while it is open
    local order = { name = orderName, level = orderLevel, tip = orderTip, time = os.time(),
        links = links, sent = {}, done = false, glyphs = next(glyphs) and glyphs, gear = next(gear) and gear,
        account = GetDisplayName() }
    local text, same = I.win.box:GetText(), table.concat(links)
    for _, old in ipairs(Orders()) do
        if not old.done and old.name == orderName and table.concat(old.links) == same then
            QOL.Theme.Confirm(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ORDER),
                zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_TWICE), orderName),
                GetString(SI_FURYSQUALITYOFLIFE_CRAFT_TWICE_YES), function() Accept(order, text) end)
            return
        end
    end
    Accept(order, text)
end

I.NAME, I.Ready, I.Line, I.Refresh, I.Orders, I.SentCount = NAME, Ready, Line, Refresh, Orders, SentCount
I.CraftedIn, I.TakeMatch, I.ShareOut, I.Add, I.SamePiece = CraftedIn, TakeMatch, ShareOut, Add, SamePiece
