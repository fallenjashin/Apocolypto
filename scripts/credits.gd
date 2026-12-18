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
	{"what": "Wet Floor Sign 01 model (restrooms and janitor's closets)", "author": "Fran Calvente",
		"source": "https://polyhaven.com/a/WetFloorSign_01", "license": "CC0 1.0 (public domain)",
		"files": ["models/WetFloorSign_01/WetFloorSign_01.bin", "models/WetFloorSign_01/WetFloorSign_01_1k.gltf", "models/WetFloorSign_01/textures/WetFloorSign_01_arm_1k.jpg", "models/WetFloorSign_01/textures/WetFloorSign_01_diff_1k.jpg", "models/WetFloorSign_01/textures/WetFloorSign_01_nor_gl_1k.jpg"]},
	{"what": "Barrel 01 model (boiler rooms and loading docks)", "author": "Jorge Camacho",
		"source": "https://polyhaven.com/a/Barrel_01", "license": "CC0 1.0 (public domain)",
		"files": ["models/Barrel_01/Barrel_01.bin", "models/Barrel_01/Barrel_01_1k.gltf", "models/Barrel_01/textures/Barrel_01_explosive_arm_1k.jpg", "models/Barrel_01/textures/Barrel_01_explosive_diff_1k.jpg", "models/Barrel_01/textures/Barrel_01_explosive_nor_gl_1k.jpg"]},
	{"what": "Medical Box model (first aid and supply rooms)", "author": "Ulan Cabanilla",
		"source": "https://polyhaven.com/a/medical_box", "license": "CC0 1.0 (public domain)",
		"files": ["models/medical_box/medical_box.bin", "models/medical_box/medical_box_1k.gltf", "models/medical_box/textures/medical_box_arm_1k.jpg", "models/medical_box/textures/medical_box_diff_1k.jpg", "models/medical_box/textures/medical_box_nor_gl_1k.jpg"]},
	{"what": "Plastic Monobloc Chair 01 model (patient room chairs)", "author": "Kuutti Siitonen",
		"source": "https://polyhaven.com/a/plastic_monobloc_chair_01", "license": "CC0 1.0 (public domain)",
		"files": ["models/plastic_monobloc_chair_01/plastic_monobloc_chair_01.bin", "models/plastic_monobloc_chair_01/plastic_monobloc_chair_01_1k.gltf", "models/plastic_monobloc_chair_01/textures/plastic_monobloc_chair_01_arm_1k.jpg", "models/plastic_monobloc_chair_01/textures/plastic_monobloc_chair_01_diff_1k.jpg", "models/plastic_monobloc_chair_01/textures/plastic_monobloc_chair_01_nor_gl_1k.jpg"]},
	{"what": "Fire Extinguisher 01 model (storage rooms and security offices)", "author": "UM JOORIN",
		"source": "https://polyhaven.com/a/korean_fire_extinguisher_01", "license": "CC0 1.0 (public domain)",
		"files": ["models/korean_fire_extinguisher_01/korean_fire_extinguisher_01.bin", "models/korean_fire_extinguisher_01/korean_fire_extinguisher_01_1k.gltf", "models/korean_fire_extinguisher_01/textures/korean_fire_extinguisher_01_body_arm_1k.jpg", "models/korean_fire_extinguisher_01/textures/korean_fire_extinguisher_01_body_diff_1k.jpg", "models/korean_fire_extinguisher_01/textures/korean_fire_extinguisher_01_body_nor_gl_1k.jpg", "models/korean_fire_extinguisher_01/textures/korean_fire_extinguisher_01_glass_arm_1k.jpg", "models/korean_fire_extinguisher_01/textures/korean_fire_extinguisher_01_glass_diff_1k.jpg", "models/korean_fire_extinguisher_01/textures/korean_fire_extinguisher_01_glass_nor_gl_1k.jpg", "models/korean_fire_extinguisher_01/textures/korean_fire_extinguisher_01_paper_arm_1k.jpg", "models/korean_fire_extinguisher_01/textures/korean_fire_extinguisher_01_paper_diff_1k.jpg", "models/korean_fire_extinguisher_01/textures/korean_fire_extinguisher_01_paper_nor_gl_1k.jpg"]},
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
