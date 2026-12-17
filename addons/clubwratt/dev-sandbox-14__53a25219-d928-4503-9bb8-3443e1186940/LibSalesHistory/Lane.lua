-- Lane: the game's own asking for a guild's sales history, run by the game's own code from the game's own entries,
-- with no screen open and no press. Fill aims it; nothing else in the library asks the game for history.
--
-- Why. An ask an add-on makes waits in the game's queue for add-ons (240 s an ask on the console); the game's own
-- history screen asks every 2 s. The game tells whose an ask is by where the call entered Lua, not by the functions
-- on the stack. So the library calls nothing that asks. It lists the game's page refresh,
-- ZO_GuildHistory_Shared.FilterScrollList (guildhistory_shared.lua:179-291), in two tables of the game's that the
-- game's own code calls from, each with a table standing for the game's screen as its argument (the stand):
--   the update   GUILD_HISTORY_MANAGER's listeners of "CategoryUpdated" (zo_callbackobject.lua:23-61). The game's
--                handler of its history event calls them (guildhistory_manager.lua:150-161), as it calls its own
--                screen's: so each answer of an ask asks again, answer after answer
--   the kick     DIRECTIONAL_INPUT's objects (zo_directionalinput.lua:65-86), each of which the game's own frame
--                calls as object:UpdateDirectionalInput() (:152-176): the stand's UpdateDirectionalInput is the page
--                refresh, so the game's next frame asks once, with no answer to wait for. The stand is taken out
--                again within that call
-- The stand carries the fields the refresh reads (the guild, the category, the page, :246-286), a pool of rows of
-- the game's own class, and the game's own GetRequestForSelection and RefreshLoadingSpinner (:78-80, :329-343), so
-- the request is the game's own one for the guild (its REQUEST_LOOKUP, :58-76), which its screen finds further
-- along when the player opens it. The one function of the library's on the stand, SetShowLoadingSpinner, is the
-- last thing the refresh reaches, after the ask (:290, :342).
-- Proven on PlayStation, 2026-12-10 to 2026-12-16, API 101051/101052, inside the add-on this was lifted from: every
-- ask so made was the game's own, answers 2.2 s apart, 500 sales an answer. The write-up of the technique:
-- eso-addon-dev/docs/console/running-game-code-as-the-game.md.
--
--   Lane.OWN, Lane.ADDON    whose an ask is
--   Lane.OnRan(fn)          fn(byKick, whose, mine, read, complete) as the game ran the stand's refresh: byKick, from its frame,
--                           else from its history update. whose, by every request the game has numbered: Lane.OWN
--                           where an ask of the game's own went out by it, Lane.ADDON where an add-on's did or a
--                           request made as an add-on's appeared, nil where no ask went out (one was out already,
--                           or all is held). mine, by the stand's own request alone: Lane.OWN or Lane.ADDON as the
--                           game holds the ask out on it, nil with none out; read, false where reading it threw;
--                           complete, the game's word that its own request for the guild has nothing more to ask.
--                           fn runs inside the game's own call: it notes what it is told and does nothing else
--                           there
--   Lane.Missing() -> nil, or in words what the game lacks for it
--   Lane.Hold()             the stand's refresh is listed with the game's history update, behind a listener of the
--                           library's own that aims the stand anew just ahead of it (a priority,
--                           zo_callbackobject.lua:54-60: what the game holds is already the new count as it runs)
--   Lane.Release()          both are taken off again, and a kick not yet run is taken back
--   Lane.Arm(on)            off: the stand's refresh asks nothing more, whoever runs it, until armed again (Hold and
--                           Aim arm it). For the moment between a fill's end being decided inside the game's call
--                           and the lane being let go
--   Lane.Aim(guildId)       writes the stand's fields: the guild, its sales, and the page that makes the refresh ask
--                           for what the game lacks next:
--                             a hole below the sales it holds up to date (their oldest is newer than the oldest
--                             sale held)    the last page of what is held: the refresh asks for the gap from the
--                             present down to the oldest sale held (:276-280), and the game sends what it lacks in
--                             it. The game's event objects of that guild's sales are let go first, as the game's
--                             own full reset does (ZO_GuildHistoryEventCategoryData:Dirty(true),
--                             guildhistory_data.lua:365-375: each is kept by its index, and as sales arrive the
--                             game marks them to be read anew by walking them from index 1, which reaches none of a
--                             page jumped to)
--                             no hole    a page with no rows: the refresh asks for the next older sales, as the
--                             game's "Show More" does (:281-286; :271-275 where it holds nothing up to date)
--   Lane.Kick()             the game's next frame runs the stand's refresh once
--   Lane.Unkick() -> true where a kick was still out (no frame ran it, or the game's refresh threw within it), and
--                           takes the stand out of the game's list by hand: the game's own Deactivate would wait
--                           behind an update that never ended (:88-92)
--   Lane.Out() -> in words, each request with an ask out and its flags ("id 9: answer pending; id 3: queued
--                           (add-on), made by an add-on"), nil with none: the ids are read from 1 to IDS past the
--                           highest met (Census)
--   Lane.Asks() -> own, addOn   how many of the requests have an ask out that is the game's own, and how many one
--                           that is an add-on's
--
-- A window of a guild's sales, by its two times (Reach: the days below the oldest sale the game holds, which the
-- page refresh never asks for where the game's own request reads complete). Any function of the game's with any
-- arguments is run by the game's own frame the same way as the kick: ZO_MostRecentEventHandler.OnUpdate
-- (zo_mostrecenteventhandler.lua:38-43) calls self.handlerFunction(unpack(event)) for each of self.events and
-- empties the list, so as the UpdateDirectionalInput of a table of the library's it calls the function handed to it
-- once.
--   Lane.CanCall()          the game has what Make and Ask need
--   Lane.Make(guildId, newest, oldest) -> request   the game's next frame makes a request for the guild's sales
--                           between the two times, by the game's own ZO_GuildHistoryRequest.Initialize
--                           (guildhistory_data.lua:7-13) on a table of the library's, the request: its requestId is
--                           the game's id once Called
--   Lane.Ask(request)       the game's next frame asks it, queued (:47-50): the next older sales of its window
--   Lane.Called()           the game's frame has run the last Make or Ask
--   Lane.Uncall()           the caller out of the game's list (by hand, as Unkick)
--   Lane.State(request) -> id, out, complete, addOn, words   what the game holds of it: its id (nil where the game
--                           gave none), an ask out on it, its window read whole by the game's word, the request or
--                           its ask counted an add-on's, its flags in words
--   Lane.Withdraw(request)  the request is let go (DestroyGuildHistoryRequest)
--   Lane.Flags() -> in words, every request the census reaches that has a flag set, nil with none
local L = LibSalesHistory
local I = L.internal
if I.loaded then
  return
end
local Game = I.Game
local Guard = I.Guard
local Log = I.Log

local Lane = {}

Lane.OWN, Lane.ADDON = "own", "add-on"

-- How far past the highest request id met the census looks: the game gives no list of its requests and numbers
-- them on across UI loads in one run of the game (its own screen's are made anew at each load, one a guild, and
-- never destroyed; ids up to 19 in the field), so the walk has no fixed end: it goes IDS past every request it has
-- met, and each it finds moves the end on. Before it has met any (a UI load late in a run, its first ids all let
-- go) each walk goes IDS further (reach), to MOST at the most, where one line says so.
local IDS, MOST = 64, 4096
local reach = IDS
local farTold = false
local PAGE = 100       -- the sales on a page of the game's screen (guildhistory_shared.lua:2)
local FIRST = 1        -- the priority of a listener sorted ahead of every one registered without
local UPDATE = "CategoryUpdated"
local USED = { "FilterScrollList", "GetRequestForSelection", "RefreshLoadingSpinner" }

local Has = Game.Has

local stand = nil                 -- the table standing for the game's screen, made at the first use
local aimed = nil                 -- the guild the stand is aimed at
local mark = { own = 0, addOn = 0, made = 0 }     -- the requests as they stood just before the game's call
local kicked = false              -- a kick is out
local viaUpdate = false           -- the game's history update is calling its listeners now
local caller = nil                -- the table whose UpdateDirectionalInput is the game's own caller (Call, below)
local calling = false             -- the caller is in the game's list
local onRan = nil

local function Shared()
  local shared = rawget(_G, "ZO_GuildHistory_Shared")
  return type(shared) == "table" and shared or nil
end

function Lane.OnRan(fn)
  onRan = fn
end

function Lane.Missing()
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

local function Made(request)
  local made = Has(GetGuildHistoryRequestFlags(request), GUILD_HISTORY_REQUEST_FLAG_CREATED_FROM_ADDON)
  if made then
    Met(request)
  end
  return made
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

-- Whose the ask out on a request is, by its flags: Lane.ADDON where the game holds it as an add-on's (the request
-- made by one, or its ask queued or sent as one's); Lane.OWN, the game's own; nil, no ask out.
local function Whose(request)
  local flags = GetGuildHistoryRequestFlags(request)
  if not Waiting(request) then
    return nil
  elseif Has(flags, GUILD_HISTORY_REQUEST_FLAG_CREATED_FROM_ADDON) or Has(flags, GUILD_HISTORY_REQUEST_FLAG_QUEUED_FROM_ADDON)
      or Has(flags, GUILD_HISTORY_REQUEST_FLAG_RESPONSE_PENDING_FROM_ADDON) then
    return Lane.ADDON
  end
  return Lane.OWN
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
    if whose == Lane.OWN then
      own = own + 1
    elseif whose then
      addOn = addOn + 1
    end
    if Made(id) then
      made = made + 1
    end
    id = id + 1
  end
  if highest == 0 and reach < MOST then
    reach = reach + IDS
  elseif highest == 0 and not farTold then
    farTold = true
    Log.Add("history lane: no request with an ask out found among ids 1 to %.0f", MOST)
  end
  return own, addOn, made
end

local function Mark()
  mark.own, mark.addOn, mark.made = Census()
end

function Lane.Asks()
  local own, addOn = Census()
  return own, addOn
end

function Lane.Out()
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

-- Whose the ask out on the stand's own request is (the game's one request for the guild the stand is aimed at):
-- read here, inside the game's own call, where the game's refresh has just fetched that request itself
-- (RefreshLoadingSpinner, guildhistory_shared.lua:333). Fetched nowhere else: its first fetch makes the request
-- (:69), and made from the library's own entry it would be an add-on's for the rest of the UI load.
local function Mine()
  local request = stand:GetRequestForSelection()
  local id = type(request) == "table" and request.requestId or nil
  if type(id) ~= "number" or id == 0 then
    return nil, false
  end
  return Whose(id), IsGuildHistoryRequestComplete(id) == true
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
  local whose = (addOn > mark.addOn or made > mark.made) and Lane.ADDON
    or own > mark.own and Lane.OWN or nil
  local read, mine, complete = pcall(Mine)       -- (apart: a throw in the newer witness leaves the proven one told)
  if onRan then
    onRan(byKick, whose, read and mine or nil, read, read and complete == true)
  end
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

function Lane.Aim(guildId)
  local s = Stand()
  local trader = GUILD_HISTORY_EVENT_CATEGORY_TRADER
  aimed = guildId
  s.guildId, s.selectedEventCategory = guildId, trader
  for page in pairs(s.cachedEventIndicesByPage) do
    s.cachedEventIndicesByPage[page] = nil
  end
  local count = Game.Count(guildId)
  local _, gapless = Game.Gapless(guildId)
  if not (gapless and count > 0 and gapless > Game.Id(guildId, count)) then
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
    Lane.Aim(aimed)
  end
  Mark()
end)

