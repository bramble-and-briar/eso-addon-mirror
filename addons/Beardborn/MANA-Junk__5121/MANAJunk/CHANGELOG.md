# Changelog

## 1.1.1
- Category "Raw Materials (other)" renamed to "Style Materials: raw": the game uses this item type for raw style materials (e.g. Malachite Shard, Viridian Dust) that are refined into style materials. Existing rules are kept.

## 1.1.0
- Lower-tier materials are now counted from the character's crafting skill (Metalworking / Tailoring / Woodworking / Engraver passive) instead of the highest material in the inventory and bank: materials of your current tier and above are never junk. "/manajunk materials" shows the skill rank.
- "Ornate" and "Treasures" checkboxes are replaced by one: "Everything with the gold pouch icon" — every item the game marks as meant for selling, incl. monster trophies and rare fish. If both old checkboxes were off, the new one is off too.
- New option "Only the picked-up item" (on by default): on pickup only the new item is checked; items already in the inventory (e.g. ones you unmarked yourself) are never marked again. New rules no longer sweep the inventory automatically in this mode — use "Scan now".
- New section "Never junk" (all on by default): Intricate items, items with unresearched traits, bound and Crown items (items with the gold pouch icon, e.g. bound rare fish, are still junked).
- Rings and necklaces have an own category "Jewelry (rings, necklaces)" instead of falling under "Armor". Existing "Armor" rules no longer apply to jewelry.
- Clothier material categories renamed for clarity: "Clothier: Raw Cloth & Hides", "Clothier: Cloth & Leather", "Clothier: Tannins".
- Items received at a crafting station (refining, deconstruction, crafting) are not treated as pickups.

## 1.0.2
- Code cleanup: removed defensive pcall wrappers around game and FCO ItemSaver calls.
- Language files use a local reference to the add-on table.

## 1.0.1
- FCO ItemSaver: uses its junk/sell protection API instead of the generic lock check; new setting "Respect FCO ItemSaver protection".
- Manifest: minimum versions for required libraries (LibAddonMenu-2.0>=43, LibCustomMenu>=730).
- Settings are now saved per server (EU/NA); existing settings are copied to every server automatically.
- AI disclosure and credits added.

## 1.0.0 — first public release
- Marks items as junk on pickup and via "Scan now".
- Filters: Ornate gear, treasures, trash, known recipes, lower-tier crafting materials, food/drinks and potions/poisons (except player-crafted and Crown).
- Item and category rules: keep N stacks in the inventory, the rest goes to junk.
- Junk sale window at merchants with a full list sorted by quality and value, sells only after confirmation.
- Never touches locked (game lock / FCO ItemSaver) or stolen items; pickups are ignored while a store, bank or trade window is open.
- English and Russian localization.
