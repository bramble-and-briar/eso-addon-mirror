local L = LibUser562
if not (L and L.IsSupported()) then return end
L.parts = L.parts or {}
L.parts.window = L.parts.window or {}
local P = L.parts.window
local S = P.S
local CATEGORY_TEMPLATE = P.CATEGORY_TEMPLATE
local ROW_TEMPLATE = P.ROW_TEMPLATE
local PANE_CATEGORIES = P.PANE_CATEGORIES
local PANE_SETTINGS = P.PANE_SETTINGS
local CATEGORY_ROW_HEIGHT = P.CATEGORY_ROW_HEIGHT
local SETTING_ROW_HEIGHT = P.SETTING_ROW_HEIGHT
local ROW_GAP = P.ROW_GAP
local REFRESH_UPDATE_NAME = P.REFRESH_UPDATE_NAME
local FRAME_WIDTH = P.FRAME_WIDTH
local FRAME_TOP = P.FRAME_TOP
local FRAME_SIDE_MARGIN = P.FRAME_SIDE_MARGIN
local FRAME_FOOTER_GAP = P.FRAME_FOOTER_GAP
local PANE_TOP = P.PANE_TOP
local PANE_MIN_HEIGHT = P.PANE_MIN_HEIGHT
local LIST_INSET = P.LIST_INSET
local SUPPORTED = P.SUPPORTED
local RefreshAccent = P.RefreshAccent
local Resolve = P.Resolve
local IsDisabled = P.IsDisabled
local SetReleasable = P.SetReleasable
local ReleaseTexture = P.ReleaseTexture
local FixedList = P.FixedList
local RowParts = P.RowParts
local SettingRowSetup = P.SettingRowSetup
local CategoryParts = P.CategoryParts
local CategoryRowSetup = P.CategoryRowSetup
local HideItemTip = P.HideItemTip
local RegisterSelectDialog = P.RegisterSelectDialog
local RegisterChecklistDialog = P.RegisterChecklistDialog
local RegisterTextDialog = P.RegisterTextDialog
local RegisterDefaultsDialog = P.RegisterDefaultsDialog
local RegisterConfirmDialog = P.RegisterConfirmDialog

--------------------------------------------------
-- Last Page
--------------------------------------------------
local function LastPageStore()
    local menu = S.menu
    if not menu or Resolve(menu.rememberPage) ~= true then return nil end
    local store = Resolve(menu.lastPage)
    if type(store) ~= "table" then return nil end
    return store
end

function S.SaveLastPage()
    local store = LastPageStore()
    if not store or not S.settingsList then return end
    store.cat = S.categoryIndex
    store.pane = S.pane
    local rows = store.rows
    if type(rows) ~= "table" then
        rows = {}
        store.rows = rows
    end
    for i = #rows, 1, -1 do rows[i] = nil end
    local depth = #S.stack
    for i = 1, depth - 1 do
        rows[i] = S.stack[i].index or 1
    end
    if depth > 0 then
        rows[depth] = S.settingsList:GetSelectedIndex()
    end
end

