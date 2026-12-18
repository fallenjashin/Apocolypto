class_name FloorPlan
extends RefCounted
## Real floor plans instead of mazes. A floor is still a grid of 6 m cells (so pathfinding,
## seeds and the tests keep working), but now the cells are grouped into CORRIDORS and ROOMS:
## a hallway runs along the west and east sides and across every third row, and the bands
## between hallways are cut into rooms (restrooms, offices, wards, shops...) that open onto a
## hallway through a doorway. Every peer builds the same plan from the same seed.
##
## Geometry is drawn on a finer grid of 1.5 m "subtiles" (4 per cell). That lets a hallway be
## 3 m wide instead of 6 m: the outer strips of a hallway cell belong to the room beside it.
##
## The plan dictionary is a superset of the old maze: {w, h, e, s} still mean "open to the
## east / south neighbour", so Floors.path / next_step / reachable_cells work unchanged.
## Extra keys: room (per cell: -1 hallway, else room index), rooms (list of room dicts),
## doors (list of [cell, dir]), sub (per subtile: region), logic (per subtile: which cell
## stands for that spot in pathfinding).

const SUB := 4                  # subtiles per cell side
const ST := 1.5                 # subtile size (CELL / SUB)
const HALL := -1                # region id of a hallway
const SOLID := -3               # region id of solid wall filler
const DOOR_W := 2.0             # doorway width (a Brute is 1.3 m)
const DOOR_H := 2.5
const DEEP_ROOM := 0.35         # chance a 2-row band gets one deep room instead of two shallow ones
const SECOND_DOOR := 0.25       # chance a room gets a second doorway (makes loops for chases)

## What each kind of room is called, which sizes it comes in ("s" one cell, "m" two cells,
## "l" three or more), its floor, and the furniture placed along its walls.
## Room floors use the photo floor surfaces (Textures.PHOTO); props keep the plain kinds.
const FLOOR_SURFACE := {"tile": "floor_tile", "wood": "floor_wood", "cloth": "floor_carpet", "metal": "floor_metal",
	"concrete": "floor_concrete"}

const KINDS := {
	# Everywhere
	"restroom_m": {"label": "Men's Restroom", "sizes": ["s"], "floor": Color(0.82, 0.84, 0.86), "fk": "tile", "items": ["stall", "stall", "sink", "wet_sign"], "fill": 0.8},
	"restroom_w": {"label": "Women's Restroom", "sizes": ["s"], "floor": Color(0.84, 0.82, 0.86), "fk": "tile", "items": ["stall", "stall", "sink", "wet_sign"], "fill": 0.8},
	"stairwell": {"label": "Stairwell", "sizes": ["s"], "floor": Color(0.45, 0.45, 0.47), "fk": "metal", "items": ["stairs", "pipes"], "fill": 1.0},
	"janitor": {"label": "Janitor's Closet", "sizes": ["s"], "floor": Color(0.4, 0.42, 0.4), "fk": "tile", "items": ["shelf", "mop_sink", "crates", "wet_sign"], "fill": 0.7},
	"storage": {"label": "Storage", "sizes": ["s", "m"], "floor": Color(0.38, 0.38, 0.4), "fk": "concrete", "items": ["shelf", "crates", "shelf", "extinguisher"], "fill": 0.7},
	"boiler": {"label": "Boiler Room", "sizes": ["s", "m", "l"], "floor": Color(0.3, 0.29, 0.28), "fk": "concrete", "items": ["boiler", "pipes", "barrel"], "fill": 0.8},
	# Office tower (our building)
	"office": {"label": "Office", "sizes": ["s"], "floor": Color(0.35, 0.38, 0.45), "fk": "cloth", "items": ["desk", "cabinet", "plant", "bookshelf"], "fill": 0.6},
	"open_office": {"label": "Open Office", "sizes": ["m", "l"], "floor": Color(0.33, 0.36, 0.44), "fk": "cloth", "items": ["desk", "desk", "cabinet", "plant"], "fill": 0.7},
	"conference": {"label": "Conference Room", "sizes": ["s", "m"], "floor": Color(0.3, 0.32, 0.4), "fk": "cloth", "items": ["meeting_table", "whiteboard", "plant"], "fill": 0.6},
	"break_room": {"label": "Break Room", "sizes": ["s", "m"], "floor": Color(0.7, 0.66, 0.6), "fk": "tile", "items": ["kitchen", "vending", "cafe_table", "sofa"], "fill": 0.7},
	"copy_room": {"label": "Copy Room", "sizes": ["s"], "floor": Color(0.5, 0.5, 0.52), "fk": "tile", "items": ["copier", "shelf", "cabinet"], "fill": 0.6},
	"server_room": {"label": "Server Room", "sizes": ["s", "m"], "floor": Color(0.25, 0.27, 0.3), "fk": "metal", "items": ["server", "server", "rack"], "fill": 0.9},
	# Hospital
	"patient_room": {"label": "Patient Room", "sizes": ["s"], "floor": Color(0.75, 0.82, 0.8), "fk": "tile", "items": ["bed", "cabinet", "chair"], "fill": 0.6},
	"ward": {"label": "Ward", "sizes": ["m", "l"], "floor": Color(0.72, 0.8, 0.78), "fk": "tile", "items": ["bed", "bed", "curtain", "chair"], "fill": 0.7},
	"nurses": {"label": "Nurses' Station", "sizes": ["s", "m"], "floor": Color(0.7, 0.76, 0.8), "fk": "tile", "items": ["counter", "desk", "cabinet"], "fill": 0.7},
	"operating": {"label": "Operating Room", "sizes": ["s", "m"], "floor": Color(0.6, 0.78, 0.75), "fk": "tile", "items": ["op_table", "cart", "cabinet"], "fill": 0.6},
	"pharmacy": {"label": "Pharmacy", "sizes": ["s", "m"], "floor": Color(0.78, 0.8, 0.82), "fk": "tile", "items": ["shelf", "counter", "shelf"], "fill": 0.8},
	"waiting": {"label": "Waiting Room", "sizes": ["m", "l"], "floor": Color(0.55, 0.62, 0.7), "fk": "tile", "items": ["bench", "bench", "plant", "vending"], "fill": 0.7},
	"lab": {"label": "Lab", "sizes": ["s", "m"], "floor": Color(0.8, 0.82, 0.84), "fk": "tile", "items": ["lab_bench", "cabinet", "lab_bench"], "fill": 0.7},
	"supply": {"label": "Supply Room", "sizes": ["s"], "floor": Color(0.6, 0.65, 0.66), "fk": "tile", "items": ["shelf", "shelf", "cart", "medkit"], "fill": 0.8},
	"morgue": {"label": "Morgue", "sizes": ["s", "m"], "floor": Color(0.55, 0.6, 0.62), "fk": "tile", "items": ["drawers", "drawers", "op_table"], "fill": 0.8},
	# Mall
	"clothing": {"label": "Clothing Store", "sizes": ["m", "l"], "floor": Color(0.85, 0.8, 0.72), "fk": "wood", "items": ["rack", "rack", "counter", "mirror"], "fill": 0.7},
	"electronics": {"label": "Electronics Store", "sizes": ["s", "m", "l"], "floor": Color(0.3, 0.32, 0.36), "fk": "tile", "items": ["tv_wall", "display", "counter"], "fill": 0.7},
	"shoes": {"label": "Shoe Store", "sizes": ["s", "m"], "floor": Color(0.8, 0.72, 0.6), "fk": "wood", "items": ["shoe_wall", "bench", "counter"], "fill": 0.7},
	"toys": {"label": "Toy Store", "sizes": ["s", "m", "l"], "floor": Color(0.55, 0.75, 0.9), "fk": "tile", "items": ["toy_shelf", "toy_shelf", "counter"], "fill": 0.7},
	"food_court": {"label": "Food Court", "sizes": ["l"], "floor": Color(0.86, 0.82, 0.74), "fk": "tile", "items": ["food_stall", "cafe_table", "cafe_table", "food_stall"], "fill": 0.8},
	"cafe": {"label": "Cafe", "sizes": ["s", "m"], "floor": Color(0.55, 0.4, 0.3), "fk": "wood", "items": ["kitchen", "cafe_table", "counter"], "fill": 0.7},
	"stockroom": {"label": "Stockroom", "sizes": ["s", "m"], "floor": Color(0.4, 0.4, 0.42), "fk": "concrete", "items": ["shelf", "crates", "shelf"], "fill": 0.8},
	"security": {"label": "Security Office", "sizes": ["s"], "floor": Color(0.3, 0.3, 0.33), "fk": "tile", "items": ["monitors", "desk", "locker", "extinguisher"], "fill": 0.7},
	"loading_dock": {"label": "Loading Dock", "sizes": ["m", "l"], "floor": Color(0.35, 0.35, 0.36), "fk": "concrete", "items": ["crates", "pallet", "barrel", "crates", "shelf"], "fill": 0.7},
	"department": {"label": "Department Store", "sizes": ["l"], "floor": Color(0.86, 0.84, 0.8), "fk": "tile", "items": ["rack", "display", "rack", "mirror", "counter", "shoe_wall"], "fill": 0.8},
	"jewelry": {"label": "Jewelry Store", "sizes": ["m"], "floor": Color(0.25, 0.2, 0.22), "fk": "cloth", "items": ["display", "counter", "mirror", "display"], "fill": 0.7},
	"books": {"label": "Bookstore", "sizes": ["m", "l"], "floor": Color(0.5, 0.36, 0.26), "fk": "wood", "items": ["bookshelf", "bookshelf", "bench", "bookshelf", "counter"], "fill": 0.8},
	# Amusement park
	"arcade": {"label": "Arcade", "sizes": ["m", "l"], "floor": Color(0.2, 0.12, 0.3), "fk": "cloth", "items": ["arcade", "arcade", "arcade", "prize_shelf"], "fill": 0.8},
	"gift_shop": {"label": "Gift Shop", "sizes": ["s", "m", "l"], "floor": Color(0.9, 0.75, 0.55), "fk": "wood", "items": ["toy_shelf", "rack", "counter"], "fill": 0.7},
	"snack_bar": {"label": "Snack Bar", "sizes": ["s", "m", "l"], "floor": Color(0.9, 0.55, 0.4), "fk": "tile", "items": ["food_stall", "cafe_table", "vending"], "fill": 0.7},
	"lockers": {"label": "Staff Lockers", "sizes": ["s"], "floor": Color(0.5, 0.55, 0.6), "fk": "tile", "items": ["locker", "bench", "locker"], "fill": 0.8},
	"first_aid": {"label": "First Aid", "sizes": ["s"], "floor": Color(0.85, 0.85, 0.88), "fk": "tile", "items": ["bed", "cabinet", "cart", "medkit"], "fill": 0.7},
	"costumes": {"label": "Costume Storage", "sizes": ["s", "m"], "floor": Color(0.5, 0.35, 0.5), "fk": "wood", "items": ["rack", "rack", "crates"], "fill": 0.8},
	"control_room": {"label": "Ride Control", "sizes": ["s"], "floor": Color(0.25, 0.25, 0.3), "fk": "metal", "items": ["monitors", "server", "rack"], "fill": 0.8},
	"funhouse": {"label": "Funhouse", "sizes": ["m", "l"], "floor": Color(0.9, 0.3, 0.5), "fk": "paint", "items": ["mirror", "mirror", "clown"], "fill": 0.7},
	"game_booth": {"label": "Game Booth", "sizes": ["s", "m"], "floor": Color(0.85, 0.7, 0.3), "fk": "wood", "items": ["prize_shelf", "ring_toss", "prize_shelf", "counter"], "fill": 0.8},
	"haunted_house": {"label": "Haunted House", "sizes": ["l"], "floor": Color(0.2, 0.16, 0.15), "fk": "wood", "items": ["clown", "curtain", "drawers", "crates", "mirror"], "fill": 0.7},
	"bumper_cars": {"label": "Bumper Cars", "sizes": ["l"], "floor": Color(0.28, 0.28, 0.34), "fk": "metal", "items": ["bumper_car", "bumper_car", "bench", "bumper_car"], "fill": 0.8},
}

