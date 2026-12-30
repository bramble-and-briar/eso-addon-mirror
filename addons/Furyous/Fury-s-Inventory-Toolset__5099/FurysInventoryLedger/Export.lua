-- The list as rows of text: the saved list for Excel, and the lines of the Copy window.

local FIL = FurysInventoryLedger
local I = FIL.inner
local ACCOUNT_OWNER, Msg, FormatName, FormatTime, rowCache = I.ACCOUNT_OWNER, I.Msg, I.FormatName, I.FormatTime, I.rowCache
local Items, FlushPending, DropHouseRead = I.Items, I.FlushPending, I.DropHouseRead

local ROW_MARKER    = "FIL|"     -- prefix on each saved export row, so the PowerShell exporter can find them
local PAGE_CHARS    = 28000      -- in-game copy window page size (the edit box tops out around 32k)

-- Helpers
local function Clean(s)
    if s == nil then return "" end
    s = tostring(s)
    s = s:gsub("[\t\r\n]", " ")
    return s
end

local function EnumString(prefix, value, noneValue)
    if value == nil or value == noneValue then return "" end
    local s = GetString(prefix, value)
    return s or ""
end

-- Export
local HEADERS = {
    "Account", "Character", "Location", "Container", "Item", "Qty", "Quality",
    "Item Type", "Sub Type", "Equip Slot", "Armor/Weapon", "Trait", "Set", "Style",
    "Level", "CP", "Bound", "Stolen", "Crafted", "Vendor Value (each)", "Vendor Value (total)",
    "Item ID", "Scanned", "Item Link",
}
local LINK_COL = #HEADERS

local infoCache = {}

-- What the lists need of a link: its name, set and quality number. LinkInfo adds the export's texts to
-- the same table, so the item list made ahead after login doesn't ask the game for them.
local function LinkBase(link)
    local info = infoCache[link]
    if info then return info end
    info = {}
    if link:find(":collectible:", 1, true) then
        info.name = FormatName(GetCollectibleName(GetCollectibleIdFromLink(link)))
    else
        local hasSet, setName = GetItemLinkSetInfo(link, false)
        info.name = FormatName(GetItemLinkName(link))
        info.qnum = GetItemLinkDisplayQuality(link)
        info.set  = hasSet and FormatName(setName) or ""
    end
    infoCache[link] = info
    return info
end

local function LinkInfo(link)
    local info = LinkBase(link)
    if info.id then return info end
    if link:find(":collectible:", 1, true) then
        info.itype = "Collectible"
        info.value = 0
        info.id = GetCollectibleIdFromLink(link) or ""
    else
        local itemType, specType = GetItemLinkItemType(link)
        local equipType = GetItemLinkEquipType(link)
        local armorType = GetItemLinkArmorType(link)
        local weaponType = GetItemLinkWeaponType(link)
        local traitType = GetItemLinkTraitInfo(link)
        info.quality = EnumString("SI_ITEMDISPLAYQUALITY", info.qnum)
        info.itype   = EnumString("SI_ITEMTYPE", itemType, ITEMTYPE_NONE)
        info.stype   = EnumString("SI_SPECIALIZEDITEMTYPE", specType, SPECIALIZED_ITEMTYPE_NONE)
        info.equip   = EnumString("SI_EQUIPTYPE", equipType, EQUIP_TYPE_INVALID)
        if armorType and armorType ~= ARMORTYPE_NONE then
            info.gear = EnumString("SI_ARMORTYPE", armorType)
        elseif weaponType and weaponType ~= WEAPONTYPE_NONE then
            info.gear = EnumString("SI_WEAPONTYPE", weaponType)
        end
        info.trait   = EnumString("SI_ITEMTRAITTYPE", traitType, ITEM_TRAIT_TYPE_NONE)
        if equipType ~= EQUIP_TYPE_INVALID then
            local style = GetItemLinkItemStyle(link)
            if style and style ~= 0 then info.style = zo_strformat("<<1>>", GetItemStyleName(style)) end
        end
        local lvl = GetItemLinkRequiredLevel(link)
        local cp  = GetItemLinkRequiredChampionPoints(link)
        info.level   = (lvl and lvl > 0) and lvl or ""
        info.cp      = (cp and cp > 0) and cp or ""
        info.crafted = IsItemLinkCrafted(link) and "Yes" or ""
        info.value   = GetItemLinkValue(link, false)
        info.id      = GetItemLinkItemId(link)
    end
    return info
