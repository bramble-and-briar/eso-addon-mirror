-- GuildSalesLedgerAnswersActions.lua: the game's answers about items, kept in the saved variables.
--
-- One job: remember what the game said of an item id (what the Market files it under, whether it
-- is a set piece and which, whether it goes for its own quality, whether it is a companion's) and
-- of a level code (its rank), so that the game is asked once and not once a UI load (the
-- lean-memory plan, P1; AnswersUtils has the form and why it is by item id). Whoever asks the game
-- (ItemActions, FinderActions) reads here first and saves here what the game answered for
-- certain: an answer the game did not give (a function missing, a call that failed, an item it
-- does not know, a name not asked about for want of room) is never saved, since a wrong answer
-- here would stand for good.
--
-- Its own part of the saved variables, account-wide (what an item is does not hang on the
-- megaserver): savedVars.answers = { v, api, n, b = 256 strings, ranks = { [level code] = rank } }.
-- Nothing else is written by this file and no other file writes this. The store is dropped whole
-- where its version or the game's API version is another (an update may make an item a set
-- piece), a bucket that is not sound is emptied alone, a bucket at 1,800 bytes is begun anew, and
-- at AnswersUtils.CAP items so is the whole: what was dropped is asked again as it is met.
local GSL = GuildSalesLedger
local AnswersUtils = GSL.AnswersUtils

local Answers = {}

local Find, Decode, Encode, BucketOf = AnswersUtils.Find, AnswersUtils.Decode, AnswersUtils.Encode, AnswersUtils.BucketOf
local SIZE = AnswersUtils.SIZE

local saved = nil       -- savedVars.answers, once looked at this UI load
local checked = {}      -- [bucket] = true: found sound this UI load

local function ApiVersion()
    local get = rawget(_G, "GetAPIVersion")
    return type(get) == "function" and tonumber(get()) or 0
end

local function Fresh(why)
    local buckets = {}
    for index = 1, AnswersUtils.BUCKETS do
        buckets[index] = ""
    end
    local was = GSL.state.savedVars.answers
    saved = { v = AnswersUtils.VERSION, api = ApiVersion(), n = 0, b = buckets, ranks = {} }
    GSL.state.savedVars.answers = saved
    checked = {}
    if why then
        GSL.Log("answers: begun anew (%s): %d item(s) will be asked about again as they are met", why, type(was) == "table" and tonumber(was.n) or 0)
    end
    return saved
end

---The store, looked at once a UI load: begun anew where it is not this version's or this game's.
local function Saved()
    if saved and GSL.state.savedVars.answers == saved then
        return saved
    end
    local held = GSL.state.savedVars.answers
    checked = {}
    if type(held) ~= "table" then
        return Fresh(nil)
    end
    if held.v ~= AnswersUtils.VERSION then
        return Fresh("saved in another form, version " .. tostring(held.v))
    end
    if held.api ~= ApiVersion() then
        return Fresh(GSL.Fmt("saved under the game's API version %s, now %s: an update may change what an item is", tostring(held.api), tostring(ApiVersion())))
    end
    if type(held.b) ~= "table" or #held.b ~= AnswersUtils.BUCKETS or type(held.n) ~= "number" then
        return Fresh("its buckets are not all there")
    end
    if type(held.ranks) ~= "table" then
        held.ranks = {}
    end
    saved = held
    return saved
end

