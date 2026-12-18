class_name Specimen
extends RigidBody3D
## An alien specimen. The server owns its physics and AI; clients just follow
## the synced position. Holding works like a spring from each holder's hands.
## One holder's spring is weaker than an awake specimen's struggle, two are stronger:
## that is the whole co-op rule, and it comes out of the physics, not a script check.

## Tune these freely. struggle vs HOLD_FORCE decides how many people it takes.
const SPECIES := {
	"skitter": {"label": "Skitter", "color": Color(0.55, 0.9, 0.3), "size": 0.6, "mass": 15.0,
		"speed": 5.0, "stun": 6.0, "struggle": 1300.0, "value": 40, "temper": "skittish"},
	"brute": {"label": "Brute", "color": Color(0.85, 0.35, 0.25), "size": 1.3, "mass": 70.0,
		"speed": 2.5, "stun": 9.0, "struggle": 1700.0, "value": 150, "temper": "territorial"},
	"glimmer": {"label": "Glimmer", "color": Color(0.5, 0.6, 1.0), "size": 0.5, "mass": 10.0,
		"speed": 10.0, "stun": 3.5, "struggle": 1500.0, "value": 350, "temper": "shy", "volatile": true, "blinker": true},
	# Lives on the building's power: while the floor has power it shocks anyone close and the prod
	# does nothing. Cut the breaker first.
	"sparker": {"label": "Sparker", "color": Color(1.0, 0.85, 0.2), "size": 0.7, "mass": 25.0,
		"speed": 3.0, "stun": 6.0, "struggle": 1200.0, "value": 220, "temper": "charged"},
	# Harmless and slow, and one person can carry it even awake. Let go of it while it's awake
	# and it pops into a cloud of gas (which also knocks out Stalkers).
	"bloater": {"label": "Bloater", "color": Color(0.9, 0.55, 0.75), "size": 1.0, "mass": 30.0,
		"speed": 2.0, "stun": 3.0, "struggle": 500.0, "value": 180, "temper": "fragile"},
	# Sits still disguised as a crate. Walk past with your back to it and it bites, then runs
	# and hides again. A flashlight shows its eyes; a prod on the right crate catches it.
	"copycat": {"label": "Copycat", "color": Color(0.35, 0.75, 0.7), "size": 0.8, "mass": 20.0,
		"speed": 6.0, "stun": 5.0, "struggle": 1400.0, "value": 260, "temper": "mimic"},
	# Travels under the floor toward the sound of running feet and bursts up under a runner.
	# Make noise, then go quiet: it surfaces where it last heard you, and that's the moment to prod it.
	"burrower": {"label": "Burrower", "color": Color(0.6, 0.45, 0.3), "size": 0.9, "mass": 35.0,
		"speed": 2.5, "stun": 5.0, "struggle": 1600.0, "value": 300, "temper": "burrow"},
	# Not loot: a hunter that stalks the crew. It can be stunned but never captured or sold.
	"stalker": {"label": "Stalker", "color": Color(0.16, 0.1, 0.2), "size": 1.1, "mass": 60.0,
		"speed": 5.4, "stun": 4.0, "struggle": 0.0, "value": 0, "temper": "hunter", "hostile": true},
	# Not alive: a wheeled cart the crew pushes. Stunned specimens left beside it get strapped on.
	"cart": {"label": "Cart", "color": Color(0.6, 0.62, 0.66), "size": 0.8, "mass": 20.0,
		"speed": 0.0, "stun": 0.0, "struggle": 0.0, "value": 0, "temper": "cart", "cart": true},
}
## The cart each site leaves near its elevator: what it's called and its colour.
const CARTS := [
	{"label": "Mail cart", "color": Color(0.35, 0.45, 0.7)},
	{"label": "Gurney", "color": Color(0.85, 0.9, 0.92)},
	{"label": "Shopping cart", "color": Color(0.8, 0.2, 0.2)},
	{"label": "Supply cart", "color": Color(0.95, 0.75, 0.2)},
]
const CART_SIZE := Vector3(0.8, 0.7, 0.8)   # its collision box (the frame drawn on it is a little longer)
const CART_MAX := 2            # specimens strapped on at once
const CART_LOAD_DIST := 1.3    # a stunned, unheld specimen this close (side to side) gets strapped on
const CART_STUN_RATE := 0.5    # strapped down, a stun wears off at half speed
const CART_EMPTY_KG := 6.0     # how heavy an empty cart feels to push (see Game.carry_speed_factor)
const CART_LOAD_SHARE := 0.35  # ...and how much of its load's weight you feel
## One line for the broadcast and the TV. The details on the TV are built from SPECIES and TEMPERS.
const INFO := {
	"skitter": {"blurb": "small, fast and jumpy"},
	"brute": {"blurb": "huge, slow and territorial"},
	"glimmer": {"blurb": "rare, blinks away, unstable"},
	"sparker": {"blurb": "lives on the building's power"},
	"bloater": {"blurb": "slow and gentle, pops if you drop it"},
	"copycat": {"blurb": "hides as a crate, bites from behind"},
	"burrower": {"blurb": "under the floor, hunts running feet"},
	"stalker": {"blurb": "a hunter. Can't be captured"},
	"cart": {"blurb": "push it; it carries two stunned specimens"},
}
## Each species has a temper: a rule that changes what the crew has to do.
## "hint" is shown on the crosshair readout so players can learn it.
const TEMPERS := {
	"skittish": {"name": "SKITTISH", "hint": "Lets one person walk up. Bolts from a group."},
	"territorial": {"name": "TERRITORIAL", "hint": "Ignores you until stunned, then hunts whoever stunned it."},
	"hunter": {"name": "HUNTER", "hint": "Hunts the crew and hits hard. A prod stuns it for 4 s. It can't be captured."},
	"shy": {"name": "SHY", "hint": "Blinks away when you close in. Hold a flashlight beam (F) on it to freeze it. Blows up if it wakes un-stunned."},
	"charged": {"name": "CHARGED", "hint": "While the floor has power it shocks anyone close and shrugs off the prod. Cut the breaker (E) first."},
	"fragile": {"name": "FRAGILE", "hint": "One person can carry it. Let go while it's awake and it pops into gas, unless you set it beside a cart. The gas knocks out Stalkers."},
	"burrow": {"name": "BURROW", "hint": "Hunts running feet from under the floor. Stop running and it comes up where it last heard you. Prod it before it digs back down."},
	"mimic": {"name": "MIMIC", "hint": "Hides as a crate and bites anyone who turns their back on it. Real furniture stands against walls. A flashlight shows its eyes."},
	"cart": {"name": "CART", "hint": "Hold right click to push. Drop a stunned specimen beside it to strap it on (two at most)."},
}
const STALK_DAMAGE := 25.0    # four hits kill
const STALK_REACH := 1.8
const STALK_COOLDOWN := 1.2
const HUNT_RANGE := 45.0
const BRUTE_DAMAGE := 20.0
const BOOM_DAMAGE := 35.0     # at point-blank range; falls off with distance
const SKITTISH_ALONE := 4.5   # flee radius when only one player is near
const SKITTISH_GROUP := 8.0   # flee radius (and speed-up) when two or more are near
const SKITTISH_GROUP_SPEED := 1.4
const CHARGE_SPEED := 1.8     # a provoked Brute's speed multiplier (it is slower than a sprint)
const CHARGE_TIME := 10.0     # how long it hunts before calming down
const SLAM_DIST := 1.6
const SLAM_PUSH := 9.0
const ZAP_RADIUS := 2.2       # a live Sparker shocks everyone this close...
const ZAP_DAMAGE := 12.0      # ...for this much...
const ZAP_EVERY := 1.0        # ...this often, and makes holders let go
const ZAP_PUSH := 6.0
const BITE_DIST := 2.0        # a hidden Copycat bites someone this close with their back to it...
const BITE_DAMAGE := 15.0
const BITE_PUSH := 7.0
const BITE_BACK := 0.3        # ..."back to it" means their view is this far from facing it (dot product)
const HIDE_AFTER := 6.0       # it runs this long after biting or waking, then hides again once nobody is near
const HIDE_CLEAR := 8.0
const BASE_GLOW := 0.15        # how much a calm specimen glows in the dark (enough to spot, not a toy)
## Each species' skin: [Textures.PHOTO kind, copies across a body part, roughness].
const SKINS := {"skitter": ["hide", 2.0, 0.45], "brute": ["hide", 2.5, 0.85], "sparker": ["metal", 1.5, 0.4],
	"bloater": ["hide", 1.5, 0.6], "copycat": ["wood", 1.5, 0.7], "burrower": ["hide", 2.5, 0.9],
	"stalker": ["hide", 3.0, 0.65]}
