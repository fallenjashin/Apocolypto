class_name Level
extends RefCounted
## Builds the roof (the camp), the building's outer shell and the city, in code so
## every peer gets identical geometry without syncing anything. The expedition
## floors you reach by elevator are built by Floors.

const HALF := 15.0          # building is 30 x 30 m
const ROOF_HALF := 18.0     # the roof deck overhangs the walls: 36 x 36 m of camp
const FLOOR_H := 6.0        # floor-to-floor height
## The buildings you can reach (ours and the zipline landmarks) are this many stories taller
## than the original 18.6 m: the street sits lower, and the city skyline keeps its height.
const STORIES_ADDED := 5
const EXTRA_H := STORIES_ADDED * FLOOR_H
const GROUND_Y := -18.6 - EXTRA_H     # street level
const SLAB := 0.5
const DEEPEST := 3
const PEN_MIN := Vector3(6.0, -0.5, 6.0)
const PEN_MAX := Vector3(13.0, 5.0, 13.0)
const CRATER_POS := Vector3(95, GROUND_Y + 4.6, -70)
## The elevator on the roof: door middle (the cab extends west from here).
const ROOF_CAB_FRONT := Vector3(12.0, 0.0, -4.0)

## Where the ziplines go. Site 0 is our building; the others are landmarks across the city
## with a roof at the same height as ours. Harder sites pay more per specimen and have more
## Stalkers. Every site has its own elevator, pen and floors (see Floors.LIST).
const SITES := [
	{"name": "Home", "roof": "ROOF (camp)", "pos": Vector2(0, 0), "level": 0, "pay": 1.0, "danger": 1.0, "color": Color(0.45, 0.45, 0.5)},
	{"name": "Mercy Hospital", "roof": "MERCY HOSPITAL roof", "pos": Vector2(-130, 70), "level": 2, "pay": 1.5, "danger": 1.3, "color": Color(0.85, 0.87, 0.9)},
	{"name": "Grand Mall", "roof": "GRAND MALL roof", "pos": Vector2(-45, 150), "level": 3, "pay": 2.0, "danger": 1.7, "color": Color(0.75, 0.45, 0.6)},
	{"name": "Skyline Amusement Park", "roof": "SKYLINE PARK roof", "pos": Vector2(135, 125), "level": 4, "pay": 3.0, "danger": 2.2, "color": Color(0.5, 0.35, 0.65)},
]
const ZIP_SPEED := 24.0
const ZIP_POLE_H := 6.0
const ZIP_SAG := 4.0
const ZIP_USE_RADIUS := 3.0
const SITE_CLEAR := 46.0   # no random city buildings this close to a landmark

static var _mats := {}
static var roof_cabs: Array = []   # one elevator per site roof, same order as SITES
static var roof_cab := {}   # the roof elevator: {door, zone_c, zone_h, panel}
static var _env: Environment
static var _sun: DirectionalLight3D
static var _sky: ProceduralSkyMaterial
static var _last_time := -1.0
## Every building in the city (not ours): {pos, size}. The intro swarm picks from these.
static var buildings: Array = []


static func level_y(l: int) -> float:
	return -FLOOR_H * l


## 0 on the roof (camp), 1 anywhere else (down on an expedition floor).
static func floor_of(y: float) -> int:
	return 0 if y > -3.0 else 1


## Height of the walkable surface under something at height y.
static func ground_y(y: float) -> float:
	return 0.0 if y > -3.0 else Floors.EXP_Y


## True when something has fallen out of the world (off the roof, or through a floor).
static func fell_out(y: float) -> bool:
	return (y < -28.0 and y > -90.0) or y < Floors.EXP_Y - 12.0


static func site_origin(s: int) -> Vector3:
	return Vector3(SITES[s].pos.x, 0.0, SITES[s].pos.y)


## Which site's pen (if any) a point is inside.
static func pen_site(p: Vector3) -> int:
	for s in SITES.size():
		var l := p - site_origin(s)
		if l.x > PEN_MIN.x and l.x < PEN_MAX.x and l.z > PEN_MIN.z and l.z < PEN_MAX.z \
				and l.y > PEN_MIN.y and l.y < PEN_MAX.y:
			return s
	return -1


static func in_pen(p: Vector3) -> bool:
	return pen_site(p) >= 0


## Which site's roof a point is standing on (-1 if none, e.g. down on an expedition floor).
static func site_of(p: Vector3) -> int:
	if p.y < -3.0:
		return -1
	for s in SITES.size():
		var l := p - site_origin(s)
		if absf(l.x) <= ROOF_HALF + 1.5 and absf(l.z) <= ROOF_HALF + 1.5:
			return s
	return -1


## The elevator doors live in one array. Slot 0 is our roof, slot 1 the floor's elevator,
## and the other sites follow.
static func door_slot(site: int) -> int:
	return 0 if site == 0 else site + 1


