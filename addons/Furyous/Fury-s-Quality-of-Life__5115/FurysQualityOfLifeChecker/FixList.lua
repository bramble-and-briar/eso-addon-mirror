-- Fury's Addon Checker: the texts to copy. Copy fix list = the same text as the helper's fix list (always English,
-- tabs between the columns) for the rows the list shows now, then what was seen in game for those addons. Copy
-- errors = the errors shown, with their stacks, with names left out. A long text comes in parts: the game's text box
-- holds only so much.

local C = FurysQualityOfLifeChecker
local S = C.S

local PART_CHARS = 20000
local LEVEL_WORDS = { "MUST", "SHOULD", "TIDY" }
local INTRO = {
    "For an AI assistant: fix every line below, in the file and at the line given. Change nothing else.",
    "Keep what the addon does the same unless a fix says otherwise. Do the MUST lines first.",
    "When done, list what you changed per file. This list comes from reading the code, not from running it:",
    "the addon still has to be tried in game.",
}
-- Seen in game: errors per addon, the slowest functions of the recording shown in Speed (at least this share of the
-- time all addons took), and a load slower than LOAD_MS. Freezes stay out: they belong to no addon.
local ERROR_ROWS = 10
local SLOW_ROWS = 5
local SLOW_SHARE = 0.01
local LOAD_MS = 100
local ERROR_TEXT = 240
local LOAD_FIX = "Make windows and lists the first time they are opened, not at load."

local function Cell(text) return (string.gsub(text or "", "[\t\r\n]", " ")) end

local function FileName(row, several)
    if not several then return row.file end
    if row.file == "(folder)" then return row.addon .. "/" end
    return row.addon .. "/" .. row.file
end

local function Row(row, several)
    local found = C.Fill(C.EnglishText(row.rule, "found"), row.args)
    local fix = C.Fill(C.EnglishText(row.rule, "fix"), row.args)
    return table.concat({ LEVEL_WORDS[row.level], Cell(FileName(row, several)), row.line > 0 and tostring(row.line) or "-",
        row.rule, Cell(found), Cell(fix) }, "\t")
end

local function When(ts) return os.date("%Y-%m-%d %H:%M", ts) end

-- 1310.4 gives "1,310": the fix list is English.
local function Number(n)
    local text = tostring(math.floor((n or 0) + 0.5))
    while true do
        local changed
        text, changed = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1,%2")
        if changed == 0 then return text end
    end
end

local function Key(name) return zo_strlower(tostring(name or "")) end

-- The findings the helper wrote for one addon.
local function FindingsOf(results, addon)
    for _, a in ipairs(results and results.addons or {}) do
        if Key(a.name) == Key(addon) then return type(a.findings) == "table" and a.findings or {} end
    end
    return {}
end

-- The most serious Code check finding of an addon's file on one line, for an error row.
local function FindingOnLine(results, addon, file, line)
    local best
    for _, f in ipairs(line > 0 and FindingsOf(results, addon) or {}) do
        local level = tonumber(f[2]) or 3
        if tonumber(f[4]) == line and Key(f[3]) == Key(file) and (not best or level < best.level) then
            best = { rule = tostring(f[1]), file = tostring(f[3]), line = line, level = level }
        end
    end
    return best
end

local function SeeRow(finding)
    return string.format("See the %s row for %s line %d.", finding.rule, finding.file, finding.line)
end

-- "Name (path:line)" gives Name, path, line; a game function an addon called has no place.
local function Place(n)
    local name, file, line = string.match(n or "", "^(.-) %(([^()]+):(%d+)%)$")
    if name then return name, file, tonumber(line) end
    return n or "?", nil, nil
end

