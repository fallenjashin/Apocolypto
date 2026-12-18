class_name Game
extends Node3D
## Game root: networking, spawning, the specimen ledger, and the test modes.
##
## Loot-as-data rule: a specimen is a physics object only while it's out in the
## building. Once it reaches the pen it is deleted and becomes a ledger entry
## (credits + count). Nothing piles up, nothing desyncs, nothing lags.

const PORT := 7777
const MAX_PLAYERS := 4
const RESPAWN_DELAY := 20.0

# The run never ends on its own: the crew survives as many days as it can. Each day you must earn
# that day's quota before the clock runs out, and the quota keeps climbing, so later days push the
# crew down to the deeper floors and the far sites where the dangerous, valuable specimens live.
# Days survived is the team's score. Surplus earnings stay in the bank (to be spent in the store).
const FIRST_QUOTAS := [300, 500, 750, 1000]
const QUOTA_GROWTH := 1.25   # after the first days, each day's quota is this times the day before
const QUOTA_STEP := 50       # quotas are rounded to a multiple of this
const RECORD_PATH := "user://record.cfg"   # this computer's best run, in days survived
const DAY_SECONDS := 600.0   # one day, dawn (6 AM) to midnight, in real seconds
const MAX_HP := 100.0
const DEATH_CUT := 0.20          # each death costs this share of the bank at the end of the day
const ROOF_HEAL := 8.0           # health per second while on the roof
const CAB_HEAL := 4.0            # ...and while shut in an elevator
const DOOR_FORCE_SECONDS := 6.0  # a hunter pounding on closed doors this long tears them open
const DOOR_LOCK_SECONDS := 5.0   # after that the doors are jammed open for this long
const STALKER_INTERVAL := 4.0
const BAIT_TIME := 60.0           # Food Bait lies on the floor this long before it's no good
const BAIT_RANGE := 25.0          # a Burrower smells it this far away
const GAS_RADIUS := 4.0          # a popped Bloater's gas cloud...
const GAS_TIME := 6.0            # ...lasts this long...
const GAS_DPS := 6.0             # ...hurts people inside this much a second...
const GAS_STUN := 6.0            # ...and knocks out hunters caught in the burst (and keeps them out while inside)
const CARTS_MAX := 4             # carts in the world at once (each floor you open parks two by its elevator)
const ROOM_DOOR_REACH := 2.0     # how close you stand to a room door to open or close it with E
const ROOM_DOOR_CLEAR := 0.9     # a door won't close on anything closer than this to its middle
const ROOM_DOOR_FORCE := 3.0     # a hunter pounding on a closed room door this long smashes it open
const BREAKER_REACH := 1.8
const DARK_HUNT_RANGE := 8.0     # with the power cut, a Stalker only finds you this close...
const LIT_HUNT_RANGE := 30.0     # ...unless your flashlight is on
const SPAWN_JITTER := 0.75      # specimens appear up to this far from a cell's centre (furniture stays further out)
const STAIR_SPREAD := 0.9       # how far from the stairwell's centre people and cargo arrive
const BRIEFING_SECONDS := 6.0
const FIRST_BRIEFING_SECONDS := 24.0   # day 1 waits for the asteroid, the panic and the helicopter drops
const SUMMARY_SECONDS := 12.0
## DINNER comes before everything else: the quiet evening on the roof. The day clock is not running
## and nothing can happen until somebody sits down with the wife (see request_begin_evening).
enum Phase { BRIEFING, PLAYING, SUMMARY, LOST, DINNER }

var players_root: Node3D
var specimens_root: Node3D
var player_spawner: MultiplayerSpawner
var specimen_spawner: MultiplayerSpawner
var hud: Hud
var ambience: Ambience   # background sound for the floor you're on
var music: Music         # quiet music: home, searching a floor, danger
var in_game := false
var credits := 0          # the bank: spendable
var earned_today := 0     # counts toward today's quota
var delivered := 0
var day := 1
var phase := Phase.BRIEFING
var phase_t := 0.0        # seconds left in a BRIEFING or SUMMARY
var time_left := 0.0      # seconds left on the day's clock
var clock_sync_t := 0.0
var upgrades := {}        # store upgrades, crew-wide: {"battery": 1, ...}
var daylight_bought := 0  # Floodlights bought today
var next_spec_id := 0
var respawn_queue: Array = []   # [[seconds_left, species], ...] (server only)
var world_node: Node3D
var active_floor := -1        # which expedition floor exists right now (-1 = none)
var floor_seed := 0
var floor_info := {}          # what Floors.build returned for the active floor
var floor_runs := 0           # how many floors have been opened (makes each maze different)
var doors := [false, false, false, false, false]   # elevator doors closed? See Level.door_slot
var hp := {}                  # peer id -> health. The host is the truth; others get copies
var dead := {}                # peer id -> true once killed (until the next day)
var deaths_today := 0         # host only
var torch_charge := {}        # host only: peer id -> flashlight battery, counted here so a client can't fake it
var best_days := 0            # this computer's record (days survived), loaded from RECORD_PATH
var new_record := false       # the run that just ended beat best_days
var run_noted := false        # the end of this run has been counted toward the record
var bait_bought := 0      # Food Bait bought today
var bait_left := 0        # Food Bait the crew is carrying (shared, like the bank)
var baits: Array = []     # [[id, position, seconds_left], ...] bait lying on the floor (host decides, synced in run state)
var next_bait_id := 0
var bait_nodes := {}      # every machine: bait id -> its mesh
var gas: Array = []           # host only: [[position, seconds_left], ...] popped Bloaters' clouds
var zipping := {}             # host only: peer id -> seconds left on its zipline ride
var door_lock := 0.0          # host only
var door_bash := 0.0          # host only
var room_doors := PackedByteArray()   # the active floor's room doors: 1 = closed (host decides, everyone copies)
var room_bash := {}           # host only: door index -> seconds a hunter has been pounding on it
var power := true             # the active floor's lights (the breaker box)
var stalker_t := 0.0          # host only
var lost_reason := ""         # why the run ended (shown on the loss screen)
var day_note := ""            # extra line for the day summary (deaths and the bank cut)
var test_mode := ""
var cutscene := false         # the opening walk is playing: this player can't move or look
var sitting := false          # this player is seated at the table (menu, then the broadcast)
var seen := {}                # species the crew has made contact with: {"brute": true}
var tv_table := -1         # which dinner table the military TV (alien list and store) lands on
var test_failures := 0


func _exit_tree() -> void:
	Sfx.clear()   # let go of the loaded sounds and shared meshes so quitting leaves nothing behind
	Creatures.clear()


func _ready() -> void:
	_setup_input()
	Level.build(self)
	world_node = get_node("World")
	players_root = Node3D.new()
	players_root.name = "Players"
	add_child(players_root)
	specimens_root = Node3D.new()
	specimens_root.name = "Specimens"
	add_child(specimens_root)
	player_spawner = _make_spawner("PlayerSpawner", "../Players", _spawn_player_node)
	specimen_spawner = _make_spawner("SpecimenSpawner", "../Specimens", _spawn_specimen_node)
	hud = Hud.new()
	hud.name = "Hud"
	hud.game = self
	add_child(hud)
	ambience = Ambience.new()
	ambience.name = "Ambience"
	ambience.game = self
	add_child(ambience)
	music = Music.new()
	music.name = "Music"
	music.game = self
	add_child(music)
	hud.host_pressed.connect(host)
	hud.join_pressed.connect(join)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_start_game)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	hud.run_changed("")
	var args := OS.get_cmdline_user_args()
	for a in ["--autotest-host", "--autotest-join", "--selftest", "--shot", "--shot-hud", "--shot-dinner", "--shot-floors", "--shot-monsters", "--shot-props"]:
		if a in args:
			test_mode = a
	if test_mode == "":
		_load_record()   # tests always start from a blank record
	match test_mode:
		"--autotest-host": _autotest_host()
		"--autotest-join": _autotest_join()
		"--selftest": _selftest()
		"--shot": _shot()
		"--shot-hud": _shot_hud()
		"--shot-dinner": _shot_dinner()
		"--shot-floors": _shot_floors()
		"--shot-monsters": _shot_monsters()
		"--shot-props": _shot_props()


func _make_spawner(n: String, path: String, fn: Callable) -> MultiplayerSpawner:
	var s := MultiplayerSpawner.new()
	s.name = n
	add_child(s)
	s.spawn_path = NodePath(path)
	s.spawn_function = fn
	return s


func _setup_input() -> void:
	var keys := {"fwd": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D,
		"jump": KEY_SPACE, "sprint": KEY_SHIFT, "menu": KEY_ESCAPE,
		"shop": KEY_B, "interact": KEY_E, "torch": KEY_F, "bait": KEY_G, "music": KEY_M}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var ev := InputEventKey.new()
			ev.physical_keycode = keys[action]
			InputMap.action_add_event(action, ev)
	if not InputMap.has_action("prod"):
		InputMap.add_action("prod")
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("prod", mb)
	if not InputMap.has_action("grab"):
		InputMap.add_action("grab")
		var rb := InputEventMouseButton.new()
		rb.button_index = MOUSE_BUTTON_RIGHT
		InputMap.action_add_event("grab", rb)


# --- Networking --------------------------------------------------------------

func host() -> void:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, MAX_PLAYERS)
	if err != OK:
		hud.status("Could not host on port %d (%s)" % [PORT, error_string(err)])
		return
	multiplayer.multiplayer_peer = peer
	_start_game()
	if test_mode == "" or test_mode == "--shot-dinner":
		start_dinner()   # roof_spawn needs the DINNER phase: you start inside the elevator
		player_spawner.spawn([1])
		play_opening()
	else:
		player_spawner.spawn([1])
		new_run(FIRST_BRIEFING_SECONDS)


func join(ip: String) -> void:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip if ip != "" else "127.0.0.1", PORT)
	if err != OK:
		hud.status("Could not start client (%s)" % error_string(err))
		return
	multiplayer.multiplayer_peer = peer
	hud.status("Connecting to %s..." % ip)


func _start_game() -> void:
	in_game = true
	hud.show_game()
	capture_mouse()
	if test_mode == "--shot":
		play_intro()


func play_opening() -> Opening:
	var o := Opening.new()
	o.setup(self)
	add_child(o)
	return o


func play_intro() -> Intro:
	var intro := Intro.new()
	intro.setup(self)
	add_child(intro)
	return intro


func capture_mouse() -> void:
	if DisplayServer.get_name() != "headless" and test_mode == "":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server():
		player_spawner.spawn([id])
		set_run_state.rpc_id(id, _state_dict(), "You joined the crew.")


func _on_peer_disconnected(id: int) -> void:
	if multiplayer.is_server():
		var p := get_player(id)
		if p:
			p.queue_free()


func _on_connection_failed() -> void:
	multiplayer.multiplayer_peer = null
	hud.status("Could not connect. Is the host running and is port %d open?" % PORT)


func _on_server_disconnected() -> void:
	multiplayer.multiplayer_peer = null
	get_tree().reload_current_scene.call_deferred()


# --- Spawning ----------------------------------------------------------------

func _spawn_player_node(data: Variant) -> Node:
	var id: int = data[0]
	var p := Player.new()
	p.setup(id, self)
	p.position = roof_spawn(id)
	p.rotation.y = PI / 2.0   # facing west: out of the elevator, toward the middle of the roof
	return p


## Where you appear on the home roof. At dinner you start inside the elevator (the opening walks you
## out); on later days you appear just outside its door.
func roof_spawn(id: int) -> Vector3:
	var z := (float(id % 4) - 1.5) * 0.9
	if phase == Phase.DINNER:
		return Vector3(Level.ROOF_CAB_FRONT.x + 2.2, 0.2, z)
	return Vector3(Level.ROOF_CAB_FRONT.x - 2.2, 0.2, z * 1.5)


func _spawn_specimen_node(data: Variant) -> Node:
	var s := Specimen.new()
	s.setup(data[0], data[1], data[2], self, int(data[3]) if data.size() > 3 else 0)
	return s


## Server only. Puts one specimen on the active floor, on a random open cell away from
## the crew. Does nothing when no floor is open.
func spawn_specimen(sp: String, min_player_dist := 12.0, avoid := Specimen.NO_PLAN) -> void:
	if active_floor < 0 or floor_info.is_empty():
		return
	# First the cells far enough from every player and from where the crew is about to arrive
	# (the stairwell). The margin covers the jitter below, so a spawn can't drift back inside.
	var margin := SPAWN_JITTER * 1.5
	var ok: Array = []
	for c in floor_info.cells:
		var good := true
		for pl in players_root.get_children():
			if (pl as Node3D).global_position.distance_to(c) < min_player_dist + margin:
				good = false
		if is_finite(avoid.x) and avoid.distance_to(c) < min_player_dist + margin:
			good = false
		if good:
			ok.append(c)
	if ok.is_empty():
		ok = floor_info.cells   # a tiny floor packed with people: anywhere will have to do
	var pos: Vector3 = ok.pick_random()
	for attempt in 12:   # then try not to stack two specimens on one spot
		var clear := true
		for s in specimens():
			if s.global_position.distance_to(pos) < 2.0:
				clear = false
		if clear:
			break
		pos = ok.pick_random()
	pos += Vector3(randf_range(-SPAWN_JITTER, SPAWN_JITTER), 0.0, randf_range(-SPAWN_JITTER, SPAWN_JITTER))
	next_spec_id += 1
	specimen_spawner.spawn(["S%d" % next_spec_id, sp, pos])


# --- The elevator and the floors ---------------------------------------------

func cab_of(pos: Vector3) -> int:
	for s in Level.roof_cabs.size():
		if Floors.in_zone(Level.roof_cabs[s], pos):
			return Level.door_slot(s)
	if Floors.in_zone(floor_info.get("cab", {}), pos):
		return 1
	return -1


## The site whose floors are open (0 when none is).
func active_site() -> int:
	return Floors.site_of(active_floor)


func players_on_floor() -> int:
	var n := 0
	for c in players_root.get_children():
		if Level.floor_of((c as Node3D).global_position.y) != 0:
			n += 1
	return n


func location_name(p: Player) -> String:
	if Level.floor_of(p.global_position.y) == 0 or active_floor < 0:
		var s := Level.site_of(p.global_position)
		return Level.SITES[maxi(s, 0)].roof
	var prefix: String = "" if active_site() == 0 else Level.SITES[active_site()].name.to_upper() + " · "
	return "%sFLOOR %d" % [prefix, int(Floors.LIST[active_floor].number)]


## Why `p` can't ride to `target` (-1 = the roof, 0.. = a floor) right now. "" means they can.
func travel_problem(p: Player, target: int) -> String:
	if phase != Phase.PLAYING:
		return "The elevator only runs while the day's clock is running."
	var where := cab_of(p.global_position)
	if where < 0:
		return "Stand inside the elevator first."
	if where != 1:
		var here := Level.site_of_slot(where)
		if target < 0 or target >= Floors.LIST.size():
			return "Pick a floor."
		if Floors.site_of(target) != here:
			return "This elevator only serves %s." % Level.SITES[here].name
		if active_floor >= 0 and active_floor != target and players_on_floor() > 0:
			return "The crew is down on floor %d. The elevator serves one floor at a time." % int(Floors.LIST[active_floor].number)
	elif target != -1:
		return "From a floor, the elevator only goes up to the roof."
	return ""


@rpc("any_peer", "call_local", "reliable")
func request_travel(target: int) -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	var p := get_player(id)
	if p == null or is_dead(id):
		return
	var problem := travel_problem(p, target)
	if problem != "":
		notify.rpc_id(id, problem)
		return
	_travel(p, target)


## Server only. Rides everyone standing in the cab to the other end, plus any
## specimens in there with them (that is how you bring loot up).
func _travel(p: Player, target: int) -> void:
	var from_where := cab_of(p.global_position)
	var from_cab: Dictionary = Level.roof_cabs[Level.site_of_slot(from_where)] if from_where != 1 else floor_info.cab
	var up_site := active_site()
	var riders: Array[Player] = []
	for c in players_root.get_children():
		if Floors.in_zone(from_cab, (c as Node3D).global_position) and not is_dead((c as Player).peer_id):
			riders.append(c as Player)
	var cargo: Array[Specimen] = []
	for s in specimens():
		if Floors.in_zone(from_cab, s.global_position):
			cargo.append(s)
	if target >= 0 and active_floor != target:
		if active_floor >= 0:
			_deactivate_floor()
		_activate_floor(target)
	var to_cab: Dictionary = Level.roof_cabs[up_site] if target < 0 else floor_info.cab
	var src: Vector3 = from_cab.zone_c
	var dst: Vector3 = to_cab.zone_c
	for r in riders:
		var spot := dst + (r.global_position - src)
		spot.y = dst.y - 1.0 + 0.05
		teleport_player.rpc(r.peer_id, spot)
	for s in cargo:
		s.global_position = dst + (s.global_position - src)
		s.linear_velocity = Vector3.ZERO
	if target < 0 and players_on_floor() == 0:
		_deactivate_floor()
	if target >= 0:
		_broadcast("The crew rides down to floor %d." % int(Floors.LIST[target].number))
	else:
		_broadcast("The crew rides up to the roof." if up_site == 0 else "The crew rides up to the %s roof." % Level.SITES[up_site].name)


# --- The stairwell -------------------------------------------------------------
# Every floor has a stairwell. It goes one floor up or down in the same building, or up to the
# roof from the top floor. Only one floor exists at a time, so going to another floor takes
# the whole crew on this floor: everyone has to be in the stairwell. Anything you carry (or
# that is standing in the stairwell) comes along, like in the elevator.

func in_stairwell(pos: Vector3) -> bool:
	return active_floor >= 0 and Floors.in_zone(floor_info.get("stairs", {}), pos)


## Why `p` can't take the stairs one floor deeper (dir = 1) or up (dir = -1). "" = they can.
func stairs_problem(p: Player, dir: int) -> String:
	if phase != Phase.PLAYING:
		return "The stairs only matter while the day's clock is running."
	if is_dead(p.peer_id):
		return "You can't climb while dead."
	if not in_stairwell(p.global_position):
		return "Stand in the stairwell first."
	var target := Floors.stair_target(active_floor, dir)
	if target == Floors.NO_FLOOR:
		return "This is the bottom floor. The stairs don't go any lower."
	if target >= 0:
		var missing := 0
		for c in players_root.get_children():
			var q := c as Player
			if not is_dead(q.peer_id) and Level.floor_of(q.global_position.y) != 0 and not in_stairwell(q.global_position):
				missing += 1
		if missing > 0:
			return "Everyone on this floor has to be in the stairwell first (%d missing)." % missing
	return ""


@rpc("any_peer", "call_local", "reliable")
func request_stairs(dir: int) -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	var p := get_player(id)
	if p == null:
		return
	var problem := stairs_problem(p, dir)
	if problem != "":
		notify.rpc_id(id, problem)
		return
	_take_stairs(dir)


## Server only. Moves everyone and everything in the stairwell to the next floor (or the roof).
func _take_stairs(dir: int) -> void:
	var target := Floors.stair_target(active_floor, dir)
	var site := active_site()
	var src: Vector3 = floor_info.stairs.zone_c
	var riders: Array[Player] = []
	for c in players_root.get_children():
		if in_stairwell((c as Node3D).global_position) and not is_dead((c as Player).peer_id):
			riders.append(c as Player)
	var cargo: Array[Specimen] = []
	var offsets: Array[Vector3] = []
	for sp in specimens():
		if in_stairwell(sp.global_position):
			cargo.append(sp)
			offsets.append(_spread(sp.global_position - src))
	if target >= 0:
		# Park the cargo on the roof for a moment, so closing this floor doesn't delete it.
		for sp in cargo:
			sp.global_position = Level.site_origin(site) + Vector3(0, 1.0, 0)
		_deactivate_floor()
		_activate_floor(target, true)
	var dst: Vector3 = floor_info.stairs.zone_c if target >= 0 else Level.roof_cabs[site].zone_c
	for r in riders:
		var spot := dst + _spread(r.global_position - src)
		spot.y = dst.y - 1.0 + 0.05
		teleport_player.rpc(r.peer_id, spot)
	for i in cargo.size():
		var sp := cargo[i]
		sp.global_position = dst + offsets[i]
		sp.linear_velocity = Vector3.ZERO
		sp.home = sp.global_position
	if target < 0 and players_on_floor() == 0:
		_deactivate_floor()
	if target >= 0:
		_broadcast("The crew takes the stairs %s to floor %d." % ["down" if dir > 0 else "up", int(Floors.LIST[target].number)])
	else:
		_broadcast("The crew climbs the stairs to the roof.")


## Keeps an arrival close to the middle of the stairwell (or the elevator, on the roof), clear of the stairs.
func _spread(offset: Vector3) -> Vector3:
	return Vector3(clampf(offset.x, -STAIR_SPREAD, STAIR_SPREAD), offset.y, clampf(offset.z, -STAIR_SPREAD, STAIR_SPREAD))


@rpc("authority", "call_local", "reliable")
func teleport_player(id: int, pos: Vector3) -> void:
	var p := local_player()
	if p and p.peer_id == id:
		p.global_position = pos
		p.velocity = Vector3.ZERO
		if hud.elevator_open:
			close_elevator()


## Server only: opens a floor, fills it with specimens in the floor's mix.
func _activate_floor(idx: int, arriving_by_stairs := false) -> void:
	floor_runs += 1
	var seed_v := hash([day, idx, floor_runs])
	set_active_floor.rpc(idx, seed_v)
	var avoid := Specimen.NO_PLAN
	if arriving_by_stairs and floor_info.has("stairs") and not floor_info.stairs.is_empty():
		avoid = floor_info.stairs.zone_c
	var counts := Floors.counts(idx)
	for sp in counts:
		for i in counts[sp]:
			spawn_specimen(sp, 12.0, avoid)
	for i in Floors.sparkers(idx):
		_spawn_by_power("sparker")
	for i in Floors.bloaters(idx):
		spawn_specimen("bloater", 12.0, avoid)
	for i in Floors.copycats(idx):
		_spawn_mid_room("copycat", avoid)
	for i in Floors.burrowers(idx):
		spawn_specimen("burrower", 12.0, avoid)
	_spawn_carts(idx)


## Server only: puts a specimen in the room that holds the floor's breaker box (Sparkers live there).
func _spawn_by_power(sp: String) -> void:
	if active_floor < 0 or floor_info.is_empty():
		return
	var bk: Dictionary = floor_info.parts.get("breaker", {})
	if bk.is_empty():
		spawn_specimen(sp)
		return
	var r: Dictionary = floor_info.maze.rooms[bk.room]
	var at := Floors.cell_center(Vector2i(r.x, r.y), Floors.EXP_Y + 1.0)
	at += Vector3(float(int(r.w) - 1), 0.0, float(int(r.h) - 1)) * Floors.CELL / 2   # the middle of the room
	at += Vector3(randf_range(-SPAWN_JITTER, SPAWN_JITTER), 0.0, randf_range(-SPAWN_JITTER, SPAWN_JITTER))
	next_spec_id += 1
	specimen_spawner.spawn(["S%d" % next_spec_id, sp, at])


## Server only: puts a Copycat in the middle of a room away from the players and the stairs.
## Real crates always stand against a wall, so one standing alone in the open is the tell.
func _spawn_mid_room(sp: String, avoid := Specimen.NO_PLAN) -> void:
	if active_floor < 0 or floor_info.is_empty():
		return
	var spots: Array[Vector3] = []
	for r in floor_info.maze.rooms:
		if String(r.kind) == "stairwell" or (int(r.w) == 1 and int(r.h) == 1):
			continue
		var at := Floors.cell_center(Vector2i(r.x, r.y), Floors.EXP_Y + 0.6)
		at += Vector3(float(int(r.w) - 1), 0.0, float(int(r.h) - 1)) * Floors.CELL / 2
		var near := nearest_player(at)
		if near and near.global_position.distance_to(at) < 12.0:
			continue
		if is_finite(avoid.x) and avoid.distance_to(at) < 12.0:
			continue
		spots.append(at)
	if spots.is_empty():
		spawn_specimen(sp)
		return
	next_spec_id += 1
	specimen_spawner.spawn(["S%d" % next_spec_id, sp, spots[randi() % spots.size()]])


## Server only: two carts parked in the hallway outside the elevator, in the building's
## own style. Carts brought up to the roof stay there until the day ends, so this stops
## at CARTS_MAX in all.
func _spawn_carts(idx: int) -> void:
	for row in [1, 2]:
		if carts().size() >= CARTS_MAX:
			return
		next_spec_id += 1
		var at := Floors.cell_center(Vector2i(0, row), Floors.EXP_Y + 0.5)
		specimen_spawner.spawn(["S%d" % next_spec_id, "cart", at, Floors.site_of(idx)])


func carts() -> Array[Specimen]:
	var out: Array[Specimen] = []
	for s in specimens():
		if s.is_cart:
			out.append(s)
	return out


## Server only: closes the floor. Anything still down there is lost, like loot left behind.
func _deactivate_floor() -> void:
	if active_floor < 0:
		return
	for s in specimens():
		if Level.floor_of(s.global_position.y) != 0:
			s.queue_free()
	respawn_queue.clear()
	gas = gas.filter(func(g): return Level.floor_of(g[0].y) == 0)
	if not baits.is_empty():
		baits.clear()   # bait left on a floor is gone with the floor
		_broadcast("")
	set_active_floor.rpc(-1, 0)


@rpc("authority", "call_local", "reliable")
func set_active_floor(idx: int, seed_v: int) -> void:
	_build_floor(idx, seed_v)


## Runs on every peer: builds (or removes) the floor geometry from its seed.
func _build_floor(idx: int, seed_v: int) -> void:
	if floor_info.has("root") and is_instance_valid(floor_info.root):
		world_node.remove_child(floor_info.root)
		floor_info.root.queue_free()
	floor_info = {}
	active_floor = idx
	floor_seed = seed_v
	doors[1] = false
	room_doors = PackedByteArray()
	room_bash.clear()
	power = true
	if idx >= 0:
		floor_info = Floors.build(world_node, idx, seed_v)
		room_doors.resize(floor_info.parts.doors.size())
		floor_info.maze["shut"] = {}
	_apply_doors()


