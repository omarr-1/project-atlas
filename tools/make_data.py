#!/usr/bin/env python3
"""Writes the building and resource data files (res://data/**.tres).

The .tres files are the real game data (editable in the Godot inspector); this script is
just a convenient way to (re)create them all at once with consistent formatting.
Run from the project root:  python3 tools/make_data.py
"""
import os

CAT = {"res": 0, "com": 1, "ind": 2, "srv": 3, "park": 4, "util": 5, "road": 6, "wonder": 7, "tech": 8}
PLACE = {"any": 0, "water": 1}

RESOURCES = [
    # id, name, unit, storable, color, description
    ("electricity", "Electricity", "MW", False, (1.0, 0.85, 0.25),
     "Powers every building. Cannot be stored — production must keep up with demand."),
    ("water", "Water", "m³", False, (0.3, 0.7, 1.0),
     "Pumped from the river. Homes and industry need a steady supply."),
    ("food", "Food", "t", True, (0.55, 0.85, 0.35),
     "Grown on farms, eaten by residents. Can be stored in warehouses."),
    ("materials", "Construction materials", "t", True, (0.8, 0.6, 0.4),
     "Made by workshops; used by factories and for every construction project."),
    ("goods", "Industrial goods", "t", True, (0.75, 0.55, 0.95),
     "Made by factories from materials; sold in shops or exported for profit."),
]

# Imported Kenney models (CC0) per building: (kit folder, [file names]), fill, height stretch.
SUB = [f"building-type-{c}" for c in "acehiklopqr"]
MODELS = {
    "house_small": ("suburban", SUB, 0.9, 1.0),
    "townhouse": ("suburban", [f"building-type-{c}" for c in "bdnsu"], 0.92, 1.0),
    "apartment_block": ("commercial", ["building-a", "building-b", "building-d", "building-f", "building-g", "building-h"], 0.88, 1.0),
    "residential_tower": ("commercial", ["building-skyscraper-a", "building-skyscraper-c", "building-skyscraper-e"], 0.82, 1.15),
    "corner_shop": ("commercial", ["building-c", "building-e"], 0.9, 1.0),
    "market_hall": ("commercial", ["building-j", "building-k", "building-n"], 0.92, 1.0),
    "office_tower": ("commercial", ["building-skyscraper-b", "building-skyscraper-d", "building-m"], 0.82, 1.1),
    "workshop": ("industrial", ["building-g", "building-k", "building-p", "building-t"], 0.88, 1.0),
    "factory": ("industrial", ["building-a", "building-b", "building-r", "building-l"], 0.9, 1.0),
    "warehouse": ("industrial", ["building-c", "building-m", "building-q"], 0.9, 1.0),
    "water_tower": ("industrial", ["water-tower"], 0.8, 1.0),
    # New properties and businesses (Kenney City Kits)
    "villa": ("suburban", ["building-type-f", "building-type-g", "building-type-j", "building-type-m", "building-type-t"], 0.85, 1.0),
    "condo": ("commercial", ["building-i", "building-l"], 0.88, 1.1),
    "cafe": ("commercial", ["building-c", "building-e"], 0.88, 0.9),
    "shopping_mall": ("commercial", ["building-n", "building-j"], 0.95, 0.9),
    "robotics_factory": ("industrial", ["building-d", "building-e"], 0.92, 1.0),
    # Kenney Modular Buildings samples
    "bank": ("modular", ["building-sample-tower-a", "building-sample-tower-b"], 0.85, 1.0),
    "hotel": ("modular", ["building-sample-tower-c", "building-sample-tower-d"], 0.85, 1.1),
    # Tech (Kenney Space Kit)
    "startup_hub": ("tech", ["hangar_smallA", "hangar_roundA"], 0.9, 2.2),
    "research_lab": ("tech", ["hangar_roundGlass"], 0.95, 2.0),
    "data_center": ("tech", ["hangar_largeA", "hangar_largeB"], 0.95, 2.0),
    "satellite_station": ("tech", ["satelliteDish_large", "satelliteDish_detailed"], 0.85, 1.4),
}

# Building table. Amounts per day (resources) / per month (maintenance).
B = []
def b(id, name, cat, size, cost, maint, visual, color, desc, **kw):
    B.append(dict(id=id, name=name, cat=cat, size=size, cost=cost, maint=maint, visual=visual,
                  color=color, desc=desc, **kw))

# --- Residential
b("house_small", "Family House", "res", (1, 1), 400, 4, "house", (0.92, 0.86, 0.74),
  "A detached family home with a small garden.", housing=5, growable=True,
  consumes={"electricity": 1.0, "water": 1.0, "food": 0.5})
