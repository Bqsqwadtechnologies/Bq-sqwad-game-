extends RefCounted
class_name BQLandlyPlaces
## Every named place in Landly City with its exact world position (metres, y up, north = +z).
## Used by the full map (scripts/city_map.gd), distances, waypoints and the soundscape.
## "photo" = file in assets/world/landly_city/reference_photos/ the place was built from.
## World playable area is x,z in [-270, 270] with the sea west of x=-240 and a harbour in the south-west
## (invisible walls at the edge and the water). The LANDLY hill sign stands outside it at z=560; map_pos()
## clamps such places to the map edge.

const WORLD_HALF := 430.0   # Dec 2026 batch 3: east strip to x = 430 and south strip to z = -430 (batch 2 was 270)
const SHORE_X := -240.0
const HARBOUR := -165.0      # south-west harbour: water where x < -165 and z < -165

const PLACES := [
	{"id": "spawn", "name": "Spawn Point", "pos": Vector3(0, 0, -34), "kind": "service", "color": Color(0.3, 0.9, 1.0), "info": "Where heroes enter Landly City."},
	{"id": "hq", "name": "BQ SQWAD HQ", "pos": Vector3(0, 0, 42), "kind": "landmark", "color": Color(0.25, 0.7, 1.0), "info": "Headquarters at the north end of the avenue."},
	{"id": "mission", "name": "Mission Park", "pos": Vector3(38, 0, 38), "kind": "park", "color": Color(0.4, 0.85, 0.4), "info": "Park with fountain, mission point."},
	{"id": "training", "name": "Training Ground", "pos": Vector3(-38, 0, 38), "kind": "service", "color": Color(1.0, 0.7, 0.3), "info": "Hero training ground."},
	{"id": "arena", "name": "Tactical Arena", "pos": Vector3(-36, 0, -36), "kind": "danger", "color": Color(1.0, 0.35, 0.3), "info": "Overlord Vortex boss arena."},
	{"id": "market", "name": "Boulevard Market", "pos": Vector3(26, 0, -26), "kind": "shop", "color": Color(1.0, 0.8, 0.3), "info": "Market stalls and shops."},
	{"id": "defence", "name": "Defence Compound", "pos": Vector3(48, 0, -48), "kind": "service", "color": Color(0.7, 0.75, 0.8), "info": "Defence force compound."},
	{"id": "club", "name": "Club Verde", "pos": Vector3(12.4, 0, -47), "kind": "fun", "color": Color(0.2, 1.0, 0.5), "info": "Green neon club. ENTER CLUB at the door."},
	{"id": "boulevard", "name": "Monorail Boulevard", "pos": Vector3(-20, 0, 0), "kind": "transit", "color": Color(0.35, 0.8, 1.0), "info": "Main boulevard: Landly City electric buses below, monorail above.", "photo": "grok_1789481912498.jpg"},
	{"id": "station_west", "name": "Landly Central Station", "pos": Vector3(-40, 0, 0), "kind": "transit", "color": Color(0.35, 0.8, 1.0), "info": "Monorail station over the boulevard.", "photo": "grok_1789481912498.jpg"},
	{"id": "station_east", "name": "Downtown Station", "pos": Vector3(100, 0, 0), "kind": "transit", "color": Color(0.35, 0.8, 1.0), "info": "Monorail station by the glass towers.", "photo": "grok_1789481912498.jpg"},
	{"id": "cafe_row", "name": "Café Row", "pos": Vector3(39, 0, 12), "kind": "food", "color": Color(1.0, 0.6, 0.35), "info": "Pavement cafés under the palms.", "photo": "grok_1789481899017.jpg"},
	{"id": "gate", "name": "Welcome Home Gate", "pos": Vector3(0, 0, -94), "kind": "landmark", "color": Color(1.0, 0.85, 0.35), "info": "LANDLY CITY — WELCOME HOME. City entrance arch.", "photo": "grok_1789481894997.jpg"},
	{"id": "college", "name": "Landly College", "pos": Vector3(-96, 0, -40), "kind": "landmark", "color": Color(0.6, 0.85, 1.0), "info": "Landly College. Walk in through the glass atrium doors (east side).", "photo": "grok_1789481886855.jpg"},
	{"id": "atrium", "name": "College Atrium Doors", "pos": Vector3(-74.5, 0, -40), "kind": "door", "color": Color(0.6, 0.85, 1.0), "info": "ENTER ATRIUM: the glass lobby inside Landly College.", "photo": "grok_1789481907180.jpg"},
	{"id": "landly_tower", "name": "Landly Tower", "pos": Vector3(-110, 0, 24), "kind": "landmark", "color": Color(0.95, 0.95, 1.0), "info": "Observation tower with the blue glass crown."},
	{"id": "villas", "name": "Landly Villas", "pos": Vector3(-101, 0, 80), "kind": "home", "color": Color(0.5, 1.0, 0.7), "info": "Villas with pools and palms — hero homes.", "photo": "IMG-20261212-WA0028.jpg"},
	{"id": "grand_arch", "name": "Grand Arch", "pos": Vector3(-112, 0, -112), "kind": "landmark", "color": Color(1.0, 0.85, 0.5), "info": "Ornate Landly City arch by the waterfront.", "photo": "grok_1789481903780.jpg"},
	{"id": "heritage_hall", "name": "Heritage Hall", "pos": Vector3(-136, 0, -112), "kind": "landmark", "color": Color(1.0, 0.85, 0.5), "info": "Domed hall beside the Grand Arch.", "photo": "grok_1789481903780.jpg"},
	{"id": "waterfront", "name": "Waterfront Promenade", "pos": Vector3(-112, 0, -136), "kind": "park", "color": Color(0.3, 0.7, 1.0), "info": "Promenade and water along the south-west shore.", "photo": "grok_1789481903780.jpg"},
	{"id": "airfield", "name": "Landly Airfield", "pos": Vector3(112, 0, 120), "kind": "transit", "color": Color(0.85, 0.9, 1.0), "info": "Runway, hangar and heliport. Helicopters and jets come and go.", "photo": "grok_1789481912498.jpg"},
	{"id": "heliport", "name": "Heliport", "pos": Vector3(98, 0, 100), "kind": "transit", "color": Color(0.85, 0.9, 1.0), "info": "Helicopter pads H1 and H2.", "photo": "grok_1789481912498.jpg"},
	{"id": "landly_auto", "name": "Landly Auto", "pos": Vector3(110, 0, -134), "kind": "shop", "color": Color(1.0, 0.3, 0.8), "info": "Neon supercar showroom.", "photo": "IMG-20261212-WA0031.jpg"},
	{"id": "district_one", "name": "District One", "pos": Vector3(100, 0, -70), "kind": "landmark", "color": Color(0.7, 0.5, 1.0), "info": "Downtown glass towers, neon at night.", "photo": "IMG-20261212-WA0031.jpg"},
	{"id": "hill_sign", "name": "LANDLY Hill Sign", "pos": Vector3(0, 52, 560), "kind": "landmark", "color": Color(1.0, 1.0, 1.0), "info": "The LANDLY letters on the hills far north of the city.", "photo": "grok_1789481903780.jpg"},
	# --- Dec 2026 photo batch 2 (built in tools/city_builder/expansion_districts.py) ---
	{"id": "transit_square", "name": "Transit Square", "pos": Vector3(8, 0, -205), "kind": "transit", "color": Color(0.35, 0.8, 1.0), "info": "Busy crossing with the Daily Mart, blue city buses and cyclists.", "photo": "IMG-20261212-WA0032.jpg"},
	{"id": "landly_avenue", "name": "Landly Avenue", "pos": Vector3(130, 0, -205), "kind": "shop", "color": Color(1.0, 0.8, 0.3), "info": "Luxury shopping avenue with palms and glowing boutiques.", "photo": "IMG-20261212-WA0039.jpg"},
	{"id": "financial", "name": "Financial District", "pos": Vector3(215, 0, 8), "kind": "landmark", "color": Color(0.7, 0.5, 1.0), "info": "Glass skyscrapers, the LANDLY CITY sign and Central Plaza.", "photo": "IMG-20261212-WA0033.jpg"},
	{"id": "casino", "name": "Landly City Casino & Hotel", "pos": Vector3(210, 0, 109), "kind": "fun", "color": Color(1.0, 0.3, 0.8), "info": "Neon casino and hotel towers. Best at night.", "photo": "IMG-20261212-WA0037.jpg"},
	{"id": "police", "name": "Police Precinct 12", "pos": Vector3(226, 0, -113), "kind": "service", "color": Color(0.35, 0.55, 1.0), "info": "Landly City Police HQ with patrol SUVs and motorbikes.", "photo": "IMG-20261212-WA0041.jpg"},
	{"id": "hospital", "name": "General Hospital", "pos": Vector3(186, 0, -62), "kind": "service", "color": Color(1.0, 0.3, 0.3), "info": "Landly City General Hospital: emergency bays, ambulances and rooftop helipad.", "photo": "IMG-20261212-WA0042.jpg"},
	{"id": "library", "name": "College Library Square", "pos": Vector3(-70, 0, 215), "kind": "park", "color": Color(0.6, 0.85, 1.0), "info": "Landly College Library, fountain, lawns, cafés and students.", "photo": "IMG-20261212-WA0038.jpg"},
	{"id": "airport", "name": "Landly Private Jet Terminal", "pos": Vector3(95, 0, 178), "kind": "transit", "color": Color(0.85, 0.9, 1.0), "info": "Private jets and helicopters. Big flights leave from Landly International Airport in the east.", "photo": "IMG-20261212-WA0040.jpg"},
	{"id": "cargo_port", "name": "Cargo Port", "pos": Vector3(-150, 0, -210), "kind": "transit", "color": Color(0.9, 0.6, 0.3), "info": "Container cranes, ships and stacked containers.", "photo": "IMG-20261212-WA0040.jpg"},
	{"id": "beachfront", "name": "Beachfront Boardwalk & Marina", "pos": Vector3(-215, 0, -60), "kind": "park", "color": Color(0.3, 0.7, 1.0), "info": "Colourful beach houses, boardwalk, boats and marina.", "photo": "IMG-20261212-WA0035.jpg"},
	{"id": "cliffside", "name": "Cliffside Estates", "pos": Vector3(-205, 0, 190), "kind": "home", "color": Color(0.5, 1.0, 0.7), "info": "Sea-view villas, pools and the stone castle above the yachts.", "photo": "IMG-20261212-WA0034.jpg"},
	# --- Dec 2026 photo batch 3 (built at runtime in scripts/landly_batch3.gd; east strip x 270..430, south strip z -270..-430) ---
	{"id": "intl_airport", "name": "Landly International Airport", "pos": Vector3(334, 0, -330), "kind": "transit", "color": Color(0.55, 0.8, 1.0), "info": "Glass terminal, control tower, gates with airliners and a jet taking off and landing.", "photo": "IMG-20261212-WA0043.jpg"},
	{"id": "stadium", "name": "Landly City Stadium", "pos": Vector3(362, 0, 205), "kind": "fun", "color": Color(0.4, 0.75, 1.0), "info": "Floodlit stadium, full car park and crowds of fans. Shines at night.", "photo": "IMG-20261212-WA0044.jpg"},
	{"id": "city_hall", "name": "City Hall", "pos": Vector3(363, 0, 72), "kind": "landmark", "color": Color(0.95, 0.9, 0.7), "info": "Domed City Hall with columns, plaza fountain and flags.", "photo": "IMG-20261212-WA0045.jpg"},
	{"id": "fire_station", "name": "Landly City Fire Station", "pos": Vector3(305, 0, 26), "kind": "service", "color": Color(1.0, 0.25, 0.15), "info": "Fire Station 1: engines roll out on calls with lights flashing.", "photo": "IMG-20261212-WA0045.jpg"},
	{"id": "harbour", "name": "Landly Harbour & Marina", "pos": Vector3(-150, 0, -340), "kind": "transit", "color": Color(1.0, 0.65, 0.3), "info": "Cargo ships, working cranes, marina boats and waterfront restaurants.", "photo": "IMG-20261212-WA0046.jpg"},
	{"id": "central_park", "name": "Central City Park", "pos": Vector3(218, 0, -362), "kind": "park", "color": Color(0.35, 0.85, 0.4), "info": "Lake with footbridge and paddle boats, playground, paths and joggers.", "photo": "IMG-20261212-WA0047.jpg"},
	{"id": "rail_yard", "name": "Freight Rail Yard", "pos": Vector3(80, 0, -323), "kind": "transit", "color": Color(0.85, 0.55, 0.25), "info": "Freight trains on the move, wagons, warehouses and a gantry crane.", "photo": "IMG-20261212-WA0049.jpg"},
	{"id": "nightlife", "name": "Neon Strip Nightlife", "pos": Vector3(362, 0, -100), "kind": "fun", "color": Color(1.0, 0.3, 0.75), "info": "Casino, hotel tower, clubs and restaurants under neon. Best at night.", "photo": "IMG-20261212-WA0050.jpg"},
]

