-- SavedChoices: hands the saved choices to the screens. Every choice a player makes on a screen (a tab, a sort,
-- a tick) is kept by ui/Choices by name, in the table it was handed. As this file runs it hands Choices a table of
-- its own; as the facts open (capture/Start's "facts opened") the choices saved before are put into that table,
-- where the session has not made the same choice since, and the table becomes the saved tree's `choices`. So from
-- the open on, every choice is written into the saved tree as it is made, and one made before the open is kept
-- too. Where the saved tree could not be read the table stays the session's, and the tree is left as it is.
--
-- (Handing the table over at the open with Choices.Bind(root.choices) would do the same; it is handed over first
-- here so that a binding made between the files and the load, as the screens' test world makes its own, holds.)
local GM = GuildMarket
local Signal = GM.Signal
local Start = GM.Start
local Saved = GM.Saved
local Choices = GM.Choices

local SavedChoices = {}

local live = {}
Choices.Bind(live)

Signal.On(Start.OPENED, function(opened)
  local root = Saved.Root()
  if not opened or not root then
    return
  end
  if type(root.choices) == "table" then
    for screen, names in pairs(root.choices) do
      if type(names) == "table" then
        local into = live[screen]
        if type(into) ~= "table" then
          into = {}
          live[screen] = into
        end
        for name, value in pairs(names) do
          if into[name] == nil then
            into[name] = value
          end
        end
      end
    end
  end
  root.choices = live
end)

GM.SavedChoices = SavedChoices