## Every floor of a site gets its "must" rooms; the deepest floor also gets its "deep" rooms.
## The rest is picked from "pool" (repeats allowed) to fit each room's size.
const SITE_ROOMS := [
	{"name": "Office tower", "light": Color(1.0, 0.95, 0.88), "wall": Color(0.62, 0.6, 0.57), "hall": Color(0.36, 0.36, 0.4),
		"must": ["restroom_m", "restroom_w", "stairwell", "janitor"], "deep": ["boiler", "server_room"],
		"pool": ["office", "office", "office", "open_office", "open_office", "conference", "break_room", "copy_room", "storage"]},
	{"name": "Hospital", "light": Color(0.9, 0.97, 1.0), "wall": Color(0.86, 0.9, 0.88), "hall": Color(0.62, 0.7, 0.7), "wall_tex": "plaster_clean",
		"must": ["restroom_m", "restroom_w", "stairwell", "supply", "nurses"], "deep": ["boiler", "morgue"],
		"pool": ["patient_room", "patient_room", "patient_room", "ward", "ward", "operating", "pharmacy", "waiting", "lab"]},
	{"name": "Mall", "light": Color(1.0, 0.93, 0.8), "wall": Color(0.88, 0.84, 0.78), "hall": Color(0.78, 0.74, 0.68), "hall_floor": "floor_marble",
		"must": ["restroom_m", "restroom_w", "stairwell", "janitor", "security"], "deep": ["loading_dock", "boiler"],
		"pool": ["clothing", "clothing", "electronics", "shoes", "toys", "food_court", "cafe", "stockroom"],
		"front_must": ["food_court", "department"],
		"front_pool": ["clothing", "clothing", "electronics", "shoes", "toys", "cafe", "jewelry", "books", "shoes", "department"],
		"back_pool": ["stockroom", "stockroom", "storage"]},
	{"name": "Amusement park", "light": Color(1.0, 0.8, 0.9), "wall": Color(0.95, 0.8, 0.55), "hall": Color(0.5, 0.3, 0.55), "wall_tex": "plaster_clean",
		"must": ["restroom_m", "restroom_w", "stairwell", "lockers", "first_aid"], "deep": ["boiler", "control_room"],
		"pool": ["arcade", "arcade", "gift_shop", "snack_bar", "costumes", "control_room", "funhouse", "funhouse"],
		"ride_pool": ["funhouse", "haunted_house", "bumper_cars"],
		"front_must": ["restroom_m", "restroom_w", "first_aid", "arcade"],
		"front_pool": ["game_booth", "game_booth", "snack_bar", "snack_bar", "gift_shop", "arcade"],
		"back_must": ["stairwell", "lockers", "control_room"],
		"back_pool": ["costumes", "storage", "lockers"]}
]

