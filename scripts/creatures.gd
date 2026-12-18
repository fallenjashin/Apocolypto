class_name Creatures
extends RefCounted
## Each monster's body, built in code from simple shapes (no model files, nothing to download).
## A body sits inside its specimen's collision box: the box is `size` metres on a side, centred
## on the specimen, so the floor is at y = -size / 2 and the front is -Z.
##
## build() returns a "rig": the parts that move, and how. animate() runs every frame on every
## computer from things they already know (how fast it's moving, whether it's stunned), so
## the motion costs no network traffic.
##
## The main shell of each body uses the specimen's body_mat, so the glows that show its state
## (stunned, enraged, frozen, live) still light up the whole creature.

const SEE_DIST := 45.0   # parts aren't drawn past this distance

static var _meshes := {}


## Builds the body for `species` under `pivot`. Returns the rig for animate().
static func build(pivot: Node3D, species: String, size: float, body: StandardMaterial3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "Body"
	pivot.add_child(root)
	var rig := {"root": root, "walk": [], "idle": [], "spin": [], "stride": 6.0, "t": randf() * 10.0,
		"walk_t": 0.0, "gait": 0.0, "tilt": 0.0}
	var s := size
	var c: Color = body.albedo_color
	match species:
		"skitter": _skitter(rig, root, s, body, c)
		"brute": _brute(rig, root, s, body, c)
		"glimmer": _glimmer(rig, root, s, body, c)
		"sparker": _sparker(rig, root, s, body, c)
		"bloater": _bloater(rig, root, s, body, c)
		"copycat": _copycat(rig, root, s, body, c)
		"burrower": _burrower(rig, root, s, body, c)
		"stalker": _stalker(rig, root, s, body, c)
		_:
			_part(root, _box(Vector3.ONE), Vector3.ZERO, body, Vector3.ZERO, Vector3.ONE * s)
	return rig


## One frame of motion. speed is how fast it's moving over the ground (m/s).
static func animate(rig: Dictionary, dt: float, speed: float, stunned: bool, hunting: bool) -> void:
	if rig.is_empty():
		return
	var want := 0.0 if stunned else clampf(speed / 1.5, 0.0, 1.0)
	rig.gait = lerpf(rig.gait, want, minf(1.0, 8.0 * dt))
	rig.walk_t += dt * (0.0 if stunned else clampf(speed, 0.0, 12.0)) * float(rig.stride)
	var pace := 0.15 if stunned else (2.0 if hunting else 1.0)
	rig.t += dt * pace
	var g: float = rig.gait
	for w in rig.walk:
		(w[0] as Node3D).rotation = (w[1] as Vector3) + (w[2] as Vector3) * sin(float(rig.walk_t) + float(w[3])) * g
	for i in rig.idle:
		var v: Vector3 = (i[2] as Vector3) + (i[3] as Vector3) * sin(float(rig.t) * float(i[4]) + float(i[5]))
		(i[0] as Node3D).set(String(i[1]), v)
	for sp in rig.spin:
		(sp[0] as Node3D).rotation.y += float(sp[1]) * dt * pace
	# Knocked out: it slumps onto its side, then gets back up when the stun wears off.
	rig.tilt = lerpf(rig.tilt, 0.5 if stunned else 0.0, minf(1.0, 6.0 * dt))
	(rig.root as Node3D).rotation.z = rig.tilt


## The space a body takes up, in its pivot's coordinates (for the selftest).
static func bounds(pivot: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in pivot.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D.IDENTITY
		var n: Node = mi
		while n != pivot and n != null:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		var box := t * (mi as MeshInstance3D).get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


# --- the eight bodies -------------------------------------------------------------------

## A low, six-legged beetle with a split shell, four little eyes and twitching feelers.
static func _skitter(rig: Dictionary, root: Node3D, s: float, body: Material, c: Color) -> void:
	var shell := Level.mat(c.darkened(0.45))
	var leg := Level.mat(c.darkened(0.65))
	var eye := Level.mat(Color(0.85, 1.0, 0.45), 4.0)
	_part(root, _sphere(), Vector3(0, -0.2, 0.05) * s, body, Vector3.ZERO, Vector3(0.55, 0.26, 0.75) * s)
	for side in [-1.0, 1.0]:
		_part(root, _sphere(), Vector3(side * 0.12, -0.1, 0.1) * s, shell, Vector3(0, 0, side * 0.18), Vector3(0.3, 0.14, 0.62) * s)
	_part(root, _sphere(), Vector3(0, -0.22, -0.36) * s, body, Vector3.ZERO, Vector3(0.3, 0.2, 0.25) * s)
	for e in [Vector3(-0.06, -0.16, -0.47), Vector3(0.06, -0.16, -0.47), Vector3(-0.11, -0.19, -0.44), Vector3(0.11, -0.19, -0.44)]:
		_part(root, _sphere(), e * s, eye, Vector3.ZERO, Vector3.ONE * 0.06 * s)
	for side in [-1.0, 1.0]:
		var feeler := _hinge(root, Vector3(side * 0.05, -0.15, -0.46) * s)
		_bone(feeler, Vector3.ZERO, Vector3(side * 0.1, 0.18, -0.25) * s, 0.012 * s, leg)
		rig.idle.append([feeler, "rotation", Vector3.ZERO, Vector3(0.25, 0.15, 0), 5.0, side])
	var n := 0
	for z in [-0.2, 0.05, 0.28]:
		for side in [-1.0, 1.0]:
			var hip := _hinge(root, Vector3(side * 0.18, -0.22, z) * s)
			var knee := Vector3(side * 0.18, 0.1, (z - 0.05) * 0.4) * s
			var foot := Vector3(side * 0.28, -0.28, (z - 0.05) * 0.6) * s
			_bone(hip, Vector3.ZERO, knee, 0.025 * s, leg)
			_bone(hip, knee, foot, 0.018 * s, leg)
			# Tripod gait: front and back legs on one side move with the middle leg on the other.
			rig.walk.append([hip, Vector3.ZERO, Vector3(0, 0.45, side * 0.15), PI * float(n % 2)])
			n += 1
	rig.stride = 9.0


## A charging armoured beast on four stubby legs: a bony face shield with two horns, plates
## down its back and small red eyes under the shield.
static func _brute(rig: Dictionary, root: Node3D, s: float, body: Material, c: Color) -> void:
	var bone := Level.mat(Color(0.82, 0.76, 0.62))
	var hide := Level.mat(c.darkened(0.5))
	var eye := Level.mat(Color(1.0, 0.45, 0.15), 4.0)
	_part(root, _sphere(), Vector3(0, -0.02, 0.06) * s, body, Vector3.ZERO, Vector3(0.62, 0.48, 0.92) * s)
	_part(root, _sphere(), Vector3(0, 0.05, 0.18) * s, hide, Vector3.ZERO, Vector3(0.5, 0.36, 0.58) * s)
	var z := -0.24
	for i in 4:
		var h := 0.2 - 0.03 * i
		_part(root, _prism(), Vector3(0, 0.2 + h * 0.4, z) * s, bone, Vector3.ZERO, Vector3(0.18, h, 0.12) * s)
		z += 0.19
	var head := _hinge(root, Vector3(0, -0.06, -0.42) * s)
	_part(head, _sphere(), Vector3(0, 0, -0.04) * s, body, Vector3.ZERO, Vector3(0.32, 0.28, 0.34) * s)
	_part(head, _box(), Vector3(0, 0.06, -0.15) * s, bone, Vector3(-0.35, 0, 0), Vector3(0.5, 0.34, 0.06) * s)
	for side in [-1.0, 1.0]:
		_cone(head, Vector3(side * 0.18, 0.12, -0.17) * s, Vector3(side * 0.24, 0.3, -0.36) * s, 0.05 * s, bone)
		_part(head, _sphere(), Vector3(side * 0.12, -0.06, -0.19) * s, eye, Vector3.ZERO, Vector3.ONE * 0.06 * s)
	rig.idle.append([head, "rotation", Vector3.ZERO, Vector3(0.08, 0.1, 0), 1.3, 0.0])
	var n := 0
	for zz in [-0.24, 0.3]:
		for side in [-1.0, 1.0]:
			var hip := _hinge(root, Vector3(side * 0.2, -0.18, zz) * s)
			_bone(hip, Vector3.ZERO, Vector3(0, -0.29, 0) * s, 0.085 * s, hide)
			_part(hip, _box(), Vector3(0, -0.3, -0.02) * s, bone, Vector3.ZERO, Vector3(0.17, 0.04, 0.2) * s)
			# Diagonal pairs move together, like a trotting animal.
			rig.walk.append([hip, Vector3.ZERO, Vector3(0.45, 0, 0), PI * float((n + int(zz > 0.0)) % 2)])
			n += 1
	_cone(root, Vector3(0, 0.0, 0.5) * s, Vector3(0, -0.12, 0.62) * s, 0.05 * s, hide)
	rig.stride = 4.5


## A drifting glass lantern: a bright core with two eyes inside a pale shell, crystal shards
## circling it and thin tendrils trailing underneath. It never touches the floor.
static func _glimmer(rig: Dictionary, root: Node3D, s: float, body: Material, c: Color) -> void:
	var glass := _glass(Color(0.6, 0.8, 1.0, 0.22))
	var shard := Level.mat(Color(0.75, 0.95, 1.0), 2.5)
	var thread := Level.mat(Color(0.55, 0.7, 1.0), 1.2)
	var eye := Level.mat(Color(1, 1, 1), 5.0)
	var hover := _hinge(root, Vector3(0, 0.05, 0) * s)
	rig.idle.append([hover, "position", Vector3(0, 0.05, 0) * s, Vector3(0, 0.07, 0) * s, 2.2, 0.0])
	_part(hover, _sphere(), Vector3.ZERO, body, Vector3.ZERO, Vector3.ONE * 0.38 * s)
	_part(hover, _sphere(), Vector3.ZERO, glass, Vector3.ZERO, Vector3(0.8, 0.72, 0.8) * s)
	for side in [-1.0, 1.0]:
		_part(hover, _sphere(), Vector3(side * 0.07, 0.04, -0.17) * s, eye, Vector3.ZERO, Vector3.ONE * 0.06 * s)
	var ring := _hinge(hover, Vector3.ZERO)
	for i in 3:
		var a := TAU * i / 3.0
		_part(ring, _prism(), Vector3(cos(a) * 0.55, 0.05 * (i - 1), sin(a) * 0.55) * s, shard,
			Vector3(0.3, -a, PI), Vector3(0.12, 0.22, 0.06) * s)
	rig.spin.append([ring, 1.6])
	for i in 5:
		var a := TAU * i / 5.0
		var top := Vector3(cos(a) * 0.14, -0.26, sin(a) * 0.14) * s
		var t := _hinge(hover, top)
		_bone(t, Vector3.ZERO, Vector3(cos(a) * 0.04, -0.18, sin(a) * 0.04) * s, 0.012 * s, thread)
		rig.idle.append([t, "rotation", Vector3.ZERO, Vector3(0.25, 0, 0.2), 2.5, a])
	rig.stride = 3.0


## A squat brass machine-bug: a glass dome with a glowing filament, two copper prongs with
## balls on top (where the sparks jump), three eyes in a row and four short metal legs.
static func _sparker(rig: Dictionary, root: Node3D, s: float, body: Material, c: Color) -> void:
	var metal := Level.mat(Color(0.25, 0.24, 0.22))
	var copper := Level.mat(Color(0.8, 0.45, 0.25))
	var glass := _glass(Color(1.0, 0.95, 0.7, 0.25))
	var fil := Level.mat(Color(1.0, 0.95, 0.6), 5.0)
	var eye := Level.mat(Color(0.5, 0.95, 1.0), 4.0)
	_part(root, _cyl(0.3, 0.36), Vector3(0, -0.24, 0) * s, body, Vector3.ZERO, Vector3(1, 0.28, 1) * s)
	_part(root, _cyl(0.37, 0.37), Vector3(0, -0.1, 0) * s, metal, Vector3.ZERO, Vector3(1, 0.05, 1) * s)
	_part(root, _dome(), Vector3(0, -0.08, 0) * s, glass, Vector3.ZERO, Vector3.ONE * 0.27 * s)
	_bone(root, Vector3(0, -0.08, 0) * s, Vector3(0, 0.06, 0) * s, 0.015 * s, fil)
	var core := _part(root, _sphere(), Vector3(0, 0.07, 0) * s, fil, Vector3.ZERO, Vector3.ONE * 0.12 * s)
	rig.idle.append([core, "scale", Vector3.ONE * 0.12 * s, Vector3.ONE * 0.03 * s, 23.0, 0.0])
	for side in [-1.0, 1.0]:
		var prong := _hinge(root, Vector3(side * 0.15, -0.08, 0.06) * s)
		_bone(prong, Vector3.ZERO, Vector3(side * 0.16, 0.42, 0.04) * s, 0.025 * s, copper)
		_part(prong, _sphere(), Vector3(side * 0.16, 0.44, 0.04) * s, copper, Vector3.ZERO, Vector3.ONE * 0.11 * s)
		rig.idle.append([prong, "rotation", Vector3.ZERO, Vector3(0.03, 0, 0.04), 31.0, side])
	for x in [-0.1, 0.0, 0.1]:
		_part(root, _sphere(), Vector3(x, -0.2, -0.33) * s, eye, Vector3.ZERO, Vector3.ONE * 0.06 * s)
	var n := 0
	for z in [-0.18, 0.18]:
		for side in [-1.0, 1.0]:
			var hip := _hinge(root, Vector3(side * 0.26, -0.3, z) * s)
			_bone(hip, Vector3.ZERO, Vector3(side * 0.14, -0.2, z * 0.4) * s, 0.03 * s, metal)
			rig.walk.append([hip, Vector3.ZERO, Vector3(0.4, 0, 0), PI * float(n % 2)])
			n += 1
	rig.stride = 8.0


## A big round balloon of a creature with blotchy spots, a puckered mouth, two little vents
## on top and tiny feet. It breathes in and out (a hint it would rather not be squeezed).
static func _bloater(rig: Dictionary, root: Node3D, s: float, body: Material, c: Color) -> void:
	var spot := Level.mat(c.darkened(0.4))
	var dark := Level.mat(c.darkened(0.7))
	var eye := Level.mat(Color(1.0, 0.95, 0.85), 3.5)
	var puff := _hinge(root, Vector3(0, -0.02, 0) * s)
	rig.idle.append([puff, "scale", Vector3.ONE, Vector3(0.05, 0.06, 0.05), 1.7, 0.0])
	_part(puff, _sphere(), Vector3.ZERO, body, Vector3.ZERO, Vector3(0.88, 0.8, 0.9) * s)
	var dirs := [Vector3(0.6, 0.5, 0.2), Vector3(-0.7, 0.3, 0.4), Vector3(0.3, 0.8, 0.5), Vector3(-0.4, 0.6, -0.3),
		Vector3(0.8, -0.1, 0.5), Vector3(-0.6, -0.2, 0.6), Vector3(0.1, 0.3, 0.95)]
	for d in dirs:
		var dir := (d as Vector3).normalized()
		var at := Vector3(dir.x * 0.43, dir.y * 0.39, dir.z * 0.44) * s
		var mi := _part(puff, _sphere(), at, spot, Vector3.ZERO, Vector3(0.14, 0.14, 0.03) * s)
		mi.basis = _facing(dir).scaled(Vector3(0.14, 0.14, 0.03) * s)
	var mouth := _part(puff, _torus(), Vector3(0, -0.08, -0.44) * s, dark, Vector3(PI / 2, 0, 0), Vector3.ONE * 0.12 * s)
	rig.idle.append([mouth, "scale", Vector3.ONE * 0.12 * s, Vector3.ONE * 0.03 * s, 1.7, PI])
	for side in [-1.0, 1.0]:
		_part(puff, _sphere(), Vector3(side * 0.13, 0.13, -0.39) * s, eye, Vector3.ZERO, Vector3.ONE * 0.07 * s)
		_part(puff, _cyl(0.035, 0.05), Vector3(side * 0.1, 0.42, 0.08) * s, dark, Vector3(0, 0, -side * 0.3), Vector3(1, 0.1, 1) * s)
	var n := 0
	for side in [-1.0, 1.0]:
		var hip := _hinge(root, Vector3(side * 0.15, -0.4, -0.02) * s)
		_part(hip, _sphere(), Vector3(0, -0.05, -0.03) * s, dark, Vector3.ZERO, Vector3(0.14, 0.09, 0.2) * s)
		rig.walk.append([hip, Vector3.ZERO, Vector3(0.6, 0, 0), PI * n])
		n += 1
	rig.walk.append([puff, Vector3.ZERO, Vector3(0, 0, 0.08), 0.0])   # waddles side to side
	rig.stride = 7.0


## What a Copycat really is: a crate-shaped mouth on four spindly legs. The lid is its upper
## jaw, lined with teeth, and it chomps as it runs. Its two eyes sit on the lid.
static func _copycat(rig: Dictionary, root: Node3D, s: float, body: Material, c: Color) -> void:
	var tooth := Level.mat(Color(0.95, 0.93, 0.85))
	var flesh := Level.mat(Color(0.55, 0.12, 0.2))
	var leg := Level.mat(c.darkened(0.6))
	var eye := Level.mat(Color(1, 0.95, 0.5), 5.0)
	_part(root, _box(), Vector3(0, -0.1, 0) * s, body, Vector3.ZERO, Vector3(0.7, 0.36, 0.7) * s)
	_part(root, _box(), Vector3(0, 0.08, 0) * s, flesh, Vector3.ZERO, Vector3(0.6, 0.02, 0.6) * s)
	_part(root, _sphere(), Vector3(0, 0.1, 0.05) * s, Level.mat(Color(0.85, 0.35, 0.45)), Vector3.ZERO, Vector3(0.3, 0.08, 0.4) * s)
	for i in 6:
		_part(root, _prism(), Vector3(-0.26 + i * 0.104, 0.12, -0.31) * s, tooth, Vector3.ZERO, Vector3(0.06, 0.09, 0.04) * s)
	var lid := _hinge(root, Vector3(0, 0.1, 0.35) * s)
	_part(lid, _box(), Vector3(0, 0.07, -0.36) * s, body, Vector3.ZERO, Vector3(0.72, 0.12, 0.72) * s)
	for i in 6:
		_part(lid, _prism(), Vector3(-0.26 + i * 0.104, -0.02, -0.66) * s, tooth, Vector3(PI, 0, 0), Vector3(0.06, 0.09, 0.04) * s)
	for side in [-1.0, 1.0]:
		_part(lid, _sphere(), Vector3(side * 0.16, 0.16, -0.66) * s, eye, Vector3.ZERO, Vector3(0.1, 0.07, 0.06) * s)
	rig.walk.append([lid, Vector3(-0.15, 0, 0), Vector3(-0.35, 0, 0), 0.0])
	var n := 0
	for z in [-1.0, 1.0]:
		for side in [-1.0, 1.0]:
			var hip := _hinge(root, Vector3(side * 0.3, -0.24, z * 0.28) * s)
			var knee := Vector3(side * 0.16, 0.12, z * 0.12) * s
			_bone(hip, Vector3.ZERO, knee, 0.025 * s, leg)
			_bone(hip, knee, Vector3(side * 0.14, -0.26, z * 0.16) * s, 0.018 * s, leg)
			rig.walk.append([hip, Vector3.ZERO, Vector3(0, 0.5, 0), PI * float((n + int(z > 0.0)) % 2)])
			n += 1
	rig.stride = 9.0


## A blind digging worm-mole: four body segments that ripple as it moves, a pink snout and two
## big shovel claws that paw at the floor.
static func _burrower(rig: Dictionary, root: Node3D, s: float, body: Material, c: Color) -> void:
	var dark := Level.mat(c.darkened(0.45))
	var claw := Level.mat(Color(0.2, 0.17, 0.14))
	var pink := Level.mat(Color(0.9, 0.55, 0.55))
	var eye := Level.mat(Color(0.8, 0.25, 0.15), 1.5)
	var segs := [[-0.22, 0.3], [0.04, 0.28], [0.27, 0.24], [0.44, 0.18]]
	var i := 0
	for sg in segs:
		var seg := _hinge(root, Vector3(0, -0.5 + float(sg[1]), float(sg[0])) * s)
		_part(seg, _sphere(), Vector3.ZERO, body if i < 3 else dark, Vector3.ZERO, Vector3(2.0, 1.85, 1.6) * float(sg[1]) * s)
		rig.walk.append([seg, Vector3.ZERO, Vector3(0.06, 0.12, 0), -1.2 * i])
		i += 1
	_cone(root, Vector3(0, -0.22, -0.46) * s, Vector3(0, -0.26, -0.66) * s, 0.12 * s, pink)
	_part(root, _sphere(), Vector3(0, -0.26, -0.66) * s, pink, Vector3.ZERO, Vector3.ONE * 0.07 * s)
	for side in [-1.0, 1.0]:
		_part(root, _sphere(), Vector3(side * 0.12, -0.12, -0.48) * s, eye, Vector3.ZERO, Vector3.ONE * 0.035 * s)
		var arm := _hinge(root, Vector3(side * 0.24, -0.33, -0.36) * s)
		_part(arm, _box(), Vector3(side * 0.05, -0.08, -0.1) * s, claw, Vector3(0.4, 0, side * 0.5), Vector3(0.22, 0.05, 0.26) * s)
		for k in 3:
			_cone(arm, Vector3(side * (0.0 + k * 0.05), -0.14, -0.2) * s, Vector3(side * (0.02 + k * 0.06), -0.17, -0.3) * s, 0.02 * s, claw)
		rig.walk.append([arm, Vector3.ZERO, Vector3(0.6, 0, 0), PI * float(side > 0.0)])
	rig.stride = 5.0


## A gaunt thing that crawls on long thin arms. Its narrow head carries a cluster of six pale
## eyes; ridged spikes run down its back and a long tail sways behind it.
static func _stalker(rig: Dictionary, root: Node3D, s: float, body: Material, c: Color) -> void:
	var limb := Level.mat(c.darkened(0.2))
	var spike := Level.mat(Color(0.3, 0.22, 0.32))
	var eye := Level.mat(Color(0.9, 0.75, 1.0), 6.0)
	var mouth := Level.mat(Color(0.05, 0.02, 0.05))
	_part(root, _sphere(), Vector3(0, 0.02, 0.05) * s, body, Vector3(0.2, 0, 0), Vector3(0.32, 0.28, 0.85) * s)
	for k in 5:
		var z := -0.25 + k * 0.14
		_cone(root, Vector3(0, 0.14 - z * 0.18, z) * s, Vector3(0, 0.27 - z * 0.18, z + 0.05) * s, 0.035 * s, spike)
	_bone(root, Vector3(0, 0.1, -0.3) * s, Vector3(0, 0.2, -0.46) * s, 0.06 * s, limb)
	var head := _hinge(root, Vector3(0, 0.21, -0.5) * s)
	_part(head, _sphere(), Vector3(0, 0, -0.05) * s, body, Vector3.ZERO, Vector3(0.24, 0.2, 0.32) * s)
	_part(head, _box(), Vector3(0, -0.07, -0.19) * s, mouth, Vector3.ZERO, Vector3(0.03, 0.1, 0.02) * s)
	for e in [Vector3(0, 0.06, -0.2), Vector3(-0.06, 0.03, -0.19), Vector3(0.06, 0.03, -0.19),
			Vector3(-0.09, -0.02, -0.16), Vector3(0.09, -0.02, -0.16), Vector3(0, 0.0, -0.21)]:
		_part(head, _sphere(), e * s, eye, Vector3.ZERO, Vector3.ONE * 0.04 * s)
	rig.idle.append([head, "rotation", Vector3.ZERO, Vector3(0.1, 0.25, 0.05), 1.1, 0.0])
	var n := 0
	for side in [-1.0, 1.0]:
		var sh := _hinge(root, Vector3(side * 0.14, 0.0, -0.24) * s)
		var elbow := Vector3(side * 0.2, 0.08, -0.16) * s
		var hand := Vector3(side * 0.16, -0.5, -0.3) * s
		_bone(sh, Vector3.ZERO, elbow, 0.035 * s, limb)
		_bone(sh, elbow, hand, 0.028 * s, limb)
		for f in 3:
			_cone(sh, hand, hand + Vector3(side * 0.03 * (f - 1), 0.0, -0.08) * s, 0.012 * s, spike)
		rig.walk.append([sh, Vector3.ZERO, Vector3(0.5, 0, 0), PI * n])
		var hip := _hinge(root, Vector3(side * 0.12, -0.06, 0.32) * s)
		var knee := Vector3(side * 0.16, -0.05, -0.08) * s
		_bone(hip, Vector3.ZERO, knee, 0.04 * s, limb)
		_bone(hip, knee, Vector3(side * 0.13, -0.44, 0.1) * s, 0.03 * s, limb)
		rig.walk.append([hip, Vector3.ZERO, Vector3(0.45, 0, 0), PI * n + PI])
		n += 1
	var tail := _hinge(root, Vector3(0, -0.02, 0.45) * s)
	_bone(tail, Vector3.ZERO, Vector3(0, 0.08, 0.2) * s, 0.04 * s, limb)
	_bone(tail, Vector3(0, 0.08, 0.2) * s, Vector3(0, 0.22, 0.36) * s, 0.025 * s, limb)
	_cone(tail, Vector3(0, 0.22, 0.36) * s, Vector3(0, 0.3, 0.42) * s, 0.025 * s, spike)
	rig.idle.append([tail, "rotation", Vector3.ZERO, Vector3(0.1, 0.4, 0), 1.6, 0.5])
	rig.stride = 4.0


# --- small helpers ----------------------------------------------------------------------

static func _hinge(parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	return n


static func _part(parent: Node3D, mesh: Mesh, at: Vector3, m: Material, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	mi.rotation = rot
	mi.scale = scl
	mi.visibility_range_end = SEE_DIST
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if m is StandardMaterial3D and (m as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


## A rod from a to b (a leg bone, a feeler, a prong).
static func _bone(parent: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> MeshInstance3D:
	return _rod(parent, a, b, r, r, m)


## A cone from a (wide end) to b (the point): horns, claws, spikes.
static func _cone(parent: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> MeshInstance3D:
	return _rod(parent, a, b, r, r * 0.08, m)


static func _rod(parent: Node3D, a: Vector3, b: Vector3, r_a: float, r_b: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var key := "rod|%.3f" % (r_b / r_a)
	if not _meshes.has(key):
		var cm := CylinderMesh.new()
		cm.bottom_radius = 1.0
		cm.top_radius = r_b / r_a
		cm.height = 1.0
		cm.radial_segments = 8
		cm.rings = 1
		_meshes[key] = cm
	mi.mesh = _meshes[key]
	mi.material_override = m
	var d := b - a
	var l := maxf(d.length(), 0.001)
	mi.transform = Transform3D(_along(d / l) * Basis.from_scale(Vector3(r_a, l, r_a)), (a + b) * 0.5)
	mi.visibility_range_end = SEE_DIST
	parent.add_child(mi)
	return mi


## A rotation whose Y axis points along dir.
static func _along(dir: Vector3) -> Basis:
	var x := dir.cross(Vector3.FORWARD)
	if x.length() < 0.01:
		x = dir.cross(Vector3.RIGHT)
	x = x.normalized()
	return Basis(x, dir, x.cross(dir))


## A rotation whose Z axis points along dir (to lay a flat spot on a curved surface).
static func _facing(dir: Vector3) -> Basis:
	var x := Vector3.UP.cross(dir)
	if x.length() < 0.01:
		x = Vector3.RIGHT
	x = x.normalized()
	return Basis(x, dir.cross(x), dir)


static func _glass(c: Color) -> StandardMaterial3D:
	var key := "glass|" + c.to_html()
	if not _meshes.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.1
		m.metallic_specular = 0.9
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = 0.3
		_meshes[key] = m
	return _meshes[key]


# Unit-sized meshes, shared by every creature and scaled per part.
static func _sphere() -> Mesh:
	if not _meshes.has("sphere"):
		var m := SphereMesh.new()
		m.radius = 0.5
		m.height = 1.0
		m.radial_segments = 14
		m.rings = 8
		_meshes.sphere = m
	return _meshes.sphere


static func _dome() -> Mesh:
	if not _meshes.has("dome"):
		var m := SphereMesh.new()
		m.radius = 1.0
		m.height = 1.0
		m.is_hemisphere = true
		m.radial_segments = 14
		m.rings = 5
		_meshes.dome = m
	return _meshes.dome


static func _box(size := Vector3.ONE) -> Mesh:
	var key := "box|%s" % size
	if not _meshes.has(key):
		var m := BoxMesh.new()
		m.size = size
		_meshes[key] = m
	return _meshes[key]


static func _prism() -> Mesh:
	if not _meshes.has("prism"):
		var m := PrismMesh.new()
		m.size = Vector3.ONE
		_meshes.prism = m
	return _meshes.prism


static func _cyl(top: float, bottom: float) -> Mesh:
	var key := "cyl|%.3f|%.3f" % [top, bottom]
	if not _meshes.has(key):
		var m := CylinderMesh.new()
		m.top_radius = top
		m.bottom_radius = bottom
		m.height = 1.0
		m.radial_segments = 14
		m.rings = 1
		_meshes[key] = m
	return _meshes[key]


static func _torus() -> Mesh:
	if not _meshes.has("torus"):
		var m := TorusMesh.new()
		m.inner_radius = 0.3
		m.outer_radius = 0.5
		m.rings = 12
		m.ring_segments = 6
		_meshes.torus = m
	return _meshes.torus


static func clear() -> void:
	_meshes.clear()