static func site_of_slot(slot: int) -> int:
	return 0 if slot == 0 else slot - 1


# --- Ziplines ----------------------------------------------------------------

static func _edge_point(dir: Vector2) -> Vector2:
	var d := dir.normalized()
	return d / maxf(absf(d.x), absf(d.y)) * (ROOF_HALF - 2.0)


## Where the post that rides from `from_site` to `to_site` stands. Our roof has one post
## for each destination, on the edge nearest it. Every other roof has one that goes home.
static func zip_post(from_site: int, to_site: int) -> Vector3:
	if from_site == 0:
		var e := _edge_point(SITES[to_site].pos)
		return Vector3(e.x, 0.0, e.y)
	var o: Vector2 = SITES[from_site].pos
	var e2 := _edge_point(-o)
	return Vector3(o.x + e2.x, 0.0, o.y + e2.y)


## Which site a player standing here could zipline to (-1 = not at a post).
static func zip_dest(p: Vector3) -> int:
	if p.y < -3.0:
		return -1
	for s in range(1, SITES.size()):
		if Vector2(p.x, p.z).distance_to(Vector2(zip_post(0, s).x, zip_post(0, s).z)) < ZIP_USE_RADIUS:
			return s
		if Vector2(p.x, p.z).distance_to(Vector2(zip_post(s, 0).x, zip_post(s, 0).z)) < ZIP_USE_RADIUS:
			return 0
	return -1


## Where a rider lands: just in front of the post at the other end.
static func zip_landing(from_site: int, to_site: int) -> Vector3:
	var post := zip_post(to_site, from_site)
	var inward := (site_origin(to_site) - post)
	inward.y = 0.0
	var spot := post + inward.normalized() * 2.5
	spot.y = 0.05
	return spot


static func zip_time(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) / ZIP_SPEED


## The path of a rider: up to the cable, along its sag, down to the landing.
static func zip_pos(a: Vector3, b: Vector3, k: float) -> Vector3:
	var p := a.lerp(b, k)
	var on_cable := smoothstep(0.0, 0.1, k) * (1.0 - smoothstep(0.9, 1.0, k))
	var hang := ZIP_POLE_H - 1.6 - ZIP_SAG * sin(k * PI)
	p.y = lerpf(lerpf(a.y, b.y, k), hang, on_cable)
	return p


static func mat(c: Color, emit := 0.0) -> StandardMaterial3D:
	var key := "%s|%s" % [c.to_html(), emit]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	_mats[key] = m
	return m


## `kind` picks the surface (see Textures.surface): "" is plain concrete grain.
static func box(root: Node, center: Vector3, size: Vector3, color: Color, collide := true,
		rot := Vector3.ZERO, emit := 0.0, kind := "") -> Node3D:
	var n: Node3D
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		n = sb
	else:
		n = Node3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = Textures.surface(kind, color, emit)
	mi.mesh = bm
	if not collide:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	n.position = center
	n.rotation = rot
	root.add_child(n)
	return n


