JHUI_Samurai = JHUI_Samurai or { }
local sam = JHUI_Samurai

sam.name = "JHUI_Samurai"
sam.version = "3.0"

sam.EM = GetEventManager()
local EM = sam.EM

sam.dbug = false

sam.LUNITS = JHUI_SamuraiUnits

sam.defaults = {
	["debug"] = false,
    ["accountMigrated"] = false,
    ["crutchAlerts"] = true,
    ["crutchPredictions"] = true,
    ["crutchPersonal"] = true,
	["bossTimers"] = true,
	["activeOffsetX"] = 0,
	["activeOffsetY"] = -150,
	["activePoint"] = CENTER,
	["activeRelPoint"] = CENTER,
	["timedOffsetX"] = 0,
	["timedOffsetY"] = -120,
	["timedPoint"] = TOP,
	["timedRelPoint"] = CENTER,
	["modules"] = {
		["potions"] = {
			["renameHeroism"] = false,
			["renameTri"] = false,
			["renameVitality"] = false,
		},
		["targetHealth"] = {
			["show"] = true,
			["offsetX"] = 80,
			["fontScale"] = 100,
		},
	},
	["notis"] = {
		["Chomp"] = true,
		["Dive"] = false,
		["TakingAim"] = true,
		["HeavyAttack"] = true,
		["HeavySlash"] = true,
		["Bash"] = false,
		["UpperCut"] = true,
		["AnvilCracker"] = true,
		["CrushingBlow"] = false,
		["Boulder"] = true,
		["Slam"] = true,
		["PowerBash"] = false,
		["ShieldBash"] = false,
		["LavaWhip"] = false,
		["TopplingBlow"] = false,
		["ClashofBones"] = false,
		["DrainResource"] = false,
		["LavaGeyser"] = true,
		["Rake"] = false, 
		["WrathofTides"] = true, 
		["kaMeteor"] = true, 
		["CrashingWave"] = true, 
		["kaPoison"] = true, 

		["kaStone"] = true, 
		["BloodCleave"] = true, 
		["ToxicTide"] = true, 
		["Javelin"] = true, 
		["seWamasuCharge"] = true, 

		["seButcher"] = true, 


		["seSunburst"] = true, 
		["seInferno"] = false, 
		["seExecute"] = false, 
		["seExecuteN"] = false, 
		["sePoisonedMind"] = false, 

		["seGreenPortal"] = false, 
		["seRedPortal"] = false, 
		["seBluePortal"] = false, 
		["mawEclipse"] = true, 
		["mawEclipseAll"] = false, 
		["mawDarkFissure"] = true, 
		["mawShatter"] = false, 
		["mawShatterEffect"] = false, 
		["mawSwing"] = false, 
		["mawVoidRush"] = true, 
		["mawShadowSlash"] = false, 
		["mawSlam"] = false, 
		["mawSavageOnslaught"] = false, 
		["mawSavageOnslaughtInterrupt"] = false, 
		["lcJavelin"] = true, 
		["ShockingSmash"] = true,
		["DirectCurrent"] = true,
		["NocturnalsFavor"] = true,
		["Creeper"] = false,
		["HeavyStrike"] = true,
		["ssNegate"] = true,
		["ssGale"] = true,
		["ssIce"] = true,
		["transApoc"] = true,
		["asBossProtected"] = true,
		["ShockLash"] = false,
		["IcyTeleport"] = false,
	},
}

sam.instances = { }

function sam.debug(message, ...)
	if not sam.dbug then return end
	local line = "[|cffd000Samur|r.|cffe675ai|r] " .. message:format(...)
	if d then d(line) end
end

function sam.chat(message)
	if CHAT_SYSTEM and CHAT_SYSTEM.AddMessage then CHAT_SYSTEM:AddMessage(message) elseif d then d(message) end
end

local function slash(args)
	if args == "debug 1" then
		sam.dbug = true
		sam.savedVars.debug = true
		sam.debug("|c00FF00enabling|r debug mode")
	elseif args == "debug 0" then
		sam.debug("|cFF0000disabling|r debug mode")
		sam.dbug = false
		sam.savedVars.debug = false
	elseif args == "master" then
		sam.masterPrint()
	end