const DIG_SPEED := 5.0         # how fast a Burrower moves under the floor (a sprint outruns it)
const HEAR_RANGE := 16.0      # it hears a running player this far away...
const LOUD_SPEED := 6.0       # ...when they move faster than this (sprinting; walking or carrying is quiet)
const ERUPT_DIST := 1.2       # it bursts up under a runner this close
const ERUPT_DAMAGE := 20.0
const ERUPT_PUSH := 6.0
const BAIT_EAT_TIME := 10.0   # seconds a Burrower stays up eating Food Bait
const SURFACE_TIME := 4.0     # seconds it stays up, awake, before digging back down
const SHY_LIGHTS := 1         # how many flashlight beams freeze a Shy specimen (see Player.TORCH_*)
const FUSE_TIME := 3.0        # volatile specimens: seconds from waking up to exploding
const BOOM_RADIUS := 7.0
const BOOM_PUSH := 14.0
const HOME_RADIUS := 6.0      # how far from its spawn spot a specimen drifts before heading home
const BLINK_TRIGGER := 9.0    # a blinker teleports when a player gets this close...
const BLINK_TELL := 0.25      # ...after this warning flicker (a stun in time cancels it)
const BLINK_COOLDOWN := 5.0
const BLINK_MIN_DIST := 10.0  # it lands at least this far from every player
const FLEE_LOOK := 5.0        # how far ahead a fleeing specimen checks for walls
const FLEE_ANGLES := [0.0, 35.0, -35.0, 70.0, -70.0, 105.0, -105.0, 140.0, -140.0]
const NO_PLAN := Vector3(INF, 0, 0)   # "no special plan, wander instead"
const HOLD_FORCE := 1000.0   # max pull per holder (newtons)
const SPRING_K := 600.0
const BREAK_DIST := 3.0      # holder lets go if the specimen gets this far from their hands
const FLEE_RADIUS := 7.0

# Synced from the server
var net_pos := Vector3.ZERO
var net_yaw := 0.0
var stun_left := 0.0
var held_by := PackedInt32Array()
var mood := 0               # synced tell: 0 calm, 1 enraged and hunting, 2 frozen by watchers
var provoked_by := 0        # server only: who a Territorial specimen is hunting (0 = nobody)
var charge_t := 0.0
var attack_cd := 0.0        # server: a hunter's time until its next hit
var blink_t := 0.0           # server: >0 while the warning flicker plays
var blink_cd := 0.0
var fuse_t := 0.0           # synced: >0 means about to explode (volatile species only)
var home := Vector3.ZERO
var zap_cd := 0.0           # server: a live Sparker's time until its next shock
var glow: OmniLight3D       # Sparkers only: lit while live, so you can see the danger
var dig_to := NO_PLAN       # server, Burrowers: where it is heading under the floor
var dig_bait := -1          # server, Burrowers: the id of the Food Bait it is heading for, or -1
var dig_heard := false      # server, Burrowers: true when dig_to is where it heard running (not a wander)
var surface_t := 0.0        # server, Burrowers: seconds above ground left
var heard := {}             # server, Burrowers: peer id -> last position, to tell who is running
var mound: Node3D           # Burrowers only: the bulge in the floor that shows where it is
var base_layer := 1
var hide_t := 0.0           # server, Copycats: seconds of running left before it hides again
var disguise: Node3D        # Copycats only: the crate it pretends to be (shown while mood is 5 or 6)
var disguise_eyes: Node3D

