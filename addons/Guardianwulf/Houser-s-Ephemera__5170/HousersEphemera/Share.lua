-- Houser's Ephemera: share codes.
-- A code holds every paper you wrote for one home, as plain text: only titles, words and the editor's
-- choices (keys from its lists), never anything that runs. Visitors paste it in with /ephemera import.
-- Discord messages stop at 2,000 characters, so long codes are cut into numbered parts.
local HE = HousersEphemera
local S = {}
HE.Share = S

local VERSION = "EPH1"
local PART_SIZE = 1800                    -- leaves room under Discord's 2,000-character limit
-- the fields a paper may carry, in a fixed order (title and body are free text; the rest are list keys)
local FIELDS = { "title", "body", "paper", "voice", "size", "ink", "overlay", "spot", "seal", "corner", "glow", "glowMode",
                 "guild", "guildName", "story", "storyRating", "overlay2" }   -- overlay2 (Dec 8 2026) goes last: older versions just ignore it   -- guild: the Guild Finder listing an "Apply to join" line opens (Dec 6 2026)

local function say(msg) d("|c9fd6ff[Ephemera]|r " .. msg) end

-- escape the few characters the code uses as separators, plus line breaks
local function esc(s) return (tostring(s or ""):gsub("[%%|~;\n\r]", function(c) return string.format("%%%02X", c:byte()) end)) end
local function unesc(s) return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end

-- a short checksum so the parts of one code can find each other (and a mangled paste is caught)
local function checksum(s)
    local h = 5381
    for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end
    return string.format("%08x", h)
end

