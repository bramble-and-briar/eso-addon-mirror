-- Questions: what the game is asked about items, and when. Items marks a link its own fields cannot settle as an
-- item of its own and says "item unknown" (item, item id); this asks the game about that id once in the life of
-- the saved data, keeps the answer (facts/Answers) and hands it to Items, which settles the item or folds it into
-- the item its id or its name already is. The answer holds where a trader's Browse tab files the item
-- (TradeSearch.Filed), asked of the same link in the same step, so the Market's Category filter can hold the
-- trader's own categories (features/market) at no question of its own.
--
--   Questions.MOST_A_SESSION   2,500: ids asked at most in one session (each costs about 0.8 KB of the pool until
--                              the game restarts: 2 MB). What is left waits for the next session
--   Questions.A_STEP           4: ids asked at most in one step of the job
--   Questions.Asked()          how many ids were asked this session
--   Questions.FILINGS_A_SESSION   1,500: answers kept before the filing was asked (facts/Answers: filing 0) that
--                              one session queues to be asked again, so a session's questions still leave 1,000
--                              for the items new to it
--   Questions.CATEGORIES_A_SESSION   300: categories asked for at most in one session
--   Questions.Category(item)   a screen wants the category of an item its link settled (a material, a writ:
--                              nothing was asked, so it has none), or the trader's filing of one answered before
--                              filings were asked: the item is queued and asked like the rest.
--                              True where it was queued; false where its id has a whole answer, failed this session
--                              or waits already, where the item waits for its first answer anyway, or where
--                              CATEGORIES_A_SESSION were queued. Once the answer is kept the item is touched,
--                              so what was derived from it is made anew; so is, once a session, each other item of
--                              the id a screen wanted it for (writs, and a gear's forms, are items of their own)
--   Questions.Wanting(on [, who])   whether `who` wants categories now (nil: the screen on show, which wants them
--                              while a category filter is set on the Market on show; "marks": the saved searches'
--                              marks, while one of them is held to a category, features/market/Finds). While none
--                              wants them, a queued category is let go unasked as its turn comes, and counts for
--                              nothing
--   Questions.CategoriesLeft() how many more this session may queue
--   Questions.Icon(item, kind) -> path   the texture of the icon of an item's kind, for a row in sight:
--                              ItemInfo.Icon's, asked of the game once an id a UI load and at most
--                              ItemInfo.ICONS_MOST ids, so past that an id not yet asked has none. The link's text
--                              is made only for an id not yet asked. nil for a kind the item does not have (nil)
--
-- When: never before "settled" (the first seconds after arrival belong to every add-on), as a BACKGROUND job a
-- few ids a step, and never when Room refuses the room a question takes. An id with an answer already kept (on
-- this megaserver or another) is settled at once with nothing asked, but a gear's level where its level code is new.
-- What: only an id no answer is kept for. A failed or empty answer (the game holds no item of the id, a question
-- that throws) is kept as nothing: the id is passed over for the rest of the session and asked again in the next.
-- At his first need of the add-on once settled (Loop.Needed) the items still waiting from earlier sessions are
-- found by one walk of the items, in steps, then the answers to ask again by one walk of the answers, a bucket a
-- step (facts/Answers.Again: a retired category, base/Categories: recipes and furnishing plans as one, before they
-- were told apart; or no filing, FILINGS_A_SESSION of those at most, and only with the game's model of the Browse
-- tab there): each such id's item is asked again like the rest, and the game's new answer takes the old one's place.
-- The walk finds an id's one item (Items.OfId), so a gear, whose id is many items, is filed where a screen wants
-- it (Questions.Category). A UI load in which he only plays walks nothing.
-- Folds that answers queue are done by a BACKGROUND job (Items.FoldStep), which waits while a whole read is open.
--
-- The log: one "mem:" line for every
-- SAY_EVERY ids asked, written as an asking job ends: how many since the line
-- before, how many this session, and the pool before and after them. For icons, once, the line that the most this UI load may ask is reached.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Work = GM.Work
local Room = GM.Room
local Loop = GM.Loop
local ItemInfo = GM.ItemInfo
local TradeSearch = GM.TradeSearch
local Saved = GM.Saved
local Items = GM.Items
local Answers = GM.Answers
local Categories = GM.Categories

local Questions = {}

Questions.MOST_A_SESSION = 2500
Questions.FILINGS_A_SESSION = 1500
Questions.CATEGORIES_A_SESSION = 300
Questions.A_STEP = 4
local ROOM_MB = 1              -- what a step of questions may take of the pool, at most
local SWEEP_A_PIECE = 64       -- items a piece of the walk looks at: about 1.6 ms on the console (LOG 53004: 25,271
                               -- items in 620 ms)
local BUCKETS_A_PIECE = 16     -- buckets of answers a piece of the walk looks at: a sixteenth of the answers kept,
                               -- each record one digit read

local SORT = { plain = Items.PLAIN, gear = Items.GEAR, apart = Items.APART }
local CODE = {}
for code, name in ipairs(Answers.CATEGORIES) do
  CODE[name] = code
end

local waitItem, waitId, head, tail = {}, {}, 1, 0     -- the items waiting, by position
local failed = {}              -- ids the game gave no answer for this session
local wanted = {}              -- ids queued for their category though their items are settled
local again = {}               -- ids queued to be asked again: their answer's category is retired, or it has no filing
local filings = 0              -- how many of those queued this session
local retired = {}             -- the walk's scratch: the ids of one bucket
local telling = {}             -- items queued to be told of the answer their id has, or gets before their turn
local categories, wanting = 0, false   -- how many of those this session; whether any wants them now
local wanters = {}                     -- by who: true while it wants them (Questions.Wanting)
local asked, settled = 0, false
local asking, folding, sweeping = nil, nil, nil       -- the jobs under way
local jobAsked, poolBefore = 0, nil     -- the ids asked since the log's last line of them, and the pool before them
local SAY_EVERY = 250

function Questions.Asked()
  return asked
end

local function Push(item, itemId)
  tail = tail + 1
  waitItem[tail], waitId[tail] = item, itemId
end

-- The level of the gear's form is asked of the game, once a level code (Answers.PutRank): of a form met after its id was answered
-- too, or its rows would name no level.
local function RankOf(item, first)
  Items.Kinds(item)
  local _, subtype, level = Items.Kind(first)
  local code = subtype * 51 + level
  local rank = not Answers.Rank(code) and ItemInfo.Rank(Items.Link(item, first))
  if rank then
    Answers.PutRank(code, rank)
  end
end

-- The game's answer, kept, settles the item: it is that sort, or folds into the item already of its id or name.
-- One settled as itself is touched: what was derived from it before the answer is made anew.
local function Settle(item, itemId)
  local sort = Answers.Of(itemId)
  if sort == Items.GEAR and Items.Kinds(item) > 0 then
    RankOf(item, 1)
  end
  if Items.Settle(item, sort) == item then
    Saved.Touch(item)
  end
end

local function FoldStep(_, deadlineMs)
  return Items.FoldStep(deadlineMs)
end

local function FoldsDone()
  folding = nil
end

local function Folds()
  if not folding and Items.Folding() then
    folding = Work.Add({ name = "folds", rank = Work.BACKGROUND, step = FoldStep, done = FoldsDone })
  end
end

-- The item's first kind of the id: 1 but for an item joined with another, which has kinds of other ids.
local function KindOf(item, itemId)
  for kind = 1, Items.Kinds(item) do
    if Items.Kind(kind) == itemId then
      return kind
    end
  end
  return 1
end

-- Asks the game about one id by its item's link, keeps a whole answer, and settles the item with it. (Joined with another
-- since it was queued, it has no link of its own: it is asked about as that one.)
local function Ask(item, itemId)
  item = Items.Into(item)
  local first = KindOf(item, itemId)
  local link = Items.Link(item, first)
  local sort, category, own, companion, piece = ItemInfo.Ask(link)
  asked, jobAsked = asked + 1, jobAsked + 1
  if not (sort and Answers.Put(itemId, SORT[sort], CODE[category], own, companion, piece, TradeSearch.Filed(link))) then
    failed[itemId] = true
    return
  end
  if sort == "gear" then
    RankOf(item, first)
  end
  Settle(item, itemId)
