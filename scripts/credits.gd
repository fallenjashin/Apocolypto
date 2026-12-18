class_name Credits
extends RefCounted
## Everyone whose work is in the game. Every file under res://assets/ must have an entry here
## (the selftest fails otherwise), so nothing ships without its author and license.
##
## Each entry: what it is, who made it, where it came from, the license, and the files it
## covers (paths under res://assets/, or [] for things that aren't files, like the engine).

const ASSET_DIR := "res://assets"

const ENTRIES := [
	{"what": "Godot Engine", "author": "Juan Linietsky, Ariel Manzur and the Godot Engine contributors",
		"source": "https://godotengine.org", "license": "MIT (full text below)", "files": []},
	{"what": "Grey Plaster texture (inside walls)", "author": "Rob Tuytel",
		"source": "https://polyhaven.com/a/grey_plaster", "license": "CC0 1.0 (public domain)",
		"files": ["textures/grey_plaster_albedo.jpg", "textures/grey_plaster_normal.jpg"]},
	{"what": "Interior Tiles texture (hallway and room tile floors)", "author": "Charlotte Baglioni",
		"source": "https://polyhaven.com/a/interior_tiles", "license": "CC0 1.0 (public domain)",
		"files": ["textures/interior_tiles_albedo.jpg", "textures/interior_tiles_normal.jpg"]},
	{"what": "Marble 01 texture (mall hallways)", "author": "Rob Tuytel",
		"source": "https://polyhaven.com/a/marble_01", "license": "CC0 1.0 (public domain)",
		"files": ["textures/marble_01_albedo.jpg", "textures/marble_01_normal.jpg"]},
	{"what": "Laminate Floor 02 texture (wood floors)", "author": "Dario Barresi and Charlotte Baglioni",
		"source": "https://polyhaven.com/a/laminate_floor_02", "license": "CC0 1.0 (public domain)",
		"files": ["textures/laminate_floor_02_albedo.jpg", "textures/laminate_floor_02_normal.jpg"]},
	{"what": "Dirty Carpet texture (carpeted floors)", "author": "Rohit Seervi",
		"source": "https://polyhaven.com/a/dirty_carpet", "license": "CC0 1.0 (public domain)",
		"files": ["textures/dirty_carpet_albedo.jpg", "textures/dirty_carpet_normal.jpg"]},
	{"what": "Metal Plate texture (stairwell and boiler room floors)", "author": "Rob Tuytel",
		"source": "https://polyhaven.com/a/metal_plate", "license": "CC0 1.0 (public domain)",
		"files": ["textures/metal_plate_albedo.jpg", "textures/metal_plate_normal.jpg"]},
	{"what": "Asphalt 02 texture (streets)", "author": "Rob Tuytel",
		"source": "https://polyhaven.com/a/asphalt_02", "license": "CC0 1.0 (public domain)",
		"files": ["textures/asphalt_02_albedo.jpg", "textures/asphalt_02_normal.jpg"]},
	{"what": "Concrete Tiles texture (sidewalks)", "author": "Dimitrios Savva",
		"source": "https://polyhaven.com/a/concrete_tiles", "license": "CC0 1.0 (public domain)",
		"files": ["textures/concrete_tiles_albedo.jpg", "textures/concrete_tiles_normal.jpg"]},
	{"what": "Concrete Floor Worn 001 texture (storage, boiler and loading dock floors)", "author": "Dimitrios Savva, Rico Cilliers",
		"source": "https://polyhaven.com/a/concrete_floor_worn_001", "license": "CC0 1.0 (public domain)",
		"files": ["textures/concrete_floor_worn_001_albedo.jpg", "textures/concrete_floor_worn_001_normal.jpg"]},
	{"what": "Painted Plaster Wall texture (hospital and park walls)", "author": "Amal Kumar",
		"source": "https://polyhaven.com/a/painted_plaster_wall", "license": "CC0 1.0 (public domain)",
		"files": ["textures/painted_plaster_wall_albedo.jpg", "textures/painted_plaster_wall_normal.jpg"]},
	{"what": "Ceiling Interior texture (ceilings)", "author": "Dimitrios Savva",
		"source": "https://polyhaven.com/a/ceiling_interior", "license": "CC0 1.0 (public domain)",
		"files": ["textures/ceiling_interior_albedo.jpg", "textures/ceiling_interior_normal.jpg"]},
	{"what": "Fine Grained Wood texture (doors and wooden furniture)", "author": "Rob Tuytel",
		"source": "https://polyhaven.com/a/fine_grained_wood", "license": "CC0 1.0 (public domain)",
		"files": ["textures/fine_grained_wood_albedo.jpg", "textures/fine_grained_wood_normal.jpg"]},
	{"what": "Rusty Painted Metal texture (shelves, lockers, cabinets and machines)", "author": "Amal Kumar",
		"source": "https://polyhaven.com/a/rusty_painted_metal", "license": "CC0 1.0 (public domain)",
		"files": ["textures/rusty_painted_metal_albedo.jpg", "textures/rusty_painted_metal_normal.jpg"]},
	{"what": "Denim Fabric 03 texture (seats, beds and curtains)", "author": "colormass, Rico Cilliers",
		"source": "https://polyhaven.com/a/denim_fabric_03", "license": "CC0 1.0 (public domain)",
		"files": ["textures/denim_fabric_03_albedo.jpg", "textures/denim_fabric_03_normal.jpg"]},
	{"what": "Brown Leather texture (monster skin)", "author": "Rob Tuytel",
		"source": "https://polyhaven.com/a/brown_leather", "license": "CC0 1.0 (public domain)",
		"files": ["textures/brown_leather_albedo.jpg", "textures/brown_leather_normal.jpg"]},
	{"what": "Wet Floor Sign 01 model (restrooms and janitor's closets)", "author": "Fran Calvente",
		"source": "https://polyhaven.com/a/WetFloorSign_01", "license": "CC0 1.0 (public domain)",
		"files": ["models/WetFloorSign_01/WetFloorSign_01.bin", "models/WetFloorSign_01/WetFloorSign_01_1k.gltf", "models/WetFloorSign_01/textures/WetFloorSign_01_arm_1k.jpg", "models/WetFloorSign_01/textures/WetFloorSign_01_diff_1k.jpg", "models/WetFloorSign_01/textures/WetFloorSign_01_nor_gl_1k.jpg"]},
	{"what": "Barrel 01 model (boiler rooms and loading docks)", "author": "Jorge Camacho",
		"source": "https://polyhaven.com/a/Barrel_01", "license": "CC0 1.0 (public domain)",
		"files": ["models/Barrel_01/Barrel_01.bin", "models/Barrel_01/Barrel_01_1k.gltf", "models/Barrel_01/textures/Barrel_01_explosive_arm_1k.jpg", "models/Barrel_01/textures/Barrel_01_explosive_diff_1k.jpg", "models/Barrel_01/textures/Barrel_01_explosive_nor_gl_1k.jpg"]},
	{"what": "Medical Box model (first aid and supply rooms)", "author": "Ulan Cabanilla",
		"source": "https://polyhaven.com/a/medical_box", "license": "CC0 1.0 (public domain)",
		"files": ["models/medical_box/medical_box.bin", "models/medical_box/medical_box_1k.gltf", "models/medical_box/textures/medical_box_arm_1k.jpg", "models/medical_box/textures/medical_box_diff_1k.jpg", "models/medical_box/textures/medical_box_nor_gl_1k.jpg"]},
	{"what": "Plastic Monobloc Chair 01 model (patient room, desk and conference chairs)", "author": "Kuutti Siitonen",
		"source": "https://polyhaven.com/a/plastic_monobloc_chair_01", "license": "CC0 1.0 (public domain)",
		"files": ["models/plastic_monobloc_chair_01/plastic_monobloc_chair_01.bin", "models/plastic_monobloc_chair_01/plastic_monobloc_chair_01_1k.gltf", "models/plastic_monobloc_chair_01/textures/plastic_monobloc_chair_01_arm_1k.jpg", "models/plastic_monobloc_chair_01/textures/plastic_monobloc_chair_01_diff_1k.jpg", "models/plastic_monobloc_chair_01/textures/plastic_monobloc_chair_01_nor_gl_1k.jpg"]},
	{"what": "Fire Extinguisher 01 model (storage rooms and security offices)", "author": "UM JOORIN",
		"source": "https://polyhaven.com/a/korean_fire_extinguisher_01", "license": "CC0 1.0 (public domain)",
		"files": ["models/korean_fire_extinguisher_01/korean_fire_extinguisher_01.bin", "models/korean_fire_extinguisher_01/korean_fire_extinguisher_01_1k.gltf", "models/korean_fire_extinguisher_01/textures/korean_fire_extinguisher_01_body_arm_1k.jpg", "models/korean_fire_extinguisher_01/textures/korean_fire_extinguisher_01_body_diff_1k.jpg", "models/korean_fire_extinguisher_01/textures/korean_fire_extinguisher_01_body_nor_gl_1k.jpg", "models/korean_fire_extinguisher_01/textures/korean_fire_extinguisher_01_glass_arm_1k.jpg", "models/korean_fire_extinguisher_01/textures/korean_fire_extinguisher_01_glass_diff_1k.jpg", "models/korean_fire_extinguisher_01/textures/korean_fire_extinguisher_01_glass_nor_gl_1k.jpg", "models/korean_fire_extinguisher_01/textures/korean_fire_extinguisher_01_paper_arm_1k.jpg", "models/korean_fire_extinguisher_01/textures/korean_fire_extinguisher_01_paper_diff_1k.jpg", "models/korean_fire_extinguisher_01/textures/korean_fire_extinguisher_01_paper_nor_gl_1k.jpg"]},
	{"what": "Metal Office Desk model (office desks)", "author": "Ulan Cabanilla",
		"source": "https://polyhaven.com/a/metal_office_desk", "license": "CC0 1.0 (public domain)",
		"files": ["models/metal_office_desk/metal_office_desk.bin", "models/metal_office_desk/metal_office_desk_1k.gltf", "models/metal_office_desk/textures/metal_office_desk_arm_1k.jpg", "models/metal_office_desk/textures/metal_office_desk_diff_1k.jpg", "models/metal_office_desk/textures/metal_office_desk_nor_gl_1k.jpg"]},
	{"what": "Steel Frame Shelves 01 model (storage, supply rooms, pharmacies, stockrooms)", "author": "James Ray Cock",
		"source": "https://polyhaven.com/a/steel_frame_shelves_01", "license": "CC0 1.0 (public domain)",
		"files": ["models/steel_frame_shelves_01/steel_frame_shelves_01.bin", "models/steel_frame_shelves_01/steel_frame_shelves_01_1k.gltf", "models/steel_frame_shelves_01/textures/steel_frame_shelves_01_arm_1k.jpg", "models/steel_frame_shelves_01/textures/steel_frame_shelves_01_diff_1k.jpg", "models/steel_frame_shelves_01/textures/steel_frame_shelves_01_nor_gl_1k.jpg"]},
	{"what": "Wooden Bookshelf Worn model (offices)", "author": "Ulan Cabanilla",
		"source": "https://polyhaven.com/a/wooden_bookshelf_worn", "license": "CC0 1.0 (public domain)",
		"files": ["models/wooden_bookshelf_worn/textures/wooden_bookshelf_worn_arm_1k.jpg", "models/wooden_bookshelf_worn/textures/wooden_bookshelf_worn_diff_1k.jpg", "models/wooden_bookshelf_worn/textures/wooden_bookshelf_worn_nor_gl_1k.jpg", "models/wooden_bookshelf_worn/wooden_bookshelf_worn.bin", "models/wooden_bookshelf_worn/wooden_bookshelf_worn_1k.gltf"]},
	{"what": "Sofa 02 model (break rooms)", "author": "Kirill Sannikov",
		"source": "https://polyhaven.com/a/sofa_02", "license": "CC0 1.0 (public domain)",
		"files": ["models/sofa_02/sofa_02.bin", "models/sofa_02/sofa_02_1k.gltf", "models/sofa_02/textures/sofa_02_arm_1k.jpg", "models/sofa_02/textures/sofa_02_diff_1k.jpg", "models/sofa_02/textures/sofa_02_nor_gl_1k.jpg"]},
	{"what": "Painted Wooden Bench model (waiting rooms, shoe stores, staff lockers)", "author": "Kirill Sannikov",
		"source": "https://polyhaven.com/a/painted_wooden_bench", "license": "CC0 1.0 (public domain)",
		"files": ["models/painted_wooden_bench/painted_wooden_bench.bin", "models/painted_wooden_bench/painted_wooden_bench_1k.gltf", "models/painted_wooden_bench/textures/painted_wooden_bench_arm_1k.jpg", "models/painted_wooden_bench/textures/painted_wooden_bench_diff_1k.jpg", "models/painted_wooden_bench/textures/painted_wooden_bench_nor_gl_1k.jpg"]},
	{"what": "Dining Table model (conference rooms)", "author": "Aron Łyczek",
		"source": "https://polyhaven.com/a/dining_table", "license": "CC0 1.0 (public domain)",
		"files": ["models/dining_table/dining_table.bin", "models/dining_table/dining_table_1k.gltf", "models/dining_table/textures/dining_table_arm_1k.jpg", "models/dining_table/textures/dining_table_diff_1k.jpg", "models/dining_table/textures/dining_table_nor_gl_1k.jpg"]},
	{"what": "Sounds: Footsteps (all footsteps)", "author": "GboxMikeFozzy",
		"source": "https://opengameart.org/content/footsteps-0", "license": "CC0 1.0 (public domain)",
		"files": ["sounds/step_1.ogg", "sounds/step_2.ogg", "sounds/step_3.ogg", "sounds/step_4.ogg"]},
	{"what": "Music: Contemplation (home base)", "author": "Joth",
		"source": "https://opengameart.org/content/contemplation-0", "license": "CC0 1.0 (public domain)",
		"files": ["music/home_contemplation.ogg"]},
	{"what": "Music: EmptyCity: Background Music (searching a floor)", "author": "yd",
		"source": "https://opengameart.org/content/emptycity-background-music", "license": "CC0 1.0 (public domain)",
		"files": ["music/floor_empty_city.ogg"]},
	{"what": "Music: I swear I saw it - background track (late at night and in the dark)", "author": "yd",
		"source": "https://opengameart.org/content/i-swear-i-saw-it-background-track", "license": "CC0 1.0 (public domain)",
		"files": ["music/danger_i_saw_it.ogg"]},
	{"what": "Sounds: 80 CC0 creature SFX (monster voices)", "author": "rubberduck",
		"source": "https://opengameart.org/content/80-cc0-creature-sfx", "license": "CC0 1.0 (public domain)",
		"files": ["sounds/skitter_1.ogg", "sounds/skitter_hurt.ogg", "sounds/brute_1.ogg", "sounds/brute_2.ogg", "sounds/brute_roar.ogg", "sounds/glimmer_1.ogg", "sounds/stalker_breath.ogg", "sounds/stalker_1.ogg", "sounds/stalker_2.ogg", "sounds/bloater_1.ogg", "sounds/bloater_2.ogg", "sounds/copycat_reveal.ogg", "sounds/copycat_1.ogg", "sounds/burrower_1.ogg", "sounds/monster_hurt.ogg"]},
	{"what": "Sounds: 80 CC0 creature SFX #2 (more monster voices, the Bloater's pop)", "author": "rubberduck",
		"source": "https://opengameart.org/content/80-cc0-creture-sfx-2", "license": "CC0 1.0 (public domain)",
		"files": ["sounds/skitter_2.ogg", "sounds/glimmer_blink.ogg", "sounds/stalker_hunt.ogg", "sounds/bloater_pop.ogg", "sounds/copycat_bite.ogg"]},
	{"what": "Sounds: 100 CC0 SFX (doors, flashlight click, explosion)", "author": "rubberduck",
		"source": "https://opengameart.org/content/100-cc0-sfx", "license": "CC0 1.0 (public domain)",
		"files": ["sounds/door_open.ogg", "sounds/door_close.ogg", "sounds/torch_click.ogg", "sounds/explosion.ogg"]},
	{"what": "Sounds: 100 CC0 metal and wood SFX (door smashed in, cart strap)", "author": "rubberduck",
		"source": "https://opengameart.org/content/100-cc0-metal-and-wood-sfx", "license": "CC0 1.0 (public domain)",
		"files": ["sounds/door_smash.ogg", "sounds/cart_strap.ogg"]},
	{"what": "Sounds: 100 CC0 SFX #2 (Bloater gas hiss)", "author": "rubberduck",
		"source": "https://opengameart.org/content/100-cc0-sfx-2", "license": "CC0 1.0 (public domain)",
		"files": ["sounds/gas_hiss.ogg"]},
	{"what": "Sounds: 100 CC0 SFX #2 (background sound: hums, machines, dripping taps, pipe knocks)", "author": "rubberduck",
		"source": "https://opengameart.org/content/100-cc0-sfx-2", "license": "CC0 1.0 (public domain)",
		"files": ["sounds/ambient/office_vent.ogg", "sounds/ambient/hospital_hum.ogg", "sounds/ambient/mall_air.ogg",
			"sounds/ambient/park_water.ogg", "sounds/ambient/dark_rumble.ogg", "sounds/ambient/boiler.ogg",
			"sounds/ambient/motor.ogg", "sounds/ambient/arcade.ogg", "sounds/ambient/tap_drip.ogg",
			"sounds/ambient/pipe_knock_1.ogg", "sounds/ambient/pipe_knock_2.ogg", "sounds/ambient/vent_gust.ogg"]},
	{"what": "Sounds: 75 CC0 breaking / falling / hit sfx (Burrower digging, hits)", "author": "rubberduck",
		"source": "https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx", "license": "CC0 1.0 (public domain)",
		"files": ["sounds/burrow_dig_1.ogg", "sounds/burrow_dig_2.ogg", "sounds/burrow_erupt.ogg", "sounds/player_hit.ogg"]},
	{"what": "Sounds: SFX - Circuit breaker (breaker box)", "author": "CleytonKauffman",
		"source": "https://opengameart.org/content/sfx-circuit-breaker", "license": "CC0 1.0 (public domain)",
		"files": ["sounds/breaker_on.ogg", "sounds/breaker_off.ogg"]},
	{"what": "Sounds: Electric Buzz (live Sparker)", "author": "themightyglider",
		"source": "https://opengameart.org/content/electric-buzz", "license": "CC0 1.0 (public domain)",
		"files": ["sounds/spark_buzz.ogg"]},
	{"what": "Sounds: Electricity Game Sound Pack (Sparker shock)", "author": "faxcorp",
		"source": "https://opengameart.org/content/electricity-game-sound-pack", "license": "CC0 1.0 (public domain)",
		"files": ["sounds/spark_zap.ogg"]},
	{"what": "Sounds: Mechanical Sounds (cart rattle)", "author": "BMacZero",
		"source": "https://opengameart.org/content/mechanical-sounds", "license": "CC0 1.0 (public domain)",
		"files": ["sounds/cart_rattle.ogg"]},
]


