-- Dialogue timing data adapted from CrutchAlerts 2.30.0 (Kyzeragon).
local sam = JHUI_Samurai
sam.crutchBossLinesDE = {
-- CR
    ["Z'Maja^F"] = {
        ["Ich lasse mich nicht besiegen! Ich werde dieses Amulett zerschlagen, wenn es sein muss."] = 14.4,

        -- These are unfortunately also idle voice lines, so to work around this, only display them once ("singleZoneId") in an instance
        ["Ihr wagt es, die Macht der Seekrecken herauszufordern? Das wird Euer letzter Fehler sein."] = {time = 7.5, singleZoneId = 1051},
        ["Ihr wagt es, gegen die Finsternis selbst zu kämpfen? Töricht."] = {time = 7.5, singleZoneId = 1051},
        ["Die Dunkelheit wird auf Sommersend regieren!"] = {time = 7.5, singleZoneId = 1051},
        ["Wolkenruh ist schon gefallen. Und das werdet Ihr auch."] = {time = 7.5, singleZoneId = 1051},
        ["Bald verbreiten sich meine Schatten über ganz Sommersend!"] = {time = 7.5, singleZoneId = 1051},
        ["Jetzt gehorchen die Schatten nur mir."] = {time = 7.5, singleZoneId = 1051},
        ["Meint Ihr wirklich, dass Ihr meinen Schatten standhalten könnt?"] = {time = 7.5, singleZoneId = 1051},
        ["Ich kann warten. Schließlich ist Euer aller Tod unausweichlich."] = {time = 7.5, singleZoneId = 1051},
    },

-- DSR
    ["Turlassil^M"] = {
        -- Lylanar and Turlassil
        ["Eher neue Herausforderer."] = 16.6,

        -- First
        ["Steht nicht auf, Ly. Das wird nur einen Augenblick dauern."] = 6.4,
        ["Ich übernehme die erste Runde, Ly."] = 6.4,
        ["Das war nur ein Vorgeschmack auf das, was kommt."] = 6.4,
        ["Für meinen Geschmack wirktet Ihr ein bisschen zu versessen darauf, unsere Hunde zu töten."] = 6.4,
        ["Das reicht. Gerade so."] = 6.4,

        -- Second to come down
        ["Ich will sie nicht besiegen, bevor Ihr ihnen nicht auch ein paar verpasst habt, Ly."] = 7.5,
        ["Nicht Eure beste Leistung, Ly. Lasst es mich vormachen."] = 7.5,

        -- Double: Ly second
        ["Wenn Ihr mit dem Schmollen fertig seid, Ly, wäre etwas Hilfe willkommen."] = 8,

        -- Double: Turli second
        ["Anscheinend hat mein Pech auf Euch abgefärbt, Ly."] = 8,
    },
    ["Lylanar^M"] = {
        -- First
        ["Seid Ihr jetzt aufgewärmt?"] = 6.4,
        ["Ich nehme die erste Runde."] = 6.4,
        ["Das war weiter, als es die Sklaven schaffen."] = 6.4,
        ["Jetzt beginnt der richtige Kampf."] = 6.4,
        ["Seht gut her, Turli. So wird's gemacht!"] = 6.4,

        -- Second to come down
        ["Ich will den ganzen Spaß nicht für mich allein. Turli, warum steigt Ihr nicht ein?"] = 7.5,
        ["Das war eine schwache Darbietung, Turli. Ich werde ihnen zeigen, was wahre Macht ist."] = 7.5,

        -- Double: Ly second
        ["Es sieht nicht so aus, als ob es Euch besser ergeht als mir, Turli."] = 8, -- [sic]

        -- Double: Turli second
        ["Kommt schon, Turli. Sichern wir uns den Sieg."] = 8,
    },
    ["Flottenkönigin Taleria^F"] = { -- this is NOT the same as CRUTCH_BHB_TIDEBORN_TALERIA!!!
        -- Taleria
        ["Ihr stürmt einfach in die Privatgemächer einer Dame. Dreist."] = 23.5,
    },

-- HoF
    ["Montagegeneral^m"] = {
        -- Triplets
        ["Kritische Kontamination auf dem Wertstoffhof. Ausschlachtung wird ausgesetzt. Massenreaktivierung eingeleitet."] = 10.2,
    },
    ["Divayth Fyr^M"] = {
        -- Pinnacle
        ["Interessant. Diese Maschinen haben sich alle zurückgesetzt. Das war nicht ich."] = 16.0,
        -- Assembly General
        ["Sieh an, sieh an. Das ist das zweitgrößte Konstrukt, das ich je gesehen habe. Im Moment aber inaktiv."] = 26.4,
    },

-- KA
    ["Fürst Falgravn^M"] = {
        ["Ihr wollt Euch mir stellen? Unheilvolle Macht lauert unter Euren Füßen. Und ich werde sie mir aneignen!"] = 9.7, -- could be a tick late
        ["Ihr wollt meine Macht sehen? Wohlan denn! Ich stürze Euch in die finsterste Finsternis!"] = 12.6,
        -- Torturers
        ["Nährt Euch, meine Lieblinge. Trinkt!"] = {time = 30, displayFormat = "Torturers in "},
        ["Kommt, Vieh! Zeit für die Schlachtung!"] = {time = 30, displayFormat = "Torturers in "},
        ["Seht nur: mein Bankett!"] = {time = 30, displayFormat = "Torturers in "},
        ["Geht, Kinder! Trinkt Euch voll!"] = {time = 30, displayFormat = "Torturers in "},
    },

-- LC
    ["Xoryn^M"] = {
        -- Count Ryelaz & Zilyesset
        ["Wie sie!"] = 17.6,
    },

-- MoL
    ["Mirarro^M"] = {
        -- Zhaj'hassa
        ["Nicht ... Eine ... Falle. Er kommt!"] = 16.8,
    },
    ["Kulan-dro^M"] = {
        -- Rakkhat
        ["Habt Ihr mich nicht gehört? Hatte ich mich nicht klar ausgedrückt? Ihr werdet zuhören, Sterbliche ... und wenn ich Euch dafür die Ohren abreißen und Namiiras Willen geradewegs in die aufgeknackten Schädel schreien muss!"] = 26.4,
    },

-- OC
    ["Skorkhif^M"] = {
        ["Obwohl ich doch der bin, der sie leiden ließ?"] = 13.4,
    },

-- RG
    ["Flammenheroldin Bahsei^F"] = {
        ["Die große Xalvakka hat sich an den Seelen gelabt, die wir Ihr angedient haben. Bald wird sie kommen!"] = 7.0, -- TODO: not sure if 7 or 8, both have happened...
    },

-- SE
    ["Exarchanikerin Yaseyla^F"] = {
        -- Exarchanic Yaseyla
        ["Eure Zauberei täuscht gute Leute. Sie bringt nichts als Schmerz, Untäter!"] = 7.9,
    },
    ["Erzzaubermeisterin Twelvane^F"] = {
        -- Archwizard Twelvane and Chimera
        ["Warum zögert Ihr noch, Vanton?"] = 6.8,
    },
    ["Hexenmeister Vanton^M"] = {
        -- 2nd boss - Gryphon
        ["Der Greif ist stark, aber Ihr könntet stärker sein."] = 6.5,
        ["Ihr habt den Greifen gezähmt. Er ist verwundbar."] = 6.5, -- Untested
        ["Geschafft? Ihr habt den Greifen erweckt?"] = 6.5, -- Untested
        -- 2nd boss - Wamasu
        ["Ihr habt die Macht des Wamasu?"] = 6.5, -- Untested
        ["Ihr habt den Wamasu besiegt. Bitte sterbt nicht."] = 6.5, -- Untested
        ["Die Macht des Wamasu kann sich gegen die Schimäre wenden!"] = 6.5, -- Untested
        -- 2nd boss - Lion
        ["Ihr habt das Haus des Löwen besiegt?"] = 6.5, -- Untested
        ["Habt Ihr das Feuer des Löwen?"] = 6.5, -- Untested
        -- Ansuul the Tormentor
        ["Wer seid Ihr? Gehört Ihr zu ihr? Sie tut mir weh."] = 13,
    },

-- SS
    ["Nahviintaas^M"] = {
        -- Nahviintaas
        ["Um die natürliche Ordnung wiederherzustellen. Das, was war und sein wird. Um sterbliche Fehler zu berichtigen."] = 22.2,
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
        ["Glückwunsch. Ihr habt die erste Prüfung bestanden."] = 15.1,
    },
    ["Bestienmeisterin^fd"] = {
        ["Da haben wir sie! Die Sieger des großen Gefechts!"] = {time = 41.2, displayFormat = "INCINERATION BEETLES!!! in "},
        ["Diese Herausforderer sind überraschend stark! Aber hier ist der wahre Grund, warum ihr gekommen seid!"] = 25.2, -- Stinger
        ["Was? Unmöglich? Wie konntet Ihr gewinnen?"] = 19.7, -- Troll King
    },

-- Castle Thorn
    ["Fürstin Dorn^F"] = {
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
    ["Trauernde^fdc"] = {
        ["Für sie verbargen wir ihn vor unseren Kameraden und begruben sie mit unseren Tränen. Hier werdet auch Ihr ertrinken."] = 11.1,
    } ,
    ["Tharayya^F"] = {
        -- King Narilmor
        ["Spürt Ihr das? Eine kühle Brise. Wir müssen uns einem Ausgang nähern!"] = 22.7,
    },

-- Earthen Root Enclave
    ["Druidin Laurel^F"] = {
        -- Archdruid Devyric
        ["Er tötet den Geist. Er hat den Samen. Haltet ihn auf. Bitte haltet ihn auf!"] = 11.2,
    },

-- Exiled Redoubt
    ["Cato Albus^M"] = {
        ["Wer wagt es, mich zu stören? Ich kann meinen Sohn ohne diese Tode nicht rächen!"] = 6.9,
    },
    ["Oberster Zauberer Vandorallen"] = {
        ["Niemand hält uns auf! Ihr habt keine Chance!"] = 4.3,
    },
    ["Lucilla Caprenia^F"] = {
        -- Squall of Retribution
        ["Cato! Es ist vorbei. Beendet diesen Wahnsinn!"] = 6.9,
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
    ["Orryn der Schwarze^M"] = {
        -- Cadaverous Bear
        ["Ihr seid noch hier? Wenn Ihr mein Werk bewundern müsst, lasst mich wenigstens mein bestes Fossil vorschicken."] = 10.9,
        -- Caluurion
        ["Caluurion. Seht zu, dass sich unsere ungebetenen Gäste auf einen langen Aufenthalt einrichten."] = 14.2,
        -- Ulfnor and Sabina
        ["Vieles von dem, was Ihr zerstört habt, ist leicht zu ersetzen, aber Caluurion ... Ein einzigartiges Exemplar. Er wird nie mehr der Gleiche sein."] = 17.5,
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
    ["Dagrund der Füllige^M"] = {
        ["Trollblut! Es muss hier irgendwo sein! Haltet die Augen offen."] = 18.2,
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
    ["Vykosa die Aufgestiegene^F"] = {
        -- Mylenne Moon-Caller
        ["Hatte man Vykosa nicht versprochen, sich um diese Sache zu kümmern? Muss sie denn alles selbst machen?"] = 14.7,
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
    ["Seuchenbrauer Mortieu^M"] = {
        ["Ich habe noch viel Forschungsarbeit vor mir. Ich freue mich, dass Ihr hier seid, um zu helfen!"] = 6.2,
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
    ["Hiath der Kampfmeister^m"] = {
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
