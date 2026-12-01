-- =========================================================
-- ESOTR - TURKISH LABEL CASE FIX
-- VERSION: 2.1.8
-- BASE: 2.0.9
--
-- CENTRAL LABEL METATABLE HOOK
-- SETTEXT + SETMODIFYTEXTTYPE
-- ORIGINAL TEXT CAPTURE
-- NATIVE UPPERCASE CONTROL
-- AUTOMATIC INITIAL LABEL SCAN
--
-- YAKALAMA İLE YAPILAN DÜZELTMELER:
-- 1. KARAKTER > AÇIKLAMA PENCERESİ
-- 2. MAP PENCERESİ
--
-- ===================- ERİŞİM KISITLI ALANLAR -=========================
-- ACCESS TO MARKET SYSTEMS IS PROHIBITED
-- ACCESS TO LOADING SCREEN REGION NAME IS PROHIBITED
-- ACCESS TO LOADING SCREEN DIFFICULTY LABEL IS PROHIBITED
-- ACCESS TO CHARACTER SELECTION SCREEN IS PROHIBITED
-- ======================================================================

EsoTR = EsoTR or {}
EsoTR.TurkishCaseFix = EsoTR.TurkishCaseFix or {}

local M = EsoTR.TurkishCaseFix

M.version = "2.1.8"

-- ---------------------------------------------------------
-- SAYAÇLAR
-- ---------------------------------------------------------

M.intercepted = M.intercepted or 0
M.converted = M.converted or 0

M.modifyTextTypeIntercepted =
    M.modifyTextTypeIntercepted or 0

M.modifyTextTypeConverted =
    M.modifyTextTypeConverted or 0

M.restored = M.restored or 0
M.sourceCaptured = M.sourceCaptured or 0
M.sourceMissing = M.sourceMissing or 0
M.nativeDisabled = M.nativeDisabled or 0

M.scanned = M.scanned or 0
M.scanConverted = M.scanConverted or 0
M.scanRuns = M.scanRuns or 0
M.scanErrors = M.scanErrors or 0

M.hooked = M.hooked or false
M.modifyTextTypeHooked =
    M.modifyTextTypeHooked or false

-- ---------------------------------------------------------
-- ZAYIF TABLOLAR
-- ---------------------------------------------------------

M.originalTexts = setmetatable({}, { __mode = "k" })
M.uppercaseLabels = setmetatable({}, { __mode = "k" })
M.internalUpdates = setmetatable({}, { __mode = "k" })
M.scanVisited = setmetatable({}, { __mode = "k" })

-- ---------------------------------------------------------
-- KARAKTER DÜZELTME DURUMLARI
-- ---------------------------------------------------------

M.ridingSpeedFixed = M.ridingSpeedFixed or false
M.outfitTitleFixed = M.outfitTitleFixed or false
M.raceFixed = M.raceFixed or false
M.classFixed = M.classFixed or false
M.championPointsFixed = M.championPointsFixed or false
M.ridingCapacityFixed = M.ridingCapacityFixed or false
M.allianceFixed = M.allianceFixed or false
M.rankFixed = M.rankFixed or false
M.bountyFixed = M.bountyFixed or false
M.ridingStaminaFixed = M.ridingStaminaFixed or false
M.experienceFixed = M.experienceFixed or false

-- ---------------------------------------------------------
-- MAP DURUMU
-- ---------------------------------------------------------

M.worldMapHooked = M.worldMapHooked or false
M.worldMapFixed = M.worldMapFixed or false
M.worldMapFixAttempts = M.worldMapFixAttempts or 0
M.worldMapFixErrors = M.worldMapFixErrors or 0

-- =========================================================
-- TÜRKÇE TAM BÜYÜK HARF DÖNÜŞÜMÜ
-- =========================================================

local function TurkishUpper(text)
    if type(text) ~= "string" then
        return text
    end

    -- Türkçe karakter dönüşümleri
    text = text:gsub("i", "İ")
    text = text:gsub("ı", "I")
    text = text:gsub("ç", "Ç")
    text = text:gsub("ğ", "Ğ")
    text = text:gsub("ö", "Ö")
    text = text:gsub("ş", "Ş")
    text = text:gsub("ü", "Ü")

    -- Diğer Latin küçük harfleri büyüt
    text = text:gsub("[a-z]", function(char)
        return string.char(string.byte(char) - 32)
    end)

    return text
