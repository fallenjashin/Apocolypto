class_name Props
extends RefCounted
## Furniture for the rooms, built from boxes like everything else. A few items also have a
## free CC0 model from Poly Haven (MODELS): where its file is in the project, the model is shown
## in place of the listed box parts, and the solid ones stay as invisible collision.
## Each item is a list of parts in the wall's own frame:
##   [along, up, out, size_along, size_up, size_out, color, surface, solid, glow]
## "along" runs along the wall, "out" points into the room (0 = against the wall).
## Only the big parts are solid, so a room costs few physics bodies.
## A color of `null` means "pick a bright one" (shop goods, toys, clothes).

const WOOD := Color(0.55, 0.38, 0.24)
const LIGHT_WOOD := Color(0.75, 0.6, 0.42)
const GREY := Color(0.55, 0.56, 0.58)
const DARK := Color(0.12, 0.12, 0.14)
const WHITE := Color(0.92, 0.92, 0.9)
const STEEL := Color(0.78, 0.8, 0.82)
const RUST := Color(0.45, 0.3, 0.22)
const SCREEN := Color(0.4, 0.75, 1.0)
const BRIGHT := [Color(0.9, 0.25, 0.25), Color(0.25, 0.6, 0.95), Color(0.95, 0.8, 0.2), Color(0.35, 0.8, 0.4),
	Color(0.85, 0.4, 0.85), Color(1.0, 0.55, 0.2), Color(0.2, 0.85, 0.8)]

