IMPERIAL PRICE – README
=======================

INSTALLATION
------------
1. Copy the whole "ImperialPrice" folder to:
   Documents\Elder Scrolls Online\live\AddOns\
2. On the character select screen open Add-Ons, tick "Imperial Price"
   and "Allow out of date add-ons". Tamriel Trade Centre (TTC) must be enabled.
3. Log in. Keep your TTC prices up to date (with the TTC client) so prices stay fresh.


WHAT IT DOES
------------
* When you list an item at a guild trader, the add-on fills in the price for you:
  the "golden middle" of the TTC data: not too high, not too low.
* How the golden middle is calculated (per item):
    1. if TTC has both a suggested price and an average of real sales -> the middle of the two
    2. otherwise the middle of the TTC suggestion and the listing average
    3. otherwise just the TTC suggestion, the sales average or the listing average
  The price is never below the lowest or above the highest market price, and it's
  rounded to a "nice" number (e.g. 12,350 instead of 12,347).
* For stacks (e.g. 7x Dreugh Wax) the price is multiplied by the stack size.
* One line appears in chat: "Dreugh Wax x7: 66,150 gold (9,450 each)".
* If TTC has no data for an item, the price is left unchanged (chat tells you).
* Every item tooltip in your inventory gets an "Imperial price: ..." line, so you see
  the price before you even go to a trader.
* You can always change the price by hand before you confirm the listing.


COMMANDS
--------
/ipc on | off           automatic pricing on / off
/ipc adjust -5          sell 5% below the golden middle (sells faster)
/ipc adjust 10          10% above the golden middle
/ipc adjust 0           exactly the golden middle
/ipc chat on | off      chat line with the price
/ipc tooltip on | off   "Imperial price" line in item tooltips
/ipc check              TTC data for the last item you hovered
                        (everything TTC knows + the calculated golden middle)
/ipc help               lists all commands in chat

All of these can also be changed in Settings > Add-ons > Imperial Addons
(requires Imperial Settings and LibAddonMenu-2.0).


KNOWN LIMITS
------------
* Prices are only as good as your TTC data: update it regularly.
* Works with the default guild trader window. If you use AwesomeGuildStore or
  Master Merchant, they may also fill in prices: turn off their automatic price,
  or turn this add-on off with /ipc off.
