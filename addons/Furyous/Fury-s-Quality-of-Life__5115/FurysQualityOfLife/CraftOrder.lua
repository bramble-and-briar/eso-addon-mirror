-- Fury's Quality of Life - Crafting order. Reads the one-line order code that the Fury's Crafting
-- Discord bot posts and puts each piece in Dolgubon's Lazy Set Crafter's queue. Paste the Discord
-- message into the box, press Add. The code: LSC1;@name;CP160;quality;style;tip|piece|piece...

local QOL = FurysQualityOfLife

local CraftCOD, Glyphs = QOL.CraftCOD, QOL.CraftGlyphs
local NAME = QOL.name .. "CraftOrder"
local SCENE = "FurysQualityOfLifeCraftOrder"
local W, H = 760, 740
local MAX_MISSING = 20   -- pieces the "Missing pieces" pop-up names

local win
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
local EQUIP = { [0] = EQUIP_TYPE_NECK, [1] = EQUIP_TYPE_RING, [2] = EQUIP_TYPE_RING }

local function Ready()
    return LibLazyCrafting ~= nil and LibLazyCrafting.getItemLinkFromParticulars ~= nil
        and DolgubonSetCrafter ~= nil and DolgubonSetCrafter.addByItemLinkToQueue ~= nil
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

-- One piece of the code -> { link } or { problem }. Gear is made at level 1, at every even level from
-- 4 to 50, and at CP10 to CP160 in tens. Any other level in a hand-edited order gave a Lua error in
-- the link builder.
local function LevelOK(order)
    local level = order.level
    if level ~= zo_floor(level) then return false end
    if order.isCP then return level >= 10 and level <= 160 and level % 10 == 0 end
    return level == 1 or (level >= 4 and level <= 50 and level % 2 == 0)
end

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
            if trait == ITEM_TRAIT_TYPE_WEAPON_NIRNHONED then trait = ITEM_TRAIT_TYPE_ARMOR_NIRNHONED end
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
        if trait == ITEM_TRAIT_TYPE_WEAPON_NIRNHONED then trait = ITEM_TRAIT_TYPE_ARMOR_NIRNHONED end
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
    return { link = link }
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
    local found = Read(win.box:GetText())
    local lines = {}
    if not Ready() then
        lines[1] = T.WARN:Colorize(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_NEED_LSC))
    elseif found == nil and win.box:GetText() ~= "" then
        lines[1] = T.WARN:Colorize(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_NO_CODE))
    end
    for _, piece in ipairs(pieces) do lines[#lines + 1] = Line(piece) end
    win.who:SetText(found and who or "")
    win.list:SetText(table.concat(lines, "\n"))
    ZO_Scroll_ResetToTop(win.list.scroll)
    local n = Count()
    win.add:SetText(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ADD), n))
    T.FitButton(win.add)
    win.add:SetEnabled(n > 0)
end

-- Accepted orders: the saved list
--   sv.craftOrders = { { name, level, tip, time, links = { ... }, sent = { [n] = true }, mails, cod, done } }
--   cod = the part of the tip already asked as COD; for glyphs see CraftOrderGlyphs.lua
local function Orders()
    local sv = QOL.SV()
    if not sv.craftOrders then sv.craftOrders = {} end
    return sv.craftOrders
end

local function Queue(order)
    local gear = 0
    for _, link in ipairs(order.links) do
        if not Glyphs.Is(link) then
            DolgubonSetCrafter.addByItemLinkToQueue(link)
            gear = gear + 1
        end
    end
    if gear > 0 then QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ADDED), gear, order.name)) end
    Glyphs.Queue(order)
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
    if GetItemLinkFunctionalQuality(want) ~= GetItemLinkFunctionalQuality(have) then return false end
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

QOL.CraftShareOut = ShareOut

local ShowOrders   -- draws the Accepted orders tab (below)