var species := "skitter"
var spec: Dictionary
var game: Game
var yaw := 0.0
var wander_dir := Vector3.ZERO
var wander_t := 0.0
var pivot: Node3D
var body_mat: StandardMaterial3D
var tag: Label3D
var is_cart := false
var riding: Specimen = null        # server: the cart this specimen is strapped to
var riders: Array[Specimen] = []   # server, carts only: what is strapped on
var load_kg := 0.0                 # synced, carts only: the weight strapped on
var load_n := 0                    # synced, carts only: how many are strapped on
# Sounds (every peer works these out from synced state; see _sounds)
var _snd_mood := -1
var _snd_stunned := false
var _snd_load := 0
var _snd_t := 0.0
var _snd_pos := Vector3.ZERO
var rig := {}                      # its body's moving parts (see Creatures)
var _anim_pos := Vector3.INF


func setup(n: String, sp: String, pos: Vector3, g: Game, look := 0) -> void:
	name = n
	species = sp
	spec = SPECIES[sp]
	is_cart = bool(spec.get("cart", false))
	if is_cart:
		spec = spec.duplicate()
		var c: Dictionary = CARTS[clampi(look, 0, CARTS.size() - 1)]
		spec.label = c.label
		spec.color = c.color
	game = g
	position = pos
	net_pos = pos
	home = pos
	mass = spec.mass
	linear_damp = 0.6
	lock_rotation = true
	var size: float = spec.size
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = CART_SIZE if is_cart else Vector3.ONE * size
	cs.shape = sh
	add_child(cs)
	pivot = Node3D.new()
	add_child(pivot)
	if is_cart:
		_build_cart(look)
	else:
		_build_creature(size)
	if str(spec.temper) == "burrow":
		mound = Node3D.new()
		add_child(mound)
		Level.box(mound, Vector3(0, -size * 0.5 + 0.06, 0), Vector3(1.1, 0.12, 1.1), Color(0.3, 0.26, 0.22), false, Vector3.ZERO, 0.0, "rock")
		Level.box(mound, Vector3(0.15, -size * 0.5 + 0.14, -0.1), Vector3(0.5, 0.1, 0.45), Color(0.38, 0.32, 0.26), false, Vector3(0, 0.6, 0), 0.0, "rock")
		mood = 7   # it starts under the floor
	if str(spec.temper) == "mimic":
		_build_disguise(size)
		mood = 5   # it starts hidden
	if str(spec.temper) == "charged":
		glow = OmniLight3D.new()
		glow.light_color = Color(1.0, 0.9, 0.5)
		glow.omni_range = 4.0
		glow.light_energy = 0.0
		add_child(glow)
	tag = Label3D.new()
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = (CART_SIZE.y if is_cart else size) * 0.5 + 0.45
	tag.font_size = 36
	tag.pixel_size = 0.005
	tag.outline_size = 8
	add_child(tag)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	var cfg := SceneReplicationConfig.new()
	var props := [NodePath(".:net_pos"), NodePath(".:net_yaw"), NodePath(".:stun_left"), NodePath(".:held_by"), NodePath(".:mood"), NodePath(".:fuse_t")]
	if is_cart:
		props = [NodePath(".:net_pos"), NodePath(".:net_yaw"), NodePath(".:held_by"), NodePath(".:load_kg"), NodePath(".:load_n")]
	for path in props:
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	sync.replication_config = cfg
	add_child(sync)
	if is_cart:
		linear_damp = 1.5   # rolls, but stops soon after you let go
		physics_material_override = PhysicsMaterial.new()
		physics_material_override.friction = 0.05   # wheels, not a box dragged along the floor


func _build_creature(size: float) -> void:
	body_mat = StandardMaterial3D.new()
	body_mat.albedo_color = spec.color
	body_mat.roughness = 0.7
	body_mat.emission_enabled = true
	body_mat.emission = spec.color
	body_mat.emission_energy_multiplier = BASE_GLOW
	# Skin: leathery hide for the animals, scratched metal for the Sparker (a machine), wood
	# grain for the Copycat's crate mouth. The Glimmer is glass and stays smooth.
	var sk: Array = SKINS.get(species, [])
	if not sk.is_empty():
		Textures.skin(body_mat, String(sk[0]), float(sk[1]))
		body_mat.roughness = float(sk[2])
		body_mat.albedo_color = spec.color.lerp(Color(0.32, 0.3, 0.27), 0.28)   # duller, like a living thing
	rig = Creatures.build(pivot, species, size, body_mat)


## The crate a Copycat pretends to be: the same stack of two wooden crates the storerooms
## have (Props "crates"), plus two eyes that only show in a flashlight beam.
func _build_disguise(size: float) -> void:
	disguise = Node3D.new()
	add_child(disguise)
	var h := size * 0.5
	Level.box(disguise, Vector3.ZERO, Vector3.ONE * size, Props.WOOD, false, Vector3.ZERO, 0.0, "wood")
	Level.box(disguise, Vector3(0.25, h + 0.2, 0.05), Vector3(0.5, 0.4, 0.5), Props.LIGHT_WOOD, false, Vector3.ZERO, 0.0, "wood")
	disguise_eyes = Node3D.new()
	disguise.add_child(disguise_eyes)
	for side in [-1.0, 1.0]:
		Level.box(disguise_eyes, Vector3(side * size * 0.18, h * 0.3, -h - 0.02), Vector3(size * 0.1, size * 0.06, 0.02),
			Color(1, 0.95, 0.5), false, Vector3.ZERO, 6.0)


