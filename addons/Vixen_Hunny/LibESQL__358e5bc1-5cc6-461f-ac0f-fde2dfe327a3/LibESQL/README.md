# LibESQL

An Elder Scrolls Online library that lets add-ons query game data with SQL. It works on PC/Mac and on console (PS5/Xbox).

```lua
local res = LibESQL.Query("SELECT name, ability_id, line_name FROM skills WHERE name LIKE ?", { params = { "%whip%" } })
```

It has 50 built-in tables: skills and morphs, champion stars, scribing, live buffs and debuffs, every set with its bonuses and pieces, your inventory, achievements, collectibles, quests, zones, POIs, wayshrines, dungeons, the game's constants, strings and functions, and more. Other add-ons' SavedVariables become tables too. `SHOW TABLES` and `DESCRIBE <table>` list them all.

The **ESQL** add-on is the window and console panel built on this library. You don't need it to use LibESQL.

## Documentation

[API Reference](API%20Reference.md) (also as a searchable page: [API Reference.html](API%20Reference.html), generated with `python tools/make_api_html.py`) covers every function with its arguments, returns, and `nil`/`false` cases. It also covers the data structures, the full SQL dialect, every scalar function, performance notes, and all 50 built-in tables with every column.

There is no table of every ability id or item id: building those meant checking about a million ids, which consoles can't handle. Look up one id with `ABILITY_NAME(id)`, `ABILITY_DURATION(id)`, `ITEM_NAME(id)` and similar functions, or search player skills by name in `skills`.

## Examples

[LibESQL-Examples](../LibESQL-Examples/README.md) has ten ready-to-install example add-ons:
- query basics
- ability lookup
- set search
- buff watcher
- combat summary
- your own table
- your own function
- collection report
- saved data (a to-do list using CREATE TABLE, INSERT, UPDATE and DELETE)
- a console settings panel

## Install

Copy the `LibESQL` folder into `Documents/Elder Scrolls Online/live/AddOns/` and add it to your manifest:

```
## DependsOn: LibESQL>=10000
```

No other libraries are needed.

## Quick start

```lua
-- Rows as objects
for _, s in ipairs(LibESQL.Select("SELECT name, set_type FROM sets WHERE name LIKE ?", { "%mother%" })) do
    d(s.name .. " (" .. s.set_type .. ")")
end

-- One value
local n = LibESQL.Scalar("SELECT COUNT(*) FROM achievements WHERE completed")

-- Big queries in the background, spread over frames (no hitching)
LibESQL.QueryAsync("SELECT name, category FROM collectibles WHERE unlocked", function(res, err)
    if not res then d(err) return end
    d(#res.rows .. " collectibles")
end)
```

## Functions

