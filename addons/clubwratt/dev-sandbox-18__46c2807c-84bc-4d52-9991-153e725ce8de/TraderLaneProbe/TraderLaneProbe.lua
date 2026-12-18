-- Trader Lane Probe: one question, asked once. When two page requests of one guild trader search go out together,
-- one through the game's own entry and one by an add-on's own call, does the server answer both, refuse one (and
-- with which result code), or does the client hold one back?
--
-- What the game's source says (API 101051, ingame/tradinghouse/tradinghouse_shared.lua). The game's own search,
-- TRADING_HOUSE_SEARCH, sends a page only when CanPerformSearch (:552-558) holds: no answer awaited
-- (CanDoCommonOperation), no cooldown told (hasSearchCooldown, set by EVENT_TRADING_HOUSE_SEARCH_COOLDOWN_UPDATE,
-- :236-238) and no name match pending. Otherwise DoSearch (:490-541) holds the page in the game's own wait
-- (DoSearchWhenReady, :466-479) and sends it when free. So a second page through the game's entry while the first is
-- out is held by the client's Lua and never meets the engine. The engine's ExecuteTradingHouseSearch is a public
-- function (ESOUIDocumentation.txt: not protected, not private) and nothing in the Lua stands in front of it; what the
-- engine and the server do with it while a search is out is the question. Guild Market 1.0.60's page test saw the
-- engine tell the cooldown at each answer, with 0 ms left at each sending, so both requests here go out before any
-- cooldown runs.
--
-- The pair, therefore: the game's own next page FIRST, from the game's own entry, while the trader is free and the
-- cooldown has run out, so the client sends it at once; then the add-on's direct call of the engine, in the add-on's
-- own frame update, the moment the game's frame has run (the same frame where the engine runs the game's update first,
-- else the next: a server answer takes ~250 ms, so both are made before either is answered, and the log says which
-- frame). The direct call asks for the page in hand again: a page known to exist, and a page number apart from the
-- game's, so each answer is placed with its request by its page. The game's entry: a table of this add-on's whose
-- UpdateDirectionalInput is the game's ZO_MostRecentEventHandler.OnUpdate (zo_mostrecenteventhandler.lua:38-43:
-- handlerFunction(unpack(event)) for each event, then the list emptied), listed in DIRECTIONAL_INPUT, whose own frame
-- update (zo_directionalinput.lua:59, 152-176) calls it with no function of the add-on's on the stack: the game's
-- SearchNextPage (:440-446, what the results list's own next-page trigger calls) on the game's TRADING_HOUSE_SEARCH. No
-- field of a game object is written.
--
-- The run. Typed once (/tlprobe), it is armed for one trader visit: the trader open as typed, else the next one opened
-- (the console's text chat closes the trader, so it is typed away from one). At that trader, once a search of his has a
-- page in hand with a further page after it, it waits for the cooldown to run out and the trader to be free, then sends
-- the pair, writes one line per thing the engine tells for a bounded window (WINDOW_MS from the game's send), a verdict
-- line, one chat line, and stops. Nothing is ever sent again: a second pair needs the command typed again. A request it
-- did not send, seen before the pair (another add-on's scan, a press of his), ends it with nothing sent; an error,
-- refusal or time-out told for the game's request before the direct call is made ends it with the direct call unmade.
-- Once both are out, an error, refusal or time-out ends it too: those are what the pair is sent to see, so the run then
-- waits only for the pair's other request to be told (GRACE_MS at most) and sends nothing. The trader's closing ends it
-- at any time. However it ends, everything it registered is taken off again, and a page of the game's that the client
-- held unsent because of it is taken back.
--
-- Its lines go to LibConsoleLogger's buffer under the scope "TraderLaneProbe" (buffered only, never mirrored to chat:
-- the chat gets the armed line and the end line); /tlprobe export exports that scope's lines whatever scope the
-- logger's settings name, and leaves that setting as it was.
local NAME = "TraderLaneProbe"
local VERSION = "0.1.0"
local COMMAND = "/tlprobe"

local WINDOW_MS = 10000         -- the watch after the game's send
local GRACE_MS = 2000           -- after an error, refusal or time-out: the pair's other request awaited this long at most
local FREE_BOUND_MS = 20000     -- from the page in hand to a free trader (the cooldown is ~2.9 s)
local RUN_BOUND_FRAMES = 30     -- the game's frame runs the listed table within this many frames ...
local RUN_BOUND_MS = 1000       -- ... and this long, else it is taken out and nothing is sent
local HELD_MS = 1500            -- an answer this long after its request was made was held back (a plain one: ~250 ms)
local SAME_MS = 150             -- answers this close in their wait were waited on together

local logger = LibConsoleLogger:For(NAME)

local function Line(fmt, ...)
  logger:Buffer(string.format(fmt, ...))
end

local function Chat(text)
  local router = rawget(_G, "CHAT_ROUTER")
  if type(router) == "table" and type(router.AddSystemMessage) == "function" then
    pcall(router.AddSystemMessage, router, "[Trader Lane Probe] " .. text)
  end
end

local function Now()
  return GetGameTimeMilliseconds()
end

local function Frame()
  return GetFrameTimeMilliseconds()
end

-- A trading house result code: its number, the name of its constant and the game's own words for it.
local RESULT_NAMES = { "SUCCESS", "SEARCH_PENDING", "SEARCH_RATE_EXCEEDED", "AWAITING_INITIAL_STATUS",
  "PURCHASE_PENDING", "LISTINGS_PENDING", "POST_PENDING", "CANCEL_SALE_PENDING", "NAME_MATCH_PENDING", "NOT_OPEN",
  "NO_PERMISSION", "ITEM_NOT_FOUND", "INVALID_GUILD_ID", "NOT_A_MEMBER", "NOT_IN_A_GUILD", "NO_NAME_SEARCH_DATA",
  "CANT_SWITCH_GUILDS_WHILE_AWAITING_RESPONSE", "CANT_AFFORD_BUYPRICE", "CANT_AFFORD_POST_FEE",
  "CANT_BUY_YOUR_OWN_POSTS", "CANT_POST_BOUND", "CANT_POST_FROM_THAT_BAG", "CANT_POST_LOCKED", "CANT_POST_STOLEN",
  "CANT_SELL_FOR_FREE", "CANT_SELL_FOR_OVER_MAX_AMOUNT", "GUILD_TOO_SMALL", "QUEUED_POST", "TOO_MANY_POSTS" }

local function ResultName(code)
  for i = 1, #RESULT_NAMES do
    if rawget(_G, "TRADING_HOUSE_RESULT_" .. RESULT_NAMES[i]) == code then
      return RESULT_NAMES[i]
    end
  end
  return nil
end

-- A response type: its number and the name of its constant.
local function Kind(code)
  return string.format("%s (%s)", tostring(code), ResultName(code) or "no name known")
end

local function Said(code)
  local name = ResultName(code)
  local ok, words = pcall(GetString, "SI_TRADINGHOUSERESULT", code)
  words = ok and type(words) == "string" and words ~= "" and (" '" .. words .. "'") or ""
  return string.format("result %s (%s)%s", tostring(code), name or "no name known", words)
end

-- A listing's id as text: the game's own text of an id64 where it has the function, else the number.
local function IdText(id)
  local toString = rawget(_G, "Id64ToString")
  if toString then
    local ok, text = pcall(toString, id)
    if ok and text then
      return tostring(text)
    end
  end
  return type(id) == "number" and string.format("%.0f", id) or tostring(id)
end

-- What the game lacks for the pair, in words; nil when it has it all.
local function GameMissing()
  local input, handler, search = rawget(_G, "DIRECTIONAL_INPUT"), rawget(_G, "ZO_MostRecentEventHandler"),
    rawget(_G, "TRADING_HOUSE_SEARCH")
  if type(input) ~= "table" or type(input.Activate) ~= "function" or type(input.inputObjects) ~= "table"
      or type(input.inputControls) ~= "table" or type(input.queuedActivationOperations) ~= "table" then
    return "the game has no DIRECTIONAL_INPUT as its source has it"
  elseif type(handler) ~= "table" or type(handler.OnUpdate) ~= "function" then
    return "the game has no ZO_MostRecentEventHandler.OnUpdate"
  elseif type(search) ~= "table" or type(search.SearchNextPage) ~= "function" or type(search.CanPerformSearch) ~= "function"
      or type(search.CancelPendingSearch) ~= "function" or type(search.RegisterCallback) ~= "function" then
    return "the game's search lacks SearchNextPage, CanPerformSearch, CancelPendingSearch or RegisterCallback"
  elseif type(rawget(_G, "ExecuteTradingHouseSearch")) ~= "function" then
    return "the engine has no ExecuteTradingHouseSearch"
  elseif rawget(_G, "GuiRoot") == nil then
    return "the game has no GuiRoot"
  end
  return nil
end

local function AtTrader()
  return GetInteractionType() == INTERACTION_TRADINGHOUSE
end

-- The run under way; nil when none is. Its phase: "armed" (typed; awaiting a trader and a page in hand), "waiting"
-- (a page in hand; awaiting a free trader), "listed" (the game's next page handed to the game's frame), "watching"
-- (the pair sent). run.game and run.direct: whether each request of the pair was made, when and in which frame.
local run = nil

-- The table the game's frame calls, out of DIRECTIONAL_INPUT's objects and its queued activations, wherever it is
-- (zo_directionalinput.lua:65-120; the game's own Deactivate waits behind an update that threw, :88-92).
local function Unlist()
  if not run or not run.caller or not run.listed then
    return false
  end
  run.listed = false
  local input = DIRECTIONAL_INPUT
  local objects, controls, queued = input.inputObjects, input.inputControls, input.queuedActivationOperations
  for i = #objects, 1, -1 do
    if objects[i] == run.caller then
      table.remove(objects, i)
      table.remove(controls, i)
    end
  end
  for i = #queued, 1, -1 do
    if queued[i].object == run.caller then
      table.remove(queued, i)
    end
  end
  return true
end

-- A time as the log tells it: from the game's send of the pair (its state's change to waiting, within the game's call).
local function Since(ms)
  local zero = run and (run.gameAt or run.stateAt)
  if not zero or not ms then
    return "before the pair:"
  end
  return string.format("%+d ms", ms - zero)
end

-- What was told, placed on the pair's two requests: each answer with a page on the request for that page; an error told
-- during the direct call on the direct call; an error, refusal or time-out told before the direct call was made on the
-- game's; any other on the one request not yet told, but only where the other was told by its page or never made (a
-- failure is never placed by elimination beside a request that is itself known only by a failure). Returns the two
-- outcomes ({ answer =, failure = }), the answers of no page of the pair and the failures left unplaced.
local function Place()
  local game, direct, stray, unplaced = {}, {}, 0, {}
  for _, a in ipairs(run.answers) do
    if a.page == run.gamePage and not game.answer then
      game.answer = a
    elseif a.page == run.directPage and not direct.answer then
      direct.answer = a
    else
      stray = stray + 1
    end
  end
  local rest = {}
  for _, f in ipairs(run.failures) do
    if f.duringDirect and not direct.answer and not direct.failure then
      direct.failure = f
    elseif f.beforeDirect and not game.answer and not game.failure then
      game.failure = f
    else
      rest[#rest + 1] = f
    end
  end
  for _, f in ipairs(rest) do
    local gameOpen = run.game.sent and not game.answer and not game.failure
    local directOpen = run.direct.sent and not direct.answer and not direct.failure
    if gameOpen and not directOpen and (direct.answer or not run.direct.sent) then
      game.failure = f
    elseif directOpen and not gameOpen and (game.answer or not run.game.sent) then
      direct.failure = f
    else
      unplaced[#unplaced + 1] = f
    end
  end
  return game, direct, stray, unplaced
end

-- How one request of the pair fared.
local function Outcome(side, o)
  if not side.sent then
    return side.why or "not made"
  elseif o.answer then
    local a = o.answer
    return string.format("page %d came at %s (%d listing(s), more pages: %s; %d ms after it was made)", a.page, Since(a.at),
      a.count, tostring(a.more), a.at - side.at)
  elseif o.failure then
    return o.failure.words
  elseif run.endedBy == "window" then
    return string.format("no answer, error or time-out within the watch of %d s", WINDOW_MS / 1000)
  end
  return "nothing told that could be placed on it before the run ended"
end

-- Whether the two answered requests were out together, from the engine's awaitings: both awaited before the first
-- answer came (by the order the engine told them in, not their times, which a frame can make equal); else, where the engine told no awaiting for the second, from how long each waited for its answer.
-- Returns the class's words.
local function BothClass(g, d)
  local first = math.min(g.answer.at, d.answer.at)
  local firstSeq = math.min(g.answer.seq, d.answer.seq)
  local direct = run.direct
  local wait = d.answer.at - direct.at
  if direct.at > first then
    return string.format("BOTH ANSWERED, NOT TOGETHER: the direct call was made %d ms after the game's page had come",
      direct.at - first)
  end
  local before, later = 0, nil
  for _, w in ipairs(run.awaits) do
    if w.seq < firstSeq then
      before = before + 1
    elseif not later then
      later = w.at
    end
  end
  local gameWait = g.answer.at - run.game.at
  if before >= 2 then
    if wait >= HELD_MS then
      return string.format("HELD UNTIL THE COOLDOWN: both were awaited at once, and the direct call's page came %d ms"
        .. " after it was made", wait)
    elseif wait > gameWait + SAME_MS then
      return string.format("AWAITED TOGETHER, ANSWERED IN TURN: both were awaited before either was answered; the game's"
        .. " page came %d ms after it was made, the direct call's %d ms after it was made", gameWait, wait)
    end
    return "BOTH ANSWERED AT ONCE: the server answered two page requests that were out together, one from each entry"
  elseif later then
    if wait >= HELD_MS then
      return string.format("HELD UNTIL THE COOLDOWN: the engine awaited the direct call only %d ms after the first page"
        .. " came, and its page came %d ms after it was made", later - first, wait)
    end
    return string.format("ONE AFTER THE OTHER: the engine awaited the direct call only %d ms after the first page came"
      .. " and its page came %d ms after the first, with no cooldown between", later - first, d.answer.at - first)
  end
  if wait >= HELD_MS then
    return string.format("HELD UNTIL THE COOLDOWN (judged by its wait, no awaiting told for it): the direct call's page"
      .. " came %d ms after it was made", wait)
  elseif wait <= gameWait + SAME_MS then
    return string.format("BOTH ANSWERED AT ONCE (judged by their waits, no awaiting told for the direct call): %d ms"
      .. " and %d ms", gameWait, wait)
  end
  return string.format("ONE AFTER THE OTHER (judged by their waits, no awaiting told for the direct call): %d ms and"
    .. " %d ms", gameWait, wait)
end

-- The verdict, from what the engine told: each request's outcome, then the one class it falls in.
local function Verdict()
  local g, d, stray, unplaced = Place()
  local class
  if not run.direct.sent then
    class = "DIRECT NOT MADE: " .. (run.direct.why or "?")
  elseif g.answer and d.answer then
    class = BothClass(g, d)
  elseif g.failure and d.failure then
    class = string.format("BOTH %s: the game's entry met %s; the direct call met %s",
      g.failure.kind == d.failure.kind and g.failure.kind or "FAILED", g.failure.words, d.failure.words)
  elseif d.failure or g.failure then
    local who, f = "the direct call", d.failure
    if not f then
      who, f = "the game's entry", g.failure
    end
    class = string.format("ONE %s: %s met %s", f.kind, who, f.words)
  elseif #unplaced >= 2 and not g.answer and not d.answer then
    local words, kind = {}, unplaced[1].kind
    for i = 1, #unplaced do
      words[i] = unplaced[i].words
      kind = unplaced[i].kind == kind and kind or "FAILED"
    end
    class = string.format("BOTH %s, WHICH WORD FOR WHICH NOT KNOWN: %s", kind, table.concat(words, "; "))
    unplaced = {}
  elseif #unplaced > 0 then
    class = string.format("ONE %s, WHICH NOT KNOWN: %s", unplaced[1].kind, unplaced[1].words)
  elseif g.answer and not d.answer then
    if #run.opTimeouts > 0 then
      class = string.format("DIRECT TIMED OUT: the game's page came; for the direct call the engine told only an"
        .. " operation time-out (at %s)", table.concat(run.opTimeouts, ", "))
    elseif #run.awaits >= 2 then
      class = "DIRECT UNANSWERED: the game's page came; the engine awaited an answer to the direct call and none came"
    else
      class = "DIRECT DROPPED: the game's page came; the engine never told the direct call as awaited, and nothing came"
        .. " for it: dropped without a word"
    end
  elseif d.answer and not g.answer then
    class = "GAME'S UNANSWERED: the direct call's page came and the game's entry got no answer, error or time-out"
  else
    class = "NEITHER ANSWERED"
  end
  if run.cut then
    class = class .. " (cut short: " .. run.cut .. ")"
  end
  local made = (run.game.sent and 1 or 0) + (run.direct.sent and 1 or 0)
  if #run.awaits > made then
    class = class .. string.format(" (the engine told %d awaitings for %d request(s) made: a request not of the pair"
      .. " may have been out; the verdict is unsure)", #run.awaits, made)
  end
  local extra = #unplaced > 0 and (" Told and not placed: " .. unplaced[1].words .. (#unplaced > 1 and " and more" or ""))
    or ""
  if #run.opTimeouts > 0 then
    extra = extra .. " Operation time-outs told at " .. table.concat(run.opTimeouts, ", ") .. "."
  end
  local cooldowns = #run.cooldowns > 0 and table.concat(run.cooldowns, ", ") or "none"
  local awaits = {}
  for i, w in ipairs(run.awaits) do awaits[i] = Since(w.at) end
  Line("verdict: %s. The game's entry (page %d): %s. The direct call (page %d): %s.%s The direct call made %s after the"
    .. " game's send, in the same frame: %s; the engine's awaitings told at %s. The cooldown left as the game's went out"
    .. " %d ms; told during the watch %s; left at the end %d ms. Answers of no page of the pair: %d",
    class, run.gamePage, Outcome(run.game, g), run.directPage, Outcome(run.direct, d), extra,
    run.direct.at and string.format("%d ms", run.direct.at - run.gameAt) or "never",
    tostring(run.direct.frame ~= nil and run.direct.frame == run.gameFrame),
    #awaits > 0 and table.concat(awaits, ", ") or "none", run.cooldownBefore, cooldowns,
    GetTradingHouseCooldownRemaining(), stray)
  return class
end

-- Ends the run however it stands: everything registered taken off, the listed table taken out, a page of the game's
-- that the client holds unsent because of this run taken back; then the verdict (where the pair went out) or the reason
-- it ended before the pair, one log line and one chat line. Nothing is sent from here.
local function End(why, endedBy)
  if not run or run.ending then
    return
  end
  run.ending, run.endedBy = true, endedBy
  local search = TRADING_HOUSE_SEARCH
  if run.listed then
    run.heldOurs = run.heldOurs or (#run.caller.events == 0 and search.waitingToSearch == true)
    Unlist()
  end
  if run.heldOurs and search.waitingToSearch then
    pcall(search.CancelPendingSearch, search)
  end
  if run.stateListener then
    pcall(search.UnregisterCallback, search, "OnSearchStateChanged", run.stateListener)
  end
  EVENT_MANAGER:UnregisterForUpdate(NAME)
  for event in pairs(run.events) do
    EVENT_MANAGER:UnregisterForEvent(NAME, event)
  end
  local pairOut = run.gameAt ~= nil
  local ok, class = true, nil
  if pairOut then
    ok, class = pcall(Verdict)
  end
  run = nil
  if pairOut then
    if not ok then
      pcall(Line, "the verdict could not be written: %s", tostring(class))
      class = "the verdict could not be written"
    end
    pcall(Line, "ended: %s", why)
    Chat(string.format("%s. Leave this trader now and buy nothing at it until you open it again. Then type %s export.",
      class, COMMAND))
  else
    pcall(Line, "ended before the pair: %s", why)
    Chat(string.format("nothing was sent: %s. Type %s to try once more.", why, COMMAND))
  end
end

-- A handler that never throws: an error is a line, and ends the run.
local function Guarded(label, fn)
  return function(...)
    local ok, err = pcall(fn, ...)
    if not ok then
      pcall(Line, "error in %s: %s", label, tostring(err))
      if run then
        pcall(End, "an error in the probe's own " .. label)
      end
    end
  end
end

-- One line per thing the engine tells.
local function Told(what, fmt, ...)
  Line("%s %s: " .. fmt, Since(Now()), what, ...)
end

local function Watching()
  return run and (run.phase == "listed" or run.phase == "watching")
end

-- A failure told while the pair is out: before the direct call is made it can only be the game's request's.
local function Failure(kind, words, duringDirect)
  local at = Now()
  run.failures[#run.failures + 1] = { at = at, kind = kind, duringDirect = duringDirect,
    beforeDirect = not duringDirect and not run.direct.at, words = words .. ", " .. Since(at) }
  run.badAt = run.badAt or at
end

local function OnAwaiting(_, responseType)
  if not run then
    return
  end
  if run.phase == "waiting" or (run.phase == "listed" and not run.stateAt) then
    run.foreign = run.foreign or ("the engine awaited an answer to a request of type " .. Kind(responseType)
      .. " that the probe had not sent")
    Told("awaiting", "the engine awaits an answer to a request not of the pair, type %s", Kind(responseType))
  elseif Watching() then
    local during = run.sendingDirect and "the direct call" or (run.phase == "listed" and "the game's frame" or "neither call")
    run.seq = run.seq + 1
    run.awaits[#run.awaits + 1] = { at = Now(), seq = run.seq, type = responseType }
    Told("awaiting", "the engine awaits an answer, type %s (told during %s; the cooldown left %d ms)", Kind(responseType),
      during, GetTradingHouseCooldownRemaining())
  end
end

local function OnResponse(_, responseType, result)
  if not Watching() then
    return
  end
  if responseType ~= TRADING_HOUSE_RESULT_SEARCH_PENDING then
    Told("answer", "an answer of another kind (type %s): %s", Kind(responseType), Said(result))
    return
  end
  if result == TRADING_HOUSE_RESULT_SUCCESS then
    local count, page, more = GetTradingHouseSearchResultsInfo()
    local first = "none"
    if (count or 0) > 0 then
      local _, name, _, stack, seller, _, price, _, id = GetTradingHouseSearchResultItemInfo(1)
      first = string.format("%s x%s for %s by %s, id %s", tostring(name), tostring(stack), tostring(price), tostring(seller),
        IdText(id))
    end
    run.seq = run.seq + 1
    run.answers[#run.answers + 1] = { at = Now(), seq = run.seq, page = page, count = count or 0, more = more == true }
    Told("answer", "a page came: page %s, %s listing(s), more pages: %s; its first listing %s; the cooldown left %d ms",
      tostring(page), tostring(count), tostring(more), first, GetTradingHouseCooldownRemaining())
  else
    Failure("REFUSED", "a refusal answered: " .. Said(result), false)
    Told("answer", "refused: %s; the cooldown left %d ms", Said(result), GetTradingHouseCooldownRemaining())
  end
end

local function OnError(_, code)
  if not Watching() then
    return
  end
  Failure("REFUSED", "an error event: " .. Said(code) .. (run.sendingDirect and ", during the call" or ""),
    run.sendingDirect)
  Told("error", "EVENT_TRADING_HOUSE_ERROR %s (told during the direct call: %s)", Said(code), tostring(run.sendingDirect))
end

-- The search's own time-out (the one the game's search listens to, tradinghouse_shared.lua:216) is placed as a failure;
-- the operation time-out is told and starts the grace, and is placed on nothing, so that one request told by both is
-- not taken for two.
local function OnTimeout(label, placed)
  return function(_, responseType)
    if not Watching() then
      return
    end
    if responseType == TRADING_HOUSE_RESULT_SEARCH_PENDING then
      if placed then
        Failure("TIMED OUT", "the engine's " .. label, false)
      else
        run.badAt = run.badAt or Now()
        run.opTimeouts[#run.opTimeouts + 1] = Since(Now())
      end
    end
    Told("time-out", "%s for type %s", label, Kind(responseType))
  end
end

local function OnCooldown(_, ms)
  if not run or run.phase == "armed" then
    return
  end
  if run.phase ~= "waiting" then
    run.cooldowns[#run.cooldowns + 1] = string.format("%d ms at %s", ms, Since(Now()))
  end
  Told("cooldown", "the engine tells the search cooldown: %d ms", ms)
end

local function OnStatus()
  if run and run.phase ~= "armed" then
    Told("status", "the engine tells the trader's status (EVENT_TRADING_HOUSE_STATUS_RECEIVED)")
  end
end

local function OnGuildChanged(_, guildId)
  if not run or run.phase == "armed" then
    return
  end
  Told("guild", "the trader's selected guild changed to %s: the game's search starts afresh", tostring(guildId))
  if Watching() then
    run.cut = run.cut or "the trader's selected guild changed"
  end
end

local function OnOpened()
  if run and run.phase == "armed" and not run.visit then
    run.visit = true
    local _, name = GetCurrentTradingHouseGuildDetails()
    Line("a trader opened (%s): press Search on its Browse tab with no filters, then press nothing until the probe's"
      .. " end line", tostring(name))
  end
end

local function OnClosed()
  if run then
    End(run.phase == "armed" and "the trader was left before a search with more than one page came: armed for one visit"
      or "the trader was closed")
  end
end

-- The direct call: the engine's own search for the page in hand, in the last executed filters and order, from this
-- add-on's own frame update.
local function SendDirect()
  local search, direct = TRADING_HOUSE_SEARCH, run.direct
  direct.at, direct.frame = Now(), Frame()
  run.phase = "watching"
  Line("%s the direct call: ExecuteTradingHouseSearch(page %d, the same order, the last filters) made now by the add-on's"
    .. " own update, %d ms after the game's send, in the same frame: %s; the game's search awaits an answer: %s; the"
    .. " cooldown left %d ms", Since(direct.at), run.directPage, direct.at - run.gameAt,
    tostring(direct.frame == run.gameFrame), tostring(search:IsAwaitingResponse()), GetTradingHouseCooldownRemaining())
  run.sendingDirect = true
  local ok, err = pcall(ExecuteTradingHouseSearch, run.directPage, run.field, run.up, true)
  run.sendingDirect = false
  if not ok then
    direct.why = "the engine's call threw: " .. tostring(err)
    direct.at, direct.frame = nil, nil
    run.badAt = run.badAt or Now()
    Line("%s the direct call threw: %s", Since(Now()), tostring(err))
    return
  end
  direct.sent = true
end

-- The game's next page handed to the game's frame: the table listed in DIRECTIONAL_INPUT.
local function Fire()
  local search = TRADING_HOUSE_SEARCH
  run.page = search:GetPage()
  run.field, run.up = search.sortField, search.sortOrder
  run.gamePage, run.directPage = run.page + 1, run.page
  run.cooldownBefore = GetTradingHouseCooldownRemaining()
  run.stateListener = Guarded("search state listener", function(searchState)
    if run and run.phase == "listed" and searchState == TRADING_HOUSE_SEARCH_STATE_WAITING and not run.stateAt then
      run.stateAt, run.stateFrame = Now(), Frame()
    end
  end)
  search:RegisterCallback("OnSearchStateChanged", run.stateListener)
  run.caller = { UpdateDirectionalInput = ZO_MostRecentEventHandler.OnUpdate, handlerFunction = search.SearchNextPage,
    events = { { search } } }
  run.phase, run.listedAt, run.listedFrames = "listed", Now(), 0
  run.listed = true
  DIRECTIONAL_INPUT:Activate(run.caller, GuiRoot)
  Line("the pair: page %d in hand; the game's own next page (page %d) handed to the game's frame, the direct call (page"
    .. " %d, the page in hand) to follow the moment it has run; the cooldown left %d ms, the trader free", run.page,
    run.gamePage, run.directPage, run.cooldownBefore)
end

-- After the game's frame ran the listed table: was its page sent, held by the client's own wait, or not asked? The direct
-- call follows only a page sent at once with nothing else told: no request not of the pair, no error, refusal or
-- time-out.
local function Judge()
  local search = TRADING_HOUSE_SEARCH
  Unlist()
  if search.waitingToSearch then
    run.heldOurs = true
    End(string.format("the game's own entry was held by the client's own wait (awaiting an answer: %s, cooldown told: %s,"
      .. " cooldown left %d ms%s): taken back; the direct call was not made", tostring(search:IsAwaitingResponse()),
      tostring(search:HasSearchCooldown()), GetTradingHouseCooldownRemaining(),
      run.foreign and ("; " .. run.foreign .. ": another request, a Guild Market scan or a press") or ""))
  elseif run.stateAt then
    -- (the game's search went waiting within the game's call and holds nothing back: DoSearch sent it, :529-541)
    run.game.sent, run.game.at = true, run.stateAt
    run.gameAt, run.gameFrame = run.stateAt, run.stateFrame
    local state = search:GetSearchState()
    Line("+0 ms the game's entry: page %d sent at once within the game's frame, %d ms after it was handed; the search's"
      .. " state now %s; the cooldown left %d ms", run.gamePage, run.stateAt - run.listedAt, tostring(state),
      GetTradingHouseCooldownRemaining())
    if state ~= TRADING_HOUSE_SEARCH_STATE_WAITING then
      run.cut = run.cut or string.format("the game's search left its waiting state in the frame of the send (state %s)",
        tostring(state))
    end
    local stop = run.foreign or run.cut
    if not stop and #run.failures > 0 then
      stop = "the game's entry met " .. run.failures[1].words .. " as it was sent"
    end
    if stop then
      run.direct.why = stop .. ": the direct call was not made"
      run.phase = "watching"
      End(run.direct.why)
    else
      SendDirect()
    end
  else
    End(string.format("the game's entry asked nothing (the search's state %s, outcome %s): nothing was sent",
      tostring(search:GetSearchState()), tostring(search:GetSearchOutcome())))
  end
end

-- Each request of the pair that was made has been told: its page, or a failure placed on it.
local function Settled()
  local g, d = Place()
  return (not run.game.sent or g.answer or g.failure) and (not run.direct.sent or d.answer or d.failure)
end

local function OnFrame()
  if not run or run.ending then
    return
  end
  local search, now = TRADING_HOUSE_SEARCH, Now()
  if run.phase == "armed" then
    if not run.visit or not AtTrader() then
      return
    end
    if search:GetSearchState() == TRADING_HOUSE_SEARCH_STATE_COMPLETE
        and search:GetSearchOutcome() == TRADING_HOUSE_SEARCH_OUTCOME_HAS_RESULTS then
      if search:HasNextPage() then
        run.phase, run.page, run.pageAt = "waiting", search:GetPage(), now
        Line("page %d of his search in hand, %d listing(s), with a page after it: waiting for the cooldown (%d ms left)"
          .. " and a free trader", search:GetPage(), search:GetNumItemsOnPage(), GetTradingHouseCooldownRemaining())
      elseif not run.saidSingle then
        run.saidSingle = true
        Line("his search has one page only: the pair needs a page after it (Search again with no filters, or at a busier"
          .. " trader)")
      end
    end
  elseif run.phase == "waiting" then
    if not AtTrader() then
      End("the trader was closed")
    elseif run.foreign or search.waitingToSearch then
      End(string.format("another request was seen before the pair (%s): a Guild Market scan or a press; press Back on"
        .. " a Guild Market scan, then type %s again", run.foreign or "a search waits in the game's own wait", COMMAND))
    elseif search:GetSearchState() ~= TRADING_HOUSE_SEARCH_STATE_COMPLETE or search:GetPage() ~= run.page then
      End("the search in hand changed before the pair (a press, another add-on, or the trader's guild)")
    elseif now - run.pageAt > FREE_BOUND_MS then
      End(string.format("the trader did not come free within %d s of the page in hand", FREE_BOUND_MS / 1000))
    elseif GetTradingHouseCooldownRemaining() == 0 and search:CanPerformSearch() then
      Fire()
    end
  elseif run.phase == "listed" then
    if #run.caller.events > 0 then
      run.listedFrames = run.listedFrames + 1
      if run.listedFrames > RUN_BOUND_FRAMES and now - run.listedAt > RUN_BOUND_MS then
        End(string.format("the game's frame did not run its next page within %d frames: taken out, nothing was sent",
          RUN_BOUND_FRAMES))
      end
    else
      Judge()
    end
  elseif run.phase == "watching" then
    if not run.cut and search.waitingToSearch then
      run.cut = "another request was queued behind the pair (a Guild Market scan or a press)"
    end
    if run.cut then
      End(run.cut)
    elseif Settled() then
      End("each request of the pair was told")
    elseif run.badAt and now - run.badAt >= GRACE_MS then
      End(string.format("%d ms after the first error, refusal or time-out", GRACE_MS))
    elseif now - run.gameAt >= WINDOW_MS then
      End(string.format("the watch of %d s ran out", WINDOW_MS / 1000), "window")
    end
  end
end

local function Register(event, fn, label)
  EVENT_MANAGER:RegisterForEvent(NAME, event, Guarded(label, fn))
  run.events[event] = true
end

local function Arm()
  if run then
    Line("a run is under way (%s): it ends by itself", run.phase)
    Chat("a run is under way: it ends by itself.")
    return
  end
  local missing = GameMissing()
  if missing then
    Line("cannot run: %s", missing)
    Chat("cannot run: " .. missing .. ".")
    return
  end
  run = { phase = "armed", events = {}, answers = {}, failures = {}, awaits = {}, cooldowns = {}, game = {}, direct = {},
    visit = AtTrader(), seq = 0, opTimeouts = {} }
  Register(EVENT_OPEN_TRADING_HOUSE, OnOpened, "trader opened")
  Register(EVENT_CLOSE_TRADING_HOUSE, OnClosed, "trader closed")
  Register(EVENT_TRADING_HOUSE_AWAITING_RESPONSE, OnAwaiting, "awaiting")
  Register(EVENT_TRADING_HOUSE_RESPONSE_RECEIVED, OnResponse, "answer")
  Register(EVENT_TRADING_HOUSE_ERROR, OnError, "error")
  Register(EVENT_TRADING_HOUSE_RESPONSE_TIMEOUT, OnTimeout("answer time-out", true), "answer time-out")
  Register(EVENT_TRADING_HOUSE_OPERATION_TIME_OUT, OnTimeout("operation time-out", false), "operation time-out")
  Register(EVENT_TRADING_HOUSE_SEARCH_COOLDOWN_UPDATE, OnCooldown, "cooldown")
  Register(EVENT_TRADING_HOUSE_STATUS_RECEIVED, OnStatus, "status")
  Register(EVENT_TRADING_HOUSE_SELECTED_GUILD_CHANGED, OnGuildChanged, "guild changed")
  EVENT_MANAGER:RegisterForUpdate(NAME, 0, Guarded("frame", OnFrame))
  Line("armed (v%s): open a guild trader, press Search on its Browse tab with no filters, then press nothing until the"
    .. " probe's end line", VERSION)
  Chat("armed: open a guild trader, press Search on its Browse tab with no filters, then press nothing until the probe's"
    .. " end line comes (up to half a minute). Then leave the trader and buy nothing at it.")
end

-- The lines of this add-on's scope, exported whatever scope the logger's settings name; that setting is left as it was.
local function Export()
  local lib = LibConsoleLogger
  local prior = lib:GetScope()
  lib:SetScope(NAME)
  local ok, sent, why = pcall(lib.Export, lib)
  lib:SetScope(prior)
  local said = ok and (sent and "export sent" or ("export not sent: " .. tostring(why))) or ("export threw: " .. tostring(sent))
  Chat(said .. ".")
end

SLASH_COMMANDS[COMMAND] = Guarded("command", function(text)
  local word = string.lower(string.match(text or "", "^%s*(%S*)") or "")
  if word == "export" then
    Export()
  elseif word == "" then
    Arm()
  else
    Chat("type " .. COMMAND .. " to arm the probe, " .. COMMAND .. " export to export its lines.")
  end
end)

EVENT_MANAGER:RegisterForEvent(NAME .. "Load", EVENT_ADD_ON_LOADED, function(_, addOnName)
  if addOnName ~= NAME then
    return
  end
  EVENT_MANAGER:UnregisterForEvent(NAME .. "Load", EVENT_ADD_ON_LOADED)
  Line("loaded (v%s): type %s away from a trader to arm it", VERSION, COMMAND)
end)