end

M.TurkishUpper = TurkishUpper

-- =========================================================
-- YARDIMCI FONKSİYONLAR
-- =========================================================

local function Pack(...)
    return {
        n = select("#", ...),
        ...
    }
end

local function IsUppercaseType(textType)
    if MODIFY_TEXT_TYPE_UPPERCASE ~= nil
        and textType == MODIFY_TEXT_TYPE_UPPERCASE then
        return true
    end

    if TEXT_MODIFY_TYPE_UPPERCASE ~= nil
        and textType == TEXT_MODIFY_TYPE_UPPERCASE then
        return true
    end

    return false
end

local function IsUppercaseLabel(self)
    if not self or type(self.GetModifyTextType) ~= "function" then
        return false
    end

    local success, textType = pcall(
        self.GetModifyTextType,
        self
    )

    return success and IsUppercaseType(textType)
end

-- =========================================================
-- MERKEZİ LABEL METATABLE HOOK SİSTEMİ
-- =========================================================

local function FindMethodOwner(meta, methodName)
    if type(meta) ~= "table" then
        return nil
    end

    if type(meta[methodName]) == "function" then
        return meta
    end

    local index = meta.__index

    if type(index) == "table"
        and type(index[methodName]) == "function" then
        return index
    end

    return nil
end

-- ---------------------------------------------------------
-- ORİJİNAL SETTEXT İLE METİN GÜNCELLEME
-- ---------------------------------------------------------

local function UpdateLabelText(label, text)
    if not label or type(text) ~= "string" then
        return false
    end

    local originalSetText = M.originalSetText

    if type(originalSetText) ~= "function" then
        return false
    end

    M.internalUpdates[label] = true

    local success = pcall(
        originalSetText,
        label,
        text
    )

    M.internalUpdates[label] = nil

    return success
end

-- ---------------------------------------------------------
-- ESO'NUN YEREL UPPERCASE MODUNU KAPAT
-- ---------------------------------------------------------

local function DisableNativeUppercase(label)
    if not label then
        return false
    end

    if MODIFY_TEXT_TYPE_NONE == nil then
        return false
    end

    local originalSetModifyTextType =
        M.originalSetModifyTextType

    if type(originalSetModifyTextType) ~= "function" then
        return false
    end

    local success = pcall(
        originalSetModifyTextType,
        label,
        MODIFY_TEXT_TYPE_NONE
    )

    if success then
        M.nativeDisabled = M.nativeDisabled + 1
    end

    return success
end

-- ---------------------------------------------------------
-- ORİJİNAL METİNİ UYGULA
-- ---------------------------------------------------------

local function ApplyOriginalText(label)
    if not label then
        return false
    end

    local originalText = M.originalTexts[label]

    if type(originalText) ~= "string" then
        M.sourceMissing = M.sourceMissing + 1
        return false
    end

    local correctedText = TurkishUpper(originalText)

    local success = UpdateLabelText(
        label,
        correctedText
    )

    if success and correctedText ~= originalText then
        M.converted = M.converted + 1
    end

    return success
end

-- =========================================================
-- 1. KARAKTER > AÇIKLAMA PENCERESİ
-- =========================================================

local function FixCharacterHeader(label, stringId, flag)
    if M[flag] then
        return true
    end

    if not label then
        return false
    end

    if type(label.SetText) ~= "function"
        or type(label.SetModifyTextType) ~= "function" then
        return false
    end

    if not stringId or type(GetString) ~= "function" then
        return false
    end

    local success, originalText = pcall(
        GetString,
        stringId
    )

    if not success or type(originalText) ~= "string"
        or originalText == "" then
        return false
    end

    local correctedText = TurkishUpper(originalText)

    if MODIFY_TEXT_TYPE_NONE == nil then
        return false
    end

    local modeSuccess = pcall(
        label.SetModifyTextType,
        label,
        MODIFY_TEXT_TYPE_NONE
    )

    if not modeSuccess then
        return false
    end

    local textSuccess = pcall(
        label.SetText,
        label,
        correctedText
    )

    if not textSuccess then
        return false
    end

    M[flag] = true
    return true
