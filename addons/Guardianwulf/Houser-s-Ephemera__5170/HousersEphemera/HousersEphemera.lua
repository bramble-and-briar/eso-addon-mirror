-- Houser's Ephemera (file header from 0.2; glow retest: frost and ghost split apart, /ephemera glow next)
-- Owners mark a book (or any note, poster, menu) already in their home with an invisible tilt.
-- Marked pieces sparkle softly; visitors press E (or /ephemera read) and the paper opens in the game's book reader.
local HE = HousersEphemera
HE.name = "HousersEphemera"
HE.TEST_BUILD = false           -- release: a marked piece with no paper behind it shows nothing (true = sample pages, for testing)

-- The game stores rotations in steps of 1/65536 of a turn (measured 2026-12-03).
local STEP = 2 * math.pi / 65536
local MARK = 90                 -- roll step (mod 256) that says "this is a paper"
local RANGE = 250               -- how close (cm) a visitor must be for the prompt
local function steps(a) return zo_round((a or 0) / STEP) % 65536 end
local function check(n) return (n * 37 + 11) % 256 end   -- yaw step (mod 256) that must match the number

-- move an angle by the smallest amount (at most 128 steps, about 0.7 degrees) so its step mod 256 == target
local function nudge(a, target)
    local s = zo_round(a / STEP)
    local delta = (target - s) % 256
    if delta > 128 then delta = delta - 256 end
    return (s + delta) * STEP
end

local function say(msg) d("|c9fd6ff[Ephemera]|r " .. msg) end
local function itemName(id) return zo_strformat("<<1>>", (GetPlacedHousingFurnitureInfo(id))) end

-- The game can come back one step off (seen on yaw: asked 159, got 160), so every check allows +/-1 step,
-- and the paper number is stored as 3 x n so a one-step slip still rounds back to the right number.
local MAXN = 85
local function near1(a, b) local dd = (a - b) % 256; return dd <= 1 or dd >= 255 end

-- what paper number (if any) does this piece carry?
function HE.ReadMark(id)
    local p, y, r = HousingEditorGetFurnitureOrientation(id)
    if not p then return nil end
    if not near1(steps(r) % 256, MARK) then return nil end
    local rp = steps(p) % 256
    local n = zo_round(rp / 3)
    if n < 1 or n > MAXN or math.abs(rp - 3 * n) > 1 then return nil end
    if not near1(steps(y) % 256, check(n)) then return nil end
    return n
end

local function houseKey() return GetCurrentHouseOwner() .. "/" .. GetCurrentZoneHouseId() end

-- find the paper for number n in this house: the built-in library first, then papers you wrote,
-- then papers you imported from someone else's code. Saved papers store only their choices;
-- HE.Compose turns them into a full page (cached, since this is asked every frame for the glow).
local composed = setmetatable({}, { __mode = "k" })
local function full(spec)
    if not spec then return nil end
    local d = composed[spec]
    if not d then d = HE.Compose(spec); composed[spec] = d end
    return d
end
function HE.ForgetComposed(spec) composed[spec] = nil end
function HE.GetPaperSpec(n, key)
    key = key or houseKey()
    local owner, house = key:match("^(.-)/(%d+)$")
    local lib = HE.LIBRARY[owner] and HE.LIBRARY[owner][tonumber(house)]
    if lib and lib[n] then return lib[n], "library" end
    local mine = HE.sv.mine[key]
    if mine and mine[n] then return mine[n], "mine" end
    local wk = HE.sv.walkinRead and HE.sv.walkinRead[key]      -- 1.1: words read from the owner's decor
    if wk and wk[n] then return wk[n], "walkin" end
    local imp = HE.sv.imported[key]
    if imp and imp[n] then return imp[n], "imported" end
end
function HE.GetPaper(n)
    local spec = HE.GetPaperSpec(n)
    if spec then return full(spec) end
    if HE.TEST_BUILD then
        local key = HE.ORDER[n]
        if key then return HE.DEMOS[key], key end
    end
end
HE.HouseKey = houseKey

-- 1.2.3: the paper number belongs to the home. Before, one number was shared by every home, so a new home's
-- editor opened on paper 3 because the last paper written was number 3 somewhere else (user, Dec 12 2026).
-- A home you haven't written in starts at 1; otherwise the last number you saved or marked there.
function HE.NumberHere()
    HE.sv.numberByHouse = HE.sv.numberByHouse or {}
    return HE.sv.numberByHouse[houseKey()] or 1
end
function HE.SetNumberHere(n)
    if GetCurrentZoneHouseId() == 0 then return end
    HE.sv.numberByHouse = HE.sv.numberByHouse or {}
    HE.sv.numberByHouse[houseKey()] = n
end

---------------------------------------------------------------- owners: marking
local lastTarget
local function pollTarget()
    if GetHousingEditorMode() ~= HOUSING_EDITOR_MODE_DISABLED then
        local id = HousingEditorGetTargetInfo()
        if id and id ~= 0 then lastTarget = id end
    end
end

local function canEdit()
    return IsOwnerOfCurrentHouse() or HasAnyEditingPermissionsForCurrentHouse()
end

-- Pieces joined with the game's own furniture linking (a parent with pieces linked to it). Dec 9 2026: turning a
-- parent by script outside the editor (walk-in tilts) snapped every linked piece onto the parent's pivot, at the
-- church (hutch, cabinet, table) and Hakkvild's. Ephemera never turns a linked piece.
function HE.IsLinked(id)
    if not id then return false end
    if GetPlacedFurnitureParent(id) then return true end
    if GetPlacedFurnitureChildren(id) then return true end
    return false
end
function HE.HasLinkedPieces(id)
    return id and GetPlacedFurnitureChildren(id) ~= nil or false
end