func _apply_doors() -> void:
	for s in Level.roof_cabs.size():
		Floors.set_door(Level.roof_cabs[s].door, doors[Level.door_slot(s)])
	if floor_info.has("cab"):
		Floors.set_door(floor_info.cab.door, doors[1])


@rpc("any_peer", "call_local", "reliable")
func request_doors(closed: bool) -> void:
	if not multiplayer.is_server():
		return
	var p := get_player(_sender())
	if p == null or is_dead(p.peer_id):
		return
	var where := cab_of(p.global_position)
	if where >= 0:
		if closed and where == 1 and door_lock > 0.0:
			notify.rpc_id(p.peer_id, "The doors are jammed for a few more seconds.")
			return
		set_door.rpc(where, closed)


@rpc("authority", "call_local", "reliable")
func set_door(where: int, closed: bool) -> void:
	doors[where] = closed
	_apply_doors()
	if hud.elevator_open:
		hud.refresh_elevator()


# --- Room doors and the breaker box -------------------------------------------

## The room door nearest to `pos` within reach on the active floor, or -1.
func room_door_near(pos: Vector3) -> int:
	if floor_info.is_empty():
		return -1
	var best := -1
	var best_d := ROOM_DOOR_REACH
	var list: Array = floor_info.parts.doors
	for i in list.size():
		var c: Vector3 = list[i].centre
		var d := Vector2(pos.x - c.x, pos.z - c.z).length()
		if d < best_d and absf(pos.y - c.y) < 2.0:
			best_d = d
			best = i
	return best


func room_door_closed(i: int) -> bool:
	return i >= 0 and i < room_doors.size() and room_doors[i] == 1


## Why door `i` can't be closed right now ("" = it can). Opening always works.
func room_door_problem(i: int) -> String:
	if room_door_closed(i):
		return ""
	var c: Vector3 = floor_info.parts.doors[i].centre
	var bodies: Array[Node3D] = []
	for pl in players_root.get_children():
		bodies.append(pl)
	for sp in specimens():
		bodies.append(sp)
	for b in bodies:
		if Vector2(b.global_position.x - c.x, b.global_position.z - c.z).length() < ROOM_DOOR_CLEAR and absf(b.global_position.y - c.y) < 2.0:
			return "Something is standing in the doorway."
	return ""


@rpc("any_peer", "call_local", "reliable")
func request_room_door(i: int) -> void:
	if not multiplayer.is_server() or phase == Phase.LOST:
		return
	var p := get_player(_sender())
	if p == null or is_dead(p.peer_id) or i < 0 or i >= room_doors.size() or room_door_near(p.global_position) != i:
		return
	var why := room_door_problem(i)
	if why != "":
		notify.rpc_id(p.peer_id, why)
		return
	set_room_door.rpc(i, not room_door_closed(i))


@rpc("authority", "call_local", "reliable")
func set_room_door(i: int, closed: bool) -> void:
	_apply_room_door(i, closed)


func _apply_room_door(i: int, closed: bool) -> void:
	if i < 0 or i >= room_doors.size():
		return
	room_doors[i] = 1 if closed else 0
	room_bash.erase(i)
	var info: Dictionary = floor_info.parts.doors[i]
	Sfx.play_at(self, "door_close" if closed else "door_open", info.centre + Vector3(0, 1.0, 0), 4.0)
	FloorPlan.set_door(info, closed)
	var dd: Array = floor_info.maze.doors[i]
	var key := Floors.edge_id(floor_info.maze, dd[0], dd[1])
	if closed:
		floor_info.maze.shut[key] = true
	else:
		floor_info.maze.shut.erase(key)


func near_breaker(pos: Vector3) -> bool:
	if floor_info.is_empty() or floor_info.parts.breaker.is_empty():
		return false
	return pos.distance_to(floor_info.parts.breaker.pos) < BREAKER_REACH + 1.0 \
		and Vector2(pos.x - floor_info.parts.breaker.pos.x, pos.z - floor_info.parts.breaker.pos.z).length() < BREAKER_REACH


@rpc("any_peer", "call_local", "reliable")
func request_breaker() -> void:
	if not multiplayer.is_server() or phase == Phase.LOST:
		return
	var p := get_player(_sender())
	if p == null or is_dead(p.peer_id) or not near_breaker(p.global_position):
		return
	set_power.rpc(not power)


@rpc("authority", "call_local", "reliable")
func set_power(on: bool) -> void:
	power = on
	if not floor_info.is_empty() and not floor_info.parts.breaker.is_empty():
		Sfx.play_at(self, "breaker_on" if on else "breaker_off", floor_info.parts.breaker.pos, 5.0)
	if hud:
		hud.toast("The lights come back on." if on else "The power is cut. It's dark down here, and dark is safer from a Stalker.")


## How far away a hunter can find this player: the whole floor normally, close by in the dark,
## further if their flashlight gives them away.
func hunt_range_for(p: Player) -> float:
	if power or active_floor < 0:
		return Specimen.HUNT_RANGE
	return LIT_HUNT_RANGE if torch_lit(p) else DARK_HUNT_RANGE


func toggle_elevator() -> void:
	if hud.elevator_open:
		close_elevator()
		return
	var p := local_player()
	if p == null or is_dead(p.peer_id):
		return
	if phase == Phase.DINNER:
		if cutscene or sitting or Level.restaurant.broadcast_active():
			return
		if not Level.restaurant.near_wife(p.global_position):
			hud.toast("Your wife is waiting at her table. Walk over to her and press E.")
		elif multiplayer.is_server():
			sit_down()
		else:
			hud.toast("Only the host can sit down and start the evening.")
		return
	if Level.restaurant.tv_near(p.global_position):
		toggle_tv()
		return
	if cab_of(p.global_position) < 0 and Level.zip_dest(p.global_position) >= 0 and not p.zipping:
		request_zip.rpc_id(1)
		return
	if cab_of(p.global_position) < 0 and not in_stairwell(p.global_position):
		if near_breaker(p.global_position):
			request_breaker.rpc_id(1)
			return
		var rd := room_door_near(p.global_position)
		if rd >= 0:
			var why := room_door_problem(rd)
			if why != "":
				hud.toast(why)
			else:
				request_room_door.rpc_id(1, rd)
			return
		hud.toast("Step inside the elevator or the stairwell and press E, or stand at a zipline post and press E.")
		return
	if hud.shop_open:
		close_shop()
	hud.open_elevator()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_elevator() -> void:
	hud.close_elevator()
	capture_mouse()


# --- Ziplines ----------------------------------------------------------------

## Why `p` can't ride the zipline they're standing at right now ("" = they can).
func zip_problem(p: Player) -> String:
	if phase != Phase.PLAYING:
		return "The ziplines only run while the day's clock is running."
	if is_dead(p.peer_id):
		return "You can't ride while dead."
	if Level.zip_dest(p.global_position) < 0:
		return "Stand at a zipline post first."
	if zipping.has(p.peer_id):
		return "You're already on the line."
	return ""


@rpc("any_peer", "call_local", "reliable")
func request_zip() -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	var p := get_player(id)
	if p == null:
		return
	var problem := zip_problem(p)
	if problem != "":
		notify.rpc_id(id, problem)
		return
	var from_site := Level.site_of(p.global_position)
	var to_site := Level.zip_dest(p.global_position)
	for s in specimens():   # you can't carry loot along the line: let go of it
		if id in s.held_by:
			_remove_holder(s, id)
	var landing := Level.zip_landing(from_site, to_site)
	var dur := Level.zip_time(p.global_position, landing)
	zipping[id] = dur + 0.5
	zip_go.rpc(id, p.global_position, landing, dur)
	_broadcast("%s rides the zipline to %s." % [p.tag.text, Level.SITES[to_site].name])


@rpc("authority", "call_local", "reliable")
func zip_go(id: int, from: Vector3, to: Vector3, dur: float) -> void:
	var p := local_player()
	if p and p.peer_id == id:
		if hud.shop_open:
			close_shop()
		if hud.elevator_open:
			close_elevator()
		p.start_zip(from, to, dur)


# --- The pause menu -------------------------------------------

func toggle_menu() -> void:
	if hud.credits_open:
		hud.close_credits()   # Esc backs out of the credits into the menu
		return
	if hud.menu_open:
		close_menu()
		return
	if hud.shop_open:
		close_shop()
	if hud.elevator_open:
		close_elevator()
	hud.open_menu()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_menu() -> void:
	hud.close_menu()
	capture_mouse()


## Leaves the run and goes back to the title screen. The scene is rebuilt from scratch, so
## the next time you host, the whole opening plays again. Hosting ends the session for everyone.
func return_to_title() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	get_tree().reload_current_scene.call_deferred()


# --- Queries used by players, specimens, HUD ---------------------------------

func get_player(id: int) -> Player:
	return players_root.get_node_or_null(str(id)) as Player


func local_player() -> Player:
	if multiplayer.multiplayer_peer == null:
		return null
	return get_player(multiplayer.get_unique_id())


func specimens() -> Array[Specimen]:
	var out: Array[Specimen] = []
	for c in specimens_root.get_children():
		if c is Specimen and not c.is_queued_for_deletion():
			out.append(c)
	return out


func nearest_player(pos: Vector3) -> Player:
	var best: Player = null
	var best_d := INF
	for c in players_root.get_children():
		var p := c as Player
		if p == null:
			continue
		var d := p.global_position.distance_to(pos)
		if d < best_d:
			best_d = d
			best = p
	return best


func held_spec_of(id: int) -> Specimen:
	for s in specimens():
		if id in s.held_by:
			return s
	return null


## Carrying slows you down; heavy specimens a lot, unless you share the load.
func carry_speed_factor(id: int) -> float:
	var s := held_spec_of(id)
	if s == null:
		return 1.0
	var m: float = s.spec.mass
	if s.is_cart:
		m = Specimen.CART_EMPTY_KG + s.load_kg * Specimen.CART_LOAD_SHARE
	return clampf(1.0 / (1.0 + m / (35.0 * s.held_by.size() * Shop.carry_strength(upgrades))), 0.35, 1.0)


# --- Requests from clients (server decides) ----------------------------------

func _sender() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()


@rpc("any_peer", "call_local", "reliable")
func request_stun(spec_name: String) -> void:
	if not multiplayer.is_server():
		return
	var s := specimens_root.get_node_or_null(spec_name) as Specimen
	var p := get_player(_sender())
	if s == null or p == null or s.is_cart or is_dead(p.peer_id) or p.global_position.distance_to(s.global_position) > 5.0:
		return
	_discover(s.species)
	if s.underground():
		notify.rpc_id(p.peer_id, "It's under the floor. Make it come up first.")
		return
	if s.live():
		notify.rpc_id(p.peer_id, "The Sparker soaks up the jolt. Cut the power at the breaker first.")
		return
	s.stun_left = float(s.spec.stun) * Shop.stun_mult(upgrades)
	s.on_stunned(p.peer_id)


@rpc("any_peer", "call_local", "reliable")
func request_grab(spec_name: String, on: bool) -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	var s := specimens_root.get_node_or_null(spec_name) as Specimen
	if s == null:
		return
	if on:
		var p := get_player(id)
		if p == null or is_dead(id) or bool(s.spec.get("hostile", false)) or s.underground() or p.global_position.distance_to(s.global_position) > 5.0:
			return
		for other in specimens():   # one specimen per player
			if other != s and id in other.held_by:
				_let_go(other, id)
		if not id in s.held_by:
			var h := s.held_by
			h.append(id)
			s.held_by = h
		if not s.is_cart:
			_discover(s.species)
	else:
		_let_go(s, id)


## A player lets go on purpose. A Bloater that is awake, has nobody else holding it and isn't
## beside a cart with room on it pops.
func _let_go(s: Specimen, id: int) -> void:
	var last := s.held_by.size() == 1 and id in s.held_by
	_remove_holder(s, id)
	if last and s.fragile() and not s.is_stunned() and s.riding == null and not _cart_room_near(s) and Level.pen_site(s.global_position) < 0:
		pop_bloater(s)


func _cart_room_near(s: Specimen) -> bool:
	for c in carts():
		if c.riders.size() < Specimen.CART_MAX:
			var d := s.global_position - c.global_position
			if Vector2(d.x, d.z).length() <= Specimen.CART_LOAD_DIST and absf(d.y) < 1.5:
				return true
	return false


## Server only: the loot is gone, and a gas cloud hangs there for a while.
func pop_bloater(s: Specimen) -> void:
	var at := s.global_position
	respawn_queue.append([RESPAWN_DELAY, s.species])
	gas.append([at, GAS_TIME])
	gas_fx.rpc(at)
	for h in hunters():
		if h.global_position.distance_to(at) <= GAS_RADIUS:
			h.stun_left = maxf(h.stun_left, GAS_STUN)
	var lost: int = s.spec.value
	s.queue_free()
	_broadcast("A Bloater popped! $%d of loot lost. Stay out of the gas." % lost)


## Host only: gas hurts people inside it and keeps hunters knocked out.
func _tick_gas(dt: float) -> void:
	for g in gas:
		g[1] -= dt
		for p in alive_players():
			if p.global_position.distance_to(g[0]) <= GAS_RADIUS:
				damage_player(p.peer_id, GAS_DPS * dt, "Bloater gas", "bloater")
		for h in hunters():
			if h.global_position.distance_to(g[0]) <= GAS_RADIUS:
				h.stun_left = maxf(h.stun_left, 1.0)
	gas = gas.filter(func(g): return g[1] > 0.0)