local function OpenCount()
    local n = 0
    for _, order in ipairs(Orders()) do if not order.done then n = n + 1 end end
    return n
end

local function TabTexts()
    local tab = win.tabs.orders.button
    tab:SetText(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_TAB_ORDERS), OpenCount()))
    tab:SetWidth(tab:GetLabelControl():GetTextWidth() + 28)
end

-- `text`: the box as it was when the order was read. It is emptied so a second click can't add the same
-- order again; another order pasted meanwhile stays.
local function Accept(order, text)
    local orders = Orders()
    orders[#orders + 1] = order
    Queue(order)
    if win.box:GetText() == text then win.box:SetText("") end   -- OnTextChanged refreshes the list
    TabTexts()
end

local function Add()
    if not Ready() then return end
    local links, glyphs = {}, {}
    for _, piece in ipairs(pieces) do
        if piece.link then
            links[#links + 1] = piece.link
            glyphs[#links] = piece.runes
        end
    end
    if #links == 0 then return end
    -- complete before the question below: the box can change while it is open
    local order = { name = orderName, level = orderLevel, tip = orderTip, time = os.time(),
        links = links, sent = {}, done = false, glyphs = next(glyphs) and glyphs, account = GetDisplayName() }
    local text, same = win.box:GetText(), table.concat(links)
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

-- Mailing an order
-- the mail that waits for Send: { order, items = { { piece, id } }, subject, body, cod }
local mailing
-- where an attached piece can be when it was not mailed after all
local MY_BAGS = { BAG_BACKPACK, BAG_WORN, BAG_BANK, BAG_SUBSCRIBER_BANK }

local FillMail

local function PieceWords(link)
    local words = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link))
    local trait = GetItemLinkTraitInfo(link)
    if trait ~= ITEM_TRAIT_TYPE_NONE then words = words .. ", " .. GetString("SI_ITEMTRAITTYPE", trait) end
    return words
end

local function StopWaiting()
    mailing = nil
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Mail", EVENT_MAIL_SEND_SUCCESS)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Mail", EVENT_MAIL_COD_CHANGED)
end

-- Fills in the COD of the waiting mail. The crafter may type another amount; sending empties the
-- field, so only amounts above 0 are taken over.
local function AskCOD(gold)
    mailing.cod = gold
    MAIL_SEND:SetCoDMode()
    QueueCOD(gold)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Mail", EVENT_MAIL_COD_CHANGED, function(_, typed)
        if typed > 0 then mailing.cod = typed end
    end)
end

-- After a mail went out: the attached pieces you no longer have are the ones that were mailed.
-- (The crafter may have taken some off again, or sent another mail first.)
local function AfterSend()
    if not mailing then return end
    local order, mine, gone = mailing.order, {}, 0
    for _, bag in ipairs(MY_BAGS) do
        for slot in ZO_IterateBagSlots(bag) do
            local id = GetItemUniqueId(bag, slot)
            if id then mine[Id64ToString(id)] = true end
        end
    end
    for _, item in ipairs(mailing.items) do
        if not mine[item.id] then
            order.sent[item.piece] = true
            gone = gone + 1
        end
    end
    if gone == 0 then return end   -- some other mail: ours still waits
    local cod = mailing.cod
    StopWaiting()
    if cod then order.cod = (order.cod or 0) + cod end
    order.mails = (order.mails or 0) + 1
    local sent = SentCount(order)
    if sent == #order.links then order.done = true end
    QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_SENT), order.name, sent, #order.links))
    -- the game takes 6 items a mail: the next one is filled in at once
    if not order.done and SCENE_MANAGER:IsShowing("mailSend") and MAIL_SEND.to:GetText() == ""
        and next(ShareOut(order)[order]) then
        FillMail(order, cod ~= nil)
    end
end

