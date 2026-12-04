class_name BuildingDef
extends Resource
## Data for one building type. One .tres per building in res://data/buildings/.
## Gameplay systems read these numbers; nothing about a building is hard-coded in scripts.

enum Category { RESIDENTIAL, COMMERCIAL, INDUSTRIAL, SERVICES, PARKS, UTILITIES, ROADS, WONDERS, TECH }
enum Placement { ANYWHERE, NEAR_WATER }

const CATEGORY_NAMES := {
	Category.RESIDENTIAL: "Residential",
	Category.COMMERCIAL: "Commercial",
	Category.INDUSTRIAL: "Industrial",
	Category.SERVICES: "Public services",
	Category.PARKS: "Parks & green",
	Category.UTILITIES: "Utilities",
	Category.ROADS: "Roads",
	Category.WONDERS: "Wonders",
	Category.TECH: "Tech",
}
const CATEGORY_COLORS := {
	Category.RESIDENTIAL: Color(0.45, 0.85, 0.45),
	Category.COMMERCIAL: Color(0.35, 0.65, 1.0),
	Category.INDUSTRIAL: Color(1.0, 0.75, 0.3),
	Category.SERVICES: Color(0.85, 0.55, 1.0),
	Category.PARKS: Color(0.3, 0.8, 0.55),
	Category.UTILITIES: Color(1.0, 0.5, 0.4),
	Category.ROADS: Color(0.75, 0.75, 0.8),
	Category.WONDERS: Color(1.0, 0.82, 0.35),
	Category.TECH: Color(0.3, 0.85, 0.85),
}

@export_group("Identity")
@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var category: Category = Category.RESIDENTIAL

@export_group("Placement")
## Size in grid cells (1 cell = 4 m) before rotation.
@export var footprint: Vector2i = Vector2i.ONE
@export var placement: Placement = Placement.ANYWHERE
## Only one may exist in the city (e.g. the town hall).
@export var unique: bool = false
## Must touch a road to operate (checked from Milestone 5).
@export var needs_road: bool = true

@export_group("Economy")
@export var build_cost: int = 0
## Construction materials (t) used when building; missing materials are bought automatically.
@export var material_cost: int = 0
## Money per month.
@export var maintenance: int = 0

@export_group("Population")
@export var housing: int = 0
@export var jobs: int = 0

@export_group("Resources (per day)")
## resource id -> amount produced per day
@export var produces: Dictionary = {}
## resource id -> amount consumed per day
@export var consumes: Dictionary = {}
## resource id -> storage capacity added
@export var storage: Dictionary = {}

@export_group("Environment & services")
@export var pollution: float = 0.0
@export var green: float = 0.0
## e.g. "health", "education", "safety", "fire"
@export var service: StringName
@export var service_radius: int = 0
## Generic capacity for services that process something (waste: tonnes per month).
@export var capacity: int = 0
## Research points per day.
@export var research: float = 0.0

@export_group("Progression")
## Technology id that unlocks this building (empty = available from the start).
@export var requires_tech: StringName
## Days of construction before it works (wonders); 0 = instant.
@export var build_days: int = 0
## Culture points per day (wonders, parks, universities...).
@export var culture: float = 0.0
## Permanent modifiers while it stands, e.g. {"research": 1.3} (wonders).
@export var effects: Dictionary = {}
## Building id this one becomes when upgraded (same footprint).
@export var upgrade_to: StringName
@export var upgrade_cost: int = 0
## City population needed before this building appears in the construction menu.
@export var unlock_population: int = 0
## Private developers can build it automatically on zoned land.
@export var growable: bool = false

@export_group("Look")
## Procedural style key, see BuildingVisuals.
@export var visual: StringName = &"house"
@export var color: Color = Color.WHITE
@export var floors: int = 1
## Optional imported model; replaces the procedural style when set.
@export var model: PackedScene
## Imported model variants (one is picked per building for variety). Scaled to fit the footprint.
@export var models: Array[PackedScene] = []
## Share of the lot the model may cover (0..1).
@export var model_fill: float = 0.86
## Extra vertical stretch for imported models (e.g. taller towers).
@export var model_height: float = 1.0


func category_name() -> String:
	return CATEGORY_NAMES.get(category, "?")


func category_color() -> Color:
	return CATEGORY_COLORS.get(category, Color.WHITE)


## Footprint after rotation (0..3 quarter turns).
func size_rotated(rot: int) -> Vector2i:
	return Vector2i(footprint.y, footprint.x) if rot % 2 == 1 else footprint


func is_road() -> bool:
	return category == Category.ROADS


## Returns a list of problems with this definition (empty = valid). Used by tests and the catalog.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if String(id).is_empty():
		errors.append("missing id")
	if display_name.is_empty():
		errors.append("%s: missing display_name" % id)
	if footprint.x < 1 or footprint.y < 1:
		errors.append("%s: footprint must be at least 1x1" % id)
	if build_cost < 0 or maintenance < 0 or housing < 0 or jobs < 0:
		errors.append("%s: negative numbers" % id)
	for d: Dictionary in [produces, consumes, storage]:
		for k in d:
			if not (d[k] is float or d[k] is int) or float(d[k]) < 0.0:
				errors.append("%s: bad resource amount for %s" % [id, k])
	return errors