end

function sam.playerActivated()
	local zoneID = GetZoneId(GetUnitZoneIndex("player"))
    if sam.zoneID ~= zoneID then
        if sam.clearNotifications then sam.clearNotifications() end
        if sam.clearSpawnTimer then sam.clearSpawnTimer() end
        if sam.clearApoc then sam.clearApoc() end
        sam.zoneID = zoneID
        sam.bossSingleZone = nil
    end
	for k,v in pairs(sam.instances) do
		if v:getZoneID() == zoneID then
			sam.debug("loading zone %d", zoneID)
			v:Register()
		else
			v:Unregister()
		end
	end
end

function sam.fireInstanceCombatHandlers(e, inCombat)
	for k,v in pairs(sam.instances) do
		if v:getIsLoaded() then
			if inCombat then
				sam.debug("starting")
				v:StartCombat()
			else
				sam.debug("resetting")
				v:Reset()
			end
		end
	end
end

local bossLines = {
	-- vHoF
	    ["Assembly General"] = {
    	    -- Triplets
			["Ah! There you are, finally!"] = 16,
    	    ["Reprocessing yard contamination critical. Disassembly status suspended. Mass reactivation initiated."] = 8.9,
    	    -- AG
    	    ["Initializing internal scan."] = 19.2,
    	},
    	["Divayth Fyr"] = {
    	    -- Adds pre Pinnacle
    	    ["A surge in the rift! On your guard!"] = 9.2,
			-- Spider Portal
			["The rift is stable."] = 10,
			-- Pinnacle
    	    ["Interesting. These devices have all reset themselves. I didn't do that."] = 16.0,
			-- AG
			["Now that's the second largest construct I've ever seen."] = 25,
    	},

	-- vMoL
		["Mirarro"] = {
			-- Zhaj'hassa
			["Don't .... It's ... trap."] = 15.6,
			["He's coming!"] = 15.6,
		},
		["Kulan-Dro"] = {
			-- Rakkhat
			["Have you not heard me? Have I not made your choice plain? You will listen, mortals ... even if it means peeling the ears from your scalps and shouting Namiira's will into whatever's left of your broken skulls!"] = 26.4,
			["Have you not heard me? Have I not made your choice plain? You will listen, mortals"] = 26.4,
		},

	-- AA
		["The Mage"] = {
			-- Varlariel
			["Everything warps in my presence. Even these, the tower's gardens. They will shield me from you."] = 9,
			-- The Mage
			["Now, mortals, you will die."] = 3,
		},

		["Varlariel"] = {
			-- Varlariel
			["The Celestial Mage summons me to deny your presence%. Begone from this realm!"] = 4.9,
		},

	-- vCR
		["Z'Maja"] = {
			-- Z'Maja
			["I won't be beaten! I'll smash this amulet if that's what it takes."] = 13.5,
			["You challenge the power of the Sea Sload? It shall be your last mistake."] = 7.2,
			["You dare fight against darkness itself? Foolish."] = 7.2,
			["The shadows answer to me now."] = 7.2,
			["Cloudrest has already fallen. And so too shall you."] = 7.2,
			["Soon, my shadows shall spread to all of Summerset!"] = 7.2,
			["Do you truly think you can stand against my shadows?"] = 7.2,
			["Darkness shall reign across Summerset!"] = 7.2,
			["I can wait. After all, your deaths are inevitable."] = 7.2,
		},

	-- vSS
		["Nahviintaas"] = {
			-- Nahviintaas
			["To restore the natural order. To reclaim all that was and will be. To correct the mortal mistake."] = 20.8,
		},

	-- vKA
		["Lord Falgravn"] = {
			-- Lord Falgravn Spawn
			["You dare face me? Baleful power lurks beneath your feet, and I will have it for my own!"] = 9, 
			["You wish to see my works? Very well! I will plunge you into deeper darkness!"] = 11.4, -- Floor breaking
		},

	-- vRG
		["Flame-Herald Bahsei"] = {
			-- Flame-Herald Bahsei Spawn
			["Great Xalvakka drank deep from the souls we served her. Soon, she arrives!"] = 7.7,
		},

	-- vDSR
		["Turlassil"] = {
			-- Lylanar and Turlassil
			["Fresh challengers more like."] = 16.6, -- Dogs
			["You pass. Barely"] = 6.5,
			["I'll take the first round, Ly."] = 6.5,
			["Let the games begin!"] = 6.5,
			["You looked a little too eager to kill our hounds for my taste."] = 6.5,
			["Don't get up, Ly. This will just be a moment."] = 6.5,
			["That was just a taste of what's to come."] = 6.5,
			["If you're done sulking, Ly, some assistance would be welcome."] = 7,
			["I don't want to finish them off before you get a crack at them, Ly."] = 7, 
			["It would seem my bad luck has rubbed off on you, Ly."] = 7,
		},
		["Lylanar"] = {
			-- Lylanar and Turlassil
			["Watch me Turli, this is how it's done."] = 6.5,
			["I'll call first round."] = 6.5,
			["Had your warm up then?"] = 6.5,
			["Made it farther than the thralls do."] = 6.5,
			["Now the real fight begins."] = 6.5,
			["I don't wish to hog all the excitement. Turli, why don't you get in on the action?"] = 7,
			["That was a limp performance, Turli. I'll show them what true power is."] = 7,
			["Come on, Turli, lets secure the victory%."] = 7,
			},
		["Fleet Queen Taleria"] = {
			-- Taleria
			["Barging into a lady's private chambers. You are bold."] = 23.5,
		},
	-- vSE
		["Ansuul the Tormentor"] = {
			["You can't hide from me."] = 4.9, -- Spiral Descender
			["I don't have time for you."] = 4.9, -- Spiral Descender
			["I can sense your mind."] = 4.9, -- Spiral Descender
			["This should stop you."] = 4.9, -- Spiral Descender
			["I know where you are."] = 4.9, -- Spiral Descender
			["You're not wanted here."] = 4.9, -- Spiral Descender
			["This should tangle you up."] = 4.9, -- Spiral Descender
			["This is my dream."] = 4.9, -- Spiral Descender
		},
		["Exarchanic Yaseyla"] = { 
			--Yeseyla  
			["Your sorcery deceives good people. It brings nothing but pain, malpracticer"] = 6.7,
		},
		["Archwizard Twelvane"] = { 
			-- Chimera Twelvane spawn
			["Why do you still hesitate, Vanton?"] = 6.4, 
		},
		["Warlock Vanton"] = { 
			-- Ansuul portal
			["Who are you? Are you one of hers? She's hurting me."] = 11,
			-- Chimera resurrection





		},

	-- vLC
		["Xoryn"] = { 
			-- Count Ryelaz Spawn
			["Make sure no one follows me."] = 21, 
			["Like them!"] = 17.1, 
			["The knot belongs to me! You can't have it!"] = 13.2, 
		},

		-- vOC
		["Jynorah"] = { 
			-- Jynorah & Skorkhif 1st line
			["I lured the mortals here. I deserve the Dolorous Cista."] = 17, 
		},
		["Skorkhif"] = {
			-- Jynorah & Skorkhif 2nd line
			["When I'm the one who caused their suffering?"] = 12, 
		},

	-- vDSA
   		["Hiath the Battlemaster"] = {
     	   -- Arena Timers
      		["We have new challengers! Will they survive the competition, or will their blood decorate the floor of our grand Arena?"] = 18, -- First Wave
			["You dare to go on? This pleases my master. Let's hope you continue to please her and she grants you the strength to survive the coming battles."] = 22, -- Second Wave
			["Every victory elevates you in the eyes of the master, mortals. But how will you fare in the marsh? Can you handle the mud and the bugs and the creatures intent on eating you once they defeat you?"] = 25, -- Third Wave
			["I'm sure you're starting to wonder what's going on in here. You'll come to understand—provided you survive!"] = 23, -- Fourth Wave
			["How puzzling! What could those strange tiles be used for? I guess you better figure it out quickly—if you don't want to die, of course!"] = 19.5, -- Fifth Wave
			["And so your journey takes you into the depths of my master's domain. Her most-beloved worshipers reside here, including her favorite champions. Those who would gladly sacrifice themselves to become something … more."] = 29, -- Seventh Wave
			["You must think you're really something. Arena after arena, you emerge victorious. But you are nothing. Nothing but lowly insects waiting to be stepped on."] = 30, -- Ninth Wave
    	},
   		["Boethiah"] = {
    	    -- Arena Timers
       		["Now the real challenge begins, my honored contestants. My champion has been silenced so that I may congratulate you personally for making it this far. From this point on, you will be pushed to your limits."] = 38, -- Sixth Wave
       		["Your strength knows no bounds. Rarely have I seen a group that works so well together. The last time must have been, oh, those poor Mages Guild members I found in the Dwemer ruins years ago."] = 33.7, -- Eighth Wave
        	["And so the final challenge begins. Those who would represent me as champion now stand in this arena, deep within my realm. Only those who remain standing will receive my highest honor."] = 38, -- Tenth Wave
    	},
	
	-- vVH
    	["Aydolan"] = {
    	    -- Maebroogha the Void Lich
    	    ["You made it all the way to the end! Only one final challenge left. Me!"] = 12.7,
    	},

	--??







	 -- Spindleclutch 2
			["Who did this? Where's At'avar?"] = 12.6,
			["Boss, I don't think he's listening."] = 14.2,
			["Ambush. What a lovely idea."] = 12.5,

	-- Fang Lair
			["Damn! They're here sooner than expected"] = 14.4, 
			["You're still here? If you must admire my work, at least allow me to put my best fossil"] = 10.6,
			["Not to be an ungracious host"] = 19.9,
			["So many of the things you've broken I can easily replace"] = 16.8,
			["At last I can unveil the centerpiece of my collection"] = 17.9,

	-- Castle Thorn

		["Lady Thorn"] = {
			-- Blood Twilight
			["Well done, Talfyg. You brought me a daughter of Verandis, as requested. She will complement our lord's army well."] = 19.2,
		},

	-- Lair of Maarselok
		["Selene"] = {
			-- Selene fight (bear, spider)
			["Now for payment in kind. It's my turn to study your insides, warlock!"] = 4.8,
		},

	-- The Cauldron
		["Baron Zaudrus"] = {
			-- Last Boss
			["What you want is right here, Lyranth. Come take it."] = 13.6,
		},

	-- Shipwright's Regret
		["Captain Za'ji"] = {
			-- Foreman Bradiggan
			["And we're through! That wasn't so hard now, was it%?"] = 7.8, 
			-- Captain Numirril
			["Come back you scaly scallywags! You take what is rightfully Captain Za'ji's!"] = 20.7, 
		},
		["Caska"] = {
			-- Nazaray
			["Huh. Looks dead now."] = 4.7, 
		},

	-- Bal Sunnar
		["Kovan Giryon"] = {
			-- Kovan Giryon
			["Scourge! I've waited a lifetime for you."] = 14.1,
		},
		["Matriarch Lladi Telvanni"] = {
			-- Roksa the Warped
			["This power is ours! I will control my own fate!"] = 18.1,
		},
		["Saresea"] = {
			-- Matriarch Lladi Telvanni
			["Well, I was right. Here it is."] = 9.7,
		},

	-- Scrivener’s Hall
		["Riftmaster Naqri"] = {
			-- Riftmaster Naqri - 1st boss
			["No need to involve you, Magnastylus. I'll beat anyone who tries to get through here."] = 14.8,
		},
		["Valinna"] = {
			-- Valinna - Last boss. Last area she has a shield and heals
			["Let's be done with this. I have important tasks to see to."] = 4.5,
			["What are you waiting for? Keshargo? Come and get him."] = 4.6,
			["You live? Let's fix that, shall we?"] = 5,
		},

	-- Oathsworn Pit
		["Anthelmir"] = {
			["You cut me for the last time. Crush her!"] = 8.6,
		},
		["Aradros the Awakened"] = {
			["You think this place intimidates me? I am the forge's fire."] = 21.6,
		},

	-- Bedlam Veil
    	["The Blind"] = {
        	["My spell destroys everything in my way!"] = 6.7, -- 80% port. this is accurate because she says it after porting
    	},

	-- Overland
		["K'Tora"] = {
     	   -- Abyssal Geyser
     		["Ruella"] = 5.5,
			["Churug"] = 5.5,
			["Sheefar"] = 5.5,
			["Girawell, K'Tora orders you into the fray!"] = 5.5,
			["Muustikar"] = 5.5,
        	["Allow me to introduce Reefhammer, the bane of Ul'vor-Kus!"] = 5.5,
        	["Darkstorm"] = 5.5,
        	["Feel the power of Eejoba the Radiant!"] = 5.5,
        	["Tidewrack"] = 5.5,
        	["K'Tora summons Vsskalvor to protect this geyser!"] = 5.5,
    	},
		["Nocturnal"] = {
     	   -- Abyssal Geyser
			["Mortals make the perfect hosts for the eggs of Ruella Many-Claws."] = 3.5, -- Ruella
			["I call forth Ruella Many-Claws to shock the mortals into submission."] = 3.5, -- Ruella
			["From the depths' darkness, Churug arises!"] = 3.5, -- Churug
			["Mortals fear the dark. Now let them fear Churug!"] = 3.5, -- Churug
			["Sheefar, bane of sailors, Nocturnal calls you forth!"] = 3.5, -- Sheefar
			["Drown in Sheefar's cold embrace!"] = 3.5, -- Sheefar
			["Let us see how you fare against Girawell the Erratic."] = 3.5, -- Girawell
			["Girawell, emerge from my shadows!"] = 3.5, -- Girawell
			["Muustikar, Nocturnal has need of you, Wave-Eater!"] = 3.5, -- Muustikar
			["Muustikar hungers for more than waves today."] = 3.5, -- Muustikar
			["Reefhammer, destroy these fools!"] = 3.5, -- Reefhammer
			["Reefhammer, smash these mortals upon your shell!"] = 3.5, -- Reefhammer
			["Let's see how you deal with Darkstorm's charms."] = 3.5, -- Darkstorm
			["From out of the sea, I give you Darkstorm the Alluring!"] = 3.5, -- Darkstorm
			["Eejoba take your will, mortal fools!"] = 3.5, -- Eejoba
			["Let Eejoba lead you into my darkness, mortals."] = 3.5, -- Eejoba
			["I summon Tidewrack to end this."] = 3.5, -- Tidewrack
			["Now Tidewrack crashes down upon you."] = 3.5, -- Tidewrack
			["Vsskalvor, protect this geyser!"] = 3.5, -- Vsskalvor
			["Nothing can stand against the power of Vsskalvor!"] = 3.5, -- Vsskalvor
    	},
}