## A pink-green cloud that hangs and fades.
@rpc("authority", "call_local", "reliable")
func gas_fx(pos: Vector3) -> void:
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = GAS_RADIUS
	sm.height = GAS_RADIUS * 1.2
	var mat := Level.mat(Color(0.6, 0.85, 0.45, 0.35), 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sm.material = mat
	ball.mesh = sm
	add_child(ball)
	ball.global_position = pos
	var tw := ball.create_tween()
	tw.tween_interval(GAS_TIME * 0.7)
	tw.tween_property(mat, "albedo_color:a", 0.0, GAS_TIME * 0.3)
	tw.tween_callback(ball.queue_free)
	Sfx.play_at(self, "gas_pop", pos, 6.0)
	Sfx.play_at(self, "gas_hiss", pos, 5.0, -4.0)


func _remove_holder(s: Specimen, id: int) -> void:
	var h := PackedInt32Array()
	for x in s.held_by:
		if x != id:
			h.append(x)
	s.held_by = h


# --- The run: days, quotas, win and lose -------------------------------------

static func quota_for(d: int) -> int:
	d = maxi(d, 1)
	if d <= FIRST_QUOTAS.size():
		return FIRST_QUOTAS[d - 1]
	# Capped so a silly day number can't overflow; day 64 already wants hundreds of millions.
	var q := float(FIRST_QUOTAS[-1]) * pow(QUOTA_GROWTH, mini(d - FIRST_QUOTAS.size(), 60))
	return roundi(q / QUOTA_STEP) * QUOTA_STEP


## Whole days the crew has got through. During the summary the day just ended counts.
func days_survived() -> int:
	return day if phase == Phase.SUMMARY else day - 1


## Every peer keeps its own record of the best run on this computer.
func _load_record() -> void:
	var cf := ConfigFile.new()
	if cf.load(RECORD_PATH) == OK:
		best_days = maxi(0, int(cf.get_value("run", "best_days", 0)))


## Called on every peer when a run ends. Test modes never touch the file on disk.
func _note_record() -> void:
	var n := days_survived()
	new_record = n > best_days
	if not new_record:
		return
	best_days = n
	if test_mode != "":
		return
	var cf := ConfigFile.new()
	cf.set_value("run", "best_days", best_days)
	cf.save(RECORD_PATH)


func quota() -> int:
	return quota_for(day)


static func fmt_clock(sec: float) -> String:
	var t := maxi(0, ceili(sec))
	return "%d:%02d" % [t / 60, t % 60]


## Server only. Starts a brand-new run (day 1, empty bank).
func new_run(briefing := BRIEFING_SECONDS) -> void:
	day = 1
	credits = 0
	delivered = 0
	upgrades = {}
	seen = {}
	_begin_day(briefing)


## Server only. Resets the building for a new day: fresh specimens, crew back on the roof.
func _begin_day(briefing: float, dinner := false) -> void:
	zipping.clear()
	phase = Phase.DINNER if dinner else Phase.BRIEFING
	phase_t = briefing
	if dinner:
		tv_table = -1
	elif tv_table < 0:
		tv_table = 1   # the dinner was skipped (tests, screenshots): the TV is simply on table 1
	time_left = DAY_SECONDS
	earned_today = 0
	daylight_bought = 0
	bait_bought = 0
	bait_left = 0     # it spoils overnight
	baits.clear()
	hp.clear()
	dead.clear()
	deaths_today = 0
	torch_charge.clear()
	door_lock = 0.0
	door_bash = 0.0
	stalker_t = 0.0
	lost_reason = ""
	day_note = ""
	for s in specimens():   # a new day: nothing left over, on the roof or below
		s.queue_free()
	_deactivate_floor()
	for s in Level.SITES.size():
		set_door.rpc(Level.door_slot(s), false)
	respawn_queue.clear()
	gas.clear()
	reset_players.rpc()
	_broadcast("" if dinner else "Day %d. Quota: $%d." % [day, quota()])


## Server only: a new run begins with dinner on the roof, before the asteroid.
func start_dinner() -> void:
	day = 1
	credits = 0
	delivered = 0
	upgrades = {}
	seen = {}
	_begin_day(0.0, true)


## The host picks "Start the evening" at the table. Your phone starts the emergency broadcast on
## every machine; when it ends the asteroid falls (see `_begin_impact`).
@rpc("any_peer", "call_local", "reliable")
func request_begin_evening() -> void:
	if not multiplayer.is_server() or phase != Phase.DINNER or _sender() != 1:
		return
	var p := get_player(1)
	if p == null or Level.restaurant.broadcast_t >= 0.0 or p.global_position.distance_to(Restaurant.seat_pos(0, 0)) > 1.6:
		return
	tv_table = 1 + randi() % (Restaurant.TABLES.size() - 1)
	begin_evening.rpc(tv_table)


@rpc("authority", "call_local", "reliable")
func begin_evening(table: int) -> void:
	tv_table = table
	Level.restaurant.start_broadcast(table)
	hud.close_table_menu()


## Host only: skip the rest of the broadcast.
@rpc("any_peer", "call_local", "reliable")
func request_skip_broadcast() -> void:
	if multiplayer.is_server() and _sender() == 1 and phase == Phase.DINNER and Level.restaurant.broadcast_active():
		Level.restaurant.broadcast_t = Restaurant.BROADCAST_LEN


## Server only. The broadcast is over: the asteroid falls, the day-one countdown starts.
func _begin_impact() -> void:
	phase = Phase.BRIEFING
	phase_t = FIRST_BRIEFING_SECONDS
	begin_impact.rpc()
	_broadcast("Day %d. Quota: $%d." % [day, quota()])


@rpc("authority", "call_local", "reliable")
func begin_impact() -> void:
	Level.restaurant.start_evening(tv_table)
	play_intro()


## Sit down at the table: the camera drops to eye height over the table and the menu opens.
func sit_down() -> void:
	var p := local_player()
	if p == null:
		return
	sitting = true
	Level.restaurant.wife_wave(false)
	p.global_position = Restaurant.seat_pos(0, 0)
	p.velocity = Vector3.ZERO
	hud.open_table_menu()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Stand back up beside the chair (the menu's "Stand up", Esc, or the moment the asteroid has hit).
func stand_up() -> void:
	var p := local_player()
	sitting = false
	hud.close_table_menu()
	if p != null:
		var out := (Restaurant.seat_pos(0, 0) - Restaurant.table_pos(0)).normalized()
		p.global_position = Restaurant.seat_pos(0, 0) + out * 0.9
		p.head.position.y = 1.6
		p.head.rotation.x = 0.0
	capture_mouse()


func evening_t_is_waiting() -> bool:
	return Level.restaurant.evening_t < 0.0


## The menu's "Start the game": your phone starts the emergency broadcast.
func start_evening_from_menu() -> void:
	hud.close_table_menu()
	capture_mouse()
	request_begin_evening.rpc_id(1)


## The seated camera: over the table at the menu, down at the phone during the broadcast.
func _seated_camera(delta: float) -> void:
	var p := local_player()
	if p == null or not sitting:
		return
	var r := Level.restaurant
	if r.evening_t >= Restaurant.IMPACT + 1.2:
		stand_up()   # the diners are running: so are you
		return
	p.velocity = Vector3.ZERO
	if r.evening_t >= 0.0:
		return   # the cinematic aims the camera now
	var k := 1.0 - exp(-5.0 * delta)
	var yaw := PI / 2.0
	var pitch := -0.45
	if r.broadcast_active():
		yaw = 1.1
		pitch = -0.55
	p.rotation.y = lerp_angle(p.rotation.y, yaw, k)
	p.head.rotation.x = lerpf(p.head.rotation.x, pitch, k)
	p.head.position.y = lerpf(p.head.position.y, 1.15, k)


## Before the asteroid the city is a bright, quiet morning with nothing burning.
func _dinner_world() -> void:
	Level.set_calm(1.0)
	for n in get_tree().get_nodes_in_group("fires"):
		n.visible = false
	for n in get_tree().get_nodes_in_group("crater"):
		n.visible = false


## Runs on every peer: each one moves its own player back to camp.
@rpc("authority", "call_local", "reliable")
func reset_players() -> void:
	var p := local_player()
	if p:
		p.reset_for_day()


func _state_dict() -> Dictionary:
	return {"day": day, "phase": int(phase), "phase_t": phase_t, "time_left": time_left,
		"earned": earned_today, "bank": credits, "delivered": delivered,
		"upgrades": upgrades, "daylight": daylight_bought,
		"bait": [bait_bought, bait_left, baits],
		"floor": active_floor, "fseed": floor_seed, "doors": doors, "rdoors": room_doors, "power": power,
		"hp": hp, "dead": dead, "lost": lost_reason, "note": day_note, "tv": tv_table, "seen": seen.keys()}


@rpc("authority", "call_local", "reliable")
func set_run_state(st: Dictionary, msg: String) -> void:
	day = st.day
	phase = st.phase
	phase_t = st.phase_t
	time_left = st.time_left
	earned_today = st.earned
	credits = st.bank
	delivered = st.delivered
	upgrades = st.upgrades.duplicate()
	daylight_bought = st.daylight
	var bt: Array = st.get("bait", [0, 0, []])
	bait_bought = int(bt[0])
	bait_left = int(bt[1])
	if not multiplayer.is_server():
		baits = bt[2].duplicate(true)
	_show_baits()
	if st.floor != active_floor or st.fseed != floor_seed:
		_build_floor(st.floor, st.fseed)
	doors = st.doors.duplicate()
	var rd: PackedByteArray = st.get("rdoors", PackedByteArray())
	for i in mini(rd.size(), room_doors.size()):
		if rd[i] != room_doors[i]:
			_apply_room_door(i, rd[i] == 1)
	power = bool(st.get("power", true))
	hp = st.hp.duplicate()
	dead = st.dead.duplicate()
	lost_reason = st.lost
	day_note = st.note
	tv_table = st.tv
	seen = {}
	for sp in st.get("seen", []):
		seen[sp] = true
	if phase == Phase.DINNER:
		if Level.restaurant.evening_t >= 0.0:
			Level.restaurant.reset()
		_dinner_world()
	elif tv_table >= 0:
		Level.restaurant.ensure_after(tv_table)   # no-op while the evening is playing live
	_apply_doors()
	if phase == Phase.LOST:
		if not run_noted:
			run_noted = true
			_note_record()
	else:
		run_noted = false
		new_record = false
	hud.run_changed(msg)


## Small, frequent clock corrections. Clients count down on their own in between.
@rpc("authority", "unreliable_ordered")
func net_clock(pt: float, tl: float) -> void:
	phase_t = pt
	time_left = tl


func _broadcast(msg: String) -> void:
	set_run_state.rpc(_state_dict(), msg)


## Server only: advances the phases. Split out so tests can fast-forward it.
func tick_run(dt: float) -> void:
	match phase:
		Phase.DINNER:
			if Level.restaurant.broadcast_active() and Level.restaurant.broadcast_done():
				_begin_impact()
		Phase.BRIEFING:
			phase_t -= dt
			if phase_t <= 0.0:
				phase = Phase.PLAYING
				phase_t = 0.0
				_broadcast("The clock is running. Earn $%d before it hits zero." % quota())
		Phase.PLAYING:
			time_left -= dt
			_tick_danger(dt)
			if time_left <= 0.0:
				_end_day()
		Phase.SUMMARY:
			phase_t -= dt
			if phase_t <= 0.0:
				day += 1
				_begin_day(BRIEFING_SECONDS)


## Midnight. Whoever is still down in the building doesn't make it. If at least one
## person got back to the roof alive, and the quota is met, the day counts, but the
## military docks the bank for every crew member lost.
func _end_day() -> void:
	time_left = 0.0
	var back: Array[Player] = []
	for p in alive_players():
		if Level.floor_of(p.global_position.y) == 0:
			back.append(p)
	if back.is_empty():
		_lose("Nobody made it back to the roof before midnight.")
		return
	for p in alive_players():
		if not back.has(p):
			kill_player(p.peer_id, "the night", false)
	if earned_today < quota():
		_lose("You earned $%d of the $%d quota." % [earned_today, quota()], "OVERRUN. You missed the day %d quota." % day)
		return
	day_note = ""
	if deaths_today > 0:
		var cut := mini(credits, roundi(credits * minf(1.0, DEATH_CUT * deaths_today)))
		credits -= cut
		day_note = "%d crew lost. The military docks $%d from the bank." % [deaths_today, cut]
	phase = Phase.SUMMARY
	phase_t = SUMMARY_SECONDS
	_broadcast("Day %d survived. Tomorrow's quota: $%d. %s" % [day, quota_for(day + 1), day_note])


func _lose(reason: String, msg := "") -> void:
	lost_reason = reason
	time_left = 0.0
	phase = Phase.LOST
	_broadcast(msg if msg != "" else reason)


# --- Danger: health, death, hunters -----------------------------------------

func hp_of(id: int) -> float:
	return float(hp.get(id, MAX_HP))


func is_dead(id: int) -> bool:
	return bool(dead.get(id, false))


func alive_players() -> Array[Player]:
	var out: Array[Player] = []
	for c in players_root.get_children():
		var p := c as Player
		if p and not is_dead(p.peer_id):
			out.append(p)
	return out


func hunters() -> Array[Specimen]:
	var out: Array[Specimen] = []
	for s in specimens():
		if bool(s.spec.get("hostile", false)):
			out.append(s)
	return out


## How many hunters the floor should have by now: none in the morning, more as night
## falls, and more on the deeper floors.
static func stalker_target(progress: float, floor_idx: int) -> int:
	var danger: float = Level.SITES[Floors.site_of(floor_idx)].danger
	return mini(8, int(floor(smoothstep(0.35, 1.0, progress) * (2.0 + Floors.local_index(floor_idx)) * danger)))


## Server only. The first time anyone makes contact with a species, its file unlocks on the TV.
func _discover(species: String) -> void:
	if not multiplayer.is_server() or seen.has(species):
		return
	species_seen.rpc(species)


@rpc("authority", "call_local", "reliable")
func species_seen(species: String) -> void:
	seen[species] = true
	hud.toast("New alien file unlocked: %s. Check the TV." % Specimen.SPECIES[species].label)
	hud.run_changed("")


## Server only.
func damage_player(id: int, amount: float, source: String, species := "") -> void:
	if species != "":
		_discover(species)
	if not multiplayer.is_server() or phase != Phase.PLAYING or is_dead(id) or get_player(id) == null:
		return
	hp[id] = maxf(0.0, hp_of(id) - amount)
	player_hurt.rpc(id, hp[id])
	var now := Time.get_ticks_msec()
	if now - int(_hurt_snd_at.get(id, -100000)) > HURT_SOUND_GAP_MS:   # gas and shocks hurt every frame: one sound, not sixty
		_hurt_snd_at[id] = now
		hurt_fx.rpc(id, species)
	if hp[id] <= 0.0:
		kill_player(id, source)


const HURT_SOUND_GAP_MS := 400
var _hurt_snd_at := {}   # host: peer id -> when their last hit sound went out


## The sound of a hit, at the player who took it: a Sparker's shock, a Copycat's bite, or a thump.
@rpc("authority", "call_local", "reliable")
func hurt_fx(id: int, species: String) -> void:
	var p := get_player(id)
	if p == null:
		return
	var at := p.global_position + Vector3(0, 1.0, 0)
	match species:
		"sparker":
			Sfx.play_at(self, "spark_zap", at, 4.0)
		"copycat":
			Sfx.play_at(self, "copycat_bite", at, 4.0)
		_:
			Sfx.play_at(self, "player_hit", at, 4.0)


## A hunter broke through a closed door.
@rpc("authority", "call_local", "reliable")
func door_smash_fx(pos: Vector3) -> void:
	Sfx.play_at(self, "door_smash", pos + Vector3(0, 1.0, 0), 7.0, 2.0)


@rpc("authority", "call_local", "reliable")
func player_hurt(id: int, value: float) -> void:
	hp[id] = value
	var me := local_player()
	if me and me.peer_id == id:
		hud.hurt()


## Server only.
func kill_player(id: int, source: String, check_wipe := true) -> void:
	if is_dead(id):
		return
	deaths_today += 1
	var p := get_player(id)
	var who := p.tag.text if p else str(id)
	player_died.rpc(id, "%s was killed by %s." % [who, source])
	if check_wipe and alive_players().is_empty():
		_lose("The whole crew was lost.")


@rpc("authority", "call_local", "reliable")
func player_died(id: int, msg: String) -> void:
	dead[id] = true
	hp[id] = 0.0
	hud.toast(msg)
	var me := local_player()
	if me and me.peer_id == id:
		hud.hurt()
		if hud.shop_open:
			close_shop()
		if hud.elevator_open:
			close_elevator()


@rpc("authority", "unreliable_ordered")
func net_health(h: Dictionary) -> void:
	hp = h.duplicate()


## Server only, once per tick of the running day: healing, hunters arriving, doors being forced.
func _tick_danger(dt: float) -> void:
	door_lock = maxf(0.0, door_lock - dt)
	for id in zipping.keys():
		zipping[id] -= dt
		if zipping[id] <= 0.0:
			zipping.erase(id)
	for p in alive_players():
		var cur := hp_of(p.peer_id)
		if cur >= MAX_HP:
			continue
		var rate := 0.0
		if Level.floor_of(p.global_position.y) == 0:
			rate = ROOF_HEAL
		elif doors[1] and Floors.in_zone(floor_info.get("cab", {}), p.global_position):
			rate = CAB_HEAL
		if rate > 0.0:
			hp[p.peer_id] = minf(MAX_HP, cur + rate * dt)
	if active_floor >= 0 and players_on_floor() > 0:
		stalker_t += dt
		if stalker_t >= STALKER_INTERVAL:
			stalker_t = 0.0
			if hunters().size() < stalker_target(day_progress(), active_floor):
				spawn_specimen("stalker", 18.0)
	if active_floor >= 0 and room_doors.size() > 0:
		for i in room_doors.size():
			if room_doors[i] == 0:
				continue
			var c: Vector3 = floor_info.parts.doors[i].centre
			var pounding := false
			for h in hunters():
				if not h.is_stunned() and Vector2(h.global_position.x - c.x, h.global_position.z - c.z).length() < 1.6:
					pounding = true
			room_bash[i] = float(room_bash.get(i, 0.0)) + dt if pounding else maxf(0.0, float(room_bash.get(i, 0.0)) - dt)
			if room_bash[i] >= ROOM_DOOR_FORCE:
				door_smash_fx.rpc(c)
				set_room_door.rpc(i, false)
				_broadcast("Something smashed a door open!")
	if active_floor >= 0 and doors[1] and floor_info.has("cab"):
		var door_pos: Vector3 = floor_info.cab.door.global_position
		var pounding := false
		for h in hunters():
			if not h.is_stunned() and h.global_position.distance_to(door_pos) < 3.5:
				pounding = true
		door_bash = door_bash + dt if pounding else maxf(0.0, door_bash - dt)
		if door_bash >= DOOR_FORCE_SECONDS:
			door_bash = 0.0
			door_lock = DOOR_LOCK_SECONDS
			set_door.rpc(1, false)
			_broadcast("A Stalker tore the elevator doors open!")
	else:
		door_bash = 0.0


# --- The store ---------------------------------------------------------------

func level_of(id: String) -> int:
	if id == "daylight":
		return daylight_bought
	if id == "bait":
		return bait_bought
	return Shop.level_of(upgrades, id)


## Why `id` can't be bought right now ("" means it can). Shared by the server's
## check and the buttons in the store, so they always agree.
func buy_problem(id: String) -> String:
	if phase == Phase.LOST:
		return "The run is over."
	var lvl := level_of(id)
	if lvl >= Shop.max_level(id):
		return "%s: already maxed out." % Shop.ITEMS[id].title
	if id == "daylight" and phase != Phase.PLAYING:
		return "Floodlights only help while the clock is running."
	var price := Shop.cost(id, lvl)
	if credits < price:
		return "Not enough in the bank: %s costs $%d." % [Shop.ITEMS[id].title, price]
	return ""


@rpc("any_peer", "call_local", "reliable")
func request_buy(id: String) -> void:
	if not multiplayer.is_server() or not Shop.ITEMS.has(id):
		return
	var buyer := _sender()
	var p := get_player(buyer)
	var problem := ""
	if p == null or is_dead(buyer):
		return
	if Level.floor_of(p.global_position.y) != 0 or Level.site_of(p.global_position) != 0:
		problem = "The store is on the home roof."
	else:
		problem = buy_problem(id)
	if problem != "":
		notify.rpc_id(buyer, problem)
		return
	var lvl := level_of(id)
	credits -= Shop.cost(id, lvl)
	if id == "daylight":
		daylight_bought += 1
		time_left += Shop.DAYLIGHT_SECONDS
	elif id == "bait":
		bait_bought += 1
		bait_left += 1
	else:
		upgrades[id] = lvl + 1
	_broadcast("%s bought %s%s." % [p.tag.text, Shop.ITEMS[id].title, "" if id in Shop.DAILY else " (level %d)" % (lvl + 1)])


## A player drops Food Bait where they stand. The host checks they have some and are on a floor.
@rpc("any_peer", "call_local", "reliable")
func request_bait() -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	var p := get_player(id)
	if p == null or is_dead(id):
		return
	if Level.floor_of(p.global_position.y) == 0 or active_floor < 0:
		notify.rpc_id(id, "Bait only works down on a floor, where the Burrowers are.")
		return
	if bait_left <= 0:
		notify.rpc_id(id, "No bait left. The store sells Food Bait.")
		return
	bait_left -= 1
	next_bait_id += 1
	var at := Vector3(p.global_position.x, Level.ground_y(p.global_position.y), p.global_position.z)
	baits.append([next_bait_id, at, BAIT_TIME])
	_broadcast("%s dropped Food Bait." % p.tag.text)


## Server only: the bait nearest `pos` within `range_m` on the same floor, or [] if none.
func bait_near(pos: Vector3, range_m: float) -> Array:
	var best: Array = []
	for b in baits:
		var d := (b[1] as Vector3).distance_to(pos)
		if d <= range_m and (best.is_empty() or d < (best[1] as Vector3).distance_to(pos)):
			best = b
	return best


## Server only: a Burrower ate this bait.
func eat_bait(id: int) -> void:
	baits = baits.filter(func(b): return int(b[0]) != id)
	_broadcast("")


func _tick_baits(dt: float) -> void:
	if baits.is_empty():
		return
	var before := baits.size()
	for b in baits:
		b[2] -= dt
	baits = baits.filter(func(b): return float(b[2]) > 0.0)
	if baits.size() != before:
		_broadcast("")


## Every machine: one small glowing lump of meat per bait on the floor.
func _show_baits() -> void:
	var live := {}
	for b in baits:
		var id := int(b[0])
		live[id] = true
		if not bait_nodes.has(id):
			var n := Node3D.new()
			add_child(n)
			n.global_position = b[1]
			Level.box(n, Vector3(0, 0.08, 0), Vector3(0.3, 0.16, 0.22), Color(0.75, 0.25, 0.2), false, Vector3(0, 0.4, 0), 0.4)
			Level.box(n, Vector3(0.12, 0.05, 0.05), Vector3(0.14, 0.1, 0.12), Color(0.9, 0.75, 0.6), false)
			bait_nodes[id] = n
	for id in bait_nodes.keys():
		if not live.has(id):
			bait_nodes[id].queue_free()
			bait_nodes.erase(id)


## A specimen shoved a player (Territorial slam). Only that player's own machine applies it.
@rpc("authority", "call_local", "reliable")
func shove(id: int, push: Vector3) -> void:
	var p := local_player()
	if p and p.peer_id == id:
		p.knock = Vector3(push.x, 0, push.z)
		p.velocity.y = 4.0
		p.release()


## A volatile specimen blew up. The loot is gone and comes back later like a delivered one.
func specimen_exploded(s: Specimen) -> void:
	respawn_queue.append([RESPAWN_DELAY, s.species])
	boom_fx.rpc(s.global_position)
	var lost: int = s.spec.value
	s.queue_free()
	_broadcast("A %s exploded! $%d of loot lost." % [s.spec.label, lost])


@rpc("authority", "call_local", "reliable")
func boom_fx(pos: Vector3) -> void:
	_pulse_sphere(pos, Specimen.BOOM_RADIUS, Color(1.0, 0.85, 0.4, 0.8), 0.5)
	Sfx.play_at(self, "explosion", pos, 14.0, 2.0, 0.7)


## A Glimmer teleported: a pale flash at both ends.
@rpc("authority", "call_local", "reliable")
func blink_fx(from: Vector3, to: Vector3) -> void:
	_pulse_sphere(from, 1.6, Color(0.6, 0.9, 1.0, 0.8), 0.35)
	_pulse_sphere(to, 1.6, Color(0.6, 0.9, 1.0, 0.8), 0.35)
	Sfx.play_at(self, "blink", from, 4.0)
	Sfx.play_at(self, "blink", to, 4.0, 0.0, 1.2)


func _pulse_sphere(pos: Vector3, radius: float, color: Color, secs: float) -> void:
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	var mat := Level.mat(color, 5.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = mat
	ball.mesh = sm
	add_child(ball)
	ball.global_position = pos
	ball.scale = Vector3.ONE * 0.3
	var tw := ball.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ball, "scale", Vector3.ONE * radius, secs * 0.7)
	tw.tween_property(mat, "albedo_color:a", 0.0, secs)
	tw.chain().tween_callback(ball.queue_free)


## A private message for one player (like a refused purchase).
@rpc("authority", "call_local", "reliable")
func notify(msg: String) -> void:
	hud.toast(msg)


func toggle_shop() -> void:
	if hud.shop_open:
		close_shop()
		return
	var p := local_player()
	if p == null or Level.floor_of(p.global_position.y) != 0 or Level.site_of(p.global_position) != 0:
		hud.toast("The store is on the home roof. Bring your catch up first.")
		return
	if phase == Phase.LOST:
		return
	if not Level.restaurant.tv_near(p.global_position):
		_tv_toast()
		return
	if hud.elevator_open:
		close_elevator()
	if hud.menu_open:
		close_menu()
	if hud.tv_open:
		hud.close_tv()
	hud.open_shop()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _tv_toast() -> void:
	hud.toast("The military TV is on one of the dinner tables. Stand next to it and press B." if Level.restaurant.tv_ready() \
		else "The military TV hasn't arrived yet.")


## The TV: the alien list, and from there the military store.
func toggle_tv() -> void:
	if hud.tv_open:
		close_tv()
		return
	if hud.shop_open:
		close_shop()
		return
	var p := local_player()
	if p == null or Level.floor_of(p.global_position.y) != 0 or Level.site_of(p.global_position) != 0:
		hud.toast("The TV is on the home roof. Bring your catch up first.")
		return
	if phase == Phase.LOST:
		return
	if not Level.restaurant.tv_near(p.global_position):
		_tv_toast()
		return
	if hud.elevator_open:
		close_elevator()
	if hud.menu_open:
		close_menu()
	hud.open_tv()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_tv() -> void:
	hud.close_tv()
	capture_mouse()


## From the TV's "Military store" button.
func open_store_from_tv() -> void:
	hud.close_tv()
	hud.open_shop()


func close_shop() -> void:
	hud.close_shop()
	capture_mouse()


# --- Server loop: clock, deliveries and respawns -----------------------------

## How far through the day we are: 0 at dawn, 1 at midnight.
func day_progress() -> float:
	if not in_game:
		return 0.0
	return clampf(1.0 - time_left / DAY_SECONDS, 0.0, 1.0)


## 6:00 AM at progress 0 up to 12:00 AM at progress 1.
static func clock_text(progress: float) -> String:
	var minutes := roundi((6.0 + 18.0 * clampf(progress, 0.0, 1.0)) * 60.0)
	var h24 := (minutes / 60) % 24
	var h12 := h24 % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, minutes % 60, "AM" if h24 < 12 else "PM"]


## The sky and the floor lights follow the clock: the day gets darker and scarier.
func _update_light() -> void:
	var t := day_progress()
	Level.apply_time(t)
	if floor_info.has("lights"):
		for l in floor_info.lights:
			(l as OmniLight3D).visible = power
		if not power:
			return
		var energy := Floors.light_energy(t)
		var col := Floors.light_color(active_floor, t)
		var late := smoothstep(0.7, 1.0, t)
		var now := Time.get_ticks_msec()
		var i := 0
		for l in floor_info.lights:
			var n := sin(now * 0.017 + i * 5.1) * sin(now * 0.0071 + i * 1.3)
			(l as OmniLight3D).light_energy = energy * (1.0 - 0.75 * late * smoothstep(0.5, 0.9, n))
			(l as OmniLight3D).light_color = col
			i += 1


func _process(delta: float) -> void:
	_update_light()
	var lp := local_player()
	if Level.restaurant != null:
		Level.restaurant.watch = lp.cam.global_position if lp != null else Vector3.INF
	_seated_camera(delta)
	if multiplayer.multiplayer_peer == null or multiplayer.is_server():
		return
	# Clients keep their own copy of the clock ticking between the server's corrections.
	if phase == Phase.PLAYING:
		time_left = maxf(0.0, time_left - delta)
	elif phase == Phase.BRIEFING or phase == Phase.SUMMARY:
		phase_t = maxf(0.0, phase_t - delta)


func _physics_process(delta: float) -> void:
	if multiplayer.multiplayer_peer == null or not multiplayer.is_server():
		return
	tick_run(delta)
	_tick_torches(delta)
	_tick_gas(delta)
	_tick_baits(delta)
	clock_sync_t += delta
	if clock_sync_t >= 0.5:
		clock_sync_t = 0.0
		net_clock.rpc(phase_t, time_left)
		net_health.rpc(hp)
	var run_over := phase == Phase.LOST
	for s in specimens():
		var hostile := bool(s.spec.get("hostile", false))
		var pen := Level.pen_site(s.global_position)
		if pen >= 0 and not hostile and not s.is_cart:
			if not run_over:
				_deliver(s, pen)
		elif Level.fell_out(s.global_position.y):
			if not hostile and not s.is_cart:
				respawn_queue.append([2.0, s.species])
			s.queue_free()
	for entry in respawn_queue:
		entry[0] -= delta
	while respawn_queue.size() > 0 and respawn_queue[0][0] <= 0.0:
		var again: String = respawn_queue.pop_front()[1]
		if again == "sparker":
			_spawn_by_power(again)
		elif again == "copycat":
			_spawn_mid_room(again)
		else:
			spawn_specimen(again)


## Host only: keeps its own copy of every flashlight battery, fed by the synced on/off switch.
func _tick_torches(dt: float) -> void:
	for c in players_root.get_children():
		var p := c as Player
		if p:
			torch_charge[p.peer_id] = Player.step_torch(p.torch_on, torch_charge.get(p.peer_id, Player.TORCH_SECONDS), dt)


## Is this player's beam really on? The host only believes the switch while its own count has charge.
func torch_lit(p: Player) -> bool:
	return p.torch_on and not is_dead(p.peer_id) and float(torch_charge.get(p.peer_id, Player.TORCH_SECONDS)) > 0.0


func _deliver(s: Specimen, site := 0) -> void:
	var value: int = roundi(float(s.spec.value) * float(Level.SITES[site].pay))
	credits += value
	earned_today += value
	delivered += 1
	respawn_queue.append([RESPAWN_DELAY, s.species])
	s.queue_free()
	var msg := "%s delivered to the military: +$%d" % [s.spec.label, value]
	if earned_today >= quota() and earned_today - value < quota():
		msg += ". QUOTA MET!"
	_broadcast(msg)


# --- Test modes (run from the command line, see README) ----------------------

## Waits t seconds of game time, counted in physics steps rather than on the wall clock, so a
## busy machine that drops frames can't make a test see less of the game than it expects.
func _wait(t: float) -> void:
	for i in maxi(1, ceili(t * Engine.physics_ticks_per_second)):
		await get_tree().physics_frame


func _watchdog(t: float) -> void:
	get_tree().create_timer(t).timeout.connect(func():
		print("TEST FAIL: timed out in ", test_mode)
		get_tree().quit(1))


## The cells a floor-plan room covers (tests only).
func _room_cells(room: int) -> Array[Vector2i]:
	var r: Dictionary = floor_info.maze.rooms[room]
	var out: Array[Vector2i] = []
	for y in int(r.h):
		for x in int(r.w):
			out.append(Vector2i(int(r.x) + x, int(r.y) + y))
	return out


func _check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		test_failures += 1


func _place_near(p: Player, s: Specimen) -> void:
	var at := s.global_position
	p.global_position = Vector3(at.x + 1.4, Level.ground_y(at.y) + 0.05, at.z)
	p.velocity = Vector3.ZERO
	p.rotation.y = atan2(-(at.x - p.global_position.x), -(at.z - p.global_position.z))
	p.head.rotation.x = -0.5


func _autotest_host() -> void:
	_watchdog(40.0)
	host()
	_activate_floor(0)   # the crew "rode down" before the client joined: it must catch up on join
	var target: Specimen = null
	while target == null:
		await get_tree().physics_frame
		for s in specimens():
			for id in s.held_by:
				if id != 1:
					target = s
	print("[host] client is holding %s (%s)" % [target.name, target.species])
	target.global_position = Vector3(9.5, 1.0, 9.5)
	target.linear_velocity = Vector3.ZERO
	while credits <= 0:
		await get_tree().physics_frame
	print("[host] delivered, credits = %d" % credits)
	await _wait(1.0)
	var mate: Player = null
	for c in players_root.get_children():
		if c is Player and c.peer_id != 1:
			mate = c
	var waited := 0.0
	while mate != null and not torch_lit(mate) and waited < 4.0:
		await _wait(0.1)
		waited += 0.1
	if mate == null or not torch_lit(mate):
		print("AUTOTEST HOST: FAIL (the client's flashlight never showed as on here)")
		get_tree().quit(1)
		return
	print("[host] the client's flashlight is on here too (host battery %.1fs)" % torch_charge.get(mate.peer_id, -1.0))
	credits = 500
	request_buy.rpc_id(1, "battery")   # the host buys from the roof; the client must see it
	print("[host] bought a Prod Battery, bank = %d" % credits)
	await _wait(1.5)
	print("AUTOTEST HOST: PASS")
	get_tree().quit(0)


func _autotest_join() -> void:
	_watchdog(40.0)
	join("127.0.0.1")
	var total: int = Floors.LIST[0].count
	while local_player() == null or specimens().size() < total or floor_info.is_empty():
		await get_tree().process_frame
	if active_floor != 0:
		print("AUTOTEST JOIN: FAIL (joined a crew on floor 0 but sees floor %d)" % active_floor)
		get_tree().quit(1)
		return
	print("[join] connected as %d, sees %d specimens and %d players" % [
		multiplayer.get_unique_id(), specimens().size(), players_root.get_child_count()])
	var s: Specimen = null
	for c in specimens():
		if c.species == "skitter":
			s = c
			break
	var p := local_player()
	while not s.is_stunned():   # retry like a player would: it may run off between tries
		_place_near(p, s)
		await _wait(0.25)
		request_stun.rpc_id(1, String(s.name))
		await _wait(0.5)
	print("[join] stun confirmed through sync (%.1fs)" % s.stun_left)
	while is_instance_valid(s) and not multiplayer.get_unique_id() in s.held_by:
		_place_near(p, s)
		await _wait(0.25)
		request_grab.rpc_id(1, String(s.name), true)
		await _wait(0.5)
	print("[join] grab confirmed through sync")
	while credits <= 0:
		await get_tree().process_frame
	print("[join] ledger synced: credits = %d, delivered = %d" % [credits, delivered])
	if day != 1 or quota() != FIRST_QUOTAS[0] or earned_today != credits or phase_t > FIRST_BRIEFING_SECONDS:
		print("AUTOTEST JOIN: FAIL (run state did not sync: day %d, quota $%d, earned %d, bank %d)" % [
			day, quota(), earned_today, credits])
		get_tree().quit(1)
		return
	print("[join] run state synced: day %d, quota $%d, earned today $%d" % [day, quota(), earned_today])
	p.toggle_torch()   # the host checks that it sees this flashlight switch on
	while level_of("battery") < 1:
		await get_tree().process_frame
	if credits != 500 - Shop.cost("battery", 0):
		print("AUTOTEST JOIN: FAIL (store purchase synced with the wrong bank: %d)" % credits)
		get_tree().quit(1)
		return
	print("[join] store purchase synced: Prod Battery level %d, bank $%d" % [level_of("battery"), credits])
	print("AUTOTEST JOIN: PASS")
	get_tree().quit(0)


func _selftest() -> void:
	_watchdog(40.0)
	host()
	await _wait(0.3)
	print("Floor data:")
	var p := local_player()
	var data_ok := true
	var avgs: Array[float] = []
	for f in Floors.LIST.size():
		var d: Dictionary = Floors.LIST[f]
		var share := 0.0
		for sp in d.mix:
			share += float(d.mix[sp])
		var n := 0
		var cnt := Floors.counts(f)
		for sp in cnt:
			n += int(cnt[sp])
		if not is_equal_approx(share, 1.0) or n != int(d.count):
			data_ok = false
		avgs.append(Floors.average_value(f))
	_check(data_ok, "every floor's mix adds up to 100% and its specimen counts add up to its total")
	_check(Floors.counts(0) == {"skitter": 10, "brute": 3, "glimmer": 1}, "floor 10 (75/20/5) holds 10 skitters, 3 brutes, 1 glimmer")
	_check(Floors.counts(2) == {"skitter": 4, "brute": 4, "glimmer": 6}, "floor 8 (30/30/40) holds 4 skitters, 4 brutes, 6 glimmers")
	var rising := true
	var home_floors := Floors.site_floors(0)
	for i in range(1, home_floors.size()):
		if avgs[home_floors[i]] <= avgs[home_floors[i - 1]]:
			rising = false
	_check(rising, "deeper floors in our building pay more per specimen on average (%s)" % ", ".join(home_floors.map(func(f): return "$%d" % roundi(avgs[f]))))
	var sites_ok := Level.SITES.size() == 4
	for si in range(1, Level.SITES.size()):
		sites_ok = sites_ok and Floors.site_floors(si).size() >= 3 and Level.SITES[si].level > Level.SITES[si - 1].level \
			and Level.SITES[si].pay > Level.SITES[si - 1].pay and Level.SITES[si].danger > Level.SITES[si - 1].danger \
			and Floors.average_value(Floors.site_floors(si)[0]) * Level.SITES[si].pay > Floors.average_value(Floors.site_floors(si - 1)[0]) * Level.SITES[si - 1].pay
	_check(sites_ok, "hospital, mall and park each have 3+ floors and get harder, riskier and better paying in that order")
	print("Floor plans:")
	var m1 := Floors.generate(123, 8, 8)
	var m2 := Floors.generate(123, 8, 8)
	var m3 := Floors.generate(124, 8, 8)
	_check(m1.e == m2.e and m1.s == m2.s and m1.sub == m2.sub, "the same seed always draws the same floor plan (so every peer builds the same floor)")
	_check(m1.e != m3.e or m1.s != m3.s or m1.room != m3.room, "a different seed draws a different floor plan")
	var connected := true
	var doored := true
	var basics := true
	var deep_ok := true
	var logic_ok := true
	for f in Floors.LIST.size():
		var deepest := Floors.local_index(f) == Floors.site_floors(Floors.site_of(f)).size() - 1
		for sd in 20:
			var mz := Floors.plan_for(f, sd * 7 + f)
			if Floors.reachable_cells(mz) != int(mz.w) * int(mz.h):
				connected = false
			for r in mz.rooms:
				if r.doors.is_empty():
					doored = false
			if FloorPlan.count_kind(mz, "restroom_m") < 1 or FloorPlan.count_kind(mz, "restroom_w") < 1 or FloorPlan.count_kind(mz, "stairwell") < 1:
				basics = false
			if deepest and FloorPlan.count_kind(mz, String(FloorPlan.SITE_ROOMS[Floors.site_of(f)].deep[0])) < 1:
				deep_ok = false
			# Every spot on the floor maps to a cell it can actually walk to.
			for y in mz.h:
				for x in mz.w:
					var c := Vector2i(x, y)
					var at := Floors.cell_of(mz, Floors.cell_center(c))
					if at != c:
						logic_ok = false
	_check(connected, "every cell of every floor can be reached from the elevator (%d plans checked)" % (Floors.LIST.size() * 20))
	_check(doored, "every room has at least one doorway")
	_check(basics, "every floor has a men's and a women's restroom and a stairwell")
	_check(deep_ok, "the deepest floor of each building has its basement rooms (boiler room, morgue, loading dock...)")
	_check(logic_ok, "standing in the middle of a cell counts as being in that cell")
	# The mall and the park are laid out like the real thing, not in hallway bands.
	var mall_ok := true
	var shops_ok := true
	var boh_ok := true
	var park_ok := true
	var rides_ok := true
	var decor_ok := true
	var decor_min := 999
	var back_kinds := ["restroom_m", "restroom_w", "stairwell", "janitor", "security", "loading_dock", "boiler"]
	for f in Floors.LIST.size():
		var site := Floors.site_of(f)
		if site < 2:
			continue
		for sd in 10:
			var mz := Floors.plan_for(f, sd * 11 + f)
			var mw: int = mz.w
			var mh: int = mz.h
			if site == 2:
				var cm := FloorPlan.mall_concourse_row(mh)
				for x in mw:
					if mz.room[cm * mw + x] != FloorPlan.HALL or mz.room[(cm + 1) * mw + x] != FloorPlan.HALL:
						mall_ok = false
				mall_ok = mall_ok and FloorPlan.count_kind(mz, "food_court") == 1 and FloorPlan.count_kind(mz, "department") >= 1
				for r in mz.rooms:
					for dd in r.doors:
						var n: Vector2i = dd[0] + dd[1]
						if r.zone == "front" and not (n.y >= cm - 1 and n.y <= cm + 2):
							shops_ok = false
						if r.zone == "back" and n.y != 0 and n.y != mh - 1:
							boh_ok = false
					if r.zone == "front" and r.doors.size() != r.w:
						shops_ok = false   # an open storefront: a doorway on every cell of frontage
					if back_kinds.has(r.kind) and r.zone != "back":
						boh_ok = false
			else:
				var pz := FloorPlan.park_plaza(mw, mh)
				var rides := 0
				for r in mz.rooms:
					var sides := {}
					for dd in r.doors:
						var n: Vector2i = dd[0] + dd[1]
						sides[dd[1]] = true
						if r.zone == "front" and not pz.has_point(n):
							park_ok = false
					if r.zone == "ride":
						rides += 1
						rides_ok = rides_ok and sides.size() >= 2 and ["funhouse", "haunted_house", "bumper_cars"].has(r.kind)
					if ["restroom_m", "restroom_w", "first_aid"].has(r.kind) and r.zone != "front":
						park_ok = false
					if ["stairwell", "lockers", "boiler"].has(r.kind) and r.zone != "back":
						park_ok = false
				rides_ok = rides_ok and rides >= 2
				for y in range(pz.position.y, pz.end.y):
					for x in range(pz.position.x, pz.end.x):
						var ri: int = mz.room[y * mw + x]
						if ri != FloorPlan.HALL and mz.rooms[ri].zone != "ride":
							park_ok = false
			var spots := Attractions.spots(mz)
			decor_min = mini(decor_min, spots.size())
			for sp in spots:
				var c: Vector2i = sp[0]
				if float(Attractions.RADIUS[sp[1]]) > Attractions.MAX_R:
					decor_ok = false
				for cc in [Vector2i(c.x - 1, c.y - 1), Vector2i(c.x, c.y - 1), Vector2i(c.x - 1, c.y), Vector2i(c.x, c.y)]:
					if mz.room[cc.y * mw + cc.x] != FloorPlan.HALL:
						decor_ok = false
	_check(mall_ok and shops_ok, "mall floors have a two-cell-wide concourse with a centre court, a food court and a department store, and every shop opens onto it with a full storefront")
	_check(boh_ok, "the mall's restrooms, stockrooms, security, boiler room and loading dock are back of house, off the service corridors")
	_check(park_ok, "park floors have an open midway that the game booths, snack bars, restrooms and first aid all face, with staff rooms backstage")
	_check(rides_ok, "every park floor has 2+ ride buildings in the midway, each with a separate way in and out")
	_check(decor_ok and decor_min >= 3, "fountains, kiosks, carousels and the like only stand where four hallway cells meet, clear of spawns and routes (fewest on a floor: %d)" % decor_min)
	var dec_root := Node3D.new()
	add_child(dec_root)
	var mall_pieces := Attractions.decorate(dec_root, Floors.plan_for(Floors.site_floors(2)[0], 5), 0.0)
	var park_pieces := Attractions.decorate(dec_root, Floors.plan_for(Floors.site_floors(3)[-1], 5), 0.0)
	_check(mall_pieces > 20 and park_pieces > 40, "the mall concourse and the park midway are built with their decor (%d and %d pieces)" % [mall_pieces, park_pieces])
	dec_root.free()
	# A room's strip inside a hallway cell counts as the room, not the hallway.
	var strip_ok := true
	for dd in m1.doors:
		var c: Vector2i = dd[0]
		var d: Vector2i = dd[1]
		var n := c + d
		if m1.room[n.y * 8 + n.x] == FloorPlan.HALL:
			var in_strip := Floors.cell_center(n) - Vector3(d.x, 0, d.y) * (Floors.CELL / 2 - 0.4)
			if Floors.cell_of(m1, in_strip) != c:
				strip_ok = false
	_check(strip_ok, "the part of a room that reaches into a hallway cell still counts as that room")
	var route := Floors.path(m1, Vector2i(0, 0), Vector2i(7, 7))
	var steps_ok := route.size() > 1 and route[0] == Vector2i(0, 0) and route[-1] == Vector2i(7, 7)
	for i in range(1, route.size()):
		if not Floors.open_between(m1, route[i - 1], route[i] - route[i - 1]):
			steps_ok = false
	_check(steps_ok, "pathfinding finds a route through open doorways (%d cells)" % route.size())
	var nxt := Floors.next_step(m1, Floors.cell_center(Vector2i(0, 0)), Floors.cell_center(Vector2i(7, 7)))
	_check(nxt == Floors.cell_center(route[1]), "specimens heading home step to the next cell on the route")
	print("Elevator:")
	var stand: Vector3 = Level.roof_cab.zone_c + Vector3(0, -0.95, 0)
	p.global_position = Vector3(-5, 0.05, -3)
	request_travel.rpc_id(1, 0)
	_check(active_floor == -1 and Level.floor_of(p.global_position.y) == 0, "standing outside the elevator, the button does nothing")
	p.global_position = stand
	request_travel.rpc_id(1, 0)
	_check(active_floor == -1 and Level.floor_of(p.global_position.y) == 0, "it won't run until the day's clock starts")
	tick_run(FIRST_BRIEFING_SECONDS + 1.0)
	_check(phase == Phase.PLAYING, "the day starts after the briefing")
	_check(specimens().size() == 0 and active_floor == -1, "before anyone rides down no floor exists and no specimens are out")
	request_travel.rpc_id(1, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(active_floor == 0 and Level.floor_of(p.global_position.y) == 1 and Floors.in_zone(floor_info.cab, p.global_position),
		"the crew rides down and arrives inside floor 10's elevator")
	var counts := {}
	var on_floor := true
	for s in specimens():
		if s.is_cart:
			continue
		counts[s.species] = counts.get(s.species, 0) + 1
		if absf(s.global_position.y - (Floors.EXP_Y + 1.0)) > 1.5:
			on_floor = false
	_check(counts == Floors.counts(0), "the floor is stocked with its mix %s" % str(counts))
	var near_cab := carts().size() == 2
	for c in carts():
		near_cab = near_cab and c.global_position.distance_to(floor_info.cab.zone_c) < 16.0 and c.spec.label == "Mail cart"
	_check(near_cab, "two mail carts wait in the hallway by the office tower's elevator")
	_check(on_floor, "every specimen starts standing on the floor")
	var ray := PhysicsRayQueryParameters3D.create(floor_info.cells[3] + Vector3(0, 2, 0), floor_info.cells[3] + Vector3(0, -2, 0))
	var ray_skip: Array[RID] = []   # (exclude hands back a copy, so build the list and assign it)
	for sp in specimens_root.get_children():   # (including ones freed this frame, which still have bodies)
		ray_skip.append((sp as CollisionObject3D).get_rid())   # a specimen standing on that cell would block the ray (random spawns made this test flaky)
	for c in players_root.get_children():
		ray_skip.append((c as Player).get_rid())
	ray.exclude = ray_skip
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(ray)
	_check(not floor_hit.is_empty() and absf(floor_hit.position.y - Floors.EXP_Y) < 0.1, "there is solid floor under the floor%s" % (
		"" if floor_hit.is_empty() else " (hit %s at y %.2f)" % [floor_hit.collider.name, floor_hit.position.y]))
	# The built floor: doorways are open, walls are solid, and no furniture sits on a spawn spot.
	var fp: Dictionary = floor_info.maze
	var space := get_world_3d().direct_space_state
	var skip: Array[RID] = []
	for sp in specimens():
		skip.append(sp.get_rid())
	for pl in players_root.get_children():
		skip.append((pl as CollisionObject3D).get_rid())
	var doors_clear := true
	for dd in fp.doors:
		var a := Floors.cell_center(dd[0], Floors.EXP_Y + 1.0)
		var b := Floors.cell_center(dd[0] + dd[1], Floors.EXP_Y + 1.0)
		for lift in [0.0, 0.8]:
			var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, lift, 0), b + Vector3(0, lift, 0))
			q.exclude = skip
			if not space.intersect_ray(q).is_empty():
				doors_clear = false
	_check(doors_clear, "you can walk straight through every doorway on the floor (%d doorways)" % fp.doors.size())
	var walled := 0
	var leaks := 0
	for y in fp.h:
		for x in fp.w:
			var c := Vector2i(x, y)
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var n: Vector2i = c + d
				if n.x >= fp.w or n.y >= fp.h or Floors.open_between(fp, c, d):
					continue
				walled += 1
				var q := PhysicsRayQueryParameters3D.create(Floors.cell_center(c, Floors.EXP_Y + 1.0), Floors.cell_center(n, Floors.EXP_Y + 1.0))
				q.exclude = skip
				if space.intersect_ray(q).is_empty():
					leaks += 1
	_check(walled > 0 and leaks == 0, "where the plan has a wall there is a real wall (%d checked, %d gaps)" % [walled, leaks])
	var spots_clear := true
	for spot in floor_info.cells:
		var q := PhysicsRayQueryParameters3D.create(spot + Vector3(0, 1.5, 0), spot + Vector3(0, -2, 0))
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty() or absf(hit.position.y - Floors.EXP_Y) > 0.1:
			spots_clear = false
	_check(spots_clear, "no furniture stands on a spot where specimens appear")
	_check(int(floor_info.parts.props) > 20 and floor_info.parts.signs.size() == fp.doors.size(),
		"rooms are furnished (%d pieces) and every doorway has a sign" % int(floor_info.parts.props))
	print("Stairwell:")
	var reach_ok := true
	for item in Props.ITEMS:
		if Props.reach(item) > Props.MAX_REACH:
			reach_ok = false
			print("    %s reaches %.2f m" % [item, Props.reach(item)])
	var biggest := 0.0
	for sp in Specimen.SPECIES:
		biggest = maxf(biggest, float(Specimen.SPECIES[sp].size) / 2)
	_check(reach_ok and SPAWN_JITTER + biggest <= Floors.CELL / 2 - Props.MAX_REACH,
		"furniture stays close to the walls, so specimens never appear inside it")
	var top := Floors.site_floors(0)
	_check(Floors.stair_target(top[0], -1) == Floors.ROOF and Floors.stair_target(top[0], 1) == top[1]
		and Floors.stair_target(top[-1], 1) == Floors.NO_FLOOR and Floors.stair_target(Floors.site_floors(1)[0], 1) == Floors.site_floors(1)[1],
		"stairs lead one floor down or up in the same building, and up to the roof from the top floor")
	_check(not floor_info.stairs.is_empty(), "the floor has a stairwell you can stand in")
	_check(stairs_problem(p, 1) != "", "outside the stairwell the stairs do nothing")
	var stair_c: Vector3 = floor_info.stairs.zone_c
	p.global_position = stair_c + Vector3(0.3, -0.95, 0.2)
	var hauler := specimen_spawner.spawn(["ST1", "skitter", stair_c + Vector3(-0.5, -0.4, 0.5)]) as Specimen
	_check(stairs_problem(p, 1) == "" and stairs_problem(p, -1) == "", "in the stairwell you can go down a floor, or up to the roof from the top floor")
	var buddy3 := player_spawner.spawn([3]) as Player
	buddy3.global_position = Floors.cell_center(Vector2i(0, 0), Floors.EXP_Y + 0.05)
	_check(stairs_problem(p, 1).contains("1 missing"), "you can't change floors while a crewmate on this floor is outside the stairwell")
	_check(stairs_problem(p, -1) == "", "but you can still climb to the roof (the floor stays open for them)")
	buddy3.global_position = stair_c + Vector3(-0.6, -0.95, -0.6)
	var before_seed := floor_seed
	var came_along: Array[Specimen] = []
	for sp in specimens():
		if in_stairwell(sp.global_position):
			came_along.append(sp)
	request_stairs.rpc_id(1, 1)
	_check(active_floor == top[1] and floor_seed != before_seed, "taking the stairs down opens the next floor")
	_check(in_stairwell(p.global_position), "the crew arrives in the new floor's stairwell")
	# (A real crewmate's own game moves them when the teleport arrives; here we do it by hand.)
	buddy3.global_position = floor_info.stairs.zone_c + Vector3(-0.6, -0.95, -0.6)
	_check(is_instance_valid(hauler) and not hauler.is_queued_for_deletion() and in_stairwell(hauler.global_position),
		"loot standing in the stairwell comes along")
	var crowded := false
	for sp in specimens():
		var near_stairs := sp.global_position.distance_to(floor_info.stairs.zone_c)
		if sp.species == "sparker":   # Sparkers live by the breaker and never chase: just not on top of the stairs
			if near_stairs < Specimen.ZAP_RADIUS * 2.0:
				crowded = true
		elif not came_along.has(sp) and not sp.is_cart and near_stairs < 12.0:
			crowded = true
	_check(not crowded, "no specimens are waiting right at the bottom of the stairs")
	request_stairs.rpc_id(1, -1)
	_check(active_floor == top[0] and in_stairwell(p.global_position), "and the stairs go back up a floor")
	buddy3.queue_free()
	if is_instance_valid(hauler):
		hauler.queue_free()
	await get_tree().physics_frame
	print("Room doors and the breaker box:")
	for sp in specimens():
		sp.free()   # the floor's own specimens wander at random; these checks place their own
	var mz: Dictionary = floor_info.maze
	var rdl: Array = floor_info.parts.doors
	var all_open: bool = rdl.size() == mz.doors.size() and rdl.size() > 0
	for i in rdl.size():
		all_open = all_open and room_doors[i] == 0 and (rdl[i].shape as CollisionShape3D).disabled
	_check(all_open, "every doorway has a door, and they all start open (%d doors)" % rdl.size())
	var swing_ok := true
	for i in rdl.size():
		var leaf: Node3D = (rdl[i].hinge as Node3D).get_child(0)
		var od: Vector2i = mz.doors[i][1]
		var off: Vector3 = leaf.global_position - (rdl[i].centre as Vector3)
		swing_ok = swing_ok and off.dot(Vector3(od.x, 0, od.y)) < -0.5
	_check(swing_ok, "open doors swing into their room, out of the hallway")
	var di := -1
	for r in mz.rooms:
		if r.doors.size() == 1 and di < 0:
			for k in mz.doors.size():
				if mz.doors[k][0] == r.doors[0][0] and mz.doors[k][1] == r.doors[0][1]:
					di = k
	var dcell: Vector2i = mz.doors[di][0]
	var ddir: Vector2i = mz.doors[di][1]
	var dc: Vector3 = rdl[di].centre
	var outward := Vector3(ddir.x, 0, ddir.y)
	p.global_position = Vector3(dc.x, Floors.EXP_Y + 0.05, dc.z) + outward * 1.3
	_check(room_door_near(p.global_position) == di, "standing in front of a door, E reaches that door")
	var blocker := specimen_spawner.spawn(["RD1", "skitter", dc]) as Specimen
	_check(room_door_problem(di) != "", "a door won't close on something standing in the doorway")
	blocker.free()
	_check(room_door_problem(di) == "", "with the doorway clear it can close")
	request_room_door.rpc_id(1, di)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(room_door_closed(di) and not (rdl[di].shape as CollisionShape3D).disabled, "E closes it, and the closed door is solid")
	_check(Sfx.last == "door_close", "and it shuts with a sound everyone hears")
	var dq := PhysicsRayQueryParameters3D.create(dc + outward * 1.0, dc - outward * 1.0)
	_check(not get_world_3d().direct_space_state.intersect_ray(dq).is_empty(), "nothing gets through a closed doorway")
	_check(not Floors.open_between(mz, dcell, ddir) and Floors.open_between(mz, dcell, ddir, true),
		"a closed door cuts the route for specimens, but a hunter still plans through it")
	_check(Floors.path(mz, dcell, Vector2i(0, 0)).is_empty() and not Floors.path(mz, dcell, Vector2i(0, 0), true).is_empty(),
		"a one-door room is shut off while its door is closed")
	var basher := specimen_spawner.spawn(["RD2", "stalker", dc - outward * 1.0]) as Specimen
	await get_tree().physics_frame
	_tick_danger(1.0)
	_check(room_door_closed(di), "a Stalker pounding on it for a moment doesn't get through yet")
	_tick_danger(ROOM_DOOR_FORCE)
	_check(not room_door_closed(di) and Floors.open_between(mz, dcell, ddir), "after %d seconds of pounding it smashes the door open" % int(ROOM_DOOR_FORCE))
	basher.free()
	request_room_door.rpc_id(1, di)
	request_room_door.rpc_id(1, di)
	_check(not room_door_closed(di), "E again opens it")
	var bk: Dictionary = floor_info.parts.breaker
	_check(not bk.is_empty() and FloorPlan.POWER_ROOMS.has(mz.rooms[bk.room].kind) and bk.room == FloorPlan.power_room(mz),
		"the floor has a breaker box in its %s" % (FloorPlan.room_label(mz, bk.room) if not bk.is_empty() else "(none)"))
	var util_ok := true
	for f in Floors.LIST.size():
		for sd in 3:
			var ufp := Floors.plan_for(f, 900 + sd * 13 + f)
			util_ok = util_ok and FloorPlan.power_room(ufp) >= 0 and ufp.rooms[FloorPlan.power_room(ufp)].kind != "stairwell"
	_check(util_ok, "every floor in every building has a utility room to hold its breaker box")
	p.global_position = Vector3(bk.pos.x, Floors.EXP_Y + 0.05, bk.pos.z)
	_check(near_breaker(p.global_position) and room_door_near(p.global_position) == -1 or near_breaker(p.global_position),
		"standing at the breaker box, E reaches it")
	ambience.update(0.25)
	var site_bed: String = Ambience.BEDS[int(Floors.LIST[active_floor].site)]
	_check(ambience.bed == site_bed, "on the floor you hear the building's own background sound (%s)" % ambience.bed)
	var taps := 0
	var machines := 0
	var rooms_play := true
	for rs in ambience.rooms:
		rooms_play = rooms_play and (rs.player as AudioStreamPlayer3D).playing and not (rs.player as AudioStreamPlayer3D).stream_paused
		if rs.needs_power:
			machines += 1
		else:
			taps += 1
	_check(taps >= 2 and rooms_play and ambience.rooms.size() <= Ambience.MAX_ROOMS,
		"rooms make their own noise: taps drip in both restrooms (%d rooms with sound, %d machines)" % [ambience.rooms.size(), machines])
	var p_was := p.global_position
	p.global_position = Vector3(0, 0.5, 0)
	ambience.update(0.25)
	_check(ambience.bed == "", "up in our building the floor's background sound stops")
	p.global_position = p_was
	ambience.update(0.25)
	var knocks := ambience.shots
	ambience.distant_knock()
	_check(ambience.shots == knocks + 1, "now and then a pipe knocks somewhere in the walls")
	Sfx.last = ""
	request_breaker.rpc_id(1)
	_update_light()
	ambience.update(0.25)
	var machines_quiet := true
	var taps_run := true
	for rs in ambience.rooms:
		var rp := rs.player as AudioStreamPlayer3D
		if rs.needs_power:
			machines_quiet = machines_quiet and rp.stream_paused
		else:
			taps_run = taps_run and not rp.stream_paused
	_check(ambience.bed == (site_bed if Ambience.WET.has(site_bed) else Ambience.DARK) and machines_quiet and taps_run,
		"with the power off the hum and the machines die away, and only a low rumble and the water are left")
	_check(not power and not (floor_info.lights[0] as OmniLight3D).visible, "E at the breaker cuts the floor's lights")
	_check(Sfx.last == "breaker_off", "and you hear the breaker clunk off")
	p.torch_on = false
	_check(hunt_range_for(p) == DARK_HUNT_RANGE, "in the dark a Stalker only finds you up close (%d m)" % int(DARK_HUNT_RANGE))
	var far_cell := Vector3.INF
	for cc in floor_info.cells:
		var dd2: float = (cc as Vector3).distance_to(p.global_position)
		if dd2 > DARK_HUNT_RANGE + 3.0 and dd2 < LIT_HUNT_RANGE - 3.0:
			far_cell = cc
	var seeker := specimen_spawner.spawn(["RD3", "stalker", far_cell]) as Specimen
	await get_tree().physics_frame
	_check(seeker._hunt_target() == null, "a Stalker %.0f m away loses you in the dark" % far_cell.distance_to(p.global_position))
	p.torch = Player.TORCH_SECONDS
	p.torch_on = true
	_check(seeker._hunt_target() == p, "switch your flashlight on and it finds you again")
	p.torch_on = false
	seeker.free()
	request_breaker.rpc_id(1)
	_update_light()
	_check(power and (floor_info.lights[0] as OmniLight3D).visible and hunt_range_for(p) == Specimen.HUNT_RANGE, "E again brings the lights back")
	ambience.update(0.25)
	var machines_back := true
	for rs in ambience.rooms:
		machines_back = machines_back and not (rs.player as AudioStreamPlayer3D).stream_paused
	_check(ambience.bed == site_bed and machines_back, "and the hum and the machines come back with them")
	print("Music:")
	var tl_was := time_left
	time_left = DAY_SECONDS
	music.update(0.25)
	_check(music.track == Music.FLOOR and music.playing(), "searching a floor, a quiet, sparse piece plays (%s)" % music.track)
	time_left = DAY_SECONDS * (1.0 - Music.LATE) - 1.0
	music.update(0.25)
	_check(music.track == Music.DANGER and music.playing(), "as midnight closes in the music turns tense (%s)" % music.track)
	time_left = DAY_SECONDS
	request_breaker.rpc_id(1)
	_update_light()
	music.update(0.25)
	_check(music.track == Music.DANGER, "and it turns tense in the dark when the power is cut")
	request_breaker.rpc_id(1)
	_update_light()
	music.update(0.25)
	_check(power and music.track == Music.FLOOR, "lights back on, the quiet piece comes back")
	p.global_position = Vector3(0, 0.5, 0)
	music.update(0.25)
	_check(music.track == Music.HOME and music.playing(), "back in our building the calm home piece plays")
	p.global_position = p_was
	music.update(0.25)
	time_left = tl_was
	var mbus := Music.bus_index()
	var muted_now := music.toggle_mute()
	_check(muted_now and AudioServer.is_bus_mute(mbus) and not AudioServer.is_bus_mute(0), "M mutes the music without muting anything else")
	music.toggle_mute()
	_check(not AudioServer.is_bus_mute(mbus), "and M again brings it back")
	print("Carts:")
	for c in carts():
		c.free()
	_spawn_carts(active_floor)
	await get_tree().physics_frame
	var cart := carts()[0]
	for c in carts():   # the one further down the hallway, so the other cart isn't in its way
		if c.global_position.z > cart.global_position.z:
			cart = c
	for i in 20:
		await get_tree().physics_frame
	var rest_y := cart.global_position.y
	_check(absf(rest_y - (Floors.EXP_Y + Specimen.CART_SIZE.y / 2)) < 0.1, "a cart rests on its wheels on the floor")
	_check(carry_speed_factor(1) == 1.0 and Specimen.CART_EMPTY_KG < float(Specimen.SPECIES.skitter.mass), "an empty cart is lighter to push than a Skitter is to carry")
	p.global_position = Vector3(cart.global_position.x, Floors.EXP_Y + 0.05, cart.global_position.z - 1.6)
	p.velocity = Vector3.ZERO
	p.rotation.y = PI   # facing +Z, down the hallway
	p.head.rotation.x = 0.0
	await get_tree().physics_frame
	request_grab.rpc_id(1, String(cart.name), true)
	_check(cart.held_by.size() == 1 and held_spec_of(1) == cart, "right click grabs the cart's push bar")
	var start_z := cart.global_position.z
	for i in 40:
		p.global_position.z += 0.06
		await get_tree().physics_frame
	_check(cart.global_position.z - start_z > 1.6 and absf(cart.global_position.y - rest_y) < 0.1,
		"walking pushes it along the floor; it is never lifted (moved %.1f m)" % (cart.global_position.z - start_z))
	request_grab.rpc_id(1, String(cart.name), false)
	var cargo1 := specimen_spawner.spawn(["RC1", "brute", cart.global_position + Vector3(0.9, 0.4, 0)]) as Specimen
	cargo1.stun_left = 6.0
	for i in 4:
		await get_tree().physics_frame
	_check(cargo1.riding == cart and cart.load_n == 1 and cargo1.freeze, "a stunned Brute left beside it gets strapped on")
	var stun_before := cargo1.stun_left
	await _wait(1.0)
	_check(stun_before - cargo1.stun_left < 0.75 and cargo1.riding == cart, "strapped down, its stun wears off at half speed")
	p.global_position = Vector3(cart.global_position.x, Floors.EXP_Y + 0.05, cart.global_position.z - 1.6)
	await get_tree().physics_frame
	request_grab.rpc_id(1, String(cart.name), true)
	var with_brute := carry_speed_factor(1)
	var brute_alone := clampf(1.0 / (1.0 + float(Specimen.SPECIES.brute.mass) / (35.0 * Shop.carry_strength(upgrades))), 0.35, 1.0)
	_check(with_brute > brute_alone + 0.1, "pushing a Brute on a cart is much faster than carrying it (%.2f vs %.2f)" % [with_brute, brute_alone])
	start_z = cart.global_position.z
	for i in 30:
		p.global_position.z += 0.06
		await get_tree().physics_frame
	var rel := cargo1.global_position - cart.global_position
	_check(cart.global_position.z - start_z > 1.0 and Vector2(rel.x, rel.z).length() < 0.5 and rel.y > 0.0,
		"the Brute rides along on top (cart moved %.1f m, Brute %.2f m off centre)" % [cart.global_position.z - start_z, Vector2(rel.x, rel.z).length()])
	request_grab.rpc_id(1, String(cart.name), false)
	var light := specimen_spawner.spawn(["RC2", "skitter", cart.global_position + Vector3(-0.8, 0.4, 0)]) as Specimen
	var extra := specimen_spawner.spawn(["RC3", "skitter", cart.global_position + Vector3(0.0, 0.4, -1.2)]) as Specimen
	light.stun_left = 6.0
	extra.stun_left = 6.0
	for i in 4:
		await get_tree().physics_frame
	_check(light.riding == cart and cart.load_n == Specimen.CART_MAX and extra.riding == null, "it takes two; a third stays on the floor")
	request_stun.rpc_id(1, String(cart.name))
	_check(cart.stun_left == 0.0, "the prod does nothing to a cart")
	request_grab.rpc_id(1, String(light.name), true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(light.riding == null and not light.freeze and cart.load_n == 1, "grabbing a strapped specimen takes it off the cart")
	request_grab.rpc_id(1, String(light.name), false)
	cargo1.stun_left = 0.01
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(cargo1.riding == null and not cargo1.freeze, "a strapped specimen that wakes up gets off")
	cargo1.stun_left = 6.0
	for i in 3:
		await get_tree().physics_frame
	var bank0 := credits
	var earned0 := earned_today
	var deliv0 := delivered
	var queue0 := respawn_queue.duplicate(true)
	cart.global_position = Vector3(9.5, 0.6, 9.5)
	await _wait(0.3)
	_check(credits > bank0 and (not is_instance_valid(cargo1) or cargo1.is_queued_for_deletion()) and is_instance_valid(cart) and not cart.is_queued_for_deletion(),
		"wheel it into the pen: the cargo is sold, the cart stays")
	credits = bank0
	earned_today = earned0
	delivered = deliv0
	respawn_queue = queue0
	for sp in [light, extra, cart]:
		if is_instance_valid(sp):
			sp.free()
	var looks_ok := true
	for site in Specimen.CARTS.size():
		looks_ok = looks_ok and String(Specimen.CARTS[site].label) != ""
	_check(looks_ok and Specimen.CARTS[1].label == "Gurney" and Specimen.CARTS[2].label == "Shopping cart", "the hospital has gurneys and the mall has shopping carts")
	print("Sparker:")
	_check(Floors.sparkers(0) == 0 and Floors.sparkers(1) == 1 and Floors.sparkers(Floors.site_floors(3)[1]) == 2,
		"none on the first floor, one on most floors, two deep in the mall and the park")
	_spawn_by_power("sparker")
	var spk: Specimen = null
	for sp in specimens():
		if sp.species == "sparker":
			spk = sp
	var bk_room: int = floor_info.parts.breaker.room
	_check(spk != null and Floors.cell_of(floor_info.maze, spk.global_position) in _room_cells(bk_room),
		"it spawns in the room with the breaker box")
	var hp0 := hp_of(1)
	p.global_position = spk.global_position + Vector3(1.2, -0.95, 0)
	p.velocity = Vector3.ZERO
	spk.zap_cd = 0.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(spk.live() and spk.mood == 4 and hp_of(1) < hp0, "with the power on it shocks you up close (%d hp lost)" % roundi(hp0 - hp_of(1)))
	hp[1] = MAX_HP
	_place_near(p, spk)
	request_stun.rpc_id(1, String(spk.name))
	_check(spk.stun_left == 0.0, "the prod does nothing while the power is on")
	set_power.rpc(false)   # as if someone flipped the breaker
	_check(not power and not spk.live(), "cut the power and it goes dead")
	hp0 = hp_of(1)
	spk.zap_cd = 0.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(hp_of(1) == hp0 and spk.mood != 4, "dead, it doesn't shock anyone")
	_place_near(p, spk)
	request_stun.rpc_id(1, String(spk.name))
	_check(spk.stun_left > 0.0, "and now the prod stuns it")
	request_grab.rpc_id(1, String(spk.name), true)
	_check(1 in spk.held_by, "so you can carry it away")
	request_grab.rpc_id(1, String(spk.name), false)
	set_power.rpc(true)
	spk.stun_left = 0.0
	spk.global_position = Vector3(9.5, 1.0, 3.0)   # on the roof, outside the pen
	_check(power and not spk.live(), "on the roof there's no building power, so it's safe there")
	spk.free()
	hp[1] = MAX_HP
	print("Bloater:")
	_check(Floors.bloaters(0) == 0 and Floors.bloaters(1) == 1 and Floors.bloaters(Floors.site_floors(1)[0]) == 2,
		"none on the first floor, then one or two a floor")
	var blo1 := specimen_spawner.spawn(["BL1", "bloater", p.get_hold_point()]) as Specimen
	await get_tree().physics_frame
	request_grab.rpc_id(1, String(blo1.name), true)
	for i in 20:
		await get_tree().physics_frame
	_check(1 in blo1.held_by and not blo1.is_stunned() and blo1.global_position.distance_to(p.get_hold_point()) < 2.0,   # it tugs a little against one person's grip
		"one person can hold a Bloater even while it's awake (held %s, stunned %s, %.1f m away)"
		% [1 in blo1.held_by, blo1.is_stunned(), blo1.global_position.distance_to(p.get_hold_point())])
	var blo_stalker := specimen_spawner.spawn(["BL2", "stalker", blo1.global_position + Vector3(2.0, 0, 0)]) as Specimen
	var blo_bank := credits
	hp0 = hp_of(1)
	request_grab.rpc_id(1, String(blo1.name), false)
	_check(blo1.is_queued_for_deletion() and gas.size() == 1 and credits == blo_bank, "let go of it awake and it pops: the loot is gone")
	_check(blo_stalker.is_stunned(), "the burst knocks out a Stalker standing in it")
	await _wait(0.5)
	_check(hp_of(1) < hp0, "standing in the gas hurts (%d hp lost in half a second)" % roundi(hp0 - hp_of(1)))
	blo_stalker.free()
	gas.clear()
	hp[1] = MAX_HP
	var blo2 := specimen_spawner.spawn(["BL3", "bloater", p.get_hold_point()]) as Specimen
	await get_tree().physics_frame
	blo2.stun_left = 3.0
	request_grab.rpc_id(1, String(blo2.name), true)
	request_grab.rpc_id(1, String(blo2.name), false)
	_check(not blo2.is_queued_for_deletion() and gas.is_empty(), "a stunned Bloater is limp, so you can set it down")
	blo2.stun_left = 0.0
	_spawn_carts(active_floor)
	var blo_cart := carts()[0]
	blo2.global_position = blo_cart.global_position + Vector3(0.9, 0.5, 0)
	request_grab.rpc_id(1, String(blo2.name), true)
	request_grab.rpc_id(1, String(blo2.name), false)
	for i in 3:
		await get_tree().physics_frame
	_check(not blo2.is_queued_for_deletion() and blo2.riding == blo_cart, "set it down awake beside a cart and it rides instead of popping")
	await _wait(0.5)
	_check(blo2.riding == blo_cart, "and it stays on the cart while awake")
	for sp in [blo2]:
		sp.free()
	for c in carts():
		c.free()
	print("Copycat:")
	_check(Floors.copycats(0) == 0 and Floors.copycats(1) == 0 and Floors.copycats(Floors.site_floors(3)[1]) == 2,
		"none on the first two floors, then one or two a floor")
	var cc_home := p.global_position
	var cc_front := p.look_dir()
	cc_front.y = 0.0
	cc_front = cc_front.normalized()
	p.torch_on = false
	p.head.rotation = Vector3.ZERO
	hp[1] = MAX_HP
	var cc1 := specimen_spawner.spawn(["CC1", "copycat", cc_home + cc_front * 1.6 + Vector3(0, 0.6, 0)]) as Specimen
	await _wait(0.5)
	await get_tree().process_frame
	_check(cc1.hidden() and cc1.disguise.visible and not cc1.pivot.visible and hud.target_lbl.text == "",
		"it sits as a plain crate: no body, no name tag, nothing under the crosshair")
	_check(hp_of(1) == MAX_HP, "it won't bite while you're looking at it")
	p.torch = Player.TORCH_SECONDS
	var cc_to := cc1.global_position - p.cam.global_position   # look down at the crate so the beam lands on it
	p.head.rotation.x = -atan2(-cc_to.y, Vector2(cc_to.x, cc_to.z).length())
	p.toggle_torch()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(cc1.mood == 6, "a flashlight beam on it shows its eyes")
	p.torch_on = false
	p.head.rotation.x = 0.0
	p.head.rotation.y = PI
	await _wait(0.3)
	_check(hp_of(1) == MAX_HP - Specimen.BITE_DAMAGE and not cc1.hidden() and p.knock.length() > 1.0,
		"turn your back on it and it bites (%d hp) and shoves you" % roundi(MAX_HP - hp_of(1)))
	p.knock = Vector3.ZERO
	p.head.rotation = Vector3.ZERO
	var cc_d0 := cc1.global_position.distance_to(p.global_position)
	await _wait(1.5)
	_check(cc1.global_position.distance_to(p.global_position) > cc_d0 + 0.5 and not cc1.hidden(),
		"then it runs off (%.1f m to %.1f m, mood %d)" % [cc_d0, cc1.global_position.distance_to(p.global_position), cc1.mood])
	p.global_position = stand
	cc1.hide_t = 0.1
	await _wait(0.3)
	_check(cc1.hidden(), "once nobody is near it hides again")
	p.global_position = cc_home
	p.velocity = Vector3.ZERO
	cc1.global_position = cc_home + cc_front * 1.6 + Vector3(0, 0.6, 0)
	cc1.linear_velocity = Vector3.ZERO
	await _wait(0.2)
	request_stun.rpc_id(1, String(cc1.name))
	await get_tree().physics_frame
	_check(cc1.is_stunned() and not cc1.hidden(), "a prod on the right crate knocks it out of its disguise")
	request_grab.rpc_id(1, String(cc1.name), true)
	_check(1 in cc1.held_by, "and then it can be grabbed like any loot")
	request_grab.rpc_id(1, String(cc1.name), false)
	cc1.free()
	_spawn_mid_room("copycat")
	var cc2: Specimen = null
	for sp in specimens():
		if sp.species == "copycat":
			cc2 = sp
	await get_tree().physics_frame
	_check(cc2 != null and cc2.hidden() and cc2.global_position.distance_to(p.global_position) >= 11.0,
		"new ones start hidden in the middle of a room, away from the crew")
	if cc2:
		cc2.free()
	hp[1] = MAX_HP
	print("Burrower:")
	_check(Floors.burrowers(0) == 0 and Floors.burrowers(Floors.site_floors(0).back()) == 1
		and Floors.burrowers(Floors.site_floors(3).back()) == 2 and Floors.burrowers(Floors.site_floors(3)[0]) == 0,
		"only in the bottom floors of each building, two in the park's deepest")
	var bur_home := p.global_position
	var bur_front := p.look_dir()
	bur_front.y = 0.0
	bur_front = bur_front.normalized()
	var bur1 := specimen_spawner.spawn(["BU1", "burrower", bur_home + bur_front * 6.0 + Vector3(0, 0.45, 0)]) as Specimen
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame
	_check(bur1.underground() and bur1.mound.visible and not bur1.pivot.visible and bur1.collision_layer == 0,
		"it starts under the floor: only a bulge in the floor shows, and you walk right over it")
	request_stun.rpc_id(1, String(bur1.name))
	request_grab.rpc_id(1, String(bur1.name), true)
	_check(not bur1.is_stunned() and not 1 in bur1.held_by, "under the floor it can't be prodded or grabbed")
	for i in 60:   # walking pace back and forth
		p.global_position = bur_home + bur_front * (0.06 if i % 2 == 0 else 0.0)
		await get_tree().physics_frame
	_check(bur1.underground() and not bur1.dig_heard, "walking is quiet: it doesn't come")
	var bur_erupted := false
	for i in 240:   # sprinting on the spot
		p.global_position = bur_home + bur_front * (0.2 if i % 2 == 0 else 0.0)
		await get_tree().physics_frame
		if not bur1.underground():
			bur_erupted = true
			break
	p.global_position = bur_home
	p.velocity = Vector3.ZERO
	_check(bur_erupted and hp_of(1) == MAX_HP - Specimen.ERUPT_DAMAGE and p.knock.length() > 1.0,
		"run and it tunnels over and bursts up under you (%d hp)" % roundi(MAX_HP - hp_of(1)))
	p.knock = Vector3.ZERO
	hp[1] = MAX_HP
	request_stun.rpc_id(1, String(bur1.name))
	_check(bur1.is_stunned(), "once it's up, a prod knocks it out")
	bur1.stun_left = 0.0
	bur1.surface_t = 0.05
	await _wait(0.2)
	_check(bur1.underground(), "left alone, it digs back down")
	bur1.global_position = bur_home + bur_front * 8.0 + Vector3(0, 0.45, 0)
	for i in 4:   # a few running steps, then gone
		p.global_position = bur_home + bur_front * (0.2 if i % 2 == 0 else 0.0)
		await get_tree().physics_frame
	var bur_spot := p.global_position
	p.global_position = stand
	for i in 240:
		await get_tree().physics_frame
		if not bur1.underground():
			break
	_check(not bur1.underground() and Vector2(bur1.global_position.x - bur_spot.x, bur1.global_position.z - bur_spot.z).length() < 1.0
		and hp_of(1) == MAX_HP, "make noise and stop: it comes up where it heard you, and nobody gets hurt (%s, %.1f m off, %d hp)"
		% ["up" if not bur1.underground() else "still under", Vector2(bur1.global_position.x - bur_spot.x, bur1.global_position.z - bur_spot.z).length(), roundi(hp_of(1))])
	p.global_position = bur_home
	p.velocity = Vector3.ZERO
	bur1.dig()
	bur1.global_position = bur_home + bur_front * 10.0 + Vector3(0, 0.45, 0)
	bait_left = 1
	request_bait.rpc_id(1)
	await get_tree().process_frame
	_check(bait_left == 0 and baits.size() == 1 and bait_nodes.size() == 1, "drop Food Bait (G) and it lies on the floor")
	var bur_bait: Vector3 = baits[0][1]
	p.global_position = stand
	for i in 300:
		await get_tree().physics_frame
		if not bur1.underground():
			break
	_check(not bur1.underground() and Vector2(bur1.global_position.x - bur_bait.x, bur1.global_position.z - bur_bait.z).length() < 1.0
		and baits.is_empty() and bur1.surface_t > Specimen.SURFACE_TIME, "a Burrower smells it, comes up quietly and eats it, staying up longer")
	await get_tree().process_frame
	_check(bait_nodes.is_empty(), "the eaten bait is gone for everyone")
	p.global_position = bur_home
	p.velocity = Vector3.ZERO
	bur1.free()
	p.global_position = floor_info.stairs.zone_c + Vector3(0, -0.95, 0)
	p.global_position = floor_info.cab.zone_c + Vector3(0, -0.95, 0)
	await _wait(0.1)
	_check(travel_problem(p, 1) != "" and travel_problem(p, -1) == "", "from a floor the elevator only goes up")
	var buddy2 := player_spawner.spawn([2]) as Player
	buddy2.global_position = stand
	_check(travel_problem(buddy2, 1) != "" and travel_problem(buddy2, 0) == "",
		"someone on the roof can't open a second floor while the crew is on this one")
	buddy2.queue_free()
	await get_tree().physics_frame
	request_doors.rpc_id(1, true)
	await get_tree().physics_frame
	await get_tree().process_frame
	_check(doors[1] and not (floor_info.cab.door.get_child(0) as CollisionShape3D).disabled and floor_info.cab.door.visible,
		"closing the doors makes a solid door")
	request_doors.rpc_id(1, false)
	await get_tree().physics_frame
	await get_tree().process_frame
	_check(not doors[1] and (floor_info.cab.door.get_child(0) as CollisionShape3D).disabled, "opening them clears the way")
	var cargo := specimen_spawner.spawn(["C1", "skitter", floor_info.cab.zone_c + Vector3(0.5, -0.3, 0.4)]) as Specimen
	var left_behind := specimen_spawner.spawn(["C2", "skitter", floor_info.cells[5]]) as Specimen
	await get_tree().physics_frame
	request_travel.rpc_id(1, -1)
	await get_tree().physics_frame
	_check(Level.floor_of(p.global_position.y) == 0 and Floors.in_zone(Level.roof_cab, p.global_position),
		"riding up puts the crew in the roof elevator")
	_check(Floors.in_zone(Level.roof_cab, cargo.global_position) and not cargo.is_queued_for_deletion(),
		"loot that was in the elevator comes up with them")
	_check(active_floor == -1 and (not is_instance_valid(left_behind) or left_behind.is_queued_for_deletion()) and floor_info.is_empty(),
		"everything left on the floor is gone, and the floor is closed")
	cargo.queue_free()
	for s in specimens():
		s.queue_free()
	await get_tree().physics_frame
	p.global_position = Vector3(-5, 0.05, -3)
	p.rotation.y = 0.0
	p.head.rotation.x = -0.3
	await _wait(0.3)
	specimen_spawner.spawn(["T1", "skitter", p.get_hold_point()])
	await get_tree().physics_frame
	var s := specimens_root.get_node("T1") as Specimen
	print("Struggle rules (skitter):")
	s.stun_left = 6.0
	s.held_by = PackedInt32Array([1])
	await _wait(2.5)
	_check(1 in s.held_by, "a stunned specimen stays in one player's hands")
	_check(s.global_position.distance_to(p.get_hold_point()) < 1.0, "it hangs at the hold point (%.2fm off)"
		% s.global_position.distance_to(p.get_hold_point()))
	s.stun_left = 0.0
	var t := 0.0
	while 1 in s.held_by and t < 5.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	_check(not 1 in s.held_by, "awake, it breaks free from one player (took %.1fs)" % t)
	var buddy := Player.new()   # a second crew member who stands still
	buddy.setup(999, self)
	players_root.add_child(buddy)
	buddy.global_position = p.global_position + Vector3(0.7, 0, 0)
	buddy.rotation.y = 0.0
	buddy.head.rotation.x = -0.3
	await get_tree().physics_frame
	s.global_position = p.get_hold_point()
	s.linear_velocity = Vector3.ZERO
	s.stun_left = 0.0
	s.held_by = PackedInt32Array([1, 999])
	await _wait(3.0)
	_check(1 in s.held_by and 999 in s.held_by, "awake, two players can hold it")
	print("Roof:")
	var q := PhysicsRayQueryParameters3D.create(Vector3(Level.ROOF_HALF - 1.0, 5, 9.5), Vector3(Level.ROOF_HALF - 1.0, -5, 9.5))
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	_check(not hit.is_empty() and absf(hit.position.y) < 0.1,
		"the roof deck extends to %.0f m (was %.0f): you can stand at its new edge" % [Level.ROOF_HALF * 2, Level.HALF * 2])
	print("Ledger:")
	s.held_by = PackedInt32Array()
	s.stun_left = 5.0
	s.global_position = Vector3(9.5, 1.0, 9.5)
	await _wait(0.3)
	_check(credits == 40 and delivered == 1, "pen turns it into $40 in the ledger (credits=%d)" % credits)
	_check(not is_instance_valid(s) or s.is_queued_for_deletion(), "the physics object is gone after delivery")
	_check(respawn_queue.size() == 1, "a replacement skitter is queued")
	print("Run structure:")
	_check(earned_today == 40, "a delivery also counts toward today's quota (earned_today=%d)" % earned_today)
	var qs := [quota_for(1), quota_for(2), quota_for(3), quota_for(4)]
	_check(qs == FIRST_QUOTAS and qs[0] < qs[1] and qs[1] < qs[2] and qs[2] < qs[3], "quotas rise every day %s" % str(qs))
	var q_rising := true
	for d in range(1, 80):
		var a := quota_for(d)
		var b := quota_for(d + 1)
		if b < a or a % QUOTA_STEP != 0 or a <= 0:
			q_rising = false
	_check(q_rising, "the quota never stops climbing and stays a round number (day 5 $%d, day 10 $%d, day 20 $%d)" % [
		quota_for(5), quota_for(10), quota_for(20)])
	_check(quota_for(5) > quota_for(4) and quota_for(1000) > 0 and quota_for(0) == quota_for(1),
		"there is no last day: day 5 still has a bigger quota, and silly day numbers are safe")
	new_run(0.1)
	_check(day == 1 and phase == Phase.BRIEFING and credits == 0 and earned_today == 0 and delivered == 0,
		"a new run starts at day 1 with an empty bank")
	_check(specimens().size() == 0 and active_floor == -1, "a new run starts with the elevator parked on the roof")
	tick_run(0.2)
	_check(phase == Phase.PLAYING and time_left == DAY_SECONDS, "after the briefing the clock starts at %s" % fmt_clock(DAY_SECONDS))
	tick_run(10.0)
	_check(is_equal_approx(time_left, DAY_SECONDS - 10.0), "the clock counts down")
	earned_today = quota() - 1
	time_left = 0.1
	tick_run(0.2)
	_check(phase == Phase.LOST, "one dollar short of the quota at the buzzer: overrun")
	specimen_spawner.spawn(["T2", "skitter", Vector3(9.5, 1.0, 9.5)])
	var bank_before := credits
	await _wait(0.3)
	var t2 := specimens_root.get_node_or_null("T2")
	_check(credits == bank_before and t2 != null and not t2.is_queued_for_deletion(), "no payouts once the run is over")
	new_run()
	await get_tree().physics_frame
	_check(day == 1 and phase == Phase.BRIEFING and credits == 0 and specimens().size() == 0,
		"a fresh run starts on day 1 with an empty bank and no specimens")
	phase = Phase.PLAYING
	earned_today = quota()
	credits = 340
	time_left = 0.1
	tick_run(0.2)
	_check(phase == Phase.SUMMARY and day == 1, "quota met: the day ends with a summary")
	p.global_position = Vector3(0, Floors.EXP_Y + 0.05, 0)   # the crew is still down in the building
	p.charges = 0
	tick_run(SUMMARY_SECONDS + 0.1)
	_check(day == 2 and phase == Phase.BRIEFING and earned_today == 0 and quota() == FIRST_QUOTAS[1],
		"day 2 starts fresh with a bigger quota ($%d)" % quota())
	_check(credits == 340, "the bank carries over between days")
	_check(specimens().size() == 0 and active_floor == -1, "the next day starts with the floors closed")
	_check(Level.floor_of(p.global_position.y) == 0 and p.charges == p.max_charges(),
		"the crew is back on the roof with full prods")
	day = FIRST_QUOTAS.size()
	phase = Phase.PLAYING
	earned_today = quota()
	time_left = 0.1
	tick_run(0.2)
	_check(phase == Phase.SUMMARY and days_survived() == 4, "meeting the day 4 quota doesn't end the run: 4 days survived")
	tick_run(SUMMARY_SECONDS + 0.1)
	_check(day == 5 and phase == Phase.BRIEFING and quota() == quota_for(5) and quota() > FIRST_QUOTAS[-1],
		"day 5 starts with a bigger quota ($%d)" % quota())
	best_days = 2
	tick_run(BRIEFING_SECONDS + 0.1)
	earned_today = 0
	time_left = 0.1
	tick_run(0.2)
	_check(phase == Phase.LOST and days_survived() == 4, "missing the day 5 quota ends the run with 4 days survived")
	_check(best_days == 4 and new_record, "beating this computer's best run is a new record (best %d)" % best_days)
	_broadcast("again")
	_check(best_days == 4 and new_record, "the same run isn't counted twice")
	new_run(0.1)
	_check(not new_record and best_days == 4, "a new run clears the record banner but keeps the best")
	net_clock(5.0, 77.0)
	_check(phase_t == 5.0 and time_left == 77.0, "clock corrections from the host are applied")
	print("Specimen tempers:")
	new_run(0.1)
	tick_run(0.2)
	p.global_position = Vector3(0, 0.2, 0)
	p.rotation = Vector3.ZERO
	p.head.rotation = Vector3.ZERO
	_check(Specimen.skittish_radius(1) < Specimen.skittish_radius(2), "Skittish: a lone player can get closer than a group can")
	_check(not Specimen.shy_frozen(0) and Specimen.shy_frozen(1), "Shy: one flashlight beam freezes it, being looked at doesn't")
	var skit := specimen_spawner.spawn(["K1", "skitter", Vector3(0, 0.5, 3.0)]) as Specimen
	await get_tree().physics_frame
	_check(skit._plan_skittish().x != INF and skit._plan_skittish().z > 0.0, "Skittish: one player at 3m still makes it run (directly away)")
	skit.global_position = Vector3(0, 0.5, 6.5)
	_check(skit._plan_skittish().x == INF, "Skittish: one player at 6.5m does not scare it (you can walk up alone)")
	var p2 := player_spawner.spawn([2]) as Player
	p2.global_position = Vector3(2, 0.2, 0)
	await get_tree().physics_frame
	_check(skit._plan_skittish().x != INF, "Skittish: with two players at 6.5m it bolts")
	p2.queue_free()
	await get_tree().physics_frame
	skit.queue_free()
	var bru := specimen_spawner.spawn(["K2", "brute", Vector3(0, 0.7, 2.0)]) as Specimen
	await get_tree().physics_frame
	_check(bru._plan_territorial(0.1).x == INF and bru.provoked_by == 0, "Territorial: ignores a player standing right next to it")
	request_stun.rpc_id(1, "K2")
	_check(bru.provoked_by == 1, "Territorial: the player who stunned it becomes its target")
	bru.stun_left = 0.0
	bru.global_position = Vector3(0, 0.7, 8.0)
	var charge := bru._plan_territorial(0.1)
	_check(charge.z < 0.0 and bru.mood == 1, "Territorial: once awake it charges at the stunner (enraged)")
	_check(charge.length() > float(Specimen.SPECIES.brute.speed), "Territorial: it charges faster than it normally walks")
	_check(charge.length() < Player.WALK, "Territorial: but a walking player can still outrun a charge (%.1f vs %.1f)" % [charge.length(), Player.WALK])
	bru.global_position = Vector3(0, 0.7, 1.0)
	bru._plan_territorial(0.1)
	_check(p.knock.length() > 1.0 and bru.provoked_by == 0, "Territorial: it slams the stunner on contact, then calms down")
	p.knock = Vector3.ZERO
	bru.queue_free()
	var gl := specimen_spawner.spawn(["K3", "glimmer", Vector3(0, 1.8, -6.0)]) as Specimen
	await get_tree().physics_frame
	p.torch_on = false
	_check(gl.lit_by() == 0 and gl._plan_shy().length() > 1.0 and gl.mood != 2, "Shy: staring at it with the flashlight off does nothing, it runs")
	p.torch = Player.TORCH_SECONDS
	p.toggle_torch()
	_check(p.torch_on and gl.lit_by() == 1, "Shy: switch the flashlight on (F) and the beam is on it")
	_check(gl._plan_shy() == Vector3.ZERO and gl.mood == 2, "Shy: caught in one beam it freezes solid")
	p.head.rotation.y = 0.5
	_check(gl.lit_by() == 0 and gl._plan_shy().length() > 1.0, "Shy: swing the beam off it and it runs again")
	p.head.rotation = Vector3.ZERO
	var screen := StaticBody3D.new()
	var screen_shape := CollisionShape3D.new()
	var screen_box := BoxShape3D.new()
	screen_box.size = Vector3(4, 4, 0.3)
	screen_shape.shape = screen_box
	screen.add_child(screen_shape)
	world_node.add_child(screen)
	screen.global_position = Vector3(0, 1.5, -3.0)
	await get_tree().physics_frame
	_check(gl.lit_by() == 0, "Shy: a wall between the beam and the Glimmer blocks the light")
	screen.queue_free()
	await get_tree().physics_frame
	torch_charge[1] = 0.0
	_check(gl.lit_by() == 0, "Shy: the host keeps its own battery count; a flat battery freezes nothing even if the switch says on")
	torch_charge[1] = Player.TORCH_SECONDS
	_check(is_equal_approx(Player.step_torch(true, 10.0, 4.0), 6.0) and Player.step_torch(true, 1.0, 4.0) == 0.0,
		"the flashlight battery drains one second per second and stops at empty")
	_check(is_equal_approx(Player.step_torch(false, 10.0, 4.0), 10.0 + 4.0 * Player.TORCH_RECHARGE)
		and Player.step_torch(false, Player.TORCH_SECONDS, 9.0) == Player.TORCH_SECONDS, "switched off it slowly charges back up, never past full")
	p.torch = 0.4
	p.torch_on = false
	p.toggle_torch()
	_check(not p.torch_on, "an almost flat flashlight won't switch on")
	p.torch = 0.01
	p.torch_on = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(not p.torch_on, "the flashlight switches itself off when the battery runs out")
	p.torch = Player.TORCH_SECONDS
	p.reset_for_day()
	_check(not p.torch_on and p.torch == Player.TORCH_SECONDS, "a new day starts with the flashlight off and fully charged")
	gl.queue_free()
	await get_tree().physics_frame
	print("Glimmer chase, explosion, and homing:")
	p.global_position = Vector3(14.0, 0.2, 9.5)
	var runner := specimen_spawner.spawn(["K6", "glimmer", Vector3(16.5, 0.5, 9.5)]) as Specimen
	await get_tree().physics_frame
	await get_tree().physics_frame
	var heading := runner.open_heading(Vector3.RIGHT)
	_check(heading.x < 0.5 and heading.length() > 0.99, "a fleeing specimen with a roof edge right ahead turns along it (heading x = %.2f, not 1.0)" % heading.x)
	_check(float(Specimen.SPECIES.glimmer.speed) > Player.SPRINT * 1.2, "the Glimmer is faster than a sprint (%.0f vs %.0f)" % [Specimen.SPECIES.glimmer.speed, Player.SPRINT])
	runner.queue_free()
	p.global_position = Vector3(0, 0.2, 0)
	var gb := specimen_spawner.spawn(["K4", "glimmer", Vector3(0, 1.0, 2.0)]) as Specimen
	await get_tree().physics_frame
	gb._server_tick(0.1)
	_check(gb.fuse_t == 0.0, "a Glimmer that hasn't been stunned has no fuse")
	gb.stun_left = 0.05
	gb._server_tick(0.1)
	_check(is_equal_approx(gb.fuse_t, Specimen.FUSE_TIME), "when its stun wears off the %.0fs fuse starts" % Specimen.FUSE_TIME)
	gb.on_stunned(1)
	_check(gb.fuse_t == 0.0, "stunning it again defuses it")
	gb.stun_left = 0.05
	gb._server_tick(0.1)
	var queued := respawn_queue.size()
	p.knock = Vector3.ZERO
	gb._server_tick(Specimen.FUSE_TIME + 0.1)
	_check(gb.is_queued_for_deletion(), "left alone, it explodes and the loot is gone")
	_check(respawn_queue.size() == queued + 1, "a replacement Glimmer is queued")
	_check(p.knock.length() > 1.0, "the blast throws nearby players back (knock %.1f)" % p.knock.length())
	p.knock = Vector3.ZERO
	_activate_floor(1)
	await get_tree().physics_frame
	var maze: Dictionary = floor_info.maze
	var hs := specimen_spawner.spawn(["K5", "skitter", Floors.cell_center(Vector2i(1, 1), Floors.EXP_Y + 1.0)]) as Specimen
	await get_tree().physics_frame
	hs.global_position = Floors.cell_center(Vector2i(6, 6), Floors.EXP_Y + 1.0)
	var here := Floors.cell_of(maze, hs.global_position)
	var there := Floors.cell_of(maze, hs.home)
	var plan := hs._wander_plan(0.1)
	var next_cell := Floors.cell_of(maze, Floors.next_step(maze, hs.global_position, hs.home))
	_check(hs.homesick() and plan.length() > 0.5 and Floors.path(maze, next_cell, there).size() < Floors.path(maze, here, there).size(),
		"a specimen far from its spawn spot walks back along the maze route")
	hs.global_position = hs.home + Vector3(3, 0, 0)
	_check(not hs.homesick(), "close to home it wanders freely")
	hs.global_position = Vector3(12, 1.0, 3)
	_check(not hs.homesick(), "on a different level from home (the roof) it just wanders")
	hs.queue_free()
	await get_tree().physics_frame
	print("Glimmer blink:")
	var spot: Vector3 = floor_info.cells[0]
	p.global_position = spot + Vector3(3, -0.8, 0)
	var bl := specimen_spawner.spawn(["K7", "glimmer", spot]) as Specimen
	await get_tree().physics_frame
	bl._plan_shy(0.05)
	_check(bl.blink_t > 0.0 and bl.mood == 3, "a player closing in starts a blink warning (flicker)")
	bl.on_stunned(1)
	_check(bl.blink_t == 0.0, "a stun during the warning cancels the blink")
	bl._plan_shy(0.05)
	var before := bl.global_position
	bl._plan_shy(Specimen.BLINK_TELL + 0.1)
	var jumped := bl.global_position.distance_to(before)
	var from_player := bl.global_position.distance_to(p.global_position)
	_check(jumped > 6.0 and from_player >= Specimen.BLINK_MIN_DIST, "it teleports away (%.0f m), landing %.0f m from the player" % [jumped, from_player])
	_check(bl.blink_cd > 0.0, "it has a cooldown before it can blink again")
	bl.global_position = before
	bl._plan_shy(0.1)
	_check(bl.blink_t == 0.0, "during the cooldown it only runs; no new warning")
	bl.blink_cd = 0.0
	p.global_position = Vector3(spot.x, spot.y - 0.8, spot.z + 6.0)
	bl.global_position = Vector3(spot.x, spot.y + 0.8, spot.z)
	p.rotation = Vector3.ZERO
	p.head.rotation = Vector3.ZERO
	p.global_position = Vector3(spot.x + 1.5, spot.y - 0.8, spot.z)   # same room, beam pointing west at it
	p.rotation = Vector3(0, PI / 2.0, 0)
	p.torch = Player.TORCH_SECONDS
	p.torch_on = true
	await get_tree().physics_frame
	bl._plan_shy(0.1)
	_check(bl.mood == 2 and bl.blink_t == 0.0, "held in a flashlight beam: no warning and no blink even with a player close")
	p.torch_on = false
	bl.queue_free()
	await get_tree().physics_frame
	print("Danger:")
	var spare := get_player(999)
	if spare:
		spare.queue_free()
	await get_tree().physics_frame
	var mate := player_spawner.spawn([2]) as Player
	new_run(0.1)
	tick_run(0.2)
	time_left = DAY_SECONDS
	p.global_position = Vector3(-5, 0.05, -3)
	mate.global_position = Vector3(-7, 0.05, -3)
	damage_player(1, 30.0, "a test")
	_check(is_equal_approx(hp_of(1), 70.0) and not is_dead(1), "damage lowers health (%d left)" % int(hp_of(1)))
	tick_run(1.0)
	_check(hp_of(1) > 77.0 and hp_of(1) <= 78.01, "the roof heals you (%.0f health after a second)" % hp_of(1))
	p.global_position = Vector3(0, Floors.EXP_Y + 0.05, 0)
	var hp_below := hp_of(1)
	tick_run(1.0)
	_check(hp_of(1) == hp_below, "down on a floor you don't heal")
	p.global_position = Vector3(-5, 0.05, -3)
	for i in 4:
		damage_player(1, 40.0, "a test")
	_check(is_dead(1) and phase == Phase.PLAYING, "enough damage kills; the crew carries on while someone lives")
	credits = 1000
	request_buy.rpc_id(1, "coils")
	_check(credits == 1000 and level_of("coils") == 0, "the dead can't shop")
	request_travel.rpc_id(1, 0)
	_check(active_floor == -1, "the dead can't use the elevator")
	tick_run(2.0)
	_check(is_dead(1), "healing doesn't bring the dead back")
	var corpse_grab := specimen_spawner.spawn(["D1", "skitter", p.get_hold_point()]) as Specimen
	await get_tree().physics_frame
	request_grab.rpc_id(1, "D1", true)
	request_stun.rpc_id(1, "D1")
	_check(corpse_grab.held_by.size() == 0 and not corpse_grab.is_stunned(), "the dead can't stun or grab")
	corpse_grab.queue_free()
	new_run(0.1)
	tick_run(0.2)
	_check(not is_dead(1) and hp_of(1) == MAX_HP, "a new day brings everyone back at full health")
	p.global_position = Vector3(-5, 0.05, -3)
	var bru2 := specimen_spawner.spawn(["D2", "brute", Vector3(-5, 0.7, -2)]) as Specimen
	await get_tree().physics_frame
	bru2.provoked_by = 1
	bru2.charge_t = 5.0
	bru2._plan_territorial(0.1)
	_check(is_equal_approx(hp_of(1), MAX_HP - Specimen.BRUTE_DAMAGE), "a Brute's slam hurts (%d health)" % int(hp_of(1)))
	bru2.queue_free()
	hp[1] = MAX_HP
	var boomer := specimen_spawner.spawn(["D3", "glimmer", Vector3(-5, 0.6, -1)]) as Specimen
	await get_tree().physics_frame
	boomer._explode()
	_check(hp_of(1) < MAX_HP - 20.0 and hp_of(1) > MAX_HP - Specimen.BOOM_DAMAGE, "a Glimmer's explosion hurts (%d health)" % int(hp_of(1)))
	print("Stalkers:")
	_check(stalker_target(0.0, 0) == 0 and stalker_target(0.3, 4) == 0, "no hunters in the morning")
	_check(stalker_target(0.6, 2) < stalker_target(1.0, 2) and stalker_target(1.0, 0) < stalker_target(1.0, 4), "more hunters as night falls and on deeper floors (%d, %d, %d)" % [
		stalker_target(0.6, 2), stalker_target(1.0, 2), stalker_target(1.0, 4)])
	_check(stalker_target(1.0, 99) == 8, "never more than 8")
	new_run(0.1)
	tick_run(0.2)
	time_left = DAY_SECONDS
	p.global_position = Vector3(-5, 0.05, -3)
	mate.global_position = Vector3(-7, 0.05, -3)
	_activate_floor(0)
	await get_tree().physics_frame
	for h2 in hunters():
		h2.queue_free()
	var maze2: Dictionary = floor_info.maze
	var hunt_at: Vector3 = floor_info.cells[3]
	p.global_position = Vector3(hunt_at.x, Floors.EXP_Y + 0.05, hunt_at.z)
	var far: Vector3 = floor_info.cells[floor_info.cells.size() - 1]
	var st := specimen_spawner.spawn(["Z1", "stalker", far]) as Specimen
	await get_tree().physics_frame
	var dg_plan := st._plan_hunter(0.1)
	var want := Floors.next_step(maze2, st.global_position, p.global_position) - st.global_position
	want.y = 0.0
	_check(dg_plan.length() > 5.0 and dg_plan.normalized().dot(want.normalized()) > 0.99 and st.mood == 1,
		"a Stalker follows the maze route toward the nearest player")
	st.global_position = Vector3(hunt_at.x + 1.2, Floors.EXP_Y + 1.0, hunt_at.z)
	dg_plan = st._plan_hunter(0.1)
	_check(is_equal_approx(hp_of(1), MAX_HP - Specimen.STALK_DAMAGE) and dg_plan == Vector3.ZERO, "up close it hits for %d" % int(Specimen.STALK_DAMAGE))
	st._plan_hunter(0.1)
	_check(is_equal_approx(hp_of(1), MAX_HP - Specimen.STALK_DAMAGE), "and has to wait between hits")
	st._plan_hunter(Specimen.STALK_COOLDOWN + 0.1)
	_check(is_equal_approx(hp_of(1), MAX_HP - 2.0 * Specimen.STALK_DAMAGE), "then hits again")
	request_grab.rpc_id(1, "Z1", true)
	_check(st.held_by.size() == 0, "it can't be grabbed")
	var bank_now := credits
	st.global_position = Vector3(9.5, 1.0, 9.5)
	await _wait(0.3)
	_check(credits == bank_now and is_instance_valid(st) and not st.is_queued_for_deletion(), "and it's never sold, even if it wanders into the pen")
	st.global_position = Vector3(hunt_at.x + 1.2, Floors.EXP_Y + 1.0, hunt_at.z)
	st.linear_velocity = Vector3.ZERO
	var cab_spot: Vector3 = floor_info.cab.zone_c + Vector3(0, -0.95, 0)
	p.global_position = cab_spot
	hp[1] = MAX_HP
	request_doors.rpc_id(1, true)
	_check(doors[1], "closing the doors works from inside")
	_check(st._hunt_target() == null, "a player shut in the elevator can't be hunted")
	var lurk := st._plan_hunter(0.1)
	_check(lurk.x != INF and st.mood == 1, "the Stalker heads for the elevator doors and waits there")
	tick_run(2.0)
	_check(hp_of(1) == MAX_HP and doors[1], "inside, the doors hold for now")
	hp[1] = 50.0
	tick_run(1.0)
	_check(hp_of(1) > 50.0, "and you heal slowly in there (%d)" % int(hp_of(1)))
	st.global_position = floor_info.cab.door.global_position + Vector3(1.5, -0.3, 0)
	st.linear_velocity = Vector3.ZERO
	tick_run(DOOR_FORCE_SECONDS + 0.5)
	_check(not doors[1] and door_lock > 0.0, "a Stalker pounding on the doors for %d seconds forces them open" % int(DOOR_FORCE_SECONDS))
	request_doors.rpc_id(1, true)
	_check(not doors[1], "and they're jammed for a few seconds, so you can't just re-close them")
	st.queue_free()
	for h2 in hunters():
		h2.queue_free()
	await get_tree().physics_frame
	stalker_t = STALKER_INTERVAL
	time_left = 60.0
	p.global_position = Vector3(hunt_at.x, Floors.EXP_Y + 0.05, hunt_at.z)
	tick_run(0.1)
	_check(hunters().size() >= 1, "late in the day a hunter turns up on the floor (%d)" % hunters().size())
	print("Midnight:")
	for h2 in specimens():
		h2.queue_free()
	_deactivate_floor()
	var roof_a := Vector3(-5, 0.05, -3)
	var roof_b := Vector3(-7, 0.05, -3)
	var down := Vector3(0, Floors.EXP_Y + 0.05, 0)
	new_run(0.1)
	tick_run(0.2)
	earned_today = quota()
	credits = 1000
	p.global_position = roof_a
	mate.global_position = roof_b
	time_left = 0.1
	tick_run(0.2)
	_check(phase == Phase.SUMMARY and credits == 1000 and day_note == "", "everyone back alive: the day counts and the bank is untouched")
	new_run(0.1)
	tick_run(0.2)
	earned_today = quota()
	credits = 1000
	p.global_position = roof_a
	mate.global_position = roof_b
	kill_player(2, "a test")
	time_left = 0.1
	tick_run(0.2)
	_check(phase == Phase.SUMMARY and credits == 800 and day_note.begins_with("1 crew lost"),
		"one death, one survivor back: the day counts, bank cut 20%% ($1000 -> $%d)" % credits)
	tick_run(SUMMARY_SECONDS + 0.1)
	_check(day == 2 and not is_dead(2) and hp_of(2) == MAX_HP and day_note == "", "next day the dead return")
	new_run(0.1)
	tick_run(0.2)
	earned_today = quota()
	credits = 1000
	p.global_position = roof_a
	mate.global_position = down
	time_left = 0.1
	tick_run(0.2)
	_check(is_dead(2) and phase == Phase.SUMMARY and credits == 800, "someone still down in the building at midnight doesn't make it")
	new_run(0.1)
	tick_run(0.2)
	earned_today = quota()
	credits = 1000
	p.global_position = down
	mate.global_position = down
	time_left = 0.1
	tick_run(0.2)
	_check(phase == Phase.LOST and lost_reason.begins_with("Nobody"), "if nobody made it back, the run is lost even with the quota met")
	new_run(0.1)
	tick_run(0.2)
	earned_today = quota() - 1
	p.global_position = roof_a
	mate.global_position = roof_b
	time_left = 0.1
	tick_run(0.2)
	_check(phase == Phase.LOST and lost_reason.begins_with("You earned"), "back alive but short of the quota: still lost")
	new_run(0.1)
	tick_run(0.2)
	kill_player(1, "a test")
	_check(phase == Phase.PLAYING, "one death doesn't end the run")
	kill_player(2, "a test")
	_check(phase == Phase.LOST and lost_reason.begins_with("The whole crew"), "the whole crew dying ends it at once")
	new_run(0.1)
	tick_run(0.2)
	day = 3
	earned_today = quota()
	credits = 2000
	p.global_position = roof_a
	mate.global_position = roof_b
	kill_player(2, "a test")
	time_left = 0.1
	tick_run(0.2)
	_check(phase == Phase.SUMMARY and credits == 1600, "surviving a day still costs the bank for a death ($2000 -> $%d)" % credits)
	mate.queue_free()
	new_run(0.1)
	await get_tree().physics_frame
	print("Textures:")
	var tex_ok := true
	for tx in [Textures.grain(), Textures.asphalt(), Textures.sidewalk(), Textures.roof(), Textures.facade(), Textures.tile(), Textures.rock()]:
		var img: Image = tx[0].get_image()
		var mn := 1.0
		var mx := 0.0
		for k in 200:
			var v := img.get_pixel((k * 37) % Textures.SIZE, (k * 91) % Textures.SIZE).get_luminance()
			mn = minf(mn, v)
			mx = maxf(mx, v)
		tex_ok = tex_ok and img.get_width() == Textures.SIZE and mx - mn > 0.03
	_check(tex_ok, "every generated texture has real variation (not a flat colour)")
	var fm: Image = Textures.facade()[1].get_image()
	var glass := 0
	for k in Textures.SIZE * 2:
		if fm.get_pixel(k % Textures.SIZE, (k * 7) % Textures.SIZE).r > 0.5:
			glass += 1
	_check(glass > 100 and glass < Textures.SIZE * 2 - 100, "the building texture has both windows and wall")
	_check(Textures.surface("", Color(0.5, 0.5, 0.5)).albedo_texture != null and Textures.surface("facade:3", Color(0.2, 0.2, 0.2)) is ShaderMaterial, "plain surfaces get a texture and buildings get the window shader")
	var photos_ok := true
	var crew_holder := Node3D.new()
	add_child(crew_holder)
	var crew_rig := Crew.build(crew_holder, Color(0.9, 0.5, 0.1))
	var crew_parts := crew_holder.find_children("*", "MeshInstance3D", true, false).size()
	var hip0: float = (crew_rig.hips[0] as Node3D).rotation.x
	for k in 10:
		Crew.animate(crew_rig, 0.05, 4.0, false)
	var walked := absf((crew_rig.hips[0] as Node3D).rotation.x - hip0) > 0.05
	for k in 30:
		Crew.animate(crew_rig, 0.05, 0.0, true)
	_check(crew_parts >= 40 and walked and (crew_rig.shoulders[0] as Node3D).rotation.x > 1.0
		and Crew.bounds_ok(crew_holder),
		"each crew member has a full suited body (%d parts) that walks and lifts its arms to carry" % crew_parts)
	crew_holder.free()
	for pk in Textures.PHOTO:
		var ph := Textures.photo(pk)
		photos_ok = photos_ok and ph.size() == 2 and ph[0].get_width() <= 512 and ph[1].get_width() <= 256
	_check(photos_ok, "every Poly Haven texture loads and stays small (512 px colour, 256 px normal)")
	var tile_m: StandardMaterial3D = Textures.surface("floor_tile", Color(0.7, 0.8, 0.8))
	_check(tile_m.albedo_texture == Textures.photo("floor_tile")[0] and tile_m.normal_enabled, "tile floors use the photo texture, tinted by the room's colour")
	var floors_ok := true
	for rk in FloorPlan.KINDS:
		var fk := String(FloorPlan.FLOOR_SURFACE.get(FloorPlan.KINDS[rk].fk, FloorPlan.KINDS[rk].fk))
		floors_ok = floors_ok and (Textures.PHOTO.has(fk) or fk == "paint")   # the funhouse floor is glossy paint
	for sr in FloorPlan.SITE_ROOMS:
		floors_ok = floors_ok and Textures.PHOTO.has(String(sr.get("hall_floor", "floor_tile")))
	_check(floors_ok, "every room and hallway floor has a photo surface (the funhouse keeps its glossy paint)")
	var models_ok := true
	for mk in Props.MODELS:
		models_ok = models_ok and Props.model_scene(mk) != null and Props.ITEMS.has(mk)
	_check(models_ok, "every Poly Haven model loads and has a furniture entry")
	var mroot := Node3D.new()
	add_child(mroot)
	var mrng := RandomNumberGenerator.new()
	Props.place(mroot, "barrel", Vector3(500, 0, 500), Vector3.RIGHT, Vector3.BACK, mrng)
	var m_vis := 0
	var m_solid := 0
	for c in mroot.get_children():
		if c.name.begins_with("Model_"):
			m_vis += 1
		elif c is StaticBody3D and c.find_children("*", "MeshInstance3D").is_empty():
			m_solid += 1
	_check(m_vis == 1 and m_solid == 1 and mroot.get_child_count() == 2, "a barrel shows its model and keeps an invisible solid box, with no grey box left behind")
	mroot.queue_free()
	_check(not (Textures.surface("", Color.RED, 2.0) as StandardMaterial3D).albedo_texture, "glowing things stay plain and bright")
	var rm := Textures.rock_mesh(10.0, 3, 0.3)
	var rmin := 1e9
	var rmax := 0.0
	for v in rm.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		rmin = minf(rmin, v.length())
		rmax = maxf(rmax, v.length())
	_check(rmax - rmin > 2.0, "the asteroid mesh is lumpy, not a smooth ball (radius %.1f to %.1f)" % [rmin, rmax])
	print("Sites and ziplines:")
	_check(is_equal_approx(-Level.GROUND_Y, 18.6 + 5.0 * Level.FLOOR_H), "the buildings you can reach are 5 stories taller (%.1f m from roof to street)" % -Level.GROUND_Y)
	var tall_ok := true
	for b in Level.buildings:
		tall_ok = tall_ok and b.pos.y + b.size.y / 2.0 > -30.0   # city towers still rise above street level + the old height
	_check(tall_ok and Level.CRATER_POS.y < Level.GROUND_Y + 10.0, "the city skyline keeps its height and the crater sits on the street")
	_check(Level.roof_cabs.size() == Level.SITES.size() and Level.roof_cab == Level.roof_cabs[0], "every site roof has its own elevator")
	var pens_ok := true
	for si in Level.SITES.size():
		pens_ok = pens_ok and Level.pen_site(Level.site_origin(si) + Vector3(9.5, 1.0, 9.5)) == si
	_check(pens_ok and Level.pen_site(Vector3(9.5, 1.0, 9.5) + Vector3(0, 0, 60)) == -1, "every roof has its own pen")
	var zip_ok := true
	for si in range(1, Level.SITES.size()):
		zip_ok = zip_ok and Level.zip_dest(Level.zip_post(0, si)) == si and Level.zip_dest(Level.zip_post(si, 0)) == 0 \
			and Level.site_of(Level.zip_landing(0, si)) == si and Level.site_of(Level.zip_landing(si, 0)) == 0
	_check(zip_ok, "each destination has a post at home and one back, and riders land on the right roof")
	_check(Level.zip_dest(Vector3(-5, 0.05, -3)) == -1, "away from the posts there's nothing to ride")
	var ride_ok := true
	for k in 11:
		ride_ok = ride_ok and Level.zip_pos(Level.zip_post(0, 1), Level.zip_landing(0, 1), k / 10.0).y > -1.0
	_check(ride_ok, "a rider stays above the roof the whole way (never counts as down on a floor)")
	new_run(0.1)
	tick_run(0.2)
	time_left = DAY_SECONDS
	p.global_position = Level.zip_post(0, 1) + Vector3(0, 0.05, 0.4)
	var carried := specimen_spawner.spawn(["Q1", "skitter", p.global_position + Vector3(1, 1, 0)]) as Specimen
	await get_tree().physics_frame
	request_grab.rpc_id(1, "Q1", true)
	var was_held := carried.held_by.size() > 0
	phase = Phase.BRIEFING
	request_zip.rpc_id(1)
	_check(not p.zipping, "the ziplines are shut until the day's clock starts")
	phase = Phase.PLAYING
	request_zip.rpc_id(1)
	_check(p.zipping and zipping.has(1) and carried.held_by.size() == 0 and was_held, "pressing E at a post starts the ride, and you let go of any loot")
	var steps := 0
	while p.zipping and steps < 1000:
		p._zip_step(0.1)
		steps += 1
	_check(not p.zipping and Level.site_of(p.global_position) == 1 and Level.floor_of(p.global_position.y) == 0, "the ride ends on the hospital roof (%.1f s)" % (steps * 0.1))
	carried.queue_free()
	_check(location_name(p) == "MERCY HOSPITAL roof", "and the HUD names where you are")
	request_buy.rpc_id(1, "coils")
	_check(level_of("coils") == 0, "the store only works on the home roof")
	var z_cab_spot: Vector3 = Level.roof_cabs[1].zone_c + Vector3(0, -0.95, 0)
	p.global_position = z_cab_spot
	_check(cab_of(p.global_position) == Level.door_slot(1), "the hospital elevator is its own cab")
	var home_floor := Floors.site_floors(0)[0]
	var hosp_floor := Floors.site_floors(1)[0]
	request_travel.rpc_id(1, home_floor)
	_check(active_floor == -1, "it won't take you to one of our building's floors")
	request_travel.rpc_id(1, hosp_floor)
	_check(active_floor == hosp_floor and Level.floor_of(p.global_position.y) != 0, "it takes you to a hospital floor")
	_check(location_name(p).begins_with("MERCY HOSPITAL"), "the floor is labelled with the site")
	request_travel.rpc_id(1, -1)
	_check(Level.site_of(p.global_position) == 1 and active_floor == -1, "and the elevator up lands you back on the hospital roof")
	var st_early := stalker_target(0.9, Floors.site_floors(1)[0])
	var st_park := stalker_target(0.9, Floors.site_floors(3)[0])
	_check(st_park > stalker_target(0.9, home_floor) and st_park >= st_early, "the park throws more Stalkers at you than home (%d vs %d)" % [st_park, stalker_target(0.9, home_floor)])
	var z_bank_before := credits
	var pay_sp := specimen_spawner.spawn(["Q2", "glimmer", Level.site_origin(1) + Vector3(9.5, 0.7, 9.5)]) as Specimen
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(not is_instance_valid(pay_sp) or pay_sp.is_queued_for_deletion(), "a specimen dropped in the hospital pen is collected")
	_check(credits - z_bank_before == roundi(float(Specimen.SPECIES.glimmer.value) * 1.5), "a delivery at the hospital pays x1.5 (+$%d)" % (credits - z_bank_before))
	print("Menu:")
	new_run(0.1)
	tick_run(0.2)
	_check(not hud.menu_btns.has("day") and not hud.menu_btns.has("run"), "there is no restart-the-day or restart-the-run button")
	_check(hud.menu_btns.has("title") and hud.menu_btns.has("resume") and hud.menu_btns.has("quit"), "the menu offers Resume, Main menu and Quit")
	hud.open_menu()
	hud.menu_btns.credits.pressed.emit()
	var credits_body := hud.credits_root.find_child("Body", true, false) as Label
	_check(hud.credits_open and credits_body != null and credits_body.text.contains("Godot Engine") and credits_body.text.contains("Permission is hereby granted"),
		"the menu has a Credits screen naming every source and license, the engine's included")
	toggle_menu()
	_check(not hud.credits_open and hud.menu_open, "Esc backs out of the credits")
	hud.close_menu()
	_check(Credits.missing().is_empty() and Credits.incomplete().is_empty(),
		"every file under assets/ has a credits entry with its author, source and license %s" % str(Credits.missing() + Credits.incomplete()))
	_check(Sfx.missing().is_empty(), "every sound the game names is in assets/sounds/ %s" % str(Sfx.missing()))
	var snd_ok := true
	var snd_bytes := 0
	for k in Sfx.SOUNDS:
		for f in Sfx.SOUNDS[k]:
			var snd_st := load(Sfx.DIR + String(f) + ".ogg") as AudioStreamOggVorbis
			snd_ok = snd_ok and snd_st != null and snd_st.get_length() > 0.05 and snd_st.get_length() < 2.0
			var fa := FileAccess.open(Sfx.DIR + String(f) + ".ogg", FileAccess.READ)
			snd_bytes += fa.get_length() if fa else 0
	_check(snd_ok, "every sound loads and is a short clip (under 2 s)")
	_check(snd_bytes < 500 * 1024, "all the sounds together stay small (%d KB)" % (snd_bytes / 1024))
	var amb_ok := true
	var amb_bytes := 0
	var amb_names: Array = Ambience.BEDS + [Ambience.DARK] + Ambience.ONE_SHOTS
	for rk in Ambience.ROOMS:
		amb_names.append(Ambience.ROOMS[rk][0])
	for an in amb_names:
		var ast := ambience.stream(an)
		amb_ok = amb_ok and ast != null and ast.get_length() > 0.2 and (ast.loop != Ambience.ONE_SHOTS.has(an))
	for an in DirAccess.get_files_at(Ambience.DIR):
		if an.ends_with(".ogg"):
			var afa := FileAccess.open(Ambience.DIR + an, FileAccess.READ)
			amb_bytes += afa.get_length() if afa else 0
	_check(amb_ok, "every background sound loads, and the loops loop")
	var loud_ok := true
	for site_i in 4:
		var deep_f: int = Floors.site_floors(site_i)[-1]
		var dplan := Floors.plan_for(deep_f, 777 + site_i)
		var dcent := Ambience.room_centres(dplan)
		var n_mach := 0
		for ri in dplan.rooms.size():
			var rk: String = dplan.rooms[ri].kind
			if Ambience.ROOMS.has(rk) and Ambience.ROOMS[rk][1] and dcent.has(ri):
				n_mach += 1
		loud_ok = loud_ok and n_mach > 0 and dcent.size() == dplan.rooms.size()
	_check(loud_ok, "the bottom floor of every building has a machine room you can hear (a boiler at least)")
	_check(amb_bytes > 0 and amb_bytes < 350 * 1024, "the background sounds stay small (%d KB)" % (amb_bytes / 1024))
	var mus_ok := true
	var mus_bytes := 0
	for mn in [Music.HOME, Music.FLOOR, Music.DANGER]:
		var mst := music.stream(mn)
		mus_ok = mus_ok and mst != null and mst.loop and mst.get_length() > 60.0
		var mfa := FileAccess.open(Music.path(mn), FileAccess.READ)
		mus_bytes += mfa.get_length() if mfa else 0
	_check(mus_ok, "all three music pieces load, run over a minute and loop")
	_check(mus_bytes > 0 and mus_bytes < 1400 * 1024, "the music stays small (%d KB)" % (mus_bytes / 1024))
	var voices_ok := true
	for sp in Specimen.SPECIES:
		voices_ok = voices_ok and (Specimen.SPECIES[sp].has("cart") or Sfx.VOICES.has(sp))
	_check(voices_ok, "every monster has its own voice")
	var body_ok := true
	var feet_ok := true
	var fit_ok := true
	var moves_ok := true
	var body_notes := []
	var body_mat := StandardMaterial3D.new()
	for sp in ["skitter", "brute", "glimmer", "sparker", "bloater", "copycat", "burrower", "stalker"]:
		var sz := 1.0
		var test_pivot := Node3D.new()
		add_child(test_pivot)
		var test_rig := Creatures.build(test_pivot, sp, sz, body_mat)
		var n_parts := test_pivot.find_children("*", "MeshInstance3D", true, false).size()
		body_ok = body_ok and n_parts >= 5
		var bb := Creatures.bounds(test_pivot)
		var bottom := bb.position.y
		var half := maxf(maxf(-bb.position.x, bb.end.x), maxf(-bb.position.z, bb.end.z))
		# Everything but the hovering Glimmer stands on the floor (the box's bottom is at -size/2).
		feet_ok = feet_ok and bottom > -0.56 * sz and (sp == "glimmer" or bottom < -0.44 * sz)
		fit_ok = fit_ok and half < 1.0 * sz
		body_notes.append("%s %d parts, feet %.2f, reach %.2f" % [sp, n_parts, bottom, half])
		if not (test_rig.walk as Array).is_empty():
			var leg: Node3D = test_rig.walk[0][0]
			var leg_was := leg.rotation
			for _i in 4:
				Creatures.animate(test_rig, 0.05, 3.0, false, false)
			var leg_ok := leg.rotation.distance_to(leg_was) > 0.01
			moves_ok = moves_ok and leg_ok
			if not leg_ok:
				body_notes.append("%s legs still" % sp)
		elif sp != "glimmer" and sp != "bloater":
			moves_ok = false
		test_pivot.free()
	_check(body_ok, "every monster has a real body of its own (5+ parts each)")
	_check(feet_ok, "every walking monster's feet touch the floor and the Glimmer floats just above it" + ("" if feet_ok else " " + "; ".join(body_notes)))
	_check(fit_ok, "no monster's body sticks far out of the box it collides with")
	_check(moves_ok, "monsters move their legs when they walk" + ("" if moves_ok else " " + "; ".join(body_notes)))
	_check(not InputMap.has_action("restart"), "and no restart key")
	toggle_menu()
	_check(hud.menu_open and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Esc opens the menu")
	toggle_menu()
	_check(not hud.menu_open, "Esc again closes it")
	Level.set_calm(1.0)
	Level.apply_time(0.0)
	var yaw_calm: float = Level._sun.rotation_degrees.y
	var pitch_calm: float = Level._sun.rotation_degrees.x
	Level.set_calm(0.0)
	Level.apply_time(0.0)
	_check(is_equal_approx(yaw_calm, Level._sun.rotation_degrees.y) and is_equal_approx(pitch_calm, Level._sun.rotation_degrees.x),
		"the sun is in the same place before and after the impact")
	new_run(0.1)
	await get_tree().physics_frame
	print("Day clock:")
	_check(clock_text(0.0) == "6:00 AM" and clock_text(0.5) == "3:00 PM" and clock_text(1.0) == "12:00 AM",
		"the clock runs from %s to %s" % [clock_text(0.0), clock_text(1.0)])
	_check(clock_text(0.25) == "10:30 AM" and clock_text(0.75) == "7:30 PM", "and passes through %s and %s" % [clock_text(0.25), clock_text(0.75)])
	new_run(0.1)
	tick_run(0.2)
	time_left = DAY_SECONDS
	var at_dawn := day_progress()
	time_left = DAY_SECONDS / 2.0
	var at_mid := day_progress()
	time_left = 0.0
	_check(at_dawn == 0.0 and is_equal_approx(at_mid, 0.5) and day_progress() == 1.0, "the day starts at dawn and ends at midnight (progress %.1f, %.1f, %.1f)" % [at_dawn, at_mid, day_progress()])
	_check(DAY_SECONDS == 600.0, "a full day lasts 10 minutes")
	var e_dawn := Level.sun_elevation(0.0)
	var e_noon := Level.sun_elevation(Level.SUNSET / 2.0)
	_check(e_noon > 60.0 and e_dawn < 10.0 and Level.sun_elevation(0.2) > e_dawn and Level.sun_elevation(Level.SUNSET) < 8.0 and Level.sun_elevation(1.0) < -20.0,
		"the sun rises at dawn (%d deg), peaks at midday (%d), and is below the horizon by midnight (%d)" % [e_dawn, e_noon, Level.sun_elevation(1.0)])
	Level.apply_time(0.0)
	var yaw_dawn: float = Level._sun.rotation_degrees.y
	Level.apply_time(0.5)
	var yaw_aft: float = Level._sun.rotation_degrees.y
	_check(Level._sun.rotation_degrees.x < -50.0 and absf(yaw_aft - yaw_dawn) > 60.0, "the sun moves across the sky during the day")
	Level.set_calm(1.0)
	Level.apply_time(0.0)
	var calm_sky: Color = Level._sky.sky_top_color
	_check(calm_sky.b > 0.75 and Level._sun.light_energy > 1.0 and Level._env.ambient_light_energy > 0.35, "before the asteroid the sky is bright blue and sunny")
	Level.set_calm(0.0)
	Level.apply_time(0.0)
	_check(Level._sky.sky_top_color.b < 0.3 and Level._sun.light_energy < 1.0, "after the impact it's the dark, ominous sky")
	Level.apply_time(0.0)
	var dawn_sun: float = Level._sun.light_energy
	var dawn_ambient: float = Level._env.ambient_light_energy
	Level.apply_time(1.0)
	_check(Level._sun.light_energy < dawn_sun * 0.2 and Level._env.ambient_light_energy < dawn_ambient * 0.5,
		"by midnight the sun is nearly out (%.2f -> %.2f) and ambient light is down (%.2f -> %.2f)" % [
			dawn_sun, Level._sun.light_energy, dawn_ambient, Level._env.ambient_light_energy])
	Level.apply_time(0.0)
	_check(Floors.light_energy(1.0) < Floors.light_energy(0.0) * 0.4, "the floor lights dim as the day goes on (%.1f -> %.1f)" % [Floors.light_energy(0.0), Floors.light_energy(1.0)])
	_check(Floors.light_color(2, 1.0).g < Floors.light_color(2, 0.0).g, "and turn redder")
	_check(Floors.cell_name(Vector2i(0, 0)) == "A1" and Floors.cell_name(Vector2i(3, 4)) == "D5", "maze cells have grid names the crew can call out (A1 is the elevator)")
	print("Store:")
	var sane := Shop.ORDER.size() == Shop.ITEMS.size()
	for id in Shop.ORDER:
		var prev := 0
		for c in Shop.ITEMS[id].costs:
			if c <= 0 or c < prev:
				sane = false
			prev = c
	_check(sane, "every store item has positive, non-decreasing prices")
	new_run(0.1)
	tick_run(0.2)
	_check(upgrades.is_empty() and phase == Phase.PLAYING, "a new run starts with no upgrades")
	p.global_position = Vector3(0, Floors.EXP_Y + 0.05, 0)
	credits = 1000
	request_buy.rpc_id(1, "coils")
	_check(credits == 1000 and level_of("coils") == 0, "the store refuses you when you're down in the building")
	p.global_position = roof_spawn(1)
	request_buy.rpc_id(1, "battery")
	_check(credits == 1000 - Shop.cost("battery", 0) and level_of("battery") == 1, "buying a Prod Battery costs $%d" % Shop.cost("battery", 0))
	_check(p.max_charges() == Player.MAX_CHARGES + 2, "it adds 2 prod charges (now %d)" % p.max_charges())
	credits = 100
	request_buy.rpc_id(1, "battery")
	_check(credits == 100 and level_of("battery") == 1, "you can't buy what you can't afford")
	credits = 5000
	request_buy.rpc_id(1, "battery")
	request_buy.rpc_id(1, "battery")
	var bank_at_max := credits
	request_buy.rpc_id(1, "battery")
	_check(level_of("battery") == Shop.max_level("battery") and credits == bank_at_max, "upgrades stop at their maximum level")
	_check(buy_problem("battery") != "" and buy_problem("harness") == "", "the store buttons use the same rule as the host")
	request_buy.rpc_id(1, "coils")
	var rock := specimen_spawner.spawn(["T3", "skitter", p.get_hold_point()]) as Specimen
	await get_tree().physics_frame
	request_stun.rpc_id(1, "T3")
	_check(is_equal_approx(rock.stun_left, float(Specimen.SPECIES.skitter.stun) * 1.3), "Stun Coils lengthen the stun (%.1fs instead of %.1fs)" % [
		rock.stun_left, float(Specimen.SPECIES.skitter.stun)])
	rock.queue_free()
	var heavy := specimen_spawner.spawn(["T4", "brute", p.get_hold_point()]) as Specimen
	await get_tree().physics_frame
	heavy.held_by = PackedInt32Array([1])
	var slow := carry_speed_factor(1)
	request_buy.rpc_id(1, "harness")
	request_buy.rpc_id(1, "harness")
	_check(carry_speed_factor(1) > slow, "the Carry Harness makes a Brute easier to haul (speed x%.2f -> x%.2f)" % [slow, carry_speed_factor(1)])
	heavy.queue_free()
	_check(is_equal_approx(Shop.sprint_mult({"boots": 1}), 1.12), "Sprint Boots add 12% per level")
	p.charges = 0
	var battery_level := level_of("battery")
	earned_today = quota()
	time_left = 0.1
	tick_run(0.2)
	tick_run(SUMMARY_SECONDS + 0.1)
	_check(day == 2 and level_of("battery") == battery_level and p.charges == p.max_charges(),
		"upgrades carry into the next day and the prod comes back fully charged (%d)" % p.max_charges())
	credits = 1000
	request_buy.rpc_id(1, "daylight")
	_check(daylight_bought == 0 and credits == 1000, "Floodlights can't be bought while the clock isn't running")
	tick_run(BRIEFING_SECONDS + 0.1)
	var clock_before := time_left
	request_buy.rpc_id(1, "daylight")
	_check(is_equal_approx(time_left, clock_before + Shop.DAYLIGHT_SECONDS) and daylight_bought == 1,
		"Floodlights add %d seconds to the clock" % int(Shop.DAYLIGHT_SECONDS))
	request_buy.rpc_id(1, "daylight")
	var capped := credits
	request_buy.rpc_id(1, "daylight")
	_check(daylight_bought == 2 and credits == capped, "Floodlights are limited to twice a day")
	for i in 4:
		request_buy.rpc_id(1, "bait")
	_check(bait_bought == 3 and bait_left == 3, "Food Bait: up to three a day, shared by the crew")
	request_bait.rpc_id(1)
	_check(bait_left == 3 and baits.is_empty(), "bait can't be dropped on the roof")
	earned_today = quota()
	time_left = 0.1
	tick_run(0.2)
	tick_run(SUMMARY_SECONDS + 0.1)
	_check(day == 3 and daylight_bought == 0, "the daily Floodlight limit resets each day")
	_check(bait_bought == 0 and bait_left == 0, "leftover bait spoils overnight")
	new_run()
	_check(upgrades.is_empty(), "a new run clears every upgrade")
	print("Intro cinematic:")
	var intro := play_intro()
	var crater := get_tree().get_nodes_in_group("crater")
	_check(crater.size() > 4 and crater.all(func(n): return not n.visible), "crater and rubble are hidden before the impact")
	intro.advance(Intro.IMPACT - 0.1)
	_check(not intro.impacted and intro.asteroid.global_position.y > Level.CRATER_POS.y,
		"asteroid is still falling just before impact")
	intro.advance(0.2)
	_check(intro.impacted and crater.all(func(n): return n.visible) and not intro.asteroid.visible,
		"on impact the asteroid vanishes and the crater appears")
	_check(hud.flash_rect.color.a > 0.5, "the screen flashes on impact")
	intro.advance(Intro.SWARM_START + 1.0)
	_check(intro.mother.visible and intro.mother.global_position.y > Level.GROUND_Y,
		"the giant has risen out of the crater")
	_check(intro.swarm.any(func(c): return c.node.visible), "the pack is pouring out of the crater")
	var climbing := false
	for step in 40:
		intro.advance(0.25)
		for c in intro.swarm:
			var n: Node3D = c.node
			if n.visible and n.global_position.y > Level.GROUND_Y + 4.0 and \
					(absf(n.global_position.x) > Level.HALF or absf(n.global_position.z) > Level.HALF):
				climbing = true
	_check(climbing, "aliens reach our building and climb its walls")
	var elsewhere := intro.swarm.filter(func(c): return Vector2(c.target.x, c.target.z).length() > 25.0)
	_check(Level.buildings.size() > 30 and elsewhere.size() >= intro.swarm.size() / 2, "most of the pack heads for other buildings across the city (%d of %d)" % [elsewhere.size(), intro.swarm.size()])
	_check(is_zero_approx(Level._calm), "the cheerful sky is gone once the impact has happened")
	intro.advance(Intro.END)
	_check(intro.swarm.all(func(c): return not c.node.visible) or intro.is_queued_for_deletion(),
		"every alien has gone inside by the end")
	_check(intro.is_queued_for_deletion() and p.cam.h_offset == 0.0, "intro cleans up and stops the screen shake")
	var heard_all := true
	for k in ["door_close", "door_open", "door_smash", "breaker_off", "breaker_on", "cart_strap", "torch", "spark_zap", "gas_pop", "copycat_reveal", "burrow_dig", "burrow_erupt", "explosion", "blink", "skitter_hurt"]:
		heard_all = heard_all and Sfx.counts.has(k)
	_check(heard_all, "doors, breakers, carts, flashlights and every monster trick made their sounds during these tests")
	_check(int(Sfx.counts.get("player_hit", 0)) < 30, "a hit that lasts (gas, shocks) makes a sound now and then, not every frame (%d)" % int(Sfx.counts.get("player_hit", 0)))
	print("Restaurant, dinner and the opening:")
	var dn_rest := Level.restaurant
	var dn_cab: Dictionary = Level.roof_cab
	_check(dn_cab.door.position.x < dn_cab.zone_c.x and Level.ROOF_CAB_FRONT.x + 4.2 <= Level.ROOF_HALF,
		"the elevator stands against the east wall and its door faces the middle of the roof")
	_check(Level.roof_cabs.all(func(c): return c.door.position.x < c.zone_c.x), "every roof's elevator door faces west, into the roof")
	_check(dn_rest != null and dn_rest.diners.size() == Restaurant.PEOPLE.size() and Restaurant.TABLES.size() >= 8, "the roof is a restaurant with tables and a crowd (%d people)" % dn_rest.diners.size())
	_check(dn_rest.diners_visible() == 0 and dn_rest.cage_landed() and dn_rest.cage_body.collision_layer == 1 and dn_rest.tv_ready(),
		"a game that skips the dinner starts after it: diners gone, cage down, TV on its table")
	dn_rest.reset()
	_check(dn_rest.diners_visible() == Restaurant.PEOPLE.size() and not dn_rest.cage.visible and not dn_rest.tv.visible and dn_rest.cage_body.collision_layer == 0,
		"at dinner everyone is seated and there is no cage and no TV yet")
	_check(absf(angle_difference(dn_rest.diners[0].seat_yaw, -PI / 2.0)) < 0.01, "your wife sits facing the elevator door")
	start_dinner()
	await get_tree().physics_frame
	_check(phase == Phase.DINNER and credits == 0 and day == 1 and seen.is_empty(), "a new run starts at dinner with no alien files unlocked")
	_check(roof_spawn(1).x > Level.ROOF_CAB_FRONT.x and roof_spawn(1).x < Level.ROOF_HALF, "at dinner you appear inside the elevator")
	_check(travel_problem(p, -1) != "", "the elevator doesn't run during dinner")
	# The opening: Esc and Space both skip it.
	var dn_open := play_opening()
	await get_tree().physics_frame
	_check(cutscene, "the opening takes the controls away")
	p.global_position = roof_spawn(1)
	dn_open.start_pos = p.global_position
	dn_open.started = true
	dn_open.advance(Opening.HOLD + 1.0)
	_check(p.global_position.x < roof_spawn(1).x - 0.5 and p.global_position.x > Opening.EXIT_X, "you start walking out of the elevator")
	dn_open.advance(Opening.WALK + Opening.TURN + Opening.LOOK)
	_check(not cutscene and dn_rest.wave_t0 >= 0.0 and absf(p.global_position.x - Opening.EXIT_X) < 0.01, "after the walk your wife waves and you get the controls back")
	_check(phase == Phase.DINNER and dn_rest.evening_t < 0.0, "the game has not started yet")
	for key in [KEY_ESCAPE, KEY_SPACE]:
		var skipper := play_opening()
		await get_tree().physics_frame
		p.global_position = roof_spawn(1)
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		ev.pressed = true
		skipper._unhandled_input(ev)
		_check(not cutscene and skipper.done, "%s skips the opening" % ("Esc" if key == KEY_ESCAPE else "Space"))
	# Sitting down with your wife.
	p.global_position = Restaurant.table_pos(0) + Vector3(2.2, 0.2, 1.0)
	toggle_elevator()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(sitting and hud.table_menu_open and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "E at your wife's table sits you down with a menu")
	_check(p.global_position.distance_to(Restaurant.seat_pos(0, 0)) < 0.05 and dn_rest.wave_t0 < 0.0, "you are in your chair and she stops waving")
	dn_rest.watch = p.cam.global_position
	dn_rest.advance(1.5)
	_check(absf(dn_rest.wife_look.x) < 0.25, "across the table your wife looks straight at you")
	dn_rest.watch = Vector3(4.0, 1.6, -1.0)
	dn_rest.advance(2.0)
	_check(absf(dn_rest.wife_look.x) > 0.3 and absf(dn_rest.wife_look.x) <= Restaurant.WIFE_TURN_MAX + 0.001, "when you walk around she follows you with her head")
	dn_rest.watch = Vector3(-30.0, 1.6, -6.0)
	dn_rest.advance(2.0)
	_check(absf(dn_rest.wife_look.x) > 1.0 and absf(dn_rest.wife_look.x) <= Restaurant.WIFE_TURN_MAX + 0.001,
		"but not past her shoulders (%.0f degrees at most)" % rad_to_deg(Restaurant.WIFE_TURN_MAX))
	dn_rest.watch = Vector3.INF
	stand_up()
	_check(not sitting and not hud.table_menu_open and p.global_position.distance_to(Restaurant.seat_pos(0, 0)) > 0.5, "Stand up puts you back on your feet")
	p.global_position = Vector3(-14, 0.2, 14)
	request_begin_evening.rpc_id(1)
	await get_tree().physics_frame
	_check(phase == Phase.DINNER and not dn_rest.broadcast_active(), "starting the evening from away from the table does nothing")
	p.global_position = Restaurant.table_pos(0) + Vector3(2.2, 0.2, 1.0)
	toggle_elevator()
	await get_tree().physics_frame
	start_evening_from_menu()
	await get_tree().physics_frame
	_check(dn_rest.broadcast_active() and phase == Phase.DINNER and not hud.table_menu_open and sitting and evening_t_is_waiting(),
		"Start the game: you stay seated and your phone starts the emergency broadcast")
	_check(tv_table >= 1 and tv_table < Restaurant.TABLES.size() and dn_rest.tv_table == tv_table, "the TV is headed for one of the other dinner tables (table %d)" % tv_table)
	dn_rest.advance(1.0)
	_check(dn_rest.phone_ringing() and dn_rest.phone_mat.emission_energy_multiplier > 1.0, "the phone rings and flashes")
	dn_rest.advance(Restaurant.RING_LEN)
	_check(not dn_rest.phone_ringing() and dn_rest.broadcast_shown().size() >= 1 and "asteroid" in String(dn_rest.broadcast_shown()[0][1]),
		"then the news comes on: the object is not an asteroid")
	dn_rest.advance(30.0)
	var dn_text := ""
	for ln in dn_rest.broadcast_shown():
		dn_text += String(ln[1]) + "\n"
	_check("OCCUPIED" in dn_text and "EVACUATION" in dn_text and "capturing" in dn_text, "it says the object is occupied by aliens, evacuation is on, and the military wants them captured")
	_check("SKITTER   $40" in dn_text and "BRUTE   $150" in dn_text and "GLIMMER   $350" in dn_text and "STALKER   no bounty" in dn_text, "it lists a bounty for each kind of alien")
	hud._refresh_broadcast()
	_check(hud.bc_root.visible and "$150" in hud.bc_text.text, "the broadcast shows on screen while it plays")
	request_skip_broadcast.rpc_id(1)
	tick_run(0.1)
	await get_tree().physics_frame
	var dn_intro := get_node_or_null("Intro")
	hud._refresh_broadcast()   # the HUD redraws on idle frames; don't depend on one landing first
	_check(phase == Phase.BRIEFING and phase_t > BRIEFING_SECONDS and dn_rest.evening_t >= 0.0 and dn_intro != null and not hud.bc_root.visible,
		"when the broadcast ends the asteroid comes and the day-one countdown starts")
	if dn_intro != null:
		dn_intro.queue_free()
	dn_rest.start_evening(tv_table)
	dn_rest.advance(Restaurant.IMPACT - 0.1)
	_check(dn_rest.diners_visible() == Restaurant.PEOPLE.size() and dn_rest.diners[0].position.is_equal_approx(dn_rest.diners[0].seat) and not dn_rest.cage.visible,
		"until the asteroid hits everyone stays in their seats")
	_check(sitting, "and so do you")
	dn_rest.advance(1.5)
	_check(dn_rest.diners[0].hips.position.y > 0.55, "after the hit your wife gets up")
	_seated_camera(0.016)
	_check(not sitting, "and so do you")
	dn_rest.advance(1.8)
	var dn_moving := dn_rest.diners.filter(func(d): return d.visible and not d.position.is_equal_approx(d.seat))
	_check(dn_moving.size() >= 5, "the diners run for the elevator (%d on the move)" % dn_moving.size())
	var dn_closer := true
	for d in dn_moving:
		dn_closer = dn_closer and d.position.x > d.seat.x - 2.0
	_check(dn_closer, "they run toward the elevator, not away from it")
	dn_rest.advance(6.5)   # 12.8 s in
	_check(dn_rest.diners_visible() == 0, "once they reach the elevator the diners disappear from the game")
	_check(dn_rest.heli_a.visible and dn_rest.cage.visible and dn_rest.cage.position.y > 2.0 and not dn_rest.cage_landed(), "a helicopter carries the cage in and it is still in the air")
	_check(dn_rest.heli_b.visible and dn_rest.tv.visible and not dn_rest.tv_ready(), "another helicopter brings the TV")
	dn_rest.advance(3.2)   # 16 s: parachute open
	_check(dn_rest.chute.visible and dn_rest.tv.position.y > dn_rest.tv_pos().y + 1.0 and dn_rest.tv.position.y < 24.0, "the TV floats down on a parachute")
	dn_rest.advance(3.0)   # 19 s: cage down
	_check(dn_rest.cage_landed() and dn_rest.cage.position.y < 0.05 and dn_rest.cage_pad.visible and dn_rest.cage_body.collision_layer == 1,
		"the cage is set down on the pen and its walls turn solid")
	_check(Level.in_pen(Vector3(9.5, 0.5, 9.5)), "the pen the cage sits on is where specimens get delivered")
	dn_rest.advance(4.0)   # 23 s
	_check(dn_rest.tv_ready() and dn_rest.tv.position.is_equal_approx(dn_rest.tv_pos()), "the TV lands on its dinner table")
	_check(dn_rest.tv_pos().distance_to(Restaurant.table_pos(tv_table)) < 1.0 and tv_table != 0, "and it is not your wife's table")
	# The TV: alien list, contact unlocks details, and the store.
	p.global_position = dn_rest.tv_pos() + Vector3(5.0, 0.0, 0.0)
	toggle_tv()
	toggle_shop()
	_check(not hud.tv_open and not hud.shop_open, "the TV and the store won't open when you're away from the TV")
	p.global_position = dn_rest.tv_pos() + Vector3(1.0, 0.0, 1.0)
	toggle_tv()
	_check(hud.tv_open and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "standing at the TV, B opens it")
	_check("LOCKED" in Hud.tv_details("skitter", seen.has("skitter")) and "LOCKED" in Hud.tv_details("brute", false), "every alien file starts locked")
	close_tv()
	var dn_sp := specimen_spawner.spawn(["D1", "skitter", p.global_position + Vector3(1.5, 0.4, 0.0)])
	await get_tree().physics_frame
	request_stun.rpc_id(1, "D1")
	await get_tree().physics_frame
	_check(seen.has("skitter") and not seen.has("brute"), "stunning a Skitter unlocks its file and only its file")
	var dn_info := Hud.tv_details("skitter", true)
	_check("SKITTISH" in dn_info and "$40" in dn_info and "LOCKED" in Hud.tv_details("brute", seen.has("brute")), "its details show; the Brute's stay locked")
	damage_player(1, 1.0, "a test", "stalker")
	_check(seen.has("stalker"), "getting hit by a Stalker unlocks the Stalker file")
	if is_instance_valid(dn_sp):
		dn_sp.queue_free()
	toggle_elevator()
	_check(hud.tv_open, "E at the TV opens it too")
	open_store_from_tv()
	_check(hud.shop_open and not hud.tv_open, "the TV's Military store button opens the store")
	close_shop()
	toggle_shop()
	_check(hud.shop_open, "the store still opens at the TV")
	close_shop()
	dn_rest.advance(10.0)
	_check(not dn_rest.heli_a.visible and not dn_rest.heli_b.visible, "the helicopters fly off")
	dn_rest.reset()
	dn_rest.ensure_after(3)
	_check(dn_rest.tv_table == 3 and dn_rest.diners_visible() == 0 and dn_rest.tv_ready(), "somebody joining late sees the finished scene")
	# put the world back the way the other tests left it
	Level.set_calm(0.0)
	for n in get_tree().get_nodes_in_group("fires"):
		n.visible = true
	for n in get_tree().get_nodes_in_group("crater"):
		n.visible = true
	cutscene = false
	sitting = false
	new_run(BRIEFING_SECONDS)
	await get_tree().physics_frame
	print("SELFTEST: %s" % ("PASS" if test_failures == 0 else "%d FAILED" % test_failures))
	for n in get_tree().root.find_children("*", "", true, false):   # quit with no sound still playing
		if n is AudioStreamPlayer or n is AudioStreamPlayer3D:
			n.stop()
			n.stream = null
	ambience._streams.clear()
	music._streams.clear()
	# The audio thread lets go of a stopped sound a moment later, so give it that moment.
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(0 if test_failures == 0 else 1)


## Close-ups of every monster's body, mid-stride, in a lit hallway:
## SHOT_DIR=... godot --path . -- --shot-monsters
func _shot_monsters() -> void:
	host()
	var dir := OS.get_environment("SHOT_DIR")
	if dir == "":
		dir = "user://"
	await _wait(1.0)
	var p := local_player()
	time_left = DAY_SECONDS
	var f: int = Floors.site_floors(0)[0]
	_build_floor(f, 4242 + f)
	for sp in specimens():
		sp.free()
	for c in carts():
		c.free()
	var at := Floors.cell_center(Vector2i(0, 1))
	p.global_position = at + Vector3(0, 0.05, 0)
	p.velocity = Vector3.ZERO
	p.rotation.y = PI   # looking down the hallway (+Z)
	p.head.rotation.x = -0.42
	hud.visible = false
	await _wait(0.2)
	var names := ["skitter", "brute", "glimmer", "sparker", "bloater", "copycat", "burrower", "stalker"]
	var i := 0
	for n in names:
		var size: float = Specimen.SPECIES[n].size
		var fwd := -p.cam.global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var spot := p.global_position + fwd * (1.4 + size * 1.1)
		var s := specimen_spawner.spawn(["SHOT%d" % i, n, Vector3(spot.x, p.global_position.y + size * 0.5 + 0.02, spot.z)]) as Specimen
		s.set_physics_process(false)
		s.set_process(false)
		s.freeze = true
		s.mood = 0
		s.tag.visible = false
		if s.disguise:
			s.disguise.visible = false
		if s.mound:
			s.mound.visible = false
		s.pivot.visible = true
		s.pivot.rotation.y = PI - 0.7   # three-quarter view, facing the camera
		for k in 4:
			Creatures.animate(s.rig, 0.05, 3.0, false, false)
		await _wait(0.3)
		get_viewport().get_texture().get_image().save_png("%s/monster_%s.png" % [dir, n])
		s.free()
		i += 1
	# Two crew members: one walking, one carrying, in two suit colours.
	for pose in 2:
		var fwd := -p.cam.global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var holder := Node3D.new()
		add_child(holder)
		holder.global_position = p.global_position + fwd * 2.2
		holder.rotation.y = p.rotation.y + PI - 0.6
		var suit := Color.from_hsv(0.08 + 0.5 * pose, 0.6, 0.8)
		var crig := Crew.build(holder, suit)
		var hd := Node3D.new()
		hd.position.y = 1.6
		holder.add_child(hd)
		Crew.helmet(hd, suit)
		for k2 in 6:
			Crew.animate(crig, 0.06, 3.5 if pose == 0 else 1.0, pose == 1)
		await _wait(0.3)
		get_viewport().get_texture().get_image().save_png("%s/crew_%d.png" % [dir, pose])
		holder.free()
	get_tree().quit(0)


## Close-ups of the furniture that has a real model, each standing in a hallway with its box
## collision drawn as a wire frame: SHOT_DIR=... godot --path . -- --shot-props
func _shot_props() -> void:
	host()
	var dir := OS.get_environment("SHOT_DIR")
	if dir == "":
		dir = "user://"
	await _wait(1.0)
	var p := local_player()
	time_left = DAY_SECONDS
	var f: int = Floors.site_floors(0)[0]
	_build_floor(f, 4242 + f)
	for sp in specimens():
		sp.free()
	for c in carts():
		c.free()
	var at := Floors.cell_center(Vector2i(0, 1))
	p.global_position = at + Vector3(0, 0.05, 0)
	p.velocity = Vector3.ZERO
	p.rotation.y = PI
	p.head.rotation.x = -0.3
	hud.visible = false
	await _wait(0.2)
	var rng := RandomNumberGenerator.new()
	for item in Props.MODELS:
		var fwd := -p.cam.global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var holder := Node3D.new()
		floor_info.root.add_child(holder)
		var wallp := p.global_position + fwd * 3.4
		wallp.y = Floors.EXP_Y
		var side := Vector3(fwd.z, 0, -fwd.x)
		Props.place(holder, item, wallp + side * 0.6, side, -fwd.rotated(Vector3.UP, 0.5), rng)
		await _wait(0.3)
		get_viewport().get_texture().get_image().save_png("%s/prop_%s.png" % [dir, item])
		holder.free()
	get_tree().quit(0)


## Screenshots of the HUD in each phase of a run (for checking the layout).
## Renders a few views of the first floor of each building: the hallway by the elevator and
## some rooms. Small and quick on purpose: SHOT_DIR=... godot --path . -- --shot-floors
func _shot_floors() -> void:
	host()
	var dir := OS.get_environment("SHOT_DIR")
	if dir == "":
		dir = "user://"
	await _wait(1.0)
	var p := local_player()
	time_left = DAY_SECONDS
	hud.visible = false   # just the floor in these pictures
	for site in Level.SITES.size():
		var f: int = Floors.site_floors(site)[0]
		_build_floor(f, 4242 + f)
		for c in carts():
			c.free()
		_spawn_carts(f)   # parked down the hallway in the first view
		var plan: Dictionary = floor_info.maze
		var views: Array = [[Floors.cell_center(Vector2i(0, 0)), Vector3(0, 0, 1)]]
		# The mall's centre court and the park's carousel, seen from down the concourse or midway.
		for sp in Attractions.spots(plan):
			if sp[1] == "fountain" or sp[1] == "carousel":
				var at := Vector3(sp[0].x * Floors.CELL, Floors.EXP_Y, sp[0].y * Floors.CELL)
				views.append([at + Vector3(-9.5, 0, 1.5), Vector3(1, 0, -0.15).normalized()])
				views.append([at + Vector3(7.5, 0, -2.0), Vector3(-1, 0, 0.3).normalized()])
		var shown := {}
		for r in plan.rooms:
			if views.size() >= 5 or shown.has(r.kind):
				continue
			shown[r.kind] = true
			# Stand in the doorway looking into the room.
			var dd: Array = r.doors[0]
			var c: Vector2i = dd[0]
			var d: Vector2i = dd[1]
			var from := Floors.cell_center(c) + Vector3(d.x, 0, d.y) * 2.6
			views.append([from, -Vector3(d.x, 0, d.y)])
		var i := 0
		for v in views:
			p.global_position = v[0] + Vector3(0, 0.05, 0)
			p.velocity = Vector3.ZERO
			var look: Vector3 = v[1]
			p.rotation.y = atan2(-look.x, -look.z)
			p.head.rotation.x = -0.12
			await _wait(0.4)
			get_viewport().get_texture().get_image().save_png("%s/floor_site%d_%d.png" % [dir, site, i])
			i += 1
	get_tree().quit(0)


func _shot_hud() -> void:
	host()
	var dir := OS.get_environment("SHOT_DIR")
	var p := local_player()
	p.global_position = Vector3(-2, 0.05, 2)
	p.rotation.y = atan2(-95.0, 70.0)
	p.head.rotation.x = -0.05
	var states := [
		["hud0", Phase.BRIEFING, {"day": 2, "earned": 0, "credits": 340, "phase_t": 5.0, "time_left": 300.0}],
		["hud1", Phase.PLAYING, {"day": 2, "earned": 210, "credits": 550, "phase_t": 0.0, "time_left": 142.0}],
		["hud2", Phase.PLAYING, {"day": 2, "earned": 380, "credits": 720, "phase_t": 0.0, "time_left": 18.0}],
		["hud3", Phase.SUMMARY, {"day": 2, "earned": 540, "credits": 880, "phase_t": 9.0, "time_left": 0.0}],
		["hud4", Phase.LOST, {"day": 3, "earned": 610, "credits": 910, "phase_t": 0.0, "time_left": 0.0}],
		["hud5", Phase.SUMMARY, {"day": 6, "earned": 1600, "credits": 4200, "phase_t": 9.0, "time_left": 0.0}],
	]
	for st in states:
		hud.close_shop()
		phase = st[1]
		day = st[2].day
		earned_today = st[2].earned
		credits = st[2].credits
		phase_t = st[2].phase_t
		time_left = st[2].time_left
		await _wait(0.5)
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, st[0]])
	phase = Phase.PLAYING
	day = 2
	earned_today = 210
	credits = 400
	time_left = 120.0
	upgrades = {"battery": 1, "boots": 2}
	daylight_bought = 1
	hud.open_shop()
	await _wait(0.5)
	get_viewport().get_texture().get_image().save_png("%s/store.png" % dir)
	hud.close_shop()
	p.global_position = Level.roof_cab.zone_c + Vector3(0, -0.95, 0)
	hud.open_elevator()
	await _wait(0.5)
	get_viewport().get_texture().get_image().save_png("%s/elevator.png" % dir)
	get_tree().quit(0)


