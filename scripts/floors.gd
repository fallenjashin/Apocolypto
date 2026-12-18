class_name Floors
extends RefCounted
## The expedition floors: what's down the elevator. Each floor is DATA (which specimens
## live there, how big it is) plus a maze grown from a seed. Every peer builds the same
## geometry from the same seed, so nothing about the maze is sent over the network.
## Only one floor exists at a time, far below the roof, and it has nothing to do with
## what the building looks like from the outside.

const EXP_Y := -100.0          # surface of the floor slab
const CELL := 6.0              # one maze cell is 6 x 6 m
const WALL_H := 3.4
const WALL_T := 0.4
const SLAB := 0.5
## The elevator on every floor: the cab sits west of the maze, door on its east side.
const CAB_FRONT := Vector3(0.0, EXP_Y, 3.0)
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

## "mix" is the share of each species. Deeper floors are bigger and glimmer-heavy.
## Floors 10 to 8 are the design you asked for; 7 and 6 are my extrapolation. Tune freely.
const LIST := [
	{"number": 10, "site": 0, "cells": Vector2i(7, 7), "count": 14, "mix": {"skitter": 0.75, "brute": 0.20, "glimmer": 0.05}},
	{"number": 9, "site": 0, "cells": Vector2i(8, 8), "count": 14, "mix": {"skitter": 0.30, "brute": 0.50, "glimmer": 0.20}},
	{"number": 8, "site": 0, "cells": Vector2i(9, 9), "count": 14, "mix": {"skitter": 0.30, "brute": 0.30, "glimmer": 0.40}},
	{"number": 7, "site": 0, "cells": Vector2i(10, 10), "count": 14, "mix": {"skitter": 0.20, "brute": 0.30, "glimmer": 0.50}},
	{"number": 6, "site": 0, "cells": Vector2i(11, 11), "count": 14, "mix": {"skitter": 0.10, "brute": 0.30, "glimmer": 0.60}},
	# The zipline destinations (see Level.SITES): bigger mazes, more specimens, more Glimmers.
	{"number": 5, "site": 1, "cells": Vector2i(9, 9), "count": 16, "mix": {"skitter": 0.20, "brute": 0.40, "glimmer": 0.40}},
	{"number": 4, "site": 1, "cells": Vector2i(10, 10), "count": 17, "mix": {"skitter": 0.10, "brute": 0.40, "glimmer": 0.50}},
	{"number": 3, "site": 1, "cells": Vector2i(11, 11), "count": 18, "mix": {"skitter": 0.05, "brute": 0.35, "glimmer": 0.60}},
	{"number": 3, "site": 2, "cells": Vector2i(11, 11), "count": 18, "mix": {"skitter": 0.10, "brute": 0.30, "glimmer": 0.60}},
	{"number": 2, "site": 2, "cells": Vector2i(12, 12), "count": 20, "mix": {"skitter": 0.05, "brute": 0.30, "glimmer": 0.65}},
	{"number": 1, "site": 2, "cells": Vector2i(13, 13), "count": 22, "mix": {"skitter": 0.00, "brute": 0.30, "glimmer": 0.70}},
	{"number": 3, "site": 3, "cells": Vector2i(13, 13), "count": 22, "mix": {"skitter": 0.00, "brute": 0.35, "glimmer": 0.65}},
	{"number": 2, "site": 3, "cells": Vector2i(14, 14), "count": 24, "mix": {"skitter": 0.00, "brute": 0.30, "glimmer": 0.70}},
	{"number": 1, "site": 3, "cells": Vector2i(15, 15), "count": 26, "mix": {"skitter": 0.00, "brute": 0.25, "glimmer": 0.75}},
]
const SPECIES_ORDER := ["skitter", "brute", "glimmer"]
const ROOF := -1        # stair_target: the stairs lead up to the roof
const NO_FLOOR := -2    # stair_target: there is nothing that way


