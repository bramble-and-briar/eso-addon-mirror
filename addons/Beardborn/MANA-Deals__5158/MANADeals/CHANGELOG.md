# Changelog

## 1.1.1
- The eye icon texture is now DXT5-compressed (smaller file, same look).

## 1.1.0
- Watched items: every guild trader listing of an item with your rule gets an eye icon before its name, with or without a discount.
- "Reset to defaults" button in the settings (general settings only, item rules are kept).
- Text in the Deal column is white for readability on the highlight.
- Trader item tooltip shows the deal (−X% · −Y gold) for every highlighted listing (the TTC price itself is left to TTC's own tooltip line).
- Item tooltip shows the rule and how the listing compares with the rule's limit (passes / N% too expensive).
- New option "Mark watched items in inventory and bank" (off by default): the same eye and tooltip in inventory and bank.
- Discounts are shown in an own "Deal" column at the right edge of the results (percent only, in a larger font; the gold saving is in the item tooltip) (the item name and price columns are a bit narrower). Option "Separate Deal column" (on by default); off restores the old label under the price.

## 1.0.0 — first release
- Guild trader search results cheaper than the Tamriel Trade Centre price are highlighted, with a "−X% · −Y gold" label.
- A listing is a deal if it is cheaper by a percent OR saves a gold amount for the whole listing (both thresholds can be turned off).
- Compare with the TTC suggested price, average price or average sale price; minimum number of TTC entries.
- Item rules (right-click → "Deals: rule for this item"): own thresholds, target price per unit, "never mark".
- Optional chat summary after each search, optional "no TTC data" label, highlight color.
- English and Russian localization.
