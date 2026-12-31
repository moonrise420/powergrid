# Changelog

## 1.2.0
**New**
- PowerGrid Paint, a tool in the PowerGrid tab: it gives a part's body, metal and gold trim a colour, a texture of the game, or both. Glass, screens, lights, plants, solar cells and liquids keep their look. The part you aim at shows the new paint before the click.
- The same paint window in the context menu of a part.

**Changed**
- Without Ascension Gates PowerGrid has the same clear menu look as with it. Long texts no longer run into the scroll bar.

**Fixed**
- Getting out of an Ascension Gates ship, a kino or M.A.L.P. view or the control chair filled the space suit up for free and turned a light or heavy suit into a normal one.
- E on the Destiny Power Node of Ascension Gates showed a raw text key instead of its name.

## 1.1.4
**Fixed**
- On a space map the console room of a TARDIS (MattJeanes' TARDIS, and other addons built on its Doors framework) counted as open space, because TARDIS builds the room far away in the sky. The suit's air ran out inside and health went down. The room now counts like the inside of an Ascension Gates ship: while the TARDIS has power it has air and gravity; without power it has the air of the place where the TARDIS stands (the same rule TARDIS uses with Spacebuild).

## 1.1.3
**Changed**
- PowerGrid always runs its own network, also with Spacebuild / CAF installed. Before, Spacebuild's Resource Distribution took over as soon as Spacebuild was installed, and ZPMs could give no power there. Spacebuild's network is used only when an admin switches "Always PowerGrid" off in the settings (new setting agp_power_use_rd; the old agp_power_backend is no longer read, so a value saved by an older version does not keep a server on Spacebuild's network). An admin with Spacebuild installed is told once in chat.

**Fixed**
- With two Life Support Core areas over each other, the one listed first counted: a switched-off core's fading air could beat a full bubble over it, and the player had a countdown while breathable air was there. Now the best area counts: a running core before a stopped one, then the one with more air.
- Removing a power node told Spacebuild's Resource Distribution about it even when PowerGrid ran its own network.

## 1.1.2
**Fixed**
- The screens of the power nodes and energy displays could flicker when the view turned; they now sit clear of the model's screen face.

## 1.1.1
**New**
- Hull breach on StarCore ships: a badly hit ship loses its air toward the outside air (harmless where that air is breathable). The suit display and the core screen say "Hull breached". Admin setting, on by default.
- Every part has a short description when the mouse rests on it in the spawn menu.

## 1.1.0
**New**
- A Life Support Core's area has real oxygen, shown on the suit display and the core's screen ("O2 18 %"), with Wire outputs "Air Oxygen" and "Breached". A new bubble in space starts empty and fills from the network's oxygen; it is breathable from 10 %. Switched off or out of energy it loses its air in about 5 seconds and its gravity at once. A StarCore ship's hull keeps its air. A shot or explosion on the bubble's core breaks the field for 3 seconds. On maps without planets nothing changes.
- Suit tiers: Shift+E on the Suit Dispenser (or Wire "Suit" 1/2/3) picks light, normal or heavy, E puts it on. Light holds half the air, energy and coolant and walks faster; heavy holds twice as much, walks slower and takes less damage.
- Every generator has a Wire input "Rate", 0-100 % of its full output, and takes only the inputs that output needs. Unwired it runs at 100 % as before.
- The Power Valve can pump: closed, Wire "Pump" moves that much of Wire "Resource" (empty: energy) a second from its back to its front, less than 0 the other way. Output "Pumped". Unwired it is the old valve.
- A wall display can show only what you choose: E steps through the resources, Wire "Show" takes names ("oxygen, water"), outputs "Shown Amount" and "Shown Max".
- Admins can say !freespace to remove every player-spawned thing floating in space, !freeworld for the ones on planets. It first says how many, and removes them when you say it again within 10 seconds. Players, what they hold and map parts stay.

**Fixed**
- The screens of seven life support devices showed their status in English in every language. They are in all 12 languages now.
- Russian, Czech, Turkish and other letters are drawn in PowerGrid's own fonts; the Connector's Shift + Reload names resources in your language.
- A Wire value that is no number (0/0, 1/0) is ignored instead of setting the strongest setting.
- In Automatic mode, parts parented to one base share their resources again (a parented ship fell apart into single parts).
- The floating status screen above a part faces you in third person, in a seat, through a camera or from the ship view.

## 1.0.2
**Servers**
- The Connector tool now checks whose part it is. Before, anyone could link your cells into their network and drain them, or remove all your links. Admins can still link anything.
- Parts placed with the Parts tool belong to whoever placed them, so their cables follow "Others see my cables".

**Fixed**
- The Parts tool shows a ghost of the part again, and a display's ghost hangs on the wall where it'll go.
- Machine sounds stop when the machine is switched off or far away, and "Machine sounds" off works right away.
- The Connector tool's right click doesn't link parts to a crate anymore.
- A Gravity Regulator works after loading a saved game.
- Cells, nodes and the other screens show energy first again. A floating screen isn't covered by things behind it.
- Cables don't hang into the floor, and having lots of devices in view costs less (113 to 188 fps in one test).
- The suit display and the Environment Probe name a life support area in your own language, and the suit countdown doesn't freeze in noclip.
- On servers that limit noclip in space, a seat in space now works the same for players and admins (the suit ran for some and not for others).

**Changed**
- In space, sitting in a seat no longer gives you air by itself. You need the ship's life support or your suit, like on foot. Admins can turn this off with "Seats in space" in the Grid Power settings.

## 1.0.1
**New**
- Heavy Water Extractor (Generators): 200 water + 600 000 energy make 1 heavy water a second, the Fusion Reactor's fuel. Own model with a glowing window and a spinning centrifuge.
- Fuel Cell (Life support): 2 hydrogen + 1 oxygen make 2 water and a little energy - a ship in space makes its own water from the Ram Scoop's hydrogen.
- The Life Support Core breathes out carbon dioxide (Wire output "Carbon Dioxide") for the Hydroponics, so the air cycle on a ship closes.
- The Air Compressor can collect nitrogen instead of oxygen (E or Wire "Nitrogen").
- The Terraformer is in the spawn menu.

**Changed**
- On a planet the Air Compressor takes its oxygen (or nitrogen) out of the planet's air, never more than the air has.
- A pasted copy starts empty (a loaded save keeps everything).
- Shorter, clearer English texts; every language has all texts.
- The spawn menu shows Ascension Gates, SpaceGrid and PowerGrid side by side.

**Fixed**
- Steam Turbine window and Hydroponics glass and leaves were drawn solid.
- Parts no longer change their look from far away; the Wind Turbine icon shows its rotor.
- Copied parts work on their own: a copied Life Support Core, power node, Gravity Regulator, tank or valve no longer acts on the original.
- The Fusion Reactor no longer burns a whole heavy water when only a little energy fits.
- A closed valve separates welded networks in Automatic / Mix mode; switching to "Off (free energy)" no longer cuts every network.
- The Terraformer finishes on planets with too much oxygen; it and the Gravity Regulator use no energy while Spacebuild runs the air; a planet added without a position no longer breaks life support.

## 1.0.0
First release.

- Energy network: solar, wind, fusion, hydro, steam; cells XS-XL, nodes, displays, valve, tanks
- Life support: core, space suits with HUD, dispenser, heaters and coolers, compressor, pumps, hydroponics, terraformer, gravity regulator
- Parts tool with a ghost preview, Connector tool, link modes manual / automatic / mix
- Uses Spacebuild's Resource Distribution when Spacebuild is installed
- All texts in 12 languages
