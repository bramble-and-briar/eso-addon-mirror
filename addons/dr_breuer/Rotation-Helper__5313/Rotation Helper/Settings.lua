RotationHelper = RotationHelper or {}
local RH = RotationHelper

RH.defaults = {
    -- 0.11.68: a character that has never used the addon starts switched off
    -- (the switch beside the panel's title). Characters with saved settings
    -- keep what they stored.
    enabled = false,
    showPrebuff = true,
    useUltimate = false,
    -- 0.11.107: ordinary ultimates only in a boss fight or on a parse dummy.
    ultimateBossOnly = true,
    allowBarSwap = true,
    showIdle = true,
    -- Hide the HUD while out of combat (no prebuff suggestions then).
    hideOutOfCombat = false,
    -- 0.11.82: ultra spam mode (only the centre card's skill gets through
    -- in combat); the ultimate stays free unless switched off.
    ultraSpam = false,
    ultraAllowUltimate = true,
    -- 0.11.83: in ultra mode the Bash key works only in Pummeling Goliath
    -- (characters with Goliath slotted).
    ultraBashGoliathOnly = true,
    -- The HUD's look (/rh panel, settings): text and key sizes; colours are
    -- {r, g, b} from the game's colour picker, or "default".
    hudTextSize = 13,
    hudKeySize = 30,
    hudTextColor = "default",
    hudKeyColor = "default",
    hudSwapColor = "default",
    refreshWindow = 0.25,
    dotRefreshBefore = 0.5, -- 0.11.74 (was 2); Carve keeps its own 2 s
    -- A higher-priority refresh due within this many seconds after the next
    -- GCD is suggested right away instead of replacing the shown skill late.
    lookahead = 1,
    mode = "manual",
    manualSkills = {},
    manualOrder = {},
    rotationContext = "boss",
    rotationContexts = {},
    x = 0,
    y = -115,
    scale = 1,
    locked = true,
    overrides = {},
}

local function refresh()
    if RH.ResetRecommendation then RH.ResetRecommendation() end
    RH.State.Refresh()
    RH.UI.Position()
    RH.Update()
end

function RH.CreateSettings()
    local lam = LibAddonMenu2
    if not lam then return end
    lam:RegisterAddonPanel("RotationHelperOptions", {
        type = "panel", name = "Rotation Helper", displayName = "Rotation Helper",
        author = "|c0054ebD|r|c006ad6r|r|c007fc2_|r|c0094aeB|r|c00aa99r|r|c00bf85e|r|c00d471u|r|c00ea5ce|r|c00ff48r|r", version = RH.version,
        registerForRefresh = true, registerForDefaults = true,
    })
    -- Texts are read when a control is drawn, in the language chosen then.
    local function X(text)
        if not text then return nil end
        return function() return RH.T and RH.T(text) or text end
    end
    local function checkbox(name, key, tooltip)
        return {
            type = "checkbox", name = X(name), tooltip = X(tooltip),
            getFunc = function() return RH.saved[key] end,
            setFunc = function(value) RH.saved[key] = value; refresh() end,
            default = RH.defaults[key],
        }
    end
    lam:RegisterOptionControls("RotationHelperOptions", {
        {type = "description", text = X("Bir sonraki GCD için öneri verir. Skilleri ve tuşlarını karakterinden okur. Tanınmayan skilleri /rh scan ile görebilirsin.")},
        {type = "dropdown", name = "Language / Dil", choices = {"English", "Türkçe"}, choicesValues = {"en", "tr"},
            getFunc = function() return RH.Locale.Get() end,
            setFunc = function(value) RH.SetLanguage(value) end, default = "en"},
        {type = "checkbox", name = X("Otomatik execute (can düşüş hızına göre)"),
            tooltip = X("Boss ya da kuklanın canının düşüş hızından kalan süre hesaplanır. Ölmeden önce hasarını çıkaramayacak skill (status effect ve buff payıyla) yerine o anki canda en çok vuran skill önerilir. Can azaldıkça hasarı artan skiller hesaba katılır."),
            getFunc = function() return RH.saved.autoExecute ~= false end,
            setFunc = function(value) RH.saved.autoExecute = value; refresh() end, default = true},
        checkbox("Savaş öncesi prebuff öner", "showPrebuff"),
        checkbox("Bar değiştirme öner", "allowBarSwap"),
        checkbox("Ultimate öner", "useUltimate", "Shattered Paths Signet ile ultimate biriktirmek avantajlıdır. Başlangıçta kapalıdır; grup ultimate zamanlamasını ayrıca değerlendir."),
        {type = "checkbox", name = X("Ultiyi yalnız boss ve kuklada öner"),
            tooltip = X("Normal ultimate yalnızca hedef aldığın düşman boss ise (boss can çubuklarından biri ya da boss zorluğu) veya parse kuklasıysa önerilir. Boss çubuğu varken add'e bakıyorsan ve trial'daki yüksek canlı add'lerde önerilmez. Power Overload ve kurtadam etkilenmez."),
            getFunc = function() return RH.saved.ultimateBossOnly ~= false end,
            setFunc = function(value) RH.saved.ultimateBossOnly = value; refresh() end, default = true},
        checkbox("Boştayken hazır bilgisini göster", "showIdle"),
        checkbox("Savaş dışında gizle", "hideOutOfCombat", "Gösterge yalnızca savaştayken görünür; savaş öncesi prebuff önerileri de gizlenir."),
        checkbox("Göstergeyi sabitle", "locked", "Kapalıyken göstergeyi fareyle sürükleyebilirsin."),
        {type = "slider", name = X("Boyut"), min = 70, max = 150, step = 5,
            getFunc = function() return RH.saved.scale * 100 end,
            setFunc = function(value) RH.saved.scale = value / 100; RH.UI.Position() end,
            default = 100},
        {type = "button", name = X("Rotasyon düzenleyicisini aç"), func = function() RH.Panel.Toggle() end, width = "full"},
        {type = "slider", name = X("DoT erken yenileme (saniye)"), min = 0, max = 10, step = 0.5,
            tooltip = X("Panelde DoT türüne yeni geçen skillin başlangıç \"bitmesine kaç sn kala\" değeri. Her skillin kendi değeri panelden değiştirilir."),
            getFunc = function() return RH.saved.dotRefreshBefore end,
            setFunc = function(value) RH.saved.dotRefreshBefore = value; refresh() end,
            default = 0.5},
        {type = "slider", name = X("Önden bakış (saniye)"), min = 0, max = 3, step = 0.25,
            tooltip = X("Daha öncelikli bir skillin sırası bu süre içinde geliyorsa öneri son anda değişmez; o skill hemen gösterilir. DoT ve buff'lar bu kadar erken önerilebilir."),
            getFunc = function() return RH.saved.lookahead end,
            setFunc = function(value) RH.saved.lookahead = value; refresh() end,
            default = 1},
        {type = "slider", name = X("Buff yenileme payı (milisaniye)"), min = 0, max = 500, step = 50,
            tooltip = X("DoT dışındaki buff ve çağrılar için GCD sonunda kalan yenileme payı."),
            getFunc = function() return RH.saved.refreshWindow * 1000 end,
            setFunc = function(value) RH.saved.refreshWindow = value / 1000 end,
            default = 250},
        {type = "button", name = X("Skilleri ve setleri sohbete yaz"), func = function() RH.Scan() end, width = "full"},
        {type = "button", name = X("Gösterge konumunu sıfırla"), func = function()
            RH.saved.scale = 1
            RH.ResetPositions()
        end, width = "full"},
    })
end
