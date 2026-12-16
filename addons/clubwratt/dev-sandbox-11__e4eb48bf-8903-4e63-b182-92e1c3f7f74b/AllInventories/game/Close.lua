-- Close (SCAFFOLDING: it goes once the hitch at the Inventory's closing has a cause). James, 2026-12-15: "when I
-- back out of inventories ... it tends to freeze", and with no add-on enabled "there's not really such a big hitch".
-- The question its line answers: in the seconds after the Inventory begins to hide, how long are the long frames,
-- how much of each is add-on code (every add-on's together, by the game's own meter), and where does the game's
-- write of the saved data fall among them?
--
--   close: the Inventory closed: in the 3 s after, 4 frames of 50 ms or more, the longest 241 ms (add-on code 2 ms
--          of it), 760 ms in all (add-on code 9 ms); the game began a save 16 ms after the closing and ended it at
--          48 ms; the long frames began at 33, 274, 510, 742 ms
--
-- A frame's length is the time between two frame starts (GetFrameTimeMilliseconds), read at the next frame's
-- update together with the add-on time the game counted for the frame before
-- (GetTotalUserAddOnCPUTimeUsedLastFrameMS). The Inventory's scene is read each frame, with no listener added to
-- it (Tab.lua's head says why). Nothing is hooked, nothing is asked of the game beyond those reads, and nothing is
-- saved. One line a closing, the first LINES_MOST of a UI load.
--
-- With the first closing of a UI load, one line more says whose saved data the game writes (export 114: the long
-- frame holds no add-on code and ends as the game's save begins, so its length follows the bytes saved):
--   close: saved data on disk, as the game gives it: every add-on 20.59 MB (0.00 of add-ons no longer installed);
--          largest first: GuildMarket 8.69, ... ; 31 more under 0.05 MB each, 0.40 together
-- read from the add-on manager, one number an add-on (GetUserAddOnSavedVariablesDiskUsageMB).
--
--   Close.Start()
local AI = AllInventories
local Events = AI.Events

local Close = {}

Close.WINDOW_MS = 3000   -- the stretch watched after a closing: his freeze is felt at once, well inside it
Close.LONG_MS = 50       -- a frame a player sees as a hitch (Guild Market's line names the same 50 ms)
Close.LINES_MOST = 30
Close.STARTS_MOST = 8    -- the long frames' starts listed in the line
Close.SMALL_MB = 0.05    -- an add-on's saved data under this is summed with the others, not named

local lastFrame, wasUp = nil, false
local closedAt = nil               -- the start of the frame in which the Inventory began to hide; nil outside a stretch
local frames, longest, longestAddOn, total, totalAddOn = 0, 0, 0, 0, 0
local starts, saveBegan, saveEnded, lines = {}, nil, nil, 0

local savedTold = false

-- Whose saved data the game writes, once a UI load.
local function Saved()
  local manager = GetAddOnManager()
  local names, sizes, small, smallMB = {}, {}, 0, 0
  for index = 1, manager:GetNumAddOns() do
    local mb = manager:GetUserAddOnSavedVariablesDiskUsageMB(index) or 0
    if mb >= Close.SMALL_MB then
      names[#names + 1], sizes[#sizes + 1] = (manager:GetAddOnInfo(index)), mb
    elseif mb > 0 then
      small, smallMB = small + 1, smallMB + mb
    end
  end
  for i = 2, #names do   -- by size, largest first (a few dozen at the most)
    local j = i
    while j > 1 and sizes[j] > sizes[j - 1] do
      names[j], names[j - 1], sizes[j], sizes[j - 1] = names[j - 1], names[j], sizes[j - 1], sizes[j]
      j = j - 1
    end
  end
  for i = 1, #names do
    names[i] = string.format("%s %.2f", tostring(names[i]), sizes[i])
  end
  AI.Log("close: saved data on disk, as the game gives it: every add-on %.2f MB (%.2f of add-ons no longer installed); "
    .. "largest first: %s; %d more under %.2f MB each, %.2f together", manager:GetTotalUserAddOnSavedVariablesDiskUsageMB(),
    manager:GetTotalUnusedAddOnSavedVariablesDiskUsageMB(), #names > 0 and table.concat(names, ", ") or "none",
    small, Close.SMALL_MB, smallMB)
end

local function Told()
  local save = "the game began no save in that stretch"
  if saveBegan then
    save = string.format("the game began a save %d ms after the closing and %s", saveBegan,
      saveEnded and string.format("ended it at %d ms", saveEnded) or "had not ended it")
  end
  AI.Log("close: the Inventory closed: in the %d s after, %d frames of %d ms or more, the longest %d ms (add-on code "
    .. "%d ms of it), %d ms in all (add-on code %d ms); %s; the long frames began at %s ms", Close.WINDOW_MS / 1000,
    frames, Close.LONG_MS, longest, longestAddOn, total, totalAddOn, save,
    #starts > 0 and table.concat(starts, ", ") or "no")
  if not savedTold then
    savedTold = true
    Saved()
  end
end

local function Tick()
  local now = GetFrameTimeMilliseconds()
  local state = GAMEPAD_INVENTORY_ROOT_SCENE:GetState()
  local up = state == SCENE_SHOWN or state == SCENE_SHOWING
  if wasUp and not up and not closedAt and lines < Close.LINES_MOST then
    lines = lines + 1
    closedAt = lastFrame or now      -- the start of the frame the closing came in: that frame is counted too
    frames, longest, longestAddOn, total, totalAddOn, saveBegan, saveEnded = 0, 0, 0, 0, 0, nil, nil
    for i = #starts, 1, -1 do
      starts[i] = nil
    end
  end
  if closedAt and lastFrame then
    local length = now - lastFrame   -- the frame before this one, whole
    if length >= Close.LONG_MS then
      local addOn = GetTotalUserAddOnCPUTimeUsedLastFrameMS()
      frames, total, totalAddOn = frames + 1, total + length, totalAddOn + addOn
      if length > longest then
        longest, longestAddOn = length, addOn
      end
      if #starts < Close.STARTS_MOST then
        starts[#starts + 1] = lastFrame - closedAt
      end
    end
    if now - closedAt >= Close.WINDOW_MS then
      closedAt = nil
      Told()
    end
  end
  lastFrame, wasUp = now, up
end

function Close.Start()
  Events.Every("close frames", Tick)
  Events.On("close save start", EVENT_SAVE_DATA_START, function()
    if closedAt and not saveBegan then
      saveBegan = GetGameTimeMilliseconds() - closedAt
    end
  end)
  Events.On("close save complete", EVENT_SAVE_DATA_COMPLETE, function()
    if closedAt and saveBegan and not saveEnded then
      saveEnded = GetGameTimeMilliseconds() - closedAt
    end
  end)
end

AI.Close = Close
