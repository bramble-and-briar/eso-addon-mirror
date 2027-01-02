-- Crafting order: mailing the finished pieces, with the tip or as COD. See CraftOrder.lua.

local QOL = FurysQualityOfLife
local CraftCOD = QOL.CraftCOD
local I = QOL.orderInner
local NAME, SentCount, ShareOut = I.NAME, I.SentCount, I.ShareOut

-- Mailing an order
-- I.mailing: the mail that waits for Send: { order, items = { { piece, id } }, subject, body, cod }
-- where an attached piece can be when it was not mailed after all
local MY_BAGS = { BAG_BACKPACK, BAG_WORN, BAG_BANK, BAG_SUBSCRIBER_BANK }

local FillMail

local function PieceWords(link)
    local words = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link))
    local trait = GetItemLinkTraitInfo(link)
    if trait ~= ITEM_TRAIT_TYPE_NONE then
        words = words .. ", " .. GetString("SI_ITEMTRAITTYPE", trait)
    end
    return words
end

local function StopWaiting()
    I.mailing = nil
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Mail", EVENT_MAIL_SEND_SUCCESS)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Mail", EVENT_MAIL_COD_CHANGED)
end

-- Fills in the COD of the waiting mail. The crafter may type another amount; sending empties the
-- field, so only amounts above 0 are taken over.
local function AskCOD(gold)
    I.mailing.cod = gold
    MAIL_SEND:SetCoDMode()
    QueueCOD(gold)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Mail", EVENT_MAIL_COD_CHANGED, function(_, typed)
        if typed > 0 then I.mailing.cod = typed end
    end)
end

-- After a mail went out: the attached pieces you no longer have are the ones that were mailed.
-- (The crafter may have taken some off again, or sent another mail first.)
local function AfterSend()
    if not I.mailing then return end
    local order, mine, gone = I.mailing.order, {}, 0
    for _, bag in ipairs(MY_BAGS) do
        for slot in ZO_IterateBagSlots(bag) do
            local id = GetItemUniqueId(bag, slot)
            if id then mine[Id64ToString(id)] = true end
        end
    end
    for _, item in ipairs(I.mailing.items) do
        if not mine[item.id] then
            order.sent[item.piece] = true
            gone = gone + 1
        end
    end
    if gone == 0 then return end   -- some other mail: ours still waits
    local cod = I.mailing.cod
    StopWaiting()
    if cod then order.cod = (order.cod or 0) + cod end
    order.mails = (order.mails or 0) + 1
    local sent = SentCount(order)
    if sent == #order.links then order.done = true end
    I.OrdersChanged()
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
        I.mailing = { order = order, items = items }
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
    if refused > 0 then
        QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_REFUSED), refused))
    end
    MAIL_SEND.to:SetText(order.name)
    MAIL_SEND.subject:SetText(Subject(order))
    MAIL_SEND.body:SetText(body)
    if I.mailing then
        I.mailing.subject, I.mailing.body = MAIL_SEND.subject:GetText(), MAIL_SEND.body:GetText()
    end
    if cod > 0 then AskCOD(cod) end
end

local function OpenMail(order, asCOD)
    -- The mail closes the station, and a moment later "Order ready" would ask the same again.
    order.told = true
    I.CloseAsk()
    local function Go()
        MAIL_SEND:ComposeMailTo(order.name)
        SCENE_MANAGER:CallWhen("mailSend", SCENE_SHOWN, function() FillMail(order, asCOD) end)
    end
    -- a mail the player was writing, or one of ours they changed, is only replaced when they say so
    local subject, body = MAIL_SEND.subject:GetText(), MAIL_SEND.body:GetText()
    local ours = I.mailing and subject == I.mailing.subject and body == I.mailing.body
    if not ours and (subject ~= "" or body ~= "") then
        I.AskReplace(asCOD, Go)
        return
    end
    Go()
end

I.PieceWords, I.StopWaiting, I.OpenMail = PieceWords, StopWaiting, OpenMail
