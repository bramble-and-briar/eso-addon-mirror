-- Fury's Armory Toolset: the window at a transmute station: which pieces it can fix, and what that costs.

local A = FurysArmory
local I = A.transmuteInner
local Clean, GLYPH, KindName, GlyphWhere = I.Clean, I.GLYPH, I.KindName, I.GlyphWhere

local function T() return A.Theme end
local ROW_H, LEFT_W, WIN_W = 52, 380, 780

-- What the station can fix
local function TypeOf(link)
    if GetItemLinkItemType(link) == ITEMTYPE_WEAPON then return GetItemLinkWeaponType(link) end
    return GetItemLinkArmorType(link)
end

local function Currency()
    if GetNumItemReconstructionCurrencyOptions() < 1 then return nil end
    return GetItemReconstructionCurrencyOptionType(1)
end

local function Have(cur) return GetCurrencyAmount(cur, GetCurrencyPlayerStoredLocation(cur)) end
local function CurName(cur) return Clean(GetCurrencyName(cur, false, false)) end
local function TraitName(tr) return Clean(GetString("SI_ITEMTRAITTYPE", tr)) end

-- The Sticker Book piece for a description: pieceId, its link; or nil and why not.
local function PieceFor(d)
    if not d.set or d.set == 0 or GetNumItemSetCollectionPieces(d.set) == 0 then
        return nil, GetString(SI_FURYSARMORY_TM_WHY_NO_BOOK)
    end
    for i = 1, GetNumItemSetCollectionPieces(d.set) do
        local pieceId = GetItemSetCollectionPieceInfo(d.set, i)
        local link = GetItemSetCollectionPieceItemLink(pieceId, LINK_STYLE_DEFAULT, ITEM_TRAIT_TYPE_NONE)
        if A.PieceFits(link, d.e) and (d.t == 0 or TypeOf(link) == d.t) then
            if not IsItemSetCollectionPieceUnlocked(pieceId) then
                return nil, GetString(SI_FURYSARMORY_TM_WHY_LOCKED)
            end
            if d.tr == 0 then return nil, GetString(SI_FURYSARMORY_TM_WHY_NO_TRAIT) end
            if not IsTraitKnownForItem(pieceId, d.tr) then
                return nil, zo_strformat(GetString(SI_FURYSARMORY_TM_WHY_TRAIT), TraitName(d.tr))
            end
            return pieceId, link
        end
    end
    return nil, GetString(SI_FURYSARMORY_TM_WHY_NO_PIECE)
end

-- How to get a piece you don't have, for the missing gear list and the checklist's Gear row. Returns
-- the text and true when a Transmute Station can reconstruct it.
function A.GearHow(d)
    if not d or not d.set or d.set == 0 then return "" end
    if GetItemSetType(d.set) == ITEM_SET_TYPE_CRAFTED then return GetString(SI_FURYSARMORY_GEAR_HOW_CRAFT) end
    local pieceId, why = PieceFor(d)
    if not pieceId then return why end
    local cur = Currency()
    local text
    if cur then
        text = zo_strformat(GetString(SI_FURYSARMORY_GEAR_HOW_REBUILD), GetItemReconstructionCurrencyOptionCost(d.set, cur), CurName(cur))
    else
        text = GetString(SI_FURYSARMORY_GEAR_HOW_REBUILD_ANY)
    end
    if not A.TransmuteOn() then text = text .. " " .. GetString(SI_FURYSARMORY_GEAR_HOW_TURN_ON) end
    return text, true
end

-- Can this piece of yours just get the build's trait? (same set, same weight or weapon)
local RETRAIT_BAGS = { [BAG_BACKPACK] = true, [BAG_WORN] = true, [BAG_BANK] = true, [BAG_SUBSCRIBER_BANK] = true }
local function CanRetrait(it, d)
    if not it.slot or not RETRAIT_BAGS[it.bag] or d.tr == 0 then return false end
    local link = it.link
    if GetItemLinkTraitInfo(link) == d.tr then return false end
    if (select(6, GetItemLinkSetInfo(link, false))) ~= d.set then return false end
    if d.t ~= 0 and TypeOf(link) ~= d.t then return false end
    return CanItemBeRetraited(it.bag, it.slot) and IsItemTraitKnownForRetraitResult(it.bag, it.slot, d.tr)
