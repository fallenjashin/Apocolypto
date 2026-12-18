class_name Crew
extends RefCounted
## A crew member's body: a worn hazmat suit in the player's colour with a hard helmet and a dark
## visor, an olive chest rig with pouches, reflective tape, rubber boots and gloves, and two air
## tanks on the back. Built from simple shapes in code, so there is nothing to download.
##
## The feet are at y = 0 and the front is -Z, like the player. The helmet goes on the player's
## head node, so it tilts when they look up or down. animate() swings the arms and legs from how
## fast the player is moving, which every computer already knows, so it costs no network traffic.

const SEE_DIST := 50.0   # body parts aren't drawn past this

static var _mats := {}


## The body under `parent`. Returns the rig for animate(); rig.body is the node to show or hide.
static func build(parent: Node3D, suit_c: Color) -> Dictionary:
	var body := Node3D.new()
	body.name = "Body"
	parent.add_child(body)
	var suit := _suit(suit_c)
	var dark := _suit(suit_c.darkened(0.35))
	var rubber := _plain("rubber", Color(0.07, 0.07, 0.075), 0.92)
	var vest := _local("cloth", Color(0.23, 0.25, 0.17), 0.95)
	var tape := _plain("tape", Color(0.86, 0.86, 0.8), 0.35)
	var tank := _local("metal", Color(0.85, 0.66, 0.15), 0.45, 0.5)
	var rig := {"body": body, "hips": [], "knees": [], "shoulders": [], "elbows": [], "t": 0.0, "gait": 0.0, "carry": 0.0}

	# Hips, belt and legs.
	_box(body, Vector3(0, 0.95, 0), Vector3(0.36, 0.17, 0.23), suit)
	_box(body, Vector3(0, 1.03, 0), Vector3(0.39, 0.055, 0.25), rubber)
	_box(body, Vector3(0, 1.03, -0.128), Vector3(0.07, 0.045, 0.01), _plain("buckle", Color(0.55, 0.55, 0.5), 0.3, 0.8))
	for s in [-1.0, 1.0]:
		var hip := Creatures._hinge(body, Vector3(0.105 * s, 0.93, 0))
		_rod(hip, Vector3.ZERO, Vector3(0, -0.42, 0), 0.088, 0.075, suit)
		_box(hip, Vector3(0.09 * s, -0.22, -0.01), Vector3(0.05, 0.12, 0.1), dark)   # thigh pocket
		var knee := Creatures._hinge(hip, Vector3(0, -0.42, 0))
		_rod(knee, Vector3.ZERO, Vector3(0, -0.36, 0), 0.075, 0.068, suit)
		_rod(knee, Vector3(0, -0.15, 0), Vector3(0, -0.19, 0), 0.08, 0.077, tape)
		_rod(knee, Vector3(0, -0.3, 0), Vector3(0, -0.4, 0), 0.08, 0.085, rubber)    # boot top
		_box(knee, Vector3(0, -0.445, -0.045), Vector3(0.15, 0.12, 0.29), rubber)
		_box(knee, Vector3(0, -0.5, -0.045), Vector3(0.16, 0.025, 0.3), _plain("sole", Color(0.16, 0.12, 0.09), 0.95))
		rig.hips.append(hip)
		rig.knees.append(knee)

	# Torso, chest rig, tape, collar.
	_box(body, Vector3(0, 1.25, 0), Vector3(0.44, 0.5, 0.25), suit)
	_box(body, Vector3(0, 1.3, -0.005), Vector3(0.465, 0.32, 0.275), vest)
	for x in [-0.13, 0.0, 0.13]:
		_box(body, Vector3(x, 1.2, -0.15), Vector3(0.1, 0.11, 0.05), vest)            # pouches
		_box(body, Vector3(x, 1.26, -0.177), Vector3(0.1, 0.02, 0.006), dark)          # pouch flaps
	_box(body, Vector3(-0.12, 1.4, -0.15), Vector3(0.08, 0.05, 0.03), _plain("radio", Color(0.1, 0.1, 0.1), 0.6))
	_box(body, Vector3(0, 1.415, 0), Vector3(0.475, 0.032, 0.285), tape)
	var collar := Creatures._part(body, Creatures._torus(), Vector3(0, 1.505, 0), rubber, Vector3.ZERO, Vector3(0.3, 0.25, 0.27))
	collar.visibility_range_end = SEE_DIST

	# Air pack: a frame with two tanks and a hose up to the helmet.
	_box(body, Vector3(0, 1.26, 0.19), Vector3(0.34, 0.42, 0.12), _local("cloth", Color(0.13, 0.14, 0.11), 0.95))
	for x in [-0.085, 0.085]:
		var t := Creatures._part(body, Creatures._cyl(1.0, 1.0), Vector3(x, 1.27, 0.29), tank, Vector3.ZERO, Vector3(0.075, 0.5, 0.075))
		t.visibility_range_end = SEE_DIST
		var cap := Creatures._part(body, Creatures._sphere(), Vector3(x, 1.52, 0.29), tank, Vector3.ZERO, Vector3(0.15, 0.08, 0.15))
		cap.visibility_range_end = SEE_DIST
		_rod(body, Vector3(x, 1.55, 0.29), Vector3(x, 1.6, 0.29), 0.018, 0.018, rubber)
	_rod(body, Vector3(0.085, 1.6, 0.29), Vector3(0.16, 1.52, 0.05), 0.016, 0.016, rubber)

	# Arms, hanging from the shoulders.
	for s in [-1.0, 1.0]:
		Creatures._part(body, Creatures._sphere(), Vector3(0.25 * s, 1.44, 0), suit, Vector3.ZERO, Vector3(0.16, 0.14, 0.16)).visibility_range_end = SEE_DIST
		var sh := Creatures._hinge(body, Vector3(0.265 * s, 1.43, 0))
		sh.rotation.z = 0.08 * s
		_rod(sh, Vector3.ZERO, Vector3(0, -0.3, 0), 0.066, 0.058, suit)
		_rod(sh, Vector3(0, -0.08, 0), Vector3(0, -0.12, 0), 0.069, 0.067, tape)
		var el := Creatures._hinge(sh, Vector3(0, -0.3, 0))
		_rod(el, Vector3.ZERO, Vector3(0, -0.24, 0), 0.058, 0.052, suit)
		_rod(el, Vector3(0, -0.17, 0), Vector3(0, -0.25, 0), 0.062, 0.06, rubber)    # glove cuff
		Creatures._part(el, Creatures._sphere(), Vector3(0, -0.3, -0.01), rubber, Vector3.ZERO, Vector3(0.1, 0.13, 0.08)).visibility_range_end = SEE_DIST
		rig.shoulders.append(sh)
		rig.elbows.append(el)
	return rig


