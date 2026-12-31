-- Where's My Stuff? - draws text with the pixel letters in font.dds.
-- Understands the game's |cRRGGBB...|r colors and |t16:16:picture|t icons, and wraps between words.

local WMS = WheresMyStuff

local FILE = "WheresMyStuff/font.dds"
local FILE_SIZE = 1024
local CELL_WIDTH, CELL_HEIGHT, COLUMNS, DETAIL = 16, 20, 21, 3    -- DETAIL: size of one pixel in the file
local BASE = 15             -- the pixel row letters stand on
local SPACE = 4
local DOT = 46

local LETTERS, CAPITALS = WMS.LETTERS, WMS.CAPITALS
-- letters with no drawing of their own
for code, plain in pairs({ [195] = 65, [209] = 78, [213] = 79, [160] = 32 }) do LETTERS[code] = LETTERS[code] or LETTERS[plain] end

-- one style per kind of text: size of a pixel, letter height, which set
function WMS.MakeStyle(pixel, isCapitals)
    return { pixel = pixel, cap = isCapitals and 7 or 10, isCapitals = isCapitals, name = pixel .. (isCapitals and "C" or "R") }
end

-- flipX and flipY turn the picture around
function WMS.SetPicture(texture, index, width, height, flipX, flipY)
    local left, top = index % COLUMNS * CELL_WIDTH * DETAIL, math.floor(index / COLUMNS) * CELL_HEIGHT * DETAIL
    local right, bottom = left + width * DETAIL, top + height * DETAIL
    if flipX then left, right = right, left end
    if flipY then top, bottom = bottom, top end
    texture:SetTextureCoords(left / FILE_SIZE, right / FILE_SIZE, top / FILE_SIZE, bottom / FILE_SIZE)
end

local function GetLetter(code, isCapitals)
    if isCapitals then
        if code >= 97 and code <= 122 then code = code - 32 end
        if code == 8217 then code = 39 end
        return CAPITALS[code]
    end
    return LETTERS[code]
end