## Screenshots of the opening walk, the restaurant and the evening timeline (after the asteroid).
func _shot_dinner() -> void:
	host()
	var dir := OS.get_environment("SHOT_DIR")
	if dir == "":
		dir = "user://"
	var p := local_player()
	var snap := func(n: String) -> void:
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n])
	var waits := [0.4, 2.2, 2.5, 1.6, 2.2, 1.0]
	for k in waits.size():
		await _wait(waits[k])
		snap.call("open%d" % k)
	var look := func(pos: Vector3, target: Vector3) -> void:
		p.global_position = pos
		var d := target - (pos + Vector3(0, 1.6, 0))
		p.rotation.y = atan2(-d.x, -d.z)
		p.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	var views := [
		["elev_out", Vector3(8.5, 0.05, -2.0), Vector3(13.5, 1.5, 0.0)],
		["elev_in", Vector3(15.4, 0.05, -1.0), Vector3(17.6, 1.5, 0.4)],
		["elev_in2", Vector3(17.2, 0.05, 1.2), Vector3(13.5, 1.4, 0.0)],
		["room_bar", Vector3(8.5, 0.05, -7.0), Vector3(15.3, 1.0, -11.5)],
		["room_lounge", Vector3(-1.5, 0.05, 6.0), Vector3(-1.5, 0.6, 12.0)],
		["room_umb", Vector3(-8.0, 0.05, -6.0), Vector3(-4.5, 1.8, -12.0)],
		["room_cart", Vector3(5.5, 0.05, 2.0), Vector3(9.0, 0.9, -2.5)],
		["zip_post", Vector3(-10.0, 0.05, 4.0), Vector3(-16.0, 1.0, 8.6)],
		["wife_side", Vector3(2.5, 0.05, -10.0), Vector3(2.75, 1.2, -6.0)],
		["wife_side2", Vector3(8.0, 0.05, -9.0), Vector3(2.75, 1.2, -6.0)],
	]
	for v in views:
		look.call(v[1], v[2])
		await _wait(0.6)
		snap.call(v[0])
	look.call(Restaurant.table_pos(0) + Vector3(2.2, 0.0, 1.0), Restaurant.seat_pos(0, 1))
	toggle_elevator()
	await _wait(1.2)
	snap.call("sit_menu")
	start_evening_from_menu()
	await _wait(0.5)
	for st in [["bc_ring", 1.0], ["bc_a", 9.0], ["bc_b", 24.0], ["bc_c", 35.0]]:
		Level.restaurant.broadcast_t = st[1]
		await _wait(0.5)
		Level.restaurant.broadcast_t = st[1]
		await _wait(0.1)
		snap.call(st[0])
	request_skip_broadcast.rpc_id(1)
	await _wait(0.5)
	var steps := [
		["eve_a", 3.2],
		["eve_b", 6.5],
		["eve_c", 9.0],
	]
	for st in steps:
		Level.restaurant.evening_t = st[1]
		await _wait(0.4)
		Level.restaurant.evening_t = st[1]
		await get_tree().process_frame
		snap.call(st[0])
	Level.restaurant.evening_t = 30.0
	Level.restaurant._update()
	await _wait(0.5)
	stand_up()
	var tv_front := (Vector3(-4.0, 0.0, 0.0) - Level.restaurant.tv_pos()).normalized()
	look.call(Level.restaurant.tv_pos() + tv_front * 1.6 + Vector3(0, 0.0, 0.0), Level.restaurant.tv_pos() + Vector3(0, 0.3, 0))
	await _wait(0.5)
	snap.call("tv_view")
	toggle_tv()
	await _wait(0.4)
	snap.call("tv_locked")
	seen["skitter"] = true
	hud.refresh_tv()
	hud.tv_sel = "skitter"
	hud.refresh_tv()
	await _wait(0.3)
	snap.call("tv_open")
	get_tree().quit(0)


