# Grand Compass HUD

**A sleek, themeable compass bar with an integrated XP fill and quest, rare, party, and gathering markers for World of Warcraft Forever (`1.60.1 / 1.60.2`, Interface `16001`).**

Grand Compass HUD places a clean rotating compass across the top of your screen—complete with cardinal directions, degree ticks, fading hairline borders, customizable themes, and distance-scaled world markers.

---

## Highlights

- **Rotating Compass & Built-In XP Bar** — Crisp `N / E / S / W` headings, tick marks, degrees, and an optional experience progress fill woven directly into the bar.
- **Themes & First-Run Setup Tour** — Built-in color/font palettes, your own themes made in Grand Creator Kit, fading hairline rules, and a guided setup wizard (`/gcompass install`).
- **Quest & Party Tracking** — Automatically integrates with **Questie** (scaling icons by distance, highlighting the focused quest, and letting you click a quest icon on the bar to focus it) or falls back cleanly to the client's native quest markers.
- **Built-In Gathering & Rare Databases** — Ships ready to use with ~12,000 herbs, ~6,700 ore veins, ~2,600 chests, and ~420 rare NPCs (including spawn points and patrol paths), plus local 30-minute rare kill memory.
- **Next Node & Highlight Node** — Guides you to the nearest unvisited gathering node and highlights the world object upon arrival (restoring game targeting CVars cleanly when disabled).
- **Languages** — English and French (`frFR`), chosen in the settings or during setup; Automatic follows your game client.
- **Walking-Route Awareness** — Pairs seamlessly with **Grand Navigator** (preferred), **PathLab**, or **Shortest Path Forever** to rank nodes by true walking distance and steer along real walkable paths instead of straight lines.

---

## Installation

1. Extract `GrandCompassHUD` into `World of Warcraft\_forever_\Interface\AddOns\` so that `GrandCompassHUD.toc` sits directly at:
   `AddOns\GrandCompassHUD\GrandCompassHUD.toc`
   *(Watch out for Windows "Extract All" creating an extra nested folder.)*
2. Fully restart the game client and verify **Grand Compass HUD** is enabled on the character select screen.
3. Open settings with `/gcompass` (or `/grandcompass`), or right-click the compass bar for the Quick Menu.

### Upgrading from CHUD

Grand Compass HUD was renamed from **CHUD**. Remove the old `CHUD` folder so two bars do not render. To carry over your settings and saved themes, close the game and copy:
`WTF\Account\<YourAccount>\SavedVariables\CHUD.lua` -> `GrandCompassHUD.lua`
Legacy theme codes still import in Grand Creator Kit, and the slash command is now `/gcompass`.

---

## Commands & Controls

| Action / Command | What It Does |
|---|---|
| `/gcompass` (or `/grandcompass`) | Open the Grand Compass HUD settings panel |
| **Right-click the bar** | Open the Quick Menu (markers, unlock, center, Data Sources) |
| **Click a quest icon** | Focus that quest on the compass |
| `/gcompass unlock` / `lock` | Move the compass freely or lock it in place |
| `/gcompass center` | Re-center the compass horizontally |
| `/gcompass reset` | Restore default position and settings |
| `/gcompass install` | Re-run the first-time setup tour (after confirmation) |
| `/gcompass debug` | Open a copyable diagnostics window for bug reports (also `/gdebug compass`) |
| `/gdebug` | Print a concise status summary for every installed Grand addon |

---

## Languages

Grand Compass HUD is written in English and ships with a French (`frFR`) translation.

The language is a setting, not a side effect of your client: pick it under **Size & Fade** in `/gcompass`, or on the first page of the setup tour. **Automatic** follows the language your game client runs in, which is what most players want; choose a language directly if your client is not in the language you read. The change takes effect at once, with no reload, and it is kept when you reset your settings.

Nothing in the game itself changes, and nothing you have saved changes. Theme names you typed stay exactly as you typed them, and theme codes can be shared between players running different languages.

**Adding a language:** copy `Locales/frFR.lua` to `Locales/<locale>.lua`, change the code and name in the `ns.RegisterLocale` call at the foot of the file, translate the values and leave the keys alone, then add the file to `GrandCompassHUD.toc` beside the other locale files. The keys are the English text, so any string you do not translate is shown in English. The language lists pick the new language up on their own.

---

## Companion Addons & Data Sources

- **Walking Routes:** With **Grand Navigator**, **PathLab**, or **Shortest Path Forever** installed, *Next Node* selects the shortest walk rather than straight-line distance, and tracked quests/nodes steer along the path (with walking yards remaining from Grand Navigator and PathLab). Choose your preferred source under **Data Sources** in the right-click menu.
- **Gathering Refresh:** Built-in node data requires no other addon. Optionally click **Refresh Gathering Data** to merge personal discoveries from **GatherLite** or **GatherMate2** (`GatherMate2_Data`) without modifying those addons.
- **RareScanner:** Not required; if installed, its rare kill records are honored automatically.

---

## Credits & Status

- **Node data (`NodeData.lua`):** Derived from **GatherLite** by Wuild (`GPL-3.0-or-later`).
- **Rare NPC data (`RareData.lua`):** Merged from **RareScanner** (spawns and patrol paths) and **Questie** (names, levels, and additional spawns).
- **French translation (`Locales/frFR.lua`):** Contributed by **RomainDel**.
- **Status:** Beta (`v1.0.7`) — marker APIs on Forever continue to evolve; please share `/gcompass debug` output with feedback.

---

## License

GNU General Public License v3.0 or later. See `LICENSE` and `NOTICE.md`. Versions up to and including `1.0.1` were released under the MIT license and remain available under it.
