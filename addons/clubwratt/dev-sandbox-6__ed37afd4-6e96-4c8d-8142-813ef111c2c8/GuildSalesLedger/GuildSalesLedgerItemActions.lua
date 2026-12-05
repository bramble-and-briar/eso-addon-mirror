-- GuildSalesLedgerItemActions.lua: what the ledger counts as one item.
--
-- A piece of a set that goes into the set collection is bought to be bound: its buyer makes it
-- again at a transmute station, in the trait and quality wanted. So what such a piece goes for
-- hangs on the piece alone, and its every trait, quality and level is one item here: one
-- average, one price to beat, one row on the ledger's screen. The game numbers each trait of a
-- piece as an item of its own, so the key of them all is built from the id the collection
-- names the piece by (StoreUtils.PieceKey).
--
-- Everything else keeps the key its link gives (StoreUtils.KeyOfLink): crafted gear, where the
-- trait and quality are what is paid for, potions, materials, plans.
--
-- Asking the game about an item by its link costs add-on memory that is not given back (about
-- 0.8 KB per item id in a run of the game), so the answer is kept by item id for the UI load,
-- and what has many items and can wait (a trader scan) keeps the links' own keys and asks only
-- about the few items a question is about (MarketActions).
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils

local Item = {}

local PIECE_FUNCTIONS = { "IsItemLinkSetCollectionPiece", "GetItemLinkSetInfo", "GetItemLinkItemSetCollectionSlot", "GetNumItemSetCollectionPieces", "GetItemSetCollectionPieceInfo" }
local KEPT_LIMIT = 10000        -- item ids whose answer is kept; over it all are dropped and asked again

local supported = nil           -- the client has the set collection's functions
local pieceOf, kept = {}, 0     -- item id -> the id of its piece, false where the item is no piece
local keyOf = {}                -- a piece's id -> its key
local state = "no item asked about yet"

---@return boolean
local function Supported()
    if supported == nil then
        supported = true
        for _, name in ipairs(PIECE_FUNCTIONS) do
            if type(rawget(_G, name)) ~= "function" then
                supported = false
                state = "this client lacks " .. name .. ": every trait and quality of a set piece is an item of its own"
                GSL.Log("items: %s", state)
                break
            end
        end
        if supported then
            state = "a set piece is one item whatever its trait, quality and level"
        end
    end
    return supported
end

---@param a any a collection slot (an id64)
---@param b any
---@return boolean
local function SameSlot(a, b)
    local equal = rawget(_G, "AreId64sEqual")
    if type(equal) == "function" then
        return equal(a, b) == true
    end
    return a == b
end

---The piece an item is, as the set collection names it: the piece of the item's set that goes
---into the item's slot.
---@param link string
---@return integer|false pieceId false where the item is no collection piece
local function FindPiece(link)
    if not IsItemLinkSetCollectionPiece(link) then
        return false
    end
    local _hasSet, _setName, _bonuses, _equipped, _maxEquipped, setId = GetItemLinkSetInfo(link, false)
    local slot = GetItemLinkItemSetCollectionSlot(link)
    if type(setId) ~= "number" or setId <= 0 or slot == nil then
        return false
    end
    for index = 1, GetNumItemSetCollectionPieces(setId) or 0 do
        local pieceId, pieceSlot = GetItemSetCollectionPieceInfo(setId, index)
        if type(pieceId) == "number" and pieceId > 0 and SameSlot(pieceSlot, slot) then
            return pieceId
        end
    end
    -- A piece the collection does not name: it keeps its own key.
    GSL.Count("piecesUnnamed")
    return false
end

---@param itemId integer
---@param link string
---@return integer|false pieceId
local function PieceOf(itemId, link)
    local pieceId = pieceOf[itemId]
    if pieceId ~= nil then
        return pieceId
    end
    pieceId = false
    if Supported() then
        local ok, found = pcall(FindPiece, link)
        if ok then
            pieceId = found
        else
            -- The collection's functions are there and fail: no item is asked about again.
            supported = false
            state = "the set collection could not be asked (" .. tostring(found) .. "): every trait and quality of a set piece is an item of its own"
            GSL.Log("items: %s", state)
        end
    end
    if kept >= KEPT_LIMIT then
        pieceOf, keyOf, kept = {}, {}, 0
    end
    pieceOf[itemId] = pieceId
    kept = kept + 1
    return pieceId
end

---An item's key as the ledger counts items: a set piece's in whatever trait, quality and level,
---else the key the link gives.
---@param link string an item link as the game writes it
---@return string|nil key nil where this is no item link
---@return integer|nil itemId the id the key begins with: the piece's for a set piece
---@return boolean piece the item is a set piece
function Item.KeyOfLink(link)
    local key, itemId = StoreUtils.KeyOfLink(link)
    if not key then
        return nil, nil, false
    end
    local pieceId = PieceOf(itemId, link)
    if not pieceId then
        return key, itemId, false
    end
    local pieceKey = keyOf[pieceId]
    if not pieceKey then
        pieceKey = StoreUtils.PieceKey(pieceId)
        keyOf[pieceId] = pieceKey
    end
    return pieceKey, pieceId, true
end

---@param link string
---@return boolean the item is a set piece: its trait, quality and level do not tell it apart
function Item.IsPiece(link)
    local _key, _itemId, piece = Item.KeyOfLink(link)
    return piece
end

---An item's name as the ledger keeps it and a trader's results show it.
---@param link string
---@return string
function Item.NameOfLink(link)
    local name = GetItemLinkName(link)
    if type(name) ~= "string" or name == "" then
        return "Item " .. tostring(GetItemLinkItemId(link))
    end
    local format = rawget(_G, "SI_TOOLTIP_ITEM_NAME")
    if format then
        return zo_strformat(format, name)
    end
    return zo_strformat("<<1>>", name)
end

---Forget every answer and ask the client again (tests).
function Item.Reset()
    supported, pieceOf, keyOf, kept = nil, {}, {}, 0
    state = "no item asked about yet"
end

---@return string
function Item.StateText()
    return state
end

GSL.Item = Item
