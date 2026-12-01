-- The old-map style: the game's own map tinted sepia on a torn sheet of paper. Cosmetic only;
-- map selection, zoom and pin positions remain native, and nothing is hooked.
local addon = PBS_MINIMAP
if not addon then return end

-- The map's straight edge lies FRAME_INSET texels inside the 512 texture, under opaque paper
-- (tools/make_parchment.py checks it). So the sheet is drawn larger than the viewport rather
-- than the viewport being clipped to the sheet: ZO_WorldMapScroll is a Scroll control with a
-- clip of its own, and what ClearRectangularClip would leave of that is not known.
local FRAME_INSET, FRAME_SIZE = 34, 512
local OUTSET = FRAME_INSET / (FRAME_SIZE - 2 * FRAME_INSET)
local ROSE_SIZE = 128
local ROSE_SCALE, ROSE_MARGIN, ROSE_ALPHA = 0.24, 0.03, 0.9
local TITLE_GAP = 4

-- Multiplied into the tiles after most of their colour is taken out.
local TINT_R, TINT_G, TINT_B, DESATURATION = 1, 0.91, 0.72, 0.7
-- The bare sheet: tiles still loading, and whatever lies beyond the edge of the map.
local PAPER_R, PAPER_G, PAPER_B = 0.63, 0.54, 0.38

local RETRY_TICKS, MAX_TRIES = 10, 6

-- ---------------------------------------------------------------------------------------------
-- Textures: same search as the compass frame (see StyleTextureRoots in Compass.lua), bounded.
-- ---------------------------------------------------------------------------------------------
local pieces = {}

local function TryTexture(piece, rootIndex)
    piece.roots = piece.roots or addon.StyleTextureRoots()
    piece.rootIndex, piece.wait, piece.tries = rootIndex, 0, (piece.tries or 0) + 1
    piece.control:SetTexture(piece.roots[rootIndex] .. piece.file)
end