end

local function FixCharacterDescriptionHeaders()
    FixCharacterHeader(
        ZO_GamepadStatsTopLevelMaskContainerHeaderContainerHeaderOutfitSelectorTitle,
        SI_OUTFIT_SELECTOR_TITLE,
        "outfitTitleFixed"
    )

    FixCharacterHeader(
        ZO_GamepadStatsTopLevelRightPaneInfoPanelCharacterStatsPanelLeftColumnRaceHeader,
        SI_STAT_GAMEPAD_RACE_LABEL,
        "raceFixed"
    )

    FixCharacterHeader(
        ZO_GamepadStatsTopLevelRightPaneInfoPanelCharacterStatsPanelLeftColumnClassHeader,
        SI_STAT_GAMEPAD_CLASS_LABEL,
        "classFixed"
    )

    FixCharacterHeader(
        ZO_GamepadStatsTopLevelRightPaneInfoPanelCharacterStatsPanelLeftColumnChampionPointsHeader,
        SI_STAT_GAMEPAD_CHAMPION_POINTS_LABEL,
        "championPointsFixed"
    )

    FixCharacterHeader(
        ZO_GamepadStatsTopLevelRightPaneInfoPanelCharacterStatsPanelLeftColumnRidingSpeedHeader,
        SI_STAT_GAMEPAD_RIDING_HEADER_SPEED,
        "ridingSpeedFixed"
    )

    FixCharacterHeader(
        ZO_GamepadStatsTopLevelRightPaneInfoPanelCharacterStatsPanelLeftColumnRidingCapacityHeader,
        SI_STAT_GAMEPAD_RIDING_HEADER_CAPACITY,
        "ridingCapacityFixed"
    )

    FixCharacterHeader(
        ZO_GamepadStatsTopLevelRightPaneInfoPanelCharacterStatsPanelRightColumnAllianceHeader,
        SI_STAT_GAMEPAD_ALLIANCE_LABEL,
        "allianceFixed"
    )

    FixCharacterHeader(
        ZO_GamepadStatsTopLevelRightPaneInfoPanelCharacterStatsPanelRightColumnRankHeader,
        SI_STAT_GAMEPAD_RANK_LABEL,
        "rankFixed"
    )

    FixCharacterHeader(
        ZO_GamepadStatsTopLevelRightPaneInfoPanelCharacterStatsPanelRightColumnBountyHeader,
        SI_STAT_GAMEPAD_BOUNTY_LABEL,
        "bountyFixed"
    )

    FixCharacterHeader(
        ZO_GamepadStatsTopLevelRightPaneInfoPanelCharacterStatsPanelRightColumnRidingStaminaHeader,
        SI_STAT_GAMEPAD_RIDING_HEADER_STAMINA,
        "ridingStaminaFixed"
    )

    FixCharacterHeader(
        ZO_GamepadStatsTopLevelRightPaneInfoPanelCharacterStatsPanelExperienceProgressLabel,
        SI_STAT_GAMEPAD_EXPERIENCE_LABEL,
        "experienceFixed"
    )
end

-- =========================================================
-- 2. MAP PENCERESİ
-- Yalnızca:
-- ZO_WorldMapButtonsLevels_GamepadLabel
-- ZO_WorldMapHeader_GamepadZoomKeybindLabel
-- =========================================================