function S.RestoreLastPage()
    local store = LastPageStore()
    if not store then return false end
    local cat = tonumber(store.cat)
    if not cat or cat < 1 or cat > #S.categories then return false end
    if cat ~= S.categoryIndex then
        S.categoryIndex = cat
        S.BuildCategories()
    end
    local rows = type(store.rows) == "table" and store.rows or {}
    local depth = #rows
    for level = 1, depth - 1 do
        local page = S.CurrentPage()
        local entry = S.PageEntries(page)[tonumber(rows[level]) or 0]
        local opt = entry and entry.libOption
        if not (opt and opt.type == "submenu" and not IsDisabled(opt)) then break end
        page.index = rows[level]
        S.stack[#S.stack + 1] = { option = opt, index = 1 }
    end
    local top = S.CurrentPage()
    if top and #S.stack == depth then
        top.index = tonumber(rows[depth]) or 1
    end
    S.BuildSettings()
    return store.pane == PANE_SETTINGS and S.settingsList:GetNumItems() > 0
end

--------------------------------------------------
-- Scene
--------------------------------------------------
function S.IsShowing()
    local panel = S.panel
    return panel ~= nil and panel.scene ~= nil and panel.scene:IsShowing()
end

function S.Activate(panel)
    S.panel = panel
    S.menu = panel.menu
    S.categories = panel.categories
    S.categoryIndex = panel.categoryIndex or 1
end

function S.BuildCategories()
    local list = S.categoryList
    list:Clear()
    for i = 1, #S.categories do
        local data = S.categoryEntries[i]
        if not data then
            data = { libOption = S.categories[i], libIndex = i }
            S.categoryEntries[i] = data
        end
        list:AddEntry(data)
    end
    local wanted = S.categoryIndex
    list:Commit()
    if wanted < 1 or wanted > #S.categories then wanted = 1 end
    if #S.categories > 0 then
        list:SetSelectedIndexWithoutAnimation(wanted)
    end
    S.ResetToCategory(wanted)
end

function S.OnShowing()
    RefreshAccent()
    S.pane = PANE_CATEGORIES
    S.waitRelease = false
    S.InvalidateAll()
    S.UpdateFonts()
    S.UpdateOpacity()
    S.ApplyLayout()
    S.RefreshHeader()
    S.RefreshPaneVisuals()
    S.RaisePreviews(true)
    S.settingsList:Deactivate()
    S.BuildCategories()
    if S.RestoreLastPage() then
        S.pane = PANE_SETTINGS
        S.RefreshPaneVisuals()
        S.settingsList:Activate()
    else
        S.categoryList:Activate()
    end
    S.ActivateInput()
    if not S.keybindsAdded then
        S.activeKeybinds = S.PanelKeybinds(S.panel)
        KEYBIND_STRIP:AddKeybindButtonGroup(S.activeKeybinds)
        S.keybindsAdded = true
        ZO_ClearTable(S.keybindState)
    end
    S.RefreshAll()
end

function S.OnHidden()
    S.SaveLastPage()
    if S.panel then S.panel.categoryIndex = S.categoryIndex end
    if S.categoryList then S.categoryList:Deactivate() end
    if S.settingsList then S.settingsList:Deactivate() end
    S.DeactivateInput()
    if S.keybindsAdded then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(S.activeKeybinds)
        S.keybindsAdded = false
    end
    S.RaisePreviews(false)
    if S.refreshPending then
        EVENT_MANAGER:UnregisterForUpdate(REFRESH_UPDATE_NAME)
        S.refreshPending = false
    end
    S.ReleaseData()
end

local function ReleaseSettingRow(row)
    local parts = row.libParts
    if not parts then return end
    ReleaseTexture(parts.icon)
    ReleaseTexture(parts.preview)
    row.libIconShown = nil
end

local function ReleaseCategoryRow(row)
    ReleaseTexture(CategoryParts(row).icon)
end

function S.ReleaseData()
    S.detailsOption = nil
    HideItemTip()
    if S.categoryList then S.categoryList:Release(ReleaseCategoryRow) end
    if S.settingsList then S.settingsList:Release(ReleaseSettingRow) end
    ReleaseTexture(LibUser562_WindowRootFrameDetailsPreview)
    LibUser562_WindowRootFrameDetailsSample:SetText("")
    LibUser562_WindowRootFrameDetailsSample:SetHidden(true)
    if S.barParts then
        ReleaseTexture(S.barParts.icon)
        S.barParts.left:SetText("")
        S.barParts.right:SetText("")
        S.barParts.bar:SetHidden(true)
    end
    LibUser562_WindowRootFrameDetailsName:SetText("")
    LibUser562_WindowRootFrameDetailsNumber:SetText("")
    LibUser562_WindowRootFrameDetailsNumber:SetHidden(true)
    LibUser562_WindowRootFrameDetailsBody:SetText("")
    S.bodyScrollOption = nil
    for i = #S.stack, 1, -1 do S.stack[i] = nil end
    ZO_ClearTable(S.pageEntries)
    ZO_ClearTable(S.rootPages)
    ZO_ClearTable(S.categoryEntries)
    ZO_ClearTable(S.keybindState)
end

function S.ApplyLayout()
    local frame = LibUser562_WindowRootFrame
    local rootW, rootH = GuiRoot:GetDimensions()
    if type(rootW) ~= "number" or rootW <= 0 then rootW = 1920 end
    if type(rootH) ~= "number" or rootH <= 0 then rootH = 1080 end

    local availW = rootW - FRAME_SIDE_MARGIN * 2
    local footer = (tonumber(ZO_KEYBIND_STRIP_GAMEPAD_VISUAL_HEIGHT) or 125) + FRAME_FOOTER_GAP
    local availH = rootH - FRAME_TOP - footer

    local scale = 1
    if availW < FRAME_WIDTH then scale = availW / FRAME_WIDTH end
    if availH < (PANE_TOP + PANE_MIN_HEIGHT) * scale then
        scale = availH / (PANE_TOP + PANE_MIN_HEIGHT)
    end

    local frameH = availH / scale
    local paneH = frameH - PANE_TOP
    local listH = paneH - LIST_INSET

    frame:SetScale(scale)
    frame:SetDimensions(FRAME_WIDTH, frameH)

    LibUser562_WindowRootFrameCategories:SetHeight(paneH)
    LibUser562_WindowRootFrameSettings:SetHeight(paneH)
    LibUser562_WindowRootFrameDetails:SetHeight(paneH)
    S.categoryList:SetHeight(listH)
    S.settingsList:SetHeight(listH)
end

local function CreateLists()
    S.categoryList = FixedList.New(LibUser562_WindowRootFrameCategoriesList, CATEGORY_TEMPLATE,
        CATEGORY_ROW_HEIGHT, ROW_GAP, LibUser562_WindowRootFrameCategoriesUpArrow, LibUser562_WindowRootFrameCategoriesDownArrow)
    S.categoryList:SetSetup(CategoryRowSetup)
    S.categoryList:SetOnRowCreated(function(row)
        SetReleasable(CategoryParts(row).icon)
    end)
    S.categoryList:SetOnSelectedDataChangedCallback(function(_, data)
        S.OnCategorySelected(data)
    end)

    S.settingsList = FixedList.New(LibUser562_WindowRootFrameSettingsList, ROW_TEMPLATE,
        SETTING_ROW_HEIGHT, ROW_GAP, LibUser562_WindowRootFrameSettingsUpArrow, LibUser562_WindowRootFrameSettingsDownArrow)
    S.settingsList:SetSetup(SettingRowSetup)
    S.settingsList:SetCanSelect(function(data)
        return data.libOption == nil or data.libOption.type ~= "header"
    end)
    S.settingsList:SetOnRowCreated(function(row)
        local parts = RowParts(row)
        SetReleasable(parts.icon)
        SetReleasable(parts.preview)
    end)
    S.settingsList:SetOnSelectedDataChangedCallback(function()
        if S.pane == PANE_SETTINGS then
            S.RefreshDetails()
            S.RefreshKeybinds()
        end
    end)

    SetReleasable(LibUser562_WindowRootFrameDetailsPreview)
end


local function EnsureShared()
    if S.registered then return end
    S.registered = true
    S.horizontal = ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_HORIZONTAL)
    S.vertical = ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_VERTICAL)
    S.fragment = ZO_FadeSceneFragment:New(LibUser562_WindowRoot)
    CreateLists()
    RegisterSelectDialog()
    RegisterChecklistDialog()
    RegisterTextDialog()
    RegisterDefaultsDialog()
    RegisterConfirmDialog()
