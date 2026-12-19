# Elder Almanac — ESO Account Cataloger & Accomplishments Ledger

An Elder Scrolls Online (ESO) Lua Addon and native Windows `.NET Framework 4.8` WPF desktop client (**`ElderAlmanac.exe`**) that catalogs your account-wide characters, builds, skill lines, Armory slots, companions, inventories, banks, craft bag, house storage chests, placed house furnishings & slot budgets, guild banks, guild store listings, surveys & treasure maps, trait research, motifs, recipes, Scribing grimoires & scripts, champion points, set collections (stickerbook + bonuses), zone completion & Cadwell's Almanac, lorebooks, antiquities codex, achievements & titles, Endeavors, Golden Pursuits, Daily Login calendar, Infinite Archive, Season Tomes, and inbox mail — all inside a dark Obsidian & Brass desktop companion with live SavedVariables watching and Tamriel Trade Centre market pricing.

---

## Installation (ESOUI / Minion or Manual)

Install via **Minion**, or extract the `AccountCataloger/` folder from the release `.zip` into your ESO live add-ons directory:

```text
Documents\Elder Scrolls Online\live\AddOns\AccountCataloger\
├── AccountCataloger.txt
├── AccountCataloger.lua
├── README.md
├── CHANGELOG.md
├── LICENSE
└── Client\
    └── ElderAlmanac.exe
```

### Launching Elder Almanac
1. In Elder Scrolls Online, play normally or type `/catalog` in chat, then log out or type `/reloadui` so ESO flushes `SavedVariables\AccountCataloger.lua` to disk.
2. Double-click **`Client\ElderAlmanac.exe`** (uses built-in Windows `.NET Framework 4.8` — zero Python, zero browser server, zero extra DLL installation required).
3. Elder Almanac automatically discovers `Documents\Elder Scrolls Online\live\SavedVariables\AccountCataloger.lua` (including OneDrive Documents redirection), loads local Tamriel Trade Centre prices if installed, and watches the file live for updates whenever you run `/reloadui`.

---

## Key Features

- **Native Desktop Workspace (25 Views):** Clean Obsidian & Brass WPF workspace with grouped navigation (`Account Summary`, `Accomplishments Ledger`, `Season Tomes`, `Activities & Login`, `Characters & Builds`, `All Inventory`, `Craft Bag`, `Guild Banks`, `Guild Stores`, `Furnishings`, `Surveys & Maps`, `Recipes & Plans`, `Styles & Motifs`, `Trait Research`, `Set Collections`, `Scribing & Skills`, `Houses`, `Mounts`, `Non-Combat Pets`, `Collectibles`, `Companions`, `Zone Completion`, `Lorebooks & Eidetic`, `Antiquities`, `Achievements & Titles`).
- **Placed Furnishings & House Slot Budgets:** Automatically scans placed furniture and slot caps (`Traditional`, `Special`, `Collectible`) whenever you visit an owned house (`Furnishings -> Storage | Placed in Houses | All` plus per-house budget cards & Lightbox breakdowns).
- **World, Zone Guide & Surveys/Maps Atlas:** High-water Zone Completion across characters (Story, Wayshrines, Delves, Public Dungeons, World Events, Bosses, **Skyshards per zone**) plus **Cadwell's Almanac** (Silver & Gold), and a Zone-grouped **Surveys & Maps** atlas across all storage.
- **Companions, Armory Builds, Skill Lines & Scribing:** Full unlocked Companions roster (level/XP/rapport history), saved Armory loadouts, all Character Skill Lines, plus **Scribing Grimoires & Scripts** unlock tracking.
- **Activities, Daily Login, Cyrodiil Tiers, Infinite Archive & Mailbox:** Dedicated **Activities & Login** hub for Daily/Weekly Endeavors, Golden Pursuits, Daily Login Calendar, Infinite Archive (`Archival Fortunes`), and per-character Inbox Mail (attached gold/COD/expiration warnings), alongside Cyrodiil Campaign Reward Tiers (`Tier 1/2/3`) & Enlightenment on Character sheets.
- **Season Tomes & Gold Coast Bazaar Tracking:** Tracks active Tamriel Tomes (`Free` vs `Premium` track rewards, base & bonus tiers, unlock costs, featured highlights, countdowns) alongside **Gold Coast Bazaar Trade Bars**, **Tome Points**, **Tome Tokens**, and **Challenge Rerolls**.
- **Guild Store Management:** Tracks joined guild kiosks, listing slot usage, active Trading House listings, estimated 93% net payout after the 7% house cut, expiration countdowns (`<48h` warnings), TTC market deltas (`Competitive` / `Underpriced` / `Overpriced`), and an **Unbound Sell Queue** with one-click TTC unit price copy.
- **Guild Bank Isolation:** Guild Bank gold and items are tracked separately and excluded from personal totals and valuation charts unless **Guild Banks** is toggled on.
- **Multi-Account Merge Safety:** Automatically caches the newest timestamped snapshot per `(Server, Account)` and sub-maps (characters, house chests, guild banks) under `%LocalAppData%\AccountCataloger\account_snapshots\`, blocking stale disk overwrites when switching or dual-boxing accounts, plus **Merge ▾** to import backup `.lua` files or reset the cache.
- **Hidden Items Drawer + Undo Toast:** Hide noisy entries from your active views and restore individual items or your entire hidden list anytime (isolated per account & server in `%LocalAppData%\AccountCataloger\prefs_*.json`).
- **Built-in TTC Market Sync:** Reads existing local TTC price tables, or click **Sync TTC** to download the latest NA/EU pricing automatically (`%LocalAppData%\AccountCataloger\ttc\`).
- **Responsive Galleries & Full-Artwork Lightbox:** Edge-to-edge gallery cards that adapt dynamically to window width across Furnishings, Styles & Motifs (with 14-chapter checklist matrix, Outfit Styles sub-mode, and status filters), Recipes & Plans (with Furnishing/Provisioning filters), Houses, Mounts (`Radiant Apex`, `Apex`, `Legendary`, `Standard`), Pets, Collectibles, and Antiquities, with a centered high-res Lightbox modal (`←` / `→` cycling, `Esc` close, UESP artwork hydration, and **Open UESP ↗**).
- **Full Unfiltered Exports:** Click **Export** to dump `eso_*.csv` tables (UTF-8 with BOM for direct Excel opening), export the current active tab, or export the complete raw **`eso_account_catalog.json`** (always including full vault data regardless of UI filter toggles).

---

## Building from Source (Windows)

Requires the .NET SDK (builds `net48` WPF & xUnit tests using `Microsoft.NETFramework.ReferenceAssemblies.net48`):

```powershell
pwsh -File AccountCataloger/build_release.ps1
```

Outputs `AccountCataloger\Client\ElderAlmanac.exe` and `AccountCataloger\dist\AccountCataloger-2.2.2.zip`.
