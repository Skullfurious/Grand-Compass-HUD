# Grand Compass HUD

**A themeable rotating compass bar with an integrated XP fill, party portrait arrows, and quest, rare, party, waypoint, and gathering markers for World of Warcraft Forever (`1.60.1 / 1.60.2`, Interface `16001`).**

Grand Compass HUD places a rotating compass across the top of your screen with cardinal directions, degree ticks, fading hairline borders, customizable themes, and distance-scaled world markers.

---

## Highlights

- **Rotating Compass & Built-In XP Bar** — `N / E / S / W` headings, tick marks, degrees, and an optional experience progress fill built directly into the bar, with kill XP/hour in the hover tooltip.
- **Party Portrait Arrows** — Works standalone to draw class-colored direction arrows on each party member's portrait (FlareUI tiles or Blizzard PartyFrame) plus matching arrows on TargetFrame and FocusFrame when targeting or focusing a party member. Configurable in settings and the right-click marker menu (enable/disable, Target & Focus toggle, flat or 4 3D arrow shapes, and size).
- **24 Built-In Themes, Scanlines & Corner Ornaments** — Includes 24 built-in themes, Daylight: Auto Colors, and custom themes created in **Grand Creator Kit**. The compass bar, XP hover tooltip, and Tooltip Colors popup honor theme-controlled scanlines (toggle, opacity, pixel spacing, tint color, scrolling, and scroll speed) and corner ornaments, updating live during Creator Kit previews and persisting standalone.
- **Quest, Waypoint, Party & Corpse Tracking** — Integrates with **Questie** (scaling icons by distance, highlighting the focused quest, and focusing a quest on click) or falls back to native quest markers. Displays a Waypoint marker for **Grand Navigator** destinations and falls back to Grand Navigator's corpse destination when the client reports no corpse position.
- **Built-In Gathering & Rare Databases** — Ships ready to use with ~12,200 herbs, ~6,700 ore veins, ~2,370 chests, and ~420 rare NPCs (including spawn points and patrol paths), plus local 30-minute rare kill memory.
- **Next Node & Highlight Node** — Guides you to the nearest unvisited gathering node and highlights the world object upon arrival (restoring game targeting CVars cleanly when disabled).
- **Walking-Route Awareness** — Pairs with **Grand Navigator** (preferred), **PathLab**, or **Shortest Path Forever** to rank nodes by walking distance and steer along walkable paths. When following the same destination as Grand Navigator, uses `GrandNavigatorAPI.Aim()` directly so the compass pointer stays aligned across turns, stairs, and stacked floors.
- **Shared Hub, Spotlight & Ambient Weather** — Includes **Match All Grand Addons**, registers with the shared **Grand Minimap Button** hub, exposes live boolean toggles for **Grand Spotlight** `[Setting]` search, and registers the compass bar and XP tooltip with **Grand Dynamic Interface Events**.
- **9 Languages** — English, German (`deDE`), Spanish (`esES` / `esMX`), French (`frFR`), Korean (`koKR`), Brazilian Portuguese (`ptBR` / `ptPT`), Russian (`ruRU`), Simplified Chinese (`zhCN`), and Traditional Chinese (`zhTW`). Switches live without a reload, with automatic Cyrillic/CJK font fallback.

---

## Installation