-- "Your crafting order", with "(2 of 3)" when it takes more than one mail.
local function Subject(order)
    local before = order.mails or 0
    local all = before + math.ceil((#order.links - SentCount(order)) / MAIL_MAX_ATTACHED_ITEMS)
    if all <= 1 then return GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_SUBJECT) end
    return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_SUBJECT_N), before + 1, all)
end

-- Fills the game's own Send mail window, which is showing. Nothing goes out until Send is pressed.
function FillMail(order, asCOD)
    local mine = ShareOut(order)[order]
    MAIL_SEND:ClearFields()
    StopWaiting()
    local items, lines, left, refused = {}, {}, 0, 0
    for i, link in ipairs(order.links) do
        if not order.sent[i] then
            local slot = mine[i]
            local tried = slot and #items < MAIL_MAX_ATTACHED_ITEMS
            local attached = tried and QueueItemAttachment(BAG_BACKPACK, slot, #items + 1) == MAIL_ATTACHMENT_RESULT_SUCCESS
            if tried and not attached then refused = refused + 1 end
            if attached then
                items[#items + 1] = { piece = i, id = Id64ToString(GetItemUniqueId(BAG_BACKPACK, slot)) }
                lines[#lines + 1] = #items .. ". " .. PieceWords(link)
            else
                left = left + 1
            end
        end
    end
    local body
    local cod = asCOD and #items > 0 and CraftCOD.Share(order, SentCount(order) + #items) or 0
    if #items > 0 then
        body = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_IN_THIS) .. "\n" .. table.concat(lines, "\n")
        if cod > 0 and cod < order.tip then
            body = body .. "\n\n" .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_TIP_PART),
                LibFury.Num(cod), LibFury.Num(order.tip))
        end
        if left > 0 then
            body = body .. "\n\n" .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_LEFT), left)
        end
        mailing = { order = order, items = items }
        EVENT_MANAGER:RegisterForEvent(NAME .. "Mail", EVENT_MAIL_SEND_SUCCESS, function()
            zo_callLater(function() AfterSend() end, 1000)   -- the pieces leave the backpack a moment later
        end)
    else
        -- nothing found to attach: the list of what belongs in the mail, for adding by hand
        -- (a mail holds MAIL_MAX_BODY_CHARACTERS; room is kept for the "still to come" line)
        body = ""
        for i, link in ipairs(order.links) do
            local line = not order.sent[i] and (#lines + 1) .. ". " .. PieceWords(link) .. "\n"
            if line and #body + #line <= MAIL_MAX_BODY_CHARACTERS - 100 then
                lines[#lines + 1] = line
                body = body .. line
            elseif line then
                break
            end
        end
        if #lines < left then
            body = body .. "\n" .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_LEFT), left - #lines)
        end
        QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_NOTHING_TO_ATTACH), order.name))
    end
    if refused > 0 then QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_REFUSED), refused)) end
    MAIL_SEND.to:SetText(order.name)
    MAIL_SEND.subject:SetText(Subject(order))
    MAIL_SEND.body:SetText(body)
    if mailing then
        mailing.subject, mailing.body = MAIL_SEND.subject:GetText(), MAIL_SEND.body:GetText()
    end
    if cod > 0 then AskCOD(cod) end
end

local function OpenMail(order, asCOD)
    local function Go()
        MAIL_SEND:ComposeMailTo(order.name)
        SCENE_MANAGER:CallWhen("mailSend", SCENE_SHOWN, function() FillMail(order, asCOD) end)
    end
    -- a mail the player was writing, or one of ours they changed, is only replaced when they say so
    local subject, body = MAIL_SEND.subject:GetText(), MAIL_SEND.body:GetText()
    local ours = mailing and subject == mailing.subject and body == mailing.body
    if not ours and (subject ~= "" or body ~= "") then
        QOL.Theme.Confirm(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ORDER),
            GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_REPLACE),
            GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_REPLACE_YES), Go)
        return
    end
    Go()
end

local function Label(name, parent, font, color)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(QOL.Theme.Font(font))
    label:SetColor(color:UnpackRGBA())
    return label
