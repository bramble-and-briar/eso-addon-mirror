-- The installed Fury addons, and the row of their icons in a window's title bar for when there is no Command
-- Center to draw it.

local L = LibFury

-- The installed Fury addons, A to Z, without the ones hiding in Stealth mode and without `skip`.
function L:Installed(skip)
    local list = {}
    local stealth = L:IsStealth()
    for i = 1, #L.all do
        local entry = L.all[i]
        if entry.name ~= skip and not (stealth and L:IsPrivate(entry.name)) then list[#list + 1] = entry end
    end
    table.sort(list, function(a, b)
        local na, nb = zo_strlower(a.name), zo_strlower(b.name)
        if na ~= nb then return na < nb end
        return a.name < b.name
    end)
    return list
end

-- Jump icons: the other Fury addons as small icons between a window's name and its version, built the
-- first time the window shows. Left-click opens the addon, right-click its settings.
local JUMP_ICON, JUMP_GAP = 30, 2
local jumpRows = {}

local function LayoutJump(row)
    local opts = row.opts
    local stealth = L:IsStealth()
    local previous, shown = opts.label, 0
    for _, item in ipairs(row.icons) do
        local hide = stealth and L:IsPrivate(item.entry.name)
        item.icon:SetHidden(hide)
        if not hide then
            shown = shown + 1
            item.icon:ClearAnchors()
            item.icon:SetAnchor(LEFT, previous, RIGHT, shown == 1 and 10 or JUMP_GAP, 0)
            previous = item.icon
        end
    end
    if row.more then
        local any = false
        for _, entry in ipairs(row.rest) do
            if not (stealth and L:IsPrivate(entry.name)) then any = true end
        end
        row.more:SetHidden(not any)
        if any then
            shown = shown + 1
            row.more:ClearAnchors()
            row.more:SetAnchor(LEFT, previous, RIGHT, shown == 1 and 10 or JUMP_GAP, 0)
            previous = row.more
        end
    end
    -- the version moves right of the icons, still on the title's baseline; Start here follows
    opts.version:ClearAnchors()
    if shown > 0 then
        opts.version:SetAnchor(BOTTOMLEFT, previous, BOTTOMRIGHT, 8, -3)
    else
        opts.version:SetAnchor(BOTTOMLEFT, opts.label, BOTTOMRIGHT, 8, -5)
    end
    if row.start then
        local offset = 8 + opts.version:GetTextWidth() + 14
        local icons = shown > 0 and (10 + shown * (JUMP_ICON + JUMP_GAP) - JUMP_GAP) or 0
        row.start:ClearAnchors()
        row.start:SetAnchor(LEFT, opts.label, RIGHT, icons + offset, 0)
    end
end

function L:JumpIcons(T, win, opts)
    local built = false
    local function Build()
        if built then return end
        built = true
        -- a host that loaded after this window was made draws them, as it always did
        local host = L:Host()
        if host then host:TitleIcons(win, opts) return end
        local others = {}
        for i = 1, #L.all do
            if L.all[i].name ~= opts.skip then others[#others + 1] = L.all[i] end
        end
        table.sort(others, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)
        local start = opts.start or win:GetNamedChild("StartHere")
        local left = start or opts.label
        local room = opts.rightOf:GetLeft() - (opts.reserve or 0) - left:GetRight() - 24
        local count = zo_min(#others, zo_floor(room / (JUMP_ICON + JUMP_GAP)))
        if count < 1 then return end
        -- When they don't all fit, the last spot is an arrow that lists the rest
        local rest = {}
        if count < #others then
            for i = count, #others do rest[#rest + 1] = others[i] end
            count = count - 1
        end

        local row = { opts = opts, start = start, icons = {} }
        for i = 1, count do
            local entry = others[i]
            local glyph = entry.glyph or "EsoUI/Art/MainMenu/menuBar_collections_up.dds"
            local icon = L.Make(win:GetName() .. "FuryIcon" .. i, win, "Button", { OnClicked = function(_, button)
                if button == MOUSE_BUTTON_INDEX_RIGHT then
                    if entry.settings then entry.settings() end
                else
                    entry.open()
                end
            end })
            icon:SetNormalTexture(glyph)
            icon:SetMouseOverTexture((string.gsub(glyph, "_up%.dds$", "_over.dds")))
            icon:EnableMouseButton(MOUSE_BUTTON_INDEX_RIGHT, true)
            T.Tip(icon, entry.name .. "\n" .. GetString(SI_LIBFURY_JUMP_TIP))
            icon:SetDimensions(JUMP_ICON, JUMP_ICON)
            icon:SetDrawLayer(DL_CONTROLS)
            icon:SetDrawLevel(1)
            row.icons[i] = { icon = icon, entry = entry }
        end
        if #rest > 0 then
            local more = WINDOW_MANAGER:CreateControl(win:GetName() .. "FuryIconMore", win, CT_BUTTON)
            more:SetDimensions(JUMP_ICON, JUMP_ICON)
            more:SetDrawLayer(DL_CONTROLS)
            more:SetDrawLevel(1)
            local arrow = WINDOW_MANAGER:CreateControl(nil, more, CT_TEXTURE)
            arrow:SetTexture("EsoUI/Art/Miscellaneous/list_sortDown.dds")
            arrow:SetDimensions(16, 16)
            arrow:SetAnchor(CENTER, more, CENTER, 0, 1)
            more:SetHandler("OnClicked", function()
                ClearMenu()
                for _, entry in ipairs(rest) do
                    if not (L:IsStealth() and L:IsPrivate(entry.name)) then AddMenuItem(entry.name, function() entry.open() end) end
                end
                ShowMenu(more)
            end)
            T.Tip(more, GetString(SI_LIBFURY_JUMP_MORE))
            row.more, row.rest = more, rest
        end
        if #jumpRows == 0 then
            -- an addon that hides in Stealth mode leaves no gap
            L:OnStealth(function() for _, r in ipairs(jumpRows) do LayoutJump(r) end end)
        end
        jumpRows[#jumpRows + 1] = row
        LayoutJump(row)
    end
    ZO_PreHookHandler(win, "OnEffectivelyShown", Build)
    if not win:IsHidden() then Build() end
end