---------------------------------------------------------------- 1.2.4 self-check: Ephemera only turns, never slides
-- (user, Dec 13 2026, after DreamerEternal's drift report) Every piece Ephemera turns is watched. Its position is
-- noted before the first turn, and if it's later found somewhere else with the housing editor closed (and you
-- haven't been editing), walk-in papers pause in that home and the owner is told. Only Ephemera's own pieces
-- (marked papers and walk-in carriers) are watched, so a home without papers costs nothing. Positions are only
-- compared within one visit: a friend with decorating rights may move things while you're away.
local SC_CM = 1                 -- smallest move that counts (cm); it must show on two checks in a row

-- Pieces that move by themselves are never turned, marked or watched (user, Dec 14 2026: "keep pets pathing out of
-- it"): anything on a path, and mounts, non-combat pets and services/assistants, which wander. A watched piece
-- that is later put on a path is simply dropped from the watch list, never reported.
HE.MOVER_CATS = { [16] = "Mounts", [25] = "Services", [33] = "Non-Combat Pets" }    -- the game's category ids
function HE.Moves(id)
    if not id then return false end
    if HousingEditorGetNumPathNodesForFurniture(id) > 0 then return true end
    local _, _, dataId = GetPlacedHousingFurnitureInfo(id)
    local cat = dataId and dataId ~= 0 and GetFurnitureDataInfo(dataId)
    return cat and HE.MOVER_CATS[cat] ~= nil or false
end
local function scList(create)
    local key = houseKey()
    if create then
        HE.sv.selfcheck = HE.sv.selfcheck or {}
        HE.sv.selfcheck[key] = HE.sv.selfcheck[key] or {}
    end
    return HE.sv.selfcheck and HE.sv.selfcheck[key]
end
local function watchPiece(id)
    if HE.sv.safetyOff or HE.Moves(id) then return end
    local x, y, z = HousingEditorGetFurnitureWorldPosition(id)
    if not x then return end
    local list = scList(true)
    local ids = Id64ToString(id)
    if not list[ids] then list[ids] = { x = x, y = y, z = z } end    -- keep the position from before the first turn
end

-- 1.2.4 /ephemera homes (user, Dec 14 2026, after DreamerEternal asked how anyone could know which homes were
-- affected): a lasting record of every home Ephemera has turned a piece in. Unlike marks and walk-in records it is
-- never cleared when papers are removed or walk-in is turned off, so "which homes could it have touched?" always
-- has an answer. Homes from before 1.2.4 are added from the marks and walk-in records still on file, date unknown.
local function touchedHome(key, id)
    HE.sv.touched = HE.sv.touched or {}
    local t = HE.sv.touched[key]
    if not t then t = { pieces = {} }; HE.sv.touched[key] = t end
    t.pieces = t.pieces or {}
    local now = GetTimeStamp()
    if not t.first and not t.before then t.first = now end
    t.last = now
    if id then t.pieces[Id64ToString(id)] = true end
end
function HE.SeedTouched()
    HE.sv.touched = HE.sv.touched or {}
    local function seed(key, ids)
        if type(key) ~= "string" or not key:find("/%d+$") then return end
        local t = HE.sv.touched[key]
        if not t then t = { pieces = {}, before = true }; HE.sv.touched[key] = t end
        t.pieces = t.pieces or {}
        for k in pairs(ids or {}) do if type(k) == "string" then t.pieces[k] = true end end
    end
    for key, m in pairs(HE.sv.marks or {}) do if next(m) then seed(key, m) end end
    for key, rec in pairs(HE.sv.walkin or {}) do if type(rec) == "table" then seed(key, rec.orig) end end
    for key, list in pairs(HE.sv.selfcheck or {}) do if next(list) then seed(key, list) end end
end

-- every turn Ephemera makes goes through here (marking, unmarking, restoring marks, walk-in tilts and putting back)
function HE.Turn(id, p, y, r)
    watchPiece(id)
    touchedHome(houseKey(), id)
    return HousingEditorRequestChangeOrientation(id, p, y, r)
end

local function houseLabel(key)
    local owner, house = key:match("^(.-)/(%d+)$")
    house = tonumber(house)
    local name = house and GetCollectibleName(GetCollectibleIdForHouse(house)) or ""
    if name == "" then name = "House " .. tostring(house) end
    name = zo_strformat("<<1>>", name)
    if owner and owner ~= GetDisplayName() then name = name .. " (" .. owner .. ")" end
    return name
end
local function day(ts) return ts and GetDateStringFromTimestamp(ts) or "?" end

-- /ephemera homes: every home Ephemera has ever turned a piece in, and what it is doing there now
function HE.ListHomes()
    local keys = {}
    for key in pairs(HE.sv.touched or {}) do keys[#keys + 1] = key end
    if #keys == 0 then
        say("Ephemera hasn't turned a single piece in any home. Your decor everywhere is exactly as you placed it.")
        return
    end
    table.sort(keys, function(a, b) return houseLabel(a) < houseLabel(b) end)
    say(string.format("Homes where Ephemera has turned pieces (%d). Any home not listed has never been touched:", #keys))
    local logs = {}
    for _, line in ipairs(HE.sv.selfcheckLog or {}) do
        for _, key in ipairs(keys) do if line:find(key, 1, true) then logs[key] = (logs[key] or 0) + 1 end end
    end
    for _, key in ipairs(keys) do
        local t = HE.sv.touched[key]
        local ever = 0
        for _ in pairs(t.pieces or {}) do ever = ever + 1 end
        local now = 0
        for _ in pairs(HE.sv.marks[key] or {}) do now = now + 1 end
        local wk = HE.sv.walkin and HE.sv.walkin[key]
        for _ in pairs(wk and wk.orig or {}) do now = now + 1 end
        local when = t.before and ("before 1.2.4" .. (t.last and (", last " .. day(t.last)) or ""))
            or (day(t.first) .. (t.last and t.last ~= t.first and (" to " .. day(t.last)) or ""))
        local status = now > 0 and string.format("%d turned now", now) or "all put back"
        local flags = ""
        if HE.sv.walkinPaused and HE.sv.walkinPaused[key] then flags = flags .. "  |cd0a050paused by the safety check|r" end
        if logs[key] then flags = flags .. string.format("  |cff8080%d safety-check report%s|r", logs[key], logs[key] == 1 and "" or "s") end
        say(string.format("  %s: %s; %d piece%s turned in all; %s%s", houseLabel(key), when, ever, ever == 1 and "" or "s", status, flags))
    end
    say("Ephemera only ever tilts pieces by a few millimetres. 1.2.0 could knock linked pieces loose; if a home above " ..
        "was used then, check its linked pieces (/ephemera find <name> helps). /ephemera homes log shows safety-check reports.")
end
-- /ephemera safety on|off: the safety check's chat warnings and pauses (user, Dec 14 2026: an easy off switch)
function HE.SafetyCommand(rest)
    rest = zo_strlower(zo_strtrim(rest or ""))
    if rest == "off" then
        HE.sv.safetyOff = true
        HE.sv.selfcheck = nil                               -- stop watching everywhere
        local n = 0
        for _ in pairs(HE.sv.walkinPaused or {}) do n = n + 1 end
        HE.sv.walkinPaused = nil
        say("Safety check off: no more watching or warnings." .. (n > 0 and string.format(" Walk-in papers carry on in the %d home%s it had paused.", n, n == 1 and "" or "s") or "") ..
            " /ephemera safety on turns it back on.")
    elseif rest == "on" then
        HE.sv.safetyOff = nil
        HE.scEditing = true                                 -- start from fresh positions
        say("Safety check on: every piece Ephemera turns is watched, and you're told if one is ever found moved.")
    else
        say("Safety check is " .. (HE.sv.safetyOff and "off" or "on") .. ". /ephemera safety off stops it, /ephemera safety on starts it again.")
    end
end

function HE.ListHomesLog()
    local log = HE.sv.selfcheckLog or {}
    if #log == 0 then say("No safety-check reports: no piece Ephemera turned has been found moved.") return end
    say(string.format("Safety-check reports (%d, newest last):", #log))
    for _, line in ipairs(log) do say("  " .. line) end
end

local function stillPlaced(id)
    local name = GetPlacedHousingFurnitureInfo(id)
    return name ~= nil and name ~= ""
end

function HE.SelfCheckFailed(ids, dist, dx, dy, dz)
    local key = houseKey()
    local name = itemName(StringToId64(ids))
    HE.sv.selfcheckLog = HE.sv.selfcheckLog or {}
    local log = HE.sv.selfcheckLog
    log[#log + 1] = string.format("%s %s  %s  %s: moved %d cm (x %+d, y %+d up/down, z %+d)  editor closed, Ephemera 1.2.4",
        GetDateStringFromTimestamp(GetTimeStamp()), GetTimeString(), key, name, zo_round(dist),
        zo_round(dx), zo_round(dy), zo_round(dz))
    while #log > 50 do table.remove(log, 1) end
    HE.sv.walkinPaused = HE.sv.walkinPaused or {}
    if HE.sv.walkinPaused[key] then return end
    HE.sv.walkinPaused[key] = true
    say(string.format("|cff8080Safety check:|r %s moved %d cm while the housing editor was closed. Ephemera had turned this piece, " ..
        "and Ephemera should only ever turn pieces, never move them, so walk-in papers are paused in this home to be safe. " ..
        "Please screenshot this and tell the addon's author. If you moved it yourself (for example with EHT), type /ephemera walkin on to carry on. " ..
        "/ephemera safety off stops these checks.",
        name, zo_round(dist)))
end

function HE.SelfCheck()
    if HE.sv.safetyOff then return end                                  -- /ephemera safety off
    if GetCurrentZoneHouseId() == 0 or not canEdit() then return end
    if not GetNextPlacedHousingFurnitureId() then return end           -- the home's pieces aren't loaded yet
    if GetHousingEditorMode() ~= HOUSING_EDITOR_MODE_DISABLED then HE.scEditing = true return end
    local fresh = HE.scEditing
    HE.scEditing = false
    local key = houseKey()
    if fresh then
        -- after editing (or on arriving): take fresh positions, and start watching pieces turned by older versions
        for ids in pairs(HE.sv.marks[key] or {}) do watchPiece(StringToId64(ids)) end
        local wk = HE.sv.walkin and HE.sv.walkin[key]
        for ids in pairs(wk and wk.orig or {}) do watchPiece(StringToId64(ids)) end
    end
    local list = scList()
    if not list then return end
    for ids, rec in pairs(list) do
        local id = StringToId64(ids)
        local x, y, z = HousingEditorGetFurnitureWorldPosition(id)
        if not x or not stillPlaced(id) or HE.Moves(id) then
            list[ids] = nil                                  -- picked up, or now on a path: nothing to watch
        elseif fresh then
            rec.x, rec.y, rec.z, rec.seen = x, y, z, nil
        else
            local dx, dy, dz = x - rec.x, y - rec.y, z - rec.z
            local dist = zo_sqrt(dx * dx + dy * dy + dz * dz)
            if dist >= SC_CM then
                rec.seen = (rec.seen or 0) + 1
                if rec.seen >= 2 then
                    HE.SelfCheckFailed(ids, dist, dx, dy, dz)
                    rec.x, rec.y, rec.z, rec.seen = x, y, z, nil
                end
            else
                rec.seen = nil
            end
        end
    end
end

function HE.Mark(id, n)
    if not canEdit() then say("You can only mark papers in a home you can decorate.") return end
    if not id then say("Open the housing editor and look at the book first (aim the crosshair at it).") return end
    if HE.HasLinkedPieces(id) then
        say("Other pieces are linked to this one, and turning it can knock them loose. Unlink them first, or mark a different book.")
        return
    end
    if HE.Moves(id) then
        say("This piece moves by itself (it's on a path, or it's a pet, mount or assistant), so it can't carry a paper. Mark a different piece.")
        return
    end
    n = tonumber(n) or 1
    if n < 1 or n > MAXN then say("Paper numbers go from 1 to " .. MAXN .. ".") return end
    local p, y, r = HousingEditorGetFurnitureOrientation(id)
    local key = houseKey()
    HE.sv.marks[key] = HE.sv.marks[key] or {}
    local ids = Id64ToString(id)
    if not HE.sv.marks[key][ids] then HE.sv.marks[key][ids] = { p = p, y = y, r = r } end  -- remember the true original
    local res = HE.Turn(id, nudge(p, 3 * n), nudge(y, check(n)), nudge(r, MARK))
    if res ~= HOUSING_REQUEST_RESULT_SUCCESS then say("The game refused the change (" .. tostring(res) .. ").") return end
    HE.sv.marks[key][ids].n = n
    HE.sv.marks[key][ids].gone = nil
    HE.SetNumberHere(n)
    -- the same paper on two pieces works (both open it), but is usually a slip: say so, and how to undo it
    for otherIds, rec in pairs(HE.sv.marks[key]) do
        if otherIds ~= ids and rec.n == n then
            say(string.format("Paper %d is also on %s. To take it off one, aim at that piece in the housing editor and press Mark book again (or pick it up).",
                n, itemName(StringToId64(otherIds))))
            break
        end
    end
    local paper, sample = HE.GetPaper(n)
    say(string.format("Marked %s as paper %d%s.", itemName(id), n,
        paper and (": " .. (paper.title ~= "" and paper.title or sample or "untitled")) or " (no text yet)"))
    zo_callLater(HE.Scan, 1200)
end

function HE.Unmark(id)
    if not canEdit() or not id then say("Look at the marked piece in the housing editor first.") return end
    local key, ids = houseKey(), Id64ToString(id)
    local saved = HE.sv.marks[key] and HE.sv.marks[key][ids]
    if HE.HasLinkedPieces(id) then
        say("Other pieces are linked to this one, and turning it can knock them loose. Unlink them first.")
        return
    end
    local p, y, r = HousingEditorGetFurnitureOrientation(id)
    if saved then p, y, r = saved.p, saved.y, saved.r
    else r = nudge(r, 0) end                       -- no record: just break the mark
    HE.Turn(id, p, y, r)
    if saved then HE.sv.marks[key][ids] = nil end
    say("Unmarked " .. itemName(id) .. (saved and ", back to exactly how it was." or "."))
    zo_callLater(HE.Scan, 1200)
end

-- mark whatever the housing editor's crosshair was last on (used by the editor's Mark button)
function HE.MarkAimed(n)
    pollTarget()
    if not lastTarget or GetHousingEditorMode() == HOUSING_EDITOR_MODE_DISABLED then return false end
    if HE.ReadMark(lastTarget) == tonumber(n) then HE.Unmark(lastTarget) return true end   -- 1.2.3: press again to unmark
    HE.Mark(lastTarget, n)
    return true
end

function HE.ToggleMarkOnTarget()
    pollTarget()
    local id = lastTarget
    if not id then say("Open the housing editor and aim at a book first.") return end
    if HE.ReadMark(id) then HE.Unmark(id) else HE.Mark(id, HE.NumberHere()) end
end

-- Moving or rotating a marked piece in the housing editor saves a fresh rotation and wipes the hidden mark.
-- In homes you can decorate, once you're out of the editor, put the mark back on the piece's new rotation.
-- (A piece picked up into the inventory and placed again is a new piece to the game, so it can't be followed.)
-- 1.2.3: a marked piece picked up into the inventory gives up its paper. The game gives a piece back its old id
-- when it's placed again, so before this the mark came back on its own and there was no way to take a paper off
-- a book you'd marked by mistake (GusThermopyle, Dec 12 2026). Gone from the home on two checks in a row
-- (the house rescans every 5 s, editor open or not) = picked up, so the record is dropped.
function HE.ForgetPickedUp()
    if GetCurrentZoneHouseId() == 0 or not canEdit() then return end
    if not GetNextPlacedHousingFurnitureId() then return end           -- the home's pieces aren't loaded yet
    -- only judge while nothing is in hand: a piece being moved must never count as picked up
    local mode = GetHousingEditorMode()
    if mode ~= HOUSING_EDITOR_MODE_DISABLED and mode ~= HOUSING_EDITOR_MODE_SELECTION
        and mode ~= HOUSING_EDITOR_MODE_BROWSE then return end
    local key = houseKey()
    local marks = HE.sv.marks[key]
    if not marks then return end
    for ids, rec in pairs(marks) do
        local name = GetPlacedHousingFurnitureInfo(StringToId64(ids))
        if name == nil or name == "" then
            rec.gone = (rec.gone or 0) + 1
            if rec.gone >= 2 then
                marks[ids] = nil
                if rec.n then say(string.format("A piece marked as paper %d was picked up, so its mark is cleared. Placing it again won't bring the paper back (mark it again if you want it).", rec.n)) end
            end
        else
            rec.gone = nil
        end
    end
end

function HE.RestoreMarks()
    if GetCurrentZoneHouseId() == 0 or not canEdit() then return end
    if GetHousingEditorMode() ~= HOUSING_EDITOR_MODE_DISABLED then return end
    local marks = HE.sv.marks[houseKey()]
    if not marks then return end
    local now = GetFrameTimeSeconds()
    -- 1.3.1 (Dec 16 2026): a mark that won't take is tried 5 times per visit, not every 15 seconds for as long as you're home
    HE.markTries = HE.markTries or {}
    local tries = HE.markTries
    for ids, rec in pairs(marks) do
        if tries[ids] and HE.ReadMark(StringToId64(ids)) == rec.n then tries[ids] = nil end
        if rec.n and (tries[ids] or 0) < 5 and (not rec.lastFix or now - rec.lastFix > 15) then
            local id = StringToId64(ids)
            local p, y, r = HousingEditorGetFurnitureOrientation(id)
            if p and not rec.gone and HE.ReadMark(id) ~= rec.n and not HE.HasLinkedPieces(id) then
                rec.lastFix = now
                tries[ids] = (tries[ids] or 0) + 1
                rec.p, rec.y, rec.r = p, y, r          -- its new rotation becomes the one "unmark" goes back to
                local res = HE.Turn(id, nudge(p, 3 * rec.n), nudge(y, check(rec.n)), nudge(r, MARK))
                if res == HOUSING_REQUEST_RESULT_SUCCESS then
                    say(string.format("Restored the hidden mark on %s (paper %d).", itemName(id), rec.n))
                end
            end
        end
    end
end

---------------------------------------------------------------- visitors: finding and reading
HE.papers = {}     -- { id, n, x, y, z }  (x, y, z: where its glow sits; px, py, pz: the piece's own anchor)

-- 1.3.0 (user and GusThermopyle, Dec 14 2026): the glows were drawn a book's height above the piece's anchor,
-- which is at its base. On a pile of books, or a piece sunk into the floor with one book showing, the glow ended
-- up inside the pile or underground. Now, on any piece taller than a book, the glow sits on the piece's highest
-- part instead, worked out from its size and tilt, so it does the same for every visitor with no setup. Ordinary
-- books and papers are left exactly where they were.
local BOOK_TOP = 6          -- cm: about how far a lying book's top is above its anchor; the glows were tuned to that
local function glowSpot(id, x, y, z)
    local x1, y1, z1, x2, y2, z2 = HousingEditorGetFurnitureLocalBounds(id)
    if not x1 then return x, y, z end
    local pitch, yaw, roll = HousingEditorGetFurnitureOrientation(id)
    pitch, yaw, roll = pitch or 0, yaw or 0, roll or 0
    local cp, sp, cy, sy, cr, sr = math.cos(pitch), math.sin(pitch), math.cos(yaw), math.sin(yaw), math.cos(roll), math.sin(roll)
    -- the piece's corners turned as the piece is (roll, then pitch, then yaw), in cm from its anchor
    local pts = {}
    for _, a in ipairs({ x1, x2 }) do for _, b in ipairs({ y1, y2 }) do for _, c in ipairs({ z1, z2 }) do
        local px, py, pz = a * 100, b * 100, c * 100
        px, py = px * cr - py * sr, px * sr + py * cr
        py, pz = py * cp - pz * sp, py * sp + pz * cp
        px, pz = px * cy + pz * sy, -px * sy + pz * cy
        pts[#pts + 1] = { px, py, pz }
    end end end
    local top, bottom = -1e9, 1e9
    for _, q in ipairs(pts) do top = math.max(top, q[2]); bottom = math.min(bottom, q[2]) end
    if top <= 10 then return x, y, z end                     -- a book or a paper: as before
    -- 1.3.1 (GusThermopyle, Dec 15 2026): a low stack of books (10 to 25 cm) still glowed at its foot
    if top <= 25 then return x, y + top - BOOK_TOP, z end
    -- across: the middle of its highest part (the corners in its top quarter)
    local band, sx, sz, n = top - 0.25 * (top - bottom), 0, 0, 0
    for _, q in ipairs(pts) do if q[2] >= band then sx, sz, n = sx + q[1], sz + q[3], n + 1 end end
    return x + sx / n, y + top - BOOK_TOP, z + sz / n
end
HE.GlowSpot = glowSpot

-- moved by hand (/ephemera moveglow): cm in the world's own directions, per home and piece. Kept on this
-- computer for now; visitors will see it once the walk-in format carries it (planned with 1.2.5)
local function nudgeFor(id)
    local h = HE.sv and HE.sv.glowNudge and HE.sv.glowNudge[houseKey()]
    return h and h[Id64ToString(id)]
end

-- A ghost: 1.3.1 (Dec 15 2026, GusThermopyle's Mountain Top Retreat). Any piece tilted by hand has about 1 chance in
-- 7,000 of landing on the paper mark's angles, so a home built from hundreds of tilted rocks can show a paper nobody
-- made. A mark with no words, that you didn't make, on something nobody reads (rocks and plants, structures, effects,
-- mounts, services, pets, or anything over 3 m) is left out: no glow, no message. Once it has words it counts.
local GHOST_CATS = { [12] = true, [13] = true, [14] = true, [16] = true, [25] = true, [33] = true }
local GHOST_SIZE = 3
function HE.IsGhost(e)
    if HE.GetPaper(e.n) then return false end
    local mine = HE.sv.marks[houseKey()]
    if mine and mine[Id64ToString(e.id)] then return false end
    local _, _, dataId = GetPlacedHousingFurnitureInfo(e.id)
    if dataId and dataId ~= 0 and GHOST_CATS[GetFurnitureDataInfo(dataId)] then return true end
    local x1, y1, z1, x2, y2, z2 = HousingEditorGetFurnitureLocalBounds(e.id)
    return x1 ~= nil and math.max(x2 - x1, y2 - y1, z2 - z1) > GHOST_SIZE
end

function HE.Scan()
    HE.papers = {}
    if GetCurrentZoneHouseId() == 0 then return end
    HE.ForgetPickedUp()
    HE.SelfCheck()          -- 1.2.4: before anything is turned this round
    local id = GetNextPlacedHousingFurnitureId()
    while id do
        local n = HE.ReadMark(id)
        if n then
            local x, y, z = HousingEditorGetFurnitureWorldPosition(id)
            local gx, gy, gz = x, y, z
            if x then
                gx, gy, gz = glowSpot(id, x, y, z)
                local nd = nudgeFor(id)
                if nd then gx, gy, gz = gx + (nd[1] or 0), gy + (nd[2] or 0), gz + (nd[3] or 0) end
            end
            table.insert(HE.papers, { id = id, n = n, x = gx, y = gy, z = gz, px = x, py = y, pz = z })
        end
        id = GetNextPlacedHousingFurnitureId(id)
    end
    HE.RestoreMarks()
    -- remember which papers this home has (with words you can read), so the collection can say "2 of 5 found"
    local seen = {}
    for _, e in ipairs(HE.papers) do if HE.GetPaperSpec(e.n) then seen[e.n] = true end end
    if next(seen) then HE.sv.seen[houseKey()] = seen end
    if HE.Walkin and canEdit() then HE.Walkin.Maintain() end     -- 1.1: owners keep the words in their decor
    -- 1.1 walk-in papers: a visitor reads the words from the owner's decor once per visit (no code needed)
    if not HE.walkinTried and not IsOwnerOfCurrentHouse() and #HE.papers > 0 and HE.Walkin then
        HE.walkinTried = true
        local papers, why = HE.Walkin.ReadHome()
        HE.walkinWhy = why
        if papers then
            HE.sv.walkinRead = HE.sv.walkinRead or {}
            HE.sv.walkinRead[houseKey()] = papers
            seen = {}
            for _, e in ipairs(HE.papers) do if HE.GetPaperSpec(e.n) then seen[e.n] = true end end
            if next(seen) then HE.sv.seen[houseKey()] = seen end
        end
    end
    for i = #HE.papers, 1, -1 do if HE.IsGhost(HE.papers[i]) then table.remove(HE.papers, i) end end
    -- a visitor in a home whose papers they don't have the words for yet: say so once per visit,
    -- so it never looks like the addon is broken (walk-in reading found nothing: too long for the decor, or the owner
    -- hasn't been home since installing 1.1)
    if not HE.missingTold and not canEdit() then
        local missing = 0
        for _, e in ipairs(HE.papers) do if not HE.GetPaperSpec(e.n) then missing = missing + 1 end end
        if missing > 0 then
            HE.missingTold = true
            local owner = GetCurrentHouseOwner() or "the owner"
            if HE.walkinWhy == "newer" then
                say(string.format("This home has %d paper%s for you, written with a newer Houser's Ephemera. Update the addon (Minion or ESOUI) to read %s.",
                    missing, missing == 1 and "" or "s", missing == 1 and "it" or "them"))
            else
                say(string.format("This home has %d paper%s waiting for you, but %s words aren't in your game yet. Ask %s for their Ephemera code, then type /ephemera import (or use the parchment button).",
                    missing, missing == 1 and "" or "s", missing == 1 and "its" or "their", owner))
            end
        end
    end
end

-- is paper n on a piece in this home right now?
function HE.IsMarkedHere(n)
    local id = GetNextPlacedHousingFurnitureId()
    while id do
        if HE.ReadMark(id) == n then return true end
        id = GetNextPlacedHousingFurnitureId(id)
    end
    return false
end

local near     -- the paper you are standing next to
local inGameView
local function findNear()
    if #HE.papers == 0 or IsUnitInCombat("player") then return nil end
    local _, px, py, pz = GetUnitRawWorldPosition("player")
    local best, bestD
    for _, e in ipairs(HE.papers) do
        -- measured across the floor, so posters high on a wall still count (height is allowed separately)
        local d = zo_sqrt((e.x - px)^2 + (e.z - pz)^2)
        if d <= RANGE and math.abs(e.y - py) <= 350 and HE.GetPaper(e.n) and (not bestD or d < bestD) then best, bestD = e, d end
    end
    return best
end

-- No on-screen box (it would pull attention from the house itself). Instead:
--  * a soft glow wraps each marked piece (drawn in the 3D world, faces the camera)
--  * walking up to one prints a single quiet line in chat
local announced = {}   -- papers already greeted during this visit (cleared when you arrive in a zone)

local world, sparkles = nil, {}
local function makeWorld()
    -- set up the way EHT sets up its effects window: a 1x1 anchored window that is never hidden
    world = WINDOW_MANAGER:CreateTopLevelWindow("HousersEphemeraWorld")
    world:SetHidden(false)
    world:SetDimensions(1, 1)
    world:SetMouseEnabled(false)
    world:SetClampedToScreen(false)
    world:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, -10, -10)
    world:Create3DRenderSpace()
    world:SetDrawLayer(DL_BACKGROUND)
    world:SetDrawTier(DT_LOW)
end

-- A soft, shifting glow around each marked piece, in the style of EHT's "Ethereal Glow":
-- three faint additive layers of the game's own highlight texture, each turning slowly
-- at its own speed around a slightly different centre, so the light seems to breathe.
local GLOW_TEX = HE.TEX .. "glow.dds"   -- our own soft halo with a bright core (the game's highlight was too faint)
local ADD, MIX = TEX_BLEND_MODE_ADD, TEX_BLEND_MODE_ALPHA
-- Glow styles. Each has three layers {r, g, b, alpha, blend}; "add" layers make light,
-- "mix" layers paint darkness (that's how the black ooze can exist at all).
-- pulse = how fast it breathes, depth = how much; heart = a double-beat pulse.
HE.GLOWS = {
    gold     = { pulse = 1.3, depth = 0.15, layers = { {1.00, 0.86, 0.58, 0.30, ADD}, {1.00, 0.78, 0.48, 0.26, ADD}, {1.00, 0.93, 0.74, 0.22, ADD} } },
    -- ghost: pale silver-lavender, big and soft, fades almost away and back, and drifts slowly up and down
    -- (user: "just a white spotlight") now a faint glow, with misty wisps curling up off the cover
    ghost    = { pulse = 0.35, depth = 0.50, bob = 8, scale = 1.3, extra = "wisps", layers = { {0.75, 0.80, 1.00, 0.12, ADD}, {0.60, 0.65, 0.95, 0.08, ADD}, {0.90, 0.92, 1.00, 0.05, ADD} } },
    sinister = { pulse = 1.1, depth = 0.40, heart = true, layers = { {1.00, 0.12, 0.08, 0.38, ADD}, {0.75, 0.03, 0.03, 0.34, ADD}, {1.00, 0.30, 0.18, 0.20, ADD} } },
    -- ooze/mora: a sickly halo of light on the outside (biggest layer), with darkness pooling in the middle (smaller layers)
    ooze     = { pulse = 0.45, depth = 0.25, flutter = 1, extra = "bubbles", layers = { {0.45, 0.85, 0.25, 0.28, ADD}, {0.02, 0.01, 0.03, 0.65, MIX}, {0.10, 0.02, 0.12, 0.55, MIX} } },
    mora     = { pulse = 0.55, depth = 0.30, flutter = 3, extra = "tentacles", layers = { {0.25, 0.95, 0.45, 0.24, ADD}, {0.02, 0.05, 0.03, 0.60, MIX}, {0.45, 1.00, 0.35, 0.16, ADD} } },
    -- frost: strong icy blue, smaller and crisper, holds steady, with quick white glints like light on ice
    frost    = { pulse = 0.9, depth = 0.08, glint = 2, scale = 0.85, extra = "flake", layers = { {0.15, 0.65, 1.00, 0.30, ADD}, {0.60, 0.85, 1.00, 0.16, ADD}, {0.05, 0.45, 1.00, 0.16, ADD} } },
    -- snowfall: the frost glow with tiny flakes drifting down over the book
    -- (user: no spotlight, the snow is the star) a steady faint cool light, no pulse, no glints
    snowfall = { pulse = 0.9, depth = 0, scale = 1.3, extra = "snow", layers = { {0.45, 0.72, 1.00, 0.12, ADD}, {0.65, 0.85, 1.00, 0.08, ADD}, {0.40, 0.65, 1.00, 0.06, ADD} } },
    arcane   = { pulse = 1.0, depth = 0.25, layers = { {0.70, 0.40, 1.00, 0.30, ADD}, {0.45, 0.30, 1.00, 0.26, ADD}, {0.95, 0.65, 1.00, 0.18, ADD} } },
    -- green (user, for Bosmer / Green Pact books): dappled green-gold light, vines with leaves, fireflies
    green    = { pulse = 0.5, depth = 0.20, flutter = 2, extra = "green", scale = 1.1, layers = { {0.45, 0.85, 0.25, 0.14, ADD}, {0.85, 0.80, 0.35, 0.10, ADD}, {0.35, 0.75, 0.30, 0.08, ADD} } },
    -- water (user idea): a puddle on the cover, a drop falling into it every few seconds, rings spreading out
    water    = { pulse = 0.6, depth = 0.15, extra = "water", scale = 1.1, layers = { {0.30, 0.65, 0.85, 0.10, ADD}, {0.45, 0.80, 0.95, 0.07, ADD}, {0.25, 0.55, 0.80, 0.05, ADD} } },
    -- sea (user: "a tiny galleon rocking on top of a book about sea elves"): glowing ship outline riding rolling waves
    sea      = { pulse = 0.5, depth = 0.15, extra = "sea", scale = 1.1, layers = { {0.20, 0.65, 0.75, 0.10, ADD}, {0.35, 0.80, 0.85, 0.07, ADD}, {0.20, 0.55, 0.70, 0.05, ADD} } },
    -- bloom (user: "a gorgeous high elf mini flower garden for love stories"): blush pink-gold light, flowers opening, drifting petals, gold pollen
    bloom    = { pulse = 0.6, depth = 0.15, extra = "bloom", scale = 1.1, layers = { {1.00, 0.70, 0.75, 0.10, ADD}, {1.00, 0.85, 0.60, 0.07, ADD}, {1.00, 0.75, 0.85, 0.05, ADD} } },
    -- watcher (user: "red blinking glowing eyes peering back at the guest... like the book is a witch's familiar"):
    -- darkness pooling on the cover, a faint red glow, and a pair of eyes that watch you, blink, glance and move
    watcher  = { pulse = 0.4, depth = 0.20, extra = "eyes", scale = 1.0, layers = { {0.55, 0.05, 0.05, 0.10, ADD}, {0.03, 0.01, 0.02, 0.55, MIX}, {0.02, 0.00, 0.01, 0.45, MIX} } },
    -- mimic (user: "an old D&D favourite... a monster mouth opening and snapping closed"): jaws on the cover
    mimic    = { pulse = 0.5, depth = 0.15, extra = "mimic", scale = 1.0, layers = { {0.60, 0.15, 0.10, 0.08, ADD}, {0.03, 0.01, 0.01, 0.35, MIX}, {0.45, 0.10, 0.12, 0.05, ADD} } },
    -- fire: what festive used to be (user: "looks like fire, perfect for another glow"), now with a flame flicker
    fire     = { pulse = 1.6, depth = 0.25, flutter = 3, extra = "embers", layers = { {1.00, 0.25, 0.06, 0.30, ADD}, {1.00, 0.55, 0.10, 0.26, ADD}, {1.00, 0.85, 0.45, 0.22, ADD} } },
    -- festive: a soft warm twinkle, with confetti or a sparkler over the book (/ephemera festive confetti | sparkler)
    festive  = { pulse = 2.4, depth = 0.15, extra = "festive", scale = 1.2, layers = { {1.00, 0.90, 0.70, 0.12, ADD}, {1.00, 0.95, 0.85, 0.08, ADD}, {1.00, 1.00, 0.95, 0.05, ADD} } },
}
HE.GLOW_ORDER = { "gold", "ghost", "sinister", "ooze", "mora", "frost", "snowfall", "arcane", "fire", "festive", "green", "water", "sea", "bloom", "watcher", "mimic" }
local SHAPE = {   -- size (metres), turn speed and centre of each of the three layers
    { size = 1.70, speed = 1 / 30, cx = 0.50, cy = 0.56 },
    { size = 1.30, speed = -1 / 26, cx = 0.55, cy = 0.47 },
    { size = 0.95, speed = 1 / 22, cx = 0.45, cy = 0.47 },
}
-- Turn a texture's picture by moving its corner coordinates (EHT does it this way;
-- SetTextureRotation may not work on textures drawn in the 3D world).
local function spin(t, theta, cx, cy)
    local c, sn = math.cos(theta), math.sin(theta)
    local function corner(x, y) return cx + x * c - y * sn, cy + x * sn + y * c end
    t:SetVertexUV(1, corner(-0.5, -0.5))
    t:SetVertexUV(2, corner(0.5, -0.5))
    t:SetVertexUV(4, corner(-0.5, 0.5))
    t:SetVertexUV(8, corner(0.5, 0.5))
end
local function unspin(t)
    t:SetVertexUV(1, 0, 0); t:SetVertexUV(2, 1, 0); t:SetVertexUV(4, 0, 1); t:SetVertexUV(8, 1, 1)
end

local function glowFor(i)
    local g = sparkles[i]
    if not g then
        g = {}
        for k, L in ipairs(SHAPE) do
            local t = WINDOW_MANAGER:CreateControl("HousersEphemeraGlow" .. i .. "_" .. k, world, CT_TEXTURE)
            t:SetTexture(GLOW_TEX)
            t:ClearAnchors()
            t:SetAnchor(CENTER, world, CENTER, 0, 0)
            t:SetAddressMode(TEX_MODE_CLAMP)
            t:SetTextureReleaseOption(RELEASE_TEXTURE_AT_ZERO_REFERENCES)
            t:SetHidden(true)
            t:Create3DRenderSpace()
            t:Set3DLocalDimensions(L.size, L.size)
            t:Set3DRenderSpaceUsesDepthBuffer(true)
            g[k] = t
        end
        sparkles[i] = g
    end
    return g
end

-- Extra effects that sit on top of a glow: a pulsing snowflake, or falling snow.
local extras = {}
local SNOW_N = 12
local function make3D(name, tex)
    local t = WINDOW_MANAGER:CreateControl(name, world, CT_TEXTURE)
    t:SetTexture(HE.TEX .. tex)
    t:ClearAnchors()
    t:SetAnchor(CENTER, world, CENTER, 0, 0)
    t:SetAddressMode(TEX_MODE_CLAMP)
    t:SetHidden(true)
    t:Create3DRenderSpace()
    t:Set3DRenderSpaceUsesDepthBuffer(false)
    t:SetBlendMode(ADD)
    return t
end
local function extrasFor(i)
    local x = extras[i]
    if not x then
        x = { halo = make3D("HousersEphemeraFlakeHalo" .. i, "glow.dds"), flake = make3D("HousersEphemeraFlake" .. i, "snowflake.dds"), glints = {}, snow = {} }
        for k = 1, 6 do x.glints[k] = make3D("HousersEphemeraGlint" .. i .. "_" .. k, "glint.dds") end
        -- festive: confetti pieces and sparkler sparks
        local COLOURS = { {0.95, 0.15, 0.15}, {0.15, 0.80, 0.30}, {1.00, 0.80, 0.25}, {1, 1, 1}, {0.95, 0.15, 0.15}, {0.15, 0.80, 0.30} }
        x.confetti, x.sparks = {}, {}
        for k = 1, 16 do
            local c = make3D("HousersEphemeraConfetti" .. i .. "_" .. k, "confetti.dds")
            c:SetBlendMode(MIX)                               -- solid paper colours, not light
            c.col = COLOURS[(k - 1) % #COLOURS + 1]
            c.lane = (math.random() - 0.5); c.speed = 0.16 + math.random() * 0.10; c.phase = math.random()
            c.spin = 3 + math.random() * 5; c.sway = math.random() * 6.28
            x.confetti[k] = c
        end
        -- mora: tentacles, each a chain of soft dots; ooze: bubbles
        x.tent, x.bubbles = {}, {}
        for k = 1, 5 do
            local T = { base = (k - 3) * 7 + (math.random() - 0.5) * 4, h = 28 + math.random() * 16,
                        phase = math.random() * 6.28, speed = 1.2 + math.random() * 0.8, lean = (k - 3) * 0.12, seg = {} }
            for j = 1, 36 do   -- 36 overlapping segments so each tentacle reads as one smooth shape
                T.seg[j] = make3D("HousersEphemeraTent" .. i .. "_" .. k .. "_" .. j, "tentdot.dds")
            end
            T.spots, T.motes = {}, {}
            for j = 1, 4 do   -- glowing spots along the length (bioluminescence)
                T.spots[j] = make3D("HousersEphemeraSpot" .. i .. "_" .. k .. "_" .. j, "snowdot.dds")
                T.spots[j].u = 0.22 + 0.17 * (j - 1) + (math.random() - 0.5) * 0.06
                T.spots[j].phase = math.random() * 6.28
            end
            for j = 1, 2 do   -- motes that drift up off the tentacle
                T.motes[j] = make3D("HousersEphemeraMote" .. i .. "_" .. k .. "_" .. j, "snowdot.dds")
                T.motes[j].life = 2.5 + math.random() * 1.5; T.motes[j].phase = math.random(); T.motes[j].u = 0.3 + math.random() * 0.6
            end
            x.tent[k] = T
        end
        for k = 1, 9 do
            local b = make3D("HousersEphemeraBubble" .. i .. "_" .. k, "snowflake.dds")
            b:SetTexture(HE.TEX .. "bubble.dds")
            b.side = (math.random() - 0.5) * 30; b.life = 1.8 + math.random() * 1.6; b.phase = math.random(); b.max = 0.04 + math.random() * 0.05
            x.bubbles[k] = b
        end
        x.core = make3D("HousersEphemeraSparkCore" .. i, "glow.dds")
        -- fire: embers; festive firework: a rocket with a short trail, and a burst of stars
        -- green: vines (chains of segments) with leaves, and fireflies
        x.vines, x.flies = {}, {}
        x.knot = make3D("HousersEphemeraKnot" .. i, "knot.dds")
        x.ship = make3D("HousersEphemeraShip" .. i, "galleon.dds")
        x.eyeShadow = make3D("HousersEphemeraEyeShadow" .. i, "glow.dds"); x.eyeShadow:SetBlendMode(MIX)
        -- mimic: dark maw, upper jaw, lower jaw (same picture turned upside down), tongue on top
        x.maw = make3D("HousersEphemeraMaw" .. i, "tentdot.dds"); x.maw:SetBlendMode(MIX)   -- a solid dark oval, not a soft glow
        x.jawU = make3D("HousersEphemeraJawU" .. i, "teeth.dds"); x.jawU:SetBlendMode(MIX)
        x.jawL = make3D("HousersEphemeraJawL" .. i, "teeth.dds"); x.jawL:SetBlendMode(MIX)
        x.jawL:SetVertexUV(1, 1, 1); x.jawL:SetVertexUV(2, 0, 1); x.jawL:SetVertexUV(4, 1, 0); x.jawL:SetVertexUV(8, 0, 0)
        x.tongue = make3D("HousersEphemeraTongue" .. i, "tongue.dds"); x.tongue:SetBlendMode(MIX)
        -- a snaky tongue: a chain of overlapping round segments, plus two for the forked tip
        x.tsegs = {}
        for k = 1, 80 do x.tsegs[k] = make3D("HousersEphemeraTSeg" .. i .. "_" .. k, "tentdot.dds"); x.tsegs[k]:SetBlendMode(MIX) end
        x.tfork = { make3D("HousersEphemeraTForkA" .. i, "tentdot.dds"), make3D("HousersEphemeraTForkB" .. i, "tentdot.dds") }
        for _, t in ipairs(x.tfork) do t:SetBlendMode(MIX) end
        -- explicit layers: maw at the bottom, jaws above it, tongue on top (creation order and distance weren't enough)
        x.maw:SetDrawLevel(1); x.jawU:SetDrawLevel(2); x.jawL:SetDrawLevel(2)
        for _, t in ipairs(x.tsegs) do t:SetDrawLevel(4) end
        for _, t in ipairs(x.tfork) do t:SetDrawLevel(4) end
        -- (user ref, Dec 6 18:22) glaring almond eyes with a hot core and a red glow round them; one picture, mirrored
        x.eyes = { make3D("HousersEphemeraEyeL" .. i, "eyeball2.dds"), make3D("HousersEphemeraEyeR" .. i, "eyeball2.dds") }
        x.eyeGlows = { make3D("HousersEphemeraEyeGlowL" .. i, "glow.dds"), make3D("HousersEphemeraEyeGlowR" .. i, "glow.dds") }
        x.pupils = { make3D("HousersEphemeraPupilL" .. i, "pupil2.dds"), make3D("HousersEphemeraPupilR" .. i, "pupil2.dds") }
        for _, t in ipairs(x.pupils) do t:SetBlendMode(MIX) end
        x.look, x.lookTarget, x.lookNext = 0, 0, 0     -- where the pupils point (-1 left .. 0 at you .. 1 right)
        -- bloom: little flowers on stems, loose petals, pollen
        local FCOL = { {1.00, 0.70, 0.80}, {1.00, 0.97, 0.90}, {0.85, 0.75, 1.00}, {1.00, 0.88, 0.55}, {1.00, 0.62, 0.72}, {0.98, 0.94, 1.00} }
        x.flowers, x.petals, x.pollen = {}, {}, {}
        for k = 1, 6 do
            local F = { side = (k - 3.5) * 6.5 + (math.random() - 0.5) * 2.5, h = 7 + math.random() * 12, period = 8 + math.random() * 4,
                        ph = (k - 1) / 6 + math.random() * 0.08, col = FCOL[k], size = 0.055 + math.random() * 0.025, stem = {} }
            for j = 1, 6 do F.stem[j] = make3D("HousersEphemeraStem" .. i .. "_" .. k .. "_" .. j, "tentdot.dds"); F.stem[j]:SetBlendMode(MIX) end
            F.bud = make3D("HousersEphemeraBud" .. i .. "_" .. k, "bud.dds"); F.bud:SetBlendMode(MIX)
            F.flower = make3D("HousersEphemeraFlower" .. i .. "_" .. k, "flower.dds"); F.flower:SetBlendMode(MIX)
            -- lilies mode: flat flower + flat pad (two copies of each, facing opposite ways, so one side always shows)
            F.pad = { make3D("HousersEphemeraPadA" .. i .. "_" .. k, "lilypad.dds"), make3D("HousersEphemeraPadB" .. i .. "_" .. k, "lilypad.dds") }
            F.lily = { make3D("HousersEphemeraLilyA" .. i .. "_" .. k, "flower.dds"), make3D("HousersEphemeraLilyB" .. i .. "_" .. k, "flower.dds") }
            for _, t in ipairs(F.lily) do t:SetBlendMode(MIX) end
            for _, t in ipairs(F.pad) do t:SetBlendMode(MIX) end
            local ang = (k - 1) / 6 * 2 * math.pi + (math.random() - 0.5) * 0.5   -- scattered round the cover, not clumped
            local rad = (k == 1) and 0 or (7 + math.random() * 5)
            F.px, F.pz = math.cos(ang) * rad, math.sin(ang) * rad * 0.8
            F.turn = math.random() * 6.28
            x.flowers[k] = F
        end
        x.pondWet = { make3D("HousersEphemeraPondA" .. i, "puddle.dds"), make3D("HousersEphemeraPondB" .. i, "puddle.dds") }
        x.pondRing = { make3D("HousersEphemeraPondRingA" .. i, "ring.dds"), make3D("HousersEphemeraPondRingB" .. i, "ring.dds") }
        for k = 1, 6 do
            local pt = make3D("HousersEphemeraPetal" .. i .. "_" .. k, "petal.dds"); pt:SetBlendMode(MIX)
            pt.side = (math.random() - 0.5) * 50; pt.life = 5 + math.random() * 3; pt.phase = math.random(); pt.spin = 1 + math.random() * 1.5
            pt.col = FCOL[(k - 1) % 3 + 1]
            x.petals[k] = pt
        end
        for k = 1, 8 do
            local po = make3D("HousersEphemeraPollen" .. i .. "_" .. k, "snowdot.dds")
            po.a = math.random() * 6.28; po.b = math.random() * 6.28; po.sp = 0.2 + math.random() * 0.25
            x.pollen[k] = po
        end
        x.waves = { make3D("HousersEphemeraWaveA" .. i, "wave.dds"), make3D("HousersEphemeraWaveB" .. i, "wave.dds") }
        for _, w in ipairs(x.waves) do w:SetAddressMode(TEX_MODE_WRAP) end   -- so the wave line can scroll endlessly
        x.knotEcho = make3D("HousersEphemeraKnotEcho" .. i, "knot.dds")
        for k = 1, 4 do
            local V = { base = (k - 2.5) * 9 + (math.random() - 0.5) * 3, h = 24 + math.random() * 12, phase = math.random() * 6.28,
                        lean = (k - 2.5) * 0.18, curl = (k % 2 == 0) and 1 or -1, seg = {}, leaves = {} }
            for j = 1, 60 do V.seg[j] = make3D("HousersEphemeraVine" .. i .. "_" .. k .. "_" .. j, "tentdot.dds"); V.seg[j]:SetBlendMode(MIX) end
            for j = 1, 4 do
                local lf = make3D("HousersEphemeraLeaf" .. i .. "_" .. k .. "_" .. j, "leaf.dds")
                lf:SetBlendMode(MIX); lf.u = 0.25 + 0.2 * (j - 1); lf.side = (j % 2 == 0) and 1 or -1; lf.phase = math.random() * 6.28
                V.leaves[j] = lf
            end
            x.vines[k] = V
        end
        for k = 1, 6 do
            local f = make3D("HousersEphemeraFly" .. i .. "_" .. k, "snowdot.dds")
            f.a = math.random() * 6.28; f.b = math.random() * 6.28; f.sp = 0.25 + math.random() * 0.25; f.blink = 2 + math.random() * 2.5; f.ph = math.random()
            x.flies[k] = f
        end
        -- water: puddle (two copies so one side always faces up), drop, ripple rings (two-sided too), splash droplets
        x.puddle = { make3D("HousersEphemeraPuddleA" .. i, "puddle.dds"), make3D("HousersEphemeraPuddleB" .. i, "puddle.dds") }
        x.wet = { make3D("HousersEphemeraWetA" .. i, "puddle.dds"), make3D("HousersEphemeraWetB" .. i, "puddle.dds") }
        x.drop = make3D("HousersEphemeraDrop" .. i, "snowdot.dds")
        x.rings, x.splash = {}, {}
        for k = 1, 3 do x.rings[k] = { make3D("HousersEphemeraRingA" .. i .. "_" .. k, "ring.dds"), make3D("HousersEphemeraRingB" .. i .. "_" .. k, "ring.dds") } end
        for k = 1, 6 do local sp = make3D("HousersEphemeraSplash" .. i .. "_" .. k, "snowdot.dds"); sp.ang = math.pi * (0.15 + 0.7 * (k - 1) / 5); x.splash[k] = sp end
        x.embers, x.rocket, x.stars, x.wisps = {}, {}, {}, {}
        for k = 1, 7 do
            local w = make3D("HousersEphemeraWisp" .. i .. "_" .. k, "glow.dds")
            w.side = (k - 4) * 5 + (math.random() - 0.5) * 4; w.life = 3.5 + math.random() * 2.5; w.phase = math.random()
            w.sway = math.random() * 6.28; w.curl = (math.random() < 0.5) and -1 or 1
            x.wisps[k] = w
        end
        for k = 1, 16 do
            local em = make3D("HousersEphemeraEmber" .. i .. "_" .. k, "snowdot.dds")
            em.side = (math.random() - 0.5) * 34; em.life = 1.3 + math.random() * 1.2; em.phase = math.random()
            em.sway = math.random() * 6.28; em.rise = 35 + math.random() * 25; em.sz = 0.018 + math.random() * 0.016
            x.embers[k] = em
        end
        for k = 1, 6 do x.rocket[k] = make3D("HousersEphemeraRocket" .. i .. "_" .. k, "snowdot.dds") end
        for k = 1, 28 do
            local st = make3D("HousersEphemeraStar" .. i .. "_" .. k, "glint.dds")
            st.ang = (k - 1) / 28 * 2 * math.pi + (math.random() - 0.5) * 0.15; st.v = 0.85 + math.random() * 0.3
            x.stars[k] = st
        end
        for k = 1, 22 do
            local sp = make3D("HousersEphemeraSpark" .. i .. "_" .. k, "glint.dds")
            sp.ang = math.random() * 2 * math.pi; sp.v = 35 + math.random() * 35
            sp.life = 0.45 + math.random() * 0.45; sp.phase = math.random()
            x.sparks[k] = sp
        end
        for k = 1, SNOW_N do
            x.snow[k] = make3D("HousersEphemeraSnow" .. i .. "_" .. k, "snowdot.dds")
            -- each flake gets its own lane, speed, size and start time
            x.snow[k].lane = (k - 0.5) / SNOW_N - 0.5 + (math.random() - 0.5) * 0.06
            x.snow[k].speed = 0.22 + math.random() * 0.12
            x.snow[k].phase = math.random()
            x.snow[k].sz = 0.035 + math.random() * 0.035
            x.snow[k].sway = math.random() * 6.28
        end
        extras[i] = x
    end
    return x
end
local function allExtras(fn)
    for _, x in pairs(extras) do
        fn(x.halo); fn(x.flake); fn(x.core)
        for _, t in ipairs(x.confetti) do fn(t) end
        for _, t in ipairs(x.sparks) do fn(t) end
        for _, T in ipairs(x.tent) do
            for _, t in ipairs(T.seg) do fn(t) end
            for _, t in ipairs(T.spots) do fn(t) end
            for _, t in ipairs(T.motes) do fn(t) end
        end
        for _, t in ipairs(x.embers) do fn(t) end
        for _, t in ipairs(x.wisps) do fn(t) end
        for _, V in ipairs(x.vines) do for _, t in ipairs(V.seg) do fn(t) end; for _, t in ipairs(V.leaves) do fn(t) end end
        for _, t in ipairs(x.flies) do fn(t) end
        fn(x.eyeShadow); fn(x.eyes[1]); fn(x.eyes[2]); fn(x.pupils[1]); fn(x.pupils[2]); fn(x.eyeGlows[1]); fn(x.eyeGlows[2])
        fn(x.maw); fn(x.jawU); fn(x.jawL); fn(x.tongue)
        for _, t in ipairs(x.tsegs) do fn(t) end
        fn(x.tfork[1]); fn(x.tfork[2])
        fn(x.knot); fn(x.knotEcho); fn(x.ship); fn(x.waves[1]); fn(x.waves[2])
        for _, F in ipairs(x.flowers) do
            fn(F.bud); fn(F.flower); for _, t in ipairs(F.stem) do fn(t) end
            fn(F.lily[1]); fn(F.lily[2]); fn(F.pad[1]); fn(F.pad[2])
        end
        fn(x.pondWet[1]); fn(x.pondWet[2]); fn(x.pondRing[1]); fn(x.pondRing[2])
        for _, t in ipairs(x.petals) do fn(t) end
        for _, t in ipairs(x.pollen) do fn(t) end
        fn(x.puddle[1]); fn(x.puddle[2]); fn(x.wet[1]); fn(x.wet[2]); fn(x.drop)
        for _, R in ipairs(x.rings) do fn(R[1]); fn(R[2]) end
        for _, t in ipairs(x.splash) do fn(t) end
        for _, t in ipairs(x.rocket) do fn(t) end
        for _, t in ipairs(x.stars) do fn(t) end
        for _, t in ipairs(x.bubbles) do fn(t) end
        for _, t in ipairs(x.glints) do fn(t) end
        for _, t in ipairs(x.snow) do fn(t) end
    end
end

-- EHT destroys and recreates its 3D render spaces every time you arrive in a zone;
-- render spaces made before a loading screen can stop drawing, so we do the same.
function HE.RefreshWorld()
    if not world then return end
    world:Destroy3DRenderSpace()
    world:Create3DRenderSpace()
    for i = 1, #sparkles do
        for k, t in ipairs(sparkles[i]) do
            t:Destroy3DRenderSpace()
            t:Create3DRenderSpace()
            t:Set3DLocalDimensions(SHAPE[k].size, SHAPE[k].size)
            t:Set3DRenderSpaceUsesDepthBuffer(true)
        end
    end
    allExtras(function(t) t:Destroy3DRenderSpace(); t:Create3DRenderSpace(); t:Set3DRenderSpaceUsesDepthBuffer(false) end)
end

local function glowStyle(paper)
    return HE.GLOWS[HE.sv.glowPreview or ""] or HE.GLOWS[paper.glow or ""] or HE.GLOWS.gold
end

local function drawSparkles()
    local show = HE.sv.sparkles ~= false and #HE.papers > 0 and inGameView()
    if not world then return end
    for i = 1, #sparkles do for _, t in ipairs(sparkles[i]) do t:SetHidden(true) end end
    allExtras(function(t) t:SetHidden(true) end)
    if not show then return end
    local heading = GetPlayerCameraHeading()
    local now = GetFrameTimeSeconds()
    HE._dt = math.max(0, math.min(0.1, now - (HE._lastFrame or now))); HE._lastFrame = now
    for i, e in ipairs(HE.papers) do
        local paper = HE.GetPaper(e.n)
        if paper then
            local G = glowStyle(paper)
            local wave = math.sin(now * G.pulse * 2 + i)
            if G.heart then  -- lub-dub: two quick beats, then a rest
                local ph = (now * G.pulse) % 1
                wave = (ph < 0.12 and 1) or (ph > 0.22 and ph < 0.32 and 0.6) or -0.6
            end
            local breathe = 1 - G.depth + G.depth * wave
            local _, px, _, pz = GetUnitRawWorldPosition("player")
            local dx, dz = px - e.x, pz - e.z
            local len = math.max(1, zo_sqrt(dx * dx + dz * dz))
            -- with depth on, pull the glow toward you so the book/table don't bury it; with depth off, keep it centred on the book
            local pull = HE.sv.glowDepth and math.min(40, len * 0.5) or math.min(8, len * 0.5)
            local fade = 1 - zo_clamp((len - 500) / 700, 0, 1)   -- full within 5 m, gone by 12 m (so it can't shine across the house)
            local lift = 15 + (G.bob or 0) * math.sin(now * 0.6 + i)   -- ghost drifts up and down
            local x, y, z = WorldPositionToGuiRender3DPosition(e.x + dx / len * pull, e.y + lift, e.z + dz / len * pull)
            if HE.sv.debug and now - (HE._lastGlowReport or 0) > 3 then
                HE._lastGlowReport = now
                say(string.format("glow %d at world %d,%d,%d -> render %.2f,%.2f,%.2f heading %.2f", i, e.x, e.y, e.z, x, y, z, heading))
                local t1 = sparkles[i] and sparkles[i][1]
                if t1 then
                    local ox, oy, oz = t1:Get3DRenderSpaceOrigin()
                    say(string.format("layer1: loaded=%s hidden=%s alpha=%.2f 3d=%s origin=%.2f,%.2f,%.2f world hidden=%s",
                        tostring(t1:IsTextureLoaded()), tostring(t1:IsHidden()), t1:GetAlpha(), tostring(t1:Has3DRenderSpace()),
                        ox or -1, oy or -1, oz or -1, tostring(world:IsHidden())))
                end
            end
            for k, t in ipairs(glowFor(i)) do
                local L, C = SHAPE[k], G.layers[k]
                local mode = HE._glowTest and "test" or "glow"
                if t._mode ~= mode then   -- only swap pictures when the mode changes
                    t._mode = mode
                    if mode == "test" then
                        t:SetTexture(HE.TEX .. "sparkle.dds")
                        t:Set3DLocalDimensions(1.5, 1.5)
                    else
                        t:SetTexture(GLOW_TEX)
                    end
                end
                -- depth on = walls and furniture can hide the glow (normal); off = always drawn on top
                -- depth off by default: with depth on, the table cuts the glow with a hard line.
                -- (/ephemera glowdepth turns it back on if the glow showing through walls bothers you)
                t:Set3DRenderSpaceUsesDepthBuffer(mode ~= "test" and HE.sv.glowDepth == true)
                if mode ~= "test" then
                    local sz = L.size * (HE.sv.glowSize or 1) * (G.scale or 1)
                    t:Set3DLocalDimensions(sz, sz)
                end
                if mode == "test" then
                    t:SetBlendMode(MIX)
                    t:SetColor(k == 1 and 1 or 0.4, k == 2 and 1 or 0.4, k == 3 and 1 or 0.4, 1)  -- 1 red, 2 green, 3 blue
                else
                    t:SetBlendMode(C[5])
                    t:SetColor(C[1], C[2], C[3], 1)
                end
                t:Set3DRenderSpaceOrigin(x, y, z)
                if HE._glowTest then
                    -- test three ways of facing: red = camera heading, green = the opposite way, blue = lying flat
                    if k == 1 then t:Set3DRenderSpaceOrientation(0, heading, 0)
                    elseif k == 2 then t:Set3DRenderSpaceOrientation(0, heading + math.pi, 0)
                    else t:Set3DRenderSpaceOrientation(math.pi / 2, 0, 0) end
                else
                    t:Set3DRenderSpaceOrientation(0, heading + math.pi, 0)   -- the green star's way: facing you
                end
                if HE._glowTest then unspin(t)
                else spin(t, 2 * math.pi * ((now * L.speed + i * 0.17) % 1), L.cx, L.cy) end
                local flick = 1
                if G.flutter == k then   -- an uneven, restless flicker on the green light
                    flick = 0.55 + 0.45 * math.abs(math.sin(now * 6.1 + i) * math.sin(now * 2.3 + 1.7 * i))
                elseif G.glint == k then   -- mostly dim, with brief bright glints
                    local s = math.abs(math.sin(now * 3.3 + i) * math.sin(now * 5.9 + 2 * i))
                    flick = 0.4 + 1.0 * s ^ 6
                end
                t:SetAlpha(HE._glowTest and 1 or math.min(1, C[4] * (C[5] == MIX and 1.1 or 2.2) * breathe * flick * (HE.sv.glowBright or 1)) * fade)   -- darkening layers boosted less, or they turn into a solid black disc
                t:SetHidden(false)
            end
            if G.extra and not HE._glowTest then
                local X = extrasFor(i)
                local facing = heading + math.pi
                local rx, rz = dz / len, -dx / len          -- sideways (left-right as you look at the book)
                local bx, bz = e.x + dx / len * (pull + 4), e.z + dz / len * (pull + 4)   -- just in front of the glow
                if G.extra == "flake" then
                    -- a hollow ice snowflake resting on the cover. Modes (/ephemera flake):
                    --   glow    = it breathes with a soft icy halo
                    --   glisten = it holds still and tiny star glints flash on its tips, one at a time
                    --   both    = glow + glisten (glisten is the default: user loved it, "very magical")
                    local mode = (HE.sv.glowPreview and HE.sv.flakeMode) or (paper.glow == "frost" and paper.glowMode) or HE.sv.flakeMode or "glisten"
                    local sz = 0.42 * (HE.sv.glowSize or 1)
                    local cx, cy, cz = bx, e.y + 12, bz
                    local bright = fade * (HE.sv.glowBright or 1)
                    local beat = 0.5 + 0.5 * math.sin(now * 1.6 + i)        -- slow breath, about every 4 s
                    local function place(t, ox, oy, size)
                        t:Set3DLocalDimensions(size, size)
                        t:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(cx + rx * ox, cy + oy, cz + rz * ox))
                        t:Set3DRenderSpaceOrientation(0, facing, 0)
                        t:SetHidden(false)
                    end
                    local glowing = mode ~= "glisten"
                    -- the flake itself
                    X.flake:SetColor(0.80, 0.93, 1, 1)
                    X.flake:SetAlpha(math.min(1, (glowing and (0.55 + 0.40 * beat) or 0.85) * bright))
                    place(X.flake, 0, 0, sz)
                    -- soft icy halo behind it (glow mode)
                    if glowing then
                        X.halo:SetColor(0.55, 0.82, 1, 1)
                        X.halo:SetAlpha(math.min(1, (0.25 + 0.35 * beat) * bright))
                        place(X.halo, 0, 0, sz * 1.9)
                    end
                    -- glints on the six tips, taking turns (glisten mode)
                    if mode ~= "glow" then
                        local rad = 47 * sz                              -- tips sit at 47% of the flake's width from its centre (cm)
                        for k, g in ipairs(X.glints) do
                            local ph = (now / 4.2 + k * 0.37 + i * 0.13) % 1
                            if ph < 0.16 then
                                local pop = math.sin(math.pi * ph / 0.16)   -- 0 -> 1 -> 0
                                local ang = math.rad(90 + 60 * (k - 1))
                                g:SetColor(1, 1, 1, 1)
                                g:SetAlpha(math.min(1, pop * 1.2 * bright))
                                place(g, math.cos(ang) * rad, math.sin(ang) * rad, (0.06 + 0.08 * pop) * (HE.sv.glowSize or 1))
                            end
                        end
                    end
                elseif G.extra == "festive" then
                    local bright = fade * (HE.sv.glowBright or 1)
                    local gs = HE.sv.glowSize or 1
                    local fmode = (HE.sv.glowPreview and HE.sv.festiveMode) or (paper.glow == "festive" and paper.glowMode) or HE.sv.festiveMode or "confetti"
                    if fmode == "firework" then
                        -- a small rocket streaks up from the book, bursts into a ring of coloured stars that droop and fade;
                        -- a new one every 3.4 seconds, in a different colour each time
                        local PAL = { {1, 0.25, 0.2}, {0.3, 1, 0.4}, {1, 0.85, 0.3}, {0.5, 0.7, 1}, {1, 0.45, 0.9} }
                        local cyc = now / 3.4 + i * 0.37
                        local n0 = math.floor(cyc)
                        local t = (cyc - n0) * 3.4
                        local col = PAL[n0 % #PAL + 1]
                        local col2 = PAL[(n0 + 2) % #PAL + 1]
                        local top = 85 * gs
                        local function put(tx, sx, sy, sz)
                            tx:Set3DLocalDimensions(sz, sz)
                            tx:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(bx + rx * sx, e.y + 5 + sy, bz + rz * sx))
                            tx:Set3DRenderSpaceOrientation(0, facing, 0)
                            tx:SetHidden(false)
                        end
                        if t < 0.7 then
                            local h = top * (1 - (1 - t / 0.7) ^ 2)              -- fast at first, slowing at the top
                            for k, r in ipairs(X.rocket) do                       -- head plus a fading trail of sparks
                                local lag = (k - 1) * 0.035
                                local hk = top * (1 - (1 - math.max(0, t - lag) / 0.7) ^ 2)
                                r:SetColor(1, 0.9 - 0.08 * k, 0.6 - 0.08 * k, 1)
                                r:SetAlpha(math.min(1, (1 - (k - 1) / #X.rocket) * bright))
                                put(r, 1.5 * math.sin(k * 2.1 + now * 30), hk, (0.03 - 0.003 * k) * gs)
                            end
                        elseif t < 2.6 then
                            local tb = (t - 0.7) / 1.9                            -- 0 -> 1 over the burst
                            local spread = 32 * gs * (1 - (1 - tb) ^ 3)           -- shoots out fast, then hangs
                            for k, st in ipairs(X.stars) do
                                local c = (k % 3 == 0) and col2 or col
                                st:SetColor(c[1], c[2], c[3], 1)
                                local twinkle = tb > 0.6 and (0.6 + 0.4 * math.sin(now * 25 + k)) or 1
                                st:SetAlpha(math.min(1, (1 - tb) ^ 1.3 * 1.4 * twinkle * bright))
                                put(st, math.cos(st.ang) * spread * st.v, top + math.sin(st.ang) * spread * st.v - 22 * gs * tb * tb, (0.06 - 0.025 * tb) * gs)
                            end
                            if tb < 0.15 then                                     -- a brief flash at the burst
                                X.core:SetColor(col[1], col[2], col[3], 1)
                                X.core:SetAlpha(math.min(1, (1 - tb / 0.15) * 0.8 * bright))
                                put(X.core, 0, top, 0.3 * gs)
                            end
                        end
                    elseif fmode == "confetti" then
                        -- paper confetti fluttering down from about 70 cm above the book, tumbling as it falls
                        for _, c in ipairs(X.confetti) do
                            local t01 = (now * c.speed + c.phase) % 1
                            local side = c.lane * 70 * gs + 7 * math.sin(now * 1.7 + c.sway)
                            local tumble = math.abs(math.cos(now * c.spin + c.sway))   -- edge-on and back again
                            local a = math.min(1, t01 * 6, (1 - t01) * 5)
                            c:SetColor(c.col[1], c.col[2], c.col[3], 1)
                            c:SetAlpha(0.95 * a * bright)
                            c:Set3DLocalDimensions(0.05 * gs, 0.028 * gs * (0.15 + 0.85 * tumble))
                            c:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(bx + rx * side, e.y + 75 - 70 * t01, bz + rz * side))
                            c:Set3DRenderSpaceOrientation(0, facing, math.sin(now * c.spin * 0.5 + c.sway) * 0.8)
                            c:SetHidden(false)
                        end
                    else
                        -- a sparkler: a hot white-gold point 30 cm above the book throwing sparks that arc and fade
                        local hx, hy, hz = bx, e.y + 30, bz
                        local flick = 0.8 + 0.2 * math.sin(now * 23 + i) * math.sin(now * 17)
                        X.core:SetColor(1, 0.9, 0.6, 1)
                        X.core:SetAlpha(math.min(1, 0.9 * flick * bright))
                        X.core:Set3DLocalDimensions(0.22 * gs, 0.22 * gs)
                        X.core:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(hx, hy, hz))
                        X.core:Set3DRenderSpaceOrientation(0, facing, 0)
                        X.core:SetHidden(false)
                        for _, sp in ipairs(X.sparks) do
                            local t = ((now + sp.phase * sp.life * 3) % sp.life)
                            if t < 0.02 then sp.ang = math.random() * 2 * math.pi end   -- new direction each burst
                            local u = t / sp.life                                    -- 0 -> 1 over its life
                            local ox = math.cos(sp.ang) * sp.v * 1.5 * t * gs
                            local oy = math.sin(sp.ang) * sp.v * 1.5 * t * gs - 60 * t * t  -- a little gravity
                            sp:SetColor(1, 0.95 - 0.45 * u, 0.7 - 0.6 * u, 1)        -- white-gold cooling to orange
                            sp:SetAlpha(math.min(1, (1 - u) * 1.8 * bright))
                            local sz = (0.09 - 0.05 * u) * gs
                            sp:Set3DLocalDimensions(sz, sz)
                            sp:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(hx + rx * ox, hy + oy, hz + rz * ox))
                            sp:Set3DRenderSpaceOrientation(0, facing, 0)
                            sp:SetHidden(false)
                        end
                    end
                elseif G.extra == "tentacles" then
                    -- tentacles rising from the cover and waving: smooth inky bodies, glowing green tips,
                    -- bioluminescent spots along the length, and motes drifting up off them (so they read in a dark room)
                    local gs, bright = HE.sv.glowSize or 1, fade * (HE.sv.glowBright or 1)
                    local function dot(t, side, up, sz)
                        t:Set3DLocalDimensions(sz, sz)
                        t:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(bx + rx * side, e.y + 4 + up, bz + rz * side))
                        t:Set3DRenderSpaceOrientation(0, facing, 0)
                        t:SetHidden(false)
                    end
                    for _, T in ipairs(X.tent) do
                        -- where along the tentacle is point u (0 = root, 1 = tip)?
                        local function at(u)
                            local wave = math.sin(now * T.speed - u * 3.2 + T.phase)   -- a wave travelling up, wider toward the tip
                            return (T.base + (T.lean * T.h + 9 * wave) * u ^ 1.4) * gs, (T.h * u - 4 * u * u * math.abs(wave)) * gs
                        end
                        local n = #T.seg
                        for j, sgm in ipairs(T.seg) do
                            local u = ((j - 1) / (n - 1)) ^ 0.75             -- segments packed closer toward the thin tip
                            local side, up = at(u)
                            local tip = u > 0.86
                            sgm:SetBlendMode(tip and ADD or MIX)
                            if tip then
                                local g = (u - 0.86) / 0.14
                                sgm:SetColor(0.30, 1.0, 0.45, 1)
                                sgm:SetAlpha(math.min(1, (0.35 + 0.5 * g) * (0.7 + 0.3 * math.sin(now * 3 + T.phase)) * bright))
                            else
                                sgm:SetColor(0.02 + 0.03 * u, 0.06 + 0.10 * u, 0.04 + 0.05 * u, 1)   -- inky black at the root, deep sickly green higher up
                                sgm:SetAlpha(math.min(1, 0.95 * bright))
                            end
                            dot(sgm, side, up, (0.042 * (1 - u) ^ 0.8 + 0.009) * gs)
                        end
                        for _, sp in ipairs(T.spots) do
                            local side, up = at(sp.u)
                            local beat = 0.5 + 0.5 * math.sin(now * 1.8 + sp.phase)
                            sp:SetBlendMode(ADD)
                            sp:SetColor(0.35, 1.0, 0.5, 1)
                            sp:SetAlpha(math.min(1, (0.25 + 0.6 * beat) * bright))
                            dot(sp, side, up, (0.03 * (1 - sp.u) + 0.012) * gs)
                        end
                        for _, m in ipairs(T.motes) do
                            local t01 = (now / m.life + m.phase) % 1
                            if t01 < 0.02 then m.u = 0.3 + math.random() * 0.6 end
                            local side, up = at(m.u)
                            m:SetBlendMode(ADD)
                            m:SetColor(0.45, 1.0, 0.55, 1)
                            m:SetAlpha(math.min(1, math.min(t01 * 6, 1 - t01) * 0.8 * bright))
                            dot(m, side + 4 * math.sin(now * 1.1 + m.phase * 9) * t01, up + 18 * t01 * gs, 0.014 * gs)
                        end
                    end
                elseif G.extra == "bubbles" then
                    -- sickly green bubbles swelling on the cover, wobbling, rising a little and popping
                    local gs, bright = HE.sv.glowSize or 1, fade * (HE.sv.glowBright or 1)
                    for _, b in ipairs(X.bubbles) do
                        local u = ((now / b.life) + b.phase) % 1
                        local size, a
                        if u < 0.85 then size = b.max * (u / 0.85) ^ 0.6; a = 0.9
                        else local p = (u - 0.85) / 0.15; size = b.max * (1 + 0.6 * p); a = 0.9 * (1 - p) end   -- pop: a quick swell and vanish
                        local wob = 1 + 0.08 * math.sin(now * 9 + b.phase * 20)
                        b:SetColor(0.55, 0.95, 0.30, 1)
                        b:SetAlpha(math.min(1, a * bright))
                        b:Set3DLocalDimensions(size * gs * wob, size * gs / wob)
                        b:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(bx + rx * b.side * gs, e.y + 3 + 10 * u * gs + size * 50, bz + rz * b.side * gs))
                        b:Set3DRenderSpaceOrientation(0, facing, 0)
                        b:SetHidden(false)
                    end
                elseif G.extra == "green" then
                    -- slim vines creeping up from the cover, swaying slowly and curling at the tips, leaves opening and closing,
                    -- and fireflies drifting and blinking around the book
                    local gs, bright = HE.sv.glowSize or 1, fade * (HE.sv.glowBright or 1)
                    local function put(t, side, up, w, h, roll)
                        t:Set3DLocalDimensions(w, h)
                        t:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(bx + rx * side, e.y + 4 + up, bz + rz * side))
                        t:Set3DRenderSpaceOrientation(0, facing, roll or 0)
                        t:SetHidden(false)
                    end
                    local gmode = (HE.sv.glowPreview and HE.sv.greenMode) or (paper.glow == "green" and paper.glowMode) or HE.sv.greenMode or "vines"
                    if gmode == "knot" then
                        -- the heartwood knot of a living tree glowing on the cover; an echo of its rings
                        -- swells slowly outward and fades, like a tree adding a year
                        local beat = (now / 4.5 + i * 0.2) % 1
                        local base = 0.40 * gs
                        X.knot:SetColor(0.70, 1.0, 0.40, 1)
                        X.knot:SetAlpha(math.min(1, (0.60 + 0.15 * math.sin(now * 1.4 + i)) * bright))
                        put(X.knot, 0, 8, base, base)
                        X.knotEcho:SetColor(0.85, 1.0, 0.55, 1)
                        X.knotEcho:SetAlpha(math.min(1, (1 - beat) ^ 2 * 0.45 * bright))
                        put(X.knotEcho, 0, 8, base * (1 + 0.25 * beat), base * (1 + 0.25 * beat))
                    end
                    for _, V in ipairs(gmode == "vines" and X.vines or {}) do
                        -- walk up the vine: the direction leans, sways gently, and curls hard near the tip
                        local n, step = #V.seg, V.h / #V.seg * gs
                        local sx, sy, pts = V.base * gs, 0, {}
                        for j = 1, n do
                            local u = (j - 1) / (n - 1)
                            local dir = V.lean + 0.25 * math.sin(now * 0.5 + V.phase - u * 1.5) * u + V.curl * 2.6 * u ^ 4
                            sx, sy = sx + math.sin(dir) * step, sy + math.cos(dir) * step
                            pts[j] = { sx, sy, dir }
                            local sgm = V.seg[j]
                            sgm:SetColor(0.30 - 0.12 * u, 0.20 + 0.40 * u, 0.10 + 0.05 * u, 1)    -- bark brown at the root to fresh green
                            sgm:SetAlpha(math.min(1, 0.95 * bright))
                            local sz = (0.022 * (1 - u) + 0.010) * gs
                            put(sgm, sx, sy, sz, sz)
                        end
                        for _, lf in ipairs(V.leaves) do
                            local p = pts[math.max(1, math.floor(lf.u * (n - 1)) + 1)]
                            local open = 0.75 + 0.25 * math.sin(now * 0.7 + lf.phase)            -- slowly opening and closing
                            local roll = -p[3] + lf.side * (0.9 * open)                          -- angled out from the stem
                            local L = (0.05 + 0.02 * (1 - lf.u)) * gs
                            lf:SetColor(0.25, 0.55 + 0.15 * lf.u, 0.18, 1)
                            lf:SetAlpha(math.min(1, 0.95 * bright))
                            put(lf, p[1] + lf.side * math.cos(p[3]) * L * 40, p[2] + L * 25, L * 0.6 * open, L, roll)
                        end
                    end
                    for _, f in ipairs(X.flies) do   -- fireflies in both modes
                        local side = 26 * gs * math.sin(now * f.sp + f.a) * math.cos(now * f.sp * 0.7 + f.b)
                        local up = (18 + 14 * math.sin(now * f.sp * 1.3 + f.b)) * gs
                        local ph = (now / f.blink + f.ph) % 1
                        local on = ph < 0.45 and math.sin(math.pi * ph / 0.45) or 0                -- glow up, glow down, rest dark
                        f:SetColor(0.85, 1.0, 0.35, 1)
                        f:SetAlpha(math.min(1, on * 1.1 * bright))
                        put(f, side, up, 0.035 * gs, 0.035 * gs)
                    end
                elseif G.extra == "mimic" then
                    -- rests closed (teeth interlocked), twitches, slowly creaks open, tongue lolls out... then SNAPS shut and shudders
                    local gs, bright = HE.sv.glowSize or 1, fade * (HE.sv.glowBright or 1)
                    local P = 6.5
                    local t = (now + i * 1.7) % P
                    local open, shake = 0, 0
                    if t < 3.6 then
                        open = (t > 1.9 and t < 2.3) and 0.12 * math.sin(math.pi * (t - 1.9) / 0.4) or 0   -- a little twitch
                    elseif t < 4.7 then
                        local u = (t - 3.6) / 1.1; open = u * u * (3 - 2 * u)                          -- creaking open
                    elseif t < 6.0 then
                        open = 1 + 0.05 * math.sin((t - 4.7) * 9)                                      -- holding, breathing
                    elseif t < 6.07 then
                        open = 1 - (t - 6.0) / 0.07                                                    -- SNAP
                    else
                        open = 0; shake = 1 - (t - 6.07) / (P - 6.07)                                  -- shudder after the snap
                    end
                    local jx = shake > 0 and 0.9 * shake * math.sin(now * 70) or 0
                    local cyU = 7 * gs                                                                 -- centre of the mouth above the cover (cm)
                    local fx, fz = dx / len, dz / len                                                 -- toward the visitor
                    local function put(tx, side, up, w, h, roll, fwd)
                        fwd = fwd or 0                                                                 -- layers sort by distance, so nudge them apart
                        tx:Set3DLocalDimensions(w, h)
                        tx:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(bx + rx * side + fx * fwd, e.y + 4 + up, bz + rz * side + fz * fwd))
                        tx:Set3DRenderSpaceOrientation(0, facing, roll or 0)
                        tx:SetHidden(false)
                    end
                    local W, H = 0.30 * gs, 0.1125 * gs                                                -- jaw picture is 256 x 96
                    local gap = 4.2 * open * gs
                    -- the dark of the mouth fills the whole space between the jaws (gums sit ~3 cm from the centre each side)
                    X.maw:SetColor(0.07, 0.01, 0.02, 1)
                    X.maw:SetAlpha(math.min(1, (open > 0.02 and 0.95 or 0) * bright))
                    -- reaches all the way to the gums: the jaw pictures are 11.25 cm tall, gums along their outer edge
                    -- the oval's soft edge eats ~20% of its height, so it is made generous enough to tuck under both gum lines
                    local mawH = (2 * (3.2 * gs + gap) + 10 * gs) * math.min(1, open * 3) / 100
                    put(X.maw, jx, cyU - 0.5 * gs, W * 0.96, mawH, 0, -3)
                    X.jawU:SetColor(1, 1, 1, 1); X.jawL:SetColor(1, 1, 1, 1)
                    X.jawU:SetAlpha(math.min(1, bright)); X.jawL:SetAlpha(math.min(1, bright))
                    put(X.jawU, jx, cyU + 3.2 * gs + gap, W, H)
                    put(X.jawL, jx, cyU - 3.2 * gs - gap, W, H)
                    if open > 0.25 then
                        -- the tongue slithers out: it grows with the opening, a wave runs down it, curving side to side
                        -- wider toward the tip, and it tapers to a little forked end
                        local u = math.min(1, (open - 0.25) / 0.6)
                        local L = (4 + 16 * u) * gs                                   -- length in cm
                        local n = #X.tsegs
                        local px, py = jx, cyU
                        local last
                        for k, sg in ipairs(X.tsegs) do
                            local v = (k - 1) / (n - 1)                               -- 0 at the root, 1 at the tip
                            local side = jx + (1.0 + 5.5 * v) * math.sin(now * 5 - v * 7) * gs
                            local down = cyU + 1.5 * gs - L * v                     -- starts inside the mouth
                            local w = (0.032 - 0.010 * v) * gs                         -- stays thick enough at the tip to stay smooth
                            sg:SetColor(0.45 - 0.08 * v, 0.12, 0.32 + 0.05 * v, 1)   -- deep purple, a little bluer toward the tip
                            sg:SetAlpha(math.min(1, u * 1.4 * bright))
                            put(sg, side, down, w, w, 0, 4)
                            last = { side, down }
                        end
                        -- forked tip
                        for f, sg in ipairs(X.tfork) do
                            local dir = (f == 1) and -1 or 1
                            sg:SetColor(0.38, 0.11, 0.36, 1)
                            sg:SetAlpha(math.min(1, u * 1.4 * bright))
                            local w = 0.014 * gs
                            put(sg, last[1] + dir * 0.9 * gs, last[2] - 0.9 * gs, w, w, 0, 4)
                        end
                    end
                elseif G.extra == "eyes" then
                    -- a pair of glowing eyes in a pool of shadow, always facing the visitor. They blink (now and then twice),
                    -- glance aside and back, and every 12 s close, vanish, and open again somewhere else on the cover.
                    local gs, bright = HE.sv.glowSize or 1, fade * (HE.sv.glowBright or 1)
                    -- (user: hopping between spots looked like footprints) it stays in one place and stares;
                    -- every 14 s it slowly sinks shut, stays dark a moment, and wakes again in the same place
                    local spot = { 0, 8 }
                    local ES = 1.6                                                 -- eyes 60% bigger (user, Dec 6 17:28)
                    local P = 14
                    local cyc = now / P + i * 0.37
                    local t = (cyc % 1) * P
                    local open                                                     -- 0 closed .. 1 wide
                    if t < 0.9 then open = t / 0.9
                    elseif t < 11.0 then open = 1
                    elseif t < 12.2 then open = 1 - (t - 11.0) / 1.2
                    else open = 0 end
                    -- blinks: one every ~3.7 s, and every third one is a quick double
                    local bt = t % 3.7
                    local blink = 1
                    if bt < 0.18 then blink = math.abs(bt - 0.09) / 0.09
                    elseif math.floor(t / 3.7) % 3 == 1 and bt > 0.30 and bt < 0.48 then blink = math.abs(bt - 0.39) / 0.09 end
                    -- squinting: every ~9 s the eyes narrow to suspicious slits for a moment
                    local sq = (now + i * 2.3) % 9
                    local squint = 1
                    if sq < 2.0 then squint = 1 - 0.55 * math.sin(math.pi * sq / 2.0) ^ 0.5 end
                    local lid = open * blink * squint
                    -- darting pupils: mostly on you, now and then a quick flick aside, a hold, and back
                    if now >= X.lookNext then
                        local r = math.random()
                        X.lookTarget = (r < 0.45) and 0 or (r < 0.65 and -0.9 or (r < 0.85 and 0.9 or (math.random() - 0.5)))
                        X.lookNext = now + 0.5 + math.random() * 2.2
                    end
                    X.look = X.look + (X.lookTarget - X.look) * math.min(1, (HE._dt or 0.016) * 18)   -- fast snap, like a cat
                    local sx, sy = spot[1] * gs, spot[2] * gs
                    local function put(tx, side, up, w, h)
                        tx:Set3DLocalDimensions(w, h)
                        tx:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(bx + rx * side, e.y + 4 + up, bz + rz * side))
                        tx:Set3DRenderSpaceOrientation(0, facing, 0)
                        tx:SetHidden(false)
                    end
                    X.eyeShadow:SetColor(0.02, 0.0, 0.01, 1)
                    X.eyeShadow:SetAlpha(math.min(1, (0.25 + 0.45 * open) * bright))
                    put(X.eyeShadow, sx, sy, 0.36 * gs * ES, 0.16 * gs * ES)
                    if lid > 0.02 then
                        local glow = 0.85 + 0.15 * math.sin(now * 2.2 + i)
                        for k, ey in ipairs(X.eyes) do
                            local ex = sx + (k == 1 and -5.0 or 5.0) * gs * ES      -- wider apart (user, 17:14: "a bit crosseyed")
                            local eh = 0.039 * gs * ES * lid
                            -- the red light round each eye, breathing with it
                            local hg = X.eyeGlows[k]
                            hg:SetBlendMode(ADD)
                            hg:SetColor(1, 0.06, 0.02, 1)
                            hg:SetAlpha(math.min(1, (0.30 + 0.15 * math.sin(now * 2.2 + i)) * lid * bright))
                            put(hg, ex, sy, 0.17 * gs * ES, 0.11 * gs * ES)
                            ey:SetBlendMode(ADD)
                            ey:SetColor(1, 1, 1, 1)                                  -- the picture carries its own colours now
                            ey:SetAlpha(math.min(1, glow * bright))
                            if k == 1 then ey:SetVertexUV(1, 1, 0); ey:SetVertexUV(2, 0, 0); ey:SetVertexUV(4, 1, 1); ey:SetVertexUV(8, 0, 1) end  -- mirrored: outer corners UP (user 18:30: the other way looked sad)
                            put(ey, ex, sy, 0.072 * gs * ES, eh * 1.1)
                            -- the slit pupil, sliding inside the eye; it narrows when the eye squints
                            local pu = X.pupils[k]
                            pu:SetColor(0, 0, 0, 1)
                            pu:SetAlpha(math.min(1, 0.95 * bright))
                            put(pu, ex + X.look * 1.4 * gs * ES, sy, 0.016 * gs * ES * (0.6 + 0.4 * squint), eh * 0.95)   -- a cat's slit: a lens, widest in the middle
                        end
                    end
                elseif G.extra == "bloom" then
                    -- a tiny garden on the cover: flowers on slim stems open one after another, hold, close and open again;
                    -- loose petals drift down twirling; gold pollen floats above
                    local gs, bright = HE.sv.glowSize or 1, fade * (HE.sv.glowBright or 1)
                    local function put(t, side, up, w, h, roll)
                        t:Set3DLocalDimensions(w, h)
                        t:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(bx + rx * side, e.y + 4 + up, bz + rz * side))
                        t:Set3DRenderSpaceOrientation(0, facing, roll or 0)
                        t:SetHidden(false)
                    end
                    local lilies = ((HE.sv.glowPreview and HE.sv.bloomMode) or (paper.glow == "bloom" and paper.glowMode) or HE.sv.bloomMode or "garden") == "lilies"
                    if lilies then
                        -- a tiny lily pond on the cover: a wet sheen, pads and flowers lying flat, turning slowly,
                        -- opening and closing, and now and then a soft ripple spreading from one of the pads
                        local cy = e.y + 7
                        local function flat(pair, px, pz, size, a, turn, lift)
                            for s2, t in ipairs(pair) do
                                t:Set3DLocalDimensions(size, size)
                                t:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(e.x + px, cy + (lift or 0), e.z + pz))
                                t:Set3DRenderSpaceOrientation(s2 == 1 and math.pi / 2 or -math.pi / 2, turn or 0, 0)
                                t:SetAlpha(math.min(1, a * bright))
                                t:SetHidden(false)
                            end
                        end
                        for _, t in ipairs(X.pondWet) do t:SetBlendMode(MIX); t:SetColor(0.05, 0.12, 0.18, 1) end
                        flat(X.pondWet, 0, 0, 0.36 * gs, 0.40)
                        for _, F in ipairs(X.flowers) do
                            local c = (now / (F.period * 1.3) + F.ph) % 1
                            local open
                            if c < 0.25 then open = c / 0.25 elseif c < 0.80 then open = 1 else open = 1 - (c - 0.80) / 0.20 end
                            open = 0.35 + 0.65 * open * open * (3 - 2 * open)          -- lilies never close all the way
                            local turn = F.turn + now * 0.05
                            local px, pz = F.px * gs + 0.6 * math.sin(now * 0.3 + F.ph * 5), F.pz * gs + 0.6 * math.cos(now * 0.27 + F.ph * 5)
                            for _, t in ipairs(F.pad) do t:SetColor(0.22, 0.45, 0.20, 1) end
                            flat(F.pad, px, pz, F.size * 1.5 * gs, 0.95, turn * 0.5, 0)
                            for _, t in ipairs(F.lily) do t:SetColor(F.col[1], F.col[2], F.col[3], 1) end
                            flat(F.lily, px + 0.8, pz + 0.5, F.size * 1.35 * open * gs, 1, turn, 1.2)   -- the lotus sits just above its pad
                        end
                        -- one soft ripple every 5 seconds, from a different pad each time
                        local rc = now / 5 + i * 0.3
                        local F = X.flowers[math.floor(rc) % #X.flowers + 1]
                        local u = rc % 1
                        if u < 0.6 then
                            local v = u / 0.6
                            for _, t in ipairs(X.pondRing) do t:SetBlendMode(ADD); t:SetColor(0.80, 0.92, 1, 1) end
                            flat(X.pondRing, F.px * gs, F.pz * gs, (0.04 + 0.12 * v) * gs, (1 - v) ^ 1.5 * 0.7)
                        end
                    end
                    for _, F in ipairs(lilies and {} or X.flowers) do
                        local sway = 1.2 * math.sin(now * 0.8 + F.ph * 9)
                        -- the stem: a few long thin pieces joined end to end (round dots never blend at this thinness)
                        local n = #F.stem
                        local function pt(u) return (F.side + sway * u * u) * gs, F.h * u * gs end
                        for j, sg in ipairs(F.stem) do
                            local u0, u1 = (j - 1) / n, j / n
                            local x0, y0 = pt(u0)
                            local x1, y1 = pt(u1)
                            local len = zo_sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
                            sg:SetColor(0.22, 0.42, 0.18, 1)
                            sg:SetAlpha(math.min(1, 0.95 * bright))
                            -- centre of the piece, stretched along the stem with a little overlap; tilted to follow the sway
                            put(sg, (x0 + x1) / 2, (y0 + y1) / 2, 0.009 * gs, (len / 100) * 1.35, -math.atan2(x1 - x0, y1 - y0))
                        end
                        local tx, ty = (F.side + sway) * gs, (F.h + 1) * gs
                        local c = (now / F.period + F.ph) % 1
                        local open                                   -- 0 = bud, 1 = fully open
                        if c < 0.25 then open = c / 0.25
                        elseif c < 0.80 then open = 1
                        else open = 1 - (c - 0.80) / 0.20 end
                        open = open * open * (3 - 2 * open)          -- ease in and out
                        local sz = F.size * gs
                        F.bud:SetColor(F.col[1] * 0.9, F.col[2] * 0.85, F.col[3] * 0.85, 1)
                        F.bud:SetAlpha(math.min(1, (1 - open) * 0.95 * bright))
                        put(F.bud, tx, ty + 1, sz * 0.45, sz * 0.6, 0.15 * sway)
                        F.flower:SetColor(F.col[1], F.col[2], F.col[3], 1)
                        F.flower:SetAlpha(math.min(1, (0.15 + 0.85 * open) * open * 0.97 * bright))
                        local fs = sz * (0.25 + 0.75 * open)
                        put(F.flower, tx, ty + 1, fs, fs, 0.6 * (1 - open) + 0.1 * math.sin(now * 0.5 + F.ph * 7))
                    end
                    for _, pt in ipairs(X.petals) do
                        local u = (now / pt.life + pt.phase) % 1
                        local side = (pt.side + 8 * math.sin(now * 0.9 + pt.phase * 10)) * gs
                        local tw = math.abs(math.cos(now * pt.spin + pt.phase * 6))          -- twirling edge-on and back
                        pt:SetColor(pt.col[1], pt.col[2], pt.col[3], 1)
                        pt:SetAlpha(math.min(1, math.min(u * 6, (1 - u) * 4) * 0.9 * bright))
                        put(pt, side, (45 - 42 * u) * gs, 0.022 * gs * (0.25 + 0.75 * tw), 0.03 * gs, math.sin(now * pt.spin * 0.7 + pt.phase * 4) * 1.2)
                    end
                    for _, po in ipairs(X.pollen) do
                        local side = 22 * gs * math.sin(now * po.sp + po.a)
                        local up = (22 + 10 * math.sin(now * po.sp * 1.4 + po.b)) * gs
                        po:SetColor(1, 0.85, 0.40, 1)
                        po:SetAlpha(math.min(1, (0.4 + 0.5 * math.abs(math.sin(now * 2.3 + po.a))) * bright))
                        put(po, side, up, 0.016 * gs, 0.016 * gs)
                    end
                elseif G.extra == "sea" then
                    -- a little galleon riding the swells: it rocks and bobs, the waves roll past in two layers
                    local gs, bright = HE.sv.glowSize or 1, fade * (HE.sv.glowBright or 1)
                    local function put(t, side, up, w, h, roll)
                        t:Set3DLocalDimensions(w, h)
                        t:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(bx + rx * side, e.y + up, bz + rz * side))
                        t:Set3DRenderSpaceOrientation(0, facing, roll or 0)
                        t:SetHidden(false)
                    end
                    local rock = 0.13 * math.sin(now * 1.25 + i) + 0.04 * math.sin(now * 2.9)
                    local bob = 1.6 * math.sin(now * 1.25 + i + 1.2)
                    X.ship:SetColor(0.70, 0.92, 1.0, 1)
                    X.ship:SetAlpha(math.min(1, 0.9 * bright))
                    put(X.ship, 1.5 * math.sin(now * 0.4), (20 + bob) * gs, 0.30 * gs, 0.30 * gs, rock)
                    for k, w in ipairs(X.waves) do
                        local off = (now * (k == 1 and 0.05 or -0.035) + k * 0.3) % 1      -- scroll the wave line sideways
                        w:SetVertexUV(1, off, 0); w:SetVertexUV(2, off + 1, 0); w:SetVertexUV(4, off, 1); w:SetVertexUV(8, off + 1, 1)
                        w:SetColor(k == 1 and 0.45 or 0.30, 0.85, 1.0, 1)
                        w:SetAlpha(math.min(1, (k == 1 and 0.85 or 0.5) * bright))
                        put(w, 0, (k == 1 and 10 or 13) * gs + 0.8 * math.sin(now * 1.25 + k), 0.46 * gs, 0.115 * gs, 0)
                    end
                elseif G.extra == "water" then
                    -- a puddle lying on the cover; every 3 s a drop falls into it, rings spread out, a tiny splash
                    local gs, bright = HE.sv.glowSize or 1, fade * (HE.sv.glowBright or 1)
                    local cy = e.y + 7
                    local cx0, cz0 = WorldPositionToGuiRender3DPosition(e.x, cy, e.z)
                    local function flat(pair, size, a)
                        -- two copies facing opposite ways: one of them always shows its face to the camera from above
                        for s2, t in ipairs(pair) do
                            t:Set3DLocalDimensions(size, size)
                            t:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(e.x, cy, e.z))
                            t:Set3DRenderSpaceOrientation(s2 == 1 and math.pi / 2 or -math.pi / 2, 0, 0)
                            t:SetAlpha(math.min(1, a * bright))
                            t:SetHidden(false)
                        end
                    end
                    -- the puddle: a dark wet sheen (darkens the cover like real water) with a faint blue shine on top
                    for _, t in ipairs(X.wet) do t:SetBlendMode(MIX); t:SetColor(0.05, 0.12, 0.20, 1) end
                    flat(X.wet, 0.30 * gs, 0.45)
                    for _, t in ipairs(X.puddle) do t:SetBlendMode(ADD); t:SetColor(0.35, 0.60, 0.85, 1) end
                    flat(X.puddle, 0.30 * gs, 0.22 + 0.05 * math.sin(now * 0.8 + i))
                    local t = (now + i * 1.1) % 3.0
                    local fallT = 0.45
                    if t < fallT then
                        local u = t / fallT
                        X.drop:SetBlendMode(ADD)
                        X.drop:SetColor(0.75, 0.90, 1, 1)
                        X.drop:SetAlpha(math.min(1, 1.0 * bright))
                        X.drop:Set3DLocalDimensions(0.024 * gs, (0.032 + 0.025 * u) * gs)   -- stretching as it speeds up
                        X.drop:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(e.x, cy + 40 * gs * (1 - u * u), e.z))
                        X.drop:Set3DRenderSpaceOrientation(0, facing, 0)
                        X.drop:SetHidden(false)
                    else
                        local tr = t - fallT
                        for k, R in ipairs(X.rings) do
                            local rt = tr - (k - 1) * 0.18
                            if rt > 0 and rt < 1.6 then
                                local u = rt / 1.6
                                for _, rg in ipairs(R) do rg:SetBlendMode(ADD); rg:SetColor(0.85, 0.95, 1, 1) end
                                flat(R, (0.02 + 0.28 * (1 - (1 - u) ^ 2)) * gs, math.min(1, (1 - u) ^ 1.3 * (1.3 - 0.25 * k)))
                            end
                        end
                        if tr < 0.35 then                                                       -- tiny splash droplets
                            local u = tr / 0.35
                            for _, sp in ipairs(X.splash) do
                                local ox = math.cos(sp.ang) * 6 * u * gs
                                local oy = math.sin(sp.ang) * 9 * u * gs - 30 * u * u * gs * 0.35
                                sp:SetBlendMode(ADD); sp:SetColor(0.80, 0.92, 1, 1)
                                sp:SetAlpha(math.min(1, (1 - u) * 0.9 * bright))
                                sp:Set3DLocalDimensions(0.016 * gs, 0.016 * gs)
                                sp:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(e.x + rx * ox, cy + oy, e.z + rz * ox))
                                sp:Set3DRenderSpaceOrientation(0, facing, 0)
                                sp:SetHidden(false)
                            end
                        end
                    end
                elseif G.extra == "wisps" then
                    -- pale misty wisps rising slowly off the cover, stretching tall, curling to one side, fading like cold breath
                    local gs, bright = HE.sv.glowSize or 1, fade * (HE.sv.glowBright or 1)
                    for _, w in ipairs(X.wisps) do
                        local u = (now / w.life + w.phase) % 1
                        local side = (w.side + w.curl * 10 * u * u + 3 * math.sin(now * 0.9 + w.sway)) * gs
                        w:SetColor(0.80, 0.85, 1.0, 1)
                        w:SetAlpha(math.min(1, math.min(u * 4, (1 - u) * 1.6) * 0.38 * bright))
                        w:Set3DLocalDimensions((0.10 + 0.08 * u) * gs, (0.18 + 0.30 * u) * gs)   -- thin at first, stretching taller as it rises
                        w:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(bx + rx * side, e.y + 10 + 40 * u * gs, bz + rz * side))
                        w:Set3DRenderSpaceOrientation(0, facing, w.curl * 0.35 * u)              -- leaning into its curl
                        w:SetHidden(false)
                    end
                elseif G.extra == "embers" then
                    -- embers drifting up off the cover, flickering, cooling from yellow to deep red and winking out
                    local gs, bright = HE.sv.glowSize or 1, fade * (HE.sv.glowBright or 1)
                    for _, em in ipairs(X.embers) do
                        local u = (now / em.life + em.phase) % 1
                        local side = (em.side + 6 * math.sin(now * 2.2 + em.sway) * u) * gs
                        local flick = 0.6 + 0.4 * math.abs(math.sin(now * 13 + em.sway * 7))
                        em:SetColor(1, 0.85 - 0.6 * u, 0.35 - 0.3 * u, 1)
                        em:SetAlpha(math.min(1, math.min(u * 8, (1 - u) * 1.5) * flick * 1.2 * bright))
                        local sz = em.sz * (1 - 0.5 * u) * gs
                        em:Set3DLocalDimensions(sz, sz)
                        em:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(bx + rx * side, e.y + 6 + em.rise * u * gs, bz + rz * side))
                        em:Set3DRenderSpaceOrientation(0, facing, 0)
                        em:SetHidden(false)
                    end
                elseif G.extra == "snow" then
                    -- tiny flakes drifting down from about 60 cm above the book, fading in at the top and out at the bottom
                    local width = 60 * (HE.sv.glowSize or 1)
                    for _, f in ipairs(X.snow) do
                        local t01 = (now * f.speed + f.phase) % 1            -- 0 at the top, 1 at the bottom
                        local side = f.lane * width + 4 * math.sin(now * 1.3 + f.sway)
                        local fy = e.y + 65 - 60 * t01
                        local a = math.min(1, t01 * 5, (1 - t01) * 4)
                        f:SetColor(0.85, 0.95, 1, 1)
                        f:SetAlpha(math.min(1, 1.1 * a * fade * (HE.sv.glowBright or 1)))
                        f:Set3DLocalDimensions(f.sz * 1.3, f.sz * 1.3)
                        f:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(bx + rx * side, fy, bz + rz * side))
                        f:Set3DRenderSpaceOrientation(0, facing, 0)
                        f:SetHidden(false)
                    end
                end
            end
        end
    end