## Names over shop and attraction doorways (made up, so no real brand appears).
const NAMES := {
	"clothing": ["Threadline", "Northbound Outfitters", "Maple & Rye", "Urban Loom", "Kestrel Apparel"],
	"electronics": ["Voltway", "PixelPoint", "Circuit Hub", "Ampere"],
	"shoes": ["Stride Shoes", "Sole Street", "Footnote", "Laced Up"],
	"toys": ["Toy Harbor", "Blocks & Bears", "Wind-Up Toys"],
	"cafe": ["Copper Kettle Cafe", "Bean There", "Morning Crumb"],
	"jewelry": ["Gilded Lane", "Facet Jewelers", "Silver Fern"],
	"books": ["Dog-Ear Books", "Chapter & Verse", "Second Story Books"],
	"department": ["Hartwell & Reed", "Mercer's", "Calloway's"],
	"game_booth": ["Ring Toss", "Balloon Darts", "Water Race", "Milk Bottle Toss", "Duck Pond", "High Striker"],
	"snack_bar": ["Corn Dog Corner", "Funnel Cake Co.", "Sno-Cone Shack", "Pretzel Stop", "Lemonade Stand", "Cotton Candy Hut"],
	"gift_shop": ["Souvenir Stop", "Wonder Gifts", "Keepsake Corner", "The Prize Chest"],
	"arcade": ["Galaxy Arcade", "Pixel Palace", "Token Town"],
	"haunted_house": ["Haunted Hollow", "Grimwood Manor"],
	"funhouse": ["Mirror Maze", "Topsy Turvy Funhouse"],
	"bumper_cars": ["Bumper Cars"],
}


static func size_class(area: int) -> String:
	if area <= 1:
		return "s"
	return "m" if area == 2 else "l"


static func hall_rows(h: int) -> Array[int]:
	var out: Array[int] = []
	var y := 1
	while y < h:
		out.append(y)
		y += 3
	return out


## Grows the plan. `site` picks the room set, `deepest` adds the basement rooms.
## The office tower and hospital use hallway bands; the mall and the park have their own
## real-world layouts (see _generate_mall and _generate_park).
static func generate(seed_v: int, w: int, h: int, site := 0, deepest := false) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var e := PackedByteArray()
	var s := PackedByteArray()
	var room := PackedInt32Array()
	e.resize(w * h)
	s.resize(w * h)
	room.resize(w * h)
	room.fill(-2)
	var plan := {"w": w, "h": h, "e": e, "s": s, "room": room, "rooms": [], "doors": [], "site": site}
	if site == 2:
		_generate_mall(plan, rng, deepest)
	elif site == 3:
		_generate_park(plan, rng, deepest)
	else:
		_generate_bands(plan, rng, deepest)
	_subtiles(plan)
	return plan


static func _generate_bands(plan: Dictionary, rng: RandomNumberGenerator, deepest: bool) -> void:
	var w: int = plan.w
	var h: int = plan.h
	var rows := hall_rows(h)
	for y in h:
		for x in w:
			if x == 0 or x == w - 1 or rows.has(y):
				plan.room[y * w + x] = HALL
	_link_halls(plan)
	# Bands of 1 or 2 rows between hallways get cut into rooms, west to east.
	var y := 0
	while y < h:
		if rows.has(y):
			y += 1
			continue
		var y0 := y
		while y < h and not rows.has(y):
			y += 1
		var y1 := y - 1
		var both := rows.has(y0 - 1) and rows.has(y1 + 1)
		var x := 1
		while x <= w - 2:
			var rw := mini(w - 1 - x, [1, 1, 2, 2, 3][rng.randi_range(0, 4)])
			var ids: Array[int] = []
			if y1 > y0 and (rng.randf() < DEEP_ROOM or not both):
				ids.append(_add_room(plan, x, y0, rw, 2))
			elif y1 > y0:
				ids.append(_add_room(plan, x, y0, rw, 1))
				ids.append(_add_room(plan, x, y1, rw, 1))
			else:
				ids.append(_add_room(plan, x, y0, rw, 1))
			for i in ids:
				_add_doors(plan, i, rng)
			x += rw
	_assign_kinds(plan, rng, deepest)


## Hallway cells are open to each other.
static func _link_halls(plan: Dictionary) -> void:
	var w: int = plan.w
	var h: int = plan.h
	for y in h:
		for x in w:
			if plan.room[y * w + x] != HALL:
				continue
			if x < w - 1 and plan.room[y * w + x + 1] == HALL:
				plan.e[y * w + x] = 1
			if y < h - 1 and plan.room[(y + 1) * w + x] == HALL:
				plan.s[y * w + x] = 1


# --- The mall ------------------------------------------------------------------
## Laid out like a real enclosed mall: a wide public concourse runs east-west through the
## middle and opens into a centre court. Shops line both sides with open storefronts (a
## doorway on every cell of frontage). Behind the shops is the back of house: restrooms,
## stockrooms, the janitor, security, the boiler room and the loading dock, all opening onto
## the service corridors that ring the building (where the freight elevator lets the crew out).
static func _generate_mall(plan: Dictionary, rng: RandomNumberGenerator, deepest: bool) -> void:
	var w: int = plan.w
	var h: int = plan.h
	var cm := mall_concourse_row(h)
	var cx := w / 2 - 1
	for y in h:
		for x in w:
			var hall := x == 0 or x == w - 1 or y == 0 or y == h - 1 or y == cm or y == cm + 1
			if (x == cx or x == cx + 1) and (y == cm - 1 or y == cm + 2):
				hall = true   # the centre court
			if hall:
				plan.room[y * w + x] = HALL
	_link_halls(plan)
	var front: Array[int] = []
	var back: Array[int] = []
	_mall_band(plan, rng, 1, cm - 1, true, cx, front, back)
	_mall_band(plan, rng, cm + 2, h - 2, false, cx, front, back)
	var sr: Dictionary = SITE_ROOMS[2]
	var back_wanted: Array = sr.must.duplicate()
	if deepest:
		back_wanted.append_array(sr.deep)
	_assign(plan, front, sr.front_must, sr.front_pool, rng)
	_assign(plan, back, back_wanted, sr.back_pool, rng)


## The first concourse row (the concourse is this row and the next).
static func mall_concourse_row(h: int) -> int:
	return h / 2 - 1