## The helmet, on the player's head node (which sits 1.6 m up). Returns its root node.
static func helmet(head: Node3D, suit_c: Color) -> Node3D:
	var h := Node3D.new()
	h.name = "Helmet"
	head.add_child(h)
	var shell := Textures.surface("paint", suit_c.lerp(Color(0.92, 0.9, 0.85), 0.55))
	var rubber := _plain("rubber", Color(0.07, 0.07, 0.075), 0.92)
	Creatures._part(h, Creatures._sphere(), Vector3(0, 0.03, 0.02), shell, Vector3.ZERO, Vector3(0.31, 0.32, 0.33)).visibility_range_end = SEE_DIST
	Creatures._part(h, Creatures._box(), Vector3(0, 0.16, 0.02), shell, Vector3.ZERO, Vector3(0.05, 0.05, 0.3)).visibility_range_end = SEE_DIST   # ridge
	var visor := _plain("visor", Color(0.28, 0.22, 0.12), 0.05, 0.85)
	Creatures._part(h, Creatures._sphere(), Vector3(0, 0.01, -0.115), visor, Vector3.ZERO, Vector3(0.23, 0.15, 0.13)).visibility_range_end = SEE_DIST
	# Respirator under the visor, and a lamp on the side.
	Creatures._part(h, Creatures._cyl(1.0, 1.0), Vector3(0, -0.11, -0.13), rubber, Vector3(PI / 2, 0, 0), Vector3(0.05, 0.07, 0.05)).visibility_range_end = SEE_DIST
	for s in [-1.0, 1.0]:
		Creatures._part(h, Creatures._cyl(1.0, 1.0), Vector3(0.07 * s, -0.12, -0.11), rubber, Vector3(PI / 2, 0, 0.6 * s), Vector3(0.035, 0.05, 0.035)).visibility_range_end = SEE_DIST
	var lamp := _local("metal", Color(0.3, 0.3, 0.3), 0.4, 0.6)
	Creatures._part(h, Creatures._cyl(1.0, 1.0), Vector3(0.15, 0.06, -0.08), lamp, Vector3(PI / 2, 0, 0), Vector3(0.035, 0.08, 0.035)).visibility_range_end = SEE_DIST
	Creatures._part(h, Creatures._cyl(1.0, 1.0), Vector3(0.15, 0.06, -0.122), Level.mat(Color(1.0, 0.95, 0.8), 1.5), Vector3(PI / 2, 0, 0), Vector3(0.028, 0.005, 0.028)).visibility_range_end = SEE_DIST
	return h


