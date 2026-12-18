class_name Attractions
extends RefCounted
## Free-standing things in the open public spaces of the mall and the park: the centre-court
## fountain, planters, benches, kiosks and directory signs along the mall concourse; the
## carousel, teacups, ticket booth, lamp posts and snack carts on the park midway.
##
## They only stand on interior cell corners where all four cells around are open hallway.
## Such a corner is 4.2 m from every cell centre (where specimens appear) and 3 m from the
## lines between cell centres (which specimens walk along), so anything up to MAX_R across
## never blocks a spawn or a route. Built from the shared plan, so every peer builds the same.

const MAX_R := 2.0
const CELL := 6.0
const KIOSKS := ["PRETZELS", "PHONE CASES", "SUNGLASSES", "CANDY", "PERFUME", "HATS"]
const STONE := Color(0.66, 0.63, 0.58)
const WATER := Color(0.3, 0.55, 0.7)
const GOLD := Color(0.85, 0.65, 0.25)
## How far each kind of decor reaches from its corner, in metres.
const RADIUS := {"fountain": 1.9, "planter": 0.8, "benches": 0.8, "kiosk": 1.15, "directory": 0.5,
	"carousel": 2.0, "teacups": 2.0, "tickets": 0.95, "lamp": 0.2, "popcorn": 0.6, "balloons": 0.5, "trash": 0.3}


