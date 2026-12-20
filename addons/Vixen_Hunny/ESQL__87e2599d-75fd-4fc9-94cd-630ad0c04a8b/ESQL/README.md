# ESQL

An in-game SQL window for Elder Scrolls Online, built on [LibESQL](../LibESQL/README.md). Look up any ability id, find sets by their bonus text, list your buffs, count your collectibles, and keep notes and lists of your own in saved tables. It works on PC/Mac and console.

```sql
SELECT name, ability_id, line_name, morph FROM skills WHERE name LIKE '%whip%'
SELECT s.name, b.description FROM sets s JOIN set_bonuses b ON b.set_id = s.id WHERE b.description LIKE '%critical%'
SELECT unit, name, remaining_s FROM effects WHERE unit = 'player'
```

## Install

1. Copy the `ESQL` and `LibESQL` folders into `Documents/Elder Scrolls Online/live/AddOns/`.
2. For console, also install **LibHarvensAddonSettings**.
3. Enable both add-ons and `/reloadui`.

## Using it

**On PC**
- Type `/esql` to open the window, or bind a key in Controls > Keybindings > ESQL.
- Type a query and press Enter or **Run**. When you're not typing, the query is shown with **syntax highlighting**: keywords in blue, functions in yellow, table names in teal, text in green, numbers in orange, `?` in purple and comments in grey. While you type it shows as plain text. Turn it off with `/esql highlight off` or the console checkbox. You can also run SQL directly from chat: `/esql SELECT * FROM character`.
- The arrow keys step through your last 50 queries.
- Scroll the results with the **scroll bars** (rows on the right, columns along the bottom), with the mouse wheel, or with Shift+wheel for columns. Drag a bar's thumb, or click its track to jump a page. The `<` and `>` buttons also move across columns.
- Click a column header to sort by it. Hover a cell to see its full text, and click a row to print it to chat.
- Table and column names in the results are shown in **blue**, for example in `SHOW TABLES`, `DESCRIBE` and the `tables` and `columns` tables. Click one to put it into your query:
  - When the query box is empty or still holds `SHOW TABLES`, `DESCRIBE` or `HELP`, it becomes `SELECT * FROM <table>`, or `SELECT <column> FROM <table>` for a column.
  - Otherwise the name goes in where your cursor was, with spaces added as needed. For example, type `SELECT * FROM ` and click a table, or put the cursor after `SELECT name, ` and click a column.
- **Example** cycles through ready-made queries. **Tables** lists everything you can query, and **Help** shows the syntax.
- **New table** opens the Create Table dialog:
  - **Start from** fills in a template (Notes, Wishlist, Boss times, Shopping list).
  - Name the table, then give each column a name and pick its type from the dropdown: **TEXT** for words, **INT** for whole numbers, **REAL** for decimals, **BOOL** for true/false, or **ANY**.
  - **+ Add column** adds a row and **X** removes one. The line underneath shows the exact `CREATE TABLE`, or what needs fixing.
  - **Create** makes the table and puts a ready `INSERT` for it in the query box.