## One frame of motion. speed is how fast they move over the ground; carrying lifts the arms.
static func animate(rig: Dictionary, dt: float, speed: float, carrying: bool) -> void:
	if rig.is_empty():
		return
	rig.gait = lerpf(rig.gait, clampf(speed / 4.0, 0.0, 1.0), minf(1.0, 10.0 * dt))
	rig.carry = lerpf(rig.carry, 1.0 if carrying else 0.0, minf(1.0, 8.0 * dt))
	rig.t += dt * clampf(speed, 0.0, 9.0) * 2.1
	var g: float = rig.gait
	var c: float = rig.carry
	for i in 2:
		var ph := float(rig.t) + PI * i
		(rig.hips[i] as Node3D).rotation.x = sin(ph) * 0.55 * g
		(rig.knees[i] as Node3D).rotation.x = -maxf(0.0, sin(ph + 1.3)) * 0.9 * g
		var swing := -sin(ph) * 0.45 * g * (1.0 - c)
		(rig.shoulders[i] as Node3D).rotation.x = swing + c * 1.25
		(rig.elbows[i] as Node3D).rotation.x = 0.15 + 0.35 * g * (1.0 - c) + c * 0.2
	(rig.body as Node3D).position.y = absf(sin(float(rig.t))) * 0.035 * g


## True if the body fits the player's collision capsule (0.35 m around, 1.8 m tall, plus the
## helmet and pack poking out a little), so nothing pokes through walls.
static func bounds_ok(holder: Node3D) -> bool:
	var box := AABB()
	var first := true
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	var o := holder.global_position
	return box.position.y >= o.y - 0.05 and box.end.y <= o.y + 1.85 and absf(box.position.x - o.x) <= 0.45 \
		and absf(box.end.x - o.x) <= 0.45 and absf(box.end.z - o.z) <= 0.45


# --- materials ----------------------------------------------------------------

## The suit cloth: the woven fabric texture, laid on in the body's own space so it doesn't
## slide over the suit as the player walks.
static func _suit(c: Color) -> Material:
	return _local("cloth", c, 0.9)


static func _local(kind: String, c: Color, rough: float, metal := 0.0) -> Material:
	var key := "%s|%s|%.2f|%.2f" % [kind, c.to_html(), rough, metal]
	if not _mats.has(key):
		var m: StandardMaterial3D
		var ph := Textures.photo(kind)
		if ph.is_empty():
			m = StandardMaterial3D.new()
			m.albedo_color = c
		else:
			m = Textures._std(ph, true, float(Textures.PHOTO[kind][1]), c, rough, metal, false)
		m.roughness = rough
		m.metallic = metal
		_mats[key] = m
	return _mats[key]


static func _plain(tag: String, c: Color, rough: float, metal := 0.0) -> Material:
	var key := "%s|%s|%.2f|%.2f" % [tag, c.to_html(), rough, metal]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal
		_mats[key] = m
	return _mats[key]


static func _box(parent: Node3D, at: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var mi := Creatures._part(parent, Creatures._box(), at, m, Vector3.ZERO, size)
	mi.visibility_range_end = SEE_DIST
	return mi


static func _rod(parent: Node3D, a: Vector3, b: Vector3, ra: float, rb: float, m: Material) -> MeshInstance3D:
	var mi := Creatures._rod(parent, a, b, ra, rb, m)
	mi.visibility_range_end = SEE_DIST
	return mi
