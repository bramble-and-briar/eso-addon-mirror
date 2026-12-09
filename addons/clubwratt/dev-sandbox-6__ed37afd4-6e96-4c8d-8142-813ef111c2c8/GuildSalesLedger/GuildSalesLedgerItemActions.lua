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
-- 0.8 KB per item id in a run of the game), so what has many items and can wait (a trader scan)
-- keeps the links' own keys and asks only about the few items a question is about
-- (MarketActions), and an answer the game gave for certain is saved by item id
-- (AnswersActions; the lean-memory plan, P1: through 0.33.0 it was kept for the UI load, and the
-- next UI load asked again). Only a definite answer is saved, since it stands for good: the
-- piece's id as the collection names it, "no piece" of an item the game knows, an item's type.
-- What the game could not say (its functions missing or failing, an item it does not know, a
-- piece the collection does not name) is kept for the UI load as before and asked again at the next.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local Answers = GSL.Answers

local Item = {}

local PIECE_FUNCTIONS = { "IsItemLinkSetCollectionPiece", "GetItemLinkSetInfo", "GetItemLinkItemSetCollectionSlot", "GetNumItemSetCollectionPieces", "GetItemSetCollectionPieceInfo" }
local KEPT_LIMIT = 10000        -- item ids whose answer is kept; over it all are dropped and asked again
-- The item types whose link fields (subtype, level, instance) say what is paid for.
local FIELD_TYPES = { "ITEMTYPE_WEAPON", "ITEMTYPE_ARMOR", "ITEMTYPE_POTION", "ITEMTYPE_POISON", "ITEMTYPE_GLYPH_WEAPON", "ITEMTYPE_GLYPH_ARMOR", "ITEMTYPE_GLYPH_JEWELRY",
    "ITEMTYPE_MASTER_WRIT" }
local fieldTypes = nil          -- those types' numbers on this client

local supported = nil           -- the client has the set collection's functions
local pieceOf, kept = {}, 0     -- item id -> the id of its piece, false where it is none: the answers that are not saved, for this UI load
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

local typeLink, typeAnswer = nil, nil    -- the link last asked its type, and the answer: one item's questions ask it once

---What type the game says an item is of: the sign that it knows the item at all. The questions
---about one item come one after the other (a companion's, the category, its own quality), so the
---link last asked is remembered and the game is asked its type once for them all.
---@param link string
---@return integer|nil itemType nil where the question is missing, fails, or the game holds no such item
local function TypeOf(link)
    if link == typeLink and typeAnswer ~= nil then
        return typeAnswer
    end
    local getType = rawget(_G, "GetItemLinkItemType")
    if type(getType) ~= "function" then
        return nil
    end
    local ok, itemType = pcall(getType, link)
    if ok and type(itemType) == "number" and itemType ~= (rawget(_G, "ITEMTYPE_NONE") or 0) then
        typeLink, typeAnswer = link, itemType
        return itemType
    end
    return nil
end
Item.TypeOf = TypeOf

---The piece an item is, as the set collection names it: the piece of the item's set that goes
---into the item's slot.
---@param link string
---@return integer|false pieceId false where the item is no collection piece
---@return boolean definite the game said so for certain: the piece's id, or its plain no
local function FindPiece(link)
    local isPiece = IsItemLinkSetCollectionPiece(link)
    if not isPiece then
        -- The game's plain no is saved with no further question (one more question about the item
        -- may be one more first lookup). It says no of an id it holds no item for as well: such an
        -- id is no piece until an update of the game, and an update drops every answer (AnswersActions).
        return false, isPiece == false
    end
    local _hasSet, _setName, _bonuses, _equipped, _maxEquipped, setId = GetItemLinkSetInfo(link, false)
    local slot = GetItemLinkItemSetCollectionSlot(link)
    if type(setId) ~= "number" or setId <= 0 or slot == nil then
        return false, false
    end
    for index = 1, GetNumItemSetCollectionPieces(setId) or 0 do
        local pieceId, pieceSlot = GetItemSetCollectionPieceInfo(setId, index)
        if type(pieceId) == "number" and pieceId > 0 and SameSlot(pieceSlot, slot) then
            return pieceId, true
        end
    end
    -- A piece the collection does not name: it keeps its own key (and is asked about again: a later collection may name it).
    GSL.Count("piecesUnnamed")
    return false, false
end

---@param itemId integer
---@param link string
---@return integer|false pieceId
local function PieceOf(itemId, link)
    local pieceId = pieceOf[itemId]
    if pieceId ~= nil then
        return pieceId
    end
    -- Saved from an earlier UI load: the game is not asked.
    pieceId = Answers.Piece(itemId)
    if pieceId ~= nil then
        return pieceId
    end
    pieceId = false
    if Supported() then
        local ok, found, definite = pcall(FindPiece, link)
        if ok then
            pieceId = found
            if definite then
                -- Held once, in the saved variables: nothing is kept beside it for the UI load.
                Answers.SetPiece(itemId, pieceId)
                if Answers.Piece(itemId) == pieceId then
                    return pieceId
                end
            end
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