local channels = {
    [CHAT_CHANNEL_MONSTER_WHISPER] = true,
    [CHAT_CHANNEL_MONSTER_EMOTE] = true,
    [CHAT_CHANNEL_MONSTER_YELL] = true,
    [CHAT_CHANNEL_MONSTER_SAY] = true,
}

local function HandleChat(_, channelType, fromName, text, isCustomerService, fromDisplayName)
	if (not channels[channelType]) then
		return
	end

	local name = zo_strformat("<<1>>", fromName)
    sam.handleBossDialogue(name, text)
end

-- Subtitle events and monster chat can deliver the same line. The spawn
-- clock ignores duplicate starts while running.
local function normalizeDialogue(value)
    if type(value) ~= "string" then return "" end
    value = zo_strformat("<<C:1>>", value):gsub("%^%a+$", "")
    return value:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
        :gsub("%%([%.%?])", "%1"):gsub("’", "'"):gsub("…", "...")
        :gsub("%s+", " "):match("^%s*(.-)%s*$"):lower()
end
function sam.handleBossDialogue(speaker, message)
    if not sam.savedVars.bossTimers then return end
    local name, text = normalizeDialogue(speaker), normalizeDialogue(message)
    if text == "" then return end
    local best, length = nil, 0
    local function matchReference(data)
        for npc, lines in pairs(data or {}) do
            if normalizeDialogue(npc) == name then
                for line, value in pairs(lines) do
                    local needle = normalizeDialogue(line)
                    if #needle > length and text:find(needle, 1, true) then best, length = value, #needle end
                end
            end
        end
    end
    matchReference(sam.crutchBossLinesDE)
    matchReference(sam.crutchBossLinesEN)
    if best then
        local zone = GetZoneId(GetUnitZoneIndex("player"))
        if type(best) == "table" then
            if best.singleZoneId == zone then
                if sam.bossSingleZone == zone then return end
                sam.bossSingleZone = zone
            end
            sam.spawnTimer(best.time, best.displayFormat)
        else sam.spawnTimer(best) end
        return
    end
    for npc, lines in pairs(bossLines) do
        if type(lines) == "table" and normalizeDialogue(npc) == name then
            for line, seconds in pairs(lines) do
                local needle = normalizeDialogue(line)
                if #needle > length and text:find(needle, 1, true) then
                    best, length = seconds, #needle
                end
            end
        elseif type(lines) == "number" then
            local needle = normalizeDialogue(npc)
            if #needle > length and text:find(needle, 1, true) then
                best, length = lines, #needle
            end
        end
    end
    if best then sam.spawnTimer(best) end