b("townhouse", "Townhouses", "res", (2, 1), 900, 8, "townhouse", (0.85, 0.55, 0.45),
  "A row of narrow modern townhouses.", housing=14, growable=True, unlock_population=60,
  consumes={"electricity": 2.5, "water": 2.5, "food": 1.4})
b("apartment_block", "Apartment Block", "res", (2, 2), 3200, 30, "apartment", (0.93, 0.93, 0.9),
  "Five storeys of compact apartments.", housing=60, floors=5, growable=True, unlock_population=200,
  consumes={"electricity": 9.0, "water": 9.0, "food": 6.0}, upgrade_to="residential_tower", upgrade_cost=4500)
b("residential_tower", "Residential Tower", "res", (2, 2), 7500, 70, "tower", (0.75, 0.82, 0.9),
  "A high-rise with 14 floors of homes. Needs Advanced Construction.", housing=170, floors=14,
  consumes={"electricity": 26.0, "water": 24.0, "food": 17.0}, requires_tech="advanced_construction")
b("villa", "Luxury Villa", "res", (2, 2), 2400, 14, "house", (0.95, 0.9, 0.8),
  "A big house with a garden and a pool. Few residents, but they love green surroundings.", housing=10,
  green=1.0, unlock_population=150, consumes={"electricity": 3.0, "water": 3.5, "food": 1.2})
b("condo", "Condo Block", "res", (2, 2), 4200, 36, "apartment", (0.88, 0.86, 0.95),
  "Modern condos over a lobby. Lots of homes on a small plot.", housing=80, floors=6, growable=True,
  unlock_population=350, consumes={"electricity": 11.0, "water": 11.0, "food": 8.0})
# --- Commercial
b("cafe", "Café", "com", (1, 1), 900, 8, "shop", (0.85, 0.55, 0.35),
  "Coffee, cake and terrace seats. Adds a little culture to the street.", jobs=8, culture=0.3,
  growable=True, unlock_population=40, consumes={"electricity": 2.0, "water": 1.0, "goods": 0.4})
b("bank", "Bank", "com", (2, 2), 5000, 40, "office", (0.85, 0.75, 0.45),
  "Loans, savings and well-paid office jobs.", jobs=35, floors=5, unlock_population=450,
  consumes={"electricity": 8.0, "water": 2.0})
b("hotel", "Hotel", "com", (2, 2), 6500, 55, "tower", (0.8, 0.4, 0.35),
  "Rooms for visitors. Brings culture and tourists.", jobs=40, floors=9, culture=1.5, unlock_population=600,
  consumes={"electricity": 14.0, "water": 12.0, "food": 4.0})
b("shopping_mall", "Shopping Mall", "com", (3, 3), 9500, 80, "market", (0.4, 0.6, 0.85),
  "Dozens of shops under one roof: lots of jobs and goods sold.", jobs=110, culture=0.5, unlock_population=900,
  consumes={"electricity": 30.0, "water": 10.0, "goods": 12.0})
b("corner_shop", "Corner Shop", "com", (1, 1), 600, 6, "shop", (0.95, 0.45, 0.35),
  "A small neighbourhood store.", jobs=6, consumes={"electricity": 1.5, "water": 0.5, "goods": 0.6}, growable=True)
b("market_hall", "Market Hall", "com", (2, 2), 2600, 24, "market", (0.35, 0.7, 0.65),
  "A covered market with many stalls.", jobs=30, consumes={"electricity": 6.0, "water": 3.0, "goods": 3.0},
  growable=True, unlock_population=150)
b("office_tower", "Office Tower", "com", (2, 2), 6800, 60, "office", (0.45, 0.65, 0.85),
  "Glass office tower for services and finance.", jobs=140, floors=10,
  consumes={"electricity": 22.0, "water": 8.0}, requires_tech="advanced_construction")
# --- Industrial
b("farm", "Farm", "ind", (3, 3), 1500, 12, "farm", (0.85, 0.75, 0.35),
  "Fields and a barn. Produces food.", jobs=12, produces={"food": 24.0},
  consumes={"water": 6.0, "electricity": 1.0}, needs_road=True)
b("workshop", "Workshop", "ind", (2, 2), 1800, 16, "workshop", (0.7, 0.7, 0.72),
  "Small industry that turns raw inputs into construction materials.", jobs=20,
  produces={"materials": 8.0}, consumes={"electricity": 6.0, "water": 3.0}, pollution=2.0, growable=True)
