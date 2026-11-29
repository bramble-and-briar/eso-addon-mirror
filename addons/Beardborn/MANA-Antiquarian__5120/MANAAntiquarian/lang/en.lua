-- MANA Antiquarian — English (default). Texts in the code are English; other languages translate them here.
MANAAntiquarian = MANAAntiquarian or {}
local MANAAntiquarian = MANAAntiquarian
MANAAntiquarian.STRINGS = MANAAntiquarian.STRINGS or {}
function MANAAntiquarian.T(text) return MANAAntiquarian.STRINGS[text] or text end