end

-- Each container's rows are built once per session and kept until the container is read again with
-- different contents, so a later rebuild only redoes what changed.
local function ContainerRows(acctKey, cont)
    local cached = rowCache[cont]
    if cached and cached.acct == acctKey then return cached end
    local rows = {}
    local scanned = FormatTime(cont.updated)
    for _, it in ipairs(Items(cont)) do
        local r
        if it.l then
            local info = LinkInfo(it.l)
            r = {
                acctKey, cont.owner, cont.location, cont.container, info.name, it.q, info.quality or "",
                info.itype or "", info.stype or "", info.equip or "", info.gear or "", info.trait or "",
                info.set or "", info.style or "", info.level or "", info.cp or "",
                it.b and "Yes" or "", it.s and "Yes" or "", info.crafted or "",
                info.value, info.value * it.q, info.id or "", scanned, it.l,
            }
        else
            r = {
                acctKey, cont.owner, cont.location, cont.container, it.n or "", it.q, "",
                it.cur and "Currency" or "Furniture", "", "", "", "", "", "", "", "",
                "", "", "", "", "", "", scanned, "",
            }
        end
        for i = 1, #r do r[i] = Clean(r[i]) end
        rows[#rows + 1] = r
    end
    -- Within a container: by item name, then link, bound and stolen to settle ties.
    local keys = {}
    for _, r in ipairs(rows) do keys[r] = table.concat({ r[5], r[LINK_COL], r[17], r[18] }, "\1") end
    table.sort(rows, function(x, y) return keys[x] < keys[y] end)
    cached = { acct = acctKey, rows = rows }
    rowCache[cont] = cached
    return cached
end

-- Every container in order (account, owner, location, container). Account-wide containers get
-- an empty owner so they sort ahead of characters. Sorting a few hundred containers instead of
-- thousands of rows keeps the rebuild light.
local function SortedContainers()
    local list, keys = {}, {}
    local function add(acctKey, cont)
        if not cont then return end
        local owner = (cont.owner == ACCOUNT_OWNER) and "" or ("\2" .. Clean(cont.owner))
        local entry = ContainerRows(acctKey, cont)
        list[#list + 1] = entry
        keys[entry] = table.concat({ Clean(acctKey), owner, Clean(cont.location), Clean(cont.container) }, "\1")
    end
    for acctKey, a in pairs(I.SV.accounts) do
        for _, ch in pairs(a.chars) do
            for _, cont in pairs(ch.containers) do add(acctKey, cont) end
        end
        for _, cont in pairs(a.shared) do add(acctKey, cont) end
    end
    table.sort(list, function(x, y) return keys[x] < keys[y] end)
    return list
end

-- In Stealth mode (LibFury) hidden accounts are left out and gold reads •••. Only the rows on screen:
-- the Excel file keeps everything.
local function Masked(r)
    local row = {}
    for i = 1, #r do row[i] = r[i] end
    row[6] = LibFury.MASK
    return row
end

local function BuildRows()
    local rows = {}
    local stealth = FIL.Theme.Stealth()
    local gold = LibFury:HidesGold() and Clean(zo_strformat("<<1>>", GetCurrencyName(CURT_MONEY, false, false)))
    for _, entry in ipairs(SortedContainers()) do
        for _, r in ipairs(entry.rows) do
            if not (stealth and FIL.Theme.HiddenAccount(r[1])) then
                local hide = gold and r[8] == "Currency" and r[5] == gold
                rows[#rows + 1] = hide and Masked(r) or r
            end
        end
    end
    return rows
end

-- Writes the Excel list into the saved data. Each container's text lines are kept with its
-- rows, so an unchanged container costs only a copy. Returns how many item rows it holds.
local function SaveExport()
    local out = { ROW_MARKER .. table.concat(HEADERS, "\t") }
    for _, entry in ipairs(SortedContainers()) do
        if not entry.lines then
            local lines = {}
            for i, r in ipairs(entry.rows) do lines[i] = ROW_MARKER .. table.concat(r, "\t") end
            entry.lines = lines
        end
        for _, line in ipairs(entry.lines) do out[#out + 1] = line end
    end
    I.SV.export = out
    I.SV.exportBuilt = GetTimeStamp()
    I.exportDirty = false
    return #out - 1
end

-- The saved Excel list doubles the size of the saved file, so it is only made when the player asks for
-- it with "Prepare the Excel file". The "Keep the Excel file ready" switch is gone.
local exportPrepared = false

local function WantsExport()
    return exportPrepared
end

-- The Excel list and the daily totals are built only on the way out of the game (logout, character
-- switch, quit, reload), not at every loading screen. And the list only when what you own changed,
-- redoing only the containers that changed.
local function SaveBeforeExit()
    FlushPending()
    local today = os.date("%Y-%m-%d", GetTimeStamp())
    local needTotals = I.dirty or not (I.acct.history and I.acct.history[today])
    if I.exportDirty and WantsExport() then SaveExport() end
    if needTotals then FIL.RecordTotals() end   -- no vendor value here (Summary.lua)
    I.dirty = false
end

-- Runs at every loading screen. No reading here at all, the game is busy loading. Not the furniture
-- either.
local function OnDeactivated()
    I.worldReady = false
    EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "Debounce")
    I.houseSettling = false
    I.pending.house = nil
    DropHouseRead()
end

local RELOAD_TEXT = GetString(SI_FURYSINVENTORYLEDGER_ROWS_ARE_READY_FOR_EXCEL_THE)
local function ReloadNow() ReloadUI("ingame") end
local function ReloadLater() Msg(GetString(SI_FURYSINVENTORYLEDGER_THE_EXCEL_LIST_WILL_BE_WRITTEN)) end

-- Builds the list for the Windows tools now, then offers to reload so the game writes it to disk.
function FIL.PrepareExport()
    FlushPending()
    local count = SaveExport()
    exportPrepared = true
    -- The pop-up is the shared one (LibFury), the same in every Fury addon.
    FIL.Theme.Confirm("Fury's Inventory Toolset", zo_strformat(RELOAD_TEXT, LibFury.Num(count)), GetString(SI_LIBFURY_THEME_RELOAD_NOW),
        ReloadNow, ReloadLater)
end

local function CsvField(s)
    if s:find('[,"]') then return '"' .. s:gsub('"', '""') .. '"' end
    return s
end

-- Lines for the in-game copy window (no item link column, to keep pages small).
local function BuildCopyLines(rows)
    local sep = (I.SV.settings.sep == "comma") and "," or "\t"
    local function join(r)
        local parts = {}
        for i = 1, LINK_COL - 1 do
            parts[i] = (sep == ",") and CsvField(r[i]) or r[i]
        end
        return table.concat(parts, sep)
    end
    local hdr = {}
    for i = 1, LINK_COL - 1 do hdr[i] = HEADERS[i] end
    local lines = { table.concat(hdr, sep) }
    for _, r in ipairs(rows) do lines[#lines + 1] = join(r) end
    return lines
end

-- The game's text box does not draw a tab at all, so tab-separated columns ran together on screen. The
-- box you see now shows " | " where the tabs are, and the text with the real tabs sits in a second,
-- unseen text box.
local SEP_SHOWN = " | "
local function ShownLine(line)
    return (line:gsub("\t", SEP_SHOWN))
end

-- Returns the pages as shown and the same pages as copied.
local function Paginate(lines)
    local pages, copies, cur, copy, len = {}, {}, {}, {}, 0
    for _, line in ipairs(lines) do
        local shown = ShownLine(line)
        if len + #shown + 1 > PAGE_CHARS and #cur > 0 then
            pages[#pages + 1] = table.concat(cur, "\n")
            copies[#copies + 1] = table.concat(copy, "\n")
            cur, copy, len = {}, {}, 0
        end
        cur[#cur + 1] = shown
        copy[#copy + 1] = line
        len = len + #shown + 1
    end
    if #cur > 0 then
        pages[#pages + 1] = table.concat(cur, "\n")
        copies[#copies + 1] = table.concat(copy, "\n")
    end
    return pages, copies
end

I.LinkBase, I.LinkInfo, I.ContainerRows, I.BuildRows = LinkBase, LinkInfo, ContainerRows, BuildRows
I.SaveBeforeExit, I.OnDeactivated, I.BuildCopyLines, I.Paginate = SaveBeforeExit, OnDeactivated, BuildCopyLines, Paginate