b("factory", "Factory", "ind", (3, 2), 5200, 48, "factory", (0.62, 0.62, 0.66),
  "Heavy manufacturing: turns materials into valuable goods. Many jobs, but noisy and polluting.", jobs=70,
  produces={"goods": 18.0}, consumes={"electricity": 25.0, "water": 12.0, "materials": 10.0}, pollution=8.0,
  unlock_population=250)
b("warehouse", "Warehouse", "ind", (2, 2), 1600, 10, "warehouse", (0.55, 0.6, 0.7),
  "Stores food, materials and goods.", jobs=6,
  storage={"food": 400.0, "materials": 400.0, "goods": 400.0}, consumes={"electricity": 2.0}, unlock_population=80)
b("robotics_factory", "Robotics Factory", "ind", (3, 2), 9000, 70, "factory", (0.55, 0.62, 0.7),
  "Automated production lines: many goods from few workers. Needs Advanced Manufacturing.", jobs=50,
  produces={"goods": 30.0}, consumes={"electricity": 30.0, "water": 8.0, "materials": 10.0}, pollution=4.0,
  requires_tech="advanced_manufacturing")
# --- Tech
b("startup_hub", "Startup Hub", "tech", (2, 2), 3500, 30, "office", (0.3, 0.75, 0.75),
  "Young tech companies in shared offices. Jobs, research and high taxes.", jobs=25, research=2.0,
  unlock_population=300, consumes={"electricity": 8.0, "water": 2.0})
b("research_lab", "Research Lab", "tech", (2, 2), 5200, 50, "office", (0.85, 0.9, 0.95),
  "Scientists in white coats. A strong source of research.", jobs=20, research=4.0,
  unlock_population=500, consumes={"electricity": 10.0, "water": 4.0})
b("data_center", "Data Center", "tech", (2, 2), 7000, 40, "warehouse", (0.35, 0.38, 0.45),
  "Racks of servers: few jobs but very high taxes. Uses a lot of power and water for cooling.", jobs=12,
  research=1.5, unlock_population=800, consumes={"electricity": 40.0, "water": 10.0})
b("satellite_station", "Satellite Station", "tech", (2, 2), 6000, 45, "office", (0.9, 0.92, 0.95),
  "Dishes that talk to space. Research, and visitors love it.", jobs=10, research=3.0, culture=1.5,
  unlock_population=700, consumes={"electricity": 12.0, "water": 1.0})
b("tech_campus", "Tech Campus", "tech", (3, 3), 16000, 120, "office", (0.25, 0.65, 0.7),
  "A huge glass campus for a tech giant. Lots of jobs and research. Needs Advanced Manufacturing.", jobs=120,
  floors=7, research=9.0, culture=1.0, unlock_population=1200, requires_tech="advanced_manufacturing",
  consumes={"electricity": 30.0, "water": 12.0})
# --- Public services
b("town_hall", "Town Hall", "srv", (2, 2), 0, 40, "town_hall", (0.93, 0.9, 0.82),
  "The seat of your administration. Every city has exactly one.", jobs=15, unique=True,
  consumes={"electricity": 3.0, "water": 2.0}, culture=1.0)
b("clinic", "Health Clinic", "srv", (2, 2), 2800, 45, "clinic", (0.95, 0.95, 0.97),
  "Keeps citizens healthy in its neighbourhood.", jobs=20, service="health", service_radius=12, unlock_population=60,
  consumes={"electricity": 5.0, "water": 4.0})
b("school", "School", "srv", (3, 2), 3400, 50, "school", (0.95, 0.8, 0.45),
  "Educates the children of nearby homes and adds a little research.", jobs=25, service="education",
  service_radius=14, research=1.5, unlock_population=100,
  consumes={"electricity": 5.0, "water": 4.0}, culture=0.5)
b("fire_station", "Fire Station", "srv", (2, 2), 2400, 38, "fire_station", (0.85, 0.22, 0.2),
  "Protects buildings from fires and industrial accidents.", jobs=18, service="fire", service_radius=14, unlock_population=120,
  consumes={"electricity": 3.0, "water": 6.0})
b("police_station", "Police Station", "srv", (2, 2), 2400, 38, "police", (0.25, 0.4, 0.8),
  "Keeps the neighbourhood safe.", jobs=18, service="safety", service_radius=14, unlock_population=120,
  consumes={"electricity": 3.0, "water": 2.0})
b("university", "University", "srv", (3, 3), 9000, 110, "university", (0.75, 0.5, 0.35),
  "Higher education and the city's main source of research.", jobs=60, service="education",
  service_radius=20, research=6.0, unlock_population=600, consumes={"electricity": 12.0, "water": 6.0}, culture=3.0)
