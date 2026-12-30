-- Fury's Quality of Life - Crafting order: how the tip is split over the COD mails of an order.
-- order.cod = the part of the tip already asked as COD, nil until a COD mail went out.

local QOL = FurysQualityOfLife

QOL.CraftCOD = {}

-- What the next mail asks for, when `after` pieces of the order are mailed with it. Each piece carries
-- the same share and the last mail the rest, so the parts add up to the tip. A small tip leaves 1 gold
-- for each later mail.
function QOL.CraftCOD.Share(order, after)
    local asked = order.cod or 0
    local left = order.tip - asked
    local laterMails = math.ceil((#order.links - after) / MAIL_MAX_ATTACHED_ITEMS)
    if laterMails == 0 then return zo_max(0, left) end
    local share = zo_floor(order.tip * after / #order.links) - asked
    return zo_max(0, zo_min(left, zo_max(1, zo_min(share, left - laterMails))))
end

-- COD is offered before the first mail, and later only while the order's own COD mails go on.
function QOL.CraftCOD.Offered(order, sent)
    return order.tip > (order.cod or 0) and (order.cod ~= nil or sent == 0)
end
