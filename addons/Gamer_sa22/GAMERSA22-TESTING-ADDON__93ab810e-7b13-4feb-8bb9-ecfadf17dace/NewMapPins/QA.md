## line 25

- [ ] <u>#default_filters_initial</u> I yeah these should just be the filters that are enabled when they 1st install it. the numbers are from way back feel free to change them to what you think should be on.

## line 49 - 82

- Q: <u>#skyshards_done_placeholder</u> `SKYSHARDS_DONE` can be commented as base game does it.
   - A: I left them for now to keep all sequence without missing values, will be remover after cleanup.
- Q: <u>#rearrange_pin_type_indices</u> if i want to rearrange the list like moving Portals from 27 to 17, would i just need to move the numbers down?
   - A: Yes, basically, you can rerrange them by changing indicies. In legacy they are ["magic numbers"](https://en.wikipedia.org/wiki/Magic_number_(programming)), so they are pretty hard to work with and you must memo allmeanings. Now they are defined constants with easy to understand names, you just need to keep indicies without repetitions. Can be improved, you can create separate function like `RegisterPinType` which will manage it, but it is kinda not necessary here.
- Q: <u>#add_new_pin_type</u> I assume adding is as easy as `local NEW_FILTER = 34`
   - A: Yes, and then fill `PinType[NEW_FILTER]` with `name`, `size`, ..., `getPins`.

## line 163

- [ ] <u>#skyshard_seen_texture</u> this can be the completed base game skyshard texture `"/esoui/art/mappinsskyshard_seen.dds"`

## line 174

- Q: <u>#skyshard_parent_map_fix</u> the dumb skyshard fix is due to maps not being linked if i'm on alterm(summerset mystical island) if i try to get the related skyshards for it it returns nil, i need to feed it summersets, so and in a delve they zoom out on map to get parent map.
   - A: OK, I saw pretty much different fixes like that, it need to be rechecked, I am almost sure I missed some of them already
- Q: <u>#skyshard_tooltip_legacy_fields</u> with 3 & 4 year thats left over from when we did the calculation for shakyshardID befrore adding it as 5, tho they are used for skyshard info on tooltip (name, description, related hint)
   - A: I left it untouched until I will try to reformat data, skyshardId should be enouth, but I can say for sure from the top of my head

## line 189

- [ ] <u>#pintypes_skyshards_done_comment</u> `PinTypes[SKYSHARDS_DONE]` can be commented

## line 440

- Q: <u>#localization_move</u> yeah that need to be moved to lang files agreed
   - A: This is not used now at all, there should be better way to do the same, have not touched details like that so far.

## line 474

- Q: <u>#poi_map_info_outside_map</u> yeah thinking about it it shouldn't mater , think it was a check to see if they are on the map.
   - A: `GetPOIMapInfo` can sometimes return pins outside of the map, but actually, if there will be some, you will not notice them anyway :D.

## line 494

- Q: <u>#getpins_nil_hides_checkbox</u> if a map has no achievements will it return nil? then line 496 will pop a warning?
   - A: Warning comment is not very relevant, there are many maps without data. Yes, it returns `nil`, and that is how filter checkbox hide works at the moment - if `getPins` returns `nil`, it understands there is no data available for that type, so it can hide checkbox. I am planning to change it a bit, because this way `getPins` function does 2 jobs and it is not good, one function should do only one job.

## line 544 - 546

- Q: <u>#per_pintype_atlas</u> i know thats the W & H are the size of the atlas, would this be a unique atlas per pinType?
   - A: Yes, current plan is to create separate atlas for separate pin type. Each pin type also has its own one composite texture, one filter checkbox, so there will be 33 composite textures in total. But it can be pretty easily reworked into one big composite texture tbh. You just need to return correct `atlasIndex` in `getPins` and you can use same atlas texture everywhere.
- Q: <u>#atlas_layout_128x64</u> so in the end it will a 128x64 where they go by there spot in 552?
   - A: Yes, it is the current plan, pretty straightforward, so easy to understand and implement.

## line 699

- [ ] <u>#track_completed_pintype_enabled</u> yeah need to work out what ones they have done and where they are at. as at the moment it will only track when they have the pintype enabled.


## line 770

- Q: <u>#zos_spelling_recheck</u> i don't think so i believe ZOS has fixed those spelling mistakes.
   - A: I checked and it seems they are correct now, but I left it for the future to recheck.

## line 805

- [ ] <u>#town_zone_legacy_fix</u> yeah looking at old code makes me go meh too, i think it was to make it work in towns as well as some other zones.

## lines 1180 - 1182

- Q: <u>#replace_magic_numbers_static_vars</u> can these use the Static Vars form 49 - 82?
   - ~~A: Yes, exactly. That is also why I kept original indicies from `CustomPins`, I need to replace these magic numbers everywhere and while order preserved, it is pretty easy to do. Ideally, there should left no magic numbers at all, I have not managed to replace them all yet.~~ Done it the other way, now every pin type has `panels` field where you should specify (this follows opened-closed principle).

## line 1396

- Q: <u>#loc_commands_data_format</u> the loc commands will need to be formatted so it match's new data format.
   - A: It will be done at the end, the least priority part of an addon so far, I basically just copied it from original and added comment to check and refactor it later.