b("hospital", "Hospital", "srv", (3, 3), 8000, 120, "hospital", (0.95, 0.96, 0.98),
  "Large hospital covering a wide area. Needs Modern Healthcare.", jobs=80, service="health", service_radius=26,
  requires_tech="modern_healthcare", consumes={"electricity": 14.0, "water": 10.0})
# --- Parks
b("pocket_park", "Pocket Park", "park", (1, 1), 250, 2, "park_small", (0.4, 0.75, 0.35),
  "A small green corner with trees and benches.", green=2.0, needs_road=False, culture=0.3)
b("plaza", "City Plaza", "park", (2, 2), 1200, 8, "plaza", (0.85, 0.82, 0.75),
  "A paved square with a fountain. People love it.", green=3.0, needs_road=False, unlock_population=50, culture=1.0)
b("central_park", "Central Park", "park", (3, 3), 2600, 18, "park_large", (0.35, 0.7, 0.35),
  "A big park with a pond and walking paths.", green=9.0, needs_road=False, unlock_population=300, culture=2.0)
# --- Utilities
b("coal_plant", "Coal Power Plant", "util", (3, 3), 6000, 70, "power_coal", (0.5, 0.5, 0.55),
  "Cheap, reliable electricity — and a lot of pollution.", jobs=35, produces={"electricity": 120.0},
  consumes={"water": 10.0}, pollution=14.0)
b("wind_turbine", "Wind Turbine", "util", (1, 1), 2200, 10, "wind", (0.95, 0.95, 0.97),
  "Clean but modest electricity. Needs Renewable Energy.", jobs=1, produces={"electricity": 14.0},
  requires_tech="renewable_energy", needs_road=False)
b("solar_farm", "Solar Farm", "util", (2, 2), 3600, 12, "solar", (0.2, 0.3, 0.55),
  "Clean electricity from the sun. Needs Renewable Energy.", jobs=2, produces={"electricity": 30.0},
  requires_tech="renewable_energy", needs_road=False)
b("water_pump", "Water Pump", "util", (1, 1), 1400, 14, "water_pump", (0.3, 0.6, 0.9),
  "Pumps water from the river. Must be built next to water.", jobs=4, produces={"water": 60.0},
  consumes={"electricity": 4.0}, placement="water")
b("water_tower", "Water Tower", "util", (1, 1), 900, 5, "water_tower", (0.75, 0.85, 0.95),
  "Stores water to smooth out demand peaks.", storage={"water": 300.0}, needs_road=False)
b("builder_hut", "Builder's Hut", "util", (1, 1), 2500, 5, "workshop", (0.95, 0.6, 0.25),
  "Home of one more builder: one more building or upgrade at the same time.", needs_road=False)
b("treasury", "Treasury", "util", (2, 2), 3000, 15, "town_hall", (0.95, 0.82, 0.45),
  "A strong vault: raises how much money your city can hold (more per level).", jobs=4)
b("landfill", "Landfill", "util", (3, 3), 1800, 22, "landfill", (0.5, 0.45, 0.35),
  "Takes the city's waste. Smelly and a bit polluting.", jobs=8, service="waste", capacity=900, pollution=4.0)
b("recycling_center", "Recycling Centre", "util", (2, 2), 4200, 40, "recycling", (0.3, 0.65, 0.45),
  "Clean waste processing that also recovers materials. Needs Environmental Technology.", jobs=20,
  service="waste", capacity=1200, produces={"materials": 4.0}, consumes={"electricity": 6.0},
  requires_tech="environmental_tech", pollution=0.5)
# --- Wonders: unique in the whole region (rivals race you), take time to build, big permanent bonuses.
b("great_pyramid", "Great Pyramid", "wonder", (3, 3), 12000, 20, "pyramid", (0.92, 0.82, 0.6),
  "An eternal monument. Construction materials go 25% further.", culture=6.0, build_days=60,
  effects={"material_use": 0.75}, unlock_population=150, needs_road=False, unique=True)
b("hanging_gardens", "Hanging Gardens", "wonder", (3, 3), 15000, 30, "gardens", (0.45, 0.75, 0.4),
  "Terraces overflowing with plants. Citizens +6 satisfaction.", culture=6.0, build_days=70,
  effects={"satisfaction_bonus": 6.0}, green=10.0, unlock_population=250, needs_road=False, unique=True)
b("colossus", "Colossus", "wonder", (2, 2), 14000, 25, "colossus", (0.75, 0.55, 0.3),
  "A bronze giant guarding the river trade. Exports sell for 30% more.", culture=5.0, build_days=65,
  effects={"export_price": 1.3}, placement="water", unlock_population=200, needs_road=False, unique=True)