local function FixWorldMapLevels()
    M.worldMapFixAttempts = M.worldMapFixAttempts + 1
    M.worldMapFixed = false

    local label = ZO_WorldMapButtonsLevels_GamepadLabel

    if not label then
        return false
    end

    if type(label.SetText) ~= "function"
        or type(label.SetModifyTextType) ~= "function" then
        M.worldMapFixErrors = M.worldMapFixErrors + 1
        return false
    end

    if not SI_GAMEPAD_WORLD_MAP_SWITCH_LEVEL_KEYBIND
        or type(GetString) ~= "function"
        or MODIFY_TEXT_TYPE_NONE == nil then
        M.worldMapFixErrors = M.worldMapFixErrors + 1
        return false
    end

    local success, originalText = pcall(
        GetString,
        SI_GAMEPAD_WORLD_MAP_SWITCH_LEVEL_KEYBIND
    )

    if not success or type(originalText) ~= "string"
        or originalText == "" then
        M.worldMapFixErrors = M.worldMapFixErrors + 1
        return false
    end

    local modeSuccess = pcall(
        label.SetModifyTextType,
        label,
        MODIFY_TEXT_TYPE_NONE
    )

    if not modeSuccess then
        M.worldMapFixErrors = M.worldMapFixErrors + 1
        return false
    end

    local correctedText = TurkishUpper(originalText)

    local textSuccess = pcall(
        label.SetText,
        label,
        correctedText
    )

    if not textSuccess then
        M.worldMapFixErrors = M.worldMapFixErrors + 1
        return false
    end

    -- YAKLAŞTIR: SI_WORLD_MAP_ZOOM
    local zoomLabel = ZO_WorldMapHeader_GamepadZoomKeybindLabel

    if zoomLabel
        and type(zoomLabel.SetText) == "function"
        and type(zoomLabel.SetModifyTextType) == "function"
        and SI_WORLD_MAP_ZOOM
        and type(GetString) == "function" then

        local zoomSuccess, zoomOriginalText = pcall(
            GetString,
            SI_WORLD_MAP_ZOOM
        )

        if zoomSuccess
            and type(zoomOriginalText) == "string"
            and zoomOriginalText ~= "" then

            local zoomModeSuccess = pcall(
                zoomLabel.SetModifyTextType,
                zoomLabel,
                MODIFY_TEXT_TYPE_NONE
            )

            if zoomModeSuccess then
                local zoomCorrectedText = TurkishUpper(zoomOriginalText)

                local zoomTextSuccess = pcall(
                    zoomLabel.SetText,
                    zoomLabel,
                    zoomCorrectedText
                )

                if not zoomTextSuccess then
                    M.worldMapFixErrors = M.worldMapFixErrors + 1
                end
            else
                M.worldMapFixErrors = M.worldMapFixErrors + 1
            end
        else
            M.worldMapFixErrors = M.worldMapFixErrors + 1
        end
    end

    M.worldMapFixed = true
    return true
end

local function InstallWorldMapHook()
    if M.worldMapHooked then
        return true
    end

    if type(ZO_WorldMapManager) ~= "table"
        or type(ZO_WorldMapManager.InitializeKeybinds) ~= "function" then
        return false
    end

    if M.originalWorldMapInitializeKeybinds then
        return false
    end

    local original = ZO_WorldMapManager.InitializeKeybinds

    M.originalWorldMapInitializeKeybinds = original

    ZO_WorldMapManager.InitializeKeybinds = function(self, ...)
        local results = Pack(original(self, ...))

        pcall(FixWorldMapLevels)

        return unpack(results, 1, results.n)
    end

    M.worldMapHooked = true

    if WORLD_MAP_MANAGER then
        pcall(FixWorldMapLevels)
    end

    return true
end

-- =========================================================
-- CENTRAL SETTEXT + SETMODIFYTEXTTYPE HOOK
-- =========================================================