end

-- One item off the queue: settled from a kept answer, passed over, or asked about. Returns whether a question
-- was asked.
local function Next()
  local item, itemId = waitItem[head], waitId[head]
  head = head + 1
  if telling[item] == false then
    telling[item] = true        -- (once a session)
    if Answers.Has(itemId) then
      Saved.Touch(item)
    end
    return false
  end
  if again[itemId] then
    again[itemId] = nil
    if failed[itemId] then
      return false
    end
    Ask(item, itemId)
    return true
  end
  if wanted[itemId] and not wanting then
    wanted[itemId], categories = nil, categories - 1
    return false
  end
  if (Items.Sort(item) ~= Items.UNKNOWN and not wanted[itemId]) or failed[itemId] then
    return false
  end
  if Answers.Has(itemId) and not (wanted[itemId] and select(6, Answers.Of(itemId)) == 0) then
    Settle(item, itemId)
    return false
  end
  Ask(item, itemId)
  return true
end

-- Whether asking must stop for this session's most or for want of room (the job then ends; the queue stays).
local function Barred()
  if asked >= Questions.MOST_A_SESSION then
    Log.Once("answers: the most asked", "capture C10", "answers: %s ids asked this session, the most; %s items wait for the next",
      asked, tail - head + 1)
    return true
  end
  return not Room.For(ROOM_MB)
end

