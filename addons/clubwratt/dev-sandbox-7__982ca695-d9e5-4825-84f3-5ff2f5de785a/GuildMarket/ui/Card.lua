-- Card: the item card. A title, lines a feature worded, and the feature's buttons, on the add-on's own panel
-- over whatever screen is up (a trader's results, the inventory, the add-on's table). No dialog of the game's.
--
--   Card.Show({ title, text, lines, buttons, closed })   shows the card. lines is a list of texts, fourteen at
--                        most, each worded by the feature; buttons a list of { button, label, run }, where
--                        button is a word of Actions.BUTTONS and run() acts (it may call Card.Close() and ask
--                        a question). Back is always there and closes the card. closed(why) is called once:
--                        "back", "closed" (Card.Close), or "dropped" where the screen went from under it.
--                        Returns true where it was shown
--   Card.Close()         closes the card
local GM = GuildMarket
local Panel = GM.Panel

local Card = {}

local function Back()
  Panel.Close("back")
end

function Card.Show(card)
  local specs = { { button = "back", run = Back } }
  for i = 1, #(card.buttons or {}) do
    local button = card.buttons[i]
    specs[#specs + 1] = { button = button.button, name = button.label, run = button.run, shown = button.shown }
  end
  return Panel.Open({ title = card.title, text = card.text, lines = card.lines, buttons = specs, closed = card.closed })
end

function Card.Close()
  Panel.Close("closed")
end

GM.Card = Card