end

function sam.init()
	if sam.savedVars then return end
	sam.LUNITS.Load()
	sam.savedVars = ZO_SavedVars:NewAccountWide("SamuraiSavedVars", 1, "Samurai", sam.defaults, GetWorldName())
    if not sam.savedVars.accountMigrated then
        local legacy = ZO_SavedVars:NewCharacterIdSettings("SamuraiSavedVars", 1, "Samurai", sam.defaults, GetWorldName())
        local function copySettings(dst, src, defaults)
            for key, default in pairs(defaults) do
                if key ~= "accountMigrated" and src[key] ~= nil then
                    if type(default) == "table" and type(src[key]) == "table" then
                        if next(default) == nil then
                            dst[key] = {}
                            for k, v in pairs(src[key]) do dst[key][k] = v end
                        else
                            if type(dst[key]) ~= "table" then dst[key] = {} end
                            copySettings(dst[key], src[key], default)
                        end
                    elseif type(src[key]) == type(default) then
                        dst[key] = src[key]
                    end
                end
            end
        end
        copySettings(sam.savedVars, legacy, sam.defaults)
        sam.savedVars.accountMigrated = true
    end
	sam.dbug = sam.savedVars.debug
	if SLASH_COMMANDS then SLASH_COMMANDS["/samurai"] = slash end
	sam.buildDisplay()
	sam.buildMenu()
	if SLASH_COMMANDS then sam.setupTestHarness() end
	sam.onStartupNotificationSetup()
	sam.registerCombatCheck()
	EM:RegisterForEvent(sam.name.."playerActivate", EVENT_PLAYER_ACTIVATED, sam.playerActivated)
	sam.generalAlerts:Register()
    if sam.initCrutch then sam.initCrutch() end

	EM:RegisterForEvent(sam.name.."ChatHandler", EVENT_CHAT_MESSAGE_CHANNEL, HandleChat)
    if EVENT_DISPLAY_SUBTITLE then
        EM:RegisterForEvent(sam.name.."BossSubtitle", EVENT_DISPLAY_SUBTITLE, function(_, speaker, message)
            sam.handleBossDialogue(speaker, message)
        end)
    end
	EM:RegisterForEvent(sam.name.."CombatHandlers", EVENT_PLAYER_COMBAT_STATE, sam.fireInstanceCombatHandlers)

	-- setup modules
	sam.setupPotionModule()
	sam.setupTargetHealthModule()
	sam.playerActivated()
end

MyUIMover.Register(sam.init)

