-- Guild Crier: the pop-out menu of messages. See Crier.lua.

local GT = FurysGuildToolset
local GC = GT.Crier
local I = GC.inner
local NAME, Messages, GuildLabel, SendToChat = I.NAME, I.Messages, I.GuildLabel, I.SendToChat

-- Fury Night colors (LibFury): violet section heads, blue on hover. From the theme, so the ESO theme
-- gets the game's colors (Fury's theme: A08CFF, 5CC2FF, ECEAF8, B4B0D8, 0F0E1F as before).
local function RGBA(key) local c = GT.Theme.RGB[key] return { c[1], c[2], c[3], 1 } end
local GOLD      = RGBA("VIOLET")
local GOLD_HI   = RGBA("BLUE")
local TEXT      = RGBA("TEXT")
local DIM       = RGBA("SUB")
local BG        = RGBA("PANEL")

local WIN_W, WIN_H = 540, 600

local ICON_OPEN   = "|t20:20:EsoUI/Art/Buttons/tree_open_up.dds|t "
local ICON_CLOSED = "|t20:20:EsoUI/Art/Buttons/tree_closed_up.dds|t "

-- menu window
local function Color(ctrl, c) ctrl:SetColor(c[1], c[2], c[3], c[4]) end

local function MakeLabel(name, parent, font, color, text)
    local l = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    l:SetFont(GT.Theme.Font(font))
    Color(l, color)
    l:SetText(text or "")
    return l
end

