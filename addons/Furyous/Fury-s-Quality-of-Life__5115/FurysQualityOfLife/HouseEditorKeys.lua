-- Fury's Quality of Life - House editor, switching it on and off: the house you are in, the game's
-- housing editor, the side panel button, the command and the keys.

local QOL = FurysQualityOfLife
local HE = QOL.HE
local U = HE.UI
local Text = GetString
local S = QOL.SV
local Say = U.Say

local NAME = U.NAME

local zoneOn = false    -- the feature is on: a change of zone is watched
local houseKey          -- the house the editor is on for

-- The window opens and hides with your screens and with the housing editor.
local function OnScene(_, _, newState)
    if newState == SCENE_SHOWN then U.UpdateShown() end
end

local function OnEditorMode(_, oldMode, newMode)
    if newMode ~= HOUSING_EDITOR_MODE_DISABLED then HE.Watch(true) end
    if S().heWithEditor == false then return end
    if oldMode == HOUSING_EDITOR_MODE_DISABLED and newMode ~= HOUSING_EDITOR_MODE_DISABLED and not U.wanted then
        if not S().heStrip then U.MakeWindow() end
        U.wanted, U.autoOpened = true, true
    elseif newMode == HOUSING_EDITOR_MODE_DISABLED and U.autoOpened then
        U.wanted, U.autoOpened = false, false
    end
    U.UpdateShown()
end

local function OnPlaced(_, id)
    U.lastPlaced = id
end

local function House(on)
    if on == U.houseOn then return end
    U.houseOn = on
    local E = EVENT_MANAGER
    if on then
        E:RegisterForEvent(NAME, EVENT_HOUSING_EDITOR_MODE_CHANGED, OnEditorMode)
        E:RegisterForEvent(NAME, EVENT_HOUSING_FURNITURE_PLACED, OnPlaced)
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", OnScene)
    else
        E:UnregisterForEvent(NAME, EVENT_HOUSING_EDITOR_MODE_CHANGED)
        E:UnregisterForEvent(NAME, EVENT_HOUSING_FURNITURE_PLACED)
        SCENE_MANAGER:UnregisterCallback("SceneStateChanged", OnScene)
        HE.Forget()
        HE.Marks.Reset()
        U.item, U.lastPlaced = nil, nil
        U.wanted, U.autoOpened = false, false
    end
    U.UpdateShown()
end

-- Going straight from one house to another kept the first house's group, undo history, watch list and
-- marks, because the editor was "on" both times. A change of house turns it off and on again.
local function CheckHouse()
    local key = S().houseEditor and HE.CanEdit() and HE.HouseKey() or nil
    if key ~= houseKey then
        House(false)
        houseKey = key
    end
    House(key ~= nil)
end

function QOL.RefreshHouseEditor()
    local on = S().houseEditor == true
    if on ~= zoneOn then
        zoneOn = on
        if on then
            EVENT_MANAGER:RegisterForEvent(NAME .. "Zone", EVENT_PLAYER_ACTIVATED, CheckHouse)
        else
            EVENT_MANAGER:UnregisterForEvent(NAME .. "Zone", EVENT_PLAYER_ACTIVATED)
        end
    end
    CheckHouse()
end

-- The side panel button shows in houses you own.
function QOL.HouseEditorButtonShown()
    return S().houseEditor == true and GetCurrentZoneHouseId() ~= 0 and IsOwnerOfCurrentHouse()
end

function QOL.ToggleHouseEditor()
    local sv = S()
    if not sv.houseEditor then
        sv.houseEditor = true
        QOL.Msg(Text(SI_FURYSQUALITYOFLIFE_HE_TURNED_ON_BY_KEY))
        QOL.RefreshHouseEditor()
    end
    if not HE.CanEdit() then
        QOL.Msg(Text(SI_FURYSQUALITYOFLIFE_HE_NOT_HERE))
        return
    end
    HE.Watch(true)
    if not S().heStrip then U.MakeWindow() end
    U.wanted = not U.wanted
    U.autoOpened = false
    U.UpdateShown()
    if U.wanted and U.Showing() then SetGameCameraUIMode(true) end
end

-- Keys (Controls > Housing Editor > Fury's Quality of Life): they work in the housing editor,
-- with or without a House editor window on screen.
local function Ready()
    if not S().houseEditor then
        QOL.Msg(Text(SI_FURYSQUALITYOFLIFE_HE_KEY_OFF))
        return false
    end
    if not U.houseOn then
        QOL.Msg(Text(SI_FURYSQUALITYOFLIFE_HE_NOT_HERE))
        return false
    end
    HE.Watch(true)
    return true
end

-- The item you look at joins the group, or leaves it when it is in. It is also the Item tab's item.
function QOL.HouseEditorPick()
    if not Ready() then return end
    local id = HE.Target()
    if not id then
        Say(Text(SI_FURYSQUALITYOFLIFE_HE_LOOK_FIRST))
        return
    end
    local name = HE.Name(id)
    if HE.InGroup(id) then
        HE.Remove(id)
        if U.item and AreId64sEqual(U.item, id) then U.item = nil end
        HE.Marks.Focus(U.item)
        Say(zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_KEY_UNPICKED), name, #HE.group))
    else
        HE.Add(id)
        U.item = id
        HE.Marks.Focus(id)
        Say(zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_KEY_PICKED), name, #HE.group))
    end
    U.Fill()
end

function QOL.HouseEditorSnap()
    if not Ready() then return end
    U.Snap(HE.Target() or U.item)
end

function QOL.HouseEditorUndo()
    if not Ready() then return end
    if not HE.Undo(U.Done) then Say(Text(SI_FURYSQUALITYOFLIFE_HE_NOTHING)) end
end

function QOL.HouseEditorNudge(right, forward, up, turn)
    if not Ready() then return end
    U.NudgeByKey(right, forward, up, turn)
end

function QOL.InitHouseEditor()
    QOL.Theme.Slash(function() QOL.ToggleHouseEditor() end, "/fhouseeditor")
    QOL.RefreshHouseEditor()
end
