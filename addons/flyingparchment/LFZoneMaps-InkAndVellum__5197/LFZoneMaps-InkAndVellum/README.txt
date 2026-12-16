LFZoneMaps-InkAndVellum
by flyingparchment

## Disclosure

This addon was written by an LLM.  (Review and testing was done by a human.)

## Installation

Install it from Minion (recommended).  Or, download the ZIP file, extract it,
and copy the addon folder to your ESO AddOns folder.

Required dependency: LibAddonMenu-2.0
(https://www.esoui.com/downloads/info7-LibAddonMenu.html).

After installing or updating the addon, completely restart the game.
Don't use /reloadui; it sometimes doesn't load updated textures properly.

## Description

Replace ESO's zone maps with new maps drawn in a fantasy-inspired "ink and
vellum" style.  Terrain elevation is shown with cross-hatched detail and a
subtle ink wash.

The new maps have POI labels shown on the map.  This may be a spoiler if you
haven't explored a zone yet; if you don't want these, you can turn them off
in the addon settings.

Due to ESOUI file size limits, this addon only includes the zone maps; if you
want settlement maps (towns, etc.) drawn in the same style, also install
LFSettlementMaps-InkAndVellum [1].  I highly recommend installing both addons
together; this is how they're meant to be used.  But you can install just one
of them if you prefer, everything will work fine.

[1] https://www.esoui.com/downloads/info5198-LFSettlementMaps-InkAndVellum.html

## Credits and license

* The addon's Lua code is licensed under the zero-clause BSD license (see
  below).

* The heightmap data used to draw the terrain relief for each zone, including
  the zone shapes and the water masks, was extracted mechanically from ESO's
  game data files.  The design of the zones remains ZeniMax's intellectual
  property and is not covered under the 0BSD license.

* Some POI data, particularly the minor POIs, is from UESP's game map
  (https://gamemap.uesp.net/eso/?world=tamriel).

* The rendered map title and water labels, as well as the POI labels, are set
  in IM Fell English [2] by Igino Marini.  This font is bundled with the addon
  and is licensed under the SIL Open Font License, version 1.1 [3].

  [2] https://fonts.google.com/specimen/IM+Fell+English?preview.script=Latn
  [3] https://openfontlicense.org/open-font-license-official-text/

* ESOData [4] by exyorha and UESP's EsoExtractData [5] served as a reference
  for how to read the game data files.

  [4] https://github.com/exyorha/ESOData
  [5] https://www.esoui.com/downloads/info1258-EsoExtractData.html

* Data from Destinations[6] was used to find the numeric identifiers for
  localised POI names.

  [6] https://www.esoui.com/downloads/info667-Destinations.html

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
