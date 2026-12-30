local this = QuestBlocker
this.Books = {}
local books = this.Books

local EVENT_NAMESPACE = this.Name .. "_Books"
-- How close together a book and a quest that starts or moves on have to be for the book to count as a quest book.
local QUEST_BOOK_WINDOW_MS = 2000

function books.GetMode(account, character)
    if not account.enabled then return "none" end
    return this.SelectProfile(account, character).skipBooks
end

function books.IsQuestBook(mode, openedAt, questMovedAt)
    return mode == "notQuest" and questMovedAt ~= nil and math.abs(openedAt - questMovedAt) <= QUEST_BOOK_WINDOW_MS
end

local function GetCurrentMode()
    return books.GetMode(this.state.accountWide, this.state.character)
end

-- Shows a skipped book again, unless the player has gone on to another window.
local function Reopen(book)
    this.state.skippedBook = nil
    if not SCENE_MANAGER:IsShowingBaseScene() and not SCENE_MANAGER:IsShowingBaseSceneNext() then return end
    LORE_READER:Show(book.title, book.body, book.medium, book.isTitleShown,
        GetLoreBookOverrideImageFromBookId(book.bookId))
end

-- The Lore Library doesn't send this event, so its books are never skipped.
local function OnShowBook(_, title, body, medium, isTitleShown, bookId)
    this.state.skippedBook = nil
    local now = GetGameTimeMilliseconds()
    if this.Conversations.IsPaused() or books.IsQuestBook(GetCurrentMode(), now, this.state.questMovedAt) then return end
    this.state.skippedBook = {
        title = title, body = body, medium = medium, isTitleShown = isTitleShown, bookId = bookId, openedAt = now,
    }
    EndInteraction(INTERACTION_BOOK)
end

local function OnHideBook()
    local book = this.state.skippedBook
    if book == nil then return end
    -- The game itself closes only the keyboard window here.
    SCENE_MANAGER:Hide("gamepad_loreReaderDefault")
    book.isClosed = true
    -- The game might handle this event after us, so the book is shown again once every handler has run.
    if book.isQuestBook then
        zo_callLater(function()
            if this.state.skippedBook == book then Reopen(book) end
        end, 0)
    end
end

local function OnQuestMoved()
    this.state.questMovedAt = GetGameTimeMilliseconds()
    local book = this.state.skippedBook
    if book == nil or not books.IsQuestBook(GetCurrentMode(), book.openedAt, this.state.questMovedAt) then return end
    -- Until the game has closed the book, showing it again would do nothing.
    book.isQuestBook = true
    if book.isClosed then Reopen(book) end
end

local function Listen(isNeeded, event, callback)
    if isNeeded then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, event, callback)
    else
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAMESPACE, event)
    end
end

-- Listens only for what the settings need. Call it whenever they change.
function books.Refresh()
    local mode = GetCurrentMode()
    this.state.skippedBook = nil
    this.state.questMovedAt = nil
    Listen(mode ~= "none", EVENT_SHOW_BOOK, OnShowBook)
    Listen(mode ~= "none", EVENT_HIDE_BOOK, OnHideBook)
    Listen(mode == "notQuest", EVENT_QUEST_ADDED, OnQuestMoved)
    Listen(mode == "notQuest", EVENT_QUEST_ADVANCED, OnQuestMoved)
end
