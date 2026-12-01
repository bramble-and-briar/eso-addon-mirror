local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
MasterWritsCompanion.Report = {}

local C = MasterWritsCompanion.COLOR
local Color = MasterWritsCompanion.Colorize
local Name = MasterWritsCompanion.ItemName

-- The window shows the problem as a red row plus a tooltip line, so it passes withoutProblem.
function MasterWritsCompanion.Report.Warnings(group, withoutProblem)
  local text = ""
  if group.problem and not withoutProblem then
    text = text .. Color(C.RED, " [" .. group.problem .. "]")
  end
  local notMaxed = (group.type == "provisioning" and group.recipe and group.recipe.yield < MasterWritsCompanion.Plan.MAX_YIELD)
    or (group.type == "alchemy" and MasterWritsCompanion.Alchemy.IsChemistryBelowMax())
  if notMaxed then
    text = text .. Color(C.YELLOW, L.SKILL_NOT_MAXED)
  end
  if group.improvementNotMaxed then
    text = text .. Color(C.YELLOW, L.IMPROVEMENT_NOT_MAXED)
  end
  return text
end

function MasterWritsCompanion.Report.AmountList(entries, hex)
  local parts = {}
  for _, entry in ipairs(entries) do
    local color = hex or (entry.have >= entry.need and C.GREY or C.RED)
    table.insert(parts, Color(color, string.format("%s %d/%d", Name(entry.link), entry.have, entry.need)))
  end
  return parts
end

-- "Bag (free now) → used after crafting / size".
-- totals.overflow: items wanted that the bag can't take (it ends full): red, and said so.
function MasterWritsCompanion.Report.BagLine(totals)
  local overflow = totals.overflow or 0
  local fits = totals.usedAfter <= totals.bagSize and overflow == 0
  local after = Color(fits and C.GREEN or C.RED, tostring(totals.usedAfter))
  local line = string.format(L.BAG_LINE, totals.bagSize - totals.used, after, totals.bagSize)
  if overflow > 0 then
    line = line .. Color(C.RED, string.format(L.BAG_OVERFLOW, overflow))
  end
  return line
end

-- /mwc report: per craft one line of totals, then every writ group not ready yet (what is left to craft and
-- why it may not be crafted). Ready groups and the session history aren't listed.
local CRAFT_ORDER = { "blacksmithing", "clothier", "woodworking", "jewelry", "alchemy", "enchanting", "provisioning" }
local CRAFT_LABEL = L.CRAFT

function MasterWritsCompanion.Report.Summary()
  local plan = MasterWritsCompanion.Plan.Build()
  local byCraft = {}
  for _, group in ipairs(plan.groups) do
    if group.selectedCount > 0 then
      byCraft[group.type] = byCraft[group.type] or {}
      table.insert(byCraft[group.type], group)
    end
  end
  local any = false
  for _, craft in ipairs(CRAFT_ORDER) do
    local groups = byCraft[craft]
    if groups then
      any = true
      local totals = MasterWritsCompanion.Plan.Totals(groups)
      local left = totals.writs - totals.ready
      local status = left == 0 and Color(C.GREEN, L.REPORT_ALL_READY)
        or Color(C.YELLOW, string.format(L.REPORT_NOT_READY, left, totals.crafts))
      MasterWritsCompanion.Print(L.REPORT_CRAFT, CRAFT_LABEL[craft], totals.writs, totals.ready, status)
      for _, group in ipairs(groups) do
        local ready = group.ready or 0
        if ready < group.selectedCount or group.problem then
          MasterWritsCompanion.Print(L.REPORT_GROUP, group.name or "?", ready, group.selectedCount, group.crafts or 0,
            MasterWritsCompanion.Report.Warnings(group))
        end
      end
    end
  end
  if not any then
    MasterWritsCompanion.Print("%s", L.REPORT_NONE)
    return
  end
  if #plan.shortages > 0 then
    MasterWritsCompanion.Print(L.REPORT_MISSING, table.concat(MasterWritsCompanion.Report.AmountList(plan.shortages, C.RED), ", "))
  end
  MasterWritsCompanion.Print("%s", MasterWritsCompanion.Report.BagLine(MasterWritsCompanion.Plan.Totals(plan.groups)))
end
