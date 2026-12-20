# WIP - refactoring for MapPins

- [x] filter names
- [x] filter tooltips
- [x] pin tooltips
- [x] correct draw level (partially, see #draw_level)
- [x] correct size (partially)
- [x] add scale
- [x] try to build a pool and reuse controls, ~~otherwise sync checkboxes on different panels~~
- [x] remember previousOffsetX (can't fully test)
- [x] listen for filter rebuilt and reacnhor my custom filter
- [x] atlases
- [x] tooltip bug - hide when quickly mouse over something else
- [x] localization
    - [ ] have to recheck, some translations are missing or in incorrect lang (ZH : Running)
- [x] console support
- [x] compass support
- [ ] tooltip issue - it hides slowly after map closed unlike vanilla map tooltips - instant hide synced with map
  - [ ] related - if switched to higher layer while tooltip shown, it stuck
- [ ] tooltip issue - gamepad tooltip is missing after closing with M key until level switch or closing the map with cursor over default pin
- [ ] rework of data format
- [x] performance test points
- [x] async support
- [ ] optimize getPins
- [ ] minimap support
- [ ] tooltip strings move out?
- [ ] make pool actually work (acquire and free checkboxes)

- [ ] is it OK to hide filter checkbox based on nil return from getPins?
- [ ] rethink checkbox reanchoring (reuse default function?)
- [ ] there is a rare bug with LibSurfaceTools with icon delay on map resize
  - Appear ofter after reload UI and only for types enabled initially b4 reload, never saw it happen for types initially disabled
  - LibSurfaceTools internale bug, will be fixed internally. Also can change initialization of maps so they would be only initialized after map opened (which also decreases lag on load slightly?)

# Future improvements
- Separate setting to forcefully show pins (replacement for self.sv.show)
- Setting for async/sync modes, customizeable batch size