local function MakeClickable(label, normal, hover, onClick, tip)
    label:SetMouseEnabled(true)
    label:SetHandler("OnMouseEnter", function(self)
        Color(self, hover)
        GT.Report.ShowTip(self, tip)
    end)
    label:SetHandler("OnMouseExit", function(self)
        Color(self, normal)
        GT.Report.HideTip()
    end)
    label:SetHandler("OnMouseUp", function(self, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then onClick(self) end
    end)
end

function GC.RefreshHeader()
    GC.Tab:Refresh()
    if not GC.guildCombo then return end
    if GC.whisperBox:GetText() ~= (GC.whisperName or "") then GC.whisperBox:SetText(GC.whisperName or "") end
    local combo = GC.guildCombo
    combo:ClearItems()
    local selected
    for i = 1, GetNumGuilds() do
        local name = GuildLabel(i)
        if name then
            local index = i
            combo:AddItem(combo:CreateItemEntry(name, function()
                GC.sv.guild = index
            end), ZO_COMBOBOX_SUPPRESS_UPDATE)
            if i == GC.sv.guild then selected = name end
        end
    end
    combo:UpdateItems()
    combo:SetSelectedItemText(selected or GetString(SI_FURYSGUILDTOOLSET_PICK_A_GUILD))
end

local function BuildWindow()
    local win = WINDOW_MANAGER:CreateTopLevelWindow("FurysGuildToolset_CrierWindow")
    win:SetDimensions(WIN_W, WIN_H)
    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    if GC.sv.winX and GC.sv.winY then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, GC.sv.winX, GC.sv.winY)
    else
        win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
    win:SetHandler("OnMoveStop", function(self)
        GC.sv.winX, GC.sv.winY = self:GetLeft(), self:GetTop()
    end)

    local bg = WINDOW_MANAGER:CreateControl("FurysGuildToolset_CrierWindowBG", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetCenterColor(BG[1], BG[2], BG[3], BG[4])
    bg:SetEdgeColor(GT.Theme.EDGE:UnpackRGBA())   -- 4A3D99 in Fury's theme
    bg:SetEdgeTexture("", 2, 2, 2)

    local title = MakeLabel("FurysGuildToolset_CrierWindowTitle", win, LibFury.FONT_20_THICK, TEXT, NAME)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 14, 10)

    local close = MakeLabel("FurysGuildToolset_CrierClose", win, LibFury.FONT_20_THICK, DIM, "X")
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -14, 10)
    MakeClickable(close, DIM, GOLD_HI, function() SCENE_MANAGER:HideTopLevel(win) end, GetString(SI_FURYSGUILDTOOLSET_CLOSE_ESC))
    GT.Theme.Window(win, { bg = "BG" })

    local content = WINDOW_MANAGER:CreateControl("FurysGuildToolset_CrierContent", win, CT_CONTROL)
    content:SetAnchor(TOPLEFT, win, TOPLEFT, 14, 58)
    content:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -10, -12)

    -- Guild picker
    local glabel = MakeLabel("FurysGuildToolset_CrierGuildLabel", content, LibFury.FONT_18, DIM,
        GetString(SI_FURYSGUILDTOOLSET_POST_GUILD_MESSAGES_TO))
    glabel:SetAnchor(TOPLEFT, content, TOPLEFT, 0, 0)
    local cbCtrl = WINDOW_MANAGER:CreateControlFromVirtual("FurysGuildToolset_CrierGuildCombo", content, "ZO_ComboBox")
    cbCtrl:SetDimensions(260, 28)
    cbCtrl:SetAnchor(LEFT, glabel, RIGHT, 10, 0)
    GC.guildCombo = ZO_ComboBox_ObjectFromContainer(cbCtrl)
    GC.guildCombo:SetSortsItems(false)

    local hint = MakeLabel("FurysGuildToolset_CrierHint", content, LibFury.FONT_16, DIM,
        GetString(SI_FURYSGUILDTOOLSET_CLICK_A_SECTION_TO_OPEN_OR))
    hint:SetAnchor(TOPLEFT, glabel, BOTTOMLEFT, 0, 14)
    -- The window keeps its width, so a long hint takes a second line.
    hint:SetWidth(WIN_W - 24)

    local scroll = WINDOW_MANAGER:CreateControlFromVirtual("FurysGuildToolset_CrierScroll", content, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, hint, BOTTOMLEFT, 0, 10)
    scroll:SetAnchor(BOTTOMRIGHT, content, BOTTOMRIGHT, 0, 0)

    GC.scrollChild = GetControl(scroll, "ScrollChild")
    GC.headPool, GC.rowPool = {}, {}

    -- "Whisper to" box: lives inside the list, right under the section
    -- that holds the whisper messages, so the pairing is obvious.
    local wrow = WINDOW_MANAGER:CreateControl("FurysGuildToolset_CrierWhisperRow", GC.scrollChild, CT_CONTROL)
    wrow:SetHeight(30)
    local wlabel = MakeLabel("FurysGuildToolset_CrierWhisperLabel", wrow, LibFury.FONT_18, DIM, GetString(SI_FURYSGUILDTOOLSET_WHISPER_TO))
    wlabel:SetAnchor(LEFT, wrow, LEFT, 12, 0)
    local wbd = WINDOW_MANAGER:CreateControlFromVirtual("FurysGuildToolset_CrierWhisperBG", wrow, "ZO_EditBackdrop")
    wbd:SetDimensions(220, 26)
    wbd:SetAnchor(LEFT, wlabel, RIGHT, 8, 0)
    GC.whisperBox = WINDOW_MANAGER:CreateControlFromVirtual("FurysGuildToolset_CrierWhisperBox", wbd, "ZO_DefaultEditForBackdrop")
    GC.whisperBox:SetMaxInputChars(GC.WHISPER_CHARS)
    GT.Theme.SkinEdit(wbd, GC.whisperBox)
    GC.whisperBox:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    ZO_PostHookHandler(GC.whisperBox, "OnTextChanged", function(self) GC.whisperName = self:GetText() end)
    local wclear = MakeLabel("FurysGuildToolset_CrierWhisperClear", wrow, LibFury.FONT_18, DIM, "clear")
    wclear:SetAnchor(LEFT, wbd, RIGHT, 8, 0)
    MakeClickable(wclear, DIM, GOLD_HI, function() GC.whisperBox:SetText("") end, GetString(SI_FURYSGUILDTOOLSET_CLEARS_THE_WHISPER_NAME))
    wrow:SetHidden(true)
    GC.whisperRow = wrow

    GC.window = win
    -- Registering with the scene manager makes Esc close the window
    -- and handles the mouse cursor for us.
    SCENE_MANAGER:RegisterTopLevel(win, false)
    -- Taller only: the message rows have a fixed width.
    GT.Theme.KeepSize(win, { sides = "height", moved = function() GC.sv.winX, GC.sv.winY = win:GetLeft(), win:GetTop() end })
    GC.RefreshHeader()
    GC.RefreshRows()
