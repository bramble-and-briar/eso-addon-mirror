LFTamrielMap-InkAndVellum
by flyingparchment

## Disclosure

This addon was written by an LLM.  (Review and testing was done by a human.)

## Installation

Install it from Minion (recommended).  Or, download the ZIP file, extract it,
and copy the addon folder to your ESO AddOns folder.

After installing or updating the addon, completely restart the game.
Don't use /reloadui; it sometimes doesn't load updated textures properly.

## Description

Replace ESO's in-game Tamriel map with a new map showing accurate terrain
relief, using an "Ink and Vellum" style with crosshatching used to show
elevation.  Also replaces the zone labels on the map, and labels the oceans.

The terrain relief is generated from in-game heightmap data, meaning what you
see on the map matches what you see in-game.  The only exception is Cyrodiil:
the in-game map is a completely different shape than what's drawn on the world
map, so the missing areas are filled in with plausible-looking fake relief
data.

## Credits and license

* The addon's Lua code is licensed under the zero-clause BSD license (see
  below).

* The idea of replacing the map was inspired by Votan's Tamriel Map [0], which
  is also excellent if you want a nicer world map but don't like my one.
  [0] https://www.esoui.com/downloads/info2672-VotansTamrielMap.html

* The heightmap data used to draw the terrain relief for each zone, including
  the zone shapes and the water masks, was extracted mechanically from ESO's
  game data files.  The design of the zones remains ZeniMax's intellectual
  property and is not covered under the 0BSD license.

* The rendered map title and water labels, as well as the zone labels, are set
  in IM Fell English [2] by Igino Marini.  This font is bundled with the addon
  and is licensed under the SIL Open Font License, version 1.1 [3].

  [2] https://fonts.google.com/specimen/IM+Fell+English?preview.script=Latn
  [3] https://openfontlicense.org/open-font-license-official-text/

* ESOData [4] by exyorha and UESP's EsoExtractData [5] served as a reference
  for how to read the game data files.
  [4] https://github.com/exyorha/ESOData
  [5] https://www.esoui.com/downloads/info1258-EsoExtractData.html

Zero-clause BSD license:

Permission to use, copy, modify, and/or distribute this software for any
purpose with or without fee is hereby granted.

THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

ZeniMax addon disclaimer:

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media
Inc. or its affiliates.  The Elder Scrolls® and related logos are registered
trademarks or trademarks of ZeniMax Media Inc. in the United States and/or
other countries.  All rights reserved.