## One side of the concourse, rows y0..y1. `north`: the concourse is south of the band.
static func _mall_band(plan: Dictionary, rng: RandomNumberGenerator, y0: int, y1: int, north: bool, cx: int,
		front: Array[int], back: Array[int]) -> void:
	var w: int = plan.w
	var band_h := y1 - y0 + 1
	var shop_d := mini(3, band_h - 1)
	var boh_d := band_h - shop_d
	var boh_y := y0 if north else y1 - boh_d + 1
	var shop_y := y0 + boh_d if north else y0
	var face := Vector2i(0, 1) if north else Vector2i(0, -1)
	# Shops, cut west to east. Beside the centre court the shops are one row shallower.
	for seg in [[1, cx - 1, false], [cx, cx + 1, true], [cx + 2, w - 2, false]]:
		var x: int = seg[0]
		var x1: int = seg[1]
		var court: bool = seg[2]
		var sy := shop_y
		var sd := shop_d
		if court:
			sd -= 1
			if not north:
				sy += 1
		while x <= x1:
			var rw := (x1 - x + 1) if court else mini(x1 - x + 1, [1, 2, 2, 3][rng.randi_range(0, 3)])
			var i := _add_room(plan, x, sy, rw, sd)
			plan.rooms[i]["zone"] = "front"
			_open_side(plan, i, face)
			front.append(i)
			x += rw
	# Back of house along the service corridor.
	var x := 1
	while x <= w - 2:
		var rw := mini(w - 1 - x, [1, 1, 1, 2, 3][rng.randi_range(0, 4)])
		var i := _add_room(plan, x, boh_y, rw, boh_d)
		plan.rooms[i]["zone"] = "back"
		_add_doors_facing(plan, i, -face, rng)
		back.append(i)
		x += rw


# --- The amusement park --------------------------------------------------------
## Laid out like a real indoor theme park: a big open midway in the middle with the rides
## (carousel, teacups) standing in it, ride buildings (funhouse, haunted house, bumper cars)
## as islands with an entrance and an exit, and game booths, snack bars, the arcade, gift
## shop, restrooms and first aid facing the midway around its edge. Backstage rooms (staff
## lockers, ride control, costumes, the boiler room, the stairwell) open onto the service
## path that rings the building.
static func _generate_park(plan: Dictionary, rng: RandomNumberGenerator, deepest: bool) -> void:
	var w: int = plan.w
	var h: int = plan.h
	var pz := park_plaza(w, h)
	for y in h:
		for x in w:
			if x == 0 or x == w - 1 or y == 0 or y == h - 1 or pz.has_point(Vector2i(x, y)):
				plan.room[y * w + x] = HALL
	# Guest entrances: a walkway from the service path into the midway on each side.
	for c in park_gates(w, h):
		plan.room[c.y * w + c.x] = HALL
	# Ride buildings stand in the plaza: one row of 2x2 islands near its north edge, centred.
	var pw := pz.size.x
	var k := (pw - 1) / 3
	var off := (pw - (3 * k - 1)) / 2
	var iy := pz.position.y + 1
	var islands: Array = []
	for j in k:
		var ix := pz.position.x + off + j * 3
		for yy in range(iy, iy + 2):
			for xx in range(ix, ix + 2):
				plan.room[yy * w + xx] = -2
		islands.append(Vector2i(ix, iy))
	_link_halls(plan)
	var front: Array[int] = []
	var back: Array[int] = []
	var rides: Array[int] = []
	for c in islands:
		var i := _add_room(plan, c.x, c.y, 2, 2)
		plan.rooms[i]["zone"] = "ride"
		# A way in and a separate way out, on opposite sides.
		_add_doors_facing(plan, i, Vector2i(0, -1), rng)
		_add_doors_facing(plan, i, Vector2i(0, 1), rng)
		rides.append(i)
	var px0 := pz.position.x
	var px1 := pz.end.x - 1
	var py0 := pz.position.y
	var py1 := pz.end.y - 1
	# North and south: attractions facing the plaza, backstage behind them.
	for north in [true, false]:
		var ay: int = 2 if north else py1 + 1
		var by: int = 1 if north else h - 2
		var face := Vector2i(0, 1) if north else Vector2i(0, -1)
		var gx := w / 2
		for seg in [[px0, gx - 1], [gx + 1, px1]]:
			var x: int = seg[0]
			while x <= seg[1]:
				var rw := mini(seg[1] - x + 1, [1, 1, 2, 2, 3][rng.randi_range(0, 4)])
				var i := _add_room(plan, x, ay, rw, 2)
				plan.rooms[i]["zone"] = "front"
				_open_side(plan, i, face)
				front.append(i)
				x += rw
		for seg in [[1, gx - 1], [gx + 1, w - 2]]:
			var x: int = seg[0]
			while x <= seg[1]:
				var rw := mini(seg[1] - x + 1, [1, 1, 1, 2, 3][rng.randi_range(0, 4)])
				var i := _add_room(plan, x, by, rw, 1)
				plan.rooms[i]["zone"] = "back"
				_add_doors_facing(plan, i, -face, rng)
				back.append(i)
				x += rw
	# West and east: two cells deep, one row per room. Rooms beside the plaza face it; the
	# corner rooms open onto the service path instead.
	for west in [true, false]:
		var x0: int = 1 if west else w - 3
		var inner := Vector2i(1, 0) if west else Vector2i(-1, 0)
		var y := 2
		while y <= h - 3:
			if _is_hall(plan, Vector2i(x0, y)):
				y += 1
				continue   # a gate walkway
			var i := _add_room(plan, x0, y, 2, 1)
			if y >= py0 and y <= py1:
				plan.rooms[i]["zone"] = "front"
				_open_side(plan, i, inner)
				front.append(i)
			else:
				plan.rooms[i]["zone"] = "back"
				_add_doors_facing(plan, i, -inner, rng)
				back.append(i)
			y += 1
	var sr: Dictionary = SITE_ROOMS[3]
	var back_wanted: Array = sr.back_must.duplicate()
	if deepest:
		back_wanted.append_array(sr.deep)
	_assign(plan, rides, [], sr.ride_pool, rng, true)
	_assign(plan, front, sr.front_must, sr.front_pool, rng)
	_assign(plan, back, back_wanted, sr.back_pool, rng)


## The walkways from the service path into the midway: through the middle of the north and
## south sides, and the west and east sides one row in from the north and south corners.
static func park_gates(w: int, h: int) -> Array[Vector2i]:
	var pz := park_plaza(w, h)
	var gx := w / 2
	var out: Array[Vector2i] = []
	for y in range(1, pz.position.y):
		out.append(Vector2i(gx, y))
	for y in range(pz.end.y, h - 1):
		out.append(Vector2i(gx, y))
	var wy := pz.position.y + pz.size.y / 2
	for x in range(1, pz.position.x):
		out.append(Vector2i(x, wy))
	for x in range(pz.end.x, w - 1):
		out.append(Vector2i(x, wy))
	return out


## The open midway: a rectangle of hallway cells in the middle of a park floor.
static func park_plaza(w: int, h: int) -> Rect2i:
	return Rect2i(3, 4, w - 6, h - 8)


## A doorway on every cell of the room's side `d` that faces a hallway (an open storefront).
static func _open_side(plan: Dictionary, i: int, d: Vector2i) -> void:
	for c in _side_cells(plan, i, d):
		_open_door(plan, i, c, d)


## One doorway on side `d` (sometimes two), on a random cell that faces a hallway.
static func _add_doors_facing(plan: Dictionary, i: int, d: Vector2i, rng: RandomNumberGenerator) -> void:
	var opts := _side_cells(plan, i, d)
	if opts.is_empty():
		_add_doors(plan, i, rng)   # never happens with our layouts, but stay safe
		return
	var first: Vector2i = opts[rng.randi_range(0, opts.size() - 1)]
	_open_door(plan, i, first, d)
	if opts.size() > 1 and rng.randf() < SECOND_DOOR:
		opts.erase(first)
		_open_door(plan, i, opts[rng.randi_range(0, opts.size() - 1)], d)