const ITEMS := {
	"desk": [[0, 0.69, 0.43, 1.8, 0.05, 0.85, LIGHT_WOOD, "wood", true], [-0.86, 0.35, 0.43, 0.05, 0.68, 0.8, LIGHT_WOOD, "wood", false],
		[0.86, 0.35, 0.43, 0.05, 0.68, 0.8, LIGHT_WOOD, "wood", false], [0, 0.89, 0.2, 0.55, 0.34, 0.04, DARK, "", false, 0.0],
		[0, 0.89, 0.225, 0.5, 0.28, 0.01, SCREEN, "", false, 0.6], [0, 0.45, 1.05, 0.5, 0.9, 0.5, Color(0.2, 0.22, 0.3), "cloth", false]],
	"cabinet": [[0, 0.65, 0.3, 0.8, 1.3, 0.55, GREY, "metal", true]],
	"bookshelf": [[0, 1.03, 0.29, 1.37, 2.06, 0.58, WOOD, "wood", true], [0, 1.4, 0.25, 1.2, 0.25, 0.28, null, "paint", false],
		[0, 0.8, 0.25, 1.2, 0.25, 0.28, null, "paint", false]],
	"plant": [[0, 0.25, 0.35, 0.4, 0.5, 0.4, Color(0.6, 0.35, 0.25), "paint", true], [0, 0.85, 0.35, 0.7, 0.8, 0.7, Color(0.25, 0.55, 0.25), "leaf", false]],
	"meeting_table": [[0, 0.68, 0.56, 1.8, 0.06, 1.11, WOOD, "wood", true], [0, 0.37, 0.55, 0.2, 0.72, 0.2, DARK, "metal", false],
		[-0.4, 0.45, 1.4, 0.45, 0.9, 0.45, Color(0.15, 0.15, 0.18), "cloth", false], [0.4, 0.45, 1.4, 0.45, 0.9, 0.45, Color(0.15, 0.15, 0.18), "cloth", false]],
	"whiteboard": [[0, 1.5, 0.03, 1.4, 1.0, 0.04, WHITE, "paint", false], [0, 0.98, 0.08, 1.3, 0.04, 0.1, GREY, "metal", false]],
	"kitchen": [[0, 0.45, 0.32, 1.4, 0.9, 0.6, WHITE, "paint", true], [0, 0.92, 0.32, 1.42, 0.05, 0.62, Color(0.3, 0.3, 0.32), "rock", false],
		[0, 1.75, 0.18, 1.4, 0.7, 0.35, WHITE, "paint", false]],
	"vending": [[0, 0.95, 0.42, 0.95, 1.9, 0.8, Color(0.75, 0.15, 0.15), "paint", true], [-0.1, 1.15, 0.83, 0.6, 1.2, 0.02, Color(0.6, 0.85, 1.0), "", false, 0.5]],
	"cafe_table": [[0, 0.74, 0.8, 0.9, 0.05, 0.9, WHITE, "paint", true], [0, 0.37, 0.8, 0.1, 0.72, 0.1, STEEL, "steel", false],
		[-0.6, 0.45, 0.9, 0.4, 0.05, 0.4, null, "paint", false], [0.6, 0.45, 0.9, 0.4, 0.05, 0.4, null, "paint", false]],
	"sofa": [[0, 0.25, 0.41, 1.8, 0.5, 0.82, Color(0.3, 0.4, 0.55), "cloth", true], [0, 0.6, 0.11, 1.8, 0.5, 0.22, Color(0.3, 0.4, 0.55), "cloth", false]],
	"copier": [[0, 0.5, 0.4, 0.9, 1.0, 0.7, Color(0.85, 0.85, 0.82), "paint", true], [0, 1.03, 0.4, 0.7, 0.05, 0.5, DARK, "", false]],
	"server": [[0, 1.0, 0.45, 0.7, 2.0, 0.9, DARK, "metal", true], [0, 1.1, 0.91, 0.55, 1.6, 0.02, Color(0.2, 1.0, 0.4), "", false, 0.7]],
	"breaker": [[0, 1.4, 0.08, 0.8, 1.1, 0.16, GREY, "metal", false], [0.25, 1.75, 0.17, 0.12, 0.12, 0.02, Color(1.0, 0.3, 0.2), "", false, 1.5]],
	"stall": [[-0.7, 1.0, 0.65, 0.05, 1.9, 1.3, Color(0.55, 0.65, 0.75), "paint", true], [0.7, 1.0, 0.65, 0.05, 1.9, 1.3, Color(0.55, 0.65, 0.75), "paint", true],
		[0, 0.4, 0.35, 0.45, 0.8, 0.6, WHITE, "tile", false]],
	"sink": [[0, 0.85, 0.3, 1.4, 0.1, 0.6, WHITE, "tile", true], [0, 0.4, 0.3, 1.3, 0.8, 0.5, LIGHT_WOOD, "wood", false],
		[0, 1.6, 0.02, 1.2, 0.8, 0.02, Color(0.8, 0.9, 0.97), "glass", false]],
	"mop_sink": [[0, 0.35, 0.35, 0.8, 0.7, 0.6, WHITE, "tile", true], [0.5, 0.6, 0.4, 0.3, 1.2, 0.3, Color(0.9, 0.75, 0.2), "paint", false]],
	"shelf": [[0, 1.07, 0.25, 1.1, 2.14, 0.5, GREY, "metal", true], [0, 1.25, 0.32, 1.2, 0.25, 0.42, null, "paint", false],
		[0, 0.6, 0.32, 1.2, 0.25, 0.42, null, "paint", false]],
	"crates": [[0, 0.4, 0.45, 0.8, 0.8, 0.8, WOOD, "wood", true], [0.25, 1.0, 0.4, 0.5, 0.4, 0.5, LIGHT_WOOD, "wood", false]],
	"pallet": [[0, 0.08, 0.7, 1.3, 0.15, 1.2, LIGHT_WOOD, "wood", true], [0, 0.55, 0.7, 1.1, 0.8, 1.0, Color(0.7, 0.6, 0.45), "paint", false]],
	"boiler": [[0, 1.1, 0.65, 1.4, 2.2, 1.25, RUST, "metal", true], [0, 2.8, 0.3, 1.5, 0.18, 0.18, RUST, "metal", false],
		[0.5, 1.6, 1.3, 0.25, 0.25, 0.05, Color(1.0, 0.5, 0.1), "", false, 1.2]],
	"pipes": [[0, 2.9, 0.2, 1.5, 0.2, 0.2, RUST, "metal", false], [0.45, 1.5, 0.15, 0.15, 2.9, 0.15, RUST, "metal", false]],
	"stairs": [[0, 0.15, 0.65, 1.4, 0.3, 1.3, Color(0.5, 0.5, 0.52), "metal", true], [0, 0.45, 0.5, 1.4, 0.3, 1.0, Color(0.5, 0.5, 0.52), "metal", true],
		[0, 0.75, 0.35, 1.4, 0.3, 0.7, Color(0.5, 0.5, 0.52), "metal", true], [0, 1.6, 0.04, 1.4, 1.4, 0.04, Color(0.85, 0.75, 0.2), "paint", false]],
	# Beds lie along the wall (head to one side) so they don't stick out into the room.
	"bed": [[0, 0.35, 0.55, 1.9, 0.3, 0.95, STEEL, "metal", true], [0, 0.6, 0.55, 1.85, 0.2, 0.9, WHITE, "cloth", false],
		[-0.93, 0.85, 0.55, 0.1, 0.7, 0.95, STEEL, "metal", false], [-0.65, 0.72, 0.55, 0.35, 0.12, 0.6, WHITE, "cloth", false],
		[-0.9, 1.0, 1.15, 0.05, 2.0, 0.05, STEEL, "steel", false]],
	"chair": [[0, 0.45, 0.4, 0.5, 0.9, 0.5, Color(0.3, 0.45, 0.6), "cloth", true]],
	"curtain": [[0, 1.3, 1.1, 0.05, 2.2, 2.0, Color(0.6, 0.8, 0.8), "cloth", false], [0, 2.45, 1.1, 0.05, 0.05, 2.0, STEEL, "steel", false]],
	"counter": [[0, 0.5, 0.4, 1.4, 1.0, 0.7, WOOD, "wood", true], [0, 1.02, 0.4, 1.45, 0.05, 0.75, Color(0.3, 0.3, 0.33), "rock", false]],
	"op_table": [[0, 0.85, 0.7, 1.9, 0.12, 0.7, STEEL, "steel", true], [0, 0.42, 0.7, 0.3, 0.8, 0.3, STEEL, "steel", false],
		[0, 2.5, 0.7, 0.7, 0.1, 0.7, Color(1.0, 1.0, 0.9), "", false, 1.5]],
	"cart": [[0, 0.5, 0.4, 0.9, 0.9, 0.55, STEEL, "steel", true], [0, 0.95, 0.4, 0.5, 0.15, 0.4, Color(0.3, 0.55, 0.85), "paint", false]],
	"bench": [[0, 0.24, 0.25, 1.16, 0.48, 0.5, WOOD, "wood", true], [0, 0.22, 0.35, 1.3, 0.44, 0.06, DARK, "metal", false]],
	"lab_bench": [[0, 0.9, 0.4, 1.4, 0.06, 0.75, WHITE, "tile", true], [0, 0.45, 0.4, 1.35, 0.88, 0.7, Color(0.4, 0.5, 0.6), "paint", false],
		[-0.4, 1.1, 0.4, 0.15, 0.3, 0.15, Color(0.5, 1.0, 0.7), "glass", false, 0.4]],
	"drawers": [[0, 1.0, 0.4, 1.4, 2.0, 0.75, STEEL, "steel", true], [0, 1.0, 0.78, 1.3, 0.02, 0.02, DARK, "", false]],
	"rack": [[0, 1.5, 0.6, 1.3, 0.04, 0.04, STEEL, "steel", false], [-0.62, 0.75, 0.6, 0.04, 1.5, 0.04, STEEL, "steel", false],
		[0.62, 0.75, 0.6, 0.04, 1.5, 0.04, STEEL, "steel", false], [0, 1.05, 0.6, 1.2, 0.8, 0.4, null, "cloth", true]],
	"mirror": [[0, 1.2, 0.03, 1.2, 2.0, 0.03, Color(0.8, 0.9, 0.97), "glass", false]],
	"tv_wall": [[0, 1.6, 0.05, 1.3, 0.75, 0.05, DARK, "", false], [0, 1.6, 0.08, 1.2, 0.65, 0.01, SCREEN, "", false, 0.8],
		[0, 0.45, 0.35, 1.3, 0.9, 0.6, DARK, "metal", true]],
	"display": [[0, 0.5, 0.5, 1.2, 1.0, 0.8, WHITE, "paint", true], [0, 1.1, 0.5, 0.4, 0.25, 0.04, SCREEN, "", false, 0.7]],
	"shoe_wall": [[0, 1.2, 0.2, 1.4, 2.2, 0.35, LIGHT_WOOD, "wood", true], [0, 1.0, 0.3, 1.2, 0.15, 0.2, null, "paint", false],
		[0, 1.6, 0.3, 1.2, 0.15, 0.2, null, "paint", false]],
	"toy_shelf": [[0, 0.9, 0.3, 1.3, 1.8, 0.5, Color(0.95, 0.95, 0.95), "paint", true], [-0.35, 1.25, 0.35, 0.45, 0.35, 0.35, null, "paint", false],
		[0.35, 0.6, 0.35, 0.45, 0.35, 0.35, null, "paint", false]],
	"food_stall": [[0, 0.55, 0.5, 1.4, 1.1, 0.9, null, "paint", true], [0, 1.12, 0.5, 1.45, 0.05, 0.95, STEEL, "steel", false],
		[0, 2.3, 0.15, 1.4, 0.5, 0.1, Color(1.0, 0.9, 0.6), "", false, 0.8]],
	"locker": [[0, 1.0, 0.25, 1.3, 2.0, 0.45, Color(0.35, 0.5, 0.7), "metal", true], [0, 1.0, 0.48, 0.02, 1.9, 0.02, DARK, "", false]],
	"monitors": [[0, 0.74, 0.4, 1.4, 0.05, 0.7, DARK, "metal", true], [-0.35, 1.2, 0.15, 0.6, 0.4, 0.04, SCREEN, "", false, 0.8],
		[0.35, 1.2, 0.15, 0.6, 0.4, 0.04, SCREEN, "", false, 0.8], [0, 1.65, 0.15, 0.6, 0.4, 0.04, SCREEN, "", false, 0.8]],
	"arcade": [[0, 0.9, 0.4, 0.75, 1.8, 0.7, null, "paint", true], [0, 1.3, 0.76, 0.6, 0.45, 0.02, Color(0.9, 0.4, 1.0), "", false, 1.0],
		[0, 0.95, 0.82, 0.6, 0.05, 0.2, DARK, "", false]],
	"prize_shelf": [[0, 0.9, 0.3, 1.3, 1.8, 0.5, Color(0.9, 0.2, 0.5), "paint", true], [-0.35, 1.3, 0.35, 0.35, 0.35, 0.35, null, "cloth", false],
		[0.35, 0.7, 0.35, 0.35, 0.35, 0.35, null, "cloth", false]],
	"wet_sign": [[0, 0.32, 0.6, 0.3, 0.63, 0.36, Color(1.0, 0.85, 0.1), "paint", false]],
	"barrel": [[0, 0.44, 0.35, 0.56, 0.88, 0.56, Color(0.8, 0.2, 0.15), "metal", true]],
	"extinguisher": [[0, 0.33, 0.2, 0.28, 0.66, 0.3, Color(0.85, 0.1, 0.1), "paint", false]],
	"medkit": [[0, 0.05, 0.35, 0.52, 0.1, 0.35, WHITE, "paint", false]],
	"bumper_car": [[0, 0.3, 0.7, 1.0, 0.45, 1.2, null, "paint", true], [0, 0.12, 0.7, 1.12, 0.2, 1.32, DARK, "", false],
		[0, 0.7, 0.32, 0.8, 0.5, 0.15, DARK, "cloth", false], [0, 0.72, 0.95, 0.3, 0.04, 0.3, DARK, "", false],
		[0, 1.85, 0.3, 0.05, 2.3, 0.05, STEEL, "steel", false]],
	"ring_toss": [[0, 0.45, 0.55, 1.4, 0.9, 0.8, Color(0.92, 0.88, 0.8), "wood", true], [0, 1.05, 0.55, 1.0, 0.3, 0.5, Color(0.4, 0.75, 0.5), "glass", false, 0.2],
		[0, 0.45, 0.96, 1.42, 0.85, 0.02, null, "paint", false]],
	"clown": [[0, 0.6, 0.5, 0.6, 1.2, 0.5, Color(0.95, 0.3, 0.3), "paint", true], [0, 1.45, 0.5, 0.45, 0.45, 0.45, WHITE, "paint", false],
		[0, 1.75, 0.5, 0.6, 0.2, 0.6, Color(0.2, 0.7, 0.95), "paint", false]],
}