---An item's bucket, sound: one that is not is emptied here, alone, at its first reading of a UI load.
---@return string bucket, integer index, table store
local function BucketFor(itemId)
    local store = Saved()
    local index = BucketOf(itemId)
    local bucket = store.b[index]
    if not checked[index] then
        if not AnswersUtils.Valid(bucket, index) then
            local held = type(bucket) == "string" and math.floor(#bucket / SIZE) or 0
            GSL.Log("answers: bucket %d was not sound (%s): emptied, its %d item(s) are asked about again as they are met", index,
                type(bucket) == "string" and (#bucket .. " bytes") or type(bucket), held)
            GSL.Count("answersBucketsDropped")
            bucket = ""
            store.b[index] = bucket
            store.n = math.max(0, store.n - held)
        end
        checked[index] = true
    end
    return bucket, index, store
end

---@return integer|nil category, integer piece, integer own, integer companion, integer pieceId  nil where the item has no record
local function Read(itemId)
    if type(itemId) ~= "number" or itemId < 0 or itemId > AnswersUtils.MAX_ID or itemId ~= math.floor(itemId) then
        return nil, 0, 0, 0, 0
    end
    local bucket = BucketFor(itemId)
    local at = Find(bucket, itemId)
    if not at then
        return nil, 0, 0, 0, 0
    end
    local _id, category, piece, own, companion, pieceId = Decode(bucket, at)
    return category, piece, own, companion, pieceId
end

---Write an item's record with one answer changed: in place where it has one, at its bucket's end where not.
---@param itemId integer
---@param field integer 1 category, 2 piece, 3 own, 4 companion
---@param value integer
---@param pieceId integer|nil with field 2
local function Write(itemId, field, value, pieceId)
    if type(itemId) ~= "number" or itemId < 0 or itemId > AnswersUtils.MAX_ID or itemId ~= math.floor(itemId) then
        return
    end
    local bucket, index, store = BucketFor(itemId)
    local at = Find(bucket, itemId)
    local category, piece, own, companion, held = 0, 0, 0, 0, 0
    if at then
        local _id
        _id, category, piece, own, companion, held = Decode(bucket, at)
    end
    local wasCategory, wasPiece, wasOwn, wasCompanion, wasHeld = category, piece, own, companion, held
    if field == 1 then
        category = value
    elseif field == 2 then
        piece, held = value, pieceId or 0
    elseif field == 3 then
        own = value
    else
        companion = value
    end
    if at and category == wasCategory and piece == wasPiece and own == wasOwn and companion == wasCompanion and held == wasHeld then
        return      -- as it stands: nothing is written
    end
    local record = Encode(itemId, category, piece, own, companion, held)
    if not record then
        return
    end
    if at then
        store.b[index] = string.sub(bucket, 1, at - 1) .. record .. string.sub(bucket, at + SIZE)
        return
    end
    if store.n >= AnswersUtils.CAP then
        -- Emptied in place (the level ranks stay: a few dozen, and no item's).
        GSL.Log("answers: begun anew (it held its most, %d item(s)): they are asked about again as they are met", store.n)
        for each = 1, AnswersUtils.BUCKETS do
            store.b[each] = ""
        end
        store.n, bucket = 0, ""
    elseif #bucket + SIZE > AnswersUtils.LIMIT then
        GSL.Log("answers: bucket %d was full (%d bytes): begun anew, its item(s) are asked about again as they are met", index, #bucket)
        GSL.Count("answersBucketsDropped")
        store.n = math.max(0, store.n - math.floor(#bucket / SIZE))
        bucket = ""
    end
    store.b[index] = bucket .. record
    store.n = store.n + 1
    GSL.Count("answersSaved")
end

---@param itemId integer
---@return string|nil category what the Market files the item under; nil where the game was not asked or did not say
function Answers.Category(itemId)
    local category = Read(itemId)
    return category and AnswersUtils.CategoryName(category) or nil
end

---@param itemId integer
---@param category string a category's name, as the game's answers gave it for certain
function Answers.SetCategory(itemId, category)
    local code = AnswersUtils.CategoryCode(category)
    if code then
        Write(itemId, 1, code)
    end
end

---@param itemId integer
---@return integer|false|nil pieceId the set collection's id of the piece the item is; false: the game said it is none; nil: not known
function Answers.Piece(itemId)
    local category, piece, _own, _companion, pieceId = Read(itemId)
    if category == nil or piece == 0 then
        return nil
    end
    if piece == 2 and pieceId > 0 then
        return pieceId
    end
    if piece == 1 then
        return false
    end
    return nil
end

---@param itemId integer
---@param pieceId integer|false the piece's id, or false where the game said the item is no piece
function Answers.SetPiece(itemId, pieceId)
    if pieceId == false then
        Write(itemId, 2, 1, 0)
    elseif type(pieceId) == "number" and pieceId > 0 and pieceId <= AnswersUtils.MAX_ID and pieceId == math.floor(pieceId) then
        Write(itemId, 2, 2, pieceId)
    end
end

local function Flag(value)
    if value == 2 then
        return true
    elseif value == 1 then
        return false
    end
    return nil
end

---@param itemId integer
---@return boolean|nil whether the item goes for its own quality (Item.OwnQuality); nil: not known
function Answers.Own(itemId)
    local category, _piece, own = Read(itemId)
    if category == nil then
        return nil
    end
    return Flag(own)
end

---@param itemId integer
---@param own boolean
function Answers.SetOwn(itemId, own)
    if type(own) == "boolean" then
        Write(itemId, 3, own and 2 or 1)
    end
end

---@param itemId integer
---@return boolean|nil whether the item is a companion's gear; nil: not known
function Answers.Companion(itemId)
    local category, _piece, _own, companion = Read(itemId)
    if category == nil then
        return nil
    end
    return Flag(companion)
end

---@param itemId integer
---@param companion boolean
function Answers.SetCompanion(itemId, companion)
    if type(companion) == "boolean" then
        Write(itemId, 4, companion and 2 or 1)
    end
end

---@param code string a level code (FinderUtils.LevelCode)
---@return integer|nil rank
function Answers.Rank(code)
    local rank = Saved().ranks[code]
    return type(rank) == "number" and rank > 0 and rank or nil
end

---@param code string
---@param rank integer the rank the game's two answers gave; 0 (it did not say) is not saved
function Answers.SetRank(code, rank)
    if type(code) ~= "string" or #code > 24 or type(rank) ~= "number" or rank <= 0 or rank ~= math.floor(rank) then
        return
    end
    local ranks = Saved().ranks
    if ranks[code] == rank then
        return
    end
    if ranks[code] == nil then
        local count = 0
        for _ in pairs(ranks) do
            count = count + 1
        end
        if count >= AnswersUtils.RANKS_CAP then
            ranks = {}
            Saved().ranks = ranks
        end
    end
    ranks[code] = rank
end

---Every item the game said goes for its own quality and is no set piece (FinderActions' estimates
---begin a UI load with them: what a judging learned of an item, through 0.33.0 for the UI load).
---@param each fun(itemId: integer)
function Answers.EachOwn(each)
    for index = 1, AnswersUtils.BUCKETS do
        local bucket = BucketFor(index - 1)
        for at = 1, #bucket - SIZE + 1, SIZE do
            local itemId, _category, piece, own = Decode(bucket, at)
            if own == 2 and piece == 1 then
                each(itemId)
            end
        end
    end
end

---@return integer items with a record
---@return integer bytes what the store takes, by the add-on's own count (Lua 5.1's)
---@return integer codes level codes with a rank
function Answers.Totals()
    local store = Saved()
    local bytes = 64 + 16 * AnswersUtils.BUCKETS
    for index = 1, AnswersUtils.BUCKETS do
        bytes = bytes + 25 + #(type(store.b[index]) == "string" and store.b[index] or "")
    end
    local codes = 0
    for code in pairs(store.ranks) do
        bytes, codes = bytes + 40 + 25 + #tostring(code), codes + 1
    end
    return store.n, bytes, codes
end

---Drop every answer (tests; no settings row does: the store drops itself on a change of its version or the game's API version).
function Answers.Forget()
    Fresh(nil)
end

---Look at the saved variables anew, as a UI load does (tests).
function Answers.Reset()
    saved, checked = nil, {}
end

---@return string
function Answers.StateText()
    local n, bytes, codes = Answers.Totals()
    return GSL.Fmt("the game's answers kept for %d item(s) and %d level code(s), about %.2f MB", n, codes, bytes / (1024 * 1024))
end

GSL.Answers = Answers

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("AnswersActions")
end