## Indices into LIST of the floors that belong to a site (0 = our building).
static func site_floors(site: int) -> Array[int]:
	var out: Array[int] = []
	for f in LIST.size():
		if int(LIST[f].site) == site:
			out.append(f)
	return out


## How deep a floor is within its own site: 0 for the first one.
static func local_index(f: int) -> int:
	if f < 0 or f >= LIST.size():
		return maxi(f, 0)
	return site_floors(int(LIST[f].site)).find(f)


## Where the stairs from floor `f` lead: one floor deeper (dir = 1) or up (dir = -1) in the same
## building. Up from the top floor is the roof (ROOF); down from the bottom floor is NO_FLOOR.
static func stair_target(f: int, dir: int) -> int:
	var list := site_floors(site_of(f))
	var j := list.find(f) + dir
	if j < 0:
		return ROOF
	if j >= list.size():
		return NO_FLOOR
	return list[j]


static func site_of(f: int) -> int:
	if f < 0 or f >= LIST.size():
		return 0
	return int(LIST[f].site)


## How many of each species a floor holds. The shares rarely divide evenly, so the
## leftover specimens go to the largest remainders and the total is always exact.
static func counts(f: int) -> Dictionary:
	var d: Dictionary = LIST[f]
	var out := {}
	var rest: Array = []
	var assigned := 0
	for sp in SPECIES_ORDER:
		var exact: float = float(d.mix.get(sp, 0.0)) * int(d.count)
		var whole := int(floor(exact))
		out[sp] = whole
		assigned += whole
		rest.append([exact - whole, sp])
	rest.sort_custom(func(a, b): return a[0] > b[0])
	for i in int(d.count) - assigned:
		out[rest[i][1]] += 1
	return out


## Sparkers on top of the floor's mix: none on the first floor of the office tower, one on most
## floors, two on the lower floors of the mall and the amusement park. They live by the breaker box.
static func sparkers(f: int) -> int:
	if f <= 0:
		return 0
	return 2 if site_of(f) >= 2 and local_index(f) >= 1 else 1


## Bloaters on top of the floor's mix: none on the first floor, one in the office tower, two elsewhere.
static func bloaters(f: int) -> int:
	if f <= 0:
		return 0
	return 1 if site_of(f) == 0 else 2


## Copycats on top of the floor's mix: none on the first two floors, one most places, two on the
## lower floors of the amusement park. They sit in the middle of rooms, where no real crate would be.
static func copycats(f: int) -> int:
	if f <= 1:
		return 0
	return 2 if site_of(f) == 3 and local_index(f) >= 1 else 1


## Burrowers on top of the floor's mix: they live in the bottom two floors of each building
## (the basements), and the amusement park's deepest floor has two.
static func burrowers(f: int) -> int:
	if f <= 0:
		return 0
	var depth := site_floors(site_of(f)).size() - 1 - local_index(f)
	if depth == 0:
		return 2 if site_of(f) == 3 else 1
	return 1 if depth == 1 and local_index(f) >= 1 else 0


## Average payout of one specimen on this floor, in dollars.
static func average_value(f: int) -> float:
	var total := 0.0
	for sp in LIST[f].mix:
		total += float(LIST[f].mix[sp]) * float(Specimen.SPECIES[sp].value)
	return total


static func mix_text(f: int) -> String:
	var parts: Array[String] = []
	for sp in SPECIES_ORDER:
		var share: float = LIST[f].mix.get(sp, 0.0)
		if share > 0.0:
			parts.append("%d%% %s" % [roundi(share * 100.0), sp])
	return " / ".join(parts)


# --- Floor plan ----------------------------------------------------------------
# A plan is {"w", "h", "e", "s", ...}. e[y*w+x] = 1 when (x,y) is open to its east neighbour,
# s[y*w+x] = 1 when it is open to its south neighbour. FloorPlan adds rooms, hallways and doorways.

static func generate(seed_v: int, w: int, h: int, site := 0, deepest := false) -> Dictionary:
	return FloorPlan.generate(seed_v, w, h, site, deepest)


