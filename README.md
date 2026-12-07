# PROJECT ATLAS
*Build a city. Manage a civilization. Shape its future.*

A 3D city-building and management strategy game made with Godot 4.

## How to play
1. **Zones** — open *Zones* in the bottom bar and drag to paint Residential, Commercial or Industrial land next to roads.
   Private developers build there when the **R C I demand bars** (bottom right) are high and there is spare power and water.
2. **Roads** (T) — drag to draw. Power lines and water pipes run along roads; every network must reach the **highway** at the map edge.
3. **Power & water** — build a power plant and water pumps (next to the river). Shortages switch buildings off.
4. **Services & parks** — clinics, schools, police and fire stations cover a radius; parks clean the air. They raise satisfaction.
5. **Economy** — set taxes in the Dashboard (Tab). Higher taxes = more money but unhappier citizens and fewer businesses. Take loans if needed; don't stay in debt.
6. **Resources** — farms make food, workshops make materials, factories turn materials into goods. Surplus is exported for money.
7. **Research** — unlock renewable energy, high-rises, hospitals and efficiency upgrades.
8. **Events** — shortages, recessions, accidents and booms ask you to decide; every choice has consequences.
9. **Land** — buy new districts as your population grows. Complete the **goals** for cash rewards.
10. **Wonders & culture** — the *Wonders* tab holds 9 world wonders. Each takes weeks to build and gives a big permanent
    bonus. Every wonder exists only once in the region: if a rival finishes it first, your site is lost (half refunded).
    Culture (wonders, parks, plazas, schools, the university) brings tourism income every day; the first city to
    50,000 culture wins a **culture victory**. Dashboard → *Culture* shows the race.
11. **Rival cities** — Valoria (merchants), Korvath (warlords) and Lumen (builders) grow on the horizon. Dashboard →
    *Rivals*: gift money, buy power or water, sign export contracts, research pacts and open borders, impose embargoes,
    declare war or make peace. Their envoys will send you offers and demands. Build **Defense Commands** (Public
    services) so Korvath doesn't raid you.

12. **Place buildings your way** — press **R** to turn a building before placing it. Click a placed building to
    **Rotate** it (R) or **Move** it (M) anywhere else for a small fee.
14. **Citizens & characters** — click anyone walking in the street to read their file: name, age, job, home, mood
    and what they think of your city (built from the real simulation). Six named characters — the engineer, the
    school principal, the doctor, the shopkeeper, the park ranger and the police captain — wear coloured caps. A **!**
    above their head means they have a request: click them, accept it, and finish it for a cash reward and
    happier citizens. Open requests are listed under Dashboard → Goals. *Follow* keeps the camera on someone.
15. **Traffic & commuting** — every worker drives from home to their job and back on your roads. Busy streets
    jam (see the **Traffic** map layer and Dashboard → Infrastructure): workplaces on jammed streets lose
    productivity and long commutes make people unhappy. Build second routes, or drag the **AVENUE** tool along a
    street to make it a four-lane avenue (2.5× capacity). Click a road to see its traffic.
16. **Day & night** — the sun sets, windows and street lamps light up, cars switch on their headlights, and
    streets fill up at the 8:00 and 17:30 rush hours and empty at night. The clock is next to the date.
17. **Bubbles & maths** — bubbles float over buildings: a **gold coin** (shops/factories made a bonus: tap to
    collect), a **green arrow** (this building can be upgraded and you can afford it) and a **blue ?** (a brain
    teaser). Upgrading asks a **foundation check** maths problem first: a right answer upgrades it and gives 15%
    back; a wrong one costs nothing and shows the worked solution. Brain teasers pay a cash reward; 3 right
    answers in a row add 25%. Levels: Primary, Middle, High school or *Grows with city* (choose when founding a
    city or in Settings). 18 kinds of problems: areas, perimeters, volumes, percentages, equations, ratios,
    units, cylinders, loads, Pythagoras, trigonometry and growth, most with a labelled drawing.
13. **Tutorial** — runs on your first city, or any time from the main menu (*Tutorial*).

Citizens walk the sidewalks and cars drive the streets (both purely visual). If the game runs slowly, open
Menu → Settings → **Graphics quality** and pick *Low* (no ambient occlusion, hard shadows, 75% render scale).

### Bigger map, tech and nature (build 10)
- The map is now 144 × 144 cells (it grew 24 cells on every side). Eight new outer plots can be bought
  in Dashboard → Land once the city is big enough (2,600 – 4,500 citizens).
