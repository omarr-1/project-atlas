# PROJECT ATLAS — Architecture & Plan

Modern city-building and management strategy game. Godot **4.7.2** (Forward+), GDScript only, no third-party add-ons.

---

## 1. Requirements check

| Item | Status |
|---|---|
| Engine | Godot 4.7.2 stable (same build on the dev PC and the automated test machine) |
| Renderer | Forward+ (D3D12 on Windows). Shaders avoid Forward+-only features so Compatibility still runs (used by automated screenshot tests) |
| Target PC | GTX 1650 4 GB — the city must stay light: shared materials, MultiMesh vegetation, no per-citizen agents |
| Language | GDScript, typed |
| Data | Godot Resources (`.tres`) for buildings, resources, technologies, events. JSON for save games |
| Tests | Headless test runner (`tests/test_runner.tscn`), screenshot tool (`tools/shot.tscn`) |

---

## 2. Folder structure

```
PROJECT_ATLAS/
  project.godot
  docs/ARCHITECTURE.md          this file
  assets/ (buildings, environment, roads, vegetation, materials, ui)   imported art (optional, procedural fallback)
  data/
    buildings/*.tres            BuildingDef — one file per building type
    resources/*.tres            ResourceDef — electricity, water, food, materials
    technologies/*.tres         TechDef (Milestone 6)
    events/*.tres               EventDef (Milestone 6)
  scenes/
    main/main_menu.tscn         title screen (3D backdrop)
    city/city.tscn              the playable city — wires all systems together
  scripts/
    core/                       Game (autoload), SimClock, City (scene root), CityGrid
    camera/                     CityCamera
    construction/               BuildingDef, Catalog (autoload), BuildingManager, ConstructionController
    buildings/                  Building (placed instance), visuals (procedural model kit + style libraries)
    environment/                Terrain (ground, water, forest, territory)
    resources/                  ResourceDef  (+ ResourceManager, M3)
    economy/  population/  infrastructure/  zoning/  research/  events/  saving/   (later milestones)
    ui/                         MainMenu, HUD, panels, UI theme
  shaders/                      grid overlay, building facades, water
  tests/                        headless tests
  tools/                        make_data.py (writes the .tres data files), screenshot tool
```

---

## 3. Systems and how they talk

Only **two autoloads** (global singletons), everything else lives inside the city scene so a city can be torn down and rebuilt cleanly (new game / load):

| Autoload | Job |
|---|---|
| `Game` | Scene switching, player settings (`user://settings.cfg`), input-action registration |
| `Catalog` | Read-only database: loads every `BuildingDef` / `ResourceDef` from `data/` |

City scene (`scenes/city/city.tscn`) — one node per system, root script `City` wires signals:

```
City (city.gd)
├─ WorldEnvironment, Sun
├─ SimClock              central fixed-step clock: pause / 1x / 2x / 4x → day_passed, month_passed
├─ Terrain               ground, river, forest, hills, unlocked-district overlay; marks water cells in the grid
├─ BuildingManager       owns CityGrid + all Building nodes; place/demolish/upgrade API; emits building_added/removed
├─ ConstructionController  tools (select / build / road / demolish), ghost preview, validation, input
├─ CameraRig (CityCamera)
├─ [M2] EconomyManager   budget, taxes, monthly report      ← listens to month_passed, building_added/removed
├─ [M3] ResourceManager  production/consumption/storage per resource, shortages → building operating state
├─ [M4] PopulationManager  aggregate population, housing, jobs, satisfaction, demand
├─ [M5] InfrastructureManager  road graph connectivity, utility coverage;  EnvironmentManager  pollution/green fields
├─ [M6] ResearchManager, EventManager, District unlocks
└─ HUD (CanvasLayer)     reads state, sends player commands to the systems (never edits data directly)
```

**Rules**
- Systems never reach into each other's internals: they call small public methods or listen to signals.
- Simulation runs on `SimClock` ticks (fixed "day" steps), never on frame `delta` → identical results at any FPS and speed.
- Every number shown in the UI comes from a system's state (no decorative statistics).
- Each system exposes `serialize() -> Dictionary` / `deserialize(Dictionary)` → `SaveManager` (M7) just collects them.

### Dependency graph (arrow = "depends on / listens to")
```
SimClock ─────────────┐
Catalog ──► BuildingManager ──► ConstructionController ──► HUD
              │  ▲
CityGrid ◄────┘  └── Terrain (marks water / locked cells)
BuildingManager ──► Infrastructure(M5) ──► Resources(M3) ──► Population(M4) ──► Economy(M2 reads all)
Environment(M5) ──► Population(M4)          Research(M6) ──► Catalog unlock flags    Events(M6) ──► any system via commands
```
No cycles: lower systems publish signals, higher systems read them. Economy is computed last each month.

---

## 4. Data models

