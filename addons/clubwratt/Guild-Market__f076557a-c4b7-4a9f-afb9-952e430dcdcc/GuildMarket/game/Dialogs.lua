-- Dialogs: the game's own dialogs, as far as the add-on waits on them. Nothing of the add-on's is put over one of
-- the game's: what it has to say while one is up waits until the game says none is.
--
--   Dialogs.Clear(label, fn)   fn() now where no dialog of the game's is up (ZO_Dialogs_IsShowingDialog,
--                              libraries/zo_dialog/zo_dialog.lua:88-90); else once, as the game says its last dialog
--                              has gone (CALLBACK_MANAGER's "AllDialogsHidden", fired as a dialog is released and none
--                              is left showing, zo_dialog.lua:1027-1028). The listener is placed once, at the first
--                              wait; each fn runs under its label through Guard. Where the game has neither, fn() now
local GM = GuildMarket
local Guard = GM.Guard

local Dialogs = {}

local HIDDEN = "AllDialogsHidden"

local waiting, labels, count = {}, {}, 0
local placed = false

local function Hidden()
  local n = count
  count = 0
  for i = 1, n do
    local fn, label = waiting[i], labels[i]
    waiting[i], labels[i] = nil, nil
    Guard.Call(label, fn)
  end
end

function Dialogs.Clear(label, fn)
  local showing = rawget(_G, "ZO_Dialogs_IsShowingDialog")
  local manager = rawget(_G, "CALLBACK_MANAGER")
  if type(showing) ~= "function" or not showing() or manager == nil then
    return fn()
  end
  if not placed then
    placed = true
    manager:RegisterCallback(HIDDEN, Guard.Wrap("the game's dialogs all hidden", Hidden))
  end
  count = count + 1
  waiting[count], labels[count] = fn, label
end

GM.Dialogs = Dialogs
