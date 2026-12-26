# Grand Compass HUD: project standards

A compass bar addon for World of Warcraft Forever (Interface 16001). Single author, aimed at a polished release. Read this before changing anything.

## Where you are, and where builds go

| What | Where |
|---|---|
| Source (edit and commit here) | This folder: the whole addon, at the root |
| Deploy script | `..\deploy.ps1`, one folder above this one. It is not part of this repository |
| Game folder (build output) | The `-AddOns` default inside `..\deploy.ps1` |
| Zip builds | Written next to `..\deploy.ps1` |

Do not read, write or run git in the game's `Interface\AddOns` folder; deploying with the script is the only contact with it. It holds deployed copies, which the next deploy overwrites. `Interface\AddOns\...` paths inside Lua and TOC files are the game client's runtime paths; keep them.

When you give the user a command to run, start the block with `cd` to the full path of the folder it runs in (here `cd D:\dev\mods\wowf\GrandCompassHUD`), so it can be pasted from anywhere.

Run from this folder, in PowerShell, when the user asks for a deploy or an in-game test:

```powershell
# cd: go to the folder the script path is relative to
cd D:\dev\mods\wowf\GrandCompassHUD
# -ExecutionPolicy Bypass: lets this unsigned script run, for this one process only
# -File: the script to run; what follows goes to the script
# -DryRun: list what would be copied and removed, and change nothing
powershell -ExecutionPolicy Bypass -File ..\deploy.ps1 GrandCompassHUD -DryRun
# no switch: copy into the game, then write a timestamped zip
powershell -ExecutionPolicy Bypass -File ..\deploy.ps1 GrandCompassHUD
```

- `-Clean` deletes this addon's game folders and copies everything fresh, discarding edits made there. Use it only when the user asks.
- `-ZipOnly` packages without touching the game folder. `-NoZip` deploys without packaging.
- If the script reports newer files in the game folder, stop and show the user. `-Force` overwrites them.
- A Lua change needs `/reload`. A new file or a TOC change needs a full client restart.

## Full deploy

`full-deploy.ps1` (double-click `full-deploy.cmd`) pushes `main` when everything is committed, deploys into the game, writes a new zip beside `..\deploy.ps1` and deletes this addon's older zips there. It takes `-DryRun` and `-Clean`. Because it pushes, run it only when the user asks for a full deploy.

## Fixed rules

1. **Saved themes are lossless between updates.** This is permanent and is not up for per-request override.
   - Never delete, rename, reorder or rewrite a user's saved themes (`db.themes`) in any update, migration, reset or fresh-start path. Only the user's own explicit Delete action removes one.
   - Every reset or wipe (`ns.Reset`, `/gcompass reset`, `/gcompass install`, the `SETUP_VERSION` fresh start, schema migrations, any new code) must carry `db.themes` across untouched.
   - Themes saved before a key existed must keep working. Missing keys fall back to defaults through `GetThemeData`; do not require old saves to be re-saved.
   - Do not repurpose or change the meaning of a stored theme key. Adding a key is fine. Removing one needs a migration that preserves the look the user saved.
   - Built-in theme changes must never overwrite a user's saved theme of the same name.
   - Preferences that are not part of a look stay out of themes (`EXCLUDE` in `Themes.lua`: lock state, width, CPU setting, `mk_native`, and similar). Do not put them back.
   - Any change touching themes, saved variables or resets needs a check that an existing saved theme survives it.
2. **Only change addons the user created.** Other addons are read, never modified. Grand Compass HUD never writes to GatherLite, GatherMate2, RareScanner or Questie. Gathering data is imported by the player from the installed addon. The one exception: during an import Grand Compass HUD may switch a GatherLite tracking type on and must restore it exactly afterwards (GatherLite loads a type only while it is tracked). Rare NPC data and kill tracking are built into `RareData.lua` (merged from RareScanner and Questie, credited in README.md).
3. **`GrandCompassHUD.toc` never lists a file from another addon, and Grand Compass HUD ships as one addon with no companion addons. Other addons are used only through their public API, as optional dependencies, and everything works without them.** A file from another addon causes a loading warning for anyone who does not have it. Data that is needed goes into Grand Compass HUD itself.
   Forever also refuses addons that register for `COMBAT_LOG_EVENT_UNFILTERED` (the game shows a "blocked from an action" popup at login). Use target, loot and chat events instead. Grand Compass HUD prints any blocked action of its own in chat (`ADDON_ACTION_BLOCKED` and `ADDON_ACTION_FORBIDDEN`).
4. **Do not push to GitHub, tag or create releases unless the user says so.**

## Where things live

Load order is in `GrandCompassHUD.toc`: `ThemeKit.lua`, `GrandCompassHUD.lua`, `Themes.lua`, `RareData.lua`, `NodeData.lua`, `Path.lua`, `Markers.lua`, `Highlight.lua`, `Fade.lua`, `EditMode.lua`, `Tooltip.lua`, `Settings.lua`, `Install.lua`.

