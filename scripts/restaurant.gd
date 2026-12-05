class_name Restaurant
extends Node3D
## The home roof as an open-air restaurant, plus everything that happens on it around the
## asteroid: the diners (your wife among them), the helicopters that drop the specimen
## cage and the military tv (the store), and the people who flee to the elevator.
##
## It is all local scenery built from simple shapes, the same on every peer. The only thing
## that is shared is *when* the evening starts and *which table* the tv lands on (both
## come from Game). After that every peer plays the same timeline: every animation here is a
## pure function of `evening_t` (seconds since the evening started), so tests can jump
## around in time and a late joiner can jump straight to the finished state.

const IMPACT := 4.0          # when the asteroid hits, in evening seconds (Intro uses this too)
const AFTER := 120.0         # "the evening is long over": the settled state
const WIFE_TURN_MAX := 1.2   # how far (radians, about 70 degrees) she can turn her head: not past her shoulders
const STAND_TIME := 0.8
const RUN_SPEED := 4.8
const WIFE_NAME := "your wife"

# Before the asteroid, your phone on the table breaks into an emergency broadcast (seconds).
const BROADCAST_LEN := 41.0
const RING_LEN := 3.0

# Helicopter A carries the cage; B carries the tv. Times are in evening seconds.
const A_IN := 6.0
const A_LOWER0 := 12.0
const A_LOWER1 := 18.0
const A_OUT := 26.0
const B_IN := 7.0
const B_DROP := 12.5
const B_LAND := 21.0
const B_OUT := 28.0

const CAGE_C := Vector3(9.5, 0.0, 9.5)   # the middle of the pen (see Level.PEN_MIN/MAX)
const CAGE_H := 3.4
const HOOK := 7.0                         # cable length between helicopter and cage top
const TABLE_TOP := 0.805
const DOOR_IN := Vector3(15.3, 0.0, 0.0)  # where the fleeing diners vanish: inside the elevator

## Table 0 is yours and your wife's. The tv lands on one of the others.
const TABLES := [
	{"pos": Vector2(4, -6), "ang": 0.0},
	{"pos": Vector2(-4, -12), "ang": 0.5},
	{"pos": Vector2(-12, -4), "ang": 1.4},
	{"pos": Vector2(-4, 1.5), "ang": 0.0},
	{"pos": Vector2(-12, 3), "ang": 0.9},
	{"pos": Vector2(4, -13.5), "ang": 1.0},
	{"pos": Vector2(-13, -13), "ang": 0.2},
	{"pos": Vector2(-9.5, 11.5), "ang": 1.2},
]

## What the emergency broadcast says and when each line appears: [seconds, text, colour].
## The bounties come straight from the species table, so they never drift out of date.
static func broadcast_lines() -> Array:
	var out := [
		[3.0, "BREAKING: the object that entered orbit overnight is not an asteroid.", Color(1, 1, 1)],
		[7.5, "Government scientists confirm it is OCCUPIED. Alien life is aboard.", Color(1, 1, 1)],
		[12.0, "An emergency EVACUATION has been announced for the entire city.", Color(1.0, 0.85, 0.4)],
		[16.0, "Officials say they have a plan to control the situation.", Color(1, 1, 1)],
		[20.0, "To carry it out, the military must STUDY the aliens. That means capturing them alive.", Color(1, 1, 1)],
		[25.0, "BOUNTIES, paid on delivery to military collection:", Color(1.0, 0.85, 0.4)],
	]
	var t := 26.5
	for sp in ["skitter", "brute", "glimmer"]:
		var d: Dictionary = Specimen.SPECIES[sp]
		out.append([t, "%s   $%d   %s" % [String(d.label).to_upper(), int(d.value), Specimen.INFO[sp].blurb], (d.color as Color).lightened(0.35)])
		t += 2.0
	out.append([32.5, "STALKER   no bounty   it hunts people. Stun it and run.", Color(1.0, 0.45, 0.4)])
	out.append([37.0, "WARNING: the object has changed course. IMPACT IMMINENT.", Color(1.0, 0.3, 0.3)])
	return out


## Person 0 is your wife (west seat of table 0, facing the elevator). Persons 1..14 are the
## diners at tables 1..7, two to a table.
const PEOPLE := [
	{"skin": Color(0.86, 0.66, 0.52), "hair": Color(0.16, 0.08, 0.05), "top": Color(0.78, 0.1, 0.16), "bottom": Color(0.6, 0.06, 0.1), "long": true, "dress": true},
	{"skin": Color(0.93, 0.76, 0.64), "hair": Color(0.35, 0.2, 0.1), "top": Color(0.2, 0.3, 0.55), "bottom": Color(0.15, 0.15, 0.2), "long": false, "dress": false},
	{"skin": Color(0.9, 0.72, 0.6), "hair": Color(0.85, 0.7, 0.4), "top": Color(0.9, 0.85, 0.7), "bottom": Color(0.55, 0.4, 0.3), "long": true, "dress": true},
	{"skin": Color(0.55, 0.38, 0.27), "hair": Color(0.06, 0.05, 0.05), "top": Color(0.9, 0.9, 0.92), "bottom": Color(0.12, 0.12, 0.14), "long": false, "dress": false},
	{"skin": Color(0.45, 0.3, 0.2), "hair": Color(0.05, 0.04, 0.04), "top": Color(0.9, 0.55, 0.15), "bottom": Color(0.25, 0.2, 0.3), "long": true, "dress": true},
	{"skin": Color(0.95, 0.8, 0.68), "hair": Color(0.5, 0.15, 0.08), "top": Color(0.25, 0.45, 0.35), "bottom": Color(0.2, 0.2, 0.22), "long": false, "dress": false},
	{"skin": Color(0.8, 0.6, 0.45), "hair": Color(0.1, 0.06, 0.04), "top": Color(0.55, 0.2, 0.5), "bottom": Color(0.1, 0.1, 0.12), "long": true, "dress": true},
	{"skin": Color(0.72, 0.52, 0.38), "hair": Color(0.2, 0.2, 0.22), "top": Color(0.35, 0.2, 0.15), "bottom": Color(0.3, 0.28, 0.22), "long": false, "dress": false},
	{"skin": Color(0.92, 0.74, 0.6), "hair": Color(0.1, 0.07, 0.05), "top": Color(0.15, 0.2, 0.3), "bottom": Color(0.1, 0.12, 0.2), "long": false, "dress": false},
	{"skin": Color(0.62, 0.44, 0.32), "hair": Color(0.08, 0.05, 0.04), "top": Color(0.85, 0.75, 0.2), "bottom": Color(0.4, 0.2, 0.2), "long": true, "dress": true},
	{"skin": Color(0.88, 0.7, 0.58), "hair": Color(0.7, 0.55, 0.3), "top": Color(0.6, 0.75, 0.85), "bottom": Color(0.18, 0.18, 0.22), "long": false, "dress": false},
	{"skin": Color(0.5, 0.34, 0.24), "hair": Color(0.04, 0.04, 0.04), "top": Color(0.4, 0.15, 0.2), "bottom": Color(0.1, 0.1, 0.1), "long": true, "dress": true},
	{"skin": Color(0.94, 0.78, 0.66), "hair": Color(0.3, 0.18, 0.1), "top": Color(0.7, 0.7, 0.72), "bottom": Color(0.2, 0.25, 0.35), "long": false, "dress": false},
	{"skin": Color(0.78, 0.58, 0.44), "hair": Color(0.12, 0.08, 0.05), "top": Color(0.9, 0.4, 0.45), "bottom": Color(0.5, 0.25, 0.3), "long": true, "dress": true},
	{"skin": Color(0.66, 0.47, 0.34), "hair": Color(0.15, 0.12, 0.1), "top": Color(0.25, 0.35, 0.2), "bottom": Color(0.22, 0.2, 0.18), "long": false, "dress": false},
]


## One person: a little skeleton of pivots so the pose code can sit, stand, run and wave.
class Diner extends Node3D:
	var idx := 0
	var hips: Node3D
	var torso: Node3D
	var head: Node3D
	var larm: Node3D
	var lfore: Node3D
	var rarm: Node3D
	var rfore: Node3D
	var lthigh: Node3D
	var lshin: Node3D
	var rthigh: Node3D
	var rshin: Node3D
	var seat := Vector3.ZERO
	var seat_yaw := 0.0
	var path: Array[Vector3] = []
	var path_len := 0.0
	var stand_at := 0.0


var evening_t := -1.0          # -1 = the dinner hasn't ended yet
var clock := 0.0               # always runs: drives the idle animations
var tv_table := 1
var broadcast_t := -1.0        # seconds into the emergency broadcast, -1 = not started
var watch := Vector3.INF       # where your wife looks (the local player's eyes), INF = nowhere in particular
var wife_look := Vector2.ZERO  # her head: x = turn left/right, y = tilt up/down (relative to her body)
var phone: Node3D
var phone_mat: StandardMaterial3D
var tv_screen_mat: StandardMaterial3D
var wave_t0 := -1.0            # when your wife started waving (on `clock`), -1 = not waving
var diners: Array[Diner] = []
var tree_blob: ArrayMesh
var cage: Node3D
var cage_body: StaticBody3D
var cage_pad: Node3D
var cables: Array[MeshInstance3D] = []
var heli_a: Node3D
var heli_b: Node3D
var tv: Node3D
var chute: Node3D
var tv_label: Label3D
var centers: Array[Node3D] = []
var bulbs: MultiMeshInstance3D
var _mats := {}
var _cage_state := -1
var _tv_landed := false


# --- the pieces ---------------------------------------------------------------

