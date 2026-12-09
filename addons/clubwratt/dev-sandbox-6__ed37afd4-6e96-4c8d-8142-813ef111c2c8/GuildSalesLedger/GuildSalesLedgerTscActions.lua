-- GuildSalesLedgerTscActions.lua: the Ledger's own copy of TSC Price Fetcher's averages, and TSC's version.
--
-- One job: give the two figures the Ledger reads of TSC (an item's average in its quality, and
-- over every quality) whether TSC Price Fetcher is switched on or not, and say which TSC and
-- which data they are of. The user, 2026-12-06: "I'm thinking that, as a user, what I can do once
-- a day is enable TSC, but then I can disable it because TSC probably has a huge, huge database as
-- well ... Perhaps once a day, I can enable TSC, and then our add-on can say to disable it or
-- something like that."
--
-- With TSC on and its table read, its own table answers (Tsc.Averages) and, once a day or when
-- TSC's data or version is another, the Ledger copies the figures of every item id TSC holds
-- (TscUtils has the form; the owner, 2026-12-07: "Why does it only copy items I've already scanned,
-- theres no way I'm going to encounter every item they have data for"; through 0.36.5 the copy held
-- the places of the Ledger's item list alone): a slice of 1,500 ids a job on the add-on's queue,
-- walked in id order off TSC's table (a proxy that cannot be listed), behind the daily pass's gate (30 s after the world was entered at the soonest: TSC reads its own table
-- then; no trader's screen, no scan, no building of the Market), into a new list of blocks that
-- takes the old copy's place whole when the last slice is done, so a copying cut short leaves
-- the old one. An alert then says TSC can be switched off. With TSC off, the copy answers; older
-- than a week, one alert a UI load says so.
--
-- Its own part of the saved variables: the megaserver's copy (world.tsc, through Store.Tsc and
-- Store.SetTsc: prices differ between megaservers). No other file writes it, and this file writes
-- nothing else.
--
-- TSC's version (the user, 2026-12-06: "Maybe what we do is cache the last version number for
-- TSC, and then, as a user, there can be a button in the settings that will pop open a web view,
-- which displays the latest published version. As a user, I can tell if we're not on the latest
-- version pretty easily, without having to go through the game's dialogues"; "This add-on is for
-- more people than just me"; "If we can't programmatically tell, I think it's still fine to open
-- a web page where the version is displayed"): the copy records TSC Price Fetcher 2's installed
-- version (the game's add-on list) and its data's date; a settings button opens its public
-- listing page the way LibConsoleLogger opens its page (RequestOpenUnsafeURL, the protected way
-- where the game protects it). (Through 0.37.3 an in-game check stood beside it, Tsc.CheckNow
-- behind a settings row TSC VERSION, which searched the game's own add-on catalog where add-on
-- code may, and a line at every load, Tsc.ProbeLine, said whether it may. The owner's log
-- settled it: the console keeps the catalog's functions private (`RequestModsSearch private`,
-- 0.37.2), so the row was never there and the check never ran. Both went in the lean pass,
-- 2026-12-07; the page's button is the way to the latest version.)
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local Store = GSL.Store
local Query = GSL.Query
local FinderUtils = GSL.FinderUtils
local TscUtils = GSL.TscUtils

local Tsc = {}

local RETRY_MS = 5000           -- the gate closed, or TSC's table still being read: looked at again this much later

local copy = nil                -- the megaserver's copy, once looked at this UI load; false: there is none
local sound = {}                -- [block] = true: its bytes were looked at this UI load
local run = nil                 -- the copying under way: { at (the next id), top (the highest id found), take, date, version, slices, workMs }
local queued = nil              -- its slice on the queue
local due = false               -- a look at the gate is scheduled
local arrived = false
local arrivedMs = 0             -- the game clock when the world was entered (Tsc.Arrived)
local WAIT_AFTER_ARRIVAL_MS = 30000     -- nothing is copied or said sooner: every add-on works on arrival, and TSC reads its own table then
local saidStale = false         -- the alert of an old copy, once a UI load
local saidRule = false          -- the TSC line's rule and its counts, said in the log once a UI load (Kick)
local refused = false           -- a copy taken was refused this UI load (Finish): none is begun again until the next
local installed = nil           -- { version, enabled } of TSC Price Fetcher 2, read once a UI load
local last = nil                -- the link last asked its two averages, and the answer (Tsc.OfLink)

local function Alert(text)
    if rawget(_G, "ZO_Alert") and rawget(_G, "UI_ALERT_CATEGORY_ALERT") then
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, text)
    end
    GSL.Chat(text)
end

local function Index(list, key)
    return list[key]
end

-- ---------------------------------------------------------------- TSC itself

---@return table|nil data TSC Price Fetcher's table by item id, where the add-on is loaded
local function LiveTable()
    local api = rawget(_G, "TSCPriceDataAPI")
    local data = type(api) == "table" and api.priceData
    return type(data) == "table" and data or nil
end

---Whether TSC's table is still being read: until then it answers every id with its loading
---sentinel, a table, where it later answers a string or nil (FinderActions' TscLoading).
---@return boolean
function Tsc.Loading()
    local data = LiveTable()
    if not data then
        return false
    end
    local ok, entry = pcall(Index, data, 0)
    return ok and type(entry) == "table"
end

---@return boolean TSC Price Fetcher is switched on and its table answers
function Tsc.Live()
    return LiveTable() ~= nil and not Tsc.Loading()
end

---TSC's referenceDate, where TSC is on and has one. NOT the date of its data: its author leaves the
---number as it is from release to release. Version 120 (its files of 2026-09-27, its notice "updated
---with new sales data thru Sept 22") sets 1766552400, 2025-12-24, in its PlayStation NA and EU files
---(Playstation/TSCPriceDataPS*.min.lua, the last statement; API.lua copies it to TSCPriceDataAPI);
---version 126 on the owner's console said the same (his log of 2026-12-07: "data of 2025-12-24").
---The owner, 2026-12-07 01:34: "All the TSC price tooltips say (348 d) btw": 2025-12-24 to 2026-12-07.
---It is kept in the copy and compared when a copy is due, as one more sign that TSC's file changed,
---and shown nowhere as a date of the data (the log calls it "reference date").
---@return number|nil
local function LiveDate()
    local api = rawget(_G, "TSCPriceDataAPI")
    local date = type(api) == "table" and api.referenceDate
    return type(date) == "number" and date > 0 and date or nil
end

---TSC Price Fetcher 2 in the game's add-on list.
---@return integer|nil version its installed version (the manifest's AddOnVersion); nil where it is not installed or the list cannot be read
---@return boolean enabled
function Tsc.Installed()
    if not installed then
        installed = { version = nil, enabled = false }
        local getManager = rawget(_G, "GetAddOnManager")
        local ok, manager = pcall(function() return type(getManager) == "function" and getManager() or nil end)
        if ok and manager and manager.GetNumAddOns and manager.GetAddOnInfo then
            pcall(function()
                for index = 1, manager:GetNumAddOns() do
                    local name, _title, _author, _description, enabled = manager:GetAddOnInfo(index)
                    if name == TscUtils.ADDON_NAME then
                        installed.enabled = enabled == true
                        installed.version = manager.GetAddOnVersion and tonumber(manager:GetAddOnVersion(index)) or 0
                        break
                    end
                end
            end)
        end
    end
    return installed.version, installed.enabled
end

-- ---------------------------------------------------------------- the copy

---The megaserver's copy, looked at once a UI load: one that has not its shape is dropped, and said.
---@return table|nil
function Tsc.Copy()
    if copy == nil then
        local held = Store.Tsc()
        if held == nil then
            copy = false
        elseif TscUtils.Valid(held) then
            copy = held
        else
            GSL.Log("TSC copy: dropped at load: it has not its shape (version %s, %s item(s), %s block(s)); taken anew at the next session with TSC Price Fetcher on",
                tostring(type(held) == "table" and held.v), tostring(type(held) == "table" and held.items), tostring(type(held) == "table" and type(held.blocks) == "table" and #held.blocks))
            Store.SetTsc(nil)
            copy = false
        end
        sound = {}
    end
    return copy or nil
end

---Drop the copy: a block of it is not sound.
local function Drop(why)
    GSL.Log("TSC copy: dropped: %s; taken anew at the next session with TSC Price Fetcher on", why)
    GSL.Count("tscCopyDropped")
    Store.SetTsc(nil)
    copy, sound = false, {}
end

---@param held table the copy
---@param k integer a block's number
---@return boolean the block is sound (looked at once a UI load)
local function BlockOk(held, k)
    if sound[k] then
        return true
    end
    local block = held.blocks[k]
    if not TscUtils.BlockSound(block) then
        Drop(GSL.Fmt("block %d of %d holds a byte that is no digit", k, #held.blocks))
        return false
    end
    sound[k] = true
    return true
end

local NO_QUALITY = "^%-,%-,%-,%-,%-,%-,%-,%-,%-,%-,%-,%-,%-,%-,%-,"     -- an entry with no quality's figure: 15 "-" fields first

---@param itemId integer
---@param quality integer
---@return number|nil exact, number|nil whole, boolean byQuality  from TSC's own table
local function LiveAverages(data, itemId, quality)
    local ok, entry = pcall(Index, data, itemId)
    if not ok or type(entry) ~= "string" then
        return nil, nil, false
    end
    return FinderUtils.TscExact(entry, quality), FinderUtils.TscWhole(entry), string.find(entry, NO_QUALITY) == nil
end

---TSC's two averages for an item in a quality: from TSC's own table while it is on and read,
---else from the Ledger's copy.
---@param itemId integer
---@param quality integer the item's quality as a scan keeps it
---@param place integer|nil|false the item's place in the one item list, where the asker has it: no longer read (the copy is by item id since the full copy, the owner's of 2026-12-07: its callers are as they were); false: not looked for in the copy
---@return number|nil exact the average of that quality (its own triple, for every item: TscUtils.QualityIndex)
---@return number|nil whole the average of the item over every quality
---@return boolean byQuality TSC holds a figure for some quality of the id
---(Which of them an item's figure is, and whether it is a mismatch: TscUtils.Pick, every reader's one rule.)
function Tsc.Averages(itemId, quality, place)
    local data = LiveTable()
    if data and not Tsc.Loading() then
        return LiveAverages(data, itemId, quality)
    end
    local held = Tsc.Copy()
    if not held or place == false or type(itemId) ~= "number" then
        return nil, nil, false
    end
    -- Its block by a binary search over the blocks' first ids, then a walk of that block: no table and
    -- no string made. An id TSC did not hold has no figure.
    local k = TscUtils.BlockOf(held.blocks, itemId)
    if not k or not BlockOk(held, k) then
        return nil, nil, false
    end
    local exact, whole, byQuality = TscUtils.InBlock(held.blocks[k], itemId, TscUtils.QualityIndex(quality))
    return exact, whole, byQuality == true
end

---A link's two averages, by the quality TSC itself goes by (the link's functional quality): for a
---tooltip, where TSC's own API is not there to ask.
---@param itemLink string
---@param quality integer|nil the quality the item is shown in, where the asker has it (a trader's result): the game is not asked then
---@return number|nil exact, number|nil whole, boolean fromCopy
function Tsc.OfLink(itemLink, quality)
    local live = Tsc.Live()
    -- A tooltip asks for its one item two or three times over (the figure shown, the price counted, the
    -- price listed at), each a lookup in the copy: the last link's answer is kept while the copy and TSC's
    -- state are the same (the review of the lean-memory work, R2).
    -- (Kept by the quality asked too: the review of 0.35.0, N3. Through 0.36.5 by the link alone, so with TSC off a
    -- caller asking another quality of the link just asked got the first's figures. With TSC on nothing is kept.)
    local held = (not live) and Tsc.Copy() or nil
    local asked = quality
    if held and last and last.link == itemLink and last.quality == asked and last.live == live and last.copy == held and not Tsc.Loading() == not last.loading then
        return last.exact, last.whole, last.fromCopy, last.byQuality
    end
    local _key, itemId = StoreUtils.KeyOfLink(itemLink)
    if not itemId then
        return nil, nil, false, false
    end
    local ok = true
    if type(quality) ~= "number" then
        -- (A question to the game about the link, as TSC's own API asks it; a listing judged at a trader
        -- has its quality in hand and asks none: with TSC off that was the one first question left a listing.)
        -- (The game's function itself under pcall: a closure made a call was 150 bytes of garbage a tooltip with TSC on,
        -- the review of gsl-tsc, S1.)
        local getQuality = rawget(_G, "GetItemLinkFunctionalQuality") or rawget(_G, "GetItemLinkDisplayQuality")
        if type(getQuality) == "function" then
            ok, quality = pcall(getQuality, itemLink)
        else
            ok, quality = true, 0
        end
    end
    -- (Every item at its own quality's triple, TscUtils.QualityIndex; gsl-tscline. Through 0.56.3 companion gear alone,
    -- the game asked here whether it was.)
    local exact, whole, byQuality = Tsc.Averages(itemId, ok and tonumber(quality) or 0, nil)
    local fromCopy = not live and (exact ~= nil or whole ~= nil)
    if ok and held then
        -- (Only of the copy: TSC's own table, where it answers, is a lookup and no walk.)
        last = { link = itemLink, quality = asked, live = live, loading = Tsc.Loading(), copy = held, exact = exact, whole = whole, fromCopy = fromCopy, byQuality = byQuality }
    end
    return exact, whole, fromCopy, byQuality
end

---The price TSC Price Fetcher's own GetPrice gives a link, read off the Ledger's copy: the triple TSC's own reader
---takes (TscUtils.TscReaderIndex), else the Item Avg; for every item alike, companion gear included. For the Create
---Listing screen with TSC off or still reading its table (Tooltip.TscAutoPrice; the release gate's review of gsl-tsc,
---R1). Asks the game the link's quality, as TSC's GetPrice does.
---@param itemLink string
---@return number|nil
function Tsc.AsTscPrices(itemLink)
    local held = Tsc.Copy()
    local _key, itemId = StoreUtils.KeyOfLink(itemLink)
    if not held or not itemId then
        return nil
    end
    local k = TscUtils.BlockOf(held.blocks, itemId)
    if not k or not BlockOk(held, k) then
        return nil
    end
    local getQuality = rawget(_G, "GetItemLinkFunctionalQuality") or rawget(_G, "GetItemLinkDisplayQuality")
    local ok, quality = true, 0
    if type(getQuality) == "function" then
        ok, quality = pcall(getQuality, itemLink)
    end
    local exact, whole = TscUtils.InBlock(held.blocks[k], itemId, TscUtils.TscReaderIndex(ok and tonumber(quality) or 0))
    return exact or whole
end

-- ---------------------------------------------------------------- copying, a slice a job

---@return integer the day a stamp falls on (the daily pass's day)
local function DayOf(now)
    return GSL.Daily and GSL.Daily.Today and GSL.Daily.Today(now) or math.floor(now / 86400)
end

---@return boolean due a copy is to be taken: TSC is on and read, and there is no copy, or it is of other data, of another version of TSC, or of an earlier day
local function CopyDue(now)
    -- (Through 0.36.5 also where the item list had grown past the places the copy covered, and never for a Ledger
    -- that knew no item: the copy held the item list's places. It holds every id TSC has now, whatever was scanned.)
    if not Tsc.Live() then
        return false
    end
    local held = Tsc.Copy()
    if not held then
        return true
    end
    local version = Tsc.Installed()
    return held.date ~= (LiveDate() or 0) or held.version ~= (version or 0) or DayOf(held.at) ~= DayOf(now)
end

local function Finish()
    local r = run
    local blocks, items = TscUtils.Close(r.take)
    -- (byq: how many ids TSC keeps figures by quality for, said in the log's TSC line rule, Kick; one number saved.)
    local taken = { v = TscUtils.VERSION, items = items, blocks = blocks, byq = r.take.byq, date = r.date, version = r.version, at = GetTimeStamp() }
    run = nil
    -- (The review of 0.35.0, B1, restated for ids.) A take from an empty TSC table, or one with figures for
    -- under half the ids of the copy held, is refused: the copy held stays, no alert says TSC may go, and none
    -- is begun again this UI load.
    local held = Tsc.Copy()
    if TscUtils.Refused(taken.items, held) then
        refused = true
        local kept = held and GSL.Fmt("the copy held stays (TSC Price Fetcher %d, %d items)", held.version, held.items) or "there is no copy, and none is saved"
        if taken.items == 0 then
            GSL.Log("TSC copy: not kept: TSC's table (reference date %s) gave no figure for any item id up to %d: TSC Price Fetcher is on but its price table is empty; %s", TscUtils.DateText(taken.date), r.at - 1, kept)
        else
            GSL.Log("TSC copy: not kept: TSC's table (reference date %s) gave a figure for %d item(s), under half the %d of the copy held; %s", TscUtils.DateText(taken.date), taken.items, held.items, kept)
        end
        return
    end
    if not TscUtils.Valid(taken) then
        GSL.Log("TSC copy: not kept: what was taken has not its shape (%d item(s), %d block(s)); the copy held before stays", taken.items, #taken.blocks)
        return
    end
    -- The whole copy at once: until here the one held before answered.
    Store.SetTsc(taken)
    copy, sound = taken, {}
    GSL.Count("tscCopies")
    GSL.Log("TSC copy: taken: %d item(s), ids up to %d, in %d block(s), about %.2f MB; reference date %s, TSC Price Fetcher %d; %d slice(s), %d ms of work; %s",
        taken.items, r.top, #taken.blocks, (StoreUtils.BytesOf(taken.blocks) + 64) / (1024 * 1024), TscUtils.DateText(taken.date), taken.version, r.slices,
        r.workMs + (GetGameTimeMilliseconds() - (r.startedMs or GetGameTimeMilliseconds())), GSL.MemText())
    -- (The owner, 2026-12-07: every item TSC has is copied. Was, through 0.36.5: "Guild Sales Ledger: TSC prices
    -- copied for %s items in your trader scans (data of %s): you can switch TSC Price Fetcher off.")
    Alert(GSL.Fmt("Guild Sales Ledger: TSC prices copied for %s items (TSC Price Fetcher %d): you can switch TSC Price Fetcher off.", GSL.QueryUtils.Number(taken.items), taken.version))
end

---One slice: TscUtils.SPAN item ids at most, in id order, each read off TSC's own table (which
---cannot be listed: it is a proxy that answers an id). The walk ends past the highest id found by
---TscUtils.GAP, never under TscUtils.FLOOR (TscUtils.End).
local function Slice()
    local r, data = run, LiveTable()
    if not data or Tsc.Loading() then
        run = nil
        GSL.Log("TSC copy: stopped at item id %d: TSC's table answers no longer; the copy held before stays", r.at)
        return
    end
    local take, top = r.take, r.top
    local last = math.min(r.at + TscUtils.SPAN - 1, TscUtils.End(top))
    for id = r.at, last do
        local entry = data[id]
        if type(entry) == "string" then
            top = id
            TscUtils.Add(take, id, entry)
        end
    end
    r.at, r.top = last + 1, top
    if r.at > TscUtils.End(top) then
        Finish()
    end
end

local Kick      -- below

local function Later(ms)
    if not due then
        due = true
        zo_callLater(GSL.Guard("TscRetry", Kick), ms)
    end
end

---@return boolean open, string why  the daily pass's gate (DailyActions)
local function Gate()
    if GSL.Daily and GSL.Daily.Gate then
        return GSL.Daily.Gate()
    end
    return false, "the gate is not loaded"
end

---Look at the gate: enqueue the copying's next slice where it is open, look again later where it is not.
Kick = function()
    due = false
    if queued or not arrived then
        return
    end
    local waited = GetGameTimeMilliseconds() - arrivedMs
    if waited < WAIT_AFTER_ARRIVAL_MS then
        Later(WAIT_AFTER_ARRIVAL_MS - waited)
        return
    end
    if not saidRule then
        -- The rule every TSC figure is chosen by (TscUtils.Pick), once a UI load, so an export says which build's rule
        -- the tooltips showed, with the copy's counts. (gsl-tscline: James, 2026-12-08 about 23:15, "If TSC is a
        -- mismatch with item, you just ... need to show me that it's a mismatch.")
        saidRule = true
        local held = Tsc.Copy()
        local counts = (held and held.byq) and GSL.Fmt("of the copy's %d ids (reference date %s), %d keep figures by quality, %d one figure for every quality",
            held.items, TscUtils.DateText(held.date), held.byq, held.items - held.byq) or "the copy's counts come with its next taking"
        GSL.Log("TSC line: each item's own quality's figure (the quality's own triple); where TSC keeps figures by quality for an item but none of its quality, the figure over every quality, marked (mismatch) and pricing nothing; an item TSC keeps as one (a material, a style page, a potion), its one figure unmarked; companion gear's figure over every quality always (mismatch); TSC %s; %s",
            Tsc.Live() and "on" or "off", counts)
    end
    local now = GetTimeStamp()
    local open = Gate()
    if not run then
        if Tsc.Loading() or (LiveTable() and not open) then
            Later(RETRY_MS)     -- TSC is on: its table is still being read, or the moment is not quiet yet
            return
        end
        if not Tsc.Live() then
            -- TSC is off: the copy answers. Older than a week, say so, once a UI load.
            local held = Tsc.Copy()
            local days = held and TscUtils.AgeDays(held.at, now) or 0
            if held and days > TscUtils.STALE_DAYS and not saidStale then
                if not open then
                    Later(RETRY_MS)
                    return
                end
                saidStale = true
                GSL.Log("TSC copy: taken %d day(s) ago (reference date %s) and TSC Price Fetcher is off: the alert of an old copy", days, TscUtils.DateText(held.date))
                Alert(GSL.Fmt("Guild Sales Ledger: TSC prices are %d days old: switch TSC Price Fetcher on for one session to refresh them.", days))
            end
            return
        end
        if refused or not CopyDue(now) then
            return
        end
        local version = Tsc.Installed()
        run = { at = 1, top = 0, take = TscUtils.NewTake(), date = LiveDate() or 0, version = version or 0, slices = 0, workMs = 0 }
        GSL.Log("TSC copy: begun: every item id TSC holds, %d ids a slice; reference date %s, TSC Price Fetcher %d; %s", TscUtils.SPAN, TscUtils.DateText(run.date), run.version, GSL.MemText())
    elseif not open then
        Later(RETRY_MS)
        return
    end
    queued = Query.Enqueue({
        label = "TSC copy",
        Step = function(job)
            -- (As the daily pass's slices: the queue's collection counts the pool's rise over the
            -- slices together, not from each slice's start.)
            if run and run.lastJob and run.lastJob.poolMb ~= nil then
                job.poolMb = run.lastJob.poolMb
            end
            local r = run
            if not r then
                return true     -- (the copying was let go since this slice was queued)
            end
            r.slices, r.startedMs = r.slices + 1, GetGameTimeMilliseconds()
            local ok, err = GSL.SafeCall("TscSlice", Slice)
            r.workMs = r.workMs + (GetGameTimeMilliseconds() - r.startedMs)
            if not ok then
                run = nil
                GSL.Log("TSC copy: stopped: a slice threw (%s); the copy held before stays", tostring(err))
            end
            if not run then
                -- The copying's last slice: the queue collects twice when it ends (Query's Tidy), so
                -- what the slices made is not left standing (the daily pass's way).
                job.tidy = true
            end
            return true
        end,
        Done = function(job)
            queued = nil
            if run then
                run.lastJob = job
                Kick()
            end
        end,
    })
end

---The world was entered (Main's arrival): the copy is looked at 30 s on at the soonest.
function Tsc.Arrived()
    arrived, arrivedMs = true, GetGameTimeMilliseconds()
    -- (Every change of zone is an arrival. Where a look at the gate is already due, that one looks:
    -- a second begun here ran beside it, two retrying where one does. The review of the lean-memory work, R6.)
    if not due then
        Kick()
    end
end

---@return table|nil the copying under way (tests, the log)
function Tsc.Run()
    return run
end

-- ---------------------------------------------------------------- what the settings say, and the page

---@return string the settings row's words: the copy, TSC's state, and what to do
function Tsc.SettingsText()
    local now = GetTimeStamp()
    local held = Tsc.Copy()
    local version, enabled = Tsc.Installed()
    local lines = {}
    if held then
        lines[#lines + 1] = GSL.Fmt("TSC copy: TSC Price Fetcher %d, taken %s, %d items.", held.version, TscUtils.Ago(TscUtils.AgeDays(held.at, now) or 0), held.items)
        -- (The owner, 2026-12-07: the copy holds every item TSC has. Was, through 0.36.5: "The copy holds TSC's prices
        -- for the items in your trader scans when it was taken. ..." and "A scan that adds items is copied at your next
        -- arrival while TSC is on: ... keep TSC on until the copy that follows your last scan.")
        lines[#lines + 1] = "The copy holds TSC's prices for every item TSC has, so with TSC off every item still shows its TSC price. One session with TSC on refreshes it. An item TSC itself has no price for has none here either."
    else
        lines[#lines + 1] = "TSC copy: no copy yet. It is taken while TSC Price Fetcher is switched on, half a minute after you enter the world."
    end
    if run then
        lines[#lines + 1] = GSL.Fmt("A copy is being taken: %s items so far.", GSL.QueryUtils.Number(run.take.items))
    elseif Tsc.Loading() then
        lines[#lines + 1] = "TSC Price Fetcher is switched on and still reading its prices."
    elseif Tsc.Live() then
        if held and not CopyDue(now) then
            lines[#lines + 1] = "TSC Price Fetcher is switched on; the copy is complete, so you can switch it off (the game's Add-Ons list) and save its memory. Switch it on for one session when you want fresh prices."
        else
            lines[#lines + 1] = "TSC Price Fetcher is switched on; its prices are read directly, and copied shortly."
        end
    elseif version then
        lines[#lines + 1] = GSL.Fmt("TSC Price Fetcher %d is %s: %s", version, enabled and "installed but did not load" or "switched off",
            held and "prices come from the copy. Switch it on for one session to refresh them." or "there are no TSC prices. Switch it on for one session.")
    else
        lines[#lines + 1] = held and "TSC Price Fetcher is not installed: prices come from the copy." or "TSC Price Fetcher is not installed: there are no TSC prices."
    end
    lines[#lines + 1] = GSL.Fmt("Latest Version opens TSC Price Fetcher 2's public page in the console's browser: the version there is the latest published. Yours: %s.", version and tostring(version) or "not installed")
    return table.concat(lines, "\n")
end

---Ask the game to open a web page, as LibConsoleLogger opens its page (LibConsoleLoggerWebExport's
---TryOpenUnsafeUrl): RequestOpenUnsafeURL is protected on some builds and not on others.
---@param url string
---@return boolean asked
local function OpenUrl(url)
    local request = rawget(_G, "RequestOpenUnsafeURL")
    if type(request) ~= "function" then
        return false
    end
    local protected = false
    local isProtected = rawget(_G, "IsProtectedFunction")
    if type(isProtected) == "function" then
        local ok, answer = pcall(isProtected, "RequestOpenUnsafeURL")
        protected = ok and answer == true
    end
    local secure = rawget(_G, "CallSecureProtected")
    if protected and type(secure) == "function" then
        local ok, secureOk = pcall(secure, "RequestOpenUnsafeURL", url)
        if ok and secureOk == true then
            return true
        end
        -- (Where the game's word on the protection is wrong, the plain call may still work.)
    end
    return (pcall(request, url))
end

---The settings button: TSC Price Fetcher 2's public listing page, where the latest version is shown.
---@return boolean asked
function Tsc.OpenPage()
    local asked = OpenUrl(TscUtils.PAGE_URL)
    GSL.Log("TSC page: %s (%s)", asked and "asked the game to open it" or "this client has no way to open a web page", TscUtils.PAGE_URL)
    if not asked then
        Alert("Guild Sales Ledger: this client cannot open a web page. TSC Price Fetcher 2's page: mods.bethesda.net, search TSC Price Fetcher.")
    end
    return asked
end

---@return string for /gsl status and the load line
function Tsc.StateText()
    local held = Tsc.Copy()
    local version, enabled = Tsc.Installed()
    -- (gsl-hard, 2026-12-07: "off" was said wherever TSC's table did not answer, so a TSC switched on whose
    -- table is not read yet, as at a UI load, was called off too. The add-on list's fifth answer, enabled
    -- (ESOUIDocumentation.txt, GetAddOnInfo; the game's own add-on manager reads it as select(5, ...)), tells
    -- the two apart. The owner's log of 0.37.0, "TSC Price Fetcher 126, off", was right: he says TSC Price
    -- Fetcher was switched off in that session.)
    return GSL.Fmt("TSC Price Fetcher %s, %s; copy: %s", version and tostring(version) or "not installed",
        Tsc.Loading() and "reading its table" or (Tsc.Live() and "on" or (enabled and "on, its table not read yet" or "off")),
        held and GSL.Fmt("%d items, reference date %s, taken %s", held.items, TscUtils.DateText(held.date), TscUtils.Ago(TscUtils.AgeDays(held.at, GetTimeStamp()) or 0)) or "none")
end

---Look at everything anew, as a UI load does (tests).
function Tsc.Reset()
    copy, sound, run, queued, due, arrived, saidStale, installed, last, saidRule = nil, {}, nil, nil, false, false, false, nil, nil, false
    arrivedMs = 0
    refused = false
end

GSL.Tsc = Tsc

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("TscActions")
end