end

-- A list of pieces with links to click. An order can have 30 pieces and more, so it scrolls.
-- The caller anchors .scroll.
local function PieceList(name, page, font)
    local T = QOL.Theme
    local scroll = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Scroll", page, "ZO_ScrollContainer")
    local child = scroll:GetNamedChild("ScrollChild")
    local label = Label(name, child, font, T.TEXT)
    label:SetAnchor(TOPLEFT, child, TOPLEFT, 0, 0)
    label:SetWidth(W - 64)   -- leaves room for the scroll bar
    label:SetMouseEnabled(true)
    label:SetLinkEnabled(true)
    label:SetHandler("OnLinkMouseUp", function(_, _, link, button)
        ZO_LinkHandler_OnLinkMouseUp(link, button, label)
    end)
    label.scroll = scroll
    return label
end

-- The Accepted orders tab
local ROW_H = 28
local COLUMNS = {
    { key = "name", width = 210, text = SI_FURYSQUALITYOFLIFE_CRAFT_COL_FOR },
    { key = "level", width = 70, text = SI_FURYSQUALITYOFLIFE_CRAFT_COL_LEVEL },
    { key = "made", width = 100, text = SI_FURYSQUALITYOFLIFE_CRAFT_COL_MADE },
    { key = "tip", width = 90, text = SI_FURYSQUALITYOFLIFE_CRAFT_COL_TIP },
    { key = "time", width = 105, text = SI_FURYSQUALITYOFLIFE_CRAFT_COL_ACCEPTED },
    { key = "status", width = 115, text = SI_FURYSQUALITYOFLIFE_CRAFT_COL_STATUS },
}

-- What a row shows: the order, the slots of its finished pieces, and its cells.
local function RowData(order, mine)
    local T = QOL.Theme
    local sent, inBag, total = SentCount(order), 0, #order.links
    for _ in pairs(mine) do inBag = inBag + 1 end
    local status, color
    if order.done then
        status, color = SI_FURYSQUALITYOFLIFE_CRAFT_DONE, T.MUTED
    elseif sent + inBag == total then
        status, color = SI_FURYSQUALITYOFLIFE_CRAFT_READY, T.GOOD
    elseif sent > 0 then
        status, color = SI_FURYSQUALITYOFLIFE_CRAFT_PART_SENT, T.BLUE
    else
        status, color = SI_FURYSQUALITYOFLIFE_CRAFT_MAKING, T.WARN
    end
    return { order = order, mine = mine, made = sent + inBag, color = color, cells = {
        name = order.name, level = order.level, tip = LibFury.Num(order.tip), time = T.Date(order.time),
        made = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_N_OF_N), sent + inBag, total),
        status = GetString(status) } }
end

local function SortValue(row, key)
    local order = row.order
    if key == "made" then return row.cells.made, row.made end
    if key == "tip" then return row.cells.tip, order.tip end
    if key == "time" then return row.cells.time, order.time end
    if key == "level" then
        -- champion levels after the plain ones
        local cp = string.match(order.level, "^CP(%d+)$")
        return order.level, cp and 1000 + tonumber(cp) or tonumber(order.level)
    end
    return row.cells[key]
end

local function SearchWords(row)
    local words = { row.order.name, row.cells.status }
    for _, link in ipairs(row.order.links) do words[#words + 1] = PieceWords(link) end
    return table.concat(words, " ")
end

local function Remove(order)
    QOL.Theme.Confirm(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_REMOVE),
        zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_REMOVE_ASK), order.name),
        GetString(SI_FURYSQUALITYOFLIFE_CRAFT_REMOVE), function()
            local orders = Orders()
            for i, other in ipairs(orders) do
                if other == order then
                    table.remove(orders, i)
                    break
                end
            end
            if mailing and mailing.order == order then StopWaiting() end
            if win.picked == order then win.picked = nil end
            ShowOrders()
        end, nil, "danger")
