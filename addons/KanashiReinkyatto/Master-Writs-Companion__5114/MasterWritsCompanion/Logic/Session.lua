local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
MasterWritsCompanion.Session = {}

-- Exclusions are keyed by item unique id so they follow the writ between bags and survive reloads.
local function VoucherBalance()
  return GetCurrencyAmount(CURT_WRIT_VOUCHERS, GetCurrencyPlayerStoredLocation(CURT_WRIT_VOUCHERS))
end

-- what: as for MasterWritsCompanion.UI.Refresh.
local function Changed(what)
  MasterWritsCompanion.Marks.Refresh()
  MasterWritsCompanion.UI.Refresh(what)
end

function MasterWritsCompanion.Session.Init()
  if not MasterWritsCompanion.sv.session then
    MasterWritsCompanion.sv.session = { started = GetTimeStamp(), startVouchers = VoucherBalance(), excluded = {},
      doubleHandInsDropped = true }
  end
end

-- Writs whose quest is still open stay in the new session's journal: their crafted items remain reserved.
function MasterWritsCompanion.Session.Reset()
  local open = {}
  for uid, entry in pairs(MasterWritsCompanion.sv.session.journal or {}) do
    if entry.state == "active" or entry.state == "accepting" then
      open[uid] = entry
    end
  end
  MasterWritsCompanion.sv.session = nil
  MasterWritsCompanion.Session.Init()
  MasterWritsCompanion.sv.session.journal = open
  Changed()
end

-- Writs that can't be crafted start skipped, once per session: checking one again later is respected.
function MasterWritsCompanion.Session.AutoSkip(uid)
  local session = MasterWritsCompanion.sv.session
  session.autoSkipped = session.autoSkipped or {}
  if session.autoSkipped[uid] then return false end
  session.autoSkipped[uid] = true
  session.excluded[uid] = true
  return true
end

-- Writ kinds (group keys) whose style material is replaced by a Crown Mimic Stone.
function MasterWritsCompanion.Session.UsesMimic(key)
  return MasterWritsCompanion.sv.session.mimic ~= nil and MasterWritsCompanion.sv.session.mimic[key] == true
end

function MasterWritsCompanion.Session.SetMimic(group, enabled)
  MasterWritsCompanion.sv.session.mimic = MasterWritsCompanion.sv.session.mimic or {}
  MasterWritsCompanion.sv.session.mimic[group.key] = enabled or nil
  Changed({ group.type })
end

function MasterWritsCompanion.Session.IsExcluded(uid)
  return MasterWritsCompanion.sv.session.excluded[uid] == true
end

-- Writs in a group are identical: keep the first n. Only bag writs can be queued or skipped.
function MasterWritsCompanion.Session.SetSelectedCount(group, count)
  local excluded = MasterWritsCompanion.sv.session.excluded
  local index = 0
  for _, writ in ipairs(group.writs) do
    if not writ.state then
      index = index + 1
      excluded[writ.uid] = index > count or nil
    end
  end
  Changed(true)
end

function MasterWritsCompanion.Session.SetGroupsSelected(groups, selected)
  local excluded = MasterWritsCompanion.sv.session.excluded
  for _, group in ipairs(groups) do
    for _, writ in ipairs(group.writs) do
      if not writ.state then
        excluded[writ.uid] = not selected or nil
      end
    end
  end
  Changed(true)
end

function MasterWritsCompanion.Session.ExcludeGroups(groups)
  MasterWritsCompanion.Session.SetGroupsSelected(groups, false)
end

-- The handed-in figures are in the Stats table (from the session journal).
function MasterWritsCompanion.Session.Summary()
  return string.format(L.SESSION_SINCE, os.date("%d.%m %H:%M", MasterWritsCompanion.sv.session.started))
end

function MasterWritsCompanion.Session.ConfirmReset()
  MasterWritsCompanion.UI.WithDialogOnTop(function() ZO_Dialogs_ShowDialog("MASTERWRITSCOMPANION_RESET_SESSION") end)
end

ZO_Dialogs_RegisterCustomDialog("MASTERWRITSCOMPANION_RESET_SESSION", {
  title = { text = "MasterWrits" },
  mainText = { text = L.RESET_CONFIRM },
  buttons = {
    { text = SI_DIALOG_CONFIRM, callback = MasterWritsCompanion.Session.Reset },
    { text = SI_DIALOG_CANCEL },
  },
})
