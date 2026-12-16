-- Status: the add-on's slash word and the status lines.
--
--   /gm, /gm open   opens the Market as the main menu's entry does (Shell.Home: the tab and row he left)
--   /gm market      the Market opened on its Market tab; /gm scans on its Scans tab (Shell.Open of the tab's place)
--   /gm read        asks for his guilds' history to be read now: emits Status.READ, says so in chat and does
--                   nothing more; the reading is capture's
--   /gm status      writes the status: one status: line a part in the log, and the same in chat
--   /gm export      game/Logger's: it ships the log
-- Each word is also /guildmarket's, which is the add-on's word where another add-on holds /gm. game/Events keeps
-- one handler of the add-on's for each word and hands the rest of the line to the handler of its first word, so
-- Logger's "export" and the words here sit side by side under it, each registered once by its owner.
--
-- The status goes to the log, for the export, and to chat where the game has its chat router (CHAT_ROUTER, read
-- with rawget and called guarded): a console shows chat only where its window is open (eso-console-debugging,
-- Gotchas), and the settings page shows the parts of it a player reads. A word the add-on does not know does
-- nothing: game/Events hands a line to the handler of its first word and has none for the rest.
--
--   status: items: 18,907 items kept
--   status: traders: 74 traders seen, 61 read whole, 5,210 listings standing; the last read 3m ago
--
--   Status.Part(name, fn)   registers a part of the status: fn() returns its line's text, or nothing where it
--                           has nothing to say. Parts are written in the order registered; one that throws loses
--                           its own line (one error: line) and the rest are written
--   Status.READ             "read history typed": the player typed /gm read
local GM = GuildMarket
local Log = GM.Log
local Guard = GM.Guard
local Signal = GM.Signal
local Events = GM.Events
local Shell = GM.Shell

local Status = {}

Status.READ = "read history typed"
Signal.Declare(Status.READ)

local WORDS = { "/gm", "/guildmarket" }

local parts, labels, count = {}, {}, 0

function Status.Part(name, fn)
  if type(name) ~= "string" or type(fn) ~= "function" then
    error("Status.Part takes a name and a function", 2)
  end
  count = count + 1
  parts[count], labels[count] = { name = name, fn = fn }, "the status part " .. name
end

-- One line to chat, where the game has its chat router.
local function Chat(text)
  local router = rawget(_G, "CHAT_ROUTER")
  if type(router) == "table" and type(router.AddSystemMessage) == "function" then
    Guard.Call("the status in chat", router.AddSystemMessage, router, "Guild Market: " .. text)
  end
end

local function Write()
  for i = 1, count do
    local part = parts[i]
    local ran, text = Guard.Call(labels[i], part.fn)
    if ran and text ~= nil then
      Log.Add("status Q01", "%s: %s", part.name, tostring(text))
      Chat(part.name .. ": " .. tostring(text))
    end
  end
end

local function Open()
  Shell.Home()
end

local function Market()
  Shell.Open("market")
end

local function Scans()
  Shell.Open("scans")
end

local function Read()
  Signal.Emit(Status.READ)
  Chat("reading your guilds' trader history")
end

-- Each sub of each word, where the word is the add-on's to have.
local COMMANDS = { { "", "open the market", Open }, { "open", "open the market", Open },
  { "market", "open the market tab", Market }, { "scans", "open the scans tab", Scans },
  { "read", "read history", Read }, { "status", "status", Write } }

for w = 1, #WORDS do
  for c = 1, #COMMANDS do
    local command = COMMANDS[c]
    if not Events.Command(WORDS[w] .. " " .. command[1], command[2], command[3]) then
      break
    end
  end
end

GM.Status = Status