| Function | Returns |
|---|---|
| `LibESQL.Query(sql, opts?)` | `result` or `nil, errorText`. Runs now. |
| `LibESQL.QueryAsync(sql, callback, opts?)` | A job handle. Later calls `callback(result)` or `callback(nil, errorText)`. |
| `LibESQL.Select(sql, params?)` | An array of row objects keyed by column name, or `nil, errorText`. |
| `LibESQL.Scalar(sql, params?)` | The first column of the first row, or `nil` (`nil, errorText` on error). |
| `LibESQL.ToObjects(result)` | The rows of a result as objects. |
| `LibESQL.Quote(value)` | The value as an SQL literal: `Kinras's` becomes `'Kinras''s'`, `nil` becomes `NULL`. |
| `LibESQL.Highlight(sql, colors?)` | The SQL with `\|c` colour markup for a label: keywords, functions, table names, strings, numbers, `?` and comments. It never fails on half-typed SQL. `colors` overrides the palette, for example `{ keyword = "FF8800", identifier = false }`. |
| `LibESQL.ToMySQL(result, tableName, opts?)` | A phpMyAdmin-style MySQL dump (`CREATE TABLE` + `INSERT`) of a query result. It also returns the dump as whole-statement blocks, for splitting into pages. |
| `LibESQL.ToCSV(result, opts?)` / `ToJSON(result, opts?)` | The result as CSV text (RFC 4180, header row) or JSON text (`{"columns": [...], "rows": [[...]]}`, or an array of objects with `objects = true`). `clean = true` removes ESO colour codes and links. |
| `LibESQL.QR.Encode(text, opts?)` | A QR code of the text, in pure Lua (works on console): `code.size`, `code:IsDark(x, y)`, or `nil, errorText` if it's too long. `LibESQL.QR.Rects(code)` gives the dark areas as few rectangles to draw, and `LibESQL.QR.Split(text, opts?)` carries long text in several numbered codes (with `compress = true`, packed first). |
| `LibESQL.Deflate(text)` | The text compressed as raw DEFLATE (RFC 1951), in pure Lua. Browsers, zlib and Python unpack it. |
| `LibESQL.Pack(text, format, name)` / `Base64(bytes, lineLength?)` | `Pack` gives a short text to copy: a `ESQL-PACKED` header line, then the DEFLATE of the text in base64. `ESQL/tools/qr_receiver.html` unpacks it. |
| `LibESQL.RescanSavedVariables(callback?)` | Finds other add-ons' SavedVariables again and rebuilds their tables, in the background. Calls `callback(count)` when done. |
| `LibESQL.AddSavedVariable(name)` / `RemoveSavedVariable(name)` | Includes or leaves out a plain SavedVariables table that doesn't use `ZO_SavedVars`. This is remembered. |
| `LibESQL.GetSavedVariables()` | What the last scan found: `{ { name, addon, style, tables = { ... } }, ... }` |
| `LibESQL.Escape(text, char?)` | Escapes `%`, `_` and the escape character (default `\`) for `LIKE ? ESCAPE '\'`, so text a player typed matches itself. |
| `LibESQL.Validate(sql)` | `true`, or `false, errorText`. Parses the SQL without running it. |
| `LibESQL.CreateTable(name, columns, ifNotExists?)` | Creates a table you can insert into: `{ "boss TEXT", "secs REAL" }`. Returns `true`, `false` if it already existed (with `ifNotExists`), or `nil, errorText`. |
| `LibESQL.Insert(table, row or rows)` | Inserts `{ boss = "Zaan", secs = 61 }` or an array of such rows. Returns the count or `nil, errorText`. |
| `LibESQL.Upsert(table, row or rows, keyColumns?)` | Inserts each row, or updates the row with the same key (default: the table's `PRIMARY KEY`). Only the columns each row gives change. Returns `inserted + updated, { inserted, updated, unchanged }` or `nil, errorText`. |
| `LibESQL.Update(table, changes, where?, whereParams?)` | Updates rows: `Update("kills", { secs = 50 }, "boss = ?", { "Zaan" })`. Leave out `where` to update every row, and use `LibESQL.NULL` to set a column to NULL. Returns the number of rows changed or `nil, errorText`. |
| `LibESQL.Delete(table, where?, whereParams?)` | Deletes rows: `Delete("kills", "boss = ?", { "Zaan" })`. Leave out `where` to delete every row (the table stays). Returns the number of rows removed or `nil, errorText`. |
| `LibESQL.DropTable(name)` | Drops one of your tables. Returns `true` or `nil, errorText`. |
| `LibESQL.RegisterTable(def)` | Adds your own table (see below). |
| `LibESQL.RegisterFunction(name, fn)` | Adds an SQL function. |
| `LibESQL.GetTableNames()` | Every table name. |
| `LibESQL.GetColumns(table)` | `{ {name, type, description, lazy}, ... }`, or `nil` if there is no such table. |
| `LibESQL.Refresh(table?)` | Drops cached rows, in memory and in `LibESQL_SV`, so the next query reads them from the game again. Leave out the table to refresh all of them. |
| `LibESQL.IsSaved(table)` | `true` when the table's rows are kept in `LibESQL_SV`. |
| `LibESQL.SetEffectTracking(bool)` / `IsEffectTracking()` | Records every buff/debuff id you see into `effects_seen`. This is saved. |
| `LibESQL.SetCombatLogging(bool)` / `IsCombatLogging()` / `ClearCombatLog()` | Keeps combat events in memory for `combat_log`. |
| `LibESQL.RegisterCallback(event, fn)` / `UnregisterCallback(event, fn)` | Subscribes to an event (listed below). |
| `LibESQL.CancelJobs()` | Stops every background job. |
| `LibESQL.PurgeScanData()` | Removes anything left of the old `abilities` / `items` id scans from memory and from saved data (every account), then forces a garbage collection. Runs at every load. Returns `removedTables, removedSavedIndexes, freedKB`. |

**`result`** is `{ columns = { "id", "name" }, rows = { { 46340, "Molten Whip" }, ... }, truncated, elapsedMs, message }`. A `NULL` is a `nil` inside a row.

**`opts`** can hold:
- `params`: values for the `?` placeholders, in order. To bind a `NULL` as the last value, set `n = count`.
- `maxRows`: the most rows to return. When it cuts the result, `truncated` is set.

Use `params` instead of building SQL strings from player input.

### Sync or async

`Query` runs everything in the current frame. That is fine for most tables. For a big query (many rows, joins, other add-ons' saved data), use `QueryAsync`: it spreads the work over frames so the game doesn't hitch.

A lookup by primary key, such as `WHERE id = 123` or `WHERE id IN (1, 2, 3)`, reads only those rows.

### Callbacks

| Event | Arguments |
|---|---|
| `Loaded` | none (fires once the SavedVariables are ready) |
| `UserTableCreated` | `name` |
| `UserTableDropped` | `name` |
| `SavedVariablesScanned` | `count` |
| `RowsInserted` | `tableName, count` |
| `RowsUpdated` | `tableName, count` |
| `RowsDeleted` | `tableName, count` |
| `RowsUpserted` | `tableName, inserted, updated` |

## Your own tables

```lua
LibESQL.RegisterTable({
    name = "my_parses",
    desc = "Saved parses from MyAddon",
    key = "id",                 -- optional: makes WHERE id = x fast
    live = true,                -- rebuild every query (omit to cache rows until Refresh; add save = true to keep them in LibESQL_SV)
    columns = {
        { "id", "int", "Parse id" },
        { "boss", "text", "Boss name" },
        { "dps", "int", "Damage per second" },
        -- a 4th entry makes the column lazy: computed only when a query reads it
        { "boss_upper", "text", "Upper-case boss", function(row) return row.boss:upper() end },
    },
    build = function(rows)
        for i, p in ipairs(MyAddon.saved.parses) do
            LibESQL.Tick()      -- lets long builds spread over frames
            rows[#rows + 1] = { id = i, boss = p.boss, dps = p.dps }
        end
    end,
})

LibESQL.Query("SELECT boss, MAX(dps) FROM my_parses GROUP BY boss ORDER BY 2 DESC")
```

- Row keys are the lower-case column names.
- Column types are `int`, `num`, `text` and `bool`.
- Inside `build`, call `LibESQL.Tick()` in loops. Don't call it inside `pcall`, a metamethod or a `table.sort` comparator.

## Saving your own data

```lua
LibESQL.Query("CREATE TABLE IF NOT EXISTS kills (boss TEXT, secs REAL, at INT)")
LibESQL.Query("INSERT INTO kills VALUES (?, ?, ?)", { params = { "Zaan", 61.5, GetTimeStamp() } })
LibESQL.Insert("kills", { boss = "Nirn", secs = 48, at = GetTimeStamp() })   -- same thing from Lua

LibESQL.Query("UPDATE kills SET secs = ? WHERE boss = ? AND secs > ?", { params = { 55, "Zaan", 55 } })
LibESQL.Update("kills", { secs = 55 }, "boss = ?", { "Zaan" })                -- same thing from Lua

-- upsert: keep one row per boss, with the best time and the number of tries
LibESQL.Query("CREATE TABLE IF NOT EXISTS best (boss TEXT PRIMARY KEY, secs REAL, tries INT)")
LibESQL.Query([[INSERT INTO best VALUES (?, ?, 1)
    ON CONFLICT DO UPDATE SET secs = MIN(secs, excluded.secs), tries = tries + 1]], { params = { "Zaan", 58 } })
LibESQL.Upsert("best", { boss = "Nirn", secs = 47 })                         -- insert, or update secs

LibESQL.Query("DELETE FROM kills WHERE at < ?", { params = { GetTimeStamp() - 7 * 86400 } })
LibESQL.Delete("kills", "at < ?", { GetTimeStamp() - 7 * 86400 })            -- same thing from Lua

for _, k in ipairs(LibESQL.Select("SELECT boss, MIN(secs) AS best FROM kills GROUP BY boss")) do
    d(k.boss .. ": " .. k.best .. "s")
end
```

- Inserted values are converted to the column's type: `'42'` into an `INT` becomes `42`, and `'yes'` into a `BOOL` becomes `true`.
- Columns you leave out are `NULL`.
- **Primary keys:** `PRIMARY KEY` on a column (or `PRIMARY KEY (a, b)` for a composite key) makes `INSERT` and `UPDATE` refuse duplicates and `NULL`s. Keys match like `=`, so text is compared without case.
- **Upsert:** inserts new rows and updates existing ones. `UPSERT` changes only the columns you give, and the key keeps its spelling. `REPLACE` overwrites the whole row. `DO NOTHING` / `INSERT OR IGNORE` keeps the existing row. In `DO UPDATE SET`, a plain column is the row already in the table and `excluded.col` is the row you tried to insert. A table without a primary key can upsert too: name the matching columns in `ON CONFLICT (a, b)`.
- `UPDATE` and `DELETE` without `WHERE` affect every row. `DELETE FROM t` empties the table but keeps it; `DROP TABLE t` removes it.
- In `UPDATE`, the `SET` expressions can use the row's current values (`SET secs = secs - 1`), and each one is computed from the row as it was before the update.
- Tables you register with `RegisterTable` can accept writes too: give the definition an `insert = function(row) ... end`, an `update = function(row, changes) ... end` and/or a `delete = function(row) ... end`.

## Other add-ons' saved data

LibESQL turns other add-ons' SavedVariables into tables, on PC and on console. SavedVariables are ordinary Lua tables once the game has loaded them, so this works even where the game never writes them to a file you can reach, such as console and the `pccert` client.

```sql
SELECT name, addon, characters, tables FROM saved_variables         -- what was found
SELECT table_name, records, pattern FROM sv_tables                  -- the tables made from it
SELECT * FROM sv_consolemetrics_savedfights                         -- one of them
SELECT path, value FROM sv_values WHERE sv = 'ConsoleMetricsSavedVars'
```

- **Found automatically:** every add-on that uses `ZO_SavedVars` (`Default` > `@account` > `$AccountWide` / character id). The scan runs the first time a query reads `saved_variables`, `sv_tables`, `sv_values` or an `sv_*` table (set `LibESQL.SV_AUTO_SCAN = true` to scan at login instead), and `SCAN savedvariables` runs it again. To include a plain table that doesn't use `ZO_SavedVars`, call `LibESQL.AddSavedVariable("GlobalName")`. The game's own `ZO_*` saved variables are left out unless `LibESQL.SV_INCLUDE_GAME = true`.
- **Lists become tables:** any list of records inside, such as saved fights, a map of items, or a nested list like each fight's abilities, becomes a table named `sv_<saved variable>_<path>`. It has one column per field, plus `account`, `scope` (character name or `account-wide`), `character_id`, `key` and `path`.
- **`sv_values`:** has every single value as `path` / `value` rows, for data that isn't a list.
- **Read-only and live:** the data is never changed, and every query reads the add-on's current data. Lists are copied before they're walked, so an add-on changing its data mid-query is safe. Size caps (`SV_MAX_NODES`, `SV_MAX_VALUES`) keep huge saved variables from hitching the game.

## Your own SQL functions

```lua
LibESQL.RegisterFunction("SECONDS", function(ms) return ms and ms / 1000 end)
LibESQL.Query("SELECT name, SECONDS(ABILITY_DURATION(ability_id)) FROM hotbar")
```

## SQL reference

- `SELECT [DISTINCT] expr [AS alias], *, t.* [INTO new_table] FROM t [alias]`
- `[INNER | LEFT [OUTER] | CROSS] JOIN t2 ON ...`, or comma joins with `WHERE`
- Subqueries: `FROM (SELECT ...) alias`, `IN (SELECT ...)`, `EXISTS (SELECT ...)`, and `(SELECT ...)` as a value
- `WHERE`, `GROUP BY` (by expression, alias or number), `HAVING`, `ORDER BY ... [ASC|DESC]`, `LIMIT n [OFFSET m]`, `LIMIT m, n`
- Operators: `= == != <> < <= > >=`, `AND OR NOT`, `+ - * / %`, `||`, `LIKE`, `IN`, `BETWEEN`, `IS [NOT] NULL`, `CASE`, `CAST(x AS INT|REAL|TEXT|BOOL)`, and `?` parameters
- Aggregates: `COUNT(*)`, `COUNT(DISTINCT x)`, `SUM`, `AVG`, `MIN`, `MAX`, `TOTAL`, `GROUP_CONCAT(x, sep)`
- Text functions: `LOWER UPPER LENGTH SUBSTR LEFT RIGHT TRIM REPLACE INSTR CONTAINS STARTSWITH CONCAT CONCAT_WS PRINTF ESCAPE QUOTE`
- `LIKE ... ESCAPE 'c'`: `LIKE '%100!%%' ESCAPE '!'` matches a real `%`
- Pattern functions: `MATCH(s, luaPattern)` and `CAPTURE(s, luaPattern)`
- Math functions: `ABS ROUND FLOOR CEIL SQRT POWER MOD SIGN RANDOM`
- Date and time: `NOW()` / `CURRENT_TIMESTAMP` (`'2026-11-20 14:05:33'`), `CURRENT_DATE`, `CURRENT_TIME`, `UNIX_TIMESTAMP([text])`, `FROM_UNIXTIME(ts [, fmt])`, `DATE(...)`. These work on console too.
- NULL and logic functions: `COALESCE IFNULL NULLIF IIF TYPEOF`, plus `MIN`/`MAX` with two or more arguments
- ESO functions:
  - Names and details: `ABILITY_NAME ABILITY_DESC ABILITY_ICON ABILITY_DURATION ABILITY_LINK SET_NAME ZONE_NAME ITEM_NAME ITEM_LINK ITEM_ID COLLECTIBLE_NAME ACHIEVEMENT_NAME`
  - Text and display: `CLEAN` strips markup, `ICON(path, size)` makes texture markup, `STR(SI_x)` returns a localized string
  - Constants: `ENUM(prefix, value)` gives the name of an enum value, and `CONST(name)` gives the value of a constant
- Writing to your own tables: `CREATE TABLE [IF NOT EXISTS] t (col INT|REAL|TEXT|BOOL, ...)`, `INSERT INTO t [(cols)] VALUES (...), (...)`, `INSERT INTO t [(cols)] SELECT ...`, `UPDATE t SET col = expr [, ...] [WHERE ...]`, `DELETE FROM t [WHERE ...]`
- Upsert: `UPSERT INTO t ...`, `INSERT OR REPLACE` / `REPLACE INTO`, `INSERT OR IGNORE`, `INSERT ... ON CONFLICT [(cols)] DO NOTHING | DO UPDATE SET c = excluded.c [WHERE ...]`, `INSERT ... ON DUPLICATE KEY UPDATE c = VALUES(c)`, and `PRIMARY KEY` in `CREATE TABLE`
- Statements: `SHOW TABLES`, `DESCRIBE t`, `DROP TABLE t` (your tables only), `REFRESH t|ALL`, `SCAN savedvariables`, `HELP`

Text comparison (`=`, `<`, `ORDER BY`) and `LIKE` ignore case. Your own tables (`CREATE TABLE`, `INSERT`, `UPDATE`, `DELETE`, `SELECT ... INTO`) are saved in `LibESQL_SV` and are there again after a reload.

Every table that comes with LibESQL is built in and always read-only. It can't be written to, dropped, replaced with `RegisterTable` or overwritten by a table of yours. Only tables created after LibESQL loads can be changed: yours, and other add-ons' tables that provide their own write functions. `SELECT name, writable FROM tables` lists which ones you can write to. Console allows 5,000 rows per saved table and PC allows 50,000.

## Tables

Run `SHOW TABLES` and `DESCRIBE <name>` for the complete list with column descriptions.

| Group | Tables |
|---|---|
| Effects and combat | `effects` (live), `effects_seen`, `combat_log`, `hotbar` |
| Skills | `skill_lines`, `skills`, `class_skill_lines`, `champion_skills`, `crafted_abilities`, `scribing_scripts` |
| Items | `sets`, `set_bonuses`, `set_pieces`, `inventory` |
| Character | `character`, `characters`, `stats`, `currencies`, `quests`, `completed_quests`, `titles` |
| Collections | `achievements`, `achievement_criteria`, `collectibles`, `dyes`, `emotes`, `lore_books`, `antiquities`, `recipes` |
| Social | `guilds`, `guild_members`, `friends`, `group_members` |
| World | `zones`, `pois`, `wayshrines`, `activities`, `classes`, `races`, `maps` |
| Game API | `constants`, `events`, `strings`, `functions`, `sounds` |
| Other add-ons' saved data | `saved_variables`, `sv_tables`, `sv_values`, and generated `sv_*` tables |
| Meta | `tables`, `columns` |

Table kinds:
- **static** tables build on first use and stay cached. The built-in ones are [saved](#saved-game-data) too.
- **live** tables are read fresh on every query.
- **user** tables are the ones you made with `CREATE TABLE` or `SELECT ... INTO`.

## Saved game data

The first query on a built-in static table, such as `sets`, `zones` or `pois`, reads it from the game and saves the rows in `LibESQL_SV`. Later sessions use the saved rows and don't read the table from the game again. The game writes the file on `/reloadui` or logout.

- **Always up to date:** the saved rows are dropped when the game version, the game language or the LibESQL version changes. `REFRESH sets` or `REFRESH ALL` drops them by hand.
- **Changing values are not saved:** lazy columns such as `unlocked` or `current_bonus` are read from the game in every session.
- **Not saved:** live tables, which are read on every query, and `constants`, `events`, `strings`, `functions` and `sounds`, which differ with the add-ons that are loaded.
- **Kept in memory instead:** tables over `LibESQL.PULL_MAX_ROWS` rows (50,000, or 5,000 on console), and tables with a text longer than 1,900 characters.
- **Memory:** the game loads the whole saved file at login, so saved tables use memory in every session, even when nothing queries them. Set `LibESQL.SAVE_PULLED = false` to keep new tables in memory only; `REFRESH ALL` then removes what was saved.
- `SELECT name, saved FROM tables` shows what is saved.
- Tables of other add-ons are saved only with `save = true` in `RegisterTable`.

## Console notes

- Console uses smaller per-frame budgets and memory caps:
  - 700 operations per frame
  - 5,000 combat events
  - 3,000 tracked effects
  - 5,000 rows per saved table
- There are no id-scan tables (`abilities`, `items`): checking about a million ids is too much for consoles. Use the `ABILITY_*` and `ITEM_*` functions for single ids.

## Credits

LibESQL by **Vixen Hunny**: idea, design, direction and in-game testing.

## AI disclosure

LibESQL was made with the help of AI. Most of the code, the tools and this documentation were written by Claude, an AI assistant made by Anthropic, under the author's direction. The author chose the features, reviewed the results and tests them in the game. If something doesn't work as described, please report it.

## License

MIT. See [LICENSE](LICENSE).