end

local function Pick(order)
    win.picked = order
    ShowOrders()
    ZO_Scroll_ResetToTop(win.pieces.scroll)
end

-- Marks an order done. Pieces that are neither mailed nor in the backpack are named first,
--  with a word when one is in the bank.
local function MarkDone(order)
    local function Close()
        order.done = true
        ShowOrders()
    end
    local mine, lines, bank = ShareOut(order)[order], {}, nil
    for i, link in ipairs(order.links) do
        if not order.sent[i] and not mine[i] then
            bank = bank or CraftedIn(BAG_BANK, BAG_SUBSCRIBER_BANK)
            local text = i .. ". " .. PieceWords(link)
            if TakeMatch(bank, link) then
                text = text .. " (" .. GetString(SI_FURYSQUALITYOFLIFE_CRAFT_IN_BANK) .. ")"
            end
            lines[#lines + 1] = text
        end
    end
    if #lines == 0 then
        Close()
        return
    end
    if #lines > MAX_MISSING then   -- the pop-up must fit on the screen
        local more = #lines - MAX_MISSING
        for i = #lines, MAX_MISSING + 1, -1 do lines[i] = nil end
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_HE_AND_MORE), more)
    end
    QOL.Theme.Confirm(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MISSING),
        zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MISSING_TEXT), order.name) .. "\n\n" .. table.concat(lines, "\n"),
        GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MARK_DONE), Close)
end

local function RowMenu(row)
    local order = row.data.order
    ClearMenu()
    if not order.done then
        AddMenuItem(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_TO), order.name),
            function() OpenMail(order, false) end)
        if CraftCOD.Offered(order, SentCount(order)) then
            AddMenuItem(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAIL_COD), function() OpenMail(order, true) end)
        end
    end
    AddMenuItem(GetString(order.done and SI_FURYSQUALITYOFLIFE_CRAFT_MARK_OPEN or SI_FURYSQUALITYOFLIFE_CRAFT_MARK_DONE),
        function()
            if not order.done then
                MarkDone(order)
                return
            end
            order.done = false
            Glyphs.Watch()
            ShowOrders()
        end)
    AddMenuItem(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_SHOW_PIECES), function() Pick(order) end)
    if Ready() and not order.done then
        AddMenuItem(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_AGAIN), function() Queue(order) end)
    end
    AddMenuItem(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_REMOVE), function() Remove(order) end)
    ShowMenu(row.control)
end

local function MakeRow(index)
    local T = QOL.Theme
    local name = NAME .. "Row" .. index
    local control = WINDOW_MANAGER:CreateControl(name, win.child, CT_CONTROL)
    control:SetDimensions(W - 60, ROW_H)
    control:SetAnchor(TOPLEFT, win.child, TOPLEFT, 0, (index - 1) * ROW_H)
    control:SetMouseEnabled(true)
    local light = T.Rect(name .. "Highlight", control, T.VIOLET, DL_BACKGROUND, 1)
    light:SetAnchorFill(control)
    light:SetHidden(true)
    local row = { control = control, light = light, cells = {} }
    local x = 6
    for _, column in ipairs(COLUMNS) do
        local cell = Label(name .. column.key, control, T.FONT_BODY, T.TEXT)
        cell:SetDimensions(column.width - 6, ROW_H)
        cell:SetAnchor(TOPLEFT, control, TOPLEFT, x, 0)
        cell:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        cell:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        cell:SetMaxLineCount(1)
        row.cells[column.key] = cell
        x = x + column.width
    end
    T.Tip(control, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ROW_TIP))
    control:SetHandler("OnMouseUp", function(_, button, upInside)
        if not upInside then return end
        T.HideTip()
        if button == MOUSE_BUTTON_INDEX_RIGHT then RowMenu(row) else Pick(row.data.order) end
    end)
    win.rows[index] = row
    return row
