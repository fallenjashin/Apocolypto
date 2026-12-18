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
	lines.append("Textures from Poly Haven were shrunk and turned grey so the game can colour them.")
	lines.append("Everything else (models, sounds, music and the other textures) is made in code for this game.")
	lines.append("")
	lines.append("Godot Engine license:")
	lines.append(Engine.get_license_text())
	return "\n".join(lines)
