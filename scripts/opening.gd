class_name Opening
extends Node
## The first seconds of a new run, played on the host's machine: you step out of the elevator
## onto the restaurant roof, look across the tables and see your wife waving at you from hers.
## Only then do you get the controls. The day has NOT started: the asteroid only comes once
## you sit down with her (press E at her table).
##
## Press Space or Esc to skip it.

const HOLD := 0.8          # standing in the elevator before the walk
const WALK := 4.4          # seconds to walk out
const TURN := 1.8          # then the camera turns to find your wife
const LOOK := 1.8          # and watches her wave before handing over control
const EXIT_X := 9.6        # how far out into the roof you walk
const HEAD_Y := 1.6

var game: Game
var t := 0.0
var started := false
var start_pos := Vector3.ZERO
var waving := false
var done := false


func setup(g: Game) -> void:
	game = g
	name = "Opening"


func _ready() -> void:
	game.cutscene = true


func _process(delta: float) -> void:
	advance(delta)


func _unhandled_input(event: InputEvent) -> void:
	if (event.is_action_pressed("jump") or event.is_action_pressed("menu")) and not done:
		skip()
		get_viewport().set_input_as_handled()


func _wife_yaw(p: Player) -> float:
	var d := Level.restaurant.wife_pos() - p.cam.global_position
	return atan2(-d.x, -d.z)


func _wife_pitch(p: Player) -> float:
	var d := Level.restaurant.wife_pos() - p.cam.global_position
	return atan2(d.y, Vector2(d.x, d.z).length())


## Moves the cutscene forward by `dt`. Split out so tests can fast-forward it.
func advance(dt: float) -> void:
	if done:
		return
	var p := game.local_player()
	if p == null:
		return
	if not started:
		started = true
		start_pos = p.global_position
	t += dt
	var walk_k := clampf((t - HOLD) / WALK, 0.0, 1.0)
	var moving := t > HOLD and walk_k < 1.0
	var x := lerpf(start_pos.x, EXIT_X, smoothstep(0.0, 1.0, walk_k))
	p.global_position = Vector3(x, start_pos.y, start_pos.z)
	p.velocity = Vector3.ZERO
	# A little head bob while walking.
	p.head.position.y = HEAD_Y + (sin(t * 9.0) * 0.04 if moving else 0.0)
	var turn_k := clampf((t - HOLD - WALK + 0.4) / TURN, 0.0, 1.0)
	p.rotation.y = lerp_angle(PI / 2.0, _wife_yaw(p), smoothstep(0.0, 1.0, turn_k))
	p.head.rotation.x = lerpf(0.0, _wife_pitch(p), smoothstep(0.0, 1.0, turn_k))
	if not waving and t >= HOLD + WALK - 1.4:
		waving = true
		Level.restaurant.wife_wave(true)
	if t >= HOLD + WALK - 0.4 + TURN + LOOK:
		finish()


func skip() -> void:
	var p := game.local_player()
	if p != null:
		if not started:
			start_pos = p.global_position
		t = HOLD + WALK + TURN + LOOK
		started = true
		advance(0.0)
	else:
		finish()


func finish() -> void:
	if done:
		return
	done = true
	var p := game.local_player()
	if p != null:
		p.head.position.y = HEAD_Y
	if not waving:
		Level.restaurant.wife_wave(true)
	game.cutscene = false
	game.hud.toast("Your wife is waving at you. Walk over to her table and press E when you're ready.")
	queue_free()