- `GrandCompassHUD.lua`: bar, compass, XP fill and tooltip hook, defaults (`ns.defaults`), saved-variable migration, `ns.Reset`, slash commands, default Blizzard XP bar hiding.
- `ThemeKit.lua`: built-in themes and the theme format, shared by every Grand addon. The master copy is `..\theme-kit\ThemeKit.lua`; change that one and run `python ..\theme-kit\sync.py`, then `python ..\theme-kit\test.py`.
- `Themes.lua`: Daylight, theme keys, apply/match, the preview for Grand Creator Kit. Themes are made, imported and exported in Grand Creator Kit; do not add theme editing here. `db.themes` holds themes saved before that and is only read.
- `Markers.lua`: targets, active icons, Next Node pointer, reach and visit logic, gathering import, layout, demo markers.
- `Highlight.lua`: node highlight, soft-interact settings, reached or not-here decision.
- `Path.lua`: the walking-route provider layer (Grand Navigator, Shortest Path Forever, PathLab): prices for the Next Node, the aim along a route, the login warning. It contains no map data and no route search; do not add any.
- `EditMode.lua`: the box shown on the bar while the game's Edit Mode is open (post-hooks only, no Blizzard calls).
- `Fade.lua`: fading rules and opacity.
- `Tooltip.lua`: Grand Compass HUD's own XP tooltip.
- `Settings.lua`: settings page, marker menu, shared widgets (`ns.UI`).
- `Install.lua`: setup tour.
- `NodeData.lua`: generated herb, ore and chest table (`ns.NodeData`, same layout as `db.gdata`), made from the installed GatherLite by `tools/make_nodedata.py` before each release. Do not edit by hand. `db.gdata` holds only the extra nodes the Refresh Gathering Data button added.
- `RareData.lua`: generated rare NPC table (`ns.RareData[uiMapID][npcID] = {level, name, {x,y,...}}`, coordinates are map percent x 100). Do not edit by hand.
- Never call the game's own UI functions (for example status bar managers) from addon code: it taints the game's code and blocks protected actions such as Edit Mode.

## Code standards

- Every function has a comment saying what it does. Keep comments accurate when code changes; delete stale ones.
- No unused code, settings, locals or dead branches. Remove an obsolete setting by adding its key to the `OBSOLETE` list.
- No new globals. Use locals and the shared `ns` table.
- Wrap game API calls that can fail in `pcall` or the `Try` helper. Values the game marks secret (`issecretvalue`) must not be compared, so check first and fall back to the last readable value.
- Keep per-frame work cheap: avoid allocations in `OnUpdate`, only call into the game when a value changed, and respect the Low-CPU Rendering setting.
- Defaults live in `ns.defaults`. New saved settings get a default there. Bumping `SCHEMA` or `SETUP_VERSION` is a deliberate release decision (`SETUP_VERSION` wipes settings and imported data once, keeping themes).
- Popups and dialogs opened from Grand Compass HUD's menus must sit above them (`TOOLTIP` strata).
- Syntax-check every Lua file after editing. A Lua change needs `/reload` to take effect; a new file or a TOC change needs a full game restart.

## UI standards

- Every control has a tooltip, and the tooltip says exactly what the control does, including side effects and what it depends on.
- When a feature has no data behind it, say so on the control (orange label and explanation).
- Nothing imports data automatically. Refreshing from installed addons happens from the setup tour or an explicit button. The data that ships with the addon needs no import.
- Only these commands are public: `/gcompass`, `unlock`, `lock`, `center`, `reset`, `install`. `/gcompass debug` stays hidden and out of the menus.
- Design for a premium feel: consistent spacing, no overlapping text, equal heights for side-by-side panels, smooth fades.
- Default settings are chosen for new users. Existing preferences are respected on update, except where a release deliberately resets them.

## Writing standards

- Public text (README, changelog, release notes, project page) is plain and factual. No emojis, no marketing tone, no filler.
- Avoid the "not X, but Y" sentence pattern.
- Release notes list changes only: a short summary, **New**, **Fixed**. No install section.

## Release checklist

1. Bump `## Version` in `GrandCompassHUD.toc`.
2. Update `CHANGELOG.txt` and `README.md`.
3. Syntax-check and lint every file; confirm every file in the TOC exists.
4. Confirm saved themes survive the update.
5. Commit with the trailer lines the session requires. The release is a single commit.
6. Commit, confirm `git status --short` is clean, then build the zip with `..\deploy.ps1 GrandCompassHUD -ZipOnly` (one top-level `GrandCompassHUD/` folder, no `.git`, `.md` or `.py` files).
7. Push, tag and publish only when the user asks.

## Working with the user

- The user tests in game and reports back. Say plainly what was and was not verified.
- Be direct and realistic. No flattery.
- Group questions as a bulleted list at the end of a message.
- When explaining multi-step work or command-line steps, explain why each step is taken, and explain flags.


## Publishing

Pushing a tag runs `.github/workflows/release.yml`, which builds with `.pkgmeta`. `RELEASE_NOTES.md` is the release body and `CHANGELOG.txt` the history. `CURSEFORGE.md` is the master copy of the project page; paste it into CurseForge by hand.

## Localization (standing rule)

Every text a player sees is translated. Do this for each new or changed feature without being asked; a feature is not finished until it is done.

1. Never put plain English in the UI, chat replies, tooltips, alerts, menus, setup tour or key binding names. Use `L["English text"]`, `LocText` for text set once on a widget; the English text is the key (see `Locales.lua`).
2. Use whole sentences with `%s`/`%d` in one key. Never join translated pieces. Text kept in tables at load time is translated when it is shown.
3. Set fonts through `LocFont`/`LocaleFont`, never a bare `SetFont`, so Chinese, Korean and Russian letters appear.
4. In the same change, write the translation in every file in `Locales\`, matching the terms already used there. When an English text changes, its key changes in every language. When a text goes away, remove its key.
5. Changing the language must update the new text without a reload, and long translations must fit the control.
6. Check from the folder above this one: `python locale-kit\locales.py check GrandCompassHUD --strict`. It must report no problems. Rules, fixed terms and steps for new languages are in `..\locale-kit` (`README.md`, `GLOSSARY.md`, `TRANSLATE.md`), which is not part of this repository. A new helper that translates its own arguments goes into `..\locale-kit\projects\GrandCompassHUD.json`.
7. Errors, logs and debug output meant for the author stay in English.
