--** ESO Font Explorer v0.0.9 alpha **-- 
--** ::TODO:: **--
-- Add more Textures. Only add full in-game .dds paths

local EFE = ESOFontExplorer
EFE.backgrounds = {
	{
		id = "default",
		name = "Default",
		kind = "default",
	},
	{
		id = "none",
		name = "NO Texture",
		kind = "none",
	},
--[[	
	-- ::TODO::  Add ESO's Color Picker for Solid BG Colors
	{
		id = "black",
		name = "Black",
		kind = "solid",
		color = {0, 0, 0, 1},
	},
	{
		id = "white",
		name = "White",
		kind = "solid",
		color = {1, 1, 1, 1},
	},
	{
		id = "grey",
		name = "Grey",
		kind = "solid",
		color = {0.5, 0.5, 0.5, 1},
	},
	{
		id = "green",
		name = "Green",
		kind = "solid",
		color = {0, 0.35, 0, 1},
	},
	{
		id = "blue",
		name = "Blue",
		kind = "solid",
		color = {0, 0.2, 0.55, 1},
	},
	{
		id = "yellow",
		name = "Yellow",
		kind = "solid",
		color = {1, 0.85, 0, 1},
	},
	{
		id = "brown",
		name = "Brown",
		kind = "solid",
		color = {0.35, 0.18, 0.07, 1},
	}, ]]--
	{
		id = "map_paper",
		name = "Map Paper",
		kind = "texture",
		texture = "EsoUI/Art/WorldMap/worldmap_map_background_512tile.dds",
		tileSize = 512,
	},
	{
		id = "yellowed_paper",
		name = "Yellowed Paper",
		kind = "texture",
		texture = "/esoui/art/lorelibrary/lorelibrary_paperbook.dds",
		coords = {0, 1, 0.10, 0.85},
	},
	{
		id = "letter",
		name = "Letter",
		kind = "texture",
		texture = "/esoui/art/lorelibrary/lorelibrary_letter.dds",
		coords = {0, 1, 0.10, 0.85},
	},
	{
		id = "scroll",
		name = "Scroll",
		kind = "texture",
		texture = "/esoui/art/lorelibrary/lorelibrary_scroll.dds",
		coords = {0, 1, 0.10, 0.85},
	},
	{
		id = "animal_skin",
		name = "Animal Skin",
		kind = "texture",
		texture = "/esoui/art/lorelibrary/lorelibrary_skinbook.dds",
		coords = {0, 1, 0.10, 0.85},
	},
	{
		id = "rubbing_paper",
		name = "Rubbing Paper",
		kind = "texture",
		texture = "/esoui/art/lorelibrary/lorelibrary_rubbingbook.dds",
		coords = {0, 1, 0.10, 0.85},
	},
	{
		id = "bloody_paper",
		name = "Bloody Paper",
		kind = "texture",
		texture = "/esoui/art/lorelibrary/lorelibrary_paperbookbloody.dds",
		coords = {0, 1, 0.10, 0.85},
	},
	{
		id = "elven_scroll",
		name = "Elven Scroll",
		kind = "texture",
		texture = "/esoui/art/lorelibrary/lorelibrary_riteofpropagation.dds",
		coords = {0, 1, 0.10, 0.85},
	},
	{
		id = "metal_tablet",
		name = "Metal Tablet",
		kind = "texture",
		texture = "/esoui/art/lorelibrary/lorelibrary_dwemerpage.dds",
		coords = {0, 1, 0.10, 0.85},
	},
	{
		id = "note",
		name = "Note",
		kind = "texture",
		texture = "/esoui/art/lorelibrary/lorelibrary_note.dds",
		coords = {0, 1, 0.10, 0.85},
	},
	{
		id = "stone_tablet",
		name = "Stone Tablet",
		kind = "texture",
		texture = "/esoui/art/lorelibrary/lorelibrary_stonetablet.dds",
		--coords = {0, 1, 0.10, 0.80},
		coords = {0, 1, 0.10, 0.85},
	},
	{
		id = "tribute_tile",
		name = "Tribute Mechanic",
		kind = "texture",
		texture = "EsoUI/Art/Tribute/tributeMechanicTileBackdrop.dds",
	},
	{
		id = "tribute_progress",
		name = "Tribute Progress",
		kind = "texture",
		texture = "EsoUI/Art/Tribute/tributeEndOfGame_progressionBackdrop.dds",
	},
	{
		id = "tome",
		name = "Tamriel Tome",
		kind = "texture",
		texture = "EsoUI/Art/TamrielTomes/upgrade_tome_bg.dds",
		coords = {0.065, 0.935, 0.065, 0.935},		
	},
	{
		id = "market",
		name = "Market Panel",
		kind = "texture",
		texture = "EsoUI/Art/Market/Keyboard/market_callout_background_center.dds",
		--coords = {0, 1, 0.10, 0.80},
		coords = {0, 1, 0.10, 0.85},
	},
		{
		id = "returning",
		name = "Returning Player",
		kind = "texture",
		texture = "EsoUI/Art/ReturningPlayer/IntroBackground.dds",
	},
}




--[[

/esoui/art/buttons/switch_disabled.dds

/esoui/art/guild/tabicon_history_disabled.dds
/esoui/art/guild/tabicon_history_down.dds
/esoui/art/guild/tabicon_history_over.dds
/esoui/art/guild/tabicon_history_up.dds

/esoui/art/housing/gamepad/gp_toolicon_rotate_x.dds

/esoui/art/buttons/switch_disabled.dds
/esoui/art/buttons/switch_down.dds
/esoui/art/buttons/switch_up.dds

/esoui/art/help/help_tabicon_feedback_up.dds
/esoui/art/help/help_tabicon_feedback_down.dds
/esoui/art/help/help_tabicon_feedback_over.dds

]]--

