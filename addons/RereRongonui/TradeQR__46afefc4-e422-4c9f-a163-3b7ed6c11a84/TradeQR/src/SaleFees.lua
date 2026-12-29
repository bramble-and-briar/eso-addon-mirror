-- What the guild store keeps when an item is sold. The 1% listing fee is paid apart, when listing.
local SaleFees = ZO_InitializingObject:Subclass()

local GUILD_FEE_PERCENTAGE = 7

-- Net = what reaches the mail. Not price - sale.tax: the guild history only reports the share that goes to the
-- guild (10 on 300).
function SaleFees:GetNet(price)
    return price - math.floor(price * GUILD_FEE_PERCENTAGE / 100)
end

TradeQR.SaleFees = SaleFees