## A low wheeled cart: a deck, four wheels and a push bar. A gurney gets a mattress,
## the others a wire basket. The pivot's -Z is the front, the push bar is at +Z.
func _build_cart(look: int) -> void:
	body_mat = StandardMaterial3D.new()
	body_mat.albedo_color = spec.color
	body_mat.metallic = 0.4
	body_mat.roughness = 0.5
	var h := CART_SIZE.y
	var top := -h / 2 + 0.62
	_cart_box(Vector3(0, top, 0), Vector3(0.74, 0.06, 1.15), body_mat)
	var dark := Level.mat(Color(0.12, 0.12, 0.13))
	var steel := Level.mat(Color(0.7, 0.72, 0.75))
	for x in [-0.32, 0.32]:
		for z in [-0.5, 0.5]:
			_cart_box(Vector3(x, (top - h / 2) / 2 + 0.05, z), Vector3(0.04, top + h / 2 - 0.12, 0.04), steel)
			_cart_box(Vector3(x, -h / 2 + 0.07, z), Vector3(0.05, 0.14, 0.14), dark)
	_cart_box(Vector3(0, top + 0.35, 0.6), Vector3(0.7, 0.04, 0.04), steel)   # the push bar
	for x in [-0.33, 0.33]:
		_cart_box(Vector3(x, top + 0.18, 0.6), Vector3(0.04, 0.36, 0.04), steel)
	if look == 1:
		_cart_box(Vector3(0, top + 0.07, -0.05), Vector3(0.66, 0.08, 1.0), Level.mat(Color(0.3, 0.6, 0.65)))
	else:
		var wire := Level.mat((spec.color as Color).darkened(0.25))
		for x in [-0.36, 0.36]:
			_cart_box(Vector3(x, top + 0.14, 0), Vector3(0.02, 0.24, 1.1), wire)
		_cart_box(Vector3(0, top + 0.14, -0.56), Vector3(0.72, 0.24, 0.02), wire)


