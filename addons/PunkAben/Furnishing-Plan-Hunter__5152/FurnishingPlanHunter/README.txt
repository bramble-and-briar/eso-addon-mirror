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

Furnishing Plan Hunter 0.8.2-alpha

What it does
------------
Shows furnishing plans that one selected crafter has not learned. Learned plans are filtered out. Entries are grouped by plan type, and the same database can serve different players by selecting a different crafter.

Install
-------
1. Install LibCharacterKnowledge, LibFurnitureCatalogue, and LibAddonMenu-2.0.
2. Copy the FurnishingPlanHunter folder into your ESO AddOns folder.
3. In game, open Settings > Add-ons > Furnishing Plan Hunter and choose a crafter.
4. Open the list with /fph. Use the scrollbar to move through the plans.
5. Use "Coverage audit: all plans" to display the full plan catalogue regardless
   of what the selected crafter knows. The source count shows how many plans
   have source data and how many still need it.
6. Click anywhere across a plan row to expand its full source text and evidence
   reference. Click the row again to collapse it. For a plan without a source, use Google.
7. Click "Only plans without source" to filter the catalogue down to plans
   without a verified source. The plan-type counts update to match this view.

Source coverage in this version
-------------------------------
The addon matches actual furnishing plan names against source notes from the UESP
Furnishing Plans list (Update 51.2). It includes notes for 2,150 furnishing names,
with exact document, folio, vendor-sale, and direct-purchase details where UESP
records them. When a plan comes from a Furnisher's Document or Folio, the expanded
source also shows its voucher price and required achievement from UESP's document
list. Curated plan sources and supported style-level sources fill additional gaps.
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
