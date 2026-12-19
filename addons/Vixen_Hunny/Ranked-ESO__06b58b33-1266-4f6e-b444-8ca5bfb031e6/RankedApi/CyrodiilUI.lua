-- Ranked API - the Cyrodiil screen: your saved sessions, the one being recorded, uploads
-- and the website code.
--
-- Two scenes with the same content:
--   rankedApiCyrodiilKeyboard  a window for mouse and keyboard
--   rankedApiCyrodiilGamepad   ESO's own list screen for controllers and consoles, with
--                              the details in tooltips
-- On consoles, where a browser link may not open, the gamepad screen can show each link
-- as a QR code instead (needs LibQRCode).
--
-- Open it with /cyroui, the key under Controls > Ranked API, the add-on settings, or
-- the gamepad Activity Finder.

RankedApi = RankedApi or {}
local R = RankedApi
local C = R.Cyrodiil
local UI = {}
C.UI = UI

local KEYBOARD_SCENE, GAMEPAD_SCENE = "rankedApiCyrodiilKeyboard", "rankedApiCyrodiilGamepad"
local CODE_DIALOG = "RANKED_API_CODE"
local ICON = "EsoUI/Art/Icons/Mapkey/mapkey_duel.dds"
local WM = WINDOW_MANAGER
local floor = math.floor

---------------------------------------------------------------------------
-- content, shared by both screens
---------------------------------------------------------------------------
local function Num(v) return type(v) == "number" and v or 0 end
local function N(v) return ZO_CommaDelimitNumber(floor(Num(v) + 0.5)) end

local function Short(v)
    v = Num(v)
    if v >= 999500 then return string.format("%.2fM", v / 1000000) end
    if v >= 10000 then return string.format("%.0fk", v / 1000) end
    return N(v)
end

local function Time(seconds)
    seconds = floor(Num(seconds))
    if seconds >= 3600 then return string.format("%d:%02d:%02d", floor(seconds / 3600), floor(seconds / 60) % 60, seconds % 60) end
    return string.format("%d:%02d", floor(seconds / 60), seconds % 60)
end

local function Campaign(s) return s.campaign and s.campaign ~= "" and s.campaign or "Cyrodiil" end

-- The session being recorded first, then the saved ones, newest first.
local function Sessions()
    local list = {}
    list[1] = C:Preview()
    local saved = C:GetSessions()
    for i = #saved, 1, -1 do list[#list + 1] = saved[i] end
    return list
end

local function Title(s) return s.live and Campaign(s) .. " (recording)" or Campaign(s) end

local function Subtitle(s)
    local parts = { s.character, s.className, GetDateStringFromTimestamp(s.startedAt), Time(s.duration) }
    if Num(s.alliance) > 0 then table.insert(parts, 3, GetAllianceName(s.alliance)) end
    return table.concat(parts, "  ·  ")
end

local function Score(s)
    local r = s.record
    return string.format("%d / %d / %d", r.kills, r.deaths, r.assists)
end

local function Tiles(s)
    local r = s.record
    return { { "Kills", N(r.kills) }, { "Deaths", N(r.deaths) }, { "Assists", N(r.assists) },
        { "AP", Short(s.ap) }, { "Damage", Short(r.damage) }, { "Healing", Short(r.healing) } }
end