end

-- 1.3.1: put the cursor away when one of our windows closes, the way the game's own cursor key does it.
-- Before, we called SetGameCameraUIMode(false) ourselves. If the window had been opened with the cursor out (from the
-- parchment button, say), the camera went back to normal but the game still believed its cursor screen ("hudui")
-- was up. The crosshair showed, but the cursor key did nothing, E couldn't read papers and the housing editor
-- opened without its controls, until another menu (ALT) was opened (GusThermopyle, Dec 12-16).
function HE.CursorOff()
    if SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui") then SCENE_MANAGER:SetInUIMode(false) end
end

-- only in the normal game view (not in menus, the editor or a book)
inGameView = function()
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end

---------------------------------------------------------------- E to read papers that aren't books
-- Letters, paper stacks and posters have no Examine prompt, and the game doesn't pass E to addons when
-- there's nothing to interact with (tested 2026-12-06). So while you stand beside one and the game has
-- nothing else for E, we switch on our own key layer where E = Read, and show an "E Read" prompt by the
-- crosshair in the game's style. Step away (or look at something interactive) and it switches off.
local NEAR_LAYER = "HousersEphemeraNear"
local layerOn, prompt = false, nil
local function ensureEBound()
    local layer, cat, action = GetActionIndicesFromName("HOUSERSEPHEMERA_NEAR_READ")
    if not layer then return end
    local key = select(1, GetActionBindingInfo(layer, cat, action, 1))
    if key == nil or key == KEY_INVALID or key == 0 then
        -- give it E by default; players can still rebind it under Controls > Keybindings
        -- (kept in pcall on purpose: if the player has E on something else, the default bind can be refused,
        -- and then we try the direct bind instead; neither must stop the addon loading)
        if not pcall(CreateDefaultActionBind, "HOUSERSEPHEMERA_NEAR_READ", KEY_E) then
            pcall(BindKeyToAction, layer, cat, action, 1, KEY_E, 0, 0, 0, 0)
        end
    end