## Real-size models (metres, origin at the base) shown in place of some items' boxes.
## item: [file under assets/models/, how far out from the wall point, part indexes it replaces, scale]
## The solid box parts are sized to match each model, so what you bump into is what you see.
## An optional fifth entry adds more models around it: [[item, along, out, turn]] (chairs at a desk).
const MODEL_DIR := "res://assets/models/"
const MODELS := {
	"chair": ["plastic_monobloc_chair_01/plastic_monobloc_chair_01_1k.gltf", 0.4, [0]],
	"wet_sign": ["WetFloorSign_01/WetFloorSign_01_1k.gltf", 0.6, [0]],
	"barrel": ["Barrel_01/Barrel_01_1k.gltf", 0.35, [0]],
	"extinguisher": ["korean_fire_extinguisher_01/korean_fire_extinguisher_01_1k.gltf", 0.2, [0]],
	"medkit": ["medical_box/medical_box_1k.gltf", 0.35, [0]],
	"desk": ["metal_office_desk/metal_office_desk_1k.gltf", 0.43, [0, 1, 2, 5], 0.9, [["chair", 0.1, 1.05, PI + 0.3]]],
	"bookshelf": ["wooden_bookshelf_worn/wooden_bookshelf_worn_1k.gltf", 0.29, [0, 1, 2]],
	"shelf": ["steel_frame_shelves_01/steel_frame_shelves_01_1k.gltf", 0.25, [0, 1, 2], 0.1],   # this file is in decimetres
	"sofa": ["sofa_02/sofa_02_1k.gltf", 0.41, [0, 1]],
	"bench": ["painted_wooden_bench/painted_wooden_bench_1k.gltf", 0.25, [0, 1]],
	"meeting_table": ["dining_table/dining_table_1k.gltf", 0.56, [0, 1, 2, 3], 0.8, [["chair", -0.45, 1.35, PI], ["chair", 0.45, 1.35, PI - 0.2]]],
}