func _cart_box(at: Vector3, size: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = m
	mi.mesh = bm
	mi.position = at
	pivot.add_child(mi)


## Every peer: moves the legs, jaws and tails. Skipped while it can't be seen.
func _process(delta: float) -> void:
	if rig.is_empty() or delta <= 0.0:
		return
	var here := global_position
	var speed := 0.0 if _anim_pos == Vector3.INF else Vector2(here.x - _anim_pos.x, here.z - _anim_pos.z).length() / delta
	_anim_pos = here
	if not pivot.visible or not is_visible_in_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(here) > Creatures.SEE_DIST * Creatures.SEE_DIST:
		return
	Creatures.animate(rig, delta, speed if speed < 20.0 else 0.0, is_stunned(), mood == 1)


func _ready() -> void:
	base_layer = collision_layer
	if not multiplayer.is_server():
		freeze = true
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_server_tick(delta)
		net_pos = global_position
		net_yaw = yaw
	else:
		var k := minf(1.0, 18.0 * delta)
		if global_position.distance_to(net_pos) > 5.0:
			global_position = net_pos   # a blink: jump, don't slide across the floor
		global_position = global_position.lerp(net_pos, k)
		yaw = lerp_angle(yaw, net_yaw, k)
	pivot.rotation.y = yaw
	_update_visual()
	_sounds(delta)


func is_stunned() -> bool:
	return stun_left > 0.0


## Volatile specimens that wake up and aren't stunned again blow up: everyone close is
## thrown back (and drops what they carry) and the loot is gone.
func _explode() -> void:
	for p in _players_within(BOOM_RADIUS):
		var away := p.global_position - global_position
		away.y = 0.0
		var d := away.length()
		if d < 0.1:
			away = Vector3(randf() - 0.5, 0, randf() - 0.5)
		var falloff := 1.0 - clampf(d / BOOM_RADIUS, 0.0, 1.0) * 0.6
		game.shove.rpc(p.peer_id, away.normalized() * BOOM_PUSH * falloff)
		game.damage_player(p.peer_id, BOOM_DAMAGE * falloff, "an exploding Glimmer", species)
	game.specimen_exploded(self)


## Called by the host when a player's prod lands.
func on_stunned(by: int) -> void:
	fuse_t = 0.0   # a fresh stun defuses a volatile specimen
	blink_t = 0.0  # ...and cancels a blink that was about to happen
	if hidden():
		mood = 0   # a prodded Copycat drops its disguise at once
	if str(spec.temper) == "territorial":
		provoked_by = by
		charge_t = CHARGE_TIME


static func skittish_radius(players_near: int) -> float:
	return SKITTISH_ALONE if players_near <= 1 else SKITTISH_GROUP


## A Sparker is live while it is on a floor whose power is on. On the roof there's no
## building power, so it is safe there.
func hidden() -> bool:
	return mood == 5 or mood == 6 or mood == 7


func underground() -> bool:
	return mood == 7


## Server only, Burrowers. Returns true while it is under the floor, so the normal tick is
## skipped. Under the floor it can't be prodded or grabbed and passes under walls, so it can
## only come up where a player stood: under a runner, or where it last heard one.
func _burrow_tick(delta: float) -> bool:
	var loud := _loud_players(delta)
	if not underground():
		if is_stunned() or not held_by.is_empty():
			surface_t = SURFACE_TIME
			return false
		surface_t -= delta
		if surface_t <= 0.0:
			dig()
			return true
		return false
	if not freeze:
		dig()
	var food: Array = game.bait_near(global_position, Game.BAIT_RANGE)
	if not food.is_empty():   # hunger beats noise: food on the floor always wins
		dig_to = Vector3(food[1].x, global_position.y, food[1].z)
		dig_bait = int(food[0])
		dig_heard = true
		loud = []
	elif dig_bait >= 0:
		dig_bait = -1        # the bait is gone (eaten, spoiled, or the floor closed)
		dig_to = NO_PLAN
		dig_heard = false
	var best: Player = null
	for p in loud:
		if best == null or p.global_position.distance_to(global_position) < best.global_position.distance_to(global_position):
			best = p
	if best:
		dig_to = best.global_position
		dig_heard = true
	var to := Vector3.ZERO
	if is_finite(dig_to.x):
		to = dig_to - global_position
		to.y = 0.0
		if best and to.length() <= ERUPT_DIST:
			_erupt(best)
			return true
		if to.length() < 0.3:
			if dig_bait >= 0:
				var eaten := dig_bait
				_surface_at(dig_to)
				surface_t = BAIT_EAT_TIME
				game.eat_bait(eaten)
			elif dig_heard:
				_surface_at(dig_to)
			else:
				dig_to = NO_PLAN
			return true
	elif not game.floor_info.is_empty() and randf() < delta * 0.5:
		var cells: Array = game.floor_info.cells
		dig_to = cells[randi() % cells.size()]
		dig_to = Vector3(dig_to.x, global_position.y, dig_to.z)
		dig_heard = false   # a wander target, not a sound: arriving there surfaces nothing
	if to.length() > 0.01:
		global_position += to.normalized() * minf(DIG_SPEED * delta, to.length())
		yaw = atan2(to.x, to.z)
	return true


## Players within earshot who are moving fast (the host works speed out from position, since
## each player moves themselves).
func _loud_players(delta: float) -> Array[Player]:
	var out: Array[Player] = []
	var now := {}
	for p in _players_within(HEAR_RANGE):
		var at := p.global_position
		now[p.peer_id] = at
		if heard.has(p.peer_id) and not game.is_dead(p.peer_id) and absf(at.y - global_position.y) < 2.0:
			var was: Vector3 = heard[p.peer_id]
			var moved := Vector2(at.x - was.x, at.z - was.z).length()
			if moved < 2.0 and moved / maxf(delta, 0.001) > LOUD_SPEED:   # a bigger jump is a teleport, not footsteps
				out.append(p)
	heard = now
	return out


func dig() -> void:
	mood = 7
	held_by = PackedInt32Array()
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	global_position.y = Level.ground_y(global_position.y) + float(spec.size) * 0.5
	dig_to = NO_PLAN
	dig_heard = false


## Comes up quietly where it last heard running, to look around. Anyone standing right there
## gets nudged out of the way, not hurt.
func _surface_at(at: Vector3) -> void:
	_come_up(Vector3(at.x, global_position.y, at.z))
	for p in _players_within(0.9):
		var away := p.global_position - global_position
		away.y = 0.0
		game.shove.rpc(p.peer_id, (away.normalized() if away.length() > 0.1 else Vector3(1, 0, 0)) * 3.0)


func _erupt(p: Player) -> void:
	var from := global_position - p.global_position
	from.y = 0.0
	from = from.normalized() if from.length() > 0.1 else Vector3(0, 0, 1)
	_come_up(Vector3(p.global_position.x, global_position.y, p.global_position.z) + from * 0.6)
	game.shove.rpc(p.peer_id, -from * ERUPT_PUSH)
	game.damage_player(p.peer_id, ERUPT_DAMAGE, "a Burrower", species)


func _come_up(at: Vector3) -> void:
	global_position = at + Vector3(0, 0.15, 0)
	mood = 0
	surface_t = SURFACE_TIME
	dig_to = NO_PLAN
	dig_heard = false
	dig_bait = -1
	freeze = false
	linear_velocity = Vector3.ZERO


## Server only, Copycats. Returns true while it is hiding (sitting still as a crate), so the
## normal tick is skipped. Bites anyone who comes close with their back to it, then runs.
func _mimic_tick(delta: float) -> bool:
	if is_stunned() or not held_by.is_empty():
		hide_t = HIDE_AFTER   # when it's let go or wakes up, it runs before hiding again
		if hidden():
			mood = 0
		return false
	if not hidden():
		hide_t -= delta
		if hide_t <= 0.0 and _players_within(HIDE_CLEAR).is_empty():
			mood = 5
			yaw = 0.0
			return true
		return false
	linear_velocity.x = 0.0
	linear_velocity.z = 0.0
	mood = 6 if lit_by() > 0 else 5
	for p in _players_within(BITE_DIST):
		if game.is_dead(p.peer_id):
			continue
		var to_me := global_position - p.cam.global_position
		if p.look_dir().dot(to_me.normalized()) < BITE_BACK:
			bite(p)
			break
	return true


func bite(p: Player) -> void:
	var away := p.global_position - global_position
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3(1, 0, 0)
	game.shove.rpc(p.peer_id, away.normalized() * BITE_PUSH)
	game.damage_player(p.peer_id, BITE_DAMAGE, "a Copycat", species)
	mood = 0
	hide_t = HIDE_AFTER


func fragile() -> bool:
	return str(spec.temper) == "fragile"


func live() -> bool:
	return str(spec.temper) == "charged" and game.power and Level.floor_of(global_position.y) != 0


## Server only: a live, awake Sparker shocks everyone close, and holders let go.
func _zap(delta: float) -> void:
	zap_cd -= delta
	if zap_cd > 0.0:
		return
	var hit := _players_within(ZAP_RADIUS)
	if hit.is_empty():
		return
	zap_cd = ZAP_EVERY
	for p in hit:
		var away := p.global_position - global_position
		away.y = 0.0
		if away.length() < 0.1:
			away = Vector3(1, 0, 0)
		game.shove.rpc(p.peer_id, away.normalized() * ZAP_PUSH)
		game.damage_player(p.peer_id, ZAP_DAMAGE, "a Sparker", species)
	if not held_by.is_empty():
		held_by = PackedInt32Array()


static func shy_frozen(lights: int) -> bool:
	return lights >= SHY_LIGHTS


func _server_tick(delta: float) -> void:
	if is_cart:
		_cart_tick(delta)
		return
	if riding != null:
		if is_instance_valid(riding) and not riding.is_queued_for_deletion() and held_by.is_empty() and (stun_left > delta or fragile()):
			stun_left = maxf(0.0, stun_left - delta * CART_STUN_RATE)   # strapped down: the cart keeps it in place
			mood = 0
			return
		unstrap()
	var was_stunned := stun_left > 0.0
	stun_left = maxf(0.0, stun_left - delta)
	if bool(spec.get("volatile", false)):
		if was_stunned and stun_left <= 0.0:
			fuse_t = FUSE_TIME     # it just woke up: the clock starts
		elif fuse_t > 0.0:
			fuse_t -= delta
			if fuse_t <= 0.0:
				_explode()
				return
	if str(spec.temper) == "mimic" and _mimic_tick(delta):
		return
	if str(spec.temper) == "burrow" and _burrow_tick(delta):
		return
	var shocking := live() and not is_stunned()
	if shocking:
		_zap(delta)
	var holders := _live_holders()
	if holders.size() > 0:
		var damping := 2.0 * sqrt(SPRING_K * mass) * 0.8 / holders.size()
		for p in holders:
			var f: Vector3 = (p.get_hold_point() - global_position) * SPRING_K - linear_velocity * damping
			apply_central_force(f.limit_length(HOLD_FORCE))
		if not is_stunned():
			var c := Vector3.ZERO
			for p in holders:
				c += p.global_position
			c /= holders.size()
			var away := global_position - c
			away.y = 0.0
			if away.length() < 0.1:
				away = Vector3(randf() - 0.5, 0, randf() - 0.5)
			var jitter := Vector3(randf_range(-1, 1), randf_range(0, 0.6), randf_range(-1, 1)) * 0.5
			apply_central_force((away.normalized() + jitter).normalized() * float(spec.struggle))
			yaw = atan2(away.x, away.z)
	elif not is_stunned():
		_ai(delta)
	if is_stunned() or held_by.size() > 0:
		mood = 0
		blink_t = 0.0
	if shocking:
		mood = 4


## Drops holders who died, left or lost their grip, and returns the ones still holding on.
func _live_holders() -> Array[Player]:
	var holders: Array[Player] = []
	var kept := PackedInt32Array()
	for id in held_by:
		var p := game.get_player(id)
		if p == null or game.is_dead(id):
			continue
		if global_position.distance_to(p.get_hold_point()) > BREAK_DIST:
			continue  # slipped out of this holder's hands
		kept.append(id)
		holders.append(p)
	if kept != held_by:
		held_by = kept
	return holders


## Carts: pushed along the floor by whoever holds them (never lifted), and they strap on
## any stunned specimen that is left right beside them.
func _cart_tick(delta: float) -> void:
	var holders := _live_holders()
	if holders.size() > 0:
		var damping := 2.0 * sqrt(SPRING_K * mass) * 0.8 / holders.size()
		for p in holders:
			var f: Vector3 = (p.get_hold_point() - global_position) * SPRING_K - linear_velocity * damping
			f.y = 0.0   # it rolls: nobody lifts it
			apply_central_force(f.limit_length(HOLD_FORCE))
	var v := linear_velocity
	v.y = 0.0
	if v.length() > 0.4:
		yaw = lerp_angle(yaw, atan2(-v.x, -v.z), minf(1.0, 5.0 * delta))   # front first, push bar behind
	var kept: Array[Specimen] = []
	for s in riders:
		if is_instance_valid(s) and not s.is_queued_for_deletion() and s.riding == self:
			kept.append(s)
	riders = kept
	if riders.size() < CART_MAX:
		for s in game.specimens():
			if riders.size() >= CART_MAX:
				break
			if can_strap(s):
				strap(s)
	var kg := 0.0
	for i in riders.size():
		var s := riders[i]
		var along := 0.0 if riders.size() == 1 else (float(i) - 0.5) * 0.55
		var off := Vector3(sin(yaw), 0, cos(yaw)) * along
		s.global_position = global_position + off + Vector3(0, CART_SIZE.y / 2 + float(s.spec.size) / 2 + 0.02, 0)
		s.yaw = yaw
		kg += float(s.spec.mass)
	load_kg = kg
	load_n = riders.size()


func can_strap(s: Specimen) -> bool:
	if s == self or s.is_cart or s.riding != null or not (s.is_stunned() or s.fragile()) or not s.held_by.is_empty():
		return false
	if bool(s.spec.get("hostile", false)):
		return false
	var d := s.global_position - global_position
	return Vector2(d.x, d.z).length() <= CART_LOAD_DIST and absf(d.y) < 1.5


func strap(s: Specimen) -> void:
	s.riding = self
	riders.append(s)
	add_collision_exception_with(s)
	s.linear_velocity = Vector3.ZERO
	s.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	s.freeze = true


## Server only: frees this specimen from its cart (it woke up, someone grabbed it, or the cart is gone).
func unstrap() -> void:
	if is_instance_valid(riding):
		riding.riders.erase(self)
		riding.remove_collision_exception_with(self)
	riding = null
	freeze = false
	linear_velocity = Vector3.ZERO
	home = global_position


func _ai(delta: float) -> void:
	mood = 0
	var plan := NO_PLAN
	match str(spec.temper):
		"mimic": plan = _flee_plan(HIDE_CLEAR + 4.0, 1.0)
		"skittish": plan = _plan_skittish()
		"territorial": plan = _plan_territorial(delta)
		"shy": plan = _plan_shy(delta)
		"hunter": plan = _plan_hunter(delta)
	var desired := plan if plan.x != INF else _wander_plan(delta)
	var v := linear_velocity
	v.y = 0.0
	apply_central_force(((desired - v) * mass * 4.0).limit_length(mass * 30.0))
	if desired.length() > 0.1:
		yaw = lerp_angle(yaw, atan2(-desired.x, -desired.z), minf(1.0, 6.0 * delta))


## True when it has strayed from its spawn spot, on the same floor, so it can walk back.
func homesick() -> bool:
	if Level.floor_of(global_position.y) != Level.floor_of(home.y):
		return false   # no pathing between floors yet
	var flat := global_position - home
	flat.y = 0.0
	return flat.length() > HOME_RADIUS


func _wander_plan(delta: float) -> Vector3:
	if homesick():
		var goal := home
		if not game.floor_info.is_empty():
			goal = Floors.next_step(game.floor_info.maze, global_position, home)   # around the walls
		var back := goal - global_position
		back.y = 0.0
		wander_t = 0.0
		return back.normalized() * float(spec.speed) * 0.5
	wander_t -= delta
	if wander_t <= 0.0:
		wander_t = randf_range(1.5, 3.5)
		var a := randf() * TAU
		wander_dir = Vector3(cos(a), 0, sin(a)) * (0.0 if randf() < 0.3 else 1.0)
	return wander_dir * float(spec.speed) * 0.4


## Of several headings around `away`, the one with the most open space ahead
## (with a preference for straight away), so it doesn't run into walls or off edges.
func open_heading(away: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 0.3, 0)
	var best := away
	var best_score := -INF
	for deg in FLEE_ANGLES:
		var dir := away.rotated(Vector3.UP, deg_to_rad(deg))
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * FLEE_LOOK)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		var clear := FLEE_LOOK if hit.is_empty() else from.distance_to(hit.position)
		# Also avoid running off an edge or down a hole: is there floor 1.5 m and 3 m ahead?
		for reach in [1.5, 3.0]:
			var ahead: Vector3 = from + dir * reach
			var gq := PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 3.0)
			gq.exclude = [get_rid()]
			if space.intersect_ray(gq).is_empty():
				clear = minf(clear, reach * 0.5)
		var score := clear / FLEE_LOOK + 0.4 * cos(deg_to_rad(deg))
		if score > best_score:
			best_score = score
			best = dir
	return best


