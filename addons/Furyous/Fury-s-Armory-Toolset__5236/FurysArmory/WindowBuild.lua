-- Fury's Armory Toolset: how the window is made, and opening and closing it. See Window.lua.

local A = FurysArmory
local I = A.windowInner
local ROW_TYPE, ROW_H, GROUP_TYPE, GROUP_H, heads, buttons = I.ROW_TYPE, I.ROW_H, I.GROUP_TYPE, I.GROUP_H, I.heads, I.buttons
local COLUMNS, T, SetupRow, ShowPicked, SaveNew, SaveOver = I.COLUMNS, I.T, I.SetupRow, I.ShowPicked, I.SaveNew, I.SaveOver
local Rename, Delete = I.Rename, I.Delete

local fragment

local resize, sideW   -- the window can be resized (Voracity)

local function SetupGroup(row, data)
    A.ThemeRow(row, "FurysArmoryGroup")   -- ESO theme
    local name, hint, line = row:GetNamedChild("Name"), row:GetNamedChild("Hint"), row:GetNamedChild("Line")
    name:SetText(data.text)
    hint:SetText(data.hint)
    local color = data.current and T().GOOD or T().BLUE
    name:SetColor(color:UnpackRGBA())
    line:SetColor(color:UnpackRGBA())
    hint:SetColor((data.current and T().GOOD or T().MUTED):UnpackRGBA())
end

local BUTTONS = {
    { key = "Load", text = GetString(SI_FURYSARMORY_LOAD), kind = "main", fn = function() if I.picked then A.TryLoad(I.picked) end end,
      tip = GetString(SI_FURYSARMORY_PUTS_THE_PICKED_VARIATION_ON_SKILLS) },
    { key = "SaveNew", text = GetString(SI_FURYSARMORY_SAVE_NEW), fn = SaveNew,
      tip = GetString(SI_FURYSARMORY_SAVES_WHAT_YOU_HAVE_ON_NOW) },
    { key = "SaveOver", text = GetString(SI_FURYSARMORY_UPDATE_2), fn = SaveOver,
      tip = GetString(SI_FURYSARMORY_KEEPS_THE_CHANGES_YOU_MADE_TO) },
    { key = "Share", text = GetString(SI_FURYSARMORY_SHARE), fn = function()
        if I.picked and A.IsSharedId(I.picked) then
            A.UnshareVar(I.picked, function(id) I.picked = id ShowPicked() A.RefreshWindow() end)
        elseif I.picked then
            A.ShareVar(I.picked, function(id) I.picked = id ShowPicked() A.RefreshWindow() end)
        end
    end,
      tip = function()
          if I.picked and A.IsSharedId(I.picked) then
              return GetString(SI_FURYSARMORY_MOVES_THE_PICKED_SHARED_BUILD_BACK)
          end
          return GetString(SI_FURYSARMORY_MOVES_THE_PICKED_VARIATION_TO_SHARED)
      end },
    { key = "Rename", text = GetString(SI_FURYSARMORY_RENAME), fn = Rename,
      tip = GetString(SI_FURYSARMORY_GIVES_THE_PICKED_VARIATION_THE_NAME) },
    { key = "Delete", text = GetString(SI_LIBFURY_W_DELETE), kind = "danger", fn = Delete,
      tip = GetString(SI_FURYSARMORY_DELETES_THE_PICKED_VARIATION) },
    { key = "Bases", text = GetString(SI_FURYSARMORY_BASES), fn = function() A.ShowBases() end,
      tip = GetString(SI_FURYSARMORY_WHICH_BASES_CURSE_AND_MUNDUS_YOUR) },
    { key = "Undo", text = GetString(SI_FURYSARMORY_UNDO), fn = function() A.Undo() end,
      tip = GetString(SI_FURYSARMORY_PUTS_BACK_WHAT_YOU_HAD_ON) },
    { key = "Backup", text = GetString(SI_FURYSARMORY_BACK_UP_ARMORY), top = true, w = 132, fn = function() A.BackupArmory() end,
      tip = GetString(SI_FURYSARMORY_SAVES_A_WRITTEN_COPY_OF_EVERY) },
    { key = "FromArmory", text = GetString(SI_FURYSARMORY_FROM_ARMORY), top = true, w = 108,
        fn = function() A.ConfirmArmoryToVariations() end,
      tip = GetString(SI_FURYSARMORY_MAKES_ONE_VARIATION_FROM_EACH_ARMORY) },
    { key = "Copy", text = GetString(SI_FURYSARMORY_COPY_BACKUP), top = true, w = 108, fn = function() A.ShowCopy("latest") end,
      tip = GetString(SI_FURYSARMORY_SHOWS_YOUR_LATEST_ARMORY_BACKUP_IN) },
    -- ESO-Hub import and export
    { key = "Hub", text = GetString(SI_FURYSARMORY_ESO_HUB), arrow = true, top = true, w = 108,
        fn = function(self) A.HubMenu(buttons.Hub, A.Var(I.picked) or A.Var(A.Char().current)) end,
      tip = GetString(SI_FURYSARMORY_IMPORT_A_BUILD_FROM_ESO_HUB) },
}