-- Called from the 50ms watch; does nothing once every piece has loaded or run out of tries.
function addon:PollParchmentTextures()
    for i = 1, #pieces do
        local piece = pieces[i]
        local control = piece.control
        if not piece.settled and not control:IsHidden() then
            local width = control:IsTextureLoaded() and control:GetTextureFileDimensions()
            if width == piece.size then
                piece.settled, piece.loaded = true, true
            else
                piece.wait = piece.wait + 1
                if piece.wait >= RETRY_TICKS then
                    if piece.tries >= MAX_TRIES then
                        piece.settled = true
                    else
                        TryTexture(piece, piece.rootIndex % #piece.roots + 1)
                    end
                end
            end
        end
    end
end

local function CreatePiece(name, file, size, level)
    local control = WINDOW_MANAGER:CreateControl(name, ZO_WorldMap, CT_TEXTURE)
    control:SetMouseEnabled(false)
    control:SetExcludeFromResizeToFitExtents(true)
    control:SetDrawTier(DT_HIGH)
    control:SetDrawLayer(DL_OVERLAY)
    control:SetDrawLevel(level)
    control:SetHidden(true)
    local piece = {control = control, file = file, size = size}
    pieces[#pieces + 1] = piece
    TryTexture(piece, 1)
    return control
end

local function Build(self, scroll)
    -- Plain colour, no file, the way the client's own black backing is made. It takes that
    -- backing's place: behind the scroll, whose contents sit in tier MEDIUM and above.
    local fill = WINDOW_MANAGER:CreateControl("PBsMiniMapParchmentFill", ZO_WorldMap, CT_TEXTURE)
    fill:SetMouseEnabled(false)
    fill:SetExcludeFromResizeToFitExtents(true)
    fill:SetDrawTier(DT_LOW)
    fill:SetDrawLayer(DL_BACKGROUND)
    fill:SetDrawLevel(0)
    fill:SetColor(PAPER_R, PAPER_G, PAPER_B, 1)
    fill:SetAnchor(TOPLEFT, scroll, TOPLEFT)
    fill:SetAnchor(BOTTOMRIGHT, scroll, BOTTOMRIGHT)
    fill:SetHidden(true)
    self.parchmentFill = fill

    local frame = CreatePiece("PBsMiniMapParchmentFrame", "assets/parchment-frame.dds", FRAME_SIZE, 200)
    frame:SetAnchor(CENTER, scroll, CENTER)
    self.parchmentFrame = frame

    local rose = CreatePiece("PBsMiniMapParchmentRose", "assets/parchment-rose.dds", ROSE_SIZE, 201)
    rose:SetAlpha(ROSE_ALPHA)
    self.parchmentRose = rose
end

-- ---------------------------------------------------------------------------------------------
-- Tiles. Pooled controls shared with the standard map, so every one tinted is remembered and
-- put back to the plain white the client leaves them at (nothing in its Lua colours a tile).
-- The pool never discards a control, so this holds at most as many as it has.
-- ---------------------------------------------------------------------------------------------
local tinted, anyTinted = {}, false

local function TintTiles()
    local tiles = WORLD_MAP_TILES_MANAGER
    if not tiles or not tiles.GetActiveObject then return end
    for i = 1, tiles.totalTiles or 0 do
        local tile = tiles:GetActiveObject(i)
        if tile and not tinted[tile] then
            tinted[tile], anyTinted = true, true
            tile:SetDesaturation(DESATURATION)
            tile:SetColor(TINT_R, TINT_G, TINT_B, 1)
        end
    end
end

local function RestoreTiles()
    if not anyTinted then return end
    for tile in pairs(tinted) do
        tile:SetDesaturation(0)
        tile:SetColor(1, 1, 1, 1)
        tinted[tile] = nil
    end
    anyTinted = false
end

-- Beyond the map's edge the game draws a tiled table-top inside the scroll. Off while the sheet
-- is up, so bare paper shows there instead.
local function SetTableTopHidden(self, hidden)
    local background = ZO_WorldMapContainerBackground
    if not background then return end
    if hidden then
        if self.parchmentTableTopWas == nil then
            self.parchmentTableTopWas = background:IsControlHidden()
        end
        if not background:IsControlHidden() then background:SetHidden(true) end
    elseif self.parchmentTableTopWas ~= nil then
        background:SetHidden(self.parchmentTableTopWas)
        self.parchmentTableTopWas = nil
    end
end

-- Driven by ApplyLiteMapStyle (Compass.lua): five times a second and on every change that
-- matters, including the way into dormancy.
function addon:ApplyParchmentStyle(active)
    if not active then
        -- Nothing to undo unless it has been up.
        if self.parchmentActive then
            self.parchmentActive = false
            self.parchmentFill:SetHidden(true)
            self.parchmentFrame:SetHidden(true)
            self.parchmentRose:SetHidden(true)
            self.zoneTitleLift = nil
            RestoreTiles()
            SetTableTopHidden(self, false)
        end
        return
    end

    local scroll = ZO_WorldMapScroll
    if not self.parchmentFrame then Build(self, scroll) end
    self.parchmentActive = true
    SetTableTopHidden(self, true)
    TintTiles()

    local showSheet = self.account.showBorder and true or false
    local width, height = scroll:GetDimensions()
    local outX, outY = width * OUTSET, height * OUTSET
    if self.parchmentW ~= width or self.parchmentH ~= height then
        self.parchmentW, self.parchmentH = width, height
        local short = math.min(width, height)
        self.parchmentFrame:SetDimensions(width + 2 * outX, height + 2 * outY)
        self.parchmentRose:SetDimensions(short * ROSE_SCALE, short * ROSE_SCALE)
        self.parchmentRose:ClearAnchors()
        self.parchmentRose:SetAnchor(TOPLEFT, scroll, TOPLEFT, width * ROSE_MARGIN, height * ROSE_MARGIN)
    end
    self.parchmentFill:SetHidden(false)
    self.parchmentFrame:SetHidden(not showSheet)
    self.parchmentRose:SetHidden(not showSheet)
    -- The zone name stands on the window's top edge, which the sheet rises above.
    self.zoneTitleLift = showSheet and outY + TITLE_GAP or nil
end

-- One line for the troubleshooting report, built only when the button is pressed.
function addon:FormatParchmentState()
    if not self.parchmentFrame then return nil end
    local frame, rose = pieces[1], pieces[2]
    return string.format("parchment frame=%s (%s) tries=%d rose=%s tries=%d file=%s",
        tostring(frame.loaded), tostring(frame.settled), frame.tries,
        tostring(rose.loaded), rose.tries, tostring(frame.roots[frame.rootIndex]))
end
