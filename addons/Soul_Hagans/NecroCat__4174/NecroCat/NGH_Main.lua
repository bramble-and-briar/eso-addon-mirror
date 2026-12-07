NecroCat = NecroCat or {}
local NC = NecroCat

local bgControl, castleTexture, vControl, hControl

local Settings = {
    Guilds = {
        [839248] = "NecroCat/imgs/fons/GuildHall.dds",       -- Castle of Necro-Cat
        [698160] = "NecroCat/imgs/fons/GardenOfSouls.dds",   -- Garden of Souls
        [766278] = "NecroCat/imgs/fons/gym.dds",             -- Master of this gym
    },
    Logo        = true,
    LabelFont   = "ZoFontWinH4",
    Position    = {TOPLEFT, ZO_GuildHome, TOPLEFT, 30, 500},
    Vertical    = true,
    ButtonSize  = 150,
    Space       = 10,
    Message     = true,
}

local ButtonData = {
    [1] = {
        titleStringId = SI_NC_NGH_MAIN,
        house         = {"@NecroCat_Crimson", 124},
        icon          = "NecroCat/imgs/fons/GuildHall.dds",
        layout        = "vertical",
        size          = 150
    },
    [2] = {
        titleStringId = SI_NC_NGH_CRAFTHALL,
        house         = {"@NecroCat_Crimson", 13},
        icon          = "NecroCat/imgs/fons/CastleofNecroCat.dds",
        layout        = "horizontal",
        size          = 50
    },
}

local function ScreenMessage(message, delay)
    if BUI and BUI.OnScreen then
        BUI.OnScreen.Notification(11, message, (not delay and SOUNDS.BOOK_ACQUIRED or nil), delay)
    else
        local messageParams = CENTER_SCREEN_ANNOUNCE:CreateMessageParams(CSA_CATEGORY_MAJOR_TEXT, SOUNDS.BOOK_ACQUIRED)
        messageParams:SetText("|t42:42:/esoui/art/icons/mapkey/mapkey_wayshrine.dds|t " .. message)
        CENTER_SCREEN_ANNOUNCE:AddMessageWithParams(messageParams)
    end
end

local function MakeButton(control, num, index, isVertical)
    local data = ButtonData[num]
    local w = data.size or Settings.ButtonSize
    local space = Settings.Space

    local name = "ZO_GuildHome_NecroCat_ButtonContainer" .. num
    local container = _G[name] or WINDOW_MANAGER:CreateControl(name, control, CT_CONTROL)
    container:SetDimensions(w + 20, w + 40)

    container:ClearAnchors()
    if isVertical then
        container:SetAnchor(TOPLEFT, control, TOPLEFT, 0, (w + space + 20) * index)
    else
        container:SetAnchor(TOPLEFT, control, TOPLEFT, (w + space) * index, 0)
    end

    -- Сама иконка
    local buttonName = name .. "_Icon"
    local button = _G[buttonName] or WINDOW_MANAGER:CreateControl(buttonName, container, CT_TEXTURE)
    button:SetDimensions(w, w)
    button:SetAnchor(TOP, container, TOP, 0, 0)
    button:SetTexture(data.icon)
    button:SetColor(0.6, 0.57, 0.46, 1)
    button:SetMouseEnabled(true)

    local buttonText = GetString(data.titleStringId)

    -- Текст под иконкой
    local labelName = name .. "_Label"
    local label = _G[labelName] or WINDOW_MANAGER:CreateControl(labelName, container, CT_LABEL)
    label:SetDimensions(w + 20, 20)
    label:SetAnchor(TOP, button, BOTTOM, 0, 2)
    label:SetFont("ZoFontGameSmall")
    label:SetText(buttonText)
    label:SetHorizontalAlignment(1)
    label:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE)

    -- Обработчики
    button:SetHandler("OnMouseEnter", function(self) self:SetColor(0.9, 0.9, 0.8, 1) end)
    button:SetHandler("OnMouseExit", function(self) self:SetColor(0.6, 0.57, 0.46, 1) end)
    button:SetHandler("OnMouseDown", function(self)
        if Settings.Message and data.house then
            SCENE_MANAGER:SetInUIMode()
            ScreenMessage(GetString(SI_NC_NGH_JUMPING) .. buttonText, 8000)
            if data.house[2] then
                if data.house[1] == GetDisplayName() then
                    RequestJumpToHouse(data.house[2])
                else
                    JumpToSpecificHouse(data.house[1], data.house[2])
                end
            else
                JumpToHouse(data.house[1])
            end
        end
    end)