-- Splits text into words of letters and icons. Returns nothing if a letter can't be drawn.
local function Split(text, color, isCapitals, pixelSize)
    local words, word = {}, { width = 0, gap = 0 }
    local current, position, length = color, 1, #text
    local function EndWord()
        if #word > 0 then
            words[#words + 1] = word
            word = { width = 0, gap = 0 }
        end
    end
    while position <= length do
        local byte = text:byte(position)
        local nextTwo = byte == 124 and text:sub(position, position + 1)
        local hex = nextTwo == "|c" and text:match("^%x%x%x%x%x%x", position + 2)
        if hex then
            current = { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 }
            position = position + 8
        elseif nextTwo == "|r" then
            current = color
            position = position + 2
        elseif nextTwo == "|t" then
            local size, picture, finish = text:match("^|t(%d+):%d+:([^|]*)|t()", position)
            if not size then return end
            word[#word + 1] = { picture = picture, width = tonumber(size) / pixelSize }
            word.width = word.width + word[#word].width
            position = finish
        elseif byte == 32 then
            EndWord()
            word.gap = word.gap + SPACE
            position = position + 1
        else
            local code, size = byte, 1
            if byte >= 194 and byte < 224 then
                code, size = (byte - 192) * 64 + (text:byte(position + 1) or 128) - 128, 2
            elseif byte >= 224 and byte < 240 then
                code, size = (byte - 224) * 4096 + ((text:byte(position + 1) or 128) - 128) * 64 + (text:byte(position + 2) or 128) - 128, 3
            end
            local letter = GetLetter(code, isCapitals)
            if not letter then return end
            word[#word + 1] = { index = math.floor(letter / 16), width = letter % 16 + 1, color = current }
            word.width = word.width + letter % 16 + 1
            position = position + size
        end
    end
    EndWord()
    return words
end

local Line = ZO_InitializingObject:Subclass()
WMS.Line = Line

function Line:Initialize(parent, isRight)
    self.control = WINDOW_MANAGER:CreateControl(nil, parent, CT_CONTROL)
    self.control:SetMouseEnabled(false)
    self.parent, self.isRight = parent, isRight
    self.letters, self.pictures = {}, {}
end

function Line:SetHidden(hidden)
    if self.hidden ~= hidden then
        self.hidden = hidden
        self.control:SetHidden(hidden)
    end
end

function Line:NewTexture()
    local texture = WINDOW_MANAGER:CreateControl(nil, self.control, CT_TEXTURE)
    texture:SetDrawLevel(6)
    texture:SetMouseEnabled(false)
    return texture
end

-- Writes the text and returns how wide and tall it came out. Text that hasn't changed isn't drawn again.
function Line:Write(x, y, width, style, scale, color, text, lines)
    lines = lines or 1
    if self.x ~= x or self.y ~= y then
        self.x, self.y = x, y
        self.control:ClearAnchors()
        self.control:SetAnchor(TOPLEFT, self.parent, TOPLEFT, x, y)
    end
    self:SetHidden(false)
    local key = string.format("%s\n%s %.2f %.1f %d %.3f %.3f %.3f", text, style.name, scale, width, lines, color[1], color[2], color[3])
    if key ~= self.key then
        self.key = key
        self:Render(width, style, scale, color, text, lines)
        self.control:SetDimensions(width, self.height)
    end
    return self.width, self.height
end

function Line:Render(width, style, scale, color, text, lines)
    local size = style.pixel * scale
    local words = Split(text, color, style.isCapitals, size)
    if not words and style.isCapitals then
        style = WMS.MakeStyle(style.pixel * .75, false)
        size = style.pixel * scale
        words = Split(text, color, false, size)
    end
    self.usedLetters, self.usedPictures = 0, 0
    if words then
        if self.label then self.label:SetHidden(true) end
        self:RenderWords(words, width / size, style, size, lines, color)
    else
        self:RenderLabel(width, style, size, color, text, lines)
    end
    for index = self.usedLetters + 1, self.shownLetters or 0 do self.letters[index]:SetHidden(true) end
    for index = self.usedPictures + 1, self.shownPictures or 0 do self.pictures[index]:SetHidden(true) end
    self.shownLetters, self.shownPictures = self.usedLetters, self.usedPictures
end

function Line:RenderWords(words, room, style, size, lines, color)
    -- decide where everything goes
    local rows, row, x = {}, { width = 0 }, 0
    rows[1] = row
    local dot = GetLetter(DOT, style.isCapitals)
    local dotWidth = dot % 16 + 1
    local isFull
    for index, word in ipairs(words) do
        local gap = #row > 0 and word.gap or 0
        if #row > 0 and x + gap + word.width > room and #rows < lines then
            row = { width = 0 }
            rows[#rows + 1] = row
            x, gap = 0, 0
        end
        x = x + gap
        local isLast = #rows == lines
        for position, cell in ipairs(word) do
            if x + cell.width > room + 1 and #row > 0 then
                if isLast then
                    isFull = true
                    break
                end
                row = { width = 0 }
                rows[#rows + 1] = row
                x, isLast = 0, #rows == lines
            end
            row[#row + 1] = cell
            cell.x = x
            x = x + cell.width
            row.width = x
        end
        if isFull then
            -- no room left: end with two dots
            while #row > 0 and row.width + dotWidth * 2 > room do
                row.width = row[#row].x
                row[#row] = nil
            end
            for _ = 1, 2 do
                row[#row + 1] = { index = math.floor(dot / 16), width = dotWidth, x = row.width, color = color }
                row.width = row.width + dotWidth
            end
            break
        end
    end

    -- and draw it
    local lineHeight = style.cap + 5
    local widest = 0
    for rowIndex, cells in ipairs(rows) do
        widest = math.max(widest, cells.width)
        local start = self.isRight and room - cells.width or 0
        local top = (rowIndex - 1) * lineHeight
        for _, cell in ipairs(cells) do
            if cell.index then
                self:AddLetter(cell, (start + cell.x - 1) * size, (top + 2 - BASE + style.cap) * size, size)
            else
                self:AddPicture(cell, (start + cell.x) * size, (top + 2 + style.cap / 2 - cell.width / 2) * size, cell.width * size)
            end
        end
    end
    self.width, self.height = widest * size, #rows * lineHeight * size
end

function Line:AddLetter(cell, x, y, size)
    self.usedLetters = self.usedLetters + 1
    local texture = self.letters[self.usedLetters]
    if not texture then
        texture = self:NewTexture()
        texture:SetTexture(FILE)
        self.letters[self.usedLetters] = texture
    end
    WMS.SetPicture(texture, cell.index, cell.width + 1, CELL_HEIGHT)
    texture:SetDimensions((cell.width + 1) * size, CELL_HEIGHT * size)
    texture:ClearAnchors()
    texture:SetAnchor(TOPLEFT, self.control, TOPLEFT, x, y)
    texture:SetColor(cell.color[1], cell.color[2], cell.color[3], 1)
    texture:SetHidden(false)
end

function Line:AddPicture(cell, x, y, width)
    self.usedPictures = self.usedPictures + 1
    local texture = self.pictures[self.usedPictures]
    if not texture then
        texture = self:NewTexture()
        self.pictures[self.usedPictures] = texture
    end
    texture:SetTexture(cell.picture or "")
    texture:SetDimensions(width, width)
    texture:ClearAnchors()
    texture:SetAnchor(TOPLEFT, self.control, TOPLEFT, x, y)
    texture:SetHidden(false)
end

-- languages the pixel letters can't write use the game's own font
function Line:RenderLabel(width, style, size, color, text, lines)
    local label = self.label
    if not label then
        label = WINDOW_MANAGER:CreateControl(nil, self.control, CT_LABEL)
        label:SetDrawLevel(6)
        label:SetMouseEnabled(false)
        label:SetAnchor(TOPLEFT, self.control, TOPLEFT, 0, 0)
        label:SetHorizontalAlignment(self.isRight and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        self.label = label
    end
    label:SetFont(string.format("$(GAMEPAD_MEDIUM_FONT)|%d|soft-shadow-thick", math.max(10, math.floor((style.cap + 3.5) * size + .5))))
    label:SetMaxLineCount(lines)
    label:SetDimensions(width, 0)
    label:SetColor(color[1], color[2], color[3], 1)
    label:SetText(text)
    label:SetHidden(false)
    self.width, self.height = label:GetTextWidth(), label:GetTextHeight()
end
