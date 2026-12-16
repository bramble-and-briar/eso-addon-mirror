-- Policy: what the console had to say (design section 12), one named value for each answer that code here reads.
-- An answer flips its value; no structure changes with it.
--
--   Policy.BANK_SAVED            false: the bank is readable away from a banker (export 108, `facts F1 bank: size
--                                240, filled 208`, read inside a house; every load's arrival line since), so it is a
--                                live mirror kept out of the saved data; true makes it a saved place, frozen away
--                                from a banker (read by Store.OpenLive)
local AI = AllInventories

AI.Policy = {
  BANK_SAVED = false,
}
