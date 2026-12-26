-- Fury's DPS Toolset - the DPS Toolset window (/fdps): LibFury's window for every role (Page.lua there), with the two
-- sheets of your last test.

local DT = FurysDPSToolset
local LastRecord = DT.Test.LastRecord

local function HasRecord() return LastRecord() ~= nil end
local function Sheet(number)
    return function() DT.Sheets.Show(LastRecord(), number) end
end

LibFury.Roles.Page(DT, {
    card = function(card) return string.format(GetString(SI_FURYSDPSTOOLSET_N_DPS), DT.Theme.Num(zo_round(card.dps))) end,
    buttons = {
        { "test", "One", SI_FURYSDPSTOOLSET_SHEET_1_SHORT, SI_FURYSDPSTOOLSET_SHEET_1_TIP, 100, Sheet(1), HasRecord },
        { "test", "Two", SI_FURYSDPSTOOLSET_SHEET_2_SHORT, SI_FURYSDPSTOOLSET_SHEET_2_TIP, 100, Sheet(2), HasRecord },
    },
})