func _m(c: Color, rough := 0.85, metal := 0.0, emit := 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [c.to_html(true), rough, metal, emit]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	_mats[key] = m
	return m


func _add(parent: Node, mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO, shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	(mesh as PrimitiveMesh).material = mat
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func _cyl(top: float, bottom: float, h: float, seg := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _sph(r: float, seg := 12) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = maxi(seg / 2, 3)
	return s


static func _caps(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 10
	c.rings = 4
	return c


static func table_pos(i: int) -> Vector3:
	return Vector3(TABLES[i].pos.x, 0.0, TABLES[i].pos.y)


static func seat_pos(i: int, s: int) -> Vector3:
	var a: float = TABLES[i].ang
	var dir := Vector3(cos(a), 0.0, sin(a))
	return table_pos(i) + dir * (1.25 if s == 0 else -1.25)


static func yaw_to(from: Vector3, to: Vector3) -> float:
	var d := to - from
	return atan2(-d.x, -d.z)


## Where a standing person's chest is: where the camera looks to see your wife.
func wife_pos() -> Vector3:
	return seat_pos(0, 1) + Vector3(0, 1.25, 0)


func near_wife(pos: Vector3, r := 4.0) -> bool:
	return Vector2(pos.x, pos.z).distance_to(Vector2(seat_pos(0, 1).x, seat_pos(0, 1).z)) <= r


## The tv's spot on its table.
func tv_pos() -> Vector3:
	return table_pos(tv_table) + Vector3(0, TABLE_TOP, 0)


func tv_ready() -> bool:
	return evening_t >= B_LAND


func tv_near(pos: Vector3, r := 3.4) -> bool:
	return tv_ready() and Vector2(pos.x, pos.z).distance_to(Vector2(tv_pos().x, tv_pos().z)) <= r and absf(pos.y - tv_pos().y) < 3.0


func cage_landed() -> bool:
	return evening_t >= A_LOWER1


## Your wife turns her head toward `watch`, but only as far as her shoulders allow.
func wife_look_target() -> Vector2:
	if watch == Vector3.INF:
		return Vector2.ZERO
	var head := seat_pos(0, 1) + Vector3(0, 1.25, 0)
	var rel := angle_difference(yaw_to(seat_pos(0, 1), table_pos(0)), yaw_to(head, watch))
	var flat := Vector2(watch.x - head.x, watch.z - head.z).length()
	return Vector2(clampf(rel, -WIFE_TURN_MAX, WIFE_TURN_MAX), clampf(atan2(watch.y - head.y, maxf(flat, 0.1)), -0.45, 0.45))


func broadcast_active() -> bool:
	return broadcast_t >= 0.0 and evening_t < 0.0


func broadcast_done() -> bool:
	return broadcast_t >= BROADCAST_LEN


func phone_ringing() -> bool:
	return broadcast_active() and broadcast_t < RING_LEN


## The lines of the broadcast that have appeared so far.
func broadcast_shown() -> Array:
	var out := []
	if broadcast_t < 0.0:
		return out
	for ln in broadcast_lines():
		if broadcast_t >= float(ln[0]):
			out.append(ln)
	return out


## Where the TV faces: toward the middle of the roof.
func tv_yaw() -> float:
	return yaw_to(tv_pos(), Vector3(-4.0, 0.0, 0.0))


func diners_visible() -> int:
	var n := 0
	for d in diners:
		if d.visible:
			n += 1
	return n


# --- building ----------------------------------------------------------------

func build() -> void:
	name = "Restaurant"
	tree_blob = Textures.rock_mesh(1.0, 11, 0.28, 14, 7)
	_deck()
	for i in TABLES.size():
		_table(i)
	_plants()
	_string_lights()
	_extras()
	_cage()
	_tv()
	_phone()
	_furniture()
	_helicopters()
	for k in PEOPLE.size():
		_diner(k)
	_update()


func _deck() -> void:
	# Wooden decking laid over the concrete. Thin and without collision: the roof underneath is still the floor.
	var wood := Color(0.95, 0.85, 0.75)
	Level.box(self, Vector3(-5.75, 0.012, 0.0), Vector3(22.5, 0.024, 34.0), wood, false, Vector3.ZERO, 0.0, "wood")
	Level.box(self, Vector3(9.45, 0.012, -6.0), Vector3(7.9, 0.024, 22.0), wood, false, Vector3.ZERO, 0.0, "wood")


func _table(i: int) -> void:
	var tp := table_pos(i)
	var t := Node3D.new()
	t.name = "Table%d" % i
	t.position = tp
	add_child(t)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.8
	sh.height = 0.85
	cs.shape = sh
	cs.position.y = 0.425
	body.add_child(cs)
	t.add_child(body)
	var iron := _m(Color(0.12, 0.12, 0.13), 0.5, 0.6)
	_add(t, _cyl(0.32, 0.34, 0.05), Vector3(0, 0.025, 0), iron)
	_add(t, _cyl(0.05, 0.06, 0.72), Vector3(0, 0.4, 0), iron)
	_add(t, _cyl(0.72, 0.72, 0.05, 28), Vector3(0, 0.745, 0), Textures.surface("wood", Color(0.9, 0.8, 0.7)))
	var cloth := Textures.surface("cloth", Color(1.0, 1.0, 1.0))
	_add(t, _cyl(0.76, 0.76, 0.03, 28), Vector3(0, 0.79, 0), cloth)
	var drape := _cyl(0.76, 0.9, 0.56, 28)
	drape.cap_top = false
	drape.cap_bottom = false
	_add(t, drape, Vector3(0, 0.51, 0), cloth)
	var a: float = TABLES[i].ang
	var dir := Vector3(cos(a), 0.0, sin(a))
	var perp := Vector3(-dir.z, 0.0, dir.x)
	var china := _m(Color(0.97, 0.97, 0.95), 0.25)
	var silver := _m(Color(0.8, 0.8, 0.82), 0.3, 0.8)
	var glass := _m(Color(0.85, 0.92, 1.0, 0.3), 0.05)
	var wine := _m(Color(0.42, 0.05, 0.12), 0.2)
	for s in 2:
		var sd := dir * (1.0 if s == 0 else -1.0)
		var sp := sd * 0.4 + Vector3(0, TABLE_TOP, 0)
		_add(t, _cyl(0.15, 0.12, 0.02), sp + Vector3(0, 0.01, 0), china)
		var pick := (i * 3 + s) % 3   # three dishes: steak, fish and greens, pasta
		match pick:
			0:
				_add(t, _box(0.11, 0.035, 0.08), sp + Vector3(0, 0.035, 0) + perp * 0.02, _m(Color(0.42, 0.2, 0.12), 0.7), Vector3(0, a, 0))
				_add(t, _sph(0.03), sp + Vector3(0, 0.04, 0) - perp * 0.06, _m(Color(0.3, 0.55, 0.2), 0.8))
				_add(t, _sph(0.035), sp + Vector3(0, 0.04, 0) + sd * 0.06 - perp * 0.02, _m(Color(0.9, 0.8, 0.5), 0.8))
			1:
				_add(t, _box(0.12, 0.03, 0.06), sp + Vector3(0, 0.03, 0), _m(Color(0.95, 0.75, 0.6), 0.6), Vector3(0, a + 0.4, 0))
				_add(t, _sph(0.032), sp + Vector3(0, 0.04, 0) + perp * 0.06, _m(Color(0.25, 0.6, 0.22), 0.8))
				_add(t, _sph(0.028), sp + Vector3(0, 0.04, 0) - perp * 0.05 - sd * 0.04, _m(Color(0.9, 0.3, 0.15), 0.7))
			_:
				_add(t, _cyl(0.06, 0.08, 0.04), sp + Vector3(0, 0.04, 0), _m(Color(0.95, 0.8, 0.45), 0.8))
				_add(t, _sph(0.025), sp + Vector3(0, 0.07, 0), _m(Color(0.75, 0.15, 0.1), 0.6))
		_add(t, _box(0.012, 0.006, 0.17), sp + perp * 0.21 + Vector3(0, 0.003, 0), silver, Vector3(0, a + PI / 2.0, 0))
		_add(t, _box(0.012, 0.006, 0.17), sp - perp * 0.21 + Vector3(0, 0.003, 0), silver, Vector3(0, a + PI / 2.0, 0))
		var gp := sd * 0.52 + perp * 0.2 + Vector3(0, TABLE_TOP, 0)
		_add(t, _cyl(0.034, 0.034, 0.006), gp + Vector3(0, 0.003, 0), glass)
		_add(t, _cyl(0.006, 0.006, 0.09), gp + Vector3(0, 0.05, 0), glass)
		_add(t, _cyl(0.042, 0.022, 0.1), gp + Vector3(0, 0.145, 0), glass)
		_add(t, _cyl(0.033, 0.024, 0.04), gp + Vector3(0, 0.12, 0), wine)
		_chair(i, s)
	# Centrepiece: flowers, a candle, and on some tables bread and a bottle on ice.
	var center := Node3D.new()
	center.name = "Center"
	t.add_child(center)
	centers.append(center)
	var cp := Vector3(0, TABLE_TOP, 0)
	_add(center, _cyl(0.045, 0.055, 0.16), cp + Vector3(0, 0.08, 0), _m(Color(0.7, 0.85, 0.95, 0.5), 0.05))
	_add(center, _sph(0.055), cp + Vector3(0, 0.19, 0), _m(Color(0.25, 0.5, 0.2), 0.9))
	var blooms := [Color(0.95, 0.35, 0.4), Color(0.98, 0.85, 0.3), Color(0.95, 0.95, 0.9), Color(0.85, 0.4, 0.75)]
	for b in 5:
		var ba := TAU * b / 5.0 + float(i)
		_add(center, _sph(0.03, 8), cp + Vector3(cos(ba) * 0.045, 0.22 + 0.01 * (b % 2), sin(ba) * 0.045), _m(blooms[(b + i) % 4], 0.7))
	_add(center, _cyl(0.035, 0.032, 0.05), cp + perp * 0.17 + Vector3(0, 0.025, 0), glass)
	_add(center, _cyl(0.02, 0.02, 0.08), cp + perp * 0.17 + Vector3(0, 0.07, 0), _m(Color(0.98, 0.95, 0.85), 0.6))
	_add(center, _sph(0.013, 6), cp + perp * 0.17 + Vector3(0, 0.12, 0), _m(Color(1.0, 0.7, 0.3), 0.5, 0.0, 4.0))
	if i % 2 == 1:
		_add(center, _cyl(0.1, 0.08, 0.05), cp - perp * 0.2 + Vector3(0, 0.025, 0), _m(Color(0.55, 0.38, 0.2), 0.9))
		for b in 3:
			_add(center, _sph(0.04, 8), cp - perp * 0.2 + Vector3(0.03 * (b - 1), 0.06, 0.02 * (b % 2)), _m(Color(0.85, 0.65, 0.35), 0.8))
	else:
		_add(center, _cyl(0.1, 0.08, 0.2), cp - perp * 0.22 + Vector3(0, 0.1, 0), _m(Color(0.7, 0.72, 0.75), 0.3, 0.8))
		_add(center, _cyl(0.04, 0.04, 0.26), cp - perp * 0.22 + Vector3(0, 0.3, 0), _m(Color(0.08, 0.22, 0.1), 0.2))
		_add(center, _cyl(0.016, 0.02, 0.1), cp - perp * 0.22 + Vector3(0, 0.48, 0), _m(Color(0.08, 0.22, 0.1), 0.2))


func _chair(i: int, s: int) -> void:
	var sp := seat_pos(i, s)
	var c := Node3D.new()
	c.position = sp
	c.rotation.y = yaw_to(sp, table_pos(i))
	add_child(c)
	var wood := Textures.surface("wood", Color(0.75, 0.6, 0.45))
	var cream := _m(Color(0.93, 0.88, 0.78), 0.95)
	_add(c, _box(0.46, 0.05, 0.46), Vector3(0, 0.44, 0), wood)
	_add(c, _box(0.4, 0.045, 0.4), Vector3(0, 0.49, 0), cream)
	for lx in [-0.2, 0.2]:
		for lz in [-0.2, 0.2]:
			_add(c, _box(0.04, 0.42, 0.04), Vector3(lx, 0.21, lz), wood)
	for lx in [-0.2, 0.2]:
		_add(c, _box(0.04, 0.5, 0.04), Vector3(lx, 0.7, 0.21), wood)
	_add(c, _box(0.44, 0.07, 0.03), Vector3(0, 0.93, 0.21), wood)
	_add(c, _box(0.4, 0.07, 0.03), Vector3(0, 0.78, 0.21), wood)
	_add(c, _box(0.4, 0.07, 0.03), Vector3(0, 0.64, 0.21), wood)


func _blob(parent: Node, pos: Vector3, scale_v: Vector3, tint: Color, rot_y := 0.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = tree_blob
	mi.material_override = Textures.surface("leaf", tint)
	mi.position = pos
	mi.scale = scale_v
	mi.rotation.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _planter(pos: Vector3, length: float, yaw: float) -> void:
	var p := Node3D.new()
	p.position = pos
	p.rotation.y = yaw
	add_child(p)
	var wood := Textures.surface("wood", Color(0.7, 0.55, 0.4))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(length, 0.6, 0.7)
	cs.shape = sh
	cs.position.y = 0.3
	body.add_child(cs)
	p.add_child(body)
	_add(p, _box(length, 0.6, 0.7), Vector3(0, 0.3, 0), wood)
	_add(p, _box(length - 0.1, 0.05, 0.6), Vector3(0, 0.62, 0), _m(Color(0.2, 0.13, 0.08), 1.0))
	var greens := [Color(0.55, 0.8, 0.45), Color(0.4, 0.7, 0.4), Color(0.6, 0.85, 0.5), Color(0.35, 0.62, 0.38)]
	var n := int(length / 0.8)
	for k in n:
		var x := (float(k) + 0.5) / n * length - length / 2.0
		_blob(p, Vector3(x, 0.9, 0), Vector3(0.45, 0.38 + 0.08 * (k % 2), 0.38), greens[k % 4], float(k))
	var blooms := [Color(0.95, 0.4, 0.5), Color(0.98, 0.85, 0.3), Color(0.95, 0.95, 0.95), Color(0.8, 0.45, 0.85), Color(1.0, 0.6, 0.25)]
	for k in n * 3:
		var x2 := (float(k) + 0.5) / (n * 3) * length - length / 2.0
		_add(p, _sph(0.045, 6), Vector3(x2, 1.12 + 0.05 * sin(k * 2.3), 0.12 * sin(k * 1.7)), _m(blooms[k % 5], 0.7))


func _tree(pos: Vector3, height: float, seed_v: int) -> void:
	var t := Node3D.new()
	t.position = pos
	add_child(t)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.4
	sh.height = 0.6
	cs.shape = sh
	cs.position.y = 0.3
	body.add_child(cs)
	t.add_child(body)
	_add(t, _cyl(0.42, 0.3, 0.6), Vector3(0, 0.3, 0), Textures.surface("", Color(0.75, 0.38, 0.25)))
	_add(t, _cyl(0.4, 0.4, 0.04), Vector3(0, 0.6, 0), _m(Color(0.2, 0.13, 0.08), 1.0))
	_add(t, _cyl(0.07, 0.1, height), Vector3(0, 0.6 + height / 2.0, 0), _m(Color(0.34, 0.24, 0.16), 0.95))
	var greens := [Color(0.5, 0.78, 0.4), Color(0.35, 0.65, 0.35), Color(0.6, 0.82, 0.45), Color(0.4, 0.7, 0.42)]
	for k in 6:
		var a := TAU * k / 6.0 + seed_v
		var r := 0.7 if k > 0 else 0.0
		_blob(t, Vector3(cos(a) * r, 0.6 + height + 0.25 * (k % 3) - 0.1, sin(a) * r),
			Vector3.ONE * (1.0 + 0.2 * ((k + seed_v) % 3)), greens[k % 4], float(k + seed_v))


func _plants() -> void:
	var edge := Level.ROOF_HALF - 0.5
	for x in [-15.0, -10.5, -6.0, -1.5, 3.0, 7.5, 12.0]:   # north wall
		_planter(Vector3(x, 0, -edge), 3.2, 0.0)
	for z in [-12.0, -7.0, -2.5, 1.5]:                      # west wall (the hospital zipline post is further south)
		_planter(Vector3(-edge, 0, z), 3.2, PI / 2.0)
	for x in [-14.0, -10.5, 4.0, 8.5]:                      # south wall (the mall zipline post sits in between)
		_planter(Vector3(x, 0, edge), 3.2, 0.0)
	for z in [-14.0, -9.5, 5.5]:                            # east wall, either side of the elevator
		_planter(Vector3(edge, 0, z), 3.2, PI / 2.0)
	var trees := [Vector3(-16.4, 0, -16.4), Vector3(15.8, 0, -16.2), Vector3(-16.4, 0, 16.2), Vector3(-16.4, 0, 0.0),
		Vector3(14.6, 0, -6.2), Vector3(-8.5, 0, 16.4), Vector3(0.5, 0, -16.4)]
	for k in trees.size():
		_tree(trees[k], 1.6 + 0.3 * (k % 3), k)


func _string_lights() -> void:
	var poles := [Vector3(11, 0, -9), Vector3(-14, 0, -9), Vector3(-14, 0, 6), Vector3(0, 0, 6)]
	for p in poles:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.08
		sh.height = 3.6
		cs.shape = sh
		cs.position.y = 1.8
		body.add_child(cs)
		body.position = p
		add_child(body)
		_add(body, _cyl(0.05, 0.07, 3.6), Vector3(0, 1.8, 0), _m(Color(0.32, 0.22, 0.15), 0.9))
		_add(body, _cyl(0.2, 0.22, 0.1), Vector3(0, 0.05, 0), _m(Color(0.25, 0.25, 0.27), 0.6, 0.4))
	var lines := [[0, 1], [1, 2], [2, 3], [3, 0]]
	var bulb_xf: Array[Transform3D] = []
	var cable_xf: Array[Transform3D] = []
	for ln in lines:
		var a: Vector3 = poles[ln[0]] + Vector3(0, 3.5, 0)
		var b: Vector3 = poles[ln[1]] + Vector3(0, 3.5, 0)
		var steps := int(a.distance_to(b) / 0.7)
		var prev := a
		for s in range(1, steps + 1):
			var k := float(s) / steps
			var q := a.lerp(b, k)
			q.y -= 0.7 * sin(k * PI)
			bulb_xf.append(Transform3D(Basis(), q + Vector3(0, -0.06, 0)))
			if s % 3 == 0 or s == steps:
				var d := q - prev
				cable_xf.append(Transform3D(Basis.looking_at(d.normalized(), Vector3.UP) * Basis.from_scale(Vector3(1, 1, d.length() + 0.02)), (q + prev) / 2.0))
				prev = q
	bulbs = _multi(_sph(0.055, 6), Level.mat(Color(1.0, 0.82, 0.5), 4.0), bulb_xf)
	_multi(_box(0.025, 0.025, 1.0), _m(Color(0.08, 0.08, 0.09), 0.9), cable_xf)
	# Warm light over the dining area. Few and shadowless, so it stays cheap.
	for lp in [Vector3(-8, 3.2, -5), Vector3(-1, 3.2, -9), Vector3(-6, 3.2, 3), Vector3(3, 2.6, -6)]:
		var l := OmniLight3D.new()
		l.position = lp
		l.light_color = Color(1.0, 0.78, 0.5)
		l.light_energy = 1.1
		l.omni_range = 13
		add_child(l)


func _multi(mesh: Mesh, mat: Material, xfs: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	(mesh as PrimitiveMesh).material = mat
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


func _extras() -> void:
	# A host stand by the elevator, patio heaters and a couple of lanterns on the floor.
	var wood := Textures.surface("wood", Color(0.65, 0.5, 0.38))
	var stand := Node3D.new()
	stand.position = Vector3(11.0, 0, -5.0)
	stand.rotation.y = -0.5
	add_child(stand)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.7, 1.1, 0.5)
	cs.shape = sh
	cs.position.y = 0.55
	body.add_child(cs)
	stand.add_child(body)
	_add(stand, _box(0.7, 1.1, 0.5), Vector3(0, 0.55, 0), wood)
	_add(stand, _box(0.8, 0.05, 0.6), Vector3(0, 1.12, 0.0), wood, Vector3(-0.2, 0, 0))
	_add(stand, _box(0.3, 0.02, 0.22), Vector3(0, 1.16, -0.02), _m(Color(0.95, 0.92, 0.85), 0.8), Vector3(-0.2, 0, 0))
	Level.label(stand, "ROOFTOP BISTRO\nwelcome", Vector3(0, 1.75, 0), 30, Color(1.0, 0.9, 0.65))
	for hp in [Vector3(-8.5, 0, -8.5), Vector3(-8.5, 0, 6.0), Vector3(0.5, 0, -3.0)]:
		var h := Node3D.new()
		h.position = hp
		add_child(h)
		_add(h, _cyl(0.22, 0.25, 0.04), Vector3(0, 0.02, 0), _m(Color(0.2, 0.2, 0.22), 0.5, 0.6))
		_add(h, _cyl(0.04, 0.04, 2.1), Vector3(0, 1.05, 0), _m(Color(0.55, 0.55, 0.58), 0.4, 0.7))
		_add(h, _cyl(0.1, 0.1, 0.3), Vector3(0, 1.9, 0), _m(Color(1.0, 0.45, 0.15), 0.5, 0.0, 1.6))
		var dome := _sph(0.36, 12)
		_add(h, dome, Vector3(0, 2.25, 0), _m(Color(0.55, 0.55, 0.58), 0.4, 0.7)).scale = Vector3(1, 0.4, 1)
	for lp in [Vector3(8.5, 0, 3.2), Vector3(-1.5, 0, -2.5), Vector3(6.0, 0, -11.0), Vector3(-9.0, 0, -9.0), Vector3(-7.0, 0, 0.0)]:
		var lan := Node3D.new()
		lan.position = lp
		add_child(lan)
		_add(lan, _cyl(0.12, 0.14, 0.3), Vector3(0, 0.15, 0), _m(Color(1.0, 0.85, 0.55, 0.6), 0.2, 0.0, 1.6))
		_add(lan, _cyl(0.14, 0.14, 0.03), Vector3(0, 0.015, 0), _m(Color(0.15, 0.15, 0.16), 0.5, 0.6))
		_add(lan, _cyl(0.09, 0.14, 0.04), Vector3(0, 0.32, 0), _m(Color(0.15, 0.15, 0.16), 0.5, 0.6))


# --- the cage and the tv ---------------------------------------------------

func _cage() -> void:
	cage = Node3D.new()
	cage.name = "Cage"
	add_child(cage)
	var o := Vector3(CAGE_C.x, 0, CAGE_C.z)   # the cage node sits at the middle of the pen; children are relative to it
	var steel := Color(0.4, 0.46, 0.34)
	var dark := Color(0.2, 0.22, 0.2)
	var hw := 3.5   # half the 7 m footprint
	# Frame: base rails, corner posts, top rails.
	for sgn in [-1.0, 1.0]:
		Level.box(cage, Vector3(0, 0.08, sgn * hw), Vector3(7.1, 0.16, 0.16), dark, false, Vector3.ZERO, 0.0, "metal")
		Level.box(cage, Vector3(sgn * hw, 0.08, 0), Vector3(0.16, 0.16, 7.1), dark, false, Vector3.ZERO, 0.0, "metal")
		Level.box(cage, Vector3(0, CAGE_H, sgn * hw), Vector3(7.1, 0.14, 0.14), steel, false, Vector3.ZERO, 0.0, "metal")
		Level.box(cage, Vector3(sgn * hw, CAGE_H, 0), Vector3(0.14, 0.14, 7.1), steel, false, Vector3.ZERO, 0.0, "metal")
		for sg2 in [-1.0, 1.0]:
			Level.box(cage, Vector3(sgn * hw, CAGE_H / 2.0, sg2 * hw), Vector3(0.2, CAGE_H, 0.2), steel, false, Vector3.ZERO, 0.0, "metal")
	# The two closed faces (east and south): bars and cross rails.
	for k in 13:
		var off := -hw + 0.3 + k * 0.5
		Level.box(cage, Vector3(hw, CAGE_H / 2.0, off), Vector3(0.06, CAGE_H, 0.06), steel, false, Vector3.ZERO, 0.0, "metal")
		Level.box(cage, Vector3(off, CAGE_H / 2.0, hw), Vector3(0.06, CAGE_H, 0.06), steel, false, Vector3.ZERO, 0.0, "metal")
	for y in [1.1, 2.2]:
		Level.box(cage, Vector3(hw, y, 0), Vector3(0.08, 0.08, 7.0), dark, false, Vector3.ZERO, 0.0, "metal")
		Level.box(cage, Vector3(0, y, hw), Vector3(7.0, 0.08, 0.08), dark, false, Vector3.ZERO, 0.0, "metal")
	# The two open faces (west and north): a tall doorway with a lintel of bars above it.
	for k in 8:
		var off2 := -hw + 0.45 + k * 0.87
		Level.box(cage, Vector3(-hw, 2.9, off2), Vector3(0.06, 1.0, 0.06), steel, false, Vector3.ZERO, 0.0, "metal")
		Level.box(cage, Vector3(off2, 2.9, -hw), Vector3(0.06, 1.0, 0.06), steel, false, Vector3.ZERO, 0.0, "metal")
	Level.box(cage, Vector3(-hw, 2.4, 0), Vector3(0.1, 0.1, 7.0), dark, false, Vector3.ZERO, 0.0, "metal")
	Level.box(cage, Vector3(0, 2.4, -hw), Vector3(7.0, 0.1, 0.1), dark, false, Vector3.ZERO, 0.0, "metal")
	# The roof: bars across, with no collision (specimens are thrown in from above too).
	for k in 12:
		Level.box(cage, Vector3(-hw + 0.3 + k * 0.58, CAGE_H + 0.05, 0), Vector3(0.06, 0.06, 7.0), steel, false, Vector3.ZERO, 0.0, "metal")
	for k in 3:
		Level.box(cage, Vector3(0, CAGE_H + 0.1, -2.4 + k * 2.4), Vector3(7.0, 0.08, 0.08), dark, false, Vector3.ZERO, 0.0, "metal")
	# A steel floor grating and the pickup pad.
	Level.box(cage, Vector3(0, 0.03, 0), Vector3(7.0, 0.06, 7.0), dark, false, Vector3.ZERO, 0.0, "metal")
	cage_pad = Level.box(cage, Vector3(0, 0.07, 0), Vector3(6.2, 0.02, 6.2), Color(0.95, 0.75, 0.2), false, Vector3.ZERO, 0.5)
	Level.label(cage, "SPECIMEN CAGE\nmilitary pickup", Vector3(0, CAGE_H + 1.2, 0), 64, Color(0.95, 0.75, 0.2))
	cage.position = o
	# Collision only on the closed faces, and only once the cage has landed.
	cage_body = StaticBody3D.new()
	cage_body.name = "CageWalls"
	add_child(cage_body)
	var east := CollisionShape3D.new()
	var es := BoxShape3D.new()
	es.size = Vector3(0.3, CAGE_H, 7.0)
	east.shape = es
	east.position = o + Vector3(hw + 0.05, CAGE_H / 2.0, 0)
	cage_body.add_child(east)
	var south := CollisionShape3D.new()
	var ss := BoxShape3D.new()
	ss.size = Vector3(7.0, CAGE_H, 0.3)
	south.shape = ss
	south.position = o + Vector3(0, CAGE_H / 2.0, hw + 0.05)
	cage_body.add_child(south)
	for k in 4:   # the cables the helicopter lifts it by
		var cb := MeshInstance3D.new()
		cb.mesh = _box(0.05, 0.05, 1.0)
		cb.material_override = _m(Color(0.1, 0.1, 0.1), 0.6, 0.5)
		cb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cb)
		cables.append(cb)


func _tv() -> void:
	tv = Node3D.new()
	tv.name = "Tv"
	add_child(tv)
	var olive := _m(Color(0.3, 0.36, 0.24), 0.6, 0.3)
	var steel := _m(Color(0.7, 0.7, 0.72), 0.3, 0.8)
	_add(tv, _cyl(0.15, 0.17, 0.02), Vector3(0, 0.01, 0), steel)
	_add(tv, _box(0.06, 0.12, 0.05), Vector3(0, 0.08, 0), steel)
	_add(tv, _box(0.6, 0.38, 0.1), Vector3(0, 0.33, 0.01), olive)             # the olive military casing
	_add(tv, _box(0.54, 0.32, 0.01), Vector3(0, 0.33, -0.044), _m(Color(0.04, 0.04, 0.05), 0.2))
	tv_screen_mat = _m(Color(0.25, 0.55, 1.0), 0.2, 0.0, 1.3)
	_add(tv, _box(0.5, 0.28, 0.01), Vector3(0, 0.33, -0.05), tv_screen_mat)
	var scr := Label3D.new()
	scr.text = "ALIEN BOUNTY\nNETWORK"
	scr.font_size = 48
	scr.pixel_size = 0.0016
	scr.outline_size = 0
	scr.modulate = Color(1, 1, 1)
	scr.position = Vector3(0, 0.34, -0.058)
	scr.rotation.y = PI
	tv.add_child(scr)
	for sgn in [-1.0, 1.0]:
		_add(tv, _cyl(0.004, 0.004, 0.32), Vector3(sgn * 0.07, 0.65, 0.03), steel, Vector3(0, 0, -sgn * 0.45))
	tv_label = Level.label(tv, "MILITARY TV\nB: aliens and store", Vector3(0, 0.95, 0), 40, Color(0.6, 1.0, 0.6))
	# The parachute: a canopy and its lines, above the tv.
	chute = Node3D.new()
	tv.add_child(chute)
	var canopy := SphereMesh.new()
	canopy.radius = 1.5
	canopy.height = 1.5
	canopy.is_hemisphere = true
	canopy.radial_segments = 16
	canopy.rings = 6
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.95, 0.5, 0.15)
	cmat.roughness = 0.9
	cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(chute, canopy, Vector3(0, 3.4, 0), cmat)
	for k in 8:
		var a := TAU * k / 8.0
		var rim := Vector3(cos(a) * 1.45, 3.4, sin(a) * 1.45)
		var start := Vector3(0, 0.34, 0)
		var d := rim - start
		var ln := _add(chute, _box(0.012, 0.012, 1.0), (rim + start) / 2.0, _m(Color(0.9, 0.9, 0.85), 0.9))
		ln.transform = Transform3D(Basis.looking_at(d.normalized(), Vector3.UP) * Basis.from_scale(Vector3(1, 1, d.length())), (rim + start) / 2.0)
	tv.visible = false


# --- your phone ----------------------------------------------------------------

func _phone() -> void:
	phone = Node3D.new()
	phone.name = "Phone"
	var tp := table_pos(0)
	phone.position = tp + Vector3(0.45, TABLE_TOP + 0.005, -0.42)   # at your place, to your right
	phone.rotation.y = 0.35
	add_child(phone)
	_add(phone, _box(0.145, 0.009, 0.072), Vector3.ZERO, _m(Color(0.1, 0.1, 0.12), 0.25, 0.7))
	phone_mat = StandardMaterial3D.new()
	phone_mat.albedo_color = Color(0.03, 0.04, 0.06)
	phone_mat.emission_enabled = true
	phone_mat.emission = Color(1.0, 0.15, 0.1)
	phone_mat.emission_energy_multiplier = 0.0
	_add(phone, _box(0.132, 0.002, 0.062), Vector3(0, 0.0055, 0), phone_mat)
	var snd := AudioStreamPlayer3D.new()
	snd.name = "Ring"
	snd.stream = _ring_sound()
	snd.unit_size = 6.0
	snd.max_distance = 60.0
	snd.volume_db = 2.0
	phone.add_child(snd)


## Rings and buzzes for the first seconds of the broadcast, then glows like a live news feed.
func _update_phone() -> void:
	var ringing := phone_ringing()
	var live := broadcast_active() and not ringing
	var snd := phone.get_node("Ring") as AudioStreamPlayer3D
	if ringing:
		phone_mat.emission = Color(1.0, 0.15, 0.1) if fmod(clock * 3.0, 1.0) < 0.5 else Color(1.0, 0.9, 0.9)
		phone_mat.emission_energy_multiplier = 2.4
		phone.position.x = table_pos(0).x + 0.45 + 0.004 * sin(clock * 90.0)
		if not snd.playing and is_inside_tree():
			snd.play()
	else:
		phone.position.x = table_pos(0).x + 0.45
		phone_mat.emission = Color(0.4, 0.55, 1.0)
		phone_mat.emission_energy_multiplier = 1.1 if live else 0.0
		if snd.playing:
			snd.stop()


## An emergency-alert style tone: three short double-tone beeps, then a pause.
static func _ring_sound() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 1.2)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var tm := float(i) / rate
		var beep := fposmod(tm, 0.3) < 0.2 and tm < 0.9
		var v := 0.0
		if beep:
			v = (sin(TAU * 853.0 * tm) + sin(TAU * 960.0 * tm)) * 0.3
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w


# --- more furniture ------------------------------------------------------------

## An invisible solid box: furniture you can't walk through.
func _solid(pos: Vector3, size: Vector3, yaw := 0.0) -> void:
	var body := StaticBody3D.new()
	body.position = pos + Vector3(0, size.y / 2.0, 0)
	body.rotation.y = yaw
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	add_child(body)


func _furniture() -> void:
	_bar()
	_lounge()
	_benches()
	_umbrellas()
	_service_pieces()


func _bar() -> void:
	# A bar along the east wall, north of the elevator: counter, stools, bottles and a back shelf.
	var wood := Textures.surface("wood", Color(0.55, 0.38, 0.26))
	var top := _m(Color(0.1, 0.1, 0.11), 0.2, 0.2)
	var steel := _m(Color(0.75, 0.76, 0.78), 0.3, 0.8)
	var b := Node3D.new()
	b.name = "Bar"
	b.position = Vector3(15.3, 0, -11.5)
	add_child(b)
	_solid(b.position, Vector3(0.75, 1.1, 6.0))
	_add(b, _box(0.75, 1.08, 6.0), Vector3(0, 0.54, 0), wood)
	_add(b, _box(1.0, 0.06, 6.2), Vector3(-0.08, 1.11, 0), top)
	_add(b, _box(0.06, 0.06, 5.8), Vector3(-0.45, 0.35, 0), steel)   # foot rail
	_solid(b.position + Vector3(1.3, 0, 0), Vector3(0.5, 0.9, 5.6))
	_add(b, _box(0.5, 0.9, 5.6), Vector3(1.3, 0.45, 0), wood)
	for y in [1.35, 1.75]:
		_add(b, _box(0.25, 0.04, 5.4), Vector3(1.45, y, 0), wood)
	var cols := [Color(0.15, 0.35, 0.15), Color(0.5, 0.25, 0.1), Color(0.7, 0.7, 0.75), Color(0.35, 0.1, 0.15), Color(0.85, 0.75, 0.4), Color(0.1, 0.2, 0.4)]
	for k in 16:
		var z := -2.5 + 0.34 * k
		_add(b, _cyl(0.04, 0.045, 0.28), Vector3(1.45, 1.51, z), _m(cols[k % 6], 0.2, 0.0, 0.0))
		_add(b, _cyl(0.015, 0.025, 0.1), Vector3(1.45, 1.7, z), _m(cols[k % 6], 0.2))
		if k % 2 == 0:
			_add(b, _cyl(0.035, 0.03, 0.09), Vector3(1.45, 1.92, z), _m(Color(0.85, 0.92, 1.0, 0.3), 0.05))
	for k in 5:
		var st := Node3D.new()
		st.position = Vector3(-0.95, 0, -2.2 + 1.1 * k)
		b.add_child(st)
		_add(st, _cyl(0.2, 0.2, 0.06), Vector3(0, 0.72, 0), _m(Color(0.6, 0.15, 0.15), 0.6))
		_add(st, _cyl(0.025, 0.025, 0.68), Vector3(0, 0.36, 0), steel)
		_add(st, _cyl(0.16, 0.18, 0.03), Vector3(0, 0.015, 0), steel)
		_solid(b.position + st.position, Vector3(0.4, 0.75, 0.4))
	var lamp := Level.label(b, "BAR", Vector3(1.0, 2.5, 0), 50, Color(1.0, 0.85, 0.5))
	lamp.billboard = BaseMaterial3D.BILLBOARD_ENABLED


func _sofa(pos: Vector3, toward: Vector3, length: float, fabric: Color) -> void:
	var s := Node3D.new()
	s.position = pos
	s.rotation.y = yaw_to(pos, toward)
	add_child(s)
	var cloth := _m(fabric, 0.95)
	var cush := _m(fabric.lightened(0.15), 0.95)
	var legs := _m(Color(0.2, 0.14, 0.1), 0.6)
	_solid(pos, Vector3(length, 0.9, 0.95), s.rotation.y)
	_add(s, _box(length, 0.3, 0.9), Vector3(0, 0.3, 0), cloth)
	_add(s, _box(length, 0.55, 0.22), Vector3(0, 0.7, 0.34), cloth)
	for a in [-1.0, 1.0]:
		_add(s, _box(0.2, 0.28, 0.9), Vector3(a * (length / 2.0 - 0.1), 0.62, 0), cloth)
	var n := maxi(int(length / 0.7), 1)
	for k in n:
		_add(s, _box(length / n - 0.28 / n * 2.0, 0.14, 0.68), Vector3(-length / 2.0 + (k + 0.5) * length / n, 0.52, -0.08), cush)
	for lx in [-1.0, 1.0]:
		for lz in [-1.0, 1.0]:
			_add(s, _cyl(0.025, 0.02, 0.15), Vector3(lx * (length / 2.0 - 0.1), 0.075, lz * 0.38), legs)
	_add(s, _box(0.34, 0.34, 0.1), Vector3(-length / 2.0 + 0.4, 0.78, 0.2), _m(Color(0.9, 0.7, 0.3), 0.9), Vector3(0.2, 0.1, 0.15))


func _lounge() -> void:
	var c := Vector3(-1.5, 0, 12.0)
	Level.box(self, c + Vector3(0, 0.02, 0), Vector3(4.8, 0.02, 3.6), Color(0.9, 0.82, 0.68), false, Vector3.ZERO, 0.0, "cloth")
	_sofa(c + Vector3(-2.1, 0, 0), c, 2.0, Color(0.2, 0.42, 0.48))
	_sofa(c + Vector3(0, 0, -1.55), c, 2.2, Color(0.2, 0.42, 0.48))
	_sofa(c + Vector3(1.9, 0, 0.3), c, 1.0, Color(0.85, 0.78, 0.65))
	_sofa(c + Vector3(0.2, 0, 1.6), c, 1.0, Color(0.85, 0.78, 0.65))
	var ct := Node3D.new()
	ct.position = c
	add_child(ct)
	_solid(c, Vector3(1.2, 0.42, 0.7))
	_add(ct, _box(1.2, 0.05, 0.7), Vector3(0, 0.4, 0), Textures.surface("wood", Color(0.6, 0.45, 0.32)))
	for lx in [-0.52, 0.52]:
		for lz in [-0.28, 0.28]:
			_add(ct, _box(0.05, 0.38, 0.05), Vector3(lx, 0.19, lz), _m(Color(0.12, 0.12, 0.13), 0.5, 0.6))
	_add(ct, _cyl(0.1, 0.08, 0.14), Vector3(0.2, 0.5, 0.05), _m(Color(0.7, 0.85, 0.95, 0.5), 0.05))
	_add(ct, _sph(0.06, 8), Vector3(0.2, 0.62, 0.05), _m(Color(0.95, 0.4, 0.45), 0.7))
	_add(ct, _box(0.28, 0.025, 0.2), Vector3(-0.3, 0.44, -0.05), _m(Color(0.8, 0.2, 0.2), 0.8), Vector3(0, 0.3, 0))
	for lp in [Vector3(-3.8, 0, 10.3), Vector3(1.4, 0, 14.0)]:   # floor lamps
		var l := Node3D.new()
		l.position = lp
		add_child(l)
		_add(l, _cyl(0.16, 0.18, 0.03), Vector3(0, 0.015, 0), _m(Color(0.2, 0.2, 0.22), 0.5, 0.6))
		_add(l, _cyl(0.015, 0.015, 1.5), Vector3(0, 0.75, 0), _m(Color(0.7, 0.55, 0.3), 0.4, 0.8))
		_add(l, _cyl(0.17, 0.25, 0.3), Vector3(0, 1.62, 0), _m(Color(1.0, 0.9, 0.7, 0.85), 0.5, 0.0, 1.3))
	_tree(Vector3(1.9, 0, 10.2), 2.2, 7)


func _bench(pos: Vector3, yaw: float) -> void:
	var b := Node3D.new()
	b.position = pos
	b.rotation.y = yaw
	add_child(b)
	var wood := Textures.surface("wood", Color(0.62, 0.45, 0.3))
	var iron := _m(Color(0.12, 0.12, 0.13), 0.5, 0.6)
	_solid(pos, Vector3(1.8, 0.8, 0.55), yaw)
	for k in 4:
		_add(b, _box(1.8, 0.04, 0.1), Vector3(0, 0.45, -0.17 + 0.115 * k), wood)
	for k in 3:
		_add(b, _box(1.8, 0.07, 0.03), Vector3(0, 0.62 + 0.11 * k, 0.24), wood, Vector3(-0.15, 0, 0))
	for sx in [-0.8, 0.8]:
		_add(b, _box(0.05, 0.45, 0.45), Vector3(sx, 0.22, 0.0), iron)
		_add(b, _box(0.05, 0.4, 0.05), Vector3(sx, 0.65, 0.24), iron)


func _benches() -> void:
	# Facing outward, to look at the city over the railing.
	_bench(Vector3(-8.0, 0, -16.3), 0.0)
	_bench(Vector3(-4.0, 0, -16.3), 0.0)
	_bench(Vector3(-15.9, 0, -9.5), PI / 2.0)


func _umbrellas() -> void:
	var cols := [Color(0.95, 0.92, 0.82), Color(0.55, 0.7, 0.8), Color(0.95, 0.92, 0.82), Color(0.85, 0.6, 0.5)]
	var steel := _m(Color(0.7, 0.7, 0.72), 0.3, 0.8)
	var k := 0
	for ti in [1, 4, 6, 7]:
		var tp := table_pos(ti)
		var a: float = TABLES[ti].ang
		var perp := Vector3(-sin(a), 0.0, cos(a))
		var base := tp + perp * 1.9
		var u := Node3D.new()
		u.position = base
		add_child(u)
		_solid(base, Vector3(0.3, 1.0, 0.3))
		_add(u, _cyl(0.2, 0.22, 0.06), Vector3(0, 0.03, 0), _m(Color(0.25, 0.25, 0.27), 0.6, 0.4))
		_add(u, _cyl(0.03, 0.03, 2.5), Vector3(0, 1.25, 0), steel)
		var arm_to := -perp * 1.55
		var arm := _add(u, _box(0.04, 0.04, 1.0), Vector3(0, 2.5, 0) + arm_to / 2.0, steel)
		arm.transform = Transform3D(Basis.looking_at(arm_to.normalized(), Vector3.UP) * Basis.from_scale(Vector3(1, 1, arm_to.length())), Vector3(0, 2.5, 0) + arm_to / 2.0)
		var canopy := _cyl(0.02, 1.7, 0.4, 12)
		var cm := StandardMaterial3D.new()
		cm.albedo_color = cols[k % 4]
		cm.roughness = 0.9
		cm.cull_mode = BaseMaterial3D.CULL_DISABLED
		_add(u, canopy, Vector3(0, 2.38, 0) + arm_to, cm)
		k += 1


func _service_pieces() -> void:
	var steel := _m(Color(0.75, 0.76, 0.78), 0.3, 0.8)
	var wood := Textures.surface("wood", Color(0.62, 0.45, 0.3))
	# A dessert trolley.
	var tr := Node3D.new()
	tr.position = Vector3(8.0, 0, -1.6)
	tr.rotation.y = 0.4
	add_child(tr)
	_solid(tr.position, Vector3(1.0, 0.9, 0.6), 0.4)
	_add(tr, _box(0.95, 0.04, 0.55), Vector3(0, 0.85, 0), steel)
	_add(tr, _box(0.95, 0.04, 0.55), Vector3(0, 0.3, 0), steel)
	for lx in [-0.45, 0.45]:
		_add(tr, _box(0.03, 0.85, 0.03), Vector3(lx, 0.42, 0.26), steel)
		_add(tr, _box(0.03, 0.85, 0.03), Vector3(lx, 0.42, -0.26), steel)
		_add(tr, _cyl(0.07, 0.07, 0.04), Vector3(lx, 0.07, 0.3), _m(Color(0.1, 0.1, 0.1), 0.8), Vector3(0, 0, PI / 2.0))
		_add(tr, _cyl(0.07, 0.07, 0.04), Vector3(lx, 0.07, -0.3), _m(Color(0.1, 0.1, 0.1), 0.8), Vector3(0, 0, PI / 2.0))
	_add(tr, _box(0.04, 0.04, 0.55), Vector3(-0.5, 0.95, 0), steel)
	_add(tr, _cyl(0.17, 0.12, 0.09), Vector3(-0.2, 0.92, 0.0), _m(Color(0.95, 0.9, 0.85), 0.4))
	_add(tr, _cyl(0.14, 0.14, 0.1), Vector3(-0.2, 1.01, 0.0), _m(Color(0.95, 0.85, 0.55), 0.8))
	_add(tr, _sph(0.03, 8), Vector3(-0.2, 1.08, 0.0), _m(Color(0.8, 0.1, 0.12), 0.6))
	var dome := _sph(0.2, 12)
	_add(tr, dome, Vector3(0.25, 0.9, 0.0), _m(Color(0.85, 0.92, 1.0, 0.35), 0.05)).scale = Vector3(1, 0.9, 1)
	_add(tr, _cyl(0.1, 0.09, 0.05), Vector3(0.25, 0.9, 0.0), _m(Color(0.95, 0.75, 0.5), 0.8))
	for k in 3:
		_add(tr, _cyl(0.04, 0.04, 0.2), Vector3(-0.3 + 0.12 * k, 0.43, 0.05), _m(Color(0.4, 0.1, 0.15), 0.3))
	# A wine bucket on a stand beside your table.
	var ws := Node3D.new()
	ws.position = table_pos(0) + Vector3(0, 0, -1.9)
	add_child(ws)
	_solid(ws.position, Vector3(0.4, 1.0, 0.4))
	for k in 3:
		var a := TAU * k / 3.0
		_add(ws, _cyl(0.012, 0.012, 1.0), Vector3(cos(a) * 0.12, 0.5, sin(a) * 0.12), steel, Vector3(sin(a) * 0.14, 0, -cos(a) * 0.14))
	_add(ws, _cyl(0.18, 0.12, 0.26), Vector3(0, 0.95, 0), steel)
	_add(ws, _cyl(0.04, 0.04, 0.26), Vector3(0, 1.2, 0), _m(Color(0.08, 0.22, 0.1), 0.2))
	_add(ws, _cyl(0.015, 0.02, 0.1), Vector3(0, 1.38, 0), _m(Color(0.08, 0.22, 0.1), 0.2))
	# A chalkboard menu by the host stand.
	var cb := Node3D.new()
	cb.position = Vector3(9.6, 0, -3.2)
	cb.rotation.y = 0.9
	add_child(cb)
	_solid(cb.position, Vector3(0.7, 1.1, 0.5), 0.9)
	for sgn in [-1.0, 1.0]:
		_add(cb, _box(0.04, 1.2, 0.04), Vector3(sgn * 0.3, 0.55, sgn * -0.15 + 0.15), wood, Vector3(sgn * 0.12, 0, 0))
	_add(cb, _box(0.62, 0.8, 0.04), Vector3(0, 0.7, -0.06), _m(Color(0.1, 0.13, 0.12), 0.9), Vector3(-0.1, 0, 0))
	var menu := Label3D.new()
	menu.text = "TONIGHT\nsteak\nsalmon\npasta"
	menu.font_size = 40
	menu.pixel_size = 0.0022
	menu.outline_size = 0
	menu.modulate = Color(0.95, 0.95, 0.9)
	menu.position = Vector3(0, 0.7, -0.09)
	menu.rotation = Vector3(-0.1, PI, 0)
	cb.add_child(menu)


# --- helicopters -------------------------------------------------------------

func _heli() -> Node3D:
	var h := Node3D.new()
	var olive := _m(Color(0.27, 0.32, 0.22), 0.55, 0.35)
	var dark := _m(Color(0.1, 0.11, 0.1), 0.6, 0.4)
	_add(h, _caps(0.95, 4.2), Vector3(0, 0, 0), olive, Vector3(PI / 2.0, 0, 0))
	_add(h, _sph(0.9, 14), Vector3(0, 0.15, -1.6), _m(Color(0.05, 0.08, 0.12), 0.05, 0.9)).scale = Vector3(0.95, 0.85, 1.0)
	_add(h, _box(0.38, 0.4, 4.4), Vector3(0, 0.25, 3.7), olive)
	_add(h, _box(0.1, 1.5, 0.9), Vector3(0, 0.95, 5.7), olive, Vector3(0.25, 0, 0))
	_add(h, _cyl(0.1, 0.1, 0.5), Vector3(0, 1.15, 0.2), dark)
	var rotor := Node3D.new()
	rotor.name = "Rotor"
	rotor.position = Vector3(0, 1.42, 0.2)
	h.add_child(rotor)
	_add(rotor, _box(10.0, 0.04, 0.35), Vector3.ZERO, dark)
	_add(rotor, _box(0.35, 0.04, 10.0), Vector3.ZERO, dark)
	var disc := _cyl(5.0, 5.0, 0.01, 24)
	_add(rotor, disc, Vector3(0, 0.02, 0), _m(Color(0.8, 0.85, 0.9, 0.1), 1.0))
	var tail := Node3D.new()
	tail.name = "TailRotor"
	tail.position = Vector3(0.25, 1.1, 5.8)
	h.add_child(tail)
	_add(tail, _box(0.04, 1.5, 0.2), Vector3.ZERO, dark)
	_add(tail, _box(0.04, 0.2, 1.5), Vector3.ZERO, dark)
	for sgn in [-1.0, 1.0]:
		_add(h, _box(0.1, 0.1, 3.4), Vector3(sgn * 0.85, -1.15, 0.1), dark)
		_add(h, _box(0.08, 0.9, 0.08), Vector3(sgn * 0.8, -0.7, -0.7), dark, Vector3(0, 0, sgn * 0.15))
		_add(h, _box(0.08, 0.9, 0.08), Vector3(sgn * 0.8, -0.7, 0.9), dark, Vector3(0, 0, sgn * 0.15))
	var lamp := _add(h, _sph(0.12, 8), Vector3(0, -0.85, -2.2), _m(Color(1.0, 1.0, 0.9), 0.3, 0.0, 4.0))
	lamp.name = "Lamp"
	var snd := AudioStreamPlayer3D.new()
	snd.name = "Thump"
	snd.stream = _thump_sound()
	snd.unit_size = 25.0
	snd.max_distance = 400.0
	snd.volume_db = -4.0
	h.add_child(snd)
	h.visible = false
	return h


func _helicopters() -> void:
	heli_a = _heli()
	heli_a.name = "HeliCage"
	add_child(heli_a)
	heli_b = _heli()
	heli_b.name = "HeliTv"
	add_child(heli_b)


static func _thump_sound() -> AudioStreamWAV:
	var rate := 11025
	var n := rate
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in n:
		var ph := fposmod(float(i) / rate * 11.0, 1.0)
		var env := exp(-ph * 8.0)
		var v := (sin(TAU * 52.0 * float(i) / rate) * 0.8 + rng.randf_range(-0.5, 0.5)) * env * 0.7
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w


# --- people ------------------------------------------------------------------

func _diner(k: int) -> void:
	var st: Dictionary = PEOPLE[k]
	var d := Diner.new()
	d.idx = k
	d.name = "Wife" if k == 0 else "Diner%d" % k
	var skin := _m(st.skin, 0.75)
	var top := _m(st.top, 0.85)
	var bottom := _m(st.bottom, 0.9)
	var hair := _m(st.hair, 0.55)
	d.hips = Node3D.new()
	d.add_child(d.hips)
	_add(d.hips, _box(0.34, 0.2, 0.22), Vector3(0, 0.02, 0), bottom)
	if st.dress:
		var skirt := _cyl(0.17, 0.27, 0.5, 14)
		skirt.cap_bottom = false
		_add(d.hips, skirt, Vector3(0, -0.14, 0), top)
	d.torso = Node3D.new()
	d.hips.add_child(d.torso)
	_add(d.torso, _box(0.36, 0.5, 0.2), Vector3(0, 0.29, 0), top)
	_add(d.torso, _sph(0.075, 8), Vector3(-0.2, 0.5, 0), top)
	_add(d.torso, _sph(0.075, 8), Vector3(0.2, 0.5, 0), top)
	_add(d.torso, _cyl(0.04, 0.045, 0.1, 8), Vector3(0, 0.58, 0), skin)
	d.head = Node3D.new()
	d.head.position = Vector3(0, 0.6, 0)
	d.torso.add_child(d.head)
	_add(d.head, _sph(0.115, 14), Vector3(0, 0.1, 0), skin)
	_add(d.head, _sph(0.016, 6), Vector3(-0.042, 0.115, -0.1), _m(Color(0.05, 0.04, 0.04), 0.3))
	_add(d.head, _sph(0.016, 6), Vector3(0.042, 0.115, -0.1), _m(Color(0.05, 0.04, 0.04), 0.3))
	_add(d.head, _sph(0.018, 6), Vector3(0, 0.085, -0.116), skin)
	_add(d.head, _box(0.05, 0.01, 0.01), Vector3(0, 0.04, -0.108), _m(Color(0.65, 0.25, 0.28), 0.5))
	_add(d.head, _sph(0.122, 14), Vector3(0, 0.125, 0.02), hair).scale = Vector3(1.0, 0.85, 1.0)
	if st.long:
		_add(d.head, _box(0.24, 0.4, 0.08), Vector3(0, -0.07, 0.09), hair)
	d.larm = _arm(d.torso, -0.22, top, skin)
	d.rarm = _arm(d.torso, 0.22, top, skin)
	d.lfore = d.larm.get_child(1) as Node3D
	d.rfore = d.rarm.get_child(1) as Node3D
	d.lthigh = _leg(d.hips, -0.09, bottom if not st.dress else skin, skin)
	d.rthigh = _leg(d.hips, 0.09, bottom if not st.dress else skin, skin)
	d.lshin = d.lthigh.get_child(1) as Node3D
	d.rshin = d.rthigh.get_child(1) as Node3D
	# Where they sit, which way they face, and the way they run when the asteroid hits.
	var table := 0 if k == 0 else 1 + (k - 1) / 2
	var seat := 1 if k == 0 else (k - 1) % 2
	d.seat = seat_pos(table, seat)
	d.seat_yaw = yaw_to(d.seat, table_pos(table))
	var out := d.seat + (d.seat - table_pos(table)).normalized() * 1.7
	var jz := float((k * 3) % 5 - 2) * 0.45
	d.path.append(d.seat)
	d.path.append(out)
	d.path.append(Vector3(11.0, 0, jz))
	d.path.append(Vector3(DOOR_IN.x, 0, jz))
	for i in range(1, d.path.size()):
		d.path_len += d.path[i - 1].distance_to(d.path[i])
	d.stand_at = IMPACT + 1.0 + (0.0 if k == 0 else 0.25 * float((k * 7) % 6))
	add_child(d)
	diners.append(d)


func _arm(parent: Node3D, x: float, sleeve: Material, skin: Material) -> Node3D:
	var a := Node3D.new()
	a.position = Vector3(x, 0.5, 0)
	parent.add_child(a)
	_add(a, _caps(0.05, 0.34), Vector3(0, -0.15, 0), sleeve)
	var f := Node3D.new()
	f.position = Vector3(0, -0.3, 0)
	a.add_child(f)
	_add(f, _caps(0.043, 0.32), Vector3(0, -0.14, 0), skin)
	_add(f, _sph(0.05, 8), Vector3(0, -0.31, 0), skin)
	return a


func _leg(parent: Node3D, x: float, pants: Material, skin: Material) -> Node3D:
	var t := Node3D.new()
	t.position = Vector3(x, 0.0, 0)
	parent.add_child(t)
	_add(t, _caps(0.078, 0.5), Vector3(0, -0.22, 0), pants)
	var s := Node3D.new()
	s.position = Vector3(0, -0.44, 0)
	t.add_child(s)
	_add(s, _caps(0.06, 0.46), Vector3(0, -0.2, 0), pants)
	_add(s, _box(0.1, 0.06, 0.26), Vector3(0, -0.43, -0.06), _m(Color(0.12, 0.08, 0.06), 0.6))
	return t


## Where a runner is after `dist` metres along its path, and which way it faces.
func _on_path(d: Diner, dist: float) -> Dictionary:
	var left := dist
	for i in range(1, d.path.size()):
		var a := d.path[i - 1]
		var b := d.path[i]
		var seg := a.distance_to(b)
		if left <= seg or i == d.path.size() - 1:
			var dir := (b - a).normalized()
			return {"pos": a + dir * minf(left, seg), "yaw": atan2(-dir.x, -dir.z)}
		left -= seg
	return {"pos": d.path[0], "yaw": 0.0}


func _pose(d: Diner, et: float) -> void:
	var sit := 1.0
	var run_dist := -1.0
	if et >= 0.0 and et >= d.stand_at:
		var k := (et - d.stand_at) / STAND_TIME
		if k < 1.0:
			sit = 1.0 - smoothstep(0.0, 1.0, k)
		else:
			sit = 0.0
			run_dist = (et - d.stand_at - STAND_TIME) * RUN_SPEED
	if run_dist >= d.path_len:
		d.visible = false   # reached the elevator: gone from the game, until there's something to do with them
		return
	d.visible = true
	var first := _on_path(d, 0.0)
	var hz := lerpf(0.92, 0.48, sit)
	d.lthigh.rotation = Vector3(sit * PI / 2.0, 0, 0)
	d.rthigh.rotation = d.lthigh.rotation
	d.lshin.rotation = Vector3(-sit * PI / 2.0, 0, 0)
	d.rshin.rotation = d.lshin.rotation
	var seat_a := 0.55 * sit
	var seat_f := 0.9 * sit
	d.torso.rotation = Vector3(-sin(PI * (1.0 - sit)) * 0.4 if run_dist < 0.0 else -0.22, 0, 0)
	d.head.rotation = Vector3.ZERO
	d.larm.rotation = Vector3(seat_a, 0, 0)
	d.lfore.rotation = Vector3(seat_f, 0, 0)
	d.rarm.rotation = Vector3(seat_a, 0, 0)
	d.rfore.rotation = Vector3(seat_f, 0, 0)
	if run_dist < 0.0:
		d.position = d.seat
		d.rotation.y = lerp_angle(d.seat_yaw, first.yaw, 1.0 - sit)
		if sit > 0.99:
			var per := 5.0 + float(d.idx % 4)
			var c := fposmod(clock + d.idx * 1.7, per) / per
			var eat := smoothstep(0.0, 0.12, c) * (1.0 - smoothstep(0.3, 0.42, c))
			d.rarm.rotation.x = seat_a + 0.7 * eat
			d.rfore.rotation.x = seat_f + 0.8 * eat
			d.head.rotation = Vector3(0.05 * sin(clock * 0.9 + d.idx), sin(clock * 0.45 + d.idx * 2.0) * 0.4, 0)
			if d.idx == 0:
				d.head.rotation = Vector3(wife_look.y + 0.02 * sin(clock * 0.9), wife_look.x + 0.03 * sin(clock * 0.45), 0)
			if d.idx == 0 and wave_t0 >= 0.0:
				var w := clock - wave_t0
				var up := smoothstep(0.0, 0.5, w)
				d.rarm.rotation = Vector3(seat_a * (1.0 - up), 0, 2.6 * up)
				d.rfore.rotation = Vector3(0, 0, 0.55 * sin(w * 10.0) * up)
				d.head.rotation = Vector3(wife_look.y - 0.05 * up, wife_look.x, 0.12 * up)
		d.hips.position = Vector3(0, hz, 0)
	else:
		var at := _on_path(d, run_dist)
		d.position = at.pos
		d.rotation.y = at.yaw
		var phi := run_dist * 2.6
		d.hips.position = Vector3(0, hz + absf(sin(phi)) * 0.05, 0)
		d.lthigh.rotation.x = sin(phi) * 0.85
		d.rthigh.rotation.x = -sin(phi) * 0.85
		d.lshin.rotation.x = -(0.5 + 0.7 * maxf(0.0, sin(phi + 1.4)))
		d.rshin.rotation.x = -(0.5 + 0.7 * maxf(0.0, -sin(phi + 1.4)))
		d.larm.rotation.x = -sin(phi) * 0.9
		d.rarm.rotation.x = sin(phi) * 0.9
		d.lfore.rotation.x = 1.2
		d.rfore.rotation.x = 1.2


# --- the timeline ------------------------------------------------------------

## Dinner is on: the cage and tv aren't here yet and everyone is seated.
func reset() -> void:
	evening_t = -1.0
	broadcast_t = -1.0
	wave_t0 = -1.0
	_tv_landed = false
	_cage_state = -1
	for c in centers:
		c.visible = true
	_update()


## Your phone starts the emergency broadcast: the asteroid comes when it ends. `table` is where the TV lands.
func start_broadcast(table: int) -> void:
	tv_table = table
	broadcast_t = 0.0
	wave_t0 = -1.0
	_update()


## The evening begins now: the asteroid is about to come down. `table` is where the tv lands.
func start_evening(table: int) -> void:
	tv_table = table
	evening_t = 0.0
	_update()


## Jumps to the finished state (a late joiner, or a game that skips the dinner).
func ensure_after(table: int) -> void:
	if evening_t >= 0.0:
		return
	tv_table = table
	broadcast_t = -1.0
	evening_t = AFTER
	_update()


func wife_wave(on: bool) -> void:
	wave_t0 = clock if on else -1.0


## Moves the timeline forward. Split out so tests can fast-forward it.
func advance(dt: float) -> void:
	clock += dt
	if evening_t >= 0.0:
		evening_t = minf(evening_t + dt, AFTER)
	elif broadcast_t >= 0.0:
		broadcast_t = minf(broadcast_t + dt, BROADCAST_LEN)
	wife_look = wife_look.lerp(wife_look_target(), 1.0 - exp(-7.0 * dt))
	_update()


func _process(delta: float) -> void:
	advance(delta)


func _ease(k: float) -> float:
	return smoothstep(0.0, 1.0, clampf(k, 0.0, 1.0))


func _update() -> void:
	for d in diners:
		_pose(d, evening_t)
	_update_cage_heli(evening_t)
	_update_tv_heli(evening_t)
	for c in centers:
		c.visible = not (evening_t >= B_LAND and centers.find(c) == tv_table)
	tv_label.visible = evening_t >= B_LAND
	tv_screen_mat.emission_energy_multiplier = 1.2 + 0.25 * sin(clock * 5.0)
	_update_phone()


func _spin(h: Node3D) -> void:
	(h.get_node("Rotor") as Node3D).rotation.y = clock * 30.0
	(h.get_node("TailRotor") as Node3D).rotation.x = clock * 40.0


func _set_heli(h: Node3D, pos: Vector3, yaw: float, bank := 0.0) -> void:
	h.visible = true
	h.position = pos
	h.rotation = Vector3(0.0, yaw, bank)
	_spin(h)
	var snd := h.get_node("Thump") as AudioStreamPlayer3D
	if not snd.playing and is_inside_tree():
		snd.play()


func _hide_heli(h: Node3D) -> void:
	h.visible = false
	var snd := h.get_node("Thump") as AudioStreamPlayer3D
	if snd.playing:
		snd.stop()


func _update_cage_heli(et: float) -> void:
	var hover := Vector3(CAGE_C.x, 22.0, CAGE_C.z)
	var start := Vector3(190, 60, 150)
	var away := Vector3(-190, 70, 120)
	var yaw_in := yaw_to(start, hover)
	var yaw_out := yaw_to(hover, away)
	var landed_y := CAGE_H + HOOK + 0.0
	var cage_visible := et >= A_IN
	cage.visible = cage_visible
	var state := 1 if et >= A_LOWER1 else 0
	if state != _cage_state:
		_cage_state = state
		cage_body.collision_layer = 1 if state == 1 else 0
	cage_pad.visible = et >= A_LOWER1
	if et < A_IN or et >= A_OUT:
		_hide_heli(heli_a)
		for c in cables:
			c.visible = false
		if et >= A_OUT:
			cage.position = Vector3(CAGE_C.x, 0, CAGE_C.z)
		return
	var pos := hover
	var yaw := yaw_in
	if et < A_LOWER0:
		var k := _ease((et - A_IN) / (A_LOWER0 - A_IN - 1.0))
		pos = start.lerp(hover, k)
		pos.y += sin(clock * 1.3) * 0.2 * k
	elif et < A_LOWER1:
		var k2 := _ease((et - A_LOWER0) / (A_LOWER1 - A_LOWER0))
		pos = Vector3(hover.x, lerpf(hover.y, landed_y, k2), hover.z)
	elif et < A_LOWER1 + 1.0:
		pos = Vector3(hover.x, landed_y, hover.z)
	else:
		var k3 := _ease((et - A_LOWER1 - 1.0) / (A_OUT - A_LOWER1 - 1.0))
		pos = Vector3(hover.x, landed_y, hover.z).lerp(away, k3)
		yaw = lerp_angle(yaw_in, yaw_out, _ease(k3 * 3.0))
	_set_heli(heli_a, pos, yaw, -0.08 if et < A_LOWER0 else 0.0)
	if et < A_LOWER1:
		var sway := Vector3(sin(clock * 1.1), 0.0, cos(clock * 0.9)) * 0.15 * (1.0 - _ease((et - A_LOWER0) / (A_LOWER1 - A_LOWER0)))
		cage.position = Vector3(pos.x, pos.y - landed_y, pos.z) + sway
	else:
		cage.position = Vector3(CAGE_C.x, 0, CAGE_C.z)
	var hook := pos + Vector3(0, -1.2, 0)
	for i in 4:
		var cb := cables[i]
		cb.visible = et < A_LOWER1
		if not cb.visible:
			continue
		var corner := cage.position + Vector3(3.5 * (1.0 if i % 2 == 0 else -1.0), CAGE_H, 3.5 * (1.0 if i < 2 else -1.0))
		var d := hook - corner
		cb.transform = Transform3D(Basis.looking_at(d.normalized(), Vector3.UP) * Basis.from_scale(Vector3(1, 1, d.length())), (hook + corner) / 2.0)


func _update_tv_heli(et: float) -> void:
	var target := tv_pos()
	var hover := Vector3(target.x, 24.0, target.z)
	var start := Vector3(target.x - 200.0, 40.0, target.z + 45.0)
	var away := Vector3(target.x + 200.0, 55.0, target.z - 30.0)
	var yaw_in := yaw_to(start, hover)
	var yaw_out := yaw_to(hover, away)
	if et < B_IN:
		_hide_heli(heli_b)
		tv.visible = false
		return
	if et >= B_OUT:
		_hide_heli(heli_b)
	else:
		var pos := hover
		var yaw := yaw_in
		if et < B_DROP:
			pos = start.lerp(hover, _ease((et - B_IN) / (B_DROP - B_IN)))
		elif et > B_DROP + 1.5:
			var k := _ease((et - B_DROP - 1.5) / (B_OUT - B_DROP - 1.5))
			pos = hover.lerp(away, k)
			yaw = lerp_angle(yaw_in, yaw_out, _ease(k * 3.0))
		_set_heli(heli_b, pos, yaw, -0.08 if et < B_DROP else 0.0)
	tv.visible = true
	tv.rotation = Vector3(0, tv_yaw(), 0)
	if et < B_DROP:
		# Still hanging under the helicopter, canopy packed.
		var hp := heli_b.position + Vector3(0, -3.0, 0)
		tv.position = hp
		chute.visible = false
	elif et < B_LAND:
		var k2 := (et - B_DROP) / (B_LAND - B_DROP)
		var sway := (1.0 - k2) * 0.9
		tv.position = Vector3(hover.x + sin(clock * 1.2) * sway, lerpf(hover.y - 3.0, target.y, k2), hover.z + cos(clock * 0.9) * sway)
		tv.rotation.z = sin(clock * 1.2) * 0.12 * (1.0 - k2)
		chute.visible = true
		chute.scale = Vector3.ONE * lerpf(0.15, 1.0, _ease((et - B_DROP) / 1.5))
	else:
		tv.position = target
		var fall := clampf((et - B_LAND) / 1.6, 0.0, 1.0)
		chute.visible = fall < 1.0
		chute.scale = Vector3(1.0 + fall, 1.0 - fall * 0.85, 1.0 + fall)