local function InstallLabelHook()
    if not ZO_LABEL_TEMPLATE_DUMMY_LABEL then
        return false
    end

    local success, meta = pcall(
        getmetatable,
        ZO_LABEL_TEMPLATE_DUMMY_LABEL
    )

    if not success or type(meta) ~= "table" then
        return false
    end

    -- -----------------------------------------------------
    -- SETTEXT HOOK
    -- -----------------------------------------------------

    if not M.hooked then
        local owner = FindMethodOwner(meta, "SetText")

        if owner then
            local originalSetText = owner.SetText

            if type(originalSetText) == "function"
                and not M.originalSetText then

                M.originalSetText = originalSetText
                M.setTextOwner = owner

                owner.SetText = function(self, text, ...)
                    M.intercepted = M.intercepted + 1

                    -- Dahili güncellemelerde kaynak metni değiştirme.
                    if M.internalUpdates[self] then
                        return originalSetText(self, text, ...)
                    end

                    -- Yeni orijinal metni yakala.
                    if type(text) == "string" then
                        M.originalTexts[self] = text
                        M.sourceCaptured =
                            M.sourceCaptured + 1
                    else
                        M.originalTexts[self] = nil
                    end

                    -- Etiketin uppercase durumunu yalnızca bir kez kontrol et.
                    local isUppercase = IsUppercaseLabel(self)

                    -- Etiket önceden yönetiliyorsa veya
                    -- ESO uppercase modundaysa yönetimi devral.
                    if M.uppercaseLabels[self]
                        or isUppercase then

                        M.uppercaseLabels[self] = true

                        if isUppercase then
                            DisableNativeUppercase(self)
                        end

                        if type(text) == "string" then
                            local correctedText =
                                TurkishUpper(text)

                            if correctedText ~= text then
                                text = correctedText
                                M.converted = M.converted + 1
                            end
                        end
                    end

                    return originalSetText(self, text, ...)
                end

                M.hooked = true
            end
        end
    end

    -- -----------------------------------------------------
    -- SETMODIFYTEXTTYPE HOOK
    -- -----------------------------------------------------

    if not M.modifyTextTypeHooked then
        local owner = FindMethodOwner(
            meta,
            "SetModifyTextType"
        )

        if owner then
            local originalSetModifyTextType =
                owner.SetModifyTextType

            if type(originalSetModifyTextType) == "function"
                and not M.originalSetModifyTextType then

                M.originalSetModifyTextType =
                    originalSetModifyTextType

                M.modifyTextTypeOwner = owner

                owner.SetModifyTextType = function(self, textType, ...)
                    M.modifyTextTypeIntercepted =
                        M.modifyTextTypeIntercepted + 1

                    local results

                    -- ESO UPPERCASE talep etti.
                    if IsUppercaseType(textType) then
                        M.uppercaseLabels[self] = true

                        -- Yerel uppercase yerine NONE kullan.
                        if MODIFY_TEXT_TYPE_NONE ~= nil then
                            results = Pack(
                                originalSetModifyTextType(
                                    self,
                                    MODIFY_TEXT_TYPE_NONE,
                                    ...
                                )
                            )

                            ApplyOriginalText(self)

                            M.modifyTextTypeConverted =
                                M.modifyTextTypeConverted + 1
                        else
                            -- NONE mevcut değilse güvenli geri dönüş:
                            -- Orijinal metodu değiştirmeden çağır.
                            results = Pack(
                                originalSetModifyTextType(
                                    self,
                                    textType,
                                    ...
                                )
                            )
                        end

                    else
                        -- Uppercase dışındaki modlar normal çalışır.
                        M.uppercaseLabels[self] = nil

                        results = Pack(
                            originalSetModifyTextType(
                                self,
                                textType,
                                ...
                            )
                        )

                        -- Önceden yakalanan orijinal metni geri yükle.
                        local originalText =
                            M.originalTexts[self]

                        if type(originalText) == "string" then
                            if UpdateLabelText(self, originalText) then
                                M.restored = M.restored + 1
                            end
                        end
                    end

                    return unpack(results, 1, results.n)
                end

                M.modifyTextTypeHooked = true
            end
        end
    end

    return M.hooked and M.modifyTextTypeHooked
end

-- =========================================================
-- MEVCUT LABEL TARAMA SİSTEMİ
-- =========================================================

local function ScanSafeCall(control, methodName, ...)
    if not control then
        return false, nil
    end

    local methodSuccess, method = pcall(
        function()
            return control[methodName]
        end
    )

    if not methodSuccess or type(method) ~= "function" then
        return false, nil
    end

    return pcall(method, control, ...)
end