---Item.KeyOfLink's key of the item the ledger holds for a link (THE ITEM RESOLVER, Finder.TextOfLink): for an item whose
---id alone says what it is and that the scans hold under another subtype and level than the link's (a craft bag's link
---carries 0 and 0), the held entry's key; else the link's own. For the readers that go by the item's key (the item's
---card, Create Listing's market, the lookup's seek). A string made only where the held key is another than the link's.
---@param link string
---@param plain boolean|nil the link's own key as StoreUtils.KeyOfLink makes it, a set piece's too (not its piece key)
---@return string|nil key
---@return integer|nil itemId
---@return boolean piece
function Item.HeldKeyOfLink(link, plain)
    local key, itemId, piece
    if plain then
        key, itemId = StoreUtils.KeyOfLink(link)
        piece = false
    else
        key, itemId, piece = Item.KeyOfLink(link)
    end
    local Finder = GSL.Finder
    if not key or piece or not (Finder and Finder.TextOfLink) then
        return key, itemId, piece
    end
    local text = Finder.TextOfLink(link)
    if not text or StoreUtils.IsKeyOf(key, text) then
        return key, itemId, piece
    end
    local held = StoreUtils.ReadItem(text)
    return held or key, itemId, piece
end

---@param link string
---@return boolean the item is a set piece: its trait, quality and level do not tell it apart
function Item.IsPiece(link)
    local _key, _itemId, piece = Item.KeyOfLink(link)
    return piece
end

---@param link string
---@return boolean the item is a companion's gear, whatever type the game files it under
function Item.IsCompanions(link)
    local _key, itemId = StoreUtils.KeyOfLink(link)
    local known = itemId and Answers.Companion(itemId)
    if known ~= nil then
        return known
    end
    local getCategory, companion = rawget(_G, "GetItemLinkActorCategory"), rawget(_G, "GAMEPLAY_ACTOR_CATEGORY_COMPANION")
    if type(getCategory) ~= "function" or companion == nil then
        return false
    end
    local ok, category = pcall(getCategory, link)
    local companions = ok and category == companion
    -- Saved where the game said so of an item it knows (it files an item it does not know under the player's).
    if itemId and ok and (companions or TypeOf(link) ~= nil) then
        Answers.SetCompanion(itemId, companions)
    end
    return companions
end

---Whether an item's link fields say what is paid for (FIELD_TYPES), as the game's answers give it now.
---@param link string
---@return boolean own
---@return boolean definite the game said what type the item is of, and whether it is a companion's
local function AskOwn(link)
    if not fieldTypes then
        fieldTypes = {}
        for _, name in ipairs(FIELD_TYPES) do
            local itemType = rawget(_G, name)
            if itemType ~= nil then
                fieldTypes[itemType] = true
            end
        end
    end
    local itemType = TypeOf(link)
    if not itemType then
        return false, false
    end
    local companions = Item.IsCompanions(link)
    local _key, itemId = StoreUtils.KeyOfLink(link)
    return companions or fieldTypes[itemType] == true, itemId ~= nil and Answers.Companion(itemId) ~= nil
end

---@param link string
---@return boolean own the item goes for its own quality and level
local function OwnOf(link)
    local _key, itemId = StoreUtils.KeyOfLink(link)
    local known = itemId and Answers.Own(itemId)
    if known ~= nil then
        return known, true
    end
    local own, definite = AskOwn(link)
    if definite then
        Answers.SetOwn(itemId, own)
    end
    return own, definite
end

---Whether an item's id alone says what it is. A link's subtype and level fields say the quality
---and level of gear, potions, poisons and glyphs, and a master writ's fields say its task; for
---everything else (materials, furnishings, plans, motifs, food) they say nothing a buyer pays
---for, and the game writes them differently from one source of a link to the next (a vendor's
---link, a sale's link). The game is asked for the item's type, so this is for an item the game
---has already been asked about: a tooltip's, a listing's.
---@param link string
---@return boolean
function Item.IdSaysItem(link)
    -- (Of an item the game knows, the one is the other's opposite; of one it does not, both are no.)
    local own, definite = OwnOf(link)
    if definite then
        return not own
    end
    return not own and TypeOf(link) ~= nil
end

---Whether an item goes for its own quality and level: gear, potions, poisons, glyphs and writs,
---whose link fields say what is paid for (a set piece apart, which goes for what the piece goes
---for: the caller's to tell). A companion's gear is the case in point: each weight and trait is
---an item of its own, and of one item the purple one sells and the green one does not.
---@param link string
---@return boolean
function Item.OwnQuality(link)
    return (OwnOf(link))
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
---A link as of the item undamaged and charged, for a tooltip laid out from a link the ledger
---made (the user, 2026-12-06: "The armor bar that renders should not be showing 0 armor out of
---however much. It should just be showing armor and the number"). The game's tooltip reads a
---piece of armour's rating with its condition and says "effective/full" where they differ
---(itemtooltips.lua:243-253), and draws the condition or the charges as a bar (:849-862).
---@param link string
---@return string
function Item.Whole(link)
    local decays, charged, most = rawget(_G, "DoesItemLinkHaveArmorDecay"), rawget(_G, "DoesItemLinkHaveEnchantCharges"), rawget(_G, "GetItemLinkMaxEnchantCharges")
    if type(decays) == "function" and decays(link) then
        return StoreUtils.WithCharge(link, 10000)
    end
    if type(charged) == "function" and type(most) == "function" and charged(link) then
        local charges = tonumber(most(link)) or 0
        if charges > 0 then
            return StoreUtils.WithCharge(link, charges)
        end
    end
    return link
end

---@param keepSaved boolean|nil true: as a UI load does, what was held for the UI load is gone and the saved answers stay
function Item.Reset(keepSaved)
    supported, pieceOf, keyOf, kept, fieldTypes = nil, {}, {}, 0, nil
    typeLink, typeAnswer = nil, nil
    state = "no item asked about yet"
    if keepSaved then
        Answers.Reset()
    else
        Answers.Forget()
    end
end

---@return integer the item ids whose answer is kept for the UI load alone: what the game could not say for certain (Finder.LogHeld)
function Item.Kept()
    return kept
end

---@return string
function Item.StateText()
    return state
end

GSL.Item = Item

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("ItemActions")
end
