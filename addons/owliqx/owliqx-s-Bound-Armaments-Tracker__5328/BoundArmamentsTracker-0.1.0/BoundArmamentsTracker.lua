BoundArmamentsTracker = {}

BoundArmamentsTracker.name = "BoundArmamentsTracker"
BoundArmamentsTracker.version = "0.1.0"

function BoundArmamentsTracker:Initialize()
    -- Kristall-Controls
    self.shards = {
        BAT_MainWindowShard1,
        BAT_MainWindowShard2,
        BAT_MainWindowShard3,
        BAT_MainWindowShard4
    }

    -- Kristall-Animationen
    self.shardAnimations = {}

    for i = 1, 4 do
        self.shardAnimations[i] =
            ANIMATION_MANAGER:CreateTimelineFromVirtual(
                "BAT_ShardActivate",
                self.shards[i]
            )
    end

    -- Kristall-Rotationen
    self.shardRotations = {
        math.rad(-90),
        math.rad(0),
        math.rad(-180),
        math.rad(90)
    }

    for i = 1, 4 do
        self.shards[i]:SetTextureRotation(
            self.shardRotations[i],
            0.5,
            0.5
        )
    end

    -- Glow-Controls
    self.glows = {
        BAT_MainWindowGlow1,
        BAT_MainWindowGlow2,
        BAT_MainWindowGlow3,
        BAT_MainWindowGlow4
    }

    -- Glow-Animationen
    self.glowAnimations = {}

    for i = 1, 4 do
        self.glows[i]:SetColor(0.7, 0.2, 1, 1)
        self.glows[i]:SetHidden(true)

        self.glowAnimations[i] =
            ANIMATION_MANAGER:CreateTimelineFromVirtual(
                "BAT_GlowAnimation",
                self.glows[i]
            )
    end

    -- Einstellungen initialisieren
    self.Settings:Initialize()

    -- Größe und initialen Zustand setzen
    self:UpdateShardSize()
    self:UpdateShards(0)

    -- StackTracker starten
    if self.StackTracker then
        self.StackTracker:Initialize()
    end
end

function BoundArmamentsTracker:UpdateShards(stacks)
    -- Maximal vier Kristalle anzeigen
    stacks = math.min(math.max(stacks or 0, 0), 4)

    self.activeShards = self.activeShards or {}

    local showInactive = self.Settings.savedVars.showInactive

    for i = 1, 4 do
        -- Controls der aktuellen Position holen
        local shard = self.shards[i]
        local glow = self.glows[i]

        local isActive = i <= stacks
        local wasActive = self.activeShards[i]

        if isActive then
            shard:SetHidden(false)

            shard:SetTexture(
                "/esoui/art/icons/soulgem_005_filled.dds"
            )

            shard:SetColor(1, 1, 1, 1)

            -- Nur neue Stacks animieren
            if not wasActive then
                local shardAnimation = self.shardAnimations[i]

                if shardAnimation:IsPlaying() then
                    shardAnimation:Stop()
                end

                shardAnimation:PlayFromStart()

                -- Glow-Animation
                local glowAnimation = self.glowAnimations[i]

                if glowAnimation:IsPlaying() then
                    glowAnimation:Stop()
                end

                glow:SetHidden(false)
                glowAnimation:PlayFromStart()
            end
        else
            shard:SetTexture(
                "/esoui/art/icons/soulgem_005_empty.dds"
            )

            shard:SetColor(0.55, 0.55, 0.65, 0.65)

            shard:SetHidden(not showInactive)

            -- Glow entfernen
            local glowAnimation = self.glowAnimations[i]

            if glowAnimation:IsPlaying() then
                glowAnimation:Stop()
            end

            glow:SetHidden(true)
        end

        self.activeShards[i] = isActive
    end
end

function BoundArmamentsTracker:UpdateShardSize()
    local scale = self.Settings.savedVars.shardScale or 1.0

    for i = 1, 4 do
        local shard = self.shards[i]
        local glow = self.glows[i]

        shard:SetDimensions(
            36 * scale,
            36 * scale
        )

        glow:SetDimensions(
            64 * scale,
            64 * scale
        )
    end
end

function BoundArmamentsTracker.OnAddOnLoaded(event, addonName)
    if addonName ~= BoundArmamentsTracker.name then
        return
    end

    EVENT_MANAGER:UnregisterForEvent(
        BoundArmamentsTracker.name,
        EVENT_ADD_ON_LOADED
    )

    BoundArmamentsTracker:Initialize()
end

EVENT_MANAGER:RegisterForEvent(
    BoundArmamentsTracker.name,
    EVENT_ADD_ON_LOADED,
    BoundArmamentsTracker.OnAddOnLoaded
)
