local NC = NecroCat

NC.GroupHistory = {}

local zo_strformat = zo_strformat
local GetTimeStamp = GetTimeStamp
local table_insert = table.insert
local table_remove = table.remove

local FIVE_HOURS = 5 * 3600
local MAX_ENTRIES = 100
local ROW_HEIGHT = 30

local currentSessionStartTime = 0
local filterOnlySession = false

local historyPanel = nil
local historyFragment = nil
local scrollChild = nil
local emptyLabel = nil
local rowPool = {}
local isInitialized = false

-- Доступ к SavedVars
local function GetHistoryList()
    if NC.savedVars then
        if not NC.savedVars.groupHistory then
            NC.savedVars.groupHistory = {}
        end
        return NC.savedVars.groupHistory
    end
    return {}
end
NC.GroupHistory.GetList = GetHistoryList

-- Очистка старых записей
local function PruneOldEntries()
    local list = GetHistoryList()
    local now = GetTimeStamp()
    for i = #list, 1, -1 do
        if (now - list[i].time) > FIVE_HOURS then
            table_remove(list, i)
        end
    end
end

-- Добавление события
local function AddEntry(charName, displayName, action)
    local sv = NC.savedVars
    if not sv or not sv.groupHistoryEnabled then return end
    if not charName or charName == "" then return end

    PruneOldEntries()

    local list = GetHistoryList()
    local cleanChar = zo_strformat("<<1>>", charName)
    local cleanAccount = displayName or ""
    local now = GetTimeStamp()

    if #list >= MAX_ENTRIES then
        table_remove(list, 1)
    end

    table_insert(list, {
        char = cleanChar,
        account = cleanAccount,
        action = action,
        time = now,
        session = (currentSessionStartTime > 0 and now >= currentSessionStartTime),
    })

    if NC.GroupHistory.RefreshUI then
        NC.GroupHistory.RefreshUI()
    end
end

-- Меню по правому клику
local function ShowContextMenu(control, entry)
    ClearMenu()

    if entry.account and entry.account ~= "" then
        AddMenuItem(GetString(SI_CHAT_PLAYER_CONTEXT_WHISPER), function()
            StartChatInput("/w " .. entry.account .. " ")
        end)

        AddMenuItem(GetString(SI_GROUP_WINDOW_INVITE_PLAYER), function()
            GroupInviteByName(entry.account)
        end)
    end

    ShowMenu(control)
end

-- Обновление интерфейса таблицы
local function RefreshHistoryList()
    if not scrollChild or not historyPanel then return end
    PruneOldEntries()

    local list = GetHistoryList()
    local now = GetTimeStamp()

    for _, row in ipairs(rowPool) do
        row:SetHidden(true)
    end

    local displayIndex = 1

    for i = #list, 1, -1 do
        local entry = list[i]
        local allow = true
        if filterOnlySession then
            allow = (currentSessionStartTime > 0 and entry.time >= currentSessionStartTime)
        end

        if allow then
            local row = rowPool[displayIndex]
            if not row then
                row = WINDOW_MANAGER:CreateControl("$(parent)Row" .. displayIndex, scrollChild, CT_CONTROL)
                row:SetDimensions(620, ROW_HEIGHT)
                row:SetAnchor(TOPLEFT, scrollChild, TOPLEFT, 0, (displayIndex - 1) * ROW_HEIGHT)
                row:SetMouseEnabled(true)

                local bg = WINDOW_MANAGER:CreateControl("$(parent)BG", row, CT_BACKDROP)
                bg:SetAnchorFill(row)
                bg:SetCenterColor(0, 0, 0, (displayIndex % 2 == 0) and 0.35 or 0.15)
                bg:SetEdgeColor(0, 0, 0, 0)

                local timeLabel = WINDOW_MANAGER:CreateControl("$(parent)Time", row, CT_LABEL)
                timeLabel:SetAnchor(LEFT, row, LEFT, 10, 0)
                timeLabel:SetDimensions(110, ROW_HEIGHT)
                timeLabel:SetFont("ZoFontGameBold")

                local actionLabel = WINDOW_MANAGER:CreateControl("$(parent)Action", row, CT_LABEL)
                actionLabel:SetAnchor(LEFT, timeLabel, RIGHT, 10, 0)
                actionLabel:SetDimensions(110, ROW_HEIGHT)
                actionLabel:SetFont("ZoFontGameBold")

                local charLabel = WINDOW_MANAGER:CreateControl("$(parent)Char", row, CT_LABEL)
                charLabel:SetAnchor(LEFT, actionLabel, RIGHT, 10, 0)
                charLabel:SetDimensions(190, ROW_HEIGHT)
                charLabel:SetFont("ZoFontGameBold")

                local accountLabel = WINDOW_MANAGER:CreateControl("$(parent)Account", row, CT_LABEL)
                accountLabel:SetAnchor(LEFT, charLabel, RIGHT, 10, 0)
                accountLabel:SetDimensions(180, ROW_HEIGHT)
                accountLabel:SetFont("ZoFontGame")

                row.time = timeLabel
                row.action = actionLabel
                row.char = charLabel
                row.account = accountLabel

                row:SetHandler("OnMouseUp", function(self, button)
                    if button == MOUSE_BUTTON_INDEX_RIGHT and self.entryData then
                        ShowContextMenu(self, self.entryData)
                    end
                end)

                rowPool[displayIndex] = row
            end

            row.entryData = entry

            local timeText = os.date("%H:%M", entry.time)
            local diffMins = math.floor((now - entry.time) / 60)
            if diffMins < 60 then
                timeText = string.format("%s (%dм)", timeText, diffMins)
            end
            row.time:SetText("|cAAAAAA" .. timeText .. "|r")

            if entry.action == "JOIN" then
                row.action:SetText("|c00FF00[+] Вошел|r")
            elseif entry.action == "KICK" then
                row.action:SetText("|cFF6600[!] Кикнут|r")
            else
                row.action:SetText("|cFF3333[-] Вышел|r")
            end

            row.char:SetText(entry.char)
            row.account:SetText("|c66F2FF" .. entry.account .. "|r")

            row:SetHidden(false)
            displayIndex = displayIndex + 1
        end
    end

    if emptyLabel then
        emptyLabel:SetHidden(displayIndex > 1)
    end
