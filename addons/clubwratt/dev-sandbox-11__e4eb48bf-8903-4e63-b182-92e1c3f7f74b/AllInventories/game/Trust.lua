-- Trust (SCAFFOLDING: it goes once exports from ordinary play have shown the tab leaves the game's buttons
-- trusted). The console refuses a private call made under a function it does not trust, and a function the game
-- builds while an add-on's function is on the stack is untrusted for good (console-facts, "Directional input"):
-- a game button so built does nothing when pressed. So half a second after the tab is entered or left, one line
-- reads, with the game's own IsTrustedFunction, what the game will call next: the buttons on the strip that are not
-- the tab's own, the Inventory's tabs and its item actions. Another add-on's own button or item action reads
-- untrusted as always (AutoLoot+'s "AL+: ..."); a game button named there is the fault to look for.
--
--   Trust.Own(group)      a button group of the tab's own, left out of the count
--   Trust.Soon(after)     asks for the line WAIT_MS from now (the newest reason wins); LINES_MOST a UI load
local AI = AllInventories
local Events = AI.Events

local Trust = {}

-- The game finishes its own work on a tab change first: the delay under which export 108's witness lines were read.
Trust.WAIT_MS = 500
-- The buffer is every add-on's (4,000 lines); a play session changes tab a few dozen times.
Trust.LINES_MOST = 60

local own, pending, due, lines = {}, nil, 0, 0

function Trust.Own(group)
  for i = 1, #group do
    if group[i] ~= KEYBIND_STRIP:GetDefaultGamepadBackButtonDescriptor() then
      own[group[i]] = true
    end
  end
end

local trusted, untrusted = 0, {}

local function Begin()
  trusted = 0
  for i = #untrusted, 1, -1 do
    untrusted[i] = nil
  end
end

local function Count(label, fn)
  if type(fn) ~= "function" then
    return
  end
  if IsTrustedFunction(fn) then
    trusted = trusted + 1
  else
    untrusted[#untrusted + 1] = tostring(label)
  end
end

local function Result()
  return ("%d trusted, %d untrusted%s"):format(trusted, #untrusted,
    #untrusted > 0 and (" (" .. table.concat(untrusted, ", ") .. ")") or "")
end

local function Write(after)
  local inv = GAMEPAD_INVENTORY
  Begin()
  for keybind, entry in pairs(KEYBIND_STRIP.keybinds) do
    local descriptor = entry.keybindButtonDescriptor or entry
    if not own[descriptor] then
      Count(keybind, descriptor.callback)
    end
  end
  local buttons = Result()
  Begin()
  local tabBar = inv.header and inv.header.tabBar
  for _, entry in ipairs(tabBar and tabBar.dataList or {}) do
    Count(entry.text, entry.callback)
  end
  local tabs = Result()
  Begin()
  local slotActions = inv.itemActions and inv.itemActions.slotActions
  for _, action in ipairs(slotActions and slotActions.m_slotActions or {}) do
    Count(action[1], action[2])
  end
  AI.Log("trust after %s: buttons not the tab's own: %s; the Inventory's tabs: %s; item actions: %s", after, buttons,
    tabs, Result())
end

local function Tick()
  if pending and AI.Frame.Clock() >= due then
    local after = pending
    pending = nil
    Events.Never("trust")
    if lines < Trust.LINES_MOST then
      lines = lines + 1
      Write(after)
    end
  end
end

function Trust.Soon(after)
  if not pending then
    Events.Every("trust", Tick)
  end
  pending, due = after, AI.Frame.Clock() + Trust.WAIT_MS
end

AI.Trust = Trust