end

-- Only the enchant differs: nothing for the station (a glyph is enough).
local function EnchantOnly(it, d)
    local link = it.link
    return (d.tr == 0 or GetItemLinkTraitInfo(link) == d.tr) and (d.t == 0 or TypeOf(link) == d.t)
        and (select(6, GetItemLinkSetInfo(link, false))) == d.set
end

-- Two builds can share one piece. A trait change for one build changes that very piece, and the other
-- build still finds it by its id and wears it with the new trait.
local function SavedAsIs()
    local traits = {}
    local function Add(gear)
        for _, g in ipairs(gear or {}) do
            if g.u and g.link then
                traits[g.u] = traits[g.u] or {}
                traits[g.u][GetItemLinkTraitInfo(g.link)] = true
            end
        end
    end
    for _, var in pairs(A.Char().vars or {}) do
        if var.snap then Add(A.VarSnap(var).gear) end
    end
    for n in pairs(A.Shared().vars or {}) do
        local var = A.Var("s" .. n)
        if var and var.snap then Add(A.VarSnap(var).gear) end
    end
    for _, set in pairs(A.Sets()) do Add(set.gear) end
    return traits
end

-- One row per piece: { d, item, name, want, opts = { { kind, cost, cur, piece, link } }, pick, why }
local function Collect(snap)
    local found = {}
    local asIs
    if snap.hubGear then
        local _, hubRows = A.HubMatch(snap.hubGear, nil, snap.noNear)
        for _, r in ipairs(hubRows) do
            if not r.item then
                found[#found + 1] = { d = r.d }
            elseif #r.why > 0 and not EnchantOnly(r.item, r.d) then
                found[#found + 1] = { d = r.d, item = r.item, why = table.concat(r.why, "; ") }
            end
        end
    else
        for _, p in ipairs(A.GearPlan(snap)) do
            if p.src == "missing" and p.g.link then
                found[#found + 1] = { d = A.HubPiece(p.g.e, p.g.link), q = GetItemLinkFunctionalQuality(p.g.link) }
            end
        end
    end
    local cur = Currency()
    local rows = {}
    for _, f in ipairs(found) do
        local d = f.d
        local row = { d = d, item = f.item, opts = {} }
        local piece, link = PieceFor(d)
        local rebuild = piece and cur and GetItemReconstructionCurrencyOptionCost(d.set, cur)
        if rebuild then
            row.opts[#row.opts + 1] = { kind = "rebuild", cost = rebuild, cur = cur, piece = piece, link = link,
                                        min = GetItemLinkFunctionalQuality(link), skill = GetItemLinkCraftingSkillType(link) }
            -- The saved piece's quality when known, else the lowest (no improvement materials)
            local min = row.opts[#row.opts].min
            row.q = (f.q and f.q > min and f.q <= ITEM_FUNCTIONAL_QUALITY_LEGENDARY) and f.q or min
        end
        if f.item and CanRetrait(f.item, d) then
            local cost, rcur = GetItemRetraitCost()
            -- A piece you locked is never picked for a trait change by the window itself (it can't be
            -- undone); you can still choose it.
            asIs = asIs or SavedAsIs()
            local mine = f.item.u and asIs[f.item.u]
            row.opts[#row.opts + 1] = { kind = "retrait", cost = cost, cur = rcur,
                                        locked = IsItemPlayerLocked(f.item.bag, f.item.slot),
                                        used = mine ~= nil and mine[GetItemLinkTraitInfo(f.item.link)] == true }
        end
        if not piece then row.why = link end
        row.name = f.item and Clean(GetItemLinkName(f.item.link)) or (piece and Clean(GetItemLinkName(link))) or A.HubPieceText(d)
        if f.item then
            row.want = f.why
        else
            row.want = d.tr ~= 0 and zo_strformat(GetString(SI_FURYSARMORY_TM_WANTS), TraitName(d.tr)) or ""
        end
        -- the cheaper way; a retrait only when it costs less than making the piece new
        local re, rt
        for _, o in ipairs(row.opts) do
            if o.kind == "rebuild" then re = o else rt = o end
        end
        row.retraitMore = rt and re and rt.cost >= re.cost
        if rt and rt.locked and row.want then
            row.want = row.want .. (row.want ~= "" and "; " or "") .. GetString(SI_FURYSARMORY_TM_LOCKED_NOT_PICKED)
        end
        if rt and rt.used and not rt.locked and row.want then
            row.want = row.want .. (row.want ~= "" and "; " or "") .. GetString(SI_FURYSARMORY_TM_USED_NOT_PICKED)
        end
        if re and rt and rt.cur == re.cur and rt.cost < re.cost and not rt.locked and not rt.used then
            row.pick = "retrait"
        elseif re then
            row.pick = "rebuild"
        else
            row.pick = "skip"
        end
        rows[#rows + 1] = row
    end
    return rows
end

-- The window
local win, varName
local built = false
local pool = { label = {}, drop = {}, qdrop = {}, why = {}, head = {}, all = {} }

local function Ctl(kind, n)
    local c = pool[kind][n]
    if c then return c end
    local name = "FurysArmoryTransmute" .. kind .. n
    if kind == "drop" or kind == "qdrop" or kind == "all" then
        c = T().DropDown(name, win)
        c:SetHeight(30)
    else
        c = WINDOW_MANAGER:CreateControl(name, win, CT_LABEL)
        c:SetFont(kind == "head" and T().FONT_HEADER or (kind == "label" and T().FONT_BODY or T().FONT_SMALL))
        c:SetColor((kind == "head" and T().BLUE or (kind == "why" and T().BAD or T().TEXT)):UnpackRGBA())
        c:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    end
    pool[kind][n] = c
    return c
end

-- Improvement materials to reach quality q from the piece's lowest: { { name, count, have } }
local function Mats(o, q)
    local list = {}
    for step = o.min, q - 1 do
        local name, _, have = GetSmithingImprovementItemInfo(o.skill, step)
        list[#list + 1] = { name = Clean(name), count = GetSmithingGuaranteedImprovementItemAmount(o.skill, step), have = have }
    end
    return list
end

local function QualityText(o, q)
    local quality = Clean(GetString("SI_ITEMQUALITY", q))
    local mats = Mats(o, q)
    if #mats == 0 then return zo_strformat(GetString(SI_FURYSARMORY_TM_QUALITY_FREE), quality) end
    local parts = {}
    for _, m in ipairs(mats) do parts[#parts + 1] = m.count .. " " .. m.name end
    return zo_strformat(GetString(SI_FURYSARMORY_TM_QUALITY), quality, table.concat(parts, ", "))
end

local function OptText(row, o)
    if o.kind == "rebuild" then
        return zo_strformat(GetString(SI_FURYSARMORY_TM_REBUILD), o.cost, CurName(o.cur))
    end
    if row.retraitMore then
        return zo_strformat(GetString(SI_FURYSARMORY_TM_RETRAIT_MORE), o.cost, CurName(o.cur))
    end
    for _, x in ipairs(row.opts) do
        if x.kind == "rebuild" then
            return zo_strformat(GetString(SI_FURYSARMORY_TM_RETRAIT_CHEAPER), o.cost, CurName(o.cur))
        end
    end
    return zo_strformat(GetString(SI_FURYSARMORY_TM_RETRAIT), o.cost, CurName(o.cur))
end

local function Picked(row)
    for _, o in ipairs(row.opts) do
        if o.kind == row.pick then return o end
    end
    return nil
end

local function AddLabels(muted, page)
    local function Head(text)
        page.heads = page.heads + 1
        local h = Ctl("head", page.heads)
        h:ClearAnchors()
        h:SetAnchor(TOPLEFT, win, TOPLEFT, 20, page.y)
        h:SetText(text)
        h:SetHidden(false)
        page.y = page.y + 30
    end
    local function Left(text, want)
        page.n = page.n + 1
        local l = Ctl("label", page.n)
        l:ClearAnchors()
        l:SetAnchor(TOPLEFT, win, TOPLEFT, 24, page.y)
        l:SetDimensions(LEFT_W, ROW_H - 4)
        l:SetText(text .. ((want and want ~= "") and ("\n|c" .. muted .. want .. "|r") or ""))
        l:SetHidden(false)
        return page.n
    end

    page.Head, page.Left = Head, Left
end

local function DrawAllQuality(page)
    -- One drop-down sets the quality of every reconstructed piece (each stays at least at its own
    -- lowest)
    local rebuilds, common = {}, nil
    for _, row in ipairs(I.rows) do
        local o = Picked(row)
        if o and o.kind == "rebuild" then
            rebuilds[#rebuilds + 1] = { row = row, o = o }
            if common == nil then
                common = row.q
            elseif common ~= row.q then
                common = false
            end
        end
    end
    local all = Ctl("all", 1)
    if #rebuilds > 1 then
        local qs = { { id = 0, label = GetString(SI_FURYSARMORY_TM_ALL_MIXED) } }
        for q = ITEM_FUNCTIONAL_QUALITY_NORMAL, ITEM_FUNCTIONAL_QUALITY_LEGENDARY do
            qs[#qs + 1] = { id = q, label = Clean(GetString("SI_ITEMQUALITY", q)) }
        end
        all:ClearAnchors()
        all:SetAnchor(TOPLEFT, win, TOPLEFT, 24 + LEFT_W + 12, page.y - 2)
        T().SetDrop(all, { prefix = GetString(SI_FURYSARMORY_TM_ALL_QUALITY), choices = qs, value = common or 0, allId = 0, min = 200,
            tip = GetString(SI_FURYSARMORY_TM_ALL_QUALITY_TIP),
            onPick = function(v)
                if v == 0 then return end
                for _, r in ipairs(rebuilds) do r.row.q = zo_max(v, r.o.min) end
                I.Draw()
            end })
        all:SetHidden(I.run ~= nil)
        page.y = page.y + 38
    end
end

local function AddRows(need, mats, page)
    local Left = page.Left

    -- the quality drop-down of a reconstructed piece; its materials join the totals
    local function DrawQuality(row, o, i)
        local qd = Ctl("qdrop", i)
        local qs = {}
        for q = o.min, ITEM_FUNCTIONAL_QUALITY_LEGENDARY do qs[#qs + 1] = { id = q, label = QualityText(o, q) } end
        qd:ClearAnchors()
        qd:SetAnchor(TOPLEFT, win, TOPLEFT, 24 + LEFT_W + 12, page.y + 38)
        T().SetDrop(qd, { choices = qs, value = row.q, allId = -1, min = WIN_W - LEFT_W - 60,
            tip = GetString(SI_FURYSARMORY_TM_QUALITY_TIP),
            onPick = function(v)
                row.q = v
                I.Draw()
            end })
        qd:SetHidden(I.run ~= nil)
        for _, m in ipairs(Mats(o, row.q)) do
            local key = m.name
            mats[key] = mats[key] or { count = 0, have = m.have }
            mats[key].count = mats[key].count + m.count
        end
        page.y = page.y + 34
    end
    -- a row the station can fix: its choice drop-down; its cost joins the totals
    local function DrawPick(row, i)
        local drop = Ctl("drop", i)
        local choices = {}
        for _, o in ipairs(row.opts) do choices[#choices + 1] = { id = o.kind, label = OptText(row, o) } end
        choices[#choices + 1] = { id = "skip", label = GetString(SI_FURYSARMORY_TM_SKIP) }
        drop:ClearAnchors()
        drop:SetAnchor(TOPLEFT, win, TOPLEFT, 24 + LEFT_W + 12, page.y + 4)
        T().SetDrop(drop, { choices = choices, value = row.pick, allId = "", min = WIN_W - LEFT_W - 60,
            tip = GetString(SI_FURYSARMORY_TM_PICK_TIP),
            onPick = function(v)
                row.pick = v
                I.Draw()
            end })
        drop:SetHidden(I.run ~= nil)
        local o = Picked(row)
        if o then need[o.cur] = (need[o.cur] or 0) + o.cost end
        if o and o.kind == "rebuild" then DrawQuality(row, o, i) end
    end
    local function DrawWhy(row, i)
        local why = Ctl("why", i)
        why:ClearAnchors()
        why:SetAnchor(TOPLEFT, win, TOPLEFT, 24 + LEFT_W + 12, page.y + 8)
        why:SetDimensions(WIN_W - LEFT_W - 60, ROW_H - 10)
        why:SetColor(T().BAD:UnpackRGBA())
        why:SetText(row.why or "")
        why:SetHidden(false)
    end
    local function DrawRow(row)
        local i = Left(row.name, row.want)
        if #row.opts > 0 then
            DrawPick(row, i)
        else
            DrawWhy(row, i)
        end
        page.y = page.y + ROW_H
    end

    page.DrawRow = DrawRow
end

local function DrawEnchants(page)
    local Head, Left = page.Head, page.Left

    -- the enchants these pieces will need
    local enchants = {}
    for _, row in ipairs(I.rows) do
        local o = Picked(row)
        local want = A.EnchantKind(row.d.en)
        if o and want and GLYPH[want] then
            local link = row.item and row.item.link
            if o.kind == "rebuild" then
                link = GetItemSetCollectionPieceItemLink(o.piece, LINK_STYLE_DEFAULT, row.d.tr)
            end
            local has = A.EnchantKind(GetItemLinkFinalEnchantId(link))
            if has ~= want then
                enchants[#enchants + 1] = { row = row, has = has, want = want, cp = GetItemLinkRequiredChampionPoints(link) }
            end
        end
    end
    if #enchants > 0 then
        Head(GetString(SI_FURYSARMORY_TM_GROUP_ENCHANT))
        for _, e in ipairs(enchants) do
            local i = Left(e.row.name,
                zo_strformat(GetString(SI_FURYSARMORY_DIFF_HAS_WANTS), e.has and KindName(e.has) or GetString(SI_FURYSARMORY_NONE),
                    KindName(e.want)))
            local where = GlyphWhere(e.want, e.cp)
            local text = where == "bag" and GetString(SI_FURYSARMORY_TM_GLYPH_BAG)
                or (where == "bank" and GetString(SI_FURYSARMORY_TM_GLYPH_BANK)
                or (LibLazyCrafting and GetString(SI_FURYSARMORY_TM_GLYPH_MAKE) or GetString(SI_FURYSARMORY_TM_GLYPH_HAND)))
            local w = Ctl("why", i)
            w:ClearAnchors()
            w:SetAnchor(TOPLEFT, win, TOPLEFT, 24 + LEFT_W + 12, page.y + 8)
            w:SetDimensions(WIN_W - LEFT_W - 60, ROW_H - 10)
            w:SetColor(((where or LibLazyCrafting) and T().TEXT or T().WARN):UnpackRGBA())
            w:SetText(text)
            w:SetHidden(false)
            page.y = page.y + ROW_H
        end
    end
end

local function DrawTotals(need, mats, page)
    -- totals: Transmute Crystals needed against what you have
    local parts, short, any = {}, false, false
    for cur, amount in pairs(need) do
        any = true
        local have = Have(cur)
        if amount > have then short = true end
        parts[#parts + 1] = zo_strformat(GetString(SI_FURYSARMORY_TM_TOTAL), CurName(cur), amount, have)
    end
    -- improvement materials for the qualities picked
    for name, m in pairs(mats) do
        if m.count > m.have then short = true end
        parts[#parts + 1] = zo_strformat(GetString(SI_FURYSARMORY_TM_TOTAL), name, m.count, m.have)
    end
    -- Every drop-down gets the widest one's width, and the window grows to hold them
    local dropW = WIN_W - LEFT_W - 60
    for _, kind in ipairs({ "drop", "qdrop" }) do
        for _, c in pairs(pool[kind]) do
            if not c:IsControlHidden() then dropW = zo_max(dropW, c:GetWidth()) end
        end
    end
    for _, kind in ipairs({ "drop", "qdrop" }) do
        for _, c in pairs(pool[kind]) do c:SetWidth(dropW) end
    end
    local width = zo_max(WIN_W, 24 + LEFT_W + 12 + dropW + 24)
    win:SetWidth(width)
    local tot = win:GetNamedChild("Total")
    tot:ClearAnchors()
    tot:SetAnchor(TOPLEFT, win, TOPLEFT, 20, page.y + 8)
    tot:SetText(table.concat(parts, "    "))
    tot:SetWidth(width - 40)
    tot:SetColor((short and T().BAD or T().SUB):UnpackRGBA())
    FurysArmoryTransmuteGo:SetEnabled(any and not short and I.run == nil)
    FurysArmoryTransmuteStop:SetHidden(I.run == nil)
    win:SetHeight(page.y + 130)
end

function I.Draw()
    local page = {}   -- how far down the page is, and what the picks cost
    for _, list in pairs(pool) do
        for _, c in pairs(list) do c:SetHidden(true) end
    end
    local muted = T().HEX and T().HEX.MUTED or "8A86B0"
    page.y, page.n, page.heads = 96, 0, 0
    AddLabels(muted, page)
    -- fixable rows first (close matches, then missing pieces), then the ones the station can't do
    local groups = {
        { head = GetString(SI_FURYSARMORY_TM_GROUP_CLOSE), test = function(r) return r.item and #r.opts > 0 end },
        { head = GetString(SI_FURYSARMORY_TM_GROUP_MISSING), test = function(r) return not r.item and #r.opts > 0 end },
        { head = GetString(SI_FURYSARMORY_TM_GROUP_CANT), test = function(r) return #r.opts == 0 end },
    }
    DrawAllQuality(page)
    local need, mats = {}, {}
    AddRows(need, mats, page)
    for _, g in ipairs(groups) do
        local any = false
        for _, row in ipairs(I.rows) do
            local on = g.test(row)
            if on and not any then page.Head(g.head) end
            any = any or on
            if on then page.DrawRow(row) end
        end
    end
    DrawEnchants(page)
    DrawTotals(need, mats, page)
end

local function Hint(text) win:GetNamedChild("Hint"):SetText(text) end

local function Build()
    if built then return end
    built = true
    win = FurysArmoryTransmute
    T().Window(win)
    T().CloseTip(win:GetNamedChild("Close"))
    local tot = WINDOW_MANAGER:CreateControl("FurysArmoryTransmuteTotal", win, CT_LABEL)
    tot:SetFont(T().FONT_BODY)
    local go = T().Button("FurysArmoryTransmuteGo", win, GetString(SI_FURYSARMORY_TM_GO), function() A.TransmuteGo() end,
        GetString(SI_FURYSARMORY_TM_GO_TIP), "main")
    go:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)
    local close = T().Button("FurysArmoryTransmuteDone", win, GetString(SI_FURYSARMORY_CLOSE), function() A.HideTransmute() end,
        GetString(SI_FURYSARMORY_CLOSES_THIS_WINDOW))
    close:SetAnchor(LEFT, go, RIGHT, 8, 0)
    -- Stops after the piece being made now
    local stop = T().Button("FurysArmoryTransmuteStop", win, GetString(SI_LIBFURY_W_STOP), function()
        if I.run then
            I.run.stop = true
            Hint(GetString(SI_FURYSARMORY_TM_STOPPING))
        end
    end, GetString(SI_FURYSARMORY_TM_STOP_TIP))
    stop:SetAnchor(LEFT, close, RIGHT, 8, 0)
    stop:SetHidden(true)
    T().SkinAll(win)
end

function A.HideTransmute()
    if I.run then I.run.stop = true end   -- closing the window stops before the next piece
    if win then win:SetHidden(true) end
end

-- Closes by itself when you leave the station (unless it is still working).
local function WatchStation()
    if not win or win:IsHidden() then return end
    if GetInteractionType() ~= INTERACTION_RETRAIT and not I.run then
        win:SetHidden(true)
        return
    end
    zo_callLater(WatchStation, 1000)
end

function A.ShowTransmute(quiet)
    if not A.IsOn() then return end
    if I.run then return end   -- still working: the list on screen is the one being worked through
    local c = A.Char()
    local var = c.current and A.Var(c.current)
    if not var then
        if not quiet then A.Msg(GetString(SI_FURYSARMORY_TM_NOTHING)) end
        return
    end
    local found = Collect(A.VarSnap(var))
    if #found == 0 then
        if not quiet then A.Msg(GetString(SI_FURYSARMORY_TM_NOTHING)) end
        return
    end
    Build()
    I.rows, varName = found, var.name
    A.Theme.SetTitle(win, GetString(SI_FURYSARMORY_TM_TITLE), A.version)
    Hint(zo_strformat(GetString(SI_FURYSARMORY_TM_HINT), varName))
    I.Draw()
    win:SetHidden(false)
    A.Theme.OnTop(win)
    zo_callLater(WatchStation, 1000)
end

I.Picked, I.Hint = Picked, Hint