## The room's cells on side `d` whose neighbour that way is a hallway.
static func _side_cells(plan: Dictionary, i: int, d: Vector2i) -> Array[Vector2i]:
	var r: Dictionary = plan.rooms[i]
	var out: Array[Vector2i] = []
	for yy in range(r.y, r.y + r.h):
		for xx in range(r.x, r.x + r.w):
			var c := Vector2i(xx, yy)
			var n := c + d
			if n.x >= r.x and n.x < r.x + r.w and n.y >= r.y and n.y < r.y + r.h:
				continue   # still inside the room
			if _is_hall(plan, n):
				out.append(c)
	return out


## Gives each room in `ids` a kind: first the `wanted` kinds (each to the best-sized room,
## or the smallest one left), then kinds from `pool` that fit. `unique`: no repeats from the
## pool while there are unused kinds. Shop names come from NAMES.
static func _assign(plan: Dictionary, ids: Array[int], wanted: Array, pool: Array, rng: RandomNumberGenerator, unique := false) -> void:
	var free: Array[int] = ids.duplicate()
	for i in range(free.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := free[i]
		free[i] = free[j]
		free[j] = t
	for kind in wanted:
		if free.is_empty():
			break
		# Big kinds (food court, department store) take the biggest room that fits, small kinds the smallest.
		var big: bool = KINDS[kind].sizes.has("l")
		var pick := -1
		for i in free:
			var r: Dictionary = plan.rooms[i]
			if not KINDS[kind].sizes.has(size_class(r.w * r.h)):
				continue
			var area: int = r.w * r.h
			var best_area: int = plan.rooms[pick].w * plan.rooms[pick].h if pick >= 0 else 0
			if pick < 0 or (big and area > best_area) or (not big and area < best_area):
				pick = i
		if pick < 0:
			pick = free[0]
			for i in free:
				if plan.rooms[i].w * plan.rooms[i].h < plan.rooms[pick].w * plan.rooms[pick].h:
					pick = i
		_set_kind(plan, pick, kind, rng)
		free.erase(pick)
	# Then the pool, spreading the kinds out: a room takes one of the least used kinds that fit.
	var used := {}
	for i in ids:
		if not free.has(i):
			used[plan.rooms[i].kind] = int(used.get(plan.rooms[i].kind, 0)) + 1
	for i in free:
		var r: Dictionary = plan.rooms[i]
		var fits: Array = []
		var least := 1 << 30
		for kind in pool:
			if KINDS[kind].sizes.has(size_class(r.w * r.h)):
				least = mini(least, int(used.get(kind, 0)))
		for kind in pool:
			if KINDS[kind].sizes.has(size_class(r.w * r.h)) and int(used.get(kind, 0)) <= (0 if unique else least):
				fits.append(kind)
		if fits.is_empty():
			for kind in pool:
				if KINDS[kind].sizes.has(size_class(r.w * r.h)):
					fits.append(kind)
		var kind: String = fits[rng.randi_range(0, fits.size() - 1)] if not fits.is_empty() else "storage"
		used[kind] = int(used.get(kind, 0)) + 1
		_set_kind(plan, i, kind, rng)


static func _set_kind(plan: Dictionary, i: int, kind: String, rng: RandomNumberGenerator) -> void:
	plan.rooms[i].kind = kind
	if NAMES.has(kind):
		var names: Array = NAMES[kind]
		# No two shops on a floor share a name while the list lasts.
		var taken := {}
		for r in plan.rooms:
			if r.has("name"):
				taken[r.name] = true
		var left := names.filter(func(n): return not taken.has(n))
		if left.is_empty():
			left = names
		plan.rooms[i]["name"] = left[rng.randi_range(0, left.size() - 1)]


static func _add_room(plan: Dictionary, x0: int, y0: int, rw: int, rh: int) -> int:
	var w: int = plan.w
	var i: int = plan.rooms.size()
	plan.rooms.append({"x": x0, "y": y0, "w": rw, "h": rh, "kind": "storage", "doors": []})
	for yy in range(y0, y0 + rh):
		for xx in range(x0, x0 + rw):
			plan.room[yy * w + xx] = i
			if xx < x0 + rw - 1:
				plan.e[yy * w + xx] = 1
			if yy < y0 + rh - 1:
				plan.s[yy * w + xx] = 1
	return i


static func _is_hall(plan: Dictionary, c: Vector2i) -> bool:
	return c.x >= 0 and c.x < int(plan.w) and c.y >= 0 and c.y < int(plan.h) and plan.room[c.y * int(plan.w) + c.x] == HALL


## One doorway onto a hallway (sometimes two), always in the middle of a cell edge.
static func _add_doors(plan: Dictionary, i: int, rng: RandomNumberGenerator) -> void:
	var r: Dictionary = plan.rooms[i]
	var opts: Array = []
	for xx in range(r.x, r.x + r.w):
		if _is_hall(plan, Vector2i(xx, r.y - 1)):
			opts.append([Vector2i(xx, r.y), Vector2i(0, -1)])
		if _is_hall(plan, Vector2i(xx, r.y + r.h)):
			opts.append([Vector2i(xx, r.y + r.h - 1), Vector2i(0, 1)])
	for yy in range(r.y, r.y + r.h):
		if _is_hall(plan, Vector2i(r.x - 1, yy)):
			opts.append([Vector2i(r.x, yy), Vector2i(-1, 0)])
		if _is_hall(plan, Vector2i(r.x + r.w, yy)):
			opts.append([Vector2i(r.x + r.w - 1, yy), Vector2i(1, 0)])
	var first: Array = opts[rng.randi_range(0, opts.size() - 1)]
	_open_door(plan, i, first[0], first[1])
	if opts.size() > 1 and rng.randf() < SECOND_DOOR:
		opts.erase(first)
		var second: Array = opts[rng.randi_range(0, opts.size() - 1)]
		_open_door(plan, i, second[0], second[1])


static func _open_door(plan: Dictionary, i: int, c: Vector2i, d: Vector2i) -> void:
	var w: int = plan.w
	if d.x == 1:
		plan.e[c.y * w + c.x] = 1
	elif d.x == -1:
		plan.e[c.y * w + c.x - 1] = 1
	elif d.y == 1:
		plan.s[c.y * w + c.x] = 1
	else:
		plan.s[(c.y - 1) * w + c.x] = 1
	plan.rooms[i].doors.append([c, d])
	plan.doors.append([c, d])


static func _assign_kinds(plan: Dictionary, rng: RandomNumberGenerator, deepest: bool) -> void:
	var sr: Dictionary = SITE_ROOMS[clampi(int(plan.site), 0, SITE_ROOMS.size() - 1)]
	var order: Array[int] = []
	for i in plan.rooms.size():
		order.append(i)
	# Shuffle with our own rng so every peer gets the same order.
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := order[i]
		order[i] = order[j]
		order[j] = t
	var free := order.duplicate()
	var wanted: Array = sr.must.duplicate()
	if deepest:
		wanted.append_array(sr.deep)
	for kind in wanted:
		var pick := -1
		for i in free:
			var r: Dictionary = plan.rooms[i]
			if KINDS[kind].sizes.has(size_class(r.w * r.h)):
				pick = i
				break
		if pick < 0 and not free.is_empty():
			pick = free[0]   # nothing the right size: use any room
		if pick >= 0:
			plan.rooms[pick].kind = kind
			free.erase(pick)
	for i in free:
		var r: Dictionary = plan.rooms[i]
		var fits: Array = []
		for kind in sr.pool:
			if KINDS[kind].sizes.has(size_class(r.w * r.h)):
				fits.append(kind)
		plan.rooms[i].kind = fits[rng.randi_range(0, fits.size() - 1)] if not fits.is_empty() else "storage"


## Fills plan.sub (region per subtile) and plan.logic (cell index per subtile).
## A hallway cell keeps a 3 m wide cross in its middle; its outer strips go to the room beside it.
static func _subtiles(plan: Dictionary) -> void:
	var w: int = plan.w
	var h: int = plan.h
	var sw := w * SUB
	var sub := PackedInt32Array()
	var logic := PackedInt32Array()
	sub.resize(sw * h * SUB)
	logic.resize(sw * h * SUB)
	for cy in h:
		for cx in w:
			var me: int = plan.room[cy * w + cx]
			for ly in SUB:
				for lx in SUB:
					var region := me
					var owner := Vector2i(cx, cy)
					if me == HALL:
						# Which side of the cell is this subtile on? (0 = middle)
						var hx := -1 if lx == 0 else (1 if lx == SUB - 1 else 0)
						var hy := -1 if ly == 0 else (1 if ly == SUB - 1 else 0)
						var a := _side(plan, cx, cy, Vector2i(hx, 0)) if hx != 0 else [HALL, owner]
						var b := _side(plan, cx, cy, Vector2i(0, hy)) if hy != 0 else [HALL, owner]
						if hx != 0 and hy != 0:   # a corner
							if a[0] == HALL and b[0] == HALL:
								region = HALL
							elif b[0] >= 0:
								region = b[0]
								owner = b[1]
							elif a[0] >= 0:
								region = a[0]
								owner = a[1]
							else:
								region = SOLID
						elif hx != 0:
							region = a[0]
							owner = a[1] if a[0] >= 0 else owner
						elif hy != 0:
							region = b[0]
							owner = b[1] if b[0] >= 0 else owner
					var k := (cy * SUB + ly) * sw + cx * SUB + lx
					sub[k] = region
					logic[k] = owner.y * w + owner.x
	plan["sub"] = sub
	plan["logic"] = logic


## What lies beyond side `d` of hallway cell (cx, cy): [region, cell]. Off the grid is SOLID,
## except west of the elevator cell, which stays open for the elevator door.
static func _side(plan: Dictionary, cx: int, cy: int, d: Vector2i) -> Array:
	var n := Vector2i(cx, cy) + d
	if n.x < 0 or n.x >= int(plan.w) or n.y < 0 or n.y >= int(plan.h):
		if cx == 0 and cy == 0 and d == Vector2i(-1, 0):
			return [HALL, Vector2i(cx, cy)]
		return [SOLID, Vector2i(cx, cy)]
	var r: int = plan.room[n.y * int(plan.w) + n.x]
	return [r, n]


## The cell that stands for `pos` in pathfinding (a room's strip inside a hallway cell
## counts as part of that room).
static func logical_cell(plan: Dictionary, pos: Vector3) -> Vector2i:
	var w: int = plan.w
	var sw := w * SUB
	var sx := clampi(int(floor(pos.x / ST)), 0, sw - 1)
	var sy := clampi(int(floor(pos.z / ST)), 0, int(plan.h) * SUB - 1)
	var k: int = plan.logic[sy * sw + sx]
	return Vector2i(k % w, k / w)


static func region_at(plan: Dictionary, sx: int, sy: int) -> int:
	var sw: int = int(plan.w) * SUB
	if sx < 0 or sy < 0 or sx >= sw or sy >= int(plan.h) * SUB:
		return -9   # off the grid
	return plan.sub[sy * sw + sx]


## The doorway's wall: which subtile line it sits on and the two subtiles it spans.
## Returns {vertical: bool, line: int (subtile index of the line), a: int (first subtile along)}.
static func door_line(plan: Dictionary, c: Vector2i, d: Vector2i) -> Dictionary:
	var n := c + d
	var into_hall := _is_hall(plan, n)
	if d.x != 0:
		var line: int
		if into_hall:
			line = n.x * SUB + 1 if d.x == 1 else n.x * SUB + SUB - 1
		else:
			line = (c.x + 1) * SUB if d.x == 1 else c.x * SUB
		return {"vertical": true, "line": line, "a": c.y * SUB + 1}
	var hline: int
	if into_hall:
		hline = n.y * SUB + 1 if d.y == 1 else n.y * SUB + SUB - 1
	else:
		hline = (c.y + 1) * SUB if d.y == 1 else c.y * SUB
	return {"vertical": false, "line": hline, "a": c.x * SUB + 1}


static func room_label(plan: Dictionary, i: int) -> String:
	var r: Dictionary = plan.rooms[i]
	return String(r.name) if r.has("name") else String(KINDS[r.kind].label)


## How many rooms of a kind a plan has.
static func count_kind(plan: Dictionary, kind: String) -> int:
	var n := 0
	for r in plan.rooms:
		if r.kind == kind:
			n += 1
	return n


# --- Building it -------------------------------------------------------------

## Draws walls, doorways, room floors, furniture and signs under `root`.
static func build(root: Node3D, plan: Dictionary, y0: float, wall_h: float, wall_t: float, seed_v: int) -> Dictionary:
	var sr: Dictionary = SITE_ROOMS[clampi(int(plan.site), 0, SITE_ROOMS.size() - 1)]
	var wc: Color = sr.wall
	var wk := String(sr.get("wall_tex", "plaster"))   # each site's own wall plaster
	var w: int = plan.w
	var h: int = plan.h
	var sw := w * SUB
	var sh := h * SUB
	var cy := y0 + wall_h / 2
	# Which subtile edges are doorways.
	var door_edges := {}
	for dd in plan.doors:
		var dl := door_line(plan, dd[0], dd[1])
		for k in 2:
			door_edges["%s:%d:%d" % ["v" if dl.vertical else "h", dl.line, dl.a + k]] = true
	# Collect wall edges: between two different non-solid regions, or a non-solid region and the outside.
	var fronts: Array = []   # shop window edges: [vertical, line, along, room]
	var vert := {}   # line -> PackedByteArray of edges along z
	var horz := {}
	for sy in sh:
		for sx in range(0, sw + 1):
			var a := region_at(plan, sx - 1, sy)
			var b := region_at(plan, sx, sy)
			if sx == 0 and sy < SUB:
				continue   # the elevator cab supplies this wall
			if _wall_between(a, b) and not door_edges.has("v:%d:%d" % [sx, sy]):
				var shop := _storefront(plan, a, b)
				if shop >= 0:
					fronts.append([true, sx, sy, shop])
					continue
				if not vert.has(sx):
					vert[sx] = PackedByteArray()
					vert[sx].resize(sh)
				vert[sx][sy] = 1
	for sy in range(0, sh + 1):
		for sx in sw:
			var a := region_at(plan, sx, sy - 1)
			var b := region_at(plan, sx, sy)
			if _wall_between(a, b) and not door_edges.has("h:%d:%d" % [sy, sx]):
				var shop := _storefront(plan, a, b)
				if shop >= 0:
					fronts.append([false, sy, sx, shop])
					continue
				if not horz.has(sy):
					horz[sy] = PackedByteArray()
					horz[sy].resize(sw)
				horz[sy][sx] = 1
	var walls := 0
	# Merge runs of wall edges along each line into single boxes (far fewer nodes).
	for line in vert:
		var run: PackedByteArray = vert[line]
		var k := 0
		while k < sh:
			if run[k] == 0:
				k += 1
				continue
			var start := k
			while k < sh and run[k] == 1:
				k += 1
			var z0 := start * ST
			var z1 := k * ST
			Level.box(root, Vector3(line * ST, cy, (z0 + z1) / 2), Vector3(wall_t, wall_h, z1 - z0 + wall_t), wc, true, Vector3.ZERO, 0.0, wk)
			walls += 1
	for line in horz:
		var run: PackedByteArray = horz[line]
		var k := 0
		while k < sw:
			if run[k] == 0:
				k += 1
				continue
			var start := k
			while k < sw and run[k] == 1:
				k += 1
			var x0 := start * ST
			var x1 := k * ST
			Level.box(root, Vector3((x0 + x1) / 2, cy, line * ST), Vector3(x1 - x0 + wall_t, wall_h, wall_t), wc, true, Vector3.ZERO, 0.0, wk)
			walls += 1
	walls += _build_storefronts(root, plan, fronts, y0, wall_h, wall_t, wc)
	# Solid filler (the thick outer wall behind hallways), merged along rows.
	for sy in sh:
		var k := 0
		while k < sw:
			if region_at(plan, k, sy) != SOLID:
				k += 1
				continue
			var start := k
			while k < sw and region_at(plan, k, sy) == SOLID:
				k += 1
			Level.box(root, Vector3((start + k) * ST / 2, cy, (sy + 0.5) * ST), Vector3((k - start) * ST, wall_h, ST), wc.darkened(0.1), true, Vector3.ZERO, 0.0, wk)
			walls += 1
	# Doorways: a jamb either side of the gap and a header above it.
	var span := 2 * ST
	var jamb := (span - DOOR_W) / 2
	var signs: Array = []
	var doors: Array = []
	for dd in plan.doors:
		var dl := door_line(plan, dd[0], dd[1])
		var mid: float = (dl.a + 1) * ST
		var ln: float = dl.line * ST
		for sgn in [-1.0, 1.0]:
			var along: float = mid + float(sgn) * (DOOR_W / 2 + jamb / 2)
			var pos := Vector3(ln, cy, along) if dl.vertical else Vector3(along, cy, ln)
			var size := Vector3(wall_t, wall_h, jamb + wall_t) if dl.vertical else Vector3(jamb + wall_t, wall_h, wall_t)
			Level.box(root, pos, size, wc, true, Vector3.ZERO, 0.0, wk)
		var hh := wall_h - DOOR_H
		var hp := Vector3(ln, y0 + DOOR_H + hh / 2, mid) if dl.vertical else Vector3(mid, y0 + DOOR_H + hh / 2, ln)
		Level.box(root, hp, Vector3(wall_t, hh, DOOR_W) if dl.vertical else Vector3(DOOR_W, hh, wall_t), wc.darkened(0.08), true, Vector3.ZERO, 0.0, wk)
		# A sign over the doorway, on the hallway side.
		var c: Vector2i = dd[0]
		var d: Vector2i = dd[1]
		var ri: int = plan.room[c.y * w + c.x]
		var out := Vector3(d.x, 0, d.y) * 0.35
		var sp := (Vector3(ln, y0 + DOOR_H + 0.35, mid) if dl.vertical else Vector3(mid, y0 + DOOR_H + 0.35, ln)) + out
		signs.append(Level.label(root, room_label(plan, ri), sp, 30, Color(1.0, 0.95, 0.8)))
		doors.append(_door_leaf(root, dl, mid, ln, y0, d))
	# Room floors (thin coloured overlays) and hallway floor, merged along rows.
	for sy in sh:
		var k := 0
		while k < sw:
			var r := region_at(plan, k, sy)
			if r == SOLID:
				k += 1
				continue
			var start := k
			while k < sw and region_at(plan, k, sy) == r:
				k += 1
			var col: Color
			var fk: String
			if r == HALL:
				col = sr.hall
				fk = String(sr.get("hall_floor", "floor_tile"))
			else:
				var kd: Dictionary = KINDS[plan.rooms[r].kind]
				col = kd.floor
				fk = String(FLOOR_SURFACE.get(kd.fk, kd.fk))
			Level.box(root, Vector3((start + k) * ST / 2, y0 + 0.015, (sy + 0.5) * ST), Vector3((k - start) * ST, 0.03, ST), col, false, Vector3.ZERO, 0.0, fk)
	var fur := _furnish(root, plan, y0, door_edges, seed_v)
	var decor := Attractions.decorate(root, plan, y0)
	return {"walls": walls, "props": fur.placed, "signs": signs, "doors": doors, "breaker": fur.breaker, "decor": decor}


## In the mall and the park a shop's wall onto the public space is a shop window: the room
## index if the edge between regions a and b is one, else -1.
static func _storefront(plan: Dictionary, a: int, b: int) -> int:
	if int(plan.site) < 2:
		return -1
	var r := b if a == HALL else (a if b == HALL else -1)
	if r < 0 or String(plan.rooms[r].get("zone", "")) != "front":
		return -1
	return r


## Shop windows: a kick plate, clear glass between slim frames, and a coloured sign band up
## to the ceiling. One invisible solid box per run keeps them as solid as a wall.
static func _build_storefronts(root: Node3D, plan: Dictionary, fronts: Array, y0: float, wall_h: float,
		wall_t: float, wc: Color) -> int:
	# Merge neighbouring edges on the same line of the same shop into runs.
	var runs := {}
	for f in fronts:
		var key := "%s:%d:%d" % ["v" if f[0] else "h", f[1], f[3]]
		if not runs.has(key):
			runs[key] = []
		runs[key].append(int(f[2]))
	var n := 0
	var glass_h := 2.1
	var base_h := 0.45
	for key in runs:
		var parts: PackedStringArray = String(key).split(":")
		var vertical := parts[0] == "v"
		var line := int(parts[1])
		var shop := int(parts[2])
		var band: Color = (Props.BRIGHT[shop % Props.BRIGHT.size()] as Color).darkened(0.35)
		var list: Array = runs[key]
		list.sort()
		var k := 0
		while k < list.size():
			var start: int = list[k]
			var end := start
			while k + 1 < list.size() and list[k + 1] == end + 1:
				k += 1
				end = list[k]
			k += 1
			var a0 := start * ST
			var a1 := (end + 1) * ST
			var mid := (a0 + a1) / 2
			var length := a1 - a0
			var ln := line * ST
			var at := func(along: float, y: float) -> Vector3:
				return Vector3(ln, y, along) if vertical else Vector3(along, y, ln)
			var sz := func(len_: float, hgt: float, thick: float) -> Vector3:
				return Vector3(thick, hgt, len_) if vertical else Vector3(len_, hgt, thick)
			Props._solid_only(root, at.call(mid, y0 + wall_h / 2), sz.call(length + wall_t, wall_h, wall_t), 0.0)
			Level.box(root, at.call(mid, y0 + base_h / 2), sz.call(length, base_h, wall_t + 0.04), Color(0.2, 0.2, 0.22), false, Vector3.ZERO, 0.0, "metal")
			Level.box(root, at.call(mid, y0 + base_h + glass_h / 2), sz.call(length, glass_h, 0.03), Color(0.75, 0.85, 0.9), false, Vector3.ZERO, 0.0, "clear_glass")
			var top := base_h + glass_h
			Level.box(root, at.call(mid, y0 + top + (wall_h - top) / 2), sz.call(length + wall_t, wall_h - top, wall_t + 0.06), band, false, Vector3.ZERO, 0.0, "paint")
			n += 4
			# Mullions at each end and every 1.5 m between.
			var m := a0
			while m <= a1 + 0.01:
				Level.box(root, at.call(m, y0 + base_h + glass_h / 2), sz.call(0.06, glass_h, wall_t + 0.03), Color(0.15, 0.15, 0.17), false, Vector3.ZERO, 0.0, "metal")
				m += ST
				n += 1
	return n


## A door leaf that swings on a hinge at one side of the doorway. Open (the default) it lies
## against the wall inside the room and doesn't collide; closed it fills the doorway.
static func _door_leaf(root: Node3D, dl: Dictionary, mid: float, ln: float, y0: float, d: Vector2i) -> Dictionary:
	var hinge := Node3D.new()
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	var leaf_w := DOOR_W - 0.06
	var size := Vector3(0.08, DOOR_H - 0.04, leaf_w) if dl.vertical else Vector3(leaf_w, DOOR_H - 0.04, 0.08)
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	var leaf_c := Vector3(0, 0, DOOR_W / 2) if dl.vertical else Vector3(DOOR_W / 2, 0, 0)
	body.position = leaf_c
	Level.box(body, Vector3.ZERO, size, Color(0.55, 0.42, 0.3), false, Vector3.ZERO, 0.0, "wood")
	var knob := Vector3(0.07, -0.15, leaf_w * 0.4) if dl.vertical else Vector3(leaf_w * 0.4, -0.15, 0.07)
	Level.box(body, knob, Vector3(0.06, 0.06, 0.06) if dl.vertical else Vector3(0.06, 0.06, 0.06), Color(0.8, 0.75, 0.6), false)
	Level.box(body, -knob, Vector3(0.06, 0.06, 0.06), Color(0.8, 0.75, 0.6), false)
	hinge.add_child(body)
	var edge := mid - DOOR_W / 2
	hinge.position = Vector3(ln, y0 + DOOR_H / 2, edge) if dl.vertical else Vector3(edge, y0 + DOOR_H / 2, ln)
	root.add_child(hinge)
	# Swing into the room (away from the hallway or the neighbour it opens onto).
	var open_yaw := (-float(d.x) * PI / 2) if dl.vertical else (float(d.y) * PI / 2)
	var centre := Vector3(ln, y0 + 1.0, mid) if dl.vertical else Vector3(mid, y0 + 1.0, ln)
	var info := {"hinge": hinge, "shape": cs, "open_yaw": open_yaw, "centre": centre}
	set_door(info, false)
	return info


static func set_door(info: Dictionary, closed: bool) -> void:
	(info.hinge as Node3D).rotation.y = 0.0 if closed else float(info.open_yaw)
	(info.shape as CollisionShape3D).set_deferred("disabled", not closed)


## The room that gets the floor's breaker box: a utility room if there is one.
const POWER_ROOMS := ["boiler", "janitor", "supply", "security", "lockers", "storage", "server_room", "stairwell"]


static func power_room(plan: Dictionary) -> int:
	for kind in POWER_ROOMS:
		for i in plan.rooms.size():
			if plan.rooms[i].kind == kind:
				return i
	return 0


static func _wall_between(a: int, b: int) -> bool:
	if a == b:
		return false
	if a == SOLID or b == SOLID:
		return false   # the filler box is the wall
	if a == -9 or b == -9:
		return true    # outer wall (unless the other side is solid, handled above)
	return true


## Furniture goes along the walls of each room, never in front of a doorway and never more
## than Props.MAX_REACH out from the wall, so the line between cell centres (which specimens walk along)
## and every spawn spot stays clear.
static func _furnish(root: Node3D, plan: Dictionary, y0: float, door_edges: Dictionary, seed_v: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 31 + 7
	var w: int = plan.w
	var sw := w * SUB
	var sh: int = int(plan.h) * SUB
	var placed := 0
	var breaker := {}
	var pr := power_room(plan)
	# For each room, its wall edges with the direction pointing into the room.
	var spots := {}
	for sy in sh:
		for sx in sw:
			var r := region_at(plan, sx, sy)
			if r < 0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var o := region_at(plan, sx + d.x, sy + d.y)
				if o == r:
					continue
				# Keep the spot clear if this edge or the edges beside it are a doorway.
				if _near_door(door_edges, sx, sy, d):
					continue
				if not spots.has(r):
					spots[r] = []
				spots[r].append([sx, sy, d])
	for r in spots:
		var kd: Dictionary = KINDS[plan.rooms[r].kind]
		var items: Array = kd.items
		var n := 0
		var used := {}
		var list: Array = spots[r]
		for spot in list:
			var want_breaker: bool = r == pr and breaker.is_empty()
			if rng.randf() > float(kd.fill) and not want_breaker:
				continue
			var sx: int = spot[0]
			var sy: int = spot[1]
			var d: Vector2i = spot[2]
			# Only place on every other subtile along a wall, so items don't overlap.
			if (sx + sy) % 2 == 1 or used.has(Vector2i(sx, sy)):
				continue
			used[Vector2i(sx, sy)] = true
			var item: String = "breaker" if want_breaker else items[n % items.size()]
			if not want_breaker:
				n += 1
			# Wall point (middle of the edge) and the frame: `inw` points into the room.
			var centre := Vector3((sx + 0.5) * ST, y0, (sy + 0.5) * ST)
			var wallp := centre + Vector3(d.x, 0, d.y) * (ST / 2)
			var inw := -Vector3(d.x, 0, d.y)
			var along := Vector3(-inw.z, 0, inw.x)
			placed += Props.place(root, item, wallp + inw * Props.WALL_GAP, along, inw, rng)
			if want_breaker:
				var front := wallp + inw * (Props.WALL_GAP + 0.35) + Vector3.UP * 1.4
				breaker = {"pos": front, "room": r,
					"label": Level.label(root, "BREAKER\nE: power", front + Vector3.UP * 0.75, 30, Color(1.0, 0.6, 0.3))}
	return {"placed": placed, "breaker": breaker}


static func _near_door(door_edges: Dictionary, sx: int, sy: int, d: Vector2i) -> bool:
	# The edge between (sx,sy) and its neighbour in direction d, and the edges beside it.
	if d.x != 0:
		var line := sx + (1 if d.x == 1 else 0)
		for k in range(sy - 1, sy + 2):
			if door_edges.has("v:%d:%d" % [line, k]):
				return true
	else:
		var hl := sy + (1 if d.y == 1 else 0)
		for k in range(sx - 1, sx + 2):
			if door_edges.has("h:%d:%d" % [hl, k]):
				return true
	return false