-- seen.rows hold the six cells with the addon in front; seen.facts say what they come from; seen.stacks the
-- errors' stacks.
local function ErrorRow(seen, e, results)
    local finding = FindingOnLine(results, e.addon, e.file, e.line)
    local hasStack = #(e.stack or {}) > 0
    local fix = "-"
    if finding then
        fix = SeeRow(finding)
    elseif hasStack then
        fix = "Read its stack under STACKS below."
    end
    local text = C.Short(Cell(e.text), ERROR_TEXT)
    local found = e.n == 1 and text .. ", seen once." or string.format("%s, seen %s times.", text, Number(e.n))
    seen.rows[#seen.rows + 1] = { e.addon, "ERROR", e.file ~= "" and e.file or "(folder)", e.line, "lua-error",
        found, fix }
    if hasStack then
        seen.stacks[#seen.stacks + 1] = { e = e, where = e.addon .. "/" .. e.file .. ":" .. e.line }
    end
end

-- The errors of these addons, the most frequent first.
local function AddErrors(seen, wanted, results)
    local errors, perAddon, first, last = {}, {}, nil, nil
    for _, e in ipairs(C.SV().errors or {}) do
        if wanted[Key(e.addon)] then errors[#errors + 1] = e end
    end
    table.sort(errors, function(a, b) return a.n > b.n end)
    for _, e in ipairs(errors) do
        perAddon[e.addon] = (perAddon[e.addon] or 0) + 1
        if perAddon[e.addon] <= ERROR_ROWS then
            ErrorRow(seen, e, results)
            first = math.min(first or e.first, e.first)
            last = math.max(last or e.last, e.last)
        end
    end
    if first and When(first) == When(last) then
        seen.facts[#seen.facts + 1] = "errors noted " .. When(first)
    elseif first then
        seen.facts[#seen.facts + 1] = string.format("errors noted %s to %s", When(first), When(last))
    end
end

local function SlowRow(seen, run, f)
    local name, file, line = Place(f.n)
    local link = file and C.FindingFor(run, f)
    local what = file and name or ("Game function " .. name .. ", called by this addon")
    local found = string.format("%s: %s ms in a %d s recording, %s calls.", what, Number(f.own), run.seconds or 0,
        Number(f.calls))
    seen.rows[#seen.rows + 1] = { f.k, "SLOW", file or "(folder)", line or 0, "slow-function", found,
        link and SeeRow(link) or "-" }
end

-- The slowest functions of these addons in the recording shown in Speed.
local function AddSlow(seen, wanted, run)
    if not run then return end
    local slow, least = {}, (run.total or 0) * SLOW_SHARE
    for _, f in ipairs(run.funcs) do
        if wanted[Key(f.k)] and f.own >= least then
            slow[f.k] = (slow[f.k] or 0) + 1
            if slow[f.k] <= SLOW_ROWS then SlowRow(seen, run, f) end
        end
    end
    for _, a in ipairs(run.addons) do
        if wanted[Key(a.k)] then
            seen.facts[#seen.facts + 1] = string.format("one %d second recording, %s", run.seconds or 0, When(run.time))
            return
        end
    end
end

-- A slow load of these addons in the load shown in Load times.
local function AddLoad(seen, wanted, load)
    if not load then return end
    local covered = false
    for _, a in ipairs(load.addons) do
        if wanted[Key(a.k)] and a.ms > LOAD_MS then
            local title = C.Theme.PlainText(load.titles and load.titles[a.k] or a.k)
            seen.rows[#seen.rows + 1] = { a.k, "LOAD", "(folder)", 0, "load-time",
                string.format("%s took %s ms to load.", title, Number(a.ms)), LOAD_FIX }
        end
        covered = covered or wanted[Key(a.k)] == true
    end
    if covered then seen.facts[#seen.facts + 1] = "load timed " .. When(load.time) end
end

-- What was seen in game for the addons in `wanted` (folder in lower case -> true).
local function SeenInGame(wanted, results)
    local seen = { rows = {}, facts = {}, stacks = {} }
    AddErrors(seen, wanted, results)
    AddSlow(seen, wanted, C.Rec.Shown())
    AddLoad(seen, wanted, C.ShownLoad())
    return seen
end

-- The SEEN IN GAME lines, or none when nothing was measured for these addons.
local function SeenLines(wanted, results, several)
    local seen = SeenInGame(wanted, results)
    if #seen.facts == 0 then return {} end
    local out = { "", "SEEN IN GAME: " .. table.concat(seen.facts, "; ") .. ".",
        "These come from running the addon in game, not from reading its code." }
    if #seen.rows == 0 then
        out[#out + 1] = "No errors, slow functions or slow load were seen."
        return out
    end
    for _, r in ipairs(seen.rows) do
        local file = FileName({ addon = r[1], file = r[3] }, several)
        out[#out + 1] = table.concat({ r[2], Cell(file), r[4] > 0 and tostring(r[4]) or "-", r[5], r[6], r[7] }, "\t")
    end
    if #seen.stacks > 0 then
        out[#out + 1] = ""
        out[#out + 1] = "STACKS"
        for _, st in ipairs(seen.stacks) do
            out[#out + 1] = st.where .. "  " .. st.e.text
            for _, line in ipairs(st.e.stack or {}) do out[#out + 1] = line end
            out[#out + 1] = ""
        end
    end
    return out
end

-- rows: the Code check rows to list. addons: the addon folders the list is for; the seen-in-game part covers these
-- and the addons of the rows. "" when there is no addon to list.
function C.FixListText(rows, addons)
    local results = C.Results()
    local versions, checked, order, wanted = {}, {}, {}, {}
    for _, addon in ipairs(results and results.addons or {}) do
        versions[Key(addon.name)] = tostring(addon.version or "")
        checked[Key(addon.name)] = true
    end
    local function Want(addon)
        if wanted[Key(addon)] then return end
        wanted[Key(addon)] = true
        order[#order + 1] = addon
    end
    local n, lines = { 0, 0, 0 }, {}
    for _, row in ipairs(rows) do
        n[row.level] = n[row.level] + 1
        Want(row.addon)
    end
    for _, addon in ipairs(addons or {}) do Want(addon) end
    if #order == 0 then return "" end
    local several = #order > 1
    for _, row in ipairs(rows) do lines[#lines + 1] = Row(row, several) end
    local names, notChecked = {}, {}
    for _, addon in ipairs(order) do
        names[#names + 1] = zo_strtrim(addon .. " " .. (versions[Key(addon)] or ""))
        if not checked[Key(addon)] then notChecked[#notChecked + 1] = addon end
    end
    local out = { "FIX LIST: " .. table.concat(names, ", ") }
    if #notChecked < #order then
        local when = tonumber(results.checked) and When(tonumber(results.checked)) or "?"
        local line = string.format("Checked %s by Fury's QoL Addon Toolset %s, rules %s.", when,
            tostring(results.helper or "?"), tostring(results.rules or "?"))
            .. string.format(" %d must fix, %d should fix, %d tidy.", n[1], n[2], n[3])
        if #notChecked > 0 then line = line .. " Not checked: " .. table.concat(notChecked, ", ") .. "." end
        out[#out + 1] = line
    else
        out[#out + 1] = "The code was not checked by the helper yet: only what was seen in game is below."
    end
    out[#out + 1] = ""
    for _, line in ipairs(INTRO) do out[#out + 1] = line end
    out[#out + 1] = ""
    out[#out + 1] = "LEVEL\tFILE\tLINE\tRULE\tFOUND\tFIX"
    for _, line in ipairs(lines) do out[#out + 1] = line end
    local seen = SeenLines(wanted, results, several)
    local text = table.concat(out, "\n") .. "\n"
    if #seen > 0 then text = text .. C.NoNames(table.concat(seen, "\n") .. "\n") end
    return text
end

-- Names stay out of copied errors: every @account name, and the character names of this account.
function C.NoNames(text)
    text = string.gsub(text, "@[%w_%.%-']+", "@account")
    for i = 1, GetNumCharacters() do
        local name = zo_strformat(SI_UNIT_NAME, (GetCharacterInfo(i)))
        if name and #name > 2 then
            text = string.gsub(text, (string.gsub(name, "%p", "%%%0")), "(character)")
        end
    end
    return C.Theme.Scrub(text)
end

function C.ErrorsText(rows)
    local times = 0
    for _, row in ipairs(rows) do times = times + row.e.n end
    local out = { string.format("ERRORS SEEN IN GAME: %d different, %d times, caught by Fury's QoL Addon Toolset %s.", #rows,
            times, C.version),
        "Copied " .. When(GetTimeStamp()) .. ". Account and character names are left out.", "",
        "For an AI assistant: each block is one error the game reported, with the addon folder, the file and line,",
        "how often it came and when, then the error and its stack. Fix the cause at that line. Change nothing else.", "",
        "ADDON\tFILE\tLINE\tTIMES\tFIRST\tLAST" }
    for _, row in ipairs(rows) do
        local e = row.e
        out[#out + 1] = table.concat({ e.addon ~= "" and e.addon or "-", e.file ~= "" and e.file or "-",
            e.line > 0 and tostring(e.line) or "-", tostring(e.n), When(e.first), When(e.last) }, "\t")
        out[#out + 1] = e.text
        for _, line in ipairs(e.stack or {}) do out[#out + 1] = line end
        out[#out + 1] = ""
    end
    return C.NoNames(table.concat(out, "\n") .. "\n")
end

-- Whole lines, at most PART_CHARS in a part.
local function Parts(text)
    local parts, current, size = {}, {}, 0
    for line in string.gmatch(text, "([^\n]*)\n") do
        if size + #line + 1 > PART_CHARS and #current > 0 then
            parts[#parts + 1] = table.concat(current, "\n") .. "\n"
            current, size = {}, 0
        end
        current[#current + 1] = line
        size = size + #line + 1
    end
    if #current > 0 then parts[#parts + 1] = table.concat(current, "\n") .. "\n" end
    return parts
end

local copy

local function ShowPart()
    copy.edit:SetText(copy.parts[copy.index] or "")
    copy.part:SetText(string.format(S.PART_N_OF_N, copy.index, #copy.parts))
    copy.part:SetHidden(#copy.parts < 2)
    copy.previous:SetHidden(#copy.parts < 2)
    copy.next:SetHidden(#copy.parts < 2)
    copy.previous:SetEnabled(copy.index > 1)
    copy.next:SetEnabled(copy.index < #copy.parts)
    copy.edit:TakeFocus()
    copy.edit:SelectAll()
end

local function Step(delta)
    copy.index = zo_clamp(copy.index + delta, 1, #copy.parts)
    ShowPart()
end

local function BuildCopy()
    local T = C.Theme
    local cw = WINDOW_MANAGER:CreateControlFromVirtual("FurysQualityOfLifeChecker_Copy", GuiRoot,
        "FurysQualityOfLifeChecker_CopyTemplate")
    copy = { win = cw, parts = {}, index = 1 }
    T.Window(cw, { small = true })
    T.CloseTip(cw:GetNamedChild("Close"))
    SCENE_MANAGER:RegisterTopLevel(cw, false)
    local back = WINDOW_MANAGER:CreateControlFromVirtual(cw:GetName() .. "TextBack", cw, "ZO_EditBackdrop")
    back:SetAnchor(TOPLEFT, cw, TOPLEFT, 20, 56)
    back:SetAnchor(BOTTOMRIGHT, cw, BOTTOMRIGHT, -20, -56)
    copy.edit = WINDOW_MANAGER:CreateControlFromVirtual(cw:GetName() .. "Text", back, "ZO_DefaultEditMultiLineForBackdrop")
    T.SkinEdit(back, copy.edit, T.VIOLET)
    copy.edit:SetMaxInputChars(PART_CHARS + 2000)
    local hint = WINDOW_MANAGER:CreateControl(cw:GetName() .. "Hint", cw, CT_LABEL)
    hint:SetFont(T.Font(T.FONT_SMALL))
    T.Paint(hint, T.MUTED)
    hint:SetAnchor(BOTTOMLEFT, cw, BOTTOMLEFT, 20, -18)
    hint:SetText(S.COPY_HINT)
    local all = T.Button(cw:GetName() .. "All", cw, GetString(SI_LIBFURY_W_SELECT_ALL), function()
        copy.edit:TakeFocus()
        copy.edit:SelectAll()
    end, GetString(SI_LIBFURY_W_SELECTS_ALL_THE_TEXT_THEN_PRESS), "main")
    T.FitButton(all)
    all:SetAnchor(BOTTOMRIGHT, cw, BOTTOMRIGHT, -20, -14)
    copy.next = T.Button(cw:GetName() .. "Next", cw, S.NEXT_PART, function() Step(1) end)
    T.FitButton(copy.next)
    copy.next:SetAnchor(RIGHT, all, LEFT, -10, 0)
    copy.part = WINDOW_MANAGER:CreateControl(cw:GetName() .. "Part", cw, CT_LABEL)
    copy.part:SetFont(T.Font(T.FONT_SMALL))
    T.Paint(copy.part, T.SUB)
    copy.part:SetAnchor(RIGHT, copy.next, LEFT, -10, 0)
    copy.previous = T.Button(cw:GetName() .. "Previous", cw, S.PREVIOUS_PART, function() Step(-1) end)
    T.FitButton(copy.previous)
    copy.previous:SetAnchor(RIGHT, copy.part, LEFT, -10, 0)
    T.KeepSize(cw)
end

-- The copy window with `text`, selected for Ctrl+C.
function C.ShowCopy(title, text)
    if text == "" then return end
    if not copy then BuildCopy() end
    copy.win:GetNamedChild("Title"):SetText(title)
    copy.parts, copy.index = Parts(text), 1
    SCENE_MANAGER:ShowTopLevel(copy.win)
    C.Theme.OnTop(copy.win)
    ShowPart()
end

function C.CopyFixList(rows, addons)
    local text = C.FixListText(rows or {}, addons)
    if text == "" then
        C.Theme.Note(S.FIX_LIST_PICK)
        return
    end
    C.ShowCopy(S.COPY_FIX_LIST, text)
end

function C.CopyErrors(rows)
    if #rows > 0 then C.ShowCopy(S.COPY_ERRORS, C.ErrorsText(rows)) end
end
