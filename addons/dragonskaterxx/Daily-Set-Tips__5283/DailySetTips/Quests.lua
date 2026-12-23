-- The daily quests this addon knows: who hands them out, and in which zone.
--
-- Taken from LibQuestData by Sharlikran and contributors, with a few additions
-- and corrections. See LICENSE-LibQuestData.txt.
--
-- One line per quest giver: giver id, zone id, then the quest ids. The ids of
-- the givers are LibQuestData's; their names are in the givers folder. Giver 0
-- means unknown. Zone 0 means a guild daily that is the same in every guild hall.
DailySetTips.DAILIES = {
	{ 80004, 0, 5733, 5734, 5735, 5737, 5738, 5739, 5744, 5745, 5778, 5779, 5798, 5800, 5802, 5808, 5853 }, -- Bolgrul, every guild hall
	{ 80010, 0, 5784, 5785, 5786, 5787, 5788, 5789, 5790, 5791, 5792, 5793, 5794, 5795, 5796, 5797, 5833 }, -- Cardea Gallus, every guild hall
	{ 80011, 0, 5814, 5816, 5818, 5819, 5820, 5822, 5823, 5824, 5825, 5826, 5827, 5828, 5829, 5830, 5831 }, -- Alvur Baren, every guild hall
	{ 500107, 0, 5584, 5609, 5610, 5638, 5639, 5640, 5641, 5642, 5643, 5644, 5645, 5646, 5647 }, -- Tip Board, every guild hall
	{ 500002, 3, 7496, 7497, 7498, 7499 }, -- Reacquisition Board, Glenumbra
	{ 100115, 117, 6255, 6256, 6257, 6260, 6261, 6263 }, -- Jee-Lar, Shadowfen
	{ 0, 383, 6329, 6343, 6344, 6346 }, -- unknown, Grahtwood
	{ 100097, 383, 6318, 6341, 6342, 6345, 6347 }, -- Zahari, Grahtwood
	{ 67018, 684, 5518, 5519, 5521, 5522, 5523, 5524 }, -- Arzorag, Wrothgar
	{ 67019, 684, 5504, 5505, 5507, 5509, 5514, 5515 }, -- Guruzug, Wrothgar
	{ 95040, 726, 6286, 6287, 6288, 6289, 6290 }, -- Tuwul, Murkmire
	{ 100132, 726, 6247, 6248, 6253, 6264, 6267, 6268 }, -- Varo Hosidias, Murkmire
	{ 100151, 726, 6233, 6234, 6235, 6236, 6237, 6238 }, -- Bolu, Murkmire
	{ 500001, 816, 5536, 5572, 5573, 5575, 5577 }, -- Heist Board, Hew's Bane
	{ 500002, 816, 5586, 5587, 5588, 5589 }, -- Reacquisition Board, Hew's Bane
	{ 67843, 823, 5529, 5713, 5714, 5718, 5719, 5720, 5724, 5725, 5726 }, -- Speaker Terenus, The Gold Coast
	{ 500118, 823, 5603, 5604, 5605, 5606 }, -- Bounty Board, The Gold Coast
	{ 80005, 849, 5865, 5866, 5904, 5906, 5916, 5918 }, -- Beleru Omoril, Vvardenfell
	{ 200033, 849, 5915, 5934, 5956, 5958, 5961, 5962 }, -- Traylan Omoril, Vvardenfell
	{ 200042, 849, 5924, 5925, 5926, 5927, 5928, 5929, 5930 }, -- Numani-Rasi, Vvardenfell
	{ 200043, 849, 5907, 5908, 5909, 5910, 5911, 5912, 5913 }, -- Huntmaster Sorim-Nakar, Vvardenfell
	{ 54049, 888, 5750 }, -- Greban, Craglorn
	{ 54410, 888, 5751 }, -- Fada at-Glina, Craglorn
	{ 54580, 888, 5749 }, -- Ibrula, Craglorn
	{ 55221, 888, 5754 }, -- Ralai, Craglorn
	{ 55270, 888, 5755 }, -- Fights-With-Tail, Craglorn
	{ 55351, 888, 5756 }, -- Sara Benele, Craglorn
	{ 55378, 888, 5762 }, -- Nhalan, Craglorn
	{ 56501, 888, 5764 }, -- Safa al-Satakalaam, Craglorn
	{ 56503, 888, 5765 }, -- Scattered-Leaves, Craglorn
	{ 56504, 888, 5766 }, -- Lashburr Tooth-Breaker, Craglorn
	{ 57577, 888, 5767 }, -- Nendirume, Craglorn
	{ 58495, 888, 5770 }, -- Crusader Dalamar, Craglorn
	{ 58640, 888, 5772 }, -- Mederic Vyger, Craglorn
	{ 500041, 888, 5777 }, -- The Gray Passage, Craglorn
	{ 92011, 980, 6024, 6070, 6071, 6072, 6106, 6107 }, -- Bursar of Tributes, The Clockwork City
	{ 92012, 980, 6073, 6079, 6080, 6081, 6088, 6089 }, -- Novice Holli, The Clockwork City
	{ 100041, 980, 6037, 6038, 6039, 6040, 6041, 6042 }, -- Razgurug, The Clockwork City
	{ 100045, 980, 6076, 6077 }, -- Clockwork Facilitator, The Clockwork City
	{ 100112, 1011, 6166, 6202 }, -- Battlereeve Tanerline, Summerset
	{ 100120, 1011, 6082, 6083, 6084, 6085, 6086, 6087 }, -- Justiciar Farowel, Summerset
	{ 100123, 1011, 6152, 6156, 6157, 6158, 6159, 6160 }, -- Justiciar Tanorian, Summerset
	{ 81000, 1086, 6356, 6359, 6360, 6361, 6362, 6363 }, -- Nisuzi, Northern Elsweyr
	{ 100111, 1086, 6377, 6378, 6379, 6380, 6381, 6382 }, -- Ri'hirr, Northern Elsweyr
	{ 100112, 1086, 6357, 6384 }, -- Battlereeve Tanerline, Northern Elsweyr
	{ 0, 1133, 6444 }, -- unknown, Southern Elsweyr
	{ 81007, 1133, 6376, 6421, 6422, 6423, 6424, 6425 }, -- Bruccius Baenius, Southern Elsweyr
	{ 81011, 1133, 6434, 6435 }, -- Chizbari the Chipper, Southern Elsweyr
	{ 100034, 1133, 6419, 6431, 6432, 6436, 6437, 6438 }, -- Guybert Flaubert, Southern Elsweyr
	{ 100114, 1133, 6405, 6406, 6428, 6429, 6430, 6433 }, -- Dirge Truptor, Southern Elsweyr
	{ 200004, 1160, 6512, 6528 }, -- Swordthane Jylta, Western Skyrim
	{ 200006, 1160, 6509, 6517, 6518, 6519, 6526, 6527 }, -- Hidaver, Western Skyrim
	{ 200007, 1160, 6493, 6494, 6495, 6520, 6523, 6524 }, -- Tinzen, Western Skyrim
	{ 90014, 1207, 6556, 6581, 6582, 6583, 6584, 6585 }, -- Gwenyfe, The Reach
	{ 90015, 1207, 6557, 6567, 6569, 6571, 6572, 6573 }, -- Bralthahawn, The Reach
	{ 90016, 1207, 6558, 6559 }, -- Nelldena, The Reach
	{ 90019, 1207, 6600, 6601, 6602, 6603, 6604, 6605, 6606 }, -- Ardanir, The Reach
	{ 95004, 1261, 6644, 6665, 6668, 6673, 6674, 6675 }, -- Deetum-Jas, Blackwood
	{ 95006, 1261, 6645, 6649, 6650, 6651, 6652, 6653 }, -- Britta Silanus, Blackwood
	{ 100192, 1286, 6716, 6717, 6718, 6719, 6720, 6721 }, -- Vaveli Indavel, The Deadlands
	{ 100193, 1286, 6710, 6711, 6712, 6713, 6714, 6715 }, -- Luna Beriel, The Deadlands
	{ 100260, 1318, 6805, 6809, 6815, 6818, 6825, 6826 }, -- Wayllod, High Isle
	{ 100261, 1318, 6812, 6813 }, -- Druid Peeska, High Isle
	{ 100262, 1318, 6803, 6807, 6808, 6816, 6821, 6822 }, -- Parisse Plouff, High Isle
	{ 100274, 1383, 6883, 6884, 6885, 6886, 6887, 6888 }, -- Juline Courcelles, Galen
	{ 240003, 1383, 6878, 6881, 6889, 6890, 6891, 6892 }, -- Druid Gastoc, Galen
	{ 240004, 1383, 6901 }, -- Druid Aishabeh, Galen
	{ 210001, 1414, 7013, 7056, 7057, 7058 }, -- Ordinator Tandasea, Telvanni Peninsula
	{ 210003, 1414, 7033, 7034, 7035, 7036, 7037, 7038 }, -- Ordinator Tilena, Telvanni Peninsula
	{ 210005, 1414, 7039, 7040, 7041, 7042, 7043, 7044 }, -- Ordinator Nelyn, Telvanni Peninsula
	{ 240018, 1443, 7110, 7182 }, -- Legionary Jaida, West Weald
	{ 240019, 1443, 7108, 7111, 7112, 7113, 7114, 7115 }, -- Commandant Salerius, West Weald
	{ 240020, 1443, 7109, 7116, 7117, 7118, 7119, 7120 }, -- Lieutenant Agrance, West Weald
	{ 230000, 1502, 7264, 7265, 7266, 7270, 7271, 7272 }, -- Morlia, Solstice
	{ 230010, 1502, 7261, 7262, 7263, 7267, 7268, 7269 }, -- Lector Volonaro, Solstice
	{ 250001, 1502, 7471 }, -- General Zasimba, Solstice
}