-- A column heading (FurysArmoryHead in Window.xml, also on the Sets page): click sorts, hover shows its tip.
function A.HeadClicked(head)
    head.furySort()
end

function A.HeadEnter(head)
    T().ShowTip(head, head.furyTip)
end

function A.TipLabelEnter(label)
    if label.furyTip and label.furyTip ~= "" then T().ShowTip(label, label.furyTip) end
end

-- Building the window
local function MakeHeads()
    local parent = I.win:GetNamedChild("Heads")
    for _, col in ipairs(COLUMNS) do
        local b = WINDOW_MANAGER:CreateControlFromVirtual(parent:GetName() .. col.key, parent, "FurysArmoryHead")
        b:SetWidth(col.w)
        b:SetAnchor(LEFT, parent, LEFT, col.x, 0)
        b:SetHorizontalAlignment(col.right and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
        b.furyTip = col.tip .. GetString(SI_FURYSARMORY_CLICK_TO_SORT_CLICK_AGAIN_TO)
        b.furySort = function()
            local sv = A.SV()
            if sv.sort == col.key or (sv.sort == nil and col.key == "name") then
                sv.sort, sv.sortUp = col.key, sv.sortUp == false
            else
                sv.sort, sv.sortUp = col.key, true
            end
            A.RefreshWindow()
        end
        heads[col.key] = b
    end
end

local function MakeNameBox()
    I.nameBox = A.EditWindow.NameBox(I.win, { name = "FurysArmoryWindowName", width = 300, x = 16, y = 96, max = 40,
        hint = GetString(SI_FURYSARMORY_NAME_FOR_SAVE_NEW_OR_RENAME), tip = GetString(SI_FURYSARMORY_TYPE_A_NAME_THEN_PRESS_SAVE) })
end

-- Bottom row: the variation buttons. Top right, above the side panel: the armory buttons (nine buttons
-- in one row cut "Back up armory" short).
local function MakeButtons()
    local prev, prevTop
    for _, def in ipairs(BUTTONS) do
        -- The drop-down arrow is the game's own picture (the book font has no ▼)
        local b = T().Button("FurysArmoryWindowBtn" .. def.key, I.win, def.text .. (def.arrow and T().ARROW or ""),
            def.fn, def.tip, def.kind)
        if def.top then
            b:SetDimensions(def.w, 30)
            if prevTop then
                b:SetAnchor(LEFT, prevTop, RIGHT, 4, 0)
            else
                b:SetAnchor(TOPLEFT, I.win, TOPLEFT, 530, 96)
            end
            prevTop = b
        else
            b:SetDimensions(112, 30)
            if prev then
                b:SetAnchor(LEFT, prev, RIGHT, 8, 0)
            else
                b:SetAnchor(BOTTOMLEFT, I.win, BOTTOMLEFT, 16, -40)
            end
            prev = b
        end
        buttons[def.key] = b
    end
end

-- At the bank, a storage chest or the inventory the window can't open as its own scene (that would
-- close the bank), so it shows on top of that screen instead and closes with it. over = showing that
-- way. It keeps its own place there.
local OVER_SCENES = { "bank", "houseBank", "inventory" }
local over, sideWas = false, false

local function HostScene()
    for _, name in ipairs(OVER_SCENES) do
        if SCENE_MANAGER:IsShowing(name) then return name end
    end
end