1. Extract `GrandCompassHUD` into `World of Warcraft\_forever_\Interface\AddOns\` so that `GrandCompassHUD.toc` sits directly at:
   `AddOns\GrandCompassHUD\GrandCompassHUD.toc`
   *(Watch out for Windows "Extract All" creating an extra nested folder.)*
2. Fully restart the game client and verify **Grand Compass HUD** is enabled on the character select screen.
3. Open settings with `/gcompass` (or `/grandcompass`), via the shared **Grand Minimap Button**, or right-click the compass bar for the Quick Menu.

### Upgrading from CHUD

Grand Compass HUD was renamed from **CHUD**. Remove the old `CHUD` folder so two bars do not render. To carry over your settings and saved themes, close the game and copy:
`WTF\Account\<YourAccount>\SavedVariables\CHUD.lua` -> `GrandCompassHUD.lua`
Legacy theme codes still import in Grand Creator Kit, and the slash command is now `/gcompass` (or `/grandcompass`).

---

## Commands & Controls

| Action / Command | What It Does |
|---|---|
| `/gcompass` (or `/grandcompass`) | Open the Grand Compass HUD settings panel |
| **Shared Grand Minimap Button** | Open settings for any installed Grand addon (or Grand Compass HUD directly when standalone) |
| **Right-click the bar** | Open the Quick Menu (markers, party portrait arrows, unlock, center, Data Sources) |
| **Click a quest icon** | Focus that quest on the compass |
| `/gcompass unlock` / `lock` | Move the compass freely or lock it in place |
| `/gcompass center` | Re-center the compass horizontally |
| `/gcompass reset` | Restore default position and settings |
| `/gcompass install` | Re-run the first-time setup tour (after confirmation) |
| `/gcompass debug` | Open a copyable diagnostics window for bug reports (also `/gdebug compass`) |
| `/gdebug` | Print a concise status summary for every installed Grand addon |

---

## Languages

Grand Compass HUD ships in 9 languages: English, German (`deDE`), Spanish (`esES` / `esMX`), French (`frFR`), Korean (`koKR`), Brazilian Portuguese (`ptBR` / `ptPT`), Russian (`ruRU`), Simplified Chinese (`zhCN`), and Traditional Chinese (`zhTW`).

Pick a language under **Size & Fade** in `/gcompass`, or on the first page of the setup tour. **Automatic** follows your game client; picking a language directly overrides it immediately without a reload and persists across settings resets. Cyrillic, Korean, and Chinese automatically use matching game fonts when a default Latin font is active. Theme names you typed stay as entered, and theme codes remain compatible across languages.

**Adding a language:** copy `Locales/frFR.lua` to `Locales/<locale>.lua`, change the code and name in the `ns.RegisterLocale` call at the foot of the file, translate the values and leave the keys alone, then add the file to `GrandCompassHUD.toc` beside the other locale files. Any untranslated string falls back to English.

---

## Companion Addons & Data Sources

All seven Grand addons work standalone and connect automatically when installed together:

- **Grand Compass HUD** — Rotating compass bar, integrated XP fill, party portrait arrows, and world markers.
- **Grand Creator Kit** — Custom theme studio (colors, scanlines, corner ornaments, live preview).
- **Grand Navigator** — Navmesh pathfinding and multi-leg travel planning across Eastern Kingdoms, Kalimdor, and Zephras Isle; supplies steered `GrandNavigatorAPI.Aim()` waypoints and walking-distance ranking.
- **Grand Notifier** — Real-time combat, whisper, auction, mail, group, and character alerts with a swipeable tray and movable bell.
- **Grand Radar** — Standalone vector overlay map showing walls, roads, solid objects, contours, and quest or service marks.
- **Grand Spotlight** — Quick-search bar (`Ctrl+Space`) for slash commands, addon settings, live Grand addon `[Setting]` toggles, safe `[CVar]` toggles, and optional QuestieDB NPCs, quests, services, and places.
- **Grand Dynamic Interface Events** — Optional snow, rain, ashes and cinders over the interface, by zone and by the weather in the game.

Other optional integrations:

- **Walking Routes:** Pairs with **Grand Navigator** (preferred), **PathLab**, or **Shortest Path Forever**. Choose your preferred provider under **Data Sources** in the right-click menu.
- **Gathering Refresh:** Built-in node data requires no other addon. Optionally click **Refresh Gathering Data** to merge personal discoveries from **GatherLite** or **GatherMate2** (`GatherMate2_Data`) without modifying those addons.
- **RareScanner:** Optional; its rare kill records are honored automatically when installed.

---

## Credits & Status

- **Node data (`NodeData.lua`):** Derived from **GatherLite** by Wuild (`GPL-3.0-or-later`).
- **Rare NPC data (`RareData.lua`):** Merged from **RareScanner** (spawns and patrol paths) and **Questie** (names, levels, and additional spawns).
- **French translation (`Locales/frFR.lua`):** Contributed by **RomainDel**.
- **Status:** Version `1.0.8` — marker APIs on Forever continue to evolve; please share `/gcompass debug` output with feedback.

---

## License

GNU General Public License v3.0 or later. See `LICENSE` and `NOTICE.md`. Versions up to and including `1.0.1` were released under the MIT license and remain available under it.