b("great_library", "Great Library", "wonder", (3, 3), 18000, 35, "library", (0.93, 0.9, 0.82),
  "All the knowledge of the region. Research +30%.", culture=8.0, build_days=80,
  effects={"research": 1.3}, unlock_population=300, unique=True)
b("grand_bazaar", "Grand Bazaar", "wonder", (3, 3), 20000, 40, "bazaar", (0.85, 0.6, 0.35),
  "A legendary market under a hundred domes. Commercial income +20%.", culture=7.0, build_days=80,
  effects={"commercial_income": 1.2}, unlock_population=400, unique=True)
b("colosseum", "Colosseum", "wonder", (3, 3), 24000, 45, "colosseum", (0.88, 0.8, 0.66),
  "Games and spectacles: +5 satisfaction and tourism +25%.", culture=10.0, build_days=90,
  effects={"satisfaction_bonus": 5.0, "tourism": 1.25}, unlock_population=550, unique=True)
b("statue_of_unity", "Statue of Unity", "wonder", (2, 2), 26000, 40, "statue", (0.45, 0.72, 0.62),
  "A beacon of welcome by the river. Population growth +30%.", culture=9.0, build_days=90,
  effects={"growth": 1.3}, placement="water", unlock_population=700, needs_road=False, unique=True)
b("iron_tower", "Iron Tower", "wonder", (2, 2), 34000, 50, "iron_tower", (0.45, 0.4, 0.38),
  "A daring lattice of iron. Tourism +60%.", culture=18.0, build_days=110,
  effects={"tourism": 1.6}, unlock_population=1000, requires_tech="advanced_construction", unique=True)
b("space_center", "Space Center", "wonder", (3, 3), 60000, 90, "space_center", (0.9, 0.92, 0.95),
  "Reach for the stars. Research +50% and huge culture.", culture=30.0, build_days=150,
  effects={"research": 1.5}, unlock_population=2000, requires_tech="advanced_manufacturing", unique=True)
b("defense_command", "Defense Command", "srv", (2, 2), 6000, 80, "defense", (0.4, 0.45, 0.35),
  "Military headquarters. Raises defense strength against hostile neighbours.", jobs=40,
  service="defense", capacity=60, unlock_population=200, consumes={"electricity": 6.0, "water": 3.0})
# --- Roads
b("road", "Road", "road", (1, 1), 40, 1, "road", (0.25, 0.26, 0.29),
  "Two-lane street. Drag to build a line. Buildings need road access.", needs_road=False)


def color(c):
    return f"Color({c[0]}, {c[1]}, {c[2]}, 1)"


def dict_lit(d):
    if not d:
        return "{}"
    return "{\n" + ",\n".join(f'"{k}": {float(v)}' for k, v in d.items()) + "\n}"


RIVALS = [
    # id, city, leader, personality, colour, angle (deg, 0 = north), population, military, description
    ("valoria", "Valoria", "Queen Isadora", "merchant", (0.95, 0.75, 0.3), 40, 900, 30,
     "A wealthy trading republic up the river. Loves deals, hates embargoes."),
    ("korvath", "Korvath", "Marshal Brann", "warlord", (0.9, 0.35, 0.3), 160, 700, 70,
     "A proud fortress city. Respects strength; demands tribute from the weak."),
    ("lumen", "Lumen", "Archon Seline", "builder", (0.55, 0.75, 1.0), 270, 800, 25,
     "A city of scholars and architects, racing everyone for the great wonders."),
]


