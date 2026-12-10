AI-assisted development
-----------------------
This add-on was developed with AI assistance, including code generation. The author has tested it in ESO but has not independently audited every part of the code.

Source data attribution
----------------------
Parts of the furnishing-plan acquisition data are adapted from UESP's Online:Furnishing Plans (all plans), Update 51.2:
https://en.uesp.net/wiki/Online:Furnishing_Plans/all
UESP content is licensed under the Creative Commons Attribution-ShareAlike 2.5 License (CC BY-SA 2.5):
https://creativecommons.org/licenses/by-sa/2.5/
The UESP-derived plan data in PlanSources.lua is redistributed under CC BY-SA 2.5. This notice applies to the UESP-derived data only; other source notes cite their references in the add-on.

Furnishing Plan Hunter 0.9.14-alpha

What it does
------------
Shows furnishing plans that one selected crafter has not learned. Learned plans are filtered out. Entries can be filtered by plan type and source family, and the same database can serve different players by selecting a different crafter.

Install
-------
1. Install LibCharacterKnowledge, LibFurnitureCatalogue, and LibAddonMenu-2.0.
2. Copy the FurnishingPlanHunter folder into your ESO AddOns folder.
3. In game, open Settings > Add-ons > Furnishing Plan Hunter and choose a crafter.
4. Click the movable laurel medallion on screen or type /fph in chat to open
   or close the list. Drag the medallion to reposition it. Use the scrollbar to
   move through the plans.
5. Use "Coverage audit: all plans" to display the full plan catalogue regardless
   of what the selected crafter knows. The source count shows how many plans
   have source data and how many still need it.
6. Click anywhere across a plan row to expand its full source text and evidence
   reference. Click the row again to collapse it. For a plan without a source, use Google.
7. Click "Only plans without source" to filter the catalogue down to plans
   without a verified source. The plan-type counts update to match this view.
8. Use the Source drop-down to focus on plans from vendors, areas, events,
   Antiquities, dungeons, other sources, or plans without a verified source.
   A plan with more than one known acquisition route may appear in multiple
   source filters, so source-family counts can overlap. "Areas" groups zone-based
   sources; the exact location is shown in the expanded source details.
9. Use the three drop-down menus to choose a plan type, source family, and farm
   method. Farm methods include Containers, Pickpocket, World Boss, Delve Daily,
   Dungeon/Delve, Monsters, or Other methods. These categories are based on the
   documented source text, can overlap, and may not identify every possible
   route. Expand a plan to read its exact notes.

Source coverage in this version
-------------------------------
The addon matches actual furnishing plan names against source notes from the UESP
Furnishing Plans list (Update 51.2). It includes notes for 2,150 furnishing names,
with exact document, folio, vendor-sale, and direct-purchase details where UESP
records them. When a plan comes from a Furnisher's Document or Folio, the expanded
source also shows its voucher price and required achievement from UESP's document
list. Curated plan sources and supported style-level sources fill additional gaps.
Version 0.9.14 puts click and drag handling on the medallion window itself. Click
it to toggle the list or drag it to a new position; its position is saved.

Version 0.9.13 replaces the text toggle with a laurel medallion around an ESO
scroll icon.

Version 0.9.12 groups the plan-type, source-family, and farm-method filters into
three drop-down menus. The plan list uses larger text for its entries and source
details, and the screen toggle has a larger gold-trimmed badge.

Version 0.9.11 adds farm-route filters for containers, pickpocketing, World Boss
rewards, Delve Daily rewards, dungeons/delves, monsters, and other documented
methods. Route filters combine with the existing plan-type and source-family
filters. Counts can overlap because a plan may list more than one method.

Version 0.9.10 keeps the experimental map marker removed and moves the small
FPH toggle to a high-priority, dark-backed screen button at the upper-left edge.
Click it to show or hide the plan list. Source filters and all plan-source data
remain available.

Version 0.9.1 added filters for source families: vendors, areas, events, Antiquities,
dungeons, other sources, and plans without a verified source. Source routes are
classified separately, so a zone name in a vendor document does not count as an
area farming source. The same plan can appear in multiple source filters when it
has multiple acquisition routes.

This version adds plan-ID source mappings for 34 furnishing-document and folio entries
whose plan names did not match reliably, plus the specific Antiquity bonus route for
16 Ayleid plans. Document and folio contents were cross-checked against Furnishing
Recipe Collector v1.4.9 by tomstock, which credits UESP for parts of its source data;
no code from that add-on is included. The Ayleid route is sourced to ESO-Hub's Update
44 notes. Some remaining plans still have no reliable source and remain uncovered.
Rows without a dependable source remain marked as uncovered; the addon does not
infer a plan source from the finished furnishing. Click a plan row to expand its
full source text and evidence reference.
The list includes plan items only. It does not list the furniture produced by a plan.
