# Grand Compass HUD

A rotating compass bar for the top of your screen in World of Warcraft Forever (`1.60.1 / 1.60.2`, Interface `16001`). It shows cardinal directions, degree ticks, an optional XP bar, and distance-scaled markers for quests, waypoints, party members, rares, and gathering nodes.

![Waypoint tracking](docs/GrandCompassHUD.gif)

## Compass, XP, and Quests

You can turn on an experience bar built straight into the compass, with kill XP per hour shown when you hover over it. Quest icons pull from Questie when installed (click any quest icon on the bar to focus it) or fall back to Blizzard's built-in quest markers. When you have a destination set in Grand Navigator, the compass tracks that waypoint and follows turns, stairs, and stacked floors, and it also falls back to Grand Navigator's corpse route if the client does not report your corpse position.

![XP and quest details](docs/GrandCompassHUD-Tooltips.gif)

## Party Direction Arrows

Grand Compass HUD works on its own to draw class-colored direction arrows on your party members' portraits, supporting both Blizzard party frames and FlareUI tiles. You can also enable matching arrows on Target and Focus frames when targeting or focusing someone in your group. Arrow style (flat or four 3D shapes), size, and toggles are all in settings and the right-click menu.

![Party direction arrows](docs/GrandCompassHUD-Party.gif)

## Themes and Time of Day

Ships with 24 built-in themes plus Daylight: Auto Colors, which shifts the bar palette with the in-game clock. If you also use Grand Creator Kit, custom themes, scanlines, and corner ornaments apply live to the compass bar and XP tooltip and stay saved even if you later turn Creator Kit off.

![Time of day colors](docs/GrandCompassHUD-Time.gif)

![Built-in and custom themes](docs/GrandCompassHUD-Themes.gif)

## Gathering and Rares

Comes ready to use with roughly 12,200 herbs, 6,700 ore veins, 2,370 chests, and 420 rare NPCs (with spawn points and patrol paths), plus a local 30-minute memory for killed rares.

- **Next Node and Highlight Node** guide you to the closest unvisited node and highlight the object once you reach it, restoring targeting CVars when turned off.
- **Walking-route awareness** pairs with Grand Navigator (preferred), PathLab, or Shortest Path Forever to rank nodes by actual walking distance instead of a straight line. Pick your provider under Data Sources in the right-click menu.
- **Optional sync** lets you merge personal discoveries from GatherLite or GatherMate2 (`Refresh Gathering Data`), and automatically respects rare kills recorded by RareScanner.

## Installation

1. Extract `GrandCompassHUD` into `World of Warcraft\_forever_\Interface\AddOns\` so that `GrandCompassHUD.toc` sits at `AddOns\GrandCompassHUD\GrandCompassHUD.toc`.
2. Restart the game client and enable **Grand Compass HUD** on the character select screen.
3. Open settings with `/gcompass` (or `/grandcompass`), click the shared **Grand Minimap Button**, or right-click the compass bar for the quick menu.

**Upgrading from CHUD:** Grand Compass HUD used to be called CHUD. Delete the old `CHUD` folder so you do not get two bars. To keep your old settings and themes, close the game and copy `WTF\Account\<YourAccount>\SavedVariables\CHUD.lua` to `GrandCompassHUD.lua`. Old theme codes still import in Grand Creator Kit.

## Commands

| Command / Action | What it does |
|---|---|
| `/gcompass` or `/grandcompass` | Open settings |
| Right-click the bar | Quick menu (markers, party arrows, unlock, center, Data Sources) |
| Click a quest icon | Focus that quest on the compass |
| `/gcompass unlock` / `lock` | Move the bar or lock it in place |
| `/gcompass center` | Center the bar horizontally |
| `/gcompass reset` | Reset position and settings to defaults |
| `/gcompass install` | Run the setup tour again |
| `/gcompass debug` | Open diagnostics for bug reports (also `/gdebug compass`) |
| `/gdebug` | Print a short status summary for every installed Grand addon |

## Languages

Available in 9 languages: English, German (`deDE`), Spanish (`esES` / `esMX`), French (`frFR`), Korean (`koKR`), Brazilian Portuguese (`ptBR` / `ptPT`), Russian (`ruRU`), Simplified Chinese (`zhCN`), and Traditional Chinese (`zhTW`). Change languages under **Size & Fade** in `/gcompass` or during setup; it updates right away without a `/reload` and switches fonts automatically for Cyrillic and CJK.

To add a language, copy `Locales/frFR.lua` to `Locales/<locale>.lua`, update the code and name in `ns.RegisterLocale` at the bottom, translate the values while keeping keys intact, and add the file to `GrandCompassHUD.toc`.

## Other Grand Addons

Every Grand addon works on its own. Install more than one and they automatically share themes, Match All Grand Addons, and the Grand Minimap Button:

- [Grand Creator Kit](https://github.com/Skullfurious/Grand-Creator-Kit): custom theme editor with live preview.
- [Grand Navigator](https://github.com/Skullfurious/Grand-Navigator): walkable navmesh routes and multi-leg travel planning.
- [Grand Notifier](https://github.com/Skullfurious/GrandNotifier): combat, whisper, auction, mail, and group alerts with a swipeable tray.
- [Grand Radar](https://github.com/Skullfurious/Grand-Radar): see-through Diablo-style vector map overlay.
- [Grand Spotlight](https://github.com/Skullfurious/Grand-Spotlight): `Ctrl+Space` quick search for commands, settings, CVars, NPCs, and quests.
- [Grand Dynamic Interface Events](https://github.com/Skullfurious/Grand-Dynamic-Interface-Events): snow, rain, and drifting fire and ashes over your UI.

## Credits and License

- Gathering node data (`NodeData.lua`): derived from GatherLite by Wuild (`GPL-3.0-or-later`).
- Rare NPC data (`RareData.lua`): merged from RareScanner and Questie.
- French translation (`Locales/frFR.lua`): contributed by RomainDel.
- License: GNU General Public License v3.0 or later (see `LICENSE` and `NOTICE.md`). Versions up to `1.0.1` remain available under MIT.

Creator:

![Skullfurious](docs/Skullfurious-Idle.gif)
