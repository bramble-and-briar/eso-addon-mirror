-- HistoryLane: the game's own asking for a guild's sales history, run by the game's own code from the game's own
-- entries, with no screen open and no press of his. The adapter of the fill (capture/HistoryFill).
--
-- Why. An ask an add-on makes waits 240 s in the game's queue for add-ons; the game's own history screen asks every
-- 2 s. The game tells whose an ask is by where the call entered Lua, not by the functions on the stack: the game's
-- page refresh run as the handler an add-on set on a control of its own made a request flagged "made by an add-on"
-- (console.log:57551-57558), while the same refresh reached from the game's own handler of its history event was the
-- game's own every time, though a callback of the add-on's had run just before it in that same call
-- (console.log:58150, 58234, 58257, 59440-59441). James, 2026-12-10: "I want this automated as much as possible, I
-- want you to try carrying forward trusted events".
--
-- So the add-on calls nothing that asks. It lists the game's page refresh, ZO_GuildHistory_Shared.FilterScrollList
-- (guildhistory_shared.lua:179-291), in two tables of the game's that the game's own code calls from, each with a
-- table standing for the game's screen as its argument (the stand):
--   the update   GUILD_HISTORY_MANAGER's listeners of "CategoryUpdated" (zo_callbackobject.lua:23-61: a list of
--                function and argument; :119-131: each called as function(argument, ...)). The game's handler of
--                its history event calls them (guildhistory_manager.lua:150-161), as it calls its own screen's: so
--                each answer of an ask asks again, answer after answer
--   the kick     DIRECTIONAL_INPUT's objects (zo_directionalinput.lua:65-86), each of which the game's own frame
--                calls as object:UpdateDirectionalInput() (:58, :152-176): the stand's UpdateDirectionalInput is
--                the page refresh, so the game's next frame asks once, with no answer to wait for. The stand is
--                taken out again within that call
-- The stand carries the fields the refresh reads (the guild, the category, the page, :246-286), a pool of rows of
-- the game's own class, and the game's own GetRequestForSelection and RefreshLoadingSpinner (:78-80,
-- :329-343), so the request is the game's own one for the guild (its REQUEST_LOOKUP, :58-76), which its screen
-- finds further along when he opens it. The one function of the add-on's on the stand, SetShowLoadingSpinner, is
-- the last thing the refresh reaches, after the ask (:290, :342).
--
-- On the console (0.1.53) the game counted every ask so made its own, by both entries, in a reloaded UI and
-- straight after a game start with no screen of the game's ever shown: "asked by the game's frame: the game counts
-- the ask its own", "asked by the game's history update: ... its own" (console.log:59693, 59696, 59861, 59864);
-- a guild's month in 108 s, 48 answers 2,249 ms apart, and the next guild after it (59893-59899). The request's
-- flags are the witness, read within the game's own call (HistoryLane.RAN's whose). CallSecureProtected is no way
-- to it: of a function that is not protected it returns false and calls nothing (59690).
--
--   HistoryLane.RAN         "history lane ran" (byKick, whose): the game ran the stand's refresh: byKick, from its
--                           frame, else from its history update. whose: GuildHistory.OWN where an ask of the
--                           game's own went out by it, GuildHistory.ADDON where an add-on's did or a request made
--                           as an add-on's appeared, nil where no ask went out (one was out already, or all held)
--   HistoryLane.Missing() -> nil, or in words what the game lacks for it
--   HistoryLane.Hold()      the stand's refresh is listed with the game's history update, behind a listener of the
--                           add-on's own that aims the stand anew just ahead of it (a priority, zo_callbackobject
--                           .lua:54-60: what the game holds is already the new count as it runs)
--   HistoryLane.Release()   both are taken off again, and a kick not yet run is taken back
--   HistoryLane.Aim(guildId)   writes the stand's fields: the guild, its sales, and the page that makes the refresh
--                           ask for what the game lacks next:
--                             a hole below the sales it holds up to date (their oldest is newer than the oldest
--                             sale held)    the last page of what is held: the refresh asks for the gap from the
--                             present down to the oldest sale held (:276-280), and the game sends what it lacks
--                             in it. The game's event objects of that guild's sales are let go first, as the
--                             game's own full reset does (ZO_GuildHistoryEventCategoryData:Dirty(true),
--                             guildhistory_data.lua:365-375: each is kept by its index, and as sales arrive the
--                             game marks them to be read anew by walking them from index 1, which reaches none of
--                             a page jumped to)
--                             no hole    a page with no rows: the refresh asks for the next older sales, as the
--                             game's "Show More" does (:281-286; :271-275 where it holds nothing up to date).
--                             On the console two guilds the game held nothing of came back whole so: 17,500
--                             sales in 77 s, 11,000 in 52 s, 500 an answer (console.log:60780, 60814); and a guild
--                             with no sales to send answered once with nothing and held up no other (60699)
--   HistoryLane.Kick()      the game's next frame runs the stand's refresh once
--   HistoryLane.Unkick() -> true where a kick was still out (no frame ran it, or the game's refresh threw within
--                           it), and takes the stand out of the game's list by hand: the game's own Deactivate
--                           would wait behind an update that never ended (:88-92)
--   HistoryLane.Out() -> in words, each request with an ask out and its flags ("id 9: answer pending; id 3: queued
--                           (add-on), made by an add-on"), nil with none: the add-on never holds the id of the
--                           game's request, so the ids are read, from 1 to IDS past the highest met (Census)
--   HistoryLane.Asks() -> own, addOn   how many of the requests have an ask out that is the game's own, and how
--                           many one that is an add-on's (Whose, below)
--   GuildHistory.OWN, GuildHistory.ADDON   RAN's whose: set on game/History's table by this file alone
--                           (capture/HistoryFill reads GuildHistory.ADDON); game/History says nothing of whose an
--                           ask is
--   HistoryLane.Tell(text)  one alert on his screen, as the game alerts
-- The requests' flags (an ask out, made by an add-on, in words) are read here alone: the rest of the add-on asks the
-- game for no history and reads no request.
--
-- A window of a guild's sales, by its two times (capture/HistoryReach: the days below the oldest sale the game
-- holds, which the page refresh never asks for where the game's own request reads complete). Any function of the
-- game's with any arguments is run by the game's own frame the same way as the kick: ZO_MostRecentEventHandler
-- .OnUpdate (zo_mostrecenteventhandler.lua:38-43) calls self.handlerFunction(unpack(event)) for each of self.events
-- and empties the list, so as the UpdateDirectionalInput of a table of the add-on's it calls the function handed to
-- it once. On the console four requests made so were the game's own, each answered within seconds
-- (console.log:60635, 60647). The write-up: eso-addon-dev/docs/console/running-game-code-as-the-game.md.
--   HistoryLane.CanCall()   the game has what Make and Ask need
--   HistoryLane.Make(guildId, newest, oldest) -> request   the game's next frame makes a request for the guild's
--                           sales between the two times, by the game's own ZO_GuildHistoryRequest.Initialize
--                           (guildhistory_data.lua:7-13) on a table of the add-on's, the request: its requestId
--                           is the game's id once Called
--   HistoryLane.Ask(request)   the game's next frame asks it, queued (:47-50): the next older sales of its window
--   HistoryLane.Called()    the game's frame has run the last Make or Ask
--   HistoryLane.Uncall()    the caller out of the game's list (by hand, as Unkick)
--   HistoryLane.State(request) -> id, out, complete, addOn, words   what the game holds of it: its id (nil where the
--                           game gave none), an ask out on it, its window read whole by the game's word, the
--                           request or its ask counted an add-on's, its flags in words
--   HistoryLane.Withdraw(request)   the request is let go (DestroyGuildHistoryRequest)
--   HistoryLane.Flags() -> in words, every request the census reaches that has a flag set ("id 3: complete; id 9:
--                           queued"), nil with none: what the game's own requests read where no ask goes out
local GM = GuildMarket
local Guard = GM.Guard
local Signal = GM.Signal
local Log = GM.Log
local GuildHistory = GM.GuildHistory

local HistoryLane = {}

HistoryLane.RAN = "history lane ran"
Signal.Declare(HistoryLane.RAN)
GuildHistory.OWN, GuildHistory.ADDON = "own", "add-on"

-- How far past the highest request id met (highest, above) the census looks: the game gives no list of its
-- requests and numbers them on across UI loads in one run of the game (its own screen's are made anew at each load,
-- one a guild, and never destroyed; ids up to 19 in his log, console.log:60662), so the walk has no fixed end: it
-- goes IDS past every request it has met, and each it finds moves the end on. Before it has met any (a UI load late
-- in a run, its first ids all let go) each walk goes IDS further (reach), to MOST at the most, where one line says so.
local IDS, MOST = 64, 4096
local reach = IDS
local farTold = false
local PAGE = 100       -- the sales on a page of the game's screen (guildhistory_shared.lua:2)
local FIRST = 1        -- the priority of a listener sorted ahead of every one registered without
local UPDATE = "CategoryUpdated"
local USED = { "FilterScrollList", "GetRequestForSelection", "RefreshLoadingSpinner" }

local stand = nil                 -- the table standing for the game's screen, made at the first use
local aimed = nil                 -- the guild the stand is aimed at
local mark = { own = 0, addOn = 0, made = 0 }     -- the requests as they stood just before the game's call
local kicked = false              -- a kick is out
local viaUpdate = false           -- the game's history update is calling its listeners now
local caller = nil                -- the table whose UpdateDirectionalInput is the game's own caller (Call, below)
local calling = false             -- the caller is in the game's list

local function Shared()
  local shared = rawget(_G, "ZO_GuildHistory_Shared")
  return type(shared) == "table" and shared or nil
end

function HistoryLane.Missing()
  local shared, manager, input = Shared(), rawget(_G, "GUILD_HISTORY_MANAGER"), rawget(_G, "DIRECTIONAL_INPUT")
  if not shared then
    return "the game has no ZO_GuildHistory_Shared"
  end
  for i = 1, #USED do
    if type(shared[USED[i]]) ~= "function" then
      return "the game's ZO_GuildHistory_Shared has no " .. USED[i]
    end
  end
  if type(manager) ~= "table" or type(manager.RegisterCallback) ~= "function" or type(manager.guilds) ~= "table" then
    return "the game has no GUILD_HISTORY_MANAGER as its source has it"
  elseif type(input) ~= "table" or type(input.inputObjects) ~= "table" or type(input.inputControls) ~= "table"
      or type(input.queuedActivationOperations) ~= "table" then
    return "the game has no DIRECTIONAL_INPUT as its source has it"
  elseif type(rawget(_G, "ZO_ObjectPool")) ~= "table" or type(rawget(_G, "ZO_EntryData")) ~= "table" then
    return "the game has no ZO_ObjectPool or no ZO_EntryData"
  elseif rawget(_G, "GuiRoot") == nil then
    return "the game has no GuiRoot"
  end
  return nil
end

-- Whether a mask of the game's flags holds one flag.
local function Has(flags, flag)
  return type(flags) == "number" and type(flag) == "number" and flag > 0 and math.floor(flags / flag) % 2 == 1
end

-- What the game holds of a request, by its flags (the documentation's names; the game's own screen reads them so,
-- guildhistory_shared.lua:316, 336): an ask out on it (queued or sent), made by an add-on, the flags in words. Each
-- id met with an ask out or as an add-on's moves the census's end on (highest).
local highest = 0

local function Met(request)
  if request > highest then
    highest = request
  end
end

local function Waiting(request)
  local flags = GetGuildHistoryRequestFlags(request)
  local out = Has(flags, GUILD_HISTORY_REQUEST_FLAG_RESPONSE_PENDING)
    or Has(flags, GUILD_HISTORY_REQUEST_FLAG_RESPONSE_PENDING_FROM_ADDON)
    or Has(flags, GUILD_HISTORY_REQUEST_FLAG_QUEUED) or Has(flags, GUILD_HISTORY_REQUEST_FLAG_QUEUED_FROM_ADDON)
  if out then
    Met(request)
  end
  return out
end

local function Mine(request)
  local mine = Has(GetGuildHistoryRequestFlags(request), GUILD_HISTORY_REQUEST_FLAG_CREATED_FROM_ADDON)
  if mine then
    Met(request)
  end
  return mine
end

local FLAGS = {
  { "GUILD_HISTORY_REQUEST_FLAG_QUEUED", "queued" }, { "GUILD_HISTORY_REQUEST_FLAG_QUEUED_FROM_ADDON", "queued (add-on)" },
  { "GUILD_HISTORY_REQUEST_FLAG_RESPONSE_PENDING", "answer pending" },
  { "GUILD_HISTORY_REQUEST_FLAG_RESPONSE_PENDING_FROM_ADDON", "answer pending (add-on)" },
  { "GUILD_HISTORY_REQUEST_FLAG_COMPLETE", "complete" },
  { "GUILD_HISTORY_REQUEST_FLAG_CREATED_FROM_ADDON", "made by an add-on" },
  { "GUILD_HISTORY_REQUEST_FLAG_CHUNKS_DIRTY", "chunks dirty" },
}

local NO_FLAG = "none of them"

local function Said(request)
  local flags = GetGuildHistoryRequestFlags(request)
  local said = nil
  for i = 1, #FLAGS do
    if Has(flags, rawget(_G, FLAGS[i][1])) then
      said = (said and said .. ", " or "") .. FLAGS[i][2]
    end
  end
  return said or NO_FLAG
end

-- Whose the ask out on a request is, by its flags: GuildHistory.ADDON where the game holds it as an add-on's (the
-- request made by one, or its ask queued or sent as one's); OWN, the game's own; nil, no ask out.
local function Whose(request)
  local flags = GetGuildHistoryRequestFlags(request)
  if not Waiting(request) then
    return nil
  elseif Has(flags, GUILD_HISTORY_REQUEST_FLAG_CREATED_FROM_ADDON) or Has(flags, GUILD_HISTORY_REQUEST_FLAG_QUEUED_FROM_ADDON)
      or Has(flags, GUILD_HISTORY_REQUEST_FLAG_RESPONSE_PENDING_FROM_ADDON) then
    return GuildHistory.ADDON
  end
  return GuildHistory.OWN
end

-- The ids the census walks: from 1 to IDS past the highest request id met, or to reach where none is met yet.
local function Last()
  local last = highest + IDS
  return last > reach and last or reach
end

-- The requests the game has numbered (Last): the asks out that are the game's own, the asks out that are an
-- add-on's, and the requests made as an add-on's. Each found moves the walk's end on (highest).
local function Census()
  local own, addOn, made = 0, 0, 0
  local id = 1
  while id <= Last() do
    local whose = Whose(id)
    if whose == GuildHistory.OWN then
      own = own + 1
    elseif whose then
      addOn = addOn + 1
    end
    if Mine(id) then
      made = made + 1
    end
    id = id + 1
  end
  if highest == 0 and reach < MOST then
    reach = reach + IDS
  elseif highest == 0 and not farTold then
    farTold = true
    Log.Add("capture C04", "history lane: no request with an ask out found among ids 1 to %s", MOST)
  end
  return own, addOn, made
end

local function Mark()
  mark.own, mark.addOn, mark.made = Census()
end

function HistoryLane.Asks()
  local own, addOn = Census()
  return own, addOn
end

function HistoryLane.Out()
  local words = nil
  for id = 1, Last() do
    if Waiting(id) then
      words = (words and words .. "; " or "") .. "id " .. id .. ": " .. Said(id)
    end
  end
  return words
end

-- An object out of the game's list of objects for directional input, and out of what it has queued for that list.
local function Pull(object)
  local input = DIRECTIONAL_INPUT
  local objects, controls, queued = input.inputObjects, input.inputControls, input.queuedActivationOperations
  for i = #objects, 1, -1 do
    if objects[i] == object then
      table.remove(objects, i)
      table.remove(controls, i)
    end
  end
  for i = #queued, 1, -1 do
    if queued[i].object == object then
      table.remove(queued, i)
    end
  end
end

-- The last thing the game's refresh reaches, after its ask: the kick is over, and what went out is read.
local Heard = Guard.Wrap("the history lane's refresh", function()
  local byKick = not viaUpdate
  viaUpdate = false
  if byKick then
    kicked = false
    Pull(stand)
  end
  local own, addOn, made = Census()
  local whose = (addOn > mark.addOn or made > mark.made) and GuildHistory.ADDON
    or own > mark.own and GuildHistory.OWN or nil
  Signal.Emit(HistoryLane.RAN, byKick, whose)
end)

local function Stand()
  if not stand then
    local shared = Shared()
    stand = {
      selectedSubcategoryIndex = 1, autoRequestEnabled = true, totalNumEvents = 0, currentPage = 1,
      cachedEventIndicesByPage = {}, list = { data = {} },
      entryDataPool = ZO_ObjectPool:New(ZO_EntryData, ZO_ObjectPool_DefaultResetObject),
      GetRequestForSelection = shared.GetRequestForSelection,
      RefreshLoadingSpinner = shared.RefreshLoadingSpinner,
      UpdateDirectionalInput = shared.FilterScrollList,
      SetShowLoadingSpinner = Heard,
    }
  end
  return stand
end

function HistoryLane.Aim(guildId)
  local s = Stand()
  local trader = GUILD_HISTORY_EVENT_CATEGORY_TRADER
  aimed = guildId
  s.guildId, s.selectedEventCategory = guildId, trader
  for page in pairs(s.cachedEventIndicesByPage) do
    s.cachedEventIndicesByPage[page] = nil
  end
  local count = GuildHistory.Count(guildId)
  local _, gapless = GuildHistory.Gapless(guildId)
  if not (gapless and count > 0 and gapless > GuildHistory.Id(guildId, count)) then
    s.totalNumEvents, s.currentPage = 0, 1
    return
  end
  s.totalNumEvents, s.currentPage = count, math.ceil(count / PAGE)
  local data = GUILD_HISTORY_MANAGER.guilds[guildId]
  if data then
    data:GetEventCategoryData(trader):Dirty(true)
  end
end

-- Ahead of the game's own listeners of its history update, and of the stand's refresh among them.
local Ahead = Guard.Wrap("the history manager's update", function()
  viaUpdate = true
  if aimed then
    HistoryLane.Aim(aimed)
  end
  Mark()
end)

function HistoryLane.Hold()
  local s = Stand()
  GUILD_HISTORY_MANAGER:RegisterCallback(UPDATE, Ahead, nil, FIRST)
  GUILD_HISTORY_MANAGER:RegisterCallback(UPDATE, Shared().FilterScrollList, s)
end

function HistoryLane.Unkick()
  if not kicked then
    return false
  end
  kicked = false
  Pull(stand)
  return true
end

function HistoryLane.Release()
  HistoryLane.Unkick()
  aimed, viaUpdate = nil, false
  if stand then
    GUILD_HISTORY_MANAGER:UnregisterCallback(UPDATE, Ahead)
    GUILD_HISTORY_MANAGER:UnregisterCallback(UPDATE, Shared().FilterScrollList, stand)
  end
end

function HistoryLane.Kick()
  if kicked then
    return
  end
  kicked, viaUpdate = true, false
  Mark()
  DIRECTIONAL_INPUT:Activate(Stand(), GuiRoot)
end

function HistoryLane.CanCall()
  local handler, request = rawget(_G, "ZO_MostRecentEventHandler"), rawget(_G, "ZO_GuildHistoryRequest")
  return HistoryLane.Missing() == nil and type(handler) == "table" and type(handler.OnUpdate) == "function"
    and type(request) == "table" and type(request.Initialize) == "function"
    and type(request.RequestMoreEvents) == "function"
end

-- The game's next frame calls fn(unpack(args)) once (the file's top comment), and the caller's list is empty after.
local function Call(fn, args)
  caller = caller or { UpdateDirectionalInput = ZO_MostRecentEventHandler.OnUpdate }
  caller.handlerFunction, caller.events = fn, { args }
  if not calling then
    calling = true
    DIRECTIONAL_INPUT:Activate(caller, GuiRoot)
  end
end

function HistoryLane.Called()
  return caller ~= nil and #caller.events == 0
end

function HistoryLane.Uncall()
  if calling then
    calling = false
    caller.events = {}
    Pull(caller)
  end
end

function HistoryLane.Make(guildId, newest, oldest)
  local request = {}
  Call(ZO_GuildHistoryRequest.Initialize, { request, guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER, newest, oldest })
  return request
end

function HistoryLane.Ask(request)
  Call(ZO_GuildHistoryRequest.RequestMoreEvents, { request, true })
end

function HistoryLane.State(request)
  local id = request.requestId
  if type(id) ~= "number" or id == 0 then
    return nil
  end
  local flags = GetGuildHistoryRequestFlags(id)
  local addOn = Has(flags, GUILD_HISTORY_REQUEST_FLAG_CREATED_FROM_ADDON)
    or Has(flags, GUILD_HISTORY_REQUEST_FLAG_QUEUED_FROM_ADDON)
    or Has(flags, GUILD_HISTORY_REQUEST_FLAG_RESPONSE_PENDING_FROM_ADDON)
  return id, Waiting(id), IsGuildHistoryRequestComplete(id) == true, addOn, Said(id)
end

function HistoryLane.Withdraw(request)
  local id = request.requestId
  if type(id) == "number" and id ~= 0 then
    DestroyGuildHistoryRequest(id)
    request.requestId = 0
  end
end

function HistoryLane.Flags()
  local words = nil
  for id = 1, Last() do
    local said = Said(id)
    if said ~= NO_FLAG then
      words = (words and words .. "; " or "") .. "id " .. id .. ": " .. said
    end
  end
  return words
end

function HistoryLane.Tell(text)
  local alert = rawget(_G, "ZO_Alert")
  if type(alert) == "function" then
    alert(UI_ALERT_CATEGORY_ALERT, nil, text)
  end
end

GM.HistoryLane = HistoryLane