end

local function FillRow(row, data)
    row.data = data
    for key, cell in pairs(row.cells) do cell:SetText(data.cells[key]) end
    row.cells.status:SetColor(data.color:UnpackRGBA())
    row.light:SetHidden(data.order ~= win.picked)
    row.light:SetAlpha(0.25)
    row.control:SetHidden(false)
end

-- Under the list: the pieces of the order you clicked, each with where it stands.
local function FillPieces(row)
    local T = QOL.Theme
    if not row then
        win.piecesHead:SetText(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_PICK_ONE))
        win.pieces:SetText("")
        return
    end
    local order, lines = row.order, {}
    win.piecesHead:SetText(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_PIECES_OF), order.name))
    for i, link in ipairs(order.links) do
        local state = T.WARN:Colorize(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_P_TO_MAKE))
        if order.sent[i] then
            state = T.BLUE:Colorize(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_P_MAILED))
        elseif row.mine[i] then
            state = T.GOOD:Colorize(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_P_IN_BAG))
        elseif order.done then
            state = T.MUTED:Colorize(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_DONE))
        end
        lines[i] = i .. ". " .. Line({ link = link }) .. "  ·  " .. state
    end
    win.pieces:SetText(table.concat(lines, "\n"))
end

local function Heads()
    local sv, T = QOL.SV(), QOL.Theme
    for _, column in ipairs(COLUMNS) do
        win.heads[column.key]:SetText(T.HeadText(GetString(column.text), sv.craftSort == column.key, sv.craftDown))
    end
end