### BuildingDef (`scripts/construction/building_def.gd`, Resource)
| Field | Type | Meaning |
|---|---|---|
| `id` | StringName | unique key (`house_small`) |
| `display_name`, `description` | String | UI text |
| `category` | enum `Category` | RESIDENTIAL, COMMERCIAL, INDUSTRIAL, SERVICES, PARKS, UTILITIES, ROADS (extendable) |
| `footprint` | Vector2i | size in grid cells (1 cell = 4 m) |
| `build_cost` | int | money on placement (M2) |
| `maintenance` | int | money per month (M2) |
| `jobs` | int | employment capacity (M4) |
| `housing` | int | residents capacity (M4) |
| `produces`, `consumes` | Dictionary[String → float] | resource per day (M3) e.g. `{"electricity": 120}` |
| `storage` | Dictionary[String → float] | storage capacity added (M3) |
| `pollution`, `green` | float | environment effect radius-weighted (M5) |
| `service` , `service_radius` | StringName, int | health/education/safety coverage (M4/M5) |
| `needs_road` | bool | must touch a road to operate (M5) |
| `placement` | enum | ANYWHERE, NEAR_WATER (water pump) |
| `requires_tech` | StringName | locked until researched (M6) |
| `unique` | bool | only one allowed (town hall) |
| `upgrade_to` | StringName | def that replaces this one on upgrade (same footprint) |
| `visual` | StringName | procedural style key (`apartment`, `factory`, …) |
| `color` | Color | accent colour of the style |
| `floors` | int | height parameter for styles |
| `model` | PackedScene | optional imported model; overrides the procedural style |

### ResourceDef (`scripts/resources/resource_def.gd`)
`id, display_name, unit, storable (bool), color, description`. Initial set: **electricity (MW), water (m³), food (t), materials (t)**. Adding a resource = adding one `.tres`.

### Placed building (`Building` node)
`uid:int, def:BuildingDef, origin:Vector2i, rotation:int (0-3), level:int, state:enum {OPERATING, NO_POWER, NO_WATER, NO_ROAD, NO_WORKERS, UNDERFUNDED}` + `cells()`.
Save form: `{uid, id, origin:[x,y], rot, level, state}`.

### CityGrid (`scripts/core/city_grid.gd`, RefCounted)
`size (96×96 cells), CELL = 4 m`, `cell_type: PackedByteArray (LAND/WATER)`, `occupancy: Dictionary[Vector2i → uid]`, `districts: Array[Rect2i]` unlocked areas.
Pure math, no nodes → easy to unit-test: `cell_to_world`, `world_to_cell`, `footprint_cells(origin, size, rot)`, `check_area(...) → reason`, `occupy / release`.

### Simulation tick (SimClock)
1 game day per tick. Speeds: pause, ×1 (1 day = 1 s), ×2, ×4. Systems update on `day_passed` (cheap aggregate maths) and reports on `month_passed`.

---

## 5. Milestone plan

| # | Milestone | Delivered | Acceptance check |
|---|---|---|---|
| **1** | **Playable city foundation** | project, main menu, 3D map (river, forest, hills, starting district), isometric camera (pan/rotate/zoom/edge scroll/bounds), grid overlay, construction menu with ~25 buildings, ghost preview, rotate, validation (overlap, water, locked land, river-side rule, unique), road drag tool with auto-tiling, selection + info panel, demolish, sim clock + date, pause menu | player can enter, move the camera, select, place, rotate and demolish |
| 2 | Economy | budget, construction & maintenance costs, tax rates (R/C/I), income/expenses per month, finance dashboard, bankruptcy warning | every cost hits the real budget |
| 3 | Resources | electricity, water, food, materials: production, consumption, storage, shortage → buildings stop, resource dashboard | shortages switch buildings off |
| 4 | Population | zoning demand, housing, jobs, unemployment, satisfaction, growth/decline | conditions drive population |
| 5 | Infrastructure & environment | road connectivity (graph flood-fill from the highway), building access, utility coverage, pollution & green fields, parks | disconnected/polluted areas suffer |
| 6 | Strategic gameplay | research tree, events with A/B/C/D choices, unlockable buildings, district purchase, objectives | decisions have measurable effects |
| 7 | Polish | save/load (JSON + version + validation), audio, UI polish, performance, bug fixing | full test pass |

After each milestone: run, test, fix, report, **wait for approval**.

---

## 6. Technical risks → mitigation

| Risk | Mitigation |
|---|---|
| Too many nodes as the city grows (lag on GTX 1650) | Shared materials, simple meshes per building, MultiMesh for trees, simulation is aggregate (no citizen agents), only refresh roads next to changes |
| Simulation tied to frame rate | Central `SimClock` with fixed day steps; tests run ticks directly |
| Scripts growing into "god objects" | One system per node, building data in `.tres`, visuals split into style libraries |
| Art quality without an artist | Procedural modern style (facade shader, consistent palette) now; `BuildingDef.model` slot lets imported models (e.g. Kenney City Kits, CC0) replace styles later without code changes |
| Save files breaking between versions | Versioned JSON, every system validates its own section, unknown ids skipped with a warning |
| Circular dependencies between managers | Dependency graph above; upward communication only by signals |
| Can't play-test on the developer PC directly | Headless tests for all maths + scripted screenshots + manual check on the PC after each milestone |