- **Copy** opens the results as text to copy into a spreadsheet or file:
  - **Blocks:** the export goes into the box as big blocks of up to 60,000 characters: every row, with the header (or the whole MySQL dump), and long cells kept in full. Most results are a single block. A block opens already selected: press **Ctrl+C**, then paste it into your file. For several blocks, use **Next >** and paste each one after the previous one, into the same file. **Select all (then Ctrl+C)** selects the block again. The game doesn't let add-ons put text on the clipboard themselves, so the Ctrl+C is yours.
  - Blocks have a size limit because the game freezes while it loads a very big text into a box (a few hundred KB can make the client stop responding). If a block takes the game more than about 0.7 seconds, ESQL halves the limit for next time and says so in chat. Set it yourself with `/esql copysize <characters>` (5,000 to 1,000,000).
  - The box shows only the first 60 lines, because the game draws garbage when a text box shows tens of thousands of characters. The copy still holds everything, and the line above the box says which rows and how much text that is.
  - **Packed CSV (small)** fits far more into one block: the whole result as CSV, compressed to about a third (often less) and written as text. 260 KB of CSV fits in one block. Paste it into `tools/qr_receiver.html` (in any browser, on PC or phone) under **Paste packed text** and press **Unpack**: you get the full .csv to **Copy all** or **Save**. A packed text pasted into Notepad on its own stays packed.
  - **Mode: blocks / Mode: pages** switches to the old small pages of about 6,000 characters (each ending at a whole row), with **< Prev** and **Next >**.
  - The format button cycles through **Tabs (spreadsheet)**, which pastes straight into separate columns; **Commas (CSV)**, for .csv files; **MySQL (.sql)**, a `CREATE TABLE` + `INSERT` dump; and **Packed CSV (small)**.
  - To save to a file without copying, use `/esql export <name>` and the tool below.
