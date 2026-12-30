# Grand Compass HUD

A compass bar addon for World of Warcraft Forever (Interface 16001). Rules shared by every Grand addon are in `..\AGENTS.md` (the maintainer's working folder, not part of this repository). Read it first unless it is already in context.

## Status

- Released: 1.0.7 (`v1.0.7`, tagged and published on GitHub and CurseForge `1806361`). Development version bumped to `1.0.8` (`GrandCompassHUD.toc`) with an `Unreleased` section in `CHANGELOG.txt`. Dead code (`ns.LogAdd`, `ns.HoldActive`, unused `inst`) removed.
- Latest: registered 10 boolean settings in `GrandThemeLink.settings` (with live language refresh) and registered compass bar + XP tooltip weather bounding boxes in `GrandThemeLink.weather`; compass bar, XP tooltip, and Tooltip Colors popup are wired to ThemeKit scanlines and corner ornaments.
- **Next:** decide whether `Locales.lua` can be replaced by the shared runtime the other five addons use, keeping every saved language choice.
- Backlog: `NEXT_STEPS.md`.

## Where things live

Load order is in `GrandCompassHUD.toc`.

- `GrandCompassHUD.lua`: bar, compass, XP fill and tooltip hook, `ns.defaults`, migration, `ns.Reset`, slash commands, hiding the Blizzard XP bar.
- `ThemeKit.lua`: copy; change only the master in `..\theme-kit`.
- `Themes.lua`: Daylight, theme keys, apply and match, the preview for Creator Kit. No theme editing here. `db.themes` holds older saved themes and is only read.
- `Markers.lua`: targets, active icons, Next Node pointer, reach and visit logic, gathering import, layout, demo markers.
- `Highlight.lua`: node highlight, soft-interact settings, reached or not-here decision.
- `Path.lua`: route providers (Grand Navigator, Shortest Path Forever, PathLab): prices for Next Node, the aim along a route, the login warning. No map data or route search; do not add any.
- `EditMode.lua`: the box on the bar during Edit Mode (post-hooks only, no Blizzard calls). `Fade.lua`: fading and opacity. `Tooltip.lua`: the XP tooltip. `Settings.lua`: settings page, marker menu, shared widgets (`ns.UI`). `Install.lua`: setup tour.
- `NodeData.lua` (`ns.NodeData`, same layout as `db.gdata`): generated from the installed GatherLite by `tools/make_nodedata.py` before each release. `RareData.lua` (`ns.RareData[uiMapID][npcID] = {level, name, {x,y,...}}`, map percent x 100): generated. Never edit either by hand. `db.gdata` holds only nodes added by the Refresh Gathering Data button.
- `Locales.lua`: this addon's own older translation runtime. Use `L["..."]` and `LocText`.

## Fixed rules

1. **Saved themes are lossless between updates.** Permanent, with no per-request override.
   - Only the user's own Delete action removes a theme from `db.themes`. No update, migration, reset or fresh start may delete, rename, reorder or rewrite one.
   - Every reset or wipe (`ns.Reset`, `/gcompass reset`, `/gcompass install`, the `SETUP_VERSION` fresh start, schema migrations, new code) carries `db.themes` across untouched.
   - Older themes keep working: missing keys fall back to defaults through `GetThemeData`, with no re-saving.
   - Never change the meaning of a stored key. Adding one is fine; removing one needs a migration that keeps the saved look.
   - Built-in theme changes never overwrite a saved theme of the same name.
   - Preferences that are not part of a look stay out of themes (`EXCLUDE` in `Themes.lua`: lock state, width, CPU setting, `mk_native` and similar).
   - A change touching themes, saved variables or resets needs a check that a saved theme survives it.
2. Never write to GatherLite, GatherMate2, RareScanner or Questie. One exception: during an import a GatherLite tracking type may be switched on (it loads a type only while tracked) and must be restored exactly.
3. One addon, no companion addons. The TOC never lists another addon's file. Other addons are optional and used only through their public API. Needed data goes into this addon.
4. Use target, loot and chat events in place of the combat log. Blocked actions are printed in chat (`ADDON_ACTION_BLOCKED`, `ADDON_ACTION_FORBIDDEN`).

## Code and UI

- Use locals and the shared `ns` table. New settings get a default in `ns.defaults`; removed ones go in the `OBSOLETE` list.
- Wrap risky calls in `pcall` or `Try`. For secret values fall back to the last readable one.
- Call into the game only when a value changed, and respect Low-CPU Rendering.
- Bumping `SCHEMA` or `SETUP_VERSION` is a deliberate release decision (`SETUP_VERSION` wipes settings and imported data once, keeping themes).
- Popups opened from this addon's menus sit above them (`TOOLTIP` strata).
- Every control has a tooltip saying exactly what it does, with side effects and dependencies. A feature without data says so on the control (orange label and explanation).
- Nothing imports data automatically; only the setup tour or an explicit button does.
- Public commands: `/gcompass` (`/grandcompass`), `unlock`, `lock`, `center`, `reset`, `install`. `/gcompass debug` stays hidden (also reachable via shared `/gdebug compass`; `/gdebug` prints a short status for every installed Grand addon).
- Premium feel: consistent spacing, no overlapping text, equal heights for side-by-side panels, smooth fades. Defaults suit new users; updates respect existing preferences unless a release deliberately resets them.

## Release checklist

1. Update `CHANGELOG.txt` (under `Unreleased`) and `README.md`.
2. Regenerate `NodeData.lua`. Run the full check. Confirm saved themes survive the update.
3. When asked: run `..\publish.ps1 GrandCompassHUD <Version>` (bumps TOC version, promotes `CHANGELOG.txt`, generates `RELEASE_NOTES.md`, commits, tags `vX.Y.Z`, pushes, and triggers `.github/workflows/release.yml` for GitHub Release + CurseForge).