function Lane.Arm(on)
  if stand then
    stand.autoRequestEnabled = on == true       -- (the refresh asks only with it set, guildhistory_shared.lua:246)
  end
end

function Lane.Hold()
  local s = Stand()
  s.autoRequestEnabled = true
  GUILD_HISTORY_MANAGER:RegisterCallback(UPDATE, Ahead, nil, FIRST)
  GUILD_HISTORY_MANAGER:RegisterCallback(UPDATE, Shared().FilterScrollList, s)
end

function Lane.Unkick()
  if not kicked then
    return false
  end
  kicked = false
  Pull(stand)
  return true
end

function Lane.Release()
  Lane.Unkick()
  aimed, viaUpdate = nil, false
  if stand then
    GUILD_HISTORY_MANAGER:UnregisterCallback(UPDATE, Ahead)
    GUILD_HISTORY_MANAGER:UnregisterCallback(UPDATE, Shared().FilterScrollList, stand)
  end
end

function Lane.Kick()
  if kicked then
    return
  end
  kicked, viaUpdate = true, false
  Mark()
  DIRECTIONAL_INPUT:Activate(Stand(), GuiRoot)
end

function Lane.CanCall()
  local handler, request = rawget(_G, "ZO_MostRecentEventHandler"), rawget(_G, "ZO_GuildHistoryRequest")
  return Lane.Missing() == nil and type(handler) == "table" and type(handler.OnUpdate) == "function"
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

function Lane.Called()
  return caller ~= nil and #caller.events == 0
end

function Lane.Uncall()
  if calling then
    calling = false
    caller.events = {}
    Pull(caller)
  end
end

function Lane.Make(guildId, newest, oldest)
  local request = {}
  Call(ZO_GuildHistoryRequest.Initialize, { request, guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER, newest, oldest })
  return request
end

function Lane.Ask(request)
  Call(ZO_GuildHistoryRequest.RequestMoreEvents, { request, true })
end

function Lane.State(request)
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

function Lane.Withdraw(request)
  local id = request.requestId
  if type(id) == "number" and id ~= 0 then
    DestroyGuildHistoryRequest(id)
    request.requestId = 0
  end
end

function Lane.Flags()
  local words = nil
  for id = 1, Last() do
    local said = Said(id)
    if said ~= NO_FLAG then
      words = (words and words .. "; " or "") .. "id " .. id .. ": " .. said
    end
  end
  return words
end

I.Lane = Lane
