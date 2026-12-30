-- Language of the interface. The texts in the code are the keys, lang/*.lua hold the translations.
-- Only what is shown changes: saved settings and their names are the same in every language.
local RT = RaidTools
RT.Texts = { ru = {}, en = {} }
RT.LANGUAGES = { "auto", "ru", "en" }

-- auto: Russian for the Russian client, English for all others
function RT.SetLanguage(choice)
    if choice ~= "ru" and choice ~= "en" then
        choice = GetCVar("language.2") == "ru" and "ru" or "en"
    end
    RT.lang = choice
end
RT.SetLanguage("auto")

function RT.L(text)
    if type(text) ~= "string" or text == "" then return text end
    local texts = RT.Texts[RT.lang]
    if texts[text] then return texts[text] end
    -- "|cFFD0601. Title|r": the colour and the number stay
    local open, body = text:match("^(|c%x%x%x%x%x%x)(.-)|r$")
    if body then
        local number, title = body:match("^(%d+%. )(.+)$")
        title = title or body
        if texts[title] then return open .. (number or "") .. texts[title] .. "|r" end
    end
    -- "Name: detail", where the detail is one of the known endings
    local head, tail = text:match("^(.-)(: [^:]+)$")
    if tail and texts[tail] then return (texts[head] or head) .. texts[tail] end
    return text
end

local L = RT.L

local function translated(list)
    local result = {}
    for i, text in ipairs(list) do result[i] = L(text) end
    return result
end

-- the finished menu; it is arranged by the original names before this
function RT.TranslateMenu(controls)
    for _, control in ipairs(controls) do
        for _, field in ipairs({ "name", "tooltip", "text", "warning" }) do
            local value = control[field]
            if type(value) == "function" then
                control[field] = function(...) return L(value(...)) end
            else
                control[field] = L(value)
            end
        end
        -- lists with a reference are refilled later and translate themselves
        if control.choices and not control.reference then
            control.choicesValues = control.choicesValues or control.choices -- the saved value is the original text
            control.choices = translated(control.choices)
            if control.choicesTooltips then control.choicesTooltips = translated(control.choicesTooltips) end
        end
        if control.controls then RT.TranslateMenu(control.controls) end
    end
end
