-- SetMemory: 変成台の再構築で、最後に選んだ装備と特性を覚える。
-- 保存はしないので、ログアウトやUI再読み込みで消える。
local NAME = "SetMemory"
local memory = {} -- categoryId / pieceId / traitType

-- ゲーム側の画面を止めないように、自分の処理のエラーは内側で受ける
local function Safe(func, ...)
    pcall(func, ...)
end

-- 覚えた装備にカーソルとスクロールを合わせる
local function RestorePiece(screen)
    local grid = screen.gridListPanelList
    if not memory.pieceId or screen:IsOptionsModeShowing() or not grid:IsActive() then return false end
    for _, entry in ipairs(grid:GetData()) do
        local data = entry.data
        if data and data.gridHeaderData and not data.isEmptyCell and data:GetId() == memory.pieceId then
            grid:ScrollDataToCenter(data, nil, true)
            return true
        end
    end
    return false
end

-- 一覧の作り直しが遅れる場合があるので、少し待って最大2回試す
local function ScheduleRestore(screen)
    zo_callLater(function()
        local ok, done = pcall(RestorePiece, screen)
        if not (ok and done) then
            zo_callLater(function() Safe(RestorePiece, screen) end, 250)
        end
    end, 50)
end

local function RememberPiece(screen)
    if not screen:CanReconstruct() then return end
    local category = screen:GetSelectedCategory()
    local piece = screen.gridListPanelList:GetSelectedData()
    if category and piece then
        memory.categoryId = category:GetId()
        memory.pieceId = piece:GetId()
    end
end

local function RestoreTrait(screen)
    if not memory.traitType or not screen:IsOptionsModeShowing() then return end
    for index, data in ipairs(screen.traitList.list) do
        if data.type == memory.traitType and data.traitKnown then
            local ALLOW_EVEN_IF_DISABLED, NO_ANIMATION = true, true
            screen.traitList:SetSelectedDataIndex(index, ALLOW_EVEN_IF_DISABLED, NO_ANIMATION)
            return
        end
    end
end

local function RememberTrait(screen)
    if not screen:IsOptionsModeShowing() then return end
    local data = screen.traitList and screen.traitList.selectedData
    if data then memory.traitType = data.type end
end

-- 再構築を開き直したとき、前回の分類の装備一覧まで進む
local function Reopen(screen)
    if not memory.categoryId or screen:IsOptionsModeShowing() then return end
    if not SCENE_MANAGER:IsShowing(screen:GetSceneName()) then return end
    -- すでに自分で操作して先に進んでいたら何もしない
    if screen.currentListDescriptor ~= screen.categoryListDescriptor or screen.gridListPanelList:IsActive() then return end
    local category = ITEM_SET_COLLECTIONS_DATA_MANAGER:GetItemSetCollectionCategoryData(memory.categoryId)
    if not category then return end
    screen:ViewCategory(category)
    -- 絞り込みで分類が隠れている場合は、そこで止める
    local selected = screen:GetSelectedCategory()
    if not selected or selected:GetId() ~= memory.categoryId then return end
    screen:UpdateGridPanelVisibility()
    screen:EnterGridList()
end

local function OnLoaded(_, addonName)
    if addonName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)

    local screen = ZO_RETRAIT_STATION_RECONSTRUCT_GAMEPAD
    if not screen then return end

    ZO_PreHook(screen, "ShowReconstructOptions", function(self) Safe(RememberPiece, self) end)
    ZO_PostHook(screen, "ShowReconstructOptions", function(self) Safe(RestoreTrait, self) end)
    ZO_PreHook(screen, "HideReconstructOptions", function(self) Safe(RememberTrait, self) end)
    ZO_PostHook(screen, "EnterGridList", function(self) ScheduleRestore(self) end)
    ZO_PostHook(screen, "RefreshCategoryContentList", function(self) ScheduleRestore(self) end)
    ZO_PostHook(screen, "OnShowing", function(self)
        zo_callLater(function() Safe(Reopen, self) end, 200)
    end)
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