-- Lists of { label, value }; { header = text } starts a section.
local function Combat(s)
    local t, list = s.totals, { { header = "Combat" } }
    local function add(label, value, text)
        if Num(value) > 0 then list[#list + 1] = { label, text or Short(value) } end
    end
    add("Kill / death", s.record.kills, string.format("%.2f", s.record.kills / math.max(1, s.record.deaths)))
    add("DPS", t.dps)
    add("HPS", t.hps)
    add("Damage taken", t.damageTaken)
    add("Healing taken", t.healingTaken)
    add("Crit rate", t.critPct, string.format("%.0f%%", Num(t.critPct)))
    add("Biggest hit", t.maxHit, N(t.maxHit))
    if s.maxHitAbility and s.maxHitAbility ~= "" then list[#list + 1] = { "with", s.maxHitAbility } end
    add("Killing blows", t.killingBlows)
    add("Shields absorbed", t.shield)
    add("Crowd control", t.ccOut)
    add("Fights", t.fights)
    add("Time in combat", t.activeSec, Time(t.activeSec))
    if #list == 1 then list[2] = { C:HasFights() and "No fights yet" or "Needs LibFights", "" } end
    return list
end

local function Best(s)
    local list = {}
    local function add(header, rows, field, limit)
        if #rows == 0 then return end
        list[#list + 1] = { header = header }
        for i = 1, math.min(limit, #rows) do list[#list + 1] = { rows[i].name, Short(rows[i][field]) } end
    end
    add("Top damage", s.abilities, "total", 5)
    add("Top healing", s.healing, "total", 3)
    add("Hit you hardest", s.sources, "damage", 3)
    if #list == 0 then list[1] = { header = "Top damage" } list[2] = { "Nothing yet", "" } end
    return list
end

local KIND = { kill = "|cA8F0C0Killed|r ", death = "|cFF9DA8Died to|r ", assist = "|cFFE39AAssist:|r " }
local function Feed(s, limit)
    local list, events = { { header = "Latest kills and deaths" } }, s.events
    for i = #events, math.max(1, #events - limit + 1), -1 do
        local e = events[i]
        list[#list + 1] = { (KIND[e.kind] or "") .. tostring(e.name), Time(e.t) }
    end
    if #list == 1 then list[2] = { "Nothing yet", "" } end
    return list
end

local function UploadText(s)
    local part, count = C:NextPart(s)
    if part > 1 then return string.format("Upload part %d of %d", part, count) end
    return s.sent and "Upload again" or "Upload"
end

local function State(s)
    if s.live then return "Recording. You can upload it after you leave Cyrodiil." end
    if not R.HasCode() then return "Enter your website code to upload." end
    local part, count = C:NextPart(s)
    if part > 1 then return string.format("Part %d of %d is next.", part, count) end
    return s.sent and "Upload opened. Check the website to see if it arrived." or "Not uploaded yet."
end

local function SaveCode(text)
    if R.SetCode(text) then
        d("[Ranked API] Website code saved.")
        return true
    end
    d("|cff5555[Ranked API] The code has 5 digits, or 16 letters and digits.|r")
    return false
end

---------------------------------------------------------------------------
-- mouse and keyboard window
---------------------------------------------------------------------------
local KB = { selected = 1, offset = 0, rows = {}, tiles = {}, columns = {} }
UI.Keyboard = KB

local W, H, LIST_W, ROW_H, ROWS, LINES = 1140, 730, 300, 48, 11, 16
local RIGHT_X = LIST_W + 44
local RIGHT_W = W - RIGHT_X - 24
local PINK, TEXT, WHITE, DIM = { 1, 0.61, 0.80 }, { 0.89, 0.83, 0.95 }, { 1, 1, 1 }, { 0.72, 0.64, 0.81 }
local counter = 0

local function Control(parent, kind)
    counter = counter + 1
    return WM:CreateControl("RankedApiCyro" .. counter, parent, kind)
end

local function Label(parent, font, color, align)
    local l = Control(parent, CT_LABEL)
    l:SetFont(font)
    l:SetColor(color[1], color[2], color[3], 1)
    l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    l:SetDrawLevel(10)
    return l
end

-- A rounded box filling `parent`, in one colour: four corner textures and three fills.
local function Round(parent, radius, inset, level)
    local parts = {}
    local function piece()
        local t = Control(parent, CT_TEXTURE)
        t:SetDrawLayer(DL_BACKGROUND)
        t:SetDrawLevel(level)
        parts[#parts + 1] = t
        return t
    end
    for i, point in ipairs({ TOPLEFT, TOPRIGHT, BOTTOMLEFT, BOTTOMRIGHT }) do
        local right, low = i % 2 == 0, i > 2
        local t = piece()
        t:SetTexture("RankedApi/art/corner.dds")
        t:SetDimensions(radius, radius)
        t:SetTextureCoords(right and 1 or 0, right and 0 or 1, low and 1 or 0, low and 0 or 1)
        t:SetAnchor(point, parent, point, right and -inset or inset, low and -inset or inset)
    end
    local function fill(x1, p1, y1, p2, x2, y2)
        local t = piece()
        t:SetAnchor(TOPLEFT, parent, p1, x1, y1)
        t:SetAnchor(BOTTOMRIGHT, parent, p2, x2, y2)
    end
    local edge = inset + radius
    fill(edge, TOPLEFT, inset, TOPRIGHT, -edge, edge)
    fill(inset, TOPLEFT, edge, BOTTOMRIGHT, -inset, -edge)
    fill(edge, BOTTOMLEFT, -edge, BOTTOMRIGHT, -edge, -inset)
    return function(r, g, b, a)
        for _, t in ipairs(parts) do t:SetColor(r, g, b, a) end
    end
end

local function Button(parent, width, onClick, tip)
    local b = Control(parent, CT_CONTROL)
    b:SetDimensions(width, 32)
    b:SetMouseEnabled(true)
    local paint = Round(b, 16, 0, 4)
    b.label = Label(b, "ZoFontGame", WHITE, TEXT_ALIGN_CENTER)
    b.label:SetAnchorFill(b)
    b.enabled = true
    local function look(strength) paint(PINK[1], PINK[2], PINK[3], b.enabled and strength or 0.10) end
    function b:Set(text, enabled)
        self.enabled = enabled ~= false
        self.label:SetText(text)
        self.label:SetAlpha(self.enabled and 1 or 0.45)
        look(0.30)
    end
    b:SetHandler("OnMouseEnter", function()
        look(0.55)
        if tip then
            InitializeTooltip(InformationTooltip, b, BOTTOM, 0, -4)
            SetTooltipText(InformationTooltip, tip)
        end
    end)
    b:SetHandler("OnMouseExit", function()
        look(0.30)
        ClearTooltip(InformationTooltip)
    end)
    b:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and b.enabled and button == MOUSE_BUTTON_INDEX_LEFT then
            PlaySound(SOUNDS.DEFAULT_CLICK)
            onClick()
        end
    end)
    return b
end

function KB:CreateRow(i)
    local row = Control(self.frame, CT_CONTROL)
    row:SetDimensions(LIST_W, ROW_H - 4)
    row:SetAnchor(TOPLEFT, self.frame, TOPLEFT, 20, 72 + (i - 1) * ROW_H)
    row:SetMouseEnabled(true)
    row.paint = Round(row, 12, 0, 3)
    row.name = Label(row, "ZoFontGame", WHITE)
    row.name:SetDimensions(LIST_W - 110, 22)
    row.name:SetAnchor(TOPLEFT, row, TOPLEFT, 12, 1)
    row.date = Label(row, "ZoFontGameSmall", DIM, TEXT_ALIGN_RIGHT)
    row.date:SetDimensions(84, 22)
    row.date:SetAnchor(TOPRIGHT, row, TOPRIGHT, -12, 1)
    row.score = Label(row, "ZoFontGameSmall", TEXT)
    row.score:SetDimensions(LIST_W - 110, 20)
    row.score:SetAnchor(TOPLEFT, row, TOPLEFT, 12, 22)
    row.ap = Label(row, "ZoFontGameSmall", TEXT, TEXT_ALIGN_RIGHT)
    row.ap:SetDimensions(84, 20)
    row.ap:SetAnchor(TOPRIGHT, row, TOPRIGHT, -12, 22)
    row:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
            PlaySound(SOUNDS.DEFAULT_CLICK)
            self.selected = self.offset + i
            self:Refresh()
        end
    end)
    row:SetHandler("OnMouseWheel", function(_, delta) self:Scroll(delta) end)
    return row
end

function KB:CreateColumn(x, width)
    local column = {}
    for i = 1, LINES do
        local name, value = Label(self.frame, "ZoFontGame", TEXT), Label(self.frame, "ZoFontGame", WHITE, TEXT_ALIGN_RIGHT)
        name:SetAnchor(TOPLEFT, self.frame, TOPLEFT, x, 214 + (i - 1) * 24)
        value:SetAnchor(TOPRIGHT, self.frame, TOPLEFT, x + width, 214 + (i - 1) * 24)
        column[i] = { name = name, value = value }
    end
    function column:Fill(lines)
        for i, line in ipairs(self) do
            local item = lines[i]
            line.name:SetHidden(item == nil)
            line.value:SetHidden(item == nil or item.header ~= nil)
            if item then
                local color = item.header and PINK or TEXT
                -- an ability name needs room as a value; everything else is a short number
                local valueW = item.header and 0 or item[1] == "with" and width - 50 or item[2] == "" and 0 or 64
                line.name:SetDimensions(width - valueW, 24)
                line.value:SetDimensions(valueW, 24)
                line.name:SetColor(color[1], color[2], color[3], 1)
                line.name:SetText(item.header or item[1])
                line.value:SetText(item[2] or "")
            end
        end
    end
    return column
end

function KB:Create()
    local top = WM:CreateTopLevelWindow("RankedApi_CyrodiilWindow")
    top:SetAnchorFill(GuiRoot)
    top:SetHidden(true)
    self.control = top
    local frame = Control(top, CT_CONTROL)
    frame:SetDimensions(W, H)
    frame:SetAnchor(CENTER, top, CENTER, 0, -20)
    frame:SetMouseEnabled(true)
    self.frame = frame
    Round(frame, 24, 0, 0)(PINK[1], PINK[2], PINK[3], 0.9)
    Round(frame, 22, 2, 1)(0.13, 0.08, 0.22, 1)

    local heart = Control(frame, CT_TEXTURE)
    heart:SetTexture("RankedApi/art/heart.dds")
    heart:SetDimensions(28, 28)
    heart:SetDrawLevel(10)
    heart:SetAnchor(TOPLEFT, frame, TOPLEFT, 24, 22)
    local title = Label(frame, "ZoFontWinH1", { 1, 0.85, 0.93 })
    title:SetAnchor(TOPLEFT, frame, TOPLEFT, 62, 16)
    title:SetDimensions(260, 40)
    title:SetText("Cyrodiil")
    local close = Button(frame, 32, function() UI:Close() end)
    close:SetAnchor(TOPRIGHT, frame, TOPRIGHT, -14, 14)
    close:Set("×")

    for i = 1, ROWS do self.rows[i] = self:CreateRow(i) end
    frame:SetHandler("OnMouseWheel", function(_, delta) self:Scroll(delta) end)
    self.count = Label(frame, "ZoFontGameSmall", DIM, TEXT_ALIGN_CENTER)
    self.count:SetDimensions(LIST_W, 22)
    self.count:SetAnchor(TOPLEFT, frame, TOPLEFT, 20, 72 + ROWS * ROW_H)

    self.empty = Label(frame, "ZoFontWinH3", TEXT, TEXT_ALIGN_CENTER)
    self.empty:SetDimensions(RIGHT_W, 80)
    self.empty:SetAnchor(TOPLEFT, frame, TOPLEFT, RIGHT_X, 280)
    self.empty:SetText("Visit Cyrodiil and your session shows up here.")

    self.name = Label(frame, "ZoFontWinH2", WHITE)
    self.name:SetDimensions(RIGHT_W - 60, 32)
    self.name:SetAnchor(TOPLEFT, frame, TOPLEFT, RIGHT_X, 50)
    self.subtitle = Label(frame, "ZoFontGame", DIM)
    self.subtitle:SetDimensions(RIGHT_W, 24)
    self.subtitle:SetAnchor(TOPLEFT, frame, TOPLEFT, RIGHT_X, 84)
    local tileW = (RIGHT_W - 5 * 10) / 6
    for i = 1, 6 do
        local tile = Control(frame, CT_CONTROL)
        tile:SetDimensions(tileW, 72)
        tile:SetAnchor(TOPLEFT, frame, TOPLEFT, RIGHT_X + (i - 1) * (tileW + 10), 124)
        Round(tile, 14, 0, 3)(1, 0.8, 0.95, 0.10)
        tile.value = Label(tile, "ZoFontWinH2", WHITE, TEXT_ALIGN_CENTER)
        tile.value:SetDimensions(tileW, 36)
        tile.value:SetAnchor(TOP, tile, TOP, 0, 8)
        tile.caption = Label(tile, "ZoFontGameSmall", PINK, TEXT_ALIGN_CENTER)
        tile.caption:SetDimensions(tileW, 20)
        tile.caption:SetAnchor(TOP, tile, TOP, 0, 44)
        self.tiles[i] = tile
    end
    local gap = 28
    local columnW = (RIGHT_W - 2 * gap) / 3
    for i = 1, 3 do self.columns[i] = self:CreateColumn(RIGHT_X + (i - 1) * (columnW + gap), columnW) end

    self.state = Label(frame, "ZoFontGame", DIM)
    self.state:SetDimensions(RIGHT_W - 420, 32)
    self.state:SetAnchor(BOTTOMLEFT, frame, BOTTOMLEFT, RIGHT_X, -66)
    self.ladder = Button(frame, 170, function() C:OpenLadder() end)
    self.ladder:SetAnchor(BOTTOMRIGHT, frame, BOTTOMRIGHT, -24, -66)
    self.ladder:Set("Website ladder")
    self.upload = Button(frame, 220, function() self:Upload() end, "Opens your browser to send this session. ESO asks first.")
    self.upload:SetAnchor(RIGHT, self.ladder, LEFT, -10, 0)

    self.record = Button(frame, 190, function() C:SetRecording(not R.sv.cyroRecord) end, R.CYRO_RECORD_TIP)
    self.record:SetAnchor(BOTTOMLEFT, frame, BOTTOMLEFT, RIGHT_X, -20)
    self.auto = Button(frame, 210, function()
        R.sv.cyroAuto = not R.sv.cyroAuto
        C:Changed()
    end, R.CYRO_AUTO_TIP)
    self.auto:SetAnchor(LEFT, self.record, RIGHT, 10, 0)

    self.save = Button(frame, 90, function() self:SaveCode() end)
    self.save:SetAnchor(BOTTOMRIGHT, frame, BOTTOMRIGHT, -24, -20)
    self.save:Set("Save code")
    local backdrop = WM:CreateControlFromVirtual("RankedApi_CyrodiilCodeBackdrop", frame, "ZO_EditBackdrop")
    backdrop:SetDimensions(220, 32)
    backdrop:SetDrawLevel(5) -- above the panel
    backdrop:SetAnchor(RIGHT, self.save, LEFT, -10, 0)
    local edit = WM:CreateControlFromVirtual("RankedApi_CyrodiilCode", backdrop, "ZO_DefaultEditForBackdrop")
    edit:SetDrawLevel(6)
    edit:SetMaxInputChars(16)
    edit:SetAsPassword(true)
    edit:SetHandler("OnEnter", function() self:SaveCode() end)
    edit:SetHandler("OnEscape", function() edit:LoseFocus() end)
    self.edit = edit

    self.keybinds = {
        alignment = KEYBIND_STRIP_ALIGN_CENTER,
        { name = function() return self.session and UploadText(self.session) or "Upload" end, keybind = "UI_SHORTCUT_PRIMARY", callback = function() self:Upload() end,
          visible = function() return self:CanUpload() end },
        { name = "Website ladder", keybind = "UI_SHORTCUT_SECONDARY", callback = function() C:OpenLadder() end },
    }
    local scene = ZO_Scene:New(KEYBOARD_SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    scene:AddFragment(ZO_SimpleSceneFragment:New(top))
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            frame:SetScale(math.min(1, GuiRoot:GetWidth() * 0.96 / W, GuiRoot:GetHeight() * 0.86 / H))
            self.selected, self.offset = 1, 0
            KEYBIND_STRIP:AddKeybindButtonGroup(self.keybinds)
            self:Refresh()
        elseif newState == SCENE_HIDING then
            KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keybinds)
            ClearTooltip(InformationTooltip)
            edit:SetText("")
            edit:LoseFocus()
        end
    end)
    self.scene = scene
end

function KB:CanUpload() return self.session ~= nil and not self.session.live and R.HasCode() end

function KB:Upload()
    if self:CanUpload() then C:Upload(self.session) end
end

function KB:SaveCode()
    if SaveCode(self.edit:GetText()) then
        self.edit:SetText("")
        self.edit:LoseFocus()
    end
    self:Refresh()
end

function KB:Scroll(delta)
    self.offset = self.offset - delta
    self:Refresh()
end

function KB:Refresh()
    local list = Sessions()
    self.selected = zo_clamp(self.selected, 1, math.max(1, #list))
    self.offset = zo_clamp(self.offset, 0, math.max(0, #list - ROWS))
    local s = list[self.selected]
    self.session = s
    for i, row in ipairs(self.rows) do
        local item = list[self.offset + i]
        row:SetHidden(item == nil)
        if item then
            local selected = self.offset + i == self.selected
            row.paint(PINK[1], PINK[2], PINK[3], selected and 0.40 or 0.10)
            row.name:SetText(Campaign(item))
            row.date:SetText(item.live and "|cFF9CCBRecording|r" or GetDateStringFromTimestamp(item.startedAt))
            row.score:SetText("K / D / A   " .. Score(item))
            row.ap:SetText(Short(item.ap) .. " AP")
        end
    end
    self.count:SetText(#list > ROWS and string.format("%d to %d of %d (scroll for more)", self.offset + 1, self.offset + ROWS, #list) or "")

    self.empty:SetHidden(s ~= nil)
    self.name:SetHidden(s == nil)
    self.subtitle:SetHidden(s == nil)
    for _, tile in ipairs(self.tiles) do tile:SetHidden(s == nil) end
    if s then
        self.name:SetText(Title(s))
        self.subtitle:SetText(Subtitle(s))
        for i, t in ipairs(Tiles(s)) do
            self.tiles[i].caption:SetText(t[1])
            self.tiles[i].value:SetText(t[2])
        end
    end
    self.columns[1]:Fill(s and Combat(s) or {})
    self.columns[2]:Fill(s and Best(s) or {})
    self.columns[3]:Fill(s and Feed(s, LINES - 1) or {})
    self.state:SetText(s and State(s) or "")
    self.upload:Set(s and not s.live and UploadText(s) or "Upload", self:CanUpload())
    self.record:Set(R.sv.cyroRecord and "Recording: on" or "Recording: off")
    self.auto:Set(R.sv.cyroAuto and "Upload on leaving: on" or "Upload on leaving: off")
    self.edit:SetDefaultText(R.HasCode() and "Website code is set" or "Website code")
    KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keybinds)
end

---------------------------------------------------------------------------
-- controller and console screen
---------------------------------------------------------------------------
-- Everything is laid out full width: without a width, ESO never wraps a line.
function ZO_Tooltip:LayoutRankedApiCyrodiil(title, subtitle, lines)
    local full = self:GetStyle("fullWidth")
    local section = self:AcquireSection(self:GetStyle("bodySection"))
    if title then section:AddLine(title, self:GetStyle("title"), full) end
    if subtitle then section:AddLine(subtitle, self:GetStyle("bodyDescription"), full) end
    for _, line in ipairs(lines) do
        if line.header then
            self:AddSection(section)
            section = self:AcquireSection(self:GetStyle("bodySection"))
            section:AddLine(line.header, self:GetStyle("bodyHeader"), full)
        elseif line[2] == "" then
            section:AddLine(line[1], self:GetStyle("bodyDescription"), full)
        else
            local pair = section:AcquireStatValuePair(self:GetStyle("statValuePair"), full)
            pair:SetStat(line[1], self:GetStyle("statValuePairStat"))
            pair:SetValue(line[2], self:GetStyle("statValuePairValueSmall"), { horizontalAlignment = TEXT_ALIGN_RIGHT })
            section:AddStatValuePair(pair)
        end
    end
    self:AddSection(section)
end

-- One link as a QR code, over the two middle quarters of the screen. Links are kept
-- shorter than for a browser, so the code stays coarse enough for a phone camera.
local QR = { size = 720, maxUrl = 900 }
UI.QR = QR

function QR:IsAvailable() return LibQRCode ~= nil and type(LibQRCode.DrawQRCode) == "function" end

function QR:Show(s, part)
    local url, count = C:BuildURL(s, part, self.maxUrl)
    if not url then return end
    if not self.control then
        local top = WM:CreateTopLevelWindow("RankedApi_CyrodiilQR")
        top:SetDimensions(self.size, self.size + 50)
        top:SetAnchor(CENTER, GuiRoot, CENTER, 210, -30)
        top:SetDrawTier(DT_HIGH)
        local label = WM:CreateControl("RankedApi_CyrodiilQRLabel", top, CT_LABEL)
        label:SetFont("ZoFontGamepad34")
        label:SetColor(1, 1, 1, 1)
        label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        label:SetDimensions(self.size, 44)
        label:SetAnchor(TOP, top, TOP, 0, 0)
        local code = WM:CreateControl("RankedApi_CyrodiilQRCode", top, CT_TEXTURE)
        code:SetDimensions(self.size, self.size)
        code:SetAnchor(TOP, top, TOP, 0, 50)
        code:SetDrawTier(DT_HIGH)
        self.control, self.label, self.code = top, label, code
    end
    self.part, self.count = part, count
    self.label:SetText(count > 1 and string.format("Scan with your phone: code %d of %d", part, count) or "Scan with your phone")
    -- LibQRCode keeps the drawing of the previous code and anchors it again
    local drawing = WM:GetControlByName("RankedApi_CyrodiilQRCodeQRComposite")
    if drawing then drawing:ClearAnchors() end
    self.control:SetHidden(false)
    LibQRCode.DrawQRCode(self.code, url)
end

function QR:Hide()
    self.part = nil
    if self.control then self.control:SetHidden(true) end
end

local GP -- the class, made in UI:Initialize (the screen template is ESO's)

local function CreateGamepadClass()
    GP = ZO_Gamepad_ParametricList_Screen:Subclass()

    function GP:Initialize(control)
        local scene = ZO_Scene:New(GAMEPAD_SCENE, SCENE_MANAGER)
        scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
        scene:AddFragment(ZO_SimpleSceneFragment:New(control))
        scene:AddFragment(GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT)
        scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
        scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
        ZO_Gamepad_ParametricList_Screen.Initialize(self, control, ZO_GAMEPAD_HEADER_TABBAR_DONT_CREATE, true, scene)
        self.headerData = { titleText = "Cyrodiil", data1HeaderText = "Sessions", data2HeaderText = "Code" }
        self:GetMainList():SetOnSelectedDataChangedCallback(function()
            if self.building then return end
            QR:Hide()
            self:RefreshDetails()
        end)
    end

    function GP:Target() return self:GetMainList():GetTargetData() end

    function GP:InitializeKeybindStripDescriptors()
        local function canSend()
            local target = self:Target()
            return target ~= nil and target.session ~= nil and not target.session.live
        end
        self.keybindStripDescriptor = {
            alignment = KEYBIND_STRIP_ALIGN_LEFT,
            {
                name = function()
                    local target = self:Target()
                    if not target then return "" end
                    return target.session and UploadText(target.session) or target.actionName or ""
                end,
                keybind = "UI_SHORTCUT_PRIMARY",
                visible = function()
                    local target = self:Target()
                    return QR.part == nil and target ~= nil and (target.action ~= nil or canSend())
                end,
                enabled = function()
                    local target = self:Target()
                    return target ~= nil and (target.action ~= nil or R.HasCode())
                end,
                callback = function()
                    local target = self:Target()
                    if target.action then target.action() else C:Upload(target.session) end
                end,
            },
            {
                name = function()
                    if not QR.part then return "QR code" end
                    if QR.part < QR.count then return string.format("Next code (%d of %d)", QR.part + 1, QR.count) end
                    return "Done"
                end,
                keybind = "UI_SHORTCUT_SECONDARY",
                visible = function() return QR:IsAvailable() and canSend() end,
                enabled = function() return R.HasCode() end,
                callback = function() self:NextQR() end,
            },
        }
        ZO_Gamepad_AddBackNavigationKeybindDescriptors(self.keybindStripDescriptor, GAME_NAVIGATION_TYPE_BUTTON, function()
            if QR.part then
                QR:Hide()
                self:RefreshDetails()
            else
                SCENE_MANAGER:HideCurrentScene()
            end
        end)
    end

    function GP:NextQR()
        local s = self:Target().session
        if QR.part and QR.part >= QR.count then
            QR:Hide()
            C:MarkSent(s)
        else
            QR:Show(s, (QR.part or 0) + 1)
        end
        self:RefreshDetails()
    end

    local function Entry(text, icon)
        local entry = ZO_GamepadEntryData:New(text, icon)
        if icon then entry:SetIconTintOnSelection(true) end
        return entry
    end

    function GP:Add(entry, header)
        local list = self:GetMainList()
        if header then
            entry:SetHeader(header)
            list:AddEntryWithHeader("ZO_GamepadMenuEntryTemplate", entry)
        else
            list:AddEntry("ZO_GamepadMenuEntryTemplate", entry)
        end
    end

    function GP:AddAction(header, text, actionName, tip, action)
        local entry = Entry(text)
        entry.actionName, entry.tip, entry.action = actionName, tip, action
        self:Add(entry, header)
    end

    function GP:PerformUpdate()
        self.dirty = false
        self.building = true
        local list = self:GetMainList()
        list:Clear()
        local sessions = Sessions()
        for i, s in ipairs(sessions) do
            local entry = Entry(Title(s), ICON)
            entry:AddSubLabel(string.format("%s   %s", Score(s), GetDateStringFromTimestamp(s.startedAt)))
            entry.session = s
            self:Add(entry, i == 1 and "Sessions (kills / deaths / assists)" or nil)
        end
        self:AddAction("Options", R.HasCode() and "Change website code" or "Enter website code", "Enter",
            "The key the website shows after you log in. It signs your uploads.", function() ZO_Dialogs_ShowGamepadDialog(CODE_DIALOG) end)
        self:AddAction(nil, R.sv.cyroRecord and "Recording: on" or "Recording: off", "Change", R.CYRO_RECORD_TIP,
            function() C:SetRecording(not R.sv.cyroRecord) end)
        self:AddAction(nil, R.sv.cyroAuto and "Upload on leaving: on" or "Upload on leaving: off", "Change", R.CYRO_AUTO_TIP, function()
            R.sv.cyroAuto = not R.sv.cyroAuto
            C:Changed()
        end)
        self:AddAction(nil, "Website ladder", "Open", "Opens the Cyrodiil ladder in your browser.", function() C:OpenLadder() end)
        list:Commit()
        self.building = false
        self.headerData.data1Text = tostring(#C:GetSessions())
        self.headerData.data2Text = R.HasCode() and "Set" or "Not set"
        ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
        self:RefreshDetails()
    end

    function GP:RefreshDetails()
        GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
        GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
        local target = self:Target()
        if target and target.tip then
            GAMEPAD_TOOLTIPS:LayoutTextBlockTooltip(GAMEPAD_LEFT_TOOLTIP, target.tip)
        elseif target and target.session and not QR.part then
            local s = target.session
            local lines = Tiles(s)
            for _, line in ipairs(Combat(s)) do lines[#lines + 1] = line end
            GAMEPAD_TOOLTIPS:LayoutRankedApiCyrodiil(GAMEPAD_LEFT_TOOLTIP, Title(s), Subtitle(s) .. "\n" .. State(s), lines)
            local more = Best(s)
            for _, line in ipairs(Feed(s, 8)) do more[#more + 1] = line end
            GAMEPAD_TOOLTIPS:LayoutRankedApiCyrodiil(GAMEPAD_RIGHT_TOOLTIP, nil, nil, more)
        end
        self:RefreshKeybinds()
    end

    function GP:OnShowing() self:PerformUpdate() end

    function GP:OnHide()
        QR:Hide()
        GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
        GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
    end
end

-- The website code with ESO's controller text field (the on-screen keyboard on consoles).
local function RegisterCodeDialog()
    local code, edit = "", nil
    local function close()
        if edit then
            edit.textChangedCallback = nil
            edit:SetText("")
        end
        ZO_Dialogs_ReleaseDialogOnButtonPress(CODE_DIALOG)
    end
    ZO_Dialogs_RegisterCustomDialog(CODE_DIALOG, {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
        canQueue = true,
        blockDialogReleaseOnPress = true,
        title = { text = "Website code" },
        mainText = { text = "Log in on the website and enter the key it shows you." },
        setup = function(dialog)
            code = ""
            dialog:setupFunc()
        end,
        parametricList = {
            {
                template = "ZO_Gamepad_GenericDialog_Parametric_TextFieldItem",
                templateData = {
                    textChangedCallback = function(control) code = control:GetText() end,
                    setup = function(control, data, selected)
                        control.highlight:SetHidden(not selected)
                        edit = control.editBoxControl
                        edit.textChangedCallback = data.textChangedCallback
                        edit:SetDefaultText("16 letters and digits")
                        edit:SetText(code)
                        data.control = control
                    end,
                    narrationText = ZO_GetDefaultParametricListEditBoxNarrationText,
                },
            },
        },
        buttons = {
            { keybind = "DIALOG_PRIMARY", text = "Type", callback = function() if edit then edit:TakeFocus() end end },
            { keybind = "DIALOG_SECONDARY", text = "Save", callback = function() if SaveCode(code) then close() end end },
            { keybind = "DIALOG_NEGATIVE", text = SI_DIALOG_CANCEL, callback = close },
        },
    })
end

---------------------------------------------------------------------------
-- both
---------------------------------------------------------------------------
function UI:IsShowing() return SCENE_MANAGER:IsShowing(KEYBOARD_SCENE) or SCENE_MANAGER:IsShowing(GAMEPAD_SCENE) end

function UI:Open()
    if self:IsShowing() then return end
    if IsInGamepadPreferredMode() then
        SCENE_MANAGER:Push(GAMEPAD_SCENE)
    else
        if not KB.control then KB:Create() end
        SCENE_MANAGER:Push(KEYBOARD_SCENE)
    end
end

function UI:Close()
    if self:IsShowing() then SCENE_MANAGER:HideCurrentScene() end
end

function UI:Toggle()
    if self:IsShowing() then self:Close() else self:Open() end
end

-- A kill, AP, a fight, an upload or a setting: show it if the screen is open.
function UI:Refresh()
    if KB.scene and KB.scene:IsShowing() then
        KB:Refresh()
    elseif self.gamepad and self.gamepad.scene:IsShowing() and not QR.part then
        self.gamepad:PerformUpdate()
    end
end

function UI:Initialize()
    CreateGamepadClass()
    self.gamepad = GP:New(RankedApi_CyrodiilGamepadTopLevel)
    RegisterCodeDialog()

    local previous = R.OnRecordsChanged -- also called when the website code changes
    R.OnRecordsChanged = function()
        if previous then previous() end
        UI:Refresh()
    end

    -- next to "Ranked" in the gamepad Activity Finder (see Gamepad.lua)
    local root = ZO_ACTIVITY_FINDER_ROOT_GAMEPAD
    if root and root.AddCategory then
        root:AddCategory({ name = "Ranked Cyrodiil", menuIcon = ICON, disabledMenuIcon = ICON, sceneName = GAMEPAD_SCENE,
            tooltipDescription = "Your Cyrodiil sessions: kills, deaths, Alliance Points and damage. Upload them to the website." }, 151)
    end
end

ZO_CreateStringId("SI_BINDING_NAME_RANKED_API_CYRODIIL", "Open the Cyrodiil screen")
function RankedApi_ToggleCyrodiil() UI:Toggle() end
SLASH_COMMANDS["/cyroui"] = function() UI:Toggle() end
