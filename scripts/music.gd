class_name Music
extends Node
## Quiet music under the background sound. One calm piece at home (the restaurant camp,
## the menus, dinner), a sparse, empty piece while you search a floor, and a tense,
## pulsing piece when it gets dangerous: late in the day as midnight closes in, or when
## the floor's power is cut and you're in the dark. Pieces crossfade into each other.
##
## Like the background sound, it's worked out on each computer from what it already knows,
## so it adds no network traffic. The music plays on its own "Music" bus so it can be turned
## down or muted without touching anything else. All three pieces are CC0 (see Credits).

const DIR := "res://assets/music/"
const HOME := "home_contemplation"
const FLOOR := "floor_empty_city"
const DANGER := "danger_i_saw_it"
## Past this much of the day (0 dawn, 1 midnight) the floors turn tense: about 9 PM.
const LATE := 0.83
const MUSIC_DB := -14.0
const FADE := 3.0             # seconds for one piece to fade into the next
const SILENT := -60.0
const BUS := "Music"

var game: Node
var track := ""                # the piece playing now ("" = none, read by the selftest)

var _a: AudioStreamPlayer
var _b: AudioStreamPlayer
var _tick := 0.0
var _streams := {}


static func path(piece: String) -> String:
	return DIR + piece + ".ogg"


## The bus the music plays on, made the first time it's needed.
static func bus_index() -> int:
	var i := AudioServer.get_bus_index(BUS)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, "Master")
	return i


func _ready() -> void:
	bus_index()
	_a = _player("MusicA")
	_b = _player("MusicB")


func _player(n: String) -> AudioStreamPlayer:
	var ap := AudioStreamPlayer.new()
	ap.name = n
	ap.bus = BUS
	ap.volume_db = SILENT
	add_child(ap)
	return ap


func _exit_tree() -> void:
	_streams.clear()


func stream(piece: String) -> AudioStreamOggVorbis:
	if not _streams.has(piece):
		var st := load(path(piece)) as AudioStreamOggVorbis
		if st != null:
			st.loop = true
		_streams[piece] = st
	return _streams[piece]


## The piece that should play for the local player right now.
func want_track() -> String:
	if not game.in_game:
		return HOME
	var p: Node3D = game.local_player()
	var on_floor: bool = game.active_floor >= 0 and p != null and Level.floor_of(p.global_position.y) == 1
	if not on_floor:
		return HOME
	if not game.power or game.day_progress() >= LATE:
		return DANGER
	return FLOOR


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	var step := 0.25 - _tick
	_tick = 0.25
	update(step)


## One step (four times a second, and from the selftest).
func update(step: float) -> void:
	var want := want_track()
	if want != track:
		_switch(want)
	var k := clampf(step / FADE, 0.0, 1.0) * 3.0
	_a.volume_db = lerpf(_a.volume_db, MUSIC_DB if track != "" else SILENT, k)
	_b.volume_db = lerpf(_b.volume_db, SILENT, k)
	if _b.playing and _b.volume_db < SILENT + 1.0:
		_b.stop()


func _switch(want: String) -> void:
	var old := _a
	_a = _b
	_b = old
	track = want
	if want == "":
		return
	var st := stream(want)
	if st == null:
		return
	_a.stream = st
	_a.volume_db = SILENT
	_a.play()


## Is the piece for this moment actually playing (selftest)?
func playing() -> bool:
	return _a.playing and _a.stream == stream(track)


## Mutes or unmutes the music (M key).
func toggle_mute() -> bool:
	var i := bus_index()
	AudioServer.set_bus_mute(i, not AudioServer.is_bus_mute(i))
	return AudioServer.is_bus_mute(i)