def write_building(x):
    m = MODELS.get(x["id"])
    ext = []
    if m:
        kit, files, fill, height = m
        for i, f in enumerate(files):
            ext.append(f'[ext_resource type="PackedScene" path="res://assets/buildings/{kit}/{f}.glb" id="m{i}"]')
    lines = [
        f'[gd_resource type="Resource" script_class="BuildingDef" load_steps={2 + len(ext)} format=3]',
        "",
        '[ext_resource type="Script" path="res://scripts/construction/building_def.gd" id="1"]',
        *ext,
        "",
        "[resource]",
        'script = ExtResource("1")',
        f'id = &"{x["id"]}"',
        f'display_name = "{x["name"]}"',
        f'description = "{x["desc"]}"',
        f'category = {CAT[x["cat"]]}',
        f'footprint = Vector2i({x["size"][0]}, {x["size"][1]})',
        f'placement = {PLACE[x.get("placement", "any")]}',
        f'unique = {str(x.get("unique", False)).lower()}',
        f'needs_road = {str(x.get("needs_road", True)).lower()}',
        f'build_cost = {x["cost"]}',
        f'maintenance = {x["maint"]}',
        f'housing = {x.get("housing", 0)}',
        f'jobs = {x.get("jobs", 0)}',
        f'produces = {dict_lit(x.get("produces", {}))}',
        f'consumes = {dict_lit(x.get("consumes", {}))}',
        f'storage = {dict_lit(x.get("storage", {}))}',
        f'pollution = {float(x.get("pollution", 0))}',
        f'green = {float(x.get("green", 0))}',
        f'service = &"{x.get("service", "")}"',
        f'service_radius = {x.get("service_radius", 0)}',
        f'requires_tech = &"{x.get("requires_tech", "")}"',
        f'upgrade_to = &"{x.get("upgrade_to", "")}"',
        f'upgrade_cost = {x.get("upgrade_cost", 0)}',
        f'visual = &"{x["visual"]}"',
        f'color = {color(x["color"])}',
        f'floors = {x.get("floors", 1)}',
        f'growable = {str(x.get("growable", False)).lower()}',
        f'unlock_population = {x.get("unlock_population", 0)}',
        f'research = {float(x.get("research", 0))}',
        f'capacity = {x.get("capacity", 0)}',
        f'material_cost = {x.get("material_cost", round(x["cost"] / 120))}',
        f'build_days = {x.get("build_days", 0)}',
        f'culture = {float(x.get("culture", 0))}',
        f'effects = {dict_lit(x.get("effects", {}))}',
    ]
    if m:
        lines.append("models = Array[PackedScene]([" + ", ".join(f'ExtResource("m{i}")' for i in range(len(m[1]))) + "])")
        lines.append(f"model_fill = {m[2]}")
        lines.append(f"model_height = {m[3]}")
    with open(f"data/buildings/{x['id']}.tres", "w") as f:
        f.write("\n".join(lines) + "\n")


def write_resource(r):
    id_, name, unit, storable, col, desc = r
    lines = [
        '[gd_resource type="Resource" script_class="ResourceDef" load_steps=2 format=3]',
        "",
        '[ext_resource type="Script" path="res://scripts/resources/resource_def.gd" id="1"]',
        "",
        "[resource]",
        'script = ExtResource("1")',
        f'id = &"{id_}"',
        f'display_name = "{name}"',
        f'unit = "{unit}"',
        f'storable = {str(storable).lower()}',
        f"color = {color(col)}",
        f'description = "{desc}"',
    ]
    with open(f"data/resources/{id_}.tres", "w") as f:
        f.write("\n".join(lines) + "\n")


TECHS = [
    # id, name, desc, cost, points, requires, effects, color
    ("improved_power", "Improved Power Generation", "Better turbines: all power plants produce 25% more electricity.",
     3000, 120, [], {"electricity_production": 1.25}, (1.0, 0.85, 0.3)),
    ("efficient_water", "Efficient Water Systems", "Low-loss pipes: the whole city uses 20% less water.",
     2500, 120, [], {"water_consumption": 0.8}, (0.3, 0.7, 1.0)),
    ("advanced_construction", "Advanced Construction", "Steel and glass high-rises: unlocks Residential Towers and Office Towers. Construction needs 20% fewer materials.",
     5000, 220, [], {"material_use": 0.8}, (0.75, 0.8, 0.9)),
    ("advanced_manufacturing", "Advanced Manufacturing", "Automation: factories and workshops produce 30% more.",
     6000, 260, ["improved_power"], {"industrial_output": 1.3}, (1.0, 0.65, 0.3)),
    ("better_transport", "Better Transportation", "Smarter traffic and bus lanes: shops and offices earn 15% more, roads cost less to maintain.",
     4000, 200, [], {"commercial_income": 1.15, "road_maintenance": 0.6}, (0.7, 0.7, 0.75)),
    ("renewable_energy", "Renewable Energy", "Unlocks Wind Turbines and Solar Farms.",
     5500, 240, ["improved_power"], {}, (0.4, 0.9, 0.5)),
    ("environmental_tech", "Environmental Technology", "Filters and recycling: industrial pollution -35%, unlocks the Recycling Centre.",
     6500, 280, ["renewable_energy"], {"pollution": 0.65}, (0.35, 0.8, 0.55)),
    ("modern_healthcare", "Modern Healthcare", "Unlocks the Hospital. Citizens are a bit happier.",
     5000, 240, [], {"satisfaction_bonus": 3.0}, (0.95, 0.45, 0.5)),
]

E = []
def ev(id, title, text, trigger, choices, chance=0.1, min_day=60, cooldown=180, min_pop=0):
    E.append(dict(id=id, title=title, text=text, trigger=trigger, choices=choices, chance=chance,
                  min_day=min_day, cooldown=cooldown, min_pop=min_pop))