end

local function UI_Init()
    bgControl = bgControl or WINDOW_MANAGER:CreateControl("ZO_GuildHome_NecroCat", ZO_GuildHome, CT_CONTROL)
    local pos = Settings.Position
    bgControl:SetDimensions(128, 64)
    bgControl:ClearAnchors()
    bgControl:SetAnchor(pos[1], ZO_GuildHome, pos[3], pos[4], pos[5])
    bgControl:SetHidden(false)

    if Settings.Logo then
        castleTexture = castleTexture or WINDOW_MANAGER:CreateControl("ZO_GuildHome_Castle", bgControl, CT_TEXTURE)
        castleTexture:SetDimensions(700, 700)
        castleTexture:ClearAnchors()
        castleTexture:SetAnchor(TOP, bgControl, TOP, 475, -420)
        castleTexture:SetTexture("/NecroCat/imgs/fons/GuildHall.dds")
        castleTexture:SetAlpha(0.5)
        castleTexture:SetHidden(false)
    end

    vControl = vControl or WINDOW_MANAGER:CreateControl("ZO_GuildHome_NecroCat_V", ZO_GuildHome, CT_CONTROL)
    vControl:SetDimensions(200, 200)
    vControl:ClearAnchors()
    vControl:SetAnchor(TOPLEFT, ZO_GuildHome, TOPLEFT, 30, 535)
    vControl:SetHidden(false)

    hControl = hControl or WINDOW_MANAGER:CreateControl("ZO_GuildHome_NecroCat_H", ZO_GuildHome, CT_CONTROL)
    hControl:SetDimensions(500, 200)
    hControl:ClearAnchors()
    hControl:SetAnchor(TOPLEFT, bgControl, TOPLEFT, 300, -490)
    hControl:SetHidden(false)

    local vIndex = 0
    local hIndex = 0

    for num, data in pairs(ButtonData) do
        if data.layout == "vertical" then
            MakeButton(vControl, num, vIndex, true)
            vIndex = vIndex + 1
        else
            MakeButton(hControl, num, hIndex, false)
            hIndex = hIndex + 1
        end
    end
end

function NC.UpdateGuildHomeVisibility()
    if not bgControl then return end

    local mode = (NC.savedVars and NC.savedVars.guildHomeVisibility) or 1

    local currentGuildId = GUILD_SHARED_INFO.guildId
                        or GUILD_HOME.guildId
                        or GetGuildId(1)

    local guildTexture = currentGuildId and Settings.Guilds[currentGuildId]
    local isOurGuild = (guildTexture ~= nil)
    local isMainGuild = (currentGuildId == 839248)

    local hideBackground = true
    if mode ~= 3 and isOurGuild then
        hideBackground = false
        if castleTexture and guildTexture then
            castleTexture:SetTexture(guildTexture)
        end
    end

    local hideButtons = true
    if mode == 1 then
        hideButtons = false
    elseif mode == 2 then
        hideButtons = not isMainGuild
    else
        hideButtons = true
    end

    bgControl:SetHidden(hideBackground)
    if vControl then vControl:SetHidden(hideButtons) end
    if hControl then hControl:SetHidden(hideButtons) end
end

function NC.InitGuildHome()
    ZO_PreHookHandler(ZO_GuildHome, "OnEffectivelyShown", function()
        NC.UpdateGuildHomeVisibility()
    end)

    CALLBACK_MANAGER:RegisterCallback("OnGuildSelected", function()
        NC.UpdateGuildHomeVisibility()
    end)

    UI_Init()
end