local function Place()
    local spot = A.SV()[over and "spotOver" or "spot"]
    I.win:ClearAnchors()
    if spot then
        I.win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, spot.x, spot.y)
    elseif over then
        I.win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 30, 140)
    else
        I.win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
end

function A.WindowMoved()
    if I.open then
        A.SV()[over and "spotOver" or "spot"] = { x = zo_round(I.win:GetLeft()), y = zo_round(I.win:GetTop()) }
    end
end

local function Shown()
    I.open = true
    Place()
    resize:Fit()
    A.RefreshWindow()
    if I.pendingText then
        I.sideLabel:SetText(I.pendingText)
        I.sideIsPicked = false
        A.ClearSideExtras()
        I.pendingText = nil
    elseif not A.SetsPageOn() then
        ShowPicked()
    end
    A.RefreshSets()
end

local function Hidden()
    I.open = false
    T().HideTip()
    A.HideSetWindows()
end

-- again = true: the small side window comes back if it was showing before.
function A.CloseOver(again)
    if not over then return end
    over = false
    EVENT_MANAGER:UnregisterForUpdate(A.name .. "Over")
    I.win:SetHidden(true)
    Hidden()
    if again and sideWas then A.SideAgain() end
end

local function OpenOver()
    over = true
    sideWas = A.BankSideShowing()
    A.HideBankSide()
    I.win:SetHidden(false)
    Shown()
    EVENT_MANAGER:RegisterForUpdate(A.name .. "Over", 250, function()
        if not HostScene() then A.CloseOver() end
    end)
end