end

-- (Re)draws the pop-out menu's message list. Labels are pooled and reused.
local ROW_WIDTH = WIN_W - 60

function GC.RefreshRows()
    if not GC.window then return end
    local child = GC.scrollChild
    for _, c in ipairs(GC.headPool) do c:SetHidden(true) end
    for _, c in ipairs(GC.rowPool) do c:SetHidden(true) end
    GC.whisperRow:SetHidden(true)
    local whisperPlaced = false

    local prev, nh, nr = nil, 0, 0
    local function Place(ctrl, gap)
        ctrl:ClearAnchors()
        ctrl:SetWidth(ROW_WIDTH)
        if prev then
            ctrl:SetAnchor(TOPLEFT, prev, BOTTOMLEFT, 0, gap)
        else
            ctrl:SetAnchor(TOPLEFT, child, TOPLEFT, 0, 0)
        end
        ctrl:SetHidden(false)
        prev = ctrl
    end

    local groups = {}
    for _, m in ipairs(Messages()) do
        if m.text and m.text ~= "" then
            local cat = m.cat or "Messages"
            groups[cat] = groups[cat] or {}
            table.insert(groups[cat], m)
        end
    end

    local function DrawGroup(gi, cat)
        nh = nh + 1
        local head = GC.headPool[nh]
        if not head then
            head = MakeLabel("FurysGuildToolset_CrierHead" .. nh, child, LibFury.FONT_18_THICK, GOLD)
            MakeClickable(head, GOLD, GOLD_HI, function(self)
                GC.sv.collapsed[self.cat] = not GC.sv.collapsed[self.cat]
                GC.RefreshRows()
            end, GetString(SI_FURYSGUILDTOOLSET_CLICK_TO_OPEN_OR_CLOSE_THIS))
            GC.headPool[nh] = head
        end
        local closed = GC.sv.collapsed[cat]
        head.cat = cat
        head:SetText((closed and ICON_CLOSED or ICON_OPEN) .. cat .. string.format(" |c" .. GT.Theme.HEX.MUTED .. "(%d)|r", #groups[cat]))
        Place(head, gi == 1 and 0 or 12)

        local hasWhisper = false
        for _, m in ipairs(groups[cat]) do
            if (m.chan or ""):lower() == "whisper" then hasWhisper = true break end
        end
        if not closed and hasWhisper and not whisperPlaced then
            Place(GC.whisperRow, 6)
            whisperPlaced = true
        end

        for _, m in ipairs(closed and {} or groups[cat]) do
            nr = nr + 1
            local row = GC.rowPool[nr]
            if not row then
                row = MakeLabel("FurysGuildToolset_CrierRow" .. nr, child, LibFury.FONT_18, TEXT)
                MakeClickable(row, TEXT, GOLD_HI, function(self)
                    SendToChat(self.msg)
                    if GC.sv.closeOnClick then SCENE_MANAGER:HideTopLevel(GC.window) end
                end, GetString(SI_FURYSGUILDTOOLSET_LOADS_THIS_MESSAGE_INTO_CHAT_PRESS))
                GC.rowPool[nr] = row
            end
            local c = (m.chan or ""):lower()
            local tag = (c == "zone" and GetString(SI_FURYSGUILDTOOLSET_ZONE)) or ""
            row.msg = m
            row:SetText("- " .. tag .. m.text)
            Place(row, 6)
        end
    end
    for gi, cat in ipairs(GC.Categories()) do
        if groups[cat] then DrawGroup(gi, cat) end
    end
end

-- Call after any change to the message list
function GC.MessagesChanged()
    GC.SyncState()
    GC.RefreshRows()
    GC.Tab:Refresh()
end

function GC.ToggleMenu()
    if not GC.sv then return end
    if not GC.window then BuildWindow() end
    if GC.window:IsHidden() then
        GC.RefreshHeader()
        SCENE_MANAGER:ShowTopLevel(GC.window)
    else
        SCENE_MANAGER:HideTopLevel(GC.window)
    end
end