func _players_within(radius: float) -> Array[Player]:
	var out: Array[Player] = []
	for c in game.players_root.get_children():
		var p := c as Player
		if p and p.global_position.distance_to(global_position) <= radius:
			out.append(p)
	return out


## Run away from the nearest player if they're inside `radius`.
func _flee_plan(radius: float, speed_mult: float) -> Vector3:
	var nearest := game.nearest_player(global_position)
	if nearest and nearest.global_position.distance_to(global_position) < radius:
		var away := global_position - nearest.global_position
		away.y = 0.0
		return open_heading(away.normalized()) * float(spec.speed) * speed_mult
	return NO_PLAN


## Skittish: one person can walk right up to it. Two or more and it bolts, faster.
func _plan_skittish() -> Vector3:
	var near := _players_within(SKITTISH_GROUP).size()
	return _flee_plan(skittish_radius(near), SKITTISH_GROUP_SPEED if near >= 2 else 1.0)


## Territorial: never flees. Once stunned it hunts the player who stunned it,
## shoves them on contact, then calms down.
func _plan_territorial(delta: float) -> Vector3:
	if provoked_by == 0:
		return NO_PLAN
	var target := game.get_player(provoked_by)
	charge_t -= delta
	if target == null or charge_t <= 0.0:
		provoked_by = 0
		return NO_PLAN
	var to := target.global_position - global_position
	to.y = 0.0
	mood = 1
	if to.length() < SLAM_DIST:
		game.shove.rpc(provoked_by, to.normalized() * SLAM_PUSH)
		game.damage_player(provoked_by, BRUTE_DAMAGE, "a Brute", species)
		provoked_by = 0
		return Vector3.ZERO
	return to.normalized() * float(spec.speed) * CHARGE_SPEED