end

local function BuildPanelCategories(panel)
    local categories = {}
    local loose = {}
    local options = Resolve(panel.menu.options) or {}
    for i = 1, #options do
        local opt = options[i]
        if type(opt) == "table" then
            if opt.type == "submenu" then
                categories[#categories + 1] = opt
            elseif SUPPORTED[opt.type] then
                loose[#loose + 1] = opt
            end
        end
    end
    if #loose > 0 then
        table.insert(categories, 1, { type = "submenu", name = "General", options = loose })
    end
    panel.categories = categories
end

local function CreateScene(panel)
    local scene = SCENE_MANAGER:GetScene(panel.SCENE_NAME)
    if not scene then
        scene = ZO_Scene:New(panel.SCENE_NAME, SCENE_MANAGER)
    end
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    scene:AddFragmentGroup(FRAGMENT_GROUP.FRAME_TARGET_GAMEPAD_OPTIONS)
    scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
    scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
    scene:AddFragment(S.fragment)
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            if type(panel.menu.options) == "function" then BuildPanelCategories(panel) end
            S.Activate(panel)
            S.OnShowing()
        elseif newState == SCENE_HIDDEN then
            if S.panel == panel then S.OnHidden() end
            local onHidden = panel.menu.onHidden
            if type(onHidden) == "function" then pcall(onHidden) end
        end
    end)
    panel.scene = scene
end

--------------------------------------------------
-- Panel
--------------------------------------------------
local Panel = {}
Panel.__index = Panel

function Panel:IsActive()
    return S.panel == self
end

function Panel:IsShowing()
    return self.scene ~= nil and self.scene:IsShowing()
end

function Panel:Open()
    if SCENE_MANAGER and self.scene then
        SCENE_MANAGER:Push(self.SCENE_NAME)
    end
end

function Panel:Refresh()
    if S.panel ~= self then return end
    S.InvalidateAll()
    S.RefreshAll()
end

function Panel:SelectRow(index)
    if S.panel ~= self then return end
    local list = S.settingsList
    if not list or not S.IsShowing() then return end
    local count = list:GetNumItems()
    if count == 0 then return end
    if index < 1 then index = 1 end
    if index > count then index = count end
    list:SetSelectedIndexWithoutAnimation(index)
    S.RefreshAll()
end

function Panel:ApplyTextSize()
    if S.panel ~= self then return end
    S:ApplyTextSize()
end

function Panel:ApplyFont()
    if S.panel ~= self then return end
    S:ApplyTextSize()
end

function Panel:ApplyOpacity()
    if S.panel ~= self then return end
    S:ApplyOpacity()
end

function Panel:GetSelectedOption()
    if S.panel ~= self or not S.IsShowing() or S.pane ~= PANE_SETTINGS then return nil end
    return S.SelectedOption()
end

function Panel:RefreshKeybinds()
    if S.panel ~= self or not S.keybindsAdded then return end
    KEYBIND_STRIP:UpdateKeybindButtonGroup(S.activeKeybinds)
end

function Panel:RefreshPages()
    if S.panel ~= self or not S.IsShowing() then return end
    ZO_ClearTable(S.pageEntries)
    local top = S.CurrentPage()
    if top and S.settingsList then top.index = S.settingsList:GetSelectedIndex() end
    S.InvalidateAll()
    S.BuildSettings()
    S.RefreshAll()
end

function Panel:SelectNextHeader()
    if S.panel ~= self or not S.IsShowing() then return false end
    local list = S.settingsList
    if not list then return false end
    local entries = list.entries
    local count = #entries
    local current = list:GetSelectedIndex()
    local function IsHeader(index)
        local data = entries[index]
        return data ~= nil and data.libOption ~= nil and data.libOption.type == "header"
    end
    local target
    for i = current + 1, count do
        if IsHeader(i) then target = i break end
    end
    if not target then
        for i = 1, current do
            if IsHeader(i) then target = i break end
        end
    end
    if not target then return false end
    local row = list:FindSelectable(target, 1)
    if not row then return false end
    list:SetSelectedIndexWithoutAnimation(row)
    list.firstIndex = target
    list:KeepSelectionVisible()
    list:RefreshVisible()
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    S.RefreshAll()
    return true
end

function Panel:ApplyAccent()
    if S.panel ~= self then return end
    S:ApplyAccent()
end

--------------------------------------------------
-- Shared
--------------------------------------------------
P.EnsureShared = EnsureShared
P.BuildPanelCategories = BuildPanelCategories
P.CreateScene = CreateScene
P.Panel = Panel
