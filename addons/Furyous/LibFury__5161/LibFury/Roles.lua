-- Role toolsets: Fury's Tank, Healer and DPS Toolset tell the library that they are here, so two or
-- three of them can act as one.

local L = LibFury

local Roles = { order = { "tank", "healer", "dps" }, list = {}, rows = {}, windows = {} }
L.Roles = Roles
local ROLE_LFG = { tank = LFG_ROLE_TANK, healer = LFG_ROLE_HEAL, dps = LFG_ROLE_DPS }

function Roles.Register(role, def)
    if ROLE_LFG[role] and type(def) == "table" then Roles.list[role] = def end
end

function Roles.Count()
    local count = 0
    for _ in pairs(Roles.list) do count = count + 1 end
    return count
end

function Roles.Follow()
    return L.sv ~= nil and L.sv.followRole == true and Roles.Count() >= 2
end

local function RefreshRows()
    local on = Roles.Follow()
    for _, row in ipairs(Roles.rows) do ZO_CheckButton_SetCheckState(row.box, on) end
end

function Roles.SetFollow(on)
    if not L.sv then return end
    L.sv.followRole = on == true
    for _, def in pairs(Roles.list) do
        if def.refresh then def.refresh() end
    end
    RefreshRows()
end

-- Closes the role windows that are open. Returns what opens them again, or nil when none was open.
function Roles.StepAside()
    local open = {}
    for role, win in pairs(Roles.windows) do
        local def = Roles.list[role]
        if def and def.hide and def.show and not win:IsHidden() then
            open[#open + 1] = def
            def.hide()
        end
    end
    if #open == 0 then return nil end
    return function()
        for _, def in ipairs(open) do def.show() end
    end
end

function Roles.Row(T, win, role)
    Roles.windows[role] = win
    if Roles.Count() < 2 or win.furyRoleRow then return win.furyRoleRow end
    local name = win:GetName() .. "Roles"
    local row = WINDOW_MANAGER:CreateControl(name, win, CT_CONTROL)
    row:SetAnchor(BOTTOMLEFT, win, TOPLEFT, 0, -2)
    row:SetMouseEnabled(true)
    local bg = T.Rect(name .. "Bg", row, T.PANEL, DL_BACKGROUND, 1)
    bg:SetAnchorFill(row)
    bg:SetAlpha(0.92)
    local x = 12
    for _, key in ipairs(Roles.order) do
        if Roles.list[key] then
            local tab = T.Tab(name .. key, row)
            tab:SetText(GetString("SI_LFGROLE", ROLE_LFG[key]))
            local width = tab:GetLabelControl():GetTextWidth() + 24
            tab:SetDimensions(width, 30)
            tab:SetAnchor(LEFT, row, LEFT, x, 0)
            x = x + width + 6
            T.TabActive(tab, key == role)
            if key ~= role then
                tab:SetHandler("OnClicked", function()
                    local own, other = Roles.list[role], Roles.list[key]
                    if own and own.hide then own.hide() end
                    if other and other.show then other.show() end
                end)
            end
        end
    end
    -- "Follow my group role": the game's own check box and its words.
    local box = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Follow", row, "ZO_CheckButton")
    box:SetDimensions(20, 20)
    box:SetAnchor(LEFT, row, LEFT, x + 14, 0)
    local words = WINDOW_MANAGER:CreateControl(name .. "FollowWords", row, CT_LABEL)
    words:SetFont(T.Font(L.FONT_16))
    T.Paint(words, T.SUB)
    words:SetText(GetString(SI_LIBFURY_FOLLOW_ROLE))
    words:SetAnchor(LEFT, box, RIGHT, 8, 0)
    words:SetMouseEnabled(true)
    T.Tip(words, GetString(SI_LIBFURY_FOLLOW_ROLE_TIP))
    ZO_CheckButton_SetCheckState(box, Roles.Follow())
    ZO_CheckButton_SetToggleFunction(box, function(_, checked) Roles.SetFollow(checked == true) end)
    row:SetDimensions(x + 14 + 20 + 8 + words:GetTextWidth() + 14, 36)
    row.box = box
    Roles.rows[#Roles.rows + 1] = row
    win.furyRoleRow = row
    return row
end

-- One fight, every side. A toolset may give Register a `fight` function:
--   def.fight(from, to)  the lines (texts) of its own saved fight whose END time stamp lies
--                        between from and to (seconds, GetTimeStamp), or nil when it has none.
function Roles.Pick(fights, from, to, field)
    if type(fights) ~= "table" then return nil end
    local middle, best, bestGap = (from + to) / 2, nil, nil
    for _, rec in ipairs(fights) do
        local at = rec[field]
        if type(at) == "number" and at >= from and at <= to then
            local gap = math.abs(at - middle)
            if not bestGap or gap < bestGap then best, bestGap = rec, gap end
        end
    end
    return best
end

local SAME_FIGHT = 15   -- seconds: two toolsets' end stamps of one fight are this close

function Roles.Sides(role, stamp)
    local sides = {}
    if type(stamp) ~= "number" then return sides end
    local pad = SAME_FIGHT
    for _, key in ipairs(Roles.order) do
        local def = Roles.list[key]
        if key ~= role and def and def.fight then
            local lines = def.fight(stamp - pad, stamp + pad)
            if lines and #lines > 0 then
                sides[#sides + 1] = { role = key, lines = lines,
                    title = string.format(GetString(SI_LIBFURY_SAME_FIGHT), GetString("SI_LFGROLE", ROLE_LFG[key])) }
            end
        end
    end
    return sides
end

--   def.open(from, to)   opens that toolset's Fights tab on its saved fight in the window; true
--                        when it had one.
function Roles.OpenFight(stamp, seconds)
    if type(stamp) ~= "number" then return false end
    local pad = (seconds or 0) + 30
    local mine = IsUnitGrouped("player") and GetGroupMemberSelectedRole("player") or GetSelectedLFGRole()
    local order = {}
    for _, key in ipairs(Roles.order) do
        if ROLE_LFG[key] == mine then order[#order + 1] = key end
    end
    for _, key in ipairs(Roles.order) do
        if ROLE_LFG[key] ~= mine then order[#order + 1] = key end
    end
    for _, key in ipairs(order) do
        local def = Roles.list[key]
        if def and def.open and def.open(stamp - SAME_FIGHT, stamp + SAME_FIGHT) then return true end
    end
    if seconds and seconds > 0 then
        for _, key in ipairs(order) do
            local def = Roles.list[key]
            if def and def.open and def.open(stamp - pad, stamp + pad) then return true end
        end
    end
    return false
end

--   def.card()           this toolset's newest Qualification Card of the account that is logged
--                        in: { tier = 1..3, time = stamp, code = "...", verify = "/fdps verify" },
--                        or nil when there is none.
local ROLE_LETTER = { tank = "T", healer = "H", dps = "D" }

function Roles.AllCode()
    local parts = {}
    for _, key in ipairs(Roles.order) do
        local def = Roles.list[key]
        local card = def and def.card and def.card()
        if card and card.code then parts[#parts + 1] = ROLE_LETTER[key] .. ":" .. card.code end
    end
    if #parts < 2 then return nil end
    return table.concat(parts, "/")
end

function Roles.IsAllCode(code)
    return type(code) == "string" and string.match(code, "^[THD]:") ~= nil
end

local LETTER_ROLE = { T = "tank", H = "healer", D = "dps" }

function Roles.CheckAll(code, account)
    local out = {}
    for part in string.gmatch(code, "[^/]+") do
        local letter, one = string.match(part, "^([THD]):(.+)$")
        local key = letter and LETTER_ROLE[letter]
        if key then
            local def = Roles.list[key]
            local role = GetString("SI_LFGROLE", ROLE_LFG[key])
            if #out > 0 then out[#out + 1] = "" end
            out[#out + 1] = "== " .. role .. " =="
            if def and def.check then
                out[#out + 1] = def.check(one, account)
            else
                out[#out + 1] = string.format(GetString(SI_LIBFURY_CARD_NEEDS), role)
            end
        end
    end
    return table.concat(out, "\n")
end

-- The plumbing of the qualification tests was written out three times, once in each role toolset. It
-- lives here once now. Each toolset keeps what is its own: its key, what it packs into a code, its
-- checks and its card.
function L.Clock(ms)
    local s = math.floor(math.max(ms or 0, 0) / 1000)
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

function Roles.TrimCards(cards, field, keep)
    local loose = 0
    for i = 1, #cards do
        if not cards[i][field] then loose = loose + 1 end
    end
    for i = #cards, 1, -1 do
        if loose <= keep then break end
        if not cards[i][field] then
            table.remove(cards, i)
            loose = loose - 1
        end
    end
end

do
    local ALPHABET = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"   -- no I, L, O, U: nothing to mix up
    local BASE_TIME = 1767225600                         -- 2026-01-01 00:00 UTC

    local function Hash(text, mod)
        local h = 7
        for i = 1, #text do h = (h * 131 + string.byte(text, i)) % mod end
        return h
    end

    local function Encode(n, chars)
        local out = {}
        for i = chars, 1, -1 do
            local d = n % 32
            out[i] = string.sub(ALPHABET, d + 1, d + 1)
            n = (n - d) / 32
        end
        return table.concat(out)
    end

    local function Decode(text)
        local n = 0
        for i = 1, #text do
            local at = string.find(ALPHABET, string.sub(text, i, i), 1, true)
            if not at then return nil end
            n = n * 32 + at - 1
        end
        return n
    end

    function Roles.Code(key)
        local C = {}
        local function Check(a, b0, account)
            return Hash(key .. ":" .. a .. ":" .. b0 .. ":" .. zo_strlower(account), 1048573)
        end
        function C.Minutes(time)
            return math.max(math.floor((time - BASE_TIME) / 60), 0) % 4194304
        end
        function C.Time(minutes) return BASE_TIME + minutes * 60 end
        function C.Make(a, number, account)
            local b0 = (number % 4096) * 65536 + Hash(zo_strlower(account), 65521)
            local b = b0 * 1048576 + Check(a, b0, account)
            local text = Encode(a, 8) .. Encode(b, 10)
            return string.sub(text, 1, 6) .. "-" .. string.sub(text, 7, 12) .. "-" .. string.sub(text, 13, 18)
        end
        function C.Read(code, account)
            code = zo_strupper(code or "")
            code = string.gsub(code, "[%s%-]", "")
            code = string.gsub(code, "O", "0")
            code = string.gsub(code, "[IL]", "1")
            if #code ~= 18 then return nil, "length" end
            local a, b = Decode(string.sub(code, 1, 8)), Decode(string.sub(code, 9, 18))
            if not a or not b then return nil, "letter" end
            local check = b % 1048576
            local b0 = (b - check) / 1048576
            if Check(a, b0, account) ~= check then return nil, "mismatch" end
            return a, math.floor(b0 / 65536)
        end
        return C
    end
end

function Roles.CardLines(T, verify)
    if Roles.Count() < 2 then return nil end
    local levels = { GetString(SI_LIBFURY_W_BASIC), GetString(SI_LIBFURY_W_ADVANCED), GetString(SI_LIBFURY_W_EXPERT) }
    local lines = {}
    for _, key in ipairs(Roles.order) do
        local def = Roles.list[key]
        if def then
            local role = GetString("SI_LFGROLE", ROLE_LFG[key])
            local card = def.card and def.card()
            if card then
                lines[#lines + 1] = string.format("%s: %s · %s · %s %s %s", role, levels[card.tier] or "",
                    T.DateTime(card.time), card.verify or "", card.code or "", GetDisplayName())
            else
                lines[#lines + 1] = string.format(GetString(SI_LIBFURY_CARD_NONE), role)
            end
        end
    end
    local all = verify and Roles.AllCode()
    if all then
        lines[#lines + 1] = string.format(GetString(SI_LIBFURY_CARD_ONE_CODE), verify, all, GetDisplayName())
    end
    return { title = GetString(SI_LIBFURY_CARDS_ALL), lines = lines }
end

function Roles.Build()
    local armory = FurysArmory
    if type(armory) == "table" and type(armory.CurrentBuildName) == "function" then
        local name = armory.CurrentBuildName()
        if type(name) == "string" and name ~= "" then return name end
    end
    return nil
end
