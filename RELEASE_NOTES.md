Grand Compass HUD can now be read in French, and the language it is read in is a setting rather than whatever the game client happens to be running in. Markers follow walking routes more steadily, and chest markers show chests only.

**New**
- French (frFR) translation, contributed by RomainDel.
- A Language setting, in `/gcompass` under Size & Fade and on the first page of the setup tour. Automatic follows your game client, or pick English or Français yourself. It takes effect at once with no reload, and is kept through a settings reset and through an update that starts the setup tour again.
- Text with no translation yet is shown in English rather than going blank.

**Changed**
- Only chests, lockboxes, footlockers and strongboxes count as chests. Giant clams, dirt piles, apples, hay bales and the other objects that share the opening animation are no longer drawn as chest markers, no longer lit up by Highlight Node, and opening one no longer records a chest spot.
- The built-in chest data was rebuilt to the same rule and holds 2,369 chests in place of 2,644. Spots saved by an earlier version are filtered as they are drawn, so nothing needs refreshing or deleting.
- The pointer aims at a point further along the planned route instead of at its next corner, so it turns smoothly instead of swinging as each corner goes by. Indoors it looks a shorter way ahead, so guidance follows doorways and hallways instead of cutting through walls.
- A route is planned again only after you have been off it for a moment, and a fresh route replaces the one you are on only when it is clearly shorter, which stops the line flipping between two ways round.
- Between 20 and 6 yards from the goal the route aim blends into the direct aim, so the pointer no longer jumps as you arrive. A brief gap in the route holds the last bearing for a moment instead of snapping to a straight line.
- Markers slide along the bar at a steady speed on screen, and a quest with several spawns keeps the one it is already pointing at unless another is clearly closer.
- With a walking route addon on, the Next Node stays the shortest walk and is no longer replaced by a node that only looks nearer in a straight line.
- When Grand Navigator is already routing to the same place, Grand Compass HUD follows its route rather than asking for a second one, so the compass and Grand Navigator's arrow agree. Grand Compass HUD no longer adds tracked routes of its own to Grand Navigator.
- Built-in theme names are translated where they are shown. The stored name never changes, so saved themes, the theme list and theme codes work exactly as before and codes stay compatible between languages.
- The walking route lines under Data Sources read "on and ready", "on, not ready" or "off or not installed".

**Fixed**
- In the marker menu's Advanced panel, Master Opacity and Faded Opacity no longer overlap Party Class Colors.