ev("power_shortage", "Electricity shortage", "Demand is higher than the grid can supply. Homes and businesses are losing power.",
   "power_shortage", [
    dict(label="Import power from the region", detail="Buy 60 MW for 90 days. Costs 120 per day.",
         effects={"electricity_import": 60, "daily_cost": 120, "duration": 90}),
    dict(label="Raise electricity prices", detail="Everyone uses 15% less power for 120 days, but people are unhappy (-6).",
         effects={"electricity_consumption": 0.85, "satisfaction": -6, "duration": 120}),
    dict(label="Ration industry", detail="Industry uses 40% less power for 60 days, but produces 30% less.",
         effects={"industrial_power": 0.6, "industrial_output": 0.7, "duration": 60}),
    dict(label="Fund renewables", detail="Pay 4,000 now: +40 research points and a free wind turbine if Renewable Energy is known.",
         effects={"money": -4000, "research": 40, "build": "wind_turbine"}),
   ], min_day=10, cooldown=120)
ev("water_shortage", "Water shortage", "Taps are running dry in parts of the city.",
   "water_shortage", [
    dict(label="Emergency water trucks", detail="Import 50 m³/day for 60 days at 90 per day.",
         effects={"water_import": 50, "daily_cost": 90, "duration": 60}),
    dict(label="Water restrictions", detail="Consumption -20% for 90 days, satisfaction -5.",
         effects={"water_consumption": 0.8, "satisfaction": -5, "duration": 90}),
    dict(label="Do nothing", detail="Hope it rains. Shortages continue.", effects={}),
   ], min_day=10, cooldown=120)
ev("recession", "Economic recession", "A regional recession hits. Shops and factories are struggling.",
   "random", [
    dict(label="Stimulus package", detail="Pay 6,000 now; business income only drops 10% for 90 days.",
         effects={"money": -6000, "commercial_income": 0.9, "industrial_income": 0.9, "duration": 90}),
    dict(label="Cut public spending", detail="Maintenance -25% for 90 days, business income -30%, satisfaction -8.",
         effects={"maintenance": 0.75, "commercial_income": 0.7, "industrial_income": 0.7, "satisfaction": -8, "duration": 90}),
    dict(label="Ride it out", detail="Business income -30% for 120 days.",
         effects={"commercial_income": 0.7, "industrial_income": 0.7, "duration": 120}),
   ], chance=0.06, min_day=300, cooldown=400, min_pop=200)
ev("population_boom", "Population boom", "Word is out: your city is a great place to live! Families want to move in.",
   "boom", [
    dict(label="Welcome them", detail="Growth +60% for 60 days. Make sure there are homes and jobs!",
         effects={"growth": 1.6, "duration": 60}),
    dict(label="Housing programme", detail="Pay 5,000: growth +60% and +5 satisfaction for 60 days.",
         effects={"money": -5000, "growth": 1.6, "satisfaction": 5, "duration": 60}),
   ], chance=0.12, min_day=120, cooldown=300, min_pop=100)
ev("industrial_accident", "Industrial accident", "A fire broke out at an industrial site. Production is halted while it is investigated.",
   "accident", [
    dict(label="Pay for a full clean-up", detail="Pay 3,500. Industry output -20% for 20 days.",
         effects={"money": -3500, "industrial_output": 0.8, "duration": 20}),
    dict(label="Quick reopening", detail="Free, but industry output -10% and pollution +30% for 90 days, satisfaction -4.",
         effects={"industrial_output": 0.9, "pollution": 1.3, "satisfaction": -4, "duration": 90}),
   ], chance=0.08, min_day=90, cooldown=200, min_pop=50)
ev("infrastructure_failure", "Water main burst", "An old water main burst under the city. Water production has dropped.",
   "random", [
    dict(label="Emergency repairs", detail="Pay 2,500. Water production -30% for 10 days.",
         effects={"money": -2500, "water_production": 0.7, "duration": 10}),
    dict(label="Patch it slowly", detail="Free, but water production -30% for 60 days.",
         effects={"water_production": 0.7, "duration": 60}),
   ], chance=0.06, min_day=150, cooldown=250, min_pop=150)
ev("pollution_crisis", "Smog alert", "Air quality has become dangerous. Residents are angry.",
   "pollution", [
    dict(label="Temporary industry shutdown", detail="Industry output -50% and pollution -60% for 30 days.",
         effects={"industrial_output": 0.5, "pollution": 0.4, "duration": 30}),
    dict(label="Plant trees city-wide", detail="Pay 4,000: pollution -25% for 180 days, +3 satisfaction.",
         effects={"money": -4000, "pollution": 0.75, "satisfaction": 3, "duration": 180}),
    dict(label="Ignore it", detail="Satisfaction -10 for 90 days.", effects={"satisfaction": -10, "duration": 90}),
   ], min_day=60, cooldown=200)
