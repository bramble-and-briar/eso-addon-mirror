-- Ledger: how many records each `Runs` store should hold, kept as they are written, taken out and shed, and held to what a merge
-- counts as it passes them all. A player's saved data is the only copy there is, and nothing on his console would show a
-- record lost or doubled: it looks like a listing nobody put up. One log line a merge says whether the two agree (facts A07).
--
--   Ledger.Open(world)          takes up the ledger saved in the world, once every store of the tree is open (facts/Upkeep)
--   Ledger.Note()               what the stores wrote, took out and shed since the last call, into the saved rows; and the
--                               line of each whose merge has ended. Every step's flush calls it, last (facts/Upkeep), so the
--                               rows in a saved tree are of that very tree
--   Ledger.Of(name) -> held, disagreements      how many records the store of that name should hold now, and how often a
--                               merge's count did not agree since the ledger began; nothing for a name it has not
--   Ledger.Changes(name)        how many of its records were added, taken out, shed and let go in this UI load
--
-- The two sides of a line are worked out apart. One is a sum: what the store held at the count before, plus each record added,
-- less each taken out (data/Runs counts them as it is asked) and each shed for its age (data/RunsMerge). The
-- other is read off the texts a merge leaves in the saved tree, record by record, with what was written while it ran. A fold is
-- counted as records taken out and added.
--
-- What is saved, at world.ledger: by a store's name nine whole numbers: the records at the count before; added, taken out
-- and shed since; the entries that waited and the base's bytes as the store was last written; 1 where the count before was
-- made as the tree opened, and not by a merge; the disagreements since the ledger began; of a count made as the tree opened,
-- the removals waiting that found no record as they were folded. A store whose entries or bytes are not those of its row was
-- written by another build since (or has no row yet): it is counted as the tree opens, and says so. (Bytes, and not blocks:
-- a sweep of another build's sheds records and may leave as many blocks.)
-- It is a count for a log line, so nothing of it may stand between the player and his data: a store whose texts cannot be
-- counted has no row, and one line says so.
-- The texts of items and sellers are no such store and have no row. A build before this one leaves the key as it lies.
local GM = GuildMarket
local Log = GM.Log
local Text = GM.Text
local Runs = GM.Runs
local Saved = GM.Saved

local Ledger = {}

local COUNTED, ADDED, TAKEN, SHED, WAITED, BYTES, OPENED, WRONG, MISSED = 1, 2, 3, 4, 5, 6, 7, 8, 9

local rows = nil                -- world.ledger
local changes = {}              -- by store's name, the records added, taken out, shed and let go in this UI load
local emptied = {}              -- by store, how often it had been let go whole at the last note (a forget)

local function Sound(row)
  if type(row) ~= "table" then
    return false
  end
  for k = COUNTED, MISSED do
    if type(row[k]) ~= "number" then
      return false
    end
  end
  return true
end

-- How the store lies as this build leaves it.
local function Left(row, R)
  row[WAITED], row[BYTES] = R.entries, R.bytes
end

-- A store's row begun at a count made as the tree opened; nothing where its texts cannot be counted.
local function Begun(name, R, wrong)
  local ran, count = pcall(Runs.Count, R)
  if not ran then
    Log.Add("facts A07", "the ledger: the store %s cannot be counted, and has no ledger in this UI load: %s", name, tostring(count))
    return nil
  end
  local row = { count, 0, 0, 0, 0, 0, 1, wrong, 0 }
  Left(row, R)
  return row
end

function Ledger.Open(world)
  world.ledger = type(world.ledger) == "table" and world.ledger or {}
  rows = world.ledger
  local stores, count = Saved.Stores()
  local anew = nil
  for i = 1, count do
    local name, R = stores[i].name, stores[i].runs
    local row = Sound(rows[name]) and rows[name] or nil
    if not row or row[WAITED] ~= R.entries or row[BYTES] ~= R.bytes then
      local was = row and Ledger.Of(name)
      rows[name] = Begun(name, R, row and row[WRONG] or 0)
      if was and rows[name] then
        anew = (anew and anew .. ", " or "") .. Text.Format("%s (%s, where its row made %s)", name, Text.Count(rows[name][COUNTED]), Text.Count(was))
      end
    end
    emptied[i], changes[name] = R.emptied, 0
  end
  if anew then
    Log.Add("facts A07", "the ledger: these stores are not as this build last left them, so another build wrote them since, and "
      .. "they are counted anew: %s", anew)
  end
end

-- A merge has counted the store: its line, and the row begun again from what it found.
local function Say(name, row, R, ended)
  local found = ended.records + Runs.Net(R) + ended.idle
  local wanted, missed = row[COUNTED] + row[ADDED] - row[TAKEN] - row[SHED], row[MISSED]
  -- (as many fewer as removals found no record, of a count made as the tree opened: they waited then, and the count took each for
  -- a record too few; or a sweep cut short shed their records meanwhile. The next merge's count tells which.)
  local unsure = row[OPENED] == 1 and missed > 0 and wanted - found == missed
  if found ~= wanted and not unsure then
    row[WRONG] = row[WRONG] + 1
  end
  Log.Add("facts A07", "the ledger of the store %s: its merge counted %s record(s); %s at the count before%s, %s added, %s taken out "
    .. "and %s shed for their age since make %s: %s%s; disagreements of this store since its ledger began: %s", name,
    Text.Count(found), Text.Count(row[COUNTED]), row[OPENED] == 1 and " (made as a tree opened)" or "", Text.Count(row[ADDED]),
    Text.Count(row[TAKEN]), Text.Count(row[SHED]), Text.Count(wanted), found == wanted and "they agree"
    or unsure and "NOT TOLD, " .. Text.Count(missed) .. " fewer: the next merge's count says"
    or "THEY DIFFER by " .. Text.Count(math.abs(found - wanted)) .. (found < wanted and ", lost" or ", too many"),
    -- (a removal was written of a record that stood: one that finds none is of a record a sweep shed meanwhile, or is a fault.
    -- A count made as the tree opened took each for one record, and cannot tell the two apart)
    missed > 0 and Text.Format(", BUT %s removal(s) that waited as the tree opened found no record", Text.Count(missed)) or "",
    Text.Count(row[WRONG]))
  row[COUNTED], row[ADDED], row[TAKEN], row[SHED], row[OPENED], row[MISSED] = found, 0, 0, 0, 0, 0
end

-- What a store's tally holds goes into its row. `isEmptied`: the store was let go whole, and its row begins again.
local function Take(name, R, tally, isEmptied)
  local let = isEmptied and Ledger.Of(name) or 0
  local row = isEmptied and { 0, 0, 0, 0, 0, 0, 0, rows[name] and rows[name][WRONG] or 0, 0 } or rows[name]
  if not row then
    return                         -- (it could not be counted)
  end
  rows[name] = row
  -- (a removal that found no record: of a store counted as the tree opened, it had been counted as one taken out)
  local missed = row[OPENED] == 1 and tally.missed or 0
  row[COUNTED], row[MISSED] = row[COUNTED] + missed, row[MISSED] + missed
  row[ADDED], row[TAKEN], row[SHED] = row[ADDED] + tally.added, row[TAKEN] + tally.taken, row[SHED] + tally.shed
  changes[name] = changes[name] + let + tally.added + tally.taken + tally.shed
  if tally.ended then
    Say(name, row, R, tally.ended)
  end
  Left(row, R)
end

function Ledger.Note()
  local stores, count = Saved.Stores()
  for i = 1, count do
    local R = stores[i].runs
    local tally, isEmptied = R.tally, R.emptied ~= emptied[i]
    if tally.moved or isEmptied then
      Take(stores[i].name, R, tally, isEmptied)
      tally.moved, tally.added, tally.taken, tally.shed, tally.missed, tally.ended = false, 0, 0, 0, 0, nil
      emptied[i] = R.emptied
    end
  end
end

function Ledger.Of(name)
  local row = rows and rows[name]
  if not row then
    return nil
  end
  return row[COUNTED] + row[ADDED] - row[TAKEN] - row[SHED], row[WRONG]
end

function Ledger.Changes(name)
  return changes[name] or 0
end

GM.Ledger = Ledger