end
local function keyMarkup()
    local s = ZO_Keybindings_GetHighestPriorityBindingStringFromAction("HOUSERSEPHEMERA_NEAR_READ", KEYBIND_TEXT_OPTIONS_FULL_NAME, KEYBIND_TEXTURE_OPTIONS_EMBED_MARKUP)
    if s and s ~= "" then return s end
    return "[E]"
end
local function showPrompt(on)
    if on and not prompt then
        prompt = WINDOW_MANAGER:CreateTopLevelWindow("HousersEphemeraPrompt")
        prompt:SetDimensions(260, 40)
        prompt:SetMouseEnabled(false)
        prompt:SetAnchor(LEFT, GuiRoot, CENTER, 46, 52)      -- where the game puts its own interact prompt
        prompt.label = WINDOW_MANAGER:CreateControl(nil, prompt, CT_LABEL)
        prompt.label:SetAnchor(LEFT, prompt, LEFT, 0, 0)
        prompt.label:SetFont("ZoInteractionPrompt")
        prompt.label:SetColor(0.92, 0.88, 0.75, 1)
    end
    if prompt then
        if on then prompt.label:SetText(keyMarkup() .. "  Read") end
        prompt:SetHidden(not on)
    end
end
local function setNearLayer(on)
    if on == layerOn then return end
    layerOn = on
    if on then PushActionLayerByName(NEAR_LAYER) else RemoveActionLayerByName(NEAR_LAYER) end
    showPrompt(on)