## Files under res://assets/ that no credits entry covers. Must stay empty.
static func missing() -> Array[String]:
	var covered := {}
	for e in ENTRIES:
		for f in e.files:
			covered[ASSET_DIR + "/" + String(f)] = true
	var out: Array[String] = []
	for f in _files(ASSET_DIR):
		if f.ends_with(".import") or f.ends_with(".uid") or f.get_file() == "LICENSES.md":
			continue
		if not covered.has(f):
			out.append(f)
	return out


## Entries that leave out a source or a license. Must stay empty.
static func incomplete() -> Array[String]:
	var out: Array[String] = []
	for e in ENTRIES:
		if String(e.get("source", "")) == "" or String(e.get("license", "")) == "" or String(e.get("author", "")) == "":
			out.append(String(e.get("what", "?")))
	return out


static func _files(dir: String) -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		out.append(dir + "/" + f)
	for sub in d.get_directories():
		out.append_array(_files(dir + "/" + sub))
	return out


## The text of the credits screen.
static func text() -> String:
	var lines: Array[String] = ["ROOFTOP", "Made by the Rooftop team.", ""]
	for e in ENTRIES:
		lines.append("%s\n    by %s\n    %s\n    License: %s" % [e.what, e.author, e.source, e.license])
		lines.append("")
	lines.append("Floor and wall textures from Poly Haven were shrunk and turned grey so the game can colour them. Model textures were shrunk to 256 px.")
	lines.append("Everything else (the other models and textures, sounds and music) is made in code for this game.")
	lines.append("")
	lines.append("Godot Engine license:")
	lines.append(Engine.get_license_text())
	return "\n".join(lines)
