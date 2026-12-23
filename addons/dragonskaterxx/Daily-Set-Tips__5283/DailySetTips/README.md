# Daily Set Tips

Shows which item sets and motif chapters a daily quest can reward, and which ones you have (green) and still need (red).

- **Pollox's Daily Quest Tracker:** point at a quest or quest group in the list.
- **In the world:** look at a daily quest giver or job board. Next to the name it says what kind of daily you get there, like "World Boss Daily". `/dailysets npc` turns this on or off.
- `/dailysets check` lists every quest giver with the sets and motifs the addon expects.

## What it needs

**LibItemSets**. It is included in **Item Set Browser** and must be enabled in the addon list.

Optional: **Pollox's Daily Quest Tracker** for the tooltips in its list (it needs LibAddonMenu). Without it the quest giver panel still works.

## How it knows the sets

Zone dailies reward the overland sets of the zone the quest giver stands in. `Quests.lua` lists the quests with their giver and zone, LibItemSets knows the sets of each zone, and the game knows what you have collected. The addon also remembers what your own reward boxes contained and adds that to the tooltip.

## Adding new content

1. `Quests.lua`: one line per new quest giver, with the zone and quest ids. Add the name to `givers/en.lua`.
2. `Motifs.lua`: the motif, and which giver has it.
3. `Kinds.lua`: the kind of daily, shown next to the giver's name.

## Motifs

Set collections are shared by your account, but motifs are not: the tooltip shows what the character you are playing knows. `Motifs.lua` lists which daily has which motif. "Possible" means the sources do not agree, or that it depends on which board you took the quest from. A chapter is always a chance, not a guarantee.

Idea by SilverjetPlane on the ESOUI forums.

The quest data comes from **LibQuestData** by Sharlikran and contributors (SnowmanDK, CaptainBlagbird). See `LICENSE-LibQuestData.txt`.