end
HE.SetNearLayer = setNearLayer

local function update()
    pollTarget()
    local e = findNear()
    near = e
    -- E-to-read: only for pieces that aren't books, only in the normal game view, only when E has nothing else to do
    local wantLayer = false
    -- 1.2.3: only while the cursor is hidden (plain "hud", not "hudui"). With the mouse out (our editor, the
    -- game's menus) the reticle has nothing to interact with, so the E layer went on under the cursor and took
    -- the mouse: arrows in the editor ignored clicks (user, Dec 12) and the cursor vanished until you moved
    -- away (GusThermopyle, Dec 12).
    local cursorOut = SCENE_MANAGER:IsShowing("hudui") or (IsGameCameraUIModeActive and IsGameCameraUIModeActive())
    if e and SCENE_MANAGER:IsShowing("hud") and not cursorOut and not HE.sv.examinable[itemName(e.id)] then
        local _, name = GetGameCameraInteractableActionInfo()
        if not name then
            local _, px, _, pz = GetUnitRawWorldPosition("player")
            wantLayer = zo_sqrt((e.x - px)^2 + (e.z - pz)^2) <= 220
        end
    end
    setNearLayer(wantLayer)
    if HE.Button then HE.Button.Refresh() end
    local key = e and Id64ToString(e.id)
    if e and not announced[key] then
        announced[key] = true
        local paper = HE.GetPaper(e.n)
        local title = (paper.title and paper.title ~= "" and not paper.title:find("[\128-\255]")) and paper.title or itemName(e.id)
        -- books can be Examined (E); letters, paper stacks, posters and menus usually can't, so name the Read key instead
        -- E works on every marked paper: books through their Examine prompt, everything else
        -- through E when there's nothing else to interact with (stand right beside it)
        local how = HE.sv.examinable[itemName(e.id)] and "Press E to read it." or "Step beside it and press E to read it."
        local f = HE.sv.found[houseKey()]
        if f and f[e.n] then
            say("A paper lies here: " .. title .. " (already in your collection).")
        else
            say("A paper lies here: " .. title .. ". " .. how)
        end
    end
end

local function openPaper(e)
    local paper = HE.GetPaper(e.n)
    HE.Show(paper)
    -- remember it in the visitor's collection
    -- (a copy of the paper is kept, so it can be reread from the collection anywhere)
    local key = houseKey()
    HE.sv.found[key] = HE.sv.found[key] or {}
    local spec = HE.GetPaperSpec(e.n) or paper
    local copy = {}
    for k, v in pairs(spec) do copy[k] = v end
    local entry = HE.sv.found[key][e.n]
    if not entry then
        local before = HE.Collection and HE.Collection.Rank()
        HE.sv.found[key][e.n] = { title = paper.title, t = GetTimeStamp(), spec = copy }
        local count, total = 0, 0
        for _ in pairs(HE.sv.found[key]) do count = count + 1 end
        for _ in pairs(HE.sv.seen[key] or {}) do total = total + 1 end
        if total >= count and total > 1 then
            say(string.format("Added to your collection (%d of %d found in this home).%s", count, total,
                count == total and " |cffd27fYou found them all!|r" or ""))
        else
            say(string.format("Added to your collection (%d found in this home).", count))
        end
        if HE.Collection then HE.Collection.CheckRankUp(before) end
    else
        entry.spec = copy                      -- keep the copy up to date if the houser changed the paper
        entry.title = paper.title
    end
end

function HE.ReadNearby()
    local e = near or findNear()
    if not e then say("No paper within reach.") return end
    openPaper(e)
end

-- Books placed in a home can be Examined (E) like lore books. When the game opens one,
-- and it's a marked piece of the same name close by, show our paper instead.
local function markedBookNamed(title)
    if #HE.papers == 0 then return nil end
    local _, px, py, pz = GetUnitRawWorldPosition("player")
    local best, bestD
    local want = zo_strlower(zo_strformat("<<1>>", title or ""))
    for _, e in ipairs(HE.papers) do
        local d = zo_sqrt((e.x - px)^2 + (e.y - py)^2 + (e.z - pz)^2)
        if d <= 600 and zo_strlower(itemName(e.id)) == want and HE.GetPaper(e.n) and (not bestD or d < bestD) then best, bestD = e, d end
    end
    return best
end

-- 1.2.2: a real lore book the visitor hasn't read yet makes the game open its own book
-- (and learn it) a moment AFTER we've shown our paper, sometimes under the lore title
-- rather than the furniture name. For 2.5 s after we open a paper, any game book that
-- turns up (or a "lore book learned") is put back to our paper.
HE._swap = HE._swap or {}
local swapping = false
local function onGameBook(title, how)
    if HE.sv.debug then say("game opened a book: '" .. tostring(title) .. "' (" .. how .. ")") end
    if swapping then return end
    local e = markedBookNamed(title)
    if not e and HE._swap.e and GetFrameTimeMilliseconds() < (HE._swap.untilMs or 0) then e = HE._swap.e end
    if e then
        HE._swap.e, HE._swap.untilMs = e, GetFrameTimeMilliseconds() + 2500
        zo_callLater(function() swapping = true; openPaper(e); swapping = false end, 50)
    end
end

function HE.OnLoreLearned()
    if HE.sv.debug then say("game: lore book learned") end
    local e = HE._swap.e
    if e and GetFrameTimeMilliseconds() < (HE._swap.untilMs or 0) then
        zo_callLater(function() swapping = true; openPaper(e); swapping = false end, 150)
    end
end

local lastOpen = 0
local function interactOnMarked()
    if GetFrameTimeMilliseconds() - lastOpen < 400 then return true end
    local _, name = GetGameCameraInteractableActionInfo()
    if HE.sv.debug then
        local _, px, py, pz = GetUnitRawWorldPosition("player")
        local p = near or (#HE.papers > 0 and HE.papers[1])
        say(string.format("E: looking at '%s'; marked papers here %d; nearest %s", tostring(name), #HE.papers,
            p and string.format("paper %d, %.1f m across, %.1f m up", p.n, zo_sqrt((p.x - px)^2 + (p.z - pz)^2) / 100, (p.y - py) / 100) or "none"))
    end
    local e = name and markedBookNamed(name)
    -- 1.2.2: looking at a marked book always reads it, even when the paper you're standing
    -- by is a different one (before, the game's own book opened, and unread lore books got
    -- learned instead). If the paper beside you has the same name, it's the one you mean.
    if e and near and Id64ToString(e.id) ~= Id64ToString(near.id)
        and zo_strlower(itemName(near.id)) == zo_strlower(zo_strformat("<<1>>", name)) then
        e = near
    end
    if e then
        lastOpen = GetFrameTimeMilliseconds()
        HE._swap.e, HE._swap.untilMs = e, GetFrameTimeMilliseconds() + 2500
        openPaper(e)
        return true
    end
    -- letters, paper stacks, posters and menus have no Examine prompt, so E would do nothing at all:
    -- if the game has nothing to interact with here and a marked paper is right beside you, E reads it
    if not name and near then
        local _, px, py, pz = GetUnitRawWorldPosition("player")
        local dd = zo_sqrt((near.x - px)^2 + (near.z - pz)^2)          -- across the floor; height doesn't matter
        if dd <= 220 then
            lastOpen = GetFrameTimeMilliseconds()
            openPaper(near)
            return true
        end
    end
end

local function hookExamine()
    EVENT_MANAGER:RegisterForEvent(HE.name, EVENT_SHOW_BOOK, function(_, title) onGameBook(title, "event") end)
    EVENT_MANAGER:RegisterForEvent(HE.name .. "Lore", EVENT_LORE_BOOK_LEARNED, function() HE.OnLoreLearned() end)
    ZO_PostHook(LORE_READER, "Show", function(_, title) if not HE._ownShow then onGameBook(title, "reader") end end)
    -- (gamepad) pressing the interact button while looking at a marked book opens our paper
    ZO_PreHook(FISHING_GAMEPAD, "StartInteraction", function() return interactOnMarked() end)
    -- and say "Read" instead of "Examine" on marked books
    ZO_PostHook(RETICLE, "TryHandlingInteraction", function(self, possible)
        if not possible then return end
        local _, name = GetGameCameraInteractableActionInfo()
        local e = name and markedBookNamed(name)
        if e then
            HE.sv.examinable[zo_strformat("<<1>>", name)] = true
            if self.interactKeybindButton then self.interactKeybindButton:SetText("Read") end
            -- 1.3.0 (GusThermopyle, Dec 14 2026): show the paper's own title in the prompt, not the
            -- furnishing's name ("Read  On Caring for Gryphons", not "Read  Home Owner's Handbook").
            -- /ephemera prompt off goes back to the furnishing's name.
            local paper = HE.sv.promptTitle ~= false and HE.GetPaper(e.n)
            local t = paper and paper.title or ""
            t = t:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s*\n.*$", "")
            t = zo_strtrim(t)
            if t ~= "" and self.interactContext then
                if #t > 48 then t = t:sub(1, 45):gsub("[\128-\191]+$", ""):gsub("[\192-\255]$", "") .. "..." end
                self.interactContext:SetText(t)
            end
        end
    end)
end

local function debug()
    HE.Scan()
    local _, px, py, pz = GetUnitRawWorldPosition("player")
    local best, bestD
    local id = GetNextPlacedHousingFurnitureId()
    while id do
        local x, y, z = HousingEditorGetFurnitureWorldPosition(id)
        if x then
            local dd = zo_sqrt((x - px)^2 + (y - py)^2 + (z - pz)^2)
            if not bestD or dd < bestD then best, bestD = id, dd end
        end
        id = GetNextPlacedHousingFurnitureId(id)
    end
    say(string.format("marked papers found: %d   scene: %s", #HE.papers, tostring(SCENE_MANAGER:GetCurrentScene() and SCENE_MANAGER:GetCurrentScene():GetName())))
    if best then
        local p, y, r = HousingEditorGetFurnitureOrientation(best)
        say(string.format("nearest: %s, %.1f m, steps p%d y%d r%d (mod 256: %d %d %d), mark=%s",
            itemName(best), bestD / 100, steps(p), steps(y), steps(r), steps(p) % 256, steps(y) % 256, steps(r) % 256, tostring(HE.ReadMark(best))))
    end
end

---------------------------------------------------------------- commands
local function list()
    HE.Scan()
    if #HE.papers == 0 then say("No marked papers in this home.") return end
    for _, e in ipairs(HE.papers) do
        local paper, sample = HE.GetPaper(e.n)
        say(string.format("Paper %d on %s%s", e.n, itemName(e.id), paper and "" or " (no text yet)"))
    end
end

local function help()
    say("/ephemera write - open the page editor (/ephemera write 3 to edit paper 3)")
    say("/ephemera collection - the papers you've found, and your collector's rank")
    say("/ephemera share - get a code with this home's papers to post on Discord; /ephemera import - paste someone's code")
    say("In the housing editor, aim at a book and type /ephemera mark <number> (or use the Mark key).")
    say("/ephemera unmark - remove the mark from the book you're aiming at")
    say("/ephemera list - marked papers in this home")
    say("/ephemera safety on|off - the safety check that watches pieces Ephemera turns")
    say("/ephemera homes - every home Ephemera has turned pieces in (/ephemera homes log for safety-check reports)")
    say("/ephemera glow - turn the glow on marked papers on or off; /ephemera glow <style> to preview a style")
    say("/ephemera read - read the paper next to you (or press E on a marked book)")
    say("/ephemera prompt on|off - show the paper's title (or the furnishing's name) when you look at it")
    say("/ephemera moveglow - move the nearest paper's glow by hand (arrows, as you see it)")
    say("/ephemera debug - show what the addon sees on the nearest piece")
    say("/ephemera sample <name> - preview a sample page, /ephemera samples for the list")
end

-- the extra glow files (Web, Planes, Flies, Crawlers) add their own words here: HE.SUBCOMMANDS["anchor"] = function(rest) ... end
HE.SUBCOMMANDS = HE.SUBCOMMANDS or {}
local function slashCommand(arg)
    local cmd, rest = zo_strtrim(arg or ""):match("^(%S*)%s*(.-)$")
    cmd = zo_strlower(cmd or "")
    if HE.SUBCOMMANDS[cmd] then return HE.SUBCOMMANDS[cmd](rest or "") end
    if cmd == "safety" then HE.SafetyCommand(rest) return end
    if cmd == "prompt" then
        local r = zo_strlower(zo_strtrim(rest or ""))
        HE.sv.promptTitle = (r ~= "off")
        say(HE.sv.promptTitle and "Marked papers show their own title when you look at them." or "Marked papers show the furnishing's own name when you look at them.")
        return
    end
    if cmd == "homes" then
        if zo_strlower(rest or "") == "log" then HE.ListHomesLog() else HE.ListHomes() end
        return
    end
    if cmd == "write" or cmd == "edit" then HE.Editor.Open(rest ~= "" and rest or nil)
    elseif cmd == "export" or cmd == "share" then HE.Share.OpenExport()
    elseif cmd == "import" then HE.Share.OpenImport()
    elseif cmd == "readerart" then HE.DebugReaderArt()
    elseif cmd == "collection" or cmd == "c" then HE.Collection.Open()
    elseif cmd == "button" then
        if rest == "reset" then HE.sv.buttonPos = nil; say("Button position reset (takes effect after /reloadui).")
        else HE.sv.buttonHidden = not HE.sv.buttonHidden; say("On-screen button " .. (HE.sv.buttonHidden and "hidden." or "shown.")) end
    elseif cmd == "mark" then pollTarget(); HE.Mark(lastTarget, rest ~= "" and rest or HE.NumberHere())
    elseif cmd == "unmark" then pollTarget(); HE.Unmark(lastTarget)
    elseif cmd == "list" then list()
    elseif cmd == "bloom" and (rest == "garden" or rest == "lilies") then
        HE.sv.bloomMode = rest; say("Bloom effect: " .. rest .. ". (/ephemera bloom garden | lilies)")
    elseif cmd == "green" and (rest == "vines" or rest == "knot") then
        HE.sv.greenMode = rest; say("Green effect: " .. rest .. ". (/ephemera green vines | knot)")
    elseif cmd == "festive" and (rest == "confetti" or rest == "sparkler" or rest == "firework") then
        HE.sv.festiveMode = rest; say("Festive effect: " .. rest .. ". (/ephemera festive confetti | sparkler | firework)")
    elseif cmd == "flake" and (rest == "glow" or rest == "glisten" or rest == "both") then
        HE.sv.flakeMode = rest; say("Frost snowflake: " .. rest .. ". (/ephemera flake glow | glisten | both)")
    elseif cmd == "glow" and zo_strlower(rest) == "next" then
        local cur = 0
        for i, k in ipairs(HE.GLOW_ORDER) do if k == HE.sv.glowPreview then cur = i end end
        HE.sv.glowPreview = HE.GLOW_ORDER[cur % #HE.GLOW_ORDER + 1]
        say("Glow " .. (cur % #HE.GLOW_ORDER + 1) .. " of " .. #HE.GLOW_ORDER .. ": " .. HE.sv.glowPreview .. "  (/ephemera glow next for the next one, /ephemera glow normal to stop)")
    elseif cmd == "glow" and HE.GLOWS[zo_strlower(rest)] then HE.sv.glowPreview = zo_strlower(rest); say("Previewing the " .. HE.sv.glowPreview .. " glow on every marked paper. /ephemera glow normal to stop.")
    elseif cmd == "glow" and zo_strlower(rest) == "normal" then HE.sv.glowPreview = nil; say("Each paper shows its own glow again.")
    elseif cmd == "glow" and rest ~= "" then say("Glows: " .. table.concat(HE.GLOW_ORDER, ", "))
    elseif cmd == "glow" or cmd == "sparkles" then HE.sv.sparkles = not (HE.sv.sparkles ~= false); say("Glow on marked papers " .. (HE.sv.sparkles and "on." or "off."))
    elseif cmd == "read" then HE.ReadNearby()
    elseif cmd == "bright" and tonumber(rest) then HE.sv.glowBright = tonumber(rest); say("Glow brightness x" .. rest)
    elseif cmd == "size" and tonumber(rest) then HE.sv.glowSize = tonumber(rest); say("Glow size x" .. rest)
    elseif cmd == "glowdepth" then HE.sv.glowDepth = not HE.sv.glowDepth; say("Glow hidden by walls and furniture: " .. (HE.sv.glowDepth and "yes (may show a hard edge)" or "no (soft, always on top, fades with distance)"))
    elseif cmd == "glowtest" then HE._glowTest = not HE._glowTest; say("Glow test " .. (HE._glowTest and "ON: look for a red, green or blue star on the book." or "off."))
    elseif cmd == "debug" then HE.sv.debug = true; debug(); say("Debug messages on (until /reloadui). Now press E on the book.")
    elseif cmd == "sample" and HE.DEMOS[zo_strlower(rest)] then HE.Show(HE.DEMOS[zo_strlower(rest)])
    elseif cmd == "samples" then
        local t = {}
        for i, k in ipairs(HE.ORDER) do t[#t + 1] = i .. " " .. k end
        say("Samples (number = paper number in test builds): " .. table.concat(t, ", "))
    else help() end
end

---------------------------------------------------------------- long text in the saved file (1.3.0)
-- The game can't save a piece of text longer than 2,000 characters: it writes nil instead, and the words are gone
-- after the next reload or logout (user, Dec 14 2026: "the writing went away... it WAS there before reload"; the
-- saved file said "invalid string value (was your string larger than 2000 characters?)"). Papers may hold 4,000. So
-- just before the game saves (the player is "deactivated" for a reload, logout or zone change), every long text
-- in the saved table is cut into pieces under the limit, kept beside it under "<key>__parts"; when the player is
-- active again (and when the addon loads) the pieces are joined back. Pieces are cut between characters, never
-- inside one, so accented letters survive.
local LONG, PIECE = 1900, 1500
local function cutText(v)
    local parts, i, n = {}, 1, #v
    while i <= n do
        local j = math.min(n, i + PIECE - 1)
        -- don't end a piece in the middle of a character: back up while the next byte continues one
        while j < n and j > i do
            local b = v:byte(j + 1)
            if b < 128 or b >= 192 then break end
            j = j - 1
        end
        parts[#parts + 1] = v:sub(i, j)
        i = j + 1
    end
    return parts
end
local function packLong(t, depth)
    if depth > 12 then return end
    local cut = {}
    for k, v in pairs(t) do
        if type(v) == "table" then packLong(v, depth + 1)
        elseif type(k) == "string" and type(v) == "string" and #v > LONG then cut[k] = v end
    end
    for k, v in pairs(cut) do t[k] = nil; t[k .. "__parts"] = cutText(v) end
end
local function unpackLong(t, depth)
    if depth > 12 then return end
    local joined = {}
    for k, v in pairs(t) do
        if type(k) == "string" and type(v) == "table" and k:sub(-7) == "__parts" then joined[k] = table.concat(v)
        elseif type(v) == "table" then unpackLong(v, depth + 1) end
    end
    for k, v in pairs(joined) do t[k] = nil; t[k:sub(1, -8)] = v end
end
HE.PackLongText = function() if HE.sv then packLong(HE.sv, 0) end end
HE.UnpackLongText = function() if HE.sv then unpackLong(HE.sv, 0) end end

---------------------------------------------------------------- start up
local function onActivated()
    announced = {}          -- a new visit: greet each paper once again
    HE.missingTold = nil    -- and mention missing words once again
    HE.walkinTried = nil    -- and read the decor again (the owner may have changed their papers)
    HE.scEditing = true     -- 1.2.4: a new visit starts the safety check from fresh positions
    setNearLayer(false)
    HE.RefreshWorld()
    zo_callLater(HE.Scan, 1500)
end

-- 1.3.1 (Baertram's review, Dec 14 2026): each megaserver (NA, EU, PTS) keeps its own papers and settings, since the
-- same account can own the same house on each. Saved data from 1.3.0 and earlier had no server in it, so the first
-- time you log in on a server it starts with a copy of that. The old data itself is never changed or removed.
function HE.OpenSaved()
    HousersEphemera_SV = HousersEphemera_SV or {}
    local root, world = HousersEphemera_SV, GetWorldName()
    root.servers = root.servers or {}
    if not root.servers[world] then
        local mine = {}
        for k, v in pairs(root) do
            if k ~= "servers" then mine[k] = type(v) == "table" and ZO_DeepTableCopy(v) or v end
        end
        root.servers[world] = mine
    end
    return root.servers[world]
end

EVENT_MANAGER:RegisterForEvent(HE.name, EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= HE.name then return end
    EVENT_MANAGER:UnregisterForEvent(HE.name, EVENT_ADD_ON_LOADED)
    HE.sv = HE.OpenSaved()
    HE.Walkin.RegisterEvents()
    HE.UnpackLongText()                     -- 1.3.0: long papers were saved in pieces; join them back
    SLASH_COMMANDS["/ephemera"] = slashCommand
    HE.sv.debug = false
    -- test previews never outlive a session: a forgotten "/ephemera glow mimic" must not hide every paper's own glow
    HE.sv.glowPreview, HE.sv.flakeMode, HE.sv.festiveMode, HE.sv.greenMode, HE.sv.bloomMode = nil, nil, nil, nil, nil
    HE.sv.marks = HE.sv.marks or {}
    HE.sv.found = HE.sv.found or {}
    HE.sv.examinable = HE.sv.examinable or {}   -- item names the game shows an Examine prompt for (learned as you play)
    HE.sv.seen = HE.sv.seen or {}           -- seen["@owner/houseId"] = { [n] = true } (papers that home has)
    HE.sv.mine = HE.sv.mine or {}           -- papers you wrote: mine["@owner/houseId"][n] = spec
    HE.sv.imported = HE.sv.imported or {}   -- papers from other people's codes, same shape
    HE.SeedTouched()                        -- 1.2.4: homes touched before the lasting record began
    ZO_CreateStringId("SI_BINDING_NAME_HOUSERSEPHEMERA_READ", "Read a paper")
    ZO_CreateStringId("SI_BINDING_NAME_HOUSERSEPHEMERA_MARK", "Mark / unmark a paper (housing editor)")
    ZO_CreateStringId("SI_BINDING_NAME_HOUSERSEPHEMERA_COLLECTION", "Open your collection")
    ZO_CreateStringId("SI_BINDING_NAME_HOUSERSEPHEMERA_NEAR_READ", "Read (when beside a paper)")
    HE.HookReader()
    if HE.sv.sparkles == nil then HE.sv.sparkles = true end
    makeWorld()
    EVENT_MANAGER:RegisterForEvent(HE.name, EVENT_PLAYER_ACTIVATED, onActivated)
    -- 1.3.0: cut long text into pieces just before the game saves, and join it again when play resumes
    EVENT_MANAGER:RegisterForEvent(HE.name .. "LongText", EVENT_PLAYER_DEACTIVATED, function() HE.PackLongText() end)
    EVENT_MANAGER:RegisterForEvent(HE.name .. "LongText", EVENT_PLAYER_ACTIVATED, function() HE.UnpackLongText() end)
    hookExamine()
    ensureEBound()
    EVENT_MANAGER:RegisterForUpdate(HE.name .. "Tick", 250, update)
    EVENT_MANAGER:RegisterForUpdate(HE.name .. "Sparkle", 0, drawSparkles)
    EVENT_MANAGER:RegisterForUpdate(HE.name .. "Rescan", 5000, function() if GetCurrentZoneHouseId() ~= 0 then HE.Scan() end end)
end)

---------------------------------------------------------------- finder (Dec 8 2026)
-- /ephemera find <part of a name>: a tall glowing beacon over every placed piece whose name matches, seen
-- through walls and floors, plus a chat line with how far away and how high or low it is. For lost pieces
-- (user, Dec 8 18:42: clutter missing from the church, "maybe under ground?"). /ephemera find off clears it.
do
    local fworld, beams, hits, untilT = nil, {}, {}, 0
    local SEG = 7
    local function beam(i)
        if beams[i] then return beams[i] end
        if not fworld then
            fworld = WINDOW_MANAGER:CreateTopLevelWindow("HousersEphemeraFinder")
            fworld:SetHidden(false); fworld:SetDimensions(1, 1); fworld:SetMouseEnabled(false)
            fworld:SetClampedToScreen(false); fworld:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, -10, -10)
            fworld:Create3DRenderSpace(); fworld:SetDrawLayer(DL_BACKGROUND); fworld:SetDrawTier(DT_LOW)
        end
        local b = {}
        for k = 0, SEG do
            local t = WINDOW_MANAGER:CreateControl("HousersEphemeraFind" .. i .. "_" .. k, fworld, CT_TEXTURE)
            t:SetTexture(HE.TEX .. "glow.dds"); t:SetAnchor(CENTER, fworld, CENTER, 0, 0)
            t:SetAddressMode(TEX_MODE_CLAMP); t:SetHidden(true)
            t:Create3DRenderSpace(); t:Set3DRenderSpaceUsesDepthBuffer(false); t:SetBlendMode(TEX_BLEND_MODE_ADD)
            local s = (k == 0) and 1.2 or 0.6
            t:Set3DLocalDimensions(s, s)
            b[k] = t
        end
        beams[i] = b
        return b
    end
    local function hideAll()
        for _, b in pairs(beams) do for k = 0, SEG do b[k]:SetHidden(true) end end
        hits = {}
        EVENT_MANAGER:UnregisterForUpdate("HousersEphemeraFinder")
    end
    local function update()
        local now = GetFrameTimeSeconds()
        if now > untilT or GetCurrentZoneHouseId() == 0 then hideAll(); return end
        local heading = GetPlayerCameraHeading()
        for i, h in ipairs(hits) do
            local b = beam(i)
            for k = 0, SEG do
                local t = b[k]
                t:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(h.x, h.y + k * 45, h.z))
                t:Set3DRenderSpaceOrientation(0, heading + math.pi, 0)
                local a = (k == 0) and (0.75 + 0.25 * math.sin(now * 5)) or (0.55 - k * 0.06)
                t:SetColor(1.0, 0.25, 0.85, a)   -- magenta: no furnishing glows this colour (a blue beacon got mistaken for a brazier, Dec 8)
                t:SetHidden(false)
            end
        end
    end
    HE.SUBCOMMANDS["find"] = function(rest)
        local q = zo_strlower(zo_strtrim(rest or ""))
        local function say(m) d("|c9fd6ff[Ephemera]|r " .. m) end
        if q == "" or q == "off" then hideAll(); if q == "" then say("Type /ephemera find <part of a name>, e.g. /ephemera find skull. /ephemera find off clears the beacons.") end; return end
        hideAll()
        local _, px, py, pz = GetUnitRawWorldPosition("player")
        local found = 0
        local id = GetNextPlacedHousingFurnitureId()
        while id do
            local name = GetPlacedHousingFurnitureInfo(id)
            if name and zo_strlower(name):find(q, 1, true) then
                local x, y, z = HousingEditorGetFurnitureWorldPosition(id)
                if x then
                    found = found + 1
                    if found <= 12 then hits[#hits + 1] = { x = x, y = y, z = z } end
                    local dist = zo_sqrt((x - px) ^ 2 + (z - pz) ^ 2) / 100
                    local dy = (y - py) / 100
                    local hv = math.abs(dy) < 0.3 and "at your feet's level" or string.format("%.1f m %s you", math.abs(dy), dy > 0 and "above" or "below")
                    say(string.format("%s: %.1f m away, %s", zo_strformat("<<1>>", name), dist, hv))
                end
            end
            id = GetNextPlacedHousingFurnitureId(id)
        end
        if found == 0 then say("Nothing placed here with \"" .. q .. "\" in its name.") return end
        if found > 12 then say(found .. " found; beacons on the first 12. Try a longer name.") end
        say("Look for the pink beacons (they shine through walls and floors) for the next 2 minutes. /ephemera find off clears them.")
        untilT = GetFrameTimeSeconds() + 120
        EVENT_MANAGER:RegisterForUpdate("HousersEphemeraFinder", 0, update)
    end
end

---------------------------------------------------------------- /ephemera moveglow (1.3.0, user and GusThermopyle, Dec 14 2026)
-- A small panel to move the nearest paper's glow by hand, for pieces where the part you see isn't over the
-- piece's middle (a pile sunk into the ground with one book poking out to the side). Arrows are as you see
-- them from where you stand; the glow moves while you click. Owner only.
do
    local win, label, target, step = nil, nil, nil, 5
    local function sayM(m) d("|c9fd6ff[Ephemera]|r " .. m) end
    local function store()
        if not target then return nil end
        HE.sv.glowNudge = HE.sv.glowNudge or {}
        local hk = HE.HouseKey()
        HE.sv.glowNudge[hk] = HE.sv.glowNudge[hk] or {}
        local key = Id64ToString(target.id)
        HE.sv.glowNudge[hk][key] = HE.sv.glowNudge[hk][key] or { 0, 0, 0 }
        return HE.sv.glowNudge[hk][key], hk, key
    end
    local function show()
        local n = store()
        if label and n then
            local across = math.floor(math.sqrt(n[1] ^ 2 + n[3] ^ 2) + 0.5)
            label:SetText(string.format("Moved %d cm sideways or in/out, %d cm %s. Steps of %d cm.",
                across, math.abs(n[2]), n[2] < 0 and "down" or "up", step))
        end
    end
    -- the paper list is rebuilt every scan; always move the current entry for this piece
    local function fresh()
        if not target then return nil end
        local key = Id64ToString(target.id)
        for _, e in ipairs(HE.papers or {}) do if Id64ToString(e.id) == key then target = e; return e end end
        return target
    end
    local function move(side, up, toward)
        if not fresh() then return end
        local n = store()
        local _, px, _, pz = GetUnitRawWorldPosition("player")
        local dx, dz = px - target.x, pz - target.z
        local len = math.max(1, math.sqrt(dx * dx + dz * dz))
        local fx, fz, rx, rz = dx / len, dz / len, dz / len, -dx / len      -- toward you; to your right
        local mx, my, mz = (rx * side + fx * toward) * step, up * step, (rz * side + fz * toward) * step
        n[1], n[2], n[3] = n[1] + mx, n[2] + my, n[3] + mz
        target.x, target.y, target.z = target.x + mx, target.y + my, target.z + mz
        show()
    end
    local function reset()
        if not fresh() then return end
        local n, hk, key = store()
        target.x, target.y, target.z = target.x - n[1], target.y - n[2], target.z - n[3]
        HE.sv.glowNudge[hk][key] = nil
        show(); sayM("This glow is back where Ephemera puts it on its own.")
    end
    local function close()
        if win then win:SetHidden(true) end
        if target then
            local hk = HE.HouseKey()
            local h = HE.sv.glowNudge and HE.sv.glowNudge[hk]
            local n = h and h[Id64ToString(target.id)]
            if n and n[1] == 0 and n[2] == 0 and n[3] == 0 then h[Id64ToString(target.id)] = nil end
        end
        target = nil
        HE.CursorOff()
    end
    local function build()
        win = WINDOW_MANAGER:CreateTopLevelWindow("HousersEphemeraMoveGlow")
        win:SetDimensions(420, 250)
        win:SetAnchor(RIGHT, GuiRoot, RIGHT, -60, 0)
        win:SetMovable(true); win:SetMouseEnabled(true); win:SetClampedToScreen(true); win:SetHidden(true)
        local bg = WINDOW_MANAGER:CreateControlFromVirtual("HousersEphemeraMoveGlowBG", win, "ZO_DefaultBackdrop")
        bg:SetAnchorFill(win)
        local title = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
        title:SetFont("ZoFontWinH3"); title:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 12); title:SetText("Move this glow")
        label = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
        label:SetFont("ZoFontGameSmall"); label:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 44); label:SetWidth(384)
        local k = 0
        local function btn(text, col, row, fn)
            k = k + 1
            local b = WINDOW_MANAGER:CreateControlFromVirtual("HousersEphemeraMoveGlowBtn" .. k, win, "ZO_DefaultButton")
            b:SetDimensions(124, 28); b:ClearAnchors()
            b:SetAnchor(TOPLEFT, win, TOPLEFT, 14 + col * 132, 78 + row * 36)
            b:SetText(text); b:SetHandler("OnClicked", fn)
            return b
        end
        btn("Up", 1, 0, function() move(0, 1, 0) end)
        btn("Left", 0, 1, function() move(-1, 0, 0) end)
        btn("Right", 2, 1, function() move(1, 0, 0) end)
        btn("Down", 1, 2, function() move(0, -1, 0) end)
        btn("Closer", 0, 0, function() move(0, 0, 1) end)
        btn("Further", 2, 0, function() move(0, 0, -1) end)
        local stepBtn
        stepBtn = btn("Small steps", 1, 1, function()
            step = (step == 5) and 25 or 5
            stepBtn:SetText(step == 5 and "Small steps" or "Big steps"); show()
        end)
        btn("Start over", 0, 3, reset)
        btn("Done", 2, 3, close)
    end
    HE.SUBCOMMANDS["moveglow"] = function()
        if not canEdit() then sayM("Only the home's owner (or someone with decorating rights) can move a glow.") return end
        local _, px, py, pz = GetUnitRawWorldPosition("player")
        local best, bestD
        for _, e in ipairs(HE.papers or {}) do
            local d2 = math.sqrt(((e.px or e.x) - px) ^ 2 + ((e.pz or e.z) - pz) ^ 2)
            if not bestD or d2 < bestD then best, bestD = e, d2 end
        end
        if not best or bestD > 800 then sayM("Stand near the marked paper whose glow you want to move, then try again.") return end
        target = best
        if not win then build() end
        show(); win:SetHidden(false)
        SetGameCameraUIMode(true)
        sayM("Moving the glow on the nearest paper. Click the arrows (as you see it from where you stand), then Done.")
    end
end
