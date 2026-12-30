-- A Fury window: its frame and title, its place in front, its fade, the Start here and settings buttons, tabs,
-- and the text an empty list shows.

local L = LibFury
local Inner = L.inner
local Paint, Corners = Inner.Paint, Inner.Corners

-- The window you just opened is in front of every other Fury window. One list for all the addons,
-- numbered upward from TOP_BASE, so the numbers stay far below 140, where the game puts its
-- tooltips.
local TOP_BASE = 20
L.open = L.open or {}

local TITLE_BAR_SMALL = 36   -- small windows (pickers, export, pop-ups)
local TITLE_BAR = 46         -- how far down the accent line under the title sits

Inner.AddPart(function(T)
    -- The game draws in three tiers, and a higher tier is always drawn over a lower one; clicking only
    -- changes the order inside a tier.
    T.WINDOW_TIER = DT_LOW
    T.POPUP_TIER = DT_MEDIUM
    T.POPUP_LEVEL = ZO_MEDIUM_TIER_KEYBOARD_STANDARD_DIALOG

    function T.OnTop(win)
        local list, kept = L.open, {}
        for i = 1, #list do
            local other = list[i]
            if other ~= win and not other:IsHidden() then kept[#kept + 1] = other end
        end
        kept[#kept + 1] = win
        L.open = kept
        win:SetDrawTier(T.WINDOW_TIER)
        for i = 1, #kept do
            local w = kept[i]
            w:SetDrawLevel(TOP_BASE + i)
            -- The window's resize frame keeps the window's place in the order.
            if w.furyGripFrame then
                w.furyGripFrame:SetDrawTier(T.WINDOW_TIER)
                w.furyGripFrame:SetDrawLevel(TOP_BASE + i)
            end
            if w.furyCCPanel then
                w.furyCCPanel:SetDrawTier(T.WINDOW_TIER)
                w.furyCCPanel:SetDrawLevel(TOP_BASE + i)
            end
        end
        win:BringWindowToTop()
    end

    -- Every time the window shows, and when you click it.
    function T.KeepOnTop(win)
        if win.furyOnTop then return end
        win.furyOnTop = true
        win:SetHandler("OnEffectivelyShown", function(self) T.OnTop(self) end, "FuryOnTop")
        win:SetHandler("OnMouseDown", function(self) T.OnTop(self) end, "FuryOnTop")
    end

    -- Windows fade in over 0.12 seconds when they open. Closing stays instant.
    T.FADE_MS = 120
    function T.FadeIn(win)
        if win.furyFade then return end
        local timeline = ANIMATION_MANAGER:CreateTimeline()
        local fade = timeline:InsertAnimation(ANIMATION_ALPHA, win, 0)
        fade:SetAlphaValues(0, 1)
        fade:SetDuration(T.FADE_MS)
        win.furyFade = timeline
        win:SetHandler("OnEffectivelyShown", function() timeline:PlayFromStart() end, "FuryNight")
    end
end)

Inner.AddPart(function(T, K)
    local GLYPH = K.GLYPH

    -- "Nothing here yet": the addon's glyph, a line of text and an optional button, in the middle of
    -- an empty list. T.ShowEmpty(empty, text) shows it with that text, nil hides it.
    function T.EmptyState(name, parent, buttonText, onClick, tip)
        local empty = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
        empty:SetDimensions(420, 160)
        empty:SetAnchor(CENTER, parent, CENTER, 0, -20)
        empty:SetHidden(true)
        local glyph = WINDOW_MANAGER:CreateControl(name .. "Glyph", empty, CT_TEXTURE)
        glyph:SetTexture(GLYPH)
        glyph:SetDimensions(64, 64)
        glyph:SetAnchor(TOP, empty, TOP, 0, 0)
        Paint(glyph, T.VIOLET)
        glyph:SetAlpha(0.5)
        local label = WINDOW_MANAGER:CreateControl(name .. "Text", empty, CT_LABEL)
        label:SetFont(T.FONT_BODY)
        label:SetWidth(420)
        label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        Paint(label, T.SUB)
        label:SetAnchor(TOP, glyph, BOTTOM, 0, 10)
        empty.label = label
        if buttonText then
            local button = T.Button(name .. "Button", empty, buttonText, onClick, tip, "main")
            button:SetDimensions(180, 30)
            button:SetAnchor(TOP, label, BOTTOM, 0, 14)
            empty.button = button
        end
        return empty
    end

    function T.ShowEmpty(empty, text)
        empty:SetHidden(not text)
        if text then empty.label:SetText(text) end
    end

    -- Window frame: the soft panel, glyph, Prose Antique title and the accent line. Call once after the XML is
    -- loaded.
    function T.Window(win, opts)
        opts = opts or {}
        if K.PRIVATE then L:GuardWindow(win) end   -- won't stay open in Stealth mode
        T.KeepOnTop(win)                          -- opens in front of the other Fury windows
        local bar = opts.bar or (opts.small and TITLE_BAR_SMALL or TITLE_BAR)
        if not opts.still then T.FadeIn(win) end

        local bg = win:GetNamedChild(opts.bg or "Bg")
        bg:SetDrawLayer(DL_BACKGROUND)
        bg:SetDrawLevel(0)
        bg:SetAlpha(1)
        -- The backdrop itself is see-through; T.SoftBack draws the worn, fading panel.
        bg:SetCenterColor(0, 0, 0, 0)
        bg:SetEdgeColor(0, 0, 0, 0)
        T.SoftBack(win)

        local title = win:GetNamedChild(opts.title or "Title")
        title:SetFont(opts.font or (opts.small and T.FONT_SECTION or T.FONT_TITLE))
        if opts.plain then return end
        Paint(title, T.TEXT)

        -- No glow. The violet line under the title fades out at both ends.
        local line = T.Rect("$(parent)ThemeLine", win, T.VIOLET, DL_BACKGROUND, 2)
        line:SetAnchor(TOPLEFT, win, TOPLEFT, 8, bar)
        line:SetAnchor(BOTTOMRIGHT, win, TOP, 0, bar + 2)
        Corners(line, T.VIOLET, 0, 1, 0, 1)
        local line2 = T.Rect("$(parent)ThemeLine2", win, T.VIOLET, DL_BACKGROUND, 2)
        line2:SetAnchor(TOPLEFT, win, TOP, 0, bar)
        line2:SetAnchor(BOTTOMRIGHT, win, TOPRIGHT, -8, bar + 2)
        Corners(line2, T.VIOLET, 1, 0, 1, 0)

        if opts.center then return end

        local glyph = WINDOW_MANAGER:CreateControl("$(parent)ThemeGlyph", win, CT_TEXTURE)
        glyph:SetTexture(GLYPH)
        if opts.small then
            glyph:SetDimensions(26, 26)
            glyph:SetAnchor(TOPLEFT, win, TOPLEFT, 10, 6)
        else
            glyph:SetDimensions(34, 34)
            glyph:SetAnchor(TOPLEFT, win, TOPLEFT, 12, 7)
        end
        Paint(glyph, T.VIOLET)

        title:ClearAnchors()
        title:SetAnchor(LEFT, glyph, RIGHT, 6, 1)
    end

    -- Show or hide a row's hover highlight (a child texture named Highlight).
    function T.RowHover(row, on)
        row:GetNamedChild("Highlight"):SetHidden(not on)
    end
end)

Inner.AddPart(function(T)
    -- The same window header in every Fury addon: glyph, title, version, Start here, then search, the
    -- settings gear and the close button. Every one of them has a hover tip.
    T.VERSION_COLOR = "|c" .. T.HEX.MUTED

    T.FONT_VERSION = T.Font(L.FONT_14)

    -- "Fury's Something  v1.2.3" in one text, the version muted (for places without a title bar).
    function T.TitleText(text, version)
        return text .. "  " .. T.VERSION_COLOR .. "v" .. version .. "|r"
    end

    -- Sets a window's title, with its version in small print right after it (a label of its own,
    -- `<window>FuryVersion`, sitting on the title's baseline). `name` is the Title label's child
    -- name (default "Title").
    function T.SetTitle(win, text, version, name)
        local label = win:GetNamedChild(name or "Title")
        local info = win.furyTitle
        if not info then
            local small = WINDOW_MANAGER:CreateControl(win:GetName() .. "FuryVersion", win, CT_LABEL)
            small:SetFont(T.FONT_VERSION)
            small:SetAnchor(BOTTOMLEFT, label, BOTTOMRIGHT, 8, -5)
            info = { versionLabel = small }
            win.furyTitle = info
        end
        info.label, info.text, info.version = label, text, version
        label:SetText(text)
        info.versionLabel:SetText(T.VERSION_COLOR .. "v" .. version .. "|r")
    end

    -- The close button's tip, the same words everywhere.
    function T.CloseTip(button, text)
        T.Tip(button, text or GetString(SI_LIBFURY_CLOSE_ESC))
    end

    -- The settings gear, left of `anchorTo` (normally the close button).
    function T.Gear(win, anchorTo, onClick, tip)
        local gear = WINDOW_MANAGER:CreateControl(win:GetName() .. "Gear", win, CT_BUTTON)
        gear:SetDimensions(32, 32)
        gear:SetAnchor(RIGHT, anchorTo, LEFT, -10, 0)
        gear:SetNormalTexture("/esoui/art/chatwindow/chat_options_up.dds")
        gear:SetPressedTexture("/esoui/art/chatwindow/chat_options_down.dds")
        gear:SetMouseOverTexture("/esoui/art/chatwindow/chat_options_over.dds")
        gear:SetHandler("OnClicked", onClick)
        T.Tip(gear, tip)
        return gear
    end

    -- How far right of the title label the Start here button starts: past the small version.
    function T.StartOffset(win)
        local info = win.furyTitle
        if not info then return 14 end
        return 8 + info.versionLabel:GetTextWidth() + 14
    end

    -- The Start here button, right after the title and its version.
    function T.StartButton(win, onClick, tip, title)
        local start = WINDOW_MANAGER:CreateControlFromVirtual(win:GetName() .. "StartHere", win, "ZO_DefaultButton")
        start:SetDimensions(110, 28)
        start:SetAnchor(LEFT, title or win:GetNamedChild("Title"), RIGHT, T.StartOffset(win), 0)
        start:SetText(GetString(SI_LIBFURY_START_HERE))
        T.SkinButton(start)
        start:SetHandler("OnClicked", onClick)
        T.Tip(start, tip)
        T.KeepStart(start)
        return start
    end
end)

Inner.AddPart(function(T)
    -- Tabs: bold lavender words, white on hover, and the tab you are on is white with a violet
    -- line under it. A tab is a plain button, so SetText, SetEnabled and OnClicked work as usual;
    -- call T.TabActive to mark the one you are on.
    T.FONT_TAB = T.Font(L.FONT_18_THICK)

    -- own: the tab's handlers ({ OnClicked = fn }), kept without a game call (L.Make).
    function T.Tab(name, parent, own)
        local tab = own and L.Make(name, parent, "Button", own) or WINDOW_MANAGER:CreateControl(name, parent, CT_BUTTON)
        tab:SetFont(T.FONT_TAB)
        tab:SetNormalFontColor(T.SUB:UnpackRGBA())
        tab:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
        tab:SetPressedFontColor(T.TEXT:UnpackRGBA())
        tab:SetDisabledFontColor(T.TEXT:UnpackRGBA())
        local line = T.Rect(name .. "Line", tab, T.VIOLET, DL_CONTROLS, 2)
        line:SetAnchor(BOTTOMLEFT, tab, BOTTOMLEFT, 4, 0)
        line:SetAnchor(BOTTOMRIGHT, tab, BOTTOMRIGHT, -4, 0)
        line:SetHeight(3)
        line:SetHidden(true)
        tab.furyLine = line
        return tab
    end

    function T.TabActive(tab, active)
        tab:SetEnabled(not active)
        tab.furyLine:SetHidden(not active)
    end

    -- The thin indigo line the tabs sit on.
    function T.TabLine(name, tabs)
        local line = T.Rect(name, tabs:GetParent(), T.EDGE, DL_BACKGROUND, 2)
        line:SetAnchor(TOPLEFT, tabs, BOTTOMLEFT, 0, 1)
        line:SetAnchor(TOPRIGHT, tabs, BOTTOMRIGHT, 0, 1)
        line:SetHeight(1)
        return line
    end
end)