-- The window is built in steps, ahead of time, by LibFury.Prebuild (one step at a time while you stand
-- idle after login). Opening it before that runs the steps left. `built` means every step ran.
local buildSteps = {}
buildSteps[#buildSteps + 1] = function()
    I.win = FurysArmoryWindow
    T().Window(I.win)
    T().SetTitle(I.win, "Fury's Armory Toolset", A.version)
    -- The same title-bar Start here as every Fury addon.
    local start = T().StartButton(I.win, function() A.ShowWalkthrough() end,
        GetString(SI_FURYSARMORY_NEW_HERE_A_SHORT_GUIDE_BASE))
    local close = I.win:GetNamedChild("Close")
    T().CloseTip(close)
    -- The settings gear and the other Fury addons' icons in the title bar, like every Fury window.
    local gear = T().Gear(I.win, close, function() A.OpenSettings() end,
        GetString(SI_FURYSARMORY_OPENS_SETTINGS_ADDONS_FURY_S_ARMORY))
    T().TitleIcons(I.win, gear, start)
end
buildSteps[#buildSteps + 1] = function()
    I.list = I.win:GetNamedChild("List")
    ZO_ScrollList_AddDataType(I.list, ROW_TYPE, "FurysArmoryRow", ROW_H, SetupRow)
    ZO_ScrollList_AddDataType(I.list, GROUP_TYPE, "FurysArmoryGroup", GROUP_H, SetupGroup)
    ZO_ScrollList_EnableHighlight(I.list, "ZO_ThinListHighlight")

    local scroll = I.win:GetNamedChild("SideScroll")
    local child = scroll:GetNamedChild("ScrollChild")
    I.sideLabel = WINDOW_MANAGER:CreateControl("FurysArmoryWindowSideText", child, CT_LABEL)
    I.sideLabel:SetFont(T().FONT_SMALL)
    I.sideLabel:SetColor(T().TEXT:UnpackRGBA())
    I.sideLabel:SetAnchor(TOPLEFT, child, TOPLEFT, 0, 0)
    I.sideLabel:SetWidth(330)
    I.sideRest = WINDOW_MANAGER:CreateControl("FurysArmoryWindowSideRest", child, CT_LABEL)
    I.sideRest:SetFont(T().FONT_SMALL)
    I.sideRest:SetColor(T().TEXT:UnpackRGBA())
    I.sideRest:SetAnchor(TOPLEFT, I.sideLabel, BOTTOMLEFT, 0, 0)
    I.sideRest:SetWidth(330)
    I.scribedLink = WINDOW_MANAGER:CreateControl("FurysArmoryWindowScribedLink", child, CT_LABEL)
    I.scribedLink:SetFont(T().FONT_SMALL)
    I.scribedLink:SetColor(T().VIOLET:UnpackRGBA())
    I.scribedLink:SetAnchor(TOPLEFT, I.sideRest, BOTTOMLEFT, 0, 8)
    I.scribedLink:SetWidth(330)
    I.scribedLink:SetDrawLayer(DL_CONTROLS)   -- above the scroll area, so it takes the mouse
    I.scribedLink:SetMouseEnabled(true)
    I.scribedLink:SetHidden(true)
    I.scribedLink:SetHandler("OnMouseEnter", function(self) self:SetColor(T().TEXT:UnpackRGBA()) end)
    I.scribedLink:SetHandler("OnMouseExit", function(self) self:SetColor(T().VIOLET:UnpackRGBA()) end)
    I.scribedLink:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
            I.allScribed = not I.allScribed
            ShowPicked()
        end
    end)
end
buildSteps[#buildSteps + 1] = function()
    -- Icons or Text; inside the side panel's top right corner
    I.viewDrop = T().DropDown("FurysArmoryWindowView", I.win)
    I.viewDrop:SetHeight(30)
    I.viewDrop:SetAnchor(TOPRIGHT, I.win:GetNamedChild("Side"), TOPRIGHT, -8, 7)
    I.viewDrop:SetHidden(true)
    I.nearDrop = T().DropDown("FurysArmoryWindowNear", I.win)   -- top left, across from View
    I.nearDrop:SetHeight(30)
    I.nearDrop:SetAnchor(TOPLEFT, I.win:GetNamedChild("Side"), TOPLEFT, 8, 7)
    I.nearDrop:SetHidden(true)
    I.roleDrop = T().DropDown("FurysArmoryWindowRole", I.win)
    I.roleDrop:SetHeight(30)
    I.roleDrop:SetAnchor(BOTTOMLEFT, I.win:GetNamedChild("Side"), BOTTOMLEFT, 8, -7)
    I.roleDrop:SetHidden(true)
    I.keepDrop = T().DropDown("FurysArmoryWindowKeep", I.win)
    I.keepDrop:SetHeight(30)
    I.keepDrop:SetAnchor(LEFT, I.roleDrop, RIGHT, 8, 0)
    I.keepDrop:SetHidden(true)
    I.setsBtn = T().Button("FurysArmoryWindowVarSets", I.win, GetString(SI_FURYSARMORY_GEAR_SETS_2), function() A.ShowVarSets(I.picked) end,
        GetString(SI_FURYSARMORY_THIS_VARIATION_S_GEAR_SETS_SET))
    I.setsBtn:SetDimensions(130, 30)
    I.setsBtn:SetAnchor(BOTTOMLEFT, I.win:GetNamedChild("Side"), BOTTOMLEFT, 8, -43)
    I.setsBtn:SetHidden(true)
    -- Makes the sets you have on (tagged with your role) and gives them to the variation
    I.wornBtn = T().Button("FurysArmoryWindowVarWorn", I.win, GetString(SI_FURYSARMORY_FROM_WHAT_I_WEAR), function()
            local var = A.Var(I.picked)
            if not var then return end
            local list, made, found = A.SetsFromWorn()
            if #list == 0 then A.Msg(GetString(SI_FURYSARMORY_NONE_OF_THE_GEAR_YOU_HAVE)) return end
            var.sets = list
            A.Msg(zo_strformat(GetString(SI_FURYSARMORY_GEAR_SET_S_FROM_WHAT_YOU), var.name, #list, made, found))
            A.LockSaved(true)
            A.RefreshMarks()
            A.RefreshSets()
            ShowPicked()
        end,
        GetString(SI_FURYSARMORY_MAKES_A_GEAR_SET_FOR_EVERY))
    I.wornBtn:SetDimensions(160, 30)
    I.wornBtn:SetAnchor(LEFT, I.setsBtn, RIGHT, 8, 0)
    I.wornBtn:SetHidden(true)
end
buildSteps[#buildSteps + 1] = function()
    MakeHeads()
    MakeNameBox()
    I.search = T().SearchBox("FurysArmoryWindowSearch", I.win, 192, GetString(SI_LIBFURY_W_SEARCH), function() A.RefreshWindow() end,
        GetString(SI_FURYSARMORY_TYPE_PART_OF_A_VARIATION_S))
    I.search:SetAnchor(TOPLEFT, I.win, TOPLEFT, 330, 96)
end
buildSteps[#buildSteps + 1] = function()
    MakeButtons()
end
buildSteps[#buildSteps + 1] = function()
    A.BuildSetsPage(I.win)   -- the Gear sets tab
end
buildSteps[#buildSteps + 1] = function()
    T().SkinAll(I.win)
    -- Any edge or corner drags it bigger, like the small window. The lists keep their width and get
    -- taller; the side panel (build details) takes the extra width. Today's size is the smallest. The
    -- size is kept.
    ZO_ScrollList_AddCommitOnHeightChange(I.list)
    resize = T().Resizable(I.win, {
        minW = 1010, minH = 640,
        get = function() return A.SV().winSize end,
        save = function(w, h) A.SV().winSize = { w = w, h = h } end,
        moved = function() A.WindowMoved() end,
        onSize = function()
            local w = zo_floor(I.win:GetNamedChild("Side"):GetWidth()) - 36
            if w == sideW then return end
            sideW = w
            I.sideLabel:SetWidth(w)
            I.sideRest:SetWidth(w)
            I.scribedLink:SetWidth(w)
            A.SetIconsWidth(w)
            if I.open and I.sideIsPicked and not A.SetsPageOn() then ShowPicked() end
        end,
    })

    fragment = ZO_SimpleSceneFragment:New(I.win)
    fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            Shown()
        elseif newState == SCENE_FRAGMENT_HIDDEN then
            Hidden()
        end
    end)
    local scene = ZO_Scene:New(A.SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    scene:AddFragment(fragment)
end
for _, step in ipairs(A.IconSteps()) do buildSteps[#buildSteps + 1] = step end
-- The window was put in the made-ahead line while the file loaded, so it was built after every login
-- even with the Armory Toolset turned off.
local finishBuild
function A.PrebuildWindow()
    if not finishBuild then finishBuild = LibFury.Prebuild(buildSteps, "FurysArmory.window") end
end

local function Build()
    if I.built then return end
    A.PrebuildWindow()
    finishBuild()
    I.built = true
end

-- Closes the window, wherever it shows (before the game's own pop-ups).
function A.CloseWindow()
    if not I.built then return end
    if over then
        A.CloseOver(true)
    elseif SCENE_MANAGER:IsShowing(A.SCENE) then
        SCENE_MANAGER:Hide(A.SCENE)
    end
end

-- Closes the main window for the guide that opens in its place, and keeps the mouse cursor
-- when the main window had it.
function A.CloseWindowKeepMouse()
    if not I.built then return end
    local had = over or SCENE_MANAGER:IsShowing(A.SCENE)
    A.CloseWindow()
    if had then
        zo_callLater(function()
            if not SCENE_MANAGER:IsInUIMode() then SCENE_MANAGER:SetInUIMode(true) end
        end, 300)
    end
end

-- Closes the main window for a load and hands the controls back, so you can walk and use the armory.
-- At a bank or in a game menu that screen stays. The cursor key brings the cursor for the checklist.
function A.CloseWindowFree()
    A.CloseWindow()
    zo_callLater(function()
        if SCENE_MANAGER:IsShowing("hudui") and not ZO_Dialogs_IsShowingDialog() then
            SCENE_MANAGER:SetInUIMode(false)
        end
    end, 300)
end

function A.ConfirmArmoryToVariations()
    T().Confirm(GetString(SI_FURYSARMORY_FROM_ARMORY),
        zo_strformat(GetString(SI_FURYSARMORY_MAKE_A_VARIATION_FROM_EACH_OF), GetNumUnlockedArmoryBuilds()),
        GetString(SI_FURYSARMORY_MAKE_THEM), function() A.ArmoryToVariations() end)
end

function A.ToggleWindow()
    Build()
    if over then
        A.CloseOver(true)
    elseif SCENE_MANAGER:IsShowing(A.SCENE) then
        SCENE_MANAGER:Hide(A.SCENE)
    elseif HostScene() then
        OpenOver()
    else
        SCENE_MANAGER:Show(A.SCENE)
    end
    A.OfferSetup()   -- the first time only, offers Set up my bases
end
