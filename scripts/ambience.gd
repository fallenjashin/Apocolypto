class_name Ambience
extends Node
## Background sound for the floor you're on: a quiet bed for each building (the office's
## ventilation, the hospital's fluorescent hum, the mall's big empty air, the water running
## through the amusement park's rides), machines you can hear in the rooms that have them
## (boiler rooms, server rooms, the morgue's cold store, arcades, the park's control room),
## dripping taps in the restrooms, and now and then a pipe knocking somewhere in the walls.
##
## Cut the breaker and the machines and the hum die away, leaving only a low rumble and the
## water, so you can hear the power is off. Everything is worked out on each computer from
## things it already knows (which floor exists, whether the power is on, where you are), so
## it adds no network traffic. All the clips are CC0 (see Credits).

const DIR := "res://assets/sounds/ambient/"
## The bed for each site (0 office tower, 1 hospital, 2 mall, 3 amusement park).
const BEDS := ["office_vent", "hospital_hum", "mall_air", "park_water"]
## The beds that are water, not machines: they keep running when the power is cut.
const WET := ["park_water"]
const DARK := "dark_rumble"
## Room kind -> the loop you hear inside and near it, and whether it needs power.
const ROOMS := {
	"boiler": ["boiler", true],
	"server_room": ["motor", true],
	"morgue": ["motor", true],
	"food_court": ["motor", true],
	"arcade": ["arcade", true],
	"control_room": ["arcade", true],
	"funhouse": ["arcade", true],
	"bumper_cars": ["arcade", true],
	"haunted_house": ["motor", true],
	"restroom_m": ["tap_drip", false],
	"restroom_w": ["tap_drip", false],
}
const ONE_SHOTS := ["pipe_knock_1", "pipe_knock_2", "vent_gust"]
const BED_DB := -20.0
const ROOM_DB := -8.0
const ROOM_REACH := 13.0      # metres: past this a room's machine can't be heard at all
const MAX_ROOMS := 10         # at most this many room loops on a floor (nearest the elevator first)
const FADE := 1.5             # seconds to fade a bed in or out
const SHOT_GAP := Vector2(18.0, 40.0)   # seconds between distant knocks
const SILENT := -60.0

var game: Node
## What it's doing now (read by the selftest).
var bed := ""                  # the bed playing now ("" = none)
var rooms: Array = []          # [{player, sound, needs_power}] on the current floor
var shots := 0                 # how many distant knocks have played

var _a: AudioStreamPlayer
var _b: AudioStreamPlayer
var _floor_root: Node = null
var _power := true
var _tick := 0.0
var _next_shot := 0.0
var _streams := {}


static func path(sound: String) -> String:
	return DIR + sound + ".ogg"


func _ready() -> void:
	_a = _bed_player("BedA")
	_b = _bed_player("BedB")
	_next_shot = randf_range(SHOT_GAP.x, SHOT_GAP.y)


func _bed_player(n: String) -> AudioStreamPlayer:
	var ap := AudioStreamPlayer.new()
	ap.name = n
	ap.volume_db = SILENT
	add_child(ap)
	return ap


func _exit_tree() -> void:
	_streams.clear()


## The clip for `sound`, loaded once and set to loop when it's a loop.
func stream(sound: String) -> AudioStreamOggVorbis:
	if not _streams.has(sound):
		var st := load(path(sound)) as AudioStreamOggVorbis
		if st != null and not ONE_SHOTS.has(sound):
			st.loop = true
		_streams[sound] = st
	return _streams[sound]


## The bed that should play for the local player right now ("" when not on a floor).
func want_bed() -> String:
	var floor_idx: int = game.active_floor
	var p: Node3D = game.local_player()
	if floor_idx < 0 or p == null or Level.floor_of(p.global_position.y) != 1:
		return ""
	var site: int = Floors.LIST[floor_idx].site
	var b: String = BEDS[clampi(site, 0, BEDS.size() - 1)]
	return b if game.power or WET.has(b) else DARK


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	var step := 0.25 - _tick
	_tick = 0.25
	update(step)


