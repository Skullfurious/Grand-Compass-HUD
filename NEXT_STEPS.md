# Next steps: Grand Compass HUD

Ordered. The item being worked on is under "Next" in `AGENTS.md`; when it is done, move the first one here up.

1. Remove dead code: `ns.LogAdd` (`GrandCompassHUD.lua`), `ns.HoldActive` (`Markers.lua`), the unused `inst` (`Install.lua`). Confirm nothing uses them first.
2. Choose the next version (1.0.7 was never tagged) and run the release checklist up to the zip.
3. Decide whether `Locales.lua` can be replaced by the shared runtime the other five addons use, keeping every saved language choice.
4. Split `Markers.lua` (2,280 lines) along its existing parts (import, reach and visit logic, layout), with no change in behavior.

## To test in game (maintainer)

- Saved themes from before the move to Creator Kit still show and apply, with and without Creator Kit.
- Translated labels fit; Russian, Korean and Chinese letters show.
- Waypoint from Grand Navigator, Next Node symbols, and the corpse marker above other icons.
