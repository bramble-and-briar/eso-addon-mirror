-- Dialogue timing data adapted from CrutchAlerts 2.30.0 (Kyzeragon).
local sam = JHUI_Samurai
sam.crutchBossLinesEN = {
-- CR
    ["Z'Maja^F"] = {
        ["I won't be beaten! I'll smash this amulet if that's what it takes."] = 14.4,

        -- These are unfortunately also idle voice lines, so to work around this, only display them once ("singleZoneId") in an instance
        ["You challenge the power of the Sea Sload? It shall be your last mistake."] = {time = 7.5, singleZoneId = 1051},
        ["You dare fight against darkness itself? Foolish."] = {time = 7.5, singleZoneId = 1051},
        ["Darkness shall reign across Summerset!"] = {time = 7.5, singleZoneId = 1051},
        ["Cloudrest has already fallen. And so too shall you."] = {time = 7.5, singleZoneId = 1051},
        ["Soon, my shadows shall spread to all of Summerset!"] = {time = 7.5, singleZoneId = 1051},
        ["The shadows answer to me now."] = {time = 7.5, singleZoneId = 1051},
        ["Do you truly think you can stand against my shadows?"] = {time = 7.5, singleZoneId = 1051},
        ["I can wait. After all, your deaths are inevitable."] = {time = 7.5, singleZoneId = 1051},
    },

-- DSR
    ["Turlassil^M"] = {
        -- Lylanar and Turlassil
        ["Fresh challengers more like."] = 16.6,

        -- First
        ["Don't get up, Ly. This will just be a moment."] = 6.4,
        ["I'll take the first round, Ly."] = 6.4,
        ["That was just a taste of what's to come."] = 6.4,
        ["You looked a little too eager to kill our hounds for my taste."] = 6.4,
        ["You pass. Barely."] = 6.4,

        -- Second to come down
        ["I don't want to finish them off before you get a crack at them, Ly."] = 7.5,
        ["Not your finest hour, Ly. Let me show you how it's done."] = 7.5,

        -- Double: Ly second
        ["If you're done sulking, Ly, some assistance would be welcome."] = 8,

        -- Double: Turli second
        ["It would seem my bad luck has rubbed off on you, Ly."] = 8,
    },
    ["Lylanar"] = {
        -- First
        ["Had your warm up then?"] = 6.4,
        ["I'll call first round."] = 6.4,
        ["Made it farther than the thralls do."] = 6.4,
        ["Now the real fight begins."] = 6.4,
        ["Watch me, Turli. This is how it's done!"] = 6.4,

        -- Second to come down
        ["I don't wish to hog all the excitement. Turli, why don't you get in on the action?"] = 7.5,
        ["That was a limp performance, Turli. I'll show them what true power is."] = 7.5,

        -- Double: Ly second
        ["You don't look to be fairing any better than I did, Turli."] = 8, -- [sic]

        -- Double: Turli second
        ["Come on, Turli, let's secure the victory."] = 8,
    },
    ["Fleet Queen Taleria^F"] = { -- this is NOT the same as CRUTCH_BHB_TIDEBORN_TALERIA!!!
        -- Taleria
        ["Barging into a lady's private chambers. You are bold."] = 23.5,
    },

-- HoF
    ["Assembly General"] = {
        -- Triplets
        ["Reprocessing yard contamination critical. Disassembly status suspended. Mass reactivation initiated."] = 10.2,
    },
    ["Divayth Fyr^M"] = {
        -- Pinnacle
        ["Interesting. These devices have all reset themselves. I didn't do that."] = 16.0,
        -- Assembly General
        ["Well, well. Now that's the second largest construct I've ever seen. Inactive, at the moment."] = 26.4,
    },

-- KA
    ["Lord Falgravn"] = {
        ["You dare face me? Baleful power lurks beneath your feet, and I will have it for my own!"] = 9.7, -- could be a tick late
        ["You wish to see my works? Very well! I will plunge you into deeper darkness!"] = 12.6,
        -- Torturers
        ["Feed, my pets. Feed!"] = {time = 30, displayFormat = "Torturers in "},
        ["Come, cattle! Time for the slaughter!"] = {time = 30, displayFormat = "Torturers in "},
        ["Behold, my banquet!"] = {time = 30, displayFormat = "Torturers in "},
        ["Go, children, and drink your fill!"] = {time = 30, displayFormat = "Torturers in "},
    },

-- LC
    ["Xoryn^M"] = {
        -- Count Ryelaz & Zilyesset
        ["Like them!"] = 17.6,
    },

-- MoL
    ["Mirarro^M"] = {
        -- Zhaj'hassa
        ["Don't …. It's … trap. He's coming!"] = 16.8,
    },
    ["Kulan-Dro"] = {
        -- Rakkhat
        ["Have you not heard me? Have I not made your choice plain? You will listen, mortals … even if it means peeling the ears from your scalps and shouting Namiira's will into whatever's left of your broken skulls!"] = 26.4,
    },

-- OC
    ["Skorkhif^M"] = {
        ["When I'm the one who caused their suffering?"] = 13.4,
    },

-- RG
    ["Flame-Herald Bahsei"] = {
        ["Great Xalvakka drank deep from the souls we served her. Soon, she arrives!"] = 7.0, -- TODO: not sure if 7 or 8, both have happened...
    },

-- SE
    ["Exarchanic Yaseyla"] = {
        -- Exarchanic Yaseyla
        ["Your sorcery deceives good people. It brings nothing but pain, malpracticer!"] = 7.9,
    },
    ["Archwizard Twelvane^F"] = {
        -- Archwizard Twelvane and Chimera
        ["Why do you still hesitate, Vanton?"] = 6.8,
    },
    ["Warlock Vanton^M"] = {
        -- 2nd boss - Gryphon
        ["The gryphon is strong, but you may be stronger."] = 6.5,
        ["You tamed the gryphon. It's vulnerable."] = 6.5, -- Untested
        ["You did it? You woke the gryphon?"] = 6.5, -- Untested
        -- 2nd boss - Wamasu
        ["You have the wamasu's power?"] = 6.5, -- Untested
        ["You beat the wamasu. Please don't die now."] = 6.5, -- Untested
        ["The wamasu's power can turn against the chimera!"] = 6.5, -- Untested
        -- 2nd boss - Lion
        ["You beat the house of the lion?"] = 6.5, -- Untested
        ["Did you take the lion's fire?"] = 6.5, -- Untested
        -- Ansuul the Tormentor
        ["Who are you? Are you one of hers? She's hurting me."] = 13,
    },

-- SS
    ["Nahviintaas"] = {
        -- Nahviintaas
        ["To restore the natural order. To reclaim all that was and will be. To correct the mortal mistake."] = 22.2,
    },

-- VH
    ["Shade of the Grove"] = {
        -- Shade of the Grove - Position 1
        ["You wish to challenge the Hunter's Grove? Very well—begin!"] = 3.8, -- Untested
        ["Do not wilt from this challenge, hunter."] = 3.8, -- Untested
        ["You face the full might of the hunt!"] = 3.8, -- Untested
        ["Are you predator or prey, hunter?"] = 3.8, -- Untested
        -- Shade of the Grove - Position 2
        ["I embody life! I cannot be defeated!"] = 4.1, -- Untested
        ["This shell brings your death!"] = 4.1, -- Untested
        ["This new host serves me better!"] = 4.1, -- Untested
    },
    ["Aydolan"] = {
        -- Maebroogha the Void Lich
        ["You made it all the way to the end! Only one final challenge left. Me!"] = 12.7,
        ["Ihr habt es ganz bis zum Ende geschafft! Nur noch eine letzte Herausforderung: Ich!"] = 12.7,
    },

-----------
-- Dungeons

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

-- Bedlam Veil
    ["The Blind"] = {
        ["My spell destroys everything in my way!"] = 6.7, -- 80% port. this is accurate because she says it after porting
    },

-- Blessed Crucible
    ["Snagg gro-Mashul^M"] = {
        ["Congratulations. You've passed the first trial."] = 15.1,
    },
    ["The Beast Master^F"] = {
        ["And there we have it! The winners of the Grand Melee!"] = {time = 41.2, displayFormat = "INCINERATION BEETLES!!! in "},
        ["These challengers are surprisingly fierce! But here's the real reason you've come today!"] = 25.2, -- Stinger
        ["What? Impossible? How did you win?"] = 19.7, -- Troll King
    },

-- Castle Thorn
    ["Lady Thorn"] = {
        -- Blood Twilight
        ["Well done, Talfyg. You brought me a daughter of Verandis, as requested. She will complement our lord's army well."] = 23.1,
        ["Gut gemacht, Talfyg. Ihr habt mir eine Tochter von Verandis gebracht. Wie erbeten. Sie wird die Armee unseres Fürsten gut ergänzen."] = 19.2,
    },
    ["Talfyg"] = {
        -- Talfyg
        ["How dare you reject Lady Thorn's offer? Look! Tremble before the power you might have wielded!"] = 9.1,
    },

-- Coral Aerie
    ["Jakarn"] = {
        -- S'zarzo the Bulwark
        ["Hah! You thought I'd crack that soon? I'm Jakarn! The Jak—Kaleen?"] = 13.6,
    },
    ["Sarydil"] = {
        ["Well, well. Look what washed into our yaghra trap. You can surrender, or you can become bait. Choose."] = 13,
    },

-- Cradle of Shadows
    ["Dranos Velador"] = {
        ["Well done, my scaled friend. You have cast off your old skin, and the Silken Ring welcomes you as a brother. Seek out Velidreth and receive your blessing."] = 16.8,
    },

-- Depths of Malatar
    ["The Weeping Woman"] = {
        ["For her, we kept it hidden from our brethren and buried them with our tears. Here you too will drown."] = 11.1,
    } ,
    ["Tharayya^F"] = {
        -- King Narilmor
        ["Feel that? A chill breeze. We must be nearing an exit!"] = 22.7,
    },

-- Earthen Root Enclave
    ["Druid Laurel^F"] = {
        -- Archdruid Devyric
        ["He's killing the spirit. He has the seed. Stop him. Please stop him!"] = 11.2,
    },

-- Exiled Redoubt
    ["Cato Albus^M"] = {
        ["Who dares interrupt? I cannot avenge my son without these deaths!"] = 6.9,
    },
    ["Prime Sorcerer Vandorallen"] = {
        ["No one can stop us. You stand no chance!"] = 4.3,
    },
    ["Lucilla Caprenia^F"] = {
        -- Squall of Retribution
        ["Cato! It's over. Stop this madness!"] = 6.9,
    },

-- Falkreath Hold
    ["Cernunnon"] = {
        -- Deathlord Bjarfrud Skjoralmor
        ["Wake, little Jarl. See how your kingdom burns? Reap your vengeance."] = 8.3,
    },
    ["Jarl Skjoralmor"] = {
        -- Domihaus the Bloody-Horned
        ["I said to keep the fight out there! Oh, you aren't my guards. Nor are you Reachmen. We've won then?"] = 13.6,
    },

-- Fang Lair
    ["Orryn the Black^M"] = {
        -- Cadaverous Bear
        ["You're still here? If you must admire my work, at least allow me to put my best fossil forward."] = 10.9,
        -- Caluurion
        ["Caluurion. See that our uninvited guests are made comfortable for a very long stay."] = 14.2,
        -- Ulfnor and Sabina
        ["So many of the things you've broken I can easily replace, but Caluurion … he was a unique specimen. He'll never be the same."] = 17.5,
    },

-- Icereach
    ["Sister Gohlla"] = {
        -- Kjarg the Tuskscraper
        ["More intruders? Marvelous. On your feet, my sweet boy. Smash them for mother, won't you?"] = 8.8,
    },
    ["Sister Maefyn"] = {
        -- Stormborn Revenant
        ["So simple, is it? Arise, and fight on, champion!"] = 5.7,
    },
    ["Sister Bani"] = {
        -- Vearogh the Shambler
        ["Disgusting intruders! I won't have it. I will not have it!"] = 9.2,
    },

-- Lair of Maarselok
    ["Selene"] = {
        -- Selene fight (bear, spider)
        ["Now for payment in kind. It's my turn to study your insides, warlock!"] = 4.8,
        ["Nun zu meiner Vergeltung. Jetzt studiere ich Eure Eingeweide, Hexer!"] = 4.8,
    },

-- Lep Seclusa
    ["Noriwen"] = {
        ["Alcunar!"] = {time = 5.3, singleZoneId = 1497},
    },
    ["Sister Chana Nirine"] = {
        ["You'll never read this scroll!"] = 11,
    },

-- March of Sacrifices
    ["Dagrund the Bulky^M"] = {
        ["Troll's blood, it has to be here somewhere! Keep an eye out."] = 18.2,
    },

-- Moongrave Fane
    ["Nisaazda"] = {
        -- Risen Ruins
        ["Renald is slippery, but Nisaazda will catch him in time. You will not be so lucky."] = 9.5,
        -- Kujo Kethba
        ["This one won't have to."] = 12.8,
    },
    ["Grundwulf"] = {
        ["I can feel it! Haha"] = 19,
    },

-- Moon Hunter Keep
    ["Vykosa the Ascendant"] = {
        -- Mylenne Moon-Caller
        ["Was Vykosa not told the intruders would be dealt with? Must she handle everything herself?"] = 14.7,
    },

-- Oathsworn Pit
    ["Anthelmir"] = {
        ["You cut me for the last time. Crush her!"] = 8.6,
    },
    ["Aradros the Awakened"] = {
        ["You think this place intimidates me? I am the forge's fire."] = 21.6,
    },

-- Red Petal Bastion
    ["Lyranth"] = {
        -- Rogerain the Sly
        ["I expected greater resistance. It seems the Silver Rose are short on more than servants."] = 12.6, -- Untested
        -- Prior Thierric Sarazen
        ["I feel a surge in the Daedric power. It's gathering."] = 22, -- Untested
    },
    ["Prior Thierric Sarazen"] = {
        -- Eliam Merick
        ["Does the heathen priest believe he can stand in the way of our divine purpose?"] = 21.8, -- Untested
    },

-- Scalecaller Peak
    ["Plague Concocter Mortieu^M"] = {
        ["So busy, so busy, and now I must entertain these guests?"] = 6.2,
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

-- Shipwright's Regret
    ["Caska"] = {
        -- Nazaray
        ["Huh. Looks dead now."] = 5.2,
    },
    ["Captain Za'ji"] = {
        -- Foreman Bradiggan
        ["And we're through! That wasn't so hard now, was it?"] = 8.3,
        -- Captain Numirril
        ["Come back you scaly scallywags! You take what is rightfully Captain Za'ji's!"] = 22.3,
    },
    ["Captain Numirril"] = {
        ["I am Dreadsail, born of the sea. I cannot be defeated!"] = 16,
    },

-- Spindleclutch II
    ["Guardian Sud-Hareem"] = {
        -- Bloodspawn
        ["Over there! It's Mereel!"] = 23.8,
    },

-- The Cauldron
    ["Baron Zaudrus"] = {
        ["What you want is right here, Lyranth. Come take it."] = 12,
    },

-- The Dread Cellar
    ["Martus Tullius"] = {
        -- Magma Incarnate
        ["The Daedra are pouring their energy into that machine!"] = 9.5, -- Untested
    },

-- Wayrest Sewers II
    ["Master Pellingare"] = {
        ["Allene! Varaine! It's your father! I love you, and I want to talk to you!"] = 20.4,
    },

---------
-- Arenas

-- DSA
    ["Hiath the Battlemaster"] = {
        -- Arena 1 start
        ["We have new challengers! Will they survive the competition, or will their blood decorate the floor of our grand Arena?"] = {time = 20.0, displayFormat = "Portal spawns in "},
        -- Arena 2 start
        ["You dare to go on? This pleases my master. Let's hope you continue to please her and she grants you the strength to survive the coming battles."] = {time = 24.0, displayFormat = "Portal spawns in "},
        -- 3
        ["Every victory elevates you in the eyes of the master, mortals. But how will you fare in the marsh? Can you handle the mud and the bugs and the creatures intent on eating you once they defeat you?"] = {time = 27.1, displayFormat = "Portal spawns in "},
        -- 4
        ["I'm sure you're starting to wonder what's going on in here. You'll come to understand—provided you survive!"] = {time = 25.3, displayFormat = "Portal spawns in "},
        -- 5
        ["How puzzling! What could those strange tiles be used for? I guess you better figure it out quickly—if you don't want to die, of course!"] = {time = 22.1, displayFormat = "Portal spawns in "},
        -- 7
        ["And so your journey takes you into the depths of my master's domain. Her most-beloved worshipers reside here, including her favorite champions. Those who would gladly sacrifice themselves to become something … more."] = {time = 31.2, displayFormat = "Portal spawns in "},
        -- 9
        ["You must think you're really something. Arena after arena, you emerge victorious. But you are nothing. Nothing but lowly insects waiting to be stepped on."] = {time = 32.2, displayFormat = "Portal spawns in "},
    },
    ["Boethiah"] = {
        -- 6
        ["Now the real challenge begins, my honored contestants. My champion has been silenced so that I may congratulate you personally for making it this far. From this point on, you will be pushed to your limits."] = {time = 40.1, displayFormat = "Portal spawns in "},
        -- 8
        ["Your strength knows no bounds. Rarely have I seen a group that works so well together. The last time must have been, oh, those poor Mages Guild members I found in the Dwemer ruins years ago."] = {time = 36.0, displayFormat = "Portal spawns in "},
        -- 10
        ["And so the final challenge begins. Those who would represent me as champion now stand in this arena, deep within my realm. Only those who remain standing will receive my highest honor."] = 40.1,
    },

-----------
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

        -- German
        ["Girawell, K'Tora ruft Euch zum Gefecht!"] = 5.5,
        ["Erlaubt mir, Euch Riffhammer, den Fluch Ul'vor-Kus' vorzustellen!"] = 5.5,
        ["Dunkelsturm"] = 5.5,
        ["Spürt die Macht von Eejoba der Strahlenden!"] = 5.5,
        ["Gezeitenbruch"] = 5.5,
        ["K'Tora beschwört Vsskalvor, um diesen Geysir zu beschützen!"] = 5.5,
    },
}