## Corners where all four cells are hallway: Vector2i(x, y) means the point (x*6, y*6).
static func open_corners(plan: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var w: int = plan.w
	var h: int = plan.h
	for y in range(1, h):
		for x in range(1, w):
			var all := true
			for c in [Vector2i(x - 1, y - 1), Vector2i(x, y - 1), Vector2i(x - 1, y), Vector2i(x, y)]:
				if plan.room[c.y * w + c.x] != FloorPlan.HALL:
					all = false
			if all:
				out.append(Vector2i(x, y))
	return out


## What stands where: [[corner, kind], ...]. Mall and park only.
static func spots(plan: Dictionary) -> Array:
	var site := int(plan.site)
	if site != 2 and site != 3:
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = int(plan.w) * 977 + int(plan.h) * 131 + plan.rooms.size() * 17 + plan.doors.size()
	var corners := open_corners(plan)
	var out: Array = []
	if site == 2:
		var cm := FloorPlan.mall_concourse_row(int(plan.h))
		var court := Vector2i(int(plan.w) / 2, cm + 1)
		var cycle := ["directory", "benches", "kiosk", "planter"]
		for c in corners:
			var kind: String
			if c == court:
				kind = "fountain"
			elif c.x == court.x:
				kind = "planter"
			elif c.y == court.y:
				kind = cycle[absi(c.x - court.x) % cycle.size()]
				if c.x <= 1 or c.x >= int(plan.w) - 1:
					kind = "directory"   # where the service corridor meets the concourse
			else:
				kind = "benches"
			out.append([c, kind])
		return out
	# Park: the carousel in the middle of the open midway, the teacups beside it, then a mix.
	var pz := FloorPlan.park_plaza(int(plan.w), int(plan.h))
	var mid := Vector2((pz.position.x + pz.size.x / 2.0), (pz.position.y + 3 + pz.end.y) / 2.0)
	var best := -1
	for i in corners.size():
		if best < 0 or Vector2(corners[i]).distance_to(mid) < Vector2(corners[best]).distance_to(mid):
			best = i
	var cups := -1
	for i in corners.size():
		if i == best or absi(corners[i].y - corners[best].y) > 0:
			continue
		var dx := absi(corners[i].x - corners[best].x)
		if dx >= 2 and (cups < 0 or dx < absi(corners[cups].x - corners[best].x)):
			cups = i
	var cycle := ["lamp", "tickets", "lamp", "popcorn", "benches", "trash", "balloons", "lamp"]
	var n := 0
	for i in corners.size():
		var c: Vector2i = corners[i]
		if i == best:
			out.append([c, "carousel"])
		elif i == cups:
			out.append([c, "teacups"])
		else:
			# Keep big rides one corner apart from everything else so the walk round them stays wide.
			var crowded := best >= 0 and Vector2(c).distance_to(Vector2(corners[best])) < 1.5
			crowded = crowded or (cups >= 0 and Vector2(c).distance_to(Vector2(corners[cups])) < 1.5)
			var kind: String = cycle[n % cycle.size()]
			n += 1
			if crowded and RADIUS[kind] > 0.6:
				kind = "lamp"
			if rng.randf() < 0.2:
				continue   # leave some corners empty
			out.append([c, kind])
	return out


## Builds the decor for a floor. Returns how many pieces it built.
static func decorate(root: Node3D, plan: Dictionary, y0: float) -> int:
	var n := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(plan.w) * 31 + plan.doors.size() * 7 + int(plan.site)
	if int(plan.site) == 2:
		n += _skylights(root, plan, y0)
	for sp in spots(plan):
		var c: Vector2i = sp[0]
		var p := Vector3(c.x * CELL, y0, c.y * CELL)
		match String(sp[1]):
			"fountain": n += _fountain(root, p)
			"planter": n += _planter(root, p)
			"benches": n += _benches(root, p, rng)
			"kiosk": n += _kiosk(root, p, rng)
			"directory": n += _directory(root, p)
			"carousel": n += _carousel(root, p)
			"teacups": n += _teacups(root, p)
			"tickets": n += _tickets(root, p)
			"lamp": n += _lamp(root, p)
			"popcorn": n += _popcorn(root, p)
			"balloons": n += _balloons(root, p, rng)
			"trash": n += _trash(root, p)
	return n


# --- Pieces ---------------------------------------------------------------------

## Glowing skylight panels down the middle of the mall concourse and over the centre court.
static func _skylights(root: Node3D, plan: Dictionary, y0: float) -> int:
	var cm := FloorPlan.mall_concourse_row(int(plan.h))
	var cx := int(plan.w) / 2
	var y := y0 + Floors.WALL_H - 0.03
	var col := Color(0.82, 0.9, 1.0)
	var n := 0
	for x in range(1, int(plan.w)):
		Level.box(root, Vector3(x * CELL, y, (cm + 1) * CELL), Vector3(3.8, 0.04, 2.6), col, false, Vector3.ZERO, 0.9)
		n += 1
	for yy in [cm, cm + 2]:
		Level.box(root, Vector3(cx * CELL, y, yy * CELL), Vector3(5.0, 0.04, 3.6), col, false, Vector3.ZERO, 0.9)
		n += 1
	return n

static func _fountain(root: Node3D, p: Vector3) -> int:
	cyl(root, p + Vector3(0, 0.28, 0), 1.9, 1.9, 0.55, STONE, true, "rock")
	cyl(root, p + Vector3(0, 0.53, 0), 1.72, 1.72, 0.04, WATER, false, "glass", 0.15)
	cyl(root, p + Vector3(0, 0.9, 0), 0.25, 0.32, 1.3, STONE, true, "rock")
	cyl(root, p + Vector3(0, 1.6, 0), 0.75, 0.3, 0.25, STONE, false, "rock")
	cyl(root, p + Vector3(0, 1.72, 0), 0.62, 0.62, 0.03, WATER, false, "glass", 0.2)
	sphere(root, p + Vector3(0, 1.9, 0), 0.12, WATER, "glass", 0.4)
	Level.label(root, "CENTER COURT", p + Vector3(0, 2.6, 0), 34, Color(1.0, 0.95, 0.8))
	return 7


static func _planter(root: Node3D, p: Vector3) -> int:
	Level.box(root, p + Vector3(0, 0.3, 0), Vector3(1.5, 0.6, 1.5), STONE, true, Vector3.ZERO, 0.0, "rock")
	Level.box(root, p + Vector3(0, 0.62, 0), Vector3(1.36, 0.04, 1.36), Color(0.22, 0.16, 0.12), false, Vector3.ZERO, 0.0, "rock")
	cyl(root, p + Vector3(0, 1.4, 0), 0.07, 0.1, 1.6, Color(0.4, 0.28, 0.18), false, "wood")
	sphere(root, p + Vector3(0, 2.35, 0), 0.8, Color(0.25, 0.5, 0.25), "leaf")
	return 4


static func _benches(root: Node3D, p: Vector3, rng: RandomNumberGenerator) -> int:
	var n := Props.place(root, "bench", p + Vector3(0, 0, 0.05), Vector3.ZERO, Vector3(0, 0, 1), rng)
	n += Props.place(root, "bench", p - Vector3(0, 0, 0.05), Vector3.ZERO, Vector3(0, 0, -1), rng)
	return n


static func _kiosk(root: Node3D, p: Vector3, rng: RandomNumberGenerator) -> int:
	var col: Color = Props.BRIGHT[rng.randi_range(0, Props.BRIGHT.size() - 1)]
	Level.box(root, p + Vector3(0, 0.5, 0), Vector3(1.8, 1.0, 1.0), col, true, Vector3.ZERO, 0.0, "paint")
	Level.box(root, p + Vector3(0, 1.03, 0), Vector3(1.9, 0.05, 1.1), Color(0.3, 0.3, 0.32), false, Vector3.ZERO, 0.0, "rock")
	for sx in [-0.88, 0.88]:
		for sz in [-0.5, 0.5]:
			Level.box(root, p + Vector3(sx, 1.7, sz), Vector3(0.05, 1.3, 0.05), Props.STEEL, false, Vector3.ZERO, 0.0, "steel")
	Level.box(root, p + Vector3(0, 2.38, 0), Vector3(2.2, 0.1, 1.3), col.lightened(0.3), false, Vector3.ZERO, 0.0, "cloth")
	Level.label(root, KIOSKS[rng.randi_range(0, KIOSKS.size() - 1)], p + Vector3(0, 2.62, 0), 28, Color(1.0, 0.95, 0.85))
	return 8


static func _directory(root: Node3D, p: Vector3) -> int:
	Level.box(root, p + Vector3(0, 1.0, 0), Vector3(0.9, 2.0, 0.2), Props.DARK, true, Vector3.ZERO, 0.0, "metal")
	for sz in [-0.105, 0.105]:
		Level.box(root, p + Vector3(0, 1.15, sz), Vector3(0.78, 1.3, 0.01), Color(0.55, 0.75, 0.95), false, Vector3.ZERO, 0.5)
	Level.label(root, "DIRECTORY", p + Vector3(0, 2.2, 0), 26, Color(1.0, 0.95, 0.85))
	return 3


static func _carousel(root: Node3D, p: Vector3) -> int:
	# One solid drum stands for the whole ride, so nothing walks through the horses.
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 2.0
	shape.height = 3.1
	cs.shape = shape
	body.add_child(cs)
	body.position = p + Vector3(0, 1.55, 0)
	root.add_child(body)
	cyl(root, p + Vector3(0, 0.15, 0), 2.0, 2.0, 0.3, Color(0.55, 0.35, 0.2), false, "wood")
	cyl(root, p + Vector3(0, 1.5, 0), 0.35, 0.35, 2.4, GOLD, false, "paint")
	cyl(root, p + Vector3(0, 2.75, 0), 2.05, 2.05, 0.22, Color(0.95, 0.92, 0.85), false, "paint", 0.2)
	cyl(root, p + Vector3(0, 3.1, 0), 0.15, 2.1, 0.5, Color(0.85, 0.2, 0.25), false, "paint")
	var n := 4
	for k in 8:
		var a := TAU * k / 8.0
		var at := p + Vector3(cos(a), 0, sin(a)) * 1.45
		cyl(root, at + Vector3(0, 1.55, 0), 0.03, 0.03, 2.1, GOLD, false, "steel")
		var yaw := -a   # nose along the way round
		var lift := 1.0 + (0.18 if k % 2 == 0 else -0.05)
		var col: Color = Color(0.95, 0.93, 0.88) if k % 2 == 0 else Props.BRIGHT[k % Props.BRIGHT.size()]
		var tang := Vector3(-sin(a), 0, cos(a))
		Level.box(root, at + Vector3(0, lift, 0), Vector3(0.22, 0.32, 0.72), col, false, Vector3(0, yaw, 0), 0.0, "paint")
		Level.box(root, at + Vector3(0, lift + 0.28, 0) + tang * 0.32, Vector3(0.16, 0.34, 0.2), col, false, Vector3(0, yaw, 0), 0.0, "paint")
		n += 3
	return n + 1


static func _teacups(root: Node3D, p: Vector3) -> int:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 2.0
	shape.height = 1.2
	cs.shape = shape
	body.add_child(cs)
	body.position = p + Vector3(0, 0.6, 0)
	root.add_child(body)
	cyl(root, p + Vector3(0, 0.1, 0), 2.0, 2.0, 0.2, Color(0.5, 0.3, 0.6), false, "paint")
	cyl(root, p + Vector3(0, 0.5, 0), 0.35, 0.35, 0.8, GOLD, false, "paint")
	var n := 3
	for k in 3:
		var a := TAU * k / 3.0 + 0.4
		var at := p + Vector3(cos(a), 0, sin(a)) * 1.15
		var col: Color = Props.BRIGHT[(k * 2 + 1) % Props.BRIGHT.size()]
		cyl(root, at + Vector3(0, 0.55, 0), 0.62, 0.45, 0.6, col, false, "paint")
		cyl(root, at + Vector3(0, 0.82, 0), 0.55, 0.55, 0.04, Props.DARK, false)
		cyl(root, at + Vector3(0, 0.75, 0), 0.12, 0.12, 0.3, Props.STEEL, false, "steel")
		n += 3
	return n


static func _tickets(root: Node3D, p: Vector3) -> int:
	Level.box(root, p + Vector3(0, 1.1, 0), Vector3(1.4, 2.2, 1.4), Color(0.85, 0.25, 0.3), true, Vector3.ZERO, 0.0, "paint")
	Level.box(root, p + Vector3(0, 1.45, 0), Vector3(1.0, 0.6, 1.42), Color(0.75, 0.88, 0.95), false, Vector3.ZERO, 0.1, "glass")
	Level.box(root, p + Vector3(0, 1.45, 0), Vector3(1.42, 0.6, 1.0), Color(0.75, 0.88, 0.95), false, Vector3.ZERO, 0.1, "glass")
	Level.box(root, p + Vector3(0, 2.27, 0), Vector3(1.85, 0.12, 1.85), Color(0.95, 0.85, 0.3), false, Vector3.ZERO, 0.0, "paint")
	Level.label(root, "TICKETS", p + Vector3(0, 2.6, 0), 30, Color(1.0, 0.9, 0.4))
	return 5


static func _lamp(root: Node3D, p: Vector3) -> int:
	cyl(root, p + Vector3(0, 0.15, 0), 0.18, 0.2, 0.3, Props.DARK, false, "metal")
	cyl(root, p + Vector3(0, 1.5, 0), 0.06, 0.06, 2.8, Props.DARK, true, "metal")
	sphere(root, p + Vector3(0, 2.95, 0), 0.2, Color(1.0, 0.9, 0.7), "", 2.0)
	return 3


static func _popcorn(root: Node3D, p: Vector3) -> int:
	Level.box(root, p + Vector3(0, 0.45, 0), Vector3(1.1, 0.9, 0.6), Color(0.8, 0.15, 0.15), true, Vector3.ZERO, 0.0, "paint")
	Level.box(root, p + Vector3(0, 1.25, 0), Vector3(0.8, 0.7, 0.5), Color(1.0, 0.85, 0.4), false, Vector3.ZERO, 0.6, "glass")
	Level.box(root, p + Vector3(0, 1.66, 0), Vector3(1.2, 0.08, 0.7), Color(0.95, 0.95, 0.9), false, Vector3.ZERO, 0.0, "paint")
	for sx in [-0.4, 0.4]:
		cyl(root, p + Vector3(sx, 0.12, 0.32), 0.12, 0.12, 0.05, Props.DARK, false, "", 0.0, Vector3(PI / 2, 0, 0))
	Level.label(root, "POPCORN", p + Vector3(0, 1.95, 0), 26, Color(1.0, 0.9, 0.5))
	return 5


static func _balloons(root: Node3D, p: Vector3, rng: RandomNumberGenerator) -> int:
	Level.box(root, p + Vector3(0, 0.45, 0), Vector3(0.8, 0.9, 0.6), Color(0.3, 0.55, 0.85), true, Vector3.ZERO, 0.0, "paint")
	var n := 1
	for k in 6:
		var off := Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(2.1, 2.8), rng.randf_range(-0.3, 0.3))
		Level.box(root, p + Vector3(off.x * 0.5, (0.9 + off.y) / 2, off.z * 0.5), Vector3(0.01, off.y - 0.9, 0.01), Props.WHITE, false)
		sphere(root, p + off, 0.2, Props.BRIGHT[rng.randi_range(0, Props.BRIGHT.size() - 1)], "paint", 0.15)
		n += 2
	return n