ev("unemployment", "Rising unemployment", "Too many citizens are out of work.",
   "unemployment", [
    dict(label="Business tax break", detail="Commercial & industrial income -20% for 90 days, but businesses hire: jobs +20%.",
         effects={"commercial_income": 0.8, "industrial_income": 0.8, "jobs": 1.2, "duration": 90}),
    dict(label="Public works programme", detail="Pay 150 per day for 60 days: unemployment pain halved (+5 satisfaction).",
         effects={"daily_cost": 150, "satisfaction": 5, "duration": 60}),
    dict(label="Do nothing", detail="Some people will move away.", effects={"growth": 0.6, "duration": 60}),
   ], min_day=60, cooldown=200, min_pop=100)


def gd_value(v):
    if isinstance(v, bool):
        return str(v).lower()
    if isinstance(v, (int, float)):
        return str(v)
    if isinstance(v, str):
        return '"' + v.replace('"', '\\"') + '"'
    if isinstance(v, dict):
        return "{" + ", ".join(f'"{k}": {gd_value(x)}' for k, x in v.items()) + "}"
    if isinstance(v, list):
        return "[" + ", ".join(gd_value(x) for x in v) + "]"
    raise ValueError(v)


def write_rival(r):
    id_, city, leader, pers, col, angle, pop, mil, desc = r
    lines = [
        '[gd_resource type="Resource" script_class="RivalDef" load_steps=2 format=3]', "",
        '[ext_resource type="Script" path="res://scripts/diplomacy/rival_def.gd" id="1"]', "",
        "[resource]", 'script = ExtResource("1")',
        f'id = &"{id_}"', f'city_name = "{city}"', f'leader = "{leader}"', f'personality = &"{pers}"',
        f"color = {color(col)}", f"angle = {float(angle)}", f"start_population = {pop}", f"military = {mil}",
        f'description = "{desc}"',
    ]
    with open(f"data/rivals/{id_}.tres", "w") as f:
        f.write("\n".join(lines) + "\n")


def write_tech(t):
    id_, name, desc, cost, pts, req, eff, col = t
    lines = [
        '[gd_resource type="Resource" script_class="TechDef" load_steps=2 format=3]', "",
        '[ext_resource type="Script" path="res://scripts/research/tech_def.gd" id="1"]', "",
        "[resource]", 'script = ExtResource("1")',
        f'id = &"{id_}"', f'display_name = "{name}"', f'description = "{desc}"',
        f"cost = {cost}", f"points = {float(pts)}",
        "requires = Array[StringName]([" + ", ".join(f'&"{r}"' for r in req) + "])",
        f"effects = {gd_value({k: float(v) for k, v in eff.items()})}", f"color = {color(col)}",
    ]
    with open(f"data/technologies/{id_}.tres", "w") as f:
        f.write("\n".join(lines) + "\n")


def write_event(e):
    choices = []
    for c in e["choices"]:
        eff = {k: (float(v) if isinstance(v, (int, float)) and not isinstance(v, bool) else v) for k, v in c["effects"].items()}
        choices.append({"label": c["label"], "detail": c["detail"], "effects": eff})
    lines = [
        '[gd_resource type="Resource" script_class="EventDef" load_steps=2 format=3]', "",
        '[ext_resource type="Script" path="res://scripts/events/event_def.gd" id="1"]', "",
        "[resource]", 'script = ExtResource("1")',
        f'id = &"{e["id"]}"', f'title = "{e["title"]}"', f'text = "{e["text"]}"',
        f'trigger = &"{e["trigger"]}"', f'chance = {float(e["chance"])}', f'min_day = {e["min_day"]}',
        f'cooldown_days = {e["cooldown"]}', f'min_population = {e["min_pop"]}',
        "choices = Array[Dictionary](" + gd_value(choices) + ")",
    ]
    with open(f"data/events/{e['id']}.tres", "w") as f:
        f.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    os.makedirs("data/buildings", exist_ok=True)
    os.makedirs("data/resources", exist_ok=True)
    for x in B:
        write_building(x)
    for r in RESOURCES:
        write_resource(r)
    os.makedirs("data/technologies", exist_ok=True)
    os.makedirs("data/events", exist_ok=True)
    for t in TECHS:
        write_tech(t)
    for e in E:
        write_event(e)
    os.makedirs("data/rivals", exist_ok=True)
    for r in RIVALS:
        write_rival(r)
    print(f"wrote {len(B)} buildings, {len(RESOURCES)} resources, {len(TECHS)} technologies, {len(E)} events")