static func label(root: Node, text: String, pos: Vector3, size := 64, color := Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.font_size = size
	l.pixel_size = 0.006
	l.outline_size = 10
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(l)
	return l


static func build(root: Node3D) -> void:
	var world := Node3D.new()
	world.name = "World"
	root.add_child(world)
	_environment(world)
	var floor_c := Color(0.32, 0.32, 0.34)
	var wall_c := Color(0.5, 0.48, 0.45)
	# The roof deck: the building's top plus an overhang.
	box(world, Vector3(0, -SLAB / 2, 0), Vector3(HALF * 2, SLAB, HALF * 2), floor_c, true, Vector3.ZERO, 0.0, "roof")
	var extra := ROOF_HALF - HALF
	for sz in [-1.0, 1.0]:
		box(world, Vector3(0, -SLAB / 2, sz * (HALF + extra / 2)), Vector3(ROOF_HALF * 2, SLAB, extra), floor_c)
		box(world, Vector3(sz * (HALF + extra / 2), -SLAB / 2, 0), Vector3(extra, SLAB, HALF * 2), floor_c)
	roof_cabs.clear()
	_roof(world)
	_shell(world, wall_c)
	_city(world)
	for site in range(1, SITES.size()):
		_site_roof(world, site)
	for site in range(1, SITES.size()):
		_zip_line(world, site)


## The building seen from outside: just walls. What's inside the elevator is its own
## world (see Floors) and doesn't have to match.
static func _shell(world: Node3D, wc: Color) -> void:
	var h := -GROUND_Y - SLAB + 0.1
	var cy := -SLAB - h / 2
	box(world, Vector3(0, cy, -HALF - 0.25), Vector3(31, h, 0.5), wc, true, Vector3.ZERO, 0.0, "facade:1")
	box(world, Vector3(0, cy, HALF + 0.25), Vector3(31, h, 0.5), wc, true, Vector3.ZERO, 0.0, "facade:2")
	box(world, Vector3(-HALF - 0.25, cy, 0), Vector3(0.5, h, 31), wc, true, Vector3.ZERO, 0.0, "facade:3")
	box(world, Vector3(HALF + 0.25, cy, 0), Vector3(0.5, h, 31), wc, true, Vector3.ZERO, 0.0, "facade:4")
	box(world, Vector3(0, cy, 0), Vector3(HALF * 2, h, HALF * 2), wc.darkened(0.3))


static func _railing(world: Node3D, o: Vector3) -> void:
	var par := Color(0.55, 0.52, 0.5)
	# A see-through railing instead of a solid wall, so you can watch the street from the roof.
	# Note: small specimens can slip under it. Don't drop your catch off the roof!
	var span := ROOF_HALF * 2 + 0.5
	for sgn in [-1.0, 1.0]:
		var e: float = sgn * (ROOF_HALF + 0.1)
		box(world, o + Vector3(0, 1.05, e), Vector3(span, 0.12, 0.12), par, true, Vector3.ZERO, 0.0, "metal")      # top rail
		box(world, o + Vector3(e, 1.05, 0), Vector3(0.12, 0.12, span), par, true, Vector3.ZERO, 0.0, "metal")
		box(world, o + Vector3(0, 0.08, e), Vector3(span, 0.16, 0.3), par, true, Vector3.ZERO, 0.0, "metal")       # curb
		box(world, o + Vector3(e, 0.08, 0), Vector3(0.3, 0.16, span), par, true, Vector3.ZERO, 0.0, "metal")
		var post := -ROOF_HALF
		while post <= ROOF_HALF + 0.01:
			box(world, o + Vector3(post, 0.55, e), Vector3(0.1, 1.0, 0.1), par, true, Vector3.ZERO, 0.0, "metal")
			box(world, o + Vector3(e, 0.55, post), Vector3(0.1, 1.0, 0.1), par, true, Vector3.ZERO, 0.0, "metal")
			post += 3.0


## The specimen pen (military pickup).
static func _pen(world: Node3D, o: Vector3) -> void:
	var pen_c := Color(0.95, 0.75, 0.2)
	box(world, o + Vector3(9.5, 0.03, 9.5), Vector3(7, 0.06, 7), pen_c, false, Vector3.ZERO, 0.5)
	for cx in [PEN_MIN.x, PEN_MAX.x]:
		for cz in [PEN_MIN.z, PEN_MAX.z]:
			box(world, o + Vector3(cx, 0.6, cz), Vector3(0.2, 1.2, 0.2), pen_c, true, Vector3.ZERO, 1.5)
	label(world, "SPECIMEN PEN\nmilitary pickup", o + Vector3(9.5, 2.6, 9.5), 64, pen_c)


static func _roof(world: Node3D) -> void:
	_railing(world, Vector3.ZERO)
	_pen(world, Vector3.ZERO)
	# The interrupted dinner
	box(world, Vector3(-5, 0.4, 7), Vector3(2.4, 0.8, 1.2), Color(0.45, 0.3, 0.2))
	for cx in [-5.6, -4.4]:
		box(world, Vector3(cx, 0.88, 7), Vector3(0.08, 0.16, 0.08), Color(1, 0.6, 0.2), false, Vector3.ZERO, 4.0)
	label(world, "dinner (interrupted)", Vector3(-5, 1.6, 7), 40)
	box(world, Vector3(4, 0.4, -8), Vector3(1.2, 0.8, 0.8), Color(0.25, 0.35, 0.2))
	label(world, "MILITARY RADIO", Vector3(4, 1.4, -8), 40, Color(0.6, 1, 0.6))
	roof_cab = Floors.build_cab(world, ROOF_CAB_FRONT, Color(0.45, 0.45, 0.5))
	roof_cabs.append(roof_cab)
	label(world, "ELEVATOR DOWN", ROOF_CAB_FRONT + Vector3(-2.0, 3.9, 0), 56, Color(1, 0.85, 0.4))
	for site in range(1, SITES.size()):   # a zipline post for each destination
		_zip_post(world, zip_post(0, site), site, 0)
	var string_light := OmniLight3D.new()
	string_light.position = Vector3(-6, 3.5, 5)
	string_light.light_color = Color(1, 0.8, 0.55)
	string_light.light_energy = 1.2
	string_light.omni_range = 20
	world.add_child(string_light)


static func _sky_ball(world: Node3D, radius: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 24
	sm.rings = 12
	sm.material = m
	mi.mesh = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	return mi


static func _environment(world: Node3D) -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.07, 0.05, 0.12)
	psm.sky_horizon_color = Color(0.75, 0.35, 0.18)
	psm.ground_horizon_color = Color(0.4, 0.18, 0.1)
	psm.ground_bottom_color = Color(0.05, 0.03, 0.03)
	psm.sun_angle_max = 25.0
	psm.sun_curve = 0.12
	sky.sky_material = psm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.18
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.45, 0.25, 0.18)
	env.fog_density = 0.0025
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1, 0.6, 0.4)
	sun.light_energy = 0.7
	sun.light_angular_distance = 2.5   # a visible disc in the sky
	sun.rotation_degrees = Vector3(-25, 140, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	_disc_mat = StandardMaterial3D.new()
	_disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_disc_mat.disable_fog = true
	_disc_mat.emission_enabled = true
	_disc_mat.emission_energy_multiplier = 2.0
	_halo_mat = StandardMaterial3D.new()
	_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_mat.disable_fog = true
	_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_disc = _sky_ball(world, 36.0, _disc_mat)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	_halo_mat.albedo_texture = gt
	_halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_halo = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(360.0, 360.0)
	qm.material = _halo_mat
	_halo.mesh = qm
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(_halo)
	_env = env
	_sun = sun
	_sky = psm
	_last_time = -1.0


## Where in the day the sun sets (as a share of dawn-to-midnight): about 7 PM.
const SUNSET := 0.72

## 1 = the bright, cheerful world from before the asteroid hits; 0 = the real, ominous one.
static var _calm := 0.0
static var _disc: MeshInstance3D    # the sun (or, after dark, the moon) you can see in the sky
static var _disc_mat: StandardMaterial3D
static var _halo: MeshInstance3D
static var _halo_mat: StandardMaterial3D
const SKY_DIST := 900.0


## Blends the whole sky between the cheerful pre-impact look (1) and the apocalypse (0).
static func set_calm(c: float) -> void:
	c = clampf(c, 0.0, 1.0)
	if is_equal_approx(c, _calm):
		return
	_calm = c
	_last_time = -1.0   # force the next apply_time to repaint


## How high the sun is (degrees above the horizon, negative = below) for a point in the day.
## It climbs from the east at dawn, peaks around 12:30 PM and sets in the west at about 7 PM.
static func sun_elevation(progress: float) -> float:
	var phase := clampf(progress, 0.0, 1.0) / SUNSET
	if phase <= 1.0:
		return 6.0 + 66.0 * sin(phase * PI)
	return 6.0 - (progress - SUNSET) / (1.0 - SUNSET) * 46.0


## Sets the sky, sun and fog for how far through the day it is (0 = dawn, 1 = midnight).
## Dawn is a fiery orange, midday is paler, and the evening sinks into dark.
## Before the asteroid (see set_calm) it's a bright blue-sky morning instead.
static func apply_time(progress: float) -> void:
	if _env == null or absf(progress - _last_time) < 0.002:
		return
	_last_time = progress
	var t := clampf(progress, 0.0, 1.0)
	var sp := t   # the sun is where the clock says, calm or not, so it never jumps at the impact
	var elev := sun_elevation(sp)
	var day := 1.0 - smoothstep(0.45, 0.95, t)   # 1 until the afternoon, 0 at midnight
	var noon := sin(clampf(t / SUNSET, 0.0, 1.0) * PI)
	var warm := Color(0.75, 0.35, 0.18)
	var top := Color(0.07, 0.05, 0.12).lerp(Color(0.2, 0.28, 0.5), noon).lerp(Color(0.005, 0.005, 0.02), 1.0 - day)
	var horizon := warm.lerp(Color(0.8, 0.6, 0.45), noon).lerp(Color(0.12, 0.04, 0.05), 1.0 - day)
	var ground_h := Color(0.4, 0.18, 0.1).lerp(Color(0.03, 0.01, 0.01), 1.0 - day)
	var energy := lerpf(0.04, 0.7 + 0.35 * noon, day)
	var sun_col := Color(1, 0.6, 0.4).lerp(Color(1, 0.9, 0.8), noon).lerp(Color(0.5, 0.55, 1.0), 1.0 - day)
	var ambient := lerpf(0.04, 0.18 + 0.12 * noon, day)
	var fog_col := Color(0.45, 0.25, 0.18).lerp(Color(0.03, 0.02, 0.04), 1.0 - day)
	var fog_d := lerpf(0.006, 0.0025, day)
	# the cheerful version
	top = top.lerp(Color(0.12, 0.4, 0.95), _calm)
	horizon = horizon.lerp(Color(0.55, 0.78, 1.0), _calm)
	ground_h = ground_h.lerp(Color(0.66, 0.74, 0.78), _calm)
	energy = lerpf(energy, 1.15, _calm)
	sun_col = sun_col.lerp(Color(1.0, 0.92, 0.76), _calm)
	ambient = lerpf(ambient, 0.42, _calm)
	fog_col = fog_col.lerp(Color(0.72, 0.85, 1.0), _calm)
	fog_d = lerpf(fog_d, 0.0004, _calm)
	# a golden tint while the sun is low (the calm morning is already high enough to skip it)
	sun_col = sun_col.lerp(Color(1.0, 0.7, 0.45), (1.0 - smoothstep(4.0, 30.0, elev)) * 0.5 * (1.0 - _calm))
	_sky.sky_top_color = top
	_sky.sky_horizon_color = horizon
	_sky.ground_horizon_color = ground_h
	_sky.ground_bottom_color = Color(0.05, 0.03, 0.03).lerp(Color(0.3, 0.32, 0.3), _calm)
	# Once the sun is down the light turns into a dim blue moon on the other side of the sky.
	var below := 1.0 - smoothstep(-6.0, 2.0, elev)
	_sun.light_energy = energy * smoothstep(-3.0, 6.0, elev) + 0.04 * below
	_sun.light_color = sun_col.lerp(Color(0.5, 0.55, 1.0), below)
	var yaw := lerpf(90.0 + 180.0 * clampf(sp / SUNSET, 0.0, 1.3), 300.0, below)
	_sun.rotation_degrees = Vector3(-lerpf(elev, 38.0, below), yaw, 0)
	if _disc:
		var dir := Basis.from_euler(_sun.rotation).z   # the way the light comes from
		_disc.position = dir * SKY_DIST
		_halo.position = _disc.position
		var disc_col := sun_col.lerp(Color(1.0, 0.97, 0.8), 0.6).lerp(Color(0.75, 0.8, 1.0), below)
		_disc_mat.albedo_color = disc_col
		_disc_mat.emission = disc_col
		_halo_mat.albedo_color = Color(disc_col.r, disc_col.g, disc_col.b, lerpf(0.55, 0.2, below))
		_disc.scale = Vector3.ONE * lerpf(1.0, 0.55, below)
		_halo.scale = Vector3.ONE * lerpf(1.0, 0.6, below)
	_env.ambient_light_energy = ambient
	_env.fog_light_color = fog_col
	_env.fog_density = fog_d


## The burning city and the asteroid crater, visible from the roof.
## Keep a clear sightline from the roof to the crater so you can watch the impact
## and always see the alien glow from camp.
static func _blocks_crater_view(pos: Vector3, w: float) -> bool:
	var to := Vector2(CRATER_POS.x, CRATER_POS.z)
	var p := Vector2(pos.x, pos.z)
	var along := p.dot(to.normalized())
	if along < 0.0 or along > to.length() + 20.0:
		return false
	var closest := to.normalized() * along
	return p.distance_to(closest) < 18.0 + w * 0.5


static func _wheel(root: Node3D, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.38
	cm.bottom_radius = 0.38
	cm.height = 0.3
	cm.radial_segments = 14
	cm.material = Textures.surface("tire", Color.WHITE)
	mi.mesh = cm
	mi.rotation = Vector3(0, 0, PI / 2)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


static func _near_site(p: Vector3, r: float) -> bool:
	var q := Vector2(p.x, p.z)
	for s in range(1, SITES.size()):
		if q.distance_to(SITES[s].pos) < r:
			return true
		# keep the sky above each zipline clear of buildings
		var seg: Vector2 = SITES[s].pos
		var t := clampf(q.dot(seg) / seg.length_squared(), 0.0, 1.0)
		if q.distance_to(seg * t) < 14.0:
			return true
	return false


static func _city(world: Node3D) -> void:
	buildings.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var ground := GROUND_Y
	const CELL := 48.0    # one city block plus its road
	const BLOCK := 36.0   # the sidewalk square inside it; roads are 12 m wide
	box(world, Vector3(0, ground - 0.1, 0), Vector3(700, 0.2, 700), Color(1, 1, 1), false, Vector3.ZERO, 0.0, "asphalt")
	var line_c := Color(0.7, 0.6, 0.25)
	for k in range(-5, 5):
		var r := CELL * k + CELL / 2
		box(world, Vector3(r, ground + 0.02, 0), Vector3(0.3, 0.04, 470), line_c, false)
		box(world, Vector3(0, ground + 0.02, r), Vector3(470, 0.04, 0.3), line_c, false)
	var walk := Color(0.4, 0.39, 0.38)
	var crater2 := Vector2(CRATER_POS.x, CRATER_POS.z)
	for i in range(-4, 5):
		for j in range(-4, 5):
			var c := Vector3(i * CELL, 0, j * CELL)
			if Vector2(c.x, c.z).distance_to(crater2) < 40.0:
				continue  # the asteroid flattened this block
			box(world, Vector3(c.x, ground + 0.15, c.z), Vector3(BLOCK, 0.3, BLOCK), Color(1, 1, 1), false, Vector3.ZERO, 0.0, "sidewalk")
			if i == 0 and j == 0:
				continue  # our building's block
			var dist := Vector2(c.x, c.z).length()
			for lot in 4:
				if rng.randf() < 0.25:
					continue
				var lc := c + Vector3((lot % 2 - 0.5) * BLOCK / 2, 0, (lot / 2 - 0.5) * BLOCK / 2)
				var w := rng.randf_range(10, 16)
				var d := rng.randf_range(10, 16)
				var h := rng.randf_range(12, 30) + rng.randf() * minf(dist, 200.0) * 0.3 + EXTRA_H   # the skyline keeps its height
				var pos := lc + Vector3(0, ground + 0.3 + h / 2, 0)
				if _blocks_crater_view(pos, maxf(w, d)) or _near_site(pos, SITE_CLEAR):
					continue
				box(world, pos, Vector3(w, h, d), Color(0.16, 0.15, 0.16).lightened(rng.randf() * 0.15), false, Vector3.ZERO, 0.0, "facade:%d" % (buildings.size() + 10))
				buildings.append({"pos": pos, "size": Vector3(w, h, d)})
				if rng.randf() < 0.2:
					box(world, pos + Vector3(0, h / 2 + 0.8, 0), Vector3(w * 0.6, 1.6, d * 0.6),
						Color(1.0, 0.45, 0.1), false, Vector3.ZERO, 3.0).add_to_group("fires")
	# Abandoned and burning cars on the roads
	var lights := 0
	for n in 45:
		var road := CELL * rng.randi_range(-4, 3) + CELL / 2 + rng.randf_range(-3.0, 3.0)
		var along := rng.randf_range(-190, 190)
		var on_x := rng.randf() < 0.5
		var pos := Vector3(road, ground + 0.65, along) if on_x else Vector3(along, ground + 0.65, road)
		if Vector2(pos.x, pos.z).distance_to(crater2) < 45.0 or _near_site(pos, SITE_CLEAR):
			continue
		var yaw := (0.0 if on_x else PI / 2) + rng.randf_range(-0.5, 0.5)
		var roll := PI / 2 if rng.randf() < 0.15 else 0.0
		var car_c := Color.from_hsv(rng.randf(), 0.35, rng.randf_range(0.25, 0.5))
		var car := Node3D.new()
		car.position = pos
		car.rotation = Vector3(0, yaw, roll)
		world.add_child(car)
		box(car, Vector3(0, -0.15, 0), Vector3(2.0, 0.8, 4.4), car_c, false, Vector3.ZERO, 0.0, "paint")
		box(car, Vector3(0, 0.55, -0.2), Vector3(1.7, 0.6, 2.3), car_c, false, Vector3.ZERO, 0.0, "paint")
		box(car, Vector3(0, 0.55, -0.2), Vector3(1.78, 0.38, 2.05), Color.WHITE, false, Vector3.ZERO, 0.0, "glass")
		for wx in [-1.0, 1.0]:
			for wz in [-1.4, 1.4]:
				_wheel(car, Vector3(wx * 0.95, -0.27, wz))
		if rng.randf() < 0.25:
			box(car, Vector3(0, 1.1, 0), Vector3(1.4, 0.9, 2.5), Color(1.0, 0.45, 0.1), false, Vector3.ZERO, 3.5).add_to_group("fires")
			if lights < 5 and pos.length() < 120.0:
				lights += 1
				var o := OmniLight3D.new()
				o.position = pos + Vector3(0, 3, 0)
				o.light_color = Color(1.0, 0.5, 0.2)
				o.light_energy = 2.0
				o.omni_range = 18
				world.add_child(o)
				o.add_to_group("fires")
	# Scorched ground and rubble around the impact; revealed when the asteroid hits
	var scorch := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 44
	cm.bottom_radius = 44
	cm.height = 0.3
	cm.material = mat(Color(0.05, 0.04, 0.04))
	scorch.mesh = cm
	scorch.position = Vector3(CRATER_POS.x, ground + 0.1, CRATER_POS.z)
	world.add_child(scorch)
	scorch.add_to_group("crater")
	for n in 26:
		var a := rng.randf() * TAU
		var r := rng.randf_range(18, 40)
		var sz := Vector3(rng.randf_range(2, 6), rng.randf_range(1, 4), rng.randf_range(2, 6))
		box(world, Vector3(CRATER_POS.x + cos(a) * r, ground + sz.y / 2, CRATER_POS.z + sin(a) * r), sz,
			Color(1, 1, 1), false, Vector3(rng.randf(), rng.randf() * TAU, rng.randf()), 0.0, "rock").add_to_group("crater")
	var crater_pos := CRATER_POS
	var rock := MeshInstance3D.new()
	var sm := Textures.rock_mesh(14.0, 5, 0.3)
	sm.surface_set_material(0, Textures.rock_material(Color(0.3, 1.0, 0.45), 3.0))
	rock.mesh = sm
	rock.position = crater_pos
	world.add_child(rock)
	rock.add_to_group("crater")
	var glow := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 24
	gm.height = 6
	gm.material = mat(Color(0.3, 1.0, 0.45), 2.5)
	glow.mesh = gm
	glow.position = crater_pos + Vector3(0, -3, 0)
	world.add_child(glow)
	glow.add_to_group("crater")
	# A column of alien light rising out of the crater: the landmark you see from the roof.
	box(world, crater_pos + Vector3(0, 100, 0), Vector3(3, 280, 3), Color(0.35, 1.0, 0.5), false, Vector3.ZERO, 4.0).add_to_group("crater")
	var gl := OmniLight3D.new()
	gl.position = crater_pos + Vector3(0, 12, 0)
	gl.light_color = Color(0.4, 1.0, 0.5)
	gl.light_energy = 4.0
	gl.omni_range = 90
	world.add_child(gl)
	gl.add_to_group("crater")


# --- The other roofs ----------------------------------------------------------

## A landmark across the city: a tall building whose roof is level with ours, with its own
## railing, elevator, pen and a zipline post home.
static func _site_roof(world: Node3D, site: int) -> void:
	var d: Dictionary = SITES[site]
	var o := site_origin(site)
	var tint: Color = d.color
	var floor_c := Color(0.32, 0.32, 0.34)
	var pillar_h := -GROUND_Y - SLAB
	box(world, o + Vector3(0, -SLAB / 2, 0), Vector3(ROOF_HALF * 2, SLAB, ROOF_HALF * 2), floor_c, true, Vector3.ZERO, 0.0, "roof")
	box(world, o + Vector3(0, -SLAB - pillar_h / 2, 0), Vector3(32, pillar_h, 32), tint.darkened(0.25), true, Vector3.ZERO, 0.0, "facade:%d" % (50 + site))
	buildings.append({"pos": Vector3(o.x, GROUND_Y + (pillar_h + SLAB) / 2, o.z), "size": Vector3(32, pillar_h + SLAB, 32)})
	_railing(world, o)
	_pen(world, o)
	var cab := Floors.build_cab(world, o + ROOF_CAB_FRONT, tint.darkened(0.3))
	roof_cabs.append(cab)
	label(world, "ELEVATOR DOWN", o + ROOF_CAB_FRONT + Vector3(-2.0, 3.9, 0), 56, Color(1, 0.85, 0.4))
	_zip_post(world, zip_post(site, 0), 0, site)
	var stars := "*".repeat(int(d.level) - 1)
	match site:
		1:   # hospital: a big red cross and a helipad
			box(world, o + Vector3(-7, 0.03, 4), Vector3(9, 0.06, 2.4), Color(0.9, 0.1, 0.12), false, Vector3.ZERO, 0.6)
			box(world, o + Vector3(-7, 0.03, 4), Vector3(2.4, 0.06, 9), Color(0.9, 0.1, 0.12), false, Vector3.ZERO, 0.6)
			box(world, o + Vector3(-7, 0.02, -8), Vector3(9, 0.05, 9), Color(0.25, 0.27, 0.3), false)
			box(world, o + Vector3(-9, 0.04, -8), Vector3(0.8, 0.05, 6), Color(1, 0.9, 0.3), false, Vector3.ZERO, 0.8)
			box(world, o + Vector3(-5, 0.04, -8), Vector3(0.8, 0.05, 6), Color(1, 0.9, 0.3), false, Vector3.ZERO, 0.8)
			box(world, o + Vector3(-7, 0.04, -8), Vector3(4, 0.05, 0.8), Color(1, 0.9, 0.3), false, Vector3.ZERO, 0.8)
			box(world, o + Vector3(0, 9, -ROOF_HALF - 0.5), Vector3(14, 6, 0.6), Color(0.95, 0.95, 0.97), false)
			box(world, o + Vector3(0, 9, -ROOF_HALF - 0.1), Vector3(10, 1.6, 0.2), Color(0.9, 0.1, 0.12), false, Vector3.ZERO, 1.5)
			box(world, o + Vector3(0, 9, -ROOF_HALF - 0.1), Vector3(1.6, 5, 0.2), Color(0.9, 0.1, 0.12), false, Vector3.ZERO, 1.5)
			label(world, "MERCY HOSPITAL", o + Vector3(0, 13.5, -ROOF_HALF + 0.3), 96, Color(1, 0.4, 0.4))
		2:   # mall: a neon sign and a striped awning
			box(world, o + Vector3(0, 8.5, -ROOF_HALF - 0.5), Vector3(22, 6, 0.6), Color(0.15, 0.1, 0.2), false)
			box(world, o + Vector3(0, 8.5, -ROOF_HALF - 0.1), Vector3(20, 4.4, 0.2), Color(1.0, 0.25, 0.65), false, Vector3.ZERO, 2.2)
			for i in 8:
				box(world, o + Vector3(-ROOF_HALF + 2.5 + i * 4.7, 0.9, ROOF_HALF - 0.4), Vector3(2.4, 0.5, 0.8),
					Color(0.2, 0.9, 0.9) if i % 2 == 0 else Color(1.0, 0.85, 0.2), false, Vector3.ZERO, 1.0)
			label(world, "GRAND MALL", o + Vector3(0, 13.0, -ROOF_HALF + 0.3), 110, Color(1, 0.6, 0.85))
		3:   # amusement park: a ferris wheel beside the roof and string lights
			var c := o + Vector3(0, 12.0, ROOF_HALF + 8.0)
			var r := 11.0
			for i in 24:
				var a := TAU * i / 24.0
				var q := c + Vector3(cos(a) * r, sin(a) * r, 0)
				box(world, q, Vector3(0.5, 0.5, 0.5), Color(0.9, 0.9, 1.0), false, Vector3.ZERO, 1.2)
				if i % 3 == 0:
					box(world, q + Vector3(0, -1.0, 0), Vector3(1.4, 1.4, 1.4), Color.from_hsv(float(i) / 24.0, 0.8, 1.0), false, Vector3.ZERO, 1.8)
			for i in 6:
				box(world, c, Vector3(r * 2.0, 0.25, 0.25), Color(0.8, 0.8, 0.9), false, Vector3(0, 0, PI * i / 6.0))
			box(world, c + Vector3(-4.0, -6.0, 0), Vector3(0.6, 13.0, 0.6), Color(0.8, 0.8, 0.9), false, Vector3(0, 0, -0.35))
			box(world, c + Vector3(4.0, -6.0, 0), Vector3(0.6, 13.0, 0.6), Color(0.8, 0.8, 0.9), false, Vector3(0, 0, 0.35))
			for i in 10:
				box(world, o + Vector3(-ROOF_HALF + 2.0 + i * 3.8, 3.4 + sin(i * 1.7) * 0.4, -3.0), Vector3(0.35, 0.35, 0.35),
					Color.from_hsv(float(i) / 10.0, 0.7, 1.0), false, Vector3.ZERO, 3.0)
			label(world, "SKYLINE PARK", o + Vector3(0, 7.5, -3.0), 110, Color(1, 0.85, 0.3))
	label(world, "%s\ndifficulty %d/4  ·  pay x%s" % [d.name, int(d.level), str(d.pay)], o + Vector3(-9.5, 3.2, 12.0), 56, Color(1, 0.9, 0.5))


## A zipline post. `to_site` is where it goes.
static func _zip_post(world: Node3D, base: Vector3, to_site: int, at_site: int) -> void:
	var d: Dictionary = SITES[to_site]
	box(world, base + Vector3(0, ZIP_POLE_H / 2, 0), Vector3(0.4, ZIP_POLE_H, 0.4), Color(0.25, 0.25, 0.3))
	box(world, base + Vector3(0, ZIP_POLE_H, 0), Vector3(1.8, 0.25, 0.25), Color(0.25, 0.25, 0.3))
	box(world, base + Vector3(0, 0.03, 0), Vector3(ZIP_USE_RADIUS * 1.6, 0.06, ZIP_USE_RADIUS * 1.6), Color(0.3, 0.8, 1.0), false, Vector3.ZERO, 0.6)
	var text := "ZIPLINE\n%s" % d.name
	if to_site != 0:
		text += "\ndifficulty %d/4  ·  pay x%s" % [int(d.level), str(d.pay)]
	label(world, text, base + Vector3(0, ZIP_POLE_H + 1.8, 0), 56, Color(0.5, 0.9, 1.0))


## The cable between our post for `site` and its post back. Drawn as short boxes along a sag.
static func _zip_line(world: Node3D, site: int) -> void:
	var a := zip_post(0, site) + Vector3(0, ZIP_POLE_H, 0)
	var b := zip_post(site, 0) + Vector3(0, ZIP_POLE_H, 0)
	var steps := 24
	var prev := a
	for i in range(1, steps + 1):
		var k := float(i) / steps
		var p := a.lerp(b, k)
		p.y -= ZIP_SAG * sin(k * PI)
		var mid := (prev + p) / 2.0
		var dir := (p - prev)
		var basis := Basis.looking_at(dir.normalized(), Vector3.UP)
		box(world, mid, Vector3(0.06, 0.06, dir.length() + 0.05), Color(0.1, 0.1, 0.12), false, basis.get_euler())
		prev = p