-- Codes are wrapped in base64 (letters, digits, + and /): the story can't be read (no spoilers in a
-- Discord channel) and Discord has nothing to turn into italics, strike-through or emoji.
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64IDX = {}
for i = 1, 64 do B64IDX[B64:sub(i, i)] = i - 1 end
local function b64enc(s)
    local out = {}
    for i = 1, #s, 3 do
        local a, b, c = s:byte(i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        local c1, c2, c3, c4 = math.floor(n / 262144) % 64, math.floor(n / 4096) % 64, math.floor(n / 64) % 64, n % 64
        out[#out + 1] = B64:sub(c1 + 1, c1 + 1) .. B64:sub(c2 + 1, c2 + 1)
            .. (b and B64:sub(c3 + 1, c3 + 1) or "=") .. (c and B64:sub(c4 + 1, c4 + 1) or "=")
    end
    return table.concat(out)
end
local function b64dec(s)
    s = s:gsub("[^%w%+/=]", "")
    if #s % 4 ~= 0 then return nil end
    local out = {}
    for i = 1, #s, 4 do
        local q = { s:byte(i, i + 3) }
        local v, pad = 0, 0
        for k = 1, 4 do
            local ch = string.char(q[k])
            if ch == "=" then pad = pad + 1; v = v * 64
            else local x = B64IDX[ch]; if not x then return nil end; v = v * 64 + x end
        end
        local b1, b2, b3 = math.floor(v / 65536) % 256, math.floor(v / 256) % 256, v % 256
        out[#out + 1] = string.char(b1) .. (pad < 2 and string.char(b2) or "") .. (pad < 1 and string.char(b3) or "")
    end
    return table.concat(out)
end
S._b64enc, S._b64dec = b64enc, b64dec

---------------------------------------------------------------- building a code
function S.Encode(owner, houseId, papers)
    local entries = {}
    local numbers = {}
    for n in pairs(papers) do numbers[#numbers + 1] = n end
    table.sort(numbers)
    for _, n in ipairs(numbers) do
        local spec, cols = papers[n], { tostring(n) }
        for _, f in ipairs(FIELDS) do cols[#cols + 1] = esc(spec[f]) end
        entries[#entries + 1] = table.concat(cols, ";")
    end
    local body = table.concat({ VERSION, esc(owner), tostring(houseId), table.concat(entries, "~") }, "|")
    -- what people see and paste: EPH1:<base64>:<checksum>
    return "EPH1:" .. b64enc(body) .. ":" .. checksum(body)
end

-- cut a code into Discord-sized parts: "EPH1P:<checksum>:<i>:<count>:<piece>"
function S.Split(code)
    if #code <= PART_SIZE then return { code } end
    local id = code:sub(-8)
    local pieces = {}
    for i = 1, #code, PART_SIZE do pieces[#pieces + 1] = code:sub(i, i + PART_SIZE - 1) end
    local parts = {}
    for i, p in ipairs(pieces) do parts[i] = string.format("EPH1P:%s:%d:%d:%s", id, i, #pieces, p) end
    return parts
end

---------------------------------------------------------------- reading a code
local function validKey(field, key)
    if key == "" then return nil end
    if field == "glow" then return HE.GLOWS[key] and key or nil end
    if field == "glowMode" then return key end
    if field == "guild" then return key:match("^%d+$") end
    if field == "guildName" then return key:sub(1, 60) end
    if field == "story" then return key:match("^%d+$") end
    local list = HE.CHOICE_LISTS[field]
    if not list then return nil end
    for _, item in ipairs(list) do if item.key == key then return key end end
    return nil                            -- unknown choice (e.g. from a newer version): fall back to the default
end

S.ValidKey = validKey      -- walk-in papers (Walkin.lua) check choices the same way

function S.Decode(code)
    code = (code or ""):gsub("%s", "")                 -- Discord or chat may add line breaks; they're not part of the code
    local packed, sum = code:match("^EPH1:([%w%+/=]+):(%x%x%x%x%x%x%x%x)$")
    if not packed then return nil, "That isn't a whole Houser's Ephemera code (it should start with EPH1: and end with a short check)." end
    local body = b64dec(packed)
    if not body or checksum(body) ~= sum then return nil, "That code is incomplete or was changed (the check didn't match)." end
    local ver, owner, house, list = body:match("^([^|]*)|([^|]*)|([^|]*)|(.*)$")
    if ver ~= VERSION then return nil, "That isn't a Houser's Ephemera code (or it's from a newer version)." end
    owner, house = unesc(owner), tonumber(house)
    if not house or owner == "" then return nil, "That code is missing its home." end
    local papers, count = {}, 0
    for entry in list:gmatch("[^~]+") do
        local cols = {}
        for c in (entry .. ";"):gmatch("([^;]*);") do cols[#cols + 1] = c end
        local n = tonumber(cols[1])
        if n and n >= 1 and n <= 85 then
            local spec = HE.NewSpec()
            for i, f in ipairs(FIELDS) do
                local v = unesc(cols[i + 1] or "")
                if f == "title" then spec.title = v:sub(1, 80)
                elseif f == "body" then spec.body = v:sub(1, 4000)
                else spec[f] = validKey(f, v) or spec[f] end
            end
            if not cols[13] or cols[13] == "" then spec.glowMode = nil end
            papers[n] = spec
            count = count + 1
        end
    end
    if count == 0 then return nil, "That code has no papers in it." end
    return { owner = owner, house = house, papers = papers, count = count }
end

local buffer = {}       -- parts collected so far: buffer[id] = { count = N, pieces = { [i] = text } }

-- accepts a whole code or one part at a time; returns the result, or nil + a message
function S.Accept(text)
    text = (text or ""):gsub("%s", "")
    local id, i, n, piece = text:match("^EPH1P:(%x+):(%d+):(%d+):(.*)$")
    if id then
        i, n = tonumber(i), tonumber(n)
        local b = buffer[id] or { count = n, pieces = {} }
        buffer[id] = b
        b.pieces[i] = piece
        local have = 0
        for k = 1, b.count do if b.pieces[k] then have = have + 1 end end
        if have < b.count then
            return nil, string.format("Got part %d of %d. Paste the next part and press Import again.", i, b.count), true
        end
        local whole = {}
        for k = 1, b.count do whole[k] = b.pieces[k] end
        buffer[id] = nil
        text = table.concat(whole)
    end
    return S.Decode(text)
end

local function homeName(houseId)
    local id = tonumber(houseId) and GetCollectibleIdForHouse(tonumber(houseId))
    local name = id and id ~= 0 and GetCollectibleName(id)
    if name and name ~= "" then return zo_strformat("<<1>>", name) end
    return "home " .. tostring(houseId)
end

function S.Store(result)
    local key = result.owner .. "/" .. result.house
    HE.sv.imported[key] = HE.sv.imported[key] or {}
    for n, spec in pairs(result.papers) do
        local old = HE.sv.imported[key][n]
        if old then HE.ForgetComposed(old) end
        HE.sv.imported[key][n] = spec
    end
    if GetCurrentZoneHouseId() ~= 0 then HE.Scan() end
    return string.format("Imported %d paper%s for %s's %s. Visit to find them!", result.count, result.count == 1 and "" or "s",
        result.owner, homeName(result.house))
end

---------------------------------------------------------------- windows
local win
local function build()
    win = WINDOW_MANAGER:CreateTopLevelWindow("HousersEphemeraShare")
    win:SetDimensions(620, 440)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    win:SetMovable(true); win:SetMouseEnabled(true); win:SetClampedToScreen(true); win:SetHidden(true)
    local bg = WINDOW_MANAGER:CreateControlFromVirtual("HousersEphemeraShareBG", win, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(win)
    win.title = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    win.title:SetFont("ZoFontWinH2"); win.title:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 14)
    win.help = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    win.help:SetFont("ZoFontGameSmall"); win.help:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 50); win.help:SetWidth(580)
    local ebg = WINDOW_MANAGER:CreateControlFromVirtual("HousersEphemeraShareBoxBG", win, "ZO_EditBackdrop")
    ebg:SetDimensions(580, 250); ebg:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 100)
    win.box = WINDOW_MANAGER:CreateControlFromVirtual("HousersEphemeraShareBox", ebg, "ZO_DefaultEditMultiLineForBackdrop")
    win.box:SetMaxInputChars(PART_SIZE + 200)
    win.box:SetMultiLine(true)
    win.status = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    win.status:SetFont("ZoFontGameSmall"); win.status:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 356); win.status:SetWidth(580)
    local function btn(name, text, x, fn)
        local b = WINDOW_MANAGER:CreateControlFromVirtual("HousersEphemeraShare" .. name, win, "ZO_DefaultButton")
        b:SetDimensions(130, 28); b:ClearAnchors(); b:SetAnchor(TOPLEFT, win, TOPLEFT, x, 392)
        b:SetText(text); b:SetHandler("OnClicked", fn)
        return b
    end
    win.prev = btn("Prev", "< Part", 20, function() S.ShowPart(win.part - 1) end)
    win.next = btn("Next", "Part >", 160, function() S.ShowPart(win.part + 1) end)
    win.import = btn("Import", "Import", 330, function()
        local result, msg, waiting = S.Accept(win.box:GetText())
        if result then
            msg = S.Store(result); win.box:SetText("")
            say(msg)
        elseif waiting then
            win.box:SetText("")
        end
        win.status:SetText(msg or "")
    end)
    btn("Close", "Close", 470, function()
        win:SetHidden(true)
        if SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui") then SetGameCameraUIMode(false) end
    end)
end

function S.ShowPart(i)
    if not win.parts then return end
    win.part = math.max(1, math.min(#win.parts, i))
    win.box:SetText(win.parts[win.part])
    win.status:SetText(#win.parts > 1 and string.format("Part %d of %d. Copy it (click, Ctrl+A, Ctrl+C), post it, then show the next part.", win.part, #win.parts)
        or "Click in the box, press Ctrl+A then Ctrl+C, and paste it wherever you share (Discord, a forum post...).")
    win.box:TakeFocus(); win.box:SelectAll()
end

function S.OpenExport()
    if GetCurrentZoneHouseId() == 0 then say("Go to the home whose papers you want to share.") return end
    local key = HE.HouseKey()
    local mine = HE.sv.mine[key]
    if not mine or next(mine) == nil then say("You haven't written any papers for this home yet (/ephemera write).") return end
    if not win then build() end
    local owner, house = key:match("^(.-)/(%d+)$")
    local count = 0
    for _ in pairs(mine) do count = count + 1 end
    win.parts = S.Split(S.Encode(owner, tonumber(house), mine))
    win.title:SetText("Share this home's papers")
    win.help:SetText(string.format("%d paper%s from %s's %s. Visitors paste this code with /ephemera import.", count, count == 1 and "" or "s", owner, homeName(tonumber(house))))
    win.prev:SetHidden(#win.parts < 2); win.next:SetHidden(#win.parts < 2); win.import:SetHidden(true)
    win:SetHidden(false); SetGameCameraUIMode(true)
    S.ShowPart(1)
end

function S.OpenImport()
    if not win then build() end
    win.parts = nil
    win.title:SetText("Import papers")
    win.help:SetText("Paste a Houser's Ephemera code below (Ctrl+V) and press Import. Long codes come in parts: paste and import each one in turn.")
    win.prev:SetHidden(true); win.next:SetHidden(true); win.import:SetHidden(false)
    win.box:SetText(""); win.status:SetText("")
    win:SetHidden(false); SetGameCameraUIMode(true)
    win.box:TakeFocus()
end