static func _trash(root: Node3D, p: Vector3) -> int:
	cyl(root, p + Vector3(0, 0.45, 0), 0.3, 0.27, 0.9, Color(0.2, 0.32, 0.25), true, "metal")
	return 1


# --- Shapes ---------------------------------------------------------------------

static func cyl(root: Node3D, pos: Vector3, r_top: float, r_bot: float, height: float, color: Color, collide: bool,
		kind := "", emit := 0.0, rot := Vector3.ZERO) -> Node3D:
	var n: Node3D
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = maxf(r_top, r_bot)
		sh.height = height
		cs.shape = sh
		sb.add_child(cs)
		n = sb
	else:
		n = Node3D.new()
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = height
	cm.radial_segments = 20 if maxf(r_top, r_bot) > 0.5 else 10
	cm.rings = 1
	cm.material = Textures.surface(kind, color, emit)
	mi.mesh = cm
	if not collide:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	n.position = pos
	n.rotation = rot
	root.add_child(n)
	return n


static func sphere(root: Node3D, pos: Vector3, r: float, color: Color, kind := "", emit := 0.0) -> Node3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2
	sm.radial_segments = 14
	sm.rings = 7
	sm.material = Textures.surface(kind, color, emit)
	mi.mesh = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	root.add_child(mi)
	return mi