## The nearest living player on this level who isn't hiding behind closed elevator doors.
func _hunt_target() -> Player:
	var best: Player = null
	var best_d := INF
	for p in game.alive_players():
		if Level.floor_of(p.global_position.y) != Level.floor_of(global_position.y):
			continue
		if game.doors[1] and Floors.in_zone(game.floor_info.get("cab", {}), p.global_position):
			continue
		var d := p.global_position.distance_to(global_position)
		if d < best_d and d <= game.hunt_range_for(p):
			best_d = d
			best = p
	return best


## Hunter: follows the maze route to the nearest exposed player and hits them. If everyone
## left is shut in the elevator, it waits outside the doors (and the game lets it force them).
func _plan_hunter(delta: float) -> Vector3:
	attack_cd = maxf(0.0, attack_cd - delta)
	var maze: Dictionary = game.floor_info.get("maze", {})
	var goal := NO_PLAN
	var target := _hunt_target()
	if target != null:
		goal = target.global_position
		var to := goal - global_position
		to.y = 0.0
		mood = 1
		if to.length() < STALK_REACH:
			if attack_cd <= 0.0:
				attack_cd = STALK_COOLDOWN
				game.shove.rpc(target.peer_id, to.normalized() * 5.0)
				game.damage_player(target.peer_id, STALK_DAMAGE, "a Stalker", species)
			return Vector3.ZERO
	elif game.doors[1] and not maze.is_empty():
		goal = game.floor_info.cab.door.global_position + Vector3(2.0, 0.0, 0.0)
		mood = 1
	if goal.x == INF:
		return NO_PLAN
	var step := goal
	if not maze.is_empty():
		step = Floors.next_step(maze, global_position, goal, true)   # straight through closed doors: it smashes them
	var dir := step - global_position
	dir.y = 0.0
	if dir.length() < 0.5:
		return Vector3.ZERO
	return dir.normalized() * float(spec.speed)