## One step (called four times a second, and by the selftest).
func update(step: float) -> void:
	var root: Node = game.floor_info.get("root") if game.floor_info.has("root") else null
	if root != _floor_root:
		_floor_root = root
		_build_rooms()
	if bool(game.power) != _power:
		_power = game.power
		_apply_power()
	var want := want_bed()
	if want != bed:
		_switch_bed(want)
	var k := clampf(step / FADE, 0.0, 1.0)
	_a.volume_db = lerpf(_a.volume_db, BED_DB if bed != "" else SILENT, k * 3.0)
	_b.volume_db = lerpf(_b.volume_db, SILENT, k * 3.0)
	if _b.playing and _b.volume_db < SILENT + 1.0:
		_b.stop()
	if bed != "":
		_next_shot -= step
		if _next_shot <= 0.0:
			_next_shot = randf_range(SHOT_GAP.x, SHOT_GAP.y)
			distant_knock()


func _switch_bed(want: String) -> void:
	# The old bed fades out on B while the new one fades in on A.
	var old := _a
	_a = _b
	_b = old
	bed = want
	if want == "":
		return
	_a.stream = stream(want)
	_a.volume_db = SILENT
	_a.play(randf() * maxf(0.0, _a.stream.get_length() - 0.1))


## A pipe knocking or a vent gusting somewhere in the walls, 12 to 22 m away.
func distant_knock() -> void:
	var p: Node3D = game.local_player()
	if p == null or game.floor_info.is_empty():
		return
	var ang := randf() * TAU
	var at := p.global_position + Vector3(cos(ang), 1.2, sin(ang)) * randf_range(12.0, 22.0)
	var ap := AudioStreamPlayer3D.new()
	ap.stream = stream(ONE_SHOTS[randi() % ONE_SHOTS.size()])
	ap.unit_size = 6.0
	ap.max_distance = 40.0
	ap.volume_db = -4.0
	ap.pitch_scale = randf_range(0.7, 0.9)
	ap.attenuation_filter_cutoff_hz = 2500.0
	(game.floor_info.root as Node).add_child(ap)
	ap.global_position = at
	ap.finished.connect(ap.queue_free)
	ap.play()
	shots += 1


## Puts a looping player in the rooms that make a noise, on the floor that was just built.
func _build_rooms() -> void:
	rooms.clear()
	if _floor_root == null or not game.floor_info.has("maze"):
		return
	var plan: Dictionary = game.floor_info.maze
	var found := []
	var centres := room_centres(plan)
	for r in plan.rooms.size():
		var kind: String = plan.rooms[r].kind
		if ROOMS.has(kind) and centres.has(r):
			found.append([r, kind, centres[r]])
	# Keep the nearest ones to the elevator, so a huge floor doesn't stack up dozens of loops.
	found.sort_custom(func(x, y): return (x[2] as Vector3).length_squared() < (y[2] as Vector3).length_squared())
	for i in mini(found.size(), MAX_ROOMS):
		var spec: Array = ROOMS[found[i][1]]
		var ap := AudioStreamPlayer3D.new()
		ap.name = "RoomSound%d" % i
		ap.stream = stream(spec[0])
		ap.unit_size = 4.0
		ap.max_distance = ROOM_REACH
		ap.volume_db = ROOM_DB
		ap.attenuation_filter_cutoff_hz = 4000.0
		_floor_root.add_child(ap)
		ap.global_position = found[i][2]
		ap.play(randf() * maxf(0.0, ap.stream.get_length() - 0.1))
		rooms.append({"player": ap, "sound": spec[0], "needs_power": spec[1], "kind": found[i][1]})
	_power = true
	_apply_power()


## Machines stop when the breaker is off and start again when it's back on. Water keeps going.
func _apply_power() -> void:
	for r in rooms:
		var ap: AudioStreamPlayer3D = r.player
		if not is_instance_valid(ap) or not bool(r.needs_power):
			continue
		ap.stream_paused = not _power


## Where each room's middle is, in world space: room index -> Vector3 (at head height).
static func room_centres(plan: Dictionary) -> Dictionary:
	var sum := {}
	var cnt := {}
	var sw: int = int(plan.w) * FloorPlan.SUB
	var sh: int = int(plan.h) * FloorPlan.SUB
	var tile := Floors.CELL / FloorPlan.SUB
	for sy in sh:
		for sx in sw:
			var r := FloorPlan.region_at(plan, sx, sy)
			if r < 0:
				continue
			sum[r] = sum.get(r, Vector2.ZERO) + Vector2((sx + 0.5) * tile, (sy + 0.5) * tile)
			cnt[r] = cnt.get(r, 0) + 1
	var out := {}
	for r in sum:
		var c: Vector2 = sum[r] / float(cnt[r])
		out[r] = Vector3(c.x, Floors.EXP_Y + 1.4, c.y)
	return out
