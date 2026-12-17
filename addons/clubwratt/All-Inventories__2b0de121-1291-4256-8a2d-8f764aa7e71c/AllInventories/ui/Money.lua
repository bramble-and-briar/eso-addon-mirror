-- Money: the account's currencies in words, for the screen's CURRENCIES row. A currency a character holds is summed
-- over the bank and every character (the played one's amount and the others' as last saved); one the account holds
-- is the game's own figure.
--
--   Money.Text() -> characters, account   two blocks of lines; "" for a block with nothing in it
local AI = AllInventories
local Currencies, Names = AI.Currencies, AI.Names

local Money = {}

local ids, lines, shared = {}, {}, {}

local function OfCharacters(currencyType, n)
  local banked = Currencies.Banked(currencyType)
  local total, first = banked, #lines + 1
  lines[first] = ""
  if banked > 0 then
    lines[#lines + 1] = "    Bank  " .. Currencies.Amount(banked)
  end
  for i = 1, n do
    local amount = AI.Currency(ids[i], currencyType) or 0
    if amount > 0 then
      total = total + amount
      lines[#lines + 1] = "    " .. (Names.Character(ids[i]) or "?") .. "  " .. Currencies.Amount(amount)
    end
  end
  if total > 0 then
    lines[first] = Currencies.Name(currencyType) .. "  " .. Currencies.Amount(total)
  else
    lines[first] = nil
  end
end

function Money.Text()
  for i = #lines, 1, -1 do
    lines[i] = nil
  end
  for i = #shared, 1, -1 do
    shared[i] = nil
  end
  local n = Names.Characters(ids)
  for currencyType = Currencies.FIRST, Currencies.LAST do
    if Currencies.Valid(currencyType) then
      if Currencies.OfCharacter(currencyType) then
        OfCharacters(currencyType, n)
      else
        local amount = Currencies.Account(currencyType)
        if amount > 0 then
          shared[#shared + 1] = Currencies.Name(currencyType) .. "  " .. Currencies.Amount(amount)
        end
      end
    end
  end
  return table.concat(lines, "\n"), table.concat(shared, "\n")
end

AI.Money = Money
