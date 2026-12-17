-- Logger: what the log needs of the game beside its lines (AI.Log, AI.Say: LibConsoleLogger's buffer, and chat):
-- the add-on memory pool and the Lua heap, the export, and the lines a slot at a time behind `/ai log on`.
-- LibConsoleLogger is optional: without it the export does nothing and the lines go nowhere (AI.Logging).
--
--   Logger.Pool() -> MB          GetTotalUserAddOnMemoryPoolUsageMB: every add-on's pool
--   Logger.Heap() -> KB          collectgarbage("count"): the whole Lua heap, the game's UI included
--   Logger.Export()              LibConsoleLogger:Export(), where it is installed
--   Logger.Build() -> number     the add-on's AddOnVersion as the game read it from the manifest (0 if the game's
--                                list does not name the add-on), so a log says which build wrote it
--   Logger.Detail(fmt, ...)      a line only while detail is on, and at most DETAIL_MOST of them for each time it
--                                is switched on; off at every load (nothing of it is saved)
--   Logger.SetDetail(on); Logger.Detailing() -> on
local AI = AllInventories

local Logger = {}

-- The buffer is shared by every add-on and holds 4,000 lines (eso-console-debugging, Model): a few hundred lines
-- a slot at a time leave room for the rest.
Logger.DETAIL_MOST = 300

local detail, left = false, 0

function Logger.Pool()
  return GetTotalUserAddOnMemoryPoolUsageMB()
end

function Logger.Heap()
  return collectgarbage("count")
end

function Logger.Build()
  local manager = GetAddOnManager()
  for i = 1, manager:GetNumAddOns() do
    if manager:GetAddOnInfo(i) == AI.name then
      return manager:GetAddOnVersion(i)
    end
  end
  return 0
end

function Logger.Export()
  local library = rawget(_G, "LibConsoleLogger")
  if library then
    library:Export()
  end
end

function Logger.SetDetail(on)
  detail, left = on, Logger.DETAIL_MOST
end

function Logger.Detailing()
  return detail
end

function Logger.Detail(fmt, ...)
  if detail and left > 0 then
    left = left - 1
    AI.Log(fmt, ...)
  end
end

AI.Logger = Logger
