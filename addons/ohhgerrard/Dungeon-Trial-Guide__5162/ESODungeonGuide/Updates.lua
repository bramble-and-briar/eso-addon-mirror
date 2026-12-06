local G=ESODungeonGuide
function G.ApplyContentUpdate(patches)
    -- The companion emits data literals after strict JSON validation; no remote code runs.
    for _,patch in ipairs(patches) do
        for _,inst in ipairs(G.catalog) do
            if inst.id==patch.instance then
                for _,e in ipairs(inst.encounters) do
                    if e.id==patch.encounter then
                        for key,value in pairs(patch.guide) do e[key]=value end
                        inst.status="partial" -- Never infer whole-instance coverage from a patch.
                    end
                end
            end
        end
    end
end