- New **Tech** tab: Startup Hub, Research Lab, Data Center, Satellite Station and Tech Campus — high taxes
  and research, but they need lots of power.
- New properties and businesses: Luxury Villa, Condo Block, Café, Bank, Hotel, Shopping Mall and a
  Robotics Factory.
- The forest is now made of real 3D trees (pines in the north, leafy trees and autumn colours in the south,
  bushes and rocks). Land you buy keeps some of its trees until you build there.

### Kenney asset upgrade (build 11)
- Roads use Kenney City Kit (Roads) tiles: proper sidewalks, curved bends, rounded dead-ends.
- Walkers near the camera (and the named characters) are animated Kenney Mini Characters.
- New interface sounds (clicks, open/close, success, errors) and icons on the main buttons.
- Bank and Hotel use Kenney Modular Buildings towers.

### Simpler, Clash-style (build 12)
- No more zoning: you place homes and shops yourself. The bottom bar has three tools (Select, Roads,
  Bulldoze) and five big tabs: Homes, Business (shops, offices, factories, tech), Supplies, Services, Fun.
- One **Supplies** meter (power, water and food) replaces three counters. Map layers sit behind one button.
- Rival cities only start trading, demanding and fighting once you reach 300 citizens.
- New tutorial: six illustrated story cards, then 8 guided steps with a big arrow on the button to press.
- Faster: roads and street lamps are drawn in batches, each car is one mesh, the far forest uses
  low-poly trees without shadows, and the daily simulation does less work.

### Clash of Clans structure (build 16)
- **Town Hall levels 1–8** decide what you can build, how many of each (e.g. "built 2/5"), and how high
  buildings can level up (Town Hall level + 2, up to level 10). Upgrade the Town Hall to unlock the next tier.
- **Builders**: you start with 2; each Builder's Hut adds one (max 5). Every new building and upgrade
  takes a builder for a while (a timer over the building, in game time). Tap the timer and solve a maths
  problem to halve the time left.
- **Tap to collect**: shops, factories and tech buildings fill up with coins (about 12 days of takings).
  Tap the gold bubble to collect. The vaults have a limit: the Town Hall and Treasuries raise it.
- **The grind**: upgrade costs and times rise with each level; levels 3/5/7/9 add a flag, a gold border,
  a glowing beacon and spinning gold stars; finishing a job sets off confetti. Every build, upgrade,
  collection and right answer gives Mayor XP (the number in the star, top left).
- Citizens, happiness, supplies and traffic still run in the background and decide how much each
  building earns.

### Lively starting town (build 19)
- A new city starts as a busy little town of about 580 citizens: a road grid around the Town Hall,
  about 45 homes (houses, townhouses, apartments, villas), shops, cafés and a market on the main street,
  a school, clinic, police and fire station, water pumps, wind and solar by the river, farms, a
  workshop and a warehouse, and little parks in the middle of the blocks.
- These buildings belong to the town (no upkeep, they don't count towards Town Hall limits); some are
  already level 2-3 and the shops have coins ready to collect. Rivals notice you at 1,000 citizens.

### New map, planned town and intro (build 20)
- The river moved east (through the Far East Riverside land); the starting land has a lake in the
  north-east corner instead, with the water pumps on its shore. Old saves keep the old map.
- The starting town follows a real plan: the highway becomes an east-west boulevard, Main Street
  (x=45) runs north-south, both are avenues; a ring road goes round the town and local streets
  every 5 cells make even blocks (every building faces a road, no dead ends). Homes in the west,
  shops and services on Main Street, workshops in the south-east, supplies by the lake, farms south.
- Every new game opens with the story cards (Skip to jump in); the guided steps stay in the tutorial.

## Controls
| Action | Keys |
|---|---|
| Pan | WASD / arrows, middle-mouse drag, (optional) screen edge |
| Rotate / tilt | Q / E, right-mouse drag |
| Zoom | mouse wheel, + / - |
| Rotate building (placing or selected) | R |
| Move selected building | M |
| Cancel / menu | right-click, Esc |
| Roads / bulldoze | T / X |
| Pause / speeds | Space / 1 2 3 |
| Dashboard | Tab |

## Credits
3D models: Kenney City Kit (Suburban, Commercial, Industrial), Car Kit, Nature Kit, Space Kit, City Kit (Roads), Mini Characters and Modular Buildings;
Interface Sounds and Game Icons — www.kenney.nl (CC0).
Fonts: Boldonse and Outfit (SIL Open Font License, see assets/fonts/*-OFL.txt).
Everything else (code, procedural buildings, sounds, music) made for this project.