## The plan for floor `f` (its site's rooms; the deepest floor of a site gets the basement rooms).
static func plan_for(f: int, seed_v: int) -> Dictionary:
	var d: Dictionary = LIST[f]
	var deepest := local_index(f) == site_floors(int(d.site)).size() - 1
	return generate(seed_v, d.cells.x, d.cells.y, int(d.site), deepest)


## `through_doors`: ignore closed room doors (a hunter plans to smash through them).
static func open_between(m: Dictionary, a: Vector2i, d: Vector2i, through_doors := false) -> bool:
	var w: int = m.w
	var h: int = m.h
	var n := a + d
	if n.x < 0 or n.x >= w or n.y < 0 or n.y >= h:
		return false
	var open: bool
	if d.x == 1:
		open = m.e[a.y * w + a.x] == 1
	elif d.x == -1:
		open = m.e[n.y * w + n.x] == 1
	elif d.y == 1:
		open = m.s[a.y * w + a.x] == 1
	else:
		open = m.s[n.y * w + n.x] == 1
	if open and not through_doors and m.has("shut") and not (m.shut as Dictionary).is_empty():
		open = not m.shut.has(edge_id(m, a, d))
	return open


## One number per cell edge, the same from either side: closed doors are kept by it in m.shut.
static func edge_id(m: Dictionary, a: Vector2i, d: Vector2i) -> int:
	var w: int = m.w
	if d.x == 1:
		return (a.y * w + a.x) * 2
	if d.x == -1:
		return (a.y * w + a.x - 1) * 2
	if d.y == 1:
		return (a.y * w + a.x) * 2 + 1
	return ((a.y - 1) * w + a.x) * 2 + 1


static func cell_center(c: Vector2i, y := EXP_Y) -> Vector3:
	return Vector3((c.x + 0.5) * CELL, y, (c.y + 0.5) * CELL)


static func cell_of(m: Dictionary, pos: Vector3) -> Vector2i:
	if m.has("logic"):
		return FloorPlan.logical_cell(m, pos)
	return Vector2i(clampi(int(floor(pos.x / CELL)), 0, int(m.w) - 1), clampi(int(floor(pos.z / CELL)), 0, int(m.h) - 1))


## Shortest route between two cells (breadth-first search; the grid is tiny).
static func path(m: Dictionary, a: Vector2i, b: Vector2i, through_doors := false) -> Array[Vector2i]:
	var w: int = m.w
	var prev := {}
	prev[a] = a
	var queue: Array[Vector2i] = [a]
	var head := 0
	while head < queue.size() and not prev.has(b):
		var c: Vector2i = queue[head]
		head += 1
		for d in DIRS:
			if open_between(m, c, d, through_doors) and not prev.has(c + d):
				prev[c + d] = c
				queue.append(c + d)
	var out: Array[Vector2i] = []
	if not prev.has(b):
		return out
	var cur := b
	while cur != a:
		out.push_front(cur)
		cur = prev[cur]
	out.push_front(a)
	return out


## The next point to head for when walking from `from` to `to` through the maze.
static func next_step(m: Dictionary, from: Vector3, to: Vector3, through_doors := false) -> Vector3:
	var route := path(m, cell_of(m, from), cell_of(m, to), through_doors)
	if route.size() <= 1:
		return to
	return cell_center(route[1], from.y)


## How many cells can be reached from the elevator. Equals w*h for a good maze.
static func reachable_cells(m: Dictionary) -> int:
	var seen := {Vector2i(0, 0): true}
	var queue: Array[Vector2i] = [Vector2i(0, 0)]
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for d in DIRS:
			if open_between(m, c, d) and not seen.has(c + d):
				seen[c + d] = true
				queue.append(c + d)
	return seen.size()


# --- Geometry ----------------------------------------------------------------

## How bright and what colour the ceiling lights are, for floor `f` at `progress` through
## the day. They dim and redden as midnight approaches.
static func light_energy(progress: float) -> float:
	return 2.6 * lerpf(1.0, 0.3, smoothstep(0.3, 1.0, progress))


