class_name Player
extends CharacterBody3D
## First-person crew member. Each client owns its own movement (synced to others);
## stun and grab are requests the server checks.

const WALK := 5.0
const SPRINT := 8.0
const ACCEL := 12.0
const JUMP_V := 5.5
const GRAVITY := 16.0
const MOUSE_SENS := 0.0025
const MAX_CHARGES := 6
const PROD_RANGE := 3.5
const GRAB_RANGE := 3.5
const PROD_COOLDOWN := 0.6
const RECHARGE_TIME := 0.8
const AIM_ASSIST_DEG := 10.0
## The flashlight (F): a narrow, bright beam on top of the always-on head lamp. A Glimmer caught
## in a beam freezes, so one player holds the light while another moves in with the prod.
const TORCH_SECONDS := 25.0     # a full battery
const TORCH_RECHARGE := 0.5     # seconds of beam won back per second while it's off
const TORCH_MIN := 1.0          # it won't switch on with less than this left
const TORCH_RANGE := 14.0
const TORCH_CONE_DEG := 12.0

var peer_id := 1
var game: Game
var head: Node3D
var cam: Camera3D
var body_mesh: Node3D     # the crew body (Crew.build), hidden for your own player
var visor: Node3D         # the helmet, on the head so it tilts with the view
var rig := {}
var _last_pos := Vector3.ZERO
var _spd := 0.0           # smoothed ground speed of someone else's player, for their walk
var tag: Label3D
var charges := MAX_CHARGES
var prod_cd := 0.0
var recharge_t := 0.0
var grabbing := ""
var knock := Vector3.ZERO   # a shove from a specimen; fades out quickly
var torch_on := false       # synced: the owner switches it, the host keeps its own battery count
## Footsteps: every peer hears everyone's, worked out from how far they moved, so no messages.
## Sprinting is louder and carries further (a Burrower hears the same thing: see Specimen.LOUD_SPEED).
const STRIDE := 2.1             # metres between footstep sounds walking...
const STRIDE_SPRINT := 2.7      # ...and sprinting
var _step_from := Vector3.INF
var _step_dist := 0.0
var _snd_torch := false
var torch := TORCH_SECONDS  # battery, seconds of beam left (the owner's copy, for the HUD)
var beam: SpotLight3D