## How many switched-on flashlight beams are on this specimen, with nothing solid in the way.
func lit_by() -> int:
	var n := 0
	var space := get_world_3d().direct_space_state
	for p in _players_within(Player.TORCH_RANGE):
		if not game.torch_lit(p):
			continue
		var from := p.cam.global_position
		if p.look_dir().angle_to(global_position - from) >= deg_to_rad(Player.TORCH_CONE_DEG):
			continue
		var q := PhysicsRayQueryParameters3D.create(from, global_position)
		q.exclude = [p.get_rid(), get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit.collider is Specimen:
			n += 1   # another specimen in the way doesn't block the light, a wall does
	return n


## Shy: runs like normal, but freezes solid while a flashlight beam is on it.
func _plan_shy(delta := 0.0) -> Vector3:
	if shy_frozen(lit_by()):
		mood = 2
		blink_t = 0.0   # caught in the light: it can't blink either
		return Vector3.ZERO
	if bool(spec.get("blinker", false)):
		blink_cd = maxf(0.0, blink_cd - delta)
		if blink_t > 0.0:
			blink_t -= delta
			mood = 3
			if blink_t <= 0.0:
				blink_t = 0.0
				blink()
				blink_cd = BLINK_COOLDOWN
		elif blink_cd <= 0.0 and not _players_within(BLINK_TRIGGER).is_empty():
			blink_t = BLINK_TELL
			mood = 3
	return _flee_plan(FLEE_RADIUS, 1.0)


## Where a blink lands: an open maze cell that's far from every player.
func blink_target() -> Vector3:
	var options: Array[Vector3] = []
	var best := global_position
	var best_d := -1.0
	var cells: Array = game.floor_info.get("cells", [])
	for pt in cells:
		var nearest := INF
		for c in game.players_root.get_children():
			nearest = minf(nearest, (c as Node3D).global_position.distance_to(pt))
		if nearest >= BLINK_MIN_DIST and pt.distance_to(global_position) > 6.0:
			options.append(pt)
		if nearest > best_d:
			best_d = nearest
			best = pt
	return options.pick_random() if not options.is_empty() else best


func blink() -> void:
	var from := global_position
	var to := blink_target()
	global_position = to
	linear_velocity = Vector3.ZERO
	game.blink_fx.rpc(from, to)


func _update_visual() -> void:
	if is_cart:
		var what := "empty" if load_n == 0 else "%d strapped on" % load_n
		tag.text = "%s\n%s%s" % [spec.label, what, "  [pushed x%d]" % held_by.size() if held_by.size() > 0 else ""]
		return
	if mound:
		mound.visible = underground()
		pivot.visible = not underground()
		tag.visible = not underground()
		collision_layer = 0 if underground() else base_layer
		if underground():
			return
	if disguise:
		disguise.visible = hidden()
		disguise_eyes.visible = mood == 6
		pivot.visible = not hidden()
		tag.visible = not hidden()
		if hidden():
			return
	var status := ""
	if glow:
		glow.light_energy = (0.6 + 0.8 * randf()) if mood == 4 else 0.0
	if is_stunned():
		var flick := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02)
		body_mat.emission = Color(0.4, 0.7, 1.0)
		body_mat.emission_energy_multiplier = 0.25 + 0.5 * flick
		status = "STUNNED %.1fs" % stun_left
	elif fuse_t > 0.0:
		var blink := 0.5 + 0.5 * sin(Time.get_ticks_msec() * (0.01 + 0.03 / maxf(fuse_t, 0.3)))
		body_mat.emission = Color(1.0, 0.9, 0.3)
		body_mat.emission_energy_multiplier = 0.5 + 2.5 * blink
		status = "UNSTABLE %.1fs - STUN IT!" % fuse_t
	elif mood == 4:
		body_mat.emission = Color(1.0, 1.0, 0.7)
		body_mat.emission_energy_multiplier = 1.0 + 3.0 * randf()
		status = "LIVE! Cut the power"
	elif mood == 3:
		body_mat.emission = Color(0.6, 0.9, 1.0)
		body_mat.emission_energy_multiplier = 2.5
		status = "BLINKING!"
	elif mood == 1:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.015)
		body_mat.emission = Color(1.0, 0.15, 0.1)
		body_mat.emission_energy_multiplier = 0.8 + 1.2 * pulse
		status = "HUNTING!" if bool(spec.get("hostile", false)) else "ENRAGED!"
	elif mood == 2:
		body_mat.emission = Color(1, 1, 1)
		body_mat.emission_energy_multiplier = 0.9
		status = "FROZEN (in the light)"
	else:
		body_mat.emission = spec.color
		body_mat.emission_energy_multiplier = BASE_GLOW
		if held_by.size() > 0:
			status = "STRUGGLING!"
	if held_by.size() > 0:
		status += "  [held x%d]" % held_by.size()
	pivot.visible = not (mood == 3 and (Time.get_ticks_msec() / 40) % 2 == 0)   # flicker while about to blink
	if bool(spec.get("hostile", false)):
		tag.text = "%s  [%s]\n%s" % [spec.label, TEMPERS[spec.temper].name, status]
	else:
		tag.text = "%s  $%d  [%s]\n%s" % [spec.label, spec.value, TEMPERS[spec.temper].name, status]


## Every peer: noises that follow from state everyone already has. Idle voices now and then,
## a roar when it turns on you, a yelp when it's stunned, digging under the floor, the buzz of a
## live Sparker, and a cart's rattle and the clank of a strap.
func _sounds(delta: float) -> void:
	var here := global_position
	var moved := Vector2(here.x - _snd_pos.x, here.z - _snd_pos.z).length() / maxf(delta, 0.001)
	_snd_pos = here
	if _snd_mood == -1:   # first frame: remember the state, don't play anything for it
		_snd_mood = mood
		_snd_stunned = is_stunned()
		_snd_load = load_n
		_snd_t = randf_range(1.0, 5.0)
		return
	_snd_t -= delta
	if is_cart:
		if load_n > _snd_load:
			Sfx.play_at(self, "cart_strap", here, 4.0)
		_snd_load = load_n
		if moved > 0.8 and moved < 20.0 and _snd_t <= 0.0:
			Sfx.play_at(self, "cart_rattle", here, 3.0, -6.0, clampf(0.8 + moved * 0.08, 0.8, 1.3))
			_snd_t = 0.42
		return
	var v: Dictionary = Sfx.VOICES.get(species, {})
	if v.is_empty():
		return
	var stunned := is_stunned()
	if stunned and not _snd_stunned:
		Sfx.play_at(self, String(v.hurt), here, float(v.unit))
	elif _snd_mood == 7 and mood != 7:
		Sfx.play_at(self, "burrow_erupt", here, 6.0)
		Sfx.play_at(self, "burrower_idle", here, 5.0, -2.0)
	elif (_snd_mood == 5 or _snd_mood == 6) and mood != 5 and mood != 6:
		Sfx.play_at(self, "copycat_reveal", here, 4.0)
	elif mood == 1 and _snd_mood != 1 and String(v.angry) != "":
		Sfx.play_at(self, String(v.angry), here, 7.0)
		_snd_t = randf_range(2.0, 4.0)
	_snd_mood = mood
	_snd_stunned = stunned
	if _snd_t > 0.0:
		return
	if mood == 7:   # under the floor: rumbles as it digs, more often when it's moving fast
		Sfx.play_at(self, "burrow_dig", here, 4.0, -3.0, 0.8)
		_snd_t = 0.7 if moved > 2.0 else randf_range(2.0, 4.0)
		return
	if mood == 5 or mood == 6 or stunned or fuse_t > 0.0:
		_snd_t = 1.0   # a hidden Copycat is silent; a stunned one is out cold
		return
	if species == "sparker":
		if mood == 4:   # live: buzzes non-stop, which is your warning to find the breaker
			Sfx.play_at(self, "spark_buzz", here, 3.0, -4.0)
			_snd_t = 0.95
		else:
			_snd_t = 1.0
		return
	var every: Array = v.every
	var snd := String(v.idle)
	if mood == 1 and String(v.angry) != "":
		snd = String(v.angry)   # a hunting Stalker or an angry Brute keeps snarling
		every = [2.5, 4.5]
	Sfx.play_at(self, snd, here, float(v.unit), -3.0)
	_snd_t = randf_range(float(every[0]), float(every[1]))