static func light_color(f: int, progress: float) -> Color:
	var n := site_floors(site_of(f)).size()
	# Each building has its own light (cold hospital fluorescents, warm mall lights...), and it
	# turns redder on deeper floors.
	var base: Color = FloorPlan.SITE_ROOMS[clampi(site_of(f), 0, FloorPlan.SITE_ROOMS.size() - 1)].light
	var col := base.lerp(Color(1.0, 0.3, 0.25), 0.6 * float(local_index(f)) / float(maxi(1, n - 1)))
	return col.lerp(Color(0.9, 0.1, 0.1), 0.5 * smoothstep(0.5, 1.0, progress))


## "A1" is the cell by the elevator. Columns are letters, rows are numbers.
static func cell_name(c: Vector2i) -> String:
	return "%s%d" % [char(65 + c.x), c.y + 1]


## Builds an elevator cab. `front` is the middle of its door; the cab extends west from it.
## Returns the door node, the zone that counts as "inside", and where the panel is.
## `face` is the way the door looks: +1 east (the cab sits west of the door, as on the floors),
## -1 west (the cab sits east of the door, against the roof's east wall).
static func build_cab(root: Node3D, front: Vector3, color: Color, face := 1.0) -> Dictionary:
	var b := -face   # the cab body extends this way from the door
	var h := WALL_H - 0.6
	var cy := front.y + h / 2
	var steel_c := Color(0.82, 0.84, 0.86)
	var dark := Color(0.08, 0.08, 0.1)
	# P(u, y, z): a point u metres in from the door plane, y above the roof, z along the door.
	var P := func(u: float, y: float, z: float) -> Vector3:
		return Vector3(front.x + b * u, front.y + y, front.z + z)
	# --- The shell (solid): front wall either side of the door and above it, sides, back, ceiling.
	for sgn in [-1.0, 1.0]:
		Level.box(root, Vector3(front.x, cy, front.z + sgn * 2.1), Vector3(WALL_T, h, 1.8), color.darkened(0.15), true)
	Level.box(root, Vector3(front.x, front.y + 2.9, front.z), Vector3(WALL_T, h - 2.6, 2.4), color.darkened(0.15), true)
	for sgn in [-1.0, 1.0]:
		Level.box(root, P.call(2.0, h / 2, sgn * 2.1), Vector3(4.4, h, 0.2), color.darkened(0.1), true)
	Level.box(root, P.call(4.1, h / 2, 0.0), Vector3(0.2, h, 4.4), color.darkened(0.1), true)
	Level.box(root, P.call(2.0, h + 0.1, 0.0), Vector3(4.4, 0.2, 4.4), color.darkened(0.3), true)
	# --- Outside: a polished door frame, a sign over it, and the call buttons beside it.
	for sgn in [-1.0, 1.0]:
		Level.box(root, P.call(-0.13, 1.4, sgn * 1.27), Vector3(0.1, 2.8, 0.16), steel_c, false, Vector3.ZERO, 0.0, "steel")
	Level.box(root, P.call(-0.13, 2.78, 0.0), Vector3(0.1, 0.16, 2.7), steel_c, false, Vector3.ZERO, 0.0, "steel")
	Level.box(root, P.call(-0.14, 3.15, 0.0), Vector3(0.06, 0.34, 1.3), dark, false)
	Level.box(root, P.call(-0.18, 3.15, 0.0), Vector3(0.03, 0.08, 0.9), Color(1.0, 0.75, 0.3), false, Vector3.ZERO, 1.6)
	Level.box(root, P.call(-0.12, 1.15, 1.75), Vector3(0.05, 0.42, 0.2), steel_c, false, Vector3.ZERO, 0.0, "steel")
	for k in 2:
		Level.box(root, P.call(-0.17, 1.26 - 0.2 * k, 1.75), Vector3(0.03, 0.09, 0.09), Color(1.0, 0.75, 0.3), false, Vector3.ZERO, 1.6)
	# --- Inside: brushed steel panels, a mirror, handrails, a tiled floor, a ceiling light and the panel.
	for sgn in [-1.0, 1.0]:
		Level.box(root, P.call(2.15, 1.35, sgn * 1.97), Vector3(3.8, 2.6, 0.04), steel_c, false, Vector3.ZERO, 0.0, "steel")
	Level.box(root, P.call(4.0, 1.35, 0.0), Vector3(0.04, 2.6, 3.9), steel_c, false, Vector3.ZERO, 0.0, "steel")
	var mirror := Level.box(root, P.call(3.96, 1.75, -0.4), Vector3(0.02, 1.2, 2.2), Color(0.78, 0.88, 0.95), false)
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.8, 0.9, 0.97)
	mm.metallic = 1.0
	mm.roughness = 0.04
	(mirror.get_child(0) as MeshInstance3D).material_override = mm
	for sgn in [-1.0, 1.0]:
		Level.box(root, P.call(2.15, 0.95, sgn * 1.9), Vector3(3.4, 0.06, 0.06), steel_c, false, Vector3.ZERO, 0.0, "steel")
	Level.box(root, P.call(3.93, 0.95, 0.0), Vector3(0.06, 0.06, 3.6), steel_c, false, Vector3.ZERO, 0.0, "steel")
	Level.box(root, P.call(2.1, 0.02, 0.0), Vector3(3.9, 0.03, 3.9), Color(0.14, 0.14, 0.16), false, Vector3.ZERO, 0.0, "tile")
	Level.box(root, P.call(2.1, h - 0.02, 0.0), Vector3(2.2, 0.04, 2.2), Color(1.0, 0.96, 0.85), false, Vector3.ZERO, 1.6)
	# The button panel on the back wall, to the right of the mirror. `panel` is where the label hangs.
	var panel := Vector3(front.x + b * 3.9, front.y + 1.5, front.z)
	Level.box(root, panel, Vector3(0.07, 1.3, 0.5), steel_c.darkened(0.25), false, Vector3.ZERO, 0.0, "steel")
	Level.box(root, panel + Vector3(-b * 0.045, 0.52, 0), Vector3(0.03, 0.16, 0.36), Color(0.05, 0.02, 0.02), false)
	Level.box(root, panel + Vector3(-b * 0.06, 0.52, 0), Vector3(0.02, 0.1, 0.24), Color(1.0, 0.3, 0.15), false, Vector3.ZERO, 2.0)
	for r in 4:
		for c in 2:
			var lit := (r == 3 and c == 0)
			Level.box(root, panel + Vector3(-b * 0.05, 0.25 - 0.17 * r, -0.1 + 0.2 * c), Vector3(0.04, 0.09, 0.09),
				Color(0.4, 1.0, 0.55) if lit else Color(0.9, 0.9, 0.92), false, Vector3.ZERO, 1.8 if lit else 0.0)
	Level.label(root, "ELEVATOR\nE to use", panel + Vector3(-b * 0.6, 0.9, 0), 40, Color(0.6, 1, 0.7))
	var lamp := OmniLight3D.new()
	lamp.position = P.call(2.0, h - 0.3, 0.0)
	lamp.light_color = Color(1.0, 0.95, 0.8)
	lamp.light_energy = 1.0
	lamp.omni_range = 7
	root.add_child(lamp)
	# --- The door: two brushed steel panels with a seam down the middle. Solid while closed, gone while open.
	var door := StaticBody3D.new()
	door.name = "Door"
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.3, 2.6, 2.4)
	cs.shape = sh
	door.add_child(cs)
	for sgn in [-1.0, 1.0]:
		Level.box(door, Vector3(0, 0, sgn * 0.6), Vector3(0.14, 2.56, 1.17), steel_c, false, Vector3.ZERO, 0.0, "steel")
	Level.box(door, Vector3(-b * 0.0, 0, 0), Vector3(0.16, 2.56, 0.04), dark, false)
	door.position = Vector3(front.x, front.y + 1.3, front.z)
	root.add_child(door)
	set_door(door, false)
	return {"door": door, "zone_c": P.call(2.0, 1.0, 0.0),
		"zone_h": Vector3(2.0, 1.6, 2.0), "panel": panel}