end
NC.GroupHistory.RefreshUI = RefreshHistoryList

-- Создание панели в окне группы
local function CreateHistoryPanel()
    if historyPanel then return end

    local panel = WINDOW_MANAGER:CreateControl("NecroCat_GroupHistoryPanel", ZO_GroupMenu_Keyboard, CT_CONTROL)
    panel:SetAnchor(TOPLEFT, ZO_GroupMenu_Keyboard, TOPLEFT, 280, 75)
    panel:SetAnchor(BOTTOMRIGHT, ZO_GroupMenu_Keyboard, BOTTOMRIGHT, -20, -25)
    panel:SetHidden(true)

    -- Стандартная красивая кнопка фильтра ESO
    local filterBtn = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)FilterBtn", panel, "ZO_DefaultButton")
    filterBtn:SetDimensions(200, 30)
    filterBtn:SetAnchor(TOPLEFT, panel, TOPLEFT, 10, 5)
    filterBtn:SetText("Все записи (5ч)")
    filterBtn:SetHandler("OnClicked", function(self)
        filterOnlySession = not filterOnlySession
        self:SetText(filterOnlySession and "Текущий рейд" or "Все записи (5ч)")
        RefreshHistoryList()
    end)

    -- Стандартная кнопка очистки ESO
    local clearBtn = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)ClearBtn", panel, "ZO_DefaultButton")
    clearBtn:SetDimensions(120, 30)
    clearBtn:SetAnchor(TOPRIGHT, panel, TOPRIGHT, -10, 5)
    clearBtn:SetText("Очистить")
    clearBtn:SetHandler("OnClicked", function()
        if NC.savedVars then
            NC.savedVars.groupHistory = {}
        end
        RefreshHistoryList()
    end)

    -- Подложка шапки
    local header = WINDOW_MANAGER:CreateControl("$(parent)Header", panel, CT_CONTROL)
    header:SetDimensions(620, 26)
    header:SetAnchor(TOPLEFT, panel, TOPLEFT, 10, 45)

    local headerBg = WINDOW_MANAGER:CreateControl("$(parent)BG", header, CT_BACKDROP)
    headerBg:SetAnchorFill(header)
    headerBg:SetCenterColor(0, 0, 0, 0.6)
    headerBg:SetEdgeColor(0, 0, 0, 0)

    local hTime = WINDOW_MANAGER:CreateControl("$(parent)Time", header, CT_LABEL)
    hTime:SetAnchor(LEFT, header, LEFT, 10, 0)
    hTime:SetFont("ZoFontWinH4")
    hTime:SetText("|c66F2FFВремя|r")

    local hAction = WINDOW_MANAGER:CreateControl("$(parent)Action", header, CT_LABEL)
    hAction:SetAnchor(LEFT, header, LEFT, 130, 0)
    hAction:SetFont("ZoFontWinH4")
    hAction:SetText("|c66F2FFСобытие|r")

    local hChar = WINDOW_MANAGER:CreateControl("$(parent)Char", header, CT_LABEL)
    hChar:SetAnchor(LEFT, header, LEFT, 250, 0)
    hChar:SetFont("ZoFontWinH4")
    hChar:SetText("|c66F2FFПерсонаж|r")

    local hAccount = WINDOW_MANAGER:CreateControl("$(parent)Account", header, CT_LABEL)
    hAccount:SetAnchor(LEFT, header, LEFT, 450, 0)
    hAccount:SetFont("ZoFontWinH4")
    hAccount:SetText("|c66F2FF@Аккаунт|r")

    -- Скролл таблицы
    local scroll = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)Scroll", panel, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 6)
    scroll:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, 0, 0)
    scrollChild = scroll:GetNamedChild("ScrollChild")

    -- Надпись при пустом списке
    emptyLabel = WINDOW_MANAGER:CreateControl("$(parent)Empty", panel, CT_LABEL)
    emptyLabel:SetAnchor(CENTER, panel, CENTER, 0, 20)
    emptyLabel:SetFont("ZoFontWinH4")
    emptyLabel:SetText("|c888888История пока пуста (ожидание входов / выходов)|r")

    historyPanel = panel
    historyFragment = ZO_SimpleSceneFragment:New(panel)

    historyFragment:RegisterCallback("StateChange", function(oldState, newState)
        if newState == SCENE_FRAGMENT_SHOWN then
            RefreshHistoryList()
        end
    end)

    local categoryData = {
        name = "История группы",
        categoryFragment = historyFragment,
        normalIcon = "esoui/art/journal/journal_tabicon_leaderboard_up.dds",
        pressedIcon = "esoui/art/journal/journal_tabicon_leaderboard_down.dds",
        mouseoverIcon = "esoui/art/journal/journal_tabicon_leaderboard_over.dds",
        priority = 15,
    }
    GROUP_MENU_KEYBOARD:AddCategory(categoryData)

    local tree = GROUP_MENU_KEYBOARD.navigationTree or GROUP_MENU_KEYBOARD.categoryTree
    if tree and tree.Commit then
        tree:Commit()
    end