static var _scenes := {}


## The model scene for an item, or null if it has none or its file isn't in the project.
static func model_scene(item: String) -> PackedScene:
	if not MODELS.has(item):
		return null
	if not _scenes.has(item):
		var path: String = MODEL_DIR + String(MODELS[item][0])
		_scenes[item] = load(path) if ResourceLoader.exists(path) else null
	return _scenes[item]


## How far the solid part of any item may reach out from the wall (the wall point is 0.2 m out).
## Cell centres are 3 m from the walls, so this leaves room for spawns and for walking between cells.
const MAX_REACH := 1.55
const WALL_GAP := 0.2


## The furthest any solid part of `item` reaches out from the wall, in metres.
static func reach(item: String) -> float:
	var r := 0.0
	for part in ITEMS[item]:
		if bool(part[8]):
			r = maxf(r, WALL_GAP + float(part[2]) + float(part[5]) / 2)
	return r


## Builds one item at wall point `wallp`, facing into the room along `inw`.
## Returns how many parts it built.
static func place(root: Node3D, item: String, wallp: Vector3, _along: Vector3, inw: Vector3, rng: RandomNumberGenerator) -> int:
	if not ITEMS.has(item):
		return 0
	var yaw := atan2(inw.x, inw.z)
	var along := Vector3(inw.z, 0, -inw.x)
	var n := 0
	var scene := model_scene(item)
	var replaced: Array = []
	if scene != null:
		var model := scene.instantiate() as Node3D
		model.name = "Model_" + item
		model.position = wallp + inw * float(MODELS[item][1])   # same local frame as Level.box
		root.add_child(model)
		var jit := 0.15 if (MODELS[item][2] as Array).size() == 1 else 0.03   # big furniture stays square to the wall
		model.rotation.y = yaw + rng.randf_range(-jit, jit)   # not lined up perfectly, like real things
		if MODELS[item].size() > 3:
			model.scale *= float(MODELS[item][3])
		if MODELS[item].size() > 4:
			for ex in MODELS[item][4]:
				var ex_scene := model_scene(String(ex[0]))
				if ex_scene == null:
					continue
				var em := ex_scene.instantiate() as Node3D
				em.name = "Model_%s_%s" % [item, ex[0]]
				em.position = wallp + along * float(ex[1]) + inw * float(ex[2])
				root.add_child(em)
				em.rotation.y = yaw + float(ex[3]) + rng.randf_range(-0.2, 0.2)
				n += 1
		replaced = MODELS[item][2]
		n += 1
	for k in ITEMS[item].size():
		var part: Array = ITEMS[item][k]
		var pos: Vector3 = wallp + along * float(part[0]) + Vector3.UP * float(part[1]) + inw * float(part[2])
		if k in replaced:
			if bool(part[8]):
				_solid_only(root, pos, Vector3(part[3], part[4], part[5]), yaw)
			continue
		var col = part[6]
		if col == null:
			col = BRIGHT[rng.randi_range(0, BRIGHT.size() - 1)]
		var glow: float = part[9] if part.size() > 9 else 0.0
		Level.box(root, pos, Vector3(part[3], part[4], part[5]), col, bool(part[8]), Vector3(0, yaw, 0), glow, String(part[7]))
		n += 1
	return n


## An invisible solid box (the collision of a part a model now shows).
static func _solid_only(root: Node3D, pos: Vector3, size: Vector3, yaw: float) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	sb.position = pos
	sb.rotation.y = yaw
	root.add_child(sb)