static func set_door(door: Node3D, closed: bool) -> void:
	door.visible = closed
	for c in door.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", not closed)


static func in_zone(cab: Dictionary, pos: Vector3) -> bool:
	if cab.is_empty():
		return false
	var c: Vector3 = cab.zone_c
	var hz: Vector3 = cab.zone_h
	return absf(pos.x - c.x) <= hz.x and absf(pos.y - c.y) <= hz.y and absf(pos.z - c.z) <= hz.z


## Builds floor `f` from `seed_v`. Returns {root, maze, cab, lights, cells, floor, parts}.
## ("maze" is the floor plan; the old name is kept because the game code uses it.)
static func build(parent: Node3D, f: int, seed_v: int) -> Dictionary:
	var d: Dictionary = LIST[f]
	var w: int = d.cells.x
	var h: int = d.cells.y
	var plan := plan_for(f, seed_v)
	var root := Node3D.new()
	root.name = "ExpeditionFloor"
	parent.add_child(root)
	var sr: Dictionary = FloorPlan.SITE_ROOMS[clampi(int(d.site), 0, FloorPlan.SITE_ROOMS.size() - 1)]
	var wc: Color = (sr.wall as Color).darkened(0.05 * local_index(f))
	var fc := Color(0.27, 0.27, 0.3)
	var W := w * CELL
	var H := h * CELL
	# Floor slab (with room for the elevator cab to the west) and ceiling.
	Level.box(root, Vector3(W / 2 - 2.5, EXP_Y - SLAB / 2, H / 2), Vector3(W + 5.4, SLAB, H + 0.8), fc, true, Vector3.ZERO, 0.0, "tile")
	Level.box(root, Vector3(W / 2 - 2.5, EXP_Y + WALL_H + SLAB / 2, H / 2), Vector3(W + 5.4, SLAB, H + 0.8), Color(0.75, 0.75, 0.73), true, Vector3.ZERO, 0.0, "ceiling")
	var parts := FloorPlan.build(root, plan, EXP_Y, WALL_H, WALL_T, seed_v)
	var cab := build_cab(root, CAB_FRONT, wc)
	# The stairwell: standing anywhere in its cell counts as being on the stairs.
	var stairs := {}
	for r in plan.rooms:
		if r.kind == "stairwell":
			var sc := Vector2i(r.x, r.y)
			stairs = {"zone_c": cell_center(sc, EXP_Y + 1.0), "zone_h": Vector3(2.6, 1.6, 2.6), "cell": sc}
			Level.label(root, "STAIRS\nE: up / down", cell_center(sc, EXP_Y + 2.3), 40, Color(1.0, 0.85, 0.3))
			break
	# Ceiling lights get redder the deeper you go and flicker near midnight.
	var lights: Array[OmniLight3D] = []
	var col := light_color(f, 0.0)
	var cells: Array[Vector3] = []
	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			if c.distance_to(Vector2(0, 0)) >= 3.0:
				cells.append(cell_center(c, EXP_Y + 1.0))
			if x % 2 == 0 and y % 2 == 0:
				var o := OmniLight3D.new()
				o.position = cell_center(c, EXP_Y + WALL_H - 0.5)
				o.light_color = col
				o.light_energy = light_energy(0.0)
				o.omni_range = 13
				root.add_child(o)
				lights.append(o)
	Level.label(root, "%s - FLOOR %d" % [String(sr.name).to_upper(), int(d.number)], Vector3(CELL * 0.5, EXP_Y + 2.9, 1.8), 56, col)
	return {"root": root, "maze": plan, "cab": cab, "stairs": stairs, "lights": lights, "cells": cells, "floor": f, "parts": parts}