func _shot() -> void:
	host()
	var dir := OS.get_environment("SHOT_DIR")
	if dir == "":
		dir = "user://"
	var views := [
		[Vector3(-2, 0.05, 2), atan2(-95.0, 70.0), -0.05],
		[Vector3(2, 0.05, -4), -PI / 2, -0.1],     # facing the roof elevator
		[Vector3(7.5, 0.05, 1.5), -PI / 2 - 0.9, -0.25],   # inside the cab, looking at its panel
	]
	var p := local_player()
	var i := 0
	for wait in [2.8, 1.25, 0.3, 1.0, 2.0, 2.5, 3.0, 2.0]:   # mid-fall, the impact flash, then once the intro settles
		await _wait(wait)
		get_viewport().get_texture().get_image().save_png("%s/intro%d.png" % [dir, i])
		i += 1
	await _wait(0.4)
	get_viewport().get_texture().get_image().save_png("%s/intro%d.png" % [dir, i])
	await _wait(14.0)   # let the swarm finish
	p.global_position = Vector3(-2, 0.05, 2)
	for frac in [0.04, 0.3, 0.62, 0.8]:   # the sun at dawn, midday, late afternoon, dusk (looking where it is)
		time_left = DAY_SECONDS * (1.0 - frac)
		await _wait(0.4)
		var to_sun := -Level._sun.global_transform.basis.z * -1.0
		p.rotation.y = atan2(-to_sun.x, -to_sun.z)
		p.head.rotation.x = clampf(asin(clampf(to_sun.y, -1, 1)) - 0.25, -1.2, 1.45)
		await _wait(0.3)
		get_viewport().get_texture().get_image().save_png("%s/sun%d.png" % [dir, int(frac * 100)])
	time_left = DAY_SECONDS
	for sv in [[0, Vector3(-3, 0.05, 6), Vector3(16, 6, 14.8)], [1, Vector3(3, 0.05, 3), Vector3(-6, 6, -22)], [2, Vector3(0, 0.05, 6), Vector3(0, 8, -22)], [3, Vector3(0, 0.05, -2), Vector3(0, 12, 26)]]:
		var o := Level.site_origin(sv[0])
		p.global_position = o + sv[1]
		var d: Vector3 = (o + sv[2]) - p.global_position - Vector3(0, 1.6, 0)
		p.rotation.y = atan2(-d.x, -d.z)
		p.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
		await _wait(0.7)
		get_viewport().get_texture().get_image().save_png("%s/site%d.png" % [dir, sv[0]])
	p.global_position = Level.zip_post(0, 1) + Vector3(0, 0.05, 0.5)
	p.rotation.y = atan2(130.0, -70.0) + PI
	p.head.rotation.x = 0.1
	time_left = DAY_SECONDS * 0.9
	await _wait(0.4)
	get_viewport().get_texture().get_image().save_png("%s/zip_start.png" % dir)
	request_zip.rpc_id(1)
	await _wait(2.5)
	get_viewport().get_texture().get_image().save_png("%s/zip_mid.png" % dir)
	hud.open_menu()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _wait(0.4)
	get_viewport().get_texture().get_image().save_png("%s/menu.png" % dir)
	hud.close_menu()
	time_left = DAY_SECONDS
	await _wait(6.0)
	i = 0
	for v in views:
		p.global_position = v[0]
		p.velocity = Vector3.ZERO
		p.rotation.y = v[1]
		p.head.rotation.x = v[2]
		await _wait(0.6)
		get_viewport().get_texture().get_image().save_png("%s/shot%d.png" % [dir, i])
		i += 1
	_activate_floor(2)   # floor 8: the biggest of the three in the design
	await _wait(0.6)
	var cell: Vector3 = floor_info.cells[floor_info.cells.size() / 2]
	p.global_position = Vector3(Floors.CELL * 0.5, Floors.EXP_Y + 0.05, Floors.CELL * 0.5)
	p.velocity = Vector3.ZERO
	p.rotation.y = -PI / 2
	p.head.rotation.x = -0.05
	await _wait(0.8)
	get_viewport().get_texture().get_image().save_png("%s/shot%d.png" % [dir, i])   # in the maze, by the elevator
	i += 1
	for sp in ["skitter", "brute", "glimmer"]:
		for s in specimens():
			if s.species == sp:
				s.stun_left = 3.0
				_place_near(p, s)
				p.global_position.x += 1.0
				p.head.rotation.x = -0.35
				break
		await _wait(0.6)
		get_viewport().get_texture().get_image().save_png("%s/shot%d.png" % [dir, i])
		i += 1
	time_left = 40.0   # late evening
	p.global_position = Vector3(Floors.CELL * 1.5, Floors.EXP_Y + 0.05, Floors.CELL * 0.5)
	p.rotation.y = -PI / 2
	p.head.rotation.x = -0.05
	await _wait(0.8)
	get_viewport().get_texture().get_image().save_png("%s/shot%d.png" % [dir, i])   # the maze near midnight
	i += 1
	p.global_position = Vector3(2, 0.05, -4)
	p.rotation.y = -PI / 2
	await _wait(0.8)
	get_viewport().get_texture().get_image().save_png("%s/shot%d.png" % [dir, i])   # the roof near midnight
	get_tree().quit(0)