function ShowOrders()
    local sv, T = QOL.SV(), QOL.Theme
    TabTexts()
    Heads()
    T.SetDrop(win.view, { prefix = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_VIEW) .. " ", value = sv.craftView,
        choices = {
            { id = "all", label = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_VIEW_ALL) },
            { id = "done", label = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_DONE) },
            { id = "open", label = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_VIEW_OPEN) },
        },
        tip = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_VIEW_TIP),
        onPick = function(value)
            QOL.SV().craftView = value
            ShowOrders()
        end })
    local shares, list, picked = ShareOut(), {}, nil
    for _, order in ipairs(Orders()) do
        local row = RowData(order, shares[order])
        if order == win.picked then picked = row end
        if sv.craftView == "all" or (sv.craftView == "done") == (order.done == true) then
            list[#list + 1] = row
        end
    end
    list = T.SearchRows(list, win.search:GetSearch(), SearchWords)
    list = T.SortRows(list, function(row) return SortValue(row, sv.craftSort) end, sv.craftDown)
    for i, data in ipairs(list) do FillRow(win.rows[i] or MakeRow(i), data) end
    for i = #list + 1, #win.rows do win.rows[i].control:SetHidden(true) end
    win.child:SetHeight(#list * ROW_H)
    win.empty:SetHidden(#list > 0)
    win.empty:SetText(GetString(#Orders() == 0 and SI_FURYSQUALITYOFLIFE_CRAFT_NONE_YET or SI_FURYSQUALITYOFLIFE_CRAFT_NONE_HERE))
    FillPieces(picked)
end

local function SortBy(key)
    local sv = QOL.SV()
    if sv.craftSort == key then
        sv.craftDown = not sv.craftDown
    else
        sv.craftSort, sv.craftDown = key, false
    end
    ShowOrders()
end

local function MakeOrdersPage(page)
    local T = QOL.Theme
    win.rows, win.heads = {}, {}
    win.view = T.DropDown(NAME .. "View", page)
    win.view:SetAnchor(TOPLEFT, page, TOPLEFT, 0, 0)
    win.search = T.SearchBox(NAME .. "Search", page, 250, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_SEARCH),
        function() ShowOrders() end)
    win.search:SetAnchor(TOPRIGHT, page, TOPRIGHT, 0, 0)
    local x = 6
    for _, column in ipairs(COLUMNS) do
        local key = column.key
        local head = LibFury.Make(NAME .. "Head" .. key, page, "Button", { OnClicked = function() SortBy(key) end })
        head:SetFont(T.Font(T.FONT_SMALL))
        head:SetNormalFontColor(T.SUB:UnpackRGBA())
        head:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
        head:SetDimensions(column.width - 6, 24)
        head:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        head:SetAnchor(TOPLEFT, page, TOPLEFT, x, 40)
        T.Tip(head, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_SORT_TIP))
        win.heads[key] = head
        x = x + column.width
    end
    local scroll = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Scroll", page, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, page, TOPLEFT, 0, 66)
    scroll:SetAnchor(TOPRIGHT, page, TOPRIGHT, 0, 66)
    scroll:SetHeight(ROW_H * 8)
    win.child = scroll:GetNamedChild("ScrollChild")
    win.empty = Label(NAME .. "Empty", page, T.FONT_BODY, T.MUTED)
    win.empty:SetAnchor(TOPLEFT, page, TOPLEFT, 6, 74)
    win.empty:SetAnchor(TOPRIGHT, page, TOPRIGHT, -6, 74)
    win.piecesHead = Label(NAME .. "PiecesHead", page, T.FONT_BODY, T.WARN)
    win.piecesHead:SetAnchor(TOPLEFT, scroll, BOTTOMLEFT, 6, 10)
    win.pieces = PieceList(NAME .. "Pieces", page, T.FONT_SMALL)
    win.pieces.scroll:SetAnchor(TOPLEFT, win.piecesHead, BOTTOMLEFT, 0, 6)
    win.pieces.scroll:SetAnchor(BOTTOMRIGHT, page, BOTTOMRIGHT, 0, 0)
end

-- The window
local function ShowTab(key)
    for name, tab in pairs(win.tabs) do
        QOL.Theme.TabActive(tab.button, name == key)
        tab.control:SetHidden(name ~= key)
    end
    win.tab = key
    if key == "orders" then
        win.box:LoseFocus()
        ShowOrders()
    else
        Refresh()
    end
end

local function MakeTabs(top)
    local T = QOL.Theme
    local bar = WINDOW_MANAGER:CreateControl(NAME .. "Tabs", top, CT_CONTROL)
    bar:SetAnchor(TOPLEFT, top, TOPLEFT, 20, 54)
    bar:SetAnchor(TOPRIGHT, top, TOPRIGHT, -20, 54)
    bar:SetHeight(32)
    win.tabs = {}
    local last
    for _, key in ipairs({ "new", "orders" }) do
        local button = T.Tab(NAME .. "Tab" .. key, bar, { OnClicked = function() ShowTab(key) end })
        button:SetHeight(32)
        if last then
            button:SetAnchor(LEFT, last, RIGHT, 4, 0)
        else
            button:SetAnchor(LEFT, bar, LEFT, 0, 0)
        end
        last = button
        local control = WINDOW_MANAGER:CreateControl(NAME .. "Page" .. key, top, CT_CONTROL)
        control:SetAnchor(TOPLEFT, top, TOPLEFT, 16, 98)
        control:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, -16, -16)
        win.tabs[key] = { button = button, control = control }
    end
    T.TabLine(NAME .. "TabLine", bar)
    local first = win.tabs.new.button
    first:SetText(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_TAB_NEW))
    first:SetWidth(first:GetLabelControl():GetTextWidth() + 28)
    TabTexts()
    T.Tip(first, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_HINT))
    T.Tip(win.tabs.orders.button, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_TAB_ORDERS_TIP))
end

