Version 0.9.26
-------------
Filter changes reset the expanded page. Combined-source checks are simplified, and multi-part global notes retain their full detail view.

Version 0.9.25
-------------
Long source notes are paged so the evidence remains accessible. Combined notes
keep their separate routes. Source aliases and West Weald folio details are
handled consistently. TTC remains set to EU PC.

Version 0.9.24
-------------
Each plan has a TTC button. It opens the EU PC Tamriel Trade Centre sales search in your browser with the plan name filled in. ESO may ask for permission to open the link. Results depend on TTC listings.

Version 0.9.23
-------------
Forum and YouTube URLs are no longer presented as plan sources. Unverified guidance is excluded from farming filters and counted as uncovered. Google opens a search when no direct source link is available. Selected plans now link to their individual ESO-Hub entries.

Version 0.9.22
-------------
The plan window can also be closed with Escape. The toggle icon remains visible.

Version 0.9.21
-------------
Click + to expand a plan and - to collapse it. Hover over the plan name to
see its in-game item tooltip. The name is an item link.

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

Furnishing Plan Hunter 0.9.26-alpha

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
6. Click + or the source summary to expand a plan. Click - or the summary to
   collapse it. Hover over the plan name for its tooltip. Use Prev and Next
   for long source notes. Source opens the reference, Google searches when
   there is no direct reference, and TTC opens the EU PC trading search.
7. Click "Only plans without source" to filter the catalogue down to plans
   without a verified source. The plan-type counts update to match this view.
8. Use the Source drop-down to focus on plans from vendors, areas, events,
   Antiquities, dungeons, other sources, or plans without a verified source.
   A plan with more than one known acquisition route may appear in multiple
   source filters, so source-family counts can overlap. "Areas" groups zone-based
   sources; the exact location is shown in the expanded source details.
9. Use the three drop-down menus to choose a plan type, source family, and
   farm method. Zone names remain visible in each plan's expanded source details.
10. Farm methods include Containers, Pickpocket, World Boss, Delve Daily,
    Dungeon/Delve, Monsters, or Other methods. These categories are based on
    the documented source text, can overlap, and may not identify every
    possible route.
11. The source badge distinguishes a plan-specific note, UESP listing, folio
    contents, and general style-group guidance. This shows how specific the
    source note is; it does not guarantee a drop. Expand a plan for the full
    source and evidence details.

Source coverage in this version
-------------------------------
The addon matches actual furnishing plan names against source notes from the UESP
Furnishing Plans list (Update 51.2). It includes notes for 2,150 furnishing names,
with exact document, folio, vendor-sale, and direct-purchase details where UESP
records them. When a plan comes from a Furnisher's Document or Folio, the expanded
source also shows its voucher price and required achievement from UESP's document
list. Curated plan sources and supported style-level sources fill additional gaps.
Version 0.9.15 added a zone filter and source-basis labels. Version 0.9.17 removes
the zone filter because the source data did not support reliable zone counts. Zone
names remain visible in expanded source details. Source-basis labels identify
whether a note is plan-specific, from the UESP list, from folio contents, or
general style-group guidance.

Version 0.9.19 fixes malformed plan names and document references, sorts the
missing-source list by plan type, and unregisters the activation event once
LibCharacterKnowledge is ready. Duplicate style rules were removed. The three
Hakoshae Banner plans now have individual Elsweyr source notes.

Version 0.9.18 shows Where and How summaries for sources with explicit locations
and methods. Expand a row for the full note, requirements and evidence. Sources
with multiple routes retain their original wording.

Version 0.9.17 keeps the source and farm-method filters, removes zone filtering,
and widens the remaining menus.

Version 0.9.16 removes the hover tooltip and its dark box. It also fixes a click
error by using ESO's built-in movable-control behavior for dragging the medallion.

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
