-- Fury's Quality of Life - House editor, Helpers tab: your assistants and storage chests, set up in
-- front of you with one button.

local QOL = FurysQualityOfLife
local HE = QOL.HE
local U = HE.UI
local G = GetString
local S = QOL.SV
local Btn, Row, Start, Status = U.Btn, U.Row, U.Start, U.Status

local NAME = U.NAME

-- Helpers tab
local function FillHelpers()
    local tab = U.win.tabs.helpers
    local assistants, storage = HE.FindHelpers()
    local lines = { zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_FOUND), #assistants, #storage) }
    for _, id in ipairs(assistants) do lines[#lines + 1] = "  " .. HE.Name(id) end
    for _, id in ipairs(storage) do lines[#lines + 1] = "  " .. HE.Name(id) end
    local kinds = {}
    for _, name in pairs(S().heHelperKinds or {}) do kinds[#kinds + 1] = name end
    table.sort(kinds)
    if #kinds > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_KINDS), table.concat(kinds, ", "))
    end
    tab.list:SetText(table.concat(lines, "\n"))
end

local function SetUp()
    local moves = HE.HelperMoves()
    if #moves == 0 then
        Status(G(SI_FURYSQUALITYOFLIFE_HE_NO_HELPERS))
        return
    end
    Start(moves, true)
end

local function AddHelper(id)
    local name = HE.AddHelperKind(id)
    if name then Status(zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_HELPER_ADDED), name)) end
    FillHelpers()
end

function U.makers.helpers(tab)
    local T = QOL.Theme
    local p = tab.control
    U.WideLabel(NAME .. "HelpIntro", p, 0, T.FONT_BODY, T.SUB, G(SI_FURYSQUALITYOFLIFE_HE_HELPERS_INTRO))
    local setUp = Btn(NAME .. "HelpGo", p, G(SI_FURYSQUALITYOFLIFE_HE_SET_UP), G(SI_FURYSQUALITYOFLIFE_HE_SET_UP_TIP), SetUp)
    local add = Btn(NAME .. "HelpAdd", p, G(SI_FURYSQUALITYOFLIFE_HE_ADD_HELPER), G(SI_FURYSQUALITYOFLIFE_HE_ADD_HELPER_TIP),
        function() U.WithTarget(AddHelper) end)
    local forget = Btn(NAME .. "HelpForget", p, G(SI_FURYSQUALITYOFLIFE_HE_FORGET), G(SI_FURYSQUALITYOFLIFE_HE_FORGET_TIP), function()
        HE.ForgetHelperKinds()
        FillHelpers()
    end)
    Row(p, 0, 110, setUp, add, forget)
    tab.list = U.ScrollText(NAME .. "Help", p, 152, T.FONT_BODY, T.TEXT)
    tab.Fill = FillHelpers
end