local function MakeNewPage(page)
    local T = QOL.Theme
    local hint = Label(NAME .. "Hint", page, T.FONT_SMALL, T.MUTED)
    hint:SetAnchor(TOPLEFT, page, TOPLEFT, 4, 0)
    hint:SetAnchor(TOPRIGHT, page, TOPRIGHT, -4, 0)
    hint:SetText(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_HINT))

    local boxBg = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "BoxBg", page, "ZO_MultiLineEditBackdrop_Keyboard")
    boxBg:SetAnchor(TOPLEFT, page, TOPLEFT, 0, 26)
    boxBg:SetAnchor(TOPRIGHT, page, TOPRIGHT, 0, 26)
    boxBg:SetHeight(110)
    local box = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Box", boxBg, "ZO_DefaultEditMultiLineForBackdrop")
    box:SetFont(T.Font(T.FONT_SMALL))
    box:SetMultiLine(true)
    box:SetNewLineEnabled(true)
    box:SetMaxInputChars(5000)
    box:SetHandler("OnTextChanged", function() Refresh() end)
    T.SkinEdit(boxBg, box)
    win.box = box

    win.who = Label(NAME .. "Who", page, T.FONT_BODY, T.WARN)
    win.who:SetAnchor(TOPLEFT, boxBg, BOTTOMLEFT, 4, 12)
    win.who:SetAnchor(TOPRIGHT, boxBg, BOTTOMRIGHT, -4, 12)

    win.list = PieceList(NAME .. "List", page, T.FONT_BODY)
    win.list.scroll:SetAnchor(TOPLEFT, win.who, BOTTOMLEFT, 0, 10)
    win.list.scroll:SetAnchor(BOTTOMRIGHT, page, BOTTOMRIGHT, 0, -46)   -- ends above the buttons

    win.add = T.Button(NAME .. "Add", page, zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ADD), 0), Add,
        GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ADD_TIP))
    win.add:SetAnchor(BOTTOMLEFT, page, BOTTOMLEFT, 4, 0)
    local clear = T.Button(NAME .. "Clear", page, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_CLEAR), function()
        win.box:SetText("")
    end, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_CLEAR_TIP))
    clear:SetAnchor(LEFT, win.add, RIGHT, 10, 0)
end

local function Make()
    if win then return end
    local T = QOL.Theme
    win = {}
    local top = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    win.top = top
    top:SetDimensions(W, H)
    top:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    top:SetMouseEnabled(true)
    top:SetMovable(true)
    top:SetClampedToScreen(true)
    top:SetHidden(true)
    WINDOW_MANAGER:CreateControl(NAME .. "Bg", top, CT_BACKDROP):SetAnchorFill(top)
    local title = Label(NAME .. "Title", top, T.FONT_TITLE, T.TEXT)
    title:SetAnchor(TOPLEFT, top, TOPLEFT, 20, 12)
    local close = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Close", top, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, top, TOPRIGHT, -12, 12)
    close:SetHandler("OnClicked", function() SCENE_MANAGER:Hide(SCENE) end)
    T.CloseTip(close)
    T.Window(top)
    T.SetTitle(top, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ORDER), QOL.version)
    T.NotMain(top)
    T.TitleIcons(top, close)

    MakeTabs(top)
    MakeNewPage(win.tabs.new.control)
    MakeOrdersPage(win.tabs.orders.control)

    local fragment = ZO_SimpleSceneFragment:New(top)
    fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            ShowTab(win.tab or "new")
        elseif newState == SCENE_FRAGMENT_HIDDEN then
            win.box:LoseFocus()
            T.HideTip()
        end
    end)
    local scene = ZO_Scene:New(SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    scene:AddFragment(fragment)
end

function QOL.ToggleCraftOrder()
    Make()
    if SCENE_MANAGER:IsShowing(SCENE) then
        SCENE_MANAGER:Hide(SCENE)
    else
        SCENE_MANAGER:Show(SCENE)
        if win.tab ~= "orders" then win.box:TakeFocus() end
    end
end

function QOL.InitCraftOrder()
    QOL.Theme.Slash(function() QOL.ToggleCraftOrder() end, "/fcraftorder")
    Glyphs.Watch()
end