local function AskStep(_, deadlineMs)
  local questions, barred = 0, false
  while head <= tail and questions < Questions.A_STEP and Clock.Ms() < deadlineMs do
    barred = Barred()
    if barred then
      break
    end
    if Next() then
      questions = questions + 1
    end
  end
  Saved.Flush()
  Folds()
  return head > tail or barred
end

local function AskDone()
  asking = nil
  if jobAsked >= SAY_EVERY then
    Log.Add("mem M02", "answers: %s ids asked of the game (%s this session, at most %s); the pool %.2f -> %.2f MB",
      jobAsked, asked, Questions.MOST_A_SESSION, poolBefore or 0, Room.Pool() or 0)
    jobAsked = 0
  end
  if head > tail then
    head, tail = 1, 0
  end
end

local function Start()
  if settled and not asking and head <= tail then
    if jobAsked == 0 then
      poolBefore = Room.Pool()
    end
    asking = Work.Add({ name = "answers", rank = Work.BACKGROUND, step = AskStep, done = AskDone })
  end
end

function Questions.Wanting(on, who)
  wanters[who or "screen"] = on == true or nil
  wanting = next(wanters) ~= nil
end

function Questions.CategoriesLeft()
  return Questions.CATEGORIES_A_SESSION - categories
end

function Questions.Category(item)
  if categories >= Questions.CATEGORIES_A_SESSION or Items.Sort(item) == Items.UNKNOWN or Items.Kinds(item) < 1 then
    return false
  end
  local itemId = Items.Kind(1)
  if failed[itemId] then
    return false
  elseif wanted[itemId] or again[itemId] or (Answers.Has(itemId) and select(6, Answers.Of(itemId)) ~= 0) then
    -- (another item of the id is asked about, or was: writs of one id are items of their own, and one answer is all of
    -- theirs. This one was priced without it, so it is told)
    if telling[item] == nil then
      telling[item] = false
      Push(item, itemId)
      Start()
    end
    return false
  end
  wanted[itemId], categories = true, categories + 1
  Push(item, itemId)
  Start()
  return true
end

function Questions.Icon(item, kind)
  local path = nil
  if kind and kind >= 1 and kind <= Items.Kinds(item) then
    local id = Items.Key(item, kind)
    local known
    path, known = ItemInfo.Icon(id)
    if not known then
      path, known = ItemInfo.Icon(id, Items.Link(item, kind))
      if not known and ItemInfo.IconsAsked() >= ItemInfo.ICONS_MOST then
        Log.Once("icons: the most asked", "ui U02", "icons: %s icon ids asked this UI load, the most: a row of an item not "
          .. "asked yet shows no icon until the UI is loaded again", ItemInfo.IconsAsked())
      end
    end
  end
  return path
end

-- BUCKETS_A_PIECE buckets of the answers: each id whose answer is to be asked again, and whose item is that id's
-- one item, is queued; one with no filing only while the session's FILINGS_A_SESSION allow (the walk ends there),
-- and only where the game's model of the Browse tab is there to file it.
local function AgainPiece(job)
  for bucket = job.bucket, math.min(job.bucket + BUCKETS_A_PIECE - 1, Answers.BUCKETS) do
    for i = 1, Answers.Again(bucket, retired) do
      local itemId = retired[i]
      local item = Items.OfId(itemId)
      local unfiled = not Categories.Again(Answers.Category(itemId), Answers.Own(itemId))
      if item and not again[itemId] and not (unfiled and (filings >= Questions.FILINGS_A_SESSION
          or not TradeSearch.Present())) then
        again[itemId] = true
        filings = filings + (unfiled and 1 or 0)
        Push(item, itemId)
      end
    end
  end
  job.bucket = job.bucket + BUCKETS_A_PIECE
  return job.bucket > Answers.BUCKETS or filings >= Questions.FILINGS_A_SESSION
end

-- The walk at his first need of the add-on once settled (Loop.Needed): every item still waiting for an answer, from
-- earlier sessions, is queued, a piece at a time; then the answers to ask again, a bucket a piece.
local function SweepPiece(job)
  if job.bucket then
    return AgainPiece(job)
  end
  local count = Items.Count()
  local last = job.at + SWEEP_A_PIECE - 1
  if last > count then
    last = count
  end
  for item = job.at, last do
    if Items.Sort(item) == Items.UNKNOWN then
      Items.Kinds(item)
      Push(item, (Items.Kind(1)))
    end
  end
  job.at = last + 1
  if job.at > count then
    job.bucket = 1
  end
  return false
end

local function SweepDone()
  sweeping = nil
  Start()
end

Signal.On("item unknown", function(item, itemId)
  if Answers.Has(itemId) then
    Settle(item, itemId)
    Folds()
    return
  end
  Push(item, itemId)
  Start()
end)

Loop.Settled("answers", function()
  settled = true
  Start()
end)

Loop.Needed("answers waiting", function()
  sweeping = Work.Add({ name = "answers waiting", rank = Work.BACKGROUND, each = SweepPiece, done = SweepDone, at = 1 })
end)

GM.Questions = Questions
