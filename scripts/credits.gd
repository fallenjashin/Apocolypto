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
	lines.append("Everything else (models, textures, sounds and music) is made in code for this game.")
	lines.append("")
	lines.append("Godot Engine license:")
	lines.append(Engine.get_license_text())
	return "\n".join(lines)