- **QR codes** shows the result as QR codes to scan with your phone. See [Save results to your phone](#save-results-to-your-phone-qr-codes).
- **A-** / **A+** change the text size, which is remembered.

**On console** (Settings > Addons > ESQL)
- **Edit SQL** opens the on-screen keyboard. Confirm to run the query.
- **Example queries** and **Browse a table** fill in a query for you.
- Use **Down / Up / Right / Left** to page through the results window, and **Print** to send the visible rows to chat.
- The **Syntax highlighting** checkbox (under Results) turns colouring on or off.
- Under **QR codes**, **Show / hide** shows the last result as QR codes to scan with your phone. The result becomes one CSV or JSON file, carried by codes that change by themselves every 2.5 seconds; change that with **Next code every**. See [Save results to your phone](#save-results-to-your-phone-qr-codes).
- **Create a table** makes a table without typing SQL:
  1. Pick a template under **Start from** (Notes, Wishlist, Boss times, Shopping list) or **Blank**, then change the **Table name**.
     - To add columns, type a name in **New column**, pick its **Type** from the dropdown (TEXT, INT, REAL, BOOL or ANY) and press **Add column**. **Remove last column** takes one off.
     - You can also type the **Columns** line yourself, for example `id INT, note TEXT, done BOOL`.
  2. The line below shows the exact `CREATE TABLE` that will run, or what needs fixing.
  3. Press **Create**.
  4. **Add a row** opens the keyboard with a ready `INSERT` for the new table: change the values and confirm. **View** shows what's in it.

## Other add-ons' saved data

ESQL can read other add-ons' SavedVariables as tables, on PC and on console. Their lists, such as saved fights, tracked items or settings for each character, become their own tables.

```sql
SELECT name, addon, tables FROM saved_variables
SELECT table_name, records FROM sv_tables ORDER BY records DESC
SELECT * FROM sv_consolemetrics_savedfights
```

- Table names in the results are clickable, as usual.
- These tables are read-only: other add-ons' data is never changed.
- Run `SCAN savedvariables` (on console, the **Rescan other add-ons' saved data** button) after installing or enabling add-ons.

## Your own tables

Your own tables are saved with your account and come back after a reload. Every table that comes with ESQL is read-only and can't be changed, dropped or replaced: only tables you create can be written to. Run `SELECT name, writable FROM tables` to see which ones those are.

```sql
CREATE TABLE IF NOT EXISTS notes (id INT, note TEXT, done BOOL)
INSERT INTO notes VALUES (1, 'Farm Kinras''s Wrath', FALSE), (2, 'Buy soul gems', FALSE)
UPDATE notes SET done = TRUE WHERE id = 2
DELETE FROM notes WHERE done
SELECT * FROM notes
DROP TABLE notes
```

- You can also save any query result as a table: `SELECT name, set_type INTO my_sets FROM sets WHERE name LIKE '%mother%'`.
- Give a table a `PRIMARY KEY` to keep one row per thing, then **upsert** into it: new rows are added and existing ones updated.
  ```sql
  CREATE TABLE best (boss TEXT PRIMARY KEY, secs REAL, tries INT)
  INSERT INTO best VALUES ('Zaan', 58, 1) ON CONFLICT DO UPDATE SET secs = MIN(secs, excluded.secs), tries = tries + 1
  UPSERT INTO best (boss, secs) VALUES ('Nirn', 47)
  ```
  In the **New table** dialog, the **Key** button on a column makes it part of the key. On console, add `PRIMARY KEY` after the type in the Columns line.
- `UPDATE` or `DELETE` without a `WHERE` changes every row of the table. ESQL asks first: press **Run** a second time to confirm.

## Commands (PC)

| Command | Does |
|---|---|
| `/esql` | Opens or closes the window |
| `/esql <sql>` | Runs a query |
| `/esql size 1.4` | Sets the text size (0.6 to 2.5) |
| `/esql highlight on` or `/esql highlight off` | Turns syntax highlighting of the query box and previews on or off |
| `/esql track on` or `/esql track off` | Turns on or off the recording of every buff and debuff id you see (`effects_seen`) |
| `/esql log on`, `/esql log off` or `/esql log clear` | Turns on, turns off or clears combat event recording (`combat_log`) |
| `/esql purge` | Removes anything left of the old ability / item id index from memory and saved data, and frees the memory now (this also happens at every load) |
| `/esql copysize <n>` | Sets the most characters in one Copy block (default 60000) |
| `/esql qr` or `/esql qr off` | Shows or hides the last result as QR codes |
| `/esql export <name>` | Saves the last result as export `<name>` (default `export`) in `SavedVariables/ESQL.lua`, written on logout or `/reloadui` |
| `/esql exports` or `/esql exports clear` | Lists your saved exports, or removes them all |
| `/esql reset` | Puts the window back in the middle of the screen |

`/sql` works too, if no other add-on uses it.

## Save results to your phone (QR codes)

Add-ons can't write files, and on console there is no clipboard and no SavedVariables to read on a PC. So ESQL can show a result as **QR codes**: point your phone at the screen and you get the **whole result as one CSV (or JSON) file**. This works on PC, Mac and console.

One QR code holds at most about 3 KB. So a bigger result is compressed (to about a third of its size, often less) and carried by several codes, which the phone page joins and unpacks back into the one file.

1. Run a query.
2. Open the QR codes:
   - on PC, the **QR codes** button or `/esql qr`
   - on console, Settings > Addons > ESQL > **QR codes** > **Show / hide**
3. Scan:
   - **One code** (small results): your phone's camera app reads it as text.
   - **Several codes:** open `tools/qr_receiver.html` on your phone, press **Start camera** and point it at the screen. The codes can come in any order, so you can start at any time. The page shows which ones it has. When it has them all:
     - **Copy all as CSV** (or **Copy all as JSON**) puts every row, with the header, on your phone's clipboard in one go, to paste into one file, a note, an email or a spreadsheet.
     - **Save .csv** (or **Save .json**) saves it as one file instead.
4. Settings, in the window or the console panel:
   - **Format:** CSV (for spreadsheets) or JSON.
   - **Size:** *Easy to scan* (up to 287 bytes per code), *Normal* (666), *Dense* (997) or *Very dense* (1,370). Denser codes mean fewer to scan, but need a steadier phone.
   - **Auto:** how long each code stays on screen: off, 1.5, 2.5 or 4 seconds. On console it starts at 2.5 seconds; on PC it's off, and you use **< Prev** / **Next >**.

Good to know:
- Colour codes, icons and link markup are removed from the text. Line breaks inside cells are kept.
- For example, 1,500 rows of six ability columns (73 KB of CSV) fits in 33 *Normal* codes, about a minute and a half at 2.5 seconds each. Fewer columns means fewer codes.
- The receiver page must be opened over `https://` to use the camera, for example from GitHub Pages. It loads its QR reader (jsQR) from a CDN. Opened as a file, use **Scan photos** instead: take pictures or screenshots of the codes and pick them all at once.
- Codes you've scanned are kept if the page reloads.

## Export to files: MySQL, CSV or JSON

Addons can't write files themselves: the game only saves SavedVariables, on `/reloadui` or logout. So you save results in the game, and a script on your PC turns them into files:
- **MySQL** (`.sql`, the default): a dump in phpMyAdmin's own format, with `utf8mb4`, InnoDB, and column types worked out from the data.
- **CSV:** one `.csv` per table, for Excel or Google Sheets.
- **JSON:** one `.json` file, for other tools.

1. In the game, run a query and save it: `/esql export sets`. Repeat for each result you want, with a different name each time. On console use **Export name** and **Export** in the settings panel.
2. Type `/reloadui` (or log out). Only then does the game write `SavedVariables/ESQL.lua`.
   - **This step needs the PC live or PTS client.** Clients with the console UI (`pccert`, and consoles themselves) keep addon data off your PC and never write these files. Run ESQL in the PTS or live client for this step, or use the Copy window's **MySQL (.sql)** format: Ctrl+C the whole dump and paste it into one `.sql` file.
3. On your PC, run the tool in `ESQL/tools`. It finds your SavedVariables by itself:
   ```bash
   python esql_to_mysql.py
   ```
   This writes `esql_dump.sql` with:
   - one table per export, named `esql_<name>`
   - every table you created in the game (`CREATE TABLE`, `SELECT ... INTO`), keeping their column types
4. In phpMyAdmin, pick or create a database, then **Import**, choose `esql_dump.sql`, and **Go**.

For CSV or JSON instead:
```bash
python esql_to_mysql.py -f csv
```
```bash
python esql_to_mysql.py -f json
```
- `-f csv` writes one `<table>.csv` per table into the folder `esql_csv`. The files are UTF-8, and they open in Excel with accents and symbols intact. Booleans are `true`/`false`, and `NULL` is an empty cell.
- `-f json` writes `esql_dump.json`. For each table it holds the `columns`, the `types` (for your own tables), and the `rows` as objects such as `{ "boss": "Zaan", "secs": 58 }`. `NULL` becomes `null`.

Options:
- `-o <file or folder>` sets where the output goes.
- `--database eso` adds `CREATE DATABASE` and `USE`.
- `--only esql_sets,notes` exports only those tables.
- `--clean` strips ESO colour codes, icons and link markup from the text.
- `--no-drop` leaves out `DROP TABLE IF EXISTS`.
- `--list` shows what would be exported without writing anything.
- `--sv-dir "<folder>"` uses a specific SavedVariables folder.

You need Python 3.7 or newer, and nothing else. The game ignores the `tools` folder. For a small result, the Copy window's **MySQL (.sql)** format gives the same SQL without leaving the game.

## Good to know

- There is no table of every ability id or item id: building those meant checking about a million ids, which consoles can't handle. Look up one id with `SELECT ABILITY_NAME(46340), ABILITY_DURATION(46340)` or `ITEM_NAME(id)`, or search player skills by name in `skills`.
- Text matching ignores case: `WHERE name = 'molten whip'` works.
- See the [LibESQL README](../LibESQL/README.md) for every table and SQL feature, and the [API Reference](../LibESQL/API%20Reference.md) for the full details.

## Credits

ESQL by **Vixen Hunny**: idea, design, direction and in-game testing.

## AI disclosure

ESQL was made with the help of AI. Most of the code, the tools and this documentation were written by Claude, an AI assistant made by Anthropic, under the author's direction. The author chose the features, reviewed the results and tests them in the game. If something doesn't work as described, please report it.

## License

MIT. See [LICENSE](LICENSE).
