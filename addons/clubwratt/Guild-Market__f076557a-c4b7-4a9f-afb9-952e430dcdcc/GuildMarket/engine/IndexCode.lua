-- IndexCode: written by tools/manifest, never by hand (tools/check fails while it is not what tools/manifest writes).
-- DIGEST stands for the code the records kept of every item rest on (engine/Index and all it uses, and what hands a
-- function to them). It is a word of the recipe they are made by (engine/Index): a release with another DIGEST works
-- every item out anew once, under the same one the records stand. A change to that code moves it, unless whoever made it
-- says that the numbers are the same: `tools/manifest --same "what moved"`, refused where the test worlds' numbers differ.
-- The rule and what the worlds do not see: tools/py/check_manifest.py; the record: tools/stamp.json.
local GM = GuildMarket

GM.IndexCode = { DIGEST = "71ff151e7e9c" }
