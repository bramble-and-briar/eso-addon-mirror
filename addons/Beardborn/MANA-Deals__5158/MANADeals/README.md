# MANA Deals

An Elder Scrolls Online (PC) add-on by **Beardborn** that highlights guild trader listings cheaper than the Tamriel Trade Centre price.
Русская версия: [README.ru.md](README.ru.md)

## What it does

In the guild trader search results every listing is compared with its Tamriel Trade Centre price (per unit).
A listing is a **deal** if it is cheaper by **X percent** OR saves **Y gold for the whole listing** (price difference × stack size).
Deals get a colored background, and the **Deal** column at the right edge shows the discount (`−35%`).
The item tooltip shows the discount and the saving for the whole listing (`−35% · −50,000 gold`).
To make room, the item name and the price columns are a bit narrower. With the option off you get a small label under the price instead.

The gold threshold helps with expensive items: 5% of 1,000,000 is 50,000 gold.

After each search a short chat summary can show how many deals are on the page and the best one.

## Settings

| Setting | Default |
|---|---|
| Highlight deals | on |
| Compare with: TTC suggested price / average price / average sale price | suggested |
| Minimum TTC entries (fewer = price is not trusted) | 5 |
| Percent threshold | on, 20% |
| Gold threshold (for the whole listing) | off, 50,000 |
| Items without TTC data: do not mark / gray label | do not mark |
| Highlight color | green |
| Chat summary after a search | on |
| Mark watched items in inventory and bank | off |
| Separate "Deal" column | on |

The **Reset to defaults** button returns the general settings to these values (item rules are kept).

## Item rules

Right-click an item (inventory, bank or guild trader results) → **Deals: rule for this item**.
The rule gets the current general values; adjust it in the settings:

- own percent and gold thresholds;
- **target price per unit** — highlight if the price is not higher, whatever TTC says;
- **never mark** this item.

A rule has priority over the general thresholds. All conditions are combined with OR.

Items with a rule are **watched**: at the guild trader they always get an eye icon before the name, even without a discount.
The item tooltip shows the rule and how this listing compares with the rule's limit
(for example "12 gold per unit, limit 10 gold: 20% too expensive").
With the option **Mark watched items in inventory and bank** (off by default) the eye and the tooltip also appear in your inventory and bank.

## Commands

- `/manadeals` — turn highlighting on/off
- `/manadealssettings` — settings

## Notes

- Only the current results page is checked (the game sends results page by page).
- Gamepad mode is not supported yet.
- Prices are as fresh as your TTC price table — update it with the TTC client.
- Settings and rules are saved per server (EU/NA).

## Requirements

- LibAddonMenu-2.0 (r43+)
- LibCustomMenu (7.3.0+)
- Tamriel Trade Centre

## AI disclosure

The code and translations were written with the help of an AI assistant (Claude by Anthropic), based on my design and instructions. I test releases in game and maintain the add-on.

## License

MIT, see [LICENSE](LICENSE).