end

local knownMembers = {}
local myAccount = GetDisplayName()

-- Сверка реального состава группы (ловит и первого приглашенного, и всех последующих)
local function SyncGroupRoster(silent)
    local current = {}
    local size = GetGroupSize()

    for i = 1, size do
        local tag = GetGroupUnitTagByIndex(i)
        local acc = GetUnitDisplayName(tag)
        local charName = GetUnitName(tag)

        if acc and acc ~= "" and acc ~= myAccount then
            current[acc] = zo_strformat("<<1>>", charName)
            if not knownMembers[acc] then
                knownMembers[acc] = current[acc]
                if not silent then
                    if currentSessionStartTime == 0 then
                        currentSessionStartTime = GetTimeStamp()
                    end
                    AddEntry(charName, acc, "JOIN")
                end
            end
        end
    end

    -- Обновляем текущий кэш
    knownMembers = current
end

local function OnGroupChanged()
    if IsUnitGrouped("player") then
        if currentSessionStartTime == 0 then
            currentSessionStartTime = GetTimeStamp()
        end
        SyncGroupRoster(false)
    else
        knownMembers = {}
        currentSessionStartTime = 0
    end
end

local function OnMemberLeft(_, characterName, reason, isLocalPlayer, _, displayName)
    -- Если вышел сам игрок — просто тихо сбрасываем текущую сессию, не засоряя историю собой
    if isLocalPlayer or displayName == myAccount then
        knownMembers = {}
        currentSessionStartTime = 0
        if NC.GroupHistory.RefreshUI then
            NC.GroupHistory.RefreshUI()
        end
        return
    end

    -- Если мы уже сами вышли из группы — игнорируем хвост событий распада
    if not IsUnitGrouped("player") then
        return
    end

    local acc = displayName or ""
    if acc ~= "" then
        knownMembers[acc] = nil
    end

    local action = "LEAVE"
    if reason == GROUP_LEAVE_REASON_KICKED then
        action = "KICK"
    end
    AddEntry(characterName, displayName, action)
end

local function OnPlayerActivated()
    if IsUnitGrouped("player") then
        if currentSessionStartTime == 0 then
            currentSessionStartTime = GetTimeStamp()
        end
        -- При релоге внутри группы запоминаем состав тихо, без ложных записей "Вошел"
        SyncGroupRoster(true)
    else
        knownMembers = {}
        currentSessionStartTime = 0
    end
    PruneOldEntries()
end

function NC.InitGroupHistory()
    local sv = NC.savedVars
    if not sv or not sv.groupHistoryEnabled then
        return
    end

    if isInitialized then return end
    isInitialized = true

    CreateHistoryPanel()

    local em = EVENT_MANAGER
    em:RegisterForEvent("NecroCat_GH_Join", EVENT_GROUP_MEMBER_JOINED, OnGroupChanged)
    em:RegisterForEvent("NecroCat_GH_Update", EVENT_GROUP_UPDATE, OnGroupChanged)
    em:RegisterForEvent("NecroCat_GH_Leave", EVENT_GROUP_MEMBER_LEFT, OnMemberLeft)
    em:RegisterForEvent("NecroCat_GH_Load", EVENT_PLAYER_ACTIVATED, OnPlayerActivated)

    if IsUnitGrouped("player") then
        SyncGroupRoster(true)
    end
end