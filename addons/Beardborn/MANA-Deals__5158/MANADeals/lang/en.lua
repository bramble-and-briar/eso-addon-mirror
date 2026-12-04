-- MANA Deals — English (default). Texts in the code are English; other languages translate them here.
MANADeals = MANADeals or {}
local MANADeals = MANADeals
MANADeals.STRINGS = MANADeals.STRINGS or {}
function MANADeals.T(text) return MANADeals.STRINGS[text] or text end
function MANADeals.LOTS(n) return n .. (n == 1 and " deal" or " deals") end
