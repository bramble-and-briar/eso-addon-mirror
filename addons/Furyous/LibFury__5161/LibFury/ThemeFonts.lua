-- The fonts of an addon's helpers (ESO's own faces only), and the ESO theme for controls made in XML.

local L = LibFury

L.inner.AddPart(function(T)
    local ESO = T.ESO

    -- Fonts (ESO's own faces only)
    T.FONT_TITLE   = L.FONT_26_THICK
    T.FONT_SECTION = L.FONT_22_THICK
    T.FONT_FLOAT   = "$(ANTIQUE_FONT)|22|outline"          -- text drawn over the game world
    -- Prose Antique on all window text (look "E"). Numbers drawn over the game world keep the game's
    -- own number font.
    T.FONT_HEADER  = "$(ANTIQUE_FONT)|19|soft-shadow-thick"
    T.FONT_BODY    = L.FONT_18
    T.FONT_NUMBER  = L.FONT_24_THICK
    T.FONT_BOLD    = L.FONT_18_THICK
    T.FONT_SMALL   = L.FONT_15 -- notes, hover tips
    T.FONT_ALERT   = "$(ANTIQUE_FONT)|40|outline"          -- the one big line of an alert
    -- A light button has dark text, and a shadow under dark letters on a light fill smears them, so
    -- light buttons draw it with none.
    T.FONT_BUTTON_LIGHT = L.FONT_18_PLAIN
    -- The same at another size, for buttons that grow (the raffle draw show): light = no shadow.
    function T.ButtonFont(size, light)
        size = math.max(math.floor((size or 18) + 0.5), 12)
        if light then return string.format("$(ANTIQUE_FONT)|%d", size) end
        return string.format("$(ANTIQUE_FONT)|%d|soft-shadow-thick", size)
    end
    -- The ESO theme writes with the game's own fonts (the game's body and bold faces) in place of
    -- Prose Antique.
    if ESO then
        T.FONT_TITLE   = "$(BOLD_FONT)|26|soft-shadow-thick"
        T.FONT_SECTION = "$(BOLD_FONT)|22|soft-shadow-thick"
        T.FONT_FLOAT   = "$(BOLD_FONT)|22|outline"
        T.FONT_HEADER  = "$(BOLD_FONT)|18|soft-shadow-thick"
        T.FONT_BODY    = "$(MEDIUM_FONT)|17|soft-shadow-thin"
        T.FONT_NUMBER  = "$(BOLD_FONT)|22|soft-shadow-thick"
        T.FONT_BOLD    = "$(BOLD_FONT)|17|soft-shadow-thick"
        T.FONT_SMALL   = "$(MEDIUM_FONT)|15|soft-shadow-thin"
        T.FONT_ALERT   = "$(BOLD_FONT)|36|outline"
        T.FONT_BUTTON_LIGHT = "$(BOLD_FONT)|17"
        function T.ButtonFont(size, light)
            size = math.max(math.floor((size or 18) + 0.5), 12)
            if light then return string.format("$(BOLD_FONT)|%d", size) end
            return string.format("$(BOLD_FONT)|%d|soft-shadow-thick", size)
        end
    end

    -- A font written with Prose Antique, in this addon's theme: as it is in Fury's theme; in the ESO
    -- theme the game's bold face (thick shadow or outline) or body face (the rest).
    function T.Font(font)
        if not ESO or type(font) ~= "string" then return font end
        local face = (string.find(font, "thick", 1, true) or string.find(font, "outline", 1, true))
            and "$(BOLD_FONT)" or "$(MEDIUM_FONT)"
        return (string.gsub(font, "%$%(ANTIQUE_FONT%)", face))
    end

    -- The ESO theme for controls an addon made in XML (labels, text boxes, lines). Fury's theme keeps
    -- the XML look. xmlLook = { { controlName, font, colorKey }, ... } is done once the addon has
    -- loaded; rowLook[template] = { { childName, font, colorKey }, ...
    function T.ThemeXml(addonName, xmlLook, rowLook, look)
        look = look or function(control, font, color)
            if not control then return end
            if font then control:SetFont(T.Font(font)) end
            if color then control:SetColor(T[color]:UnpackRGBA()) end
        end
        if ESO then
            local tag = addonName .. "Theme"
            EVENT_MANAGER:RegisterForEvent(tag, EVENT_ADD_ON_LOADED, function(_, name)
                if name ~= addonName then return end
                EVENT_MANAGER:UnregisterForEvent(tag, EVENT_ADD_ON_LOADED)
                for _, s in ipairs(xmlLook) do look(_G[s[1]], s[2], s[3]) end
            end)
        end
        return function(row, template)
            if not ESO or row.furyThemed then return end
            row.furyThemed = true
            for _, s in ipairs(rowLook[template] or {}) do look(row:GetNamedChild(s[1]), s[2], s[3], s[4]) end
        end
    end
end)