func setup(id: int, g: Game) -> void:
	peer_id = id
	game = g
	name = str(id)
	floor_max_angle = deg_to_rad(50)
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	shape.shape = cap
	shape.position.y = 0.9
	add_child(shape)
	var suit_c := Color.from_hsv(fmod(float(id) * 0.618, 1.0), 0.6, 0.8)
	rig = Crew.build(self, suit_c)
	body_mesh = rig.body
	head = Node3D.new()
	head.name = "Head"
	head.position.y = 1.6
	add_child(head)
	visor = Crew.helmet(head, suit_c)
	cam = Camera3D.new()
	cam.name = "Cam"
	cam.fov = 80
	cam.near = 0.05
	head.add_child(cam)
	var lamp := SpotLight3D.new()
	lamp.position = Vector3(0.25, -0.2, 0)
	lamp.spot_range = 20
	lamp.spot_angle = 30
	lamp.light_energy = 3.0
	lamp.light_color = Color(1, 0.95, 0.85)
	head.add_child(lamp)
	beam = SpotLight3D.new()
	beam.position = Vector3(0.25, -0.2, 0)
	beam.spot_range = TORCH_RANGE + 4.0
	beam.spot_angle = TORCH_CONE_DEG
	beam.light_energy = 9.0
	beam.light_color = Color(0.95, 0.97, 1.0)
	beam.visible = false
	head.add_child(beam)
	tag = Label3D.new()
	tag.text = "Host" if id == 1 else "P%d" % (id % 1000)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 2.15
	tag.font_size = 40
	tag.pixel_size = 0.006
	tag.outline_size = 8
	add_child(tag)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	var cfg := SceneReplicationConfig.new()
	for path in [NodePath(".:position"), NodePath(".:rotation"), NodePath("Head:rotation")]:
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	cfg.add_property(NodePath(".:torch_on"))
	cfg.property_set_replication_mode(NodePath(".:torch_on"), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	sync.replication_config = cfg
	add_child(sync)
	set_multiplayer_authority(id)


var zipping := false
var zip_from := Vector3.ZERO
var zip_to := Vector3.ZERO
var zip_dur := 1.0
var zip_t := 0.0


## Starts riding a zipline: input is ignored until the ride is over.
func start_zip(a: Vector3, b: Vector3, dur: float) -> void:
	zip_from = a
	zip_to = b
	zip_dur = maxf(dur, 0.1)
	zip_t = 0.0
	zipping = true
	velocity = Vector3.ZERO


func _zip_step(delta: float) -> void:
	zip_t += delta
	var k := clampf(zip_t / zip_dur, 0.0, 1.0)
	global_position = Level.zip_pos(zip_from, zip_to, k)
	velocity = Vector3.ZERO
	if k >= 1.0:
		zipping = false


## One step of a flashlight battery. The owner and the host both run this, so they agree.
static func step_torch(on: bool, charge: float, dt: float) -> float:
	if on:
		return maxf(0.0, charge - dt)
	return minf(TORCH_SECONDS, charge + dt * TORCH_RECHARGE)


func toggle_torch() -> void:
	if torch_on:
		torch_on = false
	elif torch >= TORCH_MIN and not game.is_dead(peer_id):
		torch_on = true


func _process(delta: float) -> void:
	var alive := not game.is_dead(peer_id)
	beam.visible = torch_on and alive
	_sounds(delta, alive)
	if not is_multiplayer_authority():
		body_mesh.visible = alive
		visor.visible = alive
		tag.visible = alive
		if alive:   # walk from how far it moved since last frame (no extra network traffic)
			var d := global_position - _last_pos
			d.y = 0.0
			var raw := d.length() / maxf(delta, 0.001) if d.length() < 2.0 else 0.0   # a jump of 2 m is a teleport
			_spd = lerpf(_spd, raw, 1.0 - exp(-8.0 * delta))   # updates arrive in steps, so smooth them
			Crew.animate(rig, delta, _spd, game.held_spec_of(peer_id) != null)
	_last_pos = global_position


func _ready() -> void:
	var mine := is_multiplayer_authority()
	cam.current = mine
	body_mesh.visible = not mine
	visor.visible = not mine
	tag.visible = not mine


## A new day: back to camp with a full prod and empty hands.
func reset_for_day() -> void:
	zipping = false
	global_position = game.roof_spawn(peer_id)
	rotation.y = PI / 2.0
	head.rotation.x = 0.0
	velocity = Vector3.ZERO
	charges = max_charges()
	prod_cd = 0.0
	grabbing = ""
	torch = TORCH_SECONDS
	torch_on = false


func max_charges() -> int:
	return Shop.max_charges(game.upgrades)


func look_dir() -> Vector3:
	return -cam.global_basis.z


func get_hold_point() -> Vector3:
	return head.global_position - head.global_basis.z * 2.0


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority() or not game.in_game:
		return
	if game.cutscene:
		return   # the opening walk is playing (Esc or Space skip it, see Opening): the camera is not yours yet
	if game.sitting and event is InputEventMouseMotion:
		return   # seated: the camera is fixed on the table
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		rotate_y(-mm.relative.x * MOUSE_SENS)
		head.rotation.x = clampf(head.rotation.x - mm.relative.y * MOUSE_SENS, -1.45, 1.45)
	elif event.is_action_pressed("jump") and game.sitting and Level.restaurant.broadcast_active():
		game.request_skip_broadcast.rpc_id(1)
	elif event.is_action_pressed("menu"):
		if game.hud.table_menu_open:
			game.stand_up()
		elif game.hud.tv_open:
			game.close_tv()
		elif game.hud.shop_open:
			game.close_shop()
		elif game.hud.elevator_open:
			game.close_elevator()
		else:
			game.toggle_menu()
	elif event.is_action_pressed("shop"):
		if game.hud.shop_open:
			game.close_shop()
		else:
			game.toggle_tv()
	elif event.is_action_pressed("interact"):
		game.toggle_elevator()
	elif event.is_action_pressed("torch"):
		toggle_torch()
	elif event.is_action_pressed("bait"):
		game.request_bait.rpc_id(1)
	elif event.is_action_pressed("music"):
		game.hud.toast("Music off" if game.music.toggle_mute() else "Music on")
	elif event.is_action_pressed("prod"):
		if game.hud.shop_open or game.hud.elevator_open or game.hud.menu_open or game.hud.tv_open or game.hud.table_menu_open:
			return   # clicking the world shouldn't close a panel by accident
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			game.capture_mouse()
		else:
			try_prod()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	torch = step_torch(torch_on, torch, delta)
	if torch_on and (torch <= 0.0 or game.is_dead(peer_id)):
		torch_on = false   # the battery ran out
	if zipping:
		_zip_step(delta)
		return
	if game.sitting:
		velocity = Vector3.ZERO
		global_position = Restaurant.seat_pos(0, 0)   # seated: you don't move until you stand up
		return
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	var can_move := game.in_game and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not game.is_dead(peer_id) and not game.cutscene
	var input := Vector2.ZERO
	if can_move:
		input = Input.get_vector("left", "right", "fwd", "back")
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = JUMP_V
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var sprint_speed := SPRINT * Shop.sprint_mult(game.upgrades)
	var speed := (sprint_speed if can_move and Input.is_action_pressed("sprint") else WALK) * game.carry_speed_factor(peer_id)
	var k := minf(1.0, ACCEL * delta)
	velocity.x = lerpf(velocity.x, dir.x * speed, k)
	velocity.z = lerpf(velocity.z, dir.z * speed, k)
	velocity.x += knock.x
	velocity.z += knock.z
	knock = knock.move_toward(Vector3.ZERO, 18.0 * delta)
	move_and_slide()

	prod_cd = maxf(0.0, prod_cd - delta)
	if Level.floor_of(global_position.y) == 0 and charges < max_charges():
		recharge_t += delta
		if recharge_t >= RECHARGE_TIME:
			recharge_t = 0.0
			charges += 1
	if can_move:
		if Input.is_action_just_pressed("grab"):
			try_grab()
		elif Input.is_action_just_released("grab"):
			release()


func try_prod() -> void:
	if game.is_dead(peer_id):
		return
	if charges <= 0:
		game.hud.toast("Prod is empty - recharge it on the roof")
		return
	if prod_cd > 0.0:
		return
	charges -= 1
	prod_cd = PROD_COOLDOWN
	game.hud.zap()
	var t := look_target(PROD_RANGE, false)
	if t:
		game.request_stun.rpc_id(1, String(t.name))


func try_grab() -> void:
	if game.is_dead(peer_id):
		return
	var t := look_target(GRAB_RANGE)
	if t:
		grabbing = String(t.name)
		game.request_grab.rpc_id(1, grabbing, true)


func release() -> void:
	if grabbing != "":
		game.request_grab.rpc_id(1, grabbing, false)
		grabbing = ""


## What the crosshair is on: a raycast, plus a small cone of aim assist.
## carts_too = false skips carts (the prod aims past them).
func look_target(reach: float, carts_too := true) -> Specimen:
	var from := cam.global_position
	var fwd := -cam.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + fwd * reach)
	var skip: Array[RID] = [get_rid()]
	if not carts_too:
		for c in game.carts():
			skip.append(c.get_rid())
	q.exclude = skip
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and hit.collider is Specimen:
		return hit.collider
	var best: Specimen = null
	var best_ang := deg_to_rad(AIM_ASSIST_DEG)
	for s in game.specimens():
		if (s.is_cart and not carts_too) or s.hidden():   # no aim help onto a hidden Copycat: point at the right crate
			continue
		var to := s.global_position - from
		if to.length() > reach + 0.5:
			continue
		var ang := fwd.angle_to(to)
		if ang < best_ang:
			best_ang = ang
			best = s
	return best


func _sounds(delta: float, alive: bool) -> void:
	if torch_on != _snd_torch:
		_snd_torch = torch_on
		Sfx.play_at(self, "torch", head.global_position, 2.0, -4.0, 1.0 if torch_on else 0.85)
	var here := global_position
	if _step_from == Vector3.INF or not alive or delta <= 0.0:
		_step_from = here
		return
	var flat := Vector2(here.x - _step_from.x, here.z - _step_from.z).length()
	var rise := absf(here.y - _step_from.y)
	_step_from = here
	var speed := flat / delta
	if speed < 1.0 or speed > 12.0 or rise > flat + 0.05 or game.sitting:
		return   # standing still, on a zipline or stairs-teleport, falling, or seated
	_step_dist += flat
	var loud := speed > Specimen.LOUD_SPEED
	if _step_dist >= (STRIDE_SPRINT if loud else STRIDE):
		_step_dist = 0.0
		var mine := is_multiplayer_authority()
		var db := (2.0 if loud else -4.0) - (3.0 if mine else 0.0)
		Sfx.play_at(self, "step", here + Vector3(0, 0.1, 0), 6.0 if loud else 3.0, db)
