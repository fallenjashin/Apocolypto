class_name Sfx
extends RefCounted
## Sound effects from res://assets/sounds/ (all CC0, see Credits). Every peer plays its own
## copy, so most sounds come from state everyone already has (a door shutting, a mood change)
## and need no network message of their own.
##
## SOUNDS: name -> the files it picks from at random (so footsteps and voices don't repeat).

const DIR := "res://assets/sounds/"

const SOUNDS := {
	"step": ["step_1", "step_2", "step_3", "step_4"],
	"door_open": ["door_open"],
	"door_close": ["door_close"],
	"door_smash": ["door_smash"],
	"breaker_on": ["breaker_on"],
	"breaker_off": ["breaker_off"],
	"torch": ["torch_click"],
	"cart_rattle": ["cart_rattle"],
	"cart_strap": ["cart_strap"],
	"spark_buzz": ["spark_buzz"],
	"spark_zap": ["spark_zap"],
	"player_hit": ["player_hit"],
	"monster_hurt": ["monster_hurt"],
	"explosion": ["explosion"],
	"gas_pop": ["bloater_pop"],
	"gas_hiss": ["gas_hiss"],
	"blink": ["glimmer_blink"],
	"copycat_reveal": ["copycat_reveal"],
	"copycat_bite": ["copycat_bite"],
	"burrow_dig": ["burrow_dig_1", "burrow_dig_2"],
	"burrow_erupt": ["burrow_erupt"],
	# Voices: what each species sounds like now and then while awake, and when it turns on you.
	"skitter_idle": ["skitter_1", "skitter_2"],
	"skitter_hurt": ["skitter_hurt"],
	"brute_idle": ["brute_1", "brute_2"],
	"brute_angry": ["brute_roar"],
	"glimmer_idle": ["glimmer_1"],
	"sparker_idle": ["spark_buzz"],
	"bloater_idle": ["bloater_1", "bloater_2"],
	"copycat_idle": ["copycat_1"],
	"burrower_idle": ["burrower_1"],
	"stalker_idle": ["stalker_breath"],
	"stalker_angry": ["stalker_hunt", "stalker_1", "stalker_2"],
}

## How each species sounds: its idle voice, how often (seconds, min and max), how far it
## carries (unit_size in metres), and what it shouts when it turns hostile (or "").
const VOICES := {
	"skitter": {"idle": "skitter_idle", "every": [3.0, 7.0], "unit": 3.0, "angry": "", "hurt": "skitter_hurt"},
	"brute": {"idle": "brute_idle", "every": [5.0, 10.0], "unit": 6.0, "angry": "brute_angry", "hurt": "monster_hurt"},
	"glimmer": {"idle": "glimmer_idle", "every": [6.0, 12.0], "unit": 3.0, "angry": "", "hurt": "monster_hurt"},
	"sparker": {"idle": "sparker_idle", "every": [1.0, 1.0], "unit": 4.0, "angry": "", "hurt": "monster_hurt"},
	"bloater": {"idle": "bloater_idle", "every": [4.0, 8.0], "unit": 4.0, "angry": "", "hurt": "monster_hurt"},
	"copycat": {"idle": "copycat_idle", "every": [4.0, 8.0], "unit": 3.0, "angry": "", "hurt": "monster_hurt"},
	"burrower": {"idle": "burrower_idle", "every": [3.0, 6.0], "unit": 5.0, "angry": "", "hurt": "monster_hurt"},
	"stalker": {"idle": "stalker_idle", "every": [4.0, 9.0], "unit": 4.0, "angry": "stalker_angry", "hurt": "monster_hurt"},
}

static var _cache := {}
static var played := 0   # sounds started since launch (the selftest checks sounds really fire)
static var last := ""    # name of the last sound started
static var counts := {}  # name -> how many times it has started (for the selftest)


static func stream(sound: String) -> AudioStream:
	var files: Array = SOUNDS.get(sound, [])
	if files.is_empty():
		return null
	var f: String = files[randi() % files.size()]
	if not _cache.has(f):
		_cache[f] = load(DIR + f + ".ogg")
	return _cache[f]


## Plays a sound once at a spot in the world. unit is how many metres away it is still at full
## volume; it fades after that and isn't played at all past unit * 8.
static func play_at(parent: Node, sound: String, pos: Vector3, unit := 5.0, db := 0.0, pitch := 1.0) -> AudioStreamPlayer3D:
	var s := stream(sound)
	if s == null or parent == null or not parent.is_inside_tree():
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.unit_size = unit
	p.max_distance = unit * 8.0
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	p.attenuation_filter_cutoff_hz = 6000.0   # a little muffled far away
	var home: Node = parent.get_tree().current_scene
	if home == null:
		home = parent
	home.add_child(p)   # not on the parent, so it keeps playing if the parent is freed
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()
	played += 1
	last = sound
	counts[sound] = int(counts.get(sound, 0)) + 1
	return p


static func clear() -> void:
	_cache.clear()


## Files a SOUNDS entry names that aren't in res://assets/sounds/. Must stay empty.
static func missing() -> Array[String]:
	var out: Array[String] = []
	for k in SOUNDS:
		for f in SOUNDS[k]:
			if not ResourceLoader.exists(DIR + String(f) + ".ogg"):
				out.append(String(f))
	for sp in VOICES:
		for key in ["idle", "angry", "hurt"]:
			var n := String(VOICES[sp][key])
			if n != "" and not SOUNDS.has(n):
				out.append(sp + "." + key)
	return out