static func get_place(id: String) -> Dictionary:
	for p in PLACES:
		if p["id"] == id:
			return p
	return {}

static func ids() -> PackedStringArray:
	var out := PackedStringArray()
	for p in PLACES:
		out.append(p["id"])
	return out

## Map position: world x/z clamped into the playable square (for places beyond the edge).
static func map_pos(p: Dictionary) -> Vector2:
	var v: Vector3 = p["pos"]
	return Vector2(clampf(v.x, -WORLD_HALF, WORLD_HALF), clampf(v.z, -WORLD_HALF, WORLD_HALF))

static func distance_m(from: Vector3, p: Dictionary) -> float:
	var v: Vector3 = p["pos"]
	return Vector2(from.x - v.x, from.z - v.z).length()

static func distance_text(meters: float) -> String:
	if meters < 1000.0:
		return "%d m" % int(round(meters))
	return "%.1f km" % (meters / 1000.0)

static func nearest(from: Vector3, max_dist := 1e9) -> Dictionary:
	var best := {}
	var bd := max_dist
	for p in PLACES:
		var d := distance_m(from, p)
		if d < bd:
			bd = d
			best = p
	return best

## Compass direction from -> place (north = +z).
static func direction_text(from: Vector3, p: Dictionary) -> String:
	var v: Vector3 = p["pos"]
	var a := rad_to_deg(atan2(v.x - from.x, v.z - from.z))
	var names := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	return names[int(round(fposmod(a, 360.0) / 45.0)) % 8]