local function ScanControl(control, depth)
    if not control or depth > 60 then
        return
    end

    if M.scanVisited[control] then
        return
    end

    M.scanVisited[control] = true

    -- -----------------------------------------------------
    -- LABEL KONTROLÜ
    -- -----------------------------------------------------

    if CT_LABEL ~= nil then
        local success, controlType = ScanSafeCall(
            control,
            "GetType"
        )

        if success and controlType == CT_LABEL then
            M.scanned = M.scanned + 1

            if IsUppercaseLabel(control) then
                M.uppercaseLabels[control] = true

                local textSuccess, currentText =
                    ScanSafeCall(control, "GetText")

                if not textSuccess then
                    M.scanErrors = M.scanErrors + 1

                elseif type(currentText) == "string" then
                    -- Önceden yakalanmış kaynak metin varsa
                    -- onu kullan; yoksa mevcut metni temel al.
                    local sourceText =
                        M.originalTexts[control]

                    if type(sourceText) ~= "string" then
                        sourceText = currentText
                        M.originalTexts[control] = sourceText
                        M.sourceMissing = M.sourceMissing + 1
                    end

                    local correctedText =
                        TurkishUpper(sourceText)

                    local modeDisabled =
                        DisableNativeUppercase(control)

                    if modeDisabled then
                        local setSuccess = UpdateLabelText(
                            control,
                            correctedText
                        )

                        if setSuccess then
                            if correctedText ~= currentText then
                                M.scanConverted =
                                    M.scanConverted + 1
                            end
                        else
                            M.scanErrors = M.scanErrors + 1
                        end
                    else
                        -- Native mod kapatılamadıysa mevcut
                        -- metne Türkçe karakter düzeltmesi uygula.
                        local fallbackText =
                            TurkishUpper(currentText)

                        if fallbackText ~= currentText then
                            local setSuccess = UpdateLabelText(
                                control,
                                fallbackText
                            )

                            if setSuccess then
                                M.scanConverted =
                                    M.scanConverted + 1
                            else
                                M.scanErrors =
                                    M.scanErrors + 1
                            end
                        end
                    end
                end
            end
        end
    end

    -- -----------------------------------------------------
    -- ALT KONTROLLERİ TARA
    -- -----------------------------------------------------

    local countSuccess, childCount = ScanSafeCall(
        control,
        "GetNumChildren"
    )

    if not countSuccess or type(childCount) ~= "number" then
        return
    end

    for index = 1, childCount do
        local childSuccess, child = ScanSafeCall(
            control,
            "GetChild",
            index
        )

        if childSuccess and child then
            ScanControl(child, depth + 1)
        elseif not childSuccess then
            M.scanErrors = M.scanErrors + 1
        end
    end
end

local function ScanExistingLabels()
    if not GuiRoot or not M.hooked then
        return false
    end

    M.scanVisited = setmetatable({}, { __mode = "k" })

    M.scanned = 0
    M.scanConverted = 0
    M.scanErrors = 0
    M.scanRuns = M.scanRuns + 1

    ScanControl(GuiRoot, 0)

    return true
end

-- =========================================================
-- BAŞLATMA VE GÜVENLİ TEKRAR DENEME
-- =========================================================

local function Initialize()
    InstallLabelHook()

    -- 1. KARAKTER
    FixCharacterDescriptionHeaders()

    -- 2. MAP
    InstallWorldMapHook()
    pcall(FixWorldMapLevels)

    if M.hooked then
        ScanExistingLabels()
    end

    if EVENT_MANAGER and EVENT_PLAYER_ACTIVATED then
        EVENT_MANAGER:RegisterForEvent(
            "ESOTR_TurkishCaseFix_Retry",
            EVENT_PLAYER_ACTIVATED,
            function()
                InstallLabelHook()

                -- 1. KARAKTER
                FixCharacterDescriptionHeaders()

                -- 2. MAP
                InstallWorldMapHook()
                pcall(FixWorldMapLevels)

                if M.hooked then
                    ScanExistingLabels()

                    -- İki merkezi hook da kurulduysa
                    -- tekrar deneme kaydını kaldır.
                    if M.modifyTextTypeHooked then
                        EVENT_MANAGER:UnregisterForEvent(
                            "ESOTR_TurkishCaseFix_Retry",
                            EVENT_PLAYER_ACTIVATED
                        )
                    end
                end
            end
        )
    end
end

-- =========================================================
-- ADDON BAŞLAT
-- =========================================================

Initialize()