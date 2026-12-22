-- IndexCode: written by tools/manifest, never by hand (tools/check fails while it is not what tools/manifest writes).
-- DIGEST stands for the code the prices kept across a UI load rest on (engine/IndexKept and all it uses, and what hands
-- a function to them). engine/IndexKept writes it into the trust of its copy: a release with another DIGEST works every
-- kept price out anew once, one with the same trusts them. A change to that code moves it, unless whoever made it says
-- that the numbers are the same: `tools/manifest --same "what moved"`, refused where the test worlds' numbers differ.
-- The rule and what the worlds do not see: tools/py/check_manifest.py; the record: tools/stamp.json.
local GM = GuildMarket

GM.IndexCode = { DIGEST = "6ac988ee404d" }
