-- Fury's Armory Toolset: the side window at the bank.
local A = FurysArmory
local G = LibFury.Gear

local added = false

function A.BankSideOn() return A.IsOn() and G.Opts().side == true end
function A.BagSideOn() return A.IsOn() and G.Opts().bagSide == true end

-- The variations, as a list of the side window: under their base, yours first.
local function VarRows(items)
    local rows = {}
    local live = A.Capture()
    local c = A.Char()
    for id, var in pairs(c.vars) do
        local where, on = G.Where(A.VarSnap(var).gear or {}, items)
        local mine = A.SameBase(var.snap, live)
        local base = A.BaseText(var.snap)
        rows[#rows + 1] = { id = id, name = var.name, where = where, on = on and id == c.current, first = mine,
                            heading = mine and zo_strformat(GetString(SI_FURYSARMORY_YOUR_BASE_NOW_3), base) or base }
    end
    return rows
end

local function VarGear(id)
    local var = A.Char().vars[id]
    if not var then return {} end
    return A.VarSnap(var).gear or {}, var.name
end

local function VarDetail(id)
    local var = A.Char().vars[id]
    return var and zo_strformat(GetString(SI_FURYSARMORY_BASE_4), A.BaseText(var.snap)) or ""
end

-- A set deleted anywhere leaves this character's and the shared variations too.
local function DropSet(id)
    local function Drop(list)
        for i = #(list or {}), 1, -1 do
            if list[i] == id then table.remove(list, i) end
        end
    end
    for _, var in pairs(A.Char().vars) do Drop(var.sets) end
    for _, var in pairs(A.Shared().vars) do Drop(var.sets) end
end

-- Once, the first time: the switches this addon kept move to LibFury (the side window at the bank
-- was on with Gear storage unless you turned it off; the inventory one was off unless you ticked it).
local function MoveSwitches()
    local sv = A.SV()
    if sv.sideMoved then return end
    sv.sideMoved = true
    local o = G.Opts()
    if o.side == nil and A.StorageOn() and A.Storage().side ~= false then o.side = true end
    if o.bagSide == nil and sv.sideBag == true then o.bagSide = true end
end

-- Once: the place, size and list pick of the side window, kept by this addon before the window moved
-- to LibFury. What you set in the new window since then wins.
local function MovePlace()
    local sv = A.SV()
    if sv.sidePlaceMoved then return end
    sv.sidePlaceMoved = true
    local o = G.Opts()
    o.spot = o.spot or sv.sideSpot
    o.bagSpot = o.bagSpot or sv.sideBagSpot
    o.size = o.size or sv.sideSize
    o.show = o.show or sv.sideShow
end

local function AddHost()
    if added then return end
    added = true
    G.Store(A.SV())   -- the sets and groups kept here before move to LibFury once; this copy stays
    G.SeedChests(A.Storage().chests)
    MoveSwitches()
    MovePlace()
    G:AddHost({
        name = "Fury's Armory Toolset",
        T = A.Theme,
        active = function() return A.IsOn() end,
        chat = function(text) A.Msg(text) end,
        wear = function(kind, id)
            if kind == "groups" then A.WearGroup(id) else A.WearSet(id) end
        end,
        busy = function() return A.IsLoading() end,
        full = { text = GetString(SI_FURYSARMORY_FULL_WINDOW), tip = GetString(SI_FURYSARMORY_OPENS_THE_WHOLE_FURY_S_ARMORY),
                 fn = function() A.ToggleWindow() end },
        shows = { { id = "vars", label = GetString(SI_FURYSARMORY_VARIATIONS_2), rows = VarRows, gear = VarGear,
                    detail = VarDetail, act = function(id) A.TryLoad(id) end, actText = GetString(SI_FURYSARMORY_LOAD) } },
        dropSet = DropSet,
        changed = function() A.RefreshSets() end,
    })
end

function A.RefreshBankSide() G.RefreshSide() end

function A.ShowBankSide()
    if A.BankSideOn() and #G.OpenBags() > 0 then G.ShowSide("bank") end
end

function A.HideBankSide(where) G.HideSide(where) end

function A.BankSideShowing() return G.SideShowing() end

-- After the full window closes: the side window comes back where it was.
function A.SideAgain()
    if #G.OpenBags() > 0 then
        A.ShowBankSide()
    elseif A.BagSideOn() and SCENE_MANAGER:IsShowing("inventory") then
        G.ShowSide("bag")
    end
end

-- Called whenever this addon is turned on or off (A.Listen) and by the switches.
function A.BagSideListen()
    AddHost()
    G:HostChanged()
end

-- The load checklist's tick box, on the line above its buttons: move bank gear without asking, or ask first
function A.MakeBankTick(win)
    local T = A.Theme
    local tip = GetString(SI_FURYSARMORY_BANK_NO_ASK_TIP)
    local tick = WINDOW_MANAGER:CreateControlFromVirtual(win:GetName() .. "BankTick", win, "ZO_CheckButton")
    tick:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 18, -52)
    ZO_CheckButton_SetToggleFunction(tick, function(_, checked) A.SetAskAtBank(not checked) end)
    local label = WINDOW_MANAGER:CreateControl(win:GetName() .. "BankTickText", tick, CT_LABEL)
    label:SetFont(T.FONT_SMALL)
    label:SetColor(T.TEXT:UnpackRGBA())
    label:SetText(GetString(SI_FURYSARMORY_BANK_NO_ASK))
    label:SetAnchor(LEFT, tick, RIGHT, 6, 0)
    label:SetMouseEnabled(true)
    label:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside then ZO_CheckButton_OnClicked(tick, button) end
    end)
    T.Tip(tick, tip)
    T.Tip(label, tip)
    tick.text = label
    return tick
